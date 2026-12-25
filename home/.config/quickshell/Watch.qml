pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The Casio's tricks, Replika only. The power-on segment test: on login and unlock every readout lights in full for
// a moment, then settles to its real value one by one, left to right (readouts ask `testing(i)`, i their place on
// the bar: 0 the clock's bell, 1 the tell-tales, 2 signal, 3 volume, 4 bluetooth, 5 network, 6 keyboard, 7 battery).
// The hourly chime: a double beep on the hour and the bell flashing (`blink`); Settings.chime, silent under DND.
Singleton {
    id: root

    // ---------------------------------------------------------------- power-on segment test
    readonly property int count: 8
    // readouts before this place show the truth; `count` = no test running
    property int settled: count
    function testing(i) {
        return settled <= i;
    }
    function selfTest() {
        if (Theme.icons)
            return;
        settled = 0;
        settle.stop();
        hold.restart();
    }
    // everything lit, then one readout every 80 ms
    Timer {
        id: hold
        interval: 600
        onTriggered: settle.start()
    }
    Timer {
        id: settle
        interval: 80
        repeat: true
        onTriggered: {
            root.settled++;
            if (root.settled >= root.count)
                stop();
        }
    }
    // login: once the bar is up; unlock: as the lock screen lifts
    Timer {
        id: soon
        interval: 900
        running: true
        onTriggered: root.selfTest()
    }
    Connections {
        target: Panels
        function onLockedChanged() {
            if (Panels.locked) {
                hold.stop();
                settle.stop();
                root.settled = root.count;
            } else {
                soon.interval = 300;
                soon.restart();
            }
        }
    }

    // ---------------------------------------------------------------- hourly chime
    property bool blink: false
    property int blinks: 0
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
        property int lastMinute: -1
        onMinutesChanged: {
            if (lastMinute >= 0 && minutes === 0)
                root.chime();
            lastMinute = minutes;
        }
    }
    function chime() {
        if (Theme.icons || !Settings.chime || Notifs.dnd || Panels.locked)
            return;
        Sound.play("chime");
        blinks = 6;
        flash.restart();
    }
    Timer {
        id: flash
        interval: 140
        repeat: true
        onTriggered: {
            root.blink = !root.blink;
            if (--root.blinks <= 0) {
                root.blink = false;
                stop();
            }
        }
    }

    // `qs ipc call watch test` replays the segment test; `chime` toggles the hourly chime
    IpcHandler {
        target: "watch"
        function test(): void {
            root.selfTest();
        }
        function chime(): void {
            Settings.setChime(!Settings.chime);
        }
    }
}
