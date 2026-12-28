import QtQuick

// A word on the bar's status line: the bar font at body size in its own case (the status line is written in
// lowercase, like a terminal's), one cell (Theme.cell) a character.
BarText {
    font.pixelSize: Theme.textBody
    font.capitalization: Font.MixedCase
    font.features: { "tnum": 1 }
    height: Theme.row
}
