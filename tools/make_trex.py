#!/usr/bin/env python3
"""The tyrannosaur, one seamless skin traced from its reference sheet (external/refs/trex/refs/trex_sheet_clean.png - the
user's): its outlines give each part's sections (the trunk's top and belly from the side, its width from above and from
the front; the legs and arms row by row), the parts are one volume (each a field, melted into the next by a smooth
union), and the volume's surface is the mesh - no part stuck on another, no seam. Its colours are the sheet's own, laid
on from the side, from above and from the front in the rest pose (creature_skin.gdshader), the relief from the same.

    ~/.local/share/space-atrapos-art/venv/bin/python tools/make_trex.py [--sheet=<png>]    (~40 s)
    then: godot --headless --path . --import ; godot --headless --path . -s tools/bake_trex.gd
Writes assets/creatures/trex/skin.png + relief.png, and the mesh's numbers to ~/.cache/space-atrapos/trex.bin for
tools/bake_trex.gd, which saves assets/creatures/trex/trex.res.
Model space: metres, y up from the ground, forward -Z, its right +X; s = metres back from the snout's tip, z = s - 5.3.
"""
import os
import sys
import numpy as np
import cv2
from scipy.ndimage import gaussian_filter, gaussian_filter1d, distance_transform_edt
from skimage.measure import marching_cubes

ROOT = '/home/kilon/MEGA/Dimitris/godot/space-atrapos/'
REF = os.path.join(ROOT, "external/refs/trex/refs/trex_sheet_clean.png")
OUT = os.path.join(ROOT, "assets/creatures/trex")
BIN = os.path.expanduser("~/.cache/space-atrapos/trex.bin")
K = 12.2 / 1484.0          # m a pixel: the side view
X0, Y0 = 18.0, 698.5       # its snout's tip, its ground
KF = 0.0081                # ... the front view
XF = 1660.5
KT = 12.2 / 689.0          # ... from above
ZT, XT = 9.0, 1980.5
Z0 = 5.3
S = lambda px: (np.asarray(px, float) - X0) * K
Yp = lambda py: (Y0 - np.asarray(py, float)) * K

img = cv2.imread(REF)[:, :, ::-1].astype(np.float32) / 255.0
mask = (img.min(axis=2) < 0.86) | ((img.max(axis=2) - img.min(axis=2)) > 0.09)
mask = cv2.morphologyEx(mask.astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8)) > 0
smask = mask.copy()        # (the side view alone: the front view's claw reaches under the tail's tip)
smask[400:, 1460:] = False
smask[:, 1502:] = False


def curve(pts, col=1):
    p = np.array(pts, float)
    from scipy.interpolate import PchipInterpolator
    f = PchipInterpolator(p[:, 0], p[:, col])
    return lambda x: f(np.clip(x, p[0, 0], p[-1, 0]))


# --- the trunk (head, neck, body, tail): its top and belly at each station, from the side -------------------------------
cols = np.arange(19, 1501)
top = np.array([np.argmax(smask[60:700, x]) + 60 for x in cols], float)
bot = np.array([699 - np.argmax(smask[60:700, x][::-1]) for x in cols], float)
BELLY = [(300, 317), (320, 332), (340, 357), (360, 376), (390, 393), (410, 401), (440, 411), (480, 424), (520, 433), (560, 442),
         (600, 451), (640, 455), (680, 450), (720, 440), (750, 428), (790, 420), (800, 408), (830, 391)]
hide = (cols > 318) & (cols < 832)
bot[hide] = curve(BELLY)(cols[hide])
horn = (cols > 84) & (cols < 142)   # (the horns before the eyes stand at the sides: the middle under them)
top[horn] = np.interp(cols[horn], [84, 142], [161, 134])
raw = top.copy()
top = gaussian_filter1d(top, 1.3)
_b = np.clip((cols - 120) / 40.0, 0, 1)          # (past the brows its plates are forms of their own - scutes() -, the line under them smooth)
top = top * (1 - _b) + (gaussian_filter1d(raw, 9.0) + 1.5) * _b
bot = gaussian_filter1d(bot, 2.0)
s_of = S(cols)
TOP = lambda s: np.interp(s, s_of, Yp(top))
BOT = lambda s: np.interp(s, s_of, Yp(bot))
# half widths: [s, m], widest at (0 the belly .. 1 the back), squareness, how much narrower the back
WID = [(0.0, .15, .40, 2.5, .15), (0.06, .235, .38, 2.6, .2), (0.2, .295, .34, 2.7, .30), (0.45, .345, .32, 2.7, .42), (0.75, .40, .30, 2.8, .42),
       (0.95, .475, .30, 3.0, .26), (1.15, .535, .32, 3.0, .16), (1.45, .60, .36, 2.8, .16), (1.7, .625, .40, 2.6, .22), (2.0, .585, .44, 2.4, .30),
       (2.3, .575, .44, 2.2, .32), (2.7, .69, .42, 2.1, .34), (3.1, .86, .40, 2.1, .36), (3.6, .97, .40, 2.1, .36), (4.2, .98, .40, 2.1, .36),
       (4.8, .93, .42, 2.1, .34), (5.5, .84, .44, 2.1, .32), (6.2, .74, .47, 2.1, .30), (7.0, .66, .50, 2.1, .28), (8.0, .52, .52, 2.1, .25),
       (9.0, .39, .52, 2.0, .2), (10.0, .26, .52, 2.0, .15), (11.0, .145, .5, 2.0, .1), (11.7, .075, .5, 2.0, .05), (12.2, .02, .5, 2.0, 0)]
W, MID, EXP, TAP = (curve(WID, c) for c in (1, 2, 3, 4))
# the mouth: the lips' line from the side, and how far apart they stand
LIP = [(18, 243), (40, 246), (60, 250), (80, 251), (100, 247), (120, 235), (140, 225.5), (160, 224), (180, 222), (200, 212), (215, 207.5), (245, 208)]
LIPY = curve([(float(S(a)), float(Yp(b))) for a, b in LIP])
MOUTH_END = 1.52
# a leg, row by row (the near one): y -> front, back (side view, px), from the front: outer, inner (px off its middle)
LEG = [(196, 660, 725, 40, 62), (215, 628, 768, 42, 92), (240, 606, 788, 45, 108), (270, 592, 798, 50, 121), (300, 588, 799, 53, 129), (330, 587, 790, 56, 132), (360, 590, 774, 58, 131),
       (385, 596, 757, 60, 131), (400, 600, 748, 58, 133), (415, 606, 750, 52, 137), (430, 614, 753, 44, 139), (450, 626, 754, 42, 138), (470, 640, 754.5, 46, 134), (490, 657, 757, 54, 126),
       (505, 679, 762, 61, 120), (520, 698, 774, 65, 116), (535, 711, 784, 64, 117), (552, 719, 788, 60, 122), (570, 723, 786, 61, 122),
       (590, 724.5, 781, 63, 119), (610, 723.5, 779, 65, 118), (630, 720, 779, 64, 120), (650, 712, 781, 61, 123), (665, 704, 784, 58, 126), (680, 700, 785, 57, 127), (698, 702, 779, 60, 124)]
LF, LB, LI, LO = (curve([(r[0],) + r[1:] for r in LEG], c) for c in (1, 2, 3, 4))
# the toes: points [side px, side py, off the middle (front px), radius (m)] to the claw's root; the claws after
TOES = [
    [(735, 655, 96, .155), (705, 668, 97, .150), (680, 676, 97, .140), (662, 681, 98, .125), (650, 684, 98, .105)],      # the middle one
    [(745, 660, 112, .145), (725, 672, 130, .140), (708, 680, 144, .125), (700, 684, 152, .105)],                          # the outer one
    [(745, 660, 82, .140), (722, 673, 66, .135), (702, 681, 56, .120), (690, 684, 50, .100)]]                              # the inner one
CLAWS = [[(661, 678, 98, .075), (648, 677, 98, .073), (640, 683, 98, .052), (636, 691, 98, .026), (635, 697, 98, .008)],
         [(711, 678, 149, .072), (699, 677, 158, .070), (692, 684, 165, .048), (689, 691, 170, .024), (688, 697, 172, .008)],
         [(700, 679, 54, .070), (689, 678, 46, .068), (681, 684, 40, .046), (677, 691, 36, .023), (676, 697, 35, .008)],
         [(762, 622, 62, .05), (756, 634, 57, .045), (752, 645, 54, .028), (750, 655, 52, .008)]]                          # the small inner one
DEW = [(764, 590, 72, .085), (763, 608, 66, .075), (761, 624, 62, .06)]
ARM = [(404, 322, 72, .21), (404, 345, 80, .165), (410, 365, 83, .115), (412, 380, 81, .095), (398, 393, 77, .082), (385, 406, 74, .07), (380, 420, 71, .062), (381, 428, 70, .055)]
FINGERS = [[(381, 424, 73, .045), (380, 433, 75, .042)], [(384, 422, 62, .042), (387, 431, 58, .038)]]
ACLAWS = [[(379, 432, 75, .040), (381, 440, 73, .031), (387, 447, 70, .019), (395, 451, 67, .005)], [(387, 430, 58, .036), (390, 438, 55, .027), (396, 443, 52, .016), (403, 445, 50, .005)]]


def pt(p):
    return np.array([p[2] * KF, float(Yp(p[1])), float(S(p[0])) - Z0]), p[3]


# --- the volume: one half (x >= 0), mirrored ---------------------------------------------------------------------------
def spaced(a, b, fine):   # an axis stepped by `fine`(at)
    out = [a]
    while out[-1] < b:
        out.append(out[-1] + fine(out[-1]))
    return np.array(out, np.float32)


zs = spaced(-Z0 - .06, 7.0, lambda z: .020 if z < -3.3 else (.034 if z < -1.6 else (.030 if z < 1.2 else .05)))
ys = spaced(-.03, 5.1, lambda y: .024 if y < .75 else (.036 if y < 2.9 else .026))
xs = spaced(-.06, 1.55, lambda x: .027)
X, Y, Z = np.meshgrid(xs, ys, zs, indexing="ij")
AX = np.abs(X)


def smin(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def trunk():
    s = zs + Z0
    t, b = TOP(s), BOT(s)
    w, mid, e, tap = W(s), MID(s), EXP(s), TAP(s)
    yc = b + (t - b) * mid
    up = Y - yc
    h = np.where(up > 0, t - yc, yc - b)
    v = np.abs(up) / np.maximum(h, .01)
    ww = w * (1 - tap * np.clip(np.where(up > 0, v, 0), 0, 1))
    tuck = np.where(Y < LIPY(s), .10 * np.clip((1.15 - s) / .35, 0, 1), 0)   # (the lower jaw inside the upper lip)
    ww = ww * (1 - tuck)
    q = ((AX / np.maximum(ww, .01)) ** e + v ** e) ** (1 / e)
    d = (q - 1) * np.minimum(np.maximum(w, .015), np.maximum((t - b) * .5, .015))
    end = np.where(s < S(19), S(19) - s, np.where(s > 12.19, s - 12.19, -9.0))
    return np.maximum(d, end).astype(np.float32)


def leg():
    py = Y0 - Y[0, :, 0] / K
    f, b, i, o = S(LF(py)) - Z0, S(LB(py)) - Z0, LI(py) * KF, LO(py) * KF
    zc, zr, xc, xr = (f + b) / 2, (b - f) / 2, (i + o) / 2, (o - i) / 2
    r = lambda a: a[None, :, None]
    q = ((np.abs(X - r(xc)) / r(xr)) ** 2.15 + (np.abs(Z - r(zc)) / r(zr)) ** 2.15) ** (1 / 2.15)
    d = (q - 1) * r(np.minimum(xr, zr))
    return np.maximum(d, Y - float(Yp(200))).astype(np.float32)


def chain(pts, k=.03):
    d = np.full(X.shape, 9.0, np.float32)
    P = [pt(p) for p in pts]
    for (a, ra), (b, rb) in zip(P[:-1], P[1:]):
        m, M = np.minimum(a, b) - .5, np.maximum(a, b) + .5
        sl = tuple(slice(np.searchsorted(ax, lo), np.searchsorted(ax, hi) + 1) for ax, lo, hi in zip((xs, ys, zs), m, M))
        x, y, z = X[sl], Y[sl], Z[sl]
        ab = b - a
        t = np.clip(((x - a[0]) * ab[0] + (y - a[1]) * ab[1] + (z - a[2]) * ab[2]) / ab.dot(ab), 0, 1)
        q = np.sqrt((x - a[0] - t * ab[0]) ** 2 + (y - a[1] - t * ab[1]) ** 2 + (z - a[2] - t * ab[2]) ** 2) - (ra + (rb - ra) * t)
        d[sl] = smin(d[sl], q.astype(np.float32), k)
    return d


def ell(c, r):
    q = np.sqrt((((AX if c[0] > 0 else X) - c[0]) / r[0]) ** 2 + ((Y - c[1]) / r[1]) ** 2 + ((Z - c[2]) / r[2]) ** 2)
    return ((q - 1) * min(r)).astype(np.float32)


body = trunk()
# the face's forms: the brows' ridge, the cheek's muscle, the eye's socket and ball, the hollow before it
P3 = lambda px, py, x: (x, float(Yp(py)), float(S(px)) - Z0)
s3 = Z + Z0


def bump(F, c, r, k):   # a small ellipsoid melted into `F`, worked only round it
    m = [slice(np.searchsorted(ax, q - e * 2.2 - k), np.searchsorted(ax, q + e * 2.2 + k) + 1) for ax, q, e in zip((xs, ys, zs), c, r)]
    m = tuple(m)
    q = np.sqrt(((X[m] - c[0]) / r[0]) ** 2 + ((Y[m] - c[1]) / r[1]) ** 2 + ((Z[m] - c[2]) / r[2]) ** 2)
    F[m] = smin(F[m], ((q - 1) * min(r)).astype(np.float32), k)


def along(pts, step):   # points `step` apart along a line
    p = np.array(pts, float)
    a = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p[:, :3], axis=0), axis=1))])
    at_ = np.arange(0, a[-1], step)
    return np.stack([np.interp(at_, a, p[:, q]) for q in range(p.shape[1])], 1)


body = smin(body, ell(P3(205, 235, .46), (.17, .28, .28)), .14)
body = -smin(-body, ell(P3(153, 168, .53), (.155, .125, .15)), .05)      # the eye's socket, deep under its brow
body = -smin(-body, ell(P3(100, 197, .50), (.135, .15, .24)), .07)       # the hollow before it
body = -smin(-body, ell(P3(122, 175, .50), (.165, .085, .20)), .06)      # (open ahead: it looks forward)
body = -smin(-body, ell(P3(195, 163, .67), (.09, .15, .13)), .06)
body = smin(body, ell(P3(152, 165, .33), (.085, .064, .068)), .012)
# the brow: a low rope of knobs from the snout up over the eye, and the arch behind it
BROW = [P3(67, 180, .15) + (.030,), P3(97, 163, .22) + (.040,), P3(120, 152, .285) + (.048,), P3(137, 143, .335) + (.056,), P3(155, 136, .375) + (.058,), P3(167, 134, .395) + (.048,)]
ARCH = [P3(176, 139, .40) + (.040,), P3(195, 134, .41) + (.044,), P3(212, 141, .425) + (.044,), P3(225, 154, .44) + (.036,)]
for q in np.concatenate([along(BROW, .078), along(ARCH, .07)]):
    bump(body, q[:3], (q[3] * 1.2, q[3] * 1.05, q[3] * .8), .010)
for px_, x_ in ((60, 0), (72, .045), (72, -.045), (84, 0), (95, .05), (95, -.05), (106, 0)):   # (the lumps down its nose)
    bump(body, P3(px_, float(np.interp(px_, cols, top)) + 1, x_), (.042, .026, .045), .02)
body = -smin(-body, ell(P3(37, 207, .27), (.05, .03, .055)), .015)


def crown(s, x):   # how high its back is at `s`, `x` off the middle
    tp_, bt, w_, e_ = float(TOP(s)), float(BOT(s)), float(W(s)), float(EXP(s))
    yc = bt + (tp_ - bt) * float(MID(s))
    v = 1.0
    for _ in range(12):
        v = max(1 - (min(abs(x) / (w_ * (1 - float(TAP(s)) * v)), .98)) ** e_, 0) ** (1 / e_)
    return yc + (tp_ - yc) * v


# its plates: a row down the middle and two at each side, from the crown to the tail
s = .98
k_ = 0
while s < 10.6:
    g = float(np.interp(s, [.98, 1.5, 2.6, 4.5, 7.0, 10.6], [.75, 1.0, 1.05, 1.1, .85, .35]))
    for row, (x_, hh, wd) in enumerate(((0, .027, .070), (.155, .023, .070), (.31, .016, .066))):
        x = x_ * g * (1 if s > 1.6 else .8)
        sz = s + (.075 * g if row % 2 else 0)
        if x > float(W(sz)) * .50:
            continue
        v_ = 1 + .16 * np.sin(k_ * 2.4 + row * 1.7)
        c = (x, crown(sz, x) - .004 - .02 * row / 2, sz - Z0)
        for m_ in ((1,) if row == 0 else (1, -1)):
            bump(body, (c[0] * m_, c[1], c[2]), (wd * g * v_, hh * g ** .5 * v_ + .006, .080 * g), .030)
    s += .150 * g
    k_ += 1
legd = leg()
foot = np.minimum.reduce([chain(t, .05) for t in TOES])
foot = np.maximum(smin(foot, chain(DEW), .05), -Y - .001)
legd = smin(legd, foot, .06)
armd = chain(ARM, .05)
for f in FINGERS:
    armd = smin(armd, chain(f), .025)
clawd = np.minimum.reduce([chain(c, .015) for c in CLAWS + ACLAWS])
clawd = np.maximum(clawd, -Y - .001)
legd = np.maximum(legd, -Y)
flesh = smin(smin(body, legd, .16), armd, .10)
# the mouth, cut into it: the gap between the lips, and the room behind them
lip = LIPY(zs + Z0)[None, None, :]
s1 = (zs + Z0)[None, None, :]
gap = np.interp(zs + Z0, [0, .1, .7, .95, 1.2, MOUTH_END], [.022, .026, .026, .022, .020, .018])[None, None, :]
slot = np.maximum(np.abs(Y - lip + gap * .5) - gap * .5, s1 - MOUTH_END)
wi = W(zs + Z0)[None, None, :]
hr = np.clip((1.62 - s1) / .5, 0, 1) ** .5 * np.clip((s1 - .10) / .15, 0, 1) ** .5
room = (np.sqrt((AX / np.maximum(wi - .115, .02)) ** 2 + ((Y - lip) / np.maximum(.125 * hr, .004)) ** 2) - 1) * .1
room = np.where((s1 < .10) | (s1 > 1.62), 1.0, room)
tongue = np.maximum(np.sqrt((AX / (wi * .52)) ** 2 + ((Y - lip + .065) / .075) ** 2) - 1, np.maximum(.17 - s1, s1 - 1.5)) * .055
mouth = np.maximum(np.minimum(slot, room), -tongue)
whole = np.maximum(flesh, -mouth)
# the teeth: cones of their own along both lips, uneven, rooted in the gums: [s, upper?, length, radius]
rng = np.random.default_rng(7)
TEETH = [(.062, True, .055, .014, .035), (.072, True, .065, .015, .095), (.13, False, .05, .014, .06)]   # (the front ones: how far aside too)
s = .115
while s < .82:
    L = rng.uniform(.055, .105) * np.interp(s, [0, .45, .7, 1.0], [.85, 1.1, .8, .4])
    TEETH.append((s, True, L, .0125 + L * .05))
    if s > .16:
        TEETH.append((s + .03, False, L * .7, .013))
    s += rng.uniform(.048, .072)


def cone(s, up, L, r, x=None):   # (points, normals, triangles: three rings and a tip, leaning back)
    y = float(LIPY(s)) + (.012 if up else -.075)
    x = max(float(W(s)) * (.94 if up else .82) - (.02 if up else .03), .03) if x is None else x
    lean = np.array([-.10 * x, 0, .22])
    P, N = [], []
    for t_, k in ((-.4, 1.0), (.25, .95), (.65, .62)):
        for a in range(6):
            an = a * np.pi / 3
            d = np.array([np.cos(an) * .8, 0, np.sin(an)])
            P.append(np.array([x, y, s - Z0]) + lean * L * max(t_, 0) ** 2 + d * r * k + np.array([0, (-1 if up else 1) * L * t_, 0]))
            N.append(d + np.array([0, (-.3 if up else .3), 0]))
    P.append(np.array([x, y + (-L if up else L), s - Z0]) + lean * L)
    N.append(np.array([0, -1.0 if up else 1.0, 0]))
    F = [f for q in range(2) for a in range(6) for f in ((q * 6 + a, q * 6 + (a + 1) % 6, q * 6 + 6 + a), (q * 6 + (a + 1) % 6, q * 6 + 6 + (a + 1) % 6, q * 6 + 6 + a))]
    F += [(12 + a, 12 + (a + 1) % 6, 18) for a in range(6)]
    return np.array(P), np.array(N), np.array(F)


# --- the surface -------------------------------------------------------------------------------------------------------
full = np.minimum(whole, clawd)
i0 = int(np.argmin(np.abs(xs)))
full = np.minimum(full, 1.0)
v, f, _, _ = marching_cubes(full, 0.0)
co = np.stack([np.interp(v[:, k], np.arange(len(ax)), ax) for k, ax in enumerate((xs, ys, zs))], 1)


def at(F, v):
    from scipy.ndimage import map_coordinates
    return map_coordinates(F, v.T, order=1, mode="nearest")


gx, gy, gz = np.gradient(gaussian_filter(full, .7), xs, ys, zs)
n = np.stack([at(g, v) for g in (gx, gy, gz)], 1)
# (the half over the middle kept, mirrored)
cent = co[f].mean(axis=1)
f = f[cent[:, 0] > 0]
use = np.unique(f)
re = -np.ones(len(co), int)
re[use] = np.arange(len(use))
f = re[f]
co, n, v = co[use], n[use], v[use]
edge = co[:, 0] < .028
co[edge & (co[:, 0] < .0135), 0] = 0
n[co[:, 0] == 0, 0] = 0
co[:, 0] = np.maximum(co[:, 0], 0)
n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
# its parts: 0 skin, 1 a claw, 2 a tooth, 3 the mouth's inside
fl, cl, bo, le, ar = (at(F, v) for F in (flesh, clawd, body, legd, armd))
part = np.zeros(len(co))
part[(cl < .012) & (fl > -.004)] = 1
part[fl < -.02] = 3
part[(cl < .012) & (fl > .01)] = 1

# --- its bones' hold (cosmos_trex.gd's BONES order) --------------------------------------------------------------------
NB = 24
sw = co[:, 2] + Z0
ss = lambda a, b, x: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))
SPANS = [(5, 0.0), (4, 1.95), (3, 2.35), (2, 2.85), (1, 3.5), (0, 4.5), (7, 6.5), (8, 7.6), (9, 8.7), (10, 9.8), (11, 10.9)]


def spine(x, spans, soft):
    w = np.zeros((len(x), NB))
    prev = np.ones(len(x))
    for (b, fr), (b2, to) in zip(spans, spans[1:] + [(None, 1e9)]):
        nxt = ss(to - soft, to + soft, x) if b2 is not None else np.zeros(len(x))
        w[:, b] += prev * (1 - nxt)
        prev = prev * nxt
    return w


wb = spine(sw, SPANS, .26)
wb = spine(sw, SPANS, .26)
under = LIPY(sw) - gap.ravel()[np.clip(np.searchsorted(zs, co[:, 2]), 0, len(zs) - 1)] * .5 - co[:, 1]   # (how far under the lips' line)
jaw = ss(-.03, .03, under) * (1 - ss(1.30, 1.95, sw + .25 * np.clip(-under, 0, 1))) if True else 0
jaw = np.where(sw < 1.35, (under > 0).astype(float), jaw)
wb[:, 6] = wb[:, 5] * jaw
wb[:, 5] *= 1 - jaw
JL = [(np.array([float(Yp(300)), float(S(690)) - Z0])), np.array([float(Yp(440)), float(S(652)) - Z0]), np.array([float(Yp(548)), float(S(760)) - Z0]), np.array([.21, float(S(745)) - Z0])]
q = co[:, 1:]
best, along, acc, marks = np.full(len(co), 9e9), np.zeros(len(co)), 0.0, []
for i in range(3):
    a, b = JL[i], JL[i + 1]
    L = np.linalg.norm(b - a)
    t = (q - a) @ (b - a) / L ** 2
    tc = np.minimum(t, 1) if i == 0 else (np.maximum(t, 0) if i == 2 else np.clip(t, 0, 1))
    d = np.linalg.norm(q - (a + tc[:, None] * (b - a)), axis=1)
    hit = d < best
    best[hit], along[hit] = d[hit], (acc + tc * L)[hit]
    acc += L
    marks.append(acc)
wl = np.zeros((len(co), NB))
wl[:, [16, 17, 18, 19]] = spine(along, [(16, -99.0), (17, marks[0]), (18, marks[1]), (19, marks[2] - .08)], .20)[:, [16, 17, 18, 19]]
ins = (1 - ss(-.5, .2, along)) * .8
wl *= (1 - ins)[:, None]
wl[:, 0] += ins
wa = np.zeros((len(co), NB))
fo = 1 - ss(2.52, 2.76, co[:, 1])
wa[:, 23], wa[:, 22] = fo, 1 - fo
ins = ss(2.85, 3.12, co[:, 1]) * .85
wa *= (1 - ins)[:, None]
wa[:, 2] += ins
kl = ss(-.10, .16, bo - le) * (co[:, 1] < 4.0)
kl = np.where(co[:, 1] < 1.9, 1.0, kl)
ka = ss(-.05, .08, bo - ar) * ((sw < 3.9) & (sw > 2.6) & (co[:, 1] < 3.3))
w = wb * (1 - kl)[:, None] + wl * kl[:, None]
w = w * (1 - ka)[:, None] + wa * ka[:, None]
arm_side = ka > .5
# (the weights melted along the skin: no crease where the leg leaves the body)
from scipy.sparse import coo_matrix
E = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
E = np.concatenate([E, E[:, ::-1]])
A = coo_matrix((np.ones(len(E)), (E[:, 0], E[:, 1])), shape=(len(co),) * 2).tocsr()
A.data[:] = 1
deg = np.asarray(A.sum(1)).ravel()[:, None]
soft = ((sw > 1.45) & (part == 0))[:, None]
for _ in range(14):
    w = np.where(soft, .5 * w + .5 * (A @ w) / deg, w)


def mirror(w):
    m = w.copy()
    m[:, 12:16], m[:, 16:20] = w[:, 16:20], w[:, 12:16]
    m[:, 20:22], m[:, 22:24] = w[:, 22:24], w[:, 20:22]
    return m


for up, tooth in ((q[1], q) for q in TEETH):
    tp_, tn, tf = cone(*tooth)
    f = np.concatenate([f, tf + len(co)])
    co, n = np.concatenate([co, tp_]), np.concatenate([n, tn / np.linalg.norm(tn, axis=1, keepdims=True)])
    k = len(tp_)
    ww = np.zeros((k, NB))
    ww[:, 5 if up else 6] = 1
    w = np.concatenate([w, ww])
    part = np.concatenate([part, np.full(k, 2.0)])
    arm_side, kl = np.concatenate([arm_side, np.zeros(k, bool)]), np.concatenate([kl, np.zeros(k)])
mid = co[:, 0] == 0
mw = mirror(w)
w[mid] = (w[mid] + mw[mid]) / 2
idx = np.arange(len(co))
new = np.where(mid, idx, -1)
new[~mid] = len(co) + np.arange((~mid).sum())
co2 = np.concatenate([co, co[~mid] * [-1, 1, 1]])
n2 = np.concatenate([n, n[~mid] * [-1, 1, 1]])
w2 = np.concatenate([w, mirror(w)[~mid]])
part2 = np.concatenate([part, part[~mid]])
arm2 = np.concatenate([arm_side, arm_side[~mid]])
kl2 = np.concatenate([kl, kl[~mid]])
f2 = np.concatenate([f, new[f][:, ::-1]])
o4 = np.argsort(-w2, 1)[:, :4]
w4 = np.take_along_axis(w2, o4, 1)
w4 /= w4.sum(1, keepdims=True)
# (wound for Godot: clockwise from outside)
P = co2[f2]
fn = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
bad = (fn * n2[f2].sum(1)).sum(1) > 0
f2[bad] = f2[bad][:, ::-1]
area = np.linalg.norm(fn, axis=1)
f2 = f2[area > 1e-9]
os.makedirs(os.path.dirname(BIN), exist_ok=True)
with open(BIN, "wb") as fh:
    np.array([len(co2), len(f2)], np.int32).tofile(fh)
    for a, t in ((co2, np.float32), (n2, np.float32), (np.stack([part2, np.where(arm2, 1.0, 0.0), kl2], 1), np.float32), (o4, np.int32), (w4, np.float32), (f2, np.int32)):
        a.astype(t).tofile(fh)
print("mesh: %d points, %d triangles; box %s %s" % (len(co2), len(f2), co2.min(0).round(2), co2.max(0).round(2)))

# --- the skin: the sheet's own colours, the ground round each view filled from its edge ---------------------------------
AW, AH = 3072, 2560


def filled(im, m):
    m = cv2.erode(m.astype(np.uint8), np.ones((3, 3), np.uint8), iterations=2) > 0
    ind = distance_transform_edt(~m, return_distances=False, return_indices=True)
    o = im[ind[0], ind[1]]
    b = cv2.GaussianBlur(o, (0, 0), 5)
    return np.where(m[..., None], o, b)


def big(im, w, h):
    o = cv2.resize(im, (w, h), interpolation=cv2.INTER_LANCZOS4)
    return np.clip(o + .55 * (o - cv2.GaussianBlur(o, (0, 0), 1.6)), 0, 1)


side = filled(img, smask)
sideb = img.copy()          # (the body's own, the arm and the leg off it)
off = np.zeros(mask.shape, np.float32)
cv2.fillPoly(off, [np.array([(376, 346), (400, 338), (428, 342), (430, 392), (402, 460), (366, 460), (362, 420), (376, 385)])], 1)
off = cv2.GaussianBlur(off, (0, 0), 3)[..., None]
sideb = sideb * (1 - off) + np.roll(img, -62, axis=1) * off   # (the flank's own folds behind it over its place)
mb = smask.copy()
for x in range(318, 832):
    mb[int(curve(BELLY)(x)):, x] = False
sideb = filled(sideb, mb)
atlas = np.zeros((AH, AW, 3), np.float32)
atlas[0:1240, 0:3000] = big(side[90:710, 10:1510], 3000, 1240)
tm = mask[0:710, 1880:2080]
tp = filled(img[0:710, 1880:2080], tm)
tp = np.transpose(tp, (1, 0, 2))      # (u: back along it, v: across)
atlas[1250:1650, 0:1420] = big(tp, 1420, 400)
_nm = np.zeros(img.shape[:2], np.uint8)   # (its nostrils are the side view's: the front view's painted over)
for nx in (1647, 1676):
    cv2.ellipse(_nm, (nx, 190), (7, 12), 0, 0, 360, 1, -1)
img = np.where(cv2.GaussianBlur(_nm.astype(np.float32), (0, 0), 1.5)[..., None] > .05, cv2.inpaint((img * 255).astype(np.uint8), cv2.dilate(_nm, np.ones((3, 3), np.uint8)), 5, cv2.INPAINT_TELEA).astype(np.float32) / 255, img)
fr = filled(img[70:710, 1480:1841], mask[70:710, 1480:1841])
# (the front view's heights set to the side's: the crown, the eye, the nostril, the lips, the chin, the belly, the ground)
SY = [90, 98, 165, 207, 245, 277, 455, 600, 710]
FY = [80, 88, 144, 187, 232, 262, 450, 600, 710]
yy = np.interp(np.arange(90, 710), SY, FY) - 70
mx, my = np.meshgrid(np.arange(361, dtype=np.float32), yy.astype(np.float32))
fr = cv2.remap(fr.astype(np.float32), mx, my, cv2.INTER_LANCZOS4)
atlas[1250:2490, 1560:2282] = big(np.clip(fr, 0, 1), 722, 1240)
atlas[1700:2320, 0:1500] = np.clip(sideb[90:710, 10:1510], 0, 1)
lum = atlas.mean(2)
hgt = np.zeros_like(lum)
for y0, y1, x0, x1, k in ((0, 1240, 0, 3000, 2.0), (1250, 1650, 0, 1420, 2.0), (1250, 2490, 1560, 2282, 2.0), (1700, 2320, 0, 1500, 1.0)):
    l = lum[y0:y1, x0:x1]
    loc = np.sqrt(gaussian_filter((l - gaussian_filter(l, 7 * k)) ** 2, 12 * k)) + .02
    h = (gaussian_filter(l, .5 * k) - gaussian_filter(l, 5 * k)) / loc
    hgt[y0:y1, x0:x1] = np.tanh(h * .7)
    # (its own shade taken off a little: the game lights it)
    sh = gaussian_filter(l, 30 * k)
    atlas[y0:y1, x0:x1] *= (np.clip(sh.mean() / (sh + .02), .75, 1.35) ** .12)[..., None]
# RG: the slope along u and v; B the height; A how wet
gy, gx = np.gradient(hgt)
rel = np.stack([np.clip(.5 + gx * 1.1, 0, 1), np.clip(.5 + gy * 1.1, 0, 1), .5 + .5 * hgt], 2)
os.makedirs(OUT, exist_ok=True)
cv2.imwrite(os.path.join(OUT, "skin.png"), (np.clip(atlas, 0, 1)[:, :, ::-1] * 255).astype(np.uint8))
cv2.imwrite(os.path.join(OUT, "relief.png"), (rel[:, :, ::-1] * 255).astype(np.uint8))
