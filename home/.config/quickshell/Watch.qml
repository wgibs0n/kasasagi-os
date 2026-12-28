pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The Casio's trick: the hourly chime: a double beep on the hour and the bell flashing (`blink`); Settings.chime, silent under DND.
Singleton {
    id: root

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
        if (!Settings.chime || Notifs.dnd || Panels.locked)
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

    // `qs ipc call watch chime` toggles the hourly chime
    IpcHandler {
        target: "watch"
        function chime(): void {
            Settings.setChime(!Settings.chime);
        }
    }
}
