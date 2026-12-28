import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// Keybind cheat sheet (Super+F1, `qs ipc call cheatsheet toggle`): a keyboard schematic (`binds`, `rows`, `extras`),
// every bound key outlined with what it does; Tab or a click on Shift / Ctrl flips the layer, hovering a key lists its
// bindings. Written by hand from hypr/hyprland.lua, with niri's differences (niri/config.kdl) in `niriBinds`: update
// them when the binds change.
Scope {
    id: root
    property bool open: false
    // 0 Super, 1 Super+Shift, 2 Super+Ctrl, 3 the panels' manual page (`panels`)
    property int layer: 0
    readonly property var layers: [["SUPER", "s"], ["SUPER + SHIFT", "ss"], ["SUPER + CTRL", "sc"], ["PANELS", "p"]]
    readonly property bool panelsPage: layer === 3
    readonly property color layerInk: layer === 3 ? Theme.accent : layer === 2 ? Theme.warn : layer === 1 ? Theme.fg : Theme.cyan
    // the panel shown on the PANELS page
    property int panel: 0
    property string hovered: ""

    IpcHandler {
        target: "cheatsheet"
        function toggle(): void {
            root.open = !root.open;
        }
    }

    onOpenChanged: if (open) {
        Sound.play("click");
        layer = 0;
        hovered = "";
    }

    // the PANELS page: each panel as a photographed plate (manual/<shot>.png, taken by tools/panel-shots.sh) beside a
    // key table grouped by part, as a computer manual prints it. Written by hand from the panels, like `binds`:
    // [part, [[keys, what they do], ...]]
    readonly property var panels: Compositor.niri ? allPanels.filter(p => !p.hyprOnly) : allPanels
    readonly property var allPanels: [
        { name: "SIGNAL", open: "SUPER M", shot: "signal", parts: [
            ["STATION DIAL", [["J K", "SELECT A STATION"], ["ENTER", "TUNE IN"]]],
            ["TAPE DECK", [["T", "OPEN THE TAPE DECK"], ["H", "BACK"], ["/", "SEARCH"], ["A", "SORT"]]],
            ["VIEW", [["C", "CHANGE THE VIEW"]]],
            ["TRANSPORT", [["P", "PAUSE"], [", .", "PREVIOUS / NEXT TRACK"]]]] },
        { name: "MIXER", open: "SUPER CTRL A", shot: "mixer", parts: [
            ["SLIDERS", [["TAB", "NEXT SLIDER"], ["J K", "LEVEL"]]],
            ["DEVICE", [["H L", "CHANGE DEVICE"]]],
            ["TRANSPORT", [["P", "PLAY / PAUSE"], [", .", "PREVIOUS / NEXT TRACK"]]],
            ["MUTE", [["M", "MUTE"]]]] },
        { name: "NETWORK", open: "SUPER CTRL N", shot: "network", parts: [
            ["LINK LAMPS", [["H L", "PICK A LAMP"], ["ENTER", "SWITCH IT"]]],
            ["WI-FI LIST", [["J K", "PICK A NETWORK"], ["ENTER", "CONNECT"]]],
            ["FOOTER", [["R", "RESCAN"], ["S", "OPEN NMTUI"]]]] },
        { name: "BLUETOOTH", open: "SUPER CTRL T", shot: "bluetooth", parts: [
            ["ADAPTER", [["O", "POWER ON / OFF"]]],
            ["SLOTS", [["H J K L", "PICK A DEVICE"], ["ENTER", "CONNECT"]]],
            ["SLOT", [["X", "FORGET"]]]] },
        { name: "BATTERY", open: "SUPER CTRL B", shot: "battery", parts: [
            ["CONTROLS", [["J K", "PICK A CONTROL"], ["ENTER", "USE"]]],
            ["SETTING", [["H L", "ADJUST"]]]] },
        { name: "CALENDAR", open: "SUPER CTRL C", shot: "calendar", parts: [
            ["MONTH", [["H L", "DAY"], ["J K", "WEEK"], ["TAB", "MONTH"]]],
            ["INBOX", [["T", "OPEN THE INBOX"], ["J K", "PICK A MESSAGE"], ["ENTER", "COPY"], ["C", "CLEAR"]]]] },
        { name: "SWITCHER", open: "SUPER TAB", shot: "switcher", hyprOnly: true, parts: [
            ["SITE PLAN", [["H J K L", "MOVE"], ["ENTER", "JUMP"], ["TAB", "LEVEL"]]],
            ["FILTER", [["/", "FILTER"]]],
            ["WINDOW", [["X", "CLOSE"], ["M", "SEND / MARK"], ["'", "GO TO MARK"]]]] },
        { name: "DISPLAYS", open: "SUPER SHIFT D", shot: "displays", hyprOnly: true, parts: [
            ["MONITORS", [["H J K L", "PICK"], ["ENTER", "LIFT"]]],
            ["LIFTED", [["R", "ROTATE"], ["M N", "MODE"], ["+ -", "SCALE"]]],
            ["APPLY", [["A", "APPLY"]]]] }
    ]
    // key -> { s: [short, long] for Super+key, ss: for Super+Shift+key }
    readonly property var binds: ({
        "ESC": { s: ["LOCK", "Lock the screen (also Super+Ctrl+L)"] },
        // Super+Ctrl: the bar's panels, opened holding the keyboard
        "C": { ss: ["RELOAD", "Reload the Hyprland config and restart the shell"],
            sc: ["CALENDAR", "Calendar and inbox. H L a day, J K a week, Tab / Shift+Tab a month; T to the inbox: J K the messages, Enter unfolds and copies one, C clears them"] },
        "A": { s: ["PSEUDO", "Pseudotile the window"], ss: ["MARK UP", "Screenshot an area and annotate it"],
            sc: ["MIXER", "Audio mixer. Tab / Shift+Tab a slider, J K its volume, H L its device, M mute; P play / pause, , and . previous / next"] },
        "T": { sc: ["BLUETOOTH", "Bluetooth. H J K L through the devices, Enter connects / disconnects (pairs a nearby one), X forgets, O the adapter on / off"] },
        "N": { s: ["FILES", "File manager (Yazi)"],
            sc: ["NETWORK", "Network. H L the link lamps (Enter flips one), J K down the Wi-Fi list (Enter connects or disconnects), R rescans, S settings"] },
        "B": { s: ["SPLIT →", "Next window opens to the right"],
            sc: ["BATTERY", "Battery and display. J K through the controls (corner brackets), Enter uses one, H L adjusts it"] },
        "W": { s: ["GROUP", "Group windows as tabs (Super+Alt+H J K L pulls a neighbour in, Super+S next tab)"], ss: ["UNGROUP", "Take the window out of its group"],
            sc: ["WIREGUARD", "WireGuard: the selected tunnel up / down"] },
        "X": { s: ["SCRATCH", "Show the scratchpad"], ss: ["→ SCR", "Send the window to the scratchpad"] },
        "L": { s: ["FOCUS →", "Focus the window to the right"], ss: ["MOVE →", "Move the window right"], sc: ["LOCK", "Lock the screen"] },
        // no Super needed: same on both layers
        "PRINT": { s: ["SCREEN", "Screenshot of the whole monitor (no Super needed)"], ss: ["SCREEN", "Screenshot of the whole monitor (no Super needed)"] },
        "F1": { s: ["KEYS", "This key map"] },
        "TAB": { s: ["SWITCH", "Window switcher: the site plan (H J K L, Enter, / filter, X, M, ' marks)"], ss: ["PREV", "Flip to the previous window"] },
        "-": { s: ["VOL −", "Volume down"], ss: ["BRT −", "Brightness down"] },
        "+": { s: ["VOL +", "Volume up (to 150%)"], ss: ["BRT +", "Brightness up"] },
        "Q": { s: ["EINGRIFF", "Quick actions on the focused window: close, kill, mute, float, fullscreen, stash"], ss: ["CLOSE", "Close the window"] },
        "E": { s: ["SPLIT", "Toggle the split direction"], ss: ["POWER", "Power menu (hold Enter to run)"] },
        "R": { s: ["RESIZE", "Resize mode: H J K L or arrows, Enter / Esc to leave"], ss: ["REC", "Start / stop a screen recording"] },
        "I": { s: ["MONITOR", "Monitoring: the instrument rack"] },
        "S": { s: ["TAB →", "Next tab in the group"], ss: ["SHOT", "Screenshot an area (copied and saved)"],
            sc: ["MAP", "Replika's backdrop: the city or the mountain range"] },
        "D": { s: ["LAUNCH", "App launcher"],
            ss: ["DISPLAYS", "Display organizer: H J K L pick a monitor, Enter lifts it (H J K L a cell of 320 px, Shift 10 px, R rotate, M / N resolution, + / - scale, Enter puts it down); A applies, Enter keeps"] },
        "F": { s: ["FULL", "Fullscreen"] },
        "H": { s: ["FOCUS ←", "Focus the window to the left"], ss: ["MOVE ←", "Move the window left"] },
        "J": { s: ["FOCUS ↓", "Focus the window below"], ss: ["MOVE ↓", "Move the window down"] },
        "K": { s: ["FOCUS ↑", "Focus the window above"], ss: ["MOVE ↑", "Move the window up"] },
        "ENTER": { s: ["TERM", "Terminal (kitty)"] },
        "Z": { s: ["DROP", "Drop-down terminal"] },
        "V": { s: ["SPLIT ↓", "Next window opens below"], ss: ["CLIP", "Clipboard history"] },
        "M": { s: ["SIGNAL", "SIGNAL radio. J K stations, Enter tunes, T the tape (J K / Enter / H back, / search, A sort), C spectrum / transcript / cover, P pause, , . tracks"] },
        "<": { s: ["WS ←", "Previous workspace on this monitor (wraps around)"] },
        ">": { s: ["WS →", "Next workspace on this monitor (wraps around)"] },
        "P": { s: ["ICE", "Arm / disarm ICE (intrusion countermeasures: all alarms)"] },
        "SPACE": { ss: ["FLOAT", "Float / tile the window"] },
        "←": { s: ["FOCUS", "Focus by arrow"], ss: ["MOVE", "Move the window by arrow"] },
        "↓": { s: ["FOCUS", "Focus by arrow"], ss: ["MOVE", "Move the window by arrow"] },
        "↑": { s: ["FOCUS", "Focus by arrow"], ss: ["MOVE", "Move the window by arrow"] },
        "→": { s: ["FOCUS", "Focus by arrow"], ss: ["MOVE", "Move the window by arrow"] }
    })
    // what changes under niri (config.kdl): per key, the layers it binds differently; null where niri binds nothing
    readonly property var niriBinds: ({
        "C": { ss: ["SHELL", "Restart the shell (niri reloads its own config on save)"] },
        "A": { s: ["CENTER", "Center the column"] },
        "B": { s: ["EXPEL", "Take the window out of its column"] },
        "V": { s: ["STACK", "Stack the window into the column on its left"] },
        "E": { s: ["HEIGHT", "Next window height (presets)"] },
        "R": { s: ["WIDTH", "Next column width: 1/3, 1/2, 2/3, full"] },
        "W": { s: ["TABS", "Show the column as tabs (Super+S next tab, Super+Alt+H / L pulls a neighbour in or out)"],
            ss: ["EXPEL", "Take the window out of its column"] },
        "S": { s: ["TAB ↓", "Next window in the column, wrapping"] },
        "F": { ss: ["WIDE", "Maximize the column"] },
        "X": { s: null, ss: ["PARK", "Park the window on the empty workspace at the bottom (find it in the overview)"] },
        "D": { ss: null },
        "TAB": { s: ["OVERVIEW", "The overview: every workspace and window"], ss: ["PREV", "The previous window"] },
        "H": { s: ["COL ←", "Focus the column to the left"], ss: ["MOVE ←", "Move the column left"] },
        "L": { s: ["COL →", "Focus the column to the right"], ss: ["MOVE →", "Move the column right"] },
        "J": { s: ["DOWN", "The window below, then the workspace below"], ss: ["MOVE ↓", "Move the window down, then to the workspace below"] },
        "K": { s: ["UP", "The window above, then the workspace above"], ss: ["MOVE ↑", "Move the window up, then to the workspace above"] },
        "<": { s: ["WS ↑", "The workspace above on this monitor"] },
        ">": { s: ["WS ↓", "The workspace below on this monitor"] }
    })
    // under niri the extras: no Alt-drag, no right-drag resize
    readonly property var niriExtras: ({
        "SUPER + DRAG": ["SUPER + DRAG", "Move a window", "MOVE"],
        "SUPER + R-DRAG": null,
        "SUPER + WHEEL": ["SUPER + WHEEL", "Column width (Shift: window height)", "SIZE"]
    })
    readonly property var shownExtras: Compositor.niri ? extras.map(x => x[0] in niriExtras ? niriExtras[x[0]] : x).filter(x => x) : extras
    // the number row: 0 is the tenth workspace
    function bindOf(k) {
        if (/^[0-9]$/.test(k)) {
            const n = k === "0" ? 10 : Number(k);
            return { s: ["WS " + n, "Go to workspace " + n], ss: ["→ " + n, "Send the " + (Compositor.niri ? "column" : "window") + " to workspace " + n] };
        }
        const b = binds[k] ?? null;
        const d = Compositor.niri ? niriBinds[k] : undefined;
        if (!d)
            return b;
        const m = Object.assign({}, b ?? {}, d);
        for (const l in m)
            if (m[l] === null)
                delete m[l];
        return Object.keys(m).length ? m : null;
    }

    // rows of [label, width in key units]
    readonly property var rows: [
        [["ESC", 1.25], ["F1", 1], ["", 0.5], ["PRINT", 1.25]],
        [["1", 1], ["2", 1], ["3", 1], ["4", 1], ["5", 1], ["6", 1], ["7", 1], ["8", 1], ["9", 1], ["0", 1], ["-", 1], ["+", 1]],
        [["TAB", 1.5], ["Q", 1], ["W", 1], ["E", 1], ["R", 1], ["T", 1], ["Y", 1], ["U", 1], ["I", 1], ["O", 1], ["P", 1]],
        [["CAPS", 1.75], ["A", 1], ["S", 1], ["D", 1], ["F", 1], ["G", 1], ["H", 1], ["J", 1], ["K", 1], ["L", 1], ["ENTER", 1.75]],
        [["SHIFT", 2.25], ["Z", 1], ["X", 1], ["C", 1], ["V", 1], ["B", 1], ["N", 1], ["M", 1], ["<", 1], [">", 1], ["", 0.5], ["↑", 1]],
        [["CTRL", 1.25], ["SUPER", 1.25], ["ALT", 1.25], ["SPACE", 4.5], ["", 2.5], ["←", 1], ["↓", 1], ["→", 1]]
    ]
    // binds off the keyboard, shown when nothing is hovered: [key, what it does, Replika's short callout]
    readonly property var extras: [
        ["PRINT", "Screenshot of the whole monitor", "SCREENSHOT"],
        ["VOL ± / MUTE", "Volume (up to 150%), mute; mic mute", "VOLUME"],
        ["BRIGHT ±", "Brightness", "BRIGHTNESS"],
        ["PLAY / NEXT / PREV", "Media keys", "MEDIA"],
        ["SUPER + DRAG", "Move a window (Alt works too)", "MOVE"],
        ["SUPER + R-DRAG", "Resize a window", "RESIZE"],
        ["SUPER + WHEEL", "Resize: width (Shift: height)", "SIZE"]
    ]

    Overlay {
        screen: Theme.focusedScreen
        visible: root.open
        layerName: "qs-cheatsheet"
        color: Theme.scrim

        // keys via a focused item, not Shortcuts: Qt 6.12 crashes tearing those down
        Item {
            id: keyCatcher
            focus: true
            Keys.onPressed: e => {
                if (e.key === Qt.Key_Escape && root.open) {
                    root.open = false;
                    e.accepted = true;
                } else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) {
                    const back = e.key === Qt.Key_Backtab || e.modifiers & Qt.ShiftModifier;
                    const n = root.layers.length;
                    root.layer = (root.layer + (back ? n - 1 : 1)) % n;
                    Sound.play("tick");
                    e.accepted = true;
                } else if (root.panelsPage && [Qt.Key_J, Qt.Key_K, Qt.Key_Down, Qt.Key_Up].includes(e.key)) {
                    const d = e.key === Qt.Key_J || e.key === Qt.Key_Down ? 1 : -1;
                    root.panel = (root.panel + d + root.panels.length) % root.panels.length;
                    Sound.play("tick");
                    e.accepted = true;
                }
            }
            Connections {
                target: root
                function onOpenChanged() {
                    if (root.open)
                        Qt.callLater(() => keyCatcher.forceActiveFocus());
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.open = false
        }

        Item {
            id: win
            anchors.centerIn: parent
            readonly property int unit: 50
            readonly property int gap: 5
            // the PANELS page grows to show its plates at their own size (the bar's panels are up to about 660 x 530 px)
            // with the key table beside them
            readonly property real pageW: root.panelsPage ? Math.max(board.width + 24 + detail.width, 250 + 700 + 40 + 300) : board.width + 24 + detail.width
            readonly property real pageH: root.panelsPage ? Math.max(board.height, 640) : board.height
            width: pageW + 22 * 2
            height: 28 + 20 + pageH + 20 + 34
            MouseArea {
                anchors.fill: parent
            }

            // a window: the frame lit, the shadow in the frame's resting colour
            HatchShadow { color: Theme.accent }
            ChamferFrame {
                id: frame
                anchors.fill: parent
                cut: 0
                fill: Theme.bg
                strokeWidth: 0
            }
            WindowFrame { anchors.fill: parent }

            Rectangle {
                x: 2
                y: 2
                width: parent.width - 4
                height: 26
                // no band: the title as text, TITLE >
                color: "transparent"

                TitlePill {
                    id: sheetTitle
                    boxed: false
                    textColor: Theme.fg
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Key map"
                }
                WindowChevron {
                    anchors.left: sheetTitle.right
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                }
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Repeater {
                        model: root.layers
                        Rectangle {
                            required property var modelData
                            required property int index
                            readonly property bool chosen: root.layer === index
                            width: layerText.implicitWidth + 14
                            height: 18
                            color: chosen ? Theme.fg : "transparent"
                            border.width: 1
                            border.color: chosen ? Theme.fg : Theme.accent
                            BarText {
                                id: layerText
                                anchors.centerIn: parent
                                text: modelData[0]
                                color: parent.chosen ? Theme.bg : Theme.accent
                                font.pixelSize: Theme.textMicro
                                font.family: Theme.face(Theme.textMicro)
                                font.letterSpacing: 1
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.layer = index
                            }
                        }
                    }
                }
            }

            Column {
                id: board
                visible: !root.panelsPage
                x: 22
                y: 28 + 20
                spacing: win.gap
                Repeater {
                    model: root.rows
                    Row {
                        required property var modelData
                        required property int index
                        spacing: win.gap
                        bottomPadding: index === 0 ? 8 : 0
                        Repeater {
                            model: modelData
                            Key {
                                required property var modelData
                                label: modelData[0]
                                units: modelData[1]
                            }
                        }
                    }
                }
            }

            Rectangle {
                id: detail
                visible: !root.panelsPage
                x: board.x + board.width + 24
                y: board.y
                width: 290
                height: board.height
                color: Theme.well
                border.width: 1
                border.color: Theme.border

                readonly property var b: root.hovered ? root.bindOf(root.hovered) : null

                // Replika sets the pane as a manual page: an X68000 manual's big kanji header over a heavy rule, Sinclair
                // QL numbered sections (one per layer) in the mono face, and the off-keyboard binds as leader-dot callouts
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        RowLayout {
                            spacing: 10
                            Text {
                                text: "鍵盤"
                                color: Theme.fg
                                font.family: Theme.fontCjk
                                font.pixelSize: Theme.textFigure
                                font.weight: Font.Medium
                            }
                            ColumnLayout {
                                Layout.alignment: Qt.AlignBottom
                                Layout.bottomMargin: 2
                                spacing: 1 // raw: 1 px hairline gaps between the bars
                                BarText {
                                    text: "Key map"
                                    color: Theme.muted
                                    font.pixelSize: Theme.textMicro
                                    font.family: Theme.face(Theme.textMicro)
                                    font.letterSpacing: 2
                                }
                                BarText {
                                    text: root.layers[root.layer][0]
                                    color: root.layerInk
                                    font.pixelSize: Theme.textBody
                                    font.family: Theme.face(Theme.textBody)
                                    font.letterSpacing: 1
                                }
                            }
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 2
                            color: Theme.fg
                        }
                    }

                    RowLayout {
                        visible: root.hovered !== ""
                        spacing: 10
                        Rectangle {
                            implicitWidth: Math.max(40, hoverCap.implicitWidth + 16)
                            implicitHeight: 36
                            color: Theme.dim
                            border.width: 1
                            border.color: Theme.fg
                            BarText {
                                id: hoverCap
                                anchors.centerIn: parent
                                text: root.hovered
                                color: Theme.fg
                                font.pixelSize: Theme.textReadout
                                font.family: Theme.face(Theme.textReadout)
                            }
                        }
                        BarText {
                            text: detail.b ? "" : "Not bound"
                            color: Theme.border
                            font.pixelSize: Theme.textBody
                            font.family: Theme.face(Theme.textBody)
                            font.letterSpacing: 1
                        }
                    }
                    Repeater {
                        model: root.hovered && detail.b ? [["SUPER", detail.b.s, Theme.cyan], ["SUPER + SHIFT", detail.b.ss, Theme.fg], ["SUPER + CTRL", detail.b.sc, Theme.warn]].filter(r => r[1]) : []
                        ColumnLayout {
                            id: sect
                            required property var modelData
                            // the section's number, from the layer (1 Super, 2 Super+Shift, 3 Super+Ctrl)
                            readonly property int num: root.layers.findIndex(l => l[0] === modelData[0]) + 1
                            Layout.fillWidth: true
                            spacing: 2
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                BarText {
                                    Layout.preferredWidth: 22
                                    text: sect.num + "."
                                    color: modelData[2]
                                    font.pixelSize: Theme.textBody
                                    font.family: Theme.face(Theme.textBody)
                                    font.weight: Font.Bold
                                }
                                BarText {
                                    text: root.hovered === "PRINT" ? "Print" : modelData[0] + " + " + root.hovered
                                    color: modelData[2]
                                    font.pixelSize: Theme.textBody
                                    font.family: Theme.face(Theme.textBody)
                                    font.letterSpacing: 1
                                }
                                // the QL manual's rule running out from a section heading
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.leftMargin: 8
                                    Layout.alignment: Qt.AlignVCenter
                                    implicitHeight: 1
                                    color: Theme.dim
                                }
                            }
                            BarText {
                                Layout.fillWidth: true
                                Layout.leftMargin: 24
                                text: modelData[1][1]
                                color: Theme.fg
                                font.family: Theme.face(Theme.textBody)
                                font.capitalization: Font.MixedCase
                                font.pixelSize: Theme.textBody
                                wrapMode: Text.WordWrap
                            }
                        }
                    }

                    BarText {
                        visible: root.hovered === ""
                        text: "0.  Off the keyboard"
                        color: Theme.cyan
                        font.pixelSize: Theme.textBody
                        font.family: Theme.face(Theme.textBody)
                        font.letterSpacing: 2
                    }
                    // X68000 leader-dot callouts, the key, dots, what it does
                    Repeater {
                        model: root.hovered === "" ? root.shownExtras : []
                        RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.leftMargin: 24
                            spacing: 4
                            BarText {
                                text: modelData[0]
                                color: Theme.fg
                                font.pixelSize: Theme.textBody
                                font.family: Theme.face(Theme.textBody)
                                font.letterSpacing: 1
                            }
                            Item {
                                Layout.fillWidth: true
                                implicitHeight: dots.implicitHeight
                                clip: true
                                BarText {
                                    id: dots
                                    anchors.right: parent.right
                                    text: ". ".repeat(40)
                                    color: Theme.border
                                    font.pixelSize: Theme.textBody
                                    font.family: Theme.face(Theme.textBody)
                                }
                            }
                            BarText {
                                text: modelData[2]
                                color: Theme.muted
                                font.pixelSize: Theme.textBody
                                font.family: Theme.face(Theme.textBody)
                                font.letterSpacing: 1
                            }
                        }
                    }
                    Item {
                        Layout.fillHeight: true
                        Layout.fillWidth: true
                    }
                }
            }

            // Replika's PANELS page, in the board's and the detail pane's place
            Item {
                id: manual
                visible: root.panelsPage
                x: board.x
                y: board.y
                width: win.pageW
                height: win.pageH
                readonly property var p: root.panels[root.panel]
                // the figure takes its photograph's size and shape (shrunk to fit, never enlarged). The key table sits
                // beside it; a figure too wide for that (the switcher, the displays) gets the table under its caption
                readonly property int artX: 250
                readonly property int artY: 44
                readonly property int capH: 30
                readonly property int tableGap: 40
                readonly property int tableMin: 300
                readonly property bool shotReady: shot.status === Image.Ready
                readonly property real srcW: shotReady ? shot.implicitWidth : 360
                readonly property real srcH: shotReady ? shot.implicitHeight : 240
                readonly property bool side: srcW <= width - artX - tableGap - tableMin
                // beside a figure the table keeps its own width and the pair sits centred in the page; a wide figure is
                // centred over the full-width table
                readonly property real figX: side ? artX + Math.max(0, Math.round((width - artX - plate.width - tableGap - tableMin) / 2)) : artX + Math.max(0, Math.round((width - artX - plate.width) / 2))
                readonly property real plateScale: side ? Math.min(1, (width - artX - tableGap - tableMin) / srcW, (height - artY - capH) / srcH) : Math.min(1, (width - artX) / srcW, (height - artY - capH - table.height - 8) / srcH)

                // left: the contents
                ColumnLayout {
                    width: 214
                    spacing: 4
                    RowLayout {
                        spacing: 10
                        Text {
                            text: "パネル"
                            color: Theme.fg
                            font.family: Theme.fontCjk
                            font.pixelSize: Theme.textFigure
                            font.weight: Font.Medium
                        }
                        BarText {
                            Layout.alignment: Qt.AlignBottom
                            Layout.bottomMargin: 4
                            text: "Contents"
                            color: Theme.muted
                            font.pixelSize: Theme.textMicro
                            font.family: Theme.face(Theme.textMicro)
                            font.letterSpacing: 2
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.bottomMargin: 6
                        implicitHeight: 2
                        color: Theme.fg
                    }
                    Repeater {
                        model: root.panels
                        Rectangle {
                            id: entry
                            required property var modelData
                            required property int index
                            readonly property bool chosen: index === root.panel
                            Layout.fillWidth: true
                            implicitHeight: 24
                            color: chosen ? Theme.accent : "transparent"
                            BarText {
                                x: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: (entry.index + 1) + ".  " + entry.modelData.name
                                color: entry.chosen ? Theme.black : Theme.fg
                                font.pixelSize: Theme.textBody
                                font.family: Theme.face(Theme.textBody)
                                font.bold: entry.chosen
                            }
                            BarText {
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                text: entry.modelData.open
                                color: entry.chosen ? Theme.black : Theme.muted
                                font.pixelSize: Theme.textMicro
                                font.family: Theme.face(Theme.textMicro)
                            }
                            HoverHandler {
                                onHoveredChanged: if (hovered && root.panel !== entry.index) {
                                    root.panel = entry.index;
                                    Sound.play("tick");
                                }
                            }
                        }
                    }
                }

                // the figure's heading
                Row {
                    x: manual.figX
                    y: 4
                    spacing: 12
                    BarText {
                        text: (root.panel + 1) + "."
                        color: Theme.accent
                        font.pixelSize: Theme.textLarge
                        font.family: Theme.face(Theme.textLarge)
                        font.bold: true
                    }
                    BarText {
                        text: manual.p.name
                        color: Theme.fg
                        font.pixelSize: Theme.textLarge
                        font.family: Theme.face(Theme.textLarge)
                    }
                }

                // the plate: the panel's photograph, framed, or a note where it hasn't been taken
                Item {
                    id: plate
                    x: manual.figX
                    y: manual.artY
                    width: Math.round(manual.srcW * manual.plateScale)
                    height: Math.round(manual.srcH * manual.plateScale)
                    Image {
                        id: shot
                        anchors.fill: parent
                        source: Qt.resolvedUrl("manual/" + manual.p.shot + ".png")
                        fillMode: Image.Stretch
                        smooth: true
                        mipmap: true
                    }
                    // the picture as painted: the plate itself
                    readonly property real pw: width
                    readonly property real ph: height
                    Rectangle {
                        width: plate.pw
                        height: plate.ph
                        color: "transparent"
                        border.width: 1
                        border.color: Theme.border
                    }
                    BarText {
                        visible: shot.status !== Image.Ready
                        x: 12
                        y: 12
                        width: plate.pw - 24
                        wrapMode: Text.WordWrap
                        text: "NO PLATE\nRUN TOOLS/PANEL-SHOTS.SH"
                        color: Theme.border
                        font.pixelSize: Theme.textBody
                        font.family: Theme.face(Theme.textBody)
                        font.letterSpacing: 1
                    }
                }

                // the figure's caption, as the manual prints it
                BarText {
                    id: caption
                    x: plate.x
                    y: plate.y + plate.height + 8
                    width: plate.width
                    elide: Text.ElideRight
                    text: "Fig. " + (root.panel + 1) + "   " + manual.p.name + " (" + manual.p.open + ")"
                    color: Theme.muted
                    font.pixelSize: Theme.textMicro
                    font.family: Theme.face(Theme.textMicro)
                    font.letterSpacing: 2
                }

                // the key table: a heading per part, then each key, a dotted leader, what it does
                Flow {
                    id: table
                    x: manual.side ? plate.x + plate.width + manual.tableGap : manual.artX
                    y: manual.side ? manual.artY : caption.y + manual.capH - 8
                    width: manual.side ? manual.tableMin : manual.width - manual.artX
                    spacing: 16
                    readonly property real blockW: manual.side ? width : Math.floor((width - 2 * spacing) / 3)
                    Repeater {
                        model: manual.p.parts
                        Column {
                            id: part
                            required property var modelData
                            width: table.blockW
                            spacing: 4
                            BarText {
                                text: part.modelData[0]
                                color: Theme.accent
                                font.pixelSize: Theme.textBody
                                font.family: Theme.face(Theme.textBody)
                                font.bold: true
                                font.letterSpacing: 2
                            }
                            Rectangle {
                                width: parent.width
                                height: 1
                                color: Theme.border
                            }
                            Repeater {
                                model: part.modelData[1]
                                // the key map's own leader dots (its off-keyboard binds): key, dots, what it does
                                RowLayout {
                                    id: line
                                    required property var modelData
                                    width: part.width
                                    spacing: 4
                                    BarText {
                                        text: line.modelData[0]
                                        color: Theme.fg
                                        font.pixelSize: Theme.textBody
                                        font.family: Theme.face(Theme.textBody)
                                        font.letterSpacing: 1
                                    }
                                    Item {
                                        Layout.fillWidth: true
                                        implicitHeight: lineDots.implicitHeight
                                        clip: true
                                        BarText {
                                            id: lineDots
                                            anchors.right: parent.right
                                            text: ". ".repeat(60)
                                            color: Theme.border
                                            font.pixelSize: Theme.textBody
                                            font.family: Theme.face(Theme.textBody)
                                        }
                                    }
                                    BarText {
                                        text: line.modelData[1]
                                        color: Theme.muted
                                        font.pixelSize: Theme.textBody
                                        font.family: Theme.face(Theme.textBody)
                                        font.letterSpacing: 1
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Row {
                anchors.left: parent.left
                anchors.leftMargin: 24
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 8
                // a soft-key row, the boxes close together
                spacing: 6
                KeyCap { key: root.panelsPage ? "J K" : "HOVER"; label: root.panelsPage ? "PANEL" : "DETAILS" }
                KeyCap { key: "TAB"; label: "LAYER" }
                KeyCap { key: "ESC"; label: "CLOSE" }
            }
        }
    }

    // outlined when bound on the shown layer; modifiers filled grey
    component Key: Rectangle {
        id: key
        property string label: ""
        property real units: 1
        readonly property var bind: root.bindOf(label)
        readonly property var shown: bind ? bind[root.layers[root.layer][1]] : null
        readonly property bool modifier: ["SHIFT", "SUPER", "CTRL", "ALT", "CAPS"].includes(label)
        readonly property bool held: (label === "SUPER") || (label === "SHIFT" && root.layer === 1) || (label === "CTRL" && root.layer === 2)

        width: Math.round(units * win.unit + (units - 1) * win.gap)
        height: win.unit
        visible: label !== "" || true
        color: label === "" ? "transparent" : held ? Theme.fg : modifier ? Theme.dim : Theme.well
        border.width: label === "" ? 0 : shown ? 1 : 1
        border.color: hover.hovered && label !== "" ? Theme.fg : shown ? root.layerInk : Theme.dim
        opacity: label === "" ? 0 : 1

        // Replika prints the keys that have one with their keyboard legend (KeyGlyph), the rest with their name
        readonly property string legend: ({
            "TAB": "tab", "CAPS": "caps", "ENTER": "return", "SHIFT": "shift",
            "←": "left", "↑": "up", "↓": "down", "→": "right"
        })[label] ?? ""
        // Replika greys an unbound key the Lisa way: its legend in full ink under a 1-bit 50% checker of the key's own
        // colour (`dither`), not a flat grey
        readonly property bool dimmed: !key.shown && !key.held && !key.modifier && key.label !== ""
        readonly property color ink: key.held ? Theme.bg : key.shown || key.dimmed ? Theme.fg : Theme.muted
        // a word on the key (ESC, TAB) set smaller than a letter
        readonly property bool word: key.label.length > 2
        BarText {
            visible: !key.legend
            x: 5
            y: 3
            text: key.label
            color: key.ink
            font.pixelSize: key.word ? Theme.textMicro : Theme.textBody
            font.family: Theme.face(key.word ? Theme.textMicro : Theme.textBody)
        }
        KeyGlyph {
            visible: !!key.legend
            x: 5
            y: 5
            glyph: key.legend
            size: Theme.textBody
            weight: 1.7
            color: key.ink
        }
        Canvas {
            id: dither
            visible: key.dimmed
            x: 1
            y: 1
            width: parent.width - 2
            height: 22
            readonly property color face: key.color
            onFaceChanged: requestPaint()
            onVisibleChanged: if (visible) requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                ctx.fillStyle = String(face);
                for (let y = 0; y < height; y++)
                    for (let x = y % 2; x < width; x += 2)
                        ctx.fillRect(x, y, 1, 1);
            }
        }
        BarText {
            visible: !!key.shown
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 4
            x: 4
            width: parent.width - 8
            text: key.shown ? key.shown[0] : ""
            color: root.layerInk
            font.pixelSize: Theme.textMicro
            font.family: Theme.face(Theme.textMicro)
            font.letterSpacing: 0.5
            elide: Text.ElideRight
        }

        HoverHandler {
            id: hover
            enabled: key.label !== ""
            onHoveredChanged: {
                if (hovered)
                    root.hovered = key.label;
                else if (root.hovered === key.label)
                    root.hovered = "";
            }
        }
        TapHandler {
            enabled: key.label === "SHIFT" || key.label === "CTRL"
            onTapped: {
                const to = key.label === "SHIFT" ? 1 : 2;
                root.layer = root.layer === to ? 0 : to;
            }
        }
    }
}
