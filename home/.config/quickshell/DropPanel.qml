import QtQuick
import Quickshell
import Quickshell.Wayland

// The pop-up window under a bar item (`centered` for mid-screen). Esc or a click outside closes it.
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
    readonly property int titleHeight: 28
    property bool carbon: true
    // the run program's checkered shadow down-right (HatchShadow.qml)
    property bool hatch: false
    // palette overrides for a panel with its own look
    property color frameColor: Theme.accent
    property color frameHover: Theme.fg
    property color surfaceColor: "transparent"
    property color pillColor: Theme.fg
    property color pillText: Theme.bg
    readonly property int contentTop: titleHeight + 34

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

    // centred under the trigger, kept on screen, whole pixels
    property real panelX: 0
    function measure() {
        if (!anchorItem)
            return;
        const cx = anchorItem.mapToItem(null, anchorItem.width / 2, 0).x;
        const screenW = screen?.width ?? 1920;
        const margin = 4;
        panelX = Math.round(Math.max(margin, Math.min(cx - panelWidth / 2, screenW - panelWidth - margin)));
    }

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
    readonly property bool fullscreen: centered || dim || keyboardFocus === WlrKeyboardFocus.Exclusive || keyShape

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
        margins.top: dp.fullscreen ? 0 : Theme.barHeight + 10
        implicitWidth: dp.panelWidth
        implicitHeight: dp.contentTop + dp.panelHeight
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

        readonly property real baseX: !dp.fullscreen ? 0 : dp.centered ? Math.round((width - win.width) / 2) : dp.panelX
        readonly property real baseY: !dp.fullscreen ? 0 : dp.centered ? Math.round((height - win.height) / 2) : Theme.barHeight + 10

        // outside win, which clips while it unfolds
        Item {
            visible: dp.hatch
            x: win.x
            y: win.y
            width: win.width
            height: win.height
            opacity: win.opacity
            // a window (hatched) holds its colours: the frame lit, the shadow in the frame's resting colour
            HatchShadow { color: dp.frameColor }
        }

        Item {
            id: win
            // unhandled keys from inside end here
            focus: true
            Keys.onPressed: e => dp.handleKey(e)
            x: surface.baseX
            y: surface.baseY
            width: dp.panelWidth
            readonly property real fullHeight: dp.contentTop + dp.panelHeight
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
            CarbonBg {
                visible: dp.carbon && dp.surfaceColor.a === 0
                x: 2
                y: 2
                width: parent.width - 4
                height: win.fullHeight - 4
            }

            ChamferFrame {
                id: frame
                width: parent.width
                height: win.fullHeight
                cut: 0
                fill: dp.surfaceColor.a > 0 ? dp.surfaceColor : dp.carbon ? "transparent" : Theme.bg
                // a bar panel lights on hover; a window (hatched) is always lit, against its shadow, in a double rule
                // (WindowFrame below) instead of this line
                stroke: dp.hatch || bodyHover.hovered ? dp.frameHover : dp.frameColor
                strokeWidth: dp.hatch ? 0 : 2
                Behavior on stroke {
                    ColorAnimation { duration: Theme.fast }
                }
            }

            WindowFrame {
                visible: dp.hatch
                width: parent.width
                height: win.fullHeight
                color: dp.frameHover
            }

            // the header band in the frame's colour; a window (hatched) has none, only its [ESC] in the accent
            Rectangle {
                x: 2
                y: 2
                width: parent.width - 4
                height: dp.titleHeight - 2
                color: dp.hatch ? "transparent" : frame.stroke
                opacity: Math.max(0, (dp.reveal - 0.3) / 0.7)
                TitlePill {
                    id: hatchTitle
                    visible: dp.hatch
                    boxed: false
                    textColor: Theme.fg
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: dp.title
                }
                WindowChevron {
                    visible: hatchTitle.visible
                    anchors.left: hatchTitle.right
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                }
                BarText {
                    visible: dp.hatch
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: "[ESC]"
                    color: Theme.accent
                    font.pixelSize: Theme.textBody
                    font.family: Theme.face(Theme.textBody)
                    font.letterSpacing: 1
                }
            }
            // a bar panel's header shades into the body in the dithered edge colour (DitherShadow.qml); centred
            // panels stay plain
            DitherShadow {
                visible: !dp.centered
                x: 2
                y: dp.titleHeight
                width: parent.width - 4
                height: Theme.dither
                color: Theme.edge
                from: 0.9
                opacity: Math.max(0, (dp.reveal - 0.3) / 0.7)
            }

            // a window (hatched) has its title in the header instead (TITLE >)
            TitlePill {
                visible: !dp.hatch
                anchors.horizontalCenter: parent.horizontalCenter
                y: dp.titleHeight + 8 + (1 - dp.reveal) * -6
                text: dp.title
                boxColor: dp.pillColor
                textColor: dp.pillText
                opacity: Math.max(0, (dp.reveal - 0.4) / 0.6)
            }

            Item {
                x: 2
                y: dp.contentTop
                width: dp.panelWidth - 4
                height: dp.panelHeight - 2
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
