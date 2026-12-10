extends Node
## Before / after sheets of the creatures and monsters as ECurve quad cages (creature_ec.gd - track D6; a development
## tool): each one built the old way and as cages (the Engine meta "creature_ec"), drawn as the game draws it, in three
## panels side by side - old (posed) | cages (posed) | cages at rest with their quads drawn over - one PNG each into
## --out, a contact sheet a group, and the build times (numbers.json). A node: run it in my bot window (one window -
## CLAUDE.md), its arguments in the meta "args":
##   LIVE_PORT=6072 python3 tools/live.py run 'var n = ResourceLoader.load("res://tools/ec_creature_sheet.gd", "", ResourceLoader.CACHE_MODE_REPLACE).new(); n.set_meta("args", ["--out=DIR", "fox"]); tree.root.add_child(n)'
## (or from a -s SceneTree script: the same, added to its root; it frees itself when done - "ec_creature_sheet: done").
## (names: a species (CosmosFauna.SPECIES), a set (fo ic vo), a monster kind (CosmosMonster.KINDS), "monsters", or one of
## sky_whale arachne arachne_web kraken glowworm fish:<species> "sea"; none: all.) Class names loaded at run time (a -s script).

const VIEW := Vector2i(720, 540)
const CEC := "res://scripts/world/life/creature_ec.gd"

var _out := "user://ec_creature_sheet"
var _want: Array = []
var _vp: SubViewport
var _cam: Camera3D
var _numbers := {}


func _ready() -> void:
	_run()


func _run() -> void:
	for a in get_meta("args", OS.get_cmdline_user_args()):
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif not a.begins_with("--"):
			_want.append(a)
	DirAccess.make_dir_recursive_absolute(_out)
	for i in 3:
		await get_tree().process_frame
	var cosmos: GDScript = load("res://scripts/world/space/cosmos.gd")
	cosmos.call("start_noise")
	for i in 900:
		if cosmos.call("noise_ready") != null:
			break
		await get_tree().process_frame
	_scene()
	var fauna: GDScript = load("res://scripts/world/life/cosmos_fauna.gd")
	var consts := fauna.get_script_constant_map()
	var sets: Dictionary = consts["SETS"]
	var kinds: Array = load("res://scripts/world/space/cosmos_monster.gd").get_script_constant_map()["KINDS"]
	var FL: GDScript = load("res://scripts/world/looks/fish_look.gd")
	var fish: Array = (FL.get_script_constant_map()["LOOKS"] as Dictionary).keys()
	var sea := ["sky_whale", "arachne", "arachne_web", "kraken", "glowworm"]
	for s: String in fish:
		sea.append("fish:" + s)
	var groups := {"fauna": [], "monsters": [], "sea": []}
	var all := _want.is_empty()
	for w: String in (["fo", "ic", "vo", "monsters", "sea"] if all else _want):
		if sets.has(w):
			groups["fauna"].append_array(sets[w])
		elif (consts["SPECIES"] as Dictionary).has(w):
			groups["fauna"].append(w)
		elif w == "monsters":
			groups["monsters"].append_array(kinds)
		elif w in kinds:
			groups["monsters"].append(w)
		elif w == "sea":
			groups["sea"].append_array(sea)
		elif w in sea:
			groups["sea"].append(w)
	for g: String in groups:
		var tiles: Array = []
		for nm: String in groups[g]:
			print("ec_creature_sheet: ", nm)
			var img: Image = await _item(g, nm)
			if img == null:
				continue
			img.save_png(_out.path_join("%s.png" % nm.replace(":", "_")))
			var small := img.duplicate() as Image
			small.resize(img.get_width() / 2, img.get_height() / 2, Image.INTERPOLATE_LANCZOS)
			tiles.append(small)
		_contact(tiles, g)
	load(CEC).call("set_on", false)
	var f := FileAccess.open(_out.path_join("numbers.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(_numbers, " "))
	f.close()
	print("ec_creature_sheet: done")
	queue_free()


func _scene() -> void:
	_vp = SubViewport.new()
	_vp.size = VIEW
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.36, 0.44, 0.54)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.54, 0.6)
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_hdr_threshold = 1.2
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.85, -2.5, 0)
	sun.light_energy = 1.5
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	_vp.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation = Vector3(0.6, 0.8, 0)
	fill.light_energy = 0.35
	fill.light_color = Color(0.6, 0.75, 1.0)
	_vp.add_child(fill)
	_cam = Camera3D.new()
	_cam.fov = 32.0
	_cam.near = 0.02
	_cam.far = 5000.0
	_vp.add_child(_cam)


## One item's three panels: old posed | cages posed | cages at rest + their quads.
func _item(g: String, nm: String) -> Image:
	var imgs: Array = []
	var box := AABB()
	var view := Vector3(-0.8, 0.35, -1.0)
	for k in 3:
		load(CEC).call("set_on", k > 0)
		var t0 := Time.get_ticks_usec()
		var made: Array = await _make(g, nm, k < 2)
		var us := Time.get_ticks_usec() - t0
		if made.is_empty():
			return null
		if k < 2:
			_numbers[nm] = (_numbers.get(nm, {}) as Dictionary).merged({"ec_ms" if k == 1 else "old_ms": snappedf(us / 1000.0, 0.1)})
		var h: Node3D = made[0]
		if not h.is_inside_tree():
			_vp.add_child(h)
		var wire: Node3D = null
		if k == 2:
			wire = _wire(made[1], h)
			_vp.add_child(wire)
		for i in 3:
			await get_tree().process_frame
		if k == 0:
			box = _box(h)
			if g == "sea" and nm == "arachne_web":
				view = Vector3(-0.3, 0.2, 1.0)
		var c := box.get_center()
		var dist := maxf(box.size.length() * 0.5, 0.15) * 3.6
		_cam.look_at_from_position(c + view.normalized() * dist, c, Vector3.UP)
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := _vp.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		imgs.append(im)
		h.queue_free()
		if wire:
			wire.queue_free()
		await get_tree().process_frame
	return _side_by_side(imgs)


## Item `nm` built (as the switch is now): [holder Node3D in the viewport (posed when `posed`), [[ECM, Node3D the model
## hangs in or null (the holder)]...]].
func _make(g: String, nm: String, posed: bool) -> Array:
	var models: Array = []
	match g:
		"fauna":
			var fauna: GDScript = load("res://scripts/world/life/cosmos_fauna.gd")
			var rng := RandomNumberGenerator.new()
			rng.seed = 7
			var kd: Dictionary = fauna.call("species", nm, rng)
			var cr: Node3D = load("res://scripts/world/life/cosmos_creature.gd").new()
			cr.call("setup", kd, null, 7)
			cr.set_process(false)
			_vp.add_child(cr)
			var t0 := Time.get_ticks_msec()
			while Time.get_ticks_msec() - t0 < 20000 and (cr.get("_fox_wait") or cr.get("_fly_wait") or cr.get("_ray_wait")):
				cr.call("_process", 0.016)
				await get_tree().process_frame
			if posed:
				for i in 20:
					cr.call("animate", 1.0 / 60.0, 0.0, true, false)
				for i in 40:
					cr.call("animate", 1.0 / 60.0, float(kd["walk"]), false, false)
			var model := str(kd.get("model", ""))
			var body: Node3D = cr.get("_body")
			if body and body.has_meta("ec_model"):
				models.append([body.get_meta("ec_model"), body.get_parent()])   # (its rests: over the ground, in the space the body hangs in)
			elif model != "":
				var kit: GDScript = {"fox": CosmosFox, "mammoth": CosmosMammoth, "dragonfly": CosmosDragonfly, "aeromanta": CosmosAeromanta}.get(model)
				var mi: Node3D = cr.get({"fox": "_fox", "mammoth": "_fox", "dragonfly": "_fly", "aeromanta": "_ray"}[model])
				if kit and mi and load(CEC).call("on"):
					var r: Dictionary = kit.build_parts({})
					models.append([r.get("ecm", {}), mi])
			return [cr, models]
		"monsters":
			var mat := ShaderMaterial.new()
			mat.shader = load("res://shaders/world/monster.gdshader")
			mat.set_shader_parameter("glow_color", Color(0.4, 1.0, 0.5))
			mat.set_shader_parameter("scale", 400.0 / 300.0)
			var b: Variant = CosmosMonster.Body.new()
			b.rng.seed = 7
			var made: Dictionary = CosmosMonster.Body.make(nm, 300.0, Color(0.4, 1.0, 0.5), 7)
			var mi := MeshInstance3D.new()
			mi.mesh = made["mesh"]
			mi.material_override = mat
			if load(CEC).call("on"):   # (its cages: the same build again, kept - the game's make() keeps none)
				b.call("_" + nm, 300.0, Color(0.4, 1.0, 0.5))
				var arr := []
				arr.resize(Mesh.ARRAY_MAX)
				arr[Mesh.ARRAY_VERTEX] = b.verts
				arr[Mesh.ARRAY_NORMAL] = b.norms
				arr[Mesh.ARRAY_COLOR] = b.cols
				arr[Mesh.ARRAY_TEX_UV] = b.uvs
				arr[Mesh.ARRAY_CUSTOM0] = b.custom
				arr[Mesh.ARRAY_INDEX] = b.idx
				b.ec_cages(arr, nm)
				models.append([b.ec_model(nm), null])
			var h := Node3D.new()
			h.add_child(mi)
			return [h, models]
		"sea":
			var h := Node3D.new()
			var vc := StandardMaterial3D.new()
			vc.vertex_color_use_as_albedo = true
			vc.roughness = 0.55
			vc.cull_mode = BaseMaterial3D.CULL_DISABLED if nm == "arachne_web" else BaseMaterial3D.CULL_BACK
			var put := func(a: Array, xf := Transform3D()) -> void:
				var mi := MeshInstance3D.new()
				var m := ArrayMesh.new()
				var a2 := a.duplicate()
				for s in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
					a2[s] = null   # (their own shaders' data: not drawn here)
				m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2)
				mi.mesh = m
				mi.material_override = vc
				mi.transform = xf
				h.add_child(mi)
			if nm.begins_with("fish:"):
				var r: Dictionary = load("res://scripts/world/looks/fish_look.gd").call("build", 1, {"species": nm.trim_prefix("fish:")})
				put.call(r["arrays"])
				models.append([r.get("ecm", {}), null])
			match nm:
				"sky_whale":
					var r: Dictionary = SkyWhaleLook.build(3, {"species": 1})
					put.call(r["arrays"])
					models.append([r.get("ecm", {}), null])
				"arachne":
					var r: Dictionary = ArachneLook.spider(2, {"frame": 1 if posed else 0})
					put.call(r["arrays"])
					models.append([r.get("ecm", {}), null])
				"arachne_web":
					var r: Dictionary = ArachneLook.build(2, {})
					put.call(r["arrays"])
					models.append([r.get("ecm", {}), null])
				"kraken":
					var KL: GDScript = load("res://scripts/world/looks/kraken_look.gd")
					var d: Dictionary = KL.build(5)
					put.call(d["body"])
					var roots: Array = d["roots"]
					var ecm: Dictionary = d.get("ecm", {})
					for i in roots.size():
						var rr: Array = roots[i]
						var xf := Transform3D(KL.limb_basis(rr[1], rr[2]), rr[0])
						put.call(d["tentacle" if rr[3] else "arm"], xf)
					if not ecm.is_empty():   # (the limbs' layers drawn at every root)
						var placed: Array = []
						for L: Dictionary in ecm["layers"]:
							if str(L["part"]) == "":
								placed.append_array(L["objects"])
								continue
							for i in roots.size():
								var rr: Array = roots[i]
								if bool(rr[3]) != (str(L["part"]) == "tentacle"):
									continue
								placed.append([L["objects"], Transform3D(KL.limb_basis(rr[1], rr[2]), rr[0])])
						models.append([{"layers": [{"objects": _flat(placed)}]}, null])
				"glowworm":
					var GWS: GDScript = load("res://scripts/world/looks/glowworm_look.gd")
					var C: Dictionary = GWS.get_script_constant_map()
					var objs: Array = []
					var x := 0.0
					var gs: Dictionary = GWS.call("ec_shapes") if load(CEC).call("on") else {}
					for part in ["worm", "thread", "bead"]:
						var xf := Transform3D(Basis(), Vector3(x, 0, 0))
						x += 0.3
						if not gs.is_empty():
							put.call(gs[part]["arrays"], xf)
							for o: Dictionary in gs[part]["objects"]:
								var c := o.duplicate()
								c["xf"] = xf
								objs.append(c)
							continue
						var pm: PrimitiveMesh   # (the old: the game's primitives - glowworm_look.build's)
						match part:
							"worm":
								pm = CapsuleMesh.new()
								pm.radius = C["WORM_R"]
								pm.height = C["WORM_LEN"]
								pm.radial_segments = 6
								pm.rings = 2
							"thread":
								pm = CylinderMesh.new()
								pm.top_radius = C["THREAD_R"]
								pm.bottom_radius = C["THREAD_R"]
								pm.height = 1.0
								pm.radial_segments = 4
								pm.rings = 1
								pm.cap_top = false
								pm.cap_bottom = false
							"bead":
								pm = SphereMesh.new()
								pm.radius = C["BEAD_R"]
								pm.height = float(C["BEAD_R"]) * 2.0
								pm.radial_segments = 6
								pm.rings = 3
						var mi := MeshInstance3D.new()
						mi.mesh = pm
						mi.material_override = vc
						mi.transform = xf
						h.add_child(mi)
					models.append([{"layers": [{"objects": objs}]}, null])
			return [h, models]
	return []


## [[objects, xf]...] / objects -> objects each with its xf.
func _flat(placed: Array) -> Array:
	var out: Array = []
	for e: Variant in placed:
		if e is Dictionary:
			out.append(e)
			continue
		for o: Dictionary in e[0]:
			var c := o.duplicate()
			c["xf"] = (e[1] as Transform3D) * (o.get("xf", Transform3D()) as Transform3D)
			out.append(c)
	return out


## The cages' quads as lines (each object by its xf, in the node it hangs in - or `h`).
func _wire(models: Array, h: Node3D) -> Node3D:
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var any := false
	for e: Array in models:
		var ecm: Dictionary = e[0]
		var at: Node3D = e[1] if e[1] != null else h
		var base: Transform3D = at.global_transform if at.is_inside_tree() else Transform3D()
		for L: Dictionary in ecm.get("layers", []):
			var lx: Transform3D = L.get("xf", Transform3D())
			for o: Dictionary in L.get("objects", []):
				var xf: Transform3D = base * lx * (o.get("xf", Transform3D()) as Transform3D)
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


func _side_by_side(imgs: Array) -> Image:
	var w := 0
	var h := 0
	for im: Image in imgs:
		w += im.get_width()
		h = maxi(h, im.get_height())
	var out := Image.create(w + 4 * (imgs.size() - 1), h, false, Image.FORMAT_RGB8)
	out.fill(Color(0.15, 0.15, 0.15))
	var x := 0
	for c: Image in imgs:
		out.blit_rect(c, Rect2i(Vector2i.ZERO, c.get_size()), Vector2i(x, 0))
		x += c.get_width() + 4
	return out


## Contact sheets: 8 rows a page.
func _contact(tiles: Array, g: String) -> void:
	if tiles.is_empty():
		return
	var tw: int = (tiles[0] as Image).get_width()
	var th: int = (tiles[0] as Image).get_height()
	var page := 0
	for i in range(0, tiles.size(), 8):
		var n := mini(8, tiles.size() - i)
		var sheet := Image.create(tw, th * n, false, Image.FORMAT_RGB8)
		for j in n:
			sheet.blit_rect(tiles[i + j], Rect2i(0, 0, tw, th), Vector2i(0, th * j))
		sheet.save_png(_out.path_join("sheet_%s_%d.png" % [g, page]))
		page += 1
