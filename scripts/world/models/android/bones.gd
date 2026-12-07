extends RefCounted
## The androids' skeleton (kit.py's skeleton constants, _rest_bones and build_rig, ported from Blender): the bones'
## rest table and their rest matrices, in Blender's space (Z up, the character faces -Y, its left +X, feet on z = 0,
## metres) - the space the whole port works in; to_godot() turns a result into the game's (x, z, -y).
##
## API (all static; no class_name - `const Bones := preload("res://scripts/world/models/android/bones.gd")`):
##   the constants         HIP_X, HIP_Z, THIGH, SHIN, ANKLE_Z, FOOT, PELVIS_Z, SPINE_Z, CHEST_Z, NECK_Z, HEAD_TOP,
##                         SHOULDER, UPPER, FORE, HAND, FPS
##   rest(extra, gun_fold, pod) -> {bone: {"parent": String ("" for none), "head": Vector3, "dir": Vector3,
##                         "hint": Vector3, "length": float}} - the body's bones, the rifle's folding pieces (a skin's
##                         GUN_FOLD), the hip compartment's (a skin's POD) and a skin's extra bones (EXTRA_BONES: the
##                         same dictionaries - chain() makes them), in kit.py's order
##   matrices(table) -> {bone: Transform3D}   REST: each bone's rest matrix (armature space) - exactly what Blender
##                         gave it: its head, the tail's direction as its Y axis, the hint squared up as its Z
##   parents(table) -> {bone: String}        PARENT ("" for a root)
##   order(table) -> PackedStringArray       the bones as the .glb has them: depth first, roots and each bone's
##                         children sorted by name (Skeleton3D's order)
##   chain(name, parent, head, lengths, d, hint) -> a cloth chain's EXTRA_BONES entries (kit.chain)
##   frame(y, hint) -> Basis    a rotation whose Y axis is y and Z axis the hint, squared up (kit.frame)
##   orthogonal(v) -> Vector3   mathutils' Vector.orthogonal()
##   thigh(p) / local(p)        kit._thigh / kit._local: (out, forward, down) in the thigh's axes; (left, forward, up)
##                         in a spine bone's
##   V(side, fwd, up)           kit.V: (to its left, forward, up) -> Blender's axes
##   TO_GODOT, to_godot(t)      the one conversion to the game's space: Blender (x, y, z) -> Godot (x, z, -y)
##
## Skin data the table reads (GDScript dictionaries):
##   EXTRA_BONES  {name: {"parent", "head": Vector3, "dir": Vector3, "hint": Vector3, "length"}} - or, as kit.gd has
##                 them, {name: [parent, head, dir, hint, length]} (entry() / as_array() turn one into the other)
##   GUN_FOLD     {name: {"pivot": Vector3, "parent"?: String, "moves": [{"span": [a, b], "slide"?: Vector3,
##                 "axis"?: Vector3, "angle"?: float}...]}} (or "span"/"slide"/"axis"/"angle" at the top: one move)
##   POD          {name: {"parent", "at": Vector3, "y": Vector3, "z": Vector3, "moves"?: [...]}} - (out, forward,
##                 down) from the right hip, its thigh's axes

const FPS := 30
const HIP_X := 0.105
const HIP_Z := 0.99
const THIGH := 0.45
const SHIN := 0.43
const ANKLE_Z := HIP_Z - THIGH - SHIN        # 0.11
const FOOT := 0.24                            # ankle -> toe tip (forward)
const PELVIS_Z := 0.97                        # the pelvis bone's head
const SPINE_Z := 1.10
const CHEST_Z := 1.26
const NECK_Z := 1.60
const HEAD_TOP := 1.90
const SHOULDER := Vector3(0.235, 0.0, 1.50)
const UPPER := 0.30
const FORE := 0.27
const HAND := 0.10

## Blender (x, y, z) -> Godot (x, z, -y): what the glTF export did (columns: where x, y, z go).
const TO_GODOT := Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0))


static func V(side: float, fwd: float, up: float) -> Vector3:
	return Vector3(side, -fwd, up)


static func thigh(p: Vector3) -> Vector3:
	return Vector3(p[0], p[2], p[1])


static func local(p: Vector3) -> Vector3:
	return Vector3(p[0], p[2], p[1])


static func orthogonal(v: Vector3) -> Vector3:
	var x := absf(v.x)
	var y := absf(v.y)
	var z := absf(v.z)
	var axis := (0 if x > z else 2) if x > y else (1 if y > z else 2)
	match axis:
		0:
			return Vector3(-v.y - v.z, v.x, v.x)
		1:
			return Vector3(v.y, -v.x - v.z, v.y)
	return Vector3(v.z, v.z, -v.x - v.y)


static func frame(y: Vector3, hint: Vector3) -> Basis:
	y = y.normalized()
	var z := hint - y * hint.dot(y)
	if z.length() < 1e-6:
		z = orthogonal(y)
	z = z.normalized()
	var x := y.cross(z).normalized()
	return Basis(x, y, z)


static func _b(parent: String, head: Vector3, d: Vector3, hint: Vector3, length: float) -> Dictionary:
	return {"parent": parent, "head": head, "dir": d, "hint": hint, "length": length}


static func rest(extra: Dictionary = {}, gun_fold: Dictionary = {}, pod: Dictionary = {}) -> Dictionary:
	var S := SHOULDER
	var b := {
		"pelvis": _b("", Vector3(0, 0, PELVIS_Z), Vector3(0, 0, 1), Vector3(0, -1, 0), SPINE_Z - PELVIS_Z),
		"spine": _b("pelvis", Vector3(0, 0, SPINE_Z), Vector3(0, 0, 1), Vector3(0, -1, 0), CHEST_Z - SPINE_Z),
		"chest": _b("spine", Vector3(0, 0, CHEST_Z), Vector3(0, 0, 1), Vector3(0, -1, 0), NECK_Z - CHEST_Z),
		"head": _b("chest", Vector3(0, 0, NECK_Z), Vector3(0, 0, 1), Vector3(0, -1, 0), HEAD_TOP - NECK_Z),
		"gun": _b("", Vector3(0, -0.4, 1.2), Vector3(0, -1, 0), Vector3(0, 0, 1), 0.3),
	}
	for side in [[1.0, ".L"], [-1.0, ".R"]]:
		var sx: float = side[0]
		var sf: String = side[1]
		var down := Vector3(0, 0, -1)
		var fw := Vector3(0, -1, 0)
		b["pauldron" + sf] = _b("chest", Vector3(S.x * sx, S.y, S.z), down, fw, 0.12)
		b["upper" + sf] = _b("chest", Vector3(S.x * sx, S.y, S.z), down, fw, UPPER)
		b["fore" + sf] = _b("upper" + sf, Vector3(S.x * sx, S.y, S.z - UPPER), down, fw, FORE)
		b["hand" + sf] = _b("fore" + sf, Vector3(S.x * sx, S.y, S.z - UPPER - FORE), down, fw, HAND * 0.55)
		b["fingers" + sf] = _b("hand" + sf, Vector3(S.x * sx, S.y, S.z - UPPER - FORE - HAND * 0.55), down, fw, HAND * 0.45)
		b["thigh" + sf] = _b("pelvis", Vector3(HIP_X * sx, 0, HIP_Z), down, fw, THIGH)
		b["shin" + sf] = _b("thigh" + sf, Vector3(HIP_X * sx, 0, HIP_Z - THIGH), down, fw, SHIN)
		b["foot" + sf] = _b("shin" + sf, Vector3(HIP_X * sx, 0, ANKLE_Z), Vector3(0, -1, 0), Vector3(0, 0, 1), FOOT)
	for name in gun_fold:          # (the rifle's folding pieces: on the gun bone, at their hinges, its axes)
		var f: Dictionary = gun_fold[name]
		var pv: Vector3 = _vec(f["pivot"])
		b[name] = _b(f.get("parent", "gun"), Vector3(-pv.x, -0.4 - pv.y, 1.2 + pv.z), Vector3(0, -1, 0), Vector3(0, 0, 1), 0.05)
	if not pod.is_empty():         # (the hip's compartment: its bones laid in the right thigh's axes at rest)
		var T := Transform3D(frame(Vector3(0, 0, -1), Vector3(0, -1, 0)), Vector3(-HIP_X, 0, HIP_Z))
		var R := T.basis
		for name in pod:
			var f: Dictionary = pod[name]
			b[name] = _b(f["parent"], T * thigh(_vec(f["at"])), R * thigh(_vec(f["y"])), R * thigh(_vec(f["z"])), 0.05)
	for name in extra:
		b[name] = entry(extra[name])
	return b


## An extra bone's entry as rest() has them - from a Dictionary or kit's [parent, head, dir, hint, length].
static func entry(e) -> Dictionary:
	if e is Array:
		return _b(str(e[0]) if e[0] != null else "", _vec(e[1]), _vec(e[2]), _vec(e[3]), float(e[4]))
	return _b(str(e["parent"]) if e["parent"] != null else "", _vec(e["head"]), _vec(e["dir"]), _vec(e["hint"]), float(e["length"]))


## ... and as kit.gd's EXTRA has them: [parent, head, dir, hint, length].
static func as_array(e) -> Array:
	var d := entry(e)
	return [d["parent"], d["head"], d["dir"], d["hint"], d["length"]]


static func _vec(x) -> Vector3:
	if x is Vector3:
		return x
	return Vector3(x[0], x[1], x[2])


static func matrices(table: Dictionary) -> Dictionary:
	var out := {}
	for name in table:
		var e: Dictionary = table[name]
		out[name] = Transform3D(frame(e["dir"], e["hint"]), e["head"])
	return out


static func parents(table: Dictionary) -> Dictionary:
	var out := {}
	for name in table:
		out[name] = table[name]["parent"]
	return out


static func order(table: Dictionary) -> PackedStringArray:
	var kids := {}
	var roots: Array = []
	for name in table:
		var p: String = table[name]["parent"]
		if p == "":
			roots.append(name)
		else:
			if not kids.has(p):
				kids[p] = []
			kids[p].append(name)
	var out := PackedStringArray()
	roots.sort()
	for r in roots:
		_walk(r, kids, out)
	return out


static func _walk(name: String, kids: Dictionary, out: PackedStringArray) -> void:
	out.append(name)
	var ks: Array = kids.get(name, [])
	ks.sort()
	for k in ks:
		_walk(k, kids, out)


static func chain(name: String, parent: String, head: Vector3, lengths: Array, d := Vector3(0, 0, -1),
		hint := Vector3(0, -1, 0)) -> Dictionary:
	var out := {}
	var h := head
	for k in lengths.size():
		var ln: float = lengths[k]
		out[name if k == 0 else "%s.%d" % [name, k + 1]] = _b(parent, h, d, hint, ln)
		h = h + d.normalized() * ln
	return out


static func to_godot(t: Transform3D) -> Transform3D:
	return Transform3D(TO_GODOT, Vector3.ZERO) * t
