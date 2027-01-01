# Active acoustics: room mics

Active acoustics makes a room sound bigger or more reverberant with microphones hanging in the room feeding a reverb on the speakers, as in an Ambiance, Constellation or AFC system. This is the first stage: room mics and a simulated venue to try them in. Measuring the loop and tuning it come next.

## Making a source a room mic

In the source's inspector, **Input** section, tick **Room mic (active acoustics)**.

- A room mic is **never played on the speakers**. It only feeds its room's tail, at its **Reverb send**, with no early reflections and no distance modelling.
- Its EQ, trim, delay and compressor still apply.
- Its position is where the mic hangs.
- Its send can't go above engine.json's `roomMicMaxSendDB` (0 dB by default). That cap doesn't know the real loop gain, because the mic's trim and gain still count.

Pick the room in the source's **Reverb** section as for any source ([Reverb rooms](09-reverb.md)).

## Why it needs care

The speakers' sound reaches the mics again, so the loop (mics, room, speakers, room, mics) regenerates: more mic gain gives a longer, louder decay, until it **feeds back**. Keep listening levels low while you try it.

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

`examples/virtual-venue.json` and `examples/virtual-venue.feralshow`: the 26-speaker example with a Hall room, sources 1 and 2 (from Max `dac~` 1-2) sending to it, and four room mics on inputs 3-6 around the audience, with a mic gain of +4 dB (longer than the Hall alone, and stable). Mute the four room mics to compare. About +6 dB rings for many seconds and about +8 dB feeds back.

```sh
cd ~/Documents/GitHub/Feral
cp ~/Library/Application\ Support/Feral/engine.json ~/Desktop/engine-backup.json
mkdir -p ~/Library/Application\ Support/Feral/Shows
cp -R examples/virtual-venue.feralshow ~/Library/Application\ Support/Feral/Shows/
cp examples/virtual-venue.json ~/Library/Application\ Support/Feral/engine.json
./scripts/engine.sh reload
```

To go back: `cp ~/Desktop/engine-backup.json ~/Library/Application\ Support/Feral/engine.json` and `./scripts/engine.sh reload`.
