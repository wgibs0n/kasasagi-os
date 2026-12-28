import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.UPower

// Battery panel: health as an ECG box (capacity health: NOMINAL / DEGRADED / CRITICAL, coloured by charge),
// the power profile as a rotary knob, LUCID / DEEP DIVE as breakers, DisplayControls at the bottom.
// No battery: the same box tracks CPU load and temperature.
Item {
    id: root
    // the bar item it opens under (the indicator passes itself: built by LazyPanel, its parent is a Loader)
    property Item anchor: parent
    property bool open: false
    property var screen: null

    readonly property var dev: UPower.displayDevice
    readonly property real pct: dev ? (dev.percentage <= 1 ? dev.percentage * 100 : dev.percentage) : 0
    readonly property bool charging: dev?.state === UPowerDeviceState.Charging
    readonly property bool full: dev?.state === UPowerDeviceState.FullyCharged

    readonly property var modes: [
        { profile: PowerProfile.PowerSaver, kanji: "節", label: "LOW" },
        { profile: PowerProfile.Balanced, kanji: "均", label: "STD" },
        { profile: PowerProfile.Performance, kanji: "全", label: "MAX" }
    ]
    readonly property int modeIndex: PowerProfiles.profile === PowerProfile.PowerSaver ? 0
        : PowerProfiles.profile === PowerProfile.Performance ? 2 : 1

    // from capacity health, not charge
    readonly property string status: health <= 0 ? "NOMINAL" : health < 60 ? "CRITICAL" : health < 80 ? "DEGRADED" : "NOMINAL"
    readonly property bool low: pct < 30
    readonly property color statusColor: pct > 70 ? Theme.cyan : pct >= 30 ? Theme.warn : Theme.danger
    readonly property var battery: UPower.devices.values.find(d => d.isLaptopBattery) ?? null
    readonly property real health: battery?.healthSupported ? battery.healthPercentage : 0

    // H / L, not past the ends
    function stepMode(d) {
        const max = PowerProfiles.hasPerformanceProfile ? 3 : 2;
        const i = Math.max(0, Math.min(max - 1, modeIndex + d));
        if (i === modeIndex)
            return;
        Sound.play("knob");
        PowerProfiles.profile = modes[i].profile;
    }

    function duration(seconds) {
        if (!seconds || seconds <= 0)
            return "";
        // round first, so 2 h 59.6 min reads 3 h 0 min
        const total = Math.round(seconds / 60);
        const h = Math.floor(total / 60);
        const m = total % 60;
        return h > 0 ? h + " h " + m + " min" : m + " min";
    }

    // short form for the uptime
    function grid(seconds) {
        const m = Math.floor((seconds || 0) / 60), h = Math.floor(m / 60), d = Math.floor(h / 24);
        return d ? d + "D " + h % 24 + "H" : h ? h + "H " + m % 60 + "M" : m + "M";
    }
    function short(seconds) {
        if (!seconds || seconds <= 0)
            return "";
        // round first
        const total = Math.round(seconds / 60);
        const h = Math.floor(total / 60);
        const m = total % 60;
        return h > 0 ? h + "h " + m + "m" : m + "m";
    }

    readonly property string detail: full ? "Fully charged"
        : charging ? (duration(dev?.timeToFull) ? duration(dev.timeToFull) + " until full" : "Charging")
        : duration(dev?.timeToEmpty) ? duration(dev.timeToEmpty) + " left" : "On battery"

    DropPanel {
        title: root.battery ? "Battery" : "Power"
        open: root.open
        anchorItem: root.anchor
        panelWidth: 340
        panelHeight: content.implicitHeight + 28
        onCloseRequested: root.open = false
        hoverOpen: false

        Item {
            id: panel
            anchors.fill: parent

            ColumnLayout {
                id: content
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 16
                spacing: 10

                Item {
                    id: vitals
                    visible: root.battery !== null
                    Layout.fillWidth: true
                    implicitHeight: 136
                    readonly property real cut: 14
                    readonly property color ink: root.low ? Theme.fg : Theme.bg

                    Pulse on opacity {
                        running: root.pct <= 15 && !root.charging && root.open
                        onRunningChanged: if (!running) vitals.opacity = 1
                        alarm: true
                        low: Theme.mid
                    }

                    ChamferFrame {
                        id: healthFrame
                        anchors.fill: parent
                        cut: vitals.cut
                        cutRight: true
                        strokeWidth: 3
                        stroke: Theme.fg
                        fill: root.statusColor
                    }

                    EcgTrace {
                        anchors.fill: parent
                        anchors.margins: 4
                        cut: vitals.cut - 2
                        // px between beats: faster as it wears
                        beat: root.status === "CRITICAL" ? 46 : root.status === "DEGRADED" ? 70 : 104
                        // white, except black on yellow
                        color: root.pct > 70 || root.low ? Theme.fg : Theme.bg
                        running: root.open && vitals.visible
                    }
                    Column {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.leftMargin: 10
                        anchors.topMargin: 6
                        spacing: -2
                        BarText {
                            text: Math.round(root.pct) + "%"
                            color: vitals.ink
                            font.family: Theme.face(Theme.title)
                            font.pixelSize: Theme.title
                            font.letterSpacing: 1
                        }
                        BarText {
                            text: root.full ? "On mains"
                                : ((root.charging ? root.short(root.dev?.timeToFull) : root.short(root.dev?.timeToEmpty))
                                   + (root.charging ? " TO FULL" : " LEFT")).trim()
                            color: vitals.ink
                            font.pixelSize: Theme.textBody
                            font.family: Theme.face(Theme.textBody)
                            font.letterSpacing: 1
                        }
                    }
                    BarText {
                        visible: Math.abs(root.dev?.changeRate ?? 0) > 0.05
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.rightMargin: vitals.cut + 6
                        anchors.bottomMargin: 6
                        text: (root.charging ? "+" : "−") + Math.abs(root.dev?.changeRate ?? 0).toFixed(1) + " W"
                        color: vitals.ink
                        font.pixelSize: Theme.textReadout
                        font.family: Theme.face(Theme.textReadout)
                        font.letterSpacing: 1
                    }
                    // clear of the cut corner
                    BarText {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: 10
                        anchors.bottomMargin: 6
                        text: "✚ 電池"
                        color: root.low ? Theme.fg : Theme.bg
                        font.family: Theme.fontCjk
                        font.weight: Font.Bold
                        font.pixelSize: Theme.textLarge
                    }
                    Column {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.rightMargin: 10
                        anchors.topMargin: 6
                        spacing: -2
                        BarText {
                            anchors.right: parent.right
                            text: root.status
                            color: root.low ? Theme.fg : Theme.bg
                            font.family: Theme.face(Theme.title)
                            font.pixelSize: Theme.title
                            font.letterSpacing: 1
                        }
                        BarText {
                            anchors.right: parent.right
                            text: root.health > 0 ? Math.round(root.health) + "% capacity" : "No health data"
                            color: root.low ? Theme.fg : Theme.bg
                            font.pixelSize: Theme.textBody
                            font.family: Theme.face(Theme.textBody)
                            font.letterSpacing: 1
                        }
                    }
                }

                // no battery: the box follows the machine (beat from CPU load, spike from temperature, uptime counting up)
                Item {
                    id: mains
                    visible: root.battery === null
                    Layout.fillWidth: true
                    implicitHeight: 136
                    readonly property real cut: 14
                    property real beat: 104 - 58 * Math.max(0, Math.min(1, Sys.cpuLoad))
                    Behavior on beat {
                        NumberAnimation {
                            // the heartbeat eases to a new rate over a second and a half (not interface motion)
                            readonly property int beatMs: 1500
                            duration: beatMs
                            easing.type: Theme.ease
                        }
                    }
                    readonly property real lift: 0.8 + 0.45 * Math.max(0, Math.min(1, (Sys.temp - 40) / 50))

                    ChamferFrame {
                        anchors.fill: parent
                        cut: mains.cut
                        cutRight: true
                        strokeWidth: 3
                        stroke: Theme.fg
                        fill: Theme.cyan
                    }
                    EcgTrace {
                        anchors.fill: parent
                        anchors.margins: 4
                        cut: mains.cut - 2
                        beat: mains.beat
                        lift: mains.lift
                        running: root.open && mains.visible
                    }
                    Column {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.leftMargin: 10
                        anchors.topMargin: 6
                        spacing: -2
                        BarText {
                            text: root.grid(Sys.uptime)
                            color: Theme.bg
                            font.family: Theme.face(Theme.title)
                            font.pixelSize: Theme.title
                            font.letterSpacing: 1
                        }
                        BarText {
                            text: "On grid"
                            color: Theme.bg
                            font.pixelSize: Theme.textBody
                            font.family: Theme.face(Theme.textBody)
                            font.letterSpacing: 1
                        }
                    }
                    Column {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.rightMargin: 10
                        anchors.topMargin: 6
                        spacing: -2
                        BarText {
                            anchors.right: parent.right
                            text: "Tethered"
                            color: Theme.bg
                            font.family: Theme.face(Theme.title)
                            font.pixelSize: Theme.title
                            font.letterSpacing: 1
                        }
                        BarText {
                            anchors.right: parent.right
                            text: Sys.temp > 0 ? "CPU " + Math.round(Sys.temp) + "°C" : "No sensor"
                            color: Theme.bg
                            font.pixelSize: Theme.textBody
                            font.family: Theme.face(Theme.textBody)
                            font.letterSpacing: 1
                        }
                    }
                    BarText {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: 10
                        anchors.bottomMargin: 6
                        text: "✚ 有線"
                        color: Theme.bg
                        font.family: Theme.fontCjk
                        font.weight: Font.Bold
                        font.pixelSize: Theme.textLarge
                    }
                    BarText {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.rightMargin: mains.cut + 6
                        anchors.bottomMargin: 6
                        text: "Load " + Math.round(Sys.cpuLoad * 100) + "%"
                        color: Theme.bg
                        font.pixelSize: Theme.textReadout
                        font.family: Theme.face(Theme.textReadout)
                        font.letterSpacing: 1
                    }
                }

                PanelHeading {
                    Layout.topMargin: 8
                    text: "Power"
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 16

                    Selector {
                        Layout.alignment: Qt.AlignTop
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 8
                        Breaker {
                            label: "LUCID"
                            note: Lucid.on ? "SCREEN STAYS ON" : "SCREEN MAY SLEEP"
                            on: Lucid.on
                            onFlip: Lucid.on = !Lucid.on
                        }
                        Breaker {
                            label: "DEEP DIVE"
                            note: ServerMode.on ? "NEVER SLEEPS, LID SHUT" : "SYSTEM MAY SLEEP"
                            on: ServerMode.on
                            onFlip: ServerMode.on = !ServerMode.on
                        }
                    }
                }

                DisplayControls {
                    Layout.fillWidth: true
                    open: root.open
                }
            }
        }
    }

    component Selector: Item {
        id: sel
        implicitWidth: 120
        implicitHeight: 96
        readonly property var angles: [-50, 0, 50]
        readonly property real cx: width / 2
        readonly property real cy: 60

        Repeater {
            model: root.modes
            Item {
                required property var modelData
                required property int index
                readonly property real a: sel.angles[index] * Math.PI / 180
                readonly property bool chosen: index === root.modeIndex
                readonly property bool usable: index !== 2 || PowerProfiles.hasPerformanceProfile
                Rectangle {
                    x: sel.cx + Math.sin(parent.a) * 30 - 1
                    y: sel.cy - Math.cos(parent.a) * 30 - 4
                    width: 2
                    height: 8
                    rotation: sel.angles[index]
                    color: parent.chosen ? Theme.fg : Theme.border
                }
                BarText {
                    x: sel.cx + Math.sin(parent.a) * 48 - width / 2
                    y: sel.cy - Math.cos(parent.a) * 48 - height / 2
                    text: modelData.label
                    color: parent.chosen ? Theme.fg : parent.usable ? Theme.muted : Theme.dim
                    font.pixelSize: Theme.textBody
                    font.family: Theme.face(Theme.textBody)
                    font.letterSpacing: 1
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -6
                        enabled: parent.parent.usable
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Sound.play("knob");
                            PowerProfiles.profile = modelData.profile;
                        }
                    }
                }
            }
        }
        Rectangle {
            x: sel.cx - 22
            y: sel.cy - 22
            width: 44
            height: 44
            radius: 22 // raw: the profile knob is round
            color: Theme.dim
            border.width: 2
            border.color: Theme.border
            rotation: sel.angles[root.modeIndex]
            Behavior on rotation {
                NumberAnimation { duration: Theme.move; easing.type: Theme.ease }
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 4
                width: 4
                height: 16
                color: Theme.accent
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    Sound.play("knob");
                    const max = PowerProfiles.hasPerformanceProfile ? 3 : 2;
                    PowerProfiles.profile = root.modes[(root.modeIndex + 1) % max].profile;
                }
            }
        }
        // H / L turn it, Enter steps
        NavSpot {
            activate: () => {
                Sound.play("knob");
                const max = PowerProfiles.hasPerformanceProfile ? 3 : 2;
                PowerProfiles.profile = root.modes[(root.modeIndex + 1) % max].profile;
            }
            adjust: d => root.stepMode(d)
        }
    }

    component Breaker: RowLayout {
        id: br
        property string label: ""
        property string note: ""
        property bool on: false
        signal flip
        Layout.fillWidth: true
        spacing: 8
        // keys: Enter flips, L on, H off. A zero-width slot with the NavSpot stretched over the row
        Item {
            id: brSlot
            Layout.preferredWidth: 0
            Layout.fillHeight: true
            Layout.rightMargin: -br.spacing
            NavSpot {
                id: brSpot
                solid: true
                anchors.fill: undefined
                x: -brSlot.x
                y: -brSlot.y
                width: br.width
                height: br.height
                activate: () => br.flip()
                adjust: d => {
                    if ((d > 0) !== br.on)
                        br.flip();
                }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            BarText {
                text: br.label
                color: brSpot.boxed ? Theme.black : br.on ? Theme.fg : Theme.muted
                font.pixelSize: Theme.textBody
                font.family: Theme.face(Theme.textBody)
                font.letterSpacing: 1
            }
            BarText {
                Layout.fillWidth: true
                text: br.note
                color: brSpot.boxed ? Qt.alpha(Theme.black, Theme.mid) : Theme.border
                font.pixelSize: Theme.textMicro
                font.family: Theme.face(Theme.textMicro)
                font.letterSpacing: 1
                elide: Text.ElideRight
            }
        }
        StateTag {
            text: br.on ? "On" : "Off"
            on: br.on
            clickable: true
            onClicked: {
                Sound.play("latch");
                br.flip();
            }
        }
    }
}
