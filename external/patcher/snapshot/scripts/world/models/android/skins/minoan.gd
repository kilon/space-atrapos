extends RefCounted
## The Minoan android (the towns' guards and citizens) - the port of external/blender/automaton/minoan.py: a machine of
## ceramic and bronze in a triceratops's image - a big beaked head with two long brow horns curving forward and a nose
## horn, a great scalloped frill as wide as the shoulders, painted with spirals and radial petals, its edge studded; a
## broad chest of layered plates round a glowing core, lit seams; big round pauldrons with spiral roundels; a meander
## belt, a short patterned apron front and back; heavy thighs with painted bosses, greaves, three-toed clawed feet.
## Armed three ways - a laser rifle, a laser bow (a quiver on its back) and a labrys - each a weapon of its own (gear
## "minoan_rifle", "minoan_bow", "minoan_quiver", "minoan_axe": weapons/*.gd, in this palette's MIN_Rifle*, MIN_Bow*,
## MIN_Axe* materials), merged onto it at run time: the game shows one of them (CosmosModels.apply's `hide` by those
## prefixes). The other empires' androids carry the rifle in their own colours ("guard_rifle", "athenian_rifle"...).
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
		"armor": k.mat_toon("AUT_Armor", "#d3b487", {"shade": 0.62, "hi": 0.06, "tint": [0.95, 0.9, 0.96]}),
		"armor2": k.mat_toon("AUT_Armor2", "#b3936a", {"shade": 0.64, "tint": [0.95, 0.9, 0.96]}),
		"joint": k.mat_toon("MIN_Joint", "#2b2f3c", {"shade": 0.62}),
		"grey": k.mat_toon("MIN_Navy", "#1f3a66", {"shade": 0.64}),
		"red": k.mat_toon("AUT_Red", "#7e1711", {"shade": 0.68, "hi": 0.05}),
		"red2": k.mat_toon("AUT_Red2", "#551010", {"shade": 0.7}),
		"glow": k.mat_glow("AUT_Glow", "#12b8e6", 0.8),
		"glow_y": k.mat_glow("AUT_GlowY", "#7fe6ff", 0.9),
		"gold": k.mat_toon("MIN_Gold", "#cf9430", {"shade": 0.66, "hi": 0.15}),
		"horn": k.mat_toon("MIN_HornBone", "#d6c19a", {"shade": 0.64, "hi": 0.05}),
		"claw": k.mat_toon("MIN_Claw", "#2b2420", {"shade": 0.62, "hi": 0.1}),
		"cloth": k.mat_toon("MIN_Cloth", "#cdb78e", {"shade": 0.66}),
		"coat": k.mat_toon("MIN_CapeCloth", "#74140f", {"shade": 0.62}),
		"coat2": k.mat_toon("MIN_CapeCloth2", "#3f0c0b", {"shade": 0.66}),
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
		"axe_t": k.mat_toon("MIN_AxeGold", "#e9b84a", {"shade": 0.66, "hi": 0.15}),   # (its own gold: shown with the labrys alone)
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
	if not w is Array:
		path = _follow(path, surf)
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


## The path with points let into its longer runs where the surface under them curves (more than 0.6 mm off the straight).
static func _follow(path: Array, surf: Callable) -> Array:
	var out: Array = []
	for i in path.size() - 1:
		var a := _v2(path[i])
		var b := _v2(path[i + 1])
		out.append(a)
		var mid: Vector3 = surf.call((a.x + b.x) * 0.5, (a.y + b.y) * 0.5)[0]
		var d := mid.distance_to(((surf.call(a.x, a.y)[0] as Vector3) + (surf.call(b.x, b.y)[0] as Vector3)) * 0.5)
		var n := clampi(ceili(sqrt(d / 0.0006)), 1, 8)
		for j in range(1, n):
			out.append(a.lerp(b, float(j) / n))
	out.append(path[path.size() - 1])
	return out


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
	stroke(a["name"], spiral_path(r * 0.1, r * 0.9, tn, {"n": int(tn * 16), "hand": a["hand"], "a0": PI}), a["w"] * r, surf, a["mat"],
		{"lift": a["lift"], "walls": a["walls"]})
	patch(a["name"] + "Eye", circle(r * 0.17, 12), surf, a["mat"], {"lift": a["lift"], "walls": a["walls"]})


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
		var pts := spiral_path(r * 0.05, r * 0.42, 1.5, {"n": 22, "a0": ang})
		var path: Array = []
		for p in pts:
			path.append(c + p)
		path.append(Vector2(0.0, 0.0))
		stroke(a["name"], path, 0.13 * r, surf, a["mat"], {"lift": a["lift"], "walls": false})


## A boss standing off a flat place (the Minotaur's): a round plate, its face painted in rings - bands = [(how far out 0..1, k)...] from the middle (k: index into
## mats; the last, its edge).
func boss(name: String, at, axis, r: float, bands: Array, mats: Array, h = 0.02, seg = 18, o := {}) -> Callable:
	var a: Dictionary = k._kw(["h", 0.02, "seg", 18], [h, seg], o)
	var hh: float = a["h"]
	var lastk = bands[bands.size() - 1][1]
	var prof: Array = [[0.0, hh, bands[0][1]]]
	for b in bands:
		prof.append([r * float(b[0]), hh, b[1]])
	prof += [[r * 1.04, hh - 0.006, lastk], [r * 1.04, -0.02, lastk]]
	lathe(name, at, axis, prof, mats, {"seg": a["seg"]})
	return flat(k._v3(at) + k._v3(axis).normalized() * hh, axis)


## A disc painted in rings on a surface - bands = [(how far out 0..1, k)...] from the middle (k: index into mats) -, `h`
## proud of it, its edge rounded. Returns its face, to paint the mark on.
func roundel(name: String, surf: Callable, r: float, bands: Array, mats: Array, h = 0.003, seg = 28, o := {}) -> Callable:
	var a: Dictionary = k._kw(["h", 0.003, "seg", 28], [h, seg], o)
	var hh: float = a["h"]
	var sg: int = a["seg"]
	var bm = k.poly()
	var c: Array = surf.call(0.0, 0.0)
	bm.add_vert(c[0] + c[1] * hh)
	var prof: Array = []
	var last := 0.0
	for b in bands:
		if float(b[0]) - last > 0.45:       # (a wide band follows the surface's curve)
			prof.append([lerpf(last, b[0], 0.5), hh, b[1]])
		prof.append([b[0], hh, b[1]])
		last = b[0]
	prof += [[1.025, hh - 0.0015, bands[-1][1]], [1.03, -0.004, bands[-1][1]]]
	for q in prof:
		for i in sg:
			var t := float(i) / sg * TAU
			var pn: Array = surf.call(cos(t) * r * float(q[0]), sin(t) * r * float(q[0]))
			bm.add_vert(pn[0] + pn[1] * float(q[1]))
	for j in prof.size():
		for i in sg:
			var i2 := (i + 1) % sg
			if j == 0:
				bm.add_face(PackedInt32Array([0, 1 + i, 1 + i2]), prof[0][2])
			else:
				var q0 := 1 + (j - 1) * sg
				var q1 := 1 + j * sg
				bm.add_face(PackedInt32Array([q0 + i, q1 + i, q1 + i2, q0 + i2]), prof[j][2])
	if bm.face_normal(0).dot(c[1]) < 0:
		bm.reverse_faces()
	_obj(name, bm, mats, {"recalc": false, "deg": 60.0})
	return func(u: float, v: float) -> Array:
		var pn: Array = surf.call(u, v)
		return [pn[0] + pn[1] * hh, pn[1]]


# ---------------------------------------------------------------- what a skin makes its own

func _pauldron_mark(surf: Callable, r: float, sx: float) -> void:
	m_trisk(surf, r * 0.95, "gold")


func _thigh_mark(surf: Callable, r: float, sx: float) -> void:
	m_spiral(roundel("ThighDisc", surf, r, [[0.86, 0], [1.0, 1]], ["armor2", "red"]), r * 0.8, "paint", {"hand": sx})


func _apron_mark(surf: Callable, r: float) -> void:
	m_lily(surf, r)


func _back_mark(surf: Callable, r: float) -> void:
	m_spiral(surf, r * 0.8, "red")


func _buckle_mark(surf: Callable, r: float) -> void:
	m_key(surf, r * 0.62, "red2", {"walls": true})


## The bull's head, in relief: horns, brow, muzzle.
func _bull_mark(surf: Callable, r: float) -> void:
	for sx in [1.0, -1.0]:
		stroke("BullHorn", moved([[0.16, 0.30], [0.42, 0.26], [0.66, 0.36], [0.74, 0.60], [0.60, 0.86]], {"s": r, "flip": sx}), [0.20 * r, 0.21 * r, 0.18 * r, 0.12 * r, 0.03 * r], surf, "armor", {"lift": 0.006})
		patch("BullEar", moved([[0.24, 0.16], [0.44, 0.17], [0.60, 0.04], [0.40, 0.00], [0.26, 0.02]], {"s": r, "flip": sx}), surf, "armor", {"lift": 0.005})
	patch("BullFace", moved([[-0.27, 0.38], [0.27, 0.38], [0.31, 0.12], [0.20, -0.22], [0.21, -0.58], [0.12, -0.74], [-0.12, -0.74], [-0.21, -0.58], [-0.20, -0.22], [-0.31, 0.12]], {"s": r}), surf, "armor", {"lift": 0.009})
	for sx in [1.0, -1.0]:
		patch("BullEye", circle(0.055 * r, 8, Vector2(0.17 * r * sx, 0.10 * r)), surf, "joint", {"lift": 0.0105, "walls": false})
		patch("BullNostril", circle(0.045 * r, 8, Vector2(0.10 * r * sx, -0.58 * r)), surf, "joint", {"lift": 0.0105, "walls": false})


## A small labrys on each pec.
func _pec_mark(surf: Callable, r: float, sx: float) -> void:
	patch("PecMark", [[-r, 0.6 * r], [0, 0.12 * r], [r, 0.6 * r], [r, -0.6 * r], [0, -0.12 * r], [-r, -0.6 * r]], surf, "red",
		{"lift": 0.004, "walls": false})


## The marks (Callables): pauldron (surf, r, sx) - on the shoulder; thigh (surf, r, sx) - the boss on the thigh's outside; apron / back (surf, r) - the aprons' motifs; buckle (surf, r); pec (surf, r, sx); frill: the frill's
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


# ---------------------------------------------------------------- the body (people_body.gd), the apron's weights

const APRON_TOP := 1.035            # (pelvis only above TOP, the thighs' only below LOW: the back panel)
const APRON_LOW := 0.93
const APRON_FRONT := [1.09, 0.99]   # (the front panel's: its top already half on the thighs)
const APRON_MID := 0.085             # (m either side of the middle: where the cloth passes from one thigh to the other)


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
	var s := clampf(0.5 + p.x / (2.0 * APRON_MID), 0.0, 1.0)       # (even across the middle: what's painted on it stays on it)
	return [1.0 - t, t * s, t * (1.0 - s)]


static func _key(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x * 10000.0), roundi(p.y * 10000.0), roundi(p.z * 10000.0))


## The apron's vertices' weights, by their place at rest. (The parts are in the armature's space.)
func _fold_apron() -> Dictionary:
	var w := {}
	for ob in APRON:
		for p in ob.mesh.v:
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


## The body: legs, trunk, arms (people_body.gd) - its options in STYLE: kilt, medal, mantle, belt.
func body() -> void:
	var B = load("res://scripts/world/models/android/skins/people_body.gd").new(self)
	B.legs()
	B.torso()
	B.arms()


# ---------------------------------------------------------------- the head: a triceratops

func neck() -> void:
	load("res://scripts/world/models/android/skins/people_body.gd").new(self).neck()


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


## The great frill: a scalloped dish of ceramic behind the skull, tilted back, its rim curling forward - a fan of
## segments, each a shallow flute between raised ribs, painted (STYLE["frill"]: a band and a thin line inside the edge,
## petals over the top, a spiral on each side), a turned boss on every scallop, a riveted collar round its root; ribs
## and a frame down its back. Returns its front surface.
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
	var step := 2 * sp / lb

	var edge := func(ang: float) -> float:
		return rr * (0.925 + 0.075 * pow(absf(sin((ang + sp) / step * PI)), 0.6))

	var dish := func(u: float, v: float) -> Array:    # (u toward the character's left: the right of one facing it; v up the frill)
		var q := (u * u + v * v) / (rr * rr)
		var p := cc + ex * u + eu * v + nf * cp * q
		var n := (nf - (ex * u + eu * v) * (2 * cp / (rr * rr))).normalized()
		var ang := atan2(u, v)
		var fl := 0.007 * (1.0 - absf(sin((ang + sp) / step * PI))) * smoothstep(0.05, 0.35, q)    # (its flutes: up at the ribs)
		return [p + n * fl, n]

	var front := func(u: float, v: float) -> Array:
		var pn: Array = dish.call(u, v)
		return [pn[0] + pn[1] * tk * 0.5, pn[1]]

	var back := func(u: float, v: float) -> Array:
		var pn: Array = dish.call(-u, v)
		return [pn[0] - pn[1] * tk * 0.5, -pn[1]]

	var na := lb * 6
	var rings := [0.10, 0.30, 0.50, 0.66, 0.785, 0.80, 0.815, 0.895, 1.0]
	var mats := ["armor", P["band"], P["line"], P["rim"], "armor2"]
	var fm := [0, 0, 0, 0, 2, 0, 1, 3]          # the front's bands, from the middle out
	var bk := [4, 4, 4, 4, 4, 4, 1, 3]
	var bm = k.poly()
	var gf: Array = []
	var gb: Array = []
	var ge: Array = []
	for j in na + 1:
		var ang := -sp + 2 * sp * j / na
		var cf := PackedInt32Array()
		var cb := PackedInt32Array()
		var e: float = edge.call(ang)
		for i in rings.size():
			var r: float = e if i == rings.size() - 1 else rings[i] * rr
			var pn: Array = dish.call(r * sin(ang), r * cos(ang))
			var rnd := 0.55 if i == rings.size() - 1 else 1.0
			cf.append(bm.add_vert(pn[0] + pn[1] * tk * 0.5 * rnd))
			cb.append(bm.add_vert(pn[0] - pn[1] * tk * 0.5 * rnd))
		gf.append(cf)
		gb.append(cb)
		var pe: Array = dish.call((e + 0.006) * sin(ang), (e + 0.006) * cos(ang))
		ge.append(bm.add_vert(pe[0]))
	var nr := rings.size()
	for j in na:
		for i in nr - 1:
			bm.add_face(PackedInt32Array([gf[j][i], gf[j + 1][i], gf[j + 1][i + 1], gf[j][i + 1]]), fm[i])
			bm.add_face(PackedInt32Array([gb[j][i], gb[j][i + 1], gb[j + 1][i + 1], gb[j + 1][i]]), bk[i])
		bm.add_face(PackedInt32Array([gf[j][nr - 1], gf[j + 1][nr - 1], ge[j + 1], ge[j]]), 3)
		bm.add_face(PackedInt32Array([ge[j], ge[j + 1], gb[j + 1][nr - 1], gb[j][nr - 1]]), 3)
		bm.add_face(PackedInt32Array([gf[j][0], gb[j][0], gb[j + 1][0], gf[j + 1][0]]))
	for j in [0, na]:
		for i in nr - 1:
			bm.add_face(PackedInt32Array([gf[j][i], gf[j][i + 1], gb[j][i + 1], gb[j][i]]), 3)
		bm.add_face(PackedInt32Array([gf[j][nr - 1], ge[j], gb[j][nr - 1]]), 3)
	_obj("Frill", bm, mats, {"deg": 60.0})
	# a turned boss on each scallop, front and back in one
	for kk in lb:
		var ang := -sp + step * (kk + 0.5)
		var e: float = edge.call(ang) * 0.955
		var pn: Array = dish.call(e * sin(ang), e * cos(ang))
		var n: Vector3 = pn[1]
		lathe("FrillStud", pn[0], n, [[0.0, -0.022], [0.018, -0.016], [0.0215, 0.012], [0.0175, 0.0165], [0.0120, 0.0165],
			[0.0085, 0.022], [0.0, 0.025]], [P["stud"]], {"seg": 12})
	# the fan's raised ribs, the gold rim they run to
	for kk in range(0, lb + 1):
		var ang := -sp + step * kk
		ang = clampf(ang, -sp + 0.03, sp - 0.03)
		var path: Array = []
		for q in [0.24, 0.42, 0.6, 0.78, 0.93]:
			path.append(Vector2(q * rr * sin(ang), q * rr * cos(ang)))
		stroke("FrillRidge", path, [0.006, 0.0075, 0.009, 0.0105, 0.012], front, "armor2", {"lift": 0.0045})
	for q in [0.788, 0.898]:
		var path: Array = []
		for i in lb * 4 + 1:
			var ang := -sp + 0.01 + (2 * sp - 0.02) * i / (lb * 4)
			path.append(Vector2(q * rr * sin(ang), q * rr * cos(ang)))
		stroke("FrillRim", path, 0.0065, front, "gold", {"lift": 0.0042})
	# the petals fanning over the top, each in its own segment
	var pet := [[0.34, 0.0], [0.42, 3.4], [0.52, 6.0], [0.61, 7.8], [0.68, 7.9], [0.725, 5.6], [0.745, 0.0], [0.725, -5.6], [0.68, -7.9], [0.61, -7.8], [0.52, -6.0], [0.42, -3.4]]
	var mid := lb / 2
	for kk in range(mid - 2, mid + 3):
		var ang := -sp + step * (kk + 0.5)
		if P["petal"]:
			patch("FrillPetal", _polar(pet, ang, rr), front, P["petal"], {"lift": 0.0035, "walls": false})
		if P["heart"]:
			patch("FrillHeart", _polar(pet, ang, rr, 0.5, 0.62), front, P["heart"], {"lift": 0.0085, "walls": false})
	# a spiral on each side, over two segments
	if P["spiral"]:
		for sx in [1.0, -1.0]:
			var ang: float = sx * (sp - step * 1.0)
			var c := Vector2(0.555 * rr * sin(ang), 0.555 * rr * cos(ang))
			var pts := spiral_path(0.008, 0.084, 2.1, {"n": 40, "hand": -sx, "a0": deg_to_rad(200.0), "c": c})
			var ws: Array = []
			for i in pts.size():
				var t := float(i) / (pts.size() - 1)
				ws.append(lerpf(0.012, 0.024, minf(1.0, t * 1.6)) * lerpf(0.25, 1.0, smoothstep(1.0, 0.86, t)))
			stroke("FrillSpiral", pts, ws, front, P["spiral"], {"lift": 0.0066, "walls": true})
	# the collar round its root, riveted
	var col: Array = []
	for i in 25:
		var ang := deg_to_rad(-128.0 + 256.0 * i / 24.0)
		col.append(Vector2(0.130 * sin(ang), 0.130 * cos(ang)))
	stroke("FrillCollar", col, 0.034, front, "gold", {"lift": 0.012})
	stroke("FrillCollarLine", col, 0.010, front, "red2" if P["line"] == "red" else P["line"], {"lift": 0.0135, "walls": false})
	# its back: a frame of ribs, a gold band
	for kk in range(1, lb):
		var ang := -sp + step * kk
		var path: Array = []
		for q in [0.22, 0.5, 0.78]:
			path.append(Vector2(-(q * rr * sin(ang)), q * rr * cos(ang)))
		stroke("FrillRib", path, [0.022, 0.017, 0.012], back, P["rib"], {"lift": 0.009, "walls": true})
	var hoop: Array = []
	for i in 31:
		var ang := (-sp + 0.02) + (2 * sp - 0.04) * i / 30.0
		hoop.append(Vector2(0.52 * rr * sin(ang), 0.52 * rr * cos(ang)))
	stroke("FrillHoop", hoop, 0.018, back, "gold", {"lift": 0.0105})
	return front


## The triceratops: a skull of ceramic plates over a dark frame - a brow, cheeks, a snout, each its own - narrow lit
## eyes in dark sockets, a hooked beak, a nose horn, long ringed brow horns, an ear ring or a red disc, the frill.
func head() -> void:
	k.bone("head")
	neck()
	k.bone("head")
	var PB = load("res://scripts/world/models/android/skins/people_body.gd")
	var B = PB.new(self)
	var f = B.f
	var F = PB.F
	# the skull lying along the head: [s forward, z of its middle, half-width, up, down, squareness]
	var S = PB.along([[-0.10, 1.785, 0.066, 0.072, 0.066, 2.4], [-0.04, 1.788, 0.098, 0.100, 0.086, 2.6], [0.04, 1.788, 0.110, 0.110, 0.092, 2.8],
		[0.11, 1.784, 0.104, 0.102, 0.086, 2.9], [0.18, 1.772, 0.084, 0.086, 0.070, 2.9], [0.25, 1.758, 0.066, 0.066, 0.056, 2.8], [0.32, 1.744, 0.046, 0.048, 0.044, 2.6]])
	f.core("SkullFrame", S, -0.098, 0.315, {"inset": 0.010, "seg": 24, "nv": 9})
	var J = PB.along([[-0.02, 1.676, 0.080, 0.030, 0.034, 2.8], [0.06, 1.672, 0.082, 0.030, 0.036, 2.8], [0.16, 1.676, 0.068, 0.028, 0.030, 2.8], [0.25, 1.684, 0.048, 0.024, 0.022, 2.6], [0.29, 1.690, 0.034, 0.018, 0.016, 2.4]])
	f.core("JawFrame", J, -0.018, 0.288, {"inset": 0.006, "seg": 18, "nv": 5})
	f.mx = 1.0
	B.P("CrownPlate", S, F.uvs([[-34, -0.070], [34, -0.070], [38, 0.02], [30, 0.095], [0, 0.112], [-30, 0.095], [-38, 0.02]]), "armor", 0.013)
	B.P("SnoutTop", S, F.see(S.top, F.sym([[0.0, 0.124], [0.040, 0.106], [0.054, 0.150], [0.042, 0.236], [0.030, 0.268], [0.0, 0.268]])), "armor", 0.012, {"lift": func(p: Vector3) -> float: return 0.007 * exp(-pow(p.x / 0.014, 2.0))})
	f.paint("SnoutStripe", S, F.uvs([[0, 0.130], [0, 0.155], [0, 0.18], [0, 0.205], [0, 0.23]]), func(t): return lerpf(0.030, 0.008, t), {"h": 0.0128, "across": 4, "lift": func(p: Vector3) -> float: return 0.007 * exp(-pow(p.x / 0.014, 2.0))})
	f.paint("CrownStripe", S, F.uvs([[0, -0.06], [0, -0.02], [0, 0.02], [0, 0.06], [0, 0.100]]), func(t): return lerpf(0.020, 0.036, t), {"h": 0.0138, "across": 4})
	B.both(func():
		var sx: float = f.mx
		# the brow: a heavy plate sweeping down over the eye to the snout; the lit eye under it, in a dark socket
		B.P("Brow", S, F.see(S.side, [[-0.06, 1.862], [0.03, 1.872], [0.110, 1.856], [0.178, 1.822], [0.182, 1.808], [0.110, 1.822], [0.050, 1.824], [-0.05, 1.808]]), "armor", 0.021, {"under": true, "sink": 0.020, "r": 0.004, "step": 0.022})
		f.panel("EyeSocket", S, F.see(S.side, [[0.052, 1.826], [0.118, 1.823], [0.184, 1.806], [0.168, 1.783], [0.110, 1.778], [0.064, 1.794]]), {"mat": "joint", "h": 0.004, "gap": 0.0, "step": 0.03, "sink": 0.006})
		f.panel("Eye", S, F.see(S.side, [[0.080, 1.815], [0.124, 1.814], [0.168, 1.803], [0.152, 1.790], [0.108, 1.790]]), {"mat": "glow", "h": 0.0085, "gap": 0.0, "r": 0.003, "fil": 0.004, "step": 0.03})
		f.panel("EyeHot", S, F.see(S.side, [[0.100, 1.809], [0.126, 1.808], [0.148, 1.802], [0.138, 1.796], [0.112, 1.796]]), {"mat": "glow_y", "h": 0.0105, "gap": 0.0, "r": 0.002, "fil": 0.003, "step": 0.03, "sink": 0.004})
		# the side's plates: temple, cheek, snout, and the lip along the jaw
		B.P("Temple", S, F.see(S.side, [[-0.075, 1.802], [0.046, 1.820], [0.060, 1.792], [0.030, 1.760], [-0.075, 1.752]]), "armor", 0.012, {"step": 0.024})
		B.P("Cheek", S, F.see(S.side, [[-0.060, 1.748], [0.034, 1.756], [0.068, 1.788], [0.110, 1.773], [0.134, 1.738], [0.112, 1.712], [0.020, 1.706], [-0.045, 1.716]]), "armor", 0.015, {"step": 0.024})
		B.P("CheekRed", S, F.see(S.side, [[-0.020, 1.742], [0.034, 1.746], [0.092, 1.756], [0.110, 1.736], [0.040, 1.728], [-0.014, 1.728]]), "red", 0.0175, {"sink": 0.004, "fil": 0.003, "step": 0.024})
		B.P("SnoutSide", S, F.see(S.side, [[0.116, 1.774], [0.174, 1.779], [0.192, 1.806], [0.246, 1.790], [0.284, 1.766], [0.276, 1.728], [0.190, 1.718], [0.140, 1.736]]), "armor", 0.012, {"step": 0.024})
		B.P("SnoutFacet", S, F.see(S.side, [[0.190, 1.782], [0.236, 1.776], [0.262, 1.758], [0.254, 1.740], [0.198, 1.736], [0.178, 1.752]]), "armor2", 0.0145, {"sink": 0.004, "fil": 0.004, "step": 0.024})
		f.panel("Nostril", S, F.see(S.side, [[0.256, 1.784], [0.276, 1.773], [0.270, 1.764], [0.252, 1.772]]), {"mat": "joint", "h": 0.0145, "gap": 0.0, "r": 0.001, "fil": 0.004, "step": 0.03})
		B.trim("Lip", S, F.see(S.side, [[-0.02, 1.703], [0.06, 1.703], [0.124, 1.711], [0.190, 1.713], [0.276, 1.723]], false), 0.007, {"mat": "gold", "h": 0.010})
		B.P("JawPlate", J, F.see(J.side, [[0.0, 1.698], [0.10, 1.696], [0.20, 1.700], [0.262, 1.700], [0.250, 1.670], [0.150, 1.652], [0.050, 1.645], [0.0, 1.652]]), "armor2", 0.007, {"step": 0.026})
		# the hooked beak, lower and upper
		# the brow horn: long, thick at its root, ringed, curving forward and up out of a gold cuff
		var base := Vector3(0.064, -0.050, 1.862)
		var pts: Array = []
		var rad: Array = []
		for i in 13:
			var t := i / 12.0
			pts.append(Vector3((base.x + 0.012 * t + 0.080 * t * t) * sx, base.y - (0.36 * t - 0.08 * t * t), base.z + 0.13 * t + 0.20 * pow(t, 1.9)))
			rad.append((0.043 * pow(1 - t, 0.80) + 0.0015) * (1.0 + (0.05 if i % 2 and i < 7 else 0.0)))
		sweep("BrowHorn", pts, rad, {"mat": "horn", "seg": 14})
		var dir: Vector3 = (pts[1] - pts[0]).normalized()
		lathe("HornCuff", pts[0] + dir * 0.004, dir, [[0.054, -0.030], [0.056, 0.002], [0.053, 0.008], [0.049, 0.010], [0.047, 0.018], [0.040, 0.020]], ["gold"], {"seg": 16})
		lathe("HornBand", pts[0] + dir * 0.034, dir, [[0.0405, -0.005], [0.0435, -0.003], [0.0435, 0.005], [0.039, 0.007]], ["red"], {"seg": 16})
		# the cheek's spike
		sweep("Jugal", [Vector3(0.100 * sx, 0.004, 1.716), Vector3(0.126 * sx, 0.010, 1.690), Vector3(0.144 * sx, 0.018, 1.652)], [0.024, 0.015, 0], {"mat": "horn", "seg": 9})
		var ear := Vector3(0.102, 0.052, 1.752)
		f.lathe("EarBase", ear, Vector3(1, 0, 0), [[0.043, -0.02], [0.043, 0.010], [0.038, 0.016], [0.030, 0.016], [0.028, 0.011], [0.0, 0.011]], {"mat": "grey", "seg": 20})
		f.lathe("EarGold", ear, Vector3(1, 0, 0), F.hoop(0.0345, 0.0045, 0.0045, 0.016, 6), {"mat": "gold", "seg": 20, "loop": true, "split": 0.0})
		f.lathe("EarDisc", ear, Vector3(1, 0, 0), [[0.024, 0.010], [0.022, 0.018], [0.013, 0.021], [0.0, 0.022]], {"mat": "red", "seg": 18})
		if (STYLE.get("face", {}) as Dictionary).get("ear", "") == "ring":      # (the citizen's ear rings: gold, a lit stone hanging in the lower)
			var e := ear + Vector3(0.030, -0.004, -0.030)
			f.lathe("EarRing", e + Vector3(0, 0, -0.012), Vector3(0.2, 1, 0), F.hoop(0.021, 0.0045, 0.0045, 0.0, 8), {"mat": "gold", "seg": 18, "loop": true, "split": 0.0})
			f.lathe("EarStoneRing", e + Vector3(0.002, 0, -0.056), Vector3(1, 0, 0), F.hoop(0.025, 0.0055, 0.006, 0.0, 8), {"mat": "gold", "seg": 20, "loop": true, "split": 0.0})
			f.lathe("EarStone", e + Vector3(0.002, 0, -0.056), Vector3(1, 0, 0), [[0.0, -0.007], [0.015, -0.005], [0.020, 0.0], [0.015, 0.006], [0.0, 0.008]], {"mat": "glow", "seg": 16, "split": 0.0}))
	sweep("Beak", [Vector3(0, -0.285, 1.746), Vector3(0, -0.322, 1.742), Vector3(0, -0.352, 1.727), Vector3(0, -0.370, 1.700), Vector3(0, -0.376, 1.668), Vector3(0, -0.372, 1.640)],
		[[0.052, 0.050], [0.045, 0.046], [0.034, 0.036], [0.023, 0.025], [0.012, 0.014], 0], {"mat": "horn", "seg": 14, "n": 2.2})
	sweep("JawBeak", [Vector3(0, -0.262, 1.672), Vector3(0, -0.300, 1.672), Vector3(0, -0.328, 1.682), Vector3(0, -0.344, 1.700)], [[0.022, 0.040], [0.018, 0.030], [0.011, 0.018], 0], {"mat": "horn", "seg": 10})
	sweep("NoseHorn", [Vector3(0, -0.255, 1.806), Vector3(0, -0.278, 1.846), Vector3(0, -0.288, 1.886), Vector3(0, -0.284, 1.922)], [[0.031, 0.027], [0.022, 0.020], [0.012, 0.011], 0], {"mat": "horn", "seg": 12})
	lathe("NoseCuff", Vector3(0, -0.256, 1.812), Vector3(0, -0.45, 1), [[0.036, -0.012], [0.036, 0.004], [0.031, 0.008]], ["gold"], {"seg": 14})
	frill()
	grow("head", {"tilt": HEAD_TILT, "lift": 0.04, "back": 0.03})   # (the beak a little down, the frill standing behind)


# ---------------------------------------------------------------- the cape (the Minoan android's)

## Red cloth in deep folds from a gold-edged roll across the shoulders, its hem uneven, a triskelion on it; it carries
## on over the shoulders as the mantle (people_body.gd _mantle).
func cape() -> void:
	var PB = load("res://scripts/world/models/android/skins/people_body.gd")
	var B = PB.new(self)
	var f = B.f
	k.bone("chest")
	var roll: Array = []
	for q in [[-0.235, 0.075, 1.578], [-0.17, 0.135, 1.592], [-0.08, 0.168, 1.594], [0.0, 0.176, 1.592], [0.08, 0.168, 1.594], [0.17, 0.135, 1.592], [0.235, 0.075, 1.578]]:
		roll.append(Vector3(q[0], q[1], q[2]))
	f.pipe("CapeRoll", roll, 0.030, 0.030, {"mat": "coat", "seg": 10, "steps": 3, "flat": 1.0})
	f.pipe("CapeRollGold", roll.map(func(p): return p + Vector3(0, 0.004, 0.027)), 0.0085, 0.0085, {"mat": "gold", "seg": 6, "steps": 3})
	for sx in [1.0, -1.0]:
		lathe("CapeBrooch", Vector3(0.196 * sx, 0.146, 1.582), Vector3(0.45 * sx, 1, 0.15), [[0.036, -0.012], [0.036, 0.014], [0.032, 0.018], [0.024, 0.018], [0.021, 0.014], [0.021, 0.012]], ["gold"], {"seg": 18})
		lathe("CapeStone", Vector3(0.196 * sx, 0.146, 1.582), Vector3(0.45 * sx, 1, 0.15), [[0.021, 0.012], [0.017, 0.019], [0.009, 0.023], [0.0, 0.024]], ["glow"], {"seg": 14})
	k.bone("coat.B")
	var first: int = k.PARTS.size()
	var z0 := 1.575
	var at := func(u: float, v: float) -> Vector3:      # (u -1..1 across, v = z)
		var t := clampf((z0 - v) / 1.13, 0.0, 1.05)
		var fold := (0.017 * cos(u * 15.0) + 0.009 * cos(u * 6.5 + 0.8)) * smoothstep(0.02, 0.55, t)
		return Vector3(u * lerpf(0.215, 0.315, pow(t, 0.9)), 0.196 - 0.045 * u * u * (1.0 - t * 0.5) + fold, v)
	var rows: Array = []
	for z in [1.575] + CAPE_CUTS + [1.34, 1.20, 1.05, 0.90, 0.75, 0.60, 0.485, 0.455]:
		var row: Array = []
		for i in 29:
			var u := i / 14.0 - 1.0
			var t: float = clampf((z0 - z) / 1.12, 0.0, 1.0)
			row.append(at.call(u, z - 0.035 * pow(t, 6.0) * cos(u * 5.0 + 0.7)))
		rows.append(row)
	var inside := Vector3(0, -1.0, 1.0)
	B.cloth("CapeBack", rows, "coat", inside, 0.009, false, 1, "gold", "coat2")
	var face: Callable = PB.over(func(u: float, v: float) -> Vector3: return at.call(-u / 0.27, v), inside, 0.0046)
	for sx in [1.0, -1.0]:
		stroke("CapeEdge", range(13).map(func(i): return Vector2(0.263 * sx, lerpf(1.50, 0.50, i / 12.0))), 0.016, face, "gold", {"lift": 0.0025})
	m_trisk(func(u: float, v: float) -> Array: return face.call(u, 1.06 + v), 0.135, "gold", {"lift": 0.004})
	CAPE = []
	for i in range(first, k.PARTS.size()):
		CAPE.append(k.PARTS[i][0])


## The chest's share of a point of the cape at rest (its bone's the rest).
static func cape_weight(p: Vector3) -> float:
	return 1.0 - _smooth(CAPE_BAND[0], CAPE_BAND[1], p.z)


## Each of the cape's vertices' chest weight, by its place at rest (its rows run along the band: it folds there).
func _fold_cape() -> Dictionary:
	var w := {}
	for ob in CAPE:
		for p in ob.mesh.v:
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
# Each a weapon of its own (weapons/minoan_rifle.gd, minoan_bow.gd, minoan_quiver.gd, minoan_axe.gd - made with this
# skin's palette and makers: slab, sweep, m_spiral, flat), put on at run time.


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
	style({"kilt": true, "mantle": true, "medal": true, "belt": "gold", "buckle": _bull_mark, "face": {"ear": "ring"}})
	body()
	head()
	cape()
