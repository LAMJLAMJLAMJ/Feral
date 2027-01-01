#if canImport(SwiftUI) && os(macOS)
import AppKit
import FeralControl
import FeralScene
import SwiftUI

// Window > Motion (⌥⌘T): clips that move sources along paths. A grid of tracks (columns: a source, a
// few sources or a source group) and scenes (rows); the tempo and the clock (internal, MIDI timecode
// or LTC) on top; a plan below to see, drag, size, turn and draw the selected clip's path; the
// inspector on the right. The engine plays the clips, so moves go on if the app quits.

/// The motion clock and the playing clips, 10 times a second while anything plays. Kept apart so
/// the main window does not redraw with it.
final class MotionStore: ObservableObject {
    @Published private(set) var status = MotionStatus()
    /// A copied clip, to paste into another cell.
    @Published var clipboard: MotionClip?

    func update(_ s: MotionStatus) { if s != status { status = s } }

    func clip(_ id: UUID) -> MotionClipStatus? { status.clip(id) }
}

extension MotionTrack {
    var color: Color { Color(hex: colour) ?? .pick(number + 7) }
}

extension MotionShape {
    var symbol: String {
        switch self {
        case .circle: return "circle"
        case .line: return "arrow.left.and.right"
        case .figure8: return "infinity"
        case .spiral: return "tornado"
        case .wander: return "scribble"
        case .path: return "scribble.variable"
        case .follow: return "figure.walk"
        case .triangle: return "triangle"
        case .square: return "square"
        case .waveshaper: return "waveform"
        case .swarm: return "sparkles"
        }
    }
}

/// Window > Motion (⌥⌘T).
struct OpenMotionButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Motion") { openWindow(id: "motion") }
            .keyboardShortcut("t", modifiers: [.command, .option])
    }
}

/// What the Motion window's inspector shows.
enum MotionPick: Hashable {
    case clip(UUID), track(UUID), scene(Int), timecode
}

struct MotionWindow: View {
    @ObservedObject var model: EngineModel

    var body: some View {
        if let state = model.state {
            MotionEditor(model: model, store: model.motionStore, state: state)
        } else {
            Text("Not connected").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct MotionEditor: View {
    @ObservedObject var model: EngineModel
    @ObservedObject var store: MotionStore
    let state: ShowState
    @State private var pick: MotionPick? = .timecode
    @State private var drawing = false

    private var motion: MotionSettings { state.show.motion }

    var body: some View {
        HSplitView {
            VStack(spacing: 0) {
                MotionTransportBar(model: model, store: store, state: state)
                Divider()
                VSplitView {
                    MotionGrid(model: model, store: store, state: state, pick: $pick)
                        .frame(minHeight: 160, idealHeight: 280)
                    MotionPlan(model: model, store: store, state: state, pick: pick, drawing: $drawing)
                        .frame(minHeight: 220)
                }
            }
            .frame(minWidth: 620)
            MotionInspector(model: model, store: store, state: state, pick: $pick, drawing: $drawing)
                .frame(minWidth: 280, idealWidth: 320, maxWidth: 420)
        }
    }
}

// MARK: - Sending

extension EngineModel {
    func setMotionTrack(_ track: MotionTrack) { apply(.setMotionTrack(track: track)) }

    func setClip(_ clip: MotionClip, in track: MotionTrack) {
        var t = track
        if let i = t.clips.firstIndex(where: { $0.id == clip.id }) { t.clips[i] = clip } else { t.clips.append(clip) }
        setMotionTrack(t)
    }

    func setMotionTransport(_ m: MotionSettings, tempo: MotionTempo? = nil, scenes: [MotionScene]? = nil,
                            triggers: [TimecodeTrigger]? = nil) {
        apply(.setMotionTransport(tempo: tempo ?? m.tempo, scenes: scenes ?? m.scenes, timecodeTriggers: triggers ?? m.timecodeTriggers))
    }

    func runMotion(_ verb: MotionAction.Verb, track: MotionTrack? = nil, row: Int? = nil, now: Bool = false) {
        send(.motion(action: MotionAction(verb, track: track.map { String($0.number) }, row: row.map(String.init), now: now)))
    }

    /// Copies (or moves) the clip in one cell to another; a clip already there is replaced.
    func copyClip(from: (track: UUID, row: Int), to: (track: UUID, row: Int), move: Bool) {
        guard let m = state?.show.motion else { return }
        do {
            for c in try MotionSettings.copy(m, from: from, to: to, move: move) { apply(c) }
        } catch { lastError = "\(error)" }
    }

    /// Pastes a copied clip into a cell, as a new clip.
    func pasteClip(_ clip: MotionClip, track: MotionTrack, row: Int) -> MotionClip {
        var c = clip
        c.id = UUID()
        c.row = row
        var t = track
        t.clips.removeAll { $0.row == row }
        t.clips.append(c)
        setMotionTrack(t)
        return c
    }

    /// A new clip of this shape on a track's row, sized to the speakers around the listener.
    func addClip(_ shape: MotionShape, track: MotionTrack, row: Int, state: ShowState) -> MotionClip {
        var c = MotionClip(row: row, shape: shape)
        let l = state.system.listener.position
        c.centre = Position(l.x, l.y, 1.6)
        let speakers = state.system.speakers.map(\.position)
        if !speakers.isEmpty {
            // Half the distance to the nearer speakers: a move inside the room.
            let r = speakers.map { hypot($0.x - l.x, $0.y - l.y) }.sorted()[speakers.count / 2]
            c.sizeX = max(2, (r * 1.2).rounded()); c.sizeY = c.sizeX
        }
        if shape == .follow { c.leader = state.show.sources.first { !track.members(in: state).contains($0.id) }?.id }
        if shape == .path {
            // A starting path to edit: a loose S.
            c.points = (0...40).map { k in
                let f = Double(k) / 40
                return Position(2 * f - 1, 0.6 * sin(f * 2 * .pi), 0)
            }
        }
        setClip(c, in: track)
        return c
    }
}

// MARK: - Transport

private struct MotionTransportBar: View {
    @ObservedObject var model: EngineModel
    @ObservedObject var store: MotionStore
    let state: ShowState

    var body: some View {
        let m = state.show.motion
        let s = store.status
        HStack(spacing: 10) {
            if m.tempo.sync == .none {
                Button { model.runMotion(s.rolling ? .pause : .play) } label: {
                    Image(systemName: s.rolling ? "pause.fill" : "play.fill").frame(width: 18)
                }
                .help(s.rolling ? "Pause the motion clock: every clip holds where it is" : "Run the motion clock again")
            }
            Button { model.runMotion(.stop) } label: { Image(systemName: "stop.fill").frame(width: 18) }
                .help("Stop every clip; their sources go back to cues where they are")
            Text(clockText(s))
                .font(.title3.monospacedDigit())
                .foregroundStyle(s.rolling ? Color.primary : Color.secondary)
                .frame(minWidth: 110, alignment: .leading)
                .help(m.tempo.sync == .none ? "The motion clock" : (s.rolling ? "Timecode running" : "No timecode: clips hold"))
            Divider().frame(height: 18)
            HStack(spacing: 4) {
                NumberField(title: "BPM", value: m.tempo.bpm) { v in
                    var t = m.tempo; t.bpm = min(max(v, 20), 400); model.setMotionTransport(m, tempo: t)
                }
                .frame(width: 52)
                Text("BPM").foregroundStyle(.secondary)
                Stepper(value: Binding(get: { m.tempo.beatsPerBar }, set: { v in
                    var t = m.tempo; t.beatsPerBar = min(max(v, 1), 32); model.setMotionTransport(m, tempo: t)
                }), in: 1...32) {
                    Text("\(m.tempo.beatsPerBar)/bar").monospacedDigit()
                }
            }
            HStack(spacing: 4) {
                Text("Speed").foregroundStyle(.secondary)
                NumberField(title: "Speed", value: m.tempo.speed) { v in
                    var t = m.tempo; t.speed = min(max(v, 0), 100); model.setMotionTransport(m, tempo: t)
                }
                .frame(width: 44)
                .help("Multiplies every clip's speed")
            }
            Divider().frame(height: 18)
            Picker("Clock", selection: Binding(get: { m.tempo.sync }, set: { v in
                var t = m.tempo
                t.sync = v
                if v == .ltc && t.ltcInput == nil { t.ltcInput = 1 }
                model.setMotionTransport(m, tempo: t)
            })) {
                ForEach(MotionSync.allCases, id: \.self) { Text($0.label).tag($0) }
            }
            .frame(width: 190)
            if m.tempo.sync == .ltc {
                Text("on input").foregroundStyle(.secondary)
                NumberField(title: "Input", value: Double(m.tempo.ltcInput ?? 1)) { v in
                    var t = m.tempo; t.ltcInput = min(max(Int(v), 1), 256); model.setMotionTransport(m, tempo: t)
                }
                .frame(width: 44)
            }
            Spacer()
        }
        .textFieldStyle(.roundedBorder)
        .controlSize(.small)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
    }

    private func clockText(_ s: MotionStatus) -> String {
        if let tc = s.timecode { return tc }
        if s.sync != .none { return "--:--:--:--" }
        let t = max(0, s.clock)
        return String(format: "%d:%02d:%04.1f", Int(t) / 3600, Int(t) / 60 % 60, t.truncatingRemainder(dividingBy: 60))
    }
}

// MARK: - The grid

private struct MotionGrid: View {
    @ObservedObject var model: EngineModel
    @ObservedObject var store: MotionStore
    let state: ShowState
    @Binding var pick: MotionPick?

    private let cellWidth: CGFloat = 128
    private let rowHeight: CGFloat = 46

    var body: some View {
        let m = state.show.motion
        let tracks = m.tracks.sorted { $0.number < $1.number }
        let lastRow = max(4, (m.rows.max() ?? 0) + 1)
        ScrollViewReader { proxy in
        ScrollView([.horizontal, .vertical]) {
            Grid(alignment: .leading, horizontalSpacing: 4, verticalSpacing: 4) {
                GridRow {
                    Text("Scenes").font(.caption.bold()).foregroundStyle(.secondary).frame(width: 120, alignment: .leading)
                    ForEach(tracks) { t in
                        MotionTrackHeader(model: model, state: state, track: t, pick: $pick).frame(width: cellWidth)
                    }
                    AddTrackMenu(model: model, state: state, pick: $pick)
                }
                ForEach(1...lastRow, id: \.self) { row in
                    GridRow {
                        MotionSceneHeader(model: model, store: store, state: state, row: row, pick: $pick)
                            .frame(width: 120, height: rowHeight)
                        ForEach(tracks) { t in
                            Group {
                                if let c = t.clip(row: row) {
                                    MotionClipCell(model: model, store: store, track: t, clip: c, selected: pick == .clip(c.id), pick: $pick)
                                } else {
                                    EmptyClipCell(model: model, store: store, state: state, track: t, row: row, pick: $pick)
                                }
                            }
                            .frame(width: cellWidth, height: rowHeight)
                            .id(MotionGrid.cellID(t.id, row))
                        }
                    }
                }
            }
            .padding(8)
        }
        .overlay(alignment: .bottomTrailing) {
            if tracks.count > 6 || lastRow > 6 {
                MotionMinimap(store: store, tracks: tracks, rows: lastRow) { t, row in
                    withAnimation { proxy.scrollTo(MotionGrid.cellID(t, row), anchor: .center) }
                }
                .padding(8)
            }
        }
        }
    }

    static func cellID(_ track: UUID, _ row: Int) -> String { "\(track)-\(row)" }
}

/// The whole grid in small: a dot per clip (green while it plays); click to scroll there.
private struct MotionMinimap: View {
    @ObservedObject var store: MotionStore
    let tracks: [MotionTrack]
    let rows: Int
    let go: (UUID, Int) -> Void

    var body: some View {
        let cell: CGFloat = max(4, min(10, 160 / CGFloat(max(tracks.count, rows))))
        VStack(alignment: .leading, spacing: 1) {
            ForEach(1...rows, id: \.self) { row in
                HStack(spacing: 1) {
                    ForEach(tracks) { t in
                        let c = t.clip(row: row)
                        let playing = c.flatMap { store.clip($0.id) } != nil
                        Rectangle()
                            .fill(c == nil ? Color.secondary.opacity(0.15) : playing ? Color.green : t.color.opacity(0.8))
                            .frame(width: cell, height: cell)
                            .contentShape(Rectangle())
                            .onTapGesture { go(t.id, row) }
                    }
                }
            }
        }
        .padding(4)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 5))
        .help("The whole grid: click to go there")
    }
}

private struct MotionTrackHeader: View {
    @ObservedObject var model: EngineModel
    let state: ShowState
    let track: MotionTrack
    @Binding var pick: MotionPick?

    var body: some View {
        let members = track.members(in: state).compactMap { state.source($0) }
        let group = track.sourceGroup.flatMap { state.sourceGroup($0) }
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 4) {
                RoundedRectangle(cornerRadius: 2).fill(track.color).frame(width: 4, height: 14)
                Text(track.label).font(.callout.bold()).lineLimit(1)
                Spacer(minLength: 0)
                MotionToggle(letter: "M", on: track.muted, colour: .orange) {
                    var t = track; t.muted.toggle(); model.setMotionTrack(t)
                }
                .help(track.muted ? "Muted: its clips play on but move nothing. Click to unmute" : "Mute: its clips play on but move nothing")
                MotionToggle(letter: "S", on: track.solo, colour: .yellow) {
                    var t = track; t.solo.toggle(); model.setMotionTrack(t)
                }
                .help("Solo: while any track is solo, only solo tracks move their sources")
                Button { model.runMotion(.stop, track: track) } label: { Image(systemName: "stop.fill").font(.caption2) }
                    .buttonStyle(.borderless)
                    .help("Stop this track's clip")
            }
            Text(group.map { "group \($0.name)" } ?? (members.isEmpty ? "no sources" : members.map { "\($0.number)" }.joined(separator: ", ")))
                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
        .padding(5)
        .background(RoundedRectangle(cornerRadius: 5).fill(pick == .track(track.id) ? Color.accentColor.opacity(0.2) : Color.secondary.opacity(0.08)))
        .contentShape(Rectangle())
        .onTapGesture { pick = .track(track.id) }
        .contextMenu {
            Button("Delete track \(track.label)", role: .destructive) {
                model.apply(.removeMotionTrack(id: track.id))
                if pick == .track(track.id) { pick = .timecode }
            }
        }
    }
}

/// A small lit letter: a track's mute or solo.
private struct MotionToggle: View {
    let letter: String
    let on: Bool
    let colour: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(letter).font(.caption2.bold()).frame(width: 14, height: 14)
                .foregroundStyle(on ? Color.black : Color.secondary)
                .background(RoundedRectangle(cornerRadius: 3).fill(on ? colour : Color.secondary.opacity(0.15)))
        }
        .buttonStyle(.plain)
    }
}

private struct AddTrackMenu: View {
    @ObservedObject var model: EngineModel
    let state: ShowState
    @Binding var pick: MotionPick?

    var body: some View {
        Menu {
            Section("A source") {
                ForEach(state.show.sources) { s in
                    Button(s.label) { add(sources: [s.id], group: nil, name: s.name) }
                }
            }
            if !state.show.sourceGroups.isEmpty {
                Section("A source group") {
                    ForEach(state.show.sourceGroups) { g in
                        Button(g.label) { add(sources: [], group: g.id, name: g.name) }
                    }
                }
            }
        } label: {
            Label("Track", systemImage: "plus")
        }
        .menuStyle(.button)
        .buttonStyle(.borderless)
        .fixedSize()
        .help("Add a track that moves a source or a source group")
        .disabled(state.show.sources.isEmpty)
    }

    private func add(sources: [UUID], group: UUID?, name: String?) {
        let n = (state.show.motion.tracks.map(\.number).max() ?? 0) + 1
        let t = MotionTrack(number: n, name: name, sources: sources, sourceGroup: group)
        model.setMotionTrack(t)
        pick = .track(t.id)
    }
}

private struct MotionSceneHeader: View {
    @ObservedObject var model: EngineModel
    @ObservedObject var store: MotionStore
    let state: ShowState
    let row: Int
    @Binding var pick: MotionPick?

    var body: some View {
        let m = state.show.motion
        let has = m.tracks.contains { $0.clip(row: row) != nil }
        let playing = m.tracks.compactMap { $0.clip(row: row) }.contains { store.clip($0.id)?.state == .playing }
        let paused = !playing && m.tracks.compactMap { $0.clip(row: row) }.contains { store.clip($0.id)?.state == .paused }
        HStack(spacing: 4) {
            Button { model.runMotion(.play, row: row) } label: {
                Image(systemName: "play.fill").foregroundStyle(playing ? Color.green : Color.primary)
            }
            .buttonStyle(.borderless)
            .disabled(!has)
            .help("Play every clip on this row")
            Button { model.runMotion(paused ? .resume : .pause, row: row) } label: {
                Image(systemName: paused ? "playpause.fill" : "pause.fill").foregroundStyle(paused ? Color.yellow : Color.primary)
            }
            .buttonStyle(.borderless)
            .disabled(!has)
            .help(paused ? "Resume this row's paused clips" : "Pause this row's clips")
            Button { model.runMotion(.stop, row: row) } label: { Image(systemName: "stop.fill") }
                .buttonStyle(.borderless)
                .disabled(!has)
                .help("Stop this row's clips")
            VStack(alignment: .leading, spacing: 0) {
                Text("\(row)").font(.callout.monospacedDigit().bold())
                Text(m.sceneName(row) ?? "").font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 4)
        .background(RoundedRectangle(cornerRadius: 5).fill(pick == .scene(row) ? Color.accentColor.opacity(0.2) : Color.clear))
        .contentShape(Rectangle())
        .onTapGesture { pick = .scene(row) }
    }
}

private struct MotionClipCell: View {
    @ObservedObject var model: EngineModel
    @ObservedObject var store: MotionStore
    let track: MotionTrack
    let clip: MotionClip
    let selected: Bool
    @Binding var pick: MotionPick?

    var body: some View {
        let s = store.clip(clip.id)
        let tint: Color = s?.state == .playing ? .green : s?.state == .queued ? .orange : s?.state == .paused ? .yellow
            : s?.state == .stopping ? .mint : track.color
        HStack(spacing: 5) {
            Button {
                if s == nil || s?.state == .paused { model.runMotion(s == nil ? .play : .resume, track: track, row: clip.row) }
                else { model.runMotion(.stop, track: track, row: clip.row) }
            } label: {
                Image(systemName: s?.state == .playing || s?.state == .queued || s?.state == .stopping ? "stop.fill" : "play.fill").frame(width: 14)
            }
            .buttonStyle(.borderless)
            .help(s == nil ? "Play this clip" : "Stop this clip")
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 3) {
                    Image(systemName: clip.shape.symbol).font(.caption)
                    Text(clip.label).font(.caption).lineLimit(1)
                }
                if let s, s.state != .queued {
                    let pass = s.progress - s.progress.rounded(.down)
                    ProgressView(value: min(max(pass, 0), 1)).progressViewStyle(.linear).controlSize(.mini)
                } else {
                    Text(lengthText).font(.caption2).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 5)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 6).fill(tint.opacity(s == nil ? 0.18 : 0.32)))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(selected ? Color.accentColor : tint.opacity(0.6), lineWidth: selected ? 2 : 1))
        .contentShape(Rectangle())
        .opacity(track.muted ? 0.5 : 1)
        .onTapGesture(count: 2) { model.runMotion(s == nil ? .play : .stop, track: track, row: clip.row) }
        .onTapGesture { pick = .clip(clip.id) }
        .draggable(MotionGrid.cellID(track.id, clip.row)) {
            Label(clip.label, systemImage: clip.shape.symbol).padding(4).background(track.color.opacity(0.4), in: RoundedRectangle(cornerRadius: 4))
        }
        .dropDestination(for: String.self) { items, _ in
            dropClip(items, on: track, row: clip.row, model: model)
        }
        .contextMenu {
            Button("Play") { model.runMotion(.play, track: track, row: clip.row) }
            Button("Play now (not on the beat)") { model.runMotion(.play, track: track, row: clip.row, now: true) }
            Button("Pause") { model.runMotion(.pause, track: track, row: clip.row) }
            Button("Stop") { model.runMotion(.stop, track: track, row: clip.row) }
            Divider()
            Button("Copy") { store.clipboard = clip }
            if let copied = store.clipboard, copied.id != clip.id {
                Button("Paste over this clip") { pick = .clip(model.pasteClip(copied, track: track, row: clip.row).id) }
            }
            Button("Duplicate to the next free row") {
                var c = clip
                c.id = UUID()
                c.row = (track.clips.map(\.row).max() ?? clip.row) + 1
                guard c.row <= MotionSettings.maxRows else { return }
                model.setClip(c, in: track)
            }
            Button("Delete clip", role: .destructive) {
                var t = track
                t.clips.removeAll { $0.id == clip.id }
                model.setMotionTrack(t)
                if selected { pick = .track(track.id) }
            }
        }
    }

    private var lengthText: String {
        let unit = clip.unit == .seconds ? "s" : clip.unit.rawValue
        let loop = clip.loop == .loop ? "loop" : clip.loop == .once ? "once" : "×\(clip.repeats)"
        return "\(clip.length.short) \(unit) · \(loop)"
    }
}

/// A clip dragged onto a cell (as "track-row"): moved there, or copied with ⌥ held.
private func dropClip(_ items: [String], on track: MotionTrack, row: Int, model: EngineModel) -> Bool {
    guard let item = items.first, item.count > 37, let id = UUID(uuidString: String(item.prefix(36))),
          let from = Int(item.dropFirst(37)) else { return false }
    if id == track.id && from == row { return false }
    model.copyClip(from: (id, from), to: (track.id, row), move: !NSEvent.modifierFlags.contains(.option))
    return true
}

private struct EmptyClipCell: View {
    @ObservedObject var model: EngineModel
    @ObservedObject var store: MotionStore
    let state: ShowState
    let track: MotionTrack
    let row: Int
    @Binding var pick: MotionPick?

    var body: some View {
        Menu {
            if let copied = store.clipboard {
                Button("Paste \(copied.label)") { pick = .clip(model.pasteClip(copied, track: track, row: row).id) }
                Divider()
            }
            ForEach(MotionShape.allCases, id: \.self) { shape in
                Button { pick = .clip(model.addClip(shape, track: track, row: row, state: state).id) } label: {
                    Label(shape.label, systemImage: shape.symbol)
                }
            }
        } label: {
            Image(systemName: "plus").foregroundStyle(.tertiary)
        }
        .menuStyle(.button)
        .buttonStyle(.borderless)
        .menuIndicator(.hidden)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [3])))
        .contentShape(Rectangle())
        .dropDestination(for: String.self) { items, _ in dropClip(items, on: track, row: row, model: model) }
        .help("Add or paste a clip on row \(row) of track \(track.label), or drag a clip here (⌥ to copy it)")
    }
}

// MARK: - The plan

private struct MotionPlan: View {
    @ObservedObject var model: EngineModel
    @ObservedObject var store: MotionStore
    let state: ShowState
    let pick: MotionPick?
    @Binding var drawing: Bool

    private enum Handle { case centre, size, turn }
    @State private var drag: (handle: Handle, clip: MotionClip, track: MotionTrack)?
    @State private var live: MotionClip?
    @State private var drawn: [Position] = []
    @State private var lastSent = Date.distantPast
    @State private var frozen: (minX: Double, maxX: Double, minY: Double, maxY: Double)?

    private var selected: (track: MotionTrack, clip: MotionClip)? {
        guard case .clip(let id)? = pick else { return nil }
        return state.show.motion.clip(id)
    }

    var body: some View {
        GeometryReader { geo in
            let frame = PlanFrame(bounds: frozen ?? bounds(), size: geo.size)
            Canvas { ctx, _ in
                drawSpeakers(ctx, frame)
                drawPaths(ctx, frame)
                drawSources(ctx, frame)
                if drawing { drawDrawn(ctx, frame) }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { g in changed(g, frame) }
                    .onEnded { g in ended(g, frame) }
            )
            .simultaneousGesture(SpatialTapGesture(count: 2).onEnded { t in doubleClicked(t.location, frame) })
            .overlay(alignment: .topLeading) {
                Group {
                    if drawing {
                        Text("Draw the path with the mouse; it is sent when you let go")
                    } else if selected != nil {
                        Text("Drag the dot to move the path, the square to size it, the ring to turn it; double-click a path to play or stop it")
                    }
                }
                .font(.caption).foregroundStyle(.secondary)
                .padding(.horizontal, 6).padding(.vertical, 3)
                .background(.bar, in: RoundedRectangle(cornerRadius: 4))
                .padding(8)
            }
        }
        .background(Color(nsColor: .textBackgroundColor).opacity(0.4))
    }

    private func bounds() -> (minX: Double, maxX: Double, minY: Double, maxY: Double) {
        var b = PlanFrame.bounds(state)
        if let c = live ?? selected?.clip {
            let r = max(c.sizeX, c.sizeY) / 2 + 1
            b.minX = min(b.minX, c.centre.x - r); b.maxX = max(b.maxX, c.centre.x + r)
            b.minY = min(b.minY, c.centre.y - r); b.maxY = max(b.maxY, c.centre.y + r)
        }
        return b
    }

    // Drawing

    private func drawSpeakers(_ ctx: GraphicsContext, _ f: PlanFrame) {
        for sp in state.system.speakers {
            let c = f.point(sp.position)
            var d = Path()
            d.move(to: CGPoint(x: c.x, y: c.y - 5)); d.addLine(to: CGPoint(x: c.x + 5, y: c.y))
            d.addLine(to: CGPoint(x: c.x, y: c.y + 5)); d.addLine(to: CGPoint(x: c.x - 5, y: c.y)); d.closeSubpath()
            ctx.fill(d, with: .color(.secondary.opacity(0.5)))
        }
        let l = f.point(state.system.listener.position)
        ctx.stroke(Path(ellipseIn: CGRect(x: l.x - 6, y: l.y - 6, width: 12, height: 12)), with: .color(.secondary), lineWidth: 1.5)
    }

    /// The path of every playing clip, faint, and the selected one's with its handles.
    private func drawPaths(_ ctx: GraphicsContext, _ f: PlanFrame) {
        let m = state.show.motion
        for s in store.status.clips where s.clip != selected?.clip.id {
            guard let found = m.clip(s.clip) else { continue }
            ctx.stroke(path(found.clip, f), with: .color(found.track.color.opacity(0.35)), lineWidth: 1.5)
        }
        guard let sel = selected else { return }
        let c = live ?? sel.clip
        guard c.shape != .follow else { return }
        ctx.stroke(path(c, f), with: .color(sel.track.color), lineWidth: 2.5)
        // Where it starts, and which way it goes.
        let a = f.point(c.point(at: 0)), b = f.point(c.point(at: 0.02))
        ctx.fill(Path(ellipseIn: CGRect(x: a.x - 3, y: a.y - 3, width: 6, height: 6)), with: .color(sel.track.color))
        var arrow = Path()
        arrow.move(to: a); arrow.addLine(to: b)
        ctx.stroke(arrow, with: .color(sel.track.color), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        let h = handles(c, f)
        ctx.fill(Path(ellipseIn: CGRect(x: h.centre.x - 6, y: h.centre.y - 6, width: 12, height: 12)), with: .color(.accentColor))
        ctx.fill(Path(CGRect(x: h.size.x - 5, y: h.size.y - 5, width: 10, height: 10)), with: .color(.accentColor))
        ctx.stroke(Path(ellipseIn: CGRect(x: h.turn.x - 6, y: h.turn.y - 6, width: 12, height: 12)), with: .color(.accentColor), lineWidth: 2)
        var stem = Path()
        stem.move(to: h.centre); stem.addLine(to: h.turn)
        ctx.stroke(stem, with: .color(.accentColor.opacity(0.4)), lineWidth: 1)
    }

    private func path(_ c: MotionClip, _ f: PlanFrame) -> Path {
        var p = Path()
        let passes = c.shape == .wander || c.shape == .swarm ? 3.0 : 1.0
        let n = c.shape == .wander || c.shape == .swarm ? 600 : 240
        for k in 0...n {
            let q = f.point(c.point(at: passes * Double(k) / Double(n) * 0.9999))
            if k == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        return p
    }

    private func handles(_ c: MotionClip, _ f: PlanFrame) -> (centre: CGPoint, size: CGPoint, turn: CGPoint) {
        let a = c.rotation * .pi / 180
        func at(_ x: Double, _ y: Double) -> CGPoint {
            f.point(c.centre.x + x * cos(a) - y * sin(a), c.centre.y + x * sin(a) + y * cos(a))
        }
        return (f.point(c.centre), at(c.sizeX / 2, c.sizeY / 2), at(0, -c.sizeY / 2 - 1))
    }

    private func drawSources(_ ctx: GraphicsContext, _ f: PlanFrame) {
        let moving = Set(store.status.clips.flatMap(\.sources))
        for s in state.show.sources {
            let c = f.point(s.position)
            let r: CGFloat = moving.contains(s.id) ? 7 : 5
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: .color(s.color.opacity(moving.contains(s.id) ? 1 : 0.6)))
            ctx.draw(Text("\(s.number)").font(.system(size: 8, weight: .bold)).foregroundColor(.white), at: c)
        }
    }

    private func drawDrawn(_ ctx: GraphicsContext, _ f: PlanFrame) {
        guard drawn.count > 1 else { return }
        var p = Path()
        p.move(to: f.point(drawn[0]))
        for q in drawn.dropFirst() { p.addLine(to: f.point(q)) }
        ctx.stroke(p, with: .color(.accentColor), style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
    }

    // Gestures

    /// Double-click on a path drawn here (the selected clip's, or a playing one's): plays it, or stops it
    /// if it plays.
    private func doubleClicked(_ at: CGPoint, _ f: PlanFrame) {
        guard !drawing else { return }
        let m = state.show.motion
        var candidates = store.status.clips.compactMap { m.clip($0.clip) }
        if let sel = selected, !candidates.contains(where: { $0.clip.id == sel.clip.id }) { candidates.append(sel) }
        var best: (track: MotionTrack, clip: MotionClip, d: CGFloat)?
        for (t, c) in candidates where c.shape != .follow {
            let passes = c.shape == .wander || c.shape == .swarm ? 3.0 : 1.0
            for k in 0...240 {
                let q = f.point(c.point(at: passes * Double(k) / 240 * 0.9999))
                let d = hypot(q.x - at.x, q.y - at.y)
                if d < (best?.d ?? 8) { best = (t, c, d) }
            }
        }
        guard let hit = best else { return }
        let playing = store.clip(hit.clip.id) != nil
        model.runMotion(playing ? .stop : .play, track: hit.track, row: hit.clip.row)
    }

    private func changed(_ g: DragGesture.Value, _ f: PlanFrame) {
        if frozen == nil { frozen = bounds() }
        guard let sel = selected else { return }
        let v = f.venue(g.location)
        if drawing {
            let p = Position(v.x, v.y, sel.clip.centre.z)
            if let last = drawn.last, hypot(last.x - p.x, last.y - p.y) < 0.05 { return }
            drawn.append(p)
            return
        }
        if drag == nil {
            let h = handles(sel.clip, f)
            func near(_ p: CGPoint) -> Bool { hypot(p.x - g.startLocation.x, p.y - g.startLocation.y) < 10 }
            if near(h.size) { drag = (.size, sel.clip, sel.track) }
            else if near(h.turn) { drag = (.turn, sel.clip, sel.track) }
            else if near(h.centre) { drag = (.centre, sel.clip, sel.track) }
            else { return }
        }
        guard let d = drag else { return }
        var c = d.clip
        let start = f.venue(g.startLocation)
        switch d.handle {
        case .centre:
            c.centre = Position(d.clip.centre.x + v.x - start.x, d.clip.centre.y + v.y - start.y, d.clip.centre.z)
        case .size:
            // In the clip's own frame: half the size each way from the centre.
            let a = -d.clip.rotation * .pi / 180
            let dx = v.x - d.clip.centre.x, dy = v.y - d.clip.centre.y
            let lx = dx * cos(a) - dy * sin(a), ly = dx * sin(a) + dy * cos(a)
            c.sizeX = max(0.2, (abs(lx) * 2 * 10).rounded() / 10)
            c.sizeY = max(0.2, (abs(ly) * 2 * 10).rounded() / 10)
        case .turn:
            let dx = v.x - d.clip.centre.x, dy = v.y - d.clip.centre.y
            // The ring starts at -y (towards the stage) from the centre.
            var deg = atan2(dx, -dy) * 180 / .pi
            deg = (deg / 5).rounded() * 5
            c.rotation = deg
        }
        live = c
        if Date().timeIntervalSince(lastSent) > 0.05 {
            lastSent = Date()
            model.setClip(c, in: d.track)
        }
    }

    private func ended(_ g: DragGesture.Value, _ f: PlanFrame) {
        defer { frozen = nil }
        if drawing, let sel = selected {
            if drawn.count > 2 {
                var c = sel.clip
                c.setPath(drawn: drawn)
                model.setClip(c, in: sel.track)
            }
            drawn = []
            drawing = false
            return
        }
        if let d = drag, let c = live { model.setClip(c, in: d.track) }
        drag = nil
        live = nil
    }
}

// MARK: - The inspector

private struct MotionInspector: View {
    @ObservedObject var model: EngineModel
    @ObservedObject var store: MotionStore
    let state: ShowState
    @Binding var pick: MotionPick?
    @Binding var drawing: Bool

    var body: some View {
        let m = state.show.motion
        switch pick {
        case .clip(let id)?:
            if let found = m.clip(id) {
                MotionClipInspector(model: model, store: store, state: state, track: found.track, clip: found.clip, drawing: $drawing)
            } else {
                TimecodeInspector(model: model, store: store, state: state)
            }
        case .track(let id)?:
            if let t = m.track(id) {
                MotionTrackInspector(model: model, state: state, track: t, pick: $pick)
            } else {
                TimecodeInspector(model: model, store: store, state: state)
            }
        case .scene(let row)?:
            MotionSceneInspector(model: model, state: state, row: row)
        case .timecode?, nil:
            TimecodeInspector(model: model, store: store, state: state)
        }
    }
}

private struct MotionClipInspector: View {
    @ObservedObject var model: EngineModel
    @ObservedObject var store: MotionStore
    let state: ShowState
    let track: MotionTrack
    let clip: MotionClip
    @Binding var drawing: Bool
    @State private var name = ""

    private func set(_ change: (inout MotionClip) -> Void) {
        var c = clip
        change(&c)
        do { try c.check("clip") } catch { model.lastError = "\(error)"; return }
        model.setClip(c, in: track)
    }

    private func field(_ title: String, _ value: Double, _ unit: String = "", _ change: @escaping (inout MotionClip, Double) -> Void) -> some View {
        LabeledContent(title) {
            HStack(spacing: 4) {
                NumberField(title: title, value: value) { v in set { change(&$0, v) } }
                    .labelsHidden()
                    .frame(width: 64)
                if !unit.isEmpty { Text(unit).foregroundStyle(.secondary) }
            }
        }
    }

    var body: some View {
        let s = store.clip(clip.id)
        Form {
            Section {
                TextField("Name", text: $name, prompt: Text(clip.shape.label))
                    .onSubmit { set { $0.name = name.isEmpty ? nil : name } }
                    .onAppear { name = clip.name ?? "" }
                    .onChange(of: clip.id) { _, _ in name = clip.name ?? "" }
                Picker("Shape", selection: Binding(get: { clip.shape }, set: { v in set { $0.shape = v } })) {
                    ForEach(MotionShape.allCases, id: \.self) { Label($0.label, systemImage: $0.symbol).tag($0) }
                }
                LabeledContent("Track \(track.label), row \(clip.row)") {
                    HStack {
                        Button { model.runMotion(.play, track: track, row: clip.row) } label: { Image(systemName: "play.fill") }
                            .help("Play from the start")
                        Button { model.runMotion(s?.state == .paused ? .resume : .pause, track: track, row: clip.row) } label: {
                            Image(systemName: s?.state == .paused ? "playpause.fill" : "pause.fill")
                        }
                        .disabled(s == nil)
                        Button { model.runMotion(.stop, track: track, row: clip.row) } label: { Image(systemName: "stop.fill") }
                            .disabled(s == nil)
                    }
                }
                if let s { Text("\(s.state.rawValue.capitalized), pass \(String(format: "%.2f", s.progress))").foregroundStyle(.secondary) }
            }
            if clip.shape == .follow {
                Section("Follow") {
                    Picker("Leader", selection: Binding(get: { clip.leader }, set: { v in set { $0.leader = v } })) {
                        Text("None").tag(UUID?.none)
                        ForEach(state.show.sources) { Text($0.label).tag(UUID?.some($0.id)) }
                    }
                    field("Later by", clip.delaySeconds, "s") { $0.delaySeconds = min(max($1, 0), MotionSettings.maxFollowDelay) }
                    Toggle("Mirror left and right", isOn: Binding(get: { clip.flipX }, set: { v in set { $0.flipX = v } }))
                    Toggle("Mirror front and back", isOn: Binding(get: { clip.flipY }, set: { v in set { $0.flipY = v } }))
                    Text("Mirroring is about the centre below.").font(.caption).foregroundStyle(.secondary)
                }
            }
            Section("Path") {
                field("Centre x", clip.centre.x, "m") { $0.centre.x = $1 }
                field("Centre y", clip.centre.y, "m") { $0.centre.y = $1 }
                field("Height", clip.centre.z, "m") { $0.centre.z = $1 }
                if clip.shape != .follow {
                    field("Width", clip.sizeX, "m") { $0.sizeX = max($1, 0) }
                    field("Depth", clip.sizeY, "m") { $0.sizeY = max($1, 0) }
                    field("Rise", clip.sizeZ, "m") { $0.sizeZ = max($1, 0) }
                    field("Rotation", clip.rotation, "°") { $0.rotation = $1 }
                    field("Tilt", clip.tilt, "°") { $0.tilt = $1 }
                }
                switch clip.shape {
                case .figure8:
                    field("Across", clip.frequencyX, "×") { $0.frequencyX = $1 }
                    field("Up and down", clip.frequencyY, "×") { $0.frequencyY = $1 }
                    field("Phase", clip.phase, "°") { $0.phase = $1 }
                case .spiral:
                    field("Turns", clip.turns) { $0.turns = $1 }
                    field("Inner", clip.inner, "of the size") { $0.inner = min(max($1, 0), 0.99) }
                case .waveshaper:
                    Picker("Wave", selection: Binding(get: { clip.waveform }, set: { v in set { $0.waveform = v } })) {
                        ForEach(MotionWaveform.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    field("Waves across", clip.cycles) { $0.cycles = min(max($1, 0.1), 100) }
                    field("Phase", clip.phase, "°") { $0.phase = $1 }
                case .swarm:
                    field("Spread", clip.swarmSpread, "of the box") { $0.swarmSpread = min(max($1, 0), 1) }
                    field("Jitter", clip.swarmSpeed, "× faster") { $0.swarmSpeed = min(max($1, 0), 100) }
                    Text("Each source strays round a centre that wanders inside the box.").font(.caption).foregroundStyle(.secondary)
                case .path:
                    LabeledContent("Drawn") { Text("\(clip.points.count) points") }
                    Toggle("Join the end to the start", isOn: Binding(get: { clip.closed }, set: { v in set { $0.closed = v } }))
                    Button(drawing ? "Drawing… (draw on the plan)" : "Draw a new path on the plan") { drawing.toggle() }
                default:
                    EmptyView()
                }
            }
            Section("Timing") {
                LabeledContent("Length") {
                    HStack(spacing: 4) {
                        NumberField(title: "Length", value: clip.length) { v in set { $0.length = max(v, 0.01) } }.labelsHidden().frame(width: 64)
                        Picker("", selection: Binding(get: { clip.unit }, set: { v in set { $0.unit = v } })) {
                            ForEach(MotionUnit.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        .labelsHidden().frame(width: 90)
                    }
                }
                field("Speed", clip.speed, "×") { $0.speed = min(max($1, 0), 100) }
                field("Start point", clip.offset, "of a pass") { $0.offset = min(max($1, 0), 1) }
                Picker("Direction", selection: Binding(get: { clip.direction }, set: { v in set { $0.direction = v } })) {
                    Text("Forward").tag(MotionDirection.forward)
                    Text("Backward").tag(MotionDirection.backward)
                    Text("There and back").tag(MotionDirection.pingPong)
                }
                .disabled(!clip.shape.hasDirection)
                Picker("Easing", selection: Binding(get: { clip.easing }, set: { v in set { $0.easing = v } })) {
                    ForEach(MotionEasing.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                .disabled(!clip.shape.hasDirection)
                Picker("Plays", selection: Binding(get: { clip.loop }, set: { v in set { $0.loop = v } })) {
                    Text("Round and round").tag(MotionLoop.loop)
                    Text("Once").tag(MotionLoop.once)
                    Text("A number of passes").tag(MotionLoop.repeat)
                }
                if clip.loop == .repeat {
                    field("Passes", Double(clip.repeats)) { $0.repeats = min(max(Int($1), 1), 10_000) }
                }
                if clip.loop != .loop {
                    Picker("Then", selection: Binding(get: { clip.finish }, set: { v in
                        set { $0.finish = v; if v == .jump && $0.jumpRow == nil { $0.jumpRow = 1 } }
                    })) {
                        Text("Stop (back to cues)").tag(MotionFinish.stop)
                        Text("The next row's clip").tag(MotionFinish.next)
                        Text("The row above's clip").tag(MotionFinish.previous)
                        Text("The track's first clip").tag(MotionFinish.first)
                        Text("Another clip at random").tag(MotionFinish.random)
                        Text("The clip on a row").tag(MotionFinish.jump)
                    }
                    if clip.finish == .jump {
                        field("Row", Double(clip.jumpRow ?? 1)) { $0.jumpRow = min(max(Int($1), 1), MotionSettings.maxRows) }
                    }
                }
                Picker("Starts", selection: Binding(get: { clip.startOn }, set: { v in set { $0.startOn = v } })) {
                    Text("At once").tag(MotionStart.free)
                    Text("On the next beat").tag(MotionStart.beat)
                    Text("On the next bar").tag(MotionStart.bar)
                }
                field("Fade in (glide on)", clip.glideSeconds, "s") { $0.glideSeconds = min(max($1, 0), 60) }
                field("Fade out (glide home)", clip.fadeOutSeconds, "s") { $0.fadeOutSeconds = min(max($1, 0), 60) }
                Text("Fade out: when stopped, the sources glide back to where they were before the clip. 0 leaves them where they are.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if track.members(in: state).count > 1 {
                Section("Several sources") {
                    Picker("Sources", selection: Binding(get: { clip.groupMode }, set: { v in set { $0.groupMode = v } })) {
                        Text("Spread along the path").tag(MotionGroupMode.spread)
                        Text("Keep their shape").tag(MotionGroupMode.keepShape)
                    }
                    if clip.groupMode == .spread {
                        field("Spacing", clip.spacing, "of a pass") { $0.spacing = min(max($1, 0), 1) }
                        field("Scatter", clip.scatter, "off the path") { $0.scatter = min(max($1, 0), 1) }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct MotionTrackInspector: View {
    @ObservedObject var model: EngineModel
    let state: ShowState
    let track: MotionTrack
    @Binding var pick: MotionPick?
    @State private var name = ""

    var body: some View {
        Form {
            Section("Track \(track.number)") {
                TextField("Name", text: $name)
                    .onSubmit { var t = track; t.name = name.isEmpty ? nil : name; model.setMotionTrack(t) }
                    .onAppear { name = track.name ?? "" }
                    .onChange(of: track.id) { _, _ in name = track.name ?? "" }
                Toggle("Mute (its clips play on but move nothing)", isOn: Binding(get: { track.muted }, set: { v in
                    var t = track; t.muted = v; model.setMotionTrack(t)
                }))
                Toggle("Solo (only solo tracks move)", isOn: Binding(get: { track.solo }, set: { v in
                    var t = track; t.solo = v; model.setMotionTrack(t)
                }))
                Picker("Moves", selection: Binding(get: { track.sourceGroup }, set: { v in
                    var t = track; t.sourceGroup = v; model.setMotionTrack(t)
                })) {
                    Text("The sources ticked below").tag(UUID?.none)
                    ForEach(state.show.sourceGroups) { Text("Group \($0.label)").tag(UUID?.some($0.id)) }
                }
            }
            if track.sourceGroup == nil {
                Section("Sources") {
                    ForEach(state.show.sources) { s in
                        Toggle(s.label, isOn: Binding(get: { track.sources.contains(s.id) }, set: { on in
                            var t = track
                            if on { t.sources.append(s.id) } else { t.sources.removeAll { $0 == s.id } }
                            model.setMotionTrack(t)
                        }))
                    }
                }
            }
            Section {
                Button("Stop this track") { model.runMotion(.stop, track: track) }
                Button("Delete track", role: .destructive) {
                    model.apply(.removeMotionTrack(id: track.id))
                    pick = .timecode
                }
            }
        }
        .formStyle(.grouped)
    }
}

private struct MotionSceneInspector: View {
    @ObservedObject var model: EngineModel
    let state: ShowState
    let row: Int
    @State private var name = ""

    var body: some View {
        let m = state.show.motion
        Form {
            Section("Scene \(row)") {
                TextField("Name", text: $name)
                    .onSubmit {
                        var scenes = m.scenes.filter { $0.row != row }
                        if !name.isEmpty { scenes.append(MotionScene(row: row, name: name)) }
                        model.setMotionTransport(m, scenes: scenes.sorted { $0.row < $1.row })
                    }
                    .onAppear { name = m.sceneName(row) ?? "" }
                    .onChange(of: row) { _, r in name = m.sceneName(r) ?? "" }
                HStack {
                    Button("Play") { model.runMotion(.play, row: row) }
                    Button("Play now") { model.runMotion(.play, row: row, now: true) }
                    Button("Pause") { model.runMotion(.pause, row: row) }
                    Button("Resume") { model.runMotion(.resume, row: row) }
                    Button("Stop") { model.runMotion(.stop, row: row) }
                }
            }
            Section("From a cue, OSC or a console") {
                Text("OSC: /feral/motion/scene/\(row)/play").textSelection(.enabled)
                Text("Trigger: feral-cli trigger add program \(row) motion play scene \(row)").textSelection(.enabled)
                Text("A cue plays it when the cue's motion lists it (Cues inspector, or show.json).").foregroundStyle(.secondary)
            }
            .font(.caption)
        }
        .formStyle(.grouped)
    }
}

/// The cue inspector's motion: scenes and clips the cue plays or stops as it runs.
struct CueMotionSection: View {
    @ObservedObject var model: EngineModel
    let state: ShowState
    let cue: Cue
    @State private var verb = MotionAction.Verb.play
    @State private var row = "1"

    var body: some View {
        Section("Motion") {
            ForEach(Array(cue.motion.enumerated()), id: \.offset) { k, a in
                HStack {
                    Text(a.description)
                    Spacer()
                    Button {
                        var c = cue
                        c.motion.remove(at: k)
                        model.apply(.setCue(cue: c))
                    } label: { Image(systemName: "minus.circle") }
                    .buttonStyle(.borderless)
                }
            }
            HStack {
                Picker("", selection: $verb) {
                    Text("Play").tag(MotionAction.Verb.play)
                    Text("Stop").tag(MotionAction.Verb.stop)
                    Text("Pause").tag(MotionAction.Verb.pause)
                    Text("Resume").tag(MotionAction.Verb.resume)
                }
                .labelsHidden()
                .frame(width: 90)
                Text("scene")
                TextField("Row", text: $row, prompt: Text("row")).labelsHidden().frame(width: 50)
                Button("Add") {
                    var c = cue
                    c.motion.append(MotionAction(verb, row: row))
                    model.apply(.setCue(cue: c))
                }
                .disabled(state.show.motion.row(matching: row) == nil)
            }
            Button("Stop every clip when this cue runs") {
                var c = cue
                c.motion.append(MotionAction(.stop))
                model.apply(.setCue(cue: c))
            }
            .disabled(cue.motion.contains(MotionAction(.stop)))
        }
    }
}

/// With nothing picked: the clock, and the timecode triggers.
private struct TimecodeInspector: View {
    @ObservedObject var model: EngineModel
    @ObservedObject var store: MotionStore
    let state: ShowState
    @State private var time = "01:00:00:00"
    @State private var kind = 0
    @State private var target = "1"

    var body: some View {
        let m = state.show.motion
        Form {
            Section("Clock") {
                LabeledContent("Follows", value: m.tempo.sync.label + (m.tempo.sync == .ltc ? " on input \(m.tempo.ltcInput ?? 1)" : ""))
                LabeledContent("Now", value: store.status.timecode ?? Timecode.label(store.status.clock, fps: m.tempo.fps))
                LabeledContent("Running", value: store.status.rolling ? "yes" : "no")
                TimecodeRateControls(model: model, motion: m)
            }
            Section("Timecode triggers") {
                if m.timecodeTriggers.isEmpty { Text("None yet").foregroundStyle(.secondary) }
                ForEach(m.timecodeTriggers.sorted { $0.seconds < $1.seconds }) { t in
                    HStack {
                        Text(Timecode.label(t.seconds, fps: m.tempo.fps)).monospacedDigit()
                        Text(state.describe(t.action)).lineLimit(1)
                        Spacer()
                        Button { model.setMotionTransport(m, triggers: m.timecodeTriggers.filter { $0.id != t.id }) } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.borderless)
                    }
                }
                TextField("At (HH:MM:SS:FF)", text: $time)
                Picker("Do", selection: $kind) {
                    Text("Play scene").tag(0)
                    Text("Stop scene").tag(1)
                    Text("GO cue").tag(2)
                    Text("Stop every clip").tag(3)
                    Text("Recall snapshot").tag(4)
                }
                if kind != 3 { TextField(kind == 2 ? "Cue" : kind == 4 ? "Snapshot" : "Scene (row)", text: $target) }
                Button("Add trigger") {
                    guard let s = Timecode.seconds(time, fps: m.tempo.fps) else {
                        model.lastError = "A time is HH:MM:SS:FF (\(m.tempo.fps) fps)"; return
                    }
                    let action: TriggerAction
                    switch kind {
                    case 0: action = .motion(action: MotionAction(.play, row: target))
                    case 1: action = .motion(action: MotionAction(.stop, row: target))
                    case 2: action = .go(cue: target)
                    case 4:
                        guard let snap = state.snapshot(matching: target) else { model.lastError = "No snapshot \(target)"; return }
                        action = .recall(snapshot: snap.id.uuidString, fadeSeconds: nil)
                    default: action = .motion(action: MotionAction(.stop))
                    }
                    model.setMotionTransport(m, triggers: m.timecodeTriggers + [TimecodeTrigger(seconds: s, action: action)])
                }
            }
            Section {
                Text("Pick a clip, a track or a scene in the grid to edit it.").foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}
#endif
