extends RefCounted
## The plants as ECurve quad cages (track D5 - off till approved: nature_ec.gd's switch, Engine meta "nature_ec").
## A plant is still built by CosmosFlora's makers (the same random draws, the same arrays FloraLods and flora.gdshader
## read - per-corner colour, normal, sway, leaf / card codes, parts and entities) into FRec, a CosmosFlora.M that also
## records every face as a quad of a cage: the drawn mesh is that cage at level 0 (each quad two triangles - what
## ec_mesher makes of a level-0 cage). What the old builds made of lone triangles is quads with the switch on:
## clumps are quad balls (ball(): a rhombic dodecahedron for the 20-triangle icosphere, a cube cut 2 x 2 for the
## 80-triangle one), fans and frond halves paired into quads (FRec.tri), a blossom a hexagon of 2 quads, a grass blade
## 2 quads (fewer blades - the budget), seed heads, reed leaves and a daisy's eye quads, tube ends a tiny ring.
## cage() gives the ECM (layer "body": wood, leaves, leaf cards, grass - their materials, the swaying ones flagged wind).
## No class_name: load by path.

const NEC := preload("res://scripts/world/models/nature_ec.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")

## A tube's end ring's least radius (m) with the switch on - an end of radius 0 would be quads with a zero-length edge.
const TIP_R := 0.004
## A grass clump's blades with the switch on (each 2 quads, not a quad and a tip triangle): x this - the old count's
## triangles; with seed heads (a quad each, not a triangle) fewer still.
const BLADES := 0.75
const BLADES_HEADS := 0.68
## The trapezohedron's zigzag ring's height (its 10 points at +-this, before they're put on the sphere).
const TRAP_H := 0.33


static func on() -> bool:
	return NEC.on()


static var _balls := {}


## A unit quad ball [points (Array of Vector3), faces (Array of [a, b, c, d] counter-clockwise from outside)] - the
## icospheres' quad twins, their triangles and points to the one: 0 a pentagonal trapezohedron (12 points, 10 kites -
## 20 triangles, as the 20-triangle icosphere), 1 that cut 2 x 2 (42 points, 40 faces - 80, as the 80-triangle one).
static func ball(sub: int) -> Array:
	if _balls.has(sub):
		return _balls[sub]
	var pts: Array = []
	var at := {}
	var faces: Array = []
	var idx := func(d: Vector3) -> int:
		var u := d.normalized()
		var key := Vector3i(roundi(u.x * 1e4), roundi(u.y * 1e4), roundi(u.z * 1e4))
		if not at.has(key):
			at[key] = pts.size()
			pts.append(u)
		return at[key]
	var kites: Array = []
	var ring := func(k: int, lo: bool) -> Vector3:
		var a := TAU * (k % 5) / 5.0 + (PI / 5.0 if lo else 0.0)
		return Vector3(cos(a), -TRAP_H if lo else TRAP_H, sin(a))
	for k in 5:
		kites.append(NEC._outward([Vector3.UP, ring.call(k, false), ring.call(k, true), ring.call(k + 1, false)]))
		kites.append(NEC._outward([Vector3.DOWN, ring.call(k, true), ring.call(k + 1, false), ring.call(k + 1, true)]))
	var n := 1 if sub == 0 else 2
	for q: Array in kites:
		var a: Vector3 = (q[0] as Vector3).normalized()
		var b: Vector3 = (q[1] as Vector3).normalized()
		var c: Vector3 = (q[2] as Vector3).normalized()
		var d: Vector3 = (q[3] as Vector3).normalized()
		var g := func(i: int, j: int) -> int:
			var s := float(i) / n
			var t := float(j) / n
			return idx.call(a.lerp(b, s).lerp(d.lerp(c, s), t))
		for i in n:
			for j in n:
				faces.append([g.call(i, j), g.call(i + 1, j), g.call(i + 1, j + 1), g.call(i, j + 1)])
	_balls[sub] = [pts, faces]
	return _balls[sub]


## The recorder: CosmosFlora.M that keeps its faces as quads (`qf`: 4 indices a face, wound by the corners' normals)
## and pairs lone triangles sharing an edge into quads; a triangle left alone counted in `strays`.
class FRec:
	extends CosmosFlora.M
	var qf := PackedInt32Array()
	var strays := 0
	var _in_quad := false
	var _pend := PackedInt32Array()

	func cage_on() -> bool:
		return true

	## A quad already wound counter-clockwise from outside (a ball's: its normals bent to the crown's can't tell).
	func quad_ccw(a: int, b: int, d: int, e: int) -> void:
		_flush()
		_in_quad = true
		super.quad(a, b, d, e)
		_in_quad = false
		qf.append_array(PackedInt32Array([a, b, d, e]))

	func quad(a: int, b: int, d: int, e: int) -> void:
		_flush()
		_in_quad = true
		super.quad(a, b, d, e)
		_in_quad = false
		_rec(a, b, d, e)

	func tri(a: int, b: int, d: int) -> void:
		super.tri(a, b, d)
		if _in_quad:
			return
		if _pend.size() == 3:
			var o := PackedInt32Array([a, b, d])
			for s in 3:   # (an edge of the waiting triangle's that this one shares: the quad round both)
				var x := _pend[s]
				var y := _pend[(s + 1) % 3]
				if x in o and y in o:
					var far := -1
					for w in o:
						if w != x and w != y:
							far = w
					_rec(x, far, y, _pend[(s + 2) % 3])
					_pend = PackedInt32Array()
					return
			_flush()
		_pend = PackedInt32Array([a, b, d])

	func _flush() -> void:
		if _pend.size() == 3:
			strays += 1
			_pend = PackedInt32Array()

	## A quad a, b, c, d (in order round it), wound counter-clockwise round its corners' normals.
	func _rec(a: int, b: int, c: int, d: int) -> void:
		var nn := nr[a] + nr[b] + nr[c] + nr[d]
		if NEC.newell([v[a], v[b], v[c], v[d]]).dot(nn) >= 0.0:
			qf.append_array(PackedInt32Array([a, b, c, d]))
		else:
			qf.append_array(PackedInt32Array([a, d, c, b]))

	func arrays() -> Array:
		_flush()
		return super.arrays()

	## The cage (an ECM, layer "body"): an object a kind - wood (bark), leaves (clumps, fronds, blossoms), leaf cards,
	## grass (what fades) - each face's aux colour its corners' mean.
	func cage(name: String) -> Dictionary:
		_flush()
		var objs := {}
		var maps := {}
		for fi in qf.size() / 4:
			var a := qf[fi * 4]
			var kind := "bark"
			if uv2[a].x >= 2.5:
				kind = "card"
			elif uv2[a].y > 0.0:
				kind = "grass"
			elif uv2[a].x > 0.5:
				kind = "glow" if uv[a].x > 0.5 else "leaf"
			elif uv[a].x > 0.5:
				kind = "glow"
			if not objs.has(kind):
				var o := ECO.make("body/" + kind, kind, PackedStringArray([NEC.MAT[kind]]), 0)
				o["fa"] = PackedColorArray()
				objs[kind] = o
				maps[kind] = {}
			var o: Dictionary = objs[kind]
			var mp: Dictionary = maps[kind]
			var q := PackedInt32Array()
			var col := Color(0, 0, 0, 0)
			for s in 4:
				var i := qf[fi * 4 + s]
				if not mp.has(i):
					mp[i] = ECO.add_point(o, v[i])
				q.append(mp[i])
				col += c[i] * 0.25
			ECO.add_face(o, q[0], q[1], q[2], q[3])
			var fa: PackedColorArray = o["fa"]
			fa[fa.size() - 1] = col
			o["fa"] = fa
		return NEC.model(name, objs.values(), "flora")
