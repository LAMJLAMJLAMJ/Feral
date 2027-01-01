# Active acoustics: room mics

Active acoustics makes a room sound bigger or more reverberant with microphones hanging in the room feeding a reverb on the speakers, as in an Ambiance, Constellation or AFC system. Feral has room mics with a late path (the reverb) and an early path (the Early Matrix), an estimate of the loop's stability, and a simulated venue to try it all without a hall. Measuring the real speaker-to-mic paths comes in a later stage.

## Making a source a room mic

In the source's inspector, **Input** section, tick **Room mic (active acoustics)**.

A room mic never goes through the panning algorithms. It plays in two ways:

- **Late**: into its room's tail, at its **Reverb send** (pick the room in the source's **Reverb** section, as for any source), with no reflections and no distance modelling. Each mic gets a line of its own in the room (up to 16), and a room fed by room mics passes every frequency at the same power, so it adds decay without colouring the loop. Ordinary sources still feed that room as usual.
- **Early**: through the **Early Matrix** (below), straight to chosen speakers, with no reverb.

Its EQ, trim, delay and compressor still apply, and its position is where the mic hangs. Both sends can't go above engine.json's `roomMicMaxSendDB` (0 dB by default). A room mic's inspector has a link that opens the Active Acoustics window.

## The Active Acoustics window

**Window > Active Acoustics (room mics, Early Matrix, loop)** (⌥⌘A). Two tabs.

### Mics and loop

- **Loop**: the status, with the **Loop gain**, the **Safe limit**, the **Margin** (how far the gain can go up before the safe limit) and the **Power gain** (how much louder the room gets). The status is one of:
  - **Stable, with margin** (3 dB or more under the safe limit)
  - **Close to the safe limit**
  - **Over the safe limit: may ring**
  - **Likely to feed back**
  - **Room mics feed nothing yet**
  - **Loop gain unknown** (no venue to work it out from)
- Notes, such as a warning when the room's decay is more than twice the venue's own (a double slope can then be heard).
- Each room, and one row per **room mic**: its live input level, **Room**, **Line**, **Send**, Early Matrix crosspoints, **Nearest** speaker and its own loop gain.

For now the loop is worked out from the virtual venue. It errs on the safe side: in the example show it says "Likely to feed back" 2 to 3 dB before the simulation really does. The engine log also gets a line each time the status or margin changes.

### Early Matrix

A grid of room mics by speakers. Each crosspoint is a **Gain**, a **Delay** (up to 500 ms) and a **Mute**; the view picker shows **Connection**, **Gain**, **Delay** or **Mute**.

- **Fill from geometry**: for every room mic, picks the nearest speakers beyond a **Min distance** (4 m), makes farther ones quieter by the **Shading** (6 dB per doubling of distance; 0 makes them all equal), so together they add up to the **Level** (-6 dB over 8 speakers by default), and delays each so its sound reaches every audience seat (or the listener) at least the **Pre-delay** (15 ms) after the mic's own direct sound. It replaces each mic's crosspoints; edit any of them by hand afterwards.
- **Clear all** removes every crosspoint.
- **Global mute** silences the whole matrix.

The early and late paths share one stability budget, so watch the Loop status when you change either.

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

`examples/virtual-venue.json` and `examples/virtual-venue.feralshow`: the 26-speaker example with a Hall room, sources 1 and 2 (from Max `dac~` 1-2) sending to it, and four room mics on inputs 3-6 around the audience, with a mic gain of +10 dB: longer than the Hall alone, stable, and shown as close to the safe limit. Mute the four room mics to compare. The Active Acoustics window says ok up to about +8 dB, close at +10, over at +12 and likely to feed back from +14; the simulation itself feeds back at about +16.

```sh
cd ~/Documents/GitHub/Feral
cp ~/Library/Application\ Support/Feral/engine.json ~/Desktop/engine-backup.json
mkdir -p ~/Library/Application\ Support/Feral/Shows
cp -R examples/virtual-venue.feralshow ~/Library/Application\ Support/Feral/Shows/
cp examples/virtual-venue.json ~/Library/Application\ Support/Feral/engine.json
./scripts/engine.sh reload
```

To go back: `cp ~/Desktop/engine-backup.json ~/Library/Application\ Support/Feral/engine.json` and `./scripts/engine.sh reload`.
