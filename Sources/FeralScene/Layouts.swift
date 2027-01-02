import Foundation

// Loudspeaker layout presets: the standard channel layouts (ITU stereo and surround, Dolby Atmos
// x.y.z, Auro-3D, NHK 22.2) and generated geometries (rings, domes, a cube, a line across the
// stage), the way SPAT's speaker arrangement editor offers its standard arrays and "add along
// geometries". A layout is placed round the show's listener, on a sphere or on the walls and
// ceiling of a box, and added as new speakers on free Feral outputs, with an output group.
//
// Angles follow Polar (ADM-OSC): azimuth 0 ahead, positive to the listener's left; elevation 0
// level, 90 overhead. The standard angles are ITU-R BS.775 / BS.2051 and Dolby's home layout
// guidelines (mid-range values where Dolby gives a range).

/// One speaker of a layout, by its direction from the listener.
public struct LayoutSlot: Equatable {
    public var name: String
    public var azimuth: Double
    public var elevation: Double
    /// An LFE (sub) channel: it goes to the LFE group, on the floor, and not into the layout's group.
    public var lfe: Bool

    public init(_ name: String, _ azimuth: Double, _ elevation: Double = 0, lfe: Bool = false) {
        self.name = name; self.azimuth = azimuth; self.elevation = elevation; self.lfe = lfe
    }
}

public enum LayoutFamily: String, CaseIterable, Codable {
    case surround = "Stereo and surround"
    case dolby = "Dolby Atmos"
    case auro = "Auro-3D"
    case itu = "ITU / NHK"
    case geometry = "Rings and domes"
    case line = "Line"
}

/// A layout to pick from.
public struct LayoutPreset: Identifiable, Equatable {
    /// What feral-cli takes: "7.1.4", "auro-13.1", "dome".
    public var id: String
    public var family: LayoutFamily
    public var name: String
    public var note: String
    /// Fixed layouts' speakers. Geometries make theirs from `layers`.
    public var slots: [LayoutSlot]
    /// Geometries: rings as "count@elevation", comma separated, lowest first: "12@0, 8@30, 4@60, 1@90".
    public var layers: String?
    /// The renderer its group starts with.
    public var renderer: Renderer

    public var isGeometry: Bool { family == .geometry }
    public var isLine: Bool { family == .line }

    /// "7.1.4 Dolby Atmos".
    public var label: String { name }
}

extension LayoutPreset {
    // The ITU / Dolby bed channels.
    private static let L = LayoutSlot("L", 30), R = LayoutSlot("R", -30), C = LayoutSlot("C", 0)
    private static let LFE = LayoutSlot("LFE", 20, lfe: true)
    private static let Ls5 = LayoutSlot("Ls", 110), Rs5 = LayoutSlot("Rs", -110)
    private static let Lss = LayoutSlot("Lss", 90), Rss = LayoutSlot("Rss", -90)
    private static let Lrs = LayoutSlot("Lrs", 140), Rrs = LayoutSlot("Rrs", -140)
    private static let Lw = LayoutSlot("Lw", 60), Rw = LayoutSlot("Rw", -60)
    private static let Ltf = LayoutSlot("Ltf", 45, 45), Rtf = LayoutSlot("Rtf", -45, 45)
    private static let Ltm = LayoutSlot("Ltm", 90, 65), Rtm = LayoutSlot("Rtm", -90, 65)
    private static let Ltr = LayoutSlot("Ltr", 135, 45), Rtr = LayoutSlot("Rtr", -135, 45)

    private static let bed51 = [L, R, C, LFE, Ls5, Rs5]
    private static let bed71 = [L, R, C, LFE, Lss, Rss, Lrs, Rrs]
    private static let bed91 = [L, R, C, LFE, Lw, Rw, Lss, Rss, Lrs, Rrs]

    // Auro-3D heights: 30° up over the front and surround speakers, and the overhead "voice of god".
    private static let HL = LayoutSlot("HL", 30, 30), HR = LayoutSlot("HR", -30, 30), HC = LayoutSlot("HC", 0, 30)
    private static let HLs = LayoutSlot("HLs", 110, 30), HRs = LayoutSlot("HRs", -110, 30)
    private static let T = LayoutSlot("T", 0, 90)

    private static func fixed(_ id: String, _ family: LayoutFamily, _ name: String, _ note: String,
                              _ slots: [LayoutSlot]) -> LayoutPreset {
        LayoutPreset(id: id, family: family, name: name, note: note, slots: slots, layers: nil, renderer: .vbap)
    }

    private static func geometry(_ id: String, _ name: String, _ note: String, _ layers: String) -> LayoutPreset {
        LayoutPreset(id: id, family: .geometry, name: name, note: note, slots: [], layers: layers, renderer: .vbap)
    }

    /// Every layout, in the order the picker shows them.
    public static let all: [LayoutPreset] = [
        fixed("2.0", .surround, "2.0 Stereo", "L and R at ±30°", [L, R]),
        fixed("3.0", .surround, "3.0 LCR", "L, C, R at 0 and ±30°", [L, R, C]),
        fixed("quad", .surround, "4.0 Quad", "±45° and ±135°",
              [LayoutSlot("L", 45), LayoutSlot("R", -45), LayoutSlot("Ls", 135), LayoutSlot("Rs", -135)]),
        fixed("5.0", .surround, "5.0", "ITU-R BS.775: L R C, surrounds at ±110°", [L, R, C, Ls5, Rs5]),
        fixed("5.1", .surround, "5.1", "ITU-R BS.775: L R C LFE, surrounds at ±110°", bed51),
        fixed("7.0", .surround, "7.0", "Sides at ±90°, rears at ±140°", [L, R, C, Lss, Rss, Lrs, Rrs]),
        fixed("7.1", .surround, "7.1", "Sides at ±90°, rears at ±140°", bed71),

        fixed("5.1.2", .dolby, "5.1.2 Dolby Atmos", "5.1 and two top middle speakers", bed51 + [Ltm, Rtm]),
        fixed("5.1.4", .dolby, "5.1.4 Dolby Atmos", "5.1 and four top speakers (±45°, ±135°, 45° up)",
              bed51 + [Ltf, Rtf, Ltr, Rtr]),
        fixed("7.1.2", .dolby, "7.1.2 Dolby Atmos", "7.1 and two top middle speakers", bed71 + [Ltm, Rtm]),
        fixed("7.1.4", .dolby, "7.1.4 Dolby Atmos", "7.1 and four top speakers: the Atmos mixing room", bed71 + [Ltf, Rtf, Ltr, Rtr]),
        fixed("7.1.6", .dolby, "7.1.6 Dolby Atmos", "7.1 and six top speakers (front, middle, rear)",
              bed71 + [Ltf, Rtf, Ltm, Rtm, Ltr, Rtr]),
        fixed("9.1.4", .dolby, "9.1.4 Dolby Atmos", "7.1, wides at ±60° and four top speakers", bed91 + [Ltf, Rtf, Ltr, Rtr]),
        fixed("9.1.6", .dolby, "9.1.6 Dolby Atmos", "7.1, wides at ±60° and six top speakers",
              bed91 + [Ltf, Rtf, Ltm, Rtm, Ltr, Rtr]),

        fixed("auro-9.1", .auro, "9.1 Auro-3D", "5.1 and four heights 30° up", bed51 + [HL, HR, HLs, HRs]),
        fixed("auro-10.1", .auro, "10.1 Auro-3D", "9.1 and the overhead (T)", bed51 + [HL, HR, HLs, HRs, T]),
        fixed("auro-11.1", .auro, "11.1 Auro-3D", "9.1, a centre height and the overhead", bed51 + [HL, HR, HC, HLs, HRs, T]),
        fixed("auro-13.1", .auro, "13.1 Auro-3D", "7.1, five heights and the overhead", bed71 + [HL, HR, HC, HLs, HRs, T]),

        fixed("22.2", .itu, "22.2 NHK (ITU-R BS.2051 H)", "Ten round the ears, nine above, three below, two LFE", [
            LayoutSlot("FL", 60), LayoutSlot("FR", -60), LayoutSlot("FC", 0),
            LayoutSlot("LFE1", 45, -30, lfe: true), LayoutSlot("BL", 135), LayoutSlot("BR", -135),
            LayoutSlot("FLc", 30), LayoutSlot("FRc", -30), LayoutSlot("BC", 180),
            LayoutSlot("LFE2", -45, -30, lfe: true), LayoutSlot("SiL", 90), LayoutSlot("SiR", -90),
            LayoutSlot("TpFL", 45, 30), LayoutSlot("TpFR", -45, 30), LayoutSlot("TpFC", 0, 30),
            LayoutSlot("TpC", 0, 90), LayoutSlot("TpBL", 135, 30), LayoutSlot("TpBR", -135, 30),
            LayoutSlot("TpSiL", 90, 30), LayoutSlot("TpSiR", -90, 30), LayoutSlot("TpBC", 180, 30),
            LayoutSlot("BtFC", 0, -30), LayoutSlot("BtFL", 45, -30), LayoutSlot("BtFR", -45, -30),
        ]),

        geometry("ring", "Ring", "Speakers evenly round the listener", "8@0"),
        geometry("dome", "Dome", "Rings that get smaller going up, and one overhead", "12@0, 8@30, 4@60, 1@90"),
        geometry("hemisphere", "Hemisphere (large dome)", "Denser rings for a big dome or planetarium", "16@0, 12@25, 8@50, 4@75, 1@90"),
        geometry("sphere", "Sphere", "Rings below and above the ears, as in a sphere studio", "1@-90, 4@-45, 8@0, 8@35, 4@65, 1@90"),
        geometry("cube", "Cube", "Eight corners of a cube round the listener", "4@-35.26, 4@35.26"),

        LayoutPreset(id: "line", family: .line, name: "Line across the stage", note: "A front line or frontfill row, evenly spaced",
                     slots: [], layers: nil, renderer: .delay),
    ]

    public static func named(_ id: String) -> LayoutPreset? {
        let key = id.lowercased()
        return all.first { $0.id == key || $0.name.lowercased() == key }
    }

    /// Rings from "count@elevation" text: the first speaker of each ring is ahead (centre) or the
    /// first of a pair straddling ahead, and the rest go round to the right.
    public static func slots(layers: String, centreFront: Bool) throws -> [LayoutSlot] {
        var result: [LayoutSlot] = []
        let parts = layers.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard !parts.isEmpty else { throw ConfigError("give rings as count@elevation, such as 12@0, 8@30, 1@90") }
        for (k, part) in parts.enumerated() {
            let bits = part.split(separator: "@").map { $0.trimmingCharacters(in: .whitespaces) }
            guard let n = Int(bits[0]), n >= 1, n <= 256 else {
                throw ConfigError("'\(part)': a ring is a count from 1 to 256, then @ and its elevation, such as 8@30")
            }
            let el = bits.count > 1 ? Double(bits[1]) : 0
            guard bits.count <= 2, let el, (-90...90).contains(el) else {
                throw ConfigError("'\(part)': the elevation after @ is from -90 to 90 degrees")
            }
            let ring = parts.count == 1 ? "" : "\(k + 1)."
            if n == 1 || abs(el) == 90 {
                // One speaker straight up or down, or a single speaker ahead.
                for i in 0..<n {
                    let name = abs(el) == 90 ? (el > 0 ? "Top" : "Bottom") : "\(ring)\(i + 1)"
                    result.append(LayoutSlot(n == 1 ? name : "\(name) \(i + 1)", 0, el))
                }
                continue
            }
            let step = 360 / Double(n)
            let start = centreFront ? 0 : step / 2
            for i in 0..<n {
                result.append(LayoutSlot("\(ring)\(i + 1)", ShowState.wrap(start - step * Double(i)), el))
            }
        }
        return result
    }
}

/// Where a layout's speakers go.
public enum LayoutShape: Equatable {
    /// All at the same distance from the listener (metres).
    case sphere(radius: Double)
    /// On the walls, ceiling and floor of a box round the listener: width (left to right as the
    /// listener faces) and depth in metres, centred on the listener in plan; the floor at z 0 and
    /// the ceiling at `height`.
    case box(width: Double, depth: Double, height: Double)
}

/// A line of speakers across the stage, left to right as the listener faces.
public struct LineLayout: Equatable {
    public var count: Int
    /// From the first speaker to the last, in metres.
    public var width: Double
    /// How far in front of the listener, in metres.
    public var distance: Double
    /// Height above the floor, in metres.
    public var height: Double

    public init(count: Int = 6, width: Double = 10, distance: Double = 6, height: Double = 0.5) {
        self.count = count; self.width = width; self.distance = distance; self.height = height
    }
}

/// What to add.
public struct LayoutRequest: Equatable {
    public var preset: String
    public var shape: LayoutShape
    /// The first speaker's Feral output; the others follow on the next ones. None: the lowest run of
    /// free outputs that fits.
    public var firstOutput: Int?
    /// Geometries: rings as "count@elevation" (none: the preset's own).
    public var layers: String?
    /// Geometries: a speaker straight ahead in every ring (else a pair straddles ahead).
    public var centreFront: Bool
    public var line: LineLayout
    /// Make an output group with the new speakers in it (not the LFE ones).
    public var makeGroup: Bool
    /// None: the preset's own (VBAP, or Delay for a line).
    public var renderer: Renderer?
    public var groupName: String?
    /// Add the layout's LFE channels and put them in the LFE group.
    public var includeLFE: Bool

    public init(preset: String, shape: LayoutShape = .sphere(radius: 5), firstOutput: Int? = nil, layers: String? = nil,
                centreFront: Bool = false, line: LineLayout = LineLayout(), makeGroup: Bool = true,
                renderer: Renderer? = nil, groupName: String? = nil, includeLFE: Bool = true) {
        self.preset = preset; self.shape = shape; self.firstOutput = firstOutput; self.layers = layers
        self.centreFront = centreFront; self.line = line; self.makeGroup = makeGroup; self.renderer = renderer
        self.groupName = groupName; self.includeLFE = includeLFE
    }
}

/// A layout ready to add: the speakers, the group and the commands that add them.
public struct LayoutPlan: Equatable {
    public var speakers: [Speaker]
    public var group: SpeakerGroup?
    /// The LFE group's speakers after the layout's LFE channels join it (none: unchanged).
    public var lfeSpeakers: [UUID]?
    /// Apply these in order.
    public var commands: [Command] {
        var c: [Command] = [.setSpeakers(speakers: speakers)]
        if let group { c.append(.setGroup(group: group)) }
        if let lfeSpeakers { c.append(.setLFESpeakers(speakers: lfeSpeakers)) }
        return c
    }
}

extension ShowState {
    /// Places a layout round the listener as new speakers on free outputs (up to `outputs`, the
    /// number of Feral outputs), numbered after the last speaker, and an output group for them.
    public func layout(_ request: LayoutRequest, outputs: Int) throws -> LayoutPlan {
        guard let preset = LayoutPreset.named(request.preset) else {
            throw ConfigError("no layout '\(request.preset)'; feral-cli layout list shows them")
        }
        let listener = system.listener
        var placed: [(slot: LayoutSlot, position: Position)] = []

        if preset.isLine {
            let line = request.line
            guard (1...256).contains(line.count) else { throw ConfigError("a line has 1 to 256 speakers") }
            guard line.width >= 0, line.width < 1000, line.distance.isFinite, abs(line.distance) < 1000,
                  line.height.isFinite, abs(line.height) < 100 else { throw ConfigError("the line's width, distance and height must be in metres, within reason") }
            let ahead = listener.point(Polar(azimuth: 0, elevation: 0, distance: line.distance))
            let left = Self.direction(listener, Polar(azimuth: 90, elevation: 0, distance: 1))
            for i in 0..<line.count {
                // From the listener's left to their right.
                let s = line.count == 1 ? 0 : line.width / 2 - line.width * Double(i) / Double(line.count - 1)
                let p = Position(ahead.x + left.x * s, ahead.y + left.y * s, line.height).tidy
                placed.append((LayoutSlot("\(i + 1)", 0), p))
            }
        } else {
            var slots = preset.slots
            if preset.isGeometry {
                slots = try LayoutPreset.slots(layers: request.layers ?? preset.layers ?? "8@0", centreFront: request.centreFront)
            }
            if !request.includeLFE { slots.removeAll(where: \.lfe) }
            switch request.shape {
            case .sphere(let r):
                guard r.isFinite, r > 0.1, r < 1000 else { throw ConfigError("the radius must be from 0.1 to 1000 m") }
            case .box(let w, let d, let h):
                guard w.isFinite, d.isFinite, h.isFinite, w > 0.2, d > 0.2, w < 1000, d < 1000,
                      h > listener.position.z, h < 200 else {
                    throw ConfigError("the box needs a width and depth over 0.2 m and a ceiling above the listener's ears (\(listener.position.z) m)")
                }
            }
            for slot in slots {
                var p = position(of: slot, on: request.shape)
                if slot.lfe && slot.elevation == 0 { p.z = 0 }
                placed.append((slot, p.tidy))
            }
        }
        guard !placed.isEmpty else { throw ConfigError("the layout has no speakers") }

        let first = try freeOutputRun(placed.count, first: request.firstOutput, outputs: outputs)

        var number = (system.speakers.map(\.number).max() ?? 0) + 1
        var speakers: [Speaker] = []
        for (k, item) in placed.enumerated() {
            let type: String? = item.slot.lfe ? "sub" : nil
            speakers.append(Speaker(number: number, name: item.slot.name, output: first + k, position: item.position, type: type))
            number += 1
        }

        var group: SpeakerGroup?
        let members = zip(placed, speakers).filter { !$0.0.slot.lfe }.map(\.1.id)
        if request.makeGroup && !members.isEmpty {
            let wanted = (request.groupName?.trimmingCharacters(in: .whitespaces)).flatMap { $0.isEmpty ? nil : $0 }
                ?? (preset.isGeometry || preset.isLine ? preset.name : preset.name.components(separatedBy: " ").first ?? preset.name)
            let name = uniqueGroupName(wanted)
            let renderer = request.renderer ?? preset.renderer
            // A speaker can play in one Delay group only; these are new, so any renderer is fine.
            group = SpeakerGroup(number: nextGroupNumber, name: name, renderer: renderer, speakers: members)
        }
        let lfe = zip(placed, speakers).filter { $0.0.slot.lfe }.map(\.1.id)
        if let group {
            for k in speakers.indices where lfe.contains(speakers[k].id) { speakers[k].layoutGroup = group.id }
        }
        return LayoutPlan(speakers: speakers, group: group, lfeSpeakers: lfe.isEmpty ? nil : system.lfeSpeakers + lfe)
    }

    /// The first of `count` free outputs in a row: from `first` if given, else the lowest run that fits
    /// in Feral's `outputs`.
    public func freeOutputRun(_ count: Int, first: Int?, outputs: Int) throws -> Int {
        let used = Set(system.speakers.map(\.output))
        let n = count
        let start: Int
        if let f = first {
            guard f >= 1 else { throw ConfigError("outputs count from 1") }
            start = f
        } else {
            guard let f = (1...max(outputs, 1)).first(where: { s in (s..<(s + n)).allSatisfy { !used.contains($0) } }),
                  f + n - 1 <= outputs else {
                throw ConfigError("Feral has no \(n) free outputs in a row (it has \(outputs)); add outputs in Audio > Patch or pick the first output")
            }
            start = f
        }
        let last = start + n - 1
        guard last <= outputs else {
            throw ConfigError("\(n) speakers from output \(start) need outputs up to \(last), but Feral has \(outputs); add outputs in Audio > Patch")
        }
        if let taken = (start...last).first(where: used.contains) {
            let who = system.speakers.first { $0.output == taken }?.label ?? "a speaker"
            throw ConfigError("output \(taken) already has speaker \(who); pick another first output")
        }
        return start
    }

    /// `name`, or "name (2)" and so on if a group has it; never the LFE group's name.
    public func uniqueGroupName(_ wanted: String) -> String {
        var name = wanted
        if name == Self.lfeGroupName { name += " 2" }
        let base = name
        var k = 2
        while show.groups.contains(where: { $0.name == name }) { name = "\(base) (\(k))"; k += 1 }
        return name
    }

    /// A slot's position round the listener.
    func position(of slot: LayoutSlot, on shape: LayoutShape) -> Position {
        let listener = system.listener
        switch shape {
        case .sphere(let r):
            return listener.point(Polar(azimuth: slot.azimuth, elevation: slot.elevation, distance: r))
        case .box(let w, let d, let h):
            // Out from the listener along the slot's direction to the first wall, ceiling or floor.
            let v = Self.direction(listener, Polar(azimuth: slot.azimuth, elevation: slot.elevation, distance: 1))
            let ahead = Self.direction(listener, Polar(azimuth: 0, elevation: 0, distance: 1))
            let left = Self.direction(listener, Polar(azimuth: 90, elevation: 0, distance: 1))
            let f = v.x * ahead.x + v.y * ahead.y, l = v.x * left.x + v.y * left.y
            var t = Double.infinity
            if abs(f) > 1e-9 { t = min(t, d / 2 / abs(f)) }
            if abs(l) > 1e-9 { t = min(t, w / 2 / abs(l)) }
            if v.z > 1e-9 { t = min(t, (h - listener.position.z) / v.z) }
            if v.z < -1e-9 { t = min(t, listener.position.z / -v.z) }
            if !t.isFinite { t = 1 }
            let p = listener.position
            return Position(p.x + v.x * t, p.y + v.y * t, p.z + v.z * t)
        }
    }

    /// A unit vector from the listener in a direction.
    static func direction(_ listener: Listener, _ v: Polar) -> Position {
        let p = listener.point(Polar(azimuth: v.azimuth, elevation: v.elevation, distance: 1000))
        let o = listener.position
        return Position((p.x - o.x) / 1000, (p.y - o.y) / 1000, (p.z - o.z) / 1000)
    }
}

extension ShowState {
    /// What deleting a group with its speakers deletes: its speakers and its layout's LFE speakers,
    /// those added with it, or (for layouts added before Feral kept that) LFE speakers in no output
    /// group whose outputs sit among the group's.
    public func speakersDeletedWith(_ group: SpeakerGroup) -> [UUID] {
        var ids = group.speakers
        let outputs = group.speakers.compactMap { speaker($0)?.output }
        let span = (outputs.min() ?? 0)...(outputs.max() ?? 0)
        let grouped = Set(show.groups.flatMap(\.speakers))
        for s in system.speakers where system.lfeSpeakers.contains(s.id) && !ids.contains(s.id) {
            if s.layoutGroup == group.id || (s.layoutGroup == nil && !outputs.isEmpty && span.contains(s.output) && !grouped.contains(s.id)) {
                ids.append(s.id)
            }
        }
        return ids
    }
}
