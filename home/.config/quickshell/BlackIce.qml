import QtQuick
import Quickshell
import Quickshell.Io

// The magpie layers' switch: Replika, bartmoss (Black ICE) or cogitator, picked by the layer mark hidden on the
// display organizer's screen (Jack.qml). Covert overrides it.
// The shell recolours through Theme.ice / Theme.cog; hypr/blackice.sh and hypr/cogitator.sh recolour Hyprland, kitty
// and the terminal apps.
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
    Binding {
        target: Theme
        property: "cog"
        value: root.applied === "cogitator"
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

    // the layer that's leaving first (each script only acts if its layer was on), then the one coming in
    function apply() {
        const off = '[ -s "${XDG_CACHE_HOME:-$HOME/.cache}/kitty-$1.conf" ] && "$HOME/.config/hypr/$1.sh" off; :';
        const script = applied === "bartmoss" ? 'f() { ' + off + '; }; f cogitator; "$HOME/.config/hypr/blackice.sh" on'
            : applied === "cogitator" ? 'f() { ' + off + '; }; f blackice; "$HOME/.config/hypr/cogitator.sh" on'
            : 'f() { ' + off + '; }; f blackice; f cogitator';
        Quickshell.execDetached(["sh", "-c", script]);
    }
}
