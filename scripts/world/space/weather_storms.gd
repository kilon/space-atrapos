class_name WeatherStorms
extends RefCounted
## A world's great storms (PlanetWeather's, worked out here): the twisters born
## under its storm cells and its cyclone. Like the cells, pure functions of the
## world's seed and the galaxy's clock (Galaxy.time) - the same twister on the
## same path, the same cyclone turning over the same sea for anyone, after a save
## too; nothing of them is saved.
##
## Twisters: each storm cell has TWISTER_SLOTS places for one; a slot's time runs
## in periods, and in each a twister may be born (TWISTER_ODDS), live its minutes
## - a rope reaching down, the funnel at its width, roping out - and die; it's
## there only while its cell is a storm (a strong cell raining). It wanders: a
## start inside the cell, a heading, a pace, a meander - carried along with the
## cell. Its kind is the world's and the ground's under it: a twister over land,
## a waterspout over the sea, a fire whirl on the volcanic worlds, a snow devil
## on the ice worlds, a dust devil on the dry ones.
##
## The cyclone: one slot a world (the last of its cells - `cyclone` in a cell's
## record - within the shaders' CELLS), its time in long periods; in each one may
## form (CYCLONE_ODDS) in the low latitudes, drift west and poleward as it turns,
## deepen, and die. A spiral of rain bands round a calm clear eye: band() is its
## shape - the clouds' shader draws the same (clouds.gdshader: cyclone()).

const TWISTER_SLOTS := 2
const TWISTER_PERIOD := [300.0, 520.0]   # s: a slot's rhythm
const TWISTER_LIFE := [0.4, 0.62]        # of its period: how long one lives (2 - 5 minutes)
const TWISTER_ODDS := 0.7                # a period's chance of one
const TWISTER_PACE := [3.5, 8.0]         # m/s over the ground (you run at 8)
const TWISTER_R := [9.0, 24.0]           # m: the funnel's radius at the ground, full grown
const TWISTER_NEAR := 700.0              # m: within this of one the readout names it
const TWISTER_DRY := 900.0               # m: its rain-free base - the rain held off round it (you see it coming)
const TWISTER_KINDS := ["twister", "waterspout", "fire whirl", "snow devil", "dust devil"]

const CYCLONE_PERIOD := [2600.0, 4200.0] # s: the slot's rhythm
const CYCLONE_LIFE := 0.55               # of its period: how long one lives
const CYCLONE_ODDS := {"ocean": 0.45, "ice": 0.3, "volcanic": 0.3}   # a period's chance of one, by the world's type (others 0.35)
const CYCLONE_REACH := [0.56, 0.7]       # rad: its radius full grown (the worlds are small: a third of a hemisphere)
const CYCLONE_EYE := 0.075               # of its reach: the eye's radius
const CYCLONE_ARMS := 2.0                # its spiral's arms
const CYCLONE_TWIST := 2.6               # how tightly they wind (rad a natural log of the radius)
const CYCLONE_TURN := TAU / 420.0        # rad/s: the whole spiral's turning
const CYCLONE_WIND := 38.0               # m/s at the eyewall


static func h01(a: int, b := 0, c := 0, d := 0) -> float:
	return SolarStorm.h01(a, b, c, d)


# --- Twisters ----------------------------------------------------------------------------

## The world's twisters at time `t`: [{id, dir (unit, planet-local), k 0..1 (its strength: growing, full, roping
## out), r0 (m: the funnel's radius at the ground now), kind (TWISTER_KINDS), cell, spin (1 / -1), age (s), life (s),
## move (unit, planet-local: its way over the ground)}].
static func twisters(w: PlanetWeather, t: float) -> Array:
	var out: Array = []
	if not w.air:
		return out
	for i in w.cells.size():
		var c: Dictionary = w.cells[i]
		if not c["storm"] or c.get("cyclone", false):
			continue
		var s: Array = []
		for j in TWISTER_SLOTS:
			var period := lerpf(TWISTER_PERIOD[0], TWISTER_PERIOD[1], h01(w.seed, i, j, 21))
			var ft := t / period + h01(w.seed, i, j, 22)
			var cyc := int(floorf(ft))
			if h01(w.seed, i * 8 + j, cyc, 23) >= TWISTER_ODDS:
				continue
			var life := period * lerpf(TWISTER_LIFE[0], TWISTER_LIFE[1], h01(w.seed, i * 8 + j, cyc, 24))
			var age := (ft - floorf(ft)) * period
			if age >= life:
				continue
			if s.is_empty():
				s = w.cell(i, t)
			var sk := smoothstep(0.6, 0.9, float(s[2]))   # (its cell a storm now - PlanetWeather.at's)
			if sk <= 0.02:
				continue
			var p := age / life
			var env := smoothstep(0.0, 0.14, p) * (1.0 - smoothstep(0.78, 1.0, p))
			var k := env * minf(1.0, sk * 2.5)
			if k <= 0.01:
				continue
			# (where: in its cell's own frame - a start, a heading, a pace, a meander - within the cell's heart)
			var mid: Vector3 = s[0]
			var span := 0.4 * float(s[1]) * w.radius
			var hk := i * 8 + j
			var a0 := h01(w.seed, hk, cyc, 25) * TAU
			var start := Vector2.from_angle(a0) * span * 0.35 * h01(w.seed, hk, cyc, 26)
			var head := Vector2.from_angle(h01(w.seed, hk, cyc, 27) * TAU)
			var pace := lerpf(TWISTER_PACE[0], TWISTER_PACE[1], h01(w.seed, hk, cyc, 28))
			var half := minf(pace * life * 0.5, span * 0.6)
			var along := (p * 2.0 - 1.0) * half
			var sway_a := span * 0.05
			var sway_w := TAU / lerpf(35.0, 70.0, h01(w.seed, hk, cyc, 29))
			var side := sin(age * sway_w) * sway_a
			var perp := Vector2(-head.y, head.x)
			var at2 := start + head * along + perp * side
			var e1 := (Vector3.UP if absf(mid.y) < 0.99 else Vector3.RIGHT).cross(mid).normalized()
			var e2 := mid.cross(e1)
			var dir := (mid + (e1 * at2.x + e2 * at2.y) / w.radius).normalized()
			var vel := head * (2.0 * half / life) + perp * cos(age * sway_w) * sway_a * sway_w
			var move := (e1 * vel.x + e2 * vel.y)
			move = (move - dir * move.dot(dir)).normalized()
			var big := lerpf(TWISTER_R[0], TWISTER_R[1], h01(w.seed, hk, cyc, 30))
			out.append({"id": hk * 100000 + posmod(cyc, 100000), "dir": dir, "k": k, "r0": big * (0.35 + 0.65 * k), "kind": kind_at(w, dir),
				"cell": i, "spin": 1.0 if dir.y >= 0.0 else -1.0, "age": age, "life": life, "move": move})
	return out


## A twister's kind at `dir`: the world's, and the ground's under it.
static func kind_at(w: PlanetWeather, dir: Vector3) -> String:
	match w.type:
		"volcanic":
			return "fire whirl"
		"ice":
			return "snow devil"
		"ocean":
			return "waterspout" if w.shape != null and w.shape.sea > 0 and w.shape.height(dir) < -0.5 else "twister"
	return "dust devil"


## The twister nearest `d` (unit, planet-local) of `list` (twisters()): it, with `dist` (m over the ground) - {} none.
static func nearest(w: PlanetWeather, list: Array, d: Vector3) -> Dictionary:
	var best := {}
	var bd := INF
	for tw: Dictionary in list:
		var dist := acos(clampf(d.dot(tw["dir"]), -1.0, 1.0)) * w.radius
		if dist < bd:
			bd = dist
			best = tw
	if best.is_empty():
		return best
	var out := best.duplicate()
	out["dist"] = bd
	return out


## The next time from `t0` (within `span` s, looked at every `step`) the world has a twister of at least strength `k` - -1: none. (Tests, pictures.)
static func next_twister(w: PlanetWeather, t0: float, k := 0.8, span := 20000.0, step := 10.0) -> float:
	var t := t0
	while t < t0 + span:
		for tw: Dictionary in twisters(w, t):
			if float(tw["k"]) >= k:
				return t
		t += step
	return -1.0


# --- The cyclone -------------------------------------------------------------------------

## A world's cyclone slot (PlanetWeather.of: its cells' last, when the world has one) - `rng` after the cells' own.
static func cyclone_slot(w: PlanetWeather, rng: RandomNumberGenerator) -> Dictionary:
	return {"cyclone": true, "storm": true, "period": rng.randf_range(CYCLONE_PERIOD[0], CYCLONE_PERIOD[1]), "offset": rng.randf(),
		"r": rng.randf_range(CYCLONE_REACH[0], CYCLONE_REACH[1]), "pace": rng.randf_range(1.2, 2.2),
		"odds": float(CYCLONE_ODDS.get(w.type, 0.35)),
		# (a cell's own, for what reads every cell alike)
		"home": Vector3.UP, "axis": Vector3.RIGHT, "w": 0.0}


## The world's cyclone at time `t`: {mid (unit, planet-local), r (rad: its reach now), strong 0..1, eye (rad),
## spin (1: anticlockwise, the north's; -1), angle (rad: how far its spiral's turned), p 0..1 (through its life)} - {} none now.
static func cyclone(w: PlanetWeather, t: float) -> Dictionary:
	if w.cyc_i < 0:
		return {}
	var c: Dictionary = w.cells[w.cyc_i]
	var period := float(c["period"])
	var ft := t / period + float(c["offset"])
	var n := int(floorf(ft))
	if h01(w.seed, n, 41) >= float(c["odds"]):
		return {}
	var p := (ft - floorf(ft)) / CYCLONE_LIFE
	if p >= 1.0:
		return {}
	var strong := pow(sin(PI * p), 0.8) * smoothstep(0.0, 0.08, p) * (1.0 - smoothstep(0.92, 1.0, p))
	if strong <= 0.01:
		return {}
	var north := 1.0 if h01(w.seed, n, 42) < 0.5 else -1.0
	var lat := north * (lerpf(0.14, 0.42, h01(w.seed, n, 43)) + 0.3 * p)   # (born in the low latitudes; poleward as it lives)
	var age := p * CYCLONE_LIFE * period
	var lon := h01(w.seed, n, 44) * TAU - float(c["pace"]) / w.radius * age   # (westward)
	var mid := Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon))
	var r := float(c["r"]) * (0.5 + 0.5 * strong)
	return {"mid": mid, "r": r, "strong": strong, "eye": r * CYCLONE_EYE, "spin": north, "angle": fposmod(age * CYCLONE_TURN, TAU), "p": p}


## The spiral's rain bands at `x` (0 the middle .. 1 its edge), `theta` round it (anticlockwise from its east,
## seen from above), turned `angle`, spinning `spin`: 0 a gap .. 1 a band. (clouds.gdshader's cyclone(): the same.)
static func band(x: float, theta: float, angle: float, spin: float) -> float:
	var ph := CYCLONE_ARMS * (spin * theta + CYCLONE_TWIST * log(maxf(x, 0.02)) - angle)
	return smoothstep(-0.25, 0.55, cos(ph))


## The cyclone `cy` (cyclone()) over `d` (unit, planet-local): {inside 0..1 (how far into it), eye 0..1 (in its
## eye), cover, precip, storm, wind 0..1 (1: the eyewall's), wind_dir (unit, planet-local - round it and in)} - {} outside it.
static func cyclone_at(cy: Dictionary, d: Vector3) -> Dictionary:
	if cy.is_empty():
		return {}
	var mid: Vector3 = cy["mid"]
	var a := acos(clampf(d.dot(mid), -1.0, 1.0))
	var r := float(cy["r"])
	var x := a / r
	if x >= 1.08:
		return {}
	var strong := float(cy["strong"])
	var e := CYCLONE_EYE
	var e1 := (Vector3.UP if absf(mid.y) < 0.99 else Vector3.RIGHT).cross(mid).normalized()
	var e2 := mid.cross(e1)
	var theta := atan2(d.dot(e2), d.dot(e1))
	var spin := float(cy["spin"])
	var inside := (1.0 - smoothstep(0.82, 1.06, x)) * minf(1.0, strong * 1.6)
	var eye := (1.0 - smoothstep(e * 0.7, e * 1.2, x)) * smoothstep(0.25, 0.6, strong)
	var b := band(x, theta, float(cy["angle"]), spin)
	var core := 1.0 - smoothstep(0.2, 0.42, x)   # (the dense overcast round the eye)
	var arms := b * (1.0 - smoothstep(0.55, 1.0, x))
	var cover := maxf(core, arms) * inside * (1.0 - eye)
	var wall := smoothstep(e * 0.9, e * 1.5, x) * (1.0 - smoothstep(e * 1.5, 0.4, x))   # (the eyewall's torrent, easing outward)
	var precip := maxf(wall, arms * 0.8) * inside * (1.0 - eye)
	var wind := inside * (1.0 - eye) * pow(clampf(e * 1.5 / maxf(x, e * 1.5), 0.0, 1.0), 0.6)
	var round_it := mid.cross(d)
	var wind_dir := Vector3.ZERO
	if round_it.length() > 0.0001:
		var inward := (mid - d * mid.dot(d)).normalized()
		wind_dir = (round_it.normalized() * spin * 0.92 + inward * 0.38).normalized()
	return {"inside": inside, "eye": eye, "cover": cover, "precip": precip, "storm": precip * smoothstep(0.25, 0.6, strong),
		"wind": wind, "wind_dir": wind_dir, "x": x}


## The next time from `t0` (within `span` s) the world has a cyclone of at least strength `k` - -1: none. (Tests, pictures.)
static func next_cyclone(w: PlanetWeather, t0: float, k := 0.9, span := 60000.0, step := 20.0) -> float:
	var t := t0
	while t < t0 + span:
		var cy := cyclone(w, t)
		if not cy.is_empty() and float(cy["strong"]) >= k:
			return t
		t += step
	return -1.0
