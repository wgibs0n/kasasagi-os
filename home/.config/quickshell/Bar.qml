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

        // a grey arrow across the gap, pointing from the readouts at the clock and status island: a double chevron
        // head on the left, a square dot on the right, a 2 px shaft between
        Item {
            id: pointer
            readonly property int inset: 12
            x: center.x + center.width + inset
            width: right.x - x - inset
            height: 10
            anchors.verticalCenter: parent.verticalCenter
            visible: width > 48
            readonly property color ink: Theme.border
            readonly property int stroke: 2
            // a chevron head pointing left, 5 wide and 9 tall in whole-pixel steps
            component Head: Item {
                width: 5
                height: 9
                Repeater {
                    model: 5
                    Rectangle {
                        required property int index
                        x: index
                        y: 4 - index
                        width: 1
                        height: 1 + 2 * index
                        color: pointer.ink
                    }
                }
            }
            Head {
                x: 0
                anchors.verticalCenter: parent.verticalCenter
            }
            Head {
                x: 7
                anchors.verticalCenter: parent.verticalCenter
            }
            Rectangle {
                x: 11
                width: parent.width - x - 4
                height: pointer.stroke
                anchors.verticalCenter: parent.verticalCenter
                color: pointer.ink
            }
            Rectangle {
                x: parent.width - 6
                width: 6
                height: 6
                anchors.verticalCenter: parent.verticalCenter
                color: pointer.ink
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
                // tell-tales, readouts and battery one even 14 px apart (4 + the readouts box's 10 inset)
                spacing: 4

                // the modes as a dashboard's tell-tales, shown only while on, lit white, each in its brackets: LUCID,
                // DIVE (server mode), VEIL (any tunnel up; orange and flashing while one connects), ICE (paranoid mode)
                Row {
                    visible: Lucid.on || ServerMode.on || veilLamp.lit || Paranoid.on || Watch.testing(1)
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 8
                    Bracketed {
                        LcdCell {
                            visible: lit
                            code: "LUCID"
                            lit: Lucid.on || Watch.testing(1)
                        }
                    }
                    Bracketed {
                        LcdCell {
                            visible: lit
                            code: "DIVE"
                            lit: ServerMode.on || Watch.testing(1)
                        }
                    }
                    Bracketed {
                        LcdCell {
                            id: veilLamp
                            readonly property bool connecting: Vpn.connecting || Ovpn.connecting || Tailscale.connecting
                            visible: lit
                            code: "VEIL"
                            lit: connecting || Vpn.activeTunnel !== null || Ovpn.active !== null || Tailscale.exitNode !== null || Watch.testing(1)
                            tone: connecting && !Watch.testing(1) ? Theme.accent : Theme.fg
                            Pulse on opacity {
                                running: veilLamp.connecting
                                onRunningChanged: if (!running) veilLamp.opacity = 1
                            }
                        }
                    }
                    Bracketed {
                        LcdCell {
                            visible: lit
                            code: "ICE"
                            lit: Paranoid.on || Watch.testing(1)
                        }
                    }
                }

                // readouts, each in its brackets: signal, volume, bluetooth, network, keyboard, battery. Volume and the
                // keyboard stay grey until changed or hovered
                Box {
                    id: volBox
                    cut: 6
                    // no frame, the readouts sit straight on the bar
                    outline: "transparent"
                    spacing: 10
                    padding: 8

                    Bracketed {
                        Layout.alignment: Qt.AlignVCenter
                        Item {
                            id: signalIn
                            implicitWidth: signal.implicitWidth
                            implicitHeight: signal.implicitHeight
                        }
                    }
                    Bracketed {
                        Layout.alignment: Qt.AlignVCenter
                        Volume {
                            id: volItem
                            property bool lit: false
                            // lit green while in use
                            // Replika's muted readout ghosts like unlit LCD segments (LcdCell)
                            color: Watch.testing(3) ? Theme.fg : muted ? Theme.edge : lit || volHover.hovered ? Theme.accent : Theme.muted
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
                    }
                    Bracketed {
                        Layout.alignment: Qt.AlignVCenter
                        BluetoothIndicator {
                            id: btInd
                        }
                    }
                    Bracketed {
                        Layout.alignment: Qt.AlignVCenter
                        Network {
                            id: netItem
                        }
                    }
                    // the keyboard layout: grey on the main (first) layout, orange on any other
                    Bracketed {
                        Layout.alignment: Qt.AlignVCenter
                        Language {
                            id: langItem
                            color: Watch.testing(6) ? Theme.fg : Keymap.want > 0 ? Theme.accent : Theme.muted
                        }
                    }
                    // the battery, the row's last readout (its colours are Battery.qml's)
                    Bracketed {
                        Layout.alignment: Qt.AlignVCenter
                        Battery {}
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
