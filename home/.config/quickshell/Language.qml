import QtQuick
import Quickshell

// Bar keyboard layout readout (state in Keymap.qml). Click or Super+Space switches. Replika: the code in an LCD cell
// (LcdCell), in the readout's colour.
BarText {
    id: lang
    property bool onAccent: false
    color: onAccent ? Theme.bg : Theme.fg
    // the bar lights the label up on a switch
    readonly property string layout: Keymap.name

    readonly property string code: Keymap.name.includes("Latin American") ? "LA"
        : Keymap.name.startsWith("Spanish") ? "ES"
        : Keymap.name.startsWith("English") ? "US"
        : Keymap.name.slice(0, 2).toUpperCase()
    text: Theme.icons ? Theme.ico(0xf030c, code) : ""
    leftPadding: Theme.icons ? 0 : langCell.width
    LcdCell {
        id: langCell
        visible: !Theme.icons
        anchors.verticalCenter: parent.verticalCenter
        code: lang.code
        tone: lang.color
    }

    HitArea {
        id: tipArea
        padX: 6
        onClicked: {
            Sound.play("click");
            Keymap.next();
        }
    }

    // covert: hover tooltip
    HoverTip {
        target: tipArea
        text: "Keyboard · " + lang.layout
        hints: [["CLICK", "Next layout"]]
    }
}
