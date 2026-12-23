class_name CosmosStorms
extends Node3D
## The great storms round you (the 3D game; CosmosWeatherFx's child - it reads
## the weather where you are, `fx.now`):
## - Twisters (PlanetWeather.twisters): the nearest ones drawn on their world
##   (TwisterLook: the funnel from the cloud base to the ground, what it carries),
##   their roar, their wind pulling you and your ship in and round, and inside the
##   funnel: lifted, hurt, thrown out.
## - A cyclone's wind (the weather's `wind`): pushing you on foot, buffeting the
##   ship low in it; its spiral turned in the clouds every frame.
## - A solar storm (SolarStorm) on a world without air, and in open space near
##   the star: the sky's look (SolarStormLook), the warnings, and its burn - on
##   you on foot unless something's between you and the sky (CosmosWeatherFx.
##   covered: aboard, indoors, under the ground) or the world itself is (its
##   night side); on your ship flying in it, its shields first.
## Nothing here is saved: all of it is the clock's (Galaxy.time).

const SHOWN := 2                # twisters drawn at once (the nearest)
const SEEN := 9000.0            # m: further than this none is drawn
const PULL_REACH := 13.0        # funnel radii: within this its wind takes hold of you
const PULL := 9.5               # m/s: its wind at the funnel's wall (you run at 8)
const LIFT := 26.0              # m/s2 up, inside it
const LIFT_TOP := 18.0          # m over the ground: as high as it carries you
const THROW_S := 4.0            # s inside before it throws you out
const TWISTER_DPS := 16.0       # health a second inside the funnel (the shield first)
const TWISTER_SHIP_DPS := 30.0  # ... off a ship flying through it
const SHIP_PULL := 45.0         # m/s2: a ship flying low by one, at the funnel's wall
const HURT_S := 0.5             # s between its hits
const CYCLONE_PUSH := 5.0       # m/s at the eyewall (you walk at 3.4, run at 8)
const GALE_FELT := 0.4         # the cyclone's wind (0..1) from which it pushes you on foot
const CYCLONE_SHIP := 7.0       # m/s2: a ship low in it, at the eyewall

var fx: CosmosWeatherFx
var solar := 0.0                # the solar storm where you are 0..1 (sheltered or not)
var exposure := 0.0             # ... and on you: 0 sheltered (what burns)
var in_twister := false         # (inside a funnel now)
var _tw := {}                   # twister id -> its node (TwisterLook's) on its world
var _tw_planet: CosmosPlanet
var _hurt_t := 0.0
var _inside_t := 0.0
var _roar: AudioStreamPlayer
var _crackle: AudioStreamPlayer
var _sky: Node3D                # (SolarStormLook's)
var _phase := ""                # (the star's weather last seen: its changes are news)
var _state := ""                # (the weather's state last seen)
var _prot_t := 0.0
var _prot := 0.0                # (your gear's share off the solar storm's burn)
var _ship_prot := 0.0


func _ready() -> void:
	name = "Storms"
	process_priority = 5   # (after the weather's look where you are)


const Pace := preload("res://scripts/core/pace.gd")


func _process(delta: float) -> void:
	if fx == null or fx.cosmos == null or fx.cosmos.get("cam") == null:
		return
	delta = Pace.due(self, delta, 30.0 if _tw.is_empty() else 60.0)   # (a twister drawn: posed smoothly)
	if delta <= 0.0:
		return
	var cosmos: Node = fx.cosmos
	var cam: Camera3D = cosmos.cam
	var pl: CosmosPlanet = fx.planet
	var now: Dictionary = fx.now
	var walker: CosmosWalker = cosmos.get("walker")
	var wind := Vector3.ZERO
	in_twister = false
	if pl != null and pl.weather != null and pl.weather.air:
		pl.storms_tick(Galaxy.time, pl.to_local(cam.global_position))   # (they move: the cyclone turning, the dark cloud over a twister)
		_twisters(delta, pl, cam)
		wind = _winds(delta, pl, now)
	else:
		_clear_twisters()
	if walker and is_instance_valid(walker):
		walker.wind = wind
	_solar(delta, pl, now, cam)
	_news(now)
	_sounds(delta, pl, cam)


# --- Twisters ----------------------------------------------------------------------------

func _clear_twisters() -> void:
	for id in _tw:
		if is_instance_valid(_tw[id]):
			(_tw[id] as Node).queue_free()
	_tw.clear()
	for id in _tw_jobs:
		_tw_gone.append(_tw_jobs[id])
	_tw_jobs.clear()
	_tw_planet = null


## The world's nearest twisters drawn on it: made as they come, posed as they are now, freed as they die.
func _twisters(_delta: float, pl: CosmosPlanet, cam: Camera3D) -> void:
	if pl != _tw_planet:
		_clear_twisters()
		_tw_planet = pl
	var eye := pl.to_local(cam.global_position)
	var list: Array = pl.weather.twisters(Galaxy.time).duplicate()
	list.sort_custom(func(a, b): return eye.normalized().dot(a["dir"]) > eye.normalized().dot(b["dir"]))
	var keep := {}
	var base_node := pl.get_node_or_null("CloudsLow") as Node3D
	var base_r := base_node.scale.x if base_node else pl.radius + pl.shape.top()
	for i in mini(SHOWN, list.size()):
		var t: Dictionary = list[i]
		var d: Vector3 = t["dir"]
		var ground := pl.radius + pl.shape.surface(d)
		var foot := d * ground
		if foot.distance_to(eye) > SEEN or float(t["k"]) < 0.02:
			continue
		var id: int = t["id"]
		keep[id] = true
		var n: Node3D = _tw.get(id)
		if n == null or not is_instance_valid(n):
			n = _twister_made(id, {"kind": t["kind"], "noise": Cosmos.noise_ready()})
			if n == null:
				continue   # (being made on a worker: drawn when it's done)
			pl.add_child(n)
			_tw[id] = n
		var x := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		n.transform = Transform3D(Basis(x, d, x.cross(d)), foot)
		var move: Vector3 = t.get("move", Vector3.ZERO)
		var lean := Vector2(move.dot(x), move.dot(x.cross(d))) * -5.0   # (its top trails behind its foot)
		TwisterLook.pose(n, {"height": maxf(base_r - ground, 60.0) * 1.06, "r0": float(t["r0"]), "k": float(t["k"]), "spin": float(t["spin"]),
			"lean": lean, "sun_dir": pl.sun_dir, "sun_col": _sun_col(), "ambient": _ambient(pl, cam), "air": _air(pl)})
		# (from over the clouds: its dark cloud alone - the funnel's under it)
		n.visible = eye.length() < base_r + 40.0
	for id in _tw.keys():
		if not keep.has(id):
			if is_instance_valid(_tw[id]):
				(_tw[id] as Node).queue_free()
			_tw.erase(id)
	for id in _tw_jobs.keys():   # (one being made that's no longer wanted: freed once made)
		if not keep.has(id):
			_tw_gone.append(_tw_jobs[id])
			_tw_jobs.erase(id)
	_reap_twisters()


var _tw_jobs := {}              # twister id -> {job (Jobs), out: [its node]}: being made on a worker
var _tw_gone: Array = []        # those no longer wanted, freed once made


## Twister `id`'s look (TwisterLook.build) - made on a worker (its funnel, its motes, its debris: a frame of 30 ms
## on the main thread); null till it's done. (Headless - the tests: made at once.)
func _twister_made(id: int, params: Dictionary) -> Node3D:
	if DisplayServer.get_name() == "headless":
		return TwisterLook.build(id, params)
	var j: Variant = _tw_jobs.get(id)
	if j == null:
		var out: Array = []
		_tw_jobs[id] = {"job": Jobs.add(func(): out.append(TwisterLook.build(id, params)), true, "twister"), "out": out}
		return null
	if not Jobs.done(int(j["job"])):
		return null
	Jobs.wait(int(j["job"]))
	_tw_jobs.erase(id)
	return j["out"][0] if not (j["out"] as Array).is_empty() else null


func _exit_tree() -> void:
	for id in _tw_jobs:
		_tw_gone.append(_tw_jobs[id])
	_tw_jobs.clear()
	for j: Dictionary in _tw_gone:   # (worker tasks always waited for: a twister's is high priority - begun, short)
		Jobs.wait(int(j["job"]))
		for n in j["out"]:
			(n as Node).free()
	_tw_gone.clear()


func _reap_twisters() -> void:
	for j: Dictionary in _tw_gone.duplicate():
		if Jobs.done(int(j["job"])):
			Jobs.wait(int(j["job"]))
			for n in j["out"]:
				(n as Node).free()   # (never in the tree)
			_tw_gone.erase(j)


func _sun_col() -> Color:
	var l: DirectionalLight3D = fx.cosmos.get("light")
	if l == null:
		return Color(1, 0.97, 0.93)
	return Color(l.light_color.r, l.light_color.g, l.light_color.b) * l.light_energy


func _ambient(pl: CosmosPlanet, cam: Camera3D) -> Color:
	var day := smoothstep(-0.12, 0.12, (cam.global_position - pl.global_position).normalized().dot(pl.sun_dir))
	# (the sky's light round it - as bright as the clouds it hangs from are lit: they're unshaded, near 1 by day)
	return Color(0.66, 0.7, 0.76) * (0.12 + 0.88 * day) * (1.0 - 0.25 * float(fx.now.get("cover", 0.0)))


func _air(pl: CosmosPlanet) -> Color:
	var c: Color = pl.shape.look.get("atmosphere", Color(0.6, 0.66, 0.74))
	c = c.lerp(Color(0.7, 0.72, 0.75), 0.6)
	return Color(c.r, c.g, c.b, 0.00028)


## The storms' winds on you and on your ship now: a cyclone's push, a twister's pull - round it, into it, up it.
## Returns the wind on you on foot (the world's, m/s: CosmosWalker.wind).
func _winds(delta: float, pl: CosmosPlanet, now: Dictionary) -> Vector3:
	var cosmos: Node = fx.cosmos
	var walker: CosmosWalker = cosmos.get("walker")
	var ship: CosmosShip = cosmos.get("ship")
	var on_foot := walker != null and is_instance_valid(walker)
	var open := on_foot and walker.deck == null and not fx.covered and not walker.downed
	var flying := not on_foot and ship != null and ship.state == "fly"
	var wind := Vector3.ZERO
	var gale := float(now.get("wind", 0.0))
	if gale > 0.02:
		var wd: Vector3 = pl.global_basis * (now.get("wind_dir", Vector3.ZERO) as Vector3)
		var gust := 0.8 + 0.2 * sin(Galaxy.time * 0.9) * sin(Galaxy.time * 0.37 + 1.3)
		if open and not walker.swimming and not walker.diving:
			# (only a real gale moves you on foot - none in a cyclone's outer winds, up to the full push at its eyewall;
			# a breeze never walks you off by itself)
			wind += wd * smoothstep(GALE_FELT, 1.0, gale) * gust * CYCLONE_PUSH
		elif flying and float(now.get("alt", 0.0)) < pl.shape.top() * 2.0:
			ship.velocity += wd * gale * gust * CYCLONE_SHIP * delta
	var tw: Dictionary = now.get("twister", {})
	if tw.is_empty() or float(tw.get("k", 0.0)) < 0.08 or not (open or flying):
		_inside_t = 0.0
		return wind
	var body: Node3D = walker if on_foot else ship
	var d: Vector3 = tw["dir"]
	var foot := pl.to_global(d * (pl.radius + pl.shape.surface(d)))
	var up := (foot - pl.global_position).normalized()
	var off := body.global_position - foot
	var h := off.dot(up)
	var flat := off - up * h
	var dist := flat.length()
	var k := float(tw["k"])
	var r0 := float(tw["r0"])
	var top := pl.shape.top()   # (about its cloud's base)
	if dist > r0 * PULL_REACH or h > top + 60.0 or h < -30.0:
		_inside_t = 0.0
		return wind
	var core := r0 * (1.0 + 1.6 * clampf(h / maxf(top, 1.0), 0.0, 1.0))   # (the funnel's radius at your height)
	var inward := -flat / maxf(dist, 0.01)
	var round_it := up.cross(inward) * float(tw["spin"]) * -1.0
	var pull := k * pow(clampf(core / maxf(dist, core), 0.0, 1.0), 0.8)   # (1 at its wall, fading out)
	var inside := dist < core * 1.15
	if on_foot:
		wind += (round_it * 0.75 + inward * 0.65) * PULL * pull
		if inside:
			in_twister = true
			_inside_t += delta
			# (lifted off the ground and spun; after a few seconds thrown out and dropped)
			var ground_h := walker.height_above_ground() if walker.has_method("height_above_ground") else h
			var vu := walker.velocity.dot(up)
			if ground_h < LIFT_TOP and vu < 9.0:
				walker.velocity += up * LIFT * k * delta
				walker.on_ground = false
			walker.velocity += round_it * 30.0 * k * delta
			if _inside_t > THROW_S:
				walker.velocity += -inward * 40.0 * delta
				wind += -inward * PULL * 1.6
		else:
			_inside_t = maxf(0.0, _inside_t - delta * 2.0)
	else:
		ship.velocity += (round_it * 0.8 + inward * 0.6) * SHIP_PULL * pull * delta
		if inside:
			in_twister = true
	if inside:
		_hurt_t -= delta
		if _hurt_t <= 0.0:
			_hurt_t = HURT_S
			body.hurt((TWISTER_DPS if on_foot else TWISTER_SHIP_DPS) * HURT_S * k, foot)
	return wind


# --- The solar storm ---------------------------------------------------------------------

## The star's storm where you are, what of it reaches you, its look and its burn.
func _solar(delta: float, pl: CosmosPlanet, now: Dictionary, cam: Camera3D) -> void:
	var cosmos: Node = fx.cosmos
	var walker: CosmosWalker = cosmos.get("walker")
	var ship: CosmosShip = cosmos.get("ship")
	var on_foot := walker != null and is_instance_valid(walker)
	var fl := flare()
	var k := float(fl["k"])
	var airless := pl != null and pl.weather != null and not pl.weather.air and pl.shape.kind == "rocky"
	solar = 0.0
	if k > 0.0:
		if airless:
			solar = float(now.get("solar", 0.0))
		elif pl == null or float(now.get("alt", 0.0)) > pl.atmo_radius - pl.radius:   # (open space: near the star)
			var star: Node3D = cosmos.get("star")
			if star != null and is_instance_valid(star):
				solar = SolarStorm.in_space(k, cam.global_position.distance_to(star.global_position), float(star.get("radius")))
	var docked: bool = cosmos.get("docked") == true
	exposure = 0.0 if fx.covered or docked or (on_foot and walker.deck != null) else solar
	# Its burn.
	if exposure > 0.0:
		_prot_t -= delta
		if _prot_t <= 0.0:
			_prot_t = 1.0
			_read_protection()
		if on_foot:
			if not walker.downed:
				walker.burn(SolarStorm.FOOT_DPS * exposure * (1.0 - _prot) * delta)
		elif ship != null and ship.state == "fly":
			ship.burn(SolarStorm.SHIP_DPS * exposure * (1.0 - _ship_prot) * delta)
	# Its look: the sky of a world without air, the stream round you, the static on your eyes.
	var pre := 0.12 * (1.0 - float(fl["eta"]) / SolarStorm.WARN_S) if str(fl["phase"]) == "warning" else 0.0   # (the warning: a first glow)
	var sky_k := 0.0
	if airless and not docked and cosmos.get("dungeon") == null:
		var u := (cam.global_position - pl.global_position).normalized()
		sky_k = maxf(SolarStorm.exposure(maxf(k, pre), u, pl.sun_dir), 0.25 * maxf(k, pre) * smoothstep(-0.25, 0.0, u.dot(pl.sun_dir)))
	elif pl == null or not airless:
		sky_k = solar * 0.5 if not docked else 0.0
	var eyes := maxf(exposure, solar * 0.15) if not docked else 0.0
	if sky_k <= 0.003 and eyes <= 0.003:
		if _sky != null:
			_sky.queue_free()
			_sky = null
		return
	if _sky == null:
		_sky = SolarStormLook.build(1, {"noise": Cosmos.noise_ready(), "screen": true})
		add_child(_sky)
	var up := (cam.global_position - pl.global_position).normalized() if pl != null else Vector3.UP
	var sun: Vector3 = pl.sun_dir if pl != null else _to_star(cam)
	var p := {"k": sky_k if airless else 0.0, "on_eyes": eyes, "sun_dir": sun, "up": up, "eye": cam.global_position,
		"stream": exposure > 0.02 and not fx.covered}
	if on_foot and walker.deck == null and airless and walker.planet == pl:
		var lw := pl.to_local(walker.global_position)
		p["feet"] = pl.to_global(lw.normalized() * (pl.radius + walker.floor_at(lw) + 0.04))
	SolarStormLook.pose(_sky, p)
	if not airless:   # (in space: the stream and the static alone - no horizon to glow)
		var gp: GPUParticles3D = _sky.get_node("Stream")
		gp.amount_ratio = clampf(solar, 0.02, 1.0)
		gp.emitting = exposure > 0.02
		gp.visible = gp.emitting


## The star's weather now, in the system you're in (SolarStorm.at).
func flare() -> Dictionary:
	var sid := str(fx.cosmos.get("system_id")) if fx.cosmos.get("system_id") != null else str(Galaxy.current_system)
	return SolarStorm.at(SolarStorm.seed_of(sid), Galaxy.time, SolarStorm.star_of(sid))


func _to_star(cam: Camera3D) -> Vector3:
	var star: Node3D = fx.cosmos.get("star")
	if star == null or not is_instance_valid(star):
		return Vector3.UP
	return (star.global_position - cam.global_position).normalized()


## What your gear takes off the storm's burn: the automaton's loadout, the ship's modules and upgrades.
func _read_protection() -> void:
	var data: Node = CosmosGame.data
	if data == null:
		_prot = 0.0
		_ship_prot = 0.0
		return
	_prot = SolarStorm.protection(Gear.loadout_effects(data.loadout))
	_ship_prot = SolarStorm.protection({"resist_radiation": data.mod("resist_radiation"), "resist_energy": data.mod("resist_energy")})


## Whether the solar storm would reach you here (the HUD's, the tests'): sheltered, it doesn't.
func burning() -> bool:
	return exposure > 0.0


# --- The news ----------------------------------------------------------------------------

## The storms' comings and goings: a line in the event log, a warning on the screen (once each).
func _news(now: Dictionary) -> void:
	var cosmos: Node = fx.cosmos
	var hud = cosmos.get("hud")
	if hud == null or cosmos.get("docked") == true:
		return
	var fl := flare()
	var phase := str(fl["phase"])
	var pl: CosmosPlanet = fx.planet
	var airless := pl != null and pl.weather != null and not pl.weather.air and pl.shape.kind == "rocky"
	var star: Node3D = cosmos.get("star")
	var near_star := pl == null and star != null and is_instance_valid(star) and SolarStorm.in_space(1.0, cosmos.cam.global_position.distance_to(star.global_position), float(star.get("radius"))) > 0.0
	if phase != _phase:
		var was := _phase
		_phase = phase
		if was != "":   # (not the state found on arriving)
			match phase:
				"warning":
					if airless or near_star:
						hud.flash("Solar flare - a storm of particles in %d s: get aboard, indoors, under the ground or to the night side" % roundi(float(fl["eta"])), 6.0)
						GameLog.post("A solar flare: the storm arrives in %d s." % roundi(float(fl["eta"])), "danger")
					else:
						GameLog.post("A solar flare on the star: a storm of particles sweeps the system in %d s - worlds without air aren't safe by day." % roundi(float(fl["eta"])), "info")
					Discovery.mark(get_tree(), "weather:solar")
				"storm":
					if airless or near_star:
						hud.flash("Solar storm - take shelter", 5.0)
						GameLog.post("The solar storm is here: its rays burn in the open.", "danger")
				"quiet":
					if (airless or near_star) and was in ["storm", "fade"]:
						hud.flash("The solar storm has passed")
	var st := str(now.get("state", ""))
	if st != _state:
		var was_st := _state
		_state = st
		match st:
			"twister":
				var kind := str((now.get("twister", {}) as Dictionary).get("kind", "twister"))
				hud.flash("A %s near - keep clear of it" % kind, 4.5)
				Discovery.mark(get_tree(), "weather:twister")
			"cyclone":
				if was_st != "cyclone eye":
					hud.flash("A cyclone - its wind rises towards the eye", 4.5)
				else:
					hud.flash("The eye has passed - into the eyewall again", 4.5)
				Discovery.mark(get_tree(), "weather:cyclone")
			"cyclone eye":
				hud.flash("The eye of the cyclone - calm, for now", 4.5)
				Discovery.mark(get_tree(), "weather:cyclone")


# --- Sounds ------------------------------------------------------------------------------

## A twister's roar (as near and as strong as it is), the solar storm's crackle (as it hits you).
func _sounds(delta: float, pl: CosmosPlanet, cam: Camera3D) -> void:
	if CosmosWeatherFx._headless():
		return
	var want := -60.0
	var tw: Dictionary = fx.now.get("twister", {}) if pl != null else {}
	if not tw.is_empty() and not fx.covered:
		var near := clampf(1.0 - float(tw["dist"]) / 1100.0, 0.0, 1.0)
		if near > 0.0:
			want = lerpf(-38.0, -1.0, pow(near, 1.6) * minf(1.0, float(tw["k"]) * 1.5))
	_roar = fx._loop(_roar, "weather/twister", want, delta)
	var crackle := -60.0
	var e := maxf(exposure, solar * 0.25)
	if e > 0.01:
		crackle = lerpf(-32.0, -7.0, e)
	_crackle = fx._loop(_crackle, "weather/solar", crackle, delta)


# --- The looks, for the warm-up (CosmosWarm draws them at the title) ---------------------------

## Each new look once into `vp` (their shaders compiled before the game's first storm).
static func warm_into(vp: Node) -> void:
	var noise := Cosmos.noise_ready()
	var tw := TwisterLook.build(1, {"kind": "fire whirl", "noise": noise, "height": 3.0, "r0": 0.12})
	(tw.get_node("Debris") as GPUParticles3D).amount = 8
	tw.position = Vector3(-1.5, -1.0, 0)
	vp.add_child(tw)
	var so := SolarStormLook.build(1, {"noise": noise, "screen": false})
	(so.get_node("Sky") as Node3D).scale = Vector3.ONE * 30.0
	(so.get_node("Stream") as GPUParticles3D).amount = 8
	(so.get_node("Glints") as GPUParticles3D).amount = 8
	var st: Node3D = so.get_node("Static")
	st.position = Vector3(1.5, 0.5, 0.0)
	st.scale = Vector3(0.3, 0.3, 1.0)
	vp.add_child(so)
