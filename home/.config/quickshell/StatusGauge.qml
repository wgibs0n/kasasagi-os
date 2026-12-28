import QtQuick

// A level on the bar's status line, like a terminal's block gauge: `cells` blocks lit to `value` (0..1) over their
// unlit rest.
Row {
    id: gauge
    property real value: 0
    property int cells: 8
    property color ink: Theme.fg
    readonly property int lit: Math.round(Math.max(0, Math.min(1, value)) * cells)
    spacing: 2
    Repeater {
        model: gauge.cells
        Rectangle {
            required property int index
            anchors.verticalCenter: parent.verticalCenter
            width: 4
            height: 10
            color: index < gauge.lit ? gauge.ink : Theme.dim
        }
    }
}
