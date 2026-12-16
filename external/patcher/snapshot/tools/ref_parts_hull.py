#!/usr/bin/env python3
"""Part hulls from an asset's gpt/parts.png (the part map, pixel-aligned with the sheet): like `ref_compare.py hull`, but
the span at each station is that of ONE PART's pixels (a colour class), not a rectangular region's silhouette - so the
parts that overlap in a view (body / thigh / the far leg) each get their own exact span.
  python3 tools/ref_parts_hull.py trex out.gd
Writes the GDScript consts the look preloads (scripts/world/looks/trex_tables.gd). The model's frame = the outline traces' (the
workspace's traces.json via `ref_compare.py traces --gd`): the px -> metres fit is read off outline@left / front / top.
Every silhouette pixel takes the label of the nearest labelled pixel, so the parts' union IS the silhouette."""
import sys, re, json, subprocess
import numpy as np, cv2
from scipy import ndimage as ndi

ROOT = __file__.rsplit('/tools/', 1)[0]
A = sys.argv[1]; OUT = sys.argv[2]
W = ROOT + '/external/refs/' + A
asset = json.load(open(W + '/asset.json'))
traces = json.load(open(W + '/traces.json'))
gd = subprocess.run([sys.executable, ROOT + '/tools/ref_compare.py', 'traces', A, '--gd'], capture_output=True, text=True).stdout
MODEL = {}
cur = None
for l in gd.split('\n'):
    m = re.match(r'# (\S+) \((\w+), (\w+) view\)', l)
    if m: cur = m.group(1); continue
    m = re.match(r'const (\S+) := PackedVector3Array\(\[(.*)\]\)', l)
    if m and cur: MODEL[cur] = np.array(re.findall(r'Vector3\(([-\d.]+), ([-\d.]+), ([-\d.]+)\)', m.group(2)), float)

COL = {'head': (255, 0, 0), 'crest': (255, 128, 0), 'neck': (0, 255, 128), 'torso': (0, 128, 255), 'tail': (112, 0, 255),
       'arm': (255, 0, 255), 'hand': (255, 0, 144), 'legN': (0, 255, 255), 'legF': (0, 0, 255), 'foot': (128, 48, 0)}
P = cv2.imread(W + '/gpt/parts.png')[:, :, ::-1].astype(int)

class View:
    def __init__(s, name):
        s.name = name
        ref = asset['refs'][name]
        m = re.match(r'(.*)@(\d+),(\d+),(\d+),(\d+)', ref)
        s.x0, s.y0, s.w, s.h = [int(m.group(i)) for i in (2, 3, 4, 5)]
        px = np.array(traces['outline@' + name]['px'], float)
        mod = MODEL['outline@' + name]
        ax = {'left': (2, 1), 'front': (0, 1), 'top': (0, 2)}[name]    # the model axes of the picture's x, y
        s.fit = []
        for k, a in enumerate(ax):
            A_ = np.c_[px[:, k], np.ones(len(px))]
            s.fit.append(np.linalg.lstsq(A_, mod[:, a], rcond=None)[0])
        s.ax = ax
        sil = np.zeros((s.h, s.w), np.uint8)
        cv2.fillPoly(sil, [px.astype(np.int32)], 1)
        # the picture's own silhouette (the holes - between the legs - stay holes), within the traced outline's polygon
        img = cv2.imread(W + '/' + ref.split('@')[0])[s.y0:s.y0 + s.h, s.x0:s.x0 + s.w].astype(int)
        ink = (255 * 3 - img.sum(2)) > 60
        sil = cv2.dilate(sil, np.ones((3, 3), np.uint8)).astype(bool) & ink
        s.sil = sil
        crop = P[s.y0:s.y0 + s.h, s.x0:s.x0 + s.w]
        lab = np.full((s.h, s.w), -1)
        best = np.full((s.h, s.w), 1e9)
        names = list(COL)
        for i, n in enumerate(names):
            d = np.abs(crop - np.array(COL[n])).sum(2)
            ok = (d < 110) & (d < best)
            lab[ok] = i; best[ok] = d[ok]
        known = lab >= 0
        idx = ndi.distance_transform_edt(~known, return_indices=True)[1]
        lab = lab[idx[0], idx[1]]
        lab[~s.sil] = -1
        s.lab = lab; s.names = names
    def mask(s, *ns):
        return np.isin(s.lab, [s.names.index(n) for n in ns])
    def X(s, px): return s.fit[0][0] * px + s.fit[0][1]
    def Y(s, py): return s.fit[1][0] * py + s.fit[1][1]

V = {n: View(n) for n in ('left', 'front', 'top')}

def runs(m, axis):
    """for each line along `axis` of mask m: (first, last+1) pixel of its pixels, or None"""
    out = []
    n = m.shape[1 - axis] if axis == 0 else m.shape[0]
    for i in range(n):
        line = m[:, i] if axis == 0 else m[i, :]
        nz = np.nonzero(line)[0]
        out.append((nz[0], nz[-1] + 1) if len(nz) else None)
    return out

def span_z(view, names, zs):
    """at each model z: the part's (lo, hi) along the view's other axis (left: y; top: x), model metres, or None"""
    v = V[view]; m = v.mask(*names)
    cols = runs(m, 0) if view == 'left' else runs(m, 1)       # left: per column x -> rows; top: per row y -> columns
    res = []
    for z in zs:
        if view == 'left':
            c = int(round((z - v.fit[0][1]) / v.fit[0][0]))
            r = cols[c] if 0 <= c < len(cols) else None
            res.append(None if r is None else (v.Y(r[1]), v.Y(r[0])))
        else:
            c = int(round((z - v.fit[1][1]) / v.fit[1][0]))
            r = cols[c] if 0 <= c < len(cols) else None
            res.append(None if r is None else (v.X(r[0]), v.X(r[1])))
    return res

def fmt(rows):
    return '[' + ',\n\t'.join('[' + ', '.join('%.4f' % x for x in r) + ']' for r in rows) + ']'

def stations(z0, z1, n, dense=()):
    zs = list(np.linspace(z0, z1, n))
    for a, b, k in dense:
        zs += list(np.linspace(a, b, k))
    return sorted(set(round(z, 4) for z in zs))

def exposed_low(names, zs):
    """the lowest y of the part at each z where it meets the background (not another part): the belly line; None elsewhere"""
    v = V['left']; m = v.mask(*names); sil = v.sil
    res = []
    for z in zs:
        c = int(round((z - v.fit[0][1]) / v.fit[0][0]))
        col = np.nonzero(m[:, c])[0] if 0 <= c < m.shape[1] else []
        if len(col) == 0: res.append(None); continue
        r = col[-1]
        res.append(v.Y(r + 1) if not sil[r + 1:r + 4, c].any() else None)
    return res

def body_table(names, zs, tag, belly=False, sigma=1.0, top_names=None, top_from=None, min_dz=0.07):
    yl = span_z('left', names, zs); xt = span_z('top', names, zs)
    if top_names:       # past `top_from` the top view's part has ended (the crest is under the neck there): the wider union
        xu = span_z('top', top_names, zs)
        xt = [b if (top_from is not None and z > top_from) else a for z, a, b in zip(zs, xt, xu)]
        yu = span_z('left', top_names, zs)      # likewise the left view's y: the throat is the neck's bottom there
        yl = [b if (top_from is not None and z > top_from) else a for z, a, b in zip(zs, yl, yu)]
    if belly:
        ex = exposed_low(names, zs)
        good = [(z, e) for z, e in zip(zs, ex) if e is not None]
        bz = np.array([g[0] for g in good]); be = np.array([g[1] for g in good])
        be = ndi.gaussian_filter1d(be, 1.2, mode='nearest')
    rows = []
    if belly:
        # the belly's lowest point is hidden behind the thigh in the left view: the front view sees it between the legs (the
        # silhouette's lowest row in the middle columns); dip the line over the covered stretch down to that
        Fr = V['front']; mid = Fr.sil[:, int(round((0 - Fr.fit[0][1]) / Fr.fit[0][0])) - 6:int(round((0 - Fr.fit[0][1]) / Fr.fit[0][0])) + 6].all(1)
        mid[:int(Fr.h * 0.3)] = True                      # (above the pelvis: filled)
        rb = np.nonzero(~mid[int(Fr.h * 0.3):])[0]
        ymin0 = Fr.Y(int(Fr.h * 0.3) + (rb[0] if len(rb) else 0))
        gaps = np.nonzero(np.diff(bz) > 0.3)[0]
        dip = []
        for g in gaps:
            z0, z1 = bz[g], bz[g + 1]
            base = 0.5 * (be[g] + be[g + 1])
            if z0 > -2.5: dip.append((z0, z1, max(0.0, base - ymin0)))   # (the chest behind the arm, z < -2.5, is no pelvis)
        print('belly dips (z0, z1, depth):', dip)
    for z, y, x in zip(zs, yl, xt):
        if y is None or x is None: continue
        lo = float(np.interp(z, bz, be)) if belly else y[0]
        if belly:
            for z0, z1, dd in dip:
                if z0 < z < z1: lo -= 0.6 * dd * np.sin(np.pi * (z - z0) / (z1 - z0)) ** 1.5
        rows.append([z, lo, y[1], x[0], x[1]])
    rows = np.array(rows)
    # thin the stations (the dense ends keep theirs: >= 0.07 apart) and smooth the traced pixel steps (sigma 1 station, ends kept)
    keep = [0]
    for i in range(1, len(rows)):
        if rows[i, 0] - rows[keep[-1], 0] >= min_dz: keep.append(i)
    rows = rows[keep]
    if sigma > 0:
        sm = ndi.gaussian_filter1d(rows[:, 1:], sigma, axis=0, mode='nearest')
        sm[0] = rows[0, 1:]; sm[-1] = rows[-1, 1:]
        rows[:, 1:] = sm
    return [list(r) for r in rows]

out = ['extends RefCounted\n## GENERATED by tools/ref_parts_hull.py from external/refs/%s/gpt/parts.png (do not edit: rerun it).\n'
       '## Spans per station of each part\'s pixels (the part map: head red + orange crest, neck green, torso blue, tail purple, legs\n'
       '## cyan (the near, left leg in the left view) / dark blue (far), feet brown, arms magenta), in the model\'s metres.\n' % A]
# the body: neck + torso + tail, [z, y lo, y hi, x lo, x hi]
zb = stations(-4.3, 6.15, 60, [(5.4, 6.16, 8)])
out.append('const BODY := ' + fmt(body_table(['neck', 'torso', 'tail', 'crest'], zb, 'body', True)) + '\n')
zh = stations(-6.16, -4.35, 34, [(-6.16, -5.6, 8)])
out.append('const HEAD := ' + fmt(body_table(['head', 'crest'], zh, 'head', sigma=2.2, top_names=['head', 'crest', 'neck'], top_from=-4.5)) + '\n')

def split_feet():
    """the brown feet: in the left view the two feet touch - a watershed on the brown's distance transform, seeded below each
    shin (cyan: the near leg, dark blue: the far); in the front view by the side of the middle"""
    from skimage.segmentation import watershed
    L = V['left']; Fr = V['front']
    lf = L.mask('foot')
    seeds = np.zeros(lf.shape, int)
    for k, n in ((1, 'legN'), (2, 'legF')):
        ys, xs = np.nonzero(L.mask(n))
        yb = ys.max(); cx = int(xs[ys > yb - 8].mean())
        sy, sx = np.nonzero(lf)
        pick = (np.abs(sx - cx) < 14) & (sy > yb)
        seeds[sy[pick][:400], sx[pick][:400]] = k
    lab = watershed(-ndi.distance_transform_edt(lf), seeds, mask=lf)
    footN = lab == 1; footF = lab == 2
    cx = Fr.w / 2.0
    ff = Fr.mask('foot'); xs = np.arange(Fr.w)[None, :] + 0 * ff
    return footN, footF, ff & (xs >= cx), ff & (xs < cx)   # (front: picture-right = model -x = the left leg, near)

def rows_leg(ys):
    L = V['left']; Fr = V['front']
    footN, footF, fR, fL = split_feet()
    mN = L.mask('legN') | footN; mF = L.mask('legF') | footF
    # the front view: the picture's left leg is cyan (model +x), the right one dark blue (model -x)
    cx = Fr.w / 2.0
    xs = np.arange(Fr.w)[None, :] + np.zeros((Fr.h, 1))
    legs = Fr.mask('legN', 'legF', 'foot')
    fxN = legs & (xs >= cx)      # picture right = model -x: the left leg (near in the left view)
    fxF = legs & (xs < cx)
    def zrow(m, y):
        r = int(round((y - L.fit[1][1]) / L.fit[1][0])); nz = np.nonzero(m[r])[0]
        return (L.X(nz[0]), L.X(nz[-1] + 1)) if len(nz) else None
    def xrow(m, y):
        r = int(round((y - Fr.fit[1][1]) / Fr.fit[1][0])); nz = np.nonzero(m[r])[0]
        return (Fr.X(nz[-1] + 1), Fr.X(nz[0])) if len(nz) else None     # model x = fit: decreasing with px -> lo, hi
    outL = []; outR = []
    for y in ys:
        zn = zrow(mN, y); zf = zrow(mF, y); xn = xrow(fxN, y); xf = xrow(fxF, y)
        if zn and zf and y > 1.9 and zf[1] >= zn[0] - 0.03:       # the far leg's back is hidden behind the near one: as thick as the near
            zf = (zf[0], max(zf[1], zf[0] + (zn[1] - zn[0]) * 0.95))
        if zn and xn: outL.append([y, xn[0], xn[1], zn[0], zn[1]])
        if zf and xf: outR.append([y, xf[0], xf[1], zf[0], zf[1]])
    return outL, outR

ys = stations(0.0, 3.0, 30, [(0.0, 0.5, 12)])[::-1]
lL, lR = rows_leg(ys)
out.append('# legs top to bottom: [y, x lo, x hi, z lo, z hi]; the left leg (-x: near in the left view), the right one (far)\nconst LEG_L := ' + fmt(lL) + '\n')
out.append('const LEG_R := ' + fmt(lR) + '\n')

def arm_rows(ys):
    L = V['left']; Fr = V['front']
    m = L.mask('arm', 'hand')
    cx = Fr.w / 2.0
    xs = np.arange(Fr.w)[None, :] + np.zeros((Fr.h, 1))
    fm = Fr.mask('arm', 'hand')
    res = {'L': [], 'R': []}
    for y in ys:
        r = int(round((y - L.fit[1][1]) / L.fit[1][0])); nz = np.nonzero(m[r])[0]
        rf = int(round((y - Fr.fit[1][1]) / Fr.fit[1][0]))
        if not len(nz): continue
        z = (L.X(nz[0]), L.X(nz[-1] + 1))
        for tag, sel in (('L', xs[0] >= cx), ('R', xs[0] < cx)):
            q = np.nonzero(fm[rf] & sel)[0]
            if len(q): res[tag].append([y, Fr.X(q[-1] + 1), Fr.X(q[0]), z[0], z[1]])
    return res
ar = arm_rows(stations(1.6, 3.2, 24)[::-1])
out.append('# the arms top to bottom: [y, x lo, x hi, z lo, z hi] (z from the left view, x from the front view)\nconst ARM_L := ' + fmt(ar['L']) + '\n')
out.append('const ARM_R := ' + fmt(ar['R']) + '\n')
Fr = V['front']; ym = Fr.sil
env = []
for y in np.arange(0.0, 5.0, 0.05):
    r = int(round((y - Fr.fit[1][1]) / Fr.fit[1][0]))
    if not (0 <= r < ym.shape[0]): continue
    nz = np.nonzero(ym[r])[0]
    if len(nz): env.append([y, abs(Fr.X(nz[0]) - Fr.X(nz[-1])) / 2.0])
out.append('# the front view\'s silhouette half width at each height (the body rings\' shape follows it): [y, half width]\nconst ENV := ' + fmt(env) + '\n')
# the head's cross-sections from the depth map (gpt/depth.png: white = near; aligned with the sheet): at each station the ring's half
# width at LV heights between the part's y extremes = the top view's half width there x the depth's relief at that height, taken
# relative to the column's own silhouette-edge depth (the x = 0 plane: the roof and the jaw's underside) and its peak depth
LV = 12
D = cv2.imread(W + '/gpt/depth.png')[:, :, 0].astype(float)
D = cv2.GaussianBlur(D, (0, 0), 1.5)
def depth_rows(rows, zmax):
    Lv = V['left']; out_ = []
    for r in rows:
        z, ylo, yhi, xlo, xhi = r[:5]
        if z > zmax: continue
        c = int(round((z - Lv.fit[0][1]) / Lv.fit[0][0]))
        col = D[:Lv.h, c]; sc = Lv.sil[:, c]
        nz = np.nonzero(sc)[0]
        if len(nz) < 10: continue
        edge = 0.5 * (col[nz[0] + 3] + col[nz[-1] - 3])
        rr = lambda y: int(round((y - Lv.fit[1][1]) / Lv.fit[1][0]))
        ys = [ylo + k / (LV - 1.0) * (yhi - ylo) for k in range(LV)]
        dv = np.array([col[min(max(rr(y), 0), Lv.h - 1)] for y in ys])
        peak = max(dv.max(), edge + 8.0)
        f = np.clip((dv - edge) / (peak - edge), 0.05, 1.0) ** 0.75      # (the depth is not metric: a flat roof and a boxy muzzle read as gentle slopes - the root evens it)
        ws = 0.5 * (xhi - xlo) * f
        ws = np.minimum(ws, [np.interp(y, [e[0] for e in env], [e[1] for e in env]) for y in ys])      # (never wider than the front view's outline at that height)
        out_.append([z, 0.5 * (xlo + xhi), ylo, yhi] + list(ws))
    a = np.array(out_)
    a[:, 4:] = ndi.gaussian_filter(a[:, 4:], (0.9, 0.8), mode='nearest')      # (the depth's pixel noise: a little across the stations and the levels)
    return [list(q) for q in a]
fine = np.array(body_table(['head', 'crest'], stations(-6.16, -4.35, 140), 'head', sigma=0.0, top_names=['head', 'crest', 'neck'], top_from=-4.5, min_dz=0.0))
coarse = []
for z in sorted(set([-6.16] + list(np.arange(-6.05, -4.4, 0.17)) + [-4.35])):
    w = fine[np.abs(fine[:, 0] - z) <= 0.09]
    if not len(w): continue
    coarse.append([z, w[:, 1].min(), w[:, 2].max(), w[:, 3].min(), w[:, 4].max()])      # (the window's extremes: the outline kept at each station)
hr = depth_rows(coarse, 99)
out.append('# the head\'s rings from the depth map: [z, centre x, y lo, y hi, then LV half widths at the levels between]\nconst HEADR := ' + fmt(hr) + '\n')
lip = MODEL['mouth2@left']; lip = lip[np.argsort(lip[:, 2])]
out.append('# the lip line (mouth2@left, the user-free ink trace): [z, y]\nconst LIP := ' + fmt([[q[2], q[1]] for q in lip]) + '\n')
open(OUT, 'w').write('\n'.join(out))
print('wrote', OUT)
