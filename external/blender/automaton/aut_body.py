"""The automaton's own body (since 2026-12-05, from the user's reference sheets: a 3-view of its head and a
turnaround of the whole figure with details): a slender figure of cream ceramic plates edged in gold over a
dark segmented frame - a domed head of panels with a red stripe down its crown and red spirals at its temples,
one great amber eye in a slatted visor, gold-rimmed ear discs with cyan lights; round shoulder caps with red
spirals; a cyan core in a gold ring on the chest; a belt with a gold bull's head; cyan lights at the knees, gold
rings at the ankles; jointed hands; blocky toes.

Only the automaton wears this (automaton.build()): the shared frame the pirate, Kilon and the androids wear
(automaton.legs / body / arms / hand) is unchanged. Every piece hangs on the kit's rig - the same bones,
the same part names (Head, Torso, Arm.L/.R, Leg.L/.R and their Detail layers) - so the clips play as before.
Gold trims and small fittings are the Detail layer."""
import math

import bmesh
from mathutils import Vector

import kit
from kit import ball, bone, box, loft, rot, tube

KNEE_Z = kit.HIP_Z - kit.THIGH
AZ = kit.ANKLE_Z


def _A():
    import automaton
    return automaton


def dec(*a, **k):
    return _A().dec(*a, **k)


def cable(*a, **k):
    return _A().cable(*a, **k)


# ---------------------------------------------------------------- makers

def spiral(name, at, normal, target, r, turns=2.0, mat="red", up=(0, 0, 1), offset=0.004, flip=1.0, band=0.55, n=64,
           thick=0.004):
    """A red spiral laid on a part like a decal: a band winding out from the middle to radius r, `turns` times
    round (flip -1: the other way), its width `band` of the gap between its turns."""
    gap = r / (turns + 0.5)
    w = gap * band
    bm = bmesh.new()
    inner, outer = [], []
    for i in range(n + 1):
        f = i / n
        a = turns * math.tau * f
        rr = gap * 0.35 + (r - w * 0.5 - gap * 0.35) * f
        c, s = math.cos(a) * flip, math.sin(a)
        hw = w * 0.5 * (0.35 + 0.65 * min(1.0, f * 6.0))   # (its middle end narrows to a point)
        inner.append(bm.verts.new(Vector((c * (rr - hw), 0.0, s * (rr - hw)))))
        outer.append(bm.verts.new(Vector((c * (rr + hw), 0.0, s * (rr + hw)))))
    for i in range(n):
        bm.faces.new((inner[i], outer[i], outer[i + 1], inner[i + 1]))
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    ob = kit.mesh_object(name, bm, [mat], outline=0.0)
    fr = kit.frame(Vector(normal).normalized(), up)
    m = fr.to_4x4()
    m.translation = Vector(at) + Vector(normal).normalized() * 0.12
    ob.matrix_world = m
    sw = ob.modifiers.new("Wrap", "SHRINKWRAP")
    sw.target = target
    sw.wrap_method = "PROJECT"
    sw.use_project_x = sw.use_project_z = False
    sw.use_project_y = True
    sw.use_negative_direction = True
    sw.use_positive_direction = True
    sw.offset = offset
    kit.DECALS.append((ob, thick, 0.0))
    return ob


def on(lf, t, c, sx=1.0):
    """A point of loft lf (kit.surf) at t along it, c degrees round (kit.way): (point, normal)."""
    return kit.surf(lf, t, kit.way(c, sx))


def rim(name, lf_obj_name, grow=0.004, back=None, mat="gold"):
    """A gold edge round a loft: the same loft a little bigger, set `back` behind it (its edge shows round it, its face
    hidden behind the loft's)."""
    if back is None:
        back = grow * 1.6 + 0.002
    p1, p2, secs, front, n = kit.LOFTS[lf_obj_name]
    f = Vector(front).normalized()
    s2 = []
    for s in secs:
        s = list(s)
        s[1] += grow
        s[2] += grow * 0.8
        s2.append(tuple(s))
    return loft(name, p1 + f * -back, p2 + f * -back, s2, mat=mat, front=tuple(front), n=n, seg=24)


def ring_light(name, c, axis, r_out, r_light, depth=0.012, glow="glow_c", rim_mat="gold", core="visor"):
    """A gold ring, a dark seat, a glowing ring in it and a dark middle - the ears', the chest's, the knees'."""
    a = Vector(axis).normalized()
    c = Vector(c)
    tube(name + "Rim", c - a * 0.004, c + a * depth, r_out, r_out * 0.96, mat=rim_mat, seg=24, outline=0.0)
    tube(name + "Seat", c, c + a * (depth + 0.002), r_out * 0.84, mat="joint", seg=24, outline=0.0)
    tube(name + "Light", c, c + a * (depth + 0.004), r_light, mat=glow, seg=24, outline=0.0)
    tube(name + "Core", c, c + a * (depth + 0.006), r_light * 0.68, mat=core, seg=20, outline=0.0)


# ---------------------------------------------------------------- the head
# (Sizes measured off the reference turnaround, scaled to the rig's 1.90 m: the helmet +-0.115 wide at 1.80, the
# face +-0.075 at 1.65 and its front 0.10 ahead of the neck, the chin at 1.62.)

def head():
    """The head: a dark skull under a dome of cream panels, a slatted dark visor round its front with one great
    eye in it, a faceplate edged in gold below it - cheek plates back to the ears, a red mark running down from under
    the eye, a small mouth slit (no nose), a pointed chin - and round ears of gold and cyan."""
    bone("head")
    tube("Neck", (0, 0.016, 1.57), (0, 0.01, 1.68), 0.04, 0.038, mat="joint", seg=14)
    loft("Skull", (0, 0.044, 1.632), (0, 0.042, 1.775),
         [(0, 0.058, 0.082, 2.6), (0.45, 0.084, 0.122, 2.5), (1, 0.096, 0.14, 2.4)], mat="joint", cap=0.3, seg=24)
    dome = loft("Dome", (0, 0.04, 1.742), (0, 0.05, 1.912),
                [(0, 0.098, 0.146, 2.3), (0.3, 0.106, 0.152, 2.4), (0.62, 0.098, 0.141, 2.3), (0.85, 0.07, 0.104, 2.1),
                 (1, 0.03, 0.042, 2.0)], mat="joint", cap=0.5, seg=32)
    S = kit.shell
    D = kit.lofted("Dome")
    S("CrownFront", D, 0.30, 0.998, -17, 17, cut=0.1, nu=4, nv=6, bevel=0.0035)
    S("CrownBack", D, 0.0, 0.998, 163, 197, cut=0.1, nu=4, nv=6, bevel=0.0035)
    for sx in (1.0, -1.0):
        S("BrowBrim", D, 0.25, 0.31, 0, 18, sx, proud=0.013, thick=0.006, bevel=0.003, nu=3, nv=1)
        S("BrowBrim", D, 0.27, 0.31, 18, 40, sx, proud=0.007, thick=0.006, bevel=0.003, nu=4, nv=1)   # (over the eye)
        S("BrowPlate", D, 0.30, 0.97, 19, 58, sx, cut=0.14, nu=5, nv=5, bevel=0.0035)
        S("TemplePlate", D, 0.30, 0.95, 61, 122, sx, cut=0.12, nu=6, nv=5, bevel=0.0035)
        S("RearPlate", D, 0.0, 0.95, 125, 161, sx, cut=0.12, nu=4, nv=5, bevel=0.0035)
        for k, (t0, t1) in enumerate(((0.03, 0.07), (0.105, 0.145), (0.18, 0.22))):   # (the visor's slats, eye to ear)
            S("VisorSlat", D, t0, t1, 24, 68 - k * 6, sx, proud=0.0, thick=0.0025, bevel=0.0012, mat="grey", nu=5, nv=1)
        p, n = on(D, 0.68, 64, sx)
        spiral("TempleSpiral", p, n, dome, 0.044, turns=2.0, offset=0.0098, flip=sx, up=(0, 0.25, 1))
    for sx in (1.0, -1.0):   # (gold strips in the seams between the plates)
        for c0 in (17.2, 58.8, 122.6):
            S("SeamGold", D, 0.3 if c0 < 120 else 0.1, 0.94, c0, c0 + 1.6, sx, proud=0.003, thick=0.0045, bevel=0.0008, mat="gold", nu=1, nv=6)
    # the red stripe: from a point on the brow up over the crown and down the back - laid on the crown plates
    S("CrownStripe", D, 0.60, 0.998, -8, 8, proud=0.0078, thick=0.0016, bevel=0.0008, mat="red", nu=2, nv=6)
    S("CrownStripe", D, 0.55, 0.998, 173, 187, proud=0.0078, thick=0.0016, bevel=0.0008, mat="red", nu=2, nv=6)
    p, n = on(D, 0.57, 0)
    dec("CrownStripe", [(-0.0135, 0.012), (0.0135, 0.012), (0.0, -0.026)], p, n, dome, up=(0, 0.3, 1), offset=0.0098, cuts=2)
    # the back of the head: cream plates stepping down to the neck, a gold edge between
    sk = kit.lofted("Skull")
    S("NapePlate", sk, 0.5, 0.98, 128, 232, cut=0.18, nu=8, nv=3, bevel=0.0035)
    S("NapeGold", sk, 0.44, 0.5, 134, 226, proud=0.001, thick=0.004, bevel=0.0015, mat="gold", nu=8, nv=1)
    S("NapeBand", sk, 0.7, 0.86, 112, 248, proud=0.012, thick=0.006, bevel=0.002, mat="gold", nu=10, nv=1)   # (under the dome's rim)
    S("NapeLow", sk, 0.12, 0.42, 140, 220, cut=0.22, nu=6, nv=2, bevel=0.003)
    # the eye
    E = Vector((0, -0.1, 1.758))
    tube("EyeRing", E, E + Vector((0, -0.016, 0)), 0.044, 0.042, mat="gold", seg=32, outline=0.0)
    tube("EyeSocket", E, E + Vector((0, -0.018, 0)), 0.038, mat="visor", seg=32, outline=0.0)
    tube("Eye", E, E + Vector((0, -0.02, 0)), 0.033, mat="glow", seg=32, outline=0.0)
    tube("EyeIris", E, E + Vector((0, -0.0215, 0)), 0.022, mat="glow_y", seg=28, outline=0.0)
    tube("EyePupil", E, E + Vector((0, -0.0235, 0)), 0.0095, mat="visor", seg=16, outline=0.0)
    for k in range(14):
        a = math.tau * k / 14
        d = Vector((math.cos(a), 0, math.sin(a)))
        box("EyeSpoke", (0.0017, 0.002, 0.0095), E + Vector((0, -0.0218, 0)) + d * 0.0228, mat="glow", bevel=0.0, outline=0.0,
            r=rot(0, -math.degrees(a) + 90, 0))
    # the faceplate - its front well ahead of the neck, wide at the cheeks, a pointed chin - edged in gold
    face = loft("Face", (0, -0.106, 1.606), (0, -0.064, 1.736),
                [(0, 0.012, 0.016, 2.4), (0.2, 0.05, 0.036, 2.8), (0.55, 0.084, 0.05, 3.0), (0.85, 0.096, 0.05, 3.0), (1, 0.094, 0.036, 2.8)], cap=0.5, seg=8,
                smooth=False)
    dec("FaceDrop", [(-0.008, 0.024), (0.008, 0.024), (0.0, -0.05)], (0, -0.124, 1.705), (0, -1, 0), face, offset=0.003, cuts=2)
    box("Mouth", (0.032, 0.006, 0.0035), (0, -0.115, 1.659), mat="joint", bevel=0.0, outline=0.0)
    for sx in (1.0, -1.0):
        # cheek plates from the face back to the ear, a seam down each; a gold jaw edge
        S("CheekPlate", sk, 0.32, 0.86, 38, 96, sx, cut=0.2, nu=3, nv=2, bevel=0.003, proud=0.006)
        cable("JawGold", [(0.012 * sx, -0.104, 1.618), (0.05 * sx, -0.086, 1.646), (0.078 * sx, -0.03, 1.676), (0.088 * sx, 0.02, 1.7)],
              0.008, 0.008, mat="gold", seg=6, steps=3, flat=1.8)
        # the ears: thick gold cans, a dark hub, a thin cyan ring; a gold band round each one's front
        c = Vector((0.094 * sx, 0.062, 1.742))
        tube("EarCan", c, c + Vector((0.026 * sx, 0, 0)), 0.046, 0.044, mat="gold", seg=28, outline=0.0)
        tube("EarHub", c, c + Vector((0.029 * sx, 0, 0)), 0.035, mat="joint", seg=28, outline=0.0)
        tube("EarLight", c, c + Vector((0.031 * sx, 0, 0)), 0.026, mat="glow_c", seg=28, outline=0.0)
        tube("EarCore", c, c + Vector((0.033 * sx, 0, 0)), 0.02, mat="joint", seg=24, outline=0.0)
        pts = [c + Vector((0.018 * sx, -math.sin(math.radians(a)) * 0.055, math.cos(math.radians(a)) * 0.055)) for a in range(20, 181, 32)]
        tube("EarRim", c + Vector((0.004 * sx, 0, 0)), c + Vector((0.03 * sx, 0, 0)), 0.052, 0.05, mat="gold", seg=28, outline=0.0)


def head_detail():
    """The neck's ribbed cables and the gold struts from the jaw to the collar; the gold bar under the back stripe."""
    bone("head")
    for sx in (1.0, -1.0):
        for k, (x, y) in enumerate(((0.02, -0.03), (0.034, 0.0), (0.028, 0.035))):
            cable("NeckCable", [(x * sx, y, 1.67), (x * 1.15 * sx, y * 1.1, 1.62), (x * 1.3 * sx, y * 1.15, 1.575)], 0.0085, 0.009,
                  mat="joint", seg=8, steps=3)
        cable("NeckStrut", [(0.046 * sx, -0.05, 1.665), (0.05 * sx, -0.054, 1.62), (0.06 * sx, -0.064, 1.575)], 0.0065, 0.007,
              mat="gold", seg=6, steps=3, flat=1.6)
    box("CrownBar", (0.05, 0.012, 0.009), (0, 0.18, 1.79), mat="gold", bevel=0.003, outline=0.0, r=rot(-12))


# ---------------------------------------------------------------- the torso
# (Measured: the chest +-0.175 at 1.40, +-0.18 at 1.30; the waist +-0.12 at 1.20; the belt +-0.17 at 1.10; the core's
# gold ring 0.12 across at 1.39.)

def torso():
    # ---- pelvis: a dark brief tapering to a V, the cream belt edged in gold, the bull
    bone("pelvis")
    loft("Hips", (0, 0.01, 0.93), (0, 0.005, 1.085), [(0, 0.08, 0.07, 2.3), (0.5, 0.125, 0.088, 2.3), (1, 0.125, 0.088, 2.3)], mat="joint")
    loft("Brief", (0, -0.02, 0.89), (0, -0.012, 1.06), [(0, 0.024, 0.036, 2.3), (0.45, 0.07, 0.062, 2.3), (1, 0.12, 0.086, 2.3)], mat="joint",
         smooth=False, seg=16)
    loft("Belt", (0, 0.004, 1.07), (0, 0.004, 1.108), [(0, 0.146, 0.098, 3.6), (1, 0.142, 0.096, 3.6)], seg=24, smooth=False)
    loft("BeltEdgeLow", (0, 0.004, 1.064), (0, 0.004, 1.072), [(0, 0.149, 0.101, 3.6), (1, 0.149, 0.101, 3.6)], mat="gold", seg=24)
    loft("BeltEdgeTop", (0, 0.004, 1.106), (0, 0.004, 1.114), [(0, 0.145, 0.099, 3.6), (1, 0.145, 0.099, 3.6)], mat="gold", seg=24)
    box("BuckleSeat", (0.1, 0.02, 0.06), (0, -0.1, 1.086), mat="joint", bevel=0.006, taper=((0.75, 1.0), (1.0, 1.0)))
    bull((0, -0.118, 1.072))
    box("BackBelt", (0.13, 0.024, 0.07), (0, 0.112, 1.09), bevel=0.008)
    box("BackBeltGold", (0.136, 0.02, 0.008), (0, 0.114, 1.052), mat="gold", bevel=0.002, outline=0.0)
    # ---- spine: dark segmented plating, a column of cream plates down the belly, a cream plate low on the back
    bone("spine")
    w = loft("Waist", (0, 0.0, 1.07), (0, 0.0, 1.30), [(0, 0.086, 0.072, 2.3), (0.5, 0.064, 0.066, 2.3), (1, 0.096, 0.08, 2.3)], mat="joint")
    W = kit.lofted("Waist")
    for k in range(4):
        t0 = 0.12 + k * 0.2
        for sx in (1.0, -1.0):
            kit.shell("WaistScale", W, t0, t0 + 0.16, 52, 92, sx, proud=0.002, thick=0.006, bevel=0.002, nu=3, nv=1)
            kit.shell("WaistScaleBack", W, t0, t0 + 0.16, 100, 170, sx, proud=0.001, thick=0.004, bevel=0.002, mat="grey", nu=4, nv=1)
    for k in range(4):
        for sx in (1.0, -1.0):
            box("AbPlate", (0.036 - k * 0.001, 0.024, 0.032), (0.021 * sx, -0.074 - k * 0.003, 1.128 + k * 0.04), mat="grey", bevel=0.006,
                taper=((0.85, 1.0), (1.0, 1.0)), r=rot(0, 0, -6 * sx))
    box("AbGold", (0.004, 0.02, 0.15), (0, -0.09, 1.19), mat="gold", bevel=0.0, outline=0.0)
    box("LowBack", (0.15, 0.03, 0.075), (0, 0.084, 1.15), bevel=0.01, taper=((0.75, 1.0), (1.0, 1.0)))
    box("LowBackGold", (0.154, 0.026, 0.007), (0, 0.086, 1.19), mat="gold", bevel=0.002, outline=0.0)
    # ---- chest: angular pectoral plates meeting in a V round the core, gold seams, a high collar, the back's shield
    bone("chest")
    loft("ChestFrame", (0, 0.0, 1.27), (0, 0.0, 1.585),
         [(0, 0.084, 0.074, 2.3), (0.35, 0.13, 0.086, 2.3, 0, 0.002), (0.75, 0.188, 0.094, 2.3), (1, 0.14, 0.08, 2.3)], mat="joint", cap=0.5)
    for sx in (1.0, -1.0):
        loft("Pec", (0.058 * sx, -0.064, 1.3), (0.106 * sx, -0.028, 1.595),
             [(0, 0.026, 0.03, 2.2), (0.25, 0.066, 0.058, 2.3), (0.6, 0.1, 0.08, 2.3), (0.88, 0.095, 0.07, 2.3), (1, 0.08, 0.056, 2.4)],
             cap=0.3, seg=12, smooth=False)
        rim("PecRim", "Pec" if sx > 0 else "Pec.2", grow=0.011)
        box("YokeGold", (0.009, 0.012, 0.1), (0.024 * sx, -0.098, 1.53), mat="gold", bevel=0.002, outline=0.0, r=rot(-12, 28 * sx, 0))
        box("Rib", (0.046, 0.03, 0.038), (0.046 * sx, -0.086, 1.284), r=rot(0, -24 * sx, -14 * sx), bevel=0.006, taper=((0.8, 1.0), (1.0, 1.0)))
        box("RibGold", (0.05, 0.026, 0.005), (0.046 * sx, -0.086, 1.263), mat="gold", r=rot(0, -24 * sx, -14 * sx), bevel=0.002, outline=0.0)
        loft("Blade", (0.088 * sx, 0.04, 1.34), (0.1 * sx, 0.028, 1.565),
             [(0, 0.06, 0.05, 2.3), (0.3, 0.092, 0.07, 2.3), (0.75, 0.096, 0.074, 2.3), (1, 0.08, 0.055, 2.3)], cap=0.3, seg=12, smooth=False)
        box("BladeGold", (0.004, 0.02, 0.2), (0.01 * sx, 0.122, 1.44), mat="gold", bevel=0.0, outline=0.0)
        # the high collar: plates rising round the neck from the shoulders
        box("Trap", (0.1, 0.12, 0.03), (0.13 * sx, 0.0, 1.565), taper=(0.7, 0.8), r=rot(0, 14 * sx), bevel=0.012)
        # the gold V from the collar down to the core
    loft("Collar", (0, 0.012, 1.55), (0, 0.016, 1.6), [(0, 0.098, 0.086, 2.2), (1, 0.08, 0.072, 2.2)], seg=20, smooth=False)
    loft("CollarGold", (0, 0.016, 1.596), (0, 0.016, 1.606), [(0, 0.082, 0.074, 2.2), (1, 0.08, 0.072, 2.2)], mat="gold", seg=20)
    box("CollarNotch", (0.05, 0.03, 0.05), (0, -0.07, 1.59), mat="joint", bevel=0.004, taper=((0.2, 1.0), (1.0, 1.0)))
    box("Sternum", (0.07, 0.03, 0.09), (0, -0.112, 1.47), bevel=0.008, taper=((0.6, 1.0), (1.0, 1.0)))
    box("BackShield", (0.2, 0.03, 0.13), (0, 0.102, 1.47), bevel=0.012, taper=((0.7, 1.0), (1.0, 1.0)))
    box("BackShieldLow", (0.16, 0.03, 0.06), (0, 0.096, 1.36), bevel=0.01, taper=((0.6, 1.0), (1.0, 1.0)))
    box("BackShieldGold", (0.2, 0.026, 0.007), (0, 0.103, 1.4), mat="gold", bevel=0.002, outline=0.0)
    box("SpineChannel", (0.03, 0.02, 0.22), (0, 0.114, 1.42), mat="joint", bevel=0.004)
    ring_light("Core", (0, -0.108, 1.42), (0, -1, 0), 0.062, 0.043, depth=0.026)
    tube("CoreRing", (0, -0.104, 1.42), (0, -0.128, 1.42), 0.074, 0.072, mat="gold", seg=28, outline=0.0)
    tube("CoreRingSeat", (0, -0.104, 1.42), (0, -0.13, 1.42), 0.066, mat="joint", seg=28, outline=0.0)


def bull(c):
    """The belt's buckle: a solid gold bull's head - its broad brow, a long muzzle, ears out, thick horns sweeping out and up."""
    c = Vector(c)
    K = 1.5   # (its size: half again the first cut - it reads from across a room)
    loft("BullHead", c + Vector((0, 0.008, 0.042)) * K, c + Vector((0, -0.016, -0.03)) * K,
         [(t, a * K, d * K, n) for t, a, d, n in ((0, 0.04, 0.022, 2.3), (0.35, 0.036, 0.024, 2.3), (0.7, 0.026, 0.024, 2.4), (0.88, 0.024, 0.024, 2.4), (1, 0.028, 0.022, 2.4))],
         mat="gold", seg=16, front=(0, -1, 0), cap=0.4)
    for sx in (1.0, -1.0):
        cable("BullHorn", [c + Vector((0.03 * sx, 0.004, 0.036)) * K, c + Vector((0.07 * sx, -0.002, 0.04)) * K, c + Vector((0.085 * sx, -0.004, 0.056)) * K,
                           c + Vector((0.084 * sx, -0.004, 0.072)) * K], 0.015 * K, 0.005 * K, mat="gold", seg=10, steps=3)
        box("BullEar", (0.026 * K, 0.01 * K, 0.014 * K), c + Vector((0.048 * sx, 0.004, 0.026)) * K, mat="gold", bevel=0.004, r=rot(0, -25 * sx), outline=0.0)
        ball("BullNostril", c + Vector((0.011 * sx, -0.04, -0.036)) * K, 0.006 * K, "joint", seg=8, outline=0.0)
        ball("BullEye", c + Vector((0.022 * sx, -0.02, 0.016)) * K, 0.0045 * K, "joint", seg=6, outline=0.0)


# ---------------------------------------------------------------- the legs
# (Measured: the thigh +-0.09, the knee +-0.053, the calf +-0.065 at 0.45, the ankle +-0.045, the foot +-0.1 wide.)

def legs(sx, sf):
    hx = kit.HIP_X * sx
    bone("thigh" + sf)
    ball("Hip", (hx, 0, kit.HIP_Z), 0.075, "joint")
    loft("ThighCore", (hx, 0.005, kit.HIP_Z - 0.03), (hx, 0.0, KNEE_Z + 0.02), [(0, 0.064, 0.068), (1, 0.045, 0.05)], mat="joint", seg=14)
    loft("ThighArmor", (hx + 0.02 * sx, -0.012, kit.HIP_Z + 0.05), (hx + 0.004 * sx, -0.008, KNEE_Z + 0.1),
         [(0, 0.086, 0.078, 2.3), (0.2, 0.094, 0.086, 2.4), (0.5, 0.072, 0.074, 2.4, 0, 0.006), (0.82, 0.046, 0.054, 2.3),
          (1, 0.048, 0.052, 2.3)], cap=0.5, seg=16, mat="joint", smooth=False)
    TA = kit.lofted("ThighArmor", sx)
    # the tasset hanging from the belt over the hip's front and outside, its outer edge in gold
    kit.shell("ThighPlate", TA, 0.36, 0.97, -58, 132, sx, proud=0.003, thick=0.008, bevel=0.003, nu=7, nv=5, cut=0.12)
    # (three plates, shingled, narrowing to a point over the thigh's front-outside; each hemmed in gold)
    # (one plate from the belt, flaring out down the leg and cut to a point; gold along its outer edge and hem)
    kit.shell("Tasset", TA, 0.0, 0.6, -8, 112, sx, proud=0.03, thick=0.009, bevel=0.003, nu=7, nv=4, cut=0.3)
    kit.shell("TassetGold", TA, 0.02, 0.5, 108, 118, sx, proud=0.027, thick=0.009, bevel=0.002, mat="gold", nu=1, nv=4)
    for c in (8, 60):
        kit.shell("ThighSeam", TA, 0.66, 0.98, c, c + 3, sx, proud=0.0, thick=0.0012, bevel=0.0, mat="joint", nu=1, nv=4)
    # ---- shin: the kneecap, its gold-and-cyan lights at the sides, the greave flaring at the calf
    bone("shin" + sf)
    ball("Knee", (hx, 0.0, KNEE_Z), 0.05, "joint")
    box("KneeCap", (0.092, 0.06, 0.17), (hx, -0.074, KNEE_Z + 0.03), taper=((0.55, 1.0), (0.5, 0.6)), r=rot(12), bevel=0.012)
    for s2 in (1.0, -1.0):
        c = Vector((hx + 0.05 * s2, 0.0, KNEE_Z))
        tube("KneeCan", c, c + Vector((0.016 * s2, 0, 0)), 0.036, 0.034, mat="gold", seg=24, outline=0.0)
        tube("KneeHub", c, c + Vector((0.018 * s2, 0, 0)), 0.027, mat="joint", seg=24, outline=0.0)
        tube("KneeLight", c, c + Vector((0.02 * s2, 0, 0)), 0.021, mat="glow_c", seg=24, outline=0.0)
        tube("KneeCore", c, c + Vector((0.022 * s2, 0, 0)), 0.014, mat="joint", seg=20, outline=0.0)
    loft("ShinCore", (hx, 0.004, KNEE_Z - 0.03), (hx, 0.004, AZ + 0.02), [(0, 0.046, 0.05), (1, 0.036, 0.04)], mat="joint", seg=14)
    loft("Greave", (hx, -0.006, KNEE_Z - 0.07), (hx, 0.0, AZ + 0.085),
         [(0, 0.05, 0.058, 2.3), (0.22, 0.068, 0.09, 2.3, 0, -0.018), (0.45, 0.066, 0.086, 2.3, 0, -0.016), (0.78, 0.044, 0.05, 2.3),
          (1, 0.036, 0.042, 2.3)], cap=0.4, seg=14, smooth=False)
    G = kit.lofted("Greave", sx)
    kit.shell("ShinKeel", G, 0.03, 0.97, -10, 10, sx, proud=0.004, thick=0.012, bevel=0.002, nu=2, nv=6)
    kit.shell("ShinRidge", G, 0.04, 0.96, -2, 2, sx, proud=0.0155, thick=0.002, bevel=0.0, mat="gold", nu=1, nv=6)
    kit.shell("ShinGold", G, 0.1, 0.9, 70, 76, sx, proud=0.0, thick=0.002, bevel=0.0, mat="gold", nu=1, nv=6)
    # ---- foot: the ankle's gold ring, a cuff, the heel, an armoured top, four broad toes
    bone("foot" + sf)
    ball("Ankle", (hx, 0.0, AZ), 0.044, "joint")
    for s2, r in ((1.0, 0.03), (-1.0, 0.024)):
        o = s2 * sx   # (outside: the larger one)
        c = Vector((hx + 0.046 * o, 0.0, AZ + 0.005))
        tube("AnkleRing", c, c + Vector((0.012 * o, 0, 0)), r if s2 > 0 else 0.022, mat="gold", seg=24, outline=0.0)
        tube("AnkleRingIn", c, c + Vector((0.014 * o, 0, 0)), (r if s2 > 0 else 0.022) * 0.55, mat="joint", seg=16, outline=0.0)
    loft("AnkleCuff", (hx, 0.004, AZ + 0.11), (hx, 0.004, AZ + 0.05), [(0, 0.05, 0.058, 2.3), (1, 0.058, 0.066, 2.3)], seg=12, smooth=False)
    box("Heel", (0.1, 0.1, 0.17), (hx, 0.045, 0.09), taper=(0.85, 0.75), bevel=0.01)
    box("Instep", (0.13, 0.13, 0.094), (hx, -0.052, 0.062), taper=(0.82, 0.62), shear=(0, 0.03), bevel=0.01)
    for k, (dx, ln, w, a) in enumerate(((-0.045, 0.1, 0.027, 6), (-0.014, 0.118, 0.028, 2), (0.017, 0.114, 0.027, -2), (0.047, 0.094, 0.025, -6))):
        box("Toe", (w, ln, 0.046), (hx + dx * sx + a * 0.0015 * sx, -0.165, 0.03), taper=(0.86, 0.6), shear=(0, 0.01), bevel=0.008,
            r=rot(0, 0, a * sx))
        box("ToeJoint", (w * 0.9, 0.03, 0.03), (hx + dx * sx, -0.112, 0.026), mat="joint", bevel=0.003)
    box("HeelSpur", (0.05, 0.05, 0.05), (hx, 0.105, 0.04), taper=(0.6, 0.4), r=rot(-20), bevel=0.008)


# ---------------------------------------------------------------- the arms
# (Measured: the shoulder cap 0.20 .. 0.335 out from the middle, 1.33 .. 1.53 high, round from the side, 0.2 across;
# the forearm flaring to +-0.07; the hand 0.23 long from the wrist to the fingertips.)

def arms(sx, sf):
    S = kit.SHOULDER
    x = S.x * sx
    ez = S.z - kit.UPPER
    wz = ez - kit.FORE
    # ---- the shoulder cap: a faceted shield, round from the side, standing out; the spiral over most of its face
    bone("pauldron" + sf)
    # a bell over the shoulder: its crown up by the neck, its open rim out and down past the arm's top, gold
    top = Vector((x - 0.03 * sx, 0.0, S.z + 0.05))
    low = Vector((x + 0.055 * sx, 0.0, S.z - 0.11))
    pd = loft("Pauldron", top, low, [(0, 0.028, 0.036, 2.0), (0.22, 0.068, 0.07, 2.2), (0.6, 0.084, 0.078, 2.3), (1, 0.087, 0.08, 2.3)],
              cap=0.0, seg=16, front=(0, -1, 0))
    loft("PauldronRim", top.lerp(low, 0.9), low + (low - top) * 0.02, [(0, 0.09, 0.083, 2.3), (1, 0.091, 0.084, 2.3)], mat="gold", seg=16,
         front=(0, -1, 0))
    loft("PauldronLame", low + (low - top) * 0.01, low + (low - top) * 0.2, [(0, 0.08, 0.074, 2.3), (1, 0.074, 0.068, 2.3)], seg=10,
         smooth=False, front=(0, -1, 0))
    loft("PauldronLameGold", low + (low - top) * 0.19, low + (low - top) * 0.23, [(0, 0.076, 0.07, 2.3), (1, 0.075, 0.069, 2.3)], mat="gold",
         seg=10, front=(0, -1, 0))
    ax = (low - top).normalized()
    out = Vector((sx, 0, 0)) - ax * ax.x * sx
    out = (out.normalized() * 0.8 + Vector((0, -0.6, 0))).normalized()
    spiral("PauldronSpiral", top.lerp(low, 0.55) + out * 0.085, out, pd, 0.066, turns=2.2, offset=0.004, flip=sx)
    # ---- the upper arm: a cream plate, the dark frame
    bone("upper" + sf)
    ball("Shoulder", (x, 0, S.z), 0.06, "joint")
    loft("UpperCore", (x, 0, S.z - 0.03), (x, 0, ez + 0.02), [(0, 0.044, 0.048), (1, 0.03, 0.034)], mat="joint", seg=14)
    UC = kit.lofted("UpperCore", sx)
    for k, (t0, t1) in enumerate(((0.06, 0.4), (0.34, 0.68), (0.62, 0.95))):   # (three plates shingled down the arm, front and outside)
        kit.shell("UpperArmor", UC, t0, t1, -60 + k * 8, 140 - k * 8, sx, proud=0.016 - k * 0.005, thick=0.008, bevel=0.003, nu=6, nv=2,
                  cut=0.15)
    # ---- the forearm: a great gauntlet flaring below the elbow, gold lines, a red mark outside, the wrist's cuff
    bone("fore" + sf)
    ball("Elbow", (x, 0.0, ez), 0.044, "joint")
    ball("ElbowCap", (x, 0.03, ez + 0.006), 0.04, "gold")
    loft("Gauntlet", (x, -0.004, ez - 0.035), (x, -0.004, wz + 0.04),
         [(0, 0.05, 0.054, 2.3), (0.25, 0.056, 0.06, 2.3, 0.004 * sx), (0.75, 0.07, 0.07, 2.3, 0.01 * sx), (1, 0.064, 0.064, 2.3, 0.008 * sx)],
         cap=0.4, seg=14, smooth=False)
    GA = kit.lofted("Gauntlet", sx)
    kit.shell("ForeGold", GA, 0.08, 0.92, 112, 118, sx, proud=0.0, thick=0.002, bevel=0.0, mat="gold", nu=1, nv=6)
    kit.shell("ForeSeam", GA, 0.1, 0.9, 20, 23, sx, proud=0.0, thick=0.0012, bevel=0.0, mat="joint", nu=1, nv=6)
    loft("ForeCore", (x, 0, ez - 0.02), (x, 0, wz), [(0, 0.036, 0.04), (1, 0.03, 0.034)], mat="joint", seg=14)
    loft("Cuff", (x, -0.004, wz + 0.05), (x, -0.004, wz + 0.01), [(0, 0.05, 0.054, 2.3), (1, 0.052, 0.056, 2.3)], seg=12, smooth=False)
    loft("CuffGold", (x, -0.004, wz + 0.054), (x, -0.004, wz + 0.046), [(0, 0.052, 0.056, 2.3), (1, 0.052, 0.056, 2.3)], mat="gold", seg=12)
    p, n = on(GA, 0.3, 90, sx)
    spiral("ForeMark", p, n, kit.obj("Gauntlet" if sx > 0 else "Gauntlet.2"), 0.02, turns=1.4, offset=0.003, flip=sx, band=1.0)
    hand(sx, sf)


def hand(sx, sf):
    """A jointed hand 0.23 m from the wrist to the fingertips: a dark palm, a broad cream back plate, four fingers of
    three cream bones on dark knuckles, a thumb of two."""
    S = kit.SHOULDER
    x = S.x * sx
    wz = S.z - kit.UPPER - kit.FORE
    bone("hand" + sf)
    tube("Wrist", (x, 0, wz + 0.02), (x, 0, wz - 0.012), 0.032, mat="joint")
    box("Palm", (0.03, 0.092, 0.1), (x - 0.006 * sx, -0.004, wz - 0.056), mat="joint", bevel=0.008)
    box("HandBack", (0.022, 0.1, 0.078), (x + 0.019 * sx, -0.004, wz - 0.046), bevel=0.006, taper=((1.0, 0.9), (1.0, 1.0)))
    tc = Vector((x - 0.004 * sx, -0.052, wz - 0.03))
    for k in range(2):
        p = tc + Vector((-0.006 * sx, -0.014 * k, -0.026 * k))
        ball("ThumbJoint", p, 0.009, "joint", seg=8, outline=0.0)
        box("Thumb", (0.022, 0.021, 0.032), p + Vector((-0.002 * sx, -0.007, -0.014)), bevel=0.004, r=rot(25))
    bone("fingers" + sf)
    for k in range(4):
        y = -0.042 + k * 0.028
        ln = 1.0 - 0.08 * abs(k - 1.3)
        z = wz - 0.112
        for j, sl in enumerate((0.048, 0.038, 0.031)):
            sl *= ln
            ball("Knuckle", (x, y, z), 0.0135, "joint", seg=8, outline=0.0)
            box("Finger", (0.02, 0.0185, sl * 0.8), (x + 0.002 * sx, y, z - sl * 0.5 - 0.005), bevel=0.0035, outline=0.0)
            z -= sl + 0.009
