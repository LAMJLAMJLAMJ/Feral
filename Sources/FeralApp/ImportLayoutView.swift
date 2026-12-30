#if canImport(SwiftUI) && os(macOS)
import AppKit
import FeralScene
import SwiftUI

/// Speakers > Layout > From a file: the speakers of an EASE loudspeaker file (.xld) from L-Acoustics
/// Soundvision or d&b ArrayCalc, turned into Feral's frame, on free outputs, with an output group.
struct ImportLayoutView: View {
    @ObservedObject var model: EngineModel
    let added: (Selection) -> Void
    let close: () -> Void

    @State private var file: LayoutFile?
    @State private var fileName = ""
    @State private var readError: String?
    @AppStorage("importTurn") private var turn = 180.0
    @AppStorage("importMirror") private var mirror = false
    @State private var moveX = 0.0
    @State private var moveY = 0.0
    @State private var moveZ = 0.0
    @AppStorage("importMerge") private var merge = 0.0
    @State private var leftOut: Set<String> = []
    @AppStorage("importDelays") private var useDelays = false
    @AppStorage("importSubsToLFE") private var subsToLFE = true
    @State private var firstOutput = ""
    @State private var makeGroup = true
    @State private var groupName = ""
    @State private var renderer: Renderer = .delay

    /// The file's label stems ("A1", "OH 3 X12") in file order, with their speakers.
    private var stems: [(stem: String, indices: [Int], models: String)] {
        guard let file else { return [] }
        var order: [String] = [], members: [String: [Int]] = [:]
        for (i, s) in file.speakers.enumerated() {
            if members[s.stem] == nil { order.append(s.stem) }
            members[s.stem, default: []].append(i)
        }
        return order.map { stem in
            let idx = members[stem]!
            let models = Set(idx.map { file.speakers[$0].model }).sorted().joined(separator: ", ")
            return (stem, idx, models)
        }
    }

    private var request: LayoutImportRequest {
        let skip = Set(stems.filter { leftOut.contains($0.stem) }.flatMap(\.indices))
        return LayoutImportRequest(turnDegrees: turn, mirror: mirror, offset: Position(moveX, moveY, moveZ), mergeWithin: max(0, merge),
                                   skip: skip, useDelays: useDelays, subsToLFE: subsToLFE,
                                   firstOutput: Int(firstOutput.trimmingCharacters(in: .whitespaces)),
                                   makeGroup: makeGroup, renderer: renderer, groupName: groupName)
    }

    private var result: Result<LayoutPlan, Error>? {
        guard let state = model.state, let file else { return nil }
        return Result(catching: { try state.importLayout(file, request, outputs: model.feralOutputs, name: fileName).plan })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button("Choose File…") { choose() }
                if let file {
                    Text("\(fileName): \(file.speakers.count) loudspeakers").lineLimit(1)
                } else {
                    Text("An EASE file (.xld): Soundvision Export > EASE, or ArrayCalc File > Export > EASE > Coordinates of all sources")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            if let readError { Text(readError).foregroundStyle(.red) }

            if file != nil {
                HStack(alignment: .top, spacing: 12) {
                    Form {
                        Picker("Turn", selection: $turn) {
                            Text("180° (audience towards −y in the file)").tag(180.0)
                            Text("None").tag(0.0)
                            Text("90° anticlockwise").tag(90.0)
                            Text("90° clockwise").tag(-90.0)
                        }
                        .help("EASE files from Soundvision and ArrayCalc put the audience towards −y; Feral puts it towards +y (down the plan), so 180° is usually right. Check the plan on the right.")
                        Toggle("Mirror left and right", isOn: $mirror)
                        HStack {
                            metres("Move x", $moveX)
                            metres("y", $moveY)
                            metres("z", $moveZ)
                        }
                        .help("Where the file's origin lands in Feral (metres, after the turn). Feral's origin is stage centre on the stage floor.")
                        Button("Centre on the listener") {
                            guard let file, let l = model.state?.system.listener.position else { return }
                            var r = request
                            r.offset = Position(0, 0, moveZ)
                            let o = r.offset(centring: file, on: l)
                            moveX = o.x; moveY = o.y
                        }
                        TextField("Merge boxes closer than (m)", value: $merge, format: .number.precision(.fractionLength(0...2)))
                            .help("0: one Feral speaker per cabinet. Above 0: boxes with the same label (A1 of A1_07) and model, each this close to another, become one speaker at their centre, for files that list every box of an array.")
                        Toggle("Subs to the LFE group", isOn: $subsToLFE)
                            .help("Speakers with SUB in the label or model, or a KS28, KS21 or SB model, go to the LFE group instead of the new output group.")
                        Toggle("Take the file's delays as alignment delays", isOn: $useDelays)
                        TextField("First output", text: $firstOutput, prompt: Text("next free outputs"))
                        Toggle("Make an output group for them", isOn: $makeGroup)
                        if makeGroup {
                            TextField("Group name", text: $groupName, prompt: Text(fileName))
                            Picker("Algorithm", selection: $renderer) {
                                ForEach(Renderer.allCases, id: \.self) { Text($0.title).tag($0) }
                            }
                        }
                    }
                    .formStyle(.grouped)
                    .frame(width: 400)

                    VStack(alignment: .leading, spacing: 6) {
                        plan.frame(height: 220)
                        Text("Speakers in the file").font(.caption.bold())
                        List(stems, id: \.stem) { s in
                            Toggle(isOn: Binding(get: { !leftOut.contains(s.stem) },
                                                 set: { if $0 { leftOut.remove(s.stem) } else { leftOut.insert(s.stem) } })) {
                                Text("\(s.stem)  ·  \(s.indices.count) × \(s.models)").lineLimit(1)
                            }
                        }
                        .frame(minHeight: 120)
                    }
                }
                preview.frame(minHeight: 140, maxHeight: 220)
            }

            HStack {
                Text("Aiming angles in the file are not used. Nothing already in the show changes.")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Cancel", role: .cancel) { close() }
                    .keyboardShortcut(.cancelAction)
                Button(addTitle) { add() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canAdd)
            }
        }
    }

    private var canAdd: Bool { if case .success = result { return true } else { return false } }

    private var addTitle: String {
        if case .success(let p) = result { return "Add \(p.speakers.count) speakers" }
        return "Add"
    }

    /// The plan as Feral draws it (stage at the top, x to the right): speakers there now in grey,
    /// new ones in the accent colour (subs orange), the listener as a cross.
    private var plan: some View {
        Canvas { ctx, size in
            guard let state = model.state else { return }
            var planned: LayoutPlan?
            if case .success(let p) = result { planned = p }
            let new: [Speaker] = planned?.speakers ?? []
            let lfe = Set<UUID>(planned?.lfeSpeakers ?? [])
            let old = state.system.speakers
            let listener = state.system.listener.position
            let all = old.map(\.position) + new.map(\.position) + [listener, Position(0, 0, 0)]
            let xs = all.map(\.x), ys = all.map(\.y)
            let minX = xs.min()!, maxX = xs.max()!, minY = ys.min()!, maxY = ys.max()!
            let span = max(maxX - minX, maxY - minY, 1)
            let scale = (min(size.width, size.height) - 16) / span
            let ox = (size.width - (maxX - minX) * scale) / 2, oy = (size.height - (maxY - minY) * scale) / 2
            func pt(_ p: Position) -> CGPoint { CGPoint(x: ox + (p.x - minX) * scale, y: oy + (p.y - minY) * scale) }
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.black.opacity(0.06)))
            // Stage centre (Feral's origin).
            let o = pt(Position(0, 0, 0))
            ctx.stroke(Path(CGRect(x: o.x - 4, y: o.y - 4, width: 8, height: 8)), with: .color(.secondary))
            for s in old {
                let c = pt(s.position)
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 2.5, y: c.y - 2.5, width: 5, height: 5)), with: .color(.gray))
            }
            for s in new {
                let c = pt(s.position)
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 3, y: c.y - 3, width: 6, height: 6)),
                         with: .color(lfe.contains(s.id) ? .orange : .accentColor))
            }
            let l = pt(listener)
            var cross = Path()
            cross.move(to: CGPoint(x: l.x - 6, y: l.y)); cross.addLine(to: CGPoint(x: l.x + 6, y: l.y))
            cross.move(to: CGPoint(x: l.x, y: l.y - 6)); cross.addLine(to: CGPoint(x: l.x, y: l.y + 6))
            ctx.stroke(cross, with: .color(.primary), lineWidth: 1.5)
            ctx.draw(Text("stage ↑  (□ = stage centre, + = listener)").font(.caption2), at: CGPoint(x: 6, y: 4), anchor: .topLeading)
        }
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    @ViewBuilder
    private var preview: some View {
        switch result {
        case .success(let p):
            if let state = model.state {
                Table(p.speakers) {
                    TableColumn("Speaker") { s in Text(s.label + (p.lfeSpeakers?.contains(s.id) == true ? " (LFE)" : "")) }
                    TableColumn("Type") { s in Text(s.type ?? "") }
                    TableColumn("Output") { s in Text("\(s.output)").monospacedDigit() }.width(50)
                    TableColumn("Azimuth") { s in Text(String(format: "%.1f°", state.polar(of: s.position).azimuth)).monospacedDigit() }.width(64)
                    TableColumn("Distance") { s in Text(String(format: "%.2f m", state.polar(of: s.position).distance)).monospacedDigit() }.width(68)
                    TableColumn("x, y, z (m)") { s in
                        Text(String(format: "%.2f, %.2f, %.2f", s.position.x, s.position.y, s.position.z)).monospacedDigit()
                    }
                    TableColumn("Delay") { s in Text(String(format: "%.2f ms", s.delayMS)).monospacedDigit() }.width(64)
                }
            }
        case .failure(let error):
            Text("\(String(describing: error))").foregroundStyle(.red).frame(maxWidth: .infinity, alignment: .leading)
        case nil:
            Text(model.state == nil ? "Waiting for the engine" : "").foregroundStyle(.secondary)
        }
    }

    private func metres(_ title: String, _ value: Binding<Double>) -> some View {
        TextField(title, value: value, format: .number.precision(.fractionLength(0...2)))
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.message = "Choose an EASE loudspeaker file (.xld) from Soundvision or ArrayCalc"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            file = try LayoutFile(data: try Data(contentsOf: url))
            fileName = url.deletingPathExtension().lastPathComponent
            readError = nil
            leftOut = []
            moveX = 0; moveY = 0; moveZ = 0
        } catch {
            file = nil
            readError = "\(url.lastPathComponent): \(error)"
        }
    }

    private func add() {
        guard case .success(let p) = result else { return }
        for c in p.commands { model.apply(c) }
        if let g = p.group { added(.speakerGroup(g.id)) } else if let s = p.speakers.first { added(.speaker(s.id)) }
        close()
    }
}
#endif
