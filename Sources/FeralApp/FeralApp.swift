#if canImport(SwiftUI) && os(macOS)
import AppKit
import FeralControl
import FeralScene
import SwiftUI

struct FeralApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var model = EngineModel()
    @AppStorage("engineHost") private var host = "127.0.0.1"
    @AppStorage("enginePort") private var port = defaultControlPort

    var body: some Scene {
        WindowGroup("Feral") {
            ContentView(model: model)
                .frame(minWidth: 1100, minHeight: 680)
                .onAppear { model.connect(host: host, port: port) }
        }
        .commands {
            CommandGroup(after: .newItem) {
                Divider()
                ResetEverythingButton(model: model)
            }
            CommandGroup(after: .windowArrangement) {
                OpenMonitorButton()
                OpenMixerButton()
                OpenSendsButton()
                OpenMotionButton()
                OpenTapsButton()
                OpenAcousticsButton()
            }
            CommandMenu("Engine") {
                EngineMenu(service: model.service)
            }
            CommandMenu("Audio") {
                AudioMenu(model: model)
            }
        }
        Window("Control monitor", id: "monitor") {
            MonitorView(model: model, monitor: model.monitor)
        }
        .defaultSize(width: 980, height: 620)
        Window("Mixer", id: "mixer") {
            MixerWindow(model: model)
        }
        .defaultSize(width: 900, height: 420)
        Window("Sends", id: "sends") {
            SendsView(model: model)
        }
        .defaultSize(width: 760, height: 520)
        Window("Motion", id: "motion") {
            MotionWindow(model: model)
        }
        .defaultSize(width: 1200, height: 780)
        Window("Taps", id: "taps") {
            TapsView(model: model)
        }
        .defaultSize(width: 640, height: 520)
        Window("Active Acoustics", id: "acoustics") {
            AcousticsView(model: model)
        }
        .defaultSize(width: 980, height: 600)
        Window("Patch", id: "patch") {
            PatchView(model: model, meters: model.meters)
        }
        .defaultSize(width: 1100, height: 720)
        Settings {
            SettingsView(model: model)
        }
    }
}

/// Window > Control monitor (⌥⌘M).
struct OpenMonitorButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Control monitor") { openWindow(id: "monitor") }
            .keyboardShortcut("m", modifiers: [.command, .option])
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Run as a normal app with a Dock icon and menu bar, also when started with `swift run`.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

/// Feral > Settings: which engine to connect to.
struct SettingsView: View {
    @ObservedObject var model: EngineModel
    @AppStorage("engineHost") private var host = "127.0.0.1"
    @AppStorage("enginePort") private var port = defaultControlPort

    var body: some View {
        Form {
            TextField("Engine address", text: $host)
            TextField("Port", value: $port, format: .number.grouping(.never))
            Text("127.0.0.1 is the engine on this Mac. For an engine on another Mac, set its engine.json "
                 + "controlAddress to 0.0.0.0 and enter that Mac's IP address here.")
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Connect") { model.connect(host: host, port: port) }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 420)
    }
}

struct ContentView: View {
    @ObservedObject var model: EngineModel
    @Environment(\.openWindow) private var openWindow
    @State private var selection: Selection?
    /// The sources or speakers selected when there are more than one (⌘-click or ⇧-click in the list
    /// or on the plan); otherwise `selection` is it.
    @State private var multiple: Set<Selection> = []
    @State private var moveSpeakers = false
    @AppStorage("showMeters") private var showMeters = true
    @AppStorage("showMixer") private var showMixer = false
    @AppStorage("showHeight") private var showHeight = true
    @AppStorage("showInspector") private var showInspector = true

    var body: some View {
        NavigationSplitView {
            SidebarView(model: model, meters: model.meters, selection: $selection, multiple: $multiple)
                .navigationSplitViewColumnWidth(min: 270, ideal: 310, max: 420)
        } detail: {
            // The inspector is a plain column beside the plan: SwiftUI's .inspector inside a
            // NavigationSplitView's detail left its controls unclickable on macOS.
            HStack(spacing: 0) {
                detail
                if showInspector {
                    Divider()
                    Group {
                        if let state = model.state {
                            InspectorView(model: model, meters: model.meters, state: state, selection: $selection, multiple: $multiple)
                        } else {
                            Text("Not connected").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    }
                    .frame(width: 320)
                }
            }
            .modifier(ResetConfirmation(model: model, selection: $selection, multiple: $multiple))
        }
        .navigationTitle(model.state?.show.name ?? "Feral")
        .navigationSubtitle(subtitle)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                SoundCardPicker(model: model)
                Button { openWindow(id: "patch") } label: { Label("Patch", systemImage: "square.grid.3x3") }
                    .help("Patch the sound card's inputs and outputs to Feral's (⌥⌘P)")
                Toggle(isOn: $moveSpeakers) { Label("Move speakers", systemImage: "hifispeaker.2") }
                    .help("Let the plan move speakers too (the system layer)")
                Toggle(isOn: $showHeight) { Label("Height", systemImage: "arrow.up.and.down.square") }
                    .keyboardShortcut("e", modifiers: [.command, .shift])
                    .help("Show or hide the height view beside the plan (⇧⌘E)")
                Toggle(isOn: $showMixer) { Label("Mixer", systemImage: "slider.vertical.3") }
                    .keyboardShortcut("x", modifiers: [.command, .shift])
                    .help("Show or hide the mixer under the plan (⇧⌘X); Window > Mixer (⌥⌘X) opens it in its own window")
                Toggle(isOn: $showMeters) { Label("Meters", systemImage: "chart.bar.xaxis") }
                    .keyboardShortcut("m", modifiers: [.command, .shift])
                    .help("Show or hide the output meters above the plan (⇧⌘M)")
                HeadphonesButton(model: model)
                Button { openWindow(id: "sends") } label: { Label("Sends", systemImage: "tablecells") }
                    .help("Every source's sends to every speaker group, as one grid (⌥⌘S)")
                Button { openWindow(id: "motion") } label: { Label("Motion", systemImage: "point.forward.to.point.capsulepath") }
                    .help("Clips that move sources along paths, with tempo and timecode (⌥⌘T)")
                Button { openWindow(id: "monitor") } label: {
                    Label("Control monitor", systemImage: "antenna.radiowaves.left.and.right")
                }
                .help("The OSC and MIDI the engine hears, and test messages to send it (⌥⌘M)")
                Button { model.save() } label: { Label("Save", systemImage: "square.and.arrow.down") }
                    .keyboardShortcut("s", modifiers: .command)
                    .help("Save the show (⌘S)")
                    .disabled(model.state == nil)
                Toggle(isOn: $showInspector) { Label("Inspector", systemImage: "sidebar.right") }
                    .help("Show the inspector")
            }
        }
        .alert("The engine refused that", isPresented: Binding(get: { model.lastError != nil },
                                                                set: { if !$0 { model.lastError = nil } })) {
            Button("OK") { model.lastError = nil }
        } message: {
            Text(model.lastError ?? "")
        }
        .modifier(ServiceAlert(service: model.service))
        .modifier(DeviceSwitchConfirmation(model: model))
        .onChange(of: selection) { _, new in
            // Something picked on its own (the plan, the mixer) ends a multiple selection.
            if let new, !multiple.contains(new) { multiple = [] }
        }
        .onChange(of: presentIDs) { _, _ in
            // Deleted things leave the selection.
            guard let state = model.state, !multiple.isEmpty else { return }
            let kept = multiple.filter { s in
                switch s {
                case .source(let id): return state.source(id) != nil
                case .speaker(let id): return state.speaker(id) != nil
                default: return true
                }
            }
            if kept != multiple { multiple = kept.count > 1 ? kept : [] }
        }
    }

    @ViewBuilder
    private var detail: some View {
        if let state = model.state {
            VStack(spacing: 0) {
                // Outputs at the top, the input mixer at the bottom, so they never look alike.
                MeterBridge(meters: model.meters, state: state, selection: $selection, shown: $showMeters)
                Divider()
                HStack(spacing: 0) {
                    PlanView(model: model, meters: model.meters, state: state, selection: $selection, multiple: $multiple, moveSpeakers: moveSpeakers)
                    Divider()
                    ElevationView(model: model, meters: model.meters, state: state, selection: $selection,
                                  moveSpeakers: moveSpeakers, shown: $showHeight)
                }
                Divider()
                MixerView(model: model, meters: model.meters, selection: $selection, docked: $showMixer)
            }
        } else {
            VStack(spacing: 10) {
                ProgressView()
                Text(model.connected ? "Loading the show…" : "Waiting for feral-engine at \(model.address)")
                EngineStateLine(service: model.service, local: EngineService.isLocal(model.host))
                EngineControls(service: model.service, local: EngineService.isLocal(model.host))
                Text("Feral > Settings sets the engine's address.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    /// Every source and speaker, so a deletion is noticed.
    private var presentIDs: [UUID] {
        guard let state = model.state else { return [] }
        return state.show.sources.map(\.id) + state.system.speakers.map(\.id)
    }

    private var subtitle: String {
        guard model.connected, let s = model.status else { return "not connected" }
        return s.unsaved == 0 ? "saved" : "\(s.unsaved) unsaved change(s)"
    }
}

/// The GO panel, then the cue list, snapshots, sources or speakers, then the engine's state.
struct SidebarView: View {
    @ObservedObject var model: EngineModel
    let meters: MeterStore
    @Binding var selection: Selection?
    @AppStorage("sidebarTab") private var tab = Tab.cues
    /// Snapshot safe mode: Update is greyed out everywhere, so no snapshot is overwritten by mistake.
    @AppStorage("snapshotsSafe") private var snapshotsSafe = false
    /// A source waiting for the person to confirm deleting it.
    @State private var deleting: Source?
    /// Several sources waiting for the person to confirm deleting them.
    @State private var deletingMany: [Source] = []
    @State private var deletingSpeakers: [Speaker] = []
    @State private var deletingGroup: SpeakerGroup?
    @State private var deletingGroupAndSpeakers: SpeakerGroup?
    /// Speakers > Layout is open.
    @State private var addingLayout = false
    /// The rows selected when there are more than one (⌘-click or ⇧-click); otherwise `selection` is it.
    @Binding var multiple: Set<Selection>

    enum Tab: String, CaseIterable {
        case cues = "Cues", snapshots = "Snapshots", sources = "Sources", speakers = "Speakers", rooms = "Rooms"
    }

    var body: some View {
        VStack(spacing: 0) {
            GoPanel(model: model)
            Divider()
            Picker("List", selection: $tab) { ForEach(Tab.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
                .pickerStyle(.segmented)
                .labelsHidden()
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
            if let state = model.state {
                listHeader(state)
                List(selection: listSelection) {
                    switch tab {
                    case .cues:
                        ForEach(state.orderedCues) { cue in
                            CueRow(cue: cue, state: state, status: model.status)
                                .tag(Selection.cue(cue.id))
                                .contextMenu {
                                    Button("GO this cue") { model.go(cue.id.uuidString) }
                                    Divider()
                                    Button("Delete", role: .destructive) { model.apply(.removeCue(id: cue.id)) }
                                }
                        }
                    case .snapshots:
                        ForEach(state.show.snapshots.sorted { $0.number < $1.number }) { snap in
                            SnapshotRow(snapshot: snap, safe: snapshotsSafe, recall: { model.recall(snap) }, update: { model.restore(snap) })
                                .tag(Selection.snapshot(snap.id))
                                .contextMenu {
                                    Button("Recall over \(snap.fadeSeconds.short) s") { model.recall(snap) }
                                    Button("Recall now") { model.recall(snap, fadeSeconds: 0) }
                                    Button("Update from the sources as they are") { model.restore(snap) }.disabled(snapshotsSafe)
                                    Button("Add a cue for it") { if let id = model.addCue(for: snap) { selection = .cue(id) } }
                                    Divider()
                                    Button("Delete", role: .destructive) { model.apply(.removeSnapshot(id: snap.id)) }
                                }
                        }
                    case .sources:
                        // Stereo pairs and multichannel sources are sources here, not groups.
                        let groups = state.show.sourceGroups.filter { !$0.isMultichannel }
                        if !groups.isEmpty {
                            Section("Groups") {
                                ForEach(groups) { g in
                                    SourceGroupRow(group: g, state: state)
                                        .tag(Selection.sourceGroup(g.id))
                                        .contextMenu {
                                            Button(g.mute ? "Unmute" : "Mute") { var c = g; c.mute.toggle(); model.setSourceGroup(c) }
                                            Divider()
                                            Button("Delete group", role: .destructive) {
                                                model.apply(.removeSourceGroup(id: g.id))
                                                if selection == .sourceGroup(g.id) { selection = nil }
                                            }
                                        }
                                }
                            }
                        }
                        Section {
                            // A stereo pair is one row, on its left side; a multichannel source on its first channel.
                            ForEach(state.show.sources.filter { !isRightOfPair($0.id, state) }) { s in
                                sourceRow(s, state)
                                    .tag(Selection.source(s.id))
                                    .contextMenu { sourceMenu(s, state) }
                            }
                        } header: {
                            if !groups.isEmpty { Text("Sources") }
                        }
                    case .speakers:
                        let groups = groupOf(state)
                        Section("Output groups") {
                            // The Binaural group is always there and cannot be deleted.
                            BinauralGroupRow(model: model)
                                .tag(Selection.binaural)
                            LFEGroupRow(state: state)
                                .tag(Selection.lfe)
                            ForEach(state.show.groups) { g in
                                OutputGroupRow(group: g, state: state)
                                    .tag(Selection.speakerGroup(g.id))
                                    .contextMenu {
                                        Menu("Algorithm") {
                                            ForEach(Renderer.allCases, id: \.self) { r in
                                                Button { var c = g; c.renderer = r; model.apply(.setGroup(group: c)) } label: {
                                                    if g.renderer == r { Label(r.title, systemImage: "checkmark") } else { Text(r.title) }
                                                }
                                            }
                                        }
                                        Divider()
                                        Button("Delete group…", role: .destructive) { deletingGroup = g }
                                        Button(Self.deleteWithSpeakersTitle(g, state), role: .destructive) {
                                            deletingGroupAndSpeakers = g
                                        }
                                        .disabled(g.speakers.isEmpty)
                                    }
                                }
                        }
                        Section {
                            ForEach(state.system.speakers.sorted { $0.number < $1.number }) { s in
                                SpeakerRow(speaker: s, group: groups[s.id], lfe: state.system.lfeSpeakers.contains(s.id), meters: meters)
                                    .tag(Selection.speaker(s.id))
                                    .contextMenu { speakerMenu(s, state) }
                            }
                        } header: {
                            Text("Speakers")
                        }
                    case .rooms:
                        ForEach(state.show.rooms) { r in
                            RoomRow(room: r, state: state)
                                .tag(Selection.room(r.id))
                                .contextMenu {
                                    Button(r.mute ? "Unmute" : "Mute") { var c = r; c.mute.toggle(); model.apply(.setRoom(room: c)) }
                                    Menu("Preset") {
                                        ForEach(Room.Preset.allCases, id: \.self) { p in Button(p.title) { model.apply(.setRoom(room: r.with(p))) } }
                                    }
                                    Divider()
                                    Button("Delete room", role: .destructive) {
                                        model.apply(.removeRoom(id: r.id))
                                        if selection == .room(r.id) { selection = nil }
                                    }
                                }
                        }
                    }
                }
                .listStyle(.inset)
                .onDeleteCommand {
                    if tab == .speakers {
                        deletingSpeakers = selectedSpeakers(state)
                        return
                    }
                    let targets = selectedSources(state)
                    if targets.count == 1 { deleting = targets[0] } else if targets.count > 1 { deletingMany = targets }
                }
            } else {
                Spacer()
            }
            Divider()
            EngineStatusBar(model: model, meters: meters)
        }
        .modifier(DeleteSourceConfirmation(model: model, source: $deleting, selection: $selection))
        .confirmationDialog("Delete \(deletingMany.count) sources?",
                            isPresented: Binding(get: { !deletingMany.isEmpty }, set: { if !$0 { deletingMany = [] } }),
                            titleVisibility: .visible) {
            Button("Delete \(deletingMany.count) sources", role: .destructive) {
                model.deleteSources(deletingMany.map(\.id))
                multiple = []
                if case .source(let id) = selection, deletingMany.contains(where: { $0.id == id }) { selection = nil }
                deletingMany = []
            }
            Button("Cancel", role: .cancel) { deletingMany = [] }
        } message: {
            Text(deletingMany.map(\.label).joined(separator: ", ") + ". They stop playing at once.")
        }
        .sheet(isPresented: $addingLayout) {
            LayoutSheet(model: model) { new in
                multiple = []
                selection = new
            }
        }
        .confirmationDialog(deletingSpeakers.count == 1 ? "Delete \(deletingSpeakers[0].label)?" : "Delete \(deletingSpeakers.count) speakers?",
                            isPresented: Binding(get: { !deletingSpeakers.isEmpty }, set: { if !$0 { deletingSpeakers = [] } }),
                            titleVisibility: .visible) {
            Button(deletingSpeakers.count == 1 ? "Delete speaker" : "Delete \(deletingSpeakers.count) speakers", role: .destructive) {
                model.deleteSpeakers(deletingSpeakers.map(\.id))
                multiple = []
                if case .speaker(let id) = selection, deletingSpeakers.contains(where: { $0.id == id }) { selection = nil }
                deletingSpeakers = []
            }
            Button("Cancel", role: .cancel) { deletingSpeakers = [] }
        } message: {
            Text("They leave every output group and stop playing at once. The system layer (delay, EQ, trim) goes with them.")
        }
        .confirmationDialog("Delete \(deletingGroup?.name ?? "the group")?",
                            isPresented: Binding(get: { deletingGroup != nil }, set: { if !$0 { deletingGroup = nil } }),
                            titleVisibility: .visible) {
            Button("Delete group", role: .destructive) {
                if let g = deletingGroup {
                    model.apply(.removeGroup(id: g.id))
                    if selection == .speakerGroup(g.id) { selection = nil }
                }
                deletingGroup = nil
            }
            Button("Cancel", role: .cancel) { deletingGroup = nil }
        } message: {
            Text("Every source's send to it goes too, also in snapshots. Its speakers stay.")
        }
        .confirmationDialog(groupAndSpeakersTitle,
                            isPresented: Binding(get: { deletingGroupAndSpeakers != nil }, set: { if !$0 { deletingGroupAndSpeakers = nil } }),
                            titleVisibility: .visible) {
            Button("Delete group and speakers", role: .destructive) {
                if let g = deletingGroupAndSpeakers {
                    let speakers = model.state?.speakersDeletedWith(g) ?? g.speakers
                    model.apply(.removeGroup(id: g.id))
                    model.deleteSpeakers(speakers)
                    multiple = []
                    if selection == .speakerGroup(g.id) { selection = nil }
                    if case .speaker(let id) = selection, speakers.contains(id) { selection = nil }
                }
                deletingGroupAndSpeakers = nil
            }
            Button("Cancel", role: .cancel) { deletingGroupAndSpeakers = nil }
        } message: {
            Text(groupAndSpeakersMessage)
        }
    }

    /// "Delete group and its 6 speakers…", counting a layout's LFE.
    private static func deleteWithSpeakersTitle(_ g: SpeakerGroup, _ state: ShowState) -> String {
        let n = state.speakersDeletedWith(g).count
        return "Delete group and its \(n) speaker\(n == 1 ? "" : "s")…"
    }

    private var groupAndSpeakersTitle: String {
        guard let g = deletingGroupAndSpeakers else { return "Delete the group and its speakers?" }
        let n = model.state?.speakersDeletedWith(g).count ?? g.speakers.count
        let lfe = n - g.speakers.count
        return "Delete \(g.name) and its \(n) speaker\(n == 1 ? "" : "s")\(lfe > 0 ? " (with its LFE)" : "")?"
    }

    /// Says which of the group's speakers also play in other groups (they leave those too).
    private var groupAndSpeakersMessage: String {
        var text = "Every source's send to the group goes too, also in snapshots. The speakers stop playing at once, and their system layer (delay, EQ, trim) goes with them."
        if let g = deletingGroupAndSpeakers, let state = model.state {
            let others = state.show.groups.filter { $0.id != g.id && !Set($0.speakers).isDisjoint(with: g.speakers) }.map(\.name)
            let lfe = !Set(state.system.lfeSpeakers).isDisjoint(with: g.speakers)
            let also = others + (lfe ? ["the LFE group"] : [])
            if !also.isEmpty { text += " Some of them are also in \(also.joined(separator: ", ")) and leave it too." }
        }
        return text
    }

    /// The list's selection: one row is `selection` (what the inspector shows); with more, `multiple`.
    private var listSelection: Binding<Set<Selection>> {
        Binding(
            get: { multiple.count > 1 ? multiple : (selection.map { [$0] } ?? []) },
            set: { new in
                if new.count > 1 {
                    multiple = new
                    selection = nil
                } else {
                    multiple = []
                    selection = new.first
                }
            }
        )
    }

    private func isRightOfPair(_ id: UUID, _ state: ShowState) -> Bool {
        if let m = state.stem(of: id), m.index > 0, let first = m.group.sources.first, state.source(first) != nil { return true }
        return state.show.sourceGroups.contains { $0.stereo && $0.sources.count >= 2 && $0.sources[1] == id && state.source($0.sources[0]) != nil }
    }

    /// A source's row in the list: a stereo pair's or a multichannel source's on its first channel.
    private func sourceRow(_ s: Source, _ state: ShowState) -> SourceRow {
        let owner: PositionOwner = model.status?.owner(of: s.id) ?? .cues
        var pair: (group: SourceGroup, right: Source)? = nil
        if let p = model.stereoPair(of: s.id) { pair = (group: p.group, right: p.right) }
        return SourceRow(source: s, owner: owner, meters: meters, pair: pair, stem: stemRow(s.id, state))
    }

    /// For a multichannel source's row (on its first channel): its group and every channel.
    private func stemRow(_ id: UUID, _ state: ShowState) -> (group: SourceGroup, stem: Stem, channels: [Source])? {
        guard let m = state.stem(of: id), m.index == 0 else { return nil }
        return (m.group, m.stem, m.group.sources.compactMap { state.source($0) })
    }

    /// The selected sources, in the show's order.
    private func selectedSources(_ state: ShowState) -> [Source] {
        let rows: Set<Selection> = multiple.count > 1 ? multiple : (selection.map { [$0] } ?? [])
        return state.show.sources.filter { rows.contains(.source($0.id)) }
    }

    /// The selected speakers, by number.
    private func selectedSpeakers(_ state: ShowState) -> [Speaker] {
        let rows: Set<Selection> = multiple.count > 1 ? multiple : (selection.map { [$0] } ?? [])
        return state.system.speakers.filter { rows.contains(.speaker($0.id)) }.sorted { $0.number < $1.number }
    }

    /// A speaker's right-click menu: output group membership, for the whole selection if it is in it.
    @ViewBuilder
    private func speakerMenu(_ s: Speaker, _ state: ShowState) -> some View {
        let selected = selectedSpeakers(state)
        let targets = selected.count > 1 && selected.contains(where: { $0.id == s.id }) ? selected : [s]
        let ids = targets.map(\.id)
        Menu(targets.count > 1 ? "Output groups (\(targets.count) speakers)" : "Output groups") {
            ForEach(state.show.groups) { g in
                let all = ids.allSatisfy { g.speakers.contains($0) }
                Button { model.setSpeakers(ids, of: g, !all) } label: {
                    if all { Label("\(g.name) (\(g.renderer.title))", systemImage: "checkmark") } else { Text("\(g.name) (\(g.renderer.title))") }
                }
            }
            if !state.show.groups.isEmpty { Divider() }
            Button("New group with \(targets.count > 1 ? "them" : "it")") {
                multiple = []
                if let id = model.addSpeakerGroup(with: ids) { selection = .speakerGroup(id) }
            }
        }
        Divider()
        Button(targets.count > 1 ? "Delete \(targets.count) speakers…" : "Delete speaker…", role: .destructive) {
            deletingSpeakers = targets
        }
    }

    /// What a right-click on a source acts on: the whole selection if the source is in it, else just it.
    private func targets(for s: Source, _ state: ShowState) -> [Source] {
        let selected = selectedSources(state)
        return selected.count > 1 && selected.contains(where: { $0.id == s.id }) ? selected : [s]
    }

    /// The list's buttons on top, then the column titles, each over its column.
    @ViewBuilder
    private func listHeader(_ state: ShowState) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Spacer()
                switch tab {
                case .cues:
                    Button { if let id = model.addCue(for: selectedSnapshot(state) ?? state.show.snapshots.last) { selection = .cue(id) } } label: {
                        Image(systemName: "plus")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("Add a cue at the end for the selected (or last) snapshot")
                case .snapshots:
                    Toggle(isOn: $snapshotsSafe) {
                        Label("Safe", systemImage: snapshotsSafe ? "lock.fill" : "lock.open")
                    }
                    .toggleStyle(.button)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .foregroundStyle(snapshotsSafe ? Color.orange : Color.secondary)
                    .help(snapshotsSafe ? "Safe: snapshots can't be updated (overwritten). Click to allow Update."
                                        : "Click to make snapshots safe, so Update can't overwrite them")
                    Button { if let id = model.storeSnapshot() { selection = .snapshot(id) } } label: {
                        Label("Store", systemImage: "plus")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("Store every source as a new snapshot")
                case .sources:
                    Button { if let id = model.addSource() { selection = .source(id) } } label: {
                        Label("Add", systemImage: "plus")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .keyboardShortcut("n", modifiers: [.command, .shift])
                    .help("Add a source on the next free Feral input (⇧⌘N)")
                    Button {
                        if let id = model.addStereoSource(), let left = model.state?.sourceGroup(id)?.sources.first { selection = .source(left) }
                    } label: {
                        Label("Stereo", systemImage: "square.split.2x1")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .keyboardShortcut("n", modifiers: [.command, .option])
                    .help("Add a stereo source: left and right on two free Feral inputs, paired, 30° apart (⌥⌘N)")
                    Menu {
                        StemMenuItems { stem in if let id = model.addStem(stem) { selection = .source(id) } }
                    } label: {
                        Label("Multichannel", systemImage: "circle.grid.cross")
                    }
                    .menuStyle(.button)
                    .buttonStyle(.bordered)
                    .fixedSize()
                    .controlSize(.small)
                    .help("Add a multichannel source (a 5.1 or 7.1.4 bed, or an ambisonic stem) on consecutive free Feral inputs, one source per channel, handled as one")
                    Button {
                        let members = selectedSources(state).map(\.id)
                        multiple = []
                        if let id = model.addSourceGroup(with: members) { selection = .sourceGroup(id) }
                    } label: {
                        Label("Group", systemImage: "square.stack.3d.up")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .keyboardShortcut("g", modifiers: [.command, .shift])
                    .help("Make a source group with the selected sources in it (⌘-click to select several), then tick more in the inspector (⇧⌘G)")
                case .speakers:
                    Button { if let id = model.addSpeaker() { selection = .speaker(id) } } label: {
                        Label("Add", systemImage: "plus")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("Add a speaker on the next free Feral output; set its position in the inspector and tick its output groups")
                    Button { addingLayout = true } label: {
                        Label("Layout", systemImage: "hifispeaker.2")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("Add a whole layout from a preset (Dolby Atmos 7.1.4, 5.1, Auro-3D, 22.2, rings, domes, a line), round the listener on free outputs, with an output group")
                    Button {
                        let members = selectedSpeakers(state).map(\.id)
                        multiple = []
                        if let id = model.addSpeakerGroup(with: members) { selection = .speakerGroup(id) }
                    } label: {
                        Label("Group", systemImage: "square.stack.3d.up")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help("Make an output group with the selected speakers in it (⌘-click to select several), then pick its algorithm and tick more speakers in the inspector")
                case .rooms:
                    Button { if let id = model.addRoom() { selection = .room(id) } } label: {
                        Label("Add", systemImage: "plus")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .disabled(state.show.rooms.count >= Room.maxRooms)
                    .help("Add a reverb room (up to \(Room.maxRooms)); then pick it in each source's Reverb section")
                }
            }
            .font(.caption.bold())
            Divider()
            HStack(spacing: 6) {
                switch tab {
                case .cues:
                    Text("").frame(width: 14)
                    Text("Cue").frame(width: 44, alignment: .trailing)
                    Text("Name")
                    Spacer()
                    Text("Fade")
                case .snapshots:
                    Text("Snapshot")
                    Spacer()
                case .sources:
                    Text("Source")
                    Spacer()
                    Text("Input level")
                case .speakers:
                    Text("Speaker")
                    Spacer()
                    Text("Output level")
                case .rooms:
                    Text("Room")
                    Spacer()
                    Text("Decay")
                }
            }
            .font(.caption.bold())
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 4)
    }

    /// A source's right-click menu.
    @ViewBuilder
    private func sourceMenu(_ s: Source, _ state: ShowState) -> some View {
        let targets = targets(for: s, state)
        let ids = targets.map(\.id)
        let many = targets.count > 1
        if !many {
            Button("Duplicate") { if let id = model.addSource(like: s) { selection = .source(id) } }
        }
        Button(many ? "Snap \(targets.count) sources to nearest speakers" : "Snap to nearest speaker") { model.snapToNearestSpeakers(ids) }
        Menu(many ? "Groups (\(targets.count) sources)" : "Groups") {
            // Stereo pairs and multichannel sources keep their channels; they are changed from their inspector.
            ForEach(state.show.sourceGroups.filter { !$0.isMultichannel }) { g in
                let all = ids.allSatisfy { g.sources.contains($0) }
                Button { model.setMembers(ids, of: g, !all) } label: {
                    if all { Label(g.label, systemImage: "checkmark") } else { Text(g.label) }
                }
            }
            if state.show.sourceGroups.contains(where: { !$0.isMultichannel }) { Divider() }
            Button(many ? "New group with these \(targets.count) sources" : "New group with this source") {
                multiple = []
                if let id = model.addSourceGroup(with: ids) { selection = .sourceGroup(id) }
            }
        }
        Divider()
        if many {
            Button("Delete \(targets.count) sources…", role: .destructive) { deletingMany = targets }
        } else {
            Button("Delete…", role: .destructive) { deleting = s }
        }
    }

    private func selectedSnapshot(_ state: ShowState) -> Snapshot? {
        if case .snapshot(let id) = selection { return state.snapshot(id) }
        if case .cue(let id) = selection, let snap = state.cue(id)?.snapshot { return state.snapshot(snap) }
        return nil
    }
}

func groupOf(_ state: ShowState) -> [UUID: SpeakerGroup] {
    var map: [UUID: SpeakerGroup] = [:]
    for g in state.show.groups { for s in g.speakers where map[s] == nil { map[s] = g } }
    return map
}

/// The big GO button with the cue playing now and the next one.
struct GoPanel: View {
    @ObservedObject var model: EngineModel

    var body: some View {
        let state = model.state
        let current = model.status?.currentCue.flatMap { state?.cue($0) }
        let next = model.status?.nextCue.flatMap { state?.cue($0) }
        let fading = model.status?.fading.count ?? 0
        VStack(alignment: .leading, spacing: 8) {
            cueLine("NOW", current, color: .green)
            cueLine("NEXT", next, color: .accentColor)
            HStack(spacing: 8) {
                Button { model.go() } label: {
                    Text("GO").font(.title.bold()).frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(next == nil)
                .help("Run the next cue (⌘↩)")
                Button { model.send(.stopFades) } label: {
                    Label("Stop", systemImage: "stop.fill").frame(minHeight: 44)
                }
                .buttonStyle(.bordered)
                .keyboardShortcut(".", modifiers: .command)
                .help("Stop every running fade where it is (⌘.)")
            }
            HStack(spacing: 6) {
                if fading > 0 {
                    ProgressView().controlSize(.mini)
                    Text("Fading \(fading) source(s)")
                } else {
                    Text("No fades running")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(12)
    }

    private func cueLine(_ title: String, _ cue: Cue?, color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title).font(.caption2.bold()).foregroundStyle(color).frame(width: 34, alignment: .leading)
            Text(cue?.number ?? "–").font(.title3.monospacedDigit().bold()).frame(minWidth: 36, alignment: .leading)
            Text(cue?.name ?? (cue == nil ? "none" : "")).font(.title3).lineLimit(1)
            Spacer(minLength: 0)
        }
    }
}

struct CueRow: View {
    let cue: Cue
    let state: ShowState
    let status: EngineStatus?

    var body: some View {
        let isCurrent = status?.currentCue == cue.id
        let isNext = status?.nextCue == cue.id
        let snapshot = cue.snapshot.flatMap { state.snapshot($0) }
        HStack(spacing: 6) {
            Image(systemName: isCurrent ? "play.fill" : "arrow.right")
                .foregroundStyle(isCurrent ? Color.green : Color.accentColor)
                .font(.caption)
                .opacity(isCurrent || isNext ? 1 : 0)
                .frame(width: 14)
            Text(cue.number).font(.body.monospacedDigit().bold()).frame(width: 44, alignment: .trailing)
            VStack(alignment: .leading, spacing: 1) {
                Text(cue.name ?? snapshot?.name ?? "Cue \(cue.number)").fontWeight(isCurrent ? .semibold : .regular).lineLimit(1)
                Text(snapshot.map { "snapshot \($0.label)" } ?? "marker (no snapshot)")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            if cue.reclaim { Image(systemName: "arrow.uturn.backward").font(.caption).help("Takes sources back from QLab or tracking") }
            if let f = cue.fadeSeconds ?? snapshot?.fadeSeconds {
                Text(f > 0 ? "\(f.short) s" : "cut").font(.callout.monospacedDigit()).foregroundStyle(.secondary)
            }
            if cue.autoFollow { Image(systemName: "arrow.turn.down.right").font(.caption).help("Auto-follow") }
        }
        .padding(.vertical, 2)
        .listRowBackground(isCurrent ? Color.green.opacity(0.18) : nil)
    }
}

struct SnapshotRow: View {
    let snapshot: Snapshot
    /// Safe mode: Update is greyed out, so the snapshot can't be overwritten.
    let safe: Bool
    let recall: () -> Void
    let update: () -> Void

    var body: some View {
        HStack(spacing: 6) {
            Text("\(snapshot.number)").font(.body.monospacedDigit().bold()).frame(width: 30, alignment: .trailing)
            VStack(alignment: .leading, spacing: 1) {
                Text(snapshot.name).lineLimit(1)
                Text("\(snapshot.sources.count) source(s) · \(snapshot.fadeSeconds.short) s \(curveName(snapshot.curve).lowercased())")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            Button("Update", action: update).buttonStyle(.borderless).font(.caption)
                .disabled(safe)
                .help(safe ? "Safe mode is on: turn it off (lock at the top of the list) to update" : "Store the sources again, keeping this snapshot's scope")
            Button("Recall", action: recall).buttonStyle(.borderless).font(.caption)
        }
        .padding(.vertical, 2)
    }
}

struct SourceRow: View {
    /// "1–6" for a run of inputs, else "1,3,5".
    static func inputList(_ inputs: [Int]) -> String {
        guard let first = inputs.first, let last = inputs.last else { return "" }
        let run = inputs.count > 1 && zip(inputs, inputs.dropFirst()).allSatisfy { $1 == $0 + 1 }
        return run ? "\(first)–\(last)" : inputs.map(String.init).joined(separator: ",")
    }

    let source: Source
    let owner: PositionOwner
    @ObservedObject var meters: MeterStore
    /// For a stereo pair's row: the pair and its right side.
    var pair: (group: SourceGroup, right: Source)? = nil
    /// For a multichannel source's row: its group, format and channels.
    var stem: (group: SourceGroup, stem: Stem, channels: [Source])? = nil

    var body: some View {
        HStack(spacing: 8) {
            ZStack {
                Circle().fill(source.mute ? Color.clear : source.color)
                Circle().stroke(source.color, lineWidth: 1.5)
                Text("\(source.number)").font(.system(size: 9, weight: .bold)).foregroundStyle(source.mute ? source.color : Color.white)
            }
            .frame(width: 20, height: 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(stem?.group.name ?? pair?.group.name ?? source.name ?? "Source \(source.number)").lineLimit(1)
                HStack(spacing: 4) {
                    if let stem {
                        Text("\(stem.stem.shortTitle) · in \(Self.inputList(stem.channels.map(\.input)))")
                    } else if let pair {
                        Text("stereo · in \(source.input)·\(pair.right.input)")
                        if !pair.group.linked { Text("· unpaired") }
                    } else {
                        Text("in \(source.input)")
                    }
                    if source.mute { Text("· muted") }
                    if owner != .cues { Text("· \(owner == .osc ? "OSC" : owner.label)").foregroundStyle(.orange) }
                }
                .font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            if let stem {
                // One thin bar per channel.
                VStack(spacing: 1) {
                    ForEach(stem.channels.prefix(16)) { c in
                        MeterBar(channel: meters.input(c.input), vertical: false, clear: { meters.clearClip(input: c.input) })
                            .frame(width: 70, height: max(1, min(4, 16 / CGFloat(max(stem.channels.count, 1)))))
                    }
                }
            } else if let pair {
                VStack(spacing: 2) {
                    MeterBar(channel: meters.input(source.input), vertical: false, clear: { meters.clearClip(input: source.input) }).frame(width: 70, height: 4)
                    MeterBar(channel: meters.input(pair.right.input), vertical: false, clear: { meters.clearClip(input: pair.right.input) }).frame(width: 70, height: 4)
                }
            } else {
                MeterBar(channel: meters.input(source.input), vertical: false, clear: { meters.clearClip(input: source.input) }).frame(width: 70, height: 7)
            }
        }
        .padding(.vertical, 1)
    }
}

struct SourceGroupRow: View {
    let group: SourceGroup
    let state: ShowState

    var body: some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 4).fill(group.mute ? Color.clear : group.color)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(group.color, lineWidth: 1.5))
                .overlay(Text("\(group.number)").font(.system(size: 9, weight: .bold)).foregroundStyle(group.mute ? group.color : Color.white))
                .frame(width: 20, height: 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(group.name).lineLimit(1)
                Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            Text(String(format: "%+.1f dB", group.gainDB)).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
        }
        .padding(.vertical, 1)
    }

    private var detail: String {
        let n = group.sources.filter { state.source($0) != nil }.count
        var parts = [group.stereo ? "stereo" : "\(n) source\(n == 1 ? "" : "s")"]
        if group.mute { parts.append("muted") }
        if group.stereo { parts.append(group.linked ? "paired" : "unpaired") } else if group.linked { parts.append("move together") }
        return parts.joined(separator: " · ")
    }
}

struct SpeakerRow: View {
    let speaker: Speaker
    let group: SpeakerGroup?
    let lfe: Bool
    @ObservedObject var meters: MeterStore

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "diamond.fill").foregroundStyle(group?.color ?? .gray).font(.caption).opacity(speaker.mute ? 0.3 : 1)
            Text("\(speaker.number)").font(.body.monospacedDigit().bold()).frame(width: 26, alignment: .trailing)
            VStack(alignment: .leading, spacing: 1) {
                Text(speaker.name ?? "Speaker \(speaker.number)").lineLimit(1)
                Text("out \(speaker.output)" + (group.map { " · \($0.name)" } ?? "") + (lfe ? " · LFE" : "")
                     + (speaker.mute ? " · muted" : ""))
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            if group == nil && !lfe {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    .help("In no output group: it plays nothing. Tick a group in its inspector, or right-click > Output groups.")
            }
            Spacer(minLength: 4)
            MeterBar(channel: meters.output(speaker.output), vertical: false, clear: { meters.clearClip(output: speaker.output) }).frame(width: 70, height: 7)
        }
        .padding(.vertical, 1)
    }
}

/// The engine's audio, OSC and MIDI at a glance, at the bottom of the sidebar.
struct EngineStatusBar: View {
    @ObservedObject var model: EngineModel
    @ObservedObject var meters: MeterStore

    var body: some View {
        let s = model.status
        VStack(alignment: .leading, spacing: 3) {
            EngineServiceRow(service: model.service, local: EngineService.isLocal(model.host))
            row(model.connected ? (s?.audio.hasPrefix("running") == true ? Color.green : Color.orange) : Color.red,
                "Audio", model.connected ? (s?.audio ?? "…") : "engine not connected (\(model.address))")
            row(s?.oscPort != nil ? Color.green : Color.secondary, "OSC", s.map { $0.osc.isEmpty ? "off" : $0.osc } ?? "–")
            row(s?.midi.isEmpty == false && s?.midi != "off" ? Color.green : Color.secondary, "MIDI", s.map { $0.midi.isEmpty ? "off" : $0.midi } ?? "–")
            if meters.live {
                row(meters.load > 0.8 ? Color.red : (meters.load > 0.5 ? Color.orange : Color.green), "Load",
                    String(format: "%.0f %% of a buffer at most", meters.load * 100))
            }
        }
        .font(.caption)
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ color: Color, _ title: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(title).bold().frame(width: 38, alignment: .leading)
            Text(text).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle).help(text)
        }
    }
}
#endif
