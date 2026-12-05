extends SceneTree
## Pictures of the space monsters and the sea's animals, to look them over (a development tool): each of the nine
## monsters (CosmosMonster.KINDS) built as the game builds it (CosmosMonster.Body.make - one mesh, monster.gdshader)
## out in the dark with a sun on it, and each of a sea world's animals (UnderwaterLook.design_of: three fish, a ray,
## an eel, a jellyfish - underwater_life.gdshader) in blue water - seen whole from the front-side, close on its head
## and eyes, and from behind: one picture a creature (its views side by side), contact sheets of them all into --out,
## its triangles and how long it took to build printed and in "counts.json". In a window (its pictures are drawn):
##   godot --path . --position 0,30 --resolution 1600x900 -s tools/monster_sheet.gd -- --bot --mute --out=DIR [monsters | sea | cetus hydra fish0 ray ...] [--tag=a] [--seed=3]
## (no names: all of them.) Class names loaded at run time (a -s script).

const VIEW := Vector2i(640, 480)
const SEA := ["fish0", "fish1", "fish2", "ray", "eel", "jelly"]

var _out := "user://monster_sheet"
var _want: Array = []
var _tag := ""
var _seed := 3
var _vp: SubViewport
var _cam: Camera3D
var _env: Environment
var _sun: DirectionalLight3D
var _fill: DirectionalLight3D
var _counts := {}
var _tiles: Array = []


func _initialize() -> void:
	_run()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--tag="):
			_tag = a.trim_prefix("--tag=") + "_"
		elif a.begins_with("--seed="):
			_seed = int(a.trim_prefix("--seed="))
		elif not a.begins_with("--"):
			_want.append(a)
	DirAccess.make_dir_recursive_absolute(_out)
	for i in 3:
		await process_frame
	var cosmos: GDScript = load("res://scripts/world/space/cosmos.gd")
	cosmos.call("start_noise")
	while cosmos.call("noise_ready") == null:
		await process_frame
	var mon: GDScript = load("res://scripts/world/space/cosmos_monster.gd")
	var kinds: Array = mon.get_script_constant_map()["KINDS"]
	var ids: Array = []
	for w in (_want if not _want.is_empty() else ["monsters", "sea"]):
		if w == "monsters":
			ids.append_array(kinds)
		elif w == "sea":
			ids.append_array(SEA)
		elif w in kinds or w in SEA:
			ids.append(w)
	_vp = SubViewport.new()
	_vp.size = VIEW
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_white = 8.0
	_env.tonemap_exposure = 1.1
	_env.glow_enabled = true
	_env.glow_intensity = 0.55
	_env.glow_strength = 0.9
	_env.glow_bloom = 0.04
	_env.glow_hdr_threshold = 1.1
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	var we := WorldEnvironment.new()
	we.environment = _env
	_vp.add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.rotation = Vector3(-0.7, -2.4, 0)
	_vp.add_child(_sun)
	_fill = DirectionalLight3D.new()
	_fill.rotation = Vector3(0.5, 0.9, 0)
	_vp.add_child(_fill)
	_cam = Camera3D.new()
	_cam.fov = 32.0
	_vp.add_child(_cam)
	var sea_design := {}
	for id: String in ids:
		if id in kinds:
			await _monster(mon, id)
		else:
			if sea_design.is_empty():
				sea_design = _sea_design()
			await _sea(id, sea_design)
	# The contact sheets: 6 creatures a page.
	var page := 0
	for i in range(0, _tiles.size(), 6):
		var n := mini(6, _tiles.size() - i)
		var sheet := Image.create_empty(VIEW.x * 3 / 2, VIEW.y / 2 * n, false, Image.FORMAT_RGBA8)
		for j in n:
			sheet.blit_rect(_tiles[i + j], Rect2i(0, 0, VIEW.x * 3 / 2, VIEW.y / 2), Vector2i(0, VIEW.y / 2 * j))
		sheet.save_png("%s/%ssheet%d.png" % [_out, _tag, page])
		page += 1
	var f := FileAccess.open("%s/%scounts.json" % [_out, _tag], FileAccess.WRITE)
	f.store_string(JSON.stringify(_counts, " "))
	f.close()
	print("DONE %d creatures" % ids.size())
	quit(0)


## Out in the dark: a sun on it, a faint cold light from the other side.
func _space() -> void:
	_env.background_color = Color(0.006, 0.008, 0.014)
	_env.ambient_light_color = Color(0.5, 0.6, 0.8)
	_env.ambient_light_energy = 0.1
	_env.fog_enabled = false
	_sun.light_color = Color(1.0, 0.96, 0.9)
	_sun.light_energy = 1.15
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 3000.0
	_fill.light_color = Color(0.4, 0.55, 0.9)
	_fill.light_energy = 0.25
	_cam.near = 1.0
	_cam.far = 20000.0


## Under a sea: blue all round, the light from above.
func _water() -> void:
	_env.background_color = Color(0.015, 0.12, 0.2)
	_env.ambient_light_color = Color(0.25, 0.6, 0.75)
	_env.ambient_light_energy = 0.5
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.015, 0.12, 0.2)
	_env.fog_density = 0.02
	_sun.light_color = Color(0.8, 0.95, 1.0)
	_sun.light_energy = 1.0
	_sun.shadow_enabled = false
	_fill.light_color = Color(0.2, 0.5, 0.7)
	_fill.light_energy = 0.3
	_cam.near = 0.01
	_cam.far = 300.0


func _monster(mon: GDScript, kind: String) -> void:
	_space()
	var consts := mon.get_script_constant_map()
	var body: GDScript = consts["Body"]
	var types: GDScript = load("res://scripts/sim/enemy_types.gd")
	var info: Dictionary = (types.get_script_constant_map()["MONSTERS"] as Dictionary).get(kind, {})
	var L := float(info.get("length", 300.0))
	var col: Color = info.get("color", Color(0.45, 1.0, 0.55))
	var t0 := Time.get_ticks_usec()
	var out: Dictionary = body.call("make", kind, L, col, _seed)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	var mesh: ArrayMesh = out["mesh"]
	var mat := ShaderMaterial.new()
	mat.shader = consts["SHADER"]
	mat.set_shader_parameter("glow_color", col)
	mat.set_shader_parameter("speed", 0.9 if L > 400 else 1.1)
	mat.set_shader_parameter("scale", 400.0 / maxf(L, 1.0))   # (as CosmosMonster.setup: the skin's grain by the beast's size)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	_vp.add_child(mi)
	var arr := mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var tris := (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	# (its head: where its eyes are - the vertices that glow as eyes do, or made of eye; the first pair's)
	var c0: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
	var eye := Vector3.ZERO
	var ne := 0
	var first := Vector3.INF
	for i in vs.size():
		var is_eye := absf(c0[i * 4 + 2] - 2.5) < 0.01 or int(c0[i * 4 + 3] + 0.5) / 8 == 2
		if not is_eye:
			continue
		if first == Vector3.INF:
			first = vs[i]
		if vs[i].distance_to(first) < L * 0.09:
			eye += vs[i]
			ne += 1
	var box := mesh.get_aabb()
	var c := box.get_center()
	var r := box.size.length() * 0.5
	var head := eye / ne if ne > 0 else Vector3(0, 0, box.position.z + box.size.z * 0.15)
	var hr := L * (0.09 if ne > 0 else 0.3)
	if kind in ["skylla", "echidna"]:
		hr = L * 0.06
	_counts[kind] = {"tris": tris, "verts": vs.size(), "build_ms": snappedf(ms, 0.1), "surfaces": mesh.get_surface_count(), "length_m": L}
	print("MONSTER %s: %d triangles, %d vertices, %d surface, built in %.1f ms, %.0f m long" % [kind, tris, vs.size(), mesh.get_surface_count(), ms, L])
	await _shoot(kind, "monster_", [[c, Vector3(-0.75, 0.3, -1.0), r * 3.7], [head, Vector3(-0.7, 0.12, -1.0), hr * 3.4], [c, Vector3(0.9, 0.45, 1.0), r * 3.7]])
	mi.queue_free()
	await process_frame


func _sea_design() -> Dictionary:
	var ps: GDScript = load("res://scripts/world/space/planet_shape.gd")
	var sh: Object = ps.new()
	sh.set("look", {"land_mid": Color(0.3, 0.45, 0.25), "land_low": Color(0.7, 0.65, 0.5)})
	var ul: GDScript = load("res://scripts/world/looks/underwater_look.gd")
	var t0 := Time.get_ticks_usec()
	var dz: Dictionary = ul.call("design_of", sh, _seed)
	print("SEA design (all of a sea's life: plants and animals) built in %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	return dz


func _sea(id: String, dz: Dictionary) -> void:
	_water()
	var ul: GDScript = load("res://scripts/world/looks/underwater_look.gd")
	var arrays: Array
	var kind := 0
	var size := 1.0
	var glow := 0.0
	if id.begins_with("fish"):
		var f: Dictionary = dz["fish"][int(id.trim_prefix("fish"))]
		arrays = f["arrays"]
		size = float(f["size"])
	elif id == "ray":
		arrays = dz["ray"]["arrays"]
		kind = 1
		size = 1.5
	elif id == "eel":
		arrays = dz["eel"]["arrays"]
		kind = 2
		size = float(dz["eel"]["size"])
	else:
		arrays = dz["jelly"]["arrays"]
		kind = 3
		size = float(dz["jelly"]["size"])
		glow = float(dz["jelly"]["glow"])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays.slice(0, Mesh.ARRAY_MAX))
	var mat: ShaderMaterial = ul.call("life_material", kind, size, 0.0)
	mat.set_shader_parameter("glow", glow)
	mat.set_shader_parameter("fill", Vector3(0.03, 0.07, 0.09))
	if mat.shader.get_shader_uniform_list().any(func(u): return u["name"] == "noise_tex"):
		mat.set_shader_parameter("noise_tex", (load("res://scripts/world/space/cosmos.gd") as GDScript).call("noise_ready"))
	var node: Node3D
	var s := size
	if kind == 0 or kind == 3:   # (a school's, a bloom's: one of it, in the middle of its slot)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		mm.set_instance_custom_data(0, Color(0.5, 0.5, 0.5, 0.5))
		mm.custom_aabb = AABB(Vector3.ONE * -16.0, Vector3.ONE * 32.0)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		node = mmi
		s = size * (0.8 + 0.4 * fposmod(0.5 * 13.7, 1.0)) if kind == 0 else size * (0.75 + 0.5 * fposmod(0.5 * 7.3, 1.0))
	else:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.scale = Vector3.ONE * size
		node = mi
	(node as GeometryInstance3D).material_override = mat
	_vp.add_child(node)
	var vs: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: Variant = arrays[Mesh.ARRAY_INDEX]
	var tris: int = (idx as PackedInt32Array).size() / 3 if idx is PackedInt32Array and not (idx as PackedInt32Array).is_empty() else vs.size() / 3
	var b := mesh.get_aabb()
	var box := AABB(b.position * s, b.size * s)
	var c := box.get_center()
	var r := box.size.length() * 0.5
	var head := Vector3(0, c.y + box.size.y * 0.1, box.position.z + box.size.z * 0.1)
	var hr := r * 0.3
	if kind == 3:   # (a jellyfish: its bell)
		head = Vector3(0, box.position.y + box.size.y * 0.85, 0)
		hr = r * 0.45
		c.y += 0.6 * 0.0
	elif kind == 2:
		hr = r * 0.12
		head = Vector3(0, c.y, box.position.z + box.size.z * 0.03)
	elif kind == 1:
		hr = r * 0.35
	_counts[id] = {"tris": tris, "verts": vs.size(), "size_m": snappedf(box.size.z, 0.01)}
	print("SEA %s: %d triangles, %d vertices, %.2f m long" % [id, tris, vs.size(), box.size.z])
	await _shoot(id, "sea_", [[c, Vector3(-0.75, 0.3, -1.0), r * 3.7], [head, Vector3(-0.8, 0.2, -1.0), hr * 3.4], [c, Vector3(0.9, 0.5, 1.0), r * 3.7]], kind == 3)
	node.queue_free()
	await process_frame


## The views [[target, from (a direction), how far]...] of what's in the viewport, side by side into a picture.
func _shoot(id: String, pre: String, views: Array, bob := false) -> void:
	var row := Image.create_empty(VIEW.x * views.size(), VIEW.y, false, Image.FORMAT_RGBA8)
	for vi in views.size():
		var v: Array = views[vi]
		var tgt: Vector3 = v[0]
		for i in 5:
			var at := tgt
			if bob:   # (a jellyfish bobs in its shader: the camera with it)
				at.y += sin(Time.get_ticks_msec() / 1000.0 * 0.35 + PI) * 0.6
			_cam.position = at + (v[1] as Vector3).normalized() * float(v[2])
			_cam.look_at(at, Vector3.UP)
			await process_frame
		await RenderingServer.frame_post_draw
		var im := _vp.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		row.blit_rect(im, Rect2i(Vector2i.ZERO, VIEW), Vector2i(VIEW.x * vi, 0))
	row.save_png("%s/%s%s%s.png" % [_out, _tag, pre, id])
	var small := row.duplicate() as Image
	small.resize(VIEW.x * 3 / 2, VIEW.y / 2, Image.INTERPOLATE_LANCZOS)
	_tiles.append(small)
