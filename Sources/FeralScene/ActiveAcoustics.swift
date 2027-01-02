import FeralCore
import Foundation

// Active acoustics (room mics): filling the Early Matrix from the venue's geometry, and the report
// the Active Acoustics window and the engine's log show: per mic what it feeds, and for the whole
// system the loop gain against Poletti's stability limits.
//
// References (ideas and numbers, not code): M. Poletti, "Active acoustic systems for the control of
// room acoustics", ISRA 2010 (Table 1, stability limits); "A unitary reverberator for reduced
// colouration in assisted reverberation systems", Active 95 (double-slope limit); "The control of
// early and late energy using the Variable Room Acoustics System", Acoustics 2006 (one stability
// budget for early and late paths).

// MARK: - Filling the Early Matrix

/// How "Fill from geometry" picks a room mic's crosspoints.
public struct EarlyFill: Codable, Equatable {
    /// The mic's total early level (all its crosspoints' power together), in dB.
    public var levelDB: Double
    /// How long after the direct sound the early sound arrives, at every audience seat (L-ISA's
    /// pre-delay), in milliseconds.
    public var predelayMS: Double
    /// Speakers nearer the mic than this are left out (they would feed straight back), in metres.
    public var minDistance: Double
    /// How many speakers each mic feeds: the nearest beyond minDistance.
    public var speakers: Int
    /// Distance shading: each speaker is this many dB quieter per doubling of its distance from the
    /// mic, against the nearest one used (6 is the inverse-distance law a real reflection follows;
    /// 0 gives every crosspoint the same gain).
    public var shadingDB: Double

    public init(levelDB: Double = -6, predelayMS: Double = 15, minDistance: Double = 4, speakers: Int = 8, shadingDB: Double = 6) {
        self.levelDB = levelDB; self.predelayMS = predelayMS; self.minDistance = minDistance; self.speakers = speakers
        self.shadingDB = shadingDB
    }
}

extension ShowState {
    /// A room mic's Early Matrix row worked out from where things are: the `fill.speakers` nearest
    /// speakers at least `fill.minDistance` from the mic (no LFE), shaded by their distance from it
    /// (`fill.shadingDB` per doubling) and together adding up to `fill.levelDB`, each delayed so that at every audience seat (the listener when there is no
    /// audience) it arrives at least `fill.predelayMS` after the sound reaches the mic and goes
    /// straight to that seat. A source on stage is behind its mic, so its own direct sound is later
    /// still: the early sound is never heard before it. Speakers keep their alignment delays.
    public func earlyFromGeometry(mic id: UUID, fill: EarlyFill = EarlyFill(), speedOfSound: Double? = nil) -> [EarlyPath] {
        guard let mic = source(id) else { return [] }
        let c = speedOfSound ?? feral_speed_of_sound(20)
        let lfe = Set(system.lfeSpeakers)
        let candidates = system.speakers
            .filter { !lfe.contains($0.id) && $0.position.distance(to: mic.position) >= fill.minDistance }
            .sorted { $0.position.distance(to: mic.position) < $1.position.distance(to: mic.position) }
            .prefix(max(0, fill.speakers))
        guard !candidates.isEmpty else { return [] }
        var seats = system.audience.flatMap { $0.seats() }
        if seats.isEmpty { seats = [system.listener.position] }
        let nearest = max(candidates.first!.position.distance(to: mic.position), 0.1)
        let shade = candidates.map { -max(0, fill.shadingDB) * log2(max($0.position.distance(to: mic.position), 0.1) / nearest) }
        let total = 10 * log10(shade.reduce(0) { $0 + pow(10, $1 / 10) })
        return zip(candidates, shade).map { sp, shaded in
            let gainDB = fill.levelDB - total + shaded
            // At seat a: the early sound arrives delay + alignment + |speaker - a| / c after it reached
            // the mic; the direct sound |mic - a| / c after. The gap must be at least the pre-delay.
            var need = 0.0
            for a in seats {
                let gap = fill.predelayMS + (a.distance(to: mic.position) - a.distance(to: sp.position)) / c * 1000 - sp.delayMS
                need = max(need, gap)
            }
            let delay = min(max(0, need), EarlyPath.maxDelayMS)
            return EarlyPath(speaker: sp.id, gainDB: (gainDB * 10).rounded() / 10, delayMS: (delay * 10).rounded(.up) / 10)
        }
    }
}

// MARK: - The report

/// What the room mics do and how close the loop through the room is to feeding back.
public struct ActiveAcousticsReport: Codable, Equatable {
    public struct Mic: Codable, Equatable, Identifiable {
        public var id: Int { input }
        /// Engine input, from 1.
        public var input: Int
        public var name: String?
        /// The room it feeds and its line in it (nil when it feeds none).
        public var room: String?
        public var line: Int?
        /// Its send into the room in dB, with its own gain and the roomMicMaxSendDB cap.
        public var sendDB: Double?
        /// Early Matrix crosspoints playing, and their total level in dB.
        public var earlyPaths: Int
        public var earlyDB: Double?
        /// The nearest speaker's distance, in metres.
        public var nearestSpeaker: Double?
        /// Its own loop gain in dB: what it sends round the loop back into all the mics, per mic.
        public var loopDB: Double?
        public var mute: Bool
    }

    public struct RoomRow: Codable, Equatable {
        public var name: String
        public var unitary: Bool
        public var mics: Int
        /// The room's decay (middle band), in seconds.
        public var decayS: Double
        /// The bare venue's decay, when known (the virtual venue's).
        public var venueDecayS: Double?
        /// decayS over venueDecayS.
        public var ratio: Double?
        /// The largest ratio before the decay bends into two slopes at this loop gain (Poletti 1995).
        public var maxRatio: Double?
    }

    public enum Status: String, Codable { case off, unknown, ok, close, over, unstable }

    public var mics: [Mic] = []
    public var rooms: [RoomRow] = []
    /// Channels in the loop: min(mics, speakers they play on).
    public var channels: Int = 0
    public var speakers: Int = 0
    /// Where the loop values come from ("virtual venue"), or nil when there is nothing to work them
    /// out from (a real room needs a loop measurement).
    public var basis: String?
    /// The loop gain per channel in dB (the mean power of the open loop's entries).
    public var loopDB: Double?
    /// Poletti's limits for this many channels: where half of such systems are unstable, and where
    /// one in a thousand is.
    public var limitDB: Double?
    public var safeDB: Double?
    /// safeDB less loopDB: how far the gain can go up.
    public var marginDB: Double?
    /// The steady-state power gain the system adds (Poletti: 1 / (1 - N mu²)), in dB.
    public var powerGainDB: Double?
    public var status: Status = .off
    public var notes: [String] = []

    public init() {}

    /// Poletti's 50 % stability limit for N unitary time-invariant channels (ISRA 2010, Table 1),
    /// in dB of loop gain: -9.0 for 1, -10.2 for 2, -11.6 for 4, -13.3 for 8, -15.2 for 16, then
    /// about 2 dB lower per doubling.
    public static func limitDB(channels n: Int) -> Double {
        let table: [Double] = [-9.0, -10.2, -11.6, -13.3, -15.2]
        let x = log2(Double(max(1, n)))
        if x >= 4 { return -15.2 - 2.0 * (x - 4) }
        let i = Int(x), f = x - Double(i)
        return table[i] + (table[i + 1] - table[i]) * f
    }

    /// The margin below the 50 % limit that brings the risk down to one in a thousand: 2.5 dB for
    /// one channel, 1.2 dB for 16 (Poletti 2010), in between by the number of doublings.
    public static func marginDB(channels n: Int) -> Double {
        let x = min(log2(Double(max(1, n))), 4)
        return 2.5 + (1.2 - 2.5) * x / 4
    }

    /// One line for the log.
    public var summary: String {
        guard !mics.isEmpty else { return "active acoustics: no room mics" }
        var s = "active acoustics: \(mics.count) room mic(s), \(channels) channel(s)"
        if let loop = loopDB, let limit = limitDB, let safe = safeDB, let margin = marginDB {
            s += String(format: ", loop %.1f dB, limit %.1f dB (safe %.1f), margin %+.1f dB", loop, limit, safe, margin)
            if let g = powerGainDB { s += String(format: ", power gain %.1f dB", g) }
            s += " [\(status.rawValue)] from the \(basis ?? "model")"
        } else if status == .off {
            s += "; none plays on a speaker"
        } else {
            s += "; loop gain unknown (no virtual venue)"
        }
        return s
    }
}

extension EngineConfig {
    /// The report for a render config (engine.json with the show's layout). The loop values need the
    /// paths from the speakers back into the mics, which only the virtual venue gives for now.
    public func activeAcousticsReport() -> ActiveAcousticsReport {
        var report = ActiveAcousticsReport()
        let micIndices = sources.indices.filter { sources[$0].roomMic == true && sources[$0].input >= 1 && sources[$0].input <= inputs }
        guard !micIndices.isEmpty else { return report }
        let cap = roomMicMaxSendDB
        let placed = speakers.filter { $0.output >= 1 && $0.output <= outputs }
        // The rooms as the renderer plays them: on, with speakers.
        let roomOutputs: [[Int]] = rooms.map { r in r.speakers.filter { o in placed.contains { $0.output == o } } }
        // Per mic, the power it puts on each output (from 1): its Early Matrix and its room's tail.
        var feeds: [[Int: Double]] = []
        var nextLine = [Int](repeating: 0, count: rooms.count)
        var roomMics = [Int](repeating: 0, count: rooms.count)
        for i in micIndices {
            let s = sources[i]
            var feed: [Int: Double] = [:]
            var mic = ActiveAcousticsReport.Mic(input: s.input, name: s.name, room: nil, line: nil, sendDB: nil, earlyPaths: 0,
                                                earlyDB: nil, nearestSpeaker: placed.map { $0.position.distance(to: s.position) }.min(),
                                                loopDB: nil, mute: s.mute)
            if !s.mute {
                let early = (s.early ?? []).filter { $0.output >= 1 && $0.output <= outputs }
                // Its buses' broadband gains (the calibration's mic gain included; their EQ left out).
                let earlyBus = s.buses.map { pow(10, $0.earlyDB / 10) } ?? 1
                let lateBus = s.buses.map { pow(10, $0.lateDB / 10) } ?? 1
                var earlyPower = 0.0
                for e in early {
                    let p = pow(10, min(s.gainDB + e.gainDB, cap) / 10) * earlyBus
                    feed[e.output, default: 0] += p
                    earlyPower += p
                }
                mic.earlyPaths = early.count
                if earlyPower > 0 { mic.earlyDB = 10 * log10(earlyPower) }
                if let rv = s.reverb, rooms.indices.contains(rv.room), rooms[rv.room].on, !roomOutputs[rv.room].isEmpty {
                    let r = rooms[rv.room]
                    let send = min(rv.sendDB, cap)
                    mic.room = r.name
                    mic.line = nextLine[rv.room] % Int(FERAL_ROOM_LINES)
                    mic.sendDB = send
                    nextLine[rv.room] += 1
                    roomMics[rv.room] += 1
                    // A unitary room passes the mic's power whole, spread over its lines, which play
                    // on every one of its speakers at the room's level shared between them.
                    // The Cluster, fed from the same input, adds its power on top of the tail's.
                    let cluster = r.cluster.map { 1 + pow(10, $0.gainDB / 10) } ?? 1
                    let each = pow(10, (send + r.levelDB) / 10) * lateBus * cluster / Double(roomOutputs[rv.room].count)
                    for o in roomOutputs[rv.room] { feed[o, default: 0] += each * pow(10, (r.trims[o] ?? 0) / 10) }
                }
            }
            feeds.append(feed)
            report.mics.append(mic)
        }
        let used = Set(feeds.flatMap(\.keys))
        report.speakers = used.count
        report.channels = min(micIndices.count, max(used.count, 1))
        let venueSettings = virtualVenue.flatMap { $0.on ? $0 : nil }
        for (k, r) in rooms.enumerated() where roomMics[k] > 0 {
            report.rooms.append(.init(name: r.name, unitary: true, mics: roomMics[k], decayS: r.decayS,
                                      venueDecayS: venueSettings?.decayS, ratio: venueSettings.map { r.decayS / $0.decayS }, maxRatio: nil))
        }
        guard !used.isEmpty else {
            report.status = .off
            report.notes.append("No room mic plays on any speaker yet (no room send or Early Matrix crosspoint).")
            return report
        }
        guard let settings = venueSettings else {
            report.status = .unknown
            report.notes.append("The loop gain needs the paths from the speakers back into the mics: turn on engine.json's virtualVenue, or measure the room (next stage).")
            return report
        }
        // The open loop, statistically (Poletti 2000): each entry from mic m' round to mic m has the
        // power of the speakers' feeds times their paths into m, direct and diffuse, as if their phases
        // were random (they are, across frequency, in a reverberant room).
        let spec = settings.venue(for: self)
        var heard: [[Int: Double]] = []   // per mic: output (from 1) -> path power into the mic
        for i in micIndices {
            let input = sources[i].input - 1
            var h: [Int: Double] = [:]
            if let m = spec.mics.first(where: { $0.input == input }) {
                for p in m.speakers { h[p.channel + 1, default: 0] += Double(p.gain * p.gain) }
            }
            // The venue's tail: each speaker goes in at roomSpeakerGain and comes out of one of its 16
            // lines, whose share of a tail of decay T holds T / (2 x 16) of the input's energy.
            if let room = spec.room {
                let diffuse = Double(spec.roomSpeakerGain * spec.roomSpeakerGain) * room.decay.mid / 32 * Double(spec.roomMicGain * spec.roomMicGain)
                for o in used { h[o, default: 0] += diffuse }
            }
            heard.append(h)
        }
        let n = micIndices.count
        var total = 0.0
        for h in heard {
            for feed in feeds { for (o, p) in feed { total += p * (h[o] ?? 0) } }
        }
        // Each mic's own contribution: what it sends round to every mic, per mic.
        for (mp, feed) in feeds.enumerated() {
            var e = 0.0
            for h in heard { for (o, p) in feed { e += p * (h[o] ?? 0) } }
            let perMic = e / Double(n)
            report.mics[mp].loopDB = perMic > 0 ? 10 * log10(perMic) : nil
        }
        let mean = total / Double(n * n)
        let loop = mean > 0 ? 10 * log10(mean) : -200
        let channels = report.channels
        let limit = ActiveAcousticsReport.limitDB(channels: channels)
        let safe = limit - ActiveAcousticsReport.marginDB(channels: channels)
        report.basis = "virtual venue"
        report.loopDB = loop
        report.limitDB = limit
        report.safeDB = safe
        report.marginDB = safe - loop
        let gamma = Double(channels) * mean
        if gamma < 1 {
            let g = 1 / (1 - gamma)
            report.powerGainDB = 10 * log10(g)
            for k in report.rooms.indices {
                report.rooms[k].maxRatio = g < 2 ? g / (2 - g) : nil
            }
        }
        if loop > limit {
            report.status = .unstable
            report.notes.append("Above the 50 % limit: this system is more likely than not to feed back. Bring the sends or the Early Matrix down.")
        } else if loop > safe {
            report.status = .over
            report.notes.append("Between the safe limit and the 50 % limit: it may ring or feed back.")
        } else if safe - loop < 3 {
            report.status = .close
        } else {
            report.status = .ok
        }
        for r in report.rooms {
            guard let ratio = r.ratio else { continue }
            if let max = r.maxRatio, ratio > max {
                report.notes.append(String(format: "%@: its decay is %.2f x the venue's, above the %.2f x where the decay bends into two slopes at this gain.",
                                           r.name, ratio, max))
            } else if ratio > 2 {
                report.notes.append(String(format: "%@: its decay is %.2f x the venue's; above 2 x it tends to sound unnatural (Cassidy et al. 2024).", r.name, ratio))
            }
        }
        if channels < micIndices.count {
            report.notes.append("Fewer speakers than mics: the loop has only \(channels) independent channel(s).")
        }
        return report
    }
}
