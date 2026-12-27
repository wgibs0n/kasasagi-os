import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth

// Bar Bluetooth readout: off / on / n connected, the count only while something is; Replika draws the Carbon icon
// (LcdCell, ghosted while off). Click: BluetoothPanel; hover lists the devices.
Item {
    id: bt
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var persist: BtPower   // loads the singleton that restores the on/off switch
    readonly property var connected: adapter ? [...adapter.devices.values].filter(d => d.connected) : []

    // off grey (Replika: ghosted like unlit LCD segments), white on, green with a device connected
    // the power-on test (Watch.qml): lit white with a figure
    readonly property bool test: Watch.testing(4) && !Theme.icons
    readonly property color tone: test ? Theme.fg : !adapter?.enabled ? (Theme.icons ? Theme.muted : Theme.shade("#3a3a3a")) : connected.length ? Theme.green : Theme.fg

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
            icon: bt.adapter?.enabled || bt.test ? "bluetooth" : "bluetooth--off"
            lit: (bt.adapter?.enabled ?? false) || bt.test
            tone: bt.tone
        }
        // like covert, a figure only with devices connected
        BarText {
            visible: Theme.icons || bt.connected.length > 0 || bt.test
            color: bt.tone
            font.features: { "tnum": 1 }
            text: Theme.icons
                ? Theme.ico(!bt.adapter?.enabled ? 0xf00b2 : bt.connected.length ? 0xf00b1 : 0xf00af, bt.connected.length ? String(bt.connected.length) : "")
                : bt.test ? "8" : String(bt.connected.length)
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
