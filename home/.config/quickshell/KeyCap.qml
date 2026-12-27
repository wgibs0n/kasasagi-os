import QtQuick

// Key hint, as a command palette prints it: [ENTER] Run, in the accent. Replika sets each hint as an HP / Tektronix
// instrument's soft key: a framed label box, the key (as its keyboard legend where it has one: KeyGlyph, ENTER the
// hooked return arrow, TAB the arrow to a bar, SHIFT the hollow arrow, ↑↓ and H L and H J K L as arrows) in the accent
// at its left, the function in white. Covert: gold [F], the word in its soft grey.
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
    readonly property var glyphs: Theme.icons ? null : legends[key] ?? null
    readonly property bool soft: !Theme.icons

    implicitWidth: soft ? Math.max(76, row.implicitWidth + 16) : row.implicitWidth
    implicitHeight: soft ? 20 : row.implicitHeight

    // the soft key's label box
    Rectangle {
        visible: cap.soft
        anchors.fill: parent
        color: Theme.shade("#0c0c0c")
        border.width: 1
        border.color: Theme.border
    }

    Row {
        id: row
        x: cap.soft ? Math.round((cap.width - width) / 2) : 0
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6

        BarText {
            visible: !cap.glyphs
            anchors.verticalCenter: parent.verticalCenter
            text: cap.soft ? cap.key : "[" + cap.key + "]"
            color: Theme.accent
            font.pixelSize: Theme.fontSize - 3
        }
        Row {
            visible: !!cap.glyphs
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0
            BarText {
                visible: !cap.soft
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
                visible: !cap.soft
                anchors.verticalCenter: parent.verticalCenter
                text: "]"
                color: Theme.accent
                font.pixelSize: Theme.fontSize - 3
            }
        }
        BarText {
            anchors.verticalCenter: parent.verticalCenter
            text: cap.label
            color: Theme.icons ? Theme.soft : Theme.fg
            font.pixelSize: Theme.fontSize - 3
            font.letterSpacing: 1
        }
    }
}
