extends SceneTree
## Gas giant shots: the home system's gas giant from space, its cloud tops, inside it at several depths, a floating
## base from far and at a pad, a pod of sky whales by day and in the dark deep - pictures to judge the look by.
##   godot --path . --position 0,30 --resolution 1600x900 -s tools/gas_shots.gd -- --bot --mute --out=DIR [--tag=a] [space] [depths] [base] [whales]
## (no section named: all of them). Use a scratch XDG_DATA_HOME. Class names loaded at run time (a -s script).
var out := ""
var tag := "a"
var cam: Camera3D
var c: Node
var pl: Node3D
var words: Array = []
var GG: GDScript


func want(w: String) -> bool:
	return words.is_empty() or w in words


func _initialize() -> void:
	_run()


func shot(name: String, frames := 40) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, tag, name])
	var g: Node = c.gas
	print("SHOT ", name, " depth=", snappedf(g.cam_depth, 1.0), " inside=", snappedf(g.inside, 0.01), " state=", g.state, " dps=", snappedf(g.dps, 0.1),
		" fps=", Engine.get_frames_per_second(), " whales=", g.whales.size(), " draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" tris=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))


## The ship and the camera at planet-local `p` (the camera `back` behind looking along `fwd`, `up` its up): the
## origin moved there first (floating origin), the camera held.
func put(p_local: Vector3, look_local: Vector3, ship_local := Vector3.INF) -> void:
	var upl := p_local.normalized()
	var dirl := (look_local - p_local).normalized()
	var sp := ship_local if ship_local != Vector3.INF else p_local + dirl * 110.0 - upl * 22.0   # (your ship ahead, under the view: third person)
	c.ship.global_position = pl.to_global(sp)
	c.ship.look_at(pl.to_global(sp + dirl * 100.0), pl.global_basis * upl)
	c.ship.velocity = Vector3.ZERO
	c._shift_origin(true)
	for i in 3:
		await process_frame
	var up: Vector3 = (pl.to_global(p_local) - pl.global_position).normalized()
	cam.global_position = pl.to_global(p_local)
	var tgt: Vector3 = pl.to_global(look_local)
	cam.look_at(tgt, up if absf((tgt - cam.global_position).normalized().dot(up)) < 0.98 else up.cross(Vector3.RIGHT))
	c.gas._tick = 0.0


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--out="):
			out = str(a).substr(6)
		elif str(a).begins_with("--tag="):
			tag = str(a).substr(6)
		elif not str(a).begins_with("--"):
			words.append(str(a))
	DirAccess.make_dir_recursive_absolute(out)
	GG = load("res://scripts/sim/gas_giants.gd")
	var galaxy: Node = root.get_node("Galaxy")
	for i in 3:
		await process_frame
	var art: Node = root.get_node_or_null("ProcArt")
	while art and not art.ready_done:
		await process_frame
	for path in ["res://scenes/ui/main_menu.tscn", "res://scenes/world/cosmos.tscn", "res://scenes/ui/station_menu.tscn"]:
		art.scenes[path] = load(path)
	galaxy.new_game(false)
	galaxy.current_system = galaxy.HOME
	load("res://scripts/world/space/cosmos.gd").arrive_from = ""
	c = load("res://scenes/world/cosmos.tscn").instantiate()
	root.add_child(c)
	current_scene = c
	while not c.build_settled():
		await process_frame
	c.ship.control = false
	for p in c.planets:
		if p.shape.kind == "gas":
			pl = p
	var R: float = pl.radius
	print("giant ", pl.rec.get("name", ""), " R=", R)
	cam = c.cam
	cam.set_process(false)
	cam.set_physics_process(false)
	cam.far = 200000.0
	var sun_l: Vector3 = pl.sun_local.normalized()
	var day_up: Vector3 = sun_l.rotated(sun_l.cross(Vector3.UP).normalized(), 0.5).normalized()   # (the morning side, the sun low-ish)
	var side: Vector3 = day_up.cross(Vector3.UP).normalized()
	var night_up: Vector3 = -sun_l
	if want("space"):
		await put(day_up * R * 3.2 + side * R * 0.6, Vector3.ZERO)
		await shot("01_space", 60)
		await put(day_up * R * 1.12, day_up * R * 0.98 + side * R * 0.5)
		await shot("02_approach")
		await put(day_up * R * 1.018, day_up * R * 0.99 + side * R * 0.4)
		await shot("03_tops")
	if want("depths"):
		for k in [0.02, 0.05, 0.1, 0.17, 0.24, 0.32]:
			var u: Vector3 = day_up * R * (1.0 - k)
			await put(u, u + side * R * 0.3 - day_up * R * 0.02)
			await shot("04_depth_%03d" % int(k * 1000))
	if want("base"):
		var b: Node3D = null
		for s in c.stations:
			if str(s.get_script().resource_path).ends_with("cosmos_gas_base.gd"):
				b = s
				break
		if b:
			var bl: Vector3 = pl.to_local(b.global_position)
			var bu: Vector3 = bl.normalized()
			var bs: Vector3 = bu.cross(Vector3.UP).normalized()
			await put(bl + bs * 1800.0 + bu * 300.0, bl)
			await shot("05_base_far", 60)
			await put(bl + bs * 900.0 + bu * 120.0, bl)
			await shot("06_base_near", 60)
			if not b.pads.is_empty():
				var pad: Dictionary = b.pads[0]
				var pp: Vector3 = pl.to_local(b.to_global(pad.get("at", Vector3.ZERO)))
				await put(pp + bu * 40.0 + bs * 90.0, pp - bs * 200.0)
				await shot("07_base_pad", 60)
			print("base ", b.name, " reach=", b.reach, " pads=", b.pads.size())
	if want("whales"):
		for which in ["day", "night"]:
			var t: float = galaxy.time
			var best: Dictionary = {}
			var bd := INF
			var upv: Vector3 = day_up if which == "day" else night_up
			for pod: Dictionary in c.gas.pods if not c.gas.pods.is_empty() else GG.pods_of(pl.rec):
				var p0: Vector3 = GG.whale_at(R, pod, 0, t)
				var d: float = p0.normalized().distance_to(upv)
				if d < bd:
					bd = d
					best = pod
			var w0: Vector3 = GG.whale_at(R, best, 0, t)
			var wu: Vector3 = w0.normalized()
			var ws: Vector3 = wu.cross(Vector3.UP).normalized()
			await put(w0 + ws * 700.0 + wu * 60.0, w0)
			for i in 30:
				c.gas._tick = 0.0
				await process_frame
			c.gas.settle_whales()
			w0 = GG.whale_at(R, best, 0, galaxy.time)
			await put(w0 + ws * 700.0 + wu * 60.0, w0 - wu * 40.0)
			await shot("08_whales_" + which, 30)
			await put(w0 + ws * 260.0 - wu * 20.0, w0)
			await shot("09_whale_close_" + which, 30)
	quit()
