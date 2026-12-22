extends RefCounted
## The automaton body's sculpting tools (aut_body.gd): armour cut out of continuous forms, the way its reference sheets
## draw it - plates that share their seams, each a real shell with rounded edges, over a dark frame.
##   Forms: Cyl (a limb or trunk: smooth sections up the height, its own front / back / outer / inner reach at each),
##     Ell (a cap: a superellipsoid with its own reach each way - the dome, the shoulder caps). A form maps a chart
##     (Vector2) to its surface; f / b / s find the chart's place of a point seen from the front, the back, the side -
##     so an outline traced off a reference view lies on the form exactly as drawn.
##   Makers: panel (a plate cut to an outline), trim (a bar along a line on a form), paint (colour laid on a plate),
##     core (the form itself, the dark frame under the plates), lathe (discs, rings, drums), pipe (hoses, struts), block
##     (a rounded box lofted through stations: fingers, toes, hinges).
## Everything is authored on the character's left; `mx` = -1 makes the same thing mirrored on its right.
## Blender's space as the kit's (Z up, facing -Y, its left +X; metres). No class_name.

var k               # the kit
var mx := 1.0       # the side being made: 1 left, -1 right


func _init(kit) -> void:
	k = kit


# ---------------------------------------------------------------- the forms

## A form round an upright axis. secs: [z, cx, cy, out, in, front, back, n] from the top down or the bottom up - the
## half-sizes each way from the axis (cx, cy) and the squareness n - joined by a smooth curve. Chart: (degrees round it:
## 0 front, 90 out, 180 back, -90 in; z).
class Cyl extends RefCounted:
	var secs: Array = []
	var grow := 0.0

	func _init(s: Array, g := 0.0) -> void:
		secs = s.duplicate(true)
		if float(secs[0][0]) > float(secs[-1][0]):
			secs.reverse()
		grow = g

	func grown(g: float):
		return Cyl.new(secs, grow + g)

	func sec(z: float) -> PackedFloat32Array:
		var n := secs.size()
		z = clampf(z, secs[0][0], secs[n - 1][0])
		var i := 0
		while i < n - 2 and z > float(secs[i + 1][0]):
			i += 1
		var a: Array = secs[i]
		var b: Array = secs[i + 1]
		var p: Array = secs[maxi(i - 1, 0)]
		var q: Array = secs[mini(i + 2, n - 1)]
		var L := float(b[0]) - float(a[0])
		var t := (z - float(a[0])) / L
		var out := PackedFloat32Array()
		for c in range(1, 8):
			var d := (float(b[c]) - float(a[c])) / L
			var d0 := (float(a[c]) - float(p[c])) / (float(a[0]) - float(p[0])) if i > 0 else d
			var d1 := (float(q[c]) - float(b[c])) / (float(q[0]) - float(b[0])) if i < n - 2 else d
			# (monotone: no bulge past a section where the outline turns)
			var m0 := 0.0 if d0 * d <= 0.0 else 2.0 * d0 * d / (d0 + d)
			var m1 := 0.0 if d1 * d <= 0.0 else 2.0 * d1 * d / (d1 + d)
			var t2 := t * t
			var t3 := t2 * t
			out.append((2 * t3 - 3 * t2 + 1) * float(a[c]) + (t3 - 2 * t2 + t) * L * m0 + (3 * t2 - 2 * t3) * float(b[c]) + (t3 - t2) * L * m1)
		for c in range(2, 6):
			out[c] += grow
		return out

	func at(uv: Vector2) -> Vector3:
		var s := sec(uv.y)
		var a := deg_to_rad(uv.x)
		var dx := sin(a)
		var dy := -cos(a)
		var A := s[2] if dx > 0 else s[3]
		var B := s[4] if dy < 0 else s[5]
		var r := pow(pow(absf(dx) / A, s[6]) + pow(absf(dy) / B, s[6]), -1.0 / s[6])
		return Vector3(s[0] + dx * r, s[1] + dy * r, uv.y)

	func out(uv: Vector2) -> Vector3:
		var a := deg_to_rad(uv.x)
		return Vector3(sin(a), -cos(a), 0)

	func f(x: float, z: float) -> Vector2:
		var s := sec(z)
		var xr := x - s[0]
		var A := s[2] if xr > 0 else s[3]
		var y := -s[4] * pow(maxf(1.0 - pow(minf(absf(xr) / A, 0.999), s[6]), 1e-6), 1.0 / s[6])
		return Vector2(rad_to_deg(atan2(xr, -y)), z)

	func b(x: float, z: float) -> Vector2:
		var s := sec(z)
		var xr := x - s[0]
		var A := s[2] if xr > 0 else s[3]
		var y := s[5] * pow(maxf(1.0 - pow(minf(absf(xr) / A, 0.999), s[6]), 1e-6), 1.0 / s[6])
		return Vector2(fposmod(rad_to_deg(atan2(xr, -y)), 360.0), z)

	func s(y: float, z: float) -> Vector2:
		var c := sec(z)
		var yr := y - c[1]
		var B := c[4] if yr < 0 else c[5]
		var x := c[2] * pow(maxf(1.0 - pow(minf(absf(yr) / B, 0.999), c[6]), 1e-6), 1.0 / c[6])
		return Vector2(rad_to_deg(atan2(x, -yr)), z)


## A cap: a superellipsoid round c, reaching rx to each side, rf forward, rb back, rt up, rd down, squareness n. Chart:
## round the direction `o` (the cap's middle): (toward o x up, toward up), in radians.
class Ell extends RefCounted:
	var c: Vector3
	var r: Array
	var n: float
	var o: Vector3
	var t: Vector3
	var e: Vector3

	func _init(c_: Vector3, r_: Array, n_: float, o_: Vector3, up := Vector3(0, 0, 1)) -> void:
		c = c_
		r = r_
		n = n_
		o = o_.normalized()
		t = (up - o * up.dot(o)).normalized()
		e = o.cross(t)

	func grown(g: float):
		return Ell.new(c, r.map(func(x): return x + g), n, o, t)

	func facing(o_: Vector3, up := Vector3(0, 0, 1)):
		return Ell.new(c, r, n, o_, up)

	func ray(d: Vector3) -> Vector3:
		var y := absf(d.y) / float(r[1] if d.y < 0 else r[2])
		var z := absf(d.z) / float(r[3] if d.z > 0 else r[4])
		return c + d * pow(pow(absf(d.x) / float(r[0]), n) + pow(y, n) + pow(z, n), -1.0 / n)

	func at(uv: Vector2) -> Vector3:
		var th := uv.length()
		if th < 1e-6:
			return ray(o)
		return ray(o * cos(th) + (e * uv.x + t * uv.y) / th * sin(th))

	func out(uv: Vector2) -> Vector3:
		return at(uv) - c

	func p(q: Vector3) -> Vector2:
		var d := (q - c).normalized()
		var th := acos(clampf(d.dot(o), -1.0, 1.0))
		var w := Vector2(d.dot(e), d.dot(t))
		return w.normalized() * th if w.length() > 1e-6 else Vector2.ZERO

	func _left(a: float, b_: float) -> float:
		return pow(maxf(1.0 - pow(minf(absf(a), 1.0), n) - pow(minf(absf(b_), 1.0), n), 1e-6), 1.0 / n)

	func f(x: float, z: float) -> Vector2:
		var dz := (z - c.z) / float(r[3] if z > c.z else r[4])
		return p(Vector3(x, c.y - float(r[1]) * _left((x - c.x) / float(r[0]), dz), z))

	func b(x: float, z: float) -> Vector2:
		var dz := (z - c.z) / float(r[3] if z > c.z else r[4])
		return p(Vector3(x, c.y + float(r[2]) * _left((x - c.x) / float(r[0]), dz), z))

	func s(y: float, z: float) -> Vector2:
		var dz := (z - c.z) / float(r[3] if z > c.z else r[4])
		var dy := (y - c.y) / float(r[1] if y < c.y else r[2])
		return p(Vector3(c.x + float(r[0]) * _left(dy, dz), y, z))

	func u(x: float, y: float) -> Vector2:       # (seen from above)
		var dy := (y - c.y) / float(r[1] if y < c.y else r[2])
		return p(Vector3(x, y, c.z + float(r[3]) * _left((x - c.x) / float(r[0]), dy)))


## The form's normal at a chart point.
static func nrm(S, uv: Vector2) -> Vector3:
	var eu: float = 0.4 if S is Cyl else 0.006
	var ev: float = 0.0015 if S is Cyl else 0.006
	var du: Vector3 = S.at(uv + Vector2(eu, 0)) - S.at(uv - Vector2(eu, 0))
	var dv: Vector3 = S.at(uv + Vector2(0, ev)) - S.at(uv - Vector2(0, ev))
	var n := du.cross(dv)
	var o: Vector3 = S.out(uv)
	if n.length_squared() < 1e-20:
		return o.normalized()
	return n.normalized() * (1.0 if n.dot(o) > 0 else -1.0)


## An outline given in a view - pts [[a, b]...] through `view` (S.f, S.b, S.s...) - as chart points, its edges cut so
## they stay straight in that view.
static func see(view: Callable, pts: Array, closed := true, cuts := 4) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	for i in (n if closed else n - 1):
		var a: Array = pts[i]
		var b: Array = pts[(i + 1) % n]
		for j in cuts:
			var t := float(j) / cuts
			out.append(view.call(lerpf(a[0], b[0], t), lerpf(a[1], b[1], t)))
	if not closed:
		out.append(view.call(pts[n - 1][0], pts[n - 1][1]))
	return out


## Chart points as they are ([[u, v]...]).
static func uvs(pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(p if p is Vector2 else Vector2(p[0], p[1]))
	return out


## The left half of an outline (from its top on the middle line round to its bottom on it) with its right half.
static func sym(half: Array) -> Array:
	var out := half.duplicate()
	for i in range(half.size() - 1, -1, -1):
		if absf(float(half[i][0])) > 1e-6:
			out.append([-float(half[i][0]), half[i][1]])
	return out


## The chart's stretch at c: metres a unit each way.
static func _metric(S, c: Vector2) -> Vector2:
	var eu: float = 0.5 if S is Cyl else 0.01
	var ev: float = 0.002 if S is Cyl else 0.01
	return Vector2((S.at(c + Vector2(eu, 0)) - S.at(c)).length() / eu, (S.at(c + Vector2(0, ev)) - S.at(c)).length() / ev)


static func _mid(pts: PackedVector2Array) -> Vector2:
	var lo := pts[0]
	var hi := pts[0]
	for p in pts:
		lo = lo.min(p)
		hi = hi.max(p)
	return (lo + hi) * 0.5


# ---------------------------------------------------------------- a mesh made: mirrored if it's the right's

func emit(name: String, bm, mat, smooth := true):
	if mx < 0:
		for i in bm.v.size():
			bm.v[i] = Vector3(-bm.v[i].x, bm.v[i].y, bm.v[i].z)
		bm.reverse_faces()
	return k.mesh_object(name, bm, mat if mat is Array else [mat], {"smooth": smooth, "outline": 0.0, "recalc": false})


# ---------------------------------------------------------------- the makers

## A plate cut out of form S along the outline `uv`: `h` proud of it, its edges rounded (r), its sides going `sink` down
## into it; `gap` kept clear round it (two plates sharing a line leave a seam twice that), its corners filleted (fil).
## lift: Callable(point on the form) -> more height there (a ridge, a brow); under: it has an underside (a plate seen
## from below); step: how far apart its points are; lean: a lighter edge (one bevel, plainer corners - for crowds).
func panel(name: String, S, uv: PackedVector2Array, o := {}):
	var h: float = o.get("h", 0.007)
	var r: float = o.get("r", 0.0022)
	var gap: float = o.get("gap", 0.0014)
	var sink: float = o.get("sink", 0.007)
	var step: float = o.get("step", 0.02)
	var fil: float = o.get("fil", 0.004)
	var lift = o.get("lift")
	var under: bool = o.get("under", false)
	var lean: bool = o.get("lean", false)
	var m := _metric(S, _mid(uv))
	var pts := PackedVector2Array()
	for p in uv:
		pts.append(p * m * 1000.0)
	if Geometry2D.is_polygon_clockwise(pts):
		pts.reverse()
	var best := PackedVector2Array()
	var ba := 0.0
	for q: PackedVector2Array in Geometry2D.offset_polygon(pts, -(gap + r) * 1000.0, Geometry2D.JOIN_MITER):
		if q.size() > 2 and not Geometry2D.is_polygon_clockwise(q) and _area(q) > ba:
			ba = _area(q)
			best = q
	if best.is_empty():
		push_error("aut_forms: %s has no room" % name)
		return null
	for i in best.size():
		best[i] /= 1000.0
	var ring := _spaced(_filleted(best, fil, lean), step)
	var n := ring.size()
	# the points inside it: rows of them, none near its edge
	var all := ring.duplicate()
	var lo := ring[0]
	var hi := ring[0]
	for p in ring:
		lo = lo.min(p)
		hi = hi.max(p)
	var row := 0
	var y := lo.y + step * 0.6
	while y < hi.y:
		var x := lo.x + step * (0.5 if row % 2 else 1.0)
		while x < hi.x:
			var p := Vector2(x, y)
			if Geometry2D.is_point_in_polygon(p, ring) and _edge_dist(p, ring) > step * 0.55:
				all.append(p)
			x += step
		y += step * 0.87
		row += 1
	var tris := _tris(all, ring)
	var bm = k.poly()
	var nr := PackedVector3Array()
	for p in all:
		var q := p / m
		var at: Vector3 = S.at(q)
		var nn := nrm(S, q)
		nr.append(nn)
		bm.add_vert(at + nn * (h + (lift.call(at) if lift != null else 0.0)))
	# which way the chart turns
	var t0 := Vector3i(tris[0], tris[1], tris[2])
	var sg := 0.0
	for i in range(0, tris.size(), 3):
		sg += (bm.v[tris[i + 1]] - bm.v[tris[i]]).cross(bm.v[tris[i + 2]] - bm.v[tris[i]]).dot(nr[tris[i]])
	var flip := sg < 0
	for i in range(0, tris.size(), 3):
		bm.add_face(PackedInt32Array([tris[i], tris[i + 2], tris[i + 1]] if flip else [tris[i], tris[i + 1], tris[i + 2]]))
	# its edge: two steps round, then down
	var rows: Array = [range(n), [], [], []]
	for i in n:
		var a: Vector3 = bm.v[(i - 1 + n) % n]
		var b: Vector3 = bm.v[(i + 1) % n]
		var nn := nr[i]
		var ov := (b - a).cross(nn)
		if flip:
			ov = -ov
		ov = (ov - nn * ov.dot(nn)).normalized()
		var top: Vector3 = bm.v[i]
		rows[1].append(top + ov * r * 0.7 - nn * r * 0.3)
		rows[2].append(top + ov * r - nn * r)
		rows[3].append(top + ov * r - nn * (top - S.at(all[i] / m)).dot(nn) - nn * sink)
	if lean:
		rows.remove_at(1)
	var nw := rows.size()
	for j in range(1, nw):
		for i in n:
			rows[j][i] = bm.add_vert(rows[j][i])
	for j in nw - 1:
		for i in n:
			var i2 := (i + 1) % n
			var q := [rows[j][i], rows[j + 1][i], rows[j + 1][i2], rows[j][i2]]
			if flip:
				q.reverse()
			bm.add_face(PackedInt32Array(q))
	if under:
		var back := PackedInt32Array()
		for i in all.size():
			back.append(rows[nw - 1][i] if i < n else bm.add_vert(S.at(all[i] / m) - nr[i] * sink))
		for i in range(0, tris.size(), 3):
			bm.add_face(PackedInt32Array([back[tris[i]], back[tris[i + 1]], back[tris[i + 2]]] if flip else [back[tris[i]], back[tris[i + 2]], back[tris[i + 1]]]))
		for i in n:
			bm.sharp[bm.ek(rows[nw - 1][i], rows[nw - 1][(i + 1) % n])] = true
	return emit(name, bm, o.get("mat", "armor"))


static func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		a += p[i].cross(p[(i + 1) % p.size()])
	return absf(a) * 0.5


static func _edge_dist(p: Vector2, ring: PackedVector2Array) -> float:
	var d := INF
	for i in ring.size():
		d = minf(d, p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, ring[i], ring[(i + 1) % ring.size()])))
	return sqrt(d)


## The polygon's corners (over 25 degrees) rounded off, `fil` each way.
static func _filleted(p_: PackedVector2Array, fil: float, lean := false) -> PackedVector2Array:
	var p := PackedVector2Array()      # (points on one place made one)
	for q in p_:
		if p.is_empty() or (q.distance_to(p[p.size() - 1]) > 2e-4 and q.distance_to(p[0]) > 2e-4):
			p.append(q)
	var out := PackedVector2Array()
	var n := p.size()
	for i in n:
		var a := p[(i - 1 + n) % n]
		var b := p[i]
		var c := p[(i + 1) % n]
		var l0 := a.distance_to(b)
		var l1 := b.distance_to(c)
		if minf(l0, l1) < 1e-5:
			continue
		if fil <= 0.0 or absf((b - a).angle_to(c - b)) < 0.43:
			out.append(b)
			continue
		var d := minf(fil, minf(l0, l1) * 0.45)
		var q0 := b + (a - b) / l0 * d
		var q1 := b + (c - b) / l1 * d
		out.append(q0)
		if not lean:
			out.append(q0.lerp(b, 0.5).lerp(b.lerp(q1, 0.5), 0.5))
		out.append(q1)
	return out


## Its points no farther apart than step, the needless ones on a straight run dropped.
static func _spaced(p: PackedVector2Array, step: float, closed := true) -> PackedVector2Array:
	var keep := PackedVector2Array()
	var n := p.size()
	for i in n:
		if closed or (i > 0 and i < n - 1):
			var a: Vector2 = keep[keep.size() - 1] if not keep.is_empty() else p[(i - 1 + n) % n]
			var c := p[(i + 1) % n]
			if absf((p[i] - a).angle_to(c - p[i])) < 0.02 or (p[i].distance_to(a) < 0.0012 and closed and not keep.is_empty()):
				continue
		keep.append(p[i])
	var out := PackedVector2Array()
	n = keep.size()
	for i in (n if closed else n - 1):
		var a := keep[i]
		var b := keep[(i + 1) % n]
		var c := maxi(1, int(ceil(a.distance_to(b) / step - 0.15)))
		for j in c:
			out.append(a.lerp(b, float(j) / c))
	if not closed:
		out.append(keep[n - 1])
	return out


## Triangles over the points `all`, whose first ones are the outline `ring`: Delaunay's inside it - or, should that miss
## a stretch of the outline, the outline's own (ears).
static func _tris(all: PackedVector2Array, ring: PackedVector2Array) -> PackedInt32Array:
	var sc := PackedVector2Array()
	for p in all:
		sc.append(p * 1000.0)
	var d := Geometry2D.triangulate_delaunay(sc)
	var out := PackedInt32Array()
	var edges := {}
	for i in range(0, d.size(), 3):
		var c := (all[d[i]] + all[d[i + 1]] + all[d[i + 2]]) / 3.0
		if not Geometry2D.is_point_in_polygon(c, ring):
			continue
		var x := (all[d[i + 1]] - all[d[i]]).cross(all[d[i + 2]] - all[d[i]])
		if absf(x) < 1e-10:
			continue
		var t := [d[i], d[i + 1], d[i + 2]] if x > 0 else [d[i], d[i + 2], d[i + 1]]
		out.append_array(t)
		for j in 3:
			edges[Vector2i(t[j], t[(j + 1) % 3])] = true
	var n := ring.size()
	for i in n:
		if not edges.has(Vector2i(i, (i + 1) % n)):
			var scr := PackedVector2Array()
			for p in ring:
				scr.append(p * 1000.0)
			var e := Geometry2D.triangulate_polygon(scr)
			var fixed := PackedInt32Array()
			for q in range(0, e.size(), 3):
				var x := (ring[e[q + 1]] - ring[e[q]]).cross(ring[e[q + 2]] - ring[e[q]])
				fixed.append_array([e[q], e[q + 1], e[q + 2]] if x > 0 else [e[q], e[q + 2], e[q + 1]])
			return fixed
	return out


## A bar along the line `uv` on form S: w wide, h proud, its edges rounded; closed: a loop; off: moved to the line's
## left (m); lift as panel's.
func trim(name: String, S, uv: PackedVector2Array, w: float, o := {}):
	var h: float = o.get("h", 0.009)
	var closed: bool = o.get("closed", false)
	var sink: float = o.get("sink", 0.006)
	var r: float = minf(o.get("r", 0.0022), w * 0.35)
	var off: float = o.get("off", 0.0)
	var m := _metric(S, _mid(uv))
	var pts := PackedVector2Array()
	for p in uv:
		pts.append(p * m)
	pts = _spaced(pts, o.get("step", 0.016), closed)
	var n := pts.size()
	var at := PackedVector3Array()
	var nn := PackedVector3Array()
	var lift = o.get("lift")
	for p in pts:
		var c0: Vector3 = S.at(p / m)
		var n0 := nrm(S, p / m)
		at.append(c0 + n0 * (lift.call(c0) if lift != null else 0.0))
		nn.append(n0)
	var rings: Array = []
	for i in n:
		var d0 := (at[i] - at[(i - 1 + n) % n]).normalized() if closed or i > 0 else Vector3.ZERO
		var d1 := (at[(i + 1) % n] - at[i]).normalized() if closed or i < n - 1 else Vector3.ZERO
		var d := (d0 + d1).normalized()
		var side := nn[i].cross(d).normalized()
		var mit := 1.0
		if d0 != Vector3.ZERO and d1 != Vector3.ZERO:
			mit = minf(1.0 / maxf(d.dot(d1), 0.5), 1.6)
		var c := at[i] + side * off * mit
		var hw := w * 0.5
		var ring: Array = []
		for q in [[-hw, -sink], [-hw, h - r], [-hw + r, h], [hw - r, h], [hw, h - r], [hw, -sink]]:
			ring.append(c + side * float(q[0]) * mit + nn[i] * float(q[1]))
		rings.append(ring)
	return _skin(name, rings, o.get("mat", "gold"), closed, true)


## Rings of points joined into a skin (each ring a loop); loop: the last joins the first, else its ends are filled.
func _skin(name: String, rings: Array, mat, loop := false, smooth := true, split := 0.0, cap0 := true, cap1 := true):
	var bm = k.poly()
	var nr := rings.size()
	var n: int = rings[0].size()
	for ring in rings:
		for p in ring:
			bm.v.append(p)
	for j in (nr if loop else nr - 1):
		for i in n:
			var i2 := (i + 1) % n
			var j2 := (j + 1) % nr
			bm.add_face(PackedInt32Array([j * n + i, j * n + i2, j2 * n + i2, j2 * n + i]))
	if not loop:
		var c0 := PackedInt32Array()
		var c1 := PackedInt32Array()
		for i in n:
			c0.append(n - 1 - i)
			c1.append((nr - 1) * n + i)
		if cap0:
			bm.add_face(c0)
		if cap1:
			bm.add_face(c1)
	bm.recalc_face_normals()
	if split > 0.0:
		bm.mark_sharp_by_angle(split)
	elif not loop:       # (its ends flat)
		for i in n:
			bm.sharp[bm.ek(i, (i + 1) % n)] = true
			bm.sharp[bm.ek((nr - 1) * n + i, (nr - 1) * n + (i + 1) % n)] = true
	return emit(name, bm, mat, smooth)


## Colour laid on a plate: a ribbon along the line `uv` (chart points), w(t) wide (a Callable, t 0..1), h over form S.
func paint(name: String, S, uv: PackedVector2Array, w: Callable, o := {}):
	var h: float = o.get("h", 0.0078)
	var lift = o.get("lift")
	var across: int = o.get("across", 3)
	var m := _metric(S, _mid(uv))
	var n := uv.size()
	var bm = k.poly()
	for i in n:
		var a := uv[maxi(i - 1, 0)] * m
		var b := uv[mini(i + 1, n - 1)] * m
		var s := (b - a).normalized().orthogonal()
		var hw: float = w.call(float(i) / (n - 1)) * 0.5
		for j in across + 1:
			var q := (uv[i] * m + s * hw * (2.0 * j / across - 1.0)) / m
			var p: Vector3 = S.at(q)
			bm.add_vert(p + nrm(S, q) * (h + (lift.call(p) if lift != null else 0.0)))
	for i in n - 1:
		for j in across:
			var q := i * (across + 1) + j
			bm.add_face(PackedInt32Array([q, q + 1, q + across + 2, q + across + 1]))
	var c := _mid(uv)
	var ff: Vector3 = bm.face_normal(bm.f.size() / 2)
	if ff.dot(S.out(uv[n / 2])) < 0:
		bm.reverse_faces()
	return emit(name, bm, o.get("mat", "red"))


## A spiral's line round chart point c, r0 -> r1 (m) over `turns`, from the angle a0 (degrees); dir -1: the other way.
static func spiral(S, c: Vector2, r0: float, r1: float, turns: float, a0: float, dir := 1.0, n := 44) -> PackedVector2Array:
	var m := _metric(S, c)
	var out := PackedVector2Array()
	for i in n + 1:
		var t := float(i) / n
		var a := deg_to_rad(a0) + dir * turns * TAU * t
		out.append(c + Vector2(cos(a), sin(a)) * lerpf(r0, r1, pow(t, 0.85)) / m)
	return out


## The form itself between v0 and v1 of a Cyl (its frame), `inset` inside; lift as panel's.
func core(name: String, S, v0: float, v1: float, o := {}):
	var ins: float = o.get("inset", 0.0)
	var seg: int = o.get("seg", 24)
	var nv: int = o.get("nv", 6)
	var lift = o.get("lift")
	var rings: Array = []
	for j in nv + 1:
		var ring: Array = []
		for i in seg:
			var uv := Vector2(360.0 * i / seg, lerpf(v0, v1, float(j) / nv))
			var p: Vector3 = S.at(uv)
			var d: float = -ins + (lift.call(p) if lift != null else 0.0)
			ring.append(p + (nrm(S, uv) * d if d != 0.0 else Vector3.ZERO))
		rings.append(ring)
	return _skin(name, rings, o.get("mat", "joint"))


## An Ell's own skin (all round), `inset` inside - `dip`: Callable(direction) -> deeper there.
func ball(name: String, S, o := {}):
	var ins: float = o.get("inset", 0.0)
	var seg: int = o.get("seg", 20)
	var nv: int = o.get("nv", 10)
	var dip = o.get("dip")
	var rings: Array = []
	for j in range(1, nv):
		var th := PI * j / nv
		var ring: Array = []
		for i in seg:
			var a := TAU * i / seg
			var d := Vector3(sin(th) * cos(a), sin(th) * sin(a), cos(th))
			ring.append(S.ray(d) - d * (ins + (dip.call(d) if dip != null else 0.0)))
		rings.append(ring)
	return _skin(name, rings, o.get("mat", "joint"))


## A turned piece: prof [[radius, height]...] round `axis` from c (heights along the axis), its edges over `split`
## degrees crisp. A first / last radius of 0: closed; else that end is open (a rim, a well). loop: the profile closes on
## itself (a ring).
func lathe(name: String, c: Vector3, axis: Vector3, prof: Array, o := {}):
	var seg: int = o.get("seg", 28)
	var loop: bool = o.get("loop", false)
	var ax := axis.normalized()
	var x: Vector3 = k.orthogonal(ax).normalized()
	var y := ax.cross(x)
	var rings: Array = []
	for p in prof:
		var ring: Array = []
		for i in seg:
			var a := TAU * i / seg
			ring.append(c + ax * float(p[1]) + (x * cos(a) + y * sin(a)) * maxf(float(p[0]), 0.0004))
		rings.append(ring)
	return _skin(name, rings, o.get("mat", "gold"), loop, true, o.get("split", 38.0), float(prof[0][0]) < 0.001, float(prof[-1][0]) < 0.001)


## A ring's round profile for lathe (loop): radius R, its section a by b (half: outward, along the axis), up `at`.
static func hoop(R: float, a: float, b: float, at := 0.0, n := 8) -> Array:
	var out: Array = []
	for i in n:
		var t := TAU * i / n
		out.append([R + cos(t) * a, at + sin(t) * b])
	return out


## A hose or strut along the smooth curve through pts, r0 to r1 thick; flat: how deep its section is over its width,
## the width lying across `hint`.
func pipe(name: String, pts: Array, r0: float, r1: float, o := {}):
	var seg: int = o.get("seg", 8)
	var steps: int = o.get("steps", 4)
	var fl: float = o.get("flat", 1.0)
	var hint: Vector3 = o.get("hint", Vector3(0.3, 0.2, 1.0))
	var c := Curve3D.new()
	var path: Array = []
	var n := pts.size()
	for i in n - 1:
		for j in steps:
			path.append((pts[i] as Vector3).cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, n - 1)], float(j) / steps))
	path.append(pts[n - 1])
	var rings: Array = []
	var m := path.size()
	for i in m:
		var d: Vector3 = (path[mini(i + 1, m - 1)] - path[maxi(i - 1, 0)]).normalized()
		var up := (hint - d * hint.dot(d)).normalized()
		var s := d.cross(up)
		var r := lerpf(r0, r1, float(i) / (m - 1))
		var ring: Array = []
		for q in seg:
			var a := TAU * (q + 0.5) / seg
			ring.append(path[i] + s * cos(a) * r + up * sin(a) * r * fl)
		rings.append(ring)
	return _skin(name, rings, o.get("mat", "joint"))


## A rounded box lofted through stations [centre, half-width, half-depth]: its width along x, its depth along d (the
## planes' axes, the same at every station), its long edges rounded rc, its ends rounded `e`.
func block(name: String, sts: Array, o := {}):
	var x: Vector3 = (o.get("x", Vector3(1, 0, 0)) as Vector3).normalized()
	var d: Vector3 = (o.get("d", Vector3(0, 1, 0)) as Vector3).normalized()
	var rc: float = o.get("rc", 0.005)
	var e: float = o.get("e", 0.003)
	var ss := sts.duplicate()
	if e > 0.0:
		for side in 2:
			var a: Array = ss[0] if side == 0 else ss[ss.size() - 1]
			var b: Array = ss[1] if side == 0 else ss[ss.size() - 2]
			var ln: float = (b[0] - a[0]).length()
			var t := minf(e / ln, 0.3)
			var inn := [a[0].lerp(b[0], t), lerpf(a[1], b[1], t), lerpf(a[2], b[2], t)]
			var mid := [a[0].lerp(b[0], t * 0.3), lerpf(a[1], b[1], t) - e * 0.3, lerpf(a[2], b[2], t) - e * 0.3]
			var end := [a[0], lerpf(a[1], b[1], t) - e, lerpf(a[2], b[2], t) - e]
			if side == 0:
				ss = [end, mid, inn] + ss.slice(1)
			else:
				ss = ss.slice(0, ss.size() - 1) + [inn, mid, end]
	var rings: Array = []
	for s in ss:
		var w: float = s[1]
		var q: float = s[2]
		var r := minf(rc, minf(w, q) * 0.9)
		var ring: Array = []
		for c in [[1, 1, 0.0], [-1, 1, 90.0], [-1, -1, 180.0], [1, -1, 270.0]]:
			for j in 3:
				var a := deg_to_rad(float(c[2]) + 45.0 * j)
				ring.append((s[0] as Vector3) + x * (float(c[0]) * (w - r) + cos(a) * r) + d * (float(c[1]) * (q - r) + sin(a) * r))
		rings.append(ring)
	return _skin(name, rings, o.get("mat", "armor"))


## A flat plate: the outline pts [[a, b]...] (m) on the plane at c with axes x, y - `th` thick (toward x cross y), its
## edge rounded.
func slab(name: String, c: Vector3, x: Vector3, y: Vector3, pts: Array, th: float, o := {}):
	var r: float = o.get("r", 0.002)
	var poly := uvs(pts)
	for i in poly.size():
		poly[i] *= 1000.0
	if Geometry2D.is_polygon_clockwise(poly):
		poly.reverse()
	var z := x.cross(y).normalized()
	var rings: Array = []
	var inner: PackedVector2Array = Geometry2D.offset_polygon(poly, -r * 1000.0, Geometry2D.JOIN_MITER)[0]
	if inner.size() != poly.size():
		inner = poly
	# (offset_polygon may start at another corner: matched up)
	var s0 := 0
	for i in inner.size():
		if inner[i].distance_to(poly[0]) < inner[s0].distance_to(poly[0]):
			s0 = i
	for q in [[1, -th * 0.5], [0, -th * 0.5 + r], [0, th * 0.5 - r], [1, th * 0.5]]:
		var ring: Array = []
		for i in poly.size():
			var p: Vector2 = (inner[(i + s0) % inner.size()] if q[0] == 1 else poly[i]) / 1000.0
			ring.append(c + x * p.x + y * p.y + z * float(q[1]))
		rings.append(ring)
	return _skin(name, rings, o.get("mat", "armor"), false, true, 30.0)
