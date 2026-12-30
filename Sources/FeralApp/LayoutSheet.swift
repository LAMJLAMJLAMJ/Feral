#if canImport(SwiftUI) && os(macOS)
import FeralScene
import SwiftUI

/// Speakers > Layout: adds a whole speaker layout from a preset (Dolby Atmos, ITU, Auro-3D, 22.2,
/// rings and domes, a line), placed round the listener on free outputs, with an output group.
struct LayoutSheet: View {
    @ObservedObject var model: EngineModel
    /// Called with the new group's id (or the first speaker's) once the layout is added.
    let added: (Selection) -> Void
    @Environment(\.dismiss) private var dismiss

    @AppStorage("layoutPreset") private var presetID = "7.1.4"
    @AppStorage("layoutBox") private var onBox = false
    @AppStorage("layoutRadius") private var radius = 6.0
    @AppStorage("layoutBoxWidth") private var boxWidth = 12.0
    @AppStorage("layoutBoxDepth") private var boxDepth = 16.0
    @AppStorage("layoutBoxHeight") private var boxHeight = 7.0
    @State private var rings = ""
    @State private var centreFront = false
    @State private var line = LineLayout()
    @State private var firstOutput = ""
    @State private var makeGroup = true
    @State private var groupName = ""
    @State private var renderer: Renderer?
    @State private var includeLFE = true
    @AppStorage("layoutFromFile") private var fromFile = false

    private var preset: LayoutPreset { LayoutPreset.named(presetID) ?? LayoutPreset.all[0] }

    private var request: LayoutRequest {
        LayoutRequest(preset: preset.id,
                      shape: onBox ? .box(width: boxWidth, depth: boxDepth, height: boxHeight) : .sphere(radius: radius),
                      firstOutput: Int(firstOutput.trimmingCharacters(in: .whitespaces)),
                      layers: rings.trimmingCharacters(in: .whitespaces).isEmpty ? nil : rings,
                      centreFront: centreFront, line: line, makeGroup: makeGroup, renderer: renderer,
                      groupName: groupName, includeLFE: includeLFE)
    }

    private var plan: Result<LayoutPlan, Error>? {
        guard let state = model.state else { return nil }
        return Result(catching: { try state.layout(request, outputs: model.feralOutputs) })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Add a speaker layout").font(.title3.bold())
                Spacer()
                Picker("", selection: $fromFile) {
                    Text("From a preset").tag(false)
                    Text("From a file (Soundvision, ArrayCalc)").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
            if fromFile {
                ImportLayoutView(model: model, added: added, close: { dismiss() })
            } else {
                presetForm
            }
        }
        .padding(20)
        .frame(width: fromFile ? 900 : 640)
    }

    private var presetForm: some View {
        VStack(alignment: .leading, spacing: 12) {
            Form {
                Picker("Layout", selection: $presetID) {
                    ForEach(LayoutFamily.allCases, id: \.self) { family in
                        Section(family.rawValue) {
                            ForEach(LayoutPreset.all.filter { $0.family == family }) { p in Text(p.name).tag(p.id) }
                        }
                    }
                }
                Text(preset.note).font(.caption).foregroundStyle(.secondary)

                if preset.isLine {
                    Stepper("Speakers: \(line.count)", value: $line.count, in: 1...128)
                    metres("Width (first to last)", $line.width)
                    metres("Distance in front of the listener", $line.distance)
                    metres("Height above the floor", $line.height)
                } else {
                    if preset.isGeometry {
                        TextField("Rings (count@elevation)", text: $rings, prompt: Text(preset.layers ?? "8@0"))
                            .help("Each ring as a speaker count, @, and its elevation in degrees, lowest first: 12@0, 8@30, 4@60, 1@90")
                        Toggle("A speaker straight ahead in each ring", isOn: $centreFront)
                            .help("Off: a pair straddles straight ahead (front-left first). On: the first speaker is straight ahead.")
                    }
                    Picker("Place them", selection: $onBox) {
                        Text("On a sphere round the listener").tag(false)
                        Text("On the walls and ceiling of a room").tag(true)
                    }
                    if onBox {
                        metres("Room width (left to right)", $boxWidth)
                        metres("Room depth (front to back)", $boxDepth)
                        metres("Ceiling height", $boxHeight)
                    } else {
                        metres("Distance from the listener", $radius)
                    }
                    if preset.slots.contains(where: \.lfe) {
                        Toggle("Add the LFE channel\(preset.slots.filter(\.lfe).count > 1 ? "s" : "") (to the LFE group)", isOn: $includeLFE)
                    }
                }

                TextField("First output", text: $firstOutput, prompt: Text("next free outputs"))
                    .help("The first speaker's Feral output; the rest follow on the next ones. Empty: the first run of free outputs that fits.")
                Toggle("Make an output group for them", isOn: $makeGroup)
                if makeGroup {
                    TextField("Group name", text: $groupName, prompt: Text(defaultGroupName))
                    Picker("Algorithm", selection: $renderer) {
                        Text("\(preset.renderer.title) (default)").tag(Renderer?.none)
                        ForEach(Renderer.allCases, id: \.self) { Text($0.title).tag(Renderer?.some($0)) }
                    }
                }
            }
            .formStyle(.grouped)

            preview
                .frame(minHeight: 160, maxHeight: 260)

            HStack {
                Text("Placed round the listener as it is now; move the listener first if the layout centres elsewhere.")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(addTitle) { add() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canAdd)
            }
        }
        .onChange(of: presetID) { _, _ in rings = ""; renderer = nil; groupName = "" }
    }

    private var defaultGroupName: String {
        preset.isGeometry || preset.isLine ? preset.name : preset.name.components(separatedBy: " ").first ?? preset.name
    }

    private var canAdd: Bool { if case .success = plan { return true } else { return false } }

    private var addTitle: String {
        if case .success(let p) = plan { return "Add \(p.speakers.count) speakers" }
        return "Add"
    }

    @ViewBuilder
    private var preview: some View {
        switch plan {
        case .success(let p):
            if let state = model.state {
                Table(p.speakers) {
                    TableColumn("Speaker") { s in Text(s.label + (p.lfeSpeakers?.contains(s.id) == true ? " (LFE)" : "")) }
                    TableColumn("Output") { s in Text("\(s.output)").monospacedDigit() }.width(50)
                    TableColumn("Azimuth") { s in Text(String(format: "%.1f°", state.polar(of: s.position).azimuth)).monospacedDigit() }.width(64)
                    TableColumn("Elevation") { s in Text(String(format: "%.1f°", state.polar(of: s.position).elevation)).monospacedDigit() }.width(64)
                    TableColumn("Distance") { s in Text(String(format: "%.2f m", state.polar(of: s.position).distance)).monospacedDigit() }.width(68)
                    TableColumn("x, y, z (m)") { s in
                        Text(String(format: "%.2f, %.2f, %.2f", s.position.x, s.position.y, s.position.z)).monospacedDigit()
                    }
                }
            }
        case .failure(let error):
            Text("\(String(describing: error))").foregroundStyle(.red).frame(maxWidth: .infinity, alignment: .leading)
        case nil:
            Text("Waiting for the engine").foregroundStyle(.secondary)
        }
    }

    private func metres(_ title: String, _ value: Binding<Double>) -> some View {
        TextField(title, value: value, format: .number.precision(.fractionLength(0...2)))
    }

    private func add() {
        guard case .success(let p) = plan else { return }
        for c in p.commands { model.apply(c) }
        if let g = p.group { added(.speakerGroup(g.id)) } else if let s = p.speakers.first { added(.speaker(s.id)) }
        dismiss()
    }
}
#endif
