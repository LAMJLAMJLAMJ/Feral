# Active acoustics: room mics

Active acoustics makes a room sound bigger or more reverberant with microphones hanging in the room feeding a reverb on the speakers, as in an Ambiance, Constellation or AFC system. Feral has room mics with a late path (the reverb) and an early path (the Early Matrix), an estimate of the loop's stability, and a simulated venue to try it all without a hall. Measuring the real speaker-to-mic paths comes in a later stage.

## Making a source a room mic

In the source's inspector, **Input** section, tick **Room mic (active acoustics)**.

A room mic never goes through the panning algorithms. It plays in two ways:

- **Late**: into its room's tail, at its **Reverb send** (pick the room in the source's **Reverb** section, as for any source), with no reflections and no distance modelling. Each mic gets a line of its own in the room (up to 16), and a room fed by room mics passes every frequency at the same power, so it adds decay without colouring the loop. Ordinary sources still feed that room as usual.
- **Early**: through the **Early Matrix** (below), straight to chosen speakers, with no reverb.

Its EQ, trim, delay and compressor still apply, and its position is where the mic hangs.

### Mic buses

A room mic's inspector has **Mic buses**, which split it in two, as Ambiance does:

- **Early**: feeds the mic's Early Matrix.
- **Late**: feeds its room's tail.

Each bus has its own **Gain** and up to 4 flattening EQ bands. Shared by both, and set by the calibration: up to 8 feedback EQ bands, 4 signature bands and the **Mic gain**. While the calibration is locked, the buses can't be changed.

**Role** marks the mic as **Room** (in the hall, away from the performers) or **Stage** (near them, for the early sound). The design checks treat them differently. Both sends can't go above engine.json's `roomMicMaxSendDB` (0 dB by default). A room mic's inspector has a link that opens the Active Acoustics window.

## The Active Acoustics window

**Window > Active Acoustics (room mics, Early Matrix, loop)** (⌥⌘A). Four tabs: Mics and loop, Early Matrix, Calibration and Design.

![The Active Acoustics window: the loop status "Likely to feed back" with its values above the tabs, and the Mics and loop tab listing four room mics](images/07-active-acoustics.png)

### The loop status (always at the top)

Above the tabs: the status, with **Room mics**, **Channels**, **Speakers fed**, **Power gain** (how much louder the room gets), **Loop gain**, the **50 % limit**, the **Safe limit** and the **Margin** (how far the gain can go up before the safe limit; red when it is below). The top right says where the loop values come from (for now, the virtual venue). The status is one of:
  - **Stable, with margin** (3 dB or more under the safe limit)
  - **Close to the safe limit**
  - **Over the safe limit: may ring**
  - **Likely to feed back**
  - **Room mics feed nothing yet**
  - **Loop gain unknown** (no venue to work it out from)
Below them, warnings with what to do (such as "Bring the sends or the Early Matrix down"), and a line per room (its mics, decay and the venue's own decay; a warning comes when the room's decay is more than twice the venue's, as a double slope can then be heard).

### Mics and loop

One row per room mic: **In** (its Feral input), **Mic**, live **Level**, **Room**, **Line**, **Send**, **Early** (its Early Matrix crosspoints), **Nearest** speaker and **Loop** (its own loop gain).

For now the loop is worked out from the virtual venue. It errs on the safe side: in the example show it says "Likely to feed back" 2 to 3 dB before the simulation really does. The engine log also gets a line each time the status or margin changes.

### Early Matrix

A grid of room mics by speakers. Each crosspoint is a **Gain**, a **Delay** (up to 500 ms) and a **Mute**; the view picker shows **Connection**, **Gain**, **Delay** or **Mute**.

- **Fill from geometry**: for every room mic, picks the nearest speakers beyond a **Min distance** (4 m), makes farther ones quieter by the **Shading** (6 dB per doubling of distance; 0 makes them all equal), so together they add up to the **Level** (-6 dB over 8 speakers by default), and delays each so its sound reaches every audience seat (or the listener) at least the **Pre-delay** (15 ms) after the mic's own direct sound. It replaces each mic's crosspoints; edit any of them by hand afterwards.
- **Clear all** removes every crosspoint.
- **Global mute** silences the whole matrix.

The early and late paths share one stability budget, so watch the Loop status when you change either.

### Calibration

The **Calibration** tab tunes the system through the real speakers and mics, following L-Acoustics' Ambiance calibration process. Set the **Sweep** level (start low, around -30 dB, and raise it until every mic sits well above the room's noise) and **Length** (each doubling lifts the measurement about 3 dB out of the noise). Pick a step to see what it does and what it found, then **Run** it.

1. **Preset**: the mic rooms at 0 dB, a 15 ms onset, the Cluster at -6 dB, filters off. The mics start at -12 dB so nothing feeds back yet.
2. **Room**: a sweep from the stage speaker, recorded on the room mics. Measures the room's own RT and its direct-to-reverberant ratio. The RT sets the rooms' decay and the design checks.
3. **Transfer**: each speaker in turn, recorded on every mic. Mutes Early crosspoints where the mic is too close to that speaker (it always keeps a mic's two least coupled ones).
4. **Flatten Early** and 5. **Flatten Late**: a gain and 4 EQ bands per bus, so every mic sits within 3 dB and near the target curve (flat to 500 Hz, then -2 dB per octave).
6. **Balance**: sets the Cluster 6 dB under the Late level.
7. **Feedback EQ**: measures the whole loop with both buses on, adds up to 8 EQ bands where it would ring, and sets the mic gain 3 dB under instability.
8. **Verify**: measures the loop again and reports the margin.
9. **Lock**: locks the calibration. **Unlock** lets the steps and the buses change again.

- **Run all** runs Preset to Verify in order and stops at the first step that fails. Locking stays your call.
- **Apply** off: a step measures and reports without changing the show.
- **Listen to** (**Play 5 s**): pink noise into one mic's Late bus with the others muted, so you can check each mic's reverb sounds the same.
- **Clear all…** starts again from nothing: the calibration, the mics' buses, muted crosspoints and reports go; the rooms keep their settings.

Each report (lines, tables, curves) stays in the window and goes to the engine log. On the virtual venue, Run all ends with the loop 3 dB under instability.

### Design

The **Design** tab checks the layout against the Ambiance design guide, with nothing measured. It works out the room's critical distance (from the mic rooms' size and the RT from the Room step, or 1 s until that has run) and checks:

- room mics far enough apart, and from the speakers they feed;
- room mics far enough from the scene speakers and the audience;
- stage mics near a performer, 1.5 m apart, and clear of the scene speakers;
- each reverb speaker no further from its neighbour than from the nearest seat;
- the overheads trimmed about 2 dB over the surrounds;
- the reverb's level spread over the audience (aim under 3 dB, at most 5).

## Why it needs care

The speakers' sound reaches the mics again, so the loop (mics, room and Early Matrix, speakers, room, mics) regenerates: more mic gain gives a longer, louder decay, until it **feeds back**. Keep listening levels low while you try it.

## The virtual venue (trying it without a hall)

engine.json's `"virtualVenue"` simulates the room around the mics. Each room mic's input is replaced by what a mic at its position would pick up: every speaker (by its distance, a buffer late), every other source as a performer would be heard unamplified, and the bare venue's own reverb.

| Key | Default | Meaning |
| --- | --- | --- |
| `on` | true | `false` plays the card's own inputs again |
| `micGainDB` | 0 | The simulated mics' preamp gain |
| `decayS` | 1.2 | The bare venue's decay |
| `reverbDB` | -18 | The bare venue's reverb level, re 1 m |

A simulated mic clips at +12 dBFS, so feedback stays loud but finite.

### Ready-made test

`examples/virtual-venue.json` and `examples/virtual-venue.feralshow`: the 26-speaker example with a Hall room, sources 1 and 2 (from Max `dac~` 1-2) sending to it, and four room mics on inputs 3-6 around the audience, with a mic gain of +4 dB: longer than the Hall alone, stable, and shown as close to the safe limit. Mute the four room mics to compare. The Active Acoustics window says ok up to about 0 dB, close at +2 to +4, over at +6 and likely to feed back from +8; the simulation itself feeds back at about +9.

```sh
cd ~/Documents/GitHub/Feral
cp ~/Library/Application\ Support/Feral/engine.json ~/Desktop/engine-backup.json
mkdir -p ~/Library/Application\ Support/Feral/Shows
cp -R examples/virtual-venue.feralshow ~/Library/Application\ Support/Feral/Shows/
cp examples/virtual-venue.json ~/Library/Application\ Support/Feral/engine.json
./scripts/engine.sh reload
```

To go back: `cp ~/Desktop/engine-backup.json ~/Library/Application\ Support/Feral/engine.json` and `./scripts/engine.sh reload`.
