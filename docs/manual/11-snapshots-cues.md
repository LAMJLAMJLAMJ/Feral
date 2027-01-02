# Snapshots, cues and timecode

## Snapshots

A snapshot stores the state of some or all sources, and optionally the rooms, and recalls it with a fade.

### Storing

Sidebar > **Snapshots** > **Store** stores every source as a new snapshot. From Terminal: `feral-cli store "Act 2"`.

### What a snapshot stores (its scope)

A new snapshot stores everything. Narrow it in the snapshot's inspector:

<img src="images/06-snapshot-stores.png" alt="A snapshot's inspector: name, fade and curve, then the Stores list with only Position on" width="300" align="right">

- **Stores**: a switch per field, for every source in the snapshot: **Position**, **Level**, **Mute**, **Spread**, **Sends**, **LFE send**, **Input (trim, polarity, delay)**, **Gate**, **EQ**, **Compressor**, **Distance modelling** and **Reverb (room, send, reflections)**. "3 of 8 sources" means only some sources store that field.
- **Sources**: All, None, or a tick per source group.
- A tick per **room**: each ticked room stores its sound (decay, size, levels, walls, mute).
- **Edit scope grid…**: a grid of sources by fields, where each tick stores one field for one source. So the drums can recall only their gates while the vocals recall their positions.

Turning anything on stores it as it is at that moment. **Update from the sources as they are** stores everything again, keeping exactly the same scope. A recall leaves alone every source, field and room it does not store.

From Terminal: `feral-cli store "Act 2" --sources 1,2,G:Drums --fields position,gate --rooms 1`.

<br clear="right">

### Recalling

In the list, each snapshot has **Update** and **Recall** buttons. The inspector has **Recall over N s**, **Recall now** (no fade), **Update from the sources as they are**, **Add a cue for it** and **Delete**. Set the fade time and **Curve** (Linear, S-curve, Exponential) there too.

How values fade:

- Positions move in a straight line; levels fade in dB.
- A send being added or removed fades from or to -60 dB.
- Unmuting happens at the start of the fade, muting at the end.
- Trim and delay move smoothly; polarity flips halfway.
- EQ and compressor values move smoothly. One being switched on starts flat; one being switched off flattens, then goes off at the end.
- Moving a source by hand (or from another cue) during a fade takes it out of the fade.

### The Safe lock

The **Safe** lock at the top of the snapshot list greys out every Update button (list, right-click menu and inspector), so a snapshot can't be overwritten by mistake during a show. It is remembered on that Mac.

## Cues

Cues are numbered like QLab's (1, 2, 2.5, 10). **GO** (⌘↩) runs the next cue after the current one; **Stop** (⌘.) stops every running fade. The GO panel at the top of the sidebar shows NOW and NEXT.

A cue's inspector:

- Number and name, and the **Snapshot** it recalls.
- **Own fade time** and **Curve**, in place of the snapshot's.
- **Auto-follow (go on to the next cue when the fade ends)**.
- **Take sources back from QLab, tracking or motion**: the cue takes its sources back from QLab (OSC) or motion, and stops the clips moving them.
- **Motion**: scenes it plays, stops, pauses or resumes, and **Stop every clip when this cue runs** ([Motion](12-motion.md)).
- **GO this cue** and **Delete**.

## Timecode

A snapshot's or a cue's inspector has a **Timecode** section: type a time (HH:MM:SS:FF) and **Add**. When timecode passes that time going forwards, the engine recalls the snapshot (over its own fade) or GOes the cue.

- It is the same clock as the Motion window's. Set what it follows (internal, MIDI timecode or LTC) in the Motion window's **Clock** ([Motion](12-motion.md#tempo-and-timecode)).
- **Frame rate**: 24, 25, 29.97 drop frame or 30. Only how times are typed and shown.
- **Chase (a jump in timecode recalls the snapshot that should be up)**: off by default. When timecode jumps (a locate, or a jump of a second or more), the engine recalls at once, with no fade, the snapshot of the last trigger before the new time, so a rehearsal can start anywhere.

From Terminal: `feral-cli motion at 01:00:10:00 recall 3`, `feral-cli motion fps 30`, `feral-cli motion chase on`.
