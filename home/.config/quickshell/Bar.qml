import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

// Top bar, one per screen (shell.qml): one status line in words, like a terminal's (after iNiR's ANSi family).
// New readouts go in the right row, a StatusSep before each.
PanelWindow {
    id: bar
    required property var modelData

    screen: modelData
    anchors {
        top: true
        left: true
        right: true
    }
    // only the bar takes space and clicks
    implicitHeight: Theme.barHeight
    exclusiveZone: Theme.barHeight
    mask: Region {
        item: strip
    }
    color: "transparent"
    // hyprland.lua's layer rules match this
    WlrLayershell.namespace: "qs-bar"

    // the strip: a terminal row on the panel face, a 1 px rule along its foot
    Rectangle {
        id: strip
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: Theme.barHeight
        color: Theme.bg
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: Theme.edge
        }
    }

    IdleInhibitor {
        window: bar
        enabled: Lucid.on
    }

    // clicks no item takes close the open menu
    MouseArea {
        id: barArea
        anchors.fill: strip
        acceptedButtons: Qt.AllButtons
        onClicked: Menus.dismiss()
        // two-finger sideways swipe: one workspace per swipe on this screen; vertical scrolls pass through (volume uses them)
        property real swept: 0
        property bool stepped: false
        onWheel: w => {
            if (Math.abs(w.angleDelta.x) <= Math.abs(w.angleDelta.y)) {
                w.accepted = false;
                return;
            }
            swipeEnd.restart();
            if (stepped)
                return;
            swept += w.angleDelta.x;
            if (Math.abs(swept) >= 120) {
                Compositor.stepOn(bar.screen?.name ?? "", swept < 0 ? 1 : -1);
                stepped = true;
            }
        }
        // a pause ends the swipe
        Timer {
            id: swipeEnd
            interval: 220
            onTriggered: {
                barArea.swept = 0;
                barArea.stepped = false;
            }
        }
    }

    // the bar's readouts in one item, so the intercept (Wintermute.qml) can smear them like the backdrop's city
    readonly property bool smearing: Scenery.city && Wintermute.active
    Item {
        id: barScene
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: Theme.barHeight

        // the SIGNAL button (click: the radio panel), one per bar, in its slot on the right
        Cava {
            id: signal
            parent: signalIn
            anchors.centerIn: parent
        }

        // one status line, written like a terminal's: words and values with a bar between each, no icons or
        // islands. Left: the system's block, the workspaces, the window title; center: the date and time; right: the
        // modes while on, then the readouts, the telemetry word, the message count and exit

        // left
        RowLayout {
            id: left
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            // the system's name in a filled block. Click: the cheat sheet
            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                // a character's room each side, the row's height less a pixel above and below
                implicitWidth: logo.implicitWidth + 16
                implicitHeight: Theme.barHeight - 6
                color: Theme.accent
                StatusText {
                    id: logo
                    anchors.centerIn: parent
                    text: "kasasagi"
                    color: Theme.bg
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Quickshell.execDetached(["qs", "ipc", "call", "cheatsheet", "toggle"])
                }
            }
            StatusSep {
                visible: workspaces.shown.length > 0
            }
            Workspaces {
                id: workspaces
                Layout.alignment: Qt.AlignVCenter
                screenName: bar.screen?.name ?? ""
            }
            StatusSep {
                visible: title.visible
            }
            // takes the room up to the clock, elided
            WindowTitle {
                id: title
                readonly property real room: center.x - left.x - workspaces.implicitWidth - 180
                Layout.alignment: Qt.AlignVCenter
                Layout.maximumWidth: Math.max(0, Math.min(640, room))
                visible: text.length > 0 && room > 40

                // double-click: toggle floating
                MouseArea {
                    anchors.fill: parent
                    onClicked: Menus.dismiss()
                    onDoubleClicked: Quickshell.execDetached(Compositor.niri ? ["niri", "msg", "action", "toggle-window-floating"] : ["hyprctl", "dispatch", "hl.dsp.window.float({ action = \"toggle\" })"])
                }
            }
        }

        // center: the date and time; slides left if the right side grows into it
        Clock {
            id: center
            anchors.verticalCenter: parent.verticalCenter
            x: Math.round(Math.min((bar.width - width) / 2, right.x - width - 24))
        }

        // right
        RowLayout {
            id: right
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            // the modes as words, shown only while on, in white: lucid, dive (server mode), veil (any tunnel up;
            // accent and flashing while one connects), ice (paranoid mode)
            StatusText {
                id: modes
                readonly property bool connecting: Vpn.connecting || Ovpn.connecting || Tailscale.connecting
                readonly property bool veil: connecting || Vpn.activeTunnel !== null || Ovpn.active !== null || Tailscale.exitNode !== null
                readonly property bool test: Watch.testing(1)
                Layout.alignment: Qt.AlignVCenter
                visible: text.length > 0
                text: [Lucid.on || test ? "lucid" : "", ServerMode.on || test ? "dive" : "", veil || test ? "veil" : "",
                    Paranoid.on || test ? "ice" : ""].filter(w => w).join(" ")
                color: connecting && !test ? Theme.accent : Theme.fg
                Pulse on opacity {
                    running: modes.connecting
                    onRunningChanged: if (!running) modes.opacity = 1
                }
            }
            StatusSep {
                visible: modes.visible
            }
            // the SIGNAL button lives in this slot (the Cava item above is parented here)
            Item {
                id: signalIn
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: signal.implicitWidth
                implicitHeight: signal.implicitHeight
            }
            StatusSep {}
            // volume: grey until changed or hovered
            Volume {
                id: volItem
                Layout.alignment: Qt.AlignVCenter
                property bool lit: false
                color: Watch.testing(3) ? Theme.fg : muted ? Theme.muted : lit || volHover.hovered ? Theme.accent : Theme.fg
                onLevelChanged: if (visible) flash()
                onMutedChanged: if (visible) flash()
                function flash() {
                    lit = true;
                    volTimer.restart();
                }
                HoverHandler {
                    id: volHover
                }
                Timer {
                    id: volTimer
                    interval: 2000
                    onTriggered: volItem.lit = false
                }
            }
            StatusSep {
                visible: btInd.visible
            }
            BluetoothIndicator {
                id: btInd
                Layout.alignment: Qt.AlignVCenter
            }
            StatusSep {}
            Network {
                id: netItem
                Layout.alignment: Qt.AlignVCenter
            }
            StatusSep {}
            // the keyboard layout: white on the main (first) layout, accent on any other
            Language {
                id: langItem
                Layout.alignment: Qt.AlignVCenter
                color: Watch.testing(6) ? Theme.fg : Keymap.want > 0 ? Theme.accent : Theme.fg
            }
            StatusSep {}
            // the battery (its colours are Battery.qml's)
            Battery {
                Layout.alignment: Qt.AlignVCenter
            }
            StatusSep {}
            Status {
                id: kanji
            }
            StatusSep {}
            // unread notifications; blinks with the hourly chime (Watch.qml). Click: the calendar, notifications under it
            StatusText {
                id: msg
                Layout.alignment: Qt.AlignVCenter
                textFormat: Text.StyledText
                text: "<font color='" + Theme.muted + "'>msg</font> " + (Watch.testing(0) ? 8 : Notifs.unseen)
                color: Notifs.unseen > 0 || Watch.testing(0) ? Theme.accent : Theme.fg
                opacity: Watch.blink ? 0.15 : 1
                HitArea {
                    onClicked: Panels.calendar("toggle")
                }
            }
            StatusSep {}
            // the power menu
            StatusText {
                Layout.alignment: Qt.AlignVCenter
                text: "exit"
                color: exitHit.containsMouse ? Theme.accent : Theme.muted
                HitArea {
                    id: exitHit
                    onClicked: Quickshell.execDetached(["qs", "ipc", "call", "power", "toggle"])
                }
            }
        }
    }
    ShaderEffectSource {
        id: barTex
        sourceItem: barScene
        hideSource: bar.smearing
        live: bar.smearing
        visible: false
    }
    ShaderEffect {
        id: barSmear
        anchors.fill: barScene
        visible: bar.smearing
        readonly property vector2d size: Qt.vector2d(width, height)
        property variant source: barTex
        property real level: Wintermute.level
        property real time: 0
        readonly property color tint: Theme.danger
        readonly property real veil: 1
        fragmentShader: Qt.resolvedUrl("shaders/smear.frag.qsb")
        FrameAnimation {
            running: barSmear.visible && !Panels.locked
            onTriggered: barSmear.time += frameTime
        }
    }
}
