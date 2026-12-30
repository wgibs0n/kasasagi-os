import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// The desktop background, one per screen. Replika: the day's glaciated range as a point cloud (Survey.qml,
// pointcloud/) under its live weather, six crosses and the title block, or an isometric city district (netmap/,
// tools/isomap.py) with traffic driven by network throughput; `backdrop alt` switches between the city and the range (Scenery.qml).
// A workspace with windows fades the sheet to bare charcoal; radio stations can add weather behind windows.
Scope {
    id: root
    required property var modelData

    // the district of the day (Sprawl.qml)
    property var isomap: null
    onIsomapChanged: city.requestPaint()
    readonly property string netmapId: Sprawl.id
    // screen px per metre of the city drawing, set as it paints; the rain is measured in it
    property real cityScale: 1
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
    FileView {
        path: root.netmapId ? Quickshell.env("HOME") + "/.config/quickshell/netmap/" + root.netmapId + "-iso.json" : ""
        onLoaded: {
            try {
                root.isomap = JSON.parse(text());
            } catch (e) {
                root.isomap = null;
            }
        }
    }

    PanelWindow {
        id: win
        screen: root.modelData
        readonly property var ws: Object.values(Compositor.workspaces).find(w => w.output === root.modelData.name && w.visible)
        // tiled windows that fill the screen only: floating ones, and niri columns narrower than the screen, leave
        // the backdrop up around them
        readonly property bool occupied: !!ws && ws.tiled > 0 && (ws.covered ?? true)
        // LSTR on air: the sheet stays up behind windows so its snow shows
        readonly property bool lstr: Radio.on && Radio.stationId === "lstr"
        // decode width: this screen in its own pixels, capped at the render's 2560. The window's fractional scale,
        // not the screen's (Qt rounds that up)
        readonly property int decodeW: Math.min(2560, Math.ceil(Math.max(width, height * 16 / 9) * devicePixelRatio))
        // 1 sheet, 0 bare; whole in niri's overview, where it is the backdrop behind every workspace
        property real sheet: occupied && !lstr && !Compositor.overview ? 0 : 1
        Behavior on sheet {
            NumberAnimation { duration: 260; easing.type: Theme.ease }
        }
        anchors { left: true; right: true; top: true; bottom: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "qs-backdrop"
        mask: Region {}
        color: "#151515"

        // grain over the window's charcoal, under everything; hidden while the site's render fully covers it.
        // A tile from tools/grain.qml.
        Image {
            id: surface
            visible: !cloud.visible || cloudFx.opacity < 1
            anchors.fill: parent
            fillMode: Image.Tile
            horizontalAlignment: Image.AlignLeft
            verticalAlignment: Image.AlignTop
            source: Qt.resolvedUrl("textures/grain-backdrop.png")
        }

        // the city's mist and traffic under the drawing, so buildings hide them
        ShaderEffect {
            id: streetMist
            anchors.fill: parent
            visible: Scenery.city && root.isomap !== null && opacity > 0
            opacity: win.sheet
            property real time: 0
            readonly property vector2d size: Qt.vector2d(width, height)
            // thicker while the streets are wet
            readonly property color color: Qt.rgba(0.73, 0.71, 0.65, 0.22 + 0.18 * Sprawl.wet)
            property color color2: "transparent"
            property real slant: 0
            property real scale: 0.6
            fragmentShader: Qt.resolvedUrl("shaders/fog.frag.qsb")
            FrameAnimation {
                // held while locked: the lock surface covers it
                running: streetMist.visible && !Panels.locked
                onTriggered: streetMist.time += frameTime * 0.5
            }
        }
        // where the weather lands, painted once with the city: blue = open ground, green = a street (wet sheen), red = a
        // roof, black = a wall, which catches nothing. Read by shaders/cityrain.frag, never shown
        Canvas {
            id: landMap
            anchors.fill: parent
            property var roads: []
            // [0 wall | 1 roof, x, y, ...] in drawing order
            property var surfaces: []
            onSurfacesChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                ctx.fillStyle = "rgb(0,0,255)";
                ctx.fillRect(0, 0, width, height);
                ctx.strokeStyle = "rgb(0,255,255)";
                ctx.lineWidth = 2;
                ctx.beginPath();
                for (const r of roads) {
                    ctx.moveTo(r.pts[0], r.pts[1]);
                    for (let i = 2; i < r.pts.length; i += 2)
                        ctx.lineTo(r.pts[i], r.pts[i + 1]);
                }
                ctx.stroke();
                for (const s of surfaces) {
                    ctx.fillStyle = s[0] ? "rgb(255,0,0)" : "rgb(0,0,0)";
                    ctx.beginPath();
                    ctx.moveTo(s[1], s[2]);
                    for (let i = 3; i < s.length; i += 2)
                        ctx.lineTo(s[i], s[i + 1]);
                    ctx.closePath();
                    ctx.fill();
                }
            }
        }
        ShaderEffectSource {
            id: landTex
            sourceItem: landMap
            hideSource: true
            visible: false
        }
        // the traffic's road map, painted once with the city: red = distance along the road (mod 256 px),
        // green = which road. Read by shaders/traffic.frag, never shown
        Canvas {
            id: roadMap
            anchors.fill: parent
            // [{ pts: [x, y, ...], cum: running length }]
            property var roads: []
            onRoadsChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                ctx.lineWidth = 2.4;
                ctx.lineCap = "butt";
                roads.forEach((r, idx) => {
                    const g = (idx % 250) + 1;
                    for (let i = 1; i < r.cum.length; i++) {
                        const x0 = r.pts[(i - 1) * 2], y0 = r.pts[(i - 1) * 2 + 1], x1 = r.pts[i * 2], y1 = r.pts[i * 2 + 1];
                        const s0 = r.cum[i - 1], s1 = r.cum[i], L = s1 - s0;
                        if (L <= 0)
                            continue;
                        // split so no piece crosses a 256 px mark
                        let a = s0;
                        while (a < s1 - 0.01) {
                            const b = Math.min(s1, (Math.floor(a / 256) + 1) * 256);
                            const ta = (a - s0) / L, tb = (b - s0) / L;
                            const ax = x0 + (x1 - x0) * ta, ay = y0 + (y1 - y0) * ta, bx = x0 + (x1 - x0) * tb, by = y0 + (y1 - y0) * tb;
                            const ra = Math.floor(a % 256), rb = Math.min(255, Math.floor(b - Math.floor(a / 256) * 256));
                            const grad = ctx.createLinearGradient(ax, ay, bx, by);
                            grad.addColorStop(0, "rgb(" + ra + "," + g + ",0)");
                            grad.addColorStop(1, "rgb(" + rb + "," + g + ",0)");
                            ctx.strokeStyle = grad;
                            ctx.beginPath();
                            ctx.moveTo(ax, ay);
                            ctx.lineTo(bx, by);
                            ctx.stroke();
                            a = b;
                        }
                    }
                });
            }
        }
        ShaderEffectSource {
            id: roadTex
            sourceItem: roadMap
            hideSource: true
            visible: false
        }
        ShaderEffect {
            id: traffic
            anchors.fill: parent
            visible: Scenery.city && roadMap.roads.length > 0 && opacity > 0
            opacity: win.sheet
            property variant roads: roadTex
            property real time: 0
            property real speed: 0.5
            // lanes lit on a log scale of throughput: headlights from Sys.down, taillights from Sys.up
            property real down: 0.12 + 0.88 * Math.max(0, Math.min(1, Math.log10(Math.max(1, Sys.down) / 1e4) / 3))
            property real up: 0.12 + 0.88 * Math.max(0, Math.min(1, Math.log10(Math.max(1, Sys.up) / 5e3) / 2.3))
            Behavior on down {
                NumberAnimation { duration: 1500; easing.type: Easing.InOutQuad }
            }
            Behavior on up {
                NumberAnimation { duration: 1500; easing.type: Easing.InOutQuad }
            }
            // white headlights, red taillights
            readonly property color color: Qt.rgba(1, 1, 1, 0.85)
            readonly property color color2: Qt.rgba(0.83, 0.1, 0.0, 0.8)
            // wet roads: longer lights, each with its reflection under it
            readonly property vector2d size: Qt.vector2d(width, height)
            readonly property real wet: Sprawl.wet
            fragmentShader: Qt.resolvedUrl("shaders/traffic.frag.qsb")
            FrameAnimation {
                // held while locked: the lock surface covers it
                running: traffic.visible && !Panels.locked
                onTriggered: traffic.time += frameTime
            }
        }

        // the site's render (pointcloud/<id>.jpg), drawn through cloudFx
        Image {
            id: cloud
            anchors.fill: parent
            visible: ready && !Scenery.city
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
            property real showery: Survey.showery
            property real wet: Survey.wet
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

            // the clock steps on every frame the scene renders (FrameAnimation), so snow, rain, wet glints and
            // spindrift glide at the screen's rate; only while one of them is there
            readonly property bool falling: snowAmt > 0.01 || rainAmt > 0.01
            FrameAnimation {
                running: cloudFx.live && (cloudFx.falling || cloudFx.wet > 0.01 || cloudFx.maskOn > 0 && Math.abs(cloudFx.wind) > 20)
                onTriggered: cloudFx.t = (Date.now() / 1000) % 3600
            }
        }

        // the six crosses (the range only): a 3 x 2 lattice between the bar and the title block
        Repeater {
            model: 6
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
                // the survey's marks: gone over the city, and with the sheet behind windows
                visible: opacity > 0
                opacity: Scenery.city ? 0 : 0.85 * win.sheet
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

        // the city (while Scenery.city), painted off the main thread when the map loads (start, midnight) whatever the
        // scenery, so switching in only shows it. Also builds the traffic's roads
        Canvas {
            id: city
            anchors.fill: parent
            // kept on the scene so it's painted before it's needed
            opacity: Scenery.city ? win.sheet : 0
            Behavior on opacity {
                NumberAnimation { duration: 400 }
            }
            renderStrategy: Canvas.Threaded
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                const w = width, h = height;
                ctx.reset();
                roadMap.roads = [];
                // Replika's paper (the crosses' #bbb4a5, a touch lighter) on charcoal; f fades every ink a little
                const ln = "200,194,180";
                const f = 0.8;
                const iso = root.isomap;
                if (iso) {
                    // isometric: east down-right, south down-left; streets, then buildings back to front
                    const C = Math.cos(Math.PI / 6), S = 0.5;
                    let x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9;
                    for (const b of iso.buildings)
                        for (let i = 2; i < b.length; i += 2) {
                            const sx = (b[i] - b[i + 1]) * C, sy = (b[i] + b[i + 1]) * S;
                            x0 = Math.min(x0, sx); x1 = Math.max(x1, sx); y0 = Math.min(y0, sy); y1 = Math.max(y1, sy);
                        }
                    const k = Math.max(w / (x1 - x0), h / (y1 - y0)) * 1.8;
                    root.cityScale = k;
                    const ox = (w - (x1 + x0) * k) / 2, oy = (h - (y1 + y0) * k) / 2 + h * 0.06;
                    const P = (x, y, z) => [ox + (x - y) * C * k, oy + ((x + y) * S - z) * k];
                    const ink = a => "rgba(" + ln + "," + a * f + ")";
                    const navy = "rgb(21,21,21)";
                    ctx.fillStyle = "rgba(" + ln + "," + 0.05 * f + ")";
                    ctx.fillRect(0, 0, w, h);
                    ctx.strokeStyle = ink(0.16);
                    ctx.lineWidth = 0.8;
                    ctx.beginPath();
                    for (const l of iso.streets) {
                        const [ax, ay] = P(l[0], l[1], 0);
                        ctx.moveTo(ax, ay);
                        for (let i = 2; i < l.length; i += 2) {
                            const [bx, by] = P(l[i], l[i + 1], 0);
                            ctx.lineTo(bx, by);
                        }
                    }
                    ctx.stroke();
                    // the file is already back to front (tools/isomap.py)
                    const order = iso.buildings.map(b => [0, b]);
                    ctx.lineJoin = "round";
                    // seeded per building: the same detail every time
                    const dice = (a, c) => {
                        let t = Math.imul(a ^ 0x9e3779b9, 0x85ebca6b) ^ Math.imul(c + 1, 0xc2b2ae35);
                        t ^= t >>> 15;
                        t = Math.imul(t, 0x2c1b3c6d);
                        t ^= t >>> 12;
                        return (t >>> 0) / 4294967296;
                    };
                    const box = (cx, cy, sx, sy, za, zb) => {
                        const c = [[cx + sx, cy - sy], [cx + sx, cy + sy], [cx - sx, cy + sy]];
                        ctx.fillStyle = navy;
                        ctx.strokeStyle = ink(0.42);
                        ctx.lineWidth = 0.7;
                        for (const [[ax, ay], [bx, by]] of [[c[0], c[1]], [c[1], c[2]]]) {
                            const q = [P(ax, ay, za), P(bx, by, za), P(bx, by, zb), P(ax, ay, zb)];
                            ctx.beginPath();
                            ctx.moveTo(q[0][0], q[0][1]);
                            for (let i = 1; i < 4; i++)
                                ctx.lineTo(q[i][0], q[i][1]);
                            ctx.closePath();
                            ctx.fill();
                            ctx.stroke();
                        }
                        const t = [P(cx - sx, cy - sy, zb), P(cx + sx, cy - sy, zb), P(cx + sx, cy + sy, zb), P(cx - sx, cy + sy, zb)];
                        ctx.beginPath();
                        ctx.moveTo(t[0][0], t[0][1]);
                        for (let i = 1; i < 4; i++)
                            ctx.lineTo(t[i][0], t[i][1]);
                        ctx.closePath();
                        ctx.fill();
                        ctx.strokeStyle = ink(0.6);
                        ctx.stroke();
                    };
                    const haze = 28;
                    // the district's few tallest towers carry a landmark spire, a handful more a mast of a varying kind
                    const heights = iso.buildings.map(b => b[0]).sort((p, q) => q - p);
                    const zLand = heights[Math.min(7, heights.length - 1)];
                    // towers drawn later stand in front of earlier ones: a mast is skipped when a taller-looking tower in front
                    // of it would cover it, and the rest are drawn after all the buildings
                    const front = new Map();
                    iso.buildings.forEach((b, i) => {
                        if (b[0] < 45)
                            return;
                        let sx = 0, sy = 0;
                        const m = (b.length - 2) / 2;
                        for (let q = 0; q < m; q++) { sx += b[2 + q * 2] / m; sy += b[3 + q * 2] / m; }
                        const key = Math.floor(sx / 80) + "," + Math.floor(sy / 80);
                        if (!front.has(key))
                            front.set(key, []);
                        front.get(key).push([i, sx, sy, b[0]]);
                    });
                    const covered = (bi, mx, my, z) => {
                        const cx = Math.floor(mx / 80), cy = Math.floor(my / 80);
                        for (let gx = cx - 1; gx <= cx + 1; gx++)
                            for (let gy = cy - 1; gy <= cy + 1; gy++)
                                for (const [i, x, y, hz] of front.get(gx + "," + gy) ?? [])
                                    if (i > bi && hz > z * 0.8 && Math.hypot(x - mx, y - my) < 60)
                                        return true;
                        return false;
                    };
                    const pending = [];
                    const mast = (bi, mx, my, r, z, landmark) => {
                        const x = mx + (dice(bi, 710) - 0.5) * r * 1.4, y = my + (dice(bi, 711) - 0.5) * r * 1.4;
                        const kind = landmark ? 4 : Math.floor(dice(bi, 701) * 4);
                        // tall for the tower it sits on: a mast of 10-35% of its height, a landmark spire more
                        const h = Math.max(10, z * (landmark ? 0.25 + 0.15 * dice(bi, 702) : 0.1 + 0.25 * dice(bi, 702) * dice(bi, 703)));
                        const seg = (x0, y0, z0, x1, y1, z1) => {
                            const a = P(x0, y0, z0), b = P(x1, y1, z1);
                            ctx.moveTo(a[0], a[1]);
                            ctx.lineTo(b[0], b[1]);
                        };
                        ctx.strokeStyle = ink(0.75);
                        ctx.lineWidth = 1;
                        ctx.beginPath();
                        if (kind === 0) {
                            // a pole with one to three crossbars
                            seg(x, y, z, x, y, z + h);
                            const bars = 1 + Math.floor(dice(bi, 720) * 3);
                            for (let i = 0; i < bars; i++) {
                                const fz = z + h * (0.5 + 0.45 * dice(bi, 721 + i)), hw = 0.8 + 1.8 * dice(bi, 724 + i);
                                seg(x - hw, y + hw, fz, x + hw, y - hw, fz);
                            }
                        } else if (kind === 1) {
                            // a lattice mast: two legs closing toward the tip, zigzag between
                            const w0 = 1.3, n = 5 + Math.floor(dice(bi, 730) * 4);
                            seg(x - w0, y + w0, z, x - 0.2, y + 0.2, z + h);
                            seg(x + w0, y - w0, z, x + 0.2, y - 0.2, z + h);
                            for (let i = 0; i < n; i++) {
                                const t0 = i / n, t1 = (i + 1) / n, w1 = w0 + (0.2 - w0) * t0, w2 = w0 + (0.2 - w0) * t1;
                                const up = i % 2 === 0;
                                seg(up ? x - w1 : x + w1, up ? y + w1 : y - w1, z + h * t0, up ? x + w2 : x - w2, up ? y - w2 : y + w2, z + h * t1);
                            }
                        } else if (kind === 2) {
                            // two poles of different height with a tie between them
                            const o = 2 + 2 * dice(bi, 740), h2 = h * (0.5 + 0.3 * dice(bi, 741));
                            seg(x - o, y + o, z, x - o, y + o, z + h);
                            seg(x + o, y - o, z, x + o, y - o, z + h2);
                            seg(x - o, y + o, z + h2 * 0.55, x + o, y - o, z + h2 * 0.55);
                        } else if (kind === 3) {
                            // a pole with a dish: a ring on a short arm
                            seg(x, y, z, x, y, z + h);
                            const dz = z + h * (0.6 + 0.3 * dice(bi, 750)), side = dice(bi, 751) < 0.5 ? -1 : 1;
                            seg(x, y, dz, x + side * 2, y - side * 2, dz);
                            for (let a = 0; a <= 16; a++) {
                                const e = P(x + side * 2 + 1.7 * Math.cos(a / 16 * Math.PI * 2) * 0.7, y - side * 2 + 1.7 * Math.cos(a / 16 * Math.PI * 2) * 0.7, dz + 1.7 * Math.sin(a / 16 * Math.PI * 2));
                                a ? ctx.lineTo(e[0], e[1]) : ctx.moveTo(e[0], e[1]);
                            }
                        } else {
                            // a landmark spire: two sides meeting at the tip, a few bands across
                            const w0 = 2.2;
                            seg(x - w0, y + w0, z, x, y, z + h);
                            seg(x + w0, y - w0, z, x, y, z + h);
                            for (const t of [0.18, 0.4, 0.62]) {
                                const w = w0 * (1 - t);
                                seg(x - w, y + w, z + h * t, x + w, y - w, z + h * t);
                            }
                        }
                        ctx.stroke();
                    };
                    let helipads = 0;
                    // what the weather lands on, in drawing order (landMap): [0 wall | 1 roof, x, y, ...]
                    const surf = [];
                    for (let bi = 0; bi < order.length; bi++) {
                        const b = order[bi][1];
                        // [height, base, x0, y0, ...]
                        const z = b[0], z0 = b[1], n = (b.length - 2) / 2;
                        const pt = i => [b[2 + (i % n) * 2], b[3 + (i % n) * 2]];
                        let ar = 0;
                        for (let i = 0; i < n; i++) {
                            const [ax, ay] = pt(i), [bx, by] = pt(i + 1);
                            ar += ax * by - bx * ay;
                        }
                        const sgn = ar > 0 ? 1 : -1;
                        // near walls only, back to front, so a concave building's far wall can't cover its near one
                        const walls = [];
                        for (let i = 0; i < n; i++) {
                            const [ax, ay] = pt(i), [bx, by] = pt(i + 1);
                            if ((by - ay) * sgn - (bx - ax) * sgn > 0)
                                walls.push([(ax + bx + ay + by) / 2, ax, ay, bx, by]);
                        }
                        walls.sort((p, q) => p[0] - q[0]);
                        for (let wi = 0; wi < walls.length; wi++) {
                            const [, ax, ay, bx, by] = walls[wi];
                            const a0 = P(ax, ay, z0), b0 = P(bx, by, z0), a1 = P(ax, ay, z), b1 = P(bx, by, z);
                            surf.push([0, a0[0], a0[1], b0[0], b0[1], b1[0], b1[1], a1[0], a1[1]]);
                            ctx.beginPath();
                            ctx.moveTo(a0[0], a0[1]); ctx.lineTo(b0[0], b0[1]); ctx.lineTo(b1[0], b1[1]); ctx.lineTo(a1[0], a1[1]);
                            ctx.closePath();
                            ctx.fillStyle = navy;
                            ctx.fill();
                            ctx.strokeStyle = ink(0.3);
                            ctx.lineWidth = 0.8;
                            ctx.stroke();
                            ctx.strokeStyle = ink(0.09);
                            ctx.beginPath();
                            for (let f = z0 + 6.2; f < z - 1; f += 6.2) {
                                const fa = P(ax, ay, f), fb = P(bx, by, f);
                                ctx.moveTo(fa[0], fa[1]);
                                ctx.lineTo(fb[0], fb[1]);
                            }
                            ctx.stroke();
                            // facade texture in the same ink, one style per building: fins, window ribbons, a lit-cell grid,
                            // or braced bays
                            const wl = Math.hypot(bx - ax, by - ay), wh = z - z0;
                            if (wl > 7 && wh > 12) {
                                const st = dice(bi, 600);
                                const at = (t, zz) => P(ax + (bx - ax) * t, ay + (by - ay) * t, zz);
                                const ztop = z - 1.5, zbot = z0 + 3.2;
                                if (st < 0.26) {
                                    // fins
                                    const nf = Math.min(60, Math.floor(wl / 3.2));
                                    ctx.strokeStyle = ink(0.19);
                                    ctx.lineWidth = 0.7;
                                    ctx.beginPath();
                                    for (let j = 1; j < nf; j++) {
                                        const p0 = at(j / nf, zbot), p1 = at(j / nf, ztop);
                                        ctx.moveTo(p0[0], p0[1]);
                                        ctx.lineTo(p1[0], p1[1]);
                                    }
                                    ctx.stroke();
                                } else if (st < 0.5) {
                                    // window ribbons, broken into runs
                                    ctx.fillStyle = ink(0.18);
                                    for (let f = zbot; f + 3.6 < ztop; f += 6.2) {
                                        let t = 0.06;
                                        while (t < 0.94) {
                                            const run = Math.min(0.94 - t, (6 + 14 * dice(bi * 131 + wi, Math.floor(f * 3) + Math.floor(t * 40))) / wl);
                                            if (dice(bi * 977 + wi, Math.floor(f) * 31 + Math.floor(t * 100)) < 0.8) {
                                                const q0 = at(t, f + 1.2), q1 = at(t + run, f + 1.2), q2 = at(t + run, f + 3.6), q3 = at(t, f + 3.6);
                                                ctx.beginPath();
                                                ctx.moveTo(q0[0], q0[1]); ctx.lineTo(q1[0], q1[1]); ctx.lineTo(q2[0], q2[1]); ctx.lineTo(q3[0], q3[1]);
                                                ctx.closePath();
                                                ctx.fill();
                                            }
                                            t += run + 2.5 / wl;
                                        }
                                    }
                                } else if (st < 0.72) {
                                    // a grid of cells, some lit
                                    const cw = Math.max(2.6, wl / Math.min(30, Math.floor(wl / 2.6)));
                                    const cols = Math.floor(wl / cw);
                                    ctx.fillStyle = ink(0.26);
                                    let cells = 0;
                                    for (let f = zbot; f + 3 < ztop && cells < 260; f += 3.1)
                                        for (let c = 0; c < cols; c++) {
                                            if (dice(bi * 613 + wi, Math.floor(f * 5) * 97 + c) < 0.2) {
                                                const t0 = (c + 0.15) / cols, t1 = (c + 0.85) / cols;
                                                const q0 = at(t0, f + 0.5), q1 = at(t1, f + 0.5), q2 = at(t1, f + 2.4), q3 = at(t0, f + 2.4);
                                                ctx.beginPath();
                                                ctx.moveTo(q0[0], q0[1]); ctx.lineTo(q1[0], q1[1]); ctx.lineTo(q2[0], q2[1]); ctx.lineTo(q3[0], q3[1]);
                                                ctx.closePath();
                                                ctx.fill();
                                                cells++;
                                            }
                                        }
                                } else if (st < 0.86 && z >= 36 && wl > 12) {
                                    // braced bays: a column every ~8 m, crossed over two floors
                                    const nb = Math.min(24, Math.floor(wl / 8));
                                    ctx.strokeStyle = ink(0.18);
                                    ctx.lineWidth = 0.7;
                                    ctx.beginPath();
                                    for (let j = 0; j <= nb; j++) {
                                        const p0 = at(j / nb, zbot), p1 = at(j / nb, ztop);
                                        ctx.moveTo(p0[0], p0[1]);
                                        ctx.lineTo(p1[0], p1[1]);
                                    }
                                    for (let j = 0; j < nb; j++)
                                        for (let f = zbot; f + 12.4 <= ztop; f += 12.4) {
                                            const d0 = at(j / nb, f), d1 = at((j + 1) / nb, f + 12.4), d2 = at((j + 1) / nb, f), d3 = at(j / nb, f + 12.4);
                                            ctx.moveTo(d0[0], d0[1]); ctx.lineTo(d1[0], d1[1]);
                                            ctx.moveTo(d2[0], d2[1]); ctx.lineTo(d3[0], d3[1]);
                                        }
                                    ctx.stroke();
                                }
                            }
                            // street-level mist thinning by ~28 m
                            const mx2 = (ax + bx) / 2, my2 = (ay + by) / 2;
                            if (z0 < haze) {
                                const g0 = P(mx2, my2, z0), g1 = P(mx2, my2, haze);
                                const g = ctx.createLinearGradient(g0[0], g0[1], g1[0], g1[1]);
                                g.addColorStop(0, "rgba(" + ln + "," + (0.3 * f * (1 - z0 / haze)) + ")");
                                g.addColorStop(1, "rgba(" + ln + ",0)");
                                ctx.beginPath();
                                ctx.moveTo(a0[0], a0[1]); ctx.lineTo(b0[0], b0[1]); ctx.lineTo(b1[0], b1[1]); ctx.lineTo(a1[0], a1[1]);
                                ctx.closePath();
                                ctx.fillStyle = g;
                                ctx.fill();
                            }
                        }
                        const roof = [1];
                        ctx.beginPath();
                        for (let i = 0; i < n; i++) {
                            const [x, y] = pt(i), r = P(x, y, z);
                            i ? ctx.lineTo(r[0], r[1]) : ctx.moveTo(r[0], r[1]);
                            roof.push(r[0], r[1]);
                        }
                        surf.push(roof);
                        ctx.closePath();
                        ctx.fillStyle = navy;
                        ctx.fill();
                        ctx.strokeStyle = ink(0.55);
                        ctx.lineWidth = 1;
                        ctx.stroke();
                        if (z < haze) {
                            ctx.fillStyle = "rgba(" + ln + "," + (0.3 * f * (1 - z / haze) * 0.8) + ")";
                            ctx.fill();
                        }
                        const area = Math.abs(ar) / 2;
                        let mx = 0, my = 0;
                        for (let i = 0; i < n; i++) {
                            const [x, y] = pt(i);
                            mx += x / n;
                            my += y / n;
                        }
                        if (z >= 20 && area > 120) {
                            const r = Math.sqrt(area) * 0.22;
                            if (z >= 90 && area > 900 && helipads < 3 && dice(bi, 300) < 0.5) {
                                helipads++;
                                ctx.strokeStyle = ink(0.6);
                                ctx.lineWidth = 0.8;
                                ctx.beginPath();
                                for (let a = 0; a <= 24; a++) {
                                    const e = P(mx + 7 * Math.cos(a / 24 * Math.PI * 2), my + 7 * Math.sin(a / 24 * Math.PI * 2), z);
                                    a ? ctx.lineTo(e[0], e[1]) : ctx.moveTo(e[0], e[1]);
                                }
                                for (const [x0, y0, x1, y1] of [[-2.5, -3, -2.5, 3], [2.5, -3, 2.5, 3], [-2.5, 0, 2.5, 0]]) {
                                    const e0 = P(mx + x0, my + y0, z), e1 = P(mx + x1, my + y1, z);
                                    ctx.moveTo(e0[0], e0[1]);
                                    ctx.lineTo(e1[0], e1[1]);
                                }
                                ctx.stroke();
                            } else {
                                const units = 1 + Math.floor(dice(bi, 200) * 3);
                                for (let u = 0; u < units; u++)
                                    box(mx + (dice(bi, 210 + u) - 0.5) * r * 2, my + (dice(bi, 220 + u) - 0.5) * r * 2, 1.3, 1.3, z, z + 1.6);
                                if (dice(bi, 230) < 0.6)
                                    box(mx + (dice(bi, 231) - 0.5) * r, my + (dice(bi, 232) - 0.5) * r, 1.6, 1.6, z, z + 3.2);
                                if (dice(bi, 240) < 0.35) {
                                    const hgt = 6 + 12 * dice(bi, 241), ax = mx + (dice(bi, 242) - 0.5) * r, ay = my + (dice(bi, 243) - 0.5) * r;
                                    const f0 = P(ax, ay, z), f1 = P(ax, ay, z + hgt);
                                    ctx.strokeStyle = ink(0.5);
                                    ctx.lineWidth = 0.8;
                                    ctx.beginPath();
                                    ctx.moveTo(f0[0], f0[1]);
                                    ctx.lineTo(f1[0], f1[1]);
                                    for (const fz of [0.55, 0.8]) {
                                        const c0 = P(ax - 1.4, ay + 1.4, z + hgt * fz), c1 = P(ax + 1.4, ay - 1.4, z + hgt * fz);
                                        ctx.moveTo(c0[0], c0[1]);
                                        ctx.lineTo(c1[0], c1[1]);
                                    }
                                    ctx.stroke();
                                }
                            }
                        }
                        // the big towers get a recessed roof and, rarely, an antenna; low sheds get tanks and stacks, all in the one ink.
                        // Seeded like the rest, so the same every time
                        if (z >= 55 && area > 350) {
                            // a recessed roof: a second outline inside the first, as a parapet
                            if (dice(bi, 420) < 0.5) {
                                ctx.beginPath();
                                for (let i = 0; i < n; i++) {
                                    const [x, y] = pt(i), r = P(mx + (x - mx) * 0.86, my + (y - my) * 0.86, z);
                                    i ? ctx.lineTo(r[0], r[1]) : ctx.moveTo(r[0], r[1]);
                                }
                                ctx.closePath();
                                ctx.strokeStyle = ink(0.35);
                                ctx.lineWidth = 0.8;
                                ctx.stroke();
                            }
                            // antennas: the tallest in the district always, a few others, never the same twice
                            if (z >= 60 && (z >= zLand || dice(bi, 700) < 0.09) && !covered(bi, mx, my, z))
                                pending.push([bi, mx, my, Math.sqrt(area) * 0.22, z, z >= zLand]);
                        } else if (z < 30 && area > 1400) {
                            const r = Math.sqrt(area) * 0.22;
                            // a water tank
                            if (dice(bi, 500) < 0.3) {
                                const tx = mx + (dice(bi, 501) - 0.5) * r * 2, ty = my + (dice(bi, 502) - 0.5) * r * 2, tr = 3.2, th = 5;
                                const ring = zz => {
                                    ctx.beginPath();
                                    for (let a = 0; a <= 20; a++) {
                                        const e = P(tx + tr * Math.cos(a / 20 * Math.PI * 2), ty + tr * Math.sin(a / 20 * Math.PI * 2), zz);
                                        a ? ctx.lineTo(e[0], e[1]) : ctx.moveTo(e[0], e[1]);
                                    }
                                };
                                const k2 = tr / Math.SQRT2;
                                ctx.fillStyle = navy;
                                ctx.strokeStyle = ink(0.5);
                                ctx.lineWidth = 0.8;
                                ring(z);
                                ctx.fill();
                                ctx.stroke();
                                const l0 = P(tx - k2, ty + k2, z), l1 = P(tx - k2, ty + k2, z + th), r0 = P(tx + k2, ty - k2, z), r1 = P(tx + k2, ty - k2, z + th);
                                ctx.beginPath();
                                ctx.moveTo(l0[0], l0[1]); ctx.lineTo(l1[0], l1[1]);
                                ctx.lineTo(r1[0], r1[1]); ctx.lineTo(r0[0], r0[1]);
                                ctx.closePath();
                                ctx.fill();
                                ring(z + th);
                                ctx.fill();
                                ctx.strokeStyle = ink(0.6);
                                ctx.stroke();
                            }
                            // a stack with a small tip
                            if (dice(bi, 510) < 0.18) {
                                const sx2 = mx + (dice(bi, 511) - 0.5) * r * 2, sy2 = my + (dice(bi, 512) - 0.5) * r * 2;
                                const c0 = P(sx2, sy2, z), c1 = P(sx2, sy2, z + 14 + 8 * dice(bi, 513));
                                ctx.strokeStyle = ink(0.6);
                                ctx.lineWidth = 1.4;
                                ctx.beginPath();
                                ctx.moveTo(c0[0], c0[1]);
                                ctx.lineTo(c1[0], c1[1]);
                                ctx.stroke();
                                ctx.fillStyle = ink(0.8);
                                ctx.fillRect(c1[0] - 1, c1[1] - 1, 2, 2);
                            }
                        }
                    }
                    for (const m of pending)
                        mast(...m);
                    const roads = [];
                    for (const l of iso.streets) {
                        const pts = [], cum = [0];
                        for (let i = 0; i < l.length; i += 2) {
                            const [x, y] = P(l[i], l[i + 1], 0);
                            if (pts.length)
                                cum.push(cum[cum.length - 1] + Math.hypot(x - pts[pts.length - 2], y - pts[pts.length - 1]));
                            pts.push(x, y);
                        }
                        const len = cum[cum.length - 1];
                        if (len > 20)
                            roads.push({ pts, cum, len });
                    }
                    roadMap.roads = roads;
                    landMap.roads = roads;
                    landMap.surfaces = surf;
                }
            }
        }

        // the intercept (Wintermute.qml): the city sags into slow drips (shaders/smear.frag)
        readonly property bool smearing: Scenery.city && Wintermute.active
        ShaderEffectSource {
            id: cityTex
            sourceItem: city
            hideSource: win.smearing
            live: win.smearing
            visible: false
        }
        ShaderEffect {
            id: citySmear
            anchors.fill: parent
            visible: win.smearing && opacity > 0
            opacity: city.opacity
            readonly property vector2d size: Qt.vector2d(width, height)
            property variant source: cityTex
            property real level: Wintermute.level
            property real time: 0
            // see-through drips, no tint: the city shows through its own smear
            readonly property color tint: "transparent"
            readonly property real veil: 0.45
            fragmentShader: Qt.resolvedUrl("shaders/smear.frag.qsb")
            // held while locked: the lock surface covers it
            FrameAnimation {
                running: citySmear.visible && !Panels.locked
                onTriggered: citySmear.time += frameTime
            }
        }

        // heavy weather greys the district out a little, as the air fills
        Rectangle {
            anchors.fill: parent
            visible: opacity > 0
            opacity: city.opacity
            color: Qt.alpha(Theme.bg, Sprawl.falling ? 0.22 * Sprawl.strength : 0)
            Behavior on color {
                ColorAnimation { duration: 4000 }
            }
        }
        // the district's live rain or snow (Sprawl.qml, shaders/cityrain.frag), straight down, landing on the roofs and
        // the ground and never on a wall. Sized in the drawing's metres (m px each) so it matches the towers: bigger
        // drops fall faster, from 3 m/s in a drizzle to 9 m/s in a downpour, their streaks 2 m per m/s; drop columns
        // 9 to 5 m apart; snow at about 1 m/s. The wind leans them: a drop drifts the wind speed over its fall speed
        // for each metre it falls (a drizzle slants more than a downpour), at most 30 degrees off vertical (snow 50) so
        // a storm stays readable, none in a calm under 2 m/s; the drift is projected like the buildings
        ShaderEffect {
            id: cityRain
            anchors.fill: parent
            property real level: Scenery.city && root.isomap !== null && (Sprawl.falling || Sprawl.wet > 0.01) ? 1 : 0
            Behavior on level {
                NumberAnimation { duration: 1200; easing.type: Easing.InOutQuad }
            }
            visible: opacity > 0
            opacity: level * city.opacity
            readonly property real t: Sprawl.strength
            readonly property real m: root.cityScale
            readonly property real fallMs: Sprawl.snowing ? 1 + 0.4 * t : 3 + 6 * t
            property real time: 0
            readonly property vector2d size: Qt.vector2d(width, height)
            readonly property color color: Qt.rgba(0.8, 0.78, 0.73, 0.7 + 0.25 * t)
            readonly property real gap: Math.max(3, Math.round((9 - 4 * t) * m))
            readonly property real len: 2 * fallMs * m
            readonly property real fall: 110 * m
            // the city's rain runs 45x real speed, so the fall reads at this scale
            readonly property real speed: 45 * fallMs * m
            readonly property real density: Sprawl.falling ? 0.35 + 0.65 * t : 0
            readonly property real splash: Sprawl.snowing ? 1.2 : 0.22
            readonly property real snow: Sprawl.snowing ? 1 : 0
            readonly property real showery: Sprawl.showery
            readonly property real wet: Sprawl.wet
            readonly property real scale: m
            // the drift per metre of fall, east (x) and south (y) as the drawing's axes, then on screen
            readonly property real windU: Sprawl.wind < 2 ? 0 : Sprawl.wind
            readonly property real drift: Math.min(windU / fallMs, Sprawl.snowing ? 1.19 : 0.577)
            readonly property real hx: -Math.sin(Sprawl.windFrom * Math.PI / 180) * drift
            readonly property real hy: Math.cos(Sprawl.windFrom * Math.PI / 180) * drift
            readonly property real vy: 1 + (hx + hy) * 0.5
            readonly property real slope: (hx - hy) * Math.cos(Math.PI / 6) / vy
            readonly property real toward: (hx + hy) / 1.632
            property variant land: landTex
            fragmentShader: Qt.resolvedUrl("shaders/cityrain.frag.qsb")
            FrameAnimation {
                // held while locked: the lock surface covers it
                running: cityRain.visible && !Panels.locked
                onTriggered: cityRain.time += frameTime
            }
        }

        // the city sinks into haze toward the top, so the bar's readouts sit on near-empty dark rather than line art:
        // charcoal held through the bar's height, thinning out over the next ~80 px
        Rectangle {
            visible: Scenery.city && opacity > 0
            opacity: city.opacity
            width: parent.width
            height: Theme.barHeight + 80
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.alpha(Theme.bg, 0.9) }
                GradientStop { position: Theme.barHeight / (Theme.barHeight + 80); color: Qt.alpha(Theme.bg, 0.78) }
                GradientStop { position: 1; color: Qt.alpha(Theme.bg, 0) }
            }
        }

        // scanlines: every third row darkened, from the top (Tile centres by default)
        Image {
            id: scan
            anchors.fill: parent
            fillMode: Image.Tile
            horizontalAlignment: Image.AlignLeft
            verticalAlignment: Image.AlignTop
            source: Qt.resolvedUrl("textures/scan.png")
        }

        // station weather (signal-stations.json "weather": rain, fog, ...) behind windows, only while the workspace
        // has some, so it shows in the bar and gaps
        Item {
            id: weather
            anchors.fill: parent
            // extras and the kinds left out are kept here: a sync replaces a station's entry
            readonly property var extras: ({
                "vault-archives": ["dust"],
                "the-crypt": ["stone"]
            })
            readonly property var without: ({
                "nightbus": ["rain"]
            })
            readonly property var kinds: {
                const w = (Radio.stations.find(s => s.id === Radio.stationId) ?? {}).weather;
                const off = without[Radio.stationId] ?? [];
                return (Array.isArray(w) ? w : w ? [w] : []).concat(extras[Radio.stationId] ?? []).filter(k => !off.includes(k));
            }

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

        // the title block: a CAD strip of cells along the bottom: sheet (the workspace's number), site and weather,
        // machine (Sys), the maker's mark
        Item {
            id: block
            // a string, so the strip only rebuilds when the shown minute changes
            readonly property string upText: Sys.uptime ? span(Sys.uptime) : "--"
            function span(sec) {
                const m = Math.floor(sec / 60), hr = Math.floor(m / 60), d = Math.floor(hr / 24);
                return d ? d + "D " + hr % 24 + "H" : hr ? hr + "H " + m % 60 + "M" : m + "M";
            }
            opacity: win.sheet
            visible: opacity > 0
            // [label, value]; " ▪ " in a value draws a small square dot
            readonly property var siteCells: {
                const iso = root.isomap;
                if (Scenery.city && iso)
                    return [["STANDORT", iso.place ?? ""], ["SEKTOR", iso.name ?? ""]];
                const sh = Survey.sheet;
                return [["STANDORT", sh ? sh.name : "--"], ["WETTER", Survey.weather], ["TEMP", Survey.temperature],
                    ["WIND", Survey.windSpeed], ["NEUSCHNEE", Survey.freshSnow]];
            }
            // the NixOS build and generation get cells of their own, only on NixOS
            readonly property var sysCells: [["HOST", (Sys.host || "--").toUpperCase()]].concat(Sys.build ? [["BUILD", Sys.build.split(".").slice(0, 3).join(".")]] : [], Sys.gen ? [["GEN", String(Sys.gen)]] : [], [
                ["KERNEL", Sys.kernel || "--"],
                ["LAUFZEIT", upText]
            ])
            readonly property var ws: win.ws
            readonly property var cells: [["BLATT", block.ws ? String(block.ws.num).padStart(2, "0") : "--"]].concat(siteCells, sysCells)
            readonly property int logoW: 190
            // cells sized to their text (monospace, measured once), spare room shared out, scaled down on narrow screens
            TextMetrics {
                id: valueM
                font.family: Theme.font
                font.pixelSize: Theme.textReadout
                font.letterSpacing: 1
                text: "0000000000"
            }
            TextMetrics {
                id: labelM
                font.family: Theme.font
                font.pixelSize: Theme.textBody
                font.letterSpacing: 1
                text: "0000000000"
            }
            function natural(c) {
                const parts = String(c[1]).split(" ▪ ");
                const value = parts.reduce((t, p) => t + p.length, 0) * valueM.advanceWidth / 10 + (parts.length - 1) * 20;
                return Math.ceil(Math.max(value, c[0].length * labelM.advanceWidth / 10)) + 22;
            }
            readonly property var naturals: cells.map(c => natural(c))
            readonly property real naturalSum: naturals.reduce((t, w) => t + w, 0)
            readonly property real room: width - logoW
            readonly property real share: Math.max(0, (room - naturalSum) / Math.max(1, cells.length))
            readonly property real fit: Math.min(1, room / Math.max(1, naturalSum))
            // the operating system and its mark in Replika's orange, every cell grey
            readonly property color heading: Theme.accent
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
                            font.pixelSize: Theme.textBody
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
                                    Rectangle {
                                        visible: index > 0
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 4
                                        height: 4
                                        color: block.value
                                    }
                                    Text {
                                        text: modelData
                                        color: block.value
                                        font.family: Theme.font
                                        font.pixelSize: Theme.textReadout
                                        font.letterSpacing: 1
                                        renderType: Text.NativeRendering
                                    }
                                }
                            }
                        }
                    }
                }
            }
            // the logo cell: KasasagiMark, version over name (Sys: KASASAGI OS on every distro)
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
                            text: Sys.osVersion
                            color: block.heading
                            font.family: Theme.font
                            font.pixelSize: Theme.textReadout
                            font.letterSpacing: 2
                            renderType: Text.NativeRendering
                        }
                        Text {
                            text: Sys.osName
                            color: block.heading
                            font.family: Theme.font
                            font.pixelSize: Theme.textReadout
                            font.letterSpacing: 1
                            renderType: Text.NativeRendering
                        }
                    }
                }
            }
        }
    }
}
