import FeralScene
import Foundation

// What OSC and MIDI mean to the show: Feral's own OSC namespace, ADM-OSC, the trigger map and MIDI
// Show Control, turned into actions for the engine. Pure, so every message is tested without a
// network; the engine runs the actions exactly as it runs the app's requests.
//
// Feral's namespace (n is a source, snapshot or cue number as the app shows it):
//
//   /feral/go [CUE]                         GO: the next cue, or cue CUE
//   /feral/cue/{n}/go                       run cue n ("12.5" works)
//   /feral/stop                             stop every running fade
//   /feral/snapshot/{n}/recall [SECONDS]    recall snapshot n (over its own time, or SECONDS)
//   /feral/snapshot/store [NAME]            store every source as a new snapshot
//   /feral/save                             save the show
//   /feral/master DB, /master/mute 0|1      the Master fader; also /reverb DB, /reverb/mute 0|1
//   /feral/source/{n}/xyz X Y Z             move a source (metres, venue frame); also /xy X Y and /x, /y, /z
//   /feral/source/{n}/gain DB               also /mute 0|1, /width DEGREES, /lfe DB (or "off")
//   /feral/source/{n}/send/{group} DB       a send level, group by number or name
//   /feral/source/{n}/release               hand the source's position back to cues
//   /feral/source/{n}/room {room}           play into a room (number or name; "off" for none)
//   /feral/source/{n}/reverb DB             the send to its room's tail; /early DB (or "off")
//   /feral/room/{r}/decay SECONDS           a room's mid decay; also /level DB, /early DB,
//                                           /predelay MS, /mute 0|1, /absorption 0-1,
//                                           /lowdecay X, /highdecay X (multiples of the mid decay),
//                                           /size W D H (metres), /preset NAME, the late layer's
//                                           /close DB, /far DB, /linearity 0-1, /fadein 0|1,
//                                           /onset MS|auto, /hpf HZ, /lpf HZ (0 off),
//                                           /gainshape -1..1, /delayshape -1..1
//   /feral/motion/play, /pause, /resume, /stop   the motion clock (play, pause), every paused clip
//                                           (resume), every clip (stop)
//   /feral/motion/scene/{row}/play ["now"]  also /resume, /pause, /stop: a scene (row, by number or name)
//   /feral/motion/clip/{track}/{row}/play   also /resume, /pause, /stop ("now" skips start on beat or bar)
//   /feral/motion/track/{track}/stop        also /pause, /resume: the track's playing clip
//   /feral/motion/bpm BPM, /speed X         the tempo, and the speed of every clip
//   /feral/motion/clip/{track}/{row}/speed X   also /length X, /centre X Y Z, /size W D [H],
//                                           /rotation DEG, /tilt DEG, /offset 0-1, /spacing 0-1,
//                                           /glide SECONDS, /scatter 0-1, /fadeout SECONDS
//   /feral/motion/track/{track}/mute 0|1    also /solo 0|1 (no argument: toggle)
//   /feral/subscribe [PORT] ["adm"]         send me every change (to PORT, else to where this came from)
//   /feral/unsubscribe [PORT]
//   /feral/ping                             answers /feral/pong
//
// ADM-OSC 1.0 (https://immersive-audio-live.github.io/ADM-OSC/), object n is source n:
//
//   /adm/obj/{n}/xyz X Y Z, /x, /y, /z      -1 to 1, mapped onto the show's ADM box
//   /adm/obj/{n}/aed AZ EL D, /azim, /elev, /dist
//   /adm/obj/{n}/gain LINEAR, /mute 0|1, /w 0-1 (width, 1 is 180 degrees)
//
// A position from OSC takes the source over from cues (see PositionOwner).

/// What the engine does for a message.
public enum ControlAction: Equatable {
    case go(cue: String?)
    case recall(snapshot: String, fadeSeconds: Double?)
    case stopFades
    case save
    /// Applies a command, as a client's request does.
    case apply(Command)
    /// Live values for sources. With an owner, the sources whose position it sets belong to it.
    case update([SourceUpdate], owner: PositionOwner?)
    /// Hands sources' positions back to cues.
    case release([UUID])
    /// Sends every change to the sender (or to `port` on the sender's address).
    case subscribe(port: Int?, adm: Bool)
    case unsubscribe(port: Int?)
    /// Answers the sender.
    case reply(OSCMessage)
    /// Plays, stops, pauses or resumes motion.
    case motion(MotionAction)
}

public struct ControlMapper {
    public let state: ShowState

    public init(state: ShowState) {
        self.state = state
    }

    private var box: ADMBox { state.show.control.admBox }

    // MARK: OSC

    /// The actions for a message in Feral's or ADM-OSC's namespace. Throws, with a reason for the
    /// log, for anything else or anything malformed.
    public func actions(for m: OSCMessage) throws -> [ControlAction] {
        let p = m.parts.map(String.init)
        guard let root = p.first else { throw OSCError("an empty address") }
        switch root {
        case "feral": return try feral(Array(p.dropFirst()), m)
        case "adm": return try adm(Array(p.dropFirst()), m)
        default: throw OSCError("\(m.address) is not a Feral or ADM-OSC address")
        }
    }

    private func feral(_ p: [String], _ m: OSCMessage) throws -> [ControlAction] {
        let args = m.arguments
        switch (p.first ?? "", p.count) {
        case ("go", 1):
            return [.go(cue: args.first?.text)]
        case ("cue", 3) where p[2] == "go":
            return [.go(cue: p[1])]
        case ("stop", 1):
            return [.stopFades]
        case ("save", 1):
            return [.save]
        case ("ping", 1):
            return [.reply(OSCMessage("/feral/pong", args))]
        case ("snapshot", 3) where p[2] == "recall":
            let fade = try args.first.map { try seconds($0) }
            return [.recall(snapshot: p[1], fadeSeconds: fade)]
        case ("snapshot", 2) where p[1] == "store":
            let n = state.nextSnapshotNumber
            let name = args.first?.text ?? "Snapshot \(n)"
            return [.apply(.captureSnapshot(capture: SnapshotCapture(number: n, name: name)))]
        case ("subscribe", 1):
            return [.subscribe(port: try args.first(where: { $0.number != nil }).map { try port($0) },
                               adm: args.contains { $0.text?.lowercased() == "adm" })]
        case ("unsubscribe", 1):
            return [.unsubscribe(port: try args.first.map { try port($0) })]
        case ("source", 3...):
            return try source(p, m)
        case ("room", 3):
            return try room(p, m)
        case ("master", 1), ("master", 2), ("reverb", 1), ("reverb", 2):
            try count(args, 1, m)
            var mix = state.mix
            let v = try num(args[0], m)
            let master = p[0] == "master"
            if p.count == 2 {
                guard p[1] == "mute" else { throw OSCError("no Feral command \(m.address)") }
                if master { mix.masterMute = v != 0 } else { mix.reverbMute = v != 0 }
            } else {
                let db = min(max(v, Mix.range.lowerBound), Mix.range.upperBound)
                if master { mix.masterDB = db } else { mix.reverbDB = db }
            }
            return [.apply(.setMix(mix: mix))]
        case ("motion", 2...):
            return try motion(p, m)
        default:
            throw OSCError("no Feral command \(m.address)")
        }
    }

    // MARK: Motion

    private func motion(_ p: [String], _ m: OSCMessage) throws -> [ControlAction] {
        let a = m.arguments
        let now = a.contains { $0.text?.lowercased() == "now" }
        func verb(_ s: String) throws -> MotionAction.Verb {
            guard let v = MotionAction.Verb(rawValue: s.lowercased()) else { throw OSCError("\(m.address): \(s) is not play, resume, pause or stop") }
            return v
        }
        var motion = state.show.motion
        switch (p[1], p.count) {
        case (_, 2) where MotionAction.Verb(rawValue: p[1]) != nil:
            return [.motion(MotionAction(try verb(p[1]), now: now))]
        case ("bpm", 2), ("speed", 2):
            try count(a, 1, m)
            if p[1] == "bpm" { motion.tempo.bpm = try num(a[0], m) } else { motion.tempo.speed = try num(a[0], m) }
            try motion.tempo.check()
            return [.apply(.setMotionTransport(tempo: motion.tempo, scenes: motion.scenes, timecodeTriggers: motion.timecodeTriggers))]
        case ("scene", 4):
            return [.motion(MotionAction(try verb(p[3]), row: p[2], now: now))]
        case ("track", 4) where p[3] == "mute" || p[3] == "solo":
            guard var track = motion.track(matching: p[2]) else { throw OSCError("\(m.address): no motion track \(p[2])") }
            let on: Bool
            if let first = a.first {
                on = try num(first, m) != 0
            } else {
                on = p[3] == "mute" ? !track.muted : !track.solo
            }
            if p[3] == "mute" { track.muted = on } else { track.solo = on }
            return [.apply(.setMotionTrack(track: track))]
        case ("track", 4):
            return [.motion(MotionAction(try verb(p[3]), track: p[2], now: now))]
        case ("clip", 5) where MotionAction.Verb(rawValue: p[4]) != nil:
            return [.motion(MotionAction(try verb(p[4]), track: p[2], row: p[3], now: now))]
        case ("clip", 5):
            guard var track = motion.track(matching: p[2]) else { throw OSCError("\(m.address): no motion track \(p[2])") }
            guard let row = motion.row(matching: p[3]), let k = track.clips.firstIndex(where: { $0.row == row }) else {
                throw OSCError("\(m.address): track \(track.label) has no clip on row \(p[3])")
            }
            var c = track.clips[k]
            switch p[4] {
            case "speed": try count(a, 1, m); c.speed = try num(a[0], m)
            case "length": try count(a, 1, m); c.length = try num(a[0], m)
            case "centre", "center", "xyz":
                try count(a, 3, m); c.centre = Position(try num(a[0], m), try num(a[1], m), try num(a[2], m))
            case "size":
                guard a.count == 2 || a.count == 3 else { throw OSCError("\(m.address) takes a width, a depth and a height (optional)") }
                c.sizeX = try num(a[0], m); c.sizeY = try num(a[1], m)
                if a.count == 3 { c.sizeZ = try num(a[2], m) }
            case "rotation": try count(a, 1, m); c.rotation = try num(a[0], m)
            case "tilt": try count(a, 1, m); c.tilt = try num(a[0], m)
            case "offset": try count(a, 1, m); c.offset = try num(a[0], m)
            case "spacing": try count(a, 1, m); c.spacing = try num(a[0], m)
            case "glide": try count(a, 1, m); c.glideSeconds = try num(a[0], m)
            case "scatter": try count(a, 1, m); c.scatter = try num(a[0], m)
            case "fadeout": try count(a, 1, m); c.fadeOutSeconds = try num(a[0], m)
            default: throw OSCError("no motion clip setting \(p[4])")
            }
            try c.check("\(m.address)")
            track.clips[k] = c
            return [.apply(.setMotionTrack(track: track))]
        default:
            throw OSCError("no Feral command \(m.address)")
        }
    }

    /// A room by number or name.
    private func findRoom(_ key: String) -> Room? {
        state.show.rooms.first { Int(key) == $0.number || $0.name.lowercased() == key.lowercased() }
    }

    private func room(_ p: [String], _ m: OSCMessage) throws -> [ControlAction] {
        guard var r = findRoom(p[1]) else { throw OSCError("\(m.address): no room \(p[1])") }
        let a = m.arguments
        switch p[2] {
        case "decay": try count(a, 1, m); r.decayS = try num(a[0], m)
        case "level": try count(a, 1, m); r.levelDB = try num(a[0], m)
        case "early": try count(a, 1, m); r.earlyDB = try num(a[0], m)
        case "predelay": try count(a, 1, m); r.predelayMS = try num(a[0], m)
        case "mute": try count(a, 1, m); r.mute = try num(a[0], m) != 0
        case "absorption": try count(a, 1, m); r.absorption = try num(a[0], m)
        case "lowdecay": try count(a, 1, m); r.lowDecay = try num(a[0], m)
        case "highdecay": try count(a, 1, m); r.highDecay = try num(a[0], m)
        case "close": try count(a, 1, m); r.late.closeDB = try num(a[0], m); r.late.distance = true
        case "far": try count(a, 1, m); r.late.farDB = try num(a[0], m); r.late.distance = true
        case "linearity": try count(a, 1, m); r.late.linearity = try num(a[0], m)
        case "fadein": try count(a, 1, m); r.late.fadeIn = try num(a[0], m) != 0
        case "onset":
            try count(a, 1, m)
            if a[0].text?.lowercased() == "auto" { r.late.onsetAuto = true } else { r.late.onsetAuto = false; r.late.onsetMS = try num(a[0], m) }
        case "hpf": try count(a, 1, m); r.late.hpfHz = try num(a[0], m)
        case "lpf": try count(a, 1, m); r.late.lpfHz = try num(a[0], m)
        case "gainshape": try count(a, 1, m); r.late.gainShape = try num(a[0], m)
        case "delayshape": try count(a, 1, m); r.late.delayShape = try num(a[0], m)
        case "size" where a.count == 1:
            // One value: the perceptual size, 0 to 100.
            r = r.with(.size, try num(a[0], m))
        case "size":
            try count(a, 3, m)
            r.width = try num(a[0], m); r.depth = try num(a[1], m); r.height = try num(a[2], m)
        case let name where Room.Perceptual(rawValue: name) != nil:
            try count(a, 1, m)
            r = r.with(Room.Perceptual(rawValue: name)!, try num(a[0], m))
        case "preset":
            try count(a, 1, m)
            guard let name = a[0].text?.lowercased(), let preset = Room.Preset(rawValue: name) else {
                throw OSCError("\(m.address): presets are " + Room.Preset.allCases.map(\.rawValue).joined(separator: ", "))
            }
            r = r.with(preset)
        default:
            throw OSCError("no Feral command \(m.address)")
        }
        return [.apply(.setRoom(room: r))]
    }

    private func source(_ p: [String], _ m: OSCMessage) throws -> [ControlAction] {
        guard let n = Int(p[1]), let s = state.show.sources.first(where: { $0.number == n }) else {
            throw OSCError("\(m.address): no source \(p[1])")
        }
        let a = m.arguments
        var v = SourceValues()
        var claims = false
        // p is ["source", n, command, ...].
        switch (p[2], p.count) {
        case ("xyz", 3):
            try count(a, 3, m)
            v.position = Position(try num(a[0], m), try num(a[1], m), try num(a[2], m))
            claims = true
        case ("xy", 3):
            try count(a, 2, m)
            v.position = Position(try num(a[0], m), try num(a[1], m), s.position.z)
            claims = true
        case ("x", 3), ("y", 3), ("z", 3):
            try count(a, 1, m)
            var pos = s.position
            let x = try num(a[0], m)
            switch p[2] { case "x": pos.x = x; case "y": pos.y = x; default: pos.z = x }
            v.position = pos
            claims = true
        case ("gain", 3):
            try count(a, 1, m)
            v.gainDB = try num(a[0], m)
        case ("mute", 3):
            try count(a, 1, m)
            v.mute = try num(a[0], m) != 0
        case ("width", 3):
            try count(a, 1, m)
            v.width = try num(a[0], m)
        case ("lfe", 3):
            if a.isEmpty || a[0] == .none || a[0].text?.lowercased() == "off" {
                v.lfeOff = true
            } else {
                v.lfeDB = try num(a[0], m)
            }
        case ("send", 4):
            try count(a, 1, m)
            let key = p[3]
            guard let g = state.show.groups.first(where: { Int(key) == $0.number || $0.name.lowercased() == key.lowercased() }) else {
                throw OSCError("\(m.address): no group \(key)")
            }
            let db = try num(a[0], m)
            var sends = s.sends
            if let i = sends.firstIndex(where: { $0.group == g.id }) { sends[i].gainDB = db } else { sends.append(GroupSend(group: g.id, gainDB: db)) }
            v.sends = sends
        case ("release", 3):
            return [.release([s.id])]
        case ("room", 4), ("room", 3):
            // /feral/source/n/room/{room} or /feral/source/n/room {room}
            let key = p.count == 4 ? p[3] : (a.first?.text ?? "off")
            var rv = s.reverb ?? SourceReverb(room: nil)
            if key.lowercased() == "off" {
                rv.room = nil
            } else {
                guard let r = findRoom(key) else { throw OSCError("\(m.address): no room \(key)") }
                rv.room = r.id
            }
            v.reverb = rv
        case ("reverb", 3):
            try count(a, 1, m)
            guard var rv = s.reverb, rv.room != nil else { throw OSCError("\(m.address): source \(s.label) plays into no room") }
            rv.sendDB = try num(a[0], m)
            v.reverb = rv
        case ("early", 3):
            guard var rv = s.reverb, rv.room != nil else { throw OSCError("\(m.address): source \(s.label) plays into no room") }
            if a.isEmpty || a[0] == .none || a[0].text?.lowercased() == "off" {
                rv.early = false
            } else {
                rv.early = true
                rv.earlyDB = try num(a[0], m)
            }
            v.reverb = rv
        default:
            throw OSCError("no Feral command \(m.address)")
        }
        return [.update([SourceUpdate(id: s.id, values: v)], owner: claims ? .osc : nil)]
    }

    private func adm(_ p: [String], _ m: OSCMessage) throws -> [ControlAction] {
        guard p.count == 3, p[0] == "obj" else { throw OSCError("no ADM-OSC object command \(m.address)") }
        guard let n = Int(p[1]), let s = state.show.sources.first(where: { $0.number == n }) else {
            throw OSCError("\(m.address): no source \(p[1])")
        }
        let a = m.arguments
        let now = box.adm(s.position)
        var v = SourceValues()
        var claims = true
        switch p[2] {
        case "xyz":
            try count(a, 3, m)
            v.position = box.position(adm: try num(a[0], m), try num(a[1], m), try num(a[2], m))
        case "x", "y", "z":
            try count(a, 1, m)
            var c = now
            let x = try num(a[0], m)
            switch p[2] { case "x": c.x = x; case "y": c.y = x; default: c.z = x }
            v.position = box.position(adm: c.x, c.y, c.z)
        case "aed", "azim", "elev", "dist":
            var polar = ADMBox.polar(x: now.x, y: now.y, z: now.z)
            if p[2] == "aed" {
                try count(a, 3, m)
                polar = (try num(a[0], m), try num(a[1], m), try num(a[2], m))
            } else {
                try count(a, 1, m)
                let x = try num(a[0], m)
                switch p[2] { case "azim": polar.azimuth = x; case "elev": polar.elevation = x; default: polar.distance = x }
            }
            let c = ADMBox.cartesian(azimuth: polar.azimuth, elevation: polar.elevation, distance: polar.distance)
            v.position = box.position(adm: c.x, c.y, c.z)
        case "gain":
            try count(a, 1, m)
            let g = try num(a[0], m)
            v.gainDB = g <= 0 ? -144 : 20 * log10(g)
            claims = false
        case "mute":
            try count(a, 1, m)
            v.mute = try num(a[0], m) != 0
            claims = false
        case "w":
            try count(a, 1, m)
            v.width = min(max(try num(a[0], m), 0), 1) * 180
            claims = false
        case "name", "dref", "dmax", "lock", "config":
            return [] // accepted, not used
        default:
            throw OSCError("no ADM-OSC object command \(m.address)")
        }
        return [.update([SourceUpdate(id: s.id, values: v)], owner: claims ? .osc : nil)]
    }

    private func count(_ a: [OSCValue], _ n: Int, _ m: OSCMessage) throws {
        guard a.count >= n else { throw OSCError("\(m.address) needs \(n) number(s)") }
    }

    private func num(_ v: OSCValue, _ m: OSCMessage) throws -> Double {
        guard let n = v.number, n.isFinite else { throw OSCError("\(m.address): \(v.text ?? "an argument") is not a number") }
        return n
    }

    private func seconds(_ v: OSCValue) throws -> Double {
        guard let n = v.number, n.isFinite, (0...3600).contains(n) else { throw OSCError("a fade time must be from 0 to 3600 s") }
        return n
    }

    private func port(_ v: OSCValue) throws -> Int {
        guard let n = v.number, n == n.rounded(), (1...65_535).contains(n) else { throw OSCError("a port must be from 1 to 65535") }
        return Int(n)
    }

    // MARK: The trigger map and MSC

    /// The actions of the enabled triggers an OSC message matches.
    public func triggered(by m: OSCMessage) -> [ControlAction] {
        let value = m.arguments.first?.text
        return run { input in
            guard case .osc(let address, let want) = input, address == m.address else { return nil }
            if let want, want != value { return nil }
            return .some(value)
        }
    }

    /// The actions for a MIDI message: the triggers it matches, then, for MIDI Show Control sent to
    /// this engine with no trigger of its own, GO, STOP and RESUME.
    public func triggered(by m: MIDIMessage) -> [ControlAction] {
        let actions = run { input in
            switch (input, m) {
            case (.midiProgram(let c, let p), .programChange(let mc, let mp)):
                return match(c, mc) && match(p, mp) ? .some(String(mp)) : nil
            case (.midiNote(let c, let n), .noteOn(let mc, let mn, _)):
                return match(c, mc) && match(n, mn) ? .some(String(mn)) : nil
            case (.midiControl(let c, let cc, let v), .controlChange(let mc, let mcc, let mv)):
                return match(c, mc) && cc == mcc && match(v, mv) ? .some(String(mv)) : nil
            case (.msc(let cmd, let cue), .showControl(let msc)):
                guard forMe(msc), cmd == nil || cmd == msc.command, cue == nil || cue == msc.cue else { return nil }
                return .some(msc.cue)
            default:
                return nil
            }
        }
        guard actions.isEmpty, case .showControl(let msc) = m, forMe(msc) else { return actions }
        switch msc.command {
        case .go, .timedGo, .resume: return [.go(cue: msc.cue)]
        case .stop, .allOff, .goOff: return [.stopFades]
        default: return []
        }
    }

    private func match(_ want: Int?, _ got: Int) -> Bool { want == nil || want == got }

    private func forMe(_ m: MSCMessage) -> Bool {
        guard let id = state.show.control.mscDeviceID else { return true }
        return m.deviceID == 127 || m.deviceID == id
    }

    /// Runs `matches` over the enabled triggers: it returns nil for no match, or the value "{value}"
    /// stands for.
    private func run(_ matches: (TriggerInput) -> String??) -> [ControlAction] {
        state.show.control.triggers.filter(\.enabled).compactMap { t -> ControlAction? in
            guard let value = matches(t.on) else { return nil }
            switch t.action.filled(with: value) {
            case .go(let cue): return .go(cue: cue)
            case .recall(let s, let f): return .recall(snapshot: s, fadeSeconds: f)
            case .stop: return .stopFades
            case .motion(let a): return .motion(a)
            }
        }
    }

    // MARK: Echo

    /// What subscribers hear when a command is applied: the values it changed, in Feral's namespace
    /// or in ADM-OSC's. `state` is the show after the command.
    public func echo(_ command: Command, adm: Bool) -> [OSCMessage] {
        switch command {
        case .updateSources(let updates):
            return updates.flatMap { u -> [OSCMessage] in
                guard let s = state.source(u.id) else { return [] }
                return echo(s, u.values, adm: adm)
            }
        case .setSource(let s):
            return echo(s, state.values(of: s), adm: adm)
        case .setSpeaker, .setSpeakers, .removeSpeaker:
            return adm ? [] : speakerMessages()
        default:
            return []
        }
    }

    /// Every source's values and the cue list position (and, in Feral's namespace, the speakers),
    /// for a new subscriber.
    public func dump(adm: Bool, status: EngineStatus?) -> [OSCMessage] {
        (adm ? [] : speakerMessages()) + state.show.sources.flatMap { echo($0, state.values(of: $0), adm: adm) }
            + (adm ? [] : cueMessages(status))
    }

    /// The whole speaker layout: /feral/speakers {count}, then /feral/speaker/{n} x y z name output
    /// for each speaker by number. Sent whole on any speaker change, so a receiver can start a new
    /// list at /feral/speakers and drop speakers that are gone.
    public func speakerMessages() -> [OSCMessage] {
        let speakers = state.system.speakers.sorted { $0.number < $1.number }
        return [OSCMessage("/feral/speakers", [.int(Int32(speakers.count))])] + speakers.map { s in
            OSCMessage("/feral/speaker/\(s.number)", [.float(Float(s.position.x)), .float(Float(s.position.y)),
                                                      .float(Float(s.position.z)), .string(s.name ?? "Speaker \(s.number)"),
                                                      .int(Int32(s.output))])
        }
    }

    /// /feral/cue/current and /feral/cue/next: the cue numbers ("" for none) and names.
    public func cueMessages(_ status: EngineStatus?) -> [OSCMessage] {
        func cue(_ id: UUID?) -> [OSCValue] {
            guard let c = id.flatMap({ state.cue($0) }) else { return [.string(""), .string("")] }
            return [.string(c.number), .string(c.name ?? "")]
        }
        return [OSCMessage("/feral/cue/current", cue(status?.currentCue)), OSCMessage("/feral/cue/next", cue(status?.nextCue))]
    }

    private func echo(_ s: Source, _ v: SourceValues, adm: Bool) -> [OSCMessage] {
        var out: [OSCMessage] = []
        let base = adm ? "/adm/obj/\(s.number)" : "/feral/source/\(s.number)"
        if v.position != nil {
            if adm {
                let c = box.adm(s.position)
                out.append(OSCMessage(base + "/xyz", [.float(Float(c.x)), .float(Float(c.y)), .float(Float(c.z))]))
            } else {
                out.append(OSCMessage(base + "/xyz", [.float(Float(s.position.x)), .float(Float(s.position.y)), .float(Float(s.position.z))]))
            }
        }
        if v.gainDB != nil {
            out.append(OSCMessage(base + "/gain", [.float(Float(adm ? pow(10, s.gainDB / 20) : s.gainDB))]))
        }
        if v.mute != nil { out.append(OSCMessage(base + "/mute", [.int(s.mute ? 1 : 0)])) }
        if v.width != nil { out.append(OSCMessage(base + (adm ? "/w" : "/width"), [.float(Float(adm ? s.width / 180 : s.width))])) }
        guard !adm else { return out }
        if let sends = v.sends {
            for send in sends {
                guard let g = state.group(send.group) else { continue }
                out.append(OSCMessage(base + "/send/\(g.number)", [.float(Float(send.gainDB))]))
            }
        }
        if v.lfeDB != nil || v.lfeOff != nil {
            out.append(OSCMessage(base + "/lfe", [s.lfeDB.map { OSCValue.float(Float($0)) } ?? OSCValue.string("off")]))
        }
        return out
    }
}
