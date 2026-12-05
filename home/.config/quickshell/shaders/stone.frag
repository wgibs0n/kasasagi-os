#version 440
// THE CRYPT station weather (Backdrop.qml): a dungeon wall in one-colour line work (outlines, stipple,
// cracks), static. Kept off the bar like the others. size (px), color (alpha = strength).
// Rebuild: qsb --qt6 -o stone.frag.qsb stone.frag  (nix-shell -p qt6.qtshadertools)
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    vec2 size;
    vec4 color;
    vec4 color2;
    float slant;
    float scale;
    float heavy;
    float band;     // the bar's height in px: the wall at half strength there, fading back in under it
    vec4 r0; vec4 r1; vec4 r2; vec4 r3; vec4 r4; vec4 r5;   // the bar's islands (x, y, w, h): a clear space round each
};

// px from a rectangle's edge (negative inside); far away for an unused one
float boxDist(vec2 p, vec4 r) {
    if (r.z <= 0.0)
        return 1e5;
    vec2 d = abs(p - (r.xy + r.zw * 0.5)) - r.zw * 0.5;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

float hash(vec2 c) {
    return fract(sin(dot(c, vec2(127.1, 311.7))) * 43758.5453);
}

void main() {
    // the art's pixel: 2 screen pixels
    const float P = 2.0;
    vec2 g = floor(qt_TexCoord0 * size / P);
    // courses 16 pixels tall; stones about 36 long, their joints shifted, the courses staggered
    const float rowH = 16.0, avg = 36.0;
    float row = floor(g.y / rowH);
    float y = g.y - row * rowH;
    float x = g.x + floor(hash(vec2(row, 3.0)) * avg);
    float k = floor(x / avg);
    float start = k * avg + floor((hash(vec2(k, row)) - 0.5) * 12.0);
    if (x < start) {
        k -= 1.0;
        start = k * avg + floor((hash(vec2(k, row)) - 0.5) * 12.0);
    }
    float end = (k + 1.0) * avg + floor((hash(vec2(k + 1.0, row)) - 0.5) * 12.0);
    if (x >= end) {
        k += 1.0;
        start = end;
        end = (k + 1.0) * avg + floor((hash(vec2(k + 1.0, row)) - 0.5) * 12.0);
    }
    float lx = x - start, w = end - start;
    float s = hash(vec2(k, row * 1.7 + 9.0));          // this stone's own dice

    float ink = 0.0;
    // the outline: one pixel on top and left, two on the bottom and right (the shadow side)
    if (y < 1.0 || lx < 1.0)
        ink = 0.7;
    if (y >= rowH - 2.0 || lx >= w - 2.0)
        ink = 1.0;
    // a chipped corner: a small step cut into the top right, its edge drawn
    if (s > 0.78 && lx >= w - 5.0 && y < 4.0) {
        float cx = lx - (w - 5.0), cy = y;
        ink = (cx + cy >= 4.0 && cx + cy < 5.0) ? 1.0 : (cx + cy < 4.0 ? 0.0 : ink);
    }
    // stipple: dots inside, thickening toward the bottom-right corner
    if (ink == 0.0 && lx > 1.0 && y > 1.0) {
        float toward = clamp((lx / w) * 0.5 + (y / rowH) * 0.6 - 0.35, 0.0, 1.0);
        if (hash(g * 1.31 + k) > 1.0 - toward * 0.32)
            ink = 0.55;
    }
    // a crack: a jagged line from the top edge down through some stones
    if (s < 0.3) {
        float c0 = 4.0 + floor(hash(vec2(k, row + 2.0)) * (w - 10.0));
        float cx = c0 + floor(y * 0.5) + (mod(y, 3.0) < 1.0 ? 1.0 : 0.0);
        if (y < rowH * 0.7 && abs(lx - cx) < 0.5)
            ink = 0.9;
    }
    // kept off the bar: half strength in its strip (back to full just under it), and nearly gone in a soft space
    // round each island
    vec2 px = qt_TexCoord0 * size;
    float keep = 1.0;
    if (band > 0.0) {
        keep = mix(0.5, 1.0, smoothstep(band, band + 14.0, px.y));
        float d = min(min(min(boxDist(px, r0), boxDist(px, r1)), min(boxDist(px, r2), boxDist(px, r3))),
                      min(boxDist(px, r4), boxDist(px, r5)));
        keep *= mix(0.06, 1.0, smoothstep(2.0, 20.0, d));
    }
    float a = ink * color.a * keep;
    fragColor = vec4(color.rgb * a, a) * qt_Opacity;
}
