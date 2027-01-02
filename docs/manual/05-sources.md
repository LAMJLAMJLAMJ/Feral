# Sources

## Adding and removing sources

In the sidebar's **Sources** list:

- **+** (⇧⌘N) adds a mono source on the next free Feral input.
- **Stereo** (⌥⌘N) adds a stereo source: a left and a right source on two free inputs, shown as one source.
- **Multichannel** adds a bed (LCR, quad, 5.1, 7.1, 7.1.4, 9.1.6, Auro-3D, 22.2 and the rest) or an ambisonic stem (1st, 2nd or 3rd order) on that many free inputs in a row, shown as one source ([below](#multichannel-sources)).
- Right-click a source to **duplicate** or **delete** it, or put it in a group. The inspector has **Duplicate** and **Delete source…** at the bottom.
- With several selected, right-click to delete them all, add them to a group, take them out of one, or make a new group; the Delete key deletes them after a confirmation.

The list shows each source's input level and who owns its position.

## The source inspector

<img src="images/03-source-inspector.png" alt="The top of a source's inspector: input meter, Feral input, Headphones, Name and position, Level, Distance" width="320" align="right">

From the top:

- The input meter (which Feral input and card input it is on), **Feral input**, and **Headphones** with **S** and **PFL** ([Headphones](10-headphones.md)).
- **Name and position**: name, x, y, z, and the same as **azimuth, elevation and distance** from the listener. **Snap to nearest speaker** moves the source onto the nearest speaker of the groups it sends to. **Position from** shows the owner, with **Hand back to cues**.
- **Level**: gain, mute and **Spread** (widens the source in every algorithm; see [Input processing](06-processing.md#spread)).
- **Distance** and **Reverb** ([Input processing](06-processing.md#distance-modelling), [Reverb rooms](09-reverb.md)).
- **Multichannel source** or **Ambisonic source** (for a multichannel source only, at the top; [below](#multichannel-sources)).
- **Stereo** (for a pair only; below).
- **Input**: **Room mic (active acoustics)** ([Active acoustics](14-active-acoustics.md)), trim, **Invert polarity** and delay.
- **Gate**, **EQ** and **Compressor** ([Input processing](06-processing.md)).
- **Sends**: a level to each output group, and the **LFE send**.

<br clear="right">

## Placing sources

- Drag on the plan or the height view, or type numbers in the inspector.
- **Azimuth** 0 is the way the listener faces, positive to the listener's left as the plan shows it. **Elevation** is up from the listener, **distance** from the listener.
- The plan's **Azimuth lock** and the height view's **Elevation lock** keep one of those fixed while dragging.
- **Snap to nearest speaker** (inspector, or right-click one or more sources) puts each source exactly on a speaker. A stereo pair snaps each side.

## Stereo sources

A stereo source is two sources shown as one in the list and the mixer. Its inspector's **Stereo** section:

- **Editing**: which side's name, input and position you edit.
- **Paired**: on, the two move together; **Spacing** sets the azimuth between them (0 puts them on top of each other).
- Turn **Paired** off to place each side freely; turning it on again moves them together from there. The plan joins the pair with a line, dashed while unpaired.
- A pair's level, mute, gate, EQ, compressor and sends are always the same on both sides, and both sides duck together from the louder one.

## Multichannel sources

A multichannel source brings in a bed or an ambisonic recording as one source. Each channel is still a source of its own, on its own Feral input, but the list and the mixer show one row and one strip (with a thin meter per channel), and deleting it deletes every channel. Pick the format from **Multichannel** in the Sources list; the channels go on that many free Feral inputs in a row. Set which card inputs feed them in **Audio > Patch** as usual.

Level, mute, trim, polarity, delay, gate, EQ, compressor, spread, distance, reverb and sends are always the same on every channel (the LFE channel has no sends of its own, only its LFE send), and the gates and compressors all duck together from the loudest channel.

### Beds

A bed's channels sit at their format's standard angles round the listener, the same angles as the speaker layout presets. In the **Multichannel source** and **Ambisonic source** sections, drag a slider or type a value in the box beside it (Return sends it). Renaming the source renames its channels too ("Drums L", "Drums R"). The **Multichannel source** section:

- **Channel order**: **SMPTE (L R C LFE Ls Rs)**, the WAV and Dolby order and the default, or **Film (L C R Ls Rs … LFE)**, Pro Tools' default. Changing it renames the channels and puts them at their new angles.
- **Move together**: on, dragging one channel moves the whole bed. Turn it off to place a channel on its own.
- **Azimuth**, **Elevation** and **Distance** turn, raise and move the whole bed round its centre. Azimuth is where its front (the centre channel) points.
- The bed's centre starts on the listener. With **Move together** on, **Name and position** shows **Centre x (m)**, **Centre y (m)** and **Centre z (m)** instead of the channel's own position: type 0, 0, 0 and the whole bed moves so its centre is there, every channel keeping its place round it. Dragging the bed on the plan moves its centre too. With **Move together** off, the fields are the channel's own again.
- **Spread**: 100 % puts each channel at its format's angle. Less pulls them towards the front (at 50 % a 5.1's surrounds sit at ±55°), and more pushes them round, up to 200 %.
- **Put the channels back at their angles** undoes any channel you moved by hand.
- **Editing**: which channel the name, Feral input and position fields below edit.

The LFE channel plays only into the LFE group, at its own **LFE send**, and keeps its own EQ. It is not drawn on the plan.

### Ambisonic stems

An ambisonic stem is decoded over 50 virtual speakers round the listener, and those play through the stem's speaker groups like any source, so VBAP, DBAP, Delay and every other algorithm all work. Only its first channel (W) is drawn on the plan, with a dashed ring at the virtual speakers' distance. That dot is the sound field's handle: drag it round the listener to turn the field. A cue, a Motion clip or OSC that moves it turns the field the same way. The **Ambisonic source** section:

- **Channels**: **AmbiX (ACN, SN3D)**, the default (IEM, SPARTA, Reaper), **ACN, N3D**, or **FuMa (W X Y Z, first order)** for old B-format recordings.
- **Turn (yaw)**, **Tilt (pitch)** and **Roll** rotate the field. **Distance** is how far away the virtual speakers sit, which matters to Delay and DBAP groups.
- **Dual band** (on for a new stem) decodes with plain weights below the **Crossover** and max-rE weights above it, at the same level either side. Plain weights keep the low end full and in phase; max-rE makes the high end sharper. The crossover starts at 400 Hz (100 Hz to 2 kHz): lower it for a big rig or a wide audience area, raise it for a small one. Turn **Dual band** off for max-rE at every frequency. On an even sphere, turn on **Decode straight to these speakers** in the speaker group ([Speakers](07-speakers.md#ambisonics)). Reverb sends and headphone PFL take the whole signal, from before the split.
- **Editing**: which channel the fields below edit.

Only W feeds the reverb room, with no early reflections, and only W plays in **PFL**. In a Delay group the stem plays without delays, since a decoded field has no single position to time from.

## Source groups

**Group** (⇧⌘G) makes a group from the selected sources. Groups sit above the sources in the list. A group's inspector:

- **Level**: a group gain that adds to every member's (like a VCA), and a mute.
- **Position**: **Move together** (drag one member and the rest follow), and the group's centre as azimuth, elevation and distance, which turns, raises or spreads the whole group keeping its shape.
- **Sources in the group**, and **Delete group** (the sources stay).

## The listener

The listener is the point azimuth, elevation and distance are measured from, and the default centre for VBAP, KNN and SPCAP panning. It is saved with the speakers (the system layer). Click it on the plan to edit its position and facing; **Face +y (0°)** and **Face −y (180°)** set common facings. With **Move speakers** on, drag it. A new listener faces the stage.

## Editing several at once

⌘-click or ⇧-click several sources (or speakers) in the sidebar or on the plan. The inspector then changes all of them in one go:

- **Sliders** (gain, spread, trim, send and LFE levels) move every selected one by the same amount, so their balance stays.
- A **typed number** (x, y, z, delay) or a **switch** (mute, polarity, sends, groups) sets them all to the same value.
- **Move by** shifts them all by the same distance.
- EQ, compressor, distance and reverb show the first source's settings, and a change sets that setting on every one.
- Dragging one of them on the plan moves the whole selection. A plain click selects just one again.

## Who moves a source

Each source's position has one **owner** at a time, and the newest one takes over:

- **Cues**: the default. This includes the app and `feral-cli`.
- **OSC**: once QLab (or anything over OSC) moves a source, cues and snapshots leave its position alone (they still set its level, mute and sends), so a QLab fade and a cue never fight.
- **Motion**: a playing clip owns its sources.

The inspector's **Position from** line shows the owner; the plan shows an orange ring. A source goes back to cues when you drag it in the app, press **Hand back to cues**, or a cue with **Take sources back from QLab, tracking or motion** runs. Owners are not saved: after an engine restart every source belongs to cues.
