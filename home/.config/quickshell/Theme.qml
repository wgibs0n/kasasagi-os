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
    readonly property color ink: "#000000"       // text on a white or accent block
    readonly property color bg: "#151515"        // panels, glass, text on a light fill
    readonly property color surface: "#1b1b1b"   // a raised field inside a panel
    readonly property color dim: "#262626"       // unlit segments, tracks, faint rules
    readonly property color edge: "#3a3a3a"      // dividers
    readonly property color border: "#4a4a4a"    // outlines
    readonly property color muted: "#7e7f7c"     // secondary text
    readonly property color fg: "#ffffff"        // text, the selection block
    // signal colours
    readonly property color accent: "#F34320"    // Replika red: frames, titles, what's live or tuned
    readonly property color cyan: "#02b9ec"      // information, healthy readings
    readonly property color warn: "#f0d22a"      // Kestrel Seimitsu's danger yellow (the game's NEED KEY plates)
    readonly property color danger: "#8E020F"    // alarms, armed controls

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
