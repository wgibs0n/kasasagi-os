pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Covert mode (battery panel): Theme.covert switches palette, fonts and see-through panels; hypr/covert.sh
// switches Hyprland's look.
Singleton {
    id: root
    property alias on: saved.on

    SavedFlag {
        id: saved
        name: "covert"
        onToggled: Sound.cloak(on)
    }

    // on every mode change, and at start when saved as covert: the whole look (Hyprland, kitty, KDE, tmux...)
    function applyHypr() {
        Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/covert.sh", Theme.covert ? "covert" : "replika"]);
    }
    Connections {
        target: Theme
        function onCovertChanged() { root.applyHypr(); }
    }
    // a Hyprland reload (a display layout apply does one) resets only Hyprland's live settings to hyprland.lua's:
    // put those back, not the whole look
    Connections {
        target: Hyprland
        function onRawEvent(ev): void {
            if (ev.name === "configreloaded")
                reapply.restart();
        }
    }
    Timer {
        id: reapply
        interval: 400
        onTriggered: Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/covert.sh", "hypr", Theme.covert ? "covert" : "replika"])
    }

    IpcHandler {
        target: "covert"
        function toggle(): void {
            root.on = !root.on;
        }
    }
}
