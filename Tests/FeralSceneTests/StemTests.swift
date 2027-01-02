import FeralScene
import Foundation
import XCTest

final class StemTests: XCTestCase {
    /// A ring of eight speakers round a listener at the origin, in one VBAP group, and the LFE sub.
    func ringShow() throws -> (ShowState, SpeakerGroup) {
        let listener = Listener(position: Position(0, 0, 0))
        var speakers: [Speaker] = []
        for k in 0..<8 {
            let p = listener.point(Polar(azimuth: Double(k) * 45, elevation: 0, distance: 6))
            speakers.append(Speaker(number: k + 1, output: k + 1, position: p))
        }
        var sub = Speaker(number: 9, output: 9, position: Position(0, -3, 0))
        sub.name = "Sub"
        speakers.append(sub)
        var system = SystemLayer(speakers: speakers)
        system.listener = listener
        system.lfeSpeakers = [sub.id]
        var state = ShowState(show: Show(name: "Stems"), system: system)
        let ring = SpeakerGroup(number: 1, name: "Ring", renderer: .vbap, speakers: speakers.prefix(8).map(\.id))
        try state.apply(.setGroup(group: ring))
        return (state, ring)
    }

    func add(_ stem: Stem, to state: inout ShowState, ring: SpeakerGroup, first input: Int = 1) throws -> SourceGroup {
        let made = state.makeStem(stem, inputs: Array(input..<(input + stem.channelCount)), sends: [GroupSend(group: ring.id)])
        for s in made.sources { try state.apply(.setSource(source: s)) }
        try state.apply(.setSourceGroup(group: made.group))
        return made.group
    }

    func testFormatsAndChannelOrders() {
        let bed = Stem(format: "5.1")
        XCTAssertEqual(bed.slots.map(\.name), ["L", "R", "C", "LFE", "Ls", "Rs"])
        XCTAssertEqual(Stem(format: "5.1", channelOrder: .film).slots.map(\.name), ["L", "C", "R", "Ls", "Rs", "LFE"])
        XCTAssertEqual(Stem(format: "7.1.4", channelOrder: .film).slots.map(\.name),
                       ["L", "C", "R", "Lss", "Rss", "Lrs", "Rrs", "Ltf", "Rtf", "Ltr", "Rtr", "LFE"])
        XCTAssertEqual(Stem(format: "7.1.4").channelCount, 12)
        XCTAssertEqual(Stem(format: "ambisonic", order: 1).slots.map(\.name), ["W", "Y", "Z", "X"])
        XCTAssertEqual(Stem(format: "ambisonic", order: 1, normalisation: .fuma).slots.map(\.name), ["W", "X", "Y", "Z"])
        XCTAssertEqual(Stem(format: "ambisonic", order: 3).channelCount, 16)
        XCTAssertFalse(Stem.beds.contains { $0.id == "2.0" }, "stereo has its own source")
        XCTAssertThrowsError(try Stem(format: "ambisonic", order: 2, normalisation: .fuma).check(members: 9, label: "x"))
        XCTAssertThrowsError(try Stem(format: "5.1").check(members: 5, label: "x"))
        XCTAssertThrowsError(try Stem(format: "9.9.9").check(members: 5, label: "x"))
    }

    func testDecoderKeepsAPlaneWavesEnergyFromEveryDirection() {
        for order in 1...3 {
            let d = Ambisonics.decoder(order: order)
            var low = 0.0, high = 0.0
            for i in 0..<400 {
                // Directions spread by another golden spiral, not the virtual speakers' own.
                let z = 1 - 2 * (Double(i) + 0.3) / 400, r = (1 - z * z).squareRoot(), a = 2.39996 * Double(i) + 0.7
                let y = Ambisonics.harmonics(order: order, x: r * cos(a), y: r * sin(a), z: z)
                let e = d.reduce(0.0) { acc, row in
                    let g = zip(row, y).reduce(0.0) { $0 + $1.0 * $1.1 }
                    return acc + g * g
                }
                let db = 10 * log10(e)
                low = min(low, db); high = max(high, db)
            }
            XCTAssertGreaterThan(low, -0.25, "order \(order)")
            XCTAssertLessThan(high, 0.25, "order \(order)")
        }
    }

    func testBedPlacesItsChannelsAndTurnsAsOne() throws {
        var (state, ring) = try ringShow()
        let g = try add(Stem(format: "5.1"), to: &state, ring: ring)
        let members = g.sources.map { state.source($0)! }
        XCTAssertEqual(members.map(\.input), [1, 2, 3, 4, 5, 6])
        XCTAssertEqual(state.polar(of: members[0].position).azimuth, 30, accuracy: 0.01, "L")
        XCTAssertEqual(state.polar(of: members[5].position).azimuth, -110, accuracy: 0.01, "Rs")
        XCTAssertEqual(state.stemFront(g)!.azimuth, 0, accuracy: 0.01)
        XCTAssertEqual(state.stemFront(g)!.distance, 5, accuracy: 0.01)
        // Turn it to face the left, at 8 m, then halve its spread.
        for c in state.placingStem(g, azimuth: 90, distance: 8) { try state.apply(c) }
        XCTAssertEqual(state.polar(of: state.source(g.sources[0])!.position).azimuth, 120, accuracy: 0.01)
        XCTAssertEqual(state.stemFront(state.sourceGroup(g.id)!)!.azimuth, 90, accuracy: 0.01)
        XCTAssertEqual(state.stemFront(state.sourceGroup(g.id)!)!.distance, 8, accuracy: 0.01)
        var narrow = state.sourceGroup(g.id)!
        narrow.stem!.spreadPercent = 50
        try state.apply(.setSourceGroup(group: narrow))
        for c in state.placingStem(narrow) { try state.apply(c) }
        XCTAssertEqual(state.polar(of: state.source(g.sources[4])!.position).azimuth, 145, accuracy: 0.01, "Ls at 90 + 110/2")
        XCTAssertEqual(state.stemFront(state.sourceGroup(g.id)!)!.azimuth, 90, accuracy: 0.01)
    }

    func testDualBandKeepsTheEnergyAndDefaultsOn() throws {
        for order in 1...3 {
            let w = Ambisonics.maxREWeights(order: order)
            let d = Ambisonics.dualBand(order: order)
            var above = 0.0, below = 0.0
            for l in 0...order {
                above += Double(2 * l + 1) * pow(w[l] * d[l].high, 2)
                below += Double(2 * l + 1) * pow(w[l] * d[l].low, 2)
            }
            XCTAssertEqual(above, below, accuracy: 1e-9, "order \(order): the same energy either side")
            // Below, every degree has the same weight.
            for l in 1...order { XCTAssertEqual(w[l] * d[l].low, w[0] * d[0].low, accuracy: 1e-9) }
        }
        XCTAssertTrue(Stem(format: Stem.ambisonicFormat).dualBand)
        XCTAssertEqual(Stem(format: Stem.ambisonicFormat).crossoverHz, 400)
        let old = try JSONDecoder().decode(Stem.self, from: Data(#"{"format":"ambisonic","order":2}"#.utf8))
        XCTAssertTrue(old.dualBand)
    }

    func testMovingABedMovesItsCentreAndKeepsItsShape() throws {
        var (state, ring) = try ringShow()
        let g = try add(Stem(format: "5.1"), to: &state, ring: ring)
        let listener = state.system.listener.position
        XCTAssertEqual(state.stemCentre(g)!, listener)
        let before = g.sources.map { state.source($0)!.position }
        try state.apply(.updateSources(updates: state.moveStem(g, to: Position(0, 0, 0))))
        let moved = state.sourceGroup(g.id)!
        let c = state.stemCentre(moved)!
        XCTAssertEqual(c.x, 0, accuracy: 1e-9); XCTAssertEqual(c.y, 0, accuracy: 1e-9); XCTAssertEqual(c.z, 0, accuracy: 1e-9)
        for (id, p) in zip(g.sources, before) {
            let q = state.source(id)!.position
            XCTAssertEqual(q.z, p.z - listener.z, accuracy: 1e-9, "every channel down by the same amount")
        }
        // Turning it keeps the new centre, and its channels stay 5 m from it.
        for cmd in state.placingStem(moved, azimuth: 90) { try state.apply(cmd) }
        let turned = state.sourceGroup(g.id)!
        let c2 = state.stemCentre(turned)!
        XCTAssertEqual(c2.z, 0, accuracy: 1e-3)
        XCTAssertEqual(state.stemFront(turned)!.azimuth, 90, accuracy: 0.01)
        XCTAssertEqual(state.stemFront(turned)!.distance, 5, accuracy: 0.01)
        let l = state.source(g.sources[0])!.position
        XCTAssertEqual(((l.x - c2.x) * (l.x - c2.x) + (l.y - c2.y) * (l.y - c2.y) + (l.z - c2.z) * (l.z - c2.z)).squareRoot(), 5, accuracy: 1e-3)
    }

    func testBedSharesItsLevelAndLFEPlaysOnlyIntoTheSubs() throws {
        var (state, ring) = try ringShow()
        let g = try add(Stem(format: "5.1"), to: &state, ring: ring)
        let lfe = g.sources[3]
        XCTAssertTrue(state.isStemLFE(lfe))
        XCTAssertTrue(state.isHiddenStemMember(lfe))
        let eq = SourceEQ(on: true, highPassHz: 100)
        try state.apply(.updateSources(updates: [SourceUpdate(id: g.sources[0], values: SourceValues(gainDB: -5, eq: eq))]))
        for id in g.sources { XCTAssertEqual(state.source(id)!.gainDB, -5) }
        XCTAssertEqual(state.source(g.sources[1])!.eq, eq)
        XCTAssertNil(state.source(lfe)!.eq, "the LFE channel keeps its own EQ")
        // Every channel's compressor and gate are linked in a ring.
        let links = g.sources.map { state.sourceConfig(state.source($0)!).link }
        XCTAssertEqual(links, [2, 3, 4, 5, 6, 1])
        var base = EngineConfig()
        base.inputs = 8; base.outputs = 9
        let c = state.engineConfig(base: base)
        try c.validate()
        let taps = try SpatialRenderer(config: c).allTaps
        let lfeTaps = taps[3]
        XCTAssertFalse(lfeTaps.isEmpty)
        XCTAssertTrue(lfeTaps.allSatisfy { $0.output == 8 }, "the LFE channel plays only on the sub")
        XCTAssertTrue(taps[0].allSatisfy { $0.output < 8 }, "L plays on the ring")
    }

    func testAmbisonicFieldPlaysFromItsDirectionAndTurnsWithItsHandle() throws {
        var (state, ring) = try ringShow()
        let g = try add(Stem(format: "ambisonic", order: 3), to: &state, ring: ring)
        XCTAssertEqual(g.sources.count, 16)
        XCTAssertFalse(state.isHiddenStemMember(g.sources[0]), "W is the handle")
        XCTAssertTrue(state.isHiddenStemMember(g.sources[1]))
        var base = EngineConfig()
        base.inputs = 16; base.outputs = 9
        // A plane wave from azimuth `from`, encoded; the speaker feeds it gives.
        func feeds(from: Double) throws -> [Double] {
            let c = state.engineConfig(base: base)
            try c.validate()
            let taps = try SpatialRenderer(config: c).allTaps
            let a = from * .pi / 180
            let y = Ambisonics.harmonics(order: 3, x: cos(a), y: sin(a), z: 0)
            var out = [Double](repeating: 0, count: 9)
            for (ch, t) in taps.enumerated() where ch < 16 {
                for tap in t { out[tap.output] += Double(tap.gain) * y[ch] }
            }
            return out
        }
        // Handle ahead: a wave from the left (90°) comes out loudest on speaker 3 (at 90°).
        var f = try feeds(from: 90)
        XCTAssertEqual(f.indices.max { abs(f[$0]) < abs(f[$1]) }, 2)
        let energy = f.reduce(0) { $0 + $1 * $1 }
        XCTAssertEqual(10 * log10(energy), 0, accuracy: 1.5, "about unity power")
        // Turning the handle to 90° turns the field: the same wave now comes from behind (180°).
        for c in state.placingStem(state.sourceGroup(g.id)!, azimuth: 90) { try state.apply(c) }
        f = try feeds(from: 90)
        XCTAssertEqual(f.indices.max { abs(f[$0]) < abs(f[$1]) }, 4)
        // Moving the handle re-renders every channel.
        let change = try state.apply(.updateSources(updates: [SourceUpdate(id: g.sources[0], values: SourceValues(
            position: state.point(Polar(azimuth: -90, elevation: 0, distance: 5))))]))
        guard case .sources(let ids) = change else { return XCTFail("\(change)") }
        XCTAssertEqual(Set(ids), Set(g.sources))
        XCTAssertNil(state.sourceConfig(state.source(g.sources[1])!).reverb, "only W feeds a room")
    }

    func testDirectDecoderOnASphereKeepsWEvenAndWavesWhereTheyCome() throws {
        // The Sphere layout preset: 26 speakers in rings, at 6 m round a listener 1.2 m up.
        let listener = Listener(position: Position(0, 0, 1.2))
        let slots = try LayoutPreset.slots(layers: "1@-90, 4@-45, 8@0, 8@35, 4@65, 1@90", centreFront: false)
        let speakers = slots.enumerated().map { k, s in
            Speaker(number: k + 1, output: k + 1, position: listener.point(Polar(azimuth: s.azimuth, elevation: s.elevation, distance: 6)))
        }
        var system = SystemLayer(speakers: speakers)
        system.listener = listener
        var state = ShowState(show: Show(name: "Sphere"), system: system)
        var sphere = SpeakerGroup(number: 1, name: "Sphere", renderer: .vbap, speakers: speakers.map(\.id))
        sphere.directAmbisonics = true
        try state.apply(.setGroup(group: sphere))
        let g = try add(Stem(format: "ambisonic", order: 3), to: &state, ring: sphere)
        var base = EngineConfig()
        base.inputs = 16; base.outputs = 26
        let taps = try SpatialRenderer(config: state.engineConfig(base: base)).allTaps
        // W alone (an omni): every speaker plays, within 5 dB, each ring alike.
        var w = [Double](repeating: 0, count: 26)
        for t in taps[0] { w[t.output] += Double(t.gain) }
        let db = w.map { 20 * log10(abs($0)) }
        XCTAssertLessThan(db.max()! - db.min()!, 5)
        for ring in [1..<5, 5..<13, 13..<21, 21..<25] {
            XCTAssertLessThan(db[ring].max()! - db[ring].min()!, 0.1, "ring \(ring)")
        }
        // A plane wave comes out loudest on the speaker it comes from, at about unity power.
        for k in [5, 9, 14, 25] {
            let d = listener.polar(of: speakers[k].position)
            let az = d.azimuth * .pi / 180, el = d.elevation * .pi / 180
            let y = Ambisonics.harmonics(order: 3, x: cos(el) * cos(az), y: cos(el) * sin(az), z: sin(el))
            var out = [Double](repeating: 0, count: 26)
            for (ch, t) in taps.enumerated() where ch < 16 { for tap in t { out[tap.output] += Double(tap.gain) * y[ch] } }
            XCTAssertEqual(out.indices.max { out[$0] < out[$1] }, k, "speaker \(k + 1)")
            XCTAssertEqual(10 * log10(out.reduce(0) { $0 + $1 * $1 }), 0, accuracy: 1.5)
        }
        // Turning the field by 45° to the left: a wave from 22.5° now comes from 67.5°.
        for c in state.placingStem(state.sourceGroup(g.id)!, azimuth: 45) { try state.apply(c) }
        let turned = try SpatialRenderer(config: state.engineConfig(base: base)).allTaps
        let a = 22.5 * Double.pi / 180
        let y = Ambisonics.harmonics(order: 3, x: cos(a), y: sin(a), z: 0)
        var out = [Double](repeating: 0, count: 26)
        for (ch, t) in turned.enumerated() where ch < 16 { for tap in t { out[tap.output] += Double(tap.gain) * y[ch] } }
        XCTAssertEqual(listener.polar(of: speakers[out.indices.max { out[$0] < out[$1] }!].position).azimuth, 67.5, accuracy: 0.1)
    }

    func testRemovingAChannelLeavesAPlainGroup() throws {
        var (state, ring) = try ringShow()
        let g = try add(Stem(format: "quad"), to: &state, ring: ring)
        try state.apply(.removeSource(id: g.sources[1]))
        XCTAssertNil(state.sourceGroup(g.id)!.stem)
        XCTAssertEqual(state.sourceGroup(g.id)!.sources.count, 3)
    }

    func testStemChannelsShareTheirSends() throws {
        var (state, ring) = try ringShow()
        let g = try add(Stem(format: "5.1"), to: &state, ring: ring)
        let other = SpeakerGroup(number: 2, name: "Other", renderer: .dbap, speakers: [state.system.speakers[0].id])
        try state.apply(.setGroup(group: other))
        let sends = [GroupSend(group: ring.id, gainDB: -3), GroupSend(group: other.id)]
        try state.apply(.updateSources(updates: [SourceUpdate(id: g.sources[0], values: SourceValues(sends: sends))]))
        for (i, id) in g.sources.enumerated() {
            XCTAssertEqual(state.source(id)!.sends, i == 3 ? [] : sends, "channel \(i)")
        }
    }

    func testStereoSidesShareTheirSends() throws {
        var (state, ring) = try ringShow()
        let l = Source(number: 1, input: 1, position: Position(-1, 5, 1)), r = Source(number: 2, input: 2, position: Position(1, 5, 1))
        for x in [l, r] { try state.apply(.setSource(source: x)) }
        try state.apply(.setSourceGroup(group: SourceGroup(number: 1, name: "St", sources: [l.id, r.id], stereo: true)))
        let sends = [GroupSend(group: ring.id, gainDB: -6)]
        try state.apply(.updateSources(updates: [SourceUpdate(id: r.id, values: SourceValues(sends: sends))]))
        XCTAssertEqual(state.source(l.id)!.sends, sends)
    }

    func testResetClearsMultichannelSources() throws {
        var (state, ring) = try ringShow()
        _ = try add(Stem(format: "7.1.4"), to: &state, ring: ring)
        _ = try add(Stem(format: "ambisonic", order: 1), to: &state, ring: ring, first: 13)
        try state.apply(.resetShow(keepSpeakers: true))
        XCTAssertTrue(state.show.sources.isEmpty)
        XCTAssertTrue(state.show.sourceGroups.isEmpty)
        XCTAssertFalse(state.system.speakers.isEmpty)
    }

    func testStemRoundTripsThroughJSON() throws {
        let g = SourceGroup(number: 1, name: "Amb", sources: [UUID()], stem: Stem(format: "ambisonic", order: 2, normalisation: .n3d, roll: 10))
        let back = try JSONDecoder().decode(SourceGroup.self, from: JSONEncoder().encode(g))
        XCTAssertEqual(back, g)
        let old = try JSONDecoder().decode(SourceGroup.self, from: Data(#"{"id":"\#(UUID().uuidString)","sources":[]}"#.utf8))
        XCTAssertNil(old.stem)
    }
}
