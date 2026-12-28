import QtQuick
import QtQuick.Layouts

// The room between two parts of the status line: three cells, a 1 px rule down the middle of them in the line grey,
// most of a row tall.
Item {
    Layout.alignment: Qt.AlignVCenter
    implicitWidth: 3 * Theme.cell
    implicitHeight: Theme.row
    Rectangle {
        x: Math.floor(Theme.cell * 1.5)
        y: Math.round(Theme.row * 0.14)
        width: 1
        height: Math.round(Theme.row * 0.72)
        color: Theme.border
    }
}
