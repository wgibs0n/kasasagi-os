import QtQuick
import QtQuick.Shapes

// A keycap legend: a thin rounded box with a mark inside, drawn like the legends on an ISO keyboard's
// keys. `glyph`, boxed: "bang" (!), "query" (?), "delete" (X); open: "logout" (an arrow leaving its box through the
// open right side), "return" (the hooked arrow), "tab" (an arrow to a bar), "shift" (the hollow arrow), "caps" (the hollow
// arrow over a bar), "up", "down", "left", "right".
// Drawn on a 16-unit grid and scaled to `size`, so the stroke keeps its proportion at any size.
Item {
    id: key
    property string glyph: "bang"
    property color color: Theme.fg
    // a legend is set at the size of the text it sits with (Theme.textBody, textReadout) or as an icon
    property real size: Theme.iconSmall
    // line weight in grid units: 1.5 reads as one clean pixel-and-a-half at bar size
    property real weight: 1.5
    implicitWidth: size
    implicitHeight: size

    readonly property var paths: ({
        // the box closed all round, the mark in it; dots are square, as a stroke's flat-capped stub
        "bang": "M8 4.2V9.6M8 11.3V12.6",
        "query": "M5.6 6.3Q5.6 4.1 8 4.1Q10.4 4.1 10.4 6.2Q10.4 7.6 8.6 8.4Q8 8.7 8 9.6V9.9M8 11.4V12.7",
        // a landscape box, open on the right where the arrow leaves, corners rounded like the closed box's
        "logout": "M12 6.4V6A2 2 0 0 0 10 4H3.5A2 2 0 0 0 1.5 6V10A2 2 0 0 0 3.5 12H10A2 2 0 0 0 12 10V9.6M5.2 8H15M12.9 5.9L15 8L12.9 10.1",
        "delete": "M5.4 5.4L10.6 10.6M10.6 5.4L5.4 10.6",
        "return": "M13 2.5V10H3.6M6.4 7.2L3.6 10L6.4 12.8",
        "tab": "M1.5 8H12.4M9.6 5.2L12.4 8L9.6 10.8M14.3 3.5V12.5",
        "shift": "M8 1.8L14.2 8.6H10.9V14.2H5.1V8.6H1.8Z",
        "caps": "M8 1.2L13.6 7.4H10.6V11H5.4V7.4H2.4ZM5.4 14.2H10.6",
        "up": "M8 14V2.6M4.8 5.8L8 2.6L11.2 5.8",
        "down": "M8 2V13.4M4.8 10.2L8 13.4L11.2 10.2",
        "left": "M14 8H2.6M5.8 4.8L2.6 8L5.8 11.2",
        "right": "M2 8H13.4M10.2 4.8L13.4 8L10.2 11.2"
    })
    readonly property bool boxed: ["bang", "query", "delete"].includes(glyph)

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
