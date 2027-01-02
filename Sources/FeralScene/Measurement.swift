import FeralCore
import Foundation

// Measurements through the render core (see feral_measure in feral_core.h): a sweep into a speaker
// or in place of a mic, the chosen inputs recorded alongside it, and impulse responses from them.

/// One measurement as the core plays it. Give it to RenderCore.start, wait for `done`, read the
/// recordings, then RenderCore.stop before it goes.
public final class Measurement {
    let pointer: OpaquePointer
    public let signal: [Float]
    public let recordFrames: Int
    /// The inputs recorded (from 0), in slot order.
    public private(set) var recorded: [Int] = []
    /// False while the core may still hold it (RenderCore.stop failed): it is then never freed.
    fileprivate var releasable = true

    public init?(signal: [Float], recordFrames: Int) {
        guard let p = signal.withUnsafeBufferPointer({ feral_measure_create($0.baseAddress, Int32($0.count), Int32(recordFrames)) }) else {
            return nil
        }
        pointer = p
        self.signal = signal
        self.recordFrames = recordFrames
    }

    deinit { if releasable { feral_measure_destroy(pointer) } }

    public func play(output: Int) { feral_measure_play_output(pointer, Int32(output)) }
    public func play(input: Int) { feral_measure_play_input(pointer, Int32(input)) }
    @discardableResult
    public func record(input: Int) -> Int {
        let slot = Int(feral_measure_record(pointer, Int32(input)))
        if slot >= 0 { recorded.append(input) }
        return slot
    }
    public func mute(input: Int) { feral_measure_mute_input(pointer, Int32(input)) }
    public func setBuses(early: Float, late: Float) { feral_measure_set_buses(pointer, early, late) }
    public func setQuiet(_ quiet: Bool) { feral_measure_set_quiet(pointer, quiet ? 1 : 0) }
    public var progress: Int { Int(feral_measure_progress(pointer)) }
    public var done: Bool { feral_measure_done(pointer) != 0 }

    /// A slot's recording.
    public func recording(_ slot: Int) -> [Float] {
        var out = [Float](repeating: 0, count: recordFrames)
        let n = out.withUnsafeMutableBufferPointer { Int(feral_measure_read(pointer, Int32(slot), $0.baseAddress, Int32(recordFrames))) }
        return Array(out.prefix(n))
    }

    /// A slot's impulse response, its first `frames` samples.
    public func impulseResponse(_ slot: Int, frames: Int) -> [Float] {
        Measurement.deconvolve(recording(slot), signal: signal, frames: frames)
    }

    public static func deconvolve(_ recorded: [Float], signal: [Float], frames: Int) -> [Float] {
        var ir = [Float](repeating: 0, count: max(1, frames))
        recorded.withUnsafeBufferPointer { r in
            signal.withUnsafeBufferPointer { s in
                ir.withUnsafeMutableBufferPointer { o in
                    _ = feral_deconvolve(r.baseAddress, Int32(r.count), s.baseAddress, Int32(s.count), o.baseAddress, Int32(o.count))
                }
            }
        }
        return ir
    }

    /// An exponential sweep from f0 to f1 Hz, peak `level` (linear).
    public static func sweep(seconds: Double, sampleRate: Double, from f0: Double = 20, to f1: Double = 20_000,
                             level: Float = 1) -> [Float] {
        var out = [Float](repeating: 0, count: max(16, Int(seconds * sampleRate)))
        out.withUnsafeMutableBufferPointer { feral_log_sweep($0.baseAddress, Int32($0.count), sampleRate, f0, f1) }
        return level == 1 ? out : out.map { $0 * level }
    }

    /// Pink noise (Paul Kellett's filter), RMS about `level` (linear).
    public static func pinkNoise(seconds: Double, sampleRate: Double, level: Float = 0.1, seed: UInt32 = 0x9E37_79B9) -> [Float] {
        var x = seed
        var b = [Float](repeating: 0, count: 7)
        return (0..<max(1, Int(seconds * sampleRate))).map { _ in
            x = x &* 1_664_525 &+ 1_013_904_223
            let w = Float(Int32(bitPattern: x)) / Float(Int32.max)
            b[0] = 0.99886 * b[0] + w * 0.0555179; b[1] = 0.99332 * b[1] + w * 0.0750759
            b[2] = 0.96900 * b[2] + w * 0.1538520; b[3] = 0.86650 * b[3] + w * 0.3104856
            b[4] = 0.55000 * b[4] + w * 0.5329522; b[5] = -0.7616 * b[5] - w * 0.0168980
            let y = b[0] + b[1] + b[2] + b[3] + b[4] + b[5] + b[6] + w * 0.5362
            b[6] = w * 0.115926
            return y * 0.11 * level / 0.1 * 0.9
        }
    }
}

extension RenderCore {
    /// Starts a measurement on the next buffer.
    public func start(_ m: Measurement) { feral_core_start_measure(pointer, m.pointer) }

    /// Stops it; false if the audio thread still held it after a second (it is then kept, not freed).
    @discardableResult
    public func stop(_ m: Measurement) -> Bool {
        let ok = feral_core_stop_measure(pointer, m.pointer) == 0
        if !ok { m.releasable = false }
        return ok
    }
}

// MARK: - Spectra

/// A complex number, just enough for transfer functions and their matrices.
public struct Complex: Codable, Equatable {
    public var re: Double, im: Double

    public init(_ re: Double, _ im: Double = 0) { self.re = re; self.im = im }

    public static let zero = Complex(0)
    public static let one = Complex(1)
    public var norm: Double { re * re + im * im }
    public var magnitude: Double { norm.squareRoot() }
    public var conjugate: Complex { Complex(re, -im) }
    public static func + (a: Complex, b: Complex) -> Complex { Complex(a.re + b.re, a.im + b.im) }
    public static func - (a: Complex, b: Complex) -> Complex { Complex(a.re - b.re, a.im - b.im) }
    public static func * (a: Complex, b: Complex) -> Complex { Complex(a.re * b.re - a.im * b.im, a.re * b.im + a.im * b.re) }
    public static func * (a: Complex, k: Double) -> Complex { Complex(a.re * k, a.im * k) }
    public static func / (a: Complex, b: Complex) -> Complex {
        let d = max(b.norm, 1e-300)
        return Complex((a.re * b.re + a.im * b.im) / d, (a.im * b.re - a.re * b.im) / d)
    }
}

/// The frequencies every calibration curve is on: 1/48 octave from 20 Hz to 20 kHz.
public enum CalibrationGrid {
    public static let low = 20.0
    public static let high = 20_000.0
    public static let perOctave = 48.0
    public static let frequencies: [Double] = {
        let n = Int((log2(high / low) * perOctave).rounded()) + 1
        return (0..<n).map { low * pow(2, Double($0) / perOctave) }
    }()
}

/// An impulse response's spectrum: the FFT's bins, and the response on the calibration grid (each
/// grid point the bin nearest it, complex).
public struct ResponseSpectrum {
    public let sampleRate: Double
    public let bins: [Complex]   // 0 ... n/2

    public init(ir: [Float], sampleRate: Double) {
        var n = 1
        while n < max(ir.count, 2) { n <<= 1 }
        var re = [Double](repeating: 0, count: n), im = [Double](repeating: 0, count: n)
        for (i, v) in ir.enumerated() { re[i] = Double(v) }
        re.withUnsafeMutableBufferPointer { r in im.withUnsafeMutableBufferPointer { i in _ = feral_fft(r.baseAddress, i.baseAddress, Int32(n), 0) } }
        bins = (0...n / 2).map { Complex(re[$0], im[$0]) }
        self.sampleRate = sampleRate
    }

    var binHz: Double { sampleRate / Double(2 * (bins.count - 1)) }

    /// The complex response at a frequency (the nearest bin).
    public func at(_ hz: Double) -> Complex {
        let k = min(bins.count - 1, max(0, Int((hz / binHz).rounded())))
        return bins[k]
    }

    /// The power (|H|²) averaged over a fractional octave around each frequency.
    public func smoothedPower(at hz: [Double], fraction: Double) -> [Double] {
        hz.map { f in
            let lo = f * pow(2, -0.5 / fraction), hi = f * pow(2, 0.5 / fraction)
            let a = max(0, Int((lo / binHz).rounded(.down))), b = min(bins.count - 1, max(a, Int((hi / binHz).rounded(.up))))
            var sum = 0.0
            for k in a...b { sum += bins[k].norm }
            return sum / Double(b - a + 1)
        }
    }
}

/// dB of a power, floored at -200.
@inline(__always) func powerDB(_ p: Double) -> Double { p > 1e-20 ? 10 * log10(p) : -200 }

// MARK: - Running calibration jobs

public enum CalibrationRunner {
    /// The signal a job plays.
    public static func signal(for job: MeasureJob, options: CalibrationOptions, sampleRate: Double) -> [Float] {
        let level = Float(pow(10, options.levelDB / 20))
        if job.noise { return Measurement.pinkNoise(seconds: options.seconds, sampleRate: sampleRate, level: level / 3) }
        return Measurement.sweep(seconds: options.seconds, sampleRate: sampleRate, level: level)
    }

    /// The measurement for a job, ready to start.
    public static func measurement(for job: MeasureJob, options: CalibrationOptions, sampleRate: Double) -> Measurement? {
        let signal = signal(for: job, options: options, sampleRate: sampleRate)
        guard let m = Measurement(signal: signal, recordFrames: signal.count + Int(job.tailSeconds * sampleRate)) else { return nil }
        switch job.play {
        case .output(let o): m.play(output: o)
        case .input(let i): m.play(input: i)
        }
        for i in job.record { m.record(input: i) }
        for i in job.mute { m.mute(input: i) }
        m.setBuses(early: job.early, late: job.late)
        m.setQuiet(job.quiet)
        return m
    }

    /// A finished measurement's impulse responses: each as long as the job's tail (at most
    /// `maxSeconds`).
    public static func responses(_ job: MeasureJob, _ m: Measurement, sampleRate: Double, maxSeconds: Double = 1) -> MeasuredJob {
        let frames = max(256, Int(min(job.tailSeconds, maxSeconds) * sampleRate))
        var out: [Int: [Float]] = [:]
        for (slot, input) in m.recorded.enumerated() { out[input] = m.impulseResponse(slot, frames: frames) }
        return MeasuredJob(job: job, responses: out)
    }

    /// Runs a job to the end, calling `render` for each block (offline, or a test).
    public static func run(_ job: MeasureJob, options: CalibrationOptions, core: RenderCore, blockFrames: Int,
                           maxSeconds: Double = 1, render: () -> Void) throws -> MeasuredJob {
        guard let m = measurement(for: job, options: options, sampleRate: core.sampleRate) else {
            throw ConfigError("calibration: could not make the measurement")
        }
        core.start(m)
        var guardBlocks = m.recordFrames / max(1, blockFrames) + 8
        while !m.done && guardBlocks > 0 { render(); guardBlocks -= 1 }
        core.stop(m)
        guard m.done else { throw ConfigError("calibration: the measurement did not finish") }
        return responses(job, m, sampleRate: core.sampleRate, maxSeconds: maxSeconds)
    }
}
