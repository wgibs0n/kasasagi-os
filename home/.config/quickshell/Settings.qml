pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Preferences from the battery panel (DisplayControls), saved in ~/.local/state/quickshell/settings.json.
// The hourly chime (Watch.qml), toggled from the inbox. Night light: off / auto (sunset to sunrise, Sun.qml) / on, and its warmth; runs wlsunset while warm.
Singleton {
    id: root

    property string nightMode: "off"     // "off" | "auto" | "on"
    property int nightTemp: 4500         // kelvin at night (6500 = neutral; 4500 is gammastep's default)
    property bool chime: true            // Replika's hourly chime (Watch.qml)
    property bool loaded: false

    FileView {
        id: file
        path: UserDirs.stateDir + "/settings.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const j = JSON.parse(text());
                root.nightMode = ["off", "auto", "on"].includes(j.nightMode) ? j.nightMode : "off";
                root.nightTemp = Math.max(2500, Math.min(6000, j.nightTemp ?? 4500));
                root.chime = j.chime ?? true;
            } catch (e) {}
            root.loaded = true;
        }
        onLoadFailed: root.loaded = true
    }

    function save() {
        file.setText(JSON.stringify({ nightMode: nightMode, nightTemp: nightTemp, chime: chime }, null, 2) + "\n");
    }
    function setNightMode(m) {
        nightMode = m;
        save();
    }
    function setChime(on) {
        chime = on;
        save();
    }
    function setNightTemp(k) {
        nightTemp = Math.round(k / 100) * 100;
        saveLater.restart();
    }
    // ---------------------------------------------------------------- night light
    // auto needs the weather's place (Weather.qml)
    readonly property bool hasLocation: Weather.lat !== 0 || Weather.lon !== 0
    // wlsunset only knows a day and a night temperature: one kelvin apart they both hold the warmth, whatever its clock
    // says (the shell decides when it is night); the manual times just spare it a location
    readonly property var nightCommand: ["wlsunset", "-t", String(nightTemp), "-T", String(nightTemp + 1), "-S", "06:00", "-s", "18:00"]
    // 19:00-07:00 without a place
    readonly property bool nightWanted: loaded && (nightMode === "on" || (nightMode === "auto" && Sun.night))

    // restarting wlsunset for a new temperature, debounced while dragging
    property bool restarting: false
    onNightCommandChanged: if (gamma.running) {
        restarting = true;
        restartLater.restart();
    }
    Timer {
        id: restartLater
        interval: 400
        onTriggered: root.restarting = false
    }
    Timer {
        id: saveLater
        interval: 600
        onTriggered: root.save()
    }

    Process {
        id: gamma
        running: root.nightWanted && !root.restarting
        // --pdeathsig: dies with the shell, even on SIGKILL
        command: ["setpriv", "--pdeathsig", "TERM", ...root.nightCommand]
        // wlsunset died on its own (not a restart of ours): bring it back after a beat
        onExited: if (root.nightWanted && !root.restarting) gammaRetry.restart()
    }
    Timer {
        id: gammaRetry
        interval: 5000
        onTriggered: if (root.nightWanted && !root.restarting) {
            root.restarting = true;
            restartLater.restart();
        }
    }

    IpcHandler {
        target: "nightlight"
        function off(): void {
            root.setNightMode("off");
        }
        function auto(): void {
            root.setNightMode("auto");
        }
        function on(): void {
            root.setNightMode("on");
        }
        function toggle(): void {
            root.setNightMode(root.nightMode === "off" ? "auto" : "off");
        }
    }
}
