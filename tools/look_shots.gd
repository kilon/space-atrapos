extends SceneTree
## Look shots: the automaton, a Minoan town's people, its buildings and the animals of its world (each species of
## the planet and the forest sheet's twelve, put down outside the town: whole, and its head), in the game as it's
## played (the home system's ocean world, its first city) - pictures to judge the graphics by, before and after.
##   godot --path . --position 0,30 --resolution 1600x900 -s tools/look_shots.gd -- --bot --mute --window-at=0,30 --out=DIR [--tag=a] [automaton] [npcs] [town] [creatures]
## (no section named: all of them). Use a scratch XDG_DATA_HOME. Class names loaded at run time (a -s script).
var out := ""
var tag := "a"
var cam: Camera3D
var c: Node
var words: Array = []


func want(w: String) -> bool:
	return words.is_empty() or w in words

func _initialize() -> void:
	_run()

func shot(name: String) -> void:
	for i in 12:
		cam.make_current()
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, tag, name])
	print("SHOT ", name)

## The camera `dist` from `target` (a world point), `yaw` round its up, `pitch` above it; looking at it.
func aim(target: Vector3, up: Vector3, fwd: Vector3, dist: float, yaw: float, pitch: float, fov := 40.0) -> void:
	var f := (fwd - up * fwd.dot(up)).normalized()
	var r := f.cross(up).normalized()
	var dir := (f * cos(yaw) + r * sin(yaw)) * cos(pitch) + up * sin(pitch)
	cam.fov = fov
	cam.global_position = target + dir * dist
	cam.look_at(target, up)

func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--out="):
			out = str(a).substr(6)
		elif str(a).begins_with("--tag="):
			tag = str(a).substr(6)
		elif not str(a).begins_with("--"):
			words.append(str(a))
	DirAccess.make_dir_recursive_absolute(out)
	var galaxy: Node = root.get_node("Galaxy")
	for i in 3:
		await process_frame
	var art: Node = root.get_node_or_null("ProcArt")
	while art and not art.ready_done:
		await process_frame
	for path in ["res://scenes/ui/main_menu.tscn", "res://scenes/world/cosmos.tscn", "res://scenes/ui/station_menu.tscn"]:
		art.scenes[path] = load(path)
	galaxy.new_game(false)
	var title: Node = load("res://scenes/ui/main_menu.tscn").instantiate()
	root.add_child(title)
	current_scene = title
	for i in 30:
		await process_frame
	var w0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - w0 < 12000 and title.get_children().any(func(n): return n.get_script() != null and str(n.get_script().resource_path).ends_with("cosmos_warm.gd")):
		await process_frame
	title.queue_free()
	await process_frame
	galaxy.current_system = galaxy.HOME
	load("res://scripts/world/space/cosmos.gd").arrive_from = ""
	c = load("res://scenes/world/cosmos.tscn").instantiate()
	root.add_child(c)
	current_scene = c
	while not c.build_settled():
		await process_frame
	c.ship.control = false
	var ti := -1
	for k in c.planets.size():
		print("planet ", k, " ", c.planets[k].rec.get("type", ""), " ", c.planets[k].rec.get("name", ""), " towns ", c.planets[k].towns.size())
		if ti < 0 and not c.planets[k].towns.is_empty():
			ti = k
	var tpl: Node3D = c.planets[ti]
	print("town ", tpl.towns[0])
	var CT: GDScript = load("res://scripts/world/life/cosmos_town.gd")
	var txf: Transform3D = CT.frame(tpl.towns[0], tpl.radius)
	c.warp_to(ti, 40.0, 0.0, 0.0, (tpl.towns[0]["dir"] as Vector3).normalized())
	c.land()
	for i in 200:
		c.ship._process(1.0 / 30.0)
	c.disembark()
	for i in 30:
		await process_frame
	c.walker.drive = {}
	c.walker.set_deck(null)
	c.walker.planet = tpl
	c.walker.global_position = tpl.to_global(txf * Vector3(0, 0.3, 40))
	c.walker.heading = (tpl.global_basis * txf.basis) * Vector3(0, 0, -1)
	c.walker.velocity = Vector3.ZERO
	for i in 600:
		c._towns_tick()
		await process_frame
		var tw = c._towns.get(tpl, [null])[0]
		if tw and tw.built and c.citizens.size() >= 5 and i > 240:
			break
	for i in 240:
		await process_frame
	cam = Camera3D.new()
	cam.near = 0.05
	cam.far = 20000.0
	root.add_child(cam)
	var up: Vector3 = (c.walker.global_position - tpl.global_position).normalized()
	var fwd: Vector3 = c.walker.heading
	var wp: Vector3 = c.walker.global_position
	# The automaton (the camera in front of it: fwd is where it faces).
	if want("automaton"):
		var body: MeshInstance3D = c.walker.find_child("Body", true, false)
		print("INFO body shadow=", body.cast_shadow if body else -1, " verts=", (body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() if body else 0,
				" sun shadow=", c.light.shadow_enabled, " reach=", c.light.directional_shadow_max_distance, " sun height=", snappedf(-(c.light.global_basis.z).dot(up) * -1.0, 0.01),
				" window=", DisplayServer.window_get_position())
		aim(wp + up * 1.0, up, fwd, 3.2, PI - 0.5, 0.12)
		await shot("automaton_back")
		aim(wp + up * 1.0, up, fwd, 3.2, 0.5, 0.12)
		await shot("automaton_full")
		aim(wp + up * 1.45, up, fwd, 1.25, 0.45, 0.05)
		await shot("automaton_close")
		aim(wp + up * 1.1, up, fwd, 1.6, -0.6, 0.1)
		await shot("automaton_torso")
	# The people.
	var k := 0
	var seen := {}
	for n in c.citizens:
		if not want("npcs") or not is_instance_valid(n) or k >= 4:
			continue
		if seen.has(n.model_id + n.weapon):
			continue
		seen[n.model_id + n.weapon] = true
		var np: Vector3 = n.global_position
		var nu: Vector3 = (np - tpl.global_position).normalized()
		var nf: Vector3 = n.facing if n.facing.length() > 0.1 else fwd
		aim(np + nu * 1.0, nu, nf, 3.2, 0.5, 0.12)
		await shot("npc%d_%s_full" % [k, n.model_id])
		np = n.global_position
		aim(np + nu * 1.5, nu, nf, 1.3, 0.45, 0.05)
		await shot("npc%d_%s_close" % [k, n.model_id])
		k += 1
	# The town: from the square, round it, and close on walls.
	var centre: Vector3 = tpl.to_global(txf * Vector3(0, 0, 0))
	var tf: Vector3 = (tpl.global_basis * txf.basis) * Vector3(0, 0, -1)
	for a in (4 if want("town") else 0):
		aim(centre + up * 6.0, up, tf, 110.0, a * PI / 2.0 + 0.4, 0.28, 55.0)
		await shot("town_far%d" % a)
	for a in (6 if want("town") else 0):
		aim(centre + up * 4.0, up, tf, 38.0, a * PI / 3.0, 0.12, 60.0)
		await shot("town_mid%d" % a)
	# Street level: the walker's eye, looking round.
	for a in (6 if want("town") else 0):
		var f2 := tf.rotated(up, a * PI / 3.0)
		cam.fov = 65.0
		cam.global_position = wp + up * 1.7
		cam.look_at(wp + up * 2.2 + f2 * 10.0, up)
		await shot("street%d" % a)
	# The animals: this world's species and the forest sheet's twelve, each as the game makes it (a CosmosCreature on
	# the planet - its species' meshes from the worker), on dry ground out of the town: whole, then its head.
	if want("creatures"):
		var FA: GDScript = load("res://scripts/world/life/cosmos_fauna.gd")
		var CR: GDScript = load("res://scripts/world/life/cosmos_creature.gd")
		var kinds: Array = (c.fauna_of(tpl) as Array).duplicate()
		var have := {}
		for kd: Dictionary in kinds:
			have[str(kd.get("id", ""))] = true
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for id: String in ["goat", "sheep", "boar", "deer", "wolf", "fox", "hare", "tortoise", "owl", "eagle", "donkey", "snake"]:
			if not have.has(id):
				kinds.append(FA.call("species", id, rng))
		print("creatures ", kinds.size(), " kinds (", c.creatures.size(), " near)")
		var right := fwd.cross(up).normalized()
		var spot := wp
		for i in 48:   # (a place for them: out of the town, above the sea)
			var p: Vector3 = wp + (right * cos(i * 0.7) + fwd * sin(i * 0.7)) * (70.0 + 12.0 * i)
			var d: Vector3 = tpl.to_local(p).normalized()
			if tpl.shape.height(d) > 1.0 and c.town_keep_out(tpl, d * tpl.radius, 40.0) == Vector3.ZERO:
				spot = tpl.to_global(d * (tpl.radius + tpl.shape.height(d)))
				break
		for kd: Dictionary in kinds:
			var cr: Node3D = CR.new()
			cr.set("cosmos", c)
			cr.call("setup", kd, tpl, 7)
			c.world.add_child(cr)
			cr.global_position = spot
			for i in 90:
				await process_frame
			cr.set_process(false)
			var id := str(kd.get("id", kd.get("name", "animal")))
			var cu: Vector3 = (cr.global_position - tpl.global_position).normalized()
			var size: float = float(kd["size"]) * float(kd["scale"])
			var tall: float = (float(kd["leg_len"]) + (kd["body"] as Vector3).y) * size
			var face: Vector3 = cr.get("facing")
			aim(cr.global_position + cu * tall * 0.55, cu, face, maxf(tall, (kd["body"] as Vector3).z * size) * 2.6 + 0.6, 0.75, 0.16, 34.0)
			await shot("creature_" + id)
			var hd: Node3D = cr.get("_head")
			if hd and is_instance_valid(hd) and str(kd.get("model", "")) == "":
				aim(hd.global_position, cu, face, float(kd["head"]) * size * 4.5 + 0.35, 0.7, 0.12, 30.0)
				await shot("creature_" + id + "_head")
			cr.queue_free()
			await process_frame
	quit(0)
