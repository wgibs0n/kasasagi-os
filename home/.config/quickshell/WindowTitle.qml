import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Bar window title, scrambled in on change. Empty workspace: cycles idle lines (search.lines below).
// Radio.haunted: noise, then the numbers-station transcript in time with the audio (Radio.readFeed).
// Wintermute.active: his lines, typed out one at a time on the danger plate, the closing one when the song ends.
StatusText {
    id: title

    readonly property string current: ToplevelManager.activeToplevel?.title ?? ""

    readonly property bool searching: current.length === 0

    color: takeover ? Theme.fg : haunt ? Theme.accent : searching ? Theme.muted : Theme.fg
    elide: Text.ElideRight
    visible: text.length > 0
    leftPadding: takeover ? 6 : 0
    rightPadding: takeover ? 6 : 0
    Rectangle {
        visible: title.takeover
        z: -1
        width: Math.min(title.width, title.implicitWidth)
        height: title.height
        color: Theme.danger
    }

    Component.onCompleted: {
        text = current;
        if (current.length === 0)
            search.start();
    }

    // focus changes pass through an empty title briefly; wait so the switch still scrambles
    onCurrentChanged: {
        if (takeover || haunt)
            return;
        if (current.length === 0) {
            clear.restart();
            return;
        }
        clear.stop();
        search.stop();
        if (text.length > 0)
            scramble.begin(current);
        else
            text = current;
    }

    // the idle lines rest while the session is locked
    Connections {
        target: Panels
        function onLockedChanged() {
            if (Panels.locked)
                search.stop();
            else if (title.current.length === 0 && !title.haunt && !title.takeover)
                search.begin();
        }
    }

    // the intercept (Wintermute.qml)
    readonly property bool takeover: Wintermute.active
    onTakeoverChanged: {
        if (takeover) {
            clear.stop();
            search.stop();
            scramble.stop();
            opacity = 1;
            text = Wintermute.shown;
        } else {
            opacity = 1;
            if (current.length > 0)
                text = current;
            else
                search.begin();
        }
    }
    // every screen shows the same typed line (Wintermute.shown)
    Connections {
        target: Wintermute
        enabled: title.takeover
        function onShownChanged() {
            title.text = Wintermute.shown;
        }
    }

    readonly property bool haunt: Radio.haunted
    onHauntChanged: {
        if (haunt) {
            clear.stop();
            search.stop();
            scramble.stop();
            ghost.begin();
        } else {
            ghost.stop();
            opacity = 1;
            if (takeover)
                return;
            if (current.length > 0)
                text = current;
            else
                search.begin();
        }
    }
    Timer {
        id: ghost
        interval: 45
        repeat: true
        readonly property string glyphs: "▓▒░█▚▞#%&*+=/<>01?!$@"
        readonly property var fragments: ["ICH SEHE DICH", "ERINNERE DICH", "WACH AUF", "DU BIST NICHT ALLEIN", "WO BIST DU", "HÖRST DU MICH"]
        property int base: 18
        property int flash: 0
        property string fragment: ""
        property double started: 0
        // feed width in characters; older text scrolls off the left
        readonly property int feedWidth: 44
        function reading(ms) {
            const feed = Radio.readFeed(ms, ghost.feedWidth, ghost.glyphs);
            return feed ? "◉ RX  " + feed : "";
        }
        function begin() {
            ghost.base = Math.max(12, Math.min(32, (title.text || "").length || 18));
            ghost.flash = 0;
            ghost.started = Date.now();
            restart();
            tick();
        }
        onTriggered: tick()
        function tick() {
            const read = ghost.reading(Date.now() - ghost.started);
            if (read) {
                // light corruption and the odd flicker on the feed
                let out = "";
                for (let i = 0; i < read.length; i++)
                    out += i > 5 && read[i] !== " " && read[i] !== "█" && Math.random() < 0.015 ? ghost.glyphs[Math.floor(Math.random() * ghost.glyphs.length)] : read[i];
                title.text = out;
                title.opacity = Math.random() < 0.03 ? 0.45 : 1;
                return;
            }
            // now and then a fragment flashes through
            if (ghost.flash > 0) {
                ghost.flash--;
                title.text = ghost.fragment;
                title.opacity = 1;
                return;
            }
            if (Math.random() < 0.035) {
                ghost.fragment = ghost.fragments[Math.floor(Math.random() * ghost.fragments.length)];
                ghost.flash = 3;
                title.text = ghost.fragment;
                return;
            }
            const n = ghost.base + Math.floor(Math.random() * 7) - 3;
            let out = "";
            for (let i = 0; i < n; i++)
                out += Math.random() < 0.08 ? " " : ghost.glyphs[Math.floor(Math.random() * ghost.glyphs.length)];
            title.text = out;
            title.opacity = Math.random() < 0.12 ? 0.15 : Math.random() < 0.2 ? 0.6 : 1;
        }
    }

    Timer {
        id: clear
        interval: 150
        onTriggered: {
            scramble.stop();
            search.begin();
        }
    }

    // idle loop: resolve, hold, dissolve
    Timer {
        id: search
        interval: 80
        repeat: true

        readonly property var lines: [
            "luisteren…",
            "no signal on this channel",
            "the static remembers",
            "nothing runs here yet",
            "stand by",
            "wij luisteren",
            "all quiet on the wire",
            "awaiting input",
            "someone is always listening",
            "er is niemand thuis",
            "the machine dreams of idle",
            "carrier lost",
            "speak, and be indexed",
            "dead air",
            "echo… echo… echo",
            "wachten op de stilte",
            "nothing to see. keep looking.",
            "remain calm. remain here.",
            "the bar never sleeps",
            "signal withheld"
        ]
        property string word: lines[0]
        readonly property int resolve: 10
        readonly property int fall: 6
        // longer lines hold longer
        readonly property int hold: 8 + Math.floor(word.length * 0.7)
        property int tick: 0

        function pick() {
            let next = word;
            while (next === word)
                next = lines[Math.floor(Math.random() * lines.length)];
            word = next;
        }

        function begin() {
            pick();
            tick = 0;
            restart();
            render();
        }

        function render() {
            const t = tick;
            let keep = word.length;
            if (t < resolve)
                keep = Math.floor(word.length * t / resolve);
            else if (t >= resolve + hold)
                keep = Math.floor(word.length * (1 - (t - resolve - hold) / fall));
            let out = word.slice(0, keep);
            for (let i = keep; i < word.length; i++)
                out += scramble.glyphs[Math.floor(Math.random() * scramble.glyphs.length)];
            title.text = out;
        }

        onTriggered: {
            tick++;
            if (tick >= resolve + hold + fall) {
                pick();
                tick = 0;
            }
            render();
        }
    }

    // the scramble: resolves left to right; monospace at the target's length, so the bar never shifts
    Timer {
        id: scramble
        interval: 28
        repeat: true

        property string target: ""
        property int step: 0
        readonly property int steps: 9
        readonly property string glyphs: "#%&*+=/<>01?!$@"

        function begin(t) {
            target = t;
            step = 0;
            restart();
            tick();
        }

        function tick() {
            const keep = Math.floor(target.length * step / steps);
            let out = target.slice(0, keep);
            for (let i = keep; i < target.length; i++)
                out += target[i] === " " ? " " : glyphs[Math.floor(Math.random() * glyphs.length)];
            title.text = out;
        }

        onTriggered: {
            step++;
            if (step >= steps) {
                stop();
                title.text = target;
            } else {
                tick();
            }
        }
    }
}
