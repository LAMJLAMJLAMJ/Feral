import FeralCore
import FeralScene
import XCTest

/// The late layer in the core: onset, the tail's filters, delayed sends and decorrelated zones.
final class LateLayerTests: XCTestCase {
    let rate = 48_000.0
    let frames = 64

    func state(_ change: (inout RoomParams) -> Void = { _ in }, delay: Double = 0, rooms: Int = 1) -> RenderState {
        let s = RenderState(inputs: 1, outputs: Int(FERAL_ROOM_LINES) * rooms)
        for k in 0..<rooms {
            var p = RoomParams(sampleRate: rate)
            p.on = true
            p.decay = (1, 1, 1)
            p.lineLength = 0.02 * rate
            p.modulation = 0
            p.seed = k
            change(&p)
            s.setRoom(k, p)
            s.addRoomSend(input: 0, room: k, gain: 1)
            if delay > 0 { s.setRoomSendDelay(input: 0, room: k, samples: delay) }
            for j in 0..<Int(FERAL_ROOM_LINES) { s.addRoomOutput(room: k, line: j, output: k * Int(FERAL_ROOM_LINES) + j, gain: 1) }
        }
        return s
    }

    /// Each output's response to an impulse at the start of the second buffer, from that sample on.
    func impulse(_ s: RenderState, seconds: Double) throws -> [[Float]] {
        let core = RenderCore(sampleRate: rate)
        try core.publish(s)
        let outs = s.outputs
        var y = [[Float]](repeating: [], count: outs)
        // A delayed send glides to its delay first: let it settle before the impulse.
        let settle = 600
        for b in 0..<(settle + Int(seconds * rate) / frames) {
            let input = TestBuffers(channels: 1, frames: frames) { _, n in b == settle && n == 0 ? 1 : 0 }
            let out = TestBuffers(channels: outs, frames: frames)
            render(core.pointer, input, out)
            if b >= settle { for j in 0..<outs { y[j] += out[j] } }
        }
        return y
    }

    /// Summed energy per sample.
    func envelope(_ y: [[Float]]) -> [Double] {
        var e = [Double](repeating: 0, count: y[0].count)
        for ch in y { for k in ch.indices { e[k] += Double(ch[k]) * Double(ch[k]) } }
        return e
    }

    func firstSound(_ y: [[Float]]) -> Int { envelope(y).firstIndex { $0 > 1e-12 } ?? .max }

    func energy(_ e: [Double], _ r: Range<Int>) -> Double { e[r].reduce(0, +) }

    func testOnsetBuildsTheTailUp() throws {
        let plain = envelope(try impulse(state(), seconds: 1))
        let built = envelope(try impulse(state { $0.onset = 0.08 * rate }, seconds: 1))
        let early = 0..<Int(0.03 * rate)
        // Much less in the first 30 ms, about the same energy overall.
        XCTAssertLessThan(energy(built, early), 0.3 * energy(plain, early))
        XCTAssertEqual(10 * log10(energy(built, 0..<built.count) / energy(plain, 0..<plain.count)), 0, accuracy: 1.5)
    }

    func testTheFiltersShapeTheTail() throws {
        let plain = try impulse(state(), seconds: 1)
        let filtered = try impulse(state { $0.hpfHz = 400; $0.lpfHz = 2000 }, seconds: 1)
        func power(_ y: [[Float]], hz: Double) -> Double {
            let w = 2 * Double.pi * hz / rate
            return y.reduce(0) { total, ch in
                var re = 0.0, im = 0.0
                for (n, v) in ch.enumerated() where v != 0 { re += Double(v) * cos(w * Double(n)); im -= Double(v) * sin(w * Double(n)) }
                return total + re * re + im * im
            }
        }
        XCTAssertLessThan(power(filtered, hz: 60) / power(plain, hz: 60), 0.05, "lows cut")
        XCTAssertLessThan(power(filtered, hz: 12_000) / power(plain, hz: 12_000), 0.05, "highs cut")
        XCTAssertEqual(10 * log10(power(filtered, hz: 900) / power(plain, hz: 900)), 0, accuracy: 3, "the middle passes")
    }

    func testADelayedSendArrivesLater() throws {
        let now = firstSound(try impulse(state(), seconds: 0.5))
        let later = firstSound(try impulse(state(delay: 0.05 * rate), seconds: 0.5))
        XCTAssertEqual(later - now, Int(0.05 * rate), accuracy: 2)
    }

    func testZonesWithSeedsAreDecorrelated() throws {
        let y = try impulse(state(rooms: 2), seconds: 1)
        let lines = Int(FERAL_ROOM_LINES)
        // Line 0 of room 0 against line 0 of room 1: the same settings, other seeds.
        let a = y[0], b = y[lines]
        let ab = zip(a, b).reduce(0.0) { $0 + Double($1.0) * Double($1.1) }
        let aa = a.reduce(0.0) { $0 + Double($1) * Double($1) }, bb = b.reduce(0.0) { $0 + Double($1) * Double($1) }
        XCTAssertLessThan(abs(ab) / (aa * bb).squareRoot(), 0.3)
    }
}
