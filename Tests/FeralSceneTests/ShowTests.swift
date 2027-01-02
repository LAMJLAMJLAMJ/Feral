import FeralScene
import Foundation
import XCTest

final class ShowTests: XCTestCase {
    /// A milestone 2 engine.json layout: two Delay pairs, a DBAP top, a sub on the LFE send.
    let layout = """
    {
      "inputs": 3, "outputs": 6,
      "speakers": [
        { "output": 1, "name": "L", "position": [-4, 0, 5] },
        { "output": 2, "name": "R", "position": [4, 0, 5], "delayMS": 1.5, "trimDB": -3, "invert": true },
        { "output": 3, "position": [-4, 10, 5] },
        { "output": 4, "position": [4, 10, 5], "eq": [{ "type": "peak", "hz": 2000, "gainDB": -4 }], "limiterDB": -2 },
        { "output": 5, "position": [0, 5, 8] },
        { "output": 6, "name": "Sub", "position": [0, 0, 0] }
      ],
      "groups": [
        { "name": "Main", "renderer": "delay", "speakers": "1-2, 3-4", "weightsDB": { "3": -3 } },
        { "name": "Top", "renderer": "dbap", "speakers": 5 }
      ],
      "lfeOutputs": "6",
      "sources": [
        { "input": 1, "position": [0, 2, 1.6] },
        { "input": 2, "name": "Vox", "position": [-2, 1], "groups": { "Main": -2 }, "lfeDB": -6 },
        { "input": 3, "name": "Keys", "position": [3, 1, 1], "gainDB": -4, "groups": ["Top"] }
      ]
    }
    """

    func config() throws -> EngineConfig {
        let c = try JSONDecoder().decode(EngineConfig.self, from: Data(layout.utf8))
        try c.validate()
        return c
    }

    func imported() throws -> ShowState { try ShowState.importing(try config(), name: "Test") }

    func temporaryPackage() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("Test.feralshow")
    }

    // MARK: Source groups

    func testSourceGroupsActLikeVCAs() throws {
        var state = try imported()
        let vox = state.show.sources[1], keys = state.show.sources[2]
        let group = SourceGroup(number: 1, name: "Band", sources: [vox.id, keys.id], gainDB: -6)
        let change = try state.apply(.setSourceGroup(group: group))
        XCTAssertEqual(change, .sources([vox.id, keys.id]))
        XCTAssertEqual(state.sourceConfig(state.source(keys.id)!).gainDB, -10, "the group's gain adds to the source's")
        XCTAssertFalse(state.sourceConfig(state.source(vox.id)!).mute)
        var muted = group
        muted.mute = true
        try state.apply(.setSourceGroup(group: muted))
        XCTAssertTrue(state.sourceConfig(state.source(vox.id)!).mute, "a muted group mutes its members")
        XCTAssertFalse(state.sourceConfig(state.show.sources[0]).mute, "sources outside it play on")
        try state.apply(.removeSource(id: keys.id))
        XCTAssertEqual(state.show.sourceGroups[0].sources, [vox.id], "a deleted source leaves its groups")
        XCTAssertThrowsError(try state.apply(.setSourceGroup(group: SourceGroup(number: 2, name: "X", sources: [UUID()]))))
        try state.apply(.removeSourceGroup(id: group.id))
        XCTAssertEqual(state.sourceConfig(state.source(vox.id)!).gainDB, vox.gainDB)

        let json = try JSONEncoder().encode(Command.setSourceGroup(group: group))
        XCTAssertEqual(try JSONDecoder().decode(Command.self, from: json), .setSourceGroup(group: group))
    }

    func testResetEverything() throws {
        var state = try imported()
        XCTAssertFalse(state.show.sources.isEmpty)
        var kept = state
        XCTAssertEqual(try kept.apply(.resetShow(keepSpeakers: true)), .layout(crossfade: true))
        XCTAssertTrue(kept.show.sources.isEmpty && kept.show.snapshots.isEmpty && kept.show.cues.isEmpty && kept.show.rooms.isEmpty)
        XCTAssertEqual(kept.show.groups, state.show.groups)
        XCTAssertEqual(kept.system, state.system)
        XCTAssertEqual(kept.show.name, "Test")
        try state.apply(.resetShow(keepSpeakers: false))
        XCTAssertEqual(state, ShowState(show: Show(name: "Test")))
        // It journals and replays like any command.
        let data = try JSONEncoder().encode(Command.resetShow(keepSpeakers: true))
        XCTAssertEqual(try JSONDecoder().decode(Command.self, from: data), .resetShow(keepSpeakers: true))
    }

    func testPolarRoundTrip() {
        let p = Position(-3, 4, 0)
        XCTAssertEqual(p.polar.azimuth, atan2(3.0, 4.0) * 180 / .pi, accuracy: 1e-9, "positive azimuth is to the left (-x)")
        XCTAssertEqual(p.polar.distance, 5, accuracy: 1e-9)
        let back = Position(p.polar)
        XCTAssertEqual(back.x, -3, accuracy: 1e-9)
        XCTAssertEqual(back.y, 4, accuracy: 1e-9)
        XCTAssertEqual(Position(Polar(azimuth: 0, elevation: 90, distance: 2)).z, 2, accuracy: 1e-9)
    }

    func testDeletingTheLastGroupLeavesAValidLayout() throws {
        var state = ShowState(show: Show(name: "D"), system: SystemLayer(speakers: [
            Speaker(number: 1, output: 1, position: Position(-4, 0, 5)), Speaker(number: 2, output: 2, position: Position(4, 0, 5)),
        ]))
        let g = SpeakerGroup(number: 1, name: "Main", renderer: .delay, speakers: state.system.speakers.map(\.id))
        try state.apply(.setGroup(group: g))
        try state.apply(.setSource(source: Source(number: 1, input: 1, position: Position(0, 2, 1.6))))
        try state.engineConfig(base: EngineConfig()).validate()
        try state.apply(.removeGroup(id: g.id))
        let config = state.engineConfig(base: EngineConfig())
        XCTAssertTrue(config.groups.isEmpty)
        XCTAssertTrue(config.sources.isEmpty, "with no group the sources play nothing")
        XCTAssertNoThrow(try config.validate())
        XCTAssertTrue(try Routing.silent(inputs: 2, outputs: 2).gains.allSatisfy { $0 == 0 })
    }

    func testListenerIsTheDefaultVBAPReference() throws {
        var state = ShowState(show: Show(name: "V"), system: SystemLayer(speakers: [
            Speaker(number: 1, output: 1, position: Position(-4, 0, 5)), Speaker(number: 2, output: 2, position: Position(4, 4, 5)),
        ]))
        XCTAssertEqual(state.system.listener.position, Position(0, 2, 1.2), "no listener saved: the speakers' centre at ear height")
        let ring = SpeakerGroup(number: 1, name: "Ring", renderer: .vbap, speakers: state.system.speakers.map(\.id))
        try state.apply(.setGroup(group: ring))
        XCTAssertEqual(state.engineConfig(base: EngineConfig()).groups[0].reference, Position(0, 2, 1.2))
        let change = try state.apply(.setListener(listener: Listener(position: Position(1, 3, 1.5))))
        XCTAssertEqual(change, .layout(crossfade: true), "moving the listener moves the VBAP panning")
        XCTAssertEqual(state.engineConfig(base: EngineConfig()).groups[0].reference, Position(1, 3, 1.5))
        var own = ring
        own.reference = Position(0, 0, 3)
        try state.apply(.setGroup(group: own))
        XCTAssertEqual(state.engineConfig(base: EngineConfig()).groups[0].reference, Position(0, 0, 3), "a group's own reference wins")
    }

    func testStereoSpacing() throws {
        var state = ShowState(show: Show(name: "S"))
        try state.apply(.setListener(listener: Listener(position: Position(0, 0, 0))))
        let l = Source(number: 1, input: 1, position: state.point(Polar(azimuth: 20, elevation: 0, distance: 5)))
        let r = Source(number: 2, input: 2, position: state.point(Polar(azimuth: 0, elevation: 0, distance: 5)))
        try state.apply(.setSource(source: l))
        try state.apply(.setSource(source: r))
        let g = SourceGroup(number: 1, name: "St", sources: [l.id, r.id], stereo: true)
        try state.apply(.setSourceGroup(group: g))
        XCTAssertEqual(state.spacing(of: g)!, 20, accuracy: 0.01)
        try state.apply(.updateSources(updates: state.setSpacing(g, to: 60)))
        XCTAssertEqual(state.spacing(of: g)!, 60, accuracy: 0.01)
        XCTAssertEqual(state.polar(of: state.source(l.id)!.position).azimuth, 40, accuracy: 0.01, "spread round the middle (10°)")
        XCTAssertEqual(state.polar(of: state.source(r.id)!.position).azimuth, -20, accuracy: 0.01)
        try state.apply(.updateSources(updates: state.setSpacing(g, to: 0)))
        XCTAssertEqual(state.spacing(of: g)!, 0, accuracy: 0.01, "on top of each other")
    }

    func testStereoPairsShareLevelEQAndCompressor() throws {
        var state = ShowState(show: Show(name: "S"))
        let l = Source(number: 1, input: 1, position: Position(-1, 5, 1))
        let r = Source(number: 2, input: 2, position: Position(1, 5, 1))
        let other = Source(number: 3, input: 3, position: Position(0, 5, 1))
        for s in [l, r, other] { try state.apply(.setSource(source: s)) }
        try state.apply(.setSourceGroup(group: SourceGroup(number: 1, name: "St", sources: [l.id, r.id], stereo: true)))
        // A stereo pair can be in another group too.
        try state.apply(.setSourceGroup(group: SourceGroup(number: 2, name: "Band", sources: [r.id, other.id], gainDB: -3)))
        let eq = SourceEQ(on: true, highPassHz: 80, midDB: -4)
        let comp = Compressor(on: true, thresholdDB: -18, ratio: 4)
        let change = try state.apply(.updateSources(updates: [
            SourceUpdate(id: r.id, values: SourceValues(gainDB: -6, mute: true, eq: eq, compressor: comp, trimDB: 4,
                                                        invert: true, delayMS: 12.5)),
        ]))
        XCTAssertEqual(change, .sources([r.id, l.id]))
        for id in [l.id, r.id] {
            let s = state.source(id)!
            XCTAssertEqual(s.trimDB, 4)
            XCTAssertTrue(s.invert)
            XCTAssertEqual(s.delayMS, 12.5)
            XCTAssertEqual(s.gainDB, -6)
            XCTAssertTrue(s.mute)
            XCTAssertEqual(s.eq, eq)
            XCTAssertEqual(s.compressor, comp)
        }
        // Position is the pair's own business per side.
        try state.apply(.updateSources(updates: [SourceUpdate(id: l.id, values: SourceValues(position: Position(-2, 5, 1)))]))
        XCTAssertEqual(state.source(r.id)!.position, Position(1, 5, 1))
        XCTAssertNil(state.source(other.id)!.eq)
        // The renderer links each side's compressor to the other's input.
        XCTAssertEqual(state.sourceConfig(state.source(l.id)!).link, 2)
        XCTAssertEqual(state.sourceConfig(state.source(r.id)!).link, 1)
        XCTAssertNil(state.sourceConfig(state.source(other.id)!).link)
        XCTAssertEqual(state.sourceConfig(state.source(r.id)!).gainDB, -9, "the other group's gain still adds")
        XCTAssertEqual(state.sourceConfig(state.source(l.id)!).delayMS, 12.5)
        XCTAssertThrowsError(try state.apply(.updateSources(updates: [
            SourceUpdate(id: other.id, values: SourceValues(delayMS: 1500)),
        ])), "input delay is at most 1000 ms")
        // Out-of-range values are refused.
        XCTAssertThrowsError(try state.apply(.updateSources(updates: [
            SourceUpdate(id: other.id, values: SourceValues(compressor: Compressor(ratio: 0.5))),
        ])))
        // Shows round-trip with the new fields.
        let data = try JSONEncoder().encode(state.show)
        XCTAssertEqual(try JSONDecoder().decode(Show.self, from: data).sources, state.show.sources)
    }

    func testMultibandCompressorSettings() throws {
        var c = Compressor(on: true, multiband: true)
        XCTAssertEqual(c.bands.count, 3)
        let p = InputParams(eq: nil, compressor: c, link: nil, sampleRate: 48_000)
        XCTAssertTrue(p.multiband)
        XCTAssertEqual(p.crossover.count, 9)
        XCTAssertEqual(p.bands.count, 3)
        // A compressor saved before multiband reads as single band.
        let old = try JSONDecoder().decode(Compressor.self, from: Data(#"{"on":true,"thresholdDB":-10}"#.utf8))
        XCTAssertFalse(old.multiband)
        XCTAssertEqual(old.bands, Compressor.defaultBands)
        try c.check("t")
        c.crossoverHighHz = 300
        XCTAssertThrowsError(try c.check("t"), "the upper crossover must be an octave above the lower")
    }

    func testANewListenerFacesTheStage() throws {
        let state = ShowState(show: Show(name: "L"))
        XCTAssertEqual(state.system.listener.facing, 180)
        // Positive azimuth (left) is to the left on the plan: towards -x.
        XCTAssertLessThan(state.point(Polar(azimuth: 15, elevation: 0, distance: 5)).x, state.system.listener.position.x)
    }

    func testAnglesAreFromTheListener() throws {
        var state = ShowState(show: Show(name: "L"))
        // The listener 10 m out at ear height, facing back towards the stage at y = 0.
        try state.apply(.setListener(listener: Listener(position: Position(0, 10, 1.5), facing: 180)))
        let ahead = state.polar(of: Position(0, 0, 1.5))
        XCTAssertEqual(ahead.azimuth, 0, accuracy: 1e-9, "the stage is straight ahead")
        XCTAssertEqual(ahead.distance, 10, accuracy: 1e-9)
        XCTAssertEqual(ahead.elevation, 0, accuracy: 1e-9)
        // Facing the stage (up the plan), the listener's left is -x, to the left on the plan.
        XCTAssertEqual(state.polar(of: Position(-5, 10, 1.5)).azimuth, 90, accuracy: 1e-9)
        XCTAssertEqual(state.polar(of: Position(5, 10, 1.5)).azimuth, -90, accuracy: 1e-9)
        let p = state.point(Polar(azimuth: 90, elevation: 0, distance: 5))
        XCTAssertEqual(p.x, -5, accuracy: 0.001)
        XCTAssertEqual(p.y, 10, accuracy: 0.001)
        XCTAssertEqual(p.z, 1.5, accuracy: 0.001)
        let json = try JSONEncoder().encode(state.system)
        XCTAssertEqual(try JSONDecoder().decode(SystemLayer.self, from: json).listener.facing, 180)
    }

    func testMovingAGroupKeepsItsShape() throws {
        var state = ShowState(show: Show(name: "G"))
        try state.apply(.setListener(listener: Listener(position: Position(0, 0, 0))))
        let a = Source(number: 1, input: 1, position: Position(-1, 10, 0))
        let b = Source(number: 2, input: 2, position: Position(1, 10, 0))
        try state.apply(.setSource(source: a))
        try state.apply(.setSource(source: b))
        let g = SourceGroup(number: 1, name: "Pair", sources: [a.id, b.id])
        try state.apply(.setSourceGroup(group: g))
        XCTAssertEqual(state.centre(of: g), Position(0, 10, 0))

        // Turn the pair 90 degrees to the left: the centre goes to (-10, 0), the pair stays 2 m apart.
        try state.apply(.updateSources(updates: state.moveGroup(g, azimuth: 90)))
        let c = state.centre(of: g)!
        XCTAssertEqual(c.polar.azimuth, 90, accuracy: 0.01)
        let pa = state.source(a.id)!.position, pb = state.source(b.id)!.position
        XCTAssertEqual(hypot(pa.x - pb.x, pa.y - pb.y), 2, accuracy: 0.01)

        // Twice the distance.
        let before = state.centre(of: g)!.polar.distance
        try state.apply(.updateSources(updates: state.moveGroup(g, distance: before * 2)))
        XCTAssertEqual(state.centre(of: g)!.polar.distance, before * 2, accuracy: 0.01)

        // Up 30 degrees.
        try state.apply(.updateSources(updates: state.moveGroup(g, elevation: 30)))
        XCTAssertEqual(state.source(a.id)!.position.polar.elevation, 30, accuracy: 0.01)

        // Dragging one member of a linked group moves the other by the same amount.
        let start = state.source(b.id)!.position
        XCTAssertEqual(state.linkedPartners(of: a.id), [b.id])
        let from = state.source(a.id)!.position
        let to = Position(from.x + 1, from.y - 2, from.z)
        try state.apply(.updateSources(updates: state.moveTogether(a.id, from: from, to: to, starts: [b.id: start])))
        XCTAssertEqual(state.source(b.id)!.position.x, start.x + 1, accuracy: 0.001)
        XCTAssertEqual(state.source(b.id)!.position.y, start.y - 2, accuracy: 0.001)
    }

    // MARK: The show and the renderer

    /// A show imported from engine.json renders exactly what engine.json did.
    func testImportedShowRendersTheSameTaps() throws {
        let original = try config()
        let state = try imported()
        XCTAssertEqual(state.system.speakers.count, 6)
        XCTAssertEqual(state.show.groups.map(\.name), ["Main", "Top"])
        XCTAssertEqual(state.show.sources[0].sends.count, 2, "no groups listed means every group")
        XCTAssertEqual(state.show.sources[1].sends.map(\.gainDB), [-2])
        XCTAssertEqual(state.system.lfeSpeakers.count, 1)
        let rebuilt = state.engineConfig(base: original)
        XCTAssertNoThrow(try rebuilt.validate())
        let a = try SpatialRenderer(config: original).allTaps
        let b = try SpatialRenderer(config: rebuilt).allTaps
        XCTAssertEqual(a.count, b.count)
        for (x, y) in zip(a, b) {
            XCTAssertEqual(x.sorted { ($0.output, $0.group) < ($1.output, $1.group) },
                           y.sorted { ($0.output, $0.group) < ($1.output, $1.group) })
        }
    }

    /// Updating one source in the renderer gives the taps a fresh renderer would.
    func testRendererUpdateMatchesARebuild() throws {
        var state = try imported()
        let base = try config()
        let r = try SpatialRenderer(config: state.engineConfig(base: base))
        let vox = state.show.sources[1].id
        let main = state.show.groups[0].id, top = state.show.groups[1].id
        let change = try state.apply(.updateSources(updates: [SourceUpdate(id: vox, values: SourceValues(
            position: Position(3, 6, 2), gainDB: -6, sends: [GroupSend(group: main, gainDB: 0), GroupSend(group: top, gainDB: -3)]))]))
        XCTAssertEqual(change, .sources([vox]))
        r.update(source: 1, to: state.sourceConfig(state.show.sources[1]))
        let fresh = try SpatialRenderer(config: state.engineConfig(base: base))
        XCTAssertEqual(r.allTaps, fresh.allTaps)
        XCTAssertEqual(r.allTaps[1].filter { $0.group == "Top" }.count, 1)
    }

    // MARK: The package and the journal

    func testSaveAndLoadThePackage() throws {
        var state = try imported()
        try state.apply(.captureSnapshot(capture: SnapshotCapture(number: 1, name: "Top", fadeSeconds: 2, curve: .sCurve)))
        try state.apply(.setCue(cue: Cue(number: "1.5", name: "Open", snapshot: state.show.snapshots[0].id, autoFollow: true)))
        let url = temporaryPackage()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try ShowFile.save(state, to: url)
        let opened = try ShowFile.load(url)
        XCTAssertEqual(opened.state, state)
        XCTAssertEqual(opened.replayed, 0)
        XCTAssertTrue(FileManager.default.fileExists(atPath: ShowFile.journalURL(url).path))
    }

    /// Changes since the last save come back from the journal; a line cut short by a crash is skipped.
    func testJournalReplaysUnsavedChanges() throws {
        let saved = try imported()
        let url = temporaryPackage()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try ShowFile.save(saved, to: url)

        var live = saved
        let vox = live.show.sources[1].id
        let commands: [Command] = [
            .updateSources(updates: [SourceUpdate(id: vox, values: SourceValues(position: Position(1, 1, 1)))]),
            .updateSources(updates: [SourceUpdate(id: vox, values: SourceValues(position: Position(2, 3, 1.5), mute: true))]),
            .captureSnapshot(capture: SnapshotCapture(number: 1, name: "After the move")),
            .renameShow(name: "Renamed"),
        ]
        let journal = try Journal(package: url)
        for (n, c) in commands.enumerated() {
            try live.apply(c)
            try journal.append([JournalEntry(seq: n + 1, origin: "test", command: c)])
        }
        // A crash in the middle of writing a line.
        let h = try FileHandle(forWritingTo: ShowFile.journalURL(url))
        _ = try h.seekToEnd()
        try h.write(contentsOf: Data(#"{"seq":5,"command":{"updateSou"#.utf8))
        try h.close()

        let opened = try ShowFile.load(url)
        XCTAssertEqual(opened.replayed, 4)
        XCTAssertEqual(opened.problems.count, 1)
        XCTAssertEqual(opened.state, live)
        XCTAssertEqual(opened.state.source(vox)?.position, Position(2, 3, 1.5))

        // Saving takes the journal's changes into the files and empties it.
        try ShowFile.save(opened.state, to: url)
        journal.reopen()
        let again = try ShowFile.load(url)
        XCTAssertEqual(again.replayed, 0)
        XCTAssertEqual(again.state, live)
    }

    func testNeighbouringMovesShareOneJournalLine() {
        let a = UUID(), b = UUID()
        func move(_ id: UUID, _ x: Double, mute: Bool? = nil) -> Command {
            .updateSources(updates: [SourceUpdate(id: id, values: SourceValues(position: Position(x, 0, 0), mute: mute))])
        }
        let entries = [move(a, 1), move(a, 2, mute: true), move(b, 5), .renameShow(name: "x"), move(a, 3)].enumerated()
            .map { JournalEntry(seq: $0.offset + 1, origin: "test", command: $0.element) }
        let c = JournalEntry.coalesce(entries)
        XCTAssertEqual(c.count, 3)
        XCTAssertEqual(c[0].seq, 3)
        XCTAssertEqual(c[0].command, .updateSources(updates: [
            SourceUpdate(id: a, values: SourceValues(position: Position(2, 0, 0), mute: true)),
            SourceUpdate(id: b, values: SourceValues(position: Position(5, 0, 0))),
        ]))
        XCTAssertEqual(c[2].command, move(a, 3))
    }

    /// With no show yet, engine.json's layout becomes one (and the path defaults next to engine.json).
    func testOpeningForAConfigWithNoShowImportsIt() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let configURL = folder.appendingPathComponent("engine.json")
        var c = try config()
        XCTAssertEqual(ShowFile.url(for: c, configURL: configURL).path, folder.appendingPathComponent("Shows/Default.feralshow").path)
        let opened = try ShowFile.open(for: c, configURL: configURL)
        XCTAssertFalse(opened.exists)
        XCTAssertEqual(opened.state.show.sources.count, 3)
        XCTAssertEqual(opened.state.show.name, "Default")
        try ShowFile.save(opened.state, to: opened.url)
        XCTAssertTrue(try ShowFile.open(for: c, configURL: configURL).exists)
        c.show = "Other.feralshow"
        XCTAssertEqual(ShowFile.url(for: c, configURL: configURL).path, folder.appendingPathComponent("Other.feralshow").path)
        c.show = "/Volumes/Show/Tour.feralshow"
        XCTAssertEqual(ShowFile.url(for: c, configURL: configURL).path, "/Volumes/Show/Tour.feralshow")
    }

    /// The example in the repository loads and renders, and its cues run in number order.
    func testExampleShow() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let configURL = root.appendingPathComponent("examples/stage-test.json")
        let config = try EngineConfig.load(from: configURL)
        let opened = try ShowFile.open(for: config, configURL: configURL)
        XCTAssertTrue(opened.exists)
        XCTAssertEqual(opened.replayed, 0, "the example's journal should be empty in the repository")
        let s = opened.state
        XCTAssertEqual(s.system.speakers.count, 26)
        XCTAssertEqual(s.show.sources.count, 2)
        XCTAssertEqual(s.orderedCues.map(\.number), ["1", "2", "3", "3.5", "4"])
        let rendered = s.engineConfig(base: config)
        XCTAssertNoThrow(try rendered.validate())
        XCTAssertGreaterThan(try SpatialRenderer(config: rendered).makeState().tapCount, 20)
    }

    // MARK: Commands

    func testBadCommandsChangeNothing() throws {
        var state = try imported()
        let before = state
        let vox = state.show.sources[1].id
        XCTAssertThrowsError(try state.apply(.updateSources(updates: [SourceUpdate(id: UUID(), values: SourceValues(gainDB: 0))])))
        XCTAssertThrowsError(try state.apply(.updateSources(updates: [
            SourceUpdate(id: vox, values: SourceValues(gainDB: -3)),
            SourceUpdate(id: vox, values: SourceValues(sends: [GroupSend(group: UUID())])),
        ])), "a send to a group that does not exist")
        XCTAssertThrowsError(try state.apply(.updateSources(updates: [SourceUpdate(id: vox, values: SourceValues(position: Position(.nan, 0, 0)))])))
        XCTAssertThrowsError(try state.apply(.setCue(cue: Cue(number: "1", snapshot: UUID()))))
        XCTAssertThrowsError(try state.apply(.setCue(cue: Cue(number: "one"))))
        var clash = state.show.sources[0]
        clash.id = UUID()
        clash.number = 9
        XCTAssertThrowsError(try state.apply(.setSource(source: clash)), "two sources on one input")
        var group = state.show.groups[1]
        group.speakers.append(UUID())
        XCTAssertThrowsError(try state.apply(.setGroup(group: group)), "a speaker that does not exist")
        XCTAssertEqual(state, before)
    }

    func testWhatEachCommandNeedsRebuilt() throws {
        var state = try imported()
        let vox = state.show.sources[1]
        XCTAssertEqual(try state.apply(.updateSources(updates: [SourceUpdate(id: vox.id, values: SourceValues(width: 30))])), .sources([vox.id]))
        var renamed = vox
        renamed.name = "Lead"
        XCTAssertEqual(try state.apply(.setSource(source: renamed)), .sources([vox.id]))
        var moved = state.system.speakers[0]
        moved.position.x = -5
        XCTAssertEqual(try state.apply(.setSpeaker(speaker: moved)), .layout(crossfade: false))
        var a = state.system.speakers[1], b = state.system.speakers[2]
        a.delayMS = 3; b.delayMS = 3; b.mute = true
        XCTAssertEqual(try state.apply(.setSpeakers(speakers: [a, b])), .layout(crossfade: false))
        XCTAssertEqual(state.speaker(a.id)?.delayMS, 3)
        XCTAssertEqual(state.speaker(b.id)?.mute, true)
        XCTAssertEqual(try state.apply(.setSpeakers(speakers: [])), .none)
        XCTAssertEqual(try state.apply(.removeGroup(id: state.show.groups[1].id)), .layout(crossfade: true))
        XCTAssertTrue(state.show.sources.allSatisfy { $0.sends.allSatisfy { s in state.group(s.group) != nil } },
                      "removing a group removes the sends to it")
        XCTAssertEqual(try state.apply(.renameShow(name: "x")), .none)
        try state.apply(.removeSpeaker(id: state.system.lfeSpeakers[0]))
        XCTAssertTrue(state.system.lfeSpeakers.isEmpty)
        XCTAssertNil(state.sourceConfig(state.show.sources[1]).lfeDB, "no LFE speakers, so no LFE send")
    }

    func testSnapshotsStoreOnlyTheirScope() throws {
        var state = try imported()
        let vox = state.show.sources[1].id, keys = state.show.sources[2].id
        try state.apply(.captureSnapshot(capture: SnapshotCapture(number: 1, name: "Pos", sources: [vox], fields: [.position, .mute])))
        let snap = try XCTUnwrap(state.show.snapshots.first)
        XCTAssertEqual(snap.sources.map(\.id), [vox])
        XCTAssertEqual(snap.sources[0].values, SourceValues(position: Position(-2, 1, 0), mute: false))
        // Storing again into the same id replaces it rather than adding one.
        try state.apply(.updateSources(updates: [SourceUpdate(id: vox, values: SourceValues(position: Position(0, 4, 0)))]))
        try state.apply(.captureSnapshot(capture: SnapshotCapture(id: snap.id, number: 1, name: "Pos", sources: [vox, keys])))
        XCTAssertEqual(state.show.snapshots.count, 1)
        XCTAssertEqual(state.show.snapshots[0].sources.count, 2)
        XCTAssertEqual(state.show.snapshots[0].sources[0].values.position, Position(0, 4, 0))
        XCTAssertEqual(state.show.snapshots[0].sources[1].values.lfeOff, true, "Keys has no LFE send, and the snapshot says so")
        // Removing the snapshot leaves its cues as markers.
        try state.apply(.setCue(cue: Cue(number: "1", snapshot: snap.id)))
        try state.apply(.removeSnapshot(id: snap.id))
        XCTAssertNil(state.show.cues[0].snapshot)
    }

    func testSnapshotsStoreProcessingAndCanChangeWhatTheyStore() throws {
        var state = try imported()
        let vox = state.show.sources[1].id
        let eq = SourceEQ(on: true, highPassHz: 80, midDB: -4)
        let comp = Compressor(on: true, thresholdDB: -18, ratio: 4)
        try state.apply(.updateSources(updates: [SourceUpdate(id: vox, values: SourceValues(
            eq: eq, compressor: comp, trimDB: 3, invert: true, delayMS: 12))]))
        try state.apply(.captureSnapshot(capture: SnapshotCapture(number: 1, name: "All", sources: [vox])))
        var snap = try XCTUnwrap(state.show.snapshots.first)
        let v = snap.sources[0].values
        XCTAssertEqual(v.eq, eq)
        XCTAssertEqual(v.compressor, comp)
        XCTAssertEqual(v.trimDB, 3)
        XCTAssertEqual(v.invert, true)
        XCTAssertEqual(v.delayMS, 12)
        XCTAssertEqual(state.fields(of: snap), Set(SnapshotField.allCases).subtracting([.rooms]), "every field (this show has no rooms)")

        // Turning a field off drops it; turning it on stores it from the source as it is now.
        snap = state.snapshot(snap, storing: .eq, false)
        XCTAssertNil(snap.sources[0].values.eq)
        XCTAssertFalse(state.fields(of: snap).contains(.eq))
        try state.apply(.updateSources(updates: [SourceUpdate(id: vox, values: SourceValues(eq: .flat, trimDB: -2))]))
        snap = state.snapshot(snap, storing: .eq, true)
        XCTAssertEqual(snap.sources[0].values.eq, .flat)
        XCTAssertEqual(snap.sources[0].values.trimDB, 3, "other fields keep what they stored")
        snap = state.snapshot(snap, storing: .input, false)
        XCTAssertNil(snap.sources[0].values.trimDB)
        XCTAssertNil(snap.sources[0].values.invert)
        XCTAssertNil(snap.sources[0].values.delayMS)
    }

    func testSnapshotScopePerSourceGroupsAndRooms() throws {
        var state = try imported()
        let ids = state.show.sources.map(\.id)
        let room = Room(number: 1, name: "Hall")
        let room2 = Room(number: 2, name: "Plate")
        try state.apply(.setRoom(room: room))
        try state.apply(.setRoom(room: room2))
        try state.apply(.captureSnapshot(capture: SnapshotCapture(number: 1, name: "Some", sources: [ids[1]], fields: [.position, .gate, .rooms],
                                                                  rooms: [room2.id])))
        var snap = try XCTUnwrap(state.show.snapshots.first)
        XCTAssertEqual(snap.rooms.map(\.id), [room2.id], "only the room asked for")
        XCTAssertEqual(snap.sources[0].values.gate, .off)

        // Adding sources gives them the snapshot's fields, in show order.
        snap = state.snapshot(snap, including: [ids[2], ids[0]], true)
        XCTAssertEqual(snap.sources.map(\.id), ids)
        XCTAssertEqual(state.fields(of: snap, source: ids[0]), [.position, .gate])
        // One cell: Keys also stores its level; Vox stops storing its position.
        snap = state.snapshot(snap, source: ids[2], storing: .gain, true)
        snap = state.snapshot(snap, source: ids[1], storing: .position, false)
        XCTAssertEqual(state.fields(of: snap, source: ids[2]), [.position, .gate, .gain])
        XCTAssertEqual(state.fields(of: snap, source: ids[1]), [.gate])
        XCTAssertEqual(state.fieldCounts(of: snap)[.position], 2)
        XCTAssertEqual(state.fieldCounts(of: snap)[.gain], 1)
        // Rooms one by one.
        snap = state.snapshot(snap, room: room.id, true)
        XCTAssertEqual(snap.rooms.map(\.id), [room.id, room2.id])
        snap = state.snapshot(snap, room: room2.id, false)
        XCTAssertEqual(snap.rooms.map(\.id), [room.id])
        // Taking a source out, and a source left with no fields stays in scope.
        snap = state.snapshot(snap, including: [ids[0]], false)
        XCTAssertNil(state.fields(of: snap, source: ids[0]))
        snap = state.snapshot(snap, source: ids[1], storing: .gate, false)
        XCTAssertEqual(state.fields(of: snap, source: ids[1]), [])
        // Updating keeps each source's own fields and the rooms, with today's values.
        let gate = SourceGate(on: true, thresholdDB: -30)
        try state.apply(.updateSources(updates: [SourceUpdate(id: ids[2], values: SourceValues(gainDB: -9, gate: gate))]))
        let again = state.updated(snap)
        XCTAssertEqual(again.sources.map(\.id), [ids[1], ids[2]])
        XCTAssertEqual(again.sources[1].values.gainDB, -9)
        XCTAssertEqual(again.sources[1].values.gate, gate)
        XCTAssertEqual(state.fields(of: again, source: ids[2]), [.position, .gate, .gain])
        XCTAssertEqual(again.rooms.map(\.id), [room.id])
    }

    func testGateIsStoredRecalledAndSharedByAStereoPair() throws {
        var state = try imported()
        let vox = state.show.sources[1].id
        let gate = SourceGate(on: true, mode: .expander, thresholdDB: -35, rangeDB: 30, ratio: 3, keyHighPassHz: 120)
        try state.apply(.updateSources(updates: [SourceUpdate(id: vox, values: SourceValues(gate: gate))]))
        XCTAssertEqual(state.source(vox)?.gate, gate)
        XCTAssertEqual(state.sourceConfig(try XCTUnwrap(state.source(vox))).gate, gate)
        // A bad value is refused.
        XCTAssertThrowsError(try state.apply(.updateSources(updates: [SourceUpdate(id: vox, values: SourceValues(gate: SourceGate(rangeDB: 200)))])))
        // It round-trips through show.json.
        let data = try JSONEncoder().encode(state.show)
        let back = try JSONDecoder().decode(Show.self, from: data)
        XCTAssertEqual(back.sources[1].gate, gate)
    }

    func testAFadeMovesTheGate() {
        let a = SourceValues(gate: .off)
        let b = SourceValues(gate: SourceGate(on: true, mode: .expander, thresholdDB: -20, rangeDB: 40, attackMS: 1, releaseMS: 400,
                                              keyHighPassHz: 80))
        let q = SnapshotFade.values(from: a, to: b, at: 0.25)
        XCTAssertEqual(q.gate?.on, true, "a gate turning on does so at the start, with no range")
        XCTAssertEqual(q.gate?.rangeDB ?? 0, 10, accuracy: 1e-9)
        XCTAssertEqual(q.gate?.thresholdDB, -20, "a gate turning on has its new settings at once, only the range grows")
        XCTAssertEqual(q.gate?.mode, .expander)
        XCTAssertEqual(q.gate?.keyHighPassHz, 80)
        let other = SourceValues(gate: SourceGate(on: true, thresholdDB: -40, rangeDB: 40, keyHighPassHz: 320))
        XCTAssertEqual(SnapshotFade.values(from: b, to: other, at: 0.5).gate?.thresholdDB ?? 0, -30, accuracy: 1e-9)
        XCTAssertEqual(SnapshotFade.values(from: b, to: other, at: 0.5).gate?.keyHighPassHz ?? 0, 160, accuracy: 1e-6)
        XCTAssertEqual(SnapshotFade.values(from: b, to: other, at: 0.4).gate?.mode, .expander)
        XCTAssertEqual(SnapshotFade.values(from: b, to: other, at: 0.6).gate?.mode, .gate)
        XCTAssertEqual(SnapshotFade.values(from: a, to: b, at: 1), b)
        let back = SnapshotFade.values(from: b, to: a, at: 0.5)
        XCTAssertEqual(back.gate?.on, true)
        XCTAssertEqual(back.gate?.rangeDB ?? 0, 20, accuracy: 1e-9)
        XCTAssertEqual(SnapshotFade.values(from: b, to: a, at: 1), a)
    }

    func testGroupsAreBuiltUpASpeakerAtATime() throws {
        var state = try imported()
        let base = try config()
        let vox = state.show.sources[1].id
        let speakers = state.system.speakers.map(\.id)
        var g = SpeakerGroup(number: state.nextGroupNumber, name: "Surround", renderer: .vbap, speakers: [])
        XCTAssertEqual(g.number, 3)
        try state.apply(.setGroup(group: g))
        try state.apply(.updateSources(updates: [SourceUpdate(id: vox, values: SourceValues(
            sends: state.source(vox)!.sends + [GroupSend(group: g.id)]))]))
        // Empty, then one speaker: VBAP cannot pan yet, so it plays nothing and the sends to it wait.
        for n in 0...1 {
            g.speakers = Array(speakers.prefix(n))
            try state.apply(.setGroup(group: g))
            XCTAssertFalse(state.isPlayable(g))
            let c = state.engineConfig(base: base)
            XCTAssertEqual(c.groups.map(\.name), ["Main", "Top"])
            XCTAssertNil(state.sourceConfig(state.source(vox)!).groups?["Surround"])
            XCTAssertNoThrow(try c.validate())
        }
        g.speakers = Array(speakers.prefix(2))
        try state.apply(.setGroup(group: g))
        XCTAssertTrue(state.isPlayable(g))
        XCTAssertEqual(state.engineConfig(base: base).groups.map(\.name), ["Main", "Top", "Surround"])
        XCTAssertNoThrow(try state.engineConfig(base: base).validate())
        for r in [Renderer.knn, .spcap] {
            g.renderer = r
            try state.apply(.setGroup(group: g))
            let c = state.engineConfig(base: base)
            XCTAssertNotNil(c.groups[2].reference, "\(r) pans around the listener")
            let taps = try SpatialRenderer(config: c).allTaps[1].filter { $0.group == "Surround" }
            XCTAssertFalse(taps.isEmpty, "\(r) plays")
        }
        g.neighbours = 0
        try state.apply(.setGroup(group: g))
        XCTAssertThrowsError(try state.engineConfig(base: base).validate())
        // A flat (2D) Delay or DBAP is allowed; another dimension count is not.
        var main = state.show.groups[0]
        main.dimensions = 2
        try state.apply(.setGroup(group: main))
        XCTAssertEqual(state.engineConfig(base: base).groups[0].dimensions, 2)
        main.dimensions = 4
        try state.apply(.setGroup(group: main))
        XCTAssertThrowsError(try state.engineConfig(base: base).validate())
    }

    func testDistanceModellingFromTheListener() throws {
        var state = try imported()
        try state.apply(.setListener(listener: Listener(position: Position(0, 0, 0))))
        let vox = state.show.sources[1]
        let model = SourceDistance(on: true, rolloffDB: 6, referenceM: 5, air: 1)
        try state.apply(.updateSources(updates: [SourceUpdate(id: vox.id, values: SourceValues(position: Position(0, 20, 0), distance: model))]))
        let c = state.sourceConfig(state.source(vox.id)!)
        XCTAssertEqual(c.gainDB, vox.gainDB - 12, accuracy: 1e-9, "20 m is two doublings beyond 5 m")
        XCTAssertEqual(c.airDB ?? 0, -2, accuracy: 1e-9, "0.1 dB per metre")
        XCTAssertEqual(model.levelDB(at: 3), 0, "nothing within the reference")
        XCTAssertEqual(SourceDistance(on: true, air: 4).airDB(at: 500), -SourceDistance.maxAirDB)
        XCTAssertThrowsError(try state.apply(.updateSources(updates: [SourceUpdate(id: vox.id, values: SourceValues(
            distance: SourceDistance(on: true, air: 9)))])))
        // Off changes nothing.
        try state.apply(.updateSources(updates: [SourceUpdate(id: vox.id, values: SourceValues(distance: .off))]))
        XCTAssertEqual(state.sourceConfig(state.source(vox.id)!).gainDB, vox.gainDB)
        XCTAssertNil(state.sourceConfig(state.source(vox.id)!).airDB)
        // Snapshots store it and fade it.
        let half = SnapshotFade.values(from: SourceValues(distance: .off), to: SourceValues(distance: model), at: 0.5)
        XCTAssertEqual(half.distance?.on, true)
        XCTAssertEqual(half.distance?.rolloffDB ?? 0, 3, accuracy: 1e-9)
        XCTAssertEqual(half.distance?.air ?? 0, 0.5, accuracy: 1e-9)
        XCTAssertTrue(SnapshotField.present(in: state.values(of: state.source(vox.id)!)).contains(.distance))
    }

    func testSpreadWorksInEveryAlgorithm() throws {
        var state = try imported()
        let vox = state.show.sources[1].id
        let ring = SpeakerGroup(number: 3, name: "Ring", renderer: .knn, speakers: state.system.speakers.prefix(4).map(\.id),
                                spread: 0)
        try state.apply(.setGroup(group: ring))
        try state.apply(.updateSources(updates: [SourceUpdate(id: vox, values: SourceValues(
            position: state.system.speakers[0].position, sends: [GroupSend(group: ring.id)]))]))
        func feeds(_ width: Double) throws -> Int {
            try state.apply(.updateSources(updates: [SourceUpdate(id: vox, values: SourceValues(width: width))]))
            let c = state.engineConfig(base: try config())
            return try SpatialRenderer(config: c).allTaps[1].filter { $0.group == "Ring" && $0.gain > 1e-3 }.count
        }
        XCTAssertEqual(try feeds(0), 1, "KNN on a speaker with no spread")
        XCTAssertGreaterThan(try feeds(180), 1, "the source's spread widens it")
    }

    func testSnapToTheNearestSpeakers() throws {
        var state = try imported()
        let vox = state.show.sources[1], keys = state.show.sources[2]
        // Vox sends to Main (outputs 1 to 4) only, so it lands on one of them, not on the sub.
        try state.apply(.updateSources(updates: state.snappedToNearestSpeakers([vox.id, keys.id])))
        XCTAssertEqual(state.source(vox.id)?.position, Position(-4, 0, 5))
        XCTAssertEqual(state.source(keys.id)?.position, Position(0, 5, 8), "Keys sends to Top, whose only speaker is 5")
        // Two sources nearest one speaker both land on it.
        let both = state.snappedToNearestSpeakers([vox.id, vox.id])
        XCTAssertEqual(both[0].values.position, both[1].values.position)
    }

    func testCuesRunInNumberOrder() throws {
        var state = try imported()
        for n in ["10", "2", "2.5", "1"] { try state.apply(.setCue(cue: Cue(number: n))) }
        XCTAssertEqual(state.orderedCues.map(\.number), ["1", "2", "2.5", "10"])
        XCTAssertEqual(state.cue(after: nil)?.number, "1")
        XCTAssertEqual(state.cue(after: state.cue(matching: "2.5")?.id)?.number, "10")
        XCTAssertNil(state.cue(after: state.cue(matching: "10")?.id))
        XCTAssertEqual(state.cue(matching: "2.50")?.number, "2.5")
        XCTAssertEqual(state.nextCueNumber, "11")
    }

    // MARK: Fades

    func testCurves() {
        for c in FadeCurve.allCases {
            XCTAssertEqual(c.apply(0), 0, accuracy: 1e-12)
            XCTAssertEqual(c.apply(1), 1, accuracy: 1e-12)
        }
        XCTAssertEqual(FadeCurve.linear.apply(0.25), 0.25)
        XCTAssertEqual(FadeCurve.sCurve.apply(0.5), 0.5, accuracy: 1e-12)
        XCTAssertLessThan(FadeCurve.sCurve.apply(0.1), 0.1)
        XCTAssertLessThan(FadeCurve.exponential.apply(0.5), 0.05)
    }

    func testAFadeMovesInAStraightLineAndEndsExactly() throws {
        var state = try imported()
        let vox = state.show.sources[1].id
        let main = state.show.groups[0].id, top = state.show.groups[1].id
        let snap = Snapshot(number: 1, name: "Across", fadeSeconds: 4, sources: [SourceUpdate(id: vox, values: SourceValues(
            position: Position(6, 9, 0), gainDB: -12, mute: false, sends: [GroupSend(group: top, gainDB: 0)], lfeOff: true))])
        try state.apply(.setSnapshot(snapshot: snap))
        try state.apply(.updateSources(updates: [SourceUpdate(id: vox, values: SourceValues(mute: true))]))
        let fade = SnapshotFade(snapshot: snap, state: state)
        XCTAssertEqual(fade.seconds, 4)

        let start = try XCTUnwrap(fade.updates(at: 0).first?.values)
        XCTAssertEqual(start.position, Position(-2, 1, 0))
        XCTAssertEqual(start.mute, false, "a source being unmuted unmutes at the start")

        let half = try XCTUnwrap(fade.updates(at: 2).first?.values)
        XCTAssertEqual(half.position, Position(2, 5, 0))
        XCTAssertEqual(half.gainDB, -6)
        // Main fades out towards the floor, Top fades in from it, both still present.
        XCTAssertEqual(half.sends?.first { $0.group == top }?.gainDB ?? 0, -30, accuracy: 1e-9)
        XCTAssertEqual(half.sends?.first { $0.group == main }?.gainDB ?? 0, -31, accuracy: 1e-9)
        XCTAssertEqual(half.lfeDB ?? 0, -33, accuracy: 1e-9)
        XCTAssertNil(half.width, "fields the snapshot does not store are left alone")

        let end = try XCTUnwrap(fade.updates(at: 5).first?.values)
        XCTAssertEqual(end, snap.sources[0].values)
        XCTAssertTrue(fade.isFinished(at: 4))
        try state.apply(.updateSources(updates: fade.updates(at: 5)))
        XCTAssertEqual(state.source(vox)?.sends, [GroupSend(group: top, gainDB: 0)])
        XCTAssertNil(state.source(vox)?.lfeDB)

        // A source being muted stays unmuted until the end.
        let mute = Snapshot(number: 2, name: "Out", fadeSeconds: 2, sources: [SourceUpdate(id: vox, values: SourceValues(mute: true))])
        let out = SnapshotFade(snapshot: mute, state: state)
        XCTAssertEqual(out.updates(at: 1).first?.values.mute, false)
        XCTAssertEqual(out.updates(at: 2).first?.values.mute, true)
    }

    func testAFadeMovesInputEQAndCompressor() {
        let a = SourceValues(eq: .flat, compressor: .off, trimDB: 0, invert: false, delayMS: 0)
        let b = SourceValues(eq: SourceEQ(on: true, highPassHz: 80, lowHz: 100, midHz: 4000, midDB: -6),
                             compressor: Compressor(on: true, thresholdDB: -30, ratio: 5, makeupDB: 4),
                             trimDB: 6, invert: true, delayMS: 20)
        let quarter = SnapshotFade.values(from: a, to: b, at: 0.25)
        XCTAssertEqual(quarter.trimDB ?? 0, 1.5, accuracy: 1e-9)
        XCTAssertEqual(quarter.delayMS ?? 0, 5, accuracy: 1e-9)
        XCTAssertEqual(quarter.invert, false, "polarity flips halfway")
        XCTAssertEqual(quarter.eq?.on, true, "an EQ turning on does so at the start, from flat")
        XCTAssertEqual(quarter.eq?.midDB ?? 0, -1.5, accuracy: 1e-9)
        XCTAssertEqual(quarter.eq?.midHz, 4000, "an EQ turning on starts flat at its new frequencies")
        XCTAssertEqual(quarter.eq?.highPassHz ?? 0, 20 * pow(4, 0.25), accuracy: 1e-6, "a high-pass sweeps up from 20 Hz")
        XCTAssertEqual(quarter.compressor?.on, true)
        XCTAssertEqual(quarter.compressor?.ratio ?? 0, 2, accuracy: 1e-9, "a compressor turning on starts at 1:1")
        XCTAssertEqual(quarter.compressor?.makeupDB ?? 0, 1, accuracy: 1e-9)
        XCTAssertEqual(SnapshotFade.values(from: a, to: b, at: 0.5).invert, true)
        let moved = SourceEQ(on: true, midHz: 250, midDB: -6)
        XCTAssertEqual(SnapshotFade.values(from: b, to: SourceValues(eq: moved), at: 0.5).eq?.midHz ?? 0, 1000, accuracy: 1e-6,
                       "frequencies glide geometrically")
        XCTAssertEqual(SnapshotFade.values(from: a, to: b, at: 1), b, "the end is exact")

        // Turning off: still on until the end, flattening out.
        let back = SnapshotFade.values(from: b, to: a, at: 0.5)
        XCTAssertEqual(back.eq?.on, true)
        XCTAssertEqual(back.eq?.midDB ?? 0, -3, accuracy: 1e-9)
        XCTAssertEqual(back.compressor?.on, true)
        XCTAssertEqual(back.compressor?.ratio ?? 0, 3, accuracy: 1e-9)
        XCTAssertEqual(SnapshotFade.values(from: b, to: a, at: 1), a)
        XCTAssertNil(SnapshotFade.values(from: b, to: SourceValues(gainDB: 0), at: 0.5).eq,
                     "a snapshot without EQ leaves it alone")
    }

    func testAFadeLeavesOutSourcesThatAreGoneAndTakenOver() throws {
        var state = try imported()
        let ids = state.show.sources.map(\.id)
        let snap = Snapshot(number: 1, name: "All", fadeSeconds: 0, sources: ids.map {
            SourceUpdate(id: $0, values: SourceValues(gainDB: -1))
        } + [SourceUpdate(id: UUID(), values: SourceValues(gainDB: 0))])
        try state.apply(.removeSource(id: ids[2]))
        var fade = SnapshotFade(snapshot: snap, state: state, seconds: 3, curve: .linear)
        XCTAssertEqual(fade.sources, [ids[0], ids[1]])
        fade.remove([ids[0]])
        XCTAssertEqual(fade.updates(at: 3).map(\.id), [ids[1]])
        XCTAssertEqual(SnapshotFade(snapshot: snap, state: state).updates(at: 0).first?.values.gainDB, -1,
                       "a zero-time recall lands at once")
    }

    func testShowFilesFromANewerFeralAreRefused() {
        XCTAssertThrowsError(try JSONDecoder().decode(Show.self, from: Data(#"{"schema": 99, "name": "x"}"#.utf8)))
        XCTAssertNoThrow(try JSONDecoder().decode(Show.self, from: Data(#"{"name": "x"}"#.utf8)))
    }
}
