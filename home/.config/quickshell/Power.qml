import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Power menu (Super+Shift+E, `qs ipc call power toggle`): a rotary knob over the actions and a latch.
// Turn (H / L, 1-5, wheel, click), Enter throws the latch, Enter again runs it on key release. Actions in
// `actions` below.
Scope {
    id: power
    property bool open: false

    // de: the label shown; danger: ends the session; key: a KeyGlyph legend on the Replika dial instead of the icon
    readonly property var actions: [
        { icon: "locked", de: "SPERREN", danger: false, cmd: [Quickshell.env("HOME") + "/.config/quickshell/lock.sh"] },
        { icon: "asleep", de: "RUHEZUSTAND", danger: false, cmd: ["systemctl", "suspend"] },
        { icon: "exit", key: "logout", de: "ABMELDEN", danger: true, cmd: Compositor.niri ? ["niri", "msg", "action", "quit", "--skip-confirmation"] : ["hyprctl", "dispatch", "hl.dsp.exit()"] },
        { icon: "restart", de: "NEUSTART", danger: true, cmd: ["systemctl", "reboot"] },
        { icon: "power", de: "ABSCHALTEN", danger: true, cmd: ["systemctl", "poweroff"] }
    ]

    property int sel: 0

    // runs on the key's release, never while it's down: a key-up arriving during suspend woke the machine back up
    property bool latched: false
    property bool armed: false
    function press(): void {
        if (!latched) {
            latched = true;
            Sound.play("power-latch");
        } else {
            armed = true;
        }
    }
    function release(): void {
        if (armed) {
            armed = false;
            fire.restart();
        }
    }
    function reset(): void {
        latched = false;
        armed = false;
        fire.stop();
    }

    onOpenChanged: reset()

    function pick(i: int): void {
        if (i < 0 || i >= actions.length || i === sel)
            return;
        reset();
        sel = i;
        Sound.play("knob");
    }
    function step(d: int): void {
        pick((sel + d + actions.length) % actions.length);
    }
    // a beat after the release so the key-up is long gone
    Timer {
        id: fire
        interval: 220
        onTriggered: {
            const cmd = power.actions[power.sel].cmd;
            power.open = false;
            Quickshell.execDetached(cmd);
        }
    }

    IpcHandler {
        target: "power"
        function toggle(): void {
            power.open = !power.open;
        }
        function isOpen(): bool {
            return power.open;
        }
    }

    DropPanel {
        title: "Power"
        hatch: true
        open: power.open
        screen: Theme.focusedScreen
        centered: true
        dim: true
        panelWidth: 600
        panelHeight: body.implicitHeight + 30
        onCloseRequested: power.open = false
        hoverOpen: false
        keyboardFocus: power.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        // Enter / Space through the key handler: the action waits for the release, which a Shortcut can't see
        Item {
            id: keyCatcher
            focus: true
            Keys.onPressed: e => {
                if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) {
                    if (!e.isAutoRepeat)
                        power.press();
                    e.accepted = true;
                    return;
                }
                // 1-5 pick directly; Esc is DropPanel's
                const back = [Qt.Key_Left, Qt.Key_H, Qt.Key_Backtab, Qt.Key_Up, Qt.Key_K];
                const fwd = [Qt.Key_Right, Qt.Key_L, Qt.Key_Tab, Qt.Key_Down, Qt.Key_J];
                if (back.includes(e.key))
                    power.step(-1);
                else if (fwd.includes(e.key))
                    power.step(1);
                else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_5)
                    power.pick(e.key - Qt.Key_1);
                else
                    return;
                e.accepted = true;
            }
            Keys.onReleased: e => {
                if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) && !e.isAutoRepeat) {
                    power.release();
                    e.accepted = true;
                }
            }
            Connections {
                target: power
                function onOpenChanged() {
                    if (power.open)
                        Qt.callLater(() => keyCatcher.forceActiveFocus());
                }
            }
        }

        ColumnLayout {
            id: body
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 16
            anchors.leftMargin: 24
            anchors.rightMargin: 24
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 24

                // five positions on a 220° arc
                Item {
                    id: dial
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: 380
                    implicitHeight: 236
                    readonly property var angles: [-110, -55, 0, 55, 110]
                    readonly property real cx: width / 2
                    readonly property real cy: 128

                    Repeater {
                        model: 23
                        Rectangle {
                            required property int index
                            readonly property real deg: -110 + index * 10
                            readonly property real a: deg * Math.PI / 180
                            x: dial.cx + Math.sin(a) * 62 - 1
                            y: dial.cy - Math.cos(a) * 62 - 2
                            width: 1
                            height: 4
                            rotation: deg
                            color: Theme.dim
                        }
                    }

                    Repeater {
                        model: power.actions
                        Item {
                            id: pos
                            required property var modelData
                            required property int index
                            readonly property real a: dial.angles[index] * Math.PI / 180
                            readonly property bool chosen: index === power.sel
                            readonly property color tone: modelData.danger ? Theme.warn : Theme.cyan
                            Rectangle {
                                x: dial.cx + Math.sin(pos.a) * 62 - 1.5
                                y: dial.cy - Math.cos(pos.a) * 62 - 6
                                width: 3
                                height: 12
                                rotation: dial.angles[pos.index]
                                color: pos.chosen ? Theme.fg : Theme.border
                            }
                            Column {
                                id: tag
                                // names grow away from the knob so they never reach the dial
                                readonly property real px: dial.cx + Math.sin(pos.a) * 96
                                x: dial.angles[pos.index] < -1 ? px - width : dial.angles[pos.index] > 1 ? px : px - width / 2
                                y: dial.cy - Math.cos(pos.a) * 92 - height / 2
                                spacing: 2
                                readonly property color ink: pos.chosen ? (power.latched ? Theme.accent : pos.tone) : Theme.border
                                Glyph {
                                    visible: !pos.modelData.key
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    icon: pos.modelData.icon
                                    ink: tag.ink
                                    size: Theme.icon
                                }
                                // a keycap legend instead of the icon font's glyph (`key` in the action)
                                Item {
                                    visible: !!pos.modelData.key
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 22
                                    height: 26
                                    KeyGlyph {
                                        anchors.centerIn: parent
                                        glyph: pos.modelData.key ?? ""
                                        size: Theme.icon
                                        weight: 1.4
                                        color: tag.ink
                                    }
                                }
                                BarText {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: pos.modelData.de
                                    color: pos.chosen ? Theme.fg : Theme.muted
                                    font.pixelSize: Theme.textBody
                                    font.family: Theme.face(Theme.textBody)
                                    font.letterSpacing: 1
                                }
                            }
                            MouseArea {
                                x: tag.x - 6
                                y: tag.y - 4
                                width: tag.width + 12
                                height: tag.height + 8
                                cursorShape: Qt.PointingHandCursor
                                onClicked: power.pick(pos.index)
                            }
                        }
                    }

                    Rectangle {
                        x: dial.cx - 44
                        y: dial.cy - 44
                        width: 88
                        height: 88
                        radius: 44 // raw: the power dial is round
                        color: Theme.bg
                        border.width: 2
                        border.color: power.latched ? Theme.accent : Theme.border
                        rotation: dial.angles[power.sel]
                        Behavior on rotation {
                            NumberAnimation { duration: Theme.move; easing.type: Theme.ease }
                        }
                        Repeater {
                            model: 12
                            Rectangle {
                                required property int index
                                x: 44 + Math.sin(index * Math.PI / 6) * 38 - 1
                                y: 44 - Math.cos(index * Math.PI / 6) * 38 - 3
                                width: 2
                                height: 6
                                rotation: index * 30
                                color: Theme.dim
                            }
                        }
                        Rectangle {
                            anchors.centerIn: parent
                            width: 56
                            height: 56
                            radius: 28 // raw: the power dial is round
                            color: Theme.dim
                        }
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 6
                            width: 6
                            height: 30
                            color: Theme.accent
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: power.step(1)
                        }
                    }
                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: e => power.step(e.angleDelta.y > 0 ? -1 : 1)
                    }
                }

                Item {
                    id: latch
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: 92
                    implicitHeight: 196

                    BarText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Latch"
                        color: power.latched ? Theme.accent : Theme.muted
                        font.pixelSize: Theme.textBody
                        font.family: Theme.face(Theme.textBody)
                        font.letterSpacing: 2
                    }
                    ChamferFrame {
                        id: plate
                        y: 20
                        width: parent.width
                        height: 150
                        cut: 12
                        strokeWidth: 2
                        fill: Theme.well
                        stroke: power.latched ? Theme.accent : Theme.dim
                    }
                    BarText {
                        x: 12
                        y: plate.y + 18
                        text: "I"
                        color: power.latched ? Theme.dim : Theme.cyan
                        font.pixelSize: Theme.textBody
                        font.family: Theme.face(Theme.textBody)
                    }
                    BarText {
                        x: 11
                        y: plate.y + 108
                        text: "O"
                        color: power.latched ? Theme.accent : Theme.dim
                        font.pixelSize: Theme.textBody
                        font.family: Theme.face(Theme.textBody)
                    }
                    Rectangle {
                        id: slot
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: plate.y + 18
                        width: 14
                        height: 110
                        color: Theme.well
                        border.width: 1
                        border.color: Theme.dim
                    }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 40
                        height: 26
                        y: slot.y - 4 + (power.latched ? slot.height - height + 8 : 0)
                        Behavior on y {
                            NumberAnimation { duration: Theme.fast; easing.type: Theme.ease }
                        }
                        color: power.latched ? Theme.accent : Theme.fg
                        Column {
                            anchors.centerIn: parent
                            spacing: 4
                            Repeater {
                                model: 3
                                Rectangle {
                                    width: 24
                                    height: 2
                                    color: Qt.alpha(Theme.black, Theme.mid)
                                }
                            }
                        }
                    }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: plate.y + plate.height + 10
                        spacing: 4
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 8
                            height: 8
                            color: power.latched ? Theme.accent : Theme.cyan
                            opacity: power.latched ? (blink.on ? 1 : 0.25) : 1
                        }
                        BarText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: power.latched ? "Scharf" : "Sicher"
                            color: power.latched ? Theme.accent : Theme.cyan
                            font.pixelSize: Theme.textMicro
                            font.family: Theme.face(Theme.textMicro)
                            font.letterSpacing: 1
                        }
                    }
                    MouseArea {
                        x: 0
                        y: plate.y
                        width: plate.width
                        height: plate.height
                        cursorShape: Qt.PointingHandCursor
                        onPressed: power.press()
                        onReleased: power.release()
                        onCanceled: power.armed = false
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 30
                color: power.latched ? Theme.danger : Theme.well
                border.width: 1
                border.color: power.latched ? Theme.accent : Theme.dim

                BarText {
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: power.actions[power.sel].de
                    color: Theme.fg
                    font.pixelSize: Theme.textReadout
                    font.family: Theme.face(Theme.textReadout)
                    font.letterSpacing: 1
                }
                BarText {
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: power.latched ? "Armed · enter to execute" : "Enter to arm"
                    color: power.latched ? Theme.fg : Theme.muted
                    font.pixelSize: Theme.textBody
                    font.family: Theme.face(Theme.textBody)
                    font.letterSpacing: 1
                }
            }

            Row {
                // a soft-key row, the boxes close together
                spacing: 6
                KeyCap { key: "H L"; label: "TURN" }
                KeyCap { key: "ENTER"; label: power.latched ? "EXECUTE" : "ARM" }
                KeyCap { key: "ESC"; label: "CLOSE" }
            }
        }

        Timer {
            id: blink
            property bool on: true
            interval: 140
            repeat: true
            running: power.latched
            onTriggered: on = !on
            onRunningChanged: on = true
        }
    }
}
