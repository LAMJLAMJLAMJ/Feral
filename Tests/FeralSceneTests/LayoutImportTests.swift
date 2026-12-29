import FeralScene
import Foundation
import XCTest

final class LayoutImportTests: XCTestCase {
    private func emptyState() -> ShowState {
        ShowState(show: Show(name: "T"), system: SystemLayer(speakers: [], listener: Listener(position: Position(0, 8, 1.2), facing: 180)))
    }

    // As d&b ArrayCalc writes it: one block per array, a space after some commas, delays in ms + µs.
    private let arrayCalc = """
    "FileType","Loudspeakers"
    "Format",4.1
    "LengthUnit","m"
    ;
    "Label","01_Main L_GSL8"
    "Position",-10,0,14
    "Ver/Hor/Rot",-14.7,0,0
    "Speaker","GSL Line array"
    "Delay/Align",5,900
    "dB 1m",-6.5,-6.5,-6.5,-6.5,-6.5,-6.5,-6.5,-6.5,-6.5,-6.5,-6.5,-6.5,-6.5,-6.5,-6.5,-6.5,-6.5,-6.5,-6.5,-6.5,-6.5
    "Watts",0
    "Phase",0
    ;
    "Label", "01_Main R_GSL8"
    "Position",10,0,14
    "Ver/Hor/Rot",-14.7,0,0
    "Speaker","GSL Line array"
    "Delay/Align",5,900
    ;
    "Label","02_Delay 1_GSL8"
    "Position",8,-45,10
    "Ver/Hor/Rot",-6.8,0,0
    "Speaker","GSL Line array"
    "Delay/Align",5,900
    ;
    "Label","07_SUB array_01_KSL-SUB"
    "Position",0.727273,-0.5,0
    "Ver/Hor/Rot",0,0,0
    "Speaker","KSL"
    "Delay/Align",7,200
    ;
    """

    // As Soundvision writes it: every cabinet, CRLF line ends, spaces in the filter list.
    private let soundvision = [
        "\"FileType\",\"Loudspeakers\"", "\"Format\",4.1", "\"LengthUnit\",\"m\"", ";",
        "\"Label\",\"A1_01\"", "\"Position\",0.95,-14.23,0.65", "\"Ver/Hor/Rot\",20.00,22.00,0.00",
        "\"Speaker\",\"X SERIES X4i\"", "\"Delay/Align\",0.00,0.00", "\"dB 1m\", -5.50, -5.50", ";",
        "\"Label\",\"A1_02\"", "\"Position\",0.75,-14.30,0.65", "\"Speaker\",\"X SERIES X4i\"", ";",
        "\"Label\",\"A1_03\"", "\"Position\",0.55,-14.37,0.65", "\"Speaker\",\"X SERIES X4i\"", ";",
        "\"Label\",\"OH 3 X12_1 (T2.1)\"", "\"Position\",10.10,24.64,14.50", "\"Speaker\",\"X SERIES X12\"", ";",
        "\"Label\",\"KS28_1\"", "\"Position\",2,-10,0", "\"Speaker\",\"KS28\"", ";",
    ].joined(separator: "\r\n")

    func testReadsArrayCalcFile() throws {
        let file = try LayoutFile(text: arrayCalc)
        XCTAssertEqual(file.speakers.count, 4)
        XCTAssertEqual(file.speakers[1].label, "01_Main R_GSL8")
        XCTAssertEqual(file.speakers[0].position, Position(-10, 0, 14))
        XCTAssertEqual(file.speakers[0].aim, [-14.7, 0, 0])
        XCTAssertEqual(file.speakers[0].model, "GSL Line array")
        XCTAssertEqual(file.speakers[0].delayMS, 5.9, accuracy: 1e-9)
        XCTAssertFalse(file.speakers[0].looksLikeSub)
        XCTAssertTrue(file.speakers[3].looksLikeSub)
    }

    func testReadsSoundvisionFile() throws {
        let file = try LayoutFile(text: soundvision)
        XCTAssertEqual(file.speakers.map(\.label), ["A1_01", "A1_02", "A1_03", "OH 3 X12_1 (T2.1)", "KS28_1"])
        XCTAssertEqual(file.speakers[3].position, Position(10.10, 24.64, 14.50))
        XCTAssertEqual(file.speakers[0].model, "X SERIES X4i")
        XCTAssertTrue(file.speakers[4].looksLikeSub)
        XCTAssertFalse(file.speakers[3].looksLikeSub)
    }

    func testRefusesOtherFiles() {
        XCTAssertThrowsError(try LayoutFile(text: "\"Label\",\"x\"\n\"Position\",1,2,3\n"))
        XCTAssertThrowsError(try LayoutFile(text: "\"FileType\",\"Loudspeakers\"\n"))
        XCTAssertThrowsError(try LayoutFile(text: "\"FileType\",\"Loudspeakers\"\n\"Label\",\"a\"\n\"Position\",1,x,3\n"))
    }

    func testTurnsTheAudienceTowardsPlusY() throws {
        let state = emptyState()
        let file = try LayoutFile(text: arrayCalc)
        let (plan, placements) = try state.importLayout(file, LayoutImportRequest(), outputs: 128, name: "Newcastle")
        let byName = Dictionary(uniqueKeysWithValues: plan.speakers.map { ($0.name ?? "", $0) })
        // Main L is house left: stage right, +x in Feral; the delays are out in the audience, +y.
        XCTAssertEqual(byName["01_Main L_GSL8"]!.position, Position(10, 0, 14))
        XCTAssertEqual(byName["02_Delay 1_GSL8"]!.position, Position(-8, 45, 10))
        XCTAssertEqual(byName["01_Main L_GSL8"]!.type, "GSL Line array")
        XCTAssertEqual(byName["01_Main L_GSL8"]!.delayMS, 0)
        XCTAssertEqual(plan.speakers.map(\.output), [1, 2, 3, 4])
        // Sub to the LFE group, the rest in a Delay group named after the file.
        let sub = byName["07_SUB array_01_KSL-SUB"]!
        XCTAssertEqual(plan.lfeSpeakers, [sub.id])
        XCTAssertEqual(plan.group?.name, "Newcastle")
        XCTAssertEqual(plan.group?.renderer, .delay)
        XCTAssertEqual(plan.group?.speakers.count, 3)
        XCTAssertEqual(placements.map(\.from), [[0], [1], [2], [3]])

        var s = state
        for c in plan.commands { _ = try s.apply(c) }
        XCTAssertEqual(s.system.speakers.count, 4)
        XCTAssertNoThrow(try s.engineConfig(base: EngineConfig()).validate())
    }

    func testOptions() throws {
        let state = emptyState()
        let file = try LayoutFile(text: arrayCalc)
        var r = LayoutImportRequest(turnDegrees: 0, mirror: true, offset: Position(1, 2, 0), skip: [2], useDelays: true,
                                    subsToLFE: false, firstOutput: 33, renderer: .vbap, groupName: "PA")
        var (plan, _) = try state.importLayout(file, r, outputs: 64)
        XCTAssertEqual(plan.speakers.count, 3)
        XCTAssertEqual(plan.speakers[0].position, Position(11, 2, 14))
        XCTAssertEqual(plan.speakers[0].delayMS, 5.9, accuracy: 1e-9)
        XCTAssertEqual(plan.speakers.map(\.output), [33, 34, 35])
        XCTAssertNil(plan.lfeSpeakers)
        XCTAssertEqual(plan.group?.speakers.count, 3)
        XCTAssertEqual(plan.group?.renderer, .vbap)
        XCTAssertEqual(plan.group?.name, "PA")

        // Centring puts the middle of the plan on the listener.
        r = LayoutImportRequest()
        r.offset = r.offset(centring: file, on: state.system.listener.position)
        (plan, _) = try state.importLayout(file, r, outputs: 64)
        let xs = plan.speakers.map(\.position.x), ys = plan.speakers.map(\.position.y)
        XCTAssertEqual((xs.min()! + xs.max()!) / 2, 0, accuracy: 0.001)
        XCTAssertEqual((ys.min()! + ys.max()!) / 2, 8, accuracy: 0.001)

        XCTAssertThrowsError(try state.importLayout(file, LayoutImportRequest(), outputs: 3))
        XCTAssertThrowsError(try state.importLayout(file, LayoutImportRequest(skip: [0, 1, 2, 3]), outputs: 64))
    }

    func testMergesTheBoxesOfAnArray() throws {
        let state = emptyState()
        let file = try LayoutFile(text: soundvision)
        let (plan, placements) = try state.importLayout(file, LayoutImportRequest(mergeWithin: 0.5), outputs: 128)
        XCTAssertEqual(placements.map(\.from), [[0, 1, 2], [3], [4]])
        XCTAssertEqual(plan.speakers[0].name, "A1 (3)")
        XCTAssertEqual(plan.speakers[0].position, Position(-0.75, 14.3, 0.65))
        XCTAssertEqual(plan.speakers[1].name, "OH 3 X12_1 (T2.1)")
        XCTAssertEqual(placements[2].lfe, true)
        XCTAssertEqual(file.speakers[3].stem, "OH 3 X12")
        XCTAssertEqual(ImportedSpeaker(label: "5XT B3_06", position: Position(0, 0, 0)).stem, "5XT B3")
        XCTAssertEqual(ImportedSpeaker(label: "01_Main L_GSL8", position: Position(0, 0, 0)).stem, "01_Main L_GSL8")
        // Boxes of another row stay apart however close.
        let rows = LayoutFile(speakers: [ImportedSpeaker(label: "A1_01", position: Position(0, 0, 0)),
                                         ImportedSpeaker(label: "A2_01", position: Position(0.1, 0, 0)),
                                         ImportedSpeaker(label: "A1_02", position: Position(0.2, 0, 0))])
        XCTAssertEqual(try state.importLayout(rows, LayoutImportRequest(mergeWithin: 1), outputs: 8).placements.map(\.from), [[0, 2], [1]])
    }
}
