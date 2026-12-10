import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// EINGRIFF (Super+Q, `qs ipc call eingriff toggle`): quick actions on the focused window (close, kill, mute, float,
// fullscreen, stash), a technician's intervention panel. J / K or the number picks, Enter runs. Add one in `actions`.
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
        { name: Theme.say("SCHLIESSEN", "CLOSE"), note: Theme.say("Fenster schließen", "Close the window") },
        { name: Theme.say("PROZESS BEENDEN", "KILL PROCESS"), note: Theme.say("Prozess sofort beenden (SIGKILL)", "Kill its process outright (SIGKILL)") },
        { name: Theme.say("TON AUS", "MUTE AUDIO"), note: Theme.say("Ton stumm / an", "Mute / unmute what it plays") },
        { name: Theme.say("LÖSEN", "FLOAT"), note: Theme.say("Frei schwebend / gekachelt", "Float / tile it") },
        { name: Theme.say("VOLLBILD", "FULLSCREEN"), note: Theme.say("Vollbild / zurück", "Fullscreen / back") },
        { name: Theme.say("ABLEGEN", "STASH"), note: Theme.say("Ins Ablagefach schieben (Scratchpad)", "Send it to the scratchpad") }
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
        command: ["hyprctl", "-j", "activewindow"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const w = JSON.parse(text);
                    if (!w || !w.address)
                        return;
                    root.target = { address: w.address, cls: (w.class || "?").toUpperCase(), title: w.title || "", pid: w.pid };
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
    function fire(i: int): void {
        const t = target, a = "address:" + t.address;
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
        duration: 260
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
            border.color: Theme.frame
            MouseArea {
                anchors.fill: parent
            }
            // a window: the shadow in the frame's colour, like the cheat sheet and the switcher
            HatchShadow { color: Theme.frame }

            ColumnLayout {
                id: col
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 12
                spacing: 6

                BarText {
                    text: Theme.say("EINGRIFF", "INTERVENTION")
                    font.family: Theme.pixelFont
                    color: Theme.accent
                    font.letterSpacing: 2
                }
                BarText {
                    Layout.fillWidth: true
                    text: root.target ? Theme.say("ZIEL", "TARGET") + " · " + root.target.cls + (root.target.title ? " · " + root.target.title : "") : ""
                    color: Theme.muted
                    font.pixelSize: Theme.fontSize - 2
                    elide: Text.ElideRight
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
                        Layout.fillWidth: true
                        implicitHeight: 30
                        // the chosen row lit like the launcher's: a solid selection block
                        color: chosen ? Theme.pick : "transparent"
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 10
                            BarText {
                                text: String(row.index + 1).padStart(2, "0")
                                color: row.chosen ? Theme.pickInk : Theme.muted
                            }
                            BarText {
                                Layout.fillWidth: true
                                text: row.modelData.name
                                color: row.chosen ? Theme.pickInk : Theme.fg
                            }
                        }
                        Rectangle {
                            visible: root.running === row.index
                            anchors.bottom: parent.bottom
                            height: 2
                            width: parent.width * root.progress
                            color: Theme.accent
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
                    text: root.running >= 0 ? Theme.say("AUSFÜHRUNG…", "EXECUTING…") : root.actions[root.sel].note
                    color: Theme.muted
                    font.capitalization: Font.MixedCase
                    font.pixelSize: Theme.fontSize - 2
                }
            }
        }
    }
}
