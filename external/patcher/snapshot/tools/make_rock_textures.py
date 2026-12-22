#!/usr/bin/env python3
"""The rocks' textures, made by code (no photographs), for shaders/world/rock.gdshader (boulders, asteroids, the sea's and
the lakes' stones, a ring's ice): one texture array, seamless layers -
  0 granite (broken faces, crystals, straight joints), 1 limestone (weathered: hollows, runnels, a pale rough skin),
  2 sandstone (thin beds, their edges worn), 3 basalt (dark, hackly, bubbles), 4 schist (split in leaves, steps),
  5 a space rock (pitted by impacts, clasts set in dust), 6 a stone's grain close up, 7 lichen (its rosettes).
RG the normal's x and y, B the height, A the tone (0.5 the stone's own colour); lichen's B: how thick it grows (0 none).

    ~/.local/share/space-atrapos-art/venv/bin/python tools/make_rock_textures.py [--sheet=<png>]   (~20 s)
    then: godot --headless --path . --import
"""
import os
import sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image
import make_ground_textures as G
from make_ground_textures import N, X, Y, unit, blur, fbm, cells, facets
from make_surface_textures import sstep, stretch

OUT = os.path.join(G.ROOT, "assets/textures/rocks/rock_layers.png")
SIZE = [2.4, 2.4, 2.4, 2.0, 2.0, 2.6, 0.4, 0.6]   # (m across each: rock.gdshader's RK_SIZE)


def joints(n, seed, width, warp=0.012, keep=0.5):
    """Cracks as rock breaks: nearly straight, some wide, some dying out."""
    d1, d2, _, _ = cells(n, seed, warp, seed + 1)
    w = width * 0.55 * (0.2 + 1.5 * fbm(seed + 3, 2.2, 2, 16))
    return np.exp(-((d2 - d1) / w) ** 2) * sstep(keep - 0.08, keep + 0.1, fbm(seed + 4, 2.4, 2, 9))


def faces(n, seed, warp, fine=0.35):
    """Broken faces: big planes, smaller ones chipped along their edges."""
    big = unit(facets(n, seed, warp))
    small = unit(facets(n * 9, seed + 50, warp * 0.6))
    return (big + small * fine * (0.4 + 0.6 * fbm(seed + 60, 2, 2, 12))) / (1 + fine)


def craters(n, rmin, rmax, seed):
    """Pits with raised rims, the small ones many: height (the depth as a share of rmax)."""
    r = np.random.default_rng(seed)
    h = np.zeros((N, N))
    rad = np.sort(rmin * (1 - r.random(n)) ** -0.62)[::-1]
    for R in np.minimum(rad, rmax) * N:
        m = int(R * 1.9) + 2
        cx, cy = r.random(2) * N
        gx, gy = np.meshgrid(np.arange(-m, m + 1), np.arange(-m, m + 1))
        th = np.arctan2(gy, gx)
        q = np.hypot(gx, gy) / R / (1 + 0.07 * np.sin(2 * th + r.random() * 6) + 0.05 * np.sin(5 * th + r.random() * 6))
        k = np.where(q < 1, 0.95 * q ** 2.2 - 0.75, 0.20 * np.exp(-((q - 1) / 0.26) ** 2)) * R / (rmax * N) * r.uniform(0.5, 1.0)
        yy, xx = (gy + int(cy)) % N, (gx + int(cx)) % N
        h[yy, xx] = np.where(q < 0.9, h[yy, xx] * 0.35 + k, h[yy, xx] + k * (q < 1.85))
    return h


def granite():
    f = faces(9, 501, 0.05)
    ck = np.maximum(joints(7, 511, 0.045), 0.6 * joints(34, 521, 0.05, 0.02, 0.58))
    _, _, i, _ = cells(26000, 531, 0.004, 532)
    r = np.random.default_rng(533)
    k = r.random(26000)[i]                                   # (its minerals: pale feldspar, grey quartz, black mica)
    mineral = np.where(k < 0.16, -0.30, np.where(k < 0.52, 0.0, 0.17)) + (r.random(26000)[i] - 0.5) * 0.08
    h = 0.75 * f + 0.22 * fbm(541, 2.1, 4, 110) + 0.028 * r.random(26000)[i] - 0.40 * ck
    t = 0.5 + 0.75 * mineral + 0.24 * (fbm(542, 2.2, 2, 20) - 0.5) + 0.10 * (f - 0.5) - 0.34 * ck
    return blur(h, 0.7), t, 0.24


def limestone():
    y = fbm(551, 2.6, 2, 60)
    c1, c2, _, _ = cells(70, 552, 0.10, 553)
    hol = sstep(0.62, 0.12, c1) * sstep(0.40, 0.62, fbm(554, 2, 2, 10))         # (dissolved hollows, in groups)
    c3, _, _, _ = cells(1500, 556, 0.03, 557)
    pit = sstep(0.42, 0.10, c3) * sstep(0.42, 0.66, fbm(558, 1.8, 3, 24))
    run = np.abs(stretch(559, 5.0, 1.7, 5, 60, 0.05, 560) - 0.5) * 2             # (the rain's runnels)
    run = sstep(0.0, 0.32, run)
    ck = joints(8, 561, 0.030, 0.03, 0.56)
    h = 0.55 * y + 0.20 * fbm(562, 1.9, 9, 140) + 0.13 * run - 0.42 * hol - 0.16 * pit - 0.34 * ck
    t = 0.54 + 0.20 * (fbm(563, 2.0, 2, 30) - 0.5) + 0.10 * (fbm(564, 0.6, 60) - 0.5) - 0.20 * hol - 0.16 * pit - 0.10 * (1 - run) - 0.30 * ck
    return blur(h, 0.8), t, 0.20


def sandstone():
    yy = Y + (fbm(571, 2.8, 1, 5) - 0.5) * 0.07 + (fbm(572, 2.0, 6, 60) - 0.5) * 0.010
    r = np.random.default_rng(573)
    e = np.sort((np.arange(15) + r.random(15) * 0.85) / 15)
    k = np.searchsorted(e, yy % 1.0) % 15
    hard = r.random(15)[k]                                                      # (each bed: harder stands out)
    band = np.zeros((N, N))
    for j, q in enumerate((37, 83, 151)):                                       # (its layers, thin: sand laid by water)
        band += np.sin(2 * np.pi * (q * yy + 1.6 * fbm(575 + j, 2.4, 2, 9))) * (0.5, 0.3, 0.2)[j]
    band *= 0.4 + 0.6 * fbm(579, 2, 2, 8)
    bed = blur(hard, 5) + 0.10 * band
    c, _, _, _ = cells(260, 581, 0.05, 582)
    comb = sstep(0.55, 0.15, c) * sstep(0.60, 0.74, fbm(583, 2.2, 2, 8))         # (honeycombed here and there)
    ck = joints(6, 585, 0.03, 0.02, 0.6)
    h = 0.52 * bed + 0.30 * fbm(587, 2.0, 3, 120) + 0.10 * fbm(588, 0.4, 90) - 0.30 * comb - 0.35 * ck
    t = 0.5 + 0.22 * (hard - 0.5) + 0.075 * band + 0.16 * (fbm(589, 2, 2, 20) - 0.5) + 0.12 * (fbm(590, 0.1, 160) - 0.5) - 0.20 * comb - 0.3 * ck
    return blur(h, 0.8), blur(t, 0.5), 0.19


def basalt():
    f = faces(26, 601, 0.09, 0.5)
    r = np.random.default_rng(602)
    n = 2600
    c, _, i, _ = cells(n, 603, 0.012, 604)
    rad = 0.08 + 0.34 * r.random(n)[i] ** 2.5
    ves = sstep(1.0, 0.72, c / rad) * (sstep(0.35, 0.6, fbm(605, 2.0, 2, 10)))
    ck = joints(12, 607, 0.035, 0.03, 0.52)
    h = 0.62 * f + 0.22 * fbm(609, 2.0, 5, 130) - 0.24 * ves * rad / 0.42 - 0.38 * ck
    t = 0.5 + 0.18 * (f - 0.5) + 0.16 * (fbm(610, 2, 3, 24) - 0.5) + 0.10 * (fbm(611, 0.0, 150) > 0.86) - 0.26 * ves - 0.28 * ck
    return blur(h, 0.6), t, 0.22


def schist():
    r = np.random.default_rng(621)
    a = 3 * X + 14 * (Y + (fbm(622, 2.6, 2, 24) - 0.5) * 0.09)                    # (the leaves run aslant: whole turns of the tile)
    lv = np.floor(a * 3)
    fr = a * 3 - lv
    m = 51
    brk = stretch(624, 0.25, 1.8, 3, 90)                                         # (where a leaf has broken off)
    num = (lv.astype(int)) % m
    step = r.random(m)[num]
    off = sstep(0.42, 0.50, brk + (step - 0.5) * 0.7)
    lip = (np.exp(-(fr / 0.10) ** 2) + np.exp(-((1 - fr) / 0.05) ** 2)) * sstep(0.40, 0.66, stretch(629, 0.3, 2.0, 2, 30))
    ck = joints(9, 626, 0.03, 0.02, 0.58)
    h = 0.42 * off + 0.16 * step + 0.10 * fr + 0.34 * unit(facets(14, 630, 0.06)) + 0.16 * fbm(627, 1.8, 6, 200) - 0.18 * lip - 0.32 * ck
    sheen = stretch(628, 0.16, 1.0, 10, 300)
    t = 0.5 + 0.12 * (step - 0.5) + 0.20 * (sheen - 0.5) + 0.08 * (off - 0.5) - 0.20 * lip - 0.3 * ck
    return blur(h, 0.7), t, 0.16


def space():
    c = craters(2600, 0.0035, 0.085, 641)
    f = faces(12, 642, 0.08, 0.3)
    d1, d2, i, _ = cells(420, 644, 0.05, 645)
    r = np.random.default_rng(646)
    clast = (r.random(420)[i] > 0.66) * sstep(0.03, 0.14, d2 - d1)               # (bits of other stone set in it)
    dust = sstep(0.35, 0.75, fbm(647, 2.2, 2, 14))
    h = 0.42 * f * (1 - 0.6 * dust) + 0.20 * fbm(648, 1.7, 5, 260) + 0.13 * clast + 1.0 * c
    t = 0.5 + 0.20 * clast * (r.random(420)[i] - 0.3) + 0.14 * (fbm(649, 2, 2, 20) - 0.5) + 0.12 * (fbm(650, 0.2, 120) - 0.5) + 0.9 * np.clip(c, -0.3, 0.12)
    return blur(h, 0.7), t, 0.20


def grain():
    _, _, i, v = cells(5200, 661, 0.01, 662)
    r = np.random.default_rng(663)
    t = r.normal(0, 0.5, (5200, 2))
    f = r.random(5200)[i] + (v * t[i]).sum(-1)
    c, _, _, _ = cells(700, 664, 0.03, 665)
    pit = sstep(0.36, 0.08, c) * sstep(0.4, 0.6, fbm(666, 1.5, 3, 20))
    h = 0.30 * unit(f) + 0.45 * fbm(667, 1.7, 4, 260) - 0.30 * pit
    k = r.random(5200)[i]
    return blur(h, 0.8), 0.5 + 0.26 * (k - 0.5) + 0.22 * (fbm(668, 1.0, 8, 300) - 0.5) - 0.18 * pit, 0.022


def lichen():
    r = np.random.default_rng(681)
    h = np.zeros((N, N))
    t = np.full((N, N), 0.5)
    for R in np.sort(0.012 * (1 - r.random(170)) ** -0.7)[::-1]:
        R = min(R, 0.15) * N
        m = int(R * 1.35) + 2
        cx, cy = r.integers(0, N, 2)
        gx, gy = np.meshgrid(np.arange(-m, m + 1), np.arange(-m, m + 1))
        yy, xx = (gy + cy) % N, (gx + cx) % N
        th = np.arctan2(gy, gx)
        lob = sum(np.sin(q * th + r.random() * 6.28) / q ** 0.8 for q in (3, 5, 9, 14, 23, 37))
        q = np.hypot(gx, gy) / R / (1 + 0.075 * lob)
        ray = 0.5 + 0.5 * np.sin(th * int(18 + R * 0.35) + 5 * lob + 3 * q)
        on = q < 1
        body = sstep(1.0, 0.90, q) * (0.55 + 0.30 * q ** 3 + 0.15 * ray * q)     # (thick at its growing rim, cracked in the middle)
        h[yy[on], xx[on]] = body[on]
        t[yy[on], xx[on]] = (0.42 + r.normal(0, 0.05) + 0.22 * q ** 4 + 0.05 * ray)[on]
    d1, d2, _, _ = cells(9000, 684, 0.01, 685)
    crz = np.exp(-((d2 - d1) / 0.10) ** 2)
    h = h * (1 - 0.35 * crz)
    return blur(h, 0.7), t - 0.12 * crz * (h > 0), 0.012


LAYERS = [granite, limestone, sandstone, basalt, schist, space, grain, lichen]


def make(k):
    h, tone, relief = LAYERS[k]()
    m = h * relief * N / SIZE[k]
    gx = (np.roll(m, -1, 1) - np.roll(m, 1, 1)) * 0.5
    gy = (np.roll(m, -1, 0) - np.roll(m, 1, 0)) * 0.5
    nz = 1 / np.sqrt(1 + gx * gx + gy * gy)
    if k == 7:
        hh = np.clip(h, 0, 1)
    else:
        lo, hi = np.percentile(h, [0.2, 99.8])
        hh = np.clip((h - lo) / (hi - lo), 0, 1)
        ao = 0.45 * np.clip(0.5 + (hh - blur(hh, 5)) * 1.1, 0, 1) + 0.55 * np.clip(0.5 + (hh - blur(hh, 24)) * 0.8, 0, 1)
        tone = tone * (0.45 + 1.1 * ao)
        tone = tone * 0.5 / tone.mean()
    px = np.stack([-gx * nz * 0.5 + 0.5, -gy * nz * 0.5 + 0.5, hh, np.clip(tone, 0, 1)], -1)
    return (px * 255 + 0.5).astype(np.uint8)


def lit(a):
    n = a[..., :2] / 127.5 - 1
    nz = np.sqrt(np.clip(1 - (n ** 2).sum(-1), 0.02, 1))
    l = np.clip(n[..., 0] * -0.55 + n[..., 1] * -0.5 + nz * 0.67, 0, 1) * 1.1 + 0.12
    return (np.clip(a[..., 3] / 255 * 1.1 * l, 0, 1) ** 0.8 * 255).astype(np.uint8)


def main():
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with ProcessPoolExecutor(5) as ex:
        ls = list(ex.map(make, range(len(LAYERS))))
    Image.fromarray(np.concatenate(ls, 0), "RGBA").save(OUT, compress_level=6)
    print(OUT, os.path.getsize(OUT) // 1024, "KB; lichen over", round(float((ls[7][..., 2] > 60).mean()), 2))
    for q in sys.argv[1:]:
        if q.startswith("--sheet="):
            Image.fromarray(np.concatenate([np.concatenate([lit(a) for a in ls[j:j + 4]], 1) for j in (0, 4)], 0)).resize((2400, 1200), Image.LANCZOS).save(q[8:])


if __name__ == "__main__":
    main()
