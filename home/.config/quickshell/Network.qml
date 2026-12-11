import QtQuick
import QtQuick.Layouts
import Quickshell

// Bar network readout (state in NetState). Click: NetworkPanel (Wi-Fi, WireGuard, OpenVPN, Tailscale); right
// click: nm-connection-editor.
BarText {
    id: net
    property bool onAccent: false
    readonly property string kind: NetState.kind
    readonly property string name: NetState.name
    readonly property int signal: NetState.signal
    readonly property int dbm: NetState.dbm
    readonly property bool radioOn: NetState.radioOn
    readonly property bool error: NetState.error
    readonly property color tone: Theme.icons ? (kind === "none" ? Theme.muted : error ? Theme.bad : Theme.good)
        : kind === "none" ? (radioOn ? Theme.fg : Theme.muted) : error ? Theme.fg : Theme.accent
    textFormat: Theme.icons ? Text.RichText : Text.PlainText
    color: tone
    // covert: wifi bars by dBm, ethernet, off, or the alert icon when there's no internet
    text: Theme.icons
        ? Theme.ico(kind === "none" ? (radioOn ? 0xf092f : 0xf092d) : error ? 0xf092b : kind === "ethernet" ? 0xf0200
            : dbm > -55 ? 0xf0928 : dbm > -67 ? 0xf0925 : dbm > -75 ? 0xf0922 : 0xf091f)
        : kind === "ethernet" && !error ? "ETH" : "NET " + (kind === "none" ? (radioOn ? "ON" : "OFF") : error ? "ERR" : dbm + "dBm")

    HitArea {
        id: area
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: e => {
            if (e.button === Qt.RightButton)
                Quickshell.execDetached(["nm-connection-editor"]);
            else
                panel.open = !panel.open;
        }
    }

    // built on first open (LazyPanel.qml)
    LazyPanel {
        id: panel
        NetworkPanel {
            anchor: net
            screen: net.QsWindow.window?.screen ?? null
            onChanged: NetState.refresh()
        }
    }

    // `qs ipc call network toggle` (Panels.qml): opens on the focused screen, closes elsewhere
    Connections {
        target: Panels
        function onNetwork(action) {
            const here = net.QsWindow.window?.screen?.name === Theme.focusedScreen?.name;
            panel.open = here && !panel.open;
        }
    }

    // covert: hover tooltip
    HoverTip {
        suppress: panel.open
        target: area
        text: "Network · " + (net.kind === "none" ? "OFFLINE" : net.name || net.kind)
        hints: [["CLICK", "Network"], ["RMB", "Connections"]]
    }
}
