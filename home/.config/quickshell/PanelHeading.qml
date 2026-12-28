import QtQuick
import QtQuick.Layouts

// Panel section heading: caps, a rule, an optional StateTag switch at the right (`tag`). Replika sets it as a
// Nakamichi group caption (GroupRule.qml): tiny caps in a thin rule bracketing the section.
RowLayout {
    id: head
    property string text
    // empty: no switch
    property string tag: ""
    property bool tagOn: false
    signal tagClicked

    Layout.fillWidth: true
    spacing: 8

    GroupRule {
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignVCenter
        text: head.text
    }

    StateTag {
        visible: head.tag.length > 0
        text: head.tag
        on: head.tagOn
        clickable: true
        onClicked: head.tagClicked()
    }
}
