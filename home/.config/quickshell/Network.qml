import QtQuick
import QtQuick.Layouts
import Quickshell

// Bar network readout (state in NetState). Click: NetworkPanel (Wi-Fi, WireGuard, OpenVPN, Tailscale); right
// click: nm-connection-editor. Replika reads like a device display: a WF or ET cell (LcdCell, unlit while offline),
// then the signal in dBm, LAN on ethernet, ERR without internet; white connected, orange while a link comes up,
// offline it ghosts like unlit LCD segments (888).
BarText {
    id: net
    property bool onAccent: false
    readonly property string kind: NetState.kind
    readonly property string name: NetState.name
    readonly property int signal: NetState.signal
    readonly property int dbm: NetState.dbm
    readonly property bool radioOn: NetState.radioOn
    readonly property bool error: NetState.error
    readonly property bool connecting: NetState.connecting
    readonly property color tone: Theme.icons ? (kind === "none" ? Theme.muted : error ? Theme.bad : Theme.good)
        : connecting ? Theme.accent : kind === "none" ? "#3a3a3a" : Theme.fg
    textFormat: Theme.icons ? Text.RichText : Text.PlainText
    color: tone
    // covert: wifi bars by dBm, ethernet, off, or the alert icon when there's no internet
    text: Theme.icons
        ? Theme.ico(kind === "none" ? (radioOn ? 0xf092f : 0xf092d) : error ? 0xf092b : kind === "ethernet" ? 0xf0200
            : dbm > -55 ? 0xf0928 : dbm > -67 ? 0xf0925 : dbm > -75 ? 0xf0922 : 0xf091f)
        : kind === "none" ? (connecting ? "---" : "888") : error ? "ERR" : kind === "ethernet" ? "LAN" : String(dbm)
    font.features: { "tnum": 1 }
    leftPadding: Theme.icons ? 0 : netCell.width + 6
    LcdCell {
        id: netCell
        visible: !Theme.icons
        anchors.verticalCenter: parent.verticalCenter
        code: net.kind === "ethernet" ? "ET" : "WF"
        lit: net.kind !== "none" || net.connecting
        tone: net.tone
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
