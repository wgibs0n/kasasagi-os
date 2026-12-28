import QtQuick
import Quickshell

// Bar workspaces on the status line (Compositor.qml): their numbers, the focused one as a filled block with dark
// ink, the rest grey; urgent ones blink in warn. Click one, or scroll over them.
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
        spacing: 4

        Repeater {
            model: root.shown

            Rectangle {
                id: ws
                required property string modelData
                readonly property var info: Compositor.workspaces[modelData] ?? ({})
                readonly property bool focused: info.focused ?? false
                readonly property bool urgent: info.urgent ?? false
                property bool flash: false
                anchors.verticalCenter: parent.verticalCenter
                // the logo block's measure: a character's room each side
                width: label.implicitWidth + 16
                height: Theme.barHeight - 6
                color: flash ? Theme.warn : focused ? Theme.fg : "transparent"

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
                    color: ws.flash || ws.focused ? Theme.bg : Theme.muted
                }

                MouseArea {
                    anchors.fill: parent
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
