# The sound card and the patch

## Choosing the sound card

The toolbar's **sound card** pop-up, and the **Audio** menu, list the audio devices on the engine's Mac with their channel counts and sample rate. Choosing one asks for confirmation (the audio stops for a moment), writes it to engine.json and reopens the engine on it.

- Feral uses **one device for inputs and outputs**, so everything runs on one clock.
- **Aggregate devices are refused** on purpose: they drift or resample between clocks.
- The device must be clocked from the house clock or the network. If it disappears or changes sample rate, the engine keeps its state and tries to reopen it every second.

Terminal: `swift run -c release feral-cli device` lists devices; `feral-cli device "BlackHole 64ch"` switches.

## The Patch window

**Audio > Patch** (⌥⌘P, or the toolbar's Patch button). A crosspoint grid with two tabs:

- **Inputs**: card inputs down the side, Feral inputs across. A source plays the Feral input it is set to.
- **Outputs**: Feral outputs (the speakers) to card outputs. The last two rows are **Binaural L** and **Binaural R**, the headphone monitor.

![The Patch window's Outputs tab: Feral outputs 1 to 26 and Binaural L and R patched to BlackHole outputs 33 to 60](images/04-patch-outputs.png)

How to patch:

- Click a crosspoint to patch it; click a patched one to unpatch it.
- Drag across to patch several in a row.
- **Patch a block…** patches a run of channels in order.
- **Feral inputs** (or **Feral outputs**) at the top right sets how many there are, up to 256.
- A card input can feed several Feral inputs. A card output takes one Feral output.
- Changes show in orange until you press **Apply** (⌘↩), or **Revert** to drop them. Applying reopens the audio, so there is a short gap. The bottom line says how many Feral channels are patched.

Terminal: `feral-cli patch` shows the patch; `feral-cli patch in 1-2 33` patches Feral inputs 1-2 from card inputs 33-34; `feral-cli patch out 5 none` unpatches output 5.

## engine.json: the settings you are most likely to change

`~/Library/Application Support/Feral/engine.json`. Every key is optional. After editing it, choose **Engine > Reload engine.json** (or `./scripts/engine.sh reload`): most changes apply without stopping the sound. The full list of keys is in the main [README](../../README.md#settings-enginejson).

| Key | Default | What it does |
| --- | --- | --- |
| `device` | none | The sound card (set by the sound card pop-up) |
| `sampleRate` | 48000 | Sample rate set on the device |
| `bufferFrames` | 64 | Buffer size. 64 for shows; 128 or 256 is fine while programming |
| `inputs`, `outputs` | 128, 128 | Number of Feral channels (set by the Patch window's counts) |
| `show` | `Shows/Default.feralshow` | Which show the engine plays |
| `controlAddress` | `127.0.0.1` | `0.0.0.0` lets an app on another Mac connect (needs a restart) |
| `oscPort` | 9200 | UDP port for OSC; 0 turns OSC off |
| `midiInputs` | every source | MIDI inputs to listen to, such as `["IAC", "SD7"]` |
| `testSignal` | `"off"` | `"pink"` or `"sine"` replaces input 1, to check outputs with nothing plugged in |
| `airTemperatureC` | 20 | Sets the speed of sound for delay-based groups |
| `renderThreads` | performance cores minus one | Extra render threads; the log says how many run |
| `roomMicMaxSendDB` | 0 | The highest reverb send a room mic can have |

## Opening and saving shows

Use the **File** menu: **Open Show…** (⌘O), **Save Show** (⌘S) and **Save Show As…** (⇧⌘S). See [Show files](04-main-window.md#show-files-open-save-and-save-as). Whichever show you open or save as is written into engine.json's `show` key, so the engine opens it again after a restart.

You can still switch shows by hand: set `"show"` in engine.json to another `.feralshow` and reload. The old show's unsaved changes stay in its journal and come back when you open it again.

The patch, the sound card and the other engine.json settings belong to this Mac, not to the show, so opening a show keeps them.
