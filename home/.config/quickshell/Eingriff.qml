import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// EINGRIFF (Super+Q, `qs ipc call eingriff toggle`): quick actions on the focused window (close, kill, mute, float,
// fullscreen, stash), a technician's intervention panel. J / K or the number picks, Enter runs. Add one to `actions`
// (`fire` goes by position): `icon` is a Material Design glyph from the icon font, `danger` paints the row in the danger
// colour.
Scope {
    id: root
    property bool open: false
    property int sel: 0
    // read on open: { address, cls, title, pid }
    property var target: null
    // 0 .. 1 while an action runs
    property real progress: 0
    property int running: -1

    readonly property var actions: [
        { name: "CLOSE", icon: "close--outline", note: "Close the window" },
        { name: "KILL PROCESS", icon: "warning--alt", danger: true, note: "Kill its process outright (SIGKILL)" },
        { name: "MUTE AUDIO", icon: "volume--mute", note: "Mute / unmute what it plays" },
        { name: "FLOAT", icon: "popup", note: "Float / tile it" },
        { name: "FULLSCREEN", icon: "maximize", note: "Fullscreen / back" },
        { name: "STASH", icon: "download", note: "Send it to the scratchpad" }
    ]

    IpcHandler {
        target: "eingriff"
        function toggle(): void {
            if (root.open)
                root.open = false;
            else
                probe.running = true;
        }
    }

    Process {
        id: probe
        command: Compositor.niri ? ["niri", "msg", "--json", "focused-window"] : ["hyprctl", "-j", "activewindow"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const w = JSON.parse(text);
                    // niri: { id, app_id, title, pid }
                    const address = w?.address ?? (w?.id !== undefined ? String(w.id) : "");
                    if (!address)
                        return;
                    root.target = { address: address, cls: (w.class || w.app_id || "?").toUpperCase(), title: w.title || "", pid: w.pid };
                    root.sel = 0;
                    root.progress = 0;
                    root.running = -1;
                    root.open = true;
                    Sound.play("click");
                } catch (e) {}
            }
        }
    }

    function hypr(dsp: string): void {
        Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp." + dsp]);
    }
    function niriAct(args): void {
        Quickshell.execDetached(["niri", "msg", "action", ...args]);
    }
    function fire(i: int): void {
        const t = target, a = "address:" + t.address;
        if (Compositor.niri && i !== 1 && i !== 2) {
            if (i === 0)
                niriAct(["close-window", "--id", t.address]);
            else if (i === 3)
                niriAct(["toggle-window-floating", "--id", t.address]);
            else if (i === 4)
                niriAct(["fullscreen-window", "--id", t.address]);
            else if (i === 5)
                Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/scratch.sh", "park", t.address]);
            return;
        }
        if (i === 0)
            hypr("window.close({ window = \"" + a + "\" })");
        else if (i === 1)
            Quickshell.execDetached(["kill", "-KILL", String(t.pid)]);
        else if (i === 2)
            Quickshell.execDetached(["sh", "-c", "pactl -f json list sink-inputs | jq -r --arg p \"$1\" '.[] | select(.properties[\"application.process.id\"] == $p) | .index' | xargs -r -I{} pactl set-sink-input-mute {} toggle", "sh", String(t.pid)]);
        else if (i === 3)
            hypr("window.float({ action = \"toggle\", window = \"" + a + "\" })");
        else if (i === 4)
            hypr("window.fullscreen()");
        else if (i === 5)
            hypr("window.move({ workspace = \"special:scratch\", follow = false, window = \"" + a + "\" })");
    }
    function start(i: int): void {
        if (running >= 0 || !target)
            return;
        sel = i;
        running = i;
        Sound.play("plug");
        progressAnim.restart();
    }
    NumberAnimation {
        id: progressAnim
        target: root
        property: "progress"
        from: 0
        to: 1
        duration: Theme.move
        onFinished: {
            const i = root.running;
            root.open = false;
            root.running = -1;
            root.fire(i);
        }
    }

    Overlay {
        screen: Theme.focusedScreen
        visible: root.open
        layerName: "qs-eingriff"
        color: "transparent"

        Item {
            id: keys
            focus: true
            Keys.onPressed: e => {
                if (root.running >= 0)
                    return;
                if (e.key === Qt.Key_Escape)
                    root.open = false;
                else if (e.key === Qt.Key_J || e.key === Qt.Key_Down || e.key === Qt.Key_Tab)
                    root.sel = (root.sel + 1) % root.actions.length;
                else if (e.key === Qt.Key_K || e.key === Qt.Key_Up || e.key === Qt.Key_Backtab)
                    root.sel = (root.sel + root.actions.length - 1) % root.actions.length;
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)
                    root.start(root.sel);
                else if (e.key >= Qt.Key_1 && e.key < Qt.Key_1 + root.actions.length)
                    root.start(e.key - Qt.Key_1);
                else
                    return;
                if (e.key !== Qt.Key_Escape && root.running < 0)
                    Sound.play("tick");
                e.accepted = true;
            }
            Connections {
                target: root
                function onOpenChanged() {
                    if (root.open)
                        Qt.callLater(() => keys.forceActiveFocus());
                }
            }
        }
        MouseArea {
            anchors.fill: parent
            onClicked: if (root.running < 0)
                root.open = false
        }

        Rectangle {
            id: card
            anchors.verticalCenter: parent.verticalCenter
            x: Math.round(parent.width * 0.14)
            width: 380
            height: col.implicitHeight + 24
            color: Theme.bg
            border.width: 1
            border.color: Theme.accent
            MouseArea {
                anchors.fill: parent
            }
            // a window: the shadow in the frame's colour, like the cheat sheet and the switcher
            HatchShadow { color: Theme.accent }

            ColumnLayout {
                id: col
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 12
                spacing: 6

                BarText {
                    text: "EINGRIFF"
                    font.family: Theme.face(Theme.textReadout)
                    color: Theme.accent
                    font.letterSpacing: 2
                }
                // the target: crosshairs, the window's class in a solid block, its title, its PID
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Glyph {
                        icon: "center--circle"
                        size: Theme.icon
                        ink: Theme.accent
                    }
                    Rectangle {
                        implicitWidth: cls.implicitWidth + 10
                        implicitHeight: cls.implicitHeight + 2
                        color: Theme.accent
                        BarText {
                            id: cls
                            anchors.centerIn: parent
                            text: root.target ? root.target.cls : ""
                            color: Theme.bg
                            font.pixelSize: Theme.textBody
                            font.family: Theme.face(Theme.textBody)
                        }
                    }
                    BarText {
                        Layout.fillWidth: true
                        text: root.target ? root.target.title : ""
                        color: Theme.muted
                        font.pixelSize: Theme.textBody
                        font.family: Theme.face(Theme.textBody)
                        font.capitalization: Font.MixedCase
                        elide: Text.ElideRight
                    }
                    BarText {
                        text: root.target && root.target.pid ? "PID " + root.target.pid : ""
                        color: Theme.muted
                        font.pixelSize: Theme.textBody
                        font.family: Theme.face(Theme.textBody)
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.bottomMargin: 2
                    implicitHeight: 1
                    color: Theme.border
                }

                Repeater {
                    model: root.actions
                    Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool chosen: root.sel === index
                        readonly property bool danger: !!modelData.danger
                        // the row's ink: on the selection block, or its own
                        readonly property color ink: chosen ? (danger ? Theme.fg : Theme.bg) : Theme.fg
                        Layout.fillWidth: true
                        implicitHeight: 32
                        // the chosen row lit like the launcher's: a solid selection block, the danger colour's for a
                        // destructive one
                        color: chosen ? (danger ? Theme.danger : Theme.fg) : "transparent"
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 10
                            // a fixed column, so the names line up
                            // a destructive one's number on the danger plate
                            BarText {
                                Layout.preferredWidth: 22
                                horizontalAlignment: Text.AlignHCenter
                                text: String(row.index + 1).padStart(2, "0")
                                color: row.chosen ? row.ink : row.danger ? Theme.fg : Theme.muted
                                Rectangle {
                                    visible: row.danger && !row.chosen
                                    z: -1
                                    anchors.fill: parent
                                    color: Theme.danger
                                }
                            }
                            Glyph {
                                Layout.preferredWidth: 22
                                icon: row.modelData.icon
                                size: Theme.icon
                                ink: row.ink
                            }
                            BarText {
                                Layout.fillWidth: true
                                text: row.modelData.name
                                color: row.ink
                            }
                            // the chosen row's key
                            BarText {
                                visible: row.chosen && root.running < 0
                                text: "Enter"
                                color: row.ink
                                opacity: Theme.high
                                font.pixelSize: Theme.textBody
                                font.family: Theme.face(Theme.textBody)
                            }
                        }
                        Rectangle {
                            visible: root.running === row.index
                            anchors.bottom: parent.bottom
                            height: 3
                            width: parent.width * root.progress
                            color: row.chosen ? row.ink : Theme.accent
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.start(row.index)
                        }
                    }
                }
                BarText {
                    Layout.fillWidth: true
                    Layout.topMargin: 2
                    text: root.running >= 0 ? "EXECUTING…" : root.actions[root.sel].note
                    color: Theme.muted
                    font.capitalization: Font.MixedCase
                    font.pixelSize: Theme.textBody
                    font.family: Theme.face(Theme.textBody)
                }
                BarText {
                    Layout.fillWidth: true
                    text: "J / K select · 1-" + root.actions.length + " run · Esc closes"
                    color: Theme.muted
                    opacity: Theme.high
                    font.pixelSize: Theme.textBody
                    font.family: Theme.face(Theme.textBody)
                }
            }
        }
    }
}
