extends RefCounted
## Pictures of a character as the game draws it (merged, pbr_vc), built from its code as saved - run in the bot window by shots.py.
const A := {}
var tree: SceneTree

func run():
	var out := {}
	var B = load("res://scripts/world/models/android/build.gd")
	var skin: GDScript = ResourceLoader.load("res://scripts/world/models/android/skins/%s.gd" % str(A.get("skin", "automaton")), "", ResourceLoader.CACHE_MODE_IGNORE_DEEP)
	if skin == null or not skin.can_instantiate():
		return {"error": "skin doesn't load"}
	var t0 := Time.get_ticks_msec()
	var got: Dictionary = {}
	var fast: bool = A.get("fast", true)     # (the geometry alone, on the clips as last baked: no pauldron fit)
	if fast:
		got = _fast(B, skin)
	else:
		got = B.build(str(A["id"]), skin)
	if got.is_empty():
		return {"error": "no build"}
	out["ms"] = Time.get_ticks_msec() - t0
	out["tris"] = got["info"]["triangles"]
	var root: Node3D = got["root"] if got.has("root") else got["scene"].instantiate()
	Stage3D._infos[str(A["id"])] = got["info"]
	var CM = load("res://scripts/world/models/cosmos_models.gd")
	for k in CM._meshes.keys():
		if str(k).begins_with(str(A["id"])):
			CM._meshes.erase(k)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	tree.root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.095, 0.11) if not A.get("white", false) else Color(0, 0, 0)
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.55, 0.62, 0.75)
	sm.sky_horizon_color = Color(0.78, 0.8, 0.84)
	sm.ground_bottom_color = Color(0.16, 0.16, 0.18)
	sm.ground_horizon_color = Color(0.42, 0.42, 0.45)
	var sky := Sky.new()
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.42
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.ssao_enabled = true
	env.ssao_radius = 0.15
	env.ssao_intensity = 1.5
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.light_energy = 1.05
	key.light_color = Color(1.0, 0.97, 0.92)
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 12.0
	key.shadow_bias = 0.02
	vp.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.4
	fill.light_color = Color(0.72, 0.82, 1.0)
	vp.add_child(fill)
	vp.add_child(root)
	CM.apply(root, str(A["id"]), [], A.get("hide", ["gear:rifle"]))
	var mi: MeshInstance3D = root.find_child("Body", true, false)
	out["verts"] = (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	out["merged_tris"] = (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var ap: AnimationPlayer = root.get_node("AnimationPlayer")
	var sk: Skeleton3D = root.get_node("Rig/Skeleton3D")
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.current = true
	for s in A["shots"]:
		vp.size = Vector2i(int(s.get("w", 700)), int(s.get("h", 1100)))
		var clip := str(s.get("clip", "idle"))
		if clip == "rest":
			ap.stop()
			sk.reset_bone_poses()
		else:
			ap.play(clip)
			ap.seek(float(s.get("t", 0.0)) * ap.get_animation(clip).length, true)
			ap.pause()
		if s.has("weapon"):   # (dressed in it, its hands closed on it - as the game does)
			if str(sk.get_meta("wpn", "?")) != str(s["weapon"]):
				sk.set_meta("wpn", str(s["weapon"]))
				load("res://scripts/world/models/equip_rig.gd").dress(root, str(A["id"]), [s["weapon"]] if s["weapon"] != "" else [], mi.get_surface_override_material(0), null, {"sling": false})
				load("res://scripts/world/player/hand_grip.gd").ensure(sk)
			ap.play()   # (the modifiers run as it plays)
			ap.speed_scale = 0.0
			for i in 14:
				await tree.process_frame
		var az := deg_to_rad(float(s.get("az", 0.0)))   # 0 its front, + its left side
		var el := deg_to_rad(float(s.get("el", 0.0)))
		var at := Vector3(s["at"][0], s["at"][1], s["at"][2])
		if s.has("bone"):
			at = sk.global_transform * (sk.get_bone_global_pose(sk.find_bone(s["bone"])) * at)
		var fr: Vector3 = Vector3(0, 0, 1) * float(A.get("face", 1.0))
		var d := (fr * cos(az) + Vector3(1, 0, 0) * float(A.get("face", 1.0)) * sin(az)) * cos(el) + Vector3.UP * sin(el)
		if s.has("fov"):
			cam.projection = Camera3D.PROJECTION_PERSPECTIVE
			cam.fov = float(s["fov"])
			cam.position = at + d * float(s["size"]) * 0.5 / tan(deg_to_rad(float(s["fov"]) * 0.5))
		else:
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = float(s["size"])
			cam.position = at + d * 4.0
		cam.near = 0.02
		cam.far = 40.0
		cam.look_at(at, Vector3.UP if absf(el) < 1.5 else fr)
		key.rotation = Vector3(deg_to_rad(-42), cam.rotation.y + deg_to_rad(float(s.get("light", -38))), 0)
		fill.rotation = Vector3(deg_to_rad(-15), cam.rotation.y + deg_to_rad(60), 0)
		for i in 3:
			await tree.process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png("%s/%s.png" % [A["out"], s["name"]])
	vp.queue_free()
	return out


func _fast(B, skin) -> Dictionary:
	var C = load("res://scripts/world/models/android/characters.gd")
	if not tree.root.has_meta("aut_old_" + str(A["id"])):
		tree.root.set_meta("aut_old_" + str(A["id"]), C.ensure(str(A["id"])))
	var old: Dictionary = tree.root.get_meta("aut_old_" + str(A["id"]))
	var sk = skin.new()
	var r = load("res://scripts/world/models/android/rig.gd").for_skin(sk)
	var k = load("res://scripts/world/models/android/kit.gd").new()
	k.clear()
	k.REST = r.REST
	k.PARENT = r.PARENT
	k.GUN_FOLD = r.GUN_FOLD
	k.POD = r.POD
	sk.build(k)
	k.bake_decals()
	k.rig_parts()
	var made: Array = k.merge_parts()
	if sk.has_method("merged"):
		sk.merged(k, made)
	var meshes: Dictionary = k.export_meshes(made)
	var bi := {}
	for i in r.ORDER.size():
		bi[r.ORDER[i]] = i
	var root: Node3D = old["scene"].instantiate()
	var skel: Skeleton3D = root.get_node("Rig/Skeleton3D")
	for n in ["Body", "Detail"]:
		var o = skel.get_node_or_null(n)
		if o:
			skel.remove_child(o)
			o.free()
	var mats := {}
	var ec := {}
	var tris := 0
	var used := []
	for q in [["Body", "body"], ["Detail", "detail"]]:
		if meshes.get(q[0]) != null:
			skel.add_child(B.node_of(q[0], "p_" + q[0], meshes[q[0]], bi, B.skin_of(r), mats, k.MATS, q[1], ec))
			tris += int(ec[q[1]][1]["stats"]["tris"])
			used.append_array(Array(meshes[q[0]].mats))
	var info: Dictionary = old["info"].duplicate()
	info["materials"] = k.material_table(used)
	info["triangles"] = tris
	return {"root": root, "info": info}
