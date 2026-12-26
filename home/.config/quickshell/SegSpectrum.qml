import QtQuick

// Signalis receiver spectrum, drawn by shaders/segspectrum.frag; QML only packs the levels, four per vec4.
// Up to 36 bands. `columns` draws fewer, wider columns than there are bands, each the loudest of the bands it covers
// (0: one column per band). `peakHold`: each column leaves one lit segment at its highest point, as on a Technics VFD,
// held a moment and then drifting back down.
ShaderEffect {
    id: root
    property var levels: []
    property real maxLevel: 16
    property int columns: 0
    property int rows: 14
    // drawn share of each column slot
    property real colFill: 0
    property int rowGap: 2
    property color lit: Theme.fg
    property color unlit: Theme.border
    property real unlitAlpha: 0.45
    property bool peakHold: false
    // seconds a peak stays put, then its fall in full heights per second
    property real peakHoldTime: 0.6
    property real peakFall: 0.45

    fragmentShader: Qt.resolvedUrl("shaders/segspectrum.frag.qsb")
    visible: count > 0

    // the levels one per drawn column
    readonly property var drawn: {
        const l = root.levels ?? [], n = Math.min(36, l.length);
        if (root.columns <= 0 || root.columns >= n)
            return l;
        const out = [];
        for (let c = 0; c < root.columns; c++) {
            const a = Math.floor(c * n / root.columns), b = Math.max(a + 1, Math.floor((c + 1) * n / root.columns));
            out.push(Math.max(...l.slice(a, b)));
        }
        return out;
    }

    // levels i*4 .. i*4+3, 0..1
    function quad(i) {
        const l = root.drawn, m = root.maxLevel > 0 ? root.maxLevel : 1;
        return Qt.vector4d((l[i * 4] ?? 0) / m, (l[i * 4 + 1] ?? 0) / m, (l[i * 4 + 2] ?? 0) / m, (l[i * 4 + 3] ?? 0) / m);
    }

    // the peaks, 0..1 per drawn column: a new high takes over at once and restarts its hold; after the hold it falls,
    // never below the column itself. Stepped with the levels (the analyser's 20 fps), not every display frame, so the
    // dots cost no extra redraws; `idle` finishes a fall once the analyser has gone quiet, so no dot hangs mid-air
    property var peaks: []
    property var held: []
    property double lastStep: 0
    function stepPeaks() {
        const now = Date.now(), dt = root.lastStep > 0 ? Math.min(0.2, (now - root.lastStep) / 1000) : 0;
        root.lastStep = now;
        const l = root.drawn, m = root.maxLevel > 0 ? root.maxLevel : 1, p = root.peaks.slice(), h = root.held.slice();
        let moved = false;
        for (let i = 0; i < l.length && i < 36; i++) {
            const v = Math.max(0, Math.min(1, (l[i] ?? 0) / m)), was = p[i] ?? 0;
            if (v >= was) {
                p[i] = v;
                h[i] = root.peakHoldTime;
            } else if ((h[i] ?? 0) > 0)
                h[i] -= dt;
            else
                p[i] = Math.max(v, was - root.peakFall * dt);
            if (p[i] !== was)
                moved = true;
        }
        root.held = h;
        if (moved)
            root.peaks = p;
    }
    onDrawnChanged: if (root.peakHold)
        stepPeaks()
    Timer {
        id: idle
        interval: 50
        repeat: true
        running: root.peakHold && root.visible && root.peaks.some(v => v > 0)
        onTriggered: if (Date.now() - root.lastStep > 80)
            root.stepPeaks()
    }

    function peakQuad(i) {
        const p = root.peakHold ? root.peaks : [];
        return Qt.vector4d(p[i * 4] ?? 0, p[i * 4 + 1] ?? 0, p[i * 4 + 2] ?? 0, p[i * 4 + 3] ?? 0);
    }

    // the shader counts device pixels: at a fractional scale (1.2) a 1 px logical gap would land as 1 or 0 real pixels
    readonly property real dpr: Screen.devicePixelRatio || 1
    property point size: Qt.point(root.width * root.dpr, root.height * root.dpr)
    property real count: Math.min(36, root.drawn?.length ?? 0)
    // floats on purpose: int properties arrive in float uniforms as 0
    property real gap: Math.max(1, Math.round(root.rowGap * root.dpr))
    // `rows` is the aim: the pitch (segment + gap) rounded to whole device pixels, then as many rows as fit
    property real rowPitch: Math.max(root.gap + 1, Math.round(root.size.y / Math.max(1, root.rows)))
    property real rowCount: Math.max(1, Math.floor(root.size.y / root.rowPitch))
    property vector4d l0: quad(0)
    property vector4d l1: quad(1)
    property vector4d l2: quad(2)
    property vector4d l3: quad(3)
    property vector4d l4: quad(4)
    property vector4d l5: quad(5)
    property vector4d l6: quad(6)
    property vector4d l7: quad(7)
    property vector4d l8: quad(8)
    property vector4d p0: peakQuad(0)
    property vector4d p1: peakQuad(1)
    property vector4d p2: peakQuad(2)
    property vector4d p3: peakQuad(3)
    property vector4d p4: peakQuad(4)
    property vector4d p5: peakQuad(5)
    property vector4d p6: peakQuad(6)
    property vector4d p7: peakQuad(7)
    property vector4d p8: peakQuad(8)
    property color cLit: lit
    property color cUnlit: unlit
}
