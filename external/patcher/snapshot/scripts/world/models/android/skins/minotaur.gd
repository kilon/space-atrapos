extends RefCounted
## The Minotaur, the bull of the labyrinth (the boss of a Minoan labyrinth city), after its picture
## (external/images/minotaur/minotaur.png): a huge muscled body of dusk-blue hide, a bull's head deep in a shaggy
## plum-dark mane, two ringed ivory horns curling out and up; a gold mask over its brow with a great blue stone, a tall
## red and gold crown behind it, red burning eyes; behind its head a gold ring with the night sky in it, spiked like the
## sun; gold shoulder plates with the labyrinth in red and cream, gold bracers with blue stones, gold greaves, hooves
## shod in gold, a red loincloth bordered with the meander, a torn red cape.
##
## Its muscles, mane and horns: flesh_body.gd. The makers it shares with the Minoan androids (strokes, the meander's
## key, the apron's cloth and how it hangs, the cape's bone) are minoan.gd's and people_body.gd's - used through an
## instance on the same kit (`mn`).
##
## Its labrys is a weapon of its own (gear "minotaur_labrys": weapons/minotaur_labrys.gd; CosmosModels puts it on at run
## time): held on a bone of the Minotaur's ("labrys", in the right fist), its socket.

const MINOAN := "res://scripts/world/models/android/skins/minoan.gd"

var k                       # the kit (kit.gd) of the build under way
var mn                      # minoan.gd on the same kit: its makers

const GUN_HAND_R := Vector3(0.0, -0.075, -0.03)
const GUN_HAND_L := Vector3(0.0, 0.26, -0.03)
const GUN_FOLD := {}
const POD := {}
const KNEE_Z := 0.99 - 0.45            # kit.HIP_Z - kit.THIGH (0.54)
const AZ := 0.99 - 0.45 - 0.43         # kit.ANKLE_Z (0.11)
const FleshBody := preload("res://scripts/world/models/android/skins/flesh_body.gd")
const PeopleBody := preload("res://scripts/world/models/android/skins/people_body.gd")
const F := preload("res://scripts/world/models/android/skins/aut_forms.gd")
const X := Vector3(1, 0, 0)
const Y := Vector3(0, 1, 0)
const Z := Vector3(0, 0, 1)

# The labrys's socket: a bone in the right fist (follows the hand: no solver) - the weapon (weapons/minotaur_labrys.gd)
# is put on it at run time. The grip (the fist's middle at rest), the haft's way (forward and up), the bits' way.
var GRIP := Vector3(-0.25, -0.01, 0.855)
var HAFT := Vector3(0.0, -cos(deg_to_rad(20)), sin(deg_to_rad(20)))
var BITS := Vector3(0.0, sin(deg_to_rad(20)), cos(deg_to_rad(20)))
var EXTRA_BONES := {
	"labrys": ["hand.R", GRIP, Vector3(0, -1, 0), Vector3(0, 0, 1), 0.3],
	"coat.B": ["pelvis", Vector3(0.0, 0.14, 1.52), Vector3(0, 0, -1), Vector3(0, -1, 0), 1.2],      # (the cape: minoan.gd's)
}

func _use(kit) -> void:
	if kit != null:
		k = kit
	if mn == null or mn.k != k:
		mn = load(MINOAN).new()
		mn.k = k


## The cape hangs as the Minoans' does; the labrys's socket goes with the fist.
func tail_solver(name: String, P: Dictionary, mats: Dictionary, rig) -> Transform3D:
	if name != "coat.B":
		return (mats["hand.R"] as Transform3D) * ((rig.REST["hand.R"] as Transform3D).affine_inverse() * (rig.REST[name] as Transform3D))
	if mn == null:
		mn = load(MINOAN).new()
	return mn.tail_solver(name, P, mats, rig)


func merged(kit, made: Array) -> void:
	mn.merged(kit, made)


func materials(kit = null) -> void:
	_use(kit)
	k.M.merge({
		"hide": k.mat_toon("MNT_Hide", "#343859"),
		"hide2": k.mat_toon("MNT_HideDark", "#171a2c"),
		"muzzle": k.mat_toon("MNT_MuzzleSkin", "#41466a"),
		"mane": k.mat_toon("MNT_ManeHide", "#2c1026"),
		"mane2": k.mat_toon("MNT_ManeHideDark", "#170816"),
		"horn": k.mat_toon("MNT_HornBone", "#cdb48f"),
		"hoof": k.mat_toon("MNT_HoofBone", "#1b1a26"),
		"claw": k.mat_toon("MNT_ClawBone", "#8088a8"),
		"gold": k.mat_toon("MNT_Gold", "#c98a26"),
		"bronze": k.mat_toon("MNT_Bronze", "#8f5a20"),
		"cloth": k.mat_toon("MNT_Cloth", "#7c1410"),
		"coat": k.mat_toon("MNT_CapeCloth", "#5e0e0c"),
		"coat2": k.mat_toon("MNT_CapeClothLining", "#3c0909"),
		"red": k.mat_toon("MNT_ArmorRed", "#7c1712"),
		"red2": k.mat_toon("MNT_ArmorRedDark", "#560e0c"),
		"cream": k.mat_toon("MNT_Cream", "#d8bd84"),
		"night": k.mat_toon("MNT_Night", "#0a0628"),
		"stone": k.mat_glow("MNT_BlueStone", "#1236d8", 0.55),
		"stone2": k.mat_glow("MNT_BlueStoneLight", "#a8c4ff", 0.9),
		"star": k.mat_glow("MNT_StarBlue", "#58a0ff", 1.5),
		"star2": k.mat_glow("MNT_StarViolet", "#c44cff", 1.4),
		"eye": k.mat_glow("MNT_Eye", "#ff1c0c", 1.6),
		"eye2": k.mat_glow("MNT_EyeHot", "#ffd8c8", 1.6),
		# the labrys (gear: its own materials)
		"axe": k.mat_toon("MNT_AxeBronze", "#c78d4c"),
		"axe_gold": k.mat_toon("MNT_AxeGold", "#ecbc4a"),
		"axe_haft": k.mat_toon("MNT_AxeHaft", "#5b2e1b"),
		"ink": k.mat_outline(),
	}, true)
	k.M["armor"] = k.M["gold"]       # (what the shared makers name)
	k.M["joint"] = k.M["hide2"]


var L                       # flesh_body.gd: its hide
var B                       # people_body.gd: plates, cloth
var f                       # the sculpting tools


## A blue stone in a gold setting at c, facing n, its half-width r.
func gem(c: Vector3, n: Vector3, r: float) -> void:
	n = n.normalized()
	f.lathe("GemSetting", c, n, [[r * 1.52, -0.012], [r * 1.52, 0.006], [r * 1.40, 0.014], [r * 1.14, 0.015], [r * 1.02, 0.008], [r * 1.02, 0.0]], {"mat": "gold", "seg": 20})
	f.lathe("Gem", c, n, [[r * 1.02, 0.004], [r * 0.90, 0.004 + r * 0.30], [r * 0.60, 0.004 + r * 0.56], [r * 0.24, 0.004 + r * 0.68], [0.0, 0.004 + r * 0.70]], {"mat": "stone", "seg": 18, "split": 0.0})
	var up := (Z - n * n.z).normalized()
	var side := up.cross(n)
	f.lathe("GemLight", c + n * (0.003 + r * 0.55) + up * r * 0.34 - side * r * 0.26, (n + up * 0.45 - side * 0.35).normalized(), [[r * 0.22, 0.0], [r * 0.15, 0.003], [0.0, 0.004]], {"mat": "stone2", "seg": 8})


# ---------------------------------------------------------------- the legs

func legs() -> void:
	L.legs()
	# the greave: gold up the shin to a point over the knee, a band above and below, a stone at its top; its calf bare
	B.both(func():
		var G = L.shin_form().grown(0.006)
		B.P("Greave", G, F.see(G.f, [[0.112, 0.500], [0.150, 0.455], [0.158, 0.330], [0.146, 0.190], [0.112, 0.170], [0.078, 0.190], [0.066, 0.330], [0.074, 0.455]]), "gold", 0.012, {"sink": 0.016, "lift": func(p: Vector3) -> float: return 0.010 * exp(-pow((p.x - 0.112) / 0.016, 2.0)), "step": 0.032})
		B.P("GreaveRed", G, F.see(G.f, [[0.125, 0.400], [0.146, 0.385], [0.142, 0.250], [0.127, 0.215]]), "red", 0.0145, {"sink": 0.008, "fil": 0.004})
		B.P("GreaveRed", G, F.see(G.f, [[0.099, 0.400], [0.078, 0.385], [0.082, 0.250], [0.097, 0.215]]), "red", 0.0145, {"sink": 0.008, "fil": 0.004})
		for q in [[0.452, 0.034, 0.022], [0.200, 0.030, 0.014], [0.160, 0.022, 0.018]]:
			var z: float = q[0]
			L.band("GreaveBand", L.shin_form(), FleshBody.SHIN, z - q[1] * 0.5, z + q[1] * 0.5, q[2], "gold", func(a): return -0.018 * cos(deg_to_rad(a)) if z > 0.3 else 0.0)
		gem(Vector3(0.112, -0.086, 0.448), Vector3(0.05, -1, 0.12), 0.019), "shin")
	B.both(func():
		# the hoof: cloven, shod in gold that runs to a point in front; a shaggy fetlock over it
		var hx := 0.112
		f.ball("Pastern", F.Ell.new(Vector3(hx, -0.010, 0.095), [0.050, 0.062, 0.056, 0.040, 0.060], 2.2, -Y), {"mat": "hide", "seg": 16, "nv": 8})
		for s in [1.0, -1.0]:
			var c: float = hx + 0.031 * s
			f._skin("Hoof", [[0.052, 0.024, 0.030, 0.0], [0.030, 0.029, 0.046, 0.0], [-0.030, 0.0305, 0.052, 0.0], [-0.085, 0.0295, 0.046, 0.0], [-0.130, 0.026, 0.034, 0.0], [-0.158, 0.017, 0.022, -0.004]].map(func(q): return range(12).map(func(i):
				var a: float = TAU * i / 12.0
				var h: float = q[2]
				return Vector3(c + signf(cos(a)) * pow(absf(cos(a)), 0.7) * float(q[1]) + float(q[3]) * s, q[0], maxf(0.001, h + sin(a) * h)))), "hoof")
			f._skin("HoofShoe", [[-0.072, 0.0325, 0.050, 0.0], [-0.100, 0.0315, 0.045, 0.0], [-0.135, 0.0275, 0.036, 0.0], [-0.165, 0.018, 0.024, -0.004], [-0.198, 0.004, 0.008, -0.010]].map(func(q): return range(12).map(func(i):
				var a: float = TAU * i / 12.0
				var h: float = q[2]
				return Vector3(c + signf(cos(a)) * pow(absf(cos(a)), 0.7) * float(q[1]) + float(q[3]) * s, q[0], maxf(0.0, h + sin(a) * h)))), "gold")
		var ls: Array = []
		for i in 13:
			var a: float = TAU * i / 13.0
			var o := Vector3(sin(a), -cos(a), 0)
			ls.append([Vector3(hx, 0.0, 0.128) + o * Vector3(0.040, 0.044, 0), o * 0.7 - Z * 0.5, o * 0.35 - Z, 0.085 if cos(a) < 0.5 else 0.062, 0.021, o])
		L.locks("Fetlock", ls, "mane"), "foot")


# ---------------------------------------------------------------- the body

func body() -> void:
	L.torso()
	k.bone("pelvis")
	f.mx = 1.0
	B.apron()
	# the belt: broad gold, dipping to a point in front over the cloth, plates over the hips, a stone in its middle
	var W = F.Cyl.new([[1.150, 0, 0.004, 0.166, 0.166, 0.128, 0.120, 2.5], [1.08, 0, 0.004, 0.176, 0.176, 0.134, 0.130, 2.5], [1.00, 0, 0.004, 0.190, 0.190, 0.146, 0.142, 2.5]])
	f.core("BeltLeather", W, 1.128, 1.040, {"inset": 0.002, "seg": 34, "nv": 3, "mat": "red2"})
	for q in [[1.128, 0.018], [1.040, 0.018]]:
		B.trim("BeltRim", W, F.uvs(range(0, 360, 15).map(func(a): return [a, q[0]])), q[1], {"mat": "gold", "h": 0.012, "closed": true, "r": 0.005})
	for i in 14:
		var a: float = 38.0 + i * 284.0 / 13.0
		B.P("BeltPlate", W, F.uvs([[a - 8, 1.112], [a + 8, 1.112], [a + 8, 1.056], [a - 8, 1.056]]), "gold", 0.009, {"fil": 0.004, "sink": 0.008})
	B.P("BeltFront", W, F.see(W.f, F.sym([[0.0, 1.142], [0.070, 1.136], [0.104, 1.090], [0.060, 1.050], [0.0, 0.985]])), "gold", 0.020, {"under": true, "sink": 0.018, "r": 0.005, "lift": func(p: Vector3) -> float: return 0.008 * exp(-pow(p.x / 0.018, 2.0))})
	gem(Vector3(0, -0.166, 1.092), -Y, 0.026)
	B.both(func():
		var H = F.Cyl.new([[1.06, 0.10, 0.0, 0.104, 0.05, 0.12, 0.12, 2.6], [0.97, 0.10, 0.0, 0.146, 0.05, 0.136, 0.136, 2.6], [0.88, 0.10, 0.0, 0.156, 0.05, 0.142, 0.142, 2.6]])
		B.P("HipPlate", H, F.uvs([[52, 1.045], [128, 1.045], [136, 0.965], [90, 0.895], [44, 0.965]]), "gold", 0.007, {"under": true, "sink": 0.008})
		B.P("HipRed", H, F.uvs([[64, 1.026], [116, 1.026], [120, 0.970], [90, 0.922], [60, 0.970]]), "red", 0.0100, {"sink": 0.004}))
	# ---- the ring behind its head: two gold hoops, the night between them full of stars, spiked like the sun
	k.bone("chest")
	f.mx = 1.0
	var c := Vector3(0, 0.250, 2.00)
	for q in [[0.335, 0.019, 0.019], [0.225, 0.015, 0.017]]:
		f.lathe("HaloRim", c, Y, F.hoop(q[0], q[1], q[2], 0.0, 8), {"mat": "gold", "seg": 56, "loop": true, "split": 0.0})
	f.lathe("HaloNight", c, Y, [[0.220, -0.006], [0.340, -0.006], [0.340, 0.006], [0.220, 0.006]], {"mat": "night", "seg": 48, "loop": true})
	for i in 44:
		var a: float = i * 2.39996
		var r := 0.246 + 0.070 * fposmod(i * 0.618, 1.0)
		var sz: float = [0.0030, 0.0042, 0.0026, 0.0075, 0.0034][i % 5]
		for s in [-1.0, 1.0]:
			f.lathe("HaloStar", c + Vector3(cos(a) * r, 0.0055 * s, sin(a) * r), Y * s, [[sz, 0.0], [0.0, 0.0015]], {"mat": "star" if i % 3 else "star2", "seg": 5 if sz < 0.005 else 6})
	for a in [90.0, 45.0, 135.0, 0.0, 180.0]:
		var d := Vector3(cos(deg_to_rad(a)), 0, sin(deg_to_rad(a)))
		var s := Vector3(-d.z, 0, d.x)
		var R := 0.500 if a == 90.0 else (0.485 if a in [45.0, 135.0] else 0.440)
		var rings: Array = []       # (a long four-sided blade through the ring)
		for q in [[0.165, 0.002, 0.002], [0.225, 0.022, 0.026], [0.300, 0.036, 0.036], [R, 0.001, 0.001]]:
			rings.append([s * float(q[1]), Y * float(q[2]), -s * float(q[1]), -Y * float(q[2])].map(func(p): return c + d * float(q[0]) + p))
		f._skin("HaloSpike", rings, "gold", false, false)
	for sx in [1.0, -1.0]:       # (what carries it: two gold arms out of the back)
		f.pipe("HaloArm", [Vector3(0.075 * sx, 0.120, 1.500), Vector3(0.085 * sx, 0.205, 1.560), Vector3(0.105 * sx, 0.250, 1.700)], 0.017, 0.012, {"mat": "gold", "seg": 8, "steps": 4})


# ---------------------------------------------------------------- the cape

## Torn red cloth from the shoulders to the calves, gathered under a gold roll, its hem in tatters, a few rents in it.
func cape() -> void:
	k.bone("chest")
	f.mx = 1.0
	f.pipe("CapeRoll", [Vector3(-0.265, 0.090, 1.560), Vector3(-0.175, 0.158, 1.585), Vector3(-0.08, 0.180, 1.575), Vector3(0, 0.186, 1.565), Vector3(0.08, 0.180, 1.575), Vector3(0.175, 0.158, 1.585), Vector3(0.265, 0.090, 1.560)], 0.032, 0.032, {"mat": "coat", "seg": 9, "steps": 3})
	k.bone("coat.B")
	var first: int = k.PARTS.size()
	var z0 := 1.575
	var at := func(u: float, v: float) -> Vector3:      # (u -1..1 across, v = z)
		var t := clampf((z0 - v) / 1.10, 0.0, 1.2)
		var fold := (0.024 * cos(u * 16.0 + 0.6) + 0.013 * cos(u * 7.0 + 0.8)) * smoothstep(0.02, 0.6, t)
		return Vector3(u * lerpf(0.255, 0.400, pow(minf(t, 1.0), 0.9)), 0.205 - 0.055 * u * u * (1.0 - t * 0.5) + fold, v)
	var rag := func(u: float) -> float: return 0.055 * absf(sin(u * 7.3 + 1.0)) + 0.075 * pow(absf(sin(u * 15.7 + 0.4)), 3.0) + 0.030 * sin(u * 41.0)
	var n := 40
	var rows: Array = []
	for z in [1.575] + mn.CAPE_CUTS + [1.35, 1.24, 1.12, 1.00, 0.88, 0.76, 0.65, 0.56]:
		var t: float = clampf((z0 - z) / 1.015, 0.0, 1.0)
		rows.append(range(n + 1).map(func(i):
			var u: float = i * 2.0 / n - 1.0
			return at.call(u, z - (rag.call(u) + 0.02) * pow(t, 7.0) * 1.25)))
	B.cloth("CapeBack", rows, "coat", Vector3(0, -1.0, 1.0), 0.009, false, 0, "gold", "coat2")
	mn.CAPE = []
	for i in range(first, k.PARTS.size()):
		mn.CAPE.append(k.PARTS[i][0])


# ---------------------------------------------------------------- the head

# (stations along it: forward, its middle's height, half-width, up, down, squareness)
const HEAD := [[-0.10, 1.800, 0.066, 0.056, 0.080, 2.3], [-0.04, 1.806, 0.104, 0.082, 0.104, 2.5], [0.03, 1.800, 0.110, 0.084, 0.112, 2.6],
	[0.09, 1.782, 0.096, 0.076, 0.104, 2.5], [0.15, 1.752, 0.074, 0.062, 0.084, 2.4], [0.21, 1.720, 0.061, 0.052, 0.064, 2.4],
	[0.265, 1.694, 0.062, 0.046, 0.052, 2.4], [0.300, 1.684, 0.056, 0.038, 0.044, 2.3]]
const JAW := [[0.00, 1.690, 0.076, 0.030, 0.044, 2.3], [0.08, 1.680, 0.064, 0.028, 0.038, 2.3], [0.17, 1.660, 0.050, 0.024, 0.030, 2.3], [0.235, 1.645, 0.047, 0.022, 0.026, 2.3], [0.272, 1.642, 0.036, 0.018, 0.020, 2.2]]
# (its face's forms, on the left: the brow, the cheek's bone, the long nose's bone, the nostril's and the lip's flesh, the jaw's muscle)
const FACE := [
	[Vector3(0.050, -0.105, 1.850), Vector3(0.100, -0.040, 1.850), 0.032, 0.034, 0.016],
	[Vector3(0.086, -0.115, 1.768), Vector3(0.108, -0.010, 1.785), 0.026, 0.040, 0.013],
	[Vector3(0.018, -0.120, 1.835), Vector3(0.022, -0.235, 1.755), 0.024, 0.020, 0.008],
	[Vector3(0.040, -0.275, 1.715), Vector3(0.052, -0.250, 1.700), 0.026, 0.030, 0.010],
	[Vector3(0.090, 0.020, 1.735), Vector3(0.080, -0.060, 1.715), 0.056, 0.040, 0.014],
	[Vector3(0.020, -0.290, 1.660), Vector3(0.050, -0.240, 1.660), 0.022, 0.024, 0.006]]


func head() -> void:
	k.bone("head")
	f.mx = 1.0
	var H = PeopleBody.along(HEAD)
	var J = PeopleBody.along(JAW)
	f._skin("NeckHide", [[1.56, 0.050, 0.120, 0.120], [1.64, 0.030, 0.112, 0.118], [1.72, 0.012, 0.100, 0.112], [1.79, 0.000, 0.086, 0.098]].map(func(q): return range(18).map(func(i):
		var a: float = TAU * i / 18.0
		return Vector3(cos(a) * float(q[2]), float(q[1]) + sin(a) * float(q[3]), q[0]))), "hide")
	f.core("SkullHide", H, -0.099, 0.298, {"seg": 32, "nv": 26, "mat": "hide", "lift": FleshBody.over(FACE)})
	f.ball("Muzzle", F.Ell.new(Vector3(0, -0.293, 1.682), [0.058, 0.030, 0.03, 0.041, 0.045], 2.4, Z, -Y), {"mat": "muzzle", "seg": 22, "nv": 12})
	f.core("JawHide", J, 0.001, 0.270, {"seg": 20, "nv": 9, "mat": "hide"})
	f.ball("Chin", F.Ell.new(Vector3(0, -0.266, 1.641), [0.037, 0.024, 0.02, 0.020, 0.022], 2.3, Z, -Y), {"mat": "muzzle", "seg": 14, "nv": 8})
	f.pipe("Mouth", [Vector3(-0.056, -0.180, 1.668), Vector3(-0.052, -0.262, 1.655), Vector3(-0.030, -0.306, 1.652), Vector3(0, -0.317, 1.654), Vector3(0.030, -0.306, 1.652), Vector3(0.052, -0.262, 1.655), Vector3(0.056, -0.180, 1.668)], 0.005, 0.005, {"mat": "hide2", "seg": 6, "steps": 3})
	B.both(func():
		var np := Vector3(0.031, -0.316, 1.697)
		var nd := Vector3(0.55, -1, 0.10).normalized()
		f.lathe("Nostril", np, nd, [[0.0165, -0.012], [0.0165, 0.002], [0.013, 0.005], [0.010, 0.001], [0.0, -0.001]], {"mat": "muzzle", "seg": 12, "split": 0.0})
		f.lathe("NostrilDeep", np, nd, [[0.0105, 0.0015], [0.0, 0.0022]], {"mat": "hide2", "seg": 10})
		# the eyes: burning under the mask's brow
		f.panel("EyeSocket", H, PeopleBody.sides(H, [[0.46, 0.66], [0.57, 0.62], [0.66, 0.40], [0.60, 0.14], [0.49, 0.22]]), {"mat": "hide2", "h": 0.0105, "gap": 0.0, "step": 0.03, "sink": 0.012, "lean": true})
		f.panel("Eye", H, PeopleBody.sides(H, [[0.49, 0.56], [0.57, 0.50], [0.635, 0.36], [0.59, 0.24], [0.515, 0.32]]), {"mat": "eye", "h": 0.0165, "gap": 0.0, "r": 0.004, "fil": 0.004, "step": 0.03, "lean": true})
		f.panel("EyeHot", H, PeopleBody.sides(H, [[0.53, 0.46], [0.575, 0.43], [0.605, 0.36], [0.58, 0.30], [0.545, 0.35]]), {"mat": "eye2", "h": 0.0180, "gap": 0.0, "r": 0.002, "fil": 0.002, "step": 0.03, "sink": 0.004, "lean": true})
		# the ears, under the horns
		L.locks("EarHair", [[Vector3(0.150, 0.000, 1.800), Vector3(1, 0.1, -0.1), Vector3(1, 0.2, -0.5), 0.10, 0.018, Vector3(0, -1, 0.3)]], "mane")
		L.spike("Ear", [Vector3(0.090, 0.010, 1.812), Vector3(0.150, 0.004, 1.812), Vector3(0.205, 0.010, 1.792), Vector3(0.246, 0.024, 1.764)], 0.030, "hide", 10)
		# the mask: gold over the brow, down the nose to a point, swept up and back over each eye like a wing, a guard down the cheek
		B.P("MaskBrow", H, PeopleBody.sides(H, [[0.24, 0.99], [0.50, 0.995], [0.66, 0.97], [0.68, 0.74], [0.585, 0.70], [0.48, 0.76], [0.36, 0.74], [0.24, 0.60]]), "gold", 0.027, {"under": true, "sink": 0.030, "r": 0.005, "step": 0.03, "lift": func(p: Vector3) -> float: return 0.010 * smoothstep(0.05, 0.11, p.x)})
		B.P("MaskCheek", H, PeopleBody.sides(H, [[0.24, 0.56], [0.36, 0.68], [0.455, 0.62], [0.470, 0.10], [0.53, -0.20], [0.50, -0.52], [0.36, -0.20], [0.25, 0.06]]), "gold", 0.024, {"under": true, "sink": 0.026, "r": 0.004, "step": 0.03})
		L.spike("MaskWing", [Vector3(0.088, -0.060, 1.872), Vector3(0.118, -0.052, 1.905), Vector3(0.140, -0.030, 1.955)], 0.024, "gold", 4, 2)
		L.spike("CheekHorn", [Vector3(0.108, -0.020, 1.735), Vector3(0.160, -0.040, 1.712), Vector3(0.196, -0.072, 1.722), Vector3(0.212, -0.100, 1.752)], 0.021, "horn", 9, 4)
		# the horns: out of the skull, forward and down, then up in a long curl
		L.horn("Horn", [Vector3(0.080, 0.010, 1.862), Vector3(0.160, -0.004, 1.858), Vector3(0.236, -0.046, 1.862), Vector3(0.282, -0.090, 1.915), Vector3(0.276, -0.105, 1.990), Vector3(0.240, -0.092, 2.060), Vector3(0.226, -0.076, 2.130), Vector3(0.246, -0.070, 2.195)], 0.050, 15, "horn", {"steps": 9, "taper": 0.80})
		f.lathe("HornCuff", Vector3(0.112, 0.004, 1.861), Vector3(1, -0.12, -0.02), [[0.054, -0.014], [0.058, -0.008], [0.058, 0.012], [0.053, 0.018], [0.045, 0.018]], {"mat": "gold", "seg": 20}))
	f.mx = 1.0
	B.P("MaskNose", H, F.uvs([[0, 0.030], [30, 0.040], [27, 0.098], [15, 0.140], [0, 0.205], [-15, 0.140], [-27, 0.098], [-30, 0.040]]), "gold", 0.0290, {"under": true, "sink": 0.024, "r": 0.004, "step": 0.026, "lift": func(p: Vector3) -> float: return 0.012 * exp(-pow(p.x / 0.013, 2.0))})
	gem(Vector3(0, -0.098, 1.898), Vector3(0, -0.80, 0.66), 0.030)
	# the crown: a tall flaring cup of red bound in gold, tipped back
	var ca := Vector3(0, 0.10, 1).normalized()
	var cc := Vector3(0, -0.042, 1.880)
	f.lathe("Crown", cc, ca, [[0.050, -0.02], [0.044, 0.02], [0.043, 0.06], [0.047, 0.12], [0.058, 0.175], [0.050, 0.180], [0.0, 0.172]], {"mat": "red", "seg": 20})
	for q in [[0.012, 0.050, 0.012], [0.076, 0.047, 0.011], [0.172, 0.061, 0.014]]:
		f.lathe("CrownBand", cc + ca * float(q[0]), ca, [[float(q[1]) - 0.008, -float(q[2])], [q[1], -float(q[2])], [float(q[1]) + 0.004, 0.0], [float(q[1]) + (0.006 if q[0] > 0.1 else 0.0), q[2]], [float(q[1]) - 0.008, q[2]]], {"mat": "gold", "seg": 20})
	for i in 10:
		var a: float = TAU * i / 10.0
		var o := Vector3(cos(a), sin(a), 0)
		f.pipe("CrownRib", [cc + ca * 0.084 + o * 0.0455, cc + ca * 0.125 + o * 0.049, cc + ca * 0.165 + o * 0.057], 0.0035, 0.0045, {"mat": "gold", "seg": 5, "steps": 1})
	mane()
	mn.grow("head", {"s": 1.13, "pivot": Vector3(0, 0.02, 1.66), "back": -0.02, "skip": ["NeckHide"]})      # (a bull's: big on its neck, carried forward)


## The mane: locks in rows from the brow over the skull and down the neck to the breast and the shoulders - each row a
## ring round the face, leaning back and out, its lower locks hanging.
func mane() -> void:
	var rows := [       # (the ring's middle, its half-width, up, down; how far the locks lean back; length, width; how many; material; bone)
		[Vector3(0, -0.012, 1.790), 0.116, 0.112, 0.150, 0.10, 0.165, 0.028, 25, "mane2", "head"],
		[Vector3(0, 0.030, 1.785), 0.124, 0.122, 0.170, 0.35, 0.215, 0.032, 27, "mane", "head"],
		[Vector3(0, 0.070, 1.775), 0.122, 0.118, 0.180, 0.85, 0.215, 0.033, 23, "mane", "head"],
		[Vector3(0, 0.105, 1.760), 0.100, 0.096, 0.170, 1.40, 0.215, 0.034, 17, "mane2", "head"],
		[Vector3(0, 0.125, 1.740), 0.056, 0.050, 0.130, 2.40, 0.190, 0.034, 10, "mane", "head"],
		[Vector3(0, -0.040, 1.655), 0.130, 0.04, 0.050, 0.10, 0.200, 0.034, 19, "mane", "chest"],
		[Vector3(0, 0.030, 1.640), 0.150, 0.05, 0.060, 0.55, 0.200, 0.036, 21, "mane2", "chest"]]
	for r in rows.size():
		var q: Array = rows[r]
		k.bone(q[9])
		var ls: Array = []
		var n: int = q[7]
		for i in n:
			var a: float = TAU * (i + 0.5 * (r % 2)) / n          # (0 the top)
			var o := Vector3(sin(a), 0, cos(a))
			if r < 2 and cos(a) > 0.955:                       # (the crown stands there)
				continue
			if r >= 5 and cos(a) > 0.35:
				continue
			var j := sin(i * 5.1 + r * 1.7)
			var p: Vector3 = q[0] + Vector3(o.x * float(q[1]), 0, o.z * float(q[2] if o.z > 0 else q[3])) * 0.90
			var d0 := (o + Vector3(0.10 * j, float(q[4]), 0.10 * cos(i * 3.3))).normalized()
			var d1 := (o * 0.55 + Vector3(0, float(q[4]) * 0.9 + (-0.25 if r >= 5 else 0.0), -0.55 - 0.35 * absf(o.x)) + Vector3(0.18 * j, 0, 0)).normalized()
			if o.z > 0.55:
				d1 = (o * 0.6 + Vector3(0.30 * j, float(q[4]) + 0.75, 0.10)).normalized()
			ls.append([p, d0, d1, float(q[5]) * (1.0 + 0.16 * j) * (1.18 if o.z < -0.3 else 1.0), float(q[6]) * (1.0 + 0.1 * cos(i * 2.1)), (o + Vector3(0, -0.8, 0)).normalized()])
		L.locks("Mane", ls, q[8])
	# (the beard of it: under the jaw and down over the breast, to a point)
	for q in [[1.560, 0.125, 0.185, 0.036, 13, "mane2"], [1.610, 0.118, 0.170, 0.034, 11, "mane"]]:
		var ls: Array = []
		var n: int = q[4]
		for i in n:
			var u: float = i * 2.0 / (n - 1) - 1.0
			var j := sin(i * 4.3 + float(q[0]) * 50.0)
			ls.append([Vector3(u * float(q[1]), -0.095 + 0.035 * u * u, q[0]), Vector3(u * 0.5, -1.0, -0.25), Vector3(-u * 0.30 + 0.12 * j, 0.10, -1), float(q[2]) * (1.0 - 0.34 * absf(u) + 0.10 * j), q[3], Vector3(u * 0.4, -1, 0.1)])
		L.locks("Mane", ls, q[5])
	k.bone("head")
	f.ball("ManeBed", F.Ell.new(Vector3(0, 0.055, 1.775), [0.122, 0.060, 0.105, 0.112, 0.165], 2.2, Y), {"mat": "mane2", "seg": 18, "nv": 10})


# ---------------------------------------------------------------- the arms

func arms() -> void:
	L.claw = 0.036
	L.arms()
	# the shoulder plate: a great curved shield of gold over the arm, the labyrinth on it in cream on red
	B.both(func():
		var sx: float = f.mx
		var C = F.Cyl.new([[1.600, 0.215, 0.0, 0.095, 0.06, 0.110, 0.110, 2.4], [1.545, 0.225, 0.0, 0.130, 0.06, 0.132, 0.132, 2.4], [1.46, 0.232, 0.0, 0.146, 0.06, 0.142, 0.142, 2.4], [1.36, 0.236, 0.0, 0.156, 0.06, 0.148, 0.148, 2.4]])
		var out := [[28, 1.592], [152, 1.592], [150, 1.480], [134, 1.402], [90, 1.366], [46, 1.402], [30, 1.480]]
		B.P("Pauldron", C, F.uvs(out), "gold", 0.010, {"under": true, "sink": 0.012, "r": 0.004})
		B.P("PauldronRed", C, F.uvs([[44, 1.572], [136, 1.572], [134, 1.482], [122, 1.424], [90, 1.396], [58, 1.424], [46, 1.482]]), "red", 0.0140, {"sink": 0.006, "step": 0.026})
		B.trim("PauldronRim", C, F.uvs(out), 0.020, {"mat": "gold", "h": 0.019, "closed": true, "r": 0.006})
		f.ball("PauldronTop", F.Ell.new(Vector3(0.286, 0, 1.558), [0.074, 0.112, 0.112, 0.050, 0.05], 2.3, Z), {"mat": "gold", "seg": 20, "nv": 8})
		var face: Callable = B.on(C, Vector2(90, 1.488), 0.0145)
		maze(face, 0.0148)
		f.pipe("PauldronHook", [Vector3(0.300, -0.128, 1.42), Vector3(0.318, -0.160, 1.40), Vector3(0.316, -0.188, 1.425)], 0.017, 0.006, {"mat": "gold", "seg": 7, "steps": 3})
		gem(Vector3(0.262, -0.118, 1.560), Vector3(0.55, -1, 0.45), 0.018), "pauldron")
	B.both(func():
		var U = L.upper_form()
		for z in [1.330, 1.300]:
			var hw: float = 0.012 if z > 1.31 else 0.006
			L.band("ArmBand", U, FleshBody.UPPER, z - hw, z + hw, 0.009), "upper")
	# the bracer: gold in three flaring rings, a great blue stone on its outside, a pointed guard over the elbow
	B.both(func():
		var x: float = FleshBody.SX
		var V = F.Cyl.new([[1.170, x, 0, 0.108, 0.088, 0.100, 0.104, 2.4], [1.13, x, 0, 0.098, 0.080, 0.090, 0.094, 2.4], [1.05, x, 0, 0.082, 0.070, 0.076, 0.078, 2.4], [0.985, x, 0, 0.070, 0.062, 0.068, 0.070, 2.4], [0.955, x, 0, 0.080, 0.070, 0.078, 0.080, 2.4]])
		f.core("Bracer", V, 1.150, 0.962, {"seg": 28, "nv": 10, "mat": "gold", "lift": func(p: Vector3) -> float: return 0.0045 * sin((p.z - 0.962) * 100.0)})
		for z in [1.150, 0.962]:
			B.trim("BracerRim", V, F.uvs(range(0, 360, 20).map(func(a): return [a, z])), 0.022, {"mat": "gold", "h": 0.013, "closed": true, "r": 0.006})
		B.trim("BracerRed", V, F.uvs(range(0, 360, 20).map(func(a): return [a, 1.052])), 0.030, {"mat": "red", "h": 0.0085, "closed": true, "r": 0.004})
		gem(Vector3(x + 0.092, 0.0, 1.060), Vector3(1, 0, 0.05), 0.030)
		L.spike("ElbowGuard", [Vector3(x + 0.076, 0.050, 1.150), Vector3(x + 0.094, 0.056, 1.195), Vector3(x + 0.096, 0.060, 1.245)], 0.032, "gold", 4, 2), "fore")


## The labyrinth's winding way, a stroke of cream: two keys turned to each other, a wall round them.
func maze(face: Callable, w: float) -> void:
	var u := w
	var wall := [[-4.2, -4.2], [-4.2, 4.6], [4.2, 4.6], [4.2, -4.2], [0.0, -5.8], [-4.2, -4.2]]
	mn.stroke("MazeWall", wall.map(func(p): return Vector2(p[0], p[1]) * u), u * 0.40, face, "cream", {"lift": 0.0025})
	for s in [1.0, -1.0]:
		var way := [[0.0, 3.4], [3.0, 3.4], [3.0, -2.6], [0.9, -2.6], [0.9, 1.9], [1.95, 1.9], [1.95, -1.2]]
		mn.stroke("Maze", way.map(func(p): return Vector2(p[0] * s, p[1]) * u), u * 0.50, face, "cream", {"lift": 0.0030})


func build(kit = null) -> void:
	_use(kit)
	materials()
	mn.paints("cream", "cream")
	mn.APRON = []
	mn.CAPE = []
	mn._apron_w = {}
	mn._cape_w = {}
	var mark := func(surf: Callable, r: float) -> void:
		for s in [1.0, -1.0]:
			mn.m_key(func(u: float, v: float) -> Array: return surf.call(u + 0.036 * s, v - 0.050), 0.026, "cream", {"flip": -s, "lift": 0.004, "name": "ApronKey"})
	mn.STYLE = {"apron": mark, "back": mark}
	k.M["cloth"] = k.M["red"]
	B = PeopleBody.new(mn)
	f = B.f
	L = FleshBody.new(k, {}, f)
	legs()
	body()
	head()
	arms()
	cape()
	mn._cape_w = mn._fold_cape()
	mn._apron_w = mn._fold_apron()
	mn.STYLE = {}           # (its callables hold this skin: no cycle left behind)
	L = null
	B = null
	f = null
