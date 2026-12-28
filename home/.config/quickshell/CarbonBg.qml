import QtQuick

// Panel surface. Replika: grain and scanlines like the backdrop, as tiled textures (textures/, made by
// tools/grain.qml), so a resize costs nothing.
Item {
    component Tile: Image {
        anchors.fill: parent
        fillMode: Image.Tile
        // from the top-left, so the scanlines start on the first row (Tile centres by default)
        horizontalAlignment: Image.AlignLeft
        verticalAlignment: Image.AlignTop
    }

    // Replika
    Rectangle {
        anchors.fill: parent
        color: "#161616"
        Tile { source: Qt.resolvedUrl("textures/grain-panel.png") }
        Tile { source: Qt.resolvedUrl("textures/scan.png") }
    }
}
