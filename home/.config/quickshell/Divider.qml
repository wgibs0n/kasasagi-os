import QtQuick
import QtQuick.Layouts

// The mark between items on the bar: Replika a crosshair (none in covert).
Item {
    Layout.preferredWidth: 9
    Layout.preferredHeight: 9
    Layout.alignment: Qt.AlignVCenter
    Rectangle { x: 0; y: 4; width: 9; height: 1; color: Theme.muted }
    Rectangle { x: 4; y: 0; width: 1; height: 9; color: Theme.muted }
}
