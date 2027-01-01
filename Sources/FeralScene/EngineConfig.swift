import Foundation

/// The engine's settings, read from engine.json: one audio device, a fixed routing, the show file to
/// play, and how the app reaches the engine. The show file holds the spatial layout (speakers, groups,
/// sources); engine.json's own `speakers`, `groups` and `sources` are only read to make a first show
/// from (see ShowFile.open).
public struct EngineConfig: Codable, Equatable {
    /// The audio device: its UID (best, from `feral-engine devices`), or part of its name.
    public var device: String?
    public var sampleRate: Double
    /// Core Audio buffer size in frames. 64 is the live target; 128 or 256 while programming.
    public var bufferFrames: Int
    /// Engine inputs and outputs (sources and speaker feeds), up to 256 each.
    public var inputs: Int
    public var outputs: Int
    /// The device channel (from 1) that engine input 1 reads from. Later inputs follow in order.
    /// Useful on devices with more than 128 channels, such as an RME MADIface XT (three MADI ports),
    /// to pick which ports the engine uses.
    public var firstInputChannel: Int
    /// The device channel (from 1) that engine output 1 plays on. Later outputs follow in order.
    public var firstOutputChannel: Int
    /// A free patch in place of firstInputChannel: the device channel (from 1) each engine input
    /// reads, in order from input 1; 0 leaves an input unpatched, as do inputs past the end. Several
    /// inputs may read the same device channel. Set from the app's Patch window.
    public var inputPatch: [Int]?
    /// A free patch in place of firstOutputChannel: the device channel (from 1) each engine output
    /// plays on; 0 leaves an output unpatched. A device channel takes at most one output.
    public var outputPatch: [Int]?
    /// The fixed gain matrix, as routes. Empty means every input straight to the output with its
    /// number (a passthrough).
    public var routes: [Route]
    /// Refuse aggregate devices, which drift or resample between clocks. Turn off only for tests.
    public var refuseAggregateDevices: Bool
    /// A generated signal in place of input 1, for checking outputs with nothing plugged in.
    public var testSignal: TestSignal
    /// The test signal's RMS level in dB re full scale (a sine's peak is 3 dB higher).
    public var testSignalDB: Double
    /// The sine's frequency.
    public var testSignalHz: Double

    // The spatial layout (see SpatialConfig.swift). With groups set, sources are rendered to the
    // speakers and `routes` only adds fixed feeds on top (no passthrough).
    public var speakers: [SpeakerConfig]
    public var groups: [GroupConfig]
    public var sources: [SourceConfig]
    /// The outputs a source's LFE send feeds: "33-34".
    public var lfeOutputs: String?
    /// Sets the speed of sound for Delay groups.
    public var airTemperatureC: Double
    /// The fastest a delay glides, as a pitch shift in percent.
    public var delayGlidePercent: Double
    /// A delay change bigger than this crossfades instead of gliding.
    public var delayJumpMS: Double
    public var delayCrossfadeMS: Double
    /// How long a change of groups, sends or renderers takes to crossfade (on reload).
    public var groupCrossfadeMS: Double
    /// Moves one source by itself, to hear the renderers move with only the test signal.
    public var testMotion: TestMotion?
    /// The show package to play: a path to a .feralshow folder, absolute, from ~, or relative to
    /// engine.json's folder. None: Shows/Default.feralshow next to engine.json.
    public var show: String?
    /// The address the app's control link listens on: 127.0.0.1 (this Mac only) or 0.0.0.0 (any
    /// network, so an app on another Mac can connect).
    public var controlAddress: String
    /// The control link's TCP port.
    public var controlPort: Int
    /// The address OSC (QLab, consoles, ADM-OSC) is read on: 0.0.0.0 (any network, the default) or
    /// 127.0.0.1 (this Mac only).
    public var oscAddress: String
    /// The UDP port OSC is read on; 0 turns OSC off.
    public var oscPort: Int
    /// Reads MIDI (program changes, notes, CC, MIDI Show Control) for the trigger map and MSC.
    public var midi: Bool
    /// The MIDI sources to listen to (a name or part of one); none listens to every source. The
    /// engine's own "Feral" destination always listens.
    public var midiInputs: [String]?
    /// Render worker threads beside the audio thread (0 to 32); none picks one fewer than the Mac's
    /// performance cores. 0 renders on the audio thread alone.
    public var renderThreads: Int?
    /// The binaural monitor for headphones (see MonitorSettings); none is off.
    public var monitor: MonitorSettings?
    /// Where the audience is, for Robin Plus groups.
    public var audience: [AudienceArea] = []
    /// Speaker sets (TiMax speaker types) for Robin Plus; speakers name theirs with "set".
    public var speakerSets: [SpeakerSet] = []
    /// The reverb's rooms (set from the show; not in engine.json).
    public var rooms: [RoomConfig] = []
    /// The Master fader (linear, from the show's mix; not in engine.json).
    public var masterGain: Double = 1
    /// The most a room mic sends to its room's tail, in dB: its reverb send is held at or below it,
    /// so the send fader can't push the loop of mics, rooms and speakers past it. It doesn't know the
    /// loop's real gain (the mic's trim and gain still count); measuring that comes later.
    public var roomMicMaxSendDB: Double = 0
    /// The virtual venue, a test mode that simulates the room around the room mics (see
    /// VirtualVenueSettings); none is off.
    public var virtualVenue: VirtualVenueSettings?

    public init(device: String? = nil, sampleRate: Double = 48_000, bufferFrames: Int = 64,
                inputs: Int = 128, outputs: Int = 128, firstInputChannel: Int = 1, firstOutputChannel: Int = 1,
                routes: [Route] = [], refuseAggregateDevices: Bool = true,
                testSignal: TestSignal = .off, testSignalDB: Double = -20, testSignalHz: Double = 1000,
                speakers: [SpeakerConfig] = [], groups: [GroupConfig] = [], sources: [SourceConfig] = [],
                lfeOutputs: String? = nil, airTemperatureC: Double = 20, delayGlidePercent: Double = 0.5,
                delayJumpMS: Double = 5, delayCrossfadeMS: Double = 30, groupCrossfadeMS: Double = 50,
                testMotion: TestMotion? = nil, show: String? = nil, controlAddress: String = "127.0.0.1",
                controlPort: Int = 9100, oscAddress: String = "0.0.0.0", oscPort: Int = 9200, midi: Bool = true,
                midiInputs: [String]? = nil) {
        self.device = device
        self.sampleRate = sampleRate
        self.bufferFrames = bufferFrames
        self.inputs = inputs
        self.outputs = outputs
        self.firstInputChannel = firstInputChannel
        self.firstOutputChannel = firstOutputChannel
        self.inputPatch = nil
        self.outputPatch = nil
        self.routes = routes
        self.refuseAggregateDevices = refuseAggregateDevices
        self.testSignal = testSignal
        self.testSignalDB = testSignalDB
        self.testSignalHz = testSignalHz
        self.speakers = speakers
        self.groups = groups
        self.sources = sources
        self.lfeOutputs = lfeOutputs
        self.airTemperatureC = airTemperatureC
        self.delayGlidePercent = delayGlidePercent
        self.delayJumpMS = delayJumpMS
        self.delayCrossfadeMS = delayCrossfadeMS
        self.groupCrossfadeMS = groupCrossfadeMS
        self.testMotion = testMotion
        self.show = show
        self.controlAddress = controlAddress
        self.controlPort = controlPort
        self.oscAddress = oscAddress
        self.oscPort = oscPort
        self.midi = midi
        self.midiInputs = midiInputs
    }

    enum CodingKeys: String, CodingKey {
        case device, sampleRate, bufferFrames, inputs, outputs, firstInputChannel, firstOutputChannel, inputPatch, outputPatch, routes,
             refuseAggregateDevices, testSignal, testSignalDB, testSignalHz, speakers, groups, sources, lfeOutputs,
             airTemperatureC, delayGlidePercent, delayJumpMS, delayCrossfadeMS, groupCrossfadeMS, testMotion, show,
             controlAddress, controlPort, oscAddress, oscPort, midi, midiInputs, renderThreads, monitor, audience, speakerSets,
             roomMicMaxSendDB, virtualVenue
    }

    /// Every key is optional in the file; missing ones take the defaults above.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = EngineConfig()
        device = try c.decodeIfPresent(String.self, forKey: .device)
        sampleRate = try c.decodeIfPresent(Double.self, forKey: .sampleRate) ?? d.sampleRate
        bufferFrames = try c.decodeIfPresent(Int.self, forKey: .bufferFrames) ?? d.bufferFrames
        inputs = try c.decodeIfPresent(Int.self, forKey: .inputs) ?? d.inputs
        outputs = try c.decodeIfPresent(Int.self, forKey: .outputs) ?? d.outputs
        firstInputChannel = try c.decodeIfPresent(Int.self, forKey: .firstInputChannel) ?? d.firstInputChannel
        firstOutputChannel = try c.decodeIfPresent(Int.self, forKey: .firstOutputChannel) ?? d.firstOutputChannel
        inputPatch = try c.decodeIfPresent([Int].self, forKey: .inputPatch)
        outputPatch = try c.decodeIfPresent([Int].self, forKey: .outputPatch)
        routes = try c.decodeIfPresent([Route].self, forKey: .routes) ?? d.routes
        refuseAggregateDevices = try c.decodeIfPresent(Bool.self, forKey: .refuseAggregateDevices) ?? d.refuseAggregateDevices
        testSignal = try c.decodeIfPresent(TestSignal.self, forKey: .testSignal) ?? d.testSignal
        testSignalDB = try c.decodeIfPresent(Double.self, forKey: .testSignalDB) ?? d.testSignalDB
        testSignalHz = try c.decodeIfPresent(Double.self, forKey: .testSignalHz) ?? d.testSignalHz
        speakers = try c.decodeIfPresent([SpeakerConfig].self, forKey: .speakers) ?? d.speakers
        groups = try c.decodeIfPresent([GroupConfig].self, forKey: .groups) ?? d.groups
        sources = try c.decodeIfPresent([SourceConfig].self, forKey: .sources) ?? d.sources
        lfeOutputs = try c.decodeIfPresent(String.self, forKey: .lfeOutputs)
        airTemperatureC = try c.decodeIfPresent(Double.self, forKey: .airTemperatureC) ?? d.airTemperatureC
        delayGlidePercent = try c.decodeIfPresent(Double.self, forKey: .delayGlidePercent) ?? d.delayGlidePercent
        delayJumpMS = try c.decodeIfPresent(Double.self, forKey: .delayJumpMS) ?? d.delayJumpMS
        delayCrossfadeMS = try c.decodeIfPresent(Double.self, forKey: .delayCrossfadeMS) ?? d.delayCrossfadeMS
        groupCrossfadeMS = try c.decodeIfPresent(Double.self, forKey: .groupCrossfadeMS) ?? d.groupCrossfadeMS
        testMotion = try c.decodeIfPresent(TestMotion.self, forKey: .testMotion)
        show = try c.decodeIfPresent(String.self, forKey: .show)
        controlAddress = try c.decodeIfPresent(String.self, forKey: .controlAddress) ?? d.controlAddress
        controlPort = try c.decodeIfPresent(Int.self, forKey: .controlPort) ?? d.controlPort
        oscAddress = try c.decodeIfPresent(String.self, forKey: .oscAddress) ?? d.oscAddress
        oscPort = try c.decodeIfPresent(Int.self, forKey: .oscPort) ?? d.oscPort
        midi = try c.decodeIfPresent(Bool.self, forKey: .midi) ?? d.midi
        midiInputs = try c.decodeIfPresent([String].self, forKey: .midiInputs)
        renderThreads = try c.decodeIfPresent(Int.self, forKey: .renderThreads)
        monitor = try c.decodeIfPresent(MonitorSettings.self, forKey: .monitor)
        audience = try c.decodeIfPresent([AudienceArea].self, forKey: .audience) ?? []
        speakerSets = try c.decodeIfPresent([SpeakerSet].self, forKey: .speakerSets) ?? []
        roomMicMaxSendDB = try c.decodeIfPresent(Double.self, forKey: .roomMicMaxSendDB) ?? d.roomMicMaxSendDB
        virtualVenue = try c.decodeIfPresent(VirtualVenueSettings.self, forKey: .virtualVenue)
    }

    /// True when sources are rendered to speaker groups, rather than only the fixed routing played.
    public var isSpatial: Bool { !groups.isEmpty }

    /// The settings that need the audio device reopened when they change.
    public func sameDeviceSettings(as o: EngineConfig) -> Bool {
        device == o.device && sampleRate == o.sampleRate && bufferFrames == o.bufferFrames && inputs == o.inputs
            && outputs == o.outputs && firstInputChannel == o.firstInputChannel
            && firstOutputChannel == o.firstOutputChannel && refuseAggregateDevices == o.refuseAggregateDevices
            && inputPatch == o.inputPatch && outputPatch == o.outputPatch && monitor?.channels == o.monitor?.channels
    }

    /// The core renders Binaural L and R as two outputs after Feral's own, when there is room.
    public var hasMonitorOutputs: Bool { outputs + 2 <= Routing.maxChannels }

    /// The card channel (from 1, 0 for none) every output the core renders plays on: Feral's
    /// outputs, then Binaural L and R.
    public var renderedOutputChannels: [Int] {
        hasMonitorOutputs ? outputChannels + (monitor?.channels ?? [0, 0]) : outputChannels
    }

    /// The device channel (from 1) each engine input reads, 0 for none: inputPatch, or in order from
    /// firstInputChannel.
    public var inputChannels: [Int] {
        Self.patch(inputPatch, count: inputs, first: firstInputChannel)
    }

    /// The device channel (from 1) each engine output plays on, 0 for none.
    public var outputChannels: [Int] {
        Self.patch(outputPatch, count: outputs, first: firstOutputChannel)
    }

    static func patch(_ patch: [Int]?, count: Int, first: Int) -> [Int] {
        guard let patch else { return (0..<count).map { first + $0 } }
        return (0..<count).map { $0 < patch.count ? max(patch[$0], 0) : 0 }
    }

    /// How delays move, in samples at this sample rate.
    public var delayMotion: DelayMotion {
        DelayMotion(glideRate: delayGlidePercent / 100, jump: delayJumpMS / 1000 * sampleRate,
                    crossfade: delayCrossfadeMS / 1000 * sampleRate)
    }

    /// groupCrossfadeMS in samples.
    public var groupCrossfadeFrames: Int { Int((groupCrossfadeMS / 1000 * sampleRate).rounded()) }

    /// Where the engine looks for its settings: ~/Library/Application Support/Feral/engine.json.
    public static var defaultURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Feral/engine.json")
    }

    public static func load(from url: URL) throws -> EngineConfig {
        let config = try JSONDecoder().decode(EngineConfig.self, from: Data(contentsOf: url))
        try config.validate()
        return config
    }

    public func save(to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(self).write(to: url, options: .atomic)
    }

    public func validate() throws {
        let max = Routing.maxChannels
        guard (0...max).contains(inputs), (0...max).contains(outputs) else {
            throw ConfigError("inputs and outputs must be from 0 to \(max)")
        }
        guard [44_100, 48_000].contains(sampleRate) else { throw ConfigError("sampleRate must be 48000 (or 44100)") }
        guard (16...4096).contains(bufferFrames) else { throw ConfigError("bufferFrames must be from 16 to 4096") }
        guard firstInputChannel >= 1, firstOutputChannel >= 1 else {
            throw ConfigError("firstInputChannel and firstOutputChannel count from 1")
        }
        if let p = inputPatch, p.contains(where: { $0 < 0 }) {
            throw ConfigError("inputPatch holds device channels from 1, or 0 for none")
        }
        if let p = outputPatch {
            guard !p.contains(where: { $0 < 0 }) else { throw ConfigError("outputPatch holds device channels from 1, or 0 for none") }
            var seen = Set<Int>()
            for (k, c) in p.prefix(outputs).enumerated() where c > 0 {
                guard seen.insert(c).inserted else {
                    throw ConfigError("outputPatch: device channel \(c) is given to more than one output (output \(k + 1) and an earlier one)")
                }
            }
        }
        guard testSignalDB <= 0 else { throw ConfigError("testSignalDB must be 0 or below") }
        guard roomMicMaxSendDB.isFinite, roomMicMaxSendDB <= 0 else { throw ConfigError("roomMicMaxSendDB must be 0 or below") }
        try virtualVenue?.check()
        guard testSignalHz >= 10, testSignalHz <= 20_000 else { throw ConfigError("testSignalHz must be from 10 to 20000") }
        guard (1...65_535).contains(controlPort) else { throw ConfigError("controlPort must be from 1 to 65535") }
        guard !controlAddress.isEmpty else { throw ConfigError("controlAddress must be an IP address such as 127.0.0.1") }
        guard (0...65_535).contains(oscPort) else { throw ConfigError("oscPort must be from 1 to 65535, or 0 for no OSC") }
        guard oscPort == 0 || oscPort != controlPort else { throw ConfigError("oscPort and controlPort must differ") }
        guard !oscAddress.isEmpty else { throw ConfigError("oscAddress must be an IP address such as 0.0.0.0") }
        if testSignal != .off && inputs < 1 { throw ConfigError("the test signal replaces input 1, so inputs must be 1 or more") }
        _ = try Routing(routes: routes, inputs: inputs, outputs: outputs)
        try validateSpatial()
    }

    private func validateSpatial() throws {
        guard (0...20).contains(delayGlidePercent) else { throw ConfigError("delayGlidePercent must be from 0 to 20") }
        guard delayJumpMS >= 0, delayCrossfadeMS >= 1, delayCrossfadeMS <= 1000 else {
            throw ConfigError("delayJumpMS must be 0 or more and delayCrossfadeMS from 1 to 1000")
        }
        guard (0...10_000).contains(groupCrossfadeMS) else { throw ConfigError("groupCrossfadeMS must be from 0 to 10000") }
        if let n = renderThreads, !(0...32).contains(n) { throw ConfigError("renderThreads must be from 0 to 32") }
        try monitor?.check(outputChannels: outputChannels)
        guard (-30...50).contains(airTemperatureC) else { throw ConfigError("airTemperatureC must be from -30 to 50") }
        for a in audience { try a.check() }
        for s in speakerSets { try s.check() }
        guard Set(speakerSets.map(\.name)).count == speakerSets.count else { throw ConfigError("two speaker sets have one name") }
        for s in speakers { if let n = s.set, !speakerSets.contains(where: { $0.name == n }) {
            throw ConfigError("speaker \(s.label) is in speaker set \(n), which is not in speakerSets")
        } }

        var speakerOutputs = Set<Int>()
        for s in speakers {
            guard s.output >= 1, s.output <= outputs else { throw ConfigError("speaker \(s.label): output must be from 1 to \(outputs)") }
            guard speakerOutputs.insert(s.output).inserted else { throw ConfigError("two speakers play on output \(s.output)") }
            guard s.eq.count <= OutputParams.bands else { throw ConfigError("speaker \(s.label): at most \(OutputParams.bands) EQ bands") }
            for band in s.eq where !(band.hz > 0 && band.hz < sampleRate / 2) {
                throw ConfigError("speaker \(s.label): EQ frequency \(band.hz) must be between 0 and \(Int(sampleRate / 2)) Hz")
            }
            guard (0...1000).contains(s.delayMS) else { throw ConfigError("speaker \(s.label): delayMS must be from 0 to 1000") }
            if let l = s.limiterDB, l > 0 { throw ConfigError("speaker \(s.label): limiterDB must be 0 or below") }
        }

        var names = Set<String>()
        var delaySpeakers: [Int: String] = [:]
        for g in groups {
            guard names.insert(g.name).inserted else { throw ConfigError("two groups are called \(g.name)") }
            let outs = try Routing.channelList(g.speakers, limit: outputs, side: "output")
            for o in outs where !speakerOutputs.contains(o) {
                throw ConfigError("group \(g.name): output \(o) has no speaker (add it to speakers with its position)")
            }
            guard Set(outs).count == outs.count else { throw ConfigError("group \(g.name) lists a speaker twice") }
            for key in g.weightsDB.keys where Int(key).map({ !outs.contains($0) }) ?? true {
                throw ConfigError("group \(g.name): weightsDB names output \(key), which is not in the group")
            }
            if g.renderer.isDelayBased {
                // A speaker in two Delay (or Robin Plus) groups would get two delays for one source.
                for o in outs {
                    if let other = delaySpeakers[o] {
                        throw ConfigError("output \(o) is in two delay-based groups (\(other) and \(g.name)); a speaker can be in one only")
                    }
                    delaySpeakers[o] = g.name
                }
                guard (0...200).contains(g.precedenceMS) else { throw ConfigError("group \(g.name): precedenceMS must be from 0 to 200") }
                guard (-60...20).contains(g.fixedLevelDB) else { throw ConfigError("group \(g.name): fixedLevelDB must be from -60 to 20") }
            }
            if let d = g.dimensions, d != 2 && d != 3 { throw ConfigError("group \(g.name): dimensions must be 2 or 3") }
            guard g.neighbours >= 1, (0...360).contains(g.spread), (1...100).contains(g.tightness) else {
                throw ConfigError("group \(g.name): neighbours must be 1 or more, spread from 0 to 360 and tightness from 1 to 100")
            }
            guard (3...6).contains(g.panLawDB) else { throw ConfigError("group \(g.name): panLawDB must be from 3 to 6") }
            guard g.rolloff >= 0, g.blur >= 0, g.rolloffDB >= 0 else {
                throw ConfigError("group \(g.name): rolloff, blur and rolloffDB must be 0 or more")
            }
        }

        var sourceInputs = Set<Int>()
        for s in sources {
            guard (1...max(inputs, 1)).contains(s.input), inputs > 0 else { throw ConfigError("source \(s.label): input must be from 1 to \(inputs)") }
            guard sourceInputs.insert(s.input).inserted else { throw ConfigError("two sources use input \(s.input)") }
            for name in (s.groups ?? [:]).keys where !names.contains(name) {
                throw ConfigError("source \(s.label) sends to group \(name), which does not exist")
            }
            if s.lfeDB != nil && lfeOutputs == nil { throw ConfigError("source \(s.label) has lfeDB but lfeOutputs is not set") }
        }
        guard rooms.count <= Room.maxRooms else { throw ConfigError("at most \(Room.maxRooms) rooms") }
        for r in rooms {
            for o in r.speakers where !speakerOutputs.contains(o) { throw ConfigError("room \(r.name): output \(o) has no speaker") }
        }
        for s in sources {
            if let r = s.reverb, !rooms.indices.contains(r.room) { throw ConfigError("source \(s.label): its room does not exist") }
        }
        if let lfe = lfeOutputs { _ = try Routing.channelList(lfe, limit: outputs, side: "output") }
        if !sources.isEmpty && groups.isEmpty { throw ConfigError("sources need at least one group to play through") }
        if let m = testMotion {
            guard sourceInputs.contains(m.source) else { throw ConfigError("testMotion: no source uses input \(m.source)") }
            guard m.seconds >= 1 else { throw ConfigError("testMotion: seconds must be 1 or more") }
        }
        // Building the renderer checks what is left (VBAP layouts it cannot pan between).
        if isSpatial { _ = try SpatialRenderer(config: self) }
    }
}

/// A generated signal the engine can play in place of input 1.
public enum TestSignal: String, Codable, Equatable {
    case off, pink, sine
}

public struct ConfigError: Error, CustomStringConvertible, Equatable {
    public let description: String
    public init(_ description: String) { self.description = description }
}
