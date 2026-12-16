#!/usr/bin/env python3
"""Assets made from reference art, measured against it (the asset-from-reference skill:
.claude/skills/asset-from-reference/SKILL.md - the workflow round these commands).

An asset's workspace: external/refs/<asset>/ (synced, git-ignored)
  asset.json      look, references (view -> image[@x,y,w,h]), palette, front, seed, params, real height
  refs/           the reference pictures as given (copied in)
  brief.md        the reading of the reference: views, parts, proportions, colours, what makes it itself
  corrections.md  the queue of corrections - the user's (U1, U2...) and the evaluator's (E1...), each open / done / no
  passes/NNN/     each pass's renders, overlays, sheet.png, scores.json, eval.md (the evaluator's report)
  log.md          a line a pass: its scores and what changed

Commands
  init <asset> --look NAME [--ref VIEW=IMAGE[@x,y,w,h]]... [--palette P] [--front -z] [--height METRES]
                     the workspace made (or its settings changed: given options replace those in asset.json)
  pass <asset> [--note "what changed"]     render + compare every reference view into the next passes/NNN/
  show <asset>                             the last pass's scores beside the one before (what got better or worse)
  notes <asset> [--port 6070]              the user's annotation strokes in Morpheas (open on the asset, in their
                     playtest) pulled into notes.json, S1 S2... - each matched to the parts it touches and put in
                     corrections.md; every later pass draws them on its renders (the sheets' third column)
  mark <asset> TAG=part[,part]... [--port 6070]   boxes drawn in Morpheas round those parts (a correction's - E3=neck:
                     orange; U/S: cyan) so the user sees in 3D what a correction is about; one undo step
  unmark <asset> [--port 6070]             those boxes taken away (the user's own strokes kept)
  render <look> [--views front,right,top,34] [--palette P] [--front -z] [--seed N] [--params JSON] [--out DIR]
  compare <look> --ref VIEW=IMAGE[@crop]... [render options] [--tag NAME]     a one-off pass outside a workspace
  measure IMAGE[@crop]                     the silhouette's box in pixels and its width:height
  palette IMAGE[@crop] [--n 8]             the main colours (sRGB hex + Color())
  profile IMAGE[@crop] --height M [--rows 24] [--side left|right|both]
                     the silhouette's half-width at each height, in metres (origin: bottom centre) - a lathe profile
                     for K.revolve, or a loft's widths (with depths from the side view's profile)
  outline IMAGE[@crop] --height M [--points 40]
                     the silhouette's outline simplified to N points, in metres (x right, y up, bottom centre at 0) -
                     for a plate / blade / fin / sail drawn exactly as the picture's

<look>: scripts/world/looks/<name>_look.gd, or a res:// / project path to a script with static build(seed, params).
VIEW: front back left right top bottom (orthographic, fitted) or 34 (front-left from above, perspective). The renders'
views are fixed (the look's front = -Z unless --front): front sees its face; left sees its left side, its front to
the picture's LEFT; right: its front to the RIGHT; top: its front UP. A reference drawn otherwise is turned to match:
IMAGE[@crop]:rot90|rot180|rot270|flipx|flipy (rot = clockwise).
--palette: the ec_materials palette the game draws it with (minoa, pirates, athens... - the look's header says).
The reference's background is its border's commonest colour cut by distance (--bg-tol, 40); a transparent picture's
alpha is used as it is.

Scores (each view with a reference; both silhouettes scaled to the same height and centred):
  iou     the outlines' overlap (1 = the same)          aspect  width:height, render over reference (1 = same)
  fill    how much of its box each fills (render / ref) widths   the width at 10 heights, render vs reference, in %
Bars for "matches" (the outline followed exactly): iou >= 0.97, aspect 0.99..1.01, every width within 2%, the outline's
distance (ref_trace: each reference outline point to the render's) mean <= 0.3% and max <= 1% of the height - its worst
grid cells listed. Every trace (traces.json - `trace`, below) is scored too: outline 0.3/1%, part 0.5/1.5%, shape and
line 1/2.5% (mean/max).
Sheets: a row a view - reference | render | render with its parts named | overlay (red: only the reference, cyan:
only the render, white: both) - a lettered grid (columns A-H, rows 1-8) on the first three for pointing: "front C4".
Renders go through my one bot window (LIVE_PORT, else 6072; tools/bot_window.py opens it) - never a window of its own.
"""
import datetime
import warnings
import json
import os
import shutil
import subprocess
import sys
import tempfile
from collections import Counter

from PIL import Image, ImageDraw, ImageFont

warnings.filterwarnings("ignore", category=DeprecationWarning)
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIVE = os.path.join(ROOT, "tools", "live.py")
RENDER = os.path.join(ROOT, "tools", "ref_render.gd")
FONT = os.path.join(ROOT, "assets", "fonts", "AtraposSans-Regular.ttf")
REFS = os.path.join(ROOT, "external", "refs")
GRID = 8
# a reference turned to match the render's view (IMAGE[@crop]:rot180): the renders' views are fixed - front: its face,
# left / right: its side with its front toward the picture's left / right edge... top: its front toward the top
TURNS = {"rot90": Image.Transpose.ROTATE_270, "rot180": Image.Transpose.ROTATE_180,
         "rot270": Image.Transpose.ROTATE_90, "flipx": Image.Transpose.FLIP_LEFT_RIGHT,
         "flipy": Image.Transpose.FLIP_TOP_BOTTOM}
ROWS = 10      # heights the widths are compared at


# --- arguments ---------------------------------------------------------------------------------------------------

def opt(args, name, default=None, many=False):
    out = []
    i = 0
    while i < len(args):
        if args[i] == name and i + 1 < len(args):
            out.append(args[i + 1])
            del args[i:i + 2]
            continue
        if args[i].startswith(name + "="):
            out.append(args[i].split("=", 1)[1])
            del args[i]
            continue
        i += 1
    if many:
        return out
    return out[-1] if out else default


def look_path(name):
    if name.startswith("res://"):
        return name
    if os.path.exists(os.path.join(ROOT, name)):
        return "res://" + os.path.relpath(os.path.join(ROOT, name), ROOT)
    p = "scripts/world/looks/%s_look.gd" % name
    if os.path.exists(os.path.join(ROOT, p)):
        return "res://" + p
    sys.exit("no look '%s' (tried %s)" % (name, p))


# --- pictures and silhouettes ------------------------------------------------------------------------------------

def load_crop(spec, base=ROOT):
    ops = []
    while ":" in spec.rsplit("/", 1)[-1] and spec.rsplit(":", 1)[1] in TURNS:
        spec, t = spec.rsplit(":", 1)
        ops.insert(0, t)
    path, crop = spec.rsplit("@", 1) if "@" in spec else (spec, None)
    path = os.path.expanduser(path)
    if not os.path.isabs(path):
        path = os.path.join(base, path)
    im = Image.open(path).convert("RGBA")
    if crop:
        x, y, w, h = [int(v) for v in crop.split(",")]
        im = im.crop((x, y, x + w, y + h))
    for t in ops:
        im = im.transpose(TURNS[t])
    return im


def mask_of(im, tol=40):
    """The silhouette: alpha where the picture has any, else everything far enough from the border's commonest colour."""
    w, h = im.size
    px = im.load()
    alpha = [px[x, y][3] for x in range(0, w, max(1, w // 64)) for y in range(0, h, max(1, h // 64))]
    if min(alpha) < 250:
        return im.getchannel("A").point(lambda a: 255 if a > 40 else 0)
    border = [px[x, 0] for x in range(w)] + [px[x, h - 1] for x in range(w)] + \
             [px[0, y] for y in range(h)] + [px[w - 1, y] for y in range(h)]
    q = Counter((r // 8, g // 8, b // 8) for r, g, b, _ in border).most_common(1)[0][0]
    bg = (q[0] * 8 + 4, q[1] * 8 + 4, q[2] * 8 + 4)
    m = Image.new("L", im.size, 0)
    mp = m.load()
    t2 = tol * tol
    for y in range(h):
        for x in range(w):
            r, g, b, _ = px[x, y]
            if (r - bg[0]) ** 2 + (g - bg[1]) ** 2 + (b - bg[2]) ** 2 > t2:
                mp[x, y] = 255
    return main_parts(m)


def main_parts(m, keep=0.05):
    """Only the silhouette's big pieces: connected areas under `keep` of the largest (a neighbouring view's edge caught
    by a crop, specks, a caption) dropped."""
    w, h = m.size
    px = m.load()
    seen = bytearray(w * h)
    comps = []
    for y0 in range(h):
        for x0 in range(w):
            if px[x0, y0] and not seen[y0 * w + x0]:
                stack = [(x0, y0)]
                seen[y0 * w + x0] = 1
                pts = []
                while stack:
                    x, y = stack.pop()
                    pts.append((x, y))
                    for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                        if 0 <= nx < w and 0 <= ny < h and px[nx, ny] and not seen[ny * w + nx]:
                            seen[ny * w + nx] = 1
                            stack.append((nx, ny))
                comps.append(pts)
    if len(comps) < 2:
        return m
    big = max(len(c) for c in comps)
    for c in comps:
        if len(c) < big * keep:
            for x, y in c:
                px[x, y] = 0
    return m


def fit(m, H=400):
    """A mask cropped to its silhouette, scaled to height H (width in proportion), centred on a wide canvas."""
    box = m.getbbox()
    if not box:
        return None, 0, 0
    c = m.crop(box)
    w, h = c.size
    nw = max(1, round(w * H / h))
    c = c.resize((nw, H), Image.NEAREST)
    W = max(2 * H, nw)
    out = Image.new("L", (W, H), 0)
    out.paste(c, ((W - nw) // 2, 0))
    return out, w, h


def row_span(m, y):
    """The leftmost and rightmost silhouette pixels on row y (None when the row is empty)."""
    w = m.size[0]
    px = m.load()
    xs = [x for x in range(w) if px[x, y]]
    return (xs[0], xs[-1]) if xs else None


def widths(m, n=ROWS):
    """The silhouette's width at n heights (bottom to top), over its height."""
    a, _, _ = fit(m)
    H = a.size[1]
    out = []
    for k in range(n):
        y = H - 1 - int((k + 0.5) * H / n)
        s = row_span(a, y)
        out.append(0.0 if s is None else (s[1] - s[0] + 1) / H)
    return out


def score(ref_m, ren_m):
    a, rw, rh = fit(ref_m)
    b, nw, nh = fit(ren_m)
    if a is None or b is None:
        return None
    W = max(a.size[0], b.size[0])
    A_ = Image.new("L", (W, a.size[1]))
    A_.paste(a, ((W - a.size[0]) // 2, 0))
    B_ = Image.new("L", (W, b.size[1]))
    B_.paste(b, ((W - b.size[0]) // 2, 0))
    ap, bp = A_.load(), B_.load()
    inter = union = 0
    over = Image.new("RGB", A_.size, (24, 26, 32))
    op = over.load()
    for y in range(A_.size[1]):
        for x in range(W):
            ia, ib = ap[x, y] > 0, bp[x, y] > 0
            if ia or ib:
                union += 1
                if ia and ib:
                    inter += 1
                    op[x, y] = (235, 235, 235)
                else:
                    op[x, y] = (230, 70, 60) if ia else (60, 200, 230)
    box = over.getbbox() or (0, 0, W, A_.size[1])
    over = over.crop((max(0, box[0] - 10), 0, min(W, box[2] + 10), A_.size[1]))
    fill_a = sum(1 for v in a.getdata() if v) / float(a.size[1] * (rw * a.size[1] / rh))
    fill_b = sum(1 for v in b.getdata() if v) / float(b.size[1] * (nw * b.size[1] / nh))
    wr, wn = widths(ref_m), widths(ren_m)
    rows = []
    for k in range(ROWS):
        d = (wn[k] - wr[k]) / wr[k] * 100.0 if wr[k] > 0.01 else 0.0
        rows.append([round((k + 0.5) / ROWS * 100), round(wr[k], 3), round(wn[k], 3), round(d, 1)])
    return {"iou": round(inter / union, 3) if union else 0.0,
            "aspect": round((nw / nh) / (rw / rh), 3),
            "fill": round(fill_b / fill_a, 3) if fill_a else 0.0,
            "widths": rows,
            "ref_px": [rw, rh], "render_px": [nw, nh]}, over


def passes_bar(s):
    """The silhouette matched: overlap >= 0.97, proportions within 1%, every height's width within 2% and - when the
    outline is measured (ref_trace) - its worst point within 1% of the height, on average 0.3%."""
    e = s.get("edge")
    p = s.get("pieces")
    if p and p[1] > p[0]:
        return False
    return (s["iou"] >= 0.97 and 0.99 <= s["aspect"] <= 1.01 and all(abs(r[3]) <= 2.0 for r in s["widths"])
            and (e is None or (e["max"] <= 1.0 and e["mean"] <= 0.3)))


def detached(boxes, grow=0.01):
    """The model's parts that touch nothing else: objects' boxes (model space) joined where they overlap (grown by
    `grow` of the model's size) - every group but the biggest is apart from the body. A box overlap doesn't prove
    contact, but a gap between boxes proves a gap: these are certainly loose."""
    ids = list(boxes)
    if len(ids) < 2:
        return []
    lo = [min(b[i] for b in boxes.values()) for i in range(3)]
    hi = [max(b[i + 3] for b in boxes.values()) for i in range(3)]
    g = grow * max(h - l for h, l in zip(hi, lo))
    par = list(range(len(ids)))

    def find(i):
        while par[i] != i:
            par[i] = par[par[i]]
            i = par[i]
        return i
    for i in range(len(ids)):
        a = boxes[ids[i]]
        for j in range(i + 1, len(ids)):
            b = boxes[ids[j]]
            if all(a[k] - g <= b[k + 3] and b[k] - g <= a[k + 3] for k in range(3)):
                par[find(i)] = find(j)
    groups = {}
    for i in range(len(ids)):
        groups.setdefault(find(i), []).append(ids[i])
    main = max(groups.values(), key=len)
    return sorted(x for grp in groups.values() if grp is not main for x in grp)


def pieces(mask, keep=0.0005):
    """How many separate pieces a silhouette has (specks under `keep` of the biggest ignored), and their areas."""
    import numpy as np
    import cv2
    n, lab, st, _ = cv2.connectedComponentsWithStats(np.asarray(mask, np.uint8), 8)
    areas = sorted((int(a) for a in st[1:, cv2.CC_STAT_AREA]), reverse=True)
    return [a for a in areas if a >= areas[0] * keep] if areas else []


def tracer():
    """tools/ref_trace.py (OpenCV / scipy / scikit-image) when this Python has them, else None."""
    try:
        import ref_trace
        return ref_trace
    except ImportError:
        return None


# --- the render (in the bot window) ------------------------------------------------------------------------------

def live_run(script, A, port):
    """A LiveLink snippet (one of tools/ref_*.gd, its `const A := {}` filled in) run in the game on `port`: its value."""
    src = open(script).read().replace("const A := {}", "const A := " + json.dumps(A), 1)
    with tempfile.NamedTemporaryFile("w", suffix=".gd", delete=False) as f:
        f.write(src)
        tmp = f.name
    env = dict(os.environ)
    env["LIVE_PORT"] = str(port)
    try:
        p = subprocess.run([sys.executable, LIVE, "run", "-f", tmp], capture_output=True, text=True, env=env,
                           timeout=240, cwd=ROOT)
    finally:
        os.unlink(tmp)
    txt = p.stdout.strip()
    try:
        res = json.loads(txt[txt.index("{"):])
    except ValueError:
        sys.exit("the game on port %s didn't answer:\n%s%s" % (port, txt, p.stderr))
    v = res.get("value", res)
    if not isinstance(v, dict) or "error" in v:
        sys.exit("failed: %s" % json.dumps(res)[:800])
    return v


def render(look, views, a):
    out = a["out"]
    os.makedirs(out, exist_ok=True)
    A = {"look": look, "seed": a.get("seed", 0), "params": a.get("params", {}), "views": views,
         "size": a.get("size", 1024), "out": out, "front": a.get("front", "-z"), "palette": a.get("palette", ""),
         "notes": a.get("notes", [])}
    src = open(RENDER).read().replace("const A := {}", "const A := " + json.dumps(A), 1)
    with tempfile.NamedTemporaryFile("w", suffix=".gd", delete=False) as f:
        f.write(src)
        tmp = f.name
    env = dict(os.environ)
    env.setdefault("LIVE_PORT", "6072")
    try:
        p = subprocess.run([sys.executable, LIVE, "run", "-f", tmp], capture_output=True, text=True, env=env,
                           timeout=240, cwd=ROOT)
    finally:
        os.unlink(tmp)
    txt = p.stdout.strip()
    try:
        res = json.loads(txt[txt.index("{"):])
    except ValueError:
        sys.exit("the bot window didn't answer (open it: python3 tools/bot_window.py):\n" + txt + p.stderr)
    v = res.get("value", res)
    if not isinstance(v, dict) or "error" in v or "files" not in v:
        sys.exit("render failed (the look's error is in `LIVE_PORT=6072 python3 tools/live.py log`): %s"
                 % json.dumps(res)[:800])
    return v


# --- sheets ------------------------------------------------------------------------------------------------------

def font(n):
    try:
        return ImageFont.truetype(FONT, n)
    except OSError:
        return ImageFont.load_default()


def on_grey(im):
    bg = Image.new("RGBA", im.size, (58, 62, 70, 255))
    bg.alpha_composite(im.convert("RGBA"))
    return bg.convert("RGB")


def gridded(im, mask=None):
    """A copy with a lettered grid (A-H across, 1-8 down) over the silhouette's box (else the whole picture)."""
    im = im.convert("RGB").copy()
    box = (mask.getbbox() if mask is not None else None) or (0, 0) + im.size
    x0, y0, x1, y1 = box
    d = ImageDraw.Draw(im)
    f = font(max(14, (x1 - x0) // 28))
    for i in range(GRID + 1):
        x = x0 + (x1 - x0) * i / GRID
        y = y0 + (y1 - y0) * i / GRID
        d.line([(x, y0), (x, y1)], fill=(255, 220, 60), width=1)
        d.line([(x0, y), (x1, y)], fill=(255, 220, 60), width=1)
    for i in range(GRID):
        d.text((x0 + (x1 - x0) * (i + 0.5) / GRID - 4, max(0, y0 - 18)), "ABCDEFGH"[i], fill=(255, 220, 60), font=f)
        d.text((max(0, x0 - 16), y0 + (y1 - y0) * (i + 0.5) / GRID - 8), str(i + 1), fill=(255, 220, 60), font=f)
    return im


def labelled(im, labels):
    im = im.copy()
    d = ImageDraw.Draw(im)
    f = font(14)
    seen = set()
    for name, x, y in labels:
        key = (x // 18, y // 18)
        if key in seen:      # (two names on the same spot: the first only)
            continue
        seen.add(key)
        t = name.split("/")[-1] if len(name) > 18 else name
        d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=(255, 80, 200))
        tw = d.textlength(t, font=f)
        d.rectangle([x + 5, y - 9, x + 9 + tw, y + 9], fill=(0, 0, 0))
        d.text((x + 7, y - 8), t, fill=(255, 160, 230), font=f)
    return im


def stroked(im, strokes):
    """The user's Morpheas strokes drawn over a render, each named (S1, S2...) at its start."""
    im = im.copy()
    d = ImageDraw.Draw(im)
    f = font(15)
    for sid, c, line in strokes:
        if len(line) < 1:
            continue
        col = "#" + c.lstrip("#")[:6]
        pts = [tuple(q) for q in line]
        if len(pts) > 1:
            d.line(pts, fill=col, width=3)
        x, y = pts[0]
        d.rectangle([x - 2, y - 20, x + 26, y - 2], fill=(0, 0, 0))
        d.text((x, y - 20), sid, fill=col, font=f)
    return im


def sheet(rows, path, cell=380):
    f = font(16)
    H = cell + 58
    img = Image.new("RGB", (cell * 4 + 50, H * len(rows) + 10), (20, 22, 27))
    d = ImageDraw.Draw(img)
    for i, (view, ims, lines) in enumerate(rows):
        for j, im in enumerate(ims):
            if im is None:
                continue
            t = im.copy()
            t.thumbnail((cell, cell))
            img.paste(t, (10 + j * (cell + 10) + (cell - t.size[0]) // 2, 10 + i * H + (cell - t.size[1]) // 2))
        for k, ln in enumerate(lines[:2]):
            d.text((12, 10 + i * H + cell + 4 + k * 22), (view + "   " if k == 0 else "") + ln,
                   fill=(220, 225, 235), font=f)
    img.save(path)


def run_compare(look, refs, a, out, tag, base=ROOT):
    views = list(a.get("views") or [])
    for v in refs:
        if v not in views:
            views.append(v)
    if not views:
        views = ["front", "right", "top", "34"]
    if "34" not in views:
        views.append("34")
    a = dict(a)
    a["out"] = out
    res = render(look, views, a)
    head = "%s (%s): bounds %s m, %s objects, %s faces, %s triangles" % (
        look, res.get("kind"), " x ".join("%.2f" % s for s in res["bounds"][3:]), res.get("objects", "-"),
        res.get("faces", "-"), res.get("triangles"))
    print(head)
    scores = {"look": look, "bounds": res["bounds"], "objects": res.get("objects"), "faces": res.get("faces"),
              "triangles": res.get("triangles"), "m_per_px": res.get("m_per_px", {}), "labels": res.get("labels", {}),
              "boxes": res.get("boxes", {}), "touch": res.get("touch", {}), "views": {}}
    loose = detached(res.get("boxes", {}))
    scores["detached"] = loose
    if loose:
        print("DETACHED (a gap between them and the body - not allowed unless the reference shows it): " +
              ", ".join(loose))
    for sid, parts in res.get("touch", {}).items():
        print("  stroke %s touches: %s" % (sid, ", ".join(parts) or "(no part - empty space: something missing there?)"))
    rows = []
    print("%-7s %6s %7s %6s  %s" % ("view", "iou", "aspect", "fill", "outline / widths (each off by more than 2%: height%: render vs ref)"))
    for v in views:
        ren = Image.open(res["files"][v]).convert("RGBA")
        ren_m = mask_of(ren)
        named = stroked(labelled(on_grey(ren), res.get("labels", {}).get(v, [])), res.get("strokes", {}).get(v, []))
        if v not in refs:
            rows.append((v, [None, gridded(on_grey(ren), ren_m), named, None], ["(no reference)"]))
            continue
        ref = load_crop(refs[v], base)
        T = tracer()
        if T is not None:
            import numpy as np
            ref_m = Image.fromarray((T.mask_np(np.array(ref), a.get("bg_tol", 40)) * 255).astype("uint8"))
        else:
            ref_m = mask_of(ref, a.get("bg_tol", 40))
        bb = ref_m.getbbox()
        if bb:   # (shown and saved cut to its silhouette and a margin: no neighbouring view's edge in the picture)
            g = max(bb[2] - bb[0], bb[3] - bb[1]) // 20
            bb = (max(0, bb[0] - g), max(0, bb[1] - g), min(ref.size[0], bb[2] + g), min(ref.size[1], bb[3] + g))
            ref, ref_m = ref.crop(bb), ref_m.crop(bb)
            clean = Image.new("RGBA", ref.size, (255, 255, 255, 255))
            clean.paste(ref, (0, 0), ref_m)
            ref = clean if ref.getchannel("A").getextrema()[0] > 250 else ref
        ref.save(os.path.join(out, "ref_%s.png" % v))
        s = score(ref_m, ren_m)
        if s is None:
            rows.append((v, [ref.convert("RGB"), on_grey(ren), named, None], ["no silhouette in one of them"]))
            continue
        sc, over = s
        over.save(os.path.join(out, "overlay_%s.png" % v))
        if T is not None:
            sc["edge"] = T.edge_score(np.array(ref_m) > 0, np.array(ren_m) > 0)
            # (ref_m: only the reference's big pieces kept - counted again from its raw mask for the pieces check)
            raw = np.array(ref_m) > 0
            pr, pn = pieces(raw), pieces(np.array(ren_m) > 0)
            sc["pieces"] = [len(pr), len(pn)]
            if len(pn) > len(pr):
                print("  %s: the render has %d separate pieces, the reference %d - something hangs loose in this view"
                      " (overlay_%s.png: the cyan islands)" % (v, len(pn), len(pr), v))
        scores["views"][v] = sc
        off = ["%d%%: %+.0f%%" % (r[0], r[3]) for r in sc["widths"] if abs(r[3]) > 2.0]
        e = sc.get("edge") or {}
        print("%-7s %6.3f %7.3f %6.3f  outline off mean %s%% max %s%%%s; widths: %s%s" % (
            v, sc["iou"], sc["aspect"], sc["fill"], e.get("mean", "-"), e.get("max", "-"),
            (" - worst cells " + " ".join("%s %.1f%%" % c for c in e["cells"][:8])) if e.get("cells") else "",
            ", ".join(off) or "ok", "   MATCH" if passes_bar(sc) else ""))
        rows.append((v, [gridded(ref, ref_m), gridded(on_grey(ren), ren_m), named, over],
                     ["iou %.3f   aspect %.3f   outline off: mean %s%% max %s%%%s" % (
                         sc["iou"], sc["aspect"], e.get("mean", "-"), e.get("max", "-"),
                         "   MATCH" if passes_bar(sc) else ""),
                      "worst cells: " + (" ".join("%s %.1f%%" % c for c in e.get("cells", [])[:10]) or "none") +
                      "   widths off: " + (", ".join(off) or "none over 2%")]))
    sp = os.path.join(out, "sheet%s.png" % ("_" + tag if tag else ""))
    sheet(rows, sp)
    json.dump(scores, open(os.path.join(out, "scores%s.json" % ("_" + tag if tag else "")), "w"), indent=1)
    print("sheet: " + sp)
    return scores, head


# --- the workspace -----------------------------------------------------------------------------------------------

BRIEF = """# {asset} - the reading of the reference

(Written before any code, kept current. Measurements from `python3 tools/ref_compare.py measure|profile|outline`.)

## The references
- view -> picture (crop): what it shows, what it doesn't, where the pictures disagree

## What makes it itself
- the 3-5 features someone would recognise it by - the ones to get exactly right first

## Size and proportions
- real height / length (and why: a person beside it, a door, the game's scale)
- each main proportion as a ratio of the height, measured, with the picture it's measured on

## Parts (the build order: big masses first)
- part: its form (lathe from a traced profile / loft through measured sections / a plate on a traced outline /
  a swept tube along a curve...), where it joins, which grid cells it covers on which view

## Colours and materials
- `ref_compare.py palette` -> the colours; which material family each goes to

## Not in the picture (decided, not guessed)
- the hidden sides, inside, thickness - and the reason for each choice
"""

CORRECTIONS = """# {asset} - corrections

The queue, worked top to bottom; the user's always first. One line each:
  - [ ] U1 (front C4) the neck is 10% too thin at its top - wider to match the reference
  - [x] E3 (right, widths 40-60%) the belly bulges out 8% too far   -> pass 004: BELLY_R 0.42 -> 0.39
  - [-] E5 ... (not done: why)
Where: a view + grid cells (the sheets' A-H / 1-8), or a part's name (the sheets' pink labels), or a const of the
look. What: a number when there is one (%, metres, degrees) - "bigger" is not a correction.

## Open

## Done
"""


def ws_dir(asset):
    return os.path.join(REFS, asset)


def ws_load(asset):
    p = os.path.join(ws_dir(asset), "asset.json")
    if not os.path.exists(p):
        sys.exit("no workspace '%s' (make it: ref_compare.py init %s --look NAME --ref VIEW=IMAGE)" % (asset, asset))
    return json.load(open(p))


def cmd_init(args):
    asset = args.pop(0)
    d = ws_dir(asset)
    os.makedirs(os.path.join(d, "refs"), exist_ok=True)
    os.makedirs(os.path.join(d, "passes"), exist_ok=True)
    p = os.path.join(d, "asset.json")
    cfg = json.load(open(p)) if os.path.exists(p) else {"asset": asset, "refs": {}, "front": "-z", "palette": "",
                                                         "seed": 0, "params": {}, "height": 0.0, "views": []}
    look = opt(args, "--look")
    if look:
        cfg["look"] = look
    for spec in opt(args, "--ref", many=True):
        view, img = spec.split("=", 1)
        path, crop = img.rsplit("@", 1) if "@" in img else (img, None)
        src = os.path.expanduser(path)
        if not os.path.isabs(src):
            src = os.path.join(ROOT, src)
        dst = os.path.join(d, "refs", os.path.basename(src))
        if os.path.abspath(src) != os.path.abspath(dst):
            shutil.copy2(src, dst)
        cfg["refs"][view] = "refs/" + os.path.basename(src) + ("@" + crop if crop else "")
    for k, cast in (("palette", str), ("front", str), ("seed", int), ("height", float)):
        v = opt(args, "--" + k)
        if v is not None:
            cfg[k] = cast(v)
    v = opt(args, "--params")
    if v:
        cfg["params"] = json.loads(v)
    v = opt(args, "--views")
    if v:
        cfg["views"] = v.split(",")
    json.dump(cfg, open(p, "w"), indent=1)
    for name, text in (("brief.md", BRIEF), ("corrections.md", CORRECTIONS)):
        q = os.path.join(d, name)
        if not os.path.exists(q):
            open(q, "w").write(text.format(asset=asset))
    if not os.path.exists(os.path.join(d, "log.md")):
        open(os.path.join(d, "log.md"), "w").write("# %s - passes\n\n" % asset)
    print("workspace: " + d)
    print(json.dumps(cfg, indent=1))


def cmd_pass(args):
    asset = args.pop(0)
    note = opt(args, "--note", "")
    cfg = ws_load(asset)
    if not cfg.get("look"):
        sys.exit("asset.json has no look yet (init %s --look NAME)" % asset)
    d = ws_dir(asset)
    n = 1 + max([int(x) for x in os.listdir(os.path.join(d, "passes")) if x.isdigit()] or [0])
    out = os.path.join(d, "passes", "%03d" % n)
    os.makedirs(out, exist_ok=True)
    np_ = os.path.join(d, "notes.json")
    cfg["notes"] = json.load(open(np_)).get("strokes", []) if os.path.exists(np_) else []
    scores, head = run_compare(look_path(cfg["look"]), cfg["refs"], cfg, out, "", d)
    T = tracer()
    if T is not None and T.traces_load(asset):
        cfg["_out"] = out
        renders = {v: os.path.join(out, "render_%s.png" % v) for v in cfg["refs"]}
        ts = T.score_traces(asset, cfg, d, renders)
        for k in ts:
            ts[k].pop("_da", None)
            ts[k].pop("_a", None)
        scores["traces"] = ts
        bad = {k: v for k, v in ts.items() if not v["ok"]}
        print("traces: %d of %d within their bars (pictures: traces_<view>.png)" % (len(ts) - len(bad), len(ts)))
        for k, v in sorted(bad.items(), key=lambda kv: -(kv[1]["max"] or 99)):
            print("  %-28s %s" % (k, "NOT FOUND in the render" if v.get("missing") else
                                  "off: mean %.2f%% max %.2f%% (bars %s / %s)" % (
                                      v["mean"], v["max"], *T.BARS[T.traces_load(asset)[k]["kind"]])))
    scores["note"] = note
    scores["when"] = datetime.datetime.now().isoformat(timespec="seconds")
    json.dump(scores, open(os.path.join(out, "scores.json"), "w"), indent=1)
    vs = scores["views"]
    line = "- pass %03d %s: %s; %s%s\n" % (
        n, scores["when"], ", ".join("%s iou %.3f aspect %.3f" % (v, s["iou"], s["aspect"]) for v, s in vs.items())
        or "no reference views", "%s faces" % scores.get("faces"), (" - " + note) if note else "")
    open(os.path.join(d, "log.md"), "a").write(line)
    print("pass %03d: %s" % (n, out))
    tr_ok = all(v["ok"] for v in scores.get("traces", {}).values()) and not scores.get("detached")
    if vs and all(passes_bar(s) for s in vs.values()) and tr_ok:
        print("every view meets the outline bars and every trace its own - now the user's eye")


def cmd_show(args):
    asset = args.pop(0)
    d = os.path.join(ws_dir(asset), "passes")
    ps = sorted(x for x in os.listdir(d) if x.isdigit())
    if not ps:
        sys.exit("no passes yet")
    last = json.load(open(os.path.join(d, ps[-1], "scores.json")))
    prev = json.load(open(os.path.join(d, ps[-2], "scores.json"))) if len(ps) > 1 else None
    print("pass %s%s  (%s faces)" % (ps[-1], " vs %s" % ps[-2] if prev else "", last.get("faces")))
    for v, s in last["views"].items():
        p = prev["views"].get(v) if prev else None
        dd = lambda k: (" (%+.3f)" % (s[k] - p[k])) if p else ""
        print("  %-6s iou %.3f%s  aspect %.3f%s  fill %.3f%s" % (v, s["iou"], dd("iou"), s["aspect"], dd("aspect"),
                                                                 s["fill"], dd("fill")))
        for r in s["widths"]:
            if abs(r[3]) > 5.0:
                print("         at %d%% height: render %.3f vs reference %.3f (%+.0f%%)" % (r[0], r[2], r[1], r[3]))
    print("sheet: " + os.path.join(d, ps[-1], "sheet.png"))


def cmd_notes(args):
    """The user's strokes in Morpheas (their playtest: port 6070 unless --port) into the workspace and the queue."""
    asset = args.pop(0)
    port = int(opt(args, "--port", "6070"))
    d = ws_dir(asset)
    ws_load(asset)
    v = live_run(os.path.join(ROOT, "tools", "ref_morpheas.gd"), {"op": "pull"}, port)
    st = v.get("strokes", [])
    json.dump({"entry": v.get("entry"), "source": v.get("source"), "strokes": st,
               "when": datetime.datetime.now().isoformat(timespec="seconds")},
              open(os.path.join(d, "notes.json"), "w"), indent=1)
    print("%d strokes from Morpheas (entry %s, %s) -> %s" % (len(st), v.get("entry"), v.get("source"),
                                                           os.path.join(d, "notes.json")))
    # which parts they touch: from the last pass's boxes
    boxes = last_scores(asset).get("boxes", {})
    cp = os.path.join(d, "corrections.md")
    text = open(cp).read()
    added = 0
    for s_ in st:
        hit = []
        for pid, b in boxes.items():
            g = 0.03 * max(b[3] - b[0], b[4] - b[1], b[5] - b[2])
            if any(b[0] - g <= q[0] <= b[3] + g and b[1] - g <= q[1] <= b[4] + g and b[2] - g <= q[2] <= b[5] + g
                   for q in s_["pts"]):
                hit.append(pid)
        print("  %s: %d points, touches %s" % (s_["id"], len(s_["pts"]), ", ".join(hit) or "no part"))
        tag = "%s (Morpheas stroke" % s_["id"]
        if tag not in text:
            line = "- [ ] %s; parts: %s) - " % (s_["id"] + " (Morpheas stroke", ", ".join(hit) or "none") + \
                   "(what's wrong there: the user's words, else ask)\n"
            text = text.replace("## Open\n", "## Open\n" + line, 1)
            added += 1
    open(cp, "w").write(text)
    print("%d new in corrections.md (the user's strokes: worked first)" % added)


def last_scores(asset):
    d = os.path.join(ws_dir(asset), "passes")
    ps = sorted(x for x in os.listdir(d) if x.isdigit()) if os.path.isdir(d) else []
    return json.load(open(os.path.join(d, ps[-1], "scores.json"))) if ps else {}


def cmd_mark(args, op="mark"):
    """Boxes drawn in Morpheas round the parts a correction is about: mark <asset> TAG=part[,part]... [--port 6070]."""
    asset = args.pop(0)
    port = int(opt(args, "--port", "6070"))
    marks = []
    if op == "mark":
        boxes = last_scores(asset).get("boxes", {})
        if not boxes:
            sys.exit("no part boxes yet: run a pass first")
        for spec in args:
            tag, parts = spec.split("=", 1)
            col = "40e6ff" if tag.startswith("U") or tag.startswith("S") else "ff8a20"
            for pid in parts.split(","):
                ids = [k for k in boxes if k == pid or k.endswith("/" + pid) or k.startswith(pid + "/")]
                if not ids:
                    sys.exit("no part '%s' (the parts: %s)" % (pid, ", ".join(sorted(boxes))))
                for k in ids:
                    marks.append({"tag": tag, "c": col, "box": boxes[k]})
    v = live_run(os.path.join(ROOT, "tools", "ref_morpheas.gd"), {"op": op, "marks": marks}, port)
    print("%s: %s boxes; %s strokes in Morpheas now (one undo step)" % (op, v.get("marked"), v.get("strokes")))


# --- tracing the reference ---------------------------------------------------------------------------------------

def cmd_profile(args):
    height = float(opt(args, "--height", "1.0"))
    n = int(opt(args, "--rows", "24"))
    side = opt(args, "--side", "both")
    im = load_crop(args[0])
    m = mask_of(im, int(opt(args, "--bg-tol", "40")))
    box = m.getbbox()
    if not box:
        sys.exit("no silhouette found")
    x0, y0, x1, y1 = box
    cx = (x0 + x1 - 1) / 2.0
    k = height / (y1 - y0)
    print("# %s: %d x %d px, %.4f m a pixel; y up from the bottom, r = half-width (%s)" % (args[0], x1 - x0, y1 - y0,
                                                                                      k, side))
    pts = []
    for i in range(n + 1):
        y = y1 - 1 - round(i * (y1 - y0 - 1) / n)
        s = row_span(m, y)
        if s is None:
            continue
        r = {"left": cx - s[0], "right": s[1] - cx, "both": (s[1] - s[0] + 1) / 2.0}[side]
        off = ((s[0] + s[1]) / 2.0 - cx) * k
        pts.append((round(max(r, 0) * k, 4), round((y1 - 1 - y) * k, 4), round(off, 4)))
    print("# y        r        centre offset")
    for r, y, off in pts:
        print("%8.4f %8.4f %8.4f" % (y, r, off))
    print("const PROFILE := PackedVector2Array([%s])   # (r, y)" % ", ".join("Vector2(%.4f, %.4f)" % (r, y)
                                                                           for r, y, _ in pts))


def trace(m):
    """The silhouette's outer boundary, clockwise from its top-left pixel (Moore neighbour tracing)."""
    w, h = m.size
    px = m.load()
    on = lambda x, y: 0 <= x < w and 0 <= y < h and px[x, y] > 0
    start = None
    for y in range(h):
        for x in range(w):
            if on(x, y):
                start = (x, y)
                break
        if start:
            break
    if not start:
        return []
    nb = [(-1, 0), (-1, -1), (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1)]
    out = [start]
    cur, back = start, 0
    for _ in range(w * h * 2):
        found = False
        for i in range(8):
            k = (back + i) % 8
            nx, ny = cur[0] + nb[k][0], cur[1] + nb[k][1]
            if on(nx, ny):
                cur = (nx, ny)
                back = (k + 6) % 8
                found = True
                break
        if not found or cur == start:
            break
        out.append(cur)
    return out


def simplify(pts, n):
    """Douglas-Peucker, its tolerance raised until at most n points are left."""
    def dp(seg, tol):
        if len(seg) < 3:
            return seg
        (ax, ay), (bx, by) = seg[0], seg[-1]
        L = max(1e-9, ((bx - ax) ** 2 + (by - ay) ** 2) ** 0.5)
        far, fi = -1.0, 0
        for i in range(1, len(seg) - 1):
            px_, py_ = seg[i]
            dd = abs((bx - ax) * (ay - py_) - (ax - px_) * (by - ay)) / L
            if dd > far:
                far, fi = dd, i
        if far <= tol:
            return [seg[0], seg[-1]]
        return dp(seg[:fi + 1], tol)[:-1] + dp(seg[fi:], tol)
    half = len(pts) // 2
    tol = 0.5
    while True:
        out = dp(pts[:half + 1], tol)[:-1] + dp(pts[half:] + [pts[0]], tol)[:-1]
        if len(out) <= n or tol > 1e4:
            return out
        tol *= 1.3


def cmd_outline(args):
    height = float(opt(args, "--height", "1.0"))
    n = int(opt(args, "--points", "40"))
    im = load_crop(args[0])
    m = mask_of(im, int(opt(args, "--bg-tol", "40")))
    box = m.getbbox()
    if not box:
        sys.exit("no silhouette found")
    x0, y0, x1, y1 = box
    k = height / (y1 - y0)
    cx = (x0 + x1 - 1) / 2.0
    pts = simplify(trace(m), n)
    q = [(round((x - cx) * k, 4), round((y1 - 1 - y) * k, 4)) for x, y in pts]
    q.reverse()      # (counter-clockwise, y up)
    print("# %s: %d points, %.4f m a pixel, x right / y up from the bottom centre (counter-clockwise)" % (
        args[0], len(q), k))
    print("const OUTLINE := PackedVector2Array([%s])" % ", ".join("Vector2(%.4f, %.4f)" % p for p in q))


VENV = os.path.expanduser("~/.local/share/space-atrapos-art/venv/bin/python")


def main():
    args = sys.argv[1:]
    if not args or args[0] in ("-h", "--help"):
        print(__doc__)
        T = tracer()
        if T is not None:
            print(T.__doc__)
            for k, fn in T.COMMANDS.items():
                if fn.__doc__:
                    print("  " + fn.__doc__.strip())
        return
    cmd = args.pop(0)
    T = tracer()
    if T is not None and cmd in T.COMMANDS:
        return T.COMMANDS[cmd](args)
    if cmd == "init":
        return cmd_init(args)
    if cmd == "pass":
        return cmd_pass(args)
    if cmd == "show":
        return cmd_show(args)
    if cmd == "notes":
        return cmd_notes(args)
    if cmd == "mark":
        return cmd_mark(args)
    if cmd == "unmark":
        return cmd_mark(args, "unmark")
    if cmd == "profile":
        return cmd_profile(args)
    if cmd == "outline":
        return cmd_outline(args)
    if cmd == "palette":
        n = int(opt(args, "--n", "8"))
        im = load_crop(args[0])
        m = mask_of(im)
        px = [p[:3] for p, k in zip(im.getdata(), m.getdata()) if k]
        q = Image.new("RGB", (len(px), 1))
        q.putdata(px)
        q = q.quantize(colors=n, method=Image.Quantize.MEDIANCUT)
        pal = q.getpalette()
        for c, i in sorted(q.getcolors(), reverse=True):
            r, g, b = pal[i * 3:i * 3 + 3]
            print("#%02x%02x%02x  Color(%.3f, %.3f, %.3f)  %4.1f%%" % (r, g, b, r / 255, g / 255, b / 255,
                                                                     100.0 * c / len(px)))
        return
    if cmd == "measure":
        im = load_crop(args[0])
        m = mask_of(im, int(opt(args, "--bg-tol", "40")))
        box = m.getbbox()
        if not box:
            sys.exit("no silhouette found")
        w, h = box[2] - box[0], box[3] - box[1]
        print("silhouette at x %d..%d, y %d..%d: %d x %d px, width:height %.3f" % (box[0], box[2], box[1], box[3],
                                                                                 w, h, w / h))
        return
    if cmd not in ("render", "compare"):
        sys.exit(__doc__)
    refs = dict(r.split("=", 1) for r in opt(args, "--ref", many=True))
    tag = opt(args, "--tag", "a")
    views = opt(args, "--views")
    a = {"seed": int(opt(args, "--seed", "0")), "params": json.loads(opt(args, "--params", "{}")),
         "size": int(opt(args, "--size", "1024")), "front": opt(args, "--front", "-z"),
         "palette": opt(args, "--palette", ""), "bg_tol": int(opt(args, "--bg-tol", "40")),
         "views": views.split(",") if views else []}
    name = args[0]
    base = os.path.basename(name).replace("_look.gd", "").replace(".gd", "")
    out = os.path.abspath(os.path.expanduser(opt(args, "--out", "~/.cache/space-atrapos-refs/" + base)))
    if cmd == "render":
        a["out"] = out
        res = render(look_path(name), a["views"] or ["front", "right", "top", "34"], a)
        print(json.dumps({k: res[k] for k in ("kind", "bounds", "faces", "triangles", "files") if k in res}, indent=1))
        return
    run_compare(look_path(name), refs, a, out, tag)


if __name__ == "__main__":
    # the tracing (OpenCV, scipy, scikit-image) lives in the art venv: run there when this Python hasn't them
    if tracer() is None and os.path.exists(VENV) and os.environ.get("REF_VENV") != "1":
        os.environ["REF_VENV"] = "1"
        os.execv(VENV, [VENV, os.path.abspath(__file__)] + sys.argv[1:])
    main()
