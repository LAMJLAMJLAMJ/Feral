import Foundation

/// A change to the show. Every client (the app, feral-cli, OSC, MIDI and cues) changes the show only
/// through commands; the engine applies them, writes each to the journal and sends it to every
/// client, which applies it to its own copy. Commands carry every id they need and apply the same way
/// each time, so replaying the journal brings back exactly the state that was live.
public enum Command: Codable, Equatable {
    /// Moves sources or changes their live values (position, gain, mute, width, sends, LFE send).
    case updateSources(updates: [SourceUpdate])
    /// Adds a source, or replaces the one with the same id.
    case setSource(source: Source)
    case removeSource(id: UUID)
    /// Adds a speaker, or replaces the one with the same id (its position or its system layer).
    case setSpeaker(speaker: Speaker)
    /// Adds or replaces several speakers at once (a multiple selection's edit), with one rebuild.
    case setSpeakers(speakers: [Speaker])
    case removeSpeaker(id: UUID)
    /// Adds a group, or replaces the one with the same id.
    case setGroup(group: SpeakerGroup)
    case removeGroup(id: UUID)
    case setLFESpeakers(speakers: [UUID])
    /// Sets the LFE group's algorithm and level.
    case setLFE(mode: LFEMode, gainDB: Double)
    /// Moves or turns the listening point that azimuth, elevation and distance are measured from.
    case setListener(listener: Listener)
    /// Replaces the audience areas (Robin Plus groups time their speakers from them).
    case setAudience(areas: [AudienceArea])
    /// Adds a speaker set (TiMax speaker type), or replaces the one with the same id.
    case setSpeakerSet(set: SpeakerSet)
    /// Removes a speaker set; its speakers are in none.
    case removeSpeakerSet(id: UUID)
    /// Adds a source group, or replaces the one with the same id (members, gain, mute, name).
    case setSourceGroup(group: SourceGroup)
    case removeSourceGroup(id: UUID)
    /// Stores the sources' current values as a snapshot (adding it, or updating the one with that id).
    case captureSnapshot(capture: SnapshotCapture)
    /// Adds a snapshot as given, or replaces the one with the same id (a rename or a new fade time).
    case setSnapshot(snapshot: Snapshot)
    case removeSnapshot(id: UUID)
    /// Adds a cue, or replaces the one with the same id.
    case setCue(cue: Cue)
    case removeCue(id: UUID)
    case renameShow(name: String)
    /// Replaces the show's control settings: the ADM-OSC box, the trigger map, the MSC device id.
    case setControl(control: ControlSettings)
    /// Adds a reverb room, or replaces the one with the same id.
    case setRoom(room: Room)
    /// Removes a room; the sources that played into it play into none.
    case removeRoom(id: UUID)
    /// Adds a motion track (with its clips), or replaces the one with the same id.
    case setMotionTrack(track: MotionTrack)
    case removeMotionTrack(id: UUID)
    /// Sets the motion tempo and clock, the scenes' names and the timecode triggers (tracks stay).
    case setMotionTransport(tempo: MotionTempo, scenes: [MotionScene], timecodeTriggers: [TimecodeTrigger])
    /// Changes rooms' sound (a snapshot recall's fade); rooms that no longer exist are skipped.
    case updateRooms(updates: [RoomValues])
    /// Mutes or unmutes every room mic's Early Matrix (the matrix's global mute).
    case setEarlyMute(mute: Bool)
    /// Sets the Master and Reverb faders and their mutes.
    case setMix(mix: Mix)
    /// Sets the active acoustics calibration (the mics' shared EQs and gain, the lock); none clears it.
    case setCalibration(calibration: Calibration?)
    /// Empties the show back to a clean start, keeping only its name: sources, source groups,
    /// snapshots, cues, rooms, motion, control settings, faders and calibration all go. With
    /// `keepSpeakers` the speakers, the LFE group, the listener, audience areas, speaker sets and
    /// output groups stay; without it they go too. engine.json (device, patch) is not touched.
    case resetShow(keepSpeakers: Bool)

    /// The sources whose values the command sets directly, so a fade running on them stops.
    public var touchedSources: [UUID] {
        switch self {
        case .updateSources(let updates): return updates.map(\.id)
        case .setSource(let source): return [source.id]
        case .removeSource(let id): return [id]
        default: return []
        }
    }

    /// The rooms whose settings the command sets directly, so a fade running on them stops.
    /// Whether the command sets the Master and Reverb faders (so a fade running on them stops).
    public var touchesMix: Bool { if case .setMix = self { return true }; return false }

    public var touchedRooms: [UUID] {
        switch self {
        case .setRoom(let room): return [room.id]
        case .removeRoom(let id): return [id]
        default: return []
        }
    }
}

/// The show and its system layer, as the engine holds it and every client mirrors it.
public struct ShowState: Equatable {
    public var show: Show
    public var system: SystemLayer

    public init(show: Show, system: SystemLayer = SystemLayer()) {
        self.show = show; self.system = system
    }

    /// What applying a command needs the renderer to do.
    public enum Change: Equatable {
        /// Nothing is heard differently (a snapshot, a cue, a name).
        case none
        /// Only these sources' taps change.
        case sources([UUID])
        /// Only rooms' settings changed (their sound, size or speakers): the renderer keeps its groups.
        case rooms
        /// The layout changed: the renderer is rebuilt. `crossfade` asks for the slow group crossfade
        /// (groups, sends or renderers changed) rather than the one-buffer ramp (a speaker moved).
        case layout(crossfade: Bool)
    }

    // MARK: Lookups

    public func sourceIndex(_ id: UUID) -> Int? { show.sources.firstIndex { $0.id == id } }
    public func source(_ id: UUID) -> Source? { show.sources.first { $0.id == id } }
    public func speaker(_ id: UUID) -> Speaker? { system.speakers.first { $0.id == id } }
    public func group(_ id: UUID) -> SpeakerGroup? { show.groups.first { $0.id == id } }
    public func sourceGroup(_ id: UUID) -> SourceGroup? { show.sourceGroups.first { $0.id == id } }
    /// The source groups a source is in.
    public func sourceGroups(of source: UUID) -> [SourceGroup] { show.sourceGroups.filter { $0.sources.contains(source) } }
    public var nextSourceGroupNumber: Int { (show.sourceGroups.map(\.number).max() ?? 0) + 1 }
    public var nextGroupNumber: Int { (show.groups.map(\.number).max() ?? 0) + 1 }
    public func speakerSet(_ id: UUID) -> SpeakerSet? { system.speakerSets.first { $0.id == id } }
    public var nextSpeakerSetNumber: Int { (system.speakerSets.map(\.number).max() ?? 0) + 1 }
    public func snapshot(_ id: UUID) -> Snapshot? { show.snapshots.first { $0.id == id } }
    public func cue(_ id: UUID) -> Cue? { show.cues.first { $0.id == id } }
    public func room(_ id: UUID) -> Room? { show.rooms.first { $0.id == id } }
    public var nextRoomNumber: Int { (show.rooms.map(\.number).max() ?? 0) + 1 }

    /// A source by its number or id, as typed.
    public func source(matching text: String) -> Source? {
        if let n = Int(text) { return show.sources.first { $0.number == n } }
        return UUID(uuidString: text).flatMap { source($0) }
    }

    /// A snapshot by its number, its id or its name, as typed.
    public func snapshot(matching text: String) -> Snapshot? {
        if let n = Int(text), let s = show.snapshots.first(where: { $0.number == n }) { return s }
        if let id = UUID(uuidString: text), let s = snapshot(id) { return s }
        return show.snapshots.first { $0.name.lowercased() == text.lowercased() }
    }

    /// A cue by its number ("12.5") or id.
    public func cue(matching text: String) -> Cue? {
        if let id = UUID(uuidString: text) { return cue(id) }
        if let n = Double(text) { return show.cues.first { $0.order == n } }
        return show.cues.first { $0.number == text }
    }

    /// The cue list in the order GO runs it.
    public var orderedCues: [Cue] {
        show.cues.enumerated().sorted { a, b in
            a.element.order != b.element.order ? a.element.order < b.element.order : a.offset < b.offset
        }.map(\.element)
    }

    /// The cue GO runs after `current` (none: the first).
    public func cue(after current: UUID?) -> Cue? {
        let list = orderedCues
        guard let current, let i = list.firstIndex(where: { $0.id == current }) else { return list.first }
        return i + 1 < list.count ? list[i + 1] : nil
    }

    public var nextSourceNumber: Int { (show.sources.map(\.number).max() ?? 0) + 1 }
    public var nextSnapshotNumber: Int { (show.snapshots.map(\.number).max() ?? 0) + 1 }
    public var nextCueNumber: String { String(Int(show.cues.map(\.order).filter(\.isFinite).max() ?? 0) + 1) }

    // MARK: Applying commands

    /// Applies a command. Throws, changing nothing, when it names something that does not exist or
    /// would leave the show inconsistent. The engine also checks that the result can be rendered
    /// (EngineConfig.validate) before it keeps a layout change.
    @discardableResult
    public mutating func apply(_ command: Command) throws -> Change {
        var next = self
        var change = try next.applyUnchecked(command)
        if case .layout = change { try next.validate() }
        // An ambisonic stem's channels all follow its handle (the first channel's position).
        if case .sources(let ids) = change { change = .sources(next.withAmbisonicChannels(ids)) }
        self = next
        return change
    }

    private mutating func applyUnchecked(_ command: Command) throws -> Change {
        switch command {
        case .updateSources(let updates):
            var ids: [UUID] = []
            for u in updates {
                guard let i = sourceIndex(u.id) else { throw ConfigError("no source has id \(u.id)") }
                show.sources[i] = try applying(u.values, to: show.sources[i])
                if !ids.contains(u.id) { ids.append(u.id) }
                // A stereo pair's level, mute, gate, EQ and compressor are always the same on both sides.
                let shared = SourceValues(gainDB: u.values.gainDB, mute: u.values.mute, width: u.values.width, eq: u.values.eq,
                                          compressor: u.values.compressor, trimDB: u.values.trimDB,
                                          invert: u.values.invert, delayMS: u.values.delayMS, distance: u.values.distance,
                                          reverb: u.values.reverb, gate: u.values.gate)
                // So are a multichannel stem's, but its LFE channel keeps its own spread, EQ, distance
                // and reverb (it plays only into the LFE group).
                // A stereo pair's sides and a stem's channels also share their sends (a bed's LFE
                // channel has none).
                let inStem = stem(of: u.id) != nil || stereoPartner(of: u.id) != nil
                if !shared.isEmpty || (inStem && u.values.sends != nil) {
                    let fromLFE = isStemLFE(u.id)
                    for partner in linkedMembers(of: u.id) {
                        guard let j = sourceIndex(partner) else { continue }
                        var v = shared
                        if inStem { v.sends = u.values.sends }
                        if fromLFE || isStemLFE(partner) {
                            v.width = nil; v.eq = nil; v.distance = nil; v.reverb = nil; v.sends = nil
                            if fromLFE { v.compressor = nil; v.gate = nil }
                        }
                        if v.isEmpty { continue }
                        show.sources[j] = try applying(v, to: show.sources[j])
                        if !ids.contains(partner) { ids.append(partner) }
                    }
                }
            }
            return .sources(ids)

        case .setSource(let source):
            try checkValues(source)
            if let i = sourceIndex(source.id), show.calibration?.locked == true, show.sources[i].roomMic,
               show.sources[i].buses != source.buses || !source.roomMic {
                throw ConfigError("source \(source.label): the calibration is locked, so its buses can't change: unlock it first")
            }
            if let i = sourceIndex(source.id) {
                let sameInput = show.sources[i].input == source.input
                show.sources[i] = source
                return sameInput ? .sources([source.id]) : .layout(crossfade: true)
            }
            show.sources.append(source)
            return .layout(crossfade: true)

        case .removeSource(let id):
            guard let i = sourceIndex(id) else { throw ConfigError("no source has id \(id)") }
            show.sources.remove(at: i)
            for g in show.sourceGroups.indices where show.sourceGroups[g].sources.contains(id) {
                show.sourceGroups[g].sources.removeAll { $0 == id }
                // A stem with a channel gone is no longer that format: it stays as a plain group.
                show.sourceGroups[g].stem = nil
            }
            forgetInMotion(source: id)
            return .layout(crossfade: true)

        case .setSourceGroup(let group):
            guard group.gainDB.isFinite, group.gainDB <= 24 else { throw ConfigError("group \(group.label): gainDB must be 24 or below") }
            for m in group.sources where sourceIndex(m) == nil { throw ConfigError("group \(group.label) lists source \(m), which does not exist") }
            if let stem = group.stem {
                try stem.check(members: group.sources.count, label: "group \(group.label)")
                if group.stereo { throw ConfigError("group \(group.label) can't be both stereo and multichannel") }
                for other in show.sourceGroups where other.id != group.id && other.isMultichannel {
                    if let m = group.sources.first(where: { other.sources.contains($0) }) {
                        throw ConfigError("group \(group.label): source \(source(m)?.label ?? "\(m)") is already a channel of \(other.label)")
                    }
                }
            }
            var touched = Set(group.sources)
            if let i = show.sourceGroups.firstIndex(where: { $0.id == group.id }) {
                touched.formUnion(show.sourceGroups[i].sources)
                show.sourceGroups[i] = group
            } else {
                show.sourceGroups.append(group)
            }
            return .sources(show.sources.map(\.id).filter { touched.contains($0) })

        case .setListener(let l):
            let p = l.position
            guard p.x.isFinite, p.y.isFinite, p.z.isFinite, abs(p.x) < 10_000, abs(p.y) < 10_000, abs(p.z) < 10_000,
                  l.facing.isFinite else { throw ConfigError("the listener must be finite and within 10 km") }
            system.listener = Listener(position: p, facing: Self.wrap(l.facing))
            // Panning by direction, spread and distance modelling all work from the listener.
            return .layout(crossfade: true)

        case .setAudience(let areas):
            for a in areas { try a.check() }
            guard Set(areas.map(\.id)).count == areas.count else { throw ConfigError("two audience areas have the same id") }
            system.audience = areas
            // Only Robin Plus groups hear the audience; the others keep playing as they were.
            return show.groups.contains { $0.renderer == .robinPlus } ? .layout(crossfade: true) : .none

        case .setSpeakerSet(let set):
            try set.check()
            if system.speakerSets.contains(where: { $0.name == set.name && $0.id != set.id }) {
                throw ConfigError("a speaker set is already called \(set.name)")
            }
            if let i = system.speakerSets.firstIndex(where: { $0.id == set.id }) { system.speakerSets[i] = set } else { system.speakerSets.append(set) }
            return show.groups.contains { $0.renderer == .robinPlus } ? .layout(crossfade: false) : .none

        case .removeSpeakerSet(let id):
            guard let i = system.speakerSets.firstIndex(where: { $0.id == id }) else { throw ConfigError("no speaker set has id \(id)") }
            system.speakerSets.remove(at: i)
            for k in system.speakers.indices where system.speakers[k].set == id { system.speakers[k].set = nil }
            return show.groups.contains { $0.renderer == .robinPlus } ? .layout(crossfade: false) : .none

        case .removeSourceGroup(let id):
            guard let i = show.sourceGroups.firstIndex(where: { $0.id == id }) else { throw ConfigError("no source group has id \(id)") }
            let members = Set(show.sourceGroups[i].sources)
            show.sourceGroups.remove(at: i)
            for t in show.motion.tracks.indices where show.motion.tracks[t].sourceGroup == id {
                // The track keeps moving the group's sources.
                show.motion.tracks[t].sourceGroup = nil
                show.motion.tracks[t].sources = Array(members).sorted { (sourceIndex($0) ?? 0) < (sourceIndex($1) ?? 0) }
            }
            return .sources(show.sources.map(\.id).filter { members.contains($0) })

        case .setSpeaker(let speaker):
            if let i = system.speakers.firstIndex(where: { $0.id == speaker.id }) {
                system.speakers[i] = speaker
            } else {
                system.speakers.append(speaker)
            }
            return .layout(crossfade: false)

        case .setSpeakers(let speakers):
            for speaker in speakers {
                if let i = system.speakers.firstIndex(where: { $0.id == speaker.id }) {
                    system.speakers[i] = speaker
                } else {
                    system.speakers.append(speaker)
                }
            }
            return speakers.isEmpty ? .none : .layout(crossfade: false)

        case .removeSpeaker(let id):
            guard let i = system.speakers.firstIndex(where: { $0.id == id }) else { throw ConfigError("no speaker has id \(id)") }
            system.speakers.remove(at: i)
            for g in show.groups.indices {
                show.groups[g].speakers.removeAll { $0 == id }
                show.groups[g].weightsDB[id.uuidString] = nil
            }
            system.lfeSpeakers.removeAll { $0 == id }
            for r in show.rooms.indices { show.rooms[r].speakers.removeAll { $0 == id } }
            return .layout(crossfade: true)

        case .setGroup(let group):
            guard group.name != Self.lfeGroupName else { throw ConfigError("\(Self.lfeGroupName) is the LFE group's name; pick another") }
            if let i = show.groups.firstIndex(where: { $0.id == group.id }) {
                show.groups[i] = group
            } else {
                show.groups.append(group)
            }
            return .layout(crossfade: true)

        case .removeGroup(let id):
            guard let i = show.groups.firstIndex(where: { $0.id == id }) else { throw ConfigError("no group has id \(id)") }
            show.groups.remove(at: i)
            for s in show.sources.indices { show.sources[s].sends.removeAll { $0.group == id } }
            for n in show.snapshots.indices {
                for k in show.snapshots[n].sources.indices {
                    show.snapshots[n].sources[k].values.sends?.removeAll { $0.group == id }
                }
            }
            return .layout(crossfade: true)

        case .setLFESpeakers(let speakers):
            system.lfeSpeakers = speakers
            return .layout(crossfade: true)

        case .setLFE(let mode, let gainDB):
            guard gainDB.isFinite, (-60...20).contains(gainDB) else { throw ConfigError("the LFE group's level must be from -60 to 20 dB") }
            system.lfeMode = mode
            system.lfeGainDB = gainDB
            return .layout(crossfade: true)

        case .captureSnapshot(let capture):
            let snap = self.capture(capture)
            if let i = show.snapshots.firstIndex(where: { $0.id == capture.id }) {
                show.snapshots[i] = snap
            } else {
                show.snapshots.append(snap)
            }
            return .none

        case .setSnapshot(let snapshot):
            if let i = show.snapshots.firstIndex(where: { $0.id == snapshot.id }) {
                show.snapshots[i] = snapshot
            } else {
                show.snapshots.append(snapshot)
            }
            return .none

        case .removeSnapshot(let id):
            guard let i = show.snapshots.firstIndex(where: { $0.id == id }) else { throw ConfigError("no snapshot has id \(id)") }
            show.snapshots.remove(at: i)
            for c in show.cues.indices where show.cues[c].snapshot == id { show.cues[c].snapshot = nil }
            return .none

        case .setCue(let cue):
            guard cue.order.isFinite else { throw ConfigError("cue number \(cue.number) is not a number such as 12 or 12.5") }
            if let s = cue.snapshot, snapshot(s) == nil { throw ConfigError("cue \(cue.number): no snapshot has id \(s)") }
            if let f = cue.fadeSeconds, !(0...3600).contains(f) { throw ConfigError("cue \(cue.number): fadeSeconds must be from 0 to 3600") }
            if let i = show.cues.firstIndex(where: { $0.id == cue.id }) {
                show.cues[i] = cue
            } else {
                show.cues.append(cue)
            }
            return .none

        case .removeCue(let id):
            guard let i = show.cues.firstIndex(where: { $0.id == id }) else { throw ConfigError("no cue has id \(id)") }
            show.cues.remove(at: i)
            return .none

        case .renameShow(let name):
            show.name = name
            return .none

        case .setControl(let control):
            try control.check()
            show.control = control
            return .none

        case .setRoom(let room):
            try room.check()
            for s in room.speakers where speaker(s) == nil { throw ConfigError("room \(room.label) lists speaker \(s), which does not exist") }
            if let i = show.rooms.firstIndex(where: { $0.id == room.id }) {
                show.rooms[i] = room
                // A room's settings change smoothly in the core: no rebuild, no crossfade.
                return .rooms
            }
            guard show.rooms.count < Room.maxRooms else { throw ConfigError("a show has at most \(Room.maxRooms) rooms") }
            show.rooms.append(room)
            return .layout(crossfade: true)

        case .removeRoom(let id):
            guard let i = show.rooms.firstIndex(where: { $0.id == id }) else { throw ConfigError("no room has id \(id)") }
            show.rooms.remove(at: i)
            for k in show.sources.indices where show.sources[k].reverb?.room == id { show.sources[k].reverb = nil }
            for n in show.snapshots.indices {
                for k in show.snapshots[n].sources.indices where show.snapshots[n].sources[k].values.reverb?.room == id {
                    show.snapshots[n].sources[k].values.reverb = .off
                }
                show.snapshots[n].rooms.removeAll { $0.id == id }
            }
            return .layout(crossfade: true)

        case .setMotionTrack(let track):
            try checkTrack(track)
            if let i = show.motion.tracks.firstIndex(where: { $0.id == track.id }) {
                if show.motion.tracks.contains(where: { $0.id != track.id && $0.number == track.number }) {
                    throw ConfigError("motion: another track is number \(track.number)")
                }
                show.motion.tracks[i] = track
            } else {
                guard show.motion.tracks.count < MotionSettings.maxTracks else { throw ConfigError("motion: at most \(MotionSettings.maxTracks) tracks") }
                guard !show.motion.tracks.contains(where: { $0.number == track.number }) else {
                    throw ConfigError("motion: a track is number \(track.number) already")
                }
                show.motion.tracks.append(track)
            }
            let others = show.motion.tracks.filter { $0.id != track.id }.flatMap(\.clips).map(\.id)
            for c in track.clips where others.contains(c.id) { throw ConfigError("motion: two clips have the id \(c.id)") }
            return .none

        case .removeMotionTrack(let id):
            guard let i = show.motion.tracks.firstIndex(where: { $0.id == id }) else { throw ConfigError("no motion track has id \(id)") }
            show.motion.tracks.remove(at: i)
            return .none

        case .setMotionTransport(let tempo, let scenes, let triggers):
            var m = show.motion
            m.tempo = tempo; m.scenes = scenes; m.timecodeTriggers = triggers
            try checkMotion(m)
            show.motion = m
            return .none
        case .setEarlyMute(let mute):
            show.earlyMute = mute ? true : nil
            return .sources(show.sources.filter { $0.roomMic && !$0.early.isEmpty }.map(\.id))

        case .setCalibration(let calibration):
            try calibration?.check()
            let old = show.calibration
            if let o = old, o.locked {
                let next = calibration ?? Calibration()
                if next.locked && o.lockedPartDiffers(from: next) || calibration == nil {
                    throw ConfigError("the calibration is locked: unlock it first")
                }
            }
            show.calibration = calibration
            return old == calibration ? .none : .sources(show.sources.filter(\.roomMic).map(\.id))

        case .setMix(let mix):
            try mix.check()
            let old = show.mix ?? Mix()
            show.mix = mix == Mix() ? nil : mix
            return old == mix ? .none : .rooms

        case .resetShow(let keepSpeakers):
            show = Show(name: show.name, groups: keepSpeakers ? show.groups : [])
            if !keepSpeakers { system = SystemLayer() }
            return .layout(crossfade: true)

        case .updateRooms(let updates):
            var changed = false
            for u in updates {
                guard let i = show.rooms.firstIndex(where: { $0.id == u.id }) else { continue }
                let room = u.applied(to: show.rooms[i])
                try room.check()
                if room != show.rooms[i] { show.rooms[i] = room; changed = true }
            }
            return changed ? .rooms : .none
        }
    }

    /// A source with some values replaced.
    public func applying(_ v: SourceValues, to source: Source) throws -> Source {
        var s = source
        if let p = v.position { s.position = p }
        if let g = v.gainDB { s.gainDB = g }
        if let m = v.mute { s.mute = m }
        if let w = v.width { s.width = w }
        if let sends = v.sends { s.sends = sends }
        if v.lfeOff == true { s.lfeDB = nil } else if let l = v.lfeDB { s.lfeDB = l }
        if let e = v.eq { s.eq = e }
        if let c = v.compressor { s.compressor = c }
        if let g = v.gate { s.gate = g }
        if let t = v.trimDB { s.trimDB = t }
        if let i = v.invert { s.invert = i }
        if let d = v.delayMS { s.delayMS = d }
        if let d = v.distance { s.distance = d }
        if let r = v.reverb { s.reverb = r.room == nil ? nil : r }
        try checkValues(s)
        return s
    }

    private func checkValues(_ s: Source) throws {
        let p = s.position
        guard p.x.isFinite, p.y.isFinite, p.z.isFinite, abs(p.x) < 10_000, abs(p.y) < 10_000, abs(p.z) < 10_000 else {
            throw ConfigError("source \(s.label): position must be finite and within 10 km")
        }
        guard s.gainDB.isFinite, s.gainDB <= 24 else { throw ConfigError("source \(s.label): gainDB must be 24 or below") }
        guard s.width.isFinite, (0...360).contains(s.width) else { throw ConfigError("source \(s.label): width must be from 0 to 360") }
        for send in s.sends {
            guard group(send.group) != nil else { throw ConfigError("source \(s.label) sends to group \(send.group), which does not exist") }
            guard send.gainDB.isFinite, send.gainDB <= 24 else { throw ConfigError("source \(s.label): send levels must be 24 dB or below") }
        }
        if let l = s.lfeDB { guard l.isFinite, l <= 24 else { throw ConfigError("source \(s.label): lfeDB must be 24 or below") } }
        guard s.trimDB.isFinite, abs(s.trimDB) <= 24 else { throw ConfigError("source \(s.label): trim must be within ±24 dB") }
        guard s.delayMS.isFinite, (0...1000).contains(s.delayMS) else { throw ConfigError("source \(s.label): delay must be from 0 to 1000 ms") }
        try s.eq?.check("source \(s.label)")
        try s.compressor?.check("source \(s.label)")
        try s.gate?.check("source \(s.label)")
        try s.distance?.check("source \(s.label)")
        if let r = s.reverb {
            try r.check("source \(s.label)")
            if let id = r.room, room(id) == nil { throw ConfigError("source \(s.label) plays into room \(id), which does not exist") }
        }
        guard s.early.isEmpty || s.roomMic else { throw ConfigError("source \(s.label): only a room mic has an Early Matrix") }
        guard s.buses == nil || s.roomMic else { throw ConfigError("source \(s.label): only a room mic has Early and Late buses") }
        try s.buses?.early.check("source \(s.label) Early bus")
        try s.buses?.late.check("source \(s.label) Late bus")
        guard Set(s.early.map(\.speaker)).count == s.early.count else {
            throw ConfigError("source \(s.label): the Early Matrix has two crosspoints to one speaker")
        }
        for e in s.early {
            guard e.gainDB.isFinite, (-80...12).contains(e.gainDB) else {
                throw ConfigError("source \(s.label): Early Matrix gains must be from -80 to 12 dB")
            }
            guard e.delayMS.isFinite, (0...EarlyPath.maxDelayMS).contains(e.delayMS) else {
                throw ConfigError("source \(s.label): Early Matrix delays must be from 0 to \(Int(EarlyPath.maxDelayMS)) ms")
            }
        }
    }

    /// Checks ids and references. Rendering checks (inputs and outputs in range, VBAP layouts) are
    /// EngineConfig.validate's, through engineConfig(base:).
    public func validate() throws {
        func unique<T: Hashable>(_ values: [T], _ what: String) throws {
            var seen = Set<T>()
            for v in values where !seen.insert(v).inserted { throw ConfigError("two \(what) \(v)") }
        }
        try unique(show.sources.map(\.id), "sources have the id")
        try unique(show.groups.map(\.id), "groups have the id")
        try unique(show.sourceGroups.map(\.id), "source groups have the id")
        try unique(system.speakers.map(\.id), "speakers have the id")
        try unique(show.snapshots.map(\.id), "snapshots have the id")
        try unique(show.cues.map(\.id), "cues have the id")
        try unique(show.rooms.map(\.id), "rooms have the id")
        guard show.rooms.count <= Room.maxRooms else { throw ConfigError("a show has at most \(Room.maxRooms) rooms") }
        for r in show.rooms {
            try r.check()
            for s in r.speakers where speaker(s) == nil { throw ConfigError("room \(r.label) lists speaker \(s), which does not exist") }
        }
        try unique(show.groups.map(\.name), "groups are called")
        if show.groups.contains(where: { $0.name == Self.lfeGroupName }) { throw ConfigError("a group is called \(Self.lfeGroupName), the LFE group's name") }
        try unique(system.speakers.map(\.output), "speakers play on output")
        try unique(show.sources.map(\.input), "sources use input")
        for g in show.groups {
            for s in g.speakers where speaker(s) == nil { throw ConfigError("group \(g.name) lists speaker \(s), which does not exist") }
        }
        for s in show.sources { try checkValues(s) }
        for s in system.lfeSpeakers where speaker(s) == nil { throw ConfigError("the LFE speakers list \(s), which does not exist") }
        try show.control.check()
        try show.mix?.check()
        try checkMotion(show.motion)
    }

    // MARK: Snapshots

    /// A source's current values, every field.
    public func values(of s: Source) -> SourceValues {
        SourceValues(position: s.position, gainDB: s.gainDB, mute: s.mute, width: s.width, sends: s.sends,
                     lfeDB: s.lfeDB, lfeOff: s.lfeDB == nil ? true : nil, eq: s.eq ?? .flat, compressor: s.compressor ?? .off,
                     trimDB: s.trimDB, invert: s.invert, delayMS: s.delayMS, distance: s.distance ?? .off,
                     reverb: s.reverb ?? .off, gate: s.gate ?? .off)
    }

    /// The fields a snapshot stores (for any of its sources).
    public func fields(of snapshot: Snapshot) -> Set<SnapshotField> {
        var f = snapshot.sources.reduce(into: Set<SnapshotField>()) { $0.formUnion(SnapshotField.present(in: $1.values)) }
        if !snapshot.rooms.isEmpty { f.insert(.rooms) }
        return f
    }

    /// The Master and Reverb faders as they are now.
    public var mix: Mix { show.mix ?? Mix() }

    /// Every room's sound as it is now, for a snapshot.
    public var roomValues: [RoomValues] { show.rooms.map(RoomValues.init) }

    /// How many of a snapshot's sources store each field (rooms: how many rooms it stores).
    public func fieldCounts(of snapshot: Snapshot) -> [SnapshotField: Int] {
        var counts: [SnapshotField: Int] = [:]
        for s in snapshot.sources { for f in SnapshotField.present(in: s.values) { counts[f, default: 0] += 1 } }
        if !snapshot.rooms.isEmpty { counts[.rooms] = snapshot.rooms.count }
        return counts
    }

    /// The fields a snapshot stores for one of its sources (none: it does not store the source).
    public func fields(of snapshot: Snapshot, source id: UUID) -> Set<SnapshotField>? {
        snapshot.sources.first { $0.id == id }.map { SnapshotField.present(in: $0.values) }
    }

    /// A snapshot that also stores these sources, as they are now, with the fields it stores for its
    /// other sources (every field when it has none); or one without them.
    public func snapshot(_ snapshot: Snapshot, including ids: [UUID], _ on: Bool) -> Snapshot {
        var s = snapshot
        let drop = Set(ids)
        s.sources.removeAll { drop.contains($0.id) }
        guard on else { return s }
        var fields = self.fields(of: snapshot).subtracting([.rooms])
        if snapshot.sources.isEmpty || fields.isEmpty { fields = Set(SnapshotField.allCases).subtracting([.rooms]) }
        for id in ids {
            guard let source = source(id) else { continue }
            let all = values(of: source)
            var v = SourceValues()
            for f in fields { f.copy(from: all, into: &v) }
            s.sources.append(SourceUpdate(id: id, values: v))
        }
        // In show order, so the list reads as the sources do.
        let order = Dictionary(uniqueKeysWithValues: show.sources.enumerated().map { ($1.id, $0) })
        s.sources.sort { (order[$0.id] ?? .max) < (order[$1.id] ?? .max) }
        return s
    }

    /// A snapshot that stores one field for one source (taken as the source is now), or no longer
    /// stores it. A source the snapshot does not store yet is added with only that field.
    public func snapshot(_ snapshot: Snapshot, source id: UUID, storing field: SnapshotField, _ on: Bool) -> Snapshot {
        guard field != .rooms else { return snapshot }
        var s = snapshot
        if let i = s.sources.firstIndex(where: { $0.id == id }) {
            var v = s.sources[i].values
            if let source = source(id) { field.copy(from: values(of: source), into: &v, on) } else if !on { field.copy(from: v, into: &v, false) }
            // A source left with no field stays in the snapshot's scope (it recalls nothing for it).
            s.sources[i].values = v
        } else if on, let source = source(id) {
            var v = SourceValues()
            field.copy(from: values(of: source), into: &v)
            s.sources.append(SourceUpdate(id: id, values: v))
            let order = Dictionary(uniqueKeysWithValues: show.sources.enumerated().map { ($1.id, $0) })
            s.sources.sort { (order[$0.id] ?? .max) < (order[$1.id] ?? .max) }
        }
        return s
    }

    /// A snapshot that stores one more room (as it sounds now), or one fewer.
    public func snapshot(_ snapshot: Snapshot, room id: UUID, _ on: Bool) -> Snapshot {
        var s = snapshot
        s.rooms.removeAll { $0.id == id }
        if on, let room = show.rooms.first(where: { $0.id == id }) {
            s.rooms.append(RoomValues(room))
            let order = Dictionary(uniqueKeysWithValues: show.rooms.enumerated().map { ($1.id, $0) })
            s.rooms.sort { (order[$0.id] ?? .max) < (order[$1.id] ?? .max) }
        }
        return s
    }

    /// A snapshot stored again from the sources and rooms as they are now, keeping exactly its scope:
    /// the same sources, each with its own fields, and the same rooms. Gone sources and rooms drop out.
    public func updated(_ snapshot: Snapshot) -> Snapshot {
        var s = snapshot
        s.sources = snapshot.sources.compactMap { stored in
            guard let source = source(stored.id) else { return nil }
            let all = values(of: source)
            var v = SourceValues()
            for f in SnapshotField.present(in: stored.values) { f.copy(from: all, into: &v) }
            return SourceUpdate(id: stored.id, values: v)
        }
        s.rooms = snapshot.rooms.compactMap { stored in show.rooms.first { $0.id == stored.id }.map(RoomValues.init) }
        if snapshot.mix != nil { s.mix = mix }
        return s
    }

    /// A snapshot that stores one more field, taken from its sources as they are now, or one fewer.
    public func snapshot(_ snapshot: Snapshot, storing field: SnapshotField, _ on: Bool) -> Snapshot {
        var s = snapshot
        if field == .rooms {
            s.rooms = on ? roomValues : []
            s.mix = on ? mix : nil
            return s
        }
        s.sources = s.sources.map { stored in
            var v = stored.values
            if let source = source(stored.id) { field.copy(from: values(of: source), into: &v, on) } else if !on { field.copy(from: v, into: &v, false) }
            return SourceUpdate(id: stored.id, values: v)
        }
        return s
    }

    /// The snapshot a capture makes from the sources as they are now.
    public func capture(_ c: SnapshotCapture) -> Snapshot {
        let scope = c.sources.map(Set.init)
        let fields = Set(c.fields ?? SnapshotField.allCases)
        let stored = show.sources.filter { scope?.contains($0.id) ?? true }.map { s -> SourceUpdate in
            let all = values(of: s)
            var v = SourceValues()
            for f in fields { f.copy(from: all, into: &v) }
            return SourceUpdate(id: s.id, values: v)
        }
        let rooms = c.rooms.map(Set.init)
        return Snapshot(id: c.id, number: c.number, name: c.name, fadeSeconds: c.fadeSeconds, curve: c.curve, sources: stored,
                        rooms: fields.contains(.rooms) ? roomValues.filter { rooms?.contains($0.id) ?? true } : [],
                        mix: fields.contains(.rooms) ? mix : nil)
    }

    // MARK: To and from the renderer's settings

    /// Moves sources onto their nearest speakers: of the speakers in the groups each one sends to
    /// (any speaker when it sends nowhere), not LFE speakers. Several can land on one speaker.
    public func snappedToNearestSpeakers(_ ids: [UUID]) -> [SourceUpdate] {
        ids.compactMap { id -> SourceUpdate? in
            guard let s = source(id) else { return nil }
            let groups = Set(s.sends.map(\.group))
            let inGroups = Set(show.groups.filter { groups.contains($0.id) }.flatMap(\.speakers))
            var candidates = system.speakers.filter { !system.lfeSpeakers.contains($0.id) }
            if !inGroups.isEmpty, candidates.contains(where: { inGroups.contains($0.id) }) {
                candidates = candidates.filter { inGroups.contains($0.id) }
            }
            guard let nearest = candidates.min(by: { $0.position.distance(to: s.position) < $1.position.distance(to: s.position) }) else {
                return nil
            }
            return SourceUpdate(id: id, values: SourceValues(position: nearest.position))
        }
    }

    /// Whether a speaker group has enough speakers to render. One that has not (none, or one for
    /// VBAP) plays nothing and is left out of the renderer's settings, so a group can be built up a
    /// speaker at a time.
    public func isPlayable(_ g: SpeakerGroup) -> Bool {
        g.speakers.filter { speaker($0) != nil }.count >= (g.renderer == .vbap ? 2 : 1)
    }

    /// A source as the renderer takes it, with its sends by group name.
    public func sourceConfig(_ s: Source) -> SourceConfig {
        if s.roomMic { return roomMicConfig(s) }
        if let m = stem(of: s.id) {
            if m.stem.isAmbisonic { return ambisonicConfig(s, m.group, m.stem, m.index) }
            if isStemLFE(s.id) { return bedLFEConfig(s) }
        }
        return plainSourceConfig(s)
    }

    /// A source as the renderer takes it, as an ordinary (mono) source.
    private func plainSourceConfig(_ s: Source) -> SourceConfig {
        var sends: [String: Double] = [:]
        for send in s.sends { if let g = group(send.group), isPlayable(g) { sends[g.name] = send.gainDB } }
        // The LFE send, with the LFE group's level: straight to every sub (equal), or through a
        // Delay or DBAP group of the subs.
        let lfeSend = system.lfeSpeakers.contains { speaker($0) != nil } ? s.lfeDB.map { $0 + system.lfeGainDB } : nil
        if system.lfeMode != .equal, let l = lfeSend { sends[Self.lfeGroupName] = l }
        // Source groups act like VCAs: their gains add, and any muted group mutes the source.
        let groups = sourceGroups(of: s.id)
        let d = s.position.distance(to: system.listener.position)
        let gain = groups.reduce(s.gainDB) { $0 + $1.gainDB } + (s.distance?.levelDB(at: d) ?? 0)
        let mute = s.mute || groups.contains { $0.mute }
        var c = SourceConfig(input: s.input, name: s.name, position: s.position, gainDB: gain, mute: mute,
                            width: s.width, groups: sends, lfeDB: system.lfeMode == .equal ? lfeSend : nil,
                            eq: s.eq, compressor: s.compressor, trimDB: s.trimDB, invert: s.invert, delayMS: s.delayMS,
                            link: linkNext(of: s.id).flatMap { source($0)?.input })
        c.gate = s.gate
        if let air = s.distance?.airDB(at: d), air < 0 { c.airDB = air }
        // The reverb follows the distance modelling, less steeply than the direct sound, so a source
        // sounds wetter as it moves away: the early reflections drop with the direct sound, but each
        // is also nearer the direct sound's level the farther the source is (its path grows less in
        // proportion; see ImageSources); the tail drops by half as much as the direct sound.
        if let r = s.reverb, let id = r.room, let k = show.rooms.firstIndex(where: { $0.id == id }) {
            let base = groups.reduce(s.gainDB) { $0 + $1.gainDB }
            let distanceDB = s.distance?.levelDB(at: d) ?? 0
            // The room's Close / Far curve, when it is on, in place of half the distance modelling.
            let late = show.rooms[k].late
            let tailDB: Double? = late.distance ? late.levelDB(at: d, far: lateFar(show.rooms[k])) : distanceDB / 2
            c.reverb = SourceReverbConfig(room: k, sendDB: tailDB.map { base + r.sendDB + $0 } ?? -200,
                                          earlyDB: r.early ? base + r.earlyDB + distanceDB : nil)
        }
        return c
    }

    /// A bed's LFE channel as the renderer takes it: only into the LFE group (at its own LFE send,
    /// 0 dB when none), with no speaker sends, no distance modelling and no reverb.
    private func bedLFEConfig(_ s: Source) -> SourceConfig {
        let groups = sourceGroups(of: s.id)
        var sends: [String: Double] = [:]
        let lfeSend = system.lfeSpeakers.contains { speaker($0) != nil } ? (s.lfeDB ?? 0) + system.lfeGainDB : nil
        if system.lfeMode != .equal, let l = lfeSend { sends[Self.lfeGroupName] = l }
        var c = SourceConfig(input: s.input, name: s.name, position: s.position, gainDB: groups.reduce(s.gainDB) { $0 + $1.gainDB },
                             mute: s.mute || groups.contains { $0.mute }, width: 0, groups: sends,
                             lfeDB: system.lfeMode == .equal ? lfeSend : nil, eq: s.eq, compressor: s.compressor,
                             trimDB: s.trimDB, invert: s.invert, delayMS: s.delayMS,
                             link: linkNext(of: s.id).flatMap { source($0)?.input })
        c.gate = s.gate
        return c
    }

    /// An ambisonic channel as the renderer takes it: decoded over the virtual speakers round the
    /// listener (turned by the handle's direction and the stem's roll), each played through the
    /// channel's speaker groups. No distance modelling or early reflections (a sound field has no one
    /// position); only W sends to its room's tail and to the LFE.
    private func ambisonicConfig(_ s: Source, _ group: SourceGroup, _ stem: Stem, _ index: Int) -> SourceConfig {
        let handle = group.sources.first.flatMap { source($0) } ?? s
        let front = polar(of: handle.position)
        var plain = s
        plain.distance = nil
        plain.width = 0
        if index > 0 { plain.reverb = nil; plain.lfeDB = nil }
        var c = plainSourceConfig(plain)
        c.ambisonic = Ambisonics.channel(member: index, order: stem.order, normalisation: stem.normalisation,
                                         yaw: front.azimuth, pitch: front.elevation, roll: stem.roll,
                                         distance: front.distance, listener: system.listener)
        if stem.dualBand {
            c.ambisonic?.crossoverHz = min(max(stem.crossoverHz, Stem.crossoverRange.lowerBound), Stem.crossoverRange.upperBound)
            // W's low band is turned down to match the max-rE energy; its LFE send makes up for it.
            if let db = c.lfeDB { c.lfeDB = db - 20 * log10(Ambisonics.dualBand(order: stem.order)[0].low) }
        }
        if var r = c.reverb { r.earlyDB = nil; c.reverb = r }
        return c
    }

    /// A room mic as the renderer takes it: no speaker sends, no LFE, no distance modelling and no
    /// early reflections; only its send into its room's tail (with its source groups' gains), which the
    /// renderer caps at roomMicMaxSendDB. Its EQ, trim, delay and compressor still apply.
    private func roomMicConfig(_ s: Source) -> SourceConfig {
        let groups = sourceGroups(of: s.id)
        let base = groups.reduce(s.gainDB) { $0 + $1.gainDB }
        var c = SourceConfig(input: s.input, name: s.name, position: s.position, gainDB: base, mute: s.mute || groups.contains { $0.mute },
                             width: 0, groups: [:], lfeDB: nil, eq: s.eq, compressor: s.compressor, trimDB: s.trimDB,
                             invert: s.invert, delayMS: s.delayMS, link: linkNext(of: s.id).flatMap { source($0)?.input })
        c.roomMic = true
        c.gate = s.gate
        if s.buses != nil || show.calibration != nil {
            c.buses = MicBusesConfig(s.buses ?? MicBuses(), calibration: show.calibration)
        }
        if show.earlyMute != true {
            let early = s.early.compactMap { e -> EarlyTapConfig? in
                guard !e.mute, let sp = speaker(e.speaker) else { return nil }
                return EarlyTapConfig(output: sp.output, gainDB: e.gainDB, delayMS: e.delayMS)
            }
            if !early.isEmpty { c.early = early }
        }
        if let r = s.reverb, let id = r.room, let k = show.rooms.firstIndex(where: { $0.id == id }) {
            c.reverb = SourceReverbConfig(room: k, sendDB: base + r.sendDB, earlyDB: nil)
        }
        return c
    }

    /// A room's "far" (100 %) distance for its Close / Far curve: its own, or its farthest speaker from
    /// the listener (at least 1 m).
    public func lateFar(_ r: Room) -> Double {
        if let f = r.late.farM { return f }
        let l = system.listener.position
        let lfe = Set(system.lfeSpeakers)
        let ids = r.useSpeakerSubset ? r.speakers : system.speakers.filter { !lfe.contains($0.id) }.map(\.id)
        return max(1, ids.compactMap { speaker($0)?.position.distance(to: l) }.max() ?? 10)
    }

    /// The rooms as the renderer takes them: in the show's order (a source's room is its index), each
    /// on its speakers (all but the LFE ones, unless it uses a subset).
    public func roomConfigs() -> [RoomConfig] {
        let listener = system.listener.position
        let all = system.speakers.filter { !system.lfeSpeakers.contains($0.id) }.map(\.output)
        return show.rooms.map { r in
            let centre = r.centre ?? Position(listener.x, listener.y, 0)
            let outputs = r.useSpeakerSubset ? r.speakers.compactMap { speaker($0)?.output } : all
            let config = RoomConfig(name: r.name, on: !r.mute,
                              low: Position(centre.x - r.width / 2, centre.y - r.depth / 2, centre.z),
                              high: Position(centre.x + r.width / 2, centre.y + r.depth / 2, centre.z + r.height),
                              decayS: r.decayS, lowDecay: r.lowDecay, highDecay: r.highDecay, predelayMS: r.predelayMS,
                              levelDB: r.levelDB, earlyDB: r.earlyDB, absorption: r.absorption, diffusion: r.diffusion,
                              modulation: r.modulation, speakers: outputs.sorted(), listener: listener)
            var c = config
            c.late = r.late
            c.reverbGain = mix.reverbGain
            c.facing = system.listener.facing
            if var cluster = r.cluster {
                if cluster.volumeM3 == nil { cluster.volumeM3 = r.width * r.depth * r.height }
                c.cluster = cluster
            }
            for t in r.trims { if let o = speaker(t.speaker)?.output { c.trims[o] = t.dB } }
            return c
        }
    }

    /// The engine's settings with this show's speakers, groups and sources in place of engine.json's.
    /// Sources keep the show's order, so source i here is show.sources[i].
    public func engineConfig(base: EngineConfig) -> EngineConfig {
        var c = base
        c.masterGain = mix.masterGain
        var outputOf: [UUID: Int] = [:]
        for s in system.speakers { outputOf[s.id] = s.output }
        c.speakers = system.speakers.map { s in
            var config = s.config
            config.set = s.set.flatMap { id in system.speakerSets.first { $0.id == id }?.name }
            return config
        }
        c.speakerSets = system.speakerSets
        // Left to right as the listener faces, in plan, for Pan groups.
        let right = system.listener.point(Polar(azimuth: -90, elevation: 0, distance: 1))
        let l = system.listener.position
        let axis = Position(right.x - l.x, right.y - l.y, 0)
        c.groups = show.groups.filter(isPlayable).map { g -> GroupConfig in
            var weights: [String: Double] = [:]
            for (key, db) in g.weightsDB {
                if let id = UUID(uuidString: key), let o = outputOf[id] { weights[String(o)] = db }
            }
            var config = GroupConfig(name: g.name, renderer: g.renderer,
                               speakers: g.speakers.compactMap { outputOf[$0] }.map(String.init).joined(separator: ", "),
                               gainDB: g.gainDB, weightsDB: weights, precedenceMS: g.precedenceMS, rolloff: g.rolloff,
                               referenceDistance: g.referenceDistance, distanceOffset: g.distanceOffset,
                               // Directional panners pan around it; every algorithm spreads around it.
                               reference: g.reference ?? system.listener.position,
                               dimensions: g.dimensions, blur: g.blur, rolloffDB: g.rolloffDB, neighbours: g.neighbours,
                               spread: g.spread, tightness: g.tightness, panLawDB: g.panLawDB)
            config.panAxis = axis
            config.calculateDelays = g.calculateDelays
            config.calculateLevels = g.calculateLevels
            config.fixedLevelDB = g.fixedLevelDB
            config.directAmbisonics = g.directAmbisonics
            return config
        }
        let lfe = system.lfeSpeakers.compactMap { outputOf[$0] }
        if system.lfeMode == .equal {
            c.lfeOutputs = lfe.isEmpty ? nil : lfe.map(String.init).joined(separator: ", ")
        } else {
            // The subs as a group of their own, which the sources' LFE sends play through.
            c.lfeOutputs = nil
            if !lfe.isEmpty {
                let renderer: Renderer = system.lfeMode == .delay ? .delay : (system.lfeMode == .pan ? .pan : .dbap)
                var sub = GroupConfig(name: Self.lfeGroupName, renderer: renderer,
                                      speakers: lfe.map(String.init).joined(separator: ", "),
                                      reference: system.listener.position)
                sub.panAxis = axis
                c.groups.append(sub)
            }
        }
        // With no group to play through (none yet, the last deleted, or none with enough speakers),
        // the sources play nothing rather than fail the layout.
        c.sources = c.groups.isEmpty ? [] : show.sources.map(sourceConfig)
        c.rooms = roomConfigs()
        c.audience = system.audience
        return c
    }

    /// The name the LFE group goes by in the renderer when it is a Delay or DBAP group.
    public static let lfeGroupName = "LFE (subs)"

    /// A show made from engine.json's speakers, groups and sources (milestone 2's layout keys).
    public static func importing(_ config: EngineConfig, name: String) throws -> ShowState {
        var speakers = config.speakers.map {
            Speaker(number: $0.output, name: $0.name, output: $0.output, position: $0.position, delayMS: $0.delayMS,
                    trimDB: $0.trimDB, invert: $0.invert, mute: $0.mute, eq: $0.eq, limiterDB: $0.limiterDB,
                    limiterReleaseMS: $0.limiterReleaseMS)
        }
        func speakerID(output: Int) -> UUID {
            if let s = speakers.first(where: { $0.output == output }) { return s.id }
            // An LFE output with no speaker: add one at the stage centre so it can be listed.
            let s = Speaker(number: output, name: "LFE \(output)", output: output, position: Position(0, 0, 0), type: "sub")
            speakers.append(s)
            return s.id
        }
        var groups: [SpeakerGroup] = []
        for (i, g) in config.groups.enumerated() {
            let outs = try Routing.channelList(g.speakers, limit: config.outputs, side: "output")
            let ids = outs.map { speakerID(output: $0) }
            var weights: [String: Double] = [:]
            for (key, db) in g.weightsDB { if let o = Int(key), let k = outs.firstIndex(of: o) { weights[ids[k].uuidString] = db } }
            groups.append(SpeakerGroup(number: i + 1, name: g.name, renderer: g.renderer, speakers: ids, gainDB: g.gainDB,
                                       weightsDB: weights, precedenceMS: g.precedenceMS, rolloff: g.rolloff,
                                       referenceDistance: g.referenceDistance, distanceOffset: g.distanceOffset,
                                       reference: g.reference, dimensions: g.dimensions, blur: g.blur, rolloffDB: g.rolloffDB,
                                       neighbours: g.neighbours, spread: g.spread, tightness: g.tightness))
        }
        let lfe = try config.lfeOutputs.map { try Routing.channelList($0, limit: config.outputs, side: "output") } ?? []
        let lfeIDs = lfe.map { speakerID(output: $0) }
        let sources = config.sources.enumerated().map { i, s -> Source in
            // No groups listed meant every group at 0 dB.
            let sends = s.groups.map { named -> [GroupSend] in
                groups.filter { named[$0.name] != nil }.map { GroupSend(group: $0.id, gainDB: named[$0.name]!) }
            } ?? groups.map { GroupSend(group: $0.id) }
            return Source(number: i + 1, name: s.name, input: s.input, position: s.position, gainDB: s.gainDB, mute: s.mute,
                          width: s.width, sends: s.roomMic == true ? [] : sends, lfeDB: s.lfeDB, roomMic: s.roomMic ?? false)
        }
        let state = ShowState(show: Show(name: name, sources: sources, groups: groups),
                              system: SystemLayer(speakers: speakers, lfeSpeakers: lfeIDs))
        try state.validate()
        return state
    }
}
