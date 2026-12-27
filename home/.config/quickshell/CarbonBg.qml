import QtQuick

// Panel surface. Replika: grain and scanlines like the backdrop, as tiled textures (textures/, made by
// tools/grain.qml), so a resize costs nothing. Covert: Theme.panelBg, see-through for Hyprland's blur, plus `shards`
// on menu-like windows (a Canvas, repainted on resize).
Item {
    id: carbon
    property bool shards: false

    component Tile: Image {
        anchors.fill: parent
        fillMode: Image.Tile
        // from the top-left, so the scanlines start on the first row (Tile centres by default)
        horizontalAlignment: Image.AlignLeft
        verticalAlignment: Image.AlignTop
    }

    // Replika
    Rectangle {
        anchors.fill: parent
        visible: Theme.textured
        color: Theme.shade("#161616")
        Tile { source: Qt.resolvedUrl("textures/grain-panel.png") }
        Tile { source: Qt.resolvedUrl("textures/scan.png") }
    }

    // covert
    Rectangle {
        anchors.fill: parent
        visible: !Theme.textured
        color: Theme.panelBg
    }
    Canvas {
        id: facetCanvas
        anchors.fill: parent
        visible: !Theme.textured && Theme.icons && carbon.shards
        onWidthChanged: if (visible) requestPaint()
        onHeightChanged: if (visible) requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            carbon.facets(ctx, width, height);
        }
    }

    function facets(ctx, w, h) {
        // seeded (mulberry32), so a window always gets the same shards
        let seed = Math.round(w * 7919 + h);
        const rnd = () => {
            seed = (seed + 0x6D2B79F5) | 0;
            let t = Math.imul(seed ^ seed >>> 15, 1 | seed);
            t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t;
            return ((t ^ t >>> 14) >>> 0) / 4294967296;
        };
        const cell = 130;
        const cols = Math.ceil(w / cell) + 1, rows = Math.ceil(h / cell) + 1;
        const pts = [];
        for (let r = 0; r <= rows; r++)
            for (let c = 0; c <= cols; c++) {
                const edge = r === 0 || c === 0 || r === rows || c === cols;
                pts.push([c * cell + (edge ? 0 : (rnd() - 0.5) * cell * 0.8), r * cell + (edge ? 0 : (rnd() - 0.5) * cell * 0.8)]);
            }
        const at = (r, c) => pts[r * (cols + 1) + c];
        const tri = (a, b, d) => {
            const light = rnd() < 0.5;
            ctx.fillStyle = light ? "rgba(255,255,255," + (rnd() * 0.035).toFixed(3) + ")" : "rgba(0,0,0," + (rnd() * 0.18).toFixed(3) + ")";
            ctx.beginPath();
            ctx.moveTo(a[0], a[1]);
            ctx.lineTo(b[0], b[1]);
            ctx.lineTo(d[0], d[1]);
            ctx.closePath();
            ctx.fill();
        };
        for (let r = 0; r < rows; r++)
            for (let c = 0; c < cols; c++) {
                const p = at(r, c), q = at(r, c + 1), s = at(r + 1, c), t = at(r + 1, c + 1);
                if (rnd() < 0.5) {
                    tri(p, q, t);
                    tri(p, t, s);
                } else {
                    tri(p, q, s);
                    tri(q, t, s);
                }
            }
    }
}
