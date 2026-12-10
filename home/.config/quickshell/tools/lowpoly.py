#!/usr/bin/env python3
"""Renders covert's wallpaper (wallpapers/deus_ex.png): a low-poly field of dark facets, most near black, a few catching
a warm gold light from the upper right, the odd one steel grey. Random points are triangulated (Delaunay), each point
gets a height, and every facet is flat-shaded from its normal, so the picture is sharp at any size. Drawn at twice the
size and scaled down, for clean edges. Needs numpy, scipy and Pillow.

    python3 tools/lowpoly.py [OUT.png] [--size 3840x2160] [--seed N] [--density N]
"""
import argparse

import numpy as np
from PIL import Image, ImageDraw
from scipy.spatial import Delaunay

# the palette, measured off the old 2560 x 1440 JPEG: void, umber, bronze, gold
VOID = np.array([5, 4, 3], float)
UMBER = np.array([30, 24, 18], float)
BRONZE = np.array([105, 82, 58], float)
GOLD = np.array([245, 205, 140], float)
STEEL = np.array([66, 72, 76], float)
GREY = np.array([42, 41, 40], float)


def points(w, h, n, rng):
    """About n points, jittered on a grid so the facets stay even in size, plus a ring past the edges so no facet
    shows its open side."""
    cols = int(round(np.sqrt(n * w / h)))
    rows = int(round(n / cols))
    sx, sy = w / cols, h / rows
    gx, gy = np.meshgrid(np.arange(-1, cols + 2), np.arange(-1, rows + 2))
    p = np.stack([gx.ravel() * sx, gy.ravel() * sy], 1).astype(float)
    p += rng.uniform(-0.48, 0.48, p.shape) * [sx, sy]
    return p


def shade(tri, pts, z, rng):
    light = np.array([0.55, -0.45, 0.70])          # from the upper right, screen y runs down
    light /= np.linalg.norm(light)
    out = []
    for t in tri:
        a, b, c = (np.array([*pts[i], z[i]]) for i in t)
        n = np.cross(b - a, c - a)
        n /= np.linalg.norm(n)
        if n[2] < 0:
            n = -n
        lam = max(0.0, float(n @ light))
        # most facets fall into the dark; only the steepest toward the light glow
        k = lam ** 9
        if k < 0.35:
            col = VOID + (UMBER - VOID) * (k / 0.35)
        elif k < 0.8:
            col = UMBER + (BRONZE - UMBER) * ((k - 0.35) / 0.45)
        else:
            col = BRONZE + (GOLD - BRONZE) * min(1.0, (k - 0.8) / 0.2)
        r = rng.random()
        if r < 0.02:                                 # a cold glint: steel instead of gold
            col = VOID + (STEEL - VOID) * min(1.0, k * 1.4)
        elif r < 0.22:                               # a neutral facet, no warmth
            col = VOID + (GREY - VOID) * min(1.0, k * 1.3 + 0.1)
        col = col * rng.uniform(0.85, 1.1)
        out.append(tuple(int(v) for v in np.clip(col, 0, 255)))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out", nargs="?", default="wallpapers/deus_ex.png")
    ap.add_argument("--size", default="3840x2160")
    ap.add_argument("--seed", type=int, default=2052)
    ap.add_argument("--density", type=int, default=190, help="about how many points across the picture")
    a = ap.parse_args()
    w, h = map(int, a.size.lower().split("x"))
    rng = np.random.default_rng(a.seed)
    ss = 2
    W, H = w * ss, h * ss
    pts = points(W, H, a.density, rng)
    z = rng.uniform(0, 1, len(pts)) * (W / np.sqrt(a.density)) * 0.9
    tri = Delaunay(pts).simplices
    cols = shade(tri, pts, z, rng)
    img = Image.new("RGB", (W, H), tuple(int(v) for v in VOID))
    d = ImageDraw.Draw(img)
    for t, c in zip(tri, cols):
        poly = [tuple(pts[i]) for i in t]
        d.polygon(poly, fill=c, outline=c)
    img.resize((w, h), Image.LANCZOS).save(a.out, optimize=True)


if __name__ == "__main__":
    main()
