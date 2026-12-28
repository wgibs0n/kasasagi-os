import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth

// Bar Bluetooth readout on the status line: bt and the connected device's name, on or off. Click: BluetoothPanel; hover lists
// the devices.
Item {
    id: bt
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var persist: BtPower   // loads the singleton that restores the on/off switch
    readonly property var connected: adapter ? [...adapter.devices.values].filter(d => d.connected) : []

    // off ghosted like unlit LCD segments, white on, green with a device connected
    // the power-on test (Watch.qml): lit white with a figure
    readonly property bool test: Watch.testing(4)
    readonly property color tone: test || connected.length ? Theme.fg : Theme.muted

    visible: adapter !== null
    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    // bt and the first connected device's name (14 characters at most), on or off
    StatusPart {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        name: "bt"
        value: bt.test ? "8" : !bt.adapter?.enabled ? "off" : bt.connected.length ? String(bt.connected[0].name || bt.connected.length).slice(0, 14) : "on"
        color: bt.tone
    }

    HitArea {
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
}
