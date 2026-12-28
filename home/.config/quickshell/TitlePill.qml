import QtQuick

// The title pill in a window's header bar, in Theme.pixelFont.
Rectangle {
    id: pill
    property alias text: label.text
    // false: text only, no box
    property bool boxed: true
    // for panels with their own palette
    property color boxColor: Theme.fg
    property color textColor: boxed ? Theme.bg : Theme.bandTitle

    implicitWidth: label.implicitWidth + (boxed ? 24 : 0)
    implicitHeight: 18
    color: boxed ? pill.boxColor : "transparent"

    BarText {
        id: label
        font.family: Theme.pixelFont
        font.weight: Font.Normal
        anchors.centerIn: parent
        color: pill.textColor
        font.pixelSize: Theme.fontSize + 6
        font.letterSpacing: 1.5
            }
}
