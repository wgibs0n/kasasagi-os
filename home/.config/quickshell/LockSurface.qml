import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.UPower

// The lock screen on each monitor (Lock.qml drives it): backdrop, scanlines, a window with the clock and the
// password prompt; covert uses CovertLock.qml.
WlSessionLockSurface {
    id: surface
    required property var lockState

    color: Theme.covert ? "#0b0e12" : "#161616"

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
            NumberAnimation { duration: Theme.glitch ? 280 : 420; easing.type: Theme.motionEase }
        }

        // 1 device px every 4, so fractional scales don't round them unevenly
        Item {
            id: lines
            anchors.fill: parent
            visible: Theme.textured
            readonly property real dpr: Screen.devicePixelRatio || 1
            Repeater {
                model: Math.ceil(lines.height * lines.dpr / 4)
                Rectangle {
                    y: index * 4 / lines.dpr
                    width: lines.width
                    height: 1 / lines.dpr
                    color: Theme.fg
                    opacity: 0.035
                }
            }
        }

        // keyboard layout (matters for passwords) and battery
        RowLayout {
            visible: !Theme.covert
            anchors.right: parent.right
            anchors.rightMargin: 80
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 30
            spacing: 16

            Language {
                color: Theme.muted
                font.pixelSize: Theme.fontSize - 2
            }

            Battery {
                interactive: false
                visible: present   // nothing to say on mains
            }
        }

        // remote sessions, so you notice them before unlocking
        Column {
            anchors.left: parent.left
            anchors.leftMargin: 80
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 30
            spacing: 6
            visible: Ssh.active

            Repeater {
                model: Ssh.incoming
                StatusPill {
                    required property var modelData
                    kind: "danger"
                    blink: true
                    text: Theme.say("SSH EIN  ", "SSH IN  ") + (modelData.user ? modelData.user + "@" : "") + modelData.ip
                }
            }
            Repeater {
                model: Ssh.outgoing
                StatusPill {
                    required property var modelData
                    kind: "info"
                    text: Theme.say("SSH AUS  ", "SSH OUT  ") + modelData.target
                }
            }
        }

        // covert's lock screen, built only while covert is in force
        Loader {
            anchors.fill: parent
            active: Theme.covert
            focus: Theme.covert
            sourceComponent: CovertLock {
                focus: true
                lockState: surface.lockState
                date: clock.date
                host: Sys.host
                user: Quickshell.env("USER") ?? ""
                layoutCode: Keymap.name.includes("Latin American") ? "LA" : Keymap.name.startsWith("Spanish") ? "ES"
                    : Keymap.name.startsWith("English") ? "US" : Keymap.name.slice(0, 2).toUpperCase()
                batteryText: UPower.displayDevice?.isLaptopBattery || UPower.displayDevice?.isPresent
                    ? Math.round(UPower.displayDevice.percentage <= 1 ? UPower.displayDevice.percentage * 100 : UPower.displayDevice.percentage) + "%" : ""
                onKeyPressed: key => Sound.key(key)
            }
        }

        Item {
            id: win
            visible: !Theme.covert
            anchors.centerIn: parent
            width: 520
            height: body.implicitHeight + 80
            scale: 1.3
            transform: Translate { id: shake }
            SequentialAnimation {
                id: shakeAnim
                NumberAnimation { target: shake; property: "x"; to: -14; duration: 40 }
                NumberAnimation { target: shake; property: "x"; to: 12; duration: 60 }
                NumberAnimation { target: shake; property: "x"; to: -8; duration: 50 }
                NumberAnimation { target: shake; property: "x"; to: 5; duration: 50 }
                NumberAnimation { target: shake; property: "x"; to: 0; duration: 40 }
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
                anchors.topMargin: 40
                anchors.leftMargin: 24
                anchors.rightMargin: 24
                spacing: 6

                // German only
                BarText {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.bottomMargin: 6
                    text: Theme.say("GESPERRT", "LOCKED")
                    color: Theme.muted
                    font.pixelSize: 11
                    font.letterSpacing: 3
                }

                // Rubik Mono One, bundled in fonts/
                BarText {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatDateTime(clock.date, "HH:mm")
                    color: Theme.accent
                    font.family: Theme.wideFont
                    font.pixelSize: 80
                    font.capitalization: Font.MixedCase
                }

                BarText {
                    Layout.alignment: Qt.AlignHCenter
                    text: Theme.english ? Qt.locale("en_US").toString(clock.date, "dddd, MMMM d") : Qt.locale("de_DE").toString(clock.date, "dddd, d MMMM")
                    color: Theme.muted
                    font.pixelSize: 16
                    font.letterSpacing: 2
                }
                RowLayout {
                    visible: Weather.ready
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 2
                    spacing: 8
                    BarText {
                        text: Theme.glyph(Weather.icon(Weather.code, Weather.night))
                        font.family: Theme.iconFont
                        font.pixelSize: 18
                        color: Theme.muted
                    }
                    BarText {
                        text: Weather.temp + "°  ·  " + Weather.words(Weather.code, !Theme.english)
                        color: Theme.muted
                        font.pixelSize: 14
                        font.letterSpacing: 2
                    }
                }

                Rectangle {
                    id: field
                    Layout.fillWidth: true
                    Layout.topMargin: 22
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
                        // covert's own input has the keyboard
                        focus: !Theme.covert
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
                        PauseAnimation { duration: 110 }
                        PropertyAction { target: field; property: "flash"; value: false }
                        PauseAnimation { duration: 90 }
                        PropertyAction { target: field; property: "flash"; value: true }
                        PauseAnimation { duration: 110 }
                        PropertyAction { target: field; property: "flash"; value: false }
                        PauseAnimation { duration: 90 }
                        PropertyAction { target: field; property: "flash"; value: true }
                        PauseAnimation { duration: 260 }
                        PropertyAction { target: field; property: "flash"; value: false }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 12

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true

                            BarText {
                                anchors.centerIn: parent
                                text: surface.lockState.busy ? "…" : Theme.say("IDENTIFIKATION ERFORDERLICH", "IDENTIFICATION REQUIRED")
                                color: Theme.muted
                                font.pixelSize: 13
                                font.letterSpacing: 2
                                visible: input.text.length === 0 && !field.flash
                            }

                            BarText {
                                id: noise
                                anchors.centerIn: parent
                                visible: field.flash
                                color: Theme.fg
                                font.pixelSize: 16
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
                                spacing: 5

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
                    font.pixelSize: 13
                    font.letterSpacing: 2
                }
            }
        }
    }
}
