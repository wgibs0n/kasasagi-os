pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The network state behind the bar readout (Network.qml), read once for the whole shell rather than per bar:
// nmcli on NetworkManager events (NmEvents) and each minute, the Wi-Fi dBm from /proc/net/wireless every 5 s.
Singleton {
    id: net
    property string kind: "none"   // wifi, ethernet or none
    property string name: ""
    property int signal: 0   // percent
    property int dbm: 0
    property bool radioOn: true
    // "limited": linked, no internet
    property bool error: false
    // a wired or Wi-Fi link coming up
    property bool connecting: false

    function refresh(): void {
        if (!poll.running)
            poll.running = true;
    }

    Process {
        id: poll
        command: ["sh", "-c", "nmcli -t -f TYPE,STATE,CONNECTION device | grep -m1 -E '^(wifi|ethernet):connected:'; nmcli -t -f ACTIVE,SIGNAL device wifi list --rescan no | grep -m1 '^yes:'; echo CONN:$(nmcli networking connectivity); echo RADIO:$(nmcli radio wifi); nmcli -t -f TYPE,STATE device | grep -m1 -E '^(wifi|ethernet):connecting' | sed 's/^/ING:/'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n").filter(l => l.length);
                const conn = lines.find(l => l.startsWith("CONN:"));
                net.error = !!conn && /limited|portal/.test(conn);
                net.radioOn = lines.includes("RADIO:enabled");
                net.connecting = lines.some(l => l.startsWith("ING:"));
                const dev = lines.find(l => /^(wifi|ethernet):connected:/.test(l));
                if (!dev) {
                    net.kind = "none";
                    return;
                }
                const parts = dev.split(":");
                net.kind = parts[0];
                net.name = parts.slice(2).join(":").replace(/\\:/g, ":");
                const wifi = lines.find(l => l.startsWith("yes:"));
                net.signal = wifi ? Number(wifi.split(":")[1]) : 0;
            }
        }
    }

    // re-read on NetworkManager events (NmEvents), and each minute for the signal strength
    Connections {
        target: NmEvents
        function onChanged() {
            net.refresh();
        }
    }
    Timer {
        interval: 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: net.refresh()
    }
    // dBm from /proc/net/wireless every 5 s, no process
    FileView {
        id: wireless
        path: "/proc/net/wireless"
        blockLoading: true
        printErrors: false
    }
    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            wireless.reload();
            const row = wireless.text().split("\n").slice(2).find(l => l.trim().length);
            net.dbm = row ? (Number(row.trim().split(/\s+/)[3]) || 0) : 0;
        }
    }
}
