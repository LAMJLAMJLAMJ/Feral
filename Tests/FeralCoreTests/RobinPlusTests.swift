import FeralCore
import XCTest

/// Robin Plus (TiMax mode, version 1): Delay's levels, with each speaker timed only as late as the
/// audience's seats need.
final class RobinPlusTests: XCTestCase {
    // Mains high at the stage edge, a delay pair halfway back, a surround on the side wall.
    let speakers = [feral_point(x: -6, y: 0, z: 6), feral_point(x: 6, y: 0, z: 6),
                    feral_point(x: -6, y: 15, z: 5), feral_point(x: 6, y: 15, z: 5), feral_point(x: 14, y: 10, z: 3)]
    let source = feral_point(x: -4, y: -3, z: 1.7)
    let c = 343.0

    var seats: [feral_point] {
        var s: [feral_point] = []
        for x in stride(from: -10.0, through: 10, by: 0.5) { for y in stride(from: 3.0, through: 30, by: 0.5) { s.append(feral_point(x: x, y: y, z: 1.2)) } }
        return s
    }

    func render(_ seats: [feral_point], offset: Double = -1) -> ([Float], [Double]) {
        var params = feral_delay_params(speed_of_sound: c, precedence: 0.01, rolloff: 1, reference_distance: 0,
                                        distance_offset: offset, planar: 0)
        var g = [Float](repeating: 0, count: speakers.count), d = [Double](repeating: 0, count: speakers.count)
        feral_robin_plus_render(speakers, nil, Int32(speakers.count), source, &params, seats, Int32(seats.count), &g, &d)
        return (g, d)
    }

    func delay() -> ([Float], [Double]) {
        var params = feral_delay_params(speed_of_sound: c, precedence: 0.01, rolloff: 1, reference_distance: 0,
                                        distance_offset: -1, planar: 0)
        var g = [Float](repeating: 0, count: speakers.count), d = [Double](repeating: 0, count: speakers.count)
        feral_delay_render(speakers, nil, Int32(speakers.count), source, &params, &g, &d)
        return (g, d)
    }

    func distance(_ a: feral_point, _ b: feral_point) -> Double {
        ((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y) + (a.z - b.z) * (a.z - b.z)).squareRoot()
    }

    func testNoSeatsIsDelay() {
        let (g, d) = render([])
        XCTAssertEqual(g, delay().0)
        XCTAssertEqual(d, delay().1)
    }

    func testLevelsAreDelays() {
        XCTAssertEqual(render(seats).0, delay().0)
    }

    func testNoSeatHearsASpeakerBeforeTheSourcesWavefront() {
        let seats = self.seats
        let (_, d) = render(seats)
        let lead = d.indices.map { k in seats.map { distance(source, $0) - distance(speakers[k], $0) }.max()! }
        let d0 = lead.min()!
        // Arrival of speaker k at seat a, against the source's wavefront moved by the same offset.
        var closest = 1e9
        for a in seats {
            let wavefront = (distance(source, a) - d0) / c + 0.01
            for k in speakers.indices { closest = min(closest, d[k] + distance(speakers[k], a) / c - wavefront) }
        }
        XCTAssertGreaterThanOrEqual(closest, -1e-9, "a speaker beat the wavefront")
        XCTAssertLessThan(closest, 1e-6, "some speaker should arrive right on it")
        XCTAssertEqual(d.min()!, 0.01, accuracy: 1e-9, "the earliest speaker plays after the precedence only")
    }

    func testSpeakersNobodySitsBehindPlayEarlierThanDelay() {
        let (_, robin) = render(seats)
        let (_, plain) = delay()
        // Relative to the near main: the delay pair have seats right behind them, so they keep their
        // whole distance, while the high mains and the side surround (nobody sits behind them) lose some.
        func relative(_ d: [Double], _ k: Int) -> Double { d[k] - d[0] }
        XCTAssertGreaterThan(relative(robin, 2), relative(plain, 2), "the delay pair wait for the mains a little longer")
        XCTAssertLessThan(robin[4] - robin[2], plain[4] - plain[2], "the side surround plays earlier against the delays")
    }

    func testFixedOffset() {
        let (_, d) = render(seats, offset: 0)
        let lead = speakers.map { k in seats.map { distance(source, $0) - distance(k, $0) }.max()! }
        for k in speakers.indices { XCTAssertEqual(d[k], max(0, lead[k]) / c + 0.01, accuracy: 1e-9) }
    }
}
