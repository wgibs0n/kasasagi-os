#version 440
// HatchShadow.qml's checkerboard: `check`-px squares in `color` on `ground`, (row + column) even lit, counted from the
// shadow's own origin so the strips line up. `origin`: this strip's top-left inside the shadow, in pixels.
// Rebuild: qsb --qt6 -o hatch.frag.qsb hatch.frag  (nix-shell -p qt6.qtshadertools)
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;      // the strip, in pixels
    vec2 origin;    // the strip's top-left in the shadow, in pixels
    float check;    // a check, in pixels (not "dot": a GLSL built-in, renamed on translation, so never set)
    vec4 color;
    vec4 ground;
};

void main() {
    vec2 cell = floor((origin + qt_TexCoord0 * size) / check);
    fragColor = (mod(cell.x + cell.y, 2.0) < 0.5 ? color : ground) * qt_Opacity;
}
