import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

// Bar volume readout. Click: AudioPanel · middle: mute · right: pavucontrol · scroll: volume. Shows MIC OFF
// while the mic is muted; headset icon from AudioRoute. Replika reads like a hi-fi display: a lit VL cell (LcdCell,
// ghosted while muted, digits too) and the level in three digits.
BarText {
    id: vol
    property bool onAccent: false

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property real level: sink?.audio?.volume ?? 0
    readonly property bool muted: sink?.audio?.muted ?? false
    readonly property bool micMuted: source?.audio?.muted ?? false
    readonly property bool headphones: AudioRoute.route === "HP"

    text: Theme.icons
        ? Theme.ico(muted ? 0xf0581 : headphones ? 0xf02cb : level < 0.34 ? 0xf057f : level < 0.67 ? 0xf0580 : 0xf057e, muted ? "" : Math.round(level * 100) + "%")
            + (micMuted ? "&nbsp;&nbsp;" + Theme.ico(0xf036d) : "")
        : (muted ? "888" : String(Math.round(level * 100)).padStart(3, "0")) + (micMuted ? "  MIC OFF" : "")
    font.features: { "tnum": 1 }
    leftPadding: Theme.icons ? 0 : volCell.width + 6
    LcdCell {
        id: volCell
        visible: !Theme.icons
        anchors.verticalCenter: parent.verticalCenter
        icon: vol.muted ? "volume--mute" : "volume--up"
        lit: !vol.muted
        tone: vol.color
    }
    color: onAccent ? Theme.bg : muted ? Theme.muted : Theme.fg
    opacity: onAccent && muted ? 0.6 : 1

    PwObjectTracker {
        objects: [vol.sink, vol.source]
    }

    HitArea {
        id: tipArea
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

    // covert: hover tooltip
    HoverTip {
        suppress: panel.open
        target: tipArea
        text: "Volume · " + (vol.muted ? "MUTED" : Math.round(vol.level * 100) + "%")
        hints: [["CLICK", "Mixer"], ["WHEEL", "Level"], ["MMB", "Mute"], ["RMB", "Pavucontrol"]]
    }
}
