extends TestCase
## A town's build kept on disk and read back (town_cache.gd - a save continued, a world visited again): the same town -
## its meshes' vertices, its solids (the prisms as prisms), its places' frames - as the build it was kept from.

const TC := "res://scripts/world/life/town_cache.gd"


func test_town_read_back_the_same() -> void:
	var CT: GDScript = load("res://scripts/world/life/cosmos_town.gd")
	var cache: GDScript = load(TC)
	var r: Dictionary = CT._make("village", 99, "minoa", [false], false, false, true)
	var path: String = cache.path_of("village", 99, "minoa", false, false, true)
	cache.write(path, r)
	check(FileAccess.file_exists(path), "kept on disk (%s)" % path)
	var back: Dictionary = cache.read(path)
	check(not back.is_empty(), "read back")
	check(back.keys().size() == r.keys().size(), "every part of it (%d of %d)" % [back.size(), r.size()])
	check((back["meshes"] as Array).size() == (r["meshes"] as Array).size(), "every mesh")
	var same := true
	for i in (r["meshes"] as Array).size():
		if (r["meshes"][i] as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] != (back["meshes"][i] as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			same = false
	check(same, "the meshes' vertices the same")
	# (a mesh with its levels of detail's morphs, or a plant's sway, in the extra channels: whole when read back)
	for i in (back["meshes"] as Array).size():
		check((back["meshes"][i] as ArrayMesh).get_surface_count() == 1, "mesh %d has its surface" % i)
	var x: Array = (r["meshes"][0] as ArrayMesh).surface_get_arrays(0)
	var sway := PackedFloat32Array()
	sway.resize((x[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 4)
	sway.fill(0.5)
	x[Mesh.ARRAY_CUSTOM0] = sway
	var xm := ArrayMesh.new()
	xm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, x, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var xp: String = cache.path_of("village", 98, "minoa", false, false, true)
	cache.write(xp, {"meshes": [xm]})
	var xb: ArrayMesh = cache.read(xp)["meshes"][0]
	check(xb.get_surface_count() == 1 and xb.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0] == sway, "its extra channel too")
	var prisms := 0
	for i in (r["solids"] as Array).size():
		var a = r["solids"][i]
		var b = back["solids"][i]
		if a is Object:
			prisms += 1
			check(b is Object and b.poly == a.poly and is_equal_approx(b.y1, a.y1) and b.nrm == a.nrm, "a prism read back as one (%d)" % i)
		else:
			check(a == b, "a box the same (%d)" % i)
	check(prisms > 0, "its prisms among the solids (%d)" % prisms)
	check(str(back["plan"].size()) == str(r["plan"].size()) and back["spots"] == r["spots"] and back["lamps"] == r["lamps"], "its plan, spots and lamps")
	var f = back["places"]["squares"][0]["courts"][0]["F"] if not (back["places"]["squares"] as Array).is_empty() and not (back["places"]["squares"][0]["courts"] as Array).is_empty() else null
	if f != null:
		check(f.has_method("p2") and f.L > 0.0, "a place's frame read back as one")


func test_any_data_read_back() -> void:
	var cache: GDScript = load(TC)
	var path: String = cache.path_for("test", [1, "a", Vector3.ONE])
	check(path == cache.path_for("test", [1, "a", Vector3.ONE]) and path != cache.path_for("test", [2, "a", Vector3.ONE]), "named by what it's made from")
	cache.write_var(path, {"r": [PackedVector3Array([Vector3.UP])], "n": 3})
	var v = cache.read_var(path)
	check(v is Dictionary and v["n"] == 3 and v["r"][0][0] == Vector3.UP, "read back (%s)" % str(v))
	var bad: String = cache.path_for("test", [9])
	var n := Node.new()
	cache.write_var(bad, {"node": n})
	n.free()
	check(not FileAccess.file_exists(bad), "nothing kept that holds an object it can't keep")
