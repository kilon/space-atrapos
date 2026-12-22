extends RefCounted
## The ships' armour (load by path - no class name): the faceted, layered pieces the reference sheets show over a ship's
## smooth skin - used by your ship (MinoanShip) and the empires' (EmpireHulls), drawn into any EmpireKit.Mesher:
##   shell - an armoured block lofted through rings of points: each stretch a plate of its own, real grooves between them,
##     a zone a side (bold paint: a band's ring slanted makes a diagonal stripe);
##   bay - a machinery bay: a dark grille in a raised frame, lit bars across one end;
##   lightbar - a lit strip in an iron housing;   cowl - an engine's armoured casing, faceted, its nose a spike.
## Few triangles: flat facets and grooves, no curves where the pictures show none.

const GROOVE := 0.1     # m: a groove between two plates - its half width
const DEPTH := 0.12     # m: and how deep


static func _mid(ring: Array) -> Vector3:
	var c := Vector3.ZERO
	for p: Vector3 in ring:
		c += p
	return c / ring.size()


static func _in(ring: Array, by: float) -> Array:
	var c := _mid(ring)
	return ring.map(func(p: Vector3) -> Vector3: return p.move_toward(c, minf(by, p.distance_to(c) * 0.5)))


static func _between(a: Array, b: Array, f: float) -> Array:
	var out: Array = []
	for i in a.size():
		out.append((a[i] as Vector3).lerp(b[i], f))
	return out


static func _tube(m: EmpireKit.Mesher, a: Array, b: Array, zone: Variant, skip: Array) -> void:
	var c := (_mid(a) + _mid(b)) * 0.5
	var n := a.size()
	for j in n:
		if j in skip:
			continue
		var k := (j + 1) % n
		m.quad(a[j], a[k], b[k], b[j], int(zone[j]) if zone is Array else int(zone), c)


## `rings`: [[Vector3...]...], the same number of points each; `zones`: a stretch's zone (or one a side: [int...]) each;
## `skip`: the sides never seen (against the hull); `caps`: [its first end closed, its last]; `cap_zone`.
static func shell(m: EmpireKit.Mesher, rings: Array, zones: Array, skip := [], caps := [true, true], cap_zone := EmpireKit.IRON, groove := GROOVE, depth := DEPTH) -> void:
	ShipKit._grp(m)
	var last := rings.size() - 2
	for i in last + 1:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		var g := minf(groove / maxf(_mid(a).distance_to(_mid(b)), 0.01), 0.3)
		var a1: Array = a if i == 0 else _between(a, b, g)
		var b1: Array = b if i == last else _between(a, b, 1.0 - g)
		_tube(m, a1, b1, zones[i], skip)
		if i < last:   # (the groove after it: down, along, up)
			var next := _between(b, rings[i + 2], minf(groove / maxf(_mid(b).distance_to(_mid(rings[i + 2])), 0.01), 0.3))
			var lo := _in(b1, depth)
			var hi := _in(next, depth)
			_tube(m, b1, lo, EmpireKit.IRON, skip)
			_tube(m, lo, hi, EmpireKit.IRON, skip)
			_tube(m, hi, next, EmpireKit.IRON, skip)
	for e in 2:
		if caps[e]:
			var r: Array = rings[0 if e == 0 else last + 1]
			_cap(m, r, cap_zone, (_mid(r) - _mid(rings[1 if e == 0 else last])).normalized())


static func _cap(m: EmpireKit.Mesher, r: Array, zone: int, out: Vector3) -> void:
	if r.size() == 5:   # (a plate's end: a quad and the triangle at its edge, not a fan of five)
		var inner := _mid(r) - out
		m.quad(r[0], r[1], r[3], r[4], zone, inner)
		m.tri(r[1], r[2], r[3], zone, inner)
		return
	if m.has_method("ec_cap"):
		m.call("ec_cap", r, zone, out)
		return
	var c := _mid(r)
	for j in r.size():
		m.tri(c, r[j], r[(j + 1) % r.size()], zone, c - out)


## A frame on the quad a b c d (its corners, any way round): x across (a to b), z along (a to d), y out of `inner`.
static func on(a: Vector3, b: Vector3, c: Vector3, d: Vector3, inner: Vector3, u := 0.5, v := 0.5) -> Transform3D:
	var at := a.lerp(b, u).lerp(d.lerp(c, u), v)
	var z := ((d - a) + (c - b)).normalized()
	var x := ((b - a) + (c - d)).normalized()
	var y := z.cross(x).normalized()
	if y.dot(at - inner) < 0.0:
		y = -y
	x = y.cross(z).normalized()
	return Transform3D(Basis(x, y, z), at)


## A machinery bay on `f` (y out of the skin), `w` across and `l` along: a raised bevelled frame, a dark floor, louvres
## across it, `lit` lit bars at its fore end.
static func bay(m: EmpireKit.Mesher, f: Transform3D, w: float, l: float, louvres := 5, lit := 2, rim := EmpireKit.MAIN, tone := 0.0) -> void:
	var t := minf(w, l) * 0.1
	m.box(Vector3(w, 0.06, l), f, EmpireKit.IRON)
	for sx: float in [-1.0, 1.0]:
		m.box(Vector3(t, 0.3, l + t), f * Transform3D(Basis(Vector3.BACK, sx * -0.35), Vector3(sx * w * 0.5, 0.05, 0)), rim)
		m.box(Vector3(w, 0.26, t), f * Transform3D(Basis(Vector3.RIGHT, sx * 0.35), Vector3(0, 0.05, sx * l * 0.5)), rim)
	var iw := w - t * 1.6
	var il := l - t * 1.6
	var lz := il * (0.3 if lit > 0 else 0.0)
	for i in louvres:
		var z := -il * 0.5 + lz + (i + 0.5) * (il - lz) / louvres
		m.box(Vector3(iw, 0.05, (il - lz) / louvres * 0.55), f * Transform3D(Basis(Vector3.RIGHT, 0.45), Vector3(0, 0.08, z)), EmpireKit.STEEL if i % 2 == 0 else EmpireKit.IRON)
	m.tone = tone
	for i in lit:
		m.box(Vector3(iw * 0.72, 0.08, lz / lit * 0.45), f.translated_local(Vector3(0, 0.08, -il * 0.5 + (i + 0.6) * lz / lit)), EmpireKit.LAMP)
	m.tone = 0.0


## A lit strip (`w` wide, `l` long) in an iron housing, on `f`.
static func lightbar(m: EmpireKit.Mesher, f: Transform3D, w: float, l: float, tone := 0.0) -> void:
	m.box(Vector3(w * 2.4, 0.12, l + w * 1.6), f, EmpireKit.IRON)
	m.tone = tone
	m.box(Vector3(w, 0.18, l), f, EmpireKit.LAMP)
	m.tone = 0.0


## An eight-sided ring round (x, y) at z: `hw` and `hh` its half width and height, its corners cut by `cut` of them;
## `slant`: m its outer side (`sx`) lies aft of its middle (a diagonal band).
static func octagon(x: float, y: float, z: float, hw: float, hh: float, cut := 0.45, slant := 0.0, sx := 1.0) -> Array:
	var kx := hw * (1.0 - cut)
	var ky := hh * (1.0 - cut)
	var out: Array = []
	for p: Vector2 in [Vector2(kx, hh), Vector2(hw, ky), Vector2(hw, -ky), Vector2(kx, -hh), Vector2(-kx, -hh), Vector2(-hw, -ky), Vector2(-hw, ky), Vector2(-kx, hh)]:
		out.append(Vector3(x + p.x, y + p.y, z + slant * p.x / hw * sx))
	return out


## An engine's armoured casing round (x, y) from `z0` (its spike's tip) to `z1`, `r` its half width: a spike, a blunt faceted
## nose with a dark window either side, long plates in `body` / `accent` with a slanted `stripe` between, lit bars
## in its outer and upper sides. `sx`: which side of the ship it's on.
static func cowl(m: EmpireKit.Mesher, x: float, y: float, z0: float, z1: float, r: float, sx: float, body: int, accent: int, stripe: int, tone := 0.0) -> void:
	var L := z1 - z0
	var at := func(f: float, k: float, sl := 0.0) -> Array: return octagon(x, y, z0 + L * f, r * k, r * k, 0.45, sl * r, sx)
	var up := [accent, accent, body, EmpireKit.IRON, EmpireKit.IRON, EmpireKit.IRON, body, body]
	var dn := [body, accent, accent, EmpireKit.IRON, EmpireKit.IRON, EmpireKit.IRON, body, body]
	var all := func(z: int) -> Array: return [z, z, z, EmpireKit.IRON, EmpireKit.IRON, z, z, z]
	if sx < 0.0:   # (mirrored: its outer sides the other way round)
		var flip := func(a: Array) -> Array: return [a[6], a[5], a[4], a[3], a[2], a[1], a[0], a[7]]
		up = flip.call(up)
		dn = flip.call(dn)
	shell(m, [at.call(0.1, 0.36), at.call(0.16, 0.6), at.call(0.3, 0.98), at.call(0.42, 1.04, 0.35), at.call(0.5, 1.05, 0.35), at.call(0.74, 1.02), at.call(0.88, 0.96), at.call(1.0, 0.84)],
		[all.call(stripe), up, dn, all.call(stripe), up, all.call(body), EmpireKit.IRON], [], [true, true], EmpireKit.IRON, GROOVE, r * 0.07)
	m.cyl(Vector3(x, y, z0 + L * 0.105), Vector3(x, y, z0), r * 0.24, r * 0.03, EmpireKit.GOLD, 8)
	# (its bars and its nose's windows)
	var sd := Basis(Vector3(0, -sx, 0), Vector3(sx, 0, 0), Vector3(0, 0, 1))
	lightbar(m, Transform3D(sd, Vector3(x + sx * r * 1.03, y, z0 + L * 0.62)), r * 0.13, L * 0.14, tone)
	lightbar(m, Transform3D(Basis.IDENTITY, Vector3(x, y + r * 1.03, z0 + L * 0.63)), r * 0.13, L * 0.12, tone)
	lightbar(m, Transform3D(sd, Vector3(x + sx * r * 0.99, y, z0 + L * 0.81)), r * 0.1, L * 0.07, tone)
	var a: Array = at.call(0.17, 0.64)
	var b: Array = at.call(0.29, 0.95)
	var c := Vector3(x, y, z0 + L * 0.25)
	for j: int in [0, 1, 2] if sx > 0.0 else [4, 5, 6]:
		var f := on(a[j], a[j + 1], b[j + 1], b[j], c)
		m.box(Vector3(r * 0.34, 0.06, L * 0.075), f, EmpireKit.IRON)
		m.tone = tone
		m.box(Vector3(r * 0.2, 0.09, L * 0.02), f.translated_local(Vector3(0, 0, L * 0.015)), EmpireKit.LAMP)
		m.tone = 0.0
