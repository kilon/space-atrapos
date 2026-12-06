"""The automaton (you on foot), rebuilt from its reference sheets
(external/images/player_on_foot_idle.png / _aim.png): cream ceramic armour
over a dark slate frame - broad wedge pauldrons, a breastplate in two halves
round an orange light, flared greaves, heavy boots - red panels, orange
lights, a smooth helmet over a dark visor, a long cream-and-orange rifle.
Built from the kit's parts, each on one bone of the kit's rig.

The frame (legs / body / arms) is shared: the pirate, Kilon and the Minoan
androids wear it in their own colours (the same material keys). What only the
automaton has - its helmet, its marks, its rifle - is in head(), the "tri"
marks and rifle(). The makers skin / drape / cable (surfaces through rings of
points: cloth, hoods, hat brims, hoses) are here for every skin."""
import math

import bmesh
from mathutils import Vector

import kit
from kit import ball, bone, box, decal, loft, mirror, plate, rot, tube

KNEE_Z = kit.HIP_Z - kit.THIGH
AZ = kit.ANKLE_Z


def materials():
    # (the palette of the user's reference sheet, 2026-12-05: cream ceramic, dark red, gold, warm dark slate, cyan and amber lights)
    kit.M.update({
        "armor": kit.mat_toon("AUT_Armor", "#e8cc9c", shade=0.60, hi=0.05, tint=(0.95, 0.9, 0.96)),
        "armor2": kit.mat_toon("AUT_Armor2", "#d2bc96", shade=0.62, tint=(0.93, 0.9, 1.0)),
        "joint": kit.mat_toon("AUT_Joint", "#292b36", shade=0.62),
        "grey": kit.mat_toon("AUT_Grey", "#454653", shade=0.66),
        "red": kit.mat_toon("AUT_Red", "#8b2a2a", shade=0.68, hi=0.06, tint=(0.95, 0.85, 0.9)),
        "red2": kit.mat_toon("AUT_Red2", "#6e1612", shade=0.7),
        "gold": kit.mat_toon("AUT_Gold", "#d79a3c", shade=0.7, hi=0.2),
        "glow": kit.mat_glow("AUT_Glow", "#ff6a00", 0.7),
        "glow_y": kit.mat_glow("AUT_GlowY", "#ffa010", 0.8),
        "glow_c": kit.mat_glow("AUT_GlowCyan", "#00d9e8", 1.4),
        "gun": kit.mat_toon("AUT_Gun", "#454a5a", shade=0.62, hi=0.12),
        "gun_o": kit.mat_toon("AUT_GunOrange", "#f29418", shade=0.72),
        "visor": kit.mat_toon("AUT_VisorGunmetal", "#171a26", shade=0.6, hi=0.2),     # (the eyes' dark glass: polished - not "AUT_Gun...", the rifle's names)
        "ink": kit.mat_outline(),
    })


TRI = [(-1.0, 1.0), (1.0, 1.0), (0.0, -0.9)]
MARK = "tri"               # the pauldrons' mark: the automaton's red triangles, or a skin's own (PAULDRON_MARK)
PAULDRON_MARK = [None]


def _scale(pts, sx, sy=None):
    sy = sy if sy is not None else sx
    return [(x * sx, y * sy) for (x, y) in pts]


def dec(*a, **k):
    """A decal on a curved part: cut twice (16 triangles a triangle - the kit's 3 cuts make 64)."""
    k.setdefault("cuts", 2)
    return decal(*a, **k)


# ---------------------------------------------------------------- makers for every skin

def skin(name, rings, mat="armor", closed=True, caps=False, thick=0.0, smooth=True, split=0.0, skip=(), lining=None, inside=None):
    """A surface through rings of points (every ring the same count, in order).
    closed: each ring a loop (caps: its two ends filled) - else a sheet.
    thick: both its sides (cloth, a shell: the game draws front faces only);
    split: edges sharper than this (degrees) stay sharp; skip: (ring, column)
    quads left out (holes, tatters); lining: the material of its other side
    (with thick), the side facing the point `inside`."""
    bm = bmesh.new()
    rows = [[bm.verts.new(Vector(p)) for p in ring] for ring in rings]
    n = len(rows[0])
    for k in range(len(rows) - 1):
        for i in range(n if closed else n - 1):
            if (k, i) in skip:
                continue
            j = (i + 1) % n
            bm.faces.new((rows[k][i], rows[k][j], rows[k + 1][j], rows[k + 1][i]))
    if caps and closed:
        bm.faces.new(rows[0][::-1])
        bm.faces.new(rows[-1])
    loose = [v for v in bm.verts if not v.link_faces]
    if loose:
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    ob = kit.mesh_object(name, bm, [mat] + ([lining] if lining else []), smooth=smooth, outline=0.0)
    if inside is not None:                 # (its faces turned away from the inside)
        c = Vector(inside)
        if sum((p.center - c).dot(p.normal) * p.area for p in ob.data.polygons) < 0:
            ob.data.flip_normals()
    if thick > 0:
        s = ob.modifiers.new("Thick", "SOLIDIFY")
        s.thickness = thick
        s.offset = 0.0
        if lining:
            s.material_offset = 1
    if split > 0:
        e = ob.modifiers.new("Split", "EDGE_SPLIT")
        e.split_angle = math.radians(split)
    return ob


def arc(c, rx, ry, a0, a1, n, z=None):
    """n + 1 points on an ellipse round c (x, y, z): the angles a0..a1 (degrees: 0 = behind, 90 = its left, 180 = in front)."""
    out = []
    for i in range(n + 1):
        a = math.radians(a0 + (a1 - a0) * i / n)
        out.append((c[0] + rx * math.sin(a), c[1] + ry * math.cos(a), c[2] if z is None else z))
    return out


def drape_rings(a0, a1, top, hem, cols=10, rows=6, pleat=0.0, waves=3.0, phase=0.0, flare=1.3, rag=None, t0=0.0, t1=1.0, grow=0.0):
    """The rings of a hanging cloth panel (drape): rows + 1 of cols + 1 points, from the top (or t0) to the hem (or t1)."""
    rings = []
    a0 = a0 if isinstance(a0, tuple) else (a0, a0)        # (an end of the arc: the same all the way down, or (top, hem))
    a1 = a1 if isinstance(a1, tuple) else (a1, a1)
    for k in range(rows + 1):
        t = t0 + (t1 - t0) * k / rows
        f = t ** flare
        cx, cy, rx, ry = (top[i] + (hem[i] - top[i]) * f for i in range(4))
        z = top[4] + (hem[4] - top[4]) * t
        b0 = a0[0] + (a0[1] - a0[0]) * t
        b1 = a1[0] + (a1[1] - a1[0]) * t
        row = []
        for i in range(cols + 1):
            u = i / cols
            a = math.radians(b0 + (b1 - b0) * u)
            w = 1.0 + (pleat * t * math.cos(waves * math.tau * u + phase) + grow) / max(rx, ry)
            zz = z
            if rag and k >= rows - 1 and t1 >= 1.0:
                zz -= rag[i % len(rag)] * (1.0 if k == rows else 0.3)
            row.append((cx + rx * w * math.sin(a), cy + ry * w * math.cos(a), zz))
        rings.append(row)
    return rings


def drape(name, a0, a1, top, hem, mat="coat", cols=10, rows=6, thick=0.014, pleat=0.0, waves=3.0, phase=0.0, flare=1.3,
          rag=None, skip=(), split=0.0, lining=None, t0=0.0, t1=1.0, grow=0.0):
    """A hanging cloth panel: the arc a0..a1 (degrees round the body: 0 = behind,
    90 = its left, 180 = in front; an end may be (at the top, at the hem)) of
    the ellipse top = (cx, cy, rx, ry, z), widening to hem = (cx, cy, rx, ry, z).
    pleat: its folds (m at the hem, `waves` of them); rag: the hem's tatters -
    how much longer each column hangs (m); t0..t1: only that part of its length
    (a band on it, `grow` proud of it); lining: its inner side's material."""
    rings = drape_rings(a0, a1, top, hem, cols, rows, pleat, waves, phase, flare, rag, t0, t1, grow)
    return skin(name, rings, mat, closed=False, thick=thick, split=split, skip=skip, lining=lining,
                inside=(top[0], top[1], (top[4] + hem[4]) * 0.5) if lining else None)


def _spline(pts, steps):
    """Points along the smooth curve through pts (Catmull-Rom)."""
    p = [Vector(q) for q in pts]
    p = [p[0] * 2 - p[1]] + p + [p[-1] * 2 - p[-2]]
    out = []
    for k in range(1, len(p) - 2):
        for s in range(steps):
            t = s / steps
            out.append(0.5 * ((2 * p[k]) + (-p[k - 1] + p[k + 1]) * t + (2 * p[k - 1] - 5 * p[k] + 4 * p[k + 1] - p[k + 2]) * t * t
                              + (-p[k - 1] + 3 * p[k] - 3 * p[k + 1] + p[k + 2]) * t * t * t))
    out.append(p[-2])
    return out


def cable(name, pts, r0, r1=None, mat="joint", seg=8, steps=4, flat=1.0, hint=(0.3, 0.2, 1.0)):
    """A hose along the smooth curve through pts, r0 thick at its start, r1 at
    its end (flat: its section's other half-size, a ribbon's or a strap's)."""
    r1 = r0 if r1 is None else r1
    path = _spline(pts, steps)
    rings = []
    side = None
    for k, c in enumerate(path):
        d = (path[min(k + 1, len(path) - 1)] - path[max(k - 1, 0)]).normalized()
        if side is None:
            side = d.cross(Vector(hint))
            if side.length < 1e-4:
                side = d.orthogonal()
        side = (side - d * side.dot(d)).normalized()
        up = d.cross(side)
        r = r0 + (r1 - r0) * k / (len(path) - 1)
        rings.append([tuple(c + side * (math.cos(math.tau * i / seg) * r) + up * (math.sin(math.tau * i / seg) * r * flat)) for i in range(seg)])
    return skin(name, rings, mat, closed=True, caps=True)


# ---------------------------------------------------------------- the frame

def legs(sx, sf):
    hx = kit.HIP_X * sx
    # ---- thigh: a full plate, widest below the hip, a long panel down its outside
    bone("thigh" + sf)
    ball("Hip", (hx, 0, kit.HIP_Z), 0.082, "joint")
    loft("ThighCore", (hx, 0.005, kit.HIP_Z - 0.03), (hx, 0.0, KNEE_Z + 0.02),
         [(0, 0.070, 0.074), (1, 0.048, 0.052)], mat="joint", seg=14)
    th = loft("ThighArmor", (hx + 0.020 * sx, -0.006, kit.HIP_Z - 0.03), (hx + 0.004 * sx, -0.004, KNEE_Z + 0.095),
              [(0, 0.058, 0.068, 3.4), (0.14, 0.078, 0.088, 4.2), (0.36, 0.083, 0.094, 4.2, 0, 0.004), (0.72, 0.070, 0.080, 3.8),
               (1, 0.055, 0.064, 3.2)], cap=0.7)
    plate("ThighPlate", [(0, 0.115), (0.04, 0.085), (0.032, -0.07), (0, -0.10), (-0.032, -0.07), (-0.04, 0.085)],
          (hx + 0.022 * sx, -0.092, 0.80), (0.12 * sx, -1, 0.05), thick=0.02, mat="armor", bevel=0.007)
    tube("HipDisc", (hx + 0.085 * sx, 0.0, kit.HIP_Z - 0.035), (hx + 0.112 * sx, 0.0, kit.HIP_Z - 0.035), 0.05, 0.044, mat="armor2", seg=14)
    tube("HipDiscIn", (hx + 0.108 * sx, 0.0, kit.HIP_Z - 0.035), (hx + 0.118 * sx, 0.0, kit.HIP_Z - 0.035), 0.024, mat="joint", seg=10)
    tube("ThighBand", (hx, -0.004, KNEE_Z + 0.105), (hx, -0.004, KNEE_Z + 0.062), 0.059, 0.054, mat="grey", seg=14)
    side = [(0, 0.125), (0.036, 0.085), (0.03, -0.09), (0, -0.125), (-0.03, -0.09), (-0.036, 0.085)]
    dec("ThighSide", _scale(side, 1.22, 1.12), (hx + 0.09 * sx, -0.02, 0.765), (sx, -0.35, 0), th, mat="joint", outline=0, offset=0.002,
        thick=0.004)
    dec("ThighRed", side, (hx + 0.09 * sx, -0.02, 0.765), (sx, -0.35, 0), th, offset=0.006)
    dec("ThighSlot", [(-0.012, 0.04), (0.012, 0.04), (0.009, -0.04), (-0.009, -0.04)],
        (hx - 0.02 * sx, -0.085, 0.655), (-0.2 * sx, -1, 0), th, mat="joint", outline=0, cuts=1)
    dec("ThighGlow", [(-0.005, 0.022), (0.005, 0.022), (0.005, -0.022), (-0.005, -0.022)],
        (hx - 0.02 * sx, -0.085, 0.645), (-0.2 * sx, -1, 0), th, mat="glow", offset=0.009, outline=0, cuts=1)
    # ---- shin: the knee's cap, a greave swelling at the calf and flaring at the ankle
    bone("shin" + sf)
    ball("Knee", (hx, 0.0, KNEE_Z), 0.058, "joint")
    box("KneeCap", (0.088, 0.05, 0.125), (hx, -0.062, KNEE_Z + 0.006), taper=((0.72, 1.0), (0.6, 0.7)), r=rot(8), bevel=0.014)
    box("KneeLight", (0.014, 0.012, 0.022), (hx, -0.089, KNEE_Z - 0.012), mat="glow", r=rot(8), bevel=0.0)
    tube("KneeBolt", (hx - 0.064, 0, KNEE_Z), (hx + 0.064, 0, KNEE_Z), 0.026, mat="grey")
    loft("ShinCore", (hx, 0.004, KNEE_Z - 0.03), (hx, 0.004, AZ + 0.02), [(0, 0.05, 0.055), (1, 0.04, 0.045)], mat="joint", seg=14)
    sh = loft("Greave", (hx, -0.004, KNEE_Z - 0.075), (hx, 0.002, AZ + 0.04),
              [(0, 0.048, 0.056, 3), (0.16, 0.066, 0.080, 3.2, 0, -0.012), (0.42, 0.070, 0.086, 3.2, 0, -0.016),
               (0.78, 0.055, 0.064, 3, 0, -0.004), (1, 0.064, 0.074, 3.5)], cap=0.6)
    loft("AnkleCuff", (hx, 0.002, AZ + 0.085), (hx, 0.002, AZ + 0.03), [(0, 0.062, 0.071, 3.4), (1, 0.071, 0.082, 3.6)], mat="armor2", seg=16)
    plate("ShinPlate", [(0, 0.11), (0.032, 0.07), (0.024, -0.09), (0, -0.115), (-0.024, -0.09), (-0.032, 0.07)],
          (hx, -0.081, 0.345), (0, -1, 0.06), thick=0.022, mat="armor", bevel=0.007)
    dec("ShinStrip", [(-0.006, 0.07), (0.006, 0.07), (0.006, -0.07), (-0.006, -0.07)],
        (hx + 0.06 * sx, -0.01, 0.33), (sx, -0.25, 0), sh, mat="glow", outline=0.002, cuts=1)
    dec("ShinRed", [(0, 0.09), (0.036, 0.01), (0.0, -0.085), (-0.036, 0.01)],
        (hx + 0.046 * sx, -0.06, 0.31), (0.75 * sx, -1, 0), sh)
    box("ShinLight", (0.01, 0.01, 0.028), (hx, -0.097, 0.33), mat="glow", bevel=0.0)
    dec("CalfDark", [(-0.03, 0.11), (0.03, 0.11), (0.022, -0.11), (-0.022, -0.11)],
        (hx, 0.08, 0.34), (0, 1, 0), sh, mat="joint", offset=0.002, thick=0.004)
    dec("CalfGlow", [(-0.011, 0.085), (0.011, 0.085), (0.011, -0.085), (-0.011, -0.085)],
        (hx, 0.08, 0.34), (0, 1, 0), sh, mat="glow", outline=0.003, offset=0.006, cuts=1)
    # ---- foot: a heavy boot in plates
    bone("foot" + sf)
    ball("Ankle", (hx, 0.0, AZ), 0.05, "joint")
    box("Sole", (0.118, 0.305, 0.034), (hx, -0.072, 0.017), mat="joint", taper=(0.94, 0.97), bevel=0.008)
    box("Heel", (0.106, 0.11, 0.10), (hx, 0.042, 0.08), taper=(0.85, 0.75))
    box("Boot", (0.114, 0.16, 0.095), (hx, -0.068, 0.078), taper=(0.82, 0.82), shear=(0, 0.028))
    box("Toe", (0.112, 0.115, 0.062), (hx, -0.172, 0.064), taper=(0.8, 0.55), shear=(0, 0.026))
    box("ToeRed", (0.074, 0.05, 0.03), (hx, -0.146, 0.116), mat="red", r=rot(-22), bevel=0.006, outline=0.004)
    box("AnkleGuard", (0.10, 0.03, 0.10), (hx, -0.062, AZ + 0.05), taper=(0.7, 1.0), r=rot(14))
    box("BootSide", (0.012, 0.10, 0.03), (hx + 0.056 * sx, 0.01, 0.062), mat="red", bevel=0.004, r=rot(-12))
    box("HeelDark", (0.06, 0.012, 0.05), (hx, 0.094, 0.085), mat="joint", bevel=0.004)


def body():
    # ---- pelvis: the dark hips, a wedge in front, plates at the sides and behind
    bone("pelvis")
    loft("Hips", (0, 0.005, 0.90), (0, 0.005, 1.085), [(0, 0.10, 0.085, 3), (0.5, 0.160, 0.105, 3), (1, 0.125, 0.092, 3)], mat="joint")
    box("Cod", (0.115, 0.07, 0.18), (0, -0.088, 0.972), taper=((0.38, 0.8), (1.0, 1.0)), r=rot(-10), bevel=0.014)
    box("CodRed", (0.03, 0.02, 0.07), (0, -0.126, 0.985), mat="joint", r=rot(-10), bevel=0.004, outline=0.003)
    loft("Belt", (0, 0.004, 1.052), (0, 0.004, 1.102), [(0, 0.148, 0.108, 3.6), (1, 0.146, 0.107, 3.6)], mat="armor2", seg=24)
    box("Buckle", (0.075, 0.03, 0.06), (0, -0.106, 1.078), mat="grey", bevel=0.01)
    box("BuckleIn", (0.04, 0.012, 0.03), (0, -0.122, 1.078), mat="joint", bevel=0.004)
    for sx in (1.0, -1.0):
        box("HipPlate", (0.05, 0.16, 0.16), (0.158 * sx, 0.0, 0.998), taper=((0.7, 0.7), (1.0, 1.0)), r=rot(0, 10 * sx), bevel=0.016)
        box("HipRed", (0.012, 0.06, 0.075), (0.186 * sx, 0.0, 1.008), mat="red", r=rot(0, 10 * sx), bevel=0.004, outline=0.003)
        box("FrontTasset", (0.075, 0.03, 0.115), (0.092 * sx, -0.094, 1.0), taper=((0.6, 1.0), (1.0, 1.0)), r=rot(-8, 0, -14 * sx), bevel=0.01)
        box("Rear", (0.105, 0.05, 0.14), (0.062 * sx, 0.09, 0.975), taper=((0.6, 0.8), (1.0, 1.0)), r=rot(12, 0, 8 * sx), bevel=0.016)
    # ---- spine: the dark waist, its plates
    bone("spine")
    loft("Waist", (0, 0.0, 1.07), (0, 0.0, 1.30), [(0, 0.115, 0.086, 3), (0.5, 0.105, 0.08, 3), (1, 0.135, 0.10, 3)], mat="joint")
    for k in range(2):
        box("Abs", (0.125 + k * 0.03, 0.032, 0.062), (0, -0.074 - k * 0.008, 1.14 + k * 0.076), mat="armor2", bevel=0.012,
            taper=((0.78, 1.0), (1.0, 1.0)))
    for sx in (1.0, -1.0):
        box("Flank", (0.035, 0.11, 0.12), (0.112 * sx, 0.0, 1.19), mat="grey", taper=(0.9, 0.8), r=rot(0, -6 * sx))
        box("Loin", (0.06, 0.03, 0.10), (0.05 * sx, 0.082, 1.19), mat="armor2", bevel=0.01, r=rot(4))
    # ---- chest: a dark frame carrying the breastplate's two halves, the blades behind
    bone("chest")
    loft("ChestFrame", (0, 0.0, 1.27), (0, 0.0, 1.585),
         [(0, 0.138, 0.100, 3.2), (0.35, 0.180, 0.112, 3.2, 0, 0.002), (0.75, 0.190, 0.112, 3.2), (1, 0.14, 0.095, 3)],
         mat="joint", cap=0.5)
    box("Collar", (0.20, 0.17, 0.06), (0, 0.01, 1.585), mat="joint", taper=(0.7, 0.75))
    for sx in (1.0, -1.0):
        # (a loft built upward has its x = +X: dx as given)
        pec = loft("Pec", (0.094 * sx, -0.050, 1.318), (0.108 * sx, -0.026, 1.578),
                   [(0, 0.058, 0.050, 3.4), (0.22, 0.086, 0.076, 3.6), (0.62, 0.098, 0.084, 3.6), (0.9, 0.092, 0.07, 3.4),
                    (1, 0.08, 0.055, 3.2)], cap=0.5)
        dec("PecRed", _scale(TRI, 0.022, 0.02), (0.15 * sx, -0.125, 1.515), (0.25 * sx, -1, 0.1), pec, cuts=1)
        dec("PecSlot", [(-0.03, 0.007), (0.03, 0.007), (0.03, -0.007), (-0.03, -0.007)], (0.115 * sx, -0.125, 1.43), (0.1 * sx, -1, 0), pec,
            mat="joint", outline=0, cuts=1)
        box("Rib", (0.095, 0.04, 0.05), (0.118 * sx, -0.088, 1.31), mat="armor2", r=rot(0, 0, -16 * sx), bevel=0.012,
            taper=((0.8, 1.0), (1.0, 1.0)))
        box("SidePlate", (0.04, 0.15, 0.15), (0.186 * sx, 0.0, 1.41), taper=((0.8, 0.8), (1.0, 1.0)), bevel=0.014)
        # shoulder blades, the plates from the neck to the shoulders
        loft("Blade", (0.094 * sx, 0.048, 1.33), (0.108 * sx, 0.036, 1.575),
             [(0, 0.058, 0.05, 3.4), (0.3, 0.088, 0.072, 3.6), (0.75, 0.096, 0.076, 3.6), (1, 0.08, 0.055, 3.2)], cap=0.5)
        box("Trap", (0.12, 0.14, 0.05), (0.118 * sx, 0.0, 1.586), taper=(0.7, 0.8), r=rot(0, 16 * sx), bevel=0.016)
    # the light in the middle of the chest
    tube("ChestRing", (0, -0.10, 1.40), (0, -0.147, 1.40), 0.046, 0.042, mat="joint", seg=20)
    tube("ChestLight", (0, -0.135, 1.40), (0, -0.154, 1.40), 0.031, mat="glow", seg=18, outline=0)
    tube("ChestCore", (0, -0.145, 1.40), (0, -0.160, 1.40), 0.015, mat="glow_y", seg=12, outline=0)
    box("Gorget", (0.085, 0.04, 0.045), (0, -0.094, 1.562), bevel=0.01, taper=((0.5, 1.0), (1.0, 0.8)), r=rot(14))
    box("Sternum", (0.03, 0.03, 0.10), (0, -0.112, 1.49), mat="armor2", bevel=0.008, taper=((0.6, 1.0), (1.0, 1.0)))
    # the spine's lights down the back
    box("BackSpine", (0.07, 0.05, 0.33), (0, 0.10, 1.42), mat="joint", bevel=0.01)
    for k in range(4):
        w = 0.05 - k * 0.006
        box("BackGlow", (w, 0.02, 0.045), (0, 0.125, 1.535 - k * 0.068), mat="glow", bevel=0.004, outline=0.0025)


def head():
    """The automaton's helmet: a smooth dome running down into the mask - two
    slanted lights in dark glass under the brow, a ridge down the nose, a narrow
    chin - red rings at the ears, the triangle on the brow."""
    bone("head")
    tube("Neck", (0, 0.012, 1.57), (0, 0.006, 1.68), 0.05, 0.048, mat="joint")
    loft("Skull", (0, 0.02, 1.645), (0, 0.022, 1.80), [(0, 0.054, 0.070, 2.6), (0.5, 0.076, 0.092, 2.6), (1, 0.08, 0.094, 2.6)], mat="joint", cap=0.4)
    # the dome: tipped back a little, so its rim is a brow in front and comes down the nape behind
    dome = loft("Dome", (0, 0.024, 1.768), (0, 0.05, 1.905),
                [(0, 0.090, 0.110, 2.4), (0.22, 0.094, 0.115, 2.3), (0.5, 0.088, 0.108, 2.2), (0.72, 0.074, 0.092, 2.1),
                 (0.88, 0.052, 0.066, 2.0), (1, 0.022, 0.03, 2)], cap=0.5, seg=24)
    loft("Nape", (0, 0.055, 1.662), (0, 0.045, 1.772), [(0, 0.056, 0.060, 2.6), (0.6, 0.082, 0.082, 2.5), (1, 0.09, 0.09, 2.4)], cap=0.3)
    # the mask: from the brow to a narrow chin; the eyes' dark glass in it, their lights slanted
    face = loft("Face", (0, -0.058, 1.640), (0, -0.05, 1.80),
                [(0, 0.020, 0.022, 3.4), (0.2, 0.034, 0.034, 3.4), (0.45, 0.056, 0.044, 3.4), (0.72, 0.074, 0.048, 3.2), (1, 0.078, 0.046, 3.0)],
                cap=0.3, seg=24)
    for sx in (1.0, -1.0):
        # (a decal facing forward has its x to the character's right: -sx puts the high corner outside)
        so = [(-0.031, -0.020), (-0.030, -0.002), (0.026, 0.022), (0.038, 0.014), (0.034, -0.004), (0.004, -0.018)]
        ey = [(-0.021, -0.011), (-0.019, -0.004), (0.02, 0.012), (0.027, 0.007), (0.006, -0.008)]
        dec("EyeSocket", [(-x * sx, y) for (x, y) in so][::-int(sx)], (0.04 * sx, -0.105, 1.764), (0.3 * sx, -1, 0.0), face,
            mat="visor", offset=0.001, outline=0, thick=0.004)
        dec("Eye", [(-x * sx, y) for (x, y) in ey][::-int(sx)], (0.04 * sx, -0.105, 1.764), (0.3 * sx, -1, 0.0), face,
            mat="glow", offset=0.004, outline=0, thick=0.004, cuts=1)
        box("MouthSlit", (0.02, 0.008, 0.008), (0.024 * sx, -0.096, 1.692), mat="joint", bevel=0.0, r=rot(0, 20 * sx, -12 * sx))
        box("CheekLine", (0.006, 0.03, 0.05), (0.064 * sx, -0.082, 1.715), mat="joint", bevel=0.0, r=rot(0, -22 * sx, 28 * sx))
        # the ears: red rings on a dark seat
        tube("EarSeat", (0.07 * sx, 0.03, 1.757), (0.094 * sx, 0.03, 1.757), 0.054, 0.05, mat="joint", seg=16)
        tube("Ear", (0.086 * sx, 0.03, 1.757), (0.106 * sx, 0.03, 1.757), 0.041, mat="red", seg=16)
        tube("EarCap", (0.10 * sx, 0.03, 1.757), (0.114 * sx, 0.03, 1.757), 0.025, mat="joint", seg=14)
        tube("EarDot", (0.11 * sx, 0.03, 1.757), (0.12 * sx, 0.03, 1.757), 0.011, mat="glow", seg=8, outline=0)
    box("Nose", (0.022, 0.02, 0.12), (0, -0.098, 1.73), bevel=0.006, taper=((0.7, 1.0), (1.0, 1.0)), r=rot(-3))
    box("Chin", (0.026, 0.012, 0.03), (0, -0.086, 1.66), mat="joint", bevel=0.004)
    box("Brow", (0.15, 0.022, 0.016), (0, -0.092, 1.800), bevel=0.006, taper=(0.86, 1.0), r=rot(12))
    # the triangle on the forehead
    dec("BrowTri", _scale(TRI, 0.027, 0.025), (0, -0.072, 1.852), (0, -1, 0.5), dome, mat="red", up=(0, 0.5, 1))
    dec("BrowTriIn", _scale(TRI, 0.013, 0.012), (0, -0.072, 1.856), (0, -1, 0.5), dome, mat="armor", up=(0, 0.5, 1), offset=0.009, outline=0,
        cuts=1)


def arms(sx, sf):
    """An arm: its pauldron, the upper arm, the forearm, the hand."""
    pauldron(sx, sf)
    upper_arm(sx, sf)
    forearm(sx, sf)
    hand(sx, sf)


def pauldron(sx, sf):
    S = kit.SHOULDER
    x = S.x * sx
    # ---- the pauldron: a broad shell, flaring down and out, a rim under it - its inner side clear of the chest's
    # top and side plates (kit.fit_pauldron keeps it clear as the arm moves)
    bone("pauldron" + sf)
    pd = loft("Pauldron", (x + 0.037 * sx, 0, S.z + 0.088), (x + 0.089 * sx, 0, S.z - 0.115),
              [(0, 0.036, 0.066, 4.0), (0.16, 0.070, 0.098, 4.6), (0.6, 0.078, 0.106, 4.6), (0.9, 0.068, 0.096, 4.2), (1, 0.054, 0.082, 3.8)],
              cap=0.45, seg=24)
    loft("PauldronRim", (x + 0.077 * sx, 0, S.z - 0.072), (x + 0.089 * sx, 0, S.z - 0.122),
         [(0, 0.079, 0.107, 4.0), (1, 0.072, 0.101, 3.8)], mat="armor2", seg=24)
    if MARK == "tri":
        dec("PauldronRed", _scale(TRI, 0.05, 0.048), (x + 0.15 * sx, 0.0, S.z - 0.036), (sx, -0.08, 0.1), pd)
        dec("PauldronIn", _scale(TRI, 0.023, 0.022), (x + 0.15 * sx, 0.0, S.z - 0.032), (sx, -0.08, 0.1), pd, mat="red2", offset=0.009, outline=0,
            cuts=1)
        dec("PauldronTop", [(-0.088, 0.04), (0.088, 0.04), (0.078, -0.032), (-0.078, -0.032)],
            (x + 0.12 * sx, -0.005, S.z + 0.058), (sx, -0.1, 0.9), pd, up=(-sx, 0, 1.1), offset=0.003)
    else:
        PAULDRON_MARK[0](pd, x, sx, S)


def upper_arm(sx, sf):
    S = kit.SHOULDER
    x = S.x * sx
    ez = S.z - kit.UPPER
    bone("upper" + sf)
    ball("Shoulder", (x, 0, S.z), 0.066, "joint")
    loft("UpperCore", (x, 0, S.z - 0.03), (x, 0, ez + 0.02), [(0, 0.046, 0.05), (1, 0.038, 0.042)], mat="joint", seg=14)
    up = loft("UpperArmor", (x + 0.016 * sx, 0, S.z - 0.115), (x + 0.01 * sx, 0, ez + 0.07),
              [(0, 0.046, 0.052, 3), (0.4, 0.055, 0.062, 3.2), (1, 0.042, 0.047, 3)], cap=0.5)
    dec("UpperRed", [(-0.018, 0.04), (0.018, 0.04), (0.012, -0.04), (-0.012, -0.04)],
        (x + 0.07 * sx, 0.0, S.z - 0.2), (sx, -0.15, 0), up, cuts=1)


def forearm(sx, sf):
    """A guard swelling below the elbow."""
    S = kit.SHOULDER
    x = S.x * sx
    ez = S.z - kit.UPPER
    wz = ez - kit.FORE
    bone("fore" + sf)
    ball("Elbow", (x, 0.0, ez), 0.05, "joint")
    tube("ElbowBolt", (x - 0.054, 0, ez), (x + 0.054, 0, ez), 0.022, mat="grey")
    fa = loft("Gauntlet", (x, -0.004, ez - 0.05), (x, -0.004, wz + 0.022),
              [(0, 0.044, 0.049, 3), (0.22, 0.062, 0.068, 3.2, -0.008 * sx), (0.55, 0.060, 0.064, 3.2, -0.006 * sx), (0.85, 0.049, 0.053, 3),
               (1, 0.045, 0.049, 3)], cap=0.5)
    loft("ForeCore", (x, 0, ez - 0.02), (x, 0, wz), [(0, 0.04, 0.044), (1, 0.034, 0.038)], mat="joint", seg=14)
    tube("Cuff", (x, -0.004, wz + 0.045), (x, -0.004, wz + 0.016), 0.05, 0.047, mat="armor2", seg=14)
    dec("ForeStrip", [(-0.005, 0.05), (0.005, 0.05), (0.005, -0.05), (-0.005, -0.05)],
        (x + 0.02 * sx, -0.06, ez - 0.14), (0.3 * sx, -1, 0), fa, mat="glow", outline=0.002, cuts=1)
    dec("ForeRed", [(0, 0.075), (0.024, 0.045), (0.018, -0.05), (0, -0.07), (-0.018, -0.05), (-0.024, 0.045)],
        (x + 0.07 * sx, -0.004, ez - 0.135), (sx, -0.2, 0), fa)
    dec("ForeDark", [(-0.022, 0.07), (0.022, 0.07), (0.016, -0.05), (-0.016, -0.05)],
        (x - 0.07 * sx, -0.004, ez - 0.15), (-sx, -0.2, 0), fa, mat="joint", outline=0, cuts=1)


def hand(sx, sf):
    S = kit.SHOULDER
    x = S.x * sx
    wz = S.z - kit.UPPER - kit.FORE
    bone("hand" + sf)
    tube("Wrist", (x, 0, wz + 0.02), (x, 0, wz - 0.012), 0.038, mat="joint")
    box("Palm", (0.04, 0.085, 0.064), (x, -0.004, wz - 0.03), mat="joint", bevel=0.01)
    box("HandBack", (0.018, 0.078, 0.058), (x + 0.024 * sx, -0.004, wz - 0.028), bevel=0.006)
    box("Thumb", (0.03, 0.028, 0.05), (x - 0.005 * sx, -0.052, wz - 0.04), mat="grey", bevel=0.008, r=rot(20))
    bone("fingers" + sf)
    for k in range(4):
        box("Finger", (0.032, 0.0185, 0.056 - 0.006 * abs(k - 1.2)), (x, -0.036 + k * 0.0212, wz - 0.084), mat="grey", bevel=0.005)
    box("Knuckles", (0.02, 0.08, 0.022), (x + 0.02 * sx, -0.004, wz - 0.066), bevel=0.006)


def rifle():
    """On the gun bone: its head = the grip, its Y = the muzzle (world -Y at rest), Z = top, X its side (world -X
    at rest). A long cream-and-orange rifle of many pieces, each on a bone of its own so it can fold up into a
    compact block for the hip's compartment (GUN_FOLD): the muzzle brake twists free, the fore-end's side panels
    swing out, the barrel telescopes into the fore-end and the fore-end slides back over the receiver, the panels
    lock again; the scope's front telescopes in, the scope lifts off its rail, swings down along the left side and
    seats; the magazine slides up into its well; the stock's butt pad telescopes in, the stock swings forward along
    the right side and the rear receiver slides in; last the grip folds flat under it."""
    g = Vector((0, -0.4, 1.2))

    def L(x, y, z):          # (the gun bone's axes at rest: x its side, y the muzzle, z its top)
        return (g.x - x, g.y - y, g.z + z)

    def B(name, size, c, mat="gun", **k):
        k.setdefault("bevel", 0.006)
        box(name, size, L(*c), mat=mat, **k)

    def T(name, a, b_, r1, r2=None, mat="gun", seg=12, **k):
        tube(name, L(*a), L(*b_), r1, r2, mat=mat, seg=seg, **k)

    # ---- the receiver (the gun bone): the action, the lower and its well, the rail, the fore-grip
    bone("gun")
    B("Receiver", (0.066, 0.29, 0.07), (0, 0.115, 0.088), mat="armor", bevel=0.012)
    B("ReceiverStripe", (0.07, 0.20, 0.02), (0, 0.12, 0.068), mat="gun_o", bevel=0.004, outline=0.003)
    for k, y in enumerate((0.0, 0.235)):
        B("ReceiverGroove", (0.068, 0.006, 0.05), (0, y, 0.09), mat="gun", bevel=0.0)   # (the panel seams)
    B("Port", (0.07, 0.07, 0.022), (0, 0.06, 0.105), mat="gun", bevel=0.004)
    B("PortCover", (0.004, 0.06, 0.016), (0.036, 0.06, 0.105), mat="grey", bevel=0.0)
    B("ChargingHandle", (0.022, 0.026, 0.014), (-0.044, 0.02, 0.112), mat="grey", bevel=0.003)
    B("Rail", (0.03, 0.22, 0.014), (0, 0.15, 0.129), mat="gun", bevel=0.003)
    for k in range(7):
        B("RailTooth", (0.034, 0.012, 0.006), (0, 0.055 + k * 0.032, 0.138), mat="gun", bevel=0.0)
    B("ReceiverLight", (0.004, 0.034, 0.008), (0.034, 0.175, 0.078), mat="glow", bevel=0.0, outline=0)
    B("ReceiverLight", (0.004, 0.034, 0.008), (-0.034, 0.175, 0.078), mat="glow", bevel=0.0, outline=0)
    for (x, y, z) in ((0.034, 0.02, 0.07), (0.034, 0.215, 0.105), (-0.034, 0.02, 0.07), (-0.034, 0.215, 0.105)):
        T("Screw", (x * 0.97, y, z), (x * 1.1, y, z), 0.005, mat="grey", seg=6, outline=0)
    B("Lower", (0.056, 0.24, 0.05), (0, 0.09, 0.04), mat="gun", bevel=0.008)
    B("LowerPlate", (0.06, 0.13, 0.03), (0, 0.075, 0.035), mat="armor2", bevel=0.004)
    B("MagWell", (0.062, 0.088, 0.018), (0, 0.145, 0.022), mat="grey", bevel=0.004)
    for z in (0.025, 0.095):
        T("StockHinge", (-0.036, -0.03, z - 0.014), (-0.036, -0.03, z + 0.014), 0.008, mat="grey", seg=8)   # (where the rear's hinge locks)
    # ---- the fore-grip: slides up into the lower
    bone("gun.foregrip")
    B("ForeGrip", (0.04, 0.11, 0.05), (0, 0.24, 0.012), mat="gun", bevel=0.008)
    for k in range(3):
        B("ForeGripRidge", (0.042, 0.012, 0.008), (0, 0.205 + k * 0.035, -0.012), mat="joint", bevel=0.0)
    # ---- the grip and its guard: they fold flat under the lower, last
    bone("gun.grip")
    B("Grip", (0.034, 0.045, 0.10), (0, -0.012, -0.02), r=rot(-14), bevel=0.008)
    B("GripPanel", (0.038, 0.032, 0.07), (0, -0.016, -0.024), mat="joint", r=rot(-14), bevel=0.004)
    B("GripCap", (0.036, 0.048, 0.012), (0, -0.026, -0.072), mat="gun_o", r=rot(-14), bevel=0.003)
    B("Guard", (0.016, 0.07, 0.01), (0, 0.04, -0.024), bevel=0.0)
    B("GuardPost", (0.014, 0.01, 0.034), (0, 0.072, -0.008), bevel=0.0)
    B("Trigger", (0.008, 0.012, 0.03), (0, 0.022, -0.004), mat="grey", r=rot(12), bevel=0.0)
    # ---- the magazine: slides up into its well
    bone("gun.mag")
    B("Mag", (0.04, 0.075, 0.12), (0, 0.145, -0.03), bevel=0.008)
    B("MagWindow", (0.042, 0.01, 0.06), (0, 0.13, -0.03), mat="glow_y", bevel=0.0, outline=0)
    B("MagBase", (0.046, 0.08, 0.02), (0, 0.145, -0.094), mat="gun_o", bevel=0.004)
    # ---- the rear receiver: a sleeve over the action's back, the stock's hinge on it - telescopes forward
    bone("gun.rear")
    B("RearReceiver", (0.072, 0.13, 0.076), (0, -0.065, 0.088), mat="armor", bevel=0.01)
    B("RearStripe", (0.076, 0.09, 0.016), (0, -0.07, 0.07), mat="gun_o", bevel=0.003)
    B("RearCap", (0.06, 0.012, 0.06), (0, -0.132, 0.088), mat="gun", bevel=0.004)
    for z in (0.06,):
        T("RearHinge", (-0.038, -0.115, z - 0.022), (-0.038, -0.115, z + 0.022), 0.009, mat="grey", seg=8)
    # ---- the stock (on the rear): a skeleton frame, a cheek rest; swings forward along the right side
    bone("gun.stock")
    T("StockStrut", (0, -0.125, 0.098), (0, -0.315, 0.09), 0.011, seg=10)
    T("StockStrut", (0, -0.125, 0.028), (0, -0.315, 0.012), 0.011, seg=10)
    B("Stock", (0.036, 0.075, 0.08), (0, -0.155, 0.06), taper=(1.0, 0.85), bevel=0.01)
    B("StockWeb", (0.026, 0.16, 0.05), (0, -0.24, 0.052), mat="joint", bevel=0.004)
    B("Cheek", (0.05, 0.13, 0.026), (0, -0.215, 0.108), mat="armor", bevel=0.008)
    B("CheekRed", (0.052, 0.05, 0.008), (0, -0.2, 0.12), mat="red", bevel=0.0, outline=0.003)
    bone("gun.stockpad")
    T("PadRod", (0.0, -0.33, 0.09), (0.0, -0.255, 0.09), 0.006, mat="grey", seg=8)
    T("PadRod", (0.0, -0.33, 0.012), (0.0, -0.255, 0.012), 0.006, mat="grey", seg=8)
    B("StockPad", (0.052, 0.035, 0.12), (0, -0.335, 0.05), mat="armor", bevel=0.008)
    B("StockButt", (0.054, 0.012, 0.122), (0, -0.357, 0.05), mat="joint", bevel=0.004)
    # ---- the fore-end: a sleeve, larger than the receiver, slides back over it
    bone("gun.fore")
    B("Fore", (0.078, 0.27, 0.095), (0, 0.385, 0.08), mat="armor", bevel=0.012, taper=((1.0, 1.0), (0.86, 1.0)))
    B("ForeStripe", (0.082, 0.20, 0.018), (0, 0.385, 0.052), mat="gun_o", bevel=0.004, outline=0.003)
    for k in range(4):
        B("Vent", (0.082, 0.022, 0.01), (0, 0.30 + k * 0.05, 0.102), bevel=0.0)
    for k in range(5):
        B("HeatFin", (0.05, 0.008, 0.008), (0, 0.29 + k * 0.045, 0.128), mat="grey", bevel=0.0)
    B("ForeCap", (0.07, 0.016, 0.082), (0, 0.515, 0.08), mat="grey", bevel=0.004)
    for sx, sf in ((1.0, ".R"), (-1.0, ".L")):   # (its side panels: swing out to free it, shut again once it's in)
        bone("gun.panel" + sf)
        B("ForePanel", (0.008, 0.18, 0.05), (0.044 * sx, 0.39, 0.062), mat="armor2", bevel=0.003)
        B("ForePanelGlow", (0.003, 0.11, 0.006), (0.049 * sx, 0.39, 0.068), mat="glow", bevel=0.0, outline=0)
        B("ForePanelHinge", (0.01, 0.16, 0.008), (0.042 * sx, 0.39, 0.036), mat="grey", bevel=0.0)
    # ---- the barrel (in the fore-end): telescopes back into it
    bone("gun.barrel")
    T("Barrel", (0, 0.50, 0.08), (0, 0.72, 0.08), 0.022)
    T("Shroud", (0, 0.52, 0.08), (0, 0.60, 0.08), 0.030, 0.026, mat="grey")
    for k in range(3):
        T("CoolRing", (0, 0.618 + k * 0.026, 0.08), (0, 0.628 + k * 0.026, 0.08), 0.027, mat="grey", seg=12)
    T("Barrel2", (0, 0.50, 0.051), (0, 0.64, 0.051), 0.011, seg=10)
    # ---- the muzzle brake (on the barrel): a quarter turn locks it, its ports either side
    bone("gun.muzzle")
    B("MuzzleBrake", (0.06, 0.07, 0.05), (0, 0.745, 0.08), bevel=0.006)
    for y in (0.733, 0.757):
        B("MuzzlePort", (0.062, 0.011, 0.026), (0, y, 0.08), mat="joint", bevel=0.0)
    B("MuzzleBand", (0.064, 0.012, 0.054), (0, 0.712, 0.08), mat="gun_o", bevel=0.003)
    T("MuzzleGlow", (0, 0.779, 0.08), (0, 0.786, 0.08), 0.014, mat="glow", seg=10, outline=0)
    # ---- the scope: its body on two mounts (on the rail), its front telescoping over it
    bone("gun.scope")
    T("Scope", (0, 0.0, 0.172), (0, 0.22, 0.172), 0.029, seg=14)
    T("ScopeBack", (0, -0.035, 0.172), (0, 0.005, 0.172), 0.034, seg=14)
    T("ScopeEye", (0, -0.045, 0.172), (0, -0.033, 0.172), 0.031, mat="joint", seg=14)
    T("ScopeRing", (0, 0.07, 0.172), (0, 0.10, 0.172), 0.034, mat="gun_o", seg=14, outline=0.004)
    T("ScopeTurret", (0, 0.085, 0.196), (0, 0.085, 0.207), 0.012, mat="grey", seg=10)
    T("ScopeKnob", (-0.028, 0.085, 0.172), (-0.04, 0.085, 0.172), 0.011, mat="grey", seg=10)
    for y in (0.04, 0.18):
        B("ScopeMount", (0.03, 0.05, 0.03), (0, y, 0.142), bevel=0.006)
    bone("gun.lens")
    T("ScopeFront", (0, 0.22, 0.172), (0, 0.30, 0.172), 0.038, mat="armor", seg=14)
    T("ScopeHood", (0, 0.30, 0.172), (0, 0.315, 0.172), 0.039, 0.036, seg=14)
    T("ScopeLens", (0, 0.296, 0.172), (0, 0.306, 0.172), 0.029, mat="glow", seg=12, outline=0)


# The rifle's folding pieces (kit.GUN_FOLD): the gun bone's axes - x its side (+x its right, folded: forward on the
# hip), y the muzzle, z its top. "moves" (fold 0 -> 1, each in its own share of it): the muzzle brake, the panels and
# the barrel first, the stock, the rear and the grip last; unfolding (drawn) the other way round - the grip
# first, then the rear and the stock out, the scope up, the fore-end and the barrel out, the brake turned
# home last of all, the rifle snapped into shape in the hands.
_X, _Y, _Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
GUN_FOLD = {
    "gun.grip": dict(pivot=(0.0, 0.005, 0.042), moves=[dict(span=(0.92, 1.0), axis=_X, angle=90.0)]),
    "gun.foregrip": dict(pivot=(0.0, 0.24, 0.037), moves=[dict(span=(0.56, 0.64), slide=(0.0, 0.0, 0.02))]),
    "gun.mag": dict(pivot=(0.0, 0.145, 0.03), moves=[dict(span=(0.60, 0.70), slide=(0.0, 0.0, 0.094))]),
    "gun.rear": dict(pivot=(0.0, -0.065, 0.088), moves=[dict(span=(0.84, 0.92), slide=(0.0, 0.085, 0.0))]),
    "gun.stock": dict(parent="gun.rear", pivot=(0.038, -0.115, 0.06), moves=[dict(span=(0.70, 0.86), axis=_Z, angle=180.0)]),
    "gun.stockpad": dict(parent="gun.stock", pivot=(0.0, -0.335, 0.05), moves=[dict(span=(0.62, 0.70), slide=(0.0, 0.06, 0.0))]),
    "gun.fore": dict(pivot=(0.0, 0.25, 0.08), moves=[dict(span=(0.24, 0.42), slide=(0.0, -0.24, 0.0))]),
    "gun.panel.R": dict(parent="gun.fore", pivot=(0.044, 0.39, 0.036), moves=[
        dict(span=(0.04, 0.14), axis=_Y, angle=70.0), dict(span=(0.40, 0.48), axis=_Y, angle=-70.0)]),
    "gun.panel.L": dict(parent="gun.fore", pivot=(-0.044, 0.39, 0.036), moves=[
        dict(span=(0.04, 0.14), axis=_Y, angle=-70.0), dict(span=(0.40, 0.48), axis=_Y, angle=70.0)]),
    "gun.barrel": dict(parent="gun.fore", pivot=(0.0, 0.52, 0.08), moves=[dict(span=(0.10, 0.28), slide=(0.0, -0.255, 0.0))]),
    "gun.muzzle": dict(parent="gun.barrel", pivot=(0.0, 0.72, 0.08), moves=[dict(span=(0.0, 0.08), axis=_Y, angle=90.0)]),
    # (the scope: up off its rail, a quarter turn down to its left side about a hinge inside the receiver, seated)
    "gun.scope": dict(pivot=(-0.002, 0.0, 0.086), moves=[
        dict(span=(0.48, 0.54), slide=(0.0, 0.0, 0.02)), dict(span=(0.52, 0.66), axis=_Y, angle=-90.0),
        dict(span=(0.62, 0.70), slide=(0.0, 0.0, -0.02))]),
    "gun.lens": dict(parent="gun.scope", pivot=(0.0, 0.22, 0.172), moves=[dict(span=(0.44, 0.52), slide=(0.0, -0.075, 0.0))]),
}


# The compartment on the right hip the folded rifle rides in (kit.POD): its box on "holster.R" - its axes those
# of the rifle put away in it (x forward, y down the thigh, z in, toward the thigh; its head the grip) - and its
# armoured lid on "holster.R.lid", hinged along the box's front outer edge: unlatched (out a little), then swung
# out and forward, open ("lid" 1); shut the other way. (out, forward, down) from the right hip, the thigh's axes.
POD_IN = dict(x=(-0.132, 0.106), y=(-0.06, 0.31), z=(-0.016, 0.142))   # (inside the box, the rifle's axes)
POD_WALL = 0.012


def _pod_bones():
    import moves
    grip, way, top = moves.HOLSTER
    fx = Vector(top).cross(Vector(way))     # (the box's x: forward - (out, forward, down) is a mirrored order)
    hinge = Vector(grip) + fx * (POD_IN["x"][1] + POD_WALL) + Vector(top) * (POD_IN["z"][0] - 0.006)
    return {
        "holster.R": dict(parent="thigh.R", at=grip, y=way, z=top),
        "holster.R.lid": dict(parent="holster.R", at=tuple(hinge), y=way, z=top, moves=[
            dict(span=(0.0, 0.3), slide=(0.0, 0.0, -0.006)), dict(span=(0.2, 1.0), axis=(0, 1, 0), angle=-115.0)]),
    }


POD = _pod_bones()


def holster():
    """The hip's compartment (parts of their own, "Holster...": the legs may be overridden): a box down the
    outside of the right thigh - its back plate on the thigh, its walls dark inside, cream outside, clamps the
    folded rifle locks into, bands round the thigh - and its armoured lid, hinged at the front: cream armour, the
    automaton's red mark, a light, a latch. Laid round the folded rifle where it rides (moves.HOLSTER)."""
    G = kit.REST["holster.R"]
    R = G.to_3x3()
    xi, yi, zi = POD_IN["x"], POD_IN["y"], POD_IN["z"]
    w = POD_WALL

    def hb(name, lo, hi, mat="joint", bevel=0.004):
        c = Vector(((lo[0] + hi[0]) * 0.5, (lo[1] + hi[1]) * 0.5, (lo[2] + hi[2]) * 0.5))
        box(name, (hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]), G @ c, mat=mat, r=R, bevel=bevel)

    bone("holster.R")
    hb("HolsterPlate", (xi[0] - w, yi[0] - w, zi[1]), (xi[1] + w, yi[1] + w, zi[1] + w), mat="joint")
    hb("HolsterWall", (xi[1], yi[0], zi[0]), (xi[1] + w, yi[1], zi[1]), mat="armor2")          # (front)
    hb("HolsterWall", (xi[0] - w, yi[0], zi[0]), (xi[0], yi[1], zi[1]), mat="armor2")          # (back)
    hb("HolsterWall", (xi[0] - w, yi[0] - w, zi[0]), (xi[1] + w, yi[0], zi[1]), mat="armor2")  # (top)
    hb("HolsterWall", (xi[0] - w, yi[1], zi[0]), (xi[1] + w, yi[1] + w, zi[1]), mat="armor2")  # (bottom)
    for (x0, x1) in ((xi[1] + w - 0.004, xi[1] + w + 0.006), (xi[0] - w - 0.006, xi[0] - w + 0.004)):   # (armour down its sides)
        hb("HolsterSide", (x0, yi[0] + 0.02, zi[0] + 0.012), (x1, yi[1] - 0.03, zi[1] - 0.01), mat="grey", bevel=0.004)
    d = 0.003   # (the inside: grey linings, clamps the folded rifle locks into)
    hb("HolsterLining", (xi[0], yi[0], zi[1] - d), (xi[1], yi[1], zi[1]), mat="grey", bevel=0.0)
    for y0 in (0.03, 0.2):
        hb("HolsterClamp", (xi[0] + d, y0, zi[1] - 0.012), (xi[0] + 0.01, y0 + 0.04, zi[1] - d), mat="grey", bevel=0.0)
        hb("HolsterClamp", (xi[1] - 0.01, y0, zi[1] - 0.012), (xi[1] - d, y0 + 0.04, zi[1] - d), mat="grey", bevel=0.0)
    hb("HolsterRim", (xi[0] - w - 0.002, yi[1] + w - 0.004, zi[0] - 0.002), (xi[1] + w + 0.002, yi[1] + w + 0.004, zi[0] + 0.03), mat="grey", bevel=0.002)
    hb("HolsterRim", (xi[0] - w - 0.002, yi[0] - w - 0.004, zi[0] - 0.002), (xi[1] + w + 0.002, yi[0] - w + 0.004, zi[0] + 0.03), mat="grey", bevel=0.002)
    hb("HolsterLatch", (xi[0] - w - 0.008, 0.10, zi[0] + 0.004), (xi[0] - w, 0.15, zi[0] + 0.03), mat="red", bevel=0.002)
    hb("HolsterLight", (xi[0] - w - 0.009, 0.17, zi[0] + 0.012), (xi[0] - w - 0.005, 0.26, zi[0] + 0.018), mat="glow", bevel=0.0)
    hz = zi[0] - 0.006
    hx = xi[1] + w
    for (y0, y1) in ((yi[0] - w, yi[0] + 0.06), (0.10, 0.15), (yi[1] - 0.06, yi[1] + w)):   # (the box's hinge knuckles)
        tube("HolsterHinge", G @ Vector((hx, y0, hz)), G @ Vector((hx, y1, hz)), 0.007, mat="grey", seg=8)
    hx2 = -kit.HIP_X   # (two bands round the thigh, the box's brackets on them)
    for (z, a, b) in ((kit.HIP_Z - 0.20, 0.092, 0.101), (kit.HIP_Z - 0.36, 0.080, 0.090)):
        kit.loft("HolsterBand", (hx2 - 0.014, -0.006, z + 0.016), (hx2 - 0.012, -0.006, z - 0.016),
                 [(0, a, b, 3.8), (1, a - 0.002, b - 0.002, 3.8)], mat="joint", seg=20)
    for y0 in (0.0, 0.16):
        hb("HolsterBracket", (-0.04, y0, zi[1] + w), (0.03, y0 + 0.032, zi[1] + w + 0.03), mat="grey", bevel=0.003)
    # ---- the lid: its own bone, hinged at the front outer edge - an armour plate, chamfered, narrowing down
    bone("holster.R.lid")
    zl = zi[0] - 0.014
    c = Vector(((xi[0] + xi[1]) * 0.5, (yi[0] + yi[1]) * 0.5, (zl + zi[0]) * 0.5))
    box("HolsterLid", (xi[1] - xi[0] + 2 * w, yi[1] - yi[0] + 2 * w, zi[0] - zl), G @ c, mat="armor", r=R,
        taper=((0.9, 0.94), (1.0, 1.0)), bevel=0.008)
    hb("HolsterLidBand", (xi[0] + 0.012, 0.215, zl - 0.004), (xi[1] - 0.012, 0.245, zl + 0.004), mat="red", bevel=0.003)
    for k in range(3):
        hb("HolsterLidVent", (-0.05, 0.262 + k * 0.012, zl - 0.002), (0.03, 0.268 + k * 0.012, zl + 0.002), mat="joint", bevel=0.0)
    hb("HolsterLidCatch", (xi[0] - w - 0.004, 0.105, zl + 0.002), (xi[0] - w + 0.014, 0.145, zi[0]), mat="grey", bevel=0.002)
    hb("HolsterLidGlow", (-0.07, yi[0] + 0.006, zl - 0.002), (0.05, yi[0] + 0.013, zl + 0.003), mat="glow", bevel=0.0)
    mk = [(-0.026, 0.02), (0.026, 0.02), (0.0, -0.032)]    # (the automaton's red triangle, a flat plate on the lid)
    plate("HolsterLidMark", mk, G @ Vector((-0.012, 0.07, zl + 0.001)), R @ Vector((0, 0, -1)), up=R @ Vector((0, -1, 0)),
          thick=0.004, mat="red", outline=0.0)
    for (y0, y1) in ((yi[0] + 0.06, 0.10), (0.15, yi[1] - 0.06)):     # (the lid's knuckles, between the box's)
        tube("HolsterLidHinge", G @ Vector((hx, y0, hz)), G @ Vector((hx, y1, hz)), 0.007, mat="grey", seg=8)


# ---------------------------------------------------------------- the detail layer
# What makes the automaton read as a machine built of parts, laid over the frame above (kit.layer("Detail"): parts
# of their own - "HeadDetail", "TorsoDetail", "ArmDetail.L/.R", "LegDetail.L/.R" - so the frame's parts keep their
# names and shapes, and a part of yours that replaces one still wears this): a second layer of armour plates with
# bevelled edges and gaps between them (kit.shell: hugging the lofts), ribbed rubber gaiters at the joints, bolts,
# grilles, actuators, hoses, the jet nozzles of the boots and the back. The automaton's alone: the other skins on
# this frame don't call it.

def _ring(name, lf, t, grow=0.006, half=0.009, mat="joint", seg=20):
    """A rib round the loft `lf` at t: a band swelling `grow` out of it."""
    p1, p2 = lf[0], lf[1]
    c = p1 + (p2 - p1) * t
    a = (kit.surf(lf, t, kit.way(90))[0] - c).length
    b = (kit.surf(lf, t, kit.way(0))[0] - c).length
    ax = (p2 - p1).normalized()
    loft(name, c - ax * half, c + ax * half, [(0, a - 0.002, b - 0.002, 3), (0.5, a + grow, b + grow, 3), (1, a - 0.002, b - 0.002, 3)],
         mat=mat, seg=seg, outline=0.0)


def _nozzle(name, a, b, r):
    """A jet's nozzle from a (in the part) to b (its mouth): a flared alloy bell, dark inside, a lit throat."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    tube(name, a, b, r * 0.78, r, mat="grey", seg=12, outline=0.0)
    tube(name + "Lip", b - d * 0.006, b + d * 0.002, r * 1.08, r * 1.08, mat="gun", seg=12, outline=0.0)
    tube(name + "In", b - d * 0.012, b + d * 0.003, r * 0.8, mat="joint", seg=10, outline=0.0)
    tube(name + "Glow", b - d * 0.004, b + d * 0.004, r * 0.42, mat="glow", seg=8, outline=0.0)


def _disc_bolts(name, c, axis, r, n, size=0.005, start=0.0):
    """n bolts in a circle of radius r round c, on a face looking along `axis`."""
    ax = Vector(axis).normalized()
    u = ax.orthogonal().normalized()
    v = ax.cross(u)
    for k in range(n):
        a = start + math.tau * k / n
        kit.bolt(name, Vector(c) + (u * math.cos(a) + v * math.sin(a)) * r, ax, size, 0.004)


def leg_detail(sx, sf):
    hx = kit.HIP_X * sx
    # ---- thigh: plates behind and inside, a gaiter over the knee, the hip's bolts
    bone("thigh" + sf)
    th = kit.lofted("ThighArmor", sx)
    kit.shell("ThighRearPlate", th, 0.10, 0.45, 125, 235, sx, nu=7, nv=4, cut=0.16)
    kit.shell("ThighRearPlate", th, 0.59, 0.82, 130, 230, sx, nu=7, nv=3, cut=0.2, mat="armor2")
    kit.shell("ThighInnerPlate", th, 0.2, 0.76, -62, -122, sx, nu=5, nv=5, cut=0.14)
    kit.bolts("ThighBolt", th, [(0.15, 140), (0.15, 220), (0.4, 140), (0.4, 220), (0.27, -92), (0.69, -92)], sx, lift=0.008)
    for dz in (0.096, -0.082):
        kit.bolt("ThighPlateBolt", Vector((hx + 0.022 * sx, -0.092, 0.80 + dz)) + Vector((0.12 * sx, -1, 0.05)).normalized() * 0.01,
                 (0.12 * sx, -1, 0.05), 0.005)
    kit.bellows("KneeGaiter", (hx, 0.0, KNEE_Z + 0.062), (hx, 0.0, KNEE_Z + 0.028), 0.05, 0.054, ribs=2, depth=0.006)
    _disc_bolts("HipBolt", (hx + 0.112 * sx, 0.0, kit.HIP_Z - 0.035), (sx, 0, 0), 0.037, 6)
    # ---- shin: the greave's second layer round the sides and the calf, struts down to the ankle, the knee's bolts
    bone("shin" + sf)
    gr = kit.lofted("Greave", sx)
    kit.shell("GreaveOuterPlate", gr, 0.07, 0.60, 96, 150, sx, nu=5, nv=5, cut=0.14)
    kit.shell("GreaveInnerPlate", gr, 0.07, 0.60, -42, -94, sx, nu=5, nv=5, cut=0.14)
    kit.shell("GreaveCalfPlate", gr, 0.07, 0.60, -104, -152, sx, nu=5, nv=5, cut=0.14)
    kit.shell("GreaveBand", gr, 0.77, 0.87, 100, 260, sx, nu=10, nv=3, mat="armor2", thick=0.005)
    kit.bolts("GreaveBolt", gr, [(0.13, 123), (0.54, 123), (0.13, -68), (0.54, -68), (0.13, -128), (0.54, -128)], sx, lift=0.008)
    for c in (112, -116):
        a, n = kit.surf(gr, 0.63, kit.way(c, sx))
        b, n2 = kit.surf(gr, 0.9, kit.way(c, sx))
        kit.piston("AnkleStrut", a + n * 0.016, b + n2 * 0.02, 0.009, across=kit.way(c + 90, sx))
    _disc_bolts("KneeBolts", (hx + 0.064 * sx, 0, KNEE_Z), (sx, 0, 0), 0.017, 5, 0.004)
    _disc_bolts("KneeBolts", (hx - 0.064 * sx, 0, KNEE_Z), (-sx, 0, 0), 0.017, 5, 0.004)
    plate("KneePlate", [(-0.03, 0.03), (0.03, 0.03), (0.022, -0.016), (-0.022, -0.016)], (hx, -0.088, KNEE_Z + 0.034), (0, -1, 0.14),
          thick=0.012, mat="armor2", outline=0.0, bevel=0.003)
    for dz in (0.088, -0.094):
        kit.bolt("ShinBolt", (hx, -0.092, 0.345 + dz), (0, -1, 0.06), 0.005)
    cuff = kit.lofted("AnkleCuff", sx)
    kit.bolts("CuffBolt", cuff, [(0.5, c) for c in (40, 90, 140, -40, -90, -140)], sx, r=0.005)
    # ---- foot: the jet's nozzle in the heel, a grille inside the boot, a bumper round the toe
    bone("foot" + sf)
    _nozzle("HeelJet", (hx, 0.085, 0.078), (hx, 0.128, 0.058), 0.026)
    kit.vent("BootVent", (hx - 0.053 * sx, -0.06, 0.082), (-sx, 0, 0.1), (0, 0, 1), 0.07, 0.032, slats=3)
    box("ToeBumper", (0.094, 0.014, 0.024), (hx, -0.232, 0.05), mat="grey", bevel=0.004, outline=0.0)
    box("HeelGuard", (0.112, 0.02, 0.03), (hx, 0.088, 0.128), mat="armor2", bevel=0.005, outline=0.0, r=rot(-14))
    for dx in (-0.03, 0.03):
        kit.bolt("BootBolt", (hx + dx, -0.079, AZ + 0.066), (0, -1, 0.25), 0.005)


def body_detail():
    # ---- pelvis: the belt in segments
    bone("pelvis")
    belt = kit.lofted("Belt")
    for sx in (1.0, -1.0):
        kit.shell("BeltPlate", belt, 0.08, 0.92, 26, 60, sx, nu=4, nv=3, thick=0.005, bevel=0.002)
        kit.shell("BeltPlate", belt, 0.08, 0.92, 120, 154, sx, nu=4, nv=3, thick=0.005, bevel=0.002)
        kit.bolts("BeltBolt", belt, [(0.5, 34), (0.5, 52), (0.5, 128), (0.5, 146)], sx, r=0.0045, lift=0.007)
        kit.bolt("TassetBolt", (0.092 * sx, -0.113, 1.04), (0, -1, 0.14), 0.005)
    kit.shell("BeltBack", belt, 0.04, 0.96, 164, 196, 1.0, nu=4, nv=3, thick=0.008, bevel=0.003, mat="grey")
    box("BeltCell", (0.05, 0.016, 0.03), (0, 0.126, 1.077), mat="joint", bevel=0.003, outline=0.0)
    box("BeltCellLight", (0.03, 0.006, 0.006), (0, 0.135, 1.077), mat="glow", bevel=0.0, outline=0.0)
    # ---- spine: the waist's ribs, grilles in the flanks, hoses down the back
    bone("spine")
    waist = kit.lofted("Waist")
    for t in (0.14, 0.27, 0.40, 0.66, 0.79):
        _ring("WaistRib", waist, t, grow=0.005)
    for sx in (1.0, -1.0):
        kit.vent("FlankVent", (0.131 * sx, 0.0, 1.19), (sx, 0, 0), (0, 0, 1), 0.07, 0.06, slats=4)
        cable("AbHose", [(0.082 * sx, -0.066, 1.285), (0.1 * sx, -0.062, 1.2), (0.094 * sx, -0.072, 1.1)], 0.009, mat="grey", seg=6, steps=3)
        cable("SpineHose", [(0.1 * sx, 0.06, 1.292), (0.108 * sx, 0.07, 1.2), (0.1 * sx, 0.066, 1.09)], 0.011, mat="grey", seg=6, steps=3)
    # ---- chest: plates over the breast and the blades, the neck's ring, the back's jets and their hoses
    bone("chest")
    for sx in (1.0, -1.0):
        pec = kit.lofted("Pec", sx)
        kit.shell("PecPlate", pec, 0.07, 0.36, -34, 52, sx, nu=7, nv=4, cut=0.16)
        kit.bolts("PecBolt", pec, [(0.14, -22), (0.14, 40), (0.3, 40)], sx, r=0.005, lift=0.008)
        kit.shell("PecShoulder", pec, 0.86, 0.985, -30, 50, sx, nu=6, nv=3, mat="armor2", thick=0.005)
        bl = kit.lofted("Blade", sx)
        kit.shell("BladePlate", bl, 0.34, 0.9, 138, 204, sx, nu=6, nv=5, cut=0.15)
        kit.bolts("BladeBolt", bl, [(0.42, 148), (0.82, 148), (0.42, 194), (0.82, 194)], sx, r=0.005, lift=0.008)
        p, n = kit.surf(bl, 0.17, kit.way(176, sx))
        kit.vent("BladeVent", p + n * 0.001, n, (0, 0, 1), 0.075, 0.04, slats=3)
        _nozzle("BackJet", (0.07 * sx, 0.085, 1.332), (0.078 * sx, 0.128, 1.282), 0.027)
        cable("NeckHose", [(0.046 * sx, 0.118, 1.34), (0.045 * sx, 0.128, 1.45), (0.047 * sx, 0.112, 1.56), (0.05 * sx, 0.07, 1.6)], 0.009,
              mat="grey", seg=6, steps=3)
        for z in (1.375, 1.445):
            kit.bolt("SideBolt", (0.207 * sx, 0.05, z), (sx, 0, 0), 0.005)
            kit.bolt("SideBolt", (0.207 * sx, -0.05, z), (sx, 0, 0), 0.005)
    loft("CollarRing", (0, 0.01, 1.604), (0, 0.01, 1.622), [(0, 0.064, 0.07, 2.4), (1, 0.06, 0.066, 2.4)], mat="grey", seg=20, outline=0.0)
    _disc_bolts("ChestBolt", (0, -0.147, 1.40), (0, -1, 0), 0.0365, 8, 0.0035, start=0.39)


def head_detail():
    """Laid where any helmet on this head has the same shape: the dome's top, sides and back, the nape, the neck."""
    bone("head")
    dome = kit.lofted("Dome")
    for sx in (1.0, -1.0):
        kit.shell("TemplePlate", dome, 0.37, 0.7, 52, 128, sx, nu=6, nv=3, cut=0.18, thick=0.004, bevel=0.002)
        box("JawCan", (0.022, 0.034, 0.022), (0.043 * sx, -0.058, 1.668), mat="grey", bevel=0.005, outline=0.0, r=rot(24, 0, -14 * sx))
    kit.shell("OcciputPlate", dome, 0.08, 0.6, 152, 208, 1.0, nu=6, nv=4, cut=0.16, thick=0.004, bevel=0.002)
    # the crest: a low fin from above the brow, over the top, down the back
    pts = [kit.surf(dome, t, kit.way(c))[0] for (t, c) in ((0.8, 0), (0.93, 0))]
    pts.append(dome[1] + Vector((0, 0, 0.002)))
    pts += [kit.surf(dome, t, kit.way(180))[0] for t in (0.93, 0.8, 0.66)]
    cable("Crest", pts, 0.0065, 0.005, mat="armor2", seg=6, steps=3, flat=1.5)
    kit.bellows("NeckGaiter", (0, 0.011, 1.616), (0, 0.008, 1.652), 0.05, 0.05, ribs=2, depth=0.005)
    nape = kit.lofted("Nape")
    p, n = kit.surf(nape, 0.5, kit.way(180))
    kit.vent("NapeVent", p + n * 0.001, n, (0, 0, 1), 0.05, 0.032, slats=3)
    # the aerial on its right ear
    tube("Aerial", (-0.106, 0.036, 1.79), (-0.116, 0.07, 1.893), 0.0042, 0.003, mat="grey", seg=6, outline=0.0)
    tube("AerialBase", (-0.103, 0.033, 1.782), (-0.108, 0.04, 1.806), 0.008, 0.007, mat="gun", seg=8, outline=0.0)
    ball("AerialTip", (-0.1165, 0.0715, 1.897), 0.0055, "glow", seg=8, outline=0.0)


def arm_detail(sx, sf):
    S = kit.SHOULDER
    x = S.x * sx
    ez = S.z - kit.UPPER
    wz = ez - kit.FORE
    # ---- pauldron: plates before and behind the mark, the rim's bolts
    bone("pauldron" + sf)
    pd = kit.lofted("Pauldron", sx)
    kit.shell("PauldronFrontPlate", pd, 0.32, 0.86, -14, 42, sx, nu=5, nv=5, cut=0.15)
    kit.shell("PauldronBackPlate", pd, 0.32, 0.86, 138, 194, sx, nu=5, nv=5, cut=0.15)
    rim = kit.lofted("PauldronRim", sx)
    kit.bolts("PauldronBolt", rim, [(0.5, c) for c in (0, 45, 135, 180)], sx, r=0.005)
    # ---- upper arm: plates front and back, a gaiter over the elbow
    bone("upper" + sf)
    ua = kit.lofted("UpperArmor", sx)
    kit.shell("BicepPlate", ua, 0.2, 0.9, -38, 38, sx, nu=5, nv=4, cut=0.16, thick=0.005)
    kit.shell("TricepPlate", ua, 0.2, 0.9, 142, 218, sx, nu=5, nv=4, cut=0.16, thick=0.005)
    kit.bellows("ElbowGaiter", (x, 0, ez + 0.064), (x, 0, ez + 0.034), 0.041, 0.045, ribs=2, depth=0.005)
    # ---- forearm: the vambrace's back plate, the elbow's guard, a panel inside the wrist, the cuff's bolts
    bone("fore" + sf)
    fa = kit.lofted("Gauntlet", sx)
    kit.shell("VambracePlate", fa, 0.1, 0.74, 122, 238, sx, nu=7, nv=5, cut=0.14)
    kit.bolts("VambraceBolt", fa, [(0.18, 140), (0.18, 220), (0.66, 140), (0.66, 220)], sx, r=0.005, lift=0.008)
    box("ElbowGuard", (0.056, 0.022, 0.07), (x, 0.054, ez - 0.006), bevel=0.008, outline=0.0, taper=((0.7, 1.0), (0.8, 1.0)))
    p, n = kit.surf(fa, 0.5, kit.way(-38, sx))
    plate("WristPanel", [(-0.016, -0.03), (0.016, -0.03), (0.016, 0.03), (-0.016, 0.03)], p + n * 0.001, n, thick=0.008, mat="visor",
          outline=0.0, bevel=0.002)
    for k in range(3):
        plate("WristPanelLight", [(-0.008, -0.004), (0.008, -0.004), (0.008, 0.004), (-0.008, 0.004)],
              p + n * 0.005 + Vector((0, 0, 0.016 - k * 0.016)), n, thick=0.003, mat="glow" if k else "glow_y", outline=0.0)
    cuff = kit.lofted("Cuff", sx)
    kit.bolts("WristBolt", cuff, [(0.5, c) for c in (45, 135, -45, -135)], sx, r=0.0045)
    # ---- hand: a plate on its back, the knuckles' pin, the wrist's gaiter
    bone("hand" + sf)
    kit.bellows("WristGaiter", (x, 0, wz + 0.016), (x, 0, wz - 0.008), 0.0365, 0.0365, ribs=2, depth=0.004, seg=10)
    plate("HandPlate", [(-0.03, 0.02), (0.03, 0.02), (0.024, -0.02), (-0.024, -0.02)], (x + 0.034 * sx, -0.004, wz - 0.026), (sx, 0, 0),
          thick=0.007, mat="armor2", outline=0.0, bevel=0.002)
    plate("HandLight", [(-0.008, 0.004), (0.008, 0.004), (0.008, -0.004), (-0.008, -0.004)], (x + 0.038 * sx, -0.004, wz - 0.022), (sx, 0, 0),
          thick=0.003, mat="glow", outline=0.0)
    tube("KnucklePin", (x + 0.004 * sx, -0.047, wz - 0.059), (x + 0.004 * sx, 0.04, wz - 0.059), 0.0095, mat="gun", seg=8, outline=0.0)
    # ---- fingers: two plates down the back of each
    bone("fingers" + sf)
    for k in range(4):
        y = -0.036 + k * 0.0212
        ln = 0.056 - 0.006 * abs(k - 1.2)
        for (dz, h) in ((-0.014, 0.02), (0.012, 0.022)):
            box("FingerPlate", (0.006, 0.0155, h * ln / 0.056), (x + 0.0175 * sx, y, wz - 0.084 - dz * ln / 0.056), mat="armor", bevel=0.0,
                outline=0.0)


def detail():
    """The old frame's second layer of plates (leg_detail, body_detail, head_detail, arm_detail) - kept for reference;
    the automaton's own body (aut_body) has its own: the neck's cables and gold struts."""
    import aut_body
    kit.layer("Detail")
    aut_body.head_detail()
    kit.layer("")


def build():
    """The automaton: its own body (aut_body - from the user's reference sheets, 2026-12-05), the rifle. No hip box
    (2026-12-06, the user's call: holster() kept, not built - the rifle folds away at the hip and the game shrinks it
    out of sight; the "holster.*" bones stay, the draw / holster clips move them)."""
    import importlib
    import aut_body
    importlib.reload(aut_body)
    materials()
    mirror(aut_body.legs)
    aut_body.torso()
    aut_body.head()
    mirror(aut_body.arms)
    rifle()
    detail()


# Where the hands hold the rifle (the gun bone's axes: x side, y muzzle, z top), for the wrists.
GUN_HAND_R = (0.0, -0.075, -0.03)
GUN_HAND_L = (0.0, 0.225, -0.035)


# Its gear: assets of their own, not part of the body (build.py export: art/<id>_3d/<id>.glb each, skinned to the
# automaton's bones by name - the game puts them on at run time, CosmosModels; replace a file, the automaton stays).
# Each: the bones its parts are on (a bone and the bones under its name: "gun" takes "gun", "gun.*").
GEAR = {"rifle": ("gun",)}   # (the hip box, "holster", no longer built - build() above)
