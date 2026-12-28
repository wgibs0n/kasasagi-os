import QtQuick
import QtQuick.Layouts

// The chassis frame round the screen, in the rim niri leaves between the windows and the screen edge (config.kdl:
// gaps 8 + struts 8 at the sides and bottom, the gap under the bar): a hairline frame, chunky chamfered brackets at the
// corners, and along the bottom the feed rail, after Ono-Sendai's consoles. Drawn behind the windows (Backdrop.qml),
// static apart from the feed's words.
Item {
    id: frame
    // the frame's line, from the screen edge; the top one sits in the gap under the bar
    readonly property int inset: 6
    readonly property int topLine: Theme.barHeight + 3
    readonly property int arm: 56
    readonly property int chamfer: 8
    readonly property color ink: Theme.edge
    readonly property color bracket: Theme.border

    // the hairline and the four brackets, painted once per size
    Canvas {
        id: lines
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const g = getContext("2d");
            g.reset();
            const l = frame.inset + 0.5, t = frame.topLine + 0.5, r = width - frame.inset - 0.5, b = height - frame.inset - 0.5;
            // the hairline, the bottom left to the rail
            g.strokeStyle = String(frame.ink);
            g.lineWidth = 1;
            g.beginPath();
            g.moveTo(l, b);
            g.lineTo(l, t);
            g.lineTo(r, t);
            g.lineTo(r, b);
            g.stroke();
            // the brackets: 3 px, the outer corner cut at 45 degrees
            g.strokeStyle = String(frame.bracket);
            g.lineWidth = 3;
            g.lineJoin = "miter";
            const a = frame.arm, c = frame.chamfer;
            const corner = (x, y, dx, dy) => {
                g.beginPath();
                g.moveTo(x, y + dy * a);
                g.lineTo(x, y + dy * c);
                g.lineTo(x + dx * c, y);
                g.lineTo(x + dx * a, y);
                g.stroke();
            };
            corner(l + 1, t + 1, 1, 1);
            corner(r - 1, t + 1, -1, 1);
            corner(l + 1, b - 1, 1, -1);
            corner(r - 1, b - 1, -1, -1);
        }
    }

    // the bottom rail: the feed between double chevrons, a wire to a square dot, the station's tag
    RowLayout {
        id: rail
        x: frame.inset + frame.arm + 4
        width: parent.width - 2 * x
        y: parent.height - frame.inset - height / 2
        height: 12
        spacing: 2
        readonly property bool live: NetState.kind !== "none"

        component Head: Item {
            id: head
            property bool back: false
            Layout.alignment: Qt.AlignVCenter
            width: 4
            height: 7
            Repeater {
                model: 4
                Rectangle {
                    required property int index
                    x: head.back ? index : 3 - index
                    y: 3 - index
                    width: 1
                    height: 1 + 2 * index
                    color: frame.bracket
                }
            }
        }
        component Wire: Rectangle {
            Layout.alignment: Qt.AlignVCenter
            implicitHeight: 1
            color: frame.ink
        }

        Wire {
            Layout.preferredWidth: 24
        }
        Head {}
        Head {}
        BarText {
            Layout.alignment: Qt.AlignVCenter
            Layout.leftMargin: 4
            Layout.rightMargin: 4
            text: "Feed:" + (rail.live ? "Live" : "Lost")
            color: rail.live ? Theme.fg : Theme.warn
            font.pixelSize: Theme.textMicro
            font.family: Theme.face(Theme.textMicro)
            font.letterSpacing: 1
        }
        Head {
            back: true
        }
        Head {
            back: true
        }
        Wire {
            Layout.fillWidth: true
        }
        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: 4
            implicitHeight: 4
            color: frame.bracket
        }
        BarText {
            Layout.alignment: Qt.AlignVCenter
            Layout.leftMargin: 6
            Layout.rightMargin: 6
            text: (Sys.host || "Terminal") + " · " + (rail.live ? "Online" : "Offline")
            color: Theme.muted
            font.pixelSize: Theme.textMicro
            font.family: Theme.face(Theme.textMicro)
            font.letterSpacing: 1
        }
        Wire {
            Layout.preferredWidth: 24
        }
    }
}
