#version 440
// the city's datamosh (Backdrop.qml, while Radio.rebel): the city drawing pixel-stretched into vertical streaks, like a
// stuck video decoder: each 2 px column is cut into segments of random height, and a segment that breaks repeats the
// row where it starts straight down, some shifted sideways, some tinted or darkened. How much breaks follows a slow
// field across the screen, so there are calm drips on one side and a grain of short, torn blocks on the other.
// `pulse` is 0 (clean) .. 1 (worst); `step` changes with each burst so the damage moves. Premultiplied alpha.
// Rebuild: qsb --qt6 -o mosh.frag.qsb mosh.frag  (nix shell nixpkgs#qt6.qtshadertools)
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;      // the screen in px
    float pulse;
    float step;
    vec4 colorA;    // the streaks' two tints
    vec4 colorB;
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
    if (pulse <= 0.002) {
        fragColor = texture(source, uv) * qt_Opacity;
        return;
    }
    vec2 px = uv * size;
    float col = floor(px.x / 2.0);
    float s0 = step * 1.7;

    // how much breaks here: a field that drifts across the screen and moves with each burst
    float field = vnoise(vec2(col * 0.012, s0 * 0.5)) * 0.65 + vnoise(vec2(col * 0.05, s0)) * 0.35;
    // streaks scale with the surface: the city's full height, a bar's few dozen px; a bar breaks less so it stays readable
    float hs = clamp(size.y / 540.0, 0.1, 1.0);
    float amount = clamp((field * 2.0 - 0.2) * pulse * 1.5, 0.0, 1.0) * (0.4 + 0.6 * smoothstep(0.1, 1.0, hs));

    // segments: long ones where the field is calm, short and grainy where it is wild
    float calm = 1.0 - smoothstep(0.35, 0.8, field);
    float segH = max(2.0, mix(8.0, 520.0, calm * (0.2 + 0.8 * hash(col, 3.0 + s0))) * hs);
    float off = hash(col, 9.0) * segH;
    float seg = floor((px.y + off) / segH);
    float segTop = seg * segH - off;
    float roll = hash(col + seg * 7.13, 5.0 + s0);
    bool broken = roll < amount;

    vec2 p = px;
    if (broken) {
        p.y = max(0.0, segTop) + (hash(col, seg) - 0.5) * 3.0;
        // some of them slip a few columns sideways
        if (hash(col + seg, 21.0 + s0) < 0.35)
            p.x += (hash(seg, col + s0) - 0.5) * 14.0;
    }
    vec4 c = texture(source, clamp(p / size, vec2(0.001), vec2(0.999)));

    if (broken) {
        float k = hash(col + seg * 3.7, 11.0 + s0);
        // dark gaps, or tinted drips over what the row had
        if (k < 0.12) {
            c.rgb *= 0.25;
        } else {
            vec3 tintc = mix(colorB.rgb, colorA.rgb, hash(seg, col + 2.0));
            // a drip's body, lit toward its head
            float a = (0.30 + 0.60 * hash(col, seg + 4.0)) * min(1.0, amount * 1.4);
            float shade = 0.55 + 0.45 * smoothstep(0.0, 1.0, (px.y - segTop) / segH);
            c = c * 1.3 + (1.0 - c.a) * vec4(tintc * shade * a, a);
        }
    }
    fragColor = c * qt_Opacity;
}
