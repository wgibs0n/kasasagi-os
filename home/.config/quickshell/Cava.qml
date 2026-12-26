import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Services.Mpris

// Bar radio button, in the volume box: Replika a receiver's display (band cell, frequency or track),
// covert the Infolink ear. Grey while off air. Click: the radio panel.
Item {
    id: root

    readonly property bool idle: !Radio.playing
    // Replika: as wide as the readout's widest state, so a change of station, tape or air never moves the island
    // or the panel anchored to it
    implicitWidth: Theme.icons ? 22 : widest.width
    implicitHeight: Theme.icons ? 18 : meter.height

    HitArea {
        id: tipArea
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

    // Replika: a receiver's display in the volume box, in the bar's LCD language (LcdCell): the band cell (YM / ZM on
    // air, TP for a tape, RX off air; lit while playing), then the frequency or the tape's track in digits. Live colour
    // on air, grey muted; off air it ghosts (888)
    // the widest state (radio, a band cell, four digits), measured unseen: opacity, not visible, so it keeps its size
    Row {
        id: widest
        opacity: 0
        spacing: 6
        LcdCell {
            icon: "radio"
        }
        LcdCell {
            code: "ZM"
        }
        BarText {
            text: "8888"
            font.features: { "tnum": 1 }
        }
    }
    Row {
        id: meter
        visible: !Theme.icons
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
        readonly property bool onAir: Radio.playing
        readonly property var st: Radio.on ? Radio.stations[Radio.current] : null
        // off air (or a paused tape) ghosts like unlit LCD segments; muted on air goes grey
        // the power-on test (Watch.qml): every segment lit
        readonly property bool test: Watch.testing(2)
        readonly property color tone: test ? Theme.fg : !onAir ? "#3a3a3a" : Radio.muted ? Theme.muted : Theme.live
        LcdCell {
            anchors.verticalCenter: parent.verticalCenter
            icon: !meter.st && Radio.tape && !meter.test ? "cassette" : "radio"
            lit: meter.onAir || meter.test
            tone: meter.tone
        }
        // the band (YM / ZM) ahead of the frequency, in a lit cell (ghosted off air)
        LcdCell {
            visible: !!meter.st || meter.test
            anchors.verticalCenter: parent.verticalCenter
            code: meter.st ? (meter.st.band || "rx").toUpperCase() : "88"
            lit: meter.onAir || meter.test
            tone: meter.test ? Theme.fg : Radio.muted ? Theme.muted : Theme.live
        }
        BarText {
            anchors.verticalCenter: parent.verticalCenter
            text: meter.test ? "8888" : meter.st ? (meter.st.freq ? String(meter.st.freq) : "---") : Radio.tape ? String(Radio.tape.no || Radio.tape.at + 1).padStart(2, "0") : "888"
            color: meter.tone
            font.features: { "tnum": 1 }
        }
    }

    Shape {
        id: mark
        visible: Theme.icons
        anchors.centerIn: parent
        width: 22
        height: 18
        preferredRendererType: Shape.CurveRenderer
        readonly property color ink: root.idle ? Theme.muted : Theme.live
        // the implant's nodes pulse while the radio plays
        property real pulse: 1
        SequentialAnimation on pulse {
            running: mark.visible && !root.idle
            loops: Animation.Infinite
            onRunningChanged: if (!running) mark.pulse = 1
            NumberAnimation { to: 0.25; duration: 900; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
        }
        ShapePath {
            strokeColor: mark.ink
            strokeWidth: 1.4
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathSvg { path: "M7.6 16.2C5.2 16.2 4.4 13.6 5.4 12C6.3 10.6 4.8 9.4 4.8 7C4.8 3.8 7.4 1.4 10.6 1.4C13.4 1.4 15.6 3.4 15.9 6" }
        }
        ShapePath {
            strokeColor: mark.ink
            strokeWidth: 1.4
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathSvg { path: "M8.2 7.2C8.2 5.5 9.3 4.4 10.7 4.4C12 4.4 12.9 5.4 12.9 6.6C12.9 7.9 11.7 8.4 11.1 9.2C10.5 10 10.9 11.2 9.8 12" }
        }
        ShapePath {
            strokeColor: mark.ink
            strokeWidth: 1.1
            fillColor: "transparent"
            joinStyle: ShapePath.MiterJoin
            PathSvg { path: "M15.9 6L15.9 9L19 9M13.6 11.6L16 14L19 14" }
        }
        ShapePath {
            strokeColor: "transparent"
            fillColor: Qt.alpha(mark.ink, mark.pulse)
            PathSvg { path: "M19 9A1.4 1.4 0 1 0 21.8 9A1.4 1.4 0 1 0 19 9M19 14A1.4 1.4 0 1 0 21.8 14A1.4 1.4 0 1 0 19 14" }
        }
    }

    // covert: hover tooltip
    HoverTip {
        suppress: media.open
        target: tipArea
        text: Radio.on ? "SIGNAL · " + (Radio.title || Radio.label(Radio.stations[Radio.current])) : Radio.tape ? "SIGNAL · TAPE · " + (Radio.title || Radio.tape.album) : "SIGNAL · OFF AIR"
        hints: [["CLICK", "Radio"]]
    }
}
