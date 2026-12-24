import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth

// Bar Bluetooth readout: BT OFF / ON / n connected; Replika as a device display, a BT cell (LcdCell, ghosted with
// 88 while off) and the connected count in two digits. Click: BluetoothPanel; hover lists the devices.
Item {
    id: bt
    property bool onAccent: false
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var persist: BtPower   // loads the singleton that restores the on/off switch
    readonly property var connected: adapter ? [...adapter.devices.values].filter(d => d.connected) : []

    // Replika: off ghosts like unlit LCD segments (LcdCell)
    // Replika: orange while scanning, white otherwise
    readonly property color tone: !adapter?.enabled ? (Theme.icons ? Theme.muted : "#3a3a3a") : Theme.icons ? (connected.length ? Theme.green : Theme.fg)
        : adapter.discovering ? Theme.accent : Theme.fg

    visible: adapter !== null
    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    RowLayout {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6

        LcdCell {
            visible: !Theme.icons
            Layout.alignment: Qt.AlignVCenter
            code: "BT"
            lit: bt.adapter?.enabled ?? false
            tone: bt.tone
        }
        BarText {
            color: bt.tone
            font.features: { "tnum": 1 }
            text: Theme.icons
                ? Theme.ico(!bt.adapter?.enabled ? 0xf00b2 : bt.connected.length ? 0xf00b1 : 0xf00af, bt.connected.length ? String(bt.connected.length) : "")
                : !bt.adapter?.enabled ? "88" : String(Math.min(99, bt.connected.length)).padStart(2, "0")
        }
    }

    HitArea {
        id: area
        onClicked: panel.open = !panel.open
    }

    // built on first open (LazyPanel.qml)
    LazyPanel {
        id: panel
        BluetoothPanel {
            anchor: bt
            screen: bt.QsWindow.window?.screen ?? null
        }
    }

    // `qs ipc call bluetooth toggle` (Panels.qml): opens on the focused screen, closes elsewhere
    Connections {
        target: Panels
        function onBluetooth(action) {
            const here = bt.QsWindow.window?.screen?.name === Theme.focusedScreen?.name;
            panel.open = here && !panel.open;
        }
    }

    // covert: hover tooltip
    HoverTip {
        suppress: panel.open
        target: area
        text: "Bluetooth · " + (!bt.adapter?.enabled ? "OFF" : bt.connected.length ? bt.connected.map(d => d.name).join(", ") : "ON")
        hints: [["CLICK", "Devices"]]
    }
}
