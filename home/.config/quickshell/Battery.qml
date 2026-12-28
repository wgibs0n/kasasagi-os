import QtQuick
import Quickshell
import Quickshell.Services.UPower

// Bar battery readout: a four-segment meter, lit to the charge over its ghosted rest, then the percent (CH ahead of it
// while charging). Click: BatteryPanel. No battery (desktop, VM) reads AC. Colours and thresholds are the properties
// below.
BarText {
    id: bat
    readonly property var dev: UPower.displayDevice
    // UPower gives 0..1 or 0..100
    readonly property real pct: dev ? (dev.percentage <= 1 ? dev.percentage * 100 : dev.percentage) : 0
    readonly property bool charging: dev?.state === UPowerDeviceState.Charging
    readonly property bool full: dev?.state === UPowerDeviceState.FullyCharged
    readonly property bool present: dev?.isLaptopBattery ?? false

    property bool interactive: true

    // colour only when it needs attention, like the bar's other readouts: grey full or on mains, white
    // discharging or charging, orange at 20% and below
    // the power-on test (Watch.qml): the full battery and 88%, lit white
    readonly property bool test: Watch.testing(7)
    readonly property color lcdTone: test ? Theme.fg : !present || full ? Theme.muted : !charging && pct <= 20 ? Theme.accent : Theme.fg

    HitArea {
        enabled: bat.interactive
        onClicked: panel.open = !panel.open
    }

    // built on first open (LazyPanel.qml)
    LazyPanel {
        id: panel
        BatteryPanel {
            anchor: bat
            screen: bat.interactive ? (bat.QsWindow.window?.screen ?? null) : null
        }
    }

    // `qs ipc call battery toggle` (Panels.qml): opens on the focused screen, closes elsewhere
    Connections {
        target: Panels
        function onBattery(action) {
            if (!bat.interactive)
                return;
            const here = bat.QsWindow.window?.screen?.name === Theme.focusedScreen?.name;
            panel.open = here && !panel.open;
        }
    }

    // the meter: four 5 x 12 segments 2 apart; each lights at a quarter of the charge (rounded up, so 1% lights one)
    readonly property int segments: 4
    readonly property int litSegments: test || full ? segments : Math.ceil(pct / 100 * segments)
    leftPadding: present ? meter.width + 6 : 0
    text: !present ? "AC" : test ? "88%" : full ? "Full" : (charging ? "CH " : "") + Math.round(pct) + "%"
    color: lcdTone

    Row {
        id: meter
        visible: bat.present
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Repeater {
            model: bat.segments
            Rectangle {
                required property int index
                width: 5
                height: 12
                // unlit segments ghost like the LCD cells
                color: index < bat.litSegments ? bat.color : Theme.dim
            }
        }
    }

    // blinks below 15% while discharging
    Pulse on opacity {
        running: bat.present && !bat.charging && bat.pct <= 15
        onRunningChanged: if (!running) bat.opacity = 1
        alarm: true
    }
}
