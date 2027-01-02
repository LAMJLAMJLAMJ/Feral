# Input processing

Every source has its own processing, on its input before the panning, so it is heard at every speaker the source reaches. In order: **trim, polarity and delay**, then the **gate**, **EQ** and **compressor**, then the fader. Each part is in the source's inspector and on its mixer strip. Snapshots can store and fade all of it ([Snapshots, cues and timecode](11-snapshots-cues.md)).

## Trim, polarity and input delay

Inspector **Input** section, or under the strip's name in the mixer.

- **Trim** (dB) sets the input's level before everything else.
- **Invert polarity** (Ø in the mixer).
- **Delay** (ms) lines a source up with its own sound from the stage, so the PA lands just after it. Changes glide or crossfade like every other delay, so they never click.

In the mixer, drag a value up or down (Option for fine steps) and double-click to reset.

## Gate and expander

Inspector **Gate**, or the strip's **GT** button. Turn on **Gate on**, then pick the **Mode**:

- **Gate**: opens when the signal reaches the **threshold**, and closes once the **hold** time is over and it falls the **hysteresis** (0 to 20 dB) below the threshold, so it does not chatter. Closed, it takes the sound down by the **range** (0 to 80 dB).
- **Expander**: takes the sound down smoothly below the threshold by the **ratio** (1:2 is gentle), down to the range.

**Attack** is the time to open fully; **release** the time to close through the whole range. The **key high-pass** and **key low-pass** change only what the gate listens to, not the sound, so a kick drum's gate can ignore the hi-hat. A stereo pair's sides open and close together.

## EQ

Inspector **EQ**, or the strip's **EQ** button. **EQ on**, then a **high-pass**, **low** shelf, **lo mid**, **mid** and **hi mid** peaks and a **high** shelf, drawn as a curve. **Flatten** puts every band back to 0 dB and turns the high-pass off.

## Compressor

Inspector **Compressor**, or the strip's **CMP** button. **Compressor on**, then the **Mode**:

- **Single**: threshold, ratio, attack, release and makeup.
- **Multiband**: two crossovers (**Low x**, **High x**) split low, mid and high; each band has its own threshold, ratio, attack, release, gain and reduction meter. With nothing compressing, the bands add back up flat.

An orange bar beside the meters shows the gain reduction. While the EQ or compressor is open, the source's spectrum is drawn behind the curve: grey before the processing, teal after.

## Distance modelling

Inspector **Distance**. **Distance modelling** on, then:

- **Roll-off**: how many dB quieter per doubling of distance from the listener. 6 dB is the inverse square law.
- **From**: within this distance of the listener the level is unchanged.
- **Air absorption**: takes off the highs (above about 7 kHz) as air would over the distance. 1 is real air; up to 4 exaggerates it.

This adds to the output groups' own roll-off. The reverb follows it too, less steeply, so a source sounds wetter as it moves away ([Reverb rooms](09-reverb.md#distance)).

## Spread

Inspector **Level > Spread** (degrees). Widens a source in every algorithm while keeping its total level the same: VBAP spreads it over several directions, the others play it as nine copies turned across the spread (a Delay group keeps the source's own delays).
