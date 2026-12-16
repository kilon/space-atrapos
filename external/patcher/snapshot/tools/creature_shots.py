#!/usr/bin/env python3
"""Sheets of an animal in motion, for judging its rig: each row a motion, its frames left to right.
    python3 tools/creature_shots.py <species> [--out DIR] [--size 384] [--only name,name] [--box x0,y0,z0,x1,y1,z1]
Runs tools/creature_shots.gd in my one bot window (LiveLink port 6072 - tools/bot_window.py) and tiles the frames into
DIR/sheet_<row>.png (rows from SHOTS below, a species' own in SPECIES). Never opens a window of its own."""
import argparse, json, os, subprocess, sys, tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIVE = os.path.join(ROOT, "tools", "live.py")
SNIP = os.path.join(ROOT, "tools", "creature_shots.gd")

# name, view, v (m/s), idle, alarm, warm s, frames, dt, act, call
BASE = [
    ["stand", "left", 0.0, True, False, 1.0, 3, 0.8, "stand", ""],
    ["walk", "left", None, False, False, 3.0, 8, None, "", ""],
    ["walk34", "34", None, False, False, 3.0, 8, None, "", ""],
    ["walkfront", "front", None, False, False, 3.0, 6, None, "", ""],
    ["run", "left", None, False, True, 3.0, 8, None, "", ""],
    ["run34", "34", None, False, True, 3.0, 8, None, "", ""],
]
SPECIES = {
    "triceratops": {"box": [-2.2, 0, -4.6, 2.2, 4.8, 4.6], "walk": 1.6, "run": 6.3, "extra": [
        ["browse", "left", 0.0, True, False, 4.0, 8, 0.6, "browse", ""],
        ["look", "34", 0.0, True, False, 2.5, 4, 0.7, "look", ""],
        ["shake", "34", 0.0, True, False, 0.6, 6, 0.08, "shake", ""],
        ["paw", "left", 0.0, True, False, 1.0, 8, 0.14, "paw", ""],
        ["rest", "34b", 0.0, True, False, 3.0, 2, 0.5, "rest", ""],
        ["alarm", "left", 0.0, False, True, 2.0, 2, 0.5, "", ""],
        ["bellow", "left", 0.0, True, False, 1.0, 8, 0.3, "stand", "call_out"],
        ["gore", "left", 0.0, False, True, 2.0, 8, 0.09, "", "attack"],
    ]},
    "trex": {"box": [-2.6, 0, -6.6, 2.6, 6.2, 6.6], "walk": 2.2, "run": 7.5, "extra": [
        ["look", "34", 0.0, True, False, 2.5, 4, 0.7, "look", ""],
        ["sniff", "left", 0.0, True, False, 0.4, 8, 0.9, "sniff", ""],
        ["scratch", "left", 0.0, True, False, 1.0, 6, 0.2, "scratch", ""],
        ["rest", "34b", 0.0, True, False, 3.0, 2, 0.5, "rest", ""],
        ["alarm", "left", 0.0, False, True, 2.0, 2, 0.5, "", ""],
        ["roar", "left", 0.0, True, False, 1.0, 8, 0.4, "stand", "call_out"],
        ["roar34", "34", 0.0, True, False, 1.0, 8, 0.4, "stand", "call_out"],
        ["bite", "left", 0.0, False, True, 2.0, 10, 0.08, "", "attack"],
        ["bite34", "34", 0.0, False, True, 2.0, 10, 0.08, "", "attack"],
        ["bitelow", "left", 0.0, False, True, 2.0, 10, 0.08, "", "attack:1.0"],
        ["bitelow34", "34", 0.0, False, True, 2.0, 10, 0.08, "", "attack:1.0"],
        ["stomp34", "34", 0.0, False, True, 2.0, 10, 0.1, "", "stomp"],
        ["tail34", "34b", 0.0, False, True, 2.0, 10, 0.1, "", "tail_whip"],
        ["stomp", "left", 0.0, False, True, 2.0, 10, 0.1, "", "stomp"],
        ["tail", "top", 0.0, False, True, 2.0, 10, 0.1, "", "tail_whip"],
        ["shake", "34", 0.0, False, True, 2.0, 10, 0.1, "", "shake_prey"],
    ]},
}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("species")
    ap.add_argument("--out", default="")
    ap.add_argument("--size", type=int, default=384)
    ap.add_argument("--only", default="")
    ap.add_argument("--per-row", type=int, default=4)
    ap.add_argument("--box", default="")
    ap.add_argument("--port", default=os.environ.get("LIVE_PORT", "6072"))
    a = ap.parse_args()
    sp = SPECIES.get(a.species, {"box": [-1.5, 0, -2, 1.5, 3, 2], "walk": 1.0, "run": 4.0, "extra": []})
    out = os.path.abspath(a.out or os.path.join(tempfile.gettempdir(), "creature_shots_" + a.species))
    os.makedirs(out, exist_ok=True)
    only = [x for x in a.only.split(",") if x]
    shots = []
    for r in BASE + sp["extra"]:
        if only and r[0] not in only:
            continue
        v = r[2]
        if v is None:
            v = sp["run"] if r[0].startswith("run") else sp["walk"]
        dt = r[7]
        if dt is None:   # (a stride in the frames: about one cycle)
            dt = (1.3 if not r[0].startswith("run") else 0.6) / r[6]
        shots.append({"name": r[0], "view": r[1], "v": v, "idle": r[3], "alarm": r[4], "warm": r[5], "frames": r[6], "dt": dt,
                      "act": r[8], "call": r[9]})
    box = [float(x) for x in a.box.split(",")] if a.box else sp["box"]
    A = {"species": a.species, "out": out, "size": a.size, "box": box, "shots": shots}
    src = open(SNIP).read().replace("const A := {}", "const A := " + json.dumps(A), 1)
    with tempfile.NamedTemporaryFile("w", suffix=".gd", delete=False) as f:
        f.write(src)
        tmp = f.name
    env = dict(os.environ)
    env["LIVE_PORT"] = str(a.port)
    try:
        p = subprocess.run([sys.executable, LIVE, "run", "-f", tmp], capture_output=True, text=True, env=env, timeout=400, cwd=ROOT)
    finally:
        os.unlink(tmp)
    txt = p.stdout.strip()
    try:
        res = json.loads(txt)
        res = res.get("value", res) if isinstance(res, dict) else res
    except Exception:
        print(txt[-1500:], p.stderr[-500:])
        return 1
    if not isinstance(res, dict) or "files" not in res:
        print(str(res)[:1500])
        return 1
    from PIL import Image
    for name, paths in res["files"].items():
        ims = [Image.open(q).convert("RGB") for q in paths]
        if not ims:
            continue
        w, h = ims[0].size
        per = a.per_row if len(ims) > a.per_row else len(ims)
        sheet = Image.new("RGB", (w * per, h * ((len(ims) + per - 1) // per)))
        for i, im in enumerate(ims):
            sheet.paste(im, ((i % per) * w, (i // per) * h))
        sheet.save(os.path.join(out, "sheet_%s.png" % name))
        for q in paths:
            os.unlink(q)
        print("%-10s %d frames  lowest ankle %s" % (name, len(ims), res.get("lowest_ankle", {}).get(name, "")))
    print(out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
