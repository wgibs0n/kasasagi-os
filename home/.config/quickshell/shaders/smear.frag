#version 440
// The intercept's smear (Backdrop.qml's city and Bar.qml's readouts, while Wintermute.active): a slow, quiet decoder
// fault. The surface is cut into 2 px columns, each split into segments of its own height; where a soft field drifting
// across the screen runs high, a segment stretches down from its top row, so the picture sags into thin vertical drips
// with a faint tint. Each segment's own threshold is fixed, so as the field drifts and `level` rises and falls the
// drips grow, travel and fade instead of flickering. `level` is 0 (clean) .. 1 (most), `time` in seconds; `veil` is
// how solid the drips are over the picture (1 solid, less lets the untouched picture show through them).
// Premultiplied alpha. Rebuild: qsb --qt6 -o smear.frag.qsb smear.frag  (nix shell nixpkgs#qt6.qtshadertools)
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;      // the surface in px
    float level;
    float time;
    vec4 tint;      // the drips' faint colour (alpha 0: none)
    float veil;
};
layout(binding = 1) uniform sampler2D source;

float hash(float a, float b) {
    return fract(sin(a * 12.9898 + b * 78.233) * 43758.5453);
}

// value noise, smooth
float vnoise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash(i.x, i.y), b = hash(i.x + 1.0, i.y);
    float c = hash(i.x, i.y + 1.0), d = hash(i.x + 1.0, i.y + 1.0);
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void main() {
    vec2 uv = qt_TexCoord0;
    if (level <= 0.002) {
        fragColor = texture(source, uv) * qt_Opacity;
        return;
    }
    vec4 orig = texture(source, uv);
    vec2 px = uv * size;
    float col = floor(px.x / 2.0);

    // where it smears: a soft field drifting sideways, slowly; only its high ground breaks
    float field = vnoise(vec2(col * 0.008 + time * 0.03, time * 0.02)) * 0.7 + vnoise(vec2(col * 0.04 - time * 0.05, 3.0)) * 0.3;
    // a bar-sized surface smears less, so its text stays readable
    float hs = clamp(size.y / 540.0, 0.05, 1.0);
    float amount = smoothstep(0.5, 0.9, field) * level * (0.3 + 0.7 * smoothstep(0.05, 1.0, hs));

    // long segments, fixed per column
    float segH = max(3.0, mix(40.0, 420.0, hash(col, 3.0)) * hs);
    float off = hash(col, 9.0) * segH;
    float seg = floor((px.y + off) / segH);
    float segTop = seg * segH - off;
    float w = smoothstep(0.0, 0.25, amount - hash(col + seg * 7.13, 5.0));

    vec2 p = px;
    if (w > 0.0) {
        // stretched down from its top row: the further into the fault, the longer the sag
        float k = mix(1.0, 0.06, w);
        p.y = max(0.0, segTop) + (px.y - max(0.0, segTop)) * k;
        // now and then a column slips a pixel or two
        if (hash(col + seg, 21.0) < 0.2)
            p.x += (hash(seg, col) - 0.5) * 4.0 * w;
    }
    vec4 c = texture(source, clamp(p / size, vec2(0.001), vec2(0.999)));
    // the faint tint, only where there is picture
    c.rgb = mix(c.rgb, tint.rgb * c.a, 0.35 * w * tint.a);
    fragColor = mix(orig, c, veil) * qt_Opacity;
}
