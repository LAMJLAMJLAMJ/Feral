import FeralCore
import FeralOffline
import FeralScene
import Foundation
import XCTest

/// The reverb must never reach the listener before the direct sound: not when the direct sound comes
/// late from a Delay group (its precedence, and the source's distance behind the speakers), not when
/// a reverb speaker is nearer the listener than the speakers playing the direct sound, and not while
/// the source moves.
final class ReverbTimingTests: XCTestCase {
    private var base: EngineConfig!
    private var opened: ShowFile.Opened!

    override func setUpWithError() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = root.appendingPathComponent("examples/stage-test.json")
        base = try EngineConfig.load(from: url)
        base.testSignal = .off
        opened = try ShowFile.open(for: base, configURL: url)
    }

    /// When each output's sound first reaches the listener (ms after `from`): its first sample over
    /// -60 dB, plus the speaker's alignment delay and its distance to the listener.
    private func arrival(_ y: [[Float]], _ c: EngineConfig, listener: Position, from: Int = 0, to: Int? = nil) -> Double? {
        let speed = feral_speed_of_sound(c.airTemperatureC)
        var best: Double?
        for s in c.speakers {
            let ch = y[s.output - 1]
            let end = min(to ?? ch.count, ch.count)
            guard let i = (from..<end).first(where: { abs(ch[$0]) > 1e-3 }) else { continue }
            let t = Double(i - from) / c.sampleRate * 1000 + s.position.distance(to: listener) / speed * 1000 + s.delayMS
            best = min(best ?? t, t)
        }
        return best
    }

    /// The show with a room, source 2 (Delay group "Main" only) in it, and three configs: dry, tail
    /// only, reflections only.
    private func configs(preset: Room.Preset, listener: Position, source position: Position?,
                         motion: TestMotion? = nil) throws -> (EngineConfig, EngineConfig, EngineConfig) {
        var state = opened.state
        _ = try state.apply(.setListener(listener: Listener(position: listener)))
        let room = Room(number: 1, name: "R").with(preset)
        _ = try state.apply(.setRoom(room: room))
        let source = state.show.sources[1]
        if let position {
            _ = try state.apply(.updateSources(updates: [SourceUpdate(id: source.id, values: SourceValues(position: position))]))
        }
        func config(_ reverb: SourceReverb?) throws -> EngineConfig {
            var s = state
            if let reverb { _ = try s.apply(.updateSources(updates: [SourceUpdate(id: source.id, values: SourceValues(reverb: reverb))])) }
            var c = s.engineConfig(base: base)
            c.testMotion = motion
            return c
        }
        return (try config(nil), try config(SourceReverb(room: room.id, early: false)),
                try config(SourceReverb(room: room.id, sendDB: -90, early: true)))
    }

    private func reverbOnly(_ c: EngineConfig, dry: [[Float]], input: [[Float]], length: Int) throws -> [[Float]] {
        let wet = try OfflineRenderer(config: c).render(length: length, input: input)
        return zip(wet, dry).map { zip($0, $1).map { $0 - $1 } }
    }

    func testReverbReachesTheListenerAfterTheDirectSound() throws {
        // y is towards the audience: the main speakers stand at 0, so -5 to -30 is behind them.
        for listener in [Position(0, 0, 1.2), Position(0, 10, 1.2)] {
            for preset in [Room.Preset.studio, .hall] {
                for y in [5.0, 0, -5, -15, -30] {
                    let (dry, tail, early) = try configs(preset: preset, listener: listener, source: Position(2, y, 1.6))
                    let n = Int(0.3 * dry.sampleRate)
                    var x = [[Float]](repeating: [], count: dry.inputs)
                    x[1] = [1] + [Float](repeating: 0, count: n - 1)
                    let a = try OfflineRenderer(config: dry).render(length: n, input: x)
                    let direct = try XCTUnwrap(arrival(a, dry, listener: listener))
                    for (what, c) in [("tail", tail), ("reflections", early)] {
                        let r = try reverbOnly(c, dry: a, input: x, length: n)
                        let first = try XCTUnwrap(arrival(r, c, listener: listener), "\(preset) made no \(what)")
                        XCTAssertGreaterThan(first, direct + 0.5,
                                             "\(preset), source y \(y), listener y \(listener.y): \(what) at \(first) ms, direct at \(direct) ms")
                    }
                }
            }
        }
    }

    func testReverbStaysBehindAMovingSource() throws {
        // The source jumps from where the show has it to in front of the speakers, then walks to 30 m
        // behind them and back over 6 s; a click every second.
        let listener = Position(0, 10, 1.2)
        let motion = TestMotion(source: 2, shape: .line, from: Position(2, 5, 1.6), to: Position(2, -30, 1.6), seconds: 6)
        let (dry, tail, early) = try configs(preset: .studio, listener: listener, source: nil, motion: motion)
        let rate = dry.sampleRate
        let n = Int(6 * rate)
        var x = [[Float]](repeating: [], count: dry.inputs)
        x[1] = [Float](repeating: 0, count: n)
        let clicks = stride(from: 0.5, to: 6, by: 1).map { Int($0 * rate) }
        for c in clicks { x[1][c] = 1 }
        let a = try OfflineRenderer(config: dry).render(length: n, input: x)
        for (what, c) in [("tail", tail), ("reflections", early)] {
            let r = try reverbOnly(c, dry: a, input: x, length: n)
            for click in clicks {
                let end = click + Int(0.3 * rate)
                let direct = try XCTUnwrap(arrival(a, dry, listener: listener, from: click, to: end))
                let first = try XCTUnwrap(arrival(r, c, listener: listener, from: click, to: end))
                XCTAssertGreaterThan(first, direct + 0.5,
                                     "click at \(Double(click) / rate) s: \(what) at \(first) ms, direct at \(direct) ms")
            }
        }
    }

    /// Switching a source's room to none and back: the room's tail had waited only for the sources
    /// sending to it, so with none it stopped waiting, and coming back crossfaded from the short
    /// pre-delay to the long one, playing the tail early for a moment.
    func testReverbStaysBehindAfterSwitchingTheRoomOffAndOn() throws {
        let listener = Position(0, 10, 1.2)
        for y in [5.0, -30] {
            let (dry, tail, early) = try configs(preset: .studio, listener: listener, source: Position(2, y, 1.6))
            var none = tail
            none.sources[1].reverb = nil
            let rate = dry.sampleRate
            let block = Int(0.5 * rate)
            for (what, wet) in [("tail", tail), ("reflections", early)] {
                let d = try OfflineRenderer(config: dry), w = try OfflineRenderer(config: wet)
                var a: [[Float]] = Array(repeating: [], count: dry.outputs), r = a
                func play(_ x: [Float]) {
                    var input = [[Float]](repeating: [], count: dry.inputs)
                    input[1] = x
                    let ya = d.render(length: x.count, input: input), yw = w.render(length: x.count, input: input)
                    for o in 0..<dry.outputs {
                        a[o] += ya[o]
                        r[o] += zip(yw[o], ya[o]).map { $0 - $1 }
                    }
                }
                func click(at k: Int, of n: Int) -> [Float] { var x = [Float](repeating: 0, count: n); x[k] = 1; return x }
                play(click(at: 0, of: block))                    // settled in the room
                try w.core.publish(SpatialRenderer(config: none).makeState())
                play([Float](repeating: 0, count: block))         // no room
                try w.core.publish(SpatialRenderer(config: wet).makeState())
                let start = 2 * block
                play(click(at: 128, of: block))                  // a click just after coming back
                play(click(at: 0, of: block))                    // and once settled
                for (label, at) in [("just after", start + 128), ("settled", start + block)] {
                    let end = at + Int(0.3 * rate)
                    let direct = try XCTUnwrap(arrival(a, dry, listener: listener, from: at, to: end))
                    let first = try XCTUnwrap(arrival(r, wet, listener: listener, from: at, to: end), "\(what) \(label)")
                    XCTAssertGreaterThan(first, direct + 0.5, "source y \(y), \(label) the room came back: \(what) at \(first) ms, direct at \(direct) ms")
                }
            }
        }
    }
}
