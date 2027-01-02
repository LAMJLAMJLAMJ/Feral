# Testing without the rig: BlackHole and Max

## BlackHole as the sound card

BlackHole 64ch (a virtual audio device) works as Feral's sound card. Whatever plays on its output channel n comes back on its input channel n, so Feral's inputs and outputs must use different channels. `examples/blackhole.json` does this: Feral inputs 1-2 are BlackHole 1-2, the 26 outputs are 33-58, and the headphones can go on 59-60.

```sh
cd ~/Documents/GitHub/Feral
cp ~/Library/Application\ Support/Feral/engine.json ~/Desktop/engine-backup.json
mkdir -p ~/Library/Application\ Support/Feral/Shows
cp -R examples/stage-test.feralshow ~/Library/Application\ Support/Feral/Shows/
cp examples/blackhole.json ~/Library/Application\ Support/Feral/engine.json
./scripts/engine.sh reload && ./scripts/engine.sh log
```

The log should say "running on BlackHole 64ch" and "outputs 26 of 26 connected". Press Ctrl-C to stop watching the log.

For the headphones: **Audio > Patch**, **Outputs**, patch Binaural L and R to card outputs 59 and 60, **Apply**.

## The Max test patch

`max/FeralTest.maxpat` has two test sources (pink noise, sine, clicks or a file), each into the Feral input its **to Feral input** box picks (1 to 32; 1 and 2 to start with), a plan that drags sources over OSC and draws Feral's speakers, source and room controls, meters for every output, and headphones. See [max/README.md](../../max/README.md) for the one-time setup (an aggregate device called "Feral Max" with BlackHole first and your headphones second, for Max only; Feral itself stays on BlackHole).

```sh
cd ~/Documents/GitHub/Feral
open max/FeralTest.maxpat
```

Click the speaker (Audio on), pick pink noise for test source 1 and drag source 1 on the plan: the meters follow it.

## Other checks

- `"testSignal": "pink"` in engine.json (then reload) plays pink noise in place of input 1, with nothing plugged in.
- The **Control monitor** sends test OSC and MIDI to the engine.
- Room mics: see [Active acoustics](14-active-acoustics.md#ready-made-test).

## On the RME MADIface XT

At 48 kHz each MADI port carries 64 channels, so 128 outputs need two ports. `firstOutputChannel` in engine.json picks where Feral's outputs start; TotalMix's meters show them. See the main [README](../../README.md#testing-128-outputs-on-an-rme-madiface-xt) for a pink-noise-on-every-output setup.
