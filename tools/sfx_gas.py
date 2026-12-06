#!/usr/bin/env python3
"""The gas giants' sounds - synthesised from scratch (numpy), with the building
blocks of tools/sfx_pirate.py.
  python3 tools/sfx_gas.py  -> sounds/gas/*.ogg (takes <name>_<n>.ogg)
  wind_1      a seamless loop (12 s): the giant's wind round the hull - a deep
              roar, swelling in long gusts, a high howl over the gusts
  deep_1      a seamless loop (10 s): the deep - a low pressure drone, slow beats
  creak x4    the hull under pressure: a groan of metal bending, a tick or two
  alarm_1     the crush alarm: two falling tones, harsh
  thunder x3  lightning in the cloud sea: a muffled, long, low roll
  whale x4    a sky whale's song: a deep moaning call sliding up and down,
              its overtones, a long echo through the clouds
  arachne x2  Arachne, hung in the dark: a vast, slow groan far below hearing's
              floor, a dry chitter of clicks over it (its legs on the silk),
              rasping, drawn off through the clouds
  acid x2     Arachne's spit on your ship: a wet splat, then the acid hissing and fizzing on the shield.
  python3 tools/sfx_gas.py arachne   -> only these (the others kept as they are)
CosmosGas plays them.
"""
import os
import sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sfx_pirate as P
from sfx_pirate import SR, t_axis, noise, fft_filter

OUT = os.path.join(P.ROOT, "sounds", "gas")


def _loop(x, fade):
    """Seamless: the tail crossfaded into the head."""
    n = int(fade * SR)
    head, tail = x[:n].copy(), x[-n:]
    w = np.linspace(0.0, 1.0, n)
    x = x[:-n].copy()
    x[:n] = head * w + tail * (1.0 - w)
    return x


def wind(rng):
    dur = 12.8
    t = t_axis(dur)
    roar = fft_filter(noise(len(t), rng), lo=30, hi=420)
    gust = np.clip(0.55 + 0.45 * np.sin(2 * np.pi * t / 6.4 + 0.4) * np.sin(2 * np.pi * t / 12.8 * 3 + 1.1), 0.2, 1.0)
    howl = fft_filter(noise(len(t), rng), lo=500, hi=760) * 0.35 * gust ** 3
    return _loop(roar * gust + howl, 0.8), -11.0


def deep(rng):
    dur = 10.5
    t = t_axis(dur)
    drone = np.sin(2 * np.pi * 38.0 * t) * 0.5 + np.sin(2 * np.pi * 38.0 * 1.503 * t) * 0.25 + np.sin(2 * np.pi * 57.4 * t) * 0.2
    drone *= 0.75 + 0.25 * np.sin(2 * np.pi * 0.4 * t)
    rumble = fft_filter(noise(len(t), rng), lo=15, hi=120) * 1.2
    return _loop(drone + rumble, 0.8), -10.0


def creak(rng):
    dur = rng.uniform(1.2, 2.2)
    t = t_axis(dur)
    f0 = rng.uniform(70, 140)
    f = f0 * (1.0 + 0.35 * np.sin(np.pi * t / dur) * rng.uniform(0.6, 1.0))
    ph = 2 * np.pi * np.cumsum(f) / SR
    tone = np.sign(np.sin(ph)) * 0.4 + np.sin(ph * 2.01) * 0.3   # (a rough, rubbing tone: metal on metal)
    tone = fft_filter(tone, lo=60, hi=1800)
    grit = fft_filter(noise(len(t), rng), lo=300, hi=2500) * (0.5 + 0.5 * np.sin(ph * 0.5)) * 0.25
    env = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 0.7
    x = (tone + grit) * env
    for _ in range(rng.integers(1, 3)):   # (a tick: a rivet letting go)
        i = int(rng.uniform(0.1, 0.9) * len(t))
        n = int(0.05 * SR)
        x[i:i + n] += P.metal(t_axis(0.05)[:len(x[i:i + n])], rng, lo=900, hi=3500, amp=0.6)[:len(x[i:i + n])]
    return P.echo(x, delay=0.05, fb=0.35, taps=3), -4.0


def alarm(rng):
    dur = 1.2
    t = t_axis(dur)
    x = np.zeros(len(t))
    for k, f in enumerate([880.0, 660.0]):
        a = int(k * 0.5 * SR)
        n = int(0.45 * SR)
        tt = t_axis(0.45)[:n]
        tone = P.square(P.phase_of(f * (1.0 - 0.08 * tt / 0.45))) * 0.4
        x[a:a + n] += fft_filter(tone, lo=200, hi=4000) * P.fade(np.ones(n), 0.01, 0.05)
    return x, -6.0


def thunder(rng):
    dur = rng.uniform(5.0, 8.0)
    t = t_axis(dur)
    roll = fft_filter(noise(len(t), rng), lo=18, hi=170)
    env = np.zeros(len(t))
    k = 0.1
    while k < dur - 0.6:
        c = int(k * SR)
        w = int(rng.uniform(0.9, 2.2) * SR)
        seg = np.sin(np.pi * np.linspace(0, 1, min(w, len(t) - c))) ** 1.5 * rng.uniform(0.4, 1.0)
        env[c:c + len(seg)] = np.maximum(env[c:c + len(seg)], seg)
        k += rng.uniform(0.4, 1.3)
    env *= np.exp(-t / (dur * 0.6))
    return roll * env * 1.8, -6.0


def whale(rng):
    dur = rng.uniform(5.5, 8.0)
    t = t_axis(dur)
    f0 = rng.uniform(55, 85)
    # (the call: a slow slide up, a hold, a fall - a second rise at the end, now and then)
    shape = np.interp(t / dur, [0, 0.25, 0.5, 0.8, 1.0], [0.8, 1.35, 1.25, 0.9, rng.choice([0.7, 1.2])])
    f = f0 * shape * (1.0 + 0.01 * np.sin(2 * np.pi * 5.0 * t))
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) * 0.6 + np.sin(ph * 2.0) * 0.3 + np.sin(ph * 3.02) * 0.18 + np.sin(ph * 5.01) * 0.07
    x = P.biquad_bp(x, f0 * 2.5, 1.2, 0.6) + x * 0.6   # (the throat's resonance)
    breath = fft_filter(noise(len(t), rng), lo=80, hi=600) * 0.15
    env = np.clip(t / 0.9, 0, 1) * np.clip((dur - t) / 1.6, 0, 1)
    x = (x + breath) * env
    pad = np.zeros(len(x) + int(2.5 * SR))
    pad[:len(x)] = x
    return P.echo(pad, delay=0.42, fb=0.45, taps=5), -3.0


def arachne(rng):
    dur = rng.uniform(4.5, 6.0)
    t = t_axis(dur)
    f0 = rng.uniform(24, 31)
    f = f0 * np.interp(t / dur, [0, 0.3, 0.7, 1.0], [1.0, 1.25, 0.9, 0.8])
    ph = 2 * np.pi * np.cumsum(f) / SR
    groan = np.sin(ph) * 0.6 + np.sign(np.sin(ph * 2.0)) * 0.18 + np.sin(ph * 3.03) * 0.2
    groan = fft_filter(groan, lo=18, hi=380) * (0.7 + 0.3 * np.sin(2 * np.pi * 0.7 * t))
    rasp = fft_filter(noise(len(t), rng), lo=90, hi=700) * (0.5 + 0.5 * np.sin(ph * 0.5)) * 0.35
    x = (groan + rasp) * np.clip(t / 0.8, 0, 1) * np.clip((dur - t) / 1.5, 0, 1)
    # the chitter: bursts of dry clicks, quick and uneven
    k = rng.uniform(0.6, 1.2)
    while k < dur - 0.8:
        n = rng.integers(5, 14)
        gap = rng.uniform(0.018, 0.04)
        for i in range(n):
            a = k + i * gap * rng.uniform(0.7, 1.3)
            seg = t_axis(0.012)
            click = P.metal(seg, rng, partials=3, lo=1400, hi=5200, decay=(0.002, 0.006), amp=0.5)
            P.place(x, click * rng.uniform(0.4, 1.0), a)
        k += rng.uniform(0.7, 1.6)
    pad = np.zeros(len(x) + int(2.0 * SR))
    pad[:len(x)] = x
    return P.echo(pad, delay=0.31, fb=0.4, taps=4), -4.0


def acid(rng):
    # Arachne's spit hitting your ship: a wet, heavy splat, then the acid's hiss eating at the shield, fizzing away.
    dur = rng.uniform(2.4, 2.9)
    t = t_axis(dur)
    splat = fft_filter(noise(len(t), rng), lo=60, hi=1800) * np.exp(-t * 14.0) * 1.1
    thud = np.sin(2 * np.pi * np.cumsum(70 * np.exp(-t * 6.0) + 28) / SR) * np.exp(-t * 9.0) * 0.8
    hiss = fft_filter(noise(len(t), rng), lo=2500, hi=9000) * np.clip(t / 0.12, 0, 1) * np.exp(-t * 1.3) * 0.5
    fizz = np.zeros(len(t))
    for i in range(int(rng.integers(40, 70))):   # (bubbles popping in the hiss)
        seg = t_axis(0.006)
        pop = P.metal(seg, rng, partials=2, lo=3000, hi=7000, decay=(0.001, 0.003), amp=0.3)
        P.place(fizz, pop * rng.uniform(0.2, 0.8), rng.uniform(0.08, dur * 0.8))
    return (splat + thud + hiss + fizz) * np.clip((dur - t) / 0.6, 0, 1), -3.0


SOUNDS = [("wind", wind, 1), ("deep", deep, 1), ("creak", creak, 4), ("alarm", alarm, 1), ("thunder", thunder, 3), ("whale", whale, 4), ("arachne", arachne, 2),
          ("acid", acid, 2)]


def main():
    os.makedirs(OUT, exist_ok=True)
    only = sys.argv[1:]
    for f in os.listdir(OUT):
        if f.endswith(".ogg") and (not only or f.rsplit("_", 1)[0] in only):
            os.remove(os.path.join(OUT, f))
    for name, fn, n in SOUNDS:
        if only and name not in only:
            continue
        for k in range(1, n + 1):
            rng = np.random.default_rng(sum(map(ord, name)) * 1000 + k + 31)
            x, gain_db = fn(rng)
            x = P.finish(np.asarray(x, float), gain_db)
            P.write_ogg(x, os.path.join(OUT, "%s_%d.ogg" % (name, k)))
    print("gas giant sounds in", OUT, sorted(os.listdir(OUT)))


if __name__ == "__main__":
    main()
