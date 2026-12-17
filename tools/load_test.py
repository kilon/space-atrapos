#!/usr/bin/env python3
"""The loading and memory test (CLAUDE.md "Performance": the optimise pass - since 2026-12-17 not just the frame rate).

Starts the game for real - its normal start, not a test script: `godot --path . -- --bot --mute --live=PORT` (my window:
upper-left, no focus, muted; its own user data: a copy of the tests' base + the kept compiled shaders, as fps_test) -
and drives it over LiveLink, timing what a player waits for and reading its memory at each stage:

    start -> title shown -> title ready (the boot veil gone: the menu answers)
    New game -> in control on foot (Cosmos built and settled, no loading veil)
    a hyperdrive jump -> settled
    back to the title -> ready
    Continue (a save made in the game above) -> in control
    Talos opened, Morpheas opened, an asset opened in Morpheas (its build done)
Memory: the process's RAM (VmRSS) and Godot's video memory (RENDER_VIDEO_MEM_USED) at the title, in game, back at the
title after a game (a leak: not given back), in Morpheas.

    python3 tools/load_test.py                    # all of it (~2 min); the report -> ~/space-atrapos-builds/perf/p<patch>.log
    python3 tools/load_test.py --save-baseline    # this run's numbers become tests/perf_baseline.json
    python3 tools/load_test.py --cold             # a first launch: no compiled shaders kept
    python3 tools/load_test.py --if-changed       # unless it passed on this very game already (tools/perf_sig.py)
    python3 tools/load_test.py --force            # even while the user's gaming (the golden rule: don't)

Judged against the bars (BARS - this machine, set 2026-12-17) and the baseline: 25 % worse than the baseline is a
regression. Exit 1 if a bar is missed. A run across the user's pause (load_guard.py pause) is void: run it again.
"""
import json
import os
import shutil
import socket
import subprocess
import sys
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WORK = os.path.expanduser("~/.cache/space-atrapos-tests")
SHADERS = os.path.join(WORK, "fps_shaders")
CACHES = ("shader_cache", "vulkan")
BASE = os.path.join(WORK, "base")
DATA = os.path.join(WORK, "load")
APP = os.path.join("godot", "app_userdata", "Space Atrapos")
PORT = 6073
BASELINE = os.path.join(ROOT, "tests", "perf_baseline.json")
OUT_DIR = os.path.expanduser("~/space-atrapos-builds/perf")
HOLD = os.path.expanduser("~/.cache/space-atrapos-guard/hold")
REGRESS = 1.25
# (seconds; MB) - the bars (CLAUDE.md "Performance"); None: measured, not judged
BARS = {
    "start: title ready": 5.0,
    "new game: in control": 15.0,
    "jump: settled": None,
    "back to the title: ready": None,
    "continue: in control": 10.0,
    "talos: open": None,
    "morpheas: open": 2.0,
    "morpheas: an asset open": None,
    "ram: in game": 3072,
    "vram: in game": 3072,
}
TITLE = "tree.current_scene != null and tree.current_scene.name == 'MainMenu'"
TITLE_READY = TITLE + " and tree.root.find_child('BootVeil', true, false) == null and tree.root.get_node_or_null('LoadVeil') == null"
IN_GAME = ("tree.current_scene != null and tree.current_scene.name == 'Cosmos' and tree.current_scene.build_settled()"
           " and tree.root.get_node_or_null('LoadVeil') == null")


def ask(req, timeout=20.0):
    s = socket.create_connection(("127.0.0.1", PORT), timeout=timeout)
    s.sendall((json.dumps(req) + "\n").encode())
    buf = b""
    s.settimeout(timeout)
    while not buf.endswith(b"\n"):
        c = s.recv(65536)
        if not c:
            break
        buf += c
    s.close()
    return json.loads(buf.decode()) if buf else {"ok": False, "error": "no reply"}


def ev(code):
    r = ask({"cmd": "eval", "expr": code})
    return r.get("result") if r.get("ok") else None


def run(code):
    r = ask({"cmd": "run", "code": code}, timeout=60.0)
    if not r.get("ok"):
        raise RuntimeError("run failed: %s" % r.get("error"))
    return r.get("result")


def wait(cond, limit, every=0.5):
    """Seconds until `cond` (a LiveLink expression) is true; None past `limit` (the user's pause not counted)."""
    t0 = time.time()
    held = 0.0
    while True:
        if os.path.exists(HOLD):
            h0 = time.time()
            while os.path.exists(HOLD):
                time.sleep(0.5)
            held += time.time() - h0
            print("  (paused by the user - this run's numbers are void: run it again)")
        try:
            if ev(cond):
                return time.time() - t0 - held
        except OSError:
            pass
        if time.time() - t0 - held > limit:
            return None
        time.sleep(every)


def rss_mb(pid):
    try:
        for line in open("/proc/%d/status" % pid):
            if line.startswith("VmRSS:"):
                return int(line.split()[1]) / 1024.0
    except OSError:
        pass
    return None


def vram_mb():
    v = run("return Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)")
    return float(v) / 1048576.0 if v is not None else None


def patch_id():
    ids = [f[:4] for f in os.listdir(os.path.join(ROOT, "data", "patches")) if f[:4].isdigit()]
    return max(ids) if ids else "0000"


def main():
    args = sys.argv[1:]
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import perf_sig
    if "--if-changed" in args and "--cold" not in args:
        when = perf_sig.passed("load")
        if when:
            print("the loading and memory test passed on this very game already (%s) - not run again" % when)
            sys.exit(0)
    if "--force" not in args:
        perf_sig.wait_till_free("the loading and memory test")
    shutil.rmtree(DATA, ignore_errors=True)
    if os.path.isdir(BASE):
        shutil.copytree(BASE, DATA, symlinks=True)
    app = os.path.join(DATA, APP)
    os.makedirs(app, exist_ok=True)
    for c in CACHES:
        if "--cold" not in args and os.path.isdir(os.path.join(SHADERS, c)):
            shutil.copytree(os.path.join(SHADERS, c), os.path.join(app, c), symlinks=True)
    with open(os.path.join(app, "bot_override.cfg"), "w") as fh:
        fh.write("[display]\n\nwindow/size/mode=1\n")
    with open(os.path.join(app, "settings.cfg"), "w") as fh:
        fh.write("[audio]\n\nmaster=0.0\n")
    log = open(os.path.join(DATA, "game.log"), "w")
    t0 = time.time()
    p = subprocess.Popen(["godot", "--path", ROOT, "--position", "0,30", "--resolution", "1920x1080", "--",
                          "--bot", "--mute", "--live=%d" % PORT], env=dict(os.environ, XDG_DATA_HOME=DATA),
                         stdout=log, stderr=subprocess.STDOUT, start_new_session=True)
    times, mem, lines = {}, {}, []

    def out(s):
        print(s)
        lines.append(s)

    def step(name, cond, limit):
        t = wait(cond, limit)
        times[name] = t
        out("  %-30s %s" % (name, "%6.2f s" % t if t is not None else "  never (over %d s)" % limit))
        if t is None:
            raise RuntimeError(name + " never finished")
        return t

    def sample(name):
        time.sleep(3.0)   # (settled: what loads behind is in)
        mem["ram: " + name] = rss_mb(p.pid)
        mem["vram: " + name] = vram_mb()
        out("  %-30s RAM %6.0f MB   VRAM %6.0f MB" % ("memory: " + name, mem["ram: " + name] or -1, mem["vram: " + name] or -1))

    ok = True
    try:
        for _ in range(600):   # (LiveLink listening)
            try:
                socket.create_connection(("127.0.0.1", PORT), timeout=0.2).close()
                break
            except OSError:
                if p.poll() is not None:
                    raise RuntimeError("the game quit at its start - see %s" % log.name)
                time.sleep(0.05)
        out("Loading and memory - patch %s, %s" % (patch_id(), time.strftime("%Y-%m-%d %H:%M")))
        out("  %-30s %6.2f s" % ("start: LiveLink up", time.time() - t0))
        t = wait(TITLE, 60)
        times["start: title shown"] = None if t is None else time.time() - t0 - (wait(TITLE, 1) or 0)
        t = wait(TITLE_READY, 200)
        times["start: title ready"] = time.time() - t0 if t is not None else None
        out("  %-30s %s" % ("start: title ready", "%6.2f s" % times["start: title ready"] if t is not None else "never"))
        wait("CosmosWarm.done", 30)   # (a player reads the title a moment: its warm-up in)
        sample("title")
        run("tree.current_scene._on_space3d(false)")
        step("new game: in control", IN_GAME, 90)
        sample("in game")
        run("SaveGame.save_game(tree.current_scene.get_save_data(), 1)")
        old = ev("tree.current_scene.get_instance_id()")
        run("var c = tree.current_scene\nvar d = str(Galaxy.stars_within(c.system_id, 30.0)[0][0])\nc.jump(d)")
        step("jump: settled", IN_GAME + " and tree.current_scene.get_instance_id() != %d" % old, 60)
        run("tree.paused = false\ntree.change_scene_to_file('res://scenes/ui/main_menu.tscn')")
        step("back to the title: ready", TITLE_READY, 30)
        sample("title after a game")
        run("tree.current_scene._on_space3d(true)")
        step("continue: in control", IN_GAME, 60)
        run("tree.paused = false\ntree.change_scene_to_file('res://scenes/ui/main_menu.tscn')")
        wait(TITLE_READY, 30)
        time.sleep(1.0)
        run("tree.current_scene._open_talos_when_ready()")
        step("talos: open", "tree.current_scene != null and tree.current_scene.has_method('show_tool')", 30)
        run("tree.current_scene.show_tool('morpheas')")
        step("morpheas: open", "tree.current_scene.tools.has('morpheas') and tree.current_scene.tools['morpheas'].is_visible_in_tree()"
             " and tree.current_scene.tools['morpheas']._task < 0", 30)
        run("tree.current_scene.tools['morpheas'].select('crate')")
        time.sleep(0.1)
        t = wait("tree.current_scene.tools['morpheas']._task < 0", 30)
        times["morpheas: an asset open"] = None if t is None else t + 0.1
        out("  %-30s %s" % ("morpheas: an asset open", "%6.2f s" % times["morpheas: an asset open"] if t is not None else "never"))
        sample("morpheas")
    except Exception as e:
        out("  FAILED: %s" % e)
        ok = False
    finally:
        try:
            ask({"cmd": "run", "code": "tree.quit()"}, timeout=3)
        except Exception:
            pass
        try:
            p.wait(timeout=15)
        except subprocess.TimeoutExpired:
            p.kill()
    if perf_sig.held_during(t0, time.time()):
        out("  VOID: paused part of the way (the user's game or their pause) - run it again")
        ok = False
    # (judged)
    nums = dict(times)
    nums.update(mem)
    base = json.load(open(BASELINE)) if os.path.exists(BASELINE) else {}
    out("\n  %-30s %10s %10s %10s  %s" % ("", "now", "bar", "baseline", ""))
    for k, v in nums.items():
        if v is None:
            continue
        unit = " MB" if k.startswith(("ram", "vram")) else " s"
        bar = BARS.get(k)
        b = base.get(k)
        verdict = ""
        if bar is not None and v > bar:
            verdict = "OVER THE BAR"
            ok = False
        elif b and v > b * REGRESS and v - b > (0.3 if unit == " s" else 100):
            verdict = "regression (+%d%%)" % round(100 * (v / b - 1))
        fmt = (lambda x: "%.2f%s" % (x, unit)) if unit == " s" else (lambda x: "%.0f%s" % (x, unit))
        out("  %-30s %10s %10s %10s  %s" % (k, fmt(v), fmt(bar) if bar is not None else "-", fmt(b) if b else "-", verdict))
    t1, t2 = mem.get("ram: title"), mem.get("ram: title after a game")
    if t1 and t2:
        leak = t2 / t1 - 1
        out("  %-30s %+9.0f%% %10s  %s" % ("ram: title after a game vs first", 100 * leak, "+15%", "LEAK?" if leak > 0.15 else ""))
        if leak > 0.15:
            ok = False
    if "--save-baseline" in args and all(v is not None for v in nums.values()):
        json.dump({k: round(v, 2) for k, v in nums.items()}, open(BASELINE, "w"), indent="\t", sort_keys=True)
        out("Saved as the baseline (%s)." % BASELINE)
    os.makedirs(OUT_DIR, exist_ok=True)
    with open(os.path.join(OUT_DIR, "p%s.log" % patch_id()), "a") as fh:
        fh.write("\n".join(lines) + "\n\n")
    if ok and "--cold" not in args:
        perf_sig.mark("load")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
