import FeralCore
import FeralScene
import XCTest

/// The virtual venue in the render core: simulated mics in place of inputs, hearing performers and
/// speakers, so a loop through the speakers and back into the mics is real.
final class VenueTests: XCTestCase {
    let rate = 48_000.0
    let frames = 64

    /// Input 0 is a performer, input 1 a mic played straight on output 0.
    func micOnOutput() throws -> RenderCore {
        let core = RenderCore(sampleRate: rate)
        let s = RenderState(inputs: 2, outputs: 1)
        s.addGain(input: 1, output: 0, gain: 1)
        try core.publish(s)
        return core
    }

    func venue(performer: (gain: Float, delay: Double)?, speaker: (gain: Float, delay: Double)?) -> VenueSpec {
        var v = VenueSpec()
        v.mics = [VenueSpec.Mic(input: 1,
                                speakers: speaker.map { [VenueSpec.Path(channel: 0, gain: $0.gain, delay: $0.delay)] } ?? [],
                                performers: performer.map { [VenueSpec.Path(channel: 0, gain: $0.gain, delay: $0.delay)] } ?? [])]
        return v
    }

    /// Renders `blocks` buffers with an impulse on input 0 at the start of buffer 2 and a steady 0.3
    /// on input 1 (the card's own signal there, which a simulated mic replaces); returns output 0.
    func run(_ core: RenderCore, blocks: Int) -> [Float] {
        var y: [Float] = []
        for b in 0..<blocks {
            let input = TestBuffers(channels: 2, frames: frames) { c, n in c == 0 ? (b == 2 && n == 0 ? 1 : 0) : 0.3 }
            let out = TestBuffers(channels: 1, frames: frames)
            render(core.pointer, input, out)
            y += out[0]
        }
        return y
    }

    func testAMicHearsAPerformerAtItsGainAndDelayInPlaceOfItsInput() throws {
        let core = try micOnOutput()
        core.setVenue(venue(performer: (0.5, 100), speaker: nil))
        let y = run(core, blocks: 8)
        XCTAssertEqual(core.venueMics, 1)
        let start = 2 * frames
        // Nothing of the card's 0.3 on the mic's input: the simulation stands in for it.
        for (k, v) in y.enumerated() where k >= frames && k != start + 100 { XCTAssertEqual(v, 0, accuracy: 1e-6, "sample \(k)") }
        XCTAssertEqual(y[start + 100], 0.5, accuracy: 1e-5)
    }

    func testTurningTheVenueOffPlaysTheRealInputAgain() throws {
        let core = try micOnOutput()
        core.setVenue(venue(performer: (0.5, 100), speaker: nil))
        _ = run(core, blocks: 4)
        core.setVenue(nil)
        let y = run(core, blocks: 4)
        XCTAssertEqual(core.venueMics, 0)
        XCTAssertEqual(y[3 * frames], 0.3, accuracy: 1e-5)
    }

    func testTheSpeakersReachTheMicsABufferLateSoTheLoopRecirculates() throws {
        let core = try micOnOutput()
        // The mic plays on output 0 and hears output 0 again at half the level, 10 samples plus a buffer later.
        core.setVenue(venue(performer: (1, 0), speaker: (0.5, 10)))
        let y = run(core, blocks: 40)
        let start = 2 * frames
        XCTAssertEqual(y[start], 1, accuracy: 1e-5)
        XCTAssertEqual(y[start + frames + 10], 0.5, accuracy: 1e-5)
        XCTAssertEqual(y[start + 2 * (frames + 10)], 0.25, accuracy: 1e-5)
        XCTAssertEqual(y[start + 3 * (frames + 10)], 0.125, accuracy: 1e-5)
    }

    func testALoopGainOverOneGrows() throws {
        let core = try micOnOutput()
        core.setVenue(venue(performer: (1, 0), speaker: (1.2, 0)))
        let y = run(core, blocks: 30)
        let start = 2 * frames
        XCTAssertGreaterThan(abs(y[start + 8 * frames]), 3, "1.2 to the 8th: the loop feeds back")
        XCTAssertLessThanOrEqual(y.map(abs).max() ?? 0, 4, "a simulated mic clips at +12 dBFS")
    }

    func testTheVenuesOwnReverbReachesEveryMicDecorrelated() throws {
        let core = RenderCore(sampleRate: rate)
        let s = RenderState(inputs: 3, outputs: 2)
        s.addGain(input: 1, output: 0, gain: 1)
        s.addGain(input: 2, output: 1, gain: 1)
        try core.publish(s)
        var v = VenueSpec()
        v.mics = [VenueSpec.Mic(input: 1, speakers: [], performers: [VenueSpec.Path(channel: 0, gain: 0, delay: 0)]),
                  VenueSpec.Mic(input: 2, speakers: [], performers: [VenueSpec.Path(channel: 0, gain: 0, delay: 0)])]
        var room = RoomParams(sampleRate: rate)
        room.on = true
        room.decay = (1, 1, 1)
        v.room = room
        v.roomPerformerGain = 1
        v.roomMicGain = 1
        core.setVenue(v)
        var a: [Float] = [], b: [Float] = []
        for blk in 0..<Int(rate) / frames {
            let input = TestBuffers(channels: 3, frames: frames) { c, n in c == 0 && blk == 2 && n == 0 ? 1 : 0 }
            let out = TestBuffers(channels: 2, frames: frames)
            render(core.pointer, input, out)
            a += out[0]; b += out[1]
        }
        var ab = 0.0, aa = 0.0, bb = 0.0
        for k in a.indices { ab += Double(a[k] * b[k]); aa += Double(a[k] * a[k]); bb += Double(b[k] * b[k]) }
        XCTAssertGreaterThan(aa, 1e-4, "the mics hear the venue's reverb")
        XCTAssertLessThan(abs(ab / (aa * bb).squareRoot()), 0.2)
    }

    func testTheVenueStopsWithTheAudioAndStartsAgainFromSilence() throws {
        let core = try micOnOutput()
        core.setVenue(venue(performer: (1, 0), speaker: (0.9, 0)))
        _ = run(core, blocks: 6)
        core.audioDetached()
        // After a detach the loop holds nothing: with no new performer sound, the mic is silent.
        var y: [Float] = []
        for _ in 0..<6 {
            let input = TestBuffers(channels: 2, frames: frames)
            let out = TestBuffers(channels: 1, frames: frames)
            render(core.pointer, input, out)
            y += out[0]
        }
        XCTAssertEqual(y.map(abs).max() ?? 0, 0, accuracy: 1e-6)
    }
}
