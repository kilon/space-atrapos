#!/usr/bin/env python3
"""The weather's sounds - synthesised from scratch (numpy), with the building
blocks of tools/sfx_pirate.py.
  python3 tools/sfx_weather.py  -> sounds/weather/*.ogg (takes <name>_<n>.ogg)
  python3 tools/sfx_weather.py twister solar  -> only those (the others left as they are)
  rain_1      a seamless loop (8 s): the hiss of rain - a broad band of noise,
              thousands of tiny drop ticks in it, a few heavier spatters
  wind_1      a seamless loop (10 s): wind - low rushing noise swelling and
              ebbing in gusts, a faint whistle in the gusts
  thunder x4  distant thunder: a crack (for the near ones), then the long
              rolling rumble, uneven, fading
  twister_1   a seamless loop (10 s): a twister's roar - a deep, steady rumble like a
              train's, a rushing band over it throbbing as the funnel turns, a hollow
              howl wandering in pitch
  solar_1     a seamless loop (8 s): a solar storm in your instruments - a dense
              crackle of particle hits (a radiation counter's, thousands a second in
              bursts), static, a low electric hum
CosmosWeatherFx plays them (the loops up and down with the weather; the thunder
as late as the bolt struck far).
"""
import os
import sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sfx_pirate as P
from sfx_pirate import SR, t_axis, noise, fft_filter

OUT = os.path.join(P.ROOT, "sounds", "weather")


def _loop(x, fade):
    """Seamless: the tail crossfaded into the head."""
    n = int(fade * SR)
    head, tail = x[:n].copy(), x[-n:]
    w = np.linspace(0.0, 1.0, n)
    x = x[:-n].copy()
    x[:n] = head * w + tail * (1.0 - w)
    return x


def rain(rng):
    dur = 8.6
    t = t_axis(dur)
    x = fft_filter(noise(len(t), rng), lo=900, hi=9000) * 0.55
    x += fft_filter(noise(len(t), rng), lo=200, hi=1500) * 0.2
    ticks = np.zeros(len(t))
    for _ in range(int(dur * 900)):   # (drops: short clicks, a tiny decay each)
        i = rng.integers(0, len(t) - 200)
        a = rng.uniform(0.05, 0.35)
        ticks[i:i + 60] += a * np.exp(-np.arange(60) / rng.uniform(6, 18)) * rng.choice([-1, 1])
    for _ in range(int(dur * 14)):    # (heavier spatters)
        i = rng.integers(0, len(t) - 2000)
        ticks[i:i + 1800] += rng.uniform(0.2, 0.5) * fft_filter(noise(1800, rng), lo=1500, hi=7000) * np.exp(-np.arange(1800) / 400.0)
    x += fft_filter(ticks, lo=1200, hi=12000) * 0.8
    x *= 1.0 + 0.08 * np.sin(2 * np.pi * 0.23 * t)
    return _loop(x, 0.6), -10.0


def wind(rng):
    dur = 10.6
    t = t_axis(dur)
    base = fft_filter(noise(len(t), rng), lo=60, hi=700)
    gust = 0.55 + 0.45 * np.sin(2 * np.pi * 0.11 * t + 0.7) * np.sin(2 * np.pi * 0.037 * t + 2.0)
    gust = np.clip(gust, 0.15, 1.0)
    x = base * gust
    whistle = fft_filter(noise(len(t), rng), lo=900, hi=1300) * 0.25 * gust ** 3
    x = x + whistle
    return _loop(x, 0.8), -12.0


def thunder(rng):
    dur = rng.uniform(4.5, 7.0)
    t = t_axis(dur)
    x = np.zeros(len(t))
    near = rng.random() < 0.5
    if near:   # (the crack: a sharp broadband tear)
        n = int(0.35 * SR)
        x[:n] += fft_filter(noise(n, rng), lo=300, hi=6000) * np.exp(-np.arange(n) / (0.07 * SR)) * 1.4
    roll = fft_filter(noise(len(t), rng), lo=25, hi=260)
    env = np.zeros(len(t))
    k = 0.15
    while k < dur - 0.5:   # (the rumble: uneven peals, each swelling and dying)
        c = int(k * SR)
        w = int(rng.uniform(0.6, 1.6) * SR)
        seg = np.sin(np.pi * np.linspace(0, 1, min(w, len(t) - c))) ** 1.5 * rng.uniform(0.4, 1.0)
        env[c:c + len(seg)] = np.maximum(env[c:c + len(seg)], seg)
        k += rng.uniform(0.35, 1.1)
    env *= np.exp(-t / (dur * 0.55))
    x += roll * env * 1.6
    return x, -6.0


def twister(rng):
    dur = 10.8
    t = t_axis(dur)
    throb = 0.75 + 0.25 * np.sin(2 * np.pi * 1.7 * t) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.21 * t + 1.0))
    x = fft_filter(noise(len(t), rng), lo=24, hi=140) * 1.5                      # (the ground-shaking rumble)
    x += fft_filter(noise(len(t), rng), lo=140, hi=900) * 0.6 * throb            # (the rush of air, throbbing)
    x += fft_filter(noise(len(t), rng), lo=900, hi=4200) * 0.16 * throb ** 2    # (grit and debris in it)
    howl = np.zeros(len(t))
    for f0, depth, rate, ph in [(170.0, 22.0, 0.13, 0.0), (255.0, 30.0, 0.09, 1.7), (118.0, 12.0, 0.17, 3.1)]:
        f = f0 + depth * np.sin(2 * np.pi * rate * t + ph)                       # (a hollow howl, wandering)
        howl += np.sin(2 * np.pi * np.cumsum(f) / SR) * (0.5 + 0.5 * np.sin(2 * np.pi * 0.07 * t + ph))
    x += howl * 0.05 * (0.6 + 0.4 * throb)
    x *= 0.85 + 0.15 * np.sin(2 * np.pi * 0.09 * t + 0.4)
    return _loop(x, 0.8), -7.0


def solar(rng):
    dur = 8.6
    t = t_axis(dur)
    x = fft_filter(noise(len(t), rng), lo=2500, hi=11000) * 0.1                  # (static)
    burst = np.clip(0.55 + 0.45 * np.sin(2 * np.pi * 0.31 * t) * np.sin(2 * np.pi * 0.13 * t + 2.0), 0.1, 1.0)
    ticks = np.zeros(len(t))
    n = int(dur * 1400)
    at = rng.integers(0, len(t) - 80, n)
    for i in at:                                                                 # (particle hits: sharp clicks, thick in the bursts)
        if rng.random() > burst[i]:
            continue
        ticks[i:i + 40] += rng.uniform(0.2, 1.0) * np.exp(-np.arange(40) / rng.uniform(3, 9)) * rng.choice([-1, 1])
    x += fft_filter(ticks, lo=1400, hi=14000) * 0.75
    hum = np.sin(2 * np.pi * 55.0 * t) * 0.5 + np.sin(2 * np.pi * 110.0 * t + 0.4) * 0.3 + np.sin(2 * np.pi * 165.0 * t + 1.1) * 0.14
    x += hum * 0.1 * (0.7 + 0.3 * np.sin(2 * np.pi * 0.23 * t))                  # (an electric hum under it)
    return _loop(x, 0.6), -12.0


SOUNDS = [("rain", rain, 1), ("wind", wind, 1), ("thunder", thunder, 4), ("twister", twister, 1), ("solar", solar, 1)]


def main():
    os.makedirs(OUT, exist_ok=True)
    only = [a for a in sys.argv[1:] if not a.startswith("-")]   # (names given: those alone made)
    for f in os.listdir(OUT):
        if f.endswith(".ogg") and (not only or f.rsplit("_", 1)[0] in only):
            os.remove(os.path.join(OUT, f))
    for name, fn, n in SOUNDS:
        if only and name not in only:
            continue
        for k in range(1, n + 1):
            rng = np.random.default_rng(sum(map(ord, name)) * 1000 + k + 17)
            x, gain_db = fn(rng)
            x = P.finish(np.asarray(x, float), gain_db)
            P.write_ogg(x, os.path.join(OUT, "%s_%d.ogg" % (name, k)))
    print("weather sounds in", OUT, sorted(os.listdir(OUT)))


if __name__ == "__main__":
    main()
