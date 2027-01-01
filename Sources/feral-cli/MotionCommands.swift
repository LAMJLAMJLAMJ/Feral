import FeralControl
import FeralOffline
import FeralScene
import Foundation

// feral-cli motion: the show's motion clips, tempo and timecode, in the running engine.
//
//   feral-cli motion                                   tracks, clips, scenes, tempo, and what plays
//   feral-cli motion add SHAPE SOURCE... [track=N] [row=R] [seconds=S | beats=B | bars=B] [size=W,D[,H]]
//             [centre=X,Y,Z] [rotation=DEG] [tilt=DEG] [loop=loop|once|N] [then=stop|next|first|random|row:N]
//             [start=free|beat|bar] [glide=S] [speed=X] [spacing=0-1] [shape=keep] [leader=SOURCE] [delay=S]
//             [ease=linear|easeIn|easeOut|easeInOut] [fadeout=S] [scatter=0-1] [wave=sine|triangle|saw|square]
//             [cycles=N] [spread=0-1] [jitter=X]
//                                                      add a clip (SHAPE: circle, line, figure8, spiral, wander,
//                                                      follow, triangle, square, waveshaper, swarm)
//   feral-cli motion mute|solo TRACK [on|off]          a track moves nothing (mute), or only solo tracks move
//   feral-cli motion copy TRACK ROW [to] TRACK ROW     copy a clip to another cell (move: the same, moving it)
//   feral-cli motion play|stop|pause|resume scene ROW | clip TRACK ROW | track TRACK [now]
//   feral-cli motion play|pause|stop                   the motion clock (Play, Pause) or every clip (stop)
//   feral-cli motion bpm 120 [4]                       the tempo (and beats in a bar)
//   feral-cli motion speed 1.5                         every clip's speed
//   feral-cli motion sync internal | mtc | ltc INPUT   what the clock follows
//   feral-cli motion scene ROW NAME                    name a scene
//   feral-cli motion at TIME play scene 2              a timecode trigger (any motion action, or go CUE)
//   feral-cli motion at clear                          remove every timecode trigger
//   feral-cli motion remove TRACK                      remove a track and its clips
//   feral-cli ltc-wav OUT.wav [--start 01:00:00:00] [--seconds 60] [--fps 25]   an LTC test file

/// A motion action from words: play scene 2, stop clip 1 3, pause track 2, play [now].
func parseMotionAction(_ words: [String]) -> MotionAction {
    var w = words
    let now = w.last == "now"
    if now { w.removeLast() }
    guard let first = w.first, let verb = MotionAction.Verb(rawValue: first) else {
        fail("motion: start with play, resume, pause or stop")
    }
    w.removeFirst()
    switch (w.first, w.count) {
    case (nil, 0): return MotionAction(verb, now: now)
    case ("scene", 2): return MotionAction(verb, row: w[1], now: now)
    case ("track", 2): return MotionAction(verb, track: w[1], now: now)
    case ("clip", 3): return MotionAction(verb, track: w[1], row: w[2], now: now)
    default: fail("motion \(first): then scene ROW, clip TRACK ROW or track TRACK (and now to skip the beat)")
    }
}

/// A new clip from `motion add`'s words, and the track to put it on.
func parseMotionClip(_ words: [String], _ state: ShowState) -> MotionTrack {
    var w = words
    guard !w.isEmpty, let shape = MotionShape(rawValue: w.removeFirst()) else {
        fail("motion add: the shape first: " + MotionShape.allCases.filter { $0 != .path }.map(\.rawValue).joined(separator: ", "))
    }
    var sources: [UUID] = []
    var settings: [String: String] = [:]
    for word in w {
        if let eq = word.firstIndex(of: "=") {
            settings[String(word[..<eq]).lowercased()] = String(word[word.index(after: eq)...])
        } else {
            guard let s = state.source(matching: word) else { fail("motion add: no source \(word)") }
            sources.append(s.id)
        }
    }
    func take(_ key: String) -> String? { settings.removeValue(forKey: key) }
    func number(_ key: String) -> Double? {
        guard let t = take(key) else { return nil }
        guard let n = Double(t) else { fail("motion add: \(key)= needs a number") }
        return n
    }
    func numbers(_ key: String) -> [Double]? {
        guard let t = take(key) else { return nil }
        let v = t.split(whereSeparator: { $0 == "," || $0 == "x" }).compactMap { Double($0) }
        guard !v.isEmpty else { fail("motion add: \(key)= needs numbers separated by commas") }
        return v
    }
    let motion = state.show.motion
    let trackNumber = number("track").map(Int.init) ?? ((motion.tracks.map(\.number).max() ?? 0) + 1)
    var track = motion.tracks.first { $0.number == trackNumber } ?? MotionTrack(number: trackNumber)
    if !sources.isEmpty { track.sources = sources }
    if track.sources.isEmpty && track.sourceGroup == nil { fail("motion add: name the sources it moves: feral-cli motion add circle 1 2") }
    let row = number("row").map(Int.init) ?? ((track.clips.map(\.row).max() ?? 0) + 1)
    var c = MotionClip(row: row, shape: shape)
    if let old = track.clip(row: row) { c.id = old.id }
    // Centre on the listener, at ear height, unless told.
    c.centre = state.system.listener.position
    c.centre.z = 1.6
    if let s = number("seconds") { c.length = s; c.unit = .seconds }
    if let b = number("beats") { c.length = b; c.unit = .beats }
    if let b = number("bars") { c.length = b; c.unit = .bars }
    if let v = numbers("size") {
        c.sizeX = v[0]; c.sizeY = v.count > 1 ? v[1] : v[0]
        if v.count > 2 { c.sizeZ = v[2] }
    }
    if let v = numbers("centre") ?? numbers("center") {
        guard v.count == 3 else { fail("motion add: centre=X,Y,Z") }
        c.centre = Position(v[0], v[1], v[2])
    }
    if let r = number("rotation") { c.rotation = r }
    if let t = number("tilt") { c.tilt = t }
    if let g = number("glide") { c.glideSeconds = g }
    if let s = number("speed") { c.speed = s }
    if let s = number("spacing") { c.spacing = s }
    if let o = number("offset") { c.offset = o }
    if let d = number("delay") { c.delaySeconds = d }
    if let l = take("loop") {
        switch l {
        case "loop": c.loop = .loop
        case "once": c.loop = .once
        default:
            guard let n = Int(l) else { fail("motion add: loop=loop, once or a number of passes") }
            c.loop = .repeat; c.repeats = n
        }
    }
    if let t = take("then") {
        if t.hasPrefix("row:"), let n = Int(t.dropFirst(4)) {
            c.finish = .jump; c.jumpRow = n
        } else {
            guard let f = MotionFinish(rawValue: t) else { fail("motion add: then=stop, next, previous, first, random or row:N") }
            c.finish = f
        }
        if c.loop == .loop { c.loop = .once }
    }
    if let s = take("start") {
        guard let v = MotionStart(rawValue: s) else { fail("motion add: start=free, beat or bar") }
        c.startOn = v
    }
    if let d = take("direction") {
        guard let v = MotionDirection(rawValue: d) else { fail("motion add: direction=forward, backward or pingPong") }
        c.direction = v
    }
    if take("shape") == "keep" { c.groupMode = .keepShape }
    if let l = take("leader") {
        guard let s = state.source(matching: l) else { fail("motion add: no source \(l) to follow") }
        c.leader = s.id
    }
    if shape == .follow && c.leader == nil { fail("motion add follow: leader=SOURCE, the source to follow") }
    if let e = take("ease") {
        guard let v = MotionEasing(rawValue: e) else { fail("motion add: ease=linear, easeIn, easeOut or easeInOut") }
        c.easing = v
    }
    if let f = number("fadeout") { c.fadeOutSeconds = f }
    if let s = number("scatter") { c.scatter = s }
    if let w = take("wave") {
        guard let v = MotionWaveform(rawValue: w) else { fail("motion add: wave=sine, triangle, saw or square") }
        c.waveform = v
    }
    if let n = number("cycles") { c.cycles = n }
    if let s = number("spread") { c.swarmSpread = s }
    if let s = number("jitter") { c.swarmSpeed = s }
    if let n = take("name") { c.name = n }
    guard settings.isEmpty else { fail("motion add: \(settings.keys.sorted().joined(separator: ", "))? See feral-cli help") }
    do { try c.check("motion add") } catch { fail("\(error)") }
    track.clips.removeAll { $0.row == row }
    track.clips.append(c)
    return track
}

func printMotion(_ state: ShowState, _ status: MotionStatus?) {
    let m = state.show.motion
    let t = m.tempo
    print("tempo:  \(t.bpm) BPM, \(t.beatsPerBar) beats a bar, speed \(t.speed); clock: \(t.sync.label)"
          + (t.sync == .ltc ? " on input \(t.ltcInput ?? 0)" : "") + "; timecode \(t.fps) fps" + (t.chase ? ", chase on" : ""))
    if let s = status {
        print("clock:  " + (s.timecode ?? Timecode(seconds: s.clock).description) + (s.rolling ? " running" : " stopped"))
    }
    if m.tracks.isEmpty { print("no motion tracks; add a clip with feral-cli motion add circle 1") }
    for track in m.tracks.sorted(by: { $0.number < $1.number }) {
        let names = track.members(in: state).compactMap { state.source($0)?.label }.joined(separator: ", ")
        let flags = (track.muted ? " MUTED" : "") + (track.solo ? " SOLO" : "")
        print("track \(track.label): \(names.isEmpty ? "no sources" : names)" + flags)
        for c in track.clips.sorted(by: { $0.row < $1.row }) {
            let playing = status?.clip(c.id).map { "  \($0.state.rawValue.uppercased()) pass \(String(format: "%.2f", $0.progress))" } ?? ""
            let unit = c.unit == .seconds ? "s" : c.unit.rawValue
            print("  row \(c.row)\(m.sceneName(c.row).map { " (\($0))" } ?? ""): \(c.label), \(c.length) \(unit), "
                  + "\(c.loop == .repeat ? "\(c.repeats) passes" : c.loop.rawValue), then \(c.finish.rawValue), start \(c.startOn.rawValue)" + playing)
        }
    }
    for trig in m.timecodeTriggers.sorted(by: { $0.seconds < $1.seconds }) {
        print("at \(Timecode.label(trig.seconds, fps: t.fps)): \(trig.action)")
    }
}

/// feral-cli ltc-wav: a mono WAV of LTC, to play into Feral's LTC input for testing.
func writeLTCFile(_ files: [String]) {
    guard files.count == 1 else { fail("ltc-wav OUT.wav [--start 01:00:00:00] [--seconds 60] [--fps 25]") }
    let f = fps ?? 25
    guard [24.0, 25, 30].contains(f) else { fail("--fps must be 24, 25 or 30") }
    guard let s = Timecode.seconds(startTime ?? "01:00:00:00", fps: f) else { fail("--start must be HH:MM:SS:FF") }
    let length = seconds ?? 60
    let audio = LTCDecoder.encode(start: Timecode(seconds: s, fps: f), frames: Int(length * f), sampleRate: 48_000, level: 0.25)
    do {
        try WAV(sampleRate: 48_000, channels: [audio]).write(to: URL(fileURLWithPath: files[0]))
        print("wrote \(files[0]): \(length) s of \(Int(f)) fps LTC from \(Timecode(seconds: s, fps: f)), 48 kHz, -12 dBFS")
    } catch { fail("\(error)") }
}

#if canImport(Network)
func runMotionCommand(_ args: [String]) {
    let session = EngineSession(host: host, port: enginePort())
    let state = session.connect()
    defer { session.close() }
    func applied(_ c: Command) {
        session.send(.apply(command: c), until: { e in
            if case .applied(_, let origin, let command) = e { return origin == "feral-cli" && command == c }
            return false
        })
    }
    func motionStatus() -> MotionStatus? {
        guard case .motion(let s) = session.send(.refresh, until: { if case .motion = $0 { return true }; return false }) else { return nil }
        return s
    }
    let m = state.show.motion
    func transport(_ tempo: MotionTempo, scenes: [MotionScene]? = nil, triggers: [TimecodeTrigger]? = nil) {
        do { try tempo.check() } catch { fail("\(error)") }
        applied(.setMotionTransport(tempo: tempo, scenes: scenes ?? m.scenes, timecodeTriggers: triggers ?? m.timecodeTriggers))
    }
    switch args.first ?? "list" {
    case "list", "status":
        printMotion(state, motionStatus())
    case "add":
        let track = parseMotionClip(Array(args.dropFirst()), state)
        applied(.setMotionTrack(track: track))
        print("track \(track.label): clip on row \(track.clips.last!.row), \(track.clips.last!.label); "
              + "play it with feral-cli motion play clip \(track.number) \(track.clips.last!.row)")
    case "mute", "solo":
        guard args.count >= 2, var t = m.track(matching: args[1]) else { fail("motion \(args[0]) TRACK [on|off]") }
        let current = args[0] == "mute" ? t.muted : t.solo
        let on: Bool
        switch args.count > 2 ? args[2] : "" {
        case "": on = !current
        case "on": on = true
        case "off": on = false
        default: fail("motion \(args[0]) TRACK on or off")
        }
        if args[0] == "mute" { t.muted = on } else { t.solo = on }
        applied(.setMotionTrack(track: t))
        print("track \(t.label): \(args[0]) \(on ? "on" : "off")")
    case "copy", "move":
        let w = args.dropFirst().filter { $0 != "to" }
        guard w.count == 4, let from = m.track(matching: w[w.startIndex]), let to = m.track(matching: w[w.startIndex + 2]),
              let fromRow = m.row(matching: w[w.startIndex + 1]), let toRow = m.row(matching: w[w.startIndex + 3]) else {
            fail("motion \(args[0]) TRACK ROW to TRACK ROW")
        }
        do {
            for c in try MotionSettings.copy(m, from: (from.id, fromRow), to: (to.id, toRow), move: args[0] == "move") { applied(c) }
        } catch { fail("\(error)") }
        print("\(args[0] == "move" ? "moved" : "copied") track \(from.label) row \(fromRow) to track \(to.label) row \(toRow)")
    case "remove":
        guard args.count == 2, let t = m.track(matching: args[1]) else { fail("motion remove TRACK (a number from feral-cli motion)") }
        applied(.removeMotionTrack(id: t.id))
        print("removed track \(t.label)")
    case "play", "stop", "pause", "resume":
        let a = parseMotionAction(args)
        session.send(.motion(action: a), waiting: 0.5)
        print("motion: \(a)")
    case "bpm":
        guard args.count >= 2, let b = Double(args[1]) else { fail("motion bpm 120 [beats a bar]") }
        var t = m.tempo
        t.bpm = b
        if args.count > 2 { guard let n = Int(args[2]) else { fail("beats in a bar is a whole number") }; t.beatsPerBar = n }
        transport(t)
        print("tempo \(t.bpm) BPM, \(t.beatsPerBar) beats a bar")
    case "speed":
        guard args.count == 2, let s = Double(args[1]) else { fail("motion speed 1.5") }
        var t = m.tempo
        t.speed = s
        transport(t)
        print("every clip at \(s) times its speed")
    case "sync":
        var t = m.tempo
        switch args.count > 1 ? args[1] : "" {
        case "internal", "none": t.sync = .none
        case "mtc": t.sync = .mtc
        case "ltc":
            guard args.count == 3, let n = Int(args[2]) else { fail("motion sync ltc INPUT (the Feral input LTC comes in on)") }
            t.sync = .ltc; t.ltcInput = n
        default: fail("motion sync internal, mtc, or ltc INPUT")
        }
        transport(t)
        print("the motion clock follows \(t.sync.label)" + (t.sync == .ltc ? " on input \(t.ltcInput!)" : ""))
    case "scene":
        guard args.count >= 3, let row = Int(args[1]) else { fail("motion scene ROW NAME") }
        var scenes = m.scenes.filter { $0.row != row }
        scenes.append(MotionScene(row: row, name: args[2...].joined(separator: " ")))
        transport(m.tempo, scenes: scenes.sorted { $0.row < $1.row })
        print("scene \(row) is \(args[2...].joined(separator: " "))")
    case "at":
        guard args.count >= 2 else { fail("motion at TIME play scene 2, motion at TIME go CUE, or motion at clear") }
        if args[1] == "clear" { transport(m.tempo, triggers: []); print("no timecode triggers"); return }
        let rate = fps ?? m.tempo.fps
        guard let s = Timecode.seconds(args[1], fps: rate) else { fail("motion at: a time is HH:MM:SS:FF (at --fps, default the show's \(m.tempo.fps))") }
        let rest = Array(args.dropFirst(2))
        let action: TriggerAction
        switch rest.first {
        case "go": action = .go(cue: rest.count > 1 ? rest[1] : nil)
        case "recall":
            guard rest.count >= 2, let snap = state.snapshot(matching: rest[1]) else { fail("motion at TIME recall SNAPSHOT") }
            action = .recall(snapshot: snap.id.uuidString, fadeSeconds: fade)
        case "stop" where rest.count == 2 && rest[1] == "fades": action = .stop
        default: action = .motion(action: parseMotionAction(rest))
        }
        transport(m.tempo, triggers: m.timecodeTriggers + [TimecodeTrigger(seconds: s, action: action)])
        print("at \(Timecode.label(s, fps: rate)): \(action)")
    case "fps":
        guard args.count == 2, let f = Double(args[1]), MotionTempo.frameRates.contains(where: { abs($0 - f) < 0.001 }) else {
            fail("motion fps 24, 25, 29.97 (drop frame) or 30")
        }
        var t = m.tempo
        t.fps = f
        transport(t)
        print("timecode triggers are at \(f) fps")
    case "chase":
        guard args.count == 2, ["on", "off"].contains(args[1]) else { fail("motion chase on or off") }
        var t = m.tempo
        t.chase = args[1] == "on"
        transport(t)
        print("chase \(args[1]): " + (t.chase ? "a timecode jump recalls the snapshot that should be up" : "a timecode jump fires nothing"))
    case let other:
        fail("motion \(other)? Try feral-cli help")
    }
}
#endif
