#if canImport(SwiftUI) && os(macOS)
import FeralControl
import FeralScene
import SwiftUI

/// Window > Active Acoustics (⌥⌘A): the room mics, what each one feeds, the Early Matrix, the
/// loop's gain against Poletti's stability limits, worked out by the engine (from the virtual venue
/// for now) and live input levels from the meters; the room calibration and the design checks.
struct AcousticsView: View {
    @ObservedObject var model: EngineModel
    @State private var tab = Tab.overview

    enum Tab: String, CaseIterable, Identifiable {
        case overview = "Mics and loop"
        case matrix = "Early Matrix"
        case calibration = "Calibration"
        case design = "Design"
        var id: String { rawValue }
    }

    var body: some View {
        if let state = model.state {
            VStack(spacing: 0) {
                AcousticsHeader(report: model.status?.acoustics)
                    .padding(10)
                Divider()
                Picker("", selection: $tab) {
                    ForEach(Tab.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 520)
                .padding(8)
                switch tab {
                case .overview: AcousticsMics(model: model, meters: model.meters, state: state, report: model.status?.acoustics)
                case .matrix: EarlyMatrixView(model: model, state: state)
                case .calibration: CalibrationPanel(model: model, state: state)
                case .design: DesignPanel(state: state)
                }
            }
        } else {
            Text("Not connected").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// The whole loop in numbers, with a coloured status.
private struct AcousticsHeader: View {
    let report: ActiveAcousticsReport?

    var body: some View {
        if let r = report {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    Circle().fill(colour(r.status)).frame(width: 12, height: 12)
                    Text(title(r.status)).font(.headline)
                    Spacer()
                    Text(r.basis.map { "Loop values from the \($0)" } ?? "No loop values yet")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 2) {
                    GridRow {
                        value("Room mics", "\(r.mics.count)")
                        value("Channels", "\(r.channels)")
                        value("Speakers fed", "\(r.speakers)")
                        value("Power gain", db(r.powerGainDB))
                    }
                    GridRow {
                        value("Loop gain", db(r.loopDB))
                        value("50 % limit", db(r.limitDB))
                        value("Safe limit", db(r.safeDB))
                        value("Margin", db(r.marginDB), colour: colour(r.status))
                    }
                }
                .help("Loop gain: the mean power of the open loop's entries (speakers back into the mics, through the rooms and the Early Matrix), per channel. Limits from Poletti 2010 for this many unitary channels: at the 50 % limit half of such systems feed back; at the safe limit one in a thousand. Margin is how far the gain can go up before the safe limit.")
                ForEach(r.notes, id: \.self) { n in
                    Label(n, systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange)
                }
                ForEach(r.rooms, id: \.name) { room in
                    Text(roomLine(room)).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
        } else {
            Text("No room mics in this show. Make a source a room mic in its inspector (Input section).")
                .foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func value(_ name: String, _ text: String, colour: Color = .primary) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name).font(.caption).foregroundStyle(.secondary)
            Text(text).font(.body.monospacedDigit()).foregroundStyle(colour)
        }
    }

    private func roomLine(_ r: ActiveAcousticsReport.RoomRow) -> String {
        var s = "\(r.name): \(r.mics) mic(s) on lines of their own (unitary), decay \(String(format: "%.2f", r.decayS)) s"
        if let v = r.venueDecayS, let ratio = r.ratio { s += String(format: ", venue %.2f s, ratio %.2f", v, ratio) }
        if let m = r.maxRatio { s += String(format: ", two slopes above %.2f", m) }
        return s
    }
}

private func db(_ v: Double?) -> String { v.map { String(format: "%+.1f dB", $0) } ?? "–" }

private func colour(_ s: ActiveAcousticsReport.Status) -> Color {
    switch s {
    case .ok: return .green
    case .close: return .yellow
    case .over: return .orange
    case .unstable: return .red
    case .off, .unknown: return .gray
    }
}

private func title(_ s: ActiveAcousticsReport.Status) -> String {
    switch s {
    case .ok: return "Stable, with margin"
    case .close: return "Close to the safe limit"
    case .over: return "Over the safe limit: may ring"
    case .unstable: return "Likely to feed back"
    case .off: return "Room mics feed nothing yet"
    case .unknown: return "Loop gain unknown"
    }
}

/// One row per room mic: its live level and what it feeds.
private struct AcousticsMics: View {
    @ObservedObject var model: EngineModel
    @ObservedObject var meters: MeterStore
    let state: ShowState
    let report: ActiveAcousticsReport?

    var body: some View {
        let rows = report?.mics ?? []
        ScrollView {
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
                GridRow {
                    ForEach(["In", "Mic", "Level", "Room", "Line", "Send", "Early", "Nearest", "Loop"], id: \.self) {
                        Text($0).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Divider()
                ForEach(rows) { m in
                    GridRow {
                        Text("\(m.input)").monospacedDigit()
                        Text(m.name ?? "–").foregroundStyle(m.mute ? .secondary : .primary)
                        MeterBar(channel: meters.inputs.indices.contains(m.input - 1) ? meters.inputs[m.input - 1] : nil, vertical: false)
                            .frame(width: 120, height: 8)
                        Text(m.room ?? "–")
                        Text(m.line.map { "\($0 + 1)" } ?? "–").monospacedDigit()
                        Text(db(m.sendDB)).monospacedDigit()
                        Text(m.earlyPaths == 0 ? "–" : "\(m.earlyPaths) at \(db(m.earlyDB))").monospacedDigit()
                        Text(m.nearestSpeaker.map { String(format: "%.1f m", $0) } ?? "–").monospacedDigit()
                        Text(db(m.loopDB)).monospacedDigit()
                    }
                }
            }
            .padding(10)
        }
    }
}

/// The Early Matrix: room mics by speakers, each crosspoint a gain and a delay with no reverb.
private struct EarlyMatrixView: View {
    @ObservedObject var model: EngineModel
    let state: ShowState
    @State private var mode = Mode.connection
    @State private var fill = EarlyFill()

    enum Mode: String, CaseIterable, Identifiable {
        case connection = "Connection", gain = "Gain", delay = "Delay", mute = "Mute"
        var id: String { rawValue }
    }

    private var mics: [Source] { state.show.sources.filter(\.roomMic).sorted { $0.number < $1.number } }
    private var speakers: [Speaker] {
        let lfe = Set(state.system.lfeSpeakers)
        return state.system.speakers.filter { !lfe.contains($0.id) }.sorted { $0.number < $1.number }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Picker("", selection: $mode) { ForEach(Mode.allCases) { Text($0.rawValue).tag($0) } }
                    .pickerStyle(.segmented).labelsHidden().frame(maxWidth: 360)
                Spacer()
                let paths = mics.reduce(0) { $0 + $1.early.count }
                Text("Crosspoints: \(paths)/\(mics.count * speakers.count)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                Toggle("Global mute", isOn: Binding(get: { state.show.earlyMute == true }, set: { model.apply(.setEarlyMute(mute: $0)) }))
                    .toggleStyle(.button)
            }
            .padding(.horizontal, 10)
            HStack(spacing: 10) {
                Button("Fill from geometry") { for m in mics { model.setEarly(state.earlyFromGeometry(mic: m.id, fill: fill), of: m) } }
                    .help("For every room mic: the nearest speakers beyond the minimum distance, quieter the farther they are (Shading), together adding up to the level, each delayed so the early sound reaches every audience seat (or the listener) at least the pre-delay after the direct sound. Replaces each mic's crosspoints.")
                number("Level", $fill.levelDB, "dB")
                number("Pre-delay", $fill.predelayMS, "ms")
                number("Min distance", $fill.minDistance, "m")
                Stepper("Speakers \(fill.speakers)", value: $fill.speakers, in: 1...64).fixedSize()
                number("Shading", $fill.shadingDB, "dB/2×")
                    .help("Farther speakers are quieter by this much per doubling of their distance from the mic (6 is how a real reflection falls off; 0 makes every crosspoint equal)")
                Spacer()
                Button("Clear all") { for m in mics { model.setEarly([], of: m) } }
            }
            .padding(10)
            Divider()
            if mics.isEmpty {
                Text("No room mics in this show.").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView([.horizontal, .vertical]) {
                    Grid(alignment: .center, horizontalSpacing: 2, verticalSpacing: 2) {
                        GridRow {
                            Text("")
                            ForEach(speakers) { sp in
                                Text(sp.name ?? "\(sp.number)").font(.caption2).lineLimit(1).frame(width: 58)
                                    .help("Speaker \(sp.number), output \(sp.output)")
                            }
                        }
                        ForEach(mics) { mic in
                            GridRow {
                                Text(mic.label).font(.caption).lineLimit(1).frame(width: 110, alignment: .leading)
                                ForEach(speakers) { sp in
                                    EarlyCell(mode: mode, path: mic.early.first { $0.speaker == sp.id }) { new in
                                        var paths = mic.early.filter { $0.speaker != sp.id }
                                        if let new { paths.append(new) }
                                        model.setEarly(paths, of: mic)
                                    } connect: { EarlyPath(speaker: sp.id, gainDB: -12, delayMS: 15) }
                                    .frame(width: 58, height: 24)
                                }
                            }
                        }
                    }
                    .padding(10)
                }
            }
        }
    }

    private func number(_ name: String, _ value: Binding<Double>, _ unit: String) -> some View {
        HStack(spacing: 4) {
            Text(name).font(.caption)
            TextField(name, value: value, format: .number.precision(.fractionLength(0...1))).frame(width: 50)
            Text(unit).font(.caption).foregroundStyle(.secondary)
        }
    }
}

/// One crosspoint, shown and edited by the matrix's mode.
private struct EarlyCell: View {
    let mode: EarlyMatrixView.Mode
    let path: EarlyPath?
    let set: (EarlyPath?) -> Void
    let connect: () -> EarlyPath
    @State private var text = ""

    var body: some View {
        let on = path != nil
        ZStack {
            RoundedRectangle(cornerRadius: 3)
                .fill(on ? (path!.mute ? Color.gray.opacity(0.5) : Color.accentColor.opacity(0.8)) : Color.primary.opacity(0.06))
            switch mode {
            case .connection:
                Color.clear.contentShape(Rectangle()).onTapGesture { set(on ? nil : connect()) }
            case .gain, .delay:
                if let p = path {
                    TextField("", text: $text)
                        .textFieldStyle(.plain).multilineTextAlignment(.center).font(.caption.monospacedDigit())
                        .onAppear { text = shown(p) }
                        .onChange(of: p) { _, new in text = shown(new) }
                        .onChange(of: mode) { _, _ in text = shown(p) }
                        .onSubmit { commit(p) }
                }
            case .mute:
                if let p = path {
                    Image(systemName: p.mute ? "speaker.slash.fill" : "speaker.wave.2").font(.caption)
                        .contentShape(Rectangle())
                        .onTapGesture { var q = p; q.mute.toggle(); set(q) }
                }
            }
        }
        .help(path.map { String(format: "%+.1f dB, %.1f ms", $0.gainDB, $0.delayMS) + ($0.mute ? ", muted" : "") } ?? "Not connected")
    }

    private func shown(_ p: EarlyPath) -> String {
        mode == .gain ? String(format: "%.1f", p.gainDB) : String(format: "%.1f", p.delayMS)
    }

    private func commit(_ p: EarlyPath) {
        guard let v = Double(text.replacingOccurrences(of: ",", with: ".")) else { text = shown(p); return }
        var q = p
        if mode == .gain { q.gainDB = min(max(v, -80), 12) } else { q.delayMS = min(max(v, 0), EarlyPath.maxDelayMS) }
        set(q)
    }
}

/// In a room mic's inspector: its crosspoints, and the way to the window.
struct OpenAcousticsLink: View {
    let count: Int
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        LabeledContent("Early Matrix") {
            Button(count == 0 ? "No crosspoints: open…" : "\(count) crosspoint(s): open…") { openWindow(id: "acoustics") }
        }
    }
}

struct OpenAcousticsButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Active Acoustics (room mics, Early Matrix, loop)") { openWindow(id: "acoustics") }
            .keyboardShortcut("a", modifiers: [.command, .option])
    }
}
#endif
