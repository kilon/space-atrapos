"""The Minotaur, the bull of the labyrinth (the boss of a Minoan labyrinth city): a
huge, muscular bull-headed man - a bull's head on a great neck (a broad poll, a
long face, a wide muzzle with a bronze ring through it, embers for eyes, ears
out to the sides) and long horns sweeping out and forward, gold-capped and
gold-banded at the root; a dark brown hide over heavy muscle (the pecs, the
abs, the deltoids, biceps, quads and calves each a form of its own); dressed
as the palace's: a red Minoan kilt with a blue hem and a pointed apron front
and back (a gold lily on the front), a rolled leather belt bound in gold with
spirals on its front, a gold pectoral on a chain, bronze arm bands and
bracers (spiral roundels), bronze greaves with gold knee bosses, cloven hooves.

Its labrys - the great double axe, bronze bits with gold spirals on a wrapped
haft - is GEAR (art/minotaur_labrys_3d/, an asset of its own: CosmosModels
puts it on at run time): on a bone of its own ("labrys") held in the right fist.
Photoreal (the kit's PBR: metal and roughness by the materials' names), no ink."""
import math

from mathutils import Vector

import kit
import minoan
from kit import ball, bone, box, mirror, tube
from minoan import flat, lathe, loft, m_lily, m_spiral, roundel, slab, sweep

GUN_HAND_R = (0.0, -0.075, -0.03)
GUN_HAND_L = (0.0, 0.26, -0.03)
KNEE_Z = kit.HIP_Z - kit.THIGH          # 0.54
AZ = kit.ANKLE_Z                        # 0.11
S = kit.SHOULDER
EZ = S.z - kit.UPPER                    # the elbow (1.20)
WZ = EZ - kit.FORE                      # the wrist (0.93)

# The labrys: its own bone in the right fist (follows the hand: no solver) - its parts all on it, so the export makes
# it a gear of its own (GEAR). The grip (the fist's middle at rest), the haft's way (forward and up), the bits' way.
GRIP = Vector((-0.25, -0.01, 0.855))
HAFT = Vector((0.0, -math.cos(math.radians(20)), math.sin(math.radians(20))))
BITS = Vector((0.0, math.sin(math.radians(20)), math.cos(math.radians(20))))
EXTRA_BONES = {
    "labrys": ("hand.R", tuple(GRIP), (0, -1, 0), (0, 0, 1), 0.3),
}
GEAR = {"minotaur_labrys": ("labrys",)}


def materials():
    kit.M.update({
        "hide": kit.mat_toon("MNT_Hide", "#3b2519"),
        "hide2": kit.mat_toon("MNT_HideDark", "#1d130e"),
        "muzzle": kit.mat_toon("MNT_MuzzleSkin", "#4a3b35"),
        "horn": kit.mat_toon("MNT_HornBone", "#e4d8bf"),
        "hoof": kit.mat_toon("MNT_HoofBone", "#1c1714"),
        "gold": kit.mat_toon("MNT_Gold", "#e6b440"),
        "bronze": kit.mat_toon("MNT_Bronze", "#b87a3e"),
        "cloth": kit.mat_toon("MNT_Cloth", "#a3231b"),
        "cloth2": kit.mat_toon("MNT_ClothHem", "#22457c"),
        "leather": kit.mat_toon("MNT_Leather", "#4a2b19"),
        "enamel": kit.mat_toon("MNT_BlueEnamel", "#2b5aa0"),
        "eye": kit.mat_glow("MNT_Eye", "#ff5a14", 1.4),
        # the labrys (gear: its own materials)
        "axe": kit.mat_toon("MNT_AxeBronze", "#c78d4c"),
        "axe_gold": kit.mat_toon("MNT_AxeGold", "#ecbc4a"),
        "axe_haft": kit.mat_toon("MNT_AxeHaft", "#5b2e1b"),
        "ink": kit.mat_outline(),
    })
    kit.M["armor"] = kit.M["hide"]       # (the kit's defaults, should a part not name its own)
    kit.M["joint"] = kit.M["hide2"]


# ---------------------------------------------------------------- the legs

def legs(sx, sf):
    hx = kit.HIP_X * sx
    cx = 0.115 * sx                      # (the thigh's middle: a little out from the bone - the thighs clear of each other)
    bone("thigh" + sf)
    ball("Glute", (cx, 0.03, 0.99), 0.11, "hide", scale=(1.0, 1.05, 1.0), seg=16, outline=0)
    loft("Thigh", (cx, 0.0, 1.0), (hx, 0.0, KNEE_Z + 0.02),
         [(0, 0.105, 0.115), (0.3, 0.11, 0.122, 2.4, 0, 0.012), (0.72, 0.09, 0.1, 2.4, 0, 0.006), (1, 0.07, 0.076)], mat="hide", seg=18)
    bone("shin" + sf)
    ball("Knee", (hx, -0.012, KNEE_Z), 0.074, "hide", seg=14, outline=0)
    loft("Shin", (hx, 0.0, KNEE_Z - 0.01), (hx, 0.012, AZ + 0.03),
         [(0, 0.07, 0.074), (0.28, 0.078, 0.094, 2.4, 0, -0.024), (0.62, 0.062, 0.07, 2.4, 0, -0.008), (1, 0.047, 0.05)], mat="hide", seg=18)
    lf = kit.lofted("Shin", sx)
    kit.shell("Greave", lf, 0.16, 0.9, -88, 88, sx, mat="bronze", proud=0.003, thick=0.006, nu=8, nv=5, cut=0.12)
    p, n = kit.surf(lf, 0.14, kit.way(0, sx))
    m_spiral(roundel("KneeBoss", p + n * 0.006, n, 0.034, [(0.8, 0), (1.0, 1)], ["gold", "bronze"], h=0.012, seg=16), 0.026, "bronze",
             hand=sx, lift=0.003)
    bone("foot" + sf)
    tube("Ankle", (hx, 0.01, AZ + 0.05), (hx, -0.01, 0.045), 0.05, 0.055, mat="hide2", seg=14, outline=0)
    tube("Anklet", (hx, 0.008, AZ + 0.035), (hx, 0.006, AZ + 0.012), 0.056, mat="gold", seg=16, outline=0)
    for k in (-1.0, 1.0):                # (the cloven hoof: two toes)
        box("Hoof", (0.048, 0.12, 0.075), (hx + k * 0.027, -0.075, 0.038), mat="hoof", taper=((1.0, 1.0), (0.8, 0.75)),
            bevel=0.012, outline=0)


# ---------------------------------------------------------------- the body

def body():
    bone("pelvis")
    loft("Hips", (0, 0.015, 0.9), (0, 0.015, 1.12), [(0, 0.16, 0.12), (0.6, 0.185, 0.13), (1, 0.168, 0.125)], mat="hide", seg=20)
    # the kilt: a wrap from the belt, flaring, a blue hem
    loft("Kilt", (0, 0.01, 1.09), (0, 0.01, 0.875), [(0, 0.178, 0.135, 2.6), (0.5, 0.2, 0.15, 2.4), (1, 0.222, 0.165, 2.3)],
         mat="cloth", seg=24)
    loft("KiltHem", (0, 0.01, 0.9), (0, 0.01, 0.865), [(0, 0.224, 0.167, 2.3), (1, 0.228, 0.17, 2.3)], mat="cloth2", seg=24)
    # the aprons, front and back: pointed, the front one with a lily
    apron = [(-0.085, 0.0), (0.085, 0.0), (0.07, -0.2), (0.0, -0.29), (-0.07, -0.2)]
    for fy in (-1.0, 1.0):
        at = Vector((0, 0.15 * fy, 1.06))
        slab("Apron", apron, at, (0, fy, 0.2), thick=0.012, mat="cloth", bevel=0.003)
        rim = [(-0.088, 0.003), (0.088, 0.003), (0.073, -0.203), (0.0, -0.296), (-0.073, -0.203)]
        slab("ApronHem", rim, at - Vector((0, 0.003 * fy, 0)), (0, fy, 0.2), thick=0.01, mat="cloth2", bevel=0.002)
    m_lily(flat((0, -0.179, 0.945), (0, -1, 0.2)), 0.058, mat="gold", mat2="enamel", lift=0.003)
    # the belt: rolled leather, bound in gold, spirals on its front
    loft("Belt", (0, 0.012, 1.075), (0, 0.012, 1.15), [(0, 0.176, 0.136, 2.6), (1, 0.172, 0.134, 2.6)], mat="leather", seg=24)
    for z in (1.072, 1.145):
        loft("BeltRoll", (0, 0.012, z - 0.008), (0, 0.012, z + 0.008), [(0, 0.181, 0.14, 2.6), (0.5, 0.185, 0.144, 2.6), (1, 0.181, 0.14, 2.6)],
             mat="gold", seg=24)
    for k, x in enumerate((-0.07, 0.0, 0.07)):
        y = -0.136 * (1.0 - abs(x / 0.176) ** 2.6) ** (1 / 2.6) - 0.002
        m_spiral(flat((x, y, 1.109), (x * 0.9, -1, 0)), 0.021, "gold", hand=1.0 if k != 0 else -1.0, lift=0.003)

    bone("spine")
    loft("Belly", (0, 0.01, 1.06), (0, 0.01, 1.32), [(0, 0.165, 0.125), (0.5, 0.17, 0.128), (1, 0.18, 0.135)], mat="hide", seg=20)
    for z in (1.15, 1.205, 1.26):          # (the abs: three rows)
        for sx in (1.0, -1.0):
            ball("Abs", (0.036 * sx, -0.112, z), 0.032, "hide", scale=(1.0, 0.3, 0.78), seg=10, outline=0)

    bone("chest")
    # a great chest, the lats narrowing it under the arms; the pecs; the traps' hump up to the neck
    loft("Chest", (0, 0.015, 1.24), (0, 0.02, 1.62), [(0, 0.178, 0.135), (0.35, 0.185, 0.15), (0.7, 0.21, 0.16), (1, 0.18, 0.135)],
         mat="hide", seg=22, cap=0.4)
    for sx in (1.0, -1.0):
        ball("Pec", (0.088 * sx, -0.122, 1.475), 0.098, "hide", scale=(1.05, 0.46, 0.7), seg=16, outline=0)
        ball("Lat", (0.15 * sx, 0.04, 1.38), 0.09, "hide", scale=(0.6, 1.0, 1.3), seg=12, outline=0)
    loft("Traps", (0, 0.03, 1.52), (0, 0.035, 1.71), [(0, 0.2, 0.11, 2.4), (0.55, 0.15, 0.1, 2.4), (1, 0.09, 0.085, 2.2)], mat="hide", seg=20)
    # the pectoral: a gold collar over the chest, its beads of blue enamel; a rosette on a chain below it
    lf = kit.lofted("Chest")
    kit.shell("Collar", lf, 0.83, 0.97, -78, 78, mat="gold", proud=0.004, thick=0.006, nu=10, nv=3, cut=0.0)
    for c in range(-66, 67, 12):
        p, n = kit.surf(lf, 0.82, kit.way(c))
        ball("Bead", p + n * 0.008, 0.011, "enamel", seg=8, outline=0)
    for sx in (1.0, -1.0):
        sweep("Chain", [(0.1 * sx, -0.135, 1.585), (0.075 * sx, -0.172, 1.52), (0.03 * sx, -0.19, 1.47), (0.0, -0.192, 1.455)], [0.005] * 4,
              mat="gold", seg=6, tip=False)
    m_spiral(roundel("Rosette", (0, -0.188, 1.42), (0, -1, 0.15), 0.045, [(0.78, 0), (0.9, 1), (1.0, 0)], ["gold", "enamel"], h=0.012,
                     seg=18), 0.034, "enamel", lift=0.003)


# ---------------------------------------------------------------- the head

def head():
    bone("head")
    tube("Neck", (0, 0.03, 1.56), (0, -0.04, 1.74), 0.125, 0.105, mat="hide", seg=18, outline=0)
    # the skull and the long face: broad and flat on top between the horns, down to a wide muzzle
    minoan.hull("Skull", [(0.07, 0.075, 1.83, 1.665, 2.4), (0.03, 0.112, 1.895, 1.645, 2.8), (-0.03, 0.118, 1.905, 1.645, 3.0),
                          (-0.09, 0.104, 1.882, 1.648, 2.8), (-0.15, 0.084, 1.842, 1.648, 2.6), (-0.2, 0.078, 1.8, 1.645, 2.4),
                          (-0.245, 0.082, 1.768, 1.64, 2.4), (-0.275, 0.078, 1.752, 1.645, 2.2)], mat="hide", seg=22, cap=0.5)
    minoan.hull("Muzzle", [(-0.205, 0.081, 1.778, 1.636, 2.4), (-0.255, 0.09, 1.766, 1.63, 2.4), (-0.294, 0.083, 1.752, 1.638, 2.2)],
                mat="muzzle", seg=20, cap=0.6)
    minoan.hull("Jaw", [(0.02, 0.085, 1.69, 1.62, 2.4), (-0.12, 0.072, 1.668, 1.612, 2.4), (-0.24, 0.066, 1.648, 1.618, 2.2)],
                mat="hide", seg=16, cap=0.5)
    # the dewlap under the jaw, down the throat
    minoan.hull("Dewlap", [(0.04, 0.05, 1.66, 1.57, 2.0), (-0.06, 0.04, 1.64, 1.6, 2.0), (-0.14, 0.02, 1.625, 1.612, 2.0)], mat="hide", seg=12,
                cap=0.5)
    for sx in (1.0, -1.0):
        ball("Nostril", (0.038 * sx, -0.291, 1.722), 0.017, "hide2", scale=(1.0, 0.45, 0.8), seg=10, outline=0)
        ball("Eye", (0.096 * sx, -0.105, 1.825), 0.015, "eye", seg=10, outline=0)
        sweep("Brow", [(0.065 * sx, -0.12, 1.858), (0.1 * sx, -0.11, 1.852), (0.118 * sx, -0.085, 1.84)], [(0.018, 0.01), (0.016, 0.01), 0.006],
              mat="hide", seg=8)
        # the ears: out to the sides, under the horns
        sweep("Ear", [(0.105 * sx, 0.015, 1.835), (0.16 * sx, 0.03, 1.822), (0.215 * sx, 0.04, 1.805)], [(0.024, 0.01), (0.03, 0.01), 0.0],
              mat="hide", seg=10, hint=(0, 0, 1))
        # the horns: out from the poll, forward and up - gold-banded at the root, gold-capped
        pts = [Vector(p) for p in ((0.095, 0.0, 1.885), (0.165, -0.005, 1.9), (0.245, -0.028, 1.925), (0.305, -0.075, 1.96),
                                   (0.328, -0.145, 2.0), (0.31, -0.215, 2.04), (0.27, -0.27, 2.075))]
        pts = [Vector((p.x * sx, p.y, p.z)) for p in pts]
        sweep("Horn", pts[:6], [0.044, 0.039, 0.033, 0.027, 0.021, 0.0165], mat="horn", seg=14, tip=False)
        d = (pts[5] - pts[4]).normalized()
        sweep("HornCap", [pts[5] - d * 0.035, pts[5], pts[5] + (pts[6] - pts[5]) * 0.5, pts[6]], [0.02, 0.019, 0.012, 0.0],
              mat="gold", seg=14)
        d0 = (pts[1] - pts[0]).normalized()
        tube("HornBand", pts[0] + d0 * 0.03, pts[0] + d0 * 0.06, 0.046, 0.044, mat="gold", seg=16, outline=0)
        tube("HornBand", pts[0] + d0 * 0.068, pts[0] + d0 * 0.078, 0.043, mat="gold", seg=16, outline=0)
    # a curl of dark hair on the poll, between the horns
    for k in range(5):
        a = (k - 2) * 0.03
        sweep("Forelock", [(a, -0.03, 1.9), (a * 1.1, -0.07, 1.902), (a * 1.2, -0.1, 1.885)], [(0.018, 0.01), (0.014, 0.008), 0.0],
              mat="hide2", seg=8, hint=(0, 0, 1))
    # the nose ring: bronze, through the septum
    c = Vector((0.0, -0.3, 1.668))
    ring = [c + Vector((math.sin(i / 14 * math.tau) * 0.034, 0.0, math.cos(i / 14 * math.tau) * 0.034)) for i in range(15)]
    sweep("NoseRing", ring, [0.0055] * len(ring), mat="bronze", seg=8, tip=False)
    minoan.grow("head", s=1.12, pivot=(0.0, 0.0, 1.64), skip=("Neck",))   # (a bull's head: big on its neck)


# ---------------------------------------------------------------- the arms

def arms(sx, sf):
    x = S.x * sx
    bone("pauldron" + sf)
    ball("Deltoid", (0.25 * sx, 0.0, 1.475), 0.1, "hide", scale=(0.82, 1.0, 1.02), seg=16, outline=0)
    bone("upper" + sf)
    loft("Upper", (x, 0.0, S.z - 0.02), (x, 0.0, EZ + 0.02),
         [(0, 0.085, 0.09), (0.45, 0.087, 0.1, 2.4, 0, 0.012), (0.8, 0.075, 0.085), (1, 0.066, 0.072)], mat="hide", seg=18)
    for z, r, h in ((1.385, 0.098, 0.036), (1.35, 0.096, 0.01)):
        tube("ArmBand", (x, 0.004, z), (x, 0.004, z - h), r, mat="bronze" if h > 0.02 else "gold", seg=18, outline=0)
    tube("ArmBandRim", (x, 0.004, 1.392), (x, 0.004, 1.384), 0.1, mat="gold", seg=18, outline=0)
    bone("fore" + sf)
    ball("Elbow", (x, 0.012, EZ), 0.068, "hide", seg=14, outline=0)
    loft("Fore", (x, 0.0, EZ - 0.01), (x, -0.004, WZ + 0.015), [(0, 0.07, 0.075), (0.3, 0.076, 0.08), (1, 0.05, 0.054)], mat="hide", seg=18)
    # the bracer: bronze round the forearm, gold rims, a spiral roundel on its outer side
    loft("Bracer", (x, -0.004, 1.11), (x, -0.004, 0.95), [(0, 0.078, 0.082), (1, 0.06, 0.063)], mat="bronze", seg=18)
    for z, r in ((1.112, 0.081), (0.952, 0.063)):
        tube("BracerRim", (x, -0.004, z + 0.006), (x, -0.004, z - 0.006), r + 0.004, mat="gold", seg=18, outline=0)
    m_spiral(roundel("BracerBoss", (x + 0.072 * sx, -0.004, 1.03), (sx, 0, 0), 0.028, [(0.8, 0), (1.0, 1)], ["gold", "bronze"], h=0.01,
                     seg=14), 0.021, "bronze", hand=sx, lift=0.003)
    bone("hand" + sf)
    box("Palm", (0.062, 0.098, 0.085), (x, -0.004, WZ - 0.035), mat="hide2", bevel=0.02, taper=(0.95, 1.0), outline=0)
    tube("Thumb", (x - 0.008 * sx, -0.045, WZ - 0.02), (x - 0.006 * sx, -0.075, WZ - 0.07), 0.017, 0.013, mat="hide2", seg=8, outline=0)
    bone("fingers" + sf)
    for k in range(4):
        y = -0.034 + k * 0.023
        tube("Finger", (x, y, WZ - 0.065), (x, y, WZ - 0.11), 0.0145, 0.013, mat="hide2", seg=8, outline=0)
        tube("Finger", (x, y, WZ - 0.11), (x - 0.004 * sx, y - 0.006, WZ - 0.148), 0.013, 0.011, mat="hide2", seg=8, outline=0)


# ---------------------------------------------------------------- the labrys (gear)

def labrys():
    """The great double axe, on its own bone in the right fist: a wrapped haft
    (gold bands, a gold pommel), a gold socket, two crescent bronze bits with gold
    spirals on both faces."""
    bone("labrys")
    g, a, b = GRIP, HAFT, BITS
    side = Vector((1, 0, 0))
    tube("AxeHaft", g - a * 0.22, g + a * 0.86, 0.017, 0.016, mat="axe_haft", seg=10, outline=0)
    for t, r in ((-0.15, 0.021), (0.1, 0.021), (0.55, 0.02)):
        tube("AxeBand", g + a * (t - 0.012), g + a * (t + 0.012), r, mat="axe_gold", seg=10, outline=0)
    ball("AxePommel", g - a * 0.235, 0.027, "axe_gold", seg=12, outline=0)
    ball("AxeFinial", g + a * 0.875, 0.022, "axe_gold", seg=10, outline=0)
    h = g + a * 0.72
    lathe("AxeSocket", h - a * 0.08, a, [(0.026, 0.0), (0.03, 0.01), (0.027, 0.08), (0.03, 0.15), (0.026, 0.16)], ["axe_gold"], seg=14)
    bit = [(0.02, -0.045), (0.08, -0.05), (0.15, -0.09), (0.2, -0.142), (0.232, -0.105), (0.248, -0.055), (0.253, 0.0), (0.248, 0.055),
           (0.232, 0.105), (0.2, 0.142), (0.15, 0.09), (0.08, 0.05), (0.02, 0.045)]
    for s in (1.0, -1.0):
        pts = [(u * s, v) for (u, v) in bit]
        slab("AxeBit", pts if s > 0 else pts[::-1], h, side, uhint=b, vhint=a, thick=0.016, mat="axe", bevel=0.006)
        for f in (1.0, -1.0):
            at = h + b * (0.165 * s) + side * (0.008 * f)
            m_spiral(flat(at, side * f, up=a), 0.05, "axe_gold", hand=s * f, lift=0.0025)


def build():
    materials()
    mirror(legs)
    body()
    head()
    mirror(arms)
    labrys()
