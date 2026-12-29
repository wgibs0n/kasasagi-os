import QtQuick
import QtQuick.Layouts

// A bar cell: children go in a row, padded as if the cell had cut bottom corners (`cut`, off at a screen edge).
Item {
    default property alias content: row.data
    property int padding: 12
    property int spacing: 12
    // size of the diagonal cut on the bottom corners
    property int cut: 8
    // off where the cell meets the screen edge
    property bool cutLeft: true
    property bool cutRight: true

    // whole pixels, so dropdowns line up with the edges
    implicitWidth: Math.round(row.implicitWidth + padding * 2 + (cutLeft ? cut / 2 : 0) + (cutRight ? cut / 2 : 0))
    // centred between the screen's top edge and the focused window's ring: the bar plus the 4 px of niri's gap
    // above the ring
    implicitHeight: Theme.barHeight + 4

    // off for cells whose text changes length (window title), or the neighbours slide
    property bool animateWidth: true

    Behavior on implicitWidth {
        enabled: animateWidth
        NumberAnimation { duration: Theme.fast; easing.type: Theme.ease }
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: parent.spacing
    }
}
