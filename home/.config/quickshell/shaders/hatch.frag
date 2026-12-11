#version 440
// HatchShadow.qml's hatch: the cyberspace.online shadow, a 5 x 5 device-pixel tile (a checkerboard of 2.5 px checks as
// a browser draws it, its half-covered rows and columns soft), measured off his 1:1 reference screenshot as how much
// of `color` over `ground` each pixel takes. Counted in the window's real pixels (gl_FragCoord): no scale factor to
// get wrong, so it is the same on every monitor and the two strips line up. OpenGL counts y up from the bottom; the
// sign of dFdy on the texture coordinate tells, and the count is turned top-down.
// Rebuild: qsb --qt6 -o hatch.frag.qsb hatch.frag  (nix-shell -p qt6.qtshadertools)
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 color;
    vec4 ground;
};

const float tile[25] = float[25](
    0.52, 0.99, 0.80, 0.33, 0.01,
    0.52, 0.26, 0.20, 0.46, 0.78,
    0.52, 0.01, 0.01, 0.48, 0.99,
    0.43, 0.01, 0.01, 0.51, 0.93,
    0.49, 0.63, 0.63, 0.52, 0.24);

void main() {
    float y = dFdy(qt_TexCoord0.y) >= 0.0 ? gl_FragCoord.y : -gl_FragCoord.y;
    ivec2 p = ivec2(mod(floor(vec2(gl_FragCoord.x, y)), 5.0));
    fragColor = mix(ground, color, tile[p.y * 5 + p.x]) * qt_Opacity;
}
