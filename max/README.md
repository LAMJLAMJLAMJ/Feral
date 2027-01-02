# Feral test patch for Max

`FeralTest.maxpat` tests Feral without the rig, with BlackHole 64ch and `examples/blackhole.json`
(engine inputs on BlackHole 1-2, the 26 outputs on 33-58, the binaural monitor on 59-60).
`feral-plan.js` is its plan view and must stay next to it. `make-patch.py` writes the patch
(`python3 max/make-patch.py`); change the script rather than the patch.

## What it has

1. **Test sources**: pink noise, sine, clicks or a sound file, with level and meter, into Feral's
   inputs, each with a **to Feral input** box (1 to 32, default 1 and 2) picking which Feral
   input it feeds, so any channel of a multichannel source can be tested.
2. **Plan**: the speakers and sources as in the app. The speakers come from Feral itself and
   update when you add, move or remove speakers or apply a layout preset. Drag a source (or click to put the picked one
   there) and it sends `/feral/source/{n}/xyz`; height, an orbit (radius, seconds a turn) and
   resend. It subscribes to the engine (port 9300), so sources that cues or the app move, move here
   too, and the status line shows the current cue. GO, stop, ping. Without the engine running, drop a
   `.feralshow` on the box to draw its speakers.
3. **Sources**: gain, mute, room 1 / 2 / off, reverb send, early reflections, release.
4. **Outputs**: meters for the 26 outputs and Binaural L and R, and headphones that hear the
   binaural monitor or any one output.
5. **Rooms**: decay, tail and early levels, pre-delay, absorption, mute and the six presets, for
   rooms 1 and 2.

## Set up (once)

Max needs BlackHole (for Feral) and your headphones at the same time, so it plays through an
aggregate device. Feral itself stays on BlackHole 64ch.

1. Open **Audio MIDI Setup**, click **+** at the bottom left, **Create Aggregate Device**, and name
   it `Feral Max`.
2. Tick **BlackHole 64ch** first, then your headphones (External Headphones, or MacBook Pro
   Speakers). BlackHole must be first so its channels stay 1-64; the headphones become 65 and 66.
3. Set **Clock Source** to BlackHole 64ch and tick **Drift Correction** on the headphones' row.
   Set the sample rate to 48 kHz.
4. In Max, **Options > Audio Status**: Input Device and Output Device `Feral Max`, 48000 Hz,
   Input Channels at least 64 and Output Channels at least 66.
5. In Feral, **Audio > Patch > Outputs**: patch the last two rows, Binaural L and R, to card outputs
   59 and 60 and Apply.
6. In Feral's sidebar > **Rooms**, add a room (and a second one for room 2).

## Each time

```sh
cd ~/path/to/Feral            # your Feral folder
open max/FeralTest.maxpat
```

Click the speaker (Audio on), pick **pink noise** for test source 1 and drag source 1 on the plan: the
meters follow it. If your headphones are not 65 and 66, change **headphones on**.
