#if canImport(SwiftUI) && os(macOS)
import FeralControl
import FeralScene
import SwiftUI

extension Room {
    var color: Color { Color(hex: colour) ?? Color.pick(number + 3) }
}

/// A room in the sidebar's Rooms list.
struct RoomRow: View {
    let room: Room
    let state: ShowState

    var body: some View {
        let users = state.show.sources.filter { $0.reverb?.room == room.id }.count
        HStack(spacing: 8) {
            Image(systemName: "building.columns").foregroundStyle(room.color)
            Text(room.label).lineLimit(1)
            if room.mute { Text("muted").font(.caption).foregroundStyle(.orange) }
            Spacer()
            Text(String(format: "%.1f s", room.decayS)).monospacedDigit().foregroundStyle(.secondary)
            Text("\(users) src").font(.caption).foregroundStyle(.secondary).frame(width: 44, alignment: .trailing)
        }
    }
}

/// A source's room, its send to the room's tail and its early reflections.
struct ReverbSection: View {
    @ObservedObject var model: EngineModel
    let state: ShowState
    let source: Source
    /// More sources a change also goes to (a multiple selection); `source` is the one shown.
    var also: [UUID] = []

    var body: some View {
        let r = source.reverb ?? .off
        Section {
            Picker("Room", selection: Binding(get: { r.room }, set: { room in set { $0.room = room } })) {
                Text("None").tag(UUID?.none)
                ForEach(state.show.rooms) { room in Text(room.label).tag(UUID?.some(room.id)) }
            }
            if r.room != nil {
                LabeledContent("Reverb send") {
                    // In a multiple selection every source's send moves by the same amount.
                    LevelSlider(value: r.sendDB, range: -40...10, step: 0.5, unit: "dB") { v in
                        let d = v - r.sendDB
                        set { $0.sendDB = min(max($0.sendDB + d, -40), 10) }
                    }
                }
                .help("The source's send to the room's tail. Distance modelling lowers it half as much as the direct sound, so a farther source sounds wetter.")
                Toggle("Early reflections", isOn: Binding(get: { r.early }, set: { on in set { $0.early = on } }))
                    .help("The room's walls reflecting this source: 16 reflections that move with it, panned over the room's speakers")
                if r.early {
                    LabeledContent("Reflections") {
                        LevelSlider(value: r.earlyDB, range: -40...10, step: 0.5, unit: "dB") { v in
                            let d = v - r.earlyDB
                            set { $0.earlyDB = min(max($0.earlyDB + d, -40), 10) }
                        }
                    }
                }
            }
        } header: {
            Text("Reverb")
        } footer: {
            if state.show.rooms.isEmpty {
                Text("Add a room in the sidebar's Rooms list first.")
            } else if !also.isEmpty {
                Text("Shows \(source.label)'s reverb. The levels move every selected source by the same amount; the room and the reflections switch set them all.")
            } else if state.stereoPartner(of: source.id) != nil {
                Text("A stereo pair's two sides share their reverb settings.")
            } else if let m = state.stem(of: source.id) {
                Text(m.stem.isAmbisonic ? "Every channel shares these settings; only W feeds the room, with no early reflections."
                     : "Every channel but the LFE shares these reverb settings.")
            }
        }
    }

    private func set(_ change: (inout SourceReverb) -> Void) {
        // Each source keeps its other reverb settings; only the one changed is set on all.
        model.updateEach([source.id] + also) { s in
            var r = s.reverb ?? SourceReverb(room: nil)
            change(&r)
            return SourceValues(reverb: r)
        }
    }
}

/// A room: its size, decay, levels, walls and speakers.
/// A room's late layer: level with distance (Close / Far), onset, filters and shaping.
private struct LateSection: View {
    let room: Room
    let state: ShowState
    let set: ((inout LateSettings) -> Void) -> Void

    var body: some View {
        let late = room.late
        let micFed = state.show.sources.contains { $0.roomMic && $0.reverb?.room == room.id }
        Section {
            Toggle("Close / Far", isOn: Binding(get: { late.distance }, set: { on in set { $0.distance = on } }))
                .help("Off: the tail drops by half the source's distance modelling. On: the tail follows this room's curve from Close (a source at the listener) to Far.")
            if late.distance {
                LabeledContent("Close") {
                    LevelSlider(value: late.closeDB, range: -40...12, step: 0.5, unit: "dB") { v in set { $0.closeDB = v } }
                }
                LabeledContent("Far") {
                    LevelSlider(value: late.farDB, range: -40...12, step: 0.5, unit: "dB") { v in set { $0.farDB = v } }
                }
                LabeledContent("Far distance") {
                    HStack {
                        Toggle("Auto", isOn: Binding(get: { late.farM == nil }, set: { on in
                            set { $0.farM = on ? nil : state.lateFar(room) }
                        }))
                        if let f = late.farM {
                            NumberField(title: "m", value: f) { v in set { $0.farM = min(max(v, 1), 500) } }.labelsHidden().frame(width: 60)
                        } else {
                            Text(String(format: "%.1f m", state.lateFar(room))).foregroundStyle(.secondary)
                        }
                    }
                }
                .help("Where Far is reached (100 %). Auto: the room's farthest speaker from the listener.")
                LabeledContent("Linearity") {
                    LevelSlider(value: late.linearity, range: 0...1, step: 0.01, unit: "", format: { String(format: "%.2f", $0) }) { v in
                        set { $0.linearity = v }
                    }
                }
                .help("The curve from Close to Far: 0.5 is straight (in dB), lower changes most near the listener, higher most far away")
                Toggle("Fade-in", isOn: Binding(get: { late.fadeIn }, set: { on in set { $0.fadeIn = on } }))
                    .help("Dry at the listener: the tail fades in up to a quarter of the far distance, then follows the curve")
            }
            LabeledContent("Onset") {
                HStack {
                    Toggle("Auto", isOn: Binding(get: { late.onsetAuto }, set: { on in set { $0.onsetAuto = on } }))
                    if late.onsetAuto {
                        Text(String(format: "%.0f ms", late.onset(meanFreeTime: room.meanFreeTime))).foregroundStyle(.secondary)
                    } else {
                        LevelSlider(value: late.onsetMS, range: 0...400, step: 1, unit: "ms") { v in set { $0.onsetMS = v } }
                    }
                }
            }
            .help("How long the tail takes to build up after its pre-delay (0: at once). Auto follows the room's size. Room mics' lines are not affected.")
            LabeledContent("High-pass") {
                LevelSlider(value: late.hpfHz, range: 0...500, step: 5, unit: "", format: { $0 == 0 ? "off" : String(format: "%.0f Hz", $0) }) { v in
                    set { $0.hpfHz = v }
                }
            }
            .help("Takes the lows out of the tail, room mics' lines included (useful when the hall already has too much low end)")
            LabeledContent("Low-pass") {
                LevelSlider(value: late.lpfHz == 0 ? 20000 : late.lpfHz, range: 1000...20000, step: 100, unit: "",
                            format: { $0 >= 20000 ? "off" : String(format: "%.0f Hz", $0) }) { v in set { $0.lpfHz = v >= 20000 ? 0 : v } }
            }
            .help("Takes the highs out of the tail, room mics' lines included")
            LabeledContent("Gain shaping") {
                LevelSlider(value: late.gainShape, range: -1...1, step: 0.01, unit: "", format: { String(format: "%+.2f", $0) }) { v in
                    set { $0.gainShape = v }
                }
            }
            .help("Above 0 the tail gathers round the source's direction (at 1: 12 dB up towards it, 12 dB down opposite); below 0 it moves away from the source, which helps intelligibility")
            .disabled(micFed)
            LabeledContent("Delay shaping") {
                LevelSlider(value: late.delayShape, range: -1...1, step: 0.01, unit: "", format: { String(format: "%+.2f", $0) }) { v in
                    set { $0.delayShape = v }
                }
            }
            .help("Above 0 the tail arrives later away from the source (at 1: up to 3 times the room's pre-delay plus its mean free time, opposite it); below 0 later towards it")
            .disabled(micFed)
        } header: {
            Text("Late")
        } footer: {
            Text(micFed ? "Room mics feed this room, so it runs as one unitary room: shaping is off while they do. Close / Far and Onset still apply to the ordinary sources, the filters to everything."
                        : "For the ordinary sources' tail; the filters also shape room mics' lines.")
        }
    }
}

struct RoomInspector: View {
    @ObservedObject var model: EngineModel
    let state: ShowState
    let room: Room
    @Binding var selection: Selection?
    @State private var name = ""
    @State private var deleting = false

    var body: some View {
        Form {
            Section {
                TextField("Name", text: $name).onSubmit { set { $0.name = name.isEmpty ? "Room \(room.number)" : name } }
                Toggle("Mute", isOn: Binding(get: { room.mute }, set: { m in set { $0.mute = m } }))
                Menu("Preset") {
                    ForEach(Room.Preset.allCases, id: \.self) { p in
                        Button(p.title) { model.apply(.setRoom(room: room.with(p))) }
                    }
                }
                .help("Sets the size, decay, walls and pre-delay to a typical room; levels and speakers stay")
            } header: {
                HStack(spacing: 8) {
                    Image(systemName: "building.columns").foregroundStyle(room.color)
                    Text("Room \(room.number)").font(.headline)
                    Text(room.name).foregroundStyle(.secondary)
                }
            }
            Section {
                ForEach(Room.Perceptual.allCases, id: \.self) { p in
                    LabeledContent(p.title) {
                        LevelSlider(value: room.perceptual(p), range: 0...100, step: 1, unit: "",
                                    format: { String(format: "%.0f", $0) }) { v in set { $0 = $0.with(p, v) } }
                    }
                    .help(perceptualHelp(p))
                }
            } header: {
                Text("How it sounds")
            } footer: {
                Text("Each moves the settings below it: size the room's dimensions, reverberance the decay, heaviness the lows, liveness the highs and the walls, presence the reflections' level, envelopment the tail's level.")
            }
            Section("Levels") {
                LabeledContent("Tail") {
                    LevelSlider(value: room.levelDB, range: -40...10, step: 0.5, unit: "dB") { v in set { $0.levelDB = v } }
                }
                LabeledContent("Reflections") {
                    LevelSlider(value: room.earlyDB, range: -40...10, step: 0.5, unit: "dB") { v in set { $0.earlyDB = v } }
                }
            }
            Section {
                LabeledContent("Decay") {
                    HStack {
                        LevelSlider(value: min(room.decayS, 12), range: 0.1...12, step: 0.1, unit: "s") { v in set { $0.decayS = v } }
                        NumberField(title: "s", value: room.decayS) { v in set { $0.decayS = min(max(v, 0.1), 30) } }
                            .labelsHidden()
                            .frame(width: 50)
                    }
                }
                .help("RT60 in the mids: the time the tail takes to fall by 60 dB (0.1 to 30 s; the slider goes to 12, type more)")
                LabeledContent("Lows") {
                    LevelSlider(value: room.lowDecay, range: 0.25...3, step: 0.05, unit: "",
                                format: { String(format: "%.2f× (%.1f s)", $0, $0 * room.decayS) }) { v in set { $0.lowDecay = v } }
                }
                .help("The decay below 177 Hz, as a multiple of the mid decay: above 1 is warmer")
                LabeledContent("Highs") {
                    LevelSlider(value: room.highDecay, range: 0.1...2, step: 0.05, unit: "",
                                format: { String(format: "%.2f× (%.1f s)", $0, $0 * room.decayS) }) { v in set { $0.highDecay = v } }
                }
                .help("The decay above 5.7 kHz, as a multiple of the mid decay: below 1 is darker, as real rooms are")
                LabeledContent("Pre-delay") {
                    LevelSlider(value: room.predelayMS, range: 0...200, step: 1, unit: "ms") { v in set { $0.predelayMS = v } }
                }
                .help("Extra time before the tail starts (the early reflections are not delayed)")
                LabeledContent("Diffusion") {
                    LevelSlider(value: room.diffusion, range: 0...1, step: 0.05, unit: "", format: { String(format: "%.0f %%", $0 * 100) }) { v in
                        set { $0.diffusion = v }
                    }
                }
                .help("How smeared the tail starts: low keeps the first echoes distinct, high makes it dense at once")
                LabeledContent("Modulation") {
                    LevelSlider(value: room.modulation, range: 0...1, step: 0.05, unit: "", format: { String(format: "%.0f %%", $0 * 100) }) { v in
                        set { $0.modulation = v }
                    }
                }
                .help("How much the tail's delay lines wander: smooths its colour; 0 can sound metallic")
            } header: {
                Text("Tail")
            }
            LateSection(room: room, state: state) { change in set { change(&$0.late) } }
            ClusterSection(room: room) { change in set(change) }
            TrimsSection(state: state, room: room) { change in set(change) }
            Section {
                LabeledContent("Width (m)") { NumberField(title: "m", value: room.width) { v in set { $0.width = v } }.labelsHidden() }
                LabeledContent("Depth (m)") { NumberField(title: "m", value: room.depth) { v in set { $0.depth = v } }.labelsHidden() }
                LabeledContent("Height (m)") { NumberField(title: "m", value: room.height) { v in set { $0.height = v } }.labelsHidden() }
                LabeledContent("Walls") {
                    LevelSlider(value: room.absorption, range: 0...1, step: 0.05, unit: "", format: wallLabel) { v in
                        set { $0.absorption = v }
                    }
                }
                .help("How much the walls absorb: hard walls give loud, bright reflections; soft ones quiet, dull ones")
                Toggle("Centred on the listener", isOn: Binding(get: { room.centre == nil }, set: { on in
                    set { $0.centre = on ? nil : Position(state.system.listener.position.x, state.system.listener.position.y, 0) }
                }))
                if let c = room.centre {
                    LabeledContent("Floor centre x") { NumberField(title: "m", value: c.x) { v in set { $0.centre?.x = v } }.labelsHidden() }
                    LabeledContent("Floor centre y") { NumberField(title: "m", value: c.y) { v in set { $0.centre?.y = v } }.labelsHidden() }
                    LabeledContent("Floor height") { NumberField(title: "m", value: c.z) { v in set { $0.centre?.z = v } }.labelsHidden() }
                }
            } header: {
                Text("Room (early reflections)")
            } footer: {
                Text("The box the reflections bounce in. Its size also sets the tail's density.")
            }
            Section {
                Toggle("Use speaker subset", isOn: Binding(get: { room.useSpeakerSubset }, set: { on in
                    set {
                        $0.useSpeakerSubset = on
                        // Start the subset from every speaker it plays on now.
                        if on && $0.speakers.isEmpty {
                            $0.speakers = state.system.speakers.filter { !state.system.lfeSpeakers.contains($0.id) }.map(\.id)
                        }
                    }
                }))
                if room.useSpeakerSubset {
                    ForEach(state.system.speakers.sorted { $0.number < $1.number }) { s in
                        Toggle(s.label, isOn: Binding(get: { room.speakers.contains(s.id) }, set: { on in
                            set { r in
                                if on { if !r.speakers.contains(s.id) { r.speakers.append(s.id) } } else { r.speakers.removeAll { $0 == s.id } }
                            }
                        }))
                    }
                }
            } header: {
                Text("Speakers")
            } footer: {
                Text(room.useSpeakerSubset ? "The tail and reflections play only on the ticked speakers."
                                           : "The tail and reflections play on every speaker but the LFE ones.")
            }
            Section {
                let users = state.show.sources.filter { $0.reverb?.room == room.id }
                Text(users.isEmpty ? "No source plays into it yet (pick the room in a source's Reverb section)."
                                   : users.map(\.label).joined(separator: ", "))
                    .foregroundStyle(.secondary)
                HStack {
                    Button("Every source into it") {
                        let updates = state.show.sources.map { s -> SourceUpdate in
                            var r = s.reverb ?? SourceReverb(room: room.id)
                            r.room = room.id
                            return SourceUpdate(id: s.id, values: SourceValues(reverb: r))
                        }
                        model.apply(.updateSources(updates: updates))
                    }
                    Spacer()
                    Button("Delete room…", role: .destructive) { deleting = true }
                }
            } header: {
                Text("Sources")
            }
        }
        .formStyle(.grouped)
        .onAppear { name = room.name }
        .onChange(of: room.id) { _ in name = room.name }
        .onChange(of: room.name) { n in name = n }
        .confirmationDialog("Delete \(room.label)?", isPresented: $deleting, titleVisibility: .visible) {
            Button("Delete room", role: .destructive) {
                model.apply(.removeRoom(id: room.id))
                selection = nil
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Its sources play into no room, also in snapshots.")
        }
    }

    private func perceptualHelp(_ p: Room.Perceptual) -> String {
        switch p {
        case .size: return "How big the room sounds: its volume from 30 m³ to 300 000 m³, keeping its proportions"
        case .reverberance: return "How long it rings: the mid decay from 0.2 to 12 s"
        case .heaviness: return "How warm or boomy the tail is: the low decay from 0.5× to 2.5× the mids"
        case .liveness: return "How bright and hard the room is: the high decay from 0.15× to 1.2× the mids, and harder walls"
        case .presence: return "How present the room is around the sources: the early reflections' level from -24 to +6 dB"
        case .envelopment: return "How much the tail surrounds you: its level from -30 to +6 dB"
        }
    }

    private func wallLabel(_ v: Double) -> String {
        let percent = String(format: "%.0f %%", v * 100)
        if v < 0.2 { return "hard, " + percent }
        return v < 0.5 ? percent : "soft, " + percent
    }

    private func set(_ change: (inout Room) -> Void) {
        var r = room
        change(&r)
        if r != room { model.apply(.setRoom(room: r)) }
    }
}
#endif
