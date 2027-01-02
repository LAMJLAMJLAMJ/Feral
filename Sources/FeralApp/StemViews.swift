#if canImport(SwiftUI) && os(macOS)
import FeralScene
import SwiftUI

/// The formats a new multichannel source can take, by family, then ambisonics.
struct StemMenuItems: View {
    let add: (Stem) -> Void

    var body: some View {
        ForEach(LayoutFamily.allCases.filter { f in Stem.beds.contains { $0.family == f } }, id: \.self) { family in
            Section(family.rawValue) {
                ForEach(Stem.beds.filter { $0.family == family }) { layout in
                    Button("\(layout.name) (\(Stem(format: layout.id).channelCount) ch)") { add(Stem(format: layout.id)) }
                }
            }
        }
        Section("Ambisonics (AmbiX)") {
            ForEach(1...Ambisonics.maxOrder, id: \.self) { order in
                Button("\(Stem(format: Stem.ambisonicFormat, order: order).title) (\(Ambisonics.channels(order: order)) ch)") {
                    add(Stem(format: Stem.ambisonicFormat, order: order))
                }
            }
        }
    }
}

/// A slider with a box to type the value in (sent on Return or when the box loses focus). Typed
/// values are kept to the range (or up to `typedMax`, past the slider's end).
private struct Typed: View {
    let value: Double
    let range: ClosedRange<Double>
    let step: Double
    let unit: String
    var typedMax: Double? = nil
    let set: (Double) -> Void

    var body: some View {
        HStack {
            LevelSlider(value: value, range: range, step: step, unit: unit, set: set)
            NumberField(title: unit, value: (value * 10).rounded() / 10) { v in
                set(min(max(v, range.lowerBound), typedMax ?? range.upperBound))
            }
            .labelsHidden()
            .frame(width: 60)
        }
    }
}

/// A multichannel source's own controls: its format and channel order, where it points as a whole,
/// and which channel the rest of the inspector edits.
struct StemSection: View {
    @ObservedObject var model: EngineModel
    let state: ShowState
    let group: SourceGroup
    let stem: Stem
    /// The channel the inspector shows.
    let current: UUID
    @Binding var selection: Selection?
    @State private var name = ""

    var body: some View {
        let front = state.stemFront(group) ?? Polar(azimuth: 0, elevation: 0, distance: 5)
        let channels = group.sources.compactMap { state.source($0) }
        Section {
            TextField("Name", text: $name)
                .onSubmit { model.renameStem(group, name.isEmpty ? "\(stem.shortTitle) \(group.number)" : name) }
                .onAppear { name = group.name }
                .onChange(of: group.name) { _, n in name = n }
            LabeledContent("Format") { Text("\(stem.title), \(stem.channelCount) channels").foregroundStyle(.secondary) }
            if stem.isAmbisonic {
                Picker("Channels", selection: Binding(get: { stem.normalisation }, set: { var s = stem; s.normalisation = $0; model.setStem(group, s) })) {
                    ForEach(AmbisonicNormalisation.allCases.filter { $0 != .fuma || stem.order == 1 }, id: \.self) { Text($0.title).tag($0) }
                }
                .help("How the recording's channels are ordered and scaled: AmbiX (IEM, SPARTA, Reaper) unless the file says otherwise")
            } else {
                Picker("Channel order", selection: Binding(get: { stem.channelOrder }, set: { var s = stem; s.channelOrder = $0; model.setStem(group, s) })) {
                    ForEach(StemChannelOrder.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .help("Which channel arrives on which input: SMPTE is the WAV and Dolby order; Film is Pro Tools' default")
                Toggle("Move together", isOn: Binding(get: { group.linked }, set: { var g = group; g.linked = $0; model.setSourceGroup(g) }))
                    .help("Dragging one channel on the plan moves the others with it. Turn off to place a channel on its own.")
            }
            LabeledContent(stem.isAmbisonic ? "Turn (yaw)" : "Azimuth") {
                Typed(value: front.azimuth, range: -180...180, step: 1, unit: "°") { model.placeStem(group, azimuth: $0) }
            }
            .help(stem.isAmbisonic ? "Turns the sound field: where its front points, positive to the listener's left. Same as dragging its dot round the listener."
                  : "Where the bed's front (its centre channel) points, positive to the listener's left")
            LabeledContent(stem.isAmbisonic ? "Tilt (pitch)" : "Elevation") {
                Typed(value: front.elevation, range: -90...90, step: 1, unit: "°") { model.placeStem(group, elevation: $0) }
            }
            .help(stem.isAmbisonic ? "Tips the sound field's front up or down" : "Raises every channel by the same angle")
            if stem.isAmbisonic {
                LabeledContent("Roll") {
                    Typed(value: stem.roll, range: -180...180, step: 1, unit: "°") { v in var s = stem; s.roll = v; model.setStem(group, s) }
                }
                .help("Rolls the sound field round its front axis")
                Toggle("Dual band", isOn: Binding(get: { stem.dualBand }, set: { var s = stem; s.dualBand = $0; model.setStem(group, s) }))
                    .help("On: plain decoding below the crossover and max-rE above it, at the same level. Off: max-rE at every frequency.")
                if stem.dualBand {
                    LabeledContent("Crossover") {
                        Typed(value: stem.crossoverHz, range: Stem.crossoverRange, step: 10, unit: "Hz") { v in
                            var s = stem; s.crossoverHz = v; model.setStem(group, s)
                        }
                    }
                    .help("Where the decoder changes from plain to max-rE weights: lower for a big rig or a wide listening area, higher for a small one")
                }
            }
            LabeledContent("Distance") {
                Typed(value: front.distance, range: 0.5...max(50, (front.distance * 1.5).rounded()), step: 0.1, unit: "m", typedMax: 1000) {
                    model.placeStem(group, distance: $0)
                }
            }
            .help(stem.isAmbisonic ? "How far from the listener the virtual speakers it is decoded over sit (it matters to Delay and DBAP groups)"
                  : "Every channel's distance from the bed's centre (the listener until you move the bed)")
            if !stem.isAmbisonic {
                LabeledContent("Spread") {
                    Typed(value: stem.spreadPercent, range: 0...200, step: 5, unit: "%") { v in var s = stem; s.spreadPercent = v; model.setStem(group, s) }
                }
                .help("100 % puts each channel at its format's angle; less pulls them towards the front, more pushes them round")
                Button("Put the channels back at their angles") { model.placeStem(group) }
                    .help("Places every channel at its format's angle again, keeping where the bed points and how far it is")
            }
            Picker("Editing", selection: Binding(get: { current }, set: { selection = .source($0) })) {
                ForEach(Array(channels.enumerated()), id: \.element.id) { i, c in
                    Text("\(i < stem.slots.count ? stem.slots[i].name : "?") (in \(c.input))").tag(c.id)
                }
            }
            .help("Which channel the input and position fields below edit; level and processing are always every channel's")
        } header: {
            Text(stem.isAmbisonic ? "Ambisonic source" : "Multichannel source")
        } footer: {
            Text(footer).font(.caption).foregroundStyle(.secondary)
        }
    }

    private var footer: String {
        if stem.isAmbisonic {
            return "Decoded over \(Ambisonics.virtualSpeakers) virtual speakers round the listener, which play through this source's speaker groups. "
                + "Its dot on the plan is W, the field's handle: drag it round the listener (or move it from a cue, Motion or OSC) to turn the field. "
                + "Level, trim, delay, gate, EQ and compressor are every channel's; only W feeds the reverb."
        }
        return "Level, trim, delay, gate, EQ, compressor and sends are every channel's (the LFE channel keeps its own EQ and plays only into the LFE group). "
            + "The name, Feral input and position below are this channel's."
    }
}
#endif
