import FeralControl
import FeralScene
import Foundation
import XCTest

final class MotionControlTests: XCTestCase {
    func state() throws -> ShowState {
        var s = ShowState(show: Show(name: "Motion"))
        let a = Source(number: 1, input: 1, position: Position(0, 0, 1.6))
        _ = try s.apply(.setSource(source: a))
        let track = MotionTrack(number: 1, name: "Vox", sources: [a.id], clips: [MotionClip(row: 2, shape: .circle)])
        _ = try s.apply(.setMotionTrack(track: track))
        _ = try s.apply(.setMotionTransport(tempo: MotionTempo(), scenes: [MotionScene(row: 2, name: "Chorus")], timecodeTriggers: []))
        return s
    }

    func actions(_ address: String, _ args: [OSCValue] = [], _ s: ShowState) throws -> [ControlAction] {
        try ControlMapper(state: s).actions(for: OSCMessage(address, args))
    }

    func testOSCPlaysAndStopsMotion() throws {
        let s = try state()
        XCTAssertEqual(try actions("/feral/motion/scene/2/play", [], s), [.motion(MotionAction(.play, row: "2"))])
        XCTAssertEqual(try actions("/feral/motion/scene/chorus/stop", [], s), [.motion(MotionAction(.stop, row: "chorus"))])
        XCTAssertEqual(try actions("/feral/motion/clip/1/2/play", [.string("now")], s),
                       [.motion(MotionAction(.play, track: "1", row: "2", now: true))])
        XCTAssertEqual(try actions("/feral/motion/track/vox/pause", [], s), [.motion(MotionAction(.pause, track: "vox"))])
        XCTAssertEqual(try actions("/feral/motion/stop", [], s), [.motion(MotionAction(.stop))])
        XCTAssertEqual(try actions("/feral/motion/play", [], s), [.motion(MotionAction(.play))])
        XCTAssertThrowsError(try actions("/feral/motion/scene/2/jump", [], s))
    }

    func testOSCChangesTempoAndClips() throws {
        let s = try state()
        guard case .apply(.setMotionTransport(let tempo, _, _)) = try actions("/feral/motion/bpm", [.float(96)], s).first else {
            return XCTFail("no tempo")
        }
        XCTAssertEqual(tempo.bpm, 96)
        XCTAssertThrowsError(try actions("/feral/motion/bpm", [.float(1000)], s))
        guard case .apply(.setMotionTrack(let t)) = try actions("/feral/motion/clip/1/chorus/size", [.float(4), .float(6)], s).first else {
            return XCTFail("no clip")
        }
        XCTAssertEqual(t.clips[0].sizeX, 4)
        XCTAssertEqual(t.clips[0].sizeY, 6)
        guard case .apply(.setMotionTrack(let c)) = try actions("/feral/motion/clip/1/2/centre", [.float(1), .float(2), .float(3)], s).first else {
            return XCTFail("no clip")
        }
        XCTAssertEqual(c.clips[0].centre, Position(1, 2, 3))
        XCTAssertThrowsError(try actions("/feral/motion/clip/1/2/speed", [.float(-1)], s))
        XCTAssertThrowsError(try actions("/feral/motion/clip/1/5/speed", [.float(1)], s))
    }

    func testTriggersFillInTheScene() throws {
        var s = try state()
        var control = s.show.control
        control.triggers = [Trigger(on: .midiProgram(channel: nil, program: nil), action: .motion(action: MotionAction(.play, row: "{value}")))]
        _ = try s.apply(.setControl(control: control))
        XCTAssertEqual(ControlMapper(state: s).triggered(by: MIDIMessage.programChange(channel: 1, program: 2)),
                       [.motion(MotionAction(.play, row: "2"))])
    }

    func testMIDITimecodeIsRead() {
        var p = MIDIParser()
        let t = Timecode(1, 0, 0, 0, fps: 25)
        let qf = MTCAssembler.quarterFrames(t).flatMap { [UInt8(0xF1), UInt8($0)] }
        let got = p.feed(qf)
        XCTAssertEqual(got.count, 8)
        XCTAssertEqual(got.first, .timecodeQuarterFrame(0x00))
        // Running status is not carried over a quarter frame.
        XCTAssertEqual(p.feed([0x90, 60, 100, 0xF1, 0x10, 61, 100]), [.noteOn(channel: 1, note: 60, velocity: 100), .timecodeQuarterFrame(0x10)])
        let full = p.feed(MIDIParser.fullFrameBytes(Timecode(1, 2, 3, 4, fps: 30)))
        XCTAssertEqual(full, [.timecodeFullFrame(Timecode(1, 2, 3, 4, fps: 30))])
        XCTAssertEqual(MIDIMessage.timecodeFullFrame(Timecode(1, 2, 3, 4, fps: 30)).bytes, MIDIParser.fullFrameBytes(Timecode(1, 2, 3, 4, fps: 30)))
    }

    func testMotionMessagesRoundTrip() throws {
        let r = Request.motion(action: MotionAction(.play, track: "1", row: "2", now: true))
        XCTAssertEqual(try Wire.decode(Request.self, from: try Wire.encode(r).dropLast()), r)
        let e = Event.motion(status: MotionStatus(clock: 12.5, rolling: true, sync: .ltc, timecode: "01:00:00:00",
                                                  clips: [MotionClipStatus(track: UUID(), clip: UUID(), state: .playing, progress: 1.5, sources: [UUID()])]))
        XCTAssertEqual(try Wire.decode(Event.self, from: try Wire.encode(e).dropLast()), e)
        var mirror = MirroredShow()
        mirror.handle(e)
        XCTAssertEqual(mirror.motion?.clock, 12.5)
    }

    func testOSCMutesAndSolosTracksAndSetsScatterAndFade() throws {
        let s = try state()
        guard case .apply(.setMotionTrack(let t)) = try actions("/feral/motion/track/1/mute", [.int(1)], s).first else {
            return XCTFail("no mute")
        }
        XCTAssertTrue(t.muted)
        guard case .apply(.setMotionTrack(let u)) = try actions("/feral/motion/track/vox/solo", [], s).first else {
            return XCTFail("no solo")
        }
        XCTAssertTrue(u.solo)   // no argument: toggles
        guard case .apply(.setMotionTrack(let v)) = try actions("/feral/motion/clip/1/2/scatter", [.float(0.4)], s).first,
              case .apply(.setMotionTrack(let w)) = try actions("/feral/motion/clip/1/2/fadeout", [.float(3)], s).first else {
            return XCTFail("no clip settings")
        }
        XCTAssertEqual(v.clip(row: 2)?.scatter ?? 0, 0.4, accuracy: 1e-6)
        XCTAssertEqual(w.clip(row: 2)?.fadeOutSeconds, 3)
        XCTAssertThrowsError(try actions("/feral/motion/clip/1/2/scatter", [.float(2)], s))
    }
}
