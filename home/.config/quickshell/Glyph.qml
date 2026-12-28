import QtQuick

// An icon by its Carbon name (icons/carbon) in one colour, at `size`: Theme.iconSmall (16), Theme.icon (20) or
// Theme.iconLarge (24).
Item {
    id: glyph
    property string icon: ""
    property color ink: Theme.fg
    property int size: Theme.iconSmall

    implicitWidth: size
    implicitHeight: size

    CarbonIcon {
        anchors.centerIn: parent
        name: glyph.icon
        size: glyph.size
        color: glyph.ink
    }
}
