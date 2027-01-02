import FeralCore
import Foundation

/// A source's channel EQ, as on a console: a high-pass filter, a low shelf, three peak bands (low
/// mid, mid, high mid) and a high shelf. Off passes the input through untouched.
public struct SourceEQ: Codable, Equatable {
    public var on: Bool
    /// The high-pass filter's corner; none is off.
    public var highPassHz: Double?
    public var lowHz: Double
    public var lowDB: Double
    public var lowMidHz: Double
    public var lowMidDB: Double
    public var lowMidQ: Double
    public var midHz: Double
    public var midDB: Double
    public var midQ: Double
    public var highMidHz: Double
    public var highMidDB: Double
    public var highMidQ: Double
    public var highHz: Double
    public var highDB: Double

    public init(on: Bool = false, highPassHz: Double? = nil, lowHz: Double = 100, lowDB: Double = 0,
                lowMidHz: Double = 250, lowMidDB: Double = 0, lowMidQ: Double = 1,
                midHz: Double = 1000, midDB: Double = 0, midQ: Double = 1,
                highMidHz: Double = 4000, highMidDB: Double = 0, highMidQ: Double = 1,
                highHz: Double = 8000, highDB: Double = 0) {
        self.on = on; self.highPassHz = highPassHz; self.lowHz = lowHz; self.lowDB = lowDB
        self.lowMidHz = lowMidHz; self.lowMidDB = lowMidDB; self.lowMidQ = lowMidQ
        self.midHz = midHz; self.midDB = midDB; self.midQ = midQ
        self.highMidHz = highMidHz; self.highMidDB = highMidDB; self.highMidQ = highMidQ
        self.highHz = highHz; self.highDB = highDB
    }

    public static let flat = SourceEQ()

    enum CodingKeys: String, CodingKey {
        case on, highPassHz, lowHz, lowDB, lowMidHz, lowMidDB, lowMidQ, midHz, midDB, midQ, highMidHz, highMidDB, highMidQ, highHz, highDB
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = SourceEQ()
        on = try c.decodeIfPresent(Bool.self, forKey: .on) ?? d.on
        highPassHz = try c.decodeIfPresent(Double.self, forKey: .highPassHz)
        lowHz = try c.decodeIfPresent(Double.self, forKey: .lowHz) ?? d.lowHz
        lowDB = try c.decodeIfPresent(Double.self, forKey: .lowDB) ?? d.lowDB
        lowMidHz = try c.decodeIfPresent(Double.self, forKey: .lowMidHz) ?? d.lowMidHz
        lowMidDB = try c.decodeIfPresent(Double.self, forKey: .lowMidDB) ?? d.lowMidDB
        lowMidQ = try c.decodeIfPresent(Double.self, forKey: .lowMidQ) ?? d.lowMidQ
        highMidHz = try c.decodeIfPresent(Double.self, forKey: .highMidHz) ?? d.highMidHz
        highMidDB = try c.decodeIfPresent(Double.self, forKey: .highMidDB) ?? d.highMidDB
        highMidQ = try c.decodeIfPresent(Double.self, forKey: .highMidQ) ?? d.highMidQ
        midHz = try c.decodeIfPresent(Double.self, forKey: .midHz) ?? d.midHz
        midDB = try c.decodeIfPresent(Double.self, forKey: .midDB) ?? d.midDB
        midQ = try c.decodeIfPresent(Double.self, forKey: .midQ) ?? d.midQ
        highHz = try c.decodeIfPresent(Double.self, forKey: .highHz) ?? d.highHz
        highDB = try c.decodeIfPresent(Double.self, forKey: .highDB) ?? d.highDB
    }

    /// The bands that change the sound: none when off; a band at 0 dB is left out.
    public var bands: [EQBand] {
        guard on else { return [] }
        var out: [EQBand] = []
        if let hp = highPassHz { out.append(EQBand(.highPass, hz: hp)) }
        if lowDB != 0 { out.append(EQBand(.lowShelf, hz: lowHz, gainDB: lowDB)) }
        if lowMidDB != 0 { out.append(EQBand(.peak, hz: lowMidHz, q: lowMidQ, gainDB: lowMidDB)) }
        if midDB != 0 { out.append(EQBand(.peak, hz: midHz, q: midQ, gainDB: midDB)) }
        if highMidDB != 0 { out.append(EQBand(.peak, hz: highMidHz, q: highMidQ, gainDB: highMidDB)) }
        if highDB != 0 { out.append(EQBand(.highShelf, hz: highHz, gainDB: highDB)) }
        return out
    }

    /// Frequencies 20 Hz to 20 kHz, gains ±24 dB, Q 0.1 to 10.
    public func check(_ who: String) throws {
        let freqs = [lowHz, lowMidHz, midHz, highMidHz, highHz] + (highPassHz.map { [$0] } ?? [])
        guard freqs.allSatisfy({ $0.isFinite && (20...20_000).contains($0) }) else {
            throw ConfigError("\(who): EQ frequencies must be from 20 Hz to 20 kHz")
        }
        guard [lowDB, lowMidDB, midDB, highMidDB, highDB].allSatisfy({ $0.isFinite && abs($0) <= 24 }) else {
            throw ConfigError("\(who): EQ gains must be within ±24 dB")
        }
        guard [lowMidQ, midQ, highMidQ].allSatisfy({ $0.isFinite && (0.1...10).contains($0) }) else { throw ConfigError("\(who): EQ Q must be from 0.1 to 10") }
    }
}

/// One band of a multiband compressor.
public struct CompressorBand: Codable, Equatable {
    public var thresholdDB: Double
    public var ratio: Double
    public var attackMS: Double
    public var releaseMS: Double
    /// The band's level after its compressor.
    public var gainDB: Double

    public init(thresholdDB: Double = -20, ratio: Double = 3, attackMS: Double = 10, releaseMS: Double = 150, gainDB: Double = 0) {
        self.thresholdDB = thresholdDB; self.ratio = ratio; self.attackMS = attackMS; self.releaseMS = releaseMS; self.gainDB = gainDB
    }

    enum CodingKeys: String, CodingKey { case thresholdDB, ratio, attackMS, releaseMS, gainDB }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = CompressorBand()
        thresholdDB = try c.decodeIfPresent(Double.self, forKey: .thresholdDB) ?? d.thresholdDB
        ratio = try c.decodeIfPresent(Double.self, forKey: .ratio) ?? d.ratio
        attackMS = try c.decodeIfPresent(Double.self, forKey: .attackMS) ?? d.attackMS
        releaseMS = try c.decodeIfPresent(Double.self, forKey: .releaseMS) ?? d.releaseMS
        gainDB = try c.decodeIfPresent(Double.self, forKey: .gainDB) ?? d.gainDB
    }
}

/// A source's compressor: above the threshold, level rises 1 dB for every `ratio` dB in. Multiband
/// splits the source at two crossovers (Linkwitz-Riley, adding back up flat) into low, mid and high,
/// each with its own compressor and gain. Off passes the input through untouched (makeup included).
public struct Compressor: Codable, Equatable {
    public static let bandCount = 3

    public var on: Bool
    public var thresholdDB: Double
    public var ratio: Double
    public var attackMS: Double
    public var releaseMS: Double
    public var makeupDB: Double
    public var multiband: Bool
    public var crossoverLowHz: Double
    public var crossoverHighHz: Double
    /// Low, mid and high.
    public var bands: [CompressorBand]

    public init(on: Bool = false, thresholdDB: Double = -20, ratio: Double = 3, attackMS: Double = 10,
                releaseMS: Double = 150, makeupDB: Double = 0, multiband: Bool = false, crossoverLowHz: Double = 200,
                crossoverHighHz: Double = 3000, bands: [CompressorBand]? = nil) {
        self.on = on; self.thresholdDB = thresholdDB; self.ratio = ratio; self.attackMS = attackMS
        self.releaseMS = releaseMS; self.makeupDB = makeupDB; self.multiband = multiband
        self.crossoverLowHz = crossoverLowHz; self.crossoverHighHz = crossoverHighHz
        self.bands = bands ?? Self.defaultBands
    }

    /// Slower on the low band, faster on the high.
    public static let defaultBands = [CompressorBand(attackMS: 30, releaseMS: 250), CompressorBand(attackMS: 10, releaseMS: 150),
                                      CompressorBand(attackMS: 3, releaseMS: 80)]

    public static let off = Compressor()

    enum CodingKeys: String, CodingKey {
        case on, thresholdDB, ratio, attackMS, releaseMS, makeupDB, multiband, crossoverLowHz, crossoverHighHz, bands
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Compressor()
        on = try c.decodeIfPresent(Bool.self, forKey: .on) ?? d.on
        thresholdDB = try c.decodeIfPresent(Double.self, forKey: .thresholdDB) ?? d.thresholdDB
        ratio = try c.decodeIfPresent(Double.self, forKey: .ratio) ?? d.ratio
        attackMS = try c.decodeIfPresent(Double.self, forKey: .attackMS) ?? d.attackMS
        releaseMS = try c.decodeIfPresent(Double.self, forKey: .releaseMS) ?? d.releaseMS
        makeupDB = try c.decodeIfPresent(Double.self, forKey: .makeupDB) ?? d.makeupDB
        multiband = try c.decodeIfPresent(Bool.self, forKey: .multiband) ?? d.multiband
        crossoverLowHz = try c.decodeIfPresent(Double.self, forKey: .crossoverLowHz) ?? d.crossoverLowHz
        crossoverHighHz = try c.decodeIfPresent(Double.self, forKey: .crossoverHighHz) ?? d.crossoverHighHz
        bands = try c.decodeIfPresent([CompressorBand].self, forKey: .bands) ?? d.bands
    }

    /// Threshold -60 to 0 dB, ratio 1 to 20, attack 0.1 to 200 ms, release 5 to 2000 ms, makeup 0 to
    /// 24 dB; three bands with band gains within ±24 dB, crossovers 40 Hz to 16 kHz with the upper at
    /// least an octave above the lower.
    public func check(_ who: String) throws {
        func within(_ v: Double, _ r: ClosedRange<Double>) -> Bool { v.isFinite && r.contains(v) }
        func dynamics(_ threshold: Double, _ ratio: Double, _ attack: Double, _ release: Double, _ what: String) throws {
            guard within(threshold, -60...0) else { throw ConfigError("\(who): \(what)threshold must be from -60 to 0 dB") }
            guard within(ratio, 1...20) else { throw ConfigError("\(who): \(what)ratio must be from 1 to 20") }
            guard within(attack, 0.1...200) else { throw ConfigError("\(who): \(what)attack must be from 0.1 to 200 ms") }
            guard within(release, 5...2000) else { throw ConfigError("\(who): \(what)release must be from 5 to 2000 ms") }
        }
        try dynamics(thresholdDB, ratio, attackMS, releaseMS, "compressor ")
        guard within(makeupDB, 0...24) else { throw ConfigError("\(who): compressor makeup must be from 0 to 24 dB") }
        guard bands.count == Self.bandCount else { throw ConfigError("\(who): a multiband compressor has \(Self.bandCount) bands") }
        for (i, b) in bands.enumerated() {
            let name = ["low", "mid", "high"][i]
            try dynamics(b.thresholdDB, b.ratio, b.attackMS, b.releaseMS, "\(name) band ")
            guard within(b.gainDB, -24...24) else { throw ConfigError("\(who): \(name) band gain must be within ±24 dB") }
        }
        guard within(crossoverLowHz, 40...16_000), within(crossoverHighHz, 40...16_000), crossoverHighHz >= 2 * crossoverLowHz else {
            throw ConfigError("\(who): crossovers must be from 40 Hz to 16 kHz, the upper at least an octave above the lower")
        }
    }
}

/// A source's gate or expander, after trim and before the EQ, as on a console channel. A gate opens
/// when the key reaches the threshold and closes, once the hold is over, when it falls `hysteresisDB`
/// below it; closed, it takes the level down by `rangeDB`. An expander instead takes the level down
/// smoothly below the threshold, `ratio` dB for every dB the key falls (1:2 is gentle), down to the
/// range. The key can be filtered (the sound is not) so a kick drum's gate ignores the hi-hat. A
/// stereo pair's two sides open and close together. Off passes the input through untouched.
public struct SourceGate: Codable, Equatable {
    public enum Mode: String, Codable, CaseIterable { case gate, expander }

    public var on: Bool
    public var mode: Mode
    public var thresholdDB: Double
    /// How far down it takes the level when closed (0 to 80 dB).
    public var rangeDB: Double
    /// Expander only: dB out per dB in below the threshold (1.1 to 10).
    public var ratio: Double
    /// How fast it opens (0.01 to 100 ms), holds open after the key drops (0 to 2000 ms), and closes
    /// (time to go through the whole range, 5 to 4000 ms).
    public var attackMS: Double
    public var holdMS: Double
    public var releaseMS: Double
    /// Gate only: it closes this far below the threshold (0 to 20 dB), so it does not chatter.
    public var hysteresisDB: Double
    /// Key filter: a high-pass and a low-pass on what the gate listens to (none: off).
    public var keyHighPassHz: Double?
    public var keyLowPassHz: Double?

    public init(on: Bool = false, mode: Mode = .gate, thresholdDB: Double = -40, rangeDB: Double = 40, ratio: Double = 2,
                attackMS: Double = 0.5, holdMS: Double = 50, releaseMS: Double = 200, hysteresisDB: Double = 4,
                keyHighPassHz: Double? = nil, keyLowPassHz: Double? = nil) {
        self.on = on; self.mode = mode; self.thresholdDB = thresholdDB; self.rangeDB = rangeDB; self.ratio = ratio
        self.attackMS = attackMS; self.holdMS = holdMS; self.releaseMS = releaseMS; self.hysteresisDB = hysteresisDB
        self.keyHighPassHz = keyHighPassHz; self.keyLowPassHz = keyLowPassHz
    }

    public static let off = SourceGate()

    enum CodingKeys: String, CodingKey {
        case on, mode, thresholdDB, rangeDB, ratio, attackMS, holdMS, releaseMS, hysteresisDB, keyHighPassHz, keyLowPassHz
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = SourceGate()
        on = try c.decodeIfPresent(Bool.self, forKey: .on) ?? d.on
        mode = try c.decodeIfPresent(Mode.self, forKey: .mode) ?? d.mode
        thresholdDB = try c.decodeIfPresent(Double.self, forKey: .thresholdDB) ?? d.thresholdDB
        rangeDB = try c.decodeIfPresent(Double.self, forKey: .rangeDB) ?? d.rangeDB
        ratio = try c.decodeIfPresent(Double.self, forKey: .ratio) ?? d.ratio
        attackMS = try c.decodeIfPresent(Double.self, forKey: .attackMS) ?? d.attackMS
        holdMS = try c.decodeIfPresent(Double.self, forKey: .holdMS) ?? d.holdMS
        releaseMS = try c.decodeIfPresent(Double.self, forKey: .releaseMS) ?? d.releaseMS
        hysteresisDB = try c.decodeIfPresent(Double.self, forKey: .hysteresisDB) ?? d.hysteresisDB
        keyHighPassHz = try c.decodeIfPresent(Double.self, forKey: .keyHighPassHz)
        keyLowPassHz = try c.decodeIfPresent(Double.self, forKey: .keyLowPassHz)
    }

    /// Whether it changes the sound at all.
    public var isActive: Bool { on && rangeDB > 0.01 && (mode == .gate || ratio > 1) }

    public func check(_ who: String) throws {
        func within(_ v: Double, _ r: ClosedRange<Double>) -> Bool { v.isFinite && r.contains(v) }
        guard within(thresholdDB, -90...0) else { throw ConfigError("\(who): gate threshold must be from -90 to 0 dB") }
        guard within(rangeDB, 0...80) else { throw ConfigError("\(who): gate range must be from 0 to 80 dB") }
        guard within(ratio, 1...10) else { throw ConfigError("\(who): expander ratio must be from 1 to 10") }
        guard within(attackMS, 0.01...100) else { throw ConfigError("\(who): gate attack must be from 0.01 to 100 ms") }
        guard within(holdMS, 0...2000) else { throw ConfigError("\(who): gate hold must be from 0 to 2000 ms") }
        guard within(releaseMS, 5...4000) else { throw ConfigError("\(who): gate release must be from 5 to 4000 ms") }
        guard within(hysteresisDB, 0...20) else { throw ConfigError("\(who): gate hysteresis must be from 0 to 20 dB") }
        for hz in [keyHighPassHz, keyLowPassHz].compactMap({ $0 }) {
            guard within(hz, 20...20_000) else { throw ConfigError("\(who): gate key filters must be from 20 Hz to 20 kHz") }
        }
    }
}

/// One input's processing in the render core (see feral_input_params): EQ, then a compressor.
public struct InputParams: Equatable {
    public static let bands = Int(FERAL_INPUT_EQ_BANDS)

    /// Up to `bands` sections; missing ones pass through.
    public var eq: [Biquad] = []
    /// Linear; 0 is off.
    public var threshold: Float = 0
    public var ratio: Float = 1
    /// Per-sample follower factors.
    public var attack: Float = 0
    public var release: Float = 0
    public var makeup: Float = 1
    /// The other input (from 0) whose level also drives this compressor; none is -1.
    public var link: Int = -1
    /// Delay in samples, and trim times polarity (linear).
    public var delay: Float = 0
    public var trim: Float = 1
    /// Multiband: the crossover's sections (see FERAL_CROSSOVER_SECTIONS) and each band's compressor.
    public var multiband = false
    public var crossover: [Biquad] = []
    public var bands: [Band] = []
    /// The gate (see feral_input_params): open and close levels (linear; 0 off), the floor, the
    /// expander's exponent (0 a gate), the per-sample attack step and release factor, the hold in
    /// samples and the key filter.
    public var gateOpen: Float = 0
    public var gateClose: Float = 0
    public var gateFloor: Float = 0
    public var gateRatio: Float = 0
    public var gateAttack: Float = 1
    public var gateRelease: Float = 0
    public var gateHold: Float = 0
    public var gateKey: [Biquad] = []
    /// A mic's Early and Late buses (see feral_input_params.buses): linear gains and up to
    /// FERAL_BUS_EQ_BANDS sections each. Off for every other input.
    public var buses = false
    public var earlyGain: Float = 1
    public var lateGain: Float = 1
    public var earlyEQ: [Biquad] = []
    public var lateEQ: [Biquad] = []
    public static let busBands = Int(FERAL_BUS_EQ_BANDS)
    /// An ambisonic channel's dual-band weights (see feral_input_params.dual_band): linear gains below
    /// and above the crossover, and its four sections.
    public var dualBand = false
    public var dualLow: Float = 1
    public var dualHigh: Float = 1
    public var dualSplit: [Biquad] = []

    /// Sets the dual-band weights: `low` below `hz`, `high` above (Linkwitz-Riley, 4th order).
    public mutating func setDualBand(low: Double, high: Double, hz: Double, sampleRate: Double) {
        let f = min(max(hz, 20), sampleRate * 0.45)
        let lp = Biquad(EQBand(.lowPass, hz: f), sampleRate: sampleRate), hp = Biquad(EQBand(.highPass, hz: f), sampleRate: sampleRate)
        dualBand = true
        dualLow = Float(low); dualHigh = Float(high)
        dualSplit = [lp, lp, hp, hp]
    }

    /// One multiband band: linear threshold (0 off), ratio, per-sample follower factors, linear gain.
    public struct Band: Equatable {
        public var threshold: Float, ratio: Float, attack: Float, release: Float, gain: Float
    }

    public init() {}

    static func follower(_ ms: Double, _ sampleRate: Double) -> Float { Float(exp(-1 / (max(ms, 0.01) / 1000 * sampleRate))) }

    /// A source's EQ and compressor at a sample rate; `link` is the stereo partner's input from 0.
    /// `airDB` (below 0) is air absorption, a high shelf after the EQ's own sections.
    public init(eq: SourceEQ?, compressor: Compressor?, link: Int?, sampleRate: Double, trimDB: Double = 0,
                invert: Bool = false, delayMS: Double = 0, airDB: Double = 0, gate: SourceGate? = nil) {
        if let g = gate, g.isActive {
            let open = pow(10, g.thresholdDB / 20)
            gateOpen = Float(open)
            gateClose = Float(g.mode == .gate ? open * pow(10, -g.hysteresisDB / 20) : open)
            let floor = pow(10, -g.rangeDB / 20)
            gateFloor = Float(floor)
            gateRatio = g.mode == .expander ? Float(g.ratio - 1) : 0
            gateAttack = Float(min(1, 1 / max(g.attackMS / 1000 * sampleRate, 1)))
            gateRelease = Float(pow(floor, 1 / max(g.releaseMS / 1000 * sampleRate, 1)))
            gateHold = Float(g.holdMS / 1000 * sampleRate)
            gateKey = [g.keyHighPassHz.map { Biquad(EQBand(.highPass, hz: $0), sampleRate: sampleRate) } ?? .flat,
                       g.keyLowPassHz.map { Biquad(EQBand(.lowPass, hz: $0), sampleRate: sampleRate) } ?? .flat]
        }
        delay = Float(max(delayMS, 0) / 1000 * sampleRate)
        trim = Float(pow(10, trimDB / 20)) * (invert ? -1 : 1)
        self.eq = (eq?.bands ?? []).prefix(Self.bands - 1).map { Biquad($0, sampleRate: sampleRate) }
        if airDB < -0.01 {
            while self.eq.count < Self.bands - 1 { self.eq.append(.flat) }
            self.eq.append(Biquad(EQBand(.highShelf, hz: SourceDistance.airHz, gainDB: max(airDB, -SourceDistance.maxAirDB)),
                                  sampleRate: sampleRate))
        }
        if let c = compressor, c.on, c.multiband, c.bands.count == Compressor.bandCount {
            multiband = true
            func section(_ type: EQType, _ hz: Double) -> Biquad { Biquad(EQBand(type, hz: hz), sampleRate: sampleRate) }
            let lp1 = section(.lowPass, c.crossoverLowHz), hp1 = section(.highPass, c.crossoverLowHz)
            let lp2 = section(.lowPass, c.crossoverHighHz), hp2 = section(.highPass, c.crossoverHighHz)
            crossover = [lp1, lp1, section(.allPass, c.crossoverHighHz), hp1, hp1, lp2, lp2, hp2, hp2]
            bands = c.bands.map { b in
                Band(threshold: b.ratio > 1 ? Float(pow(10, b.thresholdDB / 20)) : 0, ratio: Float(b.ratio),
                     attack: Self.follower(b.attackMS, sampleRate), release: Self.follower(b.releaseMS, sampleRate),
                     gain: Float(pow(10, b.gainDB / 20)))
            }
            makeup = Float(pow(10, c.makeupDB / 20))
        } else if let c = compressor, c.on, c.ratio > 1 {
            threshold = Float(pow(10, c.thresholdDB / 20))
            ratio = Float(c.ratio)
            attack = Self.follower(c.attackMS, sampleRate)
            release = Self.follower(c.releaseMS, sampleRate)
            makeup = Float(pow(10, c.makeupDB / 20))
        }
        self.link = link ?? -1
    }

    public var isPlain: Bool {
        eq.allSatisfy { $0 == .flat } && threshold == 0 && makeup == 1 && !multiband && delay == 0 && trim == 1 && gateOpen == 0
            && !buses && !dualBand
    }

    var cValue: feral_input_params {
        var p = feral_input_defaults()
        withUnsafeMutableBytes(of: &p.eq) { raw in
            let bands = raw.bindMemory(to: feral_biquad.self)
            for (i, b) in eq.prefix(InputParams.bands).enumerated() {
                bands[i] = feral_biquad(b0: b.b0, b1: b.b1, b2: b.b2, a1: b.a1, a2: b.a2)
            }
        }
        p.comp_threshold = threshold
        p.comp_ratio = ratio
        p.comp_attack = attack
        p.comp_release = release
        p.comp_makeup = makeup
        p.link = Int32(link)
        p.delay = delay
        p.trim = trim
        p.multiband = multiband ? 1 : 0
        p.gate_open = gateOpen
        p.gate_close = gateClose
        p.gate_floor = gateFloor
        p.gate_ratio = gateRatio
        p.gate_attack = gateAttack
        p.gate_release = gateRelease
        p.gate_hold = gateHold
        withUnsafeMutableBytes(of: &p.gate_key) { raw in
            let sections = raw.bindMemory(to: feral_biquad.self)
            for (i, b) in gateKey.prefix(Int(FERAL_GATE_KEY_SECTIONS)).enumerated() {
                sections[i] = feral_biquad(b0: b.b0, b1: b.b1, b2: b.b2, a1: b.a1, a2: b.a2)
            }
        }
        withUnsafeMutableBytes(of: &p.crossover) { raw in
            let sections = raw.bindMemory(to: feral_biquad.self)
            for (i, b) in crossover.prefix(Int(FERAL_CROSSOVER_SECTIONS)).enumerated() {
                sections[i] = feral_biquad(b0: b.b0, b1: b.b1, b2: b.b2, a1: b.a1, a2: b.a2)
            }
        }
        p.buses = buses ? 1 : 0
        p.early_gain = earlyGain
        p.late_gain = lateGain
        withUnsafeMutableBytes(of: &p.early_eq) { raw in
            let sections = raw.bindMemory(to: feral_biquad.self)
            for (i, b) in earlyEQ.prefix(InputParams.busBands).enumerated() {
                sections[i] = feral_biquad(b0: b.b0, b1: b.b1, b2: b.b2, a1: b.a1, a2: b.a2)
            }
        }
        withUnsafeMutableBytes(of: &p.late_eq) { raw in
            let sections = raw.bindMemory(to: feral_biquad.self)
            for (i, b) in lateEQ.prefix(InputParams.busBands).enumerated() {
                sections[i] = feral_biquad(b0: b.b0, b1: b.b1, b2: b.b2, a1: b.a1, a2: b.a2)
            }
        }
        p.dual_band = dualBand ? 1 : 0
        p.dual_low = dualLow
        p.dual_high = dualHigh
        withUnsafeMutableBytes(of: &p.dual_split) { raw in
            let sections = raw.bindMemory(to: feral_biquad.self)
            for (i, b) in dualSplit.prefix(Int(FERAL_DUAL_SECTIONS)).enumerated() {
                sections[i] = feral_biquad(b0: b.b0, b1: b.b1, b2: b.b2, a1: b.a1, a2: b.a2)
            }
        }
        withUnsafeMutableBytes(of: &p.bands) { raw in
            let out = raw.bindMemory(to: feral_comp_band.self)
            for (i, b) in bands.prefix(Int(FERAL_COMP_BANDS)).enumerated() {
                out[i] = feral_comp_band(threshold: b.threshold, ratio: b.ratio, attack: b.attack, release: b.release, gain: b.gain)
            }
        }
        return p
    }
}

/// Distance modelling for a source, measured from the listener: its level falls with distance beyond
/// a reference, and air absorption takes off the highs as it would over that distance.
public struct SourceDistance: Codable, Equatable {
    public var on: Bool
    /// dB less per doubling of distance beyond `referenceM` (0 to 24; 6 is the inverse square law).
    public var rolloffDB: Double
    /// Within this distance of the listener, in metres, the level is unchanged.
    public var referenceM: Double
    /// Air absorption: 0 none, 1 about what real air does (0.1 dB per metre above 7 kHz), up to 4.
    public var air: Double

    public init(on: Bool = false, rolloffDB: Double = 6, referenceM: Double = 5, air: Double = 1) {
        self.on = on; self.rolloffDB = rolloffDB; self.referenceM = referenceM; self.air = air
    }

    public static let off = SourceDistance()
    /// The air absorption shelf's corner, its loss per metre at `air` 1, and its limit.
    public static let airHz = 7000.0
    public static let airDBPerMetre = 0.1
    public static let maxAirDB = 24.0
    /// The most the level falls.
    public static let maxLevelDB = 60.0

    /// The level change in dB at `metres` from the listener (0 or below).
    public func levelDB(at metres: Double) -> Double {
        guard on, rolloffDB > 0, referenceM > 0, metres > referenceM else { return 0 }
        return max(-rolloffDB * log2(metres / referenceM), -Self.maxLevelDB)
    }

    /// The air absorption shelf's gain in dB at `metres` from the listener (0 or below).
    public func airDB(at metres: Double) -> Double {
        guard on, air > 0 else { return 0 }
        return -min(air * Self.airDBPerMetre * max(metres, 0), Self.maxAirDB)
    }

    public func check(_ who: String) throws {
        guard rolloffDB.isFinite, (0...24).contains(rolloffDB), referenceM.isFinite, (0.1...1000).contains(referenceM),
              air.isFinite, (0...4).contains(air) else {
            throw ConfigError("\(who): distance roll-off must be 0 to 24 dB, reference 0.1 to 1000 m and air 0 to 4")
        }
    }

    enum CodingKeys: String, CodingKey { case on, rolloffDB, referenceM, air }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = SourceDistance()
        on = try c.decodeIfPresent(Bool.self, forKey: .on) ?? d.on
        rolloffDB = try c.decodeIfPresent(Double.self, forKey: .rolloffDB) ?? d.rolloffDB
        referenceM = try c.decodeIfPresent(Double.self, forKey: .referenceM) ?? d.referenceM
        air = try c.decodeIfPresent(Double.self, forKey: .air) ?? d.air
    }
}
