import QtQuick
import QtQuick.Layouts

// Outline or solid block around a bar item. Set `visible` on the Box itself when the item can hide
// (binding it to the item's visibility would hide the item for good).
Item {
    default property alias content: inner.data
    property int padding: 8
    property int spacing: 8
    // transparent: outline only
    property color fill: "transparent"
    property color outline: Theme.frame
    // which bottom corners are cut
    property bool cutLeft: false
    property bool cutRight: true
    property bool cutTopLeft: false
    // 0: square (passive readouts); cut corners mark interactive ones
    property int cut: 6
    // white border along the chamfer
    property bool ring: false
    // a device's display window instead of the outline: dark glass sunk by a 2 px bevel (black top and left, light
    // bottom and right; the CDE buttons' bevel inverted: controls stand out, displays sit in)
    property bool sunken: false
    // a filled box that keeps its outline (the fill otherwise paints the border too)
    property bool keepOutline: false

    implicitWidth: inner.implicitWidth + padding * 2 + 4
    implicitHeight: 26
    Layout.alignment: Qt.AlignVCenter

    ChamferFrame {
        visible: !parent.sunken
        anchors.fill: parent
        cut: parent.cut
        cutLeft: parent.cutLeft && parent.cut > 0
        cutRight: parent.cutRight && parent.cut > 0
        cutTopLeft: parent.cutTopLeft && parent.cut > 0
        fill: parent.fill
        // outline-only boxes disappear where the mode draws none (covert)
        stroke: parent.ring ? Theme.fg : parent.fill.a > 0 && !parent.keepOutline ? parent.fill : Theme.boxed ? parent.outline : "transparent"
    }

    Item {
        id: glass
        visible: parent.sunken
        anchors.fill: parent
        Rectangle {
            anchors.fill: parent
            color: "#0b0b0b"
        }
        Rectangle {
            width: glass.width
            height: 2
            color: "#000000"
        }
        Rectangle {
            width: 2
            height: glass.height
            color: "#000000"
        }
        Rectangle {
            y: glass.height - 2
            width: glass.width
            height: 2
            color: Theme.border
        }
        Rectangle {
            x: glass.width - 2
            width: 2
            height: glass.height
            color: Theme.border
        }
        // where the edges meet (bottom-left, top-right) they split on the diagonal, as on Motif
        Rectangle {
            y: glass.height - 2
            width: 1
            height: 1
            color: "#000000"
        }
        Rectangle {
            x: glass.width - 2
            width: 1
            height: 1
            color: "#000000"
        }
    }

    RowLayout {
        id: inner
        anchors.fill: parent
        anchors.leftMargin: parent.padding + 2
        anchors.rightMargin: parent.padding + 2
        spacing: parent.spacing
    }
}
