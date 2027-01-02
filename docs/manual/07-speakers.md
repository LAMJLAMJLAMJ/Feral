# Speakers and output groups

## Speakers

In the sidebar's **Speakers** list, output groups come first, then the speakers.

- **Add** puts a new speaker on the next free Feral output.
- Right-click speakers, or press Delete, to delete them after a confirmation.
- An **orange warning** marks a speaker in no output group: it plays nothing.
- **Layout** adds a whole layout at once (below).

A speaker's inspector:

- Its output meter.
- **Output groups**: tick the groups it is in, and **LFE** to make it a sub.
- **Name and position**.
- **System layer (cues never change it)**: **Delay (ms)** (the alignment delay), **Trim (dB)**, **Polarity inverted**, **Mute**, up to 8 **EQ bands** and a **Limiter** (no look-ahead, so no latency). This is the tuning of the system: snapshots and cues never touch it.

## Output groups

An output group is a set of speakers and the algorithm that pans sources over them. Every source sends to the groups it is set to (inspector **Sends**, or the Sends window), and each group works out a level (and for Delay and Robin Plus a delay) per speaker.

**Group** (or right-click selected speakers) makes a group from them. A group's inspector sets its name, level, **Algorithm** and the algorithm's settings, and ticks its speakers with a trim each. A group with no speakers yet plays nothing, so you can build one up a speaker at a time.

- A speaker can be in **one Delay or Robin Plus group only**, and in any number of others (their feeds add up).
- **Delete group** removes the group (the speakers stay); **Delete group and its N speakers** removes both, and a layout's LFE speaker with them (it sits in the LFE group, not the layout's own group). Every source's send to the group goes too, also from snapshots.

### Which algorithm

| Algorithm | What it does | Use it for |
| --- | --- | --- |
| **Delay** | Level and delay per speaker from the source's distance, so the sound seems to come from the stage. | The main one for reinforcement: mains, fills, delays. |
| **Robin Plus** | As Delay, but delays are worked out from the audience areas. | TiMax-style systems ([TiMax mode](08-robin-plus.md)). |
| **VBAP** | Amplitude panning between the nearest two or three speakers, around the listening point. Sharp. | Surrounds, rings, domes, overheads. |
| **DBAP** | Level from each speaker's distance to the source, with no sweet spot. | Irregular layouts. |
| **KNN** | Only the K nearest speakers play, fading out over the spread. | As few speakers as possible. |
| **SPCAP** | A cardioid over every speaker, turned down where speakers are crowded. Smooth; uses many speakers. | Irregular layouts. |
| **Pan** | A console pan pot across a row of speakers, with a pan law. | Stereo, LCR, rows. |

### The main settings

- **Delay and Robin Plus**: **Precedence** (how long after the natural sound the speakers arrive, typically 5 to 15 ms), **Roll-off** (6 dB per doubling by default), **Distance offset** (automatic leaves the nearest speaker with only the precedence).
- **VBAP**: **Pan around the listener** or its own reference point, and roll-off.
- **DBAP**: **Blur** keeps one speaker from taking everything when a source sits on it, and roll-off.
- **KNN**: **Neighbours (K)**, how many of the nearest speakers may play, and the spread (degrees) over which the others fade out. A source right on the listener has no direction, so its K nearest speakers by distance play.
- **SPCAP**: **Tightness**.
- **Pan**: **Pan law** (3 dB constant power, 4.5 dB or 6 dB linear).
- **Dimensions**: every algorithm can be **2D** (only the plan counts and height is ignored) or **3D**. VBAP picks 2D by itself when its speakers are all at about one height.

### Ambisonics

When the show has an ambisonic stem, a group's inspector has an **Ambisonics** section. **Decode straight to these speakers** decodes the stem straight onto the group's own speakers (an energy-preserving decoder) instead of through virtual speakers and the group's algorithm. Use it for an even sphere, such as the **Sphere** layout preset, with at least as many speakers as the stem has channels (16 for 3rd order). Leave it off for any other layout.

## The LFE group

Always at the top of the output groups; it cannot be deleted. It holds the subs, fed by each source's **LFE send** (inspector **Sends > LFE send**, or the LFE column of the Sends window). Tick subs in its **Subs** section or in a speaker's inspector. Its **Algorithm**:

- **Equal (every sub the same)**, the default: every LFE send reaches every sub at the same level with no delay of its own. The subs' own trims and delays shape the array (arc, end-fire, cardioid). Best for a sub array.
- **Delay**: level and delay per sub from the source's position, for subs spread around a room.
- **DBAP**: level from each sub's distance, no delays.
- **Pan**: a pan pot across a left and right sub stack, or L, C and R.

## The Binaural group

Also fixed at the top: the headphone monitor. See [Headphones](10-headphones.md).

## Adding a layout from a preset

**Speakers > Layout > From a preset**. Pick a layout, see every speaker's output, azimuth, elevation, distance and position in the preview, then **Add**.

- Channel-based: 2.0, LCR, quad, 5.0/5.1, 7.0/7.1, Dolby Atmos 5.1.2 to 9.1.6, Auro-3D 9.1 to 13.1, NHK 22.2.
- Generated: ring, dome, large dome, sphere, cube (rings typed as `count@elevation`, such as `12@0, 8@30, 4@60, 1@90`) and a line across the stage.
- **Place them** on a sphere round the listener, or on the walls and ceiling of a room you give (width, depth, ceiling height).
- They go on the first free outputs (or from a **First output** you pick), get an output group of their own (VBAP, or Delay for a line), and LFE channels go to the LFE group.

It only adds speakers; it never changes or removes the ones already there. Speakers are placed round the listener as it is now, so move the listener first if needed.

## Importing from Soundvision or ArrayCalc

**Speakers > Layout > From a file (Soundvision, ArrayCalc)**. Both programs write an EASE loudspeaker file (.xld):

- **Soundvision**: Export > EASE.
- **ArrayCalc**: File > Export > EASE > Coordinates of all sources.

**Choose File…**, then:

- **Turn**: those files put the audience towards -y and Feral towards +y, so 180° is usually right. Check the plan in the sheet.
- **Mirror left and right**, **Move x/y/z**, **Centre on the listener**.
- Untick speakers you do not want.
- **Merge boxes closer than (m)**: makes the cabinets of one array (same model, within that distance) one Feral speaker. Useful when Soundvision lists every box.
- **Take the file's delays as alignment delays**.
- **Subs to the LFE group**: speakers with SUB in the label or model, or a KS28, KS21 or SB model.
- **Make an output group for them**: Delay by default, named after the file.

Aiming angles in the file are read but not used. Nothing already in the show changes.
