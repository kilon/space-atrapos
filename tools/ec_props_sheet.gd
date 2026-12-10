extends SceneTree
## Before / after sheets of the vehicles and props as ECurve quad cages (props_ec.gd - track D4; a development tool):
## each asset built the old way and as cages (the Engine meta "props_ec"), drawn as the game draws it (its material) in
## three panels side by side - old | cages | cages with their quads drawn over - one PNG a view into --out. In a window:
##   godot --path . --position 0,30 --resolution 1600x900 -s tools/ec_props_sheet.gd -- --bot --mute --out=DIR [names...]
## (names: barge stop tiller harvester sprayer farm_loader loader arm container crate helmets vambraces shields
## pistols rifle axes spears loot loot2 waystone; none: all.)

const VIEWS := [["front", Vector3(-0.9, 0.55, -1.25)], ["rear", Vector3(1.0, 0.45, 1.2)]]
const PEC := "res://scripts/world/models/props_ec.gd"
const CUSTOM := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT

var _out := "user://ec_props_sheet"
var _want: Array = []


func _initialize() -> void:
	_run()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif not a.begins_with("--"):
			_want.append(a)
	DirAccess.make_dir_recursive_absolute(_out)
	for i in 3:
		await process_frame
	var cosmos: Variant = load("res://scripts/world/space/cosmos.gd")   # (the materials' wear noise, when it compiles here)
	if cosmos is GDScript and (cosmos as GDScript).can_instantiate():
		cosmos.call("start_noise")
		for i in 600:
			if cosmos.call("noise_ready") != null:
				break
			await process_frame
	print("ec_props_sheet: noise ready")
	var vp := SubViewport.new()
	vp.size = Vector2i(1100, 760)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.06, 0.08)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.22, 0.24, 0.28)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.1
	env.tonemap_white = 8.0
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_hdr_threshold = 1.2
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.85, -2.4, 0)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	vp.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation = Vector3(0.7, 0.8, 0)
	fill.light_energy = 0.35
	fill.light_color = Color(0.6, 0.75, 1.0)
	vp.add_child(fill)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.near = 0.01
	cam.far = 500.0
	vp.add_child(cam)
	var names := ["barge", "stop", "tiller", "harvester", "sprayer", "farm_loader", "loader", "arm", "container", "crate", "helmets",
		"vambraces", "shields", "pistols", "rifle", "axes", "spears", "loot", "loot2", "waystone"]
	var times: Array = []
	for nm: String in names:
		if not _want.is_empty() and not _want.has(nm):
			continue
		print("ec_props_sheet: ", nm)
		var built: Array = []   # [old holder, ec holder, ecm list]
		for on in [false, true]:
			load(PEC).call("set_ec", on)
			var t0 := Time.get_ticks_usec()
			var r: Array = _make(nm)
			times.append("%s %s %.1f ms" % [nm, "ec" if on else "old", (Time.get_ticks_usec() - t0) / 1000.0])
			built.append(r)
		load(PEC).call("set_ec", false)
		var old: Node3D = built[0][0]
		var ec: Node3D = built[1][0]
		var models: Array = built[1][1]
		var box := _aabb(ec)
		for view: Array in VIEWS:
			var imgs: Array = []
			for k in 3:
				var h: Node3D = old if k == 0 else ec
				vp.add_child(h)
				var wire: Node3D = null
				if k == 2:
					wire = _wire(models)
					vp.add_child(wire)
				var dir := (view[1] as Vector3).normalized()
				var c := box.get_center()
				var dist := box.size.length() * 1.75 + 0.05
				cam.look_at_from_position(c + dir * dist, c, Vector3.UP if absf(dir.y) < 0.95 else Vector3.FORWARD)
				for i in 4:
					await process_frame
				await RenderingServer.frame_post_draw
				imgs.append(vp.get_texture().get_image())
				vp.remove_child(h)
				if wire:
					vp.remove_child(wire)
					wire.free()
			_side_by_side(imgs).save_png(_out.path_join("%s_%s.png" % [nm, view[0]]))
		old.free()
		ec.free()
	print("ec_props_sheet: " + ", ".join(times))
	quit()


## Asset `nm` built (as props_ec is set now): [holder Node3D (its meshes placed, the game's materials), [[ECM, xf of
## each layer's bone or Transform3D()]...]].
func _make(nm: String) -> Array:
	var h := Node3D.new()
	var models: Array = []
	var hull: Material = _EK().mat("hull", "athens")
	var put := func(src: Variant, mat: Material, xf := Transform3D()) -> void:
		var m: Mesh = src if src is Mesh else _mesh(src)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = mat
		mi.transform = xf
		h.add_child(mi)
	match nm:
		"barge", "stop":
			var r: Dictionary = load("res://scripts/world/looks/hover_barge_look.gd").call("build", 3, {"part": "stop"} if nm == "stop" else {})
			put.call(r["post" if nm == "stop" else "hull"], hull)
			models.append([r.get("model", {}), {}])
		"tiller", "harvester", "sprayer", "farm_loader":
			var r: Dictionary = load("res://scripts/world/looks/farm_hover_look.gd").call("build", 5, {"kind": "loader" if nm == "farm_loader" else nm})
			put.call(r["hull"], hull)
			models.append([r.get("model", {}), {}])
		"loader":
			var r: Dictionary = load("res://scripts/world/looks/loader_look.gd").call("build", 0, {})
			put.call(r["body"], hull)
			var cz := float(r["clamp_z"])
			var dz := float(r["deck_z"])
			put.call(r["clamp"], hull, Transform3D(Basis(), Vector3(0, 0, dz - cz)))
			put.call(r["clamp"], hull, Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, dz + cz)))
			models.append([r.get("model", {}), {}])
		"arm":
			var r: Dictionary = load("res://scripts/world/looks/cargo_arm_look.gd").call("build", 0, {"runway": [5.0, 0.2]})
			var cx := float(r["cross"])
			var su := float(r["su"])
			put.call(r["housing"], hull)
			put.call(r["runway"], hull)
			for s in r["stages"]:
				put.call(s, hull)
			for k in 2:
				put.call(r["trolley"], hull, Transform3D(Basis(), Vector3(cx if k == 1 else -cx, 0, 0)))
			for k in ["spreader", "jaws_p", "jaws_n"]:
				put.call(r[k], hull, Transform3D(Basis(), Vector3(0, su, 0)))
			var len := maxf(float(r["trolley_bot"]) - su - float(r["spread_t"]), 0.01)
			for k in 4:
				put.call(r["cable"], hull, Transform3D(Basis.from_scale(Vector3(1, len, 1)), Vector3(cx if k % 2 == 1 else -cx, float(r["trolley_bot"]), float(r["cable_z"]) * (1 if k < 2 else -1))))
			models.append([r.get("model", {}), {}])
		"container":
			for s in 2:
				var r: Dictionary = load("res://scripts/world/looks/container_look.gd").call("build", s, {})
				var xf := Transform3D(Basis(), Vector3(s * 2.6, 0, 0))
				put.call(r["mesh"], hull, xf)
				models.append([r.get("model", {}), {}, xf])
		"crate":
			for red in [false, true]:
				var xf := Transform3D(Basis(), Vector3(1.5 if red else 0.0, 0, 0))
				var cm: ArrayMesh = _EK().crate_mesh(red)
				put.call(cm, hull, xf)
				if cm.has_meta("ec_objects"):
					models.append([load(PEC).call("model", "crate", [["body", "Crate", cm]]), {}, xf])
		"helmets", "vambraces", "shields":
			var items: Array = {"helmets": ["bronze_helmet", "crested_helmet", "visor_helmet"], "vambraces": ["bronze_vambraces", "plated_vambraces"],
				"shields": ["buckler_field", "aegis_field"]}[nm]
			var EQ: GDScript = load("res://scripts/world/looks/equipment_look.gd")
			var rest: Dictionary = EQ.get_script_constant_map()["REST"]
			for i in items.size():
				var r: Dictionary = EQ.call("build", 0, {"item": items[i]})
				var off := Transform3D(Basis(), Vector3(i * 0.42, 0, 0))
				for p: Dictionary in r["parts"]:
					var mat: Material = _rig().call("field_material") if p["field"] else _rig().call("material")
					put.call(p["arrays"], mat, off * (rest[str(p["bone"])] as Transform3D))
				models.append([r.get("model", {}), rest, off])
		"pistols", "rifle", "axes", "spears":
			var items: Array = {"pistols": ["bolt_pistol", "plasma_pistol"], "rifle": ["marksman_rifle"], "axes": ["labrys", "storm_labrys"],
				"spears": ["dory_spear", "lightning_spear"]}[nm]
			for i in items.size():
				var r: Dictionary = load("res://scripts/world/looks/weapon_look.gd").call("build", 0, {"item": items[i]})
				var off := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(i * 0.3, 0, 0))   # (the barrel / haft up)
				for p: Dictionary in r["parts"]:   # (every piece in the grip's space, as drawn)
					put.call(p["arrays"], _rig().call("material"), off)
				models.append([r.get("model", {}), {}, off])
		"loot", "loot2":
			var p := {} if nm == "loot" else {"clasp_shape": 2, "pin": 0.03, "dye": 2, "slump": 0.15}
			var r: Dictionary = _LL().build(0, p)
			put.call(r["arrays"], _LL().material())
			models.append([r.get("model", {}), {}])
		"waystone":
			var made: Dictionary = _CA().make(load("res://scripts/world/assets/waystone.gd"), 4, {"empire": "athens"})
			var n: Node3D = _CA().node(made)
			h.add_child(n)
			models.append([made.get("model", {}), {}])
	return [h, models]


func _EK() -> GDScript:
	return load("res://scripts/world/models/empire_kit.gd")


func _LL() -> GDScript:
	return load("res://scripts/world/looks/loot_look.gd")


func _CA() -> GDScript:
	return load("res://scripts/world/assets/custom_assets.gd")


func _rig() -> GDScript:
	return load("res://scripts/world/models/equip_rig.gd")


## Mesh arrays as an ArrayMesh (CUSTOM0 as floats when there).
func _mesh(a: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	if (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		return m
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, CUSTOM if a[Mesh.ARRAY_CUSTOM0] != null else 0)
	return m


func _aabb(n: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null:
			continue
		var b := mi.global_transform * mi.mesh.get_aabb() if mi.is_inside_tree() else _xf_of(mi, n) * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func _xf_of(n: Node3D, top: Node3D) -> Transform3D:
	var xf := n.transform
	var p := n.get_parent()
	while p != null and p != top and p is Node3D:
		xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


## The cages' quads as lines: each layer by its xf (and its objects' bone's rest place `rest[bone]`, then `off`).
func _wire(models: Array) -> Node3D:
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var any := false
	for e: Array in models:
		var ecm: Dictionary = e[0]
		var rest: Dictionary = e[1]
		var off: Transform3D = e[2] if e.size() > 2 else Transform3D()
		for L: Dictionary in ecm.get("layers", []):
			var lx: Transform3D = L.get("xf", Transform3D())
			for o: Dictionary in L.get("objects", []):
				var bx := Transform3D()
				var key := str(o.get("bone", ""))
				if rest.has(key):
					bx = rest[key]
				elif rest.has(str(L.get("part", ""))):
					bx = rest[str(L["part"])]
				var xf: Transform3D = off * bx * lx * (o.get("xf", Transform3D()) as Transform3D)
				var p: PackedVector3Array = o["p"]
				var f: PackedInt32Array = o["f"]
				for k in f.size() / 4:
					for j in 4:
						im.surface_add_vertex(xf * p[f[4 * k + j]])
						im.surface_add_vertex(xf * p[f[4 * k + (j + 1) % 4]])
						any = true
	if not any:
		im.surface_add_vertex(Vector3.ZERO)
		im.surface_add_vertex(Vector3.ZERO)
	im.surface_end()
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, fog_disabled;\nvoid vertex() { POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0); POSITION.z += 0.002 * POSITION.w; }\nvoid fragment() { ALBEDO = vec3(0.1, 1.0, 0.75); }\n"
	var mat := ShaderMaterial.new()
	mat.shader = sh
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Panels in a row: one picture.
func _side_by_side(imgs: Array) -> Image:
	var w := 0
	var h := 0
	var small: Array = []
	for im: Image in imgs:
		var c := im.duplicate() as Image
		c.convert(Image.FORMAT_RGB8)
		c.resize(c.get_width() * 2 / 3, c.get_height() * 2 / 3, Image.INTERPOLATE_LANCZOS)
		small.append(c)
		w += c.get_width()
		h = maxi(h, c.get_height())
	var out := Image.create(w + 4 * (small.size() - 1), h, false, Image.FORMAT_RGB8)
	out.fill(Color(0.3, 0.3, 0.3))
	var x := 0
	for c: Image in small:
		out.blit_rect(c, Rect2i(Vector2i.ZERO, c.get_size()), Vector2i(x, 0))
		x += c.get_width() + 4
	return out
