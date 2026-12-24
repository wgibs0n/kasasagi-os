import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

// Top bar, one per screen (shell.qml). Three islands: left (workspaces, title), center (clock, notifications),
// right (status pills, readouts, battery). New readouts go in the right island's Box. Mode looks branch on
// Theme.icons (covert).
PanelWindow {
    id: bar
    required property var modelData

    screen: modelData
    anchors {
        top: true
        left: true
        right: true
    }
    // taller than the bar by covert's shadow, or over the city by the dither's tail; only the bar takes space and clicks
    readonly property int ditherTail: Scenery.city ? 32 : 0
    implicitHeight: Theme.barHeight + Math.max(Theme.barShade, ditherTail)
    exclusiveZone: Theme.barHeight
    mask: Region {
        item: strip
    }
    color: "transparent"
    // hyprland.lua's layer rules match this
    WlrLayershell.namespace: "qs-bar"

    // covert: a solid strip
    Rectangle {
        id: strip
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: Theme.barHeight
        color: Theme.barFill
    }

    // over the city: the readouts sit on ink dithered out from the screen's edge (DitherShadow.qml), running on past the
    // bar's edge so it is still thick behind the islands; only to the bar's edge once windows cover the city
    readonly property var ws: Object.values(Compositor.workspaces).find(w => w.output === bar.screen?.name && w.visible)
    readonly property bool occupied: !!ws && ws.windows > 0
    DitherShadow {
        visible: Scenery.city
        anchors.left: parent.left
        anchors.right: parent.right
        height: Theme.barHeight + (bar.occupied ? 0 : bar.ditherTail)
        color: Theme.bg
        from: 0.9
    }

    // covert: the drop shadow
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
        // the SIGNAL button (click: the radio panel), one per bar, in the readout box by the volume: covert's ear,
        // Replika's RX lamp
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
                visible: title.visible && !Theme.icons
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
                // covert: the unseen-notifications badge by the date (9+)
                Item {
                    Layout.alignment: Qt.AlignVCenter
                    visible: Theme.icons && Notifs.unseen > 0
                    implicitWidth: 20
                    implicitHeight: 20
                    scale: visible ? 1 : 0.4
                    Behavior on scale {
                        NumberAnimation { duration: 260; easing.type: Easing.OutBack }
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: 14
                        height: 14
                        rotation: 45
                        antialiasing: true
                        color: Theme.select
                    }
                    Text {
                        anchors.centerIn: parent
                        text: Notifs.unseen > 9 ? "9+" : String(Notifs.unseen)
                        color: Theme.selectFg
                        font.family: Theme.font
                        font.pixelSize: Notifs.unseen > 9 ? 8 : 10
                        font.bold: true
                    }
                }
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
                // pills / tell-tales, readouts and battery one even 14 px apart (Replika: 4 + the readouts box's 10 inset)
                spacing: Theme.icons ? 14 : 4

                // pills for what's switched on (warnings live on the 監視 badge)
                StatusPill {
                    Layout.alignment: Qt.AlignVCenter
                    kind: "white"
                    icon: true
                    bare: Theme.icons
                    text: Theme.icons ? Theme.ico(0xf0208) : ""
                    visible: Lucid.on && Theme.icons
                }
                StatusPill {
                    Layout.alignment: Qt.AlignVCenter
                    kind: "white"
                    bare: Theme.icons
                    text: Theme.ico(0xf04b3)
                    visible: ServerMode.on && Theme.icons
                }
                // VEIL: the VPN pill, up while any tunnel is (WireGuard, OpenVPN, Tailscale exit node); yellow
                // while connecting
                StatusPill {
                    readonly property bool connecting: Vpn.connecting || Ovpn.connecting || Tailscale.connecting
                    readonly property bool up: Vpn.activeTunnel !== null || Ovpn.active !== null || Tailscale.exitNode !== null
                    Layout.alignment: Qt.AlignVCenter
                    kind: connecting ? "caution" : "info"
                    bare: Theme.icons
                    text: Theme.ico(0xf099d)
                    visible: (connecting || up) && Theme.icons
                }
                // DNS going around the VPN (Exposure.qml); Replika flashes the network readout instead
                StatusPill {
                    Layout.alignment: Qt.AlignVCenter
                    kind: "danger"
                    blink: true
                    bare: Theme.icons
                    text: Theme.ico(0xf0ecc)
                    visible: Exposure.leak && Theme.icons
                }
                // Replika: the modes as a dashboard's tell-tales, shown only while on, lit white. LUCID (eye),
                // DIVE (server mode, chip), VEIL (any tunnel up, a padlock with the tunnel through it; orange and flashing while one connects), ICE
                // (paranoid mode, snowflake; covert shows it in its status triangle)
                Row {
                    visible: !Theme.icons && (Lucid.on || ServerMode.on || veilLamp.lit || Paranoid.on)
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 8
                    LcdCell {
                        visible: lit
                        icon: "view"
                        lit: Lucid.on
                    }
                    LcdCell {
                        visible: lit
                        icon: "chip"
                        lit: ServerMode.on
                    }
                    LcdCell {
                        id: veilLamp
                        readonly property bool connecting: Vpn.connecting || Ovpn.connecting || Tailscale.connecting
                        visible: lit
                        icon: "vpn--connection"
                        lit: connecting || Vpn.activeTunnel !== null || Ovpn.active !== null || Tailscale.exitNode !== null
                        tone: connecting ? Theme.accent : Theme.fg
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
                        lit: Paranoid.on
                    }
                }

                // readouts: volume, language, bluetooth, network. Volume and language stay grey until changed or hovered
                // the readouts in three pairs (signal + volume, bluetooth + network, keyboard + battery), a rule between
                Box {
                    id: volBox
                    cut: 6
                    // Replika: no frame, the readouts sit straight on the bar
                    outline: Theme.icons ? Theme.border : "transparent"
                    spacing: 14
                    // covert draws no frame here, so no inset either: the island's 14 px gap is the only space
                    padding: Theme.icons ? -2 : 8

                    Item {
                        id: signalIn
                        Layout.alignment: Qt.AlignVCenter
                        implicitWidth: signal.implicitWidth
                        implicitHeight: signal.implicitHeight
                    }
                    Volume {
                        id: volItem
                        property bool lit: false
                        // lit while in use: covert gold, Replika green
                        // Replika's muted readout ghosts like unlit LCD segments (LcdCell)
                        color: !Theme.icons && muted ? "#3a3a3a" : lit || volHover.hovered ? (muted ? Theme.muted : Theme.icons ? Theme.accent : Theme.green) : Theme.muted
                        Behavior on color {
                            enabled: Theme.icons
                            ColorAnimation { duration: 260 }
                        }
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
                    // a rule between the readout pairs (signal + volume | bluetooth + network)
                    Rectangle {
                        Layout.preferredWidth: 2
                        Layout.preferredHeight: 14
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
                    // a rule between the readout pairs (bluetooth + network | keyboard + battery)
                    Rectangle {
                        Layout.preferredWidth: 2
                        Layout.preferredHeight: 14
                        Layout.alignment: Qt.AlignVCenter
                        color: Theme.border
                    }
                    // covert: the layout readout, paired with the battery at the row's end (Replika's is below)
                    Language {
                        id: langItem
                        visible: Theme.icons
                        property bool lit: false
                        color: lit || langHover.hovered ? (Theme.icons ? Theme.accent : Theme.amber) : Theme.muted
                        Behavior on color {
                            enabled: Theme.icons
                            ColorAnimation { duration: 260 }
                        }
                        onLayoutChanged: {
                            lit = true;
                            langTimer.restart();
                        }
                        HoverHandler {
                            id: langHover
                        }
                        Timer {
                            id: langTimer
                            interval: 2000
                            onTriggered: langItem.lit = false
                        }
                    }
                    // Replika: the keyboard layout, always shown: grey on the main (first) layout, orange on another
                    Language {
                        visible: !Theme.icons
                        Layout.alignment: Qt.AlignVCenter
                        color: Keymap.want > 0 ? Theme.accent : Theme.muted
                    }
                    // Replika: the battery as the display's last readout, its Carbon icon and figure in `lcdTone` (grey full
                    // or on mains, white otherwise, orange when low)
                    Battery {
                        id: lcdBat
                        visible: !Theme.icons
                        interactive: !Theme.icons
                        Layout.alignment: Qt.AlignVCenter
                        color: lcdTone
                    }
                }

                // covert's battery box; Replika reads the battery in the display window (above)
                Box {
                    visible: Theme.icons
                    // outlined while discharging, or on mains with no battery
                    ring: (!batItem.present || !batItem.full) && !Theme.quietFull
                    cutTopLeft: true
                    outline: batItem.tone
                    // cyan on mains, white charging, yellow full, else the health colour; covert draws its own icon
                    fill: Theme.quietFull ? "transparent" : batItem.tone
                    // covert: frameless, so no inset (the island's 14 px gap parts it from the readouts)
                    padding: Theme.quietFull ? -2 : 8
                    Battery {
                        id: batItem
                        onAccent: true
                        interactive: Theme.icons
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
