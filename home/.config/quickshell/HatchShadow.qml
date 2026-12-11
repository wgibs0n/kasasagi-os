import QtQuick

// A hard drop shadow printed as a checkerboard in the mode's accent, offset down-right of its parent; Replika,
// not covert. Only the strips that show past the window are drawn, so it works under see-through frames.
// Drawn on the GPU (shaders/hatch.frag), not a Canvas: resizing costs nothing, so a panel can unfold without
// the main thread repainting the pattern every frame.
//   HatchShadow {}   (a child of the window's container; it follows its fade and scale)
Item {
    id: hs
    property int offset: 14
    property int dot: 2
    property color color: Theme.accent
    // the gaps between the checks, solid so nothing behind shows through
    property color ground: Theme.bg
    visible: !Theme.covert
    x: offset
    y: offset
    width: parent ? parent.width : 0
    height: parent ? parent.height : 0
    z: -1

    // where the window above stops covering the shadow, on whole checks
    readonly property real inX: Math.floor((width - offset) / dot) * dot
    readonly property real inY: Math.floor((height - offset) / dot) * dot

    component Strip: ShaderEffect {
        readonly property vector2d size: Qt.vector2d(width, height)
        readonly property vector2d origin: Qt.vector2d(x, y)
        readonly property real check: hs.dot
        readonly property color color: hs.color
        readonly property color ground: hs.ground
        fragmentShader: Qt.resolvedUrl("shaders/hatch.frag.qsb")
    }
    // right of the window, down to its bottom edge
    Strip {
        x: hs.inX
        y: 0
        width: Math.max(0, hs.width - hs.inX)
        height: Math.max(0, hs.inY)
    }
    // below the window, the full width
    Strip {
        x: 0
        y: hs.inY
        width: hs.width
        height: Math.max(0, hs.height - hs.inY)
    }
}
