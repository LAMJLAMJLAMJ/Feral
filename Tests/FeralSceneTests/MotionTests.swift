@testable import FeralScene
import Foundation
import XCTest

final class MotionTests: XCTestCase {
    /// Two sources and a track holding both.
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

    // MARK: Shapes

    func testCircleStartsOnTheStageSideAndGoesRound() {
        let c = MotionClip(row: 1, shape: .circle, centre: Position(0, 5, 1.6), sizeX: 8, sizeY: 8)
        near(c.point(at: 0), Position(0, 1, 1.6))     // stage side (towards -y)
        near(c.point(at: 0.25), Position(4, 5, 1.6))
        near(c.point(at: 0.5), Position(0, 9, 1.6))
        near(c.point(at: 1), Position(0, 1, 1.6))
        var r = c
        r.rotation = 90
        near(r.point(at: 0.25), Position(0, 9, 1.6))  // x turned onto y
        var t = c
        t.tilt = 90
        near(t.point(at: 0), Position(0, 5, 1.6 - 4)) // the stage side tipped down
    }

    func testLinePingPongsAndBackwardRuns() {
        let l = MotionClip(row: 1, shape: .line, centre: Position(0, 0, 0), sizeX: 10)
        XCTAssertEqual(l.direction, .pingPong)
        near(l.point(at: 0), Position(-5, 0, 0))
        near(l.point(at: 1), Position(5, 0, 0))
        near(l.point(at: 1.5), Position(0, 0, 0))
        near(l.point(at: 2), Position(-5, 0, 0))
        var b = l
        b.direction = .backward
        near(b.point(at: 0.25), Position(2.5, 0, 0))
    }

    func testFigureOfEightSpiralAndPath() {
        let f = MotionClip(row: 1, shape: .figure8, centre: Position(0, 0, 0), sizeX: 2, sizeY: 2)
        near(f.point(at: 0.125), Position(sin(.pi / 4), 1, 0))
        let s = MotionClip(row: 1, shape: .spiral, centre: Position(0, 0, 2), sizeX: 2, sizeY: 2, sizeZ: 2, turns: 2, inner: 0)
        near(s.point(at: 0), Position(0, 0, 1))
        near(s.point(at: 1 - 1e-12), Position(0, -1, 3), accuracy: 1e-6)
        var p = MotionClip(row: 1, shape: .path, centre: Position(0, 0, 0), sizeX: 2, sizeY: 2)
        p.points = [Position(-1, -1, 0), Position(1, -1, 0), Position(1, 1, 0)]
        near(p.point(at: 0.5), Position(1, -1, 0))
        near(p.point(at: 0.75), Position(1, 0, 0))
        p.closed = true
        p.direction = .forward
        near(p.point(at: 0.5), Position(1, 1, 0).midpoint(Position(1, -1, 0)).midpoint(Position(1, 1, 0)), accuracy: 0.5)
    }

    func testWanderStaysInItsBoxAndIsTheSameEveryRun() {
        var w = MotionClip(id: UUID(uuidString: "6B8A3C1E-0000-4000-8000-000000000001")!, row: 1, shape: .wander,
                           centre: Position(0, 5, 2), sizeX: 6, sizeY: 4, sizeZ: 1)
        w.length = 20
        var last: Position?
        for k in 0..<500 {
            let p = w.point(at: Double(k) * 0.01)
            XCTAssertLessThanOrEqual(abs(p.x), 3 + 1e-9)
            XCTAssertLessThanOrEqual(abs(p.y - 5), 2 + 1e-9)
            XCTAssertLessThanOrEqual(abs(p.z - 2), 0.5 + 1e-9)
            if let last { XCTAssertLessThan(abs(p.x - last.x) + abs(p.y - last.y), 0.4) } // smooth
            last = p
        }
        near(w.point(at: 3.3), w.point(at: 3.3))
        XCTAssertNotEqual(w.point(at: 1, member: 0), w.point(at: 1, member: 1))
    }

    func testDrawnPathFitsItsBox() {
        var c = MotionClip(row: 1, shape: .circle)
        c.setPath(drawn: [Position(2, 2, 0), Position(6, 2, 0), Position(6, 4, 0)])
        XCTAssertEqual(c.shape, .path)
        near(c.centre, Position(4, 3, c.centre.z))
        XCTAssertEqual(c.sizeX, 4, accuracy: 1e-9)
        near(c.point(at: 0), Position(2, 2, c.centre.z))
        near(c.point(at: 1 - 1e-12), Position(6, 4, c.centre.z), accuracy: 1e-6)
    }

    // MARK: Show file

    func testMotionRoundTripsAndChecks() throws {
        var (state, ids) = try show()
        let clip = MotionClip(row: 1, shape: .circle, length: 4, unit: .beats, startOn: .bar)
        let track = MotionTrack(number: 1, name: "Band", sources: ids, clips: [clip])
        _ = try state.apply(.setMotionTrack(track: track))
        _ = try state.apply(.setMotionTransport(tempo: MotionTempo(bpm: 90), scenes: [MotionScene(row: 1, name: "Verse")],
                                                timecodeTriggers: [TimecodeTrigger(seconds: 3600, action: .motion(action: MotionAction(.play, row: "1")))]))
        let data = try ShowFile.encoder(pretty: true).encode(state.show)
        let back = try ShowFile.decoder().decode(Show.self, from: data)
        XCTAssertEqual(back.motion, state.show.motion)
        XCTAssertEqual(back.motion.row(matching: "verse"), 1)
        XCTAssertEqual(back.motion.track(matching: "band")?.id, track.id)
        // An old show has none.
        let old = try ShowFile.decoder().decode(Show.self, from: Data(#"{"name": "Old"}"#.utf8))
        XCTAssertTrue(old.motion.isEmpty)
        // Bad values are refused.
        var bad = track
        bad.clips[0].length = 0
        XCTAssertThrowsError(try state.apply(.setMotionTrack(track: bad)))
        var twice = track
        twice.clips.append(MotionClip(row: 1, shape: .line))
        XCTAssertThrowsError(try state.apply(.setMotionTrack(track: twice)))
        var clash = MotionTrack(number: 1, sources: [])
        clash.id = UUID()
        XCTAssertThrowsError(try state.apply(.setMotionTrack(track: clash)))
        // Removing a source takes it out of the track.
        _ = try state.apply(.removeSource(id: ids[0]))
        XCTAssertEqual(state.show.motion.tracks[0].sources, [ids[1]])
        // A clip's length in beats follows the tempo.
        XCTAssertEqual(clip.passSeconds(state.show.motion.tempo), 4 * 60 / 90, accuracy: 1e-9)
    }

    func testTimecodeTriggerReadsATime() throws {
        let t = try ShowFile.decoder().decode(TimecodeTrigger.self, from: Data(#"{"time": "01:00:10:05", "action": {"stop": {}}}"#.utf8))
        XCTAssertEqual(t.seconds, 3610.2, accuracy: 1e-9)
        let cue = try ShowFile.decoder().decode(Cue.self, from: Data(#"{"id": "6B8A3C1E-0000-4000-8000-000000000002", "number": 3, "motion": [{"verb": "play", "row": 2}]}"#.utf8))
        XCTAssertEqual(cue.motion, [MotionAction(.play, row: "2")])
    }

    // MARK: Playing

    func testAClipGlidesOnLoopsAndStops() throws {
        var (state, ids) = try show()
        let clip = MotionClip(row: 1, shape: .circle, centre: Position(0, 5, 1.6), sizeX: 8, sizeY: 8, length: 10, glideSeconds: 2)
        let track = MotionTrack(number: 1, sources: [ids[0]], clips: [clip])
        _ = try state.apply(.setMotionTrack(track: track))
        var player = MotionPlayer()
        let started = try player.perform(MotionAction(.play, track: "1", row: "1"), state: state, clock: 100)
        XCTAssertEqual(started.claimed, [ids[0]])
        // Halfway through the glide it is between where it was and the path.
        var r = player.step(state: state, clock: 101, owned: { _ in true })
        let target = clip.point(at: 0.1)
        let half = r.updates[0].values.position!
        near(half, Position(target.x / 2, target.y / 2, 1.6), accuracy: 1e-9)
        r = player.step(state: state, clock: 102.5, owned: { _ in true })
        near(r.updates[0].values.position!, clip.point(at: 0.25))
        // Looping: a pass later it is in the same place.
        r = player.step(state: state, clock: 112.5, owned: { _ in true })
        near(r.updates[0].values.position!, clip.point(at: 0.25))
        // Pause holds it; resume carries on from there.
        _ = player.pause(track: track.id, clock: 112.5)
        r = player.step(state: state, clock: 200, owned: { _ in true })
        near(r.updates[0].values.position!, clip.point(at: 0.25))
        _ = player.resume(track: track.id, clock: 200)
        r = player.step(state: state, clock: 202.5, owned: { _ in true })
        near(r.updates[0].values.position!, clip.point(at: 0.5))
        // Something else takes the source: the clip lets it go and stops.
        r = player.step(state: state, clock: 203, owned: { _ in false })
        XCTAssertTrue(r.updates.isEmpty)
        XCTAssertTrue(player.isEmpty)
    }

    func testFinishActionsAndSpeed() throws {
        var (state, ids) = try show()
        var a = MotionClip(row: 1, shape: .line, centre: Position(0, 0, 0), sizeX: 10, length: 2, loop: .once, finish: .next, glideSeconds: 0)
        a.direction = .forward
        let b = MotionClip(row: 2, shape: .circle, centre: Position(0, 0, 0), length: 4, loop: .repeat, repeats: 2, finish: .stop, glideSeconds: 1)
        let track = MotionTrack(number: 1, sources: [ids[0]], clips: [a, b])
        _ = try state.apply(.setMotionTrack(track: track))
        var player = MotionPlayer()
        _ = try player.perform(MotionAction(.play, track: "1", row: "1"), state: state, clock: 0)
        var r = player.step(state: state, clock: 1, owned: { _ in true })
        near(r.updates[0].values.position!, Position(0, 0, 0))
        // Twice the speed: the rest of the pass takes half the time.
        var faster = track
        faster.clips[0].speed = 2
        _ = try state.apply(.setMotionTrack(track: faster))
        _ = player.step(state: state, clock: 1, owned: { _ in true }) // takes the new speed from here
        r = player.step(state: state, clock: 1.25, owned: { _ in true })
        near(r.updates[0].values.position!, Position(2.5, 0, 0))
        // The end of the pass: it ends at the line's end and goes on to row 2, gliding from there.
        r = player.step(state: state, clock: 1.6, owned: { _ in true })
        XCTAssertEqual(player.playing.first?.clip, b.id)
        near(r.updates.last!.values.position!, Position(5, 0, 0))
        // Two passes of row 2, then it stops and hands the source back.
        r = player.step(state: state, clock: 1.6 + 8.01, owned: { _ in true })
        XCTAssertEqual(r.released, [ids[0]])
        XCTAssertTrue(player.isEmpty)
    }

    func testStartOnTheBarAndScenes() throws {
        var (state, ids) = try show()
        let t1 = MotionTrack(number: 1, sources: [ids[0]], clips: [MotionClip(row: 1, shape: .circle, startOn: .bar)])
        let t2 = MotionTrack(number: 2, sources: [ids[1]], clips: [MotionClip(row: 1, shape: .line), MotionClip(row: 2, shape: .circle)])
        _ = try state.apply(.setMotionTrack(track: t1))
        _ = try state.apply(.setMotionTrack(track: t2))
        _ = try state.apply(.setMotionTransport(tempo: MotionTempo(bpm: 120, beatsPerBar: 4), scenes: [MotionScene(row: 1, name: "Intro")],
                                                timecodeTriggers: []))
        var player = MotionPlayer()
        let r = try player.perform(MotionAction(.play, row: "intro"), state: state, clock: 0.5)
        XCTAssertEqual(r.claimed, [ids[1]]) // track 2 starts now, track 1 on the bar (2 s)
        var s = player.step(state: state, clock: 1.9, owned: { _ in true })
        XCTAssertEqual(Set(s.updates.map(\.id)), [ids[1]])
        s = player.step(state: state, clock: 2.0, owned: { _ in true })
        XCTAssertEqual(s.claimed, [ids[0]])
        XCTAssertEqual(Set(s.updates.map(\.id)), Set(ids))
        // "now" skips the wait.
        var p2 = MotionPlayer()
        XCTAssertEqual(try p2.perform(MotionAction(.play, track: "1", row: "1", now: true), state: state, clock: 0.5).claimed, [ids[0]])
        // Stopping the scene stops both and hands both back.
        let stopped = try player.perform(MotionAction(.stop, row: "1"), state: state, clock: 3)
        XCTAssertEqual(Set(stopped.released), Set(ids))
        XCTAssertThrowsError(try player.perform(MotionAction(.play, row: "9"), state: state, clock: 3))
    }

    func testANewClipTakesSourcesFromAnotherTrack() throws {
        var (state, ids) = try show()
        let t1 = MotionTrack(number: 1, sources: ids, clips: [MotionClip(row: 1, shape: .circle)])
        let t2 = MotionTrack(number: 2, sources: [ids[1]], clips: [MotionClip(row: 1, shape: .line)])
        _ = try state.apply(.setMotionTrack(track: t1))
        _ = try state.apply(.setMotionTrack(track: t2))
        var player = MotionPlayer()
        _ = try player.perform(MotionAction(.play, track: "1", row: "1"), state: state, clock: 0)
        _ = try player.perform(MotionAction(.play, track: "2", row: "1"), state: state, clock: 1)
        XCTAssertEqual(player.playing(track: t1.id)?.members, [ids[0]])
        XCTAssertEqual(player.playing(track: t2.id)?.members, [ids[1]])
    }

    func testGroupsSpreadOrKeepTheirShape() throws {
        var (state, ids) = try show()
        var clip = MotionClip(row: 1, shape: .circle, centre: Position(0, 0, 1.6), sizeX: 2, sizeY: 2, glideSeconds: 0, spacing: 1)
        var track = MotionTrack(number: 1, sources: ids, clips: [clip])
        _ = try state.apply(.setMotionTrack(track: track))
        var player = MotionPlayer()
        _ = try player.perform(MotionAction(.play, track: "1", row: "1"), state: state, clock: 0)
        var r = player.step(state: state, clock: 0, owned: { _ in true })
        near(r.updates[0].values.position!, Position(0, -1, 1.6))
        near(r.updates[1].values.position!, Position(0, 1, 1.6)) // half a turn on
        clip.groupMode = .keepShape
        track.clips = [clip]
        _ = try state.apply(.setMotionTrack(track: track))
        player = MotionPlayer()
        _ = try player.perform(MotionAction(.play, track: "1", row: "1"), state: state, clock: 0)
        r = player.step(state: state, clock: 0, owned: { _ in true })
        // The pair is 2 m apart about its centre (1, 0); the centre is on the path.
        near(r.updates[0].values.position!, Position(-1, -1, 1.6))
        near(r.updates[1].values.position!, Position(1, -1, 1.6))
    }

    func testFollowLagsItsLeaderAndMirrors() throws {
        var (state, ids) = try show()
        var clip = MotionClip(row: 1, shape: .follow, centre: Position(0, 0, 0), glideSeconds: 0, leader: ids[0], delaySeconds: 1)
        clip.flipX = true
        _ = try state.apply(.setMotionTrack(track: MotionTrack(number: 1, sources: [ids[1]], clips: [clip])))
        var player = MotionPlayer()
        _ = try player.perform(MotionAction(.play, track: "1", row: "1"), state: state, clock: 0)
        for k in 0...20 {
            let t = Double(k) * 0.1
            _ = try state.apply(.updateSources(updates: [SourceUpdate(id: ids[0], values: SourceValues(position: Position(t, 3, 1)))]))
            let r = player.step(state: state, clock: t, owned: { $0 == ids[1] })
            if k == 20 { near(r.updates[0].values.position!, Position(-1, 3, 1), accuracy: 1e-6) } // where it was 1 s ago, mirrored
        }
    }

    func testTimecodeTriggersFireOnceGoingForwards() {
        let m = MotionSettings(timecodeTriggers: [TimecodeTrigger(seconds: 10, action: .stop), TimecodeTrigger(seconds: 10.5, action: .go(cue: "2"))])
        XCTAssertEqual(MotionPlayer.triggers(m, from: 9.98, to: 10.0).count, 1)
        XCTAssertEqual(MotionPlayer.triggers(m, from: 10.0, to: 10.02).count, 0)
        XCTAssertEqual(MotionPlayer.triggers(m, from: 9.9, to: 10.6).count, 2)
        XCTAssertEqual(MotionPlayer.triggers(m, from: 5, to: 11).count, 0) // a jump
        XCTAssertEqual(MotionPlayer.triggers(m, from: 11, to: 9).count, 0)
    }

    func testChaseFindsTheSnapshotThatShouldBeUp() throws {
        var (state, _) = try show()
        let one = Snapshot(number: 1, name: "One"), two = Snapshot(number: 2, name: "Two")
        _ = try state.apply(.setSnapshot(snapshot: one))
        _ = try state.apply(.setSnapshot(snapshot: two))
        let cue = Cue(number: "5", snapshot: two.id)
        _ = try state.apply(.setCue(cue: cue))
        let triggers = [TimecodeTrigger(seconds: 10, action: .recall(snapshot: one.id.uuidString, fadeSeconds: nil)),
                        TimecodeTrigger(seconds: 20, action: .go(cue: cue.id.uuidString)),
                        TimecodeTrigger(seconds: 25, action: .motion(action: MotionAction(.stop))),
                        TimecodeTrigger(seconds: 30, enabled: false, action: .recall(snapshot: "1", fadeSeconds: nil))]
        _ = try state.apply(.setMotionTransport(tempo: MotionTempo(chase: true), scenes: [], timecodeTriggers: triggers))
        XCTAssertNil(MotionPlayer.chase(state, at: 5))
        XCTAssertEqual(MotionPlayer.chase(state, at: 12)?.snapshot.id, one.id)
        XCTAssertEqual(MotionPlayer.chase(state, at: 40)?.snapshot.id, two.id, "a cue's snapshot; motion and disabled triggers are passed over")
        XCTAssertEqual(state.timecodeTriggers(recalling: one).map(\.seconds), [10, 30], "by id or number, enabled or not")
        XCTAssertEqual(state.timecodeTriggers(going: cue).map(\.seconds), [20])
        XCTAssertEqual(state.describe(triggers[1].action), "GO cue 5")
        XCTAssertEqual(state.describe(triggers[0].action), "recall snapshot 1 One")
    }

    func testDropFrameLabelsRoundTrip() {
        XCTAssertEqual(Timecode.label(1800 / (30000.0 / 1001), fps: 29.97), "00:01:00;02")
        XCTAssertEqual(Timecode.label(17982 / (30000.0 / 1001), fps: 29.97), "00:10:00;00")
        for text in ["00:00:59;29", "00:01:00;02", "01:23:45;10", "00:10:00;00"] {
            let s = Timecode.seconds(text, fps: 29.97)!
            XCTAssertEqual(Timecode.label(s, fps: 29.97), text)
        }
        XCTAssertEqual(Timecode.label(3600.48, fps: 25), "01:00:00:12")
    }

    // MARK: Timecode

    func testTimecodeTextAndSeconds() {
        XCTAssertEqual(Timecode.seconds("01:00:00:12", fps: 25)!, 3600.48, accuracy: 1e-9)
        XCTAssertEqual(Timecode.seconds("1:30", fps: 25)!, 90, accuracy: 1e-9)
        XCTAssertEqual(Timecode.seconds("12.5", fps: 25)!, 12.5, accuracy: 1e-9)
        XCTAssertNil(Timecode.seconds("01:00:00:25", fps: 25))
        XCTAssertEqual(Timecode(seconds: 3723.5, fps: 30).description, "01:02:03:15")
        // Drop frame: 00:01:00;02 is the 1800th frame.
        XCTAssertEqual(Timecode(0, 1, 0, 2, fps: 29.97, dropFrame: true).totalSeconds, 1800 / (30000.0 / 1001), accuracy: 1e-9)
    }

    func testMTCQuarterFramesMakeATime() {
        var a = MTCAssembler()
        let t = Timecode(1, 2, 3, 4, fps: 25)
        var got: Timecode?
        for q in MTCAssembler.quarterFrames(t) { got = a.quarterFrame(q) ?? got }
        // Two frames on from the time the pieces carried.
        XCTAssertEqual(got?.description, "01:02:03:06")
        XCTAssertEqual(got?.fps, 25)
        // Out of order pieces give nothing.
        var b = MTCAssembler()
        var none: Timecode?
        for q in MTCAssembler.quarterFrames(t).reversed() { none = b.quarterFrame(q) ?? none }
        XCTAssertNil(none)
    }

    func testLTCRoundTrips() {
        for (fps, rate) in [(25.0, 48_000.0), (30.0, 48_000.0), (24.0, 44_100.0)] {
            let start = Timecode(10, 59, 58, 3, fps: fps)
            let audio = LTCDecoder.encode(start: start, frames: 60, sampleRate: rate, level: 0.3)
            var d = LTCDecoder(sampleRate: rate)
            var frames: [(Timecode, Int)] = []
            // In buffers of 64, as the audio thread hands them over.
            var k = 0
            while k < audio.count {
                let chunk = Array(audio[k..<min(k + 64, audio.count)])
                frames += d.feed(chunk).map { ($0.timecode, $0.endSample + k) }
                k += 64
            }
            XCTAssertGreaterThanOrEqual(frames.count, 58, "\(fps) fps")
            // The first full frame read is start's, so the time when it ends is the next frame.
            guard let first = frames.first else { continue }
            XCTAssertEqual(first.0.totalSeconds, start.totalSeconds + 1 / fps, accuracy: 1e-6, "\(fps) fps")
            let last = frames.last!.0
            XCTAssertEqual(last.totalSeconds - first.0.totalSeconds, Double(frames.count - 1) / fps, accuracy: 1e-6, "\(fps) fps")
            if fps != 24 { XCTAssertEqual(last.fps, fps, "\(fps) fps") }
            // Wherever a frame ends, its time matches the audio's clock there.
            let endTime = Double(frames.last!.1 + 1) / rate
            XCTAssertEqual(last.totalSeconds - start.totalSeconds, endTime, accuracy: 1.5 / (fps * 80), "\(fps) fps")
        }
    }

    func testTheClockFollowsTimecodeAndHolds() {
        var c = MotionClock(now: 0)
        XCTAssertEqual(c.time(5), 5)
        c.pause(now: 5)
        XCTAssertEqual(c.time(9), 5)
        c.play(now: 9)
        XCTAssertEqual(c.time(10), 6)
        c.setSync(.mtc, now: 10)
        XCTAssertFalse(c.isRolling(10))
        c.heard(Timecode(1, 0, 0, 0, fps: 25), now: 10)
        XCTAssertTrue(c.isRolling(10.1))
        XCTAssertEqual(c.time(10.1), 3600.1, accuracy: 1e-9)
        // No timecode for a while: it holds where it was last heard.
        XCTAssertFalse(c.isRolling(11))
        XCTAssertEqual(c.time(11), 3600, accuracy: 1e-9)
        c.located(Timecode(0, 10, 0, 0, fps: 25), now: 12)
        XCTAssertEqual(c.time(13), 600, accuracy: 1e-9)
        c.setSync(.none, now: 13)
        XCTAssertEqual(c.time(14), 601, accuracy: 1e-9)
    }
}

private extension Position {
    func midpoint(_ o: Position) -> Position { Position((x + o.x) / 2, (y + o.y) / 2, (z + o.z) / 2) }
}
