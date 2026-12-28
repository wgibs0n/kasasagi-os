import QtQuick
import QtQuick.Layouts

// Panel section heading, the one every panel uses: a Nakamichi group caption (GroupRule.qml), tiny caps in a thin
// rule bracketing the section, then at the right an optional StateTag switch (`tag`) or a word action (`action`).
RowLayout {
    id: head
    property string text
    // empty: no switch
    property string tag: ""
    property bool tagOn: false
    signal tagClicked
    // empty: no action
    property string action: ""
    signal actionClicked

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

    ActionText {
        visible: head.action.length > 0
        text: head.action
        onClicked: head.actionClicked()
    }
}
