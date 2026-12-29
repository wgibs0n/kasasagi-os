pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The compositor's state for the bar (workspaces, focused monitor, window counts): one query pass through
// `niri msg --json`, refreshed on niri's event stream.
Singleton {
    id: root

    // name -> { name, num, focused, visible, urgent, output, windows, tiled, label, covered (niri) }; under niri `name` is
    // "<output>/<index>" (indexes repeat per monitor) and `label` the index the bar prints
    property var workspaces: ({})
    // a stable list of strings, so models don't rebuild their delegates
    property var names: []
    property string focusedOutput: ""
    // urgent until focused
    property var urgentNames: []

    // focus-monitor moves the pointer to the monitor's centre, so only when the workspace is on another one (a click
    // on a bar has already focused that bar's monitor; read at run time, the bar's copy may lag)
    function activate(name: string): void {
        const w = root.workspaces[name];
        if (w)
            Quickshell.execDetached(["sh", "-c", "[ \"$(niri msg --json focused-output | jq -r .name)\" = \"$1\" ] || niri msg action focus-monitor \"$1\"; niri msg action focus-workspace \"$2\"", "sh", w.output, String(w.num)]);
    }
    // what the bar prints for a workspace
    function label(name: string): string {
        return root.workspaces[name]?.label ?? name;
    }

    // the next / previous workspace on this output, wrapping (the wheel over the workspaces)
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
    // niri keeps empty workspaces (a spare at the bottom of each monitor); the bar shows the focused one and those
    // with windows, the drop-down terminal not counting. `covered`: the tiled columns fill the monitor's width (give
    // or take gaps up to 24 px), since niri's columns can leave the wallpaper showing beside them
    readonly property var niriQuery: ["sh", "-c", "{ niri msg --json workspaces; niri msg --json windows; niri msg --json outputs; } | jq -cs '.[0] as $w | .[1] as $c | .[2] as $o | ([$w[] | select(.is_focused)][0].output // \"\") as $fo | {ws: [$w[] | . as $x | select(.is_active or any($c[]; .workspace_id == $x.id and .app_id != \"scratchterm\")) | ([$c[] | select(.workspace_id == $x.id and (.is_floating | not))] | group_by(.layout.pos_in_scrolling_layout[0]) | map(map(.layout.tile_size[0]) | max)) as $cw | {covered: ((($cw | add) // 0) + (($cw | length) + 1) * 24 >= ($o[$x.output].logical.width // 1)), name: (if .name then .name else \"\\(.output)/\\(.idx)\" end), label: (.name // \"\\(.idx)\"), num: .idx, focused: .is_focused, visible: .is_active, urgent: .is_urgent, output: .output, windows: ([$c[] | select(.workspace_id == $x.id)] | length), tiled: ([$c[] | select(.workspace_id == $x.id and (.is_floating | not))] | length)}], focused: $fo}'"]
    property string lastKey: ""

    Process {
        id: query
        running: true
        command: root.niriQuery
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
                    const sorted = r.ws.slice().sort((a, b) => a.output !== b.output ? (a.output < b.output ? -1 : 1) : a.num - b.num).map(w => w.name);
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

    // niri's overview is open (the backdrop shows itself whole behind the zoomed-out workspaces)
    property bool overview: false

    // any event can move a workspace or a window, so each one (debounced) re-reads the state
    Process {
        running: true
        command: ["niri", "msg", "--json", "event-stream"]
        stdout: SplitParser {
            onRead: line => {
                if (line.includes("OverviewOpenedOrClosed")) {
                    try {
                        root.overview = JSON.parse(line).OverviewOpenedOrClosed.is_open === true;
                    } catch (e) {}
                    return;
                }
                debounce.restart();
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
