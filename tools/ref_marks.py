#!/usr/bin/env python3
"""The triceratops' user-marked traces (external/refs/triceratops/traces.json via `ref_compare.py traces --gd`) projected onto
its bare masses -> scripts/world/looks/triceratops_marks.gd (the look builds eyes, folds, nails, knobs... on them).
  1. godot --headless --path . -s <dump.gd>   (the look built with {"bare": true}, each object meshed, triangles to surf.txt)
  2. python3 tools/ref_marks.py surf.txt scripts/world/looks/triceratops_marks.gd [traces_gd.txt]
A mark: [id, kind, view, closed, points (3D on the surface), normals]; a knob: [id, "knob", "front", 1, outline (x, y)]."""
import re, sys, base64, numpy as np

def load_gd(path):
    T = {}; cur = None
    for l in open(path):
        m = re.match(r'# (\S+) \((\w+), (\w+) view\)', l)
        if m: cur = (m.group(1), m.group(2), m.group(3)); continue
        m = re.match(r'const (\S+) := PackedVector3Array\(\[(.*)\]\)', l)
        if m and cur:
            pts = np.array(re.findall(r'Vector3\(([-\d.]+), ([-\d.]+), ([-\d.]+)\)', m.group(2)), float)
            T[cur[0]] = dict(kind=cur[1], view=cur[2], pts=pts)
    return T

def load_surf(path):
    V = []; F = []; off = 0
    L = open(path).read().split('\n')
    i = 0
    while i < len(L):
        if L[i].startswith('O '):
            v = np.frombuffer(base64.b64decode(L[i + 1]), np.float32).reshape(-1, 3)
            ix = np.frombuffer(base64.b64decode(L[i + 2]), np.int32).reshape(-1, 3)
            V.append(v); F.append(ix + off); off += len(v); i += 3
        else: i += 1
    V = np.concatenate(V).astype(float); F = np.concatenate(F)
    return V[F]          # (N, 3, 3)

AX = {'left': (1, 2, 0, -1), 'front': (0, 1, 2, -1), 'top': (0, 2, 1, +1)}   # a, b, depth axis, camera side

class Caster:
    def __init__(self, tris):
        self.t = tris
        n = np.cross(tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0]); self.nrm = n / (np.linalg.norm(n, axis=1)[:, None] + 1e-12)
        self.cache = {}
    def prep(self, view):
        if view in self.cache: return self.cache[view]
        a, b, d, side = AX[view]
        P = self.t[:, :, [a, b]]
        lo = P.min(1); hi = P.max(1)
        self.cache[view] = (P, lo, hi); return self.cache[view]
    def hit(self, view, qa, qb):
        a, b, d, side = AX[view]
        P, lo, hi = self.prep(view)
        m = (lo[:, 0] <= qa) & (hi[:, 0] >= qa) & (lo[:, 1] <= qb) & (hi[:, 1] >= qb)
        idx = np.nonzero(m)[0]
        if not len(idx): return None
        p = P[idx]
        v0 = p[:, 1] - p[:, 0]; v1 = p[:, 2] - p[:, 0]; v2 = np.array([qa, qb]) - p[:, 0]
        den = v0[:, 0] * v1[:, 1] - v1[:, 0] * v0[:, 1]
        ok = np.abs(den) > 1e-12
        u = (v2[:, 0] * v1[:, 1] - v1[:, 0] * v2[:, 1]) / np.where(ok, den, 1)
        w = (v0[:, 0] * v2[:, 1] - v2[:, 0] * v0[:, 1]) / np.where(ok, den, 1)
        inside = ok & (u >= -1e-6) & (w >= -1e-6) & (u + w <= 1 + 1e-6)
        if not inside.any(): return None
        idx = idx[inside]; u = u[inside]; w = w[inside]
        tri = self.t[idx]
        pt = tri[:, 0] + u[:, None] * (tri[:, 1] - tri[:, 0]) + w[:, None] * (tri[:, 2] - tri[:, 0])
        dep = pt[:, d] * side            # camera side: left sees -x (min x), front -z (min z), top +y (max y)
        k = np.argmax(dep) if side > 0 else np.argmin(pt[:, d])
        n = self.nrm[idx[k]].copy()
        # face the camera
        cam = np.zeros(3); cam[d] = side
        if np.dot(n, cam) < 0: n = -n
        return pt[k], n
    def project(self, view, a, b):
        r = self.hit(view, a, b)
        if r: return r
        for rad in (0.015, 0.03, 0.05, 0.08):
            for k in range(8):
                t = k * np.pi / 4
                r = self.hit(view, a + rad * np.cos(t), b + rad * np.sin(t))
                if r: return r
        return None

def resample(p2, n, closed):
    p = np.array(p2, float)
    if closed: p = np.vstack([p, p[:1]])
    seg = np.linalg.norm(np.diff(p, axis=0), axis=1); s = np.r_[0, np.cumsum(seg)]
    if s[-1] < 1e-9: return p[:n]
    t = np.linspace(0, s[-1], n + 1)[:-1] if closed else np.linspace(0, s[-1], n)
    return np.c_[np.interp(t, s, p[:, 0]), np.interp(t, s, p[:, 1])]

def thin(p2, step, closed):
    p = np.array(p2, float)
    L = sum(np.linalg.norm(np.diff(np.vstack([p, p[:1]] if closed else p), axis=0), axis=1))
    n = int(max(3 if closed else 2, min(16, round(L / step) + 1)))
    if closed: n = max(n, 6)
    return resample(p, n, closed)

def is_closed(p, tol):
    return len(p) >= 4 and np.linalg.norm(p[0] - p[-1]) < tol

def fmt(P):
    return '[' + ', '.join('%.4f' % v for q in P for v in q) + ']'

def main():
    surf, out = sys.argv[1], sys.argv[2]
    gd = sys.argv[3] if len(sys.argv) > 3 else '/tmp/claude-1000/gd.txt'
    asset = sys.argv[4] if len(sys.argv) > 4 else 'triceratops'
    T = load_gd(gd); C = Caster(load_surf(surf))
    marks = []; stats = {}
    def add(name, kind, view, pts2, closed, n_ring=None, step=0.09):
        if closed and n_ring: q = resample(pts2, n_ring, True)
        else: q = thin(pts2, step, closed)
        # smooth a polyline a little (the traces are pixel steps)
        if not closed and len(q) > 4:
            q2 = q.copy(); q2[1:-1] = 0.25 * q[:-2] + 0.5 * q[1:-1] + 0.25 * q[2:]; q = q2
        P = []; N = []; S = []
        for a, b in q:
            r = C.project(view, a, b)
            if r: P.append(r[0]); N.append(r[1]); S.append((a, b))
        # a trace over an edge of the model hits two surfaces far apart (a leg, then the one behind it): split at the jump, keep the longest run
        if len(P) > 1:
            d = AX[view][2]; runs = [[0]]
            for i in range(1, len(P)):
                if abs(P[i][d] - P[i - 1][d]) > 0.1 + 2.5 * np.hypot(S[i][0] - S[i - 1][0], S[i][1] - S[i - 1][1]): runs.append([i])
                else: runs[-1].append(i)
            if closed and len(runs) > 1: P = []
            else:
                best = max(runs, key=len); P = [P[i] for i in best]; N = [N[i] for i in best]
        stats[kind] = stats.get(kind, [0, 0]); stats[kind][0] += 1
        if len(P) < (4 if closed else 2): stats[kind][1] += 1; return
        marks.append([name, kind, view, 1 if closed else 0, np.array(P), np.array(N)])
    for name, t in T.items():
        base, view = name.split('@'); pts = t['pts']
        if asset == 'trex':
            # the trex's inks: eyes (arcs round the eye: the eye is built on their centre and size), the nostril (a loop) and the
            # mouth line, folds (kept when long enough), toe seams / ankle creases ("foot"); the claws, the teeth and the spine's
            # scale row (the rim loops) are built by the look from the measured numbers
            if base.startswith(('outline', 'rim', 'nail')): continue
            if view == 'front': q = pts[:, [0, 1]]
            elif view == 'left': q = pts[:, [1, 2]]
            else: q = pts[:, [0, 2]]
            if len(q) < 2: continue
            if base.startswith('eye'):
                if view == 'top': continue
                add(name, 'eyering', view, q, False, step=0.05)
            elif base.startswith('mouth'):
                if t['kind'] == 'shape' and len(q) >= 8 and (q.max(0) - q.min(0)).max() < 0.4:
                    if view == 'left': add(name, 'nostril', view, q, True, 8)
                elif len(q) >= 3 and view == 'left': add(name, 'mouth', view, q, False, step=0.1)
            elif base.startswith('foot'):
                add(name, 'foot', view, q, False, step=0.08)
            elif base.startswith('fold'):
                if np.linalg.norm(np.diff(q, axis=0), axis=1).sum() >= 0.32: add(name, 'fold', view, q, False, step=0.11)
            continue
        if base.startswith(('outline', 'beak', 'nose_horn', 'foot_')): continue
        if view == 'front': q = pts[:, [0, 1]]
        elif view == 'left': q = pts[:, [1, 2]]
        else: q = pts[:, [0, 2]]
        if view == 'left': q = pts[:, [1, 2]]; q = q[:, ::-1]      # (a, b) = (y, z) in AX['left'] -> keep as (y, z)
        if view == 'left': q = pts[:, [1, 2]]
        size = q.max(0) - q.min(0)
        if len(q) < 3 and not base.startswith(('fold', 'foot')): continue
        if len(q) < 2: continue
        closed = t['kind'] == 'shape' or is_closed(q, 0.05)
        if base.startswith('rim'):
            if view == 'front' and t['kind'] == 'shape' and len(q) >= 8 and size.min() > 0.1 and q.mean(0)[1] > 2.15 and abs(q.mean(0)[0]) > 0.7 or (view == 'front' and t['kind'] == 'shape' and len(q) >= 8 and q.mean(0)[1] > 3.5):
                marks.append([name, 'knob', 'front', 1, resample(q, 8, True), None]); continue
            if t['kind'] == 'shape' and len(q) >= 8: continue            # the knobs seen from the side / above: the front loops stand for them
            if len(q) < 3: continue
            add(name, 'rim', view, q, False)
        elif base.startswith('eye'):
            if t['kind'] == 'shape' and len(q) >= 4: add(name, 'eyepad', view, q, True, 8)
            elif len(q) >= 3: add(name, 'eyering', view, q, closed)
        elif base.startswith('mouth'):
            if t['kind'] == 'shape' and len(q) >= 8 and size.max() < 0.3: add(name, 'nostril', view, q, True, 8)
            elif len(q) >= 3: add(name, 'mouth', view, q, closed)
        elif base.startswith('nail'):
            if len(q) >= 5: add(name, 'nail', view, q, True, 8)
        elif base.startswith('foot'):
            add(name, 'foot', view, q, False, step=0.08)
        elif base.startswith('fold'):
            add(name, 'fold', view, q, False)
    if asset == 'trex':
        # the eyeball: centre and radius of the left view's two eye arcs (eye1@left, eye2@left), on the surface under the centre
        E_ = np.vstack([T[n]['pts'][:, [1, 2]] for n in ('eye1@left', 'eye2@left') if n in T])
        c = 0.5 * (E_.min(0) + E_.max(0)); rad = 0.25 * float((E_.max(0) - E_.min(0)).sum())
        r = C.project('left', c[0], c[1])
        if r: marks.append(['eyeball_R%d@left' % round(rad * 1000), 'eyeball', 'left', 0, np.array([r[0]]), np.array([r[1]])])
    print({k: v for k, v in stats.items()}, 'marks', len(marks), 'knobs', sum(1 for m in marks if m[1] == 'knob'))
    with open(out, 'w') as f:
        f.write('extends RefCounted\n## The ink traces (external/refs/%s/traces.json) projected onto the bare masses by\n' % asset +
                '## tools/ref_marks.py (do not edit: regenerate). [id, kind, view, closed, flat x, y, z floats of the points on the surface, their normals]; kind "knob": the\n'
                '## front view\'s loop [x, y] x 8 (the frill rim\'s knob: its base).\n\nconst M := [\n')
        for m in marks:
            if m[1] == 'knob':
                f.write('\t["%s", "knob", "front", 1, %s, []],\n' % (m[0], fmt(m[4])))
            else:
                f.write('\t["%s", "%s", "%s", %d, %s, %s],\n' % (m[0], m[1], m[2], m[3], fmt(m[4]), fmt(m[5])))
        f.write(']\n')

main()
