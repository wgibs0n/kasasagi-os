import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam

// Lock screen on ext-session-lock: if the shell dies while locked, Hyprland stays locked. Auth via
// /etc/pam.d/hyprlock (FIDO key: Enter then touch; password as fallback). `qs ipc call lock lock`; lock.sh
// falls back to hyprlock. The look is LockSurface.qml.
Scope {
    id: root

    property string password: ""
    property string message: ""
    property bool error: false
    property bool busy: false
    property bool unlocking: false
    property int attempts: 0   // failed tries since locking; the third raises the alarm
    property real requestedAt: 0   // when the current lock was asked for (Date.now())
    // kept here, not read off WlSessionLock.locked: Quickshell 0.3.2 drops `locked` on unlock without a signal
    property bool held: false
    function setHeld(on) {
        if (held === on)
            return;
        held = on;
        Panels.locked = on;
        console.info("lock: held =", on);
        syncMarker();
    }
    signal failed

    function lock() {
        // a fresh unconfirmed request is left alone (sleep fires two locks at once); an old one is stale (another
        // locker took over and unlocked), so it's asked for again
        if (sessionLock.secure)
            return;
        if (sessionLock.locked && Date.now() - requestedAt < 5000)
            return;
        if (sessionLock.locked)
            sessionLock.locked = false;
        requestedAt = Date.now();
        password = "";
        message = "";
        error = false;
        busy = false;
        unlocking = false;
        attempts = 0;
        sessionLock.locked = true;
        setHeld(true);
        Sound.play("lock");
    }

    function submit() {
        if (busy)
            return;
        busy = true;
        error = false;
        message = Theme.say("ABGLEICH LÄUFT…", "VERIFYING…");
        if (!pam.start()) {
            busy = false;
            error = true;
            message = Theme.say("SYSTEMFEHLER", "SYSTEM ERROR");
        }
    }

    PamContext {
        id: pam
        config: "hyprlock"

        // pam_u2f says touch the key; pam_unix asks for the password, which we already have
        onPamMessage: {
            if (responseRequired)
                respond(root.password);
            else if (message.length > 0)
                root.message = /touch|device|key/i.test(message) ? Theme.say("SCHLÜSSEL BERÜHREN", "TOUCH YOUR KEY") : message;
        }

        onCompleted: result => {
            root.busy = false;
            if (result === PamResult.Success) {
                root.message = "";
                root.attempts = 0;
                root.unlocking = true;
                Intruder.unlocked();
                Sound.play("unlock");
                unlockTimer.restart();
            } else {
                root.error = true;
                root.attempts++;
                root.message = root.attempts >= 3 ? Theme.say("ANOMALIE ERKANNT", "ANOMALY DETECTED")
                    : root.attempts === 2 ? Theme.say("KEIN ABGLEICH — NEUER VERSUCH", "NO MATCH — TRY AGAIN")
                    : Theme.say("KENNUNG ABGELEHNT", "ACCESS DENIED");
                root.password = "";
                Sound.play(root.attempts >= 3 ? "klaxon" : "error");
                // paranoid mode: a quiet picture of whoever's at the keyboard (Intruder.qml)
                Intruder.failed(root.attempts);
                root.failed();
            }
        }

        onError: err => {
            root.busy = false;
            root.error = true;
            root.message = Theme.say("SYSTEMFEHLER", "SYSTEM ERROR");
            Sound.play("error");
            root.failed();
        }
    }

    // let the fade-out play before releasing
    Timer {
        id: unlockTimer
        interval: 280
        onTriggered: {
            sessionLock.locked = false;
            root.setHeld(false);
            root.unlocking = false;
            root.password = "";
        }
    }

    // marker file while locked: if the shell crashes, run.sh restarts it and re-locks. One writer, so a quick
    // unlock and re-lock can't race; it catches up with `held` when it ends. A stale marker is cleared at start
    // (run.sh reads it before restarting, so nothing's lost).
    function syncMarker() {
        if (marker.running)
            return;
        marker.want = held;
        marker.running = true;
    }
    Process {
        id: marker
        property bool want: false
        command: ["sh", "-c", "d=\"${XDG_STATE_HOME:-$HOME/.local/state}/quickshell\"; if [ \"$1\" = 1 ]; then mkdir -p \"$d\" && touch \"$d/locked\"; else rm -f \"$d/locked\"; fi", "sh", want ? "1" : "0"]
        onExited: if (want !== root.held) root.syncMarker()
    }
    Component.onCompleted: syncMarker()

    WlSessionLock {
        id: sessionLock

        // fires on locking only, in 0.3.2 (see `held`)
        onLockedChanged: root.setHeld(locked)

        // secure is signalled reliably: released and not re-requested means the lock is over
        onSecureChanged: {
            console.info("lock: secure =", secure);
            if (!secure)
                Qt.callLater(() => {
                    if (!sessionLock.secure && !sessionLock.locked)
                        root.setHeld(false);
                });
        }

        LockSurface {
            lockState: root
        }
    }

    IpcHandler {
        target: "lock"
        function lock(): void {
            root.lock();
        }
        // true once the compositor confirmed it (lock.sh waits for that before falling back)
        function isLocked(): bool {
            return sessionLock.secure;
        }
        // `qs ipc call lock state`, for when the two disagree
        function state(): string {
            return "held=" + root.held + " locked=" + sessionLock.locked + " secure=" + sessionLock.secure;
        }
    }
}
