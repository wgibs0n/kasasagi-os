import QtQuick
import QtQuick.Layouts

// One part of the status line, on its grid of cells: a short name in grey and a cell, then (with a `gauge`, 0..1) a
// five-cell gauge and a cell, then the value in `color`. `filled` writes it in reverse, a cell of room each side;
// `strong` sets it bold. Hovered, it lights a cell wider than itself. Readouts put their clicks and panels inside.
Item {
    id: part
    property string name: ""
    property string value: ""
    property real gauge: -1
    property color color: Theme.fg
    property color gaugeInk: Theme.accent
    property bool strong: false
    property bool filled: false
    // the value's family when it is not the bar font's (kanji)
    property string family: ""
    property bool hover: hoverArea.hovered
    default property alias content: inside.data

    Layout.alignment: Qt.AlignVCenter
    implicitWidth: line.implicitWidth + (filled ? 2 * Theme.cell : 0)
    implicitHeight: Theme.row

    HoverHandler {
        id: hoverArea
    }
    Rectangle {
        anchors.fill: parent
        anchors.leftMargin: part.filled ? 0 : -Theme.cell
        anchors.rightMargin: part.filled ? 0 : -Theme.cell
        color: part.filled ? part.color : part.hover ? Qt.alpha(Theme.fg, Theme.faint) : "transparent"
    }
    Row {
        id: line
        x: part.filled ? Theme.cell : 0
        StatusText {
            visible: part.name.length > 0
            width: implicitWidth + Theme.cell
            text: part.name
            color: Theme.muted
        }
        StatusGauge {
            visible: part.gauge >= 0
            value: part.gauge
            ink: part.gaugeInk
        }
        Item {
            visible: part.gauge >= 0
            width: Theme.cell
            height: 1
        }
        StatusText {
            text: part.value
            color: part.filled ? Theme.bg : part.color
            font.bold: part.strong
            font.family: part.family || Theme.font
        }
    }
    Item {
        id: inside
        anchors.fill: parent
    }
}
