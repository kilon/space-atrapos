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
	var ship: Dictionary = EmpireHulls.design("minoa", false, 0, EmpireHulls.SMALL).get("ecm", {})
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



## (a look's own build, as its adapter gives it - its meshes, nothing converted) {result...}.
func _raw(id: String) -> Dictionary:
	var all := MorpheasAdapters.all()
	var a := MorpheasAdapters.find(all, id)
	var c := {"seed": 7, "emp": str((a["empires"] as Array)[0]) if not (a["empires"] as Array).is_empty() else "", "params": MorpheasAdapters.defaults(a)}
	var out := {}
	var s: Script = load(str(a["source"]))
	var build: Callable = a["build"]
	var t := WorkerThreadPool.add_task(func(): out["r"] = build.call(s, c), false, "test raw look")
	for i in 3000:
		if WorkerThreadPool.is_task_completed(t):
			break
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(t)
	return out.get("r", {}) if out.get("r") is Dictionary else {}


## The positions (1 mm) and sides of a look's meshes as Morpheas drew them before (no_exact): [points, sides, area, box].
func _mesh_facts(r: Dictionary) -> Array:
	var MX: GDScript = load("res://scripts/editor/morpheas/morpheas_exact.gd")
	var pts := {}
	var sides := {}
	var area := 0.0
	var box := AABB()
	var first := true
	var lists: Array = []
	if r.get("surfaces") is Array:
		for sf in r["surfaces"]:
			var sc: Variant = sf.get("scale", 1.0)
			var xf := Transform3D(Basis.from_scale(sc if sc is Vector3 else Vector3.ONE * float(sc)), Vector3.ZERO)
			if sf.get("xform") is Transform3D:
				xf = (sf["xform"] as Transform3D) * xf
			if sf.get("arrays") is Array:
				lists.append(MX.placed(sf["arrays"], xf))
			elif sf.get("mesh") is Mesh:
				for i in (sf["mesh"] as Mesh).get_surface_count():
					lists.append(MX.placed((sf["mesh"] as Mesh).surface_get_arrays(i), xf))
	if lists.is_empty() and r.get("node") is Node:
		for mi in (r["node"] as Node).find_children("*", "MeshInstance3D", true, false):
			var xf := Transform3D.IDENTITY
			var q: Node = mi
			while q != null and q != r["node"]:
				xf = (q as Node3D).transform * xf
				q = q.get_parent()
			for i in (mi as MeshInstance3D).mesh.get_surface_count():
				lists.append(MX.placed((mi as MeshInstance3D).mesh.surface_get_arrays(i), xf))
	for a: Array in lists:
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t in range(0, I.size() - 2, 3):
			var k: Array = [Vector3i((V[I[t]] * 1e3).round()), Vector3i((V[I[t + 1]] * 1e3).round()), Vector3i((V[I[t + 2]] * 1e3).round())]
			if k[0] == k[1] or k[1] == k[2] or k[0] == k[2]:
				continue
			area += (V[I[t + 1]] - V[I[t]]).cross(V[I[t + 2]] - V[I[t]]).length() * 0.5
			for e in 3:
				pts[k[e]] = true
				var p3 := V[I[t + e]]
				box = AABB(p3, Vector3.ZERO) if first else box.expand(p3)
				first = false
				sides[[k[e], k[(e + 1) % 3]] if k[e] < k[(e + 1) % 3] else [k[(e + 1) % 3], k[e]]] = true
	var plist: Array = []
	for a: Array in lists:
		plist.append_array(Array(a[Mesh.ARRAY_VERTEX]))
	return [pts, sides, area, box, plist]


## Every family's look converted to a spline cage (morpheas_exact.gd model_of + economise - what Tab on a reference mesh
## does; the user: "enough definition to represent the original procedural mesh"): far fewer points than the mesh, its
## meshed surface near the original (every sampled mesh point within 1 % of the size), the same bounds and area (1 %).
func test_looks_convert_to_spline_cages() -> void:
	var MX: GDScript = load("res://scripts/editor/morpheas/morpheas_exact.gd")
	for id in ["ship", "station", "town", "fox", "char_player", "rock", "loader", "twister"]:
		var old: Dictionary = await _raw(id)
		if old.get("model") is Dictionary:
			continue
		var m: Dictionary = MX.model_of(old, id)
		check(not m.is_empty() and ECM.objects(m).size() > 0, "%s: ECurve objects" % id)
		if m.is_empty():
			continue
		var f := _mesh_facts(old)
		var pts0 := 0
		var pts1 := 0
		var q0 := 0
		var q1 := 0
		var dev := 0.0
		for o: Dictionary in ECM.objects(m):
			var r: Dictionary = MX.economise(o)
			pts0 += int(r["points_before"])
			pts1 += int(r["points"])
			q0 += int(r["faces_before"])
			q1 += int(r["faces"])
			dev = maxf(dev, float(r["max_dev"]))
		var meshes: Dictionary = MECM.premesh(m)
		var tris: Array = []   # [a, b, c]
		var area := 0.0
		var box := AABB()
		var first := true
		for k in meshes:
			var mm: Mesh = meshes[k]
			if mm.get_surface_count() == 0:
				continue
			var A: Array = mm.surface_get_arrays(0)
			var V2: PackedVector3Array = A[Mesh.ARRAY_VERTEX]
			var I2: PackedInt32Array = A[Mesh.ARRAY_INDEX] if A[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(V2.size()))
			for t in range(0, I2.size() - 2, 3):
				var a := V2[I2[t]]
				var b := V2[I2[t + 1]]
				var c := V2[I2[t + 2]]
				area += (b - a).cross(c - a).length() * 0.5
				tris.append([a, b, c])
				for p3 in [a, b, c]:
					box = AABB(p3, Vector3.ZERO) if first else box.expand(p3)
					first = false
		var b0: AABB = f[3]
		var size := maxf(b0.size.length(), 0.01)
		var da := absf(area - float(f[2])) / maxf(float(f[2]), 1e-9)
		var db := ((box.position - b0.position).length() + (box.end - b0.end).length()) / size
		var far := _far_points(f[4], tris, size * 0.01, 150)
		print("    %s: points %d -> %d, quads %d -> %d; fit %.2f mm (tol 0.5 %% of %.1f m); area %.2f %%, bounds %.2f %%; %d of 150 samples off" % [id, pts0, pts1, q0, q1, dev * 1000.0, size, da * 100.0, db * 100.0, far])
		check(pts1 <= pts0, "%s: no more points" % id)
		check(da < 0.01, "%s: the same area within 1 %% (%.2f %%)" % [id, da * 100.0])
		check(db < 0.01, "%s: the same bounds within 1 %%" % id)
		check(far == 0, "%s: the surface near the original (%d samples farther than 1 %%)" % [id, far])


## How many of (up to) `n` of `pts` lie farther than `d` from the triangles `tris` (a grid of cells `d` wide).
func _far_points(pts: Array, tris: Array, d: float, n: int) -> int:
	var cell := maxf(d, 1e-4)
	var grid := {}
	for i in tris.size():
		var t: Array = tris[i]
		var lo := Vector3i(((t[0] as Vector3).min(t[1]).min(t[2]) / cell).floor())
		var hi := Vector3i(((t[0] as Vector3).max(t[1]).max(t[2]) / cell).floor())
		if (hi - lo).x * (hi - lo).y * (hi - lo).z > 512:
			lo = hi   # (a huge triangle: filed at one corner and checked from everywhere below)
			grid[Vector3i(1 << 20, 0, 0)] = grid.get(Vector3i(1 << 20, 0, 0), []) + [i]
			continue
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				for z in range(lo.z, hi.z + 1):
					var k := Vector3i(x, y, z)
					if not grid.has(k):
						grid[k] = []
					grid[k].append(i)
	var big: Array = grid.get(Vector3i(1 << 20, 0, 0), [])
	var far := 0
	var step := maxi(1, pts.size() / n)
	for j in range(0, pts.size(), step):
		var q: Vector3 = pts[j]
		var c := Vector3i((q / cell).floor())
		var best := INF
		var cand: Array = big.duplicate()
		for x in [-1, 0, 1]:
			for y in [-1, 0, 1]:
				for z in [-1, 0, 1]:
					cand.append_array(grid.get(c + Vector3i(x, y, z), []))
		for i in cand:
			var t: Array = tris[i]
			best = minf(best, _tri_dist(q, t[0], t[1], t[2]))
		if best > d:
			far += 1
	return far


func _tri_dist(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:
	var n := (b - a).cross(c - a)
	if n.length_squared() > 1e-18:
		var hit: Variant = Geometry3D.ray_intersects_triangle(p + n.normalized() * 1e6, -n.normalized(), a, b, c)
		if hit == null:
			hit = Geometry3D.ray_intersects_triangle(p - n.normalized() * 1e6, n.normalized(), a, b, c)
		if hit != null:
			return p.distance_to(hit)
	return minf(p.distance_to(Geometry3D.get_closest_point_to_segment(p, a, b)), minf(p.distance_to(Geometry3D.get_closest_point_to_segment(p, b, c)), p.distance_to(Geometry3D.get_closest_point_to_segment(p, c, a))))


## A converted reference (Tab - MorpheasECM.adopt) draws as the look drew it (the user's rule: a converted part keeps
## its exact mesh, materials and colours): at level 0, unedited, its surface the source's - its material (so its
## culling and glow), its colours, its triangles; edited, the mesher's shape still in the source's material.
func test_converted_part_draws_as_its_source() -> void:
	var old: Dictionary = await _raw("ship")
	var arr: Array = []
	for sf in old.get("surfaces", []):
		if str(sf.get("part", "")).begins_with("engines") and sf.get("arrays") is Array:
			arr = sf["arrays"]
			break
	check(not arr.is_empty(), "the ship's engine")
	if arr.is_empty():
		return
	MECM.warm_table()
	var ed := FakeEd.new()
	ed.model = Node3D.new()
	ed.add_child(ed.model)
	tree.root.add_child(ed)
	var src := MeshInstance3D.new()
	src.name = "Engines_(1)"
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat: Material = MorpheasAdapters.material("hull:minoa")
	am.surface_set_material(0, mat)
	src.mesh = am
	src.set_meta(MECM.REF_META, true)
	src.position = Vector3(1, 2, 3)
	ed.model.add_child(src)
	var made: Array = MECM.adopt(ed, [src])
	check(made.size() == 1, "one object a surface (%d)" % made.size())
	await _wait(ed)
	for i in 30:
		await tree.process_frame
	var mi: MeshInstance3D = made[0] if not made.is_empty() else null
	if mi == null:
		ed.free()
		return
	var m: Mesh = mi.mesh
	check(m != null and m.get_surface_count() == 1, "drawn")
	var a2: Array = m.surface_get_arrays(0)
	var used: Material = mi.get_surface_override_material(0)
	check(used == mat, "the source's material (%s)" % used)
	if mat is ShaderMaterial and used is ShaderMaterial:
		check((used as ShaderMaterial).shader == (mat as ShaderMaterial).shader, "its shader - its culling, its glow")
	var n0 := (am.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if am.surface_get_arrays(0)[Mesh.ARRAY_INDEX] != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var n1 := (a2[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if a2[Mesh.ARRAY_INDEX] != null else (a2[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	check_eq(n1 / 3, n0 / 3, "the same triangles")
	check(a2[Mesh.ARRAY_COLOR] == am.surface_get_arrays(0)[Mesh.ARRAY_COLOR] and a2[Mesh.ARRAY_TEX_UV] == am.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV], "the same vertex colours and UVs (%d)" % (a2[Mesh.ARRAY_COLOR] as PackedColorArray).size() if a2[Mesh.ARRAY_COLOR] != null else 0)
	var p0: Vector3 = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)[0] + Vector3(1, 2, 3)
	check(((a2[Mesh.ARRAY_VERTEX] as PackedVector3Array)[0] + mi.position).distance_to(p0) < 1e-4, "where it stood")
	# edited: the mesher's shape, the source's material over it (no stand-in)
	var o: Dictionary = MECM.eco(mi)
	var P: PackedVector3Array = (o["p"] as PackedVector3Array).duplicate()
	P[0] += Vector3(0, 0.1, 0)
	MECM.set_eco(mi, MECM.with(o, {"p": P}))
	MECM.check(ed)
	await _wait(ed)
	for i in 30:
		await tree.process_frame
	check(mi.mesh != m and mi.material_override == mat, "edited: meshed from the cage, in the source's material")
	ed.free()


## Tab on a part its generator says how it made (a nacelle: lathes, boxes - meta asset_gen): a spline cage of that -
## rings of 8 on arcs, a 2 x 2 grid at each pole, 8-corner boxes - not a point a mesh vertex; close to the source,
## in its material and its colours.
func test_engine_cage_from_its_generator() -> void:
	var old: Dictionary = await _raw("ship")
	var sf: Dictionary = {}
	for s in old.get("surfaces", []):
		if str(s.get("part", "")).begins_with("engines#") and s.has("gen"):
			sf = s
			break
	check(not sf.is_empty(), "an engine with what it's made of")
	if sf.is_empty():
		return
	MECM.warm_table()
	var ed := FakeEd.new()
	ed.model = Node3D.new()
	ed.add_child(ed.model)
	tree.root.add_child(ed)
	var src := MeshInstance3D.new()
	src.name = "Engines_(1)"
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sf["arrays"])
	var mat: Material = MorpheasAdapters.material("hull:minoa")
	am.surface_set_material(0, mat)
	src.mesh = am
	src.set_meta(MECM.REF_META, true)
	src.set_meta("asset_gen", sf["gen"])
	ed.model.add_child(src)
	var made: Array = MECM.adopt(ed, [src])
	check(made.size() == 1, "one object (%d)" % made.size())
	await _wait(ed)
	for i in 30:
		await tree.process_frame
	var mi: MeshInstance3D = made[0] if not made.is_empty() else null
	if mi == null:
		ed.free()
		return
	var o: Dictionary = MECM.eco(mi)
	var n := (o["p"] as PackedVector3Array).size()
	var nv := (sf["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	check(n > 0 and n * 6 < nv, "a cage, not a point a vertex (%d points, the mesh %d vertices)" % [n, nv])
	var arcs := 0
	for e: Dictionary in (o["e"] as Dictionary).values():
		arcs += 1 if int(e["k"]) == ECO.ARC else 0
	check(arcs > 0 and bool(o["smooth"]), "round: its rings arcs, the object smooth (%d arcs)" % arcs)
	check(mi.mesh != null and mi.material_override == mat, "drawn from its cage in the source's material")
	if mi.mesh == null:
		ed.free()
		return
	var GC: GDScript = load("res://scripts/editor/morpheas/morpheas_gen_cage.gd")
	var placed := ArrayMesh.new()
	var a: Array = (sf["arrays"] as Array).duplicate()
	var sp: PackedVector3Array = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var inv := mi.transform.affine_inverse()
	for i in sp.size():
		sp[i] = inv * sp[i]
	a[Mesh.ARRAY_VERTEX] = sp
	placed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var dev: Dictionary = GC.deviation(mi.mesh, placed)
	check(float(dev["max"]) < 0.02, "close to the source (%.1f mm at most)" % (float(dev["max"]) * 1000.0))
	var cols := {}
	for c in am.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:   # (as a mesh keeps them: 8 bits a channel)
		cols[c] = true
	var got := {}
	var strange := 0
	for c in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
		got[c] = true
		strange += 0 if cols.has(c) else 1
	check(strange == 0, "only the source's colours (%d others)" % strange)
	check(got.size() == cols.size(), "every colour of it (%d of %d)" % [got.size(), cols.size()])
	ed.free()


## The whole ship made of its generator's cages (morpheas_cage.gd, ship_cage.gd): the references and older conversions
## out, its layers grouped under one top layer, each part named as its reference was, far fewer points than its mesh.
func test_ship_made_of_its_generator_cages() -> void:
	var MC: GDScript = load("res://scripts/editor/morpheas/morpheas_cage.gd")
	var dz: Dictionary = MC.design({"emp": "minoa", "params": {"size": "fighter", "design": "1"}})
	check(dz.has("ecm"), "a cage model")
	if not dz.has("ecm"):
		return
	var pts := 0
	var faces := 0
	for l: Dictionary in dz["ecm"]["layers"]:
		for o: Dictionary in l["objects"]:
			pts += (o["p"] as PackedVector3Array).size()
			faces += (o["f"] as PackedInt32Array).size() / 4
			check((o["fa"] as PackedColorArray).size() == (o["f"] as PackedInt32Array).size() / 4, "each face its zone's colour (%s)" % o["id"])
	var verts := 0
	for a: Array in (dz["split"] as Dictionary).values():
		verts += (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	check(pts > 0 and pts * 4 < verts, "far fewer points than its mesh's vertices (%d points, %d vertices)" % [pts, verts])
	MECM.warm_table()
	var ed := FakeEd.new()
	ed.model = Node3D.new()
	ed.add_child(ed.model)
	tree.root.add_child(ed)
	var gen := Node3D.new()
	ed.model.add_child(gen)
	var ref := MeshInstance3D.new()
	ref.name = "Engines_(1)"
	ref.mesh = BoxMesh.new()
	ref.set_meta("asset_part", "engines#1")
	ref.set_meta(MECM.REF_META, true)
	gen.add_child(ref)
	var made: Array = MC.replace(ed, dz["ecm"], "Minoan ships - Fighter")
	check(not made.is_empty(), "its objects in the scene")
	check(not is_instance_valid(ref) or ref.get_parent() == null, "the reference mesh taken out")
	var r := MECM.root_of(ed)
	var ids := {}
	var names := {}
	for ln in MECM.tree_layers(r):
		ids[str(MECM.info(ln).get("id", ""))] = true
		names[str(ln.name)] = true
	check(ids.has("asset") and not ids.has("converted"), "one top layer, no Converted (%s)" % [ids.keys()])
	check(names.has("Engines_(1)"), "a part named as its reference was")
	await _wait(ed)
	ed.free()
