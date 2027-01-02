// feral-cli: offline checks and renders through the same render core the engine plays live, show
// files, and the running engine from Terminal.
//
//   feral-cli check                                 run the known-answer checks
//   feral-cli bench                                 time the render core at 128 x 128, with and without reverb
//   feral-cli taps    [--config PATH]               every source's gain and delay per speaker
//   feral-cli acoustics [--config PATH]             the room mics and their loop gain (active acoustics)
//   feral-cli design [--config PATH]                the Ambiance design checks (mic and speaker placement)
//   feral-cli calibrate [STEP | all | listen MIC | cancel]   the room calibration on the running engine
//   feral-cli impulse [--config PATH] [--source N]  render an impulse and measure what each output gets
//   feral-cli render  [--config PATH] [IN.wav] OUT.wav [--seconds S] [--tail S]
//   feral-cli show import OUT.feralshow [--config PATH]   make a show from engine.json's layout keys
//   feral-cli show info [PATH.feralshow]            what a show holds
//   feral-cli status | go [CUE] | recall SNAPSHOT [--fade S] | move SOURCE X Y [Z] | store NAME [--fade S]
//             | cue NUMBER SNAPSHOT [--fade S] [--name N] [--follow] | stop | save [--as PATH]
//             | open PATH [--discard]                  the running engine
//   feral-cli trigger list|add|remove | admbox | release SOURCE...      the trigger map, ADM box, owners
//   feral-cli osc ADDRESS [ARGS] | osc-watch [--adm]                     OSC to and from the engine
//   feral-cli midi program N | note N | cc N V | msc go [CUE] | mtc [TIME] | list     MIDI to the engine
//   feral-cli motion ... | ltc-wav OUT.wav                               motion clips, tempo, timecode
//   feral-cli layout list | layout add PRESET [radius=M | box=W,D,H] ...   speakers from layout presets
//   feral-cli layout import FILE.xld [turn=DEG] [centre] [merge=M] ...    speakers from Soundvision or ArrayCalc
//   feral-cli meters [all] [--seconds S] | monitor [--seconds S]         levels, and the OSC/MIDI it hears
//
// --config defaults to the engine's own settings, ~/Library/Application Support/Feral/engine.json.
// taps, impulse and render use the show engine.json names (or --show PATH), as the engine does.
import FeralControl
import FeralOffline
import FeralScene
import Foundation

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("feral-cli: \(message)\n".utf8))
    exit(2)
}

var args = Array(CommandLine.arguments.dropFirst())
let command = args.first ?? "help"
if !args.isEmpty { args.removeFirst() }

var configURL = EngineConfig.defaultURL
var showPath: String?
var source: Int?
var seconds: Double?
var tail = 1.0
var fade: Double?
var cueName: String?
var follow = false
var host = "127.0.0.1"
var port: Int?
var oscPort: Int?
var adm = false
var channel: Int?
var midiDestination = "Feral"
var fps: Double?
var startTime: String?
var scopeSources: [String]?
var scopeFields: [String]?
var scopeRooms: [String]?
var saveAsPath: String?
var discard = false
var files: [String] = []
while !args.isEmpty {
    let arg = args.removeFirst()
    func value() -> String {
        guard !args.isEmpty else { fail("\(arg) needs a value") }
        return args.removeFirst()
    }
    switch arg {
    case "--config": configURL = URL(fileURLWithPath: value())
    case "--show": showPath = value()
    case "--fade":
        guard let n = Double(value()) else { fail("--fade needs a number of seconds") }
        fade = n
    case "--name": cueName = value()
    case "--follow": follow = true
    case "--as": saveAsPath = value()
    case "--discard": discard = true
    case "--host": host = value()
    case "--osc-port":
        guard let n = Int(value()) else { fail("--osc-port needs a number") }
        oscPort = n
    case "--adm": adm = true
    case "--channel":
        guard let n = Int(value()) else { fail("--channel needs a number from 1 to 16") }
        channel = n
    case "--to": midiDestination = value()
    case "--fps":
        guard let n = Double(value()) else { fail("--fps needs 24, 25 or 30") }
        fps = n
    case "--start": startTime = value()
    case "--sources": scopeSources = value().split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }
    case "--fields": scopeFields = value().split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }
    case "--rooms": scopeRooms = value().split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }
    case "--port":
        guard let n = Int(value()) else { fail("--port needs a number") }
        port = n
    case "--source":
        guard let n = Int(value()) else { fail("--source needs an input number") }
        source = n
    case "--seconds":
        guard let n = Double(value()) else { fail("--seconds needs a number") }
        seconds = n
    case "--tail":
        guard let n = Double(value()) else { fail("--tail needs a number") }
        tail = n
    default:
        if arg.hasPrefix("--") && Double(arg) == nil { fail("unknown option \(arg); try feral-cli help") }
        files.append(arg)
    }
}

/// engine.json's settings alone.
func loadEngineConfig() -> EngineConfig {
    do { return try EngineConfig.load(from: configURL) } catch {
        fail("\(configURL.path): \(error)")
    }
}

/// engine.json's show (or --show), with its journal replayed.
func openShow(_ config: EngineConfig) -> ShowFile.Opened {
    var c = config
    if let showPath { c.show = NSString(string: showPath).standardizingPath.hasPrefix("/") ? showPath
                      : FileManager.default.currentDirectoryPath + "/" + showPath }
    do {
        let opened = try ShowFile.open(for: c, configURL: configURL)
        for p in opened.problems { print("note: \(p) (skipped)") }
        return opened
    } catch { fail("\(error)") }
}

/// engine.json's settings with its show's layout, as the engine plays them.
func loadConfig() -> EngineConfig {
    let config = loadEngineConfig()
    let opened = openShow(config)
    let c = opened.state.engineConfig(base: config)
    do { try c.validate() } catch { fail("\(opened.url.path): \(error)") }
    return c
}

/// Pads text on the right to a width, for columns.
func pad(_ s: String, _ width: Int) -> String { s.count >= width ? s : s + String(repeating: " ", count: width - s.count) }

func db(_ g: Float) -> String { g == 0 ? "-inf" : String(format: "%+.1f", 20 * log10(Double(abs(g)))) }

switch command {
case "check":
    let results = KnownAnswers.run()
    for r in results {
        print("\(r.passed ? "PASS" : "FAIL")  \(r.name)")
        if !r.passed { print("      \(r.detail)") }
    }
    let failed = results.filter { !$0.passed }.count
    print(failed == 0 ? "All \(results.count) checks passed." : "\(failed) of \(results.count) checks FAILED.")
    exit(failed == 0 ? 0 : 1)

case "bench":
    runBench()

case "taps":
    let config = loadConfig()
    guard config.isSpatial else { fail("\(configURL.path) has no groups, so nothing is rendered spatially") }
    do {
        let renderer = try SpatialRenderer(config: config)
        for line in renderer.groupSummaries { print("group \(line)") }
        let names = Dictionary(config.speakers.map { ($0.output, $0.label) }, uniquingKeysWith: { a, _ in a })
        for (i, s) in config.sources.enumerated() {
            let p = s.position
            print("\nsource \(s.label) at [\(p.x), \(p.y), \(p.z)]" + (s.mute ? " (muted)" : ""))
            for t in renderer.allTaps[i].sorted(by: { $0.delay != $1.delay ? $0.delay < $1.delay : $0.output < $1.output }) {
                let name = names[t.output + 1] ?? "output \(t.output + 1)"
                let delay = t.delayed ? String(format: "%7.2f ms", t.delay * 1000) : "          "
                let level = String(repeating: " ", count: max(0, 6 - db(t.gain).count)) + db(t.gain)
                print("  \(pad(name, 28)) \(pad(t.group, 10)) \(level) dB  \(delay)")
            }
        }
    } catch { fail("\(error)") }

case "acoustics":
    let config = loadConfig()
    let r = config.activeAcousticsReport()
    print(r.summary)
    func f(_ v: Double?, _ format: String = "%+.1f") -> String { v.map { String(format: format, $0) } ?? "-" }
    if !r.mics.isEmpty {
        print("\n" + pad("input", 7) + pad("name", 16) + pad("room", 14) + pad("line", 6) + pad("send dB", 9) + pad("early", 7)
              + pad("early dB", 10) + pad("nearest m", 11) + "loop dB")
        for m in r.mics {
            print(pad(String(m.input), 7) + pad(m.name ?? "", 16) + pad(m.room ?? "-", 14) + pad(m.line.map { String($0 + 1) } ?? "-", 6)
                  + pad(f(m.sendDB), 9) + pad(String(m.earlyPaths), 7) + pad(f(m.earlyDB), 10) + pad(f(m.nearestSpeaker, "%.1f"), 11)
                  + f(m.loopDB) + (m.mute ? "  (muted)" : ""))
        }
    }
    for room in r.rooms {
        print("\nroom \(room.name): \(room.mics) mic(s), unitary, decay \(f(room.decayS, "%.2f")) s"
              + (room.venueDecayS.map { String(format: ", venue %.2f s, ratio %.2f", $0, room.ratio ?? 0) } ?? "")
              + (room.maxRatio.map { String(format: ", double slope above %.2f", $0) } ?? ""))
    }
    if r.loopDB != nil {
        print("\nchannels \(r.channels), speakers \(r.speakers); loop \(f(r.loopDB)) dB; Poletti 50 % limit \(f(r.limitDB)) dB, "
              + "safe (1 in 1000) \(f(r.safeDB)) dB; margin \(f(r.marginDB)) dB; power gain \(f(r.powerGainDB)) dB; \(r.status.rawValue)")
    }
    for n in r.notes { print("note: \(n)") }

case "impulse":
    var config = loadConfig()
    config.testSignal = .off
    config.testMotion = nil
    let input = source ?? config.sources.first?.input ?? 1
    guard (1...max(config.inputs, 1)).contains(input) else { fail("--source must be an input from 1 to \(config.inputs)") }
    do {
        let renderer = try OfflineRenderer(config: config)
        let arrivals = renderer.impulse(input: input, seconds: 1.2)
        let names = Dictionary(config.speakers.map { ($0.output, $0.label) }, uniquingKeysWith: { a, _ in a })
        print("impulse into input \(input): \(arrivals.count) output(s) reached (arrival is the loudest sample; level is the energy)")
        for a in arrivals.sorted(by: { $0.milliseconds != $1.milliseconds ? $0.milliseconds < $1.milliseconds : $0.output < $1.output }) {
            let name = names[a.output] ?? "output \(a.output)"
            print("  \(pad(name, 28)) " + String(format: "%8.2f ms  %+6.1f dB", a.milliseconds, a.levelDB)
                  + (a.inverted ? "  inverted" : ""))
        }
    } catch { fail("\(error)") }

case "render":
    guard (1...2).contains(files.count) else { fail("render needs an output file (and optionally an input file first)") }
    var config = loadConfig()
    var input: [[Float]] = []
    var length = Int((seconds ?? 10) * config.sampleRate)
    if files.count == 2 {
        do {
            let wav = try WAV.read(URL(fileURLWithPath: files[0]))
            guard wav.sampleRate == config.sampleRate else {
                fail("\(files[0]) is at \(Int(wav.sampleRate)) Hz but the engine runs at \(Int(config.sampleRate)) Hz")
            }
            input = wav.channels
            length = seconds.map { Int($0 * config.sampleRate) } ?? wav.frames + Int(tail * config.sampleRate)
            if input.count > config.inputs { print("note: the file has \(input.count) channels; only the first \(config.inputs) are engine inputs") }
        } catch { fail("\(error)") }
    } else if config.testSignal == .off {
        print("note: no input file and no testSignal in the config, so the render is silent")
    }
    config.bufferFrames = min(config.bufferFrames, 4096)
    do {
        let renderer = try OfflineRenderer(config: config)
        let started = Date()
        let out = renderer.render(length: length, input: input)
        try WAV(sampleRate: config.sampleRate, channels: out).write(to: URL(fileURLWithPath: files.last!))
        let peak = out.map { $0.map { abs($0) }.max() ?? 0 }.max() ?? 0
        print("wrote \(files.last!): \(out.count) channels, "
              + String(format: "%.1f s, peak ", Double(length) / config.sampleRate) + db(peak)
              + String(format: " dBFS, rendered in %.1f s", Date().timeIntervalSince(started)))
    } catch { fail("\(error)") }

case "show":
    let sub = files.first ?? "info"
    switch sub {
    case "import":
        guard files.count == 2 else { fail("show import needs the new show's path: feral-cli show import My.feralshow") }
        let out = URL(fileURLWithPath: files[1])
        guard out.pathExtension == ShowFile.fileExtension else { fail("the show's name must end in .\(ShowFile.fileExtension)") }
        guard !FileManager.default.fileExists(atPath: out.path) else { fail("\(out.path) exists already") }
        let config = loadEngineConfig()
        do {
            let state = try ShowState.importing(config, name: out.deletingPathExtension().lastPathComponent)
            try state.engineConfig(base: config).validate()
            try ShowFile.save(state, to: out)
            print("wrote \(out.path): \(state.system.speakers.count) speaker(s), \(state.show.groups.count) group(s), "
                  + "\(state.show.sources.count) source(s)")
        } catch { fail("\(error)") }
    case "info":
        if files.count == 2 { showPath = files[1] }
        let opened = openShow(loadEngineConfig())
        let s = opened.state
        print("\(s.show.name): \(opened.url.path)" + (opened.exists ? "" : " (not saved yet: made from engine.json)"))
        if opened.replayed > 0 { print("\(opened.replayed) unsaved change(s) in its journal") }
        print("\nspeakers (\(s.system.speakers.count))")
        for sp in s.system.speakers.sorted(by: { $0.number < $1.number }) {
            let p = sp.position
            print("  \(pad(sp.label, 22)) output \(pad(String(sp.output), 4)) at [\(p.x), \(p.y), \(p.z)]"
                  + (s.system.lfeSpeakers.contains(sp.id) ? "  LFE" : ""))
        }
        print("\ngroups (\(s.show.groups.count))")
        for g in s.show.groups {
            let outs = g.speakers.compactMap { s.speaker($0)?.output }.map(String.init).joined(separator: ", ")
            print("  \(pad("\(g.number) \(g.name)", 22)) \(pad(g.renderer.rawValue, 6)) outputs \(outs)")
        }
        print("\nsources (\(s.show.sources.count))")
        for src in s.show.sources {
            let p = src.position
            let sends = src.sends.compactMap { send in s.group(send.group).map { "\($0.name) \(db(Float(pow(10, send.gainDB / 20))))" } }
            print("  \(pad(src.label, 22)) input \(pad(String(src.input), 4)) at [\(p.x), \(p.y), \(p.z)]"
                  + (src.mute ? " muted" : "") + "  sends: " + (sends.isEmpty ? "none" : sends.joined(separator: ", ")))
        }
        print("\nsnapshots (\(s.show.snapshots.count))")
        for snap in s.show.snapshots.sorted(by: { $0.number < $1.number }) {
            print("  \(pad(snap.label, 22)) \(snap.sources.count) source(s), fade \(snap.fadeSeconds) s \(snap.curve.rawValue)")
        }
        print("\ncues (\(s.show.cues.count))")
        for cue in s.orderedCues {
            let snap = cue.snapshot.flatMap { s.snapshot($0) }.map { "snapshot \($0.label)" } ?? "no snapshot"
            print("  \(pad(cue.label, 22)) \(snap)" + (cue.fadeSeconds.map { ", fade \($0) s" } ?? "")
                  + (cue.autoFollow ? ", auto-follow" : ""))
        }
    default:
        fail("show \(sub)? Try feral-cli show import My.feralshow, or feral-cli show info")
    }

case "osc", "osc-watch":
    runOSCCommand(command, files)

case "midi":
    #if canImport(CoreMIDI)
    runMIDICommand(files)
    #else
    fail("MIDI needs macOS")
    #endif

case "ltc-wav":
    writeLTCFile(files)

case "layout":
    runLayoutCommand(files)

case "audience":
    runAudienceCommand(files)

case "design":
    runDesignCommand()

case "calibrate":
    #if canImport(Network)
    runCalibrateCommand(files)
    #else
    fail("talking to the engine needs macOS")
    #endif

case "motion":
    #if canImport(Network)
    runMotionCommand(files)
    #else
    fail("talking to the engine needs macOS")
    #endif

case "status", "go", "recall", "move", "store", "cue", "stop", "save", "open", "trigger", "admbox", "release", "meters", "monitor", "device", "patch":
    #if canImport(Network)
    runEngineCommand(command, files)
    #else
    fail("talking to the engine needs macOS")
    #endif

default:
    print("""
    feral-cli: offline checks and renders through Feral's render core

    feral-cli check                                   run the known-answer checks
    feral-cli bench                                   time the render core at 128 in x 128 out, with and without the reverb
    feral-cli taps    [--config PATH]                 every source's gain and delay per speaker
    feral-cli impulse [--config PATH] [--source N]    play an impulse into input N and measure each output
    feral-cli render  [--config PATH] [IN.wav] OUT.wav [--seconds S] [--tail S]
                                                      render a file (or the test signal) to a multichannel WAV
    feral-cli show import OUT.feralshow               make a show from engine.json's speakers, groups and sources
    feral-cli show info [PATH.feralshow]              what a show holds (default: engine.json's show)
    feral-cli design                                  the Ambiance design checks: mics and speakers against the
                                                      room's critical distance, speaker spacing, reverb coverage

    The running engine:
    feral-cli status                                  the show, the current and next cue, the audio device
    feral-cli go [CUE]                                run the next cue, or cue CUE (a number such as 12.5)
    feral-cli recall SNAPSHOT [--fade S]              recall a snapshot (by number or name)
    feral-cli move SOURCE X Y [Z]                     move a source (by number) to X Y Z metres
    feral-cli store NAME [--fade S] [--sources 1,2,G:Band] [--fields position,gain,gate,...] [--rooms 1,2]
                                                      store a new snapshot: every source and field, or only these
                                                      (G:NAME is a source group; fields: \(SnapshotField.allCases.map(\.rawValue).joined(separator: ",")))
    feral-cli cue NUMBER SNAPSHOT [--fade S] [--name N] [--follow]   add a cue (or change cue NUMBER)
    feral-cli stop                                    stop every running fade where it is
    feral-cli save                                    save the show (and empty its journal)
    feral-cli save --as PATH.feralshow                save the show as a new show file and play that one
    feral-cli open PATH.feralshow [--discard]         open another show (--discard drops unsaved changes)
    feral-cli release SOURCE...                       hand sources' positions back to cues from QLab/OSC
    feral-cli meters [all] [--seconds S]              input and output levels (loudest over S seconds, default 2);
                                                      all: every channel, not only the ones the show uses
    feral-cli monitor [--seconds S]                   every OSC and MIDI message the engine gets, and what it did
    feral-cli device [NAME]                           the audio devices on the engine's Mac, or switch the engine to one
    feral-cli calibrate                               the calibration steps and their last reports
    feral-cli calibrate STEP [level=DB] [--seconds S] [dry]   run a step (preset, room, transfer, flatten-early,
                                                      flatten-late, balance, feedback, verify, finish)
    feral-cli calibrate all | listen MIC [--seconds S] | listen off | cancel | reset
    feral-cli patch [in|out CHANNELS FIRST|none]      the patch between the sound card and Feral's inputs and outputs;
                                                      e.g. patch in 1-2 33 (Feral inputs 1-2 from card inputs 33-34)

    The trigger map (console and QLab messages that fire cues) and the ADM-OSC box:
    feral-cli trigger list
    feral-cli trigger add program 5 go 12             program change 5 fires cue 12 (--channel N: one channel)
    feral-cli trigger add program any go {value}      every program change fires the cue with its number
    feral-cli trigger add note 60 recall 3 [--fade S] a note recalls snapshot 3
    feral-cli trigger add cc 20 127 stop              CC 20 at 127 stops every fade
    feral-cli trigger add osc /my/address any go      an OSC message (any first value) runs the next cue
    feral-cli trigger add msc go any go {value}       MSC (GO with any cue fires that cue; on without triggers)
    feral-cli trigger add program any motion play scene {value}   a program change plays the motion scene with its number
    feral-cli trigger remove N                        remove trigger N (as trigger list numbers them)
    feral-cli admbox [MINX MINY MINZ MAXX MAXY MAXZ]  show or set the box ADM-OSC's -1 to 1 spans (metres)

    Speaker layouts from presets (Dolby Atmos, ITU surround, Auro-3D, 22.2, rings, domes, a line):
    feral-cli layout list                             every preset
    feral-cli layout add PRESET [radius=M | box=W,D,H] [first=OUTPUT] [group=NAME | nogroup] [renderer=vbap] [nolfe] [dry]
    feral-cli layout import FILE.xld [turn=180] [mirror] [move=X,Y,Z | centre] [merge=M] [only=A1,OH] [skip=SUB]
              [delays] [nolfe] [first=OUTPUT] [group=NAME | nogroup] [renderer=delay] [dry]
                                                      speakers from an EASE file (Soundvision Export > EASE,
                                                      ArrayCalc File > Export > EASE > Coordinates of all sources)
              rings, domes: [rings=12@0,8@30,1@90] [centre]    line: [count=N] [width=M] [distance=M] [height=M]
                                                      add the speakers round the listener on free outputs, with an
                                                      output group (LFE channels join the LFE group); dry only prints them

    Audience areas (Robin Plus groups time their speakers from them):
    feral-cli audience                                list the areas and the Robin Plus groups
    feral-cli audience add X0 X1 Y0 Y1 [ear=H] [back=H] [name=NAME]
                                                      add a rectangle in metres, ear height H (default 1.2),
                                                      rising to back=H at Y1 for raked seating
    feral-cli audience remove N | clear               remove area N, or all of them

    Motion clips (moving sources along paths), their tempo and timecode:
    feral-cli motion                                  tracks, clips, scenes, tempo, the clock and what plays
    feral-cli motion add SHAPE SOURCE... [track=N] [row=R] [seconds=S|beats=B|bars=B] [size=W,D[,H]]
              [centre=X,Y,Z] [rotation=DEG] [tilt=DEG] [loop=loop|once|N] [then=stop|next|first|random|row:N]
              [start=free|beat|bar] [glide=S] [speed=X] [spacing=0-1] [shape=keep] [leader=SOURCE] [delay=S]
              [ease=easeInOut] [fadeout=S] [scatter=0-1] [wave=sine|triangle|saw|square] [cycles=N]
              [spread=0-1] [jitter=X]              (spread and jitter: swarm; wave and cycles: waveshaper)
                                                      add a clip; SHAPE: circle, line, figure8, spiral, wander, follow,
                                                      triangle, square, waveshaper, swarm
    feral-cli motion play|stop|pause|resume scene ROW | clip TRACK ROW | track TRACK [now]
    feral-cli motion play | pause | stop              run or pause the motion clock; stop every clip
    feral-cli motion bpm BPM [BEATS] | speed X        the tempo (beats a bar), every clip's speed
    feral-cli motion sync internal | mtc | ltc INPUT  what the motion clock follows
    feral-cli motion scene ROW NAME                   name a scene (row)
    feral-cli motion at TIME play scene 2             a timecode trigger (any motion action, go CUE, recall SNAPSHOT [--fade S]); at clear
    feral-cli motion fps 24|25|29.97|30               the frame rate timecode triggers are written in
    feral-cli motion chase on|off                     on: a timecode jump recalls the snapshot that should be up
    feral-cli motion remove TRACK                     remove a track and its clips
    feral-cli motion mute|solo TRACK [on|off]         mute a track, or move only solo tracks (no on/off: toggle)
    feral-cli motion copy|move TRACK ROW to TRACK ROW copy or move a clip to another cell
    feral-cli ltc-wav OUT.wav [--start T] [--seconds S] [--fps F]   write LTC to play into Feral (default 01:00:00:00, 60 s, 25)

    OSC and MIDI, as QLab, a console or Max would send them:
    feral-cli osc ADDRESS [ARGS]                      send one OSC message: feral-cli osc /feral/source/1/xyz 2 6 1.6
    feral-cli osc-watch [--adm] [--seconds S]         print every change the engine sends its OSC subscribers
    feral-cli midi program N | note N | cc N V | msc go [CUE] [--channel C] [--to DEST]
                                                      send MIDI to the engine's "Feral" destination
    feral-cli midi mtc [TIME] [--seconds S] [--fps F]  run MIDI timecode from TIME (default 01:00:00:00) for S seconds (30)
    feral-cli midi list                               the MIDI destinations on this Mac

    --config defaults to \(EngineConfig.defaultURL.path); --show PATH plays another show offline;
    --host and --port reach an engine on another Mac (default 127.0.0.1, engine.json's controlPort);
    --osc-port is the engine's OSC port (default engine.json's oscPort, 9200).
    """)
    exit(command == "help" || command == "-h" || command == "--help" ? 0 : 2)
}
