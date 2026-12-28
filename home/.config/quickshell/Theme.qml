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
    // everything runs on the 40 ms tick; one curve, no overshoot; pulses step on and off (Pulse.qml)
    readonly property int tick: 40          // flicker, shake steps
    readonly property int fast: 120         // hover, highlight, key response
    readonly property int move: 240         // panels, cards, anything that travels
    readonly property int settle: 400       // meters and gauges reaching a value
    readonly property int blink: 480        // waiting, the caret: each half of the pulse
    readonly property int blinkFast: 240    // the alarm pulse: each half
    readonly property int ease: Easing.OutCubic
    // what scrambled text runs through
    readonly property string noise: "▓▒░█#%&*+=/<>01"

    // ------------------------------------------------------------------ type
    // multiples of 3: monoMMM_5's characters are two thirds of the size wide, so 9, 12, 15, 18 and 27 px give whole-pixel
    // cells (6, 8, 10, 12, 18); Visitor is drawn on a grid that lands at 13, 26 and 39
    readonly property string font: monoLoader.name          // all text and figures
    readonly property string pixelFont: visitorLoader.name  // titles and plates
    readonly property string fontCjk: "Noto Sans CJK JP"    // kanji
    readonly property int textMicro: 9       // unit tags, captions, plate numbers
    readonly property int textBody: 12       // labels, rows, buttons, headings
    readonly property int textReadout: 15    // live values, the selected item
    readonly property int textLarge: 18      // one main value per panel
    readonly property int textFigure: 27     // clock-size numbers
    readonly property int titleSmall: 13     // pixelFont: small plates
    readonly property int title: 26          // pixelFont: panel and window titles
    readonly property int titleLarge: 39     // pixelFont: full-screen titles

    // ------------------------------------------------------------------ icons: IBM Carbon only (icons/carbon, CarbonIcon / Glyph)
    readonly property int iconSmall: 16     // inline with text, buttons and tags
    readonly property int iconBar: 18       // the bar's readouts (LcdCell)
    readonly property int icon: 20          // panel rows and controls
    readonly property int iconLarge: 24     // a device or a weather symbol a panel is about

    // ------------------------------------------------------------------ metrics
    // the status line, drawn on a grid of character cells: a cell is the bar font's advance at body size (8 px), a
    // row its line height with a tenth of leading (17 px); the line is a row with 4 px above and below, and a 1 px rule
    // under it (Bar.qml). The panel windows stand on the same grid
    readonly property int cell: 8
    readonly property int row: 17
    readonly property int barHeight: row + 8
    // depth of the dithered header shading inside the bar panels (DitherShadow.qml)
    readonly property int dither: 40

    // overlays (notifications, OSD, launcher) open here
    readonly property var focusedScreen: Quickshell.screens.find(s => s.name === Compositor.focusedOutput) ?? Quickshell.screens[0] ?? null
}
