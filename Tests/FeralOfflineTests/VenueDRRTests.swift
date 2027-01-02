import FeralCore
import FeralOffline
import FeralScene
import Foundation
import XCTest

/// The virtual venue behaves like a hall: one speaker's direct sound and its reverb match at about
/// the critical distance, 10^(-reverbDB/20) m (7.9 m at -18 dB).
final class VenueDRRTests: XCTestCase {
    func testOneSpeakersReverbMatchesItsDirectSoundAtTheCriticalDistance() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = root.appendingPathComponent("examples/virtual-venue.json")
        var base = try EngineConfig.load(from: url)
        base.testSignal = .off
        base.testMotion = nil
        base.show = root.appendingPathComponent("examples/virtual-venue.feralshow").path
        let state = try ShowFile.open(for: base, configURL: url).state
        let config = state.engineConfig(base: base)
        let c = Calibrator(state: state, config: config)
        let mics = c.mics
        var points: [(Double, Double)] = []
        for job in try c.jobs(for: .transfer).prefix(8) {
            let renderer = try OfflineRenderer(config: config)
            let m = try CalibrationRunner.run(job, options: CalibrationOptions(levelDB: -30, seconds: 2), core: renderer.core,
                                              blockFrames: config.bufferFrames) { renderer.renderSilentBuffer() }
            guard case .output(let o) = job.play, let sp = state.system.speakers.first(where: { $0.output == o + 1 }) else { continue }
            for mic in mics {
                guard let ir = m.responses[mic.input - 1] else { continue }
                let d = sp.position.distance(to: mic.position)
                points.append((d, Acoustics.directToReverberant(ir, sampleRate: config.sampleRate).drrDB))
            }
        }
        // DRR = 20 log10(rc / d): fit rc.
        let rcs = points.map { $0.0 * pow(10, $0.1 / 20) }.sorted()
        let rc = rcs[rcs.count / 2]
        print("venue critical distance", rc, points.map { String(format: "%.1f m %+.1f dB", $0.0, $0.1) })
        XCTAssertEqual(rc, 7.9, accuracy: 2.5)
    }
}
