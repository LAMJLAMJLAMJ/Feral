# Installing and updating

You need macOS 14 or later and Xcode 16 or later. The minimum Mac for shows is a MacBook Pro M2 Max.

## First time

```sh
cd ~/Documents/GitHub
git clone https://github.com/LAMJLAMJLAMJ/Feral.git
cd Feral
swift run feral-engine devices                 # lists audio devices, their UIDs and channel counts
./scripts/install-engine.sh "MADIface XT"      # the device's UID or part of its name
./scripts/build-app.sh && open build/Feral.app
```

`install-engine.sh` builds the engine, copies it to `~/Library/Application Support/Feral/`, writes a first `engine.json` there, and starts it. The first start asks for **microphone access for "Feral Engine"**: allow it, or every input is silent.

## Updating to a new version

Quit the Feral app, then:

```sh
cd ~/Documents/GitHub/Feral
git checkout main
git pull
./scripts/install-engine.sh
./scripts/build-app.sh && open build/Feral.app
```

To try a branch that is not merged yet, put its name in place of `main`. Always run `install-engine.sh` when the engine changed: `./scripts/engine.sh restart` only restarts the engine that is already installed. Your `engine.json` and shows are kept.

## Starting and stopping the engine

The app's **Engine** menu (also the top line of the sidebar's status, and the screen the app shows while it waits):

- **Start engine**, **Stop engine**, **Restart engine** (⌥⌘R), **Reload engine.json**
- **Start engine at login**: off after install. A reinstall keeps your choice.

Stop leaves the engine stopped until you start it again (or until the next login, if login start is on). While it runs, launchd restarts it after any crash, whoever started it.

The same from Terminal: `./scripts/engine.sh start`, `stop`, `restart`, `status`, `log`, `reload`, and `./scripts/engine.sh login on` or `off`.

## Connecting the app to another Mac's engine

By default the app connects to the engine on the same Mac. **Feral > Settings** sets another address and port. The engine only accepts other Macs when its `controlAddress` in engine.json is `0.0.0.0` (see [The sound card and the patch](03-audio-setup.md)).
