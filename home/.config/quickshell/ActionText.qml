import QtQuick
import QtQuick.Layouts

// A word action (CONNECT, FORGET, ...): grey caps, accent on hover. `boxed`: a panel's footer button out to a deeper
// tool: a CDE / Motif push button, raised by a light top-left and a black bottom-right
// bevel; as on Motif it ignores hover, and while pressed the bevel swaps and the face takes the darker arm colour.
BarText {
    id: action
    signal clicked
    property bool boxed: false
    readonly property bool box: boxed
    // forced colour (e.g. on a highlighted row); transparent: its own
    property color ink: "transparent"
    // an icon instead of a word: a Carbon name, at Theme.iconSmall
    property string icon: ""
    readonly property color shown: ink.a > 0 ? ink : box ? Theme.fg : hover.hovered ? Theme.accent : Theme.muted
    color: shown
    // an icon keeps the text's line height; the padding gives it the icon's width
    leftPadding: box ? 12 : icon ? Theme.iconSmall : 0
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
        Item {
            id: plate
            anchors.fill: parent
            readonly property color hi: tap.pressed ? Theme.black : Theme.border
            readonly property color lo: tap.pressed ? Theme.border : Theme.black
            Rectangle {
                anchors.fill: parent
                // the arm colour while pressed
                color: tap.pressed ? Theme.surface : Theme.dim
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
    font.pixelSize: Theme.textBody
    font.family: Theme.face(Theme.textBody)
    font.letterSpacing: 1

    CarbonIcon {
        visible: action.icon !== ""
        anchors.centerIn: parent
        name: action.icon
        size: Theme.iconSmall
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
