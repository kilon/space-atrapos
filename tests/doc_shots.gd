extends SceneTree
## Screenshots for the guide, the tutorial and the encyclopedia (data/docs/
## shots.json): each shot sets up a moment of the game and saves the screen,
## full size, as a PNG - tools/doc_shots.py then draws its infographic over it
## and saves it into data/docs/shots/. Run by that tool, in a window:
##   godot --path . -s tests/doc_shots.gd -- [shot ids...] --out=DIR
## (no ids: every shot).

const ALL := ["space3d", "space3d_ground", "space3d_foot", "space3d_sunset", "space3d_rays", "space3d_storm", "space3d_snow", "space3d_town", "space3d_town_night", "space3d_people", "space3d_inside", "space3d_climb", "space3d_road", "space3d_bridge", "space3d_dungeon", "space3d_cave", "space3d_fight", "space3d_monster", "space3d_mining", "space3d_dig", "space3d_digging", "space3d_building", "space3d_vein", "space3d_underwater", "space3d_river", "space3d_underwater_up", "space3d_pad", "space3d_hangar", "space3d_port", "space3d_trader", "map3d", "galaxy3d", "planet3d", "town_plan3d", "space3d_start", "space3d_field", "space3d_logistics", "space3d_trespass", "space3d_fined", "space3d_fined_city", "morpheas", "morpheas_inspect", "morpheas_debug", "morpheas_bones", "morpheas_shaders", "morpheas_textures", "morpheas_model", "morpheas_recipe", "proteas"]

var galaxy: Node
var save: Node
var _scene: Node
var _want: Array = []
var _out := "user://doc_shots"
var _done: Array = []


func _initialize() -> void:
	_run()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif not a.begins_with("--"):
			_want.append(a)
	if _want.is_empty():
		_want = ALL.duplicate()
	DirAccess.make_dir_recursive_absolute(_out)
	galaxy = root.get_node("Galaxy")
	save = root.get_node("SaveGame")
	root.get_node("Settings").fps_counter = false   # (a development run shows it: not in the guide's pictures)
	# 60 frames a second, paced by the engine and not by the screen (a locked or
	# sleeping screen holds a v-synced window at one frame a second: the shots took an hour).
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 60
	for i in 3:
		await process_frame
	var art: Node = root.get_node_or_null("ProcArt")
	while art and not art.ready_done:
		await process_frame
	root.get_node("Settings").day_length = 0.0   # (the worlds held still: each shot keeps the hour it picks - not saved)
	load("res://scripts/world/space/cosmos_planet.gd").reset_spin(0.0)
	galaxy.new_game(false)
	if _any(["space3d", "space3d_ground", "space3d_foot", "space3d_sunset", "space3d_rays", "space3d_storm", "space3d_snow", "space3d_town", "space3d_town_night", "space3d_people", "space3d_inside", "space3d_climb", "space3d_road", "space3d_bridge", "space3d_dungeon", "space3d_cave", "space3d_fight", "space3d_monster", "space3d_mining", "space3d_dig", "space3d_digging", "space3d_building", "space3d_vein", "space3d_underwater", "space3d_river", "space3d_underwater_up", "space3d_pad", "space3d_hangar", "space3d_port", "space3d_fined", "space3d_trader"]):
		await _space3d()
	if _any(["space3d_mining"]):
		await _mining3d()
	if _any(["space3d_start"]):
		await _start3d()
	if _any(["space3d_field"]):
		await _field3d()
	if _any(["space3d_logistics", "space3d_trespass", "space3d_fined_city"]):
		await _logistics3d()
	if _any(["map3d", "galaxy3d"]):
		await _maps3d()
	if _any(["planet3d", "town_plan3d"]):
		await _planet_map3d()
	if _any(["morpheas", "morpheas_inspect", "morpheas_debug", "morpheas_bones", "morpheas_shaders", "morpheas_textures", "morpheas_model", "morpheas_recipe"]):
		await _morpheas()
	if _any(["proteas"]):
		await _proteas()
	await _set_scene(null)
	print("DOC SHOTS: " + ",".join(_done))
	quit()


## The Automaton's 3D maps in Knossos: the solar map (the system swept,
## a world picked, a course set to a station), then the galaxy map (a few
## systems visited, one picked, a route plotted to it).
func _maps3d() -> void:
	galaxy.new_game(false)
	galaxy.current_system = galaxy.HOME
	for id in ["klotho", "lachesis", "delos", "kyros", "nyx", "hekate", "erebos", "naxos", "g1_sitia", "g8_kissamos", "tartaros", "pylos", "thera"]:
		galaxy.been[id] = true
	galaxy.reveal(Vector2.ZERO, 10500.0)
	galaxy.reveal(Vector2(-6000, 6000), 5000.0)
	load("res://scripts/world/space/cosmos.gd").arrive_from = ""
	await _set_scene(load("res://scenes/world/cosmos.tscn").instantiate())
	var c: Node = _scene
	while not c.build_settled():
		await process_frame
	c.ship.control = false
	c.target = c.stations[1] if c.stations.size() > 1 else null
	c.open_computer(1)
	for i in 30:
		await process_frame
	c._computer.maps().show_sub(1)
	var mp: Node = c._computer.maps().sub(1)
	var v: Node = mp._view
	v.rebuild()
	var pk := ""
	for k in v.objs:
		if v.objs[k]["kind"] == "planet" and str(v.objs[k]["rec"].get("type", "")) == "ocean":
			pk = k
	v.select(pk)
	v.yaw = 0.5
	v._yaw_t = 0.5
	v.pitch = -0.6
	v._pitch_t = -0.6
	v.fit(true)
	mp._update_info()
	await _snap("map3d", 2.5)
	c._computer.show_tab(2)
	for i in 20:
		await process_frame
	var gp: Node = c._computer.maps().sub(2)
	gp.select("kyros")
	gp._plot_route()
	gp._view.yaw = 0.4
	gp._view._yaw_t = 0.4
	gp._view.snap_to(gp._view.at("lachesis"), 1250.0)
	await _snap("galaxy3d", 2.5)
	c._computer.close()
	galaxy.route = []


## The Automaton's planet map on Knossos's ocean world: on foot in its city,
## a walk and a flight's worth of it explored (the rest under the fog), its
## towns, caves and camps marked where seen - then the city's plan, its
## places named.
func _planet_map3d() -> void:
	galaxy.new_game(false)
	galaxy.current_system = galaxy.HOME
	load("res://scripts/world/space/cosmos.gd").arrive_from = ""
	await _set_scene(load("res://scenes/world/cosmos.tscn").instantiate())
	var c: Node = _scene
	while not c.build_settled():
		await process_frame
	c.ship.control = false
	var pl: Node3D = null
	for p in c.planets:
		if str(p.rec.get("type", "")) == "ocean" and not p.towns.is_empty():
			pl = p
	if pl == null:
		return
	var tk := 0
	for n in pl.towns.size():
		if str(pl.towns[n]["kind"]) == "city":
			tk = n
	var site: Dictionary = pl.towns[tk]
	var pid := str(pl.rec.get("id", ""))
	var ocean: int = c.planets.find(pl)
	c.warp_to(ocean, 40.0, 0.0, 0.0, c.land_up(ocean))
	c.land()
	for i in 200:
		c.ship._process(1.0 / 30.0)
	c.disembark()
	var w: Node3D = c.walker
	var txf: Transform3D = load("res://scripts/world/life/cosmos_town.gd").frame(site, pl.radius)
	w.drive = {}
	w.set_deck(null)
	w.planet = pl
	w.global_position = pl.to_global(txf * Vector3(60, 0.3, 10))   # (planet-local: its world turns)
	w.velocity = Vector3.ZERO
	# What's been explored: a flight's track over the world, and the city walked.
	var d0: Vector3 = site["dir"]
	var ax: Vector3 = d0.cross(Vector3.UP).normalized()
	for k in 30:
		galaxy.reveal_planet(pid, d0.rotated(ax, k * 0.035).rotated(d0, 0.3 * sin(k * 0.4)), 1000.0 / pl.radius)
	for k in 10:
		galaxy.reveal_planet(pid, d0.rotated(Vector3.UP, -k * 0.05), 800.0 / pl.radius)
	galaxy.visit_town(pid, str(site["name"]))
	c.open_computer(1)
	for i in 10:
		await process_frame
	var mp: Node = c._computer.maps()
	mp.show_sub(0)
	var pm: Node = mp.sub(0)
	for i in 600:
		await process_frame
		if pm._view._globe.mesh is ArrayMesh:
			break
	var v: Node = pm._view
	v.turn_to(d0.rotated(ax, 0.25), 200.0)   # (twice the globe's radius)
	v.pitch = v._pitch_t
	v.yaw = v._yaw_t
	v.dist = v._dist_t
	v.rebuild()
	v.select("town:%d" % tk)
	pm._update_info()
	await _snap("planet3d", 2.5)
	pm.open_plan("town:%d" % tk)
	await _snap("town_plan3d", 2.5)
	c._computer.close()


func _any(ids: Array) -> bool:
	return ids.any(func(i): return i in _want)


## Mining in Klotho's asteroid field: a rock scanned, its veins marked, the
## beam on one, its heat held in the green (a pulse a frame by its heat).
func _mining3d() -> void:
	galaxy.current_system = "klotho"
	load("res://scripts/world/space/cosmos.gd").arrive_from = ""
	await _set_scene(load("res://scenes/world/cosmos.tscn").instantiate())
	var c: Node = _scene
	while not c.build_settled():
		await process_frame
	c.ship.control = false
	for x in c.npc_ships:
		if is_instance_valid(x):
			x.queue_free()
	c.npc_ships.clear()
	c._pirate_cd = 9999.0
	var f: Node3D = c.fields[0]
	var i := 0
	for k in f.rocks.size():
		if f.rocks[k][1] > f.rocks[i][1] and f.rocks[k][1] < 40.0:
			i = k
	var at: Vector3 = f.to_global(f.rocks[i][0])
	var r: float = f.rocks[i][1]
	c.ship.global_position = at + Vector3(r * 0.6, r * 1.6, r + 80.0)
	c.ship.look_at(at, Vector3.UP)
	c.cam._q = c.ship.global_basis.get_rotation_quaternion()
	var m: Node = c.mining
	m.lock(f, i)
	for k in 200:   # (scanned)
		await process_frame
		if m.rock_state()["scanned"]:
			break
	var st: Dictionary = m.rock_state()
	var best := -1
	var bs := -1.0
	var to_ship: Vector3 = (c.ship.global_position - at).normalized()
	for k in st["veins"].size():   # (a vein facing the ship but off to its side: the beam in sight)
		var dv: Vector3 = f.vein_at(i, st["veins"][k]) - at
		if dv.normalized().dot(to_ship) < 0.2:
			continue
		var side: float = (dv - to_ship * dv.dot(to_ship)).length()
		if side > bs:
			bs = side
			best = k
	m.vein = best
	var pv: Dictionary = st["veins"][best]   # (half of it cut already: its pit sunk into the rock)
	pv["units"] = int(int(pv["max"]) * 0.5)
	m._pit(st, pv)
	var pulse := func() -> void:
		if is_instance_valid(c) and m.vein >= 0:
			c.ship.drive = {"fire": float(st["veins"][m.vein]["heat"]) < 0.72}
	process_frame.connect(pulse)
	for k in 200:
		await process_frame
	process_frame.disconnect(pulse)
	st["veins"][m.vein]["heat"] = 0.35   # (then held on: in the green when it's taken)
	c.ship.drive = {"fire": true}
	await _snap("space3d_mining", 1.0)
	c.ship.drive = {}


## Mining on foot: by a deposit (the biggest near), the beam on it, its heat rising.
## The scanner's pulse over a vein: its ghost through the ground, its mark (name, units, depth).
func _vein3d(c: Node) -> void:
	var w: Node3D = c.walker
	var t0 := Time.get_ticks_msec()
	while c.veins.veins.is_empty() and Time.get_ticks_msec() - t0 < 15000:
		await process_frame
	if c.veins.veins.is_empty():
		return
	var pl: Node3D = c.veins.planet
	var v: Dictionary = c.veins.veins.values()[0]
	for vv: Dictionary in c.veins.veins.values():   # (a coloured ore - not the white salt or ice)
		if not str(vv["mineral"]) in ["salt", "ice"]:
			v = vv
			break
	var pts: Array = v["pts"]
	var mid: Vector3 = (pts[0] + pts[pts.size() - 1]) * 0.5
	var u: Vector3 = mid.normalized()
	var along: Vector3 = ((pts[pts.size() - 1] as Vector3) - (pts[0] as Vector3))
	along = (along - u * along.dot(u)).normalized()
	var side: Vector3 = u.cross(along).normalized()
	var spot: Vector3 = mid - side * 2.5   # (beside it, looking across: you in front of its glow on the ground)
	spot = spot.normalized() * (pl.radius + w.floor_at(spot) + 0.05)
	w.global_position = pl.to_global(spot)
	w.heading = pl.dir_world(side)
	c.cam.foot_zoom = 1.25
	c.cam._pitch = 0.42
	for cr in c.creatures:
		cr.global_position += pl.dir_world(side) * 400.0   # (the animals out of the shot)
	for i in 20:
		await process_frame
	c.target = null
	c.sandbox.scan()
	await _snap("space3d_vein", 2.0)


## Diving: under the sea of the ocean world - the water's look, its floor's life.
## You on a world's dry land where the sun stands `elev` (its sine) over the horizon, facing it
## (the camera pitched `pitch`), among trees if there are any near.
func _sun_spot(c: Node, wk: Node3D, elev: float, id: String, pitch: float, open_ahead := false) -> void:
	var spl: Node3D = wk.planet
	var sd: Vector3 = spl.sun_local   # (planet-local, as its ground)
	var ax := sd.cross(Vector3.UP).normalized()
	var spots: Array = []
	for k2 in 288:
		var d: Vector3 = (sd * elev + ax.rotated(sd, k2 * TAU / 288.0) * sqrt(1.0 - elev * elev)).normalized()
		if spl.shape.height(d) > 4.0 and not spl.shape.cleared(d):
			if open_ahead:   # (the land falling away towards the sun: the horizon low)
				var ts: Vector3 = (sd - d * sd.dot(d)).normalized()
				var lower := true
				for m in [60.0, 150.0, 300.0, 500.0]:
					if spl.shape.height((d * spl.radius + ts * m).normalized()) > spl.shape.height(d) + 2.0:
						lower = false
				if not lower:
					continue
			spots.append(d)
			if spots.size() >= (16 if open_ahead else 8):
				break
	if spots.is_empty():
		return
	c.cam.foot_zoom = 2.0
	c.cam._pitch = pitch
	c.hud.show_help = false
	for at_d in spots:   # (the first whose camera isn't inside a tree's crown)
		var sp: Vector3 = at_d * spl.radius
		wk.global_position = spl.to_global(at_d * (spl.radius + wk.floor_at(sp) + 0.05))
		var to_sun: Vector3 = spl.dir_world((sd - at_d * sd.dot(at_d)).normalized())
		wk.heading = to_sun
		wk.facing = to_sun
		wk.velocity = Vector3.ZERO
		c._shift_origin(true)
		await _fine_ground(wk)
		if not _tree_near(spl, c.cam.global_position, 6.0) and (not open_ahead or not _tree_near(spl, wk.global_position + to_sun * 18.0, 14.0)):
			break
	await _snap(id, 2.0)
	c.hud.show_help = true


## A tree (CosmosFlora's leafy kinds) within `r` m of `at` on world `pl`.
func _tree_near(pl: Node3D, at: Vector3, r: float) -> bool:
	var leaf = pl.get("_leaf_mat")
	for n in pl.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		if not mmi.visible or leaf == null or mmi.material_override != leaf or mmi.multimesh == null:
			continue
		var lp := mmi.global_transform.affine_inverse() * at
		for i in mmi.multimesh.visible_instance_count if mmi.multimesh.visible_instance_count >= 0 else mmi.multimesh.instance_count:
			if mmi.multimesh.get_instance_transform(i).origin.distance_to(lp) < r:
				return true
	return false


## The weather: the galaxy's clock wound to a moment a cell of a world of `type` is at its
## strongest (a storm's, `storm`) over dry, daylit ground - you under it, looking along the ground.
func _weather3d(c: Node, type: String, id: String, storm: bool) -> void:
	var pl: Node3D = null
	for p in c.planets:
		if str(p.rec.get("type", "")) == type:
			pl = p
			break
	if pl == null or pl.weather == null:
		return
	var wx = pl.weather
	var spot := Vector3.ZERO
	var when := 0.0
	for i in wx.cells.size():
		if storm and not wx.cells[i]["storm"]:
			continue
		var per: float = wx.cells[i]["period"]
		for cyc in 40:
			var t: float = (0.3 + cyc - float(wx.cells[i]["offset"])) * per   # (its strongest, long after the snow's begun to lie)
			if t < 0.0:
				continue
			var d: Vector3 = wx.cell(i, t)[0]
			var at_t: Vector3 = c.planet_places(c.system_id, t)[str(pl.rec["id"])]
			var sun_t: Vector3 = pl.sun_local_at(t, at_t)   # (the star at the system's middle: its way from the world then, in the world's own frame - turned as it will be)
			var h0: float = pl.shape.height(d)
			if h0 > 6.0 and h0 < pl.shape.amp * 0.5 and d.dot(sun_t) > 0.35 and (not storm or wx.temperature(d, sun_t) > 4.0):   # (low ground under it; a storm's rain - warm enough)
				spot = d
				when = t
				break
		if spot != Vector3.ZERO:
			break
	if spot == Vector3.ZERO:
		print("no weather spot on ", type)
		return
	root.get_node("Galaxy").time = when
	for i in 10:   # (the worlds moved round their orbits to then)
		await process_frame
	var w = c.walker
	w.planet = pl
	w.global_position = pl.to_global(spot * (pl.radius + pl.shape.height(spot) + 1.0))
	w.velocity = Vector3.ZERO
	var f: Vector3 = pl.dir_world(spot.cross(Vector3.UP if absf(spot.y) < 0.9 else Vector3.RIGHT).normalized())
	w.heading = f
	w.facing = f
	c._shift_origin(true)
	c.cam.foot_zoom = 2.2
	c.cam._pitch = 0.05
	c.weather_fx._worlds_t = 0.0
	c.weather_fx._t = 0.0
	if storm:
		c.weather_fx._bolt_t = 2.5
	await _fine_ground(w)   # (its ground built round you, the weather in)
	if storm:   # (a bolt in the picture)
		var cam: Camera3D = c.cam
		var fwd := -cam.global_basis.z
		var u: Vector3 = (cam.global_position - pl.global_position).normalized()
		var d2: Vector3 = ((cam.global_position - pl.global_position) + (fwd - u * fwd.dot(u)).normalized() * 500.0).normalized()
		c.weather_fx._strike(pl.global_position + d2 * (pl.radius + pl.shape.top() * 0.85 + 25.0), pl.global_position + d2 * (pl.radius + maxf(pl.shape.height(pl.dir_local(d2)), 0.0)), cam)
		await process_frame
		await process_frame
	print("WEATHER ", id, " ", c.weather_fx.now)
	await _snap(id, 0.05)


## A river's rapids from its bank (PlanetWater, CosmosWaters): white water streaming
## over the standing waves, its wet banks, the trees along it - the walker's world, by day.
func _river3d(c: Node) -> void:
	var w: Node3D = c.walker
	var pl: Node3D = w.planet
	var wt = pl.shape.water
	if wt == null:
		return
	var best := -1
	var bs := -9.0
	for i in range(1, wt.pts.size() - 1):
		var d: Vector3 = wt.pts[i] / pl.radius
		if wt.rid[i - 1] != wt.rid[i] or wt.rid[i + 1] != wt.rid[i] or wt.spd[i] < 2.6 or d.dot(pl.sun_local) < 0.3:
			continue
		var s: float = d.dot(pl.sun_local) + wt.hw[i] * 0.08
		if s > bs:
			bs = s
			best = i
	if best < 0:
		return
	var p: Vector3 = wt.pts[best]
	var u := p.normalized()
	var way: Vector3 = (wt.pts[best + 1] - wt.pts[best - 1]).normalized()
	var side := way.cross(u).normalized()
	var at: Vector3 = (p + side * (wt.hw[best] * 1.9 + 3.0)).normalized()
	w.global_position = pl.to_global(at * (pl.radius + w.floor_at(at * pl.radius) + 0.05))
	w.velocity = Vector3.ZERO
	w.heading = pl.dir_world((-way * 0.75 - side * 0.65).normalized())
	w.facing = w.heading
	c._shift_origin(true)
	c.cam.foot_zoom = 2.4
	c.cam._pitch = 0.18
	c.target = null
	await _fine_ground(w)
	await _snap("space3d_river", 2.0)


## Under the sea looking up (CosmosUnderwater): the surface from below - the sky in Snell's
## window, the deep mirrored round it - the sun's rays slanting down through the water.
func _underwater_up3d(c: Node) -> void:
	var w: Node3D = c.walker
	var pl: Node3D = w.planet
	var uw: Node = c.get("underwater")
	var d := Vector3.ZERO
	for i in 20000:
		var v := Vector3(sin(i * 1.7 + 0.3), cos(i * 2.3), sin(i * 0.9 + 1.0)).normalized()
		var h: float = pl.shape.height(v)
		if h < -10.0 and h > -16.0 and v.dot(pl.sun_local) > 0.6:
			d = v
			break
	if d == Vector3.ZERO:
		return
	w.global_position = pl.to_global(d * pl.radius)
	w.drive = {}
	c._shift_origin(true)
	c.cam.set_process(false)
	c.cam.set_physics_process(false)
	var eye: Vector3 = pl.to_global(d * (pl.radius - 5.0))
	var sun_t: Vector3 = (pl.sun_local - d * pl.sun_local.dot(d)).normalized()
	c.cam.global_position = eye
	c.cam.look_at(eye + pl.dir_world(sun_t * 5.0 + d * 7.0), pl.dir_world(d))
	for i in 900:
		await process_frame
		if i > 120 and uw and not uw.shown_cells.is_empty() and uw._apply.is_empty() and uw._area_task == -1:
			break
	c.target = null
	await _snap("space3d_underwater_up", 1.5)
	c.cam.set_process(true)
	c.cam.set_physics_process(true)


func _underwater3d(c: Node) -> void:
	var w: Node3D = c.walker
	var pl: Node3D = w.planet
	var d0: Vector3 = pl.to_local(w.global_position).normalized()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var wet := Vector3.ZERO
	for i in 8000:
		var u := (d0 + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.8).normalized()
		var hh: float = pl.shape.height(u)
		if hh < -7.5 and hh > -10.0:   # (an 8-10 m floor: the kelp's depth, in the light)
			wet = u
			break
	if wet == Vector3.ZERO:
		return
	w.global_position = pl.to_global(wet * (pl.radius - 1.25))
	w.velocity = Vector3.ZERO
	for i in 10:
		await process_frame
	w.drive = {"move": Vector2.ZERO, "dive": true}
	for i in 90:
		await process_frame
	w.drive = {"move": Vector2(0, 0.6)}
	c.cam._pitch = 0.4
	for i in 60:
		await process_frame
	c.target = null
	await _snap("space3d_underwater", 2.5)
	w.drive = {}


func _dig3d(c: Node) -> void:
	var w: Node3D = c.walker
	var t0 := Time.get_ticks_msec()
	while (c.deposits == null or c.deposits.deps.is_empty()) and Time.get_ticks_msec() - t0 < 10000:
		await process_frame
	if c.deposits == null or c.deposits.deps.is_empty():
		return
	var dp: Node = c.deposits
	var best: Dictionary = {}
	for k in dp.deps:   # (the biggest crystal near, else the biggest)
		var d: Dictionary = dp.deps[k]
		var cr: bool = dp.LOOK.get(d["mineral"], [0, 0, 0, false])[3]
		var score: float = float(d["size"]) + (2.0 if cr else 0.0)
		if best.is_empty() or score > float(best.get("_s", 0.0)):
			best = d
			best["_s"] = score
	var sp: Array = dp._sphere(best)
	var u: Vector3 = w.planet.dir_world(best["up"])   # (its up: planet-local - in the world's frame here)
	var side: Vector3 = u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized()
	var right: Vector3 = (-side).cross(u).normalized()
	var spot: Vector3 = w.planet.to_local((sp[0] as Vector3) + side * (float(sp[1]) + 3.2) - right * 0.55)
	w.global_position = w.planet.to_global(spot.normalized() * (w.planet.radius + w.floor_at(spot) + 0.05))
	w.heading = -side
	c.cam.foot_zoom = 1.0
	var drop: float = (w.global_position + u * 1.55 - (sp[0] as Vector3)).dot(u)
	c.cam._pitch = atan2(drop, float(sp[1]) + 3.2 + 4.6)
	for cr in c.creatures:
		cr.global_position += u * 0.0 + side * 400.0   # (the animals out of the shot)
	for i in 20:
		await process_frame
	w.drive = {"fire": true}
	await _snap("space3d_dig", 2.6)
	w.drive = {}


## Digging: the terrain digger out, a hole cut down into the ground ahead, the beam in it.
func _digging3d(c: Node) -> void:
	var w: Node3D = c.walker
	var u: Vector3 = w.up()
	var pl: Node3D = w.planet
	var side: Vector3 = w.heading.cross(u).normalized()
	var spot: Vector3 = pl.to_local(w.global_position + side * 40.0)   # (open ground, off the last shot's deposit: no tree near - planet-local)
	for tries in 12:
		var clear := true
		for rk in pl.rocks_near(spot, 26.0):
			if float(rk[2]) > 2.0:
				clear = false
		if c.ship and pl.to_global(spot).distance_to(c.ship.global_position) < 70.0:
			clear = false   # (nor your ship's hull at the edge of the picture)
		if clear:
			break
		spot += pl.dir_local(side) * 17.0
	w.global_position = pl.to_global(spot.normalized() * (pl.radius + w.floor_at(spot) + 0.05))
	w.velocity = Vector3.ZERO
	for i in 30:
		await process_frame
	var dp: Node = c.deposits
	dp.deps.clear()
	for k in dp.get_children():
		if k is MeshInstance3D and k.material_override == dp._mat:
			k.queue_free()
	if not dp.digger:
		dp.toggle_digger()
	w.heading = -w.heading   # (away from the trees: the pit in the sun)
	c.cam.foot_zoom = 1.25
	c.cam._pitch = 0.5
	for i in 20:
		await process_frame
	w.drive = {"fire": true}
	var h0: Vector3 = w.heading
	for i in 300:   # (five seconds of digging, swept from side to side: a trench; its heat kept down)
		dp.heat = minf(dp.heat, 0.5)
		w.heading = h0.rotated(u, sin(i / 300.0 * TAU) * 0.5)
		await process_frame
	w.heading = h0
	w.global_position -= h0 * 3.0   # (back from the edge, looking down into it)
	c.cam._pitch = 0.62
	c.cam.foot_zoom = 1.0
	w.drive = {}
	var vx: Node = w.planet.voxels   # (the carved ground meshed: the shot shows it all)
	var t0 := Time.get_ticks_msec()
	while vx and vx.building() and Time.get_ticks_msec() - t0 < 15000:
		await process_frame
	w.drive = {"fire": true}
	dp.heat = 0.55
	c.target = null   # (nor the planet's window over the pit)
	await _snap("space3d_digging", 0.3)
	w.drive = {}
	if dp.digger:
		dp.toggle_digger()   # (the rifle again: the next shots aren't the digger's)
	c.target = null          # (nor the target's window, in the town's)


## Building: a Minoan house put up on open ground by the builder (BuildKit's
## pieces) - foundations, walls, a door and windows, a porch of red columns
## under a triangle roof, front steps, a brazier inside - and the builder in
## hand, a window's preview green on the house's open edge.
func _building3d(c: Node) -> void:
	var CB = load("res://scripts/world/build/cosmos_builds.gd")
	var BK = load("res://scripts/world/build/build_kit.gd")
	var TU = load("res://scripts/ui/toolbar_use.gd")
	var w: Node3D = c.walker
	var pl: Node3D = w.planet
	var u: Vector3 = w.up()
	var side: Vector3 = pl.dir_local(w.heading.cross(u).normalized())   # (planet-local, as the spots)
	u = pl.dir_local(u)
	var spot: Vector3 = pl.to_local(w.global_position) - side * 70.0
	var start := spot
	var best_v := INF
	var best := spot
	for tries in 80:   # (open, level ground above the sea, no tree near: the most level of those tried)
		var cand: Vector3 = start + side.rotated(u, tries * 2.4) * (tries * 8.0)
		var h0: float = pl.shape.height(cand.normalized())
		if h0 < 1.2 or pl.shape.cleared(cand.normalized()):
			continue
		var tree := false
		for rk in pl.rocks_near(cand, 22.0):
			if float(rk[2]) > 2.0:
				tree = true
		if tree:
			continue
		var worst := 0.0
		for k in 16:
			var q: Vector3 = cand + side.rotated(u, k * TAU / 16.0) * (8.0 + 6.0 * (k % 2))
			worst = maxf(worst, absf(pl.shape.height(q.normalized()) - h0))
		if worst < best_v:
			best_v = worst
			best = cand
	spot = best
	CB.give({"stone": 400, "timber": 100, "marble": 100, "bronze_ingots": 50})
	var b: Node = c.builds
	b._sync_t = 1e9
	b.planet = pl
	var at: Vector3 = pl.to_global(spot.normalized() * (pl.radius + pl.shape.height(spot.normalized())))
	b.aim_frame = b.new_frame(at, w.heading)
	b.aim_frame.origin += b.aim_frame.basis.y * b._new_top(at, b.aim_frame, "sq")
	w.global_position = pl.global_transform * (b.aim_frame * Vector3(3.0, 1.0, 2.0))   # (in the middle of the plot while it's built: every piece within the builder's reach)
	w.velocity = Vector3.ZERO
	var P := func(t: String, p: Vector3, r := 0) -> Dictionary:
		return {"t": t, "p": [p.x, p.y, p.z], "r": r, "m": 1, "s": "minoa", "c": 0}
	b.place(null, P.call("foundation", Vector3.ZERO), true)
	var st: Node = b.structures[-1]
	for q in [Vector3(4, 0, 0), Vector3(8, 0, 0), Vector3(0, 0, 4), Vector3(4, 0, 4), Vector3(8, 0, 4)]:
		b.place(st, P.call("foundation", q), true)
	var tri: Dictionary = st.plan.snap("foundation_tri", Vector3(-3.0, 0, 2.0))
	b.place(st, tri.merged({"m": 1, "s": "minoa", "c": 0}), true)
	var keys := {}
	for p in st.plan.pieces:
		if str(p["t"]) == "foundation":
			for e in BK.edges(p):
				keys[BK.key(e[2])] = int(keys.get(BK.key(e[2]), 0)) + 1
	for p in st.plan.pieces.duplicate():
		if str(p["t"]) != "foundation":
			continue
		for e in BK.edges(p):
			var m: Vector3 = e[2]
			if int(keys[BK.key(m)]) > 1 or (m.x < -1.0 and m.z > 3.0) or (m.z < -1.0 and absf(m.x) < 0.1):
				continue   # (open to the porch; the front's left window left for the builder)
			var t := "wall"
			if m.z < -1.0:
				t = "door" if absf(m.x - 4) < 0.1 else "window"
			elif m.z > 5.0 and absf(m.x - 4) < 0.1:
				t = "window"
			elif m.x > 9.0 and m.z > 3.0:
				t = "arch"
			b.place(st, P.call(t, m, BK.r_facing(e[3])), true)
	b.place(st, st.plan.snap("steps", Vector3(4, -0.3, -2.8)).merged({"m": 1, "s": "minoa", "c": 0}), true)
	var tri_at: int = st.plan.pieces.find_custom(func(p): return str(p["t"]) == "foundation_tri")
	for q in BK.corners(st.plan.pieces[tri_at]):
		b.place(st, P.call("pillar", q), true)
	for q in [Vector3(0, 0, 0), Vector3(4, 0, 0), Vector3(8, 0, 0), Vector3(0, 0, 4), Vector3(4, 0, 4), Vector3(8, 0, 4)]:
		b.place(st, P.call("floor", q + Vector3(0, BK.WALL_H, 0)), true)
	b.place(st, {"t": "roof_tri", "p": [tri["p"][0], BK.WALL_H, tri["p"][2]], "r": tri["r"], "m": 1, "s": "minoa", "c": 0}, true)
	for k in 3:
		b.place(st, P.call("railing", Vector3(k * 4.0, BK.WALL_H, -2.0), 6), true)
	b.place(st, P.call("lamp", Vector3(2.0, 0, 1.0)), true)
	b.place(st, P.call("pithos", Vector3(9.0, BK.WALL_H, 5.0)), true)
	b.place(st, P.call("lamp", Vector3(1.0, BK.WALL_H, 1.0)), true)
	var fr: Transform3D = st.global_transform
	var wl: Vector3 = pl.to_local(fr * Vector3(-1.0, 0.0, -11.5))
	w.global_position = pl.to_global(wl.normalized() * (pl.radius + w.floor_at(wl) + 0.05))
	w.velocity = Vector3.ZERO
	w.heading = (fr.basis * Vector3(0.12, 0, 1)).normalized()
	w.facing = w.heading
	c.cam.foot_zoom = 1.3
	c.cam._pitch = 0.2
	CB.piece = "window"
	CB.tier = 1
	CB.style = "minoa"
	CB.mode = "place"
	TU._held = "tool:build"
	c.target = null
	var t0 := Time.get_ticks_msec()
	while (st.busy() or not w.on_ground) and Time.get_ticks_msec() - t0 < 10000:
		await process_frame
	await _snap("space3d_building", 2.0)
	TU._held = "tool:rifle"


## Saves the screen as shot `id` (when it's wanted), after `wait` seconds.
func _snap(id: String, wait := 1.5) -> void:
	if not id in _want:
		return
	var t_end := Time.get_ticks_msec() + int(wait * 1000.0)
	while Time.get_ticks_msec() < t_end:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(id + ".png"))
	_done.append(id)


## The 3D preview (Cosmos): an ocean world from its sky, then low over its coast.
func _space3d() -> void:
	galaxy.current_system = galaxy.HOME
	load("res://scripts/world/space/cosmos.gd").arrive_from = ""
	await _set_scene(load("res://scenes/world/cosmos.tscn").instantiate())
	var c: Node = _scene
	while not c.build_settled():
		await process_frame
	c.ship.control = false
	var ocean := 0
	for i in c.planets.size():
		if str(c.planets[i].rec.get("type", "")) == "ocean":
			ocean = i
			break
	c.warp_to(ocean, 1800.0, 0.55, 0.55)
	c.ship.drive = {"throttle": 0.35}
	c.target = c.planets[ocean]
	await _snap("space3d", 3.0)
	# (low over a coast by day: land under you, the sea ahead - the world turns, so looked for)
	var gpl: Node3D = c.planets[ocean]
	var coast := Vector3.ZERO
	var coast_fw := Vector3.ZERO
	var sd0: Vector3 = gpl.sun_dir
	var ax0 := sd0.cross(Vector3.UP).normalized()
	for ti in [0.5, 0.65, 0.8, 0.95]:
		for k0 in 72:
			var d: Vector3 = sd0.rotated(ax0.rotated(sd0, k0 * TAU / 72.0), ti).normalized()
			var h: float = gpl.shape.height(gpl.dir_local(d))
			if h < 2.0 or h > 40.0:
				continue
			var fw0 := d.cross(Vector3.UP).normalized()
			for q in 8:   # (a way along the ground with the sea ahead)
				var fw := fw0.rotated(d, q * TAU / 8.0)
				var a4: float = gpl.shape.height(gpl.dir_local((d * gpl.radius + fw * 600.0).normalized()))
				var a7: float = gpl.shape.height(gpl.dir_local((d * gpl.radius + fw * 1000.0).normalized()))
				var a2: float = gpl.shape.height(gpl.dir_local((d * gpl.radius + fw * 220.0).normalized()))
				if a2 > 3.0 and a4 < -3.0 and a7 < -3.0:   # (land ahead, the sea past it)
					coast = d
					coast_fw = fw
					break
			if coast != Vector3.ZERO:
				break
		if coast != Vector3.ZERO:
			break
	if coast != Vector3.ZERO:
		c.warp_to(ocean, 45.0, 0.0, 0.0, coast)
		c.ship.look_at(c.ship.global_position + coast_fw, coast)   # (the sea ahead)
	else:
		c.warp_to(ocean, 45.0, 0.75)
	c.ship.drive = {"throttle": 0.5}
	c.hud.show_help = false
	await _snap("space3d_ground", 3.0)
	# Landed, on foot among the plants and animals.
	c.warp_to(ocean, 40.0, 0.0, 0.0, c.land_up(ocean))
	c.land()
	for i in 200:
		c.ship._process(1.0 / 30.0)
	c.disembark()
	var wk: Node3D = c.walker   # (out from under the ship: 25 m off, facing on)
	var wu: Vector3 = wk.up()
	var away: Vector3 = wk.global_position - c.ship.global_position
	away = (away - wu * away.dot(wu)).normalized()
	var spot: Vector3 = wk.planet.to_local(wk.global_position + away * 140.0)   # (out past the landing field's bare ground, among the plants)
	wk.global_position = wk.planet.to_global(spot.normalized() * (wk.planet.radius + wk.floor_at(spot) + 0.05))
	wk.heading = away
	c.cam.foot_zoom = 1.6
	for i in 8:
		c._life()
	var w: Node3D = c.walker
	var k := 0
	var gi := 0
	for cr in c.creatures:
		if cr.reach > 4.0:   # (the mushroom mammoths: further off, side by side ahead)
			cr.global_position = w.global_position + w.heading * (48.0 + gi * 14.0) + w.heading.cross(w.up()) * (12.0 - gi * 30.0)
			gi += 1
			continue
		cr.global_position = w.global_position + w.heading * (14.0 + k * 3.0) + w.heading.cross(w.up()) * (k - 3) * 4.0
		k += 1
	c.hud.show_help = true
	await _fine_ground(wk)   # (its plants in round you)
	await _snap("space3d_foot", 2.5)
	if "space3d_rays" in _want:   # (mid-morning among trees, facing the sun through them: its rays)
		await _sun_spot(c, wk, 0.32, "space3d_rays", -0.32)
	if "space3d_sunset" in _want:   # (on dry land where the sun sits just over the horizon, facing it - no tree behind the camera)
		await _sun_spot(c, wk, 0.05, "space3d_sunset", -0.1, true)
	if "space3d_dig" in _want:
		await _dig3d(c)
	if "space3d_digging" in _want:
		await _digging3d(c)
	if "space3d_building" in _want:
		await _building3d(c)
	if "space3d_vein" in _want:
		await _vein3d(c)
	if "space3d_underwater" in _want:
		await _underwater3d(c)
	if "space3d_river" in _want:
		await _river3d(c)
	if "space3d_underwater_up" in _want:
		await _underwater_up3d(c)
	var clock0: float = root.get_node("Galaxy").time   # (the weather's shots wind the clock: back after them)
	if "space3d_storm" in _want:
		await _weather3d(c, "ocean", "space3d_storm", true)
	if "space3d_snow" in _want:
		await _weather3d(c, "ice", "space3d_snow", false)
	if "space3d_bridge" in _want:
		await _bridge3d(c, c.walker)
	if "space3d_road" in _want:   # (to another world maybe: after the shots that stay on this one)
		await _road3d(c, c.walker)
	if root.get_node("Galaxy").time != clock0:
		root.get_node("Galaxy").time = clock0
		for i in 10:   # (the worlds back where they were)
			await process_frame
	# A town: the palace's court, its colonnade, the people.
	var ti := -1
	var tk := 0   # (the city most in daylight, of any planet)
	var best := -2.0
	for pi in c.planets.size():
		for n in c.planets[pi].towns.size():
			var sun: float = (c.planets[pi].towns[n]["dir"] as Vector3).dot(c.planets[pi].sun_local) + (2.0 if str(c.planets[pi].towns[n]["kind"]) == "city" else 0.0)   # (a city: its palace, its ore buyer)
			print("TOWN %s %s sun %.2f" % [c.planets[pi].name, c.planets[pi].towns[n]["name"], sun])
			if sun > best:
				best = sun
				ti = pi
				tk = n
	if ti >= 0:
		var tpl: Node3D = c.planets[ti]
		var gt: float = root.get_node("Galaxy").time   # (its world turned to put the town in the morning sun - the worlds held still meanwhile)
		tpl.spin_phase += tpl.morning_turn(tpl.towns[tk]["dir"], gt, tpl.spin_angle(gt)) - tpl.spin_angle(gt)
		for i in 5:
			await process_frame
		var txf: Transform3D = load("res://scripts/world/life/cosmos_town.gd").frame(tpl.towns[tk], tpl.radius)
		w.drive = {}
		w.set_deck(null)
		w.planet = tpl
		w.global_position = tpl.to_global(txf * Vector3(8, 0.3, 4))
		w.heading = (tpl.global_basis * txf.basis) * Vector3(-1, 0, -0.35).normalized()
		w.velocity = Vector3.ZERO
		for i in 300:
			c._towns_tick()
			await process_frame
			var tw = c._towns.get(tpl, [null, null, null])[tk]
			if tw and tw.built and c.citizens.size() >= 6:
				break
		for x in c.creatures:
			if is_instance_valid(x):
				x.queue_free()
		var tw2 = c._towns.get(tpl, [])[tk]
		var people: Array = c.citizens.filter(func(x): return x.town == tw2 and not x.role in ["vendor", "courier", "pilot"])
		for n in mini(people.size(), 5):   # (a few of its people in view)
			people[n].global_position = tw2.to_global(Vector3(-2.0 - n * 2.6, 0.0, 1.0 - (n % 2) * 3.0 - n))
		c.cam.foot_zoom = 2.2
		c.sandbox.scan_marks = []   # (an earlier shot's scan: its labels not over the court)
		c.target = null
		await _snap("space3d_town", 3.0)
		if "space3d_town_night" in _want:   # (the same city by night: its world turned on, its lamps lit along an avenue)
			var sp0: float = tpl.spin_phase
			var td: Vector3 = tpl.towns[tk]["dir"]
			var b0: Basis = tpl.global_basis
			var nbest := 0.0
			var nbk := INF
			for nk in 720:
				var na := TAU * nk / 720.0
				var ne: float = (b0 * (Basis(Vector3.UP, na) * td)).dot(tpl.sun_dir)
				if absf(ne + 0.4) < nbk:
					nbk = absf(ne + 0.4)
					nbest = na
			tpl.spin_phase += nbest
			w.global_position = tw2.to_global(Vector3(1.5, 0.3, 78))
			w.heading = (tw2.global_basis * Vector3(-0.04, 0, -1)).normalized()
			w.velocity = Vector3.ZERO
			c.cam.foot_zoom = 1.5
			for i in 30:
				await process_frame
			await _snap("space3d_town_night", 3.5)
			tpl.spin_phase = sp0
			for i in 10:
				await process_frame
		# Its people up close: the ore buyer by the landing field, a guard, the androids.
		var kil: Array = c.citizens.filter(func(x): return x.town == tw2 and x.role == "vendor")
		if not kil.is_empty():
			var kp: Vector3 = tw2.to_local(kil[0].global_position)
			var crew: Array = []
			for want_w in ["rifle", "bow", "axe"]:
				var one: Array = c.citizens.filter(func(x): return x.town == tw2 and x.model_id == "minoan" and x.weapon == want_w)
				if not one.is_empty():
					crew.append(one[0])
			var gd: Array = c.citizens.filter(func(x): return x.town == tw2 and x.model_id == "guard")
			if not gd.is_empty():
				crew.append(gd[0])
			var me_tl: Vector3 = kp + Vector3(0.5, 0.0, 6.0)
			for n in crew.size():
				var at_tl: Vector3 = kp + Vector3(-1.6 - n * 1.5, 0.0, 2.0 + (n % 2) * 1.4)
				crew[n]._wait = 99.0
				crew[n].global_position = tw2.to_global(at_tl)
				crew[n].facing = (me_tl - at_tl).normalized()   # (turned to you)
			kil[0].facing = (me_tl - kp).normalized()
			w.global_position = tw2.to_global(me_tl + Vector3(0, 0.3, 0))
			w.heading = (tw2.global_basis * Vector3(-0.45, 0, -1)).normalized()
			c.cam.foot_zoom = 0.62
			await _snap("space3d_people", 3.0)
		# Inside: the palace's throne room (its throne, the griffins painted behind it).
		w.global_position = tw2.to_global(Vector3(-27.5, 0.2, -15.15))
		w.heading = (tw2.global_basis * Vector3(-1, 0, 0.12)).normalized()
		w.velocity = Vector3.ZERO
		c.cam.foot_zoom = 0.55
		for i in 10:
			await process_frame
		await _snap("space3d_inside", 2.0)
		# Climbing: up the west wing's wall from the court (Space against it, W up).
		if "space3d_climb" in _want:
			var face := Vector3.ZERO   # (a tall wall with open ground before its east face, in the sun)
			for b in tw2._solids:
				if not (b is AABB) or b.size.y < 4.0 or b.size.y > 9.0 or b.size.z < 4.0 or b.position.y > 0.3:
					continue
				var p: Vector3 = Vector3(b.end.x + 1.2, 0.1, b.get_center().z)
				if tw2.push(p, 0.6).length() < 0.01 and tw2.floor_top(p) < 0.3 and not tw2.indoors(p) \
						and tw2.push(p + Vector3(3, 0, 0), 0.6).length() < 0.01:
					face = p
					break
			w.global_position = tw2.to_global(face)
			w.velocity = Vector3.ZERO
			w.drive = {"move": Vector2(0, 1)}
			for i in 60:
				w.heading = -tw2.global_basis.x
				await process_frame
			w.drive = {"move": Vector2(0, 1), "jump": true}
			await process_frame
			await process_frame
			w.drive = {"move": Vector2(0, 1)}
			for i in 70:
				w.heading = (-tw2.global_basis.x + tw2.global_basis.z * 0.6).normalized()   # (the camera off to its side: the climber's arms and legs)
				await process_frame
			w.drive = {}
			await _snap("space3d_climb", 0.0)
			w.climbing = false
		# Below: a dungeon's dead (a place of its own) - then a cave (the planet's own ground).
		var dg_site: Dictionary = {}
		for e in c.dungeons_of(tpl):
			if e[0]["kind"] == "dungeon":
				dg_site = e[0]
				break
		if not dg_site.is_empty():
			var key: String = c._chest_key(tpl, dg_site)
			for i in 300:
				c._dungeon_life(tpl, dg_site["dungeon"]["mouth"])
				if c._dungeon_live.has(key) and c._dungeon_live[key]["woke"]:
					break
				await process_frame
			var dg = c._dungeon_live[key]["node"]
			var room: Rect2 = dg.rooms[1][0] if dg.rooms.size() > 1 else dg.rooms[0][0]
			var me_at := Vector3(room.position.x + 2.8, 0.05, room.end.y - 2.8)   # (by a corner, looking across the room)
			w.global_position = dg.to_global(me_at)
			w.heading = (dg.global_basis * Vector3(1, 0, -1)).normalized()
			w.facing = w.heading
			w.velocity = Vector3.ZERO
			w.hp = 100000.0
			var foes: Array = c.npcs.filter(func(x): return is_instance_valid(x) and x.get("dungeon") == dg)
			var picks: Array = foes.filter(func(x): return x.role == "skeleton").slice(0, 2) + foes.filter(func(x): return x.role == "demon").slice(0, 1)
			for n in picks.size():
				var pose_at := Vector3(room.get_center().x + (n - 1) * 2.2, 0.0, room.get_center().y + (n - 1) * 1.2)
				picks[n].global_position = dg.to_global(pose_at)
				picks[n].facing = (me_at - pose_at).normalized()
				picks[n].global_basis = Basis.looking_at(dg.global_basis * picks[n].facing, dg.global_basis.y)
				picks[n].set_process(false)   # (posed for the picture: upright on its floor, turned to you)
			c.cam.foot_zoom = 0.7
			for i in 30:
				await process_frame
			await _snap("space3d_dungeon", 1.5)
			for x in picks:
				if is_instance_valid(x):
					x.set_process(true)
			w.hp = 100.0
		var cave_site: Dictionary = {}
		for e in c.dungeons_of(tpl):
			if e[0]["kind"] == "cave" and not e[0]["under"]:
				cave_site = e[0]
				break
		if not cave_site.is_empty():
			var cv: Dictionary = cave_site["cave"]
			var ch: Array = cv["chambers"][int(cv["deepest"])]
			var cm: Vector3 = ch[0]
			var cr: float = ch[1]
			var u := cm.normalized()
			var t1 := u.cross(Vector3.UP if absf(u.y) < 0.9 else Vector3.RIGHT).normalized()
			var me_l: Vector3 = c.cave_floor(tpl, cm - t1 * cr * 0.2)
			w.global_position = tpl.to_global(me_l + u * 0.05)
			w.heading = tpl.dir_world(t1)
			w.facing = w.heading
			w.velocity = Vector3.ZERO
			w.hp = 100000.0
			c._cave_life(tpl, cm)
			var foes: Array = c.npcs.filter(func(x): return is_instance_valid(x) and x.get("in_cave") and x.global_position.distance_to(w.global_position) < cr * 3.0)
			var picks: Array = foes.filter(func(x): return x.role == "skeleton").slice(0, 1) + foes.filter(func(x): return x.label == "Demon lord").slice(0, 1)
			for n in picks.size():
				var at: Vector3 = c.cave_floor(tpl, cm + t1 * cr * 0.25 + t1.cross(u) * (n - 0.5) * 3.6)
				picks[n].global_position = tpl.to_global(at)
				picks[n].facing = tpl.dir_world((me_l - at - u * (me_l - at).dot(u)).normalized())
				picks[n].global_basis = Basis.looking_at(picks[n].facing, tpl.dir_world(u))
				picks[n].set_process(false)   # (posed for the picture: on its floor, turned to you)
			c.cam.foot_zoom = 0.85
			for i in 120:   # (the cave's ground meshed round you)
				await process_frame
				if tpl.voxels and not tpl.voxels.building() and i > 30:
					break
			await _snap("space3d_cave", 1.5)
			for x in picks:
				if is_instance_valid(x):
					x.set_process(true)
			w.hp = 100.0
		w.planet = c.planets[ocean]
		c.embark()
	# A pirate raid in space.
	c.board()
	c.ship.take_off()
	for i in 90:
		await process_frame
	c.warp_to(ocean, 9000.0, 0.6)
	c._life_rng.seed = 3
	c._pirate_cd = 0.0
	c._traffic()
	for x in c.npc_ships:
		if is_instance_valid(x) and x.kind == "pirate":
			c.target = x
			x.global_position = c.ship.global_position - c.ship.global_basis.z * 900.0 + c.ship.global_basis.x * 60.0 + c.ship.global_basis.y * 40.0
			x.set_process(false)   # (held still for the picture: where the notes point)
	c.ship.drive = {"fire": true}
	for i in 40:
		await process_frame
	await _snap("space3d_fight", 1.0)
	for x in c.npc_ships:
		if is_instance_valid(x):
			x.set_process(true)
	c.ship.drive = {}
	# A space monster at its lair.
	if not c.lairs.is_empty():
		for x in c.npc_ships:
			if is_instance_valid(x):
				x.queue_free()
		c.npc_ships.clear()
		var lr: Node3D = c.lairs[0]
		c.ship.global_position = lr.global_position + Vector3(900, 120, 300)
		c.ship.look_at(lr.global_position, Vector3.UP)
		c.cam._q = c.ship.global_basis.get_rotation_quaternion()
		c._lairs_tick()
		var mon = lr.monster
		for i in 200:
			await process_frame
			if mon and mon.built:
				break
		mon.global_position = c.ship.global_position - c.ship.global_basis.z * mon.length * 1.6
		mon.look_at(c.ship.global_position, Vector3.UP)
		c.target = mon
		await _snap("space3d_monster", 2.5)
	# Docked: the hangar.
	for x in c.npc_ships:
		if is_instance_valid(x):
			x.queue_free()
	c.npc_ships.clear()
	c._pirate_cd = 9999.0
	c._place_ship()
	c.dry_run = true
	# Manual docking: over the pad the station gave you, coming down on the thrusters.
	c.request_dock()
	var st: Node3D = c.dock_station
	var xf: Transform3D = st.pad_transform(c.dock_pad)
	var out: Vector3 = (xf.origin - st.global_position)
	out = (out - xf.basis.y * out.dot(xf.basis.y)).normalized()
	var at: Vector3 = xf.origin + xf.basis.y * 75.0 + out * 170.0
	c.ship.global_transform = Transform3D(c._level(-out, xf.basis.y), at)
	c.ship.velocity = Vector3.ZERO
	c.ship.drive = {"throttle": 0.03, "lift": -0.1}
	c.cam.follow(1.0)
	await _snap("space3d_pad", 2.0)
	c.ship.drive = {}
	c.request_dock(true)
	while not (c.docked and c._dock.is_empty()):
		await process_frame
	var h = c.hangar
	while not (h.built and h._spawned >= h._staff.size()):
		await process_frame
	c.disembark()   # (down the ramp onto the port's hall)
	# (out from the ship's side toward the concourse: the hall's wall, its doors and windows, the ship behind)
	var foot: Vector3 = h.to_local(c.walker.global_position)
	c.walker.global_position = h.to_global(Vector3(h.xa - 38.0, 0, foot.z + 14.0))
	c.walker.set_deck(h)
	c.walker.heading = h.global_basis.x
	c.cam.foot_zoom = 2.2
	c.cam._pitch = 0.08   # (level: the wall's height, its doors and windows)
	for i in 30:
		await process_frame
	await _snap("space3d_hangar", 2.5)
	# The bar: its keeper, E to talk.
	var bt: Dictionary = h.people.filter(func(q): return q["role"] == "bartender")[0]
	var bn: Node3D = bt["node"]
	c.cam.foot_zoom = 2.0
	c.cam._pitch = 0.2
	for kb in 8:   # (beside the keeper, facing him - the first way round him where the camera has room: no terminal at its back)
		var dir := Vector3(0.25, 0, 1).normalized().rotated(Vector3.UP, kb * TAU / 8.0)
		c.walker.global_position = h.to_global(bn.position + dir * 3.6)
		c.walker.set_deck(h)
		c.walker.heading = h.global_basis * (-dir)
		for i in 30:
			await process_frame
		if c.cam.global_position.distance_to(c.walker.global_position) > 3.0:
			break
	await _snap("space3d_port", 2.0)
	if "space3d_fined" in _want:   # (a fine owed to the station's empire: its harbour office's page - services refused, the fine to pay)
		var Law = load("res://scripts/world/space/cosmos_law.gd")
		var femp := str(h.station.record.get("empire", ""))
		Law.issue_empire_fine(femp, 500, "trespassing aboard their ships")
		c.open_service(8)
		await _snap("space3d_fined", 1.0)
		c._station_menu.close()
		load("res://scripts/world/game/cosmos_game.gd").extra.erase("fines")
	# Aboard a trader down on this platform's lift: its hold, the doorway on to its quarters.
	var NpcShip = load("res://scripts/world/space/cosmos_npc_ship.gd")
	var st2 = h.station
	var pd = null
	for p in st2.pads:
		if int(p.get("platform", -1)) == h.platform and (p.get("owner") == null or not is_instance_valid(p.get("owner"))):
			pd = p
	if pd != null:
		var tr = NpcShip.new()
		tr.setup("trader", c, 3, "minoa")
		c.world.add_child(tr)
		tr.park(st2, pd)
		tr._pad_stay = 9999.0
		c.npc_ships.append(tr)
		var inn = tr.make_interior()
		while not inn.built:
			await process_frame
		if inn.ok:
			var hold: Array = inn.rooms[inn.rooms.size() - 1]
			c.walker.global_position = inn.to_global(Vector3(0, inn.sill, float(hold[1]) + 5.0))
			c.walker.set_deck(inn)
			c.walker.heading = -tr.global_basis.z
			c.walker.facing = -tr.global_basis.z   # (its back to you: looking on into the ship)
			c.cam.foot_zoom = 1.0
			c.cam._pitch = 0.12
			for i in 40:
				await process_frame
			await _snap("space3d_trader", 2.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## A new game's start: on foot on Amnissos by a city's landing field - its ore buyer,
## courier's office and local pilot beside you - the tutorial's panel, the scanner's marks.
func _start3d() -> void:
	var CG = load("res://scripts/world/game/cosmos_game.gd")
	CG.ensure()   # (a game first: the scene would make a fresh one, without the start)
	var keep: Dictionary = CG.extra.duplicate(true)
	CG.start_on_foot()
	galaxy.current_system = galaxy.HOME
	load("res://scripts/world/space/cosmos.gd").arrive_from = ""
	await _set_scene(load("res://scenes/world/cosmos.tscn").instantiate())
	var c: Node = _scene
	while not c.build_settled():
		await process_frame
	for i in 240:   # (the city built round you, its people out)
		await process_frame
		if c.citizens.filter(func(x): return is_instance_valid(x) and x.role in ["vendor", "courier", "pilot"]).size() >= 3:
			break
	c.walker.heading = -c.walker.heading
	c.cam.foot_zoom = 2.4
	c.cam._pitch = 0.15
	for i in 30:
		await process_frame
	c.sandbox.scan()
	await _snap("space3d_start", 2.5)
	CG.extra = keep


func _set_scene(n: Node) -> void:
	if paused:
		paused = false
	if is_instance_valid(_scene):
		_scene.queue_free()
		await process_frame
		await process_frame
	_scene = n
	if n:
		root.add_child(n)
		current_scene = n


## A road between the towns, a caravan coming along it (CosmosRoads, CosmosCaravans):
## on the walker's world, its stretch most in the sun.
func _road3d(c: Node, wk: Node3D) -> void:
	var CC = load("res://scripts/world/life/cosmos_caravans.gd")
	var CR = load("res://scripts/world/life/cosmos_roads.gd")
	var pl: Node3D = wk.planet
	var lit := -2.0
	var when: float = root.get_node("Galaxy").time
	var t0c := when
	for p in c.planets:   # (a green world's road (olives along it) and an hour it runs in daylight)
		if p.towns.size() < 2 or str(p.rec.get("type", "")) != "ocean":
			continue
		var net: Array = CR.network(p.shape, p.towns)
		for k in 48:   # (its turn: a day in some 20 min - looked at every 2)
			var t: float = t0c + k * 120.0
			var sun_t: Vector3 = p.sun_local_at(t, c.planet_places(c.system_id, t)[str(p.rec["id"])])
			for r in net:
				for f in [0.2, 0.35, 0.5, 0.65, 0.8]:
					var sun: float = (CR.point(r, float(r["length"]) * f) as Vector3).dot(sun_t)
					if sun > lit:
						lit = sun
						pl = p
						when = t
	if when != root.get_node("Galaxy").time:
		root.get_node("Galaxy").time = when
		for i in 10:   # (the worlds moved round their orbits to then)
			await process_frame
	wk.drive = {}
	wk.set_deck(null)
	wk.planet = pl
	var roads: Node = CR.of(c)
	var tw: Vector3 = pl.towns[0]["dir"]
	wk.global_position = pl.to_global(tw * (pl.radius + maxf(pl.shape.height(tw), 0.0) + 2.0))
	c._shift_origin(true)
	var t0 := Time.get_ticks_msec()
	while roads.roads_of(pl).is_empty() and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	var rl: Array = roads.roads_of(pl)
	if rl.is_empty():
		push_warning("space3d_road: no roads on the walker's world")
		return
	var best := -2.0
	var rk := 0
	var rs := 0.0
	for k in rl.size():
		var L: float = rl[k]["length"]
		for f in [0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8]:
			var sun: float = (CR.point(rl[k], L * f) as Vector3).dot(pl.sun_local) - (1.0 if _tree_near(pl, pl.to_global((CR.point(rl[k], L * f) as Vector3) * pl.radius), 14.0) else 0.0)
			if sun > best:
				best = sun
				rk = k
				rs = L * f
	var road: Dictionary = rl[rk]
	var d0: Vector3 = CR.point(road, rs)
	var along: Vector3 = CR.point(road, rs + 30.0) - d0
	along = (along - d0 * along.dot(d0)).normalized()
	var side: Vector3 = d0.cross(along).normalized()
	var put := func(d: Vector3, heading: Vector3) -> void:
		wk.global_position = pl.to_global(d * (pl.radius + wk.floor_at(d * pl.radius) + 0.05))
		wk.heading = pl.dir_world(heading)   # (planet-local, as the road)
		wk.facing = wk.heading
		wk.velocity = Vector3.ZERO
		c._shift_origin(true)
	put.call((d0 * pl.radius + side * 6.0).normalized(), along)
	var world: Dictionary = CC.world_of(pl)
	for i in 300:   # (its travellers set out once you're near its roads)
		if not world.is_empty():
			break
		await process_frame
		world = CC.world_of(pl)
	if world.is_empty():
		await _snap("space3d_road", 2.0)
		return
	var g: Dictionary = {}
	for x in world["groups"]:
		if x["kind"] == "caravan":
			g = x
			break
	if g.is_empty():
		g = c.get_node("Caravans")._new_group(world, pl, rl, rk, 1, rs, "caravan")
	if g["out"]:
		c.get_node("Caravans")._put_away(g)
	# (a stretch of the road with the camera clear of the trees' crowns: the walker off its side,
	# looking back across it - then the caravan brought up to there)
	c.cam.foot_zoom = 2.6
	c.cam._pitch = 0.2
	c.hud.show_help = false
	var rs2 := rs
	for off in [0.0, 18.0, -18.0, 36.0, -36.0, 54.0, -54.0, 72.0, -72.0, 90.0, -90.0, 120.0, -120.0]:
		rs2 = clampf(rs + off, 30.0, float(road["length"]) - 30.0)
		var dd: Vector3 = CR.point(road, rs2)
		var al: Vector3 = CR.point(road, rs2 + 10.0) - dd
		al = (al - dd * al.dot(dd)).normalized()
		var sd: Vector3 = dd.cross(al).normalized()
		along = al
		side = sd
		put.call((dd * pl.radius + sd * 11.0 + al * 4.0).normalized(), (-sd - al * 0.4).normalized())
		await _fine_ground(wk, 300)
		for i2 in 20:
			await process_frame
		var mid: Vector3 = (c.cam.global_position + wk.global_position) * 0.5
		if not _tree_near(pl, c.cam.global_position, 10.0) and not _tree_near(pl, mid, 7.0):
			break
	g["road"] = rk
	g["dir"] = -1
	g["s"] = rs2 + 10.0
	g["halt"] = 0.0
	g["ambush"] = -1.0
	for i3 in 150:   # (its people out and coming along)
		await process_frame
	await _snap("space3d_road", 4.0)
	c.hud.show_help = true


## A road's bridge over the sea (CosmosRoads' bridges - road_bridges.gd) on the walker's
## world: from its beach by day - its arches on their piers, the parapets, the lamps at its end.
func _bridge3d(c: Node, wk: Node3D) -> void:
	var CR = load("res://scripts/world/life/cosmos_roads.gd")
	var pl: Node3D = wk.planet
	var roads: Node = CR.of(c)
	var t0 := Time.get_ticks_msec()
	while (roads.roads_of(pl).is_empty() or not CR._decks.has(CR._pid(pl))) and Time.get_ticks_msec() - t0 < 40000:
		await process_frame
	var rl: Array = roads.roads_of(pl)
	var pick: Array = []   # (over the sea, a few arches long: the longest under 400 m)
	for k in rl.size():
		for br in rl[k].get("bridges", []):
			var L: float = (rl[k]["cum"] as PackedFloat32Array)[int(br["i1"])] - (rl[k]["cum"] as PackedFloat32Array)[int(br["i0"])]
			if absf(float(br["wl"])) < 0.05 and L < 400.0 and (br["piers"] as PackedFloat32Array).size() >= 3 and (pick.is_empty() or L > float(pick[2])):
				pick = [k, br, L]
	if pick.is_empty():
		push_warning("space3d_bridge: no bridge over the sea on the walker's world")
		return
	var road: Dictionary = rl[pick[0]]
	var br: Dictionary = pick[1]
	var cum: PackedFloat32Array = road["cum"]
	var R: float = pl.radius
	var piers: PackedFloat32Array = br["piers"]
	var sp: float = piers[1]   # (its second pier: an arch either side, the bank behind)
	var dp: Vector3 = CR.point(road, sp)
	var al: Vector3 = CR.point(road, sp + 6.0) - CR.point(road, sp - 6.0)
	al = (al - dp * al.dot(dp)).normalized()
	var sd: Vector3 = dp.cross(al).normalized()
	var top: float = CR.deck_along(road, sp)
	# (an hour it's in the sun, low enough for shadows under the arches)
	var when: float = root.get_node("Galaxy").time
	var best := -2.0
	for k in 150:
		var t: float = root.get_node("Galaxy").time + k * 600.0
		var e: float = dp.dot(pl.sun_local_at(t, c.planet_places(c.system_id, t)[str(pl.rec["id"])]))
		var score := -absf(e - 0.6)
		if score > best:
			best = score
			when = t
	root.get_node("Galaxy").time = when
	for i in 10:
		await process_frame
	# (the walker on the beach at its end, the camera off its side, low, looking along its arches)
	var side := 1.0
	var start: Vector3 = CR.point(road, cum[int(br["i0"])] + 6.0)
	for sg in [1.0, -1.0]:
		var q: Vector3 = (start * R + sd * sg * 12.0).normalized()
		if pl.shape.height(q) > 0.3:
			side = sg
			break
	var foot: Vector3 = (start * R + sd * side * 12.0).normalized()
	wk.drive = {}
	wk.velocity = Vector3.ZERO
	wk.global_position = pl.to_global(foot * (R + wk.floor_at(foot * R) + 0.05))
	wk.heading = pl.dir_world(al)
	wk.facing = wk.heading
	c._shift_origin(true)
	c.hud.show_help = false
	await _fine_ground(wk, 300)
	var cam: Camera3D = c.cam
	cam.set_process(false)
	cam.set_physics_process(false)
	var at: Vector3 = (CR.point(road, sp + 12.0) as Vector3) * (R + top * 0.55)
	var eye := Vector3.ZERO
	for off in [30.0, 22.0, 40.0, 14.0, 50.0]:   # (a spot off its side with no tree in the way)
		for dist in [32.0, 26.0, 40.0]:
			var e: Vector3 = (CR.point(road, sp - off) * R + sd * side * dist).normalized()
			e = e * (R + maxf(pl.shape.height(e), 0.0) + top * 0.6 + 1.5)
			var clear := not _tree_near(pl, pl.to_global(e), 6.0)
			for f in [0.12, 0.25, 0.38, 0.5, 0.62, 0.75]:
				clear = clear and not _tree_near(pl, pl.to_global(e.lerp(at, f)), 5.0)
			if clear and eye == Vector3.ZERO:
				eye = e
	if eye == Vector3.ZERO:
		eye = (CR.point(road, sp - 30.0) * R + sd * side * 32.0).normalized()
		eye = eye * (R + maxf(pl.shape.height(eye), 0.0) + top * 0.6 + 1.5)
	cam.global_position = pl.to_global(eye)
	cam.look_at(pl.to_global(at), pl.dir_world(eye.normalized()))
	await _snap("space3d_bridge", 2.5)
	cam.set_process(true)
	cam.set_physics_process(true)
	c.hud.show_help = true


## Until the ground under `wk` is drawn at its finest (its grass and flowers on it) - or `most` frames.
func _fine_ground(wk: Node3D, most := 900) -> void:
	var pl: Node3D = wk.planet
	if pl == null:
		return
	for i in most:
		await process_frame
		if i % 10 != 0:
			continue
		var lp: Vector3 = pl.to_local(wk.global_position)
		var fine := false
		var stack: Array = pl._roots.duplicate()
		while not stack.is_empty():
			var q = stack.pop_back()
			stack.append_array(q.kids)
			if q.shown and q.level >= pl.max_level and q.centre.distance_to(lp) < q.size * 0.75:
				fine = true
				break
		if fine and pl.flora_ready:
			for k in 30:   # (its neighbours in too)
				await process_frame
			return


## A city's landing pads (CosmosLandingField): on foot at its field's edge, morning -
## a shuttle down on its pad, its pilot coming down the ramp, a trader and a courier
## on theirs, the field's tower.
func _field3d() -> void:
	var CG = load("res://scripts/world/game/cosmos_game.gd")
	CG.ensure()
	var keep: Dictionary = CG.extra.duplicate(true)
	CG.start_on_foot()
	galaxy.current_system = galaxy.HOME
	load("res://scripts/world/space/cosmos.gd").arrive_from = ""
	await _set_scene(load("res://scenes/world/cosmos.tscn").instantiate())
	var c: Node = _scene
	while not c.build_settled():
		await process_frame
	for i in 300:
		await process_frame
		if c.citizens.filter(func(x): return is_instance_valid(x) and x.role in ["vendor", "courier", "pilot"]).size() >= 3:
			break
	var w: Node3D = c.walker
	var pl: Node3D = w.planet
	var t: Node3D = null
	for list in c._towns.values():
		for x in list:
			if x != null and x.planet == pl and str(x.site["kind"]) == "city" and (t == null or x.global_position.distance_to(w.global_position) < t.global_position.distance_to(w.global_position)):
				t = x
	if t == null:
		CG.extra = keep
		return
	var gt: float = galaxy.time   # (its world turned to put the town in the morning sun)
	pl.spin_phase += pl.morning_turn(t.site["dir"], gt, pl.spin_angle(gt)) - pl.spin_angle(gt) + 0.35
	var LF = load("res://scripts/world/life/cosmos_landing_field.gd")
	var CH = load("res://scripts/world/space/cosmos_hull.gd")
	var lf = LF.of(c)
	for i in 600:
		await process_frame
		if t.has_node("LandingField") and CH.ready("shuttle", str(t.site["empire"])) and CH.ready("fighter", str(t.site["empire"])):
			break
	var pads: Array = LF.pads_of(t.site)
	var s_down = lf.stage(t, pads[0], LF.APPROACH + 1.0)
	for k in range(2, mini(pads.size(), 5)):
		lf.stage(t, pads[k], LF.APPROACH + 60.0, "trader")
	var key: String = LF.key_of(pl, t.site, pads[0])
	var pilot: Node3D = null
	for i in 900:   # (its pilot out of its door, down the ramp)
		await process_frame
		var r: Dictionary = lf.live.get(key, {})
		var x = r.get("pilot") if not r.is_empty() else null
		if x != null and is_instance_valid(x) and x.get("_off") == 1 and s_down.to_local(x.global_position).y < -1.0:
			pilot = x
			break
	var at: Vector3 = t.to_local(pilot.global_position) if pilot else Vector3(88, 0, -50)
	w.global_position = t.to_global(Vector3(at.x - 9.0, 0.3, at.z + 7.0))
	w.heading = (t.global_basis * Vector3(1.0, 0, -0.75)).normalized()
	w.velocity = Vector3.ZERO
	c.cam.foot_zoom = 2.6
	c.cam._pitch = 0.12
	c.sandbox.scan_marks = []
	c.target = null
	await _snap("space3d_field", 1.0)
	CG.extra = keep


## A city's logistics house (CosmosTown.LOGISTICS): inside, a courier's pilot setting his
## parcel down on its pallet, its clerk at the counter (the courier's office), its racks;
## then a shuttle's pilot finding you aboard his ship - the town's guard walking you out down its ramp.
func _logistics3d() -> void:
	var CG = load("res://scripts/world/game/cosmos_game.gd")
	CG.ensure()
	var keep: Dictionary = CG.extra.duplicate(true)
	CG.start_on_foot()
	galaxy.current_system = galaxy.HOME
	load("res://scripts/world/space/cosmos.gd").arrive_from = ""
	await _set_scene(load("res://scenes/world/cosmos.tscn").instantiate())
	var c: Node = _scene
	while not c.build_settled():
		await process_frame
	for i in 300:
		await process_frame
		if c.citizens.filter(func(x): return is_instance_valid(x) and x.role in ["vendor", "courier", "pilot"]).size() >= 3:
			break
	var w: Node3D = c.walker
	var pl: Node3D = w.planet
	var t: Node3D = null
	for list in c._towns.values():
		for x in list:
			if x != null and x.planet == pl and str(x.site["kind"]) == "city" and (t == null or x.global_position.distance_to(w.global_position) < t.global_position.distance_to(w.global_position)):
				t = x
	if t == null:
		CG.extra = keep
		return
	var gt: float = galaxy.time
	pl.spin_phase += pl.morning_turn(t.site["dir"], gt, pl.spin_angle(gt)) - pl.spin_angle(gt) + 0.35
	var LF = load("res://scripts/world/life/cosmos_landing_field.gd")
	var CH = load("res://scripts/world/space/cosmos_hull.gd")
	var CT = load("res://scripts/world/life/cosmos_town.gd")
	var lf = LF.of(c)
	for i in 600:
		await process_frame
		if t.has_node("LandingField") and CH.ready("shuttle", str(t.site["empire"])) and CH.ready("fighter", str(t.site["empire"])):
			break
	c.sandbox.scan_marks = []
	c.target = null
	var pads: Array = LF.pads_of(t.site)
	# A courier's pilot at the pallet, his parcel in his hands - about to set it down.
	var cp: Dictionary = pads[pads.size() - 1]
	lf.stage(t, cp, LF.APPROACH + 30.0, "courier")
	var ckey: String = LF.key_of(pl, t.site, cp)
	var cx: Node3D = null
	for i in 120:
		await process_frame
		var r: Dictionary = lf.live.get(ckey, {})
		cx = r.get("pilot") if not r.is_empty() and is_instance_valid(r.get("pilot")) else null
		if cx:
			(r["slot"] as Dictionary)["leave"] = galaxy.time + 900.0
			break
	if cx:   # (in through the arch, his parcel in his hands - a step from the pallet)
		var at: Vector3 = CT.PALLET + Vector3(1.5, 0, -1.9)
		cx.set("parcel", "in")
		cx.call("set_carry", true)
		cx.set("stay_at", at)
		cx.set("_stop_t", 30.0)   # (there a while: not set down yet - the shot)
		cx.global_position = t.to_global(at)
		cx.set("facing", Vector3(-0.6, 0, 0.8).normalized())
	w.global_position = t.to_global(Vector3(77.4, 0.4, 28.6))   # (at its far end, looking down it: the pallet, the courier, the counter)
	w.heading = (t.global_basis * Vector3(0.22, 0, -1.0)).normalized()
	w.facing = w.heading
	w.velocity = Vector3.ZERO
	c.cam.foot_zoom = 1.9
	c.cam._pitch = 0.38
	await _snap("space3d_logistics", 2.0)
	if "space3d_fined_city" in _want:   # (a fine owed to the city's empire: its courier's clerk won't deal with you - but takes the fine)
		var clerk: Node3D = null
		for x in c.citizens:
			if is_instance_valid(x) and x.town == t and x.role == "courier":
				clerk = x
		if clerk:
			load("res://scripts/world/space/cosmos_law.gd").issue_empire_fine(str(t.site["empire"]), 500, "trespassing aboard their ships")
			var fc: Vector3 = clerk.get("facing")   # (across his counter from him)
			var side: Vector3 = fc.cross(t.global_basis.y).normalized()
			w.global_position = clerk.global_position + fc * 2.4 + side * 1.5   # (a step to his side: him in sight past you)
			w.velocity = Vector3.ZERO
			w.heading = (-fc - side * 0.8).normalized()
			w.facing = w.heading
			c.cam.foot_zoom = 2.0
			c.cam._pitch = 0.4
			for i in 20:
				await process_frame
			c.sandbox.talk(clerk)
			await _snap("space3d_fined_city", 2.5)
			c._dialogue.hide()
			c._talk_end()
			CG.extra.erase("fines")
	# A shuttle's pilot back aboard, you aboard too: the warning, the guard, out down the ramp.
	if not "space3d_trespass" in _want:
		CG.extra = keep
		return
	var sp: Dictionary = pads[0]
	var key: String = LF.key_of(pl, t.site, sp)
	var s_down = lf.stage(t, sp, LF.APPROACH + 60.0)
	var r0: Dictionary = {}
	var x: Node3D = null
	for i in 300:
		await process_frame
		r0 = lf.live.get(key, {})
		x = r0.get("pilot") if not r0.is_empty() and is_instance_valid(r0.get("pilot")) else null
		if x:
			break
	if x == null or s_down == null:
		CG.extra = keep
		return
	var inn = s_down.make_interior()
	for i in 600:
		await process_frame
		if inn.built:
			break
	w.global_position = inn.to_global(Vector3(0, inn.sill + 0.05, inn.z_aft - 3.5))
	w.set_deck(inn)
	w.velocity = Vector3.ZERO
	(r0["slot"] as Dictionary)["leave"] = galaxy.time
	Engine.time_scale = 6.0   # (his walk back, the warning, the guard's run: hurried along)
	for i in 6000:
		await process_frame
		var tr: Dictionary = r0.get("tres", {})
		if tr.get("said", false) and tr.get("stage", "") == "warn":
			tr["t"] = 99.0   # (the guard called at once)
		if w.get("escort") != null and inn.to_local(w.global_position).z > inn.z_aft + 1.6:
			break
	Engine.time_scale = 1.0
	w.heading = (inn.global_basis * Vector3(0.25, 0, -1)).normalized()
	c.cam.foot_zoom = 2.3
	c.cam._pitch = 0.2
	await _snap("space3d_trespass", 0.35)
	for i in 600:
		await process_frame
		if w.get("escort") == null:
			break
	CG.extra = keep


## Talos's Proteas: the scripts' browser narrowed to the ships, the hulls' code open, checked.
func _proteas() -> void:
	await _set_scene(load("res://scenes/editor/editor.tscn").instantiate())
	var host: Node = _scene
	for i in 120:
		await process_frame
	host.show_tool("proteas")
	var p: Node = null
	for i in 300:
		await process_frame
		p = host.tools.get("proteas")
		if p:
			break
	p._filter.text = "models"
	p._fill_tree()
	p.open_file("res://scripts/world/models/empire_hulls.gd", 60)
	for i in 600:
		await process_frame
		if p._check_task == null and p._index_task < 0 and p._problems.item_count > 0:
			break
	if p._problems.item_count == 0:
		p._show_problems("res://scripts/world/models/empire_hulls.gd", [])   # (its check's result - the compile under -s can lag)
	await _snap("proteas", 1.0)


## Talos's Morpheas: an Athenian ship's code and its preview; a part of it picked
## (the inspector); the debugger paused at a breakpoint inside its build.
func _morpheas() -> void:
	var D = load("res://scripts/editor/morpheas/morpheas_debug.gd")
	await _set_scene(load("res://scenes/editor/editor.tscn").instantiate())
	var host: Node = _scene
	var m: Node = null
	for i in 600:
		await process_frame
		m = host.tools.get("morpheas")
		if m and m._task < 0 and not m._want and not m.view.busy() and not m.view.parts.is_empty():
			break
	m.panels.restore_all()   # (every panel open for the pictures - the code and the dock start closed)
	m.emp = "athens"
	m.select("ship")
	m.params["size"] = "big"
	m._fill_params()
	m._fill_empires()
	m.request_build(0.0)
	var done := func(): return m._task < 0 and not m._want and not m.view.busy() and not m.view.parts.is_empty()
	for i in 600:
		await process_frame
		if done.call():
			break
	m.view.yaw = 0.9
	m.view.pitch = 0.42
	m.view.frame()
	var c: CodeEdit = m.code.edit()
	var at := 0
	for i in c.get_line_count():
		if c.get_line(i).begins_with("static func _athens("):
			at = i
	m.code.goto_line(at + 6)
	m.model.ed.set_left_tab("code")   # (the browser on the generators)
	await _snap("morpheas", 1.0)
	if "morpheas_inspect" in _want:
		var hit: Dictionary = m.view.pick(m.view.size * Vector2(0.5, 0.52))
		hit["ctrl"] = true
		m._on_picked(hit)
		for i in 300:
			await process_frame
			if m._pending_jump.is_empty() and m._task < 0:
				break
		await _snap("morpheas_inspect", 1.0)
	if "morpheas_debug" in _want:
		m.view.highlight(-1)
		var path := str(m.adapter["source"])
		var line := 0
		for i in c.get_line_count():
			if i > at and c.get_line(i).contains("_wings("):
				line = i + 1
				break
		m.code.set_breakpoint(path, line, true)
		m._on_breakpoints(path)
		m.request_build(0.0)
		for i in 600:
			await process_frame
			if D.is_stopped() and m._shown_stop:
				break
		m.dbg.add_watch("m.n")
		m.dbg.refresh_watches()
		await _snap("morpheas_debug", 1.0)
		m.debug_stop()
		for i in 120:
			await process_frame
			if m._task < 0:
				break
	if "morpheas_bones" in _want:
		# The mammoth walking, its skeleton over it, its head's bone picked.
		m.select("mammoth")
		for i in 600:
			await process_frame
			if m._task < 0 and not m._want and not m.view.busy() and m.view.anim._live and m.view.anim.owner_id == "mammoth":
				break
		m.view.anim.put("speed", 1.6)
		m.view.anim.put("idle", false)
		m.view.yaw = 1.2
		m.view.pitch = 0.25
		m.view.frame()
		for i in 90:
			await process_frame
		for b in m.view.shown_bones():
			if str(b["name"]) == "head":
				m.view.select_bone(b["sk"], int(b["bone"]))
				m.inspect.select_bone(b["sk"], int(b["bone"]))
		await _snap("morpheas_bones", 1.0)
	if "morpheas_shaders" in _want:
		# The ship's hull shader edited live (its colour), its material in the inspector.
		m.select("ship")
		for i in 600:
			await process_frame
			if done.call():
				break
		m.view.yaw = 0.9
		m.view.pitch = 0.42
		m.view.frame()
		var hull: Node = m.view.parts[0]["node"]
		m.inspect.select(hull, 0)
		m.mats.open_shader("res://shaders/world/empire.gdshader")
		var sc: CodeEdit = m.code.edit()
		for i in sc.get_line_count():
			if sc.get_line(i).strip_edges() == "ALBEDO = col;":
				sc.set_line(i, "\tALBEDO = col * vec3(0.35, 1.0, 0.55);")
				m.code.goto_line(i + 1)
				break
		for i in 10:
			await process_frame
		for i in 600:
			await process_frame
			if not m.mats.live.busy():
				break
		for it in m.inspect.props.get_root().get_children():
			if str(it.get_text(0)).begins_with("Node") or it.get_text(0) == "Mesh":
				it.collapsed = true
			if str(it.get_text(0)).begins_with("Material"):
				m.inspect.props.scroll_to_item(it, true)
		var ec: CodeEdit = m.code.edit()
		for i in ec.get_line_count():
			if ec.get_line(i).contains("ALBEDO = col * vec3"):
				ec.set_caret_line(i)
				ec.center_viewport_to_caret()
		await process_frame
		await _snap("morpheas_shaders", 1.0)
		m.code.revert("res://shaders/world/empire.gdshader")
	if "morpheas_textures" in _want:
		# A procedural texture in 2D: a planet of the maps, drawn by its shader.
		m.select("tex_planet")
		for i in 600:
			await process_frame
			if done.call() and m.mats.textures.visible:
				break
		for i in 30:
			await process_frame
		await _snap("morpheas_textures", 1.0)
	if "morpheas_model" in _want:
		# Modelling: the Athenian ship's build in ECurves' scene, a solid of yours on it picked; the models in the browser.
		m.mats.show_2d(false)
		var ship_src: String = str((m.adapters.filter(func(a): return a["id"] == "ship")[0] as Dictionary)["source"])
		for l in m.code.breakpoints_of(ship_src):
			m.code.set_breakpoint(ship_src, l, false)   # (the debugger's shot's breakpoint gone: the build runs through)
		m.debug_on = false
		m.emp = "athens"
		m.select("ship")
		m.params["size"] = "big"
		m.request_build(0.0)
		for i in 10:
			await process_frame
		for i in 600:
			await process_frame
			if done.call():
				break
		# the build's parts in ECurves' scene (its collection in the overview), a solid of yours on the hull
		var ed: Node = m.model.ed
		m.focus("model")
		ed.set_left_tab("models")   # (the models' pictures drawn meanwhile)
		var hull: MeshInstance3D = m.model.base_parts()[0]
		var hb: AABB = hull.global_transform * hull.get_aabb()
		ed.add_primitive("cylinder")
		var mine: MeshInstance3D = ed.part
		mine.scale = Vector3(hb.size.x * 0.12, hb.size.y * 0.5, hb.size.x * 0.12)
		mine.global_position = Vector3(hb.get_center().x, hb.end.y - hb.size.y * 0.1, hb.get_center().z - hb.size.z * 0.12)
		mine.name = "Mast"
		ed._fill_parts()
		for i in 1500:
			await process_frame   # (the models' pictures in: made while the list is shown)
			var th: Node = ed._thumbs
			if i > 120 and th != null and th._queue.is_empty() and str(th._busy) == "":
				break
		ed.view.yaw = 0.9
		ed.view.pitch = -0.42
		ed.frame_all()
		ed.select_part(mine)
		for i in 30:
			await process_frame
		await _snap("morpheas_model", 1.0)
		ed.dirty = false
	if "morpheas_recipe" in _want:
		# A recipe: the Athenian ship, a box of yours, studs scattered over everything and the whole bent up -
		# its hull following a hand-drawn outline (a guide); the Steps tab listing it.
		m.mats.show_2d(false)
		m.debug_on = false
		m.emp = "athens"
		m.select("ship")
		m.params["size"] = "small"
		m.seed = 119466
		m._seed_box.set_value_no_signal(m.seed)
		m.request_build(0.0)
		for i in 10:
			await process_frame
		for i in 600:
			await process_frame
			if done.call():
				break
		var red: Node = m.model.ed
		var box: MeshInstance3D = red.add_primitive("box")
		box.scale = Vector3(2, 0.6, 3)
		box.position = Vector3(0, 2.2, 3)
		red.curve_tools.add_curve({"kind": "spline", "ctrl": PackedVector3Array([Vector3(0, 0, -13), Vector3(2.5, 0, -7), Vector3(5.5, 0, 0), Vector3(3.5, 0, 6), Vector3(1.8, 0, 11)]), "closed": false, "n": Vector3.UP, "name": "outline"})
		var si: int = m.recipe.add_code("res://scripts/world/assets/modifiers/scatter_studs.gd")
		m.recipe.set_param(si, "over", "surface")
		m.recipe.set_param(si, "count", 160)
		m.recipe.set_param(si, "size", 0.35)
		var bi: int = m.recipe.add_code("res://scripts/world/assets/modifiers/bend_along.gd")
		m.recipe.set_param(bi, "bend", 30.0)
		m.recipe.set_param(bi, "taper", 0.7)
		m.model.set_stage("code")
		(m.find_child("ToolTabs", true, false) as TabContainer).current_tab = 2
		m.steps_panel._pick(bi)
		for i in 900:
			await process_frame
			if i > 30 and done.call() and not m.recipe.busy():
				break
		red.view.yaw = 0.9
		red.view.pitch = -0.32
		m.view.frame()
		red.view.dist *= 0.62   # (the ship's length across most of the view)
		red.view.update_camera()
		for i in 30:
			await process_frame
		await _snap("morpheas_recipe", 1.0)
		red.dirty = false
