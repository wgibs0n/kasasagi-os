pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// THE SPRAWL's district of the day (netmap/index.json, rotated on Survey's day) and the weather falling on it now:
// Open-Meteo's current rain, showers, snowfall and 10 m wind at the district's centre (only those coordinates go
// out), fetched while the city is on screen and every 15 minutes after. By hand: `qs ipc call sprawl rain <mm/h|off>`,
// `snow <cm/h|off>`, `showers <0..1|off>`, `wind <m/s|off>`, `windfrom <degrees|off>` (where it blows from, 0 north).
Singleton {
    id: root

    property var districts: []
    readonly property var district: districts.length ? districts[((Survey.day + Survey.shift) % districts.length + districts.length) % districts.length] : null
    readonly property string id: district?.id ?? ""

    // the live values: rain and showers in mm an hour, snow in cm an hour
    property real liveRain: 0
    property real liveShowers: 0
    property real liveSnow: 0
    // m/s, and the compass bearing it blows from
    property real liveWind: 0
    property real liveWindFrom: 0
    // by hand, NaN for the live value
    property real rainOverride: NaN
    property real snowOverride: NaN
    property real showeryOverride: NaN
    property real windOverride: NaN
    property real windFromOverride: NaN
    readonly property real wind: isNaN(windOverride) ? liveWind : windOverride
    readonly property real windFrom: isNaN(windFromOverride) ? liveWindFrom : windFromOverride

    // mm of rain an hour; cm of snow an hour
    readonly property real rate: isNaN(rainOverride) ? liveRain + liveShowers : rainOverride
    readonly property real snowRate: isNaN(snowOverride) ? liveSnow : snowOverride
    // snow wins when both fall: the flakes read better than the streaks
    readonly property bool snowing: snowRate > 0
    readonly property bool falling: snowing || rate > 0
    // 0 steady .. 1 all showers: how patchy it comes
    readonly property real showery: isNaN(showeryOverride) ? (rate > 0 && isNaN(rainOverride) ? liveShowers / rate : 0) : showeryOverride
    // 0 dry .. 1 a downpour (10 mm/h) or heavy snow (2 cm/h), on a square root so a drizzle still shows
    readonly property real strength: Math.max(0, Math.min(1, snowing ? Math.sqrt(snowRate / 2) : Math.sqrt(rate / 10)))

    // how wet the streets are: soaks in over about a minute of rain, dries over about ten once it stops (snow
    // leaves them dry)
    property real wet: 0
    Timer {
        interval: 1000
        running: Scenery.city && (root.wet > 0.001 || (root.rate > 0 && !root.snowing))
        repeat: true
        onTriggered: {
            const target = root.snowing ? 0 : Math.min(1, root.rate > 0 ? 0.4 + 0.6 * root.strength : 0);
            root.wet += (target - root.wet) * (target > root.wet ? 0.05 : 0.005);
            if (root.wet < 0.001)
                root.wet = 0;
        }
    }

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
                    const perHour = 3600 / (c.interval || 900);
                    root.liveRain = (c.rain ?? 0) * perHour;
                    root.liveShowers = (c.showers ?? 0) * perHour;
                    root.liveSnow = (c.snowfall ?? 0) * perHour;
                    root.liveWind = c.wind_speed_10m ?? 0;
                    root.liveWindFrom = c.wind_direction_10m ?? 0;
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
            + "&current=rain,showers,snowfall,wind_speed_10m,wind_direction_10m&wind_speed_unit=ms"];
        fetch.running = true;
    }
    onIdChanged: {
        liveRain = 0;
        liveShowers = 0;
        liveSnow = 0;
        liveWind = 0;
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

    function amount(v: string): real {
        const n = parseFloat(v);
        return /^off$/i.test(v) || v === "" || isNaN(n) ? NaN : Math.max(0, n);
    }
    IpcHandler {
        target: "sprawl"
        // mm an hour (0.4 a drizzle, 3 steady rain, 12 a downpour), or "off" for the live rate
        function rain(rate: string): void {
            root.rainOverride = root.amount(rate);
        }
        // cm an hour (0.2 light, 2 heavy), or "off"
        function snow(rate: string): void {
            root.snowOverride = root.amount(rate);
        }
        // m/s (2 still calm, 8 windy, 15 a gale), or "off"
        function wind(speed: string): void {
            root.windOverride = root.amount(speed);
        }
        // the bearing it blows from (0 north, 90 east), or "off"
        function windfrom(degrees: string): void {
            const v = root.amount(degrees);
            root.windFromOverride = isNaN(v) ? NaN : v % 360;
        }
        // 0 steady .. 1 showers, or "off"
        function showers(share: string): void {
            const v = root.amount(share);
            root.showeryOverride = isNaN(v) ? NaN : Math.min(1, v);
        }
    }
}
