import FeralControl
import FeralScene
import Foundation

// feral-cli design: the Ambiance design checks on the show (offline, from the show file).
// feral-cli calibrate ...: the room calibration on the running engine.
//   calibrate                              the steps, and the last report of each
//   calibrate STEP [level=DB] [--seconds S] [dry]   run a step (preset, room, transfer, flatten-early,
//                                          flatten-late, balance, feedback, verify, finish); dry: report only
//   calibrate all [level=DB] [--seconds S]   every step in order, stopping at the first failure
//   calibrate listen MIC [--seconds S] | listen off | cancel | reset

func printDesignReport(_ r: DesignReport) {
    let mark: [DesignCheck.Status: String] = [.ok: "ok  ", .warn: "WARN", .fail: "FAIL", .info: "info"]
    for c in r.checks { print("\(mark[c.status]!)  \(c.title): \(c.detail)") }
    print(r.worst == .ok ? "\nevery check passes" : "\nworst: \(r.worst.rawValue)")
}

func runDesignCommand() {
    let opened = openShow(loadEngineConfig())
    printDesignReport(opened.state.designChecks())
}

func printCalibrationReport(_ r: CalibrationReport) {
    print("\n\(r.step.title)" + (r.applied ? " (applied)" : ""))
    for l in r.lines { print("  \(l)") }
    for t in r.tables {
        print("  \(t.title) (\(t.unit))")
        print("    " + pad("", 18) + t.columns.map { pad(String($0.prefix(8)), 9) }.joined())
        for (row, values) in zip(t.rows, t.values) {
            print("    " + pad(String(row.prefix(17)), 18) + values.map { pad($0.isFinite ? String(format: "%+.1f", $0) : "-", 9) }.joined())
        }
    }
}

extension CalibrationStep {
    /// feral-cli's name for the step: flatten-early, not flattenEarly.
    var cliName: String { rawValue.replacingOccurrences(of: "([a-z])([A-Z])", with: "$1-$2", options: .regularExpression).lowercased() }
}

#if canImport(Network)
func runCalibrateCommand(_ args: [String]) {
    let session = EngineSession(host: host, port: enginePort())
    let state = session.connect()
    defer { session.close() }
    func status() -> CalibrationStatus {
        guard case .calibration(let s) = session.send(.calibrate(action: .status), until: { if case .calibration = $0 { return true }; return false }) else {
            fail("no calibration status")
        }
        return s
    }
    var options = CalibrationOptions()
    if let seconds { options.seconds = seconds }
    for word in args.dropFirst() {
        if word == "dry" { options.apply = false; continue }
        if word.hasPrefix("level="), let v = Double(word.dropFirst(6)) { options.levelDB = v; continue }
        if args.first == "listen" { continue }
        fail("calibrate: unknown '\(word)'")
    }
    guard (-60...(-6)).contains(options.levelDB) else { fail("level= is from -60 to -6 dBFS") }

    /// Runs one step to the end, printing its progress; false if it failed.
    func run(_ step: CalibrationStep) -> Bool {
        session.send(.calibrate(action: .run(step: step, options: options)), until: { e in
            if case .calibration(let s) = e { return s.step == step && s.phase != .idle }
            return false
        })
        print("\(step.title): \(step.summary)")
        var last = ""
        var finished: CalibrationStatus?
        while finished == nil {
            session.stream(for: 0.25) { e in
                guard finished == nil, case .calibration(let s) = e else { return }
                let line = s.phase == .idle ? "" : "  \(s.phase.rawValue) \(s.job ?? "") \(Int(s.progress * 100)) %"
                if line != last, !line.isEmpty { print(line); last = line }
                if s.phase == .idle { finished = s }
            }
        }
        guard let s = finished else { return false }
        if let e = s.error { print("  failed: \(e)"); return false }
        if let r = s.report(step) { printCalibrationReport(r) }
        return true
    }

    switch args.first {
    case nil:
        let s = status()
        for step in CalibrationStep.allCases {
            print(pad(step.cliName, 15) + step.summary + (s.report(step) != nil ? "  (done)" : ""))
        }
        if let c = state.show.calibration {
            print("\nmic gain \(String(format: "%+.1f", c.micGainDB)) dB, \(c.feedbackEQ.count) feedback band(s)"
                  + (c.marginDB.map { String(format: ", margin %.1f dB", $0) } ?? "") + (c.locked ? ", LOCKED" : ""))
        }
        for r in s.reports { printCalibrationReport(r) }
    case "cancel":
        session.send(.calibrate(action: .cancel), waiting: 0.5)
    case "reset":
        session.send(.calibrate(action: .reset), waiting: 1)
        print("calibration cleared: no calibration, the mics' buses off, Early crosspoints unmuted, no reports")
    case "listen":
        guard args.count >= 2 else { fail("calibrate listen MIC (a room mic's number or name) | listen off") }
        if args[1] == "off" { session.send(.calibrate(action: .listen(mic: nil, seconds: 0)), waiting: 0.5); return }
        let mics = state.show.sources.filter(\.roomMic)
        guard let mic = mics.first(where: { String($0.number) == args[1] || $0.name == args[1] }) else { fail("no room mic \(args[1])") }
        session.send(.calibrate(action: .listen(mic: mic.id, seconds: seconds ?? 5)), waiting: 0.5)
        print("playing noise into \(mic.label)'s Late bus for \(Int(seconds ?? 5)) s")
    case "all":
        for step in CalibrationStep.allCases where step != .finish {
            guard run(step) else { exit(1) }
        }
        print("\nevery step done; run 'calibrate finish' to lock it")
    case let name?:
        guard let step = CalibrationStep.allCases.first(where: { $0.cliName == name || $0.rawValue == name }) else {
            fail("calibrate \(name)? The steps: \(CalibrationStep.allCases.map(\.cliName).joined(separator: ", "))")
        }
        if !run(step) { exit(1) }
    }
}
#endif
