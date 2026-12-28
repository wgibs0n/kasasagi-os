import QtQuick
import QtQuick.Shapes

// Small status tag. kind: caution, danger, info, white.
Rectangle {
    id: pill
    property string kind: "caution"
    property string text: ""
    property bool blink: false
    property bool icon: false            // render text as an icon-font glyph
    // an icon by its Nerd Font codepoint instead of `text` (Replika draws the Carbon icon it maps to, Carbon.qml)
    property int code: 0
    readonly property string carbon: code ? Carbon.name(code) : ""

    property bool triangle: false
    readonly property bool warn: triangle && (kind === "caution" || kind === "danger")
    readonly property color ink: kind === "danger" ? Theme.fg : Theme.black

    implicitWidth: label.implicitWidth + 14 + (warn ? 12 : 0)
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
        text: pill.code ? Theme.glyph(pill.code) : pill.text
        color: pill.carbon ? "transparent" : pill.ink
        font.family: pill.icon || pill.code ? Theme.iconFont : Theme.font
        font.pixelSize: Theme.fontSize - 2
        font.weight: Font.Bold
        font.letterSpacing: 1
        CarbonIcon {
            visible: pill.carbon !== ""
            anchors.centerIn: parent
            name: pill.carbon
            size: Math.round(label.font.pixelSize * 0.9)
            color: pill.ink
        }
    }

    SequentialAnimation on opacity {
        running: pill.blink && pill.visible
        loops: Animation.Infinite
        onRunningChanged: if (!running) pill.opacity = 1
        NumberAnimation { to: 0.35; duration: 500 }
        NumberAnimation { to: 1; duration: 500 }
    }
}
