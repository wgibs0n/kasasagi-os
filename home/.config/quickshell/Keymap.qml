pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Keyboard layout, the same across logins (niri keeps one layout for every keyboard). The wanted index into kb_layout is saved in
// ~/.local/state/quickshell/layout-index. next(): Super+Space, the bar, `qs ipc call layout next`.
// Not named Layout: that's QtQuick.Layouts' attached property.
Singleton {
    id: root

    property string name: ""
    property int want: -1
    property int count: 2

    readonly property string stateFile: UserDirs.stateDir + "/layout-index"

    function next(): void {
        want = (Math.max(0, want) + 1) % count;
        save();
        apply();
    }
    function save(): void {
        store.setText(want + "\n");
    }
    FileView {
        id: store
        path: root.stateFile
        printErrors: false
    }
    function apply(): void {
        if (want >= 0)
            Quickshell.execDetached(["niri", "msg", "action", "switch-layout", String(want)]);
    }

    // start: the layouts, the saved choice (else the main keyboard's), every keyboard onto it
    Process {
        running: true
        command: ["sh", "-c", "niri msg --json keyboard-layouts | jq -r '(.names | join(\",\")), \"\\(.current_idx)\\t\\(.names[.current_idx])\"'; cat \"$1\" 2>/dev/null", "sh", root.stateFile]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                root.count = Math.max(1, (lines[0] ?? "").split(",").filter(s => s.trim()).length);
                const main = (lines[1] ?? "").split("\t");
                root.name = main[1] ?? "";
                const saved = parseInt(lines[2]);
                const known = !isNaN(saved) && saved >= 0 && saved < root.count;
                root.want = known ? saved : (parseInt(main[0]) || 0);
                if (!known)
                    root.save();
                root.apply();
            }
        }
    }

    // a keyboard drifted (plugged in, reload): pull it back, debounced
    Process {
        id: check
        command: ["sh", "-c", "niri msg --json keyboard-layouts | jq -r .current_idx"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.trim() !== String(root.want))
                    root.apply();
            }
        }
    }
    Timer {
        id: settle
        interval: 300
        onTriggered: if (root.want >= 0 && !check.running) check.running = true
    }
    // a layout switch (from anywhere) updates the name
    Process {
        running: true
        command: ["niri", "msg", "--json", "event-stream"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const ev = JSON.parse(line);
                    const l = ev.KeyboardLayoutsChanged?.keyboard_layouts;
                    if (l)
                        root.names = l.names;
                    const i = ev.KeyboardLayoutSwitched?.idx ?? l?.current_idx;
                    if (i !== undefined && root.names.length)
                        root.name = root.names[i] ?? root.name;
                } catch (e) {}
            }
        }
    }
    property var names: []

    IpcHandler {
        target: "layout"
        function next(): void {
            root.next();
        }
    }
}
