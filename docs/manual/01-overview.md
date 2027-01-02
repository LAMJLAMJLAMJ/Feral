# How Feral fits together

## Three parts

- **The engine** (`feral-engine`, inside `FeralEngine.app`) does all the audio. It runs in the background under macOS's launchd, opens one sound card, and renders up to 128 sources to up to 128 speakers. If it crashes, launchd restarts it within about a second, and it comes back exactly where it was. It keeps playing whether or not the app is open.
- **The Feral app** is the control surface: the plan, the cue list, the mixer and every editor. It talks to the engine over the network (this Mac by default). Quitting or crashing the app never stops the sound.
- **The show file** (a `.feralshow` package) holds the production: sources, speakers, groups, rooms, snapshots, cues, motion and the trigger map. Every change is written to the show's journal within a tenth of a second, so nothing is lost in a crash, even before you save.

Besides the app, you can drive the engine from **Terminal** (`feral-cli`), from **QLab or a console** over OSC and MIDI, and from **timecode**.

## Words used in this manual

| Word | Meaning |
| --- | --- |
| **Source** | One input signal with a position in the room: a vocal mic, a playback stem, a room mic. A stereo source is a linked pair of two sources. |
| **Source group** | A set of sources with a VCA-style fader and mute, which can also move together. |
| **Speaker** | One Feral output with a position, and its own alignment delay, EQ, trim, polarity, limiter and mute (the **system layer**). |
| **Output group** | A set of speakers and the algorithm that pans sources over them: Delay, Robin Plus, VBAP, DBAP, KNN, SPCAP or Pan. A source sends to output groups at a level. |
| **LFE group** | The subs, fed by each source's LFE send. |
| **Binaural group** | The headphone monitor of the whole system. |
| **Listener** | A listening point with a facing direction. Azimuth, elevation and distance are measured from it. |
| **Room** | A reverb: early reflections per source and a shared late tail. Up to four per show. |
| **Snapshot** | A stored state of some or all sources (and rooms), recalled with a fade. |
| **Cue** | A numbered step (1, 2, 2.5…) that recalls a snapshot and can play motion. GO runs the next cue. |
| **Clip, track, scene** | The Motion window's parts: a clip is a movement, a track is the sources it moves, a scene is a row of clips played together. |
| **Owner** | Who controls a source's position right now: cues (which includes the app), OSC (QLab), or motion. |
| **Room mic** | A source that feeds a room's reverb only, for active acoustics. |

## The signal path

The [Signal flow](18-signal-flow.md) page has this as diagrams, with the reverb and room mics.

For each source, in order: the card input, the **Patch**, then trim, polarity and input delay, the **gate**, **EQ** and **compressor**, the fader and mute, then the sends to output groups (each group's algorithm works out a level, and for Delay and Robin Plus a delay, per speaker), the LFE send and the reverb send. Each speaker then adds its system layer (alignment delay, EQ, trim, polarity, limiter, mute) and goes out through the **Patch** to a card output.

## Where things are kept

| What | Where |
| --- | --- |
| Engine settings | `~/Library/Application Support/Feral/engine.json` |
| Shows | `~/Library/Application Support/Feral/Shows/` (the default is `Default.feralshow`) |
| Engine log | `~/Library/Logs/Feral/feral-engine.log` |
| HRTF set for the headphones | `~/Library/Application Support/Feral/HRTF` |
