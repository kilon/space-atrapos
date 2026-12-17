#!/usr/bin/env python3
"""Runs the game's tests in parallel: every test file split into small groups,
each group in its own headless Godot process (tests/run_tests.gd with a list of
test names), many at once. Each process gets its own user-data folder (a fresh
copy of a shared base that keeps the terrain tile cache), so the user's saves
and settings are never touched - no backup / restore needed.

    python3 tools/test.py                    # everything
    python3 tools/test.py test_surface       # files whose name contains this
    python3 tools/test.py test_surface cliff # ... and tests whose name contains this
    python3 tools/test.py -j 8               # at most 8 processes (default: cores / 2, max 16)
    python3 tools/test.py --failed           # only the last run's failures (after a fix: never the whole suite again)
    python3 tools/test.py --if-changed       # the whole suite, unless it already passed on this very tree

A process running past HANG_S (5 min) is hung: killed, its tests failed with what it printed, the run goes on.
The slowest processes are listed at the end.

Prints each failing test with its messages, then the totals and the wall time.
Exit code 1 if anything failed.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WORK = os.path.expanduser("~/.cache/space-atrapos-tests")
BASE = os.path.join(WORK, "base")
APP = os.path.join("godot", "app_userdata", "Space Atrapos")
HOLD = os.path.expanduser("~/.cache/space-atrapos-guard/hold")   # (load_guard.py pause: the user's pause)


def run_held(cmd, env, limit):
    """subprocess.run(capture, timeout=limit) whose clock stops while the user has paused my work (load_guard.py pause
    holds every Godot of mine stopped) - a long pause never makes a test look hung."""
    p = subprocess.Popen(cmd, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    chunks = []
    import threading
    th = threading.Thread(target=lambda: chunks.append(p.stdout.read()), daemon=True)
    th.start()
    ran = 0.0
    while True:
        try:
            p.wait(timeout=1.0)
            break
        except subprocess.TimeoutExpired:
            if not os.path.exists(HOLD):
                ran += 1.0
            if ran > limit:
                p.kill()
                p.wait()
                th.join(5)
                raise subprocess.TimeoutExpired(cmd, limit, output="".join(chunks))
    th.join(10)
    return "".join(chunks)


HANG_S = 300   # a process past this is hung (a deadlock): killed, its tests failed with where it stopped - the run goes on
GREEN = os.path.join(WORK, "green.json")       # the tree a whole run last passed on (--if-changed skips a run on it)
LAST_FAILED = os.path.join(WORK, "last_failed.json")   # the last run's failures (--failed runs only those)
SLOW = {"test_every_adapter_builds_headless": 600}   # tests that take more than HANG_S on a busy machine (alone: ~150 s)
GROUP = {"test_surface": 2, "test_play": 2, "test_paths": 1, "test_morpheas": 1, "test_cosmos": 2, "test_hull_grid": 2}   # tests per process for the slow files (default 4)


def tests_in(path):
    with open(path) as f:
        return re.findall(r"^func (test_\w+)\(", f.read(), re.M)


# The headless (dummy) renderer's race: meshes made on workers while the main thread makes one.
RACE = re.compile(r"rid_owner\.h|unimplemented base type encountered|utilities\.h:\d+ update_end|material_storage\.cpp:\d+ material_get_instance_shader_parameters")


def characters_baked():
    """The characters already kept in the project for the code as it is (Characters.signature(): an md5 of the makers'
    scripts, in name order, characters.gd left out - the folder res://art/characters/<its first 16 hex>/)."""
    import hashlib
    h = hashlib.md5()
    base = "scripts/world/models/android/"
    paths = []
    for sub in ("", "skins/"):
        d = os.path.join(ROOT, base + sub)
        if os.path.isdir(d):
            paths += [base + sub + x for x in os.listdir(d) if x.endswith(".gd") and x != "characters.gd"]
    for p in sorted(paths):   # (as the game sorts them: whole paths)
        with open(os.path.join(ROOT, p), "rb") as fh:
            h.update(fh.read())
    sig = h.hexdigest()[:16]
    e = hashlib.md5()   # the cages' part (char_ec.SOURCES + the level; Characters.signature: <sig>-ec<8 hex>)
    for p in ("scripts/world/models/android/ec/char_ec.gd", "scripts/world/ecurve/ec_mesher.gd",
              "scripts/world/ecurve/ec_object.gd", "scripts/world/ecurve/ec_curve.gd"):
        with open(os.path.join(ROOT, p), "rb") as fh:
            e.update(fh.read())
    e.update(b"L0")
    sig = sig + "-ec" + e.hexdigest()[:8]
    folder = os.path.join(ROOT, "art", "characters", sig)
    stamp = os.path.join(ROOT, "tests", "fixtures", "art", "signature")
    fixtures = os.path.isfile(stamp) and open(stamp).read().strip() == sig   # (the tests' character files: bake --fixtures)
    cur = os.path.join(ROOT, "art", "characters", "current.txt")   # (the exported game's signature)
    current = os.path.isfile(cur) and open(cur).read().strip() == sig
    return fixtures and current and os.path.isfile(os.path.join(folder, "minotaur_labrys.scn")) and os.path.isfile(os.path.join(folder, "player.scn"))


def main():
    args = sys.argv[1:]
    jobs_n = min(6, max(2, (os.cpu_count() or 4) // 2))   # (6 at most: at 12 the load hit 27 and processes "hung after their tests")
    if "-j" in args:
        i = args.index("-j")
        jobs_n = int(args[i + 1])
        del args[i:i + 2]
    only_failed = "--failed" in args   # (just the last run's failures: after a fix, never the whole suite again)
    if only_failed:
        args.remove("--failed")
    if_changed = "--if-changed" in args   # (a whole run, unless the tree is the one it last passed on)
    if if_changed:
        args.remove("--if-changed")
    file_filter = args[0] if args else ""
    name_filter = args[1] if len(args) > 1 else ""
    whole = not file_filter and not name_filter and not only_failed
    tree = tree_id() if whole else ""
    if if_changed and whole and os.path.exists(GREEN) and json.load(open(GREEN)).get("tree") == tree:
        print("the whole suite passed on this tree already (%s) - not run again" % json.load(open(GREEN)).get("when"))
        sys.exit(0)
    want = None
    if only_failed:
        want = {}
        for f in (json.load(open(LAST_FAILED)) if os.path.exists(LAST_FAILED) else []):
            st, _, n = f.partition(".")
            want.setdefault(st, set()).add(n)
    jobs = []
    for f in sorted(os.listdir(os.path.join(ROOT, "tests"))):
        if not (f.startswith("test_") and f.endswith(".gd")) or f == "test_case.gd" or file_filter not in f:
            continue
        stem = f[:-3]
        if want is not None and stem not in want:
            continue
        names = [n for n in tests_in(os.path.join(ROOT, "tests", f)) if name_filter in n
                 and (want is None or "" in want[stem] or n in want[stem])]
        g = GROUP.get(stem, 4)
        for k in range(0, len(names), g):
            jobs.append((stem, names[k:k + g]))
    # The slow files' groups first (they set the wall time).
    jobs.sort(key=lambda j: 0 if j[0] in GROUP else 1)
    os.makedirs(os.path.join(BASE, APP), exist_ok=True)
    t0 = time.time()
    # The characters made by the game's code, kept in the project first (tools/bake_characters.gd: nothing to do when
    # they're current) - else every test process would make its own (the coats take ~10 s each).
    if jobs and not characters_baked():
        b = subprocess.run(["godot", "--headless", "--path", ROOT, "-s", "tools/bake_characters.gd", "--", "--fixtures"],
                           env=dict(os.environ, XDG_DATA_HOME=os.path.join(WORK, "bake")), capture_output=True, text=True, timeout=900)
        if b.returncode != 0:
            print("bake_characters failed:\n" + (b.stdout + b.stderr)[-2000:])

    def run(idx_job):
        idx, (stem, names) = idx_job
        home = os.path.join(WORK, "run%d-job%d" % (os.getpid(), idx))   # (two runs at once don't share)
        shutil.rmtree(home, ignore_errors=True)
        shutil.copytree(BASE, home)
        env = dict(os.environ, XDG_DATA_HOME=home, TESTS_PARALLEL="1")   # (TestCase.patience: longer waits)
        t1 = time.time()
        try:
            out = run_held(["godot", "--headless", "--path", ROOT, "-s", "tests/run_tests.gd", "--", stem, ",".join(names)],
                           env, max([HANG_S] + [SLOW.get(n, 0) for n in names]))
        except subprocess.TimeoutExpired as e:   # (hung: killed - what it printed says where it stopped)
            dec = lambda b: b.decode(errors="replace") if isinstance(b, bytes) else (b or "")
            out = dec(e.stdout) + dec(e.stderr) + "\nHUNG: killed after %d s (a deadlock? the last test started above)\n" % HANG_S
        times.append((time.time() - t1, stem, len(names)))
        # Keep what it cached for the next runs (tile images): files the base
        # lacks or has older, each copied beside it and renamed into place - a
        # job copying the base meanwhile sees the old file or the new, never half.
        cache = os.path.join(home, APP, "tile_cache")
        keep = os.path.join(BASE, APP, "tile_cache")
        if os.path.isdir(cache):
            os.makedirs(keep, exist_ok=True)
            for f in os.listdir(cache):
                src, dst = os.path.join(cache, f), os.path.join(keep, f)
                if os.path.exists(dst) and os.path.getmtime(dst) >= os.path.getmtime(src):
                    continue
                tmp = os.path.join(BASE, ".%s.%d.%d.tmp" % (f, os.getpid(), idx))
                shutil.copy2(src, tmp)
                os.replace(tmp, dst)
        shutil.rmtree(home, ignore_errors=True)
        return stem, names, out

    passed, failed, retry, times, failed_names = 0, [], [], [], []
    with ThreadPoolExecutor(jobs_n) as ex:
        for stem, names, out in ex.map(run, enumerate(jobs)):
            ok = len(re.findall(r"^  ok    ", out, re.M))
            fails = re.findall(r"^  FAIL  (\w+).*\n((?:          .*\n)*)", out, re.M)
            passed += ok
            for name, msgs in fails:
                if RACE.search(msgs):
                    retry.append((stem, name, msgs))
                    continue
                failed.append("%s.%s" % (stem, name))
                failed_names.append("%s.%s" % (stem, name))
                print("FAIL %s.%s\n%s" % (stem, name, msgs.rstrip()))
            if "\nHUNG: killed" in out and ok + len(fails) >= len(names):   # (hung after its tests: freeing, quitting)
                failed.append("%s (hung after its tests)" % stem)
                failed_names.extend("%s.%s" % (stem, n) for n in names)
                print("HUNG %s %s after its tests\n%s" % (stem, ",".join(names), out[-1500:]))
            if ok + len(fails) < len(names):   # (crashed, or didn't load)
                missing = len(names) - ok - len(fails)
                failed.append("%s (%d tests didn't run)" % (stem, missing))
                for n in names:   # (--failed reruns them)
                    if not re.search(r"^  (ok   |FAIL )\s*%s\b" % re.escape(n), out, re.M):
                        failed_names.append("%s.%s" % (stem, n))
                print("ERROR %s %s: %d tests didn't run\n%s" % (stem, ",".join(names), missing, out[-1500:]))
    # A failure that's the headless renderer's own race (its RID tables aren't thread-safe;
    # the game builds meshes on workers - the real renderer's are): run once more, alone.
    if retry:
        with ThreadPoolExecutor(jobs_n) as ex:
            for (stem, names, out), (_, name, first) in zip(ex.map(run, [(1000 + i, (s, [n])) for i, (s, n, _) in enumerate(retry)]), retry):
                if re.search(r"^  ok    ", out, re.M):
                    passed += 1
                    print("(retried %s.%s: the headless renderer's RID race - passed)" % (stem, name))
                else:
                    failed.append("%s.%s" % (stem, name))
                    failed_names.append("%s.%s" % (stem, name))
                    m = re.search(r"^  FAIL  \w+.*\n((?:          .*\n)*)", out, re.M)
                    print("FAIL %s.%s (retried)\n%s" % (stem, name, (m.group(1) if m else out[-1500:]).rstrip()))
    print("\n%d passed, %d failed  (%.1f s, %d processes, %d at a time)" % (passed, len(failed), time.time() - t0, len(jobs), jobs_n))
    for f in failed:
        print("  failed: " + f)
    times.sort(reverse=True)
    print("slowest processes: " + ", ".join("%s x%d %.0f s" % (st, n, t) for t, st, n in times[:6]))
    if not only_failed or not failed_names:
        json.dump(failed_names, open(LAST_FAILED, "w"))
    if whole and not failed:
        json.dump({"tree": tree, "when": time.strftime("%Y-%m-%d %H:%M")}, open(GREEN, "w"))
    sys.exit(1 if failed else 0)


def tree_id():
    """The working tree's identity: HEAD plus a hash of every change on it (tracked and new files)."""
    import hashlib
    h = hashlib.md5()
    for c in (["git", "rev-parse", "HEAD"], ["git", "diff", "HEAD"], ["git", "ls-files", "--others", "--exclude-standard"]):
        h.update(subprocess.run(c, cwd=ROOT, capture_output=True).stdout)
    for f in subprocess.run(["git", "ls-files", "--others", "--exclude-standard"], cwd=ROOT, capture_output=True, text=True).stdout.split():
        try:
            h.update(open(os.path.join(ROOT, f), "rb").read())
        except OSError:
            pass
    return h.hexdigest()


if __name__ == "__main__":
    main()
