extends SceneTree
## Cave shots: the caves of a world as they're played - its mouth from outside, its passages, its great caverns, its
## dripstone - pictures to judge them by (the game's own lamp, and with a debug light: `--light`).
##   godot --path . --position 0,30 --resolution 1600x900 -s tools/cave_shots.gd -- --bot --mute --out=DIR [--tag=a]
##       [--world=ocean|ice|volcanic|moon] [--cave=0] [--light] [mouth] [path] [caverns] [drips] [sky] [lake]
## (no section named: all of them). Use a scratch XDG_DATA_HOME. Class names loaded at run time (a -s script).
var out := ""
var tag := "a"
var world := "ocean"
var cave_i := 0
var debug_light := false
var words: Array = []
var cam: Camera3D
var c: Node
var pl: Node3D
var lamp: OmniLight3D


func want(w: String) -> bool:
	return words.is_empty() or w in words


func _initialize() -> void:
	_run()


## Frame times over 2 s where the camera is: the mean and the worst (ms), and what's loaded of the caves.
func frames_ms(name: String) -> void:
	var ts: Array = []
	var t0 := Time.get_ticks_usec()
	while ts.size() < 240:
		cam.make_current()
		await process_frame
		var t1 := Time.get_ticks_usec()
		ts.append((t1 - t0) / 1000.0)
		t0 = t1
	ts.sort()
	var sum := 0.0
	for t in ts:
		sum += t
	var tris := 0
	var inst := 0
	for k in pl.voxels.cells:
		for n in pl.voxels.cells[k]["nodes"]:
			if n is MeshInstance3D:
				tris += (n as MeshInstance3D).mesh.get_faces().size() / 3
			elif n is MultiMeshInstance3D:
				inst += (n as MultiMeshInstance3D).multimesh.instance_count
	print("NUMBERS %s frame mean %.1f ms, p95 %.1f, worst %.1f; cells %d, rock triangles %d, dripstones %d" % [name, sum / ts.size(), ts[int(ts.size() * 0.95)], ts[ts.size() - 1], pl.voxels.cells.size(), tris, inst])


func shot(name: String, frames := 12) -> void:
	for i in frames:
		cam.make_current()
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, tag, name])
	print("SHOT ", name)


## The walker stood on the cave's floor under planet-local `p`, facing planet-local `to`; the voxels round it waited for.
func stand(p: Vector3, to: Vector3) -> void:
	var w: Node3D = c.walker
	for n in c.npcs:   # (the caves' dead out of the pictures: they'd down the walker)
		if is_instance_valid(n) and n.get("in_cave"):
			n.queue_free()
	w.hp = 1000.0
	var fl: Vector3 = p.normalized() * (pl.radius + pl.shape.floor_below(p))
	w.global_position = pl.to_global(fl + fl.normalized() * 0.05)
	w.velocity = Vector3.ZERO
	var u: Vector3 = w.up()
	var f: Vector3 = pl.to_global(to) - w.global_position
	f = (f - u * f.dot(u)).normalized()
	w.heading = f
	w.facing = f
	for i in 8:
		await process_frame
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 60000 and (pl.voxels == null or pl.voxels.building()):
		await process_frame
	print("  stood: voxels in %d ms" % (Time.get_ticks_msec() - t0))
	for i in 20:
		await process_frame


## My camera `back` m behind the walker and `up_m` over its feet, looking along its heading (pitched `pitch`).
func behind(back: float, up_m: float, pitch := 0.0, fov := 70.0) -> void:
	var w: Node3D = c.walker
	var u: Vector3 = w.up()
	var f: Vector3 = w.heading
	cam.fov = fov
	var want_at: Vector3 = w.global_position + u * up_m - f * back
	cam.global_position = c.camera_clear(w.global_position + u * 1.5, want_at)
	cam.look_at(cam.global_position + f * cos(pitch) + u * sin(pitch), u)
	if lamp:
		lamp.global_position = cam.global_position + u * 0.5


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--out="):
			out = str(a).substr(6)
		elif str(a).begins_with("--tag="):
			tag = str(a).substr(6)
		elif str(a).begins_with("--world="):
			world = str(a).substr(8)
		elif str(a).begins_with("--cave="):
			cave_i = int(str(a).substr(7))
		elif str(a) == "--light":
			debug_light = true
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
	# (a system with a world of the kind asked for)
	var CO: GDScript = load("res://scripts/world/space/cosmos.gd")
	var sid: String = galaxy.HOME
	var found := false
	for s in [galaxy.HOME] + galaxy.systems.keys():
		for r in CO.planet_records(str(s)):
			if str(r.get("type", "")) == world:
				sid = str(s)
				found = true
				break
		if found:
			break
	print("system ", sid, " for a ", world, " world: ", found)
	galaxy.current_system = sid
	CO.arrive_from = ""
	c = load("res://scenes/world/cosmos.tscn").instantiate()
	root.add_child(c)
	current_scene = c
	while not c.build_settled():
		await process_frame
	c.ship.control = false
	var pi := -1
	for k in c.planets.size():
		print("planet ", k, " ", c.planets[k].rec.get("type", ""), " ", c.planets[k].rec.get("name", ""), " caves ", c.planets[k].shape.caves.size())
		if pi < 0 and str(c.planets[k].rec.get("type", "")) == world and not c.planets[k].shape.caves.is_empty():
			pi = k
	pl = c.planets[pi]
	var land_caves: Array = pl.shape.caves.filter(func(cv): return not cv["under"])
	if "--day" in OS.get_cmdline_user_args():   # (the cave whose mouth has the sun highest over it first)
		var sun: Vector3 = pl.sun_local
		land_caves.sort_custom(func(a, b): return (a["mouth"] as Vector3).normalized().dot(sun) > (b["mouth"] as Vector3).normalized().dot(sun))
	var cave: Dictionary = land_caves[cave_i % land_caves.size()]
	var mouth: Vector3 = cave["mouth"]
	var way: Vector3 = cave["way"]
	c.warp_to(pi, 40.0, 0.0, 0.0, (mouth - way * 30.0).normalized())
	c.land()
	for i in 200:
		c.ship._process(1.0 / 30.0)
	c.disembark()
	for i in 30:
		await process_frame
	c.walker.drive = {}
	c.walker.set_deck(null)
	c.walker.planet = pl
	cam = Camera3D.new()
	cam.near = 0.05
	cam.far = 20000.0
	root.add_child(cam)
	if debug_light:
		lamp = OmniLight3D.new()
		lamp.omni_range = 160.0
		lamp.light_energy = 3.0
		lamp.omni_attenuation = 0.6
		lamp.shadow_enabled = false
		root.add_child(lamp)
	await _shots(cave)
	quit()


func _shots(cave: Dictionary) -> void:
	var mouth: Vector3 = cave["mouth"]
	var way: Vector3 = cave["way"]
	var u := mouth.normalized()
	if want("mouth"):
		await stand(mouth - way * 14.0, mouth)
		behind(5.0, 2.4, 0.0)
		await shot("mouth_out")
		await stand(mouth + way * 6.0, mouth + way * 20.0)
		behind(3.0, 1.8, -0.1)
		await shot("mouth_in")
	var chambers: Array = cave["chambers"]
	if want("caverns"):
		for k in chambers.size():
			var ch: Array = chambers[k]
			var cc: Vector3 = ch[0]
			var t1 := cc.normalized().cross(Vector3.UP if absf(cc.normalized().y) < 0.9 else Vector3.RIGHT).normalized()
			await stand(cc + t1 * float(ch[1]) * 0.5, cc)
			behind(3.5, 2.2, 0.1, 80.0)
			await shot("chamber%d" % k)
			await stand(cc - t1 * float(ch[1]) * 0.5, cc)
			behind(3.5, 2.2, 0.35, 80.0)
			await shot("chamber%d_up" % k)
	var cv = pl.shape.cav
	if want("great"):
		for gi in cave.get("great", []):
			var rm: Dictionary = cave["rooms"][gi]
			var c0: Vector3 = cv.unwarped(rm["c"])
			var up := c0.normalized()
			if rm.has("ledge"):   # (from its way in's ledge, out over it)
				var lg: Vector3 = cv.unwarped(rm["ledge"])
				await stand(lg + up * 1.0, c0)
				behind(2.0, 2.0, -0.12, 85.0)
				await shot("great%d_ledge" % gi)
			var t1 := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
			await stand(c0 + t1 * float(rm["rh"]) * 0.55 + up * 2.0, c0)
			behind(3.0, 2.0, 0.25, 85.0)
			await shot("great%d_floor" % gi)
			await frames_ms("great%d" % gi)
	if want("path"):
		var trunk: Array = cave["trunk"]
		var n := 0
		for e: Array in cave["edges"]:
			if n >= 3:
				break
			var line: PackedVector3Array = e[2]
			if line.size() < 6:
				continue
			var a: Vector3 = cv.unwarped(line[line.size() / 2])
			var b: Vector3 = cv.unwarped(line[line.size() / 2 + 2])
			await stand(a + a.normalized() * 0.5, b)
			behind(3.0, 1.9, 0.0, 75.0)
			await shot("path%d" % n)
			n += 1
	if want("lake"):
		for lk: Dictionary in cave.get("lakes", []):
			var c0: Vector3 = cv.unwarped(lk["c"])
			var up := c0.normalized()
			var t1 := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
			await stand(c0 + t1 * (float(lk["r"]) + 3.0) + up * 2.0, c0)
			behind(2.5, 2.2, -0.2, 80.0)
			await shot("lake")
			break
	if want("sky"):
		for sk: Dictionary in cave.get("skylights", []):
			var f0: Vector3 = cv.unwarped(sk["foot"])
			var up := f0.normalized()
			var t1 := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
			await stand(f0 + t1 * 12.0 + up * 2.0, f0)
			behind(3.0, 2.0, 0.45, 85.0)
			await shot("skylight")
			break
	if want("drips"):
		for rm: Dictionary in cave["rooms"]:
			if rm["cls"] != "medium" and rm["cls"] != "hall":
				continue
			var c0: Vector3 = cv.unwarped(rm["c"])
			var up := c0.normalized()
			var t1 := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
			await stand(c0 + t1 * float(rm["rh"]) * 0.3 + up * 2.0, c0 - t1 * 5.0)
			behind(1.5, 1.7, 0.5, 70.0)
			await shot("drips_roof")
			behind(1.0, 1.6, -0.25, 60.0)
			await shot("drips_floor")
			break
	print("NUMBERS cells ", pl.voxels.cells.size() if pl.voxels else 0, " chunks ", pl.voxels.chunks.size() if pl.voxels else 0)
