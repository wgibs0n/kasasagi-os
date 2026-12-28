import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

// Top bar, one per screen (shell.qml). Two islands, left (workspaces, title) and center (clock, notifications), and
// on the right the readouts as a status line in words (StatusPart). New readouts go in the right row, a StatusSep
// before each.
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

    // the strip (no fill: over the city the backdrop hazes its own top, Backdrop.qml)
    Item {
        id: strip
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: Theme.barHeight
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
        // the SIGNAL button (click: the radio panel), one per bar, in the readout box by the volume: the RX lamp
        Cava {
            id: signal
            parent: signalIn
            anchors.centerIn: parent
        }

        // left: workspaces, window title
        Island {
            id: left
            animateWidth: false
            cutLeft: false
            anchors.left: parent.left
            anchors.top: parent.top

            Workspaces {
                id: workspaces
                screenName: bar.screen?.name ?? ""
            }

            Divider {
                visible: title.visible
            }

            // takes the room up to the center island, elided
            WindowTitle {
                id: title
                readonly property real room: center.x - left.x - 2 * left.padding - left.cut - workspaces.implicitWidth
                    - 2 * left.spacing - 4 - 8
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

        // center: weather, clock, notifications, rec dot; slides left if the right island grows into it
        Island {
            id: center
            spacing: 6
            cutLeft: false
            cutRight: false
            anchors.top: parent.top
            x: Math.round(Math.min((bar.width - width) / 2, right.x - width - 8))

            Box {
                cutLeft: true
                cutRight: false
                Clock {}
            }

            Status {
                id: kanji
            }
        }

        // right: the readouts written like a terminal's status line (after iNiR's ANSi): named parts three cells apart
        // with a rule between, a cell in from the edge. The modes while on, then sig, net, vol, bt, kbd, bat
        RowLayout {
            id: right
            anchors.right: parent.right
            anchors.rightMargin: Theme.cell
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            // the modes as words, shown only while on: lucid, dive (server mode), veil (any tunnel up; accent and
            // flashing while one connects), ice (paranoid mode)
            StatusPart {
                id: modes
                readonly property bool connecting: Vpn.connecting || Ovpn.connecting || Tailscale.connecting
                readonly property bool veil: connecting || Vpn.activeTunnel !== null || Ovpn.active !== null || Tailscale.exitNode !== null
                readonly property bool test: Watch.testing(1)
                visible: value.length > 0
                value: [Lucid.on || test ? "lucid" : "", ServerMode.on || test ? "dive" : "", veil || test ? "veil" : "",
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
            Network {
                id: netItem
            }
            StatusSep {}
            // volume: accent while changing
            Volume {
                id: volItem
                property bool lit: false
                color: Watch.testing(3) ? Theme.fg : muted ? Theme.muted : lit ? Theme.accent : Theme.fg
                onLevelChanged: if (visible) flash()
                onMutedChanged: if (visible) flash()
                function flash() {
                    lit = true;
                    volTimer.restart();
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
            // the keyboard layout: white on the main (first) layout, accent on any other
            Language {
                id: langItem
                color: Watch.testing(6) ? Theme.fg : Keymap.want > 0 ? Theme.accent : Theme.fg
            }
            StatusSep {}
            // the battery (its colours are Battery.qml's)
            Battery {}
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
