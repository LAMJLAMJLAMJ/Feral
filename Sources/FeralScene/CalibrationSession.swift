import Foundation

/// What a client asks the calibration to do.
public enum CalibrationAction: Codable, Equatable {
    /// Measures a step (if it measures) and analyses it; with `options.apply` its changes go into the show.
    case run(step: CalibrationStep, options: CalibrationOptions)
    /// Plays pink noise into a room mic's Late bus for a few seconds (none stops it): to hear each
    /// mic's reverb on its own, as the Ambiance guide's audition does.
    case listen(mic: UUID?, seconds: Double)
    /// Stops the measurement running now; nothing changes.
    case cancel
    /// Asks for the status (answered with a `calibration` event).
    case status
    /// Starts the calibration again from nothing: drops the calibration (its shared EQ, mic gain and
    /// lock), the mics' buses, the Early crosspoints the Transfer step muted and every report.
    case reset
}

/// Where the calibration is, for the app's Active Acoustics window.
public struct CalibrationStatus: Codable, Equatable {
    public enum Phase: String, Codable { case idle, measuring, analysing, listening }
    public var phase: Phase = .idle
    public var step: CalibrationStep?
    /// The job measuring now, and where it is.
    public var job: String?
    public var jobIndex: Int = 0
    public var jobCount: Int = 0
    /// 0 to 1 over the whole step.
    public var progress: Double = 0
    /// The mic being listened to.
    public var listening: UUID?
    /// The last report of each step, in step order.
    public var reports: [CalibrationReport] = []
    /// What went wrong last, if it did.
    public var error: String?

    public init() {}

    public func report(_ step: CalibrationStep) -> CalibrationReport? { reports.first { $0.step == step } }
}

/// Runs calibration measurements through a render core that is playing live (the engine) or
/// offline (tests): `begin`, then `poll` often; when poll says so, run `analysis` (off the audio
/// and control threads if it is slow) and hand its result to `finish`.
public final class CalibrationSession {
    public private(set) var status = CalibrationStatus()
    public private(set) var memory = CalibrationMemory()
    private var calibrator: Calibrator?
    private var options = CalibrationOptions()
    private var jobs: [MeasureJob] = []
    private var measured: [MeasuredJob] = []
    private var current: Measurement?
    private var sampleRate = 48_000.0

    public init() {}

    public var busy: Bool { status.phase != .idle }

    /// Starts a step. Steps that measure nothing are ready to analyse at once.
    public func begin(_ step: CalibrationStep, options: CalibrationOptions, state: ShowState, config: EngineConfig,
                      core: RenderCore) throws {
        guard !busy else { throw ConfigError("calibration: \(status.step?.title ?? "a measurement") is still running; cancel it first") }
        if options.apply, state.show.calibration?.locked == true, step != .verify {
            throw ConfigError("calibration: the calibration is locked; unlock it to run \(step.title) again")
        }
        let c = Calibrator(state: state, config: config)
        jobs = try c.jobs(for: step)
        calibrator = c
        self.options = options
        sampleRate = config.sampleRate
        measured = []
        status.phase = .measuring
        status.step = step
        status.error = nil
        status.listening = nil
        status.jobIndex = 0
        status.jobCount = jobs.count
        status.progress = 0
        try startNext(core: core)
    }

    /// Plays noise into one mic's Late bus (or stops).
    public func listen(mic: UUID?, seconds: Double, state: ShowState, config: EngineConfig, core: RenderCore) throws {
        if status.phase == .listening { cancel(core: core) }
        guard let id = mic else { return }
        guard !busy else { throw ConfigError("calibration: a measurement is running") }
        guard let source = state.show.sources.first(where: { $0.id == id && $0.roomMic }) else {
            throw ConfigError("calibration: no room mic \(id)")
        }
        let c = Calibrator(state: state, config: config)
        let job = c.listenJob(mic: source, seconds: seconds)
        var o = CalibrationOptions()
        o.seconds = min(30, max(1, seconds))
        guard let m = CalibrationRunner.measurement(for: job, options: o, sampleRate: config.sampleRate) else {
            throw ConfigError("calibration: could not make the noise")
        }
        core.start(m)
        current = m
        jobs = [job]
        status.phase = .listening
        status.listening = id
        status.job = job.label
        status.progress = 0
        status.error = nil
    }

    private func startNext(core: RenderCore) throws {
        guard status.jobIndex < jobs.count else {
            current = nil
            status.phase = .analysing
            status.job = nil
            status.progress = 1
            return
        }
        let job = jobs[status.jobIndex]
        guard let m = CalibrationRunner.measurement(for: job, options: options, sampleRate: sampleRate) else {
            throw ConfigError("calibration: could not make the measurement")
        }
        status.job = job.label
        core.start(m)
        current = m
    }

    public enum Poll { case running, analyse, finishedListening }

    /// Moves on when the measurement playing is done. Call it every 50 ms or so.
    public func poll(core: RenderCore) throws -> Poll {
        switch status.phase {
        case .idle: return .running
        case .analysing: return .analyse
        case .listening:
            guard let m = current else { status.phase = .idle; return .finishedListening }
            status.progress = Double(m.progress) / Double(max(1, m.recordFrames))
            guard m.done else { return .running }
            core.stop(m)
            current = nil
            status.phase = .idle
            status.listening = nil
            status.job = nil
            return .finishedListening
        case .measuring:
            guard let m = current else { try startNext(core: core); return status.phase == .analysing ? .analyse : .running }
            let within = Double(m.progress) / Double(max(1, m.recordFrames))
            status.progress = (Double(status.jobIndex) + within) / Double(max(1, jobs.count))
            guard m.done else { return .running }
            guard core.stop(m) else { throw ConfigError("calibration: the audio thread did not let the measurement go") }
            measured.append(CalibrationRunner.responses(jobs[status.jobIndex], m, sampleRate: sampleRate))
            current = nil
            status.jobIndex += 1
            try startNext(core: core)
            return status.phase == .analysing ? .analyse : .running
        }
    }

    /// The analysis of the finished measurements, to run anywhere; hand its result to `finish`.
    public func analysis() -> () throws -> (CalibrationReport, [Command], CalibrationMemory) {
        guard let c = calibrator, let step = status.step else { return { throw ConfigError("calibration: nothing to analyse") } }
        let measured = measured, options = options
        var memory = memory
        return {
            var (report, commands) = try c.finish(step, measured: measured, memory: &memory, options: options)
            report.applied = options.apply && !commands.isEmpty
            if !options.apply { commands = [] }
            return (report, commands, memory)
        }
    }

    /// Keeps the analysis: its report, and its memory for the next steps.
    public func finish(_ result: Result<(CalibrationReport, [Command], CalibrationMemory), Error>) {
        switch result {
        case .success(let (report, _, memory)):
            self.memory = memory
            status.reports.removeAll { $0.step == report.step }
            status.reports.append(report)
            status.reports.sort { CalibrationStep.allCases.firstIndex(of: $0.step)! < CalibrationStep.allCases.firstIndex(of: $1.step)! }
        case .failure(let error):
            status.error = "\(error)"
        }
        measured = []
        jobs = []
        calibrator = nil
        status.phase = .idle
        status.job = nil
    }

    /// Stops whatever is measuring; nothing changes.
    public func cancel(core: RenderCore) {
        if let m = current { core.stop(m) }
        current = nil
        measured = []
        jobs = []
        calibrator = nil
        status.phase = .idle
        status.job = nil
        status.listening = nil
        status.progress = 0
    }

    /// Forgets every report and measurement (see CalibrationAction.reset).
    public func reset(core: RenderCore) {
        cancel(core: core)
        status = CalibrationStatus()
        memory = CalibrationMemory()
    }

    /// Notes a failure (the step stops).
    public func fail(_ error: Error, core: RenderCore) {
        cancel(core: core)
        status.error = "\(error)"
    }
}
