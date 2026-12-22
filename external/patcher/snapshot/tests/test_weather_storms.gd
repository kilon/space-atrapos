extends TestCase
## The great storms (WeatherStorms, SolarStorm, CosmosStorms): twisters under the
## storm cells of worlds with air, cyclones, the star's solar storms on worlds
## without air - all of them the clock's (deterministic, nothing saved), the
## solar storm's burn only on whoever's out in it.

var _old_system := ""


func setup() -> void:
	_old_system = Galaxy.current_system
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)
	Cosmos.arrive_from = ""
	SolarStorm.forced = {}


func teardown() -> void:
	Galaxy.current_system = _old_system
	Cosmos.arrive_from = ""
	SolarStorm.forced = {}


## The home system's worlds' weather: [[record, PlanetWeather]...].
func _worlds() -> Array:
	var out: Array = []
	for rec: Dictionary in Cosmos.planet_records(Galaxy.HOME):
		var sh := PlanetShape.of(rec, false)
		var air := sh.kind == "rocky" and float(sh.look.get("atmo_strength", 0.5)) > 0.3
		out.append([rec, PlanetWeather.of(rec, sh, air)])
	return out


func _with_air() -> Array:
	return _worlds().filter(func(x): return (x[1] as PlanetWeather).air)


func _airless_rocky() -> Array:
	return _worlds().filter(func(x): return not (x[1] as PlanetWeather).air and (x[1] as PlanetWeather).shape.kind == "rocky")


func test_storms_are_deterministic() -> void:
	for x in _worlds():
		var rec: Dictionary = x[0]
		var a: PlanetWeather = x[1]
		var b := PlanetWeather.of(rec, a.shape, a.air)
		for t in [0.0, 777.0, 4321.5, 25000.0, 90061.0]:
			check(str(a.twisters(t)) == str(b.twisters(t)), "%s at %d s: the same twisters" % [rec.get("name"), t])
			check(str(a.cyclone(t)) == str(b.cyclone(t)), "%s at %d s: the same cyclone" % [rec.get("name"), t])
			var d := Vector3(0.3, 0.5, 0.8).normalized()
			check(str(a.at(d, t, Vector3.RIGHT)) == str(b.at(d, t, Vector3.RIGHT)), "%s at %d s: the same weather" % [rec.get("name"), t])
	var seed := SolarStorm.seed_of(Galaxy.HOME)
	check(seed == SolarStorm.seed_of(Galaxy.HOME), "a system's seed: its id's")
	var phases := {}
	for i in 4000:
		var t := i * 25.0
		var f := SolarStorm.at(seed, t, "yellow")
		if i % 400 == 0:
			check(str(f) == str(SolarStorm.at(seed, t, "yellow")), "the star's weather at %d s: the same" % t)
		phases[f["phase"]] = int(phases.get(f["phase"], 0)) + 1
	for p in SolarStorm.PHASES:
		check(phases.has(p), "over a day: the star's weather is %s at times" % p)
	check(int(phases["quiet"]) > int(phases["storm"]), "quiet most of the time")


func test_twisters_only_under_storms_and_only_with_air() -> void:
	var seen := 0
	for x in _with_air():
		var w: PlanetWeather = x[1]
		for i in 300:
			var t := i * 37.0
			for tw: Dictionary in w.twisters(t):
				seen += 1
				var ci: int = tw["cell"]
				var c: Dictionary = w.cells[ci]
				check(c["storm"] and not c.get("cyclone", false), "a twister's cell is a storm cell")
				var s := w.cell(ci, t)
				check(float(s[2]) > 0.6, "its cell storming now (%.2f)" % float(s[2]))
				var a := acos(clampf((tw["dir"] as Vector3).dot(s[0]), -1.0, 1.0))
				check(a < float(s[1]), "under its cell (%.3f rad of %.3f)" % [a, float(s[1])])
				check(float(tw["k"]) > 0.0 and float(tw["k"]) <= 1.0, "its strength 0..1")
				check(tw["kind"] in WeatherStorms.TWISTER_KINDS, "a kind of twister: %s" % tw["kind"])
	check(seen > 0, "the worlds with air have twisters at times")
	for x in _airless_rocky() + _worlds().filter(func(y): return (y[1] as PlanetWeather).shape.kind != "rocky"):
		var w: PlanetWeather = x[1]
		var none := true
		for i in 200:
			none = none and w.twisters(i * 53.0).is_empty()
		check(none, "no twister on %s: no air" % x[0].get("name"))
		check(w.cyc_i < 0 and w.cyclone(1000.0).is_empty(), "no cyclone on %s" % x[0].get("name"))


func test_cyclone_has_an_eye_and_wind() -> void:
	var found := false
	for x in _with_air():
		var w: PlanetWeather = x[1]
		if w.cyc_i < 0:
			continue
		var t := WeatherStorms.next_cyclone(w, 0.0, 0.8)
		if t < 0.0:
			continue
		found = true
		var cy := w.cyclone(t)
		var mid: Vector3 = cy["mid"]
		check(absf(asin(mid.y)) < 1.0, "a cyclone in the low and middle latitudes")
		var sun := mid   # (noon over it)
		var eye := w.at(mid, t, sun)
		check(str(eye["state"]) == "cyclone eye" and float(eye["precip"]) < 0.05 and float(eye["wind"]) < 0.1, "its eye: calm and clear (%s)" % str(eye["state"]))
		var side := (Vector3.UP if absf(mid.y) < 0.9 else Vector3.RIGHT).cross(mid).normalized()
		var wall := mid.rotated(side, float(cy["r"]) * WeatherStorms.CYCLONE_EYE * 1.6)
		var ww := w.at(wall, t, sun)
		check(float(ww["wind"]) > 0.6 and float(ww["precip"]) > 0.5, "its eyewall: wind %.2f, rain %.2f" % [float(ww["wind"]), float(ww["precip"])])
		check(str(ww["state"]) in ["cyclone", "twister"], "the readout: a cyclone (%s)" % str(ww["state"]))
		var out := mid.rotated(side, float(cy["r"]) * 1.3)
		check(float(w.at(out, t, sun)["wind"]) == 0.0, "outside it: no cyclone's wind")
		# (the clouds' shader gets it)
		var u: Array = w.cyclone_uniforms(t)
		check((u[0] as Vector4).w > 0.0 and (u[1] as Vector4).x > 0.7, "its spiral sent to the clouds")
	check(found, "the worlds with air have cyclones at times")


## Mist, hail, the gust front and the rainbow: in their bounds, only with air, each where it belongs, and seen at all.
func test_weather_between_the_rains() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var sun := Vector3(1, 0.1, 0).normalized()
	var most := {"mist": 0.0, "hail": 0.0, "bow": 0.0, "front": 0.0}
	var bad := 0
	for x in _worlds():
		var w: PlanetWeather = x[1]
		for i in 700:
			var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
			var t := rng.randf() * 90000.0
			var n: Dictionary = (load("res://scripts/world/space/weather_between.gd") as GDScript).call("add", w, d, t, sun, w.at(d, t, sun))
			for k: String in most:
				var v := float(n[k])
				if not (v >= 0.0 and v <= 1.0) or (v > 0.0 and not w.air):
					bad += 1
				most[k] = maxf(most[k], v)
			if float(n["bow"]) > 0.0 and (d.dot(sun) <= 0.0 or d.dot(sun) > 0.67):
				bad += 1
			if float(n["hail"]) > 0.0 and float(n["storm"]) < 0.6:
				bad += 1
			if not (float(n["air_wind"]) >= 0.0 and float(n["air_wind"]) <= 1.0):
				bad += 1
	check_eq(bad, 0, "mist, hail, front and rainbow within bounds, where they belong")
	for k: String in ["mist", "bow", "front"]:
		check(float(most[k]) > 0.3, "%s comes somewhere, some time (%.2f)" % [k, most[k]])


func test_cells_fit_the_shaders() -> void:
	for x in _worlds():
		var w: PlanetWeather = x[1]
		check(w.cells.size() <= PlanetWeather.CELLS, "%s: %d cells (the shaders take %d)" % [x[0].get("name"), w.cells.size(), PlanetWeather.CELLS])
		var sc := w.shader_cells(1234.0, Vector3.RIGHT)
		check((sc[0] as PackedVector4Array).size() == PlanetWeather.CELLS and (sc[1] as PackedVector4Array).size() == PlanetWeather.CELLS, "the arrays as the shaders' (8)")
		check(w.twister_uniforms(1234.0, Vector3.UP).size() == PlanetWeather.TWISTERS, "the twisters' array as the clouds'")
	for x in _with_air():
		var w: PlanetWeather = x[1]
		check(w.cyc_i < 0 or w.cyc_i == w.cells.size() - 1, "the cyclone's slot: the last cell")


func test_solar_storm_only_without_air() -> void:
	SolarStorm.forced = {"phase": "storm", "k": 1.0, "eta": -1.0, "left": 100.0}
	var sun := Vector3.RIGHT
	for x in _airless_rocky():
		var w: PlanetWeather = x[1]
		var day := w.at(sun, 50.0, sun)
		check(str(day["state"]) == "solar storm" and float(day["solar"]) > 0.9, "%s by day: the solar storm reaches the ground" % x[0].get("name"))
		var night := w.at(-sun, 50.0, sun)
		check(float(night["solar"]) == 0.0 and str(night["state"]) == "solar shadow", "on the night side: the world between you and it")
		check(float(day["rad"]) > 100.0 * float(night["rad"]) / 1.0 or float(day["rad"]) > 1000.0, "the radioactivity climbing (%.0f µSv/h)" % float(day["rad"]))
	for x in _with_air():
		var w: PlanetWeather = x[1]
		var a := w.at(sun, 50.0, sun)
		check(float(a["solar"]) == 0.0 and not str(a["state"]).begins_with("solar"), "%s: its air stops it" % x[0].get("name"))
	SolarStorm.forced = {"phase": "warning", "k": 0.0, "eta": 40.0, "left": 0.0}
	for x in _airless_rocky():
		check(str((x[1] as PlanetWeather).at(sun, 50.0, sun)["state"]) == "flare warning", "the warning before it arrives")
	SolarStorm.forced = {}
	# Gear takes its share off; capped.
	check(SolarStorm.protection({"resist_radiation": 0.1}) == 0.1, "a lead lining: a tenth off")
	check(SolarStorm.protection({"resist_radiation": 5.0}) == Gear.RESIST_CAP, "capped")
	check(SolarStorm.in_space(1.0, 100.0, 100.0) == 1.0 and SolarStorm.in_space(1.0, 100.0 * (SolarStorm.SPACE_REACH + 2.0), 100.0) == 0.0, "in space: near the star only")


# --- In the game: the burn, the shelter, the twister's pull -------------------------------

func _cosmos(sid := "atrapos") -> Cosmos:
	Galaxy.current_system = sid
	var c: Cosmos = load(Cosmos.SCENE).instantiate()
	tree.root.add_child(c)
	var t0 := Time.get_ticks_msec()
	while not c.build_settled() and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
	return c


func _on_foot(c: Cosmos) -> CosmosWalker:
	var i := 0
	for k in c.planets.size():
		if (c.planets[k] as CosmosPlanet).shape.sea == 1:
			i = k
	c.warp_to(i, 40.0, 0.0, 0.0, c.land_up(i))
	c.land()
	for k in 200:
		c.ship._process(1.0 / 30.0)
	c.disembark()
	return c.walker


func test_solar_burn_only_when_exposed() -> void:
	var c := await _cosmos()
	var w := _on_foot(c)
	await tree.process_frame
	var airless: CosmosPlanet = null
	for p: CosmosPlanet in c.planets:
		if p.weather != null and not p.weather.air and p.shape.kind == "rocky":
			airless = p
	check(airless != null, "the home system has a world without air")
	if airless == null:
		c.queue_free()
		return
	var fx: CosmosWeatherFx = c.weather_fx
	var st := fx.storms
	SolarStorm.forced = {"phase": "storm", "k": 1.0, "eta": -1.0, "left": 100.0}
	fx.process_mode = Node.PROCESS_MODE_DISABLED   # (its weather as set here)
	st.process_mode = Node.PROCESS_MODE_DISABLED
	w.process_mode = Node.PROCESS_MODE_DISABLED
	fx.planet = airless
	fx.now = {"solar": 1.0, "state": "solar storm", "alt": 0.0, "flare": SolarStorm.forced}
	fx.covered = false
	var before := w.hp + w.shield
	for k in 30:
		st._process(1.0 / 30.0)
	check(st.burning(), "out in it: it burns")
	check(w.hp + w.shield < before - 2.0, "out in it for a second: hurt (%.1f -> %.1f)" % [before, w.hp + w.shield])
	fx.covered = true   # (aboard, indoors, under the ground)
	var mid := w.hp + w.shield
	for k in 30:
		st._process(1.0 / 30.0)
	check(not st.burning() and w.hp + w.shield == mid, "sheltered: nothing")
	fx.covered = false
	fx.now["solar"] = 0.0   # (the night side)
	for k in 30:
		st._process(1.0 / 30.0)
	check(w.hp + w.shield == mid, "on the night side: nothing")
	SolarStorm.forced = {}
	c.queue_free()


func test_twister_pulls_and_hurts() -> void:
	var c := await _cosmos()
	var w := _on_foot(c)
	await tree.process_frame
	var pl: CosmosPlanet = w.planet
	check(pl.weather != null and pl.weather.air, "on a world with air")
	var fx: CosmosWeatherFx = c.weather_fx
	var st := fx.storms
	fx.process_mode = Node.PROCESS_MODE_DISABLED
	st.process_mode = Node.PROCESS_MODE_DISABLED
	w.process_mode = Node.PROCESS_MODE_DISABLED
	var d := pl.to_local(w.global_position).normalized()
	var side := (Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).cross(d).normalized()
	var at := d.rotated(side, 60.0 / pl.radius)   # (60 m off)
	var tw := {"id": 1, "dir": at, "k": 1.0, "r0": 15.0, "kind": "twister", "cell": 0, "spin": 1.0, "age": 60.0, "life": 200.0, "move": Vector3.ZERO}
	pl.weather.forced = {"twisters": [tw]}
	fx.planet = pl
	var near := tw.duplicate()
	near["dist"] = 60.0
	fx.now = {"twister": near, "state": "twister", "alt": 0.0, "wind": 0.0}
	fx.covered = false
	st._process(1.0 / 30.0)
	var foot := pl.to_global(at * pl.radius)
	var to_it := (foot - w.global_position)
	to_it -= w.up() * to_it.dot(w.up())
	check(w.wind.length() > 1.0 and w.wind.dot(to_it.normalized()) > 0.0, "near it: its wind pulls you in (%.1f m/s)" % w.wind.length())
	check(not st._tw.is_empty(), "drawn on its world")
	# Inside it: hurt.
	w.global_position = pl.to_global(at * (pl.radius + pl.shape.surface(at) + 1.0))
	near["dist"] = 0.0
	var before := w.hp + w.shield
	for k in 40:
		st._process(1.0 / 30.0)
	check(st.in_twister and w.hp + w.shield < before, "inside it: lifted and hurt (%.1f -> %.1f)" % [before, w.hp + w.shield])
	fx.covered = true
	w.wind = Vector3.ONE
	st._process(1.0 / 30.0)
	check(w.wind == Vector3.ZERO, "sheltered: no wind on you")
	pl.weather.forced = {}
	c.queue_free()


func test_nothing_new_saved() -> void:
	var c := await _cosmos()
	var data := JSON.stringify(c.get_save_data())
	for word in ["twister", "cyclone", "solar"]:
		check(not data.contains('"%s' % word), "the save holds no %s: the clock's" % word)
	c.queue_free()
