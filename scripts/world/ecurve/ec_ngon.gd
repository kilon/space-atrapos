extends RefCounted
## An ECurve object's n-gons (the knife's triangles and n-gons - ec_object.gd's ng / ngc / ngm; 2026-12-14, the user: "i
## want the knife to be able to make triangles and ngons"): the surface over a face of k corners. Split as Catmull-Clark
## does, into k quads round its middle: quad i is corner i, the middle of side i (corner i -> i+1, by arc length along
## the edge's curve), the face's centre, the middle of side i-1 - each a Coons patch over its two half edges (the cage's
## curves) and two straight spokes to the centre. The centre: the corners' average lifted by the sides' average bulge
## (each side's middle less its chord's), so a curved n-gon bulges with its edges. The mesher meshes these same quads
## (sampling the half edges from the whole edge's own samples - watertight with the quad across the edge).
## A face's 2D domain (the knife works in it): a quad's is its (u, v) square; an n-gon's a regular k-gon in the unit
## square (corner i at angle 2 pi i / k round (0.5, 0.5), radius 0.5) - its side i at share x the lerp of corners i and
## i+1, its centre (0.5, 0.5), each sub-quad the kite corner i / side i's middle / centre / side i-1's middle, mapped
## bilinearly to that sub-quad's (u, v).
## Plain data, any thread. No class name: `const NG := preload("res://scripts/world/ecurve/ec_ngon.gd")`.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECC := preload("res://scripts/world/ecurve/ec_curve.gd")


## The point at arc-length share x along edge a -> b (on its curve).
static func edge_at(o: Dictionary, a: int, b: int, x: float) -> Vector3:
	var p: PackedVector3Array = o["p"]
	var e := ECC.of(o, a, b)
	if int(e["k"]) == ECC.LINE:
		return p[a].lerp(p[b], x)
	return ECC.point(e, p[a], p[b], ECC.t_at(e, p[a], p[b], x))


## Edge a - b's middle (by arc length).
static func mid(o: Dictionary, a: int, b: int) -> Vector3:
	return edge_at(o, a, b, 0.5)


## The n-gon's centre from its corners `c` and its sides' middles `m` (m[i]: side i's).
static func centre_of(o: Dictionary, c: PackedInt32Array, m: PackedVector3Array) -> Vector3:
	var p: PackedVector3Array = o["p"]
	var k := c.size()
	var avg := Vector3.ZERO
	var bulge := Vector3.ZERO
	for i in k:
		avg += p[c[i]]
		bulge += m[i] - (p[c[i]] + p[c[(i + 1) % k]]) * 0.5
	return (avg + bulge) / k


## The n-gon's sides' middles (side i: corner i -> i+1).
static func mids(o: Dictionary, c: PackedInt32Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in c.size():
		out.append(mid(o, c[i], c[(i + 1) % c.size()]))
	return out


static func centre(o: Dictionary, c: PackedInt32Array) -> Vector3:
	return centre_of(o, c, mids(o, c))


## Sub-quad i's Coons patch at (u, v) (u from corner i along side i, v from corner i back along side i-1).
## `m`, `ctr`: mids() and centre_of() - pass them when evaluating many points.
static func sub_point(o: Dictionary, c: PackedInt32Array, i: int, uv: Vector2, m := PackedVector3Array(), ctr := Vector3.INF) -> Vector3:
	var k := c.size()
	if m.is_empty():
		m = mids(o, c)
	if ctr == Vector3.INF:
		ctr = centre_of(o, c, m)
	var p: PackedVector3Array = o["p"]
	var u := uv.x
	var v := uv.y
	var P0 := p[c[i]]
	var P1 := m[i]
	var P3 := m[(i - 1 + k) % k]
	var C0 := edge_at(o, c[i], c[(i + 1) % k], u * 0.5)
	var C1 := P3.lerp(ctr, u)
	var D0 := edge_at(o, c[i], c[(i - 1 + k) % k], v * 0.5)
	var D1 := P1.lerp(ctr, v)
	return C0 * (1.0 - v) + C1 * v + D0 * (1.0 - u) + D1 * u \
		- (P0 * ((1.0 - u) * (1.0 - v)) + P1 * (u * (1.0 - v)) + P3 * ((1.0 - u) * v) + ctr * (u * v))


# --- the domain -----------------------------------------------------------------------------------------------------

## The domain's corners for a face of k corners (k == 4: the unit square, corner 0 at (0, 0) - a quad's (u, v)).
static func dom_corners(k: int) -> Array:
	if k == 4:
		return [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var out: Array = []
	for i in k:
		var a := TAU * i / k
		out.append(Vector2(0.5 + 0.5 * cos(a), 0.5 + 0.5 * sin(a)))
	return out


## Side s's point at share x (from corner s) in the domain.
static func dom_side(k: int, s: int, x: float) -> Vector2:
	var dc := dom_corners(k)
	return (dc[s] as Vector2).lerp(dc[(s + 1) % k], x)


static func _cross2(a: Vector2, b: Vector2) -> float:
	return a.x * b.y - a.y * b.x


## Domain point d of an n-gon of k corners as [sub-quad i, (u, v)] (outside the polygon: clamped onto it).
static func dom_sub(k: int, d: Vector2) -> Array:
	var r := d - Vector2(0.5, 0.5)
	var ang := fposmod(r.angle(), TAU)
	var i := int(round(ang * k / TAU)) % k
	var dc := dom_corners(k)
	var a: Vector2 = dc[i]
	var b: Vector2 = ((dc[i] as Vector2) + (dc[(i + 1) % k] as Vector2)) * 0.5
	var cc := Vector2(0.5, 0.5)
	var dd: Vector2 = ((dc[i] as Vector2) + (dc[(i - 1 + k) % k] as Vector2)) * 0.5
	# (the bilinear map a + e u + f v + g u v inverted)
	var e := b - a
	var f := dd - a
	var g := a - b + cc - dd
	var h := d - a
	var k2 := _cross2(g, f)
	var k1 := _cross2(e, f) + _cross2(h, g)
	var k0 := _cross2(h, e)
	var v := 0.0
	if absf(k2) < 1e-9:
		v = -k0 / k1 if absf(k1) > 1e-12 else 0.0
	else:
		var w := k1 * k1 - 4.0 * k0 * k2
		w = sqrt(maxf(w, 0.0))
		v = (-k1 - w) / (2.0 * k2)
		if v < -1e-4 or v > 1.0001:
			v = (-k1 + w) / (2.0 * k2)
	var den := e + g * v
	var u := (h.x - f.x * v) / den.x if absf(den.x) > absf(den.y) else (h.y - f.y * v) / den.y if absf(den.y) > 1e-12 else 0.0
	return [i, Vector2(clampf(u, 0.0, 1.0), clampf(v, 0.0, 1.0))]


## Sub-quad i's (u, v) as a domain point (the bilinear map of its kite).
static func sub_dom(k: int, i: int, uv: Vector2) -> Vector2:
	var dc := dom_corners(k)
	var a: Vector2 = dc[i]
	var b: Vector2 = ((dc[i] as Vector2) + (dc[(i + 1) % k] as Vector2)) * 0.5
	var cc := Vector2(0.5, 0.5)
	var dd: Vector2 = ((dc[i] as Vector2) + (dc[(i - 1 + k) % k] as Vector2)) * 0.5
	return a * ((1.0 - uv.x) * (1.0 - uv.y)) + b * (uv.x * (1.0 - uv.y)) + cc * (uv.x * uv.y) + dd * ((1.0 - uv.x) * uv.y)


## The n-gon with corners `c` at domain point d, on its surface.
static func point(o: Dictionary, c: PackedInt32Array, d: Vector2) -> Vector3:
	var hit := dom_sub(c.size(), d)
	return sub_point(o, c, int(hit[0]), hit[1])


## The n-gon's sub-quads as grids of world points ((n + 1) x (n + 1) each, rows along v) - what the editor draws and
## picks it by.
static func grids(o: Dictionary, c: PackedInt32Array, t: Transform3D, n := 6) -> Array:
	var m := mids(o, c)
	var ctr := centre_of(o, c, m)
	var out: Array = []
	for i in c.size():
		var rows: Array = []
		for vi in n + 1:
			var row := PackedVector3Array()
			for ui in n + 1:
				row.append(t * sub_point(o, c, i, Vector2(float(ui) / n, float(vi) / n), m, ctr))
			rows.append(row)
		out.append(rows)
	return out
