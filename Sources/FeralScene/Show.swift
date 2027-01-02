import Foundation

// The show: one scene (sources, speakers, groups) plus the snapshots and cues that change it. It is
// saved as a .feralshow package (see ShowFile.swift): show.json holds the sources, groups, snapshots
// and cues; system.json holds the speakers, the system tech's layer that snapshots and cues never
// touch. Every object has a stable UUID, which the file uses for references, and a number for
// people and for OSC addresses, so renumbering never breaks a cue.

/// The schema the show and system files are written with. Older files are migrated on load; newer
/// ones are refused.
public let showSchema = 1

/// A group of sources, like a VCA: its gain adds to each member's and its mute mutes them all, and
/// with `linked` on the app moves its members together as a block. A source may be in several
/// groups; their gains add up.
public struct SourceGroup: Codable, Equatable, Identifiable {
    public var id: UUID
    public var number: Int
    public var name: String
    public var sources: [UUID]
    public var gainDB: Double
    public var mute: Bool
    /// Dragging one member moves the others by the same amount.
    public var linked: Bool
    /// "#RRGGBB" for the app; none picks one from the number.
    public var colour: String?
    /// A stereo source: two members, left then right, spread by an azimuth spacing.
    public var stereo: Bool
    /// A multichannel source (a 5.1 or 7.1.4 bed, an ambisonic stem): its members are its channels,
    /// in order (see Stems.swift). None for a stereo pair or a plain group.
    public var stem: Stem?

    public init(id: UUID = UUID(), number: Int, name: String, sources: [UUID] = [], gainDB: Double = 0,
                mute: Bool = false, linked: Bool = true, colour: String? = nil, stereo: Bool = false, stem: Stem? = nil) {
        self.id = id; self.number = number; self.name = name; self.sources = sources; self.gainDB = gainDB
        self.mute = mute; self.linked = linked; self.colour = colour; self.stereo = stereo; self.stem = stem
    }

    enum CodingKeys: String, CodingKey { case id, number, name, sources, gainDB, mute, linked, colour, stereo, stem }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        number = try c.decodeIfPresent(Int.self, forKey: .number) ?? 1
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Group"
        sources = try c.decodeIfPresent([UUID].self, forKey: .sources) ?? []
        gainDB = try c.decodeIfPresent(Double.self, forKey: .gainDB) ?? 0
        mute = try c.decodeIfPresent(Bool.self, forKey: .mute) ?? false
        linked = try c.decodeIfPresent(Bool.self, forKey: .linked) ?? true
        colour = try c.decodeIfPresent(String.self, forKey: .colour)
        stereo = try c.decodeIfPresent(Bool.self, forKey: .stereo) ?? false
        stem = try c.decodeIfPresent(Stem.self, forKey: .stem)
    }

    /// "2 Band".
    public var label: String { "\(number) \(name)" }
}

/// A source's send to one speaker group.
public struct GroupSend: Codable, Equatable, Hashable {
    public var group: UUID
    public var gainDB: Double

    public init(group: UUID, gainDB: Double = 0) {
        self.group = group; self.gainDB = gainDB
    }
}

/// A source: an engine input placed in the venue and sent to speaker groups.
public struct Source: Codable, Equatable, Identifiable {
    public var id: UUID
    public var number: Int
    public var name: String?
    /// Engine input, from 1.
    public var input: Int
    public var position: Position
    public var gainDB: Double
    public var mute: Bool
    /// Spread in degrees, for every algorithm.
    public var width: Double
    /// "#RRGGBB" for the app; none picks one from the number.
    public var colour: String?
    /// The groups it plays through, each at a send level. Empty: it plays nowhere.
    public var sends: [GroupSend]
    /// Send to the LFE speakers in dB; none sends nothing.
    public var lfeDB: Double?
    /// The channel EQ and compressor, before anything else (off when none).
    public var eq: SourceEQ?
    public var compressor: Compressor?
    /// The gate or expander, after trim and before the EQ (off when none).
    public var gate: SourceGate?
    /// At the very start: trim (±24 dB), polarity, and a delay (0 to 1000 ms) to line the source up
    /// with its acoustic sound.
    public var trimDB: Double
    public var invert: Bool
    public var delayMS: Double
    /// Level and air absorption with distance from the listener (off when none).
    public var distance: SourceDistance?
    /// The room it plays into, its send to the room's tail and its early reflections (off when none).
    public var reverb: SourceReverb?
    /// A room microphone (active acoustics): it is never played on the speakers, only into its
    /// room's tail at its reverb send (capped by engine.json's roomMicMaxSendDB), with no early
    /// reflections and no distance modelling. Its position is where the mic hangs (the virtual
    /// venue hears the room from there).
    public var roomMic: Bool
    /// A room mic's Early Matrix row: its crosspoints straight to speakers, each with a gain and a
    /// delay and no reverb (L-ISA Ambiance's early layer). Empty for other sources.
    public var early: [EarlyPath] = []
    /// A room mic's Early and Late buses (none: both at 0 dB and flat).
    public var buses: MicBuses?
    /// A room mic's role (none: room).
    public var micRole: MicRole?

    public init(id: UUID = UUID(), number: Int, name: String? = nil, input: Int, position: Position, gainDB: Double = 0,
                mute: Bool = false, width: Double = 0, colour: String? = nil, sends: [GroupSend] = [], lfeDB: Double? = nil,
                eq: SourceEQ? = nil, compressor: Compressor? = nil, trimDB: Double = 0, invert: Bool = false, delayMS: Double = 0,
                distance: SourceDistance? = nil, roomMic: Bool = false) {
        self.distance = distance
        self.roomMic = roomMic
        self.id = id; self.number = number; self.name = name; self.input = input; self.position = position
        self.gainDB = gainDB; self.mute = mute; self.width = width; self.colour = colour; self.sends = sends; self.lfeDB = lfeDB
        self.eq = eq; self.compressor = compressor; self.trimDB = trimDB; self.invert = invert; self.delayMS = delayMS
    }

    enum CodingKeys: String, CodingKey {
        case id, number, name, input, position, gainDB, mute, width, colour, sends, lfeDB, eq, compressor, trimDB, invert, delayMS,
             distance, reverb, gate, roomMic, early, buses, micRole
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        input = try c.decode(Int.self, forKey: .input)
        number = try c.decodeIfPresent(Int.self, forKey: .number) ?? input
        name = try c.decodeIfPresent(String.self, forKey: .name)
        position = try c.decode(Position.self, forKey: .position)
        gainDB = try c.decodeIfPresent(Double.self, forKey: .gainDB) ?? 0
        mute = try c.decodeIfPresent(Bool.self, forKey: .mute) ?? false
        width = try c.decodeIfPresent(Double.self, forKey: .width) ?? 0
        colour = try c.decodeIfPresent(String.self, forKey: .colour)
        sends = try c.decodeIfPresent([GroupSend].self, forKey: .sends) ?? []
        lfeDB = try c.decodeIfPresent(Double.self, forKey: .lfeDB)
        eq = try c.decodeIfPresent(SourceEQ.self, forKey: .eq)
        compressor = try c.decodeIfPresent(Compressor.self, forKey: .compressor)
        trimDB = try c.decodeIfPresent(Double.self, forKey: .trimDB) ?? 0
        invert = try c.decodeIfPresent(Bool.self, forKey: .invert) ?? false
        delayMS = try c.decodeIfPresent(Double.self, forKey: .delayMS) ?? 0
        distance = try c.decodeIfPresent(SourceDistance.self, forKey: .distance)
        reverb = try c.decodeIfPresent(SourceReverb.self, forKey: .reverb)
        gate = try c.decodeIfPresent(SourceGate.self, forKey: .gate)
        roomMic = try c.decodeIfPresent(Bool.self, forKey: .roomMic) ?? false
        early = try c.decodeIfPresent([EarlyPath].self, forKey: .early) ?? []
        buses = try c.decodeIfPresent(MicBuses.self, forKey: .buses)
        micRole = try c.decodeIfPresent(MicRole.self, forKey: .micRole)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(number, forKey: .number)
        try c.encodeIfPresent(name, forKey: .name)
        try c.encode(input, forKey: .input)
        try c.encode(position, forKey: .position)
        try c.encode(gainDB, forKey: .gainDB)
        try c.encode(mute, forKey: .mute)
        try c.encode(width, forKey: .width)
        try c.encodeIfPresent(colour, forKey: .colour)
        try c.encode(sends, forKey: .sends)
        try c.encodeIfPresent(lfeDB, forKey: .lfeDB)
        try c.encodeIfPresent(eq, forKey: .eq)
        try c.encodeIfPresent(compressor, forKey: .compressor)
        try c.encode(trimDB, forKey: .trimDB)
        try c.encode(invert, forKey: .invert)
        try c.encode(delayMS, forKey: .delayMS)
        try c.encodeIfPresent(distance, forKey: .distance)
        try c.encodeIfPresent(reverb, forKey: .reverb)
        try c.encodeIfPresent(gate, forKey: .gate)
        // Left out when off, so shows without room mics stay as they were.
        if roomMic { try c.encode(roomMic, forKey: .roomMic) }
        if !early.isEmpty { try c.encode(early, forKey: .early) }
        try c.encodeIfPresent(buses, forKey: .buses)
        try c.encodeIfPresent(micRole, forKey: .micRole)
    }

    /// "12 Vox" or "12".
    public var label: String { name.map { "\(number) \($0)" } ?? "\(number)" }
}

/// One Early Matrix crosspoint: a room mic straight to a speaker, at a gain and a delay.
public struct EarlyPath: Codable, Equatable, Hashable {
    public var speaker: UUID
    public var gainDB: Double
    public var delayMS: Double
    public var mute: Bool

    public init(speaker: UUID, gainDB: Double = 0, delayMS: Double = 0, mute: Bool = false) {
        self.speaker = speaker; self.gainDB = gainDB; self.delayMS = delayMS; self.mute = mute
    }

    enum CodingKeys: String, CodingKey { case speaker, gainDB, delayMS, mute }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        speaker = try c.decode(UUID.self, forKey: .speaker)
        gainDB = try c.decodeIfPresent(Double.self, forKey: .gainDB) ?? 0
        delayMS = try c.decodeIfPresent(Double.self, forKey: .delayMS) ?? 0
        mute = try c.decodeIfPresent(Bool.self, forKey: .mute) ?? false
    }

    /// The longest crosspoint delay, in milliseconds.
    public static let maxDelayMS = 500.0
}

/// A speaker and its system layer: alignment delay, EQ, trim, polarity, limiter and mute.
public struct Speaker: Codable, Equatable, Identifiable {
    public var id: UUID
    public var number: Int
    public var name: String?
    /// Engine output, from 1.
    public var output: Int
    public var position: Position
    /// A label for people: "K2", "sub", "front fill".
    public var type: String?
    public var delayMS: Double
    public var trimDB: Double
    public var invert: Bool
    public var mute: Bool
    public var eq: [EQBand]
    public var limiterDB: Double?
    public var limiterReleaseMS: Double
    /// The speaker set (TiMax speaker type) whose settings Robin Plus applies to it; none for no set.
    public var set: UUID?
    /// A layout's LFE speaker: the output group it was added with (it plays in the LFE group, not
    /// in that one), so deleting the group with its speakers takes it too.
    public var layoutGroup: UUID?

    public init(id: UUID = UUID(), number: Int, name: String? = nil, output: Int, position: Position, type: String? = nil,
                delayMS: Double = 0, trimDB: Double = 0, invert: Bool = false, mute: Bool = false, eq: [EQBand] = [],
                limiterDB: Double? = nil, limiterReleaseMS: Double = 200) {
        self.id = id; self.number = number; self.name = name; self.output = output; self.position = position
        self.type = type; self.delayMS = delayMS; self.trimDB = trimDB; self.invert = invert; self.mute = mute
        self.eq = eq; self.limiterDB = limiterDB; self.limiterReleaseMS = limiterReleaseMS
    }

    enum CodingKeys: String, CodingKey {
        case id, number, name, output, position, type, delayMS, trimDB, invert, mute, eq, limiterDB, limiterReleaseMS, set, layoutGroup
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        output = try c.decode(Int.self, forKey: .output)
        number = try c.decodeIfPresent(Int.self, forKey: .number) ?? output
        name = try c.decodeIfPresent(String.self, forKey: .name)
        position = try c.decode(Position.self, forKey: .position)
        type = try c.decodeIfPresent(String.self, forKey: .type)
        delayMS = try c.decodeIfPresent(Double.self, forKey: .delayMS) ?? 0
        trimDB = try c.decodeIfPresent(Double.self, forKey: .trimDB) ?? 0
        invert = try c.decodeIfPresent(Bool.self, forKey: .invert) ?? false
        mute = try c.decodeIfPresent(Bool.self, forKey: .mute) ?? false
        eq = try c.decodeIfPresent([EQBand].self, forKey: .eq) ?? []
        limiterDB = try c.decodeIfPresent(Double.self, forKey: .limiterDB)
        limiterReleaseMS = try c.decodeIfPresent(Double.self, forKey: .limiterReleaseMS) ?? 200
        set = try c.decodeIfPresent(UUID.self, forKey: .set)
        layoutGroup = try c.decodeIfPresent(UUID.self, forKey: .layoutGroup)
    }

    /// "3 Main L" or "3".
    public var label: String { name.map { "\(number) \($0)" } ?? "\(number)" }

    /// As the renderer takes it.
    public var config: SpeakerConfig {
        SpeakerConfig(output: output, name: name, position: position, delayMS: delayMS, trimDB: trimDB, invert: invert,
                      mute: mute, eq: eq, limiterDB: limiterDB, limiterReleaseMS: limiterReleaseMS)
    }
}

/// A speaker group and its renderer. Only the keys for its renderer are used (see GroupConfig).
public struct SpeakerGroup: Codable, Equatable, Identifiable {
    public var id: UUID
    public var number: Int
    public var name: String
    public var renderer: Renderer
    /// Its speakers, by id.
    public var speakers: [UUID]
    public var gainDB: Double
    /// Per-speaker level in the group, by speaker id.
    public var weightsDB: [String: Double]
    public var colour: String?
    public var precedenceMS: Double
    public var rolloff: Double
    public var referenceDistance: Double?
    public var distanceOffset: Double?
    public var reference: Position?
    public var dimensions: Int?
    public var blur: Double
    public var rolloffDB: Double
    /// KNN: K, how many of the nearest speakers may play.
    public var neighbours: Int
    /// KNN: degrees from the nearest speaker within which the others play.
    public var spread: Double
    /// SPCAP: the cardioid's exponent, 1 or more.
    public var tightness: Double
    /// Pan: how far a source halfway between two speakers is down in each, in dB (3 constant power,
    /// 4.5, 6 linear).
    public var panLawDB: Double
    /// Robin Plus: calculate each speaker's delay (off: no delay but the sets' over-delays).
    public var calculateDelays: Bool
    /// Robin Plus: calculate each speaker's level (off: every speaker at fixedLevelDB, with its trim).
    public var calculateLevels: Bool
    public var fixedLevelDB: Double
    /// Ambisonic stems decode straight onto this group's speakers (energy-preserving), not through
    /// virtual speakers and the group's panner: for an even sphere.
    public var directAmbisonics: Bool

    public init(id: UUID = UUID(), number: Int, name: String, renderer: Renderer, speakers: [UUID], gainDB: Double = 0,
                weightsDB: [String: Double] = [:], colour: String? = nil, precedenceMS: Double = 10, rolloff: Double = 1,
                referenceDistance: Double? = nil, distanceOffset: Double? = nil, reference: Position? = nil,
                dimensions: Int? = nil, blur: Double = 0.5, rolloffDB: Double = 6, neighbours: Int = 3, spread: Double = 30,
                tightness: Double = 1, panLawDB: Double = 3) {
        self.neighbours = neighbours; self.spread = spread; self.tightness = tightness; self.panLawDB = panLawDB
        calculateDelays = true; calculateLevels = true; fixedLevelDB = 0; directAmbisonics = false
        self.id = id; self.number = number; self.name = name; self.renderer = renderer; self.speakers = speakers
        self.gainDB = gainDB; self.weightsDB = weightsDB; self.colour = colour; self.precedenceMS = precedenceMS
        self.rolloff = rolloff; self.referenceDistance = referenceDistance; self.distanceOffset = distanceOffset
        self.reference = reference; self.dimensions = dimensions; self.blur = blur; self.rolloffDB = rolloffDB
    }

    enum CodingKeys: String, CodingKey {
        case id, number, name, renderer, speakers, gainDB, weightsDB, colour, precedenceMS, rolloff, referenceDistance,
             distanceOffset, reference, dimensions, blur, rolloffDB, neighbours, spread, tightness, panLawDB,
             calculateDelays, calculateLevels, fixedLevelDB, directAmbisonics
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = SpeakerGroup(number: 0, name: "", renderer: .delay, speakers: [])
        id = try c.decode(UUID.self, forKey: .id)
        number = try c.decode(Int.self, forKey: .number)
        name = try c.decode(String.self, forKey: .name)
        renderer = try c.decode(Renderer.self, forKey: .renderer)
        speakers = try c.decodeIfPresent([UUID].self, forKey: .speakers) ?? []
        gainDB = try c.decodeIfPresent(Double.self, forKey: .gainDB) ?? d.gainDB
        weightsDB = try c.decodeIfPresent([String: Double].self, forKey: .weightsDB) ?? d.weightsDB
        colour = try c.decodeIfPresent(String.self, forKey: .colour)
        precedenceMS = try c.decodeIfPresent(Double.self, forKey: .precedenceMS) ?? d.precedenceMS
        rolloff = try c.decodeIfPresent(Double.self, forKey: .rolloff) ?? d.rolloff
        referenceDistance = try c.decodeIfPresent(Double.self, forKey: .referenceDistance)
        distanceOffset = try c.decodeIfPresent(Double.self, forKey: .distanceOffset)
        reference = try c.decodeIfPresent(Position.self, forKey: .reference)
        dimensions = try c.decodeIfPresent(Int.self, forKey: .dimensions)
        blur = try c.decodeIfPresent(Double.self, forKey: .blur) ?? d.blur
        rolloffDB = try c.decodeIfPresent(Double.self, forKey: .rolloffDB) ?? d.rolloffDB
        neighbours = try c.decodeIfPresent(Int.self, forKey: .neighbours) ?? d.neighbours
        spread = try c.decodeIfPresent(Double.self, forKey: .spread) ?? d.spread
        tightness = try c.decodeIfPresent(Double.self, forKey: .tightness) ?? d.tightness
        panLawDB = try c.decodeIfPresent(Double.self, forKey: .panLawDB) ?? d.panLawDB
        calculateDelays = try c.decodeIfPresent(Bool.self, forKey: .calculateDelays) ?? true
        calculateLevels = try c.decodeIfPresent(Bool.self, forKey: .calculateLevels) ?? true
        fixedLevelDB = try c.decodeIfPresent(Double.self, forKey: .fixedLevelDB) ?? 0
        directAmbisonics = try c.decodeIfPresent(Bool.self, forKey: .directAmbisonics) ?? false
    }
}

/// How a fade moves from the old value to the new one over its time.
public enum FadeCurve: String, Codable, CaseIterable, Equatable {
    /// Straight.
    case linear
    /// Starts and ends gently.
    case sCurve
    /// Starts slowly and finishes fast.
    case exponential

    /// The fraction of the way from old to new at a fraction `t` (0 to 1) of the fade's time.
    public func apply(_ t: Double) -> Double {
        let t = min(max(t, 0), 1)
        switch self {
        case .linear: return t
        case .sCurve: return 0.5 - 0.5 * cos(Double.pi * t)
        case .exponential: return (pow(2, 10 * t) - 1) / 1023
        }
    }
}

/// Some or all of a source's live values: what a snapshot stores and what a move or fade step changes.
/// A missing value is left as it is.
public struct SourceValues: Codable, Equatable {
    public var position: Position?
    public var gainDB: Double?
    public var mute: Bool?
    public var width: Double?
    public var sends: [GroupSend]?
    public var lfeDB: Double?
    /// True turns the LFE send off (lfeDB is then ignored).
    public var lfeOff: Bool?
    public var eq: SourceEQ?
    public var compressor: Compressor?
    public var trimDB: Double?
    public var invert: Bool?
    public var delayMS: Double?
    public var distance: SourceDistance?
    /// The room, its send and early reflections (SourceReverb.off for none).
    public var reverb: SourceReverb?
    public var gate: SourceGate?

    public init(position: Position? = nil, gainDB: Double? = nil, mute: Bool? = nil, width: Double? = nil,
                sends: [GroupSend]? = nil, lfeDB: Double? = nil, lfeOff: Bool? = nil,
                eq: SourceEQ? = nil, compressor: Compressor? = nil, trimDB: Double? = nil, invert: Bool? = nil,
                delayMS: Double? = nil, distance: SourceDistance? = nil, reverb: SourceReverb? = nil, gate: SourceGate? = nil) {
        self.gate = gate
        self.distance = distance
        self.reverb = reverb
        self.position = position; self.gainDB = gainDB; self.mute = mute; self.width = width
        self.sends = sends; self.lfeDB = lfeDB; self.lfeOff = lfeOff
        self.eq = eq; self.compressor = compressor; self.trimDB = trimDB; self.invert = invert; self.delayMS = delayMS
    }

    /// These values with `newer`'s on top.
    public func merged(with newer: SourceValues) -> SourceValues {
        var v = self
        if let p = newer.position { v.position = p }
        if let g = newer.gainDB { v.gainDB = g }
        if let m = newer.mute { v.mute = m }
        if let w = newer.width { v.width = w }
        if let s = newer.sends { v.sends = s }
        if let e = newer.eq { v.eq = e }
        if let c = newer.compressor { v.compressor = c }
        if let t = newer.trimDB { v.trimDB = t }
        if let i = newer.invert { v.invert = i }
        if let d = newer.delayMS { v.delayMS = d }
        if let d = newer.distance { v.distance = d }
        if let r = newer.reverb { v.reverb = r }
        if let g = newer.gate { v.gate = g }
        if newer.lfeOff == true { v.lfeOff = true; v.lfeDB = nil } else if let l = newer.lfeDB { v.lfeDB = l; v.lfeOff = nil }
        return v
    }

    public var isEmpty: Bool { self == SourceValues() }
}

/// New values for one source.
public struct SourceUpdate: Codable, Equatable {
    public var id: UUID
    public var values: SourceValues

    public init(id: UUID, values: SourceValues) {
        self.id = id; self.values = values
    }
}

/// The source values a snapshot can store.
public enum SnapshotField: String, Codable, CaseIterable, Equatable {
    case position, gain, mute, width, sends, lfe
    /// Trim, polarity and input delay.
    case input
    case gate, eq, compressor
    /// Level and air absorption with distance.
    case distance
    /// The room, the send to it and the early reflections.
    case reverb
    /// Every room's sound (decay, size, levels, walls, mute), not per source: see Snapshot.rooms.
    case rooms

    /// The fields a set of stored values holds.
    public static func present(in v: SourceValues) -> Set<SnapshotField> {
        var f = Set<SnapshotField>()
        if v.position != nil { f.insert(.position) }
        if v.gainDB != nil { f.insert(.gain) }
        if v.mute != nil { f.insert(.mute) }
        if v.width != nil { f.insert(.width) }
        if v.sends != nil { f.insert(.sends) }
        if v.lfeDB != nil || v.lfeOff != nil { f.insert(.lfe) }
        if v.trimDB != nil || v.invert != nil || v.delayMS != nil { f.insert(.input) }
        if v.gate != nil { f.insert(.gate) }
        if v.eq != nil { f.insert(.eq) }
        if v.compressor != nil { f.insert(.compressor) }
        if v.distance != nil { f.insert(.distance) }
        if v.reverb != nil { f.insert(.reverb) }
        return f
    }

    /// Copies this field from `all` into `v`, or clears it from `v`.
    public func copy(from all: SourceValues, into v: inout SourceValues, _ on: Bool = true) {
        switch self {
        case .position: v.position = on ? all.position : nil
        case .gain: v.gainDB = on ? all.gainDB : nil
        case .mute: v.mute = on ? all.mute : nil
        case .width: v.width = on ? all.width : nil
        case .sends: v.sends = on ? all.sends : nil
        case .lfe: v.lfeDB = on ? all.lfeDB : nil; v.lfeOff = on ? all.lfeOff : nil
        case .input: v.trimDB = on ? all.trimDB : nil; v.invert = on ? all.invert : nil; v.delayMS = on ? all.delayMS : nil
        case .gate: v.gate = on ? all.gate : nil
        case .eq: v.eq = on ? all.eq : nil
        case .compressor: v.compressor = on ? all.compressor : nil
        case .distance: v.distance = on ? all.distance : nil
        case .reverb: v.reverb = on ? all.reverb : nil
        case .rooms: break
        }
    }
}

/// Stored source values, recalled with a fade. It holds only what its scope included when stored:
/// some sources, and for each some fields.
public struct Snapshot: Codable, Equatable, Identifiable {
    public var id: UUID
    public var number: Int
    public var name: String
    /// The fade a recall takes when the cue or command gives none.
    public var fadeSeconds: Double
    public var curve: FadeCurve
    public var sources: [SourceUpdate]
    /// The rooms' sound, when it stores rooms (empty: a recall leaves the rooms as they are).
    public var rooms: [RoomValues]
    /// The Master and Reverb faders, stored with the rooms (none: a recall leaves them as they are).
    public var mix: Mix?

    public init(id: UUID = UUID(), number: Int, name: String, fadeSeconds: Double = 0, curve: FadeCurve = .linear,
                sources: [SourceUpdate] = [], rooms: [RoomValues] = [], mix: Mix? = nil) {
        self.id = id; self.number = number; self.name = name; self.fadeSeconds = fadeSeconds
        self.curve = curve; self.sources = sources; self.rooms = rooms; self.mix = mix
    }

    enum CodingKeys: String, CodingKey { case id, number, name, fadeSeconds, curve, sources, rooms, mix }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        number = try c.decode(Int.self, forKey: .number)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Snapshot \(number)"
        fadeSeconds = try c.decodeIfPresent(Double.self, forKey: .fadeSeconds) ?? 0
        curve = try c.decodeIfPresent(FadeCurve.self, forKey: .curve) ?? .linear
        sources = try c.decodeIfPresent([SourceUpdate].self, forKey: .sources) ?? []
        rooms = try c.decodeIfPresent([RoomValues].self, forKey: .rooms) ?? []
        mix = try c.decodeIfPresent(Mix.self, forKey: .mix)
    }

    /// "3 Act 1 open".
    public var label: String { "\(number) \(name)" }
}

/// What to store in a snapshot: an id and number for it, and its scope.
public struct SnapshotCapture: Codable, Equatable {
    /// An existing snapshot's id updates it; a new one adds a snapshot.
    public var id: UUID
    public var number: Int
    public var name: String
    /// None: every source.
    public var sources: [UUID]?
    /// None: every field.
    public var fields: [SnapshotField]?
    public var fadeSeconds: Double
    public var curve: FadeCurve
    /// The rooms it stores when the fields include rooms; none: every room.
    public var rooms: [UUID]?

    public init(id: UUID = UUID(), number: Int, name: String, sources: [UUID]? = nil, fields: [SnapshotField]? = nil,
                fadeSeconds: Double = 0, curve: FadeCurve = .linear, rooms: [UUID]? = nil) {
        self.id = id; self.number = number; self.name = name; self.sources = sources; self.fields = fields
        self.fadeSeconds = fadeSeconds; self.curve = curve; self.rooms = rooms
    }
}

/// A cue in the show's cue list, numbered like QLab's ("12", "12.5").
public struct Cue: Codable, Equatable, Identifiable {
    public var id: UUID
    public var number: String
    public var name: String?
    /// The snapshot it recalls; none makes it a marker that only moves the list on.
    public var snapshot: UUID?
    /// None: the snapshot's own fade time.
    public var fadeSeconds: Double?
    public var curve: FadeCurve?
    /// Go to the next cue as soon as this one's fade is over.
    public var autoFollow: Bool
    /// Hand the snapshot's sources back to cues first, so it moves them even where QLab or tracking
    /// had taken them over (see PositionOwner).
    public var reclaim: Bool
    /// Motion to play or stop when the cue runs (after its snapshot starts): scenes, clips, tracks.
    public var motion: [MotionAction]

    public init(id: UUID = UUID(), number: String, name: String? = nil, snapshot: UUID? = nil, fadeSeconds: Double? = nil,
                curve: FadeCurve? = nil, autoFollow: Bool = false, reclaim: Bool = false, motion: [MotionAction] = []) {
        self.id = id; self.number = number; self.name = name; self.snapshot = snapshot; self.fadeSeconds = fadeSeconds
        self.curve = curve; self.autoFollow = autoFollow; self.reclaim = reclaim; self.motion = motion
    }

    enum CodingKeys: String, CodingKey { case id, number, name, snapshot, fadeSeconds, curve, autoFollow, reclaim, motion }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        if let n = try? c.decode(Double.self, forKey: .number) {
            number = n == n.rounded() ? String(Int(n)) : String(n)
        } else {
            number = try c.decode(String.self, forKey: .number)
        }
        name = try c.decodeIfPresent(String.self, forKey: .name)
        snapshot = try c.decodeIfPresent(UUID.self, forKey: .snapshot)
        fadeSeconds = try c.decodeIfPresent(Double.self, forKey: .fadeSeconds)
        curve = try c.decodeIfPresent(FadeCurve.self, forKey: .curve)
        autoFollow = try c.decodeIfPresent(Bool.self, forKey: .autoFollow) ?? false
        reclaim = try c.decodeIfPresent(Bool.self, forKey: .reclaim) ?? false
        motion = try c.decodeIfPresent([MotionAction].self, forKey: .motion) ?? []
    }

    /// The number as a value to sort by: "12.5" after "12" and before "13".
    public var order: Double { Double(number) ?? .infinity }

    /// "12.5 Storm" or "12.5".
    public var label: String { name.map { "\(number) \($0)" } ?? number }
}

/// show.json: the sources, groups, snapshots and cues, and how OSC, MIDI and consoles drive them.
public struct Show: Codable, Equatable {
    public var schema: Int
    public var name: String
    public var sources: [Source]
    /// Groups of sources (VCA-like level and mute, moving together).
    public var sourceGroups: [SourceGroup]
    public var groups: [SpeakerGroup]
    public var snapshots: [Snapshot]
    public var cues: [Cue]
    public var control: ControlSettings
    /// The reverb's rooms (up to Room.maxRooms).
    public var rooms: [Room]
    /// Motion clips, their tempo and timecode triggers.
    public var motion: MotionSettings
    /// Mutes every room mic's Early Matrix (left out of the file when off).
    public var earlyMute: Bool? = nil
    /// The Master and Reverb faders (left out of the file at their defaults).
    public var mix: Mix? = nil
    /// Active acoustics calibration: the mics' shared EQs and gain, the lock, what was measured.
    public var calibration: Calibration? = nil

    public init(name: String, sources: [Source] = [], groups: [SpeakerGroup] = [], snapshots: [Snapshot] = [],
                cues: [Cue] = [], control: ControlSettings = ControlSettings(), rooms: [Room] = [],
                motion: MotionSettings = MotionSettings()) {
        schema = showSchema
        self.name = name; self.sources = sources; self.groups = groups; self.snapshots = snapshots; self.cues = cues
        self.control = control
        self.rooms = rooms
        self.motion = motion
        sourceGroups = []
    }

    enum CodingKeys: String, CodingKey { case schema, name, sources, sourceGroups, groups, snapshots, cues, control, rooms, motion, earlyMute, mix, calibration }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schema = try c.decodeIfPresent(Int.self, forKey: .schema) ?? showSchema
        guard schema <= showSchema else {
            throw ConfigError("show.json has schema \(schema), but this Feral reads up to \(showSchema): update Feral")
        }
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? "Untitled"
        sources = try c.decodeIfPresent([Source].self, forKey: .sources) ?? []
        sourceGroups = try c.decodeIfPresent([SourceGroup].self, forKey: .sourceGroups) ?? []
        groups = try c.decodeIfPresent([SpeakerGroup].self, forKey: .groups) ?? []
        snapshots = try c.decodeIfPresent([Snapshot].self, forKey: .snapshots) ?? []
        cues = try c.decodeIfPresent([Cue].self, forKey: .cues) ?? []
        control = try c.decodeIfPresent(ControlSettings.self, forKey: .control) ?? ControlSettings()
        rooms = try c.decodeIfPresent([Room].self, forKey: .rooms) ?? []
        motion = try c.decodeIfPresent(MotionSettings.self, forKey: .motion) ?? MotionSettings()
        earlyMute = try c.decodeIfPresent(Bool.self, forKey: .earlyMute)
        mix = try c.decodeIfPresent(Mix.self, forKey: .mix)
        calibration = try c.decodeIfPresent(Calibration.self, forKey: .calibration)
        // Migrations from older schemas go here, oldest first.
        schema = showSchema
    }
}

/// The listening point: where it is in the speakers' coordinates and which way it faces. Sources'
/// azimuth, elevation and distance are measured from it; azimuth 0 is the way it faces.
public struct Listener: Codable, Equatable {
    public var position: Position
    /// The direction azimuth 0 points, in degrees from +y (down the plan, towards the audience),
    /// positive towards -x; 180 faces the stage, the default.
    public var facing: Double

    public init(position: Position = Position(0, 0, 1.2), facing: Double = 180) {
        self.position = position; self.facing = facing
    }

    /// At the speakers' centre in plan, at ear height (1.2 m).
    public static func centre(of speakers: [Speaker]) -> Listener {
        guard !speakers.isEmpty else { return Listener() }
        let n = Double(speakers.count)
        let x = speakers.map(\.position.x).reduce(0, +) / n, y = speakers.map(\.position.y).reduce(0, +) / n
        return Listener(position: Position((x * 100).rounded() / 100, (y * 100).rounded() / 100, 1.2))
    }

    enum CodingKeys: String, CodingKey { case position, facing }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        position = try c.decodeIfPresent(Position.self, forKey: .position) ?? Position(0, 0, 1.2)
        facing = try c.decodeIfPresent(Double.self, forKey: .facing) ?? 180
    }
}

/// How the LFE group feeds its subs from each source's LFE send.
public enum LFEMode: String, Codable, Equatable, CaseIterable {
    /// Every sub at the same level and no delay of its own: the array's own trims and delays (arc,
    /// end-fire, cardioid) shape the coverage. The default.
    case equal
    /// Level and delay from the source's position, as a Delay group does.
    case delay
    /// Level from each sub's distance to the source, as a DBAP group does.
    case dbap
    /// Left to right across the subs with a pan law, as a console's pan pot does (a left and a
    /// right sub stack, or L, C and R).
    case pan
}

/// system.json: the speakers and which of them take the sources' LFE sends.
public struct SystemLayer: Codable, Equatable {
    public var schema: Int
    public var speakers: [Speaker]
    /// The speakers a source's lfeDB send feeds: the LFE group, which is always there.
    public var lfeSpeakers: [UUID]
    /// How the LFE group feeds them, and its level (added to every source's LFE send).
    public var lfeMode: LFEMode
    public var lfeGainDB: Double
    /// The listening point that sources' azimuth, elevation and distance are measured from, in the
    /// speakers' coordinates.
    public var listener: Listener
    /// Where the audience is (areas on the plan), which Robin Plus groups time their speakers from.
    public var audience: [AudienceArea]
    /// Speaker sets (TiMax speaker types) for Robin Plus.
    public var speakerSets: [SpeakerSet]

    /// No listener: one at the speakers' centre in plan, at ear height (where VBAP panned from before
    /// there was a listener).
    public init(speakers: [Speaker] = [], lfeSpeakers: [UUID] = [], listener: Listener? = nil) {
        schema = showSchema
        self.speakers = speakers; self.lfeSpeakers = lfeSpeakers
        self.listener = listener ?? Listener.centre(of: speakers)
        lfeMode = .equal
        lfeGainDB = 0
        audience = []
        speakerSets = []
    }

    enum CodingKeys: String, CodingKey { case schema, speakers, lfeSpeakers, listener, lfeMode, lfeGainDB, audience, speakerSets }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schema = try c.decodeIfPresent(Int.self, forKey: .schema) ?? showSchema
        guard schema <= showSchema else {
            throw ConfigError("system.json has schema \(schema), but this Feral reads up to \(showSchema): update Feral")
        }
        speakers = try c.decodeIfPresent([Speaker].self, forKey: .speakers) ?? []
        lfeSpeakers = try c.decodeIfPresent([UUID].self, forKey: .lfeSpeakers) ?? []
        listener = try c.decodeIfPresent(Listener.self, forKey: .listener) ?? Listener.centre(of: speakers)
        lfeMode = try c.decodeIfPresent(LFEMode.self, forKey: .lfeMode) ?? .equal
        lfeGainDB = try c.decodeIfPresent(Double.self, forKey: .lfeGainDB) ?? 0
        audience = try c.decodeIfPresent([AudienceArea].self, forKey: .audience) ?? []
        speakerSets = try c.decodeIfPresent([SpeakerSet].self, forKey: .speakerSets) ?? []
        schema = showSchema
    }
}
