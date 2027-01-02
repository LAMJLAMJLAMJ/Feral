#if canImport(SwiftUI) && os(macOS)
import FeralControl
import FeralScene
import SwiftUI

// What a snapshot stores (its scope: sources, fields per source, rooms) and the timecode that fires
// a snapshot or a cue.

/// The fields a source can store, in the order the grid shows them (rooms are not per source).
let sourceFields = SnapshotField.allCases.filter { $0 != .rooms }

/// Short column titles for the scope grid.
func shortFieldName(_ f: SnapshotField) -> String {
    switch f {
    case .position: return "Pos"
    case .gain: return "Level"
    case .mute: return "Mute"
    case .width: return "Spread"
    case .sends: return "Sends"
    case .lfe: return "LFE"
    case .input: return "Input"
    case .gate: return "Gate"
    case .eq: return "EQ"
    case .compressor: return "Comp"
    case .distance: return "Dist"
    case .reverb: return "Reverb"
    case .rooms: return "Rooms"
    }
}

/// The snapshot inspector's scope: which fields, which sources (and source groups), which rooms.
struct SnapshotScopeSections: View {
    @ObservedObject var model: EngineModel
    let state: ShowState
    let snapshot: Snapshot
    @State private var showGrid = false

    var body: some View {
        let counts = state.fieldCounts(of: snapshot)
        let stored = Set(snapshot.sources.map(\.id))
        let total = snapshot.sources.count
        Section {
            ForEach(sourceFields, id: \.self) { f in
                let n = counts[f] ?? 0
                Toggle(isOn: Binding(get: { n > 0 }, set: { on in set(state.snapshot(snapshot, storing: f, on)) })) {
                    HStack {
                        Text(fieldName(f))
                        if n > 0 && n < total { Text("\(n) of \(total) sources").font(.caption).foregroundStyle(.orange) }
                    }
                }
            }
        } header: {
            Text("Stores")
        } footer: {
            Text("Turning a field on stores it for every source in the snapshot, as they are now. A recall only changes what it stores. "
                 + "Use the grid to store different fields for different sources.")
        }
        Section {
            LabeledContent("Sources", value: "\(total) of \(state.show.sources.count)")
            HStack {
                Button("All sources") { set(state.snapshot(snapshot, including: state.show.sources.map(\.id).filter { !stored.contains($0) }, true)) }
                Button("No sources") { set(state.snapshot(snapshot, including: snapshot.sources.map(\.id), false)) }
                Spacer()
                Button("Edit scope grid…") { showGrid = true }
            }
            ForEach(state.show.sourceGroups) { g in
                let members = g.sources.filter { state.source($0) != nil }
                let inCount = members.filter(stored.contains).count
                Toggle(isOn: Binding(get: { !members.isEmpty && inCount == members.count },
                                     set: { on in set(state.snapshot(snapshot, including: on ? members.filter { !stored.contains($0) } : members, on)) })) {
                    HStack {
                        Text(g.stereo ? "\(g.name) (stereo)" : g.stem.map { "\(g.name) (\($0.shortTitle))" } ?? g.name)
                        if inCount > 0 && inCount < members.count {
                            Text("\(inCount) of \(members.count)").font(.caption).foregroundStyle(.orange)
                        }
                    }
                }
            }
        } header: {
            Text("Sources")
        } footer: {
            Text("A recall leaves every source it does not store alone. Ticking a source group adds its sources with the fields above.")
        }
        .sheet(isPresented: $showGrid) {
            SnapshotScopeGrid(model: model, snapshotID: snapshot.id).frame(minWidth: 760, minHeight: 480)
        }
        if !state.show.rooms.isEmpty {
            Section {
                ForEach(state.show.rooms) { r in
                    Toggle(r.label, isOn: Binding(get: { snapshot.rooms.contains { $0.id == r.id } },
                                                  set: { on in set(state.snapshot(snapshot, room: r.id, on)) }))
                }
            } header: {
                Text("Rooms")
            } footer: {
                Text("Each room ticked stores its sound (decay, size, levels, walls, mute) as it is now.")
            }
        }
    }

    private func set(_ s: Snapshot) { model.apply(.setSnapshot(snapshot: s)) }
}

/// Sources down the side, fields across the top: a tick stores that field for that source. The
/// first column takes a source in or out of the snapshot (with the fields of the others).
struct SnapshotScopeGrid: View {
    @ObservedObject var model: EngineModel
    let snapshotID: UUID
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let state = model.state, let snapshot = state.snapshot(snapshotID) {
                HStack {
                    Text("Scope of snapshot \(snapshot.label)").font(.headline)
                    Spacer()
                    Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
                }
                ScrollView([.vertical, .horizontal]) {
                    Grid(alignment: .center, horizontalSpacing: 6, verticalSpacing: 4) {
                        GridRow {
                            Text("Source").font(.caption.bold()).gridColumnAlignment(.leading)
                            Text("In").font(.caption.bold())
                            ForEach(sourceFields, id: \.self) { f in
                                Button(shortFieldName(f)) { column(f, state: state, snapshot: snapshot) }
                                    .buttonStyle(.borderless).font(.caption.bold())
                                    .help("\(fieldName(f)): click to tick or clear it for every source in the snapshot")
                            }
                        }
                        Divider()
                        ForEach(state.show.sources) { s in
                            let fields = state.fields(of: snapshot, source: s.id)
                            GridRow {
                                Text(s.label).lineLimit(1).frame(minWidth: 120, alignment: .leading)
                                Toggle("", isOn: Binding(get: { fields != nil },
                                                         set: { on in model.apply(.setSnapshot(snapshot: state.snapshot(snapshot, including: [s.id], on))) }))
                                    .labelsHidden()
                                ForEach(sourceFields, id: \.self) { f in
                                    Toggle("", isOn: Binding(get: { fields?.contains(f) ?? false },
                                                             set: { on in model.apply(.setSnapshot(snapshot: state.snapshot(snapshot, source: s.id, storing: f, on))) }))
                                        .labelsHidden()
                                        .opacity(fields == nil ? 0.4 : 1)
                                }
                            }
                        }
                    }
                    .padding(4)
                }
                Text("A tick stores that value from the source as it is now. Ticking a field for a source the snapshot does not store adds the source with only that field.")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                Text("The snapshot is gone.")
                Button("Close") { dismiss() }
            }
        }
        .padding(16)
    }

    /// A column header: every stored source gets the field, or (when all have it) none does.
    private func column(_ f: SnapshotField, state: ShowState, snapshot: Snapshot) {
        let all = !snapshot.sources.isEmpty && (state.fieldCounts(of: snapshot)[f] ?? 0) == snapshot.sources.count
        model.apply(.setSnapshot(snapshot: state.snapshot(snapshot, storing: f, !all)))
    }
}

/// The frame rate timecode triggers are written in, and chase.
struct TimecodeRateControls: View {
    @ObservedObject var model: EngineModel
    let motion: MotionSettings

    var body: some View {
        Picker("Frame rate", selection: Binding(get: { motion.tempo.fps }, set: { f in
            var t = motion.tempo; t.fps = f; model.setMotionTransport(motion, tempo: t)
        })) {
            ForEach(MotionTempo.frameRates, id: \.self) { f in Text(f == 29.97 ? "29.97 drop frame" : "\(Int(f)) fps").tag(f) }
        }
        Toggle("Chase (a jump in timecode recalls the snapshot that should be up)", isOn: Binding(get: { motion.tempo.chase }, set: { on in
            var t = motion.tempo; t.chase = on; model.setMotionTransport(motion, tempo: t)
        }))
        .help("When timecode jumps (a locate, or a second or more), Feral recalls at once the snapshot of the last snapshot or cue trigger before the new time")
    }
}

/// Timecode triggers for one snapshot (recall it) or one cue (GO it): the list, and a field to add one.
struct TimecodeTriggerSection: View {
    enum Target { case snapshot(Snapshot), cue(Cue) }

    @ObservedObject var model: EngineModel
    let state: ShowState
    let target: Target
    @State private var time = "01:00:00:00"

    var body: some View {
        let m = state.show.motion
        let mine: [TimecodeTrigger] = {
            switch target {
            case .snapshot(let s): return state.timecodeTriggers(recalling: s)
            case .cue(let c): return state.timecodeTriggers(going: c)
            }
        }()
        Section {
            ForEach(mine) { t in
                HStack {
                    Toggle("", isOn: Binding(get: { t.enabled }, set: { on in
                        model.setMotionTransport(m, triggers: m.timecodeTriggers.map { var x = $0; if x.id == t.id { x.enabled = on }; return x })
                    }))
                    .labelsHidden()
                    Text(Timecode.label(t.seconds, fps: m.tempo.fps)).monospacedDigit()
                    Spacer()
                    Button { model.setMotionTransport(m, triggers: m.timecodeTriggers.filter { $0.id != t.id }) } label: {
                        Image(systemName: "minus.circle")
                    }
                    .buttonStyle(.borderless)
                }
            }
            HStack {
                TextField("At", text: $time).monospacedDigit()
                Button("Add") { add(m) }
            }
            if m.tempo.sync == .none {
                Text("The clock runs by itself. To follow MIDI timecode or LTC, set the clock in the Motion window (Tempo).")
                    .font(.caption).foregroundStyle(.orange)
            }
        } header: {
            Text("Timecode")
        } footer: {
            switch target {
            case .snapshot: Text("Recalls the snapshot over its own fade when timecode passes this time (HH:MM:SS:FF at \(rateName(m.tempo.fps))).")
            case .cue: Text("GOes the cue (its snapshot, motion and auto-follow) when timecode passes this time (HH:MM:SS:FF at \(rateName(m.tempo.fps))).")
            }
        }
    }

    private func rateName(_ f: Double) -> String { f == 29.97 ? "29.97 drop frame" : "\(Int(f)) fps" }

    private func add(_ m: MotionSettings) {
        guard let s = Timecode.seconds(time, fps: m.tempo.fps) else {
            model.lastError = "A time is HH:MM:SS:FF (\(rateName(m.tempo.fps)))"
            return
        }
        let action: TriggerAction
        switch target {
        case .snapshot(let snap): action = .recall(snapshot: snap.id.uuidString, fadeSeconds: nil)
        case .cue(let cue): action = .go(cue: cue.id.uuidString)
        }
        model.setMotionTransport(m, triggers: m.timecodeTriggers + [TimecodeTrigger(seconds: s, action: action)])
    }
}
#endif
