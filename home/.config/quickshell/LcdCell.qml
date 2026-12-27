import QtQuick

// A device display's status cell (the Casio date's weekday cell, Clock.qml): a two-letter code, lit (filled, the code
// in the ground colour) while its thing is on. Off, it ghosts like an LCD's unlit segments: still there, a shade above
// the glass. Readouts ghost their digits to match with `ghostInk` (as 88 / 888). Replika's bar readouts put one ahead
// of their digits. With an `icon` (a Carbon name) the cell is that icon instead, in `tone` lit and `ghostInk` off,
// over an optional `ghostIcon` in the ghost ink.
Rectangle {
    id: cell
    property string code: ""
    // a Carbon icon in place of the code (icons/carbon)
    property string icon: ""
    // a Carbon icon drawn under `icon` in the ghost ink: the unlit rest of a meter (the full Wi-Fi fan under its bars)
    property string ghostIcon: ""
    property bool lit: true
    property color tone: Theme.fg

    // the unlit segments' shades: the cell's ground and its ink
    readonly property color ghost: Theme.shade("#202020")
    readonly property color ghostInk: Theme.shade("#3a3a3a")

    implicitWidth: icon ? 16 : label.implicitWidth + 8
    implicitHeight: 16
    color: icon ? "transparent" : lit ? tone : ghost

    BarText {
        id: label
        visible: !cell.icon
        anchors.centerIn: parent
        text: cell.code
        color: cell.lit ? Theme.bg : cell.ghostInk
        font.family: Theme.font
        font.weight: Font.Bold
        font.pixelSize: Theme.fontSize - 2
        font.letterSpacing: 1
    }
    // Carbon draws inside its 32 grid with a 2-unit margin, so 18 px puts the art in the cell's 16
    CarbonIcon {
        visible: cell.icon !== "" && cell.ghostIcon !== ""
        anchors.centerIn: parent
        name: cell.ghostIcon
        size: 18
        color: cell.ghostInk
    }
    CarbonIcon {
        visible: cell.icon !== ""
        anchors.centerIn: parent
        name: cell.icon
        size: 18
        color: cell.lit ? cell.tone : cell.ghostInk
    }
}
