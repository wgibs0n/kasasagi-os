import QtQuick
import Quickshell
import Quickshell.Services.UPower

// Bar battery readout on the status line: bat and the percent. Click: BatteryPanel. No battery (desktop, VM) reads
// pwr ac. Colours and thresholds are the properties below.
StatusText {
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
    readonly property color lcdTone: test ? Theme.fg : !present || full ? Theme.muted : !charging && pct <= 20 ? Theme.warn : charging ? Theme.cyan : Theme.fg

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
    // bat and the charge (chg ahead of it while charging, full when full); pwr ac without a battery
    textFormat: Text.StyledText
    text: "<font color='" + Theme.muted + "'>" + (present ? "bat" : "pwr") + "</font> " + (!present ? "ac" : test ? "88%"
        : full ? "full" : (charging ? "chg " : "") + Math.round(pct) + "%")
    color: lcdTone

    Pulse on opacity {
        running: bat.present && !bat.charging && bat.pct <= 15
        onRunningChanged: if (!running) bat.opacity = 1
        alarm: true
    }
}
