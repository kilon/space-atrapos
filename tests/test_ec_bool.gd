extends TestCase
## An ECurve layer's booleans (scripts/world/ecurve/ec_bool.gd over MeshBool.run_many): union and difference volumes,
## material numbers carried through, open operands refused, neutrals untouched - boxes made by hand.

const Mesher := preload("res://scripts/world/ecurve/ec_mesher.gd")
const EB := preload("res://scripts/world/ecurve/ec_bool.gd")
const T := preload("res://tests/test_ec_mesher.gd")


func _mesh(o: Dictionary) -> Dictionary:
	return Mesher.mesh_object(o, {"xf": o.get("xf", Transform3D())})


func _numbers(surfaces: Array) -> Dictionary:
	var out := {}
	for s: Dictionary in surfaces:
		var c0: PackedFloat32Array = s["arrays"][Mesh.ARRAY_CUSTOM0]
		for k in range(0, c0.size(), 4):
			out[int(c0[k])] = true
	return out


func test_union_volume() -> void:
	var a := T.box(Vector3(2, 2, 2), 1, true, Vector3.ZERO, "test.a")
	var b := T.box(Vector3(2, 2, 2), 1, true, Vector3(1, 0, 0), "test.b")
	var r := EB.layer([_mesh(a), _mesh(b)], [EB.POSITIVE, EB.POSITIVE])
	check_eq(r["error"], "", "no error")
	check(absf(T.volume(r["surfaces"]) - 12.0) < 1e-3, "two 2 m boxes overlapping by 1 m: 12 m3 (%.4f)" % T.volume(r["surfaces"]))
	var nums := _numbers(r["surfaces"])
	check(nums.has(Mesher.number_of("test.a")) and nums.has(Mesher.number_of("test.b")), "both materials kept (%s)" % [nums.keys()])
	# normals: the result's top faces still face up, carried from the boxes
	var worst := 0.0
	for s: Dictionary in r["surfaces"]:
		var vp: PackedVector3Array = s["arrays"][Mesh.ARRAY_VERTEX]
		var vn: PackedVector3Array = s["arrays"][Mesh.ARRAY_NORMAL]
		for i in vp.size():
			if absf(vp[i].y - 1.0) < 1e-4 and absf(vp[i].x) < 0.9 and absf(vp[i].z) < 0.9:
				worst = maxf(worst, 1.0 - vn[i].dot(Vector3.UP))
	check_lt(worst, 1e-3, "normals carried over")


func test_difference_volume() -> void:
	var a := T.box(Vector3(2, 2, 2), 1, true, Vector3.ZERO, "test.a")
	var b := T.box(Vector3(2, 2, 2), 1, true, Vector3(1, 0, 0), "test.b")
	var r := EB.layer([_mesh(a), _mesh(b)], [EB.POSITIVE, EB.NEGATIVE])
	check_eq(r["error"], "", "no error")
	check(absf(T.volume(r["surfaces"]) - 4.0) < 1e-3, "2 m box minus the half another takes: 4 m3 (%.4f)" % T.volume(r["surfaces"]))
	var nums := _numbers(r["surfaces"])
	check(nums.has(Mesher.number_of("test.b")), "the cut's wall carries the negative's material")
	# the wall at x = 0 faces +x (the negative's -x face turned round)
	var wall := 0
	var bad := 0
	for s: Dictionary in r["surfaces"]:
		var vp: PackedVector3Array = s["arrays"][Mesh.ARRAY_VERTEX]
		var vn: PackedVector3Array = s["arrays"][Mesh.ARRAY_NORMAL]
		var c0: PackedFloat32Array = s["arrays"][Mesh.ARRAY_CUSTOM0]
		for i in vp.size():
			if int(c0[i * 4]) == Mesher.number_of("test.b"):
				wall += 1
				if vn[i].dot(Vector3.RIGHT) < 0.999:
					bad += 1
	check(wall > 0 and bad == 0, "the wall's normals face out of the cut (%d of %d wrong)" % [bad, wall])
	# a box cut through the middle by a thin one: two pieces' volume
	var c := T.box(Vector3(0.5, 4, 4), 0, true, Vector3.ZERO, "test.b")
	r = EB.layer([_mesh(a), _mesh(c)], [EB.POSITIVE, EB.NEGATIVE])
	check(absf(T.volume(r["surfaces"]) - 6.0) < 1e-3, "a 0.5 m slot through: 6 m3 (%.4f)" % T.volume(r["surfaces"]))


func test_open_operands_refused() -> void:
	var a := T.box(Vector3(2, 2, 2), 1, true, Vector3.ZERO, "test.a")
	var open := T.box(Vector3(2, 2, 2), 1, true, Vector3(1, 0, 0), "test.b")
	open["f"] = (open["f"] as PackedInt32Array).slice(0, 20)   # (its +x face gone: an open box)
	open["fm"] = PackedInt32Array([0, 0, 0, 0, 0])
	var r := EB.layer([_mesh(a), _mesh(open)], [EB.POSITIVE, EB.NEGATIVE])
	check_eq(r["refused"], [1], "the open negative refused")
	check(absf(T.volume(r["surfaces"]) - 8.0) < 1e-3, "nothing cut: the box whole (%.4f)" % T.volume(r["surfaces"]))
	# a negative with no positive: ignored
	r = EB.layer([_mesh(a), _mesh(T.box(Vector3(1, 1, 1), 0, true, Vector3(5, 0, 0)))], [EB.NEUTRAL, EB.NEGATIVE])
	check_eq(r["ignored"], [1], "a negative with nothing to cut is ignored")
	check(absf(T.volume(r["surfaces"]) - 8.0) < 1e-3, "the neutral drawn, the negative not")
	# a skinned layer can't hold booleans
	var s := T.box(Vector3(2, 2, 2), 1, true, Vector3.ZERO)
	s["bone"] = "spine"
	r = EB.layer([_mesh(s), _mesh(T.box(Vector3(1, 1, 1), 0, true, Vector3(1, 0, 0)))], [EB.POSITIVE, EB.NEGATIVE])
	check(str(r["error"]).contains("skinned"), "skinned: refused (%s)" % r["error"])


func test_neutrals_untouched() -> void:
	var a := T.box(Vector3(2, 2, 2), 2, true, Vector3.ZERO, "test.a")
	var b := T.box(Vector3(2, 2, 2), 1, true, Vector3(1, 0, 0), "test.b")
	var n := T.box(Vector3(1, 1, 1), 2, true, Vector3(0.5, 0, 0), "test.c")   # (inside both: still drawn as it is)
	var mn := _mesh(n)
	var r := EB.layer([_mesh(a), _mesh(b), mn], [EB.POSITIVE, EB.NEGATIVE, EB.NEUTRAL])
	var found := false
	for s: Dictionary in r["surfaces"]:
		var vp: PackedVector3Array = s["arrays"][Mesh.ARRAY_VERTEX]
		var mv: PackedVector3Array = mn["surfaces"][0]["arrays"][Mesh.ARRAY_VERTEX]
		if vp == mv:
			found = true
			check_eq(s["arrays"][Mesh.ARRAY_NORMAL], mn["surfaces"][0]["arrays"][Mesh.ARRAY_NORMAL], "its normals as they were")
			check(not (s["lods"] as Dictionary).is_empty(), "its LODs kept")
	check(found, "the neutral's surface passed through unchanged")
	# a lone positive (touching nothing) passes through too - no solver
	var far := T.box(Vector3(1, 1, 1), 2, true, Vector3(9, 0, 0))
	var mf := _mesh(far)
	r = EB.layer([mf], [EB.POSITIVE])
	check_eq(r["surfaces"][0]["arrays"][Mesh.ARRAY_VERTEX], mf["surfaces"][0]["arrays"][Mesh.ARRAY_VERTEX], "a lone positive untouched")


func test_model_layers_and_cost() -> void:
	# mesh_model: a layer with a union and a difference, at the ship skin's density; the cost printed for design §6
	var hull := T._loft("hull", 24, 16, 2)
	hull["state"] = EB.POSITIVE
	var cut := T.box(Vector3(1.2, 1.0, 1.5), 1, true, Vector3(0, -0.8, 7.6), "test.b")
	cut["state"] = EB.NEGATIVE
	var fin := T.box(Vector3(0.2, 1.5, 2.0), 1, true, Vector3(0, 1.4, 4.0), "test.c")
	fin["state"] = EB.POSITIVE
	var ecm := {"format": "ecm", "v": 2, "name": "t", "layers": [{"id": "body", "name": "Body", "visible": true,
		"xf": Transform3D(), "objects": [hull, cut, fin]}]}
	var t0 := Time.get_ticks_usec()
	var mm := Mesher.mesh_model(ecm, {"threads": false})
	var us := Time.get_ticks_usec() - t0
	var L: Dictionary = mm["layers"][0]
	check_eq(L["error"], "", "the layer's booleans worked")
	var tris := 0
	for s: Dictionary in L["surfaces"]:
		tris += (s["arrays"][Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var plain := 0
	for o in [hull, cut, fin]:
		plain += int(Mesher.mesh_object(o)["stats"]["tris"])
	print("ec_bool cost: a %d-triangle layer (hull + fin - doorway) in %.1f ms (mesh + solver + carry: %s), %d triangles out" % [
		plain, us / 1000.0, L["bool_us"], tris])
	check(tris > 0, "something came out")
	check(L["key"] != "", "a layer key")
