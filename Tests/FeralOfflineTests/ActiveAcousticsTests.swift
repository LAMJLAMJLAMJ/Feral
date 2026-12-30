import FeralCore
import FeralOffline
import FeralScene
import Foundation
import XCTest

/// Room mics and the virtual venue, through the whole renderer: the example show with a hall, a
/// performer on input 1 and four room mics around the audience.
final class ActiveAcousticsTests: XCTestCase {
    private var base: EngineConfig!
    private var opened: ShowFile.Opened!

    override func setUpWithError() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = root.appendingPathComponent("examples/stage-test.json")
        base = try EngineConfig.load(from: url)
        base.testSignal = .off
        base.inputs = 6
        base.virtualVenue = VirtualVenueSettings()
        opened = try ShowFile.open(for: base, configURL: url)
    }

    /// The show with a hall, the sources' sends into it, and four room mics on inputs 3 to 6 sending at `micSendDB`.
    private func config(micSendDB: Double, maxSendDB: Double = -10) throws -> EngineConfig {
        var state = opened.state
        let room = Room(number: 1, name: "Hall").with(.hall)
        _ = try state.apply(.setRoom(room: room))
        let positions = [Position(-8, 8, 4), Position(8, 8, 4), Position(-8, 16, 4), Position(8, 16, 4)]
        for (k, p) in positions.enumerated() {
            var mic = Source(number: 3 + k, name: "Mic \(k + 1)", input: 3 + k, position: p, roomMic: true)
            mic.reverb = SourceReverb(room: room.id, sendDB: micSendDB, early: false)
            _ = try state.apply(.setSource(source: mic))
        }
        var c = state.engineConfig(base: base)
        c.roomMicMaxSendDB = maxSendDB
        return c
    }

    /// Energy of every output in windows of `window` seconds, after an impulse on input 1.
    private func energies(_ c: EngineConfig, seconds: Double, window: Double) throws -> [Double] {
        let n = Int(seconds * c.sampleRate)
        var impulse = [Float](repeating: 0, count: n)
        impulse[0] = 1
        let y = try OfflineRenderer(config: c).render(length: n, input: [impulse])
        let w = Int(window * c.sampleRate)
        return stride(from: 0, to: n - w + 1, by: w).map { start in
            y.reduce(0.0) { sum, ch in sum + ch[start..<start + w].reduce(0.0) { $0 + Double($1) * Double($1) } }
        }
    }

    func testARoomMicIsNeverOnTheSpeakersAndItsSendIsCapped() throws {
        let c = try config(micSendDB: 0)
        let spatial = try SpatialRenderer(config: c)
        let mic = try XCTUnwrap(spatial.sourceIndex(input: 3))
        XCTAssertTrue(spatial.allTaps[mic].isEmpty)
        let rv = try XCTUnwrap(spatial.allReverbs[mic])
        XCTAssertEqual(Double(rv.send), pow(10, -10.0 / 20), accuracy: 1e-4)
        XCTAssertTrue(rv.reflections.isEmpty)
    }

    func testTheVenueSimulatesEveryRoomMic() throws {
        let c = try config(micSendDB: -20)
        let v = try XCTUnwrap(c.virtualVenue).venue(for: c)
        XCTAssertEqual(v.mics.map(\.input), [2, 3, 4, 5])
        XCTAssertEqual(v.mics[0].speakers.count, c.speakers.count)
        XCTAssertEqual(v.mics[0].performers.map(\.channel), [0, 1], "the two show sources are the performers")
        XCTAssertNotNil(v.room)
    }

    func testTheLoopDiesAwayAtTheCap() throws {
        let e = try energies(try config(micSendDB: 0), seconds: 16, window: 2)
        XCTAssertGreaterThan(e[0], 0)
        // Down by more than 60 dB from the first two seconds to the last.
        XCTAssertLessThan(e.last! / e[0], 1e-6, "energies \(e)")
    }

    func testTheMicsMakeItMoreReverberant() throws {
        var off = try config(micSendDB: -90)
        off.roomMicMaxSendDB = -90
        let dry = try energies(off, seconds: 4, window: 1)
        let wet = try energies(try config(micSendDB: 0), seconds: 4, window: 1)
        XCTAssertGreaterThan(wet[1] + wet[2], 2 * (dry[1] + dry[2]), "dry \(dry), with the mics \(wet)")
    }
}

/// The ready-made test: examples/virtual-venue.json with examples/virtual-venue.feralshow.
final class VirtualVenueExampleTests: XCTestCase {
    private func example() throws -> (EngineConfig, ShowState) {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = root.appendingPathComponent("examples/virtual-venue.json")
        var config = try EngineConfig.load(from: url)
        // Installed, the show sits in Shows/ next to engine.json; here it sits beside the example.
        config.show = "virtual-venue.feralshow"
        let opened = try ShowFile.open(for: config, configURL: url)
        XCTAssertTrue(opened.exists)
        XCTAssertTrue(opened.problems.isEmpty, "\(opened.problems)")
        return (config, opened.state)
    }

    func testTheSettingsAndShowLoadTogetherAndTakeANewSource() throws {
        var (config, state) = try example()
        let c = state.engineConfig(base: config)
        try c.validate()
        XCTAssertEqual(c.virtualVenue.map { $0.venue(for: c).mics.count }, 4)
        XCTAssertEqual(state.show.rooms.count, 1)
        // A new source on a free input is accepted, as the app's Add source does.
        _ = try state.apply(.setSource(source: Source(number: 7, input: 7, position: Position(2, 3, 1.6))))
        try state.engineConfig(base: config).validate()
        _ = try SpatialRenderer(config: state.engineConfig(base: config))
    }

    func testTheExampleMicGainIsStableAndAddsReverb() throws {
        let (config, state) = try example()
        func energies(_ s: ShowState) throws -> [Double] {
            let c = s.engineConfig(base: config)
            let n = Int(12 * c.sampleRate)
            var impulse = [Float](repeating: 0, count: n)
            impulse[0] = 1
            let y = try OfflineRenderer(config: c).render(length: n, input: [impulse])
            let w = Int(c.sampleRate)
            return stride(from: 0, to: n - w + 1, by: w).map { start in
                y.reduce(0.0) { sum, ch in sum + ch[start..<start + w].reduce(0.0) { $0 + Double($1) * Double($1) } }
            }
        }
        let wet = try energies(state)
        XCTAssertLessThan(wet.last! / wet[0], 1e-6, "the loop dies away: \(wet)")
        var muted = state
        for s in muted.show.sources where s.roomMic {
            var m = s
            m.mute = true
            _ = try muted.apply(.setSource(source: m))
        }
        let dry = try energies(muted)
        // The unitary rooms add little early on and much more later: about 10 dB at 2-3 s, 17 dB at 3-4 s.
        XCTAssertGreaterThan(wet[3], 10 * dry[3], "the mics lengthen the decay: with \(wet), muted \(dry)")
        // The report sees it as stable, close to the safe limit (micGainDB 10).
        let report = state.engineConfig(base: config).activeAcousticsReport()
        XCTAssertEqual(report.mics.count, 4)
        XCTAssertNotNil(report.loopDB)
        XCTAssertTrue([.ok, .close].contains(report.status), "\(report.summary)")
    }

    /// The estimate errs on the safe side: what it calls unstable may still decay, but what decays
    /// clearly must not be called unstable, and what runs away must be.
    func testTheReportIsConservativeAgainstTheSimulation() throws {
        let (config, state) = try example()
        func run(_ gain: Double) throws -> (ActiveAcousticsReport, [Double]) {
            var b = config
            b.virtualVenue?.micGainDB = gain
            let c = state.engineConfig(base: b)
            let n = Int(16 * c.sampleRate)
            var impulse = [Float](repeating: 0, count: n)
            impulse[0] = 1
            let y = try OfflineRenderer(config: c).render(length: n, input: [impulse])
            let w = Int(4 * c.sampleRate)
            let e = stride(from: 0, to: n - w + 1, by: w).map { start in
                y.reduce(0.0) { sum, ch in sum + ch[start..<start + w].reduce(0.0) { $0 + Double($1) * Double($1) } }
            }
            return (c.activeAcousticsReport(), e)
        }
        let (low, eLow) = try run(4)
        XCTAssertEqual(low.status, .ok, low.summary)
        XCTAssertLessThan(eLow.last! / eLow[0], 1e-6)
        let (high, eHigh) = try run(20)
        XCTAssertEqual(high.status, .unstable, high.summary)
        // The mics clip at +12 dBFS, so a runaway loop holds at that level instead of growing.
        XCTAssertGreaterThan(eHigh.last!, 0.5 * eHigh[0], "at +20 dB the loop does not die away: \(eHigh)")
        XCTAssertGreaterThan(high.loopDB!, low.loopDB! + 15.9)
    }
}
