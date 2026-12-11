import QtQuick

// Key hint, as a command palette prints it: [ENTER] Run, in the accent. Replika draws the keys that have a keyboard
// legend as one (KeyGlyph: ENTER the hooked return arrow, TAB the arrow to a bar, SHIFT the hollow arrow, ↑↓ and
// H L and H J K L as arrows); the rest stay words. Covert: gold [F], the word in its soft grey.
Row {
    id: cap
    property string key
    property string label
    spacing: 6

    readonly property var legends: ({
        "ENTER": ["return"],
        "TAB": ["tab"],
        "SHIFT": ["shift"],
        "↑↓": ["up", "down"],
        "H L": ["left", "right"],
        "H J K L": ["left", "down", "up", "right"]
    })
    readonly property var glyphs: Theme.icons ? null : legends[key] ?? null

    BarText {
        visible: !cap.glyphs
        anchors.verticalCenter: parent.verticalCenter
        text: "[" + cap.key + "]"
        color: Theme.accent
        font.pixelSize: Theme.fontSize - 3
    }
    Row {
        visible: !!cap.glyphs
        anchors.verticalCenter: parent.verticalCenter
        spacing: 0
        BarText {
            anchors.verticalCenter: parent.verticalCenter
            text: "["
            color: Theme.accent
            font.pixelSize: Theme.fontSize - 3
        }
        Repeater {
            model: cap.glyphs ?? []
            KeyGlyph {
                required property string modelData
                anchors.verticalCenter: parent.verticalCenter
                glyph: modelData
                size: 12
                weight: 2.1
                color: Theme.accent
            }
        }
        BarText {
            anchors.verticalCenter: parent.verticalCenter
            text: "]"
            color: Theme.accent
            font.pixelSize: Theme.fontSize - 3
        }
    }
    BarText {
        anchors.verticalCenter: parent.verticalCenter
        text: cap.label
        color: Theme.icons ? Theme.soft : Theme.accent
        font.pixelSize: Theme.fontSize - 3
        font.letterSpacing: 1
    }
}
