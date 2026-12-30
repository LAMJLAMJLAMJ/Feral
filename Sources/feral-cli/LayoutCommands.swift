import FeralControl
import FeralScene
import Foundation

// feral-cli layout: speaker layouts from presets (Dolby Atmos, ITU, Auro-3D, 22.2, rings, domes, a line).
//
//   feral-cli layout list                              every preset
//   feral-cli layout add PRESET [radius=M | box=W,D,H] [first=OUTPUT] [rings=12@0,8@30,1@90] [centre]
//             [count=N] [width=M] [distance=M] [height=M] [group=NAME | nogroup] [renderer=vbap] [nolfe] [dry]
//                                                      add it round the listener in the running engine (dry: only print it)
//   feral-cli layout import FILE.xld [turn=DEG] [mirror] [move=X,Y,Z | centre] [merge=M] [only=TEXT,TEXT] [skip=TEXT,TEXT]
//             [delays] [nolfe] [first=OUTPUT] [group=NAME | nogroup] [renderer=delay] [dry]
//                                                      add the speakers of an EASE file from Soundvision or ArrayCalc

func printLayoutList() {
    for family in LayoutFamily.allCases {
        print("\(family.rawValue):")
        for p in LayoutPreset.all where p.family == family {
            let size = p.isGeometry ? (p.layers ?? "") : p.isLine ? "count=N" : "\(p.slots.count) speakers"
            print("  \(pad(p.id, 12)) \(pad(p.name, 30)) \(pad(size, 36)) \(p.note)")
        }
    }
    print("""

    Add one with: feral-cli layout add 7.1.4 radius=6
    or on a room's walls and ceiling: feral-cli layout add 7.1.4 box=12,18,7   (width, depth, ceiling height in metres)
    """)
}

/// A layout request from key=value words.
func parseLayoutRequest(_ words: [String]) -> (LayoutRequest, dry: Bool) {
    guard let id = words.first else { fail("layout add needs a preset; feral-cli layout list shows them") }
    guard LayoutPreset.named(id) != nil else { fail("no layout '\(id)'; feral-cli layout list shows them") }
    var r = LayoutRequest(preset: id)
    var dry = false
    func number(_ key: String, _ v: String) -> Double {
        guard let n = Double(v) else { fail("\(key)= needs a number, not '\(v)'") }
        return n
    }
    for word in words.dropFirst() {
        let kv = word.split(separator: "=", maxSplits: 1).map(String.init)
        let key = kv[0].lowercased(), v = kv.count > 1 ? kv[1] : ""
        switch key {
        case "radius": r.shape = .sphere(radius: number(key, v))
        case "box":
            let n = v.split(separator: ",").compactMap { Double($0) }
            guard n.count == 3 else { fail("box= needs width,depth,height in metres: box=12,18,7") }
            r.shape = .box(width: n[0], depth: n[1], height: n[2])
        case "first": r.firstOutput = Int(number(key, v))
        case "rings", "layers": r.layers = v
        case "centre", "center": r.centreFront = true
        case "count": r.line.count = Int(number(key, v))
        case "width": r.line.width = number(key, v)
        case "distance": r.line.distance = number(key, v)
        case "height": r.line.height = number(key, v)
        case "group": r.groupName = v
        case "nogroup": r.makeGroup = false
        case "renderer":
            guard let renderer = Renderer(rawValue: v.lowercased()) else {
                fail("renderer= is one of \(Renderer.allCases.map(\.rawValue).joined(separator: ", "))")
            }
            r.renderer = renderer
        case "nolfe": r.includeLFE = false
        case "dry": dry = true
        default: fail("layout add: unknown '\(word)'; try feral-cli help")
        }
    }
    return (r, dry)
}

/// An import request from key=value words; the file is read here.
func parseLayoutImport(_ words: [String], listener: Position) -> (LayoutFile, LayoutImportRequest, name: String, dry: Bool) {
    guard let path = words.first else { fail("layout import needs an EASE file (.xld) from Soundvision or ArrayCalc") }
    let url = URL(fileURLWithPath: (path as NSString).expandingTildeInPath)
    let file: LayoutFile
    do { file = try LayoutFile(data: try Data(contentsOf: url)) } catch { fail("\(path): \(error)") }
    var r = LayoutImportRequest()
    var dry = false, centre = false
    var only: [String] = [], skip: [String] = []
    func number(_ key: String, _ v: String) -> Double {
        guard let n = Double(v) else { fail("\(key)= needs a number, not '\(v)'") }
        return n
    }
    func list(_ v: String) -> [String] { v.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces).lowercased() } }
    for word in words.dropFirst() {
        let kv = word.split(separator: "=", maxSplits: 1).map(String.init)
        let key = kv[0].lowercased(), v = kv.count > 1 ? kv[1] : ""
        switch key {
        case "turn", "rotate": r.turnDegrees = number(key, v)
        case "mirror": r.mirror = true
        case "move", "offset":
            let n = v.split(separator: ",").compactMap { Double($0) }
            guard n.count == 3 else { fail("move= needs x,y,z in metres: move=0,4,0") }
            r.offset = Position(n[0], n[1], n[2])
        case "centre", "center": centre = true
        case "merge": r.mergeWithin = number(key, v)
        case "only": only = list(v)
        case "skip": skip = list(v)
        case "delays": r.useDelays = true
        case "nolfe": r.subsToLFE = false
        case "first": r.firstOutput = Int(number(key, v))
        case "group": r.groupName = v
        case "nogroup": r.makeGroup = false
        case "renderer":
            guard let renderer = Renderer(rawValue: v.lowercased()) else {
                fail("renderer= is one of \(Renderer.allCases.map(\.rawValue).joined(separator: ", "))")
            }
            r.renderer = renderer
        case "dry": dry = true
        default: fail("layout import: unknown '\(word)'; try feral-cli help")
        }
    }
    for (i, s) in file.speakers.enumerated() {
        let label = s.label.lowercased()
        if !only.isEmpty && !only.contains(where: label.contains) { r.skip.insert(i) }
        if skip.contains(where: label.contains) { r.skip.insert(i) }
    }
    if centre { r.offset = r.offset(centring: file, on: listener) }
    return (file, r, url.deletingPathExtension().lastPathComponent, dry)
}

func printLayoutPlan(_ plan: LayoutPlan, _ state: ShowState) {
    print("\(pad("speaker", 14)) \(pad("output", 7)) \(pad("azimuth", 8)) \(pad("elev.", 6)) \(pad("dist.", 6)) position (m)")
    for s in plan.speakers {
        let p = state.polar(of: s.position)
        let lfe = plan.lfeSpeakers?.contains(s.id) == true ? "  LFE group" : ""
        print("\(pad(s.label, 14)) \(pad(String(s.output), 7)) \(pad(String(format: "%.1f", p.azimuth), 8)) "
              + "\(pad(String(format: "%.1f", p.elevation), 6)) \(pad(String(format: "%.2f", p.distance), 6)) "
              + String(format: "[%.2f, %.2f, %.2f]", s.position.x, s.position.y, s.position.z) + lfe)
    }
    if let g = plan.group { print("output group: \(g.name) (\(g.renderer.rawValue), \(g.speakers.count) speakers)") }
}

#if canImport(Network)
func runLayoutCommand(_ args: [String]) {
    switch args.first ?? "list" {
    case "list":
        printLayoutList()
    case "add":
        let (request, dry) = parseLayoutRequest(Array(args.dropFirst()))
        let session = EngineSession(host: host, port: enginePort())
        let state = session.connect()
        defer { session.close() }
        let isPatch: (Event) -> Bool = { e in
            if case .patch = e { return true }
            return false
        }
        guard case .patch(let patch) = session.send(.getPatch, timeout: 5, until: isPatch) else { return }
        let plan: LayoutPlan
        do { plan = try state.layout(request, outputs: patch.outputs.count) } catch { fail("\(error)") }
        printLayoutPlan(plan, state)
        if dry { print("(dry: nothing added)"); return }
        for c in plan.commands {
            session.send(.apply(command: c), until: { e in
                if case .applied(_, let origin, let command) = e { return origin == "feral-cli" && command == c }
                return false
            })
        }
        print("added \(plan.speakers.count) speakers; save the show with feral-cli save")
    case "import":
        let session = EngineSession(host: host, port: enginePort())
        let state = session.connect()
        defer { session.close() }
        let (file, request, name, dry) = parseLayoutImport(Array(args.dropFirst()), listener: state.system.listener.position)
        let isPatch: (Event) -> Bool = { e in
            if case .patch = e { return true }
            return false
        }
        guard case .patch(let patch) = session.send(.getPatch, timeout: 5, until: isPatch) else { return }
        let plan: LayoutPlan
        do { plan = try state.importLayout(file, request, outputs: patch.outputs.count, name: name).plan } catch { fail("\(error)") }
        print("\(file.speakers.count) loudspeakers in the file, \(file.speakers.count - request.skip.count) chosen")
        printLayoutPlan(plan, state)
        if dry { print("(dry: nothing added)"); return }
        for c in plan.commands {
            session.send(.apply(command: c), until: { e in
                if case .applied(_, let origin, let command) = e { return origin == "feral-cli" && command == c }
                return false
            })
        }
        print("added \(plan.speakers.count) speakers; save the show with feral-cli save")
    case let other:
        fail("layout \(other)? Try layout list, layout add PRESET or layout import FILE.xld")
    }
}
#else
func runLayoutCommand(_ args: [String]) {
    if (args.first ?? "list") == "list" { printLayoutList() } else { fail("talking to the engine needs macOS") }
}
#endif
