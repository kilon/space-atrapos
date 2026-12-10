extends RefCounted
## A part's spline cage made from what its generator built it of (a reference's meta "asset_gen" - ShipKit.nacelle
## records its lathes' profiles and its boxes), not from its triangles: the fewest points a modeller would lay down.
## - a lathe: a ring of RING smooth points at each section its profile needs (Douglas-Peucker within PROFILE_TOL of
##   its radius), the ring's edges exact arcs, the sections' edges sharp (the profile's creases), the meridians lines -
##   each band an exact cone; its pole a 2 x 2 quad grid on one centre point (a flat disc or a cone to its apex);
## - a box: 8 corners, 6 quads, its edges sharp.
## One object, smooth, LEVEL. Its look: the source's own channels (COLOR, UV) sampled onto the mesher's
## output from the nearest source triangle (sample) - the colours, the lamps, the zones as the generator made them.
## No class_name (live reload): load("res://scripts/editor/morpheas/morpheas_gen_cage.gd").

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")

## Points a ring (a section of a lathe).
const RING := 8
## A profile point dropped when it's within this share of the lathe's radius of the line its neighbours make.
const PROFILE_TOL := 0.01
## The object's subdivision level.
const LEVEL := 2


## The cage of `gen` ([["lathe", x, y, prof]...[["box", size, xf]...]) placed by `xf`, named `name`; {} - nothing in it.
static func build(gen: Array, xf: Transform3D, name: String) -> Dictionary:
	var o := ECO.make(name.validate_node_name().to_snake_case(), name, PackedStringArray(["default"]), LEVEL)
	o["smooth"] = true
	for g: Array in gen:
		match str(g[0]):
			"lathe":
				_lathe(o, xf, float(g[1]), float(g[2]), g[3])
			"box":
				_box(o, xf * (g[2] as Transform3D), g[1])
	return o if (o["f"] as PackedInt32Array).size() > 0 else {}


## The profile's sections a cage needs: its ends, its creases, every point off the line its neighbours make by more
## than tol (Douglas-Peucker on (z, r)); points that repeat their neighbour dropped.
static func sections(prof: Array, tol: float) -> Array:
	var pts: Array = []
	for p: Array in prof:
		var q := Vector2(float(p[0]), float(p[1]))
		if pts.is_empty() or q.distance_to(pts.back()) > 1e-6:
			pts.append(q)
	if pts.size() < 3:
		return pts
	var keep := {0: true, pts.size() - 1: true}
	_dp(pts, 0, pts.size() - 1, tol, keep)
	var out: Array = []
	for i in pts.size():
		if keep.has(i):
			out.append(pts[i])
	return out


static func _dp(pts: Array, a: int, b: int, tol: float, keep: Dictionary) -> void:
	var worst := -1
	var far := tol
	for i in range(a + 1, b):
		var c := Geometry2D.get_closest_point_to_segment(pts[i], pts[a], pts[b])
		var dd := (pts[i] as Vector2).distance_to(c)
		if dd > far:
			far = dd
			worst = i
	if worst < 0:
		return
	keep[worst] = true
	_dp(pts, a, worst, tol, keep)
	_dp(pts, worst, b, tol, keep)


static func _lathe(o: Dictionary, xf: Transform3D, x: float, y: float, prof: Array) -> void:
	var rmax := 0.0
	for p: Array in prof:
		rmax = maxf(rmax, float(p[1]))
	if rmax <= 0.0:
		return
	var sec := sections(prof, rmax * PROFILE_TOL)
	var rings: Array = []   # (per section: its ring's point indices, or the pole's one point)
	for s: Vector2 in sec:
		if s.y < 1e-6:
			rings.append([ECO.add_point(o, xf * Vector3(x, y, s.x))])
			continue
		var ring: Array = []
		for i in RING:
			var a := TAU * i / RING
			ring.append(ECO.add_point(o, xf * (Vector3(x, y, s.x) + Vector3(cos(a), sin(a), 0) * s.y)))
		for i in RING:   # (its edges exact arcs: a true circle; sharp - a crease of the profile)
			var a := TAU * (i + 0.5) / RING
			ECO.set_edge(o, ring[i], ring[(i + 1) % RING], ECO.ARC, PackedVector3Array([xf * (Vector3(x, y, s.x) + Vector3(cos(a), sin(a), 0) * s.y)]), ECO.SHARP)
		rings.append(ring)
	for k in sec.size() - 1:
		var s0: Vector2 = sec[k]
		var s1: Vector2 = sec[k + 1]
		var r0: Array = rings[k]
		var r1: Array = rings[k + 1]
		if r0.size() == 1 and r1.size() == 1:
			continue
		if r0.size() == 1 or r1.size() == 1:   # (a pole: a 2 x 2 grid on its centre - a disc, or a cone to its apex)
			var c: int = r0[0] if r0.size() == 1 else r1[0]
			var ring: Array = r1 if r0.size() == 1 else r0
			for j in RING / 2:
				var q := [c, ring[2 * j], ring[(2 * j + 1) % RING], ring[(2 * j + 2) % RING]]
				var mid := TAU * (2 * j + 1) / RING
				_face(o, q, _out(xf, s0, s1, mid))
			continue
		for i in RING:
			var mid := TAU * (i + 0.5) / RING
			_face(o, [r0[i], r0[(i + 1) % RING], r1[(i + 1) % RING], r1[i]], _out(xf, s0, s1, mid))


## The outward normal of the band from section s0 to s1 at angle a (as ShipKit.lathe shades it).
static func _out(xf: Transform3D, s0: Vector2, s1: Vector2, a: float) -> Vector3:
	var dz := s1.x - s0.x
	var dr := s1.y - s0.y
	return xf.basis * (Vector3(cos(a), sin(a), 0) * dz + Vector3(0, 0, -dr))


## A quad on points q, wound counter-clockwise seen from `out`.
static func _face(o: Dictionary, q: Array, out: Vector3) -> void:
	var p: PackedVector3Array = o["p"]
	var n := (p[q[2]] - p[q[0]]).cross(p[q[3]] - p[q[1]])
	if n.dot(out) < 0.0:
		q = [q[0], q[3], q[2], q[1]]
	ECO.add_face(o, q[0], q[1], q[2], q[3])


static func _box(o: Dictionary, xf: Transform3D, size: Vector3) -> void:
	var h := size * 0.5
	var c: Array = []
	for i in 8:
		c.append(ECO.add_point(o, xf * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z), ECO.CORNER))
	var mid := xf.origin
	var p: PackedVector3Array = o["p"]
	for f in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
		var q := [c[f[0]], c[f[1]], c[f[2]], c[f[3]]]
		_face(o, q, (p[q[0]] + p[q[1]] + p[q[2]] + p[q[3]]) * 0.25 - mid)
		for s in 4:
			ECO.set_edge(o, q[s], q[(s + 1) % 4], ECO.LINE, PackedVector3Array(), ECO.SHARP)


# --- The look: the source's channels on the mesher's output -------------------------------------------------------

## `m` (the mesher's mesh) in the source mesh `src`'s colours: each cage face (CUSTOM0.z) the COLOR of the source
## triangle nearest its middle - a face's colour as the generator gave it there (its zone, a lamp's tone), changing
## where a face does. The mesher's own UVs, normals and face numbers kept. One lookup a face: cheap on every edit.
static func sample(m: Mesh, src: Mesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	if m == null or src == null or src.get_surface_count() == 0:
		return out
	var sa: Array = src.surface_get_arrays(0)
	var look := _grid(sa)
	for s in m.get_surface_count():
		var a: Array = m.surface_get_arrays(s)
		var vp: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var c0: Variant = a[Mesh.ARRAY_CUSTOM0]
		if sa[Mesh.ARRAY_COLOR] != null and c0 is PackedFloat32Array and (c0 as PackedFloat32Array).size() >= vp.size() * 4:
			var sc: PackedColorArray = sa[Mesh.ARRAY_COLOR]
			var by := {}   # face -> [sum, count, its vertices]
			for i in vp.size():
				var f := int((c0 as PackedFloat32Array)[i * 4 + 2])
				if not by.has(f):
					by[f] = [Vector3.ZERO, 0, PackedInt32Array()]
				by[f][0] += vp[i]
				by[f][1] += 1
				by[f][2].append(i)
			var col := PackedColorArray()
			col.resize(vp.size())
			for f in by:
				var mid: Vector3 = by[f][0] / float(by[f][1])
				var at := vp[by[f][2][0]]   # (its vertex nearest its middle: on its surface)
				for i in by[f][2]:
					if vp[i].distance_squared_to(mid) < at.distance_squared_to(mid):
						at = vp[i]
				var hit := _nearest(at, look)
				var c := sc[_major(hit[1], look["i"][hit[0] * 3], look["i"][hit[0] * 3 + 1], look["i"][hit[0] * 3 + 2])]
				for i in by[f][2]:
					col[i] = c
			a[Mesh.ARRAY_COLOR] = col
		var keep := (m as ArrayMesh).surface_get_format(s) if m is ArrayMesh else 0
		keep &= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS | (0xFFF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)   # (the mesher's own CUSTOM0: its face numbers)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, keep)
		if m is ArrayMesh:
			out.surface_set_name(out.get_surface_count() - 1, (m as ArrayMesh).surface_get_name(s))
	return out


## How far mesh `m`'s vertices are from source mesh `src`'s surface (m): {max, mean, at (the farthest one)}.
static func deviation(m: Mesh, src: Mesh) -> Dictionary:
	var look := _grid(src.surface_get_arrays(0))
	var res := {"max": 0.0, "mean": 0.0, "at": Vector3.ZERO}
	var tot := 0.0
	var cnt := 0
	for s in m.get_surface_count():
		for v: Vector3 in m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			var dd: float = _nearest(v, look)[2]
			tot += dd
			cnt += 1
			if dd > float(res["max"]):
				res["max"] = dd
				res["at"] = v
	res["mean"] = tot / maxf(cnt, 1)
	return res


## The source's triangles in a grid by their boxes (a lookup visits a few cells): {p, i, grid, cell}.
static func _grid(sa: Array) -> Dictionary:
	var sp: PackedVector3Array = sa[Mesh.ARRAY_VERTEX]
	var si: PackedInt32Array = sa[Mesh.ARRAY_INDEX] if sa[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if si.is_empty():
		si.resize(sp.size())
		for i in sp.size():
			si[i] = i
	var box := AABB(sp[0], Vector3.ZERO)
	for v in sp:
		box = box.expand(v)
	var cell := maxf(box.get_longest_axis_size() / 24.0, 1e-4)
	var grid := {}
	for t in si.size() / 3:
		var tb := AABB(sp[si[t * 3]], Vector3.ZERO).expand(sp[si[t * 3 + 1]]).expand(sp[si[t * 3 + 2]])
		var lo := Vector3i((tb.position / cell).floor())
		var hi := Vector3i((tb.end / cell).floor())
		for gx in range(lo.x, hi.x + 1):
			for gy in range(lo.y, hi.y + 1):
				for gz in range(lo.z, hi.z + 1):
					var k := Vector3i(gx, gy, gz)
					if not grid.has(k):
						grid[k] = PackedInt32Array()
					grid[k].append(t)
	return {"p": sp, "i": si, "grid": grid, "cell": cell}

## The corner of triangle (ia, ib, ic) nearest the barycentric point w (a face's flat colour, never a blend of two).
static func _major(w: Vector3, ia: int, ib: int, ic: int) -> int:
	return ia if w.x >= w.y and w.x >= w.z else (ib if w.y >= w.z else ic)


## [triangle, barycentric weights, distance] nearest point q: the grid's cells round it, shell by shell, till one's found
## nearer than the next shell can be.
static func _nearest(q: Vector3, look: Dictionary) -> Array:
	var sp: PackedVector3Array = look["p"]
	var si: PackedInt32Array = look["i"]
	var grid: Dictionary = look["grid"]
	var cell: float = look["cell"]
	var g := Vector3i((q / cell).floor())
	var best := -1
	var bd := INF
	var bp := q
	for ring in 25:
		for gx in range(g.x - ring, g.x + ring + 1):
			for gy in range(g.y - ring, g.y + ring + 1):
				for gz in range(g.z - ring, g.z + ring + 1):
					if maxi(maxi(absi(gx - g.x), absi(gy - g.y)), absi(gz - g.z)) != ring:
						continue
					var k := Vector3i(gx, gy, gz)
					if not grid.has(k):
						continue
					for t in grid[k]:
						var c := _closest(q, sp[si[t * 3]], sp[si[t * 3 + 1]], sp[si[t * 3 + 2]])
						var dd := q.distance_squared_to(c)
						if dd < bd:
							bd = dd
							best = t
							bp = c
		if best >= 0 and sqrt(bd) <= ring * cell:   # (nothing in a farther shell can be nearer)
			break
	if best < 0:
		return [0, Vector3(1, 0, 0), INF]
	return [best, Geometry3D.get_triangle_barycentric_coords(bp, sp[si[best * 3]], sp[si[best * 3 + 1]], sp[si[best * 3 + 2]]), sqrt(bd)]


## The point of triangle abc nearest p (Ericson, Real-Time Collision Detection 5.1.5).
static func _closest(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a
	var ac := c - a
	var ap := p - a
	var d1 := ab.dot(ap)
	var d2 := ac.dot(ap)
	if d1 <= 0.0 and d2 <= 0.0:
		return a
	var bp := p - b
	var d3 := ab.dot(bp)
	var d4 := ac.dot(bp)
	if d3 >= 0.0 and d4 <= d3:
		return b
	var vc := d1 * d4 - d3 * d2
	if vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		return a + ab * (d1 / (d1 - d3))
	var cp := p - c
	var d5 := ab.dot(cp)
	var d6 := ac.dot(cp)
	if d6 >= 0.0 and d5 <= d6:
		return c
	var vb := d5 * d2 - d1 * d6
	if vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		return a + ac * (d2 / (d2 - d6))
	var va := d3 * d6 - d5 * d4
	if va <= 0.0 and d4 - d3 >= 0.0 and d5 - d6 >= 0.0:
		return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)))
	var den := 1.0 / (va + vb + vc)
	var v := vb * den
	var w := vc * den
	return a + ab * v + ac * w
