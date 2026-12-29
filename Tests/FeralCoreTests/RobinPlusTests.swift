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

    let listener = feral_point(x: 0, y: 12, z: 1.2)

    func render(_ seats: [feral_point], offset: Double = -1, sets: [feral_robin_speaker]? = nil) -> ([Float], [Double]) {
        var params = feral_delay_params(speed_of_sound: c, precedence: 0.01, rolloff: 1, reference_distance: 0,
                                        distance_offset: offset, planar: 0)
        var g = [Float](repeating: 0, count: speakers.count), d = [Double](repeating: 0, count: speakers.count)
        if let sets {
            feral_robin_plus_render(speakers, nil, sets, Int32(speakers.count), source, &params, listener, seats,
                                    Int32(seats.count), &g, &d)
        } else {
            feral_robin_plus_render(speakers, nil, nil, Int32(speakers.count), source, &params, listener, seats,
                                    Int32(seats.count), &g, &d)
        }
        return (g, d)
    }

    func sets(_ change: (inout feral_robin_speaker) -> Void, only k: Int? = nil) -> [feral_robin_speaker] {
        speakers.indices.map { i in
            var r = feral_robin_speaker_default()
            if k == nil || k == i { change(&r) }
            return r
        }
    }

    func db(_ g: Float) -> Double { 20 * log10(Double(g)) }

    func testDefaultSetsChangeNothing() {
        let plain = render(seats)
        let withSets = render(seats, sets: sets { _ in })
        XCTAssertEqual(plain.1, withSets.1)
        for k in speakers.indices { XCTAssertEqual(plain.0[k], withSets.0[k], accuracy: 1e-6) }
    }

    func testOverDelayAddsToOneSet() {
        let plain = render(seats).1
        let more = render(seats, sets: sets({ $0.over_delay = 0.005 }, only: 2)).1
        for k in speakers.indices { XCTAssertEqual(more[k], plain[k] + (k == 2 ? 0.005 : 0), accuracy: 1e-12) }
    }

    func testDistanceInPlaceOfRolloff() {
        let (g, _) = render(seats, sets: sets { $0.distance_db = 3 })
        // The nearest speaker sets the reference distance, so the others fall 3 dB per doubling beyond it.
        let d = speakers.map { distance(source, $0) }
        let dr = max(d.min()!, 1)
        for k in speakers.indices { XCTAssertEqual(db(g[k]), -3 * log2(max(d[k], dr) / dr), accuracy: 1e-4) }
    }

    func testAngleFromTheListener() {
        let (g, _) = render(seats, sets: sets { $0.angle_db = 0.1; $0.distance_db = 0 })
        func angle(_ p: feral_point) -> Double {
            let a = (source.x - listener.x, source.y - listener.y, source.z - listener.z)
            let b = (p.x - listener.x, p.y - listener.y, p.z - listener.z)
            let dotp = a.0 * b.0 + a.1 * b.1 + a.2 * b.2
            let la = (a.0 * a.0 + a.1 * a.1 + a.2 * a.2).squareRoot(), lb = (b.0 * b.0 + b.1 * b.1 + b.2 * b.2).squareRoot()
            return acos(dotp / (la * lb)) * 180 / .pi
        }
        for k in speakers.indices { XCTAssertEqual(db(g[k]), -0.1 * angle(speakers[k]), accuracy: 1e-4) }
    }

    func testMixMinusFadesSpeakersBehindALiveSource() {
        // A live source downstage of the mains: with the offset fixed at 0 (the source's own sound is
        // first), the mains would have to play early, so mix-minus takes them down.
        let live = feral_point(x: -4, y: 4, z: 1.7)
        var params = feral_delay_params(speed_of_sound: c, precedence: 0.01, rolloff: 0, reference_distance: 0,
                                        distance_offset: 0, planar: 0)
        let set = sets { $0.mix_minus_db = 1 }
        var g = [Float](repeating: 0, count: speakers.count), d = [Double](repeating: 0, count: speakers.count)
        feral_robin_plus_render(speakers, nil, set, Int32(speakers.count), live, &params, listener, seats, Int32(seats.count), &g, &d)
        XCTAssertLessThan(db(g[0]), -1, "the main behind the source is down")
        XCTAssertEqual(d[0], 0.01, accuracy: 1e-12, "and plays after the precedence only")
        XCTAssertEqual(db(g[2]), 0, accuracy: 1e-4, "a delay speaker in front of it is not")
    }

    func testFixedDelayAndLevel() {
        let (g, d) = render(seats, sets: sets { $0.fixed_delay = 1; $0.fixed_level = 1; $0.level_db = -6; $0.over_delay = 0.002 })
        for k in speakers.indices {
            XCTAssertEqual(d[k], 0.002, accuracy: 1e-12)
            XCTAssertEqual(db(g[k]), -6, accuracy: 1e-4)
        }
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
