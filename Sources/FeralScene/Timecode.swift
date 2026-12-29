import Foundation

// Timecode for the motion clock: SMPTE times, MIDI timecode (quarter frames and full frames, as
// FeralControl's MIDI parser hands them over) and LTC read from an audio input. Pure Swift, tested on
// Linux; the engine feeds them from Core MIDI and the render core's timecode tap.

/// A SMPTE time.
public struct Timecode: Equatable, CustomStringConvertible {
    public var hours: Int, minutes: Int, seconds: Int, frames: Int
    /// Frames per second: 24, 25, 29.97 (drop frame) or 30.
    public var fps: Double
    public var dropFrame: Bool

    public init(_ hours: Int, _ minutes: Int, _ seconds: Int, _ frames: Int, fps: Double = 25, dropFrame: Bool = false) {
        self.hours = hours; self.minutes = minutes; self.seconds = seconds; self.frames = frames
        self.fps = fps; self.dropFrame = dropFrame
    }

    /// The frames per second a frame count runs at (30 for 29.97 drop frame).
    public var nominal: Int { Int(fps.rounded()) }

    /// Seconds from 00:00:00:00. Drop frame skips frame numbers 0 and 1 at the start of each minute
    /// except every tenth, so its labels stay with the clock at 29.97 fps.
    public var totalSeconds: Double {
        if dropFrame {
            let totalMinutes = 60 * hours + minutes
            let n = (3600 * hours + 60 * minutes + seconds) * 30 + frames - 2 * (totalMinutes - totalMinutes / 10)
            return Double(n) / (30000.0 / 1001.0)
        }
        return Double(3600 * hours + 60 * minutes + seconds) + Double(frames) / Double(max(nominal, 1))
    }

    /// The timecode at `seconds` (non drop frame).
    public init(seconds: Double, fps: Double = 25) {
        let n = Int(max(0, fps.rounded()))
        let whole = max(0, seconds)
        var s = Int(whole)
        var f = Int(((whole - Double(s)) * Double(n) + 1e-6).rounded(.down))
        if f >= n { f = 0; s += 1 }
        self.init(s / 3600 % 24, s / 60 % 60, s % 60, f, fps: fps)
    }

    public var description: String {
        String(format: "%02d:%02d:%02d%@%02d", hours, minutes, seconds, dropFrame ? ";" : ":", frames)
    }

    /// Whether a frame rate is 29.97 drop frame.
    public static func isDropFrame(_ fps: Double) -> Bool { abs(fps - 29.97) < 0.01 }

    /// "HH:MM:SS:FF" for a time in seconds at a frame rate (29.97 is drop frame, written HH:MM:SS;FF).
    public static func label(_ seconds: Double, fps: Double) -> String {
        guard isDropFrame(fps) else { return Timecode(seconds: seconds, fps: fps).description }
        // Count real frames, then put back the frame numbers drop frame skips: two a minute, except
        // every tenth minute (17982 frames in ten minutes, 1798 in a minute after the first).
        var n = Int((max(0, seconds) * 30000 / 1001 + 1e-6).rounded(.down))
        let tens = n / 17982, rest = n % 17982
        n += 18 * tens + (rest >= 2 ? 2 * ((rest - 2) / 1798) : 0)
        return Timecode(n / 108_000 % 24, n / 1800 % 60, n / 30 % 60, n % 30, fps: 29.97, dropFrame: true).description
    }

    /// Seconds for "HH:MM:SS:FF" (at `fps`; 29.97 is drop frame), "HH:MM:SS.s", "MM:SS" or plain seconds.
    public static func seconds(_ text: String, fps: Double) -> Double? {
        let t = text.trimmingCharacters(in: .whitespaces)
        if let s = Double(t), s.isFinite { return s >= 0 ? s : nil }
        let parts = t.split(whereSeparator: { $0 == ":" || $0 == ";" }).map(String.init)
        guard (2...4).contains(parts.count) else { return nil }
        if parts.count == 4 {
            guard let h = Int(parts[0]), let m = Int(parts[1]), let s = Int(parts[2]), let f = Int(parts[3]),
                  (0..<24).contains(h), (0..<60).contains(m), (0..<60).contains(s), f >= 0, Double(f) < fps.rounded() else { return nil }
            if isDropFrame(fps) { return Timecode(h, m, s, f, fps: 29.97, dropFrame: true).totalSeconds }
            return Double(3600 * h + 60 * m + s) + Double(f) / fps.rounded()
        }
        let numbers = parts.compactMap(Double.init)
        guard numbers.count == parts.count, numbers.allSatisfy({ $0 >= 0 }) else { return nil }
        return numbers.reduce(0) { $0 * 60 + $1 }
    }
}

/// MIDI timecode's quarter frames put back together. Eight quarter frames, two frames' worth, carry
/// one time; the time they carry is that of the frame two frames before the last one arrived.
public struct MTCAssembler {
    private var nibbles = [Int](repeating: 0, count: 8)
    private var seen: UInt8 = 0
    private var lastPiece = -1

    public init() {}

    /// The rate in MTC's two rate bits.
    public static func fps(rate: Int) -> (fps: Double, drop: Bool) {
        switch rate & 3 {
        case 0: return (24, false)
        case 1: return (25, false)
        case 2: return (29.97, true)
        default: return (30, false)
        }
    }

    /// Takes a quarter frame (its data byte); returns the time now (the frame it completes) when the
    /// eighth piece arrives in order.
    public mutating func quarterFrame(_ byte: Int) -> Timecode? {
        let piece = (byte >> 4) & 7, value = byte & 0x0F
        // Pieces come 0 to 7 running forwards; anything out of order starts again.
        if piece != (lastPiece + 1) % 8 && piece != 0 { seen = 0 }
        if piece == 0 { seen = 0 }
        lastPiece = piece
        nibbles[piece] = value
        seen |= 1 << piece
        guard piece == 7, seen == 0xFF else { return nil }
        let rate = MTCAssembler.fps(rate: (nibbles[7] >> 1) & 3)
        var t = Timecode(((nibbles[7] & 1) << 4) | nibbles[6], (nibbles[5] << 4) | nibbles[4], (nibbles[3] << 4) | nibbles[2],
                         (nibbles[1] << 4) | nibbles[0], fps: rate.fps, dropFrame: rate.drop)
        // The pieces took two frames to send: the time is now two frames on.
        t = Timecode(seconds: t.totalSeconds + 2 / rate.fps, fps: rate.fps)
        t.dropFrame = rate.drop
        return t
    }

    /// A full frame message (a locate): starts collecting quarter frames again.
    public mutating func reset() { seen = 0; lastPiece = -1 }

    /// The quarter frames for `t` (pieces 0 to 7), for sending.
    public static func quarterFrames(_ t: Timecode) -> [Int] {
        let rate: Int = t.dropFrame ? 2 : (t.nominal == 24 ? 0 : t.nominal == 25 ? 1 : 3)
        let values = [t.frames & 0xF, t.frames >> 4, t.seconds & 0xF, t.seconds >> 4, t.minutes & 0xF, t.minutes >> 4,
                      t.hours & 0xF, (t.hours >> 4) | (rate << 1)]
        return values.enumerated().map { ($0.offset << 4) | $0.element }
    }
}

/// Reads LTC (SMPTE linear timecode) from audio: biphase-mark bits, 80 to a frame, found by the sync
/// word at each frame's end. Works at 24 to 30 fps, at any level above about -40 dBFS, played forwards.
public struct LTCDecoder {
    public let sampleRate: Double
    /// Samples since the last transition.
    private var run = 0.0
    private var high = false
    /// The length of a bit in samples, learnt as it goes.
    private var bit: Double
    private var halfPending = false
    private var bits = LTCBits()
    /// The highest frame number seen, to tell 24, 25 and 30 fps apart.
    private var maxFrame = 0
    private var level: Float = 0

    public init(sampleRate: Double) {
        self.sampleRate = sampleRate
        bit = sampleRate / 2000 // 25 fps
    }

    /// Feeds samples; returns each frame finished in them, with the offset (in samples, from the start
    /// of `samples`) where it ended.
    public mutating func feed(_ samples: [Float]) -> [(timecode: Timecode, endSample: Int)] {
        var out: [(Timecode, Int)] = []
        for (n, x) in samples.enumerated() {
            // Hysteresis around zero, at a quarter of the recent peak.
            level = max(abs(x), level * 0.9995)
            let th = max(level * 0.25, 0.003)
            run += 1
            let flip = high ? x < -th : x > th
            guard flip else {
                if run > bit * 4 { halfPending = false } // silence: lose the bit clock's phase
                continue
            }
            high.toggle()
            let interval = run
            run = 0
            if interval < bit * 0.75 {
                // Half a bit: two of them make a 1.
                if halfPending {
                    halfPending = false
                    if let t = push(true) { out.append((t, n)) }
                } else {
                    halfPending = true
                }
                bit += (interval * 2 - bit) * 0.05
            } else if interval < bit * 1.6 {
                halfPending = false
                if let t = push(false) { out.append((t, n)) }
                bit += (interval - bit) * 0.05
            } else {
                halfPending = false
            }
            bit = min(max(bit, sampleRate / 2600), sampleRate / 1800)
        }
        return out
    }

    private mutating func push(_ one: Bool) -> Timecode? {
        bits.push(one)
        // The sync word, bits 64 to 79 as they arrive: 0011 1111 1111 1101.
        guard bits.low16 == 0b1011_1111_1111_1100 else { return nil }
        func bcd(_ start: Int, _ count: Int) -> Int {
            var v = 0
            for k in 0..<count where bits.bit(start + k) { v |= 1 << k }
            return v
        }
        let frames = bcd(0, 4) + 10 * bcd(8, 2)
        let drop = bits.bit(10)
        let seconds = bcd(16, 4) + 10 * bcd(24, 3)
        let minutes = bcd(32, 4) + 10 * bcd(40, 3)
        let hours = bcd(48, 4) + 10 * bcd(56, 2)
        guard frames < 30, seconds < 60, minutes < 60, hours < 24 else { return nil }
        maxFrame = max(maxFrame, frames)
        // The rate from the bit clock (80 bits a frame), and frame numbers above 24 or 23 settle 30 or 25.
        let measured = sampleRate / bit / 80
        var fps: Double = measured > 27.5 ? 30 : measured > 24.5 ? 25 : 24
        if maxFrame >= 25 { fps = 30 } else if maxFrame >= 24 { fps = max(fps, 25) }
        if drop { fps = 29.97 }
        let t = Timecode(hours, minutes, seconds, frames, fps: fps, dropFrame: drop)
        // The frame has just ended: the time now is the next frame's start.
        var next = Timecode(seconds: t.totalSeconds + 1 / fps, fps: fps)
        next.dropFrame = drop
        return next
    }

    /// LTC audio for `frames` frames from `start`, at a level (linear), for tests and test files.
    public static func encode(start: Timecode, frames: Int, sampleRate: Double, level: Float = 0.5) -> [Float] {
        var out: [Float] = []
        var phase: Float = level
        let fps = start.fps
        let samplesPerBit = sampleRate / (fps * 80)
        var t = start
        var clock = 0.0
        for _ in 0..<frames {
            var b = [Bool](repeating: false, count: 80)
            func put(_ v: Int, _ at: Int, _ n: Int) { for k in 0..<n { b[at + k] = (v >> k) & 1 == 1 } }
            put(t.frames % 10, 0, 4); put(t.frames / 10, 8, 2); b[10] = t.dropFrame
            put(t.seconds % 10, 16, 4); put(t.seconds / 10, 24, 3)
            put(t.minutes % 10, 32, 4); put(t.minutes / 10, 40, 3)
            put(t.hours % 10, 48, 4); put(t.hours / 10, 56, 2)
            let sync: [Bool] = [false, false, true, true, true, true, true, true, true, true, true, true, true, true, false, true]
            for k in 0..<16 { b[64 + k] = sync[k] }
            // Polarity correction bit (27 at 25 fps, 59 otherwise) keeps each frame's ones even.
            let ones = b.filter { $0 }.count
            if ones % 2 == 1 { b[t.nominal == 25 ? 59 : 27] = true }
            for v in b {
                // A transition at every bit's start, and one in the middle for a 1.
                phase = -phase
                let half = clock + samplesPerBit / 2, end = clock + samplesPerBit
                while Double(out.count) < half { out.append(phase) }
                if v { phase = -phase }
                while Double(out.count) < end { out.append(phase) }
                clock = end
            }
            let next = t.totalSeconds + 1 / fps
            let dropFrame = t.dropFrame
            t = Timecode(seconds: next + 0.25 / fps, fps: fps)
            t.dropFrame = dropFrame
        }
        return out
    }
}

/// The last 80 bits heard, newest in bit 79.
struct LTCBits {
    private var all = [Bool](repeating: false, count: 80)
    private var start = 0

    mutating func push(_ v: Bool) {
        all[start] = v
        start = (start + 1) % 80
    }

    /// Bit `i` of the frame (0 is the oldest of the last 80).
    func bit(_ i: Int) -> Bool { all[(start + i) % 80] }

    /// Bits 64 to 79 with bit 64 in the lowest place.
    var low16: UInt16 {
        var v: UInt16 = 0
        for k in 0..<16 where bit(64 + k) { v |= 1 << UInt16(k) }
        return v
    }
}

/// The clock clips play on: its own (Play and Pause), or timecode. `now` is any steady clock in
/// seconds (the engine's uptime); the clock's time is in seconds too.
public struct MotionClock: Equatable {
    public private(set) var sync: MotionSync = .none
    /// The internal clock: running, and its time at `base`.
    public private(set) var running = true
    private var accumulated = 0.0
    private var base: Double
    /// The last timecode heard, and when.
    public private(set) var timecode: Timecode?
    private var heardAt = 0.0
    private var heardSeconds = 0.0
    /// Timecode stopped when none came for this long; the clock holds there.
    public static let timeout = 0.25

    public init(now: Double) { base = now }

    public mutating func setSync(_ s: MotionSync, now: Double) {
        guard s != sync else { return }
        if s == .none {
            // Carry on from the timecode's time, running.
            accumulated = sync == .none ? time(now) : heardSeconds
            base = now
            running = true
        }
        sync = s
        timecode = nil
    }

    /// The clock's time.
    public func time(_ now: Double) -> Double {
        switch sync {
        case .none:
            return running ? accumulated + (now - base) : accumulated
        case .mtc, .ltc:
            guard timecode != nil else { return heardSeconds }
            return isRolling(now) ? heardSeconds + (now - heardAt) : heardSeconds
        }
    }

    /// Whether time moves now.
    public func isRolling(_ now: Double) -> Bool {
        switch sync {
        case .none: return running
        case .mtc, .ltc: return timecode != nil && now - heardAt < MotionClock.timeout
        }
    }

    public mutating func play(now: Double) {
        guard sync == .none, !running else { return }
        base = now
        running = true
    }

    public mutating func pause(now: Double) {
        guard sync == .none, running else { return }
        accumulated = time(now)
        running = false
    }

    /// Timecode heard now (from the source the clock follows).
    public mutating func heard(_ t: Timecode, now: Double) {
        let seconds = t.totalSeconds
        // Running on: ease small differences in (frames arrive with a little jitter), so the clock
        // does not step back and forth; anything bigger is a jump.
        if timecode != nil && isRolling(now) {
            let predicted = heardSeconds + (now - heardAt)
            let diff = seconds - predicted
            heardSeconds = abs(diff) < 0.2 ? predicted + diff * 0.2 : seconds
        } else {
            heardSeconds = seconds
        }
        timecode = t
        heardAt = now
    }

    /// A locate (MTC full frame): the clock jumps there and holds until timecode runs.
    public mutating func located(_ t: Timecode, now: Double) {
        timecode = t
        heardSeconds = t.totalSeconds
        heardAt = now - MotionClock.timeout
    }
}
