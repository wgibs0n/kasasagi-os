import QtQuick
import Quickshell
import Quickshell.Io

// The magpie layers' switch: Replika or bartmoss (Black ICE), picked by the layer mark hidden on the display
// organizer's screen (Jack.qml). Covert overrides it.
// The shell recolours through Theme.ice; hypr/blackice.sh recolours Hyprland, kitty and the terminal apps.
Scope {
    id: root

    readonly property string layer: Covert.on ? "replika" : Jack.layer

    // the theme follows `applied`, which flips at the transition's peak (fx.swap) so the recolour never shows
    property bool ready: false
    property string applied: "replika"
    Binding {
        target: Theme
        property: "ice"
        value: root.applied === "bartmoss"
    }

    BlackIceFx {
        id: fx
        onSwap: {
            if (root.applied === root.layer)
                return;
            root.applied = root.layer;
            root.apply();
        }
    }

    // `qs ipc call blackice glitch|enter|exit`: play the transition only, to check it
    IpcHandler {
        target: "blackice"
        function glitch(): void {
            fx.play(root.applied === "replika");
        }
        function enter(): void {
            fx.play(true);
        }
        function exit(): void {
            fx.play(false);
        }
    }
    Component.onCompleted: {
        ready = true;
        applied = layer;
        // also at Replika: undo a layer left on outside the shell (only then, so covert's colours stay)
        apply();
    }
    // the glitch belongs to magpie's layers; covert coming or going swaps quietly, its own transition covers it.
    // Decided a tick later so Covert's change is seen whichever handler runs first.
    property double covertAt: 0
    Connections {
        target: Covert
        function onOnChanged() {
            root.covertAt = Date.now();
        }
    }
    onLayerChanged: {
        if (ready)
            Qt.callLater(root.follow);
    }
    function follow() {
        if (applied === layer)
            return;
        if (Covert.on || Date.now() - covertAt < 1500) {
            applied = layer;
            apply();
            return;
        }
        fx.play(layer !== "replika");
        Sound.play(layer === "replika" ? "jackout" : "blackice");
    }

    // bartmoss in, or out (the script only acts if its layer was on)
    function apply() {
        const script = applied === "bartmoss" ? '"$HOME/.config/hypr/blackice.sh" on'
            : '[ -s "${XDG_CACHE_HOME:-$HOME/.cache}/kitty-blackice.conf" ] && "$HOME/.config/hypr/blackice.sh" off; :';
        Quickshell.execDetached(["sh", "-c", script]);
    }
}
