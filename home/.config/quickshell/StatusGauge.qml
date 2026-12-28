import QtQuick

// A level on the status line, five cells wide and a row tall: a bar three fifths of the row high, filled to `value`
// (0..1) a pixel at a time in `ink`, the rest a dotted track in the line grey.
Canvas {
    id: gauge
    property real value: 0
    property color ink: Theme.accent
    readonly property real shown: Math.max(0, Math.min(1, isNaN(value) ? 0 : value))
    implicitWidth: 5 * Theme.cell
    implicitHeight: Theme.row
    renderStrategy: Canvas.Cooperative
    onShownChanged: requestPaint()
    onInkChanged: requestPaint()
    onPaint: {
        const g = getContext("2d");
        g.reset();
        const mid = Math.floor(height / 2), reach = Math.floor(height * 0.3);
        // the filled part, in eighths of a cell
        const fill = Math.floor(gauge.shown * 5 * 8 + 0.5) / 8 * Theme.cell;
        const track = String(Theme.border);
        for (let y = 0; y < height; y++) {
            if (Math.abs(y + 0.5 - mid) > reach)
                continue;
            g.fillStyle = String(gauge.ink);
            g.fillRect(0, y, Math.min(width, Math.floor(fill)), 1);
            // the track: every other 2 px square of every other column of them full, the rest faint
            for (let x = Math.floor(fill); x < width; x++) {
                const qx = Math.floor((x + 0.5) / 2), qy = Math.floor((y + 0.5) / 2);
                g.globalAlpha = (qx + qy) % 2 === 0 && qx % 2 === 0 ? 1 : 0.35;
                g.fillStyle = track;
                g.fillRect(x, y, 1, 1);
            }
            g.globalAlpha = 1;
        }
    }
}
