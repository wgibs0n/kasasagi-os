import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Services.Mpris

// Bar radio button: Replika and bartmoss a framed four-bar level from CavaLevels (frozen at the last level off
// air), covert the Infolink ear. Grey while off air. Click: the radio panel.
Item {
    id: root
    property bool onAccent: false

    readonly property bool idle: !Radio.playing
    implicitWidth: Theme.icons ? 22 : meter.width + 10
    implicitHeight: Theme.icons ? 18 : meter.height + 6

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

    // an outline round the meter, top-right corner cut, in the meter's colour
    ChamferFrame {
        visible: !Theme.icons
        anchors.fill: meter
        anchors.leftMargin: -5
        anchors.rightMargin: -5
        anchors.topMargin: -3
        anchors.bottomMargin: -3
        cut: 6
        cutTop: true
        fill: "transparent"
        stroke: meter.ink
    }

    // cava's 12 bands in 4 groups (loudest of each), stepped in 2 px, as tall as the readout boxes with its frame
    Row {
        id: meter
        visible: !Theme.icons && !playAnim.running && !stopAnim.running
        anchors.centerIn: parent
        height: 20
        spacing: 2
        // grey while off air or muted
        readonly property color ink: root.idle || Radio.muted ? Theme.muted : Theme.live
        Repeater {
            model: 4
            delegate: Rectangle {
                required property int index
                readonly property var lv: CavaLevels.levels
                readonly property real v: lv.length < 12 ? 0 : Math.max(lv[index * 3], lv[index * 3 + 1], lv[index * 3 + 2]) / 16
                readonly property int live: 2 + Math.round(Math.min(1, v) * 9) * 2
                // off air it keeps the last frame it showed
                property int held: [16, 20, 16, 12][index]
                onLiveChanged: if (!root.idle) held = live
                anchors.bottom: parent.bottom
                width: 4
                height: root.idle ? held : live
                color: meter.ink
            }
        }
    }

    // the sound coming back (power on, unmute, tape resumed): a play triangle in the meter's place for a moment
    Item {
        id: playMark
        visible: glow > 0
        anchors.centerIn: meter
        width: meter.width
        height: meter.height
        property real lit: 0        // 0 small .. 1 full size
        property real glow: 0
        readonly property bool audible: Radio.playing && !Radio.muted
        onAudibleChanged: if (audible && !Theme.icons) playAnim.restart()
        SequentialAnimation {
            id: playAnim
            onStopped: playMark.glow = 0
            PropertyAction { target: playMark; property: "lit"; value: 0 }
            PropertyAction { target: playMark; property: "glow"; value: 1 }
            NumberAnimation { target: playMark; property: "lit"; to: 1; duration: 140; easing.type: Easing.OutCubic }
            PauseAnimation { duration: 420 }
            NumberAnimation { target: playMark; property: "glow"; to: 0; duration: 160 }
        }
        Shape {
            anchors.centerIn: parent
            width: 14
            height: 16
            opacity: playMark.glow
            scale: 0.6 + 0.4 * playMark.lit
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillColor: meter.ink
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: "M2 1L13 8L2 15Z" }
            }
        }
    }

    // the sound going away (radio switched off, tape paused): a stop square in the meter's place for a moment
    Item {
        id: stopMark
        visible: glow > 0
        anchors.centerIn: meter
        width: meter.width
        height: meter.height
        property real lit: 0        // 0 small .. 1 full size
        property real glow: 0
        SequentialAnimation {
            id: stopAnim
            onStopped: stopMark.glow = 0
            PropertyAction { target: stopMark; property: "lit"; value: 0 }
            PropertyAction { target: stopMark; property: "glow"; value: 1 }
            NumberAnimation { target: stopMark; property: "lit"; to: 1; duration: 140; easing.type: Easing.OutCubic }
            PauseAnimation { duration: 420 }
            NumberAnimation { target: stopMark; property: "glow"; to: 0; duration: 160 }
        }
        Connections {
            target: Radio
            function onPlayingChanged() {
                if (!Radio.playing && !Theme.icons)
                    stopAnim.restart();
            }
        }
        Rectangle {
            anchors.centerIn: parent
            width: 12
            height: 12
            opacity: stopMark.glow
            scale: 0.6 + 0.4 * stopMark.lit
            color: Theme.muted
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
        text: Radio.on ? "SIGNAL · " + (Radio.title || Radio.label(Radio.stations[Radio.current])) : Radio.tape ? "SIGNAL · TAPE · " + (Radio.title || Radio.tape.album) : (Theme.ice ? "SIGNAL · NO CARRIER" : "SIGNAL · OFF AIR")
        hints: [["CLICK", "Radio"]]
    }
}
