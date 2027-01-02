import FeralCore
import FeralOffline
import FeralScene
import Foundation
import XCTest

/// Calibration end to end on the virtual venue: the example show with a hall and four room mics,
/// each step measured through the core and its changes applied before the next.
final class CalibrationTests: XCTestCase {
    private var base: EngineConfig!
    private var state: ShowState!

    override func setUpWithError() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = root.appendingPathComponent("examples/stage-test.json")
        base = try EngineConfig.load(from: url)
        base.testSignal = .off
        base.inputs = 6
        base.roomMicMaxSendDB = 0
        base.virtualVenue = VirtualVenueSettings()
        state = try ShowFile.open(for: base, configURL: url).state
        var room = Room(number: 1, name: "Hall").with(.hall)
        room.decayS = 1.5
        _ = try state.apply(.setRoom(room: room))
        let positions = [Position(-8, 8, 6), Position(8, 8, 6), Position(-8, 16, 6), Position(8, 16, 6)]
        for (k, p) in positions.enumerated() {
            var mic = Source(number: 3 + k, name: "Mic \(k + 1)", input: 3 + k, position: p, roomMic: true)
            mic.reverb = SourceReverb(room: room.id, sendDB: -6, early: false)
            _ = try state.apply(.setSource(source: mic))
        }
        // An Early Matrix from geometry, so the Early path plays.
        let fill = EarlyFill()
        for m in state.show.sources.filter(\.roomMic) {
            var s = m
            s.early = state.earlyFromGeometry(mic: m.id, fill: fill)
            _ = try state.apply(.setSource(source: s))
        }
    }

    private let options = CalibrationOptions(levelDB: -20, seconds: 1)

    /// Runs a step on the show as it is now, applies what it finds, and returns its report.
    @discardableResult
    private func run(_ step: CalibrationStep, memory: inout CalibrationMemory) throws -> CalibrationReport {
        let config = state.engineConfig(base: base)
        let calibrator = Calibrator(state: state, config: config)
        var measured: [MeasuredJob] = []
        let jobs = try calibrator.jobs(for: step)
        if !jobs.isEmpty {
            let renderer = try OfflineRenderer(config: config)
            for job in jobs {
                measured.append(try CalibrationRunner.run(job, options: options, core: renderer.core, blockFrames: config.bufferFrames) {
                    renderer.renderSilentBuffer()
                })
            }
        }
        let (report, commands) = try calibrator.finish(step, measured: measured, memory: &memory, options: options)
        for c in commands { _ = try state.apply(c) }
        return report
    }

    func testDeconvolutionRecoversAnImpulseResponse() {
        let fs = 48_000.0
        let sweep = Measurement.sweep(seconds: 0.5, sampleRate: fs, from: 10, to: 24_000)
        let h: [Float] = [0, 0, 0, 0.5, 0, 0, -0.25]
        var y = [Float](repeating: 0, count: sweep.count + 100)
        for (i, x) in sweep.enumerated() { for (k, g) in h.enumerated() where g != 0 { y[i + k] += x * g } }
        let ir = Measurement.deconvolve(y, signal: sweep, frames: 64)
        // Band-limited to the sweep's band, so a little under the true values.
        XCTAssertEqual(ir[3], 0.5, accuracy: 0.06)
        XCTAssertEqual(ir[6], -0.25, accuracy: 0.06)
        XCTAssertEqual(ir[20], 0, accuracy: 0.02)
        XCTAssertEqual(ir.indices.max { abs(ir[$0]) < abs(ir[$1]) }, 3)
    }

    func testThePEQFitFlattensAPeak() {
        let f = CalibrationGrid.frequencies.filter { $0 >= 60 && $0 <= 4000 }
        let curve = f.map { 10 * exp(-pow(log2($0 / 800) * 6, 2)) }
        let bands = PEQFit.fit(curve: curve, target: [Double](repeating: 0, count: f.count), frequencies: f, bands: 2, maxBoost: 0,
                               maxCut: 18, sampleRate: 48_000)
        XCTAssertFalse(bands.isEmpty)
        XCTAssertEqual(bands[0].hz, 800, accuracy: 40)
        let after = zip(curve, f).map { pair -> Double in
            pair.0 + bands.reduce(0.0) { s, b in s + Biquad(b, sampleRate: 48_000).responseDB(at: pair.1, sampleRate: 48_000) }
        }
        XCTAssertLessThan(after.max()!, 3, "a 10 dB peak comes down under 3 dB")
    }

    func testCalibratingTheVirtualVenueLeavesThreeDBOfMargin() throws {
        var memory = CalibrationMemory()
        try run(.preset, memory: &memory)
        let transfer = try run(.transfer, memory: &memory)
        XCTAssertEqual(transfer.tables.first?.rows.count, Calibrator(state: state, config: state.engineConfig(base: base)).transferSpeakers.count)
        let early = try run(.flattenEarly, memory: &memory)
        XCTAssertNotNil(state.show.sources.first(where: \.roomMic)?.buses, "flattening sets the buses")
        XCTAssertFalse(early.curves.isEmpty)
        try run(.flattenLate, memory: &memory)
        try run(.balance, memory: &memory)
        let feedback = try run(.feedback, memory: &memory)
        let cal = try XCTUnwrap(state.show.calibration)
        XCTAssertLessThanOrEqual(cal.feedbackEQ.count, Calibration.feedbackBands)
        XCTAssertNotEqual(cal.micGainDB, 0, "\(feedback.lines)")
        let verify = try run(.verify, memory: &memory)
        let margin = try XCTUnwrap(state.show.calibration?.marginDB)
        XCTAssertEqual(margin, 3, accuracy: 1.5, "\(verify.lines) \(feedback.lines)")
        print("verify:", verify.lines, "feedback:", feedback.lines)
        // And it really is stable: an impulse from the stage dies away.
        let c = state.engineConfig(base: base)
        let n = Int(12 * c.sampleRate)
        var impulse = [Float](repeating: 0, count: n)
        impulse[0] = 1
        let y = try OfflineRenderer(config: c).render(length: n, input: [impulse])
        func energy(_ a: Int, _ b: Int) -> Double { y.reduce(0.0) { s, ch in s + ch[a..<b].reduce(0.0) { $0 + Double($1) * Double($1) } } }
        let w = Int(2 * c.sampleRate)
        XCTAssertLessThan(energy(n - w, n) / energy(0, w), 1e-5)
        try run(.finish, memory: &memory)
        XCTAssertEqual(state.show.calibration?.locked, true)
        // Locked: the buses can't change.
        var mic = try XCTUnwrap(state.show.sources.first(where: \.roomMic))
        mic.buses?.early.gainDB += 3
        XCTAssertThrowsError(try state.apply(.setSource(source: mic)))
    }
}

final class DesignCheckTests: XCTestCase {
    func testCriticalDistanceMatchesTheExampleTheatre() {
        // Design Guide example: 2.9 m at Q = 1 and 5.1 m at Q = 3.
        let v = 2.9 * 2.9 / (0.057 * 0.057) // T = 1 s
        XCTAssertEqual(DesignRules.criticalDistance(q: 1, volume: v, rt: 1), 2.9, accuracy: 0.01)
        XCTAssertEqual(DesignRules.criticalDistance(q: 3, volume: v, rt: 1), 5.0, accuracy: 0.1)
    }

    func testMicsTooCloseAreFlagged() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = root.appendingPathComponent("examples/stage-test.json")
        var base = try EngineConfig.load(from: url)
        base.inputs = 6
        var state = try ShowFile.open(for: base, configURL: url).state
        let room = Room(number: 1, name: "Hall").with(.hall)
        _ = try state.apply(.setRoom(room: room))
        for (k, p) in [Position(0, 10, 6), Position(1, 10, 6)].enumerated() {
            var mic = Source(number: 3 + k, name: "Mic \(k + 1)", input: 3 + k, position: p, roomMic: true)
            mic.reverb = SourceReverb(room: room.id, sendDB: -6, early: false)
            _ = try state.apply(.setSource(source: mic))
        }
        let report = state.designChecks()
        XCTAssertTrue(report.assumedRT)
        XCTAssertEqual(report.checks.first { $0.id == "mic-mic" }?.status, .warn)
        XCTAssertNotEqual(report.worst, .ok)
        let data = try JSONEncoder().encode(report)
        XCTAssertEqual(try JSONDecoder().decode(DesignReport.self, from: data), report)
    }
}

final class CalibrationSessionTests: XCTestCase {
    /// The session the engine drives, run against an offline renderer: it steps through its jobs,
    /// analyses and keeps the report.
    func testTheSessionRunsAStepThroughTheCore() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = root.appendingPathComponent("examples/stage-test.json")
        var base = try EngineConfig.load(from: url)
        base.testSignal = .off
        base.inputs = 6
        base.virtualVenue = VirtualVenueSettings()
        var state = try ShowFile.open(for: base, configURL: url).state
        let room = Room(number: 1, name: "Hall").with(.hall)
        _ = try state.apply(.setRoom(room: room))
        for (k, p) in [Position(-8, 10, 6), Position(8, 10, 6)].enumerated() {
            var mic = Source(number: 3 + k, name: "Mic \(k + 1)", input: 3 + k, position: p, roomMic: true)
            mic.reverb = SourceReverb(room: room.id, sendDB: -6, early: false)
            _ = try state.apply(.setSource(source: mic))
        }
        let config = state.engineConfig(base: base)
        let renderer = try OfflineRenderer(config: config)
        let session = CalibrationSession()
        try session.begin(.transfer, options: CalibrationOptions(levelDB: -20, seconds: 0.5, apply: false), state: state,
                          config: config, core: renderer.core)
        XCTAssertThrowsError(try session.begin(.room, options: CalibrationOptions(), state: state, config: config, core: renderer.core))
        var polls = 0
        while try session.poll(core: renderer.core) == .running, polls < 400_000 { renderer.renderSilentBuffer(); polls += 1 }
        XCTAssertEqual(session.status.phase, .analysing)
        let result = Result { try session.analysis()() }
        let (report, commands, _) = try result.get()
        XCTAssertTrue(commands.isEmpty, "not applied")
        XCTAssertFalse(report.applied)
        session.finish(result)
        XCTAssertEqual(session.status.phase, .idle)
        XCTAssertEqual(session.status.report(.transfer)?.tables.first?.rows.isEmpty, false)
        let data = try JSONEncoder().encode(session.status)
        XCTAssertEqual(try JSONDecoder().decode(CalibrationStatus.self, from: data), session.status)
    }
}

final class BusAndClusterTests: XCTestCase {
    private func setup() throws -> (EngineConfig, ShowState, Room) {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = root.appendingPathComponent("examples/stage-test.json")
        var base = try EngineConfig.load(from: url)
        base.testSignal = .off
        base.testMotion = nil
        base.inputs = 6
        var state = try ShowFile.open(for: base, configURL: url).state
        var room = Room(number: 1, name: "Hall").with(.hall)
        room.predelayMS = 40
        _ = try state.apply(.setRoom(room: room))
        return (base, state, room)
    }

    private func energy(_ y: [[Float]], _ a: Int, _ b: Int, output: Int? = nil) -> Double {
        let chans = output.map { [y[$0]] } ?? y
        return chans.reduce(0.0) { s, ch in s + ch[a..<min(b, ch.count)].reduce(0.0) { $0 + Double($1) * Double($1) } }
    }

    /// The Early bus feeds only the Early Matrix and the Late bus only the tail.
    func testTheBusesSplitEarlyFromLate() throws {
        var (base, state, room) = try setup()
        let speaker = try XCTUnwrap(state.system.speakers.first)
        var mic = Source(number: 3, name: "Mic", input: 3, position: Position(0, 10, 6), roomMic: true)
        mic.reverb = SourceReverb(room: room.id, sendDB: -6, early: false)
        mic.early = [EarlyPath(speaker: speaker.id, gainDB: 0, delayMS: 5)]
        _ = try state.apply(.setSource(source: mic))
        func render(early: Double, late: Double) throws -> [[Float]] {
            var m = try XCTUnwrap(state.show.sources.first(where: \.roomMic))
            m.buses = MicBuses(early: MicBus(gainDB: early), late: MicBus(gainDB: late))
            _ = try state.apply(.setSource(source: m))
            let c = state.engineConfig(base: base)
            let n = Int(c.sampleRate)
            var impulse = [Float](repeating: 0, count: n)
            impulse[0] = 1
            return try OfflineRenderer(config: c).render(length: n, input: [[Float](repeating: 0, count: n), [Float](repeating: 0, count: n), impulse])
        }
        let fs = 48_000
        let both = try render(early: 0, late: 0)
        let noEarly = try render(early: -60, late: 0)
        let noLate = try render(early: 0, late: -60)
        let out = speaker.output - 1
        // The early path lands at 5 ms (plus a buffer); the tail after the 40 ms pre-delay.
        let early = (0, fs * 30 / 1000), tail = (fs * 60 / 1000, fs)
        XCTAssertGreaterThan(energy(both, early.0, early.1, output: out), 100 * energy(noEarly, early.0, early.1, output: out))
        XCTAssertEqual(energy(noEarly, tail.0, tail.1), energy(both, tail.0, tail.1), accuracy: energy(both, tail.0, tail.1) * 0.05)
        XCTAssertGreaterThan(energy(both, tail.0, tail.1), 100 * energy(noLate, tail.0, tail.1))
    }

    /// The Cluster adds a burst of reflections between the early sound and the tail.
    func testTheClusterAddsEnergyBeforeTheTailBuilds() throws {
        var (base, state, room) = try setup()
        base.inputs = 2
        func render(_ cluster: ClusterSettings?) throws -> [[Float]] {
            var r = room
            r.cluster = cluster
            r.late.onsetAuto = false
            r.late.onsetMS = 150
            _ = try state.apply(.setRoom(room: r))
            let src = try XCTUnwrap(state.show.sources.first)
            var s = src
            s.reverb = SourceReverb(room: room.id, sendDB: 0, early: false)
            _ = try state.apply(.setSource(source: s))
            let c = state.engineConfig(base: base)
            let n = Int(0.5 * c.sampleRate)
            var impulse = [Float](repeating: 0, count: n)
            impulse[0] = 1
            return try OfflineRenderer(config: c).render(length: n, input: [impulse])
        }
        let fs = 48_000
        let off = try render(nil), on = try render(ClusterSettings(gainDB: 0, volumeM3: 2000, diffusion: 0.5))
        let window = (fs * 45 / 1000, fs * 120 / 1000)
        XCTAssertGreaterThan(energy(on, window.0, window.1), 1.5 * energy(off, window.0, window.1))
    }
}

final class CalibrationPresetTests: XCTestCase {
    /// The example virtual venue sits close to its limit; the Preset step raises the tail and adds
    /// the Cluster, so it must bring the mics down or the loop feeds back (L's first test).
    func testThePresetKeepsTheExampleVenueStable() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = root.appendingPathComponent("examples/virtual-venue.json")
        var base = try EngineConfig.load(from: url)
        base.testSignal = .off
        base.testMotion = nil
        base.show = root.appendingPathComponent("examples/virtual-venue.feralshow").path
        var state = try ShowFile.open(for: base, configURL: url).state
        var memory = CalibrationMemory()
        let c = Calibrator(state: state, config: state.engineConfig(base: base))
        let (_, commands) = try c.finish(.preset, measured: [], memory: &memory)
        for cmd in commands { _ = try state.apply(cmd) }
        let config = state.engineConfig(base: base)
        let n = Int(10 * config.sampleRate)
        var impulse = [Float](repeating: 0, count: n)
        impulse[0] = 1
        let y = try OfflineRenderer(config: config).render(length: n, input: [impulse])
        func energy(_ a: Int, _ b: Int) -> Double { y.reduce(0.0) { s, ch in s + ch[a..<b].reduce(0.0) { $0 + Double($1) * Double($1) } } }
        let w = Int(1 * config.sampleRate)
        XCTAssertLessThan(energy(n - w, n) / energy(0, w), 1e-4, "the loop still rings 9 s on")
    }
}

extension CalibrationPresetTests {
    func testTheRoomStepReadsTheVirtualHallsDecay() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = root.appendingPathComponent("examples/virtual-venue.json")
        var base = try EngineConfig.load(from: url)
        base.testSignal = .off
        base.testMotion = nil
        base.show = root.appendingPathComponent("examples/virtual-venue.feralshow").path
        let state = try ShowFile.open(for: base, configURL: url).state
        let config = state.engineConfig(base: base)
        let c = Calibrator(state: state, config: config)
        let renderer = try OfflineRenderer(config: config)
        var measured: [MeasuredJob] = []
        for job in try c.jobs(for: .room) {
            measured.append(try CalibrationRunner.run(job, options: CalibrationOptions(levelDB: -30, seconds: 3), core: renderer.core,
                                                      blockFrames: config.bufferFrames) { renderer.renderSilentBuffer() })
        }
        let ir = try XCTUnwrap(measured.first?.responses.values.first)
        let peak = ir.indices.max { abs(ir[$0]) < abs(ir[$1]) }!
        print("DEBUG room ir count", ir.count, "peak at", peak, ir[peak], "venue", config.virtualVenue as Any)
        var memory = CalibrationMemory()
        let (report, _) = try c.finish(.room, measured: measured, memory: &memory)
        print("DEBUG room", report.lines)
        let rt = try XCTUnwrap(report.lines.first)
        XCTAssertTrue(rt.contains("1.1") || rt.contains("1.2") || rt.contains("1.3"), rt)
    }
}

extension CalibrationPresetTests {
    /// The whole calibration on the example virtual venue, as L runs it, then Clear all.
    func testTheExampleVenueCalibratesAndClears() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = root.appendingPathComponent("examples/virtual-venue.json")
        var base = try EngineConfig.load(from: url)
        base.testSignal = .off
        base.testMotion = nil
        base.show = root.appendingPathComponent("examples/virtual-venue.feralshow").path
        var state = try ShowFile.open(for: base, configURL: url).state
        // As L did: the Early Matrix filled from geometry at -6 dB.
        for m in state.show.sources where m.roomMic {
            var s = m
            s.early = state.earlyFromGeometry(mic: m.id)
            _ = try state.apply(.setSource(source: s))
        }
        var memory = CalibrationMemory()
        let options = CalibrationOptions(levelDB: -30, seconds: 1)
        for step in CalibrationStep.allCases where step != .finish {
            let config = state.engineConfig(base: base)
            let c = Calibrator(state: state, config: config)
            var measured: [MeasuredJob] = []
            let jobs = try c.jobs(for: step)
            if !jobs.isEmpty {
                let renderer = try OfflineRenderer(config: config)
                for job in jobs {
                    measured.append(try CalibrationRunner.run(job, options: options, core: renderer.core, blockFrames: config.bufferFrames) {
                        renderer.renderSilentBuffer()
                    })
                }
            }
            let (report, commands) = try c.finish(step, measured: measured, memory: &memory, options: options)
            print("DEBUG", step, report.lines.prefix(3))
            for cmd in commands { _ = try state.apply(cmd) }
        }
        XCTAssertEqual(try XCTUnwrap(state.show.calibration?.marginDB), 3, accuracy: 1.5)
        XCTAssertLessThan(state.engineConfig(base: base).activeAcousticsReport().loopDB ?? 0, 0)
        let config = state.engineConfig(base: base)
        let n = Int(10 * config.sampleRate)
        var impulse = [Float](repeating: 0, count: n)
        impulse[0] = 1
        let y = try OfflineRenderer(config: config).render(length: n, input: [impulse])
        func energy(_ a: Int, _ b: Int) -> Double { y.reduce(0.0) { s, ch in s + ch[a..<b].reduce(0.0) { $0 + Double($1) * Double($1) } } }
        let w = Int(1 * config.sampleRate)
        XCTAssertLessThan(energy(n - w, n) / energy(0, w), 1e-4)
        // Clear all.
        for cmd in Calibrator.resetCommands(state) { _ = try state.apply(cmd) }
        XCTAssertNil(state.show.calibration)
        XCTAssertTrue(state.show.sources.filter(\.roomMic).allSatisfy { $0.buses == nil && $0.early.allSatisfy { !$0.mute } })
    }
}
