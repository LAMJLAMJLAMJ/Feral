import Foundation

/// Ambiance design checks (L-Acoustics Design Guide 1.0): where the mics and speakers sit against
/// the room's critical distance r_c = 0.057·√(QV/T), how far apart the speakers are against the
/// audience, and how evenly the reverb speakers cover the seats. Run in the app or feral-cli from
/// the show alone: nothing is measured.
public struct DesignCheck: Codable, Equatable, Identifiable {
    public enum Status: String, Codable { case ok, warn, fail, info }
    public var id: String
    public var status: Status
    public var title: String
    public var detail: String

    public init(id: String, status: Status, title: String, detail: String) {
        self.id = id; self.status = status; self.title = title; self.detail = detail
    }
}

public struct DesignReport: Codable, Equatable {
    /// The room volume (m³) and passive RT (s) the checks assume.
    public var volumeM3: Double
    public var reverbTimeS: Double
    /// Whether the RT is a guess (1 s) because the Room step has not measured it.
    public var assumedRT: Bool
    /// The critical distance for an omni source (Q = 1) and a speaker's or a mic's front (Q = 3).
    public var criticalDistance: Double
    public var criticalDistanceQ3: Double
    public var checks: [DesignCheck]

    public var worst: DesignCheck.Status {
        if checks.contains(where: { $0.status == .fail }) { return .fail }
        if checks.contains(where: { $0.status == .warn }) { return .warn }
        return .ok
    }
}

public enum DesignRules {
    /// r_c in metres for directivity Q, volume V (m³) and RT T (s).
    public static func criticalDistance(q: Double, volume: Double, rt: Double) -> Double {
        0.057 * (q * volume / max(0.05, rt)).squareRoot()
    }

    /// A speaker counts as an overhead at this fraction of the highest speaker's height (above the ears) or more.
    public static let overheadFraction = 0.75
    /// How much louder the overheads should be than the surrounds (dB).
    public static let overheadLiftDB = 2.0
    /// Stage mics: at least this far apart (m).
    public static let stageMicSpacing = 1.5
    /// The reverb's level spread over the seats: the aim, and the most that passes.
    public static let spreadAimDB = 3.0
    public static let spreadLimitDB = 5.0
}

extension ShowState {
    private func distance(_ a: Position, _ b: Position) -> Double {
        let dx = a.x - b.x, dy = a.y - b.y, dz = a.z - b.z
        return (dx * dx + dy * dy + dz * dz).squareRoot()
    }

    private func fmt(_ x: Double, _ digits: Int = 1) -> String { String(format: "%.\(digits)f", x) }

    /// The design checks for the show as it is now.
    public func designChecks() -> DesignReport {
        let roomMics = show.sources.filter { $0.roomMic && $0.micRole != .stage }
        let stageMics = show.sources.filter { $0.roomMic && $0.micRole == .stage }
        let performers = show.sources.filter { !$0.roomMic }
        let lfe = Set(system.lfeSpeakers)
        let speakers = system.speakers.filter { !lfe.contains($0.id) }
        let seats = system.audience.flatMap { $0.seats() }

        // The room: the biggest mic room's box, else the first room's, else the speakers' bounds.
        let micRoomIDs = Set(show.sources.filter(\.roomMic).compactMap { $0.reverb?.room })
        let rooms = show.rooms.filter { micRoomIDs.contains($0.id) }
        let box = (rooms.isEmpty ? Array(show.rooms.prefix(1)) : rooms).max { $0.width * $0.depth * $0.height < $1.width * $1.depth * $1.height }
        var volume = box.map { $0.cluster?.volumeM3 ?? $0.width * $0.depth * $0.height } ?? 0
        if volume <= 0, !speakers.isEmpty {
            let xs = speakers.map(\.position.x), ys = speakers.map(\.position.y), zs = speakers.map(\.position.z)
            volume = max(1, (xs.max()! - xs.min()!) * (ys.max()! - ys.min()!) * max(3, zs.max()!))
        }
        let measured = show.calibration?.passiveRT
        let rt = measured ?? 1
        let rc = DesignRules.criticalDistance(q: 1, volume: volume, rt: rt)
        let rc3 = DesignRules.criticalDistance(q: 3, volume: volume, rt: rt)
        var checks: [DesignCheck] = []
        func add(_ id: String, _ status: DesignCheck.Status, _ title: String, _ detail: String) {
            checks.append(DesignCheck(id: id, status: status, title: title, detail: detail))
        }
        add("room", measured == nil ? .info : .ok, "Room",
            "V = \(fmt(volume, 0)) m³, T = \(fmt(rt, 2)) s\(measured == nil ? " (assumed: run the Room step to measure it)" : " (measured)"): r_c = \(fmt(rc)) m for an omni source, \(fmt(rc3)) m for a speaker's front (Q = 3).")

        func name(_ s: Source) -> String { s.name ?? "Source \(s.number)" }
        func name(_ s: Speaker) -> String { s.name ?? "Speaker \(s.number)" }
        /// The speakers that play a mic's room (its tail and cluster) plus its Early Matrix.
        let configs = roomConfigs()
        func micSpeakers(_ m: Source) -> Set<Int> {
            var outputs = Set<Int>()
            if let id = m.reverb?.room, let k = show.rooms.firstIndex(where: { $0.id == id }), k < configs.count {
                outputs.formUnion(configs[k].speakers)
            }
            for e in m.early where !e.mute { if let s = speaker(e.speaker) { outputs.insert(s.output) } }
            return outputs
        }

        // Room mics.
        if roomMics.isEmpty { add("mics", .info, "Room mics", "No room mics yet.") }
        var close: [String] = []
        for (i, a) in roomMics.enumerated() {
            for b in roomMics[(i + 1)...] {
                let d = distance(a.position, b.position)
                if d < rc { close.append("\(name(a)) – \(name(b)) \(fmt(d)) m") }
            }
        }
        if roomMics.count > 1 {
            add("mic-mic", close.isEmpty ? .ok : .warn, "Room mics apart",
                close.isEmpty ? "Every pair of room mics is at least r_c (\(fmt(rc)) m) apart, so they pick up different parts of the field."
                    : "Closer than r_c (\(fmt(rc)) m): \(close.joined(separator: ", ")). Their loops add up; move them apart.")
        }
        var nearSpeakers: [String] = [], nearScene: [String] = [], nearAudience: [String] = []
        for m in roomMics {
            let own = micSpeakers(m)
            for s in speakers {
                let d = distance(m.position, s.position)
                if own.contains(s.output), d < rc { nearSpeakers.append("\(name(m)) – \(name(s)) \(fmt(d)) m") }
                if !own.contains(s.output), d < rc3 { nearScene.append("\(name(m)) – \(name(s)) \(fmt(d)) m") }
            }
            if let d = seats.map({ distance(m.position, $0) }).min(), d < rc3 {
                nearAudience.append("\(name(m)) \(fmt(d)) m")
            }
        }
        if !roomMics.isEmpty {
            add("mic-speaker", nearSpeakers.isEmpty ? .ok : .fail, "Room mics away from their speakers",
                nearSpeakers.isEmpty ? "Every room mic is at least r_c (\(fmt(rc)) m) from the speakers it feeds."
                    : "Inside r_c (\(fmt(rc)) m) of a speaker it feeds: \(nearSpeakers.joined(separator: ", ")). The loop there is direct sound: move the mic, or mute that crosspoint.")
            add("mic-scene", nearScene.isEmpty ? .ok : .warn, "Room mics away from the scene speakers",
                nearScene.isEmpty ? "Every room mic is at least \(fmt(rc3)) m (r_c at Q = 3) from the speakers outside its room."
                    : "Within \(fmt(rc3)) m of a scene speaker: \(nearScene.joined(separator: ", ")). The amplified show would go round the room loop.")
            if seats.isEmpty {
                add("mic-audience", .info, "Room mics away from the audience", "No audience areas: draw them in a Robin Plus group's inspector to check this and the coverage.")
            } else {
                add("mic-audience", nearAudience.isEmpty ? .ok : .warn, "Room mics away from the audience",
                    nearAudience.isEmpty ? "Every room mic is at least \(fmt(rc3)) m from the nearest seat."
                        : "Within \(fmt(rc3)) m of a seat: \(nearAudience.joined(separator: ", ")). Those mics hear the audience more than the room.")
            }
        }

        // Stage mics.
        if !stageMics.isEmpty {
            var far: [String] = [], tight: [String] = [], scene: [String] = []
            for m in stageMics {
                if let d = performers.map({ distance(m.position, $0.position) }).min(), d > rc { far.append("\(name(m)) \(fmt(d)) m") }
                let own = micSpeakers(m)
                for s in speakers where !own.contains(s.output) {
                    let d = distance(m.position, s.position)
                    if d < rc { scene.append("\(name(m)) – \(name(s)) \(fmt(d)) m") }
                }
            }
            for (i, a) in stageMics.enumerated() {
                for b in stageMics[(i + 1)...] where distance(a.position, b.position) < DesignRules.stageMicSpacing {
                    tight.append("\(name(a)) – \(name(b)) \(fmt(distance(a.position, b.position))) m")
                }
            }
            add("stage-near", far.isEmpty ? .ok : .warn, "Stage mics near the performers",
                far.isEmpty ? "Every stage mic is within r_c (\(fmt(rc)) m) of a performer." : "Further than r_c from every performer: \(far.joined(separator: ", ")).")
            add("stage-apart", tight.isEmpty ? .ok : .warn, "Stage mics apart",
                tight.isEmpty ? "Stage mics are at least \(fmt(DesignRules.stageMicSpacing)) m apart." : "Closer than \(fmt(DesignRules.stageMicSpacing)) m: \(tight.joined(separator: ", ")).")
            add("stage-scene", scene.isEmpty ? .ok : .warn, "Stage mics away from the scene speakers",
                scene.isEmpty ? "Every stage mic is at least r_c from the scene speakers." : "Inside r_c of a scene speaker: \(scene.joined(separator: ", ")).")
        }

        // Reverb speakers: spacing, overheads and coverage.
        let reverbOutputs = Set(show.sources.filter(\.roomMic).flatMap { micSpeakers($0) })
        let reverb = speakers.filter { reverbOutputs.contains($0.output) }
        if !reverb.isEmpty {
            // Overheads: the top layer, at least three quarters of the highest speaker's height above
            // the ears and 3 m above them.
            let ear = system.listener.position.z
            let top = (speakers.map(\.position.z).max() ?? ear) - ear
            func overhead(_ s: Speaker) -> Bool {
                let h = s.position.z - ear
                return h >= 3 && h >= DesignRules.overheadFraction * top
            }
            let overheads = reverb.filter(overhead)
            let surrounds = reverb.filter { !overhead($0) }
            if !seats.isEmpty {
                var wide: [String] = []
                for layer in [surrounds, overheads] where layer.count > 1 {
                    for s in layer {
                        let gap = layer.filter { $0.id != s.id }.map { distance(s.position, $0.position) }.min()!
                        let audience = seats.map { distance(s.position, $0) }.min()!
                        if gap > audience * 1.05 { wide.append("\(name(s)) \(fmt(gap)) m apart, \(fmt(audience)) m from the audience") }
                    }
                }
                add("spacing", wide.isEmpty ? .ok : .warn, "Speaker spacing",
                    wide.isEmpty ? "Each reverb speaker's neighbour is no further than its nearest seat, so nobody hears one speaker on its own."
                        : "Further from the next speaker than from the audience: \(wide.joined(separator: "; ")). Add speakers between them.")
            }
            if !overheads.isEmpty, !surrounds.isEmpty {
                let trims = Dictionary(show.rooms.flatMap(\.trims).map { ($0.speaker, $0.dB) }, uniquingKeysWith: { a, _ in a })
                func mean(_ s: [Speaker]) -> Double { s.map { trims[$0.id] ?? 0 }.reduce(0, +) / Double(s.count) }
                let lift = mean(overheads) - mean(surrounds)
                let ok = abs(lift - DesignRules.overheadLiftDB) <= 1
                add("overheads", ok ? .ok : .warn, "Overheads louder than surrounds",
                    "\(overheads.count) overhead and \(surrounds.count) surround speakers; the overheads' trims sit \(fmt(lift)) dB over the surrounds' (the aim is +\(fmt(DesignRules.overheadLiftDB, 0)) dB).")
            }
            if !seats.isEmpty {
                let trims = Dictionary(show.rooms.flatMap(\.trims).map { ($0.speaker, $0.dB) }, uniquingKeysWith: { a, _ in a })
                let levels = seats.map { seat -> Double in
                    let p = reverb.reduce(0.0) { sum, s in
                        let d = max(0.5, distance(s.position, seat))
                        return sum + pow(10, (trims[s.id] ?? 0) / 10) / (d * d)
                    }
                    return 10 * log10(max(1e-12, p))
                }
                let spread = levels.max()! - levels.min()!
                let status: DesignCheck.Status = spread <= DesignRules.spreadAimDB ? .ok : spread <= DesignRules.spreadLimitDB ? .warn : .fail
                add("coverage", status, "Reverb coverage",
                    "The reverb speakers' direct level varies by \(fmt(spread)) dB over \(seats.count) seats (aim under \(fmt(DesignRules.spreadAimDB, 0)) dB, at most \(fmt(DesignRules.spreadLimitDB, 0))). The reverberant field adds evenly on top, so the real spread is smaller; trims even it out.")
            }
        }
        return DesignReport(volumeM3: volume, reverbTimeS: rt, assumedRT: measured == nil, criticalDistance: rc,
                            criticalDistanceQ3: rc3, checks: checks)
    }
}
