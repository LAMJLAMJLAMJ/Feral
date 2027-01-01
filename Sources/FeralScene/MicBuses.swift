import Foundation

// Active acoustics mics as Ambiance treats them: each mic feeds two buses, Early (to its Early
// Matrix) and Late (to its room), each with its own gain and EQ, and calibration shares a feedback
// EQ and a preset EQ across every mic's buses. See docs/manual and Calibration.swift.

/// What a mic is for. Room mics hang over the audience, outside the reverberant radius, and
/// regenerate the room; stage mics hang over the performers, inside it, and feed early energy.
public enum MicRole: String, Codable, Equatable, CaseIterable {
    case room, stage

    public var title: String { self == .room ? "Room" : "Stage" }
}

/// One of a mic's buses: a gain and up to MicBus.maxBands flattening EQ bands.
public struct MicBus: Codable, Equatable {
    /// The most flattening bands (the rest of the bus's FERAL_BUS_EQ_BANDS are the shared EQs').
    public static let maxBands = 4

    public var gainDB: Double
    public var eq: [EQBand]

    public init(gainDB: Double = 0, eq: [EQBand] = []) { self.gainDB = gainDB; self.eq = eq }

    enum CodingKeys: String, CodingKey { case gainDB, eq }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        gainDB = try c.decodeIfPresent(Double.self, forKey: .gainDB) ?? 0
        eq = try c.decodeIfPresent([EQBand].self, forKey: .eq) ?? []
    }

    func check(_ what: String) throws {
        guard gainDB.isFinite, (-60...24).contains(gainDB) else { throw ConfigError("\(what): gain must be from -60 to 24 dB") }
        guard eq.count <= MicBus.maxBands else { throw ConfigError("\(what): at most \(MicBus.maxBands) EQ bands") }
        try checkBands(eq, what)
    }
}

/// A mic's Early and Late buses.
public struct MicBuses: Codable, Equatable {
    public var early: MicBus
    public var late: MicBus

    public init(early: MicBus = MicBus(), late: MicBus = MicBus()) { self.early = early; self.late = late }

    enum CodingKeys: String, CodingKey { case early, late }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        early = try c.decodeIfPresent(MicBus.self, forKey: .early) ?? MicBus()
        late = try c.decodeIfPresent(MicBus.self, forKey: .late) ?? MicBus()
    }
}

func checkBands(_ bands: [EQBand], _ what: String) throws {
    for b in bands {
        guard b.hz.isFinite, (10...24_000).contains(b.hz) else { throw ConfigError("\(what): EQ frequency must be from 10 Hz to 24 kHz") }
        guard b.gainDB.isFinite, (-30...15).contains(b.gainDB) else { throw ConfigError("\(what): EQ gain must be from -30 to 15 dB") }
        if let q = b.q { guard q.isFinite, (0.1...40).contains(q) else { throw ConfigError("\(what): EQ Q must be from 0.1 to 40") } }
    }
}

/// The show's active acoustics calibration: what is shared by every mic's buses, and what the
/// calibration measured.
public struct Calibration: Codable, Equatable {
    public static let feedbackBands = 8
    public static let signatureBands = 4

    /// Against feedback, on every mic's Early and Late bus (up to 8 bands).
    public var feedbackEQ: [EQBand]
    /// For the presets (signatures), on every mic's buses too (up to 4).
    public var signatureEQ: [EQBand]
    /// Every mic's buses' shared gain: the level calibration found safe (3 dB under instability).
    public var micGainDB: Double
    /// Locked: nothing changes the buses, the shared EQs or this gain until it is unlocked.
    public var locked: Bool
    /// The room's own (passive) reverberation time at 500 Hz, in seconds, once measured.
    public var passiveRT: Double?
    /// The gain before instability last measured or worked out, in dB (3 is the aim).
    public var marginDB: Double?
    /// The inputs (from 1) that measure the room (the Room step); none: the room mics.
    public var measurementInputs: [Int]
    /// The speaker (its output, from 1) that plays from the stage in the Room step; none: the
    /// speaker nearest the stage centre.
    public var stageOutput: Int?

    public init(feedbackEQ: [EQBand] = [], signatureEQ: [EQBand] = [], micGainDB: Double = 0, locked: Bool = false,
                passiveRT: Double? = nil, marginDB: Double? = nil, measurementInputs: [Int] = [], stageOutput: Int? = nil) {
        self.feedbackEQ = feedbackEQ; self.signatureEQ = signatureEQ; self.micGainDB = micGainDB; self.locked = locked
        self.passiveRT = passiveRT; self.marginDB = marginDB; self.measurementInputs = measurementInputs; self.stageOutput = stageOutput
    }

    enum CodingKeys: String, CodingKey {
        case feedbackEQ, signatureEQ, micGainDB, locked, passiveRT, marginDB, measurementInputs, stageOutput
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        feedbackEQ = try c.decodeIfPresent([EQBand].self, forKey: .feedbackEQ) ?? []
        signatureEQ = try c.decodeIfPresent([EQBand].self, forKey: .signatureEQ) ?? []
        micGainDB = try c.decodeIfPresent(Double.self, forKey: .micGainDB) ?? 0
        locked = try c.decodeIfPresent(Bool.self, forKey: .locked) ?? false
        passiveRT = try c.decodeIfPresent(Double.self, forKey: .passiveRT)
        marginDB = try c.decodeIfPresent(Double.self, forKey: .marginDB)
        measurementInputs = try c.decodeIfPresent([Int].self, forKey: .measurementInputs) ?? []
        stageOutput = try c.decodeIfPresent(Int.self, forKey: .stageOutput)
    }

    func check() throws {
        guard feedbackEQ.count <= Calibration.feedbackBands else { throw ConfigError("calibration: at most \(Calibration.feedbackBands) feedback EQ bands") }
        guard signatureEQ.count <= Calibration.signatureBands else { throw ConfigError("calibration: at most \(Calibration.signatureBands) preset EQ bands") }
        try checkBands(feedbackEQ, "calibration feedback EQ")
        try checkBands(signatureEQ, "calibration preset EQ")
        guard micGainDB.isFinite, (-60...24).contains(micGainDB) else { throw ConfigError("calibration: mic gain must be from -60 to 24 dB") }
        if let rt = passiveRT { guard rt.isFinite, (0.05...30).contains(rt) else { throw ConfigError("calibration: passive RT must be from 0.05 to 30 s") } }
    }

    /// The same calibration with only what a lock protects compared: whether `other` changes it.
    func lockedPartDiffers(from other: Calibration) -> Bool {
        feedbackEQ != other.feedbackEQ || signatureEQ != other.signatureEQ || micGainDB != other.micGainDB
    }
}

/// A mic's buses as the renderer takes them: linear gains are the engine's; the EQ lists are the
/// bus's own bands, then the shared feedback and preset bands.
public struct MicBusesConfig: Codable, Equatable {
    public var earlyDB: Double
    public var lateDB: Double
    public var earlyEQ: [EQBand]
    public var lateEQ: [EQBand]

    public init(earlyDB: Double, lateDB: Double, earlyEQ: [EQBand], lateEQ: [EQBand]) {
        self.earlyDB = earlyDB; self.lateDB = lateDB; self.earlyEQ = earlyEQ; self.lateEQ = lateEQ
    }

    /// A mic's buses with the calibration's shared parts.
    public init(_ buses: MicBuses, calibration: Calibration?) {
        let shared = (calibration?.feedbackEQ ?? []) + (calibration?.signatureEQ ?? [])
        let g = calibration?.micGainDB ?? 0
        self.init(earlyDB: buses.early.gainDB + g, lateDB: buses.late.gainDB + g,
                  earlyEQ: buses.early.eq + shared, lateEQ: buses.late.eq + shared)
    }
}
