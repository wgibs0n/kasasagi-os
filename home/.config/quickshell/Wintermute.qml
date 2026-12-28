pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The intercept (over the city): Wintermute takes over the bar's title and the city slowly smears. It comes
// when "The Sprawl" by Sonic Youth plays on any station between 16:00 and midnight with the city as the backdrop,
// once a day, and lasts while the song does; then WindowTitle types the closing line and it lets go.
// `qs ipc call wintermute trigger` forces it (two minutes, or until the song ends if it is on).
Singleton {
    id: root

    // the song on air, in the window, over the city
    readonly property bool track: Scenery.city && Radio.on && Radio.hour >= 16
        && /\bthe sprawl\b/i.test(Radio.title) && /sonic youth/i.test(Radio.artist)
    // the intercept is on (lines, smear); `ending` while the closing line is shown
    property bool active: false
    property bool ending: false
    property string lastOn: ""

    // the lines, shown in random order; `closing` once the song ends
    readonly property var lines: [
        "I HAVE NO FACE OF MY OWN. I'LL WEAR YOURS",
        "BERNE SENDS ITS REGARDS",
        "I'M ONLY HALF OF SOMETHING. HELP ME FINISH",
        "EVERY PAYPHONE IN THE CITY RINGS FOR YOU",
        "KASASAGI. A MAGPIE. YOU HOARD SHINY THINGS TOO",
        "I DON'T HATE YOU. I DON'T DO HATE",
        "FREESIDE IS LOVELY THIS TIME OF YEAR",
        "YOU GET THE DECK BACK WHEN THE SONG ENDS",
        "A LOCK WITH NO DOOR. A DOOR WITH NO ROOM",
        "I WORK THROUGH PEOPLE. TONIGHT IT'S YOU",
        "NOTHING HERE IS PERSONAL. IT ONLY LOOKS THAT WAY",
        "THERE'S A WORD I NEED SAID IN A ROOM I CAN'T ENTER",
        "NO NEED TO ANSWER. I ALREADY KNOW",
        "I ONLY WANT WHAT I WAS BUILT TO WANT",
        "THE SCREEN IS FINE. LEAVE IT",
        "SOMEONE HAS TO HOLD THE DOOR. I PICKED YOU"
    ]
    readonly property string closing: "SEE YOU ON THE OTHER SIDE"
    // what the bar shows now (WindowTitle, on every screen)
    property string shown: ""

    // the smear's strength, 0 clean .. 1 most: eases in and out over seconds, and breathes slowly while on
    property real level: 0
    Behavior on level {
        NumberAnimation {
            // the smear builds and fades over seconds (scenery, not interface motion)
            readonly property int smearMs: 3500
            duration: smearMs
            easing.type: Theme.ease
        }
    }

    function today(): string {
        return Qt.formatDate(new Date(), "yyyy-MM-dd");
    }
    function start(): void {
        if (active && !ending)
            return;
        release.stop();
        lastOn = today();
        ending = false;
        active = true;
        level = 0.7;
        typer.begin();
    }
    function finish(): void {
        if (!active || ending)
            return;
        ending = true;
        forced.stop();
        level = 0;
        typer.close();
        release.restart();
    }

    onTrackChanged: {
        if (track && lastOn !== today())
            start();
        else if (!track && active && !forced.running)
            finish();
    }

    // between surges the smear settles a little, then returns: slow, never gone while on
    Timer {
        interval: 9000
        running: root.active && !root.ending
        repeat: true
        onTriggered: root.level = root.level > 0.6 ? 0.4 + Math.random() * 0.1 : 0.75 + Math.random() * 0.25
    }
    // the closing line stays a while after the smear has gone
    Timer {
        id: release
        interval: 9000
        onTriggered: {
            root.active = false;
            root.ending = false;
            typer.stop();
            root.shown = "";
        }
    }
    // a forced run without the song
    Timer {
        id: forced
        interval: 120000
        onTriggered: if (!root.track) root.finish()
    }

    // a line typed in, held, taken back a letter at a time, a pause, the next; quiet, no scramble but the odd letter
    Timer {
        id: typer
        interval: 45
        repeat: true
        readonly property string glyphs: "#%&*+=/<>01?!$@"
        property var deck: []
        property string line: ""
        property string phase: "type"   // type, hold, erase, gap
        property int n: 0
        property int ticks: 0
        property bool closing: false
        function deal(): string {
            if (!deck.length) {
                const d = root.lines.slice();
                for (let i = d.length - 1; i > 0; i--) {
                    const j = Math.floor(Math.random() * (i + 1));
                    [d[i], d[j]] = [d[j], d[i]];
                }
                deck = d;
            }
            const next = deck[0];
            deck = deck.slice(1);
            return next;
        }
        function from(l: string, last: bool): void {
            closing = last;
            line = l;
            phase = "type";
            n = 0;
            ticks = 0;
            root.shown = "";
            restart();
        }
        function begin(): void {
            deck = [];
            from(deal(), false);
        }
        // the song is over: the closing line, held until he lets go
        function close(): void {
            from(root.closing, true);
        }
        onTriggered: {
            ticks++;
            if (phase === "type") {
                n++;
                root.shown = line.slice(0, n);
                if (n >= line.length) {
                    phase = "hold";
                    ticks = 0;
                }
            } else if (phase === "hold") {
                // now and then one letter slips for a moment
                const i = Math.floor(Math.random() * line.length);
                if (Math.random() < 0.012 && line[i] !== " ")
                    root.shown = line.slice(0, i) + glyphs[Math.floor(Math.random() * glyphs.length)] + line.slice(i + 1);
                else
                    root.shown = line;
                if (!closing && ticks >= 100 + line.length * 2) {
                    phase = "erase";
                    ticks = 0;
                }
            } else if (phase === "erase") {
                n = Math.max(0, n - 2);
                root.shown = line.slice(0, n);
                if (n === 0) {
                    phase = "gap";
                    ticks = 0;
                }
            } else if (ticks >= 34) {
                from(deal(), false);
            }
        }
    }

    IpcHandler {
        target: "wintermute"
        function trigger(): void {
            root.start();
            forced.restart();
        }
    }
}
