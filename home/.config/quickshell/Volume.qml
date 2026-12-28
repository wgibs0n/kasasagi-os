import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// Bar volume readout. Click: AudioPanel · middle: mute · right: pavucontrol · scroll: volume. On the status line:
// vol, its gauge, the percent; mic off while the mic is muted.
StatusPart {
    id: vol

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property real level: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property bool micMuted: source?.audio?.muted ?? false
    readonly property bool test: Watch.testing(3)

    // vol, the gauge to the level (grey while muted), the percent or mute; mic off after it while the mic is muted
    name: "vol"
    gauge: test ? 0.88 : level
    gaugeInk: muted && !test ? Theme.muted : Theme.accent
    value: (muted && !test ? "mute" : String(test ? 88 : Math.round(level * 100)).padStart(2, "\u00a0") + "%") + (micMuted ? " mic off" : "")
    color: muted ? Theme.muted : Theme.fg

    PwObjectTracker {
        objects: [vol.sink, vol.source]
    }

    HitArea {
        // flush right, where the next readout starts
        anchors.rightMargin: 0
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: e => {
            if (e.button === Qt.RightButton)
                Quickshell.execDetached(["pavucontrol"]);
            else if (e.button === Qt.MiddleButton) {
                if (vol.sink?.audio)
                    vol.sink.audio.muted = !vol.muted;
            } else
                panel.open = !panel.open;
        }
        onWheel: w => {
            // a sideways swipe is the bar's (workspaces), not a volume step
            if (Math.abs(w.angleDelta.x) > Math.abs(w.angleDelta.y)) {
                w.accepted = false;
                return;
            }
            if (!vol.sink?.audio)
                return;
            const step = w.angleDelta.y > 0 ? 0.05 : -0.05;
            // past 100% via wpctl, since Quickshell caps at 100%
            const v = Math.max(0, Math.min(1.5, vol.level + step));
            if (v <= 1)
                vol.sink.audio.volume = v;
            else
                Quickshell.execDetached(["wpctl", "set-volume", "-l", "1.5", String(vol.sink.id), v.toFixed(3)]);
        }
    }

    // built on first open (LazyPanel.qml)
    LazyPanel {
        id: panel
        AudioPanel {
            anchor: vol
            screen: vol.QsWindow.window?.screen ?? null
        }
    }

    // `qs ipc call audio toggle` (Panels.qml): opens on the focused screen, closes elsewhere
    Connections {
        target: Panels
        function onAudio(action) {
            const here = vol.QsWindow.window?.screen?.name === Theme.focusedScreen?.name;
            panel.open = here && !panel.open;
        }
    }
}
