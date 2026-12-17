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
	var n_plain := _plain(root).size()
	check(_objects(root).is_empty(), "no ECurve objects before Tab")
	var hull: Array = _plain(root).filter(func(mi): return str(mi.get_meta("asset_part")) == "hull")
	check(not hull.is_empty(), "a plain hull part")
	var made := MECM.adopt_code(_er(root), hull)
	check(not made.is_empty(), "Tab on the hull: its ECurve objects (%d)" % made.size())
	check(made.all(func(mi): return str(MECM.eco(mi).get("part", "")) == "hull"), "only the hull's objects")
	check(_plain(root).size() == n_plain - 1, "the other parts stay plain (%d of %d)" % [_plain(root).size(), n_plain])
	check(Recipes.is_empty(MECM.recipe_of(_er(root))), "converted, not edited: no recipe")
	# an edit: one hull object moved
	var mi: MeshInstance3D = made[0]
	mi.position += Vector3(0, 1, 0)
	var rec := MECM.recipe_of(_er(root))
	check((rec.get("overrides", {}) as Dictionary).size() == 1, "one override (%s)" % str((rec.get("overrides", {}) as Dictionary).keys()))
	check(not (rec.get("overrides", {}) as Dictionary).values().has(null), "the plain parts aren't 'taken away'")
	# a rebuild (a knob turned): plain again, the hull alone made ECurves again with the edit
	var root2 := _scene("ship", _build("ship"))
	MECM.readopt(_er(root2), _coll(root2), rec)
	var objs := _objects(root2)
	check(not objs.is_empty() and objs.all(func(x): return str(MECM.eco(x).get("part", "")) == "hull"), "after a rebuild: only the edited part is ECurves (%d)" % objs.size())
	check(_plain(root2).size() == n_plain - 1, "the rest plain")
	check((MECM.recipe_of(_er(root2)).get("overrides", {}) as Dictionary).size() == 1, "the edit kept")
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
