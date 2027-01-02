#if os(macOS)
import FeralControl
import FeralScene
import Foundation

/// Runs the show's motion clips for the engine: the clock (internal, MIDI timecode or LTC), the
/// player, and the timecode triggers. Every call is on the engine's control queue; the engine hands
/// in what it owns (the show, the position owners) as closures and gets positions back.
final class MotionRunner {
    private let queue: DispatchQueue
    private let core: RenderCore
    private let sampleRate: Double
    private var player = MotionPlayer()
    private var clock: MotionClock
    private var mtc = MTCAssembler()
    private var ltc: LTCDecoder?
    private var ltcPosition: UInt64 = 0
    private var ltcInput: Int?
    private var timer: DispatchSourceTimer?
    private var lastClock: Double?
    private var statusSentAt = 0.0
    private var wasRolling = false

    // The engine's side.
    var scene: () -> ShowState = { ShowState(show: Show(name: "")) }
    var owner: (UUID) -> PositionOwner = { _ in .cues }
    /// Moves sources (not journaled, as the test motion).
    var move: ([SourceUpdate]) -> Void = { _ in }
    /// Motion owns these sources now: stop their fades.
    var claim: ([UUID]) -> Void = { _ in }
    /// These go back to cues, if motion owns them.
    var release: ([UUID]) -> Void = { _ in }
    /// A timecode trigger's action.
    var trigger: (TriggerAction, String) -> Void = { _, _ in }
    var send: (MotionStatus) -> Void = { _ in }

    init(queue: DispatchQueue, core: RenderCore, sampleRate: Double) {
        self.queue = queue
        self.core = core
        self.sampleRate = sampleRate
        clock = MotionClock(now: ProcessInfo.processInfo.systemUptime)
    }

    private var now: Double { ProcessInfo.processInfo.systemUptime }

    func start() {
        showChanged()
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + .milliseconds(20), repeating: .milliseconds(20), leeway: .milliseconds(2))
        timer.setEventHandler { [weak self] in self?.tick() }
        timer.resume()
        self.timer = timer
    }

    /// The show's motion settings changed (or a new show opened): the clock's sync and the LTC input.
    func showChanged() {
        let tempo = scene().show.motion.tempo
        if tempo.sync != clock.sync {
            clock.setSync(tempo.sync, now: now)
            log("motion: the clock follows \(tempo.sync.label.lowercased())" + (tempo.sync == .ltc ? " on input \(tempo.ltcInput ?? 0)" : ""))
            lastClock = nil
        }
        let wanted = tempo.sync == .ltc ? tempo.ltcInput : nil
        if wanted != ltcInput {
            ltcInput = wanted
            core.setTimecodeInput(wanted.map { $0 - 1 })
            ltc = wanted == nil ? nil : LTCDecoder(sampleRate: sampleRate)
            ltcPosition = 0
        }
    }

    /// Stops every clip (the show was reset).
    func stopAll() {
        apply(player.stopAll())
        sendStatus(force: true)
    }

    /// Runs an action from the app, OSC, MIDI, a cue or a timecode trigger.
    func perform(_ a: MotionAction, origin: String) throws {
        let n = now
        if a.track == nil && a.row == nil {
            switch a.verb {
            case .play: clock.play(now: n)
            case .pause: clock.pause(now: n)
            case .resume: clock.play(now: n)
            case .stop: break
            }
        }
        let r = try player.perform(a, state: scene(), clock: clock.time(n))
        log("\(origin): motion \(a)")
        apply(r)
        sendStatus(force: true)
    }

    /// MIDI timecode. True if the message was timecode (whether or not the clock follows it), so the
    /// engine neither logs it nor looks for a trigger.
    func heard(_ m: MIDIMessage) -> Bool {
        switch m {
        case .timecodeQuarterFrame(let b):
            if let t = mtc.quarterFrame(b), clock.sync == .mtc { clock.heard(t, now: now) }
            return true
        case .timecodeFullFrame(let t):
            mtc.reset()
            if clock.sync == .mtc { clock.located(t, now: now) }
            return true
        default:
            return false
        }
    }

    var status: MotionStatus {
        let n = now, t = clock.time(n)
        return MotionStatus(clock: t, rolling: clock.isRolling(n), sync: clock.sync, timecode: clock.timecode?.description,
                            clips: player.status(state: scene(), clock: t))
    }

    private func tick() {
        readLTC()
        let n = now, t = clock.time(n)
        // Timecode triggers the clock has just passed.
        if let last = lastClock {
            for trig in MotionPlayer.triggers(scene().show.motion, from: last, to: t) {
                trigger(trig.action, "timecode trigger \(trig.name ?? Timecode.label(trig.seconds, fps: scene().show.motion.tempo.fps))")
            }
        }
        // Chase: a jump (back, or a second or more ahead) recalls what should be up at the new time.
        if let last = lastClock, t < last - 0.5 || t - last >= 1, scene().show.motion.tempo.chase,
           let hit = MotionPlayer.chase(scene(), at: t) {
            let fps = scene().show.motion.tempo.fps
            trigger(.recall(snapshot: hit.snapshot.id.uuidString, fadeSeconds: 0),
                    "timecode chase to \(Timecode.label(t, fps: fps)) (trigger at \(Timecode.label(hit.trigger.seconds, fps: fps)))")
        }
        // Timecode can ease back a little; only a real jump back moves where triggers count from.
        if let last = lastClock, t > last - 0.5 { lastClock = max(last, t) } else { lastClock = t }
        if !player.isEmpty {
            let owner = self.owner
            apply(player.step(state: scene(), clock: t, owned: { owner($0) == .motion }))
        }
        let rolling = clock.isRolling(n)
        if rolling != wasRolling {
            wasRolling = rolling
            if clock.sync != .none { log("motion: timecode " + (rolling ? "running at \(clock.timecode?.description ?? "")" : "stopped")) }
            sendStatus(force: true)
        } else {
            sendStatus(force: false)
        }
    }

    private func readLTC() {
        guard var decoder = ltc else { return }
        let samples = core.readTimecode(after: &ltcPosition)
        guard !samples.isEmpty else { return }
        let frames = decoder.feed(samples)
        ltc = decoder
        guard let last = frames.last else { return }
        // That frame ended this many samples before the newest one.
        let ago = Double(samples.count - 1 - last.endSample) / sampleRate
        clock.heard(last.timecode, now: now - ago)
    }

    private func apply(_ r: MotionPlayer.Result) {
        for line in r.log { log(line) }
        if !r.claimed.isEmpty { claim(r.claimed) }
        if !r.updates.isEmpty { move(r.updates) }
        let moving = Set(player.playing.flatMap(\.members))
        let freed = r.released.filter { !moving.contains($0) }
        if !freed.isEmpty { release(freed) }
        if r.changed { sendStatus(force: true) }
    }

    /// The status to clients: at once when forced, else 10 times a second while anything plays or
    /// timecode is followed.
    private func sendStatus(force: Bool) {
        let n = now
        guard force || ((!player.isEmpty || clock.sync != .none) && n - statusSentAt >= 0.1) else { return }
        statusSentAt = n
        send(status)
    }
}
#endif
