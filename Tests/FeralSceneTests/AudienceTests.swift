import FeralScene
import Foundation
import XCTest

final class AudienceTests: XCTestCase {
    func testRectangleSeats() {
        let a = AudienceArea.rectangle(name: "Stalls", x0: -10, x1: 10, y0: 3, y1: 18)
        XCTAssertEqual(a.area, 300, accuracy: 1e-9)
        XCTAssertTrue(a.contains(x: 0, y: 10))
        XCTAssertFalse(a.contains(x: 0, y: 1))
        let seats = a.seats()
        XCTAssertEqual(seats.count, 140 + 300, "every half metre round 70 m of edge, and a 1 m grid inside")
        XCTAssertTrue(seats.allSatisfy { $0.z == 1.2 })
        XCTAssertTrue(seats.contains(Position(-10, 3, 1.2)), "the corners are seats")
    }

    func testRakedEarHeight() {
        var a = AudienceArea.rectangle(name: "Rake", x0: -5, x1: 5, y0: 0, y1: 10, earHeight: 1)
        a.corners[2].z = 4; a.corners[3].z = 4
        XCTAssertEqual(a.earHeight(x: 0, y: 5), 2.5, accuracy: 1e-9)
        XCTAssertEqual(a.earHeight(x: 3, y: 10), 4, accuracy: 1e-9)
    }

    func testBigAreasStayAffordable() {
        let a = AudienceArea.rectangle(name: "Field", x0: -100, x1: 100, y0: 0, y1: 200)
        XCTAssertLessThan(a.seats().count, 2000 + 2000)
    }

    func testBadAreasAreRefused() {
        XCTAssertThrowsError(try AudienceArea(name: "Two", corners: [Position(0, 0, 1), Position(1, 1, 1)]).check())
        XCTAssertThrowsError(try AudienceArea(name: "Line", corners: [Position(0, 0, 1), Position(1, 1, 1), Position(2, 2, 1)]).check())
        XCTAssertNoThrow(try AudienceArea.rectangle(name: "OK", x0: 0, x1: 1, y0: 0, y1: 1).check())
    }

    func testRobinPlusGroupTimesFromTheShowsAudience() throws {
        let mains = [Speaker(number: 1, output: 1, position: Position(-6, 0, 6)), Speaker(number: 2, output: 2, position: Position(6, 0, 6)),
                     Speaker(number: 3, output: 3, position: Position(-6, 15, 5)), Speaker(number: 4, output: 4, position: Position(6, 15, 5))]
        var state = ShowState(show: Show(name: "R"), system: SystemLayer(speakers: mains))
        let group = SpeakerGroup(number: 1, name: "PA", renderer: .robinPlus, speakers: mains.map(\.id))
        try state.apply(.setGroup(group: group))
        try state.apply(.setSource(source: Source(number: 1, input: 1, position: Position(-4, -3, 1.7), sends: [GroupSend(group: group.id)])))
        func delays() throws -> [Double] {
            var base = EngineConfig()
            base.inputs = 2; base.outputs = 4
            let c = state.engineConfig(base: base)
            try c.validate()
            let r = try SpatialRenderer(config: c)
            XCTAssertTrue(r.allTaps[0].allSatisfy(\.delayed))
            return r.allTaps[0].sorted { $0.output < $1.output }.map(\.delay)
        }
        let plain = try delays()
        let change = try state.apply(.setAudience(areas: [AudienceArea.rectangle(name: "Stalls", x0: -10, x1: 10, y0: 3, y1: 30)]))
        XCTAssertEqual(change, .layout(crossfade: true))
        let robin = try delays()
        XCTAssertNotEqual(plain, robin)
        XCTAssertEqual(robin.min()!, 0.010, accuracy: 1e-9)
        XCTAssertGreaterThan(robin[2] - robin[0], plain[2] - plain[0], "the delays wait longer for the high mains")

        // The audience is saved with the system layer.
        let data = try JSONEncoder().encode(state.system)
        XCTAssertEqual(try JSONDecoder().decode(SystemLayer.self, from: data).audience, state.system.audience)
        // With no Robin Plus group, the audience changes nothing that is heard.
        var other = group
        other.renderer = .delay
        try state.apply(.setGroup(group: other))
        XCTAssertEqual(try state.apply(.setAudience(areas: [])), ShowState.Change.none)
    }

    func testEngineJSONAudience() throws {
        let json = """
        { "inputs": 1, "outputs": 2,
          "speakers": [{ "output": 1, "position": [-4, 0, 5] }, { "output": 2, "position": [4, 0, 5] }],
          "groups": [{ "name": "PA", "renderer": "robinplus", "speakers": "1-2" }],
          "audience": [{ "name": "Stalls", "corners": [[-8, 3, 1.2], [8, 3, 1.2], [8, 20, 1.2], [-8, 20, 1.2]] }],
          "sources": [{ "input": 1, "position": [0, 2, 1.6] }] }
        """
        let c = try JSONDecoder().decode(EngineConfig.self, from: Data(json.utf8))
        try c.validate()
        XCTAssertEqual(c.audience.count, 1)
        XCTAssertTrue(try SpatialRenderer(config: c).groupSummaries[0].contains("seat"))
        var twice = c
        twice.groups.append(GroupConfig(name: "Fill", renderer: .delay, speakers: "1"))
        XCTAssertThrowsError(try twice.validate(), "a speaker in a Robin Plus and a Delay group")
    }
}
