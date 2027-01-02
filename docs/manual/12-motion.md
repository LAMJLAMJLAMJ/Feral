# Motion

**Window > Motion** (⌥⌘T, or Motion in the toolbar) moves sources along paths, like a clip launcher.

- A **track** (a column) moves a source, a few sources or a source group.
- A **scene** (a row) holds one clip per track; its ▶ plays them all together.
- A **clip** is one movement.

The **engine** plays the clips, 50 times a second, so moves carry on if the app quits.

![The Motion window: the clock and tempo along the top, tracks 1 Test and 2 Vox with M and S, scene 1 playing a Circle and a Triangle clip, their paths on the plan below, and the scene's inspector on the right](images/05-motion.png)

## Building a scene

1. **+ Track** adds a track: pick a source or a source group from its menu. (In the track's inspector, **The sources ticked below** lets one track move several sources.)
2. Click an empty cell to add a clip on that row of that track.
3. Select the clip and set it up in the inspector (below). The plan under the grid shows its path.
4. Select a row's heading to name the scene.
5. Press the row's ▶ (**Play every clip on this row**), or a clip's own play button.

Cells also offer **Duplicate to the next free row** and **Delete clip**; a track can be deleted from its heading.

**Copying and moving clips.** **Copy** a clip from its cell menu, then **Paste** it into an empty cell (or **Paste over this clip**). Or drag a clip to another cell to move it; hold ⌥ while dragging to copy it.

**Big grids.** With more than six tracks or rows, a small map of the whole grid shows in the corner: click it to go there.

## A clip's settings

- **Shape**: circle, line, figure of eight, spiral, triangle, square, **Wave**, random wander, **Swarm**, **Drawn** (a path drawn on the plan with the mouse), or **Follow** another source (the **Leader**, **Later by** a delay, optionally mirrored left-right or front-back).
  - **Wave**: a sine, triangle, saw or square wave across the clip's width; **Waves across** sets how many.
  - **Swarm**: each source strays round a centre that wanders inside the box. **Spread** is how far they stray, **Jitter** how much faster they move.
- **Path**: centre, width, depth, **Rise** (height), **Rotation** and **Tilt**. On the plan, drag the dot to move the path, the square to size it, and the ring to turn it. **Double-click a path** on the plan to play or stop its clip.
- **Timing**: **Length** in seconds, beats or bars; **Speed**; **Start point** (phase); **Direction** (Forward, Backward, There and back); round and round, **Once** or a number of **Passes**; **Starts** at once, on the next beat or on the next bar; **Easing** slows the start, the end or both of each pass.
- **Fade in (glide on)**: the time to glide from wherever the sources are onto the path.
- **Fade out (glide home)**: when the clip stops, the sources glide back to where they were before it started (a chain of clips remembers the first one's starting point). 0 leaves them where they stop. Stopping a second time, or stopping with "now", ends the fade out at once.
- **Then**: what happens when it ends: stop, the next row's clip, the row above's clip, the track's first clip, another clip at random, or the clip on a given row.
- **Several sources**: **Spread along the path**, or **Keep their shape**, with a **Spacing**. **Scatter** moves each spread source off the path in its own fixed direction.

## Track mute and solo

Each track's heading has **M** and **S**:

- **M** (mute): its clips play on but move nothing. Unmute it and the sources glide back onto the path.
- **S** (solo): while any track is solo, only solo tracks move their sources.

Mute and solo are saved in the show.

## Scene buttons

Each row has play (▶), pause and stop buttons at its left. The scene's inspector has **Play**, **Play now** (not waiting for the beat or bar), **Pause**, **Resume** and **Stop**.

## Who owns the sources

A playing clip owns its sources' positions (they show "motion" as their owner): snapshots and cues leave those positions alone. Dragging a source in the app or moving it from QLab takes it back from the clip. A cue with **Take sources back from QLab, tracking or motion** stops the clips on its sources. A stopped clip leaves its sources where they are, back under cues.

## Tempo and timecode

Along the top:

- **Play** and **Pause** for the motion clock (Pause holds every clip where it is), **Stop** every clip.
- **BPM**, beats in a bar, and a **Speed** that multiplies every clip's speed.
- What the **Clock** follows: **Internal**, **MIDI timecode** (from any MIDI input the engine reads, including the Feral destination), or **LTC** on one of Feral's inputs.

On timecode the clips follow the timecode: they hold when it stops and jump with it when it jumps, so a clip is in the same place at the same timecode every night.

**Timecode triggers** (the Motion inspector with nothing selected): at a time (HH:MM:SS:FF), play or stop a scene, GO a cue, recall a snapshot or stop every clip, when the clock passes that time going forwards. This is the same list as the snapshot and cue inspectors' Timecode sections.

## From cues, OSC and consoles

- A cue's **Motion** section plays, stops, pauses or resumes scenes as it runs.
- OSC: `/feral/motion/scene/1/play` and more ([External control](13-control.md#osc-addresses)).
- A console's program change can play a scene: `feral-cli trigger add program any motion play scene {value}`. Each scene's inspector shows its OSC address and trigger line under **From a cue, OSC or a console**.
