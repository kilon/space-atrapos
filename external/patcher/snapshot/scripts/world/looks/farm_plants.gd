extends RefCounted
## What grows and stands on a city's fields, piece by piece (farmland_look.gd sets them out): the grain's tufts, the
## vegetables of the market gardens, the trellised vines, the stooks on the stubble, the wild flowers, the hives, the
## scarecrow, the field's pump mast and its gate piers - and the olive groves' trees, the wild olive's own meshes
## (CosmosFlora) with its levels of detail. All in farm.gdshader's kinds (FL.Faces); each plant near (every leaf) and mid
## (the same shape from a handful of triangles). Plain data, made on workers.
## No class name: load("res://scripts/world/looks/farm_plants.gd").

const FL := preload("res://scripts/world/looks/farmland_look.gd")
const POPPY := Color(0.78, 0.08, 0.04)
const CORNFLOWER := Color(0.2, 0.28, 0.75)
const CABBAGE := Color(0.2, 0.37, 0.24)
const LEEK := Color(0.2, 0.33, 0.23)
const BEAN := Color(0.2, 0.42, 0.11)
const PUMPKIN := Color(0.85, 0.36, 0.05)
const GRAPE := Color(0.2, 0.06, 0.24)
const STRAWC := Color(0.8, 0.63, 0.31)

static var _made := {}
static var _mx := Mutex.new()


## The arrays of plant `key` ("wheat|0.75", "cabbage", ... with "~" at its end: the mid one) - made once.
static func plant(key: String) -> Array:
	_mx.lock()
	var got = _made.get(key)
	if got == null:
		got = _make(key)
		_made[key] = got
	_mx.unlock()
	return got


static func _make(key: String) -> Array:
	var mid := key.ends_with("~")
	var k := key.trim_suffix("~")
	var f := FL.Faces.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(k)
	if k.contains("|"):
		_grain(f, rng, k.get_slice("|", 0) == "barley", float(k.get_slice("|", 1)), mid)
	else:
		match k:
			"cabbage": _cabbage(f, rng, mid)
			"leek": _leek(f, rng, mid)
			"bean": _bean(f, rng, mid)
			"pumpkin": _pumpkin(f, rng, mid)
			"vine": _vine(f, rng, mid)
			"stubble": _stubble(f, rng, mid)
			"stook": _stook(f, rng, mid)
			"sward": _sward(f, rng, mid)
			"poppy": _wild(f, rng, POPPY, mid)
			"cornflower": _wild(f, rng, CORNFLOWER, mid)
	return f.arrays()


# --- Pieces -----------------------------------------------------------------------------------------------------------

## A strip through `pts`, `ws` its half widths, across `side`: a stalk or a long leaf, lit as if it faced `n`.
static func _strip(f, pts: Array, ws: Array, side: Vector3, n: Vector3, c0: Color, c1: Color, kind: int) -> void:
	for i in pts.size() - 1:
		var t0 := float(i) / (pts.size() - 1)
		var t1 := float(i + 1) / (pts.size() - 1)
		var p: Vector3 = pts[i]
		var q: Vector3 = pts[i + 1]
		var a := side * float(ws[i])
		var b := side * float(ws[i + 1])
		var ca := c0.lerp(c1, t0)
		var cb := c0.lerp(c1, t1)
		if float(ws[i + 1]) < 0.0005:
			f.tri(p - a, p + a, q, Vector2(0, t0), Vector2(1, t0), Vector2(0.5, t1), ca, ca, cb, kind, n)
		else:
			f.tri(p - a, p + a, q + b, Vector2(0, t0), Vector2(1, t0), Vector2(1, t1), ca, ca, cb, kind, n)
			f.tri(p - a, q + b, q - b, Vector2(0, t0), Vector2(1, t1), Vector2(0, t1), ca, cb, cb, kind, n)


const LOBED := [Vector2(0, 0), Vector2(-0.42, 0.08), Vector2(-0.5, 0.42), Vector2(-0.24, 0.6), Vector2(0, 1), Vector2(0.24, 0.6), Vector2(0.5, 0.42), Vector2(0.42, 0.08)]
const OVAL := [Vector2(0, 0), Vector2(-0.4, 0.3), Vector2(-0.42, 0.65), Vector2(0, 1), Vector2(0.42, 0.65), Vector2(0.4, 0.3)]
const LOBED_FINE := [Vector2(0, 0.08), Vector2(-0.24, -0.04), Vector2(-0.47, 0.12), Vector2(-0.36, 0.3), Vector2(-0.55, 0.5), Vector2(-0.29, 0.57), Vector2(-0.24, 0.8), Vector2(0, 1.02),
	Vector2(0.24, 0.8), Vector2(0.29, 0.57), Vector2(0.55, 0.5), Vector2(0.36, 0.3), Vector2(0.47, 0.12), Vector2(0.24, -0.04)]
const OVAL_FINE := [Vector2(0, 0), Vector2(-0.26, 0.12), Vector2(-0.43, 0.34), Vector2(-0.5, 0.6), Vector2(-0.42, 0.83), Vector2(-0.2, 0.97), Vector2(0, 0.99), Vector2(0.2, 0.97), Vector2(0.42, 0.83),
	Vector2(0.5, 0.6), Vector2(0.43, 0.34), Vector2(0.26, 0.12)]


## (`fine`: its outline in more points; `ruffle`: its edge up and down, x its width.)
## A leaf from its stem `p` along `d`, `l` long, `w` wide, facing `n`, cupped by `cup`: `lobes` its outline (a vine's
## five points, else an oval); veined in the shader (UV: across 0..1, along 0..1).
static func _leaf(f, p: Vector3, d: Vector3, n: Vector3, l: float, w: float, cup: float, col: Color, lobed: bool, ln: Vector3, fine := 0, ruffle := 0.0) -> void:
	var b := d.cross(n).normalized()
	var out: Array = LOBED if lobed else OVAL
	if fine > 0:
		out = LOBED_FINE if lobed else OVAL_FINE
	var P: Array = []
	for o: Vector2 in out:
		P.append(p + b * o.x * w + d * o.y * l + n * (cup * (absf(o.x) * w * 1.2 - o.y * o.y * l * 0.4) + (ruffle * w * (1.0 if P.size() % 2 else -1.0) if P.size() > 0 else 0.0)))
	var m := p + d * l * 0.45 - n * cup * l * 0.05
	var dark := col * 0.72
	for i in out.size():
		var j := (i + 1) % out.size()
		var u0: Vector2 = out[i]
		var u1: Vector2 = out[j]
		f.tri(m, P[i], P[j], Vector2(0.5, 0.45), Vector2(u0.x + 0.5, u0.y), Vector2(u1.x + 0.5, u1.y), dark.lerp(col, 0.4), col, col, FL.VEIN, ln)


## A round thing (a grape, a pumpkin): `nu` round, `nv` up, its radii `r`, `ribs` deep furrows round it.
static func _ball(f, c: Vector3, r: Vector3, nu: int, nv: int, col: Color, kind: int, ribs := 0.0) -> void:
	var at := func(i: int, j: int) -> Vector3:
		var th := PI * float(j) / nv
		var ph := TAU * float(i) / nu
		var rr := 1.0 - (ribs if i % 2 == 0 else 0.0) * sin(th)
		return Vector3(sin(th) * cos(ph) * rr, cos(th) * (1.0 - ribs * 0.6 * pow(absf(cos(th)), 8.0)), sin(th) * sin(ph) * rr)
	for j in nv:
		for i in nu:
			var q := [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)]
			var u := [Vector2(float(i) / nu, float(j) / nv), Vector2(float(i + 1) / nu, float(j) / nv), Vector2(float(i + 1) / nu, float(j + 1) / nv), Vector2(float(i) / nu, float(j + 1) / nv)]
			if j > 0:
				f.tris([c + q[0] * r, c + q[1] * r, c + q[2] * r], [u[0], u[1], u[2]], col, kind, [(q[0] / r).normalized(), (q[1] / r).normalized(), (q[2] / r).normalized()])
			if j < nv - 1:
				f.tris([c + q[0] * r, c + q[2] * r, c + q[3] * r], [u[0], u[2], u[3]], col, kind, [(q[0] / r).normalized(), (q[2] / r).normalized(), (q[3] / r).normalized()])


## A round stem through `pts`, radii `rs`.
static func _stem(f, pts: Array, rs: Array, seg: int, col: Color, kind: int) -> void:
	var up := 0.0
	for k in pts.size() - 1:
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[k + 1]
		var ax := (b - a).normalized()
		var s := ax.cross(Vector3.FORWARD if absf(ax.z) < 0.8 else Vector3.RIGHT).normalized()
		var t := ax.cross(s)
		var L := a.distance_to(b)
		for i in seg:
			var d0 := s * cos(TAU * i / seg) + t * sin(TAU * i / seg)
			var d1 := s * cos(TAU * (i + 1) / seg) + t * sin(TAU * (i + 1) / seg)
			var per := TAU * float(rs[k]) / seg
			f.tris([a + d0 * rs[k], a + d1 * rs[k], b + d1 * rs[k + 1]], [Vector2(i * per, up), Vector2((i + 1) * per, up), Vector2((i + 1) * per, up + L)], col, kind, [d0, d1, d1])
			f.tris([a + d0 * rs[k], b + d1 * rs[k + 1], b + d0 * rs[k + 1]], [Vector2(i * per, up), Vector2((i + 1) * per, up + L), Vector2(i * per, up + L)], col, kind, [d0, d1, d0])
		up += L


# --- The crops --------------------------------------------------------------------------------------------------------

## Grain: stalks nodding under plump ears (barley's bearded), a dry leaf or two on each.
static func _grain(f, rng: RandomNumberGenerator, barley: bool, ripe: float, mid: bool) -> void:
	var ear: Color = FL.GREEN.lerp(FL.BARLEY if barley else FL.WHEAT, ripe)
	var stalk: Color = Color(0.3, 0.44, 0.14).lerp(Color(0.72, 0.56, 0.25), ripe)
	for k in (4 if mid else 7):
		var ang := TAU * k / (4.0 if mid else 7.0) + rng.randf_range(-0.5, 0.5)
		var dir := Vector3(cos(ang), 0, sin(ang))
		var side := Vector3(-dir.z, 0, dir.x)
		var n := (dir * 0.5 + Vector3.UP).normalized()
		var foot := dir * rng.randf_range(0.02, 0.13)
		var h := rng.randf_range(0.68, 0.9)
		var lean := rng.randf_range(0.03, 0.12)
		var top := foot + dir * lean + Vector3(0, h, 0)
		var w := 0.008 if mid else 0.004
		_strip(f, [foot, top] if mid else [foot, foot + dir * lean * 0.35 + Vector3(0, h * 0.55, 0), top], [w, w] if mid else [w, w, w * 0.7], side, n, stalk * 0.5, stalk, FL.STRAWK)
		var tint := ear * rng.randf_range(0.85, 1.12)
		var ed := (dir * rng.randf_range(0.25, 0.9) + Vector3.UP * (0.6 if barley else 0.9)).normalized()
		var el := 0.12
		if mid:
			_strip(f, [top, top + ed * el * 0.5, top + ed * el * 1.15], [0.006, 0.0125, 0.0], side, n, tint * 0.9, tint, FL.EAR)
			_strip(f, [top, top + ed * el * 0.5, top + ed * el * 1.15], [0.006, 0.0125, 0.0], side.cross(ed).normalized(), n, tint * 0.9, tint, FL.EAR)
			continue
		var s2 := side.cross(ed).normalized()
		var ring := [[0.0, 0.004], [0.25, 0.0115], [0.65, 0.0105], [1.0, 0.0]]
		for q in 3:   # (the ear: a four-sided spindle of kernels)
			for i in 4:
				var d0: Vector3 = [side, s2, -side, -s2][i]
				var d1: Vector3 = [side, s2, -side, -s2][(i + 1) % 4]
				var a0: Vector3 = top + ed * el * ring[q][0]
				var a1: Vector3 = top + ed * el * ring[q + 1][0]
				var r0: float = ring[q][1]
				var r1: float = ring[q + 1][1]
				var nn := (d0 + d1 + n).normalized()
				f.tri(a0 + d0 * r0, a0 + d1 * r0, a1 + d1 * r1, Vector2(0, ring[q][0]), Vector2(1, ring[q][0]), Vector2(1, ring[q + 1][0]), tint, tint, tint, FL.EAR, nn)
				if r1 > 0.0:
					f.tri(a0 + d0 * r0, a1 + d1 * r1, a1 + d0 * r1, Vector2(0, ring[q][0]), Vector2(1, ring[q + 1][0]), Vector2(0, ring[q + 1][0]), tint, tint, tint, FL.EAR, nn)
		for i in (6 if barley else 3):   # (its beard)
			var o := (side * cos(TAU * i / 6.0) + s2 * sin(TAU * i / 6.0)) * 0.008
			var b0 := top + ed * el * rng.randf_range(0.4, 0.95) + o
			_strip(f, [b0, b0 + ed * (0.13 if barley else 0.05) + o * 2.5], [0.0012, 0.0], side, n, tint, tint * 1.1, FL.STRAWK)
		if k % 2 == 0:   # (a leaf off the stalk, bent over)
			var la := ang + rng.randf_range(1.0, 2.5)
			var ld := Vector3(cos(la), 0, sin(la))
			var l0 := foot + Vector3(0, h * rng.randf_range(0.35, 0.6), 0)
			_strip(f, [l0, l0 + ld * 0.09 + Vector3(0, 0.09, 0), l0 + ld * 0.2 + Vector3(0, 0.02, 0)], [0.004, 0.0065, 0.0], Vector3(-ld.z, 0, ld.x), Vector3.UP, stalk * 0.8, stalk * 1.05, FL.STRAWK)


## A cabbage: a round heart in wide cupped leaves.
static func _cabbage(f, rng: RandomNumberGenerator, mid: bool) -> void:
	if mid:
		_ball(f, Vector3(0, 0.13, 0), Vector3(0.24, 0.15, 0.24), 6, 3, CABBAGE, FL.LEAF)
		return
	_ball(f, Vector3(0, 0.17, 0), Vector3(0.12, 0.12, 0.12), 8, 5, CABBAGE.lerp(Color(0.62, 0.76, 0.45), 0.6), FL.VEIN)
	for r in 3:
		var n: int = [5, 6, 7][r]
		for k in n:
			var a := TAU * (k + 0.5 * r) / n + rng.randf_range(-0.15, 0.15)
			var o := Vector3(cos(a), 0, sin(a))
			var lift: float = [1.5, 0.8, 0.28][r]
			var d := (o + Vector3.UP * lift).normalized()
			var nn := (Vector3.UP - o * lift * 0.9).normalized()
			_leaf(f, o * [0.07, 0.07, 0.05][r] + Vector3(0, 0.04, 0), d, nn, [0.2, 0.27, 0.33][r] * rng.randf_range(0.9, 1.1), [0.2, 0.26, 0.29][r], 0.35, CABBAGE.lerp(Color(0.5, 0.66, 0.4), 0.55 - r * 0.25) * rng.randf_range(0.88, 1.1), false, (Vector3.UP + o * 0.45).normalized(), 1, 0.05)


## Leeks: a fan of long folded leaves over white shanks, three a tuft.
static func _leek(f, rng: RandomNumberGenerator, mid: bool) -> void:
	for q in (2 if mid else 3):
		var at := Vector3(rng.randf_range(-0.04, 0.04), 0, -0.14 + 0.14 * q)
		if not mid:
			_stem(f, [at, at + Vector3(0, 0.12, 0)], [0.018, 0.016], 5, Color(0.8, 0.84, 0.66), FL.LEAF)
		for k in (5 if mid else 9):
			var a := (0.0 if k % 2 else PI) + rng.randf_range(-0.8, 0.8)
			var d := Vector3(cos(a), 0, sin(a))
			var h := rng.randf_range(0.3, 0.5)
			var o := rng.randf_range(0.08, 0.24)
			_strip(f, [at + Vector3(0, 0.1, 0), at + d * o * 0.4 + Vector3(0, h * 0.8, 0), at + d * o * 1.3 + Vector3(0, h * rng.randf_range(0.6, 1.05), 0)], [0.009, 0.0125, 0.0], Vector3(-d.z, 0, d.x).rotated(Vector3.UP, rng.randf_range(-0.5, 0.5)), (Vector3.UP + d * 0.4).normalized(), Color(0.55, 0.66, 0.4), LEEK * rng.randf_range(0.8, 1.2), FL.STRAWK)


## Beans on a tripod of canes: leaves climbing it, pods and a few white and scarlet flowers.
static func _bean(f, rng: RandomNumberGenerator, mid: bool) -> void:
	var tip := Vector3(0, 1.75, 0)
	for k in 3:
		var a := TAU * k / 3.0 + 0.3
		var foot := Vector3(cos(a), 0, sin(a)) * 0.38
		var top := foot.lerp(tip, 1.12)
		_stem(f, [foot, top], [0.013, 0.01], 3 if mid else 5, Color(0.6, 0.48, 0.27), FL.WOOD)
		for i in (7 if mid else 26):
			var t := rng.randf_range(0.03, 0.97)
			var c := foot.lerp(tip, t)
			var la := rng.randf() * TAU
			var o := Vector3(cos(la), rng.randf_range(-0.5, 0.15), sin(la)).normalized()
			var s := rng.randf_range(0.1, 0.16) * (1.8 if mid else 1.0) * lerpf(1.1, 0.75, t)
			_leaf(f, c + o * 0.02, o, (Vector3.UP + o * 0.5).normalized(), s, s * 0.85, 0.2, BEAN * rng.randf_range(0.75, 1.25), false, (Vector3.UP * 0.7 + o).normalized())
		if not mid:
			for i in 5:   # (pods)
				var c := foot.lerp(tip, rng.randf_range(0.15, 0.7)) + Vector3(cos(a + i), 0, sin(a + i)) * 0.05
				_strip(f, [c, c + Vector3(0.01, -0.08, 0), c + Vector3(0.03, -0.16, 0)], [0.006, 0.009, 0.0], Vector3(cos(a), 0, sin(a)), Vector3(-sin(a), 0.4, cos(a)).normalized(), BEAN * 1.5, BEAN * 1.6, FL.LEAF)
			for i in 3:
				var c := foot.lerp(tip, rng.randf_range(0.3, 0.9)) + Vector3(cos(i * 2.0), 0.1, sin(i * 2.0)) * 0.08
				_ball(f, c, Vector3.ONE * 0.016, 4, 2, Color(0.9, 0.86, 0.8) if i else Color(0.8, 0.16, 0.08), FL.LEAF)


## Pumpkins among their broad leaves on a creeping vine.
static func _pumpkin(f, rng: RandomNumberGenerator, mid: bool) -> void:
	for k in 2:
		var r: float = [0.2, 0.13][k]
		var c := Vector3([0.1, -0.22][k], r * 0.62, [0.05, -0.12][k])
		_ball(f, c, Vector3(r, r * 0.74, r), 6 if mid else 16, 3 if mid else 7, PUMPKIN * [1.0, 0.85][k], FL.LEAF, 0.0 if mid else 0.09)
		if not mid:
			_stem(f, [c + Vector3(0, r * 0.62, 0), c + Vector3(0.02, r * 0.62 + 0.05, 0.01), c + Vector3(0.06, r * 0.62 + 0.07, 0.02)], [0.02, 0.013, 0.016], 5, Color(0.36, 0.4, 0.18), FL.WOOD)
	for k in (6 if mid else 15):
		var a := TAU * k * 0.381 + rng.randf_range(-0.2, 0.2)
		var o := Vector3(cos(a), 0, sin(a))
		var p := o * rng.randf_range(0.2, 0.55)
		var h := rng.randf_range(0.12, 0.27)
		if not mid:
			_strip(f, [p, p + Vector3(0, h, 0)], [0.006, 0.004], Vector3(-o.z, 0, o.x), o, BEAN, BEAN * 1.2, FL.LEAF)
		var s := rng.randf_range(0.2, 0.3) * (1.4 if mid else 1.0)
		_leaf(f, p + Vector3(0, h, 0) - o * s * 0.3, (o + Vector3(0, 0.1, 0)).normalized(), Vector3.UP, s, s * 1.1, 0.25, Color(0.2, 0.38, 0.13) * rng.randf_range(0.8, 1.2), true, (Vector3.UP + o * 0.4).normalized())


## A metre of trellised vine (its row along z): a gnarled stock, canes along the wires, lobed leaves hanging over them,
## bunches of grapes under.
static func _vine(f, rng: RandomNumberGenerator, mid: bool) -> void:
	var bark := Color(0.3, 0.22, 0.15)
	if mid:
		_stem(f, [Vector3.ZERO, Vector3(0.03, 0.75, 0)], [0.04, 0.03], 3, bark, FL.WOOD)
	else:
		_stem(f, [Vector3(0, -0.05, 0), Vector3(0.05, 0.22, 0.03), Vector3(-0.03, 0.5, 0.0), Vector3(0.02, 0.78, 0.04)], [0.055, 0.042, 0.036, 0.04], 6, bark, FL.WOOD)
		for s: float in [-1.0, 1.0]:
			_stem(f, [Vector3(0.02, 0.76, 0.04), Vector3(0.0, 0.84, 0.2 * s), Vector3(0.0, 0.84, 0.55 * s)], [0.028, 0.018, 0.01], 4, bark, FL.WOOD)
	for k in (26 if mid else 74):
		var t := rng.randf()
		var y := 0.72 + 1.0 * pow(t, 0.9)
		var sx := (1.0 if k % 2 else -1.0)
		var th := 0.26 * sin(clampf((y - 0.6) / 1.2, 0.0, 1.0) * PI * 0.85 + 0.3)
		var c := Vector3(sx * rng.randf_range(0.3, 1.0) * th, y, rng.randf_range(-0.56, 0.56))
		var o := Vector3(sx * rng.randf_range(0.6, 1.3), rng.randf_range(0.1, 1.2) * t + 0.15, rng.randf_range(-0.7, 0.7)).normalized()
		var d := (Vector3(sx * 0.4, -1.0, rng.randf_range(-0.8, 0.8)) - o * Vector3(sx * 0.4, -1.0, 0).dot(o)).normalized()
		var s := rng.randf_range(0.12, 0.18) * (1.75 if mid else 1.0)
		var col: Color = FL.VINE.lerp(Color(0.42, 0.52, 0.14), rng.randf() * rng.randf()) * lerpf(0.65, 1.15, t)
		if rng.randf() < 0.05:
			col = Color(0.55, 0.33, 0.09)   # (one turning already)
		_leaf(f, c - d * s * 0.4, d, o, s, s * 1.05, 0.22, col, true, (o + Vector3.UP * 0.7).normalized(), 0 if mid else 1)
	if not mid:
		for k in 6:   # (tendrils and young shoots over the top wire)
			var z := rng.randf_range(-0.5, 0.5)
			var h := rng.randf_range(0.15, 0.35)
			_strip(f, [Vector3(0, 1.6, z), Vector3(rng.randf_range(-0.1, 0.1), 1.6 + h, z + 0.05)], [0.005, 0.0], Vector3.BACK, Vector3.RIGHT, FL.VINE, Color(0.5, 0.6, 0.2), FL.LEAF)
	for k in (2 if mid else 4):
		var c := Vector3((0.17 if k % 2 else -0.17), rng.randf_range(0.66, 0.8), -0.36 + 0.24 * k + rng.randf_range(-0.05, 0.05))
		if mid:
			_ball(f, c, Vector3(0.05, 0.1, 0.05), 5, 3, GRAPE, FL.GRAPEK)
			continue
		for j in 5:   # (rounds of grapes, narrowing down)
			var n: int = [4, 5, 4, 3, 1][j]
			for i in n:
				var a := TAU * i / n + j * 0.7
				var r: float = [0.03, 0.036, 0.03, 0.02, 0.0][j]
				_ball(f, c + Vector3(cos(a) * r, 0.05 - j * 0.03, sin(a) * r), Vector3.ONE * 0.019, 4, 3, GRAPE.lerp(Color(0.36, 0.1, 0.3), rng.randf()), FL.GRAPEK)


static func _stubble(f, rng: RandomNumberGenerator, mid: bool) -> void:
	for k in (5 if mid else 12):
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var p := Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.17, 0.17))
		var h := rng.randf_range(0.1, 0.19)
		var w := 0.007 if mid else 0.0035
		_strip(f, [p, p + d * 0.03 + Vector3(0, h, 0)], [w, w], Vector3(-d.z, 0, d.x), (Vector3.UP + d * 0.4).normalized(), STRAWC * 0.55, STRAWC * rng.randf_range(0.9, 1.15), FL.STRAWK)
	if not mid:
		for k in 4:   # (loose straws lying)
			var a := rng.randf() * TAU
			var d := Vector3(cos(a), 0.05, sin(a))
			var p := Vector3(rng.randf_range(-0.2, 0.2), 0.03, rng.randf_range(-0.2, 0.2))
			_strip(f, [p - d * 0.1, p + d * 0.1], [0.003, 0.003], Vector3(-d.z, 0, d.x), Vector3.UP, STRAWC, STRAWC * 1.1, FL.STRAWK)


## A stook: sheaves tied at the waist and leant together, their ears up.
static func _stook(f, rng: RandomNumberGenerator, mid: bool) -> void:
	var seg := 6 if mid else 12
	for k in 7:
		var a := TAU * k / 6.0
		var o := Vector3(cos(a), 0, sin(a)) if k < 6 else Vector3.ZERO
		var foot := o * 0.42
		var top := o * 0.12 + Vector3(0, 0.98 + (0.08 if k == 6 else rng.randf_range(-0.05, 0.05)), 0)
		var ax := (top - foot)
		var c := STRAWC * rng.randf_range(0.88, 1.08)
		_stem(f, [foot, foot + ax * 0.3, foot + ax * 0.58, foot + ax * 0.64, foot + ax * 0.92], [0.2, 0.15, 0.1, 0.1, 0.19], seg, c, FL.STRAWK)
		_stem(f, [foot + ax * 0.585, foot + ax * 0.635], [0.108, 0.108], seg, Color(0.5, 0.36, 0.16), FL.STRAWK)
		for i in (6 if mid else 26):   # (the ears spraying out of its head)
			var b := TAU * i * 0.381
			var r := sqrt(float(i) / 26.0) * 0.17
			var d := Vector3(cos(b), 0, sin(b))
			var p := foot + ax * 0.9 + d * r
			var e := (ax.normalized() + d * (0.25 + r * 3.5)).normalized()
			_strip(f, [p, p + e * 0.09, p + e * 0.2], [0.008, 0.017 if mid else 0.012, 0.0], Vector3(-d.z, 0, d.x), (Vector3.UP + d).normalized(), c * 0.95, FL.WHEAT * 1.1, FL.EAR)


## Meadow grass: fine blades, some gone to seed.
static func _sward(f, rng: RandomNumberGenerator, mid: bool) -> void:
	for k in (6 if mid else 18):
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		var p := Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
		var h := rng.randf_range(0.1, 0.32)
		var l := h * rng.randf_range(0.2, 0.7)
		var c := Color(0.23, 0.36, 0.1).lerp(Color(0.5, 0.5, 0.22), rng.randf() * rng.randf())
		var w := 0.009 if mid else 0.005
		_strip(f, [p, p + d * l * 0.35 + Vector3(0, h * 0.65, 0), p + d * l + Vector3(0, h, 0)], [w, w * 0.8, 0.0], Vector3(-d.z, 0, d.x), (Vector3.UP + d * 0.35).normalized(), c * 0.6, c * 1.15, FL.LEAF)


## A wild flower: slender stems out of a little grass, cupped petals round a dark eye.
static func _wild(f, rng: RandomNumberGenerator, col: Color, mid: bool) -> void:
	for k in 4:
		var a := TAU * k / 4.0 + rng.randf_range(-0.5, 0.5)
		var d := Vector3(cos(a), 0, sin(a))
		var h := rng.randf_range(0.35, 0.72)
		var top := d * rng.randf_range(0.04, 0.16) + Vector3(0, h, 0)
		_strip(f, [d * 0.02, top], [0.003, 0.002], Vector3(-d.z, 0, d.x), Vector3.UP, FL.VINE, FL.VINE * 1.3, FL.LEAF)
		var up := (Vector3.UP + d * 0.6).normalized()
		var corn := col.b > col.r
		var np := 3 if mid else (9 if corn else 4)
		for i in np:   # (a poppy's four broad cupped petals; a cornflower's ragged ring of narrow ones)
			var b := TAU * i / np + (0.0 if corn else k * 0.7)
			var o := (up.cross(Vector3.RIGHT).normalized().rotated(up, b) + up * (0.7 if corn else 0.55)).normalized()
			var pc := col * rng.randf_range(0.85, 1.15)
			if mid or not corn:
				_leaf(f, top, o, up, 0.05, 0.062, -0.35, pc, false, up)
			else:
				_strip(f, [top, top + o * 0.026, top + o * 0.042 + up * 0.004], [0.002, 0.0075, 0.0045], up.cross(o).normalized(), up, pc * 0.6, pc * 1.15, FL.LEAF)
		if not mid:
			_ball(f, top + up * 0.01, Vector3.ONE * 0.009, 5, 3, Color(0.05, 0.05, 0.04), FL.LEAF)


# --- What stands on the fields (into the field's own near mesh `f`, at `x` - y up, z along the rows) ------------------

static func _box(f, x: Transform3D, c: Vector3, s: Vector3, col: Color, kind: int) -> void:
	f.box(x, c - s * 0.5, c + s * 0.5, col, kind)


## A gate pier: rough courses under a flat cap, a lamp let into its face.
static func pier(f, x: Transform3D, rng: RandomNumberGenerator) -> void:
	var y := -0.3
	for k in 4:
		var h := rng.randf_range(0.3, 0.42) + (0.3 if k == 0 else 0.0)
		var w := 0.62 - k * 0.025 + rng.randf_range(-0.03, 0.03)
		_box(f, x * Transform3D(Basis(Vector3.UP, rng.randf_range(-0.05, 0.05)), Vector3.ZERO), Vector3(0, y + h * 0.5, 0), Vector3(w, h - 0.015, w), FL.DRY_STONE * rng.randf_range(0.85, 1.08), FL.STONE)
		y += h
	_box(f, x, Vector3(0, y + 0.06, 0), Vector3(0.76, 0.12, 0.76), FL.DRY_STONE * 1.08, FL.STONE)
	_box(f, x, Vector3(0, y + 0.17, 0), Vector3(0.24, 0.1, 0.24), Color(0.2, 0.2, 0.21), FL.METAL)
	_box(f, x, Vector3(0, y + 0.27, 0), Vector3(0.18, 0.1, 0.18), Color(1.0, 0.5, 0.14), FL.GLOW)
	_box(f, x, Vector3(0, y + 0.34, 0), Vector3(0.26, 0.04, 0.26), Color(0.2, 0.2, 0.21), FL.METAL)


## A scarecrow: a cross of poles in a patched tunic and a straw hat.
static func scarecrow(f, x: Transform3D, rng: RandomNumberGenerator) -> void:
	var g := func(pts: Array, rs: Array, seg: int, col: Color, kind: int) -> void:
		_stem(f, pts.map(func(p): return x * p), rs, seg, col, kind)
	g.call([Vector3(0, -0.2, 0), Vector3(0, 1.75, 0)], [0.035, 0.03], 6, FL.POST, FL.WOOD)
	g.call([Vector3(-0.75, 1.38, 0), Vector3(0.75, 1.42, 0)], [0.025, 0.025], 6, FL.POST, FL.WOOD)
	var cloth := Color(0.5, 0.2, 0.1)
	g.call([Vector3(0, 0.72, 0), Vector3(0, 1.0, 0), Vector3(0, 1.3, 0), Vector3(0, 1.47, 0), Vector3(0, 1.52, 0)], [0.27, 0.19, 0.2, 0.12, 0.05], 10, cloth, FL.CLOTH)
	g.call([Vector3(0, 0.98, 0), Vector3(0, 1.03, 0)], [0.2, 0.2], 10, Color(0.62, 0.48, 0.24), FL.STRAWK)
	for s: float in [-1.0, 1.0]:
		g.call([Vector3(0.1 * s, 1.4, 0), Vector3(0.62 * s, 1.4, 0)], [0.085, 0.11], 8, cloth * 0.9, FL.CLOTH)
		for k in 9:
			var a := TAU * k / 9.0
			var p := Vector3(0.6 * s, 1.4 + sin(a) * 0.05, cos(a) * 0.05)
			_strip(f, [x * p, x * (p + Vector3(0.2 * s, sin(a) * 0.09 - 0.03, cos(a) * 0.09))], [0.006, 0.003], x.basis.y, (x.basis.y + x.basis.z).normalized(), STRAWC * 0.8, STRAWC, FL.STRAWK)
	_ball(f, x * Vector3(0, 1.66, 0), Vector3(0.13, 0.15, 0.13), 10, 6, Color(0.66, 0.55, 0.38), FL.CLOTH)
	g.call([Vector3(0, 1.73, 0), Vector3(0, 1.75, 0), Vector3(0, 1.79, 0), Vector3(0, 1.92, 0), Vector3(0, 1.95, 0)], [0.31, 0.3, 0.14, 0.11, 0.01], 12, STRAWC, FL.STRAWK)


## Beehives: a row of clay skeps on a stone bench.
static func hives(f, x: Transform3D, rng: RandomNumberGenerator) -> void:
	_box(f, x, Vector3(0, 0.12, 0), Vector3(0.75, 0.6, 3.4), FL.DRY_STONE, FL.STONE)
	for k in 4:
		var z := -1.2 + 0.8 * k
		var c := Color(0.7, 0.42, 0.24) * rng.randf_range(0.88, 1.1)
		var pts: Array = []
		var rs: Array = []
		for j in 9:
			var t := j / 8.0
			pts.append(x * Vector3(0, 0.42 + t * 0.6, z))
			rs.append(0.27 * sqrt(maxf(1.0 - pow(t, 2.4), 0.0004)) + (0.012 if j % 2 else 0.0))
		_stem(f, pts, rs, 12, c, FL.STRAWK)
		_box(f, x, Vector3(0.265, 0.49, z), Vector3(0.05, 0.07, 0.12), Color(0.06, 0.04, 0.03), FL.WOOD)


## The field's pump: a stone well-head, a slender mast over it with a sun panel, a tank and a lit gauge.
static func pump(f, x: Transform3D, rng: RandomNumberGenerator) -> void:
	var dark := Color(0.16, 0.165, 0.17)
	var steel := Color(0.5, 0.5, 0.48)
	var ring := 12
	for k in ring:
		var a := TAU * k / ring
		_box(f, x * Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a), 0, sin(a)) * 0.78), Vector3(0, 0.2, 0), Vector3(0.28, 0.9 + rng.randf_range(-0.02, 0.02), 0.41), FL.DRY_STONE * rng.randf_range(0.85, 1.08), FL.STONE)
	var g := func(pts: Array, rs: Array, seg: int, col: Color, kind: int) -> void:
		_stem(f, pts.map(func(p): return x * p), rs, seg, col, kind)
	g.call([Vector3(0, 0.45, 0), Vector3(0, 0.5, 0)], [0.66, 0.01], 12, Color(0.05, 0.11, 0.12), FL.GRAPEK)
	_box(f, x, Vector3(0, 0.72, 0), Vector3(1.75, 0.12, 0.3), dark, FL.METAL)
	g.call([Vector3(0, 0.3, 0), Vector3(0, 1.15, 0)], [0.17, 0.17], 12, steel, FL.METAL)
	g.call([Vector3(0, 1.15, 0), Vector3(0, 1.24, 0), Vector3(0, 1.3, 0)], [0.21, 0.21, 0.08], 12, dark, FL.METAL)
	g.call([Vector3(0, 1.25, 0), Vector3(0, 3.5, 0)], [0.055, 0.04], 8, steel, FL.METAL)
	g.call([Vector3(0.16, 0.95, 0), Vector3(0.6, 0.95, 0), Vector3(1.05, 0.86, 0), Vector3(1.12, 0.3, 0), Vector3(1.12, -0.2, 0)], [0.05, 0.05, 0.05, 0.05, 0.05], 8, Color(0.62, 0.3, 0.12), FL.METAL)
	var tilt := x * Transform3D(Basis(Vector3.RIGHT, 0.6), Vector3(0, 3.5, 0))
	_box(f, tilt, Vector3(0, 0.03, 0), Vector3(1.7, 0.05, 1.05), dark, FL.METAL)
	for i in 4:
		for j in 2:
			_box(f, tilt, Vector3(-0.6 + 0.4 * i, 0.065, -0.24 + 0.48 * j), Vector3(0.37, 0.02, 0.44), Color(0.03, 0.06, 0.16), FL.GRAPEK)
	_box(f, x, Vector3(0, 1.05, 0.19), Vector3(0.12, 0.05, 0.03), Color(1.0, 0.5, 0.14), FL.GLOW)
	for k in 3:   # (its spray arms)
		var a := TAU * k / 3.0
		g.call([Vector3(0, 2.6, 0), Vector3(cos(a) * 0.9, 2.75, sin(a) * 0.9), Vector3(cos(a) * 1.25, 2.6, sin(a) * 1.25)], [0.02, 0.016, 0.012], 5, steel, FL.METAL)
		_ball(f, x * Vector3(cos(a) * 1.25, 2.57, sin(a) * 1.25), Vector3.ONE * 0.045, 6, 4, Color(0.62, 0.3, 0.12), FL.METAL)


# --- The groves' trees ------------------------------------------------------------------------------------------------

static var _groves := {}
static var _om := Mutex.new()


## (Any thread) An orchard's trees of `kind` (olive, fig, pomegranate, almond): TREES of them, each {h: its size (m), lods:
## [[arrays, lo, hi]...]} - CosmosFlora's orchard designs with FloraLods' levels; the last of them is drawn from there to as
## far as the grove is.
const TREES := 3
const DESIGN := {"olive": "grove_olive", "fig": "grove_fig", "pomegranate": "pomegranate", "almond": "almond"}
static func groves(kind: String) -> Array:
	_om.lock()
	if not _groves.has(kind):
		var out: Array = []
		for k in TREES:
			var rng := RandomNumberGenerator.new()
			rng.seed = 4021 + k * 97
			var sp: Dictionary = CosmosFlora._species(str(DESIGN.get(kind, "grove_olive")), rng, {"land_mid": Color(0.4, 0.45, 0.3)}, "ocean")
			var lods: Array = (sp["lods"] as Array).duplicate()
			var last: Array = (lods[-1] as Array).duplicate()
			var arr: Array = (last[0] as Array).duplicate()
			var col: PackedColorArray = arr[Mesh.ARRAY_COLOR]
			var a := (int(last[1]) * 16.0 + 8.0) / 255.0
			for i in col.size():
				col[i].a = a
			arr[Mesh.ARRAY_COLOR] = col
			last[0] = arr
			last[2] = 8
			lods[-1] = last
			out.append({"h": float(sp["h"]), "lods": lods, "near": sp["near"] if sp.has("near") else sp["arrays"]})
		_groves[kind] = out
	_om.unlock()
	return _groves[kind]


## Plant `key`'s own faces set into `f` at `x` (a kitchen garden's, few of them).
static func _put(f, x: Transform3D, key: String, _rng: RandomNumberGenerator) -> void:
	var a := plant(key)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var t: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
	var b: int = f.v.size()
	for i in v.size():
		f.v.append(x * v[i])
		f.n.append((x.basis * n[i]).normalized())
		var tt := (x.basis * Vector3(t[i * 4], t[i * 4 + 1], t[i * 4 + 2])).normalized()
		f.t.append_array([tt.x, tt.y, tt.z, t[i * 4 + 3]])
	f.c.append_array(a[Mesh.ARRAY_COLOR])
	f.uv.append_array(a[Mesh.ARRAY_TEX_UV])
	for i: int in a[Mesh.ARRAY_INDEX]:
		f.idx.append(b + i)
