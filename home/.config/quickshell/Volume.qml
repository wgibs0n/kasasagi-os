import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// Bar volume readout. Click: AudioPanel · middle: mute · right: pavucontrol · scroll: volume. On the status line:
// vol, a block gauge, the percent; mic off while the mic is muted.
StatusText {
    id: vol

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property real level: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property bool micMuted: source?.audio?.muted ?? false

    // vol, a block gauge to the level, the percent (mute while muted, then mic off while the mic is muted)
    textFormat: Text.StyledText
    text: "<font color='" + Theme.muted + "'>vol</font>" + "&nbsp;".repeat(gaugeRoom)
        + (muted && !Watch.testing(3) ? "mute" : String(Watch.testing(3) ? 88 : Math.round(level * 100)).padStart(3, "\u00a0") + "%")
        + (micMuted ? "<font color='" + Theme.muted + "'>&nbsp;mic off</font>" : "")
    // the gauge sits in the gap after "vol" (whole characters, so the figures stay on the text's grid)
    readonly property int gaugeRoom: Math.ceil((gauge.width + 12) / Math.max(1, metrics.averageCharacterWidth))
    FontMetrics {
        id: metrics
        font: vol.font
    }
    StatusGauge {
        id: gauge
        x: metrics.advanceWidth("vol") + 6
        anchors.verticalCenter: parent.verticalCenter
        value: vol.muted ? 0 : vol.level
        ink: vol.color
    }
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
