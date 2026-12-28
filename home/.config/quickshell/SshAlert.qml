import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Incoming SSH login alarm: the screen edge flashes red three times while a banner (who, from where) holds steady
// for six seconds. `qs ipc call sshalert test` plays it.
Scope {
    id: root
    property string who: ""
    property string ip: ""

    Connections {
        target: Ssh
        function onConnected(user, ip) {
            if (!Paranoid.on)
                return;
            root.who = user;
            root.ip = ip;
            Sound.play("siren");
            show.restart();
            flash.restart();
            hold.restart();
        }
    }

    IpcHandler {
        target: "sshalert"
        function test(): void {
            Ssh.connected("test", "203.0.113.7");
        }
    }

    Timer {
        id: show
        interval: 6600
    }

    PanelWindow {
        id: win
        screen: Theme.focusedScreen
        visible: show.running
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-ssh-alert"
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        mask: Region {}

        Item {
            id: fx
            anchors.fill: parent
            opacity: 0

            Rectangle {
                anchors.fill: parent
                color: "transparent"
                border.width: 10 // raw: the alarm's band round the screen edge
                border.color: Theme.danger
            }
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop { position: 0; color: Qt.alpha(Theme.danger, Theme.low) }
                    GradientStop { position: 0.25; color: "transparent" }
                    GradientStop { position: 0.75; color: "transparent" }
                    GradientStop { position: 1; color: Qt.alpha(Theme.danger, Theme.low) }
                }
            }
        }

        Item {
            id: bn
            anchors.centerIn: parent
            opacity: 0
            width: banner.width
            height: banner.height

            Rectangle {
                id: banner
                width: Math.max(360, msg.implicitWidth + 48)
                height: 64
                color: Theme.bg
                border.width: 2
                border.color: Theme.danger

                Rectangle {
                    x: 2
                    y: 2
                    width: parent.width - 4
                    height: 20
                    color: Theme.danger
                    BarText {
                        anchors.centerIn: parent
                        text: "▲ Achtung · incoming SSH link ▲"
                        color: Theme.fg
                        font.bold: true
                        font.letterSpacing: 2
                        font.pixelSize: Theme.textBody
                        font.family: Theme.face(Theme.textBody)
                    }
                }
                BarText {
                    id: msg
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 32
                    text: (root.who ? root.who + "@" : "") + root.ip
                    color: Theme.fg
                    font.bold: true
                }
            }
        }

        SequentialAnimation {
            id: flash
            loops: 1
            PropertyAction { target: fx; property: "opacity"; value: 1 }
            PauseAnimation { duration: Theme.blinkFast }
            PropertyAction { target: fx; property: "opacity"; value: 0.15 }
            PauseAnimation { duration: Theme.blinkFast }
            PropertyAction { target: fx; property: "opacity"; value: 1 }
            PauseAnimation { duration: Theme.blinkFast }
            PropertyAction { target: fx; property: "opacity"; value: 0.15 }
            PauseAnimation { duration: Theme.blinkFast }
            PropertyAction { target: fx; property: "opacity"; value: 1 }
            PauseAnimation { duration: Theme.blink }
            NumberAnimation { target: fx; property: "opacity"; to: 0; duration: Theme.settle }
        }

        SequentialAnimation {
            id: hold
            PropertyAction { target: bn; property: "opacity"; value: 1 }
            PauseAnimation {
                // the banner stays six seconds (a timeout, not interface motion)
                readonly property int holdMs: 6000
                duration: holdMs
            }
            NumberAnimation { target: bn; property: "opacity"; to: 0; duration: Theme.settle }
        }
    }
}
