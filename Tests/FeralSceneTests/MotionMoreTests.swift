@testable import FeralScene
import Foundation
import XCTest

/// Triangle, square, wave and swarm; easing; scatter; fade out; mute and solo; copying clips.
final class MotionMoreTests: XCTestCase {
    func show() throws -> (ShowState, [UUID]) {
        var state = ShowState(show: Show(name: "Motion"))
        let a = Source(number: 1, input: 1, position: Position(0, 0, 1.6))
        let b = Source(number: 2, input: 2, position: Position(2, 0, 1.6))
        _ = try state.apply(.setSource(source: a))
        _ = try state.apply(.setSource(source: b))
        return (state, [a.id, b.id])
    }

    func near(_ p: Position, _ q: Position, accuracy: Double = 1e-6, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(p.x, q.x, accuracy: accuracy, file: file, line: line)
        XCTAssertEqual(p.y, q.y, accuracy: accuracy, file: file, line: line)
        XCTAssertEqual(p.z, q.z, accuracy: accuracy, file: file, line: line)
    }

    func testTriangleAndSquareGoRoundTheirCorners() {
        let t = MotionClip(row: 1, shape: .triangle, centre: Position(0, 0, 0), sizeX: 2, sizeY: 2)
        near(t.point(at: 0), Position(0, -1, 0))                          // the stage-side corner
        near(t.point(at: 1.0 / 3), Position(sin(2 * .pi / 3), -cos(2 * .pi / 3), 0))
        let s = MotionClip(row: 1, shape: .square, centre: Position(0, 0, 0), sizeX: 4, sizeY: 4)
        near(s.point(at: 0), Position(0, -2, 0))                          // the middle of the stage side
        near(s.point(at: 1.0 / 8), Position(2, -2, 0))                    // a corner, an eighth of the way round
        near(s.point(at: 3.0 / 8), Position(2, 2, 0))
        near(s.point(at: 1 - 1e-12), Position(0, -2, 0), accuracy: 1e-6)
    }

    func testWaveshaperRunsAcrossWithItsWave() {
        var w = MotionClip(row: 1, shape: .waveshaper, centre: Position(0, 0, 0), sizeX: 10, sizeY: 2, cycles: 2)
        XCTAssertEqual(w.direction, .pingPong)
        w.direction = .forward
        near(w.point(at: 0), Position(-5, 0, 0))
        near(w.point(at: 0.125), Position(-3.75, 1, 0))                   // the top of the first wave
        near(w.point(at: 0.375), Position(-1.25, -1, 0))
        near(w.point(at: 0.625), Position(1.25, 1, 0))
        w.waveform = .saw
        XCTAssertEqual(w.point(at: 0.2).y, 2 * 0.4 - 1, accuracy: 1e-9)
        w.waveform = .square
        XCTAssertEqual(w.point(at: 0.125).y, 1, accuracy: 1e-9)
        for f in stride(from: 0.0, to: 1, by: 0.01) { XCTAssertLessThanOrEqual(abs(w.point(at: f).y), 1 + 1e-9) }
    }

    func testSwarmStaysInItsBoxAndSpreadsItsSources() {
        let c = MotionClip(row: 1, shape: .swarm, centre: Position(0, 0, 2), sizeX: 10, sizeY: 6, sizeZ: 2)
        var apart = 0.0
        for k in 0..<200 {
            let t = Double(k) * 0.05
            let a = c.point(at: t, member: 0), b = c.point(at: t, member: 1)
            for p in [a, b] {
                XCTAssertLessThanOrEqual(abs(p.x), 5 + 1e-9)
                XCTAssertLessThanOrEqual(abs(p.y), 3 + 1e-9)
                XCTAssertLessThanOrEqual(abs(p.z - 2), 1 + 1e-9)
            }
            apart = max(apart, hypot(a.x - b.x, a.y - b.y))
        }
        XCTAssertGreaterThan(apart, 0.5)                                  // each has its own way round
        var tight = c
        tight.swarmSpread = 0
        near(tight.point(at: 0.3, member: 0), tight.point(at: 0.3, member: 5)) // no spread: one point
    }

    func testEasingSlowsTheEndsOfAPass() {
        var l = MotionClip(row: 1, shape: .line, centre: Position(0, 0, 0), sizeX: 2, direction: .forward)
        XCTAssertEqual(l.point(at: 0.25).x, -0.5, accuracy: 1e-9)
        l.easing = .easeInOut
        XCTAssertEqual(l.point(at: 0.25).x, 2 * (0.25 * 0.25 * 2.5) - 1, accuracy: 1e-9)
        XCTAssertEqual(l.point(at: 0.5).x, 0, accuracy: 1e-9)
        l.easing = .easeIn
        XCTAssertLessThan(l.point(at: 0.5).x, 0)
        // Shapes with no way round ignore it.
        var w = MotionClip(row: 1, shape: .wander)
        let before = w.point(at: 0.3)
        w.easing = .easeIn
        near(w.point(at: 0.3), before)
    }

    func testScatterMovesEachSourceOffThePathItsOwnWay() throws {
        var (state, ids) = try show()
        var clip = MotionClip(row: 1, shape: .circle, centre: Position(0, 0, 1.6), sizeX: 10, sizeY: 10, glideSeconds: 0)
        clip.scatter = 0.5
        _ = try state.apply(.setMotionTrack(track: MotionTrack(number: 1, sources: ids, clips: [clip])))
        var player = MotionPlayer()
        _ = try player.perform(MotionAction(.play, track: "1", row: "1"), state: state, clock: 0)
        let r = player.step(state: state, clock: 0, owned: { _ in true })
        XCTAssertEqual(r.updates.count, 2)
        for u in r.updates {
            let p = u.values.position!
            let off = hypot(p.x - clip.point(at: 0).x, p.y - clip.point(at: 0).y)
            XCTAssertLessThanOrEqual(off, 0.5 * 5 + 1e-9)
        }
        XCTAssertNotEqual(r.updates[0].values.position, r.updates[1].values.position)
    }

    func testFadeOutGlidesBackHomeThenLetsGo() throws {
        var (state, ids) = try show()
        let clip = MotionClip(row: 1, shape: .circle, centre: Position(0, 5, 1.6), sizeX: 8, sizeY: 8, length: 10,
                              glideSeconds: 0, fadeOutSeconds: 2)
        let track = MotionTrack(number: 1, sources: [ids[0]], clips: [clip])
        _ = try state.apply(.setMotionTrack(track: track))
        var player = MotionPlayer()
        _ = try player.perform(MotionAction(.play, track: "1", row: "1"), state: state, clock: 0)
        var r = player.step(state: state, clock: 2.5, owned: { _ in true })
        let there = r.updates[0].values.position!
        near(there, clip.point(at: 0.25))
        let stop = try player.perform(MotionAction(.stop, track: "1", row: "1"), state: state, clock: 2.5)
        XCTAssertTrue(stop.released.isEmpty)                               // still motion's while it fades
        XCTAssertEqual(player.status(state: state, clock: 2.5).first?.state, .stopping)
        r = player.step(state: state, clock: 3.5, owned: { _ in true })
        near(r.updates[0].values.position!, Position(there.x / 2, there.y / 2, 1.6), accuracy: 1e-9) // halfway home
        r = player.step(state: state, clock: 4.5, owned: { _ in true })
        near(r.updates[0].values.position!, Position(0, 0, 1.6))           // home
        XCTAssertEqual(r.released, [ids[0]])
        XCTAssertTrue(player.isEmpty)
        // Stop now skips the fade.
        _ = try player.perform(MotionAction(.play, track: "1", row: "1"), state: state, clock: 10)
        _ = player.step(state: state, clock: 11, owned: { _ in true })
        let now = try player.perform(MotionAction(.stop, track: "1", row: "1", now: true), state: state, clock: 11)
        XCTAssertEqual(now.released, [ids[0]])
    }

    func testMuteAndSoloHoldSourcesAndGlideBack() throws {
        var (state, ids) = try show()
        let a = MotionClip(row: 1, shape: .circle, centre: Position(0, 5, 1.6), length: 10, glideSeconds: 0)
        let b = MotionClip(row: 1, shape: .line, centre: Position(0, 0, 1.6), length: 10, glideSeconds: 0)
        var t1 = MotionTrack(number: 1, sources: [ids[0]], clips: [a])
        var t2 = MotionTrack(number: 2, sources: [ids[1]], clips: [b])
        _ = try state.apply(.setMotionTrack(track: t1))
        _ = try state.apply(.setMotionTrack(track: t2))
        var player = MotionPlayer()
        _ = try player.perform(MotionAction(.play, row: "1"), state: state, clock: 0)
        XCTAssertEqual(player.step(state: state, clock: 1, owned: { _ in true }).updates.count, 2)
        t1.solo = true
        _ = try state.apply(.setMotionTrack(track: t1))
        var r = player.step(state: state, clock: 2, owned: { _ in true })
        XCTAssertEqual(r.updates.map(\.id), [ids[0]])                      // only the solo track moves
        t1.solo = false; t1.muted = true
        _ = try state.apply(.setMotionTrack(track: t1))
        r = player.step(state: state, clock: 3, owned: { _ in true })
        XCTAssertEqual(r.updates.map(\.id), [ids[1]])
        XCTAssertFalse(player.isEmpty)                                     // a muted clip plays on
        t2.muted = true
        _ = try state.apply(.setMotionTrack(track: t2))
        XCTAssertTrue(player.step(state: state, clock: 4, owned: { _ in true }).updates.isEmpty)
        XCTAssertFalse(MotionSettings().audible(MotionTrack(number: 1, muted: true)))
    }

    func testCopyAndMoveClipsBetweenCells() throws {
        var (state, ids) = try show()
        let c = MotionClip(row: 1, shape: .spiral)
        let t1 = MotionTrack(number: 1, sources: [ids[0]], clips: [c])
        let t2 = MotionTrack(number: 2, sources: [ids[1]])
        _ = try state.apply(.setMotionTrack(track: t1))
        _ = try state.apply(.setMotionTrack(track: t2))
        for cmd in try MotionSettings.copy(state.show.motion, from: (t1.id, 1), to: (t2.id, 3), move: false) { _ = try state.apply(cmd) }
        let copied = try XCTUnwrap(state.show.motion.track(t2.id)?.clip(row: 3))
        XCTAssertEqual(copied.shape, .spiral)
        XCTAssertNotEqual(copied.id, c.id)
        XCTAssertNotNil(state.show.motion.track(t1.id)?.clip(row: 1))
        for cmd in try MotionSettings.copy(state.show.motion, from: (t1.id, 1), to: (t2.id, 3), move: true) { _ = try state.apply(cmd) }
        XCTAssertNil(state.show.motion.track(t1.id)?.clip(row: 1))
        XCTAssertEqual(state.show.motion.track(t2.id)?.clip(row: 3)?.id, c.id)   // moved: same clip, replacing the copy
        for cmd in try MotionSettings.copy(state.show.motion, from: (t2.id, 3), to: (t2.id, 5), move: true) { _ = try state.apply(cmd) }
        XCTAssertEqual(state.show.motion.track(t2.id)?.clips.map(\.row), [5])
        XCTAssertThrowsError(try MotionSettings.copy(state.show.motion, from: (t1.id, 1), to: (t2.id, 2), move: false))
    }

    func testOlderShowsReadWithTheNewDefaults() throws {
        let json = #"{"number": 1, "clips": [{"row": 1, "shape": "circle"}]}"#
        let t = try JSONDecoder().decode(MotionTrack.self, from: Data(json.utf8))
        XCTAssertFalse(t.muted); XCTAssertFalse(t.solo)
        let c = try XCTUnwrap(t.clips.first)
        XCTAssertEqual(c.easing, .linear); XCTAssertEqual(c.fadeOutSeconds, 0); XCTAssertEqual(c.scatter, 0)
        let back = try JSONDecoder().decode(MotionTrack.self, from: JSONEncoder().encode(t))
        XCTAssertEqual(back, t)
    }
}
