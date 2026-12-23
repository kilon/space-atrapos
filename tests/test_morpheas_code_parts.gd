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
	var shown := _tris((eng[0] as MeshInstance3D).mesh)
	var made := MECM.adopt(ed, eng)
	# (the user, 2026-12-17: "One object that's procedural should always convert to 1 eCurve object")
	check(made.size() == 1 and _objects(root).filter(func(x): return not x.is_queued_for_deletion()).size() == 1, "Tab on the engine: one ECurve object (%d)" % made.size())
	check(str(MECM.eco(made[0]).get("name", "")) in [eng_name, "Engines (1)"], "named as the part (%s, %s)" % [str(MECM.eco(made[0]).get("name", "")), eng_name])
	check((MECM.eco(made[0])["mats"] as PackedStringArray).size() >= 2, "its materials kept, a face each (%s)" % str(MECM.eco(made[0])["mats"]))
	check(_plain(root).size() == n_plain - 1, "the other parts stay plain (%d of %d)" % [_plain(root).size(), n_plain])
	check(Recipes.is_empty(MECM.recipe_of(_er(root))), "converted, not edited: no recipe")
	# (the user, 2026-12-23: "Why when I'm going to edit mode, it goes high resolution?")
	var eo: Dictionary = MECM.eco(made[0]).duplicate()
	var now := _tris(load("res://scripts/world/ecurve/ec_mesher.gd").to_mesh(load("res://scripts/world/ecurve/ec_mesher.gd").mesh_object(eo, MECM._opts(eo)).get("surfaces", [])))
	check(now < shown * 2.5 and now > shown / 2.5, "Tab keeps the resolution (%d triangles shown, %d in Edit mode at level %d)" % [shown, now, int(eo.get("level", 2))])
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
	check(_objects(root).filter(func(x): return not x.is_queued_for_deletion()).size() == 1, "the hull, its glass and its wings: one ECurve object")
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


## A character opens in its parts too (the user, 2026-12-22: not one object): many skinned pieces on the one skeleton,
## Tab on one makes that one ECurves - over the very place the plain piece had - the rest stay plain; the game's own build merged as ever.
func test_a_character_in_parts() -> void:
	for id in ["char_skeleton", "char_player"]:
		var r := _build(id)
		check(r.get("node") is Node3D and not r.has("model"), "%s: opens plain" % id)
		var node: Node3D = r["node"]
		var pieces := node.find_children("*", "MeshInstance3D", true, false)
		check(pieces.size() > 40, "%s: in parts (%d)" % [id, pieces.size()])
		check(pieces.all(func(mi): return str(mi.get_meta("asset_part", "")).contains("#") and mi.skin != null and mi.mesh.get_surface_count() > 0), "%s: each a part, skinned" % id)
		var root := Node3D.new()
		root.add_child(node)
		check(r.get("code_model") is Dictionary, "%s: its cages kept for Tab (no second build)" % id)
		root.set_meta(MECM.CODE_MODEL, r["code_model"])
		var c := _ctx(id)
		c["id"] = id
		MECM.code_scene(root, c)
		var holder := Node3D.new()
		holder.add_child(root)
		var er := Node3D.new()
		er.set_meta(MECM.ROOT_META, {"format": "ecm", "v": ECM.V, "name": "", "guides": [], "rig": {}})
		holder.add_child(er)
		var ed := _ed(holder)
		var one: Array = _plain(root).filter(func(mi): return str(mi.get_meta("asset_part")) == "Head#Skull")
		check(one.size() == 1, "%s: a skull" % id)
		var box: AABB = (one[0] as MeshInstance3D).mesh.get_aabb()
		var made := MECM.adopt(ed, one)
		check(made.size() == 1, "%s: Tab on the skull: one ECurve object (%d)" % [id, made.size()])
		check(_plain(root).size() == pieces.size() - 1, "%s: the others stay plain (%d of %d)" % [id, _plain(root).size(), pieces.size()])
		if made.size() == 1:
			check(str(MECM.eco(made[0]).get("name", "")) == "Head Skull", "%s: named as the part (%s)" % [id, MECM.eco(made[0]).get("name", "")])
			var b2 := AABB((MECM.eco(made[0])["p"] as PackedVector3Array)[0], Vector3.ZERO)
			for p in MECM.eco(made[0])["p"]:
				b2 = b2.expand(p)
			check(b2.get_center().distance_to(box.get_center()) < box.size.length() * 0.1 and absf(b2.size.length() - box.size.length()) < box.size.length() * 0.2, "%s: where the skull was (%s, %s)" % [id, b2, box])
		if id == "char_player":   # (a joint: its pieces on two bones, each still on its own)
			var joint := MECM.adopt(ed, _plain(root).filter(func(mi): return str(mi.get_meta("asset_part")) == "Arm.L#Elbow"))
			check(joint.size() == 1 and Array(MECM.eco(joint[0]).get("bones", [])).size() >= 2, "the elbow: one object on both its bones")
		ed.free()
		holder.free()
	var game: Dictionary = load("res://scripts/world/models/android/build.gd").build("skeleton")
	var inst := (game["scene"] as PackedScene).instantiate()
	check(inst.find_children("*", "MeshInstance3D", true, false).all(func(mi): return str(mi.name) in ["Body", "Detail"]), "the game's own: merged as before")
	inst.free()


static func _tris(m: Mesh) -> int:
	var n := 0
	for i in m.get_surface_count():
		var ar := m.surface_get_arrays(i)
		n += (PackedInt32Array(ar[Mesh.ARRAY_INDEX]).size() if ar[Mesh.ARRAY_INDEX] != null else PackedVector3Array(ar[Mesh.ARRAY_VERTEX]).size()) / 3
	return n
