extends RefCounted
## The old sketched curves' shapes and the meshes made from them (extrude, revolve, loft, sweep, pipe, fill; curve
## booleans): the static half of the retired CurveTools chain (ct_base / ct_solids before 2026-12-10's quad-only
## rebuild), kept for ECurveKit (scripts/world/models/ecurve_kit.gd - its patch-0035 looks) until it's retired at a
## publish (design.md §7 phase 3). Nothing in the ECurves editor uses it. No class name: loaded by path.

const Shapes := preload("res://scripts/editor/mesh/shapes.gd")
const MeshIO := preload("res://scripts/editor/mesh/mesh_io.gd")
const KINDS := ["line", "spline", "circle", "arc", "bezier", "path"]


static func _own(spec: Dictionary, xf: Transform3D, out: Dictionary) -> void:
	for id in spec.get("ids", []) + [spec.get("axis", -1)]:
		if int(id) >= 0 and not out.has(int(id)):
			out[int(id)] = xf


## Curve `c`'s placement (from owner_xfs()).
static func cx(c: Dictionary, own: Dictionary) -> Transform3D:
	return own.get(int(c.get("id", -1)), Transform3D())


## A copy of `c` with its placement put into its points (a copy made from a placed curve: where it shows).
static func baked(c: Dictionary, x: Transform3D) -> Dictionary:
	var o := c.duplicate(true)
	if x == Transform3D():
		return o
	var k: PackedVector3Array = (o["ctrl"] as PackedVector3Array).duplicate()
	for j in k.size():
		k[j] = x * k[j]
	o["ctrl"] = k
	o["n"] = (x.basis * (c.get("n", Vector3.UP) as Vector3)).normalized()
	_xf_tangents(o, x.basis)
	return o


## A manual vertex's tangents (directions: no move) turned by `b` with the curve's points.
static func _xf_tangents(c: Dictionary, b: Basis) -> void:
	for key_ in ["tin", "tout"]:
		if c.has(key_):
			var tv: PackedVector3Array = (c[key_] as PackedVector3Array).duplicate()
			for j in tv.size():
				tv[j] = b * tv[j]
			c[key_] = tv


## A transform as 12 numbers (JSON, the glb's extras) and back.
static func xf_arr(t: Transform3D) -> Array:
	return [t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z, t.basis.z.x, t.basis.z.y, t.basis.z.z, t.origin.x, t.origin.y, t.origin.z]


static func xf_of(a: Variant) -> Transform3D:
	if not a is Array or (a as Array).size() < 12:
		return Transform3D()
	return Transform3D(Basis(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8])), Vector3(a[9], a[10], a[11]))


## Points along curve `c` (model space): a line's corners (rounded by its radii), a spline through
## its points, a circle, an arc, a bezier.
static func sample(c: Dictionary, per := 12) -> PackedVector3Array:
	var k: PackedVector3Array = c["ctrl"]
	var closed: bool = c.get("closed", false)
	match str(c["kind"]):
		"line":
			return _rounded(k, c.get("radii", PackedFloat32Array()), closed, c.get("n", Vector3.UP))
		"spline":
			return catmull(k, closed, per)
		"path":
			return path_pts(k, c.get("sharp", PackedByteArray()), closed, per, c.get("tin", PackedVector3Array()), c.get("tout", PackedVector3Array()))
		"circle":
			if k.size() < 2:
				return k.duplicate()
			return circle_pts(k[0], k[0].distance_to(k[1]), c.get("n", Vector3.UP), k[1] - k[0], int(c.get("steps", 64)))   # (64 round - fewer when the curve says: a generator's tube)
		"arc":
			return arc3(k[0], k[2], k[1], 48) if k.size() >= 3 else k.duplicate()
		"bezier":
			var out := PackedVector3Array()
			if k.size() < 4:
				return k.duplicate()
			for i in 33:
				var t := i / 32.0
				var u := 1.0 - t
				out.append(k[0] * (u * u * u) + k[1] * (3.0 * u * u * t) + k[2] * (3.0 * u * t * t) + k[3] * (t * t * t))
			return out
	return k.duplicate()


## A path: a curve through its points, smooth through most, broken at the `sharp` ones (corners):
## between two corners a smooth run (a spline through the points between) or, with none between, a
## straight side. (What a boolean of curves leaves: straight sides and arcs with few points.)
static func path_pts(k: PackedVector3Array, sharp: PackedByteArray, closed: bool, per := 12, tin := PackedVector3Array(), tout := PackedVector3Array()) -> PackedVector3Array:
	var n := k.size()
	var corners := PackedInt32Array()
	for i in n:
		if (i < sharp.size() and sharp[i] >= 1) or (not closed and (i == 0 or i == n - 1)):
			corners.append(i)   # (a corner - or a vertex shaped by hand: the runs either side end there)
	if corners.is_empty():
		return catmull(k, closed, per)
	var out := PackedVector3Array()
	var cn := corners.size()
	var runs := cn if closed else cn - 1
	for r in runs:
		var a := corners[r]
		var b := corners[(r + 1) % cn]
		var piece := PackedVector3Array()
		var j := a
		while true:
			piece.append(k[j])
			if j == b and piece.size() > 1:
				break
			j = (j + 1) % n
			if piece.size() > n + 1:
				break
		var manual := (a < sharp.size() and sharp[a] == 2) or (b < sharp.size() and sharp[b] == 2)
		if manual:
			# (a run ending at a vertex shaped by hand: span by span, each a cubic - its tangent there the
			# one dragged out, the others as a smooth run's)
			var s := a
			while true:
				var t := (s + 1) % n
				var sp := _path_span(k, sharp, closed, tin, tout, s, per)
				sp.remove_at(sp.size() - 1)
				out.append_array(sp)
				s = t
				if s == b:
					break
		elif piece.size() <= 2:
			out.append(piece[0])   # (a straight side: its corner)
		else:
			var arc := _arc_run(piece)   # (its points on one circle - a boolean's arc: drawn exactly)
			var sp := arc if not arc.is_empty() else catmull(piece, false, per)
			sp.remove_at(sp.size() - 1)
			out.append_array(sp)
	if not closed:
		out.append(k[n - 1])
	return out


## A path's span from point `a` to the next: a cubic whose ends leave and arrive along each point's tangent
## (_path_tangent) - `per` + 1 points, both ends included.
static func _path_span(k: PackedVector3Array, sharp: PackedByteArray, closed: bool, tin: PackedVector3Array, tout: PackedVector3Array, a: int, per := 12) -> PackedVector3Array:
	var n := k.size()
	var b := (a + 1) % n
	var p0 := k[a]
	var p3 := k[b]
	var p1 := p0 + _path_tangent(k, sharp, closed, tin, tout, a, true) / 3.0
	var p2 := p3 - _path_tangent(k, sharp, closed, tin, tout, b, false) / 3.0
	var out := PackedVector3Array()
	for i in per + 1:
		var t := float(i) / per
		var u := 1.0 - t
		out.append(p0 * (u * u * u) + p1 * (3.0 * u * u * t) + p2 * (3.0 * u * t * t) + p3 * (t * t * t))
	return out


## A path's tangent at point `i`, leaving it (`out`) or arriving: a vertex shaped by hand - the one dragged
## out of it (tout / tin); a corner or an open end - straight along its side; a smooth bend - along the line
## from the point before it to the one after.
static func _path_tangent(k: PackedVector3Array, sharp: PackedByteArray, closed: bool, tin: PackedVector3Array, tout: PackedVector3Array, i: int, out: bool) -> Vector3:
	var n := k.size()
	var mode := int(sharp[i]) if i < sharp.size() else 0
	if mode == 2:
		var tv := tout if out else tin
		if i < tv.size():
			return tv[i]
	var has_prev := closed or i > 0
	var has_next := closed or i < n - 1
	var prev := k[(i - 1 + n) % n]
	var next := k[(i + 1) % n]
	if mode == 1 or mode == 2 or not has_prev or not has_next:
		# (a corner or an end: along the bend of the next two points that way, as a smooth run keeps it to
		# its end - straight when the next is a corner too: a straight side)
		var dir_ok := has_next if out else has_prev
		if not dir_ok:
			return (next - k[i]) if has_next else (k[i] - prev)
		var i1 := (i + 1) % n if out else (i - 1 + n) % n
		var i2 := (i + 2) % n if out else (i - 2 + n) % n
		var far_ok := closed or (i + 2 < n if out else i - 2 >= 0)
		var m1 := int(sharp[i1]) if i1 < sharp.size() else 0
		if not far_ok or m1 == 1 or (not closed and (i1 == 0 or i1 == n - 1)):
			return (k[i1] - k[i]) if out else (k[i] - k[i1])
		var d := (-3.0 * k[i] + 4.0 * k[i1] - k[i2]) * 0.5
		return d if out else -d
	return (next - prev) * 0.5


## A centripetal Catmull-Rom spline through `k` (`per` points a span).
static func catmull(k: PackedVector3Array, closed: bool, per := 12) -> PackedVector3Array:
	var n := k.size()
	if n < 3:
		return k.duplicate()
	var out := PackedVector3Array()
	var spans := n if closed else n - 1
	for s in spans:
		var p1 := k[s]
		var p2 := k[(s + 1) % n]
		# (an open end: a point beyond it carrying on the bend of the last three - an arc stays round
		# to its end, not straightened)
		var p0 := k[(s - 1 + n) % n] if (closed or s > 0) else _beyond(k[0], k[1], k[2])
		var p3 := k[(s + 2) % n] if (closed or s + 2 < n) else _beyond(k[n - 1], k[n - 2], k[n - 3])
		var t0 := 0.0
		var t1 := t0 + maxf(sqrt(p0.distance_to(p1)), 1e-4)
		var t2 := t1 + maxf(sqrt(p1.distance_to(p2)), 1e-4)
		var t3 := t2 + maxf(sqrt(p2.distance_to(p3)), 1e-4)
		for i in per:
			var t := lerpf(t1, t2, float(i) / per)
			var a1 := p0 * ((t1 - t) / (t1 - t0)) + p1 * ((t - t0) / (t1 - t0))
			var a2 := p1 * ((t2 - t) / (t2 - t1)) + p2 * ((t - t1) / (t2 - t1))
			var a3 := p2 * ((t3 - t) / (t3 - t2)) + p3 * ((t - t2) / (t3 - t2))
			var b1 := a1 * ((t2 - t) / (t2 - t0)) + a2 * ((t - t0) / (t2 - t0))
			var b2 := a2 * ((t3 - t) / (t3 - t1)) + a3 * ((t - t1) / (t3 - t1))
			out.append(b1 * ((t2 - t) / (t2 - t1)) + b2 * ((t - t1) / (t2 - t1)))
	if not closed:
		out.append(k[n - 1])
	return out


## The run of points `piece` as an exact arc when they all lie on one circle (through its ends and
## middle point; [] - they don't: a spline then).
static func _arc_run(piece: PackedVector3Array) -> PackedVector3Array:
	var a := piece[0]
	var b := piece[piece.size() - 1]
	var mid := piece[piece.size() / 2]
	var ctr := circumcentre(a, mid, b)
	if ctr == Vector3.INF:
		return PackedVector3Array()
	var r := a.distance_to(ctr)
	var tol := maxf(r * 4e-3, 1e-5)   # (a boolean's corners lie on the outline's straight sides: up to ~0.12% of r inside the circle)
	var nn := (mid - a).cross(b - a)
	for q in piece:
		if absf(q.distance_to(ctr) - r) > tol or absf((q - a).dot(nn.normalized())) > tol:
			return PackedVector3Array()
	var ang := (a - ctr).angle_to(mid - ctr) + (mid - ctr).angle_to(b - ctr)
	return arc3(a, b, mid, maxi(4, int(ceil(rad_to_deg(ang) / 4.0))))


## A point beyond end `a` carrying on the bend of `a`, `b`, `c` (the circle through them, as far
## before `a` as `b` is after it; in a row: straight on).
static func _beyond(a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ctr := circumcentre(a, b, c)
	var nn := (b - a).cross(c - a)
	if ctr == Vector3.INF or nn.length() < 1e-12:
		return a * 2.0 - b
	nn = nn.normalized()
	var ang := (a - ctr).signed_angle_to(b - ctr, nn)
	return ctr + (a - ctr).rotated(nn, -ang)


## A circle round `c` of radius `r` in the plane facing `n`, starting towards `start`.
static func circle_pts(c: Vector3, r: float, n: Vector3, start: Vector3, count := 64) -> PackedVector3Array:
	var nn := n.normalized()
	var u := (start - nn * start.dot(nn))
	u = u.normalized() if u.length() > 1e-6 else _any_perp(nn)
	var v := nn.cross(u)
	var out := PackedVector3Array()
	for i in count:
		var a := TAU * i / count
		out.append(c + (u * cos(a) + v * sin(a)) * r)
	return out


## The arc from `a` to `b` through `m` (a straight line if the three are in a row).
static func arc3(a: Vector3, b: Vector3, m: Vector3, count := 48) -> PackedVector3Array:
	var ctr := circumcentre(a, m, b)
	if ctr == Vector3.INF:
		return PackedVector3Array([a, b])
	var n := (m - a).cross(b - a).normalized()
	var u := (a - ctr).normalized()
	var v := n.cross(u)
	var r := a.distance_to(ctr)
	var ang_b := fposmod(atan2((b - ctr).dot(v), (b - ctr).dot(u)), TAU)
	var out := PackedVector3Array()
	for i in count + 1:
		var t := ang_b * i / count
		out.append(ctr + (u * cos(t) + v * sin(t)) * r)
	return out


## The centre of the circle through three points (INF: they're in a row).
static func circumcentre(a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab := b - a
	var ac := c - a
	var n := ab.cross(ac)
	var d := 2.0 * n.length_squared()
	if d < 1e-12:
		return Vector3.INF
	return a + (n.cross(ab) * ac.length_squared() + ac.cross(n) * ab.length_squared()) / d


static func _any_perp(n: Vector3) -> Vector3:
	var a := Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT
	return n.cross(a).normalized()


## A polyline with its corners rounded: corner i by radii[i] (an arc tangent to both sides).
static func _rounded(k: PackedVector3Array, radii: PackedFloat32Array, closed: bool, n: Vector3) -> PackedVector3Array:
	var m := k.size()
	if radii.is_empty() or m < 3:
		return k.duplicate()   # (a copy: callers turn it round - never the curve's own points)
	var out := PackedVector3Array()
	for i in m:
		var r := radii[i] if i < radii.size() else 0.0
		var ends := (i == 0 or i == m - 1) and not closed
		if r <= 1e-6 or ends:
			out.append(k[i])
			continue
		var p := k[i]
		var a := k[(i - 1 + m) % m]
		var b := k[(i + 1) % m]
		var da := (a - p).normalized()
		var db := (b - p).normalized()
		var cosang := clampf(da.dot(db), -1.0, 1.0)
		var half := acos(cosang) * 0.5
		if half < 1e-3 or half > PI * 0.5 - 1e-3:
			out.append(p)
			continue
		# (the tangent points: as far back as the radius needs, no further than half a side)
		var back := r / tan(half)
		var lim := minf(p.distance_to(a), p.distance_to(b)) * 0.5
		if back > lim:
			back = lim
			r = back * tan(half)
		if r < 1e-6 or (da + db).length() < 1e-6:
			out.append(p)   # (a point on top of its neighbour, or no room: left sharp)
			continue
		var t0 := p + da * back
		var t1 := p + db * back
		var ctr := p + (da + db).normalized() * (r / sin(half))
		var steps := maxi(3, int(ceil((PI - 2.0 * half) / deg_to_rad(10.0))))
		var u := (t0 - ctr).normalized()
		var ax := (t0 - ctr).cross(t1 - ctr).normalized()
		var sweep := (PI - 2.0 * half)
		for s in steps + 1:
			out.append(ctr + u.rotated(ax, sweep * s / steps) * r)
	return out


static func plane_of(mode: String, cam_basis := Basis()) -> Dictionary:
	match mode:
		"front": return _plane(Vector3.ZERO, Vector3.BACK, Vector3.RIGHT)
		"side": return _plane(Vector3.ZERO, Vector3.RIGHT, Vector3.BACK * -1.0)
		"view": return _plane(Vector3.ZERO, cam_basis.z, cam_basis.x)
	return _plane(Vector3.ZERO, Vector3.UP, Vector3.RIGHT)


static func _plane(o: Vector3, n: Vector3, u: Vector3) -> Dictionary:
	n = n.normalized()
	u = (u - n * u.dot(n))
	u = u.normalized() if u.length() > 1e-6 else _any_perp(n)
	return {"o": o, "n": n, "u": u, "v": n.cross(u)}


## Every curve id recipe `spec` uses.
static func spec_ids(spec: Dictionary) -> Array:
	var out: Array = (spec.get("ids", []) as Array).duplicate()
	if int(spec.get("axis", -1)) >= 0:
		out.append(spec["axis"])
	return out


## The step at `path` (keys "a" / "b" down a boolean's sides) of recipe `spec`.
static func node_at(spec: Dictionary, path: Array) -> Dictionary:
	var n := spec
	for k in path:
		n = n.get(k, {})
	return n


## Recipe `spec` with the step at `path` replaced by `node` (a new copy).
static func with_node(spec: Dictionary, path: Array, node: Dictionary) -> Dictionary:
	if path.is_empty():
		return node.duplicate(true)
	var out := spec.duplicate(true)
	out[path[0]] = with_node(spec.get(path[0], {}), path.slice(1), node)
	return out


## `n` is a part - a group of solids / meshes (made here, or read back from a glb: its extras say so).
static func is_group(n: Node) -> bool:
	if n == null or not n is Node3D or n is MeshInstance3D:
		return false
	if n.has_meta("part_group"):
		return true
	var ex = n.get_meta("extras", {})
	return ex is Dictionary and bool(ex.get("atrapos_group", false))


## The mesh `p` shows, as its edges made it: a painted one (ct_mesh_ops: its zones' borders cut finer - more
## triangles) gives the one it was painted from, the same triangles as the stored mesh, corner by corner.
static func shown_mesh(p: MeshInstance3D) -> Mesh:
	if p.mesh != null and p.mesh.has_meta("paint_of"):
		var m: Variant = p.mesh.get_meta("paint_of")
		if m is Mesh:
			return m
	return p.mesh


## Does mesh `m` carry vertex colours (a generator's paint: the empire hull shader reads its zones from them)?
static func _has_colors(m: Mesh) -> bool:
	return m != null and m.get_surface_count() > 0 and (LodKit.fmt(m, 0) & Mesh.ARRAY_FORMAT_COLOR) != 0


## Every edge id recipe `spec` is made from - the edges of its booleans' other sides too (into `out`).
static func all_ids(spec: Dictionary, out := {}) -> Dictionary:
	_own(spec, Transform3D(), out)
	for k in spec:
		if str(k) in ["mesh", "c0", "chains", "fv", "mats", "ids", "orig", "res_stack"]:
			continue
		var v: Variant = spec[k]
		if v is Dictionary:
			all_ids(v, out)
		elif v is Array:
			for e in v:
				if e is Dictionary:
					all_ids(e, out)
	return out


## The 2D boolean of closed curves on one plane (static: tests call it): new closed line curves -
## outlines, and holes (wound the other way) where one's left inside another. [] - not on one plane,
## or nothing left.
static func curve_bool(cs: Array, op: String, ops := []) -> Array:
	if cs.size() < 2:
		return []
	# (worked out on the first curve's plane: the others projected onto it along its normal - on a
	# parallel plane, lifted or lowered, they land as they are; at an angle, as seen square-on from it;
	# edge-on, they'd be a line: left out - projectable() says which)
	var n: Vector3 = (cs[0].get("n", Vector3.UP) as Vector3).normalized()
	var o: Vector3 = (cs[0]["ctrl"] as PackedVector3Array)[0]
	var u := _any_perp(n)
	var v := n.cross(u)
	var polys := []
	var used := []
	for ci in cs.size():
		var c: Dictionary = cs[ci]
		var f := PackedVector2Array()
		for q in sample(c):
			f.append(Vector2((q - o).dot(u), (q - o).dot(v)))
		if ci > 0 and not projectable(c, n):
			continue
		polys.append(f)
		used.append(_flat_copy(c, n, o) if _parallel(c, n) else {})
	if polys.size() < 2:
		return []
	var outers: Array = [polys[0]]
	var holes: Array = []
	for k in range(1, polys.size()):
		var p: PackedVector2Array = polys[k]
		var next := []
		match (str(ops[k]) if k < ops.size() else op):
			"union":
				var merged := p
				for ol: PackedVector2Array in outers:
					var r := Geometry2D.merge_polygons(ol, merged)
					var outs := r.filter(func(q): return not Geometry2D.is_polygon_clockwise(q))
					if outs.size() == 1:
						merged = outs[0]
						holes.append_array(r.filter(func(q): return Geometry2D.is_polygon_clockwise(q)))
					else:
						next.append(ol)   # (apart: kept as it is)
				next.append(merged)
			"subtract":
				for ol: PackedVector2Array in outers:
					for q in Geometry2D.clip_polygons(ol, p):
						(holes if Geometry2D.is_polygon_clockwise(q) else next).append(q)
			"intersect":
				for ol: PackedVector2Array in outers:
					for q in Geometry2D.intersect_polygons(ol, p):
						if not Geometry2D.is_polygon_clockwise(q):
							next.append(q)
		outers = next
	var out := []
	for f: PackedVector2Array in outers + holes:
		# (one of the curves come through whole - a hole inside, an outline untouched: that curve
		# itself, as it was - a circle stays a circle)
		var same := _same_curve(f, polys, used)
		if not same.is_empty():
			out.append(same)
			continue
		var c := fit_path(_tidy(f))
		if c.is_empty():
			continue
		var k3 := PackedVector3Array()
		for q: Vector2 in c["pts"]:
			k3.append(o + u * q.x + v * q.y)
		var e := {"kind": "path" if c["curved"] else "line", "ctrl": k3, "closed": true, "n": n}
		if c["curved"]:
			e["sharp"] = c["sharp"]
		out.append(e)
	return out


## The curve of `cs` whose outline `f` is (its 2D outline in `polys`: the same area, every point of
## `f` on it) - a copy of it ({} - none).
static func _same_curve(f: PackedVector2Array, polys: Array, cs: Array) -> Dictionary:
	var af := absf(_area2(f))
	for i in polys.size():
		var pf: PackedVector2Array = polys[i]
		var ap := absf(_area2(pf))
		if absf(af - ap) > maxf(ap, 1e-9) * 1e-3:
			continue
		var on := true
		for q in f:
			var best := INF
			for k in pf.size():
				best = minf(best, Geometry2D.get_closest_point_to_segment(q, pf[k], pf[(k + 1) % pf.size()]).distance_squared_to(q))
			if best > 1e-8:
				on = false
				break
		if on and not (cs[i] as Dictionary).is_empty():
			return (cs[i] as Dictionary).duplicate(true)
	return {}


## `c` on a plane parallel to the one facing `n` through `o`: its points brought onto that plane (it
## keeps its shape - a lifted circle lands as the same circle).
static func _flat_copy(c: Dictionary, n: Vector3, o: Vector3) -> Dictionary:
	var out := c.duplicate(true)
	var k: PackedVector3Array = (c["ctrl"] as PackedVector3Array).duplicate()
	for j in k.size():
		k[j] -= n * (k[j] - o).dot(n)
	out["ctrl"] = k
	out["n"] = n if (c.get("n", Vector3.UP) as Vector3).dot(n) >= 0.0 else -n
	return out


static func _parallel(c: Dictionary, n: Vector3) -> bool:
	return absf((c.get("n", Vector3.UP) as Vector3).normalized().dot(n)) > 0.999


## `c` seen along `n` still has an area (it isn't standing edge-on to the plane).
static func projectable(c: Dictionary, n: Vector3) -> bool:
	var u := _any_perp(n)
	var v := n.cross(u)
	var f := PackedVector2Array()
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for q in sample(c):
		var p := Vector2(q.dot(u), q.dot(v))
		f.append(p)
		lo = lo.min(p)
		hi = hi.max(p)
	var size := maxf((hi - lo).length(), 1e-9)
	return absf(_area2(f)) > size * size * 1e-3


static func _area2(f: PackedVector2Array) -> float:
	var a := 0.0
	for i in f.size():
		a += f[i].cross(f[(i + 1) % f.size()])
	return a * 0.5


## A dense closed outline (from a boolean) as few points as keep its shape: its corners (a turn over
## 25°) and the ends of its straight sides kept and marked sharp; along a curved stretch a point each
## ~40° of turning (the path's spline runs smooth through them). {pts, sharp, curved} ({} - too small).
static func fit_path(f: PackedVector2Array) -> Dictionary:
	var m := f.size()
	if m < 3:
		return {}
	var turn := PackedFloat32Array()
	for i in m:
		var a := f[(i - 1 + m) % m]
		var b := f[i]
		var c := f[(i + 1) % m]
		turn.append((b - a).angle_to(c - b))
	# straight sides: corner to corner, or far longer than the sides beside it (a curve's sides are
	# about as long as their neighbours, however big it is), or barely turning at either end
	var lens := PackedFloat32Array()
	for i in m:
		lens.append(f[i].distance_to(f[(i + 1) % m]))
	var corner := deg_to_rad(25.0)
	var straight := PackedByteArray()
	for i in m:
		var j := (i + 1) % m
		var ends_corners := absf(turn[i]) > corner and absf(turn[j]) > corner
		# (compared with the sides it joins smoothly - not across a corner, where a boolean leaves slivers)
		var near := 0.0
		if absf(turn[i]) <= corner:
			near = maxf(near, lens[(i - 1 + m) % m])
		if absf(turn[j]) <= corner:
			near = maxf(near, lens[j])
		var longer := near > 0.0 and lens[i] > 3.0 * near
		var flat := absf(turn[i]) < deg_to_rad(1.0) and absf(turn[j]) < deg_to_rad(1.0)
		straight.append(1 if ends_corners or longer or flat else 0)
	var keep := PackedByteArray()
	keep.resize(m)
	var sharp := PackedByteArray()
	sharp.resize(m)
	var curved := false
	for i in m:
		var prev_straight := straight[(i - 1 + m) % m] == 1
		var next_straight := straight[i] == 1
		if absf(turn[i]) > deg_to_rad(25.0) or prev_straight != next_straight or (prev_straight and next_straight and absf(turn[i]) > deg_to_rad(1.0)):
			keep[i] = 1
			sharp[i] = 1
		if not next_straight:
			curved = true
	# each curved stretch (between two corners - or the whole loop if it has none) gets points spread
	# evenly along its turning: a point per ~35°, at least one in its middle (a short arc needs it to
	# stay round)
	var corners := PackedInt32Array()
	for i in m:
		if sharp[i] == 1:
			corners.append(i)
	if corners.is_empty():
		corners.append(0)
		keep[0] = 1
	for ci in corners.size():
		var a := corners[ci]
		var b := corners[(ci + 1) % corners.size()]
		var span := (b - a + m) % m
		if span == 0:
			span = m   # (one corner: the whole loop)
		if span < 2 or straight[a] == 1:
			continue
		# the turning so far at each point inside the stretch
		var cum := PackedFloat32Array()
		var tot := 0.0
		for t in range(1, span):
			tot += absf(turn[(a + t) % m])
			cum.append(tot)
		tot += absf(turn[b]) * 0.0
		var whole := tot + 1e-9
		var parts := maxi(2, int(ceil(whole / deg_to_rad(35.0))))
		# (a stretch on one circle - an arc of a circle the boolean cut: its two ends and its middle are
		# enough, the path draws it as that exact arc)
		var run := PackedVector3Array()
		for t in span + 1:
			var q := f[(a + t) % m]
			run.append(Vector3(q.x, q.y, 0.0))
		if not _arc_run(run).is_empty():
			parts = 2
		for j in range(1, parts):
			var want := whole * j / parts
			var best := 0
			for t in cum.size():
				if absf(cum[t] - want) < absf(cum[best] - want):
					best = t
			keep[(a + 1 + best) % m] = 1
	var pts := PackedVector2Array()
	var sh := PackedByteArray()
	for i in m:
		if keep[i] == 1:
			pts.append(f[i])
			sh.append(sharp[i])
	if pts.size() < 3:
		return {}
	return {"pts": pts, "sharp": sh, "curved": curved}


## A polygon without repeated points or points on a straight line between their neighbours.
static func _tidy(f: PackedVector2Array) -> PackedVector2Array:
	# (points nearly on top of each other - an offset's or a clip's pairs, a fraction of a millimetre
	# apart - made one: each would read as a corner)
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for q in f:
		lo = lo.min(q)
		hi = hi.max(q)
	var tol := maxf(1e-6, (hi - lo).length() * 2e-3)
	var merged := PackedVector2Array()
	for q in f:
		if merged.is_empty() or q.distance_to(merged[merged.size() - 1]) >= tol:
			merged.append(q)
	while merged.size() > 3 and merged[0].distance_to(merged[merged.size() - 1]) < tol:
		merged.remove_at(merged.size() - 1)
	f = merged
	var out := PackedVector2Array()
	var m := f.size()
	for i in m:
		var a := f[(i - 1 + m) % m]
		var b := f[i]
		var c := f[(i + 1) % m]
		if b.distance_to(a) < 1e-6:
			continue
		if absf((b - a).normalized().cross((c - b).normalized())) < 1e-4 and (b - a).dot(c - b) > 0.0:
			continue
		out.append(b)
	return out


## The solid between edge loops: loops [[bottom curve, top curve]...] (the first the outline, the rest
## holes); `ext`: each end pushed out that much further (a cutter's).
static func loft_piece(loops: Array, ext := 0.0) -> ArrayMesh:
	if loops.is_empty():
		return null
	var b := Shapes.B.new()
	var rings := []   # [bottom points, top points] each loop, matched point for point
	for L in loops:
		var sb := sample(L[0])
		var st := sample(L[1])
		if sb.size() < 3 or st.size() < 3:
			return null
		var m := maxi(sb.size(), st.size())
		if sb.size() != m:
			sb = _resample_loop(sb, m)
		if st.size() != m:
			st = _resample_loop(st, m)
		rings.append([sb, _matched(sb, st, (L[0].get("n", Vector3.UP) as Vector3).normalized())])
	var up := (_middle(rings[0][1]) - _middle(rings[0][0]))
	var n: Vector3 = (loops[0][0].get("n", Vector3.UP) as Vector3).normalized()
	if up.dot(n) < 0.0:
		n = -n
	if ext > 0.0:
		for r in rings:
			var lb: PackedVector3Array = r[0]
			var lt: PackedVector3Array = r[1]
			for i in lb.size():
				lb[i] -= n * ext
				lt[i] += n * ext
			r[0] = lb
			r[1] = lt
	var outer_b: PackedVector3Array
	var outer_t: PackedVector3Array
	var holes_b := []
	var holes_t := []
	for li in rings.size():
		var sb: PackedVector3Array = rings[li][0]
		var st: PackedVector3Array = rings[li][1]
		var hole := li > 0
		if (_winding(sb, n) < 0.0) != hole:   # (the outline turning left about up, its holes right: walls face out)
			sb.reverse()
			st.reverse()
		var P := []
		for i in sb.size():
			P.append(PackedVector3Array([sb[i], st[i]]))
		P.append(P[0])
		b.sheet(P, _creases(sb, true), PackedInt32Array(), true)
		if hole:
			holes_b.append(sb)
			holes_t.append(st)
		else:
			outer_b = sb
			outer_t = st
	var u := (outer_b[1] - outer_b[0]).normalized()
	cap(b, keyhole(outer_b, holes_b), -n, u)
	cap(b, keyhole(outer_t, holes_t), n, u)
	return _commit(b, true)


## Top loop `st` matched to bottom loop `sb` point for point: going round the same way, starting where
## it lines up best (each wall runs straight up, not twisted - however the two curves were drawn).
static func _matched(sb: PackedVector3Array, st: PackedVector3Array, n: Vector3) -> PackedVector3Array:
	var out := st.duplicate()
	if (_winding(sb, n) < 0.0) != (_winding(out, n) < 0.0):
		out.reverse()
	var m := out.size()
	var cb := _middle(sb)
	var ct := _middle(out)
	var best := 0
	var best_d := INF
	for off in m:
		var d := 0.0
		for i in m:
			var a := sb[i] - cb
			var b := out[(i + off) % m] - ct
			d += (a - n * a.dot(n)).distance_squared_to(b - n * b.dot(n))
			if d >= best_d:
				break
		if d < best_d:
			best_d = d
			best = off
	var r := PackedVector3Array()
	for i in m:
		r.append(out[(i + best) % m])
	return r


## A closed loop of points resampled to `m` points spread evenly along it.
static func _resample_loop(s: PackedVector3Array, m: int) -> PackedVector3Array:
	var lens := PackedFloat32Array([0.0])
	for i in s.size():
		lens.append(lens[i] + s[i].distance_to(s[(i + 1) % s.size()]))
	var total := lens[lens.size() - 1]
	var out := PackedVector3Array()
	var k := 0
	for j in m:
		var d := total * j / m
		while k < s.size() - 1 and lens[k + 1] < d:
			k += 1
		var w := (d - lens[k]) / maxf(lens[k + 1] - lens[k], 1e-9)
		out.append(s[k].lerp(s[(k + 1) % s.size()], w))
	return out


## A baked solid's mesh: its curves at their levels (each curve's plane up its height; outlines
## adding, holes - "cut" - taking away), the levels stacked: each level's walls, and its floor and
## roof only where the level below / above doesn't cover it - one closed solid, no booleans.
static func baked_mesh(spec: Dictionary, cs: Array) -> ArrayMesh:
	if cs.is_empty():
		return null
	var n: Vector3 = (cs[0].get("n", Vector3.UP) as Vector3).normalized()
	var u := _any_perp(n)
	var v := n.cross(u)
	var roles: Dictionary = spec.get("roles", {}) if spec.get("roles") is Dictionary else {}
	var per: Dictionary = spec.get("per", {}) if spec.get("per") is Dictionary else {}
	var prs := []   # each curve: its outline, the heights it spans, adds or cuts
	for c: Dictionary in cs:
		var s := sample(c)
		if s.size() < 3 or not c.get("closed", false):
			continue
		var f := PackedVector2Array()
		var off := PackedFloat32Array()   # (each point's height off the curve's plane - a point lifted or lowered)
		var s0 := _plane_height(s, n)
		for q in s:
			f.append(Vector2(q.dot(u), q.dot(v)))
			off.append(q.dot(n) - s0)
		if Geometry2D.is_polygon_clockwise(f):
			f.reverse()
			off.reverse()
		var id := str(int(c.get("id", -1)))
		var h := float((per.get(id, {}) as Dictionary).get("value", spec.get("value", 0.0)))
		if absf(h) < 1e-6:
			continue
		prs.append({"f": f, "off": off, "lo": minf(s0, s0 + h), "hi": maxf(s0, s0 + h), "cut": str(roles.get(id, "add")) == "cut"})
	# the levels: between each two heights where one starts or ends (the same curves at work: one level)
	var hs := []
	for pr: Dictionary in prs:
		for t in [pr["lo"], pr["hi"]]:
			if not hs.any(func(q): return absf(q - t) < 1e-6):
				hs.append(t)
	hs.sort()
	var levels := []
	for i in range(hs.size() - 1):
		var mid := (float(hs[i]) + float(hs[i + 1])) * 0.5
		var key := []
		for k in prs.size():
			if prs[k]["lo"] < mid and mid < prs[k]["hi"]:
				key.append(k)
		if not levels.is_empty() and levels.back()["key"] == key:
			levels.back()["hi"] = hs[i + 1]
			continue
		levels.append({"lo": hs[i], "hi": hs[i + 1], "key": key})
	for L: Dictionary in levels:
		var adds := []
		var cuts := []
		for k in L["key"]:
			(cuts if prs[k]["cut"] else adds).append({"o": prs[k]["f"], "h": []})
		L["r"] = _rs_sub(_rs_union([], adds), cuts)
	levels = levels.filter(func(L): return not (L["r"] as Array).is_empty())
	var b := Shapes.B.new()
	var to3 := func(f: PackedVector2Array, t: float) -> PackedVector3Array:
		var o := PackedVector3Array()
		for q in f:
			o.append(u * q.x + v * q.y + n * t)
		return o
	for i in levels.size():
		var L: Dictionary = levels[i]
		var lo: float = L["lo"]
		var hi: float = L["hi"]
		var h := hi - lo
		for r: Dictionary in L["r"]:   # (walls: the outline facing out, its holes in)
			var loops: Array = [[to3.call(r["o"], lo), false]]
			for hl in r["h"]:
				loops.append([to3.call(hl, lo), true])
			for lp in loops:
				var loop: PackedVector3Array = lp[0]
				if (_winding(loop, n) < 0.0) != bool(lp[1]):
					loop.reverse()
				var P := []
				for q in loop:
					P.append(PackedVector3Array([q, q + n * h]))
				P.append(P[0])
				b.sheet(P, _creases(loop, true), PackedInt32Array(), true)
		var below: Array = levels[i - 1]["r"] if i > 0 and absf(float(levels[i - 1]["hi"]) - lo) < 1e-5 else []
		var above: Array = levels[i + 1]["r"] if i + 1 < levels.size() and absf(float(levels[i + 1]["lo"]) - hi) < 1e-5 else []
		for side in [[_rs_sub(L["r"], below), lo, -n], [_rs_sub(L["r"], above), hi, n]]:
			for r: Dictionary in side[0]:
				var outer: PackedVector3Array = to3.call(r["o"], side[1])
				if _winding(outer, n) < 0.0:
					outer.reverse()
				var holes := []
				for hl in r["h"]:
					var h3: PackedVector3Array = to3.call(hl, side[1])
					if _winding(h3, n) > 0.0:
						h3.reverse()
					holes.append(h3)
				cap(b, keyhole(outer, holes), side[2], u)
	var m := _commit(b, true)
	var lifted := false
	for pr: Dictionary in prs:
		for o in (pr["off"] as PackedFloat32Array):
			if absf(o) > 1e-6:
				lifted = true
	return _lifted(m, prs, n, u, v) if m != null and lifted else m


## The curve's height on its plane (most of its points': one point lifted doesn't move the plane).
static func _plane_height(s: PackedVector3Array, n: Vector3) -> float:
	var hs := []
	for q in s:
		hs.append(q.dot(n))
	hs.sort()
	return hs[hs.size() / 2]


## A baked solid's mesh with its curves' lifted points: every point of it on a curve's edge (in the
## heights that curve's extrusion spans) moved up / down as much as the curve is there - its walls
## follow the point, the faces beside it tilt to meet it. Shaded again.
static func _lifted(m: ArrayMesh, prs: Array, n: Vector3, u: Vector3, v: Vector3) -> ArrayMesh:
	var a: Array = m.surface_get_arrays(0)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in vs.size():
		var q := vs[i]
		var p2 := Vector2(q.dot(u), q.dot(v))
		var t := q.dot(n)
		var best := 1e-4
		var lift := 0.0
		for pr: Dictionary in prs:
			if t < float(pr["lo"]) - 1e-5 or t > float(pr["hi"]) + 1e-5:
				continue
			var f: PackedVector2Array = pr["f"]
			var off: PackedFloat32Array = pr["off"]
			for k in f.size():
				var a2 := f[k]
				var b2 := f[(k + 1) % f.size()]
				var c2 := Geometry2D.get_closest_point_to_segment(p2, a2, b2)
				var d := c2.distance_to(p2)
				if d < best:
					best = d
					var w := c2.distance_to(a2) / maxf(a2.distance_to(b2), 1e-9)
					lift = lerpf(off[k], off[(k + 1) % f.size()], w)
		if lift != 0.0:
			vs[i] = q + n * lift
	a[Mesh.ARRAY_VERTEX] = vs
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	out.surface_set_material(0, m.surface_get_material(0))
	return auto_smooth(out)


## Curves `cs` combined by their roles (curve id -> "add" / "cut"; add if not given) into the outlines
## (and holes) they make together: the added ones joined, the cut ones taken away - on the first added
## one's plane. (An extrusion or fill with roles: one clean solid, made again from them live.)
static func combined(cs: Array, roles: Dictionary) -> Array:
	var adds := []
	var cuts := []
	for c in cs:
		if str(roles.get(str(int(c.get("id", -1))), "add")) == "cut":
			cuts.append(c)
		else:
			adds.append(c)
	if adds.is_empty():
		return []
	if adds.size() == 1 and cuts.is_empty():
		return adds
	var ops := ["union"]
	for i in range(1, adds.size()):
		ops.append("union")
	for i in cuts.size():
		ops.append("subtract")
	return curve_bool(adds + cuts, "union", ops)


## Curves joined into the outlines they make together (overlapping ones as one, so their extrusion is a
## clean solid); one curve as it is.
static func _joined(cs: Array) -> Array:
	if cs.size() < 2:
		return cs
	var j := combined(cs, {})
	return j if not j.is_empty() else cs


## A boolean's mesh shaded again (its faces come out lit flat - a round wall faceted): faces meeting at
## under `deg` share their normals (smooth), sharper edges stay crisp. Each surface kept (its material).
static func auto_smooth(m: ArrayMesh, deg := 35.0) -> ArrayMesh:
	if m == null:
		return null
	var lim := cos(deg_to_rad(deg))
	var out := ArrayMesh.new()
	for si in m.get_surface_count():
		var a: Array = m.surface_get_arrays(si)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var tn := PackedVector3Array()   # each triangle's normal
		var ang := PackedFloat32Array()   # each triangle's angle at each corner
		var at := {}   # position -> its triangles' corners (triangle * 3 + corner)
		for t in range(0, ix.size(), 3):
			var p0 := v[ix[t]]
			var p1 := v[ix[t + 1]]
			var p2 := v[ix[t + 2]]
			tn.append((p2 - p0).cross(p1 - p0).normalized())   # (Godot's clockwise fronts: this points out)
			var ps := [p0, p1, p2]
			for k in 3:
				var e1: Vector3 = ps[(k + 1) % 3] - ps[k]
				var e2: Vector3 = ps[(k + 2) % 3] - ps[k]
				ang.append(e1.angle_to(e2) if e1.length() > 1e-12 and e2.length() > 1e-12 else 0.0)
				var key := Vector3i((v[ix[t + k]] * 1e5).round())
				if not at.has(key):
					at[key] = PackedInt32Array()
				(at[key] as PackedInt32Array).append(t + k)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for t in range(0, ix.size(), 3):
			var own := tn[t / 3]
			for k in 3:
				var key := Vector3i((v[ix[t + k]] * 1e5).round())
				var n := Vector3.ZERO
				for o in (at[key] as PackedInt32Array):
					# (each face at this point counted by its angle there - a long thin sliver, its
					# corner a sliver of an angle, hardly at all - if it's near enough this face)
					var fo := tn[o / 3]
					if fo.dot(own) >= lim:
						n += fo * ang[o]
				st.set_normal(n.normalized() if n.length() > 1e-12 else own)
				if not uv.is_empty():
					st.set_uv(uv[ix[t + k]])
				st.add_vertex(v[ix[t + k]])
		st.index()
		if not uv.is_empty():
			st.generate_tangents()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
		out.surface_set_material(out.get_surface_count() - 1, m.surface_get_material(si))
	return out


## Curves extruded `v` (both ways: half each side of their plane).
static func _ext(cs: Array, v: float, both: bool) -> ArrayMesh:
	if both:
		var mid := []
		for c in cs:
			var n: Vector3 = (c.get("n", Vector3.UP) as Vector3).normalized()
			mid.append(baked(c, Transform3D(Basis(), -n * v * 0.5)))
		return extrude_mesh(mid, v)
	return extrude_mesh(cs, v)


## The axis a profile revolves about with no axis line picked: the model's Y through the origin -
## or, for a curve drawn flat on the ground, the X line at its height.
static func default_axis(c: Dictionary) -> Array:
	var n: Vector3 = c.get("n", Vector3.UP)
	if absf(n.normalized().dot(Vector3.UP)) > 0.9:
		var k0: Vector3 = (c["ctrl"] as PackedVector3Array)[0]
		return [Vector3(0, k0.y, 0), Vector3.RIGHT, -1]
	return [Vector3.ZERO, Vector3.UP, -1]


## What a solid's mesh is made from, as text (the same text: no need to make it again).
## A recipe holding the baked solid whose net is `net`.
static func _holds_spec(spec: Dictionary, net: int) -> bool:
	return str(spec.get("kind", "")) == "edges" and int(spec.get("net", 0)) == net


## A builder's mesh, turned outward (a closed one by its volume's sign).
static func _commit(b: Shapes.B, closed: bool) -> ArrayMesh:
	if b.idx.is_empty():
		return null
	if closed:
		var vol := 0.0
		for t in range(0, b.idx.size(), 3):
			vol += b.v[b.idx[t]].dot(b.v[b.idx[t + 1]].cross(b.v[b.idx[t + 2]]))
		if vol < 0.0:
			for t in range(0, b.idx.size(), 3):
				var x := b.idx[t + 1]
				b.idx[t + 1] = b.idx[t + 2]
				b.idx[t + 2] = x
			for i in b.n.size():
				b.n[i] = -b.n[i]
	var a := b.commit()
	if a.is_empty():
		return null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.set_meta("arrays", a)   # (its data, as made: read on a worker without asking the renderer - ECurveKit.arrays_of)
	return m


## Corners sharper than 35° in a loop of points (their indices): they crease.
static func _creases(s: PackedVector3Array, closed: bool) -> PackedInt32Array:
	var out := PackedInt32Array()
	var m := s.size()
	for k in m:
		if not closed and (k == 0 or k == m - 1):
			continue
		var a := (s[k] - s[(k - 1 + m) % m]).normalized()
		var b := (s[(k + 1) % m] - s[k]).normalized()
		if a.dot(b) < cos(deg_to_rad(35.0)):
			out.append(k)
	return out


## Each curve pushed `h` along its plane's normal: a closed one a capped solid, an open one a wall.
static func extrude_mesh(cs: Array, h: float) -> ArrayMesh:
	if absf(h) < 1e-5:
		return null
	var b := Shapes.B.new()
	var all_closed := true
	var closed_cs := []
	for c in cs:
		if c.get("closed", false):
			closed_cs.append(c)
			continue
		all_closed = false
		var s := sample(c)   # (an open curve: a wall)
		if s.size() < 2:
			continue
		var n: Vector3 = (c.get("n", Vector3.UP) as Vector3).normalized()
		var P := []
		for q in s:
			P.append(PackedVector3Array([q, q + n * h]))
		b.sheet(P, _creases(s, false), PackedInt32Array(), false)
	for r in regions(closed_cs):
		var n: Vector3 = r["n"]
		var outer: PackedVector3Array = r["s"]
		# (the outline turning left about the way it's pushed, its holes right: every wall faces out of
		# the solid, as the caps do)
		if _winding(outer, n) * h < 0.0:
			outer.reverse()
		var holes := []
		for hs: PackedVector3Array in r["holes"]:
			if _winding(hs, n) * h > 0.0:
				hs.reverse()
			holes.append(hs)
		for loop: PackedVector3Array in [outer] + holes:
			var P := []
			for q in loop:
				P.append(PackedVector3Array([q, q + n * h]))
			P.append(P[0])
			b.sheet(P, _creases(loop, true), PackedInt32Array(), true)
		var base := keyhole(outer, holes)
		var top := PackedVector3Array()
		for q in base:
			top.append(q + n * h)
		var u := (outer[1] - outer[0]).normalized()
		cap(b, base, -n * signf(h), u)
		cap(b, top, n * signf(h), u)
	return _commit(b, all_closed)


## Closed curves sorted into regions: each outline with the curves inside it (in its plane) as its holes
## - a curve inside a hole is an outline again. [{s: points, n: normal, holes: [points...]}...]
static func regions(cs: Array) -> Array:
	var loops := []
	for c in cs:
		var s := sample(c)
		if s.size() < 3:
			continue
		var n: Vector3 = (c.get("n", Vector3.UP) as Vector3).normalized()
		loops.append({"s": s, "n": n, "area": absf(_winding(s, n)), "parent": -1})
	for j in loops.size():
		var best := -1
		for i in loops.size():
			if i == j or loops[i]["area"] <= loops[j]["area"]:
				continue
			var ni: Vector3 = loops[i]["n"]
			if absf(ni.dot(loops[j]["n"])) < 0.999:
				continue
			var si: PackedVector3Array = loops[i]["s"]
			var sj: PackedVector3Array = loops[j]["s"]
			if absf((sj[0] - si[0]).dot(ni)) > 1e-4:
				continue
			var u := _any_perp(ni)
			var v := ni.cross(u)
			var flat := PackedVector2Array()
			for q in si:
				flat.append(Vector2((q - si[0]).dot(u), (q - si[0]).dot(v)))
			var inside := true
			for q in [sj[0], sj[sj.size() / 2]]:
				if not Geometry2D.is_point_in_polygon(Vector2((q - si[0]).dot(u), (q - si[0]).dot(v)), flat):
					inside = false
			if inside and (best < 0 or loops[i]["area"] < loops[best]["area"]):
				best = i
		loops[j]["parent"] = best
	var depth := []
	for j in loops.size():
		var d := 0
		var k: int = loops[j]["parent"]
		while k >= 0 and d < 64:
			d += 1
			k = loops[k]["parent"]
		depth.append(d)
	var out := []
	var at := {}
	for j in loops.size():
		if depth[j] % 2 == 0:
			at[j] = out.size()
			out.append({"s": loops[j]["s"], "n": loops[j]["n"], "holes": []})
	for j in loops.size():
		if depth[j] % 2 == 1 and at.has(loops[j]["parent"]):
			out[at[loops[j]["parent"]]]["holes"].append(loops[j]["s"])
	return out


## A flat polygon (an outline joined to its holes by slits - keyhole()) as faces facing `normal`:
## cut into triangles by the editor's own ear clipping, which keeps to a slit's two sides (the
## engine's triangulator strays into holes).
static func cap(b: Shapes.B, pts: PackedVector3Array, normal: Vector3, tex_u: Vector3) -> void:
	if pts.size() < 3:
		return
	var EM: GDScript = load("res://scripts/editor/mesh/edit_mesh.gd")
	var u := tex_u.normalized()
	var v := normal.normalized().cross(u)
	var flat := PackedVector2Array()
	for q in pts:
		flat.append(Vector2(q.dot(u), q.dot(v)))
	var area := 0.0
	for i in flat.size():
		area += flat[i].cross(flat[(i + 1) % flat.size()])
	var order := PackedInt32Array()
	for i in pts.size():
		order.append(i if area > 0.0 else pts.size() - 1 - i)
	var ccw := PackedVector2Array()
	for i in order:
		ccw.append(flat[i])
	var t: PackedInt32Array = EM.ear_clip(ccw)
	var base := b.v.size()
	for q in pts:
		b.add(q, normal.normalized(), Vector2(q.dot(u), q.dot(v)))
	for k in range(0, t.size(), 3):
		b.tri_facing(base + order[t[k]], base + order[t[k + 1]], base + order[t[k + 2]], normal)


## One outline with its holes as a single loop: each hole joined to the outline by a slit from its
## nearest point (a hole winds the other way round; the result triangulates as a plain polygon).
static func keyhole(outer: PackedVector3Array, holes: Array) -> PackedVector3Array:
	var poly := outer.duplicate()
	for hs: PackedVector3Array in holes:
		var best := INF
		var pi := 0
		var hj := 0
		for i in poly.size():
			for j in hs.size():
				var d := poly[i].distance_squared_to(hs[j])
				if d < best:
					best = d
					pi = i
					hj = j
		var np := PackedVector3Array()
		for i in pi + 1:
			np.append(poly[i])
		for k in hs.size() + 1:
			np.append(hs[(hj + k) % hs.size()])
		for i in range(pi, poly.size()):
			np.append(poly[i])
		poly = np
	return poly


## A profile revolved `angle` about the line through `axis[0]` along `axis[1]` in `steps` steps
## (the axis line itself, if one of the curves, left out). Closed profiles make closed solids
## (a full turn); an open one reaching the axis closes there.
static func revolve_mesh(cs: Array, angle: float, steps: int, axis: Array) -> ArrayMesh:
	var b := Shapes.B.new()
	var o: Vector3 = axis[0]
	var ax: Vector3 = (axis[1] as Vector3).normalized()
	var full := angle >= TAU - 1e-4
	var n_steps := maxi(3, int(ceil(steps * angle / TAU)))
	var any_closed := false
	for ci in cs.size():
		var c: Dictionary = cs[ci]
		var s := sample(c)
		var closed: bool = c.get("closed", false)
		any_closed = any_closed or closed
		if s.size() < 2:
			continue
		if not closed:
			# (an end a hair off the axis - a thousandth of the profile's size - put on it: the turn closes there
			# to a point, not a pinhole a boolean can't use as a solid)
			var ext := AABB(s[0], Vector3.ZERO)
			for q in s:
				ext = ext.expand(q)
			var tol := maxf(ext.size.length() * 1e-3, 1e-6)
			for e in [0, s.size() - 1]:
				var off: Vector3 = (s[e] - o) - ax * (s[e] - o).dot(ax)
				if off.length() < tol:
					s[e] -= off
		if closed:
			s.append(s[0])
		var P := []
		for j in n_steps + 1:
			var a := angle * j / n_steps
			var col := PackedVector3Array()
			for q in s:
				col.append(o + (q - o).rotated(ax, a))
			P.append(col)
		var crease := _creases(s, false)
		b.sheet(P, PackedInt32Array(), crease, full, closed)
		if closed and not full:
			# (a partial turn: the profile's two flat ends)
			var p0 := PackedVector3Array()
			var p1 := PackedVector3Array()
			for k in s.size() - 1:
				p0.append(o + (s[k] - o))
				p1.append(o + (s[k] - o).rotated(ax, angle))
			var cn := ((s[1] - s[0]).cross(s[2 % s.size()] - s[0])).normalized()
			var u := (s[1] - s[0]).normalized()
			b.cap(p0, -cn if cn.dot(ax.cross(s[0] - o)) > 0 else cn, u, cn.cross(u))
			var cn1 := cn.rotated(ax, angle)
			b.cap(p1, cn1 if cn.dot(ax.cross(s[0] - o)) > 0 else -cn1, u.rotated(ax, angle), cn1.cross(u.rotated(ax, angle)))
	return _commit(b, any_closed or full)


## Curves resampled to `n` points each, evenly along their length (closed: a loop).
static func resample(s: PackedVector3Array, closed: bool, n: int) -> PackedVector3Array:
	var pts := s.duplicate()
	if closed:
		pts.append(pts[0])
	var L := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		L.append(L[i - 1] + pts[i].distance_to(pts[i - 1]))
	var total := L[L.size() - 1]
	var out := PackedVector3Array()
	var cnt := n if closed else n
	var j := 0
	for i in cnt:
		var d := total * i / (float(n) if closed else maxf(1.0, n - 1.0))
		while j < L.size() - 2 and L[j + 1] < d:
			j += 1
		var seg := maxf(L[j + 1] - L[j], 1e-9)
		out.append(pts[j].lerp(pts[j + 1], clampf((d - L[j]) / seg, 0.0, 1.0)))
	return out


## A surface through the curves in order (each resampled to the same count, the loops turned to
## start near each other); closed ones capped at both ends.
static func loft_mesh(cs: Array) -> ArrayMesh:
	if cs.size() < 2:
		return null
	var closed: bool = cs[0].get("closed", false)
	var n := 48
	# (every section a straight-sided polygon with the same corners: those corners, not 48 points - an octagon is
	# eight; corners sharper than 35 degrees creased, so its sides stay flat)
	var corners := -1
	for c in cs:
		var k: PackedVector3Array = c.get("ctrl", PackedVector3Array())
		var radii: PackedFloat32Array = c.get("radii", PackedFloat32Array())
		var round_ := false
		for r in radii:
			round_ = round_ or r > 0.0
		if str(c.get("kind", "")) != "line" or round_ or (corners >= 0 and k.size() != corners) or k.size() < 3:
			corners = -1
			break
		corners = k.size()
	# (every section a circle with the same points round it - a tapered stem, a limb: those points, smooth - not 48)
	var rounds := -1
	if corners < 3:
		for c in cs:
			var st := int(c.get("steps", 64))
			if str(c.get("kind", "")) != "circle" or (rounds >= 0 and st != rounds) or st < 3:
				rounds = -1
				break
			rounds = st
	if corners >= 3:
		n = corners
	elif rounds >= 3:
		n = rounds
	var rows := []
	for c in cs:
		var s := sample(c) if corners >= 3 or rounds >= 3 else resample(sample(c), closed, n)
		if not rows.is_empty():
			var prev: PackedVector3Array = rows[rows.size() - 1]
			if closed:
				# (the loop turned and started where it's nearest the one before; reversed if it runs the other way)
				var best := INF
				var best_s := s
				for rev in 2:
					var t := s.duplicate()
					if rev == 1:
						t.reverse()
					for k in n:
						var d := 0.0
						for q in range(0, n, 4):
							d += t[(q + k) % n].distance_squared_to(prev[q])
						if d < best:
							best = d
							var r := PackedVector3Array()
							for q in n:
								r.append(t[(q + k) % n])
							best_s = r
				s = best_s
			elif s[0].distance_to(prev[0]) > s[s.size() - 1].distance_to(prev[0]):
				s.reverse()
		rows.append(s)
	if closed:
		# (the loops turning left about the way the loft goes: its sides face out, as its caps do)
		var dirn := _middle(rows[rows.size() - 1]) - _middle(rows[0])
		if _winding(rows[0], dirn) < 0.0:
			for r in rows:
				(r as PackedVector3Array).reverse()
	var P := []
	for i in n + (1 if closed else 0):
		var col := PackedVector3Array()
		for r in rows:
			col.append((r as PackedVector3Array)[i % n])
		P.append(col)
	var b := Shapes.B.new()
	b.sheet(P, _creases(rows[0], closed) if corners >= 3 else PackedInt32Array(), PackedInt32Array(), closed)
	if closed:
		var dirn := (_middle(rows[rows.size() - 1]) - _middle(rows[0])).normalized()
		for e in [0, rows.size() - 1]:
			var r: PackedVector3Array = rows[e]
			var nn := -dirn if e == 0 else dirn
			var u := (r[1] - r[0]).normalized()
			b.cap(r, nn, u, nn.cross(u))
	return _commit(b, closed)


static func _middle(s: PackedVector3Array) -> Vector3:
	var c := Vector3.ZERO
	for q in s:
		c += q
	return c / maxf(1, s.size())


## How loop `s` turns about `n` (+: left / counter-clockwise looking down `n`).
static func _winding(s: PackedVector3Array, n: Vector3) -> float:
	var c := _middle(s)
	var a := 0.0
	for k in s.size():
		a += (s[k] - c).cross(s[(k + 1) % s.size()] - c).dot(n)
	return a


## Profile `prof` (a closed curve: a solid; open: a sheet) carried along `path`, turned with it
## (frames that don't twist), its plane square to the path.
static func sweep_mesh(prof: Dictionary, path: Dictionary) -> ArrayMesh:
	var ps := sample(path)
	var pclosed: bool = path.get("closed", false)
	if ps.size() < 2:
		return null
	var s := sample(prof)
	var closed: bool = prof.get("closed", false)
	if s.size() < 2:
		return null
	# the profile in its own plane's coordinates round its middle
	var pn: Vector3 = (prof.get("n", Vector3.UP) as Vector3).normalized()
	var c := Vector3.ZERO
	for q in s:
		c += q
	c /= s.size()
	var pu := _any_perp(pn)
	var pv := pn.cross(pu)
	var flat := PackedVector2Array()
	for q in s:
		flat.append(Vector2((q - c).dot(pu), (q - c).dot(pv)))
	return _tube(ps, pclosed, flat, closed)


## Points `flat` (2D) carried along `ps` by rotation-minimising frames.
static func _tube(ps: PackedVector3Array, pclosed: bool, flat: PackedVector2Array, closed: bool) -> ArrayMesh:
	if closed and Shapes._area(flat) < 0.0:
		flat = flat.duplicate()
		flat.reverse()   # (turning left about the path: the sides face out, as the ends do)
	var m := ps.size()
	var T := PackedVector3Array()
	for i in m:
		var a := ps[maxi(i - 1, 0)] if not pclosed else ps[(i - 1 + m) % m]
		var b := ps[mini(i + 1, m - 1)] if not pclosed else ps[(i + 1) % m]
		T.append((b - a).normalized())
	var N := _any_perp(T[0])
	var rows := []
	for i in m + (1 if pclosed else 0):
		var t := T[i % m]
		if i > 0:
			var tp := T[(i - 1) % m]
			var ax := tp.cross(t)
			if ax.length() > 1e-6:
				N = N.rotated(ax.normalized(), tp.angle_to(t))
			N = (N - t * N.dot(t)).normalized()
		var Bn := t.cross(N)
		var row := PackedVector3Array()
		for q in flat:
			row.append(ps[i % m] + N * q.x + Bn * q.y)
		rows.append(row)
	var P := []
	var k := flat.size()
	for j in k + (1 if closed else 0):
		var col := PackedVector3Array()
		for r in rows:
			col.append((r as PackedVector3Array)[j % k])
		P.append(col)
	var b := Shapes.B.new()
	var crease := PackedInt32Array()
	if closed:
		var fl3 := PackedVector3Array()
		for q in flat:
			fl3.append(Vector3(q.x, q.y, 0))
		crease = _creases(fl3, true)
	b.sheet(P, crease, PackedInt32Array(), closed, pclosed)
	if closed and not pclosed:
		for e in [0, rows.size() - 1]:
			var r: PackedVector3Array = rows[e]
			var tt := T[0] if e == 0 else T[m - 1]
			b.cap(r, -tt if e == 0 else tt, _any_perp(tt), tt.cross(_any_perp(tt)))
	return _commit(b, closed)


## A round tube of radius `r` along each curve (open ones capped).
static func pipe_mesh(cs: Array, r: float, around := 16) -> ArrayMesh:
	var flat := PackedVector2Array()
	for i in around:
		flat.append(Vector2(cos(TAU * i / around), sin(TAU * i / around)) * r)
	var out: ArrayMesh = null
	var b := Shapes.B.new()
	for c in cs:
		var m := _tube(sample(c), c.get("closed", false), flat, true)
		if m == null:
			continue
		var a: Array = m.surface_get_arrays(0)
		var base := b.v.size()
		b.v.append_array(a[Mesh.ARRAY_VERTEX])
		b.n.append_array(a[Mesh.ARRAY_NORMAL])
		b.uv.append_array(a[Mesh.ARRAY_TEX_UV])
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t in range(0, ix.size(), 3):   # (back to the builder's order: commit turns them again)
			b.idx.append(base + ix[t]); b.idx.append(base + ix[t + 2]); b.idx.append(base + ix[t + 1])
	var arr := b.commit()
	if arr.is_empty():
		return null
	out = ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	out.set_meta("arrays", arr)
	return out


## Closed curves filled: flat faces (one-sided, facing their plane's normal).
static func fill_mesh(cs: Array) -> ArrayMesh:
	var b := Shapes.B.new()
	var closed_cs := []
	for c in cs:
		if c.get("closed", false):
			closed_cs.append(c)
	for r in regions(closed_cs):
		var n: Vector3 = r["n"]
		var outer: PackedVector3Array = r["s"]
		if _winding(outer, n) < 0.0:
			outer.reverse()
		var holes := []
		for hs: PackedVector3Array in r["holes"]:
			if _winding(hs, n) > 0.0:
				hs.reverse()
			holes.append(hs)
		var u := (outer[1] - outer[0]).normalized()
		cap(b, keyhole(outer, holes), n, u)
	return _commit(b, false)


static func to_json(cs: Array) -> Array:
	var out := []
	for c in cs:
		var k := []
		for q in (c["ctrl"] as PackedVector3Array):
			k.append([q.x, q.y, q.z])
		var n: Vector3 = c.get("n", Vector3.UP)
		var e := {"kind": c["kind"], "ctrl": k, "closed": c.get("closed", false), "n": [n.x, n.y, n.z], "name": c.get("name", ""), "id": int(c.get("id", -1))}
		if c.has("radii"):
			e["radii"] = Array(c["radii"])
		if c.has("sharp"):
			e["sharp"] = Array(c["sharp"])
		for key_ in ["tin", "tout"]:   # (a manual vertex's tangents)
			if c.has(key_):
				var tv := []
				for q in (c[key_] as PackedVector3Array):
					tv.append([q.x, q.y, q.z])
				e[key_] = tv
		if c.get("hidden", false):
			e["hidden"] = true
		out.append(e)
	return out


static func from_json(arr: Variant) -> Array:
	var out := []
	if not arr is Array:
		return out
	for e in arr:
		if not e is Dictionary or not KINDS.has(str(e.get("kind", ""))):
			continue
		var k := PackedVector3Array()
		for q in e.get("ctrl", []):
			if q is Array and q.size() >= 3:
				k.append(Vector3(q[0], q[1], q[2]))
		if k.size() < 2:
			continue
		var n: Array = e.get("n", [0, 1, 0])
		var c := {"kind": str(e["kind"]), "ctrl": k, "closed": bool(e.get("closed", false)), "n": Vector3(n[0], n[1], n[2]), "name": str(e.get("name", ""))}
		if e.has("radii"):
			c["radii"] = PackedFloat32Array(e["radii"])
		if e.has("sharp"):
			c["sharp"] = PackedByteArray(e["sharp"])
		for key_ in ["tin", "tout"]:
			if e.get(key_) is Array:
				var tv := PackedVector3Array()
				for q in e[key_]:
					tv.append(Vector3(q[0], q[1], q[2]) if q is Array and q.size() >= 3 else Vector3.ZERO)
				c[key_] = tv
		if e.get("hidden", false):
			c["hidden"] = true
		if int(e.get("id", -1)) > 0:
			c["id"] = int(e["id"])
		out.append(c)
	return out


## A baked solid's curves as they were baked (its spec's c0: {id: curve's json}): {id: curve}.
static func _c0_curves(c0: Dictionary) -> Dictionary:
	var old := {}
	for k in c0:
		var cs := from_json([c0[k]])
		if not cs.is_empty():
			old[int(k)] = cs[0]
	return old


static func _rs_key(r: Dictionary) -> PackedVector2Array:
	if (r["h"] as Array).is_empty():
		return r["o"]
	var o3 := PackedVector3Array()
	for q: Vector2 in r["o"]:
		o3.append(Vector3(q.x, q.y, 0))
	var hs := []
	for hl: PackedVector2Array in r["h"]:
		var h3 := PackedVector3Array()
		for q in hl:
			h3.append(Vector3(q.x, q.y, 0))
		hs.append(h3)
	var out := PackedVector2Array()
	for q in keyhole(o3, hs):
		out.append(Vector2(q.x, q.y))
	return out


static func _rs_group(ps: Array) -> Array:
	var outs := []
	var holes := []
	for p: PackedVector2Array in ps:
		if p.size() < 3 or _sliver(p):
			continue
		if Geometry2D.is_polygon_clockwise(p):
			holes.append(p)
		else:
			outs.append({"o": p, "h": [], "a": absf(_area2(p))})
	for hl: PackedVector2Array in holes:
		var best := -1
		for i in outs.size():
			if Geometry2D.is_point_in_polygon(hl[0], outs[i]["o"]) and (best < 0 or outs[i]["a"] < outs[best]["a"]):
				best = i
		if best >= 0:
			outs[best]["h"].append(hl)
	for o in outs:
		o.erase("a")
	return outs


## A hair-thin piece left between two edges drawn almost alike (its area tiny for its length).
static func _sliver(p: PackedVector2Array) -> bool:
	var per := 0.0
	for i in p.size():
		per += p[i].distance_to(p[(i + 1) % p.size()])
	return per <= 0.0 or 2.0 * absf(_area2(p)) / per < 1e-3   # (under a millimetre thick, on average)


static func _rs_union(a: Array, b: Array) -> Array:
	var all := a.duplicate()
	for t: Dictionary in b:
		var cur := t
		var rest := []
		for s: Dictionary in all:
			var g := _rs_group(Geometry2D.merge_polygons(_rs_key(s), _rs_key(cur)))
			if g.size() == 1:
				cur = g[0]
			else:
				rest.append(s)
		rest.append(cur)
		all = rest
	return all


static func _rs_sub(a: Array, b: Array) -> Array:
	var cur := a
	for t: Dictionary in b:
		var nx := []
		for s: Dictionary in cur:
			nx.append_array(_rs_group(Geometry2D.clip_polygons(_rs_key(s), _rs_key(t))))
		cur = nx
	return cur
