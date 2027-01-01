# Troubleshooting

## Every input is silent

"Feral Engine" needs microphone access. **System Settings > Privacy & Security > Microphone**: turn on Feral Engine. The first start after install asks for it.

## The app's Stop doesn't seem to work, or the engine can't listen on its ports

A stray engine (for example one started from `build/FeralEngine.app`) may be holding ports 9100 and 9200. Check:

```sh
pgrep -fl feral-engine
```

If more than one is listed, quit the stray one (`kill PID`, using the pid of the one not in `~/Library/Application Support/Feral/`), then `./scripts/engine.sh restart`.

## A new version doesn't seem to be running

`./scripts/engine.sh restart` only restarts the installed engine. After pulling changes, run `./scripts/install-engine.sh` to install the new one.

## The device is refused

Feral refuses **aggregate devices** by design. Use the interface itself (or BlackHole for testing). An aggregate is only for Max in the test setup.

## A speaker plays nothing

- An orange warning in the Speakers list means it is in no output group.
- Check its **Mute** in the system layer, and that its output is patched in **Audio > Patch > Outputs**.
- A VBAP group needs at least two speakers.

## A source won't follow cues

It is owned by QLab (OSC) or motion: its inspector's **Position from** line says which, and the plan shows an orange ring. Press **Hand back to cues**, or turn on **Take sources back from QLab, tracking or motion** on the cue.

## The headphones are silent

Binaural L and R must be patched to card outputs (**Audio > Patch > Outputs**, the last two rows, then **Apply**).

## The log

`./scripts/engine.sh log`, or `~/Library/Logs/Feral/feral-engine.log`. Every 10 seconds the engine logs a warning if any buffer ran late, and every 5 minutes a status line.
