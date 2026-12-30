import FeralScene
import Foundation

// feral-cli audience: the audience areas Robin Plus groups time their speakers from.
//   audience                                  list them
//   audience add X0 X1 Y0 Y1 [ear=H] [back=H] [name=NAME]   a rectangle (ear height H, rising to back=H at y1)
//   audience remove N | clear

func printAudience(_ state: ShowState) {
    if state.system.audience.isEmpty { print("no audience areas (Robin Plus groups play as Delay)") }
    for (i, a) in state.system.audience.enumerated() {
        let corners = a.corners.map { String(format: "[%.1f, %.1f, %.1f]", $0.x, $0.y, $0.z) }.joined(separator: " ")
        print("\(i + 1)  \(pad(a.name, 14)) \(String(format: "%6.0f m²", a.area))  \(a.seats().count) seats  \(corners)")
    }
    let robin = state.show.groups.filter { $0.renderer == .robinPlus }.map(\.name)
    print(robin.isEmpty ? "no Robin Plus groups yet (set a group's algorithm to Robin Plus in the app)"
          : "Robin Plus groups: \(robin.joined(separator: ", "))")
}

#if canImport(Network)
func runAudienceCommand(_ args: [String]) {
    let session = EngineSession(host: host, port: enginePort())
    let state = session.connect()
    defer { session.close() }
    func apply(_ areas: [AudienceArea]) {
        let c = Command.setAudience(areas: areas)
        session.send(.apply(command: c), until: { e in
            if case .applied(_, let origin, let command) = e { return origin == "feral-cli" && command == c }
            return false
        })
    }
    var areas = state.system.audience
    switch args.first ?? "list" {
    case "list":
        printAudience(state)
        return
    case "add":
        let numbers = args.dropFirst().prefix(4).compactMap(Double.init)
        guard numbers.count == 4 else { fail("audience add X0 X1 Y0 Y1 [ear=H] [back=H] [name=NAME] (metres)") }
        var ear = 1.2, back: Double?, name = "Audience \(areas.count + 1)"
        for word in args.dropFirst(5) {
            let parts = word.split(separator: "=", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { fail("audience add: unknown '\(word)'") }
            switch parts[0] {
            case "ear": guard let v = Double(parts[1]) else { fail("ear= is metres") }; ear = v
            case "back": guard let v = Double(parts[1]) else { fail("back= is metres") }; back = v
            case "name": name = parts[1]
            default: fail("audience add: unknown '\(word)'")
            }
        }
        var a = AudienceArea.rectangle(name: name, x0: numbers[0], x1: numbers[1], y0: numbers[2], y1: numbers[3], earHeight: ear)
        if let back { a.corners[2].z = back; a.corners[3].z = back }
        areas.append(a)
    case "remove":
        guard args.count == 2, let n = Int(args[1]), (1...areas.count).contains(n) else { fail("audience remove N (as audience lists them)") }
        areas.remove(at: n - 1)
    case "clear":
        areas = []
    case let other:
        fail("audience \(other)? Try audience, audience add, audience remove N or audience clear")
    }
    apply(areas)
    var after = state
    after.system.audience = areas
    printAudience(after)
    print("save the show with feral-cli save")
}
#else
func runAudienceCommand(_ args: [String]) { fail("talking to the engine needs macOS") }
#endif
