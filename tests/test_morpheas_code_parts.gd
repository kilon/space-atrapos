extends TestCase
## An asset opens in Morpheas as its code makes it - no ECurve objects (the user, 2026-12-17: "the conversion happens
## only when a specific object of that asset enters edit mode ... only that object, not the entire asset"): plain parts
## in the layer "Made by code"; Tab on one (morpheas_ecm.gd adopt_code) makes that part's ECurve objects from the code's
## own cages, the rest stay plain; the recipe counts only what was converted; a rebuild puts your edited parts back alone.

const MECM := preload("res://scripts/editor/morpheas/morpheas_ecm.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")


func setup() -> void:
	load("res://scripts/world/ecurve/ec_edited.gd").call("set_all", false)
	Engine.remove_meta("morpheas_auto_cage")


func _ctx(id: String) -> Dictionary:
	var a := MorpheasAdapters.find(MorpheasAdapters.all(), id)
	return {"seed": 7, "emp": str((a["empires"] as Array)[0]) if not (a["empires"] as Array).is_empty() else "", "params": MorpheasAdapters.defaults(a)}


func _build(id: String) -> Dictionary:
	var a := MorpheasAdapters.find(MorpheasAdapters.all(), id)
	var r: Variant = (a["build"] as Callable).call(load(str(a["source"])), _ctx(id))
	return r if r is Dictionary else {}


## A scene as Morpheas makes it from a plain build: the collection (a MeshInstance3D a surface, its part) made "Made by
## code", beside the model root Tab fills - [holder, collection, model root].
func _scene(id: String, res: Dictionary) -> Node3D:
	var root := Node3D.new()
	for sf: Dictionary in res.get("surfaces", []):
		var mi := MeshInstance3D.new()
		mi.mesh = sf["mesh"] if sf.get("mesh") is Mesh else null
		if mi.mesh == null and sf.get("arrays") is Array:
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sf["arrays"])
			mi.mesh = m
		mi.set_meta("asset_part", str(sf.get("part", "")))
		root.add_child(mi)
	if res.get("code_model") is Dictionary:
		root.set_meta(MECM.CODE_MODEL, res["code_model"])
	var c := _ctx(id)
	c["id"] = id
	MECM.code_scene(root, c)
	var holder := Node3D.new()
	holder.add_child(root)
	var er := Node3D.new()
	er.name = "ECM"
	er.set_meta(MECM.ROOT_META, {"format": "ecm", "v": ECM.V, "name": "", "guides": [], "rig": {}})
	holder.add_child(er)
	return holder


func _coll(h: Node3D) -> Node3D:
	return h.get_child(0)


func _er(h: Node3D) -> Node3D:
	return h.get_child(1)


func _objects(h: Node3D) -> Array:
	var out: Array = []
	for ln in MECM.tree_layers(_er(h)):
		out.append_array(MECM.objects(ln))
	return out


func _plain(root: Node3D) -> Array:
	return root.find_children("*", "MeshInstance3D", true, false).filter(func(mi): return MECM.is_reference(mi))


func test_opens_plain() -> void:
	for id in ["ship", "mammoth", "town"]:   # (a look written as cages - the crate: test_cage_coded_look_plain)
		var r := _build(id)
		check(not r.has("model"), "%s: no ECurve model when opened (%s)" % [id, str(r.keys())])
		check((r.get("surfaces", []) as Array).size() > 3, "%s: the code's parts (%d)" % [id, (r.get("surfaces", []) as Array).size()])


func test_tab_converts_one_part() -> void:
	var r := _build("ship")
	var root := _scene("ship", r)
	var ed := _ed(root)
	var n_plain := _plain(root).size()
	check(_objects(root).is_empty(), "no ECurve objects before Tab")
	var eng: Array = _plain(root).filter(func(mi): return str(mi.get_meta("asset_part")) == "engines#1")
	check(eng.size() == 1, "a plain engine part")
	var eng_name := str(eng[0].name)
	var made := MECM.adopt(ed, eng)
	# (the user, 2026-12-17: "One object that's procedural should always convert to 1 eCurve object")
	check(made.size() == 1 and _objects(root).filter(func(x): return not x.is_queued_for_deletion()).size() == 1, "Tab on the engine: one ECurve object (%d)" % made.size())
	check(str(MECM.eco(made[0]).get("name", "")) == eng_name, "named as the part (%s)" % str(MECM.eco(made[0]).get("name", "")))
	check((MECM.eco(made[0])["mats"] as PackedStringArray).size() >= 2, "its materials kept, a face each (%s)" % str(MECM.eco(made[0])["mats"]))
	check(_plain(root).size() == n_plain - 1, "the other parts stay plain (%d of %d)" % [_plain(root).size(), n_plain])
	check(Recipes.is_empty(MECM.recipe_of(_er(root))), "converted, not edited: no recipe")
	# an edit: the engine moved
	var mi: MeshInstance3D = made[0]
	mi.position += Vector3(0, 1, 0)
	var rec := MECM.recipe_of(_er(root))
	var ov: Dictionary = rec.get("overrides", {})
	check(ov.has(str(MECM.eco(mi)["id"])) and ov.keys().all(func(k): return str(k).begins_with("engines#1") or ECM.find(MECM.code_model(_coll(root)), str(k)).get("object", {}).get("part", "") == "engines#1"), "only the engine in the recipe (%s)" % str(ov.keys()))
	# a rebuild (a knob turned): plain again, the engine alone made ECurves again with the edit
	var root2 := _scene("ship", _build("ship"))
	MECM.readopt(_er(root2), _coll(root2), rec)
	var objs := _objects(root2).filter(func(x): return not x.is_queued_for_deletion())
	check(objs.size() == 1, "after a rebuild: only the edited part is ECurves, one object (%d)" % objs.size())
	check(_plain(root2).size() == n_plain - 1, "the rest plain")
	check(MECM.recipe_of(_er(root2)).get("overrides", {}) == ov, "the edit kept")
	ed.free()
	root.free()
	root2.free()


func test_cage_coded_look_plain() -> void:
	var a := MorpheasAdapters.find(MorpheasAdapters.all(), "ec_crate")
	var r: Variant = (a["build"] as Callable).call(load(str(a["source"])), _ctx("ec_crate"))
	check(r is Dictionary and (r as Dictionary).get("model") is Dictionary, "the crate's code gives cages")
	MECM.plain_of_model(r, "minoa", "ec_crate", "Crate")
	check(not r.has("model") and r.get("code_model") is Dictionary, "shown plain, its cages kept for Tab")
	check((r.get("surfaces", []) as Array).size() > 0 and (r["surfaces"] as Array).all(func(s): return str(s["part"]).begins_with("ec")), "a plain part an object (%d)" % (r.get("surfaces", []) as Array).size())
	var root := _scene("ec_crate", r)
	var one: Array = [_plain(root)[0]]
	var made := MECM.adopt_code(_er(root), one)
	check(made.size() >= 1, "Tab: that object's ECurve object (%d)" % made.size())
	check(_plain(root).size() == (r["surfaces"] as Array).size() - 1 or _plain(root).size() < (r["surfaces"] as Array).size(), "the rest plain")
	root.free()


## A stand-in for the editor (what adopt / revert_unused read of it: its model, its undo steps).
func _ed(holder: Node3D) -> Node:
	var s := GDScript.new()
	s.source_code = "extends Node\nvar model\nvar _undo: Array = []\nvar _redo: Array = []\n"
	s.reload()
	var ed: Node = s.new()
	ed.model = holder
	return ed


## Tab, nothing changed, back to Object mode: the part's ECurve objects deleted and its plain pieces back (the user,
## 2026-12-17: "Only store e-curves that have modified the mesh"); changed: kept.
func test_unchanged_tab_reverts() -> void:
	var root := _scene("ship", _build("ship"))
	var ed := _ed(root)
	var n_plain := _plain(root).size()
	var hull: Array = _plain(root).filter(func(mi): return str(mi.get_meta("asset_part")) == "hull")
	var made := MECM.adopt(ed, hull)
	check(not made.is_empty() and _plain(root).size() == n_plain - 1, "Tab: the hull made ECurves (%d), its plain piece set aside" % made.size())
	var back := MECM.revert_unused(ed)
	check(back.size() == 1 and _plain(root).size() == n_plain, "back to Object mode unchanged: the plain hull back (%d of %d)" % [_plain(root).size(), n_plain])
	check(_objects(root).all(func(x): return x.is_queued_for_deletion()), "its ECurve objects deleted")
	check((_er(root).get_meta(MECM.CONVERTED, {}) as Dictionary).is_empty(), "nothing counted as converted")
	# again, this time edited: kept
	hull = _plain(root).filter(func(mi): return str(mi.get_meta("asset_part")) == "hull")
	made = MECM.adopt(ed, hull)
	(made[0] as Node3D).position += Vector3(0, 1, 0)
	check(MECM.revert_unused(ed).is_empty(), "edited: nothing put back")
	check(_plain(root).size() == n_plain - 1 and made.all(func(x): return is_instance_valid(x) and not x.is_queued_for_deletion()), "the edited part stays ECurves")
	check((MECM.recipe_of(_er(root)).get("overrides", {}) as Dictionary).has(str(MECM.eco(made[0])["id"])), "and its edit is the recipe")
	ed.free()
	root.free()


## Convert back to procedural mesh: an edited part's ECurve object dropped, its plain piece back, nothing in the recipe.
func test_convert_back_to_code() -> void:
	var root := _scene("ship", _build("ship"))
	var ed := _ed(root)
	var n_plain := _plain(root).size()
	var eng: Array = _plain(root).filter(func(mi): return str(mi.get_meta("asset_part")) == "engines#0")
	var made := MECM.adopt(ed, eng)
	(made[0] as Node3D).position += Vector3(0, 0.5, 0)
	MECM.revert_unused(ed)
	check(is_instance_valid(made[0]) and (made[0] as Node).get_parent() != null, "edited: still ECurves after Object mode")
	check(MECM.is_code_twin(made[0]), "a code part converted")
	check(MECM.to_code(ed, made) == 1, "converted back: one part")
	check(_plain(root).size() == n_plain, "its plain piece back (%d of %d)" % [_plain(root).size(), n_plain])
	check(_objects(root).is_empty(), "no ECurve object left")
	check(Recipes.is_empty(MECM.recipe_of(_er(root))), "and no edit kept")
	for x in made:
		if is_instance_valid(x) and x.get_parent() == null:
			x.free()
	ed.free()
	root.free()
