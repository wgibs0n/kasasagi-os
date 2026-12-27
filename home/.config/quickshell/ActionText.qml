import QtQuick
import QtQuick.Layouts

// A word action (CONNECT, FORGET, ...): grey caps, accent on hover. `boxed`: a panel's footer button out to a deeper
// tool: covert's bordered box; Replika's a CDE / Motif push button, raised by a light top-left and a black bottom-right
// bevel; as on Motif it ignores hover, and while pressed the bevel swaps and the face takes the darker arm colour.
BarText {
    id: action
    signal clicked
    property bool boxed: false
    readonly property bool bevel: boxed && !Theme.icons
    readonly property bool box: boxed
    // forced colour (e.g. on a highlighted row); transparent: its own
    property color ink: "transparent"
    // an icon instead of a word: its Nerd Font codepoint (Replika draws the Carbon icon it maps to, Carbon.qml)
    property int code: 0
    readonly property string carbon: code ? Carbon.name(code) : ""
    readonly property color shown: ink.a > 0 ? ink : box ? Theme.fg : hover.hovered ? Theme.accent : Theme.muted
    text: code ? Theme.glyph(code) : ""
    color: carbon ? "transparent" : shown
    leftPadding: box ? 12 : 0
    rightPadding: box ? 12 : 0
    topPadding: box ? 5 : 0
    bottomPadding: box ? 5 : 0
    // air under the box so it clears the panel's bottom edge
    Layout.bottomMargin: box ? 6 : 0
    // the box under the label, kept to one negative-z child (a second one hid the label)
    Item {
        visible: action.box
        z: -1
        anchors.fill: parent
        Rectangle {
            visible: !action.bevel
            anchors.fill: parent
            color: hover.hovered ? Theme.lift : Qt.alpha(Theme.chip, 0.85)
            border.width: 1
            border.color: hover.hovered ? Theme.fg : Qt.alpha(Theme.fg, 0.3)
        }
        Item {
            id: plate
            visible: action.bevel
            anchors.fill: parent
            readonly property color hi: tap.pressed ? Theme.shade("#000000") : Theme.border
            readonly property color lo: tap.pressed ? Theme.border : Theme.shade("#000000")
            Rectangle {
                anchors.fill: parent
                // the arm colour while pressed
                color: tap.pressed ? Theme.shade("#1c1c1c") : Theme.dim
            }
            // the bevel, 2 px: top and left in one light, bottom and right in the other
            Rectangle {
                width: plate.width
                height: 2
                color: plate.hi
            }
            Rectangle {
                width: 2
                height: plate.height
                color: plate.hi
            }
            Rectangle {
                y: plate.height - 2
                width: plate.width
                height: 2
                color: plate.lo
            }
            Rectangle {
                x: plate.width - 2
                width: 2
                height: plate.height
                color: plate.lo
            }
            // where the two lights meet (bottom-left, top-right) the edges split on the diagonal, as on Motif
            Rectangle {
                y: plate.height - 2
                width: 1
                height: 1
                color: plate.hi
            }
            Rectangle {
                x: plate.width - 2
                width: 1
                height: 1
                color: plate.hi
            }
        }
    }
    font.pixelSize: Theme.fontSize - 2
    font.letterSpacing: 1

    CarbonIcon {
        visible: action.carbon !== ""
        anchors.centerIn: parent
        name: action.carbon
        size: action.font.pixelSize
        color: action.shown
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor
    }
    TapHandler {
        id: tap
        onTapped: action.clicked()
    }
}
