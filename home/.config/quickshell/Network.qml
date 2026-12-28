import QtQuick
import QtQuick.Layouts
import Quickshell

// Bar network readout (state in NetState). Click: NetworkPanel (Wi-Fi, WireGuard, OpenVPN, Tailscale); right
// click: nm-connection-editor. On the status line: net wifi and its signal, eth, off; err without internet, leak
// flashing when DNS skips the VPN.
StatusText {
    id: net
    readonly property string kind: NetState.kind
    readonly property int signal: NetState.signal
    readonly property int dbm: NetState.dbm
    readonly property bool error: NetState.error
    // DNS going around the VPN (Exposure.qml) takes over the readout, LEAK flashing in the warning yellow
    readonly property bool leak: Exposure.leak
    // the power-on test (Watch.qml): the full fan, lit white
    readonly property bool test: Watch.testing(5)
    readonly property color tone: test ? Theme.fg : kind === "none" ? Theme.muted : leak ? Theme.warn : error ? Theme.warn : Theme.fg
    color: tone
    // net and the link: wifi and its signal, eth, off; err without internet, leak when DNS skips the VPN
    textFormat: Text.StyledText
    text: "<font color='" + Theme.muted + "'>net</font> " + (test ? "wifi 88%" : kind === "none" ? "off" : leak ? "leak"
        : error ? "err" : kind === "ethernet" ? "eth" : "wifi " + String(signal).padStart(2, "\u00a0") + "%")

    Pulse on opacity {
        running: net.leak
        onRunningChanged: if (!running) net.opacity = 1
        alarm: true
    }

    HitArea {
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
}
