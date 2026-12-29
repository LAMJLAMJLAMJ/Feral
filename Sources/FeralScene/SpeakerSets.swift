import FeralCore
import Foundation

/// A speaker set (TiMax's speaker type): settings that Robin Plus applies to every speaker in it,
/// on top of its group's. Settings go by set, not by speaker; a speaker is in one set or none.
public struct SpeakerSet: Codable, Equatable, Identifiable {
    public var id: UUID
    public var number: Int
    public var name: String
    /// dB less per doubling of the source's distance (beyond the reference distance), in place of
    /// the group's roll-off. None: the group's roll-off.
    public var distanceDB: Double?
    /// dB less per degree between the source and the speaker, seen from the listener (or the
    /// group's own listening point).
    public var angleDB: Double
    /// Mix-minus: dB less per millisecond the speaker would have to play early to be in time with
    /// the source, so speakers a live source has walked past fade away. Needs a fixed distance
    /// offset (0 for a live source); with the automatic offset no speaker is ever early.
    public var mixMinusDB: Double
    /// More delay on every speaker in the set, beyond what is calculated, to help the source's image.
    public var overDelayMS: Double

    public init(id: UUID = UUID(), number: Int, name: String, distanceDB: Double? = nil, angleDB: Double = 0,
                mixMinusDB: Double = 0, overDelayMS: Double = 0) {
        self.id = id; self.number = number; self.name = name; self.distanceDB = distanceDB
        self.angleDB = angleDB; self.mixMinusDB = mixMinusDB; self.overDelayMS = overDelayMS
    }

    enum CodingKeys: String, CodingKey { case id, number, name, distanceDB, angleDB, mixMinusDB, overDelayMS }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        number = try c.decodeIfPresent(Int.self, forKey: .number) ?? 0
        name = try c.decode(String.self, forKey: .name)
        distanceDB = try c.decodeIfPresent(Double.self, forKey: .distanceDB)
        angleDB = try c.decodeIfPresent(Double.self, forKey: .angleDB) ?? 0
        mixMinusDB = try c.decodeIfPresent(Double.self, forKey: .mixMinusDB) ?? 0
        overDelayMS = try c.decodeIfPresent(Double.self, forKey: .overDelayMS) ?? 0
    }

    /// "2 Frontal".
    public var label: String { "\(number) \(name)" }

    public func check() throws {
        guard !name.isEmpty else { throw ConfigError("a speaker set needs a name") }
        if let d = distanceDB, !(0...24).contains(d) { throw ConfigError("speaker set \(name): distance must be from 0 to 24 dB per doubling") }
        guard (0...10).contains(angleDB) else { throw ConfigError("speaker set \(name): angle must be from 0 to 10 dB per degree") }
        guard (0...20).contains(mixMinusDB) else { throw ConfigError("speaker set \(name): mix-minus must be from 0 to 20 dB per ms") }
        guard (0...200).contains(overDelayMS) else { throw ConfigError("speaker set \(name): over-delay must be from 0 to 200 ms") }
    }

    /// As feral_robin_plus_render takes it (the group's switches are added by the renderer).
    var robin: feral_robin_speaker {
        var r = feral_robin_speaker_default()
        r.distance_db = distanceDB ?? -1
        r.angle_db = angleDB
        r.mix_minus_db = mixMinusDB
        r.over_delay = overDelayMS / 1000
        return r
    }
}
