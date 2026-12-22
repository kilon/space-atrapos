extends RefCounted
## What stands about a farm (farm_site.gd builds it with each farmhouse and the market): a farmyard behind the house - trodden
## earth inside a dry-stone wall open to both sides, a haystack on its pole, a two-wheeled cart, the woodpile against the
## terrace, a stone trough, a kitchen garden, the washing on its line, hives, a fig with a bench round it - and on the
## terrace before the door a vine on a pergola, jars, pots of herbs; the market's: crates of fruit, sacks, a cart, an almond.
## And in the orchards, under the trees: the dug earth of each one, crates of what it bears, a ladder, a net spread for the
## olives. All in farm.gdshader's kinds (FL.Faces), each thing set on the ground under it. Plain data, on workers.
## No class name: load("res://scripts/world/looks/farm_yard.gd").
##   yard(stand, C, seed, door_z, market)   # {arrays, trees [Transform3D], tree (its kind), solids [AABB, building-local]}
##   under_tree(f, x, kind, rng, soil)       # into a field's near mesh

const FL := preload("res://scripts/world/looks/farmland_look.gd")
const FP := preload("res://scripts/world/looks/farm_plants.gd")
const X0 := -21.0              # m: the yard behind the house (building-local: the terrace's back at -7.5)
const X1 := -7.4
const ZH := 9.0
const EARTH := Color(0.62, 0.49, 0.34)
const CLAY := Color(0.72, 0.4, 0.24)
const TIMBER := Color(0.5, 0.37, 0.23)
const IRON := Color(0.16, 0.16, 0.17)
const FRUIT := {"olive": Color(0.13, 0.12, 0.1), "fig": Color(0.24, 0.1, 0.22), "pomegranate": Color(0.72, 0.1, 0.07), "almond": Color(0.62, 0.45, 0.26)}


static func _box(f, x: Transform3D, c: Vector3, s: Vector3, col: Color, kind: int) -> void:
	f.box(x, c - s * 0.5, c + s * 0.5, col, kind)


static func _rod(f, x: Transform3D, pts: Array, rs: Array, seg: int, col: Color, kind: int) -> void:
	FP._stem(f, pts.map(func(p): return x * p), rs, seg, col, kind)


## A disc facing along its axis (a log's end, a wheel's face): centre `c`, across `a` / `b`.
static func _disc(f, c: Vector3, a: Vector3, b: Vector3, n: Vector3, seg: int, col: Color, kind: int) -> void:
	for i in seg:
		var t0 := TAU * i / seg
		var t1 := TAU * (i + 1) / seg
		f.tris([c, c + a * cos(t0) + b * sin(t0), c + a * cos(t1) + b * sin(t1)], [Vector2.ZERO, Vector2(cos(t0), sin(t0)) * a.length(), Vector2(cos(t1), sin(t1)) * a.length()], col, kind, [n, n, n])


# --- Things ---------------------------------------------------------------------------------------------------------

## A slatted crate heaped with `col` fruit (its foot at x).
static func crate(f, x: Transform3D, rng: RandomNumberGenerator, col: Color, full := true) -> void:
	var w := Vector3(0.62, 0.3, 0.42)
	for sz: float in [-1.0, 1.0]:
		for k in 3:
			_box(f, x, Vector3(0, 0.06 + k * 0.1, sz * w.z * 0.5), Vector3(w.x, 0.075, 0.018), TIMBER * rng.randf_range(0.85, 1.2), FL.WOOD)
			_box(f, x, Vector3(sz * w.x * 0.5, 0.06 + k * 0.1, 0), Vector3(0.018, 0.075, w.z), TIMBER * rng.randf_range(0.85, 1.2), FL.WOOD)
		for sx: float in [-1.0, 1.0]:
			_box(f, x, Vector3(sx * (w.x * 0.5 - 0.025), 0.17, sz * (w.z * 0.5 - 0.025)), Vector3(0.035, 0.34, 0.035), TIMBER * 0.8, FL.WOOD)
	_box(f, x, Vector3(0, 0.03, 0), Vector3(w.x, 0.02, w.z), TIMBER * 0.7, FL.WOOD)
	if not full:
		return
	_box(f, x, Vector3(0, 0.2, 0), Vector3(w.x - 0.06, 0.1, w.z - 0.06), col * 0.45, FL.LEAF)
	for i in 5:
		for j in 3:
			var h := 0.29 + 0.05 * cos((i - 2) * 0.6) * cos((j - 1) * 0.9)
			FP._ball(f, x * Vector3((i - 2) * 0.115 + rng.randf_range(-0.015, 0.015), h, (j - 1) * 0.125 + rng.randf_range(-0.015, 0.015)), Vector3.ONE * rng.randf_range(0.056, 0.066), 5, 3, col * rng.randf_range(0.8, 1.25), FL.GRAPEK)


## A storage jar: foot, belly, shoulder, neck and lip, two handles.
static func jar(f, x: Transform3D, h: float, col: Color) -> void:
	_rod(f, x, [Vector3.ZERO, Vector3(0, h * 0.06, 0), Vector3(0, h * 0.35, 0), Vector3(0, h * 0.62, 0), Vector3(0, h * 0.8, 0), Vector3(0, h * 0.88, 0), Vector3(0, h * 0.97, 0), Vector3(0, h, 0)],
		[h * 0.15, h * 0.16, h * 0.31, h * 0.35, h * 0.24, h * 0.14, h * 0.15, h * 0.19], 14, col, FL.CLOTH)
	_rod(f, x, [Vector3(0, h * 0.6, 0), Vector3(0, h * 0.64, 0)], [h * 0.357, h * 0.352], 14, col * 0.5, FL.CLOTH)
	_disc(f, x * Vector3(0, h * 0.97, 0), x.basis.x * h * 0.16, x.basis.z * h * 0.16, x.basis.y, 10, Color(0.05, 0.035, 0.03), FL.LEAF)
	for s: float in [-1.0, 1.0]:
		_rod(f, x, [Vector3(s * h * 0.14, h * 0.9, 0), Vector3(s * h * 0.27, h * 0.9, 0), Vector3(s * h * 0.3, h * 0.76, 0)], [h * 0.025, h * 0.03, h * 0.025], 5, col * 0.9, FL.CLOTH)


static func pot(f, x: Transform3D, rng: RandomNumberGenerator) -> void:
	_rod(f, x, [Vector3.ZERO, Vector3(0, 0.3, 0), Vector3(0, 0.31, 0), Vector3(0, 0.36, 0)], [0.15, 0.21, 0.24, 0.24], 12, CLAY * rng.randf_range(0.85, 1.1), FL.CLOTH)
	_disc(f, x * Vector3(0, 0.34, 0), x.basis.x * 0.22, x.basis.z * 0.22, x.basis.y, 10, Color(0.24, 0.17, 0.11), FL.LEAF)
	var col := Color(0.24, 0.4, 0.18).lerp(Color(0.44, 0.5, 0.36), rng.randf())
	for k in 34:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.3, 1.6), rng.randf_range(-1, 1)).normalized()
		var s := rng.randf_range(0.1, 0.17)
		FP._leaf(f, x * (Vector3(0, 0.34, 0) + d * rng.randf_range(0.03, 0.26)), (x.basis * d).normalized(), (x.basis * (Vector3.UP + d.cross(Vector3.RIGHT))).normalized(), s, s * 0.45, 0.2, col * rng.randf_range(0.75, 1.25), false, (x.basis * (d + Vector3.UP * 0.5)).normalized())


static func sack(f, x: Transform3D, rng: RandomNumberGenerator) -> void:
	var c := Color(0.68, 0.56, 0.38) * rng.randf_range(0.88, 1.1)
	_rod(f, x, [Vector3.ZERO, Vector3(0, 0.05, 0), Vector3(0.01, 0.3, 0), Vector3(0, 0.55, 0.01), Vector3(0, 0.66, 0), Vector3(0, 0.7, 0), Vector3(0, 0.8, 0), Vector3(0, 0.785, 0)], [0.05, 0.24, 0.27, 0.22, 0.09, 0.06, 0.12, 0.01], 10, c, FL.CLOTH)
	_rod(f, x, [Vector3(0, 0.67, 0), Vector3(0, 0.71, 0)], [0.08, 0.08], 8, c * 0.45, FL.STRAWK)


## A haystack: layer on layer round its pole, its skirt cut back, wisps out of it.
static func haystack(f, x: Transform3D, rng: RandomNumberGenerator, r := 1.8) -> void:
	var prof := [[0.0, 0.86], [0.12, 0.96], [0.3, 1.0], [0.45, 0.97], [0.62, 0.82], [0.78, 0.58], [0.92, 0.28], [1.0, 0.07]]
	var h := r * 1.55
	var seg := 18
	var at := func(i: int, j: int) -> Vector3:
		var a := TAU * (i % seg) / seg
		var k: float = prof[j][1] * (1.0 + 0.05 * sin(a * 3.0 + j) + 0.03 * sin(a * 7.0 + j * 2.0))
		return Vector3(cos(a) * r * k, h * float(prof[j][0]) - 0.1, sin(a) * r * k)
	for j in prof.size() - 1:
		for i in seg:
			var P: Array = [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)]
			var N: Array = P.map(func(p): return (x.basis * Vector3(p.x, 0.35 + p.y * 0.25, p.z)).normalized())
			var u0 := float(i) / seg * 9.0
			var u1 := float(i + 1) / seg * 9.0
			var c: Color = FP.STRAWC * (0.62 + 0.3 * float(prof[j][0])) * [1.0, 0.94, 1.03, 0.96][j % 4]
			f.tris([x * P[0], x * P[1], x * P[2]], [Vector2(u0, P[0].y), Vector2(u1, P[1].y), Vector2(u1, P[2].y)], c, FL.STRAWK, [N[0], N[1], N[2]])
			f.tris([x * P[0], x * P[2], x * P[3]], [Vector2(u0, P[0].y), Vector2(u1, P[2].y), Vector2(u0, P[3].y)], c, FL.STRAWK, [N[0], N[2], N[3]])
	for k in 420:   # (wisps)
		var i := rng.randi() % seg
		var j := rng.randi() % (prof.size() - 1)
		var p: Vector3 = (at.call(i, j) as Vector3).lerp(at.call(i + 1, j + 1), rng.randf())
		var o := Vector3(p.x, 0.0, p.z).normalized()
		var d := (o * 0.5 + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-1.2, 0.2), rng.randf_range(-0.6, 0.6))).normalized()
		FP._strip(f, [x * p, x * (p + d * rng.randf_range(0.16, 0.42))], [0.016, 0.005], (x.basis * o.cross(Vector3.UP)).normalized(), (x.basis * (o + Vector3.UP * 0.4)).normalized(), FP.STRAWC * 0.75, FP.STRAWC * rng.randf_range(0.95, 1.2), FL.STRAWK)
	_rod(f, x, [Vector3(0, h - 0.4, 0), Vector3(0.03, h + 0.55, 0)], [0.05, 0.035], 6, TIMBER, FL.WOOD)


## A two-wheeled cart, its shafts down (x along it), loaded with `load` ("hay" / "crates").
static func cart(f, x: Transform3D, rng: RandomNumberGenerator, load_ := "hay", fruit := Color(0.7, 0.1, 0.07)) -> void:
	var t := x * Transform3D(Basis(Vector3.BACK, 0.1), Vector3(0, 0.62, 0))   # (tipped forward onto its shafts)
	_box(f, t, Vector3(0, 0.08, 0), Vector3(2.1, 0.07, 1.15), TIMBER, FL.WOOD)
	for s: float in [-1.0, 1.0]:
		for k in 2:
			_box(f, t, Vector3(0, 0.24 + k * 0.17, s * 0.58), Vector3(2.1, 0.12, 0.035), TIMBER * rng.randf_range(0.85, 1.15), FL.WOOD)
			_box(f, t, Vector3(-1.04, 0.24 + k * 0.17, 0), Vector3(0.035, 0.12, 1.15), TIMBER * rng.randf_range(0.85, 1.15), FL.WOOD)
		for k in 3:
			_box(f, t, Vector3(-0.95 + k * 0.95, 0.27, s * 0.62), Vector3(0.06, 0.5, 0.05), TIMBER * 0.8, FL.WOOD)
		_rod(f, t, [Vector3(0.4, 0.02, s * 0.42), Vector3(1.6, 0.0, s * 0.42), Vector3(2.9, -0.24, s * 0.36)], [0.045, 0.045, 0.032], 6, TIMBER * 0.9, FL.WOOD)
		# (the wheel: a rim with its iron tyre, eight spokes, the hub)
		var c := x * Transform3D(Basis.IDENTITY, Vector3(-0.1, 0.62, s * 0.74))
		var seg := 20
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var d0 := Vector3(cos(a0), sin(a0), 0)
			var d1 := Vector3(cos(a1), sin(a1), 0)
			for q: Array in [[0.62, 0.6, IRON, FL.METAL], [0.52, 0.6, TIMBER, FL.WOOD]]:
				var w := 0.035 if q[3] == FL.METAL else 0.03
				var ro: float = q[0]
				var n := 1.0 if q[3] == FL.METAL else -1.0
				f.quad(c * (d0 * ro - Vector3(0, 0, w)), c * (d1 * ro - Vector3(0, 0, w)), c * (d1 * ro + Vector3(0, 0, w)), c * (d0 * ro + Vector3(0, 0, w)), Vector2(a0, 0), Vector2(a1, 0), Vector2(a1, 0.07), Vector2(a0, 0.07), q[2], q[3], c.basis * (d0 + d1) * n, c.basis * (d1 - d0))
			for e: float in [-1.0, 1.0]:
				f.quad(c * (d0 * 0.52 + Vector3(0, 0, e * 0.032)), c * (d1 * 0.52 + Vector3(0, 0, e * 0.032)), c * (d1 * 0.62 + Vector3(0, 0, e * 0.032)), c * (d0 * 0.62 + Vector3(0, 0, e * 0.032)), Vector2(a0, 0), Vector2(a1, 0), Vector2(a1, 0.1), Vector2(a0, 0.1), TIMBER, FL.WOOD, c.basis * Vector3(0, 0, e), c.basis * (d1 - d0))
		for i in 8:
			var a := TAU * (i + 0.5) / 8.0
			_rod(f, c, [Vector3(cos(a), sin(a), 0) * 0.07, Vector3(cos(a), sin(a), 0) * 0.54], [0.024, 0.02], 4, TIMBER * 1.05, FL.WOOD)
		_rod(f, c, [Vector3(0, 0, -0.1), Vector3(0, 0, 0.1)], [0.09, 0.075], 10, TIMBER * 0.7, FL.WOOD)
		_disc(f, c * Vector3(0, 0, s * 0.1), c.basis.x * 0.08, c.basis.y * 0.08, c.basis.z * s, 10, IRON, FL.METAL)
	_rod(f, x, [Vector3(-0.1, 0.62, -0.78), Vector3(-0.1, 0.62, 0.78)], [0.035, 0.035], 6, IRON, FL.METAL)
	if load_ == "hay":
		haystack(f, t * Transform3D(Basis.IDENTITY.scaled(Vector3(1.25, 0.62, 0.72)), Vector3(-0.05, 0.16, 0)), rng, 0.75)
	else:
		for i in 3:
			for j in 2:
				crate(f, t * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.68 + i * 0.5, 0.12, -0.32 + j * 0.64)), rng, fruit)


## Cut logs stacked between two stakes (x across the pile's depth, z along it).
static func woodpile(f, x: Transform3D, rng: RandomNumberGenerator, n := 9, rows := 5) -> void:
	for j in rows:
		for i in n - j % 2:
			var r := rng.randf_range(0.085, 0.112)
			var c := Vector3(rng.randf_range(-0.04, 0.04), 0.1 + j * 0.175, (i - (n - 1) * 0.5 + 0.5 * (j % 2)) * 0.215)
			var L := 0.42
			var bark := Color(0.36, 0.28, 0.2) * rng.randf_range(0.8, 1.2)
			_rod(f, x, [c - Vector3(L, 0, 0), c + Vector3(L, 0, 0)], [r, r], 7, bark, FL.WOOD)
			for s: float in [-1.0, 1.0]:
				_disc(f, x * (c + Vector3(L * s, 0, 0)), x.basis.y * r, x.basis.z * r, x.basis.x * s, 7, Color(0.78, 0.6, 0.38) * rng.randf_range(0.85, 1.1), FL.WOOD)
	for s: float in [-1.0, 1.0]:
		_rod(f, x, [Vector3(0, -0.2, s * (n * 0.1075 + 0.09)), Vector3(0, rows * 0.19 + 0.2, s * (n * 0.1075 + 0.12))], [0.04, 0.035], 6, TIMBER, FL.WOOD)


static func trough(f, x: Transform3D) -> void:
	_box(f, x, Vector3(0, 0.1, 0), Vector3(1.9, 0.5, 0.7), FL.DRY_STONE, FL.STONE)
	for s: float in [-1.0, 1.0]:
		_box(f, x, Vector3(0, 0.44, s * 0.3), Vector3(1.9, 0.2, 0.1), FL.DRY_STONE * 1.06, FL.STONE)
		_box(f, x, Vector3(s * 0.9, 0.44, 0), Vector3(0.1, 0.2, 0.5), FL.DRY_STONE * 1.06, FL.STONE)
	_box(f, x, Vector3(0, 0.42, 0), Vector3(1.7, 0.1, 0.5), Color(0.1, 0.17, 0.18), FL.GRAPEK)


## A ladder of two poles leant along z, `h` m up.
static func ladder(f, x: Transform3D, h := 2.7) -> void:
	for s: float in [-1.0, 1.0]:
		_rod(f, x, [Vector3(s * 0.24, 0, 0), Vector3(s * 0.15, h, h * 0.3)], [0.03, 0.025], 5, TIMBER * 1.15, FL.WOOD)
	for k in 8:
		var t := (k + 0.7) / 8.4
		var w := lerpf(0.24, 0.15, t)
		_rod(f, x, [Vector3(-w, h * t, h * 0.3 * t), Vector3(w, h * t, h * 0.3 * t)], [0.017, 0.017], 4, TIMBER, FL.WOOD)


## Washing on a line between two poles, `l` m along z.
static func washing(f, x: Transform3D, rng: RandomNumberGenerator, l: float) -> void:
	for s: float in [-1.0, 1.0]:
		_rod(f, x, [Vector3(0, -0.2, s * l * 0.5), Vector3(0, 2.0, s * l * 0.5)], [0.04, 0.032], 6, TIMBER, FL.WOOD)
	var sag := func(z: float) -> float: return 1.92 - 0.14 * (1.0 - pow(z / (l * 0.5), 2.0))
	var pts: Array = []
	for k in 9:
		var z := lerpf(-l * 0.5, l * 0.5, k / 8.0)
		pts.append(Vector3(0, sag.call(z), z))
	_rod(f, x, pts, pts.map(func(_p): return 0.006), 4, Color(0.6, 0.52, 0.38), FL.STRAWK)
	var z := -l * 0.5 + 0.3
	var cols := [Color(0.86, 0.82, 0.72), Color(0.62, 0.2, 0.13), Color(0.8, 0.72, 0.56), Color(0.2, 0.33, 0.5)]
	var k := rng.randi() % 4
	while z < l * 0.5 - 0.7:
		var w := rng.randf_range(0.5, 0.85)
		var h := rng.randf_range(0.7, 1.15)
		var c: Color = cols[k % 4]
		for i in 5:
			for j in 3:
				var q := func(a: int, b: int) -> Vector3:
					var zz := z + w * a / 5.0
					return Vector3(0.035 * sin(a * 2.1 + k) * (0.3 + b * 0.5) + 0.02 * b, float(sag.call(zz)) - h * b / 3.0, zz)
				var P := [q.call(i, j), q.call(i + 1, j), q.call(i + 1, j + 1), q.call(i, j + 1)]
				f.quad(x * P[0], x * P[1], x * P[2], x * P[3], Vector2(i, j) * 0.2, Vector2(i + 1, j) * 0.2, Vector2(i + 1, j + 1) * 0.2, Vector2(i, j + 1) * 0.2, c, FL.CLOTH, x.basis.x, x.basis.z)
		z += w + 0.18
		k += 1


# --- Under the orchards' trees ----------------------------------------------------------------------------------------

## Tree x's own ground (x: its foot, y up, unscaled): dug earth banked round it; by some a crate or two of what it bears, a
## ladder in it, a net spread for the olives.
static func under_tree(f, x: Transform3D, kind: String, rng: RandomNumberGenerator, soil: Color) -> void:
	var seg := 14
	var r := rng.randf_range(0.95, 1.2)
	var ring := func(k: float, y: float, i: int) -> Vector3:
		var a := TAU * i / seg
		return x * Vector3(cos(a) * r * k * (1.0 + 0.08 * sin(a * 3.0 + r * 9.0)), y, sin(a) * r * k * (1.0 + 0.08 * sin(a * 3.0 + r * 9.0)))
	var prof := [[0.0, 0.12], [0.62, 0.11], [0.88, 0.16], [1.25, -0.02]]   # (a basin inside its bank)
	for j in 3:
		for i in seg:
			var a: Vector3 = ring.call(prof[j][0], prof[j][1], i)
			var b: Vector3 = ring.call(prof[j][0], prof[j][1], i + 1)
			var c: Vector3 = ring.call(prof[j + 1][0], prof[j + 1][1], i + 1)
			var d: Vector3 = ring.call(prof[j + 1][0], prof[j + 1][1], i)
			var L := x.affine_inverse()
			var uv := func(p: Vector3) -> Vector2: return Vector2((L * p).x, (L * p).z)
			var o := ((a + b + c + d) * 0.25 - x.origin)
			var out: Vector3 = (x.basis.y + (o - x.basis.y * o.dot(x.basis.y)).normalized() * [0.0, -0.25, 0.3][j]).normalized()
			if j > 0:
				f.tris([a, b, c], [uv.call(a), uv.call(b), uv.call(c)], soil * [0.62, 0.68, 0.72][j], FL.EARTHK, [out, out, out])
			f.tris([a, c, d], [uv.call(a), uv.call(c), uv.call(d)], soil * [0.62, 0.68, 0.72][j], FL.EARTHK, [out, out, out])
	var fruit: Color = FRUIT.get(kind, FRUIT["olive"])
	var roll := rng.randf()
	if kind != "almond" and roll < 0.2:
		for k in rng.randi_range(1, 2):
			var a := rng.randf() * TAU
			crate(f, x * Transform3D(Basis(Vector3.UP, a), Vector3(cos(a) * 1.7, 0.11, sin(a) * 1.7)), rng, fruit, k == 0)
	elif roll < 0.27:
		var a := rng.randf() * TAU
		ladder(f, x * Transform3D(Basis(Vector3.UP, a), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, 0.05, -1.15)), 2.5)
	elif kind == "olive" and roll < 0.4:   # (the net: draped over the ground, its rim gathered)
		var n := 14
		for i in n:
			for j in 3:
				var q := func(a: int, b: int) -> Vector3:
					var t := TAU * a / n
					var k: float = [0.95, 1.6, 2.15, 2.3][b]
					return x * Vector3(cos(t) * k, [0.29, 0.17, 0.19, 0.25][b] + 0.025 * sin(t * 5.0 + b), sin(t) * k)
				f.quad(q.call(i, j), q.call(i + 1, j), q.call(i + 1, j + 1), q.call(i, j + 1), Vector2(i * 0.5, j * 0.5), Vector2(i * 0.5 + 0.5, j * 0.5), Vector2(i * 0.5 + 0.5, j * 0.5 + 0.5), Vector2(i * 0.5, j * 0.5 + 0.5), Color(0.2, 0.3, 0.19), FL.CLOTH, x.basis.y, x.basis.x)
		for k in 26:
			var t := rng.randf() * TAU
			var d := rng.randf_range(1.2, 2.1)
			FP._ball(f, x * Vector3(cos(t) * d, 0.2, sin(t) * d), Vector3.ONE * 0.025, 4, 3, fruit * 1.3, FL.GRAPEK)


# --- The yard ---------------------------------------------------------------------------------------------------------

## `stand` (lx, lz) -> the frame on the ground there (the building's axes; the farm's space), `B` the building's own frame,
## `C` the planet's middle, `door_z` its door's z.
static func yard(stand: Callable, B: Transform3D, C: Vector3, seed: int, door_z: float, market := false) -> Dictionary:
	var f := FL.Faces.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 13 + 5
	var solids: Array = []
	var trees: Array = []
	var inv := B.affine_inverse()
	var turned := func(lx: float, lz: float, a: float) -> Transform3D:
		return (stand.call(lx, lz) as Transform3D) * Transform3D(Basis(Vector3.UP, a), Vector3.ZERO)
	var solid := func(lx: float, lz: float, hx: float, h: float, hz: float) -> void:   # (walked round, seen over)
		var y: float = (inv * (stand.call(lx, lz) as Transform3D).origin).y
		solids.append(AABB(Vector3(lx - hx, y - 0.6, lz - hz), Vector3(hx * 2.0, h + 0.6, hz * 2.0)))
	# Its ground: trodden earth, over the world's own.
	var nx := 10
	var nz := 13
	for i in nx:
		for j in nz:
			var P: Array = []
			var U: Array = []
			for q: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
				var lx := lerpf(X0, X1, float(q.x) / nx)
				var lz := lerpf(-ZH, ZH, float(q.y) / nz)
				var s: Transform3D = stand.call(lx, lz)
				P.append(s.origin + s.basis.y * (0.08 if q.x > 0 and q.y > 0 and q.y < nz else -0.12))   # (its rim dug in)
				U.append(Vector2(lx, lz))
			f.quad(P[0], P[1], P[2], P[3], U[0], U[1], U[2], U[3], EARTH, FL.EARTHK, B.basis.y, P[1] - P[0])
	# Its wall: round three sides, a way out by either end of the house.
	var line := func(pts: Array) -> void:
		for k in pts.size() - 1:
			var a: Transform3D = stand.call(pts[k].x, pts[k].y)
			var b: Transform3D = stand.call(pts[k + 1].x, pts[k + 1].y)
			FL._wall(f, a.origin, b.origin, a.basis.y, b.basis.y, k == 0, k == pts.size() - 2)
	var w: Array = []
	for k in 4:
		w.append(Vector2(lerpf(-11.5, X0, k / 3.0), -ZH))
	line.call(w)
	w = []
	for k in 7:
		w.append(Vector2(X0, lerpf(-ZH, ZH, k / 6.0)))
	line.call(w)
	w = []
	for k in 4:
		w.append(Vector2(lerpf(X0, -11.5, k / 3.0), ZH))
	line.call(w)
	for s: float in [-1.0, 1.0]:
		FP.pier(f, stand.call(-11.2, ZH * s), rng)
	if market:
		cart(f, turned.call(-14.0, -5.2, 0.35), rng, "crates", FRUIT["pomegranate"])
		solid.call(-14.0, -5.2, 1.2, 1.2, 0.9)
		for k in 9:   # (crates of the farms' fruit, stacked)
			var lx := -9.2 - 0.75 * (k % 3)
			var lz := 3.2 + 0.6 * (k / 3)
			for h in 1 + (k * 7 + seed) % 3:
				crate(f, (stand.call(lx, lz) as Transform3D) * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.07, 0.07)), Vector3(0, 0.07 + 0.34 * h, 0)), rng, [FRUIT["pomegranate"], Color(0.62, 0.66, 0.2), FRUIT["fig"], Color(0.85, 0.5, 0.12)][(k + seed) % 4])
		solid.call(-9.95, 3.8, 1.1, 0.9, 0.9)
		for k in 6:
			sack(f, (stand.call(-9.0 - 0.6 * (k % 3), -3.0 - 0.58 * (k / 3)) as Transform3D) * Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(0, 0.06, 0)), rng)
		solid.call(-9.6, -3.3, 0.9, 0.8, 0.6)
	else:
		haystack(f, stand.call(-17.6, 5.4), rng)
		solid.call(-17.6, 5.4, 1.5, 2.4, 1.5)
		cart(f, turned.call(-12.6, -5.8, rng.randf_range(-0.3, 0.3)), rng, "hay")
		solid.call(-12.6, -5.8, 1.1, 1.3, 0.85)
		woodpile(f, turned.call(-8.35, -1.5, 0.0), rng)
		solid.call(-8.35, -1.5, 0.45, 1.0, 1.1)
		washing(f, turned.call(-9.6, 6.0, 0.25), rng, 4.4)
		# The kitchen garden: three dug beds by the far wall.
		for b in 3:
			for k in 6:
				var g: Transform3D = stand.call(-19.6 + b * 1.35, -7.4 + k * 0.72)
				_box(f, g, Vector3(0, 0.07, 0), Vector3(0.95, 0.14, 0.74), Color(0.34, 0.24, 0.16), FL.EARTHK)
				var up := Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(0, 0.13, 0))
				match b:
					0: FP._put(f, g * up, "cabbage", rng)
					1:
						for s: float in [-0.25, 0.25]:
							FP._put(f, g * Transform3D(Basis.IDENTITY, Vector3(s, 0.13, 0)), "leek~", rng)
					_:
						if k % 2 == 0:
							FP._put(f, g * up, "bean~" if k else "pumpkin", rng)
	trough(f, turned.call(-14.2, 7.6, 0.0))
	solid.call(-14.2, 7.6, 0.95, 0.55, 0.35)
	if not market:
		FP.hives(f, turned.call(-19.8, 0.4, 0.0), rng)
		solid.call(-19.8, 0.4, 0.4, 1.0, 1.7)
	# A tree to sit under, a bench of stone round it.
	var tx: Transform3D = stand.call(-13.2, 1.0)
	trees.append(tx * Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 1.25), Vector3(0, -0.1, 0)))
	for k in 10:
		var a := TAU * k / 10.0
		_box(f, tx * Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a), 0, sin(a)) * 1.15), Vector3(0, 0.12, 0), Vector3(0.42, 0.62, 0.66), FL.DRY_STONE * rng.randf_range(0.9, 1.1), FL.STONE)
	solid.call(-13.2, 1.0, 1.2, 0.45, 1.2)
	# On the terrace, before the door: the side away from it.
	var side := -1.0 if door_z > 0.4 else 1.0
	var on := func(lx: float, lz: float, a := 0.0) -> Transform3D: return B * Transform3D(Basis(Vector3.UP, a), Vector3(lx, 0.02, lz))
	jar(f, on.call(6.75, side * 5.0), 1.05, CLAY)
	jar(f, on.call(7.5, side * 5.05), 0.8, CLAY * 0.85)
	jar(f, on.call(6.6, side * 4.2), 0.68, CLAY * 1.1)
	solids.append(AABB(Vector3(6.3, 0.0, side * 4.75 - 0.75), Vector3(1.5, 0.9, 1.3)))
	for k in 3:
		pot(f, on.call(9.6, side * (5.1 - k * 0.85)), rng)
	if market:
		for k in 4:
			crate(f, on.call(8.3, side * (2.5 + 0.55 * k), PI * 0.5), rng, [Color(0.85, 0.5, 0.12), FRUIT["pomegranate"], Color(0.6, 0.66, 0.22), FRUIT["fig"]][k])
		solids.append(AABB(Vector3(8.0, 0.0, side * 3.3 - 1.1), Vector3(0.6, 0.35, 2.2)))
	else:   # (the pergola: its vine over a bench)
		var za := side * 2.1
		var zb := side * 5.2
		for px: float in [6.75, 9.7]:
			for pz: float in [za, zb]:
				_rod(f, on.call(px, pz), [Vector3.ZERO, Vector3(0, 2.6, 0)], [0.075, 0.065], 7, TIMBER, FL.WOOD)
				solids.append(AABB(Vector3(px - 0.09, 0, pz - 0.09), Vector3(0.18, 2.6, 0.18)))
			_box(f, B, Vector3(px, 2.66, (za + zb) * 0.5), Vector3(0.12, 0.13, 3.7), TIMBER * 0.9, FL.WOOD)
		for k in 6:
			_box(f, B, Vector3(8.22, 2.76, lerpf(za, zb, k / 5.0)), Vector3(3.6, 0.08, 0.08), TIMBER * rng.randf_range(0.9, 1.15), FL.WOOD)
		_rod(f, B, [Vector3(9.85, 0, zb), Vector3(9.8, 1.2, zb - side * 0.1), Vector3(9.72, 2.7, zb), Vector3(8.2, 2.88, side * 3.6), Vector3(6.9, 2.86, side * 2.6)], [0.05, 0.04, 0.035, 0.03, 0.015], 6, Color(0.3, 0.22, 0.15), FL.WOOD)
		for k in 260:
			var p := Vector3(rng.randf_range(6.5, 9.95), 2.86 + rng.randf_range(-0.1, 0.16), side * rng.randf_range(1.95, 5.35))
			if FL.noise2(Vector2(p.x, p.z) * 1.3 + Vector2(seed % 50, 0)) < 0.3:
				continue
			if rng.randf() < 0.15:   # (trailing over its edge)
				p = Vector3(9.95, rng.randf_range(2.2, 2.85), p.z)
			var o := Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(0.5, 1.2), rng.randf_range(-0.7, 0.7)).normalized()
			var d := o.cross(Vector3(rng.randf_range(-1, 1), 0.1, rng.randf_range(-1, 1))).normalized()
			var s := rng.randf_range(0.16, 0.25)
			FP._leaf(f, B * p, (B.basis * d).normalized(), (B.basis * o).normalized(), s, s, 0.22, FL.VINE.lerp(Color(0.42, 0.52, 0.14), rng.randf() * 0.7), true, (B.basis * (o + Vector3.UP * 0.5)).normalized())
		for k in 9:
			var c := Vector3(rng.randf_range(6.9, 9.6), 2.58, side * rng.randf_range(2.2, 5.1))
			for j in 4:
				for i in [4, 5, 3, 1][j]:
					var a: float = TAU * i / 4.0 + j
					FP._ball(f, B * (c + Vector3(cos(a) * [0.03, 0.036, 0.024, 0.0][j], -j * 0.034, sin(a) * [0.03, 0.036, 0.024, 0.0][j])), Vector3.ONE * 0.021, 5, 3, FP.GRAPE, FL.GRAPEK)
		_box(f, B, Vector3(8.2, 0.44, side * 5.0), Vector3(1.9, 0.07, 0.4), TIMBER, FL.WOOD)
		for px: float in [7.5, 8.9]:
			_box(f, B, Vector3(px, 0.2, side * 5.0), Vector3(0.1, 0.42, 0.34), TIMBER * 0.85, FL.WOOD)
	return {"arrays": f.arrays(), "trees": trees, "tree": "almond" if market else "fig", "solids": solids}
