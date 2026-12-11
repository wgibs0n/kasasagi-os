import QtQuick

// A bar panel built on demand instead of at shell start: the panel's Component is only made into objects the first
// time it's wanted (opened, or `use()` for a call into it), then kept, so later opens are instant and keep their
// state. `warm` (ms after start) builds it in the background (asynchronous) before anyone asks; 0: only on demand.
//   LazyPanel {
//       id: panel
//       warm: 4000
//       BatteryPanel { screen: ... }     // the panel, as usual; `open` is driven from here
//   }
//   panel.open = !panel.open             // as before
//   panel.use(p => p.toggleTape())       // builds it now if it isn't yet
Item {
    id: lp
    property bool open: false
    // when to build it in the background, ms after start; 0 = never, only when wanted
    property int warm: 0
    default property Component panel
    readonly property var item: loader.item
    readonly property bool ready: loader.status === Loader.Ready

    // run f(panel) now, building the panel first (synchronously) if it isn't there yet
    function use(f) {
        loader.asynchronous = false;
        loader.active = true;
        return loader.item ? f(loader.item) : undefined;
    }

    onOpenChanged: if (open && !loader.active) {
        // asked for: build it right away, not a frame later
        loader.asynchronous = false;
        loader.active = true;
    }

    Timer {
        interval: Math.max(1, lp.warm)
        running: lp.warm > 0 && !loader.active
        onTriggered: {
            loader.asynchronous = true;
            loader.active = true;
        }
    }

    Loader {
        id: loader
        active: false
        sourceComponent: lp.panel
    }

    // open both ways: set from here, and the panel closing itself (Esc, a click outside) comes back
    Binding {
        target: loader.item
        property: "open"
        value: lp.open
        when: lp.ready
    }
    Connections {
        target: lp.ready ? loader.item : null
        function onOpenChanged() {
            if (lp.open !== loader.item.open)
                lp.open = loader.item.open;
        }
    }
}
