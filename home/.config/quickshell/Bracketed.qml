import QtQuick

// A bar readout between square brackets: [ VL 042 ]. The brackets are drawn, 2 px strokes with 3 px arms, so they
// stay crisp and sit square with the LCD cells instead of following the font's bracket shapes.
//   Bracketed { Volume {} }
Item {
    id: br
    default property alias content: inner.data
    property color ink: Theme.border
    readonly property int stroke: 2
    readonly property int arm: 3
    readonly property int gap: 4
    readonly property int markW: stroke + arm
    readonly property int markH: 18

    visible: inner.visibleChildren.length > 0
    implicitWidth: inner.implicitWidth + 2 * (markW + gap)
    implicitHeight: Math.max(markH, inner.implicitHeight)

    component Mark: Item {
        id: mark
        property bool closing: false
        width: br.markW
        height: br.markH
        anchors.verticalCenter: parent.verticalCenter
        Rectangle {
            x: mark.closing ? br.arm : 0
            width: br.stroke
            height: parent.height
            color: br.ink
        }
        Rectangle {
            width: parent.width
            height: br.stroke
            color: br.ink
        }
        Rectangle {
            y: parent.height - br.stroke
            width: parent.width
            height: br.stroke
            color: br.ink
        }
    }

    Mark {}
    Row {
        id: inner
        x: br.markW + br.gap
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
    }
    Mark {
        x: br.width - br.markW
        closing: true
    }
}
