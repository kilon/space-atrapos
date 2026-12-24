extends RefCounted
## The ships' armour (load by path - no class name): the layered pieces the reference sheets show over a ship's
## smooth skin - used by your ship (MinoanShip) and the empires' (EmpireHulls), drawn into any EmpireKit.Mesher:
##   shell - an armoured body lofted through rings of points: swelling and tapering along them (a smooth line through
##     every ring), its corners flowing round into each other (the surface touches each side's middle), each stretch a
##     plate of its own, real grooves between them, a zone a side (bold paint: a band's ring slanted makes a diagonal stripe);
##   bay - a machinery bay: a dark grille in a raised frame, lit bars across one end;
##   lightbar - a lit strip in an iron housing;   cowl - an engine's armoured casing, a drop drawn out aft, its nose a spike.
## Curved since 2026-12-23 (the user: "very straight lines, very straight surfaces ... I want you to not allow things to look
## so boxy and blocky"): flat facets before. Flat stay the bays, the lights and the ends' faces.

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


const ALONG := 3        # a plate's rows along (a short one: 2)


## The ring `f` of the way from ring `i` to the next, along a smooth line through all the rings (monotone: no overshoot -
## it's as wide as the widest ring, not wider).
static func _at(rings: Array, i: int, f: float) -> Array:
	var last := rings.size() - 1
	var a: Array = rings[i]
	var b: Array = rings[i + 1]
	if f <= 0.0:
		return a
	if f >= 1.0:
		return b
	var p: Array = rings[maxi(i - 1, 0)]
	var q: Array = rings[mini(i + 2, last)]
	var out: Array = []
	var f2 := f * f
	var f3 := f2 * f
	for k in a.size():
		var A: Vector3 = a[k]
		var B: Vector3 = b[k]
		var h := maxf(A.distance_to(B), 1e-4)
		var d := B - A
		var d0: Vector3 = (A - (p[k] as Vector3)) * (h / maxf(A.distance_to(p[k]), 1e-4)) if i > 0 else d
		var d1: Vector3 = ((q[k] as Vector3) - B) * (h / maxf(B.distance_to(q[k]), 1e-4)) if i + 2 <= last else d
		var m0 := d if i == 0 else _slope(d0, d)
		var m1 := d if i + 2 > last else _slope(d, d1)
		out.append(A * (2.0 * f3 - 3.0 * f2 + 1.0) + m0 * (f3 - 2.0 * f2 + f) + B * (3.0 * f2 - 2.0 * f3) + m1 * (f3 - f2))
	return out


static func _slope(a: Vector3, b: Vector3) -> Vector3:
	var o := Vector3.ZERO
	for c in 3:
		o[c] = 0.0 if a[c] * b[c] <= 0.0 else 2.0 * a[c] * b[c] / (a[c] + b[c])
	return o


## A ring's corners rounded: its sides' lines - [[points along the side: from its first corner's middle, through its own
## middle, to its next corner's]...], [] a side in `skip` (against the hull: the corners beside it stay where they are).
static func _round(ring: Array, skip: Array, fine: bool) -> Array:
	var n := ring.size()
	var out: Array = []
	for j in n:
		if j in skip:
			out.append([])
			continue
		var a: Vector3 = ring[j]
		var b: Vector3 = ring[(j + 1) % n]
		var m := (a + b) * 0.5
		var hold_a := posmod(j - 1, n) in skip
		var hold_b := (j + 1) % n in skip
		var ma := ((ring[posmod(j - 1, n)] as Vector3) + a) * 0.5
		var mb := (b + (ring[(j + 2) % n] as Vector3)) * 0.5
		var pts: Array = []
		for u: float in ([0.5, 0.75, 1.0] if fine else [0.5, 1.0]):
			pts.append(a.lerp(m, (u - 0.5) * 2.0) if hold_a else ma * (1.0 - u) * (1.0 - u) + a * 2.0 * u * (1.0 - u) + m * u * u)
		for u: float in ([0.25, 0.5] if fine else [0.5]):
			pts.append(m.lerp(b, u * 2.0) if hold_b else m * (1.0 - u) * (1.0 - u) + b * 2.0 * u * (1.0 - u) + mb * u * u)
		out.append(pts)
	return out


## Its outward normals, smooth round it and along (`fore` / `aft`: the rounded rings just before and after it).
static func _norms(c: Array, fore: Array, aft: Array, mid: Vector3) -> Array:
	var n := c.size()
	var out: Array = []
	for j in n:
		var line: Array = c[j]
		var ns: Array = []
		for k in line.size():
			var p0: Vector3 = line[maxi(k - 1, 0)]
			var p1: Vector3 = line[mini(k + 1, line.size() - 1)]
			var pv: Array = c[posmod(j - 1, n)]
			var nx: Array = c[(j + 1) % n]
			if k == 0 and not pv.is_empty():
				p0 = pv[pv.size() - 2]
			elif k == line.size() - 1 and not nx.is_empty():
				p1 = nx[1]
			var v := (p1 - p0).cross((aft[j][k] as Vector3) - (fore[j][k] as Vector3))
			v = v.normalized() if v.length_squared() > 1e-14 else ((line[k] as Vector3) - mid).normalized()
			ns.append(-v if v.dot((line[k] as Vector3) - mid) < 0.0 else v)
		out.append(ns)
	return out


## The rounded ring as a cage has it (_round's shape in the fewest points): {p: a point a corner - on its curve, where the
## paint of its two sides meets -, c: a side's two Bezier handles (its middle touched)}.
static func cage_ring(ring: Array, skip: Array) -> Dictionary:
	var n := ring.size()
	var ps: Array = []
	var tin: Array = []    # (the curve's way at each point: into its side, out of the one before)
	var tout: Array = []
	for j in n:
		var a: Vector3 = ring[posmod(j - 1, n)]
		var b: Vector3 = ring[j]
		var c: Vector3 = ring[(j + 1) % n]
		if posmod(j - 1, n) in skip or j in skip:
			ps.append(b)
			tin.append((c - b).normalized())
			tout.append((b - a).normalized())
			continue
		ps.append(a * 0.125 + b * 0.75 + c * 0.125)
		tin.append((c - a).normalized())
		tout.append((c - a).normalized())
	var hs: Array = []
	for j in n:
		var k := (j + 1) % n
		var p0: Vector3 = ps[j]
		var p1: Vector3 = ps[k]
		if j in skip:
			hs.append(PackedVector3Array())
			continue
		var m := ((ring[j] as Vector3) + (ring[k] as Vector3)) * 0.5
		var t := (tin[j] as Vector3) - (tout[k] as Vector3)
		var len_ := p0.distance_to(p1)
		var h := len_ / 3.0
		if t.length_squared() > 1e-4:
			h = clampf((m - (p0 + p1) * 0.5).dot(t) / t.length_squared() * 8.0 / 3.0, len_ * 0.15, len_ * 0.6)
		hs.append(PackedVector3Array([p0 + (tin[j] as Vector3) * h, p1 - (tout[k] as Vector3) * h]))
	return {"p": ps, "c": hs}


## `rings`: [[Vector3...]...], the same number of points each; `zones`: a stretch's zone (or one a side: [int...]) each;
## `skip`: the sides never seen (against the hull); `caps`: [its first end closed, its last]; `cap_zone`.
static func shell(m: EmpireKit.Mesher, rings: Array, zones: Array, skip := [], caps := [true, true], cap_zone := EmpireKit.IRON, groove := GROOVE, depth := DEPTH) -> void:
	ShipKit._grp(m)
	if m.has_method("ec_shell"):   # (a spline cage's recorder: a point a corner, curved edges between - ship_cage.gd)
		m.call("ec_shell", rings, zones, skip, caps, cap_zone, groove, depth)
		return
	if m.fa:   # (the native code: the same to the last bit - native/src/faces.cpp)
		var ps := PackedVector3Array()
		var zs := PackedInt32Array()
		for r: Array in rings:
			ps.append_array(PackedVector3Array(r))
		var sides := (rings[0] as Array).size()
		for i in rings.size() - 1:
			for j in sides:
				zs.append(int(zones[i][j]) if zones[i] is Array else int(zones[i]))
		m.n += m.fa.shell(ps, sides, zs, PackedInt32Array(skip), bool(caps[0]), bool(caps[1]), cap_zone, groove, depth, m.tone, EmpireKit.IRON)
		return
	var last := rings.size() - 2
	var fine: bool = (rings[0] as Array).size() < 8   # (few corners: more points round each)
	for i in last + 1:
		var len_ := maxf(_mid(rings[i]).distance_to(_mid(rings[i + 1])), 0.01)
		var g := minf(groove / len_, 0.3)
		var f0 := 0.0 if i == 0 else g
		var f1 := 1.0 if i == last else 1.0 - g
		var zone: Variant = zones[i]
		var rows := ALONG if len_ > _mid(rings[i]).distance_to((rings[i] as Array)[0]) * 0.7 else 2
		var cs: Array = []
		var ns: Array = []
		for k in rows + 1:
			var f := lerpf(f0, f1, float(k) / rows)
			var raw := _at(rings, i, f)
			var c := _round(raw, skip, fine)
			cs.append(c)
			ns.append(_norms(c, _round(_at(rings, i, maxf(f - 0.05, 0.0)), skip, fine), _round(_at(rings, i, minf(f + 0.05, 1.0)), skip, fine), _mid(raw)))
		for k in rows:
			for j in (rings[0] as Array).size():
				var a: Array = cs[k][j]
				var b: Array = cs[k + 1][j]
				for q in a.size() - 1:
					m.quad_n(a[q], a[q + 1], b[q + 1], b[q], ns[k][j][q], ns[k][j][q + 1], ns[k + 1][j][q + 1], ns[k + 1][j][q], int(zone[j]) if zone is Array else int(zone))
		if i < last:   # (the groove after it: down and up)
			var gn := minf(groove / maxf(_mid(rings[i + 1]).distance_to(_mid(rings[i + 2])), 0.01), 0.3)
			var ra := _at(rings, i, f1)
			var rb := _at(rings, i + 1, gn)
			var walls := [_round(ra, skip, fine), _round(_in(_between(ra, rb, 0.5), depth), skip, fine), _round(rb, skip, fine)]
			var c := _mid(rings[i + 1])
			for w in 2:
				for j in (rings[0] as Array).size():
					var a: Array = walls[w][j]
					var b: Array = walls[w + 1][j]
					for q in range(0, a.size() - 1):
						m.quad(a[q], a[q + 1], b[q + 1], b[q], EmpireKit.IRON, c)
	for e in 2:
		if caps[e]:
			var r: Array = rings[0 if e == 0 else last + 1]
			_end(m, _round(r, skip, fine), r, skip, cap_zone, (_mid(r) - _mid(rings[1 if e == 0 else last])).normalized())


## A shell's end closed: its rounded outline filled from its middle.
static func _end(m: EmpireKit.Mesher, c: Array, ring: Array, skip: Array, zone: int, out: Vector3) -> void:
	var line: Array = []
	for j in c.size():
		var pts: Array = c[j]
		if pts.is_empty():   # (the side against the hull: its two corners are the lines' ends beside it)
			continue
		for q in pts.size():
			if line.is_empty() or (line[line.size() - 1] as Vector3).distance_to(pts[q]) > 1e-4:
				line.append(pts[q])
	if (line[0] as Vector3).distance_to(line[line.size() - 1]) < 1e-4:
		line.pop_back()
	var mid := _mid(ring)
	var n := line.size()
	if n % 2 == 1:   # (quads: two of its edges and the middle; an odd one split)
		line.append((line[n - 1] as Vector3).lerp(line[0], 0.5))
		n += 1
	for q in range(0, n, 2):
		m.quad(mid, line[q], line[q + 1], line[(q + 2) % n], zone, mid - out)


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
		var f := on(a[j], a[j + 1], b[j + 1], b[j], c).translated_local(Vector3(0, r * 0.075, 0))   # (proud of its curve)
		m.box(Vector3(r * 0.34, 0.06, L * 0.075), f, EmpireKit.IRON)
		m.tone = tone
		m.box(Vector3(r * 0.2, 0.09, L * 0.02), f.translated_local(Vector3(0, 0, L * 0.015)), EmpireKit.LAMP)
		m.tone = 0.0
