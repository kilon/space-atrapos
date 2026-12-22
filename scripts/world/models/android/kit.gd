extends RefCounted
## The android kit (the port of external/blender/automaton/kit.py's geometry half): what every character is built of -
## its materials (the table model.json carries), the part makers (box / loft / tube / ball / plate, the detail laid on
## lofts: surf / shell / bolt / bolts / bellows / vent / piston, decals pressed onto parts), mirror, layers, and the
## assembly's first steps: bake_decals -> rig_parts -> merge_parts (the many rigid parts joined into a few main parts,
## skinned: each vertex on its bone; a cloth chain's vertices along its bones - skin_chains). Geometry is PolyMesh
## (poly.gd), in Blender's space (Z up, the character faces -Y, its left +X, feet on z = 0, metres).
##
## One kit a build (an instance: nothing here is shared between builds; safe on a worker thread).
##
## FOR A SKIN PORTER - how to call it. A skin is a RefCounted script (no class name) whose functions get the kit as `k`
## (automaton.gd: `var k`, set by build(kit) / materials(kit)). Python `kit.foo(...)` / `from kit import foo` -> `k.foo(...)`.
## Every function keeps the Python's parameters in order, with their defaults; the ones the Python passes by keyword go
## in ONE trailing Dictionary with the same names - which may stand in place of the first optional parameter you don't
## give. Tuples -> Vector3 (points, sizes, directions) or Arrays (sections, 2D polygons, tapers) - either works for
## points. Python's rot() matrices are Basis; frame() too. Returned "objects" are Parts (k.Part: .name, .mesh ...).
##   Python:   box("Sole", (0.118, 0.305, 0.034), (hx, -0.072, 0.017), mat="joint", taper=(0.94, 0.97), bevel=0.008)
##   GDScript: k.box("Sole", Vector3(0.118, 0.305, 0.034), Vector3(hx, -0.072, 0.017), {"mat": "joint", "taper": [0.94, 0.97], "bevel": 0.008})
##   Python:   tube("HipDisc", a, b, 0.05, 0.044, mat="armor2", seg=14)  ->  k.tube("HipDisc", a, b, 0.05, 0.044, {"mat": "armor2", "seg": 14})
##   Python:   ball("Hip", (hx, 0, kit.HIP_Z), 0.075, "joint")          ->  k.ball("Hip", Vector3(hx, 0, k.HIP_Z), 0.075, "joint")
##   Python:   loft("Pec", p1, p2, [(0, 0.026, 0.03, 2.2), (0.25, 0.066, 0.058)], cap=0.3, seg=12, smooth=False)
##             -> k.loft("Pec", p1, p2, [[0, 0.026, 0.03, 2.2], [0.25, 0.066, 0.058]], {"cap": 0.3, "seg": 12, "smooth": false})
##   Python:   kit.shell("Tasset", TA, 0.0, 0.6, -8, 112, sx, proud=0.03, nu=7)  ->  k.shell("Tasset", TA, 0.0, 0.6, -8, 112, sx, {"proud": 0.03, "nu": 7})
##   Python:   kit.M.update({"armor": kit.mat_toon("AUT_Armor", "#e8cc9c", shade=0.6)})  ->  k.M.merge({"armor": k.mat_toon("AUT_Armor", "#e8cc9c", {"shade": 0.6})}, true)
##   Python:   mirror(legs)  ->  k.mirror(legs)   (a Callable taking (sx, sf))
## kit.obj(name) -> k.obj(name); kit.LOFTS / lofted / surf / way as in the Python (a loft's record: [p1, p2, secs, front, n]).
## A maker of its own (the minoan's _obj): build a PolyMesh (k.poly() gives an empty one; its ops in poly.gd) and pass
## it to k.mesh_object(name, pm, [mat keys], {...}); k.PARTS holds [Part, bone] pairs as the Python's (ob, bone).
##
## Bone data (k.REST: bone -> Transform3D rest matrix, k.EXTRA: name -> [parent, head, dir, hint, length], k.GUN_FOLD,
## k.POD) is set by the build (bones.gd) before the skin runs; the geometry itself needs it only for chains and the
## holster. After merge_parts: export_meshes(made, gear) -> {"Body", "Detail", "gear": {id: mesh}} (build.py's split),
## each mesh's surfaces(bone_index, godot) the arrays to draw; material_table(names) the model.json "materials".

const PolyMesh := preload("res://scripts/world/models/android/poly.gd")

const FPS := 30
const DIRS := ["e", "se", "s", "sw", "w", "nw", "n", "ne"]

# ---------------------------------------------------------------- the skeleton (m)
const HIP_X := 0.105
const HIP_Z := 0.99
const THIGH := 0.45
const SHIN := 0.43
const ANKLE_Z := HIP_Z - THIGH - SHIN        # 0.11
const FOOT := 0.24
const PELVIS_Z := 0.97
const SPINE_Z := 1.10
const CHEST_Z := 1.26
const NECK_Z := 1.60
const HEAD_TOP := 1.90
const SHOULDER := Vector3(0.235, 0.0, 1.50)
const UPPER := 0.30
const FORE := 0.27
const HAND := 0.10
const INK := 0.0          # (no ink outlines: the look is photoreal)

## A part (Blender's object): its mesh in its own space, the bone it hangs on, its layer, its matrix (a decal's, till
## it's baked), its modifiers ({"type": "bevel" | "solidify" | "split" | "wrap", ...}).
class Part extends RefCounted:
	var name := ""
	var mesh
	var bone = null
	var layer := ""
	var xf := Transform3D.IDENTITY
	var mods: Array = []
	var rigged := false
	var _ev = null

	## The mesh with its modifiers applied (its own space).
	func evaluated():
		if _ev != null:
			return _ev
		var m = mesh
		for md in mods:
			match md["type"]:
				"bevel":
					m = m.bevel(md["width"], md.get("segments", 2), md.get("angle", 35.0))
				"solidify":
					m = m.solidify(md["thick"], md.get("offset", -1.0), md.get("mat_offset", 0), md.get("rim", true))
				"split":
					m = m.copy()
					m.mark_sharp_by_angle(md["angle"])
				"wrap":
					m = m.copy()
					m.shrinkwrap_project(xf, Vector3(0, 1, 0), md["target"].world(), md["offset"])
		_ev = m
		return m

	## ... in the armature's space.
	func world():
		var m = evaluated()
		if xf == Transform3D.IDENTITY:
			return m
		m = m.copy()
		m.transform(xf)
		return m

	func touched() -> void:
		_ev = null


var M := {}               # material key ("armor") -> its material's name ("AUT_Armor")
var MATS := {}            # material name -> its record: {kind: toon, color, shade, hi, tint} | {kind: glow, color, strength} | {kind: ink, color}
var PARTS: Array = []     # [Part, bone] made since the last rig_parts()
var OBJECTS := {}         # every part by name (Blender's objects: what names are taken)
var _bone := [null]       # the bone the parts being made belong to
var LAYER := [""]         # the layer they belong to ("": the body; "Detail": laid over it)
var LOFTS := {}           # a loft's part name -> [p1, p2, sections, front, n]
var DECALS: Array = []    # [Part, thick, outline]
var REST := {}            # bone -> Transform3D (its rest matrix, armature space) - set by the build
var PARENT := {}
var EXTRA := {}           # a skin's extra bones: name -> [parent, head, dir, hint, length]
var GUN_FOLD := {}
var POD := {}
var _SAMPLES := {}


func poly():
	return PolyMesh.new()


## The rig's data from bones.gd (B's): REST, PARENT, EXTRA (the skin's EXTRA_BONES), GUN_FOLD, POD - before the skin runs.
func set_rig(extra: Dictionary = {}, gun_fold: Dictionary = {}, pod: Dictionary = {}) -> void:
	var Bones = load("res://scripts/world/models/android/bones.gd")
	var table: Dictionary = Bones.rest(extra, gun_fold, pod)
	REST = Bones.matrices(table)
	PARENT = Bones.parents(table)
	EXTRA = extra.duplicate()
	GUN_FOLD = gun_fold
	POD = pod


## The keyword parameters: `vals` as given (in order; a Dictionary among them is the keywords, the slot's default kept),
## then `o`'s. spec: [name, default, name, default ...].
static func _kw(spec: Array, vals: Array, o: Dictionary) -> Dictionary:
	var out := {}
	var kw := o
	var done := false
	for i in vals.size():
		var nm: String = spec[i * 2]
		if not done and vals[i] is Dictionary:
			kw = (vals[i] as Dictionary).merged(o, true)
			done = true
		out[nm] = spec[i * 2 + 1] if done else vals[i]
	for key in kw:
		out[key] = kw[key]
	return out


## A point / size: a Vector3, or an Array of 3 numbers.
static func _v3(x) -> Vector3:
	if x is Vector3:
		return x
	if x is Vector3i:
		return Vector3(x)
	return Vector3(float(x[0]), float(x[1]), float(x[2]))


static func _truthy(x) -> bool:
	return x != null and not (x is float and x == 0.0) and not (x is int and x == 0)


# ---------------------------------------------------------------- materials

static func hexc(h: String) -> Array:
	h = h.lstrip("#")
	return [h.substr(0, 2).hex_to_int() / 255.0, h.substr(2, 2).hex_to_int() / 255.0, h.substr(4, 2).hex_to_int() / 255.0]


static func _rgb(c) -> Array:
	if c is String:
		return hexc(c)
	if c is Color:
		return [c.r, c.g, c.b]
	return [float(c[0]), float(c[1]), float(c[2])]


## A part's metal and roughness by its material's name - the same rules as the game (Stage3D.surface_look): [metal, rough].
static func surface(name: String) -> Array:
	var n := name.to_lower()
	for k in ["bone", "hide", "wing", "skin", "crest"]:
		if k in n:
			return [0.0, 0.7]
	for k in ["gold", "bronze", "gun", "trim"]:
		if k in n:
			return [0.9, 0.28]
	if "armor" in n or "armour" in n or "horn" in n or "blade" in n:
		return [0.55, 0.32]
	if "grey" in n or "red" in n or "navy" in n or "blue" in n:
		return [0.45, 0.38]
	if "joint" in n or "cable" in n or "claw" in n or "boot" in n:
		return [0.2, 0.6]
	for k in ["leather", "coat", "cape", "hat", "cloth", "quiver", "haft"]:
		if k in n:
			return [0.0, 0.75]
	return [0.4, 0.45]


## A part's material (physically based as the game draws it; shade / hi / tint are recorded, unused now): its name.
func mat_toon(name: String, color, shade = 0.62, hi = 0.0, tint = [0.92, 0.9, 1.08], o := {}) -> String:
	var a := _kw(["shade", 0.62, "hi", 0.0, "tint", [0.92, 0.9, 1.08]], [shade, hi, tint], o)
	MATS[name] = {"kind": "toon", "color": _rgb(color), "shade": a["shade"], "hi": a["hi"], "tint": _rgb(a["tint"])}
	return name


func mat_glow(name: String, color, strength = 1.6, o := {}) -> String:
	var a := _kw(["strength", 1.6], [strength], o)
	MATS[name] = {"kind": "glow", "color": _rgb(color), "strength": a["strength"]}
	return name


func mat_outline(name = "KIT_Ink", color = [0.012, 0.008, 0.02], o := {}) -> String:
	var a := _kw(["name", "KIT_Ink", "color", [0.012, 0.008, 0.02]], [name, color], o)
	MATS[a["name"]] = {"kind": "ink", "color": _rgb(a["color"])}
	return a["name"]


## model.json's "materials": the records of the materials named.
func material_table(names) -> Dictionary:
	var out := {}
	for n in names:
		if MATS.has(n):
			out[n] = MATS[n].duplicate(true)
	return out


# ---------------------------------------------------------------- parts

func obj(name: String):
	return OBJECTS.get(name)


## Parts made from now on hang on this bone.
func bone(name) -> void:
	_bone[0] = name


## Parts made from now on belong to this layer: merged into parts of their own ("HeadDetail", "ArmDetail.L" ...).
func layer(name := "") -> void:
	LAYER[0] = name


func mesh_object(name: String, bm, mats: Array, smooth = false, outline = 0.007, bevel = 0.0, auto = 40.0, recalc = true, o := {}):
	var a := _kw(["smooth", false, "outline", 0.007, "bevel", 0.0, "auto", 40.0, "recalc", true], [smooth, outline, bevel, auto, recalc], o)
	var k := 2
	var base := name
	while OBJECTS.has(name) or name == "Rig" or name == "Root":
		name = "%s.%d" % [base, k]
		k += 1
	if a["recalc"]:
		bm.recalc_face_normals()
	bm.set_smooth(a["smooth"])
	bm.mats = PackedStringArray()
	for m in mats:
		if M.has(m):
			bm.mats.append(M[m])
		else:
			push_error("kit: no material %s (%s)" % [m, name])
			bm.mats.append(str(m))
	var ob := Part.new()
	ob.name = name
	ob.mesh = bm
	ob.bone = _bone[0]
	ob.layer = LAYER[0]
	if a["bevel"] > 0:
		ob.mods.append({"type": "bevel", "width": a["bevel"], "segments": 2, "angle": 35.0})
	OBJECTS[name] = ob
	PARTS.append([ob, _bone[0]])
	return ob


## A rotation from degrees (Euler XYZ: Rz * Ry * Rx).
static func rot(rx := 0.0, ry := 0.0, rz := 0.0) -> Basis:
	return Basis(Vector3(0, 0, 1), deg_to_rad(rz)) * Basis(Vector3(0, 1, 0), deg_to_rad(ry)) * Basis(Vector3(1, 0, 0), deg_to_rad(rx))


## A box (x, y, z) centred at loc. taper = (x, y) scale of the top face (or ((x, y) bottom, (x, y) top)); shear = (x, y)
## shift of the top; r: a rotation (rot()).
func box(name: String, size, loc, mat = "armor", r = null, taper = null, shear = null, bevel = 0.012, outline = 0.007, o := {}):
	var a := _kw(["mat", "armor", "r", null, "taper", null, "shear", null, "bevel", 0.012, "outline", 0.007],
		[mat, r, taper, shear, bevel, outline], o)
	var sz := _v3(size)
	var tp = a["taper"]
	var pair: bool = tp != null and (tp[0] is Array or tp[0] is Vector2)
	var sh = a["shear"]
	var bm = poly()
	bm.create_cube(1.0)
	for i in bm.v.size():
		var c: Vector3 = bm.v[i]
		var top := c.z > 0
		if tp != null:
			var t = (tp[1 if top else 0]) if pair else tp
			if top or pair:
				c.x *= t[0]
				c.y *= t[1]
		c *= sz
		if sh != null and top:
			c.x += sh[0]
			c.y += sh[1]
		bm.v[i] = c
	bm.transform(Transform3D(a["r"] if a["r"] != null else Basis.IDENTITY, _v3(loc)))
	return mesh_object(name, bm, [a["mat"]], {"bevel": a["bevel"], "outline": a["outline"]})


## A superellipse ring (half-sizes a along X, b along Y; n = 2 round .. 6 boxy).
static func _se(a: float, b: float, n: float, seg: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in seg:
		var th := TAU * i / seg
		var c := cos(th)
		var s := sin(th)
		pts.append(Vector2(a * pow(absf(c), 2.0 / n) * (1.0 if c >= 0 else -1.0), b * pow(absf(s), 2.0 / n) * (1.0 if s >= 0 else -1.0)))
	return pts


## mathutils' Vector.orthogonal().
static func orthogonal(x: Vector3) -> Vector3:
	var ax := absf(x.x)
	var ay := absf(x.y)
	var az := absf(x.z)
	var axis := (0 if ax > az else 2) if ax > ay else (1 if ay > az else 2)
	match axis:
		0:
			return Vector3(-x.y - x.z, x.x, x.x)
		1:
			return Vector3(x.y, -x.x - x.z, x.y)
	return Vector3(x.z, x.z, -x.x - x.y)


## A rotation whose Y axis is `y` and whose Z axis is `hint`, squared up to it.
static func frame(y, hint) -> Basis:
	var yy := _v3(y).normalized()
	var h := _v3(hint)
	var z := h - yy * h.dot(yy)
	if z.length() < 1e-6:
		z = orthogonal(yy)
	z = z.normalized()
	var x := yy.cross(z).normalized()
	return Basis(x, yy, z)


## A shape lofted from p1 to p2 through sections [t, a, b(, n(, dx, dy))]: at t (0..1 along the axis) a superellipse of
## half-width a (side to side) and half-depth b (front to back; +dy = toward `front`), shifted (dx, dy). cap: rounds the
## two ends (0..1).
func loft(name: String, p1, p2, secs: Array, mat = "armor", front = Vector3(0, -1, 0), seg = 20, n = 2.6, outline = 0.007,
		smooth = true, cap = 0.0, o := {}):
	var a := _kw(["mat", "armor", "front", Vector3(0, -1, 0), "seg", 20, "n", 2.6, "outline", 0.007, "smooth", true, "cap", 0.0],
		[mat, front, seg, n, outline, smooth, cap], o)
	var q1 := _v3(p1)
	var q2 := _v3(p2)
	var fv := _v3(a["front"])
	var fr := frame(q2 - q1, fv)
	var L := (q2 - q1).length()
	var nd: float = a["n"]
	var sg: int = a["seg"]
	var bm = poly()
	var ss: Array = []
	for s in secs:
		ss.append(Array(s))
	var given := [q1, q2, ss.duplicate(true), fv, nd]
	var cp: float = a["cap"]
	if cp > 0:
		var s0: Array = ss[0]
		var s1: Array = ss[ss.size() - 1]
		var d := cp * minf(s0[1], s0[2]) / L
		ss.push_front([s0[0] - d * 0.6, s0[1] * 0.55, s0[2] * 0.55] + s0.slice(3))
		d = cp * minf(s1[1], s1[2]) / L
		ss.append([s1[0] + d * 0.6, s1[1] * 0.55, s1[2] * 0.55] + s1.slice(3))
	var nr := ss.size()
	for s in ss:
		var t: float = s[0]
		var nn: float = s[3] if s.size() > 3 and _truthy(s[3]) else nd
		var dx: float = s[4] if s.size() > 4 and s[4] != null else 0.0
		var dy: float = s[5] if s.size() > 5 and s[5] != null else 0.0
		for p in _se(s[1], s[2], nn, sg):
			bm.v.append(q1 + fr * Vector3(p.x + dx, t * L, p.y + dy))
	for k in nr - 1:
		for i in sg:
			var i2 := (i + 1) % sg
			bm.add_face(PackedInt32Array([k * sg + i, k * sg + i2, (k + 1) * sg + i2, (k + 1) * sg + i]))
	var c0 := PackedInt32Array()
	var c1 := PackedInt32Array()
	for i in sg:
		c0.append(sg - 1 - i)
		c1.append((nr - 1) * sg + i)
	bm.add_face(c0)
	bm.add_face(c1)
	var ob = mesh_object(name, bm, [a["mat"]], {"smooth": a["smooth"], "outline": a["outline"]})
	LOFTS[ob.name] = given
	return ob


# ---------------------------------------------------------------- detail laid on the parts

## The loft called `name` - the left one (sx > 0: made first) or the right one (made second: "name.2").
func lofted(name: String, sx := 1.0) -> Array:
	return LOFTS[name if sx > 0 else name + ".2"]


static func _g(s: Array, i: int, dflt: float) -> float:
	return float(s[i]) if s.size() > i and _truthy(s[i]) else dflt


static func _at(lf: Array, fr: Basis, L: float, tt: float, ang: float) -> Vector3:
	var p1: Vector3 = lf[0]
	var secs: Array = lf[2]
	var n0: float = lf[4]
	tt = maxf(float(secs[0][0]), minf(float(secs[secs.size() - 1][0]), tt))
	var k := 0
	while k < secs.size() - 2 and tt > float(secs[k + 1][0]):
		k += 1
	var s0: Array = secs[k]
	var s1: Array = secs[k + 1]
	var f := (tt - float(s0[0])) / maxf(float(s1[0]) - float(s0[0]), 1e-9)
	var ra := float(s0[1]) + (float(s1[1]) - float(s0[1])) * f
	var rb := float(s0[2]) + (float(s1[2]) - float(s0[2])) * f
	var nn := _g(s0, 3, n0) + (_g(s1, 3, n0) - _g(s0, 3, n0)) * f
	var dx := _g(s0, 4, 0.0) + (_g(s1, 4, 0.0) - _g(s0, 4, 0.0)) * f
	var dy := _g(s0, 5, 0.0) + (_g(s1, 5, 0.0) - _g(s0, 5, 0.0)) * f
	var c := cos(ang)
	var sn := sin(ang)
	var r := pow(pow(absf(c / ra), nn) + pow(absf(sn / rb), nn), -1.0 / nn)
	return p1 + fr * Vector3(dx + r * c, tt * L, dy + r * sn)


## Where the loft `lf` (LOFTS' entry) has its surface at t (0..1 along its axis) in the direction d (world, out from its
## axis): [the point, the normal there].
static func surf(lf: Array, t: float, d) -> Array:
	var p1: Vector3 = lf[0]
	var p2: Vector3 = lf[1]
	var secs: Array = lf[2]
	var fr := frame(p2 - p1, lf[3])
	var L := (p2 - p1).length()
	var dl := fr.inverse() * _v3(d)
	var th := atan2(dl.z, dl.x)
	var p := _at(lf, fr, L, t, th)
	var e := 1e-3
	var du := _at(lf, fr, L, t, th + e) - _at(lf, fr, L, t, th - e)
	var dv := _at(lf, fr, L, minf(t + e, float(secs[secs.size() - 1][0])), th) - _at(lf, fr, L, maxf(t - e, float(secs[0][0])), th)
	var nrm := du.cross(dv)
	var out := fr * Vector3(cos(th), 0.0, sin(th))
	if nrm.length() < 1e-12:
		nrm = out
	nrm = nrm.normalized()
	if nrm.dot(out) < 0:
		nrm = -nrm
	return [p, nrm]


## A direction round the character (degrees): 0 its front, 90 its outer side (sx: +1 left, -1 right), 180 behind.
static func way(c: float, sx := 1.0) -> Vector3:
	var a := deg_to_rad(c)
	return Vector3(sin(a) * sx, -cos(a), 0.0)


## An armour plate laid on the loft `lf`: from t0 to t1 along it, from c0 to c1 round it (way()'s degrees), `proud` of
## its surface and `thick`; its edge chamfered `bevel` wide (kept sharp where it meets the plate's face), its corners cut
## (cut: that share of its length and width). No underside: the wall goes down into the part.
func shell(name: String, lf: Array, t0: float, t1: float, c0: float, c1: float, sx = 1.0, proud = 0.002, thick = 0.006,
		bevel = 0.003, mat = "armor", nu = 6, nv = 4, cut = 0.0, sink = 0.004, o := {}):
	var a := _kw(["sx", 1.0, "proud", 0.002, "thick", 0.006, "bevel", 0.003, "mat", "armor", "nu", 6, "nv", 4, "cut", 0.0, "sink", 0.004],
		[sx, proud, thick, bevel, mat, nu, nv, cut, sink], o)
	var nu_: int = a["nu"]
	var nv_: int = a["nv"]
	var ct: float = a["cut"]
	var sxx: float = a["sx"]
	var bv: float = a["bevel"]
	var us: Array = []
	var vs: Array = []
	for i in nu_ + 1:
		us.append(float(i) / nu_)
	for j in nv_ + 1:
		vs.append(float(j) / nv_)
	if ct > 0:
		us = [0.0, ct]
		for i in range(1, nu_ - 2):
			us.append(ct + (1 - 2 * ct) * i / (nu_ - 2))
		us += [1 - ct, 1.0]
		vs = [0.0, ct]
		for j in range(1, nv_ - 2):
			vs.append(ct + (1 - 2 * ct) * j / (nv_ - 2))
		vs += [1 - ct, 1.0]
	var h: float = a["proud"] + a["thick"]
	var bm = poly()
	var grid := {}
	var nrm := {}
	for i in us.size():
		for j in vs.size():
			if ct > 0 and (i == 0 or i == nu_) and (j == 0 or j == nv_):
				continue
			var pn := surf(lf, t0 + (t1 - t0) * vs[j], way(c0 + (c1 - c0) * us[i], sxx))
			grid[Vector2i(i, j)] = bm.add_vert(pn[0] + pn[1] * h)
			nrm[Vector2i(i, j)] = pn[1]
	for i in nu_:
		for j in nv_:
			var q := PackedInt32Array()
			for kk in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
				if grid.has(kk):
					q.append(grid[kk])
			bm.add_face(q)
	var loop: Array = []
	for i in nu_ + 1:
		loop.append(Vector2i(i, 0))
	for j in range(1, nv_ + 1):
		loop.append(Vector2i(nu_, j))
	for i in range(nu_ - 1, -1, -1):
		loop.append(Vector2i(i, nv_))
	for j in range(nv_ - 1, 0, -1):
		loop.append(Vector2i(0, j))
	loop = loop.filter(func(kk): return grid.has(kk))
	var mid := Vector3()
	for kk in loop:
		mid += bm.v[grid[kk]]
	mid /= loop.size()
	var ring_b := PackedInt32Array()
	var ring_c := PackedInt32Array()
	var m := loop.size()
	for q in m:
		var kk: Vector2i = loop[q]
		var pa: Vector3 = bm.v[grid[loop[(q - 1 + m) % m]]]
		var pb: Vector3 = bm.v[grid[loop[(q + 1) % m]]]
		var n: Vector3 = nrm[kk]
		var ov := (pb - pa).cross(n)
		ov = (ov - n * ov.dot(n)).normalized()
		var gp: Vector3 = bm.v[grid[kk]]
		if ov.dot(gp - mid) < 0:
			ov = -ov
		ring_b.append(bm.add_vert(gp + ov * bv - n * bv))
		ring_c.append(bm.add_vert(gp + ov * bv - n * (h + a["sink"])))
	for q in m:
		var r := (q + 1) % m
		var g0: int = grid[loop[q]]
		var g1: int = grid[loop[r]]
		bm.add_face(PackedInt32Array([g0, g1, ring_b[r], ring_b[q]]))
		bm.add_face(PackedInt32Array([ring_b[q], ring_b[r], ring_c[r], ring_c[q]]))
		bm.sharp[PolyMesh.ek(g0, g1)] = true
	var c_in := Vector3()
	for x in ring_c:
		c_in += bm.v[x]
	c_in /= m
	var inside := (mid + c_in) * 0.5
	for i in bm.f.size():
		if bm.face_normal(i).dot(bm.face_center(i) - inside) < 0:
			bm.reverse_face(i)
	return mesh_object(name, bm, [a["mat"]], {"smooth": true, "outline": 0.0, "recalc": false})


## A fastener's head on a surface: at `at`, standing h out along `normal`.
func bolt(name: String, at, normal, r = 0.006, h = 0.004, mat = "grey", seg = 6, o := {}):
	var a := _kw(["r", 0.006, "h", 0.004, "mat", "grey", "seg", 6], [r, h, mat, seg], o)
	var n := _v3(normal).normalized()
	return tube(name, _v3(at) - n * 0.003, _v3(at) + n * a["h"], a["r"], a["r"] * 0.86, {"mat": a["mat"], "seg": a["seg"], "outline": 0.0, "smooth": false})


## Fasteners on a loft: at each (t, c) of spots (lift: on a plate that high over it).
func bolts(name: String, lf: Array, spots: Array, sx = 1.0, r = 0.006, h = 0.004, mat = "grey", lift = 0.0, o := {}) -> void:
	var a := _kw(["sx", 1.0, "r", 0.006, "h", 0.004, "mat", "grey", "lift", 0.0], [sx, r, h, mat, lift], o)
	for sp in spots:
		var pn := surf(lf, sp[0], way(sp[1], a["sx"]))
		bolt(name, pn[0] + pn[1] * a["lift"], pn[1], a["r"], a["h"], a["mat"])


## A ribbed rubber gaiter from p1 to p2: an ellipse (a side to side, b front to back) swelling `ribs` times.
func bellows(name: String, p1, p2, a: float, b: float, ribs = 4, depth = 0.006, mat = "joint", seg = 12, o := {}):
	var k := _kw(["ribs", 4, "depth", 0.006, "mat", "joint", "seg", 12], [ribs, depth, mat, seg], o)
	var secs: Array = []
	var rb: int = k["ribs"]
	for i in 2 * rb + 1:
		var d: float = k["depth"] if i % 2 else 0.0
		secs.append([i / (2.0 * rb), a + d, b + d, 2])
	return loft(name, p1, p2, secs, {"mat": k["mat"], "seg": k["seg"], "outline": 0.0})


## A grille: a dark recess w x h at `at` facing `normal`, slats across it.
func vent(name: String, at, normal, up, w: float, h: float, slats = 3, deep = 0.004, frame_mat = "joint", slat_mat = "grey", o := {}) -> void:
	var a := _kw(["slats", 3, "deep", 0.004, "frame_mat", "joint", "slat_mat", "grey"], [slats, deep, frame_mat, slat_mat], o)
	var n := _v3(normal).normalized()
	var fr := frame(n, up)
	var upv := fr * Vector3(0, 0, 1)
	var hw := w * 0.5
	var hh := h * 0.5
	var dp: float = a["deep"]
	plate(name, [[-hw, -hh], [hw, -hh], [hw, hh], [-hw, hh]], _v3(at), n, {"up": up, "thick": dp, "mat": a["frame_mat"], "outline": 0.0})
	var ns: int = a["slats"]
	var sh := h / ns
	for k in ns:
		var c := _v3(at) + upv * (-hh + sh * (k + 0.5)) + n * (dp * 0.5)
		plate(name + "Slat", [[-hw * 0.9, -sh * 0.28], [hw * 0.9, -sh * 0.28], [hw * 0.9, sh * 0.28], [-hw * 0.9, sh * 0.28]], c,
			(n + upv * 0.5).normalized(), {"up": up, "thick": dp, "mat": a["slat_mat"], "outline": 0.0})


## An actuator from a to b (both on one bone): its cylinder, a collar, the polished rod, an eye at each end (pins `across`).
func piston(name: String, a, b, r = 0.011, across = Vector3(1, 0, 0), body = "gun", rod = "grey", eye = "joint", split = 0.55, o := {}) -> void:
	var k := _kw(["r", 0.011, "across", Vector3(1, 0, 0), "body", "gun", "rod", "grey", "eye", "joint", "split", 0.55],
		[r, across, body, rod, eye, split], o)
	var pa := _v3(a)
	var pb := _v3(b)
	var rr: float = k["r"]
	var m: Vector3 = pa + (pb - pa) * k["split"]
	var x := _v3(k["across"]).normalized()
	var d := (pb - pa).normalized()
	tube(name, pa, m, rr, {"mat": k["body"], "seg": 10, "outline": 0.0})
	tube(name + "Collar", m - d * rr * 0.6, m + d * rr * 0.5, rr * 1.25, {"mat": k["rod"], "seg": 10, "outline": 0.0})
	tube(name + "Rod", m, pb, rr * 0.5, {"mat": k["rod"], "seg": 8, "outline": 0.0})
	for e in [pa, pb]:
		tube(name + "Eye", e - x * rr * 1.3, e + x * rr * 1.3, rr * 1.15, {"mat": k["eye"], "seg": 8, "outline": 0.0})


func tube(name: String, p1, p2, r1: float, r2 = null, mat = "joint", seg = 12, outline = 0.006, smooth = true, o := {}):
	var a := _kw(["r2", null, "mat", "joint", "seg", 12, "outline", 0.006, "smooth", true], [r2, mat, seg, outline, smooth], o)
	var rr2: float = r1 if a["r2"] == null else a["r2"]
	return loft(name, p1, p2, [[0, r1, r1, 2], [1, rr2, rr2, 2]], {"mat": a["mat"], "seg": a["seg"], "outline": a["outline"], "smooth": a["smooth"]})


func ball(name: String, loc, r: float, mat = "joint", scale = Vector3(1, 1, 1), seg = 14, outline = 0.006, o := {}):
	var a := _kw(["mat", "joint", "scale", Vector3(1, 1, 1), "seg", 14, "outline", 0.006], [mat, scale, seg, outline], o)
	var bm = poly()
	var sg: int = a["seg"]
	bm.create_uvsphere(sg, sg / 2, r)
	bm.scale(_v3(a["scale"]))
	bm.translate(_v3(loc))
	return mesh_object(name, bm, [a["mat"]], {"smooth": true, "outline": a["outline"]})


## A flat panel: the polygon pts (2D: x across, y up, m) laid at `at`, facing `normal`, `thick` deep (sunk half in).
func plate(name: String, pts: Array, at, normal, up = Vector3(0, 0, 1), thick = 0.012, mat = "red", outline = 0.004, bevel = 0.0, o := {}):
	var a := _kw(["up", Vector3(0, 0, 1), "thick", 0.012, "mat", "red", "outline", 0.004, "bevel", 0.0], [up, thick, mat, outline, bevel], o)
	var nrm := _v3(normal).normalized()
	var fr := frame(nrm, a["up"])
	var bm = poly()
	var at3 := _v3(at)
	var th: float = a["thick"]
	var k := pts.size()
	for p in pts:
		bm.v.append(at3 + fr * Vector3(p[0], th * 0.5, p[1]))
	for p in pts:
		bm.v.append(at3 + fr * Vector3(p[0], -th * 0.5, p[1]))
	var top := PackedInt32Array()
	var bot := PackedInt32Array()
	for i in k:
		top.append(i)
		bot.append(2 * k - 1 - i)
	bm.add_face(top)
	bm.add_face(bot)
	for i in k:
		bm.add_face(PackedInt32Array([i, k + i, k + (i + 1) % k, (i + 1) % k]))
	return mesh_object(name, bm, [a["mat"]], {"outline": a["outline"], "bevel": a["bevel"]})


## Calls fn(sx, suffix) for the left (+1, ".L") and the right (-1, ".R").
func mirror(fn: Callable) -> void:
	fn.call(1.0, ".L")
	fn.call(-1.0, ".R")


# ---------------------------------------------------------------- decals

## A coloured panel laid ON a part: the polygon pts (x across, y up; m) held over `at` facing `normal`, pressed onto
## the part `target` along the normal (baked by bake_decals()), `thick` proud of it.
func decal(name: String, pts: Array, at, normal, target, mat = "red", up = Vector3(0, 0, 1), offset = 0.004, thick = 0.008,
		outline = 0.0035, cuts = 3, o := {}):
	var a := _kw(["mat", "red", "up", Vector3(0, 0, 1), "offset", 0.004, "thick", 0.008, "outline", 0.0035, "cuts", 3],
		[mat, up, offset, thick, outline, cuts], o)
	var nrm := _v3(normal).normalized()
	var at3 := _v3(at) + nrm * 0.12
	var fr := frame(nrm, a["up"])
	var bm = poly()
	var face := PackedInt32Array()
	for p in pts:
		face.append(bm.add_vert(Vector3(p[0], 0.0, p[1])))
	bm.add_face(face)
	bm.triangulate()
	for _i in int(a["cuts"]):
		bm.subdivide_edges()
	bm.triangulate()
	var ob = mesh_object(name, bm, [a["mat"]], {"outline": 0.0})
	ob.xf = Transform3D(fr, at3)
	ob.mods.append({"type": "wrap", "target": target, "offset": a["offset"]})
	DECALS.append([ob, a["thick"], a["outline"]])
	return ob


## Presses the decals onto their parts for good (run before rig_parts()).
func bake_decals() -> void:
	for d in DECALS:
		var ob: Part = d[0]
		var m = ob.mesh.copy()
		var wrap: Dictionary = {}
		for md in ob.mods:
			if md["type"] == "wrap":
				wrap = md
		if not wrap.is_empty():
			var missed: PackedInt32Array = m.shrinkwrap_project(ob.xf, Vector3(0, 1, 0), wrap["target"].world(), wrap["offset"])
			if not missed.is_empty():
				m.delete_verts(missed)
		m.transform(ob.xf)
		ob.mesh = m
		ob.mods = []
		ob.xf = Transform3D.IDENTITY
		m.set_smooth(true)
		ob.mods.append({"type": "solidify", "thick": d[1], "offset": 0.0})
		ob.touched()
	DECALS.clear()


func clear() -> void:
	PARTS.clear()
	OBJECTS.clear()
	DECALS.clear()
	LOFTS.clear()
	LAYER[0] = ""
	_bone[0] = null
	_SAMPLES.clear()


# ---------------------------------------------------------------- the main parts

## Every part made so far onto its bone (rigid). (The geometry stays where it is: Blender kept its place.)
func rig_parts() -> void:
	for pr in PARTS:
		pr[0].rigged = true
	PARTS.clear()


const REGIONS := {
	"Head": ["head"],
	"Torso": ["pelvis", "spine", "chest"],
	"Arm.L": ["pauldron.L", "upper.L", "fore.L", "hand.L", "fingers.L"],
	"Arm.R": ["pauldron.R", "upper.R", "fore.R", "hand.R", "fingers.R"],
	"Leg.L": ["thigh.L", "shin.L", "foot.L"],
	"Leg.R": ["thigh.R", "shin.R", "foot.R"],
	"Rifle": ["gun"],
}
## Parts made into a main part of their own, by the start of their names (whatever their bone).
const OWN_REGIONS := ["Holster"]


## Joins every rigid part into the REGIONS' meshes (their modifiers applied, each part's vertices held by its own bone
## - a vertex group at 1.0), a layer's parts into parts of their own ("HeadDetail", "ArmDetail.L"); the chains' cloth
## skinned along them. Returns the merged parts (also k.obj(region)).
func merge_parts() -> Array:
	var region_of := {}
	for reg in REGIONS:
		for b in REGIONS[reg]:
			region_of[b] = reg
	var pieces := {}
	for name in OBJECTS.keys():
		var ob: Part = OBJECTS[name]
		if not ob.rigged or ob.bone == null:
			continue
		var me = ob.world()
		if me == ob.mesh:
			me = me.copy()
		me.set_group(str(ob.bone), 1.0)
		var reg: String = region_of.get(ob.bone, "Rifle" if GUN_FOLD.has(ob.bone) else "Coat")
		for own in OWN_REGIONS:
			if ob.name.begins_with(own):
				reg = own
		if SPLIT[0]:   # (Morpheas: whose part each vertex is, kept through what's done to the merge - split_parts)
			var rg := reg
			var up = ob.bone
			while rg == "Coat" and PARENT.get(up) != null:   # (a finger's, a tail's bone: the region it hangs from)
				up = PARENT[up]
				rg = region_of.get(up, "Coat")
			me.set_group(TAG + part_key("Weapon" if rg == "Rifle" else rg, str(ob.name)), 1.0)
		var lay := ob.layer
		if lay != "":
			reg = (reg.substr(0, reg.length() - 2) + lay + reg.right(2)) if (reg.ends_with(".L") or reg.ends_with(".R")) else reg + lay
		if not pieces.has(reg):
			pieces[reg] = []
		pieces[reg].append(me)
		OBJECTS.erase(name)
	var made: Array = []
	for reg in pieces:
		var obs: Array = pieces[reg]
		var j = obs[0]
		for i in range(1, obs.size()):
			j.append(obs[i])
		var part := Part.new()
		part.name = reg
		part.mesh = j
		part.rigged = true
		OBJECTS[reg] = part
		made.append(part)
	skin_chains(made)
	_SAMPLES.clear()
	return made


# ---------------------------------------------------------------- in parts (Morpheas)
# (the user, 2026-12-22: a character opens in Morpheas as many objects, each made ECurves only when it's edited; the game
# keeps its merged meshes. A part: the kit's pieces of one region named alike by their first word - "Head#Eye", "Leg.L#Knee".)

const TAG := "@"
var SPLIT := [false]      # (set before merge_parts: the merge remembers its parts)


static func part_key(region: String, name: String) -> String:
	var word := name.get_slice(".", 0)
	for i in range(1, word.length()):
		if word[i] != word[i].to_lower():
			word = word.substr(0, i)
			break
	return region + "#" + word


## The merged parts `made` taken apart again (merge_parts with SPLIT on): {part key: its mesh}, the tags taken off both.
func split_parts(made: Array) -> Dictionary:
	var out := {}
	for part in made:
		var me = part.mesh
		var tags: Array = me.groups.keys().filter(func(g): return str(g).begins_with(TAG))
		var of := PackedInt32Array()   # (each vertex's tag)
		of.resize(me.v.size())
		for ti in tags.size():
			var w: PackedFloat32Array = me.groups[tags[ti]]
			for i in w.size():
				if w[i] > 0.5:
					of[i] = ti
			me.groups.erase(tags[ti])
		for ti in tags.size():
			var m = poly()
			var at := {}
			var verts := PackedInt32Array()
			for i in of.size():
				if of[i] == ti:
					at[i] = verts.size()
					verts.append(i)
					m.v.append(me.v[i])
			m.mats = me.mats.duplicate()
			for i in me.f.size():
				var q: PackedInt32Array = me.f[i]
				if q.is_empty() or of[q[0]] != ti:
					continue
				var nq := PackedInt32Array()
				for j in q:
					nq.append(at[j])
				m.f.append(nq)
				m.fm.append(me.fm[i])
				m.fs.append(me.fs[i])
			for key in me.sharp:
				var a := int(key >> 32)
				var b := int(key & 0xFFFFFFFF)
				if at.has(a) and at.has(b):
					m.sharp[m.ek(at[a], at[b])] = true
			for g in me.groups:
				var w: PackedFloat32Array = me.groups[g]
				var nw := PackedFloat32Array()
				var any := false
				for i in verts:
					nw.append(w[i])
					any = any or w[i] > 0.0
				if any:
					m.groups[g] = nw
			var k := str(tags[ti]).trim_prefix(TAG)
			if m.f.is_empty():
				continue
			if out.has(k):
				out[k].append(m)
			else:
				out[k] = m
	return out


## build.py's export split: the merged parts as the model's meshes - "Body" (the body's parts), "Detail" (the layers'
## parts: names with "Detail"; null if none), and each gear's (gear: {id: [bone prefixes]} - a part all of whose bones
## are a prefix or under it: "gun" takes "gun", "gun.*").
func export_meshes(made: Array, gear: Dictionary = {}) -> Dictionary:
	var body: Array = []
	var layered: Array = []
	var gp := {}
	for g in gear:
		gp[g] = []
	for part in made:
		var gid = null
		var names: Array = part.mesh.groups.keys()
		for g in gear:
			var all := not names.is_empty()
			for n in names:
				var hit := false
				for pre in gear[g]:
					if n == pre or n.begins_with(pre + "."):
						hit = true
				if not hit:
					all = false
					break
			if all:
				gid = g
				break
		if gid != null and not ("Detail" in part.name):
			gp[gid].append(part)
		elif "Detail" in part.name:
			layered.append(part)
		else:
			body.append(part)
	var out := {"Body": _joined(body), "Detail": _joined(layered) if not layered.is_empty() else null, "gear": {}}
	for g in gp:
		if not gp[g].is_empty():
			out["gear"][g] = _joined(gp[g])
	return out


func _joined(parts: Array):
	var m = poly()
	for p in parts:
		m.append(p.mesh)
	return m


# ---------------------------------------------------------------- cloth chains (coat tails)

const CHAIN_BLEND := 0.3
const CHAIN_CUT := 0.045
const CLOTH_PART := "Coat"


## {root: [its segments' bone names, from the top]} of the skin's extra bones (kit.chains()).
func _chains() -> Dictionary:
	var out := {}
	for name in EXTRA:
		var k := 2
		var names := [name]
		while EXTRA.has("%s.%d" % [name, k]):
			names.append("%s.%d" % [name, k])
			k += 1
		if names.size() > 1:
			out[name] = names
	return out


## Each segment's weight for a point s (m) down a chain of `lengths`: smooth across the joints (kit.chain_weights()).
static func _chain_weights(s: float, lengths: Array) -> Array:
	var w: Array = []
	w.resize(lengths.size())
	w.fill(0.0)
	var j := 0.0
	var lo := 1.0
	for k in lengths.size() - 1:
		j += lengths[k]
		var b: float = CHAIN_BLEND * minf(lengths[k], lengths[k + 1])
		var t := clampf((s - (j - b)) / (2 * b), 0.0, 1.0)
		t = t * t * (3 - 2 * t)
		w[k] = lo * (1.0 - t)
		lo *= t
	w[w.size() - 1] = lo
	return w


## The chains' cloth (made on its root bone) skinned along its segments, by each vertex's place at rest.
func skin_chains(made: Array) -> void:
	var ch := _chains()
	if ch.is_empty():
		return
	for part in made:
		_cut_chains(part, ch)
		var me = part.mesh
		for root in ch:
			if not me.groups.has(root):
				continue
			var names: Array = ch[root]
			var gw: PackedFloat32Array = me.groups[root]
			var rest: Transform3D = REST.get(root, Transform3D.IDENTITY)
			var head := rest.origin
			var d := rest.basis.y
			var lengths: Array = []
			for n in names:
				var e = EXTRA[n]
				lengths.append(float(e[4]) if e is Array else float(e["length"]))
			# (each vertex's weights first, then each bone's array taken out of the mesh once, filled and put back:
			# a packed array written while the mesh still holds it would be copied at every write)
			var nn := names.size()
			var at := PackedInt32Array()
			var wsall := PackedFloat32Array()
			for i in me.v.size():
				if gw[i] <= 0.5:
					continue
				at.append(i)
				wsall.append_array(PackedFloat32Array(_chain_weights((me.v[i] - head).dot(d), lengths)))
			for k in nn:
				var n: String = names[k]
				if not me.groups.has(n):
					me.set_group(n, 0.0)
				var a: PackedFloat32Array = me.groups[n]
				me.groups[n] = PackedFloat32Array()
				for j in at.size():
					var x := wsall[j * nn + k]
					a[at[j]] = x if x > 1e-4 else 0.0
				me.groups[n] = a


## The part's cloth on the chains cut across (level cuts at rest: its shape kept).
func _cut_chains(part, ch: Dictionary) -> void:
	var me = part.mesh
	var zs := PackedFloat32Array()
	for r in ch:
		if not me.groups.has(r):
			continue
		var w: PackedFloat32Array = me.groups[r]
		for i in me.v.size():
			if w[i] > 0.5:
				zs.append(me.v[i].z)
	if zs.is_empty():
		return
	var zmax := zs[0]
	var zmin := zs[0]
	for z in zs:
		zmax = maxf(zmax, z)
		zmin = minf(zmin, z)
	var z := zmax - CHAIN_CUT
	while z > zmin:
		me.bisect_plane(Vector3(0, 0, z), Vector3(0, 0, 1), 1e-5)
		z -= CHAIN_CUT


## Points of the chain's cloth at rest (armature space; at most ~1500) and their weights on its segments:
## [PackedVector3Array points, PackedFloat32Array weights (row-major: a row of names.size() a point, summing to 1)].
func _chain_samples(root: String, names: Array) -> Array:
	var key := root + "|" + ",".join(names)
	if _SAMPLES.has(key):
		return _SAMPLES[key]
	var part = obj(CLOTH_PART)
	var pts := PackedVector3Array()
	var ws := PackedFloat32Array()
	if part != null:
		var me = part.mesh
		var arrs: Array = []
		for n in names:
			arrs.append(me.groups.get(n, PackedFloat32Array()))
		var rows: Array = []
		for i in me.v.size():
			var w := PackedFloat32Array()
			var s := 0.0
			for a in arrs:
				var x: float = (a as PackedFloat32Array)[i] if (a as PackedFloat32Array).size() > i else 0.0
				w.append(x)
				s += x
			if s > 0.5:
				for k in w.size():
					w[k] /= s
				rows.append([me.v[i], w])
		var step := maxi(1, rows.size() / 1500)
		for i in range(0, rows.size(), step):
			pts.append(rows[i][0])
			ws.append_array(rows[i][1])
	var out := [pts, ws]
	_SAMPLES[key] = out
	return out
