import FeralOffline
import FeralScene
import Foundation
import XCTest

/// The reverb must never reach the speakers before the direct sound, also when the direct sound
/// comes late from a Delay group (its precedence, 10 ms by default).
final class ReverbTimingTests: XCTestCase {
    private func onsetMS(_ y: [[Float]], rate: Double) -> Double? {
        let first = y.compactMap { $0.firstIndex { abs($0) > 1e-4 } }.min()
        return first.map { Double($0) / rate * 1000 }
    }

    func testReverbStartsAfterTheDirectSound() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = root.appendingPathComponent("examples/stage-test.json")
        var base = try EngineConfig.load(from: url)
        base.testSignal = .off
        let opened = try ShowFile.open(for: base, configURL: url)
        // Source 2 plays only through the Delay group "Main", so its direct sound starts at 10 ms.
        for preset in [Room.Preset.studio, .club, .hall] {
            for early in [false, true] {
                var state = opened.state
                let room = Room(number: 1, name: "R").with(preset)
                _ = try state.apply(.setRoom(room: room))
                let source = state.show.sources[1]
                let dry = state.engineConfig(base: base)
                _ = try state.apply(.updateSources(updates: [
                    SourceUpdate(id: source.id, values: SourceValues(reverb: SourceReverb(room: room.id, early: early)))]))
                let wet = state.engineConfig(base: base)
                let n = Int(0.2 * dry.sampleRate)
                var x = [[Float]](repeating: [], count: dry.inputs)
                x[source.input - 1] = [1] + [Float](repeating: 0, count: n - 1)
                let a = try OfflineRenderer(config: dry).render(length: n, input: x)
                let b = try OfflineRenderer(config: wet).render(length: n, input: x)
                let reverb = zip(b, a).map { zip($0, $1).map { $0 - $1 } }
                let direct = try XCTUnwrap(onsetMS(a, rate: dry.sampleRate))
                let first = try XCTUnwrap(onsetMS(reverb, rate: dry.sampleRate), "\(preset) made no reverb")
                XCTAssertEqual(direct, 10, accuracy: 0.1)
                XCTAssertGreaterThan(first, direct, "\(preset), early \(early): reverb at \(first) ms, direct at \(direct) ms")
            }
        }
    }
}
