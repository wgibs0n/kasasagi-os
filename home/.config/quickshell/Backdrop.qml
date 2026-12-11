import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// The desktop background, one per screen. Replika: the day's glaciated range as a point cloud (Survey.qml,
// pointcloud/) under its live weather, six crosses and the title block. Covert: CovertBackdrop.qml.
// A workspace with windows fades the sheet to bare charcoal; radio stations can add weather behind windows.
Scope {
    id: root
    required property var modelData

    // pointcloud/<id>.json: the whiteout thickens toward this horizon
    property var cloudInfo: null
    FileView {
        path: Survey.currentId ? Quickshell.env("HOME") + "/.config/quickshell/pointcloud/" + Survey.currentId + ".json" : ""
        printErrors: false
        onLoaded: {
            try {
                root.cloudInfo = JSON.parse(text());
            } catch (e) {
                root.cloudInfo = null;
            }
        }
        onLoadFailed: root.cloudInfo = null
    }

    PanelWindow {
        id: win
        screen: root.modelData
        readonly property var ws: Object.values(Compositor.workspaces).find(w => w.output === root.modelData.name && w.visible)
        readonly property bool occupied: !!ws && ws.windows > 0
        // ROTFRONT on air (Replika): the sheet stays up behind windows so its snow shows
        readonly property bool rotfront: Radio.on && Radio.stationId === "rotfront" && Theme.mode === "replika"
        // decode width: this screen in its own pixels, capped at the render's 2560. The window's fractional scale,
        // not the screen's (Qt rounds that up)
        readonly property int decodeW: Math.min(2560, Math.ceil(Math.max(width, height * 16 / 9) * devicePixelRatio))
        // 1 sheet, 0 bare
        property real sheet: occupied && !rotfront ? 0 : 1
        Behavior on sheet {
            NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
        }
        anchors { left: true; right: true; top: true; bottom: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "qs-backdrop"
        mask: Region {}
        color: Theme.mode === "covert" ? "#05070a" : "#151515"

        CovertBackdrop {
            anchors.fill: parent
            visible: Theme.mode === "covert"
            dim: win.occupied
        }

        // canvases don't paint while hidden: repaint on mode change
        Connections {
            target: Theme
            function onModeChanged() {
                surface.requestPaint();
                scan.requestPaint();
            }
        }

        // charcoal with grain, under everything; hidden once the site's render has loaded, which covers it
        // (covert has its own desktop, CovertBackdrop.qml)
        Canvas {
            id: surface
            visible: Theme.mode !== "covert" && !cloud.ready
            anchors.fill: parent
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                const w = width, h = height;
                ctx.reset();
                ctx.fillStyle = "rgb(21,21,21)";
                ctx.fillRect(0, 0, w, h);
                for (let i = 0; i < w * h / 40; i++) {
                    const l = Math.random() < 0.5;
                    ctx.fillStyle = l ? "rgba(255,255,255," + (Math.random() * 0.04) + ")" : "rgba(0,0,0," + (Math.random() * 0.15) + ")";
                    ctx.fillRect(Math.random() * w, Math.random() * h, 1 + (Math.random() < 0.2 ? 1 : 0), 1);
                }
            }
        }

        // Replika: the site's render (pointcloud/<id>.jpg), drawn through cloudFx
        Image {
            id: cloud
            anchors.fill: parent
            visible: ready && Theme.mode !== "covert"
            readonly property bool ready: status === Image.Ready
            source: Survey.currentId ? Qt.resolvedUrl("pointcloud/" + Survey.currentId + ".jpg") : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
            sourceSize.width: win.decodeW
            // a point of the picture (fractions) on screen, through the crop
            readonly property real k: implicitWidth > 0 && implicitHeight > 0 ? Math.max(width / implicitWidth, height / implicitHeight) : 1
            function at(fx: real, fy: real): point {
                return Qt.point(width / 2 + (fx - 0.5) * implicitWidth * k, height / 2 + (fy - 0.5) * implicitHeight * k);
            }
        }

        // the weather on the cloud (shaders/pointcloud.frag): fresh-snow brightness, overcast, whiteout, spindrift,
        // snowfall and rain through the render's camera
        ShaderEffect {
            id: cloudFx
            anchors.fill: parent
            opacity: win.sheet
            Behavior on opacity {
                NumberAnimation { duration: 400 }
            }
            visible: cloud.visible && opacity > 0
            // held while locked: the lock surface covers it
            readonly property bool live: visible && opacity > 0.5 && !Panels.locked
            property variant source: ShaderEffectSource {
                sourceItem: cloud
                hideSource: true
            }
            readonly property vector2d size: Qt.vector2d(width, height)
            // seconds, wrapped hourly so the shader's floats stay precise
            property real t: 0
            // the render's snow (red) and far crests (green): tools/pointcloud.py's masks
            property variant masks: Image {
                id: maskImg
                visible: false
                source: Survey.currentId ? Qt.resolvedUrl("pointcloud/" + Survey.currentId + "-masks.png") : ""
                asynchronous: true
                cache: false
                sourceSize.width: win.decodeW
            }
            readonly property real maskOn: maskImg.status === Image.Ready ? 1 : 0
            // the nearest terrain's real height (tools/pointcloud.py), and the live snowline on the same 0..1 scale
            property variant elev: Image {
                id: elevImg
                visible: false
                source: Survey.currentId ? Qt.resolvedUrl("pointcloud/" + Survey.currentId + "-elev.png") : ""
                asynchronous: true
                cache: false
                sourceSize.width: win.decodeW
            }
            readonly property real elevOn: elevImg.status === Image.Ready && Survey.sheet ? 1 : 0
            readonly property real range: Survey.sheet ? Math.max(1, Survey.sheet.max - Survey.sheet.min) : 1
            // no snow on the sheet: above everything
            property real snowLine: Survey.snowLine === null || !Survey.sheet ? 2 : (Survey.snowLine - Survey.sheet.min) / range
            readonly property real snowBand: 200 / range
            Behavior on snowLine {
                NumberAnimation { duration: 60000; easing.type: Easing.InOutSine }
            }
            // eases over half a minute on change
            property real fresh: Survey.fresh
            property real wind: Survey.wind
            property real haze: Survey.haze
            property real snowAmt: Survey.snow
            property real rainAmt: Survey.rain
            property real cloud: Survey.cloud
            Behavior on rainAmt {
                NumberAnimation { duration: 30000; easing.type: Easing.InOutSine }
            }
            Behavior on cloud {
                NumberAnimation { duration: 30000; easing.type: Easing.InOutSine }
            }
            Behavior on snowAmt {
                NumberAnimation { duration: 30000; easing.type: Easing.InOutSine }
            }
            Behavior on fresh {
                NumberAnimation { duration: 30000; easing.type: Easing.InOutSine }
            }
            Behavior on wind {
                NumberAnimation { duration: 30000; easing.type: Easing.InOutSine }
            }
            Behavior on haze {
                NumberAnimation { duration: 30000; easing.type: Easing.InOutSine }
            }
            // 0 top .. 1 bottom
            readonly property real horizon: height > 0 ? cloud.at(0.5, root.cloudInfo?.horizon ?? 0.22).y / height : 0.22
            fragmentShader: Qt.resolvedUrl("shaders/pointcloud.frag.qsb")

            // the clock steps on every frame the scene renders (FrameAnimation), so snow, rain and spindrift glide at
            // the screen's rate; only while one of them is there
            readonly property bool falling: snowAmt > 0.01 || rainAmt > 0.01
            FrameAnimation {
                running: cloudFx.live && (cloudFx.falling || cloudFx.maskOn > 0 && Math.abs(cloudFx.wind) > 20)
                onTriggered: cloudFx.t = (Date.now() / 1000) % 3600
            }
        }

        // the six crosses: a 3 x 2 lattice between the bar and the title block
        Repeater {
            model: Theme.mode === "replika" ? 6 : 0
            delegate: Item {
                id: mark
                required property int index
                readonly property real arm: Math.max(8, Math.round(win.height * 0.009))
                readonly property real fieldTop: Theme.barHeight
                readonly property real fieldEnd: block.y
                x: Math.round(win.width / 2 + (index % 3 - 1) * win.width * 0.3) - arm
                y: Math.round((fieldTop + fieldEnd) / 2 + (Math.floor(index / 3) - 0.5) * (fieldEnd - fieldTop) * 0.6) - arm
                width: arm * 2 + 2
                height: arm * 2 + 2
                opacity: 0.85
                Behavior on opacity {
                    NumberAnimation { duration: 400 }
                }
                Rectangle {
                    x: 0
                    y: mark.arm
                    width: parent.width
                    height: 2
                    color: "#bbb4a5"
                }
                Rectangle {
                    x: mark.arm
                    y: 0
                    width: 2
                    height: parent.height
                    color: "#bbb4a5"
                }
            }
        }

        Canvas {
            id: scan
            visible: Theme.mode !== "covert"   // covert has its own desktop (CovertBackdrop.qml)
            anchors.fill: parent
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                ctx.fillStyle = "rgba(0,0,0,0.3)";
                for (let y = 0; y < height; y += 3)
                    ctx.fillRect(0, y, width, 1);
            }
        }

        // station weather (signal-stations.json "weather": rain, fog, ...) behind windows, only while the workspace
        // has some, so it shows in the bar and gaps
        Item {
            id: weather
            visible: Theme.mode !== "covert"   // covert has its own desktop (CovertBackdrop.qml)
            anchors.fill: parent
            // extras kept here: a sync replaces a station's entry
            readonly property var extras: ({
                "vault-archives": ["dust"],
                "the-crypt": ["stone"]
            })
            readonly property var kinds: {
                const w = (Radio.stations.find(s => s.id === Radio.stationId) ?? {}).weather;
                return (Array.isArray(w) ? w : w ? [w] : []).concat(extras[Radio.stationId] ?? []);
            }
            // 0 light .. 1 downpour (kept here for the same reason)
            readonly property var downpour: ({ nightbus: 0.5 })
            readonly property real heavy: downpour[Radio.stationId] ?? 0

            component Weather: ShaderEffect {
                id: fx
                required property string name
                anchors.fill: parent
                property real level: weather.kinds.includes(name) ? 1 : 0
                Behavior on level {
                    NumberAnimation { duration: 1200; easing.type: Easing.InOutQuad }
                }
                opacity: level * (1 - win.sheet)
                visible: opacity > 0
                property real time: 0
                readonly property vector2d size: Qt.vector2d(width, height)
                property color color2: "transparent"
                property real slant: 0
                property real scale: 0.3
                property real heavy: 0
                // px of bar strip: half strength there (stone)
                property real band: 0
                // 0: a still picture, drawn once
                property real speed: 1
                FrameAnimation {
                    running: fx.visible && fx.speed > 0 && !Panels.locked
                    onTriggered: fx.time += frameTime * fx.speed
                }
            }
            Weather {
                name: "rain"
                readonly property color color: Qt.rgba(0.78, 0.8, 0.82, 0.42)
                slant: 0.18
                heavy: weather.heavy
                fragmentShader: Qt.resolvedUrl("shaders/rain.frag.qsb")
            }
            Weather {
                name: "dust"
                readonly property color color: Qt.rgba(0.78, 0.58, 0.32, 0.35)
                scale: 0.6
                speed: 0.6
                fragmentShader: Qt.resolvedUrl("shaders/fog.frag.qsb")
            }
            Weather {
                name: "stone"
                band: Theme.barHeight
                readonly property color color: Qt.rgba(0.82, 0.8, 0.76, 0.5)
                speed: 0
                fragmentShader: Qt.resolvedUrl("shaders/stone.frag.qsb")
            }
            Weather {
                name: "fog"
                readonly property color color: Qt.rgba(0.7, 0.7, 0.68, 0.4)
                scale: 0.6
                fragmentShader: Qt.resolvedUrl("shaders/fog.frag.qsb")
            }
        }

        // the title block: a CAD strip of cells along the bottom: system, site and weather, machine (Sys),
        // the maker's mark
        Item {
            id: block
            // the logo cell's version and name, from /etc/os-release (desktop.nix sets them)
            FileView {
                id: osRelease
                path: "/etc/os-release"
                blockLoading: true
                printErrors: false
            }
            function osField(key) {
                const m = osRelease.text().match(new RegExp("^" + key + "=\"?([^\"\\n]*)", "m"));
                return m ? m[1] : "";
            }
            // a string, so the strip only rebuilds when the shown minute changes
            readonly property string upText: Sys.uptime ? span(Sys.uptime) : "--"
            function span(sec) {
                const m = Math.floor(sec / 60), hr = Math.floor(m / 60), d = Math.floor(hr / 24);
                return d ? d + "D " + hr % 24 + "H" : hr ? hr + "H " + m % 60 + "M" : m + "M";
            }
            opacity: win.sheet
            visible: opacity > 0 && Theme.mode !== "covert"
            // [label, value]; " ▪ " in a value draws a small square dot
            readonly property var siteCells: {
                const sh = Survey.sheet;
                return [["STANDORT", sh ? sh.name : "--"], ["WETTER", Survey.weather], ["TEMP", Survey.temperature],
                    ["WIND", Survey.windSpeed], ["NEUSCHNEE", Survey.freshSnow]];
            }
            // the NixOS generation gets its own cell
            readonly property var sysCells: [
                ["HOST", (Sys.host || "--").toUpperCase()],
                ["BUILD", (Sys.build || "--").split(".").slice(0, 3).join(".")]
            ].concat(Sys.gen ? [["GEN", String(Sys.gen)]] : [], [
                ["KERNEL", Sys.kernel || "--"],
                [Theme.say("LAUFZEIT", "UPTIME"), upText]
            ])
            readonly property var cells: [["SYSTEM", "REPLIKA"]].concat(siteCells, sysCells)
            readonly property int logoW: 190
            // cells sized to their text (monospace, measured once), spare room shared out, scaled down on narrow screens
            TextMetrics {
                id: valueM
                font.family: Theme.font
                font.pixelSize: 16
                font.letterSpacing: 1
                text: "0000000000"
            }
            TextMetrics {
                id: labelM
                font.family: Theme.font
                font.pixelSize: 11
                font.letterSpacing: 1
                text: "0000000000"
            }
            function natural(c) {
                const parts = String(c[1]).split(" ▪ ");
                const value = parts.reduce((t, p) => t + p.length, 0) * valueM.advanceWidth / 10 + (parts.length - 1) * 20;
                // the SYSTEM cell leads with Replika's mark
                return Math.ceil(Math.max(value + (c[0] === "SYSTEM" ? 19 : 0), c[0].length * labelM.advanceWidth / 10)) + 22;
            }
            readonly property var naturals: cells.map(c => natural(c))
            readonly property real naturalSum: naturals.reduce((t, w) => t + w, 0)
            readonly property real room: width - logoW
            readonly property real share: Math.max(0, (room - naturalSum) / Math.max(1, cells.length))
            readonly property real fit: Math.min(1, room / Math.max(1, naturalSum))
            readonly property color heading: "#8a1c0c"
            readonly property color rule: "#3a3a38"
            readonly property color label: "#4a4a48"
            readonly property color value: "#7e7f7c"

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 36
            anchors.rightMargin: 36
            anchors.bottomMargin: 28
            height: 50

            ChamferFrame {
                anchors.fill: parent
                cut: 14
                fill: win.color
                stroke: block.rule
                strokeWidth: 1
                opacity: 0.9
            }
            Row {
                height: parent.height
                Repeater {
                    model: block.cells
                    Item {
                        id: cell
                        required property var modelData
                        required property int index
                        width: Math.floor(block.naturals[index] * block.fit + block.share)
                        height: parent.height
                        clip: true
                        Rectangle {
                            visible: cell.index > 0
                            width: 1
                            height: parent.height
                            color: block.rule
                        }
                        Text {
                            x: 10
                            y: 5
                            text: cell.modelData[0]
                            color: block.label
                            font.family: Theme.font
                            font.pixelSize: 11
                            font.letterSpacing: 1
                            renderType: Text.NativeRendering
                        }
                        Row {
                            x: 10
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 6
                            spacing: 8
                            Repeater {
                                model: String(cell.modelData[1]).split(" ▪ ")
                                Row {
                                    required property string modelData
                                    required property int index
                                    spacing: 8
                                    PixelIcon {
                                        visible: cell.index === 0
                                        anchors.verticalCenter: parent.verticalCenter
                                        px: 1
                                        art: ["xxxxxxxxxxx", ".xxxxxxxxx.", ".xxxxxxxxx.", "..xxxxxxx..", "..xxxxxxx..", "...xxxxx...", "...xxxxx...", "....xxx....", "....xxx....", ".....x.....", "..........."]
                                        color: "#d41900"
                                    }
                                    Rectangle {
                                        visible: index > 0
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 4
                                        height: 4
                                        color: block.value
                                    }
                                    Text {
                                        text: modelData
                                        color: cell.index === 0 ? block.heading : block.value
                                        font.family: Theme.font
                                        font.pixelSize: 16
                                        font.letterSpacing: 1
                                        renderType: Text.NativeRendering
                                    }
                                }
                            }
                        }
                    }
                }
            }
            // the logo cell: KasasagiMark, version over name from /etc/os-release (desktop.nix sets them)
            Item {
                anchors.right: parent.right
                width: block.logoW
                height: parent.height
                Rectangle {
                    width: 1
                    height: parent.height
                    color: block.rule
                }
                Row {
                    anchors.centerIn: parent
                    spacing: 12
                    KasasagiMark {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 30
                        height: 34
                        color: block.heading
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1
                        Text {
                            text: block.osField("VERSION_ID")
                            color: block.heading
                            font.family: Theme.font
                            font.pixelSize: 14
                            font.letterSpacing: 2
                            renderType: Text.NativeRendering
                        }
                        Text {
                            text: block.osField("NAME").toUpperCase()
                            color: block.value
                            font.family: Theme.font
                            font.pixelSize: 14
                            font.letterSpacing: 1
                            renderType: Text.NativeRendering
                        }
                    }
                }
            }
        }
    }
}
