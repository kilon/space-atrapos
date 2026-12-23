extends TestCase
## The four animals with models of their own - the red fox, the mushroom mammoth, the dragonfly, the aeromanta -
## and their physically based looks: each a shared mesh in few surfaces within its triangle budget, built quickly
## (on a worker), in its own shader with its colours and the shared noise set; the fox's coat rides with its bones
## (each vertex's rest place and how far it faces up) and its parts melt into one another (no crease in the fur),
## its two eyes the same either side; the mammoth clean (no mud, no dust); wet eyes, thin ears and wings lit through.
## (Their anatomy and motion: test_fox, test_mammoth, test_dragonfly, test_aeromanta.)

## [the model's class, surfaces, the most triangles, its shaders' paths]
var MODELS := {
	"fox": [CosmosFox, 1, 8500, ["res://shaders/world/fox.gdshader"]],
	"mammoth": [CosmosMammoth, 1, 14000, ["res://shaders/world/mammoth.gdshader"]],
	"dragonfly": [CosmosDragonfly, 2, 13500, ["res://shaders/world/dragonfly.gdshader", "res://shaders/world/dragonfly_wing.gdshader"]],
	"aeromanta": [CosmosAeromanta, 1, 8600, ["res://shaders/world/aeromanta.gdshader"]],
}


func _tris(m: ArrayMesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		n += (m.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return n


func _materials(id: String) -> Array:
	var c1 := Color(0.3, 0.5, 0.7)
	var c2 := Color(0.9, 0.85, 0.8)
	if id == "dragonfly":
		return CosmosDragonfly.materials(c1, c2)
	return [(MODELS[id][0] as GDScript).call("material", c1, c2)]


func test_each_model_one_shared_mesh_within_its_budget() -> void:
	for id: String in MODELS:
		var e: Array = MODELS[id]
		var model: GDScript = e[0]
		model.call("start")
		var m: ArrayMesh = model.call("mesh")
		check_eq(m.get_surface_count(), int(e[1]), "%s: its surfaces (a draw each)" % id)
		var n := _tris(m)
		check(n > 1500 and n <= int(e[2]), "%s: %d triangles, within its budget of %d" % [id, n, int(e[2])])
		check(m == model.call("mesh"), "%s: the same mesh for every one" % id)
		var made: Dictionary = model.get("made")
		check_lt(float(made.get("build_ms", 0.0)), 1500.0, "%s: built quickly (%.1f ms, on a worker)" % [id, float(made.get("build_ms", 0.0))])
		var arr := m.surface_get_arrays(0)
		var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var bad := 0
		for v in nrm:
			if absf(v.length() - 1.0) > 0.02:
				bad += 1
		check_eq(bad, 0, "%s: every normal a unit long" % id)


func test_each_material_its_own_shader_with_its_colours() -> void:
	for id: String in MODELS:
		var mats := _materials(id)
		var paths: Array = MODELS[id][3]
		check_eq(mats.size(), paths.size(), "%s: a material a surface" % id)
		for i in mats.size():
			var mat: ShaderMaterial = mats[i]
			check_eq(mat.shader.resource_path, str(paths[i]), "%s: its own shader" % id)
			var code := mat.shader.code
			check(code.contains("flash"), "%s: flashes when hit" % id)
			check(not code.contains("unshaded"), "%s: lit as the world is" % id)
			if i == 0:
				check(mat.get_shader_parameter("c1") == Color(0.3, 0.5, 0.7) and mat.get_shader_parameter("c2") == Color(0.9, 0.85, 0.8), "%s: its species' two colours" % id)
				check(code.contains("CLEARCOAT"), "%s: wet eyes (and what else is polished) under a clear coat" % id)
				check(code.contains("ROUGHNESS") and code.contains("SPECULAR"), "%s: physically based" % id)


func test_light_comes_through_what_is_thin() -> void:
	for path in ["res://shaders/world/fox.gdshader", "res://shaders/world/mammoth.gdshader", "res://shaders/world/dragonfly_wing.gdshader", "res://shaders/world/aeromanta.gdshader"]:
		check((load(path) as Shader).code.contains("BACKLIGHT"), "%s: the sun through its ears / wings" % path.get_file())


func test_mammoth_clean_by_default() -> void:
	var mat := CosmosMammoth.material(Color(0.45, 0.4, 0.38), Color(0.75, 0.2, 0.15))
	var found := {}
	for u: Dictionary in mat.shader.get_shader_uniform_list():
		found[str(u["name"])] = true
	check(found.has("mud") and found.has("dust"), "mud and dust: its own switches")
	check(mat.shader.code.contains("uniform float mud = 0.0;"), "no mud on it as the game makes it")
	check(mat.shader.code.contains("uniform float dust = 0.0;"), "no dust on it")
	check(mat.get_shader_parameter("mud") == null and mat.get_shader_parameter("dust") == null, "the game sets neither")


func test_fox_coat_rides_its_bones_and_melts() -> void:
	var m := CosmosFox.mesh()
	check((m.surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM0) != 0, "each vertex's rest place kept (CUSTOM0)")
	var arr := m.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var c0: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
	check_eq(c0.size(), v.size() * 4, "four numbers a vertex: its place, how far it faces up")
	var off := 0.0
	var up_lo := 9.0
	var up_hi := -9.0
	for i in v.size():
		off = maxf(off, v[i].distance_to(Vector3(c0[i * 4], c0[i * 4 + 1], c0[i * 4 + 2])))
		up_lo = minf(up_lo, c0[i * 4 + 3])
		up_hi = maxf(up_hi, c0[i * 4 + 3])
	check_lt(off, 0.05, "the rest place: where the vertex is made (the cage's smooth surface lies within the fit of the dense one)")
	check(up_lo < -0.9 and up_hi > 0.9, "the belly faces down, the back up (%.2f .. %.2f)" % [up_lo, up_hi])
	# Its parts lit as one: the builder turned the normals of what grows out of the body towards the body's.
	var b := CosmosFox.Builder.new()
	b.run()
	check(b.body.melt.size() / 5 > 300, "normals melted where the legs, the neck, the muzzle, the ears and the brush begin (%d)" % (b.body.melt.size() / 5))
	# Both eyes the same either side of the head (an eye's colour: b; its depth: a).
	var col: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var box_l := AABB()
	var box_r := AABB()
	var nl := 0
	var nr := 0
	for i in v.size():
		if col[i].b > 0.5:
			if v[i].x < 0.0:
				box_l = AABB(v[i], Vector3.ZERO) if nl == 0 else box_l.expand(v[i])
				nl += 1
			else:
				box_r = AABB(v[i], Vector3.ZERO) if nr == 0 else box_r.expand(v[i])
				nr += 1
	check(nl > 20 and nl == nr, "two eyes (%d and %d vertices)" % [nl, nr])
	check(box_l.size.distance_to(box_r.size) < 1e-3, "the same size either side (%s, %s)" % [str(box_l.size), str(box_r.size)])
	check(absf(box_l.position.z - box_r.position.z) < 1e-3, "as far forward either side")


func test_fox_parts_for_the_editor_keep_the_channel() -> void:
	var parts := CosmosFox.build_parts({})
	check_eq(int(parts.get("format", 0)), CosmosFox.FORMAT, "the parts' format: the rest places with them")
	var total := 0
	for e: Array in parts["surfaces"]:
		var a: Array = e[1]
		check((a[Mesh.ARRAY_CUSTOM0] as PackedFloat32Array).size() == (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 4, "%s: its vertices' rest places" % str(e[0]))
		total += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	# (the whole fox has more: its limbs grown out of its body add points at the joins - Builder.run - its parts stay as cut)
	var whole := _tris(CosmosFox.mesh())
	check(total > 4000 and total <= whole and whole < total * 2, "every triangle in one part (%d, the whole %d)" % [total, whole])
