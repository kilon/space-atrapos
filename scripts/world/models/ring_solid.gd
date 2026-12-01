class_name RingSolid
extends RefCounted
## A living thing's part as an ECurve solid - the animals' and the sea life's models (art/models/fauna, art/models/sea;
## on 2026-12-01 made them): a sweep, its section (a circle - a line for a flat part: a wing, a blade) carried
## along its path, finished here (finish(): its recipe's finish) into the part's own mesh -
##  - each point of the path a ring, each ring the section drawn on that ring's own frame, as the part was made (rings:
##    its centre, ex across, ey up and down - a body's belly deeper than its back -, how square: a superellipse's
##    exponent), and what the frames don't say (warp: the ear's ragged edge, a coral's lumps) on top;
##  - its paint, kept per ring or per vertex in its finish's arguments (t: colours, UVs, bones and weights - a rigged
##    animal's skin -, its rest place for the shader's detail (CUSTOM0: rest), a wing's given normal...).
## Edit it in Morpheas's modelling (ECurves): move the path's points - the rings follow, each turned with its stretch
## of path; reshape the section - every ring takes the new shape; add points to either - the paint and the detail spread
## over them. Any thread (plain data in, a mesh out).

const CTS := preload("res://scripts/editor/mesh/curve/ct_solids.gd")
const FMT_REST := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT


## (ECurveKit: a part's finish) The part's mesh made of its curves (args "_curves": [section, path]) and its finish's
## arguments: rings [[centre, ex, ey up, ey down, exponent]...] (as made), ref (the section's radius as drawn), closed
## (a ring, or a flat strip), caps [start, end], R / C (rings and columns as made), t {name: table} (col, uv, uv2,
## bones, weights, warp), rest, flatn (one normal for all: a wing), flat (faceted), flip, uvr (UV round and along),
## uvf [flex, h] (the sea's: UV (flex, height / h), UV2 (h, 0)).
static func finish(m: ArrayMesh, a: Dictionary) -> Variant:
	var cs: Array = a.get("_curves", [])
	if cs.size() < 2:
		return m
	var arr := build(CTS.sample(cs[1]), CTS.sample(cs[0]), (cs[0] as Dictionary).get("n", Vector3.FORWARD), a)
	if arr.is_empty():
		return m
	return ECurveKit.of_arrays(arr, FMT_REST if bool(a.get("rest", false)) else 0)


## The mesh's arrays: the path's points `path`, the section's `sec` (its plane's normal `sn`), the finish's arguments `a`.
static func build(path: PackedVector3Array, sec: PackedVector3Array, sn: Vector3, a: Dictionary) -> Array:
	var rings: Array = a.get("rings", [])
	var R0 := rings.size()
	var R := path.size()
	if R0 < 1 or R < 2 or sec.size() < 2:
		return []
	var closed := bool(a.get("closed", true))
	if closed and sec.size() > 2 and sec[0].distance_to(sec[sec.size() - 1]) < 1e-6:
		sec = sec.slice(0, sec.size() - 1)
	# The section in its own plane (as the sweep draws it): its points round its middle, in units of its drawn radius.
	var S := sec.size()
	var n := sn.normalized() if sn.length() > 1e-6 else Vector3.FORWARD
	var pu := CTS._any_perp(n)
	var pv := n.cross(pu)
	var mid := Vector3.ZERO
	for q in sec:
		mid += q
	mid /= S
	var ref := maxf(float(a.get("ref", 1.0)), 1e-6)
	var xy := PackedVector2Array()
	for q in sec:
		xy.append(Vector2((q - mid).dot(pu), (q - mid).dot(pv)) / ref)
	var C := S + 1 if closed else S
	var C0 := int(a.get("C", C))
	var R1 := int(a.get("R", R0))
	# Each ring's frame as made (its stretch of the path), and the path's now: the ring turned from the one to the other.
	var bc := PackedVector3Array()
	for r: Array in rings:
		bc.append(r[0])
	var bt := _tangents(bc)
	var nt := _tangents(path)
	var tabs: Dictionary = a.get("t", {})
	var dec := {}
	for k in tabs:
		dec[k] = _decode(tabs[k])
	var V := PackedVector3Array()
	var ring_at := PackedInt32Array()
	for i in R:
		var g := float(i) * (R0 - 1) / maxf(R - 1, 1)
		var i0 := mini(int(g), R0 - 1)
		var i1 := mini(i0 + 1, R0 - 1)
		var f := g - i0
		var r0: Array = rings[i0]
		var r1: Array = rings[i1]
		var c: Vector3 = (r0[0] as Vector3).lerp(r1[0], f)
		var ex: Vector3 = (r0[1] as Vector3).lerp(r1[1], f)
		var eyu: Vector3 = (r0[2] as Vector3).lerp(r1[2], f)
		var eyd: Vector3 = (r0[3] as Vector3).lerp(r1[3], f)
		var e := 2.0 / maxf(lerpf(float(r0[4]), float(r1[4]), f), 0.05)
		var tb := bt[i0].lerp(bt[i1], f).normalized()
		var q := _turn(tb, nt[i])
		ring_at.append(V.size())
		for j in C:
			var p := xy[j % S]
			var at := c + ex * _pw(p.x, e) + (eyu if p.y >= 0.0 else eyd) * _pw(p.y, e)
			if dec.has("warp"):
				at += _vec3(_look(dec["warp"], i, j, R, C, R1, C0))
			V.append(path[i] + q * (at - c))
	# The ends closed (fans to the middle) where it was made with them.
	var caps: Array = a.get("caps", [false, false])
	var cap_at := [-1, -1]
	for e in 2:
		if closed and bool(caps[e]):
			cap_at[e] = V.size()
			V.append(path[0 if e == 0 else R - 1])
	var flip := bool(a.get("flip", false))
	var I := PackedInt32Array()
	for i in R - 1:
		for j in C - 1:
			var p0 := ring_at[i] + j
			var p1 := p0 + C
			_tri(I, p0, p0 + 1, p1, flip)
			_tri(I, p0 + 1, p1 + 1, p1, flip)
	for e in 2:
		if cap_at[e] < 0:
			continue
		var ring := ring_at[0 if e == 0 else R - 1]
		for j in C - 1:
			if e == 0:
				_tri(I, cap_at[e], ring + j + 1, ring + j, flip)
			else:
				_tri(I, cap_at[e], ring + j, ring + j + 1, flip)
	# The paint: each vertex's from the table (by its ring and column as made - spread over more or fewer).
	var nv := V.size()
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var caps_made := [bool(caps[0]), bool(caps[1])]
	var col_of := func(name: String, vi: int) -> Variant:
		var t: Array = dec[name]
		if vi < R * C:
			return _look(t, vi / C, vi % C, R, C, R1, C0)
		var end := 0 if vi == cap_at[0] else 1
		return _look_cap(t, end, 0 if end == 0 or not caps_made[0] else 1, R1, C0)
	if dec.has("col"):
		var cl := PackedColorArray()
		for vi in nv:
			var v: Variant = col_of.call("col", vi)
			cl.append(Color(v[0], v[1], v[2], v[3]) if v is Array else Color.WHITE)
		out[Mesh.ARRAY_COLOR] = cl
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	if bool(a.get("uvr", false)):
		var along := PackedFloat32Array([0.0])
		for i in range(1, R):
			along.append(along[i - 1] + path[i].distance_to(path[i - 1]))
		for vi in nv:
			if vi == cap_at[0]:
				uv.append(Vector2(0.5, 0.0))
			elif vi == cap_at[1]:
				uv.append(Vector2(0.5, along[R - 1]))
			else:
				uv.append(Vector2(float(vi % C) / maxf(C - 1, 1), along[vi / C]))
	elif a.get("uvf") is Array:
		var fl: Array = a["uvf"]
		var h := maxf(float(fl[1]), 1e-6)
		for vi in nv:
			uv.append(Vector2(float(fl[0]), V[vi].y / h))
			uv2.append(Vector2(h, 0.0))
	elif dec.has("uv"):
		for vi in nv:
			uv.append(_vec2(col_of.call("uv", vi)))
	if dec.has("uv2"):
		uv2 = PackedVector2Array()
		for vi in nv:
			uv2.append(_vec2(col_of.call("uv2", vi)))
	if not uv.is_empty():
		out[Mesh.ARRAY_TEX_UV] = uv
	if not uv2.is_empty():
		out[Mesh.ARRAY_TEX_UV2] = uv2
	if dec.has("bones") and dec.has("weights"):
		var B := PackedInt32Array()
		var W := PackedFloat32Array()
		for vi in nv:
			var b: Array = col_of.call("bones", vi)
			var w: Array = col_of.call("weights", vi)
			var sum := 0.0
			for k in 4:
				sum += float(w[k])
			for k in 4:
				B.append(int(round(float(b[k]))))
				W.append(float(w[k]) / sum if sum > 1e-6 else (1.0 if k == 0 else 0.0))
		out[Mesh.ARRAY_BONES] = B
		out[Mesh.ARRAY_WEIGHTS] = W
	if bool(a.get("rest", false)):
		var X := PackedFloat32Array()
		for q in V:
			X.append_array([q.x, q.y, q.z, 0.0])
		out[Mesh.ARRAY_CUSTOM0] = X
	# Its normals: one given (a wing's), each face's own (faceted), or smooth - a ring's seam one normal.
	if bool(a.get("flat", false)):
		return _faceted(V, I, out)
	var N := PackedVector3Array()
	N.resize(nv)
	if a.get("flatn") is Vector3:
		N.fill(a["flatn"])
	else:
		for t in range(0, I.size(), 3):
			var fa := (V[I[t + 2]] - V[I[t]]).cross(V[I[t + 1]] - V[I[t]])
			N[I[t]] += fa
			N[I[t + 1]] += fa
			N[I[t + 2]] += fa
		if closed:
			for i in R:
				var s0 := ring_at[i]
				var s1 := s0 + C - 1
				var sum := N[s0] + N[s1]
				N[s0] = sum
				N[s1] = sum
		for i in nv:
			N[i] = N[i].normalized() if N[i].length_squared() > 1e-24 else Vector3.UP
	out[Mesh.ARRAY_VERTEX] = V
	out[Mesh.ARRAY_NORMAL] = N
	out[Mesh.ARRAY_INDEX] = I
	return out


# --- Helpers ----------------------------------------------------------------------------------

## (given counter-clockwise seen from outside; stored clockwise - Godot's front faces - unless flipped)
static func _tri(I: PackedInt32Array, a: int, b: int, c: int, flip: bool) -> void:
	if flip:
		I.append_array([a, b, c])
	else:
		I.append_array([a, c, b])


static func _pw(x: float, e: float) -> float:
	return signf(x) * pow(absf(x), e)


static func _tangents(p: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := p.size()
	var last := Vector3.FORWARD
	for i in n:
		var t := (p[mini(i + 1, n - 1)] - p[maxi(i - 1, 0)])
		if t.length() < 1e-9:
			t = last
		last = t.normalized()
		out.append(last)
	return out


## The turn taking direction `a` to `b` (the shortest).
static func _turn(a: Vector3, b: Vector3) -> Basis:
	var d := a.dot(b)
	if d > 0.999999 or a.length() < 0.5 or b.length() < 0.5:
		return Basis.IDENTITY
	if d < -0.999999:
		return Basis(CTS._any_perp(a), PI)
	return Basis(Quaternion(a, b))


## The faces each with its own normal (its vertices its own: the jellyfish's facets).
static func _faceted(V: PackedVector3Array, I: PackedInt32Array, src: Array) -> Array:
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var V2 := PackedVector3Array()
	var N2 := PackedVector3Array()
	for t in range(0, I.size(), 3):
		var fa := (V[I[t + 2]] - V[I[t]]).cross(V[I[t + 1]] - V[I[t]]).normalized()
		for k in 3:
			V2.append(V[I[t + k]])
			N2.append(fa)
	out[Mesh.ARRAY_VERTEX] = V2
	out[Mesh.ARRAY_NORMAL] = N2
	for k in [Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		if src[k] == null:
			continue
		var s = src[k]
		var d = s.duplicate()
		d.resize(0)
		for t in I:
			d.append(s[t])
		out[k] = d
	out[Mesh.ARRAY_INDEX] = PackedInt32Array(range(V2.size()))
	return out


# --- Tables (the paint): {"k": value} the same everywhere, {"r": [a value a ring]}, {"v": base64, "f": "b" bytes 0..1 /
# "i" small ints / "h" half floats, "w": values a vertex} - a vertex's place: its ring and column as made, then the caps'.

## A table read: [mode, data, width].
static func _decode(t: Variant) -> Array:
	if not t is Dictionary:
		return ["k", [0.0], 1]
	var d: Dictionary = t
	if d.has("k"):
		return ["k", _arr(d["k"]), 0]
	if d.has("r"):
		return ["r", d["r"], 0]
	var raw := Marshalls.base64_to_raw(str(d.get("v", "")))
	var w := int(d.get("w", 1))
	var f := str(d.get("f", "h"))
	var vals := PackedFloat32Array()
	match f:
		"b":
			for b in raw:
				vals.append(b / 255.0)
		"i":
			for b in raw:
				vals.append(float(b))
		_:
			for k in range(0, raw.size() - 1, 2):
				vals.append(raw.decode_half(k))
	return ["v", vals, w]


static func _arr(v: Variant) -> Array:
	if v is Array:
		return v
	if v is Color:
		return [v.r, v.g, v.b, v.a]
	if v is Vector2:
		return [v.x, v.y]
	if v is Vector3:
		return [v.x, v.y, v.z]
	return [float(v)]


## Ring i, column j of R x C now: the value of the nearest as made (R1 x C0).
static func _look(t: Array, i: int, j: int, R: int, C: int, R1: int, C0: int) -> Array:
	var i0 := clampi(roundi(float(i) * (R1 - 1) / maxf(R - 1, 1)), 0, R1 - 1)
	match str(t[0]):
		"k":
			return t[1]
		"r":
			return _arr((t[1] as Array)[mini(i0, (t[1] as Array).size() - 1)])
	var j0 := clampi(roundi(float(j) * (C0 - 1) / maxf(C - 1, 1)), 0, C0 - 1)
	return _at(t, i0 * C0 + j0)


## The cap at `end` (0 the start, 1 the end) - the `k`th made.
static func _look_cap(t: Array, end: int, k: int, R1: int, C0: int) -> Array:
	match str(t[0]):
		"k":
			return t[1]
		"r":
			var rr: Array = t[1]
			return _arr(rr[0] if end == 0 else rr[rr.size() - 1])
	return _at(t, R1 * C0 + k)


static func _at(t: Array, idx: int) -> Array:
	var w: int = t[2]
	var vals: PackedFloat32Array = t[1]
	var o := idx * w
	if o + w > vals.size():
		o = maxi(vals.size() - w, 0)
	var out := []
	for k in w:
		out.append(vals[o + k] if o + k < vals.size() else 0.0)
	return out


static func _vec3(v: Array) -> Vector3:
	return Vector3(float(v[0]), float(v[1]), float(v[2])) if v.size() >= 3 else Vector3.ZERO


static func _vec2(v: Array) -> Vector2:
	return Vector2(float(v[0]), float(v[1])) if v.size() >= 2 else Vector2.ZERO


## (The bake) A per-vertex table made: `vals` an Array of values (Color, Vector2/3, Array, float) a vertex; `f` its
## encoding ("b" 0..1 bytes, "i" small ints, "h" half floats). The same everywhere / a ring: "k" / "r".
static func table(vals: Array, R: int, C: int, f := "h") -> Dictionary:
	if vals.is_empty():
		return {}
	var first := _arr(vals[0])
	var same := true
	for v in vals:
		if not _close(_arr(v), first):
			same = false
			break
	if same:
		return {"k": first}
	var per_ring := true
	var rr := []
	for i in R:
		var a := _arr(vals[i * C])
		for j in C:
			if not _close(_arr(vals[i * C + j]), a):
				per_ring = false
				break
		if not per_ring:
			break
		rr.append(a)
	if per_ring:   # (the caps: each its ring's)
		for k in range(R * C, vals.size()):
			if not _close(_arr(vals[k]), rr[0]) and not _close(_arr(vals[k]), rr[R - 1]):
				per_ring = false
	if per_ring:
		return {"r": rr}
	var w := first.size()
	var raw := PackedByteArray()
	match f:
		"b", "i":
			for v in vals:
				for x in _arr(v):
					raw.append(clampi(roundi(float(x) * (255.0 if f == "b" else 1.0)), 0, 255))
		_:
			raw.resize(vals.size() * w * 2)
			var o := 0
			for v in vals:
				for x in _arr(v):
					raw.encode_half(o, float(x))
					o += 2
	return {"v": Marshalls.raw_to_base64(raw), "f": f, "w": w}


static func _close(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for k in a.size():
		if absf(float(a[k]) - float(b[k])) > 1e-4:
			return false
	return true
