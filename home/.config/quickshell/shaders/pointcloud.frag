#version 440
// Replika's point cloud under live weather (Backdrop.qml, Survey.qml). masks: red = ground that holds snow,
// green = far crests; elev: the nearest terrain's height (the sheet's min..max as 0..1) in red, where spindrift can reach
// in green. The snow lies where the masks' red is
// above snowLine (same 0..1 scale, fading in over snowBand; tools/snowline.py's measured line). fresh 0..1, cloud 0..1 (overcast flattens the light), haze 0..1 toward
// `horizon`, wind km/h (+ right) for spindrift, snowAmt and rainAmt falling through the render's camera, t in seconds.
// showery 0 steady .. 1 showers (the rain comes in drifting bands); wet 0..1 darkens the bare rock and glints it.
// Rebuild: qsb --qt6 -o pointcloud.frag.qsb pointcloud.frag  (nix-shell -p qt6.qtshadertools)
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;
    float horizon;
    float t;
    float wind;
    float haze;
    float fresh;
    float maskOn;
    float snowAmt;
    float cloud;
    float rainAmt;
    float snowLine;
    float snowBand;
    float elevOn;
    float showery;
    float wet;
};
layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D masks;
layout(binding = 3) uniform sampler2D elev;

// 0 bare .. 1 above the snowline, at a point on the picture
float snowbound(vec2 at) {
    return elevOn > 0.5 ? clamp((texture(elev, at).r - snowLine) / snowBand + 0.5, 0.0, 1.0) : 0.0;
}

float hash(vec2 p) {
    // Dave Hoskins' hash: no sin(), so it holds up for the large cell numbers falling snow and long uptimes reach
    // (the sin() hash collapses into flat diagonal bands there on GPUs with a short sin range)
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}
float noise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// snowfall through the render's camera (tools/pointcloud.py: X across, Y up at depth dk shows at
// x = W/2 + X * kx / dk, y = horizon - Y * f / dk), layered near to far; `ground` = terrain depth here
float snowfall(vec2 px, float ground) {
    float kx = size.y * 0.967, f = size.y * 0.62;
    float hy = horizon * size.y;
    float drift = clamp(wind / 30.0, -2.5, 2.5);
    float s = 0.0;
    for (int i = 0; i < 14; i++) {
        float fi = float(i);
        float dk = 0.4 * pow(7.5, fi / 13.0);
        if (dk >= ground)
            break;
        // this pixel's spot on the layer, in the world, the layer falling and drifting past it
        vec2 w = vec2((px.x - size.x * 0.5) * dk / kx, (hy - px.y) * dk / f);
        w += vec2(-drift * 0.05 * t, 0.05 * t);
        const float cw = 0.035;
        vec2 id = floor(w / cw) + fi * 31.0;
        // a flake in some cells, fewer per cell far out, where the cells are many on screen
        if (hash(id) > snowAmt * 0.5 * min(1.0, (0.6 / dk) * (0.6 / dk)))
            continue;
        vec2 at = (floor(w / cw) + 0.15 + 0.7 * vec2(hash(id + 3.1), hash(id + 7.7))) * cw;
        // a little sway of its own
        at.x += sin(t * 0.8 + hash(id + 1.9) * 6.283) * 0.006;
        vec2 dpx = (w - at) * vec2(kx, f) / dk;
        // its size on screen: 0.0012 across in the world; the nearest softened, out of focus
        float r = max(0.6, 0.0012 * f / dk);
        float soft = 0.6 + (dk < 0.7 ? 1.2 : 0.0);
        float a = 1.0 - smoothstep(r - soft * 0.5, r + soft * 0.5, length(dpx));
        // fainter out toward the horizon, as the terrain's returns are
        float near = clamp(1.0 - (dk - 0.4) / 2.6, 0.0, 1.0);
        s = max(s, a * (0.35 + 0.55 * near) * (dk < 0.7 ? 0.7 : 1.0));
    }
    return s;
}

// rain through the same camera and layers as the snow. Each drop is a streak (its motion blur): as wide as the drop at
// its depth, the nearest out of focus, brightest at the leading end and thinning to the tail, every column falling at
// its own speed. Bigger drops fall faster: 3 m/s in a drizzle to 9 m/s in a downpour (rainAmt), their streaks longer
// with it; the wind leans them by its speed over theirs, at most 30 degrees, none under 2 m/s. Showers come in bands
// drifting across the range
float rainfall(vec2 px, float ground) {
    float kx = size.y * 0.967, f = size.y * 0.62;
    float hy = horizon * size.y;
    float fallMs = 3.0 + 6.0 * rainAmt;
    float windMs = wind / 3.6;
    float slant = abs(windMs) < 2.0 ? 0.0 : clamp(windMs / fallMs, -0.577, 0.577);
    float band = noise(vec2(px.x / 520.0 - t * 0.05, t * 0.03));
    float here = mix(1.0, clamp(0.2 + 1.6 * band, 0.0, 1.6), 0.25 + 0.75 * showery);
    float s = 0.0;
    for (int i = 0; i < 14; i++) {
        float fi = float(i);
        float dk = 0.4 * pow(7.5, fi / 13.0);
        if (dk >= ground)
            break;
        vec2 w = vec2((px.x - size.x * 0.5) * dk / kx, (hy - px.y) * dk / f);
        // u is constant along a drop's slanted path, v runs along it
        float u = w.x + slant * w.y;
        const float cwx = 0.03, cwy = 0.32;
        float col = floor(u / cwx);
        float rc = hash(vec2(col, fi * 17.0));
        float v = w.y + 0.15 * fallMs * (0.8 + 0.4 * rc) * t + rc * 5.0;
        vec2 cell = vec2(col, floor(v / cwy));
        vec2 id = cell + fi * 17.0;
        if (hash(id) > rainAmt * 0.55 * here * min(1.0, (0.6 / dk) * (0.6 / dk)))
            continue;
        float across = (u - (col + 0.2 + 0.6 * hash(id + 3.1)) * cwx) * kx / dk;
        float along = (v - (cell.y + 0.3 + 0.4 * hash(id + 5.3)) * cwy) * f / dk;
        // 0.035 to 0.08 long in the world as they speed up, 0.0011 across; the nearest softened like the near flakes
        float len = max(5.0, (0.01 + 0.0078 * fallMs) * f / dk * (0.8 + 0.4 * hash(id + 8.9)));
        float r = max(0.7, 0.0011 * f / dk);
        float soft = 0.7 + (dk < 0.7 ? 1.4 : 0.0);
        float a = 1.0 - smoothstep(r - soft * 0.5, r + soft * 0.5, abs(across));
        // -0.5 the leading (lower) end .. 0.5 the tail
        float k = along / len;
        a *= smoothstep(-0.5, -0.42, k) * (1.0 - smoothstep(0.3, 0.5, k)) * mix(1.0, 0.4, clamp(k + 0.5, 0.0, 1.0));
        float near = clamp(1.0 - (dk - 0.4) / 2.6, 0.0, 1.0);
        s = max(s, a * (0.4 + 0.6 * near) * (dk < 0.7 ? 0.65 : 1.0));
    }
    return s;
}

// drops landing on the terrain: brief flat rings on the ground, sized by its depth (`depth` masks.b, 0 near .. 1 far),
// as many as the rain and its bands bring
float splashes(vec2 px, float depth) {
    if (depth > 0.97)
        return 0.0;
    float band = noise(vec2(px.x / 520.0 - t * 0.05, t * 0.03));
    float here = rainAmt * mix(1.0, clamp(0.2 + 1.6 * band, 0.0, 1.6), 0.25 + 0.75 * showery);
    // a ring's reach on screen, 8 px close up to 2 px far out; one spot per cell
    float reach = mix(8.0, 2.0, sqrt(depth));
    float cs = reach * 5.0;
    vec2 cell = floor(px / cs);
    float s = 0.0;
    for (int dy = -1; dy <= 0; dy++)
        for (int dx = -1; dx <= 0; dx++) {
            vec2 c = cell + vec2(float(dx), float(dy));
            if (hash(c + 41.0) > here * 0.7)
                continue;
            vec2 at = (c + 0.3 + 0.7 * vec2(hash(c + 3.7), hash(c + 9.1))) * cs;
            // each spot hit now and then, the ring opening and fading over a fifth of a second
            float cycle = 0.6 + 1.4 * hash(c + 5.5);
            float ph = mod(t + hash(c + 13.3) * cycle, cycle) / 0.2;
            if (ph > 1.0)
                continue;
            vec2 q = px - at;
            float d = length(vec2(q.x, q.y * 2.5));
            float r = reach * (0.3 + 0.7 * ph);
            s = max(s, (1.0 - ph) * (1.0 - smoothstep(0.0, 0.8, abs(d - r))));
        }
    return s;
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 px = uv * size;
    const vec3 black = vec3(21.0) / 255.0;   // Replika's charcoal (tools/pointcloud.py BASE, after its scanlines)
    vec4 col = texture(source, uv);
    vec3 c = col.rgb;

    // the snow cover where it lies today, as fresh as the last days made it
    vec4 m = maskOn > 0.5 ? texture(masks, uv) : vec4(0.0);
    float above = snowbound(uv);
    float snow = m.r * above;
    // bare ground below the line falls back, so the snow reads against it: 30% close up (the dense near returns
    // otherwise read as a grey snowfield), 60% on the far ranges
    float bare = mix(0.3, 0.6, smoothstep(0.0, 0.4, m.b));
    float rock = elevOn > 0.5 ? bare + (1.0 - bare) * above : 1.0;
    c = black + max(c - black, 0.0) * rock * (1.0 + 1.3 * snow) * (1.0 + (fresh - 0.5) * 0.9 * snow);

    // wet rock: the bare ground darkens and its brightest returns glint, more close up, flickering a little as the
    // water runs
    if (wet > 0.0 && maskOn > 0.5) {
        float bareHere = (1.0 - snow) * (1.0 - smoothstep(0.85, 0.97, m.b));
        float lum = dot(c - black, vec3(0.333));
        float glint = smoothstep(0.18, 0.4, lum) * (1.0 - m.b) * (0.6 + 0.4 * noise(px * 0.15 + vec2(0.0, t * 0.8)));
        c = black + max(c - black, 0.0) * (1.0 - 0.22 * wet * bareHere) + vec3(0.12) * glint * wet * bareHere;
    }

    // overcast: the light flattens, the snow loses its glare, the dark lifts a little toward grey
    if (cloud > 0.0) {
        c = black + max(c - black, 0.0) * (1.0 - cloud * 0.32);
        c = mix(c, vec3(0.105), cloud * 0.12);
    }

    // whiteout: the far ranges washed into a pale grey, and the air a little with them
    if (haze > 0.0) {
        float far = clamp(1.0 - (uv.y - horizon) / max(0.01, 1.0 - horizon), 0.0, 1.0);
        c = mix(c, vec3(0.2), haze * pow(far, 1.6) * 0.75);
        c = mix(c, vec3(0.13), haze * 0.3);
    }

    // spindrift: snow stripped off the far crests, streaming downwind and sinking down the lee side, from 20 km/h,
    // full by 60
    float gust = smoothstep(20.0, 60.0, abs(wind)) * maskOn;
    if (gust > 0.0) {
        float sx = wind > 0.0 ? 1.0 : -1.0;
        float plume = 0.0;
        // only where a crest is within reach (elev's green, baked by tools/pointcloud.py's spindrift_reach): elsewhere
        // all seven looks find nothing and the plume stays 0, so skipping them changes no pixel. Without elev,
        // snowbound() is 0 and so is the plume
        if (elevOn > 0.5 && texture(elev, uv).g > 0.0)
            for (int i = 1; i <= 7; i++) {
                float fi = float(i);
                vec2 at = uv + vec2(-sx * fi * 9.0, -fi * 3.0) / size;
                plume += texture(masks, at).g * snowbound(at) * (1.0 - fi / 8.0);
            }
        // gusting: the plume thickening and thinning as it goes
        float flow = noise(vec2(px.x * 0.012 - sx * t * 0.9, px.y * 0.04 - t * 0.2));
        // grains carried along it
        vec2 g = floor((px - vec2(sx * t * 70.0, t * 22.0)) / 2.0);
        float grain = step(hash(g + 31.7), plume * 0.22 * gust * (0.4 + flow));
        c += vec3(0.3) * grain + vec3(0.02) * plume * gust * flow;
    }

    // snowfall, in front of whatever terrain is nearer than it
    if (snowAmt > 0.01) {
        float ground = maskOn > 0.5 ? 0.3 + m.b * 4.8 : 5.1;
        c = mix(c, vec3(200.0, 198.0, 192.0) / 255.0, snowfall(px, ground) * 0.75);
    }
    // rain, the same way, and its splashes where it meets the ground
    if (rainAmt > 0.01) {
        float ground = maskOn > 0.5 ? 0.3 + m.b * 4.8 : 5.1;
        float drops = rainfall(px, ground);
        if (maskOn > 0.5)
            drops = max(drops, splashes(px, m.b) * (0.7 + 0.3 * (1.0 - m.b)));
        c = mix(c, vec3(172.0, 178.0, 184.0) / 255.0, drops * 0.8);
    }

    fragColor = vec4(c, 1.0) * col.a * qt_Opacity;
}
