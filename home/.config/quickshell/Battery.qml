import QtQuick
import Quickshell
import Quickshell.Services.UPower

// Bar battery readout on the status line: bat (ac on the charger), its gauge and the percent. Click: BatteryPanel.
// No battery (desktop, VM) reads pwr ac. Colours and thresholds are the properties below.
StatusPart {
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
    readonly property color lcdTone: test ? Theme.fg : !present ? Theme.muted : !charging && pct <= 20 ? Theme.warn : Theme.fg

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

    // a Carbon battery (charging, or filled by the charge) or plug ahead of the figure
    // bat (ac while plugged in), the gauge to the charge (warn when low, cyan on the charger), the percent
    readonly property bool low: present && !charging && pct <= 20
    name: !present ? "pwr" : charging || full ? "ac" : "bat"
    gauge: present ? (test ? 0.88 : pct / 100) : -1
    gaugeInk: low && !test ? Theme.warn : charging || full ? Theme.cyan : Theme.accent
    value: !present ? "ac" : test ? "88%" : Math.round(pct) + "%"
    color: lcdTone

    Pulse on opacity {
        running: bat.present && !bat.charging && bat.pct <= 15
        onRunningChanged: if (!running) bat.opacity = 1
        alarm: true
    }
}
