#if canImport(SwiftUI) && os(macOS)
import AppKit
import FeralControl
import FeralScene
import SwiftUI

// The Active Acoustics window's Calibration and Design tabs, and the inspector sections for room
// mics' buses and rooms' Cluster and trims (Ambiance's calibration process, L-Acoustics 2025).

/// Calibration: the steps in order, each run by the engine, its report below.
struct CalibrationPanel: View {
    @ObservedObject var model: EngineModel
    let state: ShowState
    @State private var options = CalibrationOptions()
    @State private var shown: CalibrationStep?
    /// Steps left to run one after another ("Run all").
    @State private var queue: [CalibrationStep] = []
    @State private var listenMic: UUID?
    @State private var confirmReset = false

    private var status: CalibrationStatus { model.calibration }
    private var calibration: Calibration { state.show.calibration ?? Calibration() }
    private var mics: [Source] { state.show.sources.filter(\.roomMic).sorted { $0.number < $1.number } }

    var body: some View {
        HSplitView {
            VStack(alignment: .leading, spacing: 8) {
                optionsBar(status)
                Divider()
                List(selection: $shown) {
                    ForEach(Array(CalibrationStep.allCases.enumerated()), id: \.element) { k, step in
                        stepRow(k + 1, step).tag(step)
                    }
                }
                .listStyle(.inset)
                summary
                listen
            }
            .padding(10)
            .frame(minWidth: 360, idealWidth: 420)
            ScrollView {
                if let step = shown ?? status.step ?? status.reports.last?.step {
                    ReportView(step: step, report: status.report(step))
                        .padding(10)
                } else {
                    Text("Pick a step to see what it does and what it found.").foregroundStyle(.secondary).padding()
                }
            }
            .frame(minWidth: 360, maxWidth: .infinity, maxHeight: .infinity)
        }
        .onChange(of: status) { _, s in
            // Run all: the next step once the last one ended well.
            guard s.phase == .idle, let next = queue.first else { return }
            if s.error != nil { queue = []; return }
            queue.removeFirst()
            shown = next
            model.calibrate(.run(step: next, options: options))
        }
    }

    private func optionsBar(_ s: CalibrationStatus) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                LabeledContent("Sweep") {
                    Stepper(String(format: "%.0f dBFS", options.levelDB), value: $options.levelDB, in: -60...(-6), step: 3)
                }
                .help("The sweeps' level. Start low (-30) and raise it until every mic sits well above the room's noise; the guide measures at a comfortable, not loud, level.")
                LabeledContent("Length") {
                    Stepper(String(format: "%.0f s", options.seconds), value: $options.seconds, in: 1...15, step: 1)
                }
                .help("Longer sweeps lift the measurement further out of the noise (each doubling about 3 dB)")
                Toggle("Apply", isOn: $options.apply)
                    .help("Off: the step measures and reports, but the show does not change")
            }
            HStack {
                if s.phase != .idle {
                    ProgressView(value: s.progress).frame(maxWidth: 160)
                    Text(s.phase == .listening ? "Listening" : s.phase == .analysing ? "Analysing…" : (s.job ?? "Measuring"))
                        .font(.caption).lineLimit(1)
                    Button("Cancel") { queue = []; model.calibrate(.cancel) }
                } else {
                    Button("Run all") {
                        queue = Array(CalibrationStep.allCases.filter { $0 != .finish }.dropFirst())
                        shown = .preset
                        model.calibrate(.run(step: .preset, options: options))
                    }
                    .disabled(mics.isEmpty || calibration.locked)
                    .help("Every step from Preset to Verify in order, stopping at the first that fails. Finish (lock) stays yours.")
                    if let e = s.error { Label(e, systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange).lineLimit(2) }
                }
            }
        }
    }

    private func stepRow(_ n: Int, _ step: CalibrationStep) -> some View {
        let done = status.report(step) != nil
        let running = status.step == step && status.phase != .idle
        return HStack(alignment: .top, spacing: 8) {
            Image(systemName: running ? "circle.dotted" : done ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(running ? .blue : done ? .green : .secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(n). \(step.title)").font(.body.weight(.medium))
                Text(step.summary).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Button(step == .finish ? "Lock" : "Run") {
                shown = step
                model.calibrate(.run(step: step, options: options))
            }
            .disabled(status.phase != .idle || mics.isEmpty || (calibration.locked && step != .verify))
        }
        .padding(.vertical, 2)
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Calibration").font(.headline)
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 2) {
                GridRow {
                    Text("Mic gain").foregroundStyle(.secondary)
                    Text(String(format: "%+.1f dB", calibration.micGainDB)).monospacedDigit()
                    Text("Feedback EQ").foregroundStyle(.secondary)
                    Text("\(calibration.feedbackEQ.count) of \(Calibration.feedbackBands)").monospacedDigit()
                }
                GridRow {
                    Text("Room RT").foregroundStyle(.secondary)
                    Text(calibration.passiveRT.map { String(format: "%.2f s", $0) } ?? "not measured").monospacedDigit()
                    Text("Margin").foregroundStyle(.secondary)
                    Text(calibration.marginDB.map { String(format: "%.1f dB", $0) } ?? "–").monospacedDigit()
                }
            }
            .font(.caption)
            HStack {
                if calibration.locked {
                    Label("Locked", systemImage: "lock.fill").foregroundStyle(.green)
                    Button("Unlock") { var c = calibration; c.locked = false; model.apply(.setCalibration(calibration: c)) }
                        .help("Lets the steps and the mics' buses change again")
                }
                Spacer()
                Button("Clear all…", role: .destructive) { confirmReset = true }
                    .disabled(status.phase != .idle)
                    .help("Starts the calibration again from nothing: the shared EQ, mic gain and lock, the mics' buses, the Early crosspoints the Transfer step muted and every report go. The rooms keep their settings.")
                    .confirmationDialog("Clear the whole calibration?", isPresented: $confirmReset) {
                        Button("Clear all", role: .destructive) { queue = []; shown = nil; model.calibrate(.reset) }
                    } message: {
                        Text("The mics' buses go back to off, muted Early crosspoints are unmuted, and every step's report is dropped. The rooms keep their settings.")
                    }
            }
            .font(.caption)
        }
    }

    private var listen: some View {
        HStack {
            Picker("Listen to", selection: $listenMic) {
                Text("–").tag(UUID?.none)
                ForEach(mics) { Text($0.label).tag(UUID?.some($0.id)) }
            }
            .frame(maxWidth: 240)
            Button(status.phase == .listening ? "Stop" : "Play 5 s") {
                model.calibrate(.listen(mic: status.phase == .listening ? nil : listenMic, seconds: 5))
            }
            .disabled(listenMic == nil && status.phase != .listening || (status.phase != .idle && status.phase != .listening))
        }
        .help("Pink noise into one mic's Late bus, the others muted: hear each mic's reverb on its own and check it sounds the same from every mic")
        .font(.caption)
    }
}

/// A step's report: its lines, tables and curves.
private struct ReportView: View {
    let step: CalibrationStep
    let report: CalibrationReport?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(step.title).font(.title3.weight(.semibold))
            Text(step.summary).foregroundStyle(.secondary)
            if let r = report {
                Text("Finished \(r.finished.formatted(date: .omitted, time: .standard))" + (r.applied ? ", applied to the show" : ", not applied"))
                    .font(.caption).foregroundStyle(.secondary)
                ForEach(Array(r.lines.enumerated()), id: \.offset) { _, line in
                    Text(line).fixedSize(horizontal: false, vertical: true)
                }
                if !r.curves.isEmpty {
                    CurvesView(frequencies: r.frequencies, curves: r.curves)
                }
                ForEach(Array(r.tables.enumerated()), id: \.offset) { _, t in TableView(table: t) }
            } else {
                Text("Not run yet.").foregroundStyle(.secondary)
            }
        }
        .textSelection(.enabled)
    }
}

private struct TableView: View {
    let table: CalibrationTable

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(table.title) (\(table.unit))").font(.headline)
            ScrollView(.horizontal) {
                Grid(alignment: .trailing, horizontalSpacing: 8, verticalSpacing: 2) {
                    GridRow {
                        Text("")
                        ForEach(Array(table.columns.enumerated()), id: \.offset) { _, c in Text(c).font(.caption2).lineLimit(1) }
                    }
                    ForEach(Array(zip(table.rows, table.values).enumerated()), id: \.offset) { _, row in
                        GridRow {
                            Text(row.0).font(.caption).lineLimit(1).gridColumnAlignment(.leading)
                            ForEach(Array(row.1.enumerated()), id: \.offset) { _, v in
                                Text(v.isFinite ? String(format: "%+.1f", v) : "–").font(.caption.monospacedDigit())
                            }
                        }
                    }
                }
            }
        }
    }
}

/// Curves on a log frequency axis, dB up the side. "X before" and "X after" share a colour:
/// before in its dark shade, solid; after in its light shade, dotted; the target grey and dashed.
private struct CurvesView: View {
    let frequencies: [Double]
    let curves: [CalibrationCurve]
    private static let palette: [Color] = [.blue, .orange, .green, .pink, .purple, .teal, .yellow, .red, .mint, .indigo]

    private static func base(_ name: String) -> String {
        for suffix in [" before EQ", " with EQ", " before", " after"] where name.hasSuffix(suffix) { return String(name.dropLast(suffix.count)) }
        return name
    }

    private var names: [String] {
        var out: [String] = []
        for c in curves where !out.contains(CurvesView.base(c.name)) { out.append(CurvesView.base(c.name)) }
        return out
    }

    /// A colour's dark (before) or light (after) shade.
    private func shade(_ c: Color, light: Bool) -> Color {
        light ? Color(nsColor: NSColor(c).blended(withFraction: 0.45, of: .white) ?? NSColor(c))
              : Color(nsColor: NSColor(c).blended(withFraction: 0.35, of: .black) ?? NSColor(c))
    }

    private func colour(_ name: String) -> Color {
        let b = CurvesView.base(name)
        return b == "Target" ? .white : CurvesView.palette[(names.firstIndex(of: b) ?? 0) % CurvesView.palette.count]
    }

    var body: some View {
        let all = curves.flatMap(\.db).filter(\.isFinite)
        let top = ((all.max() ?? 6) / 6).rounded(.up) * 6, bottom = ((all.min() ?? -18) / 6).rounded(.down) * 6
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .top, spacing: 2) {
            Text("Level (dB)").font(.caption2).foregroundStyle(.secondary)
                .fixedSize().rotationEffect(.degrees(-90)).frame(width: 14, height: 200)
            VStack(spacing: 2) {
            Canvas { ctx, size in
                guard let f0 = frequencies.first, let f1 = frequencies.last, f1 > f0, top > bottom else { return }
                // Room on the left for the dB ticks and underneath for the frequencies.
                let left: CGFloat = 30, below: CGFloat = 14
                let w = size.width - left, h = size.height - below
                func x(_ f: Double) -> CGFloat { left + CGFloat(log(f / f0) / log(f1 / f0)) * w }
                func y(_ d: Double) -> CGFloat { CGFloat((top - d) / (top - bottom)) * h }
                ctx.fill(Path(CGRect(x: left, y: 0, width: w, height: h)), with: .color(Color.primary.opacity(0.03)))
                for f in [20.0, 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000] where f >= f0 && f <= f1 {
                    let major = [100.0, 1000, 10000].contains(f)
                    ctx.stroke(Path { $0.move(to: CGPoint(x: x(f), y: 0)); $0.addLine(to: CGPoint(x: x(f), y: h)) },
                               with: .color(.secondary.opacity(major ? 0.3 : 0.12)))
                    let label = f >= 1000 ? String(format: "%.0fk", f / 1000) : String(format: "%.0f", f)
                    ctx.draw(Text(label).font(.system(size: 9)).foregroundColor(.secondary),
                             at: CGPoint(x: x(f), y: h + 2), anchor: .top)
                }
                var d = bottom
                while d <= top {
                    ctx.stroke(Path { $0.move(to: CGPoint(x: left, y: y(d))); $0.addLine(to: CGPoint(x: size.width, y: y(d))) },
                               with: .color(.secondary.opacity(0.2)))
                    ctx.draw(Text(String(format: "%.0f", d)).font(.system(size: 9)).foregroundColor(.secondary),
                             at: CGPoint(x: left - 3, y: y(d)), anchor: .trailing)
                    d += 6
                }
                ctx.clip(to: Path(CGRect(x: left, y: 0, width: w, height: h)))
                for c in curves {
                    var p = Path()
                    var started = false
                    for (f, v) in zip(frequencies, c.db) where v.isFinite {
                        let pt = CGPoint(x: x(f), y: y(v))
                        if started { p.addLine(to: pt) } else { p.move(to: pt); started = true }
                    }
                    let after = c.name.hasSuffix(" after") || c.name.hasSuffix(" with EQ"), target = CurvesView.base(c.name) == "Target"
                    ctx.stroke(p, with: .color(target ? .gray : shade(colour(c.name), light: after)),
                               style: StrokeStyle(lineWidth: after ? 2.2 : 1.6, lineCap: .round, dash: target ? [8, 5] : after ? [1, 4] : []))
                }
            }
            .frame(height: 200)
            Text("Frequency (Hz)").font(.caption2).foregroundStyle(.secondary)
            }
            }
            Text("Each mic: dark solid before, light dotted after (with its gain); grey dashed: the target.")
                .font(.caption2).foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), alignment: .leading)], alignment: .leading, spacing: 2) {
                ForEach(names, id: \.self) { n in
                    HStack(spacing: 4) {
                        if n == "Target" {
                            RoundedRectangle(cornerRadius: 1).fill(Color.gray).frame(width: 14, height: 3)
                        } else {
                            RoundedRectangle(cornerRadius: 1).fill(shade(colour(n), light: false)).frame(width: 10, height: 3)
                            RoundedRectangle(cornerRadius: 1).fill(shade(colour(n), light: true)).frame(width: 10, height: 3)
                        }
                        Text(n).font(.caption2).lineLimit(1)
                    }
                }
            }
        }
    }
}

/// Design: the Ambiance design guide's checks on the show as it is.
struct DesignPanel: View {
    let state: ShowState

    var body: some View {
        let r = state.designChecks()
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("From the Ambiance design guide: the room's critical distance r_c = 0.057·√(QV/T) sets how far mics sit from speakers, from each other and from the audience. Nothing is measured here; the room's RT comes from the Room step (1 s until then).")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                ForEach(r.checks) { c in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: icon(c.status)).foregroundStyle(colour(c.status))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(c.title).font(.body.weight(.medium))
                            Text(c.detail).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .padding(10)
            .textSelection(.enabled)
        }
    }

    private func icon(_ s: DesignCheck.Status) -> String {
        switch s {
        case .ok: return "checkmark.circle.fill"
        case .warn: return "exclamationmark.triangle.fill"
        case .fail: return "xmark.octagon.fill"
        case .info: return "info.circle"
        }
    }

    private func colour(_ s: DesignCheck.Status) -> Color {
        switch s {
        case .ok: return .green
        case .warn: return .orange
        case .fail: return .red
        case .info: return .secondary
        }
    }
}

/// In a room mic's inspector: its role and its Early and Late buses.
struct MicBusesSection: View {
    @ObservedObject var model: EngineModel
    let state: ShowState
    let source: Source

    var body: some View {
        let buses = source.buses ?? MicBuses()
        let locked = state.show.calibration?.locked == true
        Section {
            Picker("Role", selection: Binding(get: { source.micRole ?? .room }, set: { r in set { $0.micRole = r == .room ? nil : r } })) {
                ForEach(MicRole.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .help("Room: hangs in the room, away from the performers, and hears the hall. Stage: near the performers, for the early sound (the design checks treat them differently)")
            Toggle("Early and Late buses", isOn: Binding(get: { source.buses != nil }, set: { on in set { $0.buses = on ? MicBuses() : nil } }))
                .help("Splits the mic in two, as Ambiance does: the Early bus feeds the Early Matrix, the Late bus the room's tail, each with its own gain and EQ. The calibration sets them.")
                .disabled(locked)
            if source.buses != nil {
                busRow("Early", buses.early, locked: locked) { change in set { change(&$0.buses!.early) } }
                busRow("Late", buses.late, locked: locked) { change in set { change(&$0.buses!.late) } }
            }
        } header: {
            Text("Mic buses")
        } footer: {
            Text(locked ? "The calibration is locked: unlock it in Active Acoustics > Calibration to change the buses."
                 : "The shared feedback and signature EQ and the mic gain come from the calibration and apply to both buses.")
        }
    }

    private func busRow(_ name: String, _ bus: MicBus, locked: Bool, _ set: @escaping ((inout MicBus) -> Void) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            LabeledContent("\(name) gain") {
                LevelSlider(value: bus.gainDB, range: -40...12, step: 0.5, unit: "dB") { v in set { $0.gainDB = v } }
            }
            .disabled(locked)
            HStack {
                Text(bus.eq.isEmpty ? "\(name) EQ flat" : bus.eq.map { String(format: "%.0f Hz %+.1f", $0.hz, $0.gainDB) }.joined(separator: ", "))
                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary).lineLimit(2)
                Spacer()
                if !bus.eq.isEmpty { Button("Flat") { set { $0.eq = [] } }.font(.caption).disabled(locked) }
            }
        }
    }

    private func set(_ change: (inout Source) -> Void) {
        var s = source
        change(&s)
        if s != source { model.apply(.setSource(source: s)) }
    }
}

/// In a room's inspector: the Cluster layer (between the Early Matrix and the tail).
struct ClusterSection: View {
    let room: Room
    let set: ((inout Room) -> Void) -> Void

    var body: some View {
        Section {
            Toggle("Cluster", isOn: Binding(get: { room.cluster != nil }, set: { on in set { $0.cluster = on ? ClusterSettings() : nil } }))
            if let c = room.cluster {
                LabeledContent("Gain") {
                    LevelSlider(value: c.gainDB, range: -40...6, step: 0.5, unit: "dB") { v in set { $0.cluster?.gainDB = v } }
                }
                .help("Against the tail; the guide starts it 6 dB under")
                LabeledContent("Room size") {
                    HStack {
                        Toggle("Auto", isOn: Binding(get: { c.volumeM3 == nil }, set: { on in
                            set { $0.cluster?.volumeM3 = on ? nil : max(30, room.width * room.depth * room.height) }
                        }))
                        if let v = c.volumeM3 {
                            NumberField(title: "m³", value: v) { n in set { $0.cluster?.volumeM3 = min(max(n, 30), 300_000) } }.labelsHidden().frame(width: 80)
                        } else {
                            Text(String(format: "%.0f m³", room.width * room.depth * room.height)).foregroundStyle(.secondary)
                        }
                    }
                }
                .help("The virtual room the cluster's reflections spread over (four mean free paths). Auto: this room's box.")
                LabeledContent("Diffusion") {
                    LevelSlider(value: c.diffusion, range: 0...1, step: 0.05, unit: "", format: { String(format: "%.0f %%", $0 * 100) }) { v in
                        set { $0.cluster?.diffusion = v }
                    }
                }
            }
        } header: {
            Text("Cluster")
        } footer: {
            Text("A dense burst of reflections that bridges the Early Matrix and the tail, built from what feeds the tail (room mics' Late buses included).")
        }
    }
}

/// In a room's inspector: per-speaker trims on its tail and cluster.
struct TrimsSection: View {
    let state: ShowState
    let room: Room
    let set: ((inout Room) -> Void) -> Void

    var body: some View {
        let configs = state.roomConfigs()
        let k = state.show.rooms.firstIndex { $0.id == room.id }
        let outputs = Set(k.flatMap { $0 < configs.count ? configs[$0].speakers : nil } ?? [])
        let speakers = state.system.speakers.filter { outputs.isEmpty || outputs.contains($0.output) }.sorted { $0.number < $1.number }
        Section {
            ForEach(speakers) { s in
                LabeledContent(s.label) {
                    LevelSlider(value: room.trim(s.id), range: -12...6, step: 0.5, unit: "dB") { v in
                        set { r in
                            r.trims.removeAll { $0.speaker == s.id }
                            if v != 0 { r.trims.append(SpeakerTrim(speaker: s.id, dB: v)) }
                        }
                    }
                }
            }
            if !room.trims.isEmpty { Button("All to 0 dB") { set { $0.trims = [] } } }
        } header: {
            Text("Speaker trims")
        } footer: {
            Text("Evens the reverb out over the audience (the guide lifts overheads about 2 dB over the surrounds). Only this room's tail and cluster; not the Early Matrix or the direct sound.")
        }
    }
}
#endif
