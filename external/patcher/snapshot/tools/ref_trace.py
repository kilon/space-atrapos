#!/usr/bin/env python3
"""Precise tracing of reference pictures (the asset-from-reference skill; run through tools/ref_compare.py - these
commands need the art venv's OpenCV / scipy / scikit-image, ref_compare.py switches to it by itself).

One frame for everything: a view's silhouette box. u = (x - the box's centre) / its height, v = (its bottom - y) /
its height (0 at the bottom, 1 at the top). The model's frame comes from the workspace: height H (asset.json), length
L (the side view's width:height x H), width X (the front view's x H); its origin on the ground under its centre. A
view's axes in the model (looking at it from that side): left: right +Z up +Y | right: -Z, +Y | front: -X, +Y |
back: +X, +Y | top: +X, -Z | bottom: -X, -Z. A traced point maps to the model exactly when the model's silhouette
fills the same box - which is what the outline bar asks.

Kinds of trace (each kept in traces.json under its name, a view each - the same name traced in two views gives 3D):
  outline   the whole silhouette's boundary, every pixel (the 100% match: scored each pass)
  part      the silhouette inside a region, closed along the region's edge (a foot, a horn, the frill's rim)
  shape     a closed shape inside the silhouette told by its shading (an eye, a nostril, a nail, a scale): the
            component of the region's darker (--dark) or lighter (--light) pixels nearest the region's centre - or
            (--ring) the loop of creases round the region's centre - rays from it, the first crease on each (--nth 2:
            the second - an eye's socket round its lids)
  line      open lines of shadow (the mouth's line, a wrinkle, a skin fold, a crease): the region's dark ridges
            (black-hat) thinned to one pixel and traced (--light: bright ridges)
Regions: grid cells of the sheets ("C4" / "C4:D5" - the 8 x 8 grid over the silhouette's box) or pixels "x,y,w,h" of
the view's crop. `features` finds the candidates over the whole silhouette (creases L1.., blobs B1..) and numbers them
in a picture; `trace ... --from L7` keeps one under a name.
"""
import json
import os
import sys

import cv2
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree
from skimage.filters import sato
from skimage.morphology import skeletonize

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ref_compare as RC  # noqa: E402

AXES = {  # view: (screen right, screen up) as model axes (+1 / -1 on x, y, z)
    "left": ((0, 0, 1), (0, 1, 0)), "right": ((0, 0, -1), (0, 1, 0)),
    "front": ((-1, 0, 0), (0, 1, 0)), "back": ((1, 0, 0), (0, 1, 0)),
    "top": ((1, 0, 0), (0, 0, -1)), "bottom": ((-1, 0, 0), (0, 0, -1)),
}
BARS = {"outline": (0.3, 1.0), "part": (0.5, 1.5), "shape": (1.0, 2.5), "line": (1.0, 2.5)}  # mean, max: % of height
COLOURS = [(0, 220, 255), (255, 90, 200), (120, 255, 90), (255, 200, 40), (160, 120, 255), (255, 120, 60)]


# --- pictures, masks, the frame ----------------------------------------------------------------------------------

def mask_np(rgba, tol=40):
    """The silhouette (bool HxW): alpha if the picture has any, else far from the border's commonest colour; only its
    big pieces (under 5% of the largest dropped)."""
    a = rgba[..., 3]
    if a.min() < 250:
        m = a > 40
    else:
        rgb = rgba[..., :3].astype(np.int32)
        border = np.concatenate([rgb[0], rgb[-1], rgb[:, 0], rgb[:, -1]])
        q = border // 8
        keys, counts = np.unique(q[:, 0] * 1024 + q[:, 1] * 32 + q[:, 2], return_counts=True)
        k = keys[counts.argmax()]
        bg = np.array([k // 1024, (k // 32) % 32, k % 32]) * 8 + 4
        m = ((rgb - bg) ** 2).sum(-1) > tol * tol
    n, lab, st, _ = cv2.connectedComponentsWithStats(m.astype(np.uint8), 8)
    if n > 2:
        areas = st[1:, cv2.CC_STAT_AREA]
        keep = np.zeros(n, bool)
        keep[1:] = areas >= areas.max() * 0.05
        m = keep[lab]
    return m


def frame_of(m):
    ys, xs = np.nonzero(m)
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    return {"x0": int(x0), "x1": int(x1), "y0": int(y0), "y1": int(y1), "h": float(y1 - y0),
            "cx": (x0 + x1) / 2.0}


def to_uv(pts, f):
    p = np.asarray(pts, float).reshape(-1, 2)
    return np.stack([(p[:, 0] + 0.5 - f["cx"]) / f["h"], (f["y1"] - p[:, 1] - 0.5) / f["h"]], 1)


def from_uv(uv, f):
    q = np.asarray(uv, float).reshape(-1, 2)
    return np.stack([q[:, 0] * f["h"] + f["cx"] - 0.5, f["y1"] - q[:, 1] * f["h"] - 0.5], 1)


def ws(asset):
    d = RC.ws_dir(asset)
    return d, RC.ws_load(asset)


def view_img(cfg, d, view):
    if view not in cfg["refs"]:
        sys.exit("no %s reference in the workspace (asset.json refs: %s)" % (view, ", ".join(cfg["refs"])))
    im = RC.load_crop(cfg["refs"][view], d)
    rgba = np.array(im)
    m = mask_np(rgba, cfg.get("bg_tol", 40))
    return rgba, m


def model_size(cfg, d):
    """(X, H, L): the model's width, height, length from the references' silhouettes and the height."""
    H = float(cfg.get("height") or 1.0)
    asp = {}
    for v in cfg["refs"]:
        _, m = view_img(cfg, d, v)
        f = frame_of(m)
        asp[v] = (f["x1"] - f["x0"]) / f["h"]
    L = H * asp.get("left", asp.get("right", 0)) or (H / asp["top"] if "top" in asp else H)
    X = H * asp.get("front", asp.get("back", 0)) or (L * asp["top"] if "top" in asp else H)
    return X, H, L


def to_model(uv, view, size):
    """Points in a view's frame -> the model's (x, y, z); the view's depth axis left at 0 (None in the output)."""
    X, H, L = size
    r, u = AXES[view]
    vext = L if view in ("top", "bottom") else H
    base = 0.0 if u[1] else -vext / 2.0
    out = []
    for a, b in np.asarray(uv, float).reshape(-1, 2):
        p = [0.0, 0.0, 0.0]
        for i in range(3):
            p[i] += r[i] * a * vext
            if u[i]:
                p[i] += u[i] * (base + b * vext)
        out.append(p)
    return out


def region_px(spec, f, shape):
    """A region -> (x0, y0, x1, y1) pixels: grid cells "C4" / "C4:D5" (the sheets' grid over the silhouette's box) or
    "x,y,w,h"."""
    H, W = shape[:2]
    if not spec:
        return 0, 0, W, H
    if "," in spec:
        x, y, w, h = [int(v) for v in spec.split(",")]
        return max(0, x), max(0, y), min(W, x + w), min(H, y + h)
    a, b = (spec.split(":") + [spec])[:2]
    bw, bh = (f["x1"] - f["x0"]) / RC.GRID, (f["y1"] - f["y0"]) / RC.GRID

    def cell(c):
        return "ABCDEFGH".index(c[0].upper()), int(c[1:]) - 1
    (ca, ra), (cb, rb) = cell(a), cell(b)
    c0, c1, r0, r1 = min(ca, cb), max(ca, cb), min(ra, rb), max(ra, rb)
    return (int(f["x0"] + c0 * bw), int(f["y0"] + r0 * bh), int(np.ceil(f["x0"] + (c1 + 1) * bw)),
            int(np.ceil(f["y0"] + (r1 + 1) * bh)))


# --- finding shapes and lines ------------------------------------------------------------------------------------

def gray_of(rgba):
    g = cv2.cvtColor(rgba[..., :3].astype(np.uint8), cv2.COLOR_RGB2GRAY)
    return cv2.GaussianBlur(g, (3, 3), 0)


def contour_pts(m, eps=0.75, closed=True):
    cs, _ = cv2.findContours(m.astype(np.uint8), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
    if not cs:
        return None
    c = max(cs, key=cv2.contourArea)
    if eps > 0:
        c = cv2.approxPolyDP(c, eps, closed)
    return c.reshape(-1, 2).astype(float)


def find_ring(rgba, m, rect, rays=48, nth=1):
    """A shape told by the creases round it (an eye in its lids, a nostril, a fold's loop): rays cast from the region's
    centre, on each the first strong crease out from it (the ridge filter's first peak above the region's 70th
    percentile, past a fifth of the way out); the radii smoothed round (a median of 5) - the loop the creases draw.
    The centre is the region's: put the region round the feature, centred on it."""
    x0, y0, x1, y1 = rect
    f = frame_of(m)
    r, inside = ridge_map(rgba, m, rect, False, max(1.0, f["h"] * 0.0022))
    w, h = x1 - x0, y1 - y0
    cx, cy = w / 2.0, h / 2.0
    rmax = min(w, h) / 2.0
    vals = r[r > 0]
    if vals.size == 0:
        return None
    t = np.percentile(vals, 70)
    rad = []
    for k in range(rays):
        an = 2 * np.pi * k / rays
        dx, dy = np.cos(an), np.sin(an)
        steps = np.arange(max(1.5, rmax * 0.2), rmax, 0.5)
        xs, ys = cx + dx * steps, cy + dy * steps
        ok = (xs >= 0) & (xs < w - 1) & (ys >= 0) & (ys < h - 1)
        xs, ys, steps = xs[ok], ys[ok], steps[ok]
        if steps.size < 3:
            rad.append(np.nan)
            continue
        v = cv2.remap(r.astype(np.float32), xs.astype(np.float32).reshape(1, -1), ys.astype(np.float32).reshape(1, -1),
                      cv2.INTER_LINEAR).ravel()
        peaks = [i for i in range(1, v.size - 1) if v[i] >= v[i - 1] and v[i] >= v[i + 1] and v[i] > t]
        rad.append(steps[peaks[nth - 1]] if len(peaks) >= nth else np.nan)
    rad = np.array(rad, float)
    if np.isnan(rad).mean() > 0.4:
        return None
    good = ~np.isnan(rad)
    idx = np.arange(rays)
    rad = np.interp(idx, idx[good], rad[good], period=rays)
    sm = np.array([np.median(np.take(rad, range(i - 2, i + 3), mode="wrap")) for i in range(rays)])
    an = 2 * np.pi * idx / rays
    pts = np.stack([cx + np.cos(an) * sm, cy + np.sin(an) * sm], 1) + [x0, y0]
    return cv2.approxPolyDP(pts.astype(np.float32).reshape(-1, 1, 2), 0.5, True).reshape(-1, 2).astype(float)


def find_shape(rgba, m, rect, polarity="auto", nth=1):
    if polarity == "ring":
        return find_ring(rgba, m, rect, nth=nth)
    x0, y0, x1, y1 = rect
    g = gray_of(rgba)[y0:y1, x0:x1]
    inside = m[y0:y1, x0:x1]
    if inside.sum() < 9:
        return None
    vals = g[inside]
    t, _ = cv2.threshold(vals.reshape(-1, 1), 0, 255, cv2.THRESH_BINARY + cv2.THRESH_OTSU)
    cands = []
    for pol in (["dark", "light"] if polarity == "auto" else [polarity]):
        sel = ((g < t) if pol == "dark" else (g >= t)) & inside
        sel = cv2.morphologyEx(sel.astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
        n, lab, st, cen = cv2.connectedComponentsWithStats(sel, 8)
        area = inside.sum()
        cc = np.array([(x1 - x0) / 2.0, (y1 - y0) / 2.0])
        for i in range(1, n):
            a = st[i, cv2.CC_STAT_AREA]
            if a < max(6, area * 0.003) or a > area * 0.7:
                continue
            comp = lab == i
            ring = cv2.dilate(comp.astype(np.uint8), np.ones((7, 7), np.uint8)).astype(bool) & ~comp & inside
            contrast = abs(float(g[comp].mean()) - float(g[ring].mean())) if ring.any() else 0.0
            dist = np.linalg.norm(cen[i] - cc) / max(1.0, np.linalg.norm(cc))
            cs_, _ = cv2.findContours(comp.astype(np.uint8), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
            per = max(1.0, cv2.arcLength(max(cs_, key=cv2.contourArea), True))
            circ = min(1.0, 4 * np.pi * a / (per * per))   # (eyes, nostrils, nails: compact - not streaks)
            cands.append((contrast * (1.0 - 0.6 * min(dist, 1.0)) * (0.3 + circ), comp))
    if not cands:
        return None
    comp = max(cands, key=lambda c: c[0])[1]
    pts = contour_pts(comp)
    return None if pts is None else pts + [x0, y0]


def ridge_map(rgba, m, rect, light=False, scale=None):
    """Line-like shadows (or highlights) at the scale of folds and creases - a ridge filter (sato) over several widths
    round `scale` px (default: 0.25% of the silhouette's height), the skin's fine texture under it ignored."""
    x0, y0, x1, y1 = rect
    f = frame_of(m)
    g = gray_of(rgba)[y0:y1, x0:x1].astype(float) / 255.0
    e = max(9, int(f["h"] * 0.02)) | 1   # (the outline's own shading band left out: not a crease)
    inside = cv2.erode(m[y0:y1, x0:x1].astype(np.uint8), np.ones((e, e), np.uint8)).astype(bool)
    sg = scale or max(1.2, f["h"] * 0.0025)
    r = sato(g, sigmas=[sg, sg * 1.7, sg * 2.8], black_ridges=not light)
    r[~inside] = 0
    return r, inside


def skeleton_lines(sel, min_len):
    """A binary map thinned and traced into polylines (pixel paths), shortest dropped."""
    sk = skeletonize(sel)
    ys, xs = np.nonzero(sk)
    pts = set(zip(xs.tolist(), ys.tolist()))
    nb = lambda p: [(p[0] + dx, p[1] + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)
                    if (dx or dy) and (p[0] + dx, p[1] + dy) in pts]
    deg = {p: len(nb(p)) for p in pts}
    seen = set()
    lines = []
    starts = [p for p in pts if deg[p] == 1] + [p for p in pts if deg[p] >= 3] + list(pts)
    for s in starts:
        for n0 in nb(s):
            e = (min(s, n0), max(s, n0))
            if e in seen:
                continue
            path = [s, n0]
            seen.add(e)
            cur, prev = n0, s
            while deg.get(cur, 0) == 2:
                nxt = [q for q in nb(cur) if q != prev and (min(cur, q), max(cur, q)) not in seen]
                if not nxt:
                    break
                seen.add((min(cur, nxt[0]), max(cur, nxt[0])))
                prev, cur = cur, nxt[0]
                path.append(cur)
            if len(path) >= min_len:
                c = cv2.approxPolyDP(np.array(path, np.int32).reshape(-1, 1, 2), 0.75, False)
                lines.append(c.reshape(-1, 2).astype(float))
    return lines


def find_lines(rgba, m, rect, light=False, min_frac=0.04):
    x0, y0, x1, y1 = rect
    r, inside = ridge_map(rgba, m, rect, light)
    vals = r[inside]
    if vals.size == 0 or vals.max() <= 0:
        return []
    t = max(vals.mean() + 2.0 * vals.std(), np.percentile(vals, 93))
    sel = (r > t)
    sel = cv2.morphologyEx(sel.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8)).astype(bool)
    min_len = max(5, int(min_frac * np.hypot(x1 - x0, y1 - y0)))
    return [ln + [x0, y0] for ln in skeleton_lines(sel, min_len)]


# --- distances ---------------------------------------------------------------------------------------------------

def dists(a_uv, b_uv):
    """Mean and max distance (% of height) from a's points to b's and b's to a's - both ways (symmetric)."""
    if len(a_uv) == 0 or len(b_uv) == 0:
        return None
    a, b = dense(a_uv), dense(b_uv)
    da = cKDTree(b).query(a)[0]
    db = cKDTree(a).query(b)[0]
    return {"mean": round(float(np.concatenate([da, db]).mean() * 100), 2),
            "max": round(float(max(da.max(), db.max()) * 100), 2), "_da": da, "_a": a}


def dense(uv, step=0.002):
    """A polyline's points filled in (every `step` of the height) - distances between lines, not their corners."""
    p = np.asarray(uv, float).reshape(-1, 2)
    out = [p[:1]]
    for i in range(1, len(p)):
        n = max(1, int(np.linalg.norm(p[i] - p[i - 1]) / step))
        t = np.linspace(0, 1, n + 1)[1:, None]
        out.append(p[i - 1] + (p[i] - p[i - 1]) * t)
    return np.concatenate(out)


def edge_score(ref_m, ren_m):
    """The two silhouettes' outlines, each in its own frame: mean / max distance (% of height) and the grid cells where
    it's worst (> the outline bar's max)."""
    fr, fn = frame_of(ref_m), frame_of(ren_m)
    a = contour_pts(ref_m, 0)
    b = contour_pts(ren_m, 0)
    if a is None or b is None:
        return None
    ua, ub = to_uv(a, fr), to_uv(b, fn)
    s = dists(ua, ub)
    da = cKDTree(dense(ub)).query(ua)[0] * 100
    cells = {}
    bw, bh = (fr["x1"] - fr["x0"]) / RC.GRID, (fr["y1"] - fr["y0"]) / RC.GRID
    for (x, y), dd in zip(a, da):
        c = "%s%d" % ("ABCDEFGH"[min(7, int((x - fr["x0"]) / bw))], min(8, int((y - fr["y0"]) / bh) + 1))
        cells[c] = max(cells.get(c, 0.0), float(dd))
    bad = sorted(((c, round(v, 2)) for c, v in cells.items() if v > BARS["outline"][1]), key=lambda t: -t[1])
    return {"mean": s["mean"], "max": s["max"], "cells": bad}


# --- the traces store --------------------------------------------------------------------------------------------

def traces_path(asset):
    return os.path.join(RC.ws_dir(asset), "traces.json")


def traces_load(asset):
    p = traces_path(asset)
    return json.load(open(p)) if os.path.exists(p) else {}


def traces_save(asset, t):
    json.dump(t, open(traces_path(asset), "w"), indent=1)


def gd_points(name, pts):
    return "const %s := PackedVector3Array([%s])" % (
        name.upper().replace("-", "_").replace(".", "_").replace("/", "_"),
        ", ".join("Vector3(%.4f, %.4f, %.4f)" % tuple(p) for p in pts))


def describe(asset, name, t, size):
    """A trace's points in the model (the view's depth free), and its 3D centre when it's traced in two views."""
    view = t["view"]
    pts = to_model(t["uv"], view, size)
    depth = "xyz"[[i for i in range(3) if not AXES[view][0][i] and not AXES[view][1][i]][0]]
    print("# %s (%s, %s view): %d points; its %s is free (the surface / another view gives it)" % (
        name, t["kind"], view, len(pts), depth))
    print(gd_points(name + "_" + view, pts))
    # the same feature traced in another view: the centre in 3D
    base = name.split("@")[0]
    others = {k: v for k, v in traces_load(asset).items() if k.split("@")[0] == base and v["view"] != view}
    if others:
        c = np.zeros(3)
        n = np.zeros(3)
        for k, v in list(others.items()) + [(name, t)]:
            p = np.array(to_model(v["uv"], v["view"], size)).mean(0)
            r, u = AXES[v["view"]]
            for i in range(3):
                if r[i] or u[i]:
                    c[i] += p[i]
                    n[i] += 1
        c = c / np.maximum(n, 1)
        print("# %s in 3D (from %s): centre (%.4f, %.4f, %.4f)" % (base, ", ".join(
            [t["view"]] + [v["view"] for v in others.values()]), *c))


# --- commands ----------------------------------------------------------------------------------------------------

def cmd_trace(args):
    """trace <asset> <view> <name> --kind outline|part|shape|line [--region C4:D5 | x,y,w,h] [--dark|--light]
    [--ring [--nth 2]] [--all] [--from L7|B3] - a small feature: a tight pixel region round it (look at the reference zoomed)"""
    asset, view, name = args[0], args[1], args[2]
    rest = args[3:]
    kind = RC.opt(rest, "--kind", "shape")
    region = RC.opt(rest, "--region", "")
    frm = RC.opt(rest, "--from", "")
    pol = "dark" if "--dark" in rest else ("light" if "--light" in rest else ("ring" if "--ring" in rest else "auto"))
    d, cfg = ws(asset)
    rgba, m = view_img(cfg, d, view)
    f = frame_of(m)
    rect = region_px(region, f, m.shape)
    lines = None
    if frm:
        det = json.load(open(os.path.join(d, "detect_%s.json" % view)))
        if frm not in det:
            sys.exit("no %s in detect_%s.json (run features first)" % (frm, view))
        pts = np.array(det[frm]["px"], float)
        kind = det[frm]["kind"]
    elif kind == "outline":
        pts = contour_pts(m, 0.5)
    elif kind == "part":
        sub = np.zeros_like(m)
        x0, y0, x1, y1 = rect
        sub[y0:y1, x0:x1] = m[y0:y1, x0:x1]
        pts = contour_pts(sub, 0.5)
    elif kind == "shape":
        pts = find_shape(rgba, m, rect, pol, int(RC.opt(rest, "--nth", "1")))
    elif kind == "line":
        lines = find_lines(rgba, m, rect, pol == "light")
        if not lines:
            sys.exit("no line found in %s (a smaller region, or --light)" % (region or "the view"))
        lines.sort(key=lambda ln: -len(ln))
        pts = lines[0]
    else:
        sys.exit("kind: outline | part | shape | line")
    if pts is None or len(pts) < 2:
        sys.exit("nothing found in %s - a tighter region, or --dark / --light" % (region or "the view"))
    t = traces_load(asset)
    key = name if "@" in name else name + "@" + view
    entries = [(key, pts)]
    if lines and len(lines) > 1 and "--all" in rest:
        entries = [("%s.%d@%s" % (name, i + 1, view), ln) for i, ln in enumerate(lines)]
    size = model_size(cfg, d)
    for k, p in entries:
        t[k] = {"view": view, "kind": kind, "region": region, "uv": to_uv(p, f).round(5).tolist(),
                "px": np.asarray(p).round(1).tolist(), "polarity": pol, "nth": int(RC.opt(rest, "--nth", "1"))}
        describe(asset, k, t[k], size)
    traces_save(asset, t)
    print("# kept in %s (%d traces); every pass scores it" % (traces_path(asset), len(t)))
    draw_traces(asset, view)


def cmd_untrace(args):
    asset, names = args[0], args[1:]
    t = traces_load(asset)
    for n in names:
        for k in [k for k in t if k == n or k.split("@")[0] == n]:
            del t[k]
            print("dropped", k)
    traces_save(asset, t)


def cmd_traces(args):
    asset = args[0]
    d, cfg = ws(asset)
    size = model_size(cfg, d)
    print("# %s: model %.3f wide x %.3f high x %.3f long (m)" % (asset, *size))
    for k, v in sorted(traces_load(asset).items()):
        print("%-28s %-6s %-7s %4d points  region %s" % (k, v["view"], v["kind"], len(v["uv"]), v["region"] or "-"))
    if "--gd" in args:
        for k, v in sorted(traces_load(asset).items()):
            describe(asset, k, v, size)


def cmd_features(args):
    """features <asset> <view> [--region R] [--min 0.02]: the creases (L#) and blobs (B#) found, numbered in a
    picture (detect_<view>.png) and kept (detect_<view>.json) for `trace --from`."""
    asset, view = args[0], args[1]
    rest = args[2:]
    region = RC.opt(rest, "--region", "")
    mn = float(RC.opt(rest, "--min", "0.02"))
    d, cfg = ws(asset)
    rgba, m = view_img(cfg, d, view)
    f = frame_of(m)
    rect = region_px(region, f, m.shape)
    det = {}
    for i, ln in enumerate(sorted(find_lines(rgba, m, rect, False, mn), key=lambda l: -len(l))[:80]):
        det["L%d" % (i + 1)] = {"kind": "line", "px": ln.round(1).tolist()}
    # blobs: small closed dark or light shapes (eyes, nostrils, nails, scales) - adaptive threshold components
    x0, y0, x1, y1 = rect
    g = gray_of(rgba)[y0:y1, x0:x1]
    inside = cv2.erode(m[y0:y1, x0:x1].astype(np.uint8), np.ones((5, 5), np.uint8)).astype(bool)
    area = max(1, inside.sum())
    bs = max(15, (int(f["h"] * 0.06) | 1))
    k = 0
    for pol, flag in (("dark", cv2.THRESH_BINARY_INV), ("light", cv2.THRESH_BINARY)):
        sel = cv2.adaptiveThreshold(g, 255, cv2.ADAPTIVE_THRESH_MEAN_C, flag, bs, 18) > 0
        sel = cv2.morphologyEx((sel & inside).astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
        n, lab, st, _ = cv2.connectedComponentsWithStats(sel, 8)
        for i in range(1, n):
            a = st[i, cv2.CC_STAT_AREA]
            w, h = st[i, cv2.CC_STAT_WIDTH], st[i, cv2.CC_STAT_HEIGHT]
            if a < area * 0.0003 or a > area * 0.02 or a < 0.45 * w * h or max(w, h) > 3 * min(w, h):
                continue   # (compact blobs only: eyes, nostrils, nails - not streaks)
            comp = lab == i
            cs_, _ = cv2.findContours(comp.astype(np.uint8), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)
            per = max(1.0, cv2.arcLength(max(cs_, key=cv2.contourArea), True))
            ring = cv2.dilate(comp.astype(np.uint8), np.ones((9, 9), np.uint8)).astype(bool) & ~comp & inside
            if 4 * np.pi * a / (per * per) < 0.55 or not ring.any() or abs(float(g[comp].mean()) - float(
                    g[ring].mean())) < 28:
                continue   # (round and standing out from what's round it: the skin's texture isn't)
            pts = contour_pts(comp)
            if pts is None:
                continue
            k += 1
            det["B%d" % k] = {"kind": "shape", "polarity": pol, "px": (pts + [x0, y0]).round(1).tolist()}
            if k >= 120:
                break
    json.dump(det, open(os.path.join(d, "detect_%s.json" % view), "w"))
    im = Image.fromarray(rgba).convert("RGB")
    from PIL import ImageDraw
    dr = ImageDraw.Draw(im)
    fnt = RC.font(max(12, int(f["h"] / 45)))
    for i, (key, v) in enumerate(det.items()):
        col = (255, 60, 200) if key[0] == "L" else (0, 220, 255)
        p = [tuple(q) for q in v["px"]]
        if key[0] == "B":
            p.append(p[0])
        dr.line(p, fill=col, width=2)
        dr.text(p[0], key, fill=col, font=fnt)
    out = os.path.join(d, "detect_%s.png" % view)
    im.save(out)
    print("%d creases (L#), %d blobs (B#) -> %s (look at it, then: trace %s %s <name> --from L#)" % (
        sum(1 for x in det if x[0] == "L"), k, out, asset, view))


def cmd_hull(args):
    """hull <asset> <name> --axis z|y [--stations 32] --left R --top R [--front R]: loft sections that fill the
    traced outlines exactly at every station (the silhouette matched by construction)."""
    asset, name = args[0], args[1]
    rest = args[2:]
    axis = RC.opt(rest, "--axis", "z")
    nst = int(RC.opt(rest, "--stations", "32"))
    d, cfg = ws(asset)
    size = model_size(cfg, d)
    X, H, L = size
    views = {}
    for v in ("left", "right", "front", "back", "top", "bottom"):
        r = RC.opt(rest, "--" + v)
        if r is not None and v in cfg["refs"]:
            rgba, m = view_img(cfg, d, v)
            f = frame_of(m)
            x0, y0, x1, y1 = region_px(r, f, m.shape)
            sub = np.zeros_like(m)
            sub[y0:y1, x0:x1] = m[y0:y1, x0:x1]
            views[v] = (sub, f)
    if not views:
        sys.exit("give the views and their regions: --left C3:H6 --top B1:G8 ...")
    # the model's span along the axis from the views' regions
    ax = "xyz".index(axis)

    def spans(v, coord):
        """The silhouette's extent across the view at model coordinate `coord` along the axis: (lo, hi) on the other
        model axis the view shows, or None."""
        sub, f = views[v]
        r, u = AXES[v]
        vext = L if v in ("top", "bottom") else H
        base = 0.0 if u[1] else -vext / 2.0
        if r[ax]:      # the axis runs across the picture: a column
            uu = coord / (r[ax] * vext)
            col = int(round(uu * f["h"] + f["cx"] - 0.5))
            if not 0 <= col < sub.shape[1]:
                return None
            ys = np.nonzero(sub[:, col])[0]
            if ys.size == 0:
                return None
            vv = np.array([(f["y1"] - ys.max() - 0.5) / f["h"], (f["y1"] - ys.min() - 0.5) / f["h"]])
            other = [i for i in range(3) if u[i]][0]
            vals = u[other] * (base + vv * vext)
            return other, float(vals.min()), float(vals.max())
        if u[ax]:      # the axis runs up the picture: a row
            vv = (coord / u[ax] - base) / vext
            row = int(round(f["y1"] - vv * f["h"] - 0.5))
            if not 0 <= row < sub.shape[0]:
                return None
            xs = np.nonzero(sub[row])[0]
            if xs.size == 0:
                return None
            uu = np.array([(xs.min() + 0.5 - f["cx"]) / f["h"], (xs.max() + 0.5 - f["cx"]) / f["h"]])
            other = [i for i in range(3) if r[i]][0]
            vals = r[other] * uu * vext
            return other, float(vals.min()), float(vals.max())
        return None

    # the axis's range: where any view has silhouette
    ext = {"x": X, "y": H, "z": L}[axis]
    lo_c = 0.0 if axis == "y" else -ext / 2
    probe = np.linspace(lo_c, lo_c + ext, 600)
    have = [c for c in probe if any(spans(v, c) for v in views)]
    if not have:
        sys.exit("no silhouette in those regions")
    a0, a1 = min(have), max(have)
    rows = []
    for c in np.linspace(a0, a1, nst):
        sec = {"at": round(float(c), 4)}
        for v in views:
            s = spans(v, c)
            if s:
                sec["xyz"[s[0]]] = [round(s[1], 4), round(s[2], 4)]
        rows.append(sec)
    others = [a for a in "xyz" if a != axis]
    print("# %s: %d stations along %s, %.3f .. %.3f m - at each, the silhouette's span on %s from the views %s" % (
        name, nst, axis, a0, a1, "/".join(others), ", ".join(views)))
    print("# a loft through sections spanning exactly these (superellipse / egg through the four extremes) matches the")
    print("# traced outlines at every station; a missing span: that view's region has no silhouette there")
    print("const %s := [" % name.upper())
    for s in rows:
        print("\t[%.4f, %s, %s]," % (s["at"], s.get(others[0], "null"), s.get(others[1], "null")))
    print("]   # [%s, [%s lo, hi], [%s lo, hi]]" % (axis, others[0], others[1]))


# --- scoring the traces against a render (each pass) -------------------------------------------------------------

def score_traces(asset, cfg, d, renders):
    """Every trace against the render of its view: the render's own outline / shapes / lines found in the same place
    (its frame), distances both ways. -> {name: {mean, max, ok}} and a picture a view (traces_<view>.png)."""
    t = traces_load(asset)
    out = {}
    pics = {}
    for name, tr in sorted(t.items()):
        v = tr["view"]
        if v not in renders:
            continue
        ren = np.array(Image.open(renders[v]).convert("RGBA"))
        rm = mask_np(ren)
        if not rm.any():
            continue
        fn = frame_of(rm)
        uv = np.array(tr["uv"])
        if tr["kind"] == "outline":
            got = contour_pts(rm, 0)
            found = [got] if got is not None else []
        elif tr["kind"] == "part":
            # the same region, in the render's frame
            box = from_uv(np.array([uv.min(0), uv.max(0)]), fn)
            x0, x1 = int(min(box[:, 0])) - 3, int(max(box[:, 0])) + 4
            y0, y1 = int(min(box[:, 1])) - 3, int(max(box[:, 1])) + 4
            sub = np.zeros_like(rm)
            sub[max(0, y0):y1, max(0, x0):x1] = rm[max(0, y0):y1, max(0, x0):x1]
            got = contour_pts(sub, 0)
            found = [got] if got is not None else []
        else:
            pad = 0.6
            lo, hi = uv.min(0), uv.max(0)
            span = np.maximum(hi - lo, 0.02)
            box = from_uv(np.array([lo - span * pad, hi + span * pad]), fn)
            rect = (max(0, int(box[:, 0].min())), max(0, int(box[:, 1].min())),
                    min(rm.shape[1], int(box[:, 0].max()) + 1), min(rm.shape[0], int(box[:, 1].max()) + 1))
            if rect[2] - rect[0] < 4 or rect[3] - rect[1] < 4:
                found = []
            elif tr["kind"] == "shape":
                got = find_shape(ren, rm, rect, tr.get("polarity", "auto"), tr.get("nth", 1))
                found = [got] if got is not None else []
            else:
                found = find_lines(ren, rm, rect, tr.get("polarity") == "light", 0.02)
        if not found:
            out[name] = {"mean": None, "max": None, "ok": False, "missing": True}
        else:
            ren_uv = np.concatenate([to_uv(p, fn) for p in found])
            s = dists(uv, ren_uv)
            if tr["kind"] in ("shape", "line"):   # (the render's nearest only: a crease beside it isn't a miss)
                da = cKDTree(dense(ren_uv)).query(dense(uv))[0] * 100
                s["mean"], s["max"] = round(float(da.mean()), 2), round(float(da.max()), 2)
            bm, bx = BARS[tr["kind"]]
            out[name] = {"mean": s["mean"], "max": s["max"], "ok": s["mean"] <= bm and s["max"] <= bx}
        pics.setdefault(v, []).append((name, tr, out[name], [to_uv(p, fn) for p in found], fn))
    for v, items in pics.items():
        ren = Image.open(renders[v]).convert("RGBA")
        pics_draw(asset, cfg, d, v, ren, items)
    return out


def pics_draw(asset, cfg, d, view, ren, items):
    """traces_<view>.png: the reference with its traces | the render with the same traces put where they belong (and
    what was found there, magenta)."""
    from PIL import ImageDraw
    rgba, m = view_img(cfg, d, view)
    fr = frame_of(m)
    ref = Image.fromarray(rgba).convert("RGB")
    rn = RC.on_grey(ren)
    dl, dn = ImageDraw.Draw(ref), ImageDraw.Draw(rn)
    fnt = RC.font(14)
    for i, (name, tr, sc, found, fn) in enumerate(items):
        col = COLOURS[i % len(COLOURS)] if sc.get("ok") else (255, 70, 60)
        uv = np.array(tr["uv"])
        for drw, f in ((dl, fr), (dn, fn)):
            p = [tuple(q) for q in from_uv(uv, f)]
            if tr["kind"] != "line" and len(p) > 2:
                p.append(p[0])
            drw.line(p, fill=col, width=2)
            drw.text(p[0], name.split("@")[0], fill=col, font=fnt)
        for q in found:
            dn.line([tuple(x) for x in from_uv(q, fn)], fill=(255, 0, 255), width=1)
    W = ref.size[0] + rn.size[0] + 30
    Hh = max(ref.size[1], rn.size[1])
    sheet = Image.new("RGB", (W, Hh), (20, 22, 27))
    sheet.paste(ref, (10, 0))
    sheet.paste(rn, (ref.size[0] + 20, 0))
    sheet.save(os.path.join(cfg.get("_out", d), "traces_%s.png" % view))


def draw_traces(asset, view):
    """The traces of a view drawn on its reference (refs_traced_<view>.png in the workspace) - to check a trace."""
    from PIL import ImageDraw
    d, cfg = ws(asset)
    rgba, m = view_img(cfg, d, view)
    f = frame_of(m)
    im = Image.fromarray(rgba).convert("RGB")
    dr = ImageDraw.Draw(im)
    fnt = RC.font(14)
    for i, (k, v) in enumerate(sorted((k, v) for k, v in traces_load(asset).items() if v["view"] == view)):
        col = COLOURS[i % len(COLOURS)]
        p = [tuple(q) for q in from_uv(np.array(v["uv"]), f)]
        if v["kind"] != "line" and len(p) > 2:
            p.append(p[0])
        dr.line(p, fill=col, width=2)
        dr.text(p[0], k.split("@")[0], fill=col, font=fnt)
    out = os.path.join(d, "refs_traced_%s.png" % view)
    im.save(out)
    print("# drawn: " + out)



# --- lines drawn in colour on a copy of the sheet (by hand or by an image model) ---------------------------------

INKS = {"magenta": (255, 0, 255), "red": (255, 0, 0), "green": (0, 255, 0), "blue": (0, 0, 255),
        "yellow": (255, 255, 0), "cyan": (0, 255, 255)}
LINE_INKS = {"green", "yellow"}   # (colours that are always lines)
INK_KIND = {"magenta": "eye", "red": "mouth", "green": "fold", "blue": "nail", "yellow": "foot", "cyan": "rim"}


def cmd_inks(args):
    """inks <asset> <marked image> [--tol 70] [--map magenta=eye,green=fold...] [--replace]: lines drawn in pure
    colours on a copy of the reference sheet (by hand, or by an image model) become traces - the copy aligned to the
    sheet first (its size, then the picture itself: refused when the animal was redrawn), each colour's lines thinned
    and traced, cut into the views, named <kind><n> (closed loops: shapes, else lines)."""
    asset, img = args[0], os.path.expanduser(args[1])
    rest = args[2:]
    tol = int(RC.opt(rest, "--tol", "70"))
    names = dict(INK_KIND)
    for kv in (RC.opt(rest, "--map", "") or "").split(","):
        if "=" in kv:
            k, v = kv.split("=", 1)
            names[k.strip()] = v.strip()
    d, cfg = ws(asset)
    # the sheet the views are cut from (every ref of the workspace from the same file)
    sheets = {spec.split("@")[0].split(":")[0] for spec in cfg["refs"].values()}
    if len(sheets) != 1:
        sys.exit("the views come from several pictures - mark each and give them one at a time (--view V)")
    sheet_path = os.path.join(d, sheets.pop())
    base = np.array(Image.open(sheet_path).convert("RGB"))
    mk = np.array(Image.open(img).convert("RGB"))
    if mk.shape[:2] != base.shape[:2]:
        print("# the marked picture is %dx%d, the sheet %dx%d: scaled to it" % (mk.shape[1], mk.shape[0],
                                                                                base.shape[1], base.shape[0]))
        mk = cv2.resize(mk, (base.shape[1], base.shape[0]), interpolation=cv2.INTER_NEAREST)
    # the inks: pixels near a pure colour (and far from everything in the original there)
    ink = {}
    for nm, col in INKS.items():
        dd = np.sqrt(((mk.astype(int) - np.array(col)) ** 2).sum(-1))
        sel = dd < tol
        if sel.sum() > 20:
            ink[nm] = sel
    if not ink:
        sys.exit("no pure-colour lines found (magenta, red, green, blue, yellow, cyan - --tol to widen)")
    anyink = np.zeros(base.shape[:2], bool)
    for sel in ink.values():
        anyink |= sel
    # aligned: the marked picture's own pixels (inks left out) against the sheet - an affine fit (ECC)
    g0 = cv2.cvtColor(base, cv2.COLOR_RGB2GRAY).astype(np.float32)
    g1 = cv2.cvtColor(mk, cv2.COLOR_RGB2GRAY).astype(np.float32)
    g1[cv2.dilate(anyink.astype(np.uint8), np.ones((7, 7), np.uint8)).astype(bool)] = g0[
        cv2.dilate(anyink.astype(np.uint8), np.ones((7, 7), np.uint8)).astype(bool)]
    warp = np.eye(2, 3, dtype=np.float32)
    try:
        sc = 0.5
        a0, a1 = cv2.resize(g0, None, fx=sc, fy=sc), cv2.resize(g1, None, fx=sc, fy=sc)
        _, warp = cv2.findTransformECC(a0, a1, warp, cv2.MOTION_AFFINE,
                                       (cv2.TERM_CRITERIA_EPS | cv2.TERM_CRITERIA_COUNT, 200, 1e-6), None, 5)
        warp[:, 2] /= sc
    except cv2.error:
        print("# alignment didn't converge: the marked picture taken as it is")
    shift = float(np.hypot(warp[0, 2], warp[1, 2]))
    scl = float(np.sqrt(abs(np.linalg.det(warp[:, :2]))))
    al = cv2.warpAffine(g1, warp, (g0.shape[1], g0.shape[0]), flags=cv2.INTER_LINEAR + cv2.WARP_INVERSE_MAP)
    diff = float(np.abs(al - g0).mean())
    print("# aligned to the sheet: moved %.1f px, scaled x%.4f; left-over difference %.1f grey levels" % (
        shift, scl, diff))
    if diff > 25:
        sys.exit("REFUSED: the marked picture differs from the sheet beyond its lines (%.1f) - the animal was "
                 "redrawn, not drawn on. Its lines wouldn't sit where the sheet's features are." % diff)
    if shift > 2 or abs(scl - 1) > 0.003:
        print("# (the picture was moved / scaled - its lines are put back where they belong)")
    t = traces_load(asset)
    if "--replace" in rest:
        for k in [k for k, v in t.items() if v.get("ink")]:
            del t[k]
    made = 0
    for nm, sel in ink.items():
        sel = cv2.warpAffine(sel.astype(np.uint8), warp, (base.shape[1], base.shape[0]),
                             flags=cv2.INTER_NEAREST + cv2.WARP_INVERSE_MAP).astype(bool)
        for view, spec in cfg["refs"].items():
            # the same crop and turn as the view
            path_crop = spec.split(":")[0]
            ops = spec.split(":")[1:]
            crop = path_crop.split("@")[1] if "@" in path_crop else None
            sub = sel
            if crop:
                x, y, w, h = [int(v) for v in crop.split(",")]
                sub = sel[y:y + h, x:x + w]
            im = Image.fromarray(sub.astype(np.uint8) * 255)
            for o in ops:
                im = im.transpose(RC.TURNS[o])
            sub = np.array(im) > 0
            if sub.sum() < 10:
                continue
            _, m = view_img(cfg, d, view)
            f = frame_of(m)
            # each drawn mark: small gaps closed first (antialiasing, a stroke lifted); then a loop for every hole it
            # closes round (the line's middle: the hole's edge moved out by half its width), a solid blob as its outline
            # (a nail painted in), else open lines (thinned and traced; stubs under 3 line-widths dropped)
            sub = cv2.morphologyEx(sub.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((3, 3), np.uint8)).astype(bool)
            marks = []
            n, lab = cv2.connectedComponents(sub.astype(np.uint8), connectivity=8)
            for i in range(1, n):
                comp = (lab == i).astype(np.uint8)
                area = int(comp.sum())
                if area < 8:
                    continue
                sk = skeletonize(comp.astype(bool)).sum()
                thick = max(1.0, area / max(1.0, float(sk)))
                cs, hier = cv2.findContours(comp, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_NONE)
                holes = [c for j, c in enumerate(cs) if hier[0][j][3] >= 0 and cv2.contourArea(c) >= max(4.0, thick * thick)]
                x_, y_, w_, h_ = cv2.boundingRect(comp)
                if nm in LINE_INKS:   # (folds, creases, the ankle and toe lines: lines, even where they touch)
                    marks += [(ln, False) for ln in skeleton_lines(comp.astype(bool), max(8, int(3 * thick)))]
                elif holes:
                    for hole in holes:
                        hm = np.zeros_like(comp)
                        cv2.drawContours(hm, [hole], -1, 1, -1)
                        k = max(1, int(round(thick / 2)))
                        hm = cv2.dilate(hm, np.ones((2 * k + 1, 2 * k + 1), np.uint8))
                        mid = contour_pts(hm.astype(bool), 0.75)
                        if mid is not None:
                            marks.append((mid, True))
                elif thick > 0.3 * min(w_, h_):
                    out = contour_pts(comp.astype(bool), 0.75)   # (a solid blob: its outline)
                    if out is not None:
                        marks.append((out, True))
                else:
                    marks += [(ln, False) for ln in skeleton_lines(comp.astype(bool), max(8, int(3 * thick)))]
            for ln, closed in marks:
                made += 1
                key = "%s%d@%s" % (names.get(nm, nm), sum(1 for k in t if k.startswith(names.get(nm, nm))
                                                          and k.endswith("@" + view)) + 1, view)
                t[key] = {"view": view, "kind": "shape" if closed else "line", "region": "", "ink": nm,
                          "uv": to_uv(ln, f).round(5).tolist(), "px": ln.round(1).tolist(),
                          "polarity": "ring" if closed else "auto", "nth": 1}
    traces_save(asset, t)
    print("%d traces from the inks (%s) -> traces.json; check them: refs_traced_<view>.png" % (
        made, ", ".join("%s=%s" % (k, names.get(k, k)) for k in ink)))
    for view in cfg["refs"]:
        draw_traces(asset, view)


COMMANDS = {"trace": cmd_trace, "untrace": cmd_untrace, "traces": cmd_traces, "features": cmd_features,
            "hull": cmd_hull, "inks": cmd_inks}
