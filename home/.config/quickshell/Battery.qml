import QtQuick
import Quickshell
import Quickshell.Services.UPower

// Bar battery readout: a Carbon battery icon by the charge + percent. Click: BatteryPanel.
// No battery (desktop, VM) shows a plug. Colours and thresholds are the properties below.
BarText {
    id: bat
    readonly property var dev: UPower.displayDevice
    // UPower gives 0..1 or 0..100
    readonly property real pct: dev ? (dev.percentage <= 1 ? dev.percentage * 100 : dev.percentage) : 0
    readonly property bool charging: dev?.state === UPowerDeviceState.Charging
    readonly property bool full: dev?.state === UPowerDeviceState.FullyCharged
    readonly property bool present: dev?.isLaptopBattery ?? false

    property bool interactive: true

    // Replika: colour only when it needs attention, like the bar's other readouts: grey full or on mains, white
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

    // Replika: a Carbon battery (charging, or filled by the charge) or plug ahead of the figure
    readonly property string carbon: !present ? "plug" : test ? "battery--full" : charging ? "battery--charging" : full || pct >= 80 ? "battery--full"
        : pct >= 50 ? "battery--half" : pct >= 25 ? "battery--quarter" : pct >= 12 ? "battery--low" : "battery--empty"
    // Replika: Carbon draws on a 32-unit grid with room round the art: a battery's body spans x 4 to 29 (16 tall), the
    // plug's x 8 to 24 (28 tall). Drawn so the body is about 14 px tall, shifted left to sit flush, with the LCD
    // readouts' 6 px gap before the figure
    readonly property int carbonSize: present ? 28 : 16
    readonly property int carbonLeft: Math.round(carbonSize * (present ? 4 : 8) / 32)
    readonly property int carbonSpan: Math.round(carbonSize * (present ? 25 : 16) / 32)
    leftPadding: carbonSpan + 6
    text: !present ? "AC" : test ? "88%" : full ? "full" : Math.round(pct) + "%"
    color: lcdTone

    CarbonIcon {
        x: -bat.carbonLeft
        anchors.verticalCenter: parent.verticalCenter
        name: bat.carbon
        size: bat.carbonSize
        color: bat.color
    }

    // blinks below 15% while discharging
    SequentialAnimation on opacity {
        running: bat.present && !bat.charging && bat.pct <= 15
        loops: Animation.Infinite
        onRunningChanged: if (!running) bat.opacity = 1
        NumberAnimation { to: 0.3; duration: 600 }
        NumberAnimation { to: 1; duration: 600 }
    }
}
