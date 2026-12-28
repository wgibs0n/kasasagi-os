import QtQuick

// A word on the bar's status line: the bar font in its own case (the status line is written in lowercase, like a
// terminal's), so labels and values read as typed text.
BarText {
    font.capitalization: Font.MixedCase
    font.features: { "tnum": 1 }
}
