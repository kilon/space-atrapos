#!/usr/bin/env python3
"""The caves' sounds - synthesised from scratch (numpy), with the building blocks
of tools/sfx_pirate.py.
  python3 tools/sfx_cave.py  -> sounds/cave/*.ogg (takes <name>_<n>.ogg)
  air_1     a seamless loop (10 s): the room tone of a cave - a deep, slow
            breathing of air through the rock, a far trickle of water
  drip_1-5  a drop falling into a pool: a short high plink (a bubble's rising
            sine), a smaller splash, the rock's echoes after it
Cosmos plays them under the ground (cw_caves: the loop always, the drops now and
then where the cave's wet), through the SFX bus's cave reverb.
"""
import os
import sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sfx_pirate as P
from sfx_pirate import SR, t_axis, noise, fft_filter

OUT = os.path.join(P.ROOT, "sounds", "cave")


def _loop(x, fade):
    n = int(fade * SR)
    head, tail = x[:n].copy(), x[-n:]
    w = np.linspace(0.0, 1.0, n)
    x = x[:-n].copy()
    x[:n] = head * w + tail * (1.0 - w)
    return x


def air(rng):
    dur = 11.0
    t = t_axis(dur)
    low = fft_filter(noise(len(t), rng), 25, 160) * (0.7 + 0.3 * np.sin(t * 2 * np.pi / 5.5))
    hiss = fft_filter(noise(len(t), rng), 900, 3000) * 0.05
    trickle = np.zeros(len(t))
    for _ in range(260):   # (far water: tiny bubbles, muffled)
        at = int(rng.uniform(0, len(t) - 2000))
        d = rng.uniform(0.008, 0.025)
        tt = t_axis(d)
        f = rng.uniform(500, 1400)
        b = np.sin(2 * np.pi * (f * tt + f * 2.0 * tt * tt / d)) * np.exp(-tt / (d * 0.4))
        trickle[at:at + len(b)] += b * rng.uniform(0.02, 0.06)
    trickle = fft_filter(trickle, 200, 1800)
    return _loop(low + hiss + trickle, 1.0), -16.0


def drip(rng):
    dur = 1.6
    t = t_axis(dur)
    x = np.zeros(len(t))
    f = rng.uniform(1100, 2300)
    d = rng.uniform(0.03, 0.06)
    tt = t_axis(d)
    plink = np.sin(2 * np.pi * (f * tt + f * 3.0 * tt * tt / d)) * np.exp(-tt / (d * 0.35))
    x[:len(plink)] += plink
    sp = fft_filter(noise(int(0.02 * SR), rng), 2000, 7000) * np.exp(-t_axis(0.02) / 0.004) * 0.25
    x[:len(sp)] += sp
    out = x.copy()
    for k, (dl, g) in enumerate([(0.11, 0.35), (0.23, 0.22), (0.37, 0.14), (0.55, 0.08), (0.8, 0.05)]):
        n = int(dl * SR)
        out[n:] += fft_filter(x, 300, 5000 - k * 700)[:len(out) - n] * g
    return out, -6.0


SOUNDS = [("air", air, 1), ("drip", drip, 5)]


def main():
    os.makedirs(OUT, exist_ok=True)
    for f in os.listdir(OUT):
        if f.endswith(".ogg"):
            os.remove(os.path.join(OUT, f))
    for name, fn, n in SOUNDS:
        for k in range(1, n + 1):
            rng = np.random.default_rng(sum(map(ord, name)) * 1000 + k + 41)
            x, gain_db = fn(rng)
            x = P.finish(np.asarray(x, float), gain_db)
            P.write_ogg(x, os.path.join(OUT, "%s_%d.ogg" % (name, k)))
    print("cave sounds in", OUT, sorted(os.listdir(OUT)))


if __name__ == "__main__":
    main()
