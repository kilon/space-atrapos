extends SceneTree
## River shots: a sea world's Minoan cities' canals and its rivers, in the game as it's played - pictures to judge
## them by: a city's wide canals with a barge at its berth, its outlet meeting the river, a barge under way on the
## river, riding one (sat on its thwart: in the canals, on the river), a river widening to its mouth, a fork (a delta or an island's channel), the harbour by a river's mouth.
##   godot --path . --position 0,30 --resolution 1600x900 -s tools/river_shots.gd -- --bot --mute --out=DIR [--tag=a]
##       [--system=atrapos] [--planet=Amnissos] [--only=canal,ride,outlet,boat,wide,fork,harbour]
## Use a scratch XDG_DATA_HOME. Class names loaded at run time (a -s script).
var out := ""
var tag := "a"
var cam: Camera3D
var c: Node
var pl: Node3D
var pname := "Amnissos"


func _initialize() -> void:
	_run()


func shot(name: String) -> void:
	for i in 10:
		cam.make_current()
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, tag, name])
	print("SHOT ", name)


## A shot through the game's own camera (you, from behind - as it's played).
func shot_game(name: String) -> void:
	for i in 20:
		c.cam.make_current()
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, tag, name])
	print("SHOT ", name)


## The camera `dist` m from `target` (planet-local), round from `fwd` by `yaw`, up by `pitch`.
func aim(target_l: Vector3, fwd_l: Vector3, dist: float, yaw: float, pitch: float, fov := 50.0) -> void:
	var target: Vector3 = pl.to_global(target_l)
	var up: Vector3 = (target - pl.global_position).normalized()
	var fwd: Vector3 = pl.global_basis * fwd_l
	var f := (fwd - up * fwd.dot(up)).normalized()
	var r := f.cross(up).normalized()
	var dir := (f * cos(yaw) + r * sin(yaw)) * cos(pitch) + up * sin(pitch)
	cam.fov = fov
	cam.global_position = target + dir * dist
	cam.look_at(target, up)


## You set down at `at` (planet-local) and the ground round it built.
func go(at: Vector3) -> void:
	var u := at.normalized()
	var p: Vector3 = u * (pl.radius + 200.0)
	c.call("_set_down_on_world", pname, [p.x, p.y, p.z])
	var PL: GDScript = load("res://scripts/world/space/cosmos_planet.gd")
	for i in 60:
		await process_frame
	var t0 := Time.get_ticks_msec()
	var quiet := 0
	while Time.get_ticks_msec() - t0 < 40000 and quiet < 90:
		await process_frame
		quiet = quiet + 1 if int(PL.get("tasks")) == 0 else 0
	for i in 120:
		await process_frame


## The clock moved on by whole rounds of boat `ln`'s (its place the same) to when the sun is highest over `at` (of
## the next 150 rounds).
func daylight(at: Vector3, cyc: float) -> void:
	var galaxy: Node = root.get_node("Galaxy")
	var t0: float = galaxy.time
	var best := -2.0
	var bk := 0
	for k in 150:
		galaxy.time = t0 + k * cyc
		await process_frame
		await process_frame
		var up: Vector3 = (pl.to_global(at) - pl.global_position).normalized()
		var e: float = up.dot(pl.sun_dir)
		if e > best:
			best = e
			bk = k
		if e > 0.6:
			break
	galaxy.time = t0 + bk * cyc
	print("daylight: sun %.2f over it" % best)
	for i in 30:
		await process_frame


func _run() -> void:
	var sid := "atrapos"
	var only: Array = []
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
		elif s.begins_with("--only="):
			only = Array(s.substr(7).split(","))
	var want := func(k: String) -> bool: return only.is_empty() or only.has(k)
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
	# The world's rivers, harbours and barges worked out first (the same as the game's): the moments to show.
	var Cos: GDScript = load("res://scripts/world/space/cosmos.gd")
	var PS: GDScript = load("res://scripts/world/space/planet_shape.gd")
	var CT: GDScript = load("res://scripts/world/life/cosmos_town.gd")
	var PW: GDScript = load("res://scripts/world/space/planet_water.gd")
	var SP: GDScript = load("res://scripts/world/sea/sea_ports.gd")
	var RT: GDScript = load("res://scripts/world/sea/river_traffic.gd")
	var TC: GDScript = load("res://scripts/world/life/town_canal.gd")
	var TP: GDScript = load("res://scripts/world/life/town_places.gd")
	var rec := {}
	for r in Cos.planet_records(sid):
		if str(r.get("name", "")) == pname:
			rec = r
	var sh = PS.of(rec, false)
	var towns: Array = CT.sites(sh, rec, galaxy.owner_of(sid))
	sh.set_flats(CT.flats_of(towns, sh.radius))
	var w = PW.make(sh)
	sh.water = w
	var ports: Array = SP.dry(sh, SP.of(sh, rec, towns))
	var lines: Array = RT.lines(sh, towns, ports)
	print("rivers ", w.rivers.size(), " stats ", {"cuts": w.stats["cuts"], "deltas": w.stats["deltas"], "braids": w.stats["braids"]}, " ports ", ports.size(), " boats ", lines.size())
	if lines.is_empty():
		print("no river boats here")
		quit()
		return
	var ln: Dictionary = lines[0]
	for l in lines:
		if l["b"][0] == "town":
			ln = l
			break
	var site: Dictionary = towns[int(ln["a"][1])]
	var cyc := float(ln["cycle"])
	var base := cyc * 30.0 - float(ln["phase"])
	galaxy.time = base + float(ln["stay"]) * 0.5   # (moored at its city's berth)
	galaxy.current_system = sid
	Cos.arrive_from = ""
	c = load("res://scenes/world/cosmos.tscn").instantiate()
	root.add_child(c)
	current_scene = c
	while not c.build_settled():
		await process_frame
	c.ship.control = false
	for k in c.planets.size():
		if str(c.planets[k].rec.get("name", "")) == pname:
			pl = c.planets[k]
	var R: float = pl.radius
	for n in c.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false   # (the HUDs off: the world only)
	if c.get("hud"):
		c.hud.visible = false
	cam = Camera3D.new()
	cam.near = 0.05
	cam.far = 30000.0
	root.add_child(cam)
	var xf: Transform3D = CT.frame(site, R)
	var oz: float = TC.out_z("city", "minoa")
	if want.call("canal"):
		await daylight(xf.origin, cyc)
		await go(xf.origin)
		var st: Dictionary = RT.state(ln, galaxy.time)
		var bp: Vector3 = st["pos"]
		aim(bp, st["fwd"], 26.0, 1.0, 0.45)
		await shot("canal_berth")
		var cr: Vector3 = xf * Vector3(42.0, TP.WATER_Y, oz)
		aim(cr, xf.basis.x, 30.0, 2.4, 0.5)
		await shot("canal_vault")
	if want.call("ride"):
		# (aboard at its berth, sat on a thwart; then the clock on: out round the canals, and down the river)
		var r0: float = galaxy.time - fposmod(galaxy.time + float(ln["phase"]), cyc)
		galaxy.time = r0 + float(ln["stay"]) * 0.6
		var berth: Vector3 = RT.state(ln, galaxy.time)["pos"]
		await go(berth)
		var rv: Node = c.get_node_or_null("Sea/Rivers")
		var b: Node3D = null
		var t1 := Time.get_ticks_msec()
		while b == null and Time.get_ticks_msec() - t1 < 30000:
			await process_frame
			if rv and rv._w.has(pl):
				b = (rv._w[pl]["boats"] as Dictionary).get(str(ln["id"]))
		if b:
			var wk: Node3D = c.walker
			wk.set_deck(b)
			wk.global_position = b.to_global(b.on_deck(Vector3.ZERO))
			wk.set_deck(b)
			rv.use("river:sit:1")
			for i in 30:
				await process_frame
			await shot_game("ride_moored")
			galaxy.time = r0 + float(ln["stay"]) + 30.0
			for i in 60:
				await process_frame
			await shot_game("ride_canal")
			cam.make_current()
			aim(pl.to_local(b.global_position), pl.global_basis.inverse() * -b.global_basis.z, 16.0, 2.2, 0.35)
			await shot("ride_canal_side")
			galaxy.time = r0 + float(ln["stay"]) + float(ln["trip"][0]) * 0.4
			var PL: GDScript = load("res://scripts/world/space/cosmos_planet.gd")
			for i in 90:
				await process_frame
			var t2 := Time.get_ticks_msec()
			while Time.get_ticks_msec() - t2 < 30000 and int(PL.get("tasks")) > 0:
				await process_frame
			await daylight(pl.to_local(b.global_position), cyc)   # (whole rounds on: the same place, by day)
			for i in 60:
				await process_frame
			await shot_game("ride_river")
			print("riding: aboard %s, sat %s" % [wk.get("deck") == b, not (wk.get("seat") as Dictionary).is_empty()])
			wk.call("stand_up")
	if want.call("outlet"):
		var oe: Vector3 = xf * Vector3(-TC.OUT_END, TP.WATER_Y, oz)
		await daylight(oe, cyc)
		await go(oe)
		aim(oe, -xf.basis.x, 70.0, PI, 0.5)
		await shot("outlet_from_town")
		aim(oe + xf.basis.x * -40.0, xf.basis.x, 120.0, PI, 0.9)
		await shot("outlet_above")
	if want.call("boat"):
		# (under way on the river: a moment halfway along its way out)
		galaxy.time = base + float(ln["stay"]) + float(ln["trip"][0]) * 0.45
		var st2: Dictionary = RT.state(ln, galaxy.time)
		await daylight(st2["pos"], cyc)
		await go(st2["pos"])
		st2 = RT.state(ln, galaxy.time)
		aim(st2["pos"], st2["fwd"], 22.0, 0.9, 0.25)
		await shot("boat_on_river")
		aim(st2["pos"], st2["fwd"], 70.0, 2.6, 0.6)
		await shot("boat_on_river_far")
	if want.call("wide"):
		var best := -1
		for ri in w.rivers.size():
			var rv: Dictionary = w.rivers[ri]
			if str(rv["kind"]) == "river" and str(rv["into"]) == "sea" and (best < 0 or float(rv["length"]) > float(w.rivers[best]["length"])):
				best = ri
		var f := int(w.rivers[best]["first"])
		var n := int(w.rivers[best]["count"])
		var mid: Vector3 = w.pts[f + n / 2]
		await daylight(mid, cyc)
		await go(mid)
		print("widest river: hw %.1f -> %.1f m over %.0f m" % [w.hw[f], w.hw[f + n - 1], float(w.rivers[best]["length"])])
		aim(w.pts[f + n * 3 / 4], w.pts[f + n - 1] - w.pts[f + n / 2], 260.0, PI, 0.75, 55.0)
		await shot("river_widening")
		aim(w.pts[f + n - 6], w.pts[f + n - 1] - w.pts[f + n - 12], 90.0, PI + 0.4, 0.5)
		await shot("river_mouth")
	if want.call("fork"):
		for kind in ["delta", "braid"]:
			for ri in w.rivers.size():
				var rv: Dictionary = w.rivers[ri]
				if str(rv["kind"]) != kind:
					continue
				var f := int(rv["first"])
				var n := int(rv["count"])
				var mid: Vector3 = w.pts[f + n / 3]
				await daylight(mid, cyc)
				await go(mid)
				aim(w.pts[f + n / 4], w.pts[f + n / 2] - w.pts[f], 200.0, PI, 0.85, 55.0)
				await shot("fork_%s" % kind)
				aim(w.pts[f], w.pts[f + 3] - w.pts[f], 60.0, PI + 0.5, 0.45)
				await shot("fork_%s_split" % kind)
				break
	if want.call("harbour"):
		for p in ports:
			if int(p.get("river", -1)) < 0:
				continue
			var m: Vector3 = w.pts[int(p["river"])]
			var q: Vector3 = SP.frame(p, R).origin
			await daylight(q, cyc)
			await go(q)
			aim((q + m.normalized() * R) * 0.5, m - q, 320.0, PI * 0.5, 0.85, 55.0)
			await shot("harbour_at_mouth")
			aim(q, p["z"], 90.0, 0.6, 0.35)
			await shot("harbour_at_mouth_near")
			break
	print("DONE")
	quit()
