# Feral

In-house spatial audio engine for immersive live sound, on macOS. The design is in the [v1 technical design](https://claude.ai/artifact/313W4TBPo6gruTH6rBM8qq) and the background in the [platforms research](https://claude.ai/artifact/DeXcLoQPN3MHfYYRwwTGy9).

**Using Feral?** Start with the [user manual](docs/manual/README.md). This README is the technical reference.

This is **milestone 4, control**, on top of milestone 1's engine skeleton, milestone 2's renderers and milestone 3's show file and app: a headless `feral-engine` process that opens one Core Audio device and renders up to 128 sources to 128 speakers through Delay, VBAP and DBAP speaker groups, with per-speaker processing, and is restarted by launchd if it crashes. Sources, speakers and groups now live in a **show file** (a `.feralshow` package) with **snapshots**, a **cue list** and a **journal** of every change, and the **Feral Mac app** shows the layout on a plan and moves sources with the mouse. QLab, consoles and anything else can now drive the engine: **OSC** in Feral's own namespace and in **ADM-OSC**, a **trigger map** in the show that turns MIDI program changes, notes, CCs, MIDI Show Control or any OSC message into cues, and **position owners** so QLab and cues never fight over a source (see [OSC, MIDI and the trigger map](#osc-midi-and-the-trigger-map)).

## What's here

| Part | Contents |
| --- | --- |
| `Sources/FeralCore` | The real-time render core in C++20: render states, per-source delay lines, gain ramps, delay glides and crossfades, per-output processing, and the lock-free swap between the control and audio threads. Also the renderers' geometry (`include/feral_geometry.h`): Delay, VBAP (2D pairs, 3D triangulation with virtual speakers, MDAP width), DBAP, KNN and SPCAP, and EQ design. No Apple APIs, so it builds and tests on Linux. Swift reaches it through the C API in `include/feral_core.h`. |
| `Sources/FeralCoreAudio` | The Core Audio IOProc, in C++ so no Swift runs on the audio thread. It maps the device's streams (mono or interleaved) to engine channels. macOS only. |
| `Sources/FeralScene` | Engine settings (`engine.json`), the fixed routing, the show (sources, speakers, groups, snapshots, cues), its `.feralshow` package and journal, the commands that change it, snapshot fades, and `SpatialRenderer`, which turns the layout into render states. |
| `Sources/FeralControl` | The control link between the engine and the app or `feral-cli`: one JSON message per line over TCP, port 9100. OSC (reading and writing packets, the UDP server on port 9200), MIDI (a byte-stream parser with MIDI Show Control, and Core MIDI input with a virtual "Feral" destination), and `ControlMapper`, which turns OSC, ADM-OSC, MIDI and the trigger map into engine actions and changes back into OSC for subscribers. |
| `Sources/FeralApp` | The Feral Mac app (SwiftUI): the plan, the cue list with GO, snapshots, and an inspector for sources, speakers, snapshots and cues. |
| `Sources/FeralOffline`, `Sources/feral-cli` | Offline rendering through the same core, WAV files, and the known-answer checks: `feral-cli check`, `taps`, `impulse` and `render`. Show files: `show import`, `show info`. The running engine from Terminal: `status`, `go`, `recall`, `move`, `store`, `cue`, `stop`, `save`, `release`, `trigger`, `admbox`; `osc` and `osc-watch` to send and watch OSC, `midi` to send MIDI. |
| `Sources/FeralIO` | Core Audio device list, opening one device, and keeping it open: if it disappears, changes sample rate or changes its channels, the engine keeps its state and reopens it every second until it is back. macOS only. |
| `Sources/feral-engine` | The engine process. |
| `launchd/local.feral.engine.plist` | The launchd agent: restarts within about a second after a crash; starts at login only if turned on. |
| `scripts/` | `build-engine-app.sh` (bundle), `install-engine.sh` (install or update the agent), `engine.sh` (status, log, reload, restart, stop, crash test), `build-app.sh` (the Mac app). |
| `examples/stage-test.json`, `examples/stage-test.feralshow` | Engine settings and a show for a 26-speaker test layout: a Delay group (front line, fills, delays), a VBAP overhead ring, two subs on the LFE send, a pink-noise test source, and five cues that walk it around the venue. |
| `Tests/` | OSC packets (known bytes, malformed packets and a 20,000-packet fuzz), the MIDI parser and MSC, Feral's OSC namespace, ADM-OSC, the trigger map and the echo to subscribers; the show file, journal replay, commands, snapshots, fades and cue order; the control link's messages and (macOS) a real connection; from milestone 2, the known-answer checks, delay taps, spatial settings and WAV files; from milestone 1, the matrix and ramps, the state swap under concurrent publishing (run under the thread sanitizer on Linux CI), a timing check for a dense 128 by 128 matrix, and the IOProc on hand-made mono and interleaved buffer lists (macOS). |

### How a change reaches the audio

The control thread builds a new immutable render state (every output's taps: an input at a gain, straight or through the input's delay line, plus the output's processing) and publishes it by storing one atomic pointer. At the start of its next buffer the audio thread sees the new pointer and matches the new taps to the ones playing:

- a gain moves to its new value over one buffer, or over 50 ms when the change is a group, send or renderer change (an `engine.json` reload);
- a tap that is gone fades out, and a new one fades in;
- a delay glides to its new value at no more than a 0.5 % pitch shift, or, if it jumps by more than 5 ms, crossfades from the old delay to the new one over 30 ms;
- an output's alignment delay moves the same way, EQ coefficients interpolate over one buffer, and trim, polarity and mute ramp over one buffer.

It then records the state's sequence number; anything older can never be read again, so the housekeeping timer frees it. The audio thread never allocates, locks or logs. When the device stops, the delay lines and filters are cleared and the next start fades in from silence over one buffer.

### The renderers

Every source feeds each group it sends to, and each group's renderer turns the source's position into a gain (and for Delay groups a delay) per speaker. Positions are in metres: x to stage right, y towards the audience, z up, origin at stage centre on the stage floor.

- **Delay** (the main one for live, TiMax and Soundscape style): every speaker plays the source with the delay and level it would have if the sound came from the source's position, plus a precedence offset, so the first arrival at every seat is from the stage. Delay = (distance - nearest speaker's distance) / c + precedence; level = 6 dB less per doubling of distance beyond the nearest speaker (`rolloff` 1). Delays are read with 4-point Lagrange interpolation.
- **Robin Plus** (TiMax mode, version 1: a level and delay matrix worked out live from positions, with no image definitions): levels as Delay, but each speaker is delayed only as much as the **audience areas** need. Delay times every speaker as if someone sat right behind it on the line from the source; Robin Plus looks at the real seats (sampled over the areas every half metre round the edges and on a 1 m grid inside) and gives each speaker the least delay that still keeps it from arriving before the source's wavefront at any seat: lead = max over seats of (source-to-seat - speaker-to-seat), delay = (lead - the smallest lead) / c + precedence. High mains, side and rear speakers that nobody sits behind play earlier; delay speakers with seats behind them keep their whole distance, so they now wait slightly longer for the mains. With no audience areas it is Delay exactly.
- **VBAP** (overheads, domes, rings, lines): direction from the group's reference point; pairs in 2D, convex-hull triangles in 3D, with a virtual speaker closing an open dome underneath whose share is spread to its neighbours. `width` on a source spreads it (MDAP). Distance only changes level.
- **DBAP** (irregular layouts with no sweet spot): gain falls with distance from each speaker (`rolloffDB` per doubling), with `blur` so one speaker never takes everything.
- **KNN** (k nearest neighbours: as few speakers as possible): only the K nearest speakers by direction (`neighbours`) play; the nearest at full level and the others fading linearly with their extra angle out to `spread` degrees (plus 5 degrees, so a moving source never jumps from one speaker to the next). On a speaker with spread 0, only that speaker plays.
- **SPCAP** (speaker-placement correction amplitude panning, Sadek and Kyriakakis 2004; irregular layouts): every speaker gets a cardioid pointed at the source, (0.5 (1 + cos angle)) ^ `tightness`, divided by how crowded that speaker's neighbourhood is, so clusters of speakers neither pull the image nor get louder. Uses many speakers.
- **Spread.** A source's Spread (degrees) widens it in every algorithm: VBAP spreads it over several directions (MDAP), and the others play it as the RMS of nine copies turned across the spread around the listener (a Delay group keeps the source's own delays), so its total level stays the same.
- **Gate and expander** (per source, in its inspector under Gate and the mixer strip's GT button), after trim and before the EQ. A **gate** opens when the key reaches the threshold and closes, once the hold time is over, when it falls the hysteresis (0 to 20 dB) below it; closed it takes the sound down by the range (0 to 80 dB). An **expander** takes the sound down smoothly below the threshold, the ratio in dB for every dB in (1:2 is gentle), down to the range. Attack is the time to open fully, release the time to close through the whole range. The **key filter** (a high-pass and a low-pass) changes only what the gate listens to, so a kick drum's gate can ignore the hi-hat. A stereo pair's sides open and close together. Snapshots store and fade it (one switching on gets its new settings at once and its range grows from 0).
- **Distance modelling** (per source, in its inspector under Distance): the level falls by a set number of dB per doubling of distance from the listener beyond a reference distance (6 dB is the inverse square law), and air absorption takes off the highs with a shelf above 7 kHz, 0.1 dB per metre at 1× real air (up to 4×, at most 24 dB). It adds to the output groups' own roll-off, and snapshots store and fade it.
- **Editing several at once.** ⌘-click or ⇧-click several sources, or several speakers, in the sidebar or on the plan; the inspector then changes all of them together, as one command. Sliders (gain, spread, trim, send and LFE levels) move every selected one by the same amount, so their balance stays; a typed number (x, y, z, delay) or a switch (mute, polarity, sends, output groups) sets them all to it; Move by shifts them all by the same distance. EQ, compressor, distance and reverb show the first source's settings, and a change sets that setting on every one. Dragging one of them on the plan moves the whole selection (speakers only with Move speakers on); a plain click on one selects just it.
- **Snap to nearest speaker** (source inspector, or right-click one or more sources): moves each source onto the nearest speaker of the groups it sends to (several sources can land on one speaker); a stereo pair snaps each side.
- **2D or 3D.** Every algorithm can be flat (`dimensions` 2): only the azimuth and the distance in plan count, and a source's height is ignored. Delay, DBAP, KNN and SPCAP are 3D unless set to 2D; VBAP picks 2D by itself when its speakers are at about one elevation.

### The reverb (rooms)

A show has up to four **rooms** (sidebar > Rooms; start from a preset: studio, club, theatre, hall, arena, cathedral). Each source picks one in its inspector's **Reverb** section, with a send level and its early reflections on or off. The direct sound is never delayed or changed by any of it.

- **Early reflections** (per source): the room is a box (width, depth, height, centred on the listener unless moved). Each source gets its 16 earliest image sources (the six walls, then the ten earliest two-wall bounces), each delayed by its extra path length, quieter by 1/distance and by the walls' absorption, dulled by a wall filter, and panned with VBAP over the room's speakers from the listener. They move with the source (gliding like delays), and always arrive after the source's earliest speaker feed, so the direct sound stays first.
- **Late tail** (per room): the sources' sends are summed, pre-delayed, diffused and fed to a 16-line feedback delay network (Hadamard matrix, slowly modulated, all-pass interpolated) with a decay time (RT60, 0.1 to 30 s) in three bands split at 177 Hz and 5.7 kHz. Every speaker of the room gets every line with its own signs, so the tail is decorrelated across speakers, and its total power stays the same however many speakers play it. The room's size sets the lines' lengths (its mean free path). The reverb never reaches the listener before the direct sound, wherever the source is (also behind the speakers, and while it moves): each source's direct sound is timed at the listener (its earliest speaker feed, plus that speaker's alignment delay and distance to the listener), every reflection is timed to arrive after it by its own path difference (at least 1 ms), and a room's tail waits for the latest direct sound among the sources sending to it. The pre-delay adds to that. When a reflection or a tail has to come later (a source moved back, or came back into a room), it jumps to its new delay and rises back from silence over 2 ms rather than gliding or crossfading, which would keep playing the earlier delay for a moment.
- **Speakers:** every speaker but the LFE ones, or with **Use speaker subset** ticked, only the ticked speakers.
- **Distance:** the reverb follows a source's distance modelling, less steeply than the direct sound, so a source sounds wetter as it moves away: its reflections fall with the direct sound but each comes nearer the direct sound's level the farther the source is (from 2 m to 16 m at 6 dB a doubling: direct -18 dB, reflections about -11 dB), and its send to the tail falls half as much as the direct sound (-9 dB).
- Snapshots store a source's reverb (room, send, reflections) and fade it; changing room fades out of one and into the other. Rooms change smoothly: a new decay settles in about 50 ms, a new size in about half a second (more for a big jump, as the tail's lines never stretch faster than 5 %), and pre-delay glides. The tail starts at the same level whatever its decay, as in a real room, so a longer decay is heard as more reverb, not a fainter one, and snapshots store them too: a snapshot's **Rooms** field keeps every room's sound (decay, size, levels, walls, mute; not its name, place or speakers), and a recall fades them with the sources (sizes and decays geometrically, levels in dB). It is on for new snapshots; switch it off in the snapshot's Stores list to leave the rooms alone. Changing a room by hand during a fade takes it out of the fade.
- **How it sounds** (the room inspector's first section, and OSC): size, reverberance, heaviness, liveness, presence and envelopment, each 0 to 100. Each is a view of the room's own settings and moves them: size the dimensions (30 m³ to 300 000 m³, proportions kept), reverberance the mid decay (0.2 to 12 s), heaviness the low decay (0.5× to 2.5×), liveness the high decay (0.15× to 1.2×) and the walls, presence the reflections' level (-24 to +6 dB), envelopment the tail's level (-30 to +6 dB).
- **Late** (the room inspector, and OSC `/feral/room/{r}/close`, `/far`, `/linearity`, `/fadein`, `/onset`, `/hpf`, `/lpf`, `/gainshape`, `/delayshape`), as on L-ISA's Room Engine:
  - **Close / Far**: off, the tail drops by half the source's distance modelling. On, it follows the room's own curve, from Close (a source at the listener) to Far (at the far distance, by default the room's farthest speaker). **Linearity** shapes the curve (0.5 is straight in dB). **Fade-in** keeps a source dry at the listener and fades the tail in up to a quarter of the far distance.
  - **Onset**: the tail builds up over this time after its pre-delay (Auto follows the room's size, about 45 ms for 20 000 m³).
  - **High-pass / low-pass** on the tail. These are the only late controls that also shape room mics' lines.
  - **Gain shaping** gathers the tail round each source's direction (above 0) or moves it away (below 0, for intelligibility). **Delay shaping** makes the tail arrive later away from the source (above 0) or towards it (below 0), up to three times the room's pre-delay plus its mean free time. For this, a room runs as four decorrelated zones round the listener (front, left, back, right), each played mostly on the speakers in its direction, at the same total power as one room. A room that room mics feed stays one unitary room, so shaping is off there.
- **Master and Reverb** faders with mutes, at the right of the mixer (OSC `/feral/master DB`, `/feral/master/mute 0|1`, `/feral/reverb DB`, `/feral/reverb/mute 0|1`). Master is every speaker output (not binaural or the monitor). Reverb is every room's tail and reflection. In a room that room mics feed it sets the ordinary sources' sends instead, so the regenerative loop stays where it is. A snapshot that stores rooms stores both faders and fades them.
- **Solo** hears the soloed sources with their reverb: their own reflections, and each room run a second time on the soloed sources' sends alone, so the solo's tail holds nothing of the other sources (it starts empty when the solo starts). PFL stays dry: it is the input before the fader and before any spatial processing.

### Active acoustics: room mics, Early Matrix and the loop

A source can be a **room mic** (its inspector, Input section, **Room mic (active acoustics)**): a microphone hanging in the room, as in an Ambiance, Constellation or AFC system. A room mic plays in two ways, as L-ISA's Room Engine does, and never through the panning algorithms:

- **Late**: its room's tail, at its reverb send, with no reflections and no distance modelling (its EQ, trim, delay and compressor still apply). A room fed by room mics is **unitary** (Poletti's all-pass reverberator, 1995): each mic has a line of its own in the room (mic 1 line 1, and so on, 16 lines), and the room passes every frequency at the same power, so it adds a decay without colouring the loop. Ordinary sources still feed it the normal way, at the normal tail level.
- **Early**: the **Early Matrix**, a direct feed from the mic to chosen speakers, each crosspoint a gain, a delay (up to 500 ms) and a mute, with no reverb at all. **Fill from geometry** picks each mic's nearest speakers beyond a minimum distance (4 m), quieter the farther they are from the mic (Shading, 6 dB per doubling of distance by default; 0 makes them equal), together adding up to a level (-6 dB over 8 speakers by default), and delays each so its sound reaches every audience seat (or the listener) at least a pre-delay (15 ms) after the mic's own direct sound. Every crosspoint can be edited by hand afterwards. **Global mute** silences the whole matrix.

Both sends are held at or below engine.json's `roomMicMaxSendDB` (0 dB by default).

The speakers' sound reaches the mics again, so the loop (mics, room and matrix, speakers, room, mics) regenerates: more mic gain gives a longer, louder decay, until it feeds back. The early and late paths share one stability budget.

**Monitoring the loop.** The engine works out the loop's gain from the speakers-to-mics paths (from the virtual venue for now, measured in a later stage) and every route through the rooms and the Early Matrix. It compares it with Poletti's limits (2010) for that many channels: at the 50 % limit half of such systems feed back, at the safe limit one in a thousand. Its status is one of ok (3 dB or more under the safe limit), close, over (may ring), unstable (likely to feed back), off (room mics feed nothing) or unknown (no venue). It also gives the power gain (how much louder the room gets) and warns when the room's decay is more than twice the venue's own, as a double slope can then be heard. You can see it:

- in the app, **Window > Active Acoustics** (⌥⌘A): the status and values, the notes, each room, and one row per room mic (live input level, room, line, send, Early Matrix crosspoints, nearest speaker, its own loop gain); its **Early Matrix** tab is the crosspoint grid (Connection, Gain, Delay and Mute views, Fill from geometry, Clear all, Global mute). A room mic's inspector opens it too;
- in the engine log, a line each time the status or margin changes;
- from Terminal, `feral-cli acoustics` (the same report, for the installed engine.json and show).

The estimate errs on the safe side: in the example show it says unstable about 2 to 3 dB before the simulation really feeds back.

**The virtual venue** (engine.json `"virtualVenue": {}`) simulates the room around the mics, so this can be heard without a hall. Each room mic's input is replaced by what a mic at its position would pick up:

- every speaker, by its distance (1/distance, and its travel time), a buffer late, like an interface's round trip;
- every other source's input, from where that source stands, as a performer would be heard unamplified;
- the bare venue's own reverb (`decayS`, 1.2 s by default, at `reverbDB`, -18 dB re each speaker's direct sound at 1 m by default), decorrelated from mic to mic.

`micGainDB` (0 by default) is the simulated mics' preamp gain. In the example show with a Hall room and four mics sending at 0 dB, the report says ok up to about 0 dB, close at +2 to +4, over at +6 and unstable from +8; the simulation itself feeds back at about +9. Each speaker and performer makes its own reverberant field, as in a hall: a speaker alone is `reverbDB` above its reverb at 1 m, so its direct sound and reverb match at the critical distance (about 8 m at -18 dB), which is what the calibration's Transfer step measures. A simulated mic clips at +12 dBFS, so feedback stays loud but finite. Keep your listening level low when you try it. Set `"on": false` (or remove the key) to play the card's own inputs again.

### Active acoustics: mic buses, Cluster, calibration and design checks

These follow L-Acoustics' Ambiance design guide and calibration process (2025).

- **Mic buses.** A room mic's inspector (**Mic buses**) splits it into an **Early** bus (feeding its Early Matrix) and a **Late** bus (feeding its room's tail), each with its own gain and up to 4 flattening EQ bands. Shared by both buses, from the calibration: up to 8 feedback EQ bands, 4 signature bands and the mic gain. Each bus runs 16 biquads in the core. The **Role** picker marks a mic as Room (in the hall, away from the performers) or Stage (near them), for the design checks.
- **Cluster.** A room's inspector has a **Cluster** section: a dense burst of reflections built from what feeds the tail, spread over four mean free paths of a virtual room (its volume, or Auto for the room's box), with a gain against the tail (the guide starts at -6 dB) and a diffusion.
- **Speaker trims.** A room's **Speaker trims** lift or lower its tail and cluster on each speaker (-12 to +6 dB), to even the reverb over the audience. The Early Matrix and the direct sound are not affected.
- **Calibration.** **Window > Active Acoustics**, **Calibration** tab. Nine steps, each run by the engine through the real speakers and mics (sweeps at the chosen level and length):
  1. **Preset:** the mic rooms at 0 dB, a 15 ms onset, the Cluster at -6 dB with no diffusion, filters off.
  2. **Room:** a sweep from the stage speaker, recorded on the room mics: the room's passive RT (T20 at 500 Hz) and its direct-to-reverberant ratio. The RT sets the rooms' decay and the design checks.
  3. **Transfer:** each speaker in turn, recorded on every mic: the speaker-by-mic matrix. Early crosspoints whose direct-to-reverberant ratio is over -3 dB are muted (the mic is too close to that speaker).
  4. **Flatten Early** and 5. **Flatten Late:** a sweep in place of each mic, through its bus only. Each bus gets a gain so the diagonals sit within 3 dB, and 4 PEQ bands towards the target (flat to 500 Hz, then -2 dB per octave, 60 Hz to 6 kHz).
  6. **Balance:** sets the Cluster 6 dB under the Late level.
  7. **Feedback:** the whole open loop, mic to mic, with both buses on. Its largest eigenvalue per frequency shows where it would ring. 8 PEQ bands (60 Hz to 4 kHz) bring its peak-to-mean under 6 dB, and the mic gain is set so the loop sits 3 dB under instability.
  8. **Verify:** measures the loop again and reports the margin.
  9. **Finish:** locks the calibration. Locked, the buses and the calibration can't change until you **Unlock**.

  **Run all** runs steps 1 to 8 in order and stops at the first failure. Preset starts the mics at -12 dB (the calibration's mic gain) so the louder preset can't feed back; Feedback sets the real gain. **Clear all…** starts again from nothing (no calibration, the mics' buses off, muted Early crosspoints unmuted, no reports; the rooms keep their settings). Transfer never mutes every crosspoint of a mic: it keeps its two least coupled. The Active Acoustics loop values count the buses' gains, the calibration's mic gain, the Cluster and the trims. With **Apply** off, a step reports without changing the show. **Listen to** plays pink noise into one mic's Late bus, with the others muted, so you can hear each mic's reverb. Each step's report (lines, tables, curves) stays in the window and goes to the engine log. From Terminal: `feral-cli calibrate` (the steps and their reports), `feral-cli calibrate STEP [level=-30] [--seconds 3] [dry]`, `feral-cli calibrate all`, `feral-cli calibrate listen MIC`, `feral-cli calibrate cancel`.
- **Design checks.** The **Design** tab (and `feral-cli design`, offline, from the show file) works out the room's critical distance r_c = 0.057·√(QV/T). V is the mic rooms' box; T is the measured RT, or 1 s until the Room step has run. It then checks:
  - room mics at least r_c apart, and from the speakers they feed;
  - room mics at least r_c at Q = 3 from the scene speakers and the audience;
  - stage mics within r_c of a performer, 1.5 m apart, and clear of the scene speakers;
  - each reverb speaker no further from its neighbour than from the nearest seat;
  - the overheads (the top layer) trimmed about 2 dB over the surrounds;
  - the reverb speakers' level spread over the audience areas' seats (aim under 3 dB, at most 5).

On the virtual venue (`examples/virtual-venue.json`), Run all ends with the loop 3.0 dB under instability, and it stays stable.

In the app, output groups are at the top of the **Speakers** list: the Group button (or right-click on speakers) makes one from the selected speakers, and its inspector sets the name, level, algorithm and the algorithm's settings, and ticks its speakers with a trim each. A group with no speakers yet (or VBAP with fewer than two) plays nothing until it has them, so a group can be built up a speaker at a time. A speaker's inspector ticks the groups it is in.

## Getting started on your Mac

You need Xcode 16 or later (Swift 5.9+), on macOS 14 or later.

```sh
git clone https://github.com/LAMJLAMJLAMJ/Feral.git
cd Feral
swift test -c release           # run all tests
swift run feral-engine devices  # list audio devices with their UIDs and channel counts
```

### Install the engine

```sh
./scripts/install-engine.sh "MADIface XT"   # the device's UID or part of its name
./scripts/engine.sh log                      # watch it start
```

This builds `FeralEngine.app` (the engine inside a minimal app bundle, so macOS can ask once for audio input access), copies it to `~/Library/Application Support/Feral/`, writes `engine.json` there on first install, and starts the launchd agent. It does not start at login unless you turn that on (`./scripts/engine.sh login on`, or **Start engine at login** in the app's Engine menu); a reinstall keeps that choice. The first start asks for microphone access for "Feral Engine": allow it, or every input is silent. Run the script again after pulling changes to update the engine; `engine.json` is kept.

`./scripts/engine.sh crash` makes the engine crash on purpose; `./scripts/engine.sh status` should show it running again with a new pid about a second later. `./scripts/engine.sh stop` stops it cleanly and launchd leaves it stopped until `start` (or the next login, if login start is on). `./scripts/engine.sh uninstall` removes the agent.

### Settings: engine.json

`~/Library/Application Support/Feral/engine.json`. Every key is optional. After editing, `./scripts/engine.sh reload` applies it without stopping: a new routing ramps in over one buffer, and device changes reopen the device.

| Key | Default | Meaning |
| --- | --- | --- |
| `device` | none | The device's UID (best: from `feral-engine devices`) or part of its name |
| `sampleRate` | 48000 | Set on the device when the engine opens it |
| `bufferFrames` | 64 | Core Audio buffer size. 64 for shows; 128 or 256 is fine while programming |
| `inputs`, `outputs` | 128, 128 | Engine channels, up to 256 each |
| `firstInputChannel`, `firstOutputChannel` | 1, 1 | The device channel (from 1) that engine channel 1 uses; the rest follow in order |
| `routes` | passthrough | The fixed gain matrix: a list of `{ "inputs": "1-64", "outputs": "65-128", "gainDB": -3 }`. Equal-sized ranges pair up in order, one input to many outputs feeds them all, many inputs to one output sum. No routes means input n to output n |
| `refuseAggregateDevices` | true | Aggregate devices drift or resample between clocks, so the engine refuses them |
| `testSignal` | `"off"` | `"pink"` or `"sine"` plays a generated signal in place of input 1, to check outputs with nothing plugged in |
| `testSignalDB`, `testSignalHz` | -20, 1000 | The test signal's RMS level in dB re full scale (a sine peaks 3 dB higher), and the sine's frequency |
| `show` | `Shows/Default.feralshow` | The show to play: a `.feralshow` package, absolute, from `~`, or relative to engine.json's folder. With groups in the show, the engine renders its sources to them, and `routes` only adds fixed feeds on top (no passthrough) |
| `controlAddress` | `127.0.0.1` | Where the app and `feral-cli` reach the engine. `127.0.0.1` is this Mac only; `0.0.0.0` lets an app on another Mac connect. Needs an engine restart |
| `controlPort` | 9100 | The control link's TCP port |
| `oscAddress` | `0.0.0.0` | Where OSC is read: `0.0.0.0` is any network (QLab or a console on another machine), `127.0.0.1` this Mac only. Needs an engine restart |
| `oscPort` | 9200 | The UDP port OSC is read on; 0 turns OSC off |
| `midi` | true | Read MIDI for the trigger map and MIDI Show Control |
| `midiInputs` | every source | The MIDI sources to listen to, by name or part of one: `["IAC", "SD7"]`. The engine's own "Feral" destination always listens |
| `speakers`, `groups`, `sources`, `lfeOutputs` | none | Milestone 2's layout keys. They are only read once, to make the first show (below); after that the show holds the layout |
| `airTemperatureC` | 20 | Sets the speed of sound for Delay groups |
| `delayGlidePercent`, `delayJumpMS`, `delayCrossfadeMS` | 0.5, 5, 30 | A moving delay glides at most this fast (as a pitch shift); a jump bigger than `delayJumpMS` crossfades instead, over `delayCrossfadeMS` |
| `groupCrossfadeMS` | 50 | How long a reload's group, send or renderer changes take |
| `renderThreads` | one fewer than the Mac's performance cores | Render worker threads beside the audio thread. Each buffer the outputs are shared out in chunks of four between the audio thread and the workers (which join the device's audio workgroup, so they run as real-time threads on the performance cores); whatever a worker has not picked up the audio thread does itself, and the result is identical sample for sample. 0 renders on the audio thread alone. Read at start; the engine log says how many run |
| `monitor` | none (off) | The Binaural group (headphone monitor): `{ "left": 59, "right": 60, "gainDB": 0, "hrtf": "~/HRTF/compact" }`. `left` and `right` are the card output channels Binaural L and R play on (set in the Patch window, which writes them here; a card output takes one output, so not one a speaker output uses); `hrtf` is a folder of the MIT KEMAR "compact" set, or `"head model"` for the built-in spherical head; left out, the engine uses the `HRTF` folder next to engine.json (~/Library/Application Support/Feral/HRTF) when it is there, else the head model. Binaural L and R are two outputs of their own after Feral's, so Feral can have at most 254 outputs with them |
| `testMotion` | none | Moves one source by itself: `{ "source": 1, "shape": "circle", "center": [0, 6, 1.6], "radius": 6, "seconds": 20 }`, or `"shape": "line"` with `"from"` and `"to"` |

Milestone 2's layout keys, kept here because `feral-cli show import` and the engine's first start read them (the show file uses the same fields, with ids):

A **speaker**: `{ "output": 3, "name": "Main L", "position": [-6, 0, 5], "delayMS": 0, "trimDB": 0, "invert": false, "mute": false, "eq": [ { "type": "highPass", "hz": 80 }, { "type": "peak", "hz": 2500, "q": 2, "gainDB": -3 } ], "limiterDB": -1, "limiterReleaseMS": 200 }`. Only `output` and `position` are needed. `delayMS`, EQ (up to 8 bands: `peak`, `lowShelf`, `highShelf`, `lowPass`, `highPass`, `notch`, `allPass`), trim, `invert` (polarity), the limiter (none unless `limiterDB` is set; it has no look-ahead, so no latency) and `mute` are the system layer, which cues will never touch.

A **group**: `{ "name": "Main", "renderer": "delay", "speakers": "1-16" }`, with `gainDB` and `weightsDB` (per output: `{ "5": -6 }`) for any renderer, then per renderer:

| Renderer | Keys (defaults) |
| --- | --- |
| `delay` | `precedenceMS` (10), `rolloff` (1: 6 dB per doubling), `referenceDistance` (the nearest speaker's distance, at least 1 m), `distanceOffset` (the nearest speaker's distance) |
| `robinplus` | as `delay`; times its speakers from the top-level `audience` areas |
| `vbap` | `reference` (the speakers' centre in plan, 1.2 m up), `dimensions` (2 when the speakers are all at about one elevation, else 3), `rolloff` (1), `referenceDistance` (the speakers' mean distance) |
| `dbap` | `blur` (0.5 m), `rolloffDB` (6), `dimensions` (3) |
| `knn` | `neighbours` (3), `spread` (30 degrees), `dimensions` (3), `rolloff` (1), `referenceDistance` (the speakers' mean distance), `reference` (the listener) |
| `spcap` | `tightness` (1), `dimensions` (3), `rolloff` (1), `referenceDistance` (the speakers' mean distance), `reference` (the listener) |
| `pan` | `panLawDB` (3: constant power; 4.5; 6: linear). A console pan pot across a row of speakers (stereo, LCR): the source's position left to right as the listener faces pans between the two neighbouring speakers; past the ends it stays in the end speaker |

`delay` also takes `dimensions` 2, which measures distances in plan only.

A speaker can be in one Delay or Robin Plus group only (it can also be in any number of VBAP, DBAP, KNN and SPCAP groups, whose feeds add up).

**Audience areas** (top-level `audience` in engine.json, or the show's system layer): `[{ "name": "Stalls", "corners": [[-10, 3, 1.2], [10, 3, 1.2], [10, 18, 1.2], [-10, 18, 1.2]] }]`, corners in order round the area, each corner's z its ear height (higher at the back for raked seating). In the app they are edited in a Robin Plus group's inspector and drawn on the plan; from Terminal, `feral-cli audience`.

**Speaker sets** (TiMax speaker types; top-level `speakerSets`, and `"set": "NAME"` on a speaker): settings Robin Plus applies to every speaker in a set, by set rather than by speaker. `distanceDB` (dB per doubling of the source's distance, in place of the group's roll-off), `angleDB` (dB per degree between the source and the speaker, seen from the listener), `mixMinusM` (metres: a source closer than this to one of the set's speakers is not played through it, so a live instrument plays through every other speaker but not the ones right by it, against feedback; 0 is off) and `overDelayMS` (extra delay on the set's speakers, beyond the calculated one, to help the image). A Robin Plus group can also turn off `calculateDelays` (no delays but the over-delays) or `calculateLevels` (every speaker at `fixedLevelDB`, plus its trim in the group).

**Taps window** (Window > Taps, ⌥⌘L): one source's level and delay to every output it plays through, from every group whatever its algorithm (and the LFE), updated live as it moves; ← and → step through the sources. For checking and debugging, like TiMax's per-output level and delay faders but compact. `feral-cli taps` prints the same for every source.

A **source**: `{ "input": 1, "name": "Vox", "position": [0, 2, 1.6], "gainDB": 0, "mute": false, "width": 0, "groups": { "Main": 0, "Overheads": -6 }, "lfeDB": -10 }`. `groups` can also be a list of names (each at 0 dB); left out, the source goes to every group at 0 dB. `width` is in degrees and only affects VBAP groups.

The engine refuses aggregate devices and needs 32-bit float streams (every pro interface we use presents them). The device must be clocked from the house clock or the network; the engine follows it and logs any sample rate change as a fault.

### Testing 128 outputs on an RME MADIface XT

At 48 kHz each MADI port carries 64 channels, so 128 outputs need two of the XT's MADI ports; `feral-engine devices` shows how many channels the driver presents, and `firstOutputChannel` picks where the engine's outputs start. To play pink noise at -20 dB RMS on every output, with nothing plugged in:

```json
{
  "device": "MADIface XT",
  "bufferFrames": 64,
  "inputs": 1,
  "outputs": 128,
  "routes": [ { "inputs": 1, "outputs": "1-128" } ],
  "testSignal": "pink"
}
```

Watch the outputs on TotalMix's meters. Set `"testSignal": "off"` and reload to use a real source on the input instead (`firstInputChannel` picks which device input).

For a straight 128-channel passthrough, leave out `inputs`, `outputs` and `routes`. The log line at start says how many engine channels found a device channel, the buffer size the device accepted and the latency it reports; every 10 seconds the engine logs a warning if any buffer ran late (over 80 % of its time), Core Audio reported an overload, or a buffer was skipped, and every 5 minutes it logs a status line.

## The show file

A show is one `.feralshow` package (a folder): `show.json` holds the sources, groups, snapshots and cues; `system.json` holds the speakers and their system layer (alignment delay, EQ, trim, polarity, limiter, mute), which snapshots and cues never touch; `journal/journal.jsonl` holds every change since the last save, one line each. Every object has a stable id, which the files use to refer to each other, and a number for people, so renumbering never breaks a cue.

- **Opening**: the engine plays the show `engine.json` names (`"show"`), or `Shows/Default.feralshow` next to engine.json. If that show does not exist yet, the engine makes it from engine.json's own `speakers`, `groups` and `sources`, so a milestone 2 layout carries over by itself on the first start. After that, edit the layout in the show (or the app), not in engine.json.
- **Every change is journaled.** The app and `feral-cli` change the show only through the engine, which writes each change to the journal within 0.1 s. After a crash, launchd restarts the engine, it replays the journal and is back where it was, unsaved changes included.
- **Saving** (the app's Save button, ⌘S, or `feral-cli save`) writes `show.json` and `system.json` and empties the journal.
- **Save As** (File > Save Show As…, or `feral-cli save --as PATH`; the `saveAs` request) writes the show into a new package, renames the show after it, empties the old package's journal (its changes went into the new one) and writes the new path into engine.json's `show`. **Open** (File > Open Show…, or `feral-cli open PATH [--discard]`; the `openShow` request with `discardChanges`) reads the package first, so an unreadable one leaves the current show playing, then flushes (or with `discardChanges` empties) the current journal, writes engine.json's `show` and switches as a reload does. Paths are on the engine's Mac, so the app offers both only for a local engine.
- **Switching shows**: change `"show"` in engine.json and `./scripts/engine.sh reload`. The old show's unsaved changes stay in its journal and come back when it is opened again.

**Snapshots** store some or all sources' position, gain, mute, width, sends, LFE send, input (trim, polarity and delay), gate, EQ, compressor, distance and reverb, and some or all rooms. A new snapshot stores everything. Its **scope** is then up to you, in the snapshot's inspector: a toggle per field under **Stores** (for every source in it; "3 of 8 sources" when only some store it), **Sources** (All, None, or a tick per source group), a tick per **room**, and **Edit scope grid…**, a grid of sources by fields where each tick stores one field for one source, so the drums can recall only their gates while the vocals recall their positions. Turning anything on stores it as it is then; **Update from the sources as they are** stores everything again keeping exactly that scope. Each snapshot in the list has **Update** and **Recall** buttons; the **Safe** lock at the top of the list greys out Update everywhere (list, right-click menu and inspector) so a snapshot can't be overwritten by mistake. It is remembered on that Mac. A recall leaves alone every source, field and room it does not store. In Terminal: `feral-cli store "Act 2" --sources 1,2,G:Drums --fields position,gate --rooms 1`. Recalling one fades every stored value from where it is over the snapshot's fade time (or the cue's) with a linear, S-curve or exponential shape: positions in a straight line across the venue, levels in dB, a send that is added or removed fades from or to -60 dB, unmuting happens at the start and muting at the end. Trim and delay move smoothly and polarity flips halfway. EQ and compressor gains, thresholds and ratios move in a line and frequencies, Qs and times glide; an EQ or compressor being switched on starts flat (1:1) at the start, one being switched off flattens out and goes off at the end, and a high-pass appearing sweeps up from 20 Hz. Moving a source by hand (or from another cue) during a fade takes it out of the fade.

**Cues** are numbered like QLab's (1, 2, 2.5, 10). A cue recalls a snapshot, with its own fade time and curve if set; auto-follow runs the next cue as soon as its fade ends. GO runs the next cue after the current one.

**Timecode.** A snapshot's or a cue's inspector has a **Timecode** section: type a time (HH:MM:SS:FF) and Add, and the engine recalls the snapshot (over its own fade) or GOes the cue when timecode passes that time going forwards. It is the same list as the Motion window's timecode triggers, and the same clock: set it to follow MIDI timecode or LTC there (Tempo). The **frame rate** (24, 25, 29.97 drop frame or 30) is how times are typed and shown. **Chase** (off by default): when timecode jumps (a locate, or a jump of a second or more) the engine recalls at once, with no fade, the snapshot of the last snapshot or cue trigger before the new time, so a rehearsal can start anywhere. In Terminal: `feral-cli motion at 01:00:10:00 recall 3`, `feral-cli motion fps 30`, `feral-cli motion chase on`.

## The Feral app

```sh
./scripts/build-app.sh        # builds build/Feral.app
open build/Feral.app          # or copy it to /Applications
```

The app connects to the engine on this Mac (Feral > Settings to reach another Mac's engine) and shows its show.

- **Sidebar.** The GO panel (NOW and NEXT cue, GO with ⌘↩, Stop fades with ⌘.), then one list at a time: Cues, Snapshots (Store, Recall, right-click for more), Sources (with each one's input level and who owns its position; + or ⇧⌘N adds a source on the next free Feral input, right-click to duplicate or delete one or put it in a group; ⌘-click or ⇧-click selects several, and then right-click deletes them all, adds them to a group (or takes them out) or makes a new group with them, the Delete key deletes them after a confirmation and the Group button groups them, and the inspector sets its Feral input and its azimuth, elevation and distance). Stereo sources (Stereo button, ⌥⌘N) are a left and a right source on two free inputs, shown as one source in the list and the mixer (not as a group); its inspector picks which side's name, input and position to edit: Paired moves them together, Spacing sets the azimuth between them (0 puts them on top of each other), and unpairing lets you place each side, then pairing again moves them together from there; the plan joins each pair with a line, dashed while unpaired. Source groups (Group button, ⇧⌘G) sit above the sources: a group gain that adds to every member's (like a VCA), a mute, Move together (drag one member and the rest follow), and the group's centre as azimuth, elevation and distance, which turns, raises or spreads the whole group keeping its shape. Azimuth, elevation and distance are measured from the listener (drawn as a head on the plan): a listening point in the speakers' coordinates with a facing direction, saved with the system layer. Click it to set its position and facing; with Move speakers on, drag it. Azimuth 0 is the way the listener faces (a new listener faces the stage, up the plan), positive to the listener's left as the plan shows it. VBAP groups without a reference of their own pan around the listener too; a show saved before there was a listener starts with it at the speakers' centre, 1.2 m up or Speakers (each one's output level; Add puts a new speaker on the next free Feral output, right-click or the Delete key deletes speakers after a confirmation, and an orange warning marks a speaker in no output group, which plays nothing; the Binaural and LFE groups are always first among the output groups and cannot be deleted). The **LFE group** holds the subs, fed by each source's LFE send, with its own level and algorithm: Equal (every sub the same, the default: the subs' own trims and delays shape the array's coverage), Delay, DBAP, or Pan (left and right sub stacks, or L, C and R). Tick subs in its inspector or in a speaker's inspector. At the bottom: the audio device, OSC, MIDI and the render load.
- **Plan.** Stage at the top, audience below, speakers coloured by group (legend top left) and sources as numbered dots, lit by their level. Drag a source to move it; the engine renders it as you drag. With the Azimuth lock on (plan controls), dragging a source only turns it round the listener, keeping its distance and elevation; the height view's Elevation lock likewise swings a source up or down keeping its distance and azimuth (distance is set in the inspector). Linked group members turn or rise with it. Drag empty space to pan, pinch to zoom, and Fit to see everything again. A source QLab or tracking owns has an orange ring. "Move speakers" in the toolbar lets the plan drag speakers too.
- **Height view** to the right of the plan (hide and show it with its arrow, the toolbar's Height button or ⇧⌘E). The venue from the front (left to right as on the plan) or the side (stage left, audience right), with height going up. Drag a source up or down to set its height. The lock button keeps it to height only; open it to also move across (left and right from the front, front to back from the side). Drag the panel's left edge to make it wider or narrower. With "Move speakers" on, speakers drag too.
- **Output meters** above the plan (hide and show them with the arrow on their title, the toolbar's Meters button or ⇧⌘M). Every output a speaker uses, each with its peak level as a number, with the device channel each is on ("All channels" shows the rest). Input levels are next to the sources: in the Sources list, on the plan and in the inspector. RMS solid, peak paler, the highest peak held for 2 s, and a clip light that stays on until you click that meter (Clear clips clears them all). Click a meter to select its speaker.
- **Sends** (toolbar button, Window > Sends, ⌥⌘S). Every source's sends to every speaker group, plus the LFE send, as one grid; a stereo pair is one row and sets both sides. Click an empty cell to send at 0 dB (the LFE at -10 dB), drag a level up or down (Option for fine), double-click for 0 dB, right-click to remove it. Right-click a group's heading to send every source to it at 0 dB or remove every send to it.
- **Inspector** (right, toolbar button to hide it). A source's live input meter, name, position, gain, mute, width and sends; a speaker's output meter, groups, position and system layer; a snapshot's name, fade and curve; a cue's number, snapshot, fade and auto-follow.
- **Speaker layouts from presets** (Speakers tab, **Layout**; or `feral-cli layout add`). Adds a whole layout at once: 2.0, LCR, quad, 5.0/5.1, 7.0/7.1 (ITU-R BS.775); Dolby Atmos 5.1.2, 5.1.4, 7.1.2, 7.1.4, 7.1.6, 9.1.4, 9.1.6 (Dolby's home layout angles: surrounds ±110°, sides ±90°, rears ±140°, wides ±60°, tops ±45° and ±135° at 45° up, top middle ±90° at 65°); Auro-3D 9.1, 10.1, 11.1, 13.1; NHK 22.2 (ITU-R BS.2051 System H); and generated geometries as in SPAT's arrangement editor: a ring, dome, large dome, sphere and cube (rings typed as count@elevation, such as `12@0, 8@30, 4@60, 1@90`) and a line across the stage. The speakers go round the listener, either all at one distance or projected onto the walls and ceiling of a room you give (width, depth, ceiling height), on the first run of free Feral outputs (or from an output you pick), named L, R, C, Ltf and so on. They get an output group of their own (VBAP, Delay for a line; pick another algorithm in the sheet), and LFE channels go on the floor into the LFE group. The sheet previews every speaker's output, azimuth, elevation, distance and position before you add it. It only adds speakers; it never changes or removes the ones already there.
- **Speaker layouts from Soundvision and ArrayCalc** (Speakers tab, **Layout**, *From a file*; or `feral-cli layout import FILE.xld`). Both write the EASE loudspeaker file (.xld): in Soundvision use the EASE export, in ArrayCalc File > Export > EASE > Coordinates of all sources. Each loudspeaker in it becomes a Feral speaker with its label as the name and its model as the type, on free outputs, in a new output group (Delay by default, named after the file); subs (SUB in the label or model, or KS28/KS21/SB…) go to the LFE group. These files put the audience towards -y, so the layout is turned 180° by default to Feral's frame (audience towards +y); you can also mirror it, move it, centre it on the listener, leave speakers out, merge the boxes of an array into one speaker (cabinets of one model within a distance you give) and take the file's delays as alignment delays. Aiming angles are read but not used. Like the presets, it only adds speakers.
- **Binaural** (the first output group in the Speakers tab, which cannot be deleted; also the toolbar's Headphones button). A binaural monitor of the whole system for headphones: every speaker's feed, delayed and turned down for how much further it is from the listener than the nearest speaker, played through the ear responses (HRTF) for its direction from the listener. It has its own two outputs, Binaural L and R, the last two rows of the Patch window's Outputs tab: patch them to any card outputs and it plays. It runs 64 samples (1.3 ms) behind the speakers. The ear responses come from a built-in spherical head model (left and right are right, above and below are not) or, better, a folder of the MIT KEMAR "compact" measurements (Choose… the folder holding elev0, elev10 and so on). Each source's strip and inspector have **S** (solo: the headphones hear only the soloed sources, through their panning to the speakers, still binaural) and **PFL** (the source's input after its EQ and compressor, before its fader, straight to the headphones in stereo with no binaural render and no delay: a stereo pair's sides left and right, a mono source in the middle). PFL wins over solo; Option-click hears that source alone; Clear in the Headphones panel goes back to the whole mix. The toolbar's headphones turn yellow while anything is soloed or on PFL. Solo and PFL only change the headphones, never the speakers.
- **Control monitor** (Window > Control monitor, ⌥⌘M). Every OSC and MIDI message the engine receives, who sent it and what the engine did with it ("GO cue 3", or "nothing listens for /x; add a trigger for it"). Below it you can send test OSC (with examples) and MIDI (program change, note, CC, MSC GO) to the engine, so a console's or QLab's setup can be checked without them. The engine's OSC replies show up too.

- **Sound card.** The toolbar's sound card pop-up and the Audio menu list the audio devices on the engine's Mac, with their channel counts and sample rate. Choosing one (after a confirmation, since the audio stops for a moment) writes it into engine.json as `device` and reopens the engine on it. The engine uses one device for both inputs and outputs, so everything runs on one clock; aggregate devices are refused. In Terminal: `feral-cli device` lists them, `feral-cli device "BlackHole 64ch"` switches.
- **Mixer** (toolbar Mixer or ⇧⌘X under the plan; Window > Mixer or ⌥⌘X in its own window). A channel strip per source (fader, input meter, mute, colour tags for its groups) or, on the Groups tab, per source group (a VCA-style fader and mute). Faders run from -∞ to +10 dB with 0 dB three quarters up; drag to move, double-click for 0 dB, click a strip's name to select it. Under each strip's name: Ø inverts polarity, then trim (dB) and input delay (ms): drag a value up or down (Option for fine steps), double-click to reset; the source inspector's Input section has the same. The delay lines a source up with its sound on stage so the PA lands just after it; changes glide or crossfade like every other delay. A stereo pair is one strip with two meters. Each strip's EQ and CMP buttons light when on and open the source's EQ (high-pass, low shelf, low-mid, mid and high-mid peaks, high shelf, with its curve) and compressor (threshold, ratio, attack, release, makeup; or Multiband: two crossovers splitting low, mid and high, each band with its own threshold, ratio, attack, release, gain and reduction meter, adding back up flat when nothing compresses); an orange bar beside the meters shows the gain reduction. While the EQ or compressor is open, the source's spectrum is drawn behind the curve (grey before the EQ and compressor, teal after), with the crossovers marked in multiband. The same controls are in the source's inspector. The EQ and compressor run on the input before the renderers, so they are heard at every speaker the source reaches. A stereo pair's level, mute, EQ and compressor are always the same on both sides (change either), and both sides duck together from the louder one, even while the pair is unpaired for placing or sits in another group.
- **Patch** (Audio > Patch, ⌥⌘P, or the toolbar). A crosspoint matrix with an Inputs tab (card inputs down into Feral inputs, which sources play) and an Outputs tab (Feral outputs, which speakers are on, to card outputs). Click a crosspoint to patch it, drag across to patch several, click a patched one to unpatch it; "Patch a block…" patches a run in order. The count at the top right sets how many inputs (or outputs) Feral has, up to 256 (engine.json's `inputs` and `outputs`). A Feral channel takes one card channel; a card input can feed several Feral inputs, a card output takes one Feral output. Changes show in orange until Apply (⌘↩), which writes `inputPatch` and `outputPatch` into engine.json and reopens the audio (a short gap). Without them the engine patches in order from `firstInputChannel` and `firstOutputChannel`. In Terminal: `feral-cli patch` shows it, `feral-cli patch in 1-2 33` patches Feral inputs 1-2 from card inputs 33-34, `feral-cli patch out 5 none` unpatches output 5.
- **Engine on and off.** The Engine menu (and the top line of the sidebar's status, and the waiting screen) starts, stops and restarts the engine on this Mac, reloads engine.json, and turns **Start engine at login** on or off. The engine still runs under launchd, so it restarts after a crash whoever started it; It is off after install; a reinstall keeps the choice. Stop leaves it stopped until Start (or the next login, if that is on). Start works even when the agent was turned off with `launchctl disable` or `bootout`, and leaves the login setting as it was. In Terminal: `./scripts/engine.sh start`, `stop`, and `./scripts/engine.sh login on` or `off`.

The engine keeps playing if the app quits or crashes. From Terminal, `feral-cli meters` prints the same levels and `feral-cli monitor` the same OSC and MIDI log.

## Trying it on the rig

This plays the example show on the XT's first 26 outputs, with pink noise as the test source.

1. Update the engine (it keeps your engine.json) and back up your settings:

   ```sh
   cd Feral && git pull
   ./scripts/install-engine.sh
   cp ~/Library/Application\ Support/Feral/engine.json ~/Desktop/engine-backup.json
   ```

2. Copy the example show and its settings into place, and reload:

   ```sh
   mkdir -p ~/Library/Application\ Support/Feral/Shows
   cp -R examples/stage-test.feralshow ~/Library/Application\ Support/Feral/Shows/
   sed 's|"stage-test.feralshow"|"Shows/stage-test.feralshow"|' examples/stage-test.json > ~/Library/Application\ Support/Feral/engine.json
   ./scripts/engine.sh reload
   ./scripts/engine.sh log      # look for "show: Stage test" and "control: listening"; Ctrl-C to stop
   ```

3. From Terminal, check the engine and run the cues (watch TotalMix's meters):

   ```sh
   swift run -c release feral-cli status    # the show, current and next cue, the audio device
   swift run -c release feral-cli go        # cue 1: the test source to centre stage
   swift run -c release feral-cli go        # cue 2: walks to stage left over 6 s
   swift run -c release feral-cli go        # cue 3: into the house over 10 s, then auto-follows cue 3.5 to stage right
   swift run -c release feral-cli go        # cue 4: home over 4 s
   swift run -c release feral-cli move 1 -6 10    # put source 1 at x -6, y 10
   swift run -c release feral-cli store "My spot" --fade 3   # store it as snapshot 5
   swift run -c release feral-cli cue 5 5          # add cue 5 that recalls it
   swift run -c release feral-cli go 1 && swift run -c release feral-cli go 5
   ```

4. Open the app (`./scripts/build-app.sh && open build/Feral.app`). Drag the test source around the plan and listen; press GO; store a snapshot and recall it. The title bar says how many changes are unsaved.

5. Crash test: `./scripts/engine.sh crash`, then `feral-cli status`. The source is where you left it and the unsaved changes are still listed (the journal was replayed). The app reconnects by itself.

6. Save (⌘S in the app, or `feral-cli save`), then `swift run -c release feral-cli show info` lists what the show holds.

To go back: `cp ~/Desktop/engine-backup.json ~/Library/Application\ Support/Feral/engine.json` and `./scripts/engine.sh reload`. Your own layout from milestone 2 is in `~/Library/Application Support/Feral/Shows/Default.feralshow` (made on the first start of this version).

For milestone 2's orbiting test source, add `"testMotion": { "source": 1, "shape": "circle", "center": [0, 6, 1.6], "radius": 6, "seconds": 20 }` to engine.json; it moves the source on input 1 (not journaled) and the app shows it moving.

## Without the rig: BlackHole and Max

BlackHole (a virtual audio device) works as the engine's device: it is a single Core Audio device, not an aggregate, with 32-bit float streams. Whatever any app plays on BlackHole's output channel n comes back on its input channel n, so the engine's inputs and outputs must use different channels or the engine hears itself. `examples/blackhole.json` (for BlackHole 64ch) does this: engine inputs 1-2 are BlackHole channels 1-2, and the 26 outputs are channels 33-58.

```sh
cp ~/Library/Application\ Support/Feral/engine.json ~/Desktop/engine-backup.json
mkdir -p ~/Library/Application\ Support/Feral/Shows
cp -R examples/stage-test.feralshow ~/Library/Application\ Support/Feral/Shows/
cp examples/blackhole.json ~/Library/Application\ Support/Feral/engine.json
./scripts/engine.sh reload && ./scripts/engine.sh log   # "running on BlackHole 64ch", outputs 26 of 26 connected
```

In Max, set Audio Status to BlackHole 64ch at 48 kHz. Meter (or listen to) `adc~` inputs 33-58: those are the engine's outputs 1-26. The example has the test signal off, so the engine plays what you send it: play into `dac~` outputs 1-2, which are engine inputs 1-2 (sources 1 and 2). For a quick output check with nothing playing, set `"testSignal": "pink"` and reload. Keep Max's other outputs silent, especially 33-58, which would add into what you meter. "Feral Engine" needs microphone access to read BlackHole's inputs, as with any interface.

For the headphone monitor, open Audio > Patch, Outputs, patch the last two rows (Binaural L and R) to card outputs 59 and 60 and Apply, then listen to `adc~` 59 and 60 in Max.

`max/FeralTest.maxpat` does all of this in one patch: test sources, a plan to drag sources over OSC, source and room controls, meters for every output and the headphones. See `max/README.md` for its setup.

**Room mics through the virtual venue:** `examples/virtual-venue.json` with its own show, `examples/virtual-venue.feralshow`, is a ready-made test on BlackHole 64ch (outputs 33-58, as `max/FeralTest.maxpat` expects). The show is the 26-speaker example with a Hall room, sources 1 and 2 (played from Max `dac~` 1-2) sending to it, and four room mics on inputs 3-6 around the audience. The venue's mic gain is +4 dB: clearly longer than the Hall alone, stable, and shown as close to the safe limit in the Active Acoustics window. Mute the four room mics to compare. Feral replaces inputs 3-6 itself, so nothing needs to be sent there.

`feral-engine devices` gives the exact name and channel count. With BlackHole 16ch, the 26-output example does not fit: use `"outputs": 14`, `"firstOutputChannel": 3` and a smaller show. With 128ch you can go up to 64 in and 64 out. BlackHole runs on its own clock, which is fine for testing but is not what a show would use.

## OSC, MIDI and the trigger map

The engine reads OSC on UDP port 9200 (`oscPort`) and MIDI from every MIDI source on the Mac, plus its own virtual MIDI destination called **Feral**. Sources, snapshots and cues are addressed by the numbers the app shows.

| OSC address | Arguments | What it does |
| --- | --- | --- |
| `/feral/go` | [cue] | GO: the next cue, or that cue |
| `/feral/cue/{n}/go` | | Run cue n (`/feral/cue/12.5/go` works) |
| `/feral/stop` | | Stop every running fade |
| `/feral/snapshot/{n}/recall` | [seconds] | Recall snapshot n over its own fade time, or this one |
| `/feral/snapshot/store` | [name] | Store every source as a new snapshot |
| `/feral/save` | | Save the show |
| `/feral/source/{n}/xyz` | x y z | Move source n (metres, venue frame); also `/xy x y`, `/x`, `/y`, `/z` |
| `/feral/source/{n}/gain`, `/mute`, `/width`, `/lfe` | dB, 0 or 1, degrees, dB or "off" | Its level, mute, VBAP width and LFE send |
| `/feral/source/{n}/send/{group}` | dB | A send level; the group by number or name |
| `/feral/source/{n}/release` | | Hand the source's position back to cues |
| `/feral/source/{n}/room` | room number or name, or "off" | The room the source plays into (also `/feral/source/{n}/room/{room}`) |
| `/feral/source/{n}/reverb`, `/early` | dB; dB or "off" | Its send to the room's tail, and its early reflections |
| `/feral/room/{r}/decay`, `/level`, `/early`, `/predelay`, `/mute` | s, dB, dB, ms, 0 or 1 | A room (by number or name): mid decay, tail level, reflections level, pre-delay, mute |
| `/feral/room/{r}/lowdecay`, `/highdecay`, `/absorption`, `/size`, `/preset` | multiple, multiple, 0 to 1, W D H metres, name | Low and high decay as multiples of the mid one, the walls, the box, a preset |
| `/feral/room/{r}/size`, `/reverberance`, `/heaviness`, `/liveness`, `/presence`, `/envelopment` | 0 to 100 | How it sounds (one value for `/size`; three are the box in metres) |
| `/feral/motion/scene/{row}/play`, `/resume`, `/pause`, `/stop` | ["now"] | A motion scene (row, by number or name); "now" skips a clip's start on the beat or bar |
| `/feral/motion/clip/{track}/{row}/play`, `/resume`, `/pause`, `/stop` | ["now"] | One clip |
| `/feral/motion/track/{track}/stop`, `/pause`, `/resume` | | The clip a track plays |
| `/feral/motion/play`, `/pause`, `/resume`, `/stop` | | The motion clock (play, pause), every paused clip (resume), every clip (stop) |
| `/feral/motion/bpm`, `/speed` | BPM; multiple | The tempo, and every clip's speed |
| `/feral/motion/clip/{track}/{row}/speed`, `/length`, `/centre`, `/size`, `/rotation`, `/tilt`, `/offset`, `/spacing`, `/glide`, `/scatter`, `/fadeout` | numbers | A clip's settings while it plays (`/centre` x y z, `/size` width depth [height], metres) |
| `/feral/motion/track/{track}/mute`, `/solo` | [0 or 1] | Mute or solo a track (no value: toggle). A muted track's clips play on but move nothing; while any track is solo, only solo tracks move |
| `/feral/subscribe` | [port] ["adm"] | Send me every change, to this port (else the port the message came from), in ADM-OSC if asked |
| `/feral/unsubscribe` | [port] | |
| `/feral/ping` | anything | Answers `/feral/pong` with the same arguments |
| `/adm/obj/{n}/xyz`, `/x`, `/y`, `/z` | -1 to 1 | ADM-OSC position of source n, mapped onto the show's ADM box |
| `/adm/obj/{n}/aed`, `/azim`, `/elev`, `/dist` | degrees, degrees, 0 to 1 | ADM-OSC polar position (azimuth 0 is the front, positive to the left) |
| `/adm/obj/{n}/gain`, `/mute`, `/w` | linear, 0 or 1, 0 to 1 | Level, mute, width (1 is 180 degrees) |

Subscribers get `/feral/source/{n}/xyz`, `/gain`, `/mute`, `/width`, `/send/{group}` and `/lfe` whenever they change (from the app, a cue's fade, OSC or anything else), and `/feral/cue/current` and `/feral/cue/next` (number, name) when the cue list moves. In Feral's namespace (not ADM-OSC) they also get the speaker layout, on subscribing, whenever a speaker is added, moved or removed, and when another show opens: `/feral/speakers` (count), then `/feral/speaker/{n}` (x, y, z in metres, name, output) for every speaker by number, so a receiver starts a new list at `/feral/speakers`. A subscription lasts until `/feral/unsubscribe` or an engine restart. A message the engine cannot use is logged (once every 10 s per address) and answered with `/feral/error`; malformed packets are dropped without stopping anything.

**ADM-OSC box.** ADM-OSC positions run from -1 to 1 around the listener: x from the audience's left to their right, y from the back to the front (the stage), z from bottom to top. Feral maps that cube onto a box in the venue, by default x -10 to 10, y -2 to 20 and z 0 to 10 metres. Because Feral's x runs to stage right (the audience's left) and its y towards the audience, ADM's left lands on +x and ADM's front on the stage side. Set the box with `feral-cli admbox MINX MINY MINZ MAXX MAXY MAXZ`.

**Who moves a source.** Each source's position has one owner at a time: cues (the default, which includes the app and `feral-cli`), OSC, or later tracking. The newest one takes over. Once QLab (or any OSC) moves a source, cues and snapshots leave that source's position alone, while still setting its gain, mute and sends, so a QLab fade and a cue never fight. The source goes back to cues when you drag it in the app, move it with `feral-cli move`, press **Hand back to cues** in its inspector, run `feral-cli release N` or send `/feral/source/N/release`, or when a cue with **Take sources back from QLab or tracking** on runs. `feral-cli status` lists the sources OSC owns. Owners are not saved: after a restart every source belongs to cues.

**The trigger map** lives in the show (`show.json`, under `control`), so it travels with the production. Each trigger is a message in and an action out; in the action, `{value}` stands for the incoming number (the program number 1 to 128, the note, the CC value, the MSC cue number or the OSC message's first argument).

```sh
feral-cli trigger add program 5 go 12            # program change 5 (any channel) runs cue 12
feral-cli trigger add program any go {value}     # every program change runs the cue with its number
feral-cli trigger add note 60 recall 3 --fade 2  # note 60 recalls snapshot 3 over 2 s
feral-cli trigger add cc 20 127 stop --channel 16
feral-cli trigger add osc /digico/snapshot any go {value}   # any OSC address a console sends
feral-cli trigger list
feral-cli trigger remove 2
```

In `show.json` the same triggers read `{ "on": { "midiProgram": { "program": 5 } }, "action": { "go": { "cue": "12" } } }`; a field left out (`channel`, `program`, `value`) matches anything, and `"enabled": false` turns one off.

**DiGiCo.** Depending on the desk's software, its snapshots send MIDI program changes or OSC. Program changes need only `trigger add program any go {value}` (or one trigger per snapshot); for OSC, look in the engine's log for the line `osc: nothing listens for /...` the first time the desk fires a snapshot, and add a trigger for that address.

**MIDI Show Control.** Without a trigger of its own, MSC GO (with or without a cue number), TIMED_GO and RESUME run cues and STOP, ALL_OFF and GO_OFF stop fades. The engine answers every device id unless the show sets `"mscDeviceID"` under `control` (then that id and 127, the all-call). A trigger for an MSC command replaces the built-in action.

**QLab.** In QLab 5, add a Network patch: type OSC, destination the engine Mac's address (127.0.0.1 if QLab is on the same Mac), port 9200. Then a Network cue with the message `/feral/cue/12/go` fires cue 12, and a Network cue with `/feral/source/1/xyz` and a fade sends the position over time, so QLab moves the source smoothly (the engine follows each value it receives).

### Testing control without the rig

With the engine on BlackHole as above (`examples/blackhole.json`), everything here can be tested on the laptop. Update first:

```sh
cd Feral && git pull
./scripts/install-engine.sh
./scripts/engine.sh log      # look for "osc: listening on 0.0.0.0 UDP port 9200" and "midi: listening to ..."; Ctrl-C to stop
```

1. Watch what the engine sends, in a second Terminal window:

   ```sh
   swift run -c release feral-cli osc-watch
   ```

2. In the first window, move source 1 by OSC and listen (or meter channels 33-58 in Max):

   ```sh
   swift run -c release feral-cli osc /feral/ping
   swift run -c release feral-cli osc /feral/source/1/xyz -6 4 1.6
   swift run -c release feral-cli osc /adm/obj/1/azim -45
   swift run -c release feral-cli status          # "live: source 1 Test position from OSC (QLab)"
   swift run -c release feral-cli go 2            # cue 2 does not move source 1: OSC owns it
   swift run -c release feral-cli release 1
   swift run -c release feral-cli go 2            # now it does
   ```

3. Fire cues from MIDI, as a console's snapshots would:

   ```sh
   swift run -c release feral-cli trigger add program any go {value}
   swift run -c release feral-cli midi program 3   # runs cue 3
   swift run -c release feral-cli midi msc go 4    # MSC GO cue 4
   ```

4. From Max: `[udpsend 127.0.0.1 9200]` sends OSC (a message box `/feral/source/1/xyz $1 $2 1.6` fed by a `[pictslider]` moves the source as you drag). `[udpreceive 9300]` with `/feral/subscribe 9300` sent once shows every change. `[midiout]` set to the **Feral** destination (or the IAC bus) sends program changes and notes for the trigger map.

5. If QLab is on the laptop, the QLab steps above work as they would at a show.

The app shows who owns each source's position in its inspector, and the cue inspector has the **Take sources back from QLab or tracking** switch.

6. In the app, Window > Control monitor (⌥⌘M) shows all of the above as it arrives, and sends test OSC and MIDI of its own. In Terminal the same log is `swift run -c release feral-cli monitor`, and `swift run -c release feral-cli meters` prints every input's and output's level.

## Motion: clips that move sources

**Window > Motion** (⌥⌘T, or Motion in the toolbar) moves sources along paths, like a clip launcher. Each **track** (a column) moves a source, a few sources or a source group; each **scene** (a row) holds one clip per track, and its ▶ plays them all together. A clip is a shape (**circle**, **line**, **figure of eight**, **spiral**, **random wander**, a **drawn path**, or **follow** another source, later by a delay and mirrored if you like) with a centre, width, depth, rise (height), rotation and tilt, a length in seconds, beats or bars, a speed, a start point, a direction (forward, backward, there and back), round and round or once or a number of passes, and what happens next (stop, the next row's clip, the first, one at random, a given row). It glides onto its path from wherever its sources are, starts at once or on the next beat or bar, and with several sources spreads them along the path (with **scatter** to move each off it its own way) or keeps their shape. The plan under the grid draws every playing clip's path; the selected clip has handles to move (dot), size (square) and turn (ring) it, a drawn path is drawn there with the mouse, and a double-click on a path plays or stops its clip.

More shapes: **triangle** and **square** (round their corners), **wave** (a sine, triangle, saw or square wave across the clip's width, a number of waves long) and **swarm** (each source strays round a centre that wanders in the box; *spread* is how far, *jitter* how much faster). **Easing** slows the start, the end or both of each pass. **Fade in** is the glide onto the path; **fade out** glides the sources back to where they were before the clip when it stops (a second stop, or stop *now*, ends it at once). Each track has **M** (mute: its clips play on but move nothing; unmuted, the sources glide back onto the path) and **S** (solo: only solo tracks move). Each scene has play, pause and stop. **Copy** a clip from its menu and **paste** it in an empty cell, or drag a clip to another cell to move it (hold ⌥ to copy). With more than six tracks or rows a small map of the grid shows in the corner; click it to go there.

The **engine** plays the clips, 50 times a second, so moves go on if the app quits. A playing clip owns its sources' positions (they show "motion" as their owner): snapshots and cues leave those positions alone, QLab or a drag in the app takes a source back (the clip lets go of it), and a cue with **Take sources back** stops the clips on its sources. A stopped clip hands its sources back to cues where they are.

**Tempo and timecode.** On top: Play and Pause for the motion clock, Stop for every clip, the BPM, beats in a bar and a speed for every clip, and what the clock follows: **Internal**, **MIDI timecode** (from any MIDI input the engine reads, including the Feral destination) or **LTC** on one of Feral's inputs. On timecode the clips follow the timecode: they hold when it stops and jump with it when it jumps, so a clip is in the same place at the same timecode every night. **Timecode triggers** (the inspector with nothing selected) play or stop a scene, GO a cue, recall a snapshot or stop every clip when the clock passes a time going forwards.

**Cues and consoles.** A cue's inspector has a Motion section: scenes it plays, stops, pauses or resumes as it runs (after its snapshot starts). The trigger map's action can be motion too, so a console snapshot can play a scene: `feral-cli trigger add program any motion play scene {value}`.

### Trying motion from Terminal

With the engine running and two sources in the show:

```sh
swift run -c release feral-cli motion add circle 1 seconds=8 size=8,8      # track 1, row 1: source 1 round a circle
swift run -c release feral-cli motion add line 2 track=2 row=1 size=10 start=bar   # track 2: source 2 to and fro, on the bar
swift run -c release feral-cli motion scene 1 Intro
swift run -c release feral-cli motion play scene 1      # both play (track 2 on the next bar)
swift run -c release feral-cli motion                   # what plays, the clock, the tempo
swift run -c release feral-cli motion bpm 90
swift run -c release feral-cli motion stop              # every clip stops; the sources stay where they are
```

The newer shapes and settings:

```sh
swift run -c release feral-cli motion add waveshaper 1 track=1 row=2 size=12,3 wave=triangle cycles=3 ease=easeInOut fadeout=2
swift run -c release feral-cli motion play scene 2
swift run -c release feral-cli motion stop              # the wave glides source 1 home over 2 s
swift run -c release feral-cli motion add swarm 1 2 track=3 row=3 size=10,8 spread=0.4 jitter=4
swift run -c release feral-cli motion play scene 3      # both sources flock
swift run -c release feral-cli motion mute 3            # the swarm plays on, moving nothing; again to unmute
swift run -c release feral-cli motion copy 1 2 to 3 4   # copy track 1 row 2 to track 3 row 4 (move: the same, moving it)
swift run -c release feral-cli motion stop
```

MIDI timecode, as a show controller would send it:

```sh
swift run -c release feral-cli motion sync mtc
swift run -c release feral-cli motion at 01:00:05:00 play scene 1
swift run -c release feral-cli midi mtc 01:00:00:00 --seconds 20       # scene 1 starts 5 s in; Ctrl-C stops the timecode
```

LTC: write a test file, play it into a Feral input (in Max, `sfplay~` into a BlackHole channel Feral reads), and point the clock at that input:

```sh
swift run -c release feral-cli ltc-wav ~/Desktop/ltc.wav --start 01:00:00:00 --seconds 60
swift run -c release feral-cli motion sync ltc 8         # LTC on Feral input 8
```

Back to the internal clock with `feral-cli motion sync internal`.

## Checking the renderers offline: feral-cli

`feral-cli` renders through the same core the engine plays live, faster than real time.

```sh
swift run -c release feral-cli check                                    # the known-answer checks
swift run -c release feral-cli bench                                    # the core's CPU at 128 x 128, with and without reverb
swift run -c release feral-cli taps --config examples/stage-test.json   # every source's gain and delay per speaker
swift run -c release feral-cli impulse --config examples/stage-test.json --source 1
swift run -c release feral-cli render --config examples/stage-test.json --seconds 20 ~/Desktop/stage.wav
swift run -c release feral-cli show info --config examples/stage-test.json
swift run -c release feral-cli show import ~/Desktop/Mine.feralshow --config my-old-engine.json   # a milestone 2 layout as a show
```

`check` plays generated signals through the core and compares the results with values worked out by hand from the design's formulas: arrival times and levels from the Delay renderer, the fractional delay's interpolation, the glide's rate, the crossfade's shape, gain ramps, the group crossfade, VBAP in 2D, 3D and an open dome, VBAP width, DBAP, and each part of the output processing. `impulse` gives each output's arrival (its loudest sample) and level (the energy of what it received, so it includes the speaker's trim and EQ). `taps` and `impulse` take the installed `engine.json` and its show when `--config` is left out (`--show PATH` picks another show), so you can check a layout before reloading the engine. `render` writes a 32-bit float WAV with one channel per output; give it an input WAV (one channel per engine input) before the output file, or leave it out to render the config's test signal.

## Not yet

Milestone 4 does not have show mode, tracking, the iPad remote, render worker threads or the backup engine; they follow the milestones in the design. OSC is UDP only (no OSC over TCP yet), the trigger map is edited with `feral-cli` or in `show.json` (not yet in the app), and the engine does not yet reply to QLab's own OSC to show the live cue (subscribers get `/feral/cue/current` instead). The app now has meters and a control monitor; editing the trigger map in the app is still to come. From the design's milestone 3 list, importing the system layer from Measure's alignment results, a 3D view, editing EQ and limiters in the app, adding and removing speakers, groups and sources in the app, and New is still to do (Open and Save As are in the File menu): speakers, groups and sources can be added by editing the show's JSON (or importing an engine.json layout), and EQ and limiters in `system.json`. The app's control link stays JSON over TCP on port 9100; OSC drives the same engine actions. The show's content hash for the backup engine comes with the backup engine (milestone 6). Delay rendering runs on the one audio thread: 128 sources each through 32 delayed speakers, with full processing on 128 outputs, took about 0.5 ms of a 64-frame buffer's 1.33 ms on GitHub's Apple-silicon CI runner (the timing test in `swift test -c release` prints it for your Mac); a Delay group feeding all 128 speakers from all 128 sources is the case the design's render workers are for.
