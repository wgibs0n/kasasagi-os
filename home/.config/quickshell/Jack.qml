pragma Singleton

import QtQuick
import Quickshell

// The magpie layer: replika, bartmoss or cogitator. The layer mark on the display organizer's screen
// (DisplaysReplika / DisplaysBartmoss) steps through them (next()); BlackIce.qml follows. Covert overrides it.
// Saved in ~/.local/state/quickshell/blackjack (bartmoss) and .../cogitator.
Singleton {
    // cogitator is parked (plan.txt): the code stays, but the layer mark skips it and a saved "on" is ignored, so the
    // mark steps Replika <-> bartmoss only. Set to false to bring it back.
    readonly property bool cogParked: true
    // bartmoss on
    property alias on: jack.on
    readonly property string layer: jack.on ? "bartmoss" : cog.on && !cogParked ? "cogitator" : "replika"
    // Replika -> bartmoss -> cogitator -> Replika (cogitator skipped while parked)
    function next(): void {
        if (jack.on) {
            jack.on = false;
            cog.on = !cogParked;
        } else if (cog.on && !cogParked) {
            cog.on = false;
        } else {
            jack.on = true;
        }
    }
    // the layers' marks (the organizer screen, the desktop's datasheet), 11x11 for PixelIcon: Signalis's downward
    // triangle for Replika, broken signal bars for bartmoss, the skull-cog for cogitator
    readonly property var marks: [
        ["xxxxxxxxxxx", ".xxxxxxxxx.", ".xxxxxxxxx.", "..xxxxxxx..", "..xxxxxxx..", "...xxxxx...", "...xxxxx...", "....xxx....", "....xxx....", ".....x.....", "..........."],
        ["...........", "...........", "xxxxxxx....", "...........", "...xxxxxxxx", "...........", "xxx..xxxxx.", "...........", ".xxxxxx..xx", "...........", "..........."],
        ["..x.x.x.x..", ".xxxxxxxxx.", "xx.......xx", ".x.xx.xx.x.", "xx.xx.xx.xx", ".x...x...x.", "xx..x.x..xx", ".x.......x.", "xx.x.x.x.xx", ".xxxxxxxxx.", "..x.x.x.x.."]
    ]
    readonly property color red: "#d41900"

    SavedFlag {
        id: jack
        name: "blackjack"
    }
    SavedFlag {
        id: cog
        name: "cogitator"
    }
}
