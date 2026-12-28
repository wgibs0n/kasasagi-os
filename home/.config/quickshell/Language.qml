import QtQuick
import Quickshell

// Bar keyboard layout readout (state in Keymap.qml). Click or Super+Space switches. Replika: a keyboard icon (LcdCell) and
// the layout's two-letter code, in the readout's colour.
BarText {
    id: lang
    color: Theme.fg

    readonly property string code: Keymap.name.includes("Latin American") ? "LA"
        : Keymap.name.startsWith("Spanish") ? "ES"
        : Keymap.name.startsWith("English") ? "US"
        : Keymap.name.slice(0, 2).toUpperCase()
    text: code
    leftPadding: langCell.width + 6
    LcdCell {
        id: langCell
        anchors.verticalCenter: parent.verticalCenter
        icon: "keyboard"
        tone: lang.color
    }

    HitArea {
        padX: 6
        onClicked: {
            Sound.play("click");
            Keymap.next();
        }
    }
}
