#version 440
// LED dot-matrix type (LedText.qml): one character of the baked font atlas (textures/led-atlas.png, monoMMM_5 at
// 9 px on its own pixel grid, tools/led-atlas.py), every atlas pixel a round lamp. Lit lamps in `color`, the rest
// in `ghost` (transparent for none). `glyph`: the character's cell in the atlas; `cell`: a cell in atlas pixels;
// `count`: cells in the atlas; `size`: this item in screen pixels; `lamp`: a lamp's diameter as a share of its pitch.
// Rebuild: qsb --qt6 -o led.frag.qsb led.frag  (nix-shell -p qt6.qtshadertools)
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 color;
    vec4 ghost;
    vec2 cell;
    vec2 size;
    float glyph;
    float count;
    float lamp;
};
layout(binding = 1) uniform sampler2D atlas;

void main() {
    vec2 p = qt_TexCoord0 * cell;
    vec2 at = floor(p);
    vec2 uv = vec2((glyph * cell.x + at.x + 0.5) / (count * cell.x), (at.y + 0.5) / cell.y);
    float on = texture(atlas, uv).a;
    // the lamp: a disc in its square, the edge softened over one screen pixel
    float pitch = min(size.x / cell.x, size.y / cell.y);
    float r = 0.5 * lamp * pitch;
    float d = length((fract(p) - 0.5) * pitch);
    float disc = 1.0 - smoothstep(r - 0.75, r + 0.75, d);
    vec4 c = on > 0.5 ? color : ghost;
    fragColor = c * disc * qt_Opacity;
}
