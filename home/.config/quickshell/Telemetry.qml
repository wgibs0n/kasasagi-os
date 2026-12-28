import QtQuick
import QtQuick.Layouts
import Quickshell

// The monitoring window's content (opened from Status.qml): an instrument rack of CPU / MEM, temperature,
// network, SSH and the privacy watch (armed in paranoid mode). Data from Sys, Ssh, Privacy.
// Colours: cyan primary, white secondary, yellow thresholds, red alarms.
Item {
    id: win
    readonly property int pad: 16
    readonly property int w: 400
    implicitWidth: w + 2 * pad
    implicitHeight: content.implicitHeight + 2 * pad

    function uptime(s) {
        const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60);
        return (d > 0 ? d + "D " : "") + String(h).padStart(2, "0") + "H " + String(m).padStart(2, "0") + "M";
    }
    function age(s) {
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60);
        return h > 0 ? h + "h" + String(m).padStart(2, "0") : m + "m" + String(s % 60).padStart(2, "0");
    }

    // Privacy.shardName is never cleared: the tile lights for a minute after a new USB device
    property bool usbRecent: false
    Connections {
        target: Privacy
        function onShardNameChanged() {
            win.usbRecent = Privacy.shardName !== "";
            usbFade.restart();
        }
    }
    Timer {
        id: usbFade
        interval: 60000
        onTriggered: win.usbRecent = false
    }

    readonly property real netPeak: Math.max(262144, ...Sys.downHistory, ...Sys.upHistory)

    ColumnLayout {
        id: content
        x: win.pad
        y: win.pad
        width: win.w
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            BarText {
                Layout.fillWidth: true
                text: Sys.host
                color: Theme.fg
                font.pixelSize: Theme.textBody
                font.family: Theme.face(Theme.textBody)
                font.letterSpacing: 1
            }
            BarText {
                text: Sys.uptime > 0 ? "Up " + win.uptime(Sys.uptime) : ""
                color: Theme.muted
                font.pixelSize: Theme.textBody
                font.family: Theme.face(Theme.textBody)
                font.letterSpacing: 1
            }
        }

        // ---------------------------------------------------------- CPU / MEM
        PanelHeading {
            Layout.topMargin: 6
            text: "CPU / Memory"
        }
        Legend {
            items: [[Theme.cyan, "CPU", Math.round(Sys.cpu * 100) + "%"], [Theme.fg, "MEM", Math.round(Sys.mem * 100) + "%"]]
            note: "48 S"
        }
        Recorder {
            Layout.fillWidth: true
            Layout.preferredHeight: 96
            series: [Sys.cpuHistory, Sys.memHistory]
            pens: [Theme.cyan, Theme.fg]
            limit: 0.8
        }

        // ---------------------------------------------------------- temperature
        PanelHeading {
            visible: Sys.temp > 0
            Layout.topMargin: 10
            text: "Temperature"
        }
        Legend {
            visible: Sys.temp > 0
            items: [[Sys.critical ? Theme.danger : Sys.hot ? Theme.warn : Theme.cyan, "CPU", Math.round(Sys.temp) + "°C"]]
            note: "WARN 60 · CRIT 80"
        }
        // 30-100 °C: orange from 60, red from 80
        ThermoScale {
            visible: Sys.temp > 0
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            value: Sys.temp
        }

        // ---------------------------------------------------------- network
        PanelHeading {
            Layout.topMargin: 10
            text: "Network"
        }
        Legend {
            items: [[Theme.cyan, "DOWN", Sys.rate(Sys.down)], [Theme.fg, "UP", Sys.rate(Sys.up)]]
            note: "SCALE " + Sys.rate(win.netPeak)
        }
        Recorder {
            Layout.fillWidth: true
            Layout.preferredHeight: 76
            series: [Sys.downHistory.map(v => v / win.netPeak), Sys.upHistory.map(v => v / win.netPeak)]
            pens: [Theme.cyan, Theme.fg]
        }

        // ---------------------------------------------------------- SSH
        PanelHeading {
            Layout.topMargin: 10
            text: "SSH"
        }
        Row {
            Layout.fillWidth: true
            spacing: 6
            readonly property real tw: (win.w - 2 * spacing) / 3
            // watched only in paranoid mode (Ssh.qml)
            Tile { width: parent.tw; label: "IN"; alarm: Ssh.incoming.length > 0; count: Ssh.incoming.length; blink: true; armed: Paranoid.on }
            // your own outgoing session: info, not an alarm
            Tile { width: parent.tw; label: "OUT"; active: Ssh.outgoing.length > 0; count: Ssh.outgoing.length; armed: Paranoid.on }
            Tile { width: parent.tw; label: "AUTH FAIL"; alarm: Ssh.failed > 0; count: Ssh.failed; armed: Paranoid.on }
        }
        Repeater {
            model: Ssh.incoming
            LogLine {
                required property var modelData
                tag: "IN"
                hot: true
                text: (modelData.user ? modelData.user + "@" : "") + modelData.ip
                when: modelData.since
            }
        }
        Repeater {
            model: Ssh.outgoing
            LogLine {
                required property var modelData
                tag: "OUT"
                text: modelData.target
                when: win.age(modelData.age)
            }
        }
        Repeater {
            model: Ssh.past
            LogLine {
                required property var modelData
                tag: "LAST"
                dim: true
                text: modelData.ip
                when: modelData.when.replace(/^\w{3} /, "") + " · " + modelData.took
            }
        }

        // ---------------------------------------------------------- the privacy watch (paranoid mode)
        PanelHeading {
            Layout.topMargin: 10
            text: "ICE"
            tag: Paranoid.on ? "Armed" : "Off"
            tagOn: Paranoid.on
            onTagClicked: {
                Paranoid.on = !Paranoid.on;
            }
        }
        Row {
            Layout.fillWidth: true
            spacing: 6
            readonly property real tw: (win.w - 3 * spacing) / 4
            Tile { width: parent.tw; label: "MIC"; alarm: Privacy.mic; armed: Paranoid.on; warning: true }
            Tile { width: parent.tw; label: "CAM"; alarm: Privacy.cam; armed: Paranoid.on; warning: true }
            Tile { width: parent.tw; label: "USB"; alarm: win.usbRecent; armed: Paranoid.on; warning: true }
            Tile { width: parent.tw; label: "NET"; armed: Paranoid.on; warning: true }
        }
    }

    component Legend: RowLayout {
        id: lg
        property var items: []
        property string note: ""
        Layout.fillWidth: true
        spacing: 16
        Repeater {
            model: lg.items
            Row {
                required property var modelData
                spacing: 6
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 8
                    height: 8
                    color: modelData[0]
                }
                BarText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData[1]
                    color: Theme.muted
                    font.pixelSize: Theme.textBody
                    font.family: Theme.face(Theme.textBody)
                    font.letterSpacing: 1
                }
                BarText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData[2]
                    color: Theme.fg
                    font.family: Theme.face(Theme.textBody)
                    font.pixelSize: Theme.textBody
                }
            }
        }
        Item {
            Layout.fillWidth: true
        }
        BarText {
            text: lg.note
            color: Theme.border
            font.pixelSize: Theme.textMicro
            font.family: Theme.face(Theme.textMicro)
            font.letterSpacing: 1
        }
    }

    // chart recorder: series 0..1, oldest first; optional dashed limit line
    component Recorder: Item {
        id: rec
        property var series: []
        property var pens: []
        property real limit: -1
        readonly property real plotW: width - 9

        Canvas {
            id: paper
            width: rec.plotW
            height: rec.height
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Connections {
                target: rec
                function onSeriesChanged() { paper.requestPaint(); }
            }
            onPaint: {
                const ctx = getContext("2d");
                const w = width, h = height;
                ctx.reset();
                ctx.fillStyle = String(Theme.well);
                ctx.fillRect(0, 0, w, h);
                ctx.lineWidth = 1;
                for (let i = 0, x = 0.5; x < w; x += 10, i++) {
                    ctx.strokeStyle = i % 5 === 0 ? "rgba(255,255,255,0.12)" : "rgba(255,255,255,0.045)";
                    ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, h); ctx.stroke();
                }
                for (let i = 0, y = h - 0.5; y > 0; y -= 10, i++) {
                    ctx.strokeStyle = i % 5 === 0 ? "rgba(255,255,255,0.12)" : "rgba(255,255,255,0.045)";
                    ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(w, y); ctx.stroke();
                }
                if (rec.limit > 0) {
                    const ly = Math.round(h - 2 - rec.limit * (h - 4)) + 0.5;
                    ctx.strokeStyle = String(Theme.warn);
                    ctx.globalAlpha = 0.55;
                    for (let x = 0; x < w; x += 8) {
                        ctx.beginPath(); ctx.moveTo(x, ly); ctx.lineTo(Math.min(w, x + 4), ly); ctx.stroke();
                    }
                    ctx.globalAlpha = 1;
                }
                // back to front so the primary pen is on top
                for (let s = rec.series.length - 1; s >= 0; s--) {
                    const pts = rec.series[s] ?? [];
                    if (pts.length < 2)
                        continue;
                    ctx.strokeStyle = String(rec.pens[s] ?? Theme.fg);
                    ctx.lineWidth = s === 0 ? 2 : 1.25;
                    ctx.beginPath();
                    for (let i = 0; i < pts.length; i++) {
                        const x = i / (pts.length - 1) * (w - 2) + 1;
                        const y = h - 2 - Math.max(0, Math.min(1, pts[i])) * (h - 4);
                        if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
                    }
                    ctx.stroke();
                }
            }
        }
        Rectangle {
            anchors.fill: paper
            color: "transparent"
            border.width: 1
            border.color: Theme.border
        }
        Repeater {
            model: rec.series.length
            Canvas {
                required property int index
                readonly property var pts: rec.series[index] ?? []
                readonly property real v: Math.max(0, Math.min(1, pts[pts.length - 1] ?? 0))
                x: rec.plotW + 2
                y: Math.round(rec.height - 2 - v * (rec.height - 4)) - 5
                width: 7
                height: 10
                Behavior on y {
                    NumberAnimation { duration: Theme.settle; easing.type: Theme.ease }
                }
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    ctx.fillStyle = String(rec.pens[index] ?? Theme.fg);
                    ctx.beginPath(); ctx.moveTo(0, 5); ctx.lineTo(7, 0); ctx.lineTo(7, 10); ctx.closePath(); ctx.fill();
                }
            }
        }
    }

    component ThermoScale: Item {
        id: th
        property real value: 0
        readonly property real lo: 30
        readonly property real hi: 100
        function xOf(t) {
            return Math.round((Math.max(lo, Math.min(hi, t)) - lo) / (hi - lo) * (width - 1));
        }

        Rectangle {
            y: 15
            width: th.width
            height: 1
            color: Theme.border
        }
        Rectangle {
            x: th.xOf(60)
            y: 14
            width: th.xOf(80) - x
            height: 3
            color: Theme.warn
        }
        Rectangle {
            x: th.xOf(80)
            y: 14
            width: th.width - x
            height: 3
            color: Theme.danger
        }
        Repeater {
            model: 15
            Item {
                required property int index
                readonly property real t: th.lo + index * 5
                x: th.xOf(t)
                Rectangle {
                    y: index % 2 === 0 ? 6 : 9
                    width: 1
                    height: index % 2 === 0 ? 10 : 7
                    color: index % 2 === 0 ? Theme.muted : Theme.border
                }
                BarText {
                    visible: index % 2 === 0
                    x: index === 0 ? 0 : index === 14 ? -width : -width / 2
                    y: 19
                    text: parent.t
                    color: Theme.border
                    font.pixelSize: Theme.textMicro
                    font.family: Theme.face(Theme.textMicro)
                }
            }
        }
        Rectangle {
            x: th.xOf(th.value) - 1
            y: 2
            width: 3
            height: 16
            color: th.value >= 80 ? Theme.danger : th.value >= 60 ? Theme.warn : Theme.cyan
            Behavior on x {
                NumberAnimation { duration: Theme.settle; easing.type: Theme.ease }
            }
        }
    }

    // annunciator tile: quiet dark, armed white outline, active cyan, alarm filled (yellow privacy, red SSH)
    component Tile: Rectangle {
        id: tile
        property string label: ""
        property bool alarm: false
        property bool armed: false
        property bool active: false
        property bool warning: false
        property bool blink: false
        property int count: 0

        height: 34
        color: alarm ? (warning ? Theme.warn : Theme.danger) : Theme.dim
        border.width: 1
        border.color: alarm ? color : active ? Theme.cyan : armed ? Theme.fg : Theme.dim

        BarText {
            anchors.centerIn: parent
            text: tile.label + ((tile.alarm || tile.active) && tile.count > 1 ? " ×" + tile.count : "")
            color: tile.alarm ? (tile.warning ? Theme.bg : Theme.fg) : tile.active || tile.armed ? Theme.fg : Theme.muted
            font.pixelSize: Theme.textBody
            font.family: Theme.face(Theme.textBody)
            font.letterSpacing: 1
        }
        Pulse on opacity {
            running: tile.alarm && tile.blink
            onRunningChanged: if (!running) tile.opacity = 1
            alarm: true
        }
    }

    component LogLine: RowLayout {
        property string tag: ""
        property string text: ""
        property string when: ""
        property bool hot: false
        property bool dim: false
        Layout.fillWidth: true
        spacing: 10
        BarText {
            Layout.preferredWidth: 34
            text: parent.tag
            color: parent.hot ? Theme.accent : parent.dim ? Theme.border : Theme.cyan
            font.pixelSize: Theme.textBody
            font.family: Theme.face(Theme.textBody)
            font.letterSpacing: 1
        }
        BarText {
            Layout.fillWidth: true
            text: parent.text
            color: parent.dim ? Theme.muted : Theme.fg
            font.family: Theme.face(Theme.textBody)
            font.capitalization: Font.MixedCase
            font.pixelSize: Theme.textBody
            elide: Text.ElideRight
        }
        BarText {
            text: parent.when
            color: Theme.border
            font.family: Theme.face(Theme.textBody)
            font.pixelSize: Theme.textBody
        }
    }
}
