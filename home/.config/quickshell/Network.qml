import QtQuick
import QtQuick.Layouts
import Quickshell

// Bar network readout (state in NetState). Click: NetworkPanel (Wi-Fi, WireGuard, OpenVPN, Tailscale); right
// click: nm-connection-editor. Replika reads like a device display: a Carbon icon (LcdCell), the Wi-Fi fan lit to
// the signal over its ghosted rest, then LAN on ethernet, ERR without internet, LEAK flashing when DNS skips the
// VPN; offline the icon ghosts.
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
    text: kind === "none" ? "" : leak ? "LEAK" : error ? "ERR" : kind === "ethernet" ? "LAN" : ""
    font.features: { "tnum": 1 }
    leftPadding: netCell.width + (text ? 6 : 0)
    LcdCell {
        id: netCell
        anchors.verticalCenter: parent.verticalCenter
        // Wi-Fi: the fan lit to the signal over its unlit rest
        icon: net.test ? "wifi" : net.kind === "ethernet" ? "network--3" : net.kind === "none" ? "wifi--off"
            : net.dbm > -55 ? "wifi" : net.dbm > -67 ? "wifi--2" : net.dbm > -75 ? "wifi--1" : "wifi--0"
        ghostIcon: net.kind === "wifi" ? "wifi" : ""
        lit: net.kind !== "none" || net.test
        tone: net.tone
    }

    SequentialAnimation on opacity {
        running: net.leak
        loops: Animation.Infinite
        onRunningChanged: if (!running) net.opacity = 1
        NumberAnimation { to: 0.3; duration: 450 }
        NumberAnimation { to: 1; duration: 450 }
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
