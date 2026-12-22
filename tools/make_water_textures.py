#!/usr/bin/env python3
"""The waters' textures, made by code (no photographs): four seamless layers for shaders/world/water_tex.gdshaderinc's
`water_tex` - 0 wind waves (an ocean's spectrum), 1 ripples (small, crossing), 2 foam (bubbles' lace: B how readily
foam shows there, RG its relief), 3 caustics (light refracted through 1's kind of surface and gathered on a floor: B
shallow, A deeper). RG the normal's x and y, B the height, A its broad part.

    ~/.local/share/space-atrapos-art/venv/bin/python tools/make_water_textures.py [--sheet=<png>]   (~15 s)
    then: godot --headless --path . --import
"""
import os
import sys
import numpy as np
from PIL import Image
import make_ground_textures as G
from make_ground_textures import N, unit, blur, fbm, cells

OUT = os.path.join(G.ROOT, "assets/textures/surfaces/water_layers.png")


def sea(seed, wind, spread, lo, hi, beta, chop):
    """A wind sea: waves of every length between lo and hi cycles a tile, mostly down the wind, their crests sharpened."""
    r = np.random.default_rng(seed)
    ky = (np.fft.fftfreq(N) * N)[:, None]
    kx = (np.fft.fftfreq(N) * N)[None, :]
    k = np.hypot(kx, ky)
    k[0, 0] = 1
    c = (kx * np.cos(wind) + ky * np.sin(wind)) / k
    a = k ** (-beta) * np.exp(-(lo / k) ** 4) * np.exp(-(k / hi) ** 2) * (spread + (1 - spread) * np.abs(c) ** 4)
    f = np.fft.fft2(r.standard_normal((N, N))) * a
    f[0, 0] = 0
    h = np.real(np.fft.ifft2(f))
    h /= h.std()
    dx = np.real(np.fft.ifft2(f * 1j * kx / k)) / np.real(np.fft.ifft2(f)).std()
    dy = np.real(np.fft.ifft2(f * 1j * ky / k)) / np.real(np.fft.ifft2(f)).std()
    y, x = np.mgrid[0:N, 0:N]                   # (chop: each point drawn towards the crests - by looking back along the shift)
    s = chop * N / hi * 1.6
    from scipy.ndimage import map_coordinates
    return map_coordinates(h, [y + dy * s, x + dx * s], order=1, mode="wrap")


def pack(h, k, b=None, a=None):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * k
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * k
    nz = 1 / np.sqrt(1 + gx * gx + gy * gy)
    b = unit(h) if b is None else b
    a = unit(blur(h, 14)) if a is None else a
    return np.clip(np.round(np.stack([-gx * nz * 0.5 + 0.5, -gy * nz * 0.5 + 0.5, b, a], -1) * 255), 0, 255).astype(np.uint8)


def norm(h, rms):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    return rms / np.sqrt((gx ** 2 + gy ** 2).mean())


def foam():
    f = np.zeros((N, N))
    for n, seed, w in [(260, 31, 0.5), (1500, 32, 0.32), (9000, 33, 0.18)]:
        d1, d2, _, _ = cells(n, seed, 0.05, seed + 40)
        f += w * np.exp(-((d2 - d1) / 0.24) ** 1.3)          # (the walls between the bubbles, big holes and small)
    dens = fbm(36, 2.0, 2, 24)
    v = unit(f * (0.55 + 0.9 * dens) + 0.35 * dens)
    v = np.argsort(np.argsort(v.ravel())).reshape(N, N) / (N * N - 1.0)          # (even: `amount` of foam covers that share)
    return pack(blur(f, 1.2), 9.0, v, unit(blur(f, 5)))


def caustic(depth, seed):
    h = sea(seed, 0.6, 0.75, 3, 26, 1.7, 0.0)
    K = 4                                       # (light's rays: 4 x 4 a texel)
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    from scipy.ndimage import map_coordinates
    out = np.zeros(N * N)
    y, x = np.mgrid[0:N, 0:N].astype(float)
    r = np.random.default_rng(seed)
    for i in range(K * K):
        yy, xx = y + (i // K + 0.5) / K, x + (i % K + 0.5) / K
        px = xx - map_coordinates(gx, [yy, xx], order=1, mode="wrap") * depth
        py = yy - map_coordinates(gy, [yy, xx], order=1, mode="wrap") * depth
        ix, iy = np.floor(px).astype(int), np.floor(py).astype(int)
        fx, fy = px - ix, py - iy
        for a, b, w in [(0, 0, (1 - fx) * (1 - fy)), (1, 0, fx * (1 - fy)), (0, 1, (1 - fx) * fy), (1, 1, fx * fy)]:
            out += np.bincount((((iy + b) % N) * N + (ix + a) % N).ravel(), w.ravel(), N * N)
    out = blur(out.reshape(N, N) / (K * K), 1.0)
    return np.clip(out / 6.0, 0, 1) ** 0.7


def main():
    w = sea(1, 0.35, 0.10, 2.2, 150, 1.9, 0.35)
    p = sea(2, 0.9, 0.55, 5, 170, 1.75, 0.25)
    c1, c2 = caustic(620, 5), caustic(1150, 6)
    ls = [pack(w, norm(w, 0.30)), pack(p, norm(p, 0.30)), foam(), pack(p * 0, 1.0, c1, c2)]
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    Image.fromarray(np.concatenate(ls, 0), "RGBA").save(OUT, compress_level=6)
    print(OUT, os.path.getsize(OUT) // 1024, "KB")
    for a in sys.argv[1:]:
        if a.startswith("--sheet="):
            t = []
            for i, im in enumerate(ls):
                q = im[..., :2] / 127.5 - 1
                t.append(np.clip((0.5 - q[..., 0] * 0.6 - q[..., 1] * 0.6) * 255, 0, 255).astype(np.uint8) if i < 2 else im[..., 2])
            Image.fromarray(np.concatenate(t, 1)).resize((1920, 480), Image.LANCZOS).save(a[8:])


if __name__ == "__main__":
    main()
