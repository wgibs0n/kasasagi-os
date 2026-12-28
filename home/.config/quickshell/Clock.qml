import QtQuick
import QtQuick.Layouts
import Quickshell

// Bar clock and date on the status line, in the center. Click: CalendarPanel (notifications are under the
// calendar; the msg count on the right opens it too).
Item {
    id: root
    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // the day, then the time in accent: mon 28 dec  14:52
    StatusText {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.StyledText
        text: Qt.locale("en_GB").toString(clock.date, "ddd d MMM").toLowerCase() + "&nbsp;&nbsp;<font color='"
            + Theme.accent + "'>" + Qt.formatDateTime(clock.date, "HH:mm") + "</font>"
        color: Theme.fg
    }

    HitArea {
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
}
