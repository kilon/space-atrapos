extends TestCase
## The characters' shading (CosmosModels -> pbr_vc): clean, as new. A merged character holds exactly its parts'
## own colours - nothing baked darker into its vertices, no vertices added for wear, no bake run on a worker;
## the shader has no wear to turn on and writes the colour as it is; every material of every character has a
## look of its own (Stage3D.surface_look) - lacquer and glass smooth, metal metal, cloth and rubber matte - and
## the levels of detail swapped in leave the vertices as they were.


func _models() -> Array:
	var out: Array = []
	for d in DirAccess.get_directories_at("res://art"):
		if d.ends_with("_3d") and FileAccess.file_exists("res://art/%s/model.json" % d):
			out.append(d.trim_suffix("_3d"))
	return out


func test_a_merged_character_is_its_own_colours() -> void:
	for id: String in ["player", "minoan", "pirate"]:
		if not Stage3D.has_model(id):
			continue
		var root: Node = (load(Stage3D.model_dir(id) + id + ".glb") as PackedScene).instantiate()
		var body: MeshInstance3D = root.find_child("Body", true, false)
		var src: Mesh = body.mesh
		var table: Dictionary = Stage3D.info(id).get("materials", {})
		var want: Array = []  # every colour a visible part has (linear)
		var n_src := 0
		for i in src.get_surface_count():
			var nm := src.surface_get_material(i).resource_name if src.surface_get_material(i) else ""
			var row: Dictionary = table.get(nm, {})
			if Stage3D.surface_look(nm, str(row.get("kind", "toon")))["hidden"]:
				continue
			var c: Array = row.get("color", [0.8, 0.8, 0.8])
			want.append(Color(c[0], c[1], c[2]).srgb_to_linear())
			n_src += (src.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		CosmosModels.forget(id)
		var m: ArrayMesh = CosmosModels.merged(id, src)
		check_eq(m.get_surface_count(), 1, "%s: one surface" % id)
		var a := m.surface_get_arrays(0)
		var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		check_eq(verts.size(), n_src, "%s: its parts' vertices, none added" % id)
		var cols: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var kinds := {}       # (the colours it has: a few)
		for c in cols:
			kinds[c] = true
		var own := true
		for c: Color in kinds:
			var found := false
			for w: Color in want:   # (stored in 8 bits a channel)
				found = found or (absf(c.r - w.r) < 0.006 and absf(c.g - w.g) < 0.006 and absf(c.b - w.b) < 0.006)
			own = own and found and is_equal_approx(c.a, 1.0)
		check(own, "%s: every vertex one of its materials' colours, as it is - nothing darker, no shade in the alpha" % id)
		var fmt := m.surface_get_format(0)
		check((fmt & Mesh.ARRAY_FORMAT_CUSTOM2) == 0 and (fmt & Mesh.ARRAY_FORMAT_CUSTOM3) == 0, "%s: no channel for wear" % id)
		var look: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
		var whole := look.size() == verts.size() * 4
		for i in verts.size() if whole else 0:
			whole = whole and is_equal_approx(look[i * 4 + 3], roundf(look[i * 4 + 3])) and look[i * 4 + 3] >= 0.0 and look[i * 4 + 3] <= 3.0
		check(whole, "%s: CUSTOM0.w its recolour slot alone (0..3)" % id)
		var rest: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM1]
		check(rest.size() == verts.size() * 3 and is_equal_approx(rest[0], verts[0].x) and is_equal_approx(rest[2], verts[0].z), "%s: each vertex at rest in CUSTOM1" % id)
		CosmosModels.forget(id)
		root.free()


func test_the_shader_has_no_wear() -> void:
	var sh: Shader = load("res://shaders/pbr_vc.gdshader")
	var names: Array = []
	for u: Dictionary in sh.get_shader_uniform_list():
		names.append(str(u["name"]))
	names.sort()
	check_eq(names, ["gloss", "has_noise", "noise_tex", "recolor_accent", "recolor_glow", "recolor_main", "relief"], "its parameters: recolouring, the fine relief, the lacquer's gloss - nothing to wear it")
	var code := sh.code
	var body := code.substr(code.find("void fragment()"))
	check(body.contains("ALBEDO = base;"), "the colour written as it is")
	var lines := 0
	for line in body.split("\n"):
		var l := line.strip_edges()
		if l.begins_with("base ") or l.begins_with("base="):
			lines += 1
	check_eq(lines, 1, "the colour changed once only: by the recolouring")
	check(not body.contains("AO =") and not body.contains("COLOR.a"), "no baked shade read or written")
	check(not ClassDB.class_exists("ModelShade") and not ResourceLoader.exists("res://scripts/world/models/model_shade.gd"), "no bake left to run")


func test_every_material_has_a_look() -> void:
	var plain := Stage3D.surface_look("XXX_Unknown", "toon")
	var seen := 0
	for id: String in _models():
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://art/%s_3d/model.json" % id))
		if not j is Dictionary:
			continue
		for nm: String in (j as Dictionary).get("materials", {}):
			var kind := str(j["materials"][nm].get("kind", "toon"))
			var look := Stage3D.surface_look(nm, kind)
			seen += 1
			if kind == "ink":
				check(look["hidden"], "%s %s: the old outline left out" % [id, nm])
				continue
			if kind == "glow":
				check(float(look["emit"]) > 0.0, "%s %s: glows" % [id, nm])
				continue
			var known := false
			for rule: Array in Stage3D.LOOKS:
				for k: String in rule[0]:
					known = known or nm.to_lower().contains(k)
			check(known, "%s %s: a look of its own (not the plain one - add its word to Stage3D.LOOKS)" % [id, nm])
			check(float(look["rough"]) >= 0.05 and float(look["rough"]) <= 0.9 and float(look["emit"]) == 0.0, "%s %s: a surface that takes the light" % [id, nm])
	check(seen > 50, "the characters' materials looked at: %d" % seen)
	check_eq(float(plain["metal"]), 0.0, "an unknown name: plain enamel")
	# the kinds told apart as pbr_vc tells them
	var gold := Stage3D.surface_look("ATH_ClawGold", "toon")
	check(float(gold["metal"]) > 0.9 and float(gold["rough"]) < 0.3, "a gold claw is polished gold, not horn")
	var visor := Stage3D.surface_look("AUT_VisorGunmetal", "toon")
	check(float(visor["metal"]) < 0.1 and float(visor["rough"]) < 0.2, "the visor: dark glass")
	var plate := Stage3D.surface_look("AUT_Armor", "toon")
	check(float(plate["metal"]) < 0.1 and float(plate["rough"]) < 0.56, "the plates: lacquer (smooth, a clear coat)")
	var rubber := Stage3D.surface_look("AUT_Joint", "toon")
	check(float(rubber["metal"]) < 0.1 and float(rubber["rough"]) > 0.6, "the joints: rubber (matte)")
	var alloy := Stage3D.surface_look("AUT_Grey", "toon")
	check(float(alloy["metal"]) > 0.8 and float(alloy["rough"]) > 0.3, "the frame: brushed alloy")


func test_the_lod_swap_leaves_the_vertices() -> void:
	var b := BoxMesh.new()
	b.size = Vector3.ONE * 0.2
	b.subdivide_width = 6
	b.subdivide_height = 6
	b.subdivide_depth = 6
	var src := b.get_mesh_arrays()
	var n: int = (src[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = src[Mesh.ARRAY_VERTEX]
	arr[Mesh.ARRAY_NORMAL] = src[Mesh.ARRAY_NORMAL]
	arr[Mesh.ARRAY_INDEX] = src[Mesh.ARRAY_INDEX]
	var cols := PackedColorArray()
	var custom := PackedFloat32Array()
	var rest := PackedFloat32Array()
	for i in n:
		cols.append(Color(0.5, 0.4, 0.3, 1.0))
		custom.append_array([0.0, 0.34, 0.0, 2.0])
		var v: Vector3 = src[Mesh.ARRAY_VERTEX][i]
		rest.append_array([v.x, v.y, v.z])
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_CUSTOM0] = custom
	arr[Mesh.ARRAY_CUSTOM1] = rest
	var fmt := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fmt)
	m.surface_set_name(0, "pbr")
	var before := LodKit.made
	LodKit.later(m, [arr], fmt)
	var t0 := Time.get_ticks_msec()
	while LodKit.pending() > 0 and Time.get_ticks_msec() - t0 < patience(20000):
		OS.delay_msec(5)
		LodKit.pump()
	check_eq(LodKit.pending(), 0, "its chain made")
	check(LodKit.made > before, "and swapped in")
	check_eq(m.get_surface_count(), 1, "one surface still")
	check_eq(m.surface_get_name(0), "pbr", "its name kept")
	var got := m.surface_get_arrays(0)
	check_eq((got[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), n, "the same vertices: nothing added for shading")
	var c0: Color = (got[Mesh.ARRAY_COLOR] as PackedColorArray)[0]
	check(absf(c0.r - 0.5) < 0.006 and absf(c0.g - 0.4) < 0.006 and absf(c0.b - 0.3) < 0.006 and c0.a == 1.0, "their colours as they were")
	check((m.surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM2) == 0, "no channel for wear")
