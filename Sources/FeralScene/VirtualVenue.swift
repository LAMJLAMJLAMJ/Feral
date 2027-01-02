import FeralCore
import Foundation

/// The virtual venue (engine.json `virtualVenue`): a test mode that stands in for a real room, so
/// room mics (active acoustics) can be heard and tuned with no room, mics or speakers. Every source
/// marked as a room mic has its input replaced by what a mic at its position would pick up: each
/// speaker (by distance, a buffer late, like an interface's round trip), each performer (every other
/// source's input, from where that source stands, as if a player stood there unamplified), and the
/// venue's own reverb. The loop through Feral's rooms back into the mics is then real, so feedback
/// shows up as it would in a hall.
public struct VirtualVenueSettings: Codable, Equatable {
    /// Off keeps the settings but plays the real inputs.
    public var on: Bool
    /// The bare venue's own reverb time (RT60, seconds), before any enhancement.
    public var decayS: Double
    /// The venue's own reverb level at the mics in dB, relative to a speaker or performer 1 m away.
    public var reverbDB: Double
    /// Whether the mics hear the other sources' inputs as performers on stage.
    public var performers: Bool
    /// Added to every simulated mic, in dB (a mic preamp's gain).
    public var micGainDB: Double

    /// Makes up for each mic hearing one of the venue tail's lines (tuned so a speaker's direct
    /// sound and its reverb match at the critical distance; see VirtualVenueTests).
    static let lineScale: Double = 4 * Double(FERAL_ROOM_LINES).squareRoot()

    public init(on: Bool = true, decayS: Double = 1.2, reverbDB: Double = -18, performers: Bool = true, micGainDB: Double = 0) {
        self.on = on; self.decayS = decayS; self.reverbDB = reverbDB; self.performers = performers; self.micGainDB = micGainDB
    }

    enum CodingKeys: String, CodingKey { case on, decayS, reverbDB, performers, micGainDB }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = VirtualVenueSettings()
        on = try c.decodeIfPresent(Bool.self, forKey: .on) ?? d.on
        decayS = try c.decodeIfPresent(Double.self, forKey: .decayS) ?? d.decayS
        reverbDB = try c.decodeIfPresent(Double.self, forKey: .reverbDB) ?? d.reverbDB
        performers = try c.decodeIfPresent(Bool.self, forKey: .performers) ?? d.performers
        micGainDB = try c.decodeIfPresent(Double.self, forKey: .micGainDB) ?? d.micGainDB
    }

    func check() throws {
        guard decayS.isFinite, (0.1...10).contains(decayS) else { throw ConfigError("virtualVenue.decayS must be from 0.1 to 10") }
        guard reverbDB.isFinite, reverbDB <= 0 else { throw ConfigError("virtualVenue.reverbDB must be 0 or below") }
        guard micGainDB.isFinite, (-40...24).contains(micGainDB) else {
            throw ConfigError("virtualVenue.micGainDB must be from -40 to 24")
        }
    }

    /// Paths closer than this are taken at this distance (no mic sits inside a speaker).
    public static let nearest = 1.0

    /// The venue for a render config (engine.json with the show's speakers and sources).
    public func venue(for config: EngineConfig) -> VenueSpec {
        guard on else { return VenueSpec() }
        let rate = config.sampleRate
        let c = feral_speed_of_sound(config.airTemperatureC)
        let micGain = pow(10, micGainDB / 20)
        let speakers = config.speakers.filter { $0.output >= 1 && $0.output <= config.outputs }
        let inRange = config.sources.filter { $0.input >= 1 && $0.input <= config.inputs }
        let mics = inRange.filter { $0.roomMic == true }
        let micInputs = Set(mics.map(\.input))
        let performers = performers ? inRange.filter { !micInputs.contains($0.input) } : []
        func path(_ channel: Int, from a: Position, to b: Position) -> VenueSpec.Path {
            let d = max(a.distance(to: b), Self.nearest)
            return VenueSpec.Path(channel: channel, gain: Float(micGain / d), delay: d / c * rate)
        }
        var spec = VenueSpec()
        var seen = Set<Int>()
        for m in mics where seen.insert(m.input).inserted {
            spec.mics.append(VenueSpec.Mic(
                input: m.input - 1,
                speakers: speakers.map { path($0.output - 1, from: $0.position, to: m.position) },
                performers: performers.map { path($0.input - 1, from: $0.position, to: m.position) }))
        }
        guard !spec.mics.isEmpty else { return spec }
        // The venue's own reverb: a room the size of the box around everything in it.
        let points = speakers.map(\.position) + mics.map(\.position) + performers.map(\.position)
        var low = points.first ?? Position(0, 0, 0), high = low
        for p in points {
            low = Position(min(low.x, p.x), min(low.y, p.y), min(low.z, p.z))
            high = Position(max(high.x, p.x), max(high.y, p.y), max(high.z, p.z))
        }
        // At least 6 x 6 x 3 m, so a layout on a line still makes a room.
        let size = Position(max(high.x - low.x, 6), max(high.y - low.y, 6), max(high.z - low.z, 3))
        let box = RoomConfig(name: "venue", low: Position(0, 0, 0), high: size, speakers: [], listener: Position(0, 0, 0))
        var room = RoomParams(sampleRate: rate)
        room.on = true
        room.decay = (decayS * 1.3, decayS, decayS * 0.5)
        room.lineLength = min(max(box.meanFreeTime(speedOfSound: c), Double(FERAL_ROOM_MIN_LINE)), Double(FERAL_ROOM_MAX_LINE)) * rate
        room.diffusion = 0.8
        room.modulation = 0.3
        spec.room = room
        // The tail's level per unit of its input grows with its decay (an FDN's energy goes with
        // RT60 over its line length); this keeps the reverb near reverbDB whatever the decay. Each
        // speaker and performer makes its own reverberant field, as in a real hall (a speaker alone
        // is as far above the reverb at 1 m as reverbDB says, so the direct and the reverb match at
        // 10^(-reverbDB/20) m, the critical distance), and each mic hears one of the tail's lines,
        // which carries 1/FERAL_ROOM_LINES of its energy: hence the square root of the line count.
        let energy = (decayS / (room.lineLength / rate) / 13.8).squareRoot()
        let level = pow(10, reverbDB / 20) * micGain / max(energy, 1) * VirtualVenueSettings.lineScale
        spec.roomSpeakerGain = Float(level)
        spec.roomPerformerGain = Float(level)
        spec.roomMicGain = 1
        return spec
    }
}

/// A virtual venue as the render core takes it (see feral_core.h).
public struct VenueSpec: Equatable {
    public struct Path: Equatable {
        /// Engine output (speakers) or input (performers), from 0.
        public var channel: Int
        public var gain: Float
        /// Samples.
        public var delay: Double

        public init(channel: Int, gain: Float, delay: Double) {
            self.channel = channel; self.gain = gain; self.delay = delay
        }
    }

    public struct Mic: Equatable {
        /// The engine input it replaces, from 0.
        public var input: Int
        public var speakers: [Path]
        public var performers: [Path]

        public init(input: Int, speakers: [Path], performers: [Path]) {
            self.input = input; self.speakers = speakers; self.performers = performers
        }
    }

    public var mics: [Mic] = []
    /// The venue's own reverb (none: no reverb).
    public var room: RoomParams?
    public var roomSpeakerGain: Float = 0
    public var roomPerformerGain: Float = 0
    public var roomMicGain: Float = 0

    public init() {}

    public var isOn: Bool { !mics.isEmpty }
}

extension RenderCore {
    /// Hands a virtual venue to the core; nil (or one with no mics) turns the simulation off.
    public func setVenue(_ spec: VenueSpec?) {
        guard let spec, spec.isOn, let v = feral_venue_create() else {
            feral_core_set_venue(pointer, nil)
            return
        }
        for m in spec.mics {
            let k = feral_venue_add_mic(v, Int32(m.input))
            guard k >= 0 else { continue }
            for p in m.speakers { _ = feral_venue_add_speaker_path(v, k, Int32(p.channel), p.gain, Float(p.delay)) }
            for p in m.performers { _ = feral_venue_add_performer_path(v, k, Int32(p.channel), p.gain, Float(p.delay)) }
        }
        if let room = spec.room {
            var params = room.cValue
            feral_venue_set_room(v, &params, spec.roomSpeakerGain, spec.roomPerformerGain, spec.roomMicGain)
        }
        feral_core_set_venue(pointer, v)
    }

    /// Mics the audio thread simulates now (0 when the virtual venue is off).
    public var venueMics: Int { Int(feral_core_venue_mics(pointer)) }
}
