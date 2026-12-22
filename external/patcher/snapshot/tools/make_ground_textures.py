#!/usr/bin/env python3
"""The planets' ground materials, made by code (no photographs): eight seamless layers for terrain.gdshader's `ground_tex`
(a 2D texture array) - soil, turf, cliff, slabs, gravel, sand, snow, dust. Each texel: RG the normal's x and y, B the
height (layers meet by it: grass between the stones, sand in the cracks; the ground 0..0.56, stones lying on it 0.62..1), A the tone (0.5 the ground's own colour).
Baked once here and kept in the game (assets/textures/ground/ground_layers.png, compressed on import): nothing to make
at the start, one texture to read.

    ~/.local/share/space-atrapos-art/venv/bin/python tools/make_ground_textures.py [--sheet=<png>]   (~1 min)
    then: godot --headless --path . --import
"""
import os
import sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

N = 1024
TILE = 3.2          # m across, near (terrain.gdshader's TILE_NEAR)
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets/textures/ground/ground_layers.png")
Y, X = np.mgrid[0:N, 0:N] / N


def unit(a):
    lo, hi = np.percentile(a, [0.3, 99.7])
    return np.clip((a - lo) / (hi - lo), 0, 1)


def blur(a, s):
    return gaussian_filter(a, s, mode="wrap")


def fbm(seed, beta=2.0, lo=2, hi=N):
    """Seamless noise (white noise shaped in frequency: 1/f^beta between lo and hi cycles a tile), 0..1."""
    r = np.random.default_rng(seed)
    f = np.fft.rfft2(r.standard_normal((N, N)))
    fy = np.fft.fftfreq(N)[:, None] * N
    fx = np.fft.rfftfreq(N)[None, :] * N
    q = np.hypot(fx, fy)
    q[0, 0] = 1
    k = q ** (-beta / 2 - 0.5) * (q >= lo) * np.exp(-(q / hi) ** 2)
    return unit(np.fft.irfft2(f * k, (N, N)))


def cells(n, seed, warp=0.0, wseed=1):
    """Seamless Worley cells: the nearest and second nearest point's distances (in cells), the nearest's index, the way to it."""
    r = np.random.default_rng(seed)
    p = r.random((n, 2))
    x, y = X, Y
    if warp:
        x = X + (fbm(wseed, 2.2, 3, 200) - 0.5) * warp
        y = Y + (fbm(wseed + 1, 2.2, 3, 200) - 0.5) * warp
    q = np.stack([x.ravel() % 1.0, y.ravel() % 1.0], 1)
    d, i = cKDTree(p, boxsize=1.0).query(q, k=2, workers=2)
    s = np.sqrt(n)
    v = (q - p[i[:, 0]] + 0.5) % 1.0 - 0.5
    return (d[:, 0] * s).reshape(N, N), (d[:, 1] * s).reshape(N, N), i[:, 0].reshape(N, N), v.reshape(N, N, 2) * s


def facets(n, seed, warp=0.03):
    """Broken rock: every cell a plane of its own tilt and height."""
    r = np.random.default_rng(seed + 99)
    _, _, i, v = cells(n, seed, warp, seed + 5)
    t = r.normal(0, 0.55, (n, 2))
    return r.random(n)[i] + (v * t[i]).sum(-1)


def stones(h, tone, n, rmin, rmax, seed, high, sunk=0.25, sharp=0.5):
    """Stones laid on ground `h` (0..1 scale units, `high` a unit-radius stone's height in them): each an uneven oval,
    domed, a few flat faces broken off it, its own tone. Biggest first."""
    r = np.random.default_rng(seed)
    rad = np.sort(rmin * (rmax / rmin) ** (r.random(n) ** 1.7))[::-1]
    base = blur(h, 6)
    mask = np.zeros((N, N))
    for k in range(n):
        R = rad[k] * N
        m = int(R * 1.5) + 2
        cx, cy = r.random(2) * N
        ix, iy = int(cx), int(cy)
        gx, gy = np.meshgrid(np.arange(-m, m + 1), np.arange(-m, m + 1))
        a = r.random() * np.pi
        asp = r.uniform(0.62, 1.0)
        dx, dy = gx - (cx - ix), gy - (cy - iy)
        u = (dx * np.cos(a) + dy * np.sin(a)) / R
        v = (-dx * np.sin(a) + dy * np.cos(a)) / (R * asp)
        th = np.arctan2(v, u)
        wob = 1 + 0.09 * np.sin(2 * th + r.random() * 6) + 0.07 * np.sin(3 * th + r.random() * 6) + 0.04 * np.sin(5 * th + r.random() * 6)
        q = np.hypot(u, v) / wob
        dome = np.sqrt(np.clip(1 - q ** 2.6, 0, None))
        for _ in range(r.integers(2, 5)):      # (its faces)
            fa = r.random() * 2 * np.pi
            s = r.uniform(0.5, 1.3) * sharp
            dome = np.where(q < 1, np.minimum(dome, r.uniform(0.72, 0.98) - s * (u * np.cos(fa) + v * np.sin(fa))), dome)
        dome = np.clip(dome, 0, None)
        yy, xx = (gy + iy) % N, (gx + ix) % N
        top = base[iy % N, ix % N] + (dome - sunk) * high * (rad[k] / rmax) ** 0.8
        on = (q < 1) & (top > h[yy, xx])
        h[yy[on], xx[on]] = top[on]
        tone[yy[on], xx[on]] = 0.46 + r.normal(0, 0.15) + 0.22 * (dome[on] - 0.6)
        mask[yy[on], xx[on]] = 1
        ring = (q >= 1) & (q < 1.28)           # (the shade in the crevice round it)
        tone[yy[ring], xx[ring]] *= 0.80 + 0.2 * (q[ring] - 1) / 0.28
    return mask


def soil():
    c1 = cells(900, 11, 0.05, 12)
    c2 = cells(7000, 13, 0.02, 14)
    clod = np.clip(1 - c1[0] ** 2, 0, 1) * np.random.default_rng(3).random(900)[c1[2]]
    crumb = np.clip(1 - c2[0] ** 2, 0, 1) * np.random.default_rng(4).random(7000)[c2[2]]
    h = 0.24 * fbm(1, 2.4, 2, 60) + 0.12 * clod + 0.075 * crumb + 0.05 * fbm(2, 0.6, 60)
    tone = 0.5 + 0.30 * (fbm(5, 1.4, 4) - 0.5) + 0.18 * (crumb - 0.3) + 0.12 * (clod - 0.3)
    m = stones(h, tone, 330, 0.004, 0.026, 21, 0.95)
    tone += (fbm(6, 0.7, 40) - 0.5) * 0.14 * m
    return h, tone, 0.075, m


def turf():
    r = np.random.default_rng(31)
    base = 0.18 * fbm(32, 2.2, 3, 60)
    clump = fbm(33, 2.0, 4, 40)
    n = 21000
    x0, y0 = r.random(n), r.random(n)
    cl = clump[(y0 * N).astype(int) % N, (x0 * N).astype(int) % N]
    keep = r.random(n) < 0.35 + 0.75 * cl
    x0, y0, cl = x0[keep], y0[keep], cl[keep]
    n = len(x0)
    _, _, tuft, v = cells(260, 36)            # (tufts: their blades fan out from their middles)
    iy, ix = (y0 * N).astype(int) % N, (x0 * N).astype(int) % N
    a = np.arctan2(v[iy, ix, 1], v[iy, ix, 0]) + r.normal(0, 0.55, n)
    bend = r.normal(0, 0.38, n)
    ln = r.uniform(0.035, 0.085, n) * (0.7 + 0.6 * cl)
    hi = r.uniform(0.35, 0.9, n) * (0.6 + 0.5 * cl)
    tn = np.clip(r.normal(0.52, 0.13, n), 0.1, 0.95)
    key = (np.round(base * 4095) * 1000 + 220).ravel()
    for t in np.linspace(0, 1, 110):
        ang = a + bend * t
        px, py = x0 + np.cos(ang) * ln * t, y0 + np.sin(ang) * ln * t
        hh = hi * np.sin(np.pi * (0.12 + 0.62 * t)) + 0.05
        w = 3.4 * (1 - t ** 1.8) + 0.4
        for o in np.linspace(-1, 1, 9):
            ix = ((px - np.sin(ang) * o * w / N) * N).astype(int) % N
            iy = ((py + np.cos(ang) * o * w / N) * N).astype(int) % N
            tt = np.clip(tn * (0.62 + 0.55 * t) * (1.0 - 0.16 * abs(o)), 0, 0.999)
            np.maximum.at(key, iy * N + ix, np.round(np.clip(hh * (1 - 0.22 * o * o), 0, 1) * 4095) * 1000 + np.floor(tt * 999))
    key = key.reshape(N, N)
    h = np.floor(key / 1000) / 4095
    tone = (key % 1000) / 999
    return blur(h, 0.6), blur(tone, 0.45) + 0.12 * (clump - 0.5), 0.050


def cliff():
    f = 0.5 * facets(26, 41, 0.10) + 0.30 * facets(150, 42, 0.05) + 0.15 * facets(900, 43, 0.03) + 0.06 * facets(5000, 44, 0.015)
    d1, d2, _, _ = cells(34, 45, 0.12, 46)
    crack = np.exp(-((d2 - d1) / 0.035) ** 2)
    e1, e2, _, _ = cells(210, 47, 0.06, 48)
    fine = np.exp(-((e2 - e1) / 0.05) ** 2) * (fbm(49, 2, 3, 30) > 0.52)
    h = unit(f) - 0.32 * crack - 0.12 * fine + 0.05 * fbm(50, 0.9, 30)
    tone = 0.5 + 0.34 * (fbm(51, 1.8, 2) - 0.5) + 0.22 * (unit(f) - 0.5) - 0.30 * crack - 0.16 * fine + 0.14 * (fbm(52, 0.4, 80) - 0.5)
    return blur(h, 0.7), tone, 0.26


def slabs():
    d1, d2, i, v = cells(22, 61, 0.16, 62)
    r = np.random.default_rng(63)
    e = d2 - d1
    plate = np.clip(e / 0.16, 0, 1) ** 0.55
    lvl = r.random(22)[i] * 0.42 + (v * r.normal(0, 0.13, (22, 2))[i]).sum(-1)
    pits = np.clip(1 - cells(1500, 64, 0.04, 65)[0] * 1.9, 0, 1) * (fbm(66, 2, 3, 40) > 0.55)
    g1, g2, _, _ = cells(120, 67, 0.09, 68)
    hair = np.exp(-((g2 - g1) / 0.035) ** 2) * (fbm(69, 2, 2, 20) > 0.6)
    h = 0.5 * plate + lvl + 0.16 * fbm(70, 2.0, 3) - 0.18 * pits - 0.13 * hair
    tone = 0.36 + 0.20 * plate + 0.26 * (fbm(71, 1.6, 2) - 0.5) + 0.12 * (r.random(22)[i] - 0.5) - 0.18 * pits - 0.22 * hair + 0.12 * (fbm(72, 0.3, 90) - 0.5)
    crumbs = (1 - plate) * fbm(73, 0.4, 60)
    return blur(h + 0.10 * crumbs, 0.7), tone, 0.085


def gravel():
    h = 0.22 * fbm(81, 2.0, 2, 80) + 0.05 * fbm(82, 0.5, 60)
    tone = 0.36 + 0.24 * (fbm(83, 1.0, 5) - 0.5)
    m = stones(h, tone, 5200, 0.0035, 0.040, 84, 0.72, 0.18, 0.55)
    tone += ((fbm(85, 0.7, 30) - 0.5) * 0.20) * m
    return h, tone, 0.11, m


def sand():
    w = fbm(91, 3.2, 2, 14) - 0.5
    ph = 2 * np.pi * (21 * X + 8 * Y) + w * 11
    s = np.sin(ph)
    rip = (0.5 + 0.5 * np.sin(ph + 0.55 * s)) ** 1.25 * (0.45 + 0.55 * fbm(92, 2.4, 2, 12))
    grain = fbm(93, 0.0, 120)
    h = 0.40 * rip + 0.25 * fbm(94, 2.4, 2, 40) + 0.05 * grain
    tone = 0.5 + 0.20 * (rip - 0.45) + 0.20 * (grain - 0.5) + 0.12 * (fbm(95, 1.5, 3) - 0.5)
    tone -= 0.22 * (fbm(96, 0.0, 200) > 0.93)
    m = stones(h, tone, 46, 0.003, 0.011, 97, 0.30, 0.3)
    return h, tone, 0.034, m


def snow():
    w = fbm(104, 2.8, 2, 16) - 0.5             # (wind-carved: long low ridges, steep on their lee side; a crust broken in plates)
    ph = 2 * np.pi * (5 * X + 2 * Y) + w * 15
    ridge = (0.5 + 0.5 * np.sin(ph + 0.8 * np.sin(ph))) ** 1.6 * fbm(105, 2.6, 2, 9)
    d = fbm(101, 2.6, 2, 60)
    d1, d2, i, _ = cells(60, 106, 0.09, 107)
    crust = np.clip((d2 - d1) / 0.06, 0, 1) * (fbm(108, 2.4, 2, 12) > 0.60)
    g = fbm(103, 0.0, 160)
    h = 0.55 * d + 0.50 * ridge + 0.10 * blur(crust.astype(float), 1.5) + 0.03 * g
    tone = 0.5 + 0.20 * (d - 0.5) + 0.22 * (ridge - 0.25) + 0.05 * crust + 0.10 * (g - 0.5) + 0.30 * (g > 0.95)
    return h, tone, 0.115


def dust():
    h = 0.30 * fbm(111, 2.3, 2) + 0.05 * fbm(112, 0.5, 60)
    r = np.random.default_rng(113)
    fresh = np.zeros((N, N))
    for k in range(230):                       # (little craters of every size, the old ones worn by the new)
        R = 0.006 * (0.075 / 0.006) ** (r.random() ** 2.6)
        cx, cy = r.random(2)
        q = np.hypot((X - cx + 0.5) % 1.0 - 0.5, (Y - cy + 0.5) % 1.0 - 0.5) / R
        on = q < 2.2
        qq = q[on]
        dep = (R / 0.075) ** 0.8 * r.uniform(0.35, 1.0)
        h[on] += dep * 0.42 * np.where(qq < 1, qq ** 2.2 - 0.72, 0.28 * np.exp(-(qq - 1) * 3.2))
        fresh[on] += dep * 0.14 * np.exp(-((qq - 1.05) / 0.35) ** 2)
    tone = 0.5 + 0.22 * (fbm(114, 1.5, 3) - 0.5) + 0.13 * (fbm(115, 0.2, 90) - 0.5) + fresh
    m = stones(h, tone, 240, 0.003, 0.018, 116, 0.62, 0.25)
    return h, tone, 0.095, m


LAYERS = [soil, turf, cliff, slabs, gravel, sand, snow, dust]


def make(k):
    h, tone, relief, *st = LAYERS[k]()
    on = blur(st[0], 0.5) > 0.5 if st else np.zeros((N, N), bool)
    lo, hi = np.percentile(h[~on] if not on.all() else h, [0.2, 99.8])
    top = max(np.percentile(h[on], 99.5), hi) if on.any() else hi
    m = h * relief * N / TILE                  # (texels: the slope as it is on the ground)
    gx = (np.roll(m, -1, 1) - np.roll(m, 1, 1)) * 0.5
    gy = (np.roll(m, -1, 0) - np.roll(m, 1, 0)) * 0.5
    nz = 1 / np.sqrt(1 + gx * gx + gy * gy)
    hh = np.clip((h - lo) / (hi - lo), 0, 1)
    ao = np.clip(0.5 + (hh - blur(hh, 9)) * 0.9, 0.0, 1.0) * 0.5 + np.clip(0.5 + (hh - blur(hh, 30)) * 0.6, 0, 1) * 0.5
    tone = tone * (0.55 + 0.9 * ao)            # (shade in the hollows)
    tone = np.clip(tone * 0.5 / tone.mean(), 0, 1)
    if st:
        hh = np.where(on, 0.62 + 0.38 * np.clip((h - lo) / (top - lo), 0, 1), 0.56 * hh)
    px = np.stack([-gx * nz * 0.5 + 0.5, -gy * nz * 0.5 + 0.5, hh, tone], -1)
    return np.clip(np.round(px * 255), 0, 255).astype(np.uint8)


def main():
    with ProcessPoolExecutor(4) as ex:
        ls = list(ex.map(make, range(len(LAYERS))))
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    Image.fromarray(np.concatenate(ls, 0), "RGBA").save(OUT, compress_level=6)
    print(OUT, os.path.getsize(OUT) // 1024, "KB")
    for a in sys.argv[1:]:
        if a.startswith("--sheet="):           # (a look at them, lit from the upper left)
            L = np.array([-0.55, -0.55, 0.63])
            t = []
            for im in ls:
                q = im[..., :2] / 127.5 - 1
                z = np.sqrt(np.clip(1 - (q ** 2).sum(-1), 0, 1))
                s = np.clip(q[..., 0] * L[0] + q[..., 1] * L[1] + z * L[2], 0, 1)
                t.append(np.clip(im[..., 3] / 255 * (0.25 + 1.2 * s) * 255, 0, 255).astype(np.uint8)[:640, :640])
            Image.fromarray(np.concatenate([np.concatenate(t[:4], 1), np.concatenate(t[4:], 1)], 0)).save(a[8:])


if __name__ == "__main__":
    main()
