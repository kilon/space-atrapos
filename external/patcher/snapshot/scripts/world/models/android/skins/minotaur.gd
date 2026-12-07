extends RefCounted
## The Minotaur, the bull of the labyrinth (the boss of a Minoan labyrinth city) - the port of
## external/blender/automaton/minotaur.py: a huge, muscular bull-headed man - a bull's head on a great neck (a broad
## poll, a long face, a wide muzzle with a bronze ring through it, embers for eyes, ears out to the sides) and long
## horns sweeping out and forward, gold-capped and gold-banded at the root; a dark brown hide over heavy muscle (the
## pecs, the abs, the deltoids, biceps, quads and calves each a form of its own); dressed as the palace's: a red Minoan
## kilt with a blue hem and a pointed apron front and back (a gold lily on the front), a rolled leather belt bound in
## gold with spirals on its front, a gold pectoral on a chain, bronze arm bands and bracers (spiral roundels), bronze
## greaves with gold knee bosses, cloven hooves.
##
## Its labrys - the great double axe, bronze bits with gold spirals on a wrapped haft - is GEAR (art id
## "minotaur_labrys", an asset of its own: CosmosModels puts it on at run time): on a bone of its own ("labrys") held in
## the right fist.
##
## Over it all, armour of the palace's forges: Minoan in its lines, made like a machine - a polished bronze cuirass
## over the chest (a red lacquered panel on the belly, a blue-lit keel down its middle, a red-lit line under the pecs,
## gold rims) and a gunmetal backplate, gunmetal lames over the belly, great round bronze pauldrons (gold bands, a
## red-lit ring, spiral roundels on their ends), gunmetal plates on the upper arms, bronze vambraces (blue-lit lines)
## and elbow cops, gunmetal thigh plates and greaves with bronze shin guards and knee cops (red-lit lines), and a
## helm's frame on the head that leaves the bull's face its own. Its lit lines glow (the materials' "Glow").
##
## The makers it shares with the Minoan androids (slab, sweep, lathe, hull, at_y, grow, flat, roundel, the marks, and
## the loft that keeps its hard edges hard) are minoan.gd's - used through an instance of it on the same kit (`mn`).

const MINOAN := "res://scripts/world/models/android/skins/minoan.gd"

var k                       # the kit (kit.gd) of the build under way
var mn                      # minoan.gd on the same kit: its makers

const GUN_HAND_R := Vector3(0.0, -0.075, -0.03)
const GUN_HAND_L := Vector3(0.0, 0.26, -0.03)
const GUN_FOLD := {}
const POD := {}
const KNEE_Z := 0.99 - 0.45            # kit.HIP_Z - kit.THIGH (0.54)
const AZ := 0.99 - 0.45 - 0.43         # kit.ANKLE_Z (0.11)
const S := Vector3(0.235, 0.0, 1.50)   # kit.SHOULDER
const EZ := 1.50 - 0.30                # the elbow (1.20): S.z - kit.UPPER
const WZ := 1.50 - 0.30 - 0.27         # the wrist (0.93): EZ - kit.FORE

# The labrys: its own bone in the right fist (follows the hand: no solver) - its parts all on it, so the export makes
# it a gear of its own (GEAR). The grip (the fist's middle at rest), the haft's way (forward and up), the bits' way.
var GRIP := Vector3(-0.25, -0.01, 0.855)
var HAFT := Vector3(0.0, -cos(deg_to_rad(20)), sin(deg_to_rad(20)))
var BITS := Vector3(0.0, sin(deg_to_rad(20)), cos(deg_to_rad(20)))
var EXTRA_BONES := {
	"labrys": ["hand.R", GRIP, Vector3(0, -1, 0), Vector3(0, 0, 1), 0.3],
}
const GEAR := {"minotaur_labrys": ["labrys"]}

const SKULL := [[0.07, 0.075, 1.83, 1.665, 2.4], [0.03, 0.112, 1.895, 1.645, 2.8], [-0.03, 0.118, 1.905, 1.645, 3.0],
	[-0.09, 0.104, 1.882, 1.648, 2.8], [-0.15, 0.084, 1.842, 1.648, 2.6], [-0.2, 0.078, 1.8, 1.645, 2.4],
	[-0.245, 0.082, 1.768, 1.64, 2.4], [-0.275, 0.078, 1.752, 1.645, 2.2]]


func _use(kit) -> void:
	if kit != null:
		k = kit
	if mn == null or mn.k != k:
		mn = load(MINOAN).new()
		mn.k = k


func materials(kit = null) -> void:
	_use(kit)
	k.M.merge({
		"hide": k.mat_toon("MNT_Hide", "#3b2519"),
		"hide2": k.mat_toon("MNT_HideDark", "#1d130e"),
		"muzzle": k.mat_toon("MNT_MuzzleSkin", "#4a3b35"),
		"horn": k.mat_toon("MNT_HornBone", "#e4d8bf"),
		"hoof": k.mat_toon("MNT_HoofBone", "#1c1714"),
		"gold": k.mat_toon("MNT_Gold", "#e6b440"),
		"bronze": k.mat_toon("MNT_Bronze", "#b87a3e"),
		"cloth": k.mat_toon("MNT_Cloth", "#a3231b"),
		"cloth2": k.mat_toon("MNT_ClothHem", "#22457c"),
		"leather": k.mat_toon("MNT_Leather", "#4a2b19"),
		"enamel": k.mat_toon("MNT_BlueEnamel", "#2b5aa0"),
		"eye": k.mat_glow("MNT_Eye", "#ff5a14", 1.4),
		# the armour: polished bronze plates, gunmetal under-plates, red lacquer, lit lines (red, blue, gold)
		"plate": k.mat_toon("MNT_BronzePlate", "#a8703a"),
		"steel": k.mat_toon("MNT_GunSteel", "#3a4049"),
		"lacq": k.mat_toon("MNT_ArmorRed", "#8c1c16"),
		"glow_r": k.mat_glow("MNT_GlowRed", "#ff3a1e", 1.5),
		"glow_b": k.mat_glow("MNT_GlowBlue", "#38aaff", 1.5),
		"glow_g": k.mat_glow("MNT_GlowGold", "#ffc04a", 1.3),
		# the labrys (gear: its own materials)
		"axe": k.mat_toon("MNT_AxeBronze", "#c78d4c"),
		"axe_gold": k.mat_toon("MNT_AxeGold", "#ecbc4a"),
		"axe_haft": k.mat_toon("MNT_AxeHaft", "#5b2e1b"),
		"ink": k.mat_outline(),
	}, true)
	k.M["armor"] = k.M["hide"]       # (the kit's defaults, should a part not name its own)
	k.M["joint"] = k.M["hide2"]


# ---------------------------------------------------------------- the legs

func legs(sx: float, sf: String) -> void:
	var hx: float = k.HIP_X * sx
	var cx := 0.115 * sx                 # (the thigh's middle: a little out from the bone - the thighs clear of each other)
	k.bone("thigh" + sf)
	k.ball("Glute", Vector3(cx, 0.03, 0.99), 0.11, "hide", {"scale": Vector3(1.0, 1.05, 1.0), "seg": 16, "outline": 0})
	mn.loft("Thigh", Vector3(cx, 0.0, 1.0), Vector3(hx, 0.0, KNEE_Z + 0.02),
		[[0, 0.105, 0.115], [0.3, 0.11, 0.122, 2.4, 0, 0.012], [0.72, 0.09, 0.1, 2.4, 0, 0.006], [1, 0.07, 0.076]], {"mat": "hide", "seg": 18})
	# a gunmetal plate down the front of the thigh under the kilt, a gold-lit line across its foot
	var lt: Array = k.lofted("Thigh", sx)
	k.shell("ThighPlate", lt, 0.3, 0.84, -72, 72, sx, {"mat": "steel", "proud": 0.006, "thick": 0.009, "nu": 8, "nv": 5, "cut": 0.12})
	k.shell("ThighGlow", lt, 0.76, 0.775, -55, 55, sx, {"mat": "glow_g", "proud": 0.0145, "thick": 0.003, "bevel": 0.001, "nu": 6, "nv": 1})
	k.bone("shin" + sf)
	k.ball("Knee", Vector3(hx, -0.012, KNEE_Z), 0.074, "hide", {"seg": 14, "outline": 0})
	mn.loft("Shin", Vector3(hx, 0.0, KNEE_Z - 0.01), Vector3(hx, 0.012, AZ + 0.03),
		[[0, 0.07, 0.074], [0.28, 0.078, 0.094, 2.4, 0, -0.024], [0.62, 0.062, 0.07, 2.4, 0, -0.008], [1, 0.047, 0.05]], {"mat": "hide", "seg": 18})
	var lf: Array = k.lofted("Shin", sx)
	# the greave: gunmetal round the shin, a bronze guard down its front, a red-lit line down that
	k.shell("Greave", lf, 0.14, 0.92, -100, 100, sx, {"mat": "steel", "proud": 0.004, "thick": 0.008, "nu": 10, "nv": 6, "cut": 0.1})
	k.shell("ShinGuard", lf, 0.2, 0.9, -40, 40, sx, {"mat": "plate", "proud": 0.012, "thick": 0.008, "nu": 6, "nv": 6, "cut": 0.12})
	k.shell("ShinGlow", lf, 0.3, 0.84, -2.5, 2.5, sx, {"mat": "glow_r", "proud": 0.0195, "thick": 0.003, "bevel": 0.001, "nu": 1, "nv": 6})
	# the knee cop: a bronze dome over the knee, the spiral boss on its crown
	var kc := Vector3(hx, -0.07, KNEE_Z + 0.005)
	var kn := Vector3(0.12 * sx, -1.0, 0.1).normalized()
	mn.lathe("KneeCop", kc, kn, [[0.0, 0.03], [0.042, 0.024], [0.066, 0.004], [0.068, -0.025]], ["plate"], {"seg": 16})
	var p := kc + kn * 0.024
	var n := kn
	mn.m_spiral(mn.roundel("KneeBoss", p, n, 0.034, [[0.8, 0], [1.0, 1]], ["gold", "bronze"], {"h": 0.012, "seg": 16}), 0.026, "bronze",
		{"hand": sx, "lift": 0.003})
	k.bone("foot" + sf)
	k.tube("Ankle", Vector3(hx, 0.01, AZ + 0.05), Vector3(hx, -0.01, 0.045), 0.05, 0.055, {"mat": "hide2", "seg": 14, "outline": 0})
	k.tube("Anklet", Vector3(hx, 0.008, AZ + 0.035), Vector3(hx, 0.006, AZ + 0.012), 0.056, {"mat": "gold", "seg": 16, "outline": 0})
	for kk in [-1.0, 1.0]:               # (the cloven hoof: two toes)
		k.box("Hoof", Vector3(0.048, 0.12, 0.075), Vector3(hx + kk * 0.027, -0.075, 0.038), {"mat": "hoof", "taper": [[1.0, 1.0], [0.8, 0.75]],
			"bevel": 0.012, "outline": 0})


# ---------------------------------------------------------------- the body

func body() -> void:
	k.bone("pelvis")
	mn.loft("Hips", Vector3(0, 0.015, 0.9), Vector3(0, 0.015, 1.12), [[0, 0.16, 0.12], [0.6, 0.185, 0.13], [1, 0.168, 0.125]], {"mat": "hide", "seg": 20})
	# the kilt: a wrap from the belt, flaring, a blue hem
	mn.loft("Kilt", Vector3(0, 0.01, 1.09), Vector3(0, 0.01, 0.875), [[0, 0.178, 0.135, 2.6], [0.5, 0.2, 0.15, 2.4], [1, 0.222, 0.165, 2.3]],
		{"mat": "cloth", "seg": 24})
	mn.loft("KiltHem", Vector3(0, 0.01, 0.9), Vector3(0, 0.01, 0.865), [[0, 0.224, 0.167, 2.3], [1, 0.228, 0.17, 2.3]], {"mat": "cloth2", "seg": 24})
	# the aprons, front and back: pointed, the front one with a lily
	var apron := [[-0.085, 0.0], [0.085, 0.0], [0.07, -0.2], [0.0, -0.29], [-0.07, -0.2]]
	for fy in [-1.0, 1.0]:
		var at := Vector3(0, 0.15 * fy, 1.06)
		mn.slab("Apron", apron, at, Vector3(0, fy, 0.2), {"thick": 0.012, "mat": "cloth", "bevel": 0.003})
		var rim := [[-0.088, 0.003], [0.088, 0.003], [0.073, -0.203], [0.0, -0.296], [-0.073, -0.203]]
		mn.slab("ApronHem", rim, at - Vector3(0, 0.003 * fy, 0), Vector3(0, fy, 0.2), {"thick": 0.01, "mat": "cloth2", "bevel": 0.002})
	mn.m_lily(mn.flat(Vector3(0, -0.179, 0.945), Vector3(0, -1, 0.2)), 0.058, {"mat": "gold", "mat2": "enamel", "lift": 0.003})
	# the belt: rolled leather, bound in gold, spirals on its front
	mn.loft("Belt", Vector3(0, 0.012, 1.075), Vector3(0, 0.012, 1.15), [[0, 0.176, 0.136, 2.6], [1, 0.172, 0.134, 2.6]], {"mat": "leather", "seg": 24})
	for z in [1.072, 1.145]:
		mn.loft("BeltRoll", Vector3(0, 0.012, z - 0.008), Vector3(0, 0.012, z + 0.008),
			[[0, 0.181, 0.14, 2.6], [0.5, 0.185, 0.144, 2.6], [1, 0.181, 0.14, 2.6]], {"mat": "gold", "seg": 24})
	var xs := [-0.07, 0.0, 0.07]
	for kk in xs.size():
		var x: float = xs[kk]
		var y := -0.136 * pow(1.0 - pow(absf(x / 0.176), 2.6), 1 / 2.6) - 0.002
		mn.m_spiral(mn.flat(Vector3(x, y, 1.109), Vector3(x * 0.9, -1, 0)), 0.021, "gold", {"hand": 1.0 if kk != 0 else -1.0, "lift": 0.003})

	k.bone("spine")
	mn.loft("Belly", Vector3(0, 0.01, 1.06), Vector3(0, 0.01, 1.32), [[0, 0.165, 0.125], [0.5, 0.17, 0.128], [1, 0.18, 0.135]], {"mat": "hide", "seg": 20})
	for z in [1.15, 1.205, 1.26]:          # (the abs: three rows)
		for sx in [1.0, -1.0]:
			k.ball("Abs", Vector3(0.036 * sx, -0.112, z), 0.032, "hide", {"scale": Vector3(1.0, 0.3, 0.78), "seg": 10, "outline": 0})
	# the faulds: two gunmetal lames round the belly between the belt and the cuirass, a red-lit line between them
	var lb: Array = k.lofted("Belly")
	var lames := [[0.37, 0.54], [0.53, 0.72]]
	for kk in lames.size():
		var t0: float = lames[kk][0]
		var t1: float = lames[kk][1]
		k.shell("Fauld", lb, t0, t1, -96, 96, {"mat": "steel", "proud": 0.012 + 0.004 * kk, "thick": 0.008, "nu": 12, "nv": 2})
		k.shell("Fauld", lb, t0, t1, 96, 264, {"mat": "steel", "proud": 0.012 + 0.004 * kk, "thick": 0.008, "nu": 12, "nv": 2})
	k.shell("FauldGlow", lb, 0.535, 0.55, -80, 80, {"mat": "glow_r", "proud": 0.022, "thick": 0.003, "bevel": 0.001, "nu": 10, "nv": 1})

	k.bone("chest")
	# a great chest, the lats narrowing it under the arms; the pecs; the traps' hump up to the neck
	mn.loft("Chest", Vector3(0, 0.015, 1.24), Vector3(0, 0.02, 1.62), [[0, 0.178, 0.135], [0.35, 0.185, 0.15], [0.7, 0.21, 0.16], [1, 0.18, 0.135]],
		{"mat": "hide", "seg": 22, "cap": 0.4})
	for sx in [1.0, -1.0]:
		k.ball("Pec", Vector3(0.088 * sx, -0.122, 1.475), 0.098, "hide", {"scale": Vector3(1.05, 0.46, 0.7), "seg": 16, "outline": 0})
		k.ball("Lat", Vector3(0.15 * sx, 0.04, 1.38), 0.09, "hide", {"scale": Vector3(0.6, 1.0, 1.3), "seg": 12, "outline": 0})
	mn.loft("Traps", Vector3(0, 0.03, 1.52), Vector3(0, 0.035, 1.71), [[0, 0.2, 0.11, 2.4], [0.55, 0.15, 0.1, 2.4], [1, 0.09, 0.085, 2.2]],
		{"mat": "hide", "seg": 20})
	# the pectoral: a gold collar over the chest, its beads of blue enamel; a rosette on a chain below it
	var lf: Array = k.lofted("Chest")
	k.shell("Collar", lf, 0.83, 0.97, -78, 78, {"mat": "gold", "proud": 0.004, "thick": 0.006, "nu": 10, "nv": 3, "cut": 0.0})
	for c in range(-66, 67, 12):
		var pn: Array = k.surf(lf, 0.82, k.way(c))
		k.ball("Bead", pn[0] + pn[1] * 0.008, 0.011, "enamel", {"seg": 8, "outline": 0})
	# the cuirass: a polished bronze plate over the chest (standing off it - over the pecs), a gunmetal one on the
	# back; a red lacquered panel on the belly, a blue-lit keel down the middle, a red-lit line under the pecs, gold rims
	var CP := 0.04
	k.shell("Cuirass", lf, 0.0, 0.78, -90, 90, {"mat": "plate", "proud": CP, "thick": 0.012, "nu": 14, "nv": 8, "cut": 0.06})
	k.shell("Backplate", lf, 0.0, 0.8, 92, 268, {"mat": "steel", "proud": 0.03, "thick": 0.012, "nu": 12, "nv": 6, "cut": 0.06})
	var top := CP + 0.012
	for sx in [1.0, -1.0]:   # (the breast: two plates standing a little further out over the pecs)
		k.shell("CuirassPec", lf, 0.46, 0.72, 13 * sx, 70 * sx, {"mat": "plate", "proud": top - 0.004, "thick": 0.012, "nu": 6, "nv": 4, "cut": 0.2})
	k.shell("CuirassPanel", lf, 0.07, 0.34, -36, 36, {"mat": "lacq", "proud": top - 0.003, "thick": 0.005, "bevel": 0.002, "nu": 6, "nv": 3, "cut": 0.18})
	k.shell("CuirassRim", lf, 0.735, 0.775, -86, 86, {"mat": "gold", "proud": top - 0.003, "thick": 0.005, "bevel": 0.002, "nu": 16, "nv": 1})
	k.shell("CuirassRim", lf, 0.005, 0.045, -86, 86, {"mat": "gold", "proud": top - 0.003, "thick": 0.005, "bevel": 0.002, "nu": 16, "nv": 1})
	k.shell("CuirassGlow", lf, 0.385, 0.4, -72, 72, {"mat": "glow_r", "proud": top - 0.002, "thick": 0.0045, "bevel": 0.001, "nu": 14, "nv": 1})
	k.shell("CuirassKeel", lf, 0.36, 0.72, -2.2, 2.2, {"mat": "glow_b", "proud": top - 0.002, "thick": 0.0045, "bevel": 0.001, "nu": 1, "nv": 6})
	k.shell("BackGlow", lf, 0.1, 0.74, 178, 182, {"mat": "glow_b", "proud": 0.04, "thick": 0.004, "bevel": 0.001, "nu": 1, "nv": 6})
	# (the rosette on the cuirass's breast now, its chain from the collar over the plate's top)
	var rpn: Array = k.surf(lf, 0.47, k.way(0))
	var rn: Vector3 = rpn[1]
	var rp: Vector3 = rpn[0] + rn * (top - 0.004)
	for sx in [1.0, -1.0]:
		mn.sweep("Chain", [Vector3(0.1 * sx, -0.135, 1.585), Vector3(0.075 * sx, -0.19, 1.54), Vector3(0.03 * sx, rp.y - 0.008, rp.z + 0.05),
			Vector3(0.0, rp.y - 0.008, rp.z + 0.035)], [0.005, 0.005, 0.005, 0.005], {"mat": "gold", "seg": 6, "tip": false})
	mn.m_spiral(mn.roundel("Rosette", rp, Vector3(0, -1, 0.15), 0.045, [[0.78, 0], [0.9, 1], [1.0, 0]], ["gold", "enamel"], {"h": 0.012,
		"seg": 18}), 0.034, "enamel", {"lift": 0.003})


# ---------------------------------------------------------------- the head

func head() -> void:
	k.bone("head")
	k.tube("Neck", Vector3(0, 0.03, 1.56), Vector3(0, -0.04, 1.74), 0.125, 0.105, {"mat": "hide", "seg": 18, "outline": 0})
	# the skull and the long face: broad and flat on top between the horns, down to a wide muzzle
	mn.hull("Skull", SKULL, {"mat": "hide", "seg": 22, "cap": 0.5})
	mn.hull("Muzzle", [[-0.205, 0.081, 1.778, 1.636, 2.4], [-0.255, 0.09, 1.766, 1.63, 2.4], [-0.294, 0.083, 1.752, 1.638, 2.2]],
		{"mat": "muzzle", "seg": 20, "cap": 0.6})
	mn.hull("Jaw", [[0.02, 0.085, 1.69, 1.62, 2.4], [-0.12, 0.072, 1.668, 1.612, 2.4], [-0.24, 0.066, 1.648, 1.618, 2.2]],
		{"mat": "hide", "seg": 16, "cap": 0.5})
	# the dewlap under the jaw, down the throat
	mn.hull("Dewlap", [[0.04, 0.05, 1.66, 1.57, 2.0], [-0.06, 0.04, 1.64, 1.6, 2.0], [-0.14, 0.02, 1.625, 1.612, 2.0]], {"mat": "hide", "seg": 12,
		"cap": 0.5})
	for sx in [1.0, -1.0]:
		k.ball("Nostril", Vector3(0.038 * sx, -0.291, 1.722), 0.017, "hide2", {"scale": Vector3(1.0, 0.45, 0.8), "seg": 10, "outline": 0})
		k.ball("Eye", Vector3(0.096 * sx, -0.105, 1.825), 0.015, "eye", {"seg": 10, "outline": 0})
		mn.sweep("Brow", [Vector3(0.065 * sx, -0.12, 1.858), Vector3(0.1 * sx, -0.11, 1.852), Vector3(0.118 * sx, -0.085, 1.84)],
			[[0.018, 0.01], [0.016, 0.01], 0.006], {"mat": "hide", "seg": 8})
		# the ears: out to the sides, under the horns
		mn.sweep("Ear", [Vector3(0.105 * sx, 0.015, 1.835), Vector3(0.16 * sx, 0.03, 1.822), Vector3(0.215 * sx, 0.04, 1.805)],
			[[0.024, 0.01], [0.03, 0.01], 0.0], {"mat": "hide", "seg": 10, "hint": Vector3(0, 0, 1)})
		# the horns: out from the poll, forward and up - gold-banded at the root, gold-capped
		var pts: Array = []
		for q in [Vector3(0.095, 0.0, 1.885), Vector3(0.165, -0.005, 1.9), Vector3(0.245, -0.028, 1.925), Vector3(0.305, -0.075, 1.96),
				Vector3(0.328, -0.145, 2.0), Vector3(0.31, -0.215, 2.04), Vector3(0.27, -0.27, 2.075)]:
			pts.append(Vector3(q.x * sx, q.y, q.z))
		mn.sweep("Horn", pts.slice(0, 6), [0.044, 0.039, 0.033, 0.027, 0.021, 0.0165], {"mat": "horn", "seg": 14, "tip": false})
		var d: Vector3 = (pts[5] - pts[4]).normalized()
		mn.sweep("HornCap", [pts[5] - d * 0.035, pts[5], pts[5] + (pts[6] - pts[5]) * 0.5, pts[6]], [0.02, 0.019, 0.012, 0.0],
			{"mat": "gold", "seg": 14})
		var d0: Vector3 = (pts[1] - pts[0]).normalized()
		k.tube("HornBand", pts[0] + d0 * 0.03, pts[0] + d0 * 0.06, 0.046, 0.044, {"mat": "gold", "seg": 16, "outline": 0})
		k.tube("HornBand", pts[0] + d0 * 0.068, pts[0] + d0 * 0.078, 0.043, {"mat": "gold", "seg": 16, "outline": 0})
	# a curl of dark hair on the poll, between the horns
	for kk in 5:
		var a := (kk - 2) * 0.03
		mn.sweep("Forelock", [Vector3(a, -0.03, 1.9), Vector3(a * 1.1, -0.07, 1.902), Vector3(a * 1.2, -0.1, 1.885)],
			[[0.018, 0.01], [0.014, 0.008], 0.0], {"mat": "hide2", "seg": 8, "hint": Vector3(0, 0, 1)})
	# the nose ring: bronze, through the septum
	var c := Vector3(0.0, -0.3, 1.668)
	var ring: Array = []
	var rad: Array = []
	for i in 15:
		ring.append(c + Vector3(sin(i / 14.0 * TAU) * 0.034, 0.0, cos(i / 14.0 * TAU) * 0.034))
		rad.append(0.0055)
	mn.sweep("NoseRing", ring, rad, {"mat": "bronze", "seg": 8, "tip": false})
	helm()
	mn.grow("head", {"s": 1.12, "pivot": Vector3(0.0, 0.0, 1.64), "skip": ["Neck"]})   # (a bull's head: big on its neck)


## The skull's top at (x, y): its stations' superellipse.
func _skull_top(x: float, y: float) -> float:
	var wtb: Array = mn.at_y(SKULL, y)
	var w: float = wtb[0]
	var zt: float = wtb[1]
	var zb: float = wtb[2]
	var h := (zt - zb) * 0.5
	var f := minf(0.999, absf(x) / w)
	return (zt + zb) * 0.5 + h * pow(1.0 - pow(f, 2.8), 1 / 2.8)


## A helm's frame that leaves the bull its face: a gold crown across the poll in front of the horns' roots (a red-lit
## gem in its middle, blue ones either side), a bronze chamfron down the face in lames (a blue-lit line down them),
## gunmetal cheek plates under the eyes (a red-lit line along each).
func helm() -> void:
	var y := -0.052
	var pts: Array = []
	for x in [0.112, 0.1, 0.075, 0.04, 0.0, -0.04, -0.075, -0.1, -0.112]:
		pts.append(Vector3(x, y, _skull_top(x, y) + 0.004))
	pts[0] = pts[0] - Vector3(0, 0, 0.008)
	pts[pts.size() - 1] = pts[pts.size() - 1] - Vector3(0, 0, 0.008)
	var rads: Array = []
	for _p in pts:
		rads.append([0.016, 0.008])
	mn.sweep("HelmCrown", pts, rads, {"mat": "gold", "seg": 10, "hint": Vector3(0, 0, 1), "tip": false})
	k.ball("CrownGem", Vector3(0.0, y - 0.012, _skull_top(0.0, y) + 0.016), 0.012, "glow_r", {"seg": 10, "outline": 0})
	for sx in [1.0, -1.0]:
		k.ball("CrownGem", Vector3(0.058 * sx, y - 0.01, _skull_top(0.058, y) + 0.013), 0.008, "glow_b", {"seg": 8, "outline": 0})
	# the chamfron: lames down the face, each a little narrower, the last pointed
	var lames := [[-0.074, -0.126, 0.06, 0.053, false], [-0.132, -0.19, 0.05, 0.036, true]]
	for lm in lames:
		var y0: float = lm[0]
		var y1: float = lm[1]
		var w0: float = lm[2]
		var w1: float = lm[3]
		var point: bool = lm[4]
		var z0 := _skull_top(0.0, y0)
		var z1 := _skull_top(0.0, y1)
		var d := Vector3(0.0, y1 - y0, z1 - z0)
		var L := d.length()
		d = d.normalized()
		var nrm := Vector3(0.0, -d.z, d.y)
		if nrm.z < 0:
			nrm = -nrm
		var mid := Vector3(0.0, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
		# (the top line between the stations bows up a little: lifted clear of it)
		mid.z = maxf(mid.z, _skull_top(0.0, mid.y))
		var out: Array = [[-w0, L * 0.5], [w0, L * 0.5], [w1, -L * 0.5 + (0.012 if point else 0.0)]]
		if point:
			out.append([0.0, -L * 0.5 - 0.01])
		out.append([-w1, -L * 0.5 + (0.012 if point else 0.0)])
		var at := mid + nrm * 0.011
		mn.slab("Chamfron", out, at, nrm, {"uhint": Vector3(1, 0, 0), "vhint": Vector3(0, 1, 0.5), "thick": 0.012, "mat": "plate", "bevel": 0.004})
		mn.slab("ChamfronGlow", [[-0.004, L * 0.42], [0.004, L * 0.42], [0.004, -L * 0.42], [-0.004, -L * 0.42]], at, nrm,
			{"uhint": Vector3(1, 0, 0), "vhint": Vector3(0, 1, 0.5), "thick": 0.004, "mat": "glow_b", "bevel": 0.0, "off": Vector3(0, 0, 0.007)})
	# the cheek plates: under the eyes, on the long face's sides
	for sx in [1.0, -1.0]:
		var at := Vector3(0.083 * sx, -0.165, 1.748)
		var nrm := Vector3(sx, -0.12, 0.18).normalized()
		var cheek := [[-0.045, 0.026], [0.042, 0.022], [0.05, -0.006], [0.03, -0.03], [-0.04, -0.026]]
		var cp: Array = []
		for uv in cheek:
			cp.append([uv[0] * -sx, uv[1]])
		mn.slab("CheekPlate", cp, at, nrm, {"uhint": Vector3(0, -1, 0), "thick": 0.012, "mat": "steel", "bevel": 0.004})
		mn.slab("CheekGlow", [[-0.036 * -sx, 0.003], [0.036 * -sx, 0.001], [0.036 * -sx, -0.004], [-0.036 * -sx, -0.002]], at, nrm,
			{"uhint": Vector3(0, -1, 0), "thick": 0.004, "mat": "glow_r", "bevel": 0.0, "off": Vector3(0, 0, 0.007)})


# ---------------------------------------------------------------- the arms

func arms(sx: float, sf: String) -> void:
	var x := S.x * sx
	k.bone("pauldron" + sf)
	k.ball("Deltoid", Vector3(0.25 * sx, 0.0, 1.475), 0.1, "hide", {"scale": Vector3(0.82, 1.0, 1.02), "seg": 16, "outline": 0})
	# the pauldron: great and round over the shoulder, polished bronze - a gold band round its root, a red-lit
	# ring further out, a spiral roundel on its end
	var p1 := Vector3(x - 0.01 * sx, 0.0, 1.51)
	var p2 := Vector3(x + 0.14 * sx, 0.0, 1.485)
	mn.loft("Pauldron", p1, p2, [[0, 0.098, 0.088, 2.6], [0.3, 0.126, 0.116, 2.6], [0.75, 0.132, 0.122, 2.6], [1, 0.11, 0.1, 2.6]],
		{"mat": "plate", "front": Vector3(0, 0, 1), "cap": 0.35, "seg": 22})
	var ax := (p2 - p1).normalized()
	for band in [[0.12, [0.114, 0.104], "gold", 0.022], [0.62, [0.136, 0.126], "glow_r", 0.01]]:
		var t: float = band[0]
		var a: float = band[1][0]
		var b: float = band[1][1]
		var m: String = band[2]
		var L: float = band[3]
		var c := p1 + (p2 - p1) * t
		mn.loft("PauldronBand" if m == "gold" else "PauldronGlow", c - ax * L * 0.5, c + ax * L * 0.5, [[0, a, b, 2.6], [1, a, b, 2.6]],
			{"mat": m, "front": Vector3(0, 0, 1), "seg": 22})
	var end := p2 + ax * 0.026
	mn.m_spiral(mn.roundel("PauldronBoss", end, ax, 0.054, [[0.72, 0], [0.86, 1], [1.0, 0]], ["gold", "enamel"], {"h": 0.014, "seg": 18}), 0.045,
		"enamel", {"hand": sx, "lift": 0.003})
	k.bone("upper" + sf)
	mn.loft("Upper", Vector3(x, 0.0, S.z - 0.02), Vector3(x, 0.0, EZ + 0.02),
		[[0, 0.085, 0.09], [0.45, 0.087, 0.1, 2.4, 0, 0.012], [0.8, 0.075, 0.085], [1, 0.066, 0.072]], {"mat": "hide", "seg": 18})
	for zrh in [[1.385, 0.098, 0.036], [1.35, 0.096, 0.01]]:
		var z: float = zrh[0]
		var h: float = zrh[2]
		k.tube("ArmBand", Vector3(x, 0.004, z), Vector3(x, 0.004, z - h), zrh[1], {"mat": "bronze" if h > 0.02 else "gold", "seg": 18, "outline": 0})
	k.tube("ArmBandRim", Vector3(x, 0.004, 1.392), Vector3(x, 0.004, 1.384), 0.1, {"mat": "gold", "seg": 18, "outline": 0})
	var lu: Array = k.lofted("Upper", sx)
	k.shell("UpperPlate", lu, 0.52, 0.92, 25, 155, sx, {"mat": "steel", "proud": 0.006, "thick": 0.008, "nu": 8, "nv": 4, "cut": 0.14})
	k.shell("UpperGlow", lu, 0.58, 0.86, 88, 92, sx, {"mat": "glow_b", "proud": 0.0135, "thick": 0.003, "bevel": 0.001, "nu": 1, "nv": 4})
	k.bone("fore" + sf)
	k.ball("Elbow", Vector3(x, 0.012, EZ), 0.068, "hide", {"seg": 14, "outline": 0})
	mn.loft("Fore", Vector3(x, 0.0, EZ - 0.01), Vector3(x, -0.004, WZ + 0.015), [[0, 0.07, 0.075], [0.3, 0.076, 0.08], [1, 0.05, 0.054]],
		{"mat": "hide", "seg": 18})
	# the bracer - a vambrace now: polished bronze from the elbow to the wrist, gold rims, blue-lit lines along its
	# outside, a spiral roundel on it; a bronze cop over the elbow
	mn.loft("Bracer", Vector3(x, -0.004, 1.16), Vector3(x, -0.004, 0.95), [[0, 0.083, 0.088], [0.4, 0.088, 0.092], [1, 0.064, 0.068]],
		{"mat": "plate", "seg": 18})
	for zr in [[1.162, 0.088], [0.952, 0.068]]:
		var z: float = zr[0]
		var r: float = zr[1]
		k.tube("BracerRim", Vector3(x, -0.004, z + 0.006), Vector3(x, -0.004, z - 0.006), r + 0.004, {"mat": "gold", "seg": 18, "outline": 0})
	var lv: Array = k.lofted("Bracer", sx)
	for c in [70.0, 110.0]:
		k.shell("BracerGlow", lv, 0.1, 0.86, c - 2.5, c + 2.5, sx, {"mat": "glow_b", "proud": 0.0, "thick": 0.003, "bevel": 0.001, "nu": 1, "nv": 5})
	var bpn: Array = k.surf(lv, 0.45, k.way(90, sx))
	mn.m_spiral(mn.roundel("BracerBoss", bpn[0], bpn[1], 0.028, [[0.8, 0], [1.0, 1]], ["gold", "bronze"], {"h": 0.01, "seg": 14}), 0.021, "bronze",
		{"hand": sx, "lift": 0.003})
	mn.lathe("ElbowCop", Vector3(x, 0.055, EZ), Vector3(0, 1, 0), [[0.0, 0.034], [0.04, 0.027], [0.062, 0.006], [0.064, -0.02]], ["plate"], {"seg": 14})
	k.bone("hand" + sf)
	k.box("Palm", Vector3(0.062, 0.098, 0.085), Vector3(x, -0.004, WZ - 0.035), {"mat": "hide2", "bevel": 0.02, "taper": [0.95, 1.0], "outline": 0})
	k.tube("Thumb", Vector3(x - 0.008 * sx, -0.045, WZ - 0.02), Vector3(x - 0.006 * sx, -0.075, WZ - 0.07), 0.017, 0.013,
		{"mat": "hide2", "seg": 8, "outline": 0})
	k.bone("fingers" + sf)
	for kk in 4:
		var y := -0.034 + kk * 0.023
		k.tube("Finger", Vector3(x, y, WZ - 0.065), Vector3(x, y, WZ - 0.11), 0.0145, 0.013, {"mat": "hide2", "seg": 8, "outline": 0})
		k.tube("Finger", Vector3(x, y, WZ - 0.11), Vector3(x - 0.004 * sx, y - 0.006, WZ - 0.148), 0.013, 0.011, {"mat": "hide2", "seg": 8, "outline": 0})


# ---------------------------------------------------------------- the labrys (gear)

## The great double axe, on its own bone in the right fist: a wrapped haft (gold bands, a gold pommel), a gold socket,
## two crescent bronze bits with gold spirals on both faces.
func labrys() -> void:
	k.bone("labrys")
	var g := GRIP
	var a := HAFT
	var b := BITS
	var side := Vector3(1, 0, 0)
	k.tube("AxeHaft", g - a * 0.22, g + a * 0.86, 0.017, 0.016, {"mat": "axe_haft", "seg": 10, "outline": 0})
	for tr in [[-0.15, 0.021], [0.1, 0.021], [0.55, 0.02]]:
		var t: float = tr[0]
		k.tube("AxeBand", g + a * (t - 0.012), g + a * (t + 0.012), tr[1], {"mat": "axe_gold", "seg": 10, "outline": 0})
	k.ball("AxePommel", g - a * 0.235, 0.027, "axe_gold", {"seg": 12, "outline": 0})
	k.ball("AxeFinial", g + a * 0.875, 0.022, "axe_gold", {"seg": 10, "outline": 0})
	var h := g + a * 0.72
	mn.lathe("AxeSocket", h - a * 0.08, a, [[0.026, 0.0], [0.03, 0.01], [0.027, 0.08], [0.03, 0.15], [0.026, 0.16]], ["axe_gold"], {"seg": 14})
	var bit := [[0.02, -0.045], [0.08, -0.05], [0.15, -0.09], [0.2, -0.142], [0.232, -0.105], [0.248, -0.055], [0.253, 0.0], [0.248, 0.055],
		[0.232, 0.105], [0.2, 0.142], [0.15, 0.09], [0.08, 0.05], [0.02, 0.045]]
	for s in [1.0, -1.0]:
		var pts: Array = []
		for uv in bit:
			pts.append([uv[0] * s, uv[1]])
		if s < 0:
			pts.reverse()
		mn.slab("AxeBit", pts, h, side, {"uhint": b, "vhint": a, "thick": 0.016, "mat": "axe", "bevel": 0.006})
		for f in [1.0, -1.0]:
			var at: Vector3 = h + b * (0.165 * s) + side * (0.008 * f)
			mn.m_spiral(mn.flat(at, side * f, a), 0.05, "axe_gold", {"hand": s * f, "lift": 0.0025})


func build(kit = null) -> void:
	_use(kit)
	materials()
	k.mirror(legs)
	body()
	head()
	k.mirror(arms)
	labrys()
