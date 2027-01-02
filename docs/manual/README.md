# Feral manual

Feral is our in-house spatial audio engine for immersive live sound, on macOS. This manual is for the person running it: setting up a system, building a show and playing it. The repository's main [README](../../README.md) is the technical reference (every engine.json key, the maths behind each algorithm); this manual says how to use it.

The manual describes what is on `main`. When a feature is added or changed, its page here changes in the same pull request, and [What's changed](changes.md) gets a line.

## Contents

1. [How Feral fits together](01-overview.md): the engine, the app, the show file, and the words used in this manual
   - [Signal flow](18-signal-flow.md): diagrams of the whole path, the reverb and active acoustics
2. [Installing and updating](02-install.md): build, install, update, start and stop the engine
3. [The sound card and the patch](03-audio-setup.md): choosing the device, patching inputs and outputs, engine.json basics
4. [The main window](04-main-window.md): sidebar, plan, height view, meters, inspector, mixer, sends
5. [Sources](05-sources.md): adding, placing, stereo pairs, source groups, the listener, multi-edit
6. [Input processing](06-processing.md): trim, polarity, delay, gate, EQ, compressor, distance, spread
7. [Speakers and output groups](07-speakers.md): speakers, the system layer, output groups and their algorithms, LFE, layouts and imports
8. [TiMax mode: Robin Plus](08-robin-plus.md): audience areas, speaker sets, the Taps window
9. [Reverb rooms](09-reverb.md): rooms, early reflections, the tail, "how it sounds"
10. [Headphones: binaural, solo and PFL](10-headphones.md)
11. [Snapshots, cues and timecode](11-snapshots-cues.md)
12. [Motion](12-motion.md): clips that move sources, tempo and timecode
13. [External control: OSC, QLab, MIDI and consoles](13-control.md)
14. [Active acoustics: room mics](14-active-acoustics.md): room mics, the Early Matrix, the loop monitor, calibration and design checks
15. [Testing without the rig: BlackHole and Max](15-testing.md)
16. [Terminal commands](16-terminal.md): `engine.sh` and `feral-cli`
17. [Troubleshooting](17-troubleshooting.md)
18. [What's changed](changes.md)

## Conventions

- Menus are written **Menu > Item**, with the shortcut after it: **Window > Sends** (⌥⌘S).
- The right-hand pane of the main window is always called the **inspector**.
- Terminal commands assume you are in the Feral folder: `cd ~/Documents/GitHub/Feral` first.
- Positions are in metres: **x** to stage right, **y** towards the audience, **z** up, with the origin at stage centre on the stage floor. The plan draws the stage at the top and the audience below it.
