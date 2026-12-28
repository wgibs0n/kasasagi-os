import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

// Top bar, one per screen (shell.qml). Three islands: left (workspaces, title), center (clock, notifications),
// right (status tell-tales, readouts, battery). New readouts go in the right island's Box.
PanelWindow {
    id: bar
    required property var modelData

    screen: modelData
    anchors {
        top: true
        left: true
        right: true
    }
    // taller than the bar by its shade; only the bar takes space and clicks
    implicitHeight: Theme.barHeight + Theme.barShade
    exclusiveZone: Theme.barHeight
    mask: Region {
        item: strip
    }
    color: "transparent"
    // hyprland.lua's layer rules match this
    WlrLayershell.namespace: "qs-bar"

    // the strip
    Rectangle {
        id: strip
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: Theme.barHeight
        color: Theme.barFill
    }

    // over the city the backdrop hazes its own top (Backdrop.qml), so the bar draws no shade of its own

    // the drop shadow
    Rectangle {
        visible: Theme.barShade > 0
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: strip.bottom
        height: Theme.barShade
        gradient: Gradient {
            GradientStop { position: 0; color: Theme.barShadow }
            GradientStop { position: 1; color: "transparent" }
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
                    onDoubleClicked: Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.window.float({ action = \"toggle\" })"])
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

        // right: status, readouts, battery
        RowLayout {
            id: right
            anchors.right: parent.right
            anchors.top: parent.top
            spacing: 0

            Island {
                id: firstRight
                cutRight: false
                // tell-tales, readouts and battery one even 14 px apart (Replika: 4 + the readouts box's 10 inset)
                spacing: 4

                // Replika: the modes as a dashboard's tell-tales, shown only while on, lit white. LUCID (eye),
                // DIVE (server mode, chip), VEIL (any tunnel up, a padlock with the tunnel through it; orange and flashing while one connects), ICE
                // (paranoid mode, snowflake)
                Row {
                    visible: Lucid.on || ServerMode.on || veilLamp.lit || Paranoid.on || Watch.testing(1)
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 8
                    LcdCell {
                        visible: lit
                        icon: "view"
                        lit: Lucid.on || Watch.testing(1)
                    }
                    LcdCell {
                        visible: lit
                        icon: "chip"
                        lit: ServerMode.on || Watch.testing(1)
                    }
                    LcdCell {
                        id: veilLamp
                        readonly property bool connecting: Vpn.connecting || Ovpn.connecting || Tailscale.connecting
                        visible: lit
                        icon: "vpn--connection"
                        lit: connecting || Vpn.activeTunnel !== null || Ovpn.active !== null || Tailscale.exitNode !== null || Watch.testing(1)
                        tone: connecting && !Watch.testing(1) ? Theme.accent : Theme.fg
                        SequentialAnimation on opacity {
                            running: veilLamp.connecting
                            loops: Animation.Infinite
                            onRunningChanged: if (!running) veilLamp.opacity = 1
                            NumberAnimation { to: 0.3; duration: 450 }
                            NumberAnimation { to: 1; duration: 450 }
                        }
                    }
                    LcdCell {
                        visible: lit
                        icon: "snowflake"
                        lit: Paranoid.on || Watch.testing(1)
                    }
                }

                // readouts: volume, language, bluetooth, network. Volume and language stay grey until changed or hovered
                // the readouts in three pairs (signal + volume, bluetooth + network, keyboard + battery), a mark between
                Box {
                    id: volBox
                    cut: 6
                    // Replika: no frame, the readouts sit straight on the bar
                    outline: "transparent"
                    spacing: 14
                    padding: 8

                    Item {
                        id: signalIn
                        Layout.alignment: Qt.AlignVCenter
                        implicitWidth: signal.implicitWidth
                        implicitHeight: signal.implicitHeight
                    }
                    Volume {
                        id: volItem
                        property bool lit: false
                        // lit green while in use
                        // Replika's muted readout ghosts like unlit LCD segments (LcdCell)
                        color: Watch.testing(3) ? Theme.fg : muted ? "#3a3a3a" : lit || volHover.hovered ? Theme.green : Theme.muted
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
                    // between the readout pairs (signal + volume | bluetooth + network): a square dot
                    Rectangle {
                        Layout.preferredWidth: 4
                        Layout.preferredHeight: 4
                        Layout.alignment: Qt.AlignVCenter
                        color: Theme.border
                    }
                    BluetoothIndicator {
                        id: btInd
                        Layout.alignment: Qt.AlignVCenter
                    }
                    Network {
                        id: netItem
                        Layout.alignment: Qt.AlignVCenter
                        Layout.maximumWidth: 130
                    }
                    // between the readout pairs (bluetooth + network | keyboard + battery): a square dot
                    Rectangle {
                        Layout.preferredWidth: 4
                        Layout.preferredHeight: 4
                        Layout.alignment: Qt.AlignVCenter
                        color: Theme.border
                    }
                    // the keyboard layout, paired with the battery: grey on the main (first) layout, orange on any other
                    Language {
                        id: langItem
                        Layout.alignment: Qt.AlignVCenter
                        color: Watch.testing(6) ? Theme.fg : Keymap.want > 0 ? Theme.accent : Theme.muted
                    }
                    // the battery, the row's last readout (its colours are Battery.qml's)
                    Battery {
                        Layout.alignment: Qt.AlignVCenter
                    }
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
