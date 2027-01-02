import Foundation

// Active acoustics calibration, after L-Acoustics' Ambiance process (Ambiance Calibration, 2025):
//
//   preset        the calibration room preset on every room mics' room
//   room          a stage speaker swept into the measurement mics: the room's own RT at 500 Hz
//   transfer      every speaker swept into every mic: their coupling (direct-to-reverberant ratio);
//                 Early Matrix crosspoints from a mic to a speaker it hears too directly are muted
//   flattenEarly  each mic's Early bus swept (the other mics off, the Late buses off): the mics'
//                 levels evened out, and 4 EQ bands per Early bus to a common target
//   flattenLate   the same through the Late buses (the Early buses off)
//   balance       the Early and Late paths brought to the same level (no measurement)
//   feedback      each mic swept through both buses: 8 shared EQ bands against the loop's peaks,
//                 and the mics' gain set 3 dB under instability
//   verify        the loop measured again: its margin
//   finish        the calibration locked
//
// Feral plays and records everything itself (no RAT, no Network Manager), so each step is one
// button. The pure parts (the jobs a step needs, and what the recordings say) are here; the engine
// runs the jobs on the core.

public enum CalibrationStep: String, Codable, CaseIterable, Equatable {
    case preset, room, transfer, flattenEarly, flattenLate, balance, feedback, verify, finish

    public var title: String {
        switch self {
        case .preset: return "Calibration preset"
        case .room: return "Room"
        case .transfer: return "Transfer matrix"
        case .flattenEarly: return "Flatten Early"
        case .flattenLate: return "Flatten Late"
        case .balance: return "Balance"
        case .feedback: return "Feedback EQ"
        case .verify: return "Verify"
        case .finish: return "Lock"
        }
    }

    /// What the step does, in a line.
    public var summary: String {
        switch self {
        case .preset: return "Sets the room mics' room to the calibration preset: 0 dB, no pre-delay, 15 ms onset, filters off, Cluster 6 dB under Late."
        case .room: return "Sweeps a stage speaker into the measurement mics and reads the room's own reverberation time at 500 Hz."
        case .transfer: return "Sweeps every speaker into every mic and mutes Early crosspoints to speakers a mic hears too directly (DRR above -3 dB)."
        case .flattenEarly: return "Sweeps each mic's Early bus: evens the mics' levels and fits 4 EQ bands per Early bus to a common target."
        case .flattenLate: return "The same through the Late buses."
        case .balance: return "Brings the Early and Late paths to the same level."
        case .feedback: return "Sweeps the whole loop: fits 8 shared EQ bands against its peaks and sets the mics' gain 3 dB under instability."
        case .verify: return "Measures the loop again and reports its margin."
        case .finish: return "Locks the calibration, so nothing changes the buses, the shared EQs or the mic gain."
        }
    }

    /// Whether the step plays and records anything.
    public var measures: Bool { ![.preset, .balance, .finish].contains(self) }
}

/// How loud and long the sweeps are.
public struct CalibrationOptions: Codable, Equatable {
    /// The sweep's peak in dBFS (-60 to 0).
    public var levelDB: Double
    /// The sweep's length in seconds (0.5 to 20).
    public var seconds: Double
    /// Apply what the step finds (otherwise only report it).
    public var apply: Bool

    public init(levelDB: Double = -30, seconds: Double = 3, apply: Bool = true) {
        self.levelDB = levelDB; self.seconds = seconds; self.apply = apply
    }

    enum CodingKeys: String, CodingKey { case levelDB, seconds, apply }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        levelDB = try c.decodeIfPresent(Double.self, forKey: .levelDB) ?? -30
        seconds = try c.decodeIfPresent(Double.self, forKey: .seconds) ?? 3
        apply = try c.decodeIfPresent(Bool.self, forKey: .apply) ?? true
    }

    func check() throws {
        guard levelDB.isFinite, (-60...0).contains(levelDB) else { throw ConfigError("calibration: sweep level must be from -60 to 0 dBFS") }
        guard seconds.isFinite, (0.5...20).contains(seconds) else { throw ConfigError("calibration: sweep length must be from 0.5 to 20 s") }
    }
}

/// One measurement a step needs.
public struct MeasureJob: Codable, Equatable {
    public enum Play: Codable, Equatable {
        /// An engine output, from 0.
        case output(Int)
        /// An engine input, from 0 (its signal replaced).
        case input(Int)
    }

    public var label: String
    public var play: Play
    /// Inputs recorded (from 0).
    public var record: [Int]
    /// Inputs silenced (from 0).
    public var mute: [Int]
    public var early: Float
    public var late: Float
    public var quiet: Bool
    /// Seconds recorded after the sweep ends (the response's tail).
    public var tailSeconds: Double
    /// Pink noise instead of a sweep (listening, nothing analysed).
    public var noise: Bool = false
}

/// A square matrix of mic-to-mic transfer functions over a band of FFT bins:
/// value(receiver, source, bin), each with the source's own bus divided out where asked.
public struct MicMatrix: Equatable {
    /// The mics' inputs (from 0), in order.
    public var inputs: [Int]
    public var binHz: Double
    public var firstBin: Int
    public var binCount: Int
    /// [receiver * n + source][bin], interleaved re, im.
    var values: [[Float]]

    public var count: Int { inputs.count }
    public func frequency(_ bin: Int) -> Double { Double(firstBin + bin) * binHz }

    public func value(_ r: Int, _ s: Int, _ b: Int) -> Complex {
        let v = values[r * count + s]
        return Complex(Double(v[2 * b]), Double(v[2 * b + 1]))
    }

    /// The power of one pair, averaged over a fractional octave round each frequency.
    public func smoothedPower(_ r: Int, _ s: Int, at hz: [Double], fraction: Double, scale: (Double) -> Double = { _ in 1 }) -> [Double] {
        let v = values[r * count + s]
        return hz.map { f in
            let lo = f * pow(2, -0.5 / fraction), hi = f * pow(2, 0.5 / fraction)
            let a = max(0, Int((lo / binHz).rounded(.down)) - firstBin)
            let b = min(binCount - 1, max(a, Int((hi / binHz).rounded(.up)) - firstBin))
            guard a < binCount else { return 0 }
            var sum = 0.0
            for k in a...b { sum += Double(v[2 * k]) * Double(v[2 * k]) + Double(v[2 * k + 1]) * Double(v[2 * k + 1]) }
            return sum / Double(b - a + 1) * scale(f)
        }
    }
}

/// A curve for the report: dB on the report's frequencies.
public struct CalibrationCurve: Codable, Equatable {
    public var name: String
    public var db: [Double]

    public init(name: String, db: [Double]) { self.name = name; self.db = db }
}

/// A matrix for the report: rows by columns of values.
public struct CalibrationTable: Codable, Equatable {
    public var title: String
    public var rows: [String]
    public var columns: [String]
    public var values: [[Double]]
    public var unit: String

    public init(title: String, rows: [String], columns: [String], values: [[Double]], unit: String) {
        self.title = title; self.rows = rows; self.columns = columns; self.values = values; self.unit = unit
    }
}

/// What a step found.
public struct CalibrationReport: Codable, Equatable {
    public var step: CalibrationStep
    public var finished: Date
    /// What it found and did, a line each.
    public var lines: [String]
    /// 1/6-octave points from 50 Hz to 10 kHz, for `curves`.
    public var frequencies: [Double]
    public var curves: [CalibrationCurve]
    public var tables: [CalibrationTable]
    /// Whether its changes were applied.
    public var applied: Bool

    public init(step: CalibrationStep, finished: Date = Date(), lines: [String] = [], frequencies: [Double] = [],
                curves: [CalibrationCurve] = [], tables: [CalibrationTable] = [], applied: Bool = false) {
        self.step = step; self.finished = finished; self.lines = lines; self.frequencies = frequencies
        self.curves = curves; self.tables = tables; self.applied = applied
    }

    public static let displayFrequencies: [Double] = (0...Int((log2(10_000.0 / 50) * 6).rounded())).map { 50 * pow(2, Double($0) / 6) }
}

/// What the measured steps leave for the later ones (the engine keeps it while it runs).
public struct CalibrationMemory {
    public var early: MicMatrix?
    public var late: MicMatrix?
    public var loop: MicMatrix?
    public init() {}
}

/// The recordings of one job, as impulse responses by input.
public struct MeasuredJob {
    public var job: MeasureJob
    public var responses: [Int: [Float]]

    public init(job: MeasureJob, responses: [Int: [Float]]) { self.job = job; self.responses = responses }
}

/// A step's jobs, and what its recordings mean.
public struct Calibrator {
    public let state: ShowState
    public let config: EngineConfig

    public init(state: ShowState, config: EngineConfig) { self.state = state; self.config = config }

    var sampleRate: Double { config.sampleRate }
    var calibration: Calibration { state.show.calibration ?? Calibration() }

    /// The room mics on real inputs, in the show's order.
    public var mics: [Source] {
        state.show.sources.filter { $0.roomMic && $0.input >= 1 && $0.input <= config.inputs }
    }

    /// The rooms room mics send to.
    public var micRooms: [Room] {
        let ids = Set(mics.compactMap { $0.reverb?.room })
        return state.show.rooms.filter { ids.contains($0.id) }
    }

    /// The speakers a transfer sweep plays: the mic rooms' speakers and the Early Matrix's, or every
    /// speaker but the LFE ones.
    public var transferSpeakers: [Speaker] {
        let configs = state.roomConfigs()
        var outputs = Set<Int>()
        for (k, r) in state.show.rooms.enumerated() where micRooms.contains(where: { $0.id == r.id }) {
            outputs.formUnion(configs[k].speakers)
        }
        for m in mics { for e in m.early { if let s = state.speaker(e.speaker) { outputs.insert(s.output) } } }
        let all = state.system.speakers.filter { !state.system.lfeSpeakers.contains($0.id) && $0.output <= config.outputs }
        let chosen = all.filter { outputs.contains($0.output) }
        return (chosen.isEmpty ? all : chosen).sorted { $0.output < $1.output }
    }

    /// The speaker the Room step plays: the calibration's, else the one nearest the middle of the
    /// stage edge (the front of the plan, smallest y).
    public var stageSpeaker: Speaker? {
        let all = state.system.speakers.filter { !state.system.lfeSpeakers.contains($0.id) && $0.output <= config.outputs }
        if let o = calibration.stageOutput, let s = all.first(where: { $0.output == o }) { return s }
        guard let front = all.map(\.position.y).min() else { return nil }
        let x = state.system.listener.position.x
        return all.min { a, b in
            let da = abs(a.position.y - front) + 0.5 * abs(a.position.x - x), db = abs(b.position.y - front) + 0.5 * abs(b.position.x - x)
            return da < db
        }
    }

    /// The inputs (from 0) the Room step records.
    public var measurementInputs: [Int] {
        let chosen = calibration.measurementInputs.filter { $0 >= 1 && $0 <= config.inputs }
        return (chosen.isEmpty ? mics.map(\.input) : chosen).map { $0 - 1 }
    }

    /// Seconds of tail a mic sweep records: the mic rooms' decay (and the room's own), at least 1 s.
    var tailSeconds: Double {
        let decay = micRooms.map(\.decayS).max() ?? 1
        return min(8, max(1, 1.2 * max(decay, calibration.passiveRT ?? 0)))
    }

    /// The jobs a step runs, in order.
    public func jobs(for step: CalibrationStep) throws -> [MeasureJob] {
        let micInputs = mics.map { $0.input - 1 }
        let everyone = Array(0..<config.inputs)
        switch step {
        case .preset, .balance, .finish:
            return []
        case .room:
            guard let s = stageSpeaker else { throw ConfigError("calibration: no speaker to play from the stage") }
            let record = measurementInputs
            guard !record.isEmpty else { throw ConfigError("calibration: no measurement mics (set some, or add room mics)") }
            return [MeasureJob(label: "stage speaker \(s.label)", play: .output(s.output - 1), record: record, mute: everyone,
                               early: 0, late: 0, quiet: true, tailSeconds: max(1.5, 1.5 * (calibration.passiveRT ?? 1)))]
        case .transfer:
            guard !micInputs.isEmpty else { throw ConfigError("calibration: no room mics") }
            return transferSpeakers.map { s in
                MeasureJob(label: "speaker \(s.label)", play: .output(s.output - 1), record: micInputs, mute: everyone,
                           early: 0, late: 0, quiet: true, tailSeconds: 1)
            }
        case .flattenEarly, .flattenLate, .feedback, .verify:
            guard !micInputs.isEmpty else { throw ConfigError("calibration: no room mics") }
            if step != .flattenEarly { guard !micRooms.isEmpty else { throw ConfigError("calibration: the room mics send to no room") } }
            let early: Float = step == .flattenLate ? 0 : 1
            let late: Float = step == .flattenEarly ? 0 : 1
            return mics.map { m in
                MeasureJob(label: "mic \(m.label)", play: .input(m.input - 1), record: micInputs,
                           mute: everyone.filter { $0 != m.input - 1 }, early: early, late: late, quiet: false,
                           tailSeconds: step == .flattenEarly ? 0.6 : tailSeconds)
            }
        }
    }

    /// A job that plays pink noise into one mic's Late bus for `seconds` (for trimming the room's
    /// speakers by ear, as Ambiance's room levels step does).
    public func listenJob(mic: Source, seconds: Double) -> MeasureJob {
        MeasureJob(label: "noise into \(mic.label)'s Late bus", play: .input(mic.input - 1), record: [],
                   mute: Array(0..<config.inputs).filter { $0 != mic.input - 1 }, early: 0, late: 1, quiet: false,
                   tailSeconds: 0, noise: true)
    }

    // MARK: - What the steps find

    /// A step's report and the commands that carry out what it found.
    public func finish(_ step: CalibrationStep, measured: [MeasuredJob], memory: inout CalibrationMemory,
                       options: CalibrationOptions = CalibrationOptions()) throws -> (CalibrationReport, [Command]) {
        switch step {
        case .preset: return presetStep()
        case .room: return try roomStep(measured)
        case .transfer: return try transferStep(measured)
        case .flattenEarly, .flattenLate: return try flattenStep(step, measured, memory: &memory)
        case .balance: return try balanceStep(memory)
        case .feedback: return try feedbackStep(measured, memory: &memory)
        case .verify: return try verifyStep(measured, memory: &memory)
        case .finish:
            var c = calibration
            c.locked = true
            return (CalibrationReport(step: .finish, lines: ["Calibration locked."]), [.setCalibration(calibration: c)])
        }
    }

    /// The commands that start the calibration again: unlock, the room mics' buses off and their
    /// Early crosspoints unmuted, then no calibration. The rooms keep their settings.
    public static func resetCommands(_ state: ShowState) -> [Command] {
        var commands: [Command] = []
        if var c = state.show.calibration, c.locked {
            c.locked = false
            commands.append(.setCalibration(calibration: c))
        }
        for m in state.show.sources where m.roomMic {
            var s = m
            s.buses = nil
            for k in s.early.indices { s.early[k].mute = false }
            if s != m { commands.append(.setSource(source: s)) }
        }
        if state.show.calibration != nil { commands.append(.setCalibration(calibration: nil)) }
        return commands
    }

    /// A bus heard below this (dB, through the whole loop) reaches no mic.
    static let silentDB = -100.0

    /// The mic gain the Preset step starts from.
    public static let presetMicGainDB = -12.0

    private func presetStep() -> (CalibrationReport, [Command]) {
        var commands: [Command] = []
        var lines: [String] = []
        for r in micRooms {
            var room = r
            room.levelDB = 0
            room.predelayMS = 0
            room.late.onsetAuto = false
            room.late.onsetMS = 15
            room.late.hpfHz = 0
            room.late.lpfHz = 0
            room.cluster = ClusterSettings(gainDB: -6, volumeM3: nil, diffusion: 0)
            room.mute = false
            if let rt = calibration.passiveRT { room.decayS = max(0.1, rt); room.lowDecay = 1; room.highDecay = 1 }
            commands.append(.setRoom(room: room))
            lines.append("Room \(r.label): Late 0 dB, pre-delay 0, onset 15 ms, filters off, Cluster -6 dB at 0% diffusion"
                         + (calibration.passiveRT.map { String(format: ", decay %.2f s (the room's own)", $0) } ?? ", decay as it was (measure the room first to match it)"))
        }
        if state.show.earlyMute == true { commands.append(.setEarlyMute(mute: false)); lines.append("Early Matrix unmuted.") }
        // The preset raises the tail to 0 dB and adds the Cluster, so the loop would get louder: the
        // mics start well down, and the Feedback step sets their real gain.
        if !micRooms.isEmpty, calibration.micGainDB > Calibrator.presetMicGainDB {
            var c = calibration
            c.micGainDB = Calibrator.presetMicGainDB
            commands.append(.setCalibration(calibration: c))
            lines.append(String(format: "Mic gain %+.0f dB until the Feedback step sets it, so the loop stays well under instability meanwhile.", Calibrator.presetMicGainDB))
        }
        if lines.isEmpty { lines = ["No room mics send to a room."] }
        return (CalibrationReport(step: .preset, lines: lines), commands)
    }

    // MARK: Room

    private func roomStep(_ measured: [MeasuredJob]) throws -> (CalibrationReport, [Command]) {
        guard let m = measured.first else { throw ConfigError("calibration: nothing was measured") }
        var rts: [Double] = []
        var lines: [String] = []
        for (input, ir) in m.responses.sorted(by: { $0.key < $1.key }) {
            if let rt = Acoustics.reverberationTime(ir, sampleRate: sampleRate, band: 500) {
                rts.append(rt)
                lines.append(String(format: "Input %d: RT %.2f s at 500 Hz", input + 1, rt))
            } else {
                lines.append("Input \(input + 1): too little decay to read")
            }
        }
        guard !rts.isEmpty else { throw ConfigError("calibration: no measurement mic heard the sweep (check the stage speaker and the level)") }
        let rt = rts.reduce(0, +) / Double(rts.count)
        lines.insert(String(format: "The room's own reverberation time: %.2f s at 500 Hz (mean of %d mic(s)).", rt, rts.count), at: 0)
        var c = calibration
        c.passiveRT = (rt * 100).rounded() / 100
        return (CalibrationReport(step: .room, lines: lines), [.setCalibration(calibration: c)])
    }

    // MARK: Transfer

    private func transferStep(_ measured: [MeasuredJob]) throws -> (CalibrationReport, [Command]) {
        let micList = mics
        let speakers = transferSpeakers
        var drr = [[Double]](repeating: [Double](repeating: -99, count: micList.count), count: speakers.count)
        var level = drr
        for m in measured {
            guard case .output(let o) = m.job.play, let si = speakers.firstIndex(where: { $0.output == o + 1 }) else { continue }
            for (mi, mic) in micList.enumerated() {
                guard let ir = m.responses[mic.input - 1] else { continue }
                let d = Acoustics.directToReverberant(ir, sampleRate: sampleRate)
                drr[si][mi] = d.drrDB
                level[si][mi] = d.levelDB
            }
        }
        var commands: [Command] = []
        var lines: [String] = []
        var muted = 0
        var kept: [String] = []
        for (mi, mic) in micList.enumerated() {
            var s = mic
            var changed = false
            // Its live crosspoints, the most closely coupled first.
            let live = s.early.indices.filter { !s.early[$0].mute }.compactMap { k -> (Int, Double)? in
                guard let si = speakers.firstIndex(where: { $0.id == s.early[k].speaker }) else { return nil }
                return (k, drr[si][mi])
            }.sorted { $0.1 > $1.1 }
            // The guide mutes every one above -3 dB; a mic that would lose them all keeps its two least
            // coupled, so its Early path still plays (the Design tab says where to move it).
            let over = live.filter { $0.1 > -3 }
            let toMute = over.count == live.count ? Array(over.dropLast(min(2, over.count))) : over
            for (k, d) in toMute {
                s.early[k].mute = true
                changed = true
                muted += 1
                let sp = state.speaker(s.early[k].speaker)
                lines.append(String(format: "Muted %@ → %@ (DRR %+.1f dB)", mic.label, sp?.label ?? "?", d))
            }
            if over.count == live.count, !over.isEmpty { kept.append(mic.label) }
            if changed { commands.append(.setSource(source: s)) }
        }
        if !kept.isEmpty {
            lines.append("Every Early crosspoint of \(kept.joined(separator: ", ")) is closely coupled; each keeps its two least coupled so its Early path still plays. The mics sit inside the critical distance of those speakers: see the Design tab.")
        }
        let close = speakers.indices.flatMap { si in micList.indices.filter { drr[si][$0] > -3 } }.count
        lines.insert("\(close) speaker-to-mic pair(s) are coupled closely (DRR above -3 dB); \(muted) Early crosspoint(s) muted.", at: 0)
        let table = CalibrationTable(title: "Direct-to-reverberant ratio", rows: speakers.map(\.label), columns: micList.map(\.label),
                                     values: drr, unit: "dB")
        let levels = CalibrationTable(title: "Level", rows: speakers.map(\.label), columns: micList.map(\.label), values: level, unit: "dB")
        return (CalibrationReport(step: .transfer, lines: lines, tables: [table, levels]), commands)
    }

    // MARK: Flatten

    /// A mic's bus response (its gain, EQ and the shared parts) at a frequency.
    func busResponse(_ mic: Source, late: Bool, at hz: Double, calibration cal: Calibration? = nil) -> Complex {
        let config = MicBusesConfig(mic.buses ?? MicBuses(), calibration: cal ?? state.show.calibration)
        return Calibrator.response(late ? config.lateEQ : config.earlyEQ, gainDB: late ? config.lateDB : config.earlyDB,
                                   at: hz, sampleRate: sampleRate)
    }

    static func response(_ bands: [EQBand], gainDB: Double, at hz: Double, sampleRate: Double) -> Complex {
        var h = Complex(pow(10, gainDB / 20))
        for b in bands {
            let r = Biquad(b, sampleRate: sampleRate).response(at: hz, sampleRate: sampleRate)
            h = h * Complex(r.re, r.im)
        }
        return h
    }

    static func responseDB(_ bands: [EQBand], at hz: Double, sampleRate: Double) -> Double {
        bands.reduce(0) { $0 + Biquad($1, sampleRate: sampleRate).responseDB(at: hz, sampleRate: sampleRate) }
    }

    /// The recordings as a mic-by-mic matrix over lowHz to highHz, with the source's bus (late or
    /// early, or `divide` none) divided out, or scaled by `scale`.
    func matrix(_ measured: [MeasuredJob], divide: Bool?, lowHz: Double = 20, highHz: Double = 8000) throws -> MicMatrix {
        let micList = mics
        let n = micList.count
        let irFrames = measured.compactMap { $0.responses.values.first?.count }.max() ?? 0
        guard irFrames > 0 else { throw ConfigError("calibration: nothing was measured") }
        var fft = 1
        while fft < irFrames { fft <<= 1 }
        let binHz = sampleRate / Double(fft)
        let first = max(1, Int((lowHz / binHz).rounded(.down))), last = min(fft / 2, Int((highHz / binHz).rounded(.up)))
        let count = last - first + 1
        var values = [[Float]](repeating: [Float](repeating: 0, count: 2 * count), count: n * n)
        for m in measured {
            guard case .input(let inp) = m.job.play, let s = micList.firstIndex(where: { $0.input - 1 == inp }) else { continue }
            // The source's bus, to divide out.
            var bus: [Complex] = []
            if let late = divide {
                bus = (0..<count).map { busResponse(micList[s], late: late, at: Double(first + $0) * binHz) }
            }
            for (r, mic) in micList.enumerated() {
                guard var ir = m.responses[mic.input - 1] else { continue }
                if ir.count < fft { ir += [Float](repeating: 0, count: fft - ir.count) }
                let spec = ResponseSpectrum(ir: ir, sampleRate: sampleRate)
                var v = [Float](repeating: 0, count: 2 * count)
                for k in 0..<count {
                    var h = spec.bins[first + k]
                    if !bus.isEmpty { h = h / bus[k] }
                    v[2 * k] = Float(h.re)
                    v[2 * k + 1] = Float(h.im)
                }
                values[r * n + s] = v
            }
        }
        return MicMatrix(inputs: micList.map { $0.input - 1 }, binHz: binHz, firstBin: first, binCount: count, values: values)
    }

    /// The flattening target: flat below the knee, falling `slope` dB per octave above it.
    static func targetShape(_ hz: Double, knee: Double = 500, slope: Double = -2) -> Double {
        hz <= knee ? 0 : slope * log2(hz / knee)
    }

    private func flattenStep(_ step: CalibrationStep, _ measured: [MeasuredJob], memory: inout CalibrationMemory)
        throws -> (CalibrationReport, [Command]) {
        let late = step == .flattenLate
        let micList = mics
        let n = micList.count
        let bare = try matrix(measured, divide: late)
        if late { memory.late = bare } else { memory.early = bare }
        let grid = CalibrationGrid.frequencies.filter { $0 >= 60 && $0 <= 6000 }
        // Each receiver's curves from every source, 1/12-octave smoothed, the loudest at each point.
        // First the levels: each source's own (diagonal) response, evened out to the quietest.
        func bandLevel(_ p: [Double]) -> Double { powerDB(p.reduce(0, +) / Double(max(1, p.count))) }
        let diag = (0..<n).map { bandLevel(bare.smoothedPower($0, $0, at: grid, fraction: 12)) }
        // Each mic's own response (its bus into itself, the diagonal), before any EQ: what the guide
        // flattens. What it hears of the other mics' buses is the Feedback step's to handle (and is
        // reported below when it is louder than its own).
        // Fitted at 1/3 octave: finer than that, a mic's response is the room's ripple at that one
        // spot, which EQ can't correct for the whole room.
        let flat = (0..<n).map { r in
            PEQFit.smooth(bare.smoothedPower(r, r, at: grid, fraction: 12).map(powerDB), frequencies: grid, fraction: 3)
        }
        let heard = diag.indices.filter { diag[$0] > Calibrator.silentDB }
        guard !heard.isEmpty else {
            throw ConfigError(late ? "calibration: no mic's Late bus reaches the mics; check the room mics send to a room that plays on speakers"
                                   : "calibration: no mic's Early bus reaches the mics; check the Early Matrix has live crosspoints (Fill from geometry)")
        }
        let quietest = heard.min { diag[$0] < diag[$1] }!
        let shape = grid.map { Calibrator.targetShape($0) }
        // The EQ shapes, the gain sets the level: each receiver's target is the shape at its own
        // median level, so the bands only take out its colour.
        func median(_ x: [Double]) -> Double { x.sorted()[x.count / 2] }
        let targets = (0..<n).map { r in shape.map { $0 + median(zip(flat[r], shape).map { $0 - $1 }) } }
        let offset = targets[quietest][0] - shape[0]
        // Each receiver's 4 bands, fitted to its envelope.
        var eqs: [[EQBand]] = []
        var ptm: [(Double, Double)] = []
        for r in 0..<n {
            let bands = PEQFit.fit(curve: flat[r], target: targets[r], frequencies: grid, bands: MicBus.maxBands, maxBoost: 6,
                                   maxCut: 15, sampleRate: sampleRate, maxQ: 4)
            eqs.append(bands)
            let after = zip(flat[r], grid).map { $0 + Calibrator.responseDB(bands, at: $1, sampleRate: sampleRate) }
            ptm.append((PEQFit.peakToMean(zip(flat[r], targets[r]).map { $0 - $1 }), PEQFit.peakToMean(zip(after, targets[r]).map { $0 - $1 })))
        }
        // With the new EQ, the levels: every source's diagonal brought to the quietest (cuts only).
        let levels = (0..<n).map { s -> Double in
            let p = bare.smoothedPower(s, s, at: grid, fraction: 12) { f in pow(10, Calibrator.responseDB(eqs[s], at: f, sampleRate: sampleRate) / 10) }
            return bandLevel(p)
        }
        let floor = levels.filter { $0 > Calibrator.silentDB }.min() ?? 0
        var commands: [Command] = []
        var lines = [String(format: "Diagonal levels spread over %.1f dB before (the aim is under 3); each %@ bus is trimmed to the quietest.",
                            (diag.max() ?? 0) - (diag.min() ?? 0), late ? "Late" : "Early")]
        let rows = micList.map(\.label)
        var curves: [CalibrationCurve] = []
        let display = CalibrationReport.displayFrequencies.filter { $0 >= 60 && $0 <= 6000 }
        for (r, mic) in micList.enumerated() {
            guard levels[r] > Calibrator.silentDB else {
                lines.append(String(format: "%@: its %@ bus reaches no mic (%.0f dB), left as it was. %@", mic.label, late ? "Late" : "Early", levels[r],
                                    late ? "Check it sends to a room." : "Check its Early Matrix has live crosspoints."))
                continue
            }
            var s = mic
            var b = s.buses ?? MicBuses()
            var bus = late ? b.late : b.early
            bus.gainDB = min(12, max(-40, ((floor - levels[r]) * 10).rounded() / 10))
            bus.eq = eqs[r]
            if late { b.late = bus } else { b.early = bus }
            s.buses = b
            commands.append(.setSource(source: s))
            lines.append(String(format: "%@: %+.1f dB, %d band(s), peak-to-mean %.1f → %.1f dB", mic.label, bus.gainDB, eqs[r].count,
                                ptm[r].0, ptm[r].1))
            let before = display.map { f in Calibrator.interpolate(f, grid, flat[r]) }
            let after = display.map { f in
                Calibrator.interpolate(f, grid, flat[r]) + Calibrator.responseDB(eqs[r], at: f, sampleRate: sampleRate) + bus.gainDB
            }
            curves.append(CalibrationCurve(name: "\(mic.label) before", db: before))
            curves.append(CalibrationCurve(name: "\(mic.label) after", db: after))
        }
        curves.append(CalibrationCurve(name: "Target", db: display.map { Calibrator.targetShape($0) + offset }))
        // A mic that hears another mic's bus much louder than its own: flattening can't fix that.
        for r in 0..<n {
            let own = bandLevel(bare.smoothedPower(r, r, at: grid, fraction: 12))
            for src in 0..<n where src != r {
                let other = bandLevel(bare.smoothedPower(r, src, at: grid, fraction: 12))
                if other > own + 6 {
                    lines.append(String(format: "%@ hears %@'s %@ bus %.0f dB louder than its own: their speakers overlap, so the loop there runs mostly between the two mics.%@",
                                        micList[r].label, micList[src].label, late ? "Late" : "Early", other - own,
                                        late ? "" : " Give each mic its own speakers in the Early Matrix, or move the mics apart (Design tab)."))
                }
            }
        }
        let levelTable = CalibrationTable(title: "Level, receiver by source (60 Hz to 6 kHz)", rows: rows, columns: rows,
                                          values: (0..<n).map { r in (0..<n).map { s in bandLevel(bare.smoothedPower(r, s, at: grid, fraction: 12)) } },
                                          unit: "dB")
        return (CalibrationReport(step: step, lines: lines, frequencies: display, curves: curves, tables: [levelTable]), commands)
    }

    static func interpolate(_ f: Double, _ xs: [Double], _ ys: [Double]) -> Double {
        guard let i = xs.firstIndex(where: { $0 >= f }) else { return ys.last ?? 0 }
        if i == 0 { return ys[0] }
        let t = log(f / xs[i - 1]) / log(xs[i] / xs[i - 1])
        return ys[i - 1] + (ys[i] - ys[i - 1]) * t
    }

    // MARK: Balance

    private func balanceStep(_ memory: CalibrationMemory) throws -> (CalibrationReport, [Command]) {
        guard let e = memory.early, let l = memory.late else {
            throw ConfigError("calibration: run Flatten Early and Flatten Late first (the engine keeps their measurements while it runs)")
        }
        let micList = mics
        let grid = CalibrationGrid.frequencies.filter { $0 >= 60 && $0 <= 6000 }
        /// The mean diagonal level through each mic's bus as it is now, over the mics that are heard.
        func mean(_ m: MicMatrix, late: Bool) -> Double? {
            let levels = (0..<min(m.count, micList.count)).map { s -> Double in
                let p = m.smoothedPower(s, s, at: grid, fraction: 12) { f in self.busResponse(micList[s], late: late, at: f).norm }
                return powerDB(p.reduce(0, +) / Double(p.count))
            }.filter { $0 > Calibrator.silentDB }
            return levels.isEmpty ? nil : levels.reduce(0, +) / Double(levels.count)
        }
        guard let early = mean(e, late: false), let late = mean(l, late: true) else {
            return (CalibrationReport(step: .balance, lines: ["The Early or the Late bus reaches no mic, so there is nothing to balance; the buses are left as they are."]), [])
        }
        let gap = min(24, max(-24, early - late))
        var commands: [Command] = []
        for mic in micList {
            var s = mic
            var b = s.buses ?? MicBuses()
            if gap > 0 { b.early.gainDB -= gap } else { b.late.gainDB += gap }
            b.early.gainDB = min(12, max(-40, (b.early.gainDB * 10).rounded() / 10))
            b.late.gainDB = min(12, max(-40, (b.late.gainDB * 10).rounded() / 10))
            s.buses = b
            commands.append(.setSource(source: s))
        }
        let line = String(format: "Early is %.1f dB %@ than Late: %@ buses down %.1f dB.", abs(gap), gap > 0 ? "louder" : "quieter",
                          gap > 0 ? "Early" : "Late", abs(gap))
        return (CalibrationReport(step: .balance, lines: [line]), commands)
    }

    // MARK: Feedback

    /// The loop's largest eigenvalue magnitude per bin of a matrix (with the shared EQ and gain, or
    /// with them divided out), as linear magnitudes.
    static func spectralRadius(_ m: MicMatrix, scale: (Double) -> Complex = { _ in .one }) -> [Double] {
        let n = m.count
        var v = [Complex](repeating: Complex(1 / Double(max(1, n)).squareRoot()), count: n)
        var out = [Double](repeating: 0, count: m.binCount)
        for b in 0..<m.binCount {
            let k = scale(m.frequency(b))
            var a = [Complex](repeating: .zero, count: n * n)
            for r in 0..<n { for s in 0..<n { a[r * n + s] = m.value(r, s, b) * k } }
            // Power iteration, warm-started from the last bin's vector.
            var lambda = 0.0
            for _ in 0..<(b == 0 ? 60 : 12) {
                var w = [Complex](repeating: .zero, count: n)
                for r in 0..<n { var sum = Complex.zero; for s in 0..<n { sum = sum + a[r * n + s] * v[s] }; w[r] = sum }
                let norm = w.reduce(0) { $0 + $1.norm }.squareRoot()
                guard norm > 1e-30 else { lambda = 0; break }
                lambda = norm
                v = w.map { $0 * (1 / norm) }
            }
            out[b] = lambda
        }
        return out
    }

    /// The loop's curve (dB) 1/6-octave smoothed on `grid`, from per-bin magnitudes.
    static func smoothed(_ radius: [Double], _ m: MicMatrix, grid: [Double], fraction: Double) -> [Double] {
        grid.map { f in
            let lo = f * pow(2, -0.5 / fraction), hi = f * pow(2, 0.5 / fraction)
            let a = max(0, Int((lo / m.binHz).rounded(.down)) - m.firstBin)
            let b = min(m.binCount - 1, max(a, Int((hi / m.binHz).rounded(.up)) - m.firstBin))
            guard a < m.binCount else { return -200 }
            var sum = 0.0
            for k in a...b { sum += radius[k] * radius[k] }
            return powerDB(sum / Double(b - a + 1))
        }
    }

    private func feedbackStep(_ measured: [MeasuredJob], memory: inout CalibrationMemory) throws -> (CalibrationReport, [Command]) {
        let cal = calibration
        // The loop as measured, with the shared feedback EQ and mic gain divided out.
        let m = try matrix(measured, divide: nil, lowHz: 40, highHz: 6000)
        memory.loop = m
        let fs = sampleRate
        let raw = Calibrator.spectralRadius(m) { f in
            Complex.one / Calibrator.response(cal.feedbackEQ, gainDB: cal.micGainDB, at: f, sampleRate: fs)
        }
        let grid = CalibrationGrid.frequencies.filter { $0 >= 60 && $0 <= 4000 }
        let curve = Calibrator.smoothed(raw, m, grid: grid, fraction: 6)
        // The target: the level of a prominent peak; the one whose fit leaves the flattest curve.
        let peaks = PEQFit.peaks(curve, prominence: 3).map { curve[$0] }.sorted(by: >).prefix(12)
        var best: (bands: [EQBand], ptm: Double, target: Double)?
        for t in peaks.isEmpty ? [curve.max() ?? 0] : Array(peaks) {
            let target = [Double](repeating: t, count: grid.count)
            let bands = PEQFit.fit(curve: curve, target: target, frequencies: grid, bands: Calibration.feedbackBands, maxBoost: 0,
                                   maxCut: 18, sampleRate: fs, minQ: 1, maxQ: 16)
            let after = zip(curve, grid).map { $0 + Calibrator.responseDB(bands, at: $1, sampleRate: fs) }
            let ptm = PEQFit.peakToMean(after)
            if best == nil || ptm < best!.ptm - 0.05 { best = (bands, ptm, t) }
        }
        let chosen = best?.bands ?? []
        // The margin with the new EQ at every bin (not smoothed: the narrowest peak is what rings),
        // and the gain that puts it 3 dB under instability.
        var worst = -200.0, worstHz = 0.0
        for b in 0..<m.binCount {
            let f = m.frequency(b)
            guard f >= 50, f <= 6000 else { continue }
            let db = 20 * log10(max(raw[b], 1e-12)) + Calibrator.responseDB(chosen, at: f, sampleRate: fs)
            if db > worst { worst = db; worstHz = f }
        }
        let gain = min(24, max(-40, ((-3 - worst) * 10).rounded() / 10))
        var c = cal
        c.feedbackEQ = chosen
        c.micGainDB = gain
        c.marginDB = 3
        var lines = [String(format: "Peak-to-mean %.1f → %.1f dB with %d band(s) (the aim is under 6).", PEQFit.peakToMean(curve),
                            best?.ptm ?? 0, chosen.count),
                     String(format: "Loudest loop peak %.0f Hz; mic gain set to %+.1f dB so the loop sits 3 dB under instability.", worstHz, gain)]
        if cal.locked { lines.append("The calibration is locked: unlock it to apply this.") }
        let display = CalibrationReport.displayFrequencies.filter { $0 >= 60 && $0 <= 4000 }
        let before = display.map { Calibrator.interpolate($0, grid, curve) + gain }
        let after = display.map { Calibrator.interpolate($0, grid, curve) + Calibrator.responseDB(chosen, at: $0, sampleRate: fs) + gain }
        let curves = [CalibrationCurve(name: "Loop before EQ", db: before), CalibrationCurve(name: "Loop with EQ", db: after),
                      CalibrationCurve(name: "Instability", db: display.map { _ in 0 })]
        return (CalibrationReport(step: .feedback, lines: lines, frequencies: display, curves: curves), cal.locked ? [] : [.setCalibration(calibration: c)])
    }

    private func verifyStep(_ measured: [MeasuredJob], memory: inout CalibrationMemory) throws -> (CalibrationReport, [Command]) {
        let m = try matrix(measured, divide: nil, lowHz: 40, highHz: 6000)
        memory.loop = m
        let radius = Calibrator.spectralRadius(m)
        var worst = -200.0, worstHz = 0.0
        for b in 0..<m.binCount {
            let f = m.frequency(b)
            guard f >= 50, f <= 6000 else { continue }
            let db = 20 * log10(max(radius[b], 1e-12))
            if db > worst { worst = db; worstHz = f }
        }
        let margin = ((-worst) * 10).rounded() / 10
        let grid = CalibrationGrid.frequencies.filter { $0 >= 60 && $0 <= 4000 }
        let curve = Calibrator.smoothed(radius, m, grid: grid, fraction: 6)
        let display = CalibrationReport.displayFrequencies.filter { $0 >= 60 && $0 <= 4000 }
        var c = calibration
        c.marginDB = margin
        let verdict = margin >= 2.5 ? "safe" : margin > 0 ? "close: lower the mic gain" : "UNSTABLE: lower the mic gain now"
        let lines = [String(format: "The loop's margin is %.1f dB (the aim is 3): %@. Loudest peak at %.0f Hz.", margin, verdict, worstHz),
                     String(format: "Peak-to-mean %.1f dB.", PEQFit.peakToMean(curve))]
        let curves = [CalibrationCurve(name: "Loop", db: display.map { Calibrator.interpolate($0, grid, curve) }),
                      CalibrationCurve(name: "Instability", db: display.map { _ in 0 })]
        return (CalibrationReport(step: .verify, lines: lines, frequencies: display, curves: curves), [.setCalibration(calibration: c)])
    }
}

// MARK: - Fitting parametric EQ

public enum PEQFit {
    /// Peak-to-mean of a curve in dB: its highest point above its mean.
    public static func peakToMean(_ db: [Double]) -> Double {
        guard !db.isEmpty else { return 0 }
        return (db.max() ?? 0) - db.reduce(0, +) / Double(db.count)
    }

    /// Local maxima standing `prominence` dB above the lower of the troughs either side.
    public static func peaks(_ db: [Double], prominence: Double) -> [Int] {
        var result: [Int] = []
        guard db.count > 2 else { return result }
        for i in 1..<(db.count - 1) where db[i] >= db[i - 1] && db[i] > db[i + 1] {
            var left = db[i], right = db[i]
            var j = i - 1
            while j >= 0 && db[j] <= db[i] { left = min(left, db[j]); j -= 1 }
            j = i + 1
            while j < db.count && db[j] <= db[i] { right = min(right, db[j]); j += 1 }
            if db[i] - max(left, right) >= prominence { result.append(i) }
        }
        return result
    }

    /// Up to `bands` peaking bands bringing `curve` to `target` (both dB on `frequencies`): each
    /// placed on the largest difference left, its width where the difference halves, then every
    /// gain refined together. Cuts down to -maxCut, boosts up to maxBoost (0: cuts only).
    public static func fit(curve: [Double], target: [Double], frequencies f: [Double], bands: Int, maxBoost: Double, maxCut: Double,
                           sampleRate: Double, minQ: Double = 0.5, maxQ: Double = 12) -> [EQBand] {
        var eq: [EQBand] = []
        let n = f.count
        guard n > 2 else { return eq }
        func residual() -> [Double] {
            (0..<n).map { k in curve[k] + Calibrator.responseDB(eq, at: f[k], sampleRate: sampleRate) - target[k] }
        }
        for _ in 0..<bands {
            let r = residual()
            guard let hi = r.indices.max(by: { r[$0] < r[$1] }), let lo = r.indices.min(by: { r[$0] < r[$1] }) else { break }
            let cut = r[hi] >= -r[lo] || maxBoost <= 0
            let k = cut ? hi : lo
            let v = r[k]
            if cut ? v < 0.5 : -v < 0.5 { break }
            var a = k, b = k
            while a > 0 && (cut ? r[a - 1] > v / 2 : r[a - 1] < v / 2) { a -= 1 }
            while b < n - 1 && (cut ? r[b + 1] > v / 2 : r[b + 1] < v / 2) { b += 1 }
            let octaves = max(log2(f[b] / f[a]), 1.0 / 24)
            let q = min(maxQ, max(minQ, pow(2, octaves / 2) / (pow(2, octaves) - 1)))
            let gain = min(maxBoost, max(-maxCut, -v))
            eq.append(EQBand(.peak, hz: (f[k] * 10).rounded() / 10, q: (q * 100).rounded() / 100, gainDB: (gain * 10).rounded() / 10))
        }
        // Refine the gains together: each moves by the mean residual over its own width.
        func rms() -> Double { let r = residual(); return (r.map { $0 * $0 }.reduce(0, +) / Double(n)).squareRoot() }
        for _ in 0..<4 {
            for i in eq.indices {
                let r = residual()
                let band = eq[i]
                let bw = 1 / (2 * (band.q ?? 1))
                let lo = band.hz * pow(2, -bw), hi = band.hz * pow(2, bw)
                let inBand = f.indices.filter { f[$0] >= lo && f[$0] <= hi }
                guard !inBand.isEmpty else { continue }
                let mean = inBand.map { r[$0] }.reduce(0, +) / Double(inBand.count)
                eq[i].gainDB = ((min(maxBoost, max(-maxCut, band.gainDB - 0.8 * mean))) * 10).rounded() / 10
            }
        }
        eq = eq.filter { abs($0.gainDB) >= 0.3 }
        // Keep only the bands that bring the curve closer to the target: a band on a single ripple
        // of a reverberant response can make the rest worse.
        var i = eq.count - 1
        while i >= 0 {
            let with = rms()
            let band = eq.remove(at: i)
            if rms() > with - 0.05 { eq.insert(band, at: i) }
            i -= 1
        }
        return eq
    }

    /// A dB curve on log-spaced points smoothed over `fraction` of an octave (power average).
    public static func smooth(_ db: [Double], frequencies f: [Double], fraction: Double) -> [Double] {
        f.indices.map { k in
            let lo = f[k] * pow(2, -0.5 / fraction), hi = f[k] * pow(2, 0.5 / fraction)
            let inBand = f.indices.filter { f[$0] >= lo && f[$0] <= hi }
            let p = inBand.map { pow(10, db[$0] / 10) }.reduce(0, +) / Double(max(1, inBand.count))
            return 10 * log10(max(p, 1e-30))
        }
    }
}

// MARK: - Room acoustics from impulse responses

public enum Acoustics {
    /// The reverberation time from an impulse response in one octave band: Schroeder's backward
    /// integral, fitted from -5 to -25 dB (T20) and taken to 60 dB. None when it decays too little.
    /// The integral starts after the direct sound (5 ms after the loudest peak): with a mic close
    /// to the speaker the direct sound alone would take the curve past -25 dB at once.
    public static func reverberationTime(_ ir: [Float], sampleRate: Double, band hz: Double) -> Double? {
        let filtered = octave(ir, sampleRate: sampleRate, hz: hz)
        guard let peak = filtered.indices.max(by: { abs(filtered[$0]) < abs(filtered[$1]) }) else { return nil }
        let y = Array(filtered[min(filtered.count, peak + Int(0.005 * sampleRate))...])
        guard y.count > Int(0.05 * sampleRate) else { return nil }
        var edc = [Double](repeating: 0, count: y.count)
        var sum = 0.0
        for i in stride(from: y.count - 1, through: 0, by: -1) { sum += y[i] * y[i]; edc[i] = sum }
        guard let total = edc.first, total > 0 else { return nil }
        let db = edc.map { 10 * log10(max($0 / total, 1e-30)) }
        guard let a = db.firstIndex(where: { $0 <= -5 }), let b = db.firstIndex(where: { $0 <= -25 }), b > a + 10 else { return nil }
        // Least squares line from a to b.
        let xs = (a...b).map { Double($0) / sampleRate }, ys = (a...b).map { db[$0] }
        let mx = xs.reduce(0, +) / Double(xs.count), my = ys.reduce(0, +) / Double(ys.count)
        var num = 0.0, den = 0.0
        for i in xs.indices { num += (xs[i] - mx) * (ys[i] - my); den += (xs[i] - mx) * (xs[i] - mx) }
        guard den > 0, num < 0 else { return nil }
        return -60 / (num / den)
    }

    /// An octave band of a signal: two band-passes (RBJ, Q √2) in a row.
    static func octave(_ x: [Float], sampleRate fs: Double, hz: Double) -> [Double] {
        let w = 2 * Double.pi * hz / fs, q = 2.0.squareRoot(), alpha = sin(w) / (2 * q), a0 = 1 + alpha
        let b0 = alpha / a0, b2 = -alpha / a0, a1 = -2 * cos(w) / a0, a2 = (1 - alpha) / a0
        var y = x.map(Double.init)
        for _ in 0..<2 {
            var z1 = 0.0, z2 = 0.0
            for i in y.indices {
                let v = b0 * y[i] + z1
                z1 = -a1 * v + z2
                z2 = b2 * y[i] - a2 * v
                y[i] = v
            }
        }
        return y
    }

    /// The direct sound's energy (the loudest peak, 1 ms before to 2.5 ms after) against the rest
    /// after it, and the response's whole level, in dB.
    public static func directToReverberant(_ ir: [Float], sampleRate: Double) -> (drrDB: Double, levelDB: Double) {
        guard let peak = ir.indices.max(by: { abs(ir[$0]) < abs(ir[$1]) }) else { return (-99, -200) }
        let a = max(0, peak - Int(0.001 * sampleRate)), b = min(ir.count, peak + Int(0.0025 * sampleRate))
        var direct = 0.0, rest = 0.0
        for i in a..<b { direct += Double(ir[i]) * Double(ir[i]) }
        for i in b..<ir.count { rest += Double(ir[i]) * Double(ir[i]) }
        return (powerDB(direct) - powerDB(rest), powerDB(direct + rest))
    }
}
