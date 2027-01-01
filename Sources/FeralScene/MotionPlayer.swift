import Foundation

/// Plays motion clips. The engine owns one and steps it every 20 ms on the motion clock, applying the
/// positions it returns as `updateSources` commands to the sources it owns (PositionOwner.motion).
/// Everything here is a function of the show and the clock, so the same clip on the same timecode is
/// in the same place every night.
public struct MotionPlayer {
    public enum State: Equatable {
        /// Waiting for its beat or bar, at this clock time.
        case queued(at: Double)
        case playing
        case paused
        /// Stopped, its sources gliding back to where they were when it started (its fade out).
        case stopping
    }

    /// A clip that is playing (one per track at most).
    public struct Playing: Equatable {
        public let clip: UUID
        public let track: UUID
        /// The sources it moves now.
        public internal(set) var members: [UUID]
        public internal(set) var state: State
        /// Its progress, in passes, was `progress0` at clock time `t0`, and grows at `rate` passes a second.
        var t0: Double
        var progress0: Double
        var rate: Double
        /// Where each source was when it started, to glide from, and when the glide started.
        var glideFrom: [UUID: Position] = [:]
        var glideStart: Double = 0
        var pausedAt: Double = 0
        /// keepShape: each source's place around the group's centre.
        var shape: [UUID: Position] = [:]
        /// Where its sources were before motion moved them (a fade out's goal), and where it last put them.
        var home: [UUID: Position] = [:]
        var last: [UUID: Position] = [:]
        /// The fade out: from where, since when, how long.
        var fadeFrom: [UUID: Position] = [:]
        var fadeStart: Double = 0
        var fadeSeconds: Double = 0
        /// Its track is muted (or another is solo): it plays on without moving its sources.
        var silent = false

        /// Passes played at clock time `t`.
        public func progress(at t: Double) -> Double {
            switch state {
            case .queued: return 0
            case .paused, .stopping: return progress0
            case .playing: return max(0, progress0 + (t - t0) * rate)
            }
        }
    }

    /// What a call changed, for the engine to apply.
    public struct Result: Equatable {
        /// Positions to set now.
        public var updates: [SourceUpdate] = []
        /// Sources a clip has just started moving: motion owns them now.
        public var claimed: [UUID] = []
        /// Sources a clip has let go of: back to cues.
        public var released: [UUID] = []
        /// Something clients show changed (a clip started, stopped, paused).
        public var changed = false
        /// For the engine's log.
        public var log: [String] = []

        public init() {}

        mutating func add(_ r: Result) {
            updates += r.updates; claimed += r.claimed; released += r.released; changed = changed || r.changed; log += r.log
        }
    }

    public private(set) var playing: [Playing] = []
    /// Where leaders have been, for `follow` with a delay: (clock time, position), oldest first.
    private var history: [UUID: [(Double, Position)]] = [:]
    private var lastClock: Double?
    private var seed: UInt64

    public init(seed: UInt64 = 0x9E37_79B9_7F4A_7C15) { self.seed = seed }

    public var isEmpty: Bool { playing.isEmpty }

    /// The sources clips are moving now.
    public var movedSources: Set<UUID> {
        Set(playing.filter { if case .queued = $0.state { return false }; return true }.flatMap(\.members))
    }

    public func playing(track: UUID) -> Playing? { playing.first { $0.track == track } }

    // MARK: - Actions

    /// Runs a motion action at clock time `clock`. Play and pause with nothing named are the clock's
    /// (the engine's), not the player's; resume with nothing named resumes every paused clip.
    public mutating func perform(_ a: MotionAction, state: ShowState, clock: Double) throws -> Result {
        let m = state.show.motion
        var r = Result()
        switch (a.track, a.row) {
        case let (t?, row?):
            guard let track = m.track(matching: t) else { throw ConfigError("no motion track \(t)") }
            guard let n = m.row(matching: row), let clip = track.clip(row: n) else { throw ConfigError("track \(track.label) has no clip on row \(row)") }
            r.add(try clipAction(a, track: track, clip: clip, state: state, clock: clock))
        case let (t?, nil):
            guard let track = m.track(matching: t) else { throw ConfigError("no motion track \(t)") }
            guard let p = playing(track: track.id), let clip = track.clip(p.clip) else {
                if a.verb == .stop || a.verb == .pause { return r }
                throw ConfigError("track \(track.label) plays nothing to \(a.verb.rawValue)")
            }
            r.add(try clipAction(a, track: track, clip: clip, state: state, clock: clock))
        case let (nil, row?):
            guard let n = m.row(matching: row) else { throw ConfigError("no scene \(row)") }
            let clips = m.tracks.compactMap { t in t.clip(row: n).map { (t, $0) } }
            guard !clips.isEmpty else { throw ConfigError("scene \(row) has no clips") }
            for (track, clip) in clips {
                let p = playing(track: track.id)
                switch a.verb {
                case .play:
                    r.add(start(clip, track: track, state: state, clock: clock, now: a.now))
                case .resume:
                    if let p, p.clip == clip.id {
                        if p.state == .paused { r.add(resume(track: track.id, clock: clock)) }
                    } else {
                        r.add(start(clip, track: track, state: state, clock: clock, now: a.now))
                    }
                case .pause:
                    if p?.clip == clip.id { r.add(pause(track: track.id, clock: clock)) }
                case .stop:
                    if p?.clip == clip.id { r.add(stop(track: track.id, clip: clip, clock: clock, now: a.now)) }
                }
            }
            r.log.append("motion: \(a.verb.rawValue) scene \(m.sceneName(n).map { "\(n) \($0)" } ?? "\(n)") (\(clips.count) clip(s))")
        case (nil, nil):
            switch a.verb {
            case .stop:
                if a.now { r.add(stopAll()) } else {
                    for p in playing {
                        r.add(stop(track: p.track, clip: m.track(p.track)?.clip(p.clip), clock: clock, now: false))
                    }
                }
            case .resume:
                for p in playing where p.state == .paused { r.add(resume(track: p.track, clock: clock)) }
            case .play, .pause:
                break // the clock's
            }
        }
        return r
    }

    private mutating func clipAction(_ a: MotionAction, track: MotionTrack, clip: MotionClip, state: ShowState, clock: Double) throws -> Result {
        let p = playing(track: track.id)
        switch a.verb {
        case .play:
            return start(clip, track: track, state: state, clock: clock, now: a.now)
        case .resume:
            if let p, p.clip == clip.id {
                return p.state == .paused ? resume(track: track.id, clock: clock) : Result()
            }
            return start(clip, track: track, state: state, clock: clock, now: a.now)
        case .pause:
            return p?.clip == clip.id ? pause(track: track.id, clock: clock) : Result()
        case .stop:
            return p?.clip == clip.id ? stop(track: track.id, clip: clip, clock: clock, now: a.now) : Result()
        }
    }

    /// Starts (or restarts) a clip on its track, at once or on its beat or bar.
    public mutating func start(_ clip: MotionClip, track: MotionTrack, state: ShowState, clock: Double, now: Bool = false,
                               glideFrom: [UUID: Position]? = nil, home: [UUID: Position]? = nil) -> Result {
        var r = Result()
        let tempo = state.show.motion.tempo
        var at = clock
        if !now {
            switch clip.startOn {
            case .free: break
            case .beat: at = (clock / tempo.beatSeconds - 1e-9).rounded(.up) * tempo.beatSeconds
            case .bar: at = (clock / tempo.barSeconds - 1e-9).rounded(.up) * tempo.barSeconds
            }
        }
        // A track plays one clip: the one it played stops (its sources pass to the new one).
        let old = playing.firstIndex { $0.track == track.id }.map { playing.remove(at: $0) }
        let members = track.members(in: state)
        var p = Playing(clip: clip.id, track: track.id, members: members, state: .queued(at: at), t0: at, progress0: 0,
                        rate: MotionPlayer.rate(clip, tempo))
        // Home is where the sources were before any clip moved them, so a chain of clips (or a clip
        // that replaces one) fades back to where the first one found them.
        p.home = home ?? old?.home ?? [:]
        if let old, at > clock {
            // Until the new clip starts, the old one's sources stay where they are, still motion's.
            r.log.append("motion: track \(track.label) waits for the \(clip.startOn.rawValue) to start \(clip.label)")
            let gone = Set(old.members).subtracting(members)
            if !gone.isEmpty { r.released += Array(gone) }
        } else if let old {
            let gone = Set(old.members).subtracting(members)
            if !gone.isEmpty { r.released += Array(gone) }
        }
        if at <= clock {
            r.add(begin(&p, clip: clip, state: state, clock: clock, glideFrom: glideFrom))
        } else {
            r.log.append("motion: \(clip.label) on track \(track.label) starts on the next \(clip.startOn.rawValue)")
        }
        playing.append(p)
        r.changed = true
        return r
    }

    /// The clip starts moving: it takes its sources (from any other clip) and glides from where they are.
    private mutating func begin(_ p: inout Playing, clip: MotionClip, state: ShowState, clock: Double, glideFrom: [UUID: Position]?) -> Result {
        var r = Result()
        p.state = .playing
        p.t0 = clock
        p.progress0 = 0
        p.rate = MotionPlayer.rate(clip, state.show.motion.tempo)
        p.glideStart = clock
        p.glideFrom = [:]
        for id in p.members {
            if let g = glideFrom?[id] { p.glideFrom[id] = g } else if let s = state.source(id) { p.glideFrom[id] = s.position }
            if p.home[id] == nil, let s = state.source(id) { p.home[id] = s.position }
        }
        for id in Array(p.home.keys) where !p.members.contains(id) { p.home[id] = nil }
        for i in playing.indices where playing[i].track != p.track {
            for id in p.members { if let h = playing[i].home[id], glideFrom?[id] == nil { p.home[id] = h } }
        }
        if clip.groupMode == .keepShape, !p.members.isEmpty {
            let start = p.members.compactMap { p.glideFrom[$0] }
            let c = Position(start.map(\.x).reduce(0, +) / Double(start.count), start.map(\.y).reduce(0, +) / Double(start.count),
                             start.map(\.z).reduce(0, +) / Double(start.count))
            for id in p.members { if let q = p.glideFrom[id] { p.shape[id] = Position(q.x - c.x, q.y - c.y, q.z - c.z) } }
        }
        // Sources this clip takes from another track's clip leave that one.
        let mine = Set(p.members)
        for i in playing.indices where playing[i].track != p.track {
            playing[i].members.removeAll { mine.contains($0) }
        }
        playing.removeAll { $0.members.isEmpty && $0.track != p.track }
        r.claimed = p.members
        r.changed = true
        let name = state.show.motion.track(p.track)?.label ?? "?"
        r.log.append("motion: track \(name) plays \(clip.label) (row \(clip.row)), \(p.members.count) source(s)")
        return r
    }

    /// Stops a track's clip with its fade out (none when `now`, when it has none, or when it is fading
    /// out already: a second stop ends the fade).
    public mutating func stop(track: UUID, clip: MotionClip?, clock: Double, now: Bool) -> Result {
        guard let i = playing.firstIndex(where: { $0.track == track }) else { return Result() }
        let p = playing[i]
        let fade = clip?.fadeOutSeconds ?? 0
        var started = true
        if case .queued = p.state { started = false }
        guard !now, fade > 0, started, p.state != .stopping, !p.last.isEmpty else { return stop(track: track) }
        playing[i].progress0 = p.progress(at: clock)
        playing[i].state = .stopping
        playing[i].fadeFrom = p.last
        playing[i].fadeStart = clock
        playing[i].fadeSeconds = fade
        var r = Result(); r.changed = true
        r.log.append("motion: \(clip?.label ?? "a clip") fades back over \(fade) s")
        return r
    }

    public mutating func pause(track: UUID, clock: Double) -> Result {
        guard let i = playing.firstIndex(where: { $0.track == track }), playing[i].state == .playing else { return Result() }
        playing[i].progress0 = playing[i].progress(at: clock)
        playing[i].pausedAt = clock
        playing[i].state = .paused
        var r = Result(); r.changed = true
        return r
    }

    public mutating func resume(track: UUID, clock: Double) -> Result {
        guard let i = playing.firstIndex(where: { $0.track == track }), playing[i].state == .paused else { return Result() }
        playing[i].glideStart += clock - playing[i].pausedAt
        playing[i].t0 = clock
        playing[i].state = .playing
        var r = Result(); r.changed = true
        return r
    }

    /// Stops a track's clip; its sources go back to cues where they are.
    public mutating func stop(track: UUID) -> Result {
        guard let i = playing.firstIndex(where: { $0.track == track }) else { return Result() }
        var r = Result()
        r.released = playing.remove(at: i).members
        r.changed = true
        return r
    }

    public mutating func stopAll() -> Result {
        var r = Result()
        r.released = playing.flatMap(\.members)
        r.changed = !playing.isEmpty
        playing = []
        history = [:]
        return r
    }

    /// Something else took these sources (QLab, a drag, a cue taking them back): clips stop moving
    /// them, and a clip left with none stops.
    public mutating func drop(_ sources: Set<UUID>) -> Bool {
        guard !sources.isEmpty else { return false }
        var changed = false
        for i in playing.indices where playing[i].members.contains(where: { sources.contains($0) }) {
            playing[i].members.removeAll { sources.contains($0) }
            changed = true
        }
        let before = playing.count
        playing.removeAll { $0.members.isEmpty }
        return changed || playing.count != before
    }

    // MARK: - Stepping

    /// Where every moving source is at clock time `clock`; starts queued clips whose time has come and
    /// runs finish actions. `owned` says which sources motion still owns.
    public mutating func step(state: ShowState, clock: Double, owned: (UUID) -> Bool) -> Result {
        var r = Result()
        let motion = state.show.motion
        if let last = lastClock, clock < last - 0.5 { history = [:] } // the timecode jumped back
        lastClock = clock
        recordLeaders(state: state, clock: clock)
        var i = 0
        while i < playing.count {
            var p = playing[i]
            guard let track = motion.track(p.track), let clip = track.clip(p.clip) else {
                // Deleted while playing.
                r.released += p.members
                r.changed = true
                playing.remove(at: i)
                continue
            }
            if case .queued(let at) = p.state {
                guard clock >= at else { i += 1; continue }
                r.add(begin(&p, clip: clip, state: state, clock: clock, glideFrom: nil))
                // begin may have removed other clips it took every source from.
                guard let k = playing.firstIndex(where: { $0.track == p.track }) else { continue }
                i = k
                playing[i] = p
            }
            // Sources something else took since.
            let lost = p.members.filter { !owned($0) && !r.claimed.contains($0) }
            if !lost.isEmpty {
                p.members.removeAll { lost.contains($0) }
                r.changed = true
                if p.members.isEmpty { playing.remove(at: i); continue }
            }
            if p.state == .stopping {
                let w = p.fadeSeconds > 0 ? FadeCurve.sCurve.apply(min(max((clock - p.fadeStart) / p.fadeSeconds, 0), 1)) : 1
                for id in p.members {
                    guard let a = p.fadeFrom[id] ?? p.last[id], let b = p.home[id] else { continue }
                    let q = Position(a.x + (b.x - a.x) * w, a.y + (b.y - a.y) * w, a.z + (b.z - a.z) * w)
                    r.updates.append(SourceUpdate(id: id, values: SourceValues(position: q)))
                    p.last[id] = q
                }
                if clock - p.fadeStart >= p.fadeSeconds {
                    r.released += p.members
                    r.changed = true
                    r.log.append("motion: \(clip.label) is back; its sources go back to cues")
                    playing.remove(at: i)
                    continue
                }
                playing[i] = p
                i += 1
                continue
            }
            // Muted (or another track solo): play on, move nothing; back on, glide onto the path.
            let audible = motion.audible(track)
            if !audible {
                if !p.silent { p.silent = true; r.changed = true }
            } else if p.silent {
                p.silent = false
                r.changed = true
                p.glideStart = clock
                for id in p.members { if let s = state.source(id) { p.glideFrom[id] = s.position } }
            }
            if p.state == .playing {
                // The speed, length or tempo changed: carry on from here at the new rate.
                let rate = MotionPlayer.rate(clip, motion.tempo)
                if rate != p.rate {
                    p.progress0 = p.progress(at: clock)
                    p.t0 = clock
                    p.rate = rate
                }
            }
            var progress = p.progress(at: clock)
            let limit: Double? = clip.loop == .loop ? nil : clip.loop == .once ? 1 : Double(clip.repeats)
            let finished = p.state == .playing && limit.map { progress >= $0 } == true
            // The end of the last pass (just short of it, so a pass ending at 1 does not wrap to 0).
            if finished, let limit { progress = limit - 1e-9 }
            let positions = MotionPlayer.positions(clip: clip, playing: p, progress: progress, clock: clock, state: state,
                                                   leader: { id, t in self.leaderPosition(id, at: t, state: state) })
            if audible {
                r.updates += p.members.compactMap { id in positions[id].map { SourceUpdate(id: id, values: SourceValues(position: $0)) } }
                for (id, q) in positions { p.last[id] = q }
            }
            playing[i] = p
            if finished {
                r.add(finish(clip: clip, track: track, state: state, clock: clock, at: positions))
                continue // finish replaced or removed playing[i]
            }
            i += 1
        }
        return r
    }

    private mutating func finish(clip: MotionClip, track: MotionTrack, state: ShowState, clock: Double,
                                 at positions: [UUID: Position]) -> Result {
        let rows = track.clips.map(\.row).sorted()
        let k = rows.firstIndex(of: clip.row) ?? 0
        var next: Int?
        switch clip.finish {
        case .stop: next = nil
        case .next: next = k + 1 < rows.count ? rows[k + 1] : nil
        case .previous: next = k > 0 ? rows[k - 1] : nil
        case .first: next = rows.first
        case .jump: next = clip.jumpRow
        case .random:
            let others = rows.filter { $0 != clip.row }
            next = others.isEmpty ? clip.row : others[Int(random() * Double(others.count)) % others.count]
        }
        let home = playing(track: track.id)?.home
        if let n = next, let c = track.clip(row: n) {
            var r = start(c, track: track, state: state, clock: clock, now: true, glideFrom: positions, home: home)
            r.log.insert("motion: \(clip.label) finished; track \(track.label) goes on to row \(n)", at: 0)
            return r
        }
        var r = stop(track: track.id, clip: clip, clock: clock, now: false)
        r.log.append("motion: \(clip.label) finished on track \(track.label)")
        return r
    }

    private mutating func random() -> Double {
        seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Double(seed >> 11) / Double(1 << 53)
    }

    /// Passes a second.
    static func rate(_ clip: MotionClip, _ tempo: MotionTempo) -> Double {
        let s = clip.passSeconds(tempo)
        return s > 0 ? clip.speed * tempo.speed / s : 0
    }

    // MARK: - Follow

    private mutating func recordLeaders(state: ShowState, clock: Double) {
        let motion = state.show.motion
        var leaders = Set<UUID>()
        for p in playing {
            if let c = motion.track(p.track)?.clip(p.clip), c.shape == .follow, let l = c.leader { leaders.insert(l) }
        }
        for id in Array(history.keys) where !leaders.contains(id) { history[id] = nil }
        for id in leaders {
            guard let s = state.source(id) else { continue }
            var h = history[id] ?? []
            h.append((clock, s.position))
            if let first = h.first, clock - first.0 > MotionSettings.maxFollowDelay + 1 {
                h.removeFirst(h.firstIndex { clock - $0.0 <= MotionSettings.maxFollowDelay + 1 } ?? 0)
            }
            history[id] = h
        }
    }

    /// Where a leader was at clock time `t` (its oldest known place if earlier).
    func leaderPosition(_ id: UUID, at t: Double, state: ShowState) -> Position? {
        guard let h = history[id], !h.isEmpty else { return state.source(id)?.position }
        guard let k = h.lastIndex(where: { $0.0 <= t }) else { return h.first!.1 }
        guard k + 1 < h.count else { return h[k].1 }
        let (t0, a) = h[k], (t1, b) = h[k + 1]
        let w = t1 > t0 ? (t - t0) / (t1 - t0) : 1
        return Position(a.x + (b.x - a.x) * w, a.y + (b.y - a.y) * w, a.z + (b.z - a.z) * w)
    }

    // MARK: - Paths

    /// The clip's sources' positions `progress` passes in, gliding in from where they started.
    static func positions(clip: MotionClip, playing p: Playing, progress: Double, clock: Double, state: ShowState,
                          leader: (UUID, Double) -> Position?) -> [UUID: Position] {
        var out: [UUID: Position] = [:]
        let n = p.members.count
        var glide = 1.0
        if clip.glideSeconds > 0 {
            let t = min(max((clock - p.glideStart) / clip.glideSeconds, 0), 1)
            glide = FadeCurve.sCurve.apply(t)
        }
        for (k, id) in p.members.enumerated() {
            var target: Position
            if clip.shape == .follow {
                guard let l = clip.leader, var q = leader(l, clock - clip.delaySeconds) else { continue }
                if clip.flipX { q.x = 2 * clip.centre.x - q.x }
                if clip.flipY { q.y = 2 * clip.centre.y - q.y }
                target = q
                if let o = p.shape[id], clip.groupMode == .keepShape { target = Position(q.x + o.x, q.y + o.y, q.z + o.z) }
            } else if clip.groupMode == .keepShape, let o = p.shape[id] {
                let c = clip.point(at: progress, member: 0)
                target = Position(c.x + o.x, c.y + o.y, c.z + o.z)
            } else {
                target = clip.point(at: progress + clip.spacing * Double(k) / Double(max(n, 1)), member: k)
                if clip.scatter > 0, n > 1 { target = clip.scattered(target, member: k) }
            }
            if glide < 1, let from = p.glideFrom[id] {
                target = Position(from.x + (target.x - from.x) * glide, from.y + (target.y - from.y) * glide,
                                  from.z + (target.z - from.z) * glide)
            }
            out[id] = target
        }
        return out
    }

    // MARK: - Timecode triggers

    /// The timecode triggers the clock passed going from `from` to `to` (forwards, less than a second:
    /// a jump fires nothing).
    public static func triggers(_ m: MotionSettings, from: Double, to: Double) -> [TimecodeTrigger] {
        guard to > from, to - from < 1 else { return [] }
        return m.timecodeTriggers.filter { $0.enabled && $0.seconds > from && $0.seconds <= to }.sorted { $0.seconds < $1.seconds }
    }

    /// Chase: what to do when the clock jumps to `at`. The last enabled trigger at or before it that
    /// recalls a snapshot or GOes a named cue, as a recall of that snapshot with no fade (a cue with
    /// no snapshot, and any other trigger, is passed over). None when nothing comes before it.
    public static func chase(_ state: ShowState, at t: Double) -> (trigger: TimecodeTrigger, snapshot: Snapshot)? {
        for trig in state.show.motion.timecodeTriggers.filter({ $0.enabled && $0.seconds <= t }).sorted(by: { $0.seconds > $1.seconds }) {
            switch trig.action {
            case .recall(let which, _):
                if let s = state.snapshot(matching: which) { return (trig, s) }
            case .go(let which?):
                if let id = state.cue(matching: which)?.snapshot, let s = state.snapshot(id) { return (trig, s) }
            default:
                continue
            }
        }
        return nil
    }

    // MARK: - Status

    public func status(state: ShowState, clock: Double) -> [MotionClipStatus] {
        playing.map { p in
            let s: MotionClipStatus.State
            switch p.state {
            case .queued: s = .queued
            case .playing: s = .playing
            case .paused: s = .paused
            case .stopping: s = .stopping
            }
            return MotionClipStatus(track: p.track, clip: p.clip, state: s, progress: p.progress(at: clock), sources: p.members)
        }
    }
}

/// A playing clip, as clients show it.
public struct MotionClipStatus: Codable, Equatable {
    public enum State: String, Codable { case queued, playing, paused, stopping }
    public var track: UUID
    public var clip: UUID
    public var state: State
    /// Passes played (1.5: halfway through the second).
    public var progress: Double
    public var sources: [UUID]

    public init(track: UUID, clip: UUID, state: State, progress: Double, sources: [UUID]) {
        self.track = track; self.clip = clip; self.state = state; self.progress = progress; self.sources = sources
    }
}

/// The motion clock and the playing clips, sent to clients 10 times a second while anything plays.
public struct MotionStatus: Codable, Equatable {
    /// Seconds on the clock.
    public var clock: Double
    public var rolling: Bool
    public var sync: MotionSync
    /// The last timecode heard ("01:00:12:04"), for MTC and LTC.
    public var timecode: String?
    public var clips: [MotionClipStatus]

    public init(clock: Double = 0, rolling: Bool = true, sync: MotionSync = .none, timecode: String? = nil, clips: [MotionClipStatus] = []) {
        self.clock = clock; self.rolling = rolling; self.sync = sync; self.timecode = timecode; self.clips = clips
    }

    public func clip(_ id: UUID) -> MotionClipStatus? { clips.first { $0.clip == id } }
}

extension MotionClip {
    /// The point `progress` passes in, in the venue, for source `member` (wander gives each its own).
    public func point(at progress: Double, member: Int = 0) -> Position {
        let f = MotionClip.place(progress + offset, direction: shape.hasDirection ? direction : .forward)
        return local(shape.hasDirection ? easing.apply(f) : f, progress: progress, member: member)
    }

    /// A spread source `member`'s place off the path: its own fixed direction and distance, up to
    /// `scatter` of half the clip's size, turned with the clip.
    func scattered(_ p: Position, member: Int) -> Position {
        let s = MotionClip.seeds(id, member + 101)
        let angle = 2 * Double.pi * s.0, r = scatter * s.1.squareRoot()
        let x = r * cos(angle) * sizeX / 2, y = r * sin(angle) * sizeY / 2
        let z = scatter * (2 * s.2 - 1) * sizeZ / 2
        let a = rotation * .pi / 180
        return Position(p.x + x * cos(a) - y * sin(a), p.y + x * sin(a) + y * cos(a), p.z + z)
    }

    /// Sums of slow sines at unrelated rates, staying within -1 to 1 (wander and swarm).
    static func wander(_ x: Double, _ s: (Double, Double, Double, Double, Double, Double)) -> (Double, Double, Double) {
        let tau = 2 * Double.pi
        return (0.6 * sin(tau * (0.37 * x + s.0)) + 0.4 * sin(tau * (0.89 * x + s.1)),
                0.6 * sin(tau * (0.41 * x + s.2)) + 0.4 * sin(tau * (0.97 * x + s.3)),
                0.6 * sin(tau * (0.29 * x + s.4)) + 0.4 * sin(tau * (0.71 * x + s.5)))
    }

    /// The corners of the triangle and square, in the clip's frame, from the stage side.
    static let triangleCorners: [Position] = (0..<3).map { k in
        let a = 2 * Double.pi * Double(k) / 3
        return Position(sin(a), -cos(a), 0)
    }
    static let squareCorners = [Position(0, -1, 0), Position(1, -1, 0), Position(1, 1, 0), Position(-1, 1, 0), Position(-1, -1, 0)]

    /// Where along a pass (0 to 1) `x` passes in is, running `direction`.
    static func place(_ x: Double, direction: MotionDirection) -> Double {
        switch direction {
        case .forward: return x - x.rounded(.down)
        case .backward: let y = -x; return y - y.rounded(.down)
        case .pingPong:
            let m = x.truncatingRemainder(dividingBy: 2)
            let w = m < 0 ? m + 2 : m
            return w <= 1 ? w : 2 - w
        }
    }

    /// The path at `f` (0 to 1 of a pass) in the venue.
    func local(_ f: Double, progress: Double, member: Int) -> Position {
        let tau = 2 * Double.pi
        var u = 0.0, v = 0.0, w = 0.0
        switch shape {
        case .circle:
            u = sin(tau * f); v = -cos(tau * f)
        case .line:
            u = 2 * f - 1
        case .figure8:
            u = sin(tau * frequencyX * f + phase * .pi / 180); v = sin(tau * frequencyY * f)
        case .spiral:
            let r = inner + (1 - inner) * f, a = tau * turns * f
            u = r * sin(a); v = -r * cos(a); w = 2 * f - 1
        case .wander:
            // One set of slow sines per source.
            (u, v, w) = MotionClip.wander(progress + offset, MotionClip.seeds(id, member))
        case .swarm:
            // The flock's centre wanders; each source strays round it, faster.
            let x = progress + offset
            let c = MotionClip.wander(x, MotionClip.seeds(id, -1))
            let o = MotionClip.wander(x * swarmSpeed, MotionClip.seeds(id, member))
            let k = swarmSpread
            u = (1 - k) * c.0 + k * o.0; v = (1 - k) * c.1 + k * o.1; w = (1 - k) * c.2 + k * o.2
        case .triangle:
            let p = MotionClip.along(MotionClip.triangleCorners, closed: true, f)
            u = p.x; v = p.y
        case .square:
            let p = MotionClip.along(MotionClip.squareCorners, closed: true, f)
            u = p.x; v = p.y
        case .waveshaper:
            u = 2 * f - 1
            v = waveform.value(cycles * f + phase / 360)
        case .path:
            let p = MotionClip.along(points, closed: closed, f)
            u = p.x; v = p.y; w = p.z
        case .follow:
            return centre
        }
        // Size, tilt about local x, turn about the vertical, then the centre.
        let x = u * sizeX / 2, y0 = v * sizeY / 2, z0 = w * sizeZ / 2
        let t = tilt * .pi / 180
        let y = y0 * cos(t) - z0 * sin(t), z = y0 * sin(t) + z0 * cos(t)
        let a = rotation * .pi / 180
        return Position(centre.x + x * cos(a) - y * sin(a), centre.y + x * sin(a) + y * cos(a), centre.z + z)
    }

    /// Six phases from the clip's id and the source, the same on every Mac and every run.
    static func seeds(_ id: UUID, _ member: Int) -> (Double, Double, Double, Double, Double, Double) {
        let b = id.uuid
        let bytes = [b.0, b.1, b.2, b.3, b.4, b.5, b.6, b.7, b.8, b.9, b.10, b.11, b.12, b.13, b.14, b.15]
        func s(_ k: Int) -> Double {
            let a = Double(bytes[k % 16]) * 0.618_034 + Double(bytes[(k + 7) % 16]) * 0.414_214 + Double(member) * 0.316_228 * Double(k + 1)
            return a - a.rounded(.down)
        }
        return (s(0), s(1), s(2), s(3), s(4), s(5))
    }

    /// The point a share `f` of the way along a polyline, by length.
    static func along(_ points: [Position], closed: Bool, _ f: Double) -> Position {
        guard let first = points.first else { return Position(0, 0, 0) }
        guard points.count > 1 else { return first }
        let pts = closed ? points + [first] : points
        var lengths: [Double] = []
        var total = 0.0
        for k in 1..<pts.count {
            let a = pts[k - 1], b = pts[k]
            let d = ((b.x - a.x) * (b.x - a.x) + (b.y - a.y) * (b.y - a.y) + (b.z - a.z) * (b.z - a.z)).squareRoot()
            lengths.append(d)
            total += d
        }
        guard total > 0 else { return first }
        var want = min(max(f, 0), 1) * total
        for k in 0..<lengths.count {
            if want <= lengths[k] || k == lengths.count - 1 {
                let w = lengths[k] > 0 ? min(want / lengths[k], 1) : 0
                let a = pts[k], b = pts[k + 1]
                return Position(a.x + (b.x - a.x) * w, a.y + (b.y - a.y) * w, a.z + (b.z - a.z) * w)
            }
            want -= lengths[k]
        }
        return pts.last!
    }

    /// Points drawn in the venue as a path for this clip: the centre and size become the drawing's
    /// box, and the points go into the clip's frame (rotation and tilt are reset).
    public mutating func setPath(drawn: [Position]) {
        guard !drawn.isEmpty else { points = []; return }
        let xs = drawn.map(\.x), ys = drawn.map(\.y)
        let minX = xs.min()!, maxX = xs.max()!, minY = ys.min()!, maxY = ys.max()!
        centre = Position((minX + maxX) / 2, (minY + maxY) / 2, centre.z)
        sizeX = max(maxX - minX, 0.01); sizeY = max(maxY - minY, 0.01)
        rotation = 0; tilt = 0
        let step = max(1, (drawn.count + 1999) / 2000)
        let c = centre, hx = sizeX / 2, hy = sizeY / 2
        points = stride(from: 0, to: drawn.count, by: step).map { (k: Int) -> Position in
            let x: Double = min(max((drawn[k].x - c.x) / hx, -1), 1)
            let y: Double = min(max((drawn[k].y - c.y) / hy, -1), 1)
            return Position(x, y, 0)
        }
        shape = .path
    }
}

extension ShowState {
    /// The timecode triggers that recall this snapshot (by number, name or id).
    public func timecodeTriggers(recalling snapshot: Snapshot) -> [TimecodeTrigger] {
        show.motion.timecodeTriggers.filter { t in
            if case .recall(let which, _) = t.action { return self.snapshot(matching: which)?.id == snapshot.id }
            return false
        }.sorted { $0.seconds < $1.seconds }
    }

    /// The timecode triggers that GO this cue (by number or id).
    public func timecodeTriggers(going cue: Cue) -> [TimecodeTrigger] {
        show.motion.timecodeTriggers.filter { t in
            if case .go(let which?) = t.action { return self.cue(matching: which)?.id == cue.id }
            return false
        }.sorted { $0.seconds < $1.seconds }
    }
}

extension ShowState {
    /// A trigger action in words, with cues and snapshots named as the show has them now.
    public func describe(_ action: TriggerAction) -> String {
        switch action {
        case .go(let which?): return "GO cue " + (cue(matching: which)?.label ?? which)
        case .recall(let which, let f):
            return "recall snapshot " + (snapshot(matching: which)?.label ?? which) + (f.map { " over \($0) s" } ?? "")
        default: return action.description
        }
    }
}
