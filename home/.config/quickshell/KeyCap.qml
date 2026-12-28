import QtQuick

// Key hint, as a command palette prints it: [ENTER] Run, in the accent. Replika sets each hint as an HP / Tektronix
// instrument's soft key: a framed label box, the key (as its keyboard legend where it has one: KeyGlyph, ENTER the
// hooked return arrow, TAB the arrow to a bar, SHIFT the hollow arrow, ↑↓ and H L and H J K L as arrows) in the accent
// at its left, the function in white.
Item {
    id: cap
    property string key
    property string label

    readonly property var legends: ({
        "ENTER": ["return"],
        "TAB": ["tab"],
        "SHIFT": ["shift"],
        "↑↓": ["up", "down"],
        "H L": ["left", "right"],
        "H J K L": ["left", "down", "up", "right"]
    })
    readonly property var glyphs: legends[key] ?? null

    implicitWidth: Math.max(76, row.implicitWidth + 16)
    implicitHeight: 20

    // the soft key's label box
    Rectangle {
        anchors.fill: parent
        color: Theme.well
        border.width: 1
        border.color: Theme.border
    }

    Row {
        id: row
        x: Math.round((cap.width - width) / 2)
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6

        BarText {
            visible: !cap.glyphs
            anchors.verticalCenter: parent.verticalCenter
            text: cap.key
            color: Theme.accent
            font.pixelSize: Theme.textBody
            font.family: Theme.face(Theme.textBody)
        }
        Row {
            visible: !!cap.glyphs
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0
            Repeater {
                model: cap.glyphs ?? []
                KeyGlyph {
                    required property string modelData
                    anchors.verticalCenter: parent.verticalCenter
                    glyph: modelData
                    size: Theme.textBody
                    weight: 2.1
                    color: Theme.accent
                }
            }
        }
        BarText {
            anchors.verticalCenter: parent.verticalCenter
            text: cap.label
            color: Theme.fg
            font.pixelSize: Theme.textBody
            font.family: Theme.face(Theme.textBody)
            font.letterSpacing: 1
        }
    }
}
