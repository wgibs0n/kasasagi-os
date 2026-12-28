import QtQuick

// SIGNAL's transcript (L on the radio panel): synced lyrics typed out at a cursor like a teleprompter,
// plain lyrics rolled over the song, host lines along the bottom. All data from Radio (radiod reads the
// lyrics from disk, see tools/lyrics.py).
Item {
    id: root
    clip: true

    readonly property var lines: Radio.lyricLines
    readonly property string kind: Radio.on || Radio.tape ? Radio.lyricsKind : ""
    readonly property real pos: Radio.songPos
    // -1 before the first line
    readonly property int at: {
        let i = -1;
        for (let k = 0; k < lines.length; k++) {
            if (lines[k][0] <= pos)
                i = k;
            else
                break;
        }
        return i;
    }
    // false while the panel holding it is closed: the cursor blink and the host typer rest
    property bool active: true
    property bool blink: true
    Timer {
        interval: 420
        repeat: true
        running: root.visible && root.active
        onTriggered: root.blink = !root.blink
    }

    Item {
        id: head
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: 18
        BarText {
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            text: "Transcript"
            color: Theme.cyan
            font.pixelSize: Theme.textMicro
            font.family: Theme.face(Theme.textMicro)
            font.letterSpacing: 2
        }
        BarText {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            readonly property var status: ({
                "timed": [root.at < 0 && root.lines.length ? "SYNC LOCK  T-" + Math.ceil(root.lines[0][0] - root.pos) : "SYNC LOCK", Theme.cyan],
                "plain": ["FREE ROLL", Theme.warn],
                "instrumental": ["CARRIER ONLY", Theme.cyan],
                "none": ["NO TRANSCRIPT", Theme.warn],
                "search": ["SCANNING", Theme.cyan],
                "": [Radio.on || Radio.tape ? "ACQUIRING" : "NO CARRIER", Theme.border]
            })[Radio.haunted ? "" : root.kind] ?? ["", Theme.border]
            text: Radio.haunted ? "Intercept" : status[0]
            color: Radio.haunted ? Theme.fg : status[1]
            leftPadding: Radio.haunted ? 4 : 0
            rightPadding: Radio.haunted ? 4 : 0
            // the intercept on the danger plate
            Rectangle {
                visible: Radio.haunted
                z: -1
                anchors.fill: parent
                color: Theme.danger
            }
            font.pixelSize: Theme.textMicro
            font.family: Theme.face(Theme.textMicro)
            font.letterSpacing: 2
        }
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 1
            color: Theme.border
        }
    }

    ListView {
        id: list
        anchors { left: parent.left; right: parent.right; top: head.bottom; bottom: hostStrip.top; topMargin: 6; bottomMargin: 4 }
        visible: (root.kind === "timed" || root.kind === "plain") && !Radio.haunted
        model: root.lines
        interactive: false
        spacing: 4
        currentIndex: Math.max(0, root.at)
        // the current line sits a bit above the middle
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: height * 0.4
        preferredHighlightEnd: height * 0.4 + 20
        highlightMoveDuration: 380
        highlightMoveVelocity: -1

        delegate: Item {
            id: row
            required property var modelData
            required property int index
            readonly property int rel: index - root.at
            readonly property bool live: rel === 0
            readonly property string words: modelData[1] || "· · ·"
            // typed fast, done well before the next line
            readonly property real next: index + 1 < root.lines.length ? root.lines[index + 1][0] : modelData[0] + 6
            readonly property real perChar: Math.min(0.035, Math.max(0.008, (next - modelData[0]) * 0.55 / Math.max(1, words.length)))
            readonly property int shown: live ? Math.max(0, Math.min(words.length, Math.floor((root.pos - modelData[0]) / perChar) + 1)) : words.length
            width: list.width
            // the whole line is laid out from the start and the cursor drawn over it, so wrapping never changes mid-type
            height: line.implicitHeight
            opacity: rel < 0 ? Math.max(0.12, 0.55 + rel * 0.14) : rel === 0 ? 1 : rel <= 2 ? 0.55 : 0.25

            function esc(t) {
                return t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
            }

            BarText {
                id: prompt
                width: 14
                height: row.height
                visible: row.live
                text: ">"
                color: Theme.accent
                font.pixelSize: line.font.pixelSize
                font.family: Theme.face(line.font.pixelSize)
                verticalAlignment: Text.AlignTop
            }
            TextEdit {
                id: line
                x: prompt.width
                width: parent.width - prompt.width
                readOnly: true
                activeFocusOnPress: false
                selectByMouse: false
                wrapMode: TextEdit.Wrap
                textFormat: TextEdit.RichText
                font.family: Theme.face(Theme.textBody)
                font.pixelSize: Theme.textBody
                font.capitalization: Font.AllUppercase
                color: row.live ? Theme.fg : row.rel < 0 ? Theme.muted : Theme.border
                text: row.live && row.shown < row.words.length
                    ? row.esc(row.words.slice(0, row.shown)) + "<span style='color:transparent'>" + row.esc(row.words.slice(row.shown)) + "</span>"
                    : row.esc(row.words)
            }
            Rectangle {
                // clamped: during a line change `shown` can run past the text
                readonly property rect at: row.live ? line.positionToRectangle(Math.min(row.shown, line.length)) : Qt.rect(0, 0, 0, 0)
                visible: row.live && (row.shown < row.words.length || root.blink)
                x: line.x + at.x + (row.shown >= row.words.length ? 2 : 0)
                y: line.y + at.y + 1
                width: Math.round(line.font.pixelSize * 0.6)
                height: Math.max(4, at.height - 2)
                color: Theme.fg
            }
        }
    }

    // the haunt's transcript printed as lines like the lyrics: the live one typed in place and glitching, older ones fading
    Column {
        id: hauntRows
        anchors.centerIn: list
        spacing: 4
        visible: Radio.haunted && Radio.feedItems.length > 0
        Repeater {
            model: Radio.feedItems
            BarText {
                required property string modelData
                required property int index
                anchors.horizontalCenter: parent.horizontalCenter
                text: modelData
                color: Theme.accent
                opacity: Math.max(0.15, 1 - (Radio.feedItems.length - 1 - index) * 0.25)
                font.capitalization: Font.AllUppercase
                font.pixelSize: Theme.textReadout
                font.family: Theme.face(Theme.textReadout)
                font.letterSpacing: 2
            }
        }
    }

    Column {
        anchors.centerIn: list
        spacing: 6
        visible: !list.visible
        BarText {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !hauntRows.visible
            readonly property string msg: Radio.haunted ? (Radio.feed || Radio.noise) : root.kind === "instrumental" ? "♪ INSTRUMENTAL ♪" : root.kind === "none" ? "NO TRANSCRIPT ON FILE" : root.kind === "search" ? "SCANNING LRCLIB" : Radio.on || Radio.tape ? "ACQUIRING" : "NO CARRIER"
            text: msg
            font.capitalization: Font.AllUppercase
            color: Radio.haunted ? Theme.accent : root.kind === "none" ? Theme.warn : root.kind === "instrumental" || root.kind === "search" ? Theme.cyan : Theme.border
            font.pixelSize: Theme.textReadout
            font.family: Theme.face(Theme.textReadout)
            font.letterSpacing: 1
        }
        BarText {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !Radio.haunted && (root.kind === "instrumental" || root.kind === "none")
            text: (root.kind === "instrumental" ? "No voice on this carrier" : Radio.lyricsAsked ? "Nothing on LRCLIB" : "Scanning LRCLIB") + (root.blink ? " █" : "  ")
            color: Theme.muted
            font.pixelSize: Theme.textMicro
            font.family: Theme.face(Theme.textMicro)
            font.letterSpacing: 1
        }
    }

    Item {
        id: hostStrip
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        readonly property string host: Radio.on ? (Radio.stations[Radio.current]?.host ?? "") : ""
        readonly property bool up: Radio.say !== ""
        property double since: 0
        property int typed: 0
        height: up ? hostText.implicitHeight + 8 : 0
        Behavior on height { NumberAnimation { duration: Theme.fast } }
        Connections {
            target: Radio
            function onSayChanged() {
                hostStrip.since = Date.now();
                hostStrip.typed = 0;
            }
        }
        Timer {
            interval: 40
            repeat: true
            running: hostStrip.up && root.active
            onTriggered: hostStrip.typed = Math.floor((Date.now() - hostStrip.since) / 45)
        }
        Rectangle {
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 1
            color: Theme.border
            visible: hostStrip.up
        }
        BarText {
            id: hostText
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            visible: hostStrip.up
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            font.capitalization: Font.AllUppercase
            font.pixelSize: Theme.textBody
            font.family: Theme.face(Theme.textBody)
            lineHeightMode: Text.FixedHeight
            lineHeight: font.pixelSize + 5
            color: Theme.accent
            text: (hostStrip.host ? hostStrip.host + " ▸ " : "Host ▸ ") + Radio.say.slice(0, hostStrip.typed) + "█"
        }
    }

    // faint scanlines
    Column {
        anchors.fill: parent
        spacing: 2
        Repeater {
            model: Math.max(0, Math.ceil(root.height / 3))
            Rectangle {
                width: root.width
                height: 1
                color: Theme.black
                opacity: Theme.faint
            }
        }
    }
}
