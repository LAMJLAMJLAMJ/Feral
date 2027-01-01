import Foundation

/// The show's two global faders, as on L-ISA's processor: Master over every speaker, Reverb over
/// every room's tail and every reflection. Room mics' sends and Early Matrix are not reverb here:
/// the Reverb fader leaves the regenerative loop where it is (in a room that room mics feed, it
/// scales the ordinary sources' sends instead of the room's output).
public struct Mix: Codable, Equatable {
    public var masterDB: Double
    public var masterMute: Bool
    public var reverbDB: Double
    public var reverbMute: Bool

    public static let range: ClosedRange<Double> = -80...10

    public init(masterDB: Double = 0, masterMute: Bool = false, reverbDB: Double = 0, reverbMute: Bool = false) {
        self.masterDB = masterDB; self.masterMute = masterMute; self.reverbDB = reverbDB; self.reverbMute = reverbMute
    }

    enum CodingKeys: String, CodingKey { case masterDB, masterMute, reverbDB, reverbMute }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        masterDB = try c.decodeIfPresent(Double.self, forKey: .masterDB) ?? 0
        masterMute = try c.decodeIfPresent(Bool.self, forKey: .masterMute) ?? false
        reverbDB = try c.decodeIfPresent(Double.self, forKey: .reverbDB) ?? 0
        reverbMute = try c.decodeIfPresent(Bool.self, forKey: .reverbMute) ?? false
    }

    /// Linear gains (0 when muted or at the bottom of the fader).
    public var masterGain: Double { masterMute || masterDB <= Self.range.lowerBound ? 0 : pow(10, masterDB / 20) }
    public var reverbGain: Double { reverbMute || reverbDB <= Self.range.lowerBound ? 0 : pow(10, reverbDB / 20) }

    func check() throws {
        guard masterDB.isFinite, Self.range.contains(masterDB), reverbDB.isFinite, Self.range.contains(reverbDB) else {
            throw ConfigError("the Master and Reverb faders must be from \(Self.range.lowerBound) to \(Self.range.upperBound) dB")
        }
    }

    /// A fraction `t` of the way to `b` (levels in dB; a mute changes at the end, an unmute at once).
    public func fading(to b: Mix, at t: Double) -> Mix {
        if t >= 1 { return b }
        var m = self
        m.masterDB += (b.masterDB - masterDB) * t
        m.reverbDB += (b.reverbDB - reverbDB) * t
        if !b.masterMute { m.masterMute = false }
        if !b.reverbMute { m.reverbMute = false }
        return m
    }
}
