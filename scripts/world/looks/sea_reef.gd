extends RefCounted
## More of a sea world's life (UnderwaterLook.design_of adds it to its own; CosmosUnderwater scatters and steers it):
## the reef - outcrops grown over with corals, table corals, anemones, starfish, carpets of weed - the deep's own -
## tube worms, lantern pens glowing in the dark, vents with their bubbles - and two more swimmers, a turtle and a shark.
## Made of UnderwaterLook's Kit: vertex colours; UV.x how supple, UV.y the height up it, UV2.x its height, UV2.y (here)
## how much it glows by itself (0..2) - or, 5 and over, a bubble rising (its phase the part past 5: underwater_flora.gdshader).
## No class_name: loaded by path.

const U := preload("res://scripts/world/looks/underwater_look.gd")

const REEF_H := 2.3        # m: an outcrop's height...
const REEF_R := 1.9        # ...and its half width
const ROCK := 0.05         # UV.x of bare stone (underwater_flora.gdshader: no polyps, no colony's colour)
const BUBBLE := 5.0        # UV2.y from here: a bubble


## The kinds, to UnderwaterLook's plants: [kind, arrays, per m^2, patchy, per cluster, spread, min and max depth, size,
## height, solid, near]; "grp": those of a group thick in the same places (a reef, a deep garden).
static func plants(rng: RandomNumberGenerator, P: Dictionary) -> Array:
	var out: Array = []
	out.append(_k("reef", P, _reef(rng), 0.0042, 0.95, 2, 5.0, 2.8, 24.0, Vector2(0.55, 1.35), REEF_H, 0.75, 84.0, "reef"))
	out.append(_k("coral_table", P, _table(rng, U._vivid(rng)), 0.014, 0.95, 3, 2.5, 1.8, 20.0, Vector2(0.6, 1.5), 0.7, 0.45, 60.0, "reef"))
	out.append(_k("anemone", P, _anemone(rng, U._vivid(rng)), 0.02, 0.9, 4, 1.6, 1.2, 45.0, Vector2(0.6, 1.4), 0.45, 0.0, 44.0, "reef"))
	out.append(_k("starfish", P, _starfish(U._vivid(rng)), 0.03, 0.4, 2, 2.5, 0.8, 60.0, Vector2(0.6, 1.4), 0.08, 0.0, 30.0, ""))
	out[-1]["lay"] = true   # (it lies on the slope)
	out.append(_k("weed", P, _weed(rng), 0.42, 0.8, 26, 3.0, 0.5, 30.0, Vector2(0.6, 1.5), 0.38, 0.0, 38.0, "reef"))
	out.append(_k("tube_worms", P, _worms(rng), 0.02, 0.85, 5, 1.8, 15.0, 400.0, Vector2(0.6, 1.4), 1.0, 0.0, 60.0, "deep"))
	out.append(_k("lantern", P, _lantern(rng), 0.06, 0.8, 9, 3.5, 13.0, 400.0, Vector2(0.6, 1.5), 1.5, 0.0, 70.0, "deep"))
	out.append(_k("vent", P, _vent(rng), 0.0016, 0.85, 1, 4.0, 15.0, 400.0, Vector2(0.7, 1.3), 7.0, 0.75, 84.0, "deep"))
	return out


static func _k(kind: String, P: Dictionary, a: Array, dens: float, patchy: float, per: int, spread: float, mn: float, mx: float, size: Vector2, h: float, solid: float, near: float, grp: String) -> Dictionary:
	var d := U._kind(kind, U._tint(a, P, kind), dens, patchy, per, spread, mn, mx, size, h, solid, near)
	d["grp"] = grp
	return d


# --- The reef -----------------------------------------------------------------------------------

## An outcrop: a lumpy rock crusted pink, ochre and purple, corals of every kind, sponges and anemones grown over it.
static func _reef(rng: RandomNumberGenerator) -> Array:
	var k := U.Kit.new(REEF_H)
	var n := FastNoiseLite.new()
	n.seed = rng.randi() % 10000
	n.frequency = 0.55
	n.fractal_octaves = 3
	var at := func(th: float, ph: float) -> Vector3:   # (a point of its skin)
		var d := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
		var r := 1.0 + 0.42 * n.get_noise_3dv(d * 2.2)
		return Vector3(d.x * REEF_R, d.y * REEF_H * 0.72, d.z * REEF_R * 0.8) * r
	var crusts := [Color(0.62, 0.3, 0.42), Color(0.6, 0.44, 0.2), Color(0.42, 0.3, 0.52), Color(0.34, 0.42, 0.24)]
	var skin := func(p: Vector3) -> Color:
		var c := Color(0.27, 0.25, 0.22).darkened(0.3 * clampf(1.0 - p.y / REEF_H, 0.0, 1.0))
		var m := n.get_noise_3dv(p * 2.6 + Vector3(40, 0, 0))
		var w := n.get_noise_3dv(p * 1.7 + Vector3(0, 70, 0))
		return c.lerp(crusts[clampi(int((w + 0.4) * 5.0), 0, 3)], smoothstep(-0.12, 0.2, m) * 0.85)
	var rows := 9
	var sides := 20
	k.flex = ROCK
	for j in rows:
		for i in sides:
			var t0 := PI * 0.62 * j / rows
			var t1 := PI * 0.62 * (j + 1) / rows
			var p0 := TAU * i / sides
			var p1 := TAU * ((i + 1) % sides) / sides
			var a: Vector3 = at.call(t0, p0)
			var b: Vector3 = at.call(t0, p1)
			var c: Vector3 = at.call(t1, p1)
			var d: Vector3 = at.call(t1, p0)
			var o := (a + c) * 0.5 + Vector3(0, 0.3, 0)
			if j > 0:
				k.tri(a, b, c, o, skin.call(a), skin.call(b), skin.call(c))
			k.tri(a, c, d, o, skin.call(a), skin.call(c), skin.call(d))
	k.flex = 0.0
	var turn := rng.randf() * TAU
	for i in 27:
		var th := lerpf(0.12, 1.45, sqrt((i + 0.5) / 27.0))
		var ph := turn + i * 2.39996
		var p: Vector3 = at.call(th, ph)
		var up := (Vector3(p.x, p.y * 1.4 + 0.6, p.z)).normalized()
		var col := U._vivid(rng)
		p -= up * 0.06
		match i % 6:
			0, 3:   # (a brain coral, sunk in)
				var r := rng.randf_range(0.24, 0.5)
				k.lump(rng, p, Vector3(r, r * 0.8, r), col, 7, 0.35)
			1:   # (a staghorn)
				for s in 4:
					var dir := (up + Vector3(rng.randf_range(-0.6, 0.6), 0.3, rng.randf_range(-0.6, 0.6))).normalized()
					U._branch(k, rng, p, dir, rng.randf_range(0.2, 0.34), 0.05, 1 if s > 1 else 2, col)
			2:   # (a table, level)
				_plate(k, rng, p + up * 0.22, p, rng.randf_range(0.45, 0.85), col)
			4:   # (tube sponges)
				for s in 3:
					var b := p + Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
					var top := b + (up * 0.5 + Vector3.UP * 0.5) * rng.randf_range(0.25, 0.5)
					k.tube(b, top, 0.05, 0.075, 7, col.darkened(0.3), col)
					k.tube(top, top + Vector3.UP * 0.02, 0.075, 0.085, 7, col, col.lightened(0.25))
			5:
				_tentacles(k, rng, p, up, 0.13, 0.26, 18, col)
	return k.done(true)


## A coral plate at `c`, `r` wide, held up from `foot`: its rim wavy and pale, thin, a shallow bowl.
static func _plate(k, rng: RandomNumberGenerator, c: Vector3, foot: Vector3, r: float, col: Color) -> void:
	var sides := 16
	var w := [rng.randf() * TAU, rng.randf() * TAU]
	k.tube(foot, c, r * 0.16, r * 0.26, 6, col.darkened(0.5), col.darkened(0.3))
	var rings: Array = []
	for j in 4:
		var f := [0.0, 0.45, 0.85, 1.0][j] as float
		var row: Array = []
		for i in sides:
			var a := TAU * i / sides
			var rr := r * f * (1.0 + (0.12 * sin(a * 3.0 + w[0]) + 0.07 * sin(a * 7.0 + w[1])) * f)
			row.append(c + Vector3(cos(a) * rr, r * 0.16 * f * f + 0.03 * r * sin(a * 5.0 + w[1]) * f, sin(a) * rr))
		rings.append(row)
	var cols := [col.darkened(0.2), col.darkened(0.08), col, col.lightened(0.45)]
	for j in 3:
		for i in sides:
			var i2 := (i + 1) % sides
			if j > 0:
				k.tri(rings[j][i], rings[j][i2], rings[j + 1][i2], Vector3.UP, cols[j], cols[j], cols[j + 1])
			k.tri(rings[j][i], rings[j + 1][i2], rings[j + 1][i], Vector3.UP, cols[j], cols[j + 1], cols[j + 1])
	var under := c - Vector3(0, r * 0.1, 0)
	for i in sides:
		k.tri(under, rings[3][i], rings[3][(i + 1) % sides], Vector3.DOWN, col.darkened(0.55), col.darkened(0.2), col.darkened(0.2))


## A table coral: two or three plates one over another.
static func _table(rng: RandomNumberGenerator, col: Color) -> Array:
	var k := U.Kit.new(0.7)
	_plate(k, rng, Vector3(0, 0.42, 0), Vector3(0, -0.12, 0), 0.75, col)
	_plate(k, rng, Vector3(0.42, 0.2, 0.3), Vector3(0.1, -0.1, 0.08), 0.42, col.darkened(0.1))
	_plate(k, rng, Vector3(-0.12, 0.62, 0.08), Vector3(-0.04, 0.4, 0.02), 0.4, col.lightened(0.1))
	return k.done(true)


## A crown of tentacles on a stout foot (an anemone's), at `p` out along `up`: supple, their tips glowing a little.
static func _tentacles(k, rng: RandomNumberGenerator, p: Vector3, up: Vector3, r: float, len: float, n: int, col: Color) -> void:
	var foot := Color.from_hsv(fmod(col.h + 0.45, 1.0), 0.45, 0.5)
	k.tube(p - up * 0.08, p + up * r * 0.9, r * 0.85, r, 8, foot.darkened(0.3), foot)
	var t := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	var b := up.cross(t)
	for i in n:
		var f := sqrt((i + 0.5) / n)
		var a := i * 2.39996
		var side := t * cos(a) + b * sin(a)
		var at := p + up * r * 0.88 + side * r * f
		var dir := (up + side * f * 1.3).normalized()
		var l := len * rng.randf_range(0.75, 1.1)
		var bend := (dir * 0.8 + side * 0.35 - up * 0.1 * f).normalized()
		k.flex = 0.35
		k.tube(at, at + dir * l * 0.55, r * 0.11, r * 0.085, 3, col.darkened(0.35), col)
		k.flex = 0.9
		k.made = 0.35
		k.tube(at + dir * l * 0.55, at + dir * l * 0.55 + bend * l * 0.45, r * 0.085, r * 0.05, 3, col, col.lightened(0.55))
		k.made = 0.0
	k.flex = 0.0


static func _anemone(rng: RandomNumberGenerator, col: Color) -> Array:
	var k := U.Kit.new(0.45)
	_tentacles(k, rng, Vector3.ZERO, Vector3.UP, 0.17, 0.3, 36, col)
	return k.done(true)


## A starfish lying on the sand: five arms, a ridge along each.
static func _starfish(col: Color) -> Array:
	var k := U.Kit.new(0.08)
	var top := Vector3(0, 0.1, 0)
	for i in 5:
		var a := TAU * i / 5.0
		var e := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-e.z, 0, e.x)
		var tip := e * 0.3 + Vector3(0, 0.05, 0)
		var mid := e * 0.17 + Vector3(0, 0.085, 0)
		for sd: float in [-1.0, 1.0]:
			var v := e.rotated(Vector3.UP, -sd * PI / 5.0) * 0.095 + Vector3(0, 0.045, 0)
			var m := e * 0.19 + s * sd * 0.042 + Vector3(0, 0.045, 0)
			k.tri(top, v, mid, Vector3.UP, col.lightened(0.1), col.darkened(0.3), col.lightened(0.25))
			k.tri(v, m, mid, Vector3.UP + s * sd, col.darkened(0.3), col.darkened(0.25), col.lightened(0.25))
			k.tri(m, tip, mid, Vector3.UP + s * sd, col.darkened(0.25), col, col.lightened(0.25))
	return k.done(true)


## Weed: a low bush of broad wavy fronds, reds, browns and greens in one clump - the reef's carpet.
static func _weed(rng: RandomNumberGenerator) -> Array:
	var k := U.Kit.new(0.38)
	k.flex = 0.8
	var cols := [Color(0.36, 0.13, 0.12), Color(0.34, 0.26, 0.09), Color(0.2, 0.32, 0.1), Color(0.42, 0.2, 0.22)]
	for i in 11:
		var a := i * 2.39996
		var e := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-e.z, 0, e.x)
		var l := rng.randf_range(0.2, 0.4)
		var out := rng.randf_range(0.35, 1.0)
		var c: Color = cols[rng.randi() % 4]
		var pts: Array = []
		for j in 5:
			var f := j / 4.0
			pts.append(e * (0.03 + l * out * f) + Vector3(0, l * (f - 0.35 * f * f * out), 0) + s * sin(f * 5.0 + a) * 0.03)
		k.ribbon(pts, [0.01, 0.04, 0.056, 0.045, 0.008], s, c.darkened(0.4), c.lightened(0.12))
	return k.done(true)


# --- The deep ------------------------------------------------------------------------------------

## Tube worms: white tubes in a clump, a red plume out of each.
static func _worms(rng: RandomNumberGenerator) -> Array:
	var k := U.Kit.new(1.0)
	for i in 11:
		var a := i * 2.39996
		var r := 0.05 * sqrt(float(i))
		var foot := Vector3(cos(a) * r, -0.05, sin(a) * r)
		var h := rng.randf_range(0.35, 0.85)
		var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.05, 0.25) * h
		var mid := foot + Vector3(0, h * 0.5, 0) + lean * 0.3
		var top := foot + Vector3(0, h, 0) + lean
		var c := Color(0.78, 0.74, 0.66).darkened(rng.randf() * 0.2)
		k.tube(foot, mid, 0.032, 0.028, 5, c.darkened(0.5), c)
		k.tube(mid, top, 0.028, 0.034, 5, c, c.lightened(0.15))
		k.flex = 0.45
		k.made = 0.5
		var ax := (top - mid).normalized()
		for j in 6:
			var b := TAU * j / 6.0
			var e := (Vector3(cos(b), 0, sin(b)) - ax * ax.dot(Vector3(cos(b), 0, sin(b)))).normalized()
			k.ribbon([top - ax * 0.02, top + ax * 0.06 + e * 0.035, top + ax * 0.13 + e * 0.05, top + ax * 0.17 + e * 0.085],
				[0.008, 0.02, 0.022, 0.004], ax.cross(e), Color(0.45, 0.02, 0.03), Color(0.95, 0.16, 0.12))
		k.flex = 0.0
		k.made = 0.0
	return k.done(true)


## A lantern pen: a supple stalk, feathered both sides, its leaflets and the bulbs along it alight.
static func _lantern(rng: RandomNumberGenerator) -> Array:
	var k := U.Kit.new(1.5)
	k.flex = 0.75
	var col := Color.from_hsv([0.47, 0.52, 0.58, 0.76][rng.randi() % 4], 0.75, 1.0)
	var stem := Color(0.16, 0.13, 0.2)
	for s in 3:
		var a := TAU * s / 3.0 + rng.randf()
		var e := Vector3(cos(a), 0, sin(a))
		var tall := [1.5, 1.05, 0.7][s] as float
		var pts: Array = []
		for j in 7:
			var f := j / 6.0
			pts.append(e * (0.04 + 0.32 * f * f * tall) + Vector3(0, tall * f - 0.04, 0))
		for j in 6:
			k.tube(pts[j], pts[j + 1], 0.02 * (1.0 - j * 0.1), 0.02 * (0.9 - j * 0.1), 4, stem, stem.lerp(col, 0.15 + j * 0.08))
		k.made = 0.55
		for j in range(2, 7):
			var p: Vector3 = pts[j]
			var l := 0.17 * tall * sin(PI * (j - 1) / 6.5)
			for q in 7:
				var b := a + j * 0.45 + q * TAU / 7.0
				var o := Vector3(cos(b), 0.35, sin(b)).normalized()
				k.ribbon([p, p + o * l * 0.4, p + o * l * 0.75 + Vector3(0, l * 0.14, 0), p + o * l + Vector3(0, l * 0.42, 0)], [0.004, 0.007, 0.006, 0.001], o.cross(Vector3.UP).normalized(), col.darkened(0.55), col)
		k.made = 1.1
		k.lump(rng, (pts[6] as Vector3) + Vector3(0, 0.02, 0), Vector3(0.035, 0.05, 0.035) * lerpf(0.7, 1.1, tall / 1.5), col.lightened(0.12), 5, 0.0, false, 0.3)
		k.made = 0.0
	return k.done(true)


## A vent: dark chimneys, hot at the mouth, crusted yellow at the foot, a column of bubbles rising from them.
static func _vent(rng: RandomNumberGenerator) -> Array:
	var k := U.Kit.new(7.0)
	var rock := Color(0.2, 0.17, 0.15)
	k.flex = ROCK
	k.lump(rng, Vector3(0, -0.05, 0), Vector3(0.85, 0.42, 0.75), Color(0.4, 0.3, 0.17), 9)
	for s in 4:
		var a := TAU * s / 4.0 + rng.randf() * 0.8
		var p := Vector3(cos(a), 0, sin(a)) * (0.0 if s == 0 else rng.randf_range(0.35, 0.55))
		var h := 1.7 if s == 0 else rng.randf_range(0.6, 1.2)
		var r := 0.3 if s == 0 else rng.randf_range(0.14, 0.2)
		var segs := 6
		for j in segs:   # (knobbly: each length its own girth)
			var q := p + Vector3(rng.randf_range(-0.05, 0.05), h / segs, rng.randf_range(-0.05, 0.05))
			var r2 := r * rng.randf_range(0.78, 0.98)
			var hot := smoothstep(0.75, 1.0, (j + 1.0) / segs)
			k.tube(p, q, r, r2, 8, rock.lerp(Color(0.5, 0.42, 0.2), clampf(0.5 - j * 0.15, 0.0, 1.0)), rock.lerp(Color(0.6, 0.25, 0.08), hot * 0.6))
			p = q
			r = r2
		k.made = 1.6   # (its throat)
		k.tube(p, p - Vector3(0, 0.12, 0), r * 0.98, r * 0.2, 8, Color(1.0, 0.32, 0.05), Color(1.0, 0.65, 0.2))
		k.made = 0.0
		for b in (12 if s == 0 else 5):
			k.made = BUBBLE + rng.randf_range(0.0, 0.98)
			var br := rng.randf_range(0.015, 0.05)
			var c := p + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * r * 0.6
			k.lump(rng, c, Vector3(br, br * 0.85, br), Color(0.75, 0.92, 1.0), 4, 0.0, false, 0.0)
		k.made = 0.0
	return k.done(true)


# --- The swimmers ----------------------------------------------------------------------------------

## A body through `st` ([z, y, half width, up, down] each, nose to tail): `col` (p, a's sine) its colour.
static func _loft(k, st: Array, sides: int, col: Callable) -> void:
	var rings: Array = []
	for s: Array in st:
		var row: Array = []
		for i in sides:
			var a := TAU * i / sides
			var y := sin(a)
			row.append(Vector3(cos(a) * float(s[2]), float(s[1]) + y * float(s[3] if y > 0.0 else s[4]), float(s[0])))
		rings.append(row)
	for j in st.size() - 1:
		var mid := Vector3(0, (float(st[j][1]) + float(st[j + 1][1])) * 0.5, (float(st[j][0]) + float(st[j + 1][0])) * 0.5)
		for i in sides:
			var i2 := (i + 1) % sides
			var s0 := sin(TAU * i / sides)
			var s1 := sin(TAU * i2 / sides)
			var a: Vector3 = rings[j][i]
			var b: Vector3 = rings[j][i2]
			var c: Vector3 = rings[j + 1][i2]
			var d: Vector3 = rings[j + 1][i]
			var o := (a + c) * 0.5 - mid
			if float(st[j][2]) > 0.0:
				k.tri(a, b, c, o, col.call(a, s0), col.call(b, s1), col.call(c, s1))
			if float(st[j + 1][2]) > 0.0:
				k.tri(a, c, d, o, col.call(a, s0), col.call(c, s1), col.call(d, s0))


## A sea turtle, its shell a metre long, nose to -z: UV.x how much a part beats (its flippers).
static func turtle(rng: RandomNumberGenerator) -> Array:
	var k := U.Kit.new(1.0)
	var shell := Color.from_hsv(rng.randf_range(0.06, 0.12), 0.6, 0.4)
	var skin := Color(0.3, 0.36, 0.26)
	var pale := Color(0.82, 0.78, 0.6)
	k.made = 3.0
	_loft(k, [[-0.5, 0.02, 0.0, 0.0, 0.0], [-0.47, 0.02, 0.17, 0.05, 0.03], [-0.36, 0.02, 0.33, 0.13, 0.07], [-0.18, 0.02, 0.42, 0.19, 0.09], [0.02, 0.02, 0.43, 0.2, 0.09],
		[0.22, 0.01, 0.36, 0.16, 0.08], [0.38, 0.0, 0.22, 0.09, 0.05], [0.49, -0.01, 0.07, 0.03, 0.02], [0.52, -0.01, 0.0, 0.0, 0.0]], 18,
		func(_p: Vector3, s: float) -> Color: return pale if s < -0.25 else (shell.darkened(0.25) if s < 0.12 else shell))
	k.made = 4.0
	_loft(k, [[-0.86, 0.02, 0.0, 0.0, 0.0], [-0.84, 0.02, 0.045, 0.04, 0.035], [-0.76, 0.035, 0.085, 0.075, 0.065], [-0.66, 0.035, 0.09, 0.08, 0.07], [-0.56, 0.02, 0.075, 0.06, 0.06], [-0.4, 0.01, 0.12, 0.07, 0.07]], 10,
		func(_p: Vector3, s: float) -> Color: return pale if s < -0.3 else skin)
	for s: float in [-1.0, 1.0]:
		k.flex = 1.0
		_flipper(k, [Vector3(s * 0.28, 0.0, -0.32), Vector3(s * 0.48, 0.0, -0.4), Vector3(s * 0.68, -0.01, -0.34), Vector3(s * 0.86, -0.02, -0.16), Vector3(s * 0.97, -0.03, 0.04)],
			[0.1, 0.13, 0.12, 0.08, 0.015], Vector3(-s * 0.35, 0, 0.94), skin, pale)
		k.flex = 0.35
		_flipper(k, [Vector3(s * 0.2, 0.0, 0.36), Vector3(s * 0.36, -0.01, 0.48), Vector3(s * 0.46, -0.02, 0.62)], [0.06, 0.09, 0.02], Vector3(s * 0.7, 0, -0.7), skin, pale)
		k.flex = 0.0
		k.eye(rng, Vector3(s * 0.078, 0.055, -0.74), 0.018, Color(0.3, 0.24, 0.12))
		k.made = 4.0
	k.tube(Vector3(0, -0.01, 0.48), Vector3(0, -0.02, 0.6), 0.03, 0.004, 5, skin, skin)
	return k.done(true)


## A flipper along `pts`, `w` its half breadth at each, across `side`: thick in the middle, both faces.
static func _flipper(k, pts: Array, w: Array, side: Vector3, top: Color, under: Color) -> void:
	side = side.normalized()
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var sa: Vector3 = side * float(w[i])
		var sb: Vector3 = side * float(w[i + 1])
		var ta := Vector3(0, 0.28 * float(w[i]), 0)
		var tb := Vector3(0, 0.28 * float(w[i + 1]), 0)
		for f: float in [1.0, -1.0]:
			var c := top if f > 0.0 else under
			for q: float in [1.0, -1.0]:
				k.quad(a + ta * f, a + sa * q, b + sb * q, b + tb * f, Vector3(0, f, 0), c, c.darkened(0.12))


## A shark, a metre long (scaled), nose to -z: slate over white, its fins stiff, its tail a tall crescent.
static func shark(rng: RandomNumberGenerator) -> Array:
	var k := U.Kit.new(1.0)
	var back := Color.from_hsv(rng.randf_range(0.54, 0.62), rng.randf_range(0.2, 0.38), rng.randf_range(0.3, 0.42))
	var belly := Color(0.88, 0.89, 0.88)
	k.made = 3.0
	_loft(k, [[-0.5, 0.012, 0.0, 0.0, 0.0], [-0.485, 0.01, 0.018, 0.013, 0.01], [-0.44, 0.006, 0.042, 0.032, 0.026], [-0.36, 0.0, 0.064, 0.056, 0.048], [-0.24, 0.0, 0.078, 0.078, 0.066],
		[-0.1, 0.0, 0.08, 0.086, 0.07], [0.06, 0.0, 0.066, 0.074, 0.058], [0.2, 0.0, 0.042, 0.05, 0.036], [0.32, 0.002, 0.022, 0.026, 0.02], [0.4, 0.006, 0.013, 0.018, 0.015], [0.43, 0.01, 0.0, 0.0, 0.0]], 14,
		func(_p: Vector3, s: float) -> Color: return belly.lerp(back, smoothstep(-0.35, 0.05, s)))
	var fin := back.darkened(0.12)
	var tip := back.darkened(0.35)
	k.made = 1.0
	k.fan(Vector3(0, 0.06, -0.02), [Vector3(0, 0.076, -0.12), Vector3(0, 0.13, -0.065), Vector3(0, 0.19, -0.005), Vector3(0, 0.175, 0.012), Vector3(0, 0.11, 0.012), Vector3(0, 0.068, 0.04)], Vector3.RIGHT, fin, tip)
	k.fan(Vector3(0, 0.03, 0.25), [Vector3(0, 0.038, 0.23), Vector3(0, 0.068, 0.265), Vector3(0, 0.03, 0.285)], Vector3.RIGHT, fin, tip)
	k.fan(Vector3(0, -0.025, 0.25), [Vector3(0, -0.03, 0.23), Vector3(0, -0.06, 0.27), Vector3(0, -0.02, 0.285)], Vector3.RIGHT, fin, tip)
	k.fan(Vector3(0, 0.005, 0.38), [Vector3(0, 0.018, 0.375), Vector3(0, 0.09, 0.45), Vector3(0, 0.165, 0.525), Vector3(0, 0.15, 0.53), Vector3(0, 0.07, 0.468), Vector3(0, 0.008, 0.44),
		Vector3(0, -0.05, 0.46), Vector3(0, -0.095, 0.49), Vector3(0, -0.05, 0.43), Vector3(0, -0.008, 0.375)], Vector3.RIGHT, fin, tip)
	for s: float in [-1.0, 1.0]:
		k.fan(Vector3(s * 0.05, -0.035, -0.17), [Vector3(s * 0.062, -0.035, -0.23), Vector3(s * 0.14, -0.06, -0.165), Vector3(s * 0.215, -0.085, -0.075), Vector3(s * 0.2, -0.08, -0.07), Vector3(s * 0.11, -0.055, -0.115), Vector3(s * 0.055, -0.035, -0.11)], Vector3.UP, fin, tip)
		k.fan(Vector3(s * 0.025, -0.045, 0.12), [Vector3(s * 0.03, -0.045, 0.09), Vector3(s * 0.075, -0.06, 0.15), Vector3(s * 0.025, -0.04, 0.17)], Vector3.UP, fin, tip)
		k.eye(rng, Vector3(s * 0.05, 0.016, -0.405), 0.0075, Color(0.1, 0.1, 0.09))
		k.made = 1.0
	k.made = 0.0
	return k.done(true)
