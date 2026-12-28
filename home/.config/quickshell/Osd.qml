import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Wayland

// Volume / brightness OSD: a line across the screen under the bar, filling to the level (volume boost past 100%
// in yellow); the readout names the output (AudioRoute).
// Brightness keys call `qs ipc call osd brightness` (hyprland.lua); volume is watched on the default sink.
Scope {
    id: root

    property string kind: "volume"     // volume | brightness
    property real value: 0             // 0..1 (volume can go above 1)
    property bool muted: false
    property bool shown: false
    property bool windowUp: false

    readonly property var sink: Pipewire.defaultAudioSink
    PwObjectTracker {
        objects: [root.sink]
    }

    // switching outputs pops the OSD once the new route is read
    readonly property string route: AudioRoute.route
    property bool popAfterRoute: false
    onSinkChanged: {
        popAfterRoute = armed;
        AudioRoute.refresh();
    }
    Connections {
        target: AudioRoute
        function onRead() {
            if (root.popAfterRoute) {
                root.popAfterRoute = false;
                root.showVolume();
            }
        }
    }

    // ignore values arriving during start-up
    property bool armed: false
    Timer {
        interval: 2000
        running: true
        onTriggered: root.armed = true
    }

    Connections {
        target: root.sink?.audio ?? null
        function onVolumeChanged() {
            root.showVolume();
        }
        function onMutedChanged() {
            root.showVolume();
        }
    }

    function showVolume() {
        if (!armed || !sink?.audio)
            return;
        kind = "volume";
        value = sink.audio.volume;
        muted = sink.audio.muted;
        pop();
    }

    function pop() {
        Sound.play("click", true);
        windowUp = true;
        shown = true;
        hideTimer.restart();
    }

    Timer {
        id: hideTimer
        interval: 1400
        onTriggered: {
            root.shown = false;
            closeTimer.restart();
        }
    }
    // keep the window until the slide-out finishes
    Timer {
        id: closeTimer
        interval: 220
        onTriggered: if (!root.shown) root.windowUp = false
    }

    Process {
        id: readBrightness
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split(",");
                if (f.length < 4)
                    return;
                root.kind = "brightness";
                root.value = parseInt(f[3]) / 100;
                root.muted = false;
                root.pop();
            }
        }
    }

    IpcHandler {
        target: "osd"
        function brightness(): void {
            readBrightness.running = true;
        }
        function volume(): void {
            root.armed = true;
            root.showVolume();
        }
    }

    PanelWindow {
        id: osdWin
        screen: Theme.focusedScreen
        visible: root.windowUp
        anchors.top: true
        anchors.left: true
        anchors.right: true
        margins.top: Theme.barHeight
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-osd"
        // never takes input
        mask: Region {}
        implicitHeight: 34
        color: "transparent"

        Item {
            id: strip
            anchors.fill: parent
            opacity: root.shown ? 1 : 0
            Behavior on opacity {
                NumberAnimation { duration: 160 }
            }

            readonly property bool vol: root.kind === "volume"
            // volume keeps the last 15% for boost
            readonly property real full: vol ? width * 0.85 : width
            readonly property real maxV: vol ? 1.5 : 1
            function xOf(v) {
                v = Math.max(0, Math.min(maxV, v));
                return v <= 1 ? v * full : full + (v - 1) / (maxV - 1) * (width - full);
            }
            readonly property color ink: root.muted ? Theme.border : vol ? Theme.osdLine : Theme.fg
            // declarative, so it can't stick at 0 if the window gets its width after the sweep started
            property real level: target
            Behavior on level {
                enabled: root.shown
                NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
            }
            property real reveal: 0
            readonly property real head: level * reveal
            readonly property real target: xOf(root.value)
            NumberAnimation {
                id: sweep
                target: strip
                property: "reveal"
                from: 0
                to: 1
                duration: 260
                easing.type: Easing.OutCubic
            }
            Connections {
                target: root
                function onShownChanged() {
                    if (root.shown && strip.reveal < 1)
                        sweep.restart();
                }
                function onWindowUpChanged() {
                    if (!root.windowUp) {
                        sweep.stop();
                        strip.reveal = 0;
                    }
                }
            }

            Rectangle {
                y: 0
                width: parent.width
                height: 4
                color: "#141414"
            }
            Repeater {
                model: strip.vol ? 16 : 11
                Rectangle {
                    required property int index
                    x: Math.round(strip.xOf(index / 10)) - (index === 0 ? 0 : 1)
                    y: 4
                    width: 1
                    height: index === 10 ? 6 : 3
                    color: index === 10 && strip.vol ? Theme.fg : Theme.border
                }
            }
            Rectangle {
                visible: strip.vol
                x: strip.full
                y: 0
                width: strip.width - strip.full
                height: 4
                color: Qt.alpha(Theme.boost, 0.18)
            }

            Rectangle {
                y: 0
                width: Math.min(strip.head, strip.full)
                height: 4
                color: strip.ink
            }
            Rectangle {
                visible: strip.vol && strip.head > strip.full
                x: strip.full
                y: 0
                width: strip.head - strip.full
                height: 4
                color: root.muted ? Theme.border : Theme.boost
            }

            // the readout block at the end of the fill
            Rectangle {
                id: block
                readonly property color tone: root.muted ? Theme.levelMuted : strip.head > strip.full && strip.vol ? Theme.boost : strip.vol ? Theme.osdLevel : strip.ink
                readonly property bool light: !root.muted
                x: Math.max(0, Math.min(strip.width - width, strip.head - width))
                y: 4
                width: readout.implicitWidth + 16
                height: 20
                color: tone
                BarText {
                    id: readout
                    anchors.centerIn: parent
                    text: root.muted ? "MUTE" : (strip.vol ? root.route + " " : "BRT ") + String(Math.round(root.value * 100)).padStart(3, "0")
                    color: !block.light ? Theme.fg : strip.vol && strip.head <= strip.full ? Theme.osdLevelFg : Theme.bg
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize - 1
                    font.letterSpacing: 1
                }
            }
        }
    }
}
