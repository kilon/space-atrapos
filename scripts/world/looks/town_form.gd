extends RefCounted
## The towns' curved building forms (since 2026-12-23, the user: no asset all straight lines and flat faces): round
## corner towers, rolled parapets, coved cornices, flared plinths, arched hoods, swept roofs, barrel vaults, beehives,
## curved crests - each empire's own mix. Drawn on a town's builder `b` (CosmosTown.Builder) after its walls: the rooms,
## doors, solids and the town's dice stay as they were (every form puts the dice back). Smooth quads in strips and
## rings only: town_ec.gd makes them light cages (few points on arcs). Loaded by path.

const T := preload("res://scripts/world/build/build_kit.gd")
const TOWN := "res://scripts/world/life/cosmos_town.gd"
const PLAIN := ["", "dungeon", "cave", "pirates"]   # (no forms of these: their own looks)
# the palette's slots (CosmosTown's)
const WALL := CosmosTown.WALL
const STONE := CosmosTown.STONE
const PALE := CosmosTown.PALE
const RED := CosmosTown.RED
const BLACK := CosmosTown.BLACK
const TRIM := CosmosTown.TRIM
const JAR := CosmosTown.JAR
const ROOF := CosmosTown.ROOF

## Each empire's corner tower: [its shaft's slot, its cap's, a band's, [Vector2(radius, share of the height)...] - its
## shaft -, [Vector2(radius, metres over the wall's top)...] - its cap].
const TOWER := {
	"athens": [PALE, TRIM, [Vector2(0.56, 0.0), Vector2(0.44, 0.07), Vector2(0.45, 0.45), Vector2(0.38, 0.9)],
		[Vector2(0.62, 0.02), Vector2(0.62, 0.5), Vector2(0.24, 0.62), Vector2(0.36, 0.86), Vector2(0.3, 1.08), Vector2(0.0, 1.36)]],
	"ionia": [PALE, BLACK, [Vector2(0.6, 0.0), Vector2(0.4, 0.08), Vector2(0.36, 0.5), Vector2(0.4, 0.92)],
		[Vector2(0.66, 0.04), Vector2(0.64, 0.5), Vector2(0.4, 0.66), Vector2(0.44, 0.98), Vector2(0.14, 1.3), Vector2(0.0, 1.75)]],
	"sparta": [STONE, ROOF, [Vector2(1.0, 0.0), Vector2(0.72, 0.22), Vector2(0.6, 0.6), Vector2(0.62, 0.9)],
		[Vector2(0.86, 0.0), Vector2(0.88, 0.62), Vector2(0.72, 0.95), Vector2(0.4, 1.18), Vector2(0.0, 1.26)]],
	"mycenae": [STONE, STONE, [Vector2(1.02, 0.0), Vector2(0.98, 0.18), Vector2(0.72, 0.55), Vector2(0.66, 0.92)],
		[Vector2(0.78, 0.0), Vector2(0.82, 0.5), Vector2(0.7, 1.0), Vector2(0.4, 1.5), Vector2(0.0, 1.8)]],
	"cyclades": [WALL, WALL, [Vector2(1.05, 0.0), Vector2(0.72, 0.2), Vector2(0.52, 0.55), Vector2(0.48, 0.95)],
		[Vector2(0.5, 0.2), Vector2(0.5, 0.5), Vector2(0.42, 0.8), Vector2(0.24, 0.98), Vector2(0.0, 1.05)]],
}
## The slopes' shape of its roofs (gable): "sweep" (flared eaves), "bell" (an S), "barrel" (round).
const SLOPE := {"athens": "sweep", "ionia": "bell", "sparta": "barrel", "mycenae": "barrel", "cyclades": "barrel"}


static func on(emp: String) -> bool:
	return TOWER.has(emp)


# --- The drawing ------------------------------------------------------------------------------

static func _col(b, slot: int, y := 0.0) -> Color:
	return Color(slot / 255.0, b.rng.randf(), fposmod(y, 8.0) / 8.0)


## A profile's normals (out, up), averaged along it; a point given twice: a crisp edge.
static func _nrm(prof: Array) -> Array:
	var out: Array = []
	for i in prof.size():
		var p: Vector2 = prof[maxi(i - 1, 0)]
		var q: Vector2 = prof[mini(i + 1, prof.size() - 1)]
		var t := (q - p).normalized()
		out.append(Vector2(t.y, -t.x))
	return out


## `prof` [Vector2(out, up)...] drawn along the line p0..p1, out along `n`.
static func sweep(b, p0: Vector3, p1: Vector3, n: Vector3, prof: Array, slot: int) -> void:
	var nr := _nrm(prof)
	var col := _col(b, slot, p0.y)
	for i in prof.size() - 1:
		var a: Vector2 = prof[i]
		var c: Vector2 = prof[i + 1]
		if a.distance_to(c) < 0.0001:
			continue
		var va := n * a.x + Vector3(0, a.y, 0)
		var vc := n * c.x + Vector3(0, c.y, 0)
		var na: Vector3 = (n * nr[i].x + Vector3(0, nr[i].y, 0)).normalized()
		var nc: Vector3 = (n * nr[i + 1].x + Vector3(0, nr[i + 1].y, 0)).normalized()
		b.quad_n(p0 + va, p1 + va, p1 + vc, p0 + vc, na, na, nc, nc, col)


## `prof` [Vector2(radius, up)...] turned round `at` from angle a0 to a1 (0: +x, a quarter turn: +z).
static func turn(b, at: Vector3, prof: Array, a0: float, a1: float, segs: int, slot: int) -> void:
	var nr := _nrm(prof)
	var col := _col(b, slot, at.y)
	for i in prof.size() - 1:
		var p: Vector2 = prof[i]
		var q: Vector2 = prof[i + 1]
		if p.distance_to(q) < 0.0001 or (p.x < 0.001 and q.x < 0.001):
			continue
		for k in segs:
			var u := lerpf(a0, a1, float(k) / segs)
			var v := lerpf(a0, a1, float(k + 1) / segs)
			var d0 := Vector3(cos(u), 0, sin(u))
			var d1 := Vector3(cos(v), 0, sin(v))
			var up := Vector3.UP
			b.quad_n(at + d0 * p.x + up * p.y, at + d1 * p.x + up * p.y, at + d1 * q.x + up * q.y, at + d0 * q.x + up * q.y,
				(d0 * nr[i].x + up * nr[i].y).normalized(), (d1 * nr[i].x + up * nr[i].y).normalized(),
				(d1 * nr[i + 1].x + up * nr[i + 1].y).normalized(), (d0 * nr[i + 1].x + up * nr[i + 1].y).normalized(), col)


const OUT := [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]   # (a block's sides: 0 -x, 1 +x, 2 -z, 3 +z)

## Side `s` of mn..mx: its two ends on the ground.
static func _side(mn: Vector2, mx: Vector2, s: int) -> Array:
	match s:
		0: return [Vector3(mn.x, 0, mn.y), Vector3(mn.x, 0, mx.y)]
		1: return [Vector3(mx.x, 0, mn.y), Vector3(mx.x, 0, mx.y)]
		2: return [Vector3(mn.x, 0, mn.y), Vector3(mx.x, 0, mn.y)]
	return [Vector3(mn.x, 0, mx.y), Vector3(mx.x, 0, mx.y)]


## The corners of mn..mx: [at, the angle its outer quarter starts at].
static func _corners(mn: Vector2, mx: Vector2) -> Array:
	return [[Vector3(mn.x, 0, mn.y), PI], [Vector3(mx.x, 0, mn.y), PI * 1.5], [Vector3(mx.x, 0, mx.y), 0.0], [Vector3(mn.x, 0, mx.y), PI * 0.5]]


## A moulding of profile `prof` round mn..mx at height `y`, its corners turned; `cuts`: [[side, from, to]...] left open
## (metres along the side from its start).
static func belt(b, mn: Vector2, mx: Vector2, y: float, prof: Array, slot: int, cuts: Array = [], corner := 4) -> void:
	for s in 4:
		var e := _side(mn, mx, s)
		var p: Vector3 = e[0] + Vector3(0, y, 0)
		var d: Vector3 = (e[1] - e[0]).normalized()
		var L: float = (e[1] - e[0]).length()
		var at := 0.0
		var mine: Array = cuts.filter(func(c): return int(c[0]) == s)
		mine.sort_custom(func(c, f): return c[1] < f[1])
		for c: Array in mine + [[s, L, L]]:
			if float(c[1]) - at > 0.05:
				sweep(b, p + d * at, p + d * float(c[1]), OUT[s], prof, slot)
				for q: Array in [[at, -1.0], [float(c[1]), 1.0]]:   # (its ends at an opening closed)
					if float(q[0]) > 0.01 and float(q[0]) < L - 0.01:
						_end(b, p + d * float(q[0]), OUT[s], d * float(q[1]), prof, slot)
			at = maxf(at, float(c[2]))
	if corner > 0:
		for c: Array in _corners(mn, mx):
			turn(b, (c[0] as Vector3) + Vector3(0, y, 0), prof, c[1], float(c[1]) + PI * 0.5, corner, slot)


## A moulding's cut end: from its profile in to the wall.
static func _end(b, at: Vector3, out: Vector3, n: Vector3, prof: Array, slot: int) -> void:
	var col := _col(b, slot, at.y)
	for i in prof.size() - 1:
		var p: Vector2 = prof[i]
		var q: Vector2 = prof[i + 1]
		if absf(p.y - q.y) < 0.001 or p.x + q.x < 0.01 or q.y < p.y:
			continue
		b.quad(at + Vector3(0, p.y, 0), at + out * p.x + Vector3(0, p.y, 0), at + out * q.x + Vector3(0, q.y, 0), at + Vector3(0, q.y, 0), n, col)


# --- The pieces -------------------------------------------------------------------------------

## A parapet's or coping's roll: `h` high, `o` out, flat on top where it's stood on.
static func roll(h: float, o: float) -> Array:
	return [Vector2(0.0, 0.0), Vector2(o * 0.55, 0.0), Vector2(o * 0.55, 0.0), Vector2(o * 1.15, h * 0.5), Vector2(o * 0.55, h),
		Vector2(o * 0.55, h), Vector2(0.0, h), Vector2(0.0, h), Vector2(0.0, 0.0)]


## CosmosTown.Builder.ring's parapet, rolled (its solids and the stair's gap: ring's own).
static func parapet(b, mn: Vector2, mx: Vector2, y0: float, y1: float, o: float, slot: int, gap: Rect2) -> void:
	var dice: int = b.rng.state
	var cuts: Array = []
	if gap.has_area():
		for s in 4:
			var e := _side(mn, mx, s)
			var a: Vector3 = e[0]
			var c: Vector3 = e[1]
			var on_x := s >= 2
			var across := a.z if on_x else a.x
			if across < (gap.position.y if on_x else gap.position.x) or across > (gap.end.y if on_x else gap.end.x):
				continue
			var g0 := (gap.position.x - a.x) if on_x else (gap.position.y - a.z)
			var g1 := (gap.end.x - a.x) if on_x else (gap.end.y - a.z)
			if g1 > 0.0 and g0 < (c - a).length():
				cuts.append([s, maxf(g0, 0.0), g1])
	belt(b, mn, mx, y0, roll(y1 - y0, o), slot, cuts)
	b.rng.state = dice


## A round tower on a building's corner (`at`: the cells' corner at its foot; `from`: its outer quarter's first angle),
## `h` to the wall's top: three quarters of it - none inside the rooms.
static func tower(b, at: Vector3, from: float, h: float, k: float, emp: String) -> void:
	var S: Array = TOWER[emp]
	var prof: Array = (S[2] as Array).map(func(p: Vector2): return Vector2(p.x * k, p.y * h))
	turn(b, at, prof, from - PI * 0.5, from + PI, 8, S[0])
	var cap: Array = [Vector2((prof[prof.size() - 1] as Vector2).x, (prof[prof.size() - 1] as Vector2).y)]
	for p: Vector2 in S[3]:
		cap.append(Vector2(p.x * k, h + p.y * k))
	b.lathe(at, cap, 12, S[1], false)


## Half a tower against a long wall, facing `out`: a buttress, its head run into the wall.
static func buttress(b, at: Vector3, out: Vector3, h: float, k: float, emp: String) -> void:
	var S: Array = TOWER[emp]
	var a := atan2(out.z, out.x)
	var prof: Array = (S[2] as Array).map(func(p: Vector2): return Vector2(p.x * k, p.y * h))
	prof.append(Vector2(0.16, h * 0.97))
	turn(b, at, prof, a - PI * 0.5, a + PI * 0.5, 6, S[0])


## A hood over an opening: a band curved up over it from `w` either side of `at` (its springing, on the wall's face),
## `rise` high, `depth` out, `t` thick.
static func hood(b, at: Vector3, out: Vector3, w: float, rise: float, depth: float, t: float, slot: int, segs := 6) -> void:
	var rt := Vector3.UP.cross(out).normalized()
	var col := _col(b, slot)
	var p := func(i: int, r: float) -> Array:
		var a := PI * i / segs
		var d: Vector3 = (rt * -cos(a) * (rise / w) + Vector3.UP * sin(a)).normalized()
		return [at + rt * (-cos(a) * (w + r)) + Vector3(0, sin(a) * (rise + r), 0), d]
	var f := out * depth
	for strip in 3:   # (its face, rounded a little; its top; its underside - a strip each)
		for i in segs:
			var a0: Array = p.call(i, 0.0)
			var a1: Array = p.call(i + 1, 0.0)
			var c0: Array = p.call(i, t)
			var c1: Array = p.call(i + 1, t)
			match strip:
				0: b.quad_n(a0[0] + f, a1[0] + f, c1[0] + f, c0[0] + f, (out - a0[1] * 0.5).normalized(), (out - a1[1] * 0.5).normalized(), (out + c1[1] * 0.5).normalized(), (out + c0[1] * 0.5).normalized(), col)
				1: b.quad_n(c0[0], c1[0], c1[0] + f, c0[0] + f, c0[1], c1[1], c1[1], c0[1], col)
				2: b.quad_n(a0[0], a1[0], a1[0] + f, a0[0] + f, -a0[1], -a1[1], -a1[1], -a0[1], col)
	for sd: float in [-1.0, 1.0]:   # (its feet)
		var q := at + rt * sd * w
		b.quad(q, q + rt * sd * t, q + rt * sd * t + out * depth, q + out * depth, Vector3.DOWN, col)


## A curved crest standing on a parapet: a bell-shaped gable `w` wide, `h` high, its middle at `at`, facing `out`.
static func crest(b, at: Vector3, out: Vector3, w: float, h: float, slot: int, edge: int, round_top := false) -> void:
	var rt := Vector3.UP.cross(out).normalized()
	var n := 8
	var d := out * 0.14
	var col := _col(b, slot)
	var ec := _col(b, edge)
	var hy := func(i: int) -> float:
		var u := 2.0 * i / n - 1.0
		return h * (sqrt(maxf(1.0 - u * u, 0.0)) if round_top else 0.5 + 0.5 * cos(PI * u)) + 0.02
	var sl := func(j: int) -> Vector3:
		var dh: float = hy.call(mini(j + 1, n)) - hy.call(maxi(j - 1, 0))
		return (Vector3.UP * (2.0 * w / n) - rt * dh).normalized()
	var o := out * 0.24
	var lip := Vector3(0, 0.16, 0)
	for strip in 5:   # (its two faces, its curved coping's top and two lips)
		for i in n:
			var a := at + rt * ((float(i) / n - 0.5) * w)
			var c := at + rt * ((float(i + 1) / n - 0.5) * w)
			var ha := Vector3(0, hy.call(i), 0)
			var hc := Vector3(0, hy.call(i + 1), 0)
			var na: Vector3 = sl.call(i)
			var nc: Vector3 = sl.call(i + 1)
			var ta := a + ha + Vector3(0, 0.1, 0)
			var tc := c + hc + Vector3(0, 0.1, 0)
			if strip < 2:
				var sd := 1.0 - 2.0 * strip
				b.quad(a + d * sd, c + d * sd, c + d * sd + hc, a + d * sd + ha, out * sd, col)
			elif strip == 2:
				b.quad_n(ta - o, tc - o, tc + o, ta + o, na, nc, nc, na, ec)
			else:
				var sd := 1.0 if strip == 3 else -1.0
				var lo := out * sd
				b.quad_n(ta + o * sd, tc + o * sd, tc + o * sd - lip, ta + o * sd - lip, (lo + na * 0.5).normalized(), (lo + nc * 0.5).normalized(), (lo - nc * 0.5).normalized(), (lo - na * 0.5).normalized(), ec)
	b.disc(at + d + Vector3(0, h * 0.45, 0), out, h * 0.2, 0.06, edge, 10)
	b.solids.append(AABB(at - rt.abs() * w * 0.25 - Vector3(0.14, 0, 0.14) * out.abs(), rt.abs() * w * 0.5 + Vector3(0.28, 0, 0.28) * out.abs() + Vector3(0, h * 0.8, 0)))


## A volute ornament over a roof's end (an acroterion): a bud between two curls, across `rt`.
static func acroterion(b, at: Vector3, rt: Vector3, k: float, slot: int) -> void:
	b.lathe(at, [Vector2(0.16 * k, 0.0), Vector2(0.24 * k, 0.35 * k), Vector2(0.14 * k, 0.8 * k), Vector2(0.0, 1.15 * k)], 6, slot, false)
	for sd: float in [-1.0, 1.0]:
		var pts: Array = []
		var rad: Array = []
		for i in 4:
			var a := lerpf(-0.5 * PI, 0.95 * PI, i / 3.0)
			pts.append(at + rt * sd * k * (0.34 + 0.28 * cos(a) + 0.02) + Vector3(0, k * (0.34 + 0.28 * sin(a)), 0))
			rad.append(lerpf(0.1, 0.035, i / 3.0) * k)
		b.tube(pts, rad, 4, slot)


## The height of a slope of shape `kind` at `t` (0 its eaves, 1 its ridge), of 1.
static func _h(kind: String, t: float) -> float:
	match kind:
		"sweep": return 0.5 * t + 0.5 * t * t
		"bell": return t - 0.62 * sin(TAU * t) / TAU
	return sqrt(maxf(1.0 - (1.0 - t) * (1.0 - t), 0.0))


## A roof of curved slopes over mn..mx from `y`, its ridge along its longer side (`along`: 0 x, 1 z, -1 by its size),
## the ridge rising to its ends (not a barrel's); pediments, a rolled ridge, acroteria.
static func gable(b, mn: Vector2, mx: Vector2, y: float, rise: float, kind: String, slot := JAR, ped := PALE, edge := TRIM, o := 0.5, along := -1, ornaments := true) -> void:
	var dice: int = b.rng.state
	var ax := (mx.x - mn.x) >= (mx.y - mn.y) if along < 0 else along == 0
	var U := Vector3(1, 0, 0) if ax else Vector3(0, 0, 1)      # (along the ridge)
	var V := Vector3(0, 0, 1) if ax else Vector3(1, 0, 0)      # (across it)
	var c := Vector3((mn.x + mx.x) * 0.5, y, (mn.y + mx.y) * 0.5)
	var hl := (mx.x - mn.x if ax else mx.y - mn.y) * 0.5
	var hw := (mx.y - mn.y if ax else mx.x - mn.x) * 0.5
	var L := hl + o
	var W := hw + o
	var round_it := kind == "barrel"
	var nl := 1 if round_it else 4
	var ns := 4
	var ts: Array = []
	for i in ns + 1:
		ts.append(1.0 - cos(PI * 0.5 * i / ns) if round_it else float(i) / ns)
	var hy := func(t: float, u: float) -> float:   # (u -1..1 along it)
		return rise * _h(kind, t) * (1.0 if round_it else 1.0 + 0.16 * u * u)
	var pt := func(sd: float, t: float, u: float) -> Vector3:
		return c + U * (u * L) + V * (sd * W * (1.0 - t)) + Vector3(0, hy.call(t, u), 0)
	var nrm := func(sd: float, i: int, u: float) -> Vector3:
		if round_it and i == 0:
			return V * sd
		if round_it and i == ns:
			return Vector3.UP
		var t0: float = ts[maxi(i - 1, 0)]
		var t1: float = ts[mini(i + 1, ns)]
		var dh: float = hy.call(t1, u) - hy.call(t0, u)
		return (V * sd * dh + Vector3.UP * W * (t1 - t0)).normalized()
	var col := Color(slot / 255.0, b.rng.randf(), 0.0)
	var pc := Color(ped / 255.0, b.rng.randf(), 0.0)
	var tc := Color(edge / 255.0, b.rng.randf(), 0.0)
	for sd: float in [-1.0, 1.0]:
		for j in nl:
			var u0 := -1.0 + 2.0 * j / nl
			var u1 := -1.0 + 2.0 * (j + 1) / nl
			for i in ns:
				b.quad_n(pt.call(sd, ts[i], u0), pt.call(sd, ts[i], u1), pt.call(sd, ts[i + 1], u1), pt.call(sd, ts[i + 1], u0),
					nrm.call(sd, i, u0), nrm.call(sd, i, u1), nrm.call(sd, i + 1, u1), nrm.call(sd, i + 1, u0), col)
		# (its eaves: a rounded gutter, the soffit back to the wall)
		var e0 := c - U * L + V * sd * W
		var e1 := c + U * L + V * sd * W
		sweep(b, e0, e1, V * sd, [Vector2(-o - 0.3, -0.1), Vector2(-0.06, -0.1), Vector2(-0.06, -0.1), Vector2(0.13, 0.02), Vector2(0.0, 0.14)], edge)
	for e: float in [-1.0, 1.0]:   # (its ends: the pediment, the curved edge over it)
		var n := U * e
		for sd: float in [-1.0, 1.0]:
			for i in ns:
				var a: Vector3 = pt.call(sd, ts[i], e)
				var d: Vector3 = pt.call(sd, ts[i + 1], e)
				var lo := Vector3(0, 0.24, 0)
				b.quad(a, d, d - lo, a - lo, n, tc)
				var back := n * -(o * 0.6)
				b.quad(a - lo, d - lo, d - lo + back, a - lo + back, Vector3.DOWN, tc)
				b.quad(Vector3(a.x, y - 0.1, a.z) + back, Vector3(d.x, y - 0.1, d.z) + back, d + back - lo * 0.5, a + back - lo * 0.2, n, pc)
		var top: Vector3 = pt.call(1.0, 1.0, e)
		if ornaments:
			b.disc(c + n * (L - o * 0.6) + Vector3(0, rise * 0.4, 0), n, rise * 0.2, 0.08, edge, 12)
			acroterion(b, top - n * 0.25, V, clampf(rise * 0.42, 0.6, 1.3), edge)
	# (the ridge: a roll along it)
	for j in nl:
		var q0: Vector3 = pt.call(1.0, 1.0, -1.0 + 2.0 * j / nl)
		var q1: Vector3 = pt.call(1.0, 1.0, -1.0 + 2.0 * (j + 1) / nl)
		for i in 4:
			var d0 := V * cos(PI * i / 4.0) + Vector3.UP * sin(PI * i / 4.0)
			var d1 := V * cos(PI * (i + 1) / 4.0) + Vector3.UP * sin(PI * (i + 1) / 4.0)
			var dn := Vector3(0, -0.04, 0)
			b.quad_n(q0 + d0 * 0.15 + dn, q1 + d0 * 0.15 + dn, q1 + d1 * 0.15 + dn, q0 + d1 * 0.15 + dn, d0, d0, d1, d1, tc)
	b.rng.state = dice


## A beehive (Mycenae's tholos form): courses of stone closing to a gold cap; solid.
static func beehive(b, at: Vector3, r: float, h: float, slot: int, cap: int, segs := 16) -> void:
	var prof: Array = [Vector2(r * 1.1, 0.0), Vector2(r * 1.1, h * 0.08), Vector2(r, h * 0.1)]
	for i in range(1, 7):
		var t := i / 6.0
		prof.append(Vector2(r * pow(1.0 - pow(t, 1.8), 0.72), h * (0.1 + 0.9 * t)))
	b.lathe(at, prof, segs, slot, false)
	b.lathe(at + Vector3(0, h * 0.95, 0), [Vector2(r * 0.2, 0.0), Vector2(r * 0.17, h * 0.05), Vector2(r * 0.07, h * 0.1), Vector2(r * 0.1, h * 0.16), Vector2(0.0, h * 0.24)], 8, cap, false)
	b.solids.append(AABB(at - Vector3(r * 0.8, 0, r * 0.8), Vector3(r * 1.6, h * 0.8, r * 1.6)))


## A round pavilion: a ring of slim columns under a bell dome (Ionia's roofs).
static func pavilion(b, at: Vector3, r: float, h: float, dome: int, edge: int) -> void:
	b.lathe(at, [Vector2(r * 1.2, 0.0), Vector2(r * 1.2, 0.2), Vector2(r * 1.08, 0.3)], 14, PALE)
	for i in 6:
		var a := TAU * i / 6.0
		b.lathe(at + Vector3(cos(a) * r * 0.9, 0.3, sin(a) * r * 0.9), [Vector2(0.17, 0.0), Vector2(0.12, 0.15), Vector2(0.11, h - 0.5), Vector2(0.2, h - 0.3)], 6, PALE, false)
	b.lathe(at + Vector3(0, h, 0), [Vector2(0.0, 0.0), Vector2(r * 1.1, 0.0), Vector2(r * 1.18, 0.16), Vector2(r * 1.02, 0.32)], 14, edge, false)
	b.lathe(at + Vector3(0, h + 0.3, 0), [Vector2(r * 1.02, 0.0), Vector2(r * 0.98, r * 0.35), Vector2(r * 0.72, r * 0.72), Vector2(r * 0.32, r * 0.98), Vector2(r * 0.1, r * 1.25), Vector2(0.0, r * 1.7)], 14, dome, false)
	b.solids.append(AABB(at - Vector3(r, 0, r), Vector3(r * 2.0, h + r, r * 2.0)))


# --- A building's outside ------------------------------------------------------------------------

## The outside of a building's walls (mn..mx: its cells' edges) dressed: from its foot `y0`, its floor `base`, to its
## roof `top`. `outer`: its outer pieces [[piece, foot's middle, out]...] (doorways, arches, windows).
static func walls(b, mn: Vector2, mx: Vector2, y0: float, base: float, top: float, outer: Array) -> void:
	var emp: String = b.emp
	if not TOWER.has(emp):
		return
	var dice: int = b.rng.state
	if b._blk != "":
		b.sub(b._blk, "mouldings", Vector3((mn.x + mx.x) * 0.5, y0, (mn.y + mx.y) * 0.5))
	var o3 := T.WALL_T * 0.5
	var f0 := mn - Vector2(o3, o3)
	var f1 := mx + Vector2(o3, o3)
	var up := y0 > 1.2   # (a room on a roof: slighter)
	var cuts: Array = []
	for p: Array in outer:
		if not str(p[0]) in ["doorway", "door", "arch", "gate"] or absf((p[1] as Vector3).y - base) > 0.5:
			continue
		var s := OUT.find((p[2] as Vector3).round())
		var a: Vector3 = _side(f0, f1, s)[0]
		var u := absf((p[1] as Vector3).z - a.z) if s < 2 else absf((p[1] as Vector3).x - a.x)
		var w := 1.0 if str(p[0]) in ["doorway", "door"] else 1.75
		cuts.append([s, u - w, u + w])
	# Its foot flares out to the ground; its head coves out under the parapet.
	var fl := 0.2 if up else (0.5 if emp in ["mycenae", "cyclades", "sparta"] else 0.34)
	var fh := base - y0 + (0.5 if up else 0.85)
	belt(b, f0, f1, y0, [Vector2(fl, 0.0), Vector2(lerpf(0.05, fl, 0.3), fh * 0.42), Vector2(0.05, fh)],
		PALE if emp in ["athens", "ionia"] else (WALL if emp == "cyclades" else STONE), cuts, 0)
	var cv := 0.3 if emp != "cyclades" else 0.22
	belt(b, f0, f1, top - 0.5, [Vector2(0.07, 0.0), Vector2(lerpf(0.07, cv, 0.3), 0.3), Vector2(cv, 0.5)], {"athens": PALE, "ionia": BLACK, "cyclades": WALL, "sparta": ROOF, "mycenae": TRIM}[emp], [], 0)
	# Its corners round towers; the long walls of the empires of stone buttressed.
	var k := 0.72 if up else (1.0 if top - y0 < 8.0 else 1.25)
	for c: Array in _corners(mn, mx):
		tower(b, (c[0] as Vector3) + Vector3(0, y0, 0), c[1], top - y0, k, emp)
	if not up and emp in ["sparta", "mycenae", "cyclades"]:
		for s in 4:
			var e := _side(mn, mx, s)
			var L: float = (e[1] - e[0]).length()
			var n := roundi(L / T.CELL)
			var step := 2 if n < 7 else 3
			for i in range(step, n - 1, step):
				buttress(b, (e[0] as Vector3).lerp(e[1], float(i) / n) + Vector3(0, y0, 0), OUT[s], top - y0 - 0.45, 0.8, emp)
	# Its openings under curved hoods.
	for p: Array in outer:
		var out: Vector3 = p[2]
		var at: Vector3 = p[1] + out * o3
		var hs: int = {"athens": PALE, "ionia": BLACK, "cyclades": RED, "sparta": RED, "mycenae": TRIM}[emp]
		match str(p[0]):
			"window":
				hood(b, at + Vector3(0, 2.2, 0), out, 0.86, 0.34 if emp != "cyclades" else 0.5, 0.2, 0.11, hs, 6)
			"doorway", "door":
				if (p[1] as Vector3).y < base + 0.5:
					hood(b, at + Vector3(0, 2.62, 0), out, 1.12, 0.62, 0.55, 0.16, hs, 8)
	b.rng.state = dice


## A house's roof (its cells mn..mx at `top`, its door's side): what crowns it, by where it stands. `busy`: a room, a
## pergola or a dome is on it already.
static func house_roof(b, mn: Vector2, mx: Vector2, top: float, door: int, busy: bool) -> void:
	var emp: String = b.emp
	if not TOWER.has(emp):
		return
	var dice: int = b.rng.state
	var pick := hash([roundi(mn.x * 10.0), roundi(mn.y * 10.0), 41]) % 100
	var o3 := T.WALL_T * 0.5
	var f0 := mn - Vector2(o3, o3)
	var f1 := mx + Vector2(o3, o3)
	var c := Vector3((mn.x + mx.x) * 0.5, top, (mn.y + mx.y) * 0.5)
	var small := minf(mx.x - mn.x, mx.y - mn.y)
	if b._bid != "":
		b.sub(b._bid, "crown", c)
	var over := false   # (a roof over all of it: no crest)
	if not busy:
		match emp:
			"athens":
				if pick < 62:
					over = true
					gable(b, f0, f1, top + 0.55, small * 0.24, "sweep")
			"ionia":
				if pick < 34:
					over = true
					gable(b, f0, f1, top + 0.55, small * 0.27, "bell", JAR, PALE, BLACK)
				elif pick < 72:
					pavilion(b, c, clampf(small * 0.17, 1.5, 2.4), 2.6, RED, BLACK)
			"sparta":
				if pick < 60:
					over = true
					gable(b, f0, f1, top + 0.55, small * 0.2, "barrel", RED if pick < 26 else JAR, STONE, TRIM, 0.35, -1, pick < 40)
			"mycenae":
				if pick < 66:
					beehive(b, c, small * 0.33, small * 0.36, STONE, TRIM)
			"cyclades":
				if pick < 60:   # (a long vault to one side, whitewashed)
					var q0 := mn + Vector2(1.0, 1.0)
					var q1 := Vector2(mx.x - 1.0, mn.y + 1.0 + small * 0.42)
					gable(b, q0, q1, top, small * 0.17, "barrel", WALL, WALL, WALL, 0.12, 0, false)
					b.solids.append(AABB(Vector3(q0.x, top, q0.y), Vector3(q1.x - q0.x, small * 0.13, q1.y - q0.y)))
	if not over and door >= 0:   # (its front's parapet rising in a curve over the street)
		var e := _side(f0, f1, door)
		var L: float = (e[1] - e[0]).length()
		var m: Vector3 = (e[0] + e[1]) * 0.5 + OUT[door] * 0.1 + Vector3(0, top + 0.45, 0)
		crest(b, m, OUT[door], minf(L * 0.5, 7.0), 1.25, {"mycenae": STONE, "sparta": ROOF}.get(emp, WALL), {"ionia": BLACK, "cyclades": RED}.get(emp, TRIM), emp in ["sparta", "mycenae"])
	b.rng.state = dice


## The palace's long ranges' roofs (f0..f1: its walls' faces, `top`): Sparta a great barrel, Mycenae three beehives,
## the Cyclades domes either side of the great one.
static func range_roof(b, f0: Vector2, f1: Vector2, top: float) -> void:
	var dice: int = b.rng.state
	var ax := f1.x - f0.x > f1.y - f0.y
	var U := Vector3(1, 0, 0) if ax else Vector3(0, 0, 1)
	var L := maxf(f1.x - f0.x, f1.y - f0.y)
	var W := minf(f1.x - f0.x, f1.y - f0.y)
	var c := Vector3((f0.x + f1.x) * 0.5, top, (f0.y + f1.y) * 0.5)
	match str(b.emp):
		"sparta":
			b.gable(f0, f1, top + 0.5, W * 0.24)
		"mycenae":
			beehive(b, c, W * 0.36, W * 0.44, STONE, TRIM, 20)
			for sd: float in [-1.0, 1.0]:
				beehive(b, c + U * sd * L * 0.33, W * 0.26, W * 0.3, STONE, TRIM)
		"cyclades":
			for sd: float in [-1.0, 1.0]:
				b.dome(c + U * sd * L * 0.32, W * 0.2, RED, 0.8)
	b.rng.state = dice


## A temple's long walls (the Cyclades', Mycenae's: no colonnade round them): buttresses down them, a flared foot, a
## cove under its roof; Mycenae's beehive over the god.
static func temple(b, e: Dictionary, at: Callable, cw: float, cv0: float, cv1: float, fy: float, top: float) -> void:
	var emp: String = b.emp
	if not emp in ["mycenae", "cyclades"]:
		return
	var dice: int = b.rng.state
	var rt: Vector3 = e["rt"]
	var slot := STONE if emp == "mycenae" else WALL
	for sd: float in [-1.0, 1.0]:
		var a: Vector3 = at.call(e, sd * cw, cv0, fy)
		var c: Vector3 = at.call(e, sd * cw, cv1, fy)
		sweep(b, a, c, rt * sd, [Vector2(0.62, 0.0), Vector2(0.36, 0.4), Vector2(0.16, 1.0), Vector2(0.05, 1.7)], slot)
		var h := top - fy
		sweep(b, a + Vector3(0, h - 0.5, 0), c + Vector3(0, h - 0.5, 0), rt * sd, [Vector2(0.06, 0.0), Vector2(0.16, 0.25), Vector2(0.45, 0.5)], TRIM if emp == "mycenae" else WALL)
		for i in 6:
			buttress(b, a.lerp(c, (i + 0.35) / 5.7), rt * sd, h - 1.15, 1.0, emp)
	var q0: Vector3 = at.call(e, -11.6, 1.6, 0.0)
	var q1: Vector3 = at.call(e, 11.6, 32.4, 0.0)
	var r0 := Vector2(minf(q0.x, q1.x), minf(q0.z, q1.z))
	var r1 := Vector2(maxf(q0.x, q1.x), maxf(q0.z, q1.z))
	belt(b, r0, r1, top - 0.05, [Vector2(0.0, 0.0), Vector2(0.12, 0.0), Vector2(0.12, 0.0), Vector2(0.55, 0.5), Vector2(0.12, 0.98)], slot)   # (its roof's edge: a great round roll)
	for c: Array in _corners(r0, r1):
		b.lathe((c[0] as Vector3) + Vector3(0, top + 1.5, 0), [Vector2(0.7, 0.0), Vector2(0.85, 0.5), Vector2(0.55, 1.1), Vector2(0.0, 1.45)], 12, slot, false)
	if emp == "mycenae":
		beehive(b, at.call(e, 0.0, float(e["vs"]) - 6.0, top + 1.55), 7.4, 7.2, STONE, TRIM, 22)
	b.rng.state = dice
