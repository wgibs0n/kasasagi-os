import QtQuick
import Quickshell
import Quickshell.Io

// Display organizer (Super+Shift+D, `qs ipc call displays toggle`). Logic only; the look is
// DisplaysScreen.qml (it gets this as `org`), the board DisplayBoard.qml.
// Keys in onKey(): H J K L pick, Enter lifts / drops, R rotates, M / N mode, + / - scale, D power, A apply (reverts
// after 15 s unless kept). Apply goes through `niri msg output`, which lasts until niri reloads its config.
// Kept layouts go to ~/.local/state/kasasagi/layouts.json, one per set of connected monitors (kasasagi/layouts.py, so home
// and work each keep theirs), and the one in use to outputs.kdl beside it, which niri/config.kdl includes (by make,
// model and serial). The shell runs `layouts.py sync` at startup and when the monitors change, so plugging in at the
// other place brings back its layout.
Scope {
    id: root
    property bool open: false

    readonly property int cell: 320
    readonly property var scales: [1, 1.2, 1.25, 1.5, 1.6, 1.75, 2, 2.5, 3]
    // [{ name, desc, modes: ["1920x1080@60.00"], mode, scale, transform, x, y, off }]
    property var mons: []
    // as it stands, for cancel / revert
    property var saved: []
    property int sel: 0
    property bool carrying: false
    property var lifted: null          // the carried monitor as it was, for Esc
    property int confirm: 0            // seconds left to keep an applied layout; 0 none
    readonly property string layouts: Quickshell.env("HOME") + "/.config/kasasagi/layouts.py"

    IpcHandler {
        target: "displays"
        function toggle(): void {
            root.open = !root.open;
        }
    }

    onOpenChanged: {
        if (open) {
            Sound.play("click");
            carrying = false;
            // closed and opened again while an applied layout waits to be kept: the countdown goes on (Enter keeps)
            // instead of the applied layout staying live but never written
            if (confirm > 0)
                return;
            query.running = true;
        }
    }

    // ---------------------------------------------------------------- the monitors
    // niri msg --json outputs: { "DP-2": { name, make, model, serial, modes: [{ width, height, refresh_rate (mHz),
    // is_preferred }], current_mode, logical: { x, y, scale, transform } } }; an off output has no current mode and
    // no logical part
    Process {
        id: query
        command: ["niri", "msg", "--json", "outputs"]
        stdout: StdioCollector {
            onStreamFinished: {
                let outs = {};
                try {
                    outs = JSON.parse(text) || {};
                } catch (e) {}
                const mode = md => md.width + "x" + md.height + "@" + (md.refresh_rate / 1000).toFixed(3);
                const turns = { "Normal": 0, "90": 1, "180": 2, "270": 3 };
                const ms = Object.values(outs).sort((a, b) => a.name.localeCompare(b.name)).map(o => {
                    const all = o.modes || [], lg = o.logical, cur = o.current_mode;
                    const on = !!lg && cur !== null && cur !== undefined && !!all[cur];
                    const pref = all.find(md => md.is_preferred) || all[0];
                    return {
                        name: o.name,
                        off: !on,
                        desc: [o.make, o.model, o.serial].filter(v => v).join(" "),
                        make: o.make || "",
                        model: o.model || "",
                        modes: all.map(mode).filter((v, k, list) => list.indexOf(v) === k),
                        // an off monitor has no mode: its preferred one
                        mode: on ? mode(all[cur]) : pref ? mode(pref) : "1920x1080@60.000",
                        scale: lg ? lg.scale : 1,
                        transform: lg ? turns[lg.transform] ?? 0 : 0,
                        x: lg ? lg.x : 0,
                        y: lg ? lg.y : 0
                    };
                });
                root.mons = ms;
                root.saved = JSON.parse(JSON.stringify(ms));
                root.sel = Math.max(0, Math.min(root.sel, ms.length - 1));
            }
        }
    }

    function lit(list) {
        return (list || mons).filter(m => !m.off);
    }
    // never the last one on
    function togglePower() {
        const m = mons[sel];
        if (!m)
            return;
        if (m.off) {
            change(sel, x => x.off = false);
            settle(sel);
            Sound.play("knob");
            return;
        }
        const rest = lit().filter(o => o.name !== m.name);
        if (!rest.length) {
            Sound.play("error");
            return;
        }
        change(sel, x => x.off = true);
        Sound.play("knob");
    }
    // the focused screen, unless that one's being turned off
    readonly property var home: {
        const offs = mons.filter(m => m.off).map(m => m.name);
        const f = Theme.focusedScreen;
        if (f && !offs.includes(f.name))
            return f;
        return Quickshell.screens.find(s => !offs.includes(s.name)) ?? f;
    }

    function brand(m) {
        const t = ((m.make || m.desc || "") + "").toUpperCase();
        const known = [["ASUS", "ASUS"], ["INNOLUX", "INNOLUX"], ["CHIMEI", "INNOLUX"], ["DELL", "DELL"], ["LG ", "LG"], ["GOLDSTAR", "LG"],
                       ["SAMSUNG", "SAMSUNG"], ["BENQ", "BENQ"], ["AOC", "AOC"], ["ACER", "ACER"], ["LENOVO", "LENOVO"], ["BOE", "BOE"],
                       ["AU OPTRONICS", "AUO"], ["SHARP", "SHARP"], ["HEWLETT", "HP"], ["HP ", "HP"], ["GIGA", "GIGABYTE"], ["MSI", "MSI"],
                       ["MICRO-STAR", "MSI"], ["PHILIPS", "PHILIPS"], ["VIEWSONIC", "VIEWSONIC"], ["IIYAMA", "IIYAMA"], ["EIZO", "EIZO"],
                       ["APPLE", "APPLE"], ["SONY", "SONY"], ["RED HAT", "QEMU"], ["QEMU", "QEMU"]];
        const k = known.find(p => t.includes(p[0]));
        return k ? k[1] : (t.split(/\s+/)[0] || "DISPLAY").slice(0, 9);
    }
    // the maker once (a Dell's model already reads "DELL P2219H")
    function makeModel(m) {
        const b = brand(m), mo = (m.model || "").trim();
        return !mo ? b : mo.toUpperCase().startsWith(b) ? mo.toUpperCase() : b + " " + mo.toUpperCase();
    }
    // laptop or VM panel
    function builtin(m) {
        return /^(eDP|LVDS|DSI)/.test(m.name);
    }
    function aspect(m) {
        const r = m.mode.match(/^(\d+)x(\d+)/), g = (a, b) => b ? g(b, a % b) : a;
        const w = Number(r[1]), h = Number(r[2]), d = g(w, h);
        const a = w / d + ":" + h / d;
        return a === "8:5" ? "16:10" : a === "64:27" || a === "43:18" ? "21:9" : a;
    }

    // logical: mode over scale, swapped for 90° / 270°
    function dims(m) {
        const r = m.mode.match(/^(\d+)x(\d+)/);
        let w = Math.round(Number(r[1]) / m.scale), h = Math.round(Number(r[2]) / m.scale);
        return m.transform % 2 ? { w: h, h: w } : { w: w, h: h };
    }
    function rect(m) {
        const d = dims(m);
        return { x: m.x, y: m.y, w: d.w, h: d.h };
    }
    function overlaps(a, b) {
        return a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;
    }
    function touches(a, b) {
        const vy = Math.min(a.y + a.h, b.y + b.h) - Math.max(a.y, b.y);
        const vx = Math.min(a.x + a.w, b.x + b.w) - Math.max(a.x, b.x);
        return ((a.x + a.w === b.x || b.x + b.w === a.x) && vy > 0) || ((a.y + a.h === b.y || b.y + b.h === a.y) && vx > 0);
    }
    function clamp(v, lo, hi) {
        return Math.max(lo, Math.min(hi, v));
    }

    // where it is if it overlaps nothing, else the nearest free spot along a neighbour's edge
    function settle(i) {
        const ms = mons.slice();
        const m = Object.assign({}, ms[i]);
        const R = rect(m);
        const others = ms.filter((o, k) => k !== i && !o.off).map(rect);
        if (!others.length)
            return;
        const free = r => !others.some(o => overlaps(r, o));
        if (free(R))
            return;
        let best = null, bd = Infinity;
        for (const O of others) {
            const ys = clamp(R.y, O.y - R.h + 1, O.y + O.h - 1), xs = clamp(R.x, O.x - R.w + 1, O.x + O.w - 1);
            for (const c of [{ x: O.x + O.w, y: ys }, { x: O.x - R.w, y: ys }, { x: xs, y: O.y + O.h }, { x: xs, y: O.y - R.h }]) {
                const r = { x: c.x, y: c.y, w: R.w, h: R.h };
                if (!free(r))
                    continue;
                const d = Math.hypot(c.x - R.x, c.y - R.y);
                if (d < bd) {
                    bd = d;
                    best = c;
                }
            }
        }
        if (best) {
            m.x = best.x;
            m.y = best.y;
            ms[i] = m;
            mons = ms;
        }
    }

    // the board in logical px: the opened layout plus half the largest monitor round it, room to rotate any
    readonly property var field: {
        const box = rs => ({ x: Math.min(...rs.map(r => r.x)), y: Math.min(...rs.map(r => r.y)),
                             x1: Math.max(...rs.map(r => r.x + r.w)), y1: Math.max(...rs.map(r => r.y + r.h)) });
        const base = lit(saved).map(m => rect(m)), now = lit(mons).map(m => rect(m));
        if (!base.length)
            return { x: 0, y: 0, w: cell * 6, h: cell * 4 };
        const pad = Math.ceil(Math.max(...base.map(r => Math.max(r.w, r.h))) / 2 / cell) * cell;
        const b = box(base), n = now.length ? box(now) : b;
        const x0 = Math.floor(Math.min(b.x - pad, n.x) / cell) * cell, y0 = Math.floor(Math.min(b.y - pad, n.y) / cell) * cell;
        const x1 = Math.ceil(Math.max(b.x1 + pad, n.x1) / cell) * cell, y1 = Math.ceil(Math.max(b.y1 + pad, n.y1) / cell) * cell;
        return { x: x0, y: y0, w: x1 - x0, h: y1 - y0 };
    }

    function change(i, f) {
        const ms = mons.slice();
        const m = Object.assign({}, ms[i]);
        f(m);
        ms[i] = m;
        mons = ms;
    }

    // RIGHT OF eDP-1 · BOTTOM 100 PX HIGHER
    function relation(i) {
        if (!mons[i])
            return "";
        if (mons[i].off)
            return "TURNED OFF · KEPT ASIDE";
        if (lit().length < 2)
            return "THE ONLY DISPLAY";
        const R = rect(mons[i]);
        for (let k = 0; k < mons.length; k++) {
            if (k === i || mons[k].off)
                continue;
            const O = rect(mons[k]);
            if (!touches(R, O))
                continue;
            const vert = (d, a, b) => d === 0 ? a + " ALIGNED" : a + " " + Math.abs(d) + " PX " + (d < 0 ? b[0] : b[1]);
            if (R.x === O.x + O.w || R.x + R.w === O.x) {
                const side = R.x === O.x + O.w ? "RIGHT OF " : "LEFT OF ";
                const top = R.y - O.y, bottom = (R.y + R.h) - (O.y + O.h);
                return side + mons[k].name + " · " + (bottom === 0 || top !== 0 && Math.abs(bottom) < Math.abs(top)
                    ? vert(bottom, "BOTTOM", ["HIGHER", "LOWER"]) : vert(top, "TOP", ["HIGHER", "LOWER"]));
            }
            const side = R.y === O.y + O.h ? "BELOW " : "ABOVE ";
            return side + mons[k].name + " · " + vert(R.x - O.x, "LEFT EDGE", ["FURTHER LEFT", "FURTHER RIGHT"]);
        }
        let near = "", gap = Infinity;
        for (let k = 0; k < mons.length; k++) {
            if (k === i || mons[k].off)
                continue;
            const O = rect(mons[k]);
            const gx = Math.max(O.x - (R.x + R.w), R.x - (O.x + O.w), 0), gy = Math.max(O.y - (R.y + R.h), R.y - (O.y + O.h), 0);
            if (Math.hypot(gx, gy) >= gap)
                continue;
            gap = Math.hypot(gx, gy);
            near = gx >= gy ? Math.round(gx) + " PX " + (R.x > O.x ? "RIGHT OF " : "LEFT OF ") + mons[k].name
                            : Math.round(gy) + " PX " + (R.y > O.y ? "BELOW " : "ABOVE ") + mons[k].name;
        }
        return "APART · " + near;
    }

    // ---------------------------------------------------------------- applying
    // the layout through `niri msg output`, the ones on first so the last one on is never turned off under the rest;
    // each command is one string of space-free words (ports, modes, numbers); `--` lets a position be negative
    function push(list) {
        const turns = ["normal", "90", "180", "270"], cmds = [];
        list.filter(m => !m.off).forEach(m => cmds.push(m.name + " on", m.name + " mode " + m.mode, m.name + " scale " + m.scale,
                                                           m.name + " transform " + turns[m.transform % 4],
                                                           m.name + " position set -- " + m.x + " " + m.y));
        list.filter(m => m.off).forEach(m => cmds.push(m.name + " off"));
        Quickshell.execDetached(["sh", "-c", 'for c in "$@"; do niri msg output $c >/dev/null; done', "sh", ...cmds]);
    }
    function apply() {
        push(mons);
        confirm = 15;
        Sound.play("latch");
    }
    function keep() {
        confirm = 0;
        saved = JSON.parse(JSON.stringify(mons));
        // one layout per set of connected monitors (layouts.py): keeping one at work leaves home's alone. It also
        // writes outputs.kdl, so the layout holds across niri reloads and logins
        Quickshell.execDetached(["python3", layouts, "keep", JSON.stringify({
            mons: mons.map(m => ({ name: m.name, off: m.off, mode: m.mode, x: m.x, y: m.y, scale: m.scale, transform: m.transform }))
        })]);
        Sound.play("click");
    }
    function revert() {
        confirm = 0;
        mons = JSON.parse(JSON.stringify(saved));
        push(mons);
        Sound.play("error");
    }
    Timer {
        running: root.confirm > 0
        interval: 1000
        repeat: true
        onTriggered: {
            root.confirm--;
            if (root.confirm === 0)
                root.revert();
        }
    }

    // the layout kept for the monitors connected now, at startup and a moment after they change; not while an
    // applied layout waits to be kept, or its own monitor changes would put the kept one back
    Timer {
        id: syncLater
        interval: 1500
        onTriggered: if (root.confirm === 0) Quickshell.execDetached(["python3", root.layouts, "sync"])
    }
    Component.onCompleted: syncLater.restart()
    Connections {
        target: Quickshell
        function onScreensChanged() {
            syncLater.restart();
        }
    }

    // ---------------------------------------------------------------- alignment
    // edges and middle along an axis, as offsets
    function lines(r, axis) {
        return axis === "x" ? [r.x, r.x + r.w / 2, r.x + r.w] : [r.y, r.y + r.h / 2, r.y + r.h];
    }
    // snap edge-to-edge, middle-to-middle or edge-to-far-edge. A move stops at the first of them it passes, so a step
    // can't jump over one (the middle sits half a size difference from the edges, often under a step); a step that
    // passes none still snaps to one within a third of a cell past it
    function snapTo(i, axis, from, to, len, nudge) {
        const offs = [0, len / 2, len], ps = [];
        mons.forEach((o, k) => {
            if (k === i || o.off)
                return;
            for (const v of lines(rect(o), axis))
                for (const off of offs)
                    ps.push(Math.round(v - off));
        });
        const dir = Math.sign(to - from);
        const passed = ps.filter(p => (p - from) * dir > 0 && Math.abs(p - from) <= Math.abs(to - from));
        if (passed.length)
            return passed.reduce((a, b) => Math.abs(b - from) < Math.abs(a - from) ? b : a);
        if (nudge)
            return to;
        const near = ps.filter(p => Math.abs(p - to) <= cell * 0.34);
        return near.length ? near.reduce((a, b) => Math.abs(b - to) < Math.abs(a - to) ? b : a) : to;
    }
    // lines the carried display shares with another, for the boards to draw ({ axis, v })
    readonly property var guides: {
        if (!carrying || !mons[sel])
            return [];
        const R = rect(mons[sel]), out = [];
        mons.forEach((o, k) => {
            if (k === sel || o.off)
                return;
            const O = rect(o);
            for (const axis of ["x", "y"])
                for (const a of lines(R, axis))
                    for (const b of lines(O, axis))
                        if (Math.abs(a - b) < 0.5 && !out.some(g => g.axis === axis && Math.abs(g.v - a) < 0.5))
                            out.push({ axis: axis, v: a });
        });
        return out;
    }

    // ---------------------------------------------------------------- keys
    function pick(dx, dy) {
        if (mons[sel].off) {
            const k = mons.findIndex(m => !m.off);
            if (k >= 0) {
                sel = k;
                Sound.play("tick");
            }
            return;
        }
        const c = rect(mons[sel]);
        const cx = c.x + c.w / 2, cy = c.y + c.h / 2;
        let best = -1, bd = Infinity;
        mons.forEach((m, k) => {
            if (k === sel || m.off)
                return;
            const r = rect(m), ox = r.x + r.w / 2 - cx, oy = r.y + r.h / 2 - cy;
            if ((dx && Math.sign(ox) !== dx) || (dy && Math.sign(oy) !== dy))
                return;
            const d = Math.hypot(ox, oy);
            if (d < bd) {
                bd = d;
                best = k;
            }
        });
        if (best >= 0) {
            sel = best;
            Sound.play("tick");
        }
    }
    function onKey(e) {
        const k = e.key, shift = e.modifiers & Qt.ShiftModifier;
        const dir = k === Qt.Key_H || k === Qt.Key_Left ? [-1, 0] : k === Qt.Key_L || k === Qt.Key_Right ? [1, 0]
            : k === Qt.Key_K || k === Qt.Key_Up ? [0, -1] : k === Qt.Key_J || k === Qt.Key_Down ? [0, 1] : null;
        if (confirm > 0) {
            if (k === Qt.Key_Return || k === Qt.Key_Enter)
                keep();
            else if (k === Qt.Key_Escape)
                revert();
            return true;
        }
        if (!mons.length) {
            if (k === Qt.Key_Escape)
                open = false;
            return true;
        }
        if (carrying) {
            if (dir) {
                const step = shift ? 10 : cell;
                change(sel, m => {
                    const r = rect(m), f = field;
                    const ox = m.x, oy = m.y;
                    m.x = clamp(m.x + dir[0] * step, f.x, f.x + f.w - r.w);
                    m.y = clamp(m.y + dir[1] * step, f.y, f.y + f.h - r.h);
                    if (dir[0])
                        m.x = snapTo(sel, "x", ox, m.x, r.w, shift);
                    if (dir[1])
                        m.y = snapTo(sel, "y", oy, m.y, r.h, shift);
                });
                Sound.play("tick");
            } else if (k === Qt.Key_R) {
                change(sel, m => m.transform = (m.transform + 1) % 4);
                Sound.play("knob");
            } else if (k === Qt.Key_M || k === Qt.Key_N) {
                change(sel, m => {
                    if (!m.modes.length)
                        return;
                    const i = m.modes.indexOf(m.mode);
                    m.mode = m.modes[((i < 0 ? 0 : i) + (k === Qt.Key_M ? 1 : -1) + m.modes.length) % m.modes.length];
                });
                Sound.play("knob");
            } else if (k === Qt.Key_Plus || k === Qt.Key_Equal || k === Qt.Key_Minus) {
                change(sel, m => {
                    const up = k !== Qt.Key_Minus;
                    const next = up ? scales.find(s => s > m.scale + 0.001) : scales.slice().reverse().find(s => s < m.scale - 0.001);
                    if (next)
                        m.scale = next;
                });
                Sound.play("knob");
            } else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                carrying = false;
                settle(sel);
                Sound.play("latch");
            } else if (k === Qt.Key_Escape) {
                const ms = mons.slice();
                ms[sel] = lifted;
                mons = ms;
                carrying = false;
                Sound.play("tick");
            }
            return true;
        }
        if (dir)
            pick(dir[0], dir[1]);
        else if (k === Qt.Key_Tab) {
            sel = (sel + 1) % mons.length;
            Sound.play("tick");
        } else if (k === Qt.Key_D) {
            togglePower();
        } else if ((k === Qt.Key_Return || k === Qt.Key_Enter) && !mons[sel].off) {
            lifted = Object.assign({}, mons[sel]);
            carrying = true;
            Sound.play("click");
        } else if (k === Qt.Key_A) {
            apply();
        } else if (k === Qt.Key_Escape)
            open = false;
        return true;
    }

    Overlay {
        screen: root.home
        visible: root.open
        layerName: "qs-displays"
        color: Theme.scrim

        Item {
            id: keyCatcher
            focus: true
            Keys.onPressed: e => e.accepted = root.onKey(e)
            Connections {
                target: root
                function onOpenChanged() {
                    if (root.open)
                        Qt.callLater(() => keyCatcher.forceActiveFocus());
                }
            }
        }
        MouseArea {
            anchors.fill: parent
            onClicked: if (root.confirm === 0) root.open = false
        }

        // built only while open
        Loader {
            anchors.fill: parent
            active: root.open
            sourceComponent: Component { DisplaysScreen { org: root } }
        }

        // ---------------------------------------------------------------- keep it?
        Rectangle {
            visible: root.confirm > 0
            anchors.centerIn: parent
            width: 420
            height: 110
            color: Theme.bg
            border.width: 2
            border.color: Theme.warn
            Column {
                anchors.centerIn: parent
                spacing: 8
                BarText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Keep this layout?"
                    font.family: Theme.pixelFont
                    font.pixelSize: Theme.title
                    color: Theme.warn
                }
                BarText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Reverting in " + root.confirm + " s · Enter keeps"
                    color: Theme.fg
                }
            }
        }
    }
}
