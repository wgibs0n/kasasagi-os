import QtQuick

// A Nakamichi deck's group caption: tiny spaced caps set into a thin rule over a group of controls, the rule turning
// down at both ends to bracket what sits under it. Replika's panel headings (PanelHeading.qml) and power menu.
Item {
    id: group
    property string text: ""
    property color ink: Theme.accent
    property color rule: Theme.border
    // how far the rule's ends turn down
    property int drop: 5

    implicitWidth: cap.x + cap.implicitWidth + 16
    implicitHeight: cap.implicitHeight

    readonly property int mid: Math.round(height / 2)

    Rectangle {
        x: 0
        y: group.mid
        width: 1
        height: group.drop
        color: group.rule
    }
    Rectangle {
        x: 0
        y: group.mid
        width: cap.x - 5
        height: 1
        color: group.rule
    }
    BarText {
        id: cap
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        text: group.text
        color: group.ink
        font.pixelSize: Theme.textMicro
        font.family: Theme.face(Theme.textMicro)
        font.letterSpacing: 2
        font.capitalization: Font.AllUppercase
    }
    Rectangle {
        x: cap.x + cap.width + 5
        y: group.mid
        width: Math.max(0, group.width - x)
        height: 1
        color: group.rule
    }
    Rectangle {
        x: group.width - 1
        y: group.mid
        width: 1
        height: group.drop
        color: group.rule
    }
}
