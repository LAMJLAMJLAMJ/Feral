import FeralScene
import Foundation
import XCTest

final class LayoutTests: XCTestCase {
    private func emptyState(listener: Listener = Listener(position: Position(0, 8, 1.2), facing: 180)) -> ShowState {
        ShowState(show: Show(name: "T"), system: SystemLayer(speakers: [], listener: listener))
    }

    func testEveryPresetBuilds() throws {
        let state = emptyState()
        for preset in LayoutPreset.all {
            let plan = try state.layout(LayoutRequest(preset: preset.id), outputs: 128)
            XCTAssertFalse(plan.speakers.isEmpty, preset.id)
            XCTAssertEqual(plan.speakers.map(\.output), Array(1...plan.speakers.count), preset.id)
            XCTAssertEqual(Set(plan.speakers.map(\.id)).count, plan.speakers.count)
        }
        // Each one is a show the engine plays.
        for preset in LayoutPreset.all {
            var s = state
            for c in try s.layout(LayoutRequest(preset: preset.id), outputs: 128).commands { _ = try s.apply(c) }
            let config = s.engineConfig(base: EngineConfig())
            XCTAssertNoThrow(try config.validate(), preset.id)
            XCTAssertNoThrow(try SpatialRenderer(config: config), preset.id)
        }
        XCTAssertEqual(try state.layout(LayoutRequest(preset: "7.1.4"), outputs: 128).speakers.count, 12)
        XCTAssertEqual(try state.layout(LayoutRequest(preset: "9.1.6"), outputs: 128).speakers.count, 16)
        XCTAssertEqual(try state.layout(LayoutRequest(preset: "22.2"), outputs: 128).speakers.count, 24)
        XCTAssertEqual(try state.layout(LayoutRequest(preset: "auro-13.1"), outputs: 128).speakers.count, 14)
        XCTAssertEqual(try state.layout(LayoutRequest(preset: "dome"), outputs: 128).speakers.count, 25)
    }

    func testSpeakersSitAtTheirAnglesFromTheListener() throws {
        let state = emptyState()
        let plan = try state.layout(LayoutRequest(preset: "7.1.4", shape: .sphere(radius: 6)), outputs: 128)
        let byName = Dictionary(uniqueKeysWithValues: plan.speakers.map { ($0.name ?? "", $0) })
        for (name, az, el) in [("L", 30.0, 0.0), ("R", -30, 0), ("C", 0, 0), ("Lrs", 140, 0), ("Rtf", -45, 45)] {
            let p = state.polar(of: byName[name]!.position)
            XCTAssertEqual(p.azimuth, az, accuracy: 0.01, name)
            XCTAssertEqual(p.elevation, el, accuracy: 0.01, name)
            XCTAssertEqual(p.distance, 6, accuracy: 0.01, name)
        }
        // Facing the stage (up the plan, -y), the listener's left is left on the plan, -x.
        XCTAssertLessThan(byName["L"]!.position.x, 0)
        XCTAssertLessThan(byName["C"]!.position.y, 8)
        // LFE on the floor, in the LFE group and not the layout's group.
        let lfe = byName["LFE"]!
        XCTAssertEqual(lfe.position.z, 0)
        XCTAssertEqual(plan.lfeSpeakers, [lfe.id])
        XCTAssertEqual(plan.group?.speakers.count, 11)
        XCTAssertFalse(plan.group!.speakers.contains(lfe.id))
        XCTAssertEqual(plan.group?.name, "7.1.4")
        XCTAssertEqual(plan.group?.renderer, .vbap)
    }

    func testBoxPutsSpeakersOnWallsAndCeiling() throws {
        let state = emptyState(listener: Listener(position: Position(0, 0, 1.2), facing: 180))
        let plan = try state.layout(LayoutRequest(preset: "7.1.4", shape: .box(width: 10, depth: 16, height: 6),
                                                  includeLFE: false), outputs: 128)
        XCTAssertEqual(plan.speakers.count, 11)
        XCTAssertNil(plan.lfeSpeakers)
        for s in plan.speakers {
            let p = s.position
            let onWall = abs(abs(p.x) - 5) < 1e-3 || abs(abs(p.y) - 8) < 1e-3
            let onCeiling = abs(p.z - 6) < 1e-3
            XCTAssertTrue(onWall || onCeiling, "\(s.label) at \(p)")
            XCTAssertLessThanOrEqual(abs(p.x), 5.001); XCTAssertLessThanOrEqual(abs(p.y), 8.001)
        }
        let c = plan.speakers.first { $0.name == "C" }!
        XCTAssertEqual(c.position, Position(0, -8, 1.2))
    }

    func testOutputsSkipUsedOnesAndRefuseClashes() throws {
        var state = emptyState()
        _ = try state.apply(.setSpeaker(speaker: Speaker(number: 1, output: 3, position: Position(0, 0, 0))))
        let plan = try state.layout(LayoutRequest(preset: "5.1"), outputs: 16)
        XCTAssertEqual(plan.speakers.map(\.output), Array(4...9), "the first run of six free outputs")
        XCTAssertEqual(plan.speakers.first?.number, 2)
        XCTAssertThrowsError(try state.layout(LayoutRequest(preset: "5.1", firstOutput: 1), outputs: 16))
        XCTAssertThrowsError(try state.layout(LayoutRequest(preset: "22.2"), outputs: 16))
        XCTAssertThrowsError(try state.layout(LayoutRequest(preset: "nope"), outputs: 16))
    }

    func testRingsAndLine() throws {
        let slots = try LayoutPreset.slots(layers: "8@0, 1@90", centreFront: false)
        XCTAssertEqual(slots.count, 9)
        XCTAssertEqual(slots[0].azimuth, 22.5, accuracy: 1e-9, "a pair straddles ahead")
        XCTAssertEqual(slots[1].azimuth, -22.5, accuracy: 1e-9, "then round to the right")
        XCTAssertEqual(slots[8].name, "Top")
        XCTAssertEqual(try LayoutPreset.slots(layers: "6", centreFront: true)[0].azimuth, 0)
        XCTAssertThrowsError(try LayoutPreset.slots(layers: "8@120", centreFront: false))
        XCTAssertThrowsError(try LayoutPreset.slots(layers: "", centreFront: false))

        let state = emptyState()
        let line = try state.layout(LayoutRequest(preset: "line", line: LineLayout(count: 5, width: 8, distance: 8, height: 0.4)),
                                    outputs: 128)
        XCTAssertEqual(line.speakers.map(\.position), [
            Position(-4, 0, 0.4), Position(-2, 0, 0.4), Position(0, 0, 0.4), Position(2, 0, 0.4), Position(4, 0, 0.4),
        ], "left to right as the listener (at y 8, facing the stage) sees it")
        XCTAssertEqual(line.group?.renderer, .delay)
    }

    func testCommandsAddTheLayout() throws {
        var state = emptyState()
        let plan = try state.layout(LayoutRequest(preset: "5.1", groupName: "Surround"), outputs: 128)
        for c in plan.commands { _ = try state.apply(c) }
        XCTAssertEqual(state.system.speakers.count, 6)
        XCTAssertEqual(state.show.groups.map(\.name), ["Surround"])
        XCTAssertEqual(state.system.lfeSpeakers.count, 1)
        // A second one gets its own outputs and a group name of its own.
        let again = try state.layout(LayoutRequest(preset: "5.1", groupName: "Surround"), outputs: 128)
        XCTAssertEqual(again.speakers.first?.output, 7)
        XCTAssertEqual(again.group?.name, "Surround (2)")
        XCTAssertEqual(again.lfeSpeakers?.count, 2)
    }

    func testDeletingALayoutsGroupTakesItsLFE() throws {
        var state = ShowState(show: Show(name: "L"))
        for c in try state.layout(LayoutRequest(preset: "5.1"), outputs: 128).commands { _ = try state.apply(c) }
        let g = state.show.groups[0]
        XCTAssertEqual(g.speakers.count, 5)
        let gone = state.speakersDeletedWith(g)
        XCTAssertEqual(gone.count, 6)
        XCTAssertTrue(gone.contains(state.system.lfeSpeakers[0]))
        // A layout added before speakers remembered their group: found by its output.
        var old = state
        for k in old.system.speakers.indices { old.system.speakers[k].layoutGroup = nil }
        XCTAssertEqual(old.speakersDeletedWith(g).count, 6)
    }
}
