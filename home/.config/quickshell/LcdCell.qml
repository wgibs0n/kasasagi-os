import QtQuick

// A device display's status cell (the Casio date's weekday cell, Clock.qml): a two-letter code, lit (filled, the code
// in the ground colour) while its thing is on, only outlined while it's off, as an LCD shows its unlit segments.
// Replika's bar readouts put one ahead of their digits.
Rectangle {
    id: cell
    property string code: ""
    property bool lit: true
    property color tone: Theme.fg

    implicitWidth: label.implicitWidth + 8
    implicitHeight: 16
    color: lit ? tone : "transparent"
    border.width: lit ? 0 : 1
    border.color: tone

    BarText {
        id: label
        anchors.centerIn: parent
        text: cell.code
        color: cell.lit ? Theme.bg : cell.tone
        font.family: Theme.font
        font.weight: Font.Bold
        font.pixelSize: Theme.fontSize - 2
        font.letterSpacing: 1
    }
}
