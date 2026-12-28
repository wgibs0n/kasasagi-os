import QtQuick
import QtQuick.Shapes

// Small status tag. kind: caution, danger, info, white.
Rectangle {
    id: pill
    property string kind: "caution"
    property string text: ""
    property bool blink: false
    // a Carbon icon (by name) instead of `text`, at Theme.iconSmall
    property string icon: ""

    property bool triangle: false
    readonly property bool warn: triangle && (kind === "caution" || kind === "danger")
    readonly property color ink: kind === "danger" ? Theme.fg : Theme.black

    implicitWidth: (icon ? Theme.iconSmall : label.implicitWidth) + 14 + (warn ? 12 : 0)
    implicitHeight: 26
    color: kind === "white" ? Theme.fg : kind === "danger" ? Theme.danger : kind === "info" ? Theme.cyan : Theme.warn

    Shape {
        visible: pill.warn
        x: 6
        y: (pill.height - 8) / 2
        width: 9
        height: 8
        ShapePath {
            fillColor: pill.ink
            strokeColor: "transparent"
            startX: 4.5
            startY: 0
            PathLine { x: 9; y: 8 }
            PathLine { x: 0; y: 8 }
        }
    }

    BarText {
        id: label
        x: pill.warn ? 19 : 7
        anchors.verticalCenter: parent.verticalCenter
        text: pill.icon ? "" : pill.text
        color: pill.ink
        font.pixelSize: Theme.textBody
        font.family: Theme.face(Theme.textBody)
        font.weight: Font.Bold
        font.letterSpacing: 1
        CarbonIcon {
            visible: pill.icon !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: pill.icon
            size: Theme.iconSmall
            color: pill.ink
        }
    }

    Pulse on opacity {
        running: pill.blink && pill.visible
        onRunningChanged: if (!running) pill.opacity = 1
        alarm: true
    }
}
