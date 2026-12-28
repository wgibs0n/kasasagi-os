pragma Singleton

import QtQuick
import Quickshell

// Every colour, font and shared metric the shell uses. Components read these tokens (Theme.accent, Theme.font...),
// never literals.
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

    // ------------------------------------------------------------------ colours
    // greys, darkest to lightest
    readonly property color black: "#000000"     // bevel shadows, ink on white or red
    readonly property color well: "#0c0c0c"      // recessed areas: screens, slots, tracks
    readonly property color bg: "#151515"        // the panel face
    readonly property color surface: "#1b1b1b"   // a raised area
    readonly property color dim: "#262626"       // unlit LCD segments, quiet fills
    readonly property color edge: "#3a3a3a"      // hairlines, unlit icons
    readonly property color border: "#4a4a4a"    // frames, the bevel's highlight
    readonly property color muted: "#7e7f7c"     // secondary text; muted or off
    readonly property color fg: "#ffffff"        // text, the selection
    readonly property color paper: "#e8e4da"     // the display organizer's drawings
    // signals: each means one thing everywhere
    readonly property color accent: "#F34320"    // the machine itself: frames, live, on. Never "wrong"
    readonly property color cyan: "#02b9ec"      // healthy, charging, cool
    readonly property color warn: "#f0d22a"      // needs attention soon
    readonly property color danger: "#8E020F"    // critical, intrusion, destructive: only ever a fill, fg text on it

    // ------------------------------------------------------------------ transparency
    readonly property real faint: 0.1
    readonly property real low: 0.3
    readonly property real mid: 0.55
    readonly property real high: 0.85
    readonly property color scrim: Qt.alpha(black, 0.72)   // behind full-screen overlays

    // ------------------------------------------------------------------ motion
    readonly property int motionMs: 230
    readonly property int motionEase: Easing.OutCubic
    // what scrambled text runs through
    readonly property string noise: "▓▒░█#%&*+=/<>01"

    // ------------------------------------------------------------------ type and metrics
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
}
