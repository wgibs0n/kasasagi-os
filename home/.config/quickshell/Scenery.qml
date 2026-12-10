pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Replika's backdrop: the city (default) or the glacier range. Super+Ctrl+S (`qs ipc call backdrop alt`) toggles it;
// saved in ~/.local/state/quickshell/backdrop-alt ("1" = the range), which every screen follows. The rebel path
// only plays out over the city, the haunt only over the range.
Singleton {
    id: root

    property bool range: false
    readonly property bool city: Theme.mode === "replika" && !range

    function toggle(): void {
        state.setText(range ? "0\n" : "1\n");
    }

    FileView {
        id: state
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/quickshell/backdrop-alt"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.range = text().trim() === "1"
        onLoadFailed: root.range = false
    }
}
