# Sources

## Adding and removing sources

In the sidebar's **Sources** list:

- **+** (⇧⌘N) adds a mono source on the next free Feral input.
- **Stereo** (⌥⌘N) adds a stereo source: a left and a right source on two free inputs, shown as one source.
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
- A pair's level, mute, gate, EQ and compressor are always the same on both sides, and both sides duck together from the louder one.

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
