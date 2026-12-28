pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// THE SPRAWL's district of the day (netmap/index.json, rotated on Survey's day) and the rain falling on it now:
// Open-Meteo's current rain and showers at the district's centre (only those coordinates go out), fetched while the
// city is on screen and every 15 minutes after. `qs ipc call sprawl rain <mm/h|off>` sets the rate by hand.
Singleton {
    id: root

    property var districts: []
    readonly property var district: districts.length ? districts[((Survey.day + Survey.shift) % districts.length + districts.length) % districts.length] : null
    readonly property string id: district?.id ?? ""

    // mm of rain an hour; NaN: by hand off
    property real liveRate: 0
    property real rateOverride: NaN
    readonly property real rate: isNaN(rateOverride) ? liveRate : rateOverride
    // 0 dry .. 1 a downpour (10 mm/h and up), on a square root so drizzle still shows
    readonly property real strength: Math.max(0, Math.min(1, Math.sqrt(rate / 10)))

    FileView {
        path: Quickshell.env("HOME") + "/.config/quickshell/netmap/index.json"
        onLoaded: {
            try {
                root.districts = JSON.parse(text());
            } catch (e) {
                root.districts = [];
            }
        }
    }

    Process {
        id: fetch
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const c = JSON.parse(text).current;
                    // the current values are sums over the last `interval` seconds (15 min)
                    root.liveRate = ((c.rain ?? 0) + (c.showers ?? 0)) * 3600 / (c.interval || 900);
                } catch (e) {}
            }
        }
    }
    function refresh(): void {
        const d = district;
        if (!d || fetch.running || !Scenery.city)
            return;
        fetch.command = ["curl", "-sf", "--proto", "=https", "--max-time", "10",
            "https://api.open-meteo.com/v1/forecast?latitude=" + d.lat.toFixed(2) + "&longitude=" + d.lon.toFixed(2)
            + "&current=rain,showers"];
        fetch.running = true;
    }
    onIdChanged: {
        liveRate = 0;
        refresh();
    }
    Connections {
        target: Scenery
        function onCityChanged() {
            root.refresh();
        }
    }
    Timer {
        interval: 15 * 60 * 1000
        running: Scenery.city
        repeat: true
        onTriggered: root.refresh()
    }

    IpcHandler {
        target: "sprawl"
        // mm an hour (2: steady rain, 10: a downpour), or "off" for the live rate
        function rain(rate: string): void {
            const v = parseFloat(rate);
            root.rateOverride = /^off$/i.test(rate) || rate === "" || isNaN(v) ? NaN : Math.max(0, v);
        }
    }
}
