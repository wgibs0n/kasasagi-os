import QtQuick

// The organizer's arrangement board: a phosphor screen, the grid at the layout's scale as crosshairs, the monitors as
// blueprint tiles. `org` is Displays.qml.
Item {
    id: board
    required property var org

    readonly property var world: org.field
    readonly property real k: Math.min(width / world.w, height / world.h)
    readonly property real ox: (width - world.w * k) / 2
    readonly property real oy: (height - world.h * k) / 2

    Canvas {
        id: slots
        anchors.fill: parent
        readonly property var w: board.world
        onWChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const k = board.k, c = org.cell * k, nx = Math.round(w.w / org.cell), ny = Math.round(w.h / org.cell);
            ctx.lineWidth = 1;
            ctx.strokeStyle = String(Qt.alpha(Theme.paper, Theme.low));
            ctx.beginPath();
            for (let i = 0; i <= nx; i++)
                for (let j = 0; j <= ny; j++) {
                    const px = Math.round(board.ox + i * c) + 0.5, py = Math.round(board.oy + j * c) + 0.5;
                    ctx.moveTo(px - 3, py); ctx.lineTo(px + 3, py);
                    ctx.moveTo(px, py - 3); ctx.lineTo(px, py + 3);
                }
            ctx.stroke();
        }
    }

    // alignment guides while carrying
    Repeater {
        model: org.guides
        Rectangle {
            required property var modelData
            readonly property bool vert: modelData.axis === "x"
            z: 3
            x: vert ? Math.round(board.ox + (modelData.v - board.world.x) * board.k) : board.ox
            y: vert ? board.oy : Math.round(board.oy + (modelData.v - board.world.y) * board.k)
            width: vert ? 1 : board.world.w * board.k
            height: vert ? board.world.h * board.k : 1
            color: Theme.paper
            opacity: Theme.high
        }
    }

    // the carried monitor's ghost
    Rectangle {
        readonly property var r: org.lifted ? org.rect(org.lifted) : null
        visible: org.carrying && r !== null
        x: r ? board.ox + (r.x - board.world.x) * board.k : 0
        y: r ? board.oy + (r.y - board.world.y) * board.k : 0
        width: r ? r.w * board.k : 0
        height: r ? r.h * board.k : 0
        color: "transparent"
        border.width: 1
        border.color: Qt.alpha(Theme.paper, Theme.low)
    }

    Repeater {
        model: org.mons
        Item {
            id: tile
            required property var modelData
            required property int index
            readonly property var r: org.rect(modelData)
            readonly property bool chosen: index === org.sel
            readonly property bool held: chosen && org.carrying
            readonly property bool small: width < 160
            visible: !modelData.off
            x: board.ox + (r.x - board.world.x) * board.k - (held ? 6 : 0)
            y: board.oy + (r.y - board.world.y) * board.k - (held ? 6 : 0)
            width: r.w * board.k
            height: r.h * board.k
            z: held ? 2 : chosen ? 1 : 0
            Behavior on x {
                NumberAnimation { duration: Theme.fast; easing.type: Theme.ease }
            }
            Behavior on y {
                NumberAnimation { duration: Theme.fast; easing.type: Theme.ease }
            }

            Rectangle {
                visible: tile.held
                x: 6
                y: 6
                width: parent.width
                height: parent.height
                color: Qt.alpha(Theme.black, Theme.mid)
            }
            // blueprint outlines, the chosen one solid with its lines cut out
            Canvas {
                anchors.fill: parent
                readonly property bool solid: tile.chosen
                readonly property int turn: tile.modelData.transform
                onSolidChanged: requestPaint()
                onTurnChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    const g = getContext("2d");
                    g.reset();
                    const w = width, h = height, ink = String(Theme.paper), cut = String(Theme.well);
                    if (solid) {
                        g.fillStyle = ink;
                        g.fillRect(0, 0, w, h);
                    }
                    g.strokeStyle = solid ? cut : ink;
                    g.lineWidth = 2;
                    g.strokeRect(1, 1, w - 2, h - 2);
                    g.lineWidth = 1;
                    g.strokeRect(6.5, 6.5, w - 13, h - 13);
                    g.save();
                    g.beginPath();
                    const b = 9;
                    const band = turn === 0 ? [7, 7, w - 14, b] : turn === 2 ? [7, h - 7 - b, w - 14, b] : turn === 1 ? [7, 7, b, h - 14] : [w - 7 - b, 7, b, h - 14];
                    g.rect(band[0], band[1], band[2], band[3]);
                    g.clip();
                    g.beginPath();
                    for (let d = -h; d < w + h; d += 5) {
                        g.moveTo(d, 0);
                        g.lineTo(d + h, h);
                    }
                    g.stroke();
                    g.restore();
                }
            }
            Text {
                anchors.centerIn: parent
                text: tile.modelData.name
                color: tile.chosen ? Theme.well : Theme.paper
                font.family: Theme.face(tile.small ? Theme.titleSmall : Theme.title)
                font.pixelSize: tile.small ? Theme.titleSmall : Theme.title
            }
            Item {
                visible: tile.chosen
                x: Math.round(tile.width * 0.2)
                y: -30
                Rectangle {
                    x: 0
                    y: 18
                    width: 1
                    height: 12
                    color: Theme.paper
                }
                Rectangle {
                    x: 0
                    y: 18
                    width: leaderText.implicitWidth + 6
                    height: 1
                    color: Theme.paper
                }
                Text {
                    id: leaderText
                    x: 6
                    y: 0
                    text: tile.modelData.mode.split("@")[0].replace("x", " × ") + " · " + Math.round(Number(tile.modelData.mode.split("@")[1])) + " HZ"
                    color: Theme.paper
                    font.family: Theme.face(Theme.textReadout)
                    font.pixelSize: Theme.textReadout
                }
            }
        }
    }
}
