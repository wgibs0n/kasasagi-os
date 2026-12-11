import QtQuick

// One reel of the radio panel's tape deck (MediaPanel.qml), drawn once and turned by `rotation` on the GPU: the flange,
// the window with its three cut-outs, the hub with its label (`words` around it) and spokes. Centre it on the reel's
// spot; side 1 starts 0.7 rad round so the two never line up.
Canvas {
    id: reel
    property real r: 40
    property int side: 0
    property string words: ""
    property color ink
    property color fg
    property bool covert: false
    property string fontFamily: ""
    // drawn at twice the size and shown at half: a turned texture resamples, and the extra pixels keep the thin
    // rings and the label crisp
    readonly property real ss: 2
    width: Math.ceil(2 * r + 4) * ss
    height: width
    scale: 1 / ss
    antialiasing: true
    smooth: true

    // repainted only when what it shows changes
    readonly property string look: [r, side, words, ink, fg, covert, fontFamily, Theme.bg].join("|")
    onLookChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        ctx.scale(ss, ss);
        const R = r, x = width / ss / 2, cy = height / ss / 2, ink = String(reel.ink), fg = String(reel.fg);
        const font = px => px + "px '" + fontFamily + "'";
        const circle = (cx, cyy, rr) => {
            ctx.beginPath();
            ctx.arc(cx, cyy, rr, 0, Math.PI * 2);
        };
        ctx.lineWidth = covert ? 1 : 1.2;
        ctx.strokeStyle = ink;
        ctx.fillStyle = ink;
        const turn = side * 0.7;
        circle(x, cy, R);
        ctx.globalAlpha = covert ? 0.04 : 0.07;
        ctx.fill();
        ctx.globalAlpha = 1;
        ctx.stroke();
        circle(x, cy, R * 0.62);
        ctx.globalAlpha = covert ? 0.14 : 0.28;
        ctx.fill();
        ctx.globalAlpha = 1;
        ctx.stroke();
        for (let i = 0; i < 3; i++) {
            const t0 = turn + i * Math.PI * 2 / 3, t1 = t0 + Math.PI * 0.42;
            ctx.beginPath();
            ctx.arc(x, cy, R * 0.9, t0, t1);
            ctx.arc(x, cy, R * 0.7, t1, t0, true);
            ctx.closePath();
            ctx.stroke();
        }
        circle(x, cy, R * 0.5);
        ctx.globalAlpha = 0.5;
        ctx.fillStyle = String(Theme.bg);
        ctx.fill();
        ctx.globalAlpha = 1;
        ctx.stroke();
        if (words !== "") {
            ctx.font = "bold " + font(7);
            ctx.fillStyle = String(Theme.fg);
            ctx.textAlign = "center";
            const rad = R * 0.37, step = 5.4 / rad;
            const n = Math.min(words.length, Math.floor(Math.PI * 2 / step));
            for (let c = 0; c < n; c++) {
                const t = turn - Math.PI / 2 + c * step;
                ctx.save();
                ctx.translate(x + Math.cos(t) * rad, cy + Math.sin(t) * rad);
                ctx.rotate(t + Math.PI / 2);
                ctx.fillText(words[c], 0, 2.5);
                ctx.restore();
            }
        }
        ctx.strokeStyle = fg;
        circle(x, cy, R * 0.2);
        ctx.stroke();
        for (let i = 0; i < 3; i++) {
            const t = turn + i * Math.PI * 2 / 3 + Math.PI / 3;
            ctx.beginPath();
            ctx.moveTo(x + Math.cos(t) * R * 0.08, cy + Math.sin(t) * R * 0.08);
            ctx.lineTo(x + Math.cos(t) * R * 0.2, cy + Math.sin(t) * R * 0.2);
            ctx.stroke();
        }
        circle(x, cy, 1.6);
        ctx.fillStyle = fg;
        ctx.fill();
    }
}
