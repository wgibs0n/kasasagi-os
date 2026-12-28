import QtQuick
import QtQuick.Window

// An IBM Carbon icon (icons/carbon, drawn on a 32 grid) at `size` px in one colour: the SVG rasterised at the
// screen's pixel density and tinted by shaders/tint.frag. Replika's icons (Glyph.qml maps the shell's Nerd Font
// codepoints onto these).
Item {
    id: icon
    property string name: ""
    property color color: Theme.fg
    property int size: Theme.iconSmall

    implicitWidth: size
    implicitHeight: size

    Image {
        id: art
        anchors.fill: parent
        visible: false
        source: icon.name ? Qt.resolvedUrl("icons/carbon/" + icon.name + ".svg") : ""
        sourceSize: Qt.size(Math.ceil(icon.size * Screen.devicePixelRatio), Math.ceil(icon.size * Screen.devicePixelRatio))
        smooth: true
    }
    ShaderEffect {
        anchors.fill: parent
        visible: icon.name !== "" && art.status === Image.Ready
        property var source: art
        property color tint: icon.color
        fragmentShader: Qt.resolvedUrl("shaders/tint.frag.qsb")
    }
}
