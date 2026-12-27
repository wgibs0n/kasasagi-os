import QtQuick

// The battery panel's monitor trace (BatteryPanel.qml): a 12 px grid, then the beat drawn once over one screen width plus
// a beat and slid left on the GPU, so it scrolls every frame without repainting. The grid is clipped to the box's cut
// bottom-right corner (`cut`); the trace stays clear of it.
//   beat   px between beats (quantised to 2 px, so a tempo glide repaints a few times, not every frame)
//   lift   the spike's height, 1 = 34 px
Item {
    id: trace
    property real beat: 104
    property real lift: 1
    property color color: Theme.shade("#ffffff")
    property real cut: 12
    property bool running: false
    // px a second, as the 20 fps stepper had it (3 px a tick)
    readonly property real speed: 60

    readonly property real period: Math.max(8, Math.round(beat / 2) * 2)
    readonly property real spike: Math.round(lift * 20) / 20

    Canvas {
        id: grid
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            const w = width, h = height, c = trace.cut;
            ctx.reset();
            ctx.beginPath();
            ctx.moveTo(0, 0); ctx.lineTo(w, 0); ctx.lineTo(w, h - c); ctx.lineTo(w - c, h); ctx.lineTo(0, h);
            ctx.closePath();
            ctx.clip();
            ctx.strokeStyle = "rgba(0,0,0,0.14)";
            ctx.lineWidth = 1;
            for (let x = 0; x < w; x += 12) { ctx.beginPath(); ctx.moveTo(x + 0.5, 0); ctx.lineTo(x + 0.5, h); ctx.stroke(); }
            for (let y = 0; y < h; y += 12) { ctx.beginPath(); ctx.moveTo(0, y + 0.5); ctx.lineTo(w, y + 0.5); ctx.stroke(); }
        }
    }

    Item {
        anchors.fill: parent
        clip: true
        Canvas {
            id: strip
            width: trace.width + trace.period + 4
            height: trace.height
            // where the beat is: the window slides along it and wraps every period
            property real phase: 0
            x: -Math.round(phase % trace.period)
            readonly property string look: [width, height, trace.period, trace.spike, trace.color].join("|")
            onLookChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                const w = width, h = height, mid = h * 0.66, beat = trace.period, k = trace.spike;
                ctx.reset();
                ctx.strokeStyle = String(trace.color);
                ctx.lineWidth = 2;
                ctx.beginPath();
                for (let x = 0; x <= w; x += 2) {
                    const t = (x % beat + beat) % beat;
                    let y = mid;
                    if (t > 8 && t < 14) y = mid - 4;
                    else if (t >= 18 && t < 21) y = mid + 6;
                    else if (t >= 21 && t < 25) y = mid - 34 * k;
                    else if (t >= 25 && t < 28) y = mid + 10;
                    else if (t >= 36 && t < 44) y = mid - 6;
                    if (x === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
                }
                ctx.stroke();
            }
            FrameAnimation {
                running: trace.running && trace.visible
                onTriggered: strip.phase = (strip.phase + frameTime * trace.speed) % 1e6
            }
        }
    }
}
