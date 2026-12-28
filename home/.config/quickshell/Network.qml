import QtQuick
import QtQuick.Layouts
import Quickshell

// Bar network readout (state in NetState). Click: NetworkPanel (Wi-Fi, WireGuard, OpenVPN, Tailscale); right
// click: nm-connection-editor. Reads like a device display: a WF cell on Wi-Fi (the signal in percent after it) or
// ET on ethernet (LcdCell), ERR without internet, LEAK flashing when DNS skips the VPN; offline the cell ghosts.
BarText {
    id: net
    readonly property string kind: NetState.kind
    readonly property int signal: NetState.signal
    readonly property int dbm: NetState.dbm
    readonly property bool error: NetState.error
    // DNS going around the VPN (Exposure.qml) takes over the readout, LEAK flashing in the warning yellow
    readonly property bool leak: Exposure.leak
    // the power-on test (Watch.qml): the full fan, lit white
    readonly property bool test: Watch.testing(5)
    readonly property color tone: test ? Theme.fg : kind === "none" ? Theme.edge : leak ? Theme.warn : error ? Theme.fg : Theme.accent
    textFormat: Text.PlainText
    color: tone
    text: test ? "88" : kind === "none" ? "" : leak ? "Leak" : error ? "ERR" : kind === "wifi" ? String(signal).padStart(2, "0") : ""
    font.features: { "tnum": 1 }
    leftPadding: netCell.width + (text ? 6 : 0)
    LcdCell {
        id: netCell
        anchors.verticalCenter: parent.verticalCenter
        code: net.kind === "ethernet" ? "ET" : "WF"
        filled: false
        lit: net.kind !== "none" || net.test
        tone: net.tone
    }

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
