import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Wayland

// The SIGNAL radio panel (click the radio button): spectrum, receiver, station dial, transcription; the tape
// lists (T) in the dial's place. State and playback are in Radio.qml / radiod.py; this is the view and keys.
// Keys (onKeyPressed below): J / K dial, Enter tunes, B band, v / V volume, P power, M mute, L transcript,
// C box view, T tape; on the tape A sort, / search, Backspace back.
Item {
    id: root
    // the bar item it opens under (the indicator passes itself: built by LazyPanel, its parent is a Loader)
    property Item anchor: parent
    property bool open: false
    property var screen: null

    readonly property var players: [...Mpris.players.values]
    property int index: 0

    // index into Radio.presets; follows what gets tuned
    property int cursor: 0
    function moveCursor(d: int): void {
        const n = Radio.presets.length;
        if (!n)
            return;
        cursor = (cursor + d + n) % n;
        Sound.play("tick");
    }
    function syncCursor(): void {
        const i = Radio.presets.indexOf(Radio.current);
        if (i >= 0)
            cursor = i;
        else if (cursor >= Radio.presets.length)
            cursor = 0;
    }
    onOpenChanged: {
        Radio.viewers += open ? 1 : -1;
        if (open && onSignal) {
            syncCursor();
            if (Radio.tapeView)
                openTape();
        }
    }
    Component.onDestruction: if (open)
        Radio.viewers--

    // tape lists: by artist (artist > albums > tracks) or by album; positions kept by name for Backspace
    property string tapeSort: "artist"
    property string tapeQuery: ""
    property bool tapeSearching: false
    property int tapeLevel: 0              // 0: the top list (or the search's results), 1: an artist's albums, 2: an album's tracks
    property string tapeArtistName: ""
    property string tapeKey: ""
    property var tapeBack: []              // [{level, cursor}] to go back to
    property int tapeCursor: 0
    readonly property var tapeAlbumNow: Radio.albums.find(a => a.key === tapeKey) ?? null
    readonly property var albumsAZ: Radio.albums.slice().sort((a, b) => a.title.localeCompare(b.title, undefined, { sensitivity: "base" }))
    // {kind, label, on, what to open}
    readonly property var tapeRows: {
        const t = Radio.tape;
        const album = a => ({ kind: "album", key: a.key, label: a.title + (tapeSort === "album" ? " — " + a.artist : a.year ? " · " + a.year : ""), on: !!t && a.key === t.key });
        if (tapeLevel === 2)
            return (tapeAlbumNow?.tracks ?? []).map((tr, i) => ({ kind: "track", key: tapeKey, at: i, label: tr.title, on: !!t && t.key === tapeKey && t.at === i }));
        if (tapeLevel === 1)
            return (Radio.artists.find(a => a.name === tapeArtistName)?.albums ?? []).map(album);
        // search narrows the top list only (artists by name, albums by title)
        const q = tapeQuery.toLowerCase();
        if (tapeSort === "album")
            return albumsAZ.filter(a => !q || a.title.toLowerCase().includes(q)).map(album);
        return Radio.artists.filter(a => !q || a.name.toLowerCase().includes(q)).map(a => ({ kind: "artist", name: a.name, label: a.name, on: !!t && a.name === t.artist }));
    }
    // C: spectrum, transcript, cover art
    function cycleView(): void {
        if (Radio.showLyrics) {
            Radio.showLyrics = false;
            Radio.showCover = true;
        } else if (Radio.showCover)
            Radio.showCover = false;
        else
            Radio.showLyrics = true;
        Sound.play("tick");
    }
    function moveTape(d: int): void {
        const n = tapeRows.length;
        if (!n)
            return;
        tapeCursor = Math.max(0, Math.min(n - 1, tapeCursor + d));
        Sound.play("tick");
    }
    function pickTape(): void {
        const r = tapeRows[tapeCursor];
        if (!r)
            return;
        if (r.kind === "track") {
            Radio.tapePlay(r.key, r.at);
        } else {
            tapeBack = tapeBack.concat([{ level: tapeLevel, cursor: tapeCursor }]);
            if (r.kind === "artist") {
                tapeArtistName = r.name;
                tapeLevel = 1;
                tapeCursor = 0;
            } else {
                tapeKey = r.key;
                tapeLevel = 2;
                tapeCursor = Radio.tape && Radio.tape.key === r.key ? Radio.tape.at : 0;
            }
        }
        tapeSearching = false;
        Sound.play("click");
    }
    function backTape(): void {
        if (!tapeBack.length)
            return;
        const b = tapeBack[tapeBack.length - 1];
        tapeBack = tapeBack.slice(0, -1);
        tapeLevel = b.level;
        tapeCursor = b.cursor;
        Sound.play("tick");
    }
    function sortTape(): void {
        tapeSort = tapeSort === "artist" ? "album" : "artist";
        tapeQuery = "";
        tapeSearching = false;
        tapeLevel = 0;
        tapeBack = [];
        tapeCursor = 0;
        Sound.play("click");
    }
    function searchTape(q: string): void {
        tapeQuery = q;
        tapeLevel = 0;
        tapeBack = [];
        tapeCursor = 0;
    }
    function endSearch(): void {
        tapeSearching = false;
        searchTape("");
        Sound.play("tick");
    }
    // open on the playing album and track, else where they were left
    function openTape(): void {
        Radio.loadAlbums();
        const t = Radio.tape;
        if (!t || !Radio.albums.length)
            return;
        tapeQuery = "";
        tapeSearching = false;
        if (tapeSort === "artist") {
            const ai = Radio.artists.findIndex(a => a.name === t.artist);
            const bi = ai >= 0 ? Radio.artists[ai].albums.findIndex(a => a.key === t.key) : -1;
            if (bi < 0)
                return;
            tapeArtistName = t.artist;
            tapeBack = [{ level: 0, cursor: ai }, { level: 1, cursor: bi }];
        } else {
            const zi = albumsAZ.findIndex(a => a.key === t.key);
            if (zi < 0)
                return;
            tapeBack = [{ level: 0, cursor: zi }];
        }
        tapeKey = t.key;
        tapeLevel = 2;
        tapeCursor = t.at;
    }
    // reel-to-reel key sounds (sounds/CREDITS.md)
    function toggleTape(): void {
        Radio.tapeView = !Radio.tapeView;
        if (Radio.tapeView)
            openTape();
        Sound.play(Radio.tapeView ? "tape-on" : "tape-off");
    }
    // the catalogue arrives after the lists open: find the tape in it
    Connections {
        target: Radio
        function onAlbumsChanged() {
            if (Radio.tapeView && Radio.tape && root.tapeLevel === 0)
                root.openTape();
        }
    }
    Connections {
        target: Radio
        function onCurrentChanged() { root.syncCursor(); }
        function onBandChanged() { root.syncCursor(); }
    }
    // "media" (players) or "signal" (radio)
    property string tab: "media"
    readonly property bool onSignal: tab === "signal"
    // jumps to whatever starts playing
    readonly property var player: players[Math.min(index, players.length - 1)] ?? null

    onPlayersChanged: {
        const playing = players.findIndex(p => p.isPlaying);
        if (playing >= 0)
            index = playing;
        else if (index >= players.length)
            index = 0;
    }

    function time(s) {
        if (!s || s < 0 || !isFinite(s))
            return "0:00";
        s = Math.floor(s);
        const m = Math.floor(s / 60);
        const h = Math.floor(m / 60);
        const ss = String(s % 60).padStart(2, "0");
        return h > 0 ? h + ":" + String(m % 60).padStart(2, "0") + ":" + ss : m + ":" + ss;
    }

    // MPRIS doesn't push position: poll while visible
    Timer {
        running: root.open && (root.player?.isPlaying ?? false) && (root.player?.positionSupported ?? false)
        interval: 500
        repeat: true
        // a player whose bus name has gone (a closed browser tab) is skipped until the list drops it
        onTriggered: if (Mpris.players.values.includes(root.player)) root.player.positionChanged()
    }

    DropPanel {
        title: "Signal"
        open: root.open
        anchorItem: root.anchor
        panelWidth: 660
        panelHeight: content.implicitHeight + 28
        onCloseRequested: root.open = false
        hoverOpen: false
        // OnDemand: Hyprland focuses it on open, so the keys work at once
        keyboardFocus: WlrKeyboardFocus.OnDemand

        onKeyPressed: e => {
            if (!root.onSignal)
                return;
            const shift = e.modifiers & Qt.ShiftModifier;
            if (e.modifiers & ~(Qt.ShiftModifier | Qt.KeypadModifier))
                return;
            if (Radio.tapeView && root.tapeSearching) {
                if (e.key === Qt.Key_Escape)
                    root.endSearch();
                else if (e.key === Qt.Key_Backspace) {
                    if (root.tapeQuery.length)
                        root.searchTape(root.tapeQuery.slice(0, -1));
                    else
                        root.endSearch();
                } else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)
                    root.pickTape();
                else if (e.key === Qt.Key_Up)
                    root.moveTape(-1);
                else if (e.key === Qt.Key_Down)
                    root.moveTape(1);
                else if (e.text.length === 1 && e.text >= " ")
                    root.searchTape(root.tapeQuery + e.text);
                else
                    return;
                e.accepted = true;
                return;
            }
            // after the search, so a T typed into it is a letter
            if (e.key === Qt.Key_T) {
                root.toggleTape();
                e.accepted = true;
                return;
            }
            if (Radio.tapeView) {
                switch (e.key) {
                case Qt.Key_Slash:
                    root.tapeSearching = true;
                    Sound.play("tick");
                    break;
                case Qt.Key_A:
                    root.sortTape();
                    break;
                case Qt.Key_Escape:
                    // Esc clears search results before it closes the panel
                    if (!root.tapeQuery.length || root.tapeLevel !== 0)
                        return;
                    root.endSearch();
                    break;
                case Qt.Key_Up:
                case Qt.Key_K:
                    root.moveTape(-1);
                    break;
                case Qt.Key_Down:
                case Qt.Key_J:
                    root.moveTape(1);
                    break;
                case Qt.Key_Return:
                case Qt.Key_Enter:
                case Qt.Key_L:
                    root.pickTape();
                    break;
                case Qt.Key_Backspace:
                case Qt.Key_H:
                    root.backTape();
                    break;
                case Qt.Key_P:
                case Qt.Key_Space:
                    Radio.tapePause();
                    break;
                case Qt.Key_Comma:
                    Radio.tapeStep(-1);
                    break;
                case Qt.Key_Period:
                    Radio.tapeStep(1);
                    break;
                case Qt.Key_V:
                    Radio.setVolume(Radio.volume + (shift ? 5 : -5));
                    break;
                case Qt.Key_M:
                    Radio.toggleMute();
                    break;
                case Qt.Key_C:
                    root.cycleView();
                    break;
                default:
                    return;
                }
                e.accepted = true;
                return;
            }
            switch (e.key) {
            case Qt.Key_Up:
            case Qt.Key_K:
                root.moveCursor(-1);
                break;
            case Qt.Key_Down:
            case Qt.Key_J:
                root.moveCursor(1);
                break;
            case Qt.Key_Return:
            case Qt.Key_Enter: {
                const i = Radio.presets[root.cursor];
                if (i !== undefined)
                    Radio.toggle(i);
                break;
            }
            case Qt.Key_B:
                Radio.nextBand();
                break;
            case Qt.Key_V:
                Radio.setVolume(Radio.volume + (shift ? 5 : -5));
                break;
            case Qt.Key_P:
                Radio.power();
                break;
            case Qt.Key_M:
                Radio.toggleMute();
                break;
            case Qt.Key_C:
                root.cycleView();
                break;
            default:
                return;
            }
            e.accepted = true;
        }

        Item {
            id: panel
            anchors.fill: parent

            ColumnLayout {
                id: content
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 16
                spacing: 12

                // two columns: spectrum and controls left; receiver, dial, transcription right
                RowLayout {
                    id: radioBox
                    Layout.fillWidth: true
                    spacing: 16
                    visible: root.onSignal

                    readonly property var cur: Radio.on ? Radio.stations[Radio.current] : null

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 10

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 6
                            Layout.fillHeight: true
                            spacing: 4

                            Item {
                                Layout.fillWidth: true
                                implicitHeight: 22
                                // the song's progress: a station's while the transcript shows, a tape's always
                                readonly property bool timeline: (Radio.showLyrics && Radio.on || Radio.tapeView && !!Radio.tape) && Radio.lyricsDur > 0
                                id: ruler
                                Item {
                                    anchors.fill: parent
                                    readonly property bool timeline: ruler.timeline
                                    // the song's ruler keeps its 4 x 10; the band meter has a major tick per label and 5 steps between
                                    readonly property int majors: timeline ? 4 : Math.max(1, Radio.meterLabels.length - 1)
                                    readonly property int sub: timeline ? 10 : 5
                                    Repeater {
                                        model: parent.timeline ? [0, 0.25, 0.5, 0.75, 1].map(f => [root.time(f * Radio.lyricsDur), f]) : Radio.meterLabels
                                        BarText {
                                            required property var modelData
                                            x: Math.round(modelData[1] * (parent.width - 1)) - width / 2 + (modelData[1] === 0 ? width / 2 : 0) - (modelData[1] === 1 ? width / 2 : 0)
                                            y: 0
                                            text: modelData[0]
                                            color: Theme.muted
                                            font.pixelSize: Theme.textMicro
                                            font.family: Theme.face(Theme.textMicro)
                                        }
                                    }
                                    Rectangle {
                                        y: 16
                                        width: parent.width
                                        height: 1
                                        color: Theme.border
                                    }
                                    Repeater {
                                        model: parent.majors * parent.sub + 1
                                        Rectangle {
                                            required property int index
                                            readonly property bool major: index % parent.sub === 0
                                            x: Math.round(index / (parent.majors * parent.sub) * (parent.width - 1))
                                            y: major ? 11 : 13
                                            width: 1
                                            height: major ? 10 : 8
                                            color: major ? Theme.fg : Theme.border
                                        }
                                    }
                                    Rectangle {
                                        visible: parent.timeline
                                        x: Math.round(Math.max(0, Math.min(1, Radio.songPos / Math.max(1, Radio.lyricsDur))) * (parent.width - 2))
                                        y: 9
                                        width: 2
                                        height: 13
                                        color: Theme.accent
                                    }
                                }

                                // band meter pointers: the tuned station fixed on its number, the dial's cursor gliding to
                                // whichever station it sits on. The tuned one is drawn last, so it caps the cursor when they meet.
                                Rectangle {
                                    id: cursorMark
                                    readonly property var st: Radio.stations[Radio.presets[root.cursor]]
                                    visible: !ruler.timeline && !Radio.tapeView && !!st && !!st.freq
                                    x: Math.round(Radio.meterPos(st ? st.freq : 0) * (ruler.width - 2))
                                    y: 11
                                    width: 2
                                    height: 11
                                    // cyan, apart from the tuned station's orange
                                    color: Theme.cyan
                                    Behavior on x {
                                        NumberAnimation { duration: Theme.fast; easing.type: Theme.ease }
                                    }
                                }
                                Rectangle {
                                    id: tunedMark
                                    readonly property var st: Radio.on ? Radio.stations[Radio.current] : null
                                    visible: !ruler.timeline && !Radio.tapeView && !!st && st.band === Radio.band && !!st.freq
                                    x: Math.round(Radio.meterPos(st ? st.freq : 0) * (ruler.width - 2))
                                    y: 9
                                    width: 2
                                    height: 13
                                    color: Theme.accent
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.minimumHeight: 200
                                color: "transparent"
                                border.width: 1
                                border.color: Theme.border
                                readonly property bool coverUp: Radio.showCover
                                // off air with no tape, the box is an empty module slot
                                readonly property bool slotEmpty: !Radio.on && !Radio.tape
                                // cover art dithered in blocks (shaders/dither.frag), like Signalis's pictures
                                Image {
                                    id: coverArt
                                    visible: false
                                    anchors.fill: parent
                                    anchors.margins: 24
                                    source: Radio.cover ? "file://" + Radio.cover : ""
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    cache: false
                                    smooth: true
                                    mipmap: true
                                    sourceSize.width: 512
                                    sourceSize.height: 512
                                }
                                ShaderEffect {
                                    id: coverFx
                                    visible: parent.coverUp && coverArt.status === Image.Ready && !emptySlot.visible
                                    anchors.fill: coverArt
                                    property variant source: coverArt
                                    property size size: Qt.size(width, height)
                                    property real cell: 2
                                    property real levels: 4
                                    // scans in from the top on each new cover
                                    property real reveal: 1
                                    fragmentShader: Qt.resolvedUrl("shaders/dither.frag.qsb")
                                    onVisibleChanged: if (visible)
                                        scanIn.restart()
                                    NumberAnimation {
                                        id: scanIn
                                        target: coverFx
                                        property: "reveal"
                                        from: 0
                                        to: 1
                                        // the cover drawn in as a scan, at an even speed (a picture, not interface motion)
                                        readonly property int scanMs: 650
                                        duration: scanMs
                                        easing.type: Easing.Linear // raw: a scan line moves at an even speed
                                    }
                                    Connections {
                                        target: coverArt
                                        function onStatusChanged() {
                                            if (coverArt.status === Image.Ready && coverFx.visible)
                                                scanIn.restart();
                                        }
                                    }
                                }
                                BarText {
                                    visible: parent.coverUp && coverArt.status !== Image.Ready && !emptySlot.visible
                                    anchors.centerIn: parent
                                    text: Radio.tapeView ? (Radio.tape ? "No cover" : "No tape") : Radio.on ? "No cover" : "Off air"
                                    color: Theme.border
                                    font.letterSpacing: 2
                                }
                                SegSpectrum {
                                    visible: !Radio.showLyrics && !parent.coverUp && !emptySlot.visible
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    anchors.bottomMargin: 16
                                    // Signalis's receiver: 22 strips, a bit under half of each slot drawn
                                    columns: 22
                                    rows: 60
                                    rowGap: 1
                                    colFill: 0.43
                                    maxLevel: 1
                                    levels: sigScope.amp
                                }
                                LyricsFeed {
                                    active: root.open
                                    visible: Radio.showLyrics && !emptySlot.visible
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    anchors.bottomMargin: 16
                                }
                                // Signalis's NO MODULE slot, animated in and out with the power
                                Item {
                                    id: emptySlot
                                    readonly property bool want: parent.slotEmpty
                                    visible: want || slotOut.running
                                    anchors.fill: parent
                                    readonly property real fh: Math.round(height * 0.66)
                                    readonly property real fw: Math.round(fh * 0.64)
                                    // set once at start; only the animations move them after
                                    property real frameK: 0     // the frame's height, 0 a line .. 1 whole
                                    property real diagK: 0      // how far the stroke has run
                                    property real plateK: 0     // the plate's width
                                    property real plateOp: 0
                                    Component.onCompleted: frameK = diagK = plateK = plateOp = want ? 1 : 0
                                    onWantChanged: {
                                        if (want) {
                                            slotOut.stop();
                                            slotIn.restart();
                                        } else {
                                            slotIn.stop();
                                            slotOut.restart();
                                        }
                                    }
                                    SequentialAnimation {
                                        id: slotIn
                                        PropertyAction { target: emptySlot; properties: "frameK,diagK,plateK,plateOp"; value: 0 }
                                        NumberAnimation { target: emptySlot; property: "frameK"; from: 0.02; to: 1; duration: Theme.move; easing.type: Theme.ease }
                                        NumberAnimation { target: emptySlot; property: "diagK"; to: 1; duration: Theme.fast; easing.type: Theme.ease }
                                        PropertyAction { target: emptySlot; property: "plateK"; value: 0.15 }
                                        NumberAnimation { target: emptySlot; property: "plateOp"; to: 1; duration: Theme.tick }
                                        NumberAnimation { target: emptySlot; property: "plateOp"; to: 0.15; duration: Theme.tick }
                                        NumberAnimation { target: emptySlot; property: "plateOp"; to: 1; duration: Theme.tick }
                                        NumberAnimation { target: emptySlot; property: "plateK"; to: 1; duration: Theme.fast; easing.type: Theme.ease }
                                    }
                                    SequentialAnimation {
                                        id: slotOut
                                        NumberAnimation { target: emptySlot; property: "plateOp"; to: 0.1; duration: Theme.tick }
                                        NumberAnimation { target: emptySlot; property: "plateOp"; to: 0.9; duration: Theme.tick }
                                        NumberAnimation { target: emptySlot; property: "plateOp"; to: 0; duration: Theme.tick }
                                        PropertyAction { target: emptySlot; property: "diagK"; value: 0 }
                                        NumberAnimation { target: emptySlot; property: "frameK"; to: 0.02; duration: Theme.fast; easing.type: Theme.ease }
                                        NumberAnimation { target: emptySlot; property: "frameK"; to: 0; duration: Theme.tick }
                                    }
                                    Rectangle {
                                        id: slotFrame
                                        anchors.centerIn: parent
                                        anchors.verticalCenterOffset: -3
                                        width: emptySlot.fw
                                        height: Math.max(1, Math.round(emptySlot.fh * emptySlot.frameK))
                                        visible: emptySlot.frameK > 0
                                        color: "transparent"
                                        border.width: 1
                                        border.color: Theme.muted
                                        Rectangle {
                                            readonly property real len: Math.sqrt(emptySlot.fw * emptySlot.fw + emptySlot.fh * emptySlot.fh)
                                            visible: emptySlot.diagK > 0
                                            width: len * emptySlot.diagK
                                            height: 1
                                            transformOrigin: Item.TopLeft
                                            rotation: Math.atan2(emptySlot.fh, emptySlot.fw) * 180 / Math.PI
                                            color: Theme.muted
                                            antialiasing: true
                                        }
                                    }
                                    Rectangle {
                                        anchors.centerIn: slotFrame
                                        readonly property real full: Math.max(emptySlot.fw * 1.4, slotWord.implicitWidth + 28)
                                        width: Math.round(full * emptySlot.plateK)
                                        height: 22
                                        visible: emptySlot.plateOp > 0
                                        opacity: emptySlot.plateOp
                                        color: Theme.accent
                                        clip: true
                                        BarText {
                                            id: slotWord
                                            anchors.centerIn: parent
                                            text: Radio.tapeView ? "No tape" : "Off air"
                                            color: Theme.bg
                                            font.letterSpacing: 2
                                        }
                                    }
                                }
                                BarText {
                                    anchors { left: parent.left; bottom: parent.bottom; margins: 4 }
                                    text: parent.coverUp ? "ART" : Radio.showLyrics ? "TXT" : "FFT"
                                    color: Theme.border
                                    font.pixelSize: Theme.textMicro
                                    font.family: Theme.face(Theme.textMicro)
                                }
                                BarText {
                                    anchors { right: parent.right; bottom: parent.bottom; margins: 4 }
                                    text: parent.coverUp ? "" : Radio.showLyrics ? (Radio.on && Radio.lyricsDur > 0 ? root.time(Radio.songPos) + " / " + root.time(Radio.lyricsDur) : "--:--") : "KHZ"
                                    color: Theme.border
                                    font.pixelSize: Theme.textMicro
                                    font.family: Theme.face(Theme.textMicro)
                                }
                                ScopeViz {
                                    id: sigScope
                                    visible: false
                                    active: root.open && root.onSignal && !Radio.showLyrics
                                }
                            }
                        }

                        // tags: power, mute, bands; click to switch
                        Row {
                            Layout.fillWidth: true
                            spacing: 6
                            Repeater {
                                model: [
                                    // lit while SIGNAL makes sound, radio or tape; with a tape in (radio off) it pauses / plays the tape
                                    { label: "EIN", on: Radio.playing, act: () => Radio.tape && !Radio.on ? Radio.tapePause() : Radio.power() },
                                    { label: "STUMM", on: Radio.muted, act: () => Radio.toggleMute() },
                                    { label: "YM", on: Radio.band === "ym", act: () => { if (Radio.band !== "ym") Radio.nextBand(); } },
                                    { label: "ZM", on: Radio.band === "zm", act: () => { if (Radio.band !== "zm") Radio.nextBand(); } },
                                    // no tag for the tape's sort: the list shows it
                                    { label: "TAPE", on: Radio.tapeView, act: () => root.toggleTape() }
                                ]
                                Rectangle {
                                    required property var modelData
                                    width: tagText.implicitWidth + 16
                                    height: 20
                                    color: modelData.on ? Theme.accent : "transparent"
                                    border.width: modelData.on ? 0 : 1
                                    border.color: Theme.border
                                    BarText {
                                        id: tagText
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: modelData.on ? Theme.bg : Theme.muted
                                        font.pixelSize: Theme.textBody
                                        font.family: Theme.face(Theme.textBody)
                                        font.letterSpacing: 1
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            Sound.play("click");
                                            modelData.act();
                                        }
                                    }
                                }
                            }
                        }

                        // level: draggable ruler, wheel too
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            BarText {
                                Layout.preferredWidth: 48
                                text: "Pegel"
                                color: Theme.muted
                                font.pixelSize: Theme.textBody
                                font.family: Theme.face(Theme.textBody)
                                font.letterSpacing: 1
                            }

                            Item {
                                Layout.fillWidth: true
                                implicitHeight: 22
                                opacity: Radio.muted ? 0.45 : 1

                                RulerMeter {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width
                                    value: Radio.volume / 100
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onPressed: e => Radio.setVolume(e.x / width * 100)
                                    onPositionChanged: e => {
                                        if (pressed)
                                            Radio.setVolume(e.x / width * 100);
                                    }
                                    onWheel: w => Radio.setVolume(Radio.volume + (w.angleDelta.y > 0 ? 5 : -5))
                                }
                            }

                            BarText {
                                text: Radio.volume + "%"
                                color: Theme.fg
                                font.pixelSize: Theme.textBody
                                font.family: Theme.face(Theme.textBody)
                                Layout.preferredWidth: 38
                                horizontalAlignment: Text.AlignRight
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.preferredWidth: 300
                        Layout.maximumWidth: 300
                        Layout.alignment: Qt.AlignTop
                        spacing: 10

                        Rectangle {
                            id: receiver
                            Layout.fillWidth: true
                            // on the tape the machine takes the heading's room too
                            implicitHeight: Radio.tapeView ? 112 : 92
                            color: "transparent"
                            border.width: Radio.tapeView ? 0 : 2
                            border.color: Theme.accent

                            Rectangle {
                                visible: !Radio.tapeView
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 6
                                implicitWidth: rxLabel.implicitWidth + 28
                                implicitHeight: 16
                                width: implicitWidth
                                height: implicitHeight
                                color: Theme.fg
                                BarText {
                                    id: rxLabel
                                    anchors.centerIn: parent
                                    text: "Receiver"
                                    color: Theme.bg
                                    font.pixelSize: Theme.textBody
                                    font.family: Theme.face(Theme.textBody)
                                    font.letterSpacing: 2
                                }
                            }
                            BarText {
                                anchors.left: parent.left
                                anchors.leftMargin: 8
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 6
                                visible: !Radio.tapeView
                                text: "Freq"
                                color: Theme.border
                                font.pixelSize: Theme.textBody
                                font.family: Theme.face(Theme.textBody)
                            }
                            BarText {
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 6
                                visible: !Radio.tapeView
                                text: Radio.band + " kHz"
                                color: Theme.border
                                font.pixelSize: Theme.textBody
                                font.family: Theme.face(Theme.textBody)
                            }
                            // the tape machine: two reels (TapeReel.qml, album and artist on the labels) drawn once and turned on
                            // the GPU while it plays, under one Canvas for the tape path, nameplate, counter windows, track place
                            // and PLAY / PAUSE lamps, repainted only when those change. The counter is a deck's 3-digit
                            // mechanical one rolling on top (`counter`)
                            Item {
                                id: deck
                                visible: Radio.tapeView
                                anchors.fill: parent
                                readonly property bool live: !!Radio.tape
                                readonly property real reelR: Math.min(height * 0.43, 40)
                                readonly property real reelY: height / 2 - 2
                                // a turn every 5 s (1.25 rad/s), held while paused
                                property real turn: 0
                                NumberAnimation on turn {
                                    from: 0
                                    to: 360
                                    readonly property int reelMs: 5027
                                    duration: reelMs
                                    loops: Animation.Infinite
                                    running: deck.visible && root.open && deck.live
                                    paused: running && Radio.tape.paused
                                }
                                Repeater {
                                    model: 2
                                    TapeReel {
                                        required property int index
                                        side: index
                                        r: deck.reelR
                                        x: (index ? deck.width - deck.reelR - 4 : deck.reelR + 4) - width / 2
                                        y: deck.reelY - height / 2
                                        rotation: deck.turn
                                        words: Radio.tape ? ((index ? Radio.tape.artist : Radio.tape.album) + " · ").toUpperCase() : ""
                                        ink: deck.live ? Theme.accent : Theme.border
                                        fg: deck.live ? Theme.fg : Theme.border
                                        fontFamily: Theme.font
                                    }
                                }
                                Canvas {
                                    id: machine
                                    anchors.fill: parent
                                    readonly property string look: [deck.live, Radio.tape?.at, Radio.tape?.count, Radio.tape?.paused, width, height].join("|")
                                    onLookChanged: requestPaint()
                                    onPaint: {
                                        const ctx = getContext("2d");
                                        ctx.reset();
                                        const a = Radio.tape;
                                        const live = !!a;
                                        const ink = String(live ? Theme.accent : Theme.border);
                                        const fg = String(live ? Theme.fg : Theme.border);
                                        const dim = String(Theme.border);
                                        const w = width, h = height;
                                        const font = px => px + "px '" + Theme.face(px) + "'";
                                        const circle = (x, y, r) => {
                                            ctx.beginPath();
                                            ctx.arc(x, y, r, 0, Math.PI * 2);
                                        };
                                        ctx.lineWidth = 1.2;
                                        ctx.strokeStyle = ink;
                                        ctx.fillStyle = ink;

                                        const R = deck.reelR, cy = deck.reelY;
                                        const reels = [R + 4, w - R - 4];

                                        const ty = h - 4, gx = reels[0] + R * 0.55, cx2 = reels[1] - R * 0.55;
                                        for (const x of [gx, cx2]) {
                                            circle(x, ty, 2.2);
                                            ctx.fill();
                                            circle(x, ty - 6.5, 3.6);
                                            ctx.stroke();
                                        }
                                        ctx.beginPath();
                                        ctx.moveTo(reels[0], cy + R * 0.62);
                                        ctx.lineTo(gx, ty + 2.2);
                                        ctx.lineTo(cx2, ty + 2.2);
                                        ctx.lineTo(reels[1], cy + R * 0.62);
                                        ctx.stroke();
                                        const fx = reels[0] + R + 8, fw = reels[1] - R - 8 - fx, fcx = fx + fw / 2;
                                        ctx.fillStyle = ink;
                                        ctx.textAlign = "center";
                                        ctx.fillRect(fcx - 50, 3, 100, 21);
                                        ctx.fillStyle = String(Theme.bg);
                                        ctx.font = "bold " + font(14);
                                        ctx.fillText("TAPE DECK", fcx, 18.5);
                                        const dw = 21, dh = 33, dy = 31;
                                        ctx.strokeStyle = ink;
                                        // the mechanical counter's three windows; its wheels roll in `counter` above
                                        const dx = counter.x;
                                        ctx.strokeRect(dx - 2, dy - 2, 3 * dw + 3, dh + 4);
                                        ctx.fillStyle = String(Theme.bg);
                                        for (let i = 0; i < 3; i++)
                                            ctx.fillRect(dx + i * dw, dy, dw - 1, dh);
                                        ctx.font = font(12);
                                        ctx.fillStyle = live ? fg : dim;
                                        ctx.fillText(live ? "TRK " + String(a.at + 1).padStart(2, "0") + " / " + String(a.count).padStart(2, "0") : "TRK -- / --", fcx, 83);
                                        const lamp = (x, label, on, lit) => {
                                            circle(x, 98, 4.2);
                                            ctx.fillStyle = on ? lit : "rgba(0,0,0,0)";
                                            ctx.fill();
                                            ctx.strokeStyle = on ? lit : dim;
                                            ctx.stroke();
                                            ctx.fillStyle = on ? fg : dim;
                                            ctx.textAlign = "left";
                                            ctx.fillText(label, x + 8, 102);
                                            ctx.textAlign = "center";
                                        };
                                        lamp(fcx - 52, "PLAY", live && !a.paused, ink);
                                        lamp(fcx + 6, "PAUSE", live && a.paused, ink);
                                    }
                                }
                            }
                            // a deck's 3-digit tape counter over the canvas's windows, counting from the album's start
                            // (one count every two seconds of tape) and wrapping at 999. The units wheel turns all the time;
                            // the tens and hundreds roll over only while the wheel below goes from 9 to 0, as on the real thing
                            Item {
                                id: counter
                                visible: deck.visible
                                readonly property int dw: 21
                                readonly property int dh: 33
                                x: Math.round(deck.width / 2 - 3 * dw / 2 + 1)
                                y: 31
                                width: 3 * dw
                                height: dh
                                // seconds into the album: the earlier tracks' lengths (from the catalogue, once loaded)
                                readonly property real before: {
                                    const t = Radio.tape;
                                    if (!t)
                                        return 0;
                                    const album = Radio.albums.find(a => a.key === t.key);
                                    return (album?.tracks ?? []).slice(0, t.at).reduce((s, tr) => s + (tr.dur || 0), 0);
                                }
                                // the song's position run on smoothly between radiod's updates, caught up when it drifts
                                property real pos: 0
                                readonly property real songPos: Radio.songPos
                                onSongPosChanged: if (Math.abs(pos - songPos) > 1.5) pos = songPos
                                FrameAnimation {
                                    running: counter.visible && root.open && deck.live && !Radio.tape.paused
                                    onTriggered: counter.pos += frameTime
                                }
                                readonly property real v: deck.live ? ((counter.before + Math.max(0, counter.pos)) / 2) % 1000 : 0
                                // each wheel's turn in digits, 0..10 (10 = back at 0)
                                function wheel(i: int): real {
                                    const units = v % 10;
                                    const carry = Math.max(0, units - 9);
                                    if (i === 2)
                                        return units;
                                    if (i === 1)
                                        return Math.floor(v / 10) % 10 + carry;
                                    return Math.floor(v / 100) % 10 + (Math.floor(v / 10) % 10 === 9 ? carry : 0);
                                }
                                Repeater {
                                    model: 3
                                    Item {
                                        id: wheelWin
                                        required property int index
                                        x: index * counter.dw
                                        width: counter.dw - 1
                                        height: counter.dh
                                        clip: true
                                        Column {
                                            y: -counter.wheel(wheelWin.index) * counter.dh
                                            Repeater {
                                                model: 11
                                                Text {
                                                    required property int index
                                                    width: wheelWin.width
                                                    height: counter.dh
                                                    horizontalAlignment: Text.AlignHCenter
                                                    verticalAlignment: Text.AlignVCenter
                                                    text: String(index % 10)
                                                    color: deck.live ? Theme.fg : Theme.border
                                                    font.family: Theme.face(Theme.textFigure)
                                                    font.pixelSize: Theme.textFigure
                                                    font.bold: true
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                            Row {
                                id: dial
                                visible: !Radio.tapeView
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 4
                                opacity: 1
                                readonly property string target: Radio.tapeView ? (Radio.tape ? String(Radio.tape.no ?? Radio.tape.at + 1).padStart(2, "0") + " " + root.time(Radio.songPos) : "-- -:--")
                                    : !radioBox.cur ? "---.---" : radioBox.cur.freq ? radioBox.cur.freq.toFixed(3) : "STREAM"
                                property string text: ""
                                // tuning: noise with digits locking in and glitching back
                                property var lockAt: []
                                property int tick: 0
                                readonly property string noise: "▒░▓█"
                                function render() {
                                    let s = "";
                                    for (let i = 0; i < target.length; i++) {
                                        const c = target[i];
                                        const done = !Radio.haunted && tick >= (lockAt[i] ?? 0);
                                        const glitch = done && tick < 34 && Math.random() < 0.12;
                                        s += (done && !glitch) || c === "." || c === "-" ? c : noise[Math.floor(Math.random() * noise.length)];
                                    }
                                    text = s;
                                }
                                onTargetChanged: {
                                    if (!Radio.tapeView && radioBox.cur && radioBox.cur.freq) {
                                        lockAt = Array.from(target, () => 10 + Math.floor(Math.random() * 20));
                                        tick = 0;
                                        tune.restart();
                                    } else {
                                        tune.stop();
                                        lockAt = [];
                                        // settled: the tape's clock re-renders each second
                                        tick = 99;
                                        render();
                                        opacity = 1;
                                    }
                                }
                                Component.onCompleted: render()
                                // the haunt: noise for as long as it plays
                                Timer {
                                    interval: 45
                                    running: Radio.haunted && root.open
                                    repeat: true
                                    onTriggered: {
                                        dial.render();
                                        dial.opacity = 0.3 + Math.random() * 0.7;
                                    }
                                    onRunningChanged: if (!running) {
                                        dial.tick = 99;
                                        dial.render();
                                        dial.opacity = 1;
                                    }
                                }
                                Timer {
                                    id: tune
                                    interval: 35
                                    repeat: true
                                    onTriggered: {
                                        dial.tick++;
                                        dial.render();
                                        dial.opacity = dial.tick < 34 ? 0.45 + Math.random() * 0.55 : 1;
                                        if (dial.tick >= 34) stop();
                                    }
                                }

                                // fixed-width cells so the noise fills the digits' space
                                Repeater {
                                    model: dial.text.length
                                    Item {
                                        required property int index
                                        readonly property string ch: dial.text[index]
                                        readonly property int shade: dial.noise.indexOf(ch)
                                        width: ch === "." ? 12 : 25
                                        height: 44
                                        BarText {
                                            anchors.centerIn: parent
                                            visible: parent.shade < 0
                                            text: parent.ch
                                            color: (Radio.tapeView ? Radio.tape : radioBox.cur) ? Theme.accent : Theme.border
                                            font.pixelSize: 40 // raw: the tuned frequency, the dial's one figure, sized to its 25 x 44 cells
                                            font.family: Theme.face(40)
                                            font.weight: Font.Light
                                            renderType: Text.CurveRendering
                                        }
                                        Rectangle {
                                            anchors.fill: parent
                                            anchors.topMargin: 3 // raw: the noise blocks match the 40 px digits
                                            anchors.bottomMargin: 3 // raw: the noise blocks match the 40 px digits
                                            visible: parent.shade >= 0
                                            color: Theme.accent
                                            opacity: [0.35, 0.2, 0.65, 1.0][Math.max(0, parent.shade)]
                                        }
                                    }
                                }
                            }
                        }

                        // station dial: the band's stations round a cursor, wrapping; rows fade with distance. Enter or click tunes.
                        Item {
                            id: stationDial
                            visible: !Radio.tapeView
                            Layout.fillWidth: true
                            readonly property int rowH: 24
                            readonly property int step: rowH + 3
                            readonly property int n: Radio.presets.length
                            implicitHeight: 9 * step - 4
                            clip: true

                            Repeater {
                                model: Radio.presets

                                Rectangle {
                                    id: st
                                    // modelData: station index; index: row in the band
                                    required property int modelData
                                    required property int index
                                    readonly property var station: Radio.stations[modelData]
                                    readonly property bool atCursor: index === root.cursor
                                    readonly property bool tuned: Radio.current === modelData
                                    // shortest way round
                                    readonly property int rel: {
                                        let d = (index - root.cursor) % stationDial.n;
                                        if (d > stationDial.n / 2) d -= stationDial.n;
                                        if (d < -stationDial.n / 2) d += stationDial.n;
                                        return d;
                                    }
                                    visible: Math.abs(rel) <= 4
                                    width: stationDial.width
                                    height: stationDial.rowH
                                    y: (stationDial.height - stationDial.rowH) / 2 + rel * stationDial.step
                                    // rows crossing the wrap jump instead of sliding
                                    Behavior on y {
                                        enabled: Math.abs(st.rel) < stationDial.n / 2 - 1
                                        NumberAnimation { duration: Theme.fast; easing.type: Theme.ease }
                                    }
                                    // the cursor row lit, the rest fading with distance: readable at a glance, you never lose your place
                                    opacity: 1 - Math.min(1, Math.abs(rel) / 4) * 0.7
                                    color: "transparent"
                                    DialCard {
                                        anchors.fill: parent
                                        lit: st.atCursor
                                        fill: st.atCursor ? Theme.fg : Theme.dim
                                    }
                                    BarText {
                                        anchors.centerIn: parent
                                        text: (st.station.glyph ? st.station.glyph + "  " : "") + Radio.label(st.station)
                                        font.bold: st.atCursor || st.tuned
                                        color: st.tuned ? Theme.accent : st.atCursor ? Theme.black : Theme.fg
                                        elide: Text.ElideRight
                                        width: Math.min(implicitWidth, parent.width - 24)
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.cursor = st.index;
                                            Radio.toggle(st.modelData);
                                        }
                                    }
                                }
                            }
                            WheelHandler {
                                onWheel: e => root.moveCursor(e.angleDelta.y > 0 ? -1 : 1)
                            }
                        }

                        // the tape lists in the dial's place; the playing row in the tuned colour
                        ColumnLayout {
                            visible: Radio.tapeView
                            Layout.fillWidth: true
                            // dial height minus what the deck's receiver adds (112 vs 92), so the panel keeps its size
                            Layout.preferredHeight: stationDial.implicitHeight - 20
                            spacing: 4
                            // the search line: a prompt slab with a counter
                            Rectangle {
                                id: searchSlab
                                visible: root.tapeSearching || root.tapeQuery.length > 0
                                readonly property color ink: root.tapeSearching ? Theme.accent : Theme.border
                                property real hits: root.tapeRows.length
                                Behavior on hits {
                                    NumberAnimation { duration: Theme.move; easing.type: Theme.ease }
                                }
                                Layout.fillWidth: true
                                // one row high, so the list keeps its place
                                implicitHeight: 24
                                color: Theme.bg
                                border.width: 2
                                border.color: ink
                                Rectangle {
                                    id: searchChip
                                    width: chipText.implicitWidth + 16
                                    height: parent.height
                                    color: searchSlab.ink
                                    BarText {
                                        id: chipText
                                        anchors.centerIn: parent
                                        text: "検索"
                                        color: Theme.bg
                                        font.family: Theme.fontCjk
                                        font.bold: true
                                        font.pixelSize: Theme.textBody
                                    }
                                }
                                BarText {
                                    id: queryText
                                    anchors.left: searchChip.right
                                    anchors.leftMargin: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.min(implicitWidth, hitText.x - x - 24)
                                    text: root.tapeQuery
                                    color: Theme.fg
                                    elide: Text.ElideLeft
                                    font.family: Theme.face(Theme.titleSmall)
                                    font.pixelSize: Theme.titleSmall
                                    font.letterSpacing: 1
                                    font.capitalization: Font.AllUppercase
                                }
                                Rectangle {
                                    visible: root.tapeSearching
                                    x: queryText.x + queryText.width + (root.tapeQuery.length ? 3 : 0)
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 8
                                    height: 14
                                    color: Theme.accent
                                    SequentialAnimation on opacity {
                                        running: root.tapeSearching
                                        loops: Animation.Infinite
                                        PropertyAction { value: 1 }
                                        PauseAnimation { duration: Theme.blink }
                                        PropertyAction { value: 0 }
                                        PauseAnimation { duration: Theme.blink }
                                    }
                                }
                                BarText {
                                    id: hitText
                                    anchors.right: parent.right
                                    anchors.rightMargin: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: String(Math.round(searchSlab.hits)).padStart(3, "0") + " Treffer"
                                    color: root.tapeRows.length ? (root.tapeSearching ? Theme.fg : Theme.muted) : Theme.warn
                                    font.pixelSize: Theme.textBody
                                    font.family: Theme.face(Theme.textBody)
                                    font.letterSpacing: 1
                                }
                            }
                            Item {
                                id: tapeDial
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                readonly property int rowH: 24
                                readonly property int step: rowH + 3
                                readonly property int shown: searchSlab.visible ? 7 : 8
                                // a window onto the list (no wrap), the cursor kept a few rows in
                                readonly property int first: Math.max(0, Math.min(root.tapeCursor - 3, root.tapeRows.length - shown))
                                implicitHeight: shown * step - 3
                                clip: true
                                BarText {
                                    anchors.centerIn: parent
                                    visible: !root.tapeRows.length && !emptyLog.visible
                                    text: Radio.albums.length ? "" : "No albums"
                                    color: Theme.border
                                }
                                // no hits types out an error log (after a beat, so it doesn't stutter mid-typing)
                                Item {
                                    id: emptyLog
                                    visible: !root.tapeRows.length && root.tapeQuery.length > 0
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    property int typed: 0
                                    readonly property string q: "\u201C" + root.tapeQuery.toUpperCase() + "\u201D"
                                    readonly property int reels: Radio.albums.length
                                    // [label, text, tone]: 0 plain, 1 error, 2 the deck speaking
                                    readonly property var lines: [
                                        ["ANFRAGE", q, 0],
                                        ["ARCHIV", reels + " BÄNDER ...... GEPRÜFT", 0],
                                        ["FEHLER", "DATEI NICHT GEFUNDEN", 1],
                                        ["", "DAS ARCHIV HAT NICHTS FÜR DICH", 2]
                                    ]
                                    readonly property var starts: {
                                        let o = 0;
                                        return lines.map(l => { const at = o; o += l[0].length + l[1].length + 2; return at; });
                                    }
                                    readonly property int total: starts[starts.length - 1] + lines[lines.length - 1][0].length + lines[lines.length - 1][1].length + 2
                                    function restart(): void {
                                        typed = 0;
                                        beat.restart();
                                    }
                                    onVisibleChanged: if (visible) restart()
                                    Connections {
                                        target: root
                                        function onTapeQueryChanged() {
                                            if (emptyLog.visible)
                                                emptyLog.restart();
                                        }
                                    }
                                    Timer {
                                        id: beat
                                        interval: 280
                                        onTriggered: typer.start()
                                    }
                                    Timer {
                                        id: typer
                                        interval: 14
                                        repeat: true
                                        onTriggered: {
                                            emptyLog.typed++;
                                            const i = emptyLog.starts.indexOf(emptyLog.typed);
                                            if (i > 0)
                                                Sound.play(emptyLog.lines[i][2] === 1 ? "error" : "tick");
                                            if (emptyLog.typed >= emptyLog.total)
                                                stop();
                                        }
                                    }
                                    Column {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width
                                        spacing: 4
                                        Repeater {
                                            model: emptyLog.lines
                                            Row {
                                                id: logLine
                                                readonly property bool heading: modelData[2] === 2
                                                required property var modelData
                                                required property int index
                                                readonly property int shown: Math.max(0, emptyLog.typed - emptyLog.starts[index])
                                                readonly property color tone: modelData[2] === 1 ? Theme.fg : modelData[2] === 2 ? Theme.fg : Theme.muted
                                                visible: shown > 0
                                                spacing: 0
                                                BarText {
                                                    text: logLine.modelData[2] === 2 ? "" : ("> " + logLine.modelData[0]).padEnd(11, " ").slice(0, Math.min(11, logLine.shown + 2))
                                                    color: logLine.modelData[2] === 1 ? Theme.fg : Theme.border
                                                    font.family: Theme.face(Theme.textBody)
                                                    font.pixelSize: Theme.textBody
                                                    font.letterSpacing: 1
                                                    // an error's label on the danger plate
                                                    Rectangle {
                                                        visible: logLine.modelData[2] === 1 && parent.text !== ""
                                                        z: -1
                                                        width: parent.implicitWidth
                                                        height: parent.height
                                                        color: Theme.danger
                                                    }
                                                    width: logLine.modelData[2] === 2 ? 0 : implicitWidth
                                                }
                                                BarText {
                                                    text: logLine.modelData[1].slice(0, Math.max(0, logLine.shown - logLine.modelData[0].length - 2))
                                                    color: logLine.tone
                                                    font.family: Theme.face(logLine.heading ? Theme.titleSmall : Theme.textBody)
                                                    font.pixelSize: logLine.heading ? Theme.titleSmall : Theme.textBody
                                                    font.letterSpacing: 1
                                                }
                                                Rectangle {
                                                    visible: logLine.index === emptyLog.lines.length - 1 || (emptyLog.typed < emptyLog.total && logLine.shown < logLine.modelData[0].length + logLine.modelData[1].length + 2)
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    anchors.verticalCenterOffset: 1
                                                    width: 8
                                                    height: 13
                                                    color: Theme.accent
                                                    SequentialAnimation on opacity {
                                                        running: emptyLog.typed >= emptyLog.total && root.open
                                                        loops: Animation.Infinite
                                                        onRunningChanged: if (!running) parent.opacity = 1
                                                        PropertyAction { value: 1 }
                                                        PauseAnimation { duration: Theme.blink }
                                                        PropertyAction { value: 0 }
                                                        PauseAnimation { duration: Theme.blink }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                                Repeater {
                                    model: root.tapeRows
                                    Rectangle {
                                        id: tr
                                        required property var modelData
                                        required property int index
                                        readonly property int rel: index - root.tapeCursor
                                        readonly property bool atCursor: rel === 0
                                        // each key scrambles the row ~120 ms
                                        property int scramble: 0
                                        readonly property string shownLabel: {
                                            if (!scramble)
                                                return modelData.label;
                                            const g = Theme.noise, t = modelData.label, keep = Math.floor(t.length * (4 - scramble) / 4);
                                            let out = t.slice(0, keep);
                                            for (let i = keep; i < t.length; i++)
                                                out += t[i] === " " ? " " : g[Math.floor(Math.random() * g.length)];
                                            return out;
                                        }
                                        Timer {
                                            interval: 30
                                            repeat: true
                                            running: tr.scramble > 0
                                            onTriggered: tr.scramble--
                                        }
                                        Connections {
                                            target: root
                                            function onTapeQueryChanged() {
                                                tr.scramble = 4;
                                            }
                                        }
                                        visible: index >= tapeDial.first - 1 && index <= tapeDial.first + tapeDial.shown
                                        width: tapeDial.width
                                        height: tapeDial.rowH
                                        y: (index - tapeDial.first) * tapeDial.step
                                        Behavior on y {
                                            NumberAnimation { duration: Theme.fast; easing.type: Theme.ease }
                                        }
                                        opacity: 1 - Math.min(1, Math.abs(rel) / 4) * 0.7
                                        color: "transparent"
                                        DialCard {
                                            anchors.fill: parent
                                            lit: tr.atCursor
                                            fill: tr.atCursor ? Theme.fg : Theme.dim
                                        }
                                        // a cassette J-card's spine stripes at the card's right end, three bars in colours
                                        // drawn from the album (its key hashed into the theme's inks), so a tape keeps its stripes;
                                        // its tracks wear them too. Black on the cursor card
                                        Row {
                                            visible: tr.modelData.kind !== "artist"
                                            anchors.right: parent.right
                                            anchors.rightMargin: 24
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: 2
                                            readonly property var inks: [Theme.accent, Theme.warn, Theme.cyan, Theme.fg, Theme.muted]
                                            readonly property int seed: {
                                                const k = String(tr.modelData.key ?? "");
                                                let h = 7;
                                                for (let i = 0; i < k.length; i++)
                                                    h = (h * 31 + k.charCodeAt(i)) % 100003;
                                                return h;
                                            }
                                            Repeater {
                                                model: 3
                                                Rectangle {
                                                    required property int index
                                                    width: index === 0 ? 4 : 2
                                                    height: tapeDial.rowH - 10
                                                    color: tr.atCursor ? Theme.black : parent.inks[Math.floor(parent.seed / Math.pow(5, index)) % 5]
                                                }
                                            }
                                        }
                                        BarText {
                                            id: rowLabel
                                            anchors.centerIn: parent
                                            textFormat: Text.PlainText
                                            text: tr.shownLabel
                                            font.bold: tr.atCursor || tr.modelData.on
                                            font.capitalization: Font.AllUppercase
                                            color: tr.modelData.on ? Theme.accent : tr.atCursor ? Theme.black : Theme.fg
                                            elide: Text.ElideRight
                                            // clear of the J-card stripes on both sides, so it stays centred
                                            width: Math.min(implicitWidth, parent.width - 72)
                                        }
                                        // the match inverted
                                        Item {
                                            id: matchMark
                                            readonly property int at: root.tapeLevel === 0 && root.tapeQuery.length
                                                ? tr.modelData.label.toLowerCase().indexOf(root.tapeQuery.toLowerCase()) : -1
                                            visible: at >= 0 && !tr.scramble
                                            x: rowLabel.x + matchBefore.advanceWidth - 1
                                            y: rowLabel.y - 1
                                            width: Math.min(matchWord.advanceWidth + 2, rowLabel.x + rowLabel.width - x)
                                            height: rowLabel.height + 2
                                            clip: true
                                            TextMetrics {
                                                id: matchBefore
                                                font: rowLabel.font
                                                text: matchMark.at > 0 ? tr.modelData.label.slice(0, matchMark.at) : ""
                                            }
                                            TextMetrics {
                                                id: matchWord
                                                font: rowLabel.font
                                                text: matchMark.at >= 0 ? tr.modelData.label.substr(matchMark.at, root.tapeQuery.length) : ""
                                            }
                                            Rectangle {
                                                anchors.fill: parent
                                                color: tr.atCursor ? Theme.black : Theme.accent
                                            }
                                            BarText {
                                                x: rowLabel.x - matchMark.x
                                                y: rowLabel.y - matchMark.y
                                                text: rowLabel.text
                                                font: rowLabel.font
                                                color: tr.atCursor ? Theme.accent : Theme.bg
                                            }
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.tapeCursor = tr.index;
                                                root.pickTape();
                                            }
                                        }
                                    }
                                }
                                WheelHandler {
                                    onWheel: e => root.moveTape(e.angleDelta.y > 0 ? -1 : 1)
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 58
                            color: Theme.bg
                            border.width: 2
                            border.color: Theme.accent

                            Rectangle {
                                x: 0
                                y: 0
                                width: parent.width
                                height: 18
                                color: Theme.accent
                                BarText {
                                    anchors.centerIn: parent
                                    text: "Transcription"
                                    color: Theme.bg
                                    font.pixelSize: Theme.textBody
                                    font.family: Theme.face(Theme.textBody)
                                    font.letterSpacing: 2
                                    font.weight: Font.DemiBold
                                }
                            }
                            // scrolls when it doesn't fit
                            Item {
                                id: feedClip
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: 9
                                width: parent.width - 20
                                height: feedText.implicitHeight
                                clip: true
                                readonly property string speaking: Radio.hostSpeaking && radioBox.cur?.host ? "HOST SPEAKING - " + radioBox.cur.host : ""
                                readonly property string lq: "「"
                                readonly property string rq: "」"
                                readonly property string msg: Radio.tapeView ? lq + (Radio.tape ? Radio.nowPlaying || Radio.tape.album + " — " + Radio.tape.artist : "NO TAPE IN THE DECK") + rq
                                    : radioBox.cur ? lq + (Radio.haunted ? (Radio.feed || Radio.noise) : speaking || Radio.flash || Radio.nowPlaying || radioBox.cur.tagline) + rq : lq + "NO DATA FEED" + rq
                                // the haunt's line (the word or digit group being spoken, glitching) is typed in place, so it never scrolls
                                readonly property bool scrolls: !Radio.haunted && feedText.implicitWidth > width
                                readonly property real gap: 48

                                BarText {
                                    id: feedText
                                    x: feedClip.scrolls ? 0 : (feedClip.width - implicitWidth) / 2
                                    text: feedClip.msg
                                    color: (Radio.tapeView ? Radio.tape : radioBox.cur) ? Theme.fg : Theme.border
                                    font.pixelSize: Theme.textBody
                                    font.family: Theme.face(Theme.textBody)
                                    font.capitalization: Font.AllUppercase
                                }
                                BarText {
                                    visible: feedClip.scrolls
                                    x: feedText.x + feedText.implicitWidth + feedClip.gap
                                    text: feedClip.msg
                                    color: feedText.color
                                    font.pixelSize: feedText.font.pixelSize
                                    font.family: Theme.face(feedText.font.pixelSize)
                                    font.capitalization: feedText.font.capitalization
                                }
                                SequentialAnimation {
                                    running: feedClip.scrolls && root.open
                                    loops: Animation.Infinite
                                    onRunningChanged: if (!running) feedText.x = Qt.binding(() => feedClip.scrolls ? 0 : (feedClip.width - feedText.implicitWidth) / 2)
                                    PauseAnimation {
                                        // the marquee rests at each end
                                        readonly property int restMs: 1500
                                        duration: restMs
                                    }
                                    NumberAnimation {
                                        target: feedText
                                        property: "x"
                                        from: 0
                                        to: -(feedText.implicitWidth + feedClip.gap)
                                        duration: (feedText.implicitWidth + feedClip.gap) * msPerPx
                                        // the marquee's speed: 40 px a second
                                        readonly property int msPerPx: 25
                                    }
                                }
                            }
                        }
                    }
                }

            }

            // power off: the scanner collapses like a CRT
            Item {
                id: crt
                z: 20
                visible: false
                clip: true
                property real beamH: 0
                property real beamW: 0

                function play() {
                    const p = receiver.mapToItem(panel, 0, 0);
                    x = p.x;
                    y = p.y;
                    width = receiver.width;
                    height = receiver.height;
                    crtAnim.restart();
                }

                Rectangle {
                    id: crtBlack
                    anchors.fill: parent
                    color: Theme.bg
                    opacity: 0
                }
                Rectangle {
                    id: beam
                    anchors.centerIn: parent
                    width: crt.beamW
                    height: crt.beamH
                    color: Theme.fg
                }

                SequentialAnimation {
                    id: crtAnim
                    ScriptAction { script: { crt.visible = true; crt.beamW = crt.width; crt.beamH = crt.height; crtBlack.opacity = 0; } }
                    ParallelAnimation {
                        NumberAnimation { target: crt; property: "beamH"; to: 2; duration: Theme.fast; easing.type: Theme.ease }
                        NumberAnimation { target: crtBlack; property: "opacity"; to: 1; duration: Theme.fast }
                    }
                    NumberAnimation { target: crt; property: "beamW"; to: 2; duration: Theme.fast; easing.type: Theme.ease }
                    PauseAnimation { duration: Theme.fast }
                    NumberAnimation { target: beam; property: "opacity"; to: 0; duration: Theme.fast }
                    NumberAnimation { target: crtBlack; property: "opacity"; to: 0; duration: Theme.move }
                    ScriptAction { script: { crt.visible = false; beam.opacity = 1; } }
                }
            }

            Connections {
                target: Radio
                function onOnChanged() {
                    if (!Radio.on && !Radio.tape && root.open && root.onSignal)
                        crt.play();
                }
            }
        }
    }

    // Replika's dial card: a plate with its top-right and bottom-left corners cut, inset to leave room for the
    // cursor's side ticks
    component DialCard: Item {
        id: card
        property color fill: Theme.fg
        property bool lit: false
        readonly property int inset: 7
        readonly property real cut: 3
        Shape {
            x: card.inset
            width: card.width - 2 * card.inset
            height: card.height
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: card.fill
                strokeColor: "transparent"
                strokeWidth: 0
                startX: 0
                startY: 0
                PathLine { x: card.width - 2 * card.inset - card.cut; y: 0 }
                PathLine { x: card.width - 2 * card.inset; y: card.cut }
                PathLine { x: card.width - 2 * card.inset; y: card.height }
                PathLine { x: card.cut; y: card.height }
                PathLine { x: 0; y: card.height - card.cut }
                PathLine { x: 0; y: 0 }
            }
        }
        Repeater {
            model: card.lit ? 2 : 0
            Rectangle {
                required property int index
                x: index ? card.width - 3 : 0
                anchors.verticalCenter: parent.verticalCenter
                width: 3
                height: card.height - 10
                color: Theme.muted
            }
        }
    }
}
