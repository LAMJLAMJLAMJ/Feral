# What's changed

Newest first. Each line names the feature and the manual page that covers it.

## 2027-01

- **Multichannel sources** (PR #28): beds from LCR to 22.2 and ambisonic stems up to 3rd order, each as one source, with a dual-band ambisonic decoder (tunable crossover) and a direct decoder for spheres. [Speakers](07-speakers.md#ambisonics), The Max test patch can now feed any Feral input from 1 to 32. [Sources](05-sources.md#multichannel-sources), [Testing](15-testing.md)
- **Reset Everything** (PR #26): File > Reset Everything… empties the show (optionally keeping the speakers) and clears the patch. [The main window](04-main-window.md#reset-everything)
- **Active acoustics, stage 3** (PR #25): mic buses, Cluster and speaker trims in rooms, the Calibration and Design tabs, `feral-cli calibrate` and `design`. [Active acoustics](14-active-acoustics.md), [Reverb rooms](09-reverb.md)
- **Active acoustics, stage 2** (PR #22): the Active Acoustics window with the loop monitor and the Early Matrix, the room inspector's Late section, Master and Reverb faders, and the new app icon. [Active acoustics](14-active-acoustics.md), [Reverb rooms](09-reverb.md), [The main window](04-main-window.md#mixer)
- **Motion additions** (PR #23): triangle, square, wave and swarm shapes, easing, fade out, scatter, track mute and solo, row pause, copy, paste and drag clips, double-click a path, grid map. Also the sidebar lists' new header layout. [Motion](12-motion.md), [The main window](04-main-window.md#sidebar)
- The manual itself (this folder).

## 2026-12

- **Active acoustics, stage 1** (PR #19): room mics and the virtual venue. [Active acoustics](14-active-acoustics.md)
- **Robin Plus, speaker sets and the Taps window** (PR #21): TiMax mode. [TiMax mode](08-robin-plus.md)
- **Layout import from Soundvision and ArrayCalc**, and deleting a group with its speakers (PR #20). [Speakers](07-speakers.md#importing-from-soundvision-or-arraycalc)
- **Max patch draws Feral's speakers** (PR #18). [Testing](15-testing.md)
- **Engine start at login is off by default** (PR #17). [Installing](02-install.md#starting-and-stopping-the-engine)
- **Gate and expander, snapshot scope, timecode triggers and chase** (PR #16). [Input processing](06-processing.md#gate-and-expander), [Snapshots](11-snapshots-cues.md)
- **Speaker layout presets** (PR #15). [Speakers](07-speakers.md#adding-a-layout-from-a-preset)
- **Reverb glide** (PR #14), **Motion window** (PR #13), **rooms in snapshots** (PR #12). [Motion](12-motion.md), [Reverb](09-reverb.md)
- **Reverb follows distance** (PR #11). [Reverb](09-reverb.md#distance)
- **Editing several sources or speakers at once** (PR #10). [Sources](05-sources.md#editing-several-at-once)
- **Reverb rooms** and the **Max test patch** (PRs #6 to #9). [Reverb](09-reverb.md)

## 2026-11

- **The UI round** (PR #5): meters, Control monitor, Patch window, height view, sources and stereo pairs, source groups, the listener, mixer, input processing, EQ and compressor, snapshot fields, Sends window, output group editing, KNN and SPCAP, 2D, distance modelling, spread, snap to speaker, render threads, binaural headphones, solo and PFL, the LFE group.

## 2026-10

- **Control** (PR #4): OSC, ADM-OSC, MIDI, the trigger map, position owners. [External control](13-control.md)
- **Show file and Mac app** (PR #3): shows, snapshots, cues, journal. [Snapshots and cues](11-snapshots-cues.md)
- **Renderers** (PR #2): Delay, VBAP, DBAP, per-speaker processing.
- **Engine** (PR #1).
