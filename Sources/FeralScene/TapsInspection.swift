import Foundation

/// One speaker feed of one source, as the Taps window lists it.
public struct TapRow: Equatable, Identifiable {
    public var id: String { "\(group)-\(output)" }
    /// Engine output, from 1.
    public var output: Int
    public var speaker: String
    public var group: String
    /// The group's algorithm ("robinplus", "vbap", ...; "lfe" for the LFE send).
    public var algorithm: String
    /// The feed's level in dB (source, send and group gain included); nil for silence.
    public var levelDB: Double?
    /// The feed's delay from the renderer, in milliseconds (0 for groups with no delays).
    public var delayMS: Double
    /// Whether the group delays its feeds (Delay, Robin Plus).
    public var delayed: Bool
    /// The speaker's own alignment delay and trim (system layer), applied after every group.
    public var alignmentMS: Double
    public var trimDB: Double
}

extension ShowState {
    /// Every speaker feed of one source, worked out by the same renderer the engine plays, for
    /// checking levels and delays: by output, then group. `base` gives the engine's settings
    /// (air temperature); the default has room for every channel at 20 °C.
    public func taps(of id: UUID, base: EngineConfig? = nil) throws -> [TapRow] {
        guard let index = sourceIndex(id) else { throw ConfigError("no source has id \(id)") }
        var b = base ?? EngineConfig()
        if base == nil { b.inputs = Routing.maxChannels; b.outputs = Routing.maxChannels }
        var c = engineConfig(base: b)
        guard index < c.sources.count else { return [] }
        // Only this source, and no rooms or reverb sends: the direct feeds are all that is asked for.
        var one = c.sources[index]
        one.reverb = nil
        c.sources = [one]
        c.rooms = []
        c.monitor = nil
        try c.validate()
        let renderer = try SpatialRenderer(config: c)
        let speakers = Dictionary(c.speakers.map { ($0.output, $0) }, uniquingKeysWith: { a, _ in a })
        let algorithms = Dictionary(c.groups.map { ($0.name, $0.renderer.rawValue) }, uniquingKeysWith: { a, _ in a })
        return renderer.allTaps[0].map { t in
            let s = speakers[t.output + 1]
            return TapRow(output: t.output + 1, speaker: s?.name ?? "output \(t.output + 1)", group: t.group,
                          algorithm: algorithms[t.group] ?? "lfe", levelDB: t.gain == 0 ? nil : 20 * log10(Double(abs(t.gain))), delayMS: t.delay * 1000,
                          delayed: t.delayed, alignmentMS: s?.delayMS ?? 0, trimDB: s?.trimDB ?? 0)
        }.sorted { $0.output != $1.output ? $0.output < $1.output : $0.group < $1.group }
    }
}
