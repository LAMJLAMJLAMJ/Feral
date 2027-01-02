# Reverb rooms

A show has up to four **rooms**. Each source plays into one room (or none). A room gives each of its sources its own **early reflections**, and all of them share one **late tail**. The direct sound is never delayed or changed by the reverb, and the reverb never reaches the listener before the direct sound, wherever the source is.

## Adding a room

Sidebar > **Rooms** > **Add**. Then start from a **Preset** (studio, club, theatre, hall, arena, cathedral): it sets the size, decay, walls and pre-delay, and leaves the levels and speakers alone. **Every source into it** sends every source to the room; **Delete room…** removes it (its sources then play into no room, also in snapshots).

## Sending a source to a room

In the source's inspector, **Reverb**:

- **Room**: which room, or none.
- **Reverb send**: the level into the room's tail.
- **Early reflections**: on or off for this source.

A stereo pair's two sides share their reverb settings. With several sources selected, the levels move every one by the same amount.

## The room inspector

<img src="images/08-room-inspector.png" alt="A room's inspector: name, mute and preset, How it sounds, Levels and the start of Tail" width="300" align="right">

At the top: **Name**, **Mute** and **Preset**.

**How it sounds**, at the top. Six controls, 0 to 100, each of which moves the detailed settings below it:

| Control | What it moves |
| --- | --- |
| **Size** | The room's dimensions, from 30 m³ to 300 000 m³, keeping its proportions |
| **Reverberance** | The mid decay, 0.2 to 12 s |
| **Heaviness** | The low decay, 0.5× to 2.5× the mids: how warm or boomy |
| **Liveness** | The high decay, 0.15× to 1.2× the mids, and harder walls: how bright |
| **Presence** | The early reflections' level, -24 to +6 dB |
| **Envelopment** | The tail's level, -30 to +6 dB |

Then the details:

- **Levels**: **Tail** and **Reflections**.
- **Tail**: **Decay** (RT60 in the mids; the slider goes to 12 s, type up to 30), **Lows** and **Highs** (multiples of the mid decay), **Pre-delay** (extra time before the tail starts; the reflections are not delayed), **Diffusion** (low keeps the first echoes distinct, high makes it dense at once), **Modulation** (smooths the colour; 0 can sound metallic).
- **Late**, as on L-ISA's Room Engine:
  - **Close / Far**: off, the tail drops by half the source's distance modelling. On, it follows this room's own curve from **Close** (a source at the listener) to **Far** (at the **Far distance**; Auto is the room's farthest speaker from the listener). **Linearity** shapes the curve (0.5 is straight in dB; lower changes most near the listener, higher most far away). **Fade-in** keeps a source dry at the listener and fades the tail in up to a quarter of the far distance.
  - **Onset**: how long the tail takes to build up after its pre-delay (0 is at once; Auto follows the room's size).
  - **High-pass** and **Low-pass** on the tail. These also shape room mics' lines.
  - **Gain shaping**: above 0 the tail gathers round the source's direction (at 1, 12 dB up towards it and 12 dB down opposite); below 0 it moves away from the source, which helps intelligibility.
  - **Delay shaping**: above 0 the tail arrives later away from the source; below 0 later towards it.
  - For shaping, a room runs as four zones round the listener (front, left, back, right). A room that room mics feed stays one room, so shaping is off there.
- **Cluster**: a dense burst of reflections that bridges the Early Matrix and the tail, built from what feeds the tail (room mics' Late buses included). **Gain** against the tail (start 6 dB under), **Room size** of the virtual room it spreads over (Auto is this room's box) and **Diffusion**.
- **Speaker trims**: lift or lower this room's tail and cluster on each speaker (-12 to +6 dB), to even the reverb over the audience. **All to 0 dB** resets them. The Early Matrix and direct sound are not affected.
- **Room (early reflections)**: the box the reflections bounce in, **Width (m)**, **Depth (m)** and **Height (m)**, and **Walls** (how much they absorb: hard walls give loud, bright reflections, soft ones quiet, dull ones). It is **Centred on the listener** unless you untick that and give a floor centre and height. Its size also sets the tail's density.
- **Speakers**: every speaker but the subs, or tick **Use speaker subset** and tick the speakers it plays on.
- **Sources**: the sources playing into it.

<br clear="right">

## Distance

When a source has distance modelling on, the reverb follows it less steeply than the direct sound, so the source sounds wetter as it moves away. For example, moving from 2 m to 16 m at 6 dB per doubling: the direct sound falls 18 dB, the reflections about 11 dB, the tail send 9 dB.

## The Reverb fader

The mixer's **Reverb** fader and mute, at its right next to **Master**, set every room's tail and every reflection at once. In a room that room mics feed, it sets the ordinary sources' sends instead, so the mics' loop stays where it is. OSC: `/feral/reverb DB`, `/feral/reverb/mute 0|1`.

## Rooms in snapshots

Snapshots store each source's room, send and reflections, and fade them; changing room fades out of one and into the other. A snapshot's **Rooms** field stores every room's sound (decay, size, levels, walls, mute; not its name, place or speakers) and the Master and Reverb faders, and fades them on recall. It is on for new snapshots; turn it off in the snapshot's **Stores** list to leave the rooms alone. Changing a room by hand during a fade takes it out of the fade.

## Solo and the reverb

Soloing a source in the headphones hears it with its own reverb only: the solo's tail holds nothing from the other sources. PFL is always dry. See [Headphones](10-headphones.md).
