extends SceneTree
## Pictures of the animals, to look them over (a development tool): each species (CosmosFauna.SPECIES) built as the
## game builds it (CosmosCreature), by day on a meadow, seen whole from the side-front, close on its head, from
## behind and walking - one picture a species (its views side by side) and a contact sheet of them all into --out;
## its triangles, its draws in the game (the kit's: a mesh a pivot) and its parts counted (printed, and "counts.json"). In a window (its pictures are drawn):
##   godot --path . --position 0,30 -s tools/creature_sheet.gd -- --bot --mute --window-at=0,30 --out=DIR [goat boar ... | fo | ic | vo] [--tag=a]
## (no names: the forest set - the Minoan home's ocean world.) Class names loaded at run time (a -s script).

const VIEW := Vector2i(640, 480)

var _out := "user://creature_sheet"
var _want: Array = []
var _tag := ""


func _initialize() -> void:
	_run()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--tag="):
			_tag = a.trim_prefix("--tag=") + "_"
		elif not a.begins_with("--"):
			_want.append(a)
	DirAccess.make_dir_recursive_absolute(_out)
	for i in 3:
		await process_frame
	var cosmos: GDScript = load("res://scripts/world/space/cosmos.gd")
	cosmos.call("start_noise")
	while cosmos.call("noise_ready") == null:
		await process_frame
	var fauna: GDScript = load("res://scripts/world/life/cosmos_fauna.gd")
	var creature: GDScript = load("res://scripts/world/life/cosmos_creature.gd")
	var consts := fauna.get_script_constant_map()
	var sets: Dictionary = consts["SETS"]
	var ids: Array = []
	for w in (_want if not _want.is_empty() else ["fo"]):
		if sets.has(w):
			ids.append_array(sets[w])
		elif (consts["SPECIES"] as Dictionary).has(w):
			ids.append(w)
	var vp := SubViewport.new()
	vp.size = VIEW
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.2, 0.4, 0.75)
	sm.sky_horizon_color = Color(0.62, 0.72, 0.85)
	sm.ground_horizon_color = Color(0.5, 0.56, 0.5)
	sm.ground_bottom_color = Color(0.2, 0.28, 0.16)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_strength = 0.9
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.85, -2.5, 0)
	sun.light_energy = 1.5
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	vp.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.22, 0.33, 0.14)
	gm.roughness = 1.0
	ground.material_override = gm
	vp.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 32.0
	cam.near = 0.02
	cam.far = 600.0
	vp.add_child(cam)
	var counts := {}
	var tiles: Array = []
	for id: String in ids:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var k: Dictionary = fauna.call("species", id, rng)
		var cr: Node3D = creature.new()
		var t_build := Time.get_ticks_usec()
		cr.call("setup", k, null, 7)
		t_build = Time.get_ticks_usec() - t_build
		cr.set_process(false)
		vp.add_child(cr)
		var size: float = float(k["size"]) * float(k["scale"])
		# (a model made on a worker: waited for; then a moment standing)
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 8000 and (cr.get("_fox_wait") or cr.get("_fly_wait") or cr.get("_ray_wait")):
			cr.call("_process", 0.016)
			await process_frame
		for i in 20:
			cr.call("animate", 1.0 / 60.0, 0.0, true, false)
			await process_frame
		var box := _box(cr)
		if box.position.y < -0.02:   # (a floater's tentacles, a flier's wings: clear of the ground)
			cr.position.y = -box.position.y + 0.25 * box.size.y
			await process_frame
			box = _box(cr)
		var c := box.get_center()
		var r := maxf(box.size.length() * 0.5, 0.15)
		var tris := 0
		var draws := 0
		var pivots := {}   # (the kit's: here a mesh a part - in the game one a pivot)
		for mi: MeshInstance3D in cr.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh and mi.visible:
				draws += mi.mesh.get_surface_count()
				pivots[mi.get_parent()] = true
				for s in mi.mesh.get_surface_count():
					var arr := mi.mesh.surface_get_arrays(s)
					var idx: Variant = arr[Mesh.ARRAY_INDEX]
					tris += (idx.size() if idx != null and idx.size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
		var kit: bool = str(k.get("model", "")) == ""
		counts[id] = {"tris": tris, "draws": pivots.size() if kit else draws, "parts": draws, "size_m": snappedf(box.size.y, 0.01)}
		print("SPECIES %s: %d triangles, %d draws in the game, %d parts, %.2f m tall, built in %.1f ms (%s)" % [id, tris, pivots.size() if kit else draws, draws, box.size.y, t_build / 1000.0, k["name"]])
		var row := Image.create_empty(VIEW.x * 4, VIEW.y, false, Image.FORMAT_RGBA8)
		# whole (front-side), head, behind, walking
		var hd: Node3D = cr.get("_head")
		var views := [[c, Vector3(-0.75, 0.28, -1.0), r * 3.9], [null, Vector3(-0.8, 0.15, -1.0), 0.0], [c, Vector3(0.9, 0.45, 1.0), r * 3.9], [c, Vector3(-1.0, 0.12, -0.15), r * 3.9]]
		for vi in views.size():
			var v: Array = views[vi]
			var tgt: Vector3 = c
			var dist: float = v[2]
			if vi == 1:   # (the head: the front third of it)
				tgt = Vector3(c.x, box.position.y + box.size.y * 0.72, box.position.z + box.size.z * 0.14)
				if hd and is_instance_valid(hd):
					tgt = hd.global_position
				dist = r * 1.5
			if vi == 3:
				for i in 50:
					cr.call("animate", 1.0 / 60.0, float(k["walk"]), false, false)
					if i % 10 == 0:
						await process_frame
			cam.position = tgt + (v[1] as Vector3).normalized() * dist
			cam.look_at(tgt, Vector3.UP)
			for i in 4:
				await process_frame
			await RenderingServer.frame_post_draw
			var im := vp.get_texture().get_image()
			im.convert(Image.FORMAT_RGBA8)
			row.blit_rect(im, Rect2i(Vector2i.ZERO, VIEW), Vector2i(VIEW.x * vi, 0))
		row.save_png("%s/%s%s.png" % [_out, _tag, id])
		var small := row.duplicate() as Image
		small.resize(VIEW.x * 2, VIEW.y / 2, Image.INTERPOLATE_LANCZOS)
		tiles.append(small)
		cr.queue_free()
		await process_frame
	# The contact sheets: 6 species a page.
	var page := 0
	for i in range(0, tiles.size(), 6):
		var n := mini(6, tiles.size() - i)
		var sheet := Image.create_empty(VIEW.x * 2, VIEW.y / 2 * n, false, Image.FORMAT_RGBA8)
		for j in n:
			sheet.blit_rect(tiles[i + j], Rect2i(0, 0, VIEW.x * 2, VIEW.y / 2), Vector2i(0, VIEW.y / 2 * j))
		sheet.save_png("%s/%ssheet%d.png" % [_out, _tag, page])
		page += 1
	var f := FileAccess.open("%s/%scounts.json" % [_out, _tag], FileAccess.WRITE)
	f.store_string(JSON.stringify(counts, " "))
	f.close()
	print("DONE %d species" % ids.size())
	quit(0)


## The box of everything drawn under `n` (world space).
func _box(n: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.visible:
			continue
		var b := mi.global_transform * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		box = AABB(n.global_position - Vector3.ONE * 0.5, Vector3.ONE)
	return box
