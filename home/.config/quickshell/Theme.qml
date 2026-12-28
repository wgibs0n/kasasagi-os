pragma Singleton

import QtQuick
import Quickshell

// Every colour and font the shell uses (Replika's, the only theme). Components read the tokens (Theme.accent,
// Theme.font...), never the palette object directly.
Singleton {
    id: root

    // loaded at start: registering a font later breaks the bar's Nerd Font fallback until a restart
    readonly property string wideFont: wideLoader.name
    FontLoader {
        id: wideLoader
        source: Qt.resolvedUrl("fonts/RubikMonoOne.ttf")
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

    readonly property QtObject p: replika

    readonly property color bg: p.bg
    readonly property color surface: p.surface
    readonly property color live: p.live
    readonly property color tuned: p.tuned
    readonly property color clock: p.clock
    readonly property color clockDate: p.clockDate
    readonly property color windowTitle: p.windowTitle
    readonly property color badge: p.badge
    readonly property color badgeFg: p.badgeFg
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
    readonly property color soft: p.soft
    readonly property color lift: p.lift
    readonly property color outline: p.outline
    readonly property color chip: p.chip
    readonly property color chipDeep: p.chipDeep
    readonly property color barFill: p.barFill
    readonly property int barShade: p.barShade
    readonly property color barShadow: p.barShadow
    readonly property int motionMs: 230
    // what scrambled text runs through
    readonly property string noise: "▓▒░█#%&*+=/<>01"
    readonly property int motionEase: Easing.OutCubic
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
    readonly property color panelBg: Qt.alpha(p.panelTint, p.panelAlpha)
    readonly property color frame: p.frame
    readonly property color frameHot: p.frameHot
    readonly property color frameLive: p.frameLive
    readonly property color wsActive: p.wsActive
    readonly property color wsActiveFg: p.wsActiveFg
    readonly property color wsIdle: p.wsIdle
    readonly property color wsIdleFg: p.wsIdleFg
    readonly property color wsAway: p.wsAway
    readonly property color wsUrgent: p.wsUrgent

    // ------------------------------------------------------------------ replika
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
        property color green: accent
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

    readonly property string font: monoLoader.name
    readonly property string pixelFont: visitorLoader.name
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
