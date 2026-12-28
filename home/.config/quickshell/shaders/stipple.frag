#version 440
// The bare chassis behind windows (Backdrop.qml): a 4x4 Bayer stipple of `color` at `cover` (0..1), in whole
// device pixels (gl_FragCoord), so the dots land on the screen's grid at any scale. `dot`: device pixels per dot.
// Rebuild: qsb --qt6 -o stipple.frag.qsb stipple.frag  (nix-shell -p qt6.qtshadertools)
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 color;
    float cover;
    float dot;
};

float bayer(vec2 p) {
    int x = int(mod(p.x, 4.0)), y = int(mod(p.y, 4.0));
    int m[16] = int[16](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
    return (float(m[y * 4 + x]) + 0.5) / 16.0;
}

void main() {
    vec2 cell = floor(gl_FragCoord.xy / max(1.0, dot));
    if (bayer(cell) >= cover)
        discard;
    fragColor = color * qt_Opacity;
}
