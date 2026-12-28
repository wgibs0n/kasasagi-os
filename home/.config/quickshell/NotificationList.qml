import QtQuick
import QtQuick.Layouts
import Quickshell

// Notification log (under the calendar in CalendarPanel; Notifs is the daemon). One line per message, newest
// first; click to unfold and copy, ✕ dismisses one still on screen.
Item {
    id: root
    // false while the panel holding it is closed: the empty-log cursor rests
    property bool active: true
    property real maxHeight: 260
    Layout.fillWidth: true
    implicitHeight: Math.min(content.implicitHeight, maxHeight)

    property int unfolded: -1
    // the line the calendar's keys are on (-1 none)
    property int keyIndex: -1

    function openLine(i) {
        const n = Notifs.history[i];
        if (!n)
            return;
        unfolded = unfolded === i ? -1 : i;
        const body = (n.body ?? "").replace(/<[^>]*>/g, "");
        Quickshell.execDetached(["wl-copy", [n.summary, body].filter(s => s && s.length).join("\n")]);
    }

    function stamp(ms) {
        const d = new Date(ms);
        const today = new Date().toDateString() === d.toDateString();
        return today ? Qt.formatTime(d, "HH:mm") : Qt.formatDate(d, "dd.MM");
    }

    Flickable {
        id: logFlick
        anchors.fill: parent
        contentHeight: content.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        // inset 6 px so the key box has room before the clip (CalendarPanel widens the list to match)
        ColumnLayout {
            id: content
            x: 6
            width: parent.width - 12
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                PanelHeading {
                    text: "Inbox"
                    tag: Notifs.dnd ? "Silent" : "DND"
                    tagOn: Notifs.dnd
                    onTagClicked: Notifs.setDnd(!Notifs.dnd)
                }
                // the clock's hourly chime (Watch.qml)
                StateTag {
                    text: "Chime"
                    on: Settings.chime
                    clickable: true
                    onClicked: Settings.setChime(!Settings.chime)
                }
                ActionText {
                    visible: Notifs.history.length > 0
                    text: "Clear"
                    onClicked: {
                        root.unfolded = -1;
                        Notifs.clearHistory();
                    }
                }
            }

            Repeater {
                model: Notifs.history

                delegate: Item {
                    id: line
                    required property var modelData
                    required property int index
                    readonly property bool unfolded: root.unfolded === index
                    readonly property bool keyOn: root.keyIndex === index
                    readonly property bool hot: hover.hovered || keyOn
                    onKeyOnChanged: if (keyOn) {
                        const y = line.y;
                        if (y < logFlick.contentY)
                            logFlick.contentY = y;
                        else if (y + line.height > logFlick.contentY + logFlick.height)
                            logFlick.contentY = Math.min(Math.max(0, logFlick.contentHeight - logFlick.height), y + line.height - logFlick.height);
                    }
                    readonly property var live: modelData.session === Notifs.session ? (Notifs.popups.find(p => p.id === modelData.id) ?? null) : null
                    readonly property string body: (modelData.body ?? "").replace(/<[^>]*>/g, "")
                    property bool copied: false

                    Layout.fillWidth: true
                    Layout.topMargin: index === 0 ? 6 : 0
                    implicitHeight: col.implicitHeight + 8

                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: Theme.dim
                    }

                    HoverHandler {
                        id: hover
                    }
                    // the key line inverted, drawn inside the line so nothing hits the clip
                    readonly property bool accented: keyOn
                    Rectangle {
                        visible: line.accented
                        anchors.fill: parent
                        anchors.bottomMargin: 1 // raw: a 1 px hairline under each line
                        color: Theme.fg
                        z: -1
                    }

                    ColumnLayout {
                        id: col
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.topMargin: 4
                        anchors.leftMargin: 4
                        anchors.rightMargin: 4
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            // critical ones carry the ! key; the space stays so the columns line up
                            Item {
                                Layout.preferredWidth: 12
                                Layout.preferredHeight: 12
                                KeyGlyph {
                                    visible: line.modelData.urgency === "critical"
                                    glyph: "bang"
                                    size: Theme.textBody
                                    color: line.accented ? Theme.black : Theme.fg
                                }
                            }
                            BarText {
                                Layout.preferredWidth: 48
                                text: root.stamp(line.modelData.time)
                                readonly property bool critical: line.modelData.urgency === "critical" && !line.accented
                                // critical on the danger plate, on-screen ones cyan
                                color: line.accented ? Theme.black : critical ? Theme.fg : line.live ? Theme.cyan : Theme.border
                                leftPadding: critical ? 4 : 0
                                rightPadding: critical ? 4 : 0
                                Rectangle {
                                    visible: parent.critical
                                    z: -1
                                    width: parent.implicitWidth
                                    height: parent.height
                                    color: Theme.danger
                                }
                                font.family: Theme.face(Theme.textBody)
                                font.pixelSize: Theme.textBody
                            }
                            BarText {
                                Layout.preferredWidth: 72
                                text: line.copied ? "Copied" : line.modelData.appName || "System"
                                color: line.accented ? Theme.black : line.copied ? Theme.accent : Theme.muted
                                font.pixelSize: Theme.textBody
                                font.family: Theme.face(Theme.textBody)
                                font.letterSpacing: 1
                                elide: Text.ElideRight
                            }
                            BarText {
                                Layout.fillWidth: true
                                text: line.modelData.summary || line.body
                                textFormat: Text.PlainText
                                font.capitalization: Font.MixedCase
                                font.family: Theme.face(Theme.textBody)
                                font.pixelSize: Theme.textBody
                                color: line.accented ? Theme.black : line.hot || line.unfolded ? Theme.fg : Qt.alpha(Theme.fg, Theme.high)
                                elide: Text.ElideRight
                            }
                            ActionText {
                                visible: line.live !== null
                                icon: "close"
                                ink: line.accented ? Theme.black : "transparent"
                                font.pixelSize: Theme.textBody
                                font.family: Theme.face(Theme.textBody)
                                onClicked: Notifs.close(line.live, false)
                            }
                        }

                        BarText {
                            visible: line.unfolded && line.body.length > 0
                            Layout.fillWidth: true
                            Layout.leftMargin: 48 // raw: lines up under the text column (the time column is 48)
                            Layout.bottomMargin: 2
                            text: line.body
                            textFormat: Text.PlainText
                            font.capitalization: Font.MixedCase
                            font.family: Theme.face(Theme.textBody)
                            font.pixelSize: Theme.textBody
                            wrapMode: Text.Wrap
                            color: line.accented ? Qt.alpha(Theme.black, Theme.high) : Theme.muted
                        }
                    }

                    TapHandler {
                        onTapped: {
                            root.unfolded = line.unfolded ? -1 : line.index;
                            const text = [line.modelData.summary, line.body].filter(s => s && s.length).join("\n");
                            Quickshell.execDetached(["wl-copy", text]);
                            line.copied = true;
                            copiedReset.restart();
                        }
                    }
                    Timer {
                        id: copiedReset
                        interval: 1400
                        onTriggered: line.copied = false
                    }
                }
            }

            // empty log: a blinking cursor
            Row {
                visible: Notifs.history.length === 0
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 16
                Layout.bottomMargin: 10
                spacing: 6
                BarText {
                    text: "— No messages —"
                    color: Theme.muted
                    font.pixelSize: Theme.textBody
                    font.family: Theme.face(Theme.textBody)
                    font.letterSpacing: 1
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 8
                    height: 13
                    color: Theme.muted
                    SequentialAnimation on opacity {
                        running: Notifs.history.length === 0 && root.active
                        loops: Animation.Infinite
                        NumberAnimation { to: 0; duration: 0 }
                        PauseAnimation { duration: Theme.blink }
                        NumberAnimation { to: 1; duration: 0 }
                        PauseAnimation { duration: Theme.blink }
                    }
                }
            }

        }
    }
}
