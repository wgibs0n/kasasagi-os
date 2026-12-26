import QtQuick

// An icon by its Nerd Font codepoint (`code`): the font glyph as text, or in Replika the Carbon icon it maps to
// (Carbon.qml) drawn over the glyph's place at its pixel size, the text kept for its metrics but unpainted. `ink` is
// the icon's colour either way.
BarText {
    id: glyph
    property int code: 0
    property color ink: Theme.fg
    readonly property string carbon: code ? Carbon.name(code) : ""

    text: code ? Theme.glyph(code) : ""
    color: carbon ? "transparent" : ink

    CarbonIcon {
        visible: glyph.carbon !== ""
        anchors.centerIn: parent
        name: glyph.carbon
        size: glyph.font.pixelSize
        color: glyph.ink
    }
}
