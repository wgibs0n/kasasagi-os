import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// Clipboard history (Super+Shift+V, `qs ipc call clipboard toggle`), on PromptIsland: cliphist entries as
// tickets, the selected one in full on the right. Enter copies, Ctrl+X deletes, Ctrl+W wipes.
// Needs `wl-paste --watch cliphist store` running.
Scope {
    id: root
    property alias open: isl.open
    property string query: ""
    // raw `cliphist list` lines: "<id>\t<preview>"
    property var entries: []

    readonly property var results: {
        const q = query.trim().toLowerCase();
        return entries
            .map(l => {
                const i = l.indexOf("\t");
                const text = l.slice(i + 1);
                const image = /^\[\[ binary data/.test(text);
                return { line: l, id: l.slice(0, i), text: image ? text.replace(/^\[\[ binary data\s*|\s*\]\]$/g, "") : text.replace(/\s+/g, " ").trim(), image: image };
            })
            .filter(e => !q || e.text.toLowerCase().includes(q))
            .slice(0, 60);
    }

    function show(): void {
        query = "";
        if (!load.running)
            load.running = true;
    }

    function accept(): void {
        const e = results[list.currentIndex];
        if (!e)
            return;
        open = false;
        Quickshell.execDetached(["sh", "-c", 'cliphist decode "$1" | wl-copy', "sh", e.id]);
    }

    // decoded shortly after the selection settles
    property string proof: ""
    Timer {
        id: proofLater
        interval: 120
        onTriggered: {
            const e = root.results[list.currentIndex];
            if (!e) {
                root.proof = "";
            } else if (e.image) {
                root.proof = "IMAGE\n" + e.text;
            } else {
                proofProc.command = ["sh", "-c", 'cliphist decode "$1" | head -c 1200', "sh", e.id];
                proofProc.running = true;
            }
        }
    }
    Process {
        id: proofProc
        stdout: StdioCollector {
            onStreamFinished: root.proof = text
        }
    }
    Connections {
        target: list
        function onCurrentIndexChanged() { proofLater.restart(); }
        function onCountChanged() { proofLater.restart(); }
    }

    function remove(): void {
        const e = results[list.currentIndex];
        if (!e)
            return;
        Quickshell.execDetached(["sh", "-c", 'printf "%s\\n" "$1" | cliphist delete', "sh", e.line]);
        root.entries = root.entries.filter(l => l !== e.line);
    }

    IpcHandler {
        target: "clipboard"
        function toggle(): void {
            if (root.open)
                root.open = false;
            else
                root.show();
        }
    }

    Process {
        id: load
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.entries = text.split("\n").filter(l => l.length > 0);
                root.open = true;
                Sound.play("click");
            }
        }
    }

    PromptIsland {
        id: isl
        layerName: "qs-clipboard"
        islandWidth: 640
        title: "CLIPBOARD"
        titleNote: "記録"
        titleCount: root.results.length + " / " + root.entries.length
        prompt: "FIND>"
        placeholder: root.entries.length ? "SEARCH THE HISTORY" : "NOTHING COPIED YET (IS CLIPHIST RUNNING?)"
        keys: [["↑↓", "SELECT"], ["ENTER", "COPY"], ["^X", "FORGET"], ["^W", "CLEAR"], ["ESC", "CLOSE"]]
        query: root.query
        list: list
        onEdited: text => root.query = text
        onAccepted: root.accept()
        onCtrlKey: e => {
            if (e.key === Qt.Key_X)
                root.remove();
            else if (e.key === Qt.Key_W) {
                Quickshell.execDetached(["cliphist", "wipe"]);
                root.entries = [];
            } else
                return;
            e.accepted = true;
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            visible: list.count > 0

            ListView {
                id: list
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                implicitHeight: Math.min(count, 8) * 44
                clip: true
                model: root.results
                currentIndex: 0
                spacing: 4
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 0

                delegate: Item {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool current: ListView.isCurrentItem
                    width: ListView.view.width
                    height: 40

                    Item {
                        x: row.current ? 8 : 0
                        width: parent.width - 8
                        height: parent.height
                        Behavior on x {
                            NumberAnimation { duration: Theme.fast; easing.type: Theme.ease }
                        }

                        Rectangle {
                            anchors.fill: parent
                            color: Theme.well
                            border.width: row.current ? 2 : 1
                            // a command palette's cells: the accent's outline, the current one lit
                            border.color: row.current ? Theme.fg : Theme.accent
                        }
                        Rectangle {
                            x: 1
                            y: 1
                            width: 54
                            height: parent.height - 2
                            color: row.current ? Theme.fg : Theme.dim
                            Column {
                                anchors.centerIn: parent
                                spacing: 0
                                BarText {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: "№" + String(row.index + 1).padStart(3, "0")
                                    color: row.current ? Theme.bg : Theme.muted
                                    font.family: Theme.face(Theme.textBody)
                                    font.pixelSize: Theme.textBody
                                }
                                BarText {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: row.modelData.image ? "IMG" : "TXT"
                                    color: row.current ? Theme.bg : row.modelData.image ? Theme.cyan : Theme.border
                                    font.pixelSize: Theme.textMicro
                                    font.family: Theme.face(Theme.textMicro)
                                    font.letterSpacing: 1
                                }
                            }
                        }
                        Column {
                            x: 58
                            y: 3
                            spacing: 4
                            Repeater {
                                model: 9
                                Rectangle {
                                    width: 1
                                    height: 2
                                    color: Theme.border
                                }
                            }
                        }
                        BarText {
                            x: 68
                            width: parent.width - 76
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.modelData.image ? "IMAGE · " + row.modelData.text : row.modelData.text
                            textFormat: Text.PlainText
                            font.family: Theme.face(Theme.textBody)
                            font.capitalization: Font.MixedCase
                            font.pixelSize: Theme.textBody
                            elide: Text.ElideRight
                            color: row.current ? Theme.fg : Theme.muted
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onEntered: list.currentIndex = row.index
                        onClicked: {
                            list.currentIndex = row.index;
                            root.accept();
                        }
                    }
                }
            }

            Rectangle {
                Layout.preferredWidth: 220
                Layout.preferredHeight: list.implicitHeight
                Layout.alignment: Qt.AlignTop
                color: Theme.well
                border.width: 1
                border.color: Theme.border

                BarText {
                    x: 8
                    y: 5
                    text: "Proof"
                    color: Theme.cyan
                    font.pixelSize: Theme.textMicro
                    font.family: Theme.face(Theme.textMicro)
                    font.letterSpacing: 2
                }
                BarText {
                    id: proofText
                    x: 8
                    y: 24
                    width: parent.width - 16
                    height: parent.height - 32
                    text: root.proof
                    textFormat: Text.PlainText
                    font.family: Theme.face(Theme.textBody)
                    font.capitalization: Font.MixedCase
                    font.pixelSize: Theme.textBody
                    color: Theme.fg
                    wrapMode: Text.WrapAnywhere
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignTop
                }
            }
        }

        BarText {
            visible: list.count === 0 && root.entries.length > 0
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 10
            Layout.bottomMargin: 10
            text: "— No match —"
            color: Theme.muted
            font.pixelSize: Theme.textBody
            font.family: Theme.face(Theme.textBody)
            font.letterSpacing: 1
        }
    }
}
