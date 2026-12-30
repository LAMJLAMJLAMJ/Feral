#if canImport(SwiftUI) && os(macOS)
import FeralScene
import SwiftUI

/// Window > Taps (⌥⌘L): one source's level and delay to every output it plays through, from every
/// group whatever its algorithm (and the LFE), live as the source moves. For checking and
/// debugging, like TiMax's level and delay faders per output, but one source at a time and compact:
/// step through sources with the arrows.
struct TapsView: View {
    @ObservedObject var model: EngineModel
    @State private var sourceID: UUID?

    var body: some View {
        if let state = model.state {
            TapsList(state: state, sourceID: $sourceID)
        } else {
            Text("Not connected").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct TapsList: View {
    let state: ShowState
    @Binding var sourceID: UUID?

    private var sources: [Source] { state.show.sources.sorted { $0.number < $1.number } }
    private var source: Source? { sourceID.flatMap { state.source($0) } ?? sources.first }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button { step(-1) } label: { Image(systemName: "chevron.left") }
                    .keyboardShortcut(.leftArrow, modifiers: [])
                    .help("Previous source (←)")
                Picker("Source", selection: Binding(get: { source?.id }, set: { sourceID = $0 })) {
                    ForEach(sources) { s in Text(s.label).tag(UUID?.some(s.id)) }
                }
                .frame(maxWidth: 260)
                Button { step(1) } label: { Image(systemName: "chevron.right") }
                    .keyboardShortcut(.rightArrow, modifiers: [])
                    .help("Next source (→)")
                Spacer()
                if let s = source {
                    Text(String(format: "x %.2f  y %.2f  z %.2f m", s.position.x, s.position.y, s.position.z))
                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
            .padding(8)
            Divider()
            content
        }
    }

    @ViewBuilder
    private var content: some View {
        if let s = source {
            let result = Result { try state.taps(of: s.id) }
            switch result {
            case .failure(let error):
                Text("\(error)").foregroundStyle(.orange).padding().frame(maxWidth: .infinity, maxHeight: .infinity)
            case .success(let rows) where rows.isEmpty:
                Text(s.mute ? "\(s.label) is muted." : "\(s.label) plays through no speakers (no sends, or its groups have no speakers).")
                    .foregroundStyle(.secondary).padding().frame(maxWidth: .infinity, maxHeight: .infinity)
            case .success(let rows):
                Table(rows) {
                    TableColumn("Out") { r in Text("\(r.output)").monospacedDigit() }.width(36)
                    TableColumn("Speaker") { r in Text(r.speaker).lineLimit(1) }.width(min: 80, ideal: 120)
                    TableColumn("Group") { r in Text(r.group).lineLimit(1) }.width(min: 60, ideal: 90)
                    TableColumn("Algorithm") { r in
                        Text(Renderer(rawValue: r.algorithm)?.title ?? "LFE").lineLimit(1).foregroundStyle(.secondary)
                    }.width(min: 60, ideal: 110)
                    TableColumn("Level") { r in LevelCell(db: r.levelDB) }.width(min: 120, ideal: 160)
                    TableColumn("Delay") { r in
                        Text(r.delayed ? String(format: "%.2f ms", r.delayMS) : "–").monospacedDigit()
                            .foregroundStyle(r.delayed ? .primary : .secondary)
                    }.width(72)
                    TableColumn("Speaker align / trim") { r in
                        Text(String(format: "%.2f ms  %+.1f dB", r.alignmentMS, r.trimDB)).monospacedDigit().foregroundStyle(.secondary)
                    }.width(min: 110, ideal: 130)
                }
                Text("Level includes the source, send and group gains; delay is the group's. Each speaker's own alignment and trim (right) come after. "
                     + "Worked out here with the engine's renderer at 20 °C; feral-cli taps uses engine.json's air temperature.")
                    .font(.caption2).foregroundStyle(.secondary).padding(6)
            }
        } else {
            Text("No sources").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func step(_ by: Int) {
        guard !sources.isEmpty else { return }
        let i = source.flatMap { s in sources.firstIndex { $0.id == s.id } } ?? 0
        sourceID = sources[(i + by + sources.count) % sources.count].id
    }
}

/// A level as a bar from -60 to +10 dB and its number.
private struct LevelCell: View {
    let db: Double?

    var body: some View {
        HStack(spacing: 6) {
            GeometryReader { g in
                let f = max(0, min(1, ((db ?? -60) + 60) / 70))
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 2).fill(Color.secondary.opacity(0.15))
                    RoundedRectangle(cornerRadius: 2).fill(Color.accentColor.opacity(0.8)).frame(width: g.size.width * f)
                }
            }
            .frame(height: 8)
            Text(db.map { String(format: "%+.1f dB", $0) } ?? "-∞").monospacedDigit().frame(width: 62, alignment: .trailing)
        }
    }
}

/// Window > Taps (⌥⌘L).
struct OpenTapsButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Taps (level and delay per output)") { openWindow(id: "taps") }
            .keyboardShortcut("l", modifiers: [.command, .option])
    }
}
#endif
