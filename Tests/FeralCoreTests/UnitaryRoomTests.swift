import FeralCore
import FeralScene
import XCTest

/// A unitary room (active acoustics): Poletti's multichannel all-pass, fed one line per room mic.
final class UnitaryRoomTests: XCTestCase {
    let rate = 48_000.0
    let frames = 64

    /// Input 0 sent straight into `line` of a unitary room (or the summed input when nil); each of
    /// the 16 lines on its own output.
    func state(line: Int?, unitary: Bool = true, decay: Double = 0.4, bands: (Double, Double) = (1, 1)) -> RenderState {
        let s = RenderState(inputs: 1, outputs: Int(FERAL_ROOM_LINES))
        var p = RoomParams(sampleRate: rate)
        p.on = true
        p.decay = (decay * bands.0, decay, decay * bands.1)
        p.lineLength = 0.02 * rate
        p.modulation = 0
        p.unitary = unitary
        s.setRoom(0, p)
        s.addRoomSend(input: 0, room: 0, gain: 1)
        if let line { s.setRoomSendLine(input: 0, room: 0, line: line) }
        for j in 0..<Int(FERAL_ROOM_LINES) { s.addRoomOutput(room: 0, line: j, output: j, gain: 1) }
        return s
    }

    /// The 16 outputs' response to an impulse at the start of the second buffer (once the send has
    /// ramped up), from that sample on.
    func impulse(_ s: RenderState, seconds: Double) throws -> [[Float]] {
        let core = RenderCore(sampleRate: rate)
        try core.publish(s)
        let lines = Int(FERAL_ROOM_LINES)
        var y = [[Float]](repeating: [], count: lines)
        for b in 0..<(Int(seconds * rate) / frames) {
            let input = TestBuffers(channels: 1, frames: frames) { _, n in b == 1 && n == 0 ? 1 : 0 }
            let out = TestBuffers(channels: lines, frames: frames)
            render(core.pointer, input, out)
            if b >= 1 { for j in 0..<lines { y[j] += out[j] } }
        }
        return y
    }

    func energy(_ y: [[Float]]) -> Double { y.reduce(0) { $0 + $1.reduce(0) { $0 + Double($1) * Double($1) } } }

    /// Sum over the outputs of |Y_j(f)|² at frequency f (a direct DFT).
    func power(_ y: [[Float]], hz: Double) -> Double {
        var total = 0.0
        let w = 2 * Double.pi * hz / rate
        for ch in y {
            var re = 0.0, im = 0.0
            for (n, v) in ch.enumerated() where v != 0 {
                re += Double(v) * cos(w * Double(n))
                im -= Double(v) * sin(w * Double(n))
            }
            total += re * re + im * im
        }
        return total
    }

    func testALineSendHasPowerGainOneAtEveryFrequency() throws {
        let y = try impulse(state(line: 3), seconds: 3)
        XCTAssertEqual(energy(y), 1, accuracy: 0.01, "an all-pass keeps the input's energy")
        for hz in stride(from: 50.0, through: 15_000, by: 997) {
            XCTAssertEqual(10 * log10(power(y, hz: hz)), 0, accuracy: 0.1, "flat at \(hz) Hz")
        }
    }

    func testANormalRoomIsNotFlat() throws {
        // The same network without the all-pass's feedforward: its power response wanders by dB.
        let y = try impulse(state(line: 3, unitary: false), seconds: 3)
        let db = stride(from: 50.0, through: 15_000, by: 997).map { 10 * log10(power(y, hz: $0)) }
        XCTAssertGreaterThan((db.max() ?? 0) - (db.min() ?? 0), 3)
    }

    func testTheTailStillDecaysAtTheRoomsDecay() throws {
        let y = try impulse(state(line: 0, decay: 1.0), seconds: 2.5)
        // Energy left after 0.5 s against after 1.0 s: 60 dB per second means 30 dB apart.
        let n = y[0].count
        var e = [Double](repeating: 0, count: n)
        for ch in y { for k in 0..<n { e[k] += Double(ch[k]) * Double(ch[k]) } }
        func left(_ t: Double) -> Double { e[Int(t * rate)...].reduce(0, +) }
        XCTAssertEqual(10 * log10(left(0.5) / left(1.0)), 30, accuracy: 4)
    }

    func testTheSummedSendsHearOnlyTheTailAtANormalRoomsLevel() throws {
        let unitary = try impulse(state(line: nil, decay: 2), seconds: 4)
        let normal = try impulse(state(line: nil, unitary: false, decay: 2), seconds: 4)
        // Nothing comes out at once (the all-pass's instantaneous part is taken off), and the tail's
        // energy is within 1.5 dB of a normal room's.
        for j in unitary.indices { XCTAssertEqual(unitary[j][0], 0, accuracy: 1e-6) }
        XCTAssertEqual(10 * log10(energy(unitary) / energy(normal)), 0, accuracy: 1.5)
    }

    func testDampedBandsStayStable() throws {
        // Low and high bands decaying differently from the middle one bend the all-pass; it must still
        // die away.
        let y = try impulse(state(line: 5, decay: 1.5, bands: (1.4, 0.4)), seconds: 6)
        let tail = y.reduce(0.0) { $0 + $1.suffix(4800).reduce(0) { $0 + Double($1) * Double($1) } }
        XCTAssertLessThan(tail, 1e-6)
        XCTAssertLessThan(energy(y), 1.5)
    }
}
