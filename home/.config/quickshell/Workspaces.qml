import QtQuick
import Quickshell

// Bar workspaces (Compositor.qml): numerals, the focused one as a ZX Spectrum block graphic; click one, or scroll over them. Switching
// wipes the block graphic in over the numeral tile from the old workspace's side in four hard steps (covert fades). Urgent ones
// blink yellow.
Item {
    id: root
    // empty: every workspace
    property string screenName: ""

    // the focused workspace's mark: a ZX Spectrum block graphic, lit quadrants [TL, TR, BL, BR]. How much is lit is the
    // group, where it sits steps clockwise from the top-left: 1-4 one quarter (▘ ▝ ▗ ▖), 5-8 a half (▀ ▐ ▄ ▌),
    // 9 three quarters (▛), 10 the full block (█)
    readonly property var blocks: ({
        "1": [1, 0, 0, 0], "2": [0, 1, 0, 0], "3": [0, 0, 0, 1], "4": [0, 0, 1, 0], "5": [1, 1, 0, 0],
        "6": [0, 1, 0, 1], "7": [0, 0, 1, 1], "8": [1, 0, 1, 0], "9": [1, 1, 1, 0], "10": [1, 1, 1, 1]
    })

    implicitWidth: row.implicitWidth
    implicitHeight: 24

    // the previously focused one, so the wipe knows its side
    readonly property string focusName: Compositor.names.find(n => Compositor.workspaces[n]?.focused) ?? ""
    property string prevName: ""
    property string curName: ""
    onFocusNameChanged: {
        prevName = curName;
        curName = focusName;
    }

    readonly property var shown: Compositor.names.filter(n => !root.screenName || Compositor.workspaces[n]?.output === root.screenName)

    // the wheel over them steps to the next / previous one on this output, wrapping (a notch each; touchpads add up)
    property real wheelSum: 0
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: e => {
            root.wheelSum += e.angleDelta.y || -e.angleDelta.x;
            if (Math.abs(root.wheelSum) < 120)
                return;
            Menus.dismiss();
            Compositor.stepOn(root.screenName, root.wheelSum > 0 ? -1 : 1);
            root.wheelSum = 0;
        }
    }

    // a ZX Spectrum key's block graphic as a tile: framed, its lit quarters [TL, TR, BL, BR] filled
    component BlockMark: Item {
        id: mark
        property var block: null
        readonly property int halfW: Math.floor(width / 2)
        readonly property int halfH: Math.floor(height / 2)
        Rectangle {
            anchors.fill: parent
            color: "transparent"
            border.width: 2
            border.color: Theme.wsActive
        }
        Repeater {
            model: 4
            Rectangle {
                required property int index
                readonly property bool isRight: index % 2 === 1
                readonly property bool isBottom: index > 1
                visible: mark.block !== null && mark.block[index] === 1
                x: isRight ? mark.halfW : 0
                y: isBottom ? mark.halfH : 0
                width: isRight ? mark.width - mark.halfW : mark.halfW
                height: isBottom ? mark.height - mark.halfH : mark.halfH
                color: Theme.wsActive
            }
        }
    }

    Row {
        id: row
        spacing: 4

        Repeater {
            // ScriptModel diffs, so existing buttons stay instead of rebuilding
            model: ScriptModel {
                values: root.shown
            }

            delegate: Item {
                id: ws
                // state is looked up by name, so updates don't rebuild the button
                required property string modelData
                readonly property var info: Compositor.workspaces[modelData] ?? ({})
                readonly property bool focused: info.focused ?? false

                width: Math.max(30, label.implicitWidth + 14)
                height: 24
                transformOrigin: Item.Center

                property bool ready: false
                property bool wiping: false
                readonly property bool outlined: info.visible && !focused && !flash
                // Replika: the tile shown on another monitor (outlined) has its top-right corner cut
                readonly property int cut: !Theme.icons && outlined ? 6 : 0
                property real frac: 1
                property bool fromLeft: true
                Component.onCompleted: ready = true

                readonly property bool urgent: info.urgent ?? false
                property bool flash: false
                onUrgentChanged: flash = urgent
                Timer {
                    running: ws.urgent
                    interval: 450
                    repeat: true
                    onTriggered: ws.flash = !ws.flash
                }
                onFocusedChanged: {
                    if (focused && ready) {
                        Sound.play("tick");
                        // Replika: the old tile stays whole until the wipe takes it, so the new mark never shows early
                        if (Theme.glitch) {
                            frac = 0;
                            wiping = true;
                        }
                        Qt.callLater(startWipe);
                    } else if (!focused && wiping) {
                        // left again mid-wipe
                        wipe.stop();
                        wiping = false;
                        frac = 1;
                    }
                }
                function startWipe() {
                    fromLeft = Compositor.names.indexOf(root.prevName) < Compositor.names.indexOf(modelData);
                    // covert fades its fill instead (below)
                    if (Theme.glitch && focused)
                        wipe.restart();
                }

                // orange with black numerals; focused white; on another monitor an outline
                ChamferFrame {
                    anchors.fill: parent
                    visible: !ws.wiping
                    cut: ws.cut
                    cutTop: true
                    strokeWidth: 0
                    fill: ws.outlined || ws.patterned || (Theme.icons && ws.focused && !ws.flash) ? "transparent" : ws.flash ? Theme.wsUrgent : ws.focused && !ws.wiping ? Theme.wsActive : Theme.wsIdle
                }

                // covert: crossfade between old and new
                Rectangle {
                    anchors.fill: parent
                    visible: Theme.icons
                    color: Theme.wsActive
                    opacity: ws.focused && !ws.flash ? 1 : 0
                    Behavior on opacity {
                        NumberAnimation { duration: 200; easing.type: Easing.InOutQuad }
                    }
                }

                ChamferFrame {
                    anchors.fill: parent
                    visible: ws.outlined
                    cut: ws.cut
                    cutTop: true
                    strokeWidth: 2
                    fill: "transparent"
                    stroke: Theme.wsAway
                }

                ChamferFrame {
                    anchors.fill: parent
                    cut: ws.cut
                    cutTop: true
                    strokeWidth: 0
                    fill: Theme.fg
                    opacity: mouse.containsMouse && !ws.focused ? 0.25 : 0

                    Behavior on opacity {
                        NumberAnimation { duration: 120 }
                    }
                }

                // the wipe: the new face (its block graphic, or the lit tile and numeral) over what's covered so far, the
                // old idle tile over the rest, so each part of the tile shows exactly one face at every step
                readonly property int covered: Math.round(ws.width * ws.frac)
                Item {
                    visible: ws.wiping
                    height: parent.height
                    width: ws.width - ws.covered
                    x: ws.fromLeft ? ws.covered : 0
                    clip: true
                    ChamferFrame {
                        x: -parent.x
                        width: ws.width
                        height: ws.height
                        cut: 0
                        strokeWidth: 0
                        fill: Theme.wsIdle
                    }
                    BarText {
                        x: -parent.x + Math.round((ws.width - implicitWidth) / 2)
                        anchors.verticalCenter: parent.verticalCenter
                        text: ws.modelData
                        color: Theme.wsIdleFg
                        font.family: Theme.font
                        font.weight: Font.Bold
                    }
                }
                Item {
                    visible: ws.wiping
                    height: parent.height
                    width: ws.covered
                    x: ws.fromLeft ? 0 : ws.width - width
                    clip: true
                    BlockMark {
                        visible: ws.faceBlock !== null
                        x: -parent.x
                        width: ws.width
                        height: ws.height
                        block: ws.faceBlock
                    }
                    ChamferFrame {
                        visible: ws.faceBlock === null
                        x: -parent.x
                        width: ws.width
                        height: ws.height
                        cut: 0
                        strokeWidth: 0
                        fill: Theme.wsActive
                    }
                    BarText {
                        visible: ws.faceBlock === null
                        x: -parent.x + Math.round((ws.width - implicitWidth) / 2)
                        anchors.verticalCenter: parent.verticalCenter
                        text: ws.modelData
                        color: Theme.wsActiveFg
                        font.family: Theme.font
                        font.weight: Font.Bold
                    }
                }

                SequentialAnimation {
                    id: wipe
                    PropertyAction { target: ws; property: "wiping"; value: true }
                    PropertyAction { target: ws; property: "frac"; value: 0.25 }
                    PauseAnimation { duration: 30 }
                    PropertyAction { target: ws; property: "frac"; value: 0.5 }
                    PauseAnimation { duration: 30 }
                    PropertyAction { target: ws; property: "frac"; value: 0.75 }
                    PauseAnimation { duration: 30 }
                    PropertyAction { target: ws; property: "frac"; value: 1 }
                    PropertyAction { target: ws; property: "wiping"; value: false }
                }

                // Replika: the focused tile IS its block graphic: framed, its lit quarters filled (covert keeps numerals).
                // faceBlock is the face it turns to, focused yet or not (the wipe draws it)
                readonly property var faceBlock: !Theme.english ? root.blocks[ws.modelData] ?? null : null
                readonly property var block: ws.focused ? faceBlock : null
                readonly property bool patterned: block !== null && !wiping && !flash
                BlockMark {
                    visible: ws.patterned
                    anchors.fill: parent
                    block: ws.block
                }
                BarText {
                    id: label
                    anchors.centerIn: parent
                    visible: !ws.wiping
                    opacity: ws.patterned ? 0 : 1
                    text: ws.modelData
                    color: ws.flash ? Theme.shade("#000000") : ws.outlined ? Theme.wsAway : ws.focused ? Theme.wsActiveFg : Theme.wsIdleFg
                    Behavior on color {
                        enabled: Theme.icons
                        ColorAnimation { duration: 200; easing.type: Easing.InOutQuad }
                    }
                    font.family: Theme.font
                    font.weight: Font.Bold
                }

                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    onClicked: {
                        Menus.dismiss();
                        Compositor.activate(ws.modelData);
                    }
                }
            }
        }
    }
}
