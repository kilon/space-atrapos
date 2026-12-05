extends SceneTree
## Sea shots: a sea world's harbour and its ships, in the game as it's played - pictures to judge
## them by. `port`: the clock set to a ship's stay at the world's first harbour - the harbour from
## above and along its quay, the ship at its pier, its loading, the harbourmaster; `sea`: the
## clock set to a crossing - you aboard, the ship under sail from beside it and the view from its deck.
##   godot --path . --position 0,30 --resolution 1600x900 -s tools/sea_shots.gd -- --bot --mute --out=DIR [--tag=a]
##       [--system=atrapos] [--planet=Amnissos] [--mode=port|sea] [--kind=merchant|ferry] [--port=0]
## Use a scratch XDG_DATA_HOME. Class names loaded at run time (a -s script).
var out := ""
var tag := "a"
var cam: Camera3D
var c: Node


func _initialize() -> void:
	_run()


func shot(name: String) -> void:
	for i in 10:
		cam.make_current()
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, tag, name])
	print("SHOT ", name)


func aim(target: Vector3, up: Vector3, fwd: Vector3, dist: float, yaw: float, pitch: float, fov := 45.0) -> void:
	var f := (fwd - up * fwd.dot(up)).normalized()
	var r := f.cross(up).normalized()
	var dir := (f * cos(yaw) + r * sin(yaw)) * cos(pitch) + up * sin(pitch)
	cam.fov = fov
	cam.global_position = target + dir * dist
	cam.look_at(target, up)


func _run() -> void:
	var sid := "atrapos"
	var pname := "Amnissos"
	var mode := "port"
	var kind := "merchant"
	var want_port := 0
	var n_cyc := 40.0
	for a in OS.get_cmdline_user_args():
		var s := str(a)
		if s.begins_with("--out="):
			out = s.substr(6)
		elif s.begins_with("--tag="):
			tag = s.substr(6)
		elif s.begins_with("--system="):
			sid = s.substr(9)
		elif s.begins_with("--planet="):
			pname = s.substr(9)
		elif s.begins_with("--mode="):
			mode = s.substr(7)
		elif s.begins_with("--kind="):
			kind = s.substr(7)
		elif s.begins_with("--port="):
			want_port = int(s.substr(7))
		elif s.begins_with("--n="):
			n_cyc = float(s.substr(4))
	DirAccess.make_dir_recursive_absolute(out)
	var galaxy: Node = root.get_node("Galaxy")
	for i in 3:
		await process_frame
	var art: Node = root.get_node_or_null("ProcArt")
	while art and not art.ready_done:
		await process_frame
	for path in ["res://scenes/ui/main_menu.tscn", "res://scenes/world/cosmos.tscn"]:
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
	# The world's harbours and ships worked out first: the clock set to the moment wanted.
	var Cos: GDScript = load("res://scripts/world/space/cosmos.gd")
	var PS: GDScript = load("res://scripts/world/space/planet_shape.gd")
	var CT: GDScript = load("res://scripts/world/life/cosmos_town.gd")
	var SP: GDScript = load("res://scripts/world/sea/sea_ports.gd")
	var SR: GDScript = load("res://scripts/world/sea/sea_routes.gd")
	var ST: GDScript = load("res://scripts/world/sea/sea_traffic.gd")
	var rec := {}
	for r in Cos.planet_records(sid):
		if str(r.get("name", "")) == pname:
			rec = r
	var sh = PS.of(rec, false)
	var towns: Array = CT.sites(sh, rec, galaxy.owner_of(sid))
	var ports: Array = SP.sites(sh, towns)
	var routes: Array = SR.network(sh, ports)
	var lines: Array = ST.lines(sh, ports, routes)
	print("ports ", ports.size(), " routes ", routes.size(), " lines ", lines.size())
	var ln: Dictionary = {}
	for l in lines:
		if str(l["kind"]) == kind and (int(l["a"]) == want_port or int(l["b"]) == want_port) and ln.is_empty():
			ln = l
	if ln.is_empty():
		ln = lines[0]
	var pi := int(ln["a"])
	var cyc := float(ln["cycle"])
	var stay := float(ln["stay"])
	var base := cyc * n_cyc
	var tt := 0.0
	if mode == "port":
		tt = base + stay * 0.55 - float(ln["phase"])   # (moored at its first harbour, halfway through its stay)
	else:
		tt = base + stay + float(ln["trip"][0]) * 0.5 - float(ln["phase"])   # (halfway across)
	while tt < 1000.0:
		tt += cyc
	galaxy.time = tt
	galaxy.current_system = sid
	Cos.arrive_from = ""
	c = load("res://scenes/world/cosmos.tscn").instantiate()
	root.add_child(c)
	current_scene = c
	while not c.build_settled():
		await process_frame
	c.ship.control = false
	var pl: Node3D = null
	var pidx := -1
	for k in c.planets.size():
		if str(c.planets[k].rec.get("name", "")) == pname:
			pl = c.planets[k]
			pidx = k
	var p: Dictionary = ports[pi]
	var R: float = pl.radius
	var quay: Vector3 = SP.to_world(p, R, Vector3(0, 0.2, SP.FRONT_Z - 6.0))
	c.call("_set_down_on_world", pname, [quay.x, quay.y, quay.z])
	for i in 20:
		await process_frame
	var sea: Node = c.get_node("Sea")
	var t0 := Time.get_ticks_msec()
	var ship: Node3D = null
	while Time.get_ticks_msec() - t0 < 90000:
		await process_frame
		var W: Dictionary = sea.world(pl)
		if W.is_empty() or not W["ready"]:
			continue
		var h = (W["harbours"] as Array)[pi]
		ship = (W["ships"] as Dictionary).get(str(ln["id"]))
		if h != null and h.built and ship != null:
			break
	print("ship ", ship, " time ", galaxy.time)
	if ship:
		for i in 60:
			await process_frame
	if mode == "sea" and ship:
		# Aboard: onto its deck amidships.
		c.walker.set_deck(ship)
		c.walker.global_position = ship.to_global(ship.on_deck(Vector3(0.8, 0, 1.0)))
		c.walker.set_deck(ship)
	for i in 300:
		await process_frame
	cam = Camera3D.new()
	cam.near = 0.05
	cam.far = 30000.0
	root.add_child(cam)
	var hp: Vector3 = pl.to_global(SP.frame(p, R).origin)
	var up: Vector3 = (hp - pl.global_position).normalized()
	var sea_dir: Vector3 = pl.global_basis * (p["z"] as Vector3)
	if mode == "port":
		var head: float = SP.plan(p)["head"]
		var mid: Vector3 = pl.to_global(SP.to_world(p, R, Vector3(0, 0, head * 0.5)))
		aim(mid, up, sea_dir, head * 1.6 + 60.0, PI - 0.6, 0.55)
		await shot("harbour_above")
		aim(mid, up, sea_dir, head * 1.1 + 40.0, 0.9, 0.22)
		await shot("harbour_from_sea")
		if ship:
			var su: Vector3 = ship.global_basis.y
			var L: float = ship.deck["len"]
			aim(ship.global_position + su * 3.0, su, -ship.global_basis.z, L * 1.25, 1.3, 0.18)
			await shot("%s_moored" % kind)
			aim(ship.global_position + su * 3.0, su, -ship.global_basis.z, L * 1.0, -2.2, 0.3)
			await shot("%s_moored_stern" % kind)
			var foot: Vector3 = ship.to_global(ship.gang_end)
			aim(foot + su * 1.6, su, ship.global_basis.x * ship.gang_side, 14.0, 2.4, 0.22)
			await shot("%s_loading" % kind)
		var ms: Vector3 = pl.to_global(SP.to_world(p, R, SP.plan(p)["master"]))
		aim(ms + up * 1.5, up, pl.global_basis * (-(p["x"] as Vector3)), 6.0, 0.3, 0.12)
		await shot("harbourmaster")
		var ltp: Vector3 = pl.to_global(SP.to_world(p, R, SP.plan(p)["light"]))
		aim(ltp + up * 8.0, up, sea_dir, 40.0, 2.4, 0.15)
		await shot("lighthouse")
	elif ship:
		var su: Vector3 = ship.global_basis.y
		var L: float = ship.deck["len"]
		aim(ship.global_position + su * 5.0, su, -ship.global_basis.z, L * 1.6, 1.25, 0.12)
		await shot("%s_under_sail" % kind)
		aim(ship.global_position + su * 5.0, su, -ship.global_basis.z, L * 1.5, 2.6, 0.2)
		await shot("%s_under_sail_aft" % kind)
		aim(ship.global_position + su * 2.0, su, -ship.global_basis.z, L * 2.2, 0.4, 0.06)
		await shot("%s_under_sail_bow" % kind)
		var eye: Vector3 = c.walker.global_position + su * 1.7
		cam.fov = 60.0
		cam.global_position = eye
		cam.look_at(eye - ship.global_basis.z * 20.0 + ship.global_basis.x * 6.0, su)
		await shot("%s_deck_view" % kind)
		cam.global_position = eye + ship.global_basis.z * 3.0 + su * 1.0
		cam.look_at(eye + ship.global_basis.x * 40.0 - su * 3.0, su)
		await shot("%s_deck_sea" % kind)
	print("DONE")
	quit()
