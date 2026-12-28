import QtQuick
import Quickshell
import Quickshell.Wayland

// A bar item's panel, drawn as a window on the status line's cell grid: a 1 px frame with the title written into its
// top line and [x] at the right of it, the keys along the bottom line. It opens under the item (`centered` for
// mid-screen); drag it by the top line and it stays there for the session (Panels.spots). Esc, [x] or a click outside
// closes it.
//   DropPanel {
//       open: root.open; title: "Network"; anchorItem: <bar item>
//       panelWidth: 340; panelHeight: content.implicitHeight + 24
//       onCloseRequested: root.open = false
//       onHoverRequest: want => root.open = want
//       <content>
//   }
// Keyboard: J / K walk the NavSpots inside, Enter / Space activate, H / L adjust; a panel's own keys come via
// keyPressed first.
Item {
    id: dp

    property bool open: false
    property Item anchorItem: null
    property real panelWidth: 340
    // content height, below the title
    property real panelHeight: 200
    property bool centered: false
    // dims the screen behind it (the power menu)
    property bool dim: false
    property bool dismissOnOutsideClick: true
    // opens on hover of the trigger or the window
    property bool hoverOpen: true
    property bool hoverWant: false
    signal hoverRequest(bool want)
    property int keyboardFocus: WlrKeyboardFocus.OnDemand
    default property alias content: body.data
    signal closeRequested
    // panel keys go here, not to Shortcut items: Qt 6.12 crashes tearing a Shortcut down on every exit or reload.
    // Esc closes unless a handler accepts it
    signal keyPressed(var event)

    property string title: ""
    // the frame's top and bottom lines are a row of the cell grid each (Theme.row), the title and keys written in them
    readonly property int titleHeight: Theme.row
    readonly property int contentTop: titleHeight + 4
    readonly property int footHeight: Theme.row
    // the keys written in the bottom line
    property string keys: "esc close  j k move  enter pick"
    // the frame: the line grey at rest, accent while the pointer is over the window or it holds the keys
    property color frameColor: Theme.border
    property color frameHover: Theme.accent
    property color surfaceColor: Theme.bg

    // the panel's name in Panels (its keybind)
    readonly property string tabKey: ({ Monitoring: "status", Calendar: "calendar", Signal: "media", Mixer: "audio",
            Bluetooth: "bluetooth", Network: "network", Battery: "battery" })[title] ?? ""

    // opened by its keybind (Panels.keyed): takes the keyboard and puts the cursor on the first control
    property bool keyOpened: false
    readonly property bool viaKeys: open && keyOpened
    readonly property int focusMode: viaKeys ? WlrKeyboardFocus.Exclusive : keyboardFocus
    // keeps the full-screen shape until folded away (dropping it mid-fold resized the surface under the animation)
    property bool keyShape: false
    onRevealChanged: if (reveal <= 0.001 && !open)
        keyShape = false

    property var navCurrent: null
    function navSpots() {
        const out = [];
        const walk = item => {
            for (const c of item.children) {
                if (!c.visible)
                    continue;
                if (c.objectName === "navspot")
                    out.push(c);
                walk(c);
            }
        };
        walk(body);
        // reading order: side-by-side controls left to right, the rest top to bottom
        const at = new Map(out.map(o => [o, o.mapToItem(body, 0, 0)]));
        return out.sort((a, b) => {
            const pa = at.get(a), pb = at.get(b);
            const side = pa.y < pb.y + b.height - 2 && pb.y < pa.y + a.height - 2;
            return side && Math.abs(pa.x - pb.x) > 6 ? pa.x - pb.x : pa.y - pb.y;
        });
    }
    function navTo(spot) {
        if (navCurrent)
            navCurrent.current = false;
        navCurrent = spot;
        if (spot)
            spot.current = true;
    }
    function navMove(d) {
        const all = navSpots();
        if (!all.length)
            return navTo(null);
        const i = all.indexOf(navCurrent);
        navTo(all[i < 0 ? (d > 0 ? 0 : all.length - 1) : Math.max(0, Math.min(all.length - 1, i + d))]);
        Sound.play("tick");
    }
    function navKey(e) {
        switch (e.key) {
        case Qt.Key_J:
        case Qt.Key_Down:
            navMove(1);
            break;
        case Qt.Key_K:
        case Qt.Key_Up:
            navMove(-1);
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            if (!navCurrent?.visible || !navCurrent.activate)
                return;
            navCurrent.activate();
            Sound.play("click");
            break;
        case Qt.Key_H:
        case Qt.Key_Left:
        case Qt.Key_L:
        case Qt.Key_Right:
            if (!navCurrent?.visible || !navCurrent.adjust)
                return;
            navCurrent.adjust(e.key === Qt.Key_H || e.key === Qt.Key_Left ? -1 : 1);
            Sound.play("tick");
            break;
        default:
            return;
        }
        e.accepted = true;
    }
    // the keys back to the panel when a field inside closes
    function takeKeys() {
        win.forceActiveFocus();
    }
    function handleKey(e) {
        if (!open)
            return;
        keyPressed(e);
        if (!e.accepted)
            navKey(e);
        if (!e.accepted && e.key === Qt.Key_Escape) {
            closeRequested();
            e.accepted = true;
        }
    }
    // `qs ipc call panels key <name>`
    Connections {
        target: Panels
        function onKey(name) {
            if (!dp.viaKeys)
                return;
            const named = { enter: Qt.Key_Return, space: Qt.Key_Space, esc: Qt.Key_Escape, up: Qt.Key_Up, down: Qt.Key_Down,
                left: Qt.Key_Left, right: Qt.Key_Right, backspace: Qt.Key_Backspace, slash: Qt.Key_Slash };
            const k = named[name] ?? (name.length === 1 ? name.toUpperCase().charCodeAt(0) : 0);
            const text = name.length === 1 ? name : name === "space" ? " " : name === "slash" ? "/" : "";
            dp.handleKey({ key: k, text: text, modifiers: 0, accepted: false });
        }
    }
    Timer {
        id: navStart
        interval: 60
        onTriggered: if (dp.viaKeys && !dp.navCurrent)
            dp.navMove(1)
    }
    property var screen: anchorItem?.QsWindow.window?.screen ?? null

    // centred under the trigger, kept on screen, whole pixels; where it was dragged to, if it was
    property real panelX: 0
    property real panelY: Theme.barHeight + Theme.cell
    readonly property var spot: Panels.spots[dp.title] ?? null
    function measure() {
        const screenW = screen?.width ?? 1920, screenH = screen?.height ?? 1080;
        if (dp.spot) {
            panelX = Math.round(Math.max(0, Math.min(dp.spot.x, screenW - panelWidth)));
            panelY = Math.round(Math.max(Theme.barHeight, Math.min(dp.spot.y, screenH - dp.contentTop - panelHeight - dp.footHeight)));
            return;
        }
        panelY = Theme.barHeight + Theme.cell;
        if (!anchorItem)
            return;
        const cx = anchorItem.mapToItem(null, anchorItem.width / 2, 0).x;
        const margin = Theme.cell;
        panelX = Math.round(Math.max(margin, Math.min(cx - panelWidth / 2, screenW - panelWidth - margin)));
    }

    // a drag on the top line: the window follows, in screen pixels (the surface takes the whole screen while it lasts,
    // so the pointer's coordinates hold still under it)
    property bool dragging: false

    // re-centres if the width changes while open (also right after a first open: a panel built on demand lays out
    // its content, and so its width, a moment after `open` is set)
    onPanelWidthChanged: if (open || reveal > 0) measure()
    onAnchorItemChanged: if (open || reveal > 0) measure()

    // follows the trigger if it moves (bar text changing width)
    Connections {
        target: dp.anchorItem
        enabled: dp.open || dp.reveal > 0
        function onXChanged() {
            dp.measure();
        }
        function onWidthChanged() {
            dp.measure();
        }
    }

    // closing waits a moment so the pointer can cross the gap
    readonly property bool hovering: hoverOpen && (trigHover.hovered || bodyHover.hovered)
    onHoveringChanged: {
        if (hovering) {
            leave.stop();
            hoverWant = true;
        } else if (hoverWant)
            leave.restart();
    }
    onHoverWantChanged: {
        if (hoverWant)
            Sound.play("tick");
        hoverRequest(hoverWant);
    }
    Timer {
        id: leave
        interval: 180
        onTriggered: dp.hoverWant = false
    }
    Item {
        parent: dp.anchorItem
        width: parent ? parent.width : 0
        height: parent ? parent.height : 0
        HoverHandler {
            id: trigHover
        }
    }

    // 0 closed .. 1 open
    property real reveal: 0
    Behavior on reveal {
        NumberAnimation { duration: Theme.move; easing.type: Theme.ease }
    }
    // a hover opening ticks (onHoverWantChanged), any other clicks; closing plays the same sound it opened with
    property bool hoverOpened: false
    onOpenChanged: {
        if (open) {
            hoverOpened = hoverWant;
            if (!hoverWant)
                Sound.play("click");
        } else
            Sound.play(hoverOpened ? "tick" : "click");
        if (!open) {
            navTo(null);
            keyOpened = false;
            if (Panels.keyed === tabKey)
                Panels.keyed = "";
        } else if (tabKey !== "" && Panels.keyed === tabKey) {
            keyOpened = true;
            keyShape = true;
            navStart.restart();
        }
        if (open) {
            // unless something inside already took focus
            Qt.callLater(() => {
                for (let i = surface.activeFocusItem; i; i = i.parent)
                    if (i === win)
                        return;
                win.forceActiveFocus();
            });
            measure();
            if (!centered)
                Menus.opened(dp);
        } else {
            Menus.closed(dp);
        }
        reveal = open ? 1 : 0;
    }

    Connections {
        target: Menus
        function onOpened(who) {
            if (who !== dp && dp.open && !dp.centered)
                dp.closeRequested();
        }
    }

    // Menus runs the outside-click catcher; the bar stays uncovered
    readonly property bool catchOutside: open && !centered && dismissOnOutsideClick && !hoverWant

    // the surface is exactly the window, never over the bar: a full-screen masked surface gets Hyprland's pointer
    // before the mask lands, so a second click on the bar item went to it. Centered, dimmed and exclusive-keyboard
    // menus stay full-screen.
    readonly property bool fullscreen: centered || dim || keyboardFocus === WlrKeyboardFocus.Exclusive || keyShape || dragging

    // Hyprland doesn't re-check what's under a resting pointer when a surface maps or unmaps; warping the cursor
    // onto its own spot makes it look again (niri does, so nothing there)
    Timer {
        id: repoint
        interval: 60
        onTriggered: if (!Compositor.niri) Quickshell.execDetached(["sh", "-c", "p=$(hyprctl cursorpos) && hyprctl dispatch \"hl.dsp.cursor.move({ x = ${p%%,*}, y = ${p##*, } })\" >/dev/null"])
    }

    PanelWindow {
        visible: dp.reveal > 0.001
        onVisibleChanged: repoint.restart()
        screen: dp.screen
        id: surface
        anchors {
            top: true
            bottom: dp.fullscreen
            left: true
            right: dp.fullscreen
        }
        margins.left: dp.fullscreen ? 0 : dp.panelX
        margins.top: dp.fullscreen ? 0 : dp.panelY
        implicitWidth: dp.panelWidth
        implicitHeight: dp.contentTop + dp.panelHeight + dp.footHeight
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-panel"
        WlrLayershell.keyboardFocus: dp.focusMode
        color: "transparent"
        // exclusive-keyboard menus get every click, so the ClickCatchers never see one: catch outside clicks here
        readonly property bool selfCatch: (dp.focusMode === WlrKeyboardFocus.Exclusive || dp.keyShape) && dp.open
            && dp.dismissOnOutsideClick && !dp.hoverWant
        mask: Region {
            item: surface.selfCatch ? outside : win
        }

        Rectangle {
            visible: dp.dim
            anchors.fill: parent
            color: Theme.black
            opacity: Theme.high * dp.reveal
        }

        MouseArea {
            id: outside
            enabled: surface.selfCatch
            y: Theme.barHeight
            width: parent.width
            height: parent.height - Theme.barHeight
            acceptedButtons: Qt.AllButtons
            onClicked: mouse => {
                const p = mapToItem(win, mouse.x, mouse.y);
                if (p.x < 0 || p.y < 0 || p.x > win.width || p.y > win.height)
                    dp.closeRequested();
            }
        }

        // a centred window sits mid-screen until it is dragged
        readonly property bool mid: dp.centered && !dp.spot && !dp.dragging
        readonly property real baseX: !dp.fullscreen ? 0 : mid ? Math.round((width - win.width) / 2) : dp.panelX
        readonly property real baseY: !dp.fullscreen ? 0 : mid ? Math.round((height - win.fullHeight) / 2) : dp.panelY

        Item {
            id: win
            // unhandled keys from inside end here
            focus: true
            Keys.onPressed: e => dp.handleKey(e)
            x: surface.baseX
            y: surface.baseY
            width: dp.panelWidth
            readonly property real fullHeight: dp.contentTop + dp.panelHeight + dp.footHeight
            height: Math.max(1, Math.round(fullHeight * dp.reveal))
            clip: true
            opacity: Math.min(1, dp.reveal * 2)
            HoverHandler {
                id: bodyHover
            }
            // every click inside plays a key sound (passive: buttons still get it)
            TapHandler {
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onTapped: Sound.play("click")
            }
            // the window's face and its 1 px frame, the top line through the middle of the title row and the bottom
            // one through the keys' row
            readonly property color line: bodyHover.hovered || dp.viaKeys || dp.dragging ? dp.frameHover : dp.frameColor
            Rectangle {
                width: parent.width
                height: win.fullHeight
                color: dp.surfaceColor
            }
            Rectangle {
                y: Math.floor(dp.titleHeight / 2)
                width: parent.width
                height: win.fullHeight - Math.floor(dp.titleHeight / 2) - Math.ceil(dp.footHeight / 2)
                color: "transparent"
                border.width: 1
                border.color: win.line
                Behavior on border.color {
                    ColorAnimation { duration: Theme.fast }
                }
            }
            // the title, a cell in, on the face so the line stops either side of it; drag here to move the window
            MouseArea {
                id: grip
                width: parent.width
                height: dp.titleHeight
                cursorShape: dp.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                property point from
                property point start
                onPressed: mouse => {
                    // where the window stands now, in the screen's pixels
                    start = Qt.point(dp.fullscreen ? win.x : dp.panelX, dp.fullscreen ? win.y : dp.panelY);
                    from = Qt.point(mouse.x + start.x, mouse.y + start.y);
                    dp.panelX = start.x;
                    dp.panelY = start.y;
                    dp.dragging = true;
                }
                onPositionChanged: mouse => {
                    if (!dp.dragging)
                        return;
                    // the window is at (panelX, panelY) on the whole-screen surface while dragging
                    const at = Qt.point(mouse.x + win.x, mouse.y + win.y);
                    const sw = dp.screen?.width ?? 1920, sh = dp.screen?.height ?? 1080;
                    dp.panelX = Math.round(Math.max(0, Math.min(start.x + at.x - from.x, sw - dp.panelWidth)));
                    dp.panelY = Math.round(Math.max(Theme.barHeight, Math.min(start.y + at.y - from.y, sh - win.fullHeight)));
                }
                onReleased: {
                    const spots = Object.assign({}, Panels.spots);
                    spots[dp.title] = { x: dp.panelX, y: dp.panelY };
                    Panels.spots = spots;
                    dp.dragging = false;
                }
                // a double click puts it back under its bar item
                onDoubleClicked: {
                    const spots = Object.assign({}, Panels.spots);
                    delete spots[dp.title];
                    Panels.spots = spots;
                    dp.measure();
                }
            }
            Rectangle {
                x: Theme.cell
                width: titleText.implicitWidth + 2 * Theme.cell
                height: dp.titleHeight
                color: dp.surfaceColor
                StatusText {
                    id: titleText
                    x: Theme.cell
                    text: dp.title.toLowerCase()
                    color: win.line === dp.frameHover ? dp.frameHover : Theme.fg
                    font.capitalization: Font.MixedCase
                    font.bold: true
                }
            }
            // [x] at the right of the top line
            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: Theme.cell
                width: closeText.implicitWidth + 2 * Theme.cell
                height: dp.titleHeight
                color: closeHit.containsMouse ? Qt.alpha(Theme.fg, Theme.faint) : dp.surfaceColor
                StatusText {
                    id: closeText
                    x: Theme.cell
                    text: "[x]"
                    font.capitalization: Font.MixedCase
                    color: closeHit.containsMouse ? Theme.accent : Theme.muted
                }
                MouseArea {
                    id: closeHit
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: dp.closeRequested()
                }
            }
            // the keys in the bottom line, a cell in
            Rectangle {
                visible: dp.keys.length > 0
                x: Theme.cell
                y: win.fullHeight - dp.footHeight
                width: keysText.width + 2 * Theme.cell
                height: dp.footHeight
                color: dp.surfaceColor
                // as much of it as fits between the corners, cut at a character
                StatusText {
                    id: keysText
                    x: Theme.cell
                    width: Math.min(implicitWidth, dp.panelWidth - 4 * Theme.cell)
                    elide: Text.ElideRight
                    text: dp.keys
                    font.capitalization: Font.MixedCase
                    color: Theme.muted
                }
            }

            Item {
                x: 2
                y: dp.contentTop
                width: dp.panelWidth - 4
                height: dp.panelHeight
                clip: true

                Item {
                    id: body
                    width: parent.width
                    height: parent.height
                }
            }
        }
    }
}
