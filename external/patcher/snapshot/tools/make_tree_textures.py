#!/usr/bin/env python3
"""The trees' textures, made by code (no photographs), for shaders/world/flora.gdshaderinc: two texture arrays.

leaf_layers.png - what a leaf card shows, and the crown's clumps (LEAVES, the card's CARD_* type its layer):
  0 olive sprays, 1 oval leaves (oak, carob, shrubs), 2 broad lobed ones (plane, fig), 3 pine needles, 4 a cypress's
  fronds, 5 fir twigs, 8 a palm's frond, 10 blossom (almond: no leaves yet); and seamless foliage for the clumps: 6 leaves, 7 needles, 9 a cypress's. RG the normal's x and y, B the tone
  (0.5 the leaf's own colour; under 0.08 a twig), A the coverage (the seamless ones: how far out of the crown it stands).
  A card's foot is the picture's first row.
bark_layers.png - the bark run up each limb (BARKS): 0 ridged (oak), 1 gnarled (olive, dead wood), 2 plates (pines, fir),
  3 flaking patches (plane), 4 smooth (fig, carob), 5 a palm's scars, 6 strips (cypress). RG the normal, B the height,
  A the tone. Across: once round a limb SIZE m about; up the picture: up the limb.

    ~/.local/share/space-atrapos-art/venv/bin/python tools/make_tree_textures.py [--sheet=<png>]   (~30 s)
    then: godot --headless --path . --import
"""
import os
import sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt
import make_ground_textures as G
from make_ground_textures import N, X, Y, unit, blur, fbm, cells
from make_surface_textures import sstep, stretch, bark_ridged

DIR = os.path.join(G.ROOT, "assets/textures/trees")
SIZE = 1.4
SS = 2048           # (the leaves drawn at twice the size, then halved)


# --- Leaves ---------------------------------------------------------------------------------------------------------

class Sheet:
    """Leaves laid one over another: tone, slope, coverage - each casting a soft shade on those under it."""

    def __init__(self, seed, wrap=False):
        self.r = np.random.default_rng(seed)
        self.t = np.full((SS, SS), 0.5)
        self.n = np.zeros((SS, SS, 2))
        self.a = np.zeros((SS, SS))
        self.wrap = wrap

    def window(self, pts, pad):
        lo = np.floor((pts.min(0) - pad) * SS).astype(int)
        hi = np.ceil((pts.max(0) + pad) * SS).astype(int)
        if not self.wrap:
            lo, hi = np.clip(lo, 0, SS), np.clip(hi, 0, SS)
        if (hi <= lo).any():
            return None
        ix, iy = np.arange(lo[0], hi[0]), np.arange(lo[1], hi[1])
        gx, gy = np.meshgrid((ix + 0.5) / SS, (iy + 0.5) / SS)
        return np.ix_(iy % SS, ix % SS), gx, gy

    def lay(self, w, on, tone, slope, d, soft, level=1.0):
        """`on` where it covers, `d` how far outside it (units of `soft`): the shade it casts."""
        sh = np.exp(-(np.maximum(d, 0) / soft) ** 2) * 0.42
        self.t[w] = np.where(self.t[w] > 0.09, np.maximum(self.t[w] * (1 - sh), 0.10), self.t[w])
        self.t[w] = np.where(on, tone, self.t[w])
        self.n[w] = np.where(on[..., None], slope, self.n[w])
        self.a[w] = np.where(on, level, self.a[w])

    def twig(self, p, q, r0, r1):
        p, q = np.asarray(p, float), np.asarray(q, float)
        w = self.window(np.array([p, q]), 0.02)
        if w is None:
            return
        w, x, y = w
        ax = q - p
        L = np.hypot(*ax) + 1e-9
        ax /= L
        dx, dy = x - p[0], y - p[1]
        t = np.clip((dx * ax[0] + dy * ax[1]) / L, 0, 1)
        s = dx * ax[1] - dy * ax[0]
        d = np.hypot(dx - ax[0] * t * L, dy - ax[1] * t * L)
        rr = r0 + (r1 - r0) * t
        k = np.clip(s / rr, -1, 1)
        slope = np.stack([k * ax[1], -k * ax[0]], -1) * 0.8
        self.lay(w, d < rr, np.full_like(x, 0.03), slope, d - rr, 0.006)

    def leaf(self, at, ang, ln, wid, kind, level=1.0, shade=1.0):
        """One leaf from `at` along `ang`, `ln` long and `wid` half-wide: its midrib curving, folded along it, tilted
        its own way, veined, its edge paler."""
        r = self.r
        c, s = np.cos(ang), np.sin(ang)
        at = np.asarray(at, float)
        bend = r.normal(0, 0.16)
        end = at + ln * np.array([c, s])
        w = self.window(np.array([at, end]), wid * 1.3 + 0.012 + abs(bend) * ln * 0.3)
        if w is None:
            return
        w, x, y = w
        dx, dy = x - at[0], y - at[1]
        t = (dx * c + dy * s) / ln
        v = (-dx * s + dy * c) - bend * ln * t * (1 - t) * 1.6
        tc = np.clip(t, 0, 1)
        if kind == "lance":
            pr = np.sin(np.pi * tc ** 0.92) ** 0.8 * (1 - 0.15 * tc)
        elif kind == "oak":
            pr = np.sin(np.pi * tc ** 0.85) ** 0.62 * (1 + 0.13 * np.sin(tc * 34 + r.random() * 0.8) * sstep(0.1, 0.3, tc))
        elif kind == "petal":
            pr = np.sin(np.pi * tc ** 1.35) ** 0.55 * (1 - 0.25 * sstep(0.9, 1.0, tc) * (np.abs(v) < wid * 0.2))
        elif kind == "oval":
            pr = np.sin(np.pi * tc ** 0.88) ** 0.65
        else:
            pr = np.minimum(1.0, 2.6 * (1 - tc) + 0.15) * np.minimum(1, tc * 9 + 0.5)      # (a needle)
        q = v / np.maximum(wid * pr, 1e-5)
        on = (np.abs(q) < 1) & (t > 0) & (t < 1)
        d = np.hypot(np.maximum(np.abs(v) - wid * pr, 0), np.maximum(np.maximum(-t, t - 1), 0) * ln)
        fold = r.uniform(0.15, 0.5)
        tilt = r.normal(0, 0.24, 2)
        sv = np.sign(q) * fold + 0.35 * q
        su = 0.5 * (tc - 0.5) * r.uniform(0.2, 1.2)
        tone = np.clip(0.52 + r.normal(0, 0.085) + 0.05 * tc + 0.06 * tilt[0], 0.28, 0.80) * shade
        if kind == "petal":                    # (white at its rim, the flower's heart deep; hardly a vein)
            tone = tone * (0.52 + 0.62 * sstep(0.02, 0.5, tc)) * (1 - 0.05 * np.exp(-(q / 0.08) ** 2))
        elif kind != "needle":
            aq = np.abs(q)
            rib = np.exp(-(q / 0.10) ** 2)
            vein = np.exp(-(((tc * 7 - aq * 1.0) % 1.0 - 0.5) / 0.10) ** 2) * (1 - sstep(0.7, 1.0, aq))
            tone = tone * (1 + 0.24 * rib + 0.10 * vein - 0.07 * (q > 0)) + 0.045 * sstep(0.8, 1.0, aq)
            sv = sv - 0.25 * vein * np.sign(q)
        else:
            tone = tone * (1 + 0.22 * (q > 0) - 0.10)
        slope = np.stack([su * c - sv * s + tilt[0], su * s + sv * c + tilt[1]], -1)
        self.lay(w, on, np.clip(tone, 0.12, 1), slope, d, 0.010 if kind != "needle" else 0.005, level)

    def lobed(self, at, ang, R, level=1.0, shade=1.0):
        """A plane's or a fig's leaf: five pointed lobes round its stalk's end, a vein out along each."""
        r = self.r
        c, s = np.cos(ang), np.sin(ang)
        mid = np.asarray(at, float) + np.array([c, s]) * R * 0.45
        w = self.window(np.array([mid - R, mid + R]), 0.012)
        if w is None:
            return
        w, x, y = w
        dx, dy = x - mid[0], y - mid[1]
        u, v = dx * c + dy * s, (-dx * s + dy * c) / r.uniform(0.78, 1.0)
        q = np.hypot(u, v) / R
        th = np.arctan2(v, u)
        lobes = np.array([0.0, 0.92, -0.92, 1.92, -1.92])
        far = np.array([1.0, 0.92, 0.92, 0.62, 0.62]) * r.uniform(0.92, 1.06, 5)
        dl = np.abs((th[..., None] - lobes + np.pi) % (2 * np.pi) - np.pi)
        k = (far * np.clip(1 - dl / 0.62, 0, 1) ** 0.75).max(-1)
        edge = np.maximum(k, 0.42 * sstep(3.1, 2.6, np.abs(th))) * (1 + 0.05 * np.sin(th * 23 + r.random() * 6))
        on = q < edge
        d = np.maximum(q - edge, 0) * R
        near = dl.min(-1)
        rib = np.exp(-(near * q / 0.022) ** 2) * (q < 0.9)
        side = np.exp(-(((q * 7 - near * 2.6) % 1.0 - 0.5) / 0.09) ** 2) * (1 - sstep(0.5, 1.0, q / np.maximum(edge, 1e-3)))
        tilt = r.normal(0, 0.28, 2)
        sg = np.sign(np.sin((th - lobes[dl.argmin(-1)] + np.pi) % (2 * np.pi) - np.pi))
        fold = 0.32 * sg * (1 - np.exp(-(near * q / 0.10) ** 2))
        cup = q * 0.45 * r.uniform(-0.4, 1.0)
        a = th + ang
        slope = np.stack([np.cos(a) * cup - np.sin(a) * fold + tilt[0], np.sin(a) * cup + np.cos(a) * fold + tilt[1]], -1)
        tone = np.clip(0.52 + r.normal(0, 0.09) + 0.06 * tilt[0], 0.28, 0.80) * shade
        tone = tone * (1 + 0.24 * rib + 0.09 * side - 0.05 * sg) + 0.05 * sstep(0.85, 1.0, q / np.maximum(edge, 1e-3))
        self.lay(w, on, np.clip(tone, 0.12, 1), slope, d, 0.014, level)

    def out(self):
        if not self.wrap:                      # (a clear margin: nothing cut off square, nothing bleeding in from the far side)
            self.a[:, :10] = self.a[:, -10:] = self.a[-10:] = 0
        cov = (self.a > 0).astype(float)
        nz = np.sqrt(1 + (self.n ** 2).sum(-1))
        ch = np.stack([-self.n[..., 0] / nz * 0.5 + 0.5, -self.n[..., 1] / nz * 0.5 + 0.5, self.t], -1)
        half = lambda q: q.reshape(N, 2, N, 2, *q.shape[2:]).mean((1, 3))
        c2 = half(cov)
        ch = half(ch * cov[..., None]) / np.maximum(c2, 1e-6)[..., None]
        if (c2 <= 0).any():                    # (the gaps filled from the leaf nearest: no fringe in the mipmaps)
            i = distance_transform_edt(c2 <= 0, return_distances=False, return_indices=True)
            ch = ch[i[0], i[1]]
        px = np.concatenate([ch, half(self.a)[..., None]], -1)
        return np.clip(np.round(px * 255), 0, 255).astype(np.uint8)


def boughs(S, n, lean, ln, top=0.70, r0=0.0085):
    """A card's twigs: a stalk up its middle, `n` side twigs off it by turns: [points along each, its heading]."""
    r = S.r
    tw = []
    k = r.normal(0, 0.05)
    main = [np.array([0.5 + k * np.sin(t * 3.0), top * t]) for t in np.linspace(0, 1, 7)]
    tw.append((main, r0))
    for i in range(n):
        t = 0.02 + 0.84 * (i + 0.5) / n
        j = t * 6
        p = main[int(j)] + (main[min(int(j) + 1, 6)] - main[int(j)]) * (j % 1)
        sd = 1 if i % 2 else -1
        a = np.pi / 2 - sd * (lean + r.normal(0, 0.10))
        L = ln * (1 - 0.5 * t) * r.uniform(0.88, 1.08)
        pts = [p]
        for _ in range(4):
            pts.append(pts[-1] + np.array([np.cos(a), np.sin(a)]) * L / 4)
            a += sd * 0.13 + r.normal(0, 0.06)
        tw.append((pts, r0 * 0.6))
    return tw


def along(pts, t):
    j = min(t * (len(pts) - 1), len(pts) - 1 - 1e-6)
    a, b = pts[int(j)], pts[int(j) + 1]
    return a + (b - a) * (j % 1), np.arctan2(*(b - a)[::-1])


def draw_twigs(S, tw):
    for pts, r0 in tw:
        for i in range(len(pts) - 1):
            k = 1 - 0.7 * i / (len(pts) - 1)
            S.twig(pts[i], pts[i + 1], r0 * k, r0 * (k - 0.12))


def spray(seed, kind, n, lean, ln, per, size, wid, open_):
    S = Sheet(seed)
    r = S.r
    tw = boughs(S, n, lean, ln)
    todo = []
    for b, (pts, _) in enumerate(tw):
        m = per if b else int(per * 1.3)
        for i in range(m):
            t = (i + 0.6) / m if b else 0.14 + 0.86 * (i + 0.6) / m
            for sd in ((-1, 1) if kind == "lance" else ((-1,) if i % 2 else (1,))):
                todo.append((pts, min(t + r.normal(0, 0.03), 0.999), sd * (open_ * (1.1 - 0.45 * t)) + r.normal(0, 0.16), 1))
        todo.append((pts, 0.999, r.normal(0, 0.12), 1.05))
    # (the lower ones first, in the others' shade)
    for lay in (0, 1):
        for k in r.permutation(len(todo)):
            if (k % 2) != lay:
                continue
            pts, t, da, z = todo[k]
            p, a = along(pts, max(t, 0.02))
            sz = size * z * r.uniform(0.78, 1.15)
            if kind == "broad":
                L = sz * 0.5
                e = p + np.array([np.cos(a + da), np.sin(a + da)]) * L
                S.twig(p, e, 0.0026, 0.002)
                S.lobed(e, a + da * 0.8, sz, 1.0, 0.80 if lay == 0 else 1.0)
            else:
                S.leaf(p, a + da, sz, wid * r.uniform(0.85, 1.12), kind, 1.0, 0.80 if lay == 0 else 1.0)
        if lay == 0:
            draw_twigs(S, tw)
    return S.out()


def needles(seed):
    S = Sheet(seed)
    r = S.r
    tw = boughs(S, 7, 0.85, 0.46, 0.78, 0.010)
    draw_twigs(S, tw)
    todo = []
    for b, (pts, _) in enumerate(tw):
        for i in range(34 if b else 46):
            t = 0.20 + 0.80 * r.random() ** 0.7
            todo.append((pts, t))
    for k in r.permutation(len(todo)):
        pts, t = todo[k]
        p, a = along(pts, t)
        a0 = a + r.normal(0, 0.80)
        for j in range(2):                     # (needles in pairs, as a pine's)
            S.leaf(p, a0 + (j - 0.5) * r.uniform(0.05, 0.16), r.uniform(0.13, 0.22), 0.0032, "needle", 1.0, r.uniform(0.68, 1.08))
    return S.out()


def fronds(seed):
    """A cypress's: thin rounded branchlets, forking flat, covered in scales."""
    S = Sheet(seed)
    r = S.r

    def grow(p, a, L, w, depth, sh):
        n = max(int(L / 0.014), 2)
        pts = [np.asarray(p, float)]
        for _ in range(n):
            a += r.normal(0, 0.05)
            pts.append(pts[-1] + np.array([np.cos(a), np.sin(a)]) * L / n)
        if depth > 0:
            m = int(L / (0.036 if depth > 1 else 0.026))
            for i in range(m):
                t = (i + 0.7) / m
                q, aa = along(pts, min(t, 0.99))
                sd = 1 if i % 2 else -1
                grow(q, aa + sd * r.uniform(0.55, 0.85), L * (0.50 if depth > 1 else 0.36) * (1.1 - 0.6 * t) * r.uniform(0.8, 1.15), w * 0.86, depth - 1, sh * r.uniform(0.9, 1.1))
        for i in range(n):                     # (its scales: short leaves pressed along it)
            for sd in (-1, 1):
                S.leaf(pts[i], np.arctan2(*(pts[i + 1] - pts[i])[::-1]) + sd * 0.28, L / n * 1.9, w, "oval", 1.0, sh * (0.72 + 0.4 * i / n))

    for i, (x, a) in enumerate([(0.5, 1.95), (0.5, 1.2), (0.5, 1.57)]):
        grow((x, 0.0), a, 0.84 if i == 2 else 0.66, 0.0068, 2, 0.85 + 0.1 * i)
    return S.out()


def fir(seed):
    """A fir's twigs: short flat needles combed out either side."""
    S = Sheet(seed)
    r = S.r
    tw = boughs(S, 11, 0.95, 0.52, 0.88, 0.008)
    draw_twigs(S, tw)
    for b, (pts, _) in enumerate(tw[1:] + tw[:1]):
        m = 74 if b < len(tw) - 1 else 120
        for i in range(m):
            t = (i + 0.5) / m
            p, a = along(pts, t)
            sd = 1 if i % 2 else -1
            S.leaf(p, a + sd * r.uniform(0.75, 1.15), r.uniform(0.042, 0.058) * (1.1 - 0.5 * t ** 3), 0.0040, "needle", 1.0, r.uniform(0.78, 1.12))
    return S.out()


def blossom(seed):
    """A twig in flower before its leaves: five-petalled flowers thick along it, some half turned away, buds at its tips."""
    S = Sheet(seed)
    r = S.r
    tw = boughs(S, 10, 0.95, 0.52, 0.80, 0.0095)
    todo = [(pts, t) for b, (pts, _) in enumerate(tw) for t in np.linspace(0.12, 1.0, 11 if b else 15)]
    for lay in (0, 1):
        for k in r.permutation(len(todo)):
            if k % 2 != lay:
                continue
            p, a = along(todo[k][0], min(todo[k][1], 0.999))
            p = p + r.normal(0, 0.014, 2)
            R = 0.047 * r.uniform(0.82, 1.15)
            sh = 0.80 if lay == 0 else 1.0
            if r.random() < 0.14:
                S.leaf(p, a + r.normal(0, 0.8), R * 0.75, R * 0.3, "petal", 1.0, 0.72 * sh)
                continue
            sq, tu, a0 = r.uniform(0.55, 1.0), r.random() * 6.283, r.random() * 6.283     # (turned away: squashed along tu)
            for i in range(5):
                th = a0 + i * 1.2566
                d = np.array([np.cos(th), np.sin(th)])
                e = np.array([np.cos(tu), np.sin(tu)])
                d = d - e * (d @ e) * (1 - sq)
                S.leaf(p, np.arctan2(d[1], d[0]), R * np.hypot(*d), R * 0.42, "petal", 1.0, sh)
            for i in range(7):                 # (its threads)
                th = r.random() * 6.283
                q = p + np.array([np.cos(th), np.sin(th)]) * R * 0.34
                S.leaf(p, th, R * 0.36, 0.0016, "needle", 1.0, 0.55)
        if lay == 0:
            draw_twigs(S, tw)
    return S.out()


def mass(seed, kind):
    """Seamless foliage: four depths of leaves over the dark of the crown."""
    S = Sheet(seed, True)
    r = S.r
    S.t[:] = 0.13
    S.a[:] = 0.04
    for lay in range(4):
        lv = (0.25, 0.5, 0.75, 1.0)[lay]
        sh = (0.42, 0.62, 0.84, 1.0)[lay]
        if kind == "leaf":
            clump = fbm(seed + lay, 2.0, 3, 9)
            for _ in range((230, 210, 190, 150)[lay]):
                p = r.random(2)
                if clump[int(p[1] * N), int(p[0] * N)] < (0.0, 0.25, 0.42, 0.52)[lay]:
                    continue
                a = r.random() * 6.283
                for k in range(r.integers(2, 5)):
                    S.leaf(p, a + (k - 1.5) * 0.75 + r.normal(0, 0.2), r.uniform(0.06, 0.095), r.uniform(0.016, 0.024), "oval", lv, sh)
        elif kind == "scale":
            for _ in range((170, 160, 140, 110)[lay]):
                p = r.random(2)
                a0 = np.pi / 2 + r.normal(0, 0.45)
                for b in range(5):
                    a = a0 + (b - 2) * 0.33 + r.normal(0, 0.06)
                    q = p.copy()
                    for k in range(9 - abs(b - 2) * 2):
                        for sd in (-1, 1):
                            S.leaf(q, a + sd * 0.28, 0.022, 0.0058, "oval", lv, sh * r.uniform(0.8, 1.1) * (0.8 + 0.03 * k))
                        q = q + np.array([np.cos(a), np.sin(a)]) * 0.012
        else:
            for _ in range((60, 54, 46, 36)[lay]):
                p = r.random(2)
                a = r.random() * 6.283
                for k in range(34):
                    S.leaf(p, a + r.normal(0, 0.9), r.uniform(0.08, 0.14), 0.0030, "needle", lv, sh * r.uniform(0.75, 1.1))
    return S.out()


def palm_frond(seed):
    """A palm's whole frond, foot to tip: long leaflets off its rib, in a shallow V."""
    S = Sheet(seed)
    r = S.r
    for i in range(0, 20):
        S.twig((0.5, i / 20), (0.5, (i + 1) / 20), 0.012 * (1 - i / 24), 0.012 * (1 - (i + 1) / 24))
    m = 88
    for k in r.permutation(m * 2):
        i, sd = divmod(int(k), 2)
        t = 0.10 + 0.88 * (i + r.random() * 0.5) / m
        L = 0.50 * np.sin(np.pi * min(0.22 + t * 0.80, 1.0)) ** 0.7 * r.uniform(0.88, 1.04) + 0.03
        a = np.pi / 2 - (1 if sd else -1) * (1.12 - 0.62 * t + r.normal(0, 0.05))
        S.leaf((0.5, t), a, min(L, 0.49 / max(abs(np.cos(a)), 0.3)), 0.0062, "lance", 1.0, r.uniform(0.72, 1.12))
    return S.out()


LEAVES = [(spray, (401, "lance", 8, 0.85, 0.56, 9, 0.135, 0.0130, 0.75)), (spray, (411, "oak", 8, 0.92, 0.52, 9, 0.130, 0.030, 0.95)),
          (spray, (421, "broad", 6, 0.92, 0.44, 5, 0.130, 0.0, 1.0)), (needles, (431,)), (fronds, (441,)), (fir, (451,)),
          (mass, (461, "leaf")), (mass, (471, "needle")), (palm_frond, (481,)), (mass, (491, "scale")), (blossom, (501,))]


# --- Bark -----------------------------------------------------------------------------------------------------------

def oak():
    h, t, rel = bark_ridged()
    return h, 0.5 + (t - 0.5) * 0.8, 0.026


def gnarled():
    w = 0.05
    a = stretch(511, 6.0, 2.0, 4, 60, w, 518)
    b = np.abs(stretch(512, 10.0, 1.8, 7, 90, w, 518) - 0.5) * 2
    brk = sstep(0.0, 0.10, np.abs(fbm(519, 1.6, 12, 110) - 0.5) * 2)      # (its ridges broken across into small plates)
    fib = stretch(513, 14.0, 0.9, 20, 420, w, 518)
    d1, _, _, _ = cells(60, 514, 0.10, 515)
    hole = np.clip(1 - d1 * 2.6, 0, 1) ** 0.7 * sstep(0.62, 0.80, fbm(516, 2.0, 2, 14))
    h = 0.34 * a + 0.46 * sstep(0.0, 0.40, b) * (0.72 + 0.28 * brk) + 0.12 * fib + 0.10 * fbm(520, 0.8, 40) - 0.5 * hole
    t = 0.36 + 0.12 * a + 0.24 * sstep(0, 0.40, b) * (0.75 + 0.25 * brk) + 0.14 * (fib - 0.5) - 0.25 * hole + 0.22 * (fbm(517, 1.8, 2, 30) - 0.5)
    return blur(h, 0.7), t, 0.036


def plates():
    r = np.random.default_rng(521)
    n = 64
    p = r.random((n, 2))
    q = np.stack([(X + (fbm(522, 1.7, 3, 90) - 0.5) * 0.10).ravel() % 1, (Y + (fbm(523, 1.7, 3, 90) - 0.5) * 0.16).ravel() % 1], 1)
    s = np.array([1.0, 0.45])                  # (plates over twice as tall as wide)
    d, i = G.cKDTree(p * s, boxsize=s).query(q * s, k=2, workers=2)
    e = ((d[:, 1] - d[:, 0]) * np.sqrt(n / 0.45)).reshape(N, N)
    i = i[:, 0].reshape(N, N)
    up = sstep(0.03, 0.30, e)
    fl = np.clip(e * 3.2 + (fbm(524, 1.5, 4, 140) - 0.5) * 2.4 + 1.0, 0, 4.99)               # (scales lying on scales)
    flake = np.floor(fl) / 5
    lip = np.exp(-((fl % 1.0) / 0.10) ** 2)
    own = r.random(n)[i]
    h = up * (0.40 + 0.36 * blur(flake, 0.8) + 0.10 * own) + 0.10 * fbm(525, 0.7, 40) + 0.05 * stretch(527, 5.0, 1.0, 20, 300)
    t = 0.27 + up * (0.17 + 0.20 * flake + 0.12 * (own - 0.5)) - 0.07 * lip * up + 0.20 * (fbm(526, 0.9, 16) - 0.5)
    return blur(h, 0.6), t, 0.040


def flaking():
    """A plane's: thin plates fallen off in patches, pale where they last fell."""
    h = np.zeros((N, N))
    t = np.full((N, N), 0.62)
    for k, (cut, tone) in enumerate([(0.44, 0.52), (0.55, 0.40), (0.64, 0.30)]):
        f = fbm(531 + k, 2.3, 3, 60) * 0.85 + 0.15 * fbm(535 + k, 1.2, 12, 200)
        on = sstep(cut, cut + 0.012, f)
        rim = np.exp(-((f - cut) / 0.018) ** 2)
        h = h + 0.26 * on
        t = t * (1 - on) + tone * on - 0.07 * rim * (1 - on) + 0.05 * rim * on
    grain = fbm(538, 0.8, 30)
    dots = np.clip(1 - cells(1500, 539)[0] * 3.2, 0, 1)
    return blur(h + 0.10 * grain + 0.06 * dots, 0.8), t + 0.12 * (grain - 0.5) - 0.08 * dots, 0.010


def smooth():
    """A fig's or a carob's: a smooth grey skin, creased across, pored."""
    cr = stretch(541, 7.0, 1.6, 5, 200).T
    crease = sstep(0.30, 0.10, cr)
    d1, _, _, v = cells(420, 542)
    len_ = np.exp(-((v[..., 0] / 0.42) ** 2 + (v[..., 1] / 0.10) ** 2)) * (np.random.default_rng(543).random(420)[cells(420, 542)[2]] > 0.45)
    lump = fbm(544, 2.4, 2, 12)
    pat = sstep(0.52, 0.60, fbm(545, 1.9, 3, 90))
    h = 0.5 * lump - 0.22 * crease + 0.26 * len_ + 0.10 * fbm(546, 0.7, 50)
    t = 0.50 + 0.10 * pat - 0.16 * crease - 0.10 * len_ + 0.14 * (fbm(547, 1.2, 6) - 0.5)
    return blur(h, 0.8), t, 0.012


def palm():
    """A palm's: the stubs of its old fronds in a lattice up the trunk."""
    u, v = X * 6, Y * 12
    row = np.floor(v + 0.5 * np.abs(((u + 0.5 * (np.floor(v) % 2)) % 1) - 0.5))
    uu = (u + 0.5 * (row % 2) + (fbm(551, 1.8, 4, 60) - 0.5) * 0.25) % 1 - 0.5
    vv = (v + 0.5 * np.abs(uu) + (fbm(552, 1.8, 4, 60) - 0.5) * 0.25) % 1
    fib = stretch(553, 12.0, 0.9, 16, 420)
    lip = sstep(0.0, 0.12, vv) * (1 - 0.8 * vv)
    side = 1 - sstep(0.34, 0.50, np.abs(uu))
    h = lip * (0.35 + 0.65 * side) + 0.20 * fib * side
    t = 0.26 + 0.34 * lip * side + 0.26 * (fib - 0.5) + 0.12 * (fbm(554, 1.5, 3, 40) - 0.5)
    return blur(h, 0.8), t, 0.050


def strips():
    w = 0.05
    a = np.abs(stretch(561, 16.0, 1.9, 9, 90, w) - 0.5) * 2
    b = np.abs(stretch(562, 14.0, 1.6, 20, 200, w, 568) - 0.5) * 2
    fib = stretch(563, 22.0, 0.8, 30, 460, w, 568)
    f = sstep(0.0, 0.30, a) * (0.7 + 0.3 * sstep(0.0, 0.3, b))
    h = f * 0.75 + 0.22 * fib
    t = 0.32 + 0.24 * f + 0.24 * (fib - 0.5) + 0.18 * (fbm(564, 1.6, 2, 30) - 0.5)
    return blur(h, 0.6), t, 0.020


BARKS = [oak, gnarled, plates, flaking, smooth, palm, strips]


def bark(k):
    h, tone, relief = BARKS[k]()
    m = h * relief * N / SIZE
    gx = (np.roll(m, -1, 1) - np.roll(m, 1, 1)) * 0.5
    gy = (np.roll(m, -1, 0) - np.roll(m, 1, 0)) * 0.5
    nz = 1 / np.sqrt(1 + gx * gx + gy * gy)
    hh = unit(h)
    ao = np.clip(0.5 + (hh - blur(hh, 7)) * 0.7, 0, 1) * 0.5 + np.clip(0.5 + (hh - blur(hh, 26)) * 0.5, 0, 1) * 0.5
    tone = tone * (0.6 + 0.8 * ao)
    tone = np.clip(tone * 0.5 / tone.mean(), 0, 1)
    px = np.stack([-gx * nz * 0.5 + 0.5, -gy * nz * 0.5 + 0.5, hh, tone], -1)
    return np.clip(np.round(px * 255), 0, 255).astype(np.uint8)


def leaf_layer(k):
    f, a = LEAVES[k]
    return f(*a)


def lit(im, card):
    q = im[..., :2] / 127.5 - 1
    z = np.sqrt(np.clip(1 - (q ** 2).sum(-1), 0, 1))
    s = np.clip(q[..., 0] * -0.5 + q[..., 1] * (0.5 if card else -0.5) + z * 0.7, 0, 1)
    if card:
        t = im[..., 2:3] / 255.0
        c = np.where(t < 0.08, np.array([0.30, 0.22, 0.15]), np.array([0.36, 0.50, 0.20]) * t * 2) * (0.35 + s[..., None])
        a = im[..., 3:] / 255.0
        return (np.clip(c * a + (1 - a) * np.array([0.75, 0.82, 0.9]), 0, 1) * 255).astype(np.uint8)[::-1]
    c = np.array([0.52, 0.43, 0.34]) * (im[..., 3:] / 127.5) * (0.3 + s[..., None])
    return (np.clip(c, 0, 1) * 255).astype(np.uint8)


def main():
    os.makedirs(DIR, exist_ok=True)
    with ProcessPoolExecutor(5) as ex:
        a = [ex.submit(leaf_layer, k) for k in range(len(LEAVES))]
        b = [ex.submit(bark, k) for k in range(len(BARKS))]
        a, b = [q.result() for q in a], [q.result() for q in b]
    for name, ls in (("leaf_layers", a), ("bark_layers", b)):
        p = os.path.join(DIR, name + ".png")
        Image.fromarray(np.concatenate(ls, 0), "RGBA").save(p, compress_level=6)
        print(p, os.path.getsize(p) // 1024, "KB; covered", [round(float((q[..., 3] > 127).mean()), 2) for q in ls] if ls is a else "", "; tone", [round(float((q[..., 2] * 1.0)[q[..., 3] > 127].mean() / 255), 3) for q in ls])
    for q in sys.argv[1:]:
        if q.startswith("--sheet="):
            rows = [np.concatenate([lit(i, True) for i in a[:4]], 1), np.concatenate([lit(i, True) for i in a[4:8]], 1),
                    np.concatenate([lit(i, False) for i in b[:4]], 1), np.concatenate([lit(i, False) for i in b[5:]] + [lit(i, True) for i in a[8:]], 1)]
            Image.fromarray(np.concatenate(rows, 0)).resize((2048, 2048), Image.LANCZOS).save(q[8:])


if __name__ == "__main__":
    main()
