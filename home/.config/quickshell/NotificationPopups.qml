import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Wayland
import Quickshell.Widgets

// On-screen notifications. Chatter: one typed line under the bar, queued, held for its timeout (hover pauses,
// click runs the default action). Alerts (critical, or the shell's own): a card with actions, red for critical
// (stays), yellow for the shell's warnings.
Scope {
    id: root

    function isWarning(n) {
        return n?.urgency === NotificationUrgency.Critical || n?.appName === "WHISTLER";
    }
    readonly property var warnings: Notifs.popups.filter(n => isWarning(n))
    // oldest first
    readonly property var chatter: Notifs.popups.filter(n => !isWarning(n)).slice().reverse()

    // ---------------------------------------------------------------- the wire feed
    PanelWindow {
        id: feedWin
        screen: Theme.focusedScreen
        visible: feed.n !== null
        anchors.top: true
        margins.top: Theme.barHeight + 8
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-notifications"
        implicitWidth: Math.min(feedRow.implicitWidth + 24, (screen?.width ?? 1600) * 0.7)
        implicitHeight: 26
        color: "transparent"

        Item {
            id: feed
            anchors.fill: parent
            readonly property var n: root.chatter[0] ?? null
            readonly property int waiting: Math.max(0, root.chatter.length - 1)
            readonly property string app: n?.appName || "System"
            readonly property string body: (n?.body ?? "").replace(/<[^>]*>/g, "").replace(/\s+/g, " ").trim()
            readonly property string line: (n?.summary ?? "") + (body ? "  —  " + body : "")
            readonly property int timeout: (n?.expireTimeout ?? 0) > 0 ? n.expireTimeout : 5000
            readonly property var defaultAction: (n?.actions ?? []).find(a => a.identifier === "default") ?? null
            readonly property string glyphs: Theme.noise

            // typed in ~250 ms whatever the length; the newest character is noise while it lands
            property int typed: 0
            property string shown: ""
            property real remaining: 1
            onNChanged: {
                typed = 0;
                remaining = 1;
                if (n) {
                    Sound.play("tick");
                    typer.restart();
                    hold.restart();
                }
            }
            Timer {
                id: typer
                interval: 16
                repeat: true
                onTriggered: {
                    feed.typed = Math.min(feed.line.length, feed.typed + Math.max(1, Math.ceil(feed.line.length / 15)));
                    if (feed.typed >= feed.line.length)
                        stop();
                }
            }
            readonly property string text: {
                const t = line.slice(0, typed);
                return typed < line.length && t.length ? t.slice(0, -1) + glyphs[Math.floor(Math.random() * glyphs.length)] : t;
            }
            // hover pauses the hold
            NumberAnimation {
                id: hold
                target: feed
                property: "remaining"
                from: 1
                to: 0
                duration: feed.timeout
                paused: running && feedHover.hovered
                onFinished: if (feed.n) Notifs.close(feed.n, true)
            }
            HoverHandler {
                id: feedHover
            }

            Rectangle {
                anchors.fill: parent
                color: Theme.well
                border.width: 1
                border.color: feedHover.hovered ? Theme.fg : Theme.border
            }
            RowLayout {
                id: feedRow
                anchors.verticalCenter: parent.verticalCenter
                x: 10
                width: parent.width - 20
                spacing: 8
                // a square dot, like the history's marks
                Rectangle {
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: 6
                    implicitHeight: 6
                    color: Theme.cyan
                }
                BarText {
                    text: "Meldung"
                    color: Theme.cyan
                    font.pixelSize: Theme.textBody
                    font.family: Theme.face(Theme.textBody)
                    font.letterSpacing: 1
                }
                BarText {
                    text: feed.app + "  ›"
                    color: Theme.muted
                    font.pixelSize: Theme.textBody
                    font.family: Theme.face(Theme.textBody)
                    font.letterSpacing: 1
                }
                BarText {
                    Layout.fillWidth: true
                    Layout.maximumWidth: 720
                    text: feed.text
                    textFormat: Text.PlainText
                    font.family: Theme.face(Theme.textReadout)
                    font.capitalization: Font.MixedCase
                    font.pixelSize: Theme.textReadout
                    color: Theme.fg
                    elide: Text.ElideRight
                }
                BarText {
                    visible: feed.waiting > 0
                    text: "+" + feed.waiting
                    color: Theme.cyan
                    font.pixelSize: Theme.textBody
                    font.family: Theme.face(Theme.textBody)
                }
                Row {
                    spacing: 2
                    Repeater {
                        model: 6
                        Rectangle {
                            required property int index
                            width: 4
                            height: 8
                            color: index < Math.ceil(feed.remaining * 6) ? Theme.cyan : Theme.dim
                        }
                    }
                }
            }
            TapHandler {
                acceptedButtons: Qt.LeftButton
                onTapped: {
                    const n = feed.n;
                    if (!n)
                        return;
                    Notifs.act(n, feed.defaultAction);
                }
            }
            // right click: dismiss
            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: if (feed.n) Notifs.close(feed.n, false)
            }
        }
    }

    // ---------------------------------------------------------------- warnings
    PanelWindow {
        screen: Theme.focusedScreen
        visible: root.warnings.length > 0
        anchors.top: true
        margins.top: Theme.barHeight + 8 + (feedWin.visible ? feedWin.implicitHeight + 8 : 0)
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-notifications"
        implicitWidth: 440
        implicitHeight: Math.max(1, cards.implicitHeight)
        color: "transparent"

        ListView {
            id: cards
            anchors.fill: parent
            implicitHeight: contentHeight
            spacing: 8
            interactive: false
            model: ScriptModel {
                values: root.warnings.slice(0, 3)
            }
            add: Transition {
                ParallelAnimation {
                    NumberAnimation { property: "y"; from: -40; duration: Theme.move; easing.type: Theme.ease }
                    NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Theme.move }
                }
            }
            remove: Transition {
                NumberAnimation { property: "opacity"; to: 0; duration: Theme.fast }
            }
            displaced: Transition {
                ParallelAnimation {
                    NumberAnimation { property: "y"; duration: Theme.move; easing.type: Theme.ease }
                    NumberAnimation { property: "opacity"; to: 1; duration: Theme.move }
                }
            }

            delegate: Item {
                id: card
                required property var modelData
                readonly property var n: modelData
                readonly property bool critical: n?.urgency === NotificationUrgency.Critical
                // red only for critical; the shell's own lesser alerts are warnings: a yellow plate, black ink
                readonly property color tone: critical ? Theme.danger : Theme.warn
                readonly property color ink: critical ? Theme.fg : Theme.black
                // critical stays; the shell's own alerts run 8 s unless the app says otherwise
                readonly property int timeout: critical || n?.expireTimeout === 0 ? 0 : (n?.expireTimeout ?? 0) > 0 ? n.expireTimeout : 8000
                // the countdown bar runs the timeout out
                readonly property int life: Math.max(1, timeout)
                readonly property var actions: (n?.actions ?? []).filter(a => a.identifier !== "default")
                readonly property var defaultAction: (n?.actions ?? []).find(a => a.identifier === "default") ?? null
                readonly property string body: (n?.body ?? "").replace(/<[^>]*>/g, "")
                readonly property string stamp: Qt.formatTime(new Date(), "hh:mm")

                width: ListView.view.width
                implicitHeight: box.implicitHeight
                height: implicitHeight

                property real remaining: 1
                NumberAnimation on remaining {
                    from: 1
                    to: 0
                    duration: card.life
                    running: card.timeout > 0
                    paused: running && cardHover.hovered
                    onFinished: Notifs.close(card.n, true)
                }
                HoverHandler {
                    id: cardHover
                }

                Rectangle {
                    id: box
                    width: parent.width
                    implicitHeight: band.height + bodyRow.implicitHeight + 24
                    color: Theme.well
                    border.width: 2
                    border.color: card.tone

                    Rectangle {
                        id: band
                        x: 2
                        y: 2
                        width: parent.width - 4
                        height: 24
                        color: card.tone
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 10
                            // a keycap legend: ! for a warning, ? for WHISTLER's unknowns
                            KeyGlyph {
                                Layout.alignment: Qt.AlignVCenter
                                glyph: !card.critical && card.n?.appName === "WHISTLER" ? "query" : "bang"
                                color: card.ink
                                size: Theme.iconSmall
                            }
                            BarText {
                                text: "Achtung"
                                color: card.ink
                                font.bold: true
                                font.letterSpacing: 2
                                font.pixelSize: Theme.textBody
                                font.family: Theme.face(Theme.textBody)
                            }
                            BarText {
                                Layout.fillWidth: true
                                text: card.n?.appName || "System"
                                color: card.ink
                                opacity: Theme.high
                                font.pixelSize: Theme.textBody
                                font.family: Theme.face(Theme.textBody)
                                font.letterSpacing: 1
                                elide: Text.ElideRight
                            }
                            BarText {
                                text: card.stamp
                                color: card.ink
                                opacity: Theme.high
                                font.pixelSize: Theme.textBody
                                font.family: Theme.face(Theme.textBody)
                            }
                            // the delete key's legend: an X in a box
                            KeyGlyph {
                                Layout.alignment: Qt.AlignVCenter
                                glyph: "delete"
                                color: card.ink
                                size: Theme.iconSmall
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Notifs.close(card.n, false)
                                }
                            }
                        }
                    }

                    RowLayout {
                        id: bodyRow
                        x: 14
                        y: band.y + band.height + 12
                        width: parent.width - 28
                        spacing: 12

                        Image {
                            Layout.preferredWidth: 40
                            Layout.preferredHeight: 40
                            Layout.alignment: Qt.AlignTop
                            visible: status === Image.Ready
                            // only a picture the app sends (a screenshot, a cover); app icons stay out: letters only
                            source: card.n?.image ?? ""
                            sourceSize: Qt.size(20, 20)
                            smooth: false
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            BarText {
                                Layout.fillWidth: true
                                visible: text.length > 0
                                text: card.n?.summary ?? ""
                                textFormat: Text.PlainText
                                font.family: Theme.face(Theme.title)
                                font.pixelSize: Theme.title
                                font.letterSpacing: 1
                                color: Theme.fg
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }
                            BarText {
                                Layout.fillWidth: true
                                visible: card.body.length > 0
                                text: card.body
                                textFormat: Text.PlainText
                                font.family: Theme.face(Theme.textBody)
                                font.capitalization: Font.MixedCase
                                font.pixelSize: Theme.textBody
                                wrapMode: Text.Wrap
                                maximumLineCount: 5
                                elide: Text.ElideRight
                                color: Theme.muted
                                TapHandler {
                                    enabled: card.defaultAction !== null
                                    onTapped: Notifs.act(card.n, card.defaultAction)
                                }
                            }
                            Flow {
                                Layout.fillWidth: true
                                visible: card.actions.length > 0
                                spacing: 12
                                Repeater {
                                    model: card.actions
                                    ActionText {
                                        required property var modelData
                                        text: modelData.text
                                        onClicked: Notifs.act(card.n, modelData)
                                    }
                                }
                            }
                            // no countdown on critical
                            Row {
                                visible: card.timeout > 0
                                Layout.topMargin: 2
                                spacing: 2
                                Repeater {
                                    model: 20
                                    Rectangle {
                                        required property int index
                                        width: 8
                                        height: 3
                                        color: index < Math.ceil(card.remaining * 20) ? card.tone : Theme.dim
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
