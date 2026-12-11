import QtQuick
import Quickshell

// Renders Replika's grain tiles into textures/ (the panel surface, CarbonBg.qml, and the backdrop, Backdrop.qml):
// 512 px of 1-2 px specks on a transparent ground, one per 40 px, half light, half dark, at random sub-pixel spots.
// Run from the quickshell folder (it quits when done):
//   QT_QPA_PLATFORM=offscreen qs -p tools/grain.qml
// The scanline tile (textures/scan.png: 1x3, top row black at 30%) is fixed and not made here.
FloatingWindow {
    implicitWidth: 64
    implicitHeight: 64

    component Grain: Canvas {
        property real white
        property real black
        property string file
        x: -1024
        width: 512
        height: 512
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            for (let i = 0; i < width * height / 40; i++) {
                const l = Math.random() < 0.5;
                ctx.fillStyle = l ? "rgba(255,255,255," + (Math.random() * white) + ")" : "rgba(0,0,0," + (Math.random() * black) + ")";
                ctx.fillRect(Math.random() * width, Math.random() * height, 1 + (Math.random() < 0.2 ? 1 : 0), 1);
            }
        }
    }
    Grain { id: panel; white: 0.05; black: 0.25; file: "grain-panel.png" }
    Grain { id: backdrop; white: 0.04; black: 0.15; file: "grain-backdrop.png" }

    Timer {
        running: true
        interval: 700
        onTriggered: {
            // run from the quickshell folder
            const dir = Quickshell.env("PWD") + "/textures/";
            panel.grabToImage(a => {
                a.saveToFile(dir + panel.file);
                backdrop.grabToImage(b => {
                    b.saveToFile(dir + backdrop.file);
                    console.log("grain: wrote", dir + panel.file, "and", dir + backdrop.file);
                    Qt.quit();
                });
            });
        }
    }
}
