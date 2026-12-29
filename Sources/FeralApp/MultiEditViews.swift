#if canImport(SwiftUI) && os(macOS)
import FeralControl
import FeralScene
import SwiftUI

extension EngineModel {
    /// One edit to several sources at once, as one command: each source gets its own values (nil
    /// leaves it alone).
    func updateEach(_ ids: [UUID], _ values: (Source) -> SourceValues?) {
        guard let state else { return }
        let updates = ids.compactMap { id -> SourceUpdate? in
            guard let s = state.source(id), let v = values(s) else { return nil }
            return SourceUpdate(id: id, values: v)
        }
        if !updates.isEmpty { apply(.updateSources(updates: updates)) }
    }

    /// One edit to several speakers at once, as one command (one rebuild).
    func changeSpeakers(_ ids: [UUID], _ change: (inout Speaker) -> Void) {
        guard let state else { return }
        let changed = ids.compactMap { id -> Speaker? in
            guard let s = state.speaker(id) else { return nil }
            var c = s
            change(&c)
            return c == s ? nil : c
        }
        if !changed.isEmpty { apply(.setSpeakers(speakers: changed)) }
    }
}

/// The numbers of a list, "1–4, 7, 9".
func numberRanges(_ numbers: [Int]) -> String {
    let n = Array(Set(numbers)).sorted()
    var parts: [String] = []
    var i = 0
    while i < n.count {
        var j = i
        while j + 1 < n.count && n[j + 1] == n[j] + 1 { j += 1 }
        parts.append(j > i ? "\(n[i])–\(n[j])" : "\(n[i])")
        i = j + 1
    }
    return parts.joined(separator: ", ")
}

/// A slider for several values at once. It shows the first; moving it moves every one by the same
/// amount, so their balance stays.
struct GroupLevel: View {
    let title: String
    let values: [Double]
    let range: ClosedRange<Double>
    let step: Double
    let unit: String
    let move: (_ by: Double) -> Void

    var body: some View {
        let first = values.first ?? 0
        let lo = values.min() ?? 0, hi = values.max() ?? 0
        LabeledContent {
            LevelSlider(value: first, range: range, step: step, unit: unit) { move($0 - first) }
        } label: {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                if hi - lo > 1e-9 {
                    Text(String(format: "%.1f to %.1f %@, moves together", lo, hi, unit)).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }
}

/// A switch for several things at once: on when every one is on. Changing it sets them all.
struct GroupToggle: View {
    let title: String
    let values: [Bool]
    let set: (Bool) -> Void

    var body: some View {
        let all = !values.isEmpty && values.allSatisfy { $0 }
        let some = values.contains(true) && !all
        Toggle(isOn: Binding(get: { all }, set: { set($0) })) {
            HStack(spacing: 4) {
                Text(title)
                if some { Text("(\(values.filter { $0 }.count) of \(values.count))").foregroundStyle(.secondary) }
            }
        }
    }
}

/// A typed number for several things at once: it shows their value if they share one, else
/// "mixed". What is typed sets them all.
struct GroupNumberField: View {
    let title: String
    let values: [Double]
    let set: (Double) -> Void
    @State private var text = ""
    @FocusState private var focused: Bool

    private var common: Double? {
        guard let f = values.first, values.allSatisfy({ abs($0 - f) < 1e-9 }) else { return nil }
        return f
    }

    var body: some View {
        TextField(title, text: $text, prompt: Text("mixed"))
            .focused($focused)
            .onSubmit(commit)
            .onAppear { show() }
            .onChange(of: values) { _, _ in if !focused { show() } }
            .onChange(of: focused) { _, now in if !now { commit() } }
    }

    private func show() { text = common.map(NumberField.format) ?? "" }

    private func commit() {
        if let v = NumberField.parse(text) {
            if v != common { set(v) }
            text = NumberField.format(v)
        } else {
            show()
        }
    }
}

/// "Move by" x, y and z: moves every selected thing by the same distance.
struct MoveByRow: View {
    let move: (Double, Double, Double) -> Void
    @State private var dx = ""
    @State private var dy = ""
    @State private var dz = ""

    var body: some View {
        LabeledContent("Move by (m)") {
            HStack(spacing: 4) {
                TextField("x", text: $dx, prompt: Text("x")).frame(width: 44)
                TextField("y", text: $dy, prompt: Text("y")).frame(width: 44)
                TextField("z", text: $dz, prompt: Text("z")).frame(width: 44)
                Button("Move") {
                    let x = NumberField.parse(dx) ?? 0, y = NumberField.parse(dy) ?? 0, z = NumberField.parse(dz) ?? 0
                    if x != 0 || y != 0 || z != 0 { move(x, y, z) }
                    dx = ""; dy = ""; dz = ""
                }
            }
            .labelsHidden()
            .multilineTextAlignment(.trailing)
        }
        .help("Moves them all by the same amount, so their layout stays")
    }
}

/// Several sources selected (⌘-click or ⇧-click in the list or on the plan): every change goes to all
/// of them, as one command.
struct MultiSourceInspector: View {
    @ObservedObject var model: EngineModel
    let state: ShowState
    /// The selected sources, in the show's order.
    let sources: [Source]
    @Binding var selection: Selection?
    @Binding var multiple: Set<Selection>
    @State private var deleting = false

    /// The selection with the other side of any stereo pair: level, sends and the rest go to both.
    private var ids: [UUID] { model.withStereoPartners(sources.map(\.id)) }
    private var first: Source { sources[0] }

    var body: some View {
        Form {
            Section {
                LabeledContent("Sources", value: numberRanges(sources.map(\.number)))
                LabeledContent("Headphones") {
                    HStack(spacing: 6) {
                        Button("Solo") { model.toggleListen(sources.map(\.id), pfl: false) }
                        Button("PFL") { model.toggleListen(sources.map(\.id), pfl: true) }
                    }
                    .disabled(model.status?.monitor?.isOn != true)
                }
            } header: {
                HStack(spacing: 8) {
                    Image(systemName: "circle.grid.2x2.fill").foregroundStyle(first.color)
                    Text("\(sources.count) sources").font(.headline)
                }
            } footer: {
                Text("Every change goes to all of them. Sliders move them all by the same amount; a typed number sets them all to it.")
            }
            Section("Position") {
                GroupNumberField(title: "x (m)", values: sources.map(\.position.x)) { v in place { $0.x = v } }
                GroupNumberField(title: "y (m)", values: sources.map(\.position.y)) { v in place { $0.y = v } }
                GroupNumberField(title: "z (m)", values: sources.map(\.position.z)) { v in place { $0.z = v } }
                MoveByRow { x, y, z in
                    model.updateEach(ids) { s in SourceValues(position: Position(s.position.x + x, s.position.y + y, s.position.z + z)) }
                }
                Button("Snap to nearest speakers") { model.snapToNearestSpeakers(sources.map(\.id)) }
                    .help("Moves each source onto the nearest speaker of the groups it sends to")
                let live = ids.filter { (model.status?.owner(of: $0) ?? .cues) != .cues }
                if !live.isEmpty {
                    LabeledContent("Position from") {
                        HStack {
                            Text("\(live.count) live from OSC or tracking").foregroundStyle(.orange)
                            Button("Hand back to cues") { model.send(.release(sources: live)) }
                        }
                    }
                }
            }
            Section("Level") {
                GroupLevel(title: "Gain", values: sources.map(\.gainDB), range: -40...10, step: 0.5, unit: "dB") { d in
                    model.updateEach(ids) { s in SourceValues(gainDB: clamp(s.gainDB + d, -40...10)) }
                }
                GroupToggle(title: "Mute", values: sources.map(\.mute)) { m in model.updateEach(ids) { _ in SourceValues(mute: m) } }
                GroupLevel(title: "Spread", values: sources.map(\.width), range: 0...360, step: 1, unit: "°") { d in
                    model.updateEach(ids) { s in SourceValues(width: clamp(s.width + d, 0...360)) }
                }
            }
            DistanceSection(model: model, state: state, source: first, also: others)
            ReverbSection(model: model, state: state, source: first, also: others)
            Section("Input") {
                GroupLevel(title: "Trim", values: sources.map(\.trimDB), range: -24...24, step: 0.5, unit: "dB") { d in
                    model.updateEach(ids) { s in SourceValues(trimDB: clamp(s.trimDB + d, -24...24)) }
                }
                GroupToggle(title: "Invert polarity", values: sources.map(\.invert)) { v in model.updateEach(ids) { _ in SourceValues(invert: v) } }
                GroupNumberField(title: "Delay (ms)", values: sources.map(\.delayMS)) { v in
                    model.updateEach(ids) { _ in SourceValues(delayMS: clamp(v, 0...1000)) }
                }
            }
            Section {
                LiveGateControls(model: model, meters: model.meters, source: first, also: others)
            } header: {
                Text("Gate")
            } footer: {
                Text("Shows \(first.label)'s gate. A change gives every selected source this gate.")
            }
            Section {
                LiveEQControls(model: model, spectrum: model.spectrum, source: first, also: others)
            } header: {
                Text("EQ")
            } footer: {
                Text("Shows \(first.label)'s EQ. A change gives every selected source this EQ.")
            }
            Section {
                LiveCompressorControls(model: model, meters: model.meters, spectrum: model.spectrum, source: first, also: others)
            } header: {
                Text("Compressor")
            } footer: {
                Text("Shows \(first.label)'s compressor. A change gives every selected source this compressor.")
            }
            Section("Sends") {
                ForEach(state.show.groups) { g in
                    let sends = sources.map { s in s.sends.first { $0.group == g.id } }
                    VStack(alignment: .leading, spacing: 2) {
                        GroupToggle(title: "\(g.name) (\(g.renderer.title))", values: sends.map { $0 != nil }) { on in
                            model.updateEach(ids) { s in
                                let has = s.sends.contains { $0.group == g.id }
                                if on == has { return nil }
                                return SourceValues(sends: on ? ordered(s.sends + [GroupSend(group: g.id)])
                                                              : s.sends.filter { $0.group != g.id })
                            }
                        }
                        let levels = sends.compactMap { $0?.gainDB }
                        if !levels.isEmpty {
                            GroupLevel(title: "Send", values: levels, range: -40...10, step: 0.5, unit: "dB") { d in
                                model.updateEach(ids) { s in
                                    guard s.sends.contains(where: { $0.group == g.id }) else { return nil }
                                    return SourceValues(sends: s.sends.map { $0.group == g.id ? GroupSend(group: g.id, gainDB: clamp($0.gainDB + d, -40...10)) : $0 })
                                }
                            }
                        }
                    }
                }
                if !state.system.lfeSpeakers.isEmpty {
                    GroupToggle(title: "LFE send", values: sources.map { $0.lfeDB != nil }) { on in
                        model.updateEach(ids) { s in
                            if on == (s.lfeDB != nil) { return nil }
                            return on ? SourceValues(lfeDB: -10) : SourceValues(lfeOff: true)
                        }
                    }
                    let lfe = sources.compactMap(\.lfeDB)
                    if !lfe.isEmpty {
                        GroupLevel(title: "LFE", values: lfe, range: -40...10, step: 1, unit: "dB") { d in
                            model.updateEach(ids) { s in s.lfeDB.map { SourceValues(lfeDB: clamp($0 + d, -40...10)) } }
                        }
                    }
                }
            }
            Section {
                HStack {
                    Button("Group them") {
                        let members = sources.map(\.id)
                        multiple = []
                        if let id = model.addSourceGroup(with: members) { selection = .sourceGroup(id) }
                    }
                    .help("A new source group with these sources")
                    Spacer()
                    Button("Delete \(sources.count) sources…", role: .destructive) { deleting = true }
                }
            }
        }
        .formStyle(.grouped)
        .confirmationDialog("Delete \(sources.count) sources?", isPresented: $deleting, titleVisibility: .visible) {
            Button("Delete \(sources.count) sources", role: .destructive) {
                model.deleteSources(sources.map(\.id))
                multiple = []
                selection = nil
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(sources.map(\.label).joined(separator: ", ") + ". They stop playing at once.")
        }
    }

    /// The selected sources after the first.
    private var others: [UUID] { ids.filter { $0 != first.id } }

    /// Sets one coordinate on the selected sources (not their stereo partners, as with one source).
    private func place(_ change: @escaping (inout Position) -> Void) {
        model.updateEach(sources.map(\.id)) { s in
            var p = s.position
            change(&p)
            return p == s.position ? nil : SourceValues(position: p)
        }
    }

    /// Sends in the groups' order.
    private func ordered(_ sends: [GroupSend]) -> [GroupSend] {
        let order = state.show.groups.map(\.id)
        return sends.sorted { (order.firstIndex(of: $0.group) ?? 0) < (order.firstIndex(of: $1.group) ?? 0) }
    }
}

/// Several speakers selected: output groups, position and the system layer for all of them at once.
struct MultiSpeakerInspector: View {
    @ObservedObject var model: EngineModel
    let state: ShowState
    /// The selected speakers, by number.
    let speakers: [Speaker]
    @Binding var selection: Selection?
    @Binding var multiple: Set<Selection>
    @State private var deleting = false

    private var ids: [UUID] { speakers.map(\.id) }

    var body: some View {
        let lfe = Set(state.system.lfeSpeakers)
        let lonely = speakers.filter { s in !lfe.contains(s.id) && !state.show.groups.contains { $0.speakers.contains(s.id) } }
        Form {
            Section {
                LabeledContent("Speakers", value: numberRanges(speakers.map(\.number)))
                LabeledContent("Outputs", value: numberRanges(speakers.map(\.output)))
            } header: {
                HStack(spacing: 8) {
                    Image(systemName: "diamond.fill").foregroundStyle(.gray)
                    Text("\(speakers.count) speakers").font(.headline)
                }
            } footer: {
                Text("Every change goes to all of them. A typed number sets them all to it.")
            }
            Section("Output groups") {
                if !lonely.isEmpty {
                    Label("\(lonely.count) of them in no output group, so they play nothing.", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                }
                ForEach(state.show.groups) { g in
                    GroupToggle(title: "\(g.name) (\(g.renderer.title))", values: speakers.map { g.speakers.contains($0.id) }) { on in
                        model.setSpeakers(ids, of: g, on)
                    }
                }
                GroupToggle(title: "LFE (\(state.system.lfeMode.title))", values: speakers.map { lfe.contains($0.id) }) { on in
                    var list = state.system.lfeSpeakers.filter { !ids.contains($0) }
                    if on { list += ids }
                    model.apply(.setLFESpeakers(speakers: list))
                }
            }
            Section("Position") {
                GroupNumberField(title: "x (m)", values: speakers.map(\.position.x)) { v in model.changeSpeakers(ids) { $0.position.x = v } }
                GroupNumberField(title: "y (m)", values: speakers.map(\.position.y)) { v in model.changeSpeakers(ids) { $0.position.y = v } }
                GroupNumberField(title: "z (m)", values: speakers.map(\.position.z)) { v in model.changeSpeakers(ids) { $0.position.z = v } }
                MoveByRow { x, y, z in
                    model.changeSpeakers(ids) { $0.position = Position($0.position.x + x, $0.position.y + y, $0.position.z + z) }
                }
            }
            Section("System layer (cues never change it)") {
                GroupNumberField(title: "Delay (ms)", values: speakers.map(\.delayMS)) { v in model.changeSpeakers(ids) { $0.delayMS = clamp(v, 0...1000) } }
                GroupNumberField(title: "Trim (dB)", values: speakers.map(\.trimDB)) { v in model.changeSpeakers(ids) { $0.trimDB = min(v, 24) } }
                GroupToggle(title: "Polarity inverted", values: speakers.map(\.invert)) { v in model.changeSpeakers(ids) { $0.invert = v } }
                GroupToggle(title: "Mute", values: speakers.map(\.mute)) { v in model.changeSpeakers(ids) { $0.mute = v } }
            }
            Section {
                HStack {
                    Button("New output group with them") {
                        multiple = []
                        if let id = model.addSpeakerGroup(with: ids) { selection = .speakerGroup(id) }
                    }
                    Spacer()
                    Button("Delete \(speakers.count) speakers…", role: .destructive) { deleting = true }
                }
            }
        }
        .formStyle(.grouped)
        .confirmationDialog("Delete \(speakers.count) speakers?", isPresented: $deleting, titleVisibility: .visible) {
            Button("Delete \(speakers.count) speakers", role: .destructive) {
                model.deleteSpeakers(ids)
                multiple = []
                selection = nil
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("They leave every output group and stop playing at once. The system layer (delay, EQ, trim) goes with them.")
        }
    }
}

/// Sources and speakers both selected: nothing to edit together.
struct MixedSelectionSummary: View {
    let sources: Int
    let speakers: Int
    let others: Int

    var body: some View {
        Form {
            Section("\(sources + speakers + others) selected") {
                if sources > 0 { LabeledContent("Sources", value: "\(sources)") }
                if speakers > 0 { LabeledContent("Speakers", value: "\(speakers)") }
                if others > 0 { LabeledContent("Other", value: "\(others)") }
                Text("Select only sources, or only speakers, to change them together.").foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

func clamp(_ v: Double, _ range: ClosedRange<Double>) -> Double { min(max(v, range.lowerBound), range.upperBound) }
#endif
