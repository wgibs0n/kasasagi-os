import QtQuick
import QtQuick.Shapes

// A keycap legend (Replika): a thin rounded box with a mark inside, drawn like the legends on an ISO keyboard's
// keys. `glyph`: "bang" (!), "query" (?) or "logout" (an arrow leaving its box through the open right side).
// Drawn on a 16-unit grid and scaled to `size`, so the stroke keeps its proportion at any size.
Item {
    id: key
    property string glyph: "bang"
    property color color: Theme.fg
    property real size: 16
    // line weight in grid units: 1.5 reads as one clean pixel-and-a-half at bar size
    property real weight: 1.5
    implicitWidth: size
    implicitHeight: size

    readonly property var paths: ({
        // the box closed all round, the mark in it; dots are square, as a stroke's flat-capped stub
        "bang": "M8 4.2V9.6M8 11.3V12.6",
        "query": "M5.6 6.3Q5.6 4.1 8 4.1Q10.4 4.1 10.4 6.2Q10.4 7.6 8.6 8.4Q8 8.7 8 9.6V9.9M8 11.4V12.7",
        // a landscape box, open on the right where the arrow leaves, corners rounded like the closed box's
        "logout": "M12 6.4V6A2 2 0 0 0 10 4H3.5A2 2 0 0 0 1.5 6V10A2 2 0 0 0 3.5 12H10A2 2 0 0 0 12 10V9.6M5.2 8H15M12.9 5.9L15 8L12.9 10.1"
    })
    readonly property bool boxed: glyph !== "logout"

    Shape {
        width: 16
        height: 16
        scale: key.size / 16
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer

        // the key's box: a 13-unit square, corners rounded like a keycap's legend frame
        ShapePath {
            strokeColor: key.boxed ? key.color : "transparent"
            strokeWidth: key.weight
            fillColor: "transparent"
            startX: 4.5
            startY: 1.5
            PathLine { x: 11.5; y: 1.5 }
            PathArc { x: 14.5; y: 4.5; radiusX: 3; radiusY: 3 }
            PathLine { x: 14.5; y: 11.5 }
            PathArc { x: 11.5; y: 14.5; radiusX: 3; radiusY: 3 }
            PathLine { x: 4.5; y: 14.5 }
            PathArc { x: 1.5; y: 11.5; radiusX: 3; radiusY: 3 }
            PathLine { x: 1.5; y: 4.5 }
            PathArc { x: 4.5; y: 1.5; radiusX: 3; radiusY: 3 }
        }
        ShapePath {
            strokeColor: key.color
            strokeWidth: key.weight
            fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            joinStyle: ShapePath.MiterJoin
            PathSvg { path: key.paths[key.glyph] ?? "" }
        }
    }
}
