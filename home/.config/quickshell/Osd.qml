import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Wayland

// Volume / brightness OSD: a QL-style status line under the bar's lower left, the value in inverse video and a row of
// cells filling to the level (volume boost past 100% in yellow); volume names the output (AudioRoute).
// Brightness keys call `qs ipc call osd brightness` (niri/config.kdl); volume is watched on the default sink.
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
        // tucked up against the bar's lower edge, clear of the focused window's ring below the bar
        margins.top: Theme.barHeight - 6
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-osd"
        // never takes input
        mask: Region {}
        implicitHeight: 34
        color: "transparent"

        // the Sinclair QL's status line: what, the value in inverse video, then a row of cells filling to the level
        // (the last four are volume boost past 100%, in yellow), on a plate of its own at the left under the bar
        Item {
            id: strip
            anchors.fill: parent
            opacity: root.shown ? 1 : 0
            Behavior on opacity {
                NumberAnimation { duration: Theme.fast }
            }

            readonly property bool vol: root.kind === "volume"
            readonly property color ink: root.muted ? Theme.border : vol ? Theme.accent : Theme.fg
            readonly property int cells: 24
            readonly property int fullCells: vol ? 20 : 24
            // in cells; declarative, so it can't stick at 0 if the window gets its width after the sweep started
            readonly property real target: {
                const v = Math.max(0, Math.min(vol ? 1.5 : 1, root.value));
                return v <= 1 ? v * fullCells : fullCells + (v - 1) / 0.5 * (cells - fullCells);
            }
            property real level: target
            Behavior on level {
                enabled: root.shown
                NumberAnimation { duration: Theme.fast; easing.type: Theme.ease }
            }
            property real reveal: 0
            readonly property int lit: Math.round(level * reveal)
            NumberAnimation {
                id: sweep
                target: strip
                property: "reveal"
                from: 0
                to: 1
                duration: Theme.move
                easing.type: Theme.ease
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
                x: 8
                width: line.implicitWidth + 16
                height: line.implicitHeight + 8
                color: Theme.bg
                Row {
                    id: line
                    x: 8
                    y: 4
                    spacing: 8
                    BarText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: strip.vol ? root.route : "BRIGHT"
                        color: Theme.fg
                        font.family: Theme.font
                        font.pixelSize: Theme.textBody
                        font.letterSpacing: 1
                    }
                    Rectangle {
                        width: num.implicitWidth + 8
                        height: 16
                        color: root.muted ? Theme.muted : strip.lit > strip.fullCells && strip.vol ? Theme.warn : strip.ink
                        BarText {
                            id: num
                            anchors.centerIn: parent
                            text: root.muted ? "MUTE" : String(Math.round(root.value * 100)).padStart(3, "0")
                            color: Theme.bg
                            font.family: Theme.font
                            font.pixelSize: Theme.textBody
                            font.letterSpacing: 1
                        }
                    }
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        Repeater {
                            model: strip.cells
                            Rectangle {
                                required property int index
                                readonly property bool boost: index >= strip.fullCells
                                width: 8
                                height: 16
                                color: index < strip.lit ? (boost ? (root.muted ? Theme.border : Theme.warn) : strip.ink)
                                    : boost ? Qt.alpha(Theme.warn, Theme.faint) : Theme.edge
                            }
                        }
                    }
                }
            }
        }
    }
}
