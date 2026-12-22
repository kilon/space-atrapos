#!/usr/bin/env python3
"""The great nebulae's maps (shaders/world/nebula.gdshaderinc): the four reference pictures (external/images/nebula_refs -
a remnant, a planetary nebula, a nursery, a galaxy) with the sky round them taken off - its small stars, its black level -
and their edges let go softly, in one atlas of 2 x 2. RGB: the light; A: how much it hides of the stars behind.
    ~/.local/share/space-atrapos-art/venv/bin/python tools/make_nebula_maps.py [out.png]"""
import os, sys
import cv2
import numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "assets/textures/nebulae.png")
W, H = 1280, 960
# name, how bright round it counts as it (low, high), how far it reaches (an ellipse: middle, half axes, its turn), black level
SHEET = [("1_remnant", .035, .12, (.49, .47, .60, .43, -20), .02), ("2_planetary", .02, .07, (.49, .47, .49, .47, 0), .012),
         ("3_emission", .03, .11, (.50, .50, .56, .54, 0), .02), ("4_galaxy", .035, .11, (.50, .55, .66, .30, -30), .025)]
rng = np.random.default_rng(4)
atlas = np.zeros((H * 2, W * 2, 4), np.float32)
for i, (name, lo, hi, el, black) in enumerate(SHEET):
    im = cv2.imread(os.path.join(ROOT, "external/images/nebula_refs/nebula_ref_%s.png" % name)).astype(np.float32) / 255
    im = cv2.resize(im, (W, H), interpolation=cv2.INTER_LANCZOS4).clip(0, 1)
    lum = im.max(2)
    calm = cv2.medianBlur((lum * 255).astype(np.uint8), 31).astype(np.float32) / 255     # (no small stars in it)
    body = np.clip((cv2.GaussianBlur(calm, (0, 0), 9) - lo) / (hi - lo), 0, 1)
    y, x = np.mgrid[0:H, 0:W].astype(np.float32)
    x, y = x / W, y / H
    n = sum(cv2.resize(rng.random((k * 3 // 4, k)).astype(np.float32), (W, H), interpolation=cv2.INTER_CUBIC) * a for k, a in ((8, .5), (20, .3), (48, .2))) - .5
    t = np.deg2rad(el[4]); dx, dy = (x - el[0]) * 4 / 3, y - el[1]
    r = np.hypot((dx * np.cos(t) + dy * np.sin(t)) / (el[2] * 4 / 3), (-dx * np.sin(t) + dy * np.cos(t)) / el[3])
    edge = np.clip((1.02 - r - n * .25) / .22, 0, 1)
    rim = np.minimum.reduce([x, 1 - x, y, 1 - y]) - n.clip(-1, 1) * .05                         # (never cut off at the picture's edge)
    edge *= np.clip((rim - .012) / .13, 0, 1)
    m = cv2.GaussianBlur((body * edge * edge * (3 - 2 * edge)).astype(np.float32), (0, 0), 2)
    c = np.clip((im - black) / (1 - black), 0, 1) * m[..., None] ** .6
    a = np.clip(m * (.35 + 1.1 * cv2.GaussianBlur(calm, (0, 0), 4)), 0, 1)
    if name == "3_emission": a = np.maximum(a, m * .8)                                          # (its dark dust hides too)
    yy, xx = i // 2 * H, i % 2 * W
    atlas[yy:yy + H, xx:xx + W, :3], atlas[yy:yy + H, xx:xx + W, 3] = c, a
cv2.imwrite(OUT, (atlas * 255 + .5).astype(np.uint8))
print("wrote", OUT, os.path.getsize(OUT) >> 10, "KB")
