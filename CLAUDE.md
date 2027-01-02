# Notes for Claude working on Feral

## Keep the user manual current

`docs/manual/` is the user manual (a guide for the person running Feral; the README stays the technical reference). Any pull request that adds, removes or changes something a user sees or does (a control, a window, a menu item, a label, a shortcut, a default, a Terminal command, an engine.json key) must, in the same pull request:

1. Update the manual page that covers it (see `docs/manual/README.md` for the list), or add a page and link it from the contents there. Use the labels exactly as the SwiftUI code shows them.
2. If it changes the signal path (a new processing stage, bus, fader or routing), update the diagrams in `docs/manual/18-signal-flow.md` (Mermaid; GitHub draws them).
3. Add one line at the top of `docs/manual/changes.md`, under the current month: the feature, the PR number, and a link to the page.

Keep the manual's style: plain sentences, what to click and what happens, Terminal examples that start with `cd ~/Documents/GitHub/Feral`. Leave formulas and internals to the README.
