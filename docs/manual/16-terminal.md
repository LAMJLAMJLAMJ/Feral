# Terminal commands

Run these from the Feral folder (`cd ~/Documents/GitHub/Feral`).

## The engine: engine.sh

| Command | What it does |
| --- | --- |
| `./scripts/install-engine.sh` | Build and install (or update) the engine. Add a device name the first time |
| `./scripts/engine.sh status` | Is it running, and its pid |
| `./scripts/engine.sh log` | Watch the log (Ctrl-C to stop) |
| `./scripts/engine.sh reload` | Apply engine.json changes without stopping |
| `./scripts/engine.sh restart` | Restart the installed engine |
| `./scripts/engine.sh start`, `stop` | Start or stop it |
| `./scripts/engine.sh login on`, `off` | Start at login, or not |
| `./scripts/engine.sh crash` | Crash it on purpose; it should be back within a second |
| `./scripts/engine.sh uninstall` | Remove the launchd agent |
| `./scripts/build-app.sh && open build/Feral.app` | Build and open the app |

## feral-cli

Each command starts with `swift run -c release feral-cli`.

**Show and playback**

| Command | What it does |
| --- | --- |
| `status` | The show, the current and next cue, the device, who owns which source |
| `go [cue]` | GO |
| `stop` | Stop every fade |
| `recall N` | Recall snapshot N |
| `store "Name" [--fade S] [--sources …] [--fields …] [--rooms …]` | Store a snapshot |
| `cue NUMBER SNAPSHOT` | Add a cue |
| `move N X Y [Z]` | Move source N |
| `release N` | Hand source N back to cues |
| `save` | Save the show |
| `save --as ~/Shows/Venue.feralshow` | Save the show as a new show file and play that one from now on |
| `open ~/Shows/Venue.feralshow [--discard]` | Open another show; refused while there are unsaved changes, unless `--discard` drops them |
| `show info` | What the show holds |

**Audio**

| Command | What it does |
| --- | --- |
| `device` / `device "NAME"` | List devices / switch |
| `patch`, `patch in 1-2 33`, `patch out 5 none` | Show or change the patch |
| `meters` | Every input's and output's level |

**Speakers**

| Command | What it does |
| --- | --- |
| `layout list`, `layout add NAME` | Layout presets |
| `layout import FILE.xld` | Import from Soundvision or ArrayCalc |
| `audience` | Audience areas for Robin Plus |
| `taps` | Every source's level and delay per output |
| `acoustics` | The room mics and their loop gain (as the Active Acoustics window) |
| `calibrate` | The calibration steps and their reports |
| `calibrate STEP [level=-30] [--seconds 3] [dry]`, `calibrate all` | Run one step (dry: report only) or all of them |
| `calibrate listen MIC`, `calibrate cancel` | Hear one mic's reverb; stop a step |
| `design` | The design checks, offline from the show file |

**Control**

| Command | What it does |
| --- | --- |
| `trigger add …`, `trigger list`, `trigger remove N` | The trigger map ([External control](13-control.md#the-trigger-map)) |
| `osc ADDRESS [args]` | Send OSC to the engine |
| `osc-watch` | Show what the engine sends subscribers |
| `midi program 3`, `midi msc go 4`, `midi mtc 01:00:00:00 --seconds 20` | Send MIDI |
| `monitor` | The Control monitor's log |
| `admbox MINX MINY MINZ MAXX MAXY MAXZ` | The ADM-OSC box |

**Motion and timecode**

| Command | What it does |
| --- | --- |
| `motion` | What plays, the clock, the tempo |
| `motion add circle 1 seconds=8 size=8,8` | Add a clip |
| `motion scene 1 Intro`, `motion play scene 1`, `motion stop` | Scenes |
| `motion add waveshaper 1 row=2 size=12,3 wave=triangle cycles=3 ease=easeInOut fadeout=2` | A wave clip with easing and a fade out |
| `motion add swarm 1 2 row=3 size=10,8 spread=0.4 jitter=4` | A swarm of sources 1 and 2 |
| `motion mute 3`, `motion solo 3` | Mute or solo track 3 (again to undo) |
| `motion copy 1 2 to 3 4`, `motion move 1 2 to 3 4` | Copy or move the clip on track 1 row 2 to track 3 row 4 |
| `motion bpm 90` | Tempo |
| `motion sync internal`, `sync mtc`, `sync ltc 8` | What the clock follows |
| `motion at 01:00:05:00 play scene 1` | A timecode trigger |
| `motion fps 30`, `motion chase on` | Frame rate and chase |
| `ltc-wav FILE --start 01:00:00:00 --seconds 60` | Write an LTC test file |

**Offline checks**

| Command | What it does |
| --- | --- |
| `check` | The renderers' known-answer checks |
| `bench` | CPU at 128 × 128 |
| `impulse --source 1` | Each output's arrival time and level |
| `render --seconds 20 FILE.wav` | Render the show to a multichannel WAV |
