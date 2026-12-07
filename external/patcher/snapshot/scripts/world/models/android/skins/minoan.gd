extends RefCounted
## The Minoan android (the towns' guards and citizens) - the port of external/blender/automaton/minoan.py: a machine of
## ceramic and bronze in a triceratops's image - a big beaked head with two long brow horns curving forward and a nose
## horn, a great scalloped frill as wide as the shoulders, painted with spirals and radial petals, its edge studded; a
## broad chest of layered plates round a glowing core, lit seams; big round pauldrons with spiral roundels; a meander
## belt, a short patterned apron front and back; heavy thighs with painted bosses, greaves, three-toed clawed feet.
## Armed three ways - a laser rifle, a laser bow (a quiver on its back) and a labrys - each weapon on its own materials
## (MIN_Rifle*, MIN_Bow*, MIN_Axe*): the game shows one of them (CosmosModels.apply's `hide`), so the three are one model.
##
## The body is shared: the palace guard and the other empires' androids (guard.gd, athenian.gd, spartan.gd,
## mycenaean.gd, ionian.gd, cycladic.gd) `extends` this script - their own palettes (materials()), marks (style()) and
## heads (head()). What the Python patched on the module (Mn.style / Mn.paints / ...) is this instance's: one skin's
## settings never reach another's build.
##
## A skin's interface (build.gd): build(kit) - it runs make() (the Python's build(): a subclass overrides make(), not
## build()), then cuts the apron and the cape where they bend (the Python did that inside kit.merge_parts); after
## kit.merge_parts() the build calls merged(kit, made) - the apron's and the cape's weights (pelvis / thighs, chest /
## coat.B). tail_solver(name, P, mats, rig): the cape's bone. Its parts are the kit's (box / loft / tube / ball) and its
## own: slab (a chamfered plate of any outline), sweep (a tube along a path), lathe (turned parts), hull (a skull through
## stations), and paint laid proud of a surface - stroke (a line) and patch (a filled shape) - on `flat` planes or any
## surface function (a Callable (u, v) -> [point, normal]). Every function keeps the Python's parameters; its keyword
## ones in a trailing Dictionary (kit.gd's header).

const Kit := preload("res://scripts/world/models/android/kit.gd")
const Rig := preload("res://scripts/world/models/android/rig.gd")

var k                       # the kit (kit.gd) of the build under way

const GUN_HAND_R := Vector3(0.0, -0.075, -0.03)
const GUN_HAND_L := Vector3(0.0, 0.26, -0.03)
const KNEE_Z := Kit.HIP_Z - Kit.THIGH
const AZ := Kit.ANKLE_Z

# The cape: a bone of its own, hanging from the shoulders down the back (tail_solver). (A skin without the cape sets
# EXTRA_BONES to {} - its rig then has no coat.B and tail_solver is never asked.)
var EXTRA_BONES := {
	"coat.B": ["pelvis", Vector3(0.0, 0.14, 1.52), Vector3(0, 0, -1), Vector3(0, -1, 0), 1.2],
}
var GUN_FOLD := {}
var POD := {}
var GEAR := {}

const CAPE_CLEAR := 0.07       # (m: how far behind a leg the cape keeps - the leg's half-thickness, less the cape's own offset back)
const CAPE_BAND := [1.545, 1.42]   # (z at rest: the cape's top band, on the chest above the first, on its bone below the second -
const CAPE_CUTS := [1.52, 1.495, 1.47, 1.445, 1.42]   # a soft fold under the clasp, where it bends over a chair's back)
# In a chair (rig SEATS["sit"]): the cape's bone moved back over the chair's top rail and swung back. (angle back
# (degrees), where its head goes: forward of the top rail's back face, up from its top (m))
const CAPE_SIT := [24.0, 0.047, 0.12]

var STYLE := {}
var APRON: Array = []       # the apron's parts: hung from the thighs when the parts are merged (merged())
var CAPE: Array = []        # the cape's parts on its bone: their top band on the chest too
var _apron_w := {}
var _cape_w := {}


## The cape: it hangs from the shoulders - carried by the chest, turning with it, staying upright as the body leans -
## a little out behind, pushed further by a leg swung back; lying down, it lies with the body.
func tail_solver(name: String, P: Dictionary, mats: Dictionary, rig) -> Transform3D:
	var follow: Transform3D = mats["chest"] * ((rig.REST["chest"] as Transform3D).affine_inverse() * rig.REST[name])
	var tip := absf(fposmod(float(P["ppitch"]) + 180.0, 360.0) - 180.0)
	var w := minf(1.0, tip / 55.0)               # (0 upright .. 1 lying / flipping: with the body)
	var yaw: Basis = Rig._rz(float(P["pyaw"]) + float(P["twist"]))
	var fwd := yaw * Vector3(0, -1, 0)
	var back := 0.0
	for sf in [".L", ".R"]:
		back = maxf(back, -((mats["thigh" + sf] as Transform3D).basis * Vector3(0, 1, 0)).dot(fwd))
	var ang := 5.0 + rad_to_deg(asin(maxf(0.0, minf(1.0, back)))) * 0.75
	# ... and further, out over the legs: clear of a knee, a shin, a heel kicked up behind
	var piv := follow.origin
	var seat = P.get("seat", "")
	if seat == null:
		seat = ""
	var side := (yaw * Vector3(1, 0, 0)).normalized()
	var rest_b: Basis = (rig.REST[name] as Transform3D).basis
	if seat == "sit":                       # (over the chair's back)
		var hi: Vector3 = Rig.SEATS["sit"]["rail"][1]
		var hang0: Basis = Basis(side, deg_to_rad(CAPE_SIT[0])) * yaw * rest_b
		return Rig._m4(hang0, Vector3(0.0, hi.y - CAPE_SIT[1], hi.z + CAPE_SIT[2]))
	var pts: Array = []
	for sf in [".L", ".R"]:
		var kn: Vector3 = (mats["shin" + sf] as Transform3D).origin
		var an: Vector3 = (mats["foot" + sf] as Transform3D).origin
		for q in [kn, (kn + an) * 0.5, an, an + (an - kn).normalized() * 0.06]:
			pts.append([q, CAPE_CLEAR])
	if seat == "stool":                     # (clear of the seat of its own pelvis, and the stool's cushion)
		var pel: Transform3D = mats["pelvis"]
		pts.append([pel.origin + pel.basis * Vector3(0, -0.06, -0.17), 0.0])
		var shi: Vector3 = Rig.SEATS["stool"]["seat"][1]
		pts.append([Vector3(0.0, shi.y, shi.z), -0.01])
	for qc in pts:
		var r: Vector3 = qc[0] - piv
		var drop := -r.z
		if drop > 0.15:
			ang = maxf(ang, rad_to_deg(atan2(r.dot(-fwd) + float(qc[1]), drop)))
	var hang: Basis = Basis(side, deg_to_rad(ang)) * yaw * rest_b
	var q := Quaternion(hang.orthonormalized()).slerp(Quaternion(follow.basis.orthonormalized()), w)
	return Rig._m4(Basis(q), follow.origin)


func materials(kit = null) -> void:
	if kit != null:
		k = kit
	k.M.merge({
		"armor": k.mat_toon("AUT_Armor", "#efe2c2", {"shade": 0.62, "hi": 0.06, "tint": [0.95, 0.9, 0.96]}),
		"armor2": k.mat_toon("AUT_Armor2", "#d6c294", {"shade": 0.64, "tint": [0.95, 0.9, 0.96]}),
		"joint": k.mat_toon("MIN_Joint", "#1d2c4c", {"shade": 0.62}),
		"grey": k.mat_toon("MIN_Navy", "#30507e", {"shade": 0.64}),
		"red": k.mat_toon("AUT_Red", "#b8261c", {"shade": 0.68, "hi": 0.05}),
		"red2": k.mat_toon("AUT_Red2", "#7a1712", {"shade": 0.7}),
		"glow": k.mat_glow("AUT_Glow", "#48e2ff", 1.6),
		"glow_y": k.mat_glow("AUT_GlowY", "#c8f8ff", 1.7),
		"gold": k.mat_toon("MIN_Gold", "#e6b440", {"shade": 0.66, "hi": 0.15}),
		"horn": k.mat_toon("MIN_HornBone", "#f2ead6", {"shade": 0.64, "hi": 0.05}),
		"claw": k.mat_toon("MIN_Claw", "#2b2420", {"shade": 0.62, "hi": 0.1}),
		"cloth": k.mat_toon("MIN_Cloth", "#f1ebdd", {"shade": 0.66}),
		"coat": k.mat_toon("MIN_CapeCloth", "#a5241d", {"shade": 0.62}),
		"coat2": k.mat_toon("MIN_CapeCloth2", "#6c1511", {"shade": 0.66}),
		# the weapons, each its own (a variant shows one)
		"rifle": k.mat_toon("MIN_RifleBody", "#e9d9ae", {"shade": 0.64, "hi": 0.08}),
		"rifle_d": k.mat_toon("MIN_RifleDark", "#2c3c5e", {"shade": 0.62, "hi": 0.1}),
		"rifle_t": k.mat_toon("MIN_RifleGold", "#e9b84a", {"shade": 0.66, "hi": 0.15}),
		"rifle_g": k.mat_glow("MIN_RifleGlow", "#4fe6ff", 1.8),
		"bow": k.mat_toon("MIN_BowGold", "#e9b84a", {"shade": 0.66, "hi": 0.15}),
		"bow_g": k.mat_glow("MIN_BowGlow", "#5ef0ff", 2.0),
		"bow_q": k.mat_toon("MIN_BowQuiver", "#c99a3a", {"shade": 0.66}),
		"axe": k.mat_toon("MIN_AxeBlade", "#efe2c2", {"shade": 0.64, "hi": 0.1}),
		"axe_r": k.mat_toon("MIN_AxeRed", "#a8241c", {"shade": 0.66}),
		"axe_g": k.mat_glow("MIN_AxeGlow", "#5ef0ff", 2.0),
		"axe_h": k.mat_toon("MIN_AxeHaft", "#7a1d18", {"shade": 0.66, "hi": 0.05}),
		"ink": k.mat_outline(),
	}, true)
	paints()


## The painted patterns' two colours, by the palette's keys: `paint` (the spirals, the petals' hearts) and `line` (thin
## borders).
func paints(paint = "grey", line = "red") -> void:
	k.M["paint"] = k.M[paint]
	k.M["line"] = k.M[line]


# ---------------------------------------------------------------- parts of its own

static func _v2(p) -> Vector2:
	return Vector2(float(p[0]), float(p[1]))


static func _num(x) -> bool:
	return x is float or x is int


## A mesh made here, on the current bone (as kit.mesh_object; no outline): smooth, its edges sharper than `deg` kept hard.
func _obj(name: String, bm, mats: Array, smooth = true, deg = 50.0, recalc = true, o := {}):
	var a: Dictionary = k._kw(["smooth", true, "deg", 50.0, "recalc", true], [smooth, deg, recalc], o)
	var ob = k.mesh_object(name, bm, mats, {"smooth": a["smooth"], "outline": 0.0, "recalc": a["recalc"]})
	if a["smooth"] and k._truthy(a["deg"]):
		bm.mark_sharp_by_angle(float(a["deg"]))
	return ob


## A kit part's hard edges kept hard (its caps, a boxy section's corners).
func crease(ob, deg = 50.0):
	ob.mesh.mark_sharp_by_angle(float(deg))
	ob.touched()
	return ob


func loft(name: String, p1, p2, secs: Array, o := {}):
	return crease(k.loft(name, p1, p2, secs, {"outline": 0.0}.merged(o, true)))


static func mir(v, sx: float) -> Vector3:
	return Vector3(v[0] * sx, v[1], v[2])


## A flat plate of any outline, its face chamfered: pts (u, v; m) in the plane facing `nrm` at `at` - u along `uhint`
## (squared to the plane), v the other way (toward `vhint`); `thick` deep, half sunk; off = (u, v, out) shifts it in
## its own plane and out along the normal.
func slab(name: String, pts: Array, at, nrm, uhint = Vector3(1, 0, 0), thick = 0.02, mat = "armor", bevel = 0.006,
		off = [0.0, 0.0, 0.0], vhint = Vector3(0, 0, 1), o := {}):
	var a: Dictionary = k._kw(["uhint", Vector3(1, 0, 0), "thick", 0.02, "mat", "armor", "bevel", 0.006, "off", [0.0, 0.0, 0.0],
		"vhint", Vector3(0, 0, 1)], [uhint, thick, mat, bevel, off, vhint], o)
	var th: float = a["thick"]
	var n: Vector3 = k._v3(nrm).normalized()
	var uh: Vector3 = k._v3(a["uhint"])
	var eu := (uh - n * uh.dot(n)).normalized()
	var ev := n.cross(eu)
	if ev.dot(k._v3(a["vhint"])) < 0:
		ev = -ev
	var of = a["off"]
	var org: Vector3 = k._v3(at) + eu * float(of[0]) + ev * float(of[1]) + n * float(of[2])
	var P: Array = []
	for p in pts:
		P.append(_v2(p))
	var cnt := P.size()
	var area := 0.0
	for i in cnt:
		var p0: Vector2 = P[i]
		var p1: Vector2 = P[(i + 1) % cnt]
		area += p0.x * p1.y - p1.x * p0.y
	if area < 0:
		P.reverse()
	var ins: Array = []
	var c := minf(float(a["bevel"]), th * 0.6)
	for i in cnt:
		var p0: Vector2 = P[(i - 1 + cnt) % cnt]
		var p1: Vector2 = P[i]
		var p2: Vector2 = P[(i + 1) % cnt]
		var d1 := (p1 - p0).normalized()
		var d2 := (p2 - p1).normalized()
		var n1 := Vector2(-d1.y, d1.x)       # (inward, the outline counter-clockwise)
		var n2 := Vector2(-d2.y, d2.x)
		var m := (n1 + n2) / maxf(0.4, 1.0 + n1.dot(n2))
		ins.append(p1 + m * c)
	var bm = k.poly()
	var lo := PackedInt32Array()
	var mid := PackedInt32Array()
	var top := PackedInt32Array()
	for p in P:
		lo.append(bm.add_vert(org + eu * p.x + ev * p.y - n * th * 0.5))
	if c > 0:
		for p in P:
			mid.append(bm.add_vert(org + eu * p.x + ev * p.y + n * (th * 0.5 - c)))
		for p in ins:
			top.append(bm.add_vert(org + eu * p.x + ev * p.y + n * th * 0.5))
	else:
		for p in P:
			mid.append(bm.add_vert(org + eu * p.x + ev * p.y + n * th * 0.5))
		top = mid
	for i in cnt:
		var j := (i + 1) % cnt
		bm.add_face(PackedInt32Array([lo[i], lo[j], mid[j], mid[i]]))
		if c > 0:
			bm.add_face(PackedInt32Array([mid[i], mid[j], top[j], top[i]]))
	bm.add_face(top.duplicate())
	var lr := lo.duplicate()
	lr.reverse()
	bm.add_face(lr)
	return _obj(name, bm, [a["mat"]], {"smooth": false})


## A tube along the path pts (a horn, a crest, a claw): round each point a superellipse - rad: a number or (a, b) per
## point, b along `hint`, a across it; tip: the last point closes to a point.
func sweep(name: String, pts: Array, rad: Array, mat = "horn", seg = 10, n = 2.0, hint = Vector3(1, 0, 0), tip = true, deg = 50.0,
		o := {}):
	var a: Dictionary = k._kw(["mat", "horn", "seg", 10, "n", 2.0, "hint", Vector3(1, 0, 0), "tip", true, "deg", 50.0],
		[mat, seg, n, hint, tip, deg], o)
	var sg: int = a["seg"]
	var P: Array = []
	for p in pts:
		P.append(k._v3(p))
	var last := P.size() - 1
	var bm = k.poly()
	var rows: Array = []
	for i in P.size():
		if a["tip"] and i == last:
			rows.append(PackedInt32Array([bm.add_vert(P[i])]))
			continue
		var fr: Basis = k.frame(P[mini(i + 1, last)] - P[maxi(i - 1, 0)], a["hint"])
		var r = rad[i]
		var ra: float = float(r) if _num(r) else float(r[0])
		var rb: float = float(r) if _num(r) else float(r[1])
		var row := PackedInt32Array()
		for q in k._se(ra, rb, float(a["n"]), sg):
			row.append(bm.add_vert(P[i] + fr * Vector3(q.x, 0.0, q.y)))
		rows.append(row)
	for kk in rows.size() - 1:
		var r0: PackedInt32Array = rows[kk]
		var r1: PackedInt32Array = rows[kk + 1]
		for i in sg:
			var j := (i + 1) % sg
			if r1.size() == 1:
				bm.add_face(PackedInt32Array([r0[i], r0[j], r1[0]]))
			else:
				bm.add_face(PackedInt32Array([r0[i], r0[j], r1[j], r1[i]]))
	var c0: PackedInt32Array = (rows[0] as PackedInt32Array).duplicate()
	c0.reverse()
	bm.add_face(c0)
	if (rows[rows.size() - 1] as PackedInt32Array).size() > 1:
		bm.add_face((rows[rows.size() - 1] as PackedInt32Array).duplicate())
	return _obj(name, bm, [a["mat"]], {"deg": a["deg"]})


## A turned part: the profile prof = [(radius, height[, k])...] spun round `axis` at `at` - k: the material (index into
## mats) of the band ending at that point. A radius of 0 closes it to a point; an open end gets a cap.
func lathe(name: String, at, axis, prof: Array, mats: Array, seg = 16, up = Vector3(0, 0, 1), oval = 1.0, o := {}):
	var a: Dictionary = k._kw(["seg", 16, "up", Vector3(0, 0, 1), "oval", 1.0], [seg, up, oval], o)
	var sg: int = a["seg"]
	var ov: float = a["oval"]
	var fr: Basis = k.frame(k._v3(axis).normalized(), a["up"])       # x across, y = the axis, z up
	var at3: Vector3 = k._v3(at)
	var bm = k.poly()
	var rows: Array = []
	for p in prof:
		var r: float = p[0]
		var h: float = p[1]
		var row := PackedInt32Array()
		if r <= 1e-6:
			row.append(bm.add_vert(at3 + fr * Vector3(0.0, h, 0.0)))
		else:
			for i in sg:
				var t := float(i) / sg * TAU
				row.append(bm.add_vert(at3 + fr * Vector3(cos(t) * r * ov, h, sin(t) * r)))
		rows.append(row)
	for kk in rows.size() - 1:
		var mi: int = int(prof[kk + 1][2]) if (prof[kk + 1] as Array).size() > 2 else 0
		var r0: PackedInt32Array = rows[kk]
		var r1: PackedInt32Array = rows[kk + 1]
		if r0.size() == 1 and r1.size() == 1:
			continue
		for i in sg:
			var j := (i + 1) % sg
			if r0.size() == 1:
				bm.add_face(PackedInt32Array([r0[0], r1[j], r1[i]]), mi)
			elif r1.size() == 1:
				bm.add_face(PackedInt32Array([r0[i], r0[j], r1[0]]), mi)
			else:
				bm.add_face(PackedInt32Array([r0[i], r0[j], r1[j], r1[i]]), mi)
	if (rows[0] as PackedInt32Array).size() > 1:
		var c0: PackedInt32Array = (rows[0] as PackedInt32Array).duplicate()
		c0.reverse()
		bm.add_face(c0)
	var lastr: PackedInt32Array = rows[rows.size() - 1]
	if lastr.size() > 1:
		var pl: Array = prof[prof.size() - 1]
		bm.add_face(lastr.duplicate(), int(pl[2]) if pl.size() > 2 else 0)
	return _obj(name, bm, mats, {"deg": 32.0})


## A skull, a snout, a jaw: lofted from back to front through the stations st = [(y, half-width, top z, bottom z[, n])...]
## (y: + back, - forward).
func hull(name: String, st: Array, mat = "armor", n = 2.8, seg = 20, cap = 0.5, o := {}):
	var a: Dictionary = k._kw(["mat", "armor", "n", 2.8, "seg", 20, "cap", 0.5], [mat, n, seg, cap], o)
	var y0: float = st[0][0]
	var y1: float = st[st.size() - 1][0]
	var secs: Array = []
	for s in st:
		secs.append([(y0 - float(s[0])) / (y0 - y1), s[1], (float(s[2]) - float(s[3])) * 0.5, s[4] if s.size() > 4 else a["n"], 0.0,
			(float(s[2]) + float(s[3])) * 0.5])
	return loft(name, Vector3(0, y0, 0), Vector3(0, y1, 0), secs, {"mat": a["mat"], "front": Vector3(0, 0, 1), "seg": a["seg"],
		"cap": a["cap"]})


## A hull's stations at y: (half-width, top z, bottom z), between the two nearest.
static func at_y(st: Array, y: float) -> Array:
	for i in st.size() - 1:
		var s0: Array = st[i]
		var s1: Array = st[i + 1]
		if s1[0] <= y and y <= s0[0]:
			var t: float = (s0[0] - y) / (s0[0] - s1[0])
			var out: Array = []
			for j in [1, 2, 3]:
				out.append(s0[j] + (s1[j] - s0[j]) * t)
			return out
	var s: Array = st[0] if y > st[0][0] else st[st.size() - 1]
	return [s[1], s[2], s[3]]


## Teeth along both sides of a jaw: down from a skull's lower edge at each y (or up from a jaw's upper edge).
func jaw_teeth(name: String, st: Array, ys: Array, size, mat = "tooth", inset = 0.92, up = false, drop = 0.006, o := {}):
	var a: Dictionary = k._kw(["mat", "tooth", "inset", 0.92, "up", false, "drop", 0.006], [mat, inset, up, drop], o)
	var roots: Array = []
	for sx in [1.0, -1.0]:
		for y in ys:
			var wtb := at_y(st, y)
			roots.append(Vector3(wtb[0] * a["inset"] * sx, y, (wtb[1] - a["drop"]) if a["up"] else (wtb[2] + a["drop"])))
	var sz = size
	if size is Array:
		sz = size + size
	return teeth(name, roots, sz, a["mat"], {"down": Vector3(0, 0, 1) if a["up"] else Vector3(0, 0, -1)})


## The parts made so far on a bone, about a point: scaled (a head made bigger on its neck), tipped forward (tilt,
## degrees: a head carried nose down; negative: nose up), lifted and moved back.
func grow(bone_name: String, s = 1.0, pivot = Vector3(0.0, 0.02, 1.70), lift = 0.0, skip = ["Neck"], tilt = 0.0, back = 0.0, o := {}) -> void:
	var a: Dictionary = k._kw(["s", 1.0, "pivot", Vector3(0.0, 0.02, 1.70), "lift", 0.0, "skip", ["Neck"], "tilt", 0.0, "back", 0.0],
		[s, pivot, lift, skip, tilt, back], o)
	var pv: Vector3 = k._v3(a["pivot"])
	var r := Basis(Vector3(1, 0, 0), deg_to_rad(float(a["tilt"])))
	var sc: float = a["s"]
	var add := Vector3(0, float(a["back"]), float(a["lift"]))
	for pr in k.PARTS:
		var ob = pr[0]
		if pr[1] != bone_name:
			continue
		var skipped := false
		for pre in a["skip"]:
			if ob.name.begins_with(pre):
				skipped = true
		if skipped:
			continue
		var vv: PackedVector3Array = ob.mesh.v
		for i in vv.size():
			vv[i] = pv + (r * (vv[i] - pv)) * sc + add
		ob.mesh.v = vv
		ob.touched()


## A row of teeth: a cone at each root point, `size` long (a number, or one per tooth) along `down`.
func teeth(name: String, roots: Array, size, mat = "tooth", down = Vector3(0, 0, -1), fat = 0.3, sides = 6, o := {}):
	var a: Dictionary = k._kw(["mat", "tooth", "down", Vector3(0, 0, -1), "fat", 0.3, "sides", 6], [mat, down, fat, sides], o)
	var d: Vector3 = k._v3(a["down"]).normalized()
	var t1: Vector3 = k.orthogonal(d).normalized()
	var t2 := d.cross(t1)
	var sd: int = a["sides"]
	var ft: float = a["fat"]
	var bm = k.poly()
	for i in roots.size():
		var s: float = float(size[i]) if size is Array else float(size)
		var p: Vector3 = k._v3(roots[i])
		var ring := PackedInt32Array()
		for kk in sd:
			ring.append(bm.add_vert(p - d * s * 0.25 + (t1 * cos(float(kk) / sd * TAU) + t2 * sin(float(kk) / sd * TAU)) * s * ft))
		var tipv: int = bm.add_vert(p + d * s)
		for kk in sd:
			bm.add_face(PackedInt32Array([ring[kk], ring[(kk + 1) % sd], tipv]))
		var rr := ring.duplicate()
		rr.reverse()
		bm.add_face(rr)
	return _obj(name, bm, [a["mat"]], {"deg": 75.0})


# ---------------------------------------------------------------- paint: lines and shapes proud of a surface

## A plane as a surface to paint on: (u, v) -> [point, normal]; u to the right of one looking at it, v up.
static func flat(at, normal, up = Vector3(0, 0, 1)) -> Callable:
	var n: Vector3 = Kit._v3(normal).normalized()
	var ex: Vector3 = Kit._v3(up).cross(n).normalized()
	var ev := n.cross(ex)
	var at3: Vector3 = Kit._v3(at)
	return func(u: float, v: float) -> Array: return [at3 + ex * u + ev * v, n]


## An open skin (a painted shape's top and walls): wound alike, its top facing `want`.
func _open(name: String, bm, mat, top: int, want: Vector3):
	bm.recalc_face_normals()
	if bm.face_normal(top).dot(want) < 0:
		bm.reverse_faces()
	return _obj(name, bm, [mat], {"deg": 40.0, "recalc": false})


## A painted line: along path [(u, v)...] on the surface, w wide (or a width per point), `lift` proud of it.
func stroke(name: String, path: Array, w, surf: Callable, mat = "red", lift = 0.005, walls = true, o := {}):
	var a: Dictionary = k._kw(["mat", "red", "lift", 0.005, "walls", true], [mat, lift, walls], o)
	var lf: float = a["lift"]
	var wl: bool = a["walls"]
	var kc := path.size()
	var bm = k.poly()
	var rows: Array = []
	for i in kc:
		var c := _v2(path[i])
		var pa := _v2(path[maxi(i - 1, 0)])
		var pb := _v2(path[mini(i + 1, kc - 1)])
		var d1 := (c - pa).normalized() if i > 0 else (pb - c).normalized()
		var d2 := (pb - c).normalized() if i < kc - 1 else d1
		var t := d1 + d2
		t = t.normalized() if t.length() > 1e-6 else d1
		var wi: float = (float(w[i]) if w is Array else float(w)) * 0.5 / maxf(0.5, t.dot(d1))
		var nx := -t.y
		var ny := t.x
		var L: Array = surf.call(c.x + nx * wi, c.y + ny * wi)
		var R: Array = surf.call(c.x - nx * wi, c.y - ny * wi)
		var row := PackedInt32Array([bm.add_vert(L[0] + L[1] * lf), bm.add_vert(R[0] + R[1] * lf)])
		if wl:
			var r2 := PackedInt32Array([bm.add_vert(L[0] - L[1] * 0.003)])
			r2.append_array(row)
			r2.append(bm.add_vert(R[0] - R[1] * 0.003))
			row = r2
		rows.append(row)
	var top := -1
	var m: int = (rows[0] as PackedInt32Array).size()
	for i in kc - 1:
		var q0: PackedInt32Array = rows[i]
		var q1: PackedInt32Array = rows[i + 1]
		for j in m - 1:
			var fi: int = bm.add_face(PackedInt32Array([q0[j], q0[j + 1], q1[j + 1], q1[j]]))
			if top < 0 and j == (1 if wl else 0):
				top = fi
	if wl:
		bm.add_face((rows[0] as PackedInt32Array).duplicate())
		var e: PackedInt32Array = (rows[kc - 1] as PackedInt32Array).duplicate()
		e.reverse()
		bm.add_face(e)
	var p0 := _v2(path[0])
	return _open(name, bm, a["mat"], top, surf.call(p0.x, p0.y)[1])


## A painted shape: the outline pts [(u, v)...] filled, `lift` proud of the surface.
func patch(name: String, pts: Array, surf: Callable, mat = "red", lift = 0.005, walls = true, o := {}):
	var a: Dictionary = k._kw(["mat", "red", "lift", 0.005, "walls", true], [mat, lift, walls], o)
	var lf: float = a["lift"]
	var wl: bool = a["walls"]
	var bm = k.poly()
	var vs := PackedInt32Array()
	for p in pts:
		vs.append(bm.add_vert(Vector3(float(p[0]), float(p[1]), 0.0)))
	bm.add_face(vs.duplicate())
	bm.triangulate()
	var top := 0
	var base := PackedInt32Array()
	for i in vs.size():
		var pn: Array = surf.call(float(pts[i][0]), float(pts[i][1]))
		bm.v[vs[i]] = pn[0] + pn[1] * lf
		if wl:
			base.append(bm.add_vert(pn[0] - pn[1] * 0.003))
	var kc := pts.size()
	if wl:
		for i in kc:
			bm.add_face(PackedInt32Array([vs[i], vs[(i + 1) % kc], base[(i + 1) % kc], base[i]]))
	return _open(name, bm, a["mat"], top, surf.call(float(pts[0][0]), float(pts[0][1]))[1])


static func spiral_path(r0: float, r1: float, turns: float, n = 16, hand = 1.0, a0 = 0.0, c = Vector2(0, 0), o := {}) -> Array:
	var a: Dictionary = Kit._kw(["n", 16, "hand", 1.0, "a0", 0.0, "c", Vector2(0, 0)], [n, hand, a0, c], o)
	var nn: int = a["n"]
	var cc := _v2(a["c"])
	var out: Array = []
	for i in nn + 1:
		var t := float(i) / nn
		var r := r0 + (r1 - r0) * t
		var ang: float = a["a0"] + t * turns * TAU
		out.append(Vector2(cc.x + a["hand"] * r * cos(ang), cc.y + r * sin(ang)))
	return out


static func circle(r: float, n = 10, c = Vector2(0, 0), sy = 1.0, o := {}) -> Array:
	var a: Dictionary = Kit._kw(["n", 10, "c", Vector2(0, 0), "sy", 1.0], [n, c, sy], o)
	var nn: int = a["n"]
	var cc := _v2(a["c"])
	var out: Array = []
	for i in nn:
		out.append(Vector2(cc.x + r * cos(float(i) / nn * TAU), cc.y + r * a["sy"] * sin(float(i) / nn * TAU)))
	return out


## An outline scaled, turned (degrees) and moved.
static func moved(pts: Array, c = Vector2(0, 0), s = 1.0, ang = 0.0, flip = 1.0, o := {}) -> Array:
	var a: Dictionary = Kit._kw(["c", Vector2(0, 0), "s", 1.0, "ang", 0.0, "flip", 1.0], [c, s, ang, flip], o)
	var ca := cos(deg_to_rad(float(a["ang"])))
	var sa := sin(deg_to_rad(float(a["ang"])))
	var cc := _v2(a["c"])
	var sc: float = a["s"]
	var fl: float = a["flip"]
	var out: Array = []
	for p in pts:
		var x: float = p[0]
		var y: float = p[1]
		out.append(Vector2(cc.x + fl * sc * (x * ca - y * sa), cc.y + sc * (x * sa + y * ca)))
	return out


# ---- the marks: each drawn within a radius r on a surface

func m_spiral(surf: Callable, r: float, mat = "red", hand = 1.0, turns = 1.8, w = 0.2, lift = 0.005, name = "Spiral", walls = true, o := {}) -> void:
	var a: Dictionary = k._kw(["mat", "red", "hand", 1.0, "turns", 1.8, "w", 0.2, "lift", 0.005, "name", "Spiral", "walls", true],
		[mat, hand, turns, w, lift, name, walls], o)
	var tn: float = a["turns"]
	stroke(a["name"], spiral_path(r * 0.1, r * 0.9, tn, {"n": int(tn * 9), "hand": a["hand"], "a0": PI}), a["w"] * r, surf, a["mat"],
		{"lift": a["lift"], "walls": a["walls"]})
	patch(a["name"] + "Eye", circle(r * 0.17, 8), surf, a["mat"], {"lift": a["lift"], "walls": a["walls"]})


## A meander's key: a squared spiral.
func m_key(surf: Callable, s: float, mat = "red", lift = 0.004, name = "Key", flip = 1.0, walls = false, o := {}) -> void:
	var a: Dictionary = k._kw(["mat", "red", "lift", 0.004, "name", "Key", "flip", 1.0, "walls", false], [mat, lift, name, flip, walls], o)
	var pts := [[-1, -1], [-1, 1], [1, 1], [1, -0.42], [-0.2, -0.42], [-0.2, 0.3], [0.35, 0.3]]
	var path: Array = []
	for p in pts:
		path.append(Vector2(p[0] * s * a["flip"], p[1] * s))
	stroke(a["name"], path, 0.34 * s, surf, a["mat"], {"lift": a["lift"], "walls": a["walls"]})


## The Minoan lily: a pointed petal between two that curl outward, on a stem with a curled foot.
func m_lily(surf: Callable, r: float, mat = "red", mat2 = "paint", lift = 0.005, name = "Lily", o := {}) -> void:
	var a: Dictionary = k._kw(["mat", "red", "mat2", "paint", "lift", 0.005, "name", "Lily"], [mat, mat2, lift, name], o)
	var nm: String = a["name"]
	var lf: float = a["lift"]
	patch(nm + "Petal", moved([[0, 0.95], [0.17, 0.5], [0.13, 0.05], [0, -0.12], [-0.13, 0.05], [-0.17, 0.5]], {"s": r}), surf, a["mat"],
		{"lift": lf})
	for fl in [1.0, -1.0]:
		var side := [[0.1, -0.12], [0.26, 0.16], [0.46, 0.42], [0.66, 0.44], [0.76, 0.24], [0.64, 0.1]]
		var ws: Array = []
		for x in [0.15, 0.19, 0.17, 0.14, 0.11, 0.07]:
			ws.append(x * r)
		stroke(nm + "Side", moved(side, {"s": r, "flip": fl}), ws, surf, a["mat2"], {"lift": lf})
		var foot := [[0.0, -0.5], [0.24, -0.56], [0.42, -0.46], [0.46, -0.3], [0.33, -0.24]]
		stroke(nm + "Foot", moved(foot, {"s": r, "flip": fl}), 0.09 * r, surf, a["mat"], {"lift": lf, "walls": false})
	stroke(nm + "Stem", [Vector2(0, -0.1 * r), Vector2(0, -0.8 * r)], 0.11 * r, surf, a["mat"], {"lift": lf})
	patch(nm + "Base", moved([[-0.3, -0.78], [0.3, -0.78], [0.2, -0.95], [-0.2, -0.95]], {"s": r}), surf, a["mat2"], {"lift": lf})


## A triskelion: three spirals round a point.
func m_trisk(surf: Callable, r: float, mat = "gold", lift = 0.006, name = "Trisk", o := {}) -> void:
	var a: Dictionary = k._kw(["mat", "gold", "lift", 0.006, "name", "Trisk"], [mat, lift, name], o)
	for kk in 3:
		var ang := deg_to_rad(90.0 + 120.0 * kk)
		var c := Vector2(cos(ang) * r * 0.5, sin(ang) * r * 0.5)
		var pts := spiral_path(r * 0.05, r * 0.42, 1.5, {"n": 13, "a0": ang + PI})
		var path: Array = []
		for p in pts:
			path.append(c + p)
		path.append(Vector2(0.0, 0.0))
		stroke(a["name"], path, 0.13 * r, surf, a["mat"], {"lift": a["lift"], "walls": false})


## A boss: a round plate, its face painted in rings - bands = [(how far out 0..1, k)...] from the middle (k: index into
## mats; the last, its edge).
func roundel(name: String, at, axis, r: float, bands: Array, mats: Array, h = 0.02, seg = 18, o := {}) -> Callable:
	var a: Dictionary = k._kw(["h", 0.02, "seg", 18], [h, seg], o)
	var hh: float = a["h"]
	var lastk = bands[bands.size() - 1][1]
	var prof: Array = [[0.0, hh, bands[0][1]]]
	for b in bands:
		prof.append([r * float(b[0]), hh, b[1]])
	prof += [[r * 1.04, hh - 0.006, lastk], [r * 1.04, -0.02, lastk]]
	lathe(name, at, axis, prof, mats, {"seg": a["seg"]})
	return flat(k._v3(at) + k._v3(axis).normalized() * hh, axis)


# ---------------------------------------------------------------- what a skin makes its own

func _pauldron_mark(at, axis, r: float, sx: float) -> void:
	m_spiral(roundel("PauldronDisc", at, axis, r, [[0.84, 0], [1.0, 1]], ["gold", "red2"]), r * 0.8, "red", {"hand": sx})


func _thigh_mark(at, axis, r: float, sx: float) -> void:
	m_spiral(roundel("ThighDisc", at, axis, r, [[0.86, 0], [1.0, 1]], ["armor2", "red"], {"h": 0.012, "seg": 14}), r * 0.8, "paint",
		{"hand": sx})


func _apron_mark(surf: Callable, r: float) -> void:
	m_lily(surf, r)


func _back_mark(surf: Callable, r: float) -> void:
	m_spiral(surf, r * 0.8, "red")


func _buckle_mark(surf: Callable, r: float) -> void:
	m_key(surf, r * 0.62, "red2", {"walls": true})


## A small labrys on each pec.
func _pec_mark(surf: Callable, r: float, sx: float) -> void:
	patch("PecMark", [[-r, 0.6 * r], [0, 0.12 * r], [r, 0.6 * r], [r, -0.6 * r], [0, -0.12 * r], [-r, -0.6 * r]], surf, "red",
		{"lift": 0.004, "walls": false})


## The marks (Callables): pauldron (at, axis, r, sx) - the pauldron's roundel; thigh (at, axis, r, sx) - the boss on the
## thigh's outside; apron / back (surf, r) - the aprons' motifs; buckle (surf, r); pec (surf, r, sx); frill: the frill's
## paint (the triceratops head): the band inside its edge, the thin line inside that, the edge itself, the petals at the
## top and their hearts, the spirals on the side lobes, the studs, the back's ribs.
func style0() -> Dictionary:
	return {
		"pauldron": _pauldron_mark, "thigh": _thigh_mark, "apron": _apron_mark, "back": _back_mark, "buckle": _buckle_mark,
		"pec": _pec_mark,
		"frill": {"band": "gold", "line": "red", "rim": "armor2", "petal": "red", "heart": null, "spiral": "red", "stud": "gold",
			"rib": "armor2"},
	}


func style(over := {}) -> void:
	STYLE.clear()
	STYLE.merge(style0(), true)
	STYLE.merge(over, true)


# ---------------------------------------------------------------- the legs

func legs(sx: float, sf: String) -> void:
	var hx := Kit.HIP_X * sx
	# ---- thigh: a dark core, a heavy plate over the front and the outside, a raised plate with a red slit, a painted boss
	k.bone("thigh" + sf)
	k.ball("Hip", Vector3(hx, 0, Kit.HIP_Z), 0.088, "joint", {"seg": 12})
	loft("ThighCore", Vector3(hx, 0.005, Kit.HIP_Z - 0.03), Vector3(hx, 0.0, KNEE_Z + 0.02), [[0, 0.082, 0.09], [1, 0.06, 0.066]],
		{"mat": "joint", "seg": 14})
	loft("ThighArmor", Vector3(hx + 0.02 * sx, -0.016, Kit.HIP_Z - 0.05), Vector3(hx + 0.008 * sx, -0.014, KNEE_Z + 0.085),
		[[0, 0.076, 0.088, 3], [0.3, 0.107, 0.117, 3.2], [0.7, 0.093, 0.101, 3.2], [1, 0.07, 0.078, 3]], {"cap": 0.7})
	var front := Vector3(hx + 0.024 * sx, -0.128, 0.8)
	var fn := Vector3(0.1 * sx, -1, -0.07)
	slab("ThighPlate", [[-0.05, 0.095], [0.05, 0.095], [0.062, 0.03], [0.036, -0.105], [-0.036, -0.105], [-0.062, 0.03]], front, fn,
		{"thick": 0.024, "mat": "armor2", "bevel": 0.007})
	slab("ThighRed", [[-0.03, 0.075], [0.03, 0.075], [0.036, 0.03], [0.0, -0.02], [-0.036, 0.03]], front, fn, {"thick": 0.024, "mat": "red",
		"bevel": 0.004, "off": [0, 0, 0.004]})
	slab("ThighSlit", [[-0.009, -0.035], [0.009, -0.035], [0.007, -0.09], [-0.007, -0.09]], front, fn, {"thick": 0.024, "mat": "glow",
		"bevel": 0.002, "off": [0, 0, 0.003]})
	STYLE["thigh"].call(Vector3(hx + 0.124 * sx, -0.012, 0.8), Vector3(sx, 0, 0), 0.062, sx)
	slab("ThighBack", [[-0.04, 0.09], [0.04, 0.09], [0.03, -0.09], [-0.03, -0.09]], Vector3(hx + 0.018 * sx, 0.092, 0.79), Vector3(0, 1, 0.07),
		{"thick": 0.022, "mat": "red", "bevel": 0.005})
	k.tube("ThighBand", Vector3(hx, -0.004, KNEE_Z + 0.105), Vector3(hx, -0.004, KNEE_Z + 0.07), 0.07, 0.064, {"mat": "grey", "seg": 14})
	# ---- shin: a big knee cap, a heavy greave, an arched panel on its outside, a plate down its front, a light down the calf
	k.bone("shin" + sf)
	k.ball("Knee", Vector3(hx, 0.0, KNEE_Z), 0.066, "joint", {"seg": 12})
	k.tube("KneeBolt", Vector3(hx - 0.078, 0, KNEE_Z), Vector3(hx + 0.078, 0, KNEE_Z), 0.03, {"mat": "red2", "seg": 10})
	k.box("KneeCap", Vector3(0.108, 0.058, 0.135), Vector3(hx, -0.072, KNEE_Z + 0.006), {"taper": [[0.78, 1.0], [0.7, 0.8]], "r": k.rot(8),
		"mat": "armor"})
	loft("ShinCore", Vector3(hx, 0.01, KNEE_Z - 0.03), Vector3(hx, 0.02, AZ + 0.02), [[0, 0.058, 0.064], [1, 0.046, 0.052]],
		{"mat": "joint", "seg": 14})
	loft("Greave", Vector3(hx, -0.008, KNEE_Z - 0.075), Vector3(hx, 0.0, AZ + 0.045),
		[[0, 0.064, 0.07, 3], [0.28, 0.093, 0.107, 3.2, 0, -0.012], [0.7, 0.079, 0.087, 3.2], [1, 0.082, 0.092, 3.4]], {"cap": 0.6})
	var out := Vector3(hx + 0.09 * sx, -0.004, 0.345)
	slab("ShinPlate", [[-0.054, 0.115], [0.048, 0.115], [0.062, 0.03], [0.042, -0.12], [-0.042, -0.12], [-0.062, 0.03]], out, Vector3(sx, 0, 0),
		Vector3(0, -1, 0), {"thick": 0.03, "bevel": 0.008})
	var sf_ := flat(Vector3(out.x + 0.015 * sx, out.y, out.z), Vector3(sx, 0, 0))
	var arch := [[-0.038, -0.1], [-0.038, 0.03], [-0.026, 0.07], [0, 0.09], [0.026, 0.07], [0.038, 0.03], [0.038, -0.1],
		[0.021, -0.1], [0.021, 0.03], [0.013, 0.054], [0, 0.064], [-0.013, 0.054], [-0.021, 0.03], [-0.021, -0.1]]
	patch("ShinArch", arch, sf_, "red", {"lift": 0.004})
	patch("ShinArchIn", [[-0.017, -0.1], [-0.017, 0.028], [-0.01, 0.048], [0, 0.056], [0.01, 0.048], [0.017, 0.028], [0.017, -0.1]], sf_,
		"paint", {"lift": 0.003, "walls": false})
	patch("ShinGlow", [[-0.007, -0.092], [0.007, -0.092], [0.007, 0.022], [0, 0.034], [-0.007, 0.022]], sf_, "glow", {"lift": 0.006})
	var sp_ := Vector3(hx, -0.1, 0.36)
	slab("ShinFront", [[-0.03, 0.095], [0.03, 0.095], [0.04, 0.02], [0.026, -0.115], [-0.026, -0.115], [-0.04, 0.02]], sp_, Vector3(0, -1, 0.07),
		{"thick": 0.022, "mat": "armor2", "bevel": 0.006})
	slab("ShinRed", [[-0.016, -0.03], [0.016, -0.03], [0.014, -0.09], [-0.014, -0.09]], sp_, Vector3(0, -1, 0.07), {"thick": 0.022, "mat": "red",
		"bevel": 0.003, "off": [0, 0, 0.004]})
	slab("CalfDark", [[-0.032, 0.095], [0.032, 0.095], [0.026, -0.095], [-0.026, -0.095]], Vector3(hx, 0.093, 0.31), Vector3(0, 1, -0.23),
		{"thick": 0.014, "mat": "joint", "bevel": 0.004})
	slab("CalfGlow", [[-0.011, 0.076], [0.011, 0.076], [0.009, -0.076], [-0.009, -0.076]], Vector3(hx, 0.093, 0.31), Vector3(0, 1, -0.23),
		{"thick": 0.014, "mat": "glow", "bevel": 0.002, "off": [0, 0, 0.004]})
	# the ankle: a gold ring, a flared cuff of plates
	k.tube("AnkleRing", Vector3(hx, 0.0, AZ + 0.128), Vector3(hx, 0.0, AZ + 0.1), 0.084, 0.086, {"mat": "gold", "seg": 14})
	loft("AnkleCuff", Vector3(hx, 0.0, AZ + 0.11), Vector3(hx, 0.004, AZ + 0.02), [[0, 0.08, 0.09, 3.4], [1, 0.102, 0.116, 3.4]], {"seg": 16})
	slab("AnkleGuard", [[-0.05, 0.045], [0.05, 0.045], [0.062, -0.01], [0.04, -0.05], [-0.04, -0.05], [-0.062, -0.01]],
		Vector3(hx, -0.112, AZ + 0.06), Vector3(0, -1, 0.42), {"thick": 0.024, "bevel": 0.007})
	for s in [1.0, -1.0]:
		slab("AnkleSide", [[-0.05, 0.04], [0.05, 0.04], [0.058, -0.012], [0.036, -0.045], [-0.036, -0.045], [-0.058, -0.012]],
			Vector3(hx + 0.1 * s, 0.006, AZ + 0.058), Vector3(s, 0, 0.42), Vector3(0, -1, 0), {"thick": 0.022, "bevel": 0.007})
	# ---- the foot: a dinosaur's, armoured - a heavy instep, three broad toes with capped claws, a spur back
	k.bone("foot" + sf)
	k.ball("Ankle", Vector3(hx, 0.0, AZ), 0.054, "joint", {"seg": 10})
	k.box("Sole", Vector3(0.15, 0.26, 0.034), Vector3(hx, -0.04, 0.017), {"mat": "joint", "taper": [0.94, 0.97], "bevel": 0.008})
	k.box("Heel", Vector3(0.13, 0.11, 0.094), Vector3(hx, 0.05, 0.075), {"taper": [0.85, 0.8]})
	k.box("Instep", Vector3(0.15, 0.17, 0.096), Vector3(hx, -0.058, 0.078), {"taper": [0.8, 0.74], "shear": [0, 0.036]})
	slab("FootRed", [[-0.034, 0.036], [0.034, 0.036], [0.026, -0.044], [-0.026, -0.044]], Vector3(hx, -0.064, 0.129), Vector3(0, -0.26, 1),
		{"thick": 0.012, "mat": "red", "bevel": 0.003, "vhint": Vector3(0, 1, 0)})
	slab("HeelLight", [[-0.026, 0.014], [0.026, 0.014], [0.026, -0.014], [-0.026, -0.014]], Vector3(hx, 0.102, 0.07), Vector3(0, 1, 0.18),
		{"thick": 0.012, "mat": "glow", "bevel": 0.002})
	for tv in [[-0.05, 0.075, -0.014], [0.0, 0.092, 0.0], [0.05, 0.075, 0.014]]:
		var x: float = hx + tv[0]
		var ln: float = tv[1]
		var spl: float = tv[2]
		var y1 := -0.13 - ln
		loft("Toe", Vector3(x, -0.12, 0.05), Vector3(x + spl, y1, 0.04), [[0, 0.024, 0.033, 3.4], [0.6, 0.024, 0.031, 3.4], [1, 0.022, 0.027, 3.2]],
			{"mat": "armor", "front": Vector3(0, 0, 1), "seg": 10, "cap": 0.4})
		sweep("Claw", [Vector3(x + spl, y1 + 0.008, 0.04), Vector3(x + spl * 1.2, y1 - 0.03, 0.034), Vector3(x + spl * 1.35, y1 - 0.055, 0.01)],
			[[0.028, 0.023], [0.021, 0.019], 0], {"mat": "claw", "seg": 8})
	sweep("Spur", [Vector3(hx, 0.08, 0.055), Vector3(hx, 0.125, 0.04), Vector3(hx, 0.15, 0.006)], [0.02, 0.014, 0], {"mat": "claw", "seg": 8})


# ---------------------------------------------------------------- the body

## The belt's surface at side position x (front or back): [the point, its outward normal].
static func _belt_at(x: float, back = false, a = 0.166, b = 0.121, n = 3.2, cy = 0.004) -> Array:
	var y: float = b * pow(1.0 - pow(absf(x / a), n), 1.0 / n)
	var nx: float = pow(absf(x / a), n - 1) / a * (1.0 if x >= 0 else -1.0)
	var ny: float = pow(absf(y / b), n - 1) / b
	var s := 1.0 if back else -1.0
	return [Vector3(x, cy + s * y, 0.0), Vector3(nx, s * ny, 0.0).normalized()]


## The meander belt: a band of plate between two thin lines, a key of the meander every few fingers, the buckle.
func belt(cz = 1.08) -> void:
	loft("Belt", Vector3(0, 0.004, cz - 0.042), Vector3(0, 0.004, cz + 0.062), [[0, 0.168, 0.123, 3.2], [0.8, 0.165, 0.12, 3.2],
		[1, 0.132, 0.098, 3.2]], {"mat": "armor"})
	for z in [cz - 0.042, cz + 0.025]:
		loft("BeltRim", Vector3(0, 0.004, z), Vector3(0, 0.004, z + 0.012), [[0, 0.173, 0.128, 3.2], [1, 0.173, 0.128, 3.2]], {"mat": "line"})
	for back in [false, true]:
		var xs := [-0.118, -0.072, 0.072, 0.118] if not back else [-0.118, -0.072, -0.026, 0.026, 0.072, 0.118]
		for x in xs:
			var pn := _belt_at(x, back)
			var p: Vector3 = pn[0]
			m_key(flat(Vector3(p.x, p.y, cz), pn[1]), 0.017, "line", {"flip": 1.0 if (x > 0) != back else -1.0, "name": "BeltKey"})
	for sx in [1.0, -1.0]:
		m_key(flat(Vector3(0.166 * sx, 0.004, cz), Vector3(sx, 0, 0)), 0.017, "line", {"name": "BeltKey"})
	k.box("Buckle", Vector3(0.09, 0.034, 0.09), Vector3(0, -0.126, cz), {"mat": "gold", "bevel": 0.01, "outline": 0})
	STYLE["buckle"].call(flat(Vector3(0, -0.143, cz), Vector3(0, -1, 0)), 0.036)


const APRON_TOP := 1.035            # (pelvis only above TOP, the thighs' only below LOW: the back panel)
const APRON_LOW := 0.93
const APRON_FRONT := [1.09, 0.99]   # (the front panel's: its top already half on the thighs)
const APRON_CUTS := [[0.93, 0.96, 0.99, 1.02], [0.0]]   # (z: where it bends - between LOW and TOP; x: its split)
const APRON_GAP := 0.0012           # (the apron split down the middle: each half on its own thigh)


## The short apron, front and back: a bordered panel, the skin's motif on it, a band of meander at its hem. It hangs from
## the belt and moves with the legs: split down the middle, each half's lower part carried by its thigh.
func apron() -> void:
	var first: int = k.PARTS.size()
	for spec in [[-1.0, -0.163, 0.2, 0.3, "apron"], [1.0, 0.142, 0.18, 0.26, "back"]]:
		var ny: float = spec[0]
		var y: float = spec[1]
		var w: float = spec[2]
		var h: float = spec[3]
		var key: String = spec[4]
		var nrm := Vector3(0, ny, 0.24)                  # (flared: its hem stands off the thighs)
		var at := Vector3(0, y, 1.045 - h * 0.5)
		var ux := Vector3(-ny, 0, 0)
		slab("ApronEdge", [[-w / 2, h / 2], [w / 2, h / 2], [w / 2 + 0.006, -h / 2], [-w / 2 - 0.006, -h / 2]], at, nrm, ux, {"thick": 0.016,
			"mat": "red2", "bevel": 0.004})
		var wi := w / 2 - 0.014
		var hi := h / 2 - 0.012
		slab("ApronField", [[-wi, hi], [wi, hi], [wi + 0.005, -hi + 0.04], [-wi - 0.005, -hi + 0.04]], at, nrm, ux, {"thick": 0.016,
			"mat": "cloth", "bevel": 0.003, "off": [0, 0, 0.006]})
		slab("ApronLine", [[-wi, hi - 0.012], [wi, hi - 0.012], [wi, hi - 0.024], [-wi, hi - 0.024]], at, nrm, ux, {"thick": 0.016,
			"mat": "paint", "bevel": 0.0, "off": [0, 0, 0.009]})
		slab("ApronBand", [[-w / 2 - 0.008, -hi + 0.042], [w / 2 + 0.008, -hi + 0.042], [w / 2 + 0.01, -h / 2 - 0.006],
			[-w / 2 - 0.01, -h / 2 - 0.006]], at, nrm, ux, {"thick": 0.026, "mat": "gold", "bevel": 0.004, "off": [0, 0, 0.004]})
		var n := nrm.normalized()
		var face := flat(at + n * 0.0145, nrm)
		var cv := 0.035 - 0.012
		STYLE[key].call(func(u: float, v: float) -> Array: return face.call(u, v + cv), minf(w, h) * 0.36)
		var band := flat(at + n * 0.017, nrm)
		for kk in 4:
			var c0: float = (kk - 1.5) * (w / 4.2)
			var c1: float = -h / 2 + 0.027
			m_key(func(u: float, v: float) -> Array: return band.call(u + c0, v + c1), 0.013, "red", {"name": "ApronKey",
				"flip": 1.0 if kk % 2 else -1.0})
	APRON = []
	for i in range(first, k.PARTS.size()):
		APRON.append(k.PARTS[i][0])


static func _smooth(e0: float, e1: float, x: float) -> float:
	var t := maxf(0.0, minf(1.0, (x - e0) / (e1 - e0)))
	return t * t * (3 - 2 * t)


## (pelvis, thigh.L, thigh.R) for a point of the apron at rest.
static func apron_weights(p: Vector3) -> Array:
	var t: float
	if p.y < 0.0:
		t = _smooth(APRON_FRONT[0], APRON_FRONT[1], p.z)
	else:
		t = _smooth(APRON_TOP, APRON_LOW, p.z)
	var s := 1.0 if p.x > 0.0 else 0.0
	return [1.0 - t, t * s, t * (1.0 - s)]


static func _key(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x * 10000.0), roundi(p.y * 10000.0), roundi(p.z * 10000.0))


## The apron's parts cut across into rows and columns (so they bend where the weights change); each vertex's weights,
## by its place at rest. (The parts are in the armature's space: their matrix is the identity.)
func _fold_apron() -> Dictionary:
	var w := {}
	for ob in APRON:
		var bm = ob.mesh
		for c in APRON_CUTS[0]:
			bm.bisect_plane(Vector3(0, 0, c), Vector3(0, 0, 1), 1e-5)
		for c in APRON_CUTS[1]:
			bm.bisect_plane(Vector3(c, 0, 0), Vector3(1, 0, 0), 1e-5)
		# split down the middle: the cut's vertices doubled, each copy a hair toward its own half
		var mid := {}
		for p in bm.f:
			var q: PackedInt32Array = p
			for j in q.size():
				var a0 := q[j]
				var b0 := q[(j + 1) % q.size()]
				if absf(bm.v[a0].x) < 1e-5 and absf(bm.v[b0].x) < 1e-5:
					mid[bm.ek(a0, b0)] = true
		if not mid.is_empty():
			bm.split_edges(mid.keys())
		var link := {}
		for fi in bm.f.size():
			for vi in bm.f[fi]:
				if not link.has(vi):
					link[vi] = []
				link[vi].append(fi)
		for vi in bm.v.size():
			var p: Vector3 = bm.v[vi]
			if absf(p.x) < 1e-5 and link.has(vi):
				var side := 0.0
				for fi in link[vi]:
					side += bm.face_center(fi).x
				bm.v[vi] = p + Vector3(APRON_GAP if side > 0 else -APRON_GAP, 0, 0)
		ob.touched()
		for p in bm.v:
			w[_key(p)] = apron_weights(p)
	return w


## The merged torso's apron vertices: weighted between the pelvis and the thighs.
func _hang_apron(made: Array, w: Dictionary) -> void:
	var names := ["pelvis", "thigh.L", "thigh.R"]
	for part in made:
		if part.name != "Torso":
			continue
		var me = part.mesh
		for g in names:
			if not me.groups.has(g):
				me.set_group(g, 0.0)
		var arrs: Array = []
		for g in names:
			arrs.append(me.groups[g])
		var hit := 0
		for i in me.v.size():
			var ws = w.get(_key(me.v[i]))
			if ws == null:
				continue
			hit += 1
			for gi in 3:
				var arr: PackedFloat32Array = arrs[gi]
				arr[i] = ws[gi] if ws[gi] > 1e-4 else 0.0
				arrs[gi] = arr
		for gi in 3:
			me.groups[names[gi]] = arrs[gi]


func body() -> void:
	# ---- pelvis: the hips, the belt, plates over the hip joints, the apron
	k.bone("pelvis")
	loft("Hips", Vector3(0, 0.005, 0.885), Vector3(0, 0.005, 1.085), [[0, 0.10, 0.088, 3], [0.5, 0.165, 0.112, 3], [1, 0.132, 0.096, 3]],
		{"mat": "joint"})
	k.box("Cod", Vector3(0.11, 0.07, 0.17), Vector3(0, -0.088, 0.965), {"taper": [[0.4, 0.8], [1.0, 1.0]], "r": k.rot(-10), "mat": "armor2",
		"outline": 0})
	k.box("Rear", Vector3(0.2, 0.06, 0.13), Vector3(0, 0.095, 0.975), {"taper": [[0.6, 0.8], [1.0, 1.0]], "r": k.rot(10), "outline": 0})
	belt()
	for sx in [1.0, -1.0]:
		var at := Vector3(0.196 * sx, 0.0, 0.975)
		slab("HipPlate", [[-0.085, 0.07], [0.085, 0.07], [0.07, -0.05], [0.0, -0.088], [-0.07, -0.05]], at, Vector3(sx, 0, 0.14),
			Vector3(0, -1, 0), {"thick": 0.03, "bevel": 0.008})
		slab("HipRed", [[-0.055, 0.045], [0.055, 0.045], [0.044, -0.03], [0.0, -0.055], [-0.044, -0.03]], at, Vector3(sx, 0, 0.14),
			Vector3(0, -1, 0), {"thick": 0.03, "mat": "red", "bevel": 0.004, "off": [0, 0, 0.005]})
	apron()
	# ---- spine: the dark waist, the glowing core between ab plates, lit seams
	k.bone("spine")
	loft("Waist", Vector3(0, 0.0, 1.07), Vector3(0, 0.0, 1.30), [[0, 0.114, 0.09, 3], [0.5, 0.1, 0.082, 3], [1, 0.136, 0.104, 3]],
		{"mat": "joint"})
	var core := Vector3(0, -0.09, 1.2)
	var cn := Vector3(0, -1, 0.06)
	slab("CoreFrame", [[-0.064, 0.105], [0.064, 0.105], [0.042, -0.03], [0.03, -0.118], [-0.03, -0.118], [-0.042, -0.03]], core, cn,
		{"thick": 0.03, "mat": "joint", "bevel": 0.006})
	slab("Core", [[-0.046, 0.09], [0.046, 0.09], [0.027, -0.03], [0.018, -0.102], [-0.018, -0.102], [-0.027, -0.03]], core, cn, {"thick": 0.03,
		"mat": "glow", "bevel": 0.004, "off": [0, 0, 0.005]})
	slab("CoreHot", [[-0.022, 0.07], [0.022, 0.07], [0.011, -0.02], [0.006, -0.075], [-0.006, -0.075], [-0.011, -0.02]], core, cn, {"thick": 0.03,
		"mat": "glow_y", "bevel": 0.003, "off": [0, 0, 0.009]})
	for sx in [1.0, -1.0]:
		slab("Ab", [[-0.034, 0.04], [0.04, 0.052], [0.046, -0.03], [-0.03, -0.045]], Vector3(0.094 * sx, -0.07, 1.238), Vector3(0.6 * sx, -1, 0),
			Vector3(sx, 0, 0), {"thick": 0.03, "mat": "armor2"})
		slab("Ab", [[-0.03, 0.036], [0.036, 0.042], [0.04, -0.03], [-0.024, -0.04]], Vector3(0.082 * sx, -0.066, 1.146), Vector3(0.6 * sx, -1, 0),
			Vector3(sx, 0, 0), {"thick": 0.03, "mat": "armor2"})
		slab("CoreSeam", [[0.0, 0.1], [0.005, 0.1], [-0.021, -0.1], [-0.026, -0.1]], Vector3(0.062 * sx, -0.086, 1.195), Vector3(0.35 * sx, -1, 0),
			Vector3(sx, 0, 0), {"thick": 0.014, "mat": "glow", "bevel": 0.0})
		k.box("Flank", Vector3(0.035, 0.11, 0.12), Vector3(0.106 * sx, 0.0, 1.19), {"mat": "grey", "taper": [0.9, 0.8], "r": k.rot(0, -6 * sx),
			"outline": 0})
	slab("BackCoreFrame", [[-0.04, 0.085], [0.04, 0.085], [0.03, -0.085], [-0.03, -0.085]], Vector3(0, 0.084, 1.19), Vector3(0, 1, 0),
		{"thick": 0.02, "mat": "joint", "bevel": 0.004})
	slab("BackCore", [[-0.018, 0.07], [0.018, 0.07], [0.012, -0.07], [-0.012, -0.07]], Vector3(0, 0.084, 1.19), Vector3(0, 1, 0),
		{"thick": 0.02, "mat": "glow", "bevel": 0.003, "off": [0, 0, 0.004]})
	# ---- chest: a dark frame carrying layered plates
	k.bone("chest")
	loft("ChestFrame", Vector3(0, 0.0, 1.27), Vector3(0, 0.0, 1.59),
		[[0, 0.14, 0.106, 3.2], [0.35, 0.202, 0.136, 3.2, 0, 0.004], [0.75, 0.222, 0.136, 3.2], [1, 0.155, 0.1, 3]], {"mat": "joint", "cap": 0.5})
	loft("Gorget", Vector3(0, 0.012, 1.56), Vector3(0, 0.012, 1.635), [[0, 0.105, 0.105, 3], [1, 0.08, 0.085, 3]], {"mat": "joint", "seg": 16})
	k.box("Sternum", Vector3(0.034, 0.02, 0.2), Vector3(0, -0.136, 1.46), {"mat": "joint", "bevel": 0.004, "outline": 0})
	slab("SternumGlow", [[-0.006, 0.045], [0.006, 0.045], [0.006, -0.045], [-0.006, -0.045]], Vector3(0, -0.146, 1.41), Vector3(0, -1, 0.1),
		{"thick": 0.01, "mat": "glow", "bevel": 0.0})
	var bar := Vector3(0, -0.108, 1.558)
	slab("ChestBar", [[-0.075, 0.032], [0.075, 0.032], [0.052, -0.034], [-0.052, -0.034]], bar, Vector3(0, -1, 0.5), {"thick": 0.034,
		"bevel": 0.008})
	slab("ChestBarRed", [[-0.03, 0.014], [0.03, 0.014], [0.018, -0.018], [-0.018, -0.018]], bar, Vector3(0, -1, 0.5), {"thick": 0.034,
		"mat": "red", "bevel": 0.003, "off": [0, 0, 0.004]})
	for sx in [1.0, -1.0]:
		var pn := Vector3(0.24 * sx, -1, 0.14)
		var pec := Vector3(0.107 * sx, -0.13, 1.468)
		var ux := Vector3(sx, 0, 0)
		slab("Pec", [[-0.088, 0.07], [0.056, 0.082], [0.11, 0.036], [0.1, -0.052], [0.012, -0.1], [-0.088, -0.062]], pec, pn, ux,
			{"thick": 0.05, "bevel": 0.012})
		slab("PecUnder", [[-0.09, 0.062], [0.064, 0.074], [0.122, 0.03], [0.11, -0.068], [0.012, -0.116], [-0.09, -0.076]], pec, pn, ux,
			{"thick": 0.05, "mat": "armor2", "bevel": 0.008, "off": [0, 0, -0.014]})
		slab("PecTrim", [[-0.08, 0.062], [0.052, 0.073], [0.07, 0.052], [-0.08, 0.038]], pec, pn, ux, {"thick": 0.05, "mat": "red",
			"bevel": 0.003, "off": [0, 0, 0.004]})
		STYLE["pec"].call(flat(pec + pn.normalized() * 0.025 + Vector3(0.012 * sx, 0, -0.012), pn), 0.026, sx)
		slab("PecSeam", [[-0.085, 0.0], [0.014, -0.036], [0.014, -0.046], [-0.085, -0.01]], pec, pn, ux, {"thick": 0.03, "mat": "glow",
			"bevel": 0.0, "off": [0, -0.066, 0.0]})
		slab("Rib", [[-0.058, 0.03], [0.062, 0.045], [0.07, -0.012], [-0.03, -0.042]], Vector3(0.122 * sx, -0.112, 1.332),
			Vector3(0.34 * sx, -1, -0.12), ux, {"thick": 0.036, "mat": "armor2", "bevel": 0.008})
		slab("RibLine", [[-0.046, 0.012], [0.058, 0.025], [0.06, 0.011], [-0.042, -0.002]], Vector3(0.122 * sx, -0.112, 1.332),
			Vector3(0.34 * sx, -1, -0.12), ux, {"thick": 0.036, "mat": "paint", "bevel": 0.0, "off": [0, 0, 0.003]})
		k.box("SidePlate", Vector3(0.04, 0.16, 0.16), Vector3(0.214 * sx, 0.0, 1.42), {"taper": [[0.8, 0.8], [1.0, 1.0]], "bevel": 0.014,
			"outline": 0})
		# over the collar bones, sloping from the neck to the shoulders
		var cl := Vector3(0.118 * sx, -0.012, 1.596)
		var cnr := Vector3(0.3 * sx, -0.3, 1)
		slab("Clavicle", [[-0.062, 0.075], [0.08, 0.06], [0.09, -0.06], [-0.062, -0.085]], cl, cnr, ux, {"thick": 0.032, "bevel": 0.008,
			"vhint": Vector3(0, 1, 0)})
		slab("ClavicleRed", [[-0.03, 0.04], [0.055, 0.03], [0.062, -0.035], [-0.03, -0.05]], cl, cnr, ux, {"thick": 0.032, "mat": "red",
			"bevel": 0.003, "off": [0, 0, 0.004], "vhint": Vector3(0, 1, 0)})
		# the shoulder blades
		var bl := Vector3(0.118 * sx, 0.122, 1.462)
		var bn := Vector3(0.22 * sx, 1, 0.1)
		slab("Blade", [[-0.082, 0.09], [0.07, 0.1], [0.086, -0.03], [0.0, -0.1], [-0.082, -0.07]], bl, bn, ux, {"thick": 0.046,
			"bevel": 0.012})
		slab("Lat", [[-0.06, 0.05], [0.07, 0.07], [0.075, -0.02], [-0.03, -0.07]], Vector3(0.105 * sx, 0.108, 1.33), Vector3(0.3 * sx, 1, -0.1),
			ux, {"thick": 0.034, "mat": "armor2", "bevel": 0.008})
		slab("BladeRed", [[-0.07, 0.078], [0.06, 0.087], [0.066, 0.058], [-0.07, 0.05]], bl, bn, ux, {"thick": 0.046, "mat": "red",
			"bevel": 0.003, "off": [0, 0, 0.004]})
		slab("BladePaint", [[-0.07, 0.03], [0.07, 0.036], [0.072, 0.012], [-0.07, 0.006]], bl, bn, ux, {"thick": 0.046, "mat": "paint",
			"bevel": 0.003, "off": [0, 0, 0.004]})
	# the spine's housing down the back, its lit vents
	k.box("BackSpine", Vector3(0.09, 0.056, 0.3), Vector3(0, 0.134, 1.44), {"mat": "armor", "bevel": 0.012, "outline": 0})
	k.box("BackHump", Vector3(0.13, 0.08, 0.07), Vector3(0, 0.105, 1.588), {"mat": "armor", "taper": [0.75, 0.8], "bevel": 0.012, "outline": 0})
	for kk in 3:
		slab("BackVent", [[-0.026, 0.014], [0.026, 0.014], [0.02, -0.014], [-0.02, -0.014]], Vector3(0, 0.162, 1.53 - kk * 0.07),
			Vector3(0, 1, 0), {"thick": 0.012, "mat": "glow" if kk else "joint", "bevel": 0.002})


# ---------------------------------------------------------------- the arms

func arms(sx: float, sf: String) -> void:
	var S := Kit.SHOULDER
	var x := S.x * sx
	var ez := S.z - Kit.UPPER
	var wz := ez - Kit.FORE
	# ---- the pauldron: big and round, a band round its root, the skin's roundel on its end
	k.bone("pauldron" + sf)
	loft("Pauldron", Vector3(x + 0.022 * sx, 0, S.z + 0.014), Vector3(x + 0.13 * sx, 0, S.z + 0.004),
		[[0, 0.088, 0.075, 2.6], [0.25, 0.116, 0.102, 2.6], [0.7, 0.124, 0.112, 2.6], [1, 0.106, 0.096, 2.6]],
		{"front": Vector3(0, 0, 1), "cap": 0.3})
	loft("PauldronBand", Vector3(x + 0.03 * sx, 0, S.z + 0.013), Vector3(x + 0.048 * sx, 0, S.z + 0.012),
		[[0, 0.11, 0.097, 2.6], [1, 0.12, 0.106, 2.6]], {"mat": "line", "front": Vector3(0, 0, 1)})
	STYLE["pauldron"].call(Vector3(x + 0.136 * sx, 0, S.z + 0.004), Vector3(sx, 0, 0), 0.09, sx)
	# ---- upper arm
	k.bone("upper" + sf)
	k.ball("Shoulder", Vector3(x, 0, S.z), 0.07, "joint", {"seg": 12})
	loft("UpperCore", Vector3(x, 0, S.z - 0.03), Vector3(x, 0, ez + 0.02), [[0, 0.052, 0.056], [1, 0.044, 0.048]], {"mat": "joint", "seg": 14})
	loft("UpperArmor", Vector3(x + 0.016 * sx, 0, S.z - 0.115), Vector3(x + 0.008 * sx, 0, ez + 0.066),
		[[0, 0.056, 0.062, 3], [0.45, 0.071, 0.077, 3.2], [1, 0.052, 0.056, 3]], {"cap": 0.5, "seg": 16})
	var up := Vector3(x + 0.079 * sx, 0, S.z - 0.19)
	slab("UpperPlate", [[-0.036, 0.062], [0.036, 0.062], [0.044, 0.01], [0.026, -0.066], [-0.026, -0.066], [-0.044, 0.01]], up,
		Vector3(sx, 0, 0), Vector3(0, -1, 0), {"thick": 0.022, "mat": "armor2", "bevel": 0.006})
	slab("UpperRed", [[-0.02, 0.046], [0.02, 0.046], [0.024, 0.01], [0.0, -0.03], [-0.024, 0.01]], up, Vector3(sx, 0, 0), Vector3(0, -1, 0),
		{"thick": 0.022, "mat": "red", "bevel": 0.003, "off": [0, 0, 0.004]})
	# ---- forearm: a heavy gauntlet, a shield plate on its outside with a lit arch
	k.bone("fore" + sf)
	k.ball("Elbow", Vector3(x, 0.0, ez), 0.056, "joint", {"seg": 12})
	k.tube("ElbowBolt", Vector3(x - 0.06, 0, ez), Vector3(x + 0.06, 0, ez), 0.025, {"mat": "red2", "seg": 10})
	lathe("ElbowCap", Vector3(x, 0.04, ez), Vector3(0, 1, 0), [[0, 0.032], [0.032, 0.028], [0.048, 0.008], [0.048, -0.01]], ["armor"],
		{"seg": 10})
	loft("ForeCore", Vector3(x, 0, ez - 0.02), Vector3(x, 0, wz), [[0, 0.046, 0.05], [1, 0.038, 0.042]], {"mat": "joint", "seg": 14})
	loft("Gauntlet", Vector3(x + 0.018 * sx, -0.004, ez - 0.05), Vector3(x + 0.018 * sx, -0.004, wz + 0.018),
		[[0, 0.052, 0.058, 3], [0.25, 0.079, 0.087, 3.2], [0.8, 0.072, 0.078, 3.2], [1, 0.056, 0.06, 3]], {"cap": 0.5})
	var sh := Vector3(x + 0.088 * sx, -0.004, ez - 0.148)
	slab("GauntletShield", [[-0.054, 0.112], [0.054, 0.112], [0.07, 0.03], [0.05, -0.106], [-0.05, -0.106], [-0.07, 0.03]], sh,
		Vector3(sx, 0, 0), Vector3(0, -1, 0), {"thick": 0.034, "bevel": 0.009})
	var fs := flat(Vector3(sh.x + 0.017 * sx, sh.y, sh.z), Vector3(sx, 0, 0))
	patch("GauntletArch", [[-0.037, -0.08], [-0.037, 0.03], [-0.024, 0.068], [0, 0.086], [0.024, 0.068], [0.037, 0.03], [0.037, -0.08],
		[0.02, -0.08], [0.02, 0.026], [0.011, 0.048], [0, 0.058], [-0.011, 0.048], [-0.02, 0.026], [-0.02, -0.08]], fs, "red", {"lift": 0.004})
	patch("GauntletArchIn", [[-0.016, -0.08], [-0.016, 0.024], [-0.009, 0.042], [0, 0.05], [0.009, 0.042], [0.016, 0.024], [0.016, -0.08]], fs,
		"paint", {"lift": 0.003, "walls": false})
	patch("GauntletGlow", [[-0.006, -0.074], [0.006, -0.074], [0.006, 0.018], [0, 0.028], [-0.006, 0.018]], fs, "glow", {"lift": 0.006})
	slab("ForeStrip", [[-0.006, 0.06], [0.006, 0.06], [0.006, -0.06], [-0.006, -0.06]], Vector3(x + 0.018 * sx, -0.086, ez - 0.15),
		Vector3(0, -1, 0), {"thick": 0.012, "mat": "glow", "bevel": 0.0})
	k.tube("WristCuff", Vector3(x + 0.01 * sx, -0.004, wz + 0.034), Vector3(x + 0.01 * sx, -0.004, wz + 0.01), 0.062, 0.059,
		{"mat": "gold", "seg": 14})
	# ---- the hand: a broad palm, three thick fingers and a thumb
	k.bone("hand" + sf)
	k.tube("Wrist", Vector3(x, 0, wz + 0.02), Vector3(x, 0, wz - 0.012), 0.042, {"mat": "joint", "seg": 10})
	k.box("Palm", Vector3(0.05, 0.104, 0.082), Vector3(x, -0.004, wz - 0.036), {"mat": "joint", "bevel": 0.01})
	var hb := Vector3(x + 0.028 * sx, -0.004, wz - 0.032)
	slab("HandBack", [[-0.05, 0.04], [0.05, 0.04], [0.044, -0.044], [-0.044, -0.044]], hb, Vector3(sx, 0, 0), Vector3(0, -1, 0),
		{"thick": 0.018, "bevel": 0.005})
	slab("HandRed", [[0, 0.024], [0.022, 0.0], [0, -0.026], [-0.022, 0.0]], hb, Vector3(sx, 0, 0), Vector3(0, -1, 0), {"thick": 0.018,
		"mat": "red", "bevel": 0.002, "off": [0, 0, 0.003]})
	loft("Thumb", Vector3(x - 0.004 * sx, -0.056, wz - 0.03), Vector3(x - 0.014 * sx, -0.082, wz - 0.098), [[0, 0.019, 0.021, 3],
		[1, 0.014, 0.015, 3]], {"mat": "armor2", "seg": 8, "cap": 0.5})
	k.bone("fingers" + sf)
	for fy in [-0.038, -0.004, 0.03]:
		loft("Finger", Vector3(x, fy, wz - 0.056), Vector3(x, fy, wz - 0.142), [[0, 0.023, 0.0155, 3], [1, 0.018, 0.012, 3]],
			{"mat": "armor2", "seg": 8, "cap": 0.5})
	k.box("Knuckles", Vector3(0.016, 0.098, 0.034), Vector3(x + 0.027 * sx, -0.004, wz - 0.074), {"bevel": 0.005})


# ---------------------------------------------------------------- the head: a triceratops

func neck() -> void:
	loft("Neck", Vector3(0, 0.03, 1.56), Vector3(0, 0.012, 1.74), [[0, 0.07, 0.076], [1, 0.062, 0.068]], {"mat": "joint", "seg": 14})
	for z in [1.615, 1.665]:
		k.tube("NeckRing", Vector3(0, 0.027, z), Vector3(0, 0.024, z + 0.022), 0.077, 0.075, {"mat": "red2", "seg": 14})


## A glowing eye in its dark socket, at pos, looking along d (oval: wider than tall).
func eye(pos, d, r = 0.016, sock = "joint", lit = "glow", seg = 10, oval = 1.0, o := {}) -> void:
	var a: Dictionary = k._kw(["r", 0.016, "sock", "joint", "lit", "glow", "seg", 10, "oval", 1.0], [r, sock, lit, seg, oval], o)
	var rr: float = a["r"]
	lathe("EyeSocket", pos, d, [[0, 0.003], [rr * 1.4, 0.003], [rr * 1.75, -0.012]], [a["sock"]], {"seg": a["seg"], "oval": a["oval"]})
	lathe("Eye", pos, d, [[0, 0.011], [rr * 0.55, 0.009], [rr * 0.92, 0.005], [rr, 0.0]], [a["lit"]], {"seg": a["seg"], "oval": a["oval"]})


const HEAD_TILT := 6.0          # (the skull carried nose down - was 26: its horns and jaw ran through the fists held up in a guard)


func _polar(pts: Array, a0: float, R: float, s := 1.0, mid := 0.57) -> Array:
	var out: Array = []
	for fd in pts:
		var r: float = (mid + (fd[0] - mid) * s) * R
		var ang: float = a0 + deg_to_rad(fd[1]) * s
		out.append(Vector2(r * sin(ang), r * cos(ang)))
	return out


## The great frill: a scalloped dish of bone behind the skull, tilted back, its rim curling forward - painted
## (STYLE["frill"]): a band and a thin line inside the edge, petals fanning from the middle between raised ribs, a spiral
## on each side lobe; a knob on every scallop; ribs down its back. Returns its front surface.
func frill(C = Vector3(0, 0.075, 1.79), R = 0.41, tilt = 28.0 + HEAD_TILT, span = 115.0, lobes = 9, cup = 0.07, th = 0.022, o := {}) -> Callable:
	var a: Dictionary = k._kw(["C", Vector3(0, 0.075, 1.79), "R", 0.41, "tilt", 28.0 + HEAD_TILT, "span", 115.0, "lobes", 9, "cup", 0.07,
		"th", 0.022], [C, R, tilt, span, lobes, cup, th], o)
	var P: Dictionary = STYLE["frill"]
	var rr: float = a["R"]
	var lb: int = a["lobes"]
	var cp: float = a["cup"]
	var tk: float = a["th"]
	var tl := deg_to_rad(float(a["tilt"]))
	var ex := Vector3(1, 0, 0)
	var eu := Vector3(0, sin(tl), cos(tl))
	var nf := Vector3(0, -cos(tl), sin(tl))
	var cc: Vector3 = k._v3(a["C"])
	var sp := deg_to_rad(float(a["span"]))

	var edge := func(ang: float) -> float:
		var ph := (ang + sp) / (2 * sp) * lb
		return rr * (0.915 + 0.085 * pow(absf(sin(ph * PI)), 0.5))

	var dish := func(u: float, v: float) -> Array:    # (u toward the character's left: the right of one facing it; v up the frill)
		var p := cc + ex * u + eu * v + nf * (cp * (u * u + v * v) / (rr * rr))
		var n := (nf - (ex * u + eu * v) * (2 * cp / (rr * rr))).normalized()
		return [p, n]

	var front := func(u: float, v: float) -> Array:
		var pn: Array = dish.call(u, v)
		return [pn[0] + pn[1] * tk * 0.5, pn[1]]

	var back := func(u: float, v: float) -> Array:
		var pn: Array = dish.call(-u, v)
		return [pn[0] - pn[1] * tk * 0.5, -pn[1]]

	var na := lb * 5
	var rings := [0.1, 0.42, 0.62, 0.77, 0.805, 0.895, 1.0]
	var mats := ["armor", P["band"], P["line"], P["rim"], "armor2"]
	var fm := [0, 0, 0, 2, 1, 3]          # the front's bands, from the middle out
	var bk := [4, 4, 4, 4, 1, 3]
	var bm = k.poly()
	var gf: Array = []
	var gb: Array = []
	for j in na + 1:
		var ang := -sp + 2 * sp * j / na
		var cf := PackedInt32Array()
		var cb := PackedInt32Array()
		for i in rings.size():
			var r: float = edge.call(ang) if i == rings.size() - 1 else rings[i] * rr
			var pn: Array = dish.call(r * sin(ang), r * cos(ang))
			cf.append(bm.add_vert(pn[0] + pn[1] * tk * 0.5))
			cb.append(bm.add_vert(pn[0] - pn[1] * tk * 0.5))
		gf.append(cf)
		gb.append(cb)
	var nr := rings.size()
	for j in na:
		for i in nr - 1:
			bm.add_face(PackedInt32Array([gf[j][i], gf[j + 1][i], gf[j + 1][i + 1], gf[j][i + 1]]), fm[i])
			bm.add_face(PackedInt32Array([gb[j][i], gb[j][i + 1], gb[j + 1][i + 1], gb[j + 1][i]]), bk[i])
		bm.add_face(PackedInt32Array([gf[j][nr - 1], gf[j + 1][nr - 1], gb[j + 1][nr - 1], gb[j][nr - 1]]), 3)
		bm.add_face(PackedInt32Array([gf[j][0], gb[j][0], gb[j + 1][0], gf[j + 1][0]]))
	for j in [0, na]:
		for i in nr - 1:
			bm.add_face(PackedInt32Array([gf[j][i], gf[j][i + 1], gb[j][i + 1], gb[j][i]]), 3)
	_obj("Frill", bm, mats, {"deg": 60.0})
	# the knobs on the scallops
	var step := 2 * sp / lb
	for kk in lb:
		var ang := -sp + step * (kk + 0.5)
		var e: float = edge.call(ang)
		var pn: Array = dish.call(e * 0.98 * sin(ang), e * 0.98 * cos(ang))
		k.ball("FrillStud", pn[0], 0.026, P["stud"], {"scale": Vector3(1, 0.8, 1), "seg": 8})
	# the petals fanning over the top, a raised rib between each two
	var pet := [[0.3, 0.0], [0.5, 5.4], [0.65, 8.4], [0.725, 6.8], [0.752, 0.0], [0.725, -6.8], [0.65, -8.4], [0.5, -5.4]]
	var mid := lb / 2
	for kk in range(mid - 2, mid + 3):
		var ang := -sp + step * (kk + 0.5)
		if P["petal"]:
			patch("FrillPetal", _polar(pet, ang, rr), front, P["petal"], {"lift": 0.004})
		if P["heart"]:
			patch("FrillHeart", _polar(pet, ang, rr, 0.5, 0.6), front, P["heart"], {"lift": 0.008})
	for kk in range(mid - 2, mid + 4):
		var ang := -sp + step * kk
		var path: Array = []
		for f in [0.24, 0.6, 0.9]:
			path.append(Vector2(f * rr * sin(ang), f * rr * cos(ang)))
		stroke("FrillRidge", path, [0.012, 0.016, 0.02], front, "armor", {"lift": 0.007})
	# a spiral on each side lobe
	if P["spiral"]:
		for sx in [1.0, -1.0]:
			var ang: float = sx * (sp - step * 1.0)
			var c := Vector2(0.55 * rr * sin(ang), 0.55 * rr * cos(ang))
			var pts := spiral_path(0.014, 0.088, 1.85, {"n": 17, "hand": -sx, "a0": deg_to_rad(200.0), "c": c})
			stroke("FrillSpiral", pts, 0.03, front, P["spiral"], {"lift": 0.005})
			patch("FrillSpiralEye", circle(0.02, 8, c), front, P["spiral"], {"lift": 0.005})
	# ribs down the back
	for kk in range(1, lb):
		var ang := -sp + step * kk
		var path: Array = []
		for f in [0.22, 0.5, 0.78]:
			path.append(Vector2(-(f * rr * sin(ang)), f * rr * cos(ang)))
		stroke("FrillRib", path, 0.022, back, P["rib"], {"lift": 0.008, "walls": true})
	return front


## The triceratops: the beaked skull, long brow horns curving forward, a nose horn, glowing eyes, the frill.
func head() -> void:
	k.bone("head")
	neck()
	var st := [[0.09, 0.078, 1.86, 1.70], [0.02, 0.102, 1.895, 1.685], [-0.06, 0.108, 1.9, 1.68], [-0.14, 0.098, 1.878, 1.684],
		[-0.21, 0.086, 1.848, 1.688], [-0.27, 0.074, 1.815, 1.69], [-0.31, 0.06, 1.784, 1.692]]
	hull("Skull", st, "armor", {"n": 3.1})
	hull("Jaw", [[0.035, 0.084, 1.694, 1.635], [-0.08, 0.084, 1.69, 1.625], [-0.19, 0.066, 1.69, 1.636], [-0.275, 0.044, 1.69, 1.652]],
		"armor2", {"n": 3.1, "seg": 16})
	sweep("Beak", [Vector3(0, -0.285, 1.742), Vector3(0, -0.335, 1.73), Vector3(0, -0.364, 1.7), Vector3(0, -0.372, 1.652)],
		[[0.045, 0.058], [0.037, 0.046], [0.023, 0.026], 0], {"mat": "horn", "seg": 10})
	sweep("JawBeak", [Vector3(0, -0.25, 1.666), Vector3(0, -0.305, 1.668), Vector3(0, -0.337, 1.692)], [[0.02, 0.034], [0.014, 0.022], 0],
		{"mat": "horn", "seg": 8})
	# the stripe down the snout (a thin line of the plate's colour in it), the cheeks' stripes
	var top: Array = []
	for i in range(1, st.size()):
		top.append(Vector3(0, st[i][0], st[i][2] + 0.001))
	sweep("SnoutStripe", top, [[0.004, 0.024], [0.004, 0.026], [0.004, 0.023], [0.004, 0.019], [0.004, 0.015], [0.004, 0.011]],
		{"mat": "red", "seg": 6, "tip": false})
	var sl: Array = []
	for i in 5:
		sl.append([0.006, 0.007])
	sweep("SnoutLine", top.slice(1), sl, {"mat": "armor", "seg": 6, "tip": false})
	for sx in [1.0, -1.0]:
		var cs: Array = []
		for i in range(1, 5):
			var s: Array = st[i]
			cs.append(Vector3((s[1] + 0.001) * sx, s[0], (s[2] + s[3]) * 0.5 - 0.04))
		sweep("CheekStripe", cs, [[0.012, 0.004], [0.014, 0.004], [0.012, 0.004], [0.008, 0.004]], {"mat": "red", "seg": 6, "tip": false,
			"hint": Vector3(sx, 0, 0)})
		# the brow horn: long, thick at its root, curving forward and up; a ring round the root
		var base := Vector3(0.062 * sx, -0.06, 1.868)
		var pts: Array = []
		var rad: Array = []
		for i in 8:
			var t := i / 7.0
			pts.append(base + Vector3(sx * (0.012 * t + 0.075 * t * t), -(0.34 * t - 0.07 * t * t), 0.14 * t + 0.2 * pow(t, 1.9)))
			rad.append(0.041 * pow(1 - t, 0.85) + 0.002)
		sweep("BrowHorn", pts, rad, {"mat": "horn", "seg": 10})
		sweep("HornRing", [pts[0] + (pts[0] - pts[1]) * 0.3, pts[0] + (pts[1] - pts[0]) * 0.3], [0.048, 0.044], {"mat": "red", "seg": 10,
			"tip": false})
		# the eye: a glowing slit on the snout's shoulder, looking forward and out under a heavy brow; a plate over the cheek
		eye(Vector3(0.0765 * sx, -0.176, 1.849), Vector3(0.68 * sx, -0.22, 0.7), 0.0155, {"oval": 1.8, "seg": 12})
		loft("Brow", Vector3(0.066 * sx, -0.085, 1.888), Vector3(0.05 * sx, -0.215, 1.857), [[0, 0.024, 0.016, 3], [1, 0.014, 0.01, 3]],
			{"front": Vector3(0.3 * sx, 0, 1), "seg": 8, "cap": 0.4})
		slab("CheekPlate", [[-0.075, 0.03], [0.03, 0.036], [0.1, 0.012], [0.09, -0.03], [-0.02, -0.05], [-0.075, -0.03]],
			Vector3(0.1 * sx, -0.07, 1.775), Vector3(sx, -0.1, 0), Vector3(0, -1, 0), {"thick": 0.022, "mat": "armor2", "bevel": 0.006})
		lathe("Nostril", Vector3(0.03 * sx, -0.292, 1.8), Vector3(0.5 * sx, -0.4, 1), [[0, 0.002], [0.008, 0.002], [0.011, -0.005]], ["joint"],
			{"seg": 8})
		# the ear: a dark can, a red disc in it
		lathe("Ear", Vector3(0.104 * sx, 0.04, 1.757), Vector3(sx, 0, 0), [[0, 0.03, 1], [0.032, 0.03, 1], [0.037, 0.024, 0], [0.054, 0.024, 0],
			[0.06, 0.0, 0]], ["joint", "red"], {"seg": 14})
		# the cheek's spike
		sweep("Jugal", [Vector3(0.096 * sx, -0.02, 1.705), Vector3(0.124 * sx, -0.014, 1.676), Vector3(0.14 * sx, -0.004, 1.642)],
			[0.022, 0.014, 0], {"mat": "horn", "seg": 8})
	sweep("NoseHorn", [Vector3(0, -0.262, 1.812), Vector3(0, -0.28, 1.858), Vector3(0, -0.276, 1.906)], [[0.026, 0.022], [0.016, 0.014], 0],
		{"mat": "horn", "seg": 8})
	frill()
	grow("head", {"tilt": HEAD_TILT, "lift": 0.04, "back": 0.03})   # (the beak a little down, the frill standing behind)


# ---------------------------------------------------------------- the cape (the Minoan android's)

func cape() -> void:
	k.bone("chest")
	k.box("CapeClasp", Vector3(0.44, 0.05, 0.05), Vector3(0, 0.172, 1.575), {"mat": "coat2", "bevel": 0.014, "outline": 0})
	for sx in [1.0, -1.0]:
		k.ball("CapeBrooch", Vector3(0.2 * sx, 0.19, 1.575), 0.028, "gold", {"seg": 10, "outline": 0})
	k.bone("coat.B")
	var first: int = k.PARTS.size()
	var pts := [[-0.23, 0.0], [0.23, 0.0], [0.31, -1.12], [0.1, -1.16], [-0.1, -1.14], [-0.31, -1.12]]
	var inner: Array = []
	for p in pts:
		inner.append([p[0] * 0.94, p[1] * 0.98])
	slab("CapeBackIn", inner, Vector3(0.0, 0.186, 1.56), Vector3(0, 1, 0), {"thick": 0.012, "mat": "coat2", "bevel": 0.0})
	slab("CapeBack", pts, Vector3(0.0, 0.196, 1.56), Vector3(0, 1, 0), {"thick": 0.016, "mat": "coat", "bevel": 0.005})
	slab("CapeHem", [[0.305, -1.06], [0.31, -1.12], [0.1, -1.16], [-0.1, -1.14], [-0.31, -1.12], [-0.305, -1.06], [-0.1, -1.085],
		[0.1, -1.1]], Vector3(0.0, 0.196, 1.56), Vector3(0, 1, 0), {"thick": 0.016, "mat": "gold", "bevel": 0.003, "off": [0, 0, 0.003]})
	m_trisk(flat(Vector3(0.0, 0.205, 1.02), Vector3(0, 1, 0)), 0.12)
	CAPE = []
	for i in range(first, k.PARTS.size()):
		CAPE.append(k.PARTS[i][0])


## The chest's share of a point of the cape at rest (its bone's the rest).
static func cape_weight(p: Vector3) -> float:
	return 1.0 - _smooth(CAPE_BAND[0], CAPE_BAND[1], p.z)


## The cape's parts cut across in its band (so it folds there); each vertex's chest weight, by its place at rest.
func _fold_cape() -> Dictionary:
	var w := {}
	for ob in CAPE:
		var bm = ob.mesh
		for c in CAPE_CUTS:
			bm.bisect_plane(Vector3(0, 0, c), Vector3(0, 0, 1), 1e-5)
		ob.touched()
		for p in bm.v:
			w[_key(p)] = cape_weight(p)
	return w


## The merged cape's band: weighted between the chest and the cape's bone.
func _band_cape(made: Array, w: Dictionary) -> void:
	for part in made:
		if part.name != "Coat":
			continue
		var me = part.mesh
		if not me.groups.has("chest"):
			me.set_group("chest", 0.0)
		if not me.groups.has("coat.B"):
			me.set_group("coat.B", 0.0)
		var gc: PackedFloat32Array = me.groups["chest"]
		var gb: PackedFloat32Array = me.groups["coat.B"]
		for i in me.v.size():
			var x = w.get(_key(me.v[i]))
			if x == null or x < 1e-4:
				continue
			gc[i] = x
			gb[i] = 0.0 if x > 1.0 - 1e-4 else 1.0 - x
		me.groups["chest"] = gc
		me.groups["coat.B"] = gb


# ---------------------------------------------------------------- the weapons

## A point of a weapon: `fwd` along the muzzle from the grip g, `up`, `side` (the Python's at()).
static func _gat(g: Vector3, fwd: float, up: float, side := 0.0) -> Vector3:
	return Vector3(g.x + side, g.y - fwd, g.z + up)


## The laser rifle. On the gun bone: its head = the grip, its Y = the muzzle (world -Y at rest), Z = top.
func rifle() -> void:
	k.bone("gun")
	var g := Vector3(0, -0.4, 1.2)
	k.box("RGrip", Vector3(0.036, 0.048, 0.10), _gat(g, -0.012, -0.02), {"mat": "rifle_d", "r": k.rot(-14), "bevel": 0.008, "outline": 0})
	k.box("RReceiver", Vector3(0.068, 0.36, 0.10), _gat(g, 0.07, 0.072), {"mat": "rifle", "bevel": 0.014, "outline": 0})
	k.box("RTrim", Vector3(0.072, 0.30, 0.018), _gat(g, 0.07, 0.125), {"mat": "rifle_t", "bevel": 0.004, "outline": 0})
	k.box("RSight", Vector3(0.02, 0.07, 0.022), _gat(g, 0.16, 0.144), {"mat": "rifle_d", "bevel": 0.004, "outline": 0})
	k.box("RStock", Vector3(0.05, 0.22, 0.08), _gat(g, -0.21, 0.058), {"mat": "rifle", "taper": [1.0, 0.8], "bevel": 0.014, "outline": 0})
	k.box("RButt", Vector3(0.056, 0.03, 0.11), _gat(g, -0.325, 0.05), {"mat": "rifle_d", "bevel": 0.008, "outline": 0})
	k.box("RFore", Vector3(0.064, 0.26, 0.08), _gat(g, 0.36, 0.07), {"mat": "rifle_d", "bevel": 0.012, "outline": 0})
	for kk in 3:
		k.box("RCell", Vector3(0.07, 0.04, 0.05), _gat(g, 0.29 + kk * 0.07, 0.07), {"mat": "rifle_g", "bevel": 0.006, "outline": 0})
	k.tube("RBarrel", _gat(g, 0.48, 0.08), _gat(g, 0.74, 0.08), 0.026, {"mat": "rifle", "seg": 12, "outline": 0})
	for kk in 2:
		k.tube("RRing", _gat(g, 0.55 + kk * 0.08, 0.08), _gat(g, 0.57 + kk * 0.08, 0.08), 0.032, {"mat": "rifle_t", "seg": 12, "outline": 0})
	k.tube("RMuzzle", _gat(g, 0.72, 0.08), _gat(g, 0.80, 0.08), 0.036, {"mat": "rifle_d", "seg": 12, "outline": 0})
	k.tube("RMuzzleGlow", _gat(g, 0.795, 0.08), _gat(g, 0.806, 0.08), 0.02, {"mat": "rifle_g", "seg": 10, "outline": 0})
	k.box("RMag", Vector3(0.045, 0.08, 0.11), _gat(g, 0.10, -0.025), {"mat": "rifle_d", "r": k.rot(8), "bevel": 0.008, "outline": 0})


## The laser bow: gold limbs curving back from the grip (upright, at the left hand), a string of light drawn back to the
## right hand, an arrow of light.
func bow() -> void:
	k.bone("gun")
	var g := Vector3(0, -0.4, 1.2)
	var grip_y := 0.26
	k.box("BGrip", Vector3(0.04, 0.05, 0.12), _gat(g, grip_y, 0.0), {"mat": "bow_q", "bevel": 0.01, "outline": 0})
	for s in [1.0, -1.0]:
		var pts: Array = [_gat(g, grip_y, 0.05 * s)]
		for kk in range(1, 7):
			var t := kk / 6.0
			pts.append(_gat(g, grip_y - 0.05 * t * t - 0.02 * sin(t * PI), (0.05 + 0.5 * t) * s))
		var rad: Array = []
		for kk in 7:
			rad.append([0.016 - 0.0016 * kk, 0.02 - 0.002 * kk])
		sweep("BLimb", pts, rad, {"mat": "bow", "seg": 8, "tip": false})
		k.ball("BTip", pts[pts.size() - 1], 0.02, "bow", {"seg": 8, "outline": 0})
		k.tube("BString", pts[pts.size() - 1], _gat(g, -0.075, 0.0), 0.004, {"mat": "bow_g", "seg": 6, "outline": 0})
	k.tube("BArrow", _gat(g, -0.075, 0.0), _gat(g, grip_y + 0.12, 0.0), 0.006, {"mat": "bow_g", "seg": 6, "outline": 0})
	k.tube("BArrowHead", _gat(g, grip_y + 0.12, 0.0), _gat(g, grip_y + 0.18, 0.0), 0.016, 0.001, {"mat": "bow_g", "seg": 6, "outline": 0})
	# the quiver on the back (the bow's material: shown with it)
	k.bone("chest")
	k.tube("BQuiver", Vector3(-0.1, 0.2, 1.22), Vector3(0.12, 0.23, 1.62), 0.05, {"mat": "bow_q", "seg": 12, "outline": 0})
	k.tube("BQuiverRim", Vector3(0.11, 0.23, 1.6), Vector3(0.125, 0.23, 1.63), 0.056, {"mat": "bow", "seg": 12, "outline": 0})
	for kk in 4:
		k.tube("BQuiverArrow", Vector3(0.10 + kk * 0.012 - 0.02, 0.23, 1.6), Vector3(0.15 + kk * 0.012 - 0.02, 0.24, 1.72), 0.007,
			{"mat": "bow_g", "seg": 5, "outline": 0})


## The labrys: a long red haft, the double blade at its end (two crescents, gold-rimmed, a red spiral painted on each
## face), its edges of light.
func axe() -> void:
	k.bone("gun")
	var g := Vector3(0, -0.4, 1.2)
	k.tube("AHaft", _gat(g, -0.2, 0.0), _gat(g, 0.82, 0.0), 0.022, {"mat": "axe_h", "seg": 10, "outline": 0})
	k.tube("AButt", _gat(g, -0.24, 0.0), _gat(g, -0.2, 0.0), 0.03, {"mat": "bow", "seg": 10, "outline": 0})
	k.tube("ACollar", _gat(g, 0.66, 0.0), _gat(g, 0.74, 0.0), 0.034, {"mat": "bow", "seg": 10, "outline": 0})
	for s in [1.0, -1.0]:
		var blade := [[0.0, 0.03], [0.06, 0.06], [0.15, 0.2], [0.17, 0.26], [0.08, 0.27], [-0.08, 0.27], [-0.17, 0.26], [-0.15, 0.2], [-0.06, 0.06]]
		var pts: Array = []
		var rim: Array = []
		for p in blade:
			pts.append([p[0], p[1] * s])
			rim.append([p[0] * 1.06, p[1] * s * 1.04])
		slab("ABladeRim", rim, _gat(g, 0.70, 0.0), Vector3(1, 0, 0), Vector3(0, -1, 0), {"thick": 0.012, "mat": "bow", "bevel": 0.0})
		slab("ABlade", pts, _gat(g, 0.70, 0.0), Vector3(1, 0, 0), Vector3(0, -1, 0), {"thick": 0.02, "mat": "axe", "bevel": 0.005})
		k.tube("AEdge", _gat(g, 0.53, 0.26 * s), _gat(g, 0.87, 0.26 * s), 0.008, {"mat": "axe_g", "seg": 6, "outline": 0})
		for side in [1.0, -1.0]:
			m_spiral(flat(_gat(g, 0.70, 0.165 * s, 0.01 * side), Vector3(side, 0, 0)), 0.055, "axe_r", {"hand": side, "lift": 0.003,
				"name": "ASpiral", "walls": false})


# ---------------------------------------------------------------- the build

## build.gd's entry: make() (the Python's build()), then the cuts the Python made inside kit.merge_parts (the apron's and
## the cape's, on their own meshes before the modifiers - the same as there: nothing touches them between).
func build(kit = null) -> void:
	if kit != null:
		k = kit
	APRON = []
	CAPE = []
	_apron_w = {}
	_cape_w = {}
	make()
	STYLE.clear()           # (its lambdas hold this skin: no cycle left behind)
	if not CAPE.is_empty():
		_cape_w = _fold_cape()
	if not APRON.is_empty():
		_apron_w = _fold_apron()


## After kit.merge_parts() (build.gd): the apron's vertices weighted between the pelvis and the thighs, the cape's band
## between the chest and its bone.
func merged(kit, made: Array) -> void:
	if kit != null:
		k = kit
	if not _apron_w.is_empty():
		_hang_apron(made, _apron_w)
	if not _cape_w.is_empty():
		_band_cape(made, _cape_w)


## The Python's build(): a subclass overrides this.
func make() -> void:
	materials()
	style()
	k.mirror(legs)
	body()
	head()
	k.mirror(arms)
	cape()
	rifle()
	bow()
	axe()
