import FeralScene
import Foundation
import XCTest

/// The late layer's controls (Close / Far, shaping) and the Master and Reverb faders.
final class LateAndMixTests: XCTestCase {
    /// Eight speakers in a ring of 10 m at ear height, a listener in the middle, a room every speaker
    /// plays, and a source 5 m in front of the listener sending to it.
    private func state() throws -> (ShowState, Room, Source) {
        var speakers: [Speaker] = []
        for k in 0..<8 {
            let a = Double(k) * .pi / 4
            speakers.append(Speaker(number: k + 1, output: k + 1, position: Position(10 * sin(a), 10 * cos(a), 1.6)))
        }
        var state = ShowState(show: Show(name: "L"), system: SystemLayer(speakers: speakers))
        _ = try state.apply(.setListener(listener: Listener(position: Position(0, 0, 1.6))))
        _ = try state.apply(.setGroup(group: SpeakerGroup(number: 1, name: "Ring", renderer: .vbap, speakers: speakers.map(\.id))))
        let room = Room(number: 1, name: "Hall")
        _ = try state.apply(.setRoom(room: room))
        var s = Source(number: 1, input: 1, position: Position(0, -5, 1.6))
        s.reverb = SourceReverb(room: room.id, sendDB: -6, early: false)
        _ = try state.apply(.setSource(source: s))
        return (state, room, s)
    }

    func testTheCloseFarCurve() {
        var late = LateSettings(distance: true, closeDB: 0, farDB: -12, linearity: 0.5)
        XCTAssertEqual(late.levelDB(at: 0, far: 20)!, 0, accuracy: 1e-9)
        XCTAssertEqual(late.levelDB(at: 10, far: 20)!, -6, accuracy: 1e-9, "straight in dB at 0.5")
        XCTAssertEqual(late.levelDB(at: 40, far: 20)!, -12, accuracy: 1e-9, "held at far beyond it")
        late.linearity = 0.2
        XCTAssertLessThan(late.levelDB(at: 10, far: 20)!, -6, "below 0.5 most of the change comes early")
        late.linearity = 0.8
        XCTAssertGreaterThan(late.levelDB(at: 10, far: 20)!, -6)
        late.fadeIn = true
        XCTAssertNil(late.levelDB(at: 0, far: 20), "dry at the listener")
        XCTAssertLessThan(late.levelDB(at: 2, far: 20)!, LateSettings(distance: true, farDB: -12, linearity: 0.8).levelDB(at: 2, far: 20)!)
        XCTAssertEqual(late.levelDB(at: 6, far: 20)!, LateSettings(distance: true, farDB: -12, linearity: 0.8).levelDB(at: 6, far: 20)!,
                       accuracy: 1e-9, "the curve from a quarter of the way")
    }

    func testCloseFarReplacesTheHalfDistanceRule() throws {
        var (state, room, s) = try state()
        var r = room
        r.late = LateSettings(distance: true, closeDB: 0, farDB: -10, farM: 10, linearity: 0.5)
        _ = try state.apply(.setRoom(room: r))
        let c = state.sourceConfig(state.show.sources[0])
        XCTAssertEqual(c.reverb!.sendDB, s.gainDB - 6 - 5, accuracy: 1e-9, "halfway to far: -5 dB")
        s = state.show.sources[0]
        XCTAssertEqual(state.lateFar(Room(number: 2, name: "x")), 10, accuracy: 1e-6, "auto far: the farthest speaker")
    }

    func testAShapedTailFollowsTheSourceAndKeepsItsPower() throws {
        var (state, room, _) = try state()
        var r = room
        r.late.gainShape = 1
        _ = try state.apply(.setRoom(room: r))
        let rend = try SpatialRenderer(config: state.engineConfig(base: EngineConfig()))
        let rs = rend.makeState()
        XCTAssertGreaterThan(rs.tapCount, 0)
        // In the core: the four zones of room 0 are core rooms 0-3, each sent to with its own gain.
        let sends = (0..<Room.zones).map { rs.roomSend(input: 0, room: $0) }
        let send = pow(10, state.sourceConfig(state.show.sources[0]).reverb!.sendDB / 20)
        XCTAssertEqual(sends.reduce(0) { $0 + Double($1 * $1) }, 4 * send * send, accuracy: 1e-6, "the zones keep the tail's power")
        // The source is in front (the listener faces the stage, azimuth 0 is zone 0).
        XCTAssertEqual(sends.firstIndex(of: sends.max()!), 0)
        XCTAssertGreaterThan(20 * log10(Double(sends[0] / sends[2])), 20, "towards it against opposite")
    }

    func testTheMixFadersAndTheirSnapshot() throws {
        var (state, _, _) = try state()
        XCTAssertEqual(try state.apply(.setMix(mix: Mix(masterDB: -10, reverbDB: -6))), .rooms)
        XCTAssertEqual(state.mix.masterDB, -10)
        XCTAssertThrowsError(try state.apply(.setMix(mix: Mix(masterDB: 40))))
        XCTAssertEqual(state.engineConfig(base: EngineConfig()).masterGain, pow(10, -10.0 / 20), accuracy: 1e-9)
        XCTAssertEqual(state.roomConfigs()[0].reverbGain, pow(10, -6.0 / 20), accuracy: 1e-9)
        // Stored with the rooms, faded in dB.
        _ = try state.apply(.captureSnapshot(capture: SnapshotCapture(number: 1, name: "A")))
        let snap = state.show.snapshots[0]
        XCTAssertEqual(snap.mix, Mix(masterDB: -10, reverbDB: -6))
        _ = try state.apply(.setMix(mix: Mix(masterDB: 0, reverbDB: 0, reverbMute: true)))
        let fade = SnapshotFade(snapshot: snap, state: state, seconds: 2)
        let half = try XCTUnwrap(fade.mixUpdate(at: 1))
        XCTAssertEqual(half.masterDB, -5, accuracy: 1e-9)
        XCTAssertFalse(half.reverbMute, "an unmute happens at once")
        XCTAssertEqual(fade.mixUpdate(at: 2), snap.mix)
        // Saved with the show only when it isn't the default.
        _ = try state.apply(.setMix(mix: Mix()))
        XCTAssertNil(state.show.mix)
        let back = try JSONDecoder().decode(Show.self, from: try JSONEncoder().encode(state.show))
        XCTAssertNil(back.mix)
        XCTAssertEqual(back.snapshots[0].mix, snap.mix)
    }

    func testTheMasterScalesTheSpeakersAndReverbMuteSilencesTheRoom() throws {
        var (state, _, _) = try state()
        _ = try state.apply(.setMix(mix: Mix(masterDB: -20, reverbMute: true)))
        let rend = try SpatialRenderer(config: state.engineConfig(base: EngineConfig()))
        XCTAssertEqual(rend.masterGain, 0.1, accuracy: 1e-9)
        XCTAssertEqual(rend.makeState().roomOutputGain(room: 0), 0, "the Reverb fader's mute takes the room's output away")
    }

    func testInAMicFedRoomTheReverbFaderLeavesTheLoopAlone() throws {
        var (state, room, _) = try state()
        var mic = Source(number: 2, input: 2, position: Position(0, 6, 4), roomMic: true)
        mic.reverb = SourceReverb(room: room.id, sendDB: -10, early: false)
        _ = try state.apply(.setSource(source: mic))
        var base = EngineConfig()
        base.roomMicMaxSendDB = 0
        let before = try SpatialRenderer(config: state.engineConfig(base: base)).makeState()
        _ = try state.apply(.setMix(mix: Mix(reverbDB: -20)))
        let after = try SpatialRenderer(config: state.engineConfig(base: base)).makeState()
        XCTAssertEqual(after.roomOutputGain(room: 0), before.roomOutputGain(room: 0), accuracy: 1e-6, "the room's output is untouched")
        XCTAssertEqual(after.roomSend(input: 1, room: 0), before.roomSend(input: 1, room: 0), "the mic's send is untouched")
        XCTAssertEqual(Double(after.roomSend(input: 0, room: 0) / before.roomSend(input: 0, room: 0)), 0.1, accuracy: 1e-6,
                       "the ordinary source's send takes the fader")
        XCTAssertEqual(after.roomSend(input: 0, room: 1), 0, "a mic-fed room runs as one, with no zones")
    }
}
