#!/usr/bin/env python3
"""The built and grown surfaces' materials, made by code (no photographs): twelve seamless layers for shaders/world/
surface.gdshaderinc's `surface_tex` (a 2D texture array) - ashlar, brick, cyclopean, paving, plaster, wood, bark (ridged),
bark (plates), stone, strata, dry stone, setts. Each texel, as the ground's (make_ground_textures.py): RG the normal's x and y, B the height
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
from scipy.spatial import cKDTree
import make_ground_textures as G
from make_ground_textures import N, X, Y, unit, blur, fbm, cells

OUT = os.path.join(G.ROOT, "assets/textures/surfaces/surface_layers.png")
SIZE = [3.36, 1.76, 6.0, 4.8, 3.0, 1.6, 1.4, 1.4, 2.4, 2.4, 2.0, 2.56]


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


def blocks(rows, per, seed, jit=0.3, wob=0.004, rnd=0.02, slack=0.0, skew=0.0):
    """Courses of blocks (tile units): the way in from its own edge (rounded corners), the block's number, where in it.
    Each laid by hand: `slack` how much smaller than its place some are (their joints wider), `skew` how far out of true."""
    r = np.random.default_rng(seed)
    x = X + (fbm(seed + 1, 2.6, 3, 40) - 0.5) * wob
    y = Y + (fbm(seed + 2, 2.6, 3, 40) - 0.5) * wob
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
        cu, cv = q - (lo + hi) / 2, (fy[m] - 0.5) / rows
        a = r.normal(0, skew, n)[i]
        cu, cv = cu - a * cv, cv + a * cu
        sx, sy = r.random(n)[i] ** 2 * slack, r.random(n)[i] ** 2 * slack
        rr = rnd * r.uniform(0.6, 1.5, n)[i]
        ax = np.abs(cu - r.uniform(-0.5, 0.5, n)[i] * sx) - hw + sx + rr
        ay = np.abs(cv - r.uniform(-0.5, 0.5, n)[i] * sy) - hh + sy + rr
        d[m] = rr - (np.hypot(np.maximum(ax, 0), np.maximum(ay, 0)) + np.minimum(np.maximum(ax, ay), 0))
        num[m] = k + i
        u[m] = (q - lo) / (hi - lo) - 0.5
        k += n
    return d, num, u, fy - 0.5


def laid(d, num, u, v, seed, joint, arris, chip, tilt, own, face=0.34, sand=0.60, burnt=0.0):
    """Blocks set in their mortar: arrises worn round, here and there a corner gone, each face its own tone, height and
    tilt; the mortar pale, sandy, struck by hand. `burnt`: the share of them fired dark (bricks)."""
    r = np.random.default_rng(seed)
    fh, ft = stone_face(seed + 20)
    # (worn: a soft waver; gone: a few smooth bites, not a torn edge all along)
    c = (fbm(seed + 11, 2.2, 10, 90) - 0.5) * chip * 0.35 + sstep(0.70, 0.86, fbm(seed + 12, 2.2, 5, 60)) * chip
    g = d - np.maximum(c, -chip * 0.2) - joint
    up = sstep(0, arris, g)
    K = num.max() + 1
    lvl = (r.random(K) - 0.5)[num] * 0.18 + (r.normal(0, tilt, K)[num] * u + r.normal(0, tilt, K)[num] * v)
    struck = fbm(seed + 13, 1.6, 6, 60)
    grit = fbm(seed + 14, 0.2, 90)
    mort = 0.06 + 0.14 * struck + 0.08 * grit
    h = mort * (1 - up) + up * (0.62 + lvl + face * (fh - 0.5))
    kind = r.normal(0, own, K) - 0.17 * (r.random(K) < burnt)
    # (within one: its fired side darker, a stain across it)
    a = r.random(K)[num] * 6.283
    side = (np.cos(a) * u + np.sin(a) * v) * 0.09
    tone = (1 - up) * (sand + 0.16 * (struck - 0.5) + 0.22 * (grit - 0.5)) + up * (ft + kind[num] + side)
    crisp = sstep(0, arris * 2, g) * (1 - sstep(arris * 2, arris * 7, g))
    return h, tone + 0.05 * crisp


def rubble(n, wide, seed, warp=0.012, even=3):
    """Stones of no shape in particular, `wide` times longer than high, fitted: the way in from the edge (tile units), its
    number, where in it."""
    r = np.random.default_rng(seed)
    box = np.array([1.0, wide])
    p = r.random((n, 2)) * box
    gx, gy = np.meshgrid((np.arange(200) + 0.5) / 200, (np.arange(200) + 0.5) / 200 * wide)
    q = np.stack([gx.ravel(), gy.ravel()], -1)
    for _ in range(even):                      # (evened out: no slivers)
        i = cKDTree(p, boxsize=box).query(q)[1]
        o = (q - p[i] + box / 2) % box - box / 2
        cnt = np.maximum(np.bincount(i, minlength=n), 1)[:, None]
        p = (p + np.stack([np.bincount(i, o[:, k], n) for k in (0, 1)], -1) / cnt) % box
    x = (X + (fbm(seed + 1, 2.4, 3, 40) - 0.5) * warp * 2) % 1.0
    y = (Y * wide + (fbm(seed + 2, 2.4, 3, 40) - 0.5) * warp * 2 * wide) % wide
    q = np.stack([x.ravel(), y.ravel()], -1)
    dd, ii = cKDTree(p, boxsize=box).query(q, k=5)
    a = p[ii[:, 0]]
    e = np.full(len(q), 9.0)
    for k in range(1, 5):                      # (the way to each neighbour's line; corners rounded by a soft least)
        t = (p[ii[:, k]] - a + box / 2) % box - box / 2
        m = (dd[:, k] ** 2 - dd[:, 0] ** 2) / (2 * np.maximum(np.hypot(*t.T), 1e-6))
        s = 0.012
        w = np.clip(0.5 + 0.5 * (e - m) / s, 0, 1)
        e = e * (1 - w) + m * w - s * w * (1 - w)
    o = (q - a + box / 2) % box - box / 2
    f = lambda z: z.reshape(N, N)
    return f(e), f(ii[:, 0]), f(o[:, 0]), f(o[:, 1])


def fitted(d, num, u, v, seed, gap, round_, own, face, tilt, dark=0.30):
    """Stones laid dry: each domed off to its edges, hewn flats across it, its own tone; between them shade, earth, chips."""
    r = np.random.default_rng(seed)
    K = num.max() + 1
    fh, ft = stone_face(seed + 20)
    g = d - gap - (fbm(seed + 3, 2.0, 12, 120) - 0.5) * gap * 0.9
    t = np.clip(g / round_, 0, 1)
    up = sstep(0, 0.35, t)
    dome = np.sqrt(np.clip(1 - (1 - t) ** 2, 0, 1))
    hew = unit(G.facets(900, seed + 5, 0.03))
    plane = r.normal(0, tilt, K)[num] * u + r.normal(0, tilt, K)[num] * v
    h = up * (0.30 + 0.34 * dome + 0.16 * r.random(K)[num] + plane + 0.12 * (hew - 0.5) + face * (fh - 0.5)) + (1 - up) * 0.10 * fbm(seed + 7, 0.8, 40)
    vein = np.exp(-((fbm(seed + 8, 2.2, 3, 40) - 0.5) / 0.012) ** 2) * (r.random(K) < 0.3)[num]
    tone = ft + r.normal(0, own, K)[num] + 0.09 * (hew - 0.5) + 0.10 * vein
    return h, tone * up + dark * (1 - up) * (0.7 + 0.6 * fbm(seed + 9, 0.6, 40))


def ashlar():
    h, t = laid(*blocks(8, [3, 4], 201, 0.42, 0.0022, 0.0035, 0.0016, 0.004), 202, 0.0014, 0.0050, 0.012, 0.16, 0.065, 0.36, 0.50)
    streak = stretch(203, 6.0, 1.8, 3, 90)
    drag = stretch(204, 0.12, 0.8, 20, 300)    # (the chisel's strokes across its face)
    return blur(h + 0.05 * (drag - 0.5), 0.6), t - 0.11 * sstep(0.6, 0.95, streak), 0.026


def brick():
    d, num, u, v = blocks(16, 5, 211, 0.10, 0.0035, 0.0050, 0.0030, 0.010)
    h, t = laid(d, num, u, v, 212, 0.0030, 0.0042, 0.010, 0.22, 0.070, 0.46, 0.66, 0.16)
    fold = np.exp(-((fbm(214, 1.6, 6, 90) - 0.5) / 0.018) ** 2) * sstep(0.004, 0.010, d)   # (the clay's creases from the mould)
    return blur(h - 0.10 * fold, 0.6), t - 0.05 * fold, 0.013


def cyclopean():
    h, t = fitted(*rubble(38, 1.25, 221, 0.020, 2), 222, 0.0024, 0.045, 0.055, 0.20, 0.7, 0.26)
    G.stones(h, t, 26, 0.004, 0.010, 228, 0.16, 0.0)   # (small stones chocked in the joints)
    return blur(h, 0.7), t, 0.15


def paving():
    h, t = laid(*blocks(5, [2, 3], 231, 0.55, 0.0045, 0.0075, 0.0028, 0.006), 232, 0.0020, 0.0055, 0.014, 0.10, 0.055, 0.24, 0.46)
    worn = fbm(233, 2.2, 2, 14)
    g1, g2, _, _ = cells(16, 234, 0.12, 235)
    hair = np.exp(-((g2 - g1) / 0.007) ** 2) * (fbm(236, 2, 2, 14) > 0.70)
    return blur(h - 0.10 * worn - 0.16 * hair, 0.7), t + 0.12 * (worn - 0.5) - 0.16 * hair, 0.028


def drystone():
    h, t = fitted(*rubble(130, 1.9, 301, 0.020, 1), 302, 0.0020, 0.014, 0.060, 0.26, 2.2, 0.24)
    return blur(h, 0.6), t, 0.055


def setts():
    d, num, u, v = blocks(12, [8, 9], 311, 0.40, 0.007, 0.014, 0.003, 0.03)
    r = np.random.default_rng(312)
    K = num.max() + 1
    fh, ft = stone_face(313)
    g = d - 0.0018 - (fbm(314, 2.0, 10, 90) - 0.5) * 0.003
    k = np.clip(g / 0.026, 0, 1)
    up = sstep(0, 0.25, k)
    dome = np.sqrt(np.clip(1 - (1 - k) ** 2, 0, 1))
    grit = fbm(315, 0.3, 60)
    h = up * (0.34 + 0.36 * dome + 0.12 * r.random(K)[num] + r.normal(0, 0.10, K)[num] * u + r.normal(0, 0.10, K)[num] * v + 0.16 * (fh - 0.5)) + (1 - up) * (0.10 + 0.12 * grit)
    return blur(h, 0.6), up * (ft + r.normal(0, 0.075, K)[num] + 0.05 * dome) + (1 - up) * (0.38 + 0.2 * (grit - 0.5)), 0.034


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


LAYERS = [ashlar, brick, cyclopean, paving, plaster, wood, bark_ridged, bark_plates, stone, strata, drystone, setts]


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
