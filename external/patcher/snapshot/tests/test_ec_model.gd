extends TestCase
## The quad-only ECurves' data (scripts/world/ecurve/: ec_object, ec_curve, ec_model, ec_io) and recipes format 2
## (Recipes): validate catches every invariant; a JSON round trip is identical; older models and recipes are dropped;
## a recipe's overrides, states, levels, materials and layers apply; layer weights blend matched cages; edges sampled
## and split exactly.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECC := preload("res://scripts/world/ecurve/ec_curve.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const ECIO := preload("res://scripts/world/ecurve/ec_io.gd")
const DIR := "user://test_ec_model"


func teardown() -> void:
	Recipes.use_registry(Recipes.LAYERS_REGISTRY)


## A box from -h to h, every face counter-clockwise from outside.
static func _cube(id := "box", h := 1.0) -> Dictionary:
	var o := ECO.make(id, "", PackedStringArray(["empire.main", "empire.iron"]), 2)
	for z in [-h, h]:
		for y in [-h, h]:
			for x in [-h, h]:
				ECO.add_point(o, Vector3(x, y, z))
	# (index = x + 2y + 4z over 0/1)
	for q in [[0, 2, 3, 1], [4, 5, 7, 6], [0, 1, 5, 4], [2, 6, 7, 3], [0, 4, 6, 2], [1, 3, 7, 5]]:
		ECO.add_face(o, q[0], q[1], q[2], q[3], 0)
	return o


## One quad in the XZ plane at height y.
static func _quad(id: String, y := 0.0) -> Dictionary:
	var o := ECO.make(id)
	for p in [Vector3(0, y, 0), Vector3(0, y, 1), Vector3(1, y, 1), Vector3(1, y, 0)]:
		ECO.add_point(o, p)
	ECO.add_face(o, 0, 1, 2, 3)
	return o


## A strip of n quads along X (points 0..n on z=0, n+1..2n+1 on z=1).
static func _strip(n: int) -> Dictionary:
	var o := ECO.make("strip")
	for z in 2:
		for i in n + 1:
			ECO.add_point(o, Vector3(i, 0, z))
	for i in n:
		ECO.add_face(o, i, i + n + 1, i + n + 2, i + 1)
	return o


func _bad(o: Dictionary, what: String, has := "") -> void:
	var err := ECO.validate(o)
	check(err != "" and (has == "" or err.contains(has)), "%s: caught (%s)" % [what, err])


# --- validate -------------------------------------------------------------------------------------

func test_validate_catches_every_invariant() -> void:
	var c := _cube()
	check_eq(ECO.validate(c), "", "a box is valid")
	check(ECO.is_closed(c) and ECO.edges(c).size() == 12, "closed, 12 edges")
	c["state"] = ECO.POSITIVE
	check_eq(ECO.validate(c), "", "a closed box can be positive")
	var o := _cube()
	o["f"] = o["f"] + PackedInt32Array([0])
	_bad(o, "faces not 4 a face", "not 4")
	o = _cube()
	o["f"][1] = o["f"][0]
	_bad(o, "a face with a corner twice", "same point")
	o = _cube()
	o["f"][2] = 99
	_bad(o, "a point that isn't there", "point 99")
	o = _cube()
	var f: PackedInt32Array = o["f"]
	var q := [f[4], f[5], f[6], f[7]]
	f[4] = q[3]
	f[5] = q[2]
	f[6] = q[1]
	f[7] = q[0]
	o["f"] = f
	_bad(o, "a face wound the other way", "wound alike")
	o = _strip(1)
	ECO.add_point(o, Vector3(0.5, 1, 0))
	ECO.add_point(o, Vector3(0.5, 1, 1))
	ECO.add_face(o, 1, 5, 4, 0)   # (edge 0-1 again, the other way)
	ECO.add_point(o, Vector3(0.5, -1, 0))
	ECO.add_point(o, Vector3(0.5, -1, 1))
	ECO.add_face(o, 6, 7, 1, 0)
	_bad(o, "an edge on 3 faces", "")
	o = _cube()
	o["p"][1] = o["p"][0]
	_bad(o, "a zero-length edge", "zero-length")
	o = _quad("open")
	check_eq(ECO.validate(o), "", "an open neutral quad is fine")
	o["state"] = ECO.NEGATIVE
	_bad(o, "an open negative", "closed")
	o = _cube()
	o["fm"] = o["fm"] + PackedInt32Array([0])
	_bad(o, "fm's size", "fm")
	o = _cube()
	o["fm"][3] = 5
	_bad(o, "a slot past the materials", "slot")
	o = _cube()
	o["pf"] = o["pf"] + PackedByteArray([0])
	_bad(o, "pf's size", "pf")
	o = _cube()
	o["level"] = 5
	_bad(o, "level 5", "level")
	o = _cube()
	o["state"] = 3
	_bad(o, "state 3", "state")
	o = _cube()
	o["e"][Vector2i(0, 7)] = {"k": ECO.ARC, "c": PackedVector3Array([Vector3.ONE]), "s": 0}
	_bad(o, "an edge record with no face", "no face")
	o = _cube()
	o["e"][Vector2i(0, 1)] = {"k": ECO.BEZIER, "c": PackedVector3Array([Vector3.ONE, Vector3.ONE, Vector3.ONE]), "s": 0}
	_bad(o, "a path with 3 controls", "3n-1")
	o = _cube()
	o["e"][Vector2i(0, 1)] = {"k": ECO.ARC, "c": PackedVector3Array([Vector3.ONE, Vector3.ZERO]), "s": 0}
	_bad(o, "an arc with 2 controls", "arc")
	o = _cube()
	o["e"][Vector2i(0, 1)] = {"k": ECO.LINE, "c": PackedVector3Array([Vector3.ONE]), "s": 0}
	_bad(o, "a line with controls", "line")
	o = _cube()
	o["fa"] = PackedColorArray([Color.RED])
	_bad(o, "fa's size", "fa")
	o = _cube()
	o["fuv"] = PackedFloat32Array([0, 0])
	_bad(o, "fuv's size", "fuv")
	o = _cube()
	o["wb"] = PackedInt32Array([0])
	_bad(o, "wb's size", "wb")
	o = _cube()
	o.erase("f")
	_bad(o, "no faces key", "\"f\"")
	# a half box open on the X plane: closed by its mirror
	var hb := ECO.make("half")
	for p in [Vector3(0, -1, -1), Vector3(0, 1, -1), Vector3(0, 1, 1), Vector3(0, -1, 1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1), Vector3(1, -1, 1)]:
		ECO.add_point(hb, p)
	for qq in [[4, 5, 6, 7], [0, 4, 7, 3], [1, 2, 6, 5], [0, 1, 5, 4], [3, 7, 6, 2]]:
		ECO.add_face(hb, qq[0], qq[1], qq[2], qq[3])
	check_eq(ECO.validate(hb), "", "a half box (open) is a valid neutral")
	hb["state"] = ECO.POSITIVE
	_bad(hb, "a positive half box with no mirror", "closed")
	hb["mirror"] = ECO.MIRROR_X
	check_eq(ECO.validate(hb), "", "mirrored in X it's closed: positive is fine")
	var m := ECO.mirrored(hb)
	check((m["p"] as PackedVector3Array).size() == 12 and ECO.face_count(m) == 10 and ECO.is_closed(m) and int(m["mirror"]) == 0, "the mirror made real: 4 points welded on the plane, 10 faces, closed")
	check_eq(ECO.validate(m), "", "the mirrored cage valid (wound alike)")


## Packed arrays are values in a Dictionary: add_point / add_face must put them back (they grow the object itself).
func test_add_point_and_face_grow_the_object() -> void:
	var o := ECO.make("grow")
	o["fa"] = PackedColorArray()
	o["fuv"] = PackedFloat32Array()
	for i in 4:
		check_eq(ECO.add_point(o, Vector3(i % 2, 0, i / 2), ECO.CORNER if i == 0 else 0), i, "point %d's index" % i)
	check((o["p"] as PackedVector3Array).size() == 4 and (o["pf"] as PackedByteArray).size() == 4 and o["pf"][0] == ECO.CORNER, "4 points and their flags in the object")
	check_eq(ECO.add_face(o, 0, 2, 3, 1, 0), 0, "the face's index")
	check((o["f"] as PackedInt32Array).size() == 4 and (o["fm"] as PackedInt32Array).size() == 1, "the face in the object")
	check((o["fa"] as PackedColorArray).size() == 1 and (o["fuv"] as PackedFloat32Array).size() == 8, "its aux colour and UVs too")
	check_eq(ECO.face_count(o), 1, "one face")
	check_eq(ECO.validate(o), "", "valid")
	var m := ECO.moved(o, Transform3D(Basis(), Vector3(0, 2, 0)))
	check((m["p"] as PackedVector3Array)[0].y == 2.0 and (o["p"] as PackedVector3Array)[0].y == 0.0, "moved: the copy moved, the object not")


func test_adjacency_keys_loops() -> void:
	var s := _strip(3)
	var ad := ECO.adj(s)
	check(((ad["edge_faces"] as Dictionary)[Vector2i(1, 5)] as PackedInt32Array).size() == 2, "an inner edge on two faces")
	check(ECO.rim_edges(s).size() == 8 and not ECO.is_closed(s), "the strip's rim")
	check(ECO.adj(s) == ad, "the adjacency cached")
	check_eq(ECO.loop_next(s, 0, 1), 2, "along the rim: the next point")
	check_eq(ECO.loop_next(s, 4, 0), -1, "a cross edge ending on the rim: none (a corner)")
	check_eq(ECO.face_edges(s, 0), [Vector2i(0, 4), Vector2i(4, 5), Vector2i(1, 5), Vector2i(0, 1)], "a face's edges in side order")
	ECO.set_edge(s, 2, 1, ECO.BEZIER, PackedVector3Array([Vector3(1.6, 1, 0), Vector3(1.3, 1, 0)]), ECO.SHARP)
	var e := ECO.edge(s, 1, 2)
	check((e["c"] as PackedVector3Array)[0] == Vector3(1.3, 1, 0) and int(e["s"]) == ECO.SHARP, "an edge's controls run from the point asked first")
	ECO.set_edge(s, 1, 2, ECO.LINE)
	check(not (s["e"] as Dictionary).has(Vector2i(1, 2)), "a plain line keeps no record")
	var a := _cube("a")
	var b := _cube("b")
	b["xf"] = Transform3D(Basis(), Vector3(5, 0, 0))
	b["state"] = ECO.POSITIVE
	check_eq(ECO.key(a), ECO.key(b), "the same cage elsewhere, another id or state: the same key (shared mesh)")
	b["p"][0] = Vector3(-1.1, -1, -1)
	check(ECO.key(a) != ECO.key(b), "a point moved: another key")
	check(ECO.key(a) != ECO.key(a, "mats v2"), "the salt counts")


# --- JSON -----------------------------------------------------------------------------------------

func _rich() -> Dictionary:
	var o := _cube("hull/skin")
	o["name"] = "Skin"
	o["state"] = ECO.POSITIVE
	o["level"] = 3
	o["smooth"] = true
	o["xf"] = Transform3D(Basis(Vector3(0.3, 1, 0.2).normalized(), 0.7), Vector3(1.25, -2.5, 0.12346))
	o["pf"][3] = ECO.CORNER
	o["fm"][2] = 1
	ECO.set_edge(o, 0, 1, ECO.BEZIER, PackedVector3Array([Vector3(-0.5, -1.2, -1), Vector3(0.5, -1.2, -1)]), ECO.SHARP)
	ECO.set_edge(o, 3, 2, ECO.ARC, PackedVector3Array([Vector3(0, 1.4, -1)]), ECO.SEAM)
	ECO.set_edge(o, 4, 5, ECO.LINE, PackedVector3Array(), ECO.AUTO)
	o["fa"] = PackedColorArray([Color(1, 0.5, 0.25, 1), Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE, Color(0, 0, 0, 0.5)])
	var uv := PackedFloat32Array()
	for i in 48:
		uv.append(i * 0.125)
	o["fuv"] = uv
	var wb := PackedInt32Array()
	var ww := PackedFloat32Array()
	for i in 8:
		wb.append_array([i % 2, 1, 0, 0])
		ww.append_array([0.75, 0.25, 0, 0])
	o["wb"] = wb
	o["ww"] = ww
	o["bones"] = PackedStringArray(["upper.L", "hand.L"])
	o["bone"] = ""
	o["mirror"] = ECO.MIRROR_X | ECO.MIRROR_Z
	o["part"] = "hull"
	o["tags"] = PackedStringArray(["collide", "no_shadow"])
	o["gen"] = "ship"
	o["hidden"] = true
	return o


func test_json_round_trip_identical() -> void:
	var o := _rich()
	check_eq(ECO.validate(o), "", "the rich object valid")
	var j := ECIO.to_json(o)
	var back := ECIO.of_json(JSON.parse_string(JSON.stringify(j)))
	check(back == o, "an object through JSON and back: identical")
	if back != o:
		for k in o:
			if back.get(k) != o[k]:
				failures.append("  differs: %s: %s vs %s" % [k, str(back.get(k)), str(o[k])])
	check_eq(ECIO.to_json(back), j, "its JSON again: the same")
	var pts: Array = j["p"]
	check(pts.size() == 24 and pts.all(func(x): return x is float), "points as a flat list of numbers")
	check((j["e"] as Array).size() == 3 and (j["e"][0] as Array).size() == 5, "edges as [a, b, k, [controls], s]")
	# a whole model through a file
	var ecm := ECM.make("crate", [ECM.layer("body", "Hull", [o, _quad("body/lid", 2.0)]),
		ECM.layer("part:ramp", "Ramp", [_cube("ramp/plate", 0.5)], {"part": "ramp", "xf": Transform3D(Basis(), Vector3(0, -1, 4)),
			"pivot": {"axis": Vector3(1, 0, 0), "at": Transform3D(Basis(), Vector3(0, 0, 3)), "angle": 0.5}, "weight": 0.75})])
	ecm["guides"] = [{"kind": "spline", "ctrl": PackedVector3Array([Vector3.ZERO, Vector3(1, 2, 3)]), "closed": false, "n": Vector3.UP}]
	ecm["rig"] = {"skeleton": "android", "scale": 1.5}
	check_eq(ECM.validate(ecm), "", "the model valid")
	DirAccess.make_dir_recursive_absolute(DIR)
	var path := DIR + "/crate" + ECIO.SUFFIX
	check(ECIO.write(path, ecm) == OK, "written")
	var got := ECIO.read(path)
	check(got == ecm, "read back: identical")
	if got != ecm:
		for k in ecm:
			if got.get(k) != ecm[k]:
				failures.append("  model differs: %s" % k)


func test_older_models_and_recipes_dropped() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(DIR + "/old.ecm.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"format": "ecm", "v": 1, "layers": []}))
	f.close()
	check(ECIO.read(DIR + "/old.ecm.json").is_empty(), "a v1 model: dropped")
	f = FileAccess.open(DIR + "/old.curves.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"curves": [], "solids": []}))
	f.close()
	check(ECIO.read(DIR + "/old.curves.json").is_empty(), "a .curves.json: dropped")
	check(ECIO.read(DIR + "/nothing.ecm.json").is_empty(), "no file: nothing")
	var model := DIR + "/thing.glb"
	f = FileAccess.open(model + Recipes.SUFFIX, FileAccess.WRITE)
	f.store_string(JSON.stringify({"format": 1, "base": {"kind": "code", "adapter": "ship"}, "steps": [{"kind": "layer"}],
		"layer": {"taken": ["Glass"], "moved": {}, "mods": {}, "keys": {}, "layers": {"Hull": {"order": ["", "B"], "weights": {"B": 0.5}}}}}))
	f.close()
	check(Recipes.read(model, model).is_empty(), "a format-1 recipe: dropped")
	f = FileAccess.open(model + Recipes.SUFFIX, FileAccess.WRITE)
	f.store_string(JSON.stringify({"base": {"kind": "code"}}))
	f.close()
	check(Recipes.read(model, model).is_empty(), "a recipe with no format: dropped")
	var n := Recipes.normalized({"format": 1, "base": {"kind": "code"}, "steps": [{"kind": "code", "script": "x"}], "layer": {"taken": ["A"]}})
	check(Recipes.is_empty(n) and (n["steps"] as Array).is_empty(), "format 1's records ignored in memory too")
	check(Recipes.write(model, n) == OK and not FileAccess.file_exists(model + Recipes.SUFFIX), "an empty recipe: the file removed")
	# the old surface helpers: harmless
	var parts := [{"arrays": [], "name": "Hull", "path": "Hull"}]
	check(Recipes.apply_layer(parts, {"hidden": ["Hull"]}, {}, [])["parts"].size() == 1, "apply_layer ignores format 1's record")
	check(Recipes.morph_part(parts, "Hull", {"order": ["", "B"], "weights": {"B": 0.5}}, []).is_empty(), "morph_part: nothing")
	check(not Recipes.has_layers("ship") and Recipes.apply("ship", parts, 1) == parts, "no surface-level generator layers")


# --- Recipes format 2 -----------------------------------------------------------------------------

func _model() -> Dictionary:
	var a := _cube("hull/a")
	a["gen"] = "ship"
	var b := _quad("hull/b")
	var c := _cube("wing/c", 0.5)
	return ECM.make("ship", [ECM.layer("body", "Hull", [a, b]), ECM.layer("part:wing", "Wing", [c], {"part": "wing"})])


func test_recipe_applies() -> void:
	var ecm := _model()
	var a2 := ECO.moved(_cube("hull/a"), Transform3D(Basis(), Vector3(0, 3, 0)))
	a2["name"] = "Edited"
	var r := Recipes.normalized({"asset": "ship"})
	check(Recipes.is_empty(r), "a new recipe: empty")
	Recipes.set_override(r, a2)
	Recipes.set_deleted(r, "hull/b")
	r["overrides"]["gone/x"] = _quad("gone/x")
	r["added"] = [ECM.layer("mine", "Mine", [_quad("mine/d", 5.0)]), ECM.layer("body", "", [_quad("body/e", 6.0)])]
	r["states"] = {"wing/c": ECO.POSITIVE}
	r["levels"] = {"wing/c": 4}
	r["mats"] = {"wing/c": {0: "empire.gold", 3: "empire.iron"}}
	r["layers"] = {"part:wing": {"visible": false, "order": -1}, "mine": {"locked": true}}
	r["weights"] = {"mine": 0.25}
	var out := Recipes.apply_ecm(ecm, r)
	check(ecm == _model(), "the look's model untouched (a copy)")
	var ids: Array = out["layers"].map(func(l): return l["id"])
	check_eq(ids, ["part:wing", "body", "mine"], "added layers, ordered by the record")
	var ha := ECM.find(out, "hull/a")
	check(not ha.is_empty() and (ha["object"]["p"] as PackedVector3Array)[0].y == 2.0 and str(ha["object"]["name"]) == "Edited", "an override replaces the object whole")
	check(ECM.find(out, "hull/b").is_empty(), "a deletion: gone")
	check(ECM.find(out, "gone/x").is_empty(), "an override for an object the build hasn't got: not added")
	check(not ECM.find(out, "body/e").is_empty() and str(out["layers"][ECM.find(out, "body/e")["layer"]]["id"]) == "body", "an added object joins its layer")
	var c: Dictionary = ECM.find(out, "wing/c")["object"]
	check(int(c["state"]) == ECO.POSITIVE and int(c["level"]) == 4, "state and level")
	check_eq(c["mats"], PackedStringArray(["empire.gold", "empire.iron", "default", "empire.iron"]), "material slots set (the list grown)")
	check(not bool(ECM.find_layer(out, "part:wing")["visible"]) and bool(ECM.find_layer(out, "mine")["locked"]), "the layers' eye and lock")
	check(absf(float(ECM.find_layer(out, "mine")["weight"]) - 0.25) < 1e-6, "a layer's weight")
	# through the file and back: the same result
	DirAccess.make_dir_recursive_absolute(DIR)
	var model := DIR + "/ship.glb"
	check(Recipes.write(model, r) == OK and FileAccess.file_exists(model + Recipes.SUFFIX), "written beside the model")
	var back := Recipes.read(model, model)
	check(not back.is_empty() and back["overrides"]["hull/b"] == null and int(back["format"]) == 2, "read back (format 2)")
	check(Recipes.apply_ecm(ecm, back) == out, "the recipe read back applies the same")
	check_eq(Recipes.to_json(back), Recipes.to_json(r), "its JSON the same")
	Recipes.revert(back, "wing/c")
	var out2 := Recipes.apply_ecm(ecm, back)
	check(int(ECM.find(out2, "wing/c")["object"]["level"]) == 2 and int(ECM.find(out2, "wing/c")["object"]["state"]) == 0, "revert to generated")
	# a registered recipe: found for its asset
	var reg := DIR + "/assets.json"
	var fa := FileAccess.open(reg, FileAccess.WRITE)
	fa.store_string(JSON.stringify({"assets": [{"id": "x", "label": "X", "recipe": model}]}))
	fa.close()
	Recipes.use_registry(reg)
	var fr := Recipes.for_asset("ship")
	check(not fr.is_empty() and (fr["overrides"] as Dictionary).has("hull/a"), "the recipe registered for its asset (for_asset)")
	check(Recipes.for_asset("rock").is_empty(), "none for another")


# --- Layer weights --------------------------------------------------------------------------------

## Point 0's height in object `id` of the model blended.
static func _y(ecm: Dictionary, id: String) -> float:
	var h := ECM.find(ecm, id)
	if h.is_empty():
		return NAN
	var o: Dictionary = h["object"]
	var l: Dictionary = ecm["layers"][h["layer"]]
	return ((l["xf"] as Transform3D) * (o["xf"] as Transform3D) * (o["p"] as PackedVector3Array)[0]).y


func test_layer_weights_blend() -> void:
	var base := _quad("x", 0.0)
	ECO.set_edge(base, 0, 1, ECO.BEZIER, PackedVector3Array([Vector3(0, 0, 0.3), Vector3(0, 0, 0.6)]))
	var key := _quad("x", 1.0)   # (in a layer raised by 1: at 2 in the model)
	ECO.set_edge(key, 0, 1, ECO.BEZIER, PackedVector3Array([Vector3(0, 1, 0.3), Vector3(0, 1, 0.6)]))
	var ecm := ECM.make("m", [ECM.layer("body", "", [base, _quad("other", 9.0)]), ECM.layer("smile", "", [key], {"xf": Transform3D(Basis(), Vector3(0, 1, 0))})])
	var b0 := ECM.blend(ecm, {"smile": 0.0})
	check(absf(_y(b0, "x")) < 1e-6 and ECM.find_layer(b0, "smile")["objects"].is_empty(), "weight 0: the base as it is, the key gone")
	check(absf(_y(b0, "other") - 9.0) < 1e-6, "an object in no stack: untouched")
	var b5 := ECM.blend(ecm, {"smile": 0.5})
	var h5 := ECM.find(b5, "x")
	check(absf(_y(b5, "x") - 1.0) < 1e-5 and str(b5["layers"][h5["layer"]]["id"]) == "body", "weight 0.5: half way, in the base's layer")
	var c5: PackedVector3Array = h5["object"]["e"][Vector2i(0, 1)]["c"]
	check(c5[0].is_equal_approx(Vector3(0, 1, 0.3)), "edge controls blended too (%s)" % str(c5[0]))
	var b1 := ECM.blend(ecm, {"smile": 1.0})
	var h1 := ECM.find(b1, "x")
	check(absf(_y(b1, "x") - 2.0) < 1e-6 and str(b1["layers"][h1["layer"]]["id"]) == "smile" and ECM.objects(b1).size() == 2, "weight 1: the key alone, covering the base")
	# a stack of three: c2 = w2, c1 = w1 (1 - w2), c0 = the rest
	var top := _quad("x", 4.0)
	ecm["layers"].append(ECM.layer("grin", "", [top]))
	var b3 := ECM.blend(ecm, {"smile": 0.5, "grin": 0.5})
	check(absf(_y(b3, "x") - 2.5) < 1e-5, "a stack of 3 at 0.5 / 0.5: 0.25 x 0 + 0.25 x 2 + 0.5 x 4 = 2.5 (%.4f)" % _y(b3, "x"))
	check_eq(ECM.coefficients(PackedFloat32Array([1, 0.5, 0.5])), PackedFloat32Array([0.25, 0.25, 0.5]), "the coefficients")
	var b3b := ECM.blend(ecm, {"smile": 1.0, "grin": 0.25})
	check(absf(_y(b3b, "x") - 2.5) < 1e-5, "a key at 1 under the top: the stack starts there (0.75 x 2 + 0.25 x 4)")
	var ecm_w := ECM.apply_recipe(ecm, Recipes.normalized({"weights": {"smile": 0.5, "grin": 0.0}}))
	check(absf(_y(ECM.blend(ecm_w), "x") - 1.0) < 1e-5, "the recipe's weights")
	# an unmatched object: shows from 0.5
	var lone := _cube("lone")
	var odd := _cube("x", 0.25)   # (the same id, another cage)
	var e2 := ECM.make("m2", [ECM.layer("body", "", [_quad("x", 0.0)]), ECM.layer("extra", "", [lone, odd])])
	var u3 := ECM.blend(e2, {"extra": 0.3})
	check(ECM.find(u3, "lone").is_empty() and absf(_y(u3, "x")) < 1e-6 and (ECM.find(u3, "x")["object"]["p"] as PackedVector3Array).size() == 4, "weight 0.3: the unmatched left out, the base shows")
	var u5 := ECM.blend(e2, {"extra": 0.5})
	check(not ECM.find(u5, "lone").is_empty() and (ECM.find(u5, "x")["object"]["p"] as PackedVector3Array).size() == 8 and ECM.objects(u5).size() == 2, "weight 0.5: they show, the other cage in the base's place")
	# a hidden layer takes no part; flatten
	ecm["layers"][1]["visible"] = false
	var fl := ECM.flatten(ecm, {"weights": {"grin": 0.5}})
	check(fl.size() == 2 and absf(_y(ECM.blend(ecm, {"grin": 0.5}), "x") - 2.0) < 1e-5, "a hidden layer: out of the stack and of the mesher's list")
	ecm["layers"][1]["visible"] = true
	(ecm["layers"][0]["objects"][1] as Dictionary)["hidden"] = true
	var fl2 := ECM.flatten(ecm)
	check(not (fl2[0]["objects"] as Array).any(func(o): return o["id"] == "other"), "a hidden object: not meshed")
	# a line blended with an arc: both as paths
	var la := _quad("y", 0.0)
	var lb := _quad("y", 0.0)
	ECO.set_edge(lb, 1, 2, ECO.ARC, PackedVector3Array([Vector3(0.5, 0, 1.5)]))
	var bl := ECM.blend(ECM.make("m3", [ECM.layer("a", "", [la]), ECM.layer("b", "", [lb])]), {"b": 0.5})
	var ye: Dictionary = ECM.find(bl, "y")["object"]["e"].get(Vector2i(1, 2), {})
	check(int(ye.get("k", -1)) == ECO.BEZIER and ECC.point(ye, Vector3(0, 0, 1), Vector3(1, 0, 1), 0.5).z > 1.2, "a line and an arc blended: a path half way (%s)" % str(ye))


# --- Edge curves ----------------------------------------------------------------------------------

func test_curve_sampling_and_split_exact() -> void:
	var line := {"k": ECC.LINE, "c": PackedVector3Array(), "s": 0}
	var s := ECC.sample(line, Vector3.ZERO, Vector3(4, 0, 0), 4)
	check_eq(s, PackedVector3Array([Vector3.ZERO, Vector3(1, 0, 0), Vector3(2, 0, 0), Vector3(3, 0, 0), Vector3(4, 0, 0)]), "a line: evenly")
	var sl := ECC.split(line, Vector3.ZERO, Vector3(4, 0, 0), 0.25)
	check((sl["point"] as Vector3).is_equal_approx(Vector3(1, 0, 0)) and int(sl["first"]["k"]) == ECC.LINE, "a line split at 0.25")
	# an arc: half a circle through (0, 1, 0)
	var a := Vector3(1, 0, 0)
	var b := Vector3(-1, 0, 0)
	var arc := {"k": ECC.ARC, "c": PackedVector3Array([Vector3(0, 1, 0)]), "s": ECO.SHARP}
	var sa := ECC.sample(arc, a, b, 4)
	var worst := 0.0
	for i in 5:
		var t := PI * i / 4.0
		worst = maxf(worst, sa[i].distance_to(Vector3(cos(t), sin(t), 0)))
	check(worst < 1e-6, "an arc: evenly by angle, on the circle (%.8f)" % worst)
	check(absf(ECC.length(arc, a, b) - PI) < 1e-6, "its length pi")
	check(absf(ECC.length({"k": ECC.ARC, "c": PackedVector3Array([Vector3(0, -1, 0)]), "s": 0}, a, Vector3(0, 1, 0)) - 1.5 * PI) < 1e-5, "the long way round: 3/2 pi")
	var sp := ECC.split(arc, a, b, 0.5)
	check((sp["point"] as Vector3).is_equal_approx(Vector3(0, 1, 0)) and int(sp["first"]["s"]) == ECO.SHARP, "an arc split in half: at the top, flags kept")
	var f1 := ECC.sample(sp["first"], a, sp["point"], 2)
	var f2 := ECC.sample(sp["second"], sp["point"], b, 2)
	check(f1[1].distance_to(sa[1]) < 1e-6 and f2[1].distance_to(sa[3]) < 1e-6, "its halves the same arc")
	var qb := ECC.to_bezier({"k": ECC.ARC, "c": PackedVector3Array([Vector3(cos(PI / 4), sin(PI / 4), 0)]), "s": 0}, a, Vector3(0, 1, 0))
	check(absf(ECC.point(qb, a, Vector3(0, 1, 0), 0.5).length() - 1.0) < 3e-4, "a quarter arc as a path: within 0.03%")
	# a Bezier path of two spans
	var p0 := Vector3.ZERO
	var p3 := Vector3(6, 0, 0)
	var bz := {"k": ECC.BEZIER, "c": PackedVector3Array([Vector3(0, 2, 0), Vector3(2, 2, 0), Vector3(3, 1, 0), Vector3(4, 0, 0), Vector3(6, -1, 0)]), "s": 0}
	check(ECC.spans(bz, p0, p3).size() == 2, "two spans")
	var n := 16
	var sb := ECC.sample(bz, p0, p3, n)
	check(sb[0] == p0 and sb[n] == p3, "the ends exactly")
	var dense := ECC.polyline(bz, p0, p3, 2000)
	var off := 0.0
	for q in sb:
		var best := INF
		for d in dense:
			best = minf(best, q.distance_to(d))
		off = maxf(off, best)
	check(off < 2e-3, "every sample on the curve (%.8f)" % off)
	var lo := INF
	var hi := 0.0
	var fine := ECC.sample(bz, p0, p3, 200)   # (short steps: chords as long as the arcs)
	for i in 200:
		var d := fine[i].distance_to(fine[i + 1])
		lo = minf(lo, d)
		hi = maxf(hi, d)
	check(hi / lo < 1.002, "evenly by arc length (%.4f)" % (hi / lo))
	check(absf(ECC.length(bz, p0, p3) - _poly_len(dense)) < 1e-3, "its length")
	var u := 0.7
	var sp2 := ECC.split(bz, p0, p3, u, false)
	var m: Vector3 = sp2["point"]
	check(m.is_equal_approx(ECC.point(bz, p0, p3, u)), "split at a parameter: the point on the curve")
	var bad := 0.0
	for i in 11:
		var t := i / 10.0
		bad = maxf(bad, ECC.point(sp2["first"], p0, m, t * (1.0 if ECC.spans(sp2["first"], p0, m).size() == 2 else 1.0)).distance_to(_on_first(bz, p0, p3, u, t)))
	check(bad < 1e-5, "de Casteljau: the first part the same curve (%.8f)" % bad)
	check(ECC.spans(sp2["first"], p0, m).size() == 2 and ECC.spans(sp2["second"], m, p3).size() == 1, "spans kept either side")
	var sp3 := ECC.split(bz, p0, p3, 0.5)
	check((sp3["point"] as Vector3).distance_to(sb[8]) < 1e-3, "split by length at 0.5: the middle sample")
	check(absf(ECC.length(sp3["first"], p0, sp3["point"]) - ECC.length(sp3["second"], sp3["point"], p3)) < 2e-3, "two halves as long")
	var rv := ECC.reversed(bz)
	check(ECC.point(rv, p3, p0, 0.25).is_equal_approx(ECC.point(bz, p0, p3, 0.75)), "the other way round")
	# auto handles: Catmull-Rom
	var h := ECC.auto_handles(Vector3(-1, 0, 0), Vector3.ZERO, Vector3(1, 0, 0), Vector3(2, 0, 0))
	check(h[0].is_equal_approx(Vector3(1.0 / 3.0, 0, 0)) and h[1].is_equal_approx(Vector3(2.0 / 3.0, 0, 0)), "in a row: handles at the thirds")
	var st := _strip(3)
	st["p"][2] = Vector3(2, 0, -0.5)
	ECO.set_edge(st, 1, 2, ECO.BEZIER, PackedVector3Array(), ECO.AUTO)
	var ae := ECC.of(st, 1, 2)
	var want := ECC.auto_handles(Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(2, 0, -0.5), Vector3(3, 0, 0))
	check(int(ae["k"]) == ECC.BEZIER and ae["c"] == want, "an auto edge: handles from the rim's neighbours")
	check_eq(ECO.validate(st), "", "an auto path with no controls is valid")


static func _poly_len(p: PackedVector3Array) -> float:
	var l := 0.0
	for i in p.size() - 1:
		l += p[i].distance_to(p[i + 1])
	return l


## The point at share t of the curve's first part, split at parameter u.
static func _on_first(bz: Dictionary, a: Vector3, b: Vector3, u: float, t: float) -> Vector3:
	var sp := ECC.spans(bz, a, b)
	var x := u * sp.size()
	var j := mini(int(x), sp.size() - 1)
	# (the first part's spans: 0..j-1 whole, then span j up to x - j: its own parameter runs over j + 1 spans evenly)
	var y := t * (j + 1)
	var k := mini(int(y), j)
	var f := y - k
	if k < j:
		return ECC.cubic(sp[k], f)
	return ECC.cubic(sp[j], f * (x - j))
