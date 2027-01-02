# The main window

![The main window: sidebar on the left, output meters, plan and height view in the middle with the mixer under them, and the inspector on the right](images/01-main-window.png)

From left to right: the **sidebar**, the **plan** with the **output meters** above it and the **height view** beside it, the **mixer** underneath (when shown), and the **inspector** on the right.

## Toolbar

| Button | Shortcut | What it does |
| --- | --- | --- |
| Sound card pop-up | | Choose the audio device ([details](03-audio-setup.md)) |
| Patch | ⌥⌘P | The Patch window |
| Height | ⇧⌘E | Show or hide the height view |
| Mixer | ⇧⌘X | Show or hide the mixer under the plan |
| Meters | ⇧⌘M | Show or hide the output meters |
| Sends | ⌥⌘S | The Sends window |
| Motion | ⌥⌘T | The Motion window |
| Headphones | | The headphone monitor; turns yellow while anything is soloed or on PFL |
| Control monitor | ⌥⌘M | Every OSC and MIDI message the engine receives |
| Move speakers | | Lets the plan and height view drag speakers (and the listener) |
| Save | ⌘S | Save the show |
| Inspector | | Show or hide the inspector |

The **Window** menu also has Mixer in its own window (⌥⌘X), **Taps** (⌥⌘L) and **Active Acoustics** (⌥⌘A).

## Reset Everything

**File > Reset Everything…** starts again from an empty show. It asks first, with two choices:

- **Reset everything** removes every source, source group, snapshot, cue, reverb room, motion clip, control mapping, the calibration, and also the speakers, output groups, LFE group, listener, audience areas and speaker sets.
- **Reset, but keep the speakers and output groups** removes the same things but keeps the speaker system (speakers, output groups, LFE group, listener, audience areas and speaker sets).

Both also set the Master and Reverb faders back to 0 dB, stop fades and motion clips, clear solo and PFL, and **clear the patch**: every input, output and Binaural L/R is unpatched in **Audio > Patch**. The sound card stays as it is, and the show keeps its name. A reset can't be undone; **Save** (⌘S) writes it to the show file.

## Sidebar

At the top, the **GO panel**: the NOW and NEXT cue, **GO** (⌘↩) and **Stop** fades (⌘.).

Below it, one list at a time: **Cues**, **Snapshots**, **Sources**, **Speakers** and **Rooms**. Each list's buttons (such as **Add**, **Store**, **Stereo**, **Group**, **Layout**, **Safe**) are on their own row at the top, with the column titles below them over their columns. Select an item to edit it in the inspector. ⌘-click or ⇧-click selects several sources or speakers.

At the bottom, the status: the engine (with Start and Stop), the audio device, OSC, MIDI and the render load.

## Plan

The venue from above: stage at the top, audience below. Speakers are coloured by output group (legend top left); sources are numbered dots that light up with their level; the listener is drawn as a head.

- **Drag a source** to move it. You hear it move as you drag.
- **Drag empty space** to pan, **pinch** to zoom, **Fit** to see everything.
- **Azimuth lock** (plan controls): dragging only turns a source round the listener, keeping its distance and height.
- A source with an **orange ring** is owned by QLab, OSC or motion (see [Sources](05-sources.md#who-moves-a-source)).
- With **Move speakers** on, speakers and the listener can be dragged too.
- Right-click sources for **Snap to nearest speaker** and other actions.

## Height view

To the right of the plan (its arrow, the Height button or ⇧⌘E). The venue from the **front** (left to right as on the plan) or the **side** (stage left, audience right).

- Drag a source up or down to set its height.
- The **lock** keeps a drag to height only; open it to move across as well.
- The **Elevation lock** swings a source up or down keeping its distance and azimuth.
- Drag the panel's left edge to resize it.

## Output meters

Above the plan (the arrow on their title, the Meters button or ⇧⌘M). One meter for every output a speaker uses, with its peak level and the card channel it is on; **All channels** shows the rest.

- RMS solid, peak paler, the highest peak held for 2 s.
- A **clip light** stays on until you click that meter; **Clear clips** clears them all.
- Click a meter to select its speaker.

Input meters are next to each source: in the Sources list, on the plan, in the mixer and in the inspector.

## Mixer

Under the plan (⇧⌘X) or in its own window (**Window > Mixer**, ⌥⌘X). A strip per source, or per source group on the **Groups** tab.

![The mixer: a strip per source with polarity, trim, delay, GT, EQ and CMP, fader, mute, S and PFL; Master and Reverb at the right](images/02-mixer.png)

- **Fader**: -∞ to +10 dB, 0 dB three quarters up. Drag to move, double-click for 0 dB. Click the strip's name to select the source.
- **Mute**, and colour tags for the source's groups.
- **Ø** inverts polarity; **trim** (dB) and **input delay** (ms): drag the value up or down (Option for fine steps), double-click to reset.
- **GT**, **EQ** and **CMP** light when on and open the gate, EQ and compressor ([Input processing](06-processing.md)). An orange bar beside the meters shows gain reduction.
- **S** (solo) and **PFL** for the headphones ([Headphones](10-headphones.md)).
- A stereo pair is one strip with two meters.
- At the right: **Master** (every speaker output, not the headphones) and **Reverb** (every room's tail and reflections; see [Reverb rooms](09-reverb.md#the-reverb-fader)), each with a mute. Snapshots that store rooms store and fade both.

## Sends window

**Window > Sends** (⌥⌘S). Every source's send to every output group, and the LFE send, as one grid. A stereo pair is one row.

- Click an empty cell to send at 0 dB (the LFE at -10 dB).
- Drag a level up or down (Option for fine); double-click for 0 dB; right-click to remove it.
- Right-click a group's heading to send every source to it at 0 dB, or remove every send to it.

## Inspector

Shows whatever is selected: a source, source group, speaker, output group, room, snapshot or cue. With several sources or speakers selected, it edits them all at once (see [Sources](05-sources.md#editing-several-at-once)). With nothing selected in the Motion window, its inspector shows the clock and timecode triggers.
