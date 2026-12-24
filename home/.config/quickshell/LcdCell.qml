import QtQuick

// A device display's status cell (the Casio date's weekday cell, Clock.qml): a two-letter code, lit (filled, the code
// in the ground colour) while its thing is on. Off, it ghosts like an LCD's unlit segments: still there, a shade above
// the glass. Readouts ghost their digits to match with `ghostInk` (as 88 / 888). Replika's bar readouts put one ahead
// of their digits.
Rectangle {
    id: cell
    property string code: ""
    property bool lit: true
    property color tone: Theme.fg

    // the unlit segments' shades: the cell's ground and its ink
    readonly property color ghost: "#202020"
    readonly property color ghostInk: "#3a3a3a"

    implicitWidth: label.implicitWidth + 8
    implicitHeight: 16
    color: lit ? tone : ghost

    BarText {
        id: label
        anchors.centerIn: parent
        text: cell.code
        color: cell.lit ? Theme.bg : cell.ghostInk
        font.family: Theme.font
        font.weight: Font.Bold
        font.pixelSize: Theme.fontSize - 2
        font.letterSpacing: 1
    }
}
