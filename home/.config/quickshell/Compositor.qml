pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// The compositor's state for the bar (workspaces, focused monitor, window counts): one query pass, refreshed on
// its events. Hyprland (hyprctl + its event socket) or niri (`niri msg --json` + its event stream), whichever runs
// the session.
Singleton {
    id: root

    readonly property bool niri: Quickshell.env("NIRI_SOCKET") !== null && Quickshell.env("NIRI_SOCKET") !== ""

    // name -> { name, num, focused, visible, urgent, output, windows, tiled, label, covered (niri) }; under niri `name` is
    // "<output>/<index>" (indexes repeat per monitor) and `label` the index the bar prints
    property var workspaces: ({})
    // a stable list of strings, so models don't rebuild their delegates
    property var names: []
    property string focusedOutput: ""
    // urgent until focused
    property var urgentNames: []

    function activate(name: string): void {
        const w = root.workspaces[name];
        if (root.niri && w)
            Quickshell.execDetached(["sh", "-c", "niri msg action focus-monitor \"$1\" && niri msg action focus-workspace \"$2\"", "sh", w.output, String(w.num)]);
        else if (!root.niri)
            Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.focus({ workspace = " + JSON.stringify(name) + " })"]);
    }
    // what the bar prints for a workspace
    function label(name: string): string {
        return root.workspaces[name]?.label ?? name;
    }

    // the next / previous workspace on this output, wrapping (the bar's swipe)
    function stepOn(output: string, dir: int): void {
        const mine = root.names.filter(n => !output || root.workspaces[n]?.output === output);
        const at = mine.findIndex(n => root.workspaces[n]?.visible);
        if (at < 0 || mine.length < 2)
            return;
        root.activate(mine[(at + dir + mine.length) % mine.length]);
    }

    function refresh(): void {
        if (!query.running)
            query.running = true;
        else
            again = true;
    }
    property bool again: false
    // niri's workspaces in the same shape. niri keeps empty ones (a spare at the bottom of each monitor); the bar
    // shows, like Hyprland's, the focused one and those with windows, the drop-down terminal not counting. `covered`: the
    // tiled columns fill the monitor's width (give or take gaps up to 24 px) (niri's columns can leave the wallpaper showing beside them; Hyprland's
    // tiles always fill it)
    readonly property var niriQuery: ["sh", "-c", "{ niri msg --json workspaces; niri msg --json windows; niri msg --json outputs; } | jq -cs '.[0] as $w | .[1] as $c | .[2] as $o | ([$w[] | select(.is_focused)][0].output // \"\") as $fo | {ws: [$w[] | . as $x | select(.is_active or any($c[]; .workspace_id == $x.id and .app_id != \"scratchterm\")) | ([$c[] | select(.workspace_id == $x.id and (.is_floating | not))] | group_by(.layout.pos_in_scrolling_layout[0]) | map(map(.layout.tile_size[0]) | max)) as $cw | {covered: ((($cw | add) // 0) + (($cw | length) + 1) * 24 >= ($o[$x.output].logical.width // 1)), name: (if .name then .name else \"\\(.output)/\\(.idx)\" end), label: (.name // \"\\(.idx)\"), num: .idx, focused: .is_focused, visible: .is_active, urgent: .is_urgent, output: .output, windows: ([$c[] | select(.workspace_id == $x.id)] | length), tiled: ([$c[] | select(.workspace_id == $x.id and (.is_floating | not))] | length)}], focused: $fo}'"]
    property string lastKey: ""

    Process {
        id: query
        running: true
        command: root.niri ? root.niriQuery : ["sh", "-c", "{ hyprctl -j workspaces; hyprctl -j monitors; hyprctl -j clients; } | jq -cs '.[0] as $w | .[1] as $m | .[2] as $c | {ws: [$w[] | select(.id > 0) | . as $x | ($m | map(select(.name == $x.monitor))[0]) as $mm | {name: .name, num: .id, focused: ($mm.focused and $mm.activeWorkspace.id == .id), visible: ($mm.activeWorkspace.id == .id), urgent: false, output: .monitor, windows: .windows, tiled: ([$c[] | select(.workspace.id == $x.id and (.floating | not))] | length)}], focused: ($m | map(select(.focused))[0].name // \"\")}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    const map = {};
                    // focused or gone: no longer urgent
                    const live = r.ws.map(w => w.name);
                    root.urgentNames = root.urgentNames.filter(n => live.includes(n) && !r.ws.find(w => w.name === n)?.focused);
                    for (const w of r.ws) {
                        w.urgent = w.urgent || root.urgentNames.includes(w.name);
                        map[w.name] = w;
                    }
                    // reassigned only on a real change: the bar, backdrop and radio all re-evaluate on it
                    const key = JSON.stringify(map);
                    if (key !== root.lastKey) {
                        root.lastKey = key;
                        root.workspaces = map;
                    }
                    const sorted = r.ws.slice().sort((a, b) => root.niri && a.output !== b.output ? (a.output < b.output ? -1 : 1) : a.num - b.num).map(w => w.name);
                    if (JSON.stringify(sorted) !== JSON.stringify(root.names))
                        root.names = sorted;
                    if (r.focused)
                        root.focusedOutput = r.focused;
                } catch (e) {}
            }
        }
        onExited: {
            if (root.again) {
                root.again = false;
                running = true;
            }
        }
    }

    // niri: any event can move a workspace or a window, so each one (debounced) re-reads the state
    Process {
        running: root.niri
        command: ["niri", "msg", "--json", "event-stream"]
        stdout: SplitParser {
            onRead: line => debounce.restart()
        }
    }

    Connections {
        target: root.niri ? null : Hyprland
        function onRawEvent(ev): void {
            // focus and title changes don't matter here
            if (/^(workspace|focusedmon|createworkspace|destroyworkspace|moveworkspace|monitor|openwindow|closewindow|movewindow|changefloatingmode)/.test(ev.name))
                debounce.restart();
            else if (ev.name === "urgent") {
                urgentLookup.address = ev.data.startsWith("0x") ? ev.data : "0x" + ev.data;
                urgentLookup.running = true;
            }
        }
    }

    Process {
        id: urgentLookup
        property string address: ""
        command: ["sh", "-c", "hyprctl -j clients | jq -r --arg a \"$1\" '.[] | select(.address == $a) | .workspace.name'", "sh", address]
        stdout: StdioCollector {
            onStreamFinished: {
                const name = text.trim();
                if (name && !name.startsWith("special") && !root.urgentNames.includes(name) && !root.workspaces[name]?.focused) {
                    root.urgentNames = [...root.urgentNames, name];
                    root.refresh();
                }
            }
        }
    }

    // a burst of events (a monitor reconnecting) becomes one query
    Timer {
        id: debounce
        interval: 40
        onTriggered: root.refresh()
    }
}
