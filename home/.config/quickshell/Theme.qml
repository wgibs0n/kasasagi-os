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
    readonly property color pickTuned: p.pickTuned
    readonly property color green: p.green
    readonly property color amber: p.amber
    readonly property color teal: p.teal
    readonly property color cyan: p.cyan
    readonly property color warn: p.warn
    readonly property color danger: p.danger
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
    QtObject {
        id: replika
        property color bg: "#151515"
        property color surface: "#1b1b1b"
        property color border: "#4a4a4a"
        property color dim: "#262626"
        property color muted: "#7e7f7c"
        property color fg: "#ffffff"
        property color accent: "#F34320"
        property color accentFg: "#F34320"
        property color bad: "#F34320"
        property color good: "#ffffff"
        property color edge: "#3a3a3a"
        property color select: fg
        property color selectFg: "#000000"
        property color pick: fg
        property color pickInk: bg
        property color pickGlow: fg
        property color pickTuned: tuned
        property color green: accent
        property color amber: accent
        property color teal: "#02b9ec"
        property color cyan: "#02b9ec"
        property color warn: "#f0d22a"     // Kestrel Seimitsu's danger yellow (the game's NEED KEY plates)
        property color danger: "#8E020F"
        property color frame: accent
        property color frameHot: select
        property color frameLive: accent
        property color wsActive: select
        property color wsActiveFg: selectFg
        property color wsIdle: accent
        property color wsIdleFg: "#000000"
        property color wsAway: accent
        property color wsUrgent: caution
        property color live: accent
        property color tuned: accent
        property color clock: accentFg
        property color clockDate: accentFg
        property color windowTitle: fg
        property color badge: accent
        property color badgeFg: bg
        property color barFill: "transparent"
        property int barShade: 0
        property color barShadow: "transparent"
        property color batteryOk: cyan
        property color caution: warn
        property color signalInk: accent
        property color signalFrame: accent
        property color signalStrip: accent
        property color signalStripFg: bg
        property color signalOn: accent
        property color signalAlert: accent
        property color level: accent
        property color boost: warn
        property color levelMuted: accent
        property color osdLevel: level
        property color osdLevelFg: bg
        property color osdLine: level
        property color bandTitle: bg
        property color bandFg: bg
        property color bandInk: fg
        property color soft: fg
        property color lift: dim
        property color outline: border
        property color chip: surface
        property color chipDeep: bg
        property real panelAlpha: 1
        property color panelTint: bg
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
        property color pickTuned: tuned
        property color green: "#4fd1a5"
        property color amber: "#e8b63a"
        property color teal: "#29b6d8"       // energy cyan
        property color cyan: "#29b6d8"
        property color warn: "#e8b63a"
        property color danger: "#d8432f"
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
