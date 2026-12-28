import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// Bar volume readout. Click: AudioPanel · middle: mute · right: pavucontrol · scroll: volume. Shows MIC OFF
// while the mic is muted. Replika reads like a hi-fi display: a lit VL cell (LcdCell,
// ghosted while muted, digits too) and the level in three digits.
BarText {
    id: vol

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property real level: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property bool micMuted: source?.audio?.muted ?? false

    text: (muted || Watch.testing(3) ? "888" : String(Math.round(level * 100)).padStart(3, "0")) + (micMuted ? "  Mic off" : "")
    font.features: { "tnum": 1 }
    leftPadding: volCell.width + 6
    LcdCell {
        id: volCell
        anchors.verticalCenter: parent.verticalCenter
        // Carbon's speaker by the level: muted or silent, down below half, up from half
        icon: vol.muted && !Watch.testing(3) || vol.level <= 0 && !Watch.testing(3) ? "volume--mute" : vol.level < 0.5 && !Watch.testing(3) ? "volume--down" : "volume--up"
        lit: !vol.muted || Watch.testing(3)
        tone: vol.color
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
