import Foundation

// Motion: clips that move sources along paths, played from a grid of tracks (columns: a source, a few
// sources or a source group each) and scenes (rows). The show keeps the clips, the tempo and the
// timecode triggers under "motion"; the engine plays them (MotionPlayer) on a clock that runs by
// itself or follows MIDI timecode or LTC (MotionClock), so moves keep going if the app quits.
//
// A clip's path is a shape in its own frame, -1 to 1 on each axis, that the clip sizes (metres),
// turns, tilts and centres in the venue. A playing clip owns its sources' positions (PositionOwner
// .motion), the way QLab does: the newest owner wins, and a cue with "take sources back" or a drag in
// the app ends the move.

/// The movements a clip can make.
public enum MotionShape: String, Codable, CaseIterable, Equatable {
    /// Round the centre, starting on the stage side.
    case circle
    /// Along a straight line, the clip's width long (ping-pong by default).
    case line
    /// A Lissajous figure: frequencies 1 and 2 draw a figure of eight.
    case figure8
    /// Outwards from the inner radius in `turns` turns, rising over the clip's height.
    case spiral
    /// A smooth random wander inside the clip's box.
    case wander
    /// A path drawn on the plan.
    case path
    /// Follows another source (its leader), later by `delaySeconds`, mirrored if asked.
    case follow
    /// Round a triangle, from its corner on the stage side.
    case triangle
    /// Round a square, from the middle of its stage side.
    case square
    /// A wave across the clip's width, `cycles` waves long, as deep as the clip (`waveform`, `phase`).
    case waveshaper
    /// The sources flock: each strays round a shared centre that wanders inside the clip's box
    /// (`swarmSpread`, `swarmSpeed`).
    case swarm

    public var label: String {
        switch self {
        case .circle: return "Circle"
        case .line: return "Line"
        case .figure8: return "Figure of eight"
        case .spiral: return "Spiral"
        case .wander: return "Random wander"
        case .path: return "Drawn path"
        case .follow: return "Follow"
        case .triangle: return "Triangle"
        case .square: return "Square"
        case .waveshaper: return "Wave"
        case .swarm: return "Swarm"
        }
    }

    /// Shapes that run along a path one way or the other (the others ignore direction and easing).
    public var hasDirection: Bool { ![.wander, .swarm, .follow].contains(self) }
}

/// How a clip speeds up and slows down along each pass.
public enum MotionEasing: String, Codable, CaseIterable, Equatable {
    /// An even speed.
    case linear
    /// Starts slowly.
    case easeIn
    /// Ends slowly.
    case easeOut
    /// Starts and ends slowly.
    case easeInOut

    public var label: String {
        switch self {
        case .linear: return "Even"
        case .easeIn: return "Slow start"
        case .easeOut: return "Slow end"
        case .easeInOut: return "Slow start and end"
        }
    }

    /// Where a share `f` (0 to 1) of the pass's time is along the path.
    public func apply(_ f: Double) -> Double {
        let x = min(max(f, 0), 1)
        switch self {
        case .linear: return x
        case .easeIn: return x * x
        case .easeOut: return 1 - (1 - x) * (1 - x)
        case .easeInOut: return x * x * (3 - 2 * x)
        }
    }
}

/// The wave a waveshaper clip draws.
public enum MotionWaveform: String, Codable, CaseIterable, Equatable {
    case sine, triangle, saw, square

    public var label: String { rawValue.capitalized }

    /// The wave's height (-1 to 1) `x` waves in.
    public func value(_ x: Double) -> Double {
        let f = x - x.rounded(.down)
        switch self {
        case .sine: return sin(2 * .pi * x)
        case .triangle: return f < 0.25 ? 4 * f : f < 0.75 ? 2 - 4 * f : 4 * f - 4
        case .saw: return 2 * f - 1
        // Softened, so a source does not jump from side to side.
        case .square: return tanh(6 * sin(2 * .pi * x)) / tanh(6)
        }
    }
}

/// Which way a clip runs along its path.
public enum MotionDirection: String, Codable, CaseIterable, Equatable {
    case forward, backward
    /// There and back: each pass goes the other way.
    case pingPong
}

/// How many passes a clip plays.
public enum MotionLoop: String, Codable, CaseIterable, Equatable {
    /// One pass, then its finish action.
    case once
    /// Round and round until stopped.
    case loop
    /// `repeats` passes, then its finish action.
    case `repeat`
}

/// What a clip does when its last pass ends.
public enum MotionFinish: String, Codable, CaseIterable, Equatable {
    /// Stops where it is and hands its sources back to cues.
    case stop
    /// Plays the track's clip on the next row (or stops if there is none).
    case next
    case previous
    /// The track's first clip.
    case first
    /// Another of the track's clips, at random.
    case random
    /// The track's clip on row `jumpRow`.
    case jump
}

/// When a clip starts after it is triggered.
public enum MotionStart: String, Codable, CaseIterable, Equatable {
    /// At once.
    case free
    /// On the next beat of the tempo.
    case beat
    /// On the next bar.
    case bar
}

/// What a clip's length counts.
public enum MotionUnit: String, Codable, CaseIterable, Equatable {
    case seconds, beats, bars
}

/// How a track with several sources moves them.
public enum MotionGroupMode: String, Codable, CaseIterable, Equatable {
    /// Spread along the path, `spacing` of a pass apart in all.
    case spread
    /// The group keeps its shape: its centre follows the path and each source keeps its place
    /// around it.
    case keepShape
}

/// One clip: a movement for its track's sources.
public struct MotionClip: Codable, Equatable, Identifiable {
    public var id: UUID
    /// Its row in the grid, from 1 (the scene it belongs to).
    public var row: Int
    public var name: String?
    public var shape: MotionShape

    // Where the path is in the venue.
    /// The path's centre, metres in the venue frame. For `follow`, the point mirroring is about.
    public var centre: Position
    /// The path's width (local x), depth (local y) and height (local z), metres.
    public var sizeX: Double
    public var sizeY: Double
    public var sizeZ: Double
    /// Turns the path about the vertical through its centre, degrees (anticlockwise in x, y).
    public var rotation: Double
    /// Tilts the path about its own x axis, degrees, so a flat path rises on one side.
    public var tilt: Double

    // How it plays.
    /// One pass's length, in `unit`.
    public var length: Double
    public var unit: MotionUnit
    /// Multiplies the clip's speed (2 plays a pass in half its length).
    public var speed: Double
    /// Where on the path it starts, 0 to 1 of a pass.
    public var offset: Double
    public var direction: MotionDirection
    public var loop: MotionLoop
    /// Passes for `repeat`.
    public var repeats: Int
    public var finish: MotionFinish
    /// The row `jump` goes to.
    public var jumpRow: Int?
    public var startOn: MotionStart
    /// Seconds to glide from where the sources are onto the path when the clip starts (0 jumps).
    public var glideSeconds: Double

    // The shape's own settings.
    /// figure8: the frequencies across (x) and up and down (y), and x's phase in degrees.
    public var frequencyX: Double
    public var frequencyY: Double
    public var phase: Double
    /// spiral: turns from the inside out, and the inner radius as a share of the outer one.
    public var turns: Double
    public var inner: Double
    /// path: the drawn points, in the clip's frame (-1 to 1), and whether it joins up at the end.
    public var points: [Position]
    public var closed: Bool
    /// follow: the source to follow, how long after it, and mirroring about the centre.
    public var leader: UUID?
    public var delaySeconds: Double
    public var flipX: Bool
    public var flipY: Bool

    // Several sources.
    public var groupMode: MotionGroupMode
    /// spread: how much of a pass the sources span, 0 (all together) to 1 (evenly round a closed path).
    public var spacing: Double
    /// spread: each source strays this far from the path, in its own fixed direction, as a share of
    /// half the clip's size (0 keeps them on it).
    public var scatter: Double

    // Newer settings.
    /// How it speeds up and slows down along each pass.
    public var easing: MotionEasing
    /// When stopped, the seconds its sources take to glide back to where they were when it started
    /// (0: they stay where they are).
    public var fadeOutSeconds: Double
    /// waveshaper: the wave, and how many waves across the width.
    public var waveform: MotionWaveform
    public var cycles: Double
    /// swarm: how far each source strays from the flock's centre (a share of the box), and how much
    /// faster it strays than the centre wanders.
    public var swarmSpread: Double
    public var swarmSpeed: Double

    public init(id: UUID = UUID(), row: Int, name: String? = nil, shape: MotionShape, centre: Position = Position(0, 5, 1.6),
                sizeX: Double = 8, sizeY: Double = 8, sizeZ: Double = 0, rotation: Double = 0, tilt: Double = 0,
                length: Double = 10, unit: MotionUnit = .seconds, speed: Double = 1, offset: Double = 0,
                direction: MotionDirection? = nil, loop: MotionLoop = .loop, repeats: Int = 2, finish: MotionFinish = .stop,
                jumpRow: Int? = nil, startOn: MotionStart = .free, glideSeconds: Double = 1,
                frequencyX: Double = 1, frequencyY: Double = 2, phase: Double = 0, turns: Double = 3, inner: Double = 0.1,
                points: [Position] = [], closed: Bool = false, leader: UUID? = nil, delaySeconds: Double = 0.5,
                flipX: Bool = false, flipY: Bool = false, groupMode: MotionGroupMode = .spread, spacing: Double = 0,
                scatter: Double = 0, easing: MotionEasing = .linear, fadeOutSeconds: Double = 0, waveform: MotionWaveform = .sine,
                cycles: Double = 2, swarmSpread: Double = 0.3, swarmSpeed: Double = 3) {
        self.id = id; self.row = row; self.name = name; self.shape = shape; self.centre = centre
        self.sizeX = sizeX; self.sizeY = sizeY; self.sizeZ = sizeZ; self.rotation = rotation; self.tilt = tilt
        self.length = length; self.unit = unit; self.speed = speed; self.offset = offset
        self.direction = direction ?? (shape == .line || shape == .waveshaper ? .pingPong : .forward)
        self.loop = loop; self.repeats = repeats; self.finish = finish; self.jumpRow = jumpRow; self.startOn = startOn
        self.glideSeconds = glideSeconds; self.frequencyX = frequencyX; self.frequencyY = frequencyY; self.phase = phase
        self.turns = turns; self.inner = inner; self.points = points; self.closed = closed; self.leader = leader
        self.delaySeconds = delaySeconds; self.flipX = flipX; self.flipY = flipY; self.groupMode = groupMode
        self.spacing = spacing; self.scatter = scatter; self.easing = easing; self.fadeOutSeconds = fadeOutSeconds
        self.waveform = waveform; self.cycles = cycles; self.swarmSpread = swarmSpread; self.swarmSpeed = swarmSpeed
    }

    enum CodingKeys: String, CodingKey {
        case id, row, name, shape, centre, sizeX, sizeY, sizeZ, rotation, tilt, length, unit, speed, offset, direction, loop,
             repeats, finish, jumpRow, startOn, glideSeconds, frequencyX, frequencyY, phase, turns, inner, points, closed,
             leader, delaySeconds, flipX, flipY, groupMode, spacing, scatter, easing, fadeOutSeconds, waveform, cycles,
             swarmSpread, swarmSpeed
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let shape = try c.decode(MotionShape.self, forKey: .shape)
        let d = MotionClip(row: 1, shape: shape)
        func v<T: Decodable>(_ key: CodingKeys, _ fallback: T) throws -> T { try c.decodeIfPresent(T.self, forKey: key) ?? fallback }
        id = try v(.id, UUID())
        row = try c.decode(Int.self, forKey: .row)
        name = try c.decodeIfPresent(String.self, forKey: .name)
        self.shape = shape
        centre = try v(.centre, d.centre)
        sizeX = try v(.sizeX, d.sizeX); sizeY = try v(.sizeY, d.sizeY); sizeZ = try v(.sizeZ, d.sizeZ)
        rotation = try v(.rotation, d.rotation); tilt = try v(.tilt, d.tilt)
        length = try v(.length, d.length); unit = try v(.unit, d.unit); speed = try v(.speed, d.speed)
        offset = try v(.offset, d.offset); direction = try v(.direction, d.direction); loop = try v(.loop, d.loop)
        repeats = try v(.repeats, d.repeats); finish = try v(.finish, d.finish)
        jumpRow = try c.decodeIfPresent(Int.self, forKey: .jumpRow)
        startOn = try v(.startOn, d.startOn); glideSeconds = try v(.glideSeconds, d.glideSeconds)
        frequencyX = try v(.frequencyX, d.frequencyX); frequencyY = try v(.frequencyY, d.frequencyY); phase = try v(.phase, d.phase)
        turns = try v(.turns, d.turns); inner = try v(.inner, d.inner)
        points = try v(.points, d.points); closed = try v(.closed, d.closed)
        leader = try c.decodeIfPresent(UUID.self, forKey: .leader)
        delaySeconds = try v(.delaySeconds, d.delaySeconds); flipX = try v(.flipX, d.flipX); flipY = try v(.flipY, d.flipY)
        groupMode = try v(.groupMode, d.groupMode); spacing = try v(.spacing, d.spacing)
        scatter = try v(.scatter, d.scatter); easing = try v(.easing, d.easing); fadeOutSeconds = try v(.fadeOutSeconds, d.fadeOutSeconds)
        waveform = try v(.waveform, d.waveform); cycles = try v(.cycles, d.cycles)
        swarmSpread = try v(.swarmSpread, d.swarmSpread); swarmSpeed = try v(.swarmSpeed, d.swarmSpeed)
    }

    /// Its name, or its shape.
    public var label: String { name ?? shape.label }

    /// One pass in seconds at a tempo (before the speeds).
    public func passSeconds(_ tempo: MotionTempo) -> Double {
        let beat = 60 / tempo.bpm
        switch unit {
        case .seconds: return length
        case .beats: return length * beat
        case .bars: return length * beat * Double(tempo.beatsPerBar)
        }
    }

    public func check(_ where_: String) throws {
        func finite(_ values: [Double], _ what: String) throws {
            for x in values where !x.isFinite { throw ConfigError("\(where_): \(what) must be a number") }
        }
        guard row >= 1 && row <= MotionSettings.maxRows else { throw ConfigError("\(where_): row must be from 1 to \(MotionSettings.maxRows)") }
        try finite([centre.x, centre.y, centre.z, sizeX, sizeY, sizeZ, rotation, tilt, frequencyX, frequencyY, phase, turns, inner],
                   "every setting")
        for x in [centre.x, centre.y, centre.z] where abs(x) > 10_000 { throw ConfigError("\(where_): the centre must be within 10 km") }
        for x in [sizeX, sizeY, sizeZ] where x < 0 || x > 1000 { throw ConfigError("\(where_): sizes must be from 0 to 1000 m") }
        guard length.isFinite, length > 0, length <= 86_400 else { throw ConfigError("\(where_): length must be above 0 and up to a day") }
        guard speed.isFinite, speed >= 0, speed <= 100 else { throw ConfigError("\(where_): speed must be from 0 to 100") }
        guard offset.isFinite, (0...1).contains(offset) else { throw ConfigError("\(where_): offset must be from 0 to 1") }
        guard (1...10_000).contains(repeats) else { throw ConfigError("\(where_): repeats must be from 1 to 10000") }
        guard glideSeconds.isFinite, (0...60).contains(glideSeconds) else { throw ConfigError("\(where_): glideSeconds must be from 0 to 60") }
        guard delaySeconds.isFinite, (0...MotionSettings.maxFollowDelay).contains(delaySeconds) else {
            throw ConfigError("\(where_): delaySeconds must be from 0 to \(Int(MotionSettings.maxFollowDelay))")
        }
        guard (0...1).contains(spacing) else { throw ConfigError("\(where_): spacing must be from 0 to 1") }
        guard scatter.isFinite, (0...1).contains(scatter) else { throw ConfigError("\(where_): scatter must be from 0 to 1") }
        guard fadeOutSeconds.isFinite, (0...60).contains(fadeOutSeconds) else { throw ConfigError("\(where_): fadeOutSeconds must be from 0 to 60") }
        guard cycles.isFinite, (0.1...100).contains(cycles) else { throw ConfigError("\(where_): cycles must be from 0.1 to 100") }
        guard swarmSpread.isFinite, (0...1).contains(swarmSpread) else { throw ConfigError("\(where_): swarmSpread must be from 0 to 1") }
        guard swarmSpeed.isFinite, (0...100).contains(swarmSpeed) else { throw ConfigError("\(where_): swarmSpeed must be from 0 to 100") }
        guard (0...0.99).contains(inner) else { throw ConfigError("\(where_): inner must be from 0 to 0.99") }
        guard abs(turns) <= 100, abs(frequencyX) <= 100, abs(frequencyY) <= 100 else {
            throw ConfigError("\(where_): turns and frequencies must be within 100")
        }
        guard points.count <= 2000 else { throw ConfigError("\(where_): a drawn path has at most 2000 points") }
        for p in points where !(p.x.isFinite && p.y.isFinite && p.z.isFinite) || abs(p.x) > 1.001 || abs(p.y) > 1.001 || abs(p.z) > 1.001 {
            throw ConfigError("\(where_): a drawn path's points are from -1 to 1")
        }
        if finish == .jump, jumpRow == nil { throw ConfigError("\(where_): finish jump needs jumpRow") }
        if let j = jumpRow, !(1...MotionSettings.maxRows).contains(j) { throw ConfigError("\(where_): jumpRow must be from 1 to \(MotionSettings.maxRows)") }
    }
}

/// One column of the grid: the sources its clips move.
public struct MotionTrack: Codable, Equatable, Identifiable {
    public var id: UUID
    /// Its number, from 1, as OSC and the grid show it.
    public var number: Int
    public var name: String?
    public var colour: String?
    /// The sources it moves, in order (the order spread places them along a path).
    public var sources: [UUID]
    /// Or a source group: its members as they are when a clip starts.
    public var sourceGroup: UUID?
    public var clips: [MotionClip]
    /// A muted track's clips play on but do not move its sources; while any track is solo, only solo
    /// tracks move theirs. Unmuted, the sources glide back onto the path (the clip's glide).
    public var muted: Bool
    public var solo: Bool

    public init(id: UUID = UUID(), number: Int, name: String? = nil, colour: String? = nil, sources: [UUID] = [],
                sourceGroup: UUID? = nil, clips: [MotionClip] = [], muted: Bool = false, solo: Bool = false) {
        self.id = id; self.number = number; self.name = name; self.colour = colour; self.sources = sources
        self.sourceGroup = sourceGroup; self.clips = clips; self.muted = muted; self.solo = solo
    }

    enum CodingKeys: String, CodingKey { case id, number, name, colour, sources, sourceGroup, clips, muted, solo }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        number = try c.decode(Int.self, forKey: .number)
        name = try c.decodeIfPresent(String.self, forKey: .name)
        colour = try c.decodeIfPresent(String.self, forKey: .colour)
        sources = try c.decodeIfPresent([UUID].self, forKey: .sources) ?? []
        sourceGroup = try c.decodeIfPresent(UUID.self, forKey: .sourceGroup)
        clips = try c.decodeIfPresent([MotionClip].self, forKey: .clips) ?? []
        muted = try c.decodeIfPresent(Bool.self, forKey: .muted) ?? false
        solo = try c.decodeIfPresent(Bool.self, forKey: .solo) ?? false
    }

    public var label: String { name.map { "\(number) \($0)" } ?? "\(number)" }

    public func clip(row: Int) -> MotionClip? { clips.first { $0.row == row } }
    public func clip(_ id: UUID) -> MotionClip? { clips.first { $0.id == id } }
}

/// A row's name.
public struct MotionScene: Codable, Equatable {
    public var row: Int
    public var name: String

    public init(row: Int, name: String) { self.row = row; self.name = name }
}

/// What the motion clock follows.
public enum MotionSync: String, Codable, CaseIterable, Equatable {
    /// Its own clock, from when the engine started (Play and Pause stop and start it).
    case none
    /// MIDI timecode from any MIDI input the engine reads.
    case mtc
    /// LTC on one of Feral's inputs (`ltcInput`).
    case ltc

    public var label: String {
        switch self {
        case .none: return "Internal"
        case .mtc: return "MIDI timecode"
        case .ltc: return "LTC"
        }
    }
}

/// The tempo clips' beats and bars count in, and the clock.
public struct MotionTempo: Codable, Equatable {
    public var bpm: Double
    public var beatsPerBar: Int
    /// Multiplies every clip's speed.
    public var speed: Double
    public var sync: MotionSync
    /// The Feral input (from 1) LTC comes in on.
    public var ltcInput: Int?
    /// The frame rate timecode triggers are typed and shown in: 24, 25, 29.97 (drop frame) or 30.
    public var fps: Double
    /// Chase: when timecode jumps (a locate, or a jump of a second or more), recall at once the
    /// snapshot of the last snapshot or cue trigger at or before the new time, so the show is where
    /// it would have been had it run there. Off: a jump fires nothing.
    public var chase: Bool

    public init(bpm: Double = 120, beatsPerBar: Int = 4, speed: Double = 1, sync: MotionSync = .none, ltcInput: Int? = nil,
                fps: Double = 25, chase: Bool = false) {
        self.bpm = bpm; self.beatsPerBar = beatsPerBar; self.speed = speed; self.sync = sync; self.ltcInput = ltcInput
        self.fps = fps; self.chase = chase
    }

    public static let frameRates = [24.0, 25, 29.97, 30]

    enum CodingKeys: String, CodingKey { case bpm, beatsPerBar, speed, sync, ltcInput, fps, chase }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        bpm = try c.decodeIfPresent(Double.self, forKey: .bpm) ?? 120
        beatsPerBar = try c.decodeIfPresent(Int.self, forKey: .beatsPerBar) ?? 4
        speed = try c.decodeIfPresent(Double.self, forKey: .speed) ?? 1
        sync = try c.decodeIfPresent(MotionSync.self, forKey: .sync) ?? .none
        ltcInput = try c.decodeIfPresent(Int.self, forKey: .ltcInput)
        fps = try c.decodeIfPresent(Double.self, forKey: .fps) ?? 25
        chase = try c.decodeIfPresent(Bool.self, forKey: .chase) ?? false
    }

    public func check() throws {
        guard bpm.isFinite, (20...400).contains(bpm) else { throw ConfigError("motion: bpm must be from 20 to 400") }
        guard (1...32).contains(beatsPerBar) else { throw ConfigError("motion: beatsPerBar must be from 1 to 32") }
        guard speed.isFinite, (0...100).contains(speed) else { throw ConfigError("motion: speed must be from 0 to 100") }
        guard Self.frameRates.contains(where: { abs($0 - fps) < 0.001 }) else { throw ConfigError("motion: fps must be 24, 25, 29.97 or 30") }
        if let i = ltcInput, !(1...256).contains(i) { throw ConfigError("motion: ltcInput must be from 1 to 256") }
        if sync == .ltc, ltcInput == nil { throw ConfigError("motion: LTC needs ltcInput, the Feral input it comes in on") }
    }

    /// Seconds per beat and per bar.
    public var beatSeconds: Double { 60 / bpm }
    public var barSeconds: Double { 60 / bpm * Double(beatsPerBar) }
}

/// A motion command: play, stop, pause or resume a clip, a scene (row), a track or everything.
/// Tracks and rows are named by number (or a track by name), as text so a trigger's "{value}" can
/// fill them in.
public struct MotionAction: Codable, Equatable {
    public enum Verb: String, Codable, CaseIterable, Equatable {
        /// A clip or scene from its start (a scene: every clip on the row). With nothing named, the
        /// clock runs again (Play).
        case play
        /// A scene: plays only its clips that are not already playing.
        case resume
        case pause
        /// Stops and hands the sources back to cues. With nothing named, every clip stops.
        case stop
    }

    public var verb: Verb
    /// A track (number or name); with `row`, one clip; alone, the track's playing clip.
    public var track: String?
    /// A row (scene) number; alone, the scene.
    public var row: String?
    /// Starts at once, skipping a clip's start on beat or bar.
    public var now: Bool

    public init(_ verb: Verb, track: String? = nil, row: String? = nil, now: Bool = false) {
        self.verb = verb; self.track = track; self.row = row; self.now = now
    }

    enum CodingKeys: String, CodingKey { case verb, track, row, now }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        verb = try c.decode(Verb.self, forKey: .verb)
        func text(_ key: CodingKeys) throws -> String? {
            if let n = try? c.decodeIfPresent(Int.self, forKey: key) { return String(n) }
            return try c.decodeIfPresent(String.self, forKey: key)
        }
        track = try text(.track)
        row = try text(.row)
        now = try c.decodeIfPresent(Bool.self, forKey: .now) ?? false
    }

    /// The action with "{value}" replaced.
    public func filled(with value: String?) -> MotionAction {
        func fill(_ s: String?) -> String? { s?.replacingOccurrences(of: "{value}", with: value ?? "") }
        return MotionAction(verb, track: fill(track), row: fill(row), now: now)
    }
}

extension MotionAction: CustomStringConvertible {
    public var description: String {
        let what: String
        switch (track, row) {
        case let (t?, r?): what = "clip \(t)/\(r)"
        case let (t?, nil): what = "track \(t)"
        case let (nil, r?): what = "scene \(r)"
        case (nil, nil): what = verb == .stop ? "every clip" : "the motion clock"
        }
        return "\(verb.rawValue) \(what)" + (now ? " now" : "")
    }
}

/// A timecode at which something happens: a motion action or a cue.
public struct TimecodeTrigger: Codable, Equatable, Identifiable {
    public var id: UUID
    /// Seconds on the motion clock (timecode, when the clock follows it).
    public var seconds: Double
    public var name: String?
    public var enabled: Bool
    public var action: TriggerAction

    public init(id: UUID = UUID(), seconds: Double, name: String? = nil, enabled: Bool = true, action: TriggerAction) {
        self.id = id; self.seconds = seconds; self.name = name; self.enabled = enabled; self.action = action
    }

    enum CodingKeys: String, CodingKey { case id, seconds, time, name, enabled, action }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        if let s = try c.decodeIfPresent(Double.self, forKey: .seconds) {
            seconds = s
        } else {
            // "01:02:03:12" at 25 fps, or "01:02:03.5"
            let text = try c.decode(String.self, forKey: .time)
            guard let s = Timecode.seconds(text, fps: 25) else {
                throw DecodingError.dataCorruptedError(forKey: .time, in: c, debugDescription: "a time is HH:MM:SS:FF or seconds")
            }
            seconds = s
        }
        name = try c.decodeIfPresent(String.self, forKey: .name)
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        action = try c.decode(TriggerAction.self, forKey: .action)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(seconds, forKey: .seconds)
        try c.encodeIfPresent(name, forKey: .name)
        try c.encode(enabled, forKey: .enabled)
        try c.encode(action, forKey: .action)
    }
}

/// show.json's "motion": the tracks and their clips, the rows' names, the tempo and the timecode
/// triggers.
public struct MotionSettings: Codable, Equatable {
    public static let maxTracks = 128
    public static let maxRows = 64
    public static let maxFollowDelay = 10.0

    public var tracks: [MotionTrack]
    public var scenes: [MotionScene]
    public var tempo: MotionTempo
    public var timecodeTriggers: [TimecodeTrigger]

    public init(tracks: [MotionTrack] = [], scenes: [MotionScene] = [], tempo: MotionTempo = MotionTempo(),
                timecodeTriggers: [TimecodeTrigger] = []) {
        self.tracks = tracks; self.scenes = scenes; self.tempo = tempo; self.timecodeTriggers = timecodeTriggers
    }

    enum CodingKeys: String, CodingKey { case tracks, scenes, tempo, timecodeTriggers }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        tracks = try c.decodeIfPresent([MotionTrack].self, forKey: .tracks) ?? []
        scenes = try c.decodeIfPresent([MotionScene].self, forKey: .scenes) ?? []
        tempo = try c.decodeIfPresent(MotionTempo.self, forKey: .tempo) ?? MotionTempo()
        timecodeTriggers = try c.decodeIfPresent([TimecodeTrigger].self, forKey: .timecodeTriggers) ?? []
    }

    public var isEmpty: Bool { self == MotionSettings() }

    public func track(_ id: UUID) -> MotionTrack? { tracks.first { $0.id == id } }

    /// A track by number or name.
    public func track(matching text: String) -> MotionTrack? {
        let t = text.trimmingCharacters(in: .whitespaces)
        if let n = Int(t), let k = tracks.first(where: { $0.number == n }) { return k }
        return tracks.first { $0.name?.lowercased() == t.lowercased() }
    }

    /// A row by number or scene name.
    public func row(matching text: String) -> Int? {
        let t = text.trimmingCharacters(in: .whitespaces)
        if let n = Int(t), (1...MotionSettings.maxRows).contains(n) { return n }
        return scenes.first { $0.name.lowercased() == t.lowercased() }?.row
    }

    /// The rows that have a clip or a name, in order.
    public var rows: [Int] {
        Array(Set(tracks.flatMap { $0.clips.map(\.row) } + scenes.map(\.row))).sorted()
    }

    /// Whether a track moves its sources now: not muted, and solo if any track is.
    public func audible(_ t: MotionTrack) -> Bool {
        !t.muted && (t.solo || !tracks.contains { $0.solo })
    }

    public func sceneName(_ row: Int) -> String? { scenes.first { $0.row == row }?.name }

    /// The clip with this id, and its track.
    public func clip(_ id: UUID) -> (track: MotionTrack, clip: MotionClip)? {
        for t in tracks { if let c = t.clip(id) { return (t, c) } }
        return nil
    }
}

extension MotionTrack {
    /// The sources it moves now: its source group's members, or its own list.
    public func members(in state: ShowState) -> [UUID] {
        if let g = sourceGroup, let group = state.sourceGroup(g) { return group.sources.filter { state.source($0) != nil } }
        return sources.filter { state.source($0) != nil }
    }
}

extension ShowState {
    /// Checks the motion settings against the show (its sources and groups).
    func checkMotion(_ m: MotionSettings) throws {
        try m.tempo.check()
        guard m.tracks.count <= MotionSettings.maxTracks else { throw ConfigError("motion: at most \(MotionSettings.maxTracks) tracks") }
        var numbers = Set<Int>(), ids = Set<UUID>(), clipIDs = Set<UUID>()
        for t in m.tracks {
            try checkTrack(t)
            guard numbers.insert(t.number).inserted else { throw ConfigError("motion: two tracks are number \(t.number)") }
            guard ids.insert(t.id).inserted else { throw ConfigError("motion: two tracks have the id \(t.id)") }
            for c in t.clips { guard clipIDs.insert(c.id).inserted else { throw ConfigError("motion: two clips have the id \(c.id)") } }
        }
        for s in m.scenes where !(1...MotionSettings.maxRows).contains(s.row) {
            throw ConfigError("motion: scene rows are from 1 to \(MotionSettings.maxRows)")
        }
        for t in m.timecodeTriggers where !t.seconds.isFinite || t.seconds < 0 || t.seconds >= 86_400 {
            throw ConfigError("motion: a timecode trigger's time must be within a day")
        }
    }

    func checkTrack(_ t: MotionTrack) throws {
        let name = "motion track \(t.label)"
        guard (1...999).contains(t.number) else { throw ConfigError("\(name): number must be from 1 to 999") }
        for s in t.sources where source(s) == nil { throw ConfigError("\(name) lists source \(s), which does not exist") }
        if let g = t.sourceGroup, sourceGroup(g) == nil { throw ConfigError("\(name): no source group has id \(g)") }
        var rows = Set<Int>()
        for c in t.clips {
            try c.check("\(name), clip on row \(c.row)")
            guard rows.insert(c.row).inserted else { throw ConfigError("\(name) has two clips on row \(c.row)") }
            if let l = c.leader, source(l) == nil { throw ConfigError("\(name), clip on row \(c.row): its leader does not exist") }
        }
    }

    /// The show without a removed source in its motion tracks.
    mutating func forgetInMotion(source id: UUID) {
        for t in show.motion.tracks.indices {
            show.motion.tracks[t].sources.removeAll { $0 == id }
            for c in show.motion.tracks[t].clips.indices where show.motion.tracks[t].clips[c].leader == id {
                show.motion.tracks[t].clips[c].leader = nil
            }
        }
    }
}

extension MotionSettings {
    /// The commands that copy (or move) the clip in one cell of the grid to another: the copy gets a
    /// new id and the new row, and replaces a clip already there.
    public static func copy(_ m: MotionSettings, from: (track: UUID, row: Int), to: (track: UUID, row: Int), move: Bool) throws -> [Command] {
        guard var source = m.track(from.track), let clip = source.clip(row: from.row) else {
            throw ConfigError("motion: there is no clip to \(move ? "move" : "copy") there")
        }
        guard var target = m.track(to.track) else { throw ConfigError("motion: no track to \(move ? "move" : "copy") the clip to") }
        guard (1...maxRows).contains(to.row) else { throw ConfigError("motion: rows are from 1 to \(maxRows)") }
        if from.track == to.track && from.row == to.row { return [] }
        var c = clip
        c.row = to.row
        if !move { c.id = UUID() }
        if from.track == to.track {
            if move { target.clips.removeAll { $0.id == clip.id } }
            target.clips.removeAll { $0.row == to.row }
            target.clips.append(c)
            return [.setMotionTrack(track: target)]
        }
        var commands: [Command] = []
        if move {
            source.clips.removeAll { $0.id == clip.id }
            commands.append(.setMotionTrack(track: source))
        }
        target.clips.removeAll { $0.row == to.row }
        target.clips.append(c)
        commands.append(.setMotionTrack(track: target))
        return commands
    }
}
