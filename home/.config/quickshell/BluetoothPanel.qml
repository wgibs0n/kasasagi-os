import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import QtQuick.Shapes
import Quickshell.Wayland

// Bluetooth panel as an inventory: paired devices in slots (click: connect / disconnect, ✕ forgets), nearby ones
// as dashed slots while scanning (click: pair, trust, connect). Scans only while open.
// Keys: H J K L move, Enter connects or pairs, X forgets, O adapter on / off.
Item {
    id: root
    // the bar item it opens under (the indicator passes itself: built by LazyPanel, its parent is a Loader)
    property Item anchor: parent
    property bool open: false
    property var screen: null

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool enabled: adapter?.enabled ?? false
    readonly property var devices: adapter ? [...adapter.devices.values] : []
    readonly property var paired: devices.filter(d => d.paired || d.bonded)
        .sort((a, b) => (b.connected - a.connected) || a.name.localeCompare(b.name))
    // hide unnamed (MAC-only) devices
    readonly property var nearby: devices.filter(d => !d.paired && !d.bonded && d.name && d.name.replace(/[-:]/g, "") !== d.address.replace(/:/g, ""))
        .sort((a, b) => (iconFor(a) === "bluetooth") - (iconFor(b) === "bluetooth") || a.name.localeCompare(b.name))
    readonly property int nearbyShown: 6

    property string status: ""
    property bool statusBad: false

    readonly property bool keyed: btPanel.viaKeys
    property int sec: 0          // 0 paired, 1 nearby
    property int idx: 0
    readonly property var found: nearby.slice(0, nearbyShown)
    readonly property var keyList: sec === 0 ? paired : found
    readonly property var keyDev: keyed ? keyList[Math.min(idx, keyList.length - 1)] ?? null : null
    function keyMove(dx, dy) {
        const P = paired.length, N = found.length;
        if (dx) {
            const n = sec === 0 ? P : N;
            idx = Math.max(0, Math.min(n - 1, idx + dx));
        } else if (dy > 0) {
            const n = sec === 0 ? P : N;
            if (idx + 3 < n)
                idx += 3;
            else if (sec === 0 && N) {
                sec = 1;
                idx = Math.min(idx % 3, N - 1);
            }
        } else if (dy < 0) {
            if (idx - 3 >= 0)
                idx -= 3;
            else if (sec === 1 && P) {
                sec = 0;
                idx = Math.min(Math.floor((P - 1) / 3) * 3 + idx % 3, P - 1);
            }
        }
        Sound.play("tick");
    }
    function key(e) {
        const d = keyDev;
        switch (e.key) {
        case Qt.Key_H:
        case Qt.Key_Left:
            keyMove(-1, 0);
            break;
        case Qt.Key_L:
        case Qt.Key_Right:
            keyMove(1, 0);
            break;
        case Qt.Key_J:
        case Qt.Key_Down:
            keyMove(0, 1);
            break;
        case Qt.Key_K:
        case Qt.Key_Up:
            keyMove(0, -1);
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            if (!d || d.pairing || d.state === BluetoothDeviceState.Connecting || d.state === BluetoothDeviceState.Disconnecting)
                return;
            if (sec === 0)
                d.connected ? d.disconnect() : d.connect();
            else {
                root.status = "Pairing with " + d.name + "…";
                root.statusBad = false;
                root.pairingDevice = d;
                d.pair();
            }
            Sound.play("click");
            break;
        case Qt.Key_X:
            if (!d || sec !== 0)
                return;
            d.forget();
            idx = Math.max(0, idx - 1);
            Sound.play("click");
            break;
        case Qt.Key_O:
            if (!adapter)
                return;
            adapter.enabled = !enabled;
            if (adapter.enabled)
                scanAfterOn.restart();
            Sound.play("click");
            break;
        default:
            return;
        }
        e.accepted = true;
    }
    function iconFor(d) {
        const i = d.icon ?? "";
        if (/headset|headphone|earbud/.test(i)) return "headphones";
        if (/audio|speaker/.test(i)) return "volume--up";
        if (/mouse/.test(i)) return "touch--1";
        if (/keyboard/.test(i)) return "keyboard";
        if (/phone/.test(i)) return "mobile";
        if (/computer/.test(i)) return "screen";
        if (/gaming|joystick/.test(i)) return "game--console";
        return "bluetooth";
    }

    // pairing is async: trust + connect when it lands; gives up after 30 s
    property var pairingDevice: null
    Timer {
        interval: 30000
        running: root.pairingDevice !== null
        onTriggered: {
            root.pairingDevice.cancelPair();
            root.status = "Pairing with " + root.pairingDevice.name + " timed out";
            root.statusBad = true;
            root.pairingDevice = null;
        }
    }
    Connections {
        target: root.pairingDevice
        function onPairedChanged() {
            if (root.pairingDevice?.paired) {
                root.pairingDevice.trusted = true;
                root.pairingDevice.connect();
                root.status = "Paired with " + root.pairingDevice.name;
                root.statusBad = false;
                root.pairingDevice = null;
            }
        }
        function onPairingChanged() {
            if (root.pairingDevice && !root.pairingDevice.pairing && !root.pairingDevice.paired) {
                root.status = "Could not pair with " + root.pairingDevice.name;
                root.statusBad = true;
                root.pairingDevice = null;
            }
        }
    }

    onOpenChanged: {
        status = "";
        if (adapter && enabled)
            adapter.discovering = open;
        if (open) {
            sec = paired.length ? 0 : 1;
            idx = 0;
        }
    }

    DropPanel {
        id: btPanel
        onKeyPressed: e => root.key(e)
        title: "Bluetooth"
        open: root.open
        anchorItem: root.anchor
        // 3 slots + gaps + insets, so nothing clips
        panelWidth: 3 * 112 + 2 * 10 + 48
        panelHeight: Math.min(content.implicitHeight + 28, 600)
        onCloseRequested: root.open = false
        hoverOpen: false

        Flickable {
            anchors.fill: parent
            anchors.margins: 16
            anchors.topMargin: 12
            contentHeight: content.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: content
                width: parent.width
                spacing: 10

                // the adapter switch rides the inventory's caption
                PanelHeading {
                    text: root.enabled ? "Inventory  " + root.paired.filter(d => d.connected).length + "/" + root.paired.length : "Inventory"
                    tag: root.enabled ? "On" : "Off"
                    tagOn: root.enabled
                    onTagClicked: {
                        if (!root.adapter)
                            return;
                        root.adapter.enabled = !root.enabled;
                        if (root.adapter.enabled)
                            scanAfterOn.restart();
                    }
                }
                Timer {
                    id: scanAfterOn
                    interval: 800
                    onTriggered: if (root.open && root.enabled) root.adapter.discovering = true
                }

                BarText {
                    Layout.fillWidth: true
                    text: root.status
                    visible: root.status.length > 0
                    color: Theme.fg
                    font.pixelSize: Theme.textBody
                    font.family: Theme.face(Theme.textBody)
                    wrapMode: Text.Wrap
                    // a failure on the danger plate
                    leftPadding: root.statusBad ? 6 : 0
                    rightPadding: root.statusBad ? 6 : 0
                    topPadding: root.statusBad ? 2 : 0
                    bottomPadding: root.statusBad ? 2 : 0
                    Rectangle {
                        visible: root.statusBad
                        z: -1
                        anchors.fill: parent
                        color: Theme.danger
                    }
                }

                EmptySlot {
                    text: root.adapter ? "Bluetooth is off" : "No bluetooth adapter"
                    visible: !root.enabled
                }

                Grid {
                    visible: root.enabled && root.paired.length > 0
                    Layout.margins: 4
                    columns: 3
                    spacing: 10
                    Repeater {
                        // ScriptModel: the list churns while scanning; a plain array rebuilds every slot
                        model: ScriptModel {
                            values: root.enabled ? root.paired : []
                        }
                        Slot {
                            required property var modelData
                            required property int index
                            section: 0
                            slotIndex: index
                            device: modelData
                            onActivated: device.connected ? device.disconnect() : device.connect()
                        }
                    }
                }

                SlotLabel {
                    visible: root.enabled
                    text: "Nearby · " + root.nearby.length + ((root.adapter?.discovering ?? false) ? " · Scanning" : "")
                }
                // not clipped: the hover square reaches 4 px past the slots
                Item {
                    id: scanArea
                    visible: root.enabled
                    readonly property bool scanning: (root.adapter?.discovering ?? false) && root.open
                    property real beamY: -40
                    Layout.fillWidth: true
                    Layout.margins: 4
                    implicitHeight: nearbyGrid.implicitHeight + 1

                    Grid {
                        id: nearbyGrid
                        columns: 3
                        spacing: 10
                        Repeater {
                            // at least one row, placeholders for empties
                            model: Math.max(3, Math.min(root.nearbyShown, Math.ceil(root.nearby.length / 3) * 3))
                            Slot {
                                required property int index
                                section: 1
                                slotIndex: index
                                readonly property var dev: root.nearby[index] ?? null
                                device: dev
                                dashed: true
                                onActivated: {
                                    if (!dev)
                                        return;
                                    root.status = "Pairing with " + dev.name + "…";
                                    root.statusBad = false;
                                    root.pairingDevice = dev;
                                    dev.pair();
                                }
                            }
                        }
                    }
                    NumberAnimation on beamY {
                        running: scanArea.scanning
                        loops: Animation.Infinite
                        from: -40
                        to: nearbyGrid.implicitHeight + 20
                        // the scan beam's sweep, top to bottom (not interface motion)
                        readonly property int sweepMs: 2400
                        duration: sweepMs
                        onRunningChanged: if (!running) scanArea.beamY = -40
                    }
                    Item {
                        visible: scanArea.scanning
                        width: parent.width
                        height: nearbyGrid.implicitHeight
                        clip: true
                        Rectangle {
                            y: scanArea.beamY - height + 2
                            width: parent.width
                            height: 36
                            gradient: Gradient {
                                GradientStop { position: 0; color: "transparent" }
                                GradientStop { position: 1; color: Qt.alpha(Theme.cyan, Theme.low) }
                            }
                        }
                        Rectangle {
                            y: scanArea.beamY
                            width: parent.width
                            height: 2
                            color: Theme.cyan
                        }
                    }
                }

                ActionText {
                    Layout.alignment: Qt.AlignRight
                    // the tool it opens (bluetoothctl where bluetui is missing)
                    text: "Bluetui"
                    boxed: true
                    onClicked: {
                        root.open = false;
                        Quickshell.execDetached(["kitty", "sh", "-c", "command -v bluetui >/dev/null && exec bluetui; exec bluetoothctl"]);
                    }
                }
            }
        }
    }

    // a group caption over the slots
    component SlotLabel: PanelHeading {
        Layout.topMargin: 2
    }

    component Slot: Item {
        id: slot
        property var device: null
        property bool dashed: false
        property int section: 0
        property int slotIndex: -1
        readonly property bool worked: root.keyed && !!d && root.keyDev === d
        readonly property bool lit: hover.hovered || worked
        readonly property bool swept: dashed && scanArea.scanning && scanArea.beamY > y - 8 && scanArea.beamY < y + height + 8
        onDChanged: if (d && dashed) acquire.restart()
        SequentialAnimation {
            id: acquire
            NumberAnimation { target: slot; property: "opacity"; to: 0.15; duration: Theme.tick }
            NumberAnimation { target: slot; property: "opacity"; to: 1; duration: Theme.tick }
            NumberAnimation { target: slot; property: "opacity"; to: 0.3; duration: Theme.tick }
            NumberAnimation { target: slot; property: "opacity"; to: 1; duration: Theme.tick }
        }
        signal activated
        readonly property var d: device
        readonly property bool connected: d?.connected ?? false
        readonly property bool busy: !!d && (d.pairing || d.state === BluetoothDeviceState.Connecting || d.state === BluetoothDeviceState.Disconnecting)
        readonly property real battery: d?.batteryAvailable ? d.battery * (d.battery <= 1 ? 1 : 0.01) : -1

        width: 112
        height: 100

        Rectangle {
            anchors.fill: parent
            anchors.margins: -4
            color: "transparent"
            border.width: 2
            border.color: Theme.fg
            visible: slot.lit && !!slot.d
        }
        Rectangle {
            visible: !slot.dashed
            anchors.fill: parent
            color: "transparent"
            border.width: slot.connected ? 2 : 1
            border.color: slot.connected ? Theme.accent : Theme.border
            Pulse on opacity {
                running: slot.busy
                onRunningChanged: if (!running) parent.opacity = 1
            }
        }
        Shape {
            visible: slot.dashed
            anchors.fill: parent
            ShapePath {
                strokeColor: slot.swept ? Theme.cyan : slot.d ? Theme.muted : Theme.dim
                strokeWidth: 1
                strokeStyle: ShapePath.DashLine
                dashPattern: [3, 3]
                fillColor: "transparent"
                startX: 0.5
                startY: 0.5
                PathLine { x: slot.width - 0.5; y: 0.5 }
                PathLine { x: slot.width - 0.5; y: slot.height - 0.5 }
                PathLine { x: 0.5; y: slot.height - 0.5 }
                PathLine { x: 0.5; y: 0.5 }
            }
        }

        BarText {
            visible: slot.dashed && !slot.d
            anchors.centerIn: parent
            text: "· · ·"
            color: slot.swept ? Theme.cyan : Theme.dim
            font.pixelSize: Theme.textReadout
            font.family: Theme.face(Theme.textReadout)
            Pulse on opacity {
                running: scanArea.scanning
                onRunningChanged: if (!running) parent.opacity = 1
            }
        }
        Glyph {
            visible: !!slot.d
            anchors.horizontalCenter: parent.horizontalCenter
            y: 18
            icon: slot.d ? root.iconFor(slot.d) : ""
            size: Theme.iconLarge
            ink: slot.connected || slot.lit ? Theme.fg : Theme.muted
        }
        BarText {
            visible: !!slot.d
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
            width: parent.width - 8
            horizontalAlignment: Text.AlignHCenter
            text: slot.d?.name ?? ""
            color: slot.connected ? Theme.fg : Theme.muted
            font.pixelSize: Theme.textBody
            font.family: Theme.face(Theme.textBody)
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }
        // battery notches: yellow from 40%, red from 15%
        Row {
            visible: slot.connected && slot.battery >= 0
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 6
            spacing: 1 // raw: 1 px hairline gaps between the battery cells
            Repeater {
                model: 5
                Rectangle {
                    required property int index
                    width: 3
                    height: 7
                    color: index < Math.round(slot.battery * 5) ? (slot.battery <= 0.15 ? Theme.danger : slot.battery <= 0.4 ? Theme.warn : Theme.fg) : Theme.dim
                }
            }
        }
        ActionText {
            visible: slot.lit && !slot.dashed && !!slot.d
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.margins: 4
            icon: "close"
            font.pixelSize: Theme.textBody
            font.family: Theme.face(Theme.textBody)
            onClicked: slot.d.forget()
        }

        HoverHandler {
            id: hover
            cursorShape: slot.d ? Qt.PointingHandCursor : Qt.ArrowCursor
        }
        TapHandler {
            enabled: !!slot.d && !slot.busy
            onTapped: slot.activated()
        }
    }
}
