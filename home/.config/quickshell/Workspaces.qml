import QtQuick
import Quickshell

// Bar workspaces on the status line (Compositor.qml): their numbers side by side, the focused one filled in accent,
// the rest grey; urgent ones blink in warn. Click one, or scroll over them.
Item {
    id: root
    // empty: every workspace
    property string screenName: ""

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    readonly property var shown: Compositor.names.filter(n => !root.screenName || Compositor.workspaces[n]?.output === root.screenName)

    // the wheel over them steps to the next / previous one on this output, wrapping (a notch each; touchpads add up)
    property real wheelSum: 0
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: e => {
            root.wheelSum += e.angleDelta.y || -e.angleDelta.x;
            if (Math.abs(root.wheelSum) < 120)
                return;
            Menus.dismiss();
            Compositor.stepOn(root.screenName, root.wheelSum > 0 ? -1 : 1);
            root.wheelSum = 0;
        }
    }

    Row {
        id: row
        spacing: 0

        Repeater {
            model: root.shown

            // a number with a cell of room each side, a row tall: the focused one filled in accent, bold
            Rectangle {
                id: ws
                required property string modelData
                readonly property var info: Compositor.workspaces[modelData] ?? ({})
                readonly property bool focused: info.focused ?? false
                readonly property bool urgent: info.urgent ?? false
                property bool flash: false
                anchors.verticalCenter: parent.verticalCenter
                width: label.implicitWidth + 2 * Theme.cell
                height: Theme.row
                color: focused ? Theme.accent : hit.containsMouse ? Qt.alpha(Theme.fg, Theme.faint) : "transparent"

                Timer {
                    running: ws.urgent
                    interval: Theme.blink
                    repeat: true
                    onTriggered: ws.flash = !ws.flash
                    onRunningChanged: if (!running) ws.flash = false
                }

                StatusText {
                    id: label
                    anchors.centerIn: parent
                    text: Compositor.label(ws.modelData)
                    color: ws.focused ? Theme.bg : ws.urgent && ws.flash ? Theme.warn : Theme.muted
                    font.bold: ws.focused
                }

                MouseArea {
                    id: hit
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Menus.dismiss();
                        Compositor.activate(ws.modelData);
                    }
                }
            }
        }
    }
}
