import QtQuick

// The organizer in covert (Deus Ex inventory page). `org` is Displays.qml (layout, keys, applying).
Item {
    id: win
    required property var org
    anchors.fill: parent
    anchors.margins: 48
    readonly property var m: org.mons[org.sel] ?? null
    readonly property var r: m ? org.rect(m) : null
    MouseArea {
        anchors.fill: parent
    }

    Text {
        id: title
        text: "DISPLAYS"
        color: Theme.fg
        font.family: Theme.font
        font.pixelSize: 34
        font.weight: Font.DemiBold
        font.letterSpacing: 2
    }
    Row {
        anchors.right: parent.right
        anchors.verticalCenter: title.verticalCenter
        spacing: 34
        Repeater {
            model: [[0xf0379, ["LIFT", "MOVE"]], [0xf0467, ["ROTATE"]], [0xf0293, ["RESOLUTION"]], [0xf0349, ["SCALE"]], [0xf0e1e, ["APPLY"]]]
            Item {
                required property var modelData
                readonly property bool on: modelData[1].includes(org.lastAct)
                width: 30
                height: 46
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: String.fromCodePoint(modelData[0])
                    color: parent.on ? Theme.accent : Theme.muted
                    font.family: Theme.iconFont
                    font.pixelSize: 26
                }
                Rectangle {
                    visible: parent.on
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    width: 9
                    height: 9
                    rotation: 45
                    color: Theme.accent
                }
            }
        }
    }

    Column {
        id: sidebar
        anchors.left: parent.left
        y: board.y
        width: 40
        spacing: 18
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: String.fromCodePoint(0xf02c1)
            color: Theme.fg
            font.family: Theme.iconFont
            font.pixelSize: 22
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: String.fromCodePoint(0xf037a)
            color: Theme.muted
            font.family: Theme.iconFont
            font.pixelSize: 22
        }
    }
    Rectangle {
        anchors.left: parent.left
        anchors.bottom: board.bottom
        width: 40
        height: 170
        color: Qt.rgba(1, 1, 1, 0.08)
        Text {
            anchors.centerIn: parent
            rotation: -90
            text: "LAYOUT"
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: 15
            font.letterSpacing: 2
        }
    }

    // the selected monitor's figures: one line beside the hints when they fit, else a column beside the board
    readonly property var stats: m && m.off ? [["STATE", "OFF"], ["RESOLUTION", m.mode.split("@")[0].replace("x", " × ")]] : m && r ? [
        ["RESOLUTION", m.mode.split("@")[0].replace("x", " × ")],
        ["REFRESH", Math.round(Number(m.mode.split("@")[1])) + " HZ"],
        ["SCALE", "× " + m.scale],
        ["TURN", m.transform * 90 + "°"],
        ["POSITION", r.x + ", " + r.y],
        ["WORKSPACES", org.wsOf(m).join(" ") || "NONE"]
    ] : []
    readonly property bool column: foot.implicitWidth + hintRow.implicitWidth + 60 > width - board.x
    DisplayBoard {
        org: win.org
        id: board
        x: sidebar.width + 18
        y: title.height + 40
        width: (win.column ? details.x : parent.width) - x - (win.column ? 24 : 0)
        height: parent.height - y - hintRow.height - 30
    }

    // monitors turned off, as tags under the board (Tab reaches them)
    Row {
        anchors.left: board.left
        anchors.bottom: board.bottom
        anchors.margins: 10
        spacing: 8
        Repeater {
            model: org.mons.map((m, i) => ({ m: m, i: i })).filter(o => o.m.off)
            Rectangle {
                required property var modelData
                readonly property bool chosen: modelData.i === org.sel
                width: offTag.implicitWidth + 16
                height: 24
                color: chosen ? Qt.rgba(0.75, 0.77, 0.78, 0.3) : Qt.rgba(1, 1, 1, 0.04)
                border.width: 1
                border.color: Qt.alpha(Theme.fg, chosen ? 0.5 : 0.18)
                Text {
                    id: offTag
                    anchors.centerIn: parent
                    text: parent.modelData.m.name + " · OFF"
                    color: parent.chosen ? Theme.fg : Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 13
                }
            }
        }
    }

    // narrow screens: the details as a column beside the board (the inventory's item pane), label over value
    Column {
        id: details
        visible: win.column
        anchors.right: parent.right
        y: board.y
        width: 180
        spacing: 18
        Repeater {
            model: win.stats
            Column {
                required property var modelData
                width: details.width
                spacing: 4
                Text {
                    text: modelData[0]
                    color: Theme.muted
                    font.family: Theme.font
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    font.letterSpacing: 2
                }
                Text {
                    width: parent.width
                    text: modelData[1]
                    color: Theme.accent
                    font.family: Theme.font
                    font.pixelSize: 18
                    elide: Text.ElideRight
                }
            }
        }
    }

    // wide screens: the details on the bottom line, left of the hints (measured even while hidden, so opacity not visible)
    Row {
        id: foot
        opacity: win.column ? 0 : 1
        anchors.left: board.left
        anchors.bottom: parent.bottom
        spacing: 26
        Repeater {
            model: win.stats
            Row {
                required property var modelData
                spacing: 8
                Text {
                    text: modelData[0]
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                }
                Text {
                    text: modelData[1]
                    color: Theme.accent
                    font.family: Theme.font
                    font.pixelSize: 16
                }
            }
        }
    }

    // the key hints, always on the bottom line
    Row {
        id: hintRow
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        spacing: 22
        Repeater {
            model: org.confirm > 0 ? [["ENTER", "Keep"], ["ESC", "Revert"]]
                : org.carrying ? [["HJKL", "Move"], ["SHIFT", "Nudge"], ["R", "Rotate"], ["M / N", "Resolution"], ["+ / -", "Scale"], ["ENTER", "Put down"], ["ESC", "Put back"]]
                : [["HJKL", "Navigate"], ["ENTER", "Lift"], ["1-0", "Workspace"], ["D", win.m && win.m.off ? "Turn on" : "Turn off"], ["A", "Apply"], ["ESC", "Back"]]
            Row {
                required property var modelData
                spacing: 6
                Text {
                    text: "[" + modelData[0] + "]"
                    color: Theme.accent
                    font.family: Theme.font
                    font.pixelSize: 16
                    font.weight: Font.DemiBold
                }
                Text {
                    text: modelData[1]
                    color: Theme.fg
                    font.family: Theme.font
                    font.pixelSize: 16
                }
            }
        }
    }
}
