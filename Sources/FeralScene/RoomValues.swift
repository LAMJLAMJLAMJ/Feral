import Foundation

/// A room's sound as a snapshot stores it: everything but its name, colour, place and speakers.
/// Recalled with a fade like a source's values.
public struct RoomValues: Codable, Equatable {
    public var id: UUID
    public var mute: Bool
    public var width: Double
    public var depth: Double
    public var height: Double
    public var decayS: Double
    public var lowDecay: Double
    public var highDecay: Double
    public var predelayMS: Double
    public var levelDB: Double
    public var earlyDB: Double
    public var absorption: Double
    public var diffusion: Double
    public var modulation: Double
    public var late: LateSettings
    public var cluster: ClusterSettings?

    enum CodingKeys: String, CodingKey {
        case id, mute, width, depth, height, decayS, lowDecay, highDecay, predelayMS, levelDB, earlyDB, absorption, diffusion,
             modulation, late, cluster
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        mute = try c.decode(Bool.self, forKey: .mute)
        width = try c.decode(Double.self, forKey: .width)
        depth = try c.decode(Double.self, forKey: .depth)
        height = try c.decode(Double.self, forKey: .height)
        decayS = try c.decode(Double.self, forKey: .decayS)
        lowDecay = try c.decode(Double.self, forKey: .lowDecay)
        highDecay = try c.decode(Double.self, forKey: .highDecay)
        predelayMS = try c.decode(Double.self, forKey: .predelayMS)
        levelDB = try c.decode(Double.self, forKey: .levelDB)
        earlyDB = try c.decode(Double.self, forKey: .earlyDB)
        absorption = try c.decode(Double.self, forKey: .absorption)
        diffusion = try c.decode(Double.self, forKey: .diffusion)
        modulation = try c.decode(Double.self, forKey: .modulation)
        late = try c.decodeIfPresent(LateSettings.self, forKey: .late) ?? LateSettings()
        cluster = try c.decodeIfPresent(ClusterSettings.self, forKey: .cluster)
    }

    public init(_ r: Room) {
        id = r.id; mute = r.mute; width = r.width; depth = r.depth; height = r.height
        decayS = r.decayS; lowDecay = r.lowDecay; highDecay = r.highDecay; predelayMS = r.predelayMS
        levelDB = r.levelDB; earlyDB = r.earlyDB; absorption = r.absorption; diffusion = r.diffusion; modulation = r.modulation
        late = r.late
        cluster = r.cluster
    }

    /// `room` with these values (its name, colour, place and speakers kept).
    public func applied(to room: Room) -> Room {
        var r = room
        r.mute = mute; r.width = width; r.depth = depth; r.height = height
        r.decayS = decayS; r.lowDecay = lowDecay; r.highDecay = highDecay; r.predelayMS = predelayMS
        r.levelDB = levelDB; r.earlyDB = earlyDB; r.absorption = absorption; r.diffusion = diffusion; r.modulation = modulation
        r.late = late
        r.cluster = cluster
        return r
    }

    /// These values a fraction `t` (after the curve) of the way to `b`: sizes and decays move
    /// geometrically, the rest in a straight line (levels in dB); a room being unmuted unmutes at the
    /// start, one being muted mutes at the end.
    public func fading(to b: RoomValues, at t: Double) -> RoomValues {
        if t >= 1 { return b }
        func lerp(_ x: Double, _ y: Double) -> Double { x + (y - x) * t }
        func glide(_ x: Double, _ y: Double) -> Double { x > 0 && y > 0 ? x * pow(y / x, t) : lerp(x, y) }
        var v = b
        v.mute = mute && b.mute
        v.width = glide(width, b.width); v.depth = glide(depth, b.depth); v.height = glide(height, b.height)
        v.decayS = glide(decayS, b.decayS); v.lowDecay = glide(lowDecay, b.lowDecay); v.highDecay = glide(highDecay, b.highDecay)
        v.predelayMS = lerp(predelayMS, b.predelayMS)
        v.levelDB = lerp(levelDB, b.levelDB); v.earlyDB = lerp(earlyDB, b.earlyDB)
        v.absorption = lerp(absorption, b.absorption); v.diffusion = lerp(diffusion, b.diffusion)
        v.modulation = lerp(modulation, b.modulation)
        v.late = late.fading(to: b.late, at: t)
        // A cluster turning on starts at -60 dB, one turning off goes out at the end.
        switch (cluster, b.cluster) {
        case let (x?, y?): v.cluster = x.fading(to: y, at: t)
        case (nil, let y?): v.cluster = ClusterSettings(gainDB: -60, volumeM3: y.volumeM3, diffusion: y.diffusion).fading(to: y, at: t)
        case (let x?, nil): v.cluster = x
        case (nil, nil): v.cluster = nil
        }
        return v
    }
}

// MARK: - Perceptual controls

/// A room described by how it sounds rather than how it is built, each 0 to 100. Every one is a view
/// of the room's own settings (so presets, snapshots and OSC all stay in step): moving one changes
/// the settings behind it.
extension Room {
    public enum Perceptual: String, CaseIterable, Codable {
        /// How big the room sounds: its volume, 30 m³ to 300 000 m³, keeping its proportions. It sets
        /// how far apart the reflections are and how dense the tail grows.
        case size
        /// How long it rings: the mid decay, 0.2 to 12 s.
        case reverberance
        /// How heavy (warm, boomy) the tail is: the low decay, 0.5× to 2.5× the mids.
        case heaviness
        /// How live (bright, hard) the room is: the high decay, 0.15× to 1.2× the mids, and walls from
        /// soft to hard.
        case liveness
        /// How present the room is around the sources: the early reflections' level, -24 to +6 dB.
        case presence
        /// How much the tail surrounds the listener: its level, -30 to +6 dB.
        case envelopment

        public var title: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
    }

    private static let volumeRange = (30.0, 300_000.0)

    /// A perceptual control's value, 0 to 100.
    public func perceptual(_ p: Perceptual) -> Double {
        func logScale(_ x: Double, _ lo: Double, _ hi: Double) -> Double { 100 * log(max(x, 1e-9) / lo) / log(hi / lo) }
        let v: Double
        switch p {
        case .size: v = logScale(width * depth * height, Room.volumeRange.0, Room.volumeRange.1)
        case .reverberance: v = logScale(decayS, 0.2, 12)
        case .heaviness: v = logScale(lowDecay, 0.5, 2.5)
        case .liveness: v = logScale(highDecay, 0.15, 1.2)
        case .presence: v = (earlyDB + 24) / 30 * 100
        case .envelopment: v = (levelDB + 30) / 36 * 100
        }
        return min(max(v, 0), 100)
    }

    /// This room with a perceptual control set to `value` (0 to 100).
    public func with(_ p: Perceptual, _ value: Double) -> Room {
        let x = min(max(value.isFinite ? value : 0, 0), 100) / 100
        func logValue(_ lo: Double, _ hi: Double) -> Double { lo * pow(hi / lo, x) }
        var r = self
        switch p {
        case .size:
            let (lo, hi) = Room.volumeRange
            let k = cbrt(logValue(lo, hi) / max(width * depth * height, 1e-9))
            r.width = min(max(width * k, 1), 500)
            r.depth = min(max(depth * k, 1), 500)
            r.height = min(max(height * k, 1), 200)
        case .reverberance: r.decayS = logValue(0.2, 12)
        case .heaviness: r.lowDecay = logValue(0.5, 2.5)
        case .liveness:
            r.highDecay = logValue(0.15, 1.2)
            r.absorption = 0.6 - 0.5 * x
        case .presence: r.earlyDB = -24 + 30 * x
        case .envelopment: r.levelDB = -30 + 36 * x
        }
        return r
    }
}
