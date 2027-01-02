import FeralCore
import Foundation

/// Turns the spatial settings (speakers, groups, sources) into render states. It keeps every
/// source's taps, so moving one source recomputes only that source's gains and delays.
public final class SpatialRenderer {
    /// One speaker feed of one source.
    public struct Tap: Equatable {
        /// Engine output, from 0.
        public var output: Int
        /// The group's name, or "LFE".
        public var group: String
        /// Through the source's delay line (Delay groups), or straight.
        public var delayed: Bool
        /// Linear, with the source's, the send's and the group's gain in it.
        public var gain: Float
        /// Seconds (Delay groups; 0 for the others).
        public var delay: Double
    }

    public let config: EngineConfig
    public let sampleRate: Double
    public let motion: DelayMotion
    private let groups: [Group]
    private let lfeOutputs: [Int]
    private let routing: Routing?
    private let outputParams: [Int: OutputParams]
    /// The Master fader (linear), on every speaker output.
    public private(set) var masterGain: Double
    /// The sources as they are now (config.sources with every move and update since).
    public private(set) var sources: [SourceConfig]
    public var positions: [Position] { sources.map(\.position) }
    private var taps: [[Tap]]
    private var rooms: [RoomRender]
    /// The speakers by engine output (from 0).
    private let speakerByOutput: [Int: SpeakerConfig]
    /// Per source, what it plays into its room (none when it has no reverb).
    private var reverbs: [SourceReverbTaps?]

    /// A source's send to its room and its early reflections, panned.
    public struct SourceReverbTaps: Equatable {
        /// The room's index in config.rooms.
        public var room: Int
        /// Linear.
        public var send: Float
        /// Seconds from the input until the source's direct sound reaches the listener: its earliest
        /// speaker feed plus that speaker's alignment delay and its distance to the listener. The
        /// reflections and the room's tail are timed to reach the listener after it.
        public var direct: Double = 0
        public var reflections: [ReflectionTaps]
    }

    public struct ReflectionTaps: Equatable {
        /// Seconds from the input, so that it reaches the listener after the direct sound.
        public var delay: Double
        /// Linear, before panning.
        public var gain: Float
        /// Engine outputs (from 0) and panning gains.
        public var outputs: [(output: Int, gain: Float)]
        public var image: Position

        public static func == (a: ReflectionTaps, b: ReflectionTaps) -> Bool {
            a.delay == b.delay && a.gain == b.gain && a.image == b.image && a.outputs.map(\.output) == b.outputs.map(\.output)
                && a.outputs.map(\.gain) == b.outputs.map(\.gain)
        }
    }

    /// A room's speakers and how reflections pan over them.
    private final class RoomRender {
        var config: RoomConfig
        let outputs: [Int] // from 0
        let points: [feral_point]
        let vbap: OpaquePointer?
        var filter: [Biquad]

        init(_ config: RoomConfig, speakers: [SpeakerConfig], sampleRate: Double) {
            self.config = config
            let placed = config.speakers.compactMap { o in speakers.first { $0.output == o } }
            outputs = placed.map { $0.output - 1 }
            points = placed.map { $0.position.c }
            vbap = points.count >= 2
                ? points.withUnsafeBufferPointer { feral_vbap_create($0.baseAddress, Int32($0.count), config.listener.c, 0) }
                : nil
            filter = config.wallFilter(sampleRate: sampleRate)
            zoneWeights = placed.map { sp in RoomRender.zoneWeights(sp.position, config) }
        }

        deinit { if let vbap { feral_vbap_destroy(vbap) } }

        /// Per speaker (as outputs), its share of each shaping zone's tail: the two zones either side of
        /// it by cosine and sine (so the shares' squares add to 1), tending to all four equally as it
        /// rises overhead.
        var zoneWeights: [[Double]]

        /// Degrees from +y towards -x, as Listener.facing.
        static func angle(_ p: Position, from l: Position) -> Double { atan2(-(p.x - l.x), p.y - l.y) * 180 / .pi }

        static func wrap(_ d: Double) -> Double {
            var x = d.truncatingRemainder(dividingBy: 360)
            if x > 180 { x -= 360 } else if x <= -180 { x += 360 }
            return x
        }

        /// A zone's direction: the listener's front, then every 90 degrees.
        static func zoneAngle(_ z: Int, _ c: RoomConfig) -> Double { c.facing + 90 * Double(z) }

        static func zoneWeights(_ p: Position, _ c: RoomConfig) -> [Double] {
            let l = c.listener
            let h = ((p.x - l.x) * (p.x - l.x) + (p.y - l.y) * (p.y - l.y)).squareRoot()
            let up = abs(p.z - l.z)
            let flat = h + up > 0 ? (h * h) / (h * h + up * up) : 0
            let a = angle(p, from: l)
            return (0..<Room.zones).map { z in
                let d = wrap(a - zoneAngle(z, c)) * .pi / 180
                let near = abs(d) < .pi / 2 - 1e-6 ? cos(d) * cos(d) : 0
                return (flat * near + (1 - flat) / Double(Room.zones)).squareRoot()
            }
        }

        /// A source's send into each zone (their squares add to the zone count, so the tail's power is
        /// the one room's) and its extra delay in seconds.
        func zoneSends(source p: Position, base: Double) -> [(gain: Double, delay: Double)] {
            let late = config.late
            let a = RoomRender.angle(p, from: config.listener)
            var out = (0..<Room.zones).map { z -> (gain: Double, delay: Double) in
                let c = cos(RoomRender.wrap(a - RoomRender.zoneAngle(z, config)) * .pi / 180)
                let gain = pow(10, 12 * late.gainShape * c / 20)
                let shape = late.delayShape
                let mult = shape >= 0 ? 1 + 2 * shape * (1 - c) / 2 : 1 + 2 * -shape * (1 + c) / 2
                return (gain, (mult - 1) * base)
            }
            let power = out.reduce(0) { $0 + $1.gain * $1.gain }
            let k = (Double(Room.zones) / max(power, 1e-12)).squareRoot()
            for z in out.indices { out[z].gain *= k }
            return out
        }

        /// Panning gains for a direction from the listener: VBAP over the room's speakers, or (when
        /// they cannot be triangulated) DBAP.
        func pan(_ p: Position) -> [Float] {
            var gains = [Float](repeating: 0, count: points.count)
            guard !points.isEmpty else { return gains }
            if let vbap {
                feral_vbap_render(vbap, p.c, 0, 0, 0, &gains)
            } else {
                feral_dbap_render(points, nil, Int32(points.count), p.c, 0.5, 6, 0, &gains)
            }
            return gains
        }
    }

    private final class Group {
        let config: GroupConfig
        let outputs: [Int] // from 0
        let points: [feral_point]
        let weights: [Double]
        let vbap: OpaquePointer?
        let gain: Double
        /// KNN and SPCAP.
        let pan: feral_pan_params
        /// What spread turns sources around: the group's reference, else the speakers' centre.
        let centre: Position
        /// Robin Plus: the seats over every audience area.
        let seats: [feral_point]
        /// Robin Plus: each speaker's set settings, with the group's switches.
        let robin: [feral_robin_speaker]
        let reference: Position

        init(_ config: GroupConfig, speakers: [SpeakerConfig], outputs: [Int], audience: [AudienceArea],
             sets: [SpeakerSet]) throws {
            let points = speakers.map { $0.position.c }
            self.config = config
            self.outputs = outputs
            self.points = points
            weights = speakers.map { pow(10, (config.weightsDB[String($0.output)] ?? 0) / 20) }
            gain = pow(10, config.gainDB / 20)
            if config.renderer == .vbap {
                let reference = (config.reference ?? Group.defaultReference(speakers)).c
                let dims = Int32(config.dimensions ?? 0)
                guard let v = points.withUnsafeBufferPointer({ feral_vbap_create($0.baseAddress, Int32($0.count), reference, dims) }) else {
                    throw ConfigError("group \(config.name): VBAP needs at least 2 speakers, and in 3D speakers around the reference on more than one side")
                }
                vbap = v
            } else {
                vbap = nil
            }
            centre = config.reference ?? Group.defaultReference(speakers)
            seats = config.renderer == .robinPlus ? audience.flatMap { $0.seats() }.map(\.c) : []
            reference = config.reference ?? Group.defaultReference(speakers)
            robin = speakers.map { s in
                var r = s.set.flatMap { n in sets.first { $0.name == n } }?.robin ?? feral_robin_speaker_default()
                if !config.calculateDelays { r.fixed_delay = 1 }
                if !config.calculateLevels { r.fixed_level = 1; r.level_db = config.fixedLevelDB }
                return r
            }
            pan = feral_pan_params(reference: (config.reference ?? Group.defaultReference(speakers)).c,
                                   planar: config.dimensions == 2 ? 1 : 0, rolloff: config.rolloff,
                                   reference_distance: config.referenceDistance ?? 0, neighbours: Int32(max(1, config.neighbours)),
                                   spread: config.spread, tightness: config.tightness)
        }

        deinit { if let vbap { feral_vbap_destroy(vbap) } }

        /// The speakers' centre in plan, at ear height.
        static func defaultReference(_ speakers: [SpeakerConfig]) -> Position {
            let n = Double(max(speakers.count, 1))
            return Position(speakers.map(\.position.x).reduce(0, +) / n, speakers.map(\.position.y).reduce(0, +) / n, 1.2)
        }

        var summary: String {
            var s = "\(config.name): \(config.renderer.rawValue), \(outputs.count) speaker(s)"
            if config.renderer == .robinPlus {
                s += seats.isEmpty ? ", no audience areas (plays as Delay)" : ", timed from \(seats.count) seat(s)"
            }
            if let vbap {
                s += ", \(feral_vbap_dimensions(vbap))D, \(feral_vbap_regions(vbap)) "
                    + (feral_vbap_dimensions(vbap) == 2 ? "pair(s)" : "triangle(s)")
                let extra = feral_vbap_virtual_speakers(vbap)
                if extra > 0 { s += ", \(extra) virtual speaker(s) closing the dome" }
            }
            return s
        }
    }

    /// Builds the groups (VBAP triangulations) and every source's taps. The config must have been
    /// validated (EngineConfig.validate).
    public init(config: EngineConfig) throws {
        self.config = config
        sampleRate = config.sampleRate
        motion = config.delayMotion
        groups = try config.groups.map { g in
            let outs = try Routing.channelList(g.speakers, limit: config.outputs, side: "output")
            let speakers = try outs.map { o -> SpeakerConfig in
                guard let s = config.speakers.first(where: { $0.output == o }) else {
                    throw ConfigError("group \(g.name): output \(o) has no speaker")
                }
                return s
            }
            return try Group(g, speakers: speakers, outputs: outs.map { $0 - 1 }, audience: config.audience,
                             sets: config.speakerSets)
        }
        lfeOutputs = try config.lfeOutputs.map { try Routing.channelList($0, limit: config.outputs, side: "output").map { $0 - 1 } } ?? []
        routing = try config.routes.isEmpty ? nil : Routing(routes: config.routes, inputs: config.inputs, outputs: config.outputs)
        var params: [Int: OutputParams] = [:]
        for s in config.speakers { params[s.output - 1] = SpatialRenderer.outputParams(s, sampleRate: config.sampleRate) }
        outputParams = params
        masterGain = config.masterGain
        sources = config.sources
        rooms = config.rooms.map { RoomRender($0, speakers: config.speakers, sampleRate: config.sampleRate) }
        speakerByOutput = Dictionary(config.speakers.map { ($0.output - 1, $0) }, uniquingKeysWith: { a, _ in a })
        taps = Array(repeating: [], count: config.sources.count)
        reverbs = Array(repeating: nil, count: config.sources.count)
        for i in config.sources.indices {
            taps[i] = computeTaps(source: i)
            reverbs[i] = computeReverb(source: i)
        }
    }

    /// Every source's reverb, in source order.
    public var allReverbs: [SourceReverbTaps?] { reverbs }

    /// One line per group, for the log.
    public var groupSummaries: [String] { groups.map(\.summary) }

    /// Taps of every source, in source order.
    public var allTaps: [[Tap]] { taps }

    /// Moves a source (by its index in config.sources) and recomputes its taps.
    public func move(source index: Int, to position: Position) {
        sources[index].position = position
        taps[index] = computeTaps(source: index)
        reverbs[index] = computeReverb(source: index)
    }

    /// Replaces a source's settings (position, gain, mute, width, sends, LFE send) and recomputes its
    /// taps. Its input stays the one it had; a new input needs a new renderer. Sends must name groups
    /// that exist.
    public func update(source index: Int, to source: SourceConfig) {
        var s = source
        s.input = sources[index].input
        sources[index] = s
        taps[index] = computeTaps(source: index)
        reverbs[index] = computeReverb(source: index)
    }

    /// Replaces the rooms' settings (the same rooms, in the same order) and recomputes every source's
    /// reverb. A room keeps its panning unless its speakers or listener changed.
    public func update(rooms configs: [RoomConfig], master: Double? = nil) {
        if let master { masterGain = master }
        guard configs.count == rooms.count else { return }
        for (k, c) in configs.enumerated() {
            let old = rooms[k]
            if c.speakers == old.config.speakers && c.listener == old.config.listener && c.facing == old.config.facing {
                old.config = c
                old.filter = c.wallFilter(sampleRate: sampleRate)
            } else {
                rooms[k] = RoomRender(c, speakers: config.speakers, sampleRate: sampleRate)
            }
        }
        for i in sources.indices { reverbs[i] = computeReverb(source: i) }
    }

    /// The index in config.sources of the source on an input (from 1).
    public func sourceIndex(input: Int) -> Int? { sources.firstIndex { $0.input == input } }

    /// The render state for the sources where they are now, plus any fixed routes, the speakers'
    /// processing and the delay motion.
    public func makeState() -> RenderState {
        let state = RenderState(inputs: config.inputs, outputs: config.outputs)
        state.setMotion(motion)
        for (i, source) in sources.enumerated() {
            let input = source.input - 1
            for t in taps[i] {
                if t.delayed {
                    state.addDelay(input: input, output: t.output, gain: t.gain, delay: t.delay * sampleRate)
                } else {
                    state.addGain(input: input, output: t.output, gain: t.gain)
                }
            }
        }
        if let routing {
            for o in 0..<routing.outputs {
                for i in 0..<routing.inputs {
                    let g = routing.gains[o * routing.inputs + i]
                    if g != 0 { state.addGain(input: i, output: o, gain: g) }
                }
            }
        }
        for (o, p) in outputParams {
            var q = p
            q.gain *= Float(masterGain)
            state.setOutput(o, q)
        }
        let inputs = config.inputs
        for source in sources where source.input >= 1 && source.input <= inputs {
            let link = source.link.flatMap { $0 >= 1 && $0 <= inputs ? $0 - 1 : nil }
            var params = InputParams(eq: source.eq, compressor: source.compressor, link: link, sampleRate: sampleRate,
                                     trimDB: source.trimDB ?? 0, invert: source.invert ?? false, delayMS: source.delayMS ?? 0,
                                     airDB: source.airDB ?? 0, gate: source.gate)
            if let b = source.buses {
                params.buses = true
                params.earlyGain = Float(pow(10, min(b.earlyDB, 24) / 20))
                params.lateGain = Float(pow(10, min(b.lateDB, 24) / 20))
                params.earlyEQ = b.earlyEQ.prefix(InputParams.busBands).map { Biquad($0, sampleRate: sampleRate) }
                params.lateEQ = b.lateEQ.prefix(InputParams.busBands).map { Biquad($0, sampleRate: sampleRate) }
            }
            if let a = source.ambisonic, let hz = a.crossoverHz {
                let w = Ambisonics.dualBand(order: a.order)[Ambisonics.degree(a.acn)]
                params.setDualBand(low: w.low, high: w.high, hz: hz, sampleRate: sampleRate)
            }
            if !params.isPlain { state.setInput(source.input - 1, params) }
        }
        addReverb(to: state)
        return state
    }

    /// The rooms (each tail spread decorrelated over its speakers), the sources' sends and their
    /// early reflections.
    private func addReverb(to state: RenderState) {
        let c = feral_speed_of_sound(config.airTemperatureC)
        // A room's tail is shared, so it waits until the latest direct sound among the sources sending
        // to it has reached the listener, less the time its own first speaker takes to get there.
        // Room mics have no direct sound of their own here (the acoustic sound reached the room first).
        var latestDirect = [Double](repeating: 0, count: rooms.count)
        for (i, rv) in reverbs.enumerated() where sources[i].roomMic != true {
            guard let rv, rv.send != 0, latestDirect.indices.contains(rv.room) else { continue }
            let r = rooms[rv.room]
            let first = r.outputs.map { lag(output: $0, listener: r.config.listener) }.min() ?? 0
            latestDirect[rv.room] = max(latestDirect[rv.room], rv.direct - first)
        }
        // In 2 ms steps (rounded up), so a moving source doesn't keep the tail's pre-delay crossfading.
        latestDirect = latestDirect.map { ($0 / 0.002).rounded(.up) * 0.002 }
        // Room mics' rooms are unitary, each mic on a line of its own (Poletti's all-pass, so the loop
        // through the room and back into the mics gains decay without colouration); past
        // FERAL_ROOM_LINES mics, lines are shared.
        var micLines: [Int: Int] = [:]   // source index: line
        var micRooms = Set<Int>()
        var nextLine = [Int](repeating: 0, count: rooms.count)
        for (i, rv) in reverbs.enumerated() where sources[i].roomMic == true {
            guard let rv, rv.send != 0, rooms.indices.contains(rv.room) else { continue }
            micRooms.insert(rv.room)
            micLines[i] = nextLine[rv.room] % Int(FERAL_ROOM_LINES)
            nextLine[rv.room] += 1
        }
        // A show room runs as Room.zones core rooms (its shaping zones round the listener, each
        // decorrelated, each played mostly on the speakers in its direction), so a source's tail can
        // gather towards it or away from it. A room that room mics feed runs as one, unitary.
        for (k, room) in rooms.enumerated() {
            let r = room.config
            let on = r.on && !room.outputs.isEmpty
            let zones = micRooms.contains(k) ? 1 : Room.zones
            for z in 0..<Room.zones {
                let core = k * Room.zones + z
                var p = RoomParams(sampleRate: sampleRate)
                p.on = on && z < zones
                p.unitary = micRooms.contains(k)
                p.decay = (r.decayS * r.lowDecay, r.decayS, r.decayS * r.highDecay)
                let onset = r.late.onset(meanFreeTime: r.meanFreeTime(speedOfSound: c)) / 1000
                p.onset = onset * sampleRate
                p.predelay = min(r.predelayMS / 1000 + latestDirect[k], Double(FERAL_ROOM_MAX_PREDELAY) - onset) * sampleRate
                p.lineLength = min(max(r.meanFreeTime(speedOfSound: c), Double(FERAL_ROOM_MIN_LINE)), Double(FERAL_ROOM_MAX_LINE)) * sampleRate
                p.diffusion = r.diffusion
                p.modulation = r.modulation
                p.hpfHz = r.late.hpfHz
                p.lpfHz = r.late.lpfHz
                p.seed = z
                if let cluster = r.cluster {
                    p.cluster = pow(10, cluster.gainDB / 20)
                    let volume = cluster.volumeM3 ?? (r.high.x - r.low.x) * (r.high.y - r.low.y) * (r.high.z - r.low.z)
                    p.clusterSpan = ClusterSettings.span(volumeM3: volume, speedOfSound: c) * sampleRate
                    p.clusterDiffusion = cluster.diffusion
                }
                state.setRoom(core, p)
                guard p.on else { continue }
                // Every speaker gets every line, each with its own signs, at a level that keeps the
                // tail's total power the same however many speakers play it (its zone's share of it).
                // The Reverb fader is here, except where room mics feed the room: there it is on the
                // ordinary sources' sends, so the mics' loop stays where it is.
                let fader = micRooms.contains(k) ? 1 : r.reverbGain
                let level = pow(10, r.levelDB / 20) / Double(room.outputs.count).squareRoot() * fader
                for (i, o) in room.outputs.enumerated() {
                    let share = zones == 1 ? 1 : room.zoneWeights[i][z]
                    let g = Float(level * share * pow(10, (r.trims[o + 1] ?? 0) / 20))
                    guard share > 1e-4 else { continue }
                    for line in 0..<Int(FERAL_ROOM_LINES) {
                        state.addRoomOutput(room: core, line: line, output: o, gain: ImageSources.tailSign(speaker: i, line: line) ? -g : g)
                    }
                }
            }
        }
        for (i, source) in sources.enumerated() {
            guard let rv = reverbs[i], source.input >= 1, source.input <= config.inputs else { continue }
            let input = source.input - 1
            if rv.send != 0 {
                let room = rooms[rv.room]
                if let line = micLines[i] {
                    state.addRoomSend(input: input, room: rv.room * Room.zones, gain: rv.send)
                    state.setRoomSendLine(input: input, room: rv.room * Room.zones, line: line)
                } else if micRooms.contains(rv.room) {
                    state.addRoomSend(input: input, room: rv.room * Room.zones, gain: rv.send * Float(room.config.reverbGain))
                } else {
                    // Delay shaping's unit: the room's pre-delay and its mean free time.
                    let r = room.config
                    let base = r.predelayMS / 1000 + r.meanFreeTime(speedOfSound: c)
                    for (z, zs) in room.zoneSends(source: source.position, base: base).enumerated() {
                        let core = rv.room * Room.zones + z
                        state.addRoomSend(input: input, room: core, gain: rv.send * Float(zs.gain))
                        if zs.delay > 0 { state.setRoomSendDelay(input: input, room: core, samples: zs.delay * sampleRate) }
                    }
                }
            }
            guard !rv.reflections.isEmpty else { continue }
            state.setReflections(input: input, delays: rv.reflections.map { $0.delay * sampleRate },
                                 gains: rv.reflections.map(\.gain), filter: rooms[rv.room].filter)
            for (k, refl) in rv.reflections.enumerated() {
                for o in refl.outputs { state.addReflectionOutput(input: input, reflection: k, output: o.output, gain: o.gain) }
            }
        }
    }

    private func computeReverb(source index: Int) -> SourceReverbTaps? {
        let source = sources[index]
        guard !source.mute, let rv = source.reverb, rooms.indices.contains(rv.room) else { return nil }
        let room = rooms[rv.room]
        guard room.config.on, !room.outputs.isEmpty else { return nil }
        // When the direct sound reaches the listener: through whichever of its speakers is first there
        // (a Delay group's feeds are late by its precedence and the source's distance behind them, and
        // a speaker near the listener is heard before a far one). Every speaker feed counts.
        let r = room.config
        if source.roomMic == true {
            // Held at the cap, so the loop through the room and back into the mics can't be pushed past it.
            return SourceReverbTaps(room: rv.room, send: Float(pow(10, min(rv.sendDB, config.roomMicMaxSendDB) / 20)), direct: 0,
                                    reflections: [])
        }
        let arrival = taps[index].map { $0.delay + lag(output: $0.output, listener: r.listener) }.min() ?? 0
        var result = SourceReverbTaps(room: rv.room, send: Float(pow(10, rv.sendDB / 20)), direct: arrival, reflections: [])
        guard let earlyDB = rv.earlyDB else { return result }
        let level = pow(10, (earlyDB + r.earlyDB) / 20) * r.reverbGain
        let found = ImageSources.reflections(source: source.position, listener: r.listener, low: r.low, high: r.high,
                                             absorption: r.absorption, speedOfSound: feral_speed_of_sound(config.airTemperatureC))
        for f in found {
            let gains = room.pan(f.image)
            var outs: [(output: Int, gain: Float)] = []
            for (k, g) in gains.enumerated() where abs(g) > 1e-6 { outs.append((room.outputs[k], g)) }
            guard !outs.isEmpty else { continue }
            // Its own speakers' first arrival is f.delay after the direct sound's (at least 1 ms).
            let first = outs.map { lag(output: $0.output, listener: r.listener) }.min() ?? 0
            result.reflections.append(ReflectionTaps(delay: max(0, arrival - first) + f.delay, gain: Float(level * f.gain),
                                                     outputs: outs, image: f.image))
        }
        return result
    }

    /// Seconds from an output's feed to the listener hearing it: the speaker's alignment delay and its
    /// distance. Outputs that are not speakers take none.
    private func lag(output: Int, listener: Position) -> Double {
        guard let s = speakerByOutput[output] else { return 0 }
        return s.delayMS / 1000 + s.position.distance(to: listener) / feral_speed_of_sound(config.airTemperatureC)
    }

    private func computeTaps(source index: Int) -> [Tap] {
        let source = sources[index]
        if source.mute { return [] }
        if source.roomMic == true {
            // A room mic plays on the speakers only through its Early Matrix: each crosspoint a gain
            // (with the mic's own, held at roomMicMaxSendDB like its room send) and a delay, no reverb.
            return (source.early ?? []).compactMap { e -> Tap? in
                guard e.output >= 1, e.output <= config.outputs else { return nil }
                let db = min(source.gainDB + e.gainDB, config.roomMicMaxSendDB)
                return Tap(output: e.output - 1, group: "Early", delayed: true, gain: Float(pow(10, db / 20)),
                           delay: max(0, e.delayMS) / 1000)
            }
        }
        let p = source.position.c
        let sourceGain = pow(10, source.gainDB / 20)
        var result: [Tap] = []
        for g in groups {
            let sendDB: Double
            if let sends = source.groups {
                guard let s = sends[g.config.name] else { continue }
                sendDB = s
            } else {
                sendDB = 0
            }
            let scale = sourceGain * pow(10, sendDB / 20) * g.gain
            let n = g.points.count
            if let a = source.ambisonic {
                // An ambisonic channel: its column of the group's decoder (straight, with no delays,
                // even in a Delay group: one input can't take several delays to one speaker, and a
                // decoded field has no one origin to time from).
                let m = ambisonicDecoder(g, a)
                for k in 0..<n where a.acn < m[k].count && abs(m[k][a.acn] * a.gain) > 1e-6 {
                    result.append(Tap(output: g.outputs[k], group: g.config.name, delayed: false,
                                      gain: Float(m[k][a.acn] * a.gain * scale), delay: 0))
                }
                continue
            }
            let centreRender = render(g, at: p, width: source.width)
            var gains = centreRender.0
            let delays = centreRender.1
            // Spread, for every algorithm but VBAP (which spreads by itself): the gains are the RMS of
            // nine copies of the source turned across the width around the group's centre, so the
            // total power stays as it was; a Delay group keeps the delays of the source itself.
            if source.width > 0 && g.config.renderer != .vbap {
                var power = gains.map { Double($0) * Double($0) }
                let copies = 9
                for i in 0..<copies where i != copies / 2 {
                    let turn = source.width * (Double(i) / Double(copies - 1) - 0.5)
                    let q = source.position.turned(by: turn, around: g.centre).c
                    let (more, _) = render(g, at: q, width: 0)
                    for k in 0..<n { power[k] += Double(more[k]) * Double(more[k]) }
                }
                gains = power.map { Float(($0 / Double(copies)).squareRoot()) }
            }
            // Below -120 dB a feed is rounding left over from VBAP, not a speaker that plays.
            for k in 0..<n where abs(gains[k]) > 1e-6 {
                result.append(Tap(output: g.outputs[k], group: g.config.name, delayed: g.config.renderer.isDelayBased,
                                  gain: gains[k] * Float(scale), delay: delays[k]))
            }
        }
        if let lfe = source.lfeDB {
            let g = Float(sourceGain * pow(10, lfe / 20))
            for o in lfeOutputs { result.append(Tap(output: o, group: "LFE", delayed: false, gain: g, delay: 0)) }
        }
        return result
    }

    /// The last ambisonic decoders made, by group name, for one field (its order and virtual
    /// speakers): every channel of a stem shares them.
    private var decoderCache: (key: AmbisonicChannel, decoders: [String: [[Double]]])?

    /// A group's decoder for an ambisonic field: [speaker][ACN channel].
    private func ambisonicDecoder(_ g: Group, _ a: AmbisonicChannel) -> [[Double]] {
        var key = a
        key.acn = 0; key.gain = 1
        if let c = decoderCache, c.key == key, let m = c.decoders[g.config.name] { return m }
        var direct: [[Double]]? = nil
        if g.config.directAmbisonics {
            // Each speaker's direction from the listener, turned back into the field's own frame.
            let dirs = g.points.map { q -> (x: Double, y: Double, z: Double) in
                let v = a.listener.polar(of: Position(q.x, q.y, q.z))
                let az = v.azimuth * .pi / 180, el = v.elevation * .pi / 180
                return Ambisonics.unrotate((cos(el) * cos(az), cos(el) * sin(az), sin(el)), yaw: a.yaw, pitch: a.pitch, roll: a.roll)
            }
            direct = Ambisonics.directDecoder(order: a.order, directions: dirs)
        }
        let m = direct ?? Ambisonics.groupDecoder(order: a.order,
                                                  panning: a.points.map { p in render(g, at: p.c, width: 0).0.map(Double.init) },
                                                  speakers: g.points.count)
        if decoderCache?.key != key { decoderCache = (key, [:]) }
        decoderCache?.decoders[g.config.name] = m
        return m
    }

    /// One group's gains (with the speakers' weights) and delays for a source at `p`.
    private func render(_ g: Group, at p: feral_point, width: Double) -> ([Float], [Double]) {
        let n = g.points.count
        var gains = [Float](repeating: 0, count: n)
        var delays = [Double](repeating: 0, count: n)
        switch g.config.renderer {
        case .delay:
            var params = feral_delay_params(
                speed_of_sound: feral_speed_of_sound(config.airTemperatureC),
                precedence: g.config.precedenceMS / 1000, rolloff: g.config.rolloff,
                reference_distance: g.config.referenceDistance ?? 0, distance_offset: g.config.distanceOffset ?? -1,
                planar: g.config.dimensions == 2 ? 1 : 0)
            feral_delay_render(g.points, g.weights, Int32(n), p, &params, &gains, &delays)
        case .robinPlus:
            var params = feral_delay_params(
                speed_of_sound: feral_speed_of_sound(config.airTemperatureC),
                precedence: g.config.precedenceMS / 1000, rolloff: g.config.rolloff,
                reference_distance: g.config.referenceDistance ?? 0, distance_offset: g.config.distanceOffset ?? -1,
                planar: g.config.dimensions == 2 ? 1 : 0)
            feral_robin_plus_render(g.points, g.weights, g.robin, Int32(n), p, &params, g.reference.c, g.seats,
                                    Int32(g.seats.count), &gains, &delays)
        case .dbap:
            feral_dbap_render(g.points, g.weights, Int32(n), p, g.config.blur, g.config.rolloffDB,
                              g.config.dimensions == 2 ? 1 : 0, &gains)
        case .vbap:
            feral_vbap_render(g.vbap, p, width, g.config.rolloff, g.config.referenceDistance ?? 0, &gains)
            for k in 0..<n { gains[k] *= Float(g.weights[k]) }
        case .knn:
            var params = g.pan
            feral_knn_render(g.points, g.weights, Int32(n), p, &params, &gains)
        case .spcap:
            var params = g.pan
            feral_spcap_render(g.points, g.weights, Int32(n), p, &params, &gains)
        case .pan:
            gains = Self.panGains(speakers: g.points, at: p, axis: g.config.panAxis ?? Position(1, 0, 0),
                                  lawDB: g.config.panLawDB).enumerated().map { Float($0.element * g.weights[$0.offset]) }
        }
        return (gains, delays)
    }

    /// A console pan pot across a line of speakers: each speaker's and the source's position along
    /// `axis` (left to right); the source plays in the two speakers either side of it, with the pan
    /// law's level at halfway (3 dB down in each: constant power; 6: linear), and past either end in
    /// the end speaker alone.
    public static func panGains(speakers: [feral_point], at p: feral_point, axis: Position, lawDB: Double) -> [Double] {
        let n = speakers.count
        var gains = [Double](repeating: 0, count: n)
        guard n > 0 else { return gains }
        let len = max(1e-9, (axis.x * axis.x + axis.y * axis.y + axis.z * axis.z).squareRoot())
        func u(_ q: feral_point) -> Double { (q.x * axis.x + q.y * axis.y + q.z * axis.z) / len }
        let order = (0..<n).sorted { u(speakers[$0]) < u(speakers[$1]) }
        let s = u(p)
        guard n > 1, s > u(speakers[order[0]]) else { gains[order[0]] = 1; return gains }
        guard s < u(speakers[order[n - 1]]) else { gains[order[n - 1]] = 1; return gains }
        var a = 0
        while a + 2 < n && u(speakers[order[a + 1]]) <= s { a += 1 }
        let ua = u(speakers[order[a]]), ub = u(speakers[order[a + 1]])
        let t = ub > ua ? (s - ua) / (ub - ua) : 0.5
        // As consoles name them: "3 dB" is constant power (cos, sin), "6 dB" linear (cos², sin²).
        let k = lawDB / 3
        gains[order[a]] = pow(cos(t * .pi / 2), k)
        gains[order[a + 1]] = pow(sin(t * .pi / 2), k)
        return gains
    }

    /// A speaker's system-layer settings as output processing.
    public static func outputParams(_ s: SpeakerConfig, sampleRate: Double) -> OutputParams {
        var p = OutputParams()
        p.delay = s.delayMS / 1000 * sampleRate
        p.eq = s.eq.map { Biquad($0, sampleRate: sampleRate) }
        p.gain = Float(pow(10, s.trimDB / 20)) * (s.invert ? -1 : 1)
        p.limiterThreshold = s.limiterDB.map { Float(pow(10, $0 / 20)) } ?? 0
        p.limiterRelease = Float(s.limiterReleaseMS / 1000 * sampleRate)
        p.mute = s.mute
        return p
    }
}
