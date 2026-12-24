@abstract
extends Node3D
## Cosmos 1/10 - the state (every member), the scene's setup and build under the loading veil, the shared noise, the system's
## layout, the orbits' arithmetic (static: the maps use it too).
## Cosmos is one class in a chain of files, each extending the one before (scripts/world/space/cosmos/):
## cw_base < cw_orbits < cw_frame < cw_foot < cw_ship < cw_caves < cw_talk < cw_life < cw_traffic < cosmos.gd - the class the scene runs. A function may call any in
## its own file or below; one defined higher up but called lower down is declared @abstract at the end of cw_base.

## How far down a pad's lift takes you into its port (LIFT_DEPTH; a pad on a hall's floor - the Minoans' palace -
## none: set down, you're in).
static func lift_of(p: Dictionary) -> float:
	return float(p.get("lift", LIFT_DEPTH))


## The way a ship on pad `xf` faces: its nose to the pad's top edge (toward
## the station), its engines to the bottom - square on it, every ship.
static func pad_nose(xf: Transform3D) -> Vector3:
	return -xf.basis.x.normalized()


## How far (degrees) the ship's heading is off the pad's axis, flat on the pad.
static func pad_heading_off(xf: Transform3D, fwd: Vector3) -> float:
	var u := xf.basis.y.normalized()
	var f := (fwd - u * fwd.dot(u))
	if f.length() < 0.01:
		return 180.0
	return rad_to_deg(f.normalized().angle_to(pad_nose(xf)))


func _ready() -> void:
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)   # (the scene run on its own: a galaxy for it)
	CosmosGame.ensure()
	system_id = Galaxy.current_system if Galaxy.systems.has(Galaxy.current_system) else Galaxy.HOME
	process_mode = Node.PROCESS_MODE_ALWAYS   # (Esc works while paused; the world below stops)
	world = Node3D.new()
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	LiveEdits.hook(get_tree())   # (the Live Editor's kept edits put back on what's made from now on)
	add_child(world)
	law = CosmosLaw.new()
	law.name = "Law"
	law.cosmos = self
	law.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(law)
	_build()


## The game as a save (SaveGame's quicksave, autosave, the Esc menu's slots).
func get_save_data() -> Dictionary:
	return CosmosGame.snapshot(self)


## Built and every planet's first patches in (the loading veil waits for it).
func build_settled() -> bool:
	if not built or _resuming:
		return false
	if OS.has_feature("web") and not CosmosWarm.drawn:
		return false   # (a browser: what's seen first not drawn once yet - its shaders compiled under the loading screen, not in play)
	for p: CosmosPlanet in planets:
		if not p.settled():
			return false
	return true


var _stage_t := 0
var _stage_log := OS.has_environment("ATRAPOS_WARM_LOG")   # (a step over 25 ms printed: where)


func _stage() -> void:
	if _stage_log:
		var now := Time.get_ticks_usec()
		if _stage_t > 0 and now - _stage_t > 25000:
			var st := get_stack()
			print("Cosmos build step to line %s: %.1f ms" % [str(st[1]["line"]) if st.size() > 1 else "?", (now - _stage_t) / 1000.0])
	await get_tree().process_frame
	_stage_t = Time.get_ticks_usec()


func _build() -> void:
	CosmosWarm.carry_on(get_tree())   # (the title's warm-up, begun or not: on with it behind the loading screen)
	while not CosmosWarm.loads_done():
		await _stage()   # (the title's background loads - the HUD, you, the start city's people: in, not load()ed in a frame; nothing else on the threads meanwhile)
	if OS.has_feature("web"):
		while CosmosWarm.load_direct():
			await _stage()   # (a browser: the scripts and the HUD loaded here, a thing a frame)
		CosmosWarm.draw_in(self, ["_walker", "_citizen", "_town", "_flora", "_creature", "_deposit", "_fx", "_fx_smoke", "_fx_debris", "_roads", "_loot"])   # (and what's seen first drawn once, a thing a frame, while this builds)
	var have_ship := not bool(CosmosGame.extra.get("no_ship", false))
	if have_ship or not OS.has_feature("web"):
		CosmosShip.start_hull(have_ship)        # (your ship's hull and rooms: on workers meanwhile - soon if you have one; in a browser, none yet - not till you've one)
	var flying := [str(Galaxy.system(system_id).get("owner", "")), "pirates"]   # (whose ships fly here: the system's, its stations', the raiders')
	for sid0 in Galaxy.system(system_id).get("stations", []):
		var e0 := str(Galaxy.stations.get(sid0, {}).get("empire", ""))
		if not flying.has(e0):
			flying.append(e0)
	EmpireHulls.warm(flying)
	if have_ship or not OS.has_feature("web"):
		CosmosShipInterior.start_dress(have_ship)
	var body := CosmosModels.body_ahead()
	LoadVeil.STEPS.note("sky", 0, 0, str(Galaxy.system(system_id).get("name", "")))
	noise = await _make_noise()
	_environment()
	await _stage()
	star = CosmosStar.new()
	star.setup(system_id, noise)
	world.add_child(star)
	await _stage()
	var recs := planet_records(system_id)
	var st_recs: Array = []
	for sid in Galaxy.system(system_id).get("stations", []):
		if Galaxy.stations.has(sid):
			st_recs.append(Galaxy.stations[sid])
	var palaces := CosmosStation.plans_ahead(st_recs)   # (the palaces' plans on a worker while the worlds are set up)
	var ahead := CosmosPlanet.sites_ahead(recs)   # (their towns' sites on a worker: not a world's 45 ms in its setup's frame)
	while not Jobs.done(ahead[0]):
		await _stage()
	CosmosPlanet.sites_in(ahead)
	var where := {}
	for r: Dictionary in recs:
		LoadVeil.STEPS.note("worlds", planets.size(), recs.size(), str(r.get("name", "")))
		var p := CosmosPlanet.new()
		var at := _orbit_pos(r, where)
		p.setup(r, noise)
		where[r["id"]] = at
		p.spin_now = p.spin_angle(Galaxy.time)
		p.transform = Transform3D(p.basis_at(p.spin_now), at - origin)   # (turned as far as it has by now: CosmosPlanet's day)
		world.add_child(p)
		_orbit_body(p, "planet:" + str(r["id"]), Vector3.ZERO, 0.0, clampf(p.radius * 5.0, 6000.0, 20000.0))
		p.set_sun((star.global_position - p.global_position).normalized())
		planets.append(p)
		_town_ahead(p)
		await _stage()
	while not Jobs.done(palaces[0]):
		await _stage()
	CosmosStation.plans_in(palaces)
	var sys: Dictionary = Galaxy.system(system_id)
	for sid in sys.get("stations", []):
		var st: Dictionary = Galaxy.stations.get(sid, {})
		if st.is_empty():
			continue
		LoadVeil.STEPS.note("stations", stations.size(), (sys.get("stations", []) as Array).size(), str(st.get("name", "")))
		var host: CosmosPlanet = null   # (a gas giant's floating base: the giant it hangs in)
		for p: CosmosPlanet in planets:
			if bool(st.get("floating", false)) and str(p.rec.get("id", "")) == str(st.get("planet", "")):
				host = p
		var s: CosmosStation = CosmosGasBase.new() if host else CosmosStation.new()
		s.setup(st, true)   # (its parts laid out: a loading step; its solids and the bake's start: the next)
		world.add_child(s)
		if host:
			(s as CosmosGasBase).place(host)   # (in its giant's clouds, carried round with it: _orbit_tick)
			_floating.append([s, host])
		else:
			s.position = co_orbit(system_id, "station:" + str(sid), _map3(st["pos"], hash(sid)), STATION_CLEAR, Galaxy.time, planet_places(system_id, Galaxy.time)) - origin
			_orbit_body(s, "station:" + str(sid), _map3(st["pos"], hash(sid)), STATION_CLEAR, s.reach + 2500.0)
		stations.append(s)
		await _stage()
		s.finish()
		await _stage()
	if CosmosWarm.in_or_ask(CosmosWarm.MEGA):   # (its scripts in - loaded on a thread at the title; else made later, when they are: cw_talk)
		await load("res://scripts/world/space/mega_fleet.gd").of(self).build_staged()   # (the empire's megaship, if one sails here: where it is now)
	await _stage()
	for sg in Galaxy.signals_in(system_id):
		if str(sg.get("kind", "")) == "monster" and not bool(sg.get("done", false)):
			var lr := CosmosLair.new()
			lr.sig = sg
			lr.name = "Lair"
			world.add_child(lr)
			var pos: Array = sg["pos"]
			var lp0 := _map3(Vector2(float(pos[0]), float(pos[1])), hash(str(sg["id"])))
			lr.position = co_orbit(system_id, "lair:" + str(sg["id"]), lp0, LAIR_CLEAR, Galaxy.time, planet_places(system_id, Galaxy.time)) - origin
			_orbit_body(lr, "lair:" + str(sg["id"]), lp0, LAIR_CLEAR, 6000.0)
			lairs.append(lr)
	make_exits()
	var i := 0
	for f in sys.get("fields", []):
		var rocks := CosmosRocks.new()
		rocks.setup(hash(system_id) + i, noise, "%s:%d" % [system_id, i])
		world.add_child(rocks)
		rocks.position = co_orbit(system_id, "field:%d" % i, _map3(f, i * 31), CosmosRocks.SPREAD * 1.5, Galaxy.time, planet_places(system_id, Galaxy.time)) - origin
		_orbit_body(rocks, "field:%d" % i, _map3(f, i * 31), CosmosRocks.SPREAD * 1.5, CosmosRocks.SPREAD * 1.6)
		fields.append(rocks)
		i += 1
	mining = CosmosMining.new()
	mining.cosmos = self
	world.add_child(mining)
	var rf := CosmosRingFields.new()   # (the ringed giants' rings full of ice round you: more fields, made as you come near)
	rf.cosmos = self
	world.add_child(rf)
	await _stage()
	LoadVeil.STEPS.note("ship")
	if not OS.has_feature("web"):
		while not (CosmosShip.hull_ready() and CosmosShipInterior.dress_ready()):
			await _stage()   # (the desktop: a moment - its hull and rooms in before it's shown, no mesh swapped in during play)
	ship = CosmosShip.new()   # (a browser: not waited for - its hull a stand-in, its rooms empty, till their workers are done: parts_in)
	ship.cosmos = self
	set_meta("ship_rooms_later", true)   # (its rooms put in a step of their own, below: with the hull, a 45 ms frame)
	world.add_child(ship)
	remove_meta("ship_rooms_later")
	ship.apply_upgrades()
	ship.hull = float(CosmosGame.extra.get("hull", ship.max_hull))
	ship.shield = float(CosmosGame.extra.get("shield", ship.max_shield))
	ship.apply_upgrades()
	_place_ship()
	ship.set_process(false)   # (it flies once everything's built: the last pieces come a frame each)
	await _stage()
	ship.parts_in()   # (its rooms, now)
	await _stage()
	cam = CosmosCam.new()
	if not CosmosPlanet.COMPAT:   # (the sun's rays through the clouds and the trees: a compute pass after the transparent things - not in the browser's renderer)
		_rays = CosmosGodRays.new()
		var comp := Compositor.new()
		comp.compositor_effects = [_rays]
		cam.compositor = comp
	cam.target = ship
	cam.cosmos = self
	cam.process_priority = 10
	world.add_child(cam)
	cam.current = true
	cam.follow(1.0)
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	layer.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(layer)
	hud = CosmosHud.new()
	hud.cosmos = self
	hud.ship = ship
	hud.cam = cam
	hud.process_priority = 20
	hud.visible = false
	layer.add_child(hud)
	sandbox = CosmosSandbox.new()
	sandbox.set("cosmos", self)   # (set, not typed-assigned: the script reloads live - its own type is a new one then)
	add_child(sandbox)
	CosmosCaravans.attach(self)
	CosmosSea.attach(self)   # (the seas' harbours, ships and passage: CosmosSea)   # (the roads between the towns, their travellers, the loot of the dead: CosmosRoads, CosmosLoot)
	builds = CosmosBuilds.new()   # (your buildings: raised on their world as you come to it)
	builds.cosmos = self
	add_child(builds)
	veins = CosmosVeins.new()   # (ore veins in the ground: dug with the terrain digger, shown by the scanner)
	veins.cosmos = self
	world.add_child(veins)
	gas = CosmosGas.new()   # (the gas giants: their air round you inside one, its pressure, the sky whales)
	gas.cosmos = self
	add_child(gas)
	weather_fx = CosmosWeatherFx.new()   # (the weather: the worlds' clouds and ground, what falls round you, storms)
	weather_fx.cosmos = self
	add_child(weather_fx)
	underwater = CosmosUnderwater.new()   # (under a sea: the water's look, its plants, rocks and animals)
	underwater.cosmos = self
	add_child(underwater)
	tutor = CosmosTutor.new()   # (the interactive tutorial: a new game's; hidden when there's none)
	tutor.set("cosmos", self)
	add_child(tutor)
	target_view = CosmosTargetView.new()
	target_view.cosmos = self
	target_view.process_priority = 20   # (after the camera's moved)
	layer.add_child(target_view)
	await _stage()
	LoadVeil.STEPS.note("hud")
	_build_pause_menu()
	await _stage()
	await _build_game_hud()
	if OS.has_feature("web"):
		await _stage()
		_make_computer()   # (a browser: the Automaton's screen made now - and its inventory page shown once, under the loading screen: its first opening in play was a long frame)
		_computer.open(0)
		await _stage()
		await _stage()
		_computer.visible = false
	# (the game HUD's pieces shown one a frame: each one's first draw - its glyphs, its icons - a frame of its own)
	var pieces: Array = []
	for ch in hud2d.get_children():
		if ch is CanvasItem and (ch as CanvasItem).visible:
			(ch as CanvasItem).visible = false
			pieces.append(ch)
	for ch in pieces:
		await _stage()
		if is_instance_valid(ch):
			(ch as CanvasItem).visible = true
	await _stage()
	hud.visible = true
	ship.set_process(not ship_elsewhere)
	_orbit_watch()   # (the worlds in motion: what's near each carried with it)
	CosmosModels.body_in(body)
	built = true
	LoadVeil.STEPS.note("ground")
	_resume_on_foot()
	_update_lod(true)
	if _may_capture():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.flash("%s - %s" % [system_title(), "out of the jump from %s" % Galaxy.system(arrive_from).get("name", arrive_from) if arrive_from != "" else ("your game, continued" if CosmosGame.from_save else "a new game")])
	_hyperdrive().arrived()   # (the jump's tunnel breaking into this star's light)
	if arrive_from != "" and not dry_run and DisplayServer.get_name() != "headless":
		# (the arrival's autosave: a moment on - not in the frame the game's HUD is made)
		get_tree().create_timer(0.4).timeout.connect(func():
			if is_inside_tree() and built:
				CosmosGame.save(self, true))


static func start_noise() -> void:
	if _noise != null or _noise_task != -1:
		return
	_noise_imgs = []
	var imgs := _noise_imgs
	_noise_task = WorkerThreadPool.add_task(func(): imgs.append_array(noise_images()), true, "cosmos noise")


## (Any thread) The shared noise's slices: NOISE_SIZE images, NOISE_SIZE px square, seamless
## (NoiseLook makes them - Morpheas's Textures > Shared 3D noise previews them, its properties too).
static func noise_images() -> Array[Image]:
	return NoiseLook.images()


## Its build collected if it was started (leaving the game: no task left in the pool).
static func finish_tasks() -> void:
	_noise_lock.lock()
	if _noise_task != -1:
		WorkerThreadPool.wait_for_task_completion(_noise_task)
		_noise_task = -1
	_noise_lock.unlock()


static func noise_ready() -> Texture3D:
	if _noise != null:
		return _noise
	_noise_lock.lock()
	var t := _noise_collect()
	_noise_lock.unlock()
	return t


static func _noise_collect() -> Texture3D:
	if _noise != null:
		return _noise   # (collected by another thread meanwhile)
	if _noise_task == -1 or not WorkerThreadPool.is_task_completed(_noise_task):
		return null
	WorkerThreadPool.wait_for_task_completion(_noise_task)
	_noise_task = -1
	var data: Array[Image] = []
	for im: Image in _noise_imgs:
		if im.get_format() != Image.FORMAT_L8:
			im.convert(Image.FORMAT_L8)
		data.append(im)
	_noise_imgs = []
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_L8, NOISE_SIZE, NOISE_SIZE, NOISE_SIZE, false, data)
	_noise = t
	return t


## The town you'll stand by (a save on foot, a new game's start) begun as soon as its world is set up: a worker builds it
## while the rest goes on - begun with the others, once all was done, it was 1.5 s more under the loading screen.
func _town_ahead(p: CosmosPlanet) -> void:
	var on: Dictionary = CosmosGame.extra.get("on_planet", {})
	var start := str(CosmosGame.extra.get("start", ""))
	if p.towns.is_empty() or _towns.has(p) or str(p.rec.get("name", "")) != (start if start != "" else str(on.get("planet", ""))):
		return
	var at: Array = on.get("at", []) if start == "" else []
	var best := -1
	var bd := INF
	for i in p.towns.size():
		var s: Dictionary = p.towns[i]
		var d := INF
		if at.size() == 3:
			d = CosmosTown.frame(s, p.radius).origin.distance_to(Vector3(float(at[0]), float(at[1]), float(at[2]))) - float(s.get("r", 200.0))
		elif str(s.get("kind", "")) == "city" and best < 0:
			d = 0.0
		if d < minf(bd, 400.0):
			bd = d
			best = i
	if best < 0:
		return
	var list: Array = []
	list.resize(p.towns.size())
	var t := CosmosTown.new()
	t.setup(p, p.towns[best])
	p.add_child(t)
	t.transform = CosmosTown.frame(p.towns[best], p.radius)
	list[best] = t
	_towns[p] = list
	t.want(true)


func _make_noise() -> Texture3D:
	start_noise()
	while noise_ready() == null:
		await get_tree().process_frame
	return _noise


## A system's sky (sky.gdshader): its nebulae by `key` (the system's id) in its owner's `tint`
## (SkyLook makes it - Morpheas's Textures > Space sky previews it, its properties too).
static func sky_material(key: String, tint: Color, noise_tex: Texture3D) -> ShaderMaterial:
	return SkyLook.material(key, tint, noise_tex)


func _environment() -> void:
	var sky_mat := sky_material(system_id, Galaxy.empire_color(Galaxy.owner_of(system_id)), noise)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.11, 0.12, 0.15)
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# The cinematic look (the game's style since 2026-11-21: photoreal):
	# ACES tone mapping, bloom on the bright things (the star, engines, lava,
	# lights), a touch of contrast.
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.1
	env.tonemap_white = 8.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 0.9
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.set_glow_level(0, 0.0)
	env.set_glow_level(1, 0.0)
	env.set_glow_level(2, 1.0)
	env.set_glow_level(3, 0.8)
	env.set_glow_level(4, 0.5)
	RenderingServer.environment_glow_set_use_bicubic_upscale(false)   # (linear: ~0.05 ms less a frame, the bloom as soft)
	env.volumetric_fog_enabled = not CosmosPlanet.COMPAT   # (the light in the air - _air_light: on under the loading veil, its shaders made there)
	env.volumetric_fog_density = 0.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.04
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_env = env
	light = DirectionalLight3D.new()
	light.name = "Sunlight"
	light.shadow_enabled = true
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	light.directional_shadow_max_distance = 900.0
	light.shadow_blur = 1.0
	light.directional_shadow_split_1 = 0.04   # (the first split: the ship and what's round it, sharp)
	light.shadow_bias = 0.08
	light.shadow_normal_bias = 2.5
	add_child(light)


# --- The system's layout --------------------------------------------------------

## The planets and moons of `sid` (the home system's from main.gd's orbits).
static func planet_records(sid: String) -> Array:
	var sys: Dictionary = Galaxy.system(sid)
	var out: Array = []
	if not sys.get("planets", []).is_empty():
		for p in sys["planets"]:
			out.append(p)
		return out
	if sid == Galaxy.HOME:
		var types := {"inferno": "volcanic", "ocean": "ocean", "glacier": "ice", "barren": "moon", "ringed_giant": "gas_giant", "storm_giant": "gas_giant"}
		for o in Galaxy.HOME_ORBITS:
			var pd: Dictionary = Planets.PLANETS.get(o[0], {})
			var tpl := str(pd.get("template", "barren"))
			out.append({"id": o[0], "name": pd.get("name", o[0]), "type": types.get(tpl, "moon"), "template": tpl,
				"variant": int(pd.get("variant", 0)), "size": o[3], "orbit": o[1], "phase": o[2],
				"seed": int(pd.get("seed", hash(o[0]) % 100000)), "moon_of": o[4], "labyrinth": bool(pd.get("labyrinth", false))})
	return out


func _orbit_pos(r: Dictionary, where: Dictionary) -> Vector3:
	return orbit_pos_at(r, where, Galaxy.time)


const SCENE := "res://scenes/world/cosmos.tscn"
const SHIFT_AT := 2500.0
const LOD_HZ := 30.0
const LOD_SLOW_HZ := 8.0
const NOISE_SIZE := NoiseLook.NOISE_SIZE
const ORBIT_SLOWDOWN := 4.0   # (the galaxy map's orbits: periods as the old game had them)
const SKY := preload("res://shaders/world/sky.gdshader")
## The system you came from (arriving out of a hyperdrive jump), "" at a start.
static var arrive_from := ""
var system_id := ""
var world: Node3D
var ship: CosmosShip
var cam: CosmosCam
var hud: CosmosHud
var light: DirectionalLight3D
var star: CosmosStar
var planets: Array = []         # CosmosPlanet
var stations: Array = []        # CosmosStation
var gates: Array = []           # (unused: the jump gates are gone - kept till a publish, live reload)
var fields: Array = []          # CosmosRocks
var mining: CosmosMining        # the mining beam and its rock
var deposits: CosmosDeposits    # the minerals on the ground round you, on foot (and your mining beam)
var target: Node3D = null
var target_view: CosmosTargetView   # (the target's window, top left)
var noise: Texture3D
var built := false
var origin := Vector3.ZERO      # (how far the world has been moved back: system frame = world + origin)
var _lod_t := 0.0
var _gate_side := {}
var _terminal: Control
var _env: Environment
var _shells_on := true
const AMBIENT_OUT := Color(0.11, 0.12, 0.15)
const AMBIENT_SKY := Color(0.4, 0.42, 0.46)   # (on a world with air, by day: the sky's light in the shade)
const AMBIENT_DUSK := Color(0.46, 0.33, 0.34)  # (by the dawn and the dusk: the sky's light warm and rosy)
const AMBIENT_NIGHT := Color(0.3, 0.33, 0.43)  # (by night near the ground: the stars', the moons' - cool, dim; less where there's no air)
const AMBIENT_UNDER := Color(0.4, 0.37, 0.34)  # (under the ground - a cave, a tunnel, a dungeon: never pitch black)
const AMBIENT_MAZE := Color(0.62, 0.56, 0.5)   # (in the Labyrinth: its torches' warm light all through it - its passages read)
const AMBIENT_IN := Color(0.42, 0.43, 0.46)    # (inside the ship: its lights all round)
const AMBIENT_HALL := Color(0.46, 0.44, 0.42)  # (in a station's hangar: its light panels and lamps all round - its crew seen, not silhouettes)
var _jumping := false
var docked := false              # (stage 4: in a station's hangar)
var hangar: CosmosHangar = null
var law: CosmosLaw = null        # (the stations' law, their guns, sieges: CosmosLaw)
var dock_station: CosmosStation = null
var _dock := {}                  # the docking or undocking under way: {phase, t, from, to}
const DOCK_REACH := 2500.0       # F works this close to a station's ring
const PAD_SPEED := 12.0          # m/s: set down on a pad slower than this
const PAD_ALIGN := 12.0          # degrees: set down on a pad with the nose this near its axis (toward the station - the pad's top)
const LIFT_DEPTH := 60.0         # m: a pad's lift, down into the station
const LIFT_TIME := 9.0           # s: down the shaft into the port's hall (or up)
const HATCH_TIME := 1.8          # s: a pad's shutters sliding shut over its shaft, or open
var dock_pad := {}               # the pad the station gave you (CosmosStation.pads)
var jumped_to := ""
## Life on the planet you're on (stage 3): its animals and its pirates round you.
var creatures: Array = []       # CosmosCreature
var npcs: Array = []            # CosmosNpc
var kills := 0
var _life_t := 0.0
var _towns := {}                # CosmosPlanet -> [CosmosTown or null] (its sites' order)
var monsters: Array = []         # the space monsters out (CosmosMonster)
var lairs: Array = []            # the system's monster signals (CosmosLair)
const LAIR_NEAR := 9000.0        # a lair's creature comes out within this
var citizens: Array = []         # the towns' people (CosmosNpc, role "citizen")
const TOWN_NEAR := 4500.0        # a town is built within this (m), freed past 1.4 x
var _camps := {}                # CosmosPlanet -> [[planet-local position, Node3D props or null, pirates out]]
var _fauna := {}                # CosmosPlanet -> species (CosmosFauna.design)
var _life_rng := RandomNumberGenerator.new()
const LIFE_NEAR := 70.0         # animals appear this far away and further...
const LIFE_FAR := 170.0
const LIFE_GONE := 300.0        # ...and are gone beyond this
const CAMP_NEAR := 450.0        # a pirate camp's guards turn out within this
const LIFE_CAP := {"ocean": 48, "ice": 32, "volcanic": 30, "rocky": 20, "moon": 9}   # (2026-12-22: about doubled - worlds felt empty)
## Traffic (stage 4): the other ships about you - traders, patrols, pirates.
var npc_ships: Array = []       # CosmosNpcShip
var bounty := 0
var sandbox: CosmosSandbox       # the towns' ore buyers, couriers and pilots; the scanner; bounty vouchers
var tutor: Node                  # the interactive tutorial (CosmosTutor)
var veins: CosmosVeins           # ore veins in the ground round you
var builds: CosmosBuilds         # your buildings on the world you're on, and the builder (BuildKit's pieces)
var underwater: CosmosUnderwater # the look under the sea and its life (kelp, corals, fish...)
var _rays: CosmosGodRays          # (the sun's rays: _god_rays)
var weather_fx: CosmosWeatherFx  # the weather (PlanetWeather): rain, snow, ash round you, storms - `now` where you are
var gas: CosmosGas               # the gas giants' air, pressure and whales (inside one: `planet`, `depth`)
var _floating: Array = []        # [CosmosGasBase, its giant]: the floating bases - carried with their giants (_orbit_tick)
var _traffic_t := 0.0
var _pirate_cd := 120.0
const TRAFFIC_NEAR := 3500.0
const TRAFFIC_FAR := 14000.0
const TRAFFIC_GONE := 45000.0
## On foot (stage 2): the walker, while you're out of the ship.
var walker: CosmosWalker = null
const BOARD_REACH := 11.0
var dry_run := false             # (tests: a jump only noted, no scene change)
## The 3D noise every shader samples (64^3, tiling): made once a run on a
## worker (at the title screen by CosmosWarm, else here), then kept.
static var _noise: Texture3D
static var _noise_task := -1
static var _noise_imgs: Array = []
## The noise if it's made (finishing it off if its task is done), else null.
static var _noise_lock := Mutex.new()   # (asked for from workers too - materials made there: one collects it)

# (the worlds in motion: orbits, places at a time, what rides with each world; placing the ship over a world)
const ANCHOR_BAND := 15000.0     # m from a world's orbit: within it a thing co-orbits that world
static var _orbit_cache := {}    # system id -> {recs, by_id, anchors}
static var _tilts := {}
const STATION_CLEAR := 4500.0    # m: a station kept this far off a world's air (its reach and more)
const LAIR_CLEAR := 3000.0
# (in the game: the bodies moved each frame, what's near them carried along)
var _bodies: Array = []          # [node, key, laid-out place, clearance, reach, radius] - the planets first
var _movers: Array = []          # the world's other nodes
var _rides := {}                 # node -> its body's index (-1: none) - looked at again a few a frame
var _ride_new: Array = []        # (nodes just added: given their body next frame, once placed)
var _ride_i := 0
var _orbit_t := -1.0
var _sun_t := 0.0
const RIDE_LOOKS := 24           # movers looked at again a step
const ORBIT_FOOT_HZ := 10.0      # (...on foot on one)
const ORBIT_HZ := 30.0           # (steps a second: everything near a body moves with it in the same step - a world's 1.5 m a step unseen)
const SPIN_FREE := 0.35          # (past a world's air, out to this much of its height again: its turn carries less and less)
const SPIN_VECS := ["velocity", "facing", "heading", "_aim_flat", "_wall", "_steep", "_aim"]   # (world directions a rider keeps: turned with it)
var _spin_props := {}            # script -> those of SPIN_VECS it has
var _body_i := {}                # node -> its index in _bodies (place_now)
static var _placed_from_save := false

# (each frame (the floating origin, the LOD), what the ship and the HUD ask, the camera's clearance)
var _ship_parts := false
## Gravity wells (the Hyperion drive): every body pulls the drive's top speed
## down within WELL x its radius - the deeper in, the slower (to 4% at its
## surface): [factor 0.04..1, the body pulling hardest or null].
const WELL := {"planet": 12.0, "moon": 8.0, "gas": 12.0, "star": 9.0}
const HULL_BALL := 4.0          # m: the ship's hull balls against trees and buildings
## Near the star: heat - from HEAT_FROM star radii in, rising to the surface -
## slowly burning the shields, then the hull (HEAT_DPS a second at its worst).
const HEAT_FROM := 2.5
const HEAT_DPS := 40.0
var _heat_warned := false

# (landing and on foot; landed ships' hulls made solid)
## Where the ship would set down from here (L): right under it if it can,
## else the nearest good ground within 150 m (rings round it, turned either
## way) - {spot: Transform3D} or {} if there's none. Kept a moment (the HUD
## asks every frame): found again when the ship has moved or after 0.3 s.
var _land_cache := {}
const HULL_NEAR := 60.0          # m past a ship's reach: its hull tested against you
const HULL_MAKE := 500.0         # ...its grid made (once a design and size, on a worker) within this
const HULL_PROBES := [1.15, 1.5]  # m up your body: balls of BODY_R held out of a hull (your knees - over a step - to your head)
const HULL_STEP := 0.7           # m: a hull's top this little over your feet stepped up onto (CosmosSolids.STEP)
var _hulls: Array = []           # [ship, grid] - the landed ships near you (their hulls solid), looked up a few times a second
var _hulls_at := -1000
## In a trader's passenger seat: the camera outside it - its whole ship, turned
## round and zoomed as your own ship's is (right button, wheel); yours to watch, not to fly.
var _passenger := false

# (your ship left behind and recalled; dismissing and recalling it)
var ship_elsewhere := false      # (your ship's in another system: here it isn't - nothing of it shown)
var _recall := {}                # {t: s until it's here}
## Arrived (a gate ridden through, or a save loaded): back aboard the trader you
## were riding, or on foot in the port you were in. The veil waits for it.
var _resuming := false
## On foot on a planet, B: your ship, landed and empty, lifts off and climbs
## away out of sight (it waits in orbit); B again calls it back - it comes
## down out of the sky onto a clear, level spot near you (a town's landing
## field when you're in a town) and lowers its ramp.
const CALL_TIME := 8.0          # s: the ship's way down (or up and away)
const CALL_ALT := 700.0         # m: where it comes from / goes to
const PICK_ALT := 120.0         # m: flying free higher than this, B brings it to you (and you aboard)
var ship_away := false
var _call := {}                 # {kind: "up" / "down", t, from (planet-local), to (planet-local Transform3D), pl}

# (caves and dungeons)
## A planet's caves and dungeons. Its dungeons: two on a rocky world, where its
## seed puts them on dry, level ground away from the towns - a stone gateway
## with horns, steps going down; E at one goes in (CosmosDungeon: a place of
## its own). Its caves are its ground's own (PlanetShape.caves: tunnels carved
## into a hillside, or into an abyss's wall under the sea) - walked or swum
## straight in, their dead in their chambers, a chest in the deepest
## (_cave_life); a rock arch round a hillside cave's mouth.
var dungeon: CosmosDungeon = null   # (the one you're in - under the ground: no sun, no markers)
var _dungeons := {}              # CosmosPlanet -> [[site, entrance node or null]]
const CAVE_NAMES := ["Cave of Eileithyia", "Idaean Cave", "Dictaean Cave", "Cave of Skotino", "Cave of Melidoni", "Cave of Kamares"]
const ABYSS_NAMES := ["Abyss of Poseidon", "Deeps of Nereus", "Pit of Charybdis", "Abyss of Okeanos", "Hollow of Thetis", "Deep of Proteus"]
const DUNGEON_NAMES := ["Labyrinth of Asterion", "Tomb of Minos", "Crypt of Phaistos", "Halls of the Dead", "Vaults of Hades", "Pit of Tartarus"]
# (The caves in the ground: their dead and their chest, there while you're near.)
const CAVE_NEAR := 150.0         # m from its mouth or a chamber: its dead wake, its chest's there
var _cave_live := {}             # chest key -> {pl, site, foes: [CosmosNpc], chest: Node3D, at: planet-local chest}
# (The dungeons in the ground: built as you come near - its rooms, its dead, its chest.)
const DUNGEON_NEAR := 260.0      # m from its gateway or its middle: built, its dead in it
const LABYRINTH_SEEN := 180.0    # m from its cave mouth: found (on your maps)
const LABYRINTH_FOES := 28       # its dead and guardians at most
const MINOTAUR_DRACHMAS := 25000
const MINOTAUR_LOOT := [["alien_alloy", 12], ["data_core", 6], ["cyber_matter", 6], ["cloak", 1], ["plasma_cannon", 1]]
const LABYRINTH_ROOM_LOOT := [["alien_alloy", 4, "alien alloy"], ["data_core", 2, "data cores"], ["cyber_matter", 3, "cyber matter"]]   # (a treasure room's chest: two of these, 1 to n each)
var _dungeon_live := {}          # chest key -> {pl, site, node: CosmosDungeon, foes: [], woke: bool}

# (talking (Kilon Alios), space monsters, towns)
## Kilon's conversation (QuestData.GIVER - the 2D game's: its lines, its voices):
## his greeting, then what you may ask him - who he is, who you are, where you
## are, your mission, what you may become - the main quest (offered, or how it
## goes), and farewell. The story's dialogue box (its portrait), a menu of the
## questions in the game's theme under it.
var _talk_layer: CanvasLayer
var _dialogue: Control
var _talk_menu: PanelContainer
## Talking to one of a port's people (CosmosHangar.people[i]): a greeting in
## the way of their work, then - who they are, the news, work (one of the
## station's missions: its pay, Accept / Not now), farewell.
var _talker := -1
const PORT_LINES := {
	"hello": {"dock": "Mind the lifts - they don't stop for anyone.", "carrier": "Coming through! These won't carry themselves.",
		"guard": "Keep your weapon stowed in the port, captain.", "visitor": "One moment - the prices here change by the minute.",
		"bartender": "What'll it be? First one's on the house if you bring news.", "patron": "Another captain! Sit, sit - the stars aren't going anywhere.",
		"officer": "Harbour office. Papers in order? Good.", "traveller": "Waiting for passage. Again."},
	"who": {"dock": "I work the deck - forty years of ships coming down those shafts.", "carrier": "Cargo hand. Whatever comes in, I carry.",
		"guard": "Port guard. Fire on a ship near %s and the station's guns will answer - the fines come first, but not for murder.",
		"visitor": "A merchant. I buy where it's cheap and sell where it isn't - the terminals tell me which.", "bartender": "I keep the bar. I hear everything that comes through this port.",
		"patron": "A spacer between ships. Ask me about the lanes - I've flown most of them.", "officer": "I assign the pads and the work - the station always needs captains.",
		"traveller": "Just passing through - a merchant without a ship until mine is repaired."},
}
## A station in trouble calling you (CosmosLaw): besieged or burning, it asks for
## help - its defence and repair jobs (Missions.crisis_offers), well paid.
var _hail_st: CosmosStation = null
## Talking to one of the sector's people out in the world (a town's resident):
## who they are - their life - the news, farewell.
var _person_id := ""
## Indoors in a town (under a roof): a warm light over you - the rooms are
## shut from the sun (one light, no shadows: cheap).
var _lamp: OmniLight3D

# (life on the planet you're on; docking at stations)
## The ship's computer (the Automaton: inventory, maps, archive) at page `tab` - on your ship's terminals.
var _computer: Control
var _proxy: CosmosShipProxy
## The menus' own layer: over both HUDs (never under the gauge, the toolbar,
## the log), under the Esc menu.
var _menu_layer: CanvasLayer
## One of your ship's devices (its refinery, its fabricator): its own window (DeviceMenu).
var _device_menu: Control
## The builder's menu (N with the builder in hand): its pieces, tier, style, paint, mode.
var _build_menu: BuildMenu
var _chest_menu: ChestMenu
## A station's service: the game's Station Menu (the same as the 2D game's -
## its look, its pages) on tab `tab`, for the station you're docked at.
var _station_menu: Control
var _station_proxy: CosmosStationProxy

# (traffic and space combat; the economy's traders flown here)
var _flown := {}                 # trader id -> its ship here

# (input, the menu, the free mouse)
## The 2D game's HUD over the 3D view (the same look): the health gauge
## (hull, shields, fuel - on foot the automaton's health), the toolbar, the
## event console, messages (no minimap: the markers in the view instead);
## Tab opens the Automaton; the tutorial's icon opens its book there.
## CosmosMapMirror keeps the system's 2D stand-ins for the Automaton's
## maps and the missions.
var hud2d: CanvasLayer
var _mirror: CosmosMapMirror
## The event log's reach: what happens further from you than this (m) - a ship landing at a far town's field, a
## caravan's fight down the road - isn't news; what you do is, wherever you are.
const NEWS_REACH := 2000.0
## The free mouse ("free_mouse": a right click; again: captured again - a right
## click, not a drag: held and dragged the right button still turns the camera):
## the cursor shown and the mouse yours - a click ("pointer") selects what's under
## it (your target), held and dragged it steers the ship / turns your view as the
## captured mouse does. Kept from system to system.
static var free_mouse := false
const DRAG_PX := 6.0
var _press := ""                 # (the button held: "pointer" - a click or a drag)
var _press_at := Vector2.ZERO
var _dragging := false
var _toggle_held := false        # (the free mouse's button down: a click toggles it, a drag doesn't)
var _toggle_moved := 0.0
## Esc: the game's own pause menu (the title screen's, over the game: Resume,
## Save, Load, Settings, Talos, Quit to menu, Exit).
var pause_menu: Control


# --- The orbits' arithmetic (static: the maps use it too; cw_orbits moves the worlds by it) ---

## A 2D map position in 3D: on the system's plane, a little above or below it.
static func _map3(p: Vector2, seed: int) -> Vector3:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	return Vector3(p.x, 0.0, p.y) * PlanetShape.PX_TO_M + Vector3(0, rng.randf_range(-2500.0, 2500.0), 0)


## A world's place at galaxy time `t` (m, round the star); `where` has its world's when it's a moon.
static func orbit_pos_at(r: Dictionary, where: Dictionary, t: float) -> Vector3:
	var p := orbit_point(r, orbit_angle(r, t))
	var parent := str(r.get("moon_of", ""))
	if parent != "":
		p += where.get(parent, Vector3.ZERO)
	return p


## The orbit's angle at galaxy time `t`.
static func orbit_angle(r: Dictionary, t: float) -> float:
	return float(r["phase"]) + t * TAU / orbit_period(r)


## The orbit's period (s).
static func orbit_period(r: Dictionary) -> float:
	var moon := str(r.get("moon_of", "")) != ""
	return (240.0 if moon else 900.0 * pow(float(r["orbit"]) / 3000.0, 1.5)) * ORBIT_SLOWDOWN


## Where a thing laid out at `p0` (m, round the star: the map's place) is at
## galaxy time `t` - co-orbiting the world whose orbit band it's in (kept `clear`
## m off that world's air and its moons' orbits), else where it was laid out.
## `where`: planet_places(sid, t).
static func co_orbit(sid: String, key: String, p0: Vector3, clear: float, t: float, where: Dictionary) -> Vector3:
	var O := _orbits_of(sid)
	var an: Dictionary = O["anchors"]
	if not an.has(key):
		an[key] = _anchor(O, p0, clear)
	var a: Array = an[key]
	if str(a[0]) == "":
		return p0
	var r: Dictionary = O["by_id"][a[0]]
	var da := orbit_angle(r, t) - orbit_angle(r, 0.0)
	return where.get(str(a[0]), Vector3.ZERO) + (a[1] as Vector3).rotated(Vector3.UP, -da)


static func _orbits_of(sid: String) -> Dictionary:
	var sys: Dictionary = Galaxy.system(sid)
	if not _orbit_cache.has(sid) or not is_same(_orbit_cache[sid]["sys"], sys):   # (a new game's galaxy: worked out again)
		var recs := planet_records(sid)
		var by_id := {}
		for r in recs:
			by_id[str(r["id"])] = r
		_orbit_cache[sid] = {"recs": recs, "by_id": by_id, "anchors": {}, "sys": sys}
	return _orbit_cache[sid]


## A point of a world's orbit (m, round what it circles) at angle `a` - its tilt the record's own.
static func orbit_point(r: Dictionary, a: float) -> Vector3:
	var tl: Vector2 = _tilts.get(r["id"], Vector2.INF)
	if tl == Vector2.INF:   # (its tilt and the tilt's turn: drawn once from its id)
		var moon := str(r.get("moon_of", "")) != ""
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(str(r["id"]) + ":incline")
		var tilt := rng.randf_range(-0.06, 0.06) if not moon else rng.randf_range(-0.3, 0.3)
		tl = Vector2(sin(tilt), rng.randf() * TAU)
		_tilts[r["id"]] = tl
	var flat := Vector2.from_angle(a) * float(r["orbit"]) * PlanetShape.PX_TO_M
	return Vector3(flat.x, flat.length() * tl.x * sin(a + tl.y), flat.y)


## Every world's place at galaxy time `t`: id -> m round the star.
static func planet_places(sid: String, t: float) -> Dictionary:
	var where := {}
	for r in _orbits_of(sid)["recs"]:
		where[str(r["id"])] = orbit_pos_at(r, where, t)
	return where


## Which world a thing at `p0` rides with, and its place from that world then (at time 0): [id, offset] or ["", p0].
static func _anchor(O: Dictionary, p0: Vector3, clear: float) -> Array:
	var best := ""
	var best_d := INF
	var flat0 := Vector2(p0.x, p0.z).length()
	for r in O["recs"]:
		if str(r.get("moon_of", "")) != "":
			continue
		var pr := float(r.get("size", 500.0)) * PlanetShape.SIZE_TO_R
		var band := maxf(ANCHOR_BAND, pr * 1.2 + clear)
		for m in O["recs"]:
			if str(m.get("moon_of", "")) == str(r["id"]):
				band = maxf(band, float(m["orbit"]) * PlanetShape.PX_TO_M * 1.05 + float(m.get("size", 200.0)) * PlanetShape.SIZE_TO_R + clear)
		var d := absf(flat0 - float(r["orbit"]) * PlanetShape.PX_TO_M)
		if d < band and d < best_d:
			best_d = d
			best = str(r["id"])
	if best == "":
		return ["", p0]
	var where0 := planet_places_from(O, 0.0)
	var off: Vector3 = p0 - (where0[best] as Vector3)
	var pr0 := float(O["by_id"][best].get("size", 500.0)) * PlanetShape.SIZE_TO_R
	var dirv := off.normalized() if off.length() > 1.0 else Vector3.RIGHT
	var dist := maxf(off.length(), pr0 * 1.2 + clear)   # (clear of its air)
	for m in O["recs"]:   # (and of its moons' orbits: past the shell they run on)
		if str(m.get("moon_of", "")) != best:
			continue
		var mo := float(m["orbit"]) * PlanetShape.PX_TO_M
		var mr := float(m.get("size", 200.0)) * PlanetShape.SIZE_TO_R + clear
		if dist > mo - mr and dist < mo * 1.05 + mr:
			dist = mo * 1.05 + mr
	return [best, dirv * dist]


static func planet_places_from(O: Dictionary, t: float) -> Dictionary:
	var where := {}
	for r in O["recs"]:
		where[str(r["id"])] = orbit_pos_at(r, where, t)
	return where


## A basis facing `f` (flattened) with `u` up.
static func _level(f: Vector3, u: Vector3) -> Basis:
	var g := f - u * f.dot(u)
	if g.length() < 0.01:
		g = u.cross(Vector3.RIGHT if absf(u.x) < 0.9 else Vector3.FORWARD)
	return Basis.looking_at(g.normalized(), u)


# --- The system's exits and your hyperdrive ------------------------------------------

## The system's exits (Galaxy: a system's "exits" - where ships bound along a lane
## jump out, and in): unseen markers in the world (under "Exits", meta "jump_to"
## the system each leads to) - the traders fly to them and jump with a flash of their
## own (the Hyperdrive's npc_flash). Made again if missing (a live reload).
func make_exits() -> Node3D:
	var box := world.get_node_or_null("Exits") as Node3D
	if box:
		return box
	box = Node3D.new()
	box.name = "Exits"
	world.add_child(box)
	box.position = -origin
	var ex: Dictionary = Galaxy.system(system_id).get("exits", {})
	for to in ex:
		var m := Node3D.new()
		m.name = str(to)
		m.set_meta("jump_to", str(to))
		box.add_child(m)
		m.position = _map3(ex[to], hash(str(to)))
	return box


## The exit toward system `sys` (a marker node), or null - `make`: one made toward
## any star that has none (no lane there - a hired ride's), on the system's edge in
## its direction across the galaxy.
func exit_to(sys: String, make := false) -> Node3D:
	if world == null or sys == "" or not Galaxy.SYSTEMS.has(sys):
		return null
	var box := make_exits()
	var m := box.get_node_or_null(NodePath(sys)) as Node3D
	if m == null and make and sys != system_id:
		var g: Vector3 = (Galaxy.SYSTEMS[sys]["pos3"] as Vector3) - (Galaxy.SYSTEMS[system_id]["pos3"] as Vector3)
		var edge := Galaxy.EXIT_RADIUS
		for e in Galaxy.system(system_id).get("exits", {}).values():
			edge = maxf(edge, (e as Vector2).length())
		m = Node3D.new()
		m.name = sys
		m.set_meta("jump_to", sys)
		box.add_child(m)
		m.position = _map3(Vector2(g.x, g.z).normalized() * edge, hash(sys))
	return m


## Whether `n` is one of the system's exits (a ship flying there jumps out).
static func is_exit(n: Variant) -> bool:
	return n is Node3D and is_instance_valid(n) and (n as Node3D).has_meta("jump_to")


## Your hyperdrive (scripts/world/space/hyperdrive.gd - the jump to another star:
## its charge, the tunnel, the arrival): a child node of its own, made if missing.
func _hyperdrive() -> Node:
	var h := get_node_or_null("Hyperdrive")
	if h == null:
		h = (load("res://scripts/world/space/hyperdrive.gd") as GDScript).new()
		h.name = "Hyperdrive"
		h.set("cosmos", self)
		add_child(h)
	return h


# --- Declared here, defined further down the chain (called above their own file) ---

@abstract func _orbit_body(n: Node3D, key: String, p0: Vector3, clear: float, reach: float) -> void
@abstract func _orbit_watch() -> void
@abstract func _place_ship() -> void
@abstract func _shift_origin(force := false) -> void
@abstract func _update_lod(visit: bool) -> void
@abstract func system_title() -> String
@abstract func _npc_boarding() -> void
@abstract func _ramp_crossing() -> void
@abstract func hull_ray(n: Node3D, o: Vector3, dir: Vector3, limit: float) -> float
@abstract func planet_below(p: Vector3, within := 400.0) -> CosmosPlanet
@abstract func port_station() -> CosmosStation
@abstract func riding() -> CosmosNpcShip
@abstract func _deposits_here() -> void
@abstract func _place_ship_left() -> bool
@abstract func _recalling(delta: float) -> void
@abstract func _resume_on_foot() -> void
@abstract func _ship_calling(delta: float) -> void
@abstract func _god_rays(lp: CosmosPlanet, w: Dictionary, inside: bool) -> void
@abstract func _surface_shown(on: bool) -> void
@abstract func _under_ground() -> bool
@abstract func _weather_fog(w: Dictionary, indoors: bool) -> void
@abstract func dungeons_live() -> Array
@abstract func _indoor_light() -> void
@abstract func _lairs_tick() -> void
@abstract func _towns_tick() -> void
@abstract func note_event(e: String) -> void
@abstract func town_at(pl: CosmosPlanet, p: Vector3) -> CosmosTown
@abstract func _docking(delta: float) -> void
@abstract func _huds_for_menus() -> void
@abstract func _life() -> void
@abstract func _make_computer() -> void
@abstract func _open_port(st: CosmosStation, pad: Dictionary) -> void
@abstract func life_planet() -> CosmosPlanet
@abstract func terminal_here() -> Array
@abstract func use_terminal(t: Array) -> void
@abstract func _station_by_id(sid: String) -> CosmosStation
@abstract func _sync_traders() -> void
@abstract func _traffic() -> void
@abstract func _build_game_hud() -> void
@abstract func _build_pause_menu() -> void
@abstract func _gauge_on_walker(on: bool) -> void
@abstract func _may_capture() -> bool
