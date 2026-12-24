import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell

// Bar clock and date. Click: CalendarPanel (notifications are under the calendar). Replika dates it like a Casio /
// Seiko LCD: the weekday as two letters in a lit cell, then the day and month, and the watch's tiny alarm bell
// beside the time while unread notifications wait.
Item {
    id: root
    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    RowLayout {
        id: row
        anchors.fill: parent
        spacing: 10

        Row {
            spacing: 0
            BarText {
                text: Qt.formatDateTime(clock.date, "HH")
                color: Theme.clock
                font.family: Theme.font
                font.weight: Font.Medium
                font.features: { "tnum": 1 }
                renderType: Text.NativeRendering
            }
            BarText {
                id: colon
                text: ":"
                color: Theme.clock
                font.family: Theme.font
                font.weight: Font.Medium
                renderType: Text.NativeRendering
                // the colon blinks, except in covert
                Timer {
                    running: !Theme.icons
                    interval: 1000
                    repeat: true
                    onTriggered: colon.opacity = colon.opacity > 0.5 ? 0.15 : 1
                    onRunningChanged: if (!running) colon.opacity = 1
                }
            }
            BarText {
                text: Qt.formatDateTime(clock.date, "mm")
                color: Theme.clock
                font.family: Theme.font
                font.weight: Font.Medium
                font.features: { "tnum": 1 }
                renderType: Text.NativeRendering
            }
        }

        Shape {
            visible: !Theme.icons
            Layout.preferredWidth: 10
            Layout.preferredHeight: 9
            Layout.alignment: Qt.AlignVCenter
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: Theme.accentFg
                strokeColor: "transparent"
                startX: 2.5
                startY: 0
                PathLine { x: 7.5; y: 0 }
                PathLine { x: 10; y: 4.5 }
                PathLine { x: 7.5; y: 9 }
                PathLine { x: 2.5; y: 9 }
                PathLine { x: 0; y: 4.5 }
                PathLine { x: 2.5; y: 0 }
            }
        }

        // the alarm bell: dome, rim and clapper in pixels
        Item {
            visible: !Theme.icons && Notifs.unseen > 0
            Layout.preferredWidth: 9
            Layout.preferredHeight: 10
            Layout.alignment: Qt.AlignVCenter
            Rectangle { x: 3; y: 0; width: 3; height: 1; color: Theme.clockDate }
            Rectangle { x: 2; y: 1; width: 5; height: 2; color: Theme.clockDate }
            Rectangle { x: 1; y: 3; width: 7; height: 4; color: Theme.clockDate }
            Rectangle { x: 0; y: 7; width: 9; height: 1; color: Theme.clockDate }
            Rectangle { x: 4; y: 8; width: 1; height: 2; color: Theme.clockDate }
        }

        Row {
            visible: !Theme.icons
            Layout.alignment: Qt.AlignVCenter
            spacing: 6
            // the weekday's LCD cell: two letters, lit
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: wday.implicitWidth + 8
                height: 16
                color: Theme.clockDate
                BarText {
                    id: wday
                    anchors.centerIn: parent
                    text: (Theme.english ? Qt.locale("en_US") : Qt.locale("de_DE")).toString(clock.date, "ddd").slice(0, 2)
                    color: Theme.bg
                    font.family: Theme.font
                    font.weight: Font.Bold
                    font.pixelSize: Theme.fontSize - 2
                    font.letterSpacing: 1
                }
            }
            BarText {
                anchors.verticalCenter: parent.verticalCenter
                text: Theme.english ? Qt.formatDateTime(clock.date, "MM-dd") : Qt.formatDateTime(clock.date, "dd.MM")
                color: Theme.clockDate
                font.family: Theme.font
                font.weight: Font.Medium
                font.features: { "tnum": 1 }
                renderType: Text.NativeRendering
            }
        }

        BarText {
            visible: Theme.icons
            text: Theme.english ? Qt.locale("en_US").toString(clock.date, "dddd, MMM d") : Qt.locale("de_DE").toString(clock.date, "dddd, d. MMM")
            color: Theme.clockDate
            font.family: Theme.font
            font.weight: Font.Medium
            renderType: Text.NativeRendering
        }
    }

    HitArea {
        id: tipArea
        padX: 0
        padY: 0
        onClicked: calendar.open = !calendar.open
    }

    // built on first open (LazyPanel.qml)
    LazyPanel {
        id: calendar
        CalendarPanel {
            anchor: root
            screen: root.QsWindow.window?.screen ?? null
        }
    }

    // `qs ipc call calendar toggle` / `notifications toggle` (Panels.qml): open on the focused screen
    Connections {
        target: Panels
        function onCalendar(action) {
            const here = root.QsWindow.window?.screen?.name === Theme.focusedScreen?.name;
            calendar.open = here && !calendar.open;
        }
    }

    // covert: hover tooltip
    HoverTip {
        suppress: calendar.open
        target: tipArea
        text: "Calendar" + (Notifs.unseen > 0 ? " · " + Notifs.unseen + " NEW" : "")
        hints: [["CLICK", "Calendar and inbox"]]
    }
}
