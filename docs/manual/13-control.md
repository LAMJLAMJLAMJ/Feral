# External control: OSC, QLab, MIDI and consoles

The engine reads **OSC** on UDP port 9200 and **MIDI** from every MIDI input on the Mac, plus its own virtual MIDI destination called **Feral**. Sources, snapshots and cues are addressed by the numbers the app shows.

## QLab

In QLab 5, add a **Network** patch: type OSC, destination the engine Mac's address (127.0.0.1 if QLab is on the same Mac), port **9200**. Then:

- A Network cue with `/feral/cue/12/go` fires Feral's cue 12.
- A Network cue with `/feral/source/1/xyz` and a fade moves source 1 smoothly over the fade.

Once QLab moves a source, it owns that source's position and Feral's cues leave it alone until it is handed back ([Who moves a source](05-sources.md#who-moves-a-source)).

## DiGiCo and other consoles

Depending on the desk's software, its snapshots send MIDI program changes or OSC.

- **Program changes**: `feral-cli trigger add program any go {value}` makes every program change run the Feral cue with the same number. Or add one trigger per snapshot.
- **OSC**: fire a snapshot on the desk once, then look in the **Control monitor** (or the engine log) for "nothing listens for /…", and add a trigger for that address.

## MIDI Show Control

Without a trigger of its own, MSC **GO** (with or without a cue number), **TIMED_GO** and **RESUME** run cues, and **STOP**, **ALL_OFF** and **GO_OFF** stop fades. The engine answers every device id unless the show sets one.

## The trigger map

Triggers turn an incoming message into an action. They live in the show, so they travel with the production. They are edited from Terminal for now (not yet in the app). In an action, `{value}` is the incoming number.

```sh
cd ~/Documents/GitHub/Feral
swift run -c release feral-cli trigger add program 5 go 12            # program change 5 runs cue 12
swift run -c release feral-cli trigger add program any go {value}     # every program change runs the cue with its number
swift run -c release feral-cli trigger add note 60 recall 3 --fade 2  # note 60 recalls snapshot 3 over 2 s
swift run -c release feral-cli trigger add cc 20 127 stop --channel 16
swift run -c release feral-cli trigger add osc /digico/snapshot any go {value}
swift run -c release feral-cli trigger add program any motion play scene {value}
swift run -c release feral-cli trigger list
swift run -c release feral-cli trigger remove 2
```

## The Control monitor

**Window > Control monitor** (⌥⌘M). Every OSC and MIDI message the engine receives, who sent it and what the engine did with it ("GO cue 3", or "nothing listens for /x; add a trigger for it"). Below it, send test OSC (with examples) and MIDI (program change, note, CC, MSC GO), so a console's or QLab's setup can be checked without them.

## OSC addresses

| Address | Arguments | What it does |
| --- | --- | --- |
| `/feral/go` | [cue] | GO the next cue, or that cue |
| `/feral/cue/{n}/go` | | Run cue n |
| `/feral/stop` | | Stop every fade |
| `/feral/snapshot/{n}/recall` | [seconds] | Recall snapshot n |
| `/feral/snapshot/store` | [name] | Store a new snapshot |
| `/feral/save` | | Save the show |
| `/feral/source/{n}/xyz` | x y z | Move source n (also `/xy`, `/x`, `/y`, `/z`) |
| `/feral/source/{n}/gain`, `/mute`, `/width`, `/lfe` | dB, 0/1, degrees, dB or "off" | Level, mute, spread, LFE send |
| `/feral/source/{n}/send/{group}` | dB | A send (group by number or name) |
| `/feral/source/{n}/release` | | Hand the position back to cues |
| `/feral/source/{n}/room`, `/reverb`, `/early` | room or "off"; dB; dB or "off" | Reverb room, send and reflections |
| `/feral/room/{r}/decay`, `/level`, `/early`, `/predelay`, `/mute`, `/preset` | | A room's settings |
| `/feral/room/{r}/size`, `/reverberance`, `/heaviness`, `/liveness`, `/presence`, `/envelopment` | 0 to 100 | How the room sounds |
| `/feral/motion/scene/{row}/play`, `/stop`, `/pause`, `/resume` | ["now"] | A motion scene |
| `/feral/motion/clip/{track}/{row}/play`, … | | One clip (also its settings, such as `/speed`, `/scatter`, `/fadeout`) |
| `/feral/motion/track/{track}/mute`, `/solo` | [0 or 1] | Mute or solo a track (no value toggles it) |
| `/feral/motion/play`, `/pause`, `/resume`, `/stop`, `/bpm`, `/speed` | | The motion clock |
| `/feral/room/{r}/close`, `/far`, `/linearity`, `/fadein`, `/onset`, `/hpf`, `/lpf`, `/gainshape`, `/delayshape` | | A room's Late settings |
| `/feral/master`, `/feral/master/mute` | dB; 0 or 1 | The Master fader |
| `/feral/reverb`, `/feral/reverb/mute` | dB; 0 or 1 | The Reverb fader |
| `/feral/subscribe` | [port] ["adm"] | Send me every change |
| `/feral/ping` | | Answers `/feral/pong` |
| `/adm/obj/{n}/xyz`, `/aed`, `/azim`, `/elev`, `/dist`, `/gain`, `/mute`, `/w` | | ADM-OSC |

The complete table, with every argument, is in the main [README](../../README.md#osc-midi-and-the-trigger-map).

**Subscribers** (`/feral/subscribe`) get every change to sources, the current and next cue, and the speaker layout, whoever made it.

**ADM-OSC** positions run from -1 to 1 and are mapped onto a box in the venue (by default x -10 to 10, y -2 to 20, z 0 to 10 m). Set it with `feral-cli admbox MINX MINY MINZ MAXX MAXY MAXZ`.
