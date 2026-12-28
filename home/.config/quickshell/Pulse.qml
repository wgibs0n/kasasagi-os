import QtQuick

// A blinking indicator: steps between full and `low` opacity with no curve. `alarm`: the fast alarm pulse
// (Theme.blinkFast each half); otherwise the slower waiting pulse (Theme.blink). Use as `Pulse on opacity { running: ...
// }` and put the opacity back to 1 in the caller's onRunningChanged.
SequentialAnimation {
    id: pulse
    property bool alarm: false
    property real low: Theme.low
    readonly property int half: alarm ? Theme.blinkFast : Theme.blink

    loops: Animation.Infinite
    NumberAnimation { to: pulse.low; duration: 0 }
    PauseAnimation { duration: pulse.half }
    NumberAnimation { to: 1; duration: 0 }
    PauseAnimation { duration: pulse.half }
}
