import QtQuick
import QtQuick.Layouts

// The rule between words on the bar's status line: a bar character in the frame grey.
StatusText {
    Layout.alignment: Qt.AlignVCenter
    text: "|"
    color: Theme.border
}
