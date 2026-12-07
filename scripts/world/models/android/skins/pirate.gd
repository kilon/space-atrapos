extends RefCounted
## The pirate android (the raiders on foot) - the port of external/blender/automaton/pirate.py, from its reference sheets
## (external/images/npc_pirate_frame_1..4.png, npc_pirate_views.png): the automaton's frame in cream and gold armour, a
## helmet with red eye slits and a grille to the chin under a wide tricorn hat (its brim turned up on three sides,
## gold-bound, a skull on each front flap), a long tattered crimson coat open in front - a mantle round the chest, studded
## lapels, a standing collar, its tails on chains of bones of their own (EXTRA_BONES, tail_solver: they hang, swing with
## the legs, bend round them and over a seat), the skull and its tentacles in gold on the back - red skull pauldrons with
## gold teeth, a belt of pouches with a skull hanging from it, hoses down the back like tentacles, a heavy rifle with
## glowing cells.
##
## The Python imports automaton as A (a module, not a base): so here the automaton is an instance, `A`, whose frame
## (legs / body / arms) and makers (skin / drape / cable / arc / dec / _scale) are called as A.x - and the pirate's own
## data stands alone, as the Python's module globals did (no GUN_FOLD, POD or GEAR of the automaton's: build.py's
## getattr(pirate, ...) found none - the rifle is part of the body).

const Automaton := preload("res://scripts/world/models/android/skins/automaton.gd")
const Bones := preload("res://scripts/world/models/android/bones.gd")
const Kit := preload("res://scripts/world/models/android/kit.gd")

var k                       # the kit (kit.gd) of the build under way
var A = Automaton.new()     # the automaton (its frame and makers)

var GUN_HAND_R := Vector3(0.0, -0.075, -0.03)
var GUN_HAND_L := Vector3(0.0, 0.27, -0.03)
var GUN_FOLD := {}
var POD := {}
var GEAR := {}

# The coat's tails: each a chain of four bones (bones.chain: coat.B, coat.B.2, coat.B.3, coat.B.4), the cloth skinned
# smoothly along it - it bends where it meets a leg, a seat, the floor (tail_solver, rig.drape_chain).
var EXTRA_BONES := {}


func _init() -> void:
	EXTRA_BONES.merge(Bones.chain("coat.B", "pelvis", Vector3(0.0, 0.10, 1.07), [0.19, 0.19, 0.19, 0.2]))
	EXTRA_BONES.merge(Bones.chain("coat.L", "pelvis", Vector3(0.17, 0.02, 1.07), [0.18, 0.18, 0.17, 0.2]))
	EXTRA_BONES.merge(Bones.chain("coat.R", "pelvis", Vector3(-0.17, 0.02, 1.07), [0.18, 0.18, 0.17, 0.2]))


## A coat tail (its chain, posed at its root): it hangs from the belt (turning with the pelvis, staying upright as the
## pelvis tips), the side ones half following their thigh, the back one pushed out by a leg swung back - its lower
## segments sagging a little toward hanging straight, bent where they'd meet a leg; lying down, it lies with the body
## (clear of the floor only); in a seat, every segment hangs straight down as far as the seat, the legs and the floor let
## it: the side tails over the seat's sides and down beside its legs, the back one over the seat's back edge (under a
## chair's back, between its posts) and down behind it. (rig: the rig.gd instance - REST, _rz, drape_chain.)
func tail_solver(name: String, P: Dictionary, mats: Dictionary, rig) -> Transform3D:
	var pel: Transform3D = mats["pelvis"]
	var rest_rel: Transform3D = (rig.REST["pelvis"] as Transform3D).affine_inverse() * (rig.REST[name] as Transform3D)
	var follow: Transform3D = pel * rest_rel
	var head := follow.origin
	var yr: Basis = rig._rz(P["pyaw"])
	var side := yr * Vector3(1, 0, 0)
	var fwd := yr * Vector3(0, -1, 0)
	var up: Basis = yr * (rig.REST[name] as Transform3D).basis
	var out: Dictionary
	var seat = P.get("seat")
	if seat != null and str(seat) != "":
		out = rig.drape_chain(name, P, mats, head, [up, up, up, up], side, fwd, {"reach": Vector3(100.0, 100.0, 40.0),
			"gather": [1.0, 0.9, 0.8, 0.7] if name == "coat.B" else [1.0], "stiff": 0.6, "follow": 0.4,
			"stretch": [1.0, 0.85, 0.7, 0.55]})
	else:
		var tip := absf(fposmod(float(P["ppitch"]) + 180.0, 360.0) - 180.0)
		var w := minf(1.0, tip / 55.0)               # (0 upright .. 1 lying / flipping: with the body)
		var hang: Basis
		if name == "coat.B":
			var back := 0.0
			for sf in [".L", ".R"]:
				var d: Vector3 = (mats["thigh" + sf] as Transform3D).basis * Vector3(0, 1, 0)
				back = maxf(back, -d.dot(fwd))
			var ang := 12.0 + rad_to_deg(asin(maxf(0.0, minf(1.0, back)))) * 0.85
			hang = Basis(side.normalized(), deg_to_rad(-ang)) * up
		else:
			var th: Basis = (mats["thigh" + name.right(2)] as Transform3D).basis
			hang = rig._slerp_b(up, th, 0.5)
		var r0: Basis = rig._slerp_b(hang, follow.basis, w)
		out = rig.drape_chain(name, P, mats, head, [r0], side, fwd, {"reach": Vector3(90.0, 60.0, 0.0), "stiff": 1.0,
			"down": rig._slerp_b(up, follow.basis, w), "sag": 0.3, "body": maxf(0.0, 1.0 - 2.0 * w)})
	for n in out:
		mats[n] = out[n]
	return out[name]


func materials(kit = null) -> void:
	if kit != null:
		k = kit
		A.k = kit
	k.M.merge({
		"armor": k.mat_toon("PIR_Armor", "#ecd29a", {"shade": 0.68, "hi": 0.05, "tint": [0.95, 0.85, 0.9]}),
		"armor2": k.mat_toon("PIR_Armor2", "#c89548", {"shade": 0.68, "tint": [0.95, 0.85, 0.9]}),
		"armor_r": k.mat_toon("PIR_ArmorRed", "#96202c", {"shade": 0.66}),          # (the pauldrons: red lacquer)
		"joint": k.mat_toon("PIR_Joint", "#3d3554", {"shade": 0.62}),
		"grey": k.mat_toon("PIR_Grey", "#62597a", {"shade": 0.66}),
		"red": k.mat_toon("PIR_Bronze", "#b9772c", {"shade": 0.68, "tint": [0.95, 0.8, 0.9]}),
		"red2": k.mat_toon("PIR_Bronze2", "#7a4a1c", {"shade": 0.7}),
		"glow": k.mat_glow("PIR_Glow", "#ffcf30", 1.5),
		"glow_y": k.mat_glow("PIR_GlowY", "#fff0a0", 1.6),
		"eye": k.mat_glow("PIR_Eye", "#ff2a1e", 1.8),
		"coat": k.mat_toon("PIR_Coat", "#9c1c2c", {"shade": 0.62, "tint": [0.9, 0.75, 1.0]}),
		"coat2": k.mat_toon("PIR_Coat2", "#701424", {"shade": 0.66}),
		"gold": k.mat_toon("PIR_Gold", "#f0b83c", {"shade": 0.66, "hi": 0.15}),
		"leather": k.mat_toon("PIR_Leather", "#8a5530", {"shade": 0.66}),
		"hat": k.mat_toon("PIR_Hat", "#5e1f33", {"shade": 0.62}),
		"cable": k.mat_toon("PIR_Cable", "#8a3d78", {"shade": 0.62}),
		"gun": k.mat_toon("PIR_Gun", "#4b4a5c", {"shade": 0.62, "hi": 0.12}),
		"gun_o": k.mat_toon("PIR_GunGold", "#d8a23a", {"shade": 0.7}),
		"ink": k.mat_outline(),
	}, true)


const SKULL := [[-0.6, 0.9], [0.6, 0.9], [1.0, 0.3], [0.8, -0.3], [0.45, -0.45], [0.4, -1.0], [-0.4, -1.0], [-0.45, -0.45], [-0.8, -0.3], [-1.0, 0.3]]


## A skull painted on a part: gold, its sockets dark.
func _skull(name: String, at, normal, target, size: float, up = Vector3(0, 0, 1), cuts = 1, o := {}) -> void:
	var a: Dictionary = k._kw(["up", Vector3(0, 0, 1), "cuts", 1], [up, cuts], o)
	k.decal(name, Automaton._scale(SKULL, size), at, normal, target, {"mat": "gold", "up": a["up"], "cuts": a["cuts"], "outline": 0})
	for ex in [-0.4, 0.4]:
		k.decal(name + "Eye", [[ex * size - size * 0.22, size * 0.32], [ex * size + size * 0.22, size * 0.32],
				[ex * size + size * 0.22, -size * 0.12], [ex * size - size * 0.22, -size * 0.12]],
			at, normal, target, {"mat": "joint", "up": a["up"], "offset": 0.009, "outline": 0, "cuts": a["cuts"]})


## A skull in the round (facing forward), s its half-width: the dome, the cheeks, the jaw, the dark sockets.
func skull3d(name: String, c, s: float, mat = "gold") -> void:
	var cc: Vector3 = k._v3(c)
	k.ball(name, cc + Vector3(0, 0, s * 0.25), s, mat, {"scale": Vector3(1.0, 1.05, 0.95), "seg": 12})
	k.box(name + "Jaw", Vector3(s * 1.15, s * 1.0, s * 0.8), cc + Vector3(0, -s * 0.25, -s * 0.8), {"mat": mat, "bevel": s * 0.14,
		"taper": [[0.75, 0.9], [1.0, 1.0]]})
	for ex in [-1.0, 1.0]:
		k.ball(name + "Socket", cc + Vector3(ex * s * 0.4, -s * 0.84, s * 0.12), s * 0.3, "joint", {"seg": 8})
		k.box(name + "Tooth", Vector3(s * 0.2, s * 0.06, s * 0.36), cc + Vector3(ex * s * 0.22, -s * 0.76, -s * 0.98), {"mat": "joint", "bevel": 0.0})
	k.box(name + "Nose", Vector3(s * 0.22, s * 0.1, s * 0.3), cc + Vector3(0, -s * 0.94, -s * 0.36), {"mat": "joint", "bevel": 0.0,
		"taper": [[1.0, 1.0], [0.3, 1.0]]})


## The pauldron: red lacquer, the gold skull on it, gold teeth under its rim.
func pauldron_mark(pd, x: float, sx: float, S: Vector3) -> void:
	pd.mesh.mats[0] = k.M["armor_r"]
	pd.touched()
	_skull("PauldronSkull", Vector3(x + 0.15 * sx, 0.0, S.z - 0.012), Vector3(sx, -0.05, 0.12), pd, 0.05)
	for kk in 4:
		var y := -0.082 + kk * 0.055
		var mid := 1.0 if kk in [1, 2] else 0.0
		k.tube("PauldronTooth", Vector3(x + (0.078 + 0.006 * mid) * sx, y, S.z - 0.115), Vector3(x + 0.086 * sx, y, S.z - 0.185 - 0.02 * (kk % 2)),
			0.017, 0.003, {"mat": "gold", "seg": 6})
	for kk in 3:
		k.ball("PauldronStud", Vector3(x + 0.04 * sx, -0.066 + kk * 0.066, S.z + 0.094 - 0.012 * absi(kk - 1)), 0.014, "gold", {"seg": 6})


## The helmet: a dark shell, a mask with red eye slits under a heavy brow, a grille narrowing to the chin, gold jaw guards.
func head() -> void:
	k.bone("head")
	k.tube("Neck", Vector3(0, 0.012, 1.57), Vector3(0, 0.006, 1.68), 0.05, 0.048, {"mat": "joint"})
	k.loft("Skull", Vector3(0, 0.02, 1.645), Vector3(0, 0.022, 1.86), [[0, 0.058, 0.075, 2.6], [0.45, 0.088, 0.104, 2.6], [0.8, 0.092, 0.107, 2.4],
		[1, 0.07, 0.08, 2.2]], {"mat": "joint", "cap": 0.5})
	k.loft("Face", Vector3(0, -0.066, 1.63), Vector3(0, -0.07, 1.80),
		[[0, 0.014, 0.016, 3], [0.3, 0.038, 0.03, 3.2], [0.62, 0.064, 0.038, 3.4], [0.86, 0.074, 0.036, 3.4], [1, 0.07, 0.03, 3]],
		{"mat": "grey", "cap": 0.3})
	k.box("Brow", Vector3(0.15, 0.04, 0.03), Vector3(0, -0.088, 1.792), {"mat": "joint", "bevel": 0.009, "taper": [[1.0, 1.0], [0.86, 0.8]], "r": k.rot(14)})
	k.box("Snout", Vector3(0.044, 0.03, 0.115), Vector3(0, -0.098, 1.69), {"mat": "joint", "bevel": 0.008, "taper": [[0.45, 1.0], [1.0, 1.0]], "r": k.rot(-5)})
	for kk in 3:
		k.box("Grille", Vector3(0.007, 0.012, 0.075 - 0.012 * absi(kk - 1)), Vector3((kk - 1) * 0.012, -0.113, 1.70), {"mat": "grey", "bevel": 0.0, "r": k.rot(-5)})
	for sx in [1.0, -1.0]:
		k.box("Eye", Vector3(0.046, 0.012, 0.014), Vector3(0.036 * sx, -0.105, 1.758), {"mat": "eye", "bevel": 0.0, "r": k.rot(0, 12 * sx, -16 * sx)})
		k.box("EyeLid", Vector3(0.056, 0.016, 0.012), Vector3(0.038 * sx, -0.106, 1.772), {"mat": "joint", "bevel": 0.004, "r": k.rot(0, 16 * sx, -16 * sx)})
		k.box("Jaw", Vector3(0.026, 0.09, 0.07), Vector3(0.07 * sx, -0.04, 1.685), {"mat": "armor2", "bevel": 0.008, "r": k.rot(0, -12 * sx, 22 * sx),
			"taper": [[0.7, 0.7], [1.0, 1.0]]})
		k.tube("EarBolt", Vector3(0.08 * sx, 0.02, 1.75), Vector3(0.1 * sx, 0.02, 1.75), 0.028, 0.022, {"mat": "armor2", "seg": 10})
		A.cable("NeckHose", [Vector3(0.045 * sx, -0.03, 1.66), Vector3(0.07 * sx, -0.045, 1.60), Vector3(0.06 * sx, -0.07, 1.555)], 0.013,
			{"mat": "cable", "seg": 6, "steps": 3})


const _Z0 := 1.835
const _CY := 0.025
const _N := 36
const _M := 5
const _TILT := 0.22


## A point of the tricorn's brim: i round it (0 = in front, turning to its left), s out from the crown (0) to its edge (1).
static func _brim_pt(i: float, s: float) -> Vector3:
	var ph := TAU * i / _N
	var c3 := cos(3 * ph)
	var far := 0.215 * (1 + 0.30 * c3)                        # (the corners far out)
	var up := 0.118 * pow(maxf(0.0, 0.5 - 0.5 * c3), 0.85)    # (the sides turned up, the corners flat)
	var r := 0.098 + (far - 0.098) * s
	var z := _Z0 + up * pow(s, 1.5) + _TILT * cos(ph) * (r - 0.098)       # (cocked back: the front point up off the eyes)
	return Vector3(sin(ph) * r, _CY - cos(ph) * r, z)


## The hat: a low crown, a wide brim turned up on three sides - a point in front, two behind - bound in gold, a gold
## band, a skull on each front flap.
func tricorn() -> void:
	k.bone("head")
	var z0 := _Z0
	var cy := _CY
	k.loft("Crown", Vector3(0, cy, z0 - 0.012), Vector3(0, cy + 0.01, z0 + 0.12),
		[[0, 0.104, 0.112, 2.3], [0.5, 0.098, 0.106, 2.2], [0.84, 0.072, 0.08, 2.1], [1, 0.034, 0.04, 2]], {"mat": "hat", "cap": 0.5})
	k.tube("HatBand", Vector3(0, cy, z0 - 0.004), Vector3(0, cy, z0 + 0.022), 0.111, 0.109, {"mat": "gold", "seg": 20})
	var rings: Array = []
	for kk in _M + 1:
		var ring: Array = []
		for i in _N:
			ring.append(_brim_pt(i, float(kk) / _M))
		rings.append(ring)
	var brim = A.skin("Brim", rings, "hat", {"closed": true, "thick": 0.014})
	var trim: Array = []
	for s in [0.92, 0.98, 1.03]:
		var ring: Array = []
		for i in _N:
			ring.append(_brim_pt(i, s))
		trim.append(ring)
	A.skin("BrimTrim", trim, "gold", {"closed": true, "thick": 0.02})
	for sx in [1.0, -1.0]:
		var ph := deg_to_rad(52 * sx)
		var c3 := cos(3 * ph)
		var far := 0.215 * (1 + 0.30 * c3)
		var r := 0.098 + (far - 0.098) * 0.62
		var at := Vector3(sin(ph) * r, cy - cos(ph) * r, z0 + 0.118 * pow(maxf(0.0, 0.5 - 0.5 * c3), 0.85) * pow(0.62, 1.5) + _TILT * cos(ph) * (r - 0.098))
		var nrm := Vector3(sin(ph), -cos(ph), 0.45)
		var upv := Vector3(-sin(ph) * 0.45, cos(ph) * 0.45, 1.0)
		_skull("HatSkull", at, nrm, brim, 0.03, {"up": upv})
		for an in [35, -35]:       # the crossed bones behind it
			var c := cos(deg_to_rad(an))
			var s_ := sin(deg_to_rad(an))
			var bone_ := [[-0.05, -0.006], [0.05, -0.006], [0.05, 0.006], [-0.05, 0.006]]
			var pts: Array = []
			for p in bone_:
				pts.append([p[0] * c - p[1] * s_, p[0] * s_ + p[1] * c - 0.004])
			k.decal("HatBones", pts, at, nrm, brim, {"mat": "gold", "up": upv, "cuts": 1, "outline": 0, "offset": 0.002, "thick": 0.004})


# The coat round the chest: (z, rx, ry, cy, how far round each side its front edge is - degrees from behind)
const MANTLE := [[1.075, 0.186, 0.136, 0.004, 138], [1.20, 0.172, 0.124, 0.004, 138], [1.32, 0.202, 0.137, 0.004, 140], [1.46, 0.224, 0.146, 0.004, 144],
		[1.565, 0.218, 0.140, 0.006, 150], [1.615, 0.165, 0.118, 0.012, 152], [1.635, 0.118, 0.105, 0.03, 138], [1.675, 0.15, 0.13, 0.06, 112]]


static func _mantle(z: float, table = null) -> Array:
	var t_: Array = table if table != null and not (table as Array).is_empty() else MANTLE
	for kk in t_.size() - 1:
		var a: Array = t_[kk]
		var b: Array = t_[kk + 1]
		if z <= b[0] or kk == t_.size() - 2:
			var t: float = (z - a[0]) / (b[0] - a[0])
			var out: Array = []
			for i in range(1, 5):
				out.append(a[i] + (b[i] - a[i]) * t)
			return out
	return []


## Rings of the coat at the heights zs: all the way round the back, or (a_from = [side, degrees in from its front edge])
## a lapel's strip. table: a coat's own shape (MANTLE's columns).
static func _mantle_rings(zs: Array, a_from = null, grow = 0.0, cols = 22, table = null, o := {}) -> Array:
	var a: Dictionary = Kit._kw(["a_from", null, "grow", 0.0, "cols", 22, "table", null], [a_from, grow, cols, table], o)
	var rings: Array = []
	for z in zs:
		var m := _mantle(z, a["table"])
		var rx: float = m[0]
		var ry: float = m[1]
		var cy: float = m[2]
		var op: float = m[3]
		var g: float = a["grow"]
		if a["a_from"] == null:
			rings.append(Automaton.arc(Vector3(0, cy, z), rx + g, ry + g, -op, op, a["cols"]))
		else:
			var sx: float = a["a_from"][0]
			var w: float = a["a_from"][1]
			rings.append(Automaton.arc(Vector3(0, cy, z), rx + g, ry + g, (op - w) * sx, (op + 1.5) * sx, 3))
	return rings


func coat() -> void:
	# ---- round the chest and the waist: open in front, the lapels turned back and studded, a standing collar
	k.bone("chest")
	# (a little proud of the waist's part, which it overlaps: a seam, nothing in one plane)
	A.skin("Coat", _mantle_rings([1.30, 1.38, 1.46, 1.52, 1.565, 1.615, 1.635, 1.655, 1.675], {"grow": 0.004}), "coat", {"closed": false, "thick": 0.016})
	for sx in [1.0, -1.0]:
		A.skin("Lapel", _mantle_rings([1.30, 1.38, 1.46, 1.52, 1.565, 1.61], {"a_from": [sx, 13], "grow": 0.012}), "coat2", {"closed": false, "thick": 0.014})
		for kk in 4:
			var z := 1.33 + kk * 0.075
			var m := _mantle(z)
			var a := deg_to_rad((m[3] - 6) * sx)
			k.ball("LapelStud", Vector3((m[0] + 0.02) * sin(a), m[2] + (m[1] + 0.02) * cos(a), z), 0.012, "gold", {"seg": 6})
	# a yoke over the shoulders and the upper back, its edge in points, studded
	var yoke: Array = []
	for zg in [[1.44, 0.016], [1.50, 0.018], [1.565, 0.018], [1.612, 0.016]]:
		var z: float = zg[0]
		var g: float = zg[1]
		var m := _mantle(z)
		var ring: Array = Automaton.arc(Vector3(0, m[2], z), m[0] + g, m[1] + g, -118, 118, 24)
		if z == 1.44:
			for i in ring.size():
				var p: Vector3 = ring[i]
				ring[i] = Vector3(p.x, p.y, p.z + (0.045 if i % 4 == 2 else (0.02 if i % 2 else 0.0)))
		yoke.append(ring)
	A.skin("Yoke", yoke, "coat2", {"closed": false, "thick": 0.012})
	var studs: Array = Automaton.arc(Vector3(0, 0.004, 1.47), 0.244, 0.166, -118, 118, 24)
	for i in range(0, 25, 4):
		k.ball("YokeStud", studs[i], 0.012, "gold", {"seg": 6})
	k.bone("spine")
	A.skin("CoatWaist", _mantle_rings([1.075, 1.14, 1.20, 1.26, 1.32]), "coat", {"closed": false, "thick": 0.016})
	for sx in [1.0, -1.0]:
		A.skin("LapelWaist", _mantle_rings([1.075, 1.14, 1.20, 1.26, 1.32], {"a_from": [sx, 13], "grow": 0.008}), "coat2", {"closed": false, "thick": 0.014})
		for kk in 3:
			var z := 1.105 + kk * 0.075
			var m := _mantle(z)
			var a := deg_to_rad((m[3] - 6) * sx)
			k.ball("LapelStud", Vector3((m[0] + 0.016) * sin(a), m[2] + (m[1] + 0.016) * cos(a), z), 0.012, "gold", {"seg": 6})
	# ---- hoses down the back, like tentacles
	k.bone("chest")
	for xo in [[0.085, 0.50, 0.10], [-0.07, 0.40, 0.085], [0.01, 0.58, 0.075], [-0.15, 0.34, 0.06], [0.155, 0.28, 0.055]]:
		var x0: float = xo[0]
		var ln: float = xo[1]
		var out: float = xo[2]
		var sg := 1.0 if x0 >= 0 else -1.0
		A.cable("Cable", [Vector3(x0, 0.10, 1.585), Vector3(x0 * 1.2, 0.155 + out * 0.4, 1.60), Vector3(x0 * 1.45, 0.17 + out, 1.56 - ln * 0.3),
				Vector3(x0 * 1.55 + 0.02 * sg, 0.19 + out * 0.8, 1.56 - ln * 0.7), Vector3(x0 * 1.35 + 0.05 * sg, 0.17 + out * 0.3, 1.56 - ln),
				Vector3(x0 * 1.3 + 0.08 * sg, 0.20 + out * 0.3, 1.585 - ln)],
			0.024, 0.007, {"mat": "cable", "seg": 7, "steps": 4})
	# ---- the belt: leather, a gold buckle, pouches, the skull hanging from it
	k.bone("pelvis")
	k.loft("BeltL", Vector3(0, 0.004, 1.048), Vector3(0, 0.004, 1.106), [[0, 0.206, 0.158, 2.6], [1, 0.204, 0.156, 2.6]], {"mat": "leather", "seg": 24})
	k.box("BuckleP", Vector3(0.085, 0.02, 0.075), Vector3(0.01, -0.158, 1.077), {"mat": "gold", "bevel": 0.01})
	k.box("BuckleIn", Vector3(0.045, 0.012, 0.038), Vector3(0.01, -0.168, 1.077), {"mat": "leather", "bevel": 0.004})
	k.box("BuckleBar", Vector3(0.012, 0.014, 0.05), Vector3(0.01, -0.172, 1.077), {"mat": "gold", "bevel": 0.0})
	for pw in [[0.105, 0.062], [-0.165, 0.05]]:
		var px: float = pw[0]
		var w: float = pw[1]
		var a := atan2(px, 0.19)
		var r: Basis = k.rot(0, 0, -rad_to_deg(a) * 0.5)
		k.box("Pouch", Vector3(w, 0.04, 0.078), Vector3(px, -0.156 + absf(px) * 0.2, 1.062), {"mat": "leather", "bevel": 0.01, "r": r})
		k.box("PouchFlap", Vector3(w + 0.006, 0.044, 0.03), Vector3(px, -0.158 + absf(px) * 0.2, 1.09), {"mat": "coat2", "bevel": 0.006, "r": r})
		k.box("PouchClasp", Vector3(0.016, 0.012, 0.02), Vector3(px, -0.18 + absf(px) * 0.2, 1.074), {"mat": "gold", "bevel": 0.0, "r": r})
	skull3d("BeltSkull", Vector3(-0.088, -0.182, 1.04), 0.04)
	k.box("BeltSkullChain", Vector3(0.014, 0.014, 0.05), Vector3(-0.088, -0.162, 1.095), {"mat": "gold", "bevel": 0.0})
	k.box("BeltBack", Vector3(0.07, 0.02, 0.07), Vector3(0, 0.166, 1.077), {"mat": "gold", "bevel": 0.008})
	# ---- the tails: long, flaring, their hems in tatters
	var rag_b := [0.0, 0.13, 0.03, 0.17, 0.0, 0.09, 0.05, 0.16, 0.02, 0.12, 0.0, 0.18, 0.06, 0.02, 0.15, 0.0, 0.11, 0.04, 0.17, 0.0, 0.08]
	k.bone("coat.B")
	var tb = A.drape("TailBack", -62, 62, [0, 0.004, 0.188, 0.140, 1.085], [0, 0.08, 0.40, 0.40, 0.36], {"cols": 20, "rows": 8, "thick": 0.016,
		"pleat": 0.022, "waves": 3.5, "phase": PI, "rag": rag_b,
		"skip": [[7, 3], [7, 9], [7, 15], [6, 9], [7, 10], [5, 4], [4, 16], [6, 17]]})
	# the pirates' mark on it: the skull, its tentacles under it
	_skull("TailSkull", Vector3(0, 0.36, 0.90), Vector3(0, 1, 0.12), tb, 0.085, {"cuts": 1})
	for kk in 6:
		var a := deg_to_rad(-62 + kk * 24.8)
		var ln := 0.20 - 0.03 * absf(kk - 2.5)
		var x0 := sin(a) * 0.035
		var x1 := sin(a) * (0.07 + ln)
		var y0 := -0.085
		var y1 := -0.085 - cos(a) * ln - 0.03
		var xm := (x0 + x1) * 0.5 + sin(a) * 0.03
		var ym := (y0 + y1) * 0.5
		k.decal("TailTentacle", [[x0 - 0.014, y0], [x0 + 0.014, y0], [xm + 0.012, ym], [x1 + 0.004, y1], [xm - 0.012, ym - 0.008]],
			Vector3(0, 0.36, 0.90), Vector3(0, 1, 0.12), tb, {"mat": "gold", "outline": 0, "cuts": 1})
	for side in [[1.0, ".L"], [-1.0, ".R"]]:
		var sx: float = side[0]
		k.bone("coat" + side[1])
		var rag: Array = rag_b.slice(5) if sx > 0 else rag_b.slice(2)
		A.drape("TailSide", 44 * sx, [134 * sx, 100 * sx], [0, 0.004, 0.188, 0.140, 1.085], [0, 0.04, 0.41, 0.30, 0.40], {"cols": 14, "rows": 8,
			"thick": 0.016, "pleat": 0.02, "waves": 2.5, "rag": rag, "skip": [[7, 4], [7, 10], [6, 10], [5, 6], [3, 9]], "grow": 0.014})      # (over the back tail's edge, proud of it)


const _G := Vector3(0, -0.4, 1.2)


static func _at(fwd: float, up: float, side := 0.0) -> Vector3:
	return Vector3(_G.x + side, _G.y - fwd, _G.z + up)


## A heavy rifle: a fat barrel in its housing, two glowing cells along it, a flared muzzle, leather on the grip and stock.
func rifle() -> void:
	k.bone("gun")
	k.box("Grip", Vector3(0.036, 0.048, 0.10), _at(-0.012, -0.02), {"mat": "leather", "r": k.rot(-14), "bevel": 0.008})
	k.box("Guard", Vector3(0.016, 0.085, 0.012), _at(0.035, -0.022), {"mat": "gun_o", "bevel": 0.0})
	k.box("Receiver", Vector3(0.07, 0.34, 0.105), _at(0.06, 0.075), {"mat": "gun", "bevel": 0.012})
	k.box("ReceiverTrim", Vector3(0.074, 0.30, 0.018), _at(0.06, 0.128), {"mat": "gun_o", "bevel": 0.004, "outline": 0.003})
	k.box("ReceiverPlate", Vector3(0.076, 0.12, 0.05), _at(0.02, 0.07), {"mat": "armor2", "bevel": 0.006})
	k.box("Stock", Vector3(0.052, 0.21, 0.09), _at(-0.205, 0.06), {"mat": "leather", "taper": [1.0, 0.72], "bevel": 0.012})
	k.box("StockPlate", Vector3(0.056, 0.03, 0.115), _at(-0.315, 0.05), {"mat": "gun_o", "bevel": 0.006})
	k.tube("Housing", _at(0.22, 0.075), _at(0.56, 0.075), 0.05, 0.046, {"mat": "gun", "seg": 14})
	for side in [1.0, -1.0]:
		k.tube("Cell", _at(0.27, 0.075, 0.05 * side), _at(0.50, 0.075, 0.05 * side), 0.023, {"mat": "glow", "seg": 10, "outline": 0})
		for f in [0.265, 0.385, 0.505]:
			k.tube("CellBand", _at(f - 0.012, 0.075, 0.05 * side), _at(f + 0.012, 0.075, 0.05 * side), 0.027, {"mat": "gun_o", "seg": 10})
	k.tube("ForeBand", _at(0.545, 0.075), _at(0.575, 0.075), 0.055, {"mat": "gun_o", "seg": 14})
	k.box("ForeGrip", Vector3(0.042, 0.11, 0.05), _at(0.27, 0.0), {"mat": "leather", "bevel": 0.008})
	k.tube("Barrel", _at(0.55, 0.075), _at(0.74, 0.075), 0.03, {"mat": "gun", "seg": 12})
	k.tube("Muzzle", _at(0.70, 0.075), _at(0.80, 0.075), 0.036, 0.05, {"mat": "gun", "seg": 14})
	k.tube("MuzzleRim", _at(0.785, 0.075), _at(0.805, 0.075), 0.053, {"mat": "gun_o", "seg": 14})
	k.tube("MuzzleGlow", _at(0.80, 0.075), _at(0.81, 0.075), 0.026, {"mat": "glow", "seg": 10, "outline": 0})
	k.box("Mag", Vector3(0.045, 0.08, 0.11), _at(0.10, -0.025), {"mat": "gun", "r": k.rot(8), "bevel": 0.008})
	k.tube("Scope", _at(0.0, 0.158), _at(0.17, 0.158), 0.022, {"mat": "gun", "seg": 10})
	k.tube("ScopeFront", _at(0.15, 0.158), _at(0.2, 0.158), 0.028, {"mat": "gun_o", "seg": 10})
	k.tube("ScopeLens", _at(0.196, 0.158), _at(0.204, 0.158), 0.02, {"mat": "eye", "seg": 8, "outline": 0})


func build(kit = null) -> void:
	if kit != null:
		k = kit
	A.k = k
	materials()
	A.MARK = "skull"
	A.PAULDRON_MARK[0] = pauldron_mark
	k.mirror(A.legs)
	A.body()
	head()
	tricorn()
	k.mirror(A.arms)
	coat()
	rifle()
