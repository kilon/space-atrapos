#!/usr/bin/env python3
"""How long the game takes to load: the start to the title, a new game, a save continued - timed in a real window of
mine (upper-left, muted, no focus: --bot) by scripts/core/load_probe.gd (the user arg --load-probe=<mode>).

    python3 tools/load_time.py                 # new + continue, after the title's warm-up (as a player clicks)
    python3 tools/load_time.py continue@now    # Continue pressed the moment the title shows
    python3 tools/load_time.py new continue -n 2   # each twice (the median and the spread)
    python3 tools/load_time.py continue@now --profile   # + the scripts' own time while loading (top functions)
    python3 tools/load_time.py --cold continue # without the towns' builds kept from the last run (a first visit)

Its user data: a copy of my window's (~/.cache/space-atrapos-bot - its saves, settings, the compiled shaders and the
caches - the caches hard-linked, not copied) in ~/.cache/space-atrapos-loadtime, made fresh each run: never the
user's. Prints each run's milestones (seconds from the process start) and the loading's longest frames; the last run's
JSON in ~/.cache/space-atrapos-loadtime/last.json. The golden rule: nothing else heavy meanwhile, and not while the
user plays (load_guard slows it anyway).
"""
import json, os, shutil, subprocess, sys, time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.expanduser("~/.cache/space-atrapos-bot")
WORK = os.path.expanduser("~/.cache/space-atrapos-loadtime")
APP = os.path.join("godot", "app_userdata", "Space Atrapos")


def fresh(cold=False):
    towns = os.path.join(WORK, APP, "cache", "towns")   # (the towns' builds kept between runs, as a player's are -
    keep = os.path.join(os.path.dirname(WORK), "space-atrapos-loadtime-towns")   # unless --cold)
    if os.path.exists(keep):
        shutil.rmtree(keep)
    if os.path.exists(towns) and not cold:
        shutil.move(towns, keep)
    if os.path.exists(WORK):
        shutil.rmtree(WORK)
    src = os.path.join(SRC, APP)
    dst = os.path.join(WORK, APP)
    os.makedirs(dst)
    for name in os.listdir(src):
        if name in ("logs", "screenshots", "live_shot.png", "objectdb_snapshots"):
            continue
        s, d = os.path.join(src, name), os.path.join(dst, name)
        if name == "cache":
            subprocess.run(["cp", "-al", s, d], check=True)
            if os.path.exists(os.path.join(d, "towns")):
                shutil.rmtree(os.path.join(d, "towns"))
        elif os.path.isdir(s):
            shutil.copytree(s, d)
        else:
            shutil.copy2(s, d)
    if os.path.exists(keep):
        os.makedirs(os.path.dirname(towns), exist_ok=True)
        shutil.move(keep, towns)


COLD = False
PROFILE = False
PROFILE_PORT = 6018


def run(mode):
    fresh(COLD)
    prof = None
    extra = []
    prof_out = WORK + "-profile.json"   # (kept: the next run wipes WORK)
    if PROFILE:   # (Godot's scripts profiler: fps_test's collector - each function's time over the load)
        prof = subprocess.Popen(["godot", "--headless", "--path", os.path.join(ROOT, "external", "live_debugger"),
                                 "-s", "profiler.gd", "--", str(PROFILE_PORT), prof_out],
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        for line in prof.stdout:
            if line.startswith("profiler:"):
                break
        extra = ["--remote-debug", "tcp://127.0.0.1:%d" % PROFILE_PORT]
    t0 = time.time()
    p = subprocess.run(["nice", "-n", "5", "godot"] + extra + ["--path", ROOT, "--position", "0,30", "--resolution", "1600x900", "--",
                        "--bot", "--mute", "--load-probe=" + mode], env=dict(os.environ, XDG_DATA_HOME=WORK),
                       capture_output=True, text=True, timeout=300)
    wall = time.time() - t0
    if prof:
        try:
            prof.wait(timeout=300)
        except subprocess.TimeoutExpired:
            prof.kill()
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        import fps_test
        fps_test.report_profile(prof_out, 25)
    if os.environ.get("ATRAPOS_WARM_LOG"):   # (the long waits and warm-up steps, as printed)
        with open(os.path.join(WORK, "stdout.txt"), "w") as fh:
            fh.write(p.stdout)
    for line in p.stdout.splitlines():
        if line.startswith("LOAD_PROBE "):
            r = json.loads(line[len("LOAD_PROBE "):])
            r["wall_s"] = round(wall, 2)
            return r
    sys.stderr.write(p.stdout[-3000:] + p.stderr[-3000:])
    return {"mode": mode, "error": "no result", "wall_s": round(wall, 2)}


def show(r):
    if "error" in r:
        print("%-14s ERROR (%.1f s)" % (r["mode"], r["wall_s"]))
        return
    s = lambda k: r.get(k + "_ms", 0) / 1000.0
    print("%-14s title %5.2f s  boot veil gone %5.2f s  warm %5.2f s  click %5.2f s | scene +%5.2f  settled +%5.2f  playable +%5.2f s | worst %6.1f ms, %d frames > 33 ms  (process %.1f s)" % (
        r["mode"], s("title"), s("boot_gone"), s("title_warm"), s("click"), r.get("load_scene_s", -1), r.get("load_settled_s", -1),
        r.get("load_veil_gone_s", -1), r["worst_ms"], r["frames_over_33ms"], r["wall_s"]))
    for st in r.get("stalls", [])[:8]:
        print("      %6.1f ms at +%5.2f s  (%s)" % (st[0], st[1] / 1000.0, st[2]))


def main():
    args = sys.argv[1:]
    n = 1
    if "-n" in args:
        i = args.index("-n")
        n = int(args[i + 1])
        del args[i:i + 2]
    global COLD, PROFILE
    if "--profile" in args:
        PROFILE = True
        args.remove("--profile")
    if "--cold" in args:   # (no towns' builds kept from the last run: a first visit)
        COLD = True
        args.remove("--cold")
    modes = args or ["new", "continue"]
    out = []
    for m in modes:
        for _ in range(n):
            r = run(m)
            show(r)
            out.append(r)
    with open(os.path.join(WORK, "last.json"), "w") as fh:
        json.dump(out, fh, indent=1)


if __name__ == "__main__":
    main()
