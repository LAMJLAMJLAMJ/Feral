import Foundation

// Multichannel sources ("stems"): a channel bed (5.1, 7.1.4, ...) or an ambisonic recording brought in
// on several Feral inputs and handled as one source. A stem is a source group with `stem` set; its
// members are ordinary sources, one per channel, in the stem's channel order, so every channel keeps
// its own input, meters, sends and processing chain, and the renderers need nothing new for beds.
//
// Beds: each channel sits at its format's standard angle (the layout presets' ITU / Dolby / Auro
// angles) round the listener, the LFE channel plays only into the LFE group. The bed turns, tilts,
// spreads and moves nearer or further as one.
//
// Ambisonics: the channels are decoded over a fixed sphere of virtual speakers (a "virtual speaker"
// or AllRAD-style decoder), which then play through the speaker groups like any other source, so
// every algorithm (VBAP, DBAP, Delay, ...) takes ambisonic stems. The decoder is a max-rE sampling
// decoder, scaled so a plane wave keeps the same energy from any direction (within 0.2 dB at third
// order). The stem's first channel (W) is its handle: its azimuth and elevation from the listener
// turn and tilt the sound field, its distance sets the virtual speakers' distance, so dragging it,
// Motion clips, cues and OSC all rotate the field. The other channels are not drawn.
//
// Linked members share their level, mute, trim, polarity, delay, gate, EQ, compressor, spread,
// distance modelling and reverb, like a stereo pair (a bed's LFE channel shares only its level, mute,
// trim, polarity and delay). Their gates and compressors are linked in a ring in the core, so the
// whole stem ducks alike.

/// A bed's channel order on its inputs.
public enum StemChannelOrder: String, Codable, CaseIterable {
    /// SMPTE / ITU / WAV: L R C LFE Ls Rs (Lrs Rrs) then the heights. What Dolby, WAV and most
    /// playback (QLab, Reaper) use.
    case smpte
    /// Film: L C R Ls Rs (Lrs Rrs) and the heights, LFE last (Pro Tools' default).
    case film

    public var title: String {
        switch self {
        case .smpte: return "SMPTE (L R C LFE Ls Rs)"
        case .film: return "Film (L C R Ls Rs … LFE)"
        }
    }
}

/// An ambisonic stem's channel order and normalisation.
public enum AmbisonicNormalisation: String, Codable, CaseIterable {
    /// AmbiX: ACN order, SN3D (the usual one: IEM, SPARTA, Reaper, YouTube).
    case sn3d
    /// ACN order, N3D.
    case n3d
    /// Furse-Malham: W X Y Z with W 3 dB down (first order only; old B-format recordings).
    case fuma

    public var title: String {
        switch self {
        case .sn3d: return "AmbiX (ACN, SN3D)"
        case .n3d: return "ACN, N3D"
        case .fuma: return "FuMa (W X Y Z, first order)"
        }
    }
}

/// What makes a source group a multichannel source.
public struct Stem: Codable, Equatable {
    public static let ambisonicFormat = "ambisonic"

    /// A bed's layout, by LayoutPreset id ("5.1", "7.1.4", "auro-9.1"), or "ambisonic".
    public var format: String
    /// Ambisonic order, 1 to 3.
    public var order: Int
    /// A bed's channel order.
    public var channelOrder: StemChannelOrder
    /// An ambisonic stem's channel order and normalisation.
    public var normalisation: AmbisonicNormalisation
    /// A bed's spread: 100 % puts each channel at its format's angle, less pulls them towards the
    /// front (50 %: a 5.1's surrounds at ±55°), more pushes them round (up to 200 %).
    public var spreadPercent: Double
    /// An ambisonic field's roll round its front axis, in degrees (its yaw and pitch come from the
    /// first channel's position).
    public var roll: Double
    /// A bed's centre, the point its channels sit round, kept as the average of its full-range
    /// channels' positions less this (so moving every channel together moves the centre with them).
    /// None: the listener is the centre.
    public var centreOffset: Position?
    /// An ambisonic stem's decoder: dual band (plain weights below `crossoverHz`, max-rE above, at
    /// the same energy), or max-rE at every frequency.
    public var dualBand: Bool
    public var crossoverHz: Double
    public static let crossoverRange = 100.0...2000.0

    public init(format: String, order: Int = 1, channelOrder: StemChannelOrder = .smpte,
                normalisation: AmbisonicNormalisation = .sn3d, spreadPercent: Double = 100, roll: Double = 0,
                centreOffset: Position? = nil, dualBand: Bool = true, crossoverHz: Double = 400) {
        self.format = format; self.order = order; self.channelOrder = channelOrder
        self.normalisation = normalisation; self.spreadPercent = spreadPercent; self.roll = roll
        self.centreOffset = centreOffset; self.dualBand = dualBand; self.crossoverHz = crossoverHz
    }

    enum CodingKeys: String, CodingKey {
        case format, order, channelOrder, normalisation, spreadPercent, roll, centreOffset, dualBand, crossoverHz
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        format = try c.decode(String.self, forKey: .format)
        order = try c.decodeIfPresent(Int.self, forKey: .order) ?? 1
        channelOrder = try c.decodeIfPresent(StemChannelOrder.self, forKey: .channelOrder) ?? .smpte
        normalisation = try c.decodeIfPresent(AmbisonicNormalisation.self, forKey: .normalisation) ?? .sn3d
        spreadPercent = try c.decodeIfPresent(Double.self, forKey: .spreadPercent) ?? 100
        roll = try c.decodeIfPresent(Double.self, forKey: .roll) ?? 0
        centreOffset = try c.decodeIfPresent(Position.self, forKey: .centreOffset)
        dualBand = try c.decodeIfPresent(Bool.self, forKey: .dualBand) ?? true
        crossoverHz = try c.decodeIfPresent(Double.self, forKey: .crossoverHz) ?? 400
    }

    public var isAmbisonic: Bool { format == Self.ambisonicFormat }

    /// A bed's layout preset (none for ambisonics or an unknown format).
    public var layout: LayoutPreset? { isAmbisonic ? nil : Self.beds.first { $0.id == format } }

    /// The layouts a bed can take: the fixed channel layouts but stereo (which has its own source).
    public static let beds: [LayoutPreset] = LayoutPreset.all.filter { !$0.isGeometry && !$0.isLine && $0.id != "2.0" }

    /// The channels in input order: their names and, for beds, their directions.
    public var slots: [LayoutSlot] {
        if isAmbisonic {
            let names = normalisation == .fuma ? ["W", "X", "Y", "Z"] : Array(Ambisonics.acnNames.prefix(Ambisonics.channels(order: order)))
            return names.map { LayoutSlot($0, 0) }
        }
        guard let layout else { return [] }
        let s = layout.slots
        guard channelOrder == .film, let l = s.firstIndex(where: { $0.name == "L" }), let c = s.firstIndex(where: { $0.name == "C" }),
              let r = s.firstIndex(where: { $0.name == "R" }) else { return s }
        let front = [s[l], s[c], s[r]]
        let rest = s.enumerated().filter { ![l, c, r].contains($0.offset) && !$0.element.lfe }.map(\.element)
        return front + rest + s.filter(\.lfe)
    }

    /// How many inputs it takes.
    public var channelCount: Int { slots.count }

    /// "5.1", "7.1.4", "Ambisonic 3rd order".
    public var title: String {
        if isAmbisonic { return "Ambisonic \(Ambisonics.ordinal(order)) order" }
        return layout?.name ?? format
    }

    /// A short label for lists: "5.1", "HOA3".
    public var shortTitle: String { isAmbisonic ? (order == 1 ? "FOA" : "HOA\(order)") : format.replacingOccurrences(of: "auro-", with: "Auro ") }

    public func check(members: Int, label: String) throws {
        if isAmbisonic {
            guard (1...Ambisonics.maxOrder).contains(order) else { throw ConfigError("\(label): ambisonic order must be 1 to \(Ambisonics.maxOrder)") }
            if normalisation == .fuma && order != 1 { throw ConfigError("\(label): FuMa is first order only") }
        } else if layout == nil {
            throw ConfigError("\(label): unknown multichannel format \(format)")
        }
        guard spreadPercent.isFinite, (0...200).contains(spreadPercent) else { throw ConfigError("\(label): spread must be 0 to 200 %") }
        guard roll.isFinite else { throw ConfigError("\(label): roll must be finite") }
        guard members == channelCount else {
            throw ConfigError("\(label): a \(title) source needs \(channelCount) channels, not \(members)")
        }
    }
}

/// How an ambisonic channel renders: decoded over the virtual speakers (where they are, the field
/// already turned), for the renderer to pan through each speaker group.
public struct AmbisonicChannel: Equatable {
    public var order: Int
    /// Its ACN channel, and the gain that brings it to SN3D.
    public var acn: Int
    public var gain: Double
    /// The virtual speakers, in Ambisonics.directions' order.
    public var points: [Position]
    /// Dual band: plain weights below this, max-rE above. None: max-rE at every frequency.
    public var crossoverHz: Double?
    /// The field's turn (degrees) and the listener it is decoded round, for a direct decoder.
    public var yaw: Double = 0, pitch: Double = 0, roll: Double = 0
    public var listener = Listener()

    public init(order: Int, acn: Int, gain: Double, points: [Position], crossoverHz: Double? = nil) {
        self.order = order; self.acn = acn; self.gain = gain; self.points = points; self.crossoverHz = crossoverHz
    }
}

/// The ambisonic maths: real spherical harmonics (ACN, SN3D) up to third order and the virtual
/// speaker decoder.
public enum Ambisonics {
    public static let maxOrder = 3
    /// Virtual speakers on a Fibonacci sphere.
    public static let virtualSpeakers = 50

    public static func channels(order: Int) -> Int { (order + 1) * (order + 1) }

    /// ACN channel names: W, then Y Z X, then V T R S U, then Q O M K L N P.
    public static let acnNames = ["W", "Y", "Z", "X", "V", "T", "R", "S", "U", "Q", "O", "M", "K", "L", "N", "P"]

    static func ordinal(_ n: Int) -> String { ["0th", "1st", "2nd", "3rd"][min(max(n, 0), 3)] }

    /// The degree of ACN channel `acn`.
    public static func degree(_ acn: Int) -> Int { Int(Double(acn).squareRoot()) }

    /// Real SH in ACN order, SN3D, for a unit vector (x ahead, y left, z up), up to `order`.
    public static func harmonics(order: Int, x: Double, y: Double, z: Double) -> [Double] {
        var h = [1.0]
        if order >= 1 { h += [y, z, x] }
        if order >= 2 {
            let s3 = 3.0.squareRoot()
            h += [s3 * x * y, s3 * y * z, 0.5 * (3 * z * z - 1), s3 * x * z, s3 / 2 * (x * x - y * y)]
        }
        if order >= 3 {
            let a: Double = (5.0 / 8).squareRoot(), b: Double = 15.0.squareRoot(), c: Double = (3.0 / 8).squareRoot()
            let x2: Double = x * x, y2: Double = y * y, z2: Double = z * z
            let q: Double = a * y * (3 * x2 - y2)
            let o: Double = b * x * y * z
            let m: Double = c * y * (5 * z2 - 1)
            let k: Double = 0.5 * z * (5 * z2 - 3)
            let l: Double = c * x * (5 * z2 - 1)
            let nn: Double = b / 2 * z * (x2 - y2)
            let p: Double = a * x * (x2 - 3 * y2)
            h += [q, o, m, k, l, nn, p]
        }
        return h
    }

    /// The Legendre polynomial P_n(x), n up to 3.
    static func legendre(_ n: Int, _ x: Double) -> Double {
        switch n {
        case 0: return 1
        case 1: return x
        case 2: return 0.5 * (3 * x * x - 1)
        default: return 0.5 * (5 * x * x * x - 3 * x)
        }
    }

    /// The virtual speakers' directions (x ahead, y left, z up), evenly over the sphere.
    public static let directions: [(x: Double, y: Double, z: Double)] = {
        let k = virtualSpeakers
        let golden = Double.pi * (1 + 5.0.squareRoot())
        return (0..<k).map { i in
            let z = 1 - 2 * (Double(i) + 0.5) / Double(k)
            let r = max(0, 1 - z * z).squareRoot()
            let a = golden * (Double(i) + 0.5)
            return (r * cos(a), r * sin(a), z)
        }
    }()

    /// Max-rE weights for an order, one per degree.
    public static func maxREWeights(order: Int) -> [Double] {
        let n = min(max(order, 0), maxOrder)
        let rE: Double = cos(137.9 / (Double(n) + 1.51) * Double.pi / 180)
        return (0...n).map { legendre($0, rE) }
    }

    /// A dual-band decoder's gains on each degree's channels, below and above the crossover, on top
    /// of the max-rE decoder: above, max-rE as it is; below, plain (equal) weights at the same energy
    /// (Σ(2l+1)w² equal), so the level is the same either side.
    public static func dualBand(order: Int) -> [(low: Double, high: Double)] {
        let w = maxREWeights(order: order)
        var rE = 0.0, plain = 0.0
        for (l, x) in w.enumerated() { rE += Double(2 * l + 1) * x * x; plain += Double(2 * l + 1) }
        let c = (rE / plain).squareRoot()
        return w.map { (low: c / $0, high: 1) }
    }

    /// The decoder for an order: [virtual speaker][ACN channel], for SN3D input. Max-rE weighted, with
    /// a plane wave's energy over the virtual speakers at unity.
    public static func decoder(order: Int) -> [[Double]] {
        let n = min(max(order, 0), maxOrder)
        let k = Double(virtualSpeakers)
        let w = maxREWeights(order: n)
        var sum = 0.0
        for l in 0...n { sum += Double(2 * l + 1) * w[l] * w[l] }
        let energy: Double = sum / k
        let scale: Double = 1 / (k * energy.squareRoot())
        return directions.map { d -> [Double] in
            let h = harmonics(order: n, x: d.x, y: d.y, z: d.z)
            return h.indices.map { c -> Double in
                let l = degree(c)
                return scale * w[l] * Double(2 * l + 1) * h[c]
            }
        }
    }

    private static let decoders: [[[Double]]] = (0...maxOrder).map { decoder(order: $0) }

    /// Member `index`'s ACN channel and the gain that brings it to SN3D.
    public static func channel(_ index: Int, normalisation: AmbisonicNormalisation) -> (acn: Int, gain: Double) {
        switch normalisation {
        case .sn3d: return (index, 1)
        case .n3d: return (index, 1 / Double(2 * degree(index) + 1).squareRoot())
        case .fuma: return ([0, 3, 1, 2][min(max(index, 0), 3)], index == 0 ? 2.0.squareRoot() : 1)
        }
    }

    /// Turns a direction (x ahead, y left, z up) by roll (round x), then pitch (the front up), then
    /// yaw (to the left), all in degrees.
    public static func rotate(_ v: (x: Double, y: Double, z: Double), yaw: Double, pitch: Double, roll: Double)
        -> (x: Double, y: Double, z: Double) {
        let r = roll * .pi / 180, p = pitch * .pi / 180, a = yaw * .pi / 180
        // Roll round x.
        let y1 = v.y * cos(r) - v.z * sin(r), z1 = v.y * sin(r) + v.z * cos(r), x1 = v.x
        // Pitch: x tips up towards z.
        let x2 = x1 * cos(p) - z1 * sin(p), z2 = x1 * sin(p) + z1 * cos(p), y2 = y1
        // Yaw round z, positive to the left.
        let x3 = x2 * cos(a) - y2 * sin(a), y3 = x2 * sin(a) + y2 * cos(a)
        return (x3, y3, z2)
    }

    /// One member of an ambisonic stem as the renderer takes it, its virtual speakers round the
    /// listener at `distance`, the field turned by yaw, pitch and roll.
    public static func channel(member index: Int, order: Int, normalisation: AmbisonicNormalisation,
                               yaw: Double, pitch: Double, roll: Double, distance: Double,
                               listener: Listener) -> AmbisonicChannel {
        let (acn, gain) = channel(index, normalisation: normalisation)
        let points = directions.map { v -> Position in
            let t = rotate(v, yaw: yaw, pitch: pitch, roll: roll)
            let polar = Polar(azimuth: atan2(t.y, t.x) * 180 / .pi, elevation: asin(min(max(t.z, -1), 1)) * 180 / .pi,
                              distance: max(distance, 0.5))
            return listener.point(polar)
        }
        var c = AmbisonicChannel(order: min(max(order, 1), maxOrder), acn: acn, gain: gain, points: points)
        c.yaw = yaw; c.pitch = pitch; c.roll = roll; c.listener = listener
        return c
    }

    /// Turns a direction back by yaw, then pitch, then roll: the inverse of `rotate`.
    public static func unrotate(_ v: (x: Double, y: Double, z: Double), yaw: Double, pitch: Double, roll: Double)
        -> (x: Double, y: Double, z: Double) {
        let r = -roll * .pi / 180, p = -pitch * .pi / 180, a = -yaw * .pi / 180
        let x1 = v.x * cos(a) - v.y * sin(a), y1 = v.x * sin(a) + v.y * cos(a), z1 = v.z
        let x2 = x1 * cos(p) - z1 * sin(p), z2 = x1 * sin(p) + z1 * cos(p), y2 = y1
        let y3 = y2 * cos(r) - z2 * sin(r), z3 = y2 * sin(r) + z2 * cos(r)
        return (x2, y3, z3)
    }

    /// An energy-preserving decoder (EPAD, Zotter, Pomberger and Noisternig 2012) straight onto
    /// speakers at these directions from the listener (x ahead, y left, z up, in the field's own
    /// frame): D = Y (YᵀY)^-½ on orthonormal harmonics, max-rE weighted, as [speaker][ACN channel]
    /// for SN3D input, scaled like groupDecoder. Needs at least as many speakers as channels; fewer
    /// gives nil.
    public static func directDecoder(order: Int, directions: [(x: Double, y: Double, z: Double)]) -> [[Double]]? {
        let n = min(max(order, 1), maxOrder)
        let c = channels(order: n)
        let l = directions.count
        guard l >= c else { return nil }
        // Y: [speaker][channel], N3D (orthonormal up to 4π: SN3D times √(2l+1)).
        let y: [[Double]] = directions.map { d in
            let r = (d.x * d.x + d.y * d.y + d.z * d.z).squareRoot()
            let h = harmonics(order: n, x: d.x / max(r, 1e-12), y: d.y / max(r, 1e-12), z: d.z / max(r, 1e-12))
            return h.indices.map { h[$0] * Double(2 * degree($0) + 1).squareRoot() }
        }
        // G = YᵀY, then G^-½ by Jacobi eigenvalues.
        var g = [[Double]](repeating: [Double](repeating: 0, count: c), count: c)
        for row in y { for i in 0..<c { for j in 0..<c { g[i][j] += row[i] * row[j] } } }
        guard let root = inverseSquareRoot(g) else { return nil }
        let w = maxREWeights(order: n)
        var m = [[Double]](repeating: [Double](repeating: 0, count: c), count: l)
        for s in 0..<l {
            for j in 0..<c {
                var v = 0.0
                for i in 0..<c { v += y[s][i] * root[i][j] }
                // Back to SN3D input, then max-rE.
                m[s][j] = v * Double(2 * degree(j) + 1).squareRoot() * w[degree(j)]
            }
        }
        return normalised(m, channels: c)
    }

    /// A symmetric positive definite matrix's inverse square root (Jacobi eigenvalue method); nil when
    /// it is singular.
    static func inverseSquareRoot(_ a: [[Double]]) -> [[Double]]? {
        let n = a.count
        var m = a
        var v = (0..<n).map { i in (0..<n).map { $0 == i ? 1.0 : 0.0 } }
        for _ in 0..<100 {
            var off = 0.0
            for i in 0..<n { for j in (i + 1)..<n { off += m[i][j] * m[i][j] } }
            if off < 1e-22 { break }
            for p in 0..<n {
                for q in (p + 1)..<n where abs(m[p][q]) > 1e-300 {
                    let theta = (m[q][q] - m[p][p]) / (2 * m[p][q])
                    let t = (theta >= 0 ? 1.0 : -1.0) / (abs(theta) + (theta * theta + 1).squareRoot())
                    let cs = 1 / (t * t + 1).squareRoot(), sn = t * cs
                    for k in 0..<n {
                        let kp = m[k][p], kq = m[k][q]
                        m[k][p] = cs * kp - sn * kq; m[k][q] = sn * kp + cs * kq
                    }
                    for k in 0..<n {
                        let pk = m[p][k], qk = m[q][k]
                        m[p][k] = cs * pk - sn * qk; m[q][k] = sn * pk + cs * qk
                    }
                    for k in 0..<n {
                        let kp = v[k][p], kq = v[k][q]
                        v[k][p] = cs * kp - sn * kq; v[k][q] = sn * kp + cs * kq
                    }
                }
            }
        }
        let top = (0..<n).map { m[$0][$0] }.max() ?? 0
        guard top > 0 else { return nil }
        var r = [[Double]](repeating: [Double](repeating: 0, count: n), count: n)
        for k in 0..<n {
            let e = m[k][k]
            guard e > top * 1e-10 else { return nil }
            let s = 1 / e.squareRoot()
            for i in 0..<n { for j in 0..<n { r[i][j] += v[i][k] * s * v[j][k] } }
        }
        return r
    }

    /// A decoder scaled so a plane wave's power, on average over every direction, is unity.
    static func normalised(_ m: [[Double]], channels c: Int) -> [[Double]] {
        var power = 0.0
        for row in m { for ch in 0..<c { power += row[ch] * row[ch] / Double(2 * degree(ch) + 1) } }
        guard power > 0 else { return m }
        let scale = 1 / power.squareRoot()
        return m.map { $0.map { $0 * scale } }
    }

    /// A speaker group's decoder for a field: [speaker][ACN channel], from the group's panning gains
    /// for each virtual speaker ([virtual speaker][speaker]). Panning the virtual speakers adds their
    /// feeds up coherently on the real speakers, so it is scaled for a plane wave's power, on average
    /// over every direction, to stay at unity.
    public static func groupDecoder(order: Int, panning: [[Double]], speakers: Int) -> [[Double]] {
        let n = min(max(order, 1), maxOrder)
        let d = decoders[n]
        let c = channels(order: n)
        var m = [[Double]](repeating: [Double](repeating: 0, count: c), count: speakers)
        for (k, row) in panning.enumerated() where k < d.count {
            for s in 0..<min(speakers, row.count) where row[s] != 0 {
                for ch in 0..<c { m[s][ch] += row[s] * d[k][ch] }
            }
        }
        // A plane wave's average power: sum over speakers and channels of M², each SN3D channel of
        // degree l averaging 1 / (2l + 1) over the sphere.
        var power = 0.0
        for s in 0..<speakers {
            for ch in 0..<c { power += m[s][ch] * m[s][ch] / Double(2 * degree(ch) + 1) }
        }
        guard power > 0 else { return m }
        let scale = 1 / power.squareRoot()
        return m.map { $0.map { $0 * scale } }
    }
}

extension SourceGroup {
    /// A stereo pair or a multichannel stem: one source in the lists, not a VCA group.
    public var isMultichannel: Bool { stereo || stem != nil }
}

extension ShowState {
    /// The multichannel stem a source is a channel of, and which channel.
    public func stem(of id: UUID) -> (group: SourceGroup, stem: Stem, index: Int)? {
        for g in show.sourceGroups {
            guard let s = g.stem, let i = g.sources.firstIndex(of: id) else { continue }
            return (g, s, i)
        }
        return nil
    }

    /// These sources, and every channel of any ambisonic stem whose handle is among them.
    public func withAmbisonicChannels(_ ids: [UUID]) -> [UUID] {
        var out = ids
        for g in show.sourceGroups where g.stem?.isAmbisonic == true {
            guard let first = g.sources.first, ids.contains(first) else { continue }
            for m in g.sources where !out.contains(m) { out.append(m) }
        }
        return out
    }

    /// A bed's LFE channel.
    public func isStemLFE(_ id: UUID) -> Bool {
        guard let m = stem(of: id), !m.stem.isAmbisonic else { return false }
        let slots = m.stem.slots
        return m.index < slots.count && slots[m.index].lfe
    }

    /// The other channels of a source's stereo pair or stem, which share its level and processing.
    public func linkedMembers(of id: UUID) -> [UUID] {
        if let p = stereoPartner(of: id) { return [p] }
        guard let m = stem(of: id) else { return [] }
        return m.group.sources.filter { $0 != id && source($0) != nil }
    }

    /// The next channel in a pair's or a stem's ring (the core links their gates and compressors).
    public func linkNext(of id: UUID) -> UUID? {
        if let p = stereoPartner(of: id) { return p }
        guard let m = stem(of: id) else { return nil }
        let members = m.group.sources.filter { source($0) != nil }
        guard members.count > 1, let i = members.firstIndex(of: id) else { return nil }
        return members[(i + 1) % members.count]
    }

    /// Whether the plan and height views leave a source out: every ambisonic channel but the first
    /// (the field's handle), and a bed's LFE channel.
    public func isHiddenStemMember(_ id: UUID) -> Bool {
        guard let m = stem(of: id) else { return false }
        return m.stem.isAmbisonic ? m.index > 0 : isStemLFE(id)
    }

    /// Where a bed points, seen from the listener: its front's azimuth and elevation and its channels'
    /// average distance. For an ambisonic stem, its handle's direction and distance.
    public func stemFront(_ group: SourceGroup) -> Polar? {
        guard let stem = group.stem else { return nil }
        let members = group.sources.compactMap { source($0) }
        guard let first = members.first else { return nil }
        if stem.isAmbisonic { return polar(of: first.position) }
        let slots = stem.slots
        let k = stem.spreadPercent / 100
        let round = stemListener(group)
        var sx = 0.0, sy = 0.0, el = 0.0, dist = 0.0, n = 0.0
        for (i, id) in group.sources.enumerated() where i < slots.count && !slots[i].lfe {
            guard let s = source(id) else { continue }
            let p = round.polar(of: s.position)
            guard p.distance > 0 else { continue }
            let a = (p.azimuth - slots[i].azimuth * k) * .pi / 180
            sx += cos(a); sy += sin(a)
            el += p.elevation - slots[i].elevation
            dist += p.distance
            n += 1
        }
        guard n > 0 else { return Polar(azimuth: 0, elevation: 0, distance: 0) }
        return Polar(azimuth: Self.wrap(atan2(sy, sx) * 180 / .pi), elevation: el / n, distance: dist / n)
    }

    /// Puts a bed's channels at their format's angles, turned to `azimuth`, raised by `elevation`, at
    /// `distance`, with the group's spread (each part optional: none keeps where it points now). An
    /// ambisonic stem's handle goes to the direction and distance. The LFE channel sits ahead, low.
    public func placeStem(_ group: SourceGroup, azimuth: Double? = nil, elevation: Double? = nil,
                          distance: Double? = nil) -> [SourceUpdate] {
        guard let stem = group.stem else { return [] }
        let now = stemFront(group) ?? Polar(azimuth: 0, elevation: 0, distance: 5)
        let az = azimuth ?? now.azimuth
        let el = elevation ?? now.elevation
        let d = max(distance ?? (now.distance > 0 ? now.distance : 5), 0.5)
        if stem.isAmbisonic {
            guard let first = group.sources.first, source(first) != nil else { return [] }
            return [SourceUpdate(id: first, values: SourceValues(position: point(Polar(azimuth: Self.wrap(az),
                                                                                       elevation: min(max(el, -90), 90), distance: d))))]
        }
        let slots = stem.slots
        let k = stem.spreadPercent / 100
        let round = stemListener(group)
        return group.sources.enumerated().compactMap { i, id -> SourceUpdate? in
            guard i < slots.count, source(id) != nil else { return nil }
            let slot = slots[i]
            let p = slot.lfe ? Polar(azimuth: Self.wrap(az), elevation: -20, distance: d * 0.5)
                : Polar(azimuth: Self.wrap(az + slot.azimuth * k), elevation: min(max(el + slot.elevation, -90), 90), distance: d)
            return SourceUpdate(id: id, values: SourceValues(position: round.point(p)))
        }
    }

    /// What places a stem (see `placeStem`) keeping a bed's centre where it is: its group with the
    /// centre kept, then its channels' new positions.
    public func placingStem(_ group: SourceGroup, azimuth: Double? = nil, elevation: Double? = nil,
                            distance: Double? = nil) -> [Command] {
        let updates = placeStem(group, azimuth: azimuth, elevation: elevation, distance: distance)
        guard !updates.isEmpty else { return [] }
        var commands: [Command] = []
        if let centre = stemCentre(group), let stem = stemKeepingCentre(group, centre, after: updates), stem != group.stem {
            var g = group
            g.stem = stem
            commands.append(.setSourceGroup(group: g))
        }
        return commands + [.updateSources(updates: updates)]
    }

    /// The listener a bed's channels are placed round: the show's, moved to the bed's centre.
    func stemListener(_ group: SourceGroup) -> Listener {
        var l = system.listener
        if let c = stemCentre(group) { l.position = c }
        return l
    }

    /// The average position of a bed's full-range channels.
    func stemMean(_ group: SourceGroup, positions: [UUID: Position] = [:]) -> Position? {
        guard let stem = group.stem, !stem.isAmbisonic else { return nil }
        let slots = stem.slots
        let ps = group.sources.enumerated().compactMap { i, id -> Position? in
            guard i < slots.count, !slots[i].lfe else { return nil }
            return positions[id] ?? source(id)?.position
        }
        guard !ps.isEmpty else { return nil }
        let n = Double(ps.count)
        return Position(ps.map(\.x).reduce(0, +) / n, ps.map(\.y).reduce(0, +) / n, ps.map(\.z).reduce(0, +) / n)
    }

    /// A bed's centre, the point its channels sit round (the listener until it is moved). None for
    /// an ambisonic stem, whose field is always round the listener.
    public func stemCentre(_ group: SourceGroup) -> Position? {
        guard let stem = group.stem, !stem.isAmbisonic else { return nil }
        guard let o = stem.centreOffset, let m = stemMean(group) else { return system.listener.position }
        return Position(m.x - o.x, m.y - o.y, m.z - o.z).tidy
    }

    /// The stem with its centre kept at `centre` once its channels are at `updates`.
    public func stemKeepingCentre(_ group: SourceGroup, _ centre: Position, after updates: [SourceUpdate]) -> Stem? {
        guard var stem = group.stem, !stem.isAmbisonic else { return group.stem }
        var moved: [UUID: Position] = [:]
        for u in updates { if let p = u.values.position { moved[u.id] = p } }
        guard let m = stemMean(group, positions: moved) else { return stem }
        stem.centreOffset = Position(m.x - centre.x, m.y - centre.y, m.z - centre.z)
        return stem
    }

    /// Moves a whole bed so its centre is at `centre`: every channel, the LFE too, by the same amount.
    public func moveStem(_ group: SourceGroup, to centre: Position) -> [SourceUpdate] {
        guard let now = stemCentre(group) else { return [] }
        let d = Position(centre.x - now.x, centre.y - now.y, centre.z - now.z)
        return group.sources.compactMap { id in
            guard let s = source(id) else { return nil }
            let p = s.position
            return SourceUpdate(id: id, values: SourceValues(position: Position(p.x + d.x, p.y + d.y, p.z + d.z).tidy))
        }
    }

    /// A new multichannel source's channels and group: one source per channel on `inputs` (in channel
    /// order), facing ahead at `distance`, with these sends. Numbers follow the show's last source.
    public func makeStem(_ stem: Stem, inputs: [Int], name: String? = nil, distance: Double = 5,
                         sends: [GroupSend]) -> (sources: [Source], group: SourceGroup) {
        let slots = stem.slots
        let n = nextSourceGroupNumber
        let label = name ?? "\(stem.shortTitle) \(n)"
        var number = (show.sources.map(\.number).max() ?? 0) + 1
        var sources: [Source] = []
        let ahead = Polar(azimuth: 0, elevation: 0, distance: distance)
        for (i, slot) in slots.enumerated() where i < inputs.count {
            var s = Source(number: number, name: "\(label) \(slot.name)", input: inputs[i], position: point(ahead), sends: sends)
            if slot.lfe { s.lfeDB = 0; s.sends = [] }
            sources.append(s)
            number += 1
        }
        let group = SourceGroup(number: n, name: label, sources: sources.map(\.id), linked: !stem.isAmbisonic, stem: stem)
        // Place the channels with the group in a scratch copy of the show.
        var scratch = self
        scratch.show.sources += sources
        scratch.show.sourceGroups.append(group)
        let updates = scratch.placeStem(group, azimuth: 0, elevation: 0, distance: distance)
        for u in updates {
            if let i = sources.firstIndex(where: { $0.id == u.id }), let p = u.values.position { sources[i].position = p }
        }
        var placed = group
        placed.stem = scratch.stemKeepingCentre(group, system.listener.position, after: updates)
        return (sources, placed)
    }
}
