extends RefCounted
## The automaton (you on foot) - the port of external/blender/automaton/automaton.py: cream ceramic armour over a dark
## slate frame, red panels, orange lights, a long cream-and-orange rifle. Built from the kit's parts (kit.gd), each on
## one bone of the rig.
##
## The frame (legs / body / arms - the old one, kept here) is shared: the pirate, Kilon and the Minoan androids wear it
## in their own colours (the same material keys). The automaton itself wears its own body (aut_body.gd: build()). The
## makers skin / drape / cable (surfaces through rings of points: cloth, hoods, hat brims, hoses) are here for every
## skin (pirate.gd extends this script: `extends "res://scripts/world/models/android/skins/automaton.gd"`).
##
## A skin's interface (build.gd calls it): materials(kit), build(kit); its data: GUN_HAND_R / GUN_HAND_L (Vector3, the
## gun bone's axes), GUN_FOLD ({bone: {"pivot": Vector3, "parent"?: bone, "moves": [{"span": [from, to], "slide"?:
## Vector3, "axis"?: Vector3, "angle"?: degrees}]}}), POD (the same, {"parent", "at", "y", "z", "moves"?}: the thigh's
## axes as (out, forward, down)), GEAR ({id: [bone prefixes]}), EXTRA_BONES (none here).

const AutBody := preload("res://scripts/world/models/android/skins/aut_body.gd")
const MOVES := "res://scripts/world/models/android/moves.gd"

var k                       # the kit (kit.gd) of the build under way

var KNEE_Z := 0.99 - 0.45   # kit.HIP_Z - kit.THIGH
var AZ := 0.99 - 0.45 - 0.43   # kit.ANKLE_Z

const TRI := [[-1.0, 1.0], [1.0, 1.0], [0.0, -0.9]]
var MARK := "tri"               # the pauldrons' mark: the automaton's red triangles, or a skin's own (PAULDRON_MARK)
var PAULDRON_MARK := [null]     # (a Callable (pd, x, sx, S))


func materials(kit = null) -> void:
	if kit != null:
		k = kit
	# (the palette of the user's reference sheet, 2026-12-05: cream ceramic, dark red, gold, warm dark slate, cyan and amber lights)
	k.M.merge({
		"armor": k.mat_toon("AUT_Armor", "#e8cc9c", {"shade": 0.60, "hi": 0.05, "tint": [0.95, 0.9, 0.96]}),
		"armor2": k.mat_toon("AUT_Armor2", "#d2bc96", {"shade": 0.62, "tint": [0.93, 0.9, 1.0]}),
		"joint": k.mat_toon("AUT_Joint", "#292b36", {"shade": 0.62}),
		"grey": k.mat_toon("AUT_Grey", "#454653", {"shade": 0.66}),
		"red": k.mat_toon("AUT_Red", "#8b2a2a", {"shade": 0.68, "hi": 0.06, "tint": [0.95, 0.85, 0.9]}),
		"red2": k.mat_toon("AUT_Red2", "#6e1612", {"shade": 0.7}),
		"gold": k.mat_toon("AUT_Gold", "#d79a3c", {"shade": 0.7, "hi": 0.2}),
		"glow": k.mat_glow("AUT_Glow", "#ff6a00", 0.7),
		"glow_y": k.mat_glow("AUT_GlowY", "#ffa010", 0.8),
		"glow_c": k.mat_glow("AUT_GlowCyan", "#00d9e8", 1.4),
		"gun": k.mat_toon("AUT_Gun", "#454a5a", {"shade": 0.62, "hi": 0.12}),
		"gun_o": k.mat_toon("AUT_GunOrange", "#f29418", {"shade": 0.72}),
		"visor": k.mat_toon("AUT_VisorGunmetal", "#171a26", {"shade": 0.6, "hi": 0.2}),     # (the eyes' dark glass)
		"ink": k.mat_outline(),
	}, true)


static func _scale(pts: Array, sx: float, sy = null) -> Array:
	var y: float = sx if sy == null else sy
	var out: Array = []
	for p in pts:
		out.append([p[0] * sx, p[1] * y])
	return out


## A decal on a curved part: cut twice (16 triangles a triangle - the kit's 3 cuts make 64).
func dec(name: String, pts: Array, at, normal, target, o := {}):
	return k.decal(name, pts, at, normal, target, {"cuts": 2}.merged(o, true))


# ---------------------------------------------------------------- makers for every skin

## A surface through rings of points (every ring the same count, in order). closed: each ring a loop (caps: its two
## ends filled) - else a sheet. thick: both its sides; split: edges sharper than this (degrees) stay sharp; skip:
## (ring, column) quads left out; lining: the material of its other side (with thick), the side facing `inside`.
func skin(name: String, rings: Array, mat = "armor", closed = true, caps = false, thick = 0.0, smooth = true, split = 0.0,
		skip = [], lining = null, inside = null, o := {}):
	var a: Dictionary = k._kw(["mat", "armor", "closed", true, "caps", false, "thick", 0.0, "smooth", true, "split", 0.0,
		"skip", [], "lining", null, "inside", null], [mat, closed, caps, thick, smooth, split, skip, lining, inside], o)
	var bm = k.poly()
	var rows: Array = []
	for ring in rings:
		var row := PackedInt32Array()
		for p in ring:
			row.append(bm.add_vert(k._v3(p)))
		rows.append(row)
	var sk := {}
	for s in a["skip"]:
		sk[Vector2i(int(s[0]), int(s[1]))] = true
	var n: int = (rows[0] as PackedInt32Array).size()
	for kk in rows.size() - 1:
		for i in (n if a["closed"] else n - 1):
			if sk.has(Vector2i(kk, i)):
				continue
			var j := (i + 1) % n
			bm.add_face(PackedInt32Array([rows[kk][i], rows[kk][j], rows[kk + 1][j], rows[kk + 1][i]]))
	if a["caps"] and a["closed"]:
		var r0: PackedInt32Array = (rows[0] as PackedInt32Array).duplicate()
		r0.reverse()
		bm.add_face(r0)
		bm.add_face((rows[rows.size() - 1] as PackedInt32Array).duplicate())
	bm.remove_loose()
	var ms: Array = [a["mat"]]
	if a["lining"] != null:
		ms.append(a["lining"])
	var ob = k.mesh_object(name, bm, ms, {"smooth": a["smooth"], "outline": 0.0})
	if a["inside"] != null:                 # (its faces turned away from the inside)
		var c: Vector3 = k._v3(a["inside"])
		var me = ob.mesh
		var s := 0.0
		for i in me.f.size():
			s += (me.face_center(i) - c).dot(me.face_normal(i)) * me.face_area(i)
		if s < 0:
			me.reverse_faces()
	if a["thick"] > 0:
		ob.mods.append({"type": "solidify", "thick": a["thick"], "offset": 0.0, "mat_offset": 1 if a["lining"] != null else 0})
	if a["split"] > 0:
		ob.mods.append({"type": "split", "angle": a["split"]})
	return ob


## n + 1 points on an ellipse round c (x, y, z): the angles a0..a1 (degrees: 0 = behind, 90 = its left, 180 = in front).
static func arc(c, rx: float, ry: float, a0: float, a1: float, n: int, z = null) -> Array:
	var out: Array = []
	for i in n + 1:
		var a := deg_to_rad(a0 + (a1 - a0) * i / n)
		out.append(Vector3(c[0] + rx * sin(a), c[1] + ry * cos(a), c[2] if z == null else z))
	return out


## The rings of a hanging cloth panel (drape): rows + 1 of cols + 1 points, from the top (or t0) to the hem (or t1).
static func drape_rings(a0, a1, top: Array, hem: Array, cols = 10, rows = 6, pleat = 0.0, waves = 3.0, phase = 0.0, flare = 1.3,
		rag = null, t0 = 0.0, t1 = 1.0, grow = 0.0) -> Array:
	var rings: Array = []
	var A0: Array = [a0[0], a0[1]] if (a0 is Array or a0 is Vector2) else [a0, a0]
	var A1: Array = [a1[0], a1[1]] if (a1 is Array or a1 is Vector2) else [a1, a1]
	for kk in rows + 1:
		var t: float = t0 + (t1 - t0) * float(kk) / rows
		var f := pow(t, flare)
		var cx: float = top[0] + (hem[0] - top[0]) * f
		var cy: float = top[1] + (hem[1] - top[1]) * f
		var rx: float = top[2] + (hem[2] - top[2]) * f
		var ry: float = top[3] + (hem[3] - top[3]) * f
		var z: float = top[4] + (hem[4] - top[4]) * t
		var b0: float = A0[0] + (A0[1] - A0[0]) * t
		var b1: float = A1[0] + (A1[1] - A1[0]) * t
		var row: Array = []
		for i in cols + 1:
			var u: float = float(i) / cols
			var a := deg_to_rad(b0 + (b1 - b0) * u)
			var w: float = 1.0 + (pleat * t * cos(waves * TAU * u + phase) + grow) / maxf(rx, ry)
			var zz := z
			if rag != null and kk >= rows - 1 and t1 >= 1.0:
				zz -= rag[i % rag.size()] * (1.0 if kk == rows else 0.3)
			row.append(Vector3(cx + rx * w * sin(a), cy + ry * w * cos(a), zz))
		rings.append(row)
	return rings


## A hanging cloth panel: the arc a0..a1 (degrees round the body: 0 = behind, 90 = its left, 180 = in front; an end may
## be (at the top, at the hem)) of the ellipse top = (cx, cy, rx, ry, z), widening to hem = (cx, cy, rx, ry, z).
func drape(name: String, a0, a1, top: Array, hem: Array, mat = "coat", cols = 10, rows = 6, thick = 0.014, pleat = 0.0, waves = 3.0,
		phase = 0.0, flare = 1.3, rag = null, skip = [], split = 0.0, lining = null, t0 = 0.0, t1 = 1.0, grow = 0.0, o := {}):
	var a: Dictionary = k._kw(["mat", "coat", "cols", 10, "rows", 6, "thick", 0.014, "pleat", 0.0, "waves", 3.0, "phase", 0.0,
		"flare", 1.3, "rag", null, "skip", [], "split", 0.0, "lining", null, "t0", 0.0, "t1", 1.0, "grow", 0.0],
		[mat, cols, rows, thick, pleat, waves, phase, flare, rag, skip, split, lining, t0, t1, grow], o)
	var rings := drape_rings(a0, a1, top, hem, a["cols"], a["rows"], a["pleat"], a["waves"], a["phase"], a["flare"], a["rag"],
		a["t0"], a["t1"], a["grow"])
	return skin(name, rings, a["mat"], {"closed": false, "thick": a["thick"], "split": a["split"], "skip": a["skip"],
		"lining": a["lining"], "inside": Vector3(top[0], top[1], (top[4] + hem[4]) * 0.5) if a["lining"] != null else null})


## Points along the smooth curve through pts (Catmull-Rom).
static func _spline(pts: Array, steps: int) -> Array:
	var p: Array = []
	for q in pts:
		p.append(Vector3(q[0], q[1], q[2]) if not (q is Vector3) else q)
	p = [p[0] * 2 - p[1]] + p + [p[p.size() - 1] * 2 - p[p.size() - 2]]
	var out: Array = []
	for kk in range(1, p.size() - 2):
		for s in steps:
			var t := float(s) / steps
			out.append(0.5 * ((2 * p[kk]) + (-p[kk - 1] + p[kk + 1]) * t + (2 * p[kk - 1] - 5 * p[kk] + 4 * p[kk + 1] - p[kk + 2]) * t * t
				+ (-p[kk - 1] + 3 * p[kk] - 3 * p[kk + 1] + p[kk + 2]) * t * t * t))
	out.append(p[p.size() - 2])
	return out


## A hose along the smooth curve through pts, r0 thick at its start, r1 at its end (flat: its section's other half-size).
func cable(name: String, pts: Array, r0: float, r1 = null, mat = "joint", seg = 8, steps = 4, flat = 1.0, hint = Vector3(0.3, 0.2, 1.0), o := {}):
	var a: Dictionary = k._kw(["r1", null, "mat", "joint", "seg", 8, "steps", 4, "flat", 1.0, "hint", Vector3(0.3, 0.2, 1.0)],
		[r1, mat, seg, steps, flat, hint], o)
	var rr1: float = r0 if a["r1"] == null else a["r1"]
	var path := _spline(pts, a["steps"])
	var rings: Array = []
	var side = null
	var sg: int = a["seg"]
	var fl: float = a["flat"]
	for kk in path.size():
		var c: Vector3 = path[kk]
		var d: Vector3 = (path[mini(kk + 1, path.size() - 1)] - path[maxi(kk - 1, 0)]).normalized()
		if side == null:
			side = d.cross(k._v3(a["hint"]))
			if side.length() < 1e-4:
				side = k.orthogonal(d)
		side = (side - d * side.dot(d)).normalized()
		var up: Vector3 = d.cross(side)
		var r: float = r0 + (rr1 - r0) * kk / (path.size() - 1)
		var ring: Array = []
		for i in sg:
			ring.append(c + side * (cos(TAU * i / sg) * r) + up * (sin(TAU * i / sg) * r * fl))
		rings.append(ring)
	return skin(name, rings, a["mat"], {"closed": true, "caps": true})


# ---------------------------------------------------------------- the frame (the pirate's, Kilon's...)

func legs(sx: float, sf: String) -> void:
	var hx: float = k.HIP_X * sx
	# ---- thigh: a full plate, widest below the hip, a long panel down its outside
	k.bone("thigh" + sf)
	k.ball("Hip", Vector3(hx, 0, k.HIP_Z), 0.082, "joint")
	k.loft("ThighCore", Vector3(hx, 0.005, k.HIP_Z - 0.03), Vector3(hx, 0.0, KNEE_Z + 0.02), [[0, 0.070, 0.074], [1, 0.048, 0.052]], {"mat": "joint", "seg": 14})
	var th = k.loft("ThighArmor", Vector3(hx + 0.020 * sx, -0.006, k.HIP_Z - 0.03), Vector3(hx + 0.004 * sx, -0.004, KNEE_Z + 0.095),
		[[0, 0.058, 0.068, 3.4], [0.14, 0.078, 0.088, 4.2], [0.36, 0.083, 0.094, 4.2, 0, 0.004], [0.72, 0.070, 0.080, 3.8],
		[1, 0.055, 0.064, 3.2]], {"cap": 0.7})
	k.plate("ThighPlate", [[0, 0.115], [0.04, 0.085], [0.032, -0.07], [0, -0.10], [-0.032, -0.07], [-0.04, 0.085]],
		Vector3(hx + 0.022 * sx, -0.092, 0.80), Vector3(0.12 * sx, -1, 0.05), {"thick": 0.02, "mat": "armor", "bevel": 0.007})
	k.tube("HipDisc", Vector3(hx + 0.085 * sx, 0.0, k.HIP_Z - 0.035), Vector3(hx + 0.112 * sx, 0.0, k.HIP_Z - 0.035), 0.05, 0.044, {"mat": "armor2", "seg": 14})
	k.tube("HipDiscIn", Vector3(hx + 0.108 * sx, 0.0, k.HIP_Z - 0.035), Vector3(hx + 0.118 * sx, 0.0, k.HIP_Z - 0.035), 0.024, {"mat": "joint", "seg": 10})
	k.tube("ThighBand", Vector3(hx, -0.004, KNEE_Z + 0.105), Vector3(hx, -0.004, KNEE_Z + 0.062), 0.059, 0.054, {"mat": "grey", "seg": 14})
	var side := [[0, 0.125], [0.036, 0.085], [0.03, -0.09], [0, -0.125], [-0.03, -0.09], [-0.036, 0.085]]
	dec("ThighSide", _scale(side, 1.22, 1.12), Vector3(hx + 0.09 * sx, -0.02, 0.765), Vector3(sx, -0.35, 0), th, {"mat": "joint", "outline": 0, "offset": 0.002,
		"thick": 0.004})
	dec("ThighRed", side, Vector3(hx + 0.09 * sx, -0.02, 0.765), Vector3(sx, -0.35, 0), th, {"offset": 0.006})
	dec("ThighSlot", [[-0.012, 0.04], [0.012, 0.04], [0.009, -0.04], [-0.009, -0.04]],
		Vector3(hx - 0.02 * sx, -0.085, 0.655), Vector3(-0.2 * sx, -1, 0), th, {"mat": "joint", "outline": 0, "cuts": 1})
	dec("ThighGlow", [[-0.005, 0.022], [0.005, 0.022], [0.005, -0.022], [-0.005, -0.022]],
		Vector3(hx - 0.02 * sx, -0.085, 0.645), Vector3(-0.2 * sx, -1, 0), th, {"mat": "glow", "offset": 0.009, "outline": 0, "cuts": 1})
	# ---- shin: the knee's cap, a greave swelling at the calf and flaring at the ankle
	k.bone("shin" + sf)
	k.ball("Knee", Vector3(hx, 0.0, KNEE_Z), 0.058, "joint")
	k.box("KneeCap", Vector3(0.088, 0.05, 0.125), Vector3(hx, -0.062, KNEE_Z + 0.006), {"taper": [[0.72, 1.0], [0.6, 0.7]], "r": k.rot(8), "bevel": 0.014})
	k.box("KneeLight", Vector3(0.014, 0.012, 0.022), Vector3(hx, -0.089, KNEE_Z - 0.012), {"mat": "glow", "r": k.rot(8), "bevel": 0.0})
	k.tube("KneeBolt", Vector3(hx - 0.064, 0, KNEE_Z), Vector3(hx + 0.064, 0, KNEE_Z), 0.026, {"mat": "grey"})
	k.loft("ShinCore", Vector3(hx, 0.004, KNEE_Z - 0.03), Vector3(hx, 0.004, AZ + 0.02), [[0, 0.05, 0.055], [1, 0.04, 0.045]], {"mat": "joint", "seg": 14})
	var sh = k.loft("Greave", Vector3(hx, -0.004, KNEE_Z - 0.075), Vector3(hx, 0.002, AZ + 0.04),
		[[0, 0.048, 0.056, 3], [0.16, 0.066, 0.080, 3.2, 0, -0.012], [0.42, 0.070, 0.086, 3.2, 0, -0.016],
		[0.78, 0.055, 0.064, 3, 0, -0.004], [1, 0.064, 0.074, 3.5]], {"cap": 0.6})
	k.loft("AnkleCuff", Vector3(hx, 0.002, AZ + 0.085), Vector3(hx, 0.002, AZ + 0.03), [[0, 0.062, 0.071, 3.4], [1, 0.071, 0.082, 3.6]], {"mat": "armor2", "seg": 16})
	k.plate("ShinPlate", [[0, 0.11], [0.032, 0.07], [0.024, -0.09], [0, -0.115], [-0.024, -0.09], [-0.032, 0.07]],
		Vector3(hx, -0.081, 0.345), Vector3(0, -1, 0.06), {"thick": 0.022, "mat": "armor", "bevel": 0.007})
	dec("ShinStrip", [[-0.006, 0.07], [0.006, 0.07], [0.006, -0.07], [-0.006, -0.07]],
		Vector3(hx + 0.06 * sx, -0.01, 0.33), Vector3(sx, -0.25, 0), sh, {"mat": "glow", "outline": 0.002, "cuts": 1})
	dec("ShinRed", [[0, 0.09], [0.036, 0.01], [0.0, -0.085], [-0.036, 0.01]],
		Vector3(hx + 0.046 * sx, -0.06, 0.31), Vector3(0.75 * sx, -1, 0), sh)
	k.box("ShinLight", Vector3(0.01, 0.01, 0.028), Vector3(hx, -0.097, 0.33), {"mat": "glow", "bevel": 0.0})
	dec("CalfDark", [[-0.03, 0.11], [0.03, 0.11], [0.022, -0.11], [-0.022, -0.11]],
		Vector3(hx, 0.08, 0.34), Vector3(0, 1, 0), sh, {"mat": "joint", "offset": 0.002, "thick": 0.004})
	dec("CalfGlow", [[-0.011, 0.085], [0.011, 0.085], [0.011, -0.085], [-0.011, -0.085]],
		Vector3(hx, 0.08, 0.34), Vector3(0, 1, 0), sh, {"mat": "glow", "outline": 0.003, "offset": 0.006, "cuts": 1})
	# ---- foot: a heavy boot in plates
	k.bone("foot" + sf)
	k.ball("Ankle", Vector3(hx, 0.0, AZ), 0.05, "joint")
	k.box("Sole", Vector3(0.118, 0.305, 0.034), Vector3(hx, -0.072, 0.017), {"mat": "joint", "taper": [0.94, 0.97], "bevel": 0.008})
	k.box("Heel", Vector3(0.106, 0.11, 0.10), Vector3(hx, 0.042, 0.08), {"taper": [0.85, 0.75]})
	k.box("Boot", Vector3(0.114, 0.16, 0.095), Vector3(hx, -0.068, 0.078), {"taper": [0.82, 0.82], "shear": [0, 0.028]})
	k.box("Toe", Vector3(0.112, 0.115, 0.062), Vector3(hx, -0.172, 0.064), {"taper": [0.8, 0.55], "shear": [0, 0.026]})
	k.box("ToeRed", Vector3(0.074, 0.05, 0.03), Vector3(hx, -0.146, 0.116), {"mat": "red", "r": k.rot(-22), "bevel": 0.006, "outline": 0.004})
	k.box("AnkleGuard", Vector3(0.10, 0.03, 0.10), Vector3(hx, -0.062, AZ + 0.05), {"taper": [0.7, 1.0], "r": k.rot(14)})
	k.box("BootSide", Vector3(0.012, 0.10, 0.03), Vector3(hx + 0.056 * sx, 0.01, 0.062), {"mat": "red", "bevel": 0.004, "r": k.rot(-12)})
	k.box("HeelDark", Vector3(0.06, 0.012, 0.05), Vector3(hx, 0.094, 0.085), {"mat": "joint", "bevel": 0.004})


func body() -> void:
	# ---- pelvis: the dark hips, a wedge in front, plates at the sides and behind
	k.bone("pelvis")
	k.loft("Hips", Vector3(0, 0.005, 0.90), Vector3(0, 0.005, 1.085), [[0, 0.10, 0.085, 3], [0.5, 0.160, 0.105, 3], [1, 0.125, 0.092, 3]], {"mat": "joint"})
	k.box("Cod", Vector3(0.115, 0.07, 0.18), Vector3(0, -0.088, 0.972), {"taper": [[0.38, 0.8], [1.0, 1.0]], "r": k.rot(-10), "bevel": 0.014})
	k.box("CodRed", Vector3(0.03, 0.02, 0.07), Vector3(0, -0.126, 0.985), {"mat": "joint", "r": k.rot(-10), "bevel": 0.004, "outline": 0.003})
	k.loft("Belt", Vector3(0, 0.004, 1.052), Vector3(0, 0.004, 1.102), [[0, 0.148, 0.108, 3.6], [1, 0.146, 0.107, 3.6]], {"mat": "armor2", "seg": 24})
	k.box("Buckle", Vector3(0.075, 0.03, 0.06), Vector3(0, -0.106, 1.078), {"mat": "grey", "bevel": 0.01})
	k.box("BuckleIn", Vector3(0.04, 0.012, 0.03), Vector3(0, -0.122, 1.078), {"mat": "joint", "bevel": 0.004})
	for sx in [1.0, -1.0]:
		k.box("HipPlate", Vector3(0.05, 0.16, 0.16), Vector3(0.158 * sx, 0.0, 0.998), {"taper": [[0.7, 0.7], [1.0, 1.0]], "r": k.rot(0, 10 * sx), "bevel": 0.016})
		k.box("HipRed", Vector3(0.012, 0.06, 0.075), Vector3(0.186 * sx, 0.0, 1.008), {"mat": "red", "r": k.rot(0, 10 * sx), "bevel": 0.004, "outline": 0.003})
		k.box("FrontTasset", Vector3(0.075, 0.03, 0.115), Vector3(0.092 * sx, -0.094, 1.0), {"taper": [[0.6, 1.0], [1.0, 1.0]], "r": k.rot(-8, 0, -14 * sx), "bevel": 0.01})
		k.box("Rear", Vector3(0.105, 0.05, 0.14), Vector3(0.062 * sx, 0.09, 0.975), {"taper": [[0.6, 0.8], [1.0, 1.0]], "r": k.rot(12, 0, 8 * sx), "bevel": 0.016})
	# ---- spine: the dark waist, its plates
	k.bone("spine")
	k.loft("Waist", Vector3(0, 0.0, 1.07), Vector3(0, 0.0, 1.30), [[0, 0.115, 0.086, 3], [0.5, 0.105, 0.08, 3], [1, 0.135, 0.10, 3]], {"mat": "joint"})
	for kk in 2:
		k.box("Abs", Vector3(0.125 + kk * 0.03, 0.032, 0.062), Vector3(0, -0.074 - kk * 0.008, 1.14 + kk * 0.076), {"mat": "armor2", "bevel": 0.012,
			"taper": [[0.78, 1.0], [1.0, 1.0]]})
	for sx in [1.0, -1.0]:
		k.box("Flank", Vector3(0.035, 0.11, 0.12), Vector3(0.112 * sx, 0.0, 1.19), {"mat": "grey", "taper": [0.9, 0.8], "r": k.rot(0, -6 * sx)})
		k.box("Loin", Vector3(0.06, 0.03, 0.10), Vector3(0.05 * sx, 0.082, 1.19), {"mat": "armor2", "bevel": 0.01, "r": k.rot(4)})
	# ---- chest: a dark frame carrying the breastplate's two halves, the blades behind
	k.bone("chest")
	k.loft("ChestFrame", Vector3(0, 0.0, 1.27), Vector3(0, 0.0, 1.585),
		[[0, 0.138, 0.100, 3.2], [0.35, 0.180, 0.112, 3.2, 0, 0.002], [0.75, 0.190, 0.112, 3.2], [1, 0.14, 0.095, 3]],
		{"mat": "joint", "cap": 0.5})
	k.box("Collar", Vector3(0.20, 0.17, 0.06), Vector3(0, 0.01, 1.585), {"mat": "joint", "taper": [0.7, 0.75]})
	for sx in [1.0, -1.0]:
		var pec = k.loft("Pec", Vector3(0.094 * sx, -0.050, 1.318), Vector3(0.108 * sx, -0.026, 1.578),
			[[0, 0.058, 0.050, 3.4], [0.22, 0.086, 0.076, 3.6], [0.62, 0.098, 0.084, 3.6], [0.9, 0.092, 0.07, 3.4],
			[1, 0.08, 0.055, 3.2]], {"cap": 0.5})
		dec("PecRed", _scale(TRI, 0.022, 0.02), Vector3(0.15 * sx, -0.125, 1.515), Vector3(0.25 * sx, -1, 0.1), pec, {"cuts": 1})
		dec("PecSlot", [[-0.03, 0.007], [0.03, 0.007], [0.03, -0.007], [-0.03, -0.007]], Vector3(0.115 * sx, -0.125, 1.43), Vector3(0.1 * sx, -1, 0), pec,
			{"mat": "joint", "outline": 0, "cuts": 1})
		k.box("Rib", Vector3(0.095, 0.04, 0.05), Vector3(0.118 * sx, -0.088, 1.31), {"mat": "armor2", "r": k.rot(0, 0, -16 * sx), "bevel": 0.012,
			"taper": [[0.8, 1.0], [1.0, 1.0]]})
		k.box("SidePlate", Vector3(0.04, 0.15, 0.15), Vector3(0.186 * sx, 0.0, 1.41), {"taper": [[0.8, 0.8], [1.0, 1.0]], "bevel": 0.014})
		# shoulder blades, the plates from the neck to the shoulders
		k.loft("Blade", Vector3(0.094 * sx, 0.048, 1.33), Vector3(0.108 * sx, 0.036, 1.575),
			[[0, 0.058, 0.05, 3.4], [0.3, 0.088, 0.072, 3.6], [0.75, 0.096, 0.076, 3.6], [1, 0.08, 0.055, 3.2]], {"cap": 0.5})
		k.box("Trap", Vector3(0.12, 0.14, 0.05), Vector3(0.118 * sx, 0.0, 1.586), {"taper": [0.7, 0.8], "r": k.rot(0, 16 * sx), "bevel": 0.016})
	# the light in the middle of the chest
	k.tube("ChestRing", Vector3(0, -0.10, 1.40), Vector3(0, -0.147, 1.40), 0.046, 0.042, {"mat": "joint", "seg": 20})
	k.tube("ChestLight", Vector3(0, -0.135, 1.40), Vector3(0, -0.154, 1.40), 0.031, {"mat": "glow", "seg": 18, "outline": 0})
	k.tube("ChestCore", Vector3(0, -0.145, 1.40), Vector3(0, -0.160, 1.40), 0.015, {"mat": "glow_y", "seg": 12, "outline": 0})
	k.box("Gorget", Vector3(0.085, 0.04, 0.045), Vector3(0, -0.094, 1.562), {"bevel": 0.01, "taper": [[0.5, 1.0], [1.0, 0.8]], "r": k.rot(14)})
	k.box("Sternum", Vector3(0.03, 0.03, 0.10), Vector3(0, -0.112, 1.49), {"mat": "armor2", "bevel": 0.008, "taper": [[0.6, 1.0], [1.0, 1.0]]})
	# the spine's lights down the back
	k.box("BackSpine", Vector3(0.07, 0.05, 0.33), Vector3(0, 0.10, 1.42), {"mat": "joint", "bevel": 0.01})
	for kk in 4:
		var w := 0.05 - kk * 0.006
		k.box("BackGlow", Vector3(w, 0.02, 0.045), Vector3(0, 0.125, 1.535 - kk * 0.068), {"mat": "glow", "bevel": 0.004, "outline": 0.0025})


## The old helmet (the frame's): a smooth dome down into the mask, two slanted lights, red rings at the ears.
func head() -> void:
	k.bone("head")
	k.tube("Neck", Vector3(0, 0.012, 1.57), Vector3(0, 0.006, 1.68), 0.05, 0.048, {"mat": "joint"})
	k.loft("Skull", Vector3(0, 0.02, 1.645), Vector3(0, 0.022, 1.80), [[0, 0.054, 0.070, 2.6], [0.5, 0.076, 0.092, 2.6], [1, 0.08, 0.094, 2.6]], {"mat": "joint", "cap": 0.4})
	# the dome: tipped back a little, so its rim is a brow in front and comes down the nape behind
	var dome = k.loft("Dome", Vector3(0, 0.024, 1.768), Vector3(0, 0.05, 1.905),
		[[0, 0.090, 0.110, 2.4], [0.22, 0.094, 0.115, 2.3], [0.5, 0.088, 0.108, 2.2], [0.72, 0.074, 0.092, 2.1],
		[0.88, 0.052, 0.066, 2.0], [1, 0.022, 0.03, 2]], {"cap": 0.5, "seg": 24})
	k.loft("Nape", Vector3(0, 0.055, 1.662), Vector3(0, 0.045, 1.772), [[0, 0.056, 0.060, 2.6], [0.6, 0.082, 0.082, 2.5], [1, 0.09, 0.09, 2.4]], {"cap": 0.3})
	# the mask: from the brow to a narrow chin; the eyes' dark glass in it, their lights slanted
	var face = k.loft("Face", Vector3(0, -0.058, 1.640), Vector3(0, -0.05, 1.80),
		[[0, 0.020, 0.022, 3.4], [0.2, 0.034, 0.034, 3.4], [0.45, 0.056, 0.044, 3.4], [0.72, 0.074, 0.048, 3.2], [1, 0.078, 0.046, 3.0]],
		{"cap": 0.3, "seg": 24})
	for sx in [1.0, -1.0]:
		# (a decal facing forward has its x to the character's right: -sx puts the high corner outside)
		var so := [[-0.031, -0.020], [-0.030, -0.002], [0.026, 0.022], [0.038, 0.014], [0.034, -0.004], [0.004, -0.018]]
		var ey := [[-0.021, -0.011], [-0.019, -0.004], [0.02, 0.012], [0.027, 0.007], [0.006, -0.008]]
		var so2: Array = so.map(func(p): return [-p[0] * sx, p[1]])
		var ey2: Array = ey.map(func(p): return [-p[0] * sx, p[1]])
		if sx > 0:      # (Python's [::-int(sx)])
			so2.reverse()
			ey2.reverse()
		dec("EyeSocket", so2, Vector3(0.04 * sx, -0.105, 1.764), Vector3(0.3 * sx, -1, 0.0), face,
			{"mat": "visor", "offset": 0.001, "outline": 0, "thick": 0.004})
		dec("Eye", ey2, Vector3(0.04 * sx, -0.105, 1.764), Vector3(0.3 * sx, -1, 0.0), face,
			{"mat": "glow", "offset": 0.004, "outline": 0, "thick": 0.004, "cuts": 1})
		k.box("MouthSlit", Vector3(0.02, 0.008, 0.008), Vector3(0.024 * sx, -0.096, 1.692), {"mat": "joint", "bevel": 0.0, "r": k.rot(0, 20 * sx, -12 * sx)})
		k.box("CheekLine", Vector3(0.006, 0.03, 0.05), Vector3(0.064 * sx, -0.082, 1.715), {"mat": "joint", "bevel": 0.0, "r": k.rot(0, -22 * sx, 28 * sx)})
		# the ears: red rings on a dark seat
		k.tube("EarSeat", Vector3(0.07 * sx, 0.03, 1.757), Vector3(0.094 * sx, 0.03, 1.757), 0.054, 0.05, {"mat": "joint", "seg": 16})
		k.tube("Ear", Vector3(0.086 * sx, 0.03, 1.757), Vector3(0.106 * sx, 0.03, 1.757), 0.041, {"mat": "red", "seg": 16})
		k.tube("EarCap", Vector3(0.10 * sx, 0.03, 1.757), Vector3(0.114 * sx, 0.03, 1.757), 0.025, {"mat": "joint", "seg": 14})
		k.tube("EarDot", Vector3(0.11 * sx, 0.03, 1.757), Vector3(0.12 * sx, 0.03, 1.757), 0.011, {"mat": "glow", "seg": 8, "outline": 0})
	k.box("Nose", Vector3(0.022, 0.02, 0.12), Vector3(0, -0.098, 1.73), {"bevel": 0.006, "taper": [[0.7, 1.0], [1.0, 1.0]], "r": k.rot(-3)})
	k.box("Chin", Vector3(0.026, 0.012, 0.03), Vector3(0, -0.086, 1.66), {"mat": "joint", "bevel": 0.004})
	k.box("Brow", Vector3(0.15, 0.022, 0.016), Vector3(0, -0.092, 1.800), {"bevel": 0.006, "taper": [0.86, 1.0], "r": k.rot(12)})
	# the triangle on the forehead
	dec("BrowTri", _scale(TRI, 0.027, 0.025), Vector3(0, -0.072, 1.852), Vector3(0, -1, 0.5), dome, {"mat": "red", "up": Vector3(0, 0.5, 1)})
	dec("BrowTriIn", _scale(TRI, 0.013, 0.012), Vector3(0, -0.072, 1.856), Vector3(0, -1, 0.5), dome, {"mat": "armor", "up": Vector3(0, 0.5, 1), "offset": 0.009, "outline": 0,
		"cuts": 1})


## An arm: its pauldron, the upper arm, the forearm, the hand.
func arms(sx: float, sf: String) -> void:
	pauldron(sx, sf)
	upper_arm(sx, sf)
	forearm(sx, sf)
	hand(sx, sf)


func pauldron(sx: float, sf: String) -> void:
	var S: Vector3 = k.SHOULDER
	var x := S.x * sx
	k.bone("pauldron" + sf)
	var pd = k.loft("Pauldron", Vector3(x + 0.037 * sx, 0, S.z + 0.088), Vector3(x + 0.089 * sx, 0, S.z - 0.115),
		[[0, 0.036, 0.066, 4.0], [0.16, 0.070, 0.098, 4.6], [0.6, 0.078, 0.106, 4.6], [0.9, 0.068, 0.096, 4.2], [1, 0.054, 0.082, 3.8]],
		{"cap": 0.45, "seg": 24})
	k.loft("PauldronRim", Vector3(x + 0.077 * sx, 0, S.z - 0.072), Vector3(x + 0.089 * sx, 0, S.z - 0.122),
		[[0, 0.079, 0.107, 4.0], [1, 0.072, 0.101, 3.8]], {"mat": "armor2", "seg": 24})
	if MARK == "tri":
		dec("PauldronRed", _scale(TRI, 0.05, 0.048), Vector3(x + 0.15 * sx, 0.0, S.z - 0.036), Vector3(sx, -0.08, 0.1), pd)
		dec("PauldronIn", _scale(TRI, 0.023, 0.022), Vector3(x + 0.15 * sx, 0.0, S.z - 0.032), Vector3(sx, -0.08, 0.1), pd, {"mat": "red2", "offset": 0.009, "outline": 0,
			"cuts": 1})
		dec("PauldronTop", [[-0.088, 0.04], [0.088, 0.04], [0.078, -0.032], [-0.078, -0.032]],
			Vector3(x + 0.12 * sx, -0.005, S.z + 0.058), Vector3(sx, -0.1, 0.9), pd, {"up": Vector3(-sx, 0, 1.1), "offset": 0.003})
	else:
		(PAULDRON_MARK[0] as Callable).call(pd, x, sx, S)


func upper_arm(sx: float, sf: String) -> void:
	var S: Vector3 = k.SHOULDER
	var x := S.x * sx
	var ez: float = S.z - k.UPPER
	k.bone("upper" + sf)
	k.ball("Shoulder", Vector3(x, 0, S.z), 0.066, "joint")
	k.loft("UpperCore", Vector3(x, 0, S.z - 0.03), Vector3(x, 0, ez + 0.02), [[0, 0.046, 0.05], [1, 0.038, 0.042]], {"mat": "joint", "seg": 14})
	var up = k.loft("UpperArmor", Vector3(x + 0.016 * sx, 0, S.z - 0.115), Vector3(x + 0.01 * sx, 0, ez + 0.07),
		[[0, 0.046, 0.052, 3], [0.4, 0.055, 0.062, 3.2], [1, 0.042, 0.047, 3]], {"cap": 0.5})
	dec("UpperRed", [[-0.018, 0.04], [0.018, 0.04], [0.012, -0.04], [-0.012, -0.04]],
		Vector3(x + 0.07 * sx, 0.0, S.z - 0.2), Vector3(sx, -0.15, 0), up, {"cuts": 1})


## A guard swelling below the elbow.
func forearm(sx: float, sf: String) -> void:
	var S: Vector3 = k.SHOULDER
	var x := S.x * sx
	var ez: float = S.z - k.UPPER
	var wz: float = ez - k.FORE
	k.bone("fore" + sf)
	k.ball("Elbow", Vector3(x, 0.0, ez), 0.05, "joint")
	k.tube("ElbowBolt", Vector3(x - 0.054, 0, ez), Vector3(x + 0.054, 0, ez), 0.022, {"mat": "grey"})
	var fa = k.loft("Gauntlet", Vector3(x, -0.004, ez - 0.05), Vector3(x, -0.004, wz + 0.022),
		[[0, 0.044, 0.049, 3], [0.22, 0.062, 0.068, 3.2, -0.008 * sx], [0.55, 0.060, 0.064, 3.2, -0.006 * sx], [0.85, 0.049, 0.053, 3],
		[1, 0.045, 0.049, 3]], {"cap": 0.5})
	k.loft("ForeCore", Vector3(x, 0, ez - 0.02), Vector3(x, 0, wz), [[0, 0.04, 0.044], [1, 0.034, 0.038]], {"mat": "joint", "seg": 14})
	k.tube("Cuff", Vector3(x, -0.004, wz + 0.045), Vector3(x, -0.004, wz + 0.016), 0.05, 0.047, {"mat": "armor2", "seg": 14})
	dec("ForeStrip", [[-0.005, 0.05], [0.005, 0.05], [0.005, -0.05], [-0.005, -0.05]],
		Vector3(x + 0.02 * sx, -0.06, ez - 0.14), Vector3(0.3 * sx, -1, 0), fa, {"mat": "glow", "outline": 0.002, "cuts": 1})
	dec("ForeRed", [[0, 0.075], [0.024, 0.045], [0.018, -0.05], [0, -0.07], [-0.018, -0.05], [-0.024, 0.045]],
		Vector3(x + 0.07 * sx, -0.004, ez - 0.135), Vector3(sx, -0.2, 0), fa)
	dec("ForeDark", [[-0.022, 0.07], [0.022, 0.07], [0.016, -0.05], [-0.016, -0.05]],
		Vector3(x - 0.07 * sx, -0.004, ez - 0.15), Vector3(-sx, -0.2, 0), fa, {"mat": "joint", "outline": 0, "cuts": 1})


func hand(sx: float, sf: String) -> void:
	var S: Vector3 = k.SHOULDER
	var x := S.x * sx
	var wz: float = S.z - k.UPPER - k.FORE
	k.bone("hand" + sf)
	k.tube("Wrist", Vector3(x, 0, wz + 0.02), Vector3(x, 0, wz - 0.012), 0.038, {"mat": "joint"})
	k.box("Palm", Vector3(0.04, 0.085, 0.064), Vector3(x, -0.004, wz - 0.03), {"mat": "joint", "bevel": 0.01})
	k.box("HandBack", Vector3(0.018, 0.078, 0.058), Vector3(x + 0.024 * sx, -0.004, wz - 0.028), {"bevel": 0.006})
	k.box("Thumb", Vector3(0.03, 0.028, 0.05), Vector3(x - 0.005 * sx, -0.052, wz - 0.04), {"mat": "grey", "bevel": 0.008, "r": k.rot(20)})
	k.bone("fingers" + sf)
	for kk in 4:
		k.box("Finger", Vector3(0.032, 0.0185, 0.056 - 0.006 * absf(kk - 1.2)), Vector3(x, -0.036 + kk * 0.0212, wz - 0.084), {"mat": "grey", "bevel": 0.005})
	k.box("Knuckles", Vector3(0.02, 0.08, 0.022), Vector3(x + 0.02 * sx, -0.004, wz - 0.066), {"bevel": 0.006})


# ---------------------------------------------------------------- the rifle

const _G := Vector3(0, -0.4, 1.2)


## (the gun bone's axes at rest: x its side, y the muzzle, z its top) -> the armature's.
static func _L(c: Vector3) -> Vector3:
	return Vector3(_G.x - c.x, _G.y - c.y, _G.z + c.z)


func _B(name: String, size: Vector3, c: Vector3, mat = "gun", o := {}) -> void:
	if mat is Dictionary:
		o = mat
		mat = "gun"
	var kw := {"bevel": 0.006, "mat": mat}
	kw.merge(o, true)
	k.box(name, size, _L(c), kw)


func _T(name: String, a: Vector3, b_: Vector3, r1: float, r2 = null, mat = "gun", seg = 12, o := {}) -> void:
	var kw: Dictionary = k._kw(["r2", null, "mat", "gun", "seg", 12], [r2, mat, seg], o)
	k.tube(name, _L(a), _L(b_), r1, kw)


## On the gun bone: its head = the grip, its Y = the muzzle (world -Y at rest), Z = top, X its side (world -X at rest).
## A long cream-and-orange rifle of many pieces, each on a bone of its own so it can fold up for the hip (GUN_FOLD).
func rifle() -> void:
	var B := _B
	var T := _T
	# ---- the receiver (the gun bone): the action, the lower and its well, the rail, the fore-grip
	k.bone("gun")
	B.call("Receiver", Vector3(0.066, 0.29, 0.07), Vector3(0, 0.115, 0.088), {"mat": "armor", "bevel": 0.012})
	B.call("ReceiverStripe", Vector3(0.07, 0.20, 0.02), Vector3(0, 0.12, 0.068), {"mat": "gun_o", "bevel": 0.004, "outline": 0.003})
	for y in [0.0, 0.235]:
		B.call("ReceiverGroove", Vector3(0.068, 0.006, 0.05), Vector3(0, y, 0.09), {"mat": "gun", "bevel": 0.0})   # (the panel seams)
	B.call("Port", Vector3(0.07, 0.07, 0.022), Vector3(0, 0.06, 0.105), {"mat": "gun", "bevel": 0.004})
	B.call("PortCover", Vector3(0.004, 0.06, 0.016), Vector3(0.036, 0.06, 0.105), {"mat": "grey", "bevel": 0.0})
	B.call("ChargingHandle", Vector3(0.022, 0.026, 0.014), Vector3(-0.044, 0.02, 0.112), {"mat": "grey", "bevel": 0.003})
	B.call("Rail", Vector3(0.03, 0.22, 0.014), Vector3(0, 0.15, 0.129), {"mat": "gun", "bevel": 0.003})
	for kk in 7:
		B.call("RailTooth", Vector3(0.034, 0.012, 0.006), Vector3(0, 0.055 + kk * 0.032, 0.138), {"mat": "gun", "bevel": 0.0})
	B.call("ReceiverLight", Vector3(0.004, 0.034, 0.008), Vector3(0.034, 0.175, 0.078), {"mat": "glow", "bevel": 0.0, "outline": 0})
	B.call("ReceiverLight", Vector3(0.004, 0.034, 0.008), Vector3(-0.034, 0.175, 0.078), {"mat": "glow", "bevel": 0.0, "outline": 0})
	for p in [Vector3(0.034, 0.02, 0.07), Vector3(0.034, 0.215, 0.105), Vector3(-0.034, 0.02, 0.07), Vector3(-0.034, 0.215, 0.105)]:
		T.call("Screw", Vector3(p.x * 0.97, p.y, p.z), Vector3(p.x * 1.1, p.y, p.z), 0.005, {"mat": "grey", "seg": 6, "outline": 0})
	B.call("Lower", Vector3(0.056, 0.24, 0.05), Vector3(0, 0.09, 0.04), {"mat": "gun", "bevel": 0.008})
	B.call("LowerPlate", Vector3(0.06, 0.13, 0.03), Vector3(0, 0.075, 0.035), {"mat": "armor2", "bevel": 0.004})
	B.call("MagWell", Vector3(0.062, 0.088, 0.018), Vector3(0, 0.145, 0.022), {"mat": "grey", "bevel": 0.004})
	for z in [0.025, 0.095]:
		T.call("StockHinge", Vector3(-0.036, -0.03, z - 0.014), Vector3(-0.036, -0.03, z + 0.014), 0.008, {"mat": "grey", "seg": 8})   # (where the rear's hinge locks)
	# ---- the fore-grip: slides up into the lower
	k.bone("gun.foregrip")
	B.call("ForeGrip", Vector3(0.04, 0.11, 0.05), Vector3(0, 0.24, 0.012), {"mat": "gun", "bevel": 0.008})
	for kk in 3:
		B.call("ForeGripRidge", Vector3(0.042, 0.012, 0.008), Vector3(0, 0.205 + kk * 0.035, -0.012), {"mat": "joint", "bevel": 0.0})
	# ---- the grip and its guard: they fold flat under the lower, last
	k.bone("gun.grip")
	B.call("Grip", Vector3(0.034, 0.045, 0.10), Vector3(0, -0.012, -0.02), {"r": k.rot(-14), "bevel": 0.008})
	B.call("GripPanel", Vector3(0.038, 0.032, 0.07), Vector3(0, -0.016, -0.024), {"mat": "joint", "r": k.rot(-14), "bevel": 0.004})
	B.call("GripCap", Vector3(0.036, 0.048, 0.012), Vector3(0, -0.026, -0.072), {"mat": "gun_o", "r": k.rot(-14), "bevel": 0.003})
	B.call("Guard", Vector3(0.016, 0.07, 0.01), Vector3(0, 0.04, -0.024), {"bevel": 0.0})
	B.call("GuardPost", Vector3(0.014, 0.01, 0.034), Vector3(0, 0.072, -0.008), {"bevel": 0.0})
	B.call("Trigger", Vector3(0.008, 0.012, 0.03), Vector3(0, 0.022, -0.004), {"mat": "grey", "r": k.rot(12), "bevel": 0.0})
	# ---- the magazine: slides up into its well
	k.bone("gun.mag")
	B.call("Mag", Vector3(0.04, 0.075, 0.12), Vector3(0, 0.145, -0.03), {"bevel": 0.008})
	B.call("MagWindow", Vector3(0.042, 0.01, 0.06), Vector3(0, 0.13, -0.03), {"mat": "glow_y", "bevel": 0.0, "outline": 0})
	B.call("MagBase", Vector3(0.046, 0.08, 0.02), Vector3(0, 0.145, -0.094), {"mat": "gun_o", "bevel": 0.004})
	# ---- the rear receiver: a sleeve over the action's back, the stock's hinge on it - telescopes forward
	k.bone("gun.rear")
	B.call("RearReceiver", Vector3(0.072, 0.13, 0.076), Vector3(0, -0.065, 0.088), {"mat": "armor", "bevel": 0.01})
	B.call("RearStripe", Vector3(0.076, 0.09, 0.016), Vector3(0, -0.07, 0.07), {"mat": "gun_o", "bevel": 0.003})
	B.call("RearCap", Vector3(0.06, 0.012, 0.06), Vector3(0, -0.132, 0.088), {"mat": "gun", "bevel": 0.004})
	for z in [0.06]:
		T.call("RearHinge", Vector3(-0.038, -0.115, z - 0.022), Vector3(-0.038, -0.115, z + 0.022), 0.009, {"mat": "grey", "seg": 8})
	# ---- the stock (on the rear): a skeleton frame, a cheek rest; swings forward along the right side
	k.bone("gun.stock")
	T.call("StockStrut", Vector3(0, -0.125, 0.098), Vector3(0, -0.315, 0.09), 0.011, {"seg": 10})
	T.call("StockStrut", Vector3(0, -0.125, 0.028), Vector3(0, -0.315, 0.012), 0.011, {"seg": 10})
	B.call("Stock", Vector3(0.036, 0.075, 0.08), Vector3(0, -0.155, 0.06), {"taper": [1.0, 0.85], "bevel": 0.01})
	B.call("StockWeb", Vector3(0.026, 0.16, 0.05), Vector3(0, -0.24, 0.052), {"mat": "joint", "bevel": 0.004})
	B.call("Cheek", Vector3(0.05, 0.13, 0.026), Vector3(0, -0.215, 0.108), {"mat": "armor", "bevel": 0.008})
	B.call("CheekRed", Vector3(0.052, 0.05, 0.008), Vector3(0, -0.2, 0.12), {"mat": "red", "bevel": 0.0, "outline": 0.003})
	k.bone("gun.stockpad")
	T.call("PadRod", Vector3(0.0, -0.33, 0.09), Vector3(0.0, -0.255, 0.09), 0.006, {"mat": "grey", "seg": 8})
	T.call("PadRod", Vector3(0.0, -0.33, 0.012), Vector3(0.0, -0.255, 0.012), 0.006, {"mat": "grey", "seg": 8})
	B.call("StockPad", Vector3(0.052, 0.035, 0.12), Vector3(0, -0.335, 0.05), {"mat": "armor", "bevel": 0.008})
	B.call("StockButt", Vector3(0.054, 0.012, 0.122), Vector3(0, -0.357, 0.05), {"mat": "joint", "bevel": 0.004})
	# ---- the fore-end: a sleeve, larger than the receiver, slides back over it
	k.bone("gun.fore")
	B.call("Fore", Vector3(0.078, 0.27, 0.095), Vector3(0, 0.385, 0.08), {"mat": "armor", "bevel": 0.012, "taper": [[1.0, 1.0], [0.86, 1.0]]})
	B.call("ForeStripe", Vector3(0.082, 0.20, 0.018), Vector3(0, 0.385, 0.052), {"mat": "gun_o", "bevel": 0.004, "outline": 0.003})
	for kk in 4:
		B.call("Vent", Vector3(0.082, 0.022, 0.01), Vector3(0, 0.30 + kk * 0.05, 0.102), {"bevel": 0.0})
	for kk in 5:
		B.call("HeatFin", Vector3(0.05, 0.008, 0.008), Vector3(0, 0.29 + kk * 0.045, 0.128), {"mat": "grey", "bevel": 0.0})
	B.call("ForeCap", Vector3(0.07, 0.016, 0.082), Vector3(0, 0.515, 0.08), {"mat": "grey", "bevel": 0.004})
	for pr in [[1.0, ".R"], [-1.0, ".L"]]:   # (its side panels: swing out to free it, shut again once it's in)
		var sx: float = pr[0]
		k.bone("gun.panel" + pr[1])
		B.call("ForePanel", Vector3(0.008, 0.18, 0.05), Vector3(0.044 * sx, 0.39, 0.062), {"mat": "armor2", "bevel": 0.003})
		B.call("ForePanelGlow", Vector3(0.003, 0.11, 0.006), Vector3(0.049 * sx, 0.39, 0.068), {"mat": "glow", "bevel": 0.0, "outline": 0})
		B.call("ForePanelHinge", Vector3(0.01, 0.16, 0.008), Vector3(0.042 * sx, 0.39, 0.036), {"mat": "grey", "bevel": 0.0})
	# ---- the barrel (in the fore-end): telescopes back into it
	k.bone("gun.barrel")
	T.call("Barrel", Vector3(0, 0.50, 0.08), Vector3(0, 0.72, 0.08), 0.022)
	T.call("Shroud", Vector3(0, 0.52, 0.08), Vector3(0, 0.60, 0.08), 0.030, 0.026, {"mat": "grey"})
	for kk in 3:
		T.call("CoolRing", Vector3(0, 0.618 + kk * 0.026, 0.08), Vector3(0, 0.628 + kk * 0.026, 0.08), 0.027, {"mat": "grey", "seg": 12})
	T.call("Barrel2", Vector3(0, 0.50, 0.051), Vector3(0, 0.64, 0.051), 0.011, {"seg": 10})
	# ---- the muzzle brake (on the barrel): a quarter turn locks it, its ports either side
	k.bone("gun.muzzle")
	B.call("MuzzleBrake", Vector3(0.06, 0.07, 0.05), Vector3(0, 0.745, 0.08), {"bevel": 0.006})
	for y in [0.733, 0.757]:
		B.call("MuzzlePort", Vector3(0.062, 0.011, 0.026), Vector3(0, y, 0.08), {"mat": "joint", "bevel": 0.0})
	B.call("MuzzleBand", Vector3(0.064, 0.012, 0.054), Vector3(0, 0.712, 0.08), {"mat": "gun_o", "bevel": 0.003})
	T.call("MuzzleGlow", Vector3(0, 0.779, 0.08), Vector3(0, 0.786, 0.08), 0.014, {"mat": "glow", "seg": 10, "outline": 0})
	# ---- the scope: its body on two mounts (on the rail), its front telescoping over it
	k.bone("gun.scope")
	T.call("Scope", Vector3(0, 0.0, 0.172), Vector3(0, 0.22, 0.172), 0.029, {"seg": 14})
	T.call("ScopeBack", Vector3(0, -0.035, 0.172), Vector3(0, 0.005, 0.172), 0.034, {"seg": 14})
	T.call("ScopeEye", Vector3(0, -0.045, 0.172), Vector3(0, -0.033, 0.172), 0.031, {"mat": "joint", "seg": 14})
	T.call("ScopeRing", Vector3(0, 0.07, 0.172), Vector3(0, 0.10, 0.172), 0.034, {"mat": "gun_o", "seg": 14, "outline": 0.004})
	T.call("ScopeTurret", Vector3(0, 0.085, 0.196), Vector3(0, 0.085, 0.207), 0.012, {"mat": "grey", "seg": 10})
	T.call("ScopeKnob", Vector3(-0.028, 0.085, 0.172), Vector3(-0.04, 0.085, 0.172), 0.011, {"mat": "grey", "seg": 10})
	for y in [0.04, 0.18]:
		B.call("ScopeMount", Vector3(0.03, 0.05, 0.03), Vector3(0, y, 0.142), {"bevel": 0.006})
	k.bone("gun.lens")
	T.call("ScopeFront", Vector3(0, 0.22, 0.172), Vector3(0, 0.30, 0.172), 0.038, {"mat": "armor", "seg": 14})
	T.call("ScopeHood", Vector3(0, 0.30, 0.172), Vector3(0, 0.315, 0.172), 0.039, 0.036, {"seg": 14})
	T.call("ScopeLens", Vector3(0, 0.296, 0.172), Vector3(0, 0.306, 0.172), 0.029, {"mat": "glow", "seg": 12, "outline": 0})


# The rifle's folding pieces (kit.GUN_FOLD): the gun bone's axes - x its side, y the muzzle, z its top. "moves" (fold
# 0 -> 1, each in its own share of it): the muzzle brake, the panels and the barrel first, the stock, the rear and the
# grip last; unfolding the other way round.
const _X := Vector3(1, 0, 0)
const _Y := Vector3(0, 1, 0)
const _Z := Vector3(0, 0, 1)
var GUN_FOLD := {
	"gun.grip": {"pivot": Vector3(0.0, 0.005, 0.042), "moves": [{"span": [0.92, 1.0], "axis": _X, "angle": 90.0}]},
	"gun.foregrip": {"pivot": Vector3(0.0, 0.24, 0.037), "moves": [{"span": [0.56, 0.64], "slide": Vector3(0.0, 0.0, 0.02)}]},
	"gun.mag": {"pivot": Vector3(0.0, 0.145, 0.03), "moves": [{"span": [0.60, 0.70], "slide": Vector3(0.0, 0.0, 0.094)}]},
	"gun.rear": {"pivot": Vector3(0.0, -0.065, 0.088), "moves": [{"span": [0.84, 0.92], "slide": Vector3(0.0, 0.085, 0.0)}]},
	"gun.stock": {"parent": "gun.rear", "pivot": Vector3(0.038, -0.115, 0.06), "moves": [{"span": [0.70, 0.86], "axis": _Z, "angle": 180.0}]},
	"gun.stockpad": {"parent": "gun.stock", "pivot": Vector3(0.0, -0.335, 0.05), "moves": [{"span": [0.62, 0.70], "slide": Vector3(0.0, 0.06, 0.0)}]},
	"gun.fore": {"pivot": Vector3(0.0, 0.25, 0.08), "moves": [{"span": [0.24, 0.42], "slide": Vector3(0.0, -0.24, 0.0)}]},
	"gun.panel.R": {"parent": "gun.fore", "pivot": Vector3(0.044, 0.39, 0.036), "moves": [
		{"span": [0.04, 0.14], "axis": _Y, "angle": 70.0}, {"span": [0.40, 0.48], "axis": _Y, "angle": -70.0}]},
	"gun.panel.L": {"parent": "gun.fore", "pivot": Vector3(-0.044, 0.39, 0.036), "moves": [
		{"span": [0.04, 0.14], "axis": _Y, "angle": -70.0}, {"span": [0.40, 0.48], "axis": _Y, "angle": 70.0}]},
	"gun.barrel": {"parent": "gun.fore", "pivot": Vector3(0.0, 0.52, 0.08), "moves": [{"span": [0.10, 0.28], "slide": Vector3(0.0, -0.255, 0.0)}]},
	"gun.muzzle": {"parent": "gun.barrel", "pivot": Vector3(0.0, 0.72, 0.08), "moves": [{"span": [0.0, 0.08], "axis": _Y, "angle": 90.0}]},
	# (the scope: up off its rail, a quarter turn down to its left side about a hinge inside the receiver, seated)
	"gun.scope": {"pivot": Vector3(-0.002, 0.0, 0.086), "moves": [
		{"span": [0.48, 0.54], "slide": Vector3(0.0, 0.0, 0.02)}, {"span": [0.52, 0.66], "axis": _Y, "angle": -90.0},
		{"span": [0.62, 0.70], "slide": Vector3(0.0, 0.0, -0.02)}]},
	"gun.lens": {"parent": "gun.scope", "pivot": Vector3(0.0, 0.22, 0.172), "moves": [{"span": [0.44, 0.52], "slide": Vector3(0.0, -0.075, 0.0)}]},
}


# The compartment on the right hip the folded rifle rides in (kit.POD): its box on "holster.R" - its axes those of the
# rifle put away in it (x forward, y down the thigh, z in) - and its armoured lid on "holster.R.lid", hinged along the
# box's front outer edge. (out, forward, down) from the right hip, the thigh's axes.
const POD_IN := {"x": [-0.132, 0.106], "y": [-0.06, 0.31], "z": [-0.016, 0.142]}   # (inside the box, the rifle's axes)
const POD_WALL := 0.012
## moves.HOLSTER (moves.gd's, when it's there): (grip, way, top) - where the folded rifle rides.
const _HOLSTER := [Vector3(0.252, 0.0, 0.225), Vector3(-0.08, 0.0, 1.0), Vector3(-1.0, 0.0, -0.08)]
var POD := {}


func _init() -> void:
	POD = _pod_bones()


func _pod_bones() -> Dictionary:
	var hol: Array = _HOLSTER
	if ResourceLoader.exists(MOVES):
		var mv = load(MOVES)
		if mv != null and "HOLSTER" in mv.get_script_constant_map():
			hol = mv.get_script_constant_map()["HOLSTER"]
	var grip := Vector3(hol[0][0], hol[0][1], hol[0][2])
	var way_ := Vector3(hol[1][0], hol[1][1], hol[1][2])
	var top := Vector3(hol[2][0], hol[2][1], hol[2][2])
	var fx := top.cross(way_)     # (the box's x: forward - (out, forward, down) is a mirrored order)
	var hinge: Vector3 = grip + fx * (POD_IN["x"][1] + POD_WALL) + top * (POD_IN["z"][0] - 0.006)
	return {
		"holster.R": {"parent": "thigh.R", "at": grip, "y": way_, "z": top},
		"holster.R.lid": {"parent": "holster.R", "at": hinge, "y": way_, "z": top, "moves": [
			{"span": [0.0, 0.3], "slide": Vector3(0.0, 0.0, -0.006)}, {"span": [0.2, 1.0], "axis": Vector3(0, 1, 0), "angle": -115.0}]},
	}


## The hip's compartment (parts of their own, "Holster..."): a box down the outside of the right thigh and its armoured
## lid. (Not built now - build() - the bones stay; kept for reference, it needs k.REST.)
func holster() -> void:
	var G: Transform3D = k.REST["holster.R"]
	var R: Basis = G.basis
	var xi: Array = POD_IN["x"]
	var yi: Array = POD_IN["y"]
	var zi: Array = POD_IN["z"]
	var w := POD_WALL
	var hb := func(name: String, lo: Vector3, hi: Vector3, mat := "joint", bevel := 0.004) -> void:
		var c := (lo + hi) * 0.5
		k.box(name, hi - lo, G * c, {"mat": mat, "r": R, "bevel": bevel})
	k.bone("holster.R")
	hb.call("HolsterPlate", Vector3(xi[0] - w, yi[0] - w, zi[1]), Vector3(xi[1] + w, yi[1] + w, zi[1] + w), "joint")
	hb.call("HolsterWall", Vector3(xi[1], yi[0], zi[0]), Vector3(xi[1] + w, yi[1], zi[1]), "armor2")
	hb.call("HolsterWall", Vector3(xi[0] - w, yi[0], zi[0]), Vector3(xi[0], yi[1], zi[1]), "armor2")
	hb.call("HolsterWall", Vector3(xi[0] - w, yi[0] - w, zi[0]), Vector3(xi[1] + w, yi[0], zi[1]), "armor2")
	hb.call("HolsterWall", Vector3(xi[0] - w, yi[1], zi[0]), Vector3(xi[1] + w, yi[1] + w, zi[1]), "armor2")
	for xs in [[xi[1] + w - 0.004, xi[1] + w + 0.006], [xi[0] - w - 0.006, xi[0] - w + 0.004]]:
		hb.call("HolsterSide", Vector3(xs[0], yi[0] + 0.02, zi[0] + 0.012), Vector3(xs[1], yi[1] - 0.03, zi[1] - 0.01), "grey", 0.004)
	var d := 0.003
	hb.call("HolsterLining", Vector3(xi[0], yi[0], zi[1] - d), Vector3(xi[1], yi[1], zi[1]), "grey", 0.0)
	for y0 in [0.03, 0.2]:
		hb.call("HolsterClamp", Vector3(xi[0] + d, y0, zi[1] - 0.012), Vector3(xi[0] + 0.01, y0 + 0.04, zi[1] - d), "grey", 0.0)
		hb.call("HolsterClamp", Vector3(xi[1] - 0.01, y0, zi[1] - 0.012), Vector3(xi[1] - d, y0 + 0.04, zi[1] - d), "grey", 0.0)
	hb.call("HolsterRim", Vector3(xi[0] - w - 0.002, yi[1] + w - 0.004, zi[0] - 0.002), Vector3(xi[1] + w + 0.002, yi[1] + w + 0.004, zi[0] + 0.03), "grey", 0.002)
	hb.call("HolsterRim", Vector3(xi[0] - w - 0.002, yi[0] - w - 0.004, zi[0] - 0.002), Vector3(xi[1] + w + 0.002, yi[0] - w + 0.004, zi[0] + 0.03), "grey", 0.002)
	hb.call("HolsterLatch", Vector3(xi[0] - w - 0.008, 0.10, zi[0] + 0.004), Vector3(xi[0] - w, 0.15, zi[0] + 0.03), "red", 0.002)
	hb.call("HolsterLight", Vector3(xi[0] - w - 0.009, 0.17, zi[0] + 0.012), Vector3(xi[0] - w - 0.005, 0.26, zi[0] + 0.018), "glow", 0.0)
	var hz: float = zi[0] - 0.006
	var hx: float = xi[1] + w
	for ys in [[yi[0] - w, yi[0] + 0.06], [0.10, 0.15], [yi[1] - 0.06, yi[1] + w]]:
		k.tube("HolsterHinge", G * Vector3(hx, ys[0], hz), G * Vector3(hx, ys[1], hz), 0.007, {"mat": "grey", "seg": 8})
	var hx2: float = -k.HIP_X
	for zab in [[k.HIP_Z - 0.20, 0.092, 0.101], [k.HIP_Z - 0.36, 0.080, 0.090]]:
		k.loft("HolsterBand", Vector3(hx2 - 0.014, -0.006, zab[0] + 0.016), Vector3(hx2 - 0.012, -0.006, zab[0] - 0.016),
			[[0, zab[1], zab[2], 3.8], [1, zab[1] - 0.002, zab[2] - 0.002, 3.8]], {"mat": "joint", "seg": 20})
	for y0 in [0.0, 0.16]:
		hb.call("HolsterBracket", Vector3(-0.04, y0, zi[1] + w), Vector3(0.03, y0 + 0.032, zi[1] + w + 0.03), "grey", 0.003)
	# ---- the lid: its own bone, hinged at the front outer edge - an armour plate, chamfered, narrowing down
	k.bone("holster.R.lid")
	var zl: float = zi[0] - 0.014
	var c := Vector3((xi[0] + xi[1]) * 0.5, (yi[0] + yi[1]) * 0.5, (zl + zi[0]) * 0.5)
	k.box("HolsterLid", Vector3(xi[1] - xi[0] + 2 * w, yi[1] - yi[0] + 2 * w, zi[0] - zl), G * c, {"mat": "armor", "r": R,
		"taper": [[0.9, 0.94], [1.0, 1.0]], "bevel": 0.008})
	hb.call("HolsterLidBand", Vector3(xi[0] + 0.012, 0.215, zl - 0.004), Vector3(xi[1] - 0.012, 0.245, zl + 0.004), "red", 0.003)
	for kk in 3:
		hb.call("HolsterLidVent", Vector3(-0.05, 0.262 + kk * 0.012, zl - 0.002), Vector3(0.03, 0.268 + kk * 0.012, zl + 0.002), "joint", 0.0)
	hb.call("HolsterLidCatch", Vector3(xi[0] - w - 0.004, 0.105, zl + 0.002), Vector3(xi[0] - w + 0.014, 0.145, zi[0]), "grey", 0.002)
	hb.call("HolsterLidGlow", Vector3(-0.07, yi[0] + 0.006, zl - 0.002), Vector3(0.05, yi[0] + 0.013, zl + 0.003), "glow", 0.0)
	var mk := [[-0.026, 0.02], [0.026, 0.02], [0.0, -0.032]]
	k.plate("HolsterLidMark", mk, G * Vector3(-0.012, 0.07, zl + 0.001), R * Vector3(0, 0, -1), {"up": R * Vector3(0, -1, 0),
		"thick": 0.004, "mat": "red", "outline": 0.0})
	for ys in [[yi[0] + 0.06, 0.10], [0.15, yi[1] - 0.06]]:
		k.tube("HolsterLidHinge", G * Vector3(hx, ys[0], hz), G * Vector3(hx, ys[1], hz), 0.007, {"mat": "grey", "seg": 8})


# ---------------------------------------------------------------- the detail layer (the old frame's; kept for reference)

## A rib round the loft `lf` at t: a band swelling `grow` out of it.
func _ring(name: String, lf: Array, t: float, grow = 0.006, half = 0.009, mat = "joint", seg = 20, o := {}) -> void:
	var a: Dictionary = k._kw(["grow", 0.006, "half", 0.009, "mat", "joint", "seg", 20], [grow, half, mat, seg], o)
	var p1: Vector3 = lf[0]
	var p2: Vector3 = lf[1]
	var c := p1 + (p2 - p1) * t
	var ra: float = (k.surf(lf, t, k.way(90))[0] - c).length()
	var rb: float = (k.surf(lf, t, k.way(0))[0] - c).length()
	var ax := (p2 - p1).normalized()
	var g: float = a["grow"]
	k.loft(name, c - ax * a["half"], c + ax * a["half"], [[0, ra - 0.002, rb - 0.002, 3], [0.5, ra + g, rb + g, 3], [1, ra - 0.002, rb - 0.002, 3]],
		{"mat": a["mat"], "seg": a["seg"], "outline": 0.0})


## A jet's nozzle from a (in the part) to b (its mouth): a flared alloy bell, dark inside, a lit throat.
func _nozzle(name: String, a, b, r: float) -> void:
	var pa: Vector3 = k._v3(a)
	var pb: Vector3 = k._v3(b)
	var d := (pb - pa).normalized()
	k.tube(name, pa, pb, r * 0.78, r, {"mat": "grey", "seg": 12, "outline": 0.0})
	k.tube(name + "Lip", pb - d * 0.006, pb + d * 0.002, r * 1.08, r * 1.08, {"mat": "gun", "seg": 12, "outline": 0.0})
	k.tube(name + "In", pb - d * 0.012, pb + d * 0.003, r * 0.8, {"mat": "joint", "seg": 10, "outline": 0.0})
	k.tube(name + "Glow", pb - d * 0.004, pb + d * 0.004, r * 0.42, {"mat": "glow", "seg": 8, "outline": 0.0})


## n bolts in a circle of radius r round c, on a face looking along `axis`.
func _disc_bolts(name: String, c, axis, r: float, n: int, size = 0.005, start = 0.0, o := {}) -> void:
	var a: Dictionary = k._kw(["size", 0.005, "start", 0.0], [size, start], o)
	var ax: Vector3 = k._v3(axis).normalized()
	var u: Vector3 = k.orthogonal(ax).normalized()
	var v := ax.cross(u)
	for kk in n:
		var an: float = a["start"] + TAU * kk / n
		k.bolt(name, k._v3(c) + (u * cos(an) + v * sin(an)) * r, ax, a["size"], 0.004)


func leg_detail(sx: float, sf: String) -> void:
	var hx: float = k.HIP_X * sx
	k.bone("thigh" + sf)
	var th: Array = k.lofted("ThighArmor", sx)
	k.shell("ThighRearPlate", th, 0.10, 0.45, 125, 235, sx, {"nu": 7, "nv": 4, "cut": 0.16})
	k.shell("ThighRearPlate", th, 0.59, 0.82, 130, 230, sx, {"nu": 7, "nv": 3, "cut": 0.2, "mat": "armor2"})
	k.shell("ThighInnerPlate", th, 0.2, 0.76, -62, -122, sx, {"nu": 5, "nv": 5, "cut": 0.14})
	k.bolts("ThighBolt", th, [[0.15, 140], [0.15, 220], [0.4, 140], [0.4, 220], [0.27, -92], [0.69, -92]], sx, {"lift": 0.008})
	for dz in [0.096, -0.082]:
		k.bolt("ThighPlateBolt", Vector3(hx + 0.022 * sx, -0.092, 0.80 + dz) + Vector3(0.12 * sx, -1, 0.05).normalized() * 0.01,
			Vector3(0.12 * sx, -1, 0.05), 0.005)
	k.bellows("KneeGaiter", Vector3(hx, 0.0, KNEE_Z + 0.062), Vector3(hx, 0.0, KNEE_Z + 0.028), 0.05, 0.054, {"ribs": 2, "depth": 0.006})
	_disc_bolts("HipBolt", Vector3(hx + 0.112 * sx, 0.0, k.HIP_Z - 0.035), Vector3(sx, 0, 0), 0.037, 6)
	k.bone("shin" + sf)
	var gr: Array = k.lofted("Greave", sx)
	k.shell("GreaveOuterPlate", gr, 0.07, 0.60, 96, 150, sx, {"nu": 5, "nv": 5, "cut": 0.14})
	k.shell("GreaveInnerPlate", gr, 0.07, 0.60, -42, -94, sx, {"nu": 5, "nv": 5, "cut": 0.14})
	k.shell("GreaveCalfPlate", gr, 0.07, 0.60, -104, -152, sx, {"nu": 5, "nv": 5, "cut": 0.14})
	k.shell("GreaveBand", gr, 0.77, 0.87, 100, 260, sx, {"nu": 10, "nv": 3, "mat": "armor2", "thick": 0.005})
	k.bolts("GreaveBolt", gr, [[0.13, 123], [0.54, 123], [0.13, -68], [0.54, -68], [0.13, -128], [0.54, -128]], sx, {"lift": 0.008})
	for c in [112, -116]:
		var an: Array = k.surf(gr, 0.63, k.way(c, sx))
		var bn: Array = k.surf(gr, 0.9, k.way(c, sx))
		k.piston("AnkleStrut", an[0] + an[1] * 0.016, bn[0] + bn[1] * 0.02, 0.009, {"across": k.way(c + 90, sx)})
	_disc_bolts("KneeBolts", Vector3(hx + 0.064 * sx, 0, KNEE_Z), Vector3(sx, 0, 0), 0.017, 5, 0.004)
	_disc_bolts("KneeBolts", Vector3(hx - 0.064 * sx, 0, KNEE_Z), Vector3(-sx, 0, 0), 0.017, 5, 0.004)
	k.plate("KneePlate", [[-0.03, 0.03], [0.03, 0.03], [0.022, -0.016], [-0.022, -0.016]], Vector3(hx, -0.088, KNEE_Z + 0.034), Vector3(0, -1, 0.14),
		{"thick": 0.012, "mat": "armor2", "outline": 0.0, "bevel": 0.003})
	for dz in [0.088, -0.094]:
		k.bolt("ShinBolt", Vector3(hx, -0.092, 0.345 + dz), Vector3(0, -1, 0.06), 0.005)
	var cuff: Array = k.lofted("AnkleCuff", sx)
	k.bolts("CuffBolt", cuff, [40, 90, 140, -40, -90, -140].map(func(c): return [0.5, c]), sx, {"r": 0.005})
	k.bone("foot" + sf)
	_nozzle("HeelJet", Vector3(hx, 0.085, 0.078), Vector3(hx, 0.128, 0.058), 0.026)
	k.vent("BootVent", Vector3(hx - 0.053 * sx, -0.06, 0.082), Vector3(-sx, 0, 0.1), Vector3(0, 0, 1), 0.07, 0.032, {"slats": 3})
	k.box("ToeBumper", Vector3(0.094, 0.014, 0.024), Vector3(hx, -0.232, 0.05), {"mat": "grey", "bevel": 0.004, "outline": 0.0})
	k.box("HeelGuard", Vector3(0.112, 0.02, 0.03), Vector3(hx, 0.088, 0.128), {"mat": "armor2", "bevel": 0.005, "outline": 0.0, "r": k.rot(-14)})
	for dx in [-0.03, 0.03]:
		k.bolt("BootBolt", Vector3(hx + dx, -0.079, AZ + 0.066), Vector3(0, -1, 0.25), 0.005)


func body_detail() -> void:
	k.bone("pelvis")
	var belt: Array = k.lofted("Belt")
	for sx in [1.0, -1.0]:
		k.shell("BeltPlate", belt, 0.08, 0.92, 26, 60, sx, {"nu": 4, "nv": 3, "thick": 0.005, "bevel": 0.002})
		k.shell("BeltPlate", belt, 0.08, 0.92, 120, 154, sx, {"nu": 4, "nv": 3, "thick": 0.005, "bevel": 0.002})
		k.bolts("BeltBolt", belt, [[0.5, 34], [0.5, 52], [0.5, 128], [0.5, 146]], sx, {"r": 0.0045, "lift": 0.007})
		k.bolt("TassetBolt", Vector3(0.092 * sx, -0.113, 1.04), Vector3(0, -1, 0.14), 0.005)
	k.shell("BeltBack", belt, 0.04, 0.96, 164, 196, 1.0, {"nu": 4, "nv": 3, "thick": 0.008, "bevel": 0.003, "mat": "grey"})
	k.box("BeltCell", Vector3(0.05, 0.016, 0.03), Vector3(0, 0.126, 1.077), {"mat": "joint", "bevel": 0.003, "outline": 0.0})
	k.box("BeltCellLight", Vector3(0.03, 0.006, 0.006), Vector3(0, 0.135, 1.077), {"mat": "glow", "bevel": 0.0, "outline": 0.0})
	k.bone("spine")
	var waist: Array = k.lofted("Waist")
	for t in [0.14, 0.27, 0.40, 0.66, 0.79]:
		_ring("WaistRib", waist, t, {"grow": 0.005})
	for sx in [1.0, -1.0]:
		k.vent("FlankVent", Vector3(0.131 * sx, 0.0, 1.19), Vector3(sx, 0, 0), Vector3(0, 0, 1), 0.07, 0.06, {"slats": 4})
		cable("AbHose", [Vector3(0.082 * sx, -0.066, 1.285), Vector3(0.1 * sx, -0.062, 1.2), Vector3(0.094 * sx, -0.072, 1.1)], 0.009, {"mat": "grey", "seg": 6, "steps": 3})
		cable("SpineHose", [Vector3(0.1 * sx, 0.06, 1.292), Vector3(0.108 * sx, 0.07, 1.2), Vector3(0.1 * sx, 0.066, 1.09)], 0.011, {"mat": "grey", "seg": 6, "steps": 3})
	k.bone("chest")
	for sx in [1.0, -1.0]:
		var pec: Array = k.lofted("Pec", sx)
		k.shell("PecPlate", pec, 0.07, 0.36, -34, 52, sx, {"nu": 7, "nv": 4, "cut": 0.16})
		k.bolts("PecBolt", pec, [[0.14, -22], [0.14, 40], [0.3, 40]], sx, {"r": 0.005, "lift": 0.008})
		k.shell("PecShoulder", pec, 0.86, 0.985, -30, 50, sx, {"nu": 6, "nv": 3, "mat": "armor2", "thick": 0.005})
		var bl: Array = k.lofted("Blade", sx)
		k.shell("BladePlate", bl, 0.34, 0.9, 138, 204, sx, {"nu": 6, "nv": 5, "cut": 0.15})
		k.bolts("BladeBolt", bl, [[0.42, 148], [0.82, 148], [0.42, 194], [0.82, 194]], sx, {"r": 0.005, "lift": 0.008})
		var pn: Array = k.surf(bl, 0.17, k.way(176, sx))
		k.vent("BladeVent", pn[0] + pn[1] * 0.001, pn[1], Vector3(0, 0, 1), 0.075, 0.04, {"slats": 3})
		_nozzle("BackJet", Vector3(0.07 * sx, 0.085, 1.332), Vector3(0.078 * sx, 0.128, 1.282), 0.027)
		cable("NeckHose", [Vector3(0.046 * sx, 0.118, 1.34), Vector3(0.045 * sx, 0.128, 1.45), Vector3(0.047 * sx, 0.112, 1.56), Vector3(0.05 * sx, 0.07, 1.6)], 0.009,
			{"mat": "grey", "seg": 6, "steps": 3})
		for z in [1.375, 1.445]:
			k.bolt("SideBolt", Vector3(0.207 * sx, 0.05, z), Vector3(sx, 0, 0), 0.005)
			k.bolt("SideBolt", Vector3(0.207 * sx, -0.05, z), Vector3(sx, 0, 0), 0.005)
	k.loft("CollarRing", Vector3(0, 0.01, 1.604), Vector3(0, 0.01, 1.622), [[0, 0.064, 0.07, 2.4], [1, 0.06, 0.066, 2.4]], {"mat": "grey", "seg": 20, "outline": 0.0})
	_disc_bolts("ChestBolt", Vector3(0, -0.147, 1.40), Vector3(0, -1, 0), 0.0365, 8, 0.0035, {"start": 0.39})


## Laid where any helmet on this head has the same shape: the dome's top, sides and back, the nape, the neck.
func head_detail() -> void:
	k.bone("head")
	var dome: Array = k.lofted("Dome")
	for sx in [1.0, -1.0]:
		k.shell("TemplePlate", dome, 0.37, 0.7, 52, 128, sx, {"nu": 6, "nv": 3, "cut": 0.18, "thick": 0.004, "bevel": 0.002})
		k.box("JawCan", Vector3(0.022, 0.034, 0.022), Vector3(0.043 * sx, -0.058, 1.668), {"mat": "grey", "bevel": 0.005, "outline": 0.0, "r": k.rot(24, 0, -14 * sx)})
	k.shell("OcciputPlate", dome, 0.08, 0.6, 152, 208, 1.0, {"nu": 6, "nv": 4, "cut": 0.16, "thick": 0.004, "bevel": 0.002})
	# the crest: a low fin from above the brow, over the top, down the back
	var pts: Array = []
	for tc in [[0.8, 0], [0.93, 0]]:
		pts.append(k.surf(dome, tc[0], k.way(tc[1]))[0])
	pts.append(dome[1] + Vector3(0, 0, 0.002))
	for t in [0.93, 0.8, 0.66]:
		pts.append(k.surf(dome, t, k.way(180))[0])
	cable("Crest", pts, 0.0065, 0.005, {"mat": "armor2", "seg": 6, "steps": 3, "flat": 1.5})
	k.bellows("NeckGaiter", Vector3(0, 0.011, 1.616), Vector3(0, 0.008, 1.652), 0.05, 0.05, {"ribs": 2, "depth": 0.005})
	var nape: Array = k.lofted("Nape")
	var pn: Array = k.surf(nape, 0.5, k.way(180))
	k.vent("NapeVent", pn[0] + pn[1] * 0.001, pn[1], Vector3(0, 0, 1), 0.05, 0.032, {"slats": 3})
	# the aerial on its right ear
	k.tube("Aerial", Vector3(-0.106, 0.036, 1.79), Vector3(-0.116, 0.07, 1.893), 0.0042, 0.003, {"mat": "grey", "seg": 6, "outline": 0.0})
	k.tube("AerialBase", Vector3(-0.103, 0.033, 1.782), Vector3(-0.108, 0.04, 1.806), 0.008, 0.007, {"mat": "gun", "seg": 8, "outline": 0.0})
	k.ball("AerialTip", Vector3(-0.1165, 0.0715, 1.897), 0.0055, "glow", {"seg": 8, "outline": 0.0})


func arm_detail(sx: float, sf: String) -> void:
	var S: Vector3 = k.SHOULDER
	var x := S.x * sx
	var ez: float = S.z - k.UPPER
	var wz: float = ez - k.FORE
	k.bone("pauldron" + sf)
	var pd: Array = k.lofted("Pauldron", sx)
	k.shell("PauldronFrontPlate", pd, 0.32, 0.86, -14, 42, sx, {"nu": 5, "nv": 5, "cut": 0.15})
	k.shell("PauldronBackPlate", pd, 0.32, 0.86, 138, 194, sx, {"nu": 5, "nv": 5, "cut": 0.15})
	var rim: Array = k.lofted("PauldronRim", sx)
	k.bolts("PauldronBolt", rim, [0, 45, 135, 180].map(func(c): return [0.5, c]), sx, {"r": 0.005})
	k.bone("upper" + sf)
	var ua: Array = k.lofted("UpperArmor", sx)
	k.shell("BicepPlate", ua, 0.2, 0.9, -38, 38, sx, {"nu": 5, "nv": 4, "cut": 0.16, "thick": 0.005})
	k.shell("TricepPlate", ua, 0.2, 0.9, 142, 218, sx, {"nu": 5, "nv": 4, "cut": 0.16, "thick": 0.005})
	k.bellows("ElbowGaiter", Vector3(x, 0, ez + 0.064), Vector3(x, 0, ez + 0.034), 0.041, 0.045, {"ribs": 2, "depth": 0.005})
	k.bone("fore" + sf)
	var fa: Array = k.lofted("Gauntlet", sx)
	k.shell("VambracePlate", fa, 0.1, 0.74, 122, 238, sx, {"nu": 7, "nv": 5, "cut": 0.14})
	k.bolts("VambraceBolt", fa, [[0.18, 140], [0.18, 220], [0.66, 140], [0.66, 220]], sx, {"r": 0.005, "lift": 0.008})
	k.box("ElbowGuard", Vector3(0.056, 0.022, 0.07), Vector3(x, 0.054, ez - 0.006), {"bevel": 0.008, "outline": 0.0, "taper": [[0.7, 1.0], [0.8, 1.0]]})
	var pn: Array = k.surf(fa, 0.5, k.way(-38, sx))
	var p: Vector3 = pn[0]
	var n: Vector3 = pn[1]
	k.plate("WristPanel", [[-0.016, -0.03], [0.016, -0.03], [0.016, 0.03], [-0.016, 0.03]], p + n * 0.001, n, {"thick": 0.008, "mat": "visor",
		"outline": 0.0, "bevel": 0.002})
	for kk in 3:
		k.plate("WristPanelLight", [[-0.008, -0.004], [0.008, -0.004], [0.008, 0.004], [-0.008, 0.004]],
			p + n * 0.005 + Vector3(0, 0, 0.016 - kk * 0.016), n, {"thick": 0.003, "mat": "glow" if kk else "glow_y", "outline": 0.0})
	var cuff: Array = k.lofted("Cuff", sx)
	k.bolts("WristBolt", cuff, [45, 135, -45, -135].map(func(c): return [0.5, c]), sx, {"r": 0.0045})
	k.bone("hand" + sf)
	k.bellows("WristGaiter", Vector3(x, 0, wz + 0.016), Vector3(x, 0, wz - 0.008), 0.0365, 0.0365, {"ribs": 2, "depth": 0.004, "seg": 10})
	k.plate("HandPlate", [[-0.03, 0.02], [0.03, 0.02], [0.024, -0.02], [-0.024, -0.02]], Vector3(x + 0.034 * sx, -0.004, wz - 0.026), Vector3(sx, 0, 0),
		{"thick": 0.007, "mat": "armor2", "outline": 0.0, "bevel": 0.002})
	k.plate("HandLight", [[-0.008, 0.004], [0.008, 0.004], [0.008, -0.004], [-0.008, -0.004]], Vector3(x + 0.038 * sx, -0.004, wz - 0.022), Vector3(sx, 0, 0),
		{"thick": 0.003, "mat": "glow", "outline": 0.0})
	k.tube("KnucklePin", Vector3(x + 0.004 * sx, -0.047, wz - 0.059), Vector3(x + 0.004 * sx, 0.04, wz - 0.059), 0.0095, {"mat": "gun", "seg": 8, "outline": 0.0})
	k.bone("fingers" + sf)
	for kk in 4:
		var y := -0.036 + kk * 0.0212
		var ln := 0.056 - 0.006 * absf(kk - 1.2)
		for dh in [[-0.014, 0.02], [0.012, 0.022]]:
			k.box("FingerPlate", Vector3(0.006, 0.0155, dh[1] * ln / 0.056), Vector3(x + 0.0175 * sx, y, wz - 0.084 - dh[0] * ln / 0.056), {"mat": "armor", "bevel": 0.0,
				"outline": 0.0})


## The automaton's detail layer: its own body's (aut_body.head_detail: the neck's cables and gold struts).
func detail() -> void:
	var ab = AutBody.new(self)
	k.layer("Detail")
	ab.head_detail()
	k.layer("")


## The automaton: its own body (aut_body - from the user's reference sheets, 2026-12-05), the rifle. No hip box (the
## "holster.*" bones stay, the draw / holster clips move them).
func build(kit = null) -> void:
	if kit != null:
		k = kit
	var ab = AutBody.new(self)
	materials()
	k.mirror(ab.legs)
	ab.torso()
	ab.head()
	k.mirror(ab.arms)
	rifle()
	detail()


# Where the hands hold the rifle (the gun bone's axes: x side, y muzzle, z top), for the wrists.
const GUN_HAND_R := Vector3(0.0, -0.075, -0.03)
const GUN_HAND_L := Vector3(0.0, 0.225, -0.035)

# Its gear: assets of their own, not part of the body - each: the bones its parts are on (a bone and those under it).
const GEAR := {"rifle": ["gun"]}
