import Foundation

// Speaker layouts from design software: the EASE loudspeaker file (.xld, AFMG format 4.1) that
// L-Acoustics Soundvision (Export > EASE) and d&b ArrayCalc (File > Export > EASE > Coordinates of
// all sources) both write. Plain text, one block per loudspeaker:
//
//   "FileType","Loudspeakers"
//   "Format",4.1
//   "LengthUnit","m"
//   "Label","01_Main L_GSL8"
//   "Position",-10,0,14                  x, y, z in metres
//   "Ver/Hor/Rot",-14.7,0,0              aiming in degrees (not used by Feral's renderers)
//   "Speaker","GSL Line array"           the cabinet model
//   "Delay/Align",5,900                  delay in ms plus alignment in µs
//
// The files put the audience towards -y with z up (a d&b export's mains at y 0 aim at delays at
// y -45 and main L sits at -x, house left). Feral puts the audience towards +y, so an import turns the
// layout 180° by default; the sheet shows the result on the plan before anything is added.

/// One loudspeaker from a file.
public struct ImportedSpeaker: Equatable {
    public var label: String
    public var position: Position
    /// Vertical (up positive), horizontal and rotation aiming in degrees, as the file has them.
    public var aim: [Double]
    public var model: String
    /// The file's delay plus alignment, in ms.
    public var delayMS: Double

    public init(label: String, position: Position, aim: [Double] = [0, 0, 0], model: String = "", delayMS: Double = 0) {
        self.label = label; self.position = position; self.aim = aim; self.model = model; self.delayMS = delayMS
    }

    /// The label without its box number: "A1_07" → "A1", "OH 3 X12_1 (T2.1)" → "OH 3 X12".
    public var stem: String {
        var l = label.trimmingCharacters(in: .whitespaces)
        if l.hasSuffix(")"), let open = l.lastIndex(of: "(") { l = String(l[..<open]).trimmingCharacters(in: .whitespaces) }
        let digits = l.reversed().prefix(while: \.isNumber).count
        guard digits > 0, digits < l.count else { return l }
        let head = l.dropLast(digits)
        guard let sep = head.last, "_- .".contains(sep) else { return l }
        return String(head.dropLast()).trimmingCharacters(in: .whitespaces)
    }

    /// A subwoofer by its label or model: "SUB" anywhere (d&b's B22-SUB, KSL-SUB, SL-SUB…) or an
    /// L-Acoustics sub model (KS28, KS21, SB28, SB18, SB15m, SB10i, SB6i).
    public var looksLikeSub: Bool {
        let text = (label + " " + model).lowercased()
        if text.contains("sub") { return true }
        return text.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).contains { w in
            (w.hasPrefix("ks2") || w.hasPrefix("sb")) && w.dropFirst(2).first?.isNumber == true
        }
    }
}

/// A parsed EASE loudspeaker file.
public struct LayoutFile: Equatable {
    public var speakers: [ImportedSpeaker]

    public init(speakers: [ImportedSpeaker]) { self.speakers = speakers }

    public init(data: Data) throws {
        guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
            throw ConfigError("the file is not text")
        }
        try self.init(text: text)
    }

    /// Reads an EASE .xld (format 4.1). Unknown keywords are skipped.
    public init(text: String) throws {
        var speakers: [ImportedSpeaker] = []
        var fileType: String?
        var unit = 1.0
        var lineNumber = 0
        func number(_ s: String, _ what: String) throws -> Double {
            guard let v = Double(s), v.isFinite else { throw ConfigError("line \(lineNumber): \(what) '\(s)' is not a number") }
            return v
        }
        // "\r\n" is one Character in Swift, so normalise line ends before splitting.
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        for raw in lines.split(separator: "\n", omittingEmptySubsequences: false) {
            lineNumber += 1
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix(";") { continue }
            let items = Self.items(line)
            guard let key = items.first?.lowercased() else { continue }
            let values = Array(items.dropFirst())
            switch key {
            case "filetype":
                fileType = values.first
            case "lengthunit":
                switch values.first?.lowercased() {
                case "m", nil: unit = 1
                case "ft", "feet": unit = 0.3048
                case "cm": unit = 0.01
                case "mm": unit = 0.001
                case let u?: throw ConfigError("line \(lineNumber): length unit '\(u)' is not metres or feet")
                }
            case "label":
                speakers.append(ImportedSpeaker(label: values.first ?? "", position: Position(0, 0, 0)))
            case "position", "ver/hor/rot", "speaker", "delay/align":
                guard !speakers.isEmpty else { throw ConfigError("line \(lineNumber): \(items[0]) before the first Label") }
                let i = speakers.count - 1
                switch key {
                case "position":
                    guard values.count >= 3 else { throw ConfigError("line \(lineNumber): a position needs x, y and z") }
                    let p = try values.prefix(3).map { try number($0, "position") * unit }
                    guard p.allSatisfy({ abs($0) < 100_000 }) else { throw ConfigError("line \(lineNumber): the position is out of range") }
                    speakers[i].position = Position(p[0], p[1], p[2])
                case "ver/hor/rot":
                    speakers[i].aim = try values.prefix(3).map { try number($0, "an angle") }
                case "speaker":
                    speakers[i].model = values.first ?? ""
                default:
                    let d = try values.prefix(2).map { try number($0, "a delay") }
                    speakers[i].delayMS = (d.first ?? 0) + (d.count > 1 ? d[1] / 1000 : 0)
                }
            default:
                continue
            }
        }
        guard fileType?.lowercased() == "loudspeakers" else {
            throw ConfigError("not an EASE loudspeaker file (.xld): it has no \"FileType\",\"Loudspeakers\" line")
        }
        guard !speakers.isEmpty else { throw ConfigError("the file has no loudspeakers") }
        self.speakers = speakers
    }

    /// A line's comma-separated items, quotes removed (commas inside quotes kept).
    static func items(_ line: String) -> [String] {
        var out: [String] = [], cur = "", quoted = false
        for ch in line {
            if ch == "\"" { quoted.toggle() } else if ch == "," && !quoted {
                out.append(cur.trimmingCharacters(in: .whitespaces)); cur = ""
            } else { cur.append(ch) }
        }
        out.append(cur.trimmingCharacters(in: .whitespaces))
        return out
    }
}

/// How to bring a file's speakers in.
public struct LayoutImportRequest: Equatable {
    /// Turn about the file's origin, degrees anticlockwise on the plan, before the move. 180 by default:
    /// the files put the audience towards -y, Feral towards +y.
    public var turnDegrees: Double
    /// Swap left and right (x becomes -x) before the turn.
    public var mirror: Bool
    /// Added after the turn, in Feral's frame (metres): where the file's origin lands.
    public var offset: Position
    /// Merge cabinets with the same label stem ("A1" of "A1_07") and model, each closer than this
    /// (metres) to another, into one speaker at their centre: for files that list every box of a line
    /// array. 0: one speaker per cabinet; a large distance: one speaker per label stem.
    public var mergeWithin: Double
    /// The file's speakers (by index) to leave out.
    public var skip: Set<Int>
    /// Take the file's delay and alignment as each speaker's alignment delay.
    public var useDelays: Bool
    /// Subwoofers (by label or model) go to the LFE group instead of the new output group.
    public var subsToLFE: Bool
    public var firstOutput: Int?
    public var makeGroup: Bool
    /// The output group's algorithm (Delay by default: real venue positions).
    public var renderer: Renderer
    public var groupName: String?

    public init(turnDegrees: Double = 180, mirror: Bool = false, offset: Position = Position(0, 0, 0), mergeWithin: Double = 0,
                skip: Set<Int> = [], useDelays: Bool = false, subsToLFE: Bool = true, firstOutput: Int? = nil,
                makeGroup: Bool = true, renderer: Renderer = .delay, groupName: String? = nil) {
        self.turnDegrees = turnDegrees; self.mirror = mirror; self.offset = offset; self.mergeWithin = mergeWithin
        self.skip = skip; self.useDelays = useDelays; self.subsToLFE = subsToLFE; self.firstOutput = firstOutput
        self.makeGroup = makeGroup; self.renderer = renderer; self.groupName = groupName
    }

    /// A file position in Feral's frame.
    public func place(_ p: Position) -> Position {
        let m = mirror ? Position(-p.x, p.y, p.z) : p
        let t = m.turned(by: turnDegrees, around: Position(0, 0, 0))
        let p = Position(t.x + offset.x, t.y + offset.y, t.z + offset.z).tidy
        return Position(p.x + 0, p.y + 0, p.z + 0)  // no -0
    }

    /// The move that puts the middle of the chosen speakers (in plan) on `point`, keeping heights.
    public func offset(centring file: LayoutFile, on point: Position) -> Position {
        var r = self
        r.offset = Position(0, 0, 0)
        let ps = file.speakers.indices.filter { !skip.contains($0) }.map { r.place(file.speakers[$0].position) }
        guard !ps.isEmpty else { return offset }
        let xs = ps.map(\.x), ys = ps.map(\.y)
        let mid = Position((xs.min()! + xs.max()!) / 2, (ys.min()! + ys.max()!) / 2, 0)
        return Position(point.x - mid.x, point.y - mid.y, offset.z).tidy
    }
}

/// One speaker to add and the file speakers it stands for.
public struct ImportedPlacement: Equatable {
    public var speaker: Speaker
    public var from: [Int]
    public var lfe: Bool
}

extension ShowState {
    /// The speakers a file adds: placed in Feral's frame on free outputs, numbered after the last
    /// speaker, with an output group (subs to the LFE group).
    public func importLayout(_ file: LayoutFile, _ request: LayoutImportRequest, outputs: Int,
                             name: String = "Imported") throws -> (plan: LayoutPlan, placements: [ImportedPlacement]) {
        guard request.turnDegrees.isFinite, request.offset.x.isFinite, request.offset.y.isFinite, request.offset.z.isFinite,
              request.mergeWithin.isFinite, request.mergeWithin >= 0, request.mergeWithin <= 1000 else {
            throw ConfigError("the turn, move and merge distance must be numbers (merge up to 1000 m)")
        }
        let chosen = file.speakers.indices.filter { !request.skip.contains($0) }
        guard !chosen.isEmpty else { throw ConfigError("no speakers chosen") }

        // Clusters: same label stem and model, each box within mergeWithin of another in it.
        var clusters: [[Int]] = []
        if request.mergeWithin > 0 {
            var left = chosen
            while let seed = left.first {
                left.removeFirst()
                var cluster = [seed], k = 0
                let s = file.speakers[seed]
                while k < cluster.count {
                    let p = file.speakers[cluster[k]].position
                    let near = left.filter { j in
                        let o = file.speakers[j]
                        guard o.model == s.model, o.stem == s.stem, o.looksLikeSub == s.looksLikeSub else { return false }
                        let dx = o.position.x - p.x, dy = o.position.y - p.y, dz = o.position.z - p.z
                        return (dx * dx + dy * dy + dz * dz).squareRoot() <= request.mergeWithin
                    }
                    cluster += near
                    left.removeAll { near.contains($0) }
                    k += 1
                }
                clusters.append(cluster.sorted())
            }
        } else {
            clusters = chosen.map { [$0] }
        }

        let first = try freeOutputRun(clusters.count, first: request.firstOutput, outputs: outputs)
        var number = (system.speakers.map(\.number).max() ?? 0) + 1
        var placements: [ImportedPlacement] = []
        for (k, cluster) in clusters.enumerated() {
            let members = cluster.map { file.speakers[$0] }
            let n = Double(members.count)
            let mid = Position(members.map(\.position.x).reduce(0, +) / n, members.map(\.position.y).reduce(0, +) / n,
                               members.map(\.position.z).reduce(0, +) / n)
            var label = members.count == 1 ? members[0].label : members[0].stem
            if label.isEmpty { label = members[0].label }
            if members.count > 1 { label += " (\(members.count))" }
            let model = members[0].model.trimmingCharacters(in: .whitespaces)
            let delay = request.useDelays ? (members.map(\.delayMS).reduce(0, +) / n * 1000).rounded() / 1000 : 0
            let speaker = Speaker(number: number, name: label.isEmpty ? nil : label, output: first + k,
                                  position: request.place(mid), type: model.isEmpty ? nil : model, delayMS: max(0, delay))
            placements.append(ImportedPlacement(speaker: speaker, from: cluster, lfe: request.subsToLFE && members[0].looksLikeSub))
            number += 1
        }

        let members = placements.filter { !$0.lfe }.map(\.speaker.id)
        var group: SpeakerGroup?
        if request.makeGroup && !members.isEmpty {
            let wanted = (request.groupName?.trimmingCharacters(in: .whitespaces)).flatMap { $0.isEmpty ? nil : $0 } ?? name
            group = SpeakerGroup(number: nextGroupNumber, name: uniqueGroupName(wanted), renderer: request.renderer, speakers: members)
        }
        let lfe = placements.filter(\.lfe).map(\.speaker.id)
        let plan = LayoutPlan(speakers: placements.map(\.speaker), group: group,
                              lfeSpeakers: lfe.isEmpty ? nil : system.lfeSpeakers + lfe)
        return (plan, placements)
    }
}
