import QtQuick
import Quickshell

// Bar keyboard layout readout (state in Keymap.qml). Click or Super+Space switches. On the status line: kb and the
// layout's two-letter code, in the readout's colour.
StatusText {
    id: lang
    color: Theme.fg

    readonly property string code: Keymap.name.includes("Latin American") ? "LA"
        : Keymap.name.startsWith("Spanish") ? "ES"
        : Keymap.name.startsWith("English") ? "US"
        : Keymap.name.slice(0, 2)
    textFormat: Text.StyledText
    text: "<font color='" + Theme.muted + "'>kb</font> " + code.toLowerCase()

    HitArea {
        padX: 6
        onClicked: {
            Sound.play("click");
            Keymap.next();
        }
    }
}
