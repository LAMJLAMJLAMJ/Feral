# Headphones: binaural, solo and PFL

## The binaural monitor

The **Binaural** group (always first in the Speakers tab; also the toolbar's **Headphones** button) plays the whole system on headphones: every speaker's feed, delayed and turned down for how much further it is from the listener than the nearest speaker, and played through the ear responses (HRTF) for its direction. It runs 64 samples (1.3 ms) behind the speakers.

### Setting it up

1. **Audio > Patch**, **Outputs** tab. The last two rows are **Binaural L** and **Binaural R**. Patch them to the card outputs your headphones are on and **Apply**. (The Headphones panel's **Patch…** opens the same window.) Until they are patched, the panel says "Headphones · not patched".
2. Pick the **Ear responses (HRTF)**:
   - **Built-in head model**: left and right are right, above and below are not.
   - **KEMAR**: the MIT KEMAR "compact" measurements, much better for height. **Choose…** the folder that holds elev0, elev10 and so on. By default Feral uses `~/Library/Application Support/Feral/HRTF` if that folder is there.
3. Set its **Level**.

Binaural L and R use two outputs of their own, so Feral can have at most 254 other outputs.

## Solo and PFL

Each source's mixer strip and inspector have **S** and **PFL**. They only change the headphones, never the speakers.

- **S** (solo): the headphones hear only the soloed sources, through their panning to the speakers, still binaural, with their own reverb.
- **PFL**: the source's input after its EQ and compressor, before its fader, straight to the headphones in stereo: no binaural, no delay, no reverb. A stereo pair's sides go left and right; a mono source sits in the middle. A bed's channels go left, right or to the middle by their side; an ambisonic stem plays only W, in the middle.
- PFL wins over solo.
- **Option-click** S or PFL to hear that source alone.
- **Clear** in the Headphones panel goes back to the whole mix.
- The toolbar's headphones turn yellow while anything is soloed or on PFL, and the panel's **Hearing** line says what you hear.
