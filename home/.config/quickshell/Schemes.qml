pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Replika's schemes: whole palettes over the same components (Theme.qml's replika block). A scheme's `tokens` replace
// any of that block's tokens by name; its `ramp` (brightness 0..1 -> colour, ascending) recolours the neutrals the
// components hard-code, through Theme.shade(). REPLIKA is the palette as built: no tokens, no ramp. `swatch` is the colour on
// its preset key. Chosen on the battery panel's preset keys or `qs ipc call scheme set <id|1-5>` / `next`; saved in
// ~/.local/state/quickshell/scheme (the scheme's id). Covert keeps its own palette.
Singleton {
    id: root

    readonly property var list: [
        { id: "replika", name: "REPLIKA", swatch: "#F34320", tokens: null, ramp: null },
        // the boot monitor in the Neuromancer teaser: teal-black glass, one phosphor for text and what's live, a dark
        // phosphor for frames and quiet text, burnt orange for everything that warns; selections drawn inverse
        { id: "hosaka", name: "HOSAKA", swatch: "#7ec2ae",
            tokens: {
                bg: "#081819", surface: "#0d2123", border: "#1f3f3d", dim: "#10292a", muted: "#3a6f68",
                fg: "#7ec2ae", accent: "#7ec2ae", accentFg: "#7ec2ae", bad: "#d06a38", good: "#7ec2ae",
                edge: "#1f3f3d", select: "#7ec2ae", selectFg: "#081819", pick: "#7ec2ae", pickInk: "#081819",
                pickGlow: "#7ec2ae", green: "#7ec2ae", teal: "#3a6f68", cyan: "#7ec2ae", warn: "#d06a38",
                danger: "#d06a38", dangerInk: "#081819", frame: "#3a6f68", frameLive: "#7ec2ae", wsIdle: "#1f3f3d", wsIdleFg: "#7ec2ae",
                wsAway: "#7ec2ae", tuned: "#d06a38", clock: "#7ec2ae", clockDate: "#7ec2ae", windowTitle: "#7ec2ae",
                badgeFg: "#081819"
            },
            ramp: [[0, "#030b0c"], [0.082, "#081819"], [0.149, "#10292a"], [0.227, "#1f3f3d"], [0.494, "#3a6f68"],
                [1, "#7ec2ae"]] },
        { id: "kobalt", name: "KOBALT", swatch: "#4a78ff", tokens: { accent: "#4a78ff", teal: "#e8e4da" }, ramp: null },
        { id: "magenta", name: "MAGENTA", swatch: "#ff3d96", tokens: { accent: "#ff3d96" }, ramp: null },
        { id: "amber", name: "AMBER", swatch: "#ff9a1f", tokens: { accent: "#ff9a1f" }, ramp: null }
    ]
    property int index: 0
    readonly property var current: list[index]

    // set here first: the file watcher does not report our own write
    function choose(i: int): void {
        if (i < 0 || i >= list.length || i === index)
            return;
        index = i;
        store.setText(list[i].id + "\n");
    }
    function step(d: int): void {
        choose((index + d + list.length) % list.length);
    }

    FileView {
        id: store
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/quickshell/scheme"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const id = text().trim();
            const i = root.list.findIndex(s => s.id === id);
            root.index = i < 0 ? 0 : i;
        }
        onLoadFailed: root.index = 0
    }

    IpcHandler {
        target: "scheme"
        // by id or name ("hosaka"), or by key number (1-5)
        function set(which: string): string {
            const w = which.trim().toLowerCase();
            const n = parseInt(w);
            const i = !isNaN(n) ? n - 1 : root.list.findIndex(s => s.id === w || s.name.toLowerCase() === w);
            root.choose(i);
            return root.current.id;
        }
        function next(): string {
            root.step(1);
            return root.current.id;
        }
        function get(): string {
            return root.current.id;
        }
    }
}
