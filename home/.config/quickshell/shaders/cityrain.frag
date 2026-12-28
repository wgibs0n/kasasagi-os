#version 440
// THE SPRAWL's rain and snow (Backdrop.qml): one size of drop everywhere (an isometric view has no depth), falling
// along the wind: `slope` px across per px down the screen, `vy` the share of its speed that goes down the screen
// (the wind's push toward or away from the viewer), `toward` > 0 when it blows toward the viewer, < 0 away. Each drop
// falls `fall` px down the screen onto a spot the land map says is open to the sky (a roof or the ground) and splashes
// there in a flat iso ring, or, as snow, settles and fades. Blown toward the viewer, a drop comes out from behind the
// building it passed; blown away, the walls facing the viewer catch some, splashing upright. Rain thins and thickens in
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
    float slope;
    float vy;
    float toward;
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

    // drops land in cells `cell` px apart along their column; the ones landing just below this pixel can cover it.
    // Columns run along the wind: `u` is the x where this pixel's slanted line crosses the top of the screen
    float cell = fall / 6.0;
    float vs = speed * vy;
    float life = fall / vs;
    float u = p.x - slope * p.y;
    float col0 = floor(u / gap);
    float slant = sqrt(1.0 + slope * slope);
    for (int dc = -1; dc <= 1; dc++) {
        float col = col0 + float(dc);
        float cu = col * gap + 0.5 + floor(hash(vec2(col, 3.0)) * (gap - 1.0));
        if (abs(u - cu) > gap + 4.0 * scale)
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
            // the weather comes in bands drifting across the city; the gusts with them lean a drop a little more
            float Lx = cu + slope * L;
            float band = noise(vec2(Lx / 420.0 - time * 0.05, time * 0.03));
            float here = density * mix(1.0, clamp(0.2 + 1.6 * band, 0.0, 1.6), 0.35 + 0.65 * showery);
            if (hash(vec2(c, col + 17.0)) > here)
                continue;
            float sl = slope * (1.0 + clamp((band - 0.5) * 0.3, -0.15, 0.15) * min(1.0, gap / (fall * abs(slope) + 0.001)));
            // a snowflake sways as it falls
            float sway = snow > 0.5 ? sin(time * 1.3 + hash(vec2(col, c + 5.0)) * 6.283) * 1.5 * scale : 0.0;
            float dx = p.x - (Lx + sl * (p.y - L) + sway);
            if (abs(dx) > 1.0 + 4.0 * scale)
                continue;
            // where it lands: a roof or the ground, or, blown away from the viewer, now and then a wall facing it
            vec4 l = landAt(vec2(Lx, L));
            bool wall = l.r + l.b < 0.5;
            if (wall && (toward >= 0.0 || hash(vec2(col + 23.0, c)) > -toward * 2.0))
                continue;
            float head = L - fall + t * vs;
            if (falling && snow < 0.5 && (p.y < head - len || p.y > head || p.y > L))
                continue;
            // blown toward the viewer, a drop is hidden until it clears the building it fell behind: look up its path
            // for the last wall or roof between it and where it lands
            if (falling && toward > 0.0 && !wall) {
                float hidden = 0.0;
                for (int s = 1; s <= 3; s++) {
                    float y = L - fall * float(s) / 3.0;
                    vec4 m = landAt(vec2(Lx + sl * (y - L), y));
                    if (p.y < y + fall / 6.0 && (m.r + m.b < 0.5 || (l.b > 0.5 && m.r > 0.5)))
                        hidden = 1.0;
                }
                if (hidden > 0.5)
                    continue;
            }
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
                    float across = clamp(1.0 - abs(dx) / slant, 0.0, 1.0);
                    float body = max(along, step(len - 2.0, f));
                    a = max(a, bright * fade * across * body);
                }
            } else {
                float s = (t - life) / splash;
                vec2 q = vec2(p.x - Lx, p.y - L);
                if (snow > 0.5) {
                    // settles, then melts away
                    float d = length(q);
                    a = max(a, bright * 0.8 * (1.0 - s) * (1.0 - smoothstep(0.6 * scale, 1.4 * scale, d)));
                } else {
                    // a ring flat on the surface (iso: twice as wide as deep), opening as it fades; upright on a wall
                    float r = (1.0 + 3.0 * s) * scale;
                    float d = wall ? length(vec2(q.x * 2.0, q.y)) : length(vec2(q.x, q.y * 2.0));
                    float ring = 1.0 - smoothstep(0.0, 0.9, abs(d - r));
                    a = max(a, bright * 0.8 * (1.0 - s) * ring);
                }
            }
        }
    }
    a *= color.a;
    fragColor = vec4(color.rgb * a, a) * qt_Opacity;
}
