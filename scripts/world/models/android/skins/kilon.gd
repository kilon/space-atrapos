extends RefCounted
## Kilon Alios, the hooded wanderer who keeps the worlds for Ephestos - the port of external/blender/automaton/kilon.py
## (the 2D game's sheet: external/images/kilon_alios_sheet.png): an automaton of grey steel under a deep pointed hood -
## its rim piped, two slanted orange eyes in its shadow - and a long indigo coat to the ankles, open in front: wide
## lapels, sleeves to cuffs at the forearms, a belt and crossed straps, pockets at the hips, its skirts in folds on bones
## of their own (the pirate's coat-tail solver), piped at the hem and the front edges. Steel pauldrons with an orange
## light, steel gauntlets, heavy boots. Unarmed.
##
## The Python imports automaton as A and pirate: both are instances here (A, pirate) - see pirate.gd's header.

const Automaton := preload("res://scripts/world/models/android/skins/automaton.gd")
const Pirate := preload("res://scripts/world/models/android/skins/pirate.gd")
const Bones := preload("res://scripts/world/models/android/bones.gd")

var k                       # the kit (kit.gd) of the build under way
var A = Automaton.new()
var pirate = Pirate.new()

var GUN_HAND_R: Vector3 = Automaton.GUN_HAND_R
var GUN_HAND_L: Vector3 = Automaton.GUN_HAND_L
var GUN_FOLD := {}
var POD := {}
var GEAR := {}

var EXTRA_BONES := {}       # (the skirts: chains of bones, as the pirate's tails - bones.chain, rig.drape_chain)


func _init() -> void:
	EXTRA_BONES.merge(Bones.chain("coat.B", "pelvis", Vector3(0.0, 0.12, 1.10), [0.175, 0.225, 0.25, 0.31]))
	EXTRA_BONES.merge(Bones.chain("coat.L", "pelvis", Vector3(0.17, 0.0, 1.10), [0.19, 0.22, 0.24, 0.30]))
	EXTRA_BONES.merge(Bones.chain("coat.R", "pelvis", Vector3(-0.17, 0.0, 1.10), [0.19, 0.22, 0.24, 0.30]))


## (tail_solver = pirate.tail_solver)
func tail_solver(name: String, P: Dictionary, mats: Dictionary, rig) -> Transform3D:
	return pirate.tail_solver(name, P, mats, rig)


func materials(kit = null) -> void:
	if kit != null:
		k = kit
	k.M.merge({
		"armor": k.mat_toon("AUT_Armor", "#a9b0ba", {"shade": 0.6, "hi": 0.12, "tint": [0.92, 0.92, 1.0]}),
		"armor2": k.mat_toon("AUT_Armor2", "#7d8592", {"shade": 0.62, "hi": 0.08}),
		"joint": k.mat_toon("KIL_Joint", "#24262e", {"shade": 0.62}),
		"grey": k.mat_toon("KIL_Grey", "#6a7180", {"shade": 0.64}),
		"red": k.mat_toon("AUT_Red", "#36405a", {"shade": 0.66}),
		"red2": k.mat_toon("AUT_Red2", "#242a3c", {"shade": 0.66}),
		"glow": k.mat_glow("AUT_Glow", "#ff8a24", 1.7),
		"glow_y": k.mat_glow("AUT_GlowY", "#ffc060", 1.8),
		"coat": k.mat_toon("KIL_Coat", "#383a62", {"shade": 0.6, "tint": [0.9, 0.92, 1.05]}),
		"coat2": k.mat_toon("KIL_Coat2", "#1d2138", {"shade": 0.62}),
		"gold": k.mat_toon("KIL_Trim", "#c9a070", {"shade": 0.66, "hi": 0.12}),
		"leather": k.mat_toon("KIL_Leather", "#6e5b4a", {"shade": 0.64}),
		"boot": k.mat_toon("KIL_Boot", "#8a909b", {"shade": 0.62, "hi": 0.1}),
		"ink": k.mat_outline(),
	}, true)


# The coat round the chest: (z, rx, ry, cy, how far round each side its front edge is - degrees from behind)
const COAT := [[1.085, 0.200, 0.150, 0.004, 150], [1.20, 0.188, 0.138, 0.004, 150], [1.32, 0.212, 0.146, 0.004, 148], [1.46, 0.234, 0.153, 0.004, 147],
		[1.565, 0.228, 0.148, 0.006, 150], [1.615, 0.175, 0.125, 0.012, 152], [1.655, 0.115, 0.105, 0.025, 150]]
const TOP := [0.0, 0.004, 0.200, 0.150, 1.085]          # the skirts: where they hang from, their hems
const HEM_B := [0.0, 0.06, 0.40, 0.38, 0.13]
const HEM_S := [0.0, 0.03, 0.41, 0.31, 0.13]


## One arch of the hood (across it, at y): down its left side, over the top (lean: its top that far forward), down its right.
static func _arch(y: float, w: float, zc: float, h: float, zb: float, peak := 0.0, lean := 0.0, n := 14) -> Array:
	var pts: Array = [Vector3(-w * 0.74, y + 0.035 + lean, zb), Vector3(-w * 0.95, y + 0.012 + lean * 0.5, (zb + zc) * 0.5)]
	for i in n + 1:
		var a := deg_to_rad(-90 + 180.0 * i / n)
		var c := maxf(0.0, cos(a))
		pts.append(Vector3(w * sin(a), y - lean * c, zc + h * pow(c, 0.8) + peak * pow(c, 6)))
	return pts + [Vector3(w * 0.95, y + 0.012 + lean * 0.5, (zb + zc) * 0.5), Vector3(w * 0.74, y + 0.035 + lean, zb)]


func head() -> void:
	k.bone("head")
	k.tube("Neck", Vector3(0, 0.012, 1.57), Vector3(0, 0.006, 1.68), 0.05, 0.048, {"mat": "joint"})
	# the face in the hood's shadow: a dark mask, a paler plate down its middle, two slanted lights
	k.loft("Face", Vector3(0, -0.02, 1.645), Vector3(0, -0.03, 1.83), [[0, 0.04, 0.056, 3], [0.3, 0.064, 0.078, 3], [0.7, 0.078, 0.086, 2.8],
		[1, 0.066, 0.074, 2.4]], {"mat": "joint", "cap": 0.5})
	k.box("Mask", Vector3(0.06, 0.016, 0.105), Vector3(0, -0.104, 1.705), {"mat": "grey", "bevel": 0.007, "taper": [[0.5, 1.0], [1.0, 1.0]], "r": k.rot(-5)})
	k.box("MaskTop", Vector3(0.05, 0.016, 0.05), Vector3(0, -0.108, 1.80), {"mat": "grey", "bevel": 0.006, "taper": [[1.0, 1.0], [0.6, 1.0]], "r": k.rot(10)})
	k.box("MaskBrow", Vector3(0.13, 0.034, 0.026), Vector3(0, -0.094, 1.80), {"mat": "joint", "bevel": 0.008, "r": k.rot(14), "taper": [[1.0, 1.0], [0.85, 0.8]]})
	for sx in [1.0, -1.0]:
		k.box("Eye", Vector3(0.044, 0.012, 0.014), Vector3(0.037 * sx, -0.105, 1.764), {"mat": "glow", "bevel": 0.0, "r": k.rot(0, 12 * sx, -18 * sx)})
		k.box("Cheek", Vector3(0.024, 0.06, 0.07), Vector3(0.066 * sx, -0.06, 1.70), {"mat": "grey", "bevel": 0.008, "r": k.rot(0, -12 * sx, 26 * sx),
			"taper": [[0.6, 0.8], [1.0, 1.0]]})
	# the hood: deep and pointed, its rim forward of the face, falling behind onto the shoulders
	var arches := [_arch(-0.130, 0.108, 1.745, 0.150, 1.60, 0.0, 0.05), _arch(-0.105, 0.130, 1.750, 0.170, 1.59, 0.0, 0.03),
			_arch(-0.040, 0.144, 1.760, 0.188, 1.58, 0.008, 0.01), _arch(0.050, 0.140, 1.765, 0.192, 1.575, 0.02),
			_arch(0.120, 0.120, 1.75, 0.172, 1.57, 0.026, -0.02), _arch(0.168, 0.082, 1.69, 0.13, 1.56, 0.01, -0.03),
			_arch(0.20, 0.004, 1.62, 0.05, 1.55)]
	A.skin("Hood", arches, "coat", {"closed": false, "thick": 0.016, "lining": "coat2", "inside": Vector3(0, 0.0, 1.74)})
	var rim: Array = []
	for p in arches[0]:
		rim.append(Vector3(p.x, p.y - 0.004, p.z))
	A.cable("HoodTrim", rim, 0.0075, {"mat": "gold", "seg": 6, "steps": 1, "hint": Vector3(0, 1, 0)})


static func _firsts(rings: Array) -> Array:
	var out: Array = []
	for r in rings:
		out.append(r[0])
	return out


static func _lasts(rings: Array) -> Array:
	var out: Array = []
	for r in rings:
		out.append(r[r.size() - 1])
	return out


func coat() -> void:
	# ---- round the chest: open in front, wide lapels, the edges piped; the cowl the hood falls into
	k.bone("chest")
	var zs := [1.30, 1.38, 1.46, 1.52, 1.565, 1.615, 1.655]
	# (a little proud of the waist's part, which it overlaps: a seam, nothing in one plane)
	A.skin("Coat", Pirate._mantle_rings(zs, {"table": COAT, "grow": 0.004}), "coat", {"closed": false, "thick": 0.016, "lining": "coat2", "inside": Vector3(0, 0, 1.45)})
	for sx in [1.0, -1.0]:
		var lap: Array = Pirate._mantle_rings(zs.slice(0, zs.size() - 1), {"a_from": [sx, 24], "grow": 0.014, "table": COAT})
		A.skin("Lapel", lap, "coat", {"closed": false, "thick": 0.014})
		A.cable("LapelTrim", _lasts(lap), 0.0065, {"mat": "gold", "seg": 6, "steps": 1, "hint": Vector3(0, 1, 0)})
		A.cable("LapelTrim2", _firsts(lap), 0.005, {"mat": "gold", "seg": 6, "steps": 1, "hint": Vector3(0, 1, 0)})
		for kk in 2:         # the tabs on the chest, buckled
			var z := 1.40 + kk * 0.10
			var m: Array = Pirate._mantle(z, COAT)
			var op: float = m[3]
			var a := deg_to_rad((op - 15) * sx)
			k.box("Tab", Vector3(0.05, 0.012, 0.022), Vector3((m[0] + 0.024) * sin(a), m[2] + (m[1] + 0.024) * cos(a), z), {"mat": "leather", "bevel": 0.004,
				"r": k.rot(0, 0, -(180 - (op - 15)) * sx)})
			k.ball("TabStud", Vector3((m[0] + 0.03) * sin(a), m[2] + (m[1] + 0.03) * cos(a), z), 0.009, "gold", {"seg": 6})
	var yoke: Array = []
	for zr in [[1.475, 0.234, 0.153], [1.52, 0.232, 0.151], [1.565, 0.228, 0.148], [1.612, 0.178, 0.127]]:
		yoke.append(Automaton.arc(Vector3(0, 0.006, zr[0]), zr[1] + 0.017, zr[2] + 0.017, -112, 112, 22))
	A.skin("Yoke", yoke, "coat", {"closed": false, "thick": 0.012})
	var ytrim: Array = []
	for p in yoke[0]:
		ytrim.append(Vector3(p.x, p.y, p.z - 0.004))
	A.cable("YokeTrim", ytrim, 0.006, {"mat": "gold", "seg": 6, "steps": 1})
	for sx in [1.0, -1.0]:
		k.box("YokeStrap", Vector3(0.03, 0.014, 0.10), Vector3(0.11 * sx, 0.172, 1.50), {"mat": "leather", "bevel": 0.004, "r": k.rot(6)})
		k.box("YokeBuckle", Vector3(0.04, 0.016, 0.03), Vector3(0.11 * sx, 0.174, 1.47), {"mat": "gold", "bevel": 0.004, "r": k.rot(6)})
	var cowl: Array = []
	for zc in [[1.555, 0.236, 0.160, 0.008], [1.59, 0.215, 0.152, 0.01], [1.63, 0.16, 0.13, 0.02], [1.672, 0.112, 0.112, 0.03]]:
		cowl.append(Automaton.arc(Vector3(0, zc[3], zc[0]), zc[1], zc[2], -152, 152, 22))
	A.skin("Cowl", cowl, "coat", {"closed": false, "thick": 0.016})
	# ---- the waist, the belt over it, crossed straps in front
	k.bone("spine")
	var zw := [1.085, 1.14, 1.20, 1.26, 1.32]
	A.skin("CoatWaist", Pirate._mantle_rings(zw, {"table": COAT}), "coat", {"closed": false, "thick": 0.016, "lining": "coat2", "inside": Vector3(0, 0, 1.2)})
	for sx in [1.0, -1.0]:
		var lap: Array = Pirate._mantle_rings(zw, {"a_from": [sx, 24], "grow": 0.01, "table": COAT})
		A.skin("LapelWaist", lap, "coat", {"closed": false, "thick": 0.014})
		A.cable("LapelTrim", _lasts(lap), 0.0065, {"mat": "gold", "seg": 6, "steps": 1, "hint": Vector3(0, 1, 0)})
		A.cable("LapelTrim2", _firsts(lap), 0.005, {"mat": "gold", "seg": 6, "steps": 1, "hint": Vector3(0, 1, 0)})
		k.box("Strap", Vector3(0.25, 0.014, 0.032), Vector3(0, -0.108, 1.165), {"mat": "leather", "bevel": 0.005, "r": k.rot(0, 30 * sx, 0)})
	k.tube("StrapBuckle", Vector3(0, -0.112, 1.165), Vector3(0, -0.13, 1.165), 0.034, {"mat": "gold", "seg": 6})
	k.tube("StrapBuckleIn", Vector3(0, -0.126, 1.165), Vector3(0, -0.134, 1.165), 0.018, {"mat": "joint", "seg": 6})
	k.bone("pelvis")
	k.loft("Belt", Vector3(0, 0.004, 1.068), Vector3(0, 0.004, 1.118), [[0, 0.226, 0.176, 2], [1, 0.224, 0.174, 2]], {"mat": "leather", "seg": 28})
	k.box("Buckle", Vector3(0.07, 0.02, 0.064), Vector3(0, -0.176, 1.093), {"mat": "gold", "bevel": 0.008})
	k.box("BuckleIn", Vector3(0.036, 0.012, 0.032), Vector3(0, -0.186, 1.093), {"mat": "leather", "bevel": 0.004})
	for sx in [1.0, -1.0]:
		k.box("BeltLoop", Vector3(0.02, 0.016, 0.066), Vector3(0.085 * sx, 0.176, 1.093), {"mat": "gold", "bevel": 0.004})
		k.box("BeltPouch", Vector3(0.03, 0.075, 0.085), Vector3(0.238 * sx, -0.01, 1.07), {"mat": "leather", "bevel": 0.01})
	# ---- the skirts, to the ankles: in folds, piped at the hem and down the front edges, pockets at the hips
	k.bone("coat.B")
	A.drape("TailBack", -64, 64, TOP, HEM_B, {"cols": 20, "rows": 8, "thick": 0.016, "pleat": 0.022, "waves": 3.5, "phase": PI, "lining": "coat2"})
	A.drape("TailBackHem", -64, 64, TOP, HEM_B, {"mat": "gold", "cols": 20, "rows": 1, "thick": 0.026, "pleat": 0.022, "waves": 3.5, "phase": PI,
		"t0": 0.974, "grow": 0.002})
	for sx in [1.0, -1.0]:
		k.box("PocketB", Vector3(0.12, 0.03, 0.14), Vector3(0.125 * sx, 0.202, 0.90), {"mat": "coat", "bevel": 0.01, "r": k.rot(-10, 0, -12 * sx)})
		k.box("PocketBFlap", Vector3(0.13, 0.036, 0.045), Vector3(0.125 * sx, 0.194, 0.962), {"mat": "coat", "bevel": 0.008, "r": k.rot(-10, 0, -12 * sx)})
	for side in [[1.0, ".L"], [-1.0, ".R"]]:
		var sx: float = side[0]
		k.bone("coat" + side[1])
		var a0 := 44 * sx
		var a1 := [150 * sx, 161 * sx]          # (over the back skirt's edge, a little proud of it: a vent)
		A.drape("TailSide", a0, a1, TOP, HEM_S, {"cols": 16, "rows": 8, "thick": 0.016, "pleat": 0.02, "waves": 3.0, "lining": "coat2", "grow": 0.014})
		A.drape("TailSideHem", a0, a1, TOP, HEM_S, {"mat": "gold", "cols": 16, "rows": 1, "thick": 0.026, "pleat": 0.02, "waves": 3.0, "t0": 0.974,
			"grow": 0.016})
		var edge: Array = Automaton.drape_rings(a0, a1, TOP, HEM_S, 16, 8, 0.02, 3.0, 0.0, 1.3, null, 0.0, 1.0, 0.018)
		A.cable("TailTrim", _lasts(edge), 0.0075, {"mat": "gold", "seg": 6, "steps": 1, "hint": Vector3(0, 1, 0)})
		# a pocket on the hip, its flap; a smaller one in front
		k.box("Pocket", Vector3(0.03, 0.13, 0.15), Vector3(0.236 * sx, 0.0, 0.90), {"mat": "coat", "bevel": 0.01, "r": k.rot(0, 7 * sx, 0)})
		k.box("PocketFlap", Vector3(0.036, 0.14, 0.05), Vector3(0.236 * sx, 0.0, 0.965), {"mat": "coat", "bevel": 0.008, "r": k.rot(0, 7 * sx, 0)})
		k.ball("PocketStud", Vector3(0.256 * sx, 0.0, 0.95), 0.009, "gold", {"seg": 6})
		k.box("PocketF", Vector3(0.03, 0.10, 0.11), Vector3(0.168 * sx, -0.128, 0.92), {"mat": "coat", "bevel": 0.01, "r": k.rot(0, 5 * sx, 52 * sx)})
		k.box("PocketFFlap", Vector3(0.036, 0.108, 0.04), Vector3(0.168 * sx, -0.128, 0.968), {"mat": "coat", "bevel": 0.008, "r": k.rot(0, 5 * sx, 52 * sx)})


## An arm in its sleeve: a steel pauldron over the shoulder, the cuff at the forearm, a gauntlet and the hand below it.
func arms(sx: float, sf: String) -> void:
	var S: Vector3 = k.SHOULDER
	var x := S.x * sx
	var ez: float = S.z - k.UPPER
	var wz: float = ez - k.FORE
	k.bone("pauldron" + sf)
	var pd = k.loft("Pauldron", Vector3(x + 0.066 * sx, 0, S.z + 0.045), Vector3(x + 0.082 * sx, 0, S.z - 0.115),
		[[0, 0.036, 0.054, 3.6], [0.25, 0.058, 0.082, 4.0], [0.7, 0.062, 0.088, 4.0], [1, 0.05, 0.072, 3.6]], {"cap": 0.45, "seg": 20})
	var hexa: Array = []
	for kk in 6:
		hexa.append([0.05 * cos(TAU * kk / 6), 0.05 * sin(TAU * kk / 6)])
	A.dec("PauldronHex", hexa, Vector3(x + 0.15 * sx, 0.0, S.z - 0.025), Vector3(sx, 0, 0.1), pd, {"mat": "armor2", "outline": 0})
	A.dec("PauldronGlow", [[-0.026, 0.007], [0.026, 0.007], [0.02, -0.009], [-0.02, -0.009]], Vector3(x + 0.15 * sx, 0.0, S.z - 0.037), Vector3(sx, 0, 0.1), pd,
		{"mat": "glow", "outline": 0, "offset": 0.009, "cuts": 1})
	k.bone("upper" + sf)
	k.ball("SleeveCap", Vector3(x + 0.004 * sx, 0, S.z - 0.005), 0.084, "coat", {"scale": Vector3(1.0, 1.06, 0.96), "seg": 14})
	k.loft("Sleeve", Vector3(x, 0, S.z - 0.03), Vector3(x, 0, ez + 0.005), [[0, 0.074, 0.080, 2.4], [0.5, 0.067, 0.073, 2.4], [1, 0.061, 0.067, 2.4]],
		{"mat": "coat", "seg": 16})
	k.tube("SleeveFold", Vector3(x, 0, S.z - 0.15), Vector3(x, 0, S.z - 0.19), 0.072, 0.069, {"mat": "coat", "seg": 14})
	k.bone("fore" + sf)
	k.ball("Elbow", Vector3(x, 0.0, ez), 0.064, "coat", {"seg": 12})
	k.loft("SleeveFore", Vector3(x, 0, ez + 0.01), Vector3(x, 0, ez - 0.115), [[0, 0.058, 0.064, 2.4], [1, 0.066, 0.070, 2.4]], {"mat": "coat", "seg": 16})
	k.loft("SleeveCuff", Vector3(x, 0, ez - 0.085), Vector3(x, 0, ez - 0.135), [[0, 0.070, 0.074, 2.4], [1, 0.072, 0.076, 2.4]], {"mat": "coat2", "seg": 16})
	k.tube("CuffTrim", Vector3(x, 0, ez - 0.128), Vector3(x, 0, ez - 0.14), 0.076, {"mat": "gold", "seg": 14})
	var ga = k.loft("Gauntlet", Vector3(x, -0.004, ez - 0.11), Vector3(x, -0.004, wz + 0.02),
		[[0, 0.05, 0.054, 3], [0.45, 0.054, 0.058, 3.2, -0.004 * sx], [1, 0.044, 0.048, 3]], {"cap": 0.5})
	k.loft("ForeCore", Vector3(x, 0, ez - 0.02), Vector3(x, 0, wz), [[0, 0.04, 0.044], [1, 0.034, 0.038]], {"mat": "joint", "seg": 12})
	A.dec("GauntletGlow", [[-0.007, 0.02], [0.007, 0.02], [0.007, -0.02], [-0.007, -0.02]], Vector3(x + 0.07 * sx, -0.004, wz + 0.075), Vector3(sx, -0.1, 0), ga,
		{"mat": "glow", "outline": 0, "cuts": 1})
	A.hand(sx, sf)


func boots(sx: float, sf: String) -> void:
	var hx: float = k.HIP_X * sx
	k.bone("shin" + sf)
	k.loft("BootShaft", Vector3(hx, 0.0, 0.34), Vector3(hx, 0.0, 0.10), [[0, 0.074, 0.088, 3], [1, 0.078, 0.092, 3]], {"mat": "boot", "cap": 0.3})
	for z in [0.30, 0.19]:
		k.tube("BootStrap", Vector3(hx, 0.0, z + 0.016), Vector3(hx, 0.0, z - 0.016), 0.094, {"mat": "leather", "seg": 14})
		k.box("BootBuckle", Vector3(0.03, 0.014, 0.03), Vector3(hx + 0.03 * sx, -0.092, z), {"mat": "gold", "bevel": 0.004})
	k.bone("foot" + sf)
	k.box("BootFoot", Vector3(0.128, 0.31, 0.10), Vector3(hx, -0.075, 0.062), {"mat": "boot", "taper": [0.86, 0.8], "bevel": 0.022, "shear": [0, 0.02]})
	k.box("BootToe", Vector3(0.132, 0.10, 0.07), Vector3(hx, -0.19, 0.05), {"mat": "armor2", "taper": [0.85, 0.7], "bevel": 0.02})
	k.box("BootSole", Vector3(0.136, 0.325, 0.03), Vector3(hx, -0.078, 0.013), {"mat": "joint", "bevel": 0.006})


func build(kit = null) -> void:
	if kit != null:
		k = kit
	A.k = k
	pirate.k = k
	materials()
	k.mirror(A.legs)
	k.mirror(boots)
	A.body()
	head()
	k.mirror(arms)
	coat()
