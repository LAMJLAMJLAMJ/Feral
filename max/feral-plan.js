// feral-plan.js: the plan view in FeralTest.maxpat (a jsui).
//
// Draws the speakers and sources as the Feral app's plan does (x to the right, y down, the stage at
// the top) and sends OSC to the engine when you drag a source:
//   /feral/source/{n}/xyz x y z
// It also reads what the engine sends back to subscribers (UDP 9300 in the patch): the speaker
// layout (/feral/speakers, /feral/speaker/{n}) and source moves by cues or by the app.
//
// Messages in:
//   select n            pick source n (for height and orbit)
//   height z            the picked source's height in metres
//   orbit 0/1           move the picked source in a circle (orbitradius r, orbitseconds s, orbitcenter x y)
//   readshow path       read speakers and sources from a .feralshow folder (drop one on the patch)
//   resend              send every source's position again
//   /feral/...          OSC from the engine (from udpreceive)
// Outlets: 0 OSC to udpsend, 1 status text (to a message box), 2 height of the picked source,
// 3 number of the picked source.

autowatch = 1;
inlets = 1;
outlets = 4;

mgraphics.init();
mgraphics.relative_coords = 0;
mgraphics.autofill = 0;

// examples/stage-test.feralshow, drawn until the engine sends its speakers (on subscribing, and
// whenever a speaker is added, moved or removed).
var speakers = [
    { n: 1, name: "Main 1", x: -10.5, y: 0, z: 5 },
    { n: 2, name: "Main 2", x: -7.5, y: 0, z: 5 },
    { n: 3, name: "Main 3", x: -4.5, y: 0, z: 5 },
    { n: 4, name: "Main 4", x: -1.5, y: 0, z: 5 },
    { n: 5, name: "Main 5", x: 1.5, y: 0, z: 5 },
    { n: 6, name: "Main 6", x: 4.5, y: 0, z: 5 },
    { n: 7, name: "Main 7", x: 7.5, y: 0, z: 5 },
    { n: 8, name: "Main 8", x: 10.5, y: 0, z: 5 },
    { n: 9, name: "Front fill 1", x: -6, y: 1, z: 0.5 },
    { n: 10, name: "Front fill 2", x: -2, y: 1, z: 0.5 },
    { n: 11, name: "Front fill 3", x: 2, y: 1, z: 0.5 },
    { n: 12, name: "Front fill 4", x: 6, y: 1, z: 0.5 },
    { n: 13, name: "Delay 1", x: -9, y: 20, z: 5 },
    { n: 14, name: "Delay 2", x: -3, y: 20, z: 5 },
    { n: 15, name: "Delay 3", x: 3, y: 20, z: 5 },
    { n: 16, name: "Delay 4", x: 9, y: 20, z: 5 },
    { n: 17, name: "Overhead 1", x: 0, y: 4, z: 8 },
    { n: 18, name: "Overhead 2", x: 5.657, y: 6.343, z: 8 },
    { n: 19, name: "Overhead 3", x: 8, y: 12, z: 8 },
    { n: 20, name: "Overhead 4", x: 5.657, y: 17.657, z: 8 },
    { n: 21, name: "Overhead 5", x: 0, y: 20, z: 8 },
    { n: 22, name: "Overhead 6", x: -5.657, y: 17.657, z: 8 },
    { n: 23, name: "Overhead 7", x: -8, y: 12, z: 8 },
    { n: 24, name: "Overhead 8", x: -5.657, y: 6.343, z: 8 },
    { n: 25, name: "Sub L", x: -4, y: 0, z: 0 },
    { n: 26, name: "Sub R", x: 4, y: 0, z: 0 }
];
var sources = [
    { n: 1, name: "Test", x: 0, y: 2, z: 1.6 },
    { n: 2, name: "Vox", x: -3, y: 1, z: 1.6 }
];
var colours = [[1, 0.55, 0.2], [0.3, 0.8, 1], [0.6, 1, 0.4], [1, 0.4, 0.8], [1, 0.9, 0.3], [0.7, 0.6, 1]];

var incoming = null;     // a speaker layout arriving from the engine
var fromEngine = false;  // the speakers came from Feral, not the built-in stage-test list
var picked = 0;          // index into sources
var dragging = -1;       // index being dragged, or -1
var view = { x0: -12.5, x1: 12.5, y0: -2, y1: 22 };   // metres shown
var orb = { on: 0, cx: 0, cy: 10, r: 6, seconds: 20, phase: 0 };
var task = new Task(orbitTick, this);
task.interval = 20;      // 50 updates a second

fitView();

// MARK: drawing

function scale() {
    var s = mgraphics.size;
    var k = Math.min(s[0] / (view.x1 - view.x0), s[1] / (view.y1 - view.y0));
    return { k: k, ox: (s[0] - k * (view.x1 - view.x0)) / 2, oy: (s[1] - k * (view.y1 - view.y0)) / 2 };
}

function toPx(x, y) {
    var c = scale();
    return [c.ox + (x - view.x0) * c.k, c.oy + (y - view.y0) * c.k];
}

function fromPx(px, py) {
    var c = scale();
    return [view.x0 + (px - c.ox) / c.k, view.y0 + (py - c.oy) / c.k];
}

function paint() {
    var s = mgraphics.size;
    mgraphics.set_source_rgba(0.11, 0.11, 0.12, 1);
    mgraphics.rectangle(0, 0, s[0], s[1]);
    mgraphics.fill();

    // A 2 m grid, the 0 lines a little brighter.
    var gx, gy, a, b;
    for (gx = Math.ceil(view.x0 / 2) * 2; gx <= view.x1; gx += 2) {
        a = toPx(gx, view.y0); b = toPx(gx, view.y1);
        mgraphics.set_source_rgba(1, 1, 1, gx === 0 ? 0.16 : 0.06);
        mgraphics.move_to(a[0], a[1]); mgraphics.line_to(b[0], b[1]); mgraphics.stroke();
    }
    for (gy = Math.ceil(view.y0 / 2) * 2; gy <= view.y1; gy += 2) {
        a = toPx(view.x0, gy); b = toPx(view.x1, gy);
        mgraphics.set_source_rgba(1, 1, 1, gy === 0 ? 0.16 : 0.06);
        mgraphics.move_to(a[0], a[1]); mgraphics.line_to(b[0], b[1]); mgraphics.stroke();
    }

    mgraphics.select_font_face("Arial");
    mgraphics.set_font_size(10);
    mgraphics.set_source_rgba(1, 1, 1, 0.35);
    a = toPx(0, view.y0);
    mgraphics.move_to(a[0] - 14, a[1] + 12);
    mgraphics.show_text("stage");

    // Speakers: squares, brighter the higher they are, with their number.
    var i, p, sp, h;
    for (i = 0; i < speakers.length; i++) {
        sp = speakers[i];
        p = toPx(sp.x, sp.y);
        h = Math.min(Math.max(sp.z / 10, 0), 1);
        mgraphics.set_source_rgba(0.45 + 0.3 * h, 0.5 + 0.3 * h, 0.6 + 0.4 * h, 1);
        mgraphics.rectangle(p[0] - 5, p[1] - 5, 10, 10);
        mgraphics.fill();
        mgraphics.set_source_rgba(1, 1, 1, 0.55);
        mgraphics.move_to(p[0] + 7, p[1] + 4);
        mgraphics.show_text(String(sp.n));
    }

    // Orbit path.
    if (orb.on) {
        var c = toPx(orb.cx, orb.cy), r = orb.r * scale().k;
        mgraphics.set_source_rgba(1, 1, 1, 0.2);
        mgraphics.ellipse(c[0] - r, c[1] - r, 2 * r, 2 * r);
        mgraphics.stroke();
    }

    // Sources: circles with number and name; the picked one has a ring.
    mgraphics.set_font_size(11);
    var so, col;
    for (i = 0; i < sources.length; i++) {
        so = sources[i];
        p = toPx(so.x, so.y);
        col = colours[(so.n - 1) % colours.length];
        mgraphics.set_source_rgba(col[0], col[1], col[2], 1);
        mgraphics.ellipse(p[0] - 8, p[1] - 8, 16, 16);
        mgraphics.fill();
        if (i === picked) {
            mgraphics.set_source_rgba(1, 1, 1, 0.9);
            mgraphics.set_line_width(2);
            mgraphics.ellipse(p[0] - 12, p[1] - 12, 24, 24);
            mgraphics.stroke();
            mgraphics.set_line_width(1);
        }
        mgraphics.set_source_rgba(0, 0, 0, 1);
        mgraphics.move_to(p[0] - (so.n > 9 ? 6 : 3), p[1] + 4);
        mgraphics.show_text(String(so.n));
        mgraphics.set_source_rgba(1, 1, 1, 0.9);
        mgraphics.move_to(p[0] + 13, p[1] + 4);
        mgraphics.show_text(so.name);
    }

    // The picked source's position along the bottom.
    mgraphics.set_font_size(11);
    mgraphics.set_source_rgba(1, 1, 1, 0.75);
    mgraphics.move_to(8, s[1] - 8);
    if (sources.length) {
        so = sources[picked];
        mgraphics.show_text("source " + so.n + " " + so.name + "   x " + so.x.toFixed(2) + "  y " + so.y.toFixed(2) + "  z " + so.z.toFixed(2) + " m");
    }
}

// MARK: mouse

function onclick(x, y, but, cmd, shift, capslock, option, ctrl) {
    var best = -1, bestD = 16, i, p, d;
    for (i = 0; i < sources.length; i++) {
        p = toPx(sources[i].x, sources[i].y);
        d = Math.sqrt((p[0] - x) * (p[0] - x) + (p[1] - y) * (p[1] - y));
        if (d < bestD) { bestD = d; best = i; }
    }
    if (best >= 0) {
        pick(best);
    } else if (!sources.length) {
        return;
    }
    // Clicking empty space puts the picked source there.
    dragging = picked;
    moveTo(picked, x, y);
}
onclick.local = 1;

function ondrag(x, y, but, cmd, shift, capslock, option, ctrl) {
    if (dragging < 0) return;
    moveTo(dragging, x, y);
    if (!but) dragging = -1;
}
ondrag.local = 1;

function moveTo(i, px, py) {
    var m = fromPx(px, py);
    sources[i].x = Math.round(m[0] * 100) / 100;
    sources[i].y = Math.round(m[1] * 100) / 100;
    sendPosition(i);
    mgraphics.redraw();
}
moveTo.local = 1;

function onresize(w, h) { mgraphics.redraw(); }
onresize.local = 1;

// MARK: messages

function bang() { mgraphics.redraw(); }

function select(n) {
    for (var i = 0; i < sources.length; i++) {
        if (sources[i].n === n) { pick(i); mgraphics.redraw(); return; }
    }
    setStatus("no source " + n + " here yet (the engine sends sources when you subscribe)");
}

function height(z) {
    if (!sources.length) return;
    sources[picked].z = Math.round(z * 100) / 100;
    sendPosition(picked);
    mgraphics.redraw();
}

function orbitradius(r) { orb.r = Math.max(r, 0.1); mgraphics.redraw(); }
function orbitseconds(s) { orb.seconds = Math.max(s, 1); }
function orbitcenter(x, y) { orb.cx = x; orb.cy = y; mgraphics.redraw(); }

function orbit(on) { setOrbit(on); }

function resend() {
    for (var i = 0; i < sources.length; i++) sendPosition(i);
}

function readshow() {
    var path = arrayfromargs(arguments).join(" ");
    if (path.charAt(path.length - 1) !== "/") path += "/";
    var sys = readJSON(path + "system.json");
    var show = readJSON(path + "show.json");
    if (!sys || !sys.speakers) { setStatus("could not read " + path + "system.json"); return; }
    var i, s, list = [];
    for (i = 0; i < sys.speakers.length; i++) {
        s = sys.speakers[i];
        list.push({ n: s.number, name: String(s.name), x: s.position[0], y: s.position[1], z: s.position[2] });
    }
    speakers = list;
    if (show && show.sources) {
        list = [];
        for (i = 0; i < show.sources.length; i++) {
            s = show.sources[i];
            list.push({ n: s.number, name: String(s.name), x: s.position[0], y: s.position[1], z: s.position[2] });
        }
        list.sort(function (a, b) { return a.n - b.n; });
        sources = list;
        picked = 0;
    }
    fitView();
    setStatus("read " + speakers.length + " speakers and " + sources.length + " sources");
    if (sources.length) pick(picked);
    mgraphics.redraw();
}

function readJSON(path) {
    var d = new Dict();
    try { d.import_json(path); } catch (e) { return null; }
    try { return JSON.parse(d.stringify()); } catch (e2) { return null; }
}
readJSON.local = 1;

// OSC from the engine (udpreceive).
function anything() {
    var args = arrayfromargs(arguments);
    var addr = messagename;
    var p = String(addr).split("/");   // ["", "feral", "source", "1", "xyz"]
    if (p[1] !== "feral") return;
    if (p[2] === "speakers" && p.length === 3) {
        // The engine's whole layout follows: one /feral/speaker/{n} for each.
        incoming = { expected: args.length ? args[0] : 0, list: [] };
        if (incoming.expected === 0) takeSpeakers();
    } else if (p[2] === "speaker" && p.length === 4 && args.length >= 3) {
        var sp = { n: parseInt(p[3], 10), name: args.length > 3 ? String(args[3]) : "", x: args[0], y: args[1], z: args[2] };
        if (incoming) {
            incoming.list.push(sp);
            if (incoming.list.length >= incoming.expected) takeSpeakers();
        } else {
            var k = speakerIndex(sp.n);
            if (k < 0) speakers.push(sp); else speakers[k] = sp;
            mgraphics.redraw();
        }
    } else if (p[2] === "source" && p[4] === "xyz" && args.length >= 3) {
        var n = parseInt(p[3], 10), i = indexOf(n);
        if (i < 0) {
            sources.push({ n: n, name: "", x: args[0], y: args[1], z: args[2] });
            sources.sort(function (a, b) { return a.n - b.n; });
            i = indexOf(n);
            if (sources.length === 1) pick(0);
        } else if (i === dragging || (orb.on && i === picked)) {
            return;   // we're moving it; the engine is only echoing us
        } else {
            sources[i].x = args[0]; sources[i].y = args[1]; sources[i].z = args[2];
        }
        if (i === picked) outlet(2, "set", sources[i].z);
        mgraphics.redraw();
    } else if (p[2] === "cue" && p[3] === "current") {
        setStatus("current cue: " + (args[0] === "" || args[0] === undefined ? "none" : args.join(" ")));
    } else if (p[2] === "pong") {
        setStatus("engine answered the ping");
    } else if (p[2] === "error") {
        setStatus("engine error: " + args.join(" "));
        post("Feral: " + args.join(" ") + "\n");
    }
}

// MARK: helpers

function takeSpeakers() {
    speakers = incoming.list;
    incoming = null;
    fromEngine = true;
    fitView();
    setStatus(speakers.length + " speakers from Feral");
    mgraphics.redraw();
}
takeSpeakers.local = 1;

function speakerIndex(n) {
    for (var i = 0; i < speakers.length; i++) if (speakers[i].n === n) return i;
    return -1;
}
speakerIndex.local = 1;

function setOrbit(on) {
    orb.on = on ? 1 : 0;
    if (orb.on && sources.length) {
        var s = sources[picked];
        orb.phase = Math.atan2(s.y - orb.cy, s.x - orb.cx);
        task.repeat();
    } else {
        task.cancel();
    }
    mgraphics.redraw();
}
setOrbit.local = 1;

function orbitTick() {
    if (!orb.on || !sources.length) return;
    orb.phase += 2 * Math.PI * (task.interval / 1000) / orb.seconds;
    var s = sources[picked];
    s.x = Math.round((orb.cx + orb.r * Math.cos(orb.phase)) * 100) / 100;
    s.y = Math.round((orb.cy + orb.r * Math.sin(orb.phase)) * 100) / 100;
    sendPosition(picked);
    mgraphics.redraw();
}
orbitTick.local = 1;

function pick(i) {
    if (orb.on && i !== picked) setOrbit(0);
    picked = i;
    outlet(3, "set", sources[i].n);
    outlet(2, "set", sources[i].z);
}
pick.local = 1;

function indexOf(n) {
    for (var i = 0; i < sources.length; i++) if (sources[i].n === n) return i;
    return -1;
}
indexOf.local = 1;

function sendPosition(i) {
    var s = sources[i];
    outlet(0, "/feral/source/" + s.n + "/xyz", s.x, s.y, s.z);
}
sendPosition.local = 1;

function setStatus(text) {
    outlet(1, "set", text);
}
setStatus.local = 1;

function fitView() {
    var x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9, i, s;
    for (i = 0; i < speakers.length; i++) {
        s = speakers[i];
        x0 = Math.min(x0, s.x); x1 = Math.max(x1, s.x);
        y0 = Math.min(y0, s.y); y1 = Math.max(y1, s.y);
    }
    if (x0 > x1) return;
    view = { x0: x0 - 2, x1: x1 + 2, y0: y0 - 2, y1: y1 + 2 };
    orb.cx = Math.round((x0 + x1) / 2 * 100) / 100;
    orb.cy = Math.round((y0 + y1) / 2 * 100) / 100;
}
fitView.local = 1;
