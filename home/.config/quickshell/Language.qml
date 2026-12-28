import QtQuick
import Quickshell

// Bar keyboard layout readout (state in Keymap.qml). Click or Super+Space switches. On the status line: kbd and the
// layout's two-letter code, in the readout's colour.
StatusPart {
    id: lang
    color: Theme.fg

    readonly property string code: Keymap.name.includes("Latin American") ? "LA"
        : Keymap.name.startsWith("Spanish") ? "ES"
        : Keymap.name.startsWith("English") ? "US"
        : Keymap.name.slice(0, 2)
    name: "kbd"
    value: code.toLowerCase()

    HitArea {
        padX: 6
        onClicked: {
            Sound.play("click");
            Keymap.next();
        }
    }
}
