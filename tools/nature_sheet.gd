extends SceneTree
## Before / after sheets of nature as ECurve quad cages (track D5: nature_ec.gd, flora_ec.gd - a development tool): every
## rock (asteroids - the ring ice's are the same -, a carved rock), the deposits, a vein's hologram and every plant
## species, built the old way and with the switch on (the same seeds), drawn in their vertex colours (the geometry - not
## the game's shaders), three panels a picture: old | EC | EC + its cage's quads. One PNG a thing into --out. In a window:
##   godot --path . --position 0,30 --resolution 1600x900 -s tools/nature_sheet.gd -- --bot --mute --out=DIR [names...]
## (names: rocks, carved, deposits, veins, or plant designs - CosmosFlora.KIND_OF; none: all.)

## (Or in the one bot window - LiveLink: `func run(): await load("res://tools/nature_sheet.gd").sheets(tree, "<dir>", [])`.)


func _initialize() -> void:
	var out := "user://nature_sheet"
	var want: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif not a.begins_with("--"):
			want.append(a)
	for i in 3:
		await process_frame
	await sheets(self, out, want)
	quit()


static func sheets(tree: SceneTree, _out: String, _want: Array) -> void:
	var root := tree.root
	DirAccess.make_dir_recursive_absolute(_out)
	var vp := SubViewport.new()
	vp.size = Vector2i(800, 800)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.62, 0.7)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.52, 0.56)
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, -2.3, 0)
	sun.light_energy = 1.6
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.near = 0.01
	vp.add_child(cam)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.85
	var wmat := StandardMaterial3D.new()
	wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wmat.albedo_color = Color(0.0, 0.05, 0.25)
	wmat.no_depth_test = false
	var things: Array = ["rocks", "carved", "deposits", "veins"]
	things.append_array((load("res://scripts/world/life/cosmos_flora.gd") as GDScript).get_script_constant_map()["KIND_OF"].keys())
	for t: String in things:
		if not _want.is_empty() and not t in _want:
			continue
		var made := _build(t)   # [[old mesh, ec mesh, ecm]...]
		for i in made.size():
			var imgs: Array = []
			for panel in 3:
				var holder := Node3D.new()
				vp.add_child(holder)
				var mi := MeshInstance3D.new()
				mi.mesh = made[i][0] if panel == 0 else made[i][1]
				mi.material_override = mat
				holder.add_child(mi)
				if panel == 2:
					var w := MeshInstance3D.new()
					w.mesh = _wire(made[i][2])
					w.material_override = wmat
					holder.add_child(w)
				var ab := (made[i][0] as Mesh).get_aabb()
				var c := ab.get_center()
				var r := maxf(ab.size.length() * 0.5, 0.05)
				cam.look_at_from_position(c + Vector3(0.9, 0.55, 1.2).normalized() * r / tan(deg_to_rad(15.0)) * 1.05, c)
				for f in 4:
					await tree.process_frame
				await RenderingServer.frame_post_draw
				imgs.append(vp.get_texture().get_image())
				holder.queue_free()
			_side_by_side(imgs).save_png(_out.path_join("%s%s.png" % [t, "" if made.size() == 1 else "_%d" % (i + 1)]))
			print("sheet: ", t, " ", i + 1)
	Engine.set_meta("nature_ec", false)
	vp.queue_free()


static func _both(f: Callable) -> Array:
	Engine.set_meta("nature_ec", false)
	var old: Variant = f.call()
	Engine.set_meta("nature_ec", true)
	Engine.set_meta("nature_ec_cages", true)
	var ec: Variant = f.call()
	Engine.set_meta("nature_ec_cages", false)
	Engine.set_meta("nature_ec", false)
	return [old, ec]


static func _am(arr: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


static func _build(t: String) -> Array:
	var out: Array = []
	match t:
		"rocks":
			var R: GDScript = load("res://scripts/world/space/cosmos_rocks.gd")
			for seed in [1, 77, 9411]:
				var b := _both(func() -> Array: return R.call("_rock_mesh", seed))
				out.append([b[0][0], b[1][0], (b[1][0] as ArrayMesh).get_meta("ec_model")])
		"carved":
			var R: GDScript = load("res://scripts/world/space/cosmos_rocks.gd")
			var b := _both(func() -> Variant: return R.call("_fine_arrays", 5, Vector3(1, 0.8, 0.9), [[Vector3(1, 0, 0), 0.4, 0.2], [Vector3(0, 1, 0.3).normalized(), 0.3, 0.15]]))
			var old: ArrayMesh = _am(b[0]) if b[0] is Array else (b[0] as SurfaceTool).commit()
			var ec: ArrayMesh = ArrayMesh.new()
			ec.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b[1]["arrays"], [], {}, int(b[1]["format"]))
			out.append([old, ec, {}])
		"deposits":
			var D: GDScript = load("res://scripts/world/looks/deposits_look.gd")
			var b := _both(func() -> Dictionary: return D.call("build", 0, {}, false))
			for k in ["crystal", "ore"]:
				var old: Variant = b[0][k]
				out.append([old if old is ArrayMesh else (old as SurfaceTool).commit(), b[1][k], b[1][k + "_model"]])
		"veins":
			var V: GDScript = load("res://scripts/world/looks/veins_look.gd")
			var sh := PlanetShape.new()
			sh.radius = 3000.0
			var rng := RandomNumberGenerator.new()
			rng.seed = 41
			var body: Array = V.call("body", rng, Vector3(0, sh.radius - 6.0, 0), sh, sh.radius)
			var list := [{"chains": body[0], "col": Color(1, 0.6, 0.2, 0.8)}]
			var b := _both(func() -> ArrayMesh: return V.call("holo_mesh", list))
			out.append([_skin(b[0]), _skin(b[1]), (b[1] as ArrayMesh).get_meta("ec_model")])
		_:
			var F: GDScript = load("res://scripts/world/life/cosmos_flora.gd")
			var greek: Array = F.get_script_constant_map()["GREEK_TREES"] + F.get_script_constant_map()["GREEK_BUSHES"] \
				+ F.get_script_constant_map()["GREEK_FLOWERS"] + ["olive", "cypress", "maquis", "phrygana", "turf", "golden", "reeds"]
			var type := "ocean" if t in greek else "rocky"
			var b := _both(func() -> Dictionary:
				var rng := RandomNumberGenerator.new()
				rng.seed = 7
				return F.call("_species", t, rng, {}, type))
			out.append([_am(b[0]["arrays"]), _am(b[1]["arrays"]), b[1].get("cage1", {})])
	return out


## A mesh's first surface alone (a hologram's skin, not its lines).
static func _skin(m: ArrayMesh) -> ArrayMesh:
	var s := ArrayMesh.new()
	s.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(0), [], {}, int(load("res://scripts/world/ecurve/ec_mesher.gd").FORMAT) if m.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0] != null else 0)
	return s


## An ECM's quads as lines.
static func _wire(ecm: Dictionary) -> ArrayMesh:
	var vs := PackedVector3Array()
	for L: Dictionary in ecm.get("layers", []):
		for o: Dictionary in L.get("objects", []):
			# (each edge along its curve - arcs on the surface, not their chords - a hair outside it: seen over it)
			var ME: GDScript = load("res://scripts/world/ecurve/ec_mesher.gd")
			var EO: GDScript = load("res://scripts/world/ecurve/ec_object.gd")
			var p: PackedVector3Array = o["p"]
			var cen := Vector3.ZERO
			for q in p:
				cen += q / p.size()
			for k: Vector2i in EO.call("edges", o):
				var sp: PackedVector3Array = ME.call("edge_samples", o, k.x, k.y, 6 if int(o.get("level", 0)) > 0 else 1)[0]
				for j in sp.size() - 1:
					vs.append(cen + (sp[j] - cen) * 1.004)
					vs.append(cen + (sp[j + 1] - cen) * 1.004)
	if vs.is_empty():
		vs.append_array([Vector3.ZERO, Vector3.ZERO])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vs
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, a)
	return m


static func _side_by_side(imgs: Array) -> Image:
	var w := 0
	var h := 0
	for im: Image in imgs:
		im.convert(Image.FORMAT_RGB8)
		w += im.get_width()
		h = maxi(h, im.get_height())
	var out := Image.create(w + 4 * (imgs.size() - 1), h, false, Image.FORMAT_RGB8)
	out.fill(Color(0.2, 0.2, 0.2))
	var x := 0
	for im: Image in imgs:
		out.blit_rect(im, Rect2i(Vector2i.ZERO, im.get_size()), Vector2i(x, 0))
		x += im.get_width() + 4
	return out
