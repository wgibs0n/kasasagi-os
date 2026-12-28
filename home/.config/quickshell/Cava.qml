import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// Bar radio button, in the volume box: a receiver's display (band cell, frequency or track). Grey while off air.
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

    // a receiver's display in the volume box, in the bar's LCD language (LcdCell): the radio icon and
    // the band cell, YM / ZM on air, TP for a tape, RX off air, always two letters in the monospaced bar font, so the
    // readout never changes width. Live colour on air, grey muted; off air it ghosts
    Row {
        id: meter
        anchors.centerIn: parent
        spacing: 6
        readonly property bool onAir: Radio.playing
        readonly property var st: Radio.on ? Radio.stations[Radio.current] : null
        // off air (or a paused tape) ghosts like unlit LCD segments; muted on air goes grey
        // the power-on test (Watch.qml): every segment lit
        readonly property bool test: Watch.testing(2)
        readonly property color tone: test ? Theme.fg : !onAir ? Theme.edge : Radio.muted ? Theme.muted : Theme.accent
        LcdCell {
            anchors.verticalCenter: parent.verticalCenter
            icon: "radio"
            lit: meter.onAir || meter.test
            tone: meter.tone
        }
        // the band in a lit cell (ghosted off air)
        LcdCell {
            anchors.verticalCenter: parent.verticalCenter
            code: meter.test ? "88" : meter.st ? (meter.st.band || "rx").toUpperCase() : Radio.tape ? "TP" : "RX"
            lit: meter.onAir || meter.test
            tone: meter.test ? Theme.fg : Radio.muted ? Theme.muted : Theme.accent
        }
    }
}
