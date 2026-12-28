import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

// Calendar panel (click the clock): split-flap date, weather (Weather.qml), the month as a punch card, the
// notification log under it. Keys: H / L day, J / K week, Tab month, T to the inbox (J / K, Enter unfolds,
// C clears).
Item {
    id: root
    // the bar item it opens under (the indicator passes itself: built by LazyPanel, its parent is a Loader)
    property Item anchor: parent
    property bool open: false
    property var screen: null

    property date today: new Date()
    property int year: today.getFullYear()
    property int month: today.getMonth()

    readonly property var monthNames: ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"]
    readonly property var dayNames: ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    // not "onToday": on<Capital> names read as signal handlers
    readonly property bool showingToday: year === today.getFullYear() && month === today.getMonth()
    readonly property int week: {
        const d = new Date(Date.UTC(today.getFullYear(), today.getMonth(), today.getDate()));
        d.setUTCDate(d.getUTCDate() + 4 - (d.getUTCDay() || 7));
        return Math.ceil(((d - Date.UTC(d.getUTCFullYear(), 0, 1)) / 86400000 + 1) / 7);
    }
    readonly property int dayOfYear: Math.round((new Date(today.getFullYear(), today.getMonth(), today.getDate()) - new Date(today.getFullYear(), 0, 1)) / 86400000) + 1

    onOpenChanged: {
        if (open) {
            Notifs.seenAt = Date.now();
            today = new Date();
            year = today.getFullYear();
            month = today.getMonth();
            picked = new Date(today.getFullYear(), today.getMonth(), today.getDate());
            zone = "days";
            msg = 0;
        }
    }

    readonly property bool keyed: calPanel.viaKeys
    property string zone: "days"
    property date picked: new Date()
    property int msg: 0
    function pickDay(d) {
        picked = d;
        if (d.getFullYear() !== year || d.getMonth() !== month) {
            year = d.getFullYear();
            month = d.getMonth();
        }
        Sound.play("tick");
    }
    function key(e) {
        const p = picked;
        const day = n => new Date(p.getFullYear(), p.getMonth(), p.getDate() + n);
        switch (e.key) {
        case Qt.Key_T:
            zone = zone === "days" && Notifs.history.length ? "inbox" : "days";
            msg = Math.min(msg, Math.max(0, Notifs.history.length - 1));
            Sound.play("tick");
            break;
        case Qt.Key_Tab:
        case Qt.Key_Backtab: {
            if (zone !== "days")
                return;
            const back = e.key === Qt.Key_Backtab || e.modifiers & Qt.ShiftModifier;
            const m = new Date(p.getFullYear(), p.getMonth() + (back ? -1 : 1), 1);
            const last = new Date(m.getFullYear(), m.getMonth() + 1, 0).getDate();
            pickDay(new Date(m.getFullYear(), m.getMonth(), Math.min(p.getDate(), last)));
            break;
        }
        case Qt.Key_H:
        case Qt.Key_Left:
            if (zone !== "days")
                return;
            pickDay(day(-1));
            break;
        case Qt.Key_L:
        case Qt.Key_Right:
            if (zone !== "days")
                return;
            pickDay(day(1));
            break;
        case Qt.Key_J:
        case Qt.Key_Down:
            if (zone === "days")
                pickDay(day(7));
            else {
                msg = Math.min(Notifs.history.length - 1, msg + 1);
                Sound.play("tick");
            }
            break;
        case Qt.Key_K:
        case Qt.Key_Up:
            if (zone === "days")
                pickDay(day(-7));
            else {
                msg = Math.max(0, msg - 1);
                Sound.play("tick");
            }
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            if (zone !== "inbox" || !Notifs.history.length)
                return;
            inbox.openLine(msg);
            Sound.play("click");
            break;
        case Qt.Key_C:
            if (zone !== "inbox" || !Notifs.history.length)
                return;
            inbox.unfolded = -1;
            Notifs.clearHistory();
            zone = "days";
            msg = 0;
            Sound.play("click");
            break;
        default:
            return;
        }
        e.accepted = true;
    }

    function shift(delta) {
        const d = new Date(year, month + delta, 1);
        year = d.getFullYear();
        month = d.getMonth();
    }

    // 42 cells from the Monday on or before the 1st
    readonly property var cells: {
        const first = new Date(year, month, 1);
        const offset = (first.getDay() + 6) % 7;
        const out = [];
        for (let i = 0; i < 42; i++) {
            const d = new Date(year, month, 1 - offset + i);
            out.push({
                date: d,
                day: d.getDate(),
                inMonth: d.getMonth() === month,
                isToday: d.toDateString() === today.toDateString(),
                weekend: i % 7 >= 5
            });
        }
        // drop a trailing week entirely in the next month
        return out.slice(35).every(c => !c.inMonth) ? out.slice(0, 35) : out;
    }

    DropPanel {
        id: calPanel
        onKeyPressed: e => root.key(e)
        title: "Calendar"
        open: root.open
        anchorItem: root.anchor
        panelWidth: 340
        panelHeight: content.implicitHeight + 28
        onCloseRequested: root.open = false
        hoverOpen: false

        Item {
            id: panel
            anchors.fill: parent

            ColumnLayout {
                id: content
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 16
                spacing: 12

                Row {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 6
                    FlapTile {
                        text: String(root.today.getDate()).padStart(2, "0")
                        width: 62
                        lit: true
                    }
                    FlapTile {
                        text: root.monthNames[root.today.getMonth()].slice(0, 3).toUpperCase()
                        width: 86
                    }
                    FlapTile {
                        text: String(root.today.getFullYear())
                        width: 104
                    }
                }
                BarText {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.dayNames[root.today.getDay()] + " · week " + root.week + " · day " + root.dayOfYear
                    color: Theme.muted
                    font.pixelSize: Theme.textBody
                    font.family: Theme.face(Theme.textBody)
                    font.letterSpacing: 1
                }
                RowLayout {
                    visible: Weather.ready
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 8
                    Glyph {
                        icon: Weather.icon(Weather.code, Weather.night)
                        size: Theme.icon
                        ink: Theme.fg
                    }
                    BarText {
                        text: Weather.temp + "°  " + Weather.desc
                            + (Weather.days.length ? " · H " + Weather.days[0].max + "°  L " + Weather.days[0].min + "°" : "")
                            + (Weather.area ? " · " + Weather.area : "")
                        color: Theme.fg
                        font.pixelSize: Theme.textBody
                        font.family: Theme.face(Theme.textBody)
                        font.letterSpacing: 1
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 4

                    ActionText {
                        icon: "chevron--left"
                        font.pixelSize: Theme.textLarge
                        font.family: Theme.face(Theme.textLarge)
                        onClicked: root.shift(-1)
                    }
                    BarText {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: root.monthNames[root.month] + " " + root.year
                        color: root.showingToday ? Theme.fg : Theme.muted
                        font.letterSpacing: 2
                    }
                    ActionText {
                        visible: !root.showingToday
                        text: "Today"
                        onClicked: {
                            root.year = root.today.getFullYear();
                            root.month = root.today.getMonth();
                        }
                    }
                    ActionText {
                        icon: "chevron--right"
                        font.pixelSize: Theme.textLarge
                        font.family: Theme.face(Theme.textLarge)
                        onClicked: root.shift(1)
                    }
                }

                Column {
                    Layout.fillWidth: true
                    spacing: 0
                    readonly property real cw: width / 7

                    Row {
                        Repeater {
                            model: ["MO", "DI", "MI", "DO", "FR", "SA", "SO"]
                            BarText {
                                required property string modelData
                                required property int index
                                width: parent.parent.cw
                                horizontalAlignment: Text.AlignHCenter
                                text: modelData
                                color: index >= 5 ? Theme.border : Theme.muted
                                font.pixelSize: Theme.textBody
                                font.family: Theme.face(Theme.textBody)
                                font.letterSpacing: 1
                                bottomPadding: 4
                            }
                        }
                    }
                    Grid {
                        id: card
                        columns: 7
                        Repeater {
                            model: root.cells
                            Rectangle {
                                id: dayCell
                                required property var modelData
                                readonly property bool picked: root.keyed && root.zone === "days" && modelData.inMonth
                                    && modelData.date.toDateString() === root.picked.toDateString()
                                width: card.parent.cw
                                height: 30
                                color: modelData.isToday ? Theme.accent : "transparent"
                                border.width: 1
                                border.color: Theme.dim
                                // the key box inside the cell
                                Rectangle {
                                    visible: dayCell.picked
                                    anchors.fill: parent
                                    anchors.margins: 2
                                    color: "transparent"
                                    border.width: 2
                                    border.color: modelData.isToday ? Theme.bg : Theme.fg
                                    z: 5
                                }
                                BarText {
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.leftMargin: 4
                                    anchors.topMargin: 4
                                    visible: modelData.inMonth
                                    text: modelData.day
                                    font.family: Theme.face(Theme.textBody)
                                    font.pixelSize: Theme.textBody
                                    font.bold: modelData.isToday
                                    color: modelData.isToday ? Theme.bg : modelData.weekend ? Theme.border : Theme.fg
                                }
                            }
                        }
                    }
                }

                NotificationList {
                    id: inbox
                    active: root.open
                    Layout.topMargin: 4
                    // 6 px wider each side: NotificationList insets its lines by as much
                    Layout.leftMargin: -6
                    Layout.rightMargin: -6
                    keyIndex: root.keyed && root.zone === "inbox" ? root.msg : -1
                }
            }
        }
    }

    component FlapTile: Rectangle {
        id: tile
        property string text: ""
        property bool lit: false
        height: 46
        color: Theme.dim

        Text {
            anchors.centerIn: parent
            text: tile.text
            color: tile.lit ? Theme.accent : Theme.fg
            font.family: Theme.face(Theme.textFigure)
            font.weight: Font.Medium
            font.pixelSize: Theme.textFigure
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 2
            color: Theme.bg
        }
        Repeater {
            model: [0, 1]
            Rectangle {
                required property int modelData
                anchors.verticalCenter: parent.verticalCenter
                x: modelData === 0 ? 0 : tile.width - width
                width: 3
                height: 8
                color: Theme.bg
            }
        }
    }
}
