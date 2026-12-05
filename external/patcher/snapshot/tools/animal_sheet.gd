extends SceneTree
## Pictures of the animals with models of their own - the red fox, the mushroom mammoth, the dragonfly, the
## aeromanta (a development tool; the kit's species: tools/creature_sheet.gd): each built as the game builds it
## (CosmosCreature), by day on a meadow, in six views - whole from the side-front, close on its head, from behind,
## moving seen from the side, from above and its face from the front (the flyers: from below) - one picture an
## animal ("model_<animal>.png": 3 x 2 views) into --out; its triangles, surfaces and build time printed (and
## "model_counts.json"). In a window (its pictures are drawn):
##   godot --path . --position 0,30 --resolution 1600x900 -s tools/animal_sheet.gd -- --bot --mute --out=DIR [fox mammoth dragonfly aeromanta] [--tag=a]
## Class names loaded at run time (a -s script).

const VIEW := Vector2i(640, 480)
## [species id, the head in the model's unit space, the close-up's reach (units), lifted off the ground (m)]
const ANIMALS := {
	"fox": ["fox", Vector3(0, 1.03, -0.88), 0.34, 0.0],
	"mammoth": ["mykelephas", Vector3(0, 1.45, -1.25), 1.0, 0.0],
	"dragonfly": ["dragonfly", Vector3(0, 0.0, -0.66), 0.3, 1.2],
	"aeromanta": ["aeromanta", Vector3(0, 0.0, -0.5), 0.75, 2.2],
}

var _out := "user://animal_sheet"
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
		elif not a.begins_with("--") and ANIMALS.has(a):
			_want.append(a)
	if _want.is_empty():
		_want = ANIMALS.keys()
	DirAccess.make_dir_recursive_absolute(_out)
	for i in 3:
		await process_frame
	var cosmos: GDScript = load("res://scripts/world/space/cosmos.gd")
	cosmos.call("start_noise")
	while cosmos.call("noise_ready") == null:
		await process_frame
	var fauna: GDScript = load("res://scripts/world/life/cosmos_fauna.gd")
	var creature: GDScript = load("res://scripts/world/life/cosmos_creature.gd")
	var models := {
		"fox": load("res://scripts/world/life/cosmos_fox.gd"), "mammoth": load("res://scripts/world/life/cosmos_mammoth.gd"),
		"dragonfly": load("res://scripts/world/life/cosmos_dragonfly.gd"), "aeromanta": load("res://scripts/world/life/cosmos_aeromanta.gd")}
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
	sun.directional_shadow_max_distance = 120.0
	vp.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(800, 800)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.22, 0.33, 0.14)
	gm.roughness = 1.0
	ground.material_override = gm
	vp.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 32.0
	cam.near = 0.02
	cam.far = 900.0
	vp.add_child(cam)
	var counts := {}
	for id: String in _want:
		var spec: Array = ANIMALS[id]
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var k: Dictionary = fauna.call("species", spec[0], rng)
		var cr: Node3D = creature.new()
		cr.call("setup", k, null, 7)
		cr.set_process(false)
		cr.position.y = float(spec[3])
		vp.add_child(cr)
		var size: float = float(k["size"]) * float(k["scale"])
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 8000 and (cr.get("_fox_wait") or cr.get("_fly_wait") or cr.get("_ray_wait")):
			cr.call("_process", 0.016)
			await process_frame
		var rig: Variant = cr.get("_rig")
		if rig != null:   # (standing still: no sitting down, no pounce while it's looked at)
			rig.set("act_t", 1e6)
		for i in 30:
			cr.call("animate", 1.0 / 60.0, 0.0, true, false)
			await process_frame
		var mi: MeshInstance3D = null
		for m: MeshInstance3D in cr.find_children("*", "MeshInstance3D", true, false):
			if m.mesh:
				mi = m
		var tris := 0
		var surfaces := 0
		if mi:
			surfaces = mi.mesh.get_surface_count()
			for s in surfaces:
				var arr := mi.mesh.surface_get_arrays(s)
				tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		var made: Dictionary = (models[id] as GDScript).get("made")
		var ms := float(made.get("build_ms", 0.0))
		counts[id] = {"tris": tris, "surfaces": surfaces, "build_ms": snappedf(ms, 0.1), "size": snappedf(size, 0.01)}
		print("MODEL %s: %d triangles, %d surface(s), built in %.1f ms, x%.2f (%s)" % [id, tris, surfaces, ms, size, k["name"]])
		# Where it is: its body's middle and reach (unit space x its size), its head.
		var base: Node3D = mi.get_parent() as Node3D if not (mi.get_parent() is Skeleton3D) else mi.get_parent().get_parent() as Node3D
		var xf := base.global_transform
		var head: Vector3 = xf * (spec[1] as Vector3)
		var hr: float = float(spec[2]) * size
		var c := xf * Vector3(0, 0.75, 0.0) if rig != null else xf * Vector3(0, 0, 0.1)
		var r := size * (1.25 if id == "fox" else (1.9 if id == "mammoth" else (1.05 if id == "dragonfly" else 1.75)))
		var flyer := rig == null
		var sheet := Image.create_empty(VIEW.x * 3, VIEW.y * 2, false, Image.FORMAT_RGBA8)
		var views := [
			[c, Vector3(-0.75, 0.28, -1.0), r * 3.3],
			[head, Vector3(-0.8, 0.12, -1.0), hr * 3.6],
			[c, Vector3(0.9, 0.45, 1.0), r * 3.3],
			[c, Vector3(-1.0, 0.12, -0.15), r * 3.3],
			[c, Vector3(-0.25, 1.0, -0.35), r * 3.3],
			[head if not flyer else c, Vector3(0.0, 0.08, -1.0) if not flyer else Vector3(-0.35, -1.0, -0.5), hr * 3.6 if not flyer else r * 3.0],
		]
		for vi in views.size():
			var v: Array = views[vi]
			if vi == 3:
				for i in 70:
					cr.call("animate", 1.0 / 60.0, float(k["walk"]) if not flyer else float(k["run"]) * 0.5, false, false)
					if i % 10 == 0:
						await process_frame
			if vi == 4:
				for i in 40:
					cr.call("animate", 1.0 / 60.0, 0.0, true, false)
					if i % 10 == 0:
						await process_frame
			var tgt: Vector3 = v[0]
			cam.position = tgt + (v[1] as Vector3).normalized() * float(v[2])
			cam.look_at(tgt, Vector3.UP if absf((v[1] as Vector3).normalized().y) < 0.9 else Vector3.FORWARD)
			for i in 4:
				await process_frame
			await RenderingServer.frame_post_draw
			var im := vp.get_texture().get_image()
			im.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(im, Rect2i(Vector2i.ZERO, VIEW), Vector2i(VIEW.x * (vi % 3), VIEW.y * (vi / 3)))
		sheet.save_png("%s/%smodel_%s.png" % [_out, _tag, id])
		cr.queue_free()
		await process_frame
	var f := FileAccess.open("%s/%smodel_counts.json" % [_out, _tag], FileAccess.WRITE)
	f.store_string(JSON.stringify(counts, " "))
	f.close()
	print("DONE %d animals" % _want.size())
	quit(0)
