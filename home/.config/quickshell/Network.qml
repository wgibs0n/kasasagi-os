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
    readonly property string name: NetState.name
    readonly property int signal: NetState.signal
    readonly property int dbm: NetState.dbm
    readonly property bool radioOn: NetState.radioOn
    readonly property bool error: NetState.error
    // Replika: DNS going around the VPN (Exposure.qml) takes over the readout, LEAK flashing in orange
    readonly property bool leak: Exposure.leak && !Theme.icons
    // the power-on test (Watch.qml): the full fan, lit white
    readonly property bool test: Watch.testing(5) && !Theme.icons
    readonly property color tone: Theme.icons ? (kind === "none" ? Theme.muted : error ? Theme.bad : Theme.good)
        : test ? Theme.fg : kind === "none" ? Theme.shade("#3a3a3a") : leak ? Theme.accent : error ? Theme.fg : Theme.accent
    textFormat: Theme.icons ? Text.RichText : Text.PlainText
    color: tone
    // covert: wifi bars by dBm, ethernet, off, or the alert icon when there's no internet
    text: Theme.icons
        ? Theme.ico(kind === "none" ? (radioOn ? 0xf092f : 0xf092d) : error ? 0xf092b : kind === "ethernet" ? 0xf0200
            : dbm > -55 ? 0xf0928 : dbm > -67 ? 0xf0925 : dbm > -75 ? 0xf0922 : 0xf091f)
        : kind === "none" ? "" : leak ? "LEAK" : error ? "ERR" : kind === "ethernet" ? "LAN" : ""
    font.features: { "tnum": 1 }
    leftPadding: Theme.icons ? 0 : netCell.width + (text ? 6 : 0)
    LcdCell {
        id: netCell
        visible: !Theme.icons
        anchors.verticalCenter: parent.verticalCenter
        // Wi-Fi: the fan lit to the signal (covert's steps) over its unlit rest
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
