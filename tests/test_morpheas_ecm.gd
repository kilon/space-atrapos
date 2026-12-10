extends TestCase
## Morpheas's scene as an ECurve model (scripts/editor/morpheas/morpheas_ecm.gd - design §4.3, §4.4, §9.1): a look's
## model made layers of objects (metas "ec_layer" / "eco", every object neutral, meshed by the one mesher) and read back
## the same; what you change on a generated object becomes the recipe (format 2, for every seed) and applies to the
## look's next build; Revert to generated; a layer's booleans drawn live; the layer weights blend like shape keys; an
## unported look's meshes are reference objects. Plain nodes - no Morpheas window (test_morpheas.gd works the tab).

const MECM := preload("res://scripts/editor/morpheas/morpheas_ecm.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const CRATE := "res://scripts/world/looks/ec_crate_look.gd"


## (the meshes kept by the cache let go before the engine closes: static, they'd outlive the renderer)
func teardown() -> void:
	load("res://scripts/world/ecurve/ec_cache.gd").clear(true)


## A stand-in for the MeshEditor: what morpheas_ecm.gd asks of it (its model, its selection).
class FakeEd extends Node3D:
	var model: Node3D
	func selected_parts() -> Array:
		return []


func _scene() -> Array:
	MECM.warm_table()
	var ed := FakeEd.new()
	ed.model = Node3D.new()
	ed.add_child(ed.model)
	tree.root.add_child(ed)
	var r := Node3D.new()
	r.name = "Crate"
	ed.model.add_child(r)
	var gen: Dictionary = MECM.stamp_gen(load(CRATE).build(1, {})["model"], "ec_crate")
	r.set_meta(MECM.GEN_META, gen)
	r.set_meta(MECM.ASSET_META, "ec_crate")
	MECM.build(r, ECM.copy(gen), MECM.premesh(gen))
	return [ed, r, gen]


func _wait(ed: Node) -> void:
	for i in 600:
		MECM.poll(ed)
		if not MECM.busy(ed):
			break
		await tree.process_frame
	MECM.settle(ed)


func test_a_look_becomes_layers_of_objects() -> void:
	var s := _scene()
	var ed: Node = s[0]
	var r: Node3D = s[1]
	var gen: Dictionary = s[2]
	var ls := MECM.layers(ed)
	check_eq(ls.map(func(l): return str(MECM.info(l)["id"])), ["body", "part:lid"], "grouped: the body + one layer a part (§4.4)")
	var n := 0
	for l in ls:
		check(l.has_meta(MECM.LAYER_META) and l is Node3D, "a layer: a Node3D, meta ec_layer")
		for mi in MECM.objects(l):
			n += 1
			check(mi is MeshInstance3D and mi.has_meta(MECM.OBJ_META) and mi.has_meta(MECM.KEY_META), "an object: a MeshInstance3D, metas eco / eco_key")
			check_eq(int(MECM.eco(mi)["state"]), ECO.NEUTRAL, "%s neutral" % mi.name)
			check(str(MECM.eco(mi).get("gen", "")) != "", "%s carries gen" % mi.name)
			check((mi as MeshInstance3D).mesh != null and (mi as MeshInstance3D).mesh.get_surface_count() > 0, "%s meshed (on the build's worker)" % mi.name)
	check_eq(n, ECM.objects(gen).size(), "every object there")
	var back := MECM.to_ecm(r)
	check_eq(ECM.validate(back), "", "read back: a valid ECM")
	check_eq(ECM.objects(back).map(func(o): return o["id"]), ECM.objects(gen).map(func(o): return o["id"]), "the same objects, in order")
	check(Recipes.is_empty(MECM.recipe_of(r)), "nothing changed: an empty recipe (%s)" % str(MECM.recipe_of(r)))
	ed.free()


func test_edits_become_the_recipe_and_revert() -> void:
	var s := _scene()
	var ed: Node = s[0]
	var r: Node3D = s[1]
	var gen: Dictionary = s[2]
	var body: Node3D = MECM.layers(ed)[0]
	var objs := MECM.objects(body)
	var shell: MeshInstance3D = objs[0]
	var post: MeshInstance3D = objs[1]
	var lid_layer: Node3D = MECM.layers(ed)[1]
	# an edit to a generated object's cage: an override (whole)
	var o := ECO.copy(MECM.eco(shell))
	var p: PackedVector3Array = o["p"]
	p[0] += Vector3(0, 0.05, 0)
	o["p"] = p
	MECM.set_eco(shell, o)
	check(MECM.edited(shell) and not MECM.edited(post), "the edited one marked, the rest not")
	# a state alone: in "states"; a level alone: in "levels"; a moved post: an override; one deleted: null
	MECM.set_eco(post, MECM.with(MECM.eco(post), {"level": 3}))
	var post2: MeshInstance3D = objs[2]
	post2.position += Vector3(0.1, 0, 0)
	var post3: MeshInstance3D = objs[3]
	body.remove_child(post3)
	# your own object, in your own layer; a layer's eye and weight
	var mine := ECO.copy(MECM.eco(objs[4]))
	mine["id"] = "body/mine"
	mine["gen"] = ""
	var own := MECM.add_layer(r, ECM.layer("layer#1", "Mine"))
	MECM.add_object(own, mine)
	MECM.set_layer_info(lid_layer, {"visible": false, "weight": 0.4})
	var rec := MECM.recipe_of(r)
	var sid := str(MECM.eco(shell)["id"])
	check((rec["overrides"] as Dictionary).has(sid) and (rec["overrides"][sid]["p"] as PackedVector3Array)[0].is_equal_approx(p[0]), "the cage edit: an override")
	check_eq(int(rec["levels"].get(str(MECM.eco(post)["id"]), -1)), 3, "the level alone: levels")
	check((rec["overrides"] as Dictionary).has(str(MECM.eco(post2)["id"])), "a moved object: an override")
	check((rec["overrides"] as Dictionary).has(str(MECM.eco(post3)["id"])) and rec["overrides"][str(MECM.eco(post3)["id"])] == null, "a deleted one: null")
	check((rec["added"] as Array).any(func(l): return str(l["id"]) == "layer#1" and (l["objects"] as Array).size() == 1), "your layer and object: added")
	check(rec["layers"].get("part:lid", {}).get("visible", true) == false and is_equal_approx(float(rec["weights"].get("part:lid", 1.0)), 0.4), "the lid's eye and weight")
	# the recipe saved and read back, applied to the next build (another seed): the same scene
	var j := Recipes.to_json(rec)
	var back := Recipes.normalized(JSON.parse_string(JSON.stringify(j)))
	var gen2: Dictionary = load(CRATE).build(1, {})["model"]
	var applied := Recipes.apply_ecm(gen2, back)
	var now := MECM.to_ecm(r)
	check_eq(ECM.objects(applied).map(func(x): return x["id"]), ECM.objects(now).map(func(x): return x["id"]), "the next build with the recipe: the same objects")
	var a_shell: Dictionary = ECM.find(applied, sid)["object"]
	check((a_shell["p"] as PackedVector3Array)[0].is_equal_approx(p[0]), "the edit there")
	var a_post2: Dictionary = ECM.find(applied, str(MECM.eco(post2)["id"]))["object"]
	check((a_post2["xf"] as Transform3D).origin.is_equal_approx(post2.position), "the move there")
	# Revert to generated
	var g := MECM.generated_now(shell)
	check(not g.is_empty() and (g["p"] as PackedVector3Array)[0].is_equal_approx((MECM.generated(r, sid)["p"] as PackedVector3Array)[0]), "revert: the generated cage")
	MECM.set_eco(shell, g)
	check(not MECM.edited(shell) and not (MECM.recipe_of(r)["overrides"] as Dictionary).has(sid), "reverted: no override")
	check(MECM.generated_now(own.get_child(0)).is_empty(), "yours: nothing to revert to")
	ed.free()


func test_booleans_live_in_their_layer() -> void:
	var s := _scene()
	var ed: Node = s[0]
	var r: Node3D = s[1]
	var body: Node3D = MECM.layers(ed)[0]
	var objs := MECM.objects(body)
	var shell: MeshInstance3D = objs[0]
	var post: MeshInstance3D = objs[1]
	check(not MECM.has_booleans(body) and MECM.bool_view(body) == null, "all neutral: no booleans drawn")
	MECM.set_eco(shell, MECM.with(MECM.eco(shell), {"state": ECO.POSITIVE}))
	MECM.set_eco(post, MECM.with(MECM.eco(post), {"state": ECO.NEGATIVE}))
	MECM.check(ed)
	await _wait(ed)
	var bv := MECM.bool_view(body)
	check(bv != null and bv.mesh != null and bv.mesh.get_surface_count() > 0, "a positive and a negative: the layer's booleans drawn")
	check(bv.has_meta(MECM.VIEW_META), "the drawing isn't an object")
	check(not MECM.objects(body).has(bv), "nor listed as one")
	check(bool(shell.get_meta("ec_masked", false)) and post.transparency > 0.5, "the operands' own drawing hidden, the cutter ghosted (still there to pick)")
	# an open object can't take part: why
	var open := ECO.make("body/open", "Open")
	var q4: Array = [Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 1), Vector3(0, 0, 1)].map(func(v): return ECO.add_point(open, v))
	ECO.add_face(open, q4[0], q4[1], q4[2], q4[3])
	if ECO.face_count(open) > 0:
		open["state"] = ECO.POSITIVE
		var omi := MECM.add_object(body, open)
		check(MECM.bool_problem(omi).begins_with("open"), "an open object: can't be positive (%s)" % MECM.bool_problem(omi))
	# back to neutral: the drawing gone, the objects their own again
	for q in MECM.objects(body):
		MECM.set_eco(q, MECM.with(MECM.eco(q), {"state": ECO.NEUTRAL}))
	MECM.check(ed)
	await _wait(ed)
	await tree.process_frame
	check(MECM.bool_view(body) == null or MECM.bool_view(body).is_queued_for_deletion(), "all neutral again: no booleans")
	check(not bool(shell.get_meta("ec_masked", false)) and is_zero_approx(post.transparency), "the objects drawn as they are")
	ed.free()


func test_layer_weights_blend_like_shape_keys() -> void:
	var s := _scene()
	var ed: Node = s[0]
	var r: Node3D = s[1]
	var body: Node3D = MECM.layers(ed)[0]
	var shell: MeshInstance3D = MECM.objects(body)[0]
	# a layer over the body with the same object (the same id and cage) moved up: a shape key
	var key := MECM.add_layer(r, ECM.layer("layer#1", "Key"))
	var o := ECO.copy(MECM.eco(shell))
	var p: PackedVector3Array = o["p"]
	for i in p.size():
		p[i] += Vector3(0, 1, 0)
	o["p"] = p
	var kmi := MECM.add_object(key, o)
	kmi.transform = shell.transform
	MECM.set_layer_info(key, {"weight": 0.5})
	await tree.process_frame
	var shown := MECM.shown_eco(shell)
	check((shown["p"] as PackedVector3Array)[0].is_equal_approx((MECM.eco(shell)["p"] as PackedVector3Array)[0] + Vector3(0, 0.5, 0)), "weight 0.5: the bottom one shows half way")
	check(MECM.shown_eco(kmi).is_empty(), "the key's own drawing hidden (the mix drawn on the bottom one)")
	MECM.set_layer_info(key, {"weight": 1.0})
	await tree.process_frame
	check(MECM.shown_eco(shell).is_empty() and (MECM.shown_eco(kmi)["p"] as PackedVector3Array)[0].is_equal_approx(p[0]), "weight 1: the key covers it")
	MECM.set_layer_info(key, {"weight": 0.0})
	await tree.process_frame
	check((MECM.shown_eco(shell)["p"] as PackedVector3Array)[0].is_equal_approx((MECM.eco(shell)["p"] as PackedVector3Array)[0]), "weight 0: no effect")
	ed.free()


func test_reference_layer_for_an_unported_look() -> void:
	var ed := FakeEd.new()
	ed.model = Node3D.new()
	ed.add_child(ed.model)
	tree.root.add_child(ed)
	var base := Node3D.new()
	ed.model.add_child(base)
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	mi.set_meta("morpheas_part", true)
	base.add_child(mi)
	MECM.mark_reference(base)
	var ls := MECM.layers(ed)
	check(ls.size() == 1 and MECM.is_ref_layer(ls[0]) and bool(MECM.info(ls[0])["locked"]), "a locked reference layer")
	check(MECM.objects(ls[0]) == [mi] and MECM.is_reference(mi) and not MECM.is_object(mi), "its meshes reference objects - not ECurve objects")
	check(MECM.root_of(ed) == null and MECM.to_ecm(null)["layers"].is_empty(), "no ECurve model in the scene")
	ed.free()


func test_active_layer() -> void:
	var s := _scene()
	var ed: FakeEd = s[0]
	check_eq(str(MECM.active_layer(ed).name), str(MECM.layers(ed)[1].name), "none picked: the top layer")
	ed.model.set_meta("ec_active_layer", str(MECM.layers(ed)[0].name))
	check(MECM.active_layer(ed) == MECM.layers(ed)[0], "the picked one")
	ed.free()


# --- Sub-layers: layers nest; each look's objects grouped by kind -------------------------------------------

## What the mesh is made of, unit by unit: {unit id: [object ids with their places]} - the same grouped or not.
func _units(ecm: Dictionary) -> Dictionary:
	var out := {}
	for L: Dictionary in ECM.flatten(ecm):
		var ids: Array = (L["objects"] as Array).map(func(o): return "%s@%s" % [o["id"], ((o.get("xf", Transform3D.IDENTITY) as Transform3D).origin * 1000.0).round()])
		ids.sort()
		out[str(L["id"])] = [ids, str(L["part"])]
	return out


func test_kind_of_names() -> void:
	for pair in [["part:fins#L", "fins"], ["fin_2_r", "fins"], ["Leg.3", "legs"], ["left wing", "wings"], ["post", "posts"],
			["box", "boxes"], ["body/battery", "batteries"], ["engines#0", "engines"], ["7", ""]]:
		check_eq(ECM.kind_of(pair[0]), pair[1], "kind of %s" % pair[0])


func test_grouped_crate_meshes_the_same() -> void:
	var gen: Dictionary = load(CRATE).build(1, {})["model"]
	var flat := _units(gen)
	var g: Dictionary = ECM.group_by_kind(ECM.copy(gen))
	var ids: Array = (g["layers"] as Array).map(func(l): return str(l["id"]))
	check("body/posts" in ids and "body/roundels" in ids, "the crate's posts and roundels each a sub-layer (%s)" % str(ids))
	check_eq(ECM.parent_of(g, "body/posts"), "body", "under the body")
	check(ECM.find_layer(g, "body/posts")["objects"].size() >= 2, "the posts together")
	check_eq(ECM.find_layer(g, "body")["objects"].size(), 0, "every object in a group's sub-layer (the shell too)")
	check_eq(ECM.parent_of(ECM.group_by_kind(ECM.copy(gen), "Crate"), "body"), "asset", "the top layer: the asset's")
	check_eq(_units(g), flat, "flatten: the same units, the same objects in the same places")
	check_eq(ECM.objects(g).size(), ECM.objects(gen).size(), "no object lost")
	# saved and read back: the parents kept; an old flat file still loads flat
	var IO: GDScript = load("res://scripts/world/ecurve/ec_io.gd")
	var back: Dictionary = IO.model_of_json(JSON.parse_string(JSON.stringify(IO.model_to_json(g))))
	check_eq(ECM.parent_of(back, "body/roundels"), "body", "the parent through the file")
	check_eq(_units(back), flat, "read back: the same mesh")
	var old: Dictionary = IO.model_of_json(JSON.parse_string(JSON.stringify(IO.model_to_json(gen))))
	check((old["layers"] as Array).all(func(l): return str(l.get("parent", "")) == ""), "a flat file loads flat")
	# a recipe finds its objects by id wherever they're grouped
	var post: Dictionary = ECM.find_layer(g, "body/posts")["objects"][0]
	var r := {"format": 2, "overrides": {str(post["id"]): post.merged({"state": 2}, true)}}
	var applied: Dictionary = ECM.apply_recipe(ECM.copy(g), r)
	check_eq(int(ECM.find(applied, str(post["id"]))["object"].get("state", 0)), 2, "the recipe applied to a grouped object")


func test_sub_layers_cascade() -> void:
	var g: Dictionary = ECM.group_by_kind(ECM.copy(load(CRATE).build(1, {})["model"]))
	for l: Dictionary in g["layers"]:
		if str(l["id"]) == "body":
			l["visible"] = false
			l["weight"] = 0.5
			l["locked"] = true
	var c: Dictionary = ECM.cascaded(g)
	var sub: Dictionary = ECM.find_layer(c, "body/posts")
	check(not bool(sub["visible"]) and bool(sub["locked"]) and is_equal_approx(float(sub.get("weight", 1.0)), 0.5), "a hidden, locked, half-weight layer: its sub-layers so")
	check(not ECM.flatten(g).any(func(L): return str(L["id"]) == "body"), "hidden: none of it meshed")


func test_scene_nests_and_booleans_cross_sub_layers() -> void:
	MECM.warm_table()
	var ed := FakeEd.new()
	ed.model = Node3D.new()
	ed.add_child(ed.model)
	tree.root.add_child(ed)
	var r := Node3D.new()
	ed.model.add_child(r)
	var gen: Dictionary = ECM.group_by_kind(MECM.stamp_gen(load(CRATE).build(1, {})["model"], "ec_crate"))
	r.set_meta(MECM.GEN_META, gen)
	r.set_meta(MECM.ASSET_META, "ec_crate")
	MECM.build(r, ECM.copy(gen), MECM.premesh(gen))
	await _wait(ed)
	var body: Node3D = MECM.layers(ed).filter(func(l): return str(MECM.info(l)["id"]) == "body")[0]
	var subs := MECM.sublayers(body)
	check(subs.size() == 3 and subs.all(func(q): return not MECM.is_unit(q) and MECM.unit_of(q) == body), "sub-layer nodes under the body, meshed with it")
	check_eq(MECM.to_ecm(r)["layers"].map(func(l): return str(l.get("parent", ""))), gen["layers"].map(func(l): return str(l.get("parent", ""))), "read back: the same nesting")
	check(Recipes.is_empty(MECM.recipe_of(r)), "nothing changed: an empty recipe")
	var by := {}
	for q in subs:
		by[str(MECM.info(q)["id"])] = q
	var shell: MeshInstance3D = MECM.objects(by["body/shells"])[0]
	var post: MeshInstance3D = MECM.objects(by["body/posts"])[0]
	MECM.set_eco(shell, MECM.with(MECM.eco(shell), {"state": ECO.POSITIVE}))
	MECM.set_eco(post, MECM.with(MECM.eco(post), {"state": ECO.NEGATIVE}))
	MECM.check(ed)
	await _wait(ed)
	check(MECM.bool_view(body) != null, "a positive and a negative in two of its sub-layers: the body's booleans")
	ed.free()


func test_grouping_over_a_ship_a_creature_and_a_town() -> void:
	Engine.set_meta("ship_ec", true)
	var ship: Dictionary = EmpireHulls.design("minoa", false, 0, EmpireHulls.SMALL).get("ecm", {})
	Engine.set_meta("ship_ec", false)
	var CEC: GDScript = load("res://scripts/world/life/creature_ec.gd")
	CEC.set_on(true)
	var fox: Dictionary = CosmosFox.build_parts({}).get("ecm", {})
	CEC.set_on(false)
	Engine.set_meta("town_ec", true)
	var town: Dictionary = CosmosTown._make("village", 7, "minoa").get("ecm", {})
	Engine.set_meta("town_ec", false)
	for pair in [["ship", ship], ["fox", fox], ["town", town]]:
		var tag: String = pair[0]
		var m: Dictionary = pair[1]
		check(not m.is_empty(), "%s: its model" % tag)
		if m.is_empty():
			continue
		var g: Dictionary = ECM.group_by_kind(ECM.copy(m))
		check(_units(g) == _units(m), "%s: grouped, the same mesh (units %s vs %s)" % [tag, _units(g).keys(), _units(m).keys()])
		check_eq(ECM.objects(g).size(), ECM.objects(m).size(), "%s: no object lost" % tag)
		check_eq(ECM.validate(g), "", "%s: valid" % tag)
		var nested := (g["layers"] as Array).filter(func(l): return str(l.get("parent", "")) != "")
		check(not nested.is_empty(), "%s: something grouped (%d layers, %d nested)" % [tag, g["layers"].size(), nested.size()])
		for l: Dictionary in g["layers"]:   # (a group a kind, of two or more)
			var kids := (g["layers"] as Array).filter(func(q): return str(q.get("parent", "")) == str(l["id"]))
			if str(l["id"]).begins_with("group:"):
				check(kids.size() >= 2 and kids.all(func(q): return ECM.kind_of(str(q["id"])) == ECM.kind_of(str(l["id"]))), "%s: %s holds its kind" % [tag, l["id"]])
	var fins := ECM.find_layer(ECM.group_by_kind(ECM.copy(ship)), "group:fins")
	check(not fins.is_empty(), "the ship's fins grouped")
