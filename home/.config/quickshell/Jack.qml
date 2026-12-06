pragma Singleton

import QtQuick
import Quickshell

// The magpie layer: replika or bartmoss. The layer mark on the display organizer's screen (DisplaysReplika /
// DisplaysBartmoss) flips it (next()); BlackIce.qml follows. Covert overrides it.
// Saved in ~/.local/state/quickshell/blackjack.
Singleton {
    // bartmoss on
    property alias on: jack.on
    readonly property string layer: jack.on ? "bartmoss" : "replika"
    function next(): void {
        jack.on = !jack.on;
    }
    // the layers' marks (the organizer screen, the desktop's datasheet), 11x11 for PixelIcon: Signalis's downward
    // triangle for Replika, broken signal bars for bartmoss
    readonly property var marks: [
        ["xxxxxxxxxxx", ".xxxxxxxxx.", ".xxxxxxxxx.", "..xxxxxxx..", "..xxxxxxx..", "...xxxxx...", "...xxxxx...", "....xxx....", "....xxx....", ".....x.....", "..........."],
        ["...........", "...........", "xxxxxxx....", "...........", "...xxxxxxxx", "...........", "xxx..xxxxx.", "...........", ".xxxxxx..xx", "...........", "..........."]
    ]
    readonly property color red: "#d41900"

    SavedFlag {
        id: jack
        name: "blackjack"
    }
}
