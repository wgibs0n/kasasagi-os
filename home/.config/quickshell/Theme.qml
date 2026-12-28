pragma Singleton

import QtQuick
import Quickshell

// Every colour, font and shared metric the shell uses. Components read these tokens (Theme.accent, Theme.font...),
// never literals.
Singleton {
    id: root

    // loaded at start: registering a font later breaks the bar's font fallback until a restart. Spleen (Frederic
    // Cambus), the Ono-Sendai console's type: one bitmap design per size, each a family of its own (spleen-5x8.otf is
    // made from its BDF by tools/bdf-outline.py)
    FontLoader {
        id: spleen8
        source: Qt.resolvedUrl("fonts/spleen-5x8.otf")
    }
    FontLoader {
        id: spleen12
        source: Qt.resolvedUrl("fonts/spleen-6x12.otf")
    }
    FontLoader {
        id: spleen16
        source: Qt.resolvedUrl("fonts/spleen-8x16.otf")
    }
    FontLoader {
        id: spleen24
        source: Qt.resolvedUrl("fonts/spleen-12x24.otf")
    }
    FontLoader {
        id: spleen32
        source: Qt.resolvedUrl("fonts/spleen-16x32.otf")
    }

    // ------------------------------------------------------------------ colours
    // Replika Model 7: the Ono-Sendai console's phosphor teal and amber on a teal-black screen
    // the screen, darkest to lightest: one teal hue at rising strength
    readonly property color black: "#030706"     // ink on lit plates (teal, amber, orange), bevel shadows
    readonly property color well: "#070C0A"      // recessed areas: screens, slots, tracks
    readonly property color bg: "#0C1613"        // the panel face
    readonly property color surface: "#10201B"   // a raised area
    readonly property color dim: "#182B26"       // unlit segments, quiet fills
    readonly property color edge: "#24433B"      // hairlines, unlit icons
    readonly property color border: "#315A4F"    // frames, the bevel's highlight
    readonly property color muted: "#61A091"     // secondary text; muted or off
    readonly property color fg: "#8AFFE0"        // phosphor: text, frames, the selection
    readonly property color paper: "#E2DAB4"     // the display organizer's drawings
    // signals: each means one thing everywhere
    readonly property color accent: "#FFA774"    // amber: the machine itself, live, on, lit art. Never "wrong"
    readonly property color cyan: "#C8FFF2"      // healthy, charging, cool: the phosphor at full burn
    readonly property color warn: "#FF6F1C"      // needs attention soon: a plate with black ink
    readonly property color danger: "#B4380B"    // critical, intrusion, destructive: only ever a fill, fg text on it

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
    // Spleen at its own sizes only (each one a separate bitmap design, drawn on whole pixels): 8, 12, 16, 24 and 32 px,
    // and twice 24 for full-screen titles. Text takes its family from its size: font.family: Theme.face(size)
    readonly property string font: spleen12.name            // the default face (12 px)
    readonly property string fontCjk: "Noto Sans CJK JP"    // kanji
    readonly property int textMicro: 8       // unit tags, captions, plate numbers
    readonly property int textBody: 12       // labels, rows, buttons, headings
    readonly property int textReadout: 16    // live values, the selected item
    readonly property int textLarge: 24      // one main value per panel
    readonly property int textFigure: 32     // clock-size numbers
    readonly property int titleSmall: 16     // small plates
    readonly property int title: 24          // panel and window titles
    readonly property int titleLarge: 48     // full-screen titles
    // the Spleen family drawn at `px`: the largest design whose height divides it, else the largest below it
    function face(px: int): string {
        const sizes = [[32, spleen32], [24, spleen24], [16, spleen16], [12, spleen12], [8, spleen8]];
        for (const [h, f] of sizes)
            if (px % h === 0)
                return f.name;
        for (const [h, f] of sizes)
            if (px >= h)
                return f.name;
        return spleen8.name;
    }

    // ------------------------------------------------------------------ icons: IBM Carbon only (icons/carbon, CarbonIcon / Glyph)
    readonly property int iconSmall: 16     // inline with text, buttons and tags
    readonly property int iconBar: 18       // the bar's readouts (LcdCell)
    readonly property int icon: 20          // panel rows and controls
    readonly property int iconLarge: 24     // a device or a weather symbol a panel is about

    // ------------------------------------------------------------------ metrics
    readonly property int barHeight: 40
    // depth of the dithered header shading inside the bar panels (DitherShadow.qml)
    readonly property int dither: 40

    // overlays (notifications, OSD, launcher) open here
    readonly property var focusedScreen: Quickshell.screens.find(s => s.name === Compositor.focusedOutput) ?? Quickshell.screens[0] ?? null
}
