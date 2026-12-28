import QtQuick
import QtQuick.Layouts
import Quickshell

// Bar telemetry badge (監視), first on the status line. Click: the telemetry window. Doubles as the recording timer and the
// share alert. Alarm colours come from Ssh, Sys and Privacy, below.
Item {
    id: status
    property bool open: false

    // while recording and sharing at once, the two alternate
    property bool alt: false
    readonly property string mode: Recorder.recording && (!ScreenShare.sharing || !alt) ? "rec" : ScreenShare.sharing ? "share" : "idle"
    Timer {
        interval: 2500
        running: Recorder.recording && ScreenShare.sharing
        repeat: true
        onTriggered: status.alt = !status.alt
    }

    // by alarm: cyan own SSH out, yellow failed logins / mic or camera in use, flashing for an incoming SSH session
    // or a critical CPU temperature
    readonly property string alarm: Ssh.incoming.length > 0 || Sys.critical ? "critical"
        : Ssh.failed > 0 || (Paranoid.on && (Privacy.mic || Privacy.cam)) ? "warn"
        : Ssh.outgoing.length > 0 ? "info" : ""
    property bool blink: false
    Timer {
        running: status.alarm === "critical" && !status.open
        interval: 450
        repeat: true
        onTriggered: status.blink = !status.blink
        onRunningChanged: if (!running) status.blink = false
    }
    // the word in the alarm's colour: accent, warn, cyan, white while the critical one blinks
    readonly property color idleInk: alarm === "critical" ? (blink ? Theme.fg : Theme.accent)
        : alarm === "warn" ? Theme.warn : alarm === "info" ? Theme.cyan : Theme.accent

    implicitWidth: word.implicitWidth
    implicitHeight: word.implicitHeight
    Layout.alignment: Qt.AlignVCenter

    // 監視 at rest (the telemetry window), rec and the time while recording, share while the screen is shared: written in
    // reverse, in the alarm's colour (white while the panel is open)
    StatusPart {
        id: word
        anchors.verticalCenter: parent.verticalCenter
        filled: true
        strong: status.mode !== "idle"
        family: status.mode === "idle" ? Theme.fontCjk : ""
        value: status.mode === "rec" ? "rec " + String(Math.floor(Recorder.elapsed / 60)).padStart(2, "0") + ":" + String(Recorder.elapsed % 60).padStart(2, "0")
            : status.mode === "share" ? "share" : "監視"
        color: status.mode === "rec" ? Theme.fg : status.mode === "share" ? Theme.warn : status.open ? Theme.fg : status.idleInk
        Pulse on opacity {
            running: status.mode !== "idle"
            onRunningChanged: if (!running) word.opacity = 1
        }
    }

    HitArea {
        padX: 0
        padY: 0
        // while recording, a click stops it
        onClicked: status.mode === "rec" ? Recorder.stop() : status.open = !status.open
    }

    // `qs ipc call status toggle|reveal|dismiss` (Panels.qml; also the three-finger swipes)
    Connections {
        target: Panels
        function onStatus(action) {
            const here = status.QsWindow.window?.screen?.name === Theme.focusedScreen?.name;
            status.open = action === "dismiss" ? false : action === "reveal" ? here : here && !status.open;
        }
    }

    // built on first open (LazyPanel.qml)
    LazyPanel {
        id: monitor
        // the panel closing itself comes back to status.open
        onOpenChanged: if (status.open !== open) status.open = open
        DropPanel {
            title: "Monitoring"
            panelWidth: telemetry.implicitWidth + 4
            panelHeight: telemetry.implicitHeight + 2
            // its own `open`: LazyPanel passes the change back out to status.open
            onCloseRequested: open = false
            hoverOpen: false

            Telemetry {
                id: telemetry
            }
        }
    }
    Binding {
        target: monitor
        property: "open"
        value: status.open
    }
    // set from out here: inside the Loader, `status` reads as the Loader's own status (an int), not this badge
    Binding {
        target: monitor.item
        property: "anchorItem"
        value: status
        when: monitor.ready
    }
}
