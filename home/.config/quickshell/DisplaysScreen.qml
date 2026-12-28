import QtQuick

// The organizer: a phosphor screen, edge to edge (DisplayBoard, the chosen display drawn and described,
// the keys on its foot), Replika's mark in its header. `org` is Displays.qml.
Item {
    id: crt
    required property var org
    anchors.fill: parent
    readonly property var m: org.mons[org.sel] ?? null
    readonly property var r: m ? org.rect(m) : null
    readonly property color phDim: Qt.alpha(Theme.paper, Theme.mid)
    MouseArea {
        anchors.fill: parent
    }

    property real pwr: 1
    SequentialAnimation {
        id: powerOn
        NumberAnimation { target: crt; property: "pwr"; from: 0.004; to: 0.004; duration: Theme.tick }
        NumberAnimation { target: crt; property: "pwr"; to: 1; duration: Theme.move; easing.type: Theme.ease }
    }
    // built on open: the screen powers on then
    Component.onCompleted: powerOn.restart()
    Connections {
        target: org
        function onOpenChanged() {
            if (org.open)
                powerOn.restart();
        }
        function onSelChanged() {
            flick.restart();
            typer.restart();
        }
    }


    // ------------------------------------------------ the screen, filling the display
    Rectangle {
        id: bezel
        anchors.fill: parent
        color: Theme.well

        Rectangle {
            id: screen
            anchors.fill: parent
            color: Theme.well
            clip: true

            Item {
                id: picture
                anchors.fill: parent
                transform: Scale {
                    origin.x: picture.width / 2
                    origin.y: picture.height / 2
                    yScale: Math.max(0.004, crt.pwr)
                }
                SequentialAnimation on opacity {
                    id: flick
                    running: false
                    NumberAnimation { to: 0.7; duration: Theme.tick }
                    NumberAnimation { to: 1; duration: Theme.fast }
                }

                Rectangle {
                    id: frameLine
                    anchors.fill: parent
                    anchors.margins: 24
                    color: "transparent"
                    border.width: 2
                    border.color: Theme.paper
                }

                Item {
                    id: content
                    anchors.fill: frameLine
                    anchors.margins: 24
                    anchors.bottomMargin: 24 + foot.height + 18

                    Column {
                        id: head
                        spacing: 4
                        Text {
                            text: "DISPLAY ORGANIZER"
                            color: Theme.paper
                            font.family: Theme.face(Theme.title)
                            font.pixelSize: Theme.title
                            font.letterSpacing: 2
                        }
                        Text {
                            text: "LAYOUT · " + org.lit().length + " OF " + org.mons.length + " ON" + (org.carrying ? " · CARRYING " + (crt.m ? crt.m.name : "") : "")
                            color: crt.phDim
                            font.family: Theme.face(Theme.textReadout)
                            font.pixelSize: Theme.textReadout
                        }
                    }
                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: head.verticalCenter
                        spacing: 12
                        KasasagiMark {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 34
                            height: 38
                            color: Theme.accent
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "KASASAGI"
                            color: Theme.paper
                            font.family: Theme.face(Theme.titleLarge)
                            font.pixelSize: Theme.titleLarge
                            font.letterSpacing: 2
                        }
                    }

                    readonly property real mainY: head.height + 30

                    DisplayBoard {
                        org: crt.org
                        x: 0
                        y: content.mainY + 30
                        width: Math.round(content.width * 0.6)
                        height: content.height - y
                    }
                    Rectangle {
                        x: Math.round(content.width * 0.6) + 24
                        y: content.mainY
                        width: 1
                        height: content.height - y
                        color: crt.phDim
                    }

                    // the chosen display: drawn, measured, described
                    Item {
                        id: fig
                        x: Math.round(content.width * 0.6) + 50
                        y: content.mainY
                        width: content.width - x
                        height: content.height - y
                        clip: true
                        property int typed: 9999
                        readonly property string where: crt.m ? org.relation(org.sel) + "." : ""
                        NumberAnimation {
                            id: typer
                            target: fig
                            property: "typed"
                            from: 0
                            to: fig.where.length
                            duration: Math.min(maxMs, fig.where.length * msPerChar)
                            // typed out at 14 ms a character, never longer than 0.6 s
                            readonly property int msPerChar: 14
                            readonly property int maxMs: 600
                        }
                        Text {
                            id: figTitle
                            text: crt.m ? "FIG. " + (org.sel + 1) + " · " + crt.m.name + " · " + org.makeModel(crt.m) : "NO DISPLAY"
                            width: parent.width
                            elide: Text.ElideRight
                            color: Theme.paper
                            font.family: Theme.face(Theme.title)
                            font.pixelSize: Theme.title
                        }
                        Canvas {
                            id: drawing
                            y: figTitle.height + 12
                            width: parent.width
                            height: Math.min(parent.height * 0.36, width * 0.52)
                            readonly property var mm: crt.m
                            readonly property real aspect: crt.r && crt.r.h ? crt.r.w / crt.r.h : 1.6
                            onMmChanged: requestPaint()
                            onAspectChanged: requestPaint()
                            onWidthChanged: requestPaint()
                            onHeightChanged: requestPaint()
                            onPaint: {
                                const g = getContext("2d");
                                g.reset();
                                if (!mm)
                                    return;
                                const ink = String(Theme.paper), dim = String(crt.phDim), lap = org.builtin(mm);
                                const res = mm.mode.match(/^(\d+)x(\d+)/);
                                g.strokeStyle = ink;
                                g.fillStyle = ink;
                                g.font = "16px \"" + Theme.face(16) + "\"";
                                const foot = lap ? 12 : 18, aw = width * 0.6, ah = height - foot - 48;
                                let w = ah * aspect, h = ah;
                                if (w > aw) { w = aw; h = w / aspect; }
                                const x = 8, y = 6;
                                g.lineWidth = 2;
                                g.strokeRect(x + 0.5, y + 0.5, w, h);
                                g.lineWidth = 1;
                                g.strokeRect(x + 7.5, y + 7.5, w - 14, h - 14);
                                if (lap) {
                                    g.beginPath();
                                    g.moveTo(x - 6, y + h + 2); g.lineTo(x + w + 6, y + h + 2);
                                    g.lineTo(x + w + 16, y + h + foot); g.lineTo(x - 16, y + h + foot); g.closePath();
                                    g.stroke();
                                } else {
                                    g.strokeRect(x + w / 2 - 5.5, y + h + 0.5, 11, foot - 5);
                                    g.strokeRect(x + w / 2 - 34.5, y + h + foot - 4.5, 69, 4);
                                }
                                const dy = y + h + foot + 18, dx = x + w + 22;
                                g.beginPath();
                                g.moveTo(x, dy); g.lineTo(x + w, dy);
                                g.moveTo(x, dy - 5); g.lineTo(x, dy + 5);
                                g.moveTo(x + w, dy - 5); g.lineTo(x + w, dy + 5);
                                g.moveTo(dx, y); g.lineTo(dx, y + h);
                                g.moveTo(dx - 5, y); g.lineTo(dx + 5, y);
                                g.moveTo(dx - 5, y + h); g.lineTo(dx + 5, y + h);
                                g.stroke();
                                const tw = res ? res[1] : "", th = res ? res[2] : "";
                                g.fillStyle = String(Theme.well);
                                const wW = g.measureText(tw).width;
                                g.fillRect(x + w / 2 - wW / 2 - 4, dy - 8, wW + 8, 16);
                                g.fillStyle = ink;
                                g.fillText(tw, x + w / 2 - wW / 2, dy + 5);
                                g.fillText(th, dx + 8, y + h / 2 + 5);
                                g.fillStyle = dim;
                                g.fillText("FRONT", x, height - 4);
                                const sx = width * 0.82, sh = h;
                                g.strokeStyle = ink;
                                g.lineWidth = 2;
                                if (lap) {
                                    g.beginPath();
                                    g.moveTo(sx, y + sh + foot); g.lineTo(sx + 10, y);
                                    g.moveTo(sx - 2, y + sh + foot); g.lineTo(sx + sh * 0.7, y + sh + foot);
                                    g.stroke();
                                } else {
                                    g.strokeRect(sx + 0.5, y + 0.5, 9, sh);
                                    g.lineWidth = 1;
                                    g.strokeRect(sx + 12.5, y + sh * 0.35, 5, sh * 0.65 + foot - 4);
                                    g.beginPath();
                                    g.moveTo(sx - 14, y + sh + foot - 0.5); g.lineTo(sx + 38, y + sh + foot - 0.5);
                                    g.stroke();
                                }
                                g.fillStyle = dim;
                                g.fillText("SIDE", sx - 6, height - 4);
                                if (mm.off) {
                                    g.strokeStyle = String(Theme.accent);
                                    g.lineWidth = 2;
                                    g.beginPath();
                                    g.moveTo(x, y); g.lineTo(x + w, y + h);
                                    g.moveTo(x + w, y); g.lineTo(x, y + h);
                                    g.stroke();
                                    g.fillStyle = String(Theme.accent);
                                    g.fillText("NO SIGNAL", x + 12, y + 24);
                                }
                            }
                        }
                        Grid {
                            id: figures
                            y: drawing.y + drawing.height + 12
                            width: parent.width
                            columns: 2
                            columnSpacing: 18
                            rowSpacing: 1
                            Repeater {
                                model: crt.m && crt.r ? [
                                    "STATE", crt.m.off ? "OFF" : "ON",
                                    "TYPE", org.builtin(crt.m) ? "BUILT-IN PANEL" : "EXTERNAL",
                                    "PORT", crt.m.name,
                                    "MODE", crt.m.mode.split("@")[0].replace("x", " × ") + " · " + Math.round(Number(crt.m.mode.split("@")[1])) + " HZ",
                                    "ASPECT", org.aspect(crt.m),
                                    "SCALE", "× " + crt.m.scale,
                                    "DESKTOP", crt.m.off ? "--" : crt.r.w + " × " + crt.r.h,
                                    "TURN", crt.m.transform * 90 + "°",
                                    "POSITION", crt.m.off ? "--" : crt.r.x + ", " + crt.r.y,
                                    "WORKSPACES", org.wsOf(crt.m).join(" ") || "NONE"
                                ] : []
                                Text {
                                    required property var modelData
                                    required property int index
                                    text: modelData
                                    color: index % 2 ? (modelData === "OFF" ? Theme.accent : Theme.paper) : crt.phDim
                                    font.family: Theme.face(Theme.textReadout)
                                    font.pixelSize: Theme.textReadout
                                }
                            }
                        }
                        Text {
                            y: figures.y + figures.height + 10
                            width: parent.width
                            height: Math.max(0, parent.height - y)
                            text: fig.where.slice(0, fig.typed)
                            color: Theme.paper
                            font.family: Theme.face(Theme.textReadout)
                            font.pixelSize: Theme.textReadout
                            wrapMode: Text.WordWrap
                            elide: Text.ElideRight
                        }
                    }
                }

                // the keys, printed on the screen's foot
                Item {
                    id: foot
                    anchors.left: frameLine.left
                    anchors.right: frameLine.right
                    anchors.bottom: frameLine.bottom
                    anchors.margins: 24
                    height: hints.height + 14
                    Rectangle {
                        width: parent.width
                        height: 1
                        color: crt.phDim
                    }
                    Row {
                        id: hints
                        y: 14
                        spacing: 24
                        Repeater {
                            model: [["H J K L", "PICK"], ["ENTER", "LIFT / DROP"], ["R", "ROTATE"], ["M N", "MODE"],
                                ["+ -", "SCALE"], ["1-0", "WORKSPACE"], ["D", "POWER"], ["A", "APPLY"], ["ESC", "CLOSE"]]
                            Row {
                                id: hint
                                required property var modelData
                                // keys with a keyboard legend drawn as one (KeyGlyph), in the phosphor
                                readonly property var legend: ({ "H J K L": ["left", "down", "up", "right"], "ENTER": ["return"] })[modelData[0]] ?? null
                                spacing: 8
                                Text {
                                    visible: !hint.legend
                                    text: hint.modelData[0]
                                    color: Theme.paper
                                    font.family: Theme.face(Theme.textReadout)
                                    font.pixelSize: Theme.textReadout
                                }
                                Row {
                                    visible: !!hint.legend
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 1 // raw: 1 px between the keycap legends
                                    Repeater {
                                        model: hint.legend ?? []
                                        KeyGlyph {
                                            required property string modelData
                                            glyph: modelData
                                            size: Theme.textReadout
                                            weight: 1.6
                                            color: Theme.paper
                                        }
                                    }
                                }
                                Text {
                                    text: modelData[1]
                                    color: crt.phDim
                                    font.family: Theme.face(Theme.textReadout)
                                    font.pixelSize: Theme.textReadout
                                }
                            }
                        }
                    }
                }
            }
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.9
                height: 2
                color: Theme.paper
                visible: crt.pwr < 0.3
            }

            Canvas {
                anchors.fill: parent
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    ctx.fillStyle = "rgba(0,0,0,0.22)";
                    for (let y = 0; y < height; y += 3)
                        ctx.fillRect(0, y, width, 1);
                    const g = ctx.createRadialGradient(width / 2, height / 2, Math.min(width, height) * 0.4, width / 2, height / 2, Math.max(width, height) * 0.75);
                    g.addColorStop(0, "rgba(0,0,0,0)");
                    g.addColorStop(1, "rgba(0,0,0,0.55)");
                    ctx.fillStyle = g;
                    ctx.fillRect(0, 0, width, height);
                }
            }
        }
    }
}
