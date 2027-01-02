# TiMax mode: Robin Plus

**Robin Plus** is an output group algorithm modelled on how TiMax works: a level and delay for every speaker, worked out live from the source's position, with no image definitions to program.

## How it differs from Delay

A **Delay** group times every speaker as if someone sat right behind it on the line from the source. **Robin Plus** looks at where people really sit, the **audience areas**, and gives each speaker the least delay that still keeps it from arriving before the source's own sound at any seat, plus the precedence. So high mains, side and rear speakers that nobody sits behind play earlier, and delay speakers with seats behind them keep their full delay. With no audience areas, Robin Plus is exactly Delay.

Levels work as in Delay (roll-off from the source's distance), changed by speaker sets (below).

## Setting it up

1. Make an output group (or pick one) and set its **Algorithm** to **Robin Plus**.
2. In its inspector, under **Audience areas**, press **Add audience area**. Type its corners in metres, in order round the area (**Add corner** for more). Each corner's z is ear height, so raked seating gets higher z at the back. **Delete area** removes one.
3. The areas are drawn on the plan. They belong to the system (like the speakers), not to one group.

## Speaker sets

Like TiMax's speaker types: settings Robin Plus applies to every speaker in a set. In the group's inspector, **Add speaker set**, give it a name, and put speakers in it (**All *group* speakers**, **None**, or pick the **Set** in each speaker's row).

- **Distance**: dB per doubling of the source's distance, in place of the group's roll-off (**Distance: the group's roll-off** uses the group's).
- **Angle**: dB quieter per degree between the source and the speaker, seen from the listener.
- **Mix-minus** (metres): a source closer than this to one of the set's speakers is not played through that speaker, so a live instrument plays through every other speaker but not the ones right by it, against feedback. 0 is off.
- **Over-delay** (ms): extra delay on the set's speakers beyond the calculated one, to help the image.
- **Delete set**.

## Turning the calculation off

- **Calculate delays** off: no calculated delays, only the over-delays.
- **Calculate levels** off: every speaker at the **Fixed level**, plus its trim in the group.

## The Taps window

**Window > Taps (level and delay per output)** (⌥⌘L). One source's level and delay to every output it plays through, from every group whatever its algorithm (and the LFE), updated live as it moves. ← and → step through the sources. Use it for checking and debugging, like TiMax's per-output level and delay view.

`swift run -c release feral-cli taps` prints the same for every source in Terminal.
