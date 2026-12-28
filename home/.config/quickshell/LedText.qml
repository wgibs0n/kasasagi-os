import QtQuick
import QtQuick.Window

// Text as an LED dot matrix, like a signboard: each character drawn from the baked font atlas (monoMMM_5 at 9 px,
// textures/led-atlas.png, tools/led-atlas.py), every pixel of the font's design a round lamp `pitch` px apart
// (shaders/led.frag). Lit lamps in `color`; `ghost` lights the unlit lamps faintly (transparent: none). Being the
// font's own pixels, the figure stays on the dot grid at any size and any screen scale. Printable ASCII only.
//   LedText { text: "12:34"; pitch: 6; color: Theme.accent }
Item {
    id: led
    property string text: ""
    // set in capitals like the bar's type (the source text stays in sentence case)
    property bool caps: true
    readonly property string shown: caps ? text.toUpperCase() : text
    property int pitch: 4
    property color color: Theme.accent
    property color ghost: "transparent"
    // a lamp's diameter as a share of the pitch
    property real lamp: 0.78
    // rows of the 12-row cell left out at the top and the bottom (caps and figures leave two empty at each end)
    property int trimTop: 2
    property int trimBottom: 2

    readonly property int cellW: 6
    readonly property int cellH: 12
    readonly property int rows: cellH - trimTop - trimBottom

    implicitWidth: shown.length * cellW * pitch
    implicitHeight: rows * pitch
    clip: true

    Image {
        id: atlasImg
        visible: false
        source: Qt.resolvedUrl("textures/led-atlas.png")
        smooth: false
    }

    Row {
        y: -led.trimTop * led.pitch
        Repeater {
            model: led.shown.length
            ShaderEffect {
                required property int index
                width: led.cellW * led.pitch
                height: led.cellH * led.pitch
                readonly property int code: led.shown.charCodeAt(index)
                property variant atlas: atlasImg
                property color color: led.color
                property color ghost: led.ghost
                property vector2d cell: Qt.vector2d(led.cellW, led.cellH)
                property vector2d size: Qt.vector2d(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
                property real glyph: code >= 32 && code <= 126 ? code - 32 : 0
                property real count: 95
                property real lamp: led.lamp
                fragmentShader: Qt.resolvedUrl("shaders/led.frag.qsb")
            }
        }
    }
}
