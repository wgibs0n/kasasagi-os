import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// Bar radio button, first on the status line: the transport mark, sig and the band. Grey while off air.
// Click: the radio panel.
Item {
    id: root

    implicitWidth: meter.width
    implicitHeight: meter.height

    HitArea {
        padX: 6
        onClicked: media.open = !media.open
    }

    // built on first open (LazyPanel.qml)
    LazyPanel {
        id: media
        MediaPanel {
            anchor: root
            screen: root.QsWindow.window?.screen ?? null
            tab: "signal"
        }
    }

    // `qs ipc call media toggle|playpause|next|previous` (Panels.qml). Playback goes to the focused screen's
    // player only, so it runs once
    Connections {
        target: Panels
        function onMedia(action) {
            const here = root.QsWindow.window?.screen?.name === Theme.focusedScreen?.name;
            if (action === "toggle")
                media.open = here && !media.open;
            else if (action === "tape") {
                if (!here)
                    media.open = false;
                else if (!media.open) {
                    if (!Radio.tapeView)
                        media.use(p => p.toggleTape());
                    media.open = true;
                } else
                    media.use(p => p.toggleTape());
            } else if (!here)
                return;
            // with a tape in, the keys drive the tape
            else if (Radio.tape && action === "playpause")
                Radio.tapePause();
            else if (Radio.tape && action === "next")
                Radio.tapeStep(1);
            else if (Radio.tape && action === "previous")
                Radio.tapeStep(-1);
            else if (action === "playpause")
                media.use(p => p.player?.togglePlaying());
            else if (action === "next")
                media.use(p => p.player?.next());
            else if (action === "previous")
                media.use(p => p.player?.previous());
        }
    }

    // the receiver on the status line: a transport mark (|> on air, || muted, [] off air), then sig and the band (YM /
    // ZM, tp for a tape, rx off air): always the same width, so the radio panel never shifts
    StatusText {
        id: meter
        anchors.centerIn: parent
        readonly property bool onAir: Radio.playing
        readonly property var st: Radio.on ? Radio.stations[Radio.current] : null
        readonly property bool test: Watch.testing(2)
        readonly property string band: test ? "88" : st ? (st.band || "rx").toLowerCase() : Radio.tape ? "tp" : "rx"
        textFormat: Text.StyledText
        text: "<font color='" + (onAir || test ? (Radio.muted ? Theme.muted : Theme.accent) : Theme.edge) + "'>"
            + (!onAir && !test ? "[]" : Radio.muted ? "||" : "|&gt;") + "</font> "
            + "<font color='" + Theme.muted + "'>sig</font> "
            + "<font color='" + (onAir || test ? Theme.fg : Theme.edge) + "'>" + band + "</font>"
    }
}
