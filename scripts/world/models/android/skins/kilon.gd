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
const Minoan := preload("res://scripts/world/models/android/skins/minoan.gd")
const PeopleBody := preload("res://scripts/world/models/android/skins/people_body.gd")
const Bones := preload("res://scripts/world/models/android/bones.gd")

var k                       # the kit (kit.gd) of the build under way
var A = Automaton.new()
var pirate = Pirate.new()
var mn = Minoan.new()       # the people's makers
var B                       # the body they share (people_body.gd): its plates, boots, coat cloth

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
		"armor": k.mat_toon("AUT_Armor", "#8d929b", {"shade": 0.6, "hi": 0.12}),
		"armor2": k.mat_toon("AUT_Armor2", "#5f646e", {"shade": 0.62, "hi": 0.08}),
		"joint": k.mat_toon("KIL_Joint", "#17181e", {"shade": 0.62}),
		"grey": k.mat_toon("KIL_Grey", "#34373f", {"shade": 0.64}),
		"red": k.mat_toon("AUT_Red", "#8a5a34", {"shade": 0.66}),                          # (the worn bronze let into its plates)
		"red2": k.mat_toon("AUT_Red2", "#242a3c", {"shade": 0.66}),
		"paint": k.mat_toon("KIL_Paint", "#24283a", {"shade": 0.66}),
		"glow": k.mat_glow("AUT_Glow", "#ff6a0c", 0.95),
		"glow_y": k.mat_glow("AUT_GlowY", "#ffb850", 1.0),
		"coat": k.mat_toon("KIL_Coat", "#1f2440", {"shade": 0.6}),
		"coat2": k.mat_toon("KIL_Coat2", "#0f1122", {"shade": 0.62}),
		"gold": k.mat_toon("KIL_Trim", "#a57f4e", {"shade": 0.66, "hi": 0.12}),
		"leather": k.mat_toon("KIL_Leather", "#54402f", {"shade": 0.64}),
		"ink": k.mat_outline(),
	}, true)


# The coat round the chest: (z, rx, ry, cy, how far round each side its front edge is - degrees from behind)
const COAT := [[1.075, 0.200, 0.152, 0.004, 138], [1.20, 0.176, 0.136, 0.004, 138], [1.32, 0.208, 0.156, 0.004, 139], [1.40, 0.228, 0.175, 0.004, 140],
		[1.46, 0.234, 0.181, 0.004, 141], [1.565, 0.218, 0.164, 0.006, 143], [1.615, 0.170, 0.134, 0.012, 144], [1.655, 0.126, 0.116, 0.022, 146]]
const TOP := [0.0, 0.004, 0.206, 0.158, 1.085]          # the skirts: where they hang from, their hems
const HEM_B := [0.0, 0.06, 0.40, 0.39, 0.15]
const HEM_S := [0.0, 0.03, 0.42, 0.33, 0.15]
const FOLD_B := {"cols": 36, "rows": 10, "fold": 0.040, "folds": 5.0, "phase": 0.6}
const FOLD_S := {"cols": 32, "rows": 10, "fold": 0.036, "folds": 4.0, "phase": 0.2, "grow": 0.014}


## The hood at t (0 its rim .. 1 behind), s (-1 .. 1 round it, from its right side's foot over the top to its left's): a
## peaked arch, wide at its foot where it lies on the shoulders, falling back into folds.
static func hood_at(s: float, t: float) -> Vector3:
	var a := absf(s)
	var foot := smoothstep(0.52, 1.0, a)                   # (0 over the head .. 1 on the shoulders)
	var b := minf(a / 0.62, 1.0) * PI * 0.5                # (the arch: from its peak to its sides)
	var back := pow(maxf(t, 0.0), 1.25) + minf(t, 0.0)       # (its hem runs a little forward of the rim)
	var top := lerpf(1.893, 1.962, sin(PI * minf(t * 1.05, 1.0))) - 0.185 * pow(maxf(0.0, t - 0.62) / 0.38, 2.0) + 0.020 * exp(-pow(a / 0.13, 2.0)) * (1.0 - 0.6 * t)
	var w := lerpf(0.112, 0.138, sin(PI * minf(t * 1.1, 1.0))) * (1.0 - 0.55 * pow(t, 5.0))
	var zs := 1.755 - 0.03 * t
	var x := w * pow(sin(b), 0.80)
	var z := zs + (top - zs) * pow(cos(b), 0.92)
	x += foot * lerpf(0.030, 0.052, t) + 0.010 * sin(foot * PI)
	z = lerpf(z, 1.582 + 0.012 * t, foot)
	var y := lerpf(-0.166, 0.186, back)
	y += 0.052 * smoothstep(0.35, 1.0, a) * (1.0 - t) - 0.022 * pow(1.0 - a, 3.0) * (1.0 - t)   # (its peak forward, its sides swept back)
	var fold := 0.0060 * sin(t * 15.0 + a * 5.0) * smoothstep(0.15, 0.5, t) * smoothstep(0.1, 0.4, a) + 0.009 * sin(t * 9.0 - a * 11.0) * foot
	return Vector3((x + fold) * signf(s), y, z + fold * 0.5)


func head() -> void:
	k.bone("head")
	B.neck()
	k.bone("head")
	var f = B.f
	var F = B.F
	# ---- the face in the hood's shadow: a steel mask, two slanted lights, a long plate down its middle, a sharp jaw
	var S = F.Cyl.new([[1.892, 0, 0.010, 0.016, 0.016, 0.020, 0.018, 2.0], [1.878, 0, 0.010, 0.056, 0.056, 0.070, 0.060, 2.2], [1.82, 0, 0.006, 0.084, 0.084, 0.100, 0.084, 2.5], [1.76, 0, 0.004, 0.084, 0.084, 0.108, 0.086, 2.6],
		[1.71, 0, -0.002, 0.074, 0.074, 0.104, 0.086, 2.5], [1.665, 0, -0.010, 0.056, 0.056, 0.094, 0.066, 2.5], [1.63, 0, -0.016, 0.038, 0.038, 0.082, 0.046, 2.5]])
	f.mx = 1.0
	f.core("Skull", S, 1.8915, 1.632, {"inset": 0.004, "seg": 26, "nv": 12})
	var ridge := func(p: Vector3) -> float: return 0.009 * exp(-pow(p.x / 0.014, 2.0))
	B.P("MaskPlate", S, F.see(S.f, F.sym([[0.0, 1.846], [0.026, 1.842], [0.019, 1.790], [0.013, 1.760], [0.026, 1.722], [0.022, 1.662], [0.012, 1.640], [0.0, 1.638]])), "armor2", 0.013, {"lift": ridge, "step": 0.024, "fil": 0.003})
	B.both(func():
		B.P("MaskBrow", S, F.see(S.f, [[0.028, 1.838], [0.074, 1.842], [0.081, 1.806], [0.050, 1.792], [0.022, 1.780]]), "grey", 0.017, {"under": true, "sink": 0.012, "fil": 0.004})
		B.P("EyeSocket", S, F.see(S.f, [[0.017, 1.776], [0.050, 1.790], [0.078, 1.802], [0.078, 1.768], [0.048, 1.750], [0.019, 1.754]]), "joint", 0.005, {"fil": 0.003})
		f.panel("Eye", S, F.see(S.f, [[0.023, 1.768], [0.050, 1.781], [0.071, 1.791], [0.066, 1.774], [0.046, 1.762], [0.026, 1.761]]), {"mat": "glow", "h": 0.010, "gap": 0.0, "r": 0.002, "fil": 0.003, "step": 0.03, "lean": true})
		f.panel("EyeHot", S, F.see(S.f, [[0.034, 1.769], [0.050, 1.776], [0.061, 1.781], [0.058, 1.774], [0.046, 1.767]]), {"mat": "glow_y", "h": 0.0115, "gap": 0.0, "r": 0.001, "fil": 0.001, "step": 0.03, "sink": 0.004, "lean": true})
		B.P("MaskCheek", S, F.see(S.f, [[0.023, 1.744], [0.048, 1.740], [0.078, 1.758], [0.074, 1.712], [0.056, 1.676], [0.031, 1.664], [0.034, 1.720]]), "grey", 0.014, {"fil": 0.005, "step": 0.03})
		B.P("MaskJaw", S, F.uvs([[58, 1.700], [92, 1.720], [104, 1.690], [70, 1.652], [40, 1.640], [44, 1.668]]), "armor2", 0.011, {"fil": 0.004})
		f.panel("CheekLight", S, F.see(S.f, [[0.060, 1.732], [0.067, 1.738], [0.058, 1.700], [0.052, 1.696]]), {"mat": "glow", "h": 0.0155, "gap": 0.0, "r": 0.001, "fil": 0.001, "sink": 0.004, "step": 0.03, "lean": true}))
	f.mx = 1.0
	# ---- the hood: cloth in both its sides, a broad hem sewn round its rim, a seam over its top
	var n := 32
	var rows: Array = []
	for j in 10:
		rows.append(range(n + 1).map(func(i): return hood_at(i * 2.0 / n - 1.0, j / 9.0)))
	# (its back closed: drawn in to the nape)
	for q in [0.70, 0.34, 0.03]:
		rows.append(range(n + 1).map(func(i):
			var p := hood_at(i * 2.0 / n - 1.0, 1.0)
			return Vector3(p.x * q, p.y + 0.030 * (1.0 - q), lerpf(1.655, p.z, lerpf(q, 1.0, 0.25)))))
	B.cloth("Hood", rows, "coat", Vector3(0, 0.0, 1.76), 0.012, false, 0, "gold", "coat2")
	var hem: Array = []
	for t in [-0.012, 0.045, 0.10]:
		hem.append(range(n + 1).map(func(i):
			var s: float = i * 2.0 / n - 1.0
			var p := hood_at(s, t)
			return p + (p - Vector3(0, p.y, 1.74)).normalized() * 0.004))
	B.cloth("HoodHem", hem, "coat", Vector3(0, 0.0, 1.76), 0.018, false, 0, "gold", "coat2")
	f.pipe("HoodTrim", hem[0], 0.0065, 0.0065, {"mat": "gold", "seg": 6, "steps": 1, "hint": Vector3(0, 1, 0)})
	f.pipe("HoodStitch", hem[2].map(func(p): return p + (p - Vector3(0, p.y, 1.74)).normalized() * 0.007), 0.0035, 0.0035, {"mat": "gold", "seg": 5, "steps": 1, "hint": Vector3(0, 1, 0)})
	f.pipe("HoodSeam", range(9).map(func(i): return hood_at(0.0001, 0.10 + i * 0.1125) + Vector3(0, 0, 0.0055)), 0.0055, 0.0055, {"mat": "coat2", "seg": 6, "steps": 1})


func _ring(z: float, grow: float, a0: float, a1: float, n: int, dz := Callable()) -> Array:
	var m: Array = Pirate._mantle(z, COAT)
	var out: Array = Automaton.arc(Vector3(0, m[2], z), m[0] + grow, m[1] + grow, a0, a1, n)
	if dz.is_valid():
		for i in out.size():
			out[i] += Vector3(0, 0, dz.call(float(i) / n))
	return out


## A place on the coat: a degrees round (0 behind, 180 in front), z, h proud of it -> [point, normal].
func _on(a: float, z: float, h: float) -> Array:
	var m: Array = Pirate._mantle(z, COAT)
	var r := deg_to_rad(a)
	var n := Vector3(sin(r) / m[0], cos(r) / m[1], 0).normalized()
	return [Vector3(m[0] * sin(r), m[2] + m[1] * cos(r), z) + n * h, n]


func coat() -> void:
	var f = B.f
	f.mx = 1.0
	# ---- the coat's body: open in front, broad lapels turned back from its edges, everything piped in worn gold
	for spec in [["chest", [1.30, 1.36, 1.42, 1.48, 1.53, 1.565, 1.60, 1.63, 1.655], 0.004], ["spine", [1.075, 1.14, 1.20, 1.26, 1.32], 0.0]]:
		k.bone(spec[0])
		var zs: Array = spec[1]
		var g: float = spec[2]
		var rows: Array = []
		for z in zs:
			var op: float = Pirate._mantle(z, COAT)[3]
			rows.append(_ring(z, g, -op, op, 30))
		B.cloth("Coat" if g > 0 else "CoatWaist", rows, "coat", Vector3(0, 0, 1.4), 0.014, false, 0, "gold", "coat2")
		for sx in [1.0, -1.0]:
			var lap: Array = []
			for z in zs:
				var op: float = Pirate._mantle(z, COAT)[3]
				# (broad on the breast, narrow at the waist, a notch at the collarbone)
				var w := lerpf(9.0, 30.0, smoothstep(1.18, 1.50, z)) * (1.0 - 0.35 * smoothstep(1.56, 1.62, z))
				lap.append(_ring(z, g + 0.013, (op - w) * sx, (op + 2.0) * sx, 5))
			B.cloth("Lapel", lap, "coat", Vector3(0, 0, 1.4), 0.010)
			for e in [0, 5]:
				f.pipe("LapelTrim", lap.map(func(r): return r[e]), 0.0060, 0.0060, {"mat": "gold", "seg": 6, "steps": 1})
	k.bone("chest")
	# (the yoke over the shoulders, its edge dipping to a point behind, straps from it buckled)
	var dip := func(u: float) -> float: return -0.050 * exp(-pow((u - 0.5) / 0.10, 2.0))
	var yoke: Array = [_ring(1.475, 0.017, -108, 108, 26, dip), _ring(1.52, 0.018, -108, 108, 26), _ring(1.565, 0.018, -108, 108, 26), _ring(1.612, 0.016, -108, 108, 26)]
	B.cloth("Yoke", yoke, "coat", Vector3(0, 0, 1.4), 0.010)
	f.pipe("YokeTrim", yoke[0], 0.0060, 0.0060, {"mat": "gold", "seg": 6, "steps": 1})
	f.pipe("CoatSeam", _ring(1.312, 0.013, -139, 139, 26), 0.0070, 0.0070, {"mat": "coat2", "seg": 6, "steps": 1})
	for sx in [1.0, -1.0]:
		var line: Array = []
		for z in [1.605, 1.56, 1.50, 1.43, 1.37, 1.325]:
			line.append(_on(33.0 * sx, z, 0.026 if z > 1.46 else 0.016)[0])
		f.pipe("BackStrap", line, 0.014, 0.014, {"mat": "leather", "seg": 6, "steps": 1, "flat": 0.32, "hint": Vector3(0, 1, 0)})
		var bk := _on(33.0 * sx, 1.482, 0.034)
		B.buckle("BackBuckle", bk[0], bk[1], 0.046, 0.034)
		# the breast: a buckled tab at the collarbone, a flap pocket, studs down the edge
		var tab: Array = []
		for a in [113.0, 121.0, 129.0, 137.0]:
			tab.append(_on(a * sx, 1.545, 0.030)[0])
		f.pipe("CollarTab", tab, 0.012, 0.012, {"mat": "leather", "seg": 6, "steps": 1, "flat": 0.32, "hint": Vector3(0, -1, 0)})
		var cb := _on(127.0 * sx, 1.545, 0.036)
		B.buckle("CollarBuckle", cb[0], cb[1], 0.036, 0.032)
		var pk := _on(107.0 * sx, 1.400, 0.006)
		B.pocket("BreastPocket", pk[0], pk[1], 0.060, 0.078, "coat", "gold", 0.014)
		for z in [1.36, 1.28, 1.20, 1.13]:
			var st := _on((Pirate._mantle(z, COAT)[3] - 6.0) * sx, z, 0.018)
			f.lathe("CoatStud", st[0], st[1], [[0.008, -0.004], [0.008, 0.003], [0.005, 0.006], [0.0, 0.007]], {"mat": "gold", "seg": 8})
	# the cowl: the hood's foot, lying in heavy folds round the shoulders
	var cowl: Array = []
	for q in [[1.560, 0.226, 0.176, 0.006, 150], [1.588, 0.214, 0.170, 0.010, 152], [1.612, 0.190, 0.158, 0.016, 154], [1.634, 0.168, 0.150, 0.022, 156], [1.650, 0.150, 0.142, 0.026, 156]]:
		cowl.append(Automaton.arc(Vector3(0, q[3], q[0]), q[1], q[2], -q[4], q[4], 30))
	for j in cowl.size():
		for i in 31:
			var a := i / 30.0
			cowl[j][i] += Vector3(0, 0, 0.012 * sin(a * 19.0 + j * 1.1)) + Vector3(cowl[j][i].x, cowl[j][i].y, 0).normalized() * 0.006 * sin(a * 13.0 + j * 2.0)
	B.cloth("Cowl", cowl, "coat", Vector3(0, 0, 1.4), 0.014, false, 0, "gold", "coat2")
	f.pipe("CowlTrim", cowl[0], 0.0055, 0.0055, {"mat": "gold", "seg": 6, "steps": 1})
	# ---- the crossed straps over its belly, a ring where they meet; the belt round the coat
	k.bone("spine")
	for sx in [1.0, -1.0]:
		var line: Array = []
		for q in [[-0.130, 1.232, -0.092], [-0.085, 1.206, -0.122], [0.0, 1.158, -0.134 - 0.004 * sx], [0.085, 1.108, -0.130], [0.135, 1.080, -0.112]]:
			line.append(Vector3(q[0] * sx, q[2], q[1]))
		f.pipe("Strap", line, 0.0175, 0.0175, {"mat": "leather", "seg": 6, "steps": 2, "flat": 0.30, "hint": Vector3(0, -1, 0)})
		for q in [[-0.072, 1.199, -0.133]]:
			B.buckle("StrapBuckle", Vector3(q[0] * sx, q[2], q[1]), Vector3(-0.35 * sx, -1, 0), 0.036, 0.044, "gold", Vector3(0.45 * sx, 0, 1))
	var hub := Vector3(0, -0.146, 1.158)
	f.lathe("StrapHub", hub, Vector3(0, -1, 0), [[0.036, -0.012], [0.036, 0.004], [0.031, 0.009], [0.024, 0.009], [0.021, 0.004], [0.0, 0.004]], {"mat": "gold", "seg": 6})
	k.bone("pelvis")
	var W = B.F.Cyl.new([[1.13, 0, 0.004, 0.214, 0.214, 0.166, 0.172, 2.2], [1.02, 0, 0.004, 0.220, 0.220, 0.170, 0.176, 2.2]])
	B.strap_belt("Belt", W, 1.090, 0.052, 180.0)
	for a in [42.0, -42.0, 146.0, -146.0]:
		B.buckle("BeltLoop", W.at(Vector2(a, 1.090)) + W.out(Vector2(a, 1.090)) * 0.012, W.out(Vector2(a, 1.090)), 0.034, 0.074)
	B.buckle("Buckle", W.at(Vector2(0, 1.090)) + Vector3(0, -0.012, 0), Vector3(0, -1, 0), 0.084, 0.074)
	# ---- the skirts: to the ankles in deep pleats, a vent behind each hip, hems and edges piped; pockets on the hips
	k.bone("coat.B")
	_skirt("TailBack", -62, 62, HEM_B, FOLD_B, false)
	for sx in [1.0, -1.0]:
		k.bone("coat.B")
		var u: float = 0.5 + 0.27 * sx
		var pb: Vector3 = PeopleBody.tail_at(-62, 62, TOP, HEM_B, u, 0.23, FOLD_B)
		B.pocket("PocketBack", pb + Vector3(0.0, 0.010, 0), Vector3(pb.x * 0.9, pb.y * 1.3, 0.05), 0.118, 0.150, "coat", "gold", 0.026)
		k.bone("coat" + (".L" if sx > 0 else ".R"))
		_skirt("TailSide", 44 * sx, [139 * sx, 152 * sx], HEM_S, FOLD_S, true)
		for q in [[0.40, 0.205, 0.120, 0.150, 0.028], [0.74, 0.185, 0.088, 0.112, 0.022]]:
			var ps: Vector3 = PeopleBody.tail_at(44 * sx, [139 * sx, 152 * sx], TOP, HEM_S, q[0], q[1], FOLD_S)
			B.pocket("Pocket", ps + Vector3(ps.x, ps.y, 0).normalized() * 0.008, Vector3(ps.x / 0.055, ps.y / 0.036, 0.6), q[2], q[3], "coat", "gold", q[4])


func _skirt(name: String, a0, a1, hem: Array, o: Dictionary, edge: bool) -> void:
	var f = B.f
	var rings: Array = PeopleBody.tail_rings(a0, a1, TOP, hem, o)
	B.cloth(name, rings, "coat", Vector3(0, 0, 0.6), 0.012, false, 0, "gold", "coat2")
	f.mx = 1.0
	f.pipe(name + "Hem", rings[-1], 0.0085, 0.0085, {"mat": "gold", "seg": 6, "steps": 1})
	f.pipe(name + "Stitch", (rings[-2] as Array).map(func(p): return p + Vector3(p.x, p.y, 0).normalized() * 0.0065 - Vector3(0, 0, 0.045)), 0.0030, 0.0030, {"mat": "gold", "seg": 5, "steps": 1})
	for i in ([0, -1] if edge else [0]):
		f.pipe(name + "Trim", rings.map(func(r): return r[i]), 0.0070, 0.0070, {"mat": "gold", "seg": 6, "steps": 1})


## The sleeve over the upper arm: cloth gathered in folds, pushed up over the elbow in rolls (its fore part: _cuff).
func _sleeve(_T) -> void:
	var f = B.f
	var x: float = k.SHOULDER.x
	var wr := func(p: Vector3) -> float:
		var a := atan2(p.y, p.x - x)
		return 0.0062 * sin((p.z * 62.0) + 1.8 * sin(a + 0.6)) * smoothstep(1.46, 1.36, p.z) + 0.004 * sin(p.z * 105.0 - 2.4 * sin(a - 0.8))
	var T = B.F.Cyl.new([[1.545, x - 0.012, 0, 0.040, 0.050, 0.046, 0.050, 2.2], [1.50, x, 0, 0.080, 0.074, 0.084, 0.088, 2.3], [1.44, x, 0, 0.086, 0.074, 0.088, 0.092, 2.3], [1.34, x, 0, 0.079, 0.068, 0.080, 0.082, 2.3], [1.25, x, 0, 0.074, 0.066, 0.076, 0.078, 2.3], [1.19, x, 0, 0.066, 0.062, 0.070, 0.070, 2.2]])
	f.core("Sleeve", T, 1.540, 1.192, {"seg": 22, "nv": 20, "mat": "coat", "lift": wr})


func _cuff() -> void:
	var f = B.f
	var x: float = k.SHOULDER.x
	var wr := func(p: Vector3) -> float: return 0.006 * sin(p.z * 88.0 + 2.2 * sin(atan2(p.y, p.x - x)))
	var T = B.F.Cyl.new([[1.255, x, 0, 0.068, 0.062, 0.070, 0.082, 2.2], [1.215, x, 0, 0.082, 0.074, 0.084, 0.100, 2.3], [1.14, x, 0, 0.099, 0.084, 0.096, 0.106, 2.4], [1.105, x, 0, 0.102, 0.084, 0.099, 0.104, 2.4]])
	f.core("SleeveFore", T, 1.253, 1.108, {"seg": 22, "nv": 9, "mat": "coat", "lift": wr})
	B.trim("SleeveCuff", T, B.F.uvs(range(0, 360, 18).map(func(a): return [a, 1.118 + 0.010 * sin(deg_to_rad(a) + 0.8)])), 0.034, {"mat": "coat", "h": 0.013, "closed": true, "r": 0.005})
	B.trim("CuffTrim", T, B.F.uvs(range(0, 360, 18).map(func(a): return [a, 1.102 + 0.010 * sin(deg_to_rad(a) + 0.8)])), 0.007, {"mat": "gold", "h": 0.0155, "closed": true})


## The pauldron: a faceted steel cap standing over the coat, a lit window in a dark frame on it.
func _cap(S) -> void:
	var f = B.f
	var F = B.F
	f.ball("PauldronBed", S, {"inset": 0.013, "seg": 18, "nv": 10, "dip": func(d: Vector3) -> float: return 0.05 * smoothstep(-0.1, -0.8, d.x) + 0.05 * smoothstep(-0.45, -0.9, d.z)})
	B.P("PauldronTop", S, F.uvs([[-0.62, 1.22], [0.62, 1.22], [0.98, 0.70], [0.62, 0.36], [-0.62, 0.36], [-0.98, 0.70]]), "armor", 0.016, {"sink": 0.016, "r": 0.004})
	for sd in [1.0, -1.0]:
		B.P("PauldronSide", S, F.uvs([[1.06 * sd, 0.66], [1.34 * sd, 0.24], [1.24 * sd, -0.50], [0.72 * sd, -0.72], [0.56 * sd, -0.30], [0.70 * sd, 0.30]]), "armor", 0.014, {"sink": 0.016, "r": 0.004})
	B.P("PauldronFace", S, F.uvs([[-0.58, 0.29], [0.58, 0.29], [0.46, -0.32], [0.28, -0.52], [-0.28, -0.52], [-0.46, -0.32]]), "armor2", 0.018, {"sink": 0.016, "r": 0.004})
	B.P("PauldronWindow", S, F.uvs([[-0.36, 0.12], [0.36, 0.12], [0.30, -0.18], [0.18, -0.30], [-0.18, -0.30], [-0.30, -0.18]]), "joint", 0.0205, {"sink": 0.006, "fil": 0.003})
	f.panel("PauldronGlow", S, F.uvs([[-0.27, 0.05], [0.27, 0.05], [0.22, -0.14], [0.13, -0.22], [-0.13, -0.22], [-0.22, -0.14]]), {"mat": "glow", "h": 0.0225, "gap": 0.0, "r": 0.002, "fil": 0.003, "sink": 0.004, "step": 0.03, "lean": true})
	B.P("PauldronFoot", S, F.uvs([[-0.66, -0.79], [-0.26, -0.60], [0.26, -0.60], [0.66, -0.79], [0.50, -1.10], [-0.50, -1.10]]), "armor", 0.013, {"sink": 0.016, "r": 0.004})
	for q in [[-0.46, 1.04], [0.46, 1.04], [0.98, -0.34], [-0.98, -0.34]]:
		var uv := Vector2(q[0], q[1])
		f.lathe("PauldronBolt", S.at(uv) + F.nrm(S, uv) * 0.014, F.nrm(S, uv), [[0.0085, -0.003], [0.0085, 0.003], [0.006, 0.005], [0.0, 0.005]], {"mat": "red", "seg": 8})


## The jewel at its breast: an orange drop in a steel setting, a smaller light under it.
func _jewel() -> void:
	var f = B.f
	var F = B.F
	f.mx = 1.0
	var C = B._chest()
	B.P("JewelPlate", C, F.see(C.f, F.sym([[0.0, 1.566], [0.030, 1.556], [0.046, 1.500], [0.026, 1.430], [0.0, 1.404]])), "armor2", 0.022, {"sink": 0.020, "r": 0.004, "fil": 0.004})
	B.P("JewelFrame", C, F.see(C.f, F.sym([[0.0, 1.540], [0.016, 1.514], [0.021, 1.484], [0.0, 1.444]])), "gold", 0.0255, {"sink": 0.006, "fil": 0.002, "step": 0.03})
	f.panel("Jewel", C, F.see(C.f, F.sym([[0.0, 1.528], [0.010, 1.508], [0.014, 1.484], [0.0, 1.456]])), {"mat": "glow", "h": 0.030, "gap": 0.0, "r": 0.005, "fil": 0.002, "sink": 0.006, "step": 0.03})
	f.panel("JewelHot", C, F.see(C.f, F.sym([[0.0, 1.512], [0.005, 1.500], [0.006, 1.486], [0.0, 1.474]])), {"mat": "glow_y", "h": 0.0315, "gap": 0.0, "r": 0.001, "fil": 0.001, "sink": 0.004, "step": 0.03, "lean": true})


func build(kit = null) -> void:
	if kit != null:
		k = kit
	A.k = k
	pirate.k = k
	mn.k = k
	materials()
	var plain := func(_f, _r, _s): pass
	mn.STYLE = {"boots": true, "bare": true, "medal": _jewel, "cap": _cap, "upper": _sleeve, "thigh": plain, "pec": plain}
	B = PeopleBody.new(mn)
	B.legs()
	B.torso()
	head()
	B.arms()
	B.both(_cuff, "fore")
	coat()
	mn.STYLE = {}           # (its callables hold this skin: no cycle left behind)
	B = null
