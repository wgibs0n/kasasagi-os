pragma Singleton

import QtQuick
import Quickshell

// Every colour, font and mode flag the shell uses. Components read the tokens (Theme.accent, Theme.font...),
// never a mode's palette directly. Each mode is a full palette QtObject below; add a token to both.
Singleton {
    id: root

    // loaded at start: registering a font later breaks the bar's Nerd Font fallback until a restart
    readonly property string wideFont: wideLoader.name
    FontLoader {
        id: wideLoader
        source: Qt.resolvedUrl("fonts/RubikMonoOne.ttf")
    }
    // Orbitron (OFL): covert's titles
    FontLoader {
        id: orbitronLoader
        source: Qt.resolvedUrl("fonts/Orbitron.ttf")
    }
    // monoMMM_5 and Visitor: Replika's text and titles
    FontLoader {
        id: monoLoader
        source: Qt.resolvedUrl("fonts/monoMMM_5.ttf")
    }
    FontLoader {
        id: visitorLoader
        source: Qt.resolvedUrl("fonts/Visitor.ttf")
    }

    // modes: replika (default, Signalis) and covert (Covert.qml, Deus Ex: see-through panels over Hyprland's blur)
    property bool covert: false     // set from Covert.qml (shell.qml binds it)
    readonly property QtObject p: covert ? stealth : replika

    readonly property color bg: p.bg
    readonly property color surface: p.surface
    // covert is English only: no kanji, German or Dutch
    readonly property bool english: covert
    // a label in each mode's voice: Replika German (`de`), covert English (`en`)
    function say(de, en) {
        return english ? en : de;
    }
    readonly property color live: p.live
    readonly property color tuned: p.tuned
    readonly property color clock: p.clock
    readonly property color clockDate: p.clockDate
    readonly property color windowTitle: p.windowTitle
    readonly property color badge: p.badge
    readonly property color badgeFg: p.badgeFg
    readonly property bool quietFull: covert
    readonly property color batteryOk: p.batteryOk
    // a warning that must read apart from the accent
    readonly property color caution: p.caution
    readonly property color signalInk: p.signalInk
    readonly property color signalFrame: p.signalFrame
    readonly property color signalStrip: p.signalStrip
    readonly property color signalStripFg: p.signalStripFg
    readonly property color signalOn: p.signalOn
    readonly property color signalAlert: p.signalAlert
    readonly property color level: p.level
    readonly property color boost: p.boost
    readonly property color levelMuted: p.levelMuted
    readonly property color osdLevel: p.osdLevel
    readonly property color osdLevelFg: p.osdLevelFg
    readonly property color osdLine: p.osdLine
    readonly property color bandTitle: p.bandTitle
    readonly property color bandFg: p.bandFg
    readonly property color bandInk: p.bandInk
    // covert's greys for its own components; chips via Qt.alpha(Theme.chip, a)
    readonly property color soft: p.soft
    readonly property color lift: p.lift
    readonly property color outline: p.outline
    readonly property color chip: p.chip
    readonly property color chipDeep: p.chipDeep
    readonly property color barFill: p.barFill
    readonly property int barShade: p.barShade
    readonly property color barShadow: p.barShadow
    readonly property bool boxed: !covert
    // glitch: scrambles and steps (Replika); off: eased (covert)
    readonly property bool glitch: !covert
    readonly property int motionMs: glitch ? 230 : 200
    // what scrambled text runs through
    readonly property string noise: "▓▒░█#%&*+=/<>01"
    readonly property int motionEase: glitch ? Easing.OutCubic : Easing.OutQuint
    readonly property color border: p.border
    readonly property color dim: p.dim
    readonly property color muted: p.muted
    readonly property color fg: p.fg
    readonly property color accent: p.accent
    readonly property color accentFg: p.accentFg
    readonly property color bad: p.bad
    readonly property color good: p.good
    readonly property color edge: p.edge
    readonly property color select: p.select
    readonly property color selectFg: p.selectFg
    readonly property color pick: p.pick
    readonly property color pickInk: p.pickInk
    readonly property color pickGlow: p.pickGlow
    readonly property color green: p.green
    readonly property color teal: p.teal
    readonly property color cyan: p.cyan
    readonly property color warn: p.warn
    readonly property color danger: p.danger
    // text on a danger fill
    readonly property color dangerInk: p.dangerInk
    // covert's panels are see-through; hyprland.lua's qs-* layer rules blur behind them
    readonly property color panelBg: Qt.alpha(p.panelTint, p.panelAlpha)
    readonly property bool textured: !covert
    readonly property color frame: p.frame
    readonly property color frameHot: p.frameHot
    readonly property color frameLive: p.frameLive
    readonly property color wsActive: p.wsActive
    readonly property color wsActiveFg: p.wsActiveFg
    readonly property color wsIdle: p.wsIdle
    readonly property color wsIdleFg: p.wsIdleFg
    readonly property color wsAway: p.wsAway
    readonly property color wsUrgent: p.wsUrgent
    // covert: icons instead of words. Pattern: `Theme.icons ? Theme.ico(glyph, value) : "WORD value"`
    readonly property bool icons: covert

    // ------------------------------------------------------------------ replika (default)
    // Replika's schemes (Schemes.qml) are whole palettes over the same components: a scheme's `tokens` replace any token
    // below, and its `ramp` recolours the neutrals the components hard-code (Theme.shade). REPLIKA has neither, so it is
    // exactly the palette below
    function tok(name, fallback) {
        const t = Schemes.current.tokens;
        return t && t[name] !== undefined ? t[name] : fallback;
    }
    // a neutral (a grey or near-grey literal, alpha kept) moved onto the scheme's ramp by its brightness; saturated
    // colours, covert and ramp-less schemes pass through untouched
    function shade(c) {
        const ramp = Schemes.current.ramp;
        const q = typeof c === "string" ? Qt.color(c) : c;
        if (covert || !ramp)
            return q;
        if (Math.max(q.r, q.g, q.b) - Math.min(q.r, q.g, q.b) > 0.1)
            return q;
        const l = (q.r + q.g + q.b) / 3;
        let k = 1;
        while (k < ramp.length - 1 && ramp[k][0] < l)
            k++;
        const a = ramp[k - 1], b = ramp[k];
        const f = Math.max(0, Math.min(1, (l - a[0]) / Math.max(1e-6, b[0] - a[0])));
        const ca = Qt.color(a[1]), cb = Qt.color(b[1]);
        return Qt.rgba(ca.r + (cb.r - ca.r) * f, ca.g + (cb.g - ca.g) * f, ca.b + (cb.b - ca.b) * f, q.a);
    }
    // the same as "r,g,b" (0-255) for canvas strings
    function shadeRgb(c) {
        const q = shade(c);
        return Math.round(q.r * 255) + "," + Math.round(q.g * 255) + "," + Math.round(q.b * 255);
    }

    QtObject {
        id: replika
        property color bg: root.tok("bg", "#151515")
        property color surface: root.tok("surface", "#1b1b1b")
        property color border: root.tok("border", "#4a4a4a")
        property color dim: root.tok("dim", "#262626")
        property color muted: root.tok("muted", "#7e7f7c")
        property color fg: root.tok("fg", "#ffffff")
        property color accent: root.tok("accent", "#F34320")
        property color accentFg: root.tok("accentFg", accent)
        property color bad: root.tok("bad", accent)
        property color good: root.tok("good", "#ffffff")
        property color edge: root.tok("edge", "#3a3a3a")
        property color select: root.tok("select", fg)
        property color selectFg: root.tok("selectFg", "#000000")
        property color pick: root.tok("pick", fg)
        property color pickInk: root.tok("pickInk", bg)
        property color pickGlow: root.tok("pickGlow", fg)
        property color green: root.tok("green", accent)
        property color teal: root.tok("teal", "#02b9ec")
        property color cyan: root.tok("cyan", teal)
        property color warn: root.tok("warn", "#f0d22a")     // Kestrel Seimitsu's danger yellow (the game's NEED KEY plates)
        property color danger: root.tok("danger", "#8E020F")
        property color dangerInk: root.tok("dangerInk", fg)
        property color frame: root.tok("frame", accent)
        property color frameHot: root.tok("frameHot", select)
        property color frameLive: root.tok("frameLive", accent)
        property color wsActive: root.tok("wsActive", select)
        property color wsActiveFg: root.tok("wsActiveFg", selectFg)
        property color wsIdle: root.tok("wsIdle", accent)
        property color wsIdleFg: root.tok("wsIdleFg", "#000000")
        property color wsAway: root.tok("wsAway", accent)
        property color wsUrgent: root.tok("wsUrgent", caution)
        property color live: root.tok("live", accent)
        property color tuned: root.tok("tuned", accent)
        property color clock: root.tok("clock", accentFg)
        property color clockDate: root.tok("clockDate", accentFg)
        property color windowTitle: root.tok("windowTitle", fg)
        property color badge: root.tok("badge", accent)
        property color badgeFg: root.tok("badgeFg", bg)
        property color barFill: root.tok("barFill", "transparent")
        property int barShade: 0
        property color barShadow: root.tok("barShadow", "transparent")
        property color batteryOk: root.tok("batteryOk", cyan)
        property color caution: root.tok("caution", warn)
        property color signalInk: root.tok("signalInk", accent)
        property color signalFrame: root.tok("signalFrame", accent)
        property color signalStrip: root.tok("signalStrip", accent)
        property color signalStripFg: root.tok("signalStripFg", bg)
        property color signalOn: root.tok("signalOn", accent)
        property color signalAlert: root.tok("signalAlert", accent)
        property color level: root.tok("level", accent)
        property color boost: root.tok("boost", warn)
        property color levelMuted: root.tok("levelMuted", accent)
        property color osdLevel: root.tok("osdLevel", level)
        property color osdLevelFg: root.tok("osdLevelFg", bg)
        property color osdLine: root.tok("osdLine", level)
        property color bandTitle: root.tok("bandTitle", bg)
        property color bandFg: root.tok("bandFg", bg)
        property color bandInk: root.tok("bandInk", fg)
        property color soft: root.tok("soft", fg)
        property color lift: root.tok("lift", dim)
        property color outline: root.tok("outline", border)
        property color chip: root.tok("chip", surface)
        property color chipDeep: root.tok("chipDeep", bg)
        property real panelAlpha: 1
        property color panelTint: root.tok("panelTint", bg)
    }

    // ------------------------------------------------------------------ covert (gold kept sparse)
    QtObject {
        id: stealth
        property color bg: "#0a0d10"
        property color surface: "#11161a"
        // same contrast ladder as Replika's over the panels' ~#0d1116, so dim labels stay legible
        property color border: "#545c63"
        property color dim: "#2f363c"
        property color muted: "#8a9298"
        property color fg: "#f2f2f0"
        property color accent: "#e8b63a"     // the gold: titles, active tabs, highlighted values
        property color accentFg: "#e8b63a"
        property color bad: "#d8432f"
        property color good: "#4fd1a5"       // the game's mint: its health bar and switched-on toggles
        property color edge: "#1f252a"
        property color select: "#e9eaea"     // a solid white block, dark text (the menu's selected item)
        property color selectFg: "#0a0d10"
        property color pick: select
        property color pickInk: bg
        property color pickGlow: select
        property color green: "#4fd1a5"
        property color teal: "#29b6d8"       // energy cyan
        property color cyan: "#29b6d8"
        property color warn: "#e8b63a"
        property color danger: "#d8432f"
        property color dangerInk: fg
        property color frame: "#1c2126"      // near-black: the window frame and its title band (the gold titles stand out on it)
        property color frameHot: "#2c3339"
        property color frameLive: "#262c31"
        property color wsActive: "#e9eaea"
        property color wsActiveFg: "#0a0d10"
        property color wsIdle: "transparent"      // unfocused: just the number
        property color wsIdleFg: "#e6e8ea"
        property color wsAway: "#6b737a"
        property color wsUrgent: caution
        property color live: "#29b6d8"
        property color tuned: "#4fd1a5"
        property color clock: "#f2f2f0"
        property color clockDate: "#8a9298"
        property color windowTitle: "#d8dde1"   // the focused window's title on the bar: light grey
        property color badge: "#232a30"
        property color badgeFg: "#e8b63a"
        property color barFill: "#d9050608"
        property int barShade: 8        // = covert.sh's top gap, so the shadow never falls on a window
        property color barShadow: "#d9050608"
        property color batteryOk: "#4a8fd0"
        // no second warning colour: anything not optimal is red
        property color caution: "#d8432f"
        property color signalInk: "#d8dde1"
        property color signalFrame: "#3a4148"
        property color signalStrip: "#232a30"
        property color signalStripFg: "#b9bfc4"
        property color signalOn: "#e9eaea"
        property color signalAlert: "#d8432f"
        property color level: "#d8dde1"
        property color boost: "#d8432f"
        property color levelMuted: "#d8432f"
        property color osdLevel: "#0a0d10"
        property color osdLevelFg: "#e6e8ea"
        property color osdLine: "#3a4148"
        property color bandTitle: "#e8b63a"
        property color bandFg: "#d8dde1"
        property color bandInk: "#0a0d10"
        property color soft: "#d8dde1"
        property color lift: "#2c3339"
        property color outline: "#6b737a"
        property color chip: "#0d0f13"
        property color chipDeep: "#050608"
        // a touch under the bar's 85%: the panels are blurred behind, the bar isn't
        property real panelAlpha: 0.8
        property color panelTint: "#050608"
    }

    readonly property string font: covert ? "Montserrat" : monoLoader.name
    readonly property string pixelFont: covert ? orbitronLoader.name : visitorLoader.name
    readonly property int fontSize: 14
    // the Mono Nerd variants draw the glyphs small and thin
    readonly property string iconFont: "MesloLGS Nerd Font Propo"
    readonly property int barHeight: 40
    // depth of the dithered header shading inside the bar panels (DitherShadow.qml)
    readonly property int dither: 40

    // overlays (notifications, OSD, launcher) open here
    readonly property var focusedScreen: Quickshell.screens.find(s => s.name === Compositor.focusedOutput) ?? Quickshell.screens[0] ?? null

    function glyph(codepoint) {
        return String.fromCodePoint(codepoint);
    }

    // icon + value as rich text (BarText renders it)
    function ico(codepoint, value) {
        const esc = s => String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
        // nudged up: the Nerd Font sits low
        return "<span style=\"font-family:'" + iconFont + "'; font-size:" + (fontSize + 3) + "px\">" + String.fromCodePoint(codepoint) + "</span>"
            + (value !== undefined && value !== "" ? "&nbsp;" + esc(value) : "");
    }
}
