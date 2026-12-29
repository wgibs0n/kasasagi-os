pragma Singleton

import QtQuick
import Quickshell

// One bar menu open at a time: DropPanels register here and the others close. A menu closes by its trigger, Esc or
// another menu opening, never by a click elsewhere, so that click always reaches the window under it.
Singleton {
    id: menus
    signal opened(var who)
    property var current: null
    onOpened: who => menus.current = who
    function closed(who): void {
        if (current === who)
            current = null;
    }
}
