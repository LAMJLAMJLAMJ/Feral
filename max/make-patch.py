#!/usr/bin/env python3
"""Writes FeralTest.maxpat, the Max test patch for Feral on BlackHole 64ch.

Run `python3 max/make-patch.py` after changing it. The patch is plain Max JSON; this script only
saves laying it out by hand. The patch opens in presentation mode, which shows the controls only;
View > Presentation (Option-Command-E) toggles to the wiring.
"""
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))

boxes, lines = [], []
_n = [0]

# Inlet and outlet counts of the objects used here (Max recounts them when it opens the patch).
IO = {
    "pink~": (1, ["signal"]), "cycle~": (2, ["signal"]), "train~": (3, ["signal"]),
    "*~": (2, ["signal"]), "line~": (2, ["signal", "bang"]), "dbtoa": (1, [""]),
    "sfplay~": (2, ["signal", "signal", "bang"]), "loadmess": (1, [""]), "loadbang": (1, ["bang"]),
    "delay": (2, ["bang"]), "prepend": (1, [""]), "udpsend": (1, []), "udpreceive": (1, [""]),
    "sel": (2, ["bang", ""]), "+": (2, ["int"]),
}


def add(box, shown):
    _n[0] += 1
    box["id"] = "obj-%d" % _n[0]
    if shown:
        box["presentation"] = 1
        box["presentation_rect"] = list(box["patching_rect"])
    boxes.append({"box": box})
    return box["id"]


def obj(text, x, y, w=None):
    """An object box: wiring, shown only in the patching view."""
    name, args = text.split()[0], text.split()[1:]
    if name == "adc~":
        ins, outs = 1, ["signal"] * len(args)
    elif name == "dac~":
        ins, outs = len(args), []
    elif name == "selector~":
        ins, outs = int(args[0]) + 1, ["signal"]
    elif name == "gate~":
        ins, outs = 2, ["signal"] * int(args[0])
    elif name == "t":
        ins, outs = 1, ["int" if a == "i" else "" for a in args]
    elif name == "pack":
        ins, outs = len(args), [""]
    else:
        ins, outs = IO[name]
    return add({"maxclass": "newobj", "text": text, "numinlets": ins, "numoutlets": len(outs),
                "outlettype": outs, "patching_rect": [x, y, w or max(40, 7 * len(text) + 14), 22]}, False)


def msg(text, x, y, w=None, shown=False):
    """A message box; `shown` ones are buttons in the presentation."""
    return add({"maxclass": "message", "text": text, "numinlets": 2, "numoutlets": 1, "outlettype": [""],
                "patching_rect": [x, y, w or max(30, 7 * len(text) + 12), 22]}, shown)


def comment(text, x, y, w=200, size=11, bold=False, lines_=1):
    b = {"maxclass": "comment", "text": text, "numinlets": 1, "numoutlets": 0, "fontsize": size,
         "patching_rect": [x, y, w, 6 + int(size * 1.35) * lines_]}
    if bold:
        b["fontface"] = 1
    if lines_ > 1:
        b["linecount"] = lines_
    return add(b, True)


def heading(text, x, y, w=400):
    return comment(text, x, y, w, 13, True)


def _num(cls, x, y, lo, hi, w):
    b = {"maxclass": cls, "numinlets": 1, "numoutlets": 2, "outlettype": ["", "bang"],
         "parameter_enable": 0, "patching_rect": [x, y, w, 22]}
    if cls == "flonum":
        b["format"] = 6
    if lo is not None:
        b["minimum"] = lo
    if hi is not None:
        b["maximum"] = hi
    return add(b, True)


def flonum(x, y, lo=None, hi=None, w=56):
    return _num("flonum", x, y, lo, hi, w)


def number(x, y, lo=None, hi=None, w=50):
    return _num("number", x, y, lo, hi, w)


def toggle(x, y):
    return add({"maxclass": "toggle", "numinlets": 1, "numoutlets": 1, "outlettype": ["int"],
                "parameter_enable": 0, "patching_rect": [x, y, 22, 22]}, True)


def umenu(items, x, y, w=120):
    flat = []
    for i, it in enumerate(items):
        flat += ([","] if i else []) + [it]
    return add({"maxclass": "umenu", "items": flat, "numinlets": 1, "numoutlets": 3,
                "outlettype": ["int", "", ""], "parameter_enable": 0, "patching_rect": [x, y, w, 22]}, True)


def meter(x, y, w=14, h=90):
    return add({"maxclass": "meter~", "numinlets": 1, "numoutlets": 1, "outlettype": ["float"],
                "patching_rect": [x, y, w, h]}, True)


def panel(x, y, w, h, rgb):
    return add({"maxclass": "panel", "numinlets": 1, "numoutlets": 0, "background": 1,
                "bgcolor": rgb + [1.0], "rounded": 8, "border": 0, "patching_rect": [x, y, w, h]}, True)


def wire(a, ao, b, bi=0):
    lines.append({"patchline": {"source": [a, ao], "destination": [b, bi]}})


def osc(text, x, y, w=None, source=None, shown=False):
    """A message box that goes to the engine, fed by `source` if given."""
    m = msg(text, x, y, w, shown)
    if source:
        wire(source, 0, m)
    wire(m, 0, UDP)
    return m


def initial(target, value, x, y, send=False):
    """The box's value when the patch opens: shown only, or also sent on."""
    m = obj(("loadmess %s" if send else "loadmess set %s") % value, x, y)
    wire(m, 0, target)


W, H = 1440, 1080

# The OSC link, used by everything below.
UDP = obj("udpsend 127.0.0.1 9200", 450, 640)
RECV = obj("udpreceive 9300", 640, 640)

# MARK: Header and 1. Test sources

panel(10, 10, 410, 520, [0.2, 0.23, 0.27])
comment("Feral test patch (BlackHole 64ch)", 20, 16, 390, 16, True)
comment("Audio on:", 20, 50, 60)
add({"maxclass": "ezdac~", "numinlets": 2, "numoutlets": 0, "patching_rect": [80, 42, 36, 36]}, True)
comment("Max's audio device: the Feral Max aggregate (BlackHole 64ch first, then your headphones), 48 kHz.",
        125, 44, 285, 11, lines_=2)

heading("1. Test sources into Feral inputs (1 to 32)", 20, 90, 390)
comment("click every (ms)", 20, 118, 95)
click_ms = flonum(115, 116, 5, 5000, 52)
initial(click_ms, "500", 115, 600, send=True)
comment("file:", 200, 118, 30)
open_m = msg("open", 232, 116, 44, shown=True)
play = toggle(282, 116)
comment("play (loops)", 308, 118, 90)
SF = obj("sfplay~ 2", 232, 600, 80)
wire(open_m, 0, SF)
wire(play, 0, SF)
loop = obj("loadmess loop 1", 320, 600)
wire(loop, 0, SF)

DAC = obj("dac~ " + " ".join(str(c) for c in range(1, 33)), 20, 890, 400)

SIGNALS = ["off", "pink noise", "sine", "clicks", "file left", "file right"]
for k in range(2):
    x0, y0 = 20 + k * 200, 170
    comment("Test source %d" % (k + 1), x0, y0, 120, 12, True)
    comment("to Feral input", x0, y0 + 118, 90)
    dest = number(x0 + 95, y0 + 116, 1, 32, 50)
    initial(dest, str(k + 1), x0 + 250, 630, send=True)
    menu = umenu(SIGNALS, x0, y0 + 26, 120)
    initial(menu, "0", x0, 630, send=True)
    comment("sine Hz", x0, y0 + 58, 55)
    hz = flonum(x0 + 60, y0 + 56, 20, 20000, 60)
    initial(hz, str(440 if k == 0 else 660), x0, 655, send=True)
    comment("level dB", x0, y0 + 88, 55)
    gain_db = flonum(x0 + 60, y0 + 86, -90, 0, 60)
    initial(gain_db, "-20", x0, 680, send=True)
    pink = obj("pink~", x0, 710)
    sine = obj("cycle~", x0 + 50, 710)
    wire(hz, 0, sine)
    clicks = obj("train~ 500 0.002", x0 + 106, 710, 90)
    wire(click_ms, 0, clicks)
    sel = obj("selector~ 5", x0, 740, 130)
    wire(menu, 0, sel)
    for i, src in enumerate([pink, sine, clicks]):
        wire(src, 0, sel, i + 1)
    wire(SF, 0, sel, 4)
    wire(SF, 1, sel, 5)
    to_amp = obj("dbtoa", x0, 770)
    wire(gain_db, 0, to_amp)
    ramp_m = msg("$1 20", x0 + 50, 770)
    wire(to_amp, 0, ramp_m)
    ramp = obj("line~", x0 + 100, 770)
    wire(ramp_m, 0, ramp)
    amp = obj("*~", x0, 800, 60)
    wire(sel, 0, amp)
    wire(ramp, 0, amp, 1)
    wire(amp, 0, meter(x0 + 150, y0 + 26, 16, 82))
    # To the Feral input picked (1 to 32; BlackHole 33 and up are Feral's outputs).
    route = obj("gate~ 32", x0, 830, 90)
    wire(dest, 0, route)
    wire(amp, 0, route, 1)
    for c in range(32):
        wire(route, c, DAC, c)

comment("Pick a signal and the Feral input it feeds (two on the same input add up). "
        "Feral's inputs are not limited, so keep the level low. "
        "Max must play nothing else on channels 33-60 (BlackHole would add it into the meters).",
        20, 318, 390, 11, lines_=4)
comment("File: open a sound file, tick play; file left/right are its two channels.", 20, 384, 390, 11)

# MARK: 2. Plan and engine

panel(430, 10, 560, 520, [0.2, 0.24, 0.22])
heading("2. Plan: drag a source (or click to put the picked one there)", 440, 16, 540)
PLAN = add({"maxclass": "jsui", "filename": "feral-plan.js", "numinlets": 1, "numoutlets": 4,
            "outlettype": ["", "", "", ""], "parameter_enable": 0, "jsarguments": [],
            "patching_rect": [440, 42, 360, 330]}, True)
wire(PLAN, 0, UDP)
wire(RECV, 0, PLAN)

cx = 812
comment("picked source", cx, 44, 90)
src_n = number(cx + 95, 42, 1, 128, 70)
wire(PLAN, 3, src_n)
sel_m = msg("select $1", 820, 600)
wire(src_n, 0, sel_m)
wire(sel_m, 0, PLAN)

comment("height m", cx, 74, 90)
z = flonum(cx + 95, 72, -5, 30, 70)
wire(PLAN, 2, z)
z_m = msg("height $1", 820, 625)
wire(z, 0, z_m)
wire(z_m, 0, PLAN)

comment("orbit", cx, 112, 90)
orb = toggle(cx + 95, 110)
orb_m = msg("orbit $1", 820, 650)
wire(orb, 0, orb_m)
wire(orb_m, 0, PLAN)
comment("radius m", cx, 140, 90)
orb_r = flonum(cx + 95, 138, 0.1, 50, 70)
orb_rm = msg("orbitradius $1", 820, 675)
wire(orb_r, 0, orb_rm)
wire(orb_rm, 0, PLAN)
initial(orb_r, "6", 940, 675, send=True)
comment("seconds / turn", cx, 168, 95)
orb_s = flonum(cx + 95, 166, 1, 600, 70)
orb_sm = msg("orbitseconds $1", 820, 700)
wire(orb_s, 0, orb_sm)
wire(orb_sm, 0, PLAN)
initial(orb_s, "20", 940, 700, send=True)

resend = msg("resend", cx, 204, 56, shown=True)
wire(resend, 0, PLAN)
comment("send all positions again", cx + 62, 206, 110)

drop = add({"maxclass": "dropfile", "numinlets": 1, "numoutlets": 2, "outlettype": ["", ""],
            "patching_rect": [cx, 240, 168, 40]}, True)
comment("Speakers come from Feral when the patch subscribes. Without the engine, drop a .feralshow on the box above.", cx, 284, 170, 10, lines_=3)
drop_m = obj("prepend readshow", 820, 725)
wire(drop, 0, drop_m)
wire(drop_m, 0, PLAN)

comment("Engine:", 440, 386, 50, 12, True)
osc("/feral/ping", 494, 384, 80, shown=True)
osc("/feral/go", 580, 384, 70, shown=True)
osc("/feral/stop", 656, 384, 80, shown=True)
sub = osc("/feral/subscribe 9300", 742, 384, 150, shown=True)
sub_d = obj("delay 500", 640, 600)
wire(obj("loadbang", 640, 575), 0, sub_d)
wire(sub_d, 0, sub)
status = msg("", 440, 416, 540, shown=True)
wire(PLAN, 1, status)
comment("The line above shows the current cue. Subscribe (done when the patch opens; again after an engine "
        "restart) makes the engine send its speakers, source moves and the cue to port 9300. Ping answers and errors show in "
        "Feral's Window > Control monitor.", 440, 446, 540, 10, lines_=3)

# MARK: 3. Sources

panel(1000, 10, 430, 520, [0.25, 0.22, 0.2])
heading("3. Sources (OSC)", 1010, 16, 410)
for k in range(2):
    n = k + 1
    x0, y0 = 1010 + k * 210, 46
    gx = 1000 + k * 220    # where this source's wiring sits in the patching view
    comment("Source %d" % n, x0, y0, 120, 12, True)
    comment("gain dB", x0, y0 + 28, 80)
    g = flonum(x0 + 85, y0 + 26, -90, 12, 60)
    initial(g, "0", gx, 760)
    osc("/feral/source/%d/gain $1" % n, gx, 785, None, g)
    comment("mute", x0, y0 + 56, 80)
    mt = toggle(x0 + 85, y0 + 54)
    osc("/feral/source/%d/mute $1" % n, gx, 810, None, mt)
    comment("room", x0, y0 + 86, 40)
    for j, label in enumerate(["1", "2", "off"]):
        osc("/feral/source/%d/room %s" % (n, label), x0 + 40, y0 + 84 + j * 26, 155, shown=True)
    comment("reverb send dB", x0, y0 + 166, 85)
    rs = flonum(x0 + 85, y0 + 164, -90, 12, 60)
    initial(rs, "0", gx, 835)
    osc("/feral/source/%d/reverb $1" % n, gx, 860, None, rs)
    comment("early reflections", x0, y0 + 194, 85)
    er = toggle(x0 + 85, y0 + 192)
    ers = obj("sel 0", gx, 885)
    wire(er, 0, ers)
    wire(ers, 0, osc("/feral/source/%d/early off" % n, gx, 910))
    wire(ers, 1, osc("/feral/source/%d/early 0" % n, gx, 935))
    osc("/feral/source/%d/release" % n, x0, y0 + 224, 195, shown=True)

comment("Room, reverb and early reflections need a room: add Room 1 (and 2) in Feral's sidebar > Rooms first, "
        "or the engine refuses them (the Control monitor says why). Release hands a source back to cues; "
        "the plan, gain and room messages take it over.",
        1010, 310, 410, 11, lines_=4)
comment("Early reflections tick: on at 0 dB, off when unticked.", 1010, 380, 410, 11)

# MARK: 4. Outputs and headphones

panel(10, 540, 1420, 290, [0.21, 0.21, 0.24])
heading("4. Feral's outputs 1-26 (BlackHole 33-58) and the binaural monitor (59-60)", 20, 546, 700)
ADC = obj("adc~ " + " ".join(str(c) for c in range(33, 61)), 20, 1000, 1150)
for i in range(26):
    x = 20 + i * 40
    wire(ADC, i, meter(x + 12, 580, 16, 160))
    comment(str(i + 1), x + 10, 744, 26, 11)
for j, side in enumerate(["L", "R"]):
    wire(ADC, 26 + j, meter(1080 + j * 26, 580, 16, 160))
    comment(side, 1083 + j * 26, 744, 20, 11)
comment("Binaural", 1072, 762, 60, 9)

hx = 1160
gy = 1040    # the headphone wiring in the patching view
comment("Headphones hear", hx, 580, 150, 12, True)
listen = umenu(["Binaural (59-60)"] + ["Output %d" % (i + 1) for i in range(26)], hx, 602, 170)
initial(listen, "0", 20, gy, send=True)
plus = obj("+ 1", 20, gy + 25)
wire(listen, 0, plus)
selL = obj("selector~ 27 1", 20, gy + 50, 110)
selR = obj("selector~ 27 1", 140, gy + 50, 110)
wire(plus, 0, selL)
wire(plus, 0, selR)
wire(ADC, 26, selL, 1)
wire(ADC, 27, selR, 1)
for i in range(26):
    wire(ADC, i, selL, i + 2)
    wire(ADC, i, selR, i + 2)
comment("level dB", hx, 638, 80)
hp_db = flonum(hx + 110, 636, -90, 12, 60)
initial(hp_db, "0", 280, gy, send=True)
hp_amp = obj("dbtoa", 280, gy + 25)
wire(hp_db, 0, hp_amp)
hp_rm = msg("$1 20", 330, gy + 25)
wire(hp_amp, 0, hp_rm)
hp_ramp = obj("line~", 380, gy + 25)
wire(hp_rm, 0, hp_ramp)
ampL = obj("*~", 20, gy + 80, 50)
ampR = obj("*~", 140, gy + 80, 50)
wire(selL, 0, ampL)
wire(selR, 0, ampR)
wire(hp_ramp, 0, ampL, 1)
wire(hp_ramp, 0, ampR, 1)
HP = obj("dac~ 65 66", 20, gy + 140, 170)
wire(ampL, 0, HP, 0)
wire(ampR, 0, HP, 1)
comment("headphones on", hx, 668, 100)
hp_ch = number(hx + 110, 666, 3, 512, 60)
initial(hp_ch, "65", 480, gy)
comment("and the next channel of the aggregate", hx, 692, 250, 10)
hp_t = obj("t i i", 480, gy + 25, 40)
hp_p1 = obj("+ 1", 530, gy + 50, 36)
hp_pk = obj("pack i i", 480, gy + 80, 60)
hp_set = msg("set $1 $2", 480, gy + 110)
wire(hp_ch, 0, hp_t)
wire(hp_t, 0, hp_pk, 0)
wire(hp_t, 1, hp_p1)
wire(hp_p1, 0, hp_pk, 1)
wire(hp_pk, 0, hp_set)
wire(hp_set, 0, HP)
comment("Binaural needs Feral's Audio > Patch > Outputs: Binaural L and R on card outputs 59 and 60. "
        "Pick an output above to hear one speaker feed on both ears.", hx, 716, 260, 10, lines_=4)

# MARK: 5. Rooms

PRESETS = ["studio", "club", "theatre", "hall", "arena", "cathedral"]
ROOM_PARAMS = [("decay s", "decay", 0.1, 30, "2.2"), ("tail level dB", "level", -90, 12, "0"),
               ("early level dB", "early", -90, 12, "0"), ("pre-delay ms", "predelay", 0, 500, "15"),
               ("absorption 0-1", "absorption", 0, 1, "0.25")]

panel(10, 840, 1420, 230, [0.25, 0.22, 0.2])
heading("5. Reverb rooms (OSC)", 20, 846, 400)
for k in range(2):
    n = k + 1
    x0, y0 = 20 + k * 420, 876
    gx = 700 + k * 260    # this room's wiring in the patching view
    comment("Room %d" % n, x0, y0, 80, 12, True)
    for j, (label, key, lo, hi, init) in enumerate(ROOM_PARAMS):
        y = y0 + 26 + j * 26
        comment(label, x0, y + 2, 95)
        f = flonum(x0 + 95, y, lo, hi, 60)
        initial(f, init, gx, 1100 + j * 50)
        osc("/feral/room/%d/%s $1" % (n, key), gx, 1125 + j * 50, None, f)
    y = y0 + 26 + len(ROOM_PARAMS) * 26
    comment("mute", x0, y + 2, 95)
    osc("/feral/room/%d/mute $1" % n, gx, 1350, None, toggle(x0 + 95, y))
    comment("preset", x0 + 190, y0 + 28, 60)
    for j, p in enumerate(PRESETS):
        osc("/feral/room/%d/preset %s" % (n, p), x0 + 190 + (j % 2) * 105, y0 + 50 + (j // 2) * 26, 100, shown=True)
comment("A preset sets the room's size, decay, walls and pre-delay at once; the numbers change one thing "
        "(they start at the hall preset's values, not the show's). Rooms by number, as the app shows them.",
        860, 876, 400, 11, lines_=4)

patch = {
    "patcher": {
        "fileversion": 1,
        "appversion": {"major": 8, "minor": 6, "revision": 0, "architecture": "x64", "modernui": 1},
        "classnamespace": "box",
        "rect": [40, 60, W, H],
        "bglocked": 0,
        "openinpresentation": 1,
        "default_fontsize": 12.0,
        "default_fontface": 0,
        "default_fontname": "Arial",
        "gridonopen": 1,
        "gridsize": [15.0, 15.0],
        "gridsnaponopen": 1,
        "toolbarvisible": 1,
        "description": "Feral test patch for BlackHole 64ch",
        "boxes": boxes,
        "lines": lines,
    }
}

with open(os.path.join(HERE, "FeralTest.maxpat"), "w") as f:
    json.dump(patch, f, indent=1)
print("wrote FeralTest.maxpat: %d boxes, %d lines" % (len(boxes), len(lines)))
