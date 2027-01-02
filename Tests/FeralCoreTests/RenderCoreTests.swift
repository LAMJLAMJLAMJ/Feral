import FeralCore
import FeralScene
import Foundation
import XCTest

final class RenderCoreTests: XCTestCase {
    let frames = 64

    /// A different, recognisable signal on every input.
    func signal(_ channel: Int, _ n: Int) -> Float { Float(channel + 1) * 0.01 + Float(n) * 0.0001 }

    func testMetersReadPeaksAndRMS() throws {
        let core = RenderCore(sampleRate: 48_000)
        // Input 1 to output 1, input 2 to output 2 at half gain.
        core.publish(try Routing(routes: [Route(inputs: "1", outputs: "1"), Route(inputs: "2", outputs: "2", gainDB: -6.0206)],
                                 inputs: 2, outputs: 3))
        var phase = 0.0
        for _ in 0..<1500 {
            let input = TestBuffers(channels: 2, frames: frames) { c, _ in
                if c == 1 { return 0.25 }
                phase += 2 * Double.pi * 1000 / 48_000
                return Float(0.5 * sin(phase))
            }
            render(core.pointer, input, TestBuffers(channels: 3, frames: frames))
        }
        let m = core.readMeters(inputs: 2, outputs: 3)
        XCTAssertEqual(m.inputPeak[0], 0.5, accuracy: 0.001)
        XCTAssertEqual(m.inputRMS[0], Float(0.5 / 2.0.squareRoot()), accuracy: 0.002)
        XCTAssertEqual(m.inputPeak[1], 0.25, accuracy: 1e-6)
        XCTAssertEqual(m.inputRMS[1], 0.25, accuracy: 0.001)
        XCTAssertEqual(m.outputPeak[0], 0.5, accuracy: 0.001)
        XCTAssertEqual(m.outputPeak[1], 0.125, accuracy: 1e-4)
        XCTAssertEqual(m.outputRMS[1], 0.125, accuracy: 0.001)
        XCTAssertEqual(m.outputPeak[2], 0)
        XCTAssertEqual(m.outputRMS[2], 0)
        // Reading starts the peaks again; the RMS stays.
        let again = core.readMeters(inputs: 2, outputs: 3)
        XCTAssertEqual(again.inputPeak[0], 0)
        XCTAssertEqual(again.inputRMS[0], m.inputRMS[0])

        // A channel that stops falls to silence: power falls by e^-1 every 300 ms, so the level is about -29 dB after 2 s.
        for _ in 0..<1500 { render(core.pointer, TestBuffers(channels: 0, frames: frames), TestBuffers(channels: 3, frames: frames)) }
        let quiet = core.readMeters(inputs: 2, outputs: 3)
        XCTAssertLessThan(quiet.inputRMS[1], 0.25 * 0.05)
        XCTAssertLessThan(quiet.outputRMS[0], 0.5 * 0.05)
    }

    func testInputCompressorAndLinkedPair() throws {
        let core = RenderCore(sampleRate: 48_000)
        let state = RenderState(inputs: 2, outputs: 2)
        state.addGain(input: 0, output: 0, gain: 1)
        state.addDelay(input: 1, output: 1, gain: 1, delay: 0)
        // -20 dB threshold, 4:1, instant attack, +6 dB makeup; the two inputs linked like a stereo pair.
        let comp = Compressor(on: true, thresholdDB: -20, ratio: 4, attackMS: 0.01, releaseMS: 1000, makeupDB: 6.0206)
        state.setInput(0, InputParams(eq: nil, compressor: comp, link: 1, sampleRate: 48_000))
        state.setInput(1, InputParams(eq: nil, compressor: comp, link: 0, sampleRate: 48_000))
        try core.publish(state)
        let out = TestBuffers(channels: 2, frames: frames)
        for _ in 0..<20 {
            render(core.pointer, TestBuffers(channels: 2, frames: frames) { c, _ in c == 0 ? 0.5 : 0.01 }, out)
        }
        // 0.5 is 14 dB over 0.1; 4:1 leaves 3.5 dB over, and makeup doubles it.
        XCTAssertEqual(out[0][frames - 1], 2 * 0.1 * pow(5, 0.25), accuracy: 1e-3)
        // The quiet side ducks by the same 10.5 dB, because the loud side drives both.
        XCTAssertEqual(out[1][frames - 1], 2 * 0.01 * pow(5, -0.75), accuracy: 1e-4)
        let r = core.readReduction(inputs: 2)
        XCTAssertEqual(r[0], 10.48, accuracy: 0.05)
        XCTAssertEqual(r[1], 10.48, accuracy: 0.05)
    }

    func testThreeInputRingCompressesAlike() throws {
        // A multichannel stem links each channel to the next and the last back to the first.
        let core = RenderCore(sampleRate: 48_000)
        let state = RenderState(inputs: 3, outputs: 3)
        for k in 0..<3 { state.addGain(input: k, output: k, gain: 1) }
        let comp = Compressor(on: true, thresholdDB: -20, ratio: 4, attackMS: 0.01, releaseMS: 1000, makeupDB: 0)
        for k in 0..<3 { state.setInput(k, InputParams(eq: nil, compressor: comp, link: (k + 1) % 3, sampleRate: 48_000)) }
        try core.publish(state)
        let out = TestBuffers(channels: 3, frames: frames)
        for _ in 0..<20 {
            // The last channel is the loud one: it drives the other two.
            render(core.pointer, TestBuffers(channels: 3, frames: frames) { c, _ in c == 2 ? 0.5 : 0.01 }, out)
        }
        XCTAssertEqual(out[2][frames - 1], 0.1 * pow(5, 0.25), accuracy: 1e-3)
        XCTAssertEqual(out[0][frames - 1], 0.01 * pow(5, -0.75), accuracy: 1e-4)
        XCTAssertEqual(out[1][frames - 1], 0.01 * pow(5, -0.75), accuracy: 1e-4)
        let r = core.readReduction(inputs: 3)
        for k in 0..<3 { XCTAssertEqual(r[k], 10.48, accuracy: 0.05) }
    }

    func testDualBandWeighsTheBandsEitherSideOfTheCrossover() throws {
        // Three inputs with a 400 Hz crossover: low band only, high band only, and both at unity.
        let core = RenderCore(sampleRate: 48_000)
        let state = RenderState(inputs: 3, outputs: 3)
        for k in 0..<3 { state.addGain(input: k, output: k, gain: 1) }
        for (k, g) in [(1.0, 0.0), (0.0, 1.0), (1.0, 1.0)].enumerated() {
            var p = InputParams()
            p.setDualBand(low: g.0, high: g.1, hz: 400, sampleRate: 48_000)
            state.setInput(k, p)
        }
        try core.publish(state)
        func rms(_ hz: Double) -> [Double] {
            var phase = 0.0
            var sums = [0.0, 0.0, 0.0]
            let out = TestBuffers(channels: 3, frames: 256)
            for block in 0..<80 {
                let start = phase
                render(core.pointer, TestBuffers(channels: 3, frames: 256) { _, n in
                    Float(sin(start + 2 * .pi * hz * Double(n) / 48_000))
                }, out)
                phase += 2 * .pi * hz * 256 / 48_000
                if block >= 40 { for c in 0..<3 { for n in 0..<256 { sums[c] += Double(out[c][n] * out[c][n]) } } }
            }
            return sums.map { ($0 / (40 * 256)).squareRoot() * 2.0.squareRoot() }
        }
        let low = rms(50), high = rms(5000)
        XCTAssertEqual(low[0], 1, accuracy: 0.02, "the low band passes 50 Hz")
        XCTAssertLessThan(low[1], 0.01, "the high band takes none of it")
        XCTAssertLessThan(high[0], 0.01)
        XCTAssertEqual(high[1], 1, accuracy: 0.02)
        // Both at unity: the bands add back up flat (an all-pass).
        XCTAssertEqual(low[2], 1, accuracy: 0.02)
        XCTAssertEqual(high[2], 1, accuracy: 0.02)
        XCTAssertEqual(rms(400)[2], 1, accuracy: 0.02)
    }

    func testGateClosesHoldsAndOpensWithItsLinkedPartner() throws {
        let core = RenderCore(sampleRate: 48_000)
        let state = RenderState(inputs: 2, outputs: 2)
        state.addGain(input: 0, output: 0, gain: 1)
        state.addGain(input: 1, output: 1, gain: 1)
        // -40 dB threshold, 40 dB range, fast attack, 10 ms hold, 50 ms release.
        let g = SourceGate(on: true, thresholdDB: -40, rangeDB: 40, attackMS: 0.1, holdMS: 10, releaseMS: 50, hysteresisDB: 4)
        state.setInput(0, InputParams(eq: nil, compressor: nil, link: 1, sampleRate: 48_000, gate: g))
        state.setInput(1, InputParams(eq: nil, compressor: nil, link: 0, sampleRate: 48_000, gate: g))
        try core.publish(state)
        let out = TestBuffers(channels: 2, frames: 256)
        func run(_ blocks: Int, _ a: Float, _ b: Float) {
            for _ in 0..<blocks { render(core.pointer, TestBuffers(channels: 2, frames: 256) { c, _ in c == 0 ? a : b }, out) }
        }
        // Quiet on both sides (-60 dB): after the hold and release the gate is 40 dB down.
        run(200, 0.001, 0.001)
        XCTAssertEqual(out[0][255], 0.001 * 0.01, accuracy: 1e-6)
        XCTAssertEqual(core.readGateReduction(inputs: 2)[0], 40, accuracy: 0.1)
        // Loud on the left only (-20 dB): both sides open, since the pair shares its key.
        run(4, 0.1, 0.001)
        XCTAssertEqual(out[0][255], 0.1, accuracy: 1e-5)
        XCTAssertEqual(out[1][255], 0.001, accuracy: 1e-6)
        // Back to -42 dB: within the hysteresis it stays open.
        run(50, 0.008, 0.008)
        XCTAssertEqual(out[0][255], 0.008, accuracy: 1e-6)
        // Just after it drops to -60 dB the hold keeps it open; then it closes over the release.
        run(1, 0.001, 0.001)
        XCTAssertEqual(out[0][100], 0.001, accuracy: 1e-6)
        run(40, 0.001, 0.001)
        XCTAssertEqual(out[0][255], 0.001 * 0.01, accuracy: 1e-6)
        // Turned off: it opens again.
        let plain = RenderState(inputs: 2, outputs: 2)
        plain.addGain(input: 0, output: 0, gain: 1)
        try core.publish(plain)
        run(20, 0.001, 0.001)
        XCTAssertEqual(out[0][255], 0.001, accuracy: 1e-6)
    }

    func testExpanderAndKeyFilter() throws {
        func level(_ g: SourceGate, amplitude: Double, hz: Double) throws -> Float {
            let core = RenderCore(sampleRate: 48_000)
            let state = RenderState(inputs: 1, outputs: 1)
            state.addGain(input: 0, output: 0, gain: 1)
            state.setInput(0, InputParams(eq: nil, compressor: nil, link: nil, sampleRate: 48_000, gate: g))
            try core.publish(state)
            var phase = 0.0, peak: Float = 0
            let out = TestBuffers(channels: 1, frames: 256)
            for k in 0..<300 {
                render(core.pointer, TestBuffers(channels: 1, frames: 256) { _, _ in
                    phase += 2 * Double.pi * hz / 48_000
                    return Float(amplitude * sin(phase))
                }, out)
                if k > 250 { peak = max(peak, out[0].map(abs).max() ?? 0) }
            }
            return peak
        }
        // 1:2 expander at -20 dB: a tone 10 dB under comes out 20 dB under.
        let e = SourceGate(on: true, mode: .expander, thresholdDB: -20, rangeDB: 60, ratio: 2, attackMS: 1, holdMS: 0, releaseMS: 50)
        XCTAssertEqual(try level(e, amplitude: 0.0316, hz: 1000), 0.01, accuracy: 0.0015)
        XCTAssertEqual(try level(e, amplitude: 0.3, hz: 1000), 0.3, accuracy: 0.003)
        // A gate keyed through a 2 kHz high-pass stays shut for a loud 100 Hz tone but opens for 5 kHz.
        let g = SourceGate(on: true, thresholdDB: -30, rangeDB: 60, attackMS: 0.5, holdMS: 20, releaseMS: 100, keyHighPassHz: 2000)
        XCTAssertLessThan(try level(g, amplitude: 0.05, hz: 100), 0.001)
        XCTAssertEqual(try level(g, amplitude: 0.05, hz: 5000), 0.05, accuracy: 0.002)
    }

    func testMultibandSumsFlatAndCompressesOneBand() throws {
        func run(_ comp: Compressor, hz: Double) throws -> Float {
            let core = RenderCore(sampleRate: 48_000)
            let state = RenderState(inputs: 1, outputs: 1)
            state.addGain(input: 0, output: 0, gain: 1)
            state.setInput(0, InputParams(eq: nil, compressor: comp, link: nil, sampleRate: 48_000))
            try core.publish(state)
            var phase = 0.0, peak: Float = 0
            let out = TestBuffers(channels: 1, frames: 256)
            for k in 0..<400 {
                render(core.pointer, TestBuffers(channels: 1, frames: 256) { _, _ in
                    phase += 2 * Double.pi * hz / 48_000
                    return Float(0.5 * sin(phase))
                }, out)
                if k > 300 { peak = max(peak, out[0].map(abs).max() ?? 0) }
            }
            return peak
        }
        // No band compresses (ratio 1): the bands add back up to the input's level.
        let flat = Compressor(on: true, multiband: true, bands: Array(repeating: CompressorBand(ratio: 1), count: 3))
        for hz in [51.0, 199.0, 1001.0, 3001.0, 9001.0] {
            XCTAssertEqual(try run(flat, hz: hz), 0.5, accuracy: 0.01, "\(hz) Hz")
        }
        // Only the high band compresses: a low tone passes, a high one comes down.
        var high = flat
        high.bands[2] = CompressorBand(thresholdDB: -20, ratio: 10, attackMS: 1, releaseMS: 500)
        XCTAssertEqual(try run(high, hz: 101), 0.5, accuracy: 0.01)
        XCTAssertLessThan(try run(high, hz: 10_001), 0.2)
    }

    func testAnalysisTapKeepsBeforeAndAfter() throws {
        let core = RenderCore(sampleRate: 48_000)
        let state = RenderState(inputs: 2, outputs: 1)
        state.addGain(input: 1, output: 0, gain: 1)
        var comp = Compressor(on: true, ratio: 1.01)
        comp.makeupDB = 6.0206
        state.setInput(1, InputParams(eq: nil, compressor: comp, link: nil, sampleRate: 48_000))
        try core.publish(state)
        core.setAnalysisInput(1)
        render(core.pointer, TestBuffers(channels: 2, frames: frames) { c, _ in c == 1 ? 0.01 : 0.3 }, TestBuffers(channels: 1, frames: frames))
        let a = core.readAnalysis(frames: 128)
        XCTAssertEqual(a.written, UInt64(frames))
        XCTAssertEqual(a.pre[0], 0, "padded before the first sample")
        XCTAssertEqual(a.pre[127], 0.01, accuracy: 1e-6)
        XCTAssertEqual(a.post[127], 0.02, accuracy: 1e-4, "after the makeup gain")
        core.setAnalysisInput(nil)
    }

    func testTimecodeTapCarriesLTCThrough() throws {
        let core = RenderCore(sampleRate: 48_000)
        try core.publish(RenderState(inputs: 2, outputs: 1))
        core.setTimecodeInput(1)
        let ltc = LTCDecoder.encode(start: Timecode(1, 0, 0, 0, fps: 25), frames: 10, sampleRate: 48_000)
        var position: UInt64 = 0
        var heard: [Float] = []
        var k = 0
        while k + frames <= ltc.count {
            let chunk = Array(ltc[k..<(k + frames)])
            render(core.pointer, TestBuffers(channels: 2, frames: frames) { c, n in c == 1 ? chunk[n] : 0 }, TestBuffers(channels: 1, frames: frames))
            heard += core.readTimecode(after: &position)
            k += frames
        }
        XCTAssertEqual(heard, Array(ltc[0..<k]))
        var d = LTCDecoder(sampleRate: 48_000)
        XCTAssertEqual(d.feed(heard).first?.timecode.description, "01:00:00:01")
        // A reader that falls far behind skips to the oldest kept sample.
        var behind: UInt64 = 0
        for _ in 0..<(Int(FERAL_TIMECODE_FRAMES) / frames + 4) {
            render(core.pointer, TestBuffers(channels: 2, frames: frames) { _, _ in 0.1 }, TestBuffers(channels: 1, frames: frames))
        }
        XCTAssertEqual(core.readTimecode(after: &behind).count, Int(FERAL_TIMECODE_FRAMES))
        core.setTimecodeInput(nil)
    }

    func testSpectrumReadsASineAtItsLevel() {
        let samples = (0..<Spectrum.fftSize).map { Float(0.5 * sin(2 * Double.pi * 1000 * Double($0) / 48_000)) }
        let s = Spectrum.analyse(samples, sampleRate: 48_000)
        XCTAssertEqual(s.count, Spectrum.points)
        let i = (0..<Spectrum.points).min { abs(Spectrum.frequency($0) - 1000) < abs(Spectrum.frequency($1) - 1000) }!
        XCTAssertEqual(s[i], -6.02, accuracy: 1.5)
        XCTAssertLessThan(s[0], -60, "nothing at 20 Hz")
    }

    func testInputDelayTrimAndPolarity() throws {
        let core = RenderCore(sampleRate: 48_000)
        let state = RenderState(inputs: 1, outputs: 1)
        state.addGain(input: 0, output: 0, gain: 1)
        // 100 samples late, -6 dB, inverted.
        state.setInput(0, InputParams(eq: nil, compressor: nil, link: nil, sampleRate: 48_000, trimDB: -6.0206,
                                      invert: true, delayMS: 100.0 / 48))
        try core.publish(state)
        var n = 0
        var hits: [(Int, Float)] = []
        let out = TestBuffers(channels: 1, frames: 64)
        for _ in 0..<500 {
            render(core.pointer, TestBuffers(channels: 1, frames: 64) { _, _ in defer { n += 1 }; return n % 3000 == 0 ? 1 : 0 }, out)
            for (m, v) in out[0].enumerated() where abs(v) > 1e-6 { hits.append((n - 64 + m, v)) }
        }
        // Once the delay has glided out to 100 samples (0.5 % a sample: about 20 000 samples), each
        // click comes out 100 samples late.
        let late = hits.filter { $0.0 > 22_000 }
        XCTAssertFalse(late.isEmpty)
        for (at, v) in late {
            XCTAssertEqual(at % 3000, 100)
            XCTAssertEqual(v, -0.5, accuracy: 1e-4)
        }
    }

    func testInputEQ() throws {
        let core = RenderCore(sampleRate: 48_000)
        let state = RenderState(inputs: 1, outputs: 1)
        state.addGain(input: 0, output: 0, gain: 1)
        // A low shelf of -12 dB at 1 kHz: DC comes out a quarter.
        let eq = SourceEQ(on: true, lowHz: 1000, lowDB: -12.0412)
        state.setInput(0, InputParams(eq: eq, compressor: nil, link: nil, sampleRate: 48_000))
        try core.publish(state)
        let out = TestBuffers(channels: 1, frames: frames)
        for _ in 0..<200 { render(core.pointer, TestBuffers(channels: 1, frames: frames) { _, _ in 1 }, out) }
        XCTAssertEqual(out[0][frames - 1], 0.25, accuracy: 1e-3)
        // EQ off passes the input untouched.
        let plain = RenderState(inputs: 1, outputs: 1)
        plain.addGain(input: 0, output: 0, gain: 1)
        try core.publish(plain)
        for _ in 0..<4 { render(core.pointer, TestBuffers(channels: 1, frames: frames) { _, _ in 1 }, out) }
        XCTAssertEqual(out[0][frames - 1], 1, accuracy: 1e-6)
        // Every band in use: high-pass, two shelves and three peaks fit the core's sections, with one
        // left for air absorption.
        let full = SourceEQ(on: true, highPassHz: 80, lowDB: 2, lowMidDB: -3, midDB: 1, highMidDB: -2, highDB: 3)
        XCTAssertEqual(full.bands.count, InputParams.bands - 1)
        XCTAssertEqual(InputParams(eq: full, compressor: nil, link: nil, sampleRate: 48_000).eq.count, 6)
        let air = InputParams(eq: nil, compressor: nil, link: nil, sampleRate: 48_000, airDB: -6)
        XCTAssertEqual(air.eq.count, InputParams.bands, "flat sections, then the air shelf last")
        XCTAssertEqual(air.eq.prefix(6).filter { $0 != .flat }.count, 0)
        XCTAssertFalse(air.isPlain)
    }

    func testSilentBeforeAnyRouting() {
        let core = RenderCore(sampleRate: 48_000)
        let input = TestBuffers(channels: 2, frames: frames) { _, _ in 1 }
        let output = TestBuffers(channels: 2, frames: frames) { _, _ in 9 }
        render(core.pointer, input, output)
        XCTAssertEqual(output[0], [Float](repeating: 0, count: frames))
        XCTAssertEqual(output[1], [Float](repeating: 0, count: frames))
    }

    func testPassthroughFadesInThenIsExact() throws {
        let core = RenderCore(sampleRate: 48_000)
        core.publish(try Routing(routes: [], inputs: 128, outputs: 128))
        let input = TestBuffers(channels: 128, frames: frames, fill: signal)
        let output = TestBuffers(channels: 128, frames: frames)

        // The first buffer after start fades in from silence.
        render(core.pointer, input, output)
        for c in [0, 63, 127] {
            for n in [0, frames / 2, frames - 1] {
                let expected = signal(c, n) * Float(n + 1) / Float(frames)
                XCTAssertEqual(output[c][n], expected, accuracy: 1e-6)
            }
        }
        // Then every output is its input, exactly.
        render(core.pointer, input, output)
        for c in 0..<128 { XCTAssertEqual(output[c], input[c], "output \(c + 1)") }
    }

    func testMatrixSumsAndScales() throws {
        let core = RenderCore(sampleRate: 48_000)
        let routing = try Routing(routes: [
            Route(inputs: "1", outputs: "1-2"),                 // input 1 to outputs 1 and 2
            Route(inputs: "2-3", outputs: "3", gainDB: -6.0206), // inputs 2 and 3 summed at half gain
        ], inputs: 3, outputs: 4)
        core.publish(routing)
        let input = TestBuffers(channels: 3, frames: frames, fill: signal)
        let output = TestBuffers(channels: 4, frames: frames)
        render(core.pointer, input, output)
        render(core.pointer, input, output)
        for n in 0..<frames {
            XCTAssertEqual(output[0][n], signal(0, n), accuracy: 1e-7)
            XCTAssertEqual(output[1][n], signal(0, n), accuracy: 1e-7)
            XCTAssertEqual(output[2][n], 0.5 * (signal(1, n) + signal(2, n)), accuracy: 1e-6)
            XCTAssertEqual(output[3][n], 0)
        }
    }

    func testNewStateRampsOverOneBuffer() throws {
        let core = RenderCore(sampleRate: 48_000)
        core.publish(try Routing(routes: [Route(inputs: "1", outputs: "1")], inputs: 1, outputs: 1))
        let input = TestBuffers(channels: 1, frames: frames) { _, _ in 1 }
        let output = TestBuffers(channels: 1, frames: frames)
        render(core.pointer, input, output)
        render(core.pointer, input, output)
        XCTAssertEqual(output[0], [Float](repeating: 1, count: frames))

        core.publish(try Routing(routes: [Route(inputs: "1", outputs: "1", gainDB: -6.0206)], inputs: 1, outputs: 1))
        render(core.pointer, input, output)
        for n in 0..<frames {
            XCTAssertEqual(output[0][n], 1 - 0.5 * Float(n + 1) / Float(frames), accuracy: 1e-5, "sample \(n)")
        }
        render(core.pointer, input, output)
        for n in 0..<frames { XCTAssertEqual(output[0][n], 0.5, accuracy: 1e-5) }

        // A route that goes away ramps down to silence rather than stopping dead.
        core.publish(try Routing(routes: [Route(inputs: "1", outputs: "1", gainDB: -200)], inputs: 1, outputs: 1))
        render(core.pointer, input, output)
        XCTAssertEqual(output[0][0], 0.5 * (1 - 1 / Float(frames)), accuracy: 1e-5)
        XCTAssertEqual(output[0][frames - 1], 0, accuracy: 1e-6)
    }

    func testChannelsTheMatrixDoesNotHave() throws {
        let core = RenderCore(sampleRate: 48_000)
        core.publish(try Routing(routes: [], inputs: 4, outputs: 2))
        // Only one input buffer is given, and a third output the matrix does not have.
        let input = TestBuffers(channels: 1, frames: frames) { _, _ in 1 }
        let output = TestBuffers(channels: 3, frames: frames) { _, _ in 9 }
        render(core.pointer, input, output)
        render(core.pointer, input, output)
        XCTAssertEqual(output[0], [Float](repeating: 1, count: frames))
        XCTAssertEqual(output[1], [Float](repeating: 0, count: frames), "its input was not given")
        XCTAssertEqual(output[2], [Float](repeating: 0, count: frames), "not in the matrix")

        // A null input pointer is a silent input.
        let ins: [UnsafePointer<Float>?] = [nil]
        let outs: [UnsafeMutablePointer<Float>?] = output.channels
        feral_core_render(core.pointer, ins, 1, outs, 3, Int32(frames))
        XCTAssertEqual(output[0], [Float](repeating: 0, count: frames))
    }

    func testCollectFreesOnlyStatesTheAudioThreadHasPassed() throws {
        let core = RenderCore(sampleRate: 48_000)
        let routing = try Routing(routes: [], inputs: 2, outputs: 2)
        let input = TestBuffers(channels: 2, frames: frames)
        let output = TestBuffers(channels: 2, frames: frames)

        core.publish(routing)
        render(core.pointer, input, output) // the audio thread now uses state 1
        core.publish(routing)
        core.publish(routing)
        XCTAssertEqual(core.collect(), 0, "state 1 is in use and 2 and 3 are newer")
        XCTAssertEqual(core.liveStates, 3)

        render(core.pointer, input, output) // skips state 2 and moves to 3
        XCTAssertEqual(core.stats().currentState, 3)
        XCTAssertEqual(core.collect(), 2)
        XCTAssertEqual(core.liveStates, 1)
        XCTAssertEqual(core.collect(), 0, "the newest state is never freed")
    }

    func testDetachingFreesOldStatesAndFadesInAgain() throws {
        let core = RenderCore(sampleRate: 48_000)
        let input = TestBuffers(channels: 1, frames: frames) { _, _ in 1 }
        let output = TestBuffers(channels: 1, frames: frames)
        core.publish(try Routing(routes: [], inputs: 1, outputs: 1))
        render(core.pointer, input, output)
        render(core.pointer, input, output)
        // The device stops; meanwhile the routing changes a few times.
        core.audioDetached()
        for _ in 0..<5 { core.publish(try Routing(routes: [], inputs: 1, outputs: 1)) }
        core.audioDetached()
        XCTAssertEqual(core.collect(), 5)
        XCTAssertEqual(core.liveStates, 1)
        // On restart the first buffer fades in, so the device does not start with a click.
        render(core.pointer, input, output)
        XCTAssertEqual(output[0][0], 1 / Float(frames), accuracy: 1e-6)
        XCTAssertEqual(output[0][frames - 1], 1, accuracy: 1e-6)
    }

    func testStats() throws {
        let core = RenderCore(sampleRate: 48_000)
        core.publish(try Routing(routes: [], inputs: 8, outputs: 8))
        let input = TestBuffers(channels: 8, frames: frames)
        let output = TestBuffers(channels: 8, frames: frames)
        for _ in 0..<10 { render(core.pointer, input, output) }
        let s = core.stats(resetMaxLoad: true)
        XCTAssertEqual(s.buffers, 10)
        XCTAssertEqual(s.stateSwaps, 1)
        XCTAssertEqual(s.currentState, 1)
        XCTAssertGreaterThan(s.maxLoad, 0)
        XCTAssertEqual(core.stats().maxLoad, 0, "reset")
    }

    /// The control thread publishes as fast as it can while the audio thread renders and a third
    /// thread frees old states. Every output sample must come from a whole state (gain 0.5 or 1,
    /// or a ramp between them), never a torn or freed one. Run under the thread sanitizer in CI.
    func testPublishingWhileRendering() throws {
        let core = RenderCore(sampleRate: 48_000)
        let half = try Routing(routes: [Route(inputs: "1-8", outputs: "1-8", gainDB: -6.0206)], inputs: 8, outputs: 8)
        let full = try Routing(routes: [], inputs: 8, outputs: 8)
        core.publish(full)
        let input = TestBuffers(channels: 8, frames: 32) { _, _ in 1 }
        let output = TestBuffers(channels: 8, frames: 32)
        render(core.pointer, input, output) // the fade-in

        let publishes = 20_000
        let done = DispatchGroup()
        let stop = ManagedAtomicFlag()
        done.enter()
        Thread.detachNewThread {
            for k in 0..<publishes { core.publish(k % 2 == 0 ? half : full) }
            stop.set()
            done.leave()
        }
        done.enter()
        Thread.detachNewThread {
            while !stop.isSet { core.collect() }
            done.leave()
        }
        var bad = 0
        var buffers = 0
        while !stop.isSet || buffers < 100 {
            render(core.pointer, input, output)
            buffers += 1
            for c in 0..<8 { for v in output[c] where v < 0.5 - 1e-5 || v > 1 + 1e-5 { bad += 1 } }
        }
        done.wait()
        render(core.pointer, input, output)
        core.collect()
        XCTAssertEqual(bad, 0)
        XCTAssertEqual(core.liveStates, 1)
        XCTAssertEqual(core.stats().currentState, UInt64(publishes + 1))
    }

    /// 128 by 128 at a 64-frame buffer must use a small share of the buffer's 1.33 ms, even with
    /// every input routed to every output (16,384 gains, far more than a real show's matrix).
    func testFullMatrixFitsTheBuffer() throws {
        #if DEBUG
        throw XCTSkip("timing is only meaningful in a release build (swift test -c release)")
        #else
        let core = RenderCore(sampleRate: 48_000)
        let dense = try Routing(routes: (1...128).map { Route(inputs: "1-128", outputs: String($0), gainDB: -42) },
                                inputs: 128, outputs: 128)
        core.publish(dense)
        let input = TestBuffers(channels: 128, frames: 64, fill: signal)
        let output = TestBuffers(channels: 128, frames: 64)
        for _ in 0..<2000 { render(core.pointer, input, output) }
        let s = core.stats()
        XCTAssertEqual(s.buffers, 2000)
        let started = Date()
        for _ in 0..<2000 { render(core.pointer, input, output) }
        let average = Date().timeIntervalSince(started) / 2000
        print("128 x 128 dense, 64 frames: \(String(format: "%.1f", average * 1e6)) µs per buffer of 1333 µs")
        XCTAssertLessThan(average, 0.5 * 64 / 48_000)
        #endif
    }
}

/// A flag one thread sets and another polls.
final class ManagedAtomicFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false
    func set() { lock.lock(); value = true; lock.unlock() }
    var isSet: Bool { lock.lock(); defer { lock.unlock() }; return value }
}

final class TestSignalTests: XCTestCase {
    func rmsDB(_ x: [Float]) -> Double {
        10 * log10(x.reduce(0) { $0 + Double($1) * Double($1) } / Double(x.count))
    }

    /// Renders `buffers` buffers of the test signal through input 1 to output 1 and returns output 1.
    func play(_ kind: TestSignal, levelDB: Double, hz: Double = 1000, buffers: Int) -> [Float] {
        let core = RenderCore(sampleRate: 48_000)
        core.publish(try! Routing(routes: [Route(inputs: "1", outputs: "1-2")], inputs: 1, outputs: 2))
        core.setTestSignal(kind, levelDB: levelDB, sineHz: hz)
        let input = TestBuffers(channels: 1, frames: 256) { _, _ in 0.9 } // must be replaced
        let output = TestBuffers(channels: 2, frames: 256)
        render(core.pointer, input, output) // fade-in
        var out: [Float] = []
        for _ in 0..<buffers {
            render(core.pointer, input, output)
            XCTAssertEqual(output[0], output[1], "input 1 feeds both outputs")
            out += output[0]
        }
        return out
    }

    func testPinkNoiseLevel() {
        let x = play(.pink, levelDB: -20, buffers: 2000) // about 10 s
        XCTAssertEqual(rmsDB(x), -20, accuracy: 0.5)
        XCTAssertLessThan(x.map(abs).max()!, 1, "no clipping at -20 dB")
    }

    func testSineLevelAndFrequency() {
        let x = play(.sine, levelDB: -12, hz: 1000, buffers: 375) // 2 s
        XCTAssertEqual(rmsDB(x), -12, accuracy: 0.05)
        XCTAssertEqual(Double(x.map(abs).max()!), pow(10, -12.0 / 20) * 2.0.squareRoot(), accuracy: 1e-3)
        // 1 kHz crosses zero upwards 1000 times a second.
        let ups = zip(x, x.dropFirst()).filter { $0 < 0 && $1 >= 0 }.count
        XCTAssertEqual(ups, 2000, accuracy: 1)
    }

    func testOffGivesInput1Back() {
        let core = RenderCore(sampleRate: 48_000)
        core.publish(try! Routing(routes: [], inputs: 1, outputs: 1))
        let input = TestBuffers(channels: 1, frames: 64) { _, _ in 0.5 }
        let output = TestBuffers(channels: 1, frames: 64)
        core.setTestSignal(.pink, levelDB: -20)
        render(core.pointer, input, output)
        render(core.pointer, input, output)
        XCTAssertNotEqual(output[0], input[0])
        core.setTestSignal(.off, levelDB: -20)
        render(core.pointer, input, output)
        XCTAssertEqual(output[0], input[0])
    }

    func testSwitchingOnRampsUp() {
        let core = RenderCore(sampleRate: 48_000)
        core.publish(try! Routing(routes: [], inputs: 1, outputs: 1))
        let input = TestBuffers(channels: 1, frames: 64)
        let output = TestBuffers(channels: 1, frames: 64)
        render(core.pointer, input, output)
        core.setTestSignal(.sine, levelDB: 0, sineHz: 375) // 128 samples a cycle: sample 32 is the peak
        render(core.pointer, input, output)
        XCTAssertEqual(Double(output[0][31]), 2.0.squareRoot() * 32 / 64, accuracy: 1e-3, "half-way up the ramp")
    }
}
