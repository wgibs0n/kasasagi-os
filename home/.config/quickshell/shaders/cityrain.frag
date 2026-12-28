#version 440
// THE SPRAWL's rain and snow (Backdrop.qml): straight down, one size of drop everywhere (an isometric view has no
// depth). Each drop falls `fall` px onto a spot the land map says is open to the sky (a roof or the ground; walls
// catch nothing) and splashes there in a flat iso ring, or, as snow, settles and fades. Rain thins and thickens in
// passing bands (`showery` 0 steady .. 1 showers, patchier). While `wet`, the streets shimmer.
// Lengths in screen px, already scaled to the city drawing's metres (Backdrop.qml): gap between drop columns, len of
// a streak, fall of a drop's visible path; speed px/s; density 0..1 the share of drops falling; splash s; snow 0/1.
// land: r = roof, g = street, b = ground, black = a wall.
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
    float fall;
    float speed;
    float density;
    float splash;
    float snow;
    float showery;
    float wet;
    float scale;
};
layout(binding = 1) uniform sampler2D land;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
vec4 landAt(vec2 p) {
    return texture(land, clamp(p / size, vec2(0.0), vec2(1.0)));
}

void main() {
    vec2 p = qt_TexCoord0 * size;
    float a = 0.0;

    // wet streets: a slow shimmer along them
    if (wet > 0.0) {
        vec4 l = landAt(p);
        if (l.g > 0.5)
            a += wet * 0.12 * (0.4 + 0.6 * noise(p * 0.08 + vec2(time * 0.6, -time * 0.3)));
    }

    // drops land in cells `cell` px apart along their column; the ones landing just below this pixel can cover it
    float cell = fall / 6.0;
    float life = fall / speed;
    float col0 = floor(p.x / gap);
    for (int dc = -1; dc <= 1; dc++) {
        float col = col0 + float(dc);
        float cx = col * gap + 0.5 + floor(hash(vec2(col, 3.0)) * (gap - 1.0));
        float dx = p.x - cx;
        if (abs(dx) > 1.0 + 4.0 * scale)
            continue;
        float first = floor(p.y / cell) - 1.0;
        for (int k = 0; k < 9; k++) {
            float c = first + float(k);
            float L = c * cell + floor(hash(vec2(col, c)) * cell);
            if (L < p.y - 3.0 * scale || L > p.y + fall)
                continue;
            // each drop's own rhythm: falling, landing, then a short rest before the next
            float cycle = life * (1.05 + 0.5 * hash(vec2(col + 4.0, c))) + splash;
            float t = mod(time + hash(vec2(c + 2.0, col)) * cycle, cycle);
            bool falling = t < life;
            if (!falling && t >= life + splash)
                continue;
            // a neighbouring column only reaches here with a splash or a flake
            if (dc != 0 && falling && snow < 0.5)
                continue;
            float head = L - fall + t * speed;
            if (falling && snow < 0.5 && (p.y < head - len || p.y > head || p.y > L))
                continue;
            // the weather comes in bands drifting across the city
            float band = noise(vec2(cx / 420.0 - time * 0.05, time * 0.03));
            float here = density * mix(1.0, clamp(0.2 + 1.6 * band, 0.0, 1.6), 0.35 + 0.65 * showery);
            if (hash(vec2(c, col + 17.0)) > here)
                continue;
            vec4 l = landAt(vec2(cx, L));
            if (l.r + l.b < 0.5)
                continue;
            float bright = 0.7 + 0.3 * hash(vec2(col + 9.0, c));
            if (falling) {
                // in from nothing over its first steps
                float fade = smoothstep(0.0, 0.3, t / life);
                if (snow > 0.5) {
                    float d = length(vec2(dx, p.y - head));
                    a = max(a, bright * fade * (1.0 - smoothstep(0.6 * scale, 1.4 * scale, d)));
                } else {
                    float f = p.y - (head - len);
                    float along = f / len;
                    float across = clamp(1.0 - abs(dx), 0.0, 1.0);
                    float body = max(along, step(len - 2.0, f));
                    a = max(a, bright * fade * across * body);
                }
            } else {
                float s = (t - life) / splash;
                vec2 q = vec2(dx, p.y - L);
                if (snow > 0.5) {
                    // settles, then melts away
                    float d = length(q);
                    a = max(a, bright * 0.8 * (1.0 - s) * (1.0 - smoothstep(0.6 * scale, 1.4 * scale, d)));
                } else {
                    // a ring flat on the surface (iso: twice as wide as deep), opening as it fades
                    float r = (1.0 + 3.0 * s) * scale;
                    float d = length(vec2(q.x, q.y * 2.0));
                    float ring = 1.0 - smoothstep(0.0, 0.9, abs(d - r));
                    a = max(a, bright * 0.8 * (1.0 - s) * ring);
                }
            }
        }
    }
    a *= color.a;
    fragColor = vec4(color.rgb * a, a) * qt_Opacity;
}
