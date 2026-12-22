#!/usr/bin/env python3
"""The built and grown surfaces' materials, made by code (no photographs): ten seamless layers for shaders/world/
surface.gdshaderinc's `surface_tex` (a 2D texture array) - ashlar, brick, cyclopean, paving, plaster, wood, bark (ridged),
bark (plates), stone, strata. Each texel, as the ground's (make_ground_textures.py): RG the normal's x and y, B the height
(joints and furrows low), A the tone (0.5 the surface's own colour). SIZE: metres across each - the same numbers as
SF_SIZE in surface.gdshaderinc.

    ~/.local/share/space-atrapos-art/venv/bin/python tools/make_surface_textures.py [--sheet=<png>]   (~40 s)
    then: godot --headless --path . --import
"""
import os
import sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image
import make_ground_textures as G
from make_ground_textures import N, X, Y, unit, blur, fbm, cells

OUT = os.path.join(G.ROOT, "assets/textures/surfaces/surface_layers.png")
SIZE = [3.36, 1.76, 6.0, 4.8, 3.0, 1.6, 1.4, 1.4, 2.4, 2.4]


def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def stretch(seed, ky, beta=1.6, lo=2, hi=400, warp=0.0, wseed=0):
    """Seamless noise drawn out along the picture's y: ky times longer up than across."""
    r = np.random.default_rng(seed)
    f = np.fft.rfft2(r.standard_normal((N, N)))
    fy = np.fft.fftfreq(N)[:, None] * N * ky
    fx = np.fft.rfftfreq(N)[None, :] * N
    q = np.hypot(fx, fy)
    q[0, 0] = 1
    a = unit(np.fft.irfft2(f * q ** (-beta / 2 - 0.5) * (q >= lo) * np.exp(-(q / hi) ** 2), (N, N)))
    if warp:
        w = ((fbm(wseed or seed + 7, 2.4, 2, 24) - 0.5) * warp * N).astype(int)
        a = a[np.arange(N)[:, None], (np.arange(N)[None, :] + w) % N]
    return a


def stone_face(seed):
    """A cut or broken stone's own skin: height and tone, 0..1 about a half - lumps, a grain, pits."""
    pits = np.clip(1 - cells(9000, seed + 3, 0.03, seed + 4)[0] * 2.4, 0, 1) * sstep(0.55, 0.85, fbm(seed + 5, 1.2, 4, 90)) * fbm(seed + 10, 0.4, 30, 200)
    h = 0.5 * fbm(seed, 1.8, 4, 200) + 0.32 * fbm(seed + 1, 0.9, 30) + 0.18 * fbm(seed + 2, 0.2, 120) - 0.45 * pits
    t = 0.5 + 0.34 * (fbm(seed + 6, 1.5, 3) - 0.5) + 0.22 * (fbm(seed + 7, 0.4, 60) - 0.5) - 0.20 * pits
    t += 0.10 * (fbm(seed + 8, 0.0, 220) > 0.92) - 0.09 * (fbm(seed + 9, 0.0, 220) > 0.93)
    return h, t


def blocks(rows, per, seed, jit=0.3, wob=0.004, rnd=0.02):
    """Courses of blocks (tile units): the way in from the nearest joint (rounded corners), the block's number, where in it."""
    r = np.random.default_rng(seed)
    x = X + (fbm(seed + 1, 2.0, 4, 120) - 0.5) * wob
    y = Y + (fbm(seed + 2, 2.0, 4, 120) - 0.5) * wob
    row = np.floor(y * rows).astype(int) % rows
    fy = (y * rows) % 1.0
    d, num = np.zeros((N, N)), np.zeros((N, N), int)
    u = np.zeros((N, N))
    k = 0
    for j in range(rows):
        n = per if np.isscalar(per) else per[r.integers(len(per))]
        e = (np.arange(n) + (r.random(n) - 0.5) * jit) / n
        off = (j % 2) * 0.5 / n + r.random() * 0.25 / n
        m = row == j
        q = (x[m] - off) % 1.0
        e = np.sort(e - e[0])
        i = np.searchsorted(e, q, side="right") - 1
        lo, hi = e[i], np.append(e, 1.0)[i + 1]
        hw, hh = (hi - lo) / 2, 0.5 / rows
        ax = np.abs(q - (lo + hi) / 2) - hw + rnd
        ay = np.abs(fy[m] - 0.5) / rows - hh + rnd
        d[m] = rnd - (np.hypot(np.maximum(ax, 0), np.maximum(ay, 0)) + np.minimum(np.maximum(ax, ay), 0))
        num[m] = k + i
        u[m] = (q - lo) / (hi - lo) - 0.5
        k += n
    return d, num, u, fy - 0.5


def laid(d, num, u, v, seed, joint, arris, chip, tilt, own, face=0.34):
    """Blocks set in their mortar: arrises worn and chipped, each face its own tone, height and tilt."""
    r = np.random.default_rng(seed)
    fh, ft = stone_face(seed + 20)
    c = np.clip(fbm(seed + 11, 1.9, 6, 130) - 0.52, 0, 1) * chip + np.clip(fbm(seed + 12, 2.0, 3, 40) - 0.66, 0, 1) * chip * 1.6
    g = d - c - joint
    up = sstep(0, arris, g)
    K = num.max() + 1
    lvl = (r.random(K) - 0.5)[num] * 0.18 + (r.normal(0, tilt, K)[num] * u + r.normal(0, tilt, K)[num] * v)
    mort = 0.10 + 0.16 * fbm(seed + 13, 0.6, 40)
    h = mort * (1 - up) + up * (0.62 + lvl + face * (fh - 0.5))
    tone = (1 - up) * (0.42 + 0.35 * (fbm(seed + 14, 0.5, 60) - 0.5)) + up * (ft + r.normal(0, own, K)[num])
    edge = sstep(0.0, 0.25, up) * (1 - sstep(0.55, 1.0, up))
    crisp = sstep(0, arris * 3, g) * (1 - sstep(arris * 3, arris * 7, g))
    return h, tone - 0.16 * edge + 0.07 * crisp


def ashlar():
    h, t = laid(*blocks(8, [3, 4], 201, 0.42, 0.0028, 0.006), 202, 0.0013, 0.0062, 0.030, 0.16, 0.050)
    streak = stretch(203, 6.0, 1.8, 3, 90)
    return blur(h, 0.6), t - 0.13 * sstep(0.6, 0.95, streak), 0.030


def brick():
    d, num, u, v = blocks(16, 5, 211, 0.12, 0.006, 0.010)
    h, t = laid(d, num, u, v, 212, 0.0026, 0.0085, 0.022, 0.20, 0.060, 0.42)
    straw = blur((fbm(213, 0.0, 260) > 0.955).astype(float), 0.7)
    return blur(h, 0.6), t + 0.25 * straw, 0.016


def cyclopean():
    d1, d2, i, v = cells(40, 221, 0.05, 222)
    r = np.random.default_rng(223)
    e = (d2 - d1) - 0.10 * np.clip(fbm(224, 1.5, 5, 200) - 0.5, 0, 1)
    fh, ft = stone_face(225)
    up = sstep(0.02, 0.17, e)
    hew = G.facets(420, 226, 0.03)
    h = up * (0.36 + 0.26 * np.sqrt(np.clip(e / 1.0, 0, 1)) + 0.12 * r.random(40)[i] + 0.16 * (unit(hew) - 0.5) + 0.12 * (fh - 0.5)) + (1 - up) * 0.10 * fbm(227, 0.8, 40)
    t = ft + r.normal(0, 0.05, 40)[i] + 0.16 * (unit(hew) - 0.5) - 0.22 * (1 - up)
    G.stones(h, t, 60, 0.005, 0.014, 228, 0.22, 0.35)   # (small stones chocked in the joints)
    return blur(h, 0.7), t, 0.16


def paving():
    h, t = laid(*blocks(5, [2, 3], 231, 0.55, 0.004, 0.012), 232, 0.0018, 0.0075, 0.026, 0.10, 0.045, 0.20)
    worn = fbm(233, 2.2, 2, 14)
    g1, g2, _, _ = cells(16, 234, 0.12, 235)
    hair = np.exp(-((g2 - g1) / 0.010) ** 2) * (fbm(236, 2, 2, 14) > 0.62)
    return blur(h - 0.10 * worn - 0.22 * hair, 0.7), t + 0.12 * (worn - 0.5) - 0.24 * hair, 0.030


def plaster():
    trowel = np.zeros((N, N))
    r = np.random.default_rng(241)
    for k in range(260):                       # (the float's sweeps: shallow arcs over each other)
        cx, cy, R = r.random(), r.random(), r.uniform(0.09, 0.24)
        dx, dy = (X - cx + 0.5) % 1.0 - 0.5, (Y - cy + 0.5) % 1.0 - 0.5
        q = np.hypot(dx, dy) / R
        a = np.arctan2(dy, dx) - r.random() * 6.28
        w = np.exp(-((q - 1) / 0.22) ** 2) * sstep(-0.2, 0.6, np.cos(a))
        trowel = trowel * (1 - 0.8 * w) + w * 0.8 * (0.5 + (q - 1) * r.uniform(-1.6, 1.6))
    d1, d2, _, _ = cells(26, 242, 0.16, 243)
    hair = np.exp(-((d2 - d1) / 0.008) ** 2) * sstep(0.52, 0.66, fbm(244, 2.2, 2, 12))
    pits = np.clip(1 - cells(2600, 245)[0] * 3.0, 0, 1) * sstep(0.6, 0.9, fbm(246, 1.0, 6, 90)) * 0.5
    h = 0.30 * unit(trowel) + 0.40 * fbm(247, 2.2, 2, 40) + 0.12 * fbm(248, 0.5, 80) - 0.35 * hair - 0.30 * pits
    t = 0.5 + 0.20 * (fbm(249, 1.7, 2) - 0.5) + 0.07 * (unit(trowel) - 0.5) - 0.30 * hair - 0.2 * pits + 0.07 * (fbm(250, 0.1, 150) - 0.5)
    return h, t, 0.014


def wood():
    r = np.random.default_rng(251)
    x = X + (stretch(252, 6.0, 2.4, 2, 30).T - 0.5) * 0.02
    y = Y + (fbm(253, 2.6, 2, 8) - 0.5) * 0.035
    knot = np.zeros((N, N))
    for k in range(5):                         # (knots: the grain parting round them)
        cx, cy, R = r.random(), r.random(), r.uniform(0.014, 0.028)
        dx, dy = (X - cx + 0.5) % 1.0 - 0.5, (Y - cy + 0.5) % 1.0 - 0.5
        q = np.exp(-((dx / (R * 4.5)) ** 2 + (dy / (R * 1.7)) ** 2))
        y = y + np.tanh(dy / (R * 0.5)) * q * R * 1.1
        knot = np.maximum(knot, sstep(1.0, 0.5, np.hypot(dx / (R * 1.35), dy / (R * 0.8))))
    ph = y * 34 + 1.3 * np.sin(2 * np.pi * y * 3)
    ring = (ph % 1.0)
    ring = np.where(ring < 0.82, ring / 0.82, (1 - ring) / 0.18)
    fib = stretch(254, 28.0, 0.9, 6, 420).T
    crack = sstep(0.90, 0.985, stretch(255, 24.0, 1.5, 6, 160).T)
    h = 0.45 * (1 - ring) + 0.42 * fib - 0.8 * crack - 0.2 * knot
    t = 0.54 - 0.22 * ring + 0.30 * (fib - 0.5) - 0.42 * crack - 0.30 * knot + 0.16 * (fbm(256, 2, 2, 12) - 0.5)
    return blur(h, 0.5), t, 0.009


def bark_ridged():
    w = 0.045
    a = np.abs(stretch(261, 10.0, 2.0, 7, 60, w) - 0.5) * 2       # (interlacing furrows: a noise's mid-lines, long up the trunk)
    b = np.abs(stretch(262, 8.0, 1.8, 12, 110, w, 268) - 0.5) * 2
    f = np.minimum(sstep(0.0, 0.42, a), 0.35 + 0.65 * sstep(0.0, 0.30, b))
    brk = np.abs(fbm(263, 1.6, 9, 90) - 0.5) * 2
    cross = sstep(0.0, 0.10, brk)
    fib = stretch(264, 9.0, 0.9, 20, 420, w, 268)
    h = f * (0.72 + 0.28 * cross) * (0.80 + 0.30 * fib) + 0.08 * fbm(265, 0.6, 60)
    t = 0.24 + 0.40 * f * (0.8 + 0.2 * cross) + 0.24 * (fib - 0.5) + 0.20 * (fbm(266, 1.6, 2, 40) - 0.5)
    return blur(h, 0.7), t, 0.034


def bark_plates():
    r = np.random.default_rng(271)
    n = 190
    p = r.random((n, 2))
    q = np.stack([(X + (fbm(272, 1.8, 3, 90) - 0.5) * 0.06).ravel() % 1, (Y + (fbm(273, 1.8, 3, 90) - 0.5) * 0.09).ravel() % 1], 1)
    s = np.array([1.0, 0.5])                   # (plates twice as tall as wide)
    P = np.concatenate([p + [0, k] for k in (0,)]) * s
    d, i = G.cKDTree(P, boxsize=s).query(q * s, k=2, workers=2)
    e = ((d[:, 1] - d[:, 0]) * np.sqrt(n * 2)).reshape(N, N)
    i = i[:, 0].reshape(N, N)
    up = sstep(0.02, 0.17, e)
    flake = np.floor(np.clip(e * 4.0 + 0.5 + fbm(274, 1.4, 5, 160) * 1.6, 0, 4.99)) / 5      # (scales lying on scales)
    h = up * (0.42 + 0.34 * blur(flake, 0.8) + 0.14 * r.random(n)[i]) + 0.12 * fbm(275, 0.7, 40)
    t = 0.22 + up * (0.24 + 0.22 * flake + 0.10 * (r.random(n)[i] - 0.5)) + 0.20 * (fbm(276, 0.8, 20) - 0.5)
    return blur(h, 0.6), t, 0.038


def stone():
    f = 0.55 * unit(G.facets(24, 281, 0.12)) + 0.28 * unit(G.facets(170, 282, 0.06)) + 0.10 * unit(G.facets(1300, 283, 0.03))
    d1, d2, _, _ = cells(16, 284, 0.20, 285)
    crack = np.exp(-((d2 - d1) / 0.022) ** 2) * sstep(0.40, 0.55, fbm(286, 2, 2, 12))
    fh, ft = stone_face(287)
    h = f + 0.24 * (fh - 0.5) + 0.22 * fbm(289, 2.2, 2, 30) - 0.45 * crack
    t = ft + 0.22 * (f - 0.45) - 0.34 * crack
    return blur(h, 0.7), t, 0.13


def strata():
    y = Y + (fbm(291, 2.6, 2, 8) - 0.5) * 0.045
    r = np.random.default_rng(292)
    e = np.sort(r.random(26))
    k = (np.searchsorted(e, y % 1.0) % 26)
    lo = np.where(k == 0, e[-1] - 1, e[k - 1])
    hi = np.where(y % 1.0 > e[-1], e[0] + 1, e[k])
    lo = np.where(y % 1.0 > e[-1], e[-1], lo)
    q = np.minimum(y % 1.0 - lo, hi - y % 1.0) - 0.010 * np.clip(fbm(293, 1.4, 6, 200) - 0.45, 0, 1)
    up = sstep(0.0, 0.009, q)
    ledge = r.random(26)[k]
    split = np.exp(-((lambda c: (c[1] - c[0]) / 0.03)(cells(60, 294, 0.05, 295))) ** 2) * (fbm(296, 2, 2, 12) > 0.55)
    fh, ft = stone_face(297)
    h = up * (0.35 + 0.42 * ledge) + 0.24 * (fh - 0.5) - 0.22 * split * up + 0.16 * fbm(298, 2.2, 2, 20)
    t = ft + 0.22 * (r.random(26)[k] - 0.5) - 0.24 * (1 - up) - 0.22 * split
    return blur(h, 0.7), t, 0.085


LAYERS = [ashlar, brick, cyclopean, paving, plaster, wood, bark_ridged, bark_plates, stone, strata]


def make(k):
    h, tone, relief = LAYERS[k]()
    lo, hi = np.percentile(h, [0.2, 99.8])
    m = h * relief * N / SIZE[k]
    gx = (np.roll(m, -1, 1) - np.roll(m, 1, 1)) * 0.5
    gy = (np.roll(m, -1, 0) - np.roll(m, 1, 0)) * 0.5
    nz = 1 / np.sqrt(1 + gx * gx + gy * gy)
    hh = np.clip((h - lo) / (hi - lo), 0, 1)
    ao = np.clip(0.5 + (hh - blur(hh, 7)) * 0.9, 0, 1) * 0.5 + np.clip(0.5 + (hh - blur(hh, 26)) * 0.6, 0, 1) * 0.5
    tone = tone * (0.55 + 0.9 * ao)
    tone = np.clip(tone * 0.5 / tone.mean(), 0, 1)
    px = np.stack([-gx * nz * 0.5 + 0.5, -gy * nz * 0.5 + 0.5, hh, tone], -1)
    return np.clip(np.round(px * 255), 0, 255).astype(np.uint8)


def main():
    with ProcessPoolExecutor(4) as ex:
        ls = list(ex.map(make, range(len(LAYERS))))
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    Image.fromarray(np.concatenate(ls, 0), "RGBA").save(OUT, compress_level=6)
    print(OUT, os.path.getsize(OUT) // 1024, "KB")
    for a in sys.argv[1:]:
        if a.startswith("--sheet="):
            L = np.array([-0.55, -0.55, 0.63])
            t = []
            for im in ls:
                q = im[..., :2] / 127.5 - 1
                z = np.sqrt(np.clip(1 - (q ** 2).sum(-1), 0, 1))
                s = np.clip(q[..., 0] * L[0] + q[..., 1] * L[1] + z * L[2], 0, 1)
                t.append(np.clip(im[..., 3] / 255 * (0.25 + 1.2 * s) * 255, 0, 255).astype(np.uint8)[:768, :768])
            Image.fromarray(np.concatenate([np.concatenate(t[:5], 1), np.concatenate(t[5:], 1)], 0)).resize((1920, 768), Image.LANCZOS).save(a[8:])


if __name__ == "__main__":
    main()
