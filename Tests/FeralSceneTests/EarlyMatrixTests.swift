import FeralScene
import Foundation
import XCTest

/// The Early Matrix (room mic to speaker crosspoints, gain and delay, no reverb), its fill from the
/// geometry, and the loop report.
final class EarlyMatrixTests: XCTestCase {
    /// Eight speakers in a ring of 10 m, a listener in the middle, a room and one room mic at (0, 6).
    private func state() throws -> (ShowState, Source) {
        var speakers: [Speaker] = []
        for k in 0..<8 {
            let a = Double(k) * .pi / 4
            speakers.append(Speaker(number: k + 1, name: "S\(k + 1)", output: k + 1, position: Position(10 * sin(a), 10 * cos(a), 3)))
        }
        var state = ShowState(show: Show(name: "E"), system: SystemLayer(speakers: speakers))
        _ = try state.apply(.setListener(listener: Listener(position: Position(0, 0, 1.6))))
        _ = try state.apply(.setGroup(group: SpeakerGroup(number: 1, name: "Ring", renderer: .vbap, speakers: speakers.map(\.id))))
        let room = Room(number: 1, name: "Hall").with(.hall)
        _ = try state.apply(.setRoom(room: room))
        _ = try state.apply(.setSource(source: Source(number: 1, input: 1, position: Position(0, -5, 1.6))))
        var mic = Source(number: 2, name: "Mic", input: 2, position: Position(0, 6, 4), roomMic: true)
        mic.reverb = SourceReverb(room: room.id, sendDB: -20, early: false)
        _ = try state.apply(.setSource(source: mic))
        return (state, mic)
    }

    func testFillFromGeometryPicksTheNearestFarEnoughSpeakersAndKeepsTheEarlySoundLate() throws {
        let (state, mic) = try state()
        let fill = EarlyFill(levelDB: -6, predelayMS: 15, minDistance: 4, speakers: 3, shadingDB: 0)
        let paths = state.earlyFromGeometry(mic: mic.id, fill: fill)
        XCTAssertEqual(paths.count, 3)
        // Equal gains that add up (in power) to the level.
        let total = 10 * log10(paths.reduce(0) { $0 + pow(10, $1.gainDB / 10) })
        XCTAssertEqual(total, -6, accuracy: 0.05)
        let micPos = mic.position
        for p in paths {
            let sp = try XCTUnwrap(state.system.speakers.first { $0.id == p.speaker })
            XCTAssertGreaterThanOrEqual(sp.position.distance(to: micPos), 4)
            // At the listener (0, 0): the early sound comes at least the pre-delay after the mic heard it.
            let viaSpeaker = sp.position.distance(to: Position(0, 0, 1.6))
            let direct = micPos.distance(to: Position(0, 0, 1.6))
            XCTAssertGreaterThanOrEqual(p.delayMS + viaSpeaker / 343 * 1000 + 0.5, direct / 343 * 1000 + 15)
            XCTAssertLessThanOrEqual(p.delayMS, EarlyPath.maxDelayMS)
        }
    }

    func testTheMatrixPlaysAsDelayedTapsAndMutesWork() throws {
        var (state, mic) = try state()
        let s1 = state.system.speakers[0], s2 = state.system.speakers[1]
        var m = mic
        m.early = [EarlyPath(speaker: s1.id, gainDB: -6, delayMS: 20), EarlyPath(speaker: s2.id, gainDB: -3, delayMS: 30, mute: true)]
        _ = try state.apply(.setSource(source: m))
        let base = EngineConfig()
        var c = state.engineConfig(base: base)
        c.roomMicMaxSendDB = 0
        let r = try SpatialRenderer(config: c)
        let idx = try XCTUnwrap(r.sourceIndex(input: 2))
        let taps = r.allTaps[idx]
        XCTAssertEqual(taps.count, 1, "the muted crosspoint plays nothing")
        XCTAssertEqual(taps[0].output, s1.output - 1)
        XCTAssertEqual(taps[0].group, "Early")
        XCTAssertTrue(taps[0].delayed)
        XCTAssertEqual(Double(taps[0].gain), pow(10, -6.0 / 20), accuracy: 1e-4)
        XCTAssertEqual(taps[0].delay, 0.020, accuracy: 1e-9)

        // Global mute takes the whole matrix off and puts it back.
        let changed = try state.apply(.setEarlyMute(mute: true))
        XCTAssertNotNil(changed)
        XCTAssertEqual(state.show.earlyMute, true)
        XCTAssertTrue(try SpatialRenderer(config: state.engineConfig(base: base)).allTaps[idx].isEmpty)
        _ = try state.apply(.setEarlyMute(mute: false))
        XCTAssertNil(state.show.earlyMute)
        XCTAssertEqual(try SpatialRenderer(config: state.engineConfig(base: base)).allTaps[idx].count, 1)
    }

    func testTheCapOnRoomMicSendsAlsoCapsTheMatrix() throws {
        var (state, mic) = try state()
        var m = mic
        m.early = [EarlyPath(speaker: state.system.speakers[0].id, gainDB: 6, delayMS: 20)]
        _ = try state.apply(.setSource(source: m))
        var c = state.engineConfig(base: EngineConfig())
        c.roomMicMaxSendDB = -10
        let r = try SpatialRenderer(config: c)
        let idx = try XCTUnwrap(r.sourceIndex(input: 2))
        XCTAssertEqual(Double(r.allTaps[idx][0].gain), pow(10, -10.0 / 20), accuracy: 1e-4)
    }

    func testOnlyRoomMicsHaveAMatrixAndEachSpeakerOnce() throws {
        var (state, mic) = try state()
        let sp = state.system.speakers[0].id
        var twice = mic
        twice.early = [EarlyPath(speaker: sp), EarlyPath(speaker: sp)]
        XCTAssertThrowsError(try state.apply(.setSource(source: twice)))
        var far = mic
        far.early = [EarlyPath(speaker: sp, delayMS: 900)]
        XCTAssertThrowsError(try state.apply(.setSource(source: far)))
        var notMic = try XCTUnwrap(state.show.sources.first { !$0.roomMic })
        notMic.early = [EarlyPath(speaker: sp)]
        XCTAssertThrowsError(try state.apply(.setSource(source: notMic)))
    }

    func testTheMatrixIsSavedWithTheShow() throws {
        var (state, mic) = try state()
        var m = mic
        m.early = [EarlyPath(speaker: state.system.speakers[2].id, gainDB: -9.5, delayMS: 12.5, mute: true)]
        _ = try state.apply(.setSource(source: m))
        _ = try state.apply(.setEarlyMute(mute: true))
        let data = try JSONEncoder().encode(state.show)
        let back = try JSONDecoder().decode(Show.self, from: data)
        XCTAssertEqual(back.sources.first { $0.id == mic.id }?.early, m.early)
        XCTAssertEqual(back.earlyMute, true)
        // A source with no matrix writes no key for it.
        let plain = try XCTUnwrap(state.show.sources.first { !$0.roomMic })
        let json = String(decoding: try JSONEncoder().encode(plain), as: UTF8.self)
        XCTAssertFalse(json.contains("\"early\""))
    }

    func testPolettiLimitsAndStatuses() {
        XCTAssertEqual(ActiveAcousticsReport.limitDB(channels: 1), -9.0, accuracy: 1e-9)
        XCTAssertEqual(ActiveAcousticsReport.limitDB(channels: 4), -11.6, accuracy: 1e-9)
        XCTAssertEqual(ActiveAcousticsReport.limitDB(channels: 16), -15.2, accuracy: 1e-9)
        XCTAssertEqual(ActiveAcousticsReport.limitDB(channels: 32), -17.2, accuracy: 1e-9)
        XCTAssertLessThan(ActiveAcousticsReport.limitDB(channels: 6), ActiveAcousticsReport.limitDB(channels: 4))
        XCTAssertEqual(ActiveAcousticsReport.marginDB(channels: 1), 2.5, accuracy: 1e-9)
        XCTAssertEqual(ActiveAcousticsReport.marginDB(channels: 16), 1.2, accuracy: 1e-9)
    }

    func testWithoutAVirtualVenueTheLoopIsUnknownAndWithNoMicsOff() throws {
        let (state, _) = try state()
        var c = state.engineConfig(base: EngineConfig())
        c.virtualVenue = nil
        let r = c.activeAcousticsReport()
        XCTAssertEqual(r.mics.count, 1)
        XCTAssertNil(r.loopDB)
        XCTAssertTrue([.unknown, .off].contains(r.status), r.summary)
        XCTAssertEqual(EngineConfig().activeAcousticsReport().status, .off)
    }

    func testTheStatusCarriesTheReport() throws {
        let (state, _) = try state()
        var c = state.engineConfig(base: EngineConfig())
        c.virtualVenue = VirtualVenueSettings()
        let report = c.activeAcousticsReport()
        XCTAssertNotNil(report.loopDB)
        let data = try JSONEncoder().encode(report)
        XCTAssertEqual(try JSONDecoder().decode(ActiveAcousticsReport.self, from: data), report)
    }

    func testFillShadesFartherSpeakers() throws {
        let (state, mic) = try state()
        let paths = state.earlyFromGeometry(mic: mic.id, fill: EarlyFill(levelDB: -6, speakers: 4, shadingDB: 6))
        XCTAssertEqual(paths.count, 4)
        let total = 10 * log10(paths.reduce(0) { $0 + pow(10, $1.gainDB / 10) })
        XCTAssertEqual(total, -6, accuracy: 0.1, "still adding up to the level")
        let d = paths.map { p in state.system.speakers.first { $0.id == p.speaker }!.position.distance(to: mic.position) }
        // 6 dB per doubling between any two.
        XCTAssertEqual(paths[0].gainDB - paths[3].gainDB, 6 * log2(d[3] / d[0]), accuracy: 0.15)
        XCTAssertGreaterThan(paths[0].gainDB, paths[3].gainDB)
    }
}
