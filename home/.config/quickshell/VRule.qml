import QtQuick
import QtQuick.Layouts

// The rule between bar readouts: a 1 px vertical hairline, the height of an LCD cell.
Rectangle {
    Layout.alignment: Qt.AlignVCenter
    implicitWidth: 1
    implicitHeight: 16
    color: Theme.border
}
