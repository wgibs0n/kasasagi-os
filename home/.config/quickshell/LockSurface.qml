import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// The lock screen on each monitor (Lock.qml drives it): backdrop, scanlines, a window with the clock and the
// password prompt.
WlSessionLockSurface {
    id: surface
    required property var lockState

    color: Theme.bg

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    Item {
        id: scene
        anchors.fill: parent
        opacity: 0

        Component.onCompleted: opacity = Qt.binding(() => surface.lockState.unlocking ? 0 : 1)

        Behavior on opacity {
            NumberAnimation { duration: Theme.move; easing.type: Theme.ease }
        }

        // 1 device px every 4, so fractional scales don't round them unevenly
        Item {
            id: lines
            anchors.fill: parent
            readonly property real dpr: Screen.devicePixelRatio || 1
            Repeater {
                model: Math.ceil(lines.height * lines.dpr / 4)
                Rectangle {
                    y: index * 4 / lines.dpr
                    width: lines.width
                    height: 1 / lines.dpr
                    color: Theme.fg
                    opacity: 0.035 // raw: the grain texture over the lock screen
                }
            }
        }

        // keyboard layout (matters for passwords) and battery
        RowLayout {
            anchors.right: parent.right
            anchors.rightMargin: 80 // raw: the lock screen corners sit 80 px in
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 30 // raw: the lock screen corners sit 30 px up
            spacing: 16

            Language {
                color: Theme.muted
                font.pixelSize: Theme.textBody
                font.family: Theme.face(Theme.textBody)
            }

            Battery {
                interactive: false
                visible: present   // nothing to say on mains
            }
        }

        // remote sessions, so you notice them before unlocking
        Column {
            anchors.left: parent.left
            anchors.leftMargin: 80 // raw: the lock screen corners sit 80 px in
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 30 // raw: the lock screen corners sit 30 px up
            spacing: 6
            visible: Ssh.active

            Repeater {
                model: Ssh.incoming
                StatusPill {
                    required property var modelData
                    kind: "danger"
                    blink: true
                    text: "SSH ein  " + (modelData.user ? modelData.user + "@" : "") + modelData.ip
                }
            }
            Repeater {
                model: Ssh.outgoing
                StatusPill {
                    required property var modelData
                    kind: "info"
                    text: "SSH aus  " + modelData.target
                }
            }
        }

        Item {
            id: win
            anchors.centerIn: parent
            width: 520
            height: body.implicitHeight + 80
            scale: 1.3
            transform: Translate { id: shake }
            SequentialAnimation {
                id: shakeAnim
                NumberAnimation { target: shake; property: "x"; to: -14; duration: Theme.tick }
                NumberAnimation { target: shake; property: "x"; to: 12; duration: Theme.tick }
                NumberAnimation { target: shake; property: "x"; to: -8; duration: Theme.tick }
                NumberAnimation { target: shake; property: "x"; to: 5; duration: Theme.tick }
                NumberAnimation { target: shake; property: "x"; to: 0; duration: Theme.tick }
            }

            Connections {
                target: surface.lockState
                function onFailed() {
                    if (surface.lockState.attempts >= 2)
                        shakeAnim.restart();
                }
            }

            ColumnLayout {
                id: body
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.topMargin: 40 // raw: the lock screen clock sits 40 px below its label
                anchors.leftMargin: 24
                anchors.rightMargin: 24
                spacing: 6

                // German only
                BarText {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.bottomMargin: 6
                    text: "Gesperrt"
                    color: Theme.muted
                    font.pixelSize: Theme.textBody
                    font.family: Theme.face(Theme.textBody)
                    font.letterSpacing: 3
                }

                // the time on an LED dot-matrix board (LedText.qml)
                LedText {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatDateTime(clock.date, "HH:mm")
                    pitch: 9
                    color: Theme.accent
                }

                BarText {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.locale("de_DE").toString(clock.date, "dddd, d MMMM")
                    color: Theme.muted
                    font.pixelSize: Theme.textReadout
                    font.family: Theme.face(Theme.textReadout)
                    font.letterSpacing: 2
                }
                RowLayout {
                    visible: Weather.ready
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 2
                    spacing: 8
                    Glyph {
                        icon: Weather.icon(Weather.code, Weather.night)
                        size: Theme.icon
                        ink: Theme.muted
                    }
                    BarText {
                        text: Weather.temp + "° · " + Weather.words(Weather.code, true)
                        color: Theme.muted
                        font.pixelSize: Theme.textReadout
                        font.family: Theme.face(Theme.textReadout)
                        font.letterSpacing: 2
                    }
                }

                Rectangle {
                    id: field
                    Layout.fillWidth: true
                    Layout.topMargin: 24
                    implicitHeight: 46
                    color: "transparent"

                    property bool flash: false
                    property int noiseLen: 8
                    Rectangle {
                        anchors.fill: parent
                        color: Theme.danger
                        visible: field.flash
                    }

                    // the real input is invisible; blocks are drawn for it
                    TextInput {
                        id: input
                        anchors.fill: parent
                        opacity: 0
                        focus: true
                        echoMode: TextInput.Password
                        enabled: !surface.lockState.busy
                        onTextChanged: {
                            if (text.length)
                                field.noiseLen = Math.min(text.length, 24);
                            surface.lockState.password = text;
                            if (text.length)
                                surface.lockState.error = false;
                        }
                        onAccepted: surface.lockState.submit()
                        Keys.onPressed: event => Sound.key(event.key)
                        Keys.onEscapePressed: text = ""
                    }

                    Connections {
                        target: surface.lockState
                        function onFailed() {
                            flashAnim.restart();
                        }
                        function onPasswordChanged() {
                            if (surface.lockState.password !== input.text)
                                input.text = surface.lockState.password;
                        }
                    }

                    SequentialAnimation {
                        id: flashAnim
                        PropertyAction { target: field; property: "flash"; value: true }
                        PauseAnimation { duration: Theme.fast }
                        PropertyAction { target: field; property: "flash"; value: false }
                        PauseAnimation { duration: Theme.fast }
                        PropertyAction { target: field; property: "flash"; value: true }
                        PauseAnimation { duration: Theme.fast }
                        PropertyAction { target: field; property: "flash"; value: false }
                        PauseAnimation { duration: Theme.fast }
                        PropertyAction { target: field; property: "flash"; value: true }
                        PauseAnimation { duration: Theme.move }
                        PropertyAction { target: field; property: "flash"; value: false }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        spacing: 12

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true

                            BarText {
                                anchors.centerIn: parent
                                text: surface.lockState.busy ? "…" : "Identifikation erforderlich"
                                color: Theme.muted
                                font.pixelSize: Theme.textBody
                                font.family: Theme.face(Theme.textBody)
                                font.letterSpacing: 2
                                visible: input.text.length === 0 && !field.flash
                            }

                            BarText {
                                id: noise
                                anchors.centerIn: parent
                                visible: field.flash
                                color: Theme.fg
                                font.pixelSize: Theme.textReadout
                                font.family: Theme.face(Theme.textReadout)
                                font.letterSpacing: 2
                                text: ""
                                Timer {
                                    running: field.flash
                                    repeat: true
                                    interval: 45
                                    triggeredOnStart: true
                                    onTriggered: {
                                        const g = "▒░▓█";
                                        let t = "";
                                        for (let i = 0; i < field.noiseLen; i++)
                                            t += g[Math.floor(Math.random() * g.length)];
                                        noise.text = t;
                                    }
                                }
                            }

                            Row {
                                anchors.centerIn: parent
                                visible: !field.flash
                                spacing: 4

                                Repeater {
                                    model: Math.min(input.text.length, 24)
                                    Rectangle {
                                        required property int index
                                        width: 10
                                        height: 16
                                        color: surface.lockState.error ? Theme.danger : Theme.fg
                                    }
                                }

                                Rectangle {
                                    width: 10
                                    height: 16
                                    color: Theme.accent
                                    visible: !surface.lockState.busy && input.text.length > 0
                                    opacity: clock.date.getSeconds() % 2 === 0 ? 1 : 0
                                }
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: input.forceActiveFocus()
                    }
                }

                BarText {
                    id: msgLine
                    Layout.alignment: Qt.AlignHCenter
                    property string full: surface.lockState.message
                    text: full.length ? full : " "
                    color: surface.lockState.error ? Theme.accent : Theme.muted
                    font.pixelSize: Theme.textBody
                    font.family: Theme.face(Theme.textBody)
                    font.letterSpacing: 2
                }
            }
        }
    }
}
