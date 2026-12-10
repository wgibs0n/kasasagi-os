import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Services.Mpris

// Bar radio button: Replika a chamfered square with transmission bands while on air and a cross off air, covert the
// Infolink ear. Grey while off air. Click: the radio panel.
Item {
    id: root
    property bool onAccent: false

    readonly property bool idle: !Radio.playing
    implicitWidth: Theme.icons ? 22 : signal.width
    implicitHeight: Theme.icons ? 18 : signal.height

    HitArea {
        id: tipArea
        padX: 6
        onClicked: media.open = !media.open
    }

    MediaPanel {
        id: media
        screen: root.QsWindow.window?.screen ?? null
        tab: "signal"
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
                        media.toggleTape();
                    media.open = true;
                } else
                    media.toggleTape();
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
                media.player?.togglePlaying();
            else if (action === "next")
                media.player?.next();
            else if (action === "previous")
                media.player?.previous();
        }
    }

    // Replika: a chamfered square (top-right corner cut). On air, three bands roll out of the bottom-left corner like a
    // transmission, looping, not tied to the sound; off air, a cross. Grey while muted
    Item {
        id: signal
        visible: !Theme.icons
        anchors.centerIn: parent
        width: 26
        height: 26
        readonly property bool onAir: Radio.playing
        readonly property color ink: !onAir || Radio.muted ? Theme.muted : Theme.live

        ChamferFrame {
            anchors.fill: parent
            cut: 6
            cutTop: true
            fill: "transparent"
            stroke: signal.ink
        }

        // the bands: quarter rings round the inner bottom-left corner, travelling out and fading before the cut corner
        Canvas {
            id: bands
            visible: signal.onAir
            anchors.fill: parent
            anchors.margins: 4
            // 0 .. 1 over one band spacing; three bands, a third apart
            property real phase: 0
            onPhaseChanged: requestPaint()
            onVisibleChanged: if (visible) requestPaint()
            onPaint: {
                const g = getContext("2d");
                g.reset();
                g.save();
                g.beginPath();
                g.rect(0, 0, width, height);
                g.clip();
                const reach = width * 1.15, step = reach / 3, band = 2.4;
                g.strokeStyle = signal.ink;
                g.lineWidth = band;
                for (let i = 0; i < 3; i++) {
                    const r = (i + bands.phase) * step;
                    if (r < band)
                        continue;
                    // full near the corner, gone by the far edge
                    g.globalAlpha = Math.max(0, 1 - Math.pow(r / reach, 3));
                    g.beginPath();
                    g.arc(0, height, r - band / 2, -Math.PI / 2, 0, false);
                    g.stroke();
                }
                g.restore();
            }
            NumberAnimation on phase {
                running: bands.visible
                loops: Animation.Infinite
                from: 0
                to: 1
                duration: 700
            }
        }

        // off air: a cross corner to corner, kept clear of the frame
        Shape {
            visible: !signal.onAir
            anchors.fill: parent
            anchors.margins: 7
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: signal.ink
                strokeWidth: 2
                fillColor: "transparent"
                capStyle: ShapePath.FlatCap
                PathSvg { path: "M0 0L12 12M12 0L0 12" }
            }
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
