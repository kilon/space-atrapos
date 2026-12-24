class_name CosmosWeatherFx
extends Node3D
## The weather round you (the 3D game): each world's weather (PlanetWeather -
## local, moving cells) fed to its clouds and its ground (CosmosPlanet.
## weather_tick), and where you are: rain, snow or ash falling round the camera
## (GPU particles, slanting in a storm's wind), a storm's lightning (a bolt
## from the cloud base, its flash, the thunder after it as far off as it
## struck), the rain's hiss and the wind; none of it falling indoors, under the
## ground, aboard, in a hangar or under the sea. `now`: the weather where you
## are (the HUD's readout: the weather, the temperature, the radioactivity).
## Its great storms - twisters, a cyclone's wind, a solar storm on a world
## without air - are CosmosStorms' (`storms`, its child): their looks, their push
## and their harm; here a cyclone's wind slants the rain and raises the wind's sound.

const TICK_S := 0.25            # s between looks at the weather where you are
const WORLDS_S := 1.5           # s between the worlds' cells sent to their clouds and ground
const BOX := WeatherLook.BOX    # m round the camera: where it falls
const KINDS := ["rain", "snow", "ash", "splash", "hail", "hop"]
const BETWEEN := "res://scripts/world/space/weather_between.gd"   # mist, hail, gusts, the rainbow: when and how much
const AIR := "res://scripts/world/space/weather_air.gd"           # the mist and the rainbow drawn

var cosmos: Node
var now := {}                   # the weather where you are (PlanetWeather.at), {} off a world
var planet: CosmosPlanet = null # the world it's from
var sheltered := false          # (indoors, under the ground, aboard, docked, under the sea - or above the air: nothing falls on you)
var covered := false            # (something between you and the sky: indoors, under the ground, aboard, docked, under the sea)
var storms: CosmosStorms        # (the great storms round you)
var _t := 0.0
var _worlds_t := 0.0
var _parts := {}                # kind -> GPUParticles3D
var _bolt_t := 3.0              # s to the next strike (in a storm)
var _flash: OmniLight3D
var _flash_k := 0.0
var _bolt: MeshInstance3D
var _bolt_life := 0.0
var _thunder: Array = []        # [s to wait, volume]
var _rain_snd: AudioStreamPlayer
var _wind_snd: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "WeatherFx"
	_rng.randomize()
	storms = CosmosStorms.new()
	storms.fx = self
	add_child(storms)


const Pace := preload("res://scripts/core/pace.gd")


func _process(delta: float) -> void:
	if process_mode != PROCESS_MODE_PAUSABLE:   # (paused: the rain hangs in the air, its hiss and the wind stop - the Cosmos itself goes on, for Esc)
		process_mode = PROCESS_MODE_PAUSABLE
	if cosmos == null or cosmos.get("cam") == null:
		return
	# (nothing falling: 30 times a second does; rain, snow or hail about the camera: 60)
	_carry()
	delta = Pace.due(self, delta, 30.0 if float(now.get("precip", 0.0)) <= 0.03 else 60.0)
	if delta <= 0.0:
		return
	var cam: Camera3D = cosmos.cam
	_worlds_t -= delta
	if _worlds_t <= 0.0:
		_worlds_t = WORLDS_S
		for p: CosmosPlanet in cosmos.planets:
			if is_instance_valid(p):
				p.weather_tick(Galaxy.time, p.to_local(cam.global_position))
	_t -= delta
	if _t <= 0.0:
		_t = TICK_S
		_look(cam)
	var precip := float(now.get("precip", 0.0)) if not sheltered else 0.0
	var falls := str(now.get("falls", ""))
	var storm := float(now.get("storm", 0.0))
	var hail := float(now.get("hail", 0.0)) if precip > 0.03 else 0.0
	var w: Node3D = cosmos.get("walker") if is_instance_valid(cosmos.get("walker")) else null
	var wet_eye := _eye_under(cam)   # (the camera under water - looked at every frame: no drop or flake down there, not even the last ones)
	for k in KINDS:   # (what falls here: its particles on, round the camera; the others off; the rain's splashes round your feet)
		var on: bool = (k == falls or (k == "splash" and falls == "rain" and w != null and w.get("deck") == null)) and precip > 0.03
		if k == "hail" or k == "hop":   # (the hailstones, and their hopping on the ground round your feet)
			on = hail > 0.03 and (k == "hail" or w != null and w.get("deck") == null)
		var gp: GPUParticles3D = _parts.get(k)
		if gp and int(gp.get_meta("look", 0)) != WeatherLook.LOOK:   # (its look changed: made again - live code)
			gp.queue_free()
			_parts.erase(k)
			gp = null
		if on and gp == null:
			gp = make_particles(k)
			add_child(gp)
			_parts[k] = gp
		if gp == null:
			continue
		gp.emitting = on and not wet_eye
		gp.visible = not wet_eye
		if on and not wet_eye:
			_follow(gp, cam, k, hail if k == "hail" or k == "hop" else precip, storm)
			if k == "rain" or k == "snow":
				(load("res://scripts/world/life/more_clips.gd") as GDScript).call("precip", gp, k)   # (the rain / snow clip saved in the Animation editor)
	_veil(cam, precip if falls == "rain" and not wet_eye else 0.0, delta)
	_lightning(delta, cam, storm if not sheltered else 0.0)
	_sounds(delta, precip, storm, falls)
	_sway(delta)
	(load(AIR) as GDScript).call("tick", self, delta)
	(load("res://scripts/world/life/ambient_clips.gd") as GDScript).call("tick", delta)   # (the town / nature motion clips: one sample a kind, to the shaders)
	(load("res://scripts/world/life/fx_clips.gd") as GDScript).call("tick", delta)   # (effects' timelines: noticed when saved, ~1 s)
	(load("res://scripts/world/life/more_clips.gd") as GDScript).call("tick", delta)   # (rain / snow, radar, fish, engine flicker clips: one sample a kind)


## The plants' wind (flora.gdshaderinc's `wind`, 0 calm .. 1 a gale): the weather's breeze here, eased (no jumps as
## the weather's looked at again), on the planet's flora materials; calm - nothing moves.
func _sway(delta: float) -> void:
	var p: Node = planet
	if p == null or not is_instance_valid(p):
		return
	var want := float(now.get("air_wind", 0.0))
	var cur := float(get_meta("sway", want))
	cur = move_toward(cur, want, delta * 0.08)
	set_meta("sway", cur)
	for key in ["_flora_mat", "_leaf_mat"]:
		var m = p.get(key)
		if m is ShaderMaterial:
			(m as ShaderMaterial).set_shader_parameter("wind", cur)
	(load("res://scripts/world/life/plant_clips.gd") as GDScript).call("tick", p)   # (the plants' saved wind clips: baked, put on the materials)


## The camera under water: the sea's (below its level on a world with a sea), or a lake's or river's, or the
## underwater scene's own say.
func _eye_under(cam: Camera3D) -> bool:
	var uw = cosmos.get("underwater")
	if uw and uw.get("under"):
		return true
	var pl: CosmosPlanet = planet
	if pl == null:
		return false
	var lp := pl.to_local(cam.global_position)
	if pl.shape.sea > 0 and lp.length() < pl.radius - 0.05:
		return true
	if pl.shape.has_method("water_level"):
		var wl = pl.shape.water_level(lp.normalized())
		if wl is float and lp.length() < pl.radius + float(wl) - 0.05:
			return true
	return false


## The weather where you are (a few times a second): its world, the place under you.
func _look(cam: Camera3D) -> void:
	planet = null
	now = {}
	covered = cosmos.get("docked") == true or cosmos.get("dungeon") != null
	var focus: Node3D = cosmos.focus() if cosmos.has_method("focus") else cam
	var pl: CosmosPlanet = cosmos.planet_below(focus.global_position, 6000.0)
	var on: Variant = focus.get("planet")   # (on foot: the world under your feet - not a bigger one close by, a moon's)
	if on is CosmosPlanet and is_instance_valid(on):
		pl = on
	var gas = cosmos.get("gas")
	if pl == null and gas != null and gas.planet != null and is_instance_valid(gas.planet):
		_look_gas(gas, cam)   # (a gas giant's air: its own weather - the readout as on any world)
		return
	if pl == null or pl.weather == null:
		return
	planet = pl
	var local := pl.to_local(cam.global_position)   # (planet-local: its weather's cells turn with it)
	var u := local.normalized()
	now = (load(BETWEEN) as GDScript).add(pl.weather, u, Galaxy.time, pl.sun_local, pl.weather.at(u, Galaxy.time, pl.sun_local))
	now["alt"] = local.length() - pl.radius
	var w: Node3D = cosmos.get("walker") if is_instance_valid(cosmos.get("walker")) else null
	sheltered = cosmos.get("docked") == true or cosmos.get("dungeon") != null
	if w and is_instance_valid(w):
		if w.get("deck") != null or w.get("diving") or w.get("swimming") and float(now["alt"]) < 0.0:
			sheltered = true
		elif cosmos.has_method("_under_ground") and cosmos._under_ground():
			sheltered = true
		else:
			var t = cosmos.town_at(pl, w.global_position) if cosmos.has_method("town_at") else null
			if t and t.indoors(t.to_local(w.global_position)):
				sheltered = true
			elif cosmos.get("builds") and cosmos.builds.planet == pl and cosmos.builds.indoors(w.global_position):
				sheltered = true
	var uw = cosmos.get("underwater")
	if uw and uw.get("under"):
		sheltered = true
	covered = sheltered
	if float(now["alt"]) > (pl.atmo_radius - pl.radius):
		sheltered = true   # (out of the air: nothing falls up here)


## In a gas giant's air (CosmosGas.planet): its weather for the readout (the HUD's - the sky, the heat, the rays, the
## sunrise and sunset), as on any world: clear over its tops, cloud in them, storm in the deep under them; colder than
## any ice at the tops, hotter the deeper. Nothing falls (its own air and lightning are CosmosGas's); no gloom added.
func _look_gas(gas: Node, cam: Camera3D) -> void:
	var pl: CosmosPlanet = gas.planet
	planet = pl
	var local := pl.to_local(cam.global_position)
	var depth: float = gas.depth
	var k := clampf(depth / (pl.radius * GasGiants.SEA), 0.0, 1.5)
	var st := "clear"
	if depth > 0.0:
		st = "storm" if k > 0.45 else "cloudy"   # (the deep: its lightning's)
	var base := -120.0
	var rad := 2.0
	if pl.weather != null:
		base = pl.weather.base_temp
		rad = pl.weather.radiation(local.normalized(), pl.sun_local, 0.0)
	now = {"cover": 0.0, "precip": 0.0, "storm": 0.0, "state": st, "falls": "",
		"temp": base + 300.0 * k * k + 25.0 * k, "rad": rad * (1.0 - clampf(k * 4.0, 0.0, 0.9)), "alt": -depth}
	sheltered = true   # (nothing falls here: the giant's air is its own)
	covered = cosmos.get("docked") == true


## The particles falling round the camera; how much falls, the wind. The world turns - its ground runs tens of metres a
## second through space - so they live in its own frame: each one's node stands still on the ground (its "anchor",
## planet-local) and only where they start from moves with you; set down anew once you're ANCHOR_M from it.
const ANCHOR_M := 60.0
func _follow(gp: GPUParticles3D, cam: Camera3D, k: String, precip: float, storm: float) -> void:
	var u := (cam.global_position - planet.global_position).normalized()
	var fast := k == "rain" or k == "hail"
	var at := cam.global_position + u * (16.0 if fast else 3.0)
	if k == "splash" or k == "hop":   # (on the ground round your feet)
		var wk: Node3D = cosmos.walker
		var lw := planet.to_local(wk.global_position)
		at = planet.to_global(lw.normalized() * (planet.radius + wk.floor_at(lw) + 0.03))
	var la := planet.to_local(at)
	var an: Transform3D = gp.get_meta("anchor", Transform3D.IDENTITY)
	if not gp.has_meta("anchor") or gp.get_meta("anchor_of", 0) != planet.get_instance_id() or an.origin.distance_to(la) > ANCHOR_M:
		var lu := la.normalized()
		var f := lu.cross(Vector3.UP if absf(lu.y) < 0.9 else Vector3.RIGHT).normalized()
		an = Transform3D(Basis(f, lu, f.cross(lu)), la)
		gp.set_meta("anchor", an)
		gp.set_meta("anchor_of", planet.get_instance_id())
		gp.local_coords = true
		gp.visibility_aabb = AABB(Vector3(-1, -1, -1) * (ANCHOR_M + BOX + 20.0), Vector3(2, 2, 2) * (ANCHOR_M + BOX + 20.0))
	gp.global_transform = planet.global_transform * an
	gp.amount_ratio = clampf(precip * (1.0 + storm), 0.05, 1.0)
	var pm := gp.process_material as ParticleProcessMaterial
	var from := an.affine_inverse() * la   # (where they start from, in the node's frame)
	if k == "splash" or k == "hop":
		pm.emission_shape_offset = from
		var sm := gp.draw_pass_1.surface_get_material(0) as ShaderMaterial
		if sm:   # (each onto what's under it - a quay, a canal's water below it, a roof - not all as high as your feet)
			sm.set_shader_parameter("floor_tex", (load("res://scripts/world/space/rain_floor.gd") as GDScript).call("tick", self, k, cosmos.walker, planet, an, la))
			sm.set_shader_parameter("floor_y", from.y)
		return
	# (it leans before the wind there is, gust by gust - a blizzard driven, a cyclone's flat)
	var blow := Vector3.ZERO
	var gale := maxf(float(now.get("wind", 0.0)), minf(float(now.get("air_wind", 0.0)) * 0.6, 0.45))
	var slant := Vector3.ZERO
	if gale > 0.02:   # (a cyclone's wind: the rain driven flat before it, harder towards the eyewall)
		var wd: Vector3 = an.basis.inverse() * (now.get("air_dir", now.get("wind_dir", Vector3.ZERO)) as Vector3)
		var part := 0.45 if k == "hail" else 1.0   # (stones: heavier, straighter)
		blow = wd * gale * (34.0 if fast else 16.0) * part
		slant = wd * gale * (1.5 if fast else 3.0) * part
		if fast:   # (from as far upwind as it's carried while it falls to you: it comes down round your eye)
			var s := gale * 1.5 * part
			var v := 16.0 / sqrt(1.0 + s * s)
			var tm := (sqrt(v * v + 2.0 * 22.0 * 16.0) - v) / 22.0
			from -= wd * (v * s * tm + 0.5 * blow.length() * tm * tm)
		else:
			from -= wd * gale * 6.0
	pm.emission_shape_offset = from
	var dir := (Vector3(0, -1, 0) + slant).normalized()
	if not pm.direction.is_equal_approx(dir):
		pm.direction = dir
	pm.gravity = Vector3(0, -22.0 if fast else -1.2, 0) + blow


## Every frame, also those the rest is skipped in: what falls is carried along with the world - it runs metres a frame through
## space, so left behind for one the rain jumped and its splashes hung over the ground.
func _carry() -> void:
	if planet == null or not is_instance_valid(planet):
		return
	for k in _parts:
		var gp: GPUParticles3D = _parts[k]
		if is_instance_valid(gp) and gp.visible and gp.has_meta("anchor") and int(gp.get_meta("anchor_of", 0)) == planet.get_instance_id():
			gp.global_transform = planet.global_transform * (gp.get_meta("anchor") as Transform3D)
			if k == "splash" or k == "hop":
				(gp.draw_pass_1.surface_get_material(0) as ShaderMaterial).set_shader_parameter("to_frame", gp.global_transform.affine_inverse())
	var v := get_node_or_null("RainVeil") as Node3D
	if v and v.visible:
		v.global_position = cosmos.cam.global_position


## The rain further off (WeatherLook.rain_veil), standing round you, coming on with how hard it rains; and the light the
## drops, their splashes and it have from the sky: the shade's own (the Cosmos's ambient), so dim by night.
const SKY_DAY := 1.25
const SKY_NIGHT := 0.55           # (the night's shade is lit more than its sky is bright)
func _veil(cam: Camera3D, precip: float, delta: float) -> void:
	var v := get_node_or_null("RainVeil") as MeshInstance3D
	if v and int(v.get_meta("look", 0)) != WeatherLook.LOOK:
		v.free()
		v = null
	var k := move_toward(float(get_meta("veil", 0.0)), precip, delta * 0.5)
	set_meta("veil", k)
	if k <= 0.01 or planet == null:
		if v:
			v.visible = false
		return
	if v == null:
		v = WeatherLook.rain_veil(cosmos.noise)
		add_child(v)
	v.visible = precip > 0.0
	var env: Environment = cosmos.get("_env")
	var amb := env.ambient_light_color * env.ambient_light_energy if env else Color(0.3, 0.32, 0.36)
	var up := (cam.global_position - planet.global_position).normalized()
	var sky := Vector3(amb.r, amb.g, amb.b) * lerpf(SKY_NIGHT, SKY_DAY, smoothstep(-0.2, 0.25, up.dot(planet.sun_dir)))
	var pb := planet.global_basis.orthonormalized()
	var f := up.cross(pb.y if absf(up.dot(pb.y)) < 0.9 else pb.x).normalized()   # (turning with the world, not with you)
	v.global_transform = Transform3D(Basis(f, up, f.cross(up)), cam.global_position)
	var m := v.material_override as ShaderMaterial
	m.set_shader_parameter("sky", sky)
	m.set_shader_parameter("amount", k)
	var gale := maxf(float(now.get("wind", 0.0)), minf(float(now.get("air_wind", 0.0)) * 0.6, 0.45))
	m.set_shader_parameter("lean", v.global_basis.inverse() * (now.get("air_dir", now.get("wind_dir", Vector3.ZERO)) as Vector3) * gale * 1.5)
	for kind in ["rain", "splash"]:
		(particle_mat(kind) as ShaderMaterial).set_shader_parameter("sky", sky)


## A storm's lightning: now and then a bolt from the cloud base to the ground, its
## flash over everything, the thunder as late as it's far.
func _lightning(delta: float, cam: Camera3D, storm: float) -> void:
	if _flash_k > 0.0:
		_flash_k = maxf(0.0, _flash_k - delta * 6.0)
		_flash.light_energy = _flash_k * 14.0 * (0.6 + 0.4 * sin(_flash_k * 40.0))
		_flash.visible = _flash_k > 0.0
	if _bolt and _bolt.visible:
		_bolt_life -= delta
		_bolt.visible = _bolt_life > 0.0 and fmod(_bolt_life, 0.08) > 0.025
	for i in range(_thunder.size() - 1, -1, -1):
		_thunder[i][0] -= delta
		if _thunder[i][0] <= 0.0:
			if not _headless():
				Sfx.play("weather/thunder" if not Sfx.takes("weather/thunder").is_empty() else "skill/thunder", float(_thunder[i][1]), 0.12)
			_thunder.remove_at(i)
	if storm < 0.3 or planet == null:
		return
	_bolt_t -= delta * storm
	if _bolt_t > 0.0:
		return
	_bolt_t = _rng.randf_range(3.0, 11.0)
	var u := (cam.global_position - planet.global_position).normalized()
	var side := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized().rotated(u, _rng.randf() * TAU)
	var dist := _rng.randf_range(150.0, 1400.0)
	var d := (u * planet.radius + side * dist).normalized()
	var ground := planet.global_position + d * (planet.radius + maxf(planet.shape.height(planet.dir_local(d)), 0.0))
	var cloud := planet.global_position + d * (planet.radius + planet.shape.top() * 0.85 + 25.0)
	_strike(cloud, ground, cam)
	_thunder.append([dist / 340.0, clampf(-4.0 - dist / 160.0, -16.0, -2.0)])


func _strike(top: Vector3, bottom: Vector3, cam: Camera3D) -> void:
	if _flash == null:
		_flash = OmniLight3D.new()
		_flash.light_color = Color(0.8, 0.85, 1.0)
		_flash.omni_range = 4000.0
		_flash.omni_attenuation = 0.5
		_flash.shadow_enabled = false
		add_child(_flash)
	_flash.global_position = top.lerp(bottom, 0.3)
	_flash_k = 1.0
	_flash.visible = true
	if _bolt == null:
		_bolt = MeshInstance3D.new()
		_bolt.material_override = bolt_mat()
		_bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_bolt)
	_bolt.mesh = bolt_mesh(top, bottom, cam.global_position, _rng)
	_bolt.global_transform = Transform3D.IDENTITY
	_bolt.visible = true
	_bolt_life = 0.32


## The rain's hiss, the wind (its loops, up and down with the weather).
func _sounds(delta: float, precip: float, storm: float, falls: String) -> void:
	if _headless():
		return
	var want_rain := -60.0 if falls != "rain" or precip < 0.03 else lerpf(-26.0, -8.0, precip)
	var want_wind := -60.0 if planet == null or sheltered else lerpf(-34.0, -6.0, maxf(maxf(storm, float(now.get("wind", 0.0)) * 1.15), precip * (0.6 if falls == "snow" else 0.3)))
	_rain_snd = _loop(_rain_snd, "weather/rain", want_rain, delta)
	_wind_snd = _loop(_wind_snd, "weather/wind", want_wind, delta)


func _loop(p: AudioStreamPlayer, key: String, want: float, delta: float) -> AudioStreamPlayer:
	if p == null:
		if want <= -55.0:
			return null
		var takes: Array = Sfx.takes(key)
		if takes.is_empty():
			return null
		var st: AudioStream = takes[0]
		if st is AudioStreamOggVorbis:
			st = st.duplicate()
			st.loop = true
		p = AudioStreamPlayer.new()
		p.stream = st
		p.bus = Sfx.BUS
		p.volume_db = -50.0
		add_child(p)
		p.play()
	p.volume_db = move_toward(p.volume_db, want, delta * 20.0)
	if p.volume_db <= -55.0 and want <= -55.0:
		p.queue_free()
		return null
	return p


static func _headless() -> bool:
	return DisplayServer.get_name() == "headless"


# --- The looks: WeatherLook's (edited in Morpheas; CosmosWarm draws them at the title) -----

static func make_particles(kind: String) -> GPUParticles3D:
	return WeatherLook.make_particles(kind)


static func particle_mat(kind: String) -> Material:
	return WeatherLook.particle_mat(kind)


static func rain_mesh() -> ArrayMesh:
	return WeatherLook.rain_mesh()


static func bolt_mat() -> StandardMaterial3D:
	return WeatherLook.bolt_mat()


static func bolt_mesh(top: Vector3, bottom: Vector3, eye: Vector3, rng: RandomNumberGenerator) -> ArrayMesh:
	return WeatherLook.bolt_mesh(top, bottom, eye, rng)
