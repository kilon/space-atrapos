#!/usr/bin/env python3
"""What the game runs, as one hash - for "don't measure again what hasn't changed" (CLAUDE.md "optimise", the user
2026-12-17: "make sure that in the next optimization you don't redo this if it's not really necessary").

fps_test.py / load_test.py --if-changed: skipped when their last full passing run was on the same signature (the same
game code, shaders, scenes, data, assets, project settings - tests, tools, docs, patches and external/ don't count).

    python3 tools/perf_sig.py            # the signature now
"""
import hashlib
import json
import os
import subprocess

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PATHS = ["scripts", "native", "shaders", "scenes", "data", "assets", "art", "project.godot", "export_presets.cfg"]
SKIP = ("data/patches/", "data/docs/")
GREEN = os.path.expanduser("~/.cache/space-atrapos-tests/perf_green.json")


def _git(*a, text=False):
    return subprocess.run(["git", *a], cwd=ROOT, capture_output=True, text=text).stdout


def signature() -> str:
    h = hashlib.md5()
    for p in PATHS:   # (committed: each path's tree id at HEAD)
        h.update(_git("rev-parse", "HEAD:" + p))
    for line in _git("diff", "HEAD", "--name-only", "--", *PATHS, text=True).split("\n") + \
            _git("ls-files", "--others", "--exclude-standard", "--", *PATHS, text=True).split("\n"):
        if not line or line.startswith(SKIP):
            continue
        h.update(line.encode())
        try:
            h.update(open(os.path.join(ROOT, line), "rb").read())
        except OSError:
            h.update(b"(gone)")
    return h.hexdigest()


GUARD = os.path.expanduser("~/.cache/space-atrapos-guard")


def held_during(t0: float, t1: float) -> bool:
    """Whether my measurements were paused (the user's game, or their pause) at any time between t0 and t1 - its
    numbers are void then (load_guard.py writes holds.log; a hold still on: state.json / the hold file)."""
    try:
        for line in open(os.path.join(GUARD, "holds.log")):
            a, b = (float(x) for x in line.split())
            if a < t1 and b > t0:
                return True
    except (OSError, ValueError):
        pass
    return os.path.exists(os.path.join(GUARD, "hold"))


def wait_till_free(what: str) -> None:
    """Before a measurement: while the user games (load_guard.py gaming), wait - checked every 10 s - and start once
    their game's been closed for 30 s (the golden rule; a measurement next to a game is worthless anyway)."""
    import sys
    import time
    guard = os.path.join(ROOT, "tools", "load_guard.py")
    free_for = 0
    said = False
    while True:
        g = subprocess.run([sys.executable, guard, "gaming"], capture_output=True, text=True)
        hold = os.path.exists(os.path.join(GUARD, "hold"))
        if g.returncode == 0 or hold:
            free_for = 0
            if not said:
                print("%s waits: %s - it starts by itself once that's over" % (what, "paused by the user" if hold else "the user is gaming (%s)" % g.stdout.strip()[:80]), flush=True)
                said = True
        else:
            if not said:
                return
            free_for += 10
            if free_for >= 30:
                print("%s: free again - starting" % what, flush=True)
                return
        time.sleep(10)


def passed(kind: str):
    """When `kind` ("fps" / "load") last passed on this very signature, else ""."""
    try:
        g = json.load(open(GREEN)).get(kind, {})
    except (OSError, ValueError):
        return ""
    return g.get("when", "") if g.get("sig") == signature() else ""


def mark(kind: str) -> None:
    try:
        g = json.load(open(GREEN))
    except (OSError, ValueError):
        g = {}
    import time
    g[kind] = {"sig": signature(), "when": time.strftime("%Y-%m-%d %H:%M")}
    os.makedirs(os.path.dirname(GREEN), exist_ok=True)
    json.dump(g, open(GREEN, "w"), indent=1)


if __name__ == "__main__":
    print(signature())
