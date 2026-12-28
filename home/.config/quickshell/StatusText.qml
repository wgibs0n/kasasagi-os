import QtQuick

// A word on the bar's status line: the bar font at body size in capitals, one cell (Theme.cell) a character.
BarText {
    font.pixelSize: Theme.textBody
    font.capitalization: Font.AllUppercase
    font.features: { "tnum": 1 }
    height: Theme.row
}
