class_name PlanetWeather
extends RefCounted
## A world's weather (the 3D game): local, not global - weather systems (cells)
## each over its own part of the world, drifting round it on its own path at its
## own pace, growing, raining (or snowing, or ash falling) and dying away in
## their own time, then coming back elsewhere on their path. A pure function of
## the world's seed and the galaxy's clock (Galaxy.time): the same storm in the
## same place for anyone, after a save too. Read by the clouds (thick and dark
## under a cell), the ground (wet, muddy, snow lying - the last of it lingering
## after the cell's gone on), the rain / snow / ash round you and the storms'
## lightning (CosmosWeatherFx), and the HUD's readout: the weather, the
## temperature, the radioactivity where you are.
## Its great storms (WeatherStorms - as deterministic): twisters under its storm
## cells, and on some worlds a cyclone - the last of its cells, a spiral of rain
## bands round a calm eye. A world without air has no weather but the star's: a
## solar storm (SolarStorm) reaching the ground on its sunlit side.

const CELLS := 8                # (the shaders' arrays)
const LIFE := 0.66              # of its period: how long a cell is there - then what it left on the ground fades
const KINDS := ["clear", "cloudy", "rain", "storm", "snow", "blizzard", "ash", "ash storm",
	"twister", "cyclone", "cyclone eye", "flare warning", "solar storm", "solar shadow"]

var kind := "none"              # what falls: "rain" (snow where it's cold), "snow", "ash", "none" (no air)
var type := "moon"
var air := false
var radius := 1000.0
var cells: Array = []           # [{home, axis, w (rad/s), r (rad), period (s), offset, storm}]
var base_temp := 15.0
var base_rad := 0.15            # µSv/h
var shape: PlanetShape
var seed := 1                   # (the world's: its storms' - WeatherStorms)
var cyc_i := -1                 # (its cyclone's cell - the last of `cells`; -1: a world without one)
var solar_seed := 0             # (its star's storms - SolarStorm: its system's seed)
var star := "yellow"            # (its star's kind)
## (Tests, pictures: storms put in place of the clock's - {"twisters": [WeatherStorms.twisters' records], "cyclone": {WeatherStorms.cyclone's}}.)
var forced := {}
var _tw_t := -INF               # (the twisters at the time last asked: asked again within a look)
var _tw: Array = []


## The weather of a world (its record, its shape): nothing on a world without air.
static func of(rec: Dictionary, sh: PlanetShape, has_air: bool) -> PlanetWeather:
	var w := PlanetWeather.new()
	w.shape = sh
	w.radius = sh.radius
	w.type = str(rec.get("type", "moon"))
	w.air = has_air and sh.kind == "rocky"
	w.seed = int(rec.get("seed", 1))
	var sys := str(rec.get("system", Galaxy.current_system))
	w.solar_seed = SolarStorm.seed_of(sys)
	w.star = SolarStorm.star_of(sys)
	match w.type:
		"ocean":
			w.base_temp = 17.0
			w.base_rad = 0.12
		"ice":
			w.base_temp = -16.0
			w.base_rad = 0.18
		"volcanic":
			w.base_temp = 46.0
			w.base_rad = 0.65
		"gas_giant":
			w.base_temp = -120.0
			w.base_rad = 2.0
		_:
			w.base_temp = 10.0
			w.base_rad = 30.0   # (an airless moon: the star's and the sky's rays, unshielded)
	if not w.air:
		return w
	w.kind = "ash" if w.type == "volcanic" else ("snow" if w.type == "ice" else "rain")
	var rng := RandomNumberGenerator.new()
	rng.seed = int(rec.get("seed", 1)) * 101 + 7
	var n: int = {"ocean": 7, "ice": 6, "volcanic": 5}.get(w.type, 5)
	for i in n:
		var home := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		var axis := home.cross(Vector3(rng.randfn(), rng.randfn(), rng.randfn())).normalized()
		var r_m := rng.randf_range(0.33, 0.48) * w.radius   # (its reach, m: wide enough that under it the clouds you see are its own)
		var speed := rng.randf_range(0.8, 2.2)   # m/s across the ground
		w.cells.append({"home": home, "axis": axis, "w": speed / w.radius, "r": r_m / w.radius,
			"period": rng.randf_range(700.0, 1300.0), "offset": rng.randf(), "storm": rng.randf() < 0.45})
	if rng.randf() < (1.0 if w.type == "ocean" else 0.6):   # (a cyclone's slot: every sea world's, most others' - after the cells' own numbers, theirs unchanged)
		w.cyc_i = w.cells.size()
		w.cells.append(WeatherStorms.cyclone_slot(w, rng))
	return w


## Its twisters at time `t` (WeatherStorms.twisters).
func twisters(t: float) -> Array:
	if forced.has("twisters"):
		return forced["twisters"]
	if t != _tw_t:
		_tw_t = t
		_tw = WeatherStorms.twisters(self, t)
	return _tw


## Its cyclone at time `t` (WeatherStorms.cyclone) - {} none now.
func cyclone(t: float) -> Dictionary:
	if forced.has("cyclone"):
		return forced["cyclone"]
	return WeatherStorms.cyclone(self, t)


## Its star's storm at time `t` (SolarStorm.at).
func flare(t: float) -> Dictionary:
	return SolarStorm.at(solar_seed, t, star)


## Cell `i` at time `t`: [its middle (unit), its reach (rad), how strong (0..1: building,
## raining, dying away), how wet it's left the ground under it, how much snow lies there].
func cell(i: int, t: float) -> Array:
	var c: Dictionary = cells[i]
	if i == cyc_i:   # (the cyclone: its place, its reach - what it leaves on the ground as a cell's)
		var cy := cyclone(t)
		if cy.is_empty():
			return [Vector3.UP, 0.0, 0.0, 0.0, 0.0]
		var sk: float = cy["strong"]
		return [cy["mid"], float(cy["r"]) * 0.8, sk, smoothstep(0.1, 0.5, sk), smoothstep(0.2, 0.7, sk)]
	var dir: Vector3 = (c["home"] as Vector3).rotated(c["axis"], fposmod(float(c["w"]) * t, TAU))
	var p := fposmod(t / float(c["period"]) + float(c["offset"]), 1.0)
	# (its life: 0 - LIFE there, strongest through its middle; after it, what it left on the ground fading)
	var strong := pow(sin(PI * clampf(p / LIFE, 0.0, 1.0)), 1.3) if p < LIFE else 0.0
	var wet := smoothstep(0.05, 0.22, p) if p < LIFE else 1.0 - smoothstep(LIFE, 0.9, p)
	var snow := smoothstep(0.1, 0.4, p) if p < LIFE else 1.0 - smoothstep(LIFE + 0.04, 0.99, p)
	return [dir, float(c["r"]) * (0.6 + 0.4 * strong + 0.2 * wet), strong, wet, snow]


## The temperature (°C) at `d` (unit, planet-local) - its latitude, its height, the sun
## over it (`sun`: the way to the star), the weather over it (`cover`, `precip` 0..1).
func temperature(d: Vector3, sun: Vector3, cover := 0.0, precip := 0.0) -> float:
	var h := shape.height(d) if shape else 0.0
	var e := d.dot(sun)
	if not air:   # (no air: blazing in the sun, bitter out of it)
		return base_temp + (110.0 * maxf(e, 0.0) - 150.0 * (1.0 - maxf(e, 0.0)) * smoothstep(0.0, 0.3, -e + 0.2))
	var t := base_temp - 26.0 * pow(absf(d.y), 1.5) - maxf(h, 0.0) * 0.022
	t += 7.0 * clampf(e, -1.0, 1.0) * (1.0 - 0.6 * cover)
	return t - 5.0 * precip


## The radioactivity (µSv/h) at `d`: the world's own, the sky's - more high up and in the sun where the air's thin;
## in a solar storm of strength `solar` (0..1: the star's): on the open ground of a world without air hundreds of
## times more by day, under air a little more.
func radiation(d: Vector3, sun: Vector3, solar := 0.0) -> float:
	var h := shape.height(d) if shape else 0.0
	var e := maxf(d.dot(sun), 0.0)
	if not air:
		return base_rad * (0.6 + 0.8 * e) * (1.0 + SolarStorm.RAD_K * SolarStorm.exposure(solar, d, sun))
	return base_rad * (1.0 + maxf(h, 0.0) / 600.0) * (0.9 + 0.2 * e) * (1.0 + 4.0 * solar * e)


## The weather at `d` (unit, planet-local) at time `t`, the sun towards `sun`:
## {cover 0..1, precip 0..1, storm 0..1, wet, snow (lying), state (KINDS), temp °C, rad µSv/h, falls ("rain", "snow", "ash"),
## wind 0..1 (a cyclone's: 1 at its eyewall), wind_dir (unit, planet-local; zero: none), cyclone 0..1 (how far into one),
## eye 0..1 (in its eye), twister (the nearest: WeatherStorms.twisters' record + dist m - {} none), solar 0..1 (a solar
## storm on this ground - a world without air, its day side), flare (the star's: SolarStorm.at)}.
func at(d: Vector3, t: float, sun: Vector3) -> Dictionary:
	var cover := 0.0
	var precip := 0.0
	var storm := 0.0
	var wet := 0.0
	var snow_lying := 0.0
	var cold_at := 0.0
	for i in cells.size():
		var s := cell(i, t)
		if float(s[1]) <= 0.0:
			continue
		var k := _reach(d, s[0], s[1])
		if k <= 0.0:
			continue
		var strong: float = s[2]
		if i == cyc_i:   # (the cyclone: its sky and rain its spiral's, below - here what it's left on the ground)
			wet = maxf(wet, k * float(s[3]))
			snow_lying = maxf(snow_lying, k * float(s[4]))
			continue
		cover = maxf(cover, k * (0.35 + 0.65 * strong))
		var fall := k * smoothstep(0.25, 0.6, strong)
		precip = maxf(precip, fall)
		if cells[i]["storm"]:
			storm = maxf(storm, fall * smoothstep(0.6, 0.9, strong))
		wet = maxf(wet, _reach(d, s[0], float(s[1]) * 1.25) * float(s[3]))
		snow_lying = maxf(snow_lying, _reach(d, s[0], float(s[1]) * 1.2) * float(s[4]))
	# (the cyclone over here: its bands' rain, its wind rising to the eyewall, the eye's calm)
	var cy := WeatherStorms.cyclone_at(cyclone(t), d) if cyc_i >= 0 or forced.has("cyclone") else {}
	var wind := 0.0
	var wind_dir := Vector3.ZERO
	var in_cyc := 0.0
	var eye := 0.0
	if not cy.is_empty():
		in_cyc = cy["inside"]
		eye = cy["eye"]
		wind = cy["wind"]
		wind_dir = cy["wind_dir"]
		cover = maxf(cover, float(cy["cover"])) * (1.0 - eye)
		precip = maxf(precip, float(cy["precip"])) * (1.0 - eye)
		storm = maxf(storm, float(cy["storm"])) * (1.0 - eye)
	# (a twister near: the rain held off round it - its rain-free base)
	var tw := WeatherStorms.nearest(self, twisters(t), d) if air else {}
	if not tw.is_empty():
		if float(tw["dist"]) > 2500.0:
			tw = {}
		else:
			precip *= lerpf(1.0, smoothstep(WeatherStorms.TWISTER_DRY * 0.25, WeatherStorms.TWISTER_DRY, float(tw["dist"])), minf(1.0, float(tw["k"]) * 2.0))
	var fl := flare(t)
	var solar := SolarStorm.exposure(float(fl["k"]), d, sun) if not air else 0.0
	var temp := temperature(d, sun, cover, precip)
	var falls := kind
	if kind == "rain" and temp < 0.5:
		falls = "snow"
	elif kind == "snow" and temp > 2.0:
		falls = "rain"
	if falls != "snow":
		snow_lying *= clampf(1.0 - temp / 4.0, 0.0, 1.0)   # (melted where it's warm)
	if falls == "snow" or kind == "ash":
		wet *= 0.3
	var state := "clear"
	if not air:
		if solar > 0.04:
			state = "solar storm"
		elif float(fl["k"]) > 0.04:
			state = "solar shadow"   # (the storm on, the world itself between you and the star)
		elif str(fl["phase"]) == "warning":
			state = "flare warning"
	elif not tw.is_empty() and float(tw["dist"]) < WeatherStorms.TWISTER_NEAR and float(tw["k"]) > 0.1:
		state = "twister"
	elif eye > 0.5:
		state = "cyclone eye"
	elif in_cyc > 0.3 and (precip > 0.08 or wind > 0.2):
		state = "cyclone"
	elif precip > 0.08:
		match falls:
			"snow": state = "blizzard" if storm > 0.3 else "snow"
			"ash": state = "ash storm" if storm > 0.3 else "ash"
			_: state = "storm" if storm > 0.3 else "rain"
	elif cover > 0.35:
		state = "cloudy"
	var bz := breeze(d, t, cover, precip, storm, wind, wind_dir)
	return {"air_wind": bz[0], "air_dir": bz[1], "cover": cover, "precip": precip, "storm": storm, "wet": wet, "snow": snow_lying, "state": state,
		"temp": temp, "rad": radiation(d, sun, float(fl["k"])), "falls": falls,
		"wind": wind, "wind_dir": wind_dir, "cyclone": in_cyc, "eye": eye, "twister": tw, "solar": solar, "flare": fl}


## The wind on the ground at `d` (unit, planet-local) at time `t`: [strength 0..1 (1 a gale - AIR_GALE m/s), the way
## it blows (unit, planet-local, along the ground)]. A breeze rising and dropping over the hours (calm spells, a fresh
## afternoon) and turning slowly, stronger under cloud and rain and in a storm; a cyclone's own where it's stronger.
## None on a world without air. (The trees sway with it - CosmosWeatherFx; the HUD shows it.)
const AIR_GALE := 24.0
func breeze(d: Vector3, t: float, cover: float, precip: float, storm: float, cyc := 0.0, cyc_dir := Vector3.ZERO) -> Array:
	if not air:
		return [0.0, Vector3.ZERO]
	var ph := float(seed % 997) * 0.37
	var b := 0.5 + 0.5 * (0.55 * sin(t * 0.00071 + ph + d.x * 2.3) + 0.3 * sin(t * 0.0023 + ph * 1.7 + d.z * 3.1) + 0.15 * sin(t * 0.0061 + d.y * 4.7))
	var k := clampf(b * b * 0.55 + cover * 0.1 + precip * 0.15 + storm * 0.6, 0.0, 1.0)
	var north := Vector3.UP - d * d.y
	north = north.normalized() if north.length() > 0.01 else Vector3.FORWARD
	var east := north.cross(d)
	var a := ph * 2.0 + t * 0.00013 + 0.8 * sin(t * 0.0009 + ph) + d.x * 0.6
	var dir := (north * cos(a) + east * sin(a)).normalized()
	if cyc > k and cyc_dir != Vector3.ZERO:
		return [cyc, cyc_dir]
	return [k, dir]


## (0 outside the cell's reach, 1 well inside: soft edged.)
static func _reach(d: Vector3, mid: Vector3, r: float) -> float:
	var a := acos(clampf(d.dot(mid), -1.0, 1.0))
	return 1.0 - smoothstep(r * 0.45, r, a)


## The cells for the shaders at time `t`: [[Vector4 (middle, reach)...], [Vector4 (strength,
## wet, snow lying, storm)...]] - CELLS of each (the rest empty).
func shader_cells(t: float, sun: Vector3) -> Array:
	var a := PackedVector4Array()   # (a shader's vec4[])
	var b := PackedVector4Array()
	for i in CELLS:
		if i < cells.size():
			var s := cell(i, t)
			var mid: Vector3 = s[0]
			var temp := temperature(mid, sun)
			var cold := (kind == "snow" and temp < 2.0) or (kind == "rain" and temp < 0.5)
			var snow: float = float(s[4]) if cold else 0.0   # (snow lies only where it's cold enough to fall as snow)
			var wet: float = float(s[3]) * (0.3 if kind == "ash" else 1.0)
			a.append(Vector4(mid.x, mid.y, mid.z, float(s[1])))
			b.append(Vector4(float(s[2]), wet, snow, 2.0 if i == cyc_i else (1.0 if cells[i]["storm"] else 0.0)))   # (2: the cyclone - its clouds its spiral's, cyclone_uniforms)
		else:
			a.append(Vector4(0, 1, 0, 0))
			b.append(Vector4.ZERO)
	return [a, b]


## The cyclone for the clouds' shader at time `t`: [Vector4 (middle, reach in radians - 0: none), Vector4 (strength,
## how far its spiral's turned, its eye's radius in radians, its spin)].
func cyclone_uniforms(t: float) -> Array:
	var cy := cyclone(t)
	if cy.is_empty():
		return [Vector4(0, 1, 0, 0), Vector4.ZERO]
	var mid: Vector3 = cy["mid"]
	return [Vector4(mid.x, mid.y, mid.z, float(cy["r"])), Vector4(float(cy["strong"]), float(cy["angle"]), float(cy["eye"]), float(cy["spin"]))]


## The twisters for the clouds' shader at time `t` (the dark turning cloud over each), the nearest `near` (unit)
## first: TWISTERS of Vector4 (where: unit, how strong).
const TWISTERS := 2


func twister_uniforms(t: float, near: Vector3) -> PackedVector4Array:
	var out := PackedVector4Array()
	var list := twisters(t).duplicate()
	list.sort_custom(func(a, b): return near.dot(a["dir"]) > near.dot(b["dir"]))
	for i in TWISTERS:
		if i < list.size():
			var d: Vector3 = list[i]["dir"]
			out.append(Vector4(d.x, d.y, d.z, float(list[i]["k"])))
		else:
			out.append(Vector4(0, 1, 0, 0))
	return out
