#version 440
// THE SPRAWL's rain (Backdrop.qml): straight down, one size of drop everywhere, as an isometric view has no depth.
// Every length comes in screen px already scaled to the city drawing's metres (Sprawl.qml, Backdrop.qml):
// gap between drop columns, len of a streak, speed in px/s; density 0..1 the share of drops falling, color its ink
// (alpha = the brightest streak).
// Rebuild: qsb --qt6 -o cityrain.frag.qsb cityrain.frag  (nix shell nixpkgs#qt6.qtshadertools)
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    vec2 size;
    vec4 color;
    float gap;
    float len;
    float speed;
    float density;
};

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    float col = floor(p.x / gap);
    // the column's line: somewhere in its cell, a pixel wide, edges softened
    float cx = col * gap + 0.5 + floor(hash(vec2(col, 3.0)) * (gap - 1.0));
    float across = clamp(1.0 - abs(p.x - cx), 0.0, 1.0);
    if (across <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }
    // drops one period apart along the column, each column a touch faster or slower
    float period = len * 3.5;
    float v = p.y - time * speed * (0.92 + 0.16 * hash(vec2(col, 7.0))) + hash(vec2(col, 1.0)) * period;
    float cell = floor(v / period);
    float r = hash(vec2(col, cell));
    if (r > density) {
        fragColor = vec4(0.0);
        return;
    }
    float start = hash(vec2(cell, col + 5.0)) * (period - len);
    float f = v - cell * period - start;
    if (f < 0.0 || f > len) {
        fragColor = vec4(0.0);
        return;
    }
    // faint tail at the top, the drop itself the last 2 px at the bottom, full strength
    float along = f / len;
    float body = max(pow(along, 1.5), step(len - 2.0, f));
    float a = color.a * across * body * (0.7 + 0.3 * hash(vec2(col + 9.0, cell)));
    fragColor = vec4(color.rgb * a, a) * qt_Opacity;
}
