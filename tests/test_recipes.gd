extends TestCase
## Morpheas's recipes (Recipes): since 2026-12-10 format 2 (overrides of a look's ECurve objects, states, levels,
## materials, layers, weights - kept beside the model, <model>.recipe.json; format 1 dropped); a recipe registered for a
## generator; a reroll keeping what was changed.

const SCENE := "res://scenes/editor/morpheas.tscn"



## (The game builds plain meshes; Morpheas, ECurve cages - ec_edited.gd: on, as Morpheas does when it opens.)
func setup() -> void:
	load("res://scripts/world/ecurve/ec_edited.gd").call("set_all", true)

func teardown() -> void:
	Recipes.use_registry(Recipes.LAYERS_REGISTRY)
	EditTarget.mod_id = ""
	MorpheasDebug.cancel_build()
	MorpheasDebug.end()
	MorpheasDebug.clear_breakpoints()


func _wait(cond: Callable, frames := 600) -> bool:
	for i in frames:
		if cond.call():
			return true
		await tree.process_frame
	return cond.call()


## Recipes format 2 (since 2026-12-10, the quad-only ECurves): written beside the model and read back the same;
## format 1's records dropped (test_ec_model covers what applying one does).
func test_recipe_file_round_trip() -> void:
	var ECO := preload("res://scripts/world/ecurve/ec_object.gd")
	var o := ECO.make("hull/skin")
	for q in [Vector3.ZERO, Vector3(0, 0, 1), Vector3(1, 0, 1), Vector3(1, 0, 0)]:
		ECO.add_point(o, q)
	ECO.add_face(o, 0, 1, 2, 3)
	var r := Recipes.normalized({"asset": "ship", "overrides": {"hull/skin": o, "hull/fin": null}, "states": {"hull/skin": 1}, "levels": {"hull/skin": 3},
		"mats": {"hull/skin": {"0": "empire.gold"}}, "layers": {"body": {"visible": false, "order": 2}}, "weights": {"part:wings": 0.5}})
	var dir := "user://recipe_test"
	DirAccess.make_dir_recursive_absolute(dir)
	var f := dir + "/a.glb"
	check(Recipes.write(f, r) == OK and FileAccess.file_exists(f + Recipes.SUFFIX), "written beside the model")
	var back := Recipes.read(f, f)
	check(int(back.get("format", 0)) == 2 and str(back.get("asset", "")) == "ship", "read back: format 2, its asset")
	check(back.get("overrides", {}).get("hull/skin") == o and back["overrides"].has("hull/fin") and back["overrides"]["hull/fin"] == null, "an override whole, a deletion")
	check(int(back["states"]["hull/skin"]) == 1 and int(back["levels"]["hull/skin"]) == 3 and str(back["mats"]["hull/skin"][0]) == "empire.gold", "state, level, material slot")
	check(not bool(back["layers"]["body"]["visible"]) and int(back["layers"]["body"]["order"]) == 2 and float(back["weights"]["part:wings"]) == 0.5, "the layers' record, a weight")
	var old := FileAccess.open(f + Recipes.SUFFIX, FileAccess.WRITE)
	old.store_string(JSON.stringify({"format": 1, "base": {"kind": "code", "adapter": "ship"}, "steps": [{"kind": "layer"}], "layer": {"taken": ["Glass"]}}))
	old.close()
	check(Recipes.read(f, f).is_empty(), "a format-1 recipe: dropped")
	check(Recipes.write(f, {}) == OK and not FileAccess.file_exists(f + Recipes.SUFFIX), "an empty recipe: the file removed")


## A format-2 recipe registered for the ships (data/assets.json, "layer_for"): found for its asset (for_asset - ec_build
## applies it to the look's ECurve model); the game's surface generators untouched by it (no surface-level layers).
func test_recipe_registered_for_a_generator() -> void:
	var dir := "user://recipe_test"
	DirAccess.make_dir_recursive_absolute(dir)
	var model := dir + "/layer.glb"
	check(Recipes.write(model, Recipes.normalized({"asset": "ship", "states": {"hull/skin": 1}})) == OK, "a recipe written")
	var reg := dir + "/assets.json"
	var fa := FileAccess.open(reg, FileAccess.WRITE)
	fa.store_string(JSON.stringify({"assets": [{"id": "test_layer", "label": "Ships", "recipe": model, "layer_for": "ship"}]}))
	fa.close()
	var plain: Array = EmpireHulls.build("sparta", true, 1)
	Recipes.use_registry(reg)
	check(int(Recipes.for_asset("ship").get("states", {}).get("hull/skin", 0)) == 1 and Recipes.for_asset("rock").is_empty(), "found for the ships, not the rocks")
	check(hash(EmpireHulls.build("sparta", true, 1)[0][Mesh.ARRAY_VERTEX]) == hash(plain[0][Mesh.ARRAY_VERTEX]), "the hull as before")
	Recipes.use_registry(Recipes.LAYERS_REGISTRY)


func _open() -> Control:
	Engine.set_meta("morpheas_auto_cage", false)   # (the generated parts kept: the ship's cages tested in test_ship_opens_as_cages)
	var m: Control = load(SCENE).instantiate()
	tree.root.add_child(m)
	return m


## Built.
func _settled(m: Control, frames := 900) -> bool:
	return await _wait(func(): return m._task < 0 and not m._want and not m.view.busy() and not m.view.parts.is_empty(), frames)


## A reroll (another seed) of a ported look (the store crate): the recipe - format 2 - put on the new build: each
## generated object's override (moved, its state, its level, hidden), your own layer and object, the layers' weights.
func test_reroll_keeps_the_layer() -> void:
	var MECM: GDScript = load("res://scripts/editor/morpheas/morpheas_ecm.gd")
	var m := _open()
	check(await _settled(m), "built")
	m.select("ec_crate")
	var ready := func():
		_tab_all(m)
		return m._task < 0 and not m._want and MECM.root_of(m.model.ed) != null and not MECM.busy(m.model.ed)
	check(await _wait(ready, 900), "the crate built")
	var ed: Control = m.model.ed
	var by_id := func(id: String) -> Node3D:
		for q in MECM.tree_layers(MECM.root_of(ed)):
			if str(MECM.info(q).get("id", "")) == id:
				return q
		return null
	var body: Node3D = by_id.call("body")
	var lid: Node3D = by_id.call("part:lid")
	var objs: Array = MECM.unit_objects(body)   # (with its sub-layers' - posts and roundels grouped by kind)
	var named := func(n: String) -> MeshInstance3D: return objs.filter(func(q): return str(MECM.eco(q).get("name", "")).begins_with(n)).front()
	var shell: MeshInstance3D = named.call("shell")
	var post: MeshInstance3D = named.call("post")
	var roundel: MeshInstance3D = named.call("roundel")
	check(MECM.sublayers(body).size() >= 2, "the body's posts and roundels in sub-layers of their own")
	var sid := str(MECM.eco(shell)["id"])
	var pid := str(MECM.eco(post)["id"])
	var rid := str(MECM.eco(roundel)["id"])
	post.position.y += 0.5
	MECM.set_eco(roundel, MECM.with(MECM.eco(roundel), {"state": 2}))
	MECM.set_eco(shell, MECM.with(MECM.eco(shell), {"level": 3, "hidden": true}))
	MECM.set_layer_info(lid, {"weight": 0.4})
	var mine: Node3D = MECM.add_layer(MECM.root_of(ed), load("res://scripts/world/ecurve/ec_model.gd").layer("layer#1", "Mine"))
	var box: Dictionary = (MECM.eco(objs[2]) as Dictionary).duplicate(true)
	box["id"] = "mine/box"
	box["gen"] = ""
	MECM.add_object(mine, box)
	var post_y: float = post.position.y
	m.reroll()
	check(await _wait(func(): return m._want or m._task >= 0, 120), "rerolling")
	check(await _wait(ready, 900), "rerolled")
	await tree.process_frame
	var r: Node3D = MECM.root_of(ed)
	var ecm: Dictionary = MECM.to_ecm(r)
	var EM: GDScript = load("res://scripts/world/ecurve/ec_model.gd")
	var f := func(id: String) -> Dictionary: return (EM.find(ecm, id) as Dictionary).get("object", {})
	check(not MECM.unit_objects(by_id.call("body")).has(post), "a new build (new nodes)")
	check(absf(((f.call(pid) as Dictionary).get("xf", Transform3D()) as Transform3D).origin.y - post_y) < 0.001, "the post moved as much again")
	check(int((f.call(rid) as Dictionary).get("state", 0)) == 2, "the roundel negative again")
	check(int((f.call(sid) as Dictionary).get("level", 0)) == 3 and bool((f.call(sid) as Dictionary).get("hidden", false)), "the shell's level and its eye kept")
	check(not (f.call("mine/box") as Dictionary).is_empty() and str((f.call("mine/box") as Dictionary).get("gen", "x")) == "", "your object in your layer kept")
	check(is_equal_approx(float(MECM.info(by_id.call("part:lid")).get("weight", 1.0)), 0.4), "the lid's weight kept")
	ed.dirty = false
	m.free()


## (an asset opens as its code makes it since 2026-12-17) Every plain part made ECurve objects - Tab on all of it.
func _tab_all(m: Control) -> void:
	var MECM: GDScript = load("res://scripts/editor/morpheas/morpheas_ecm.gd")
	if m._task >= 0 or m._want or m.view.busy() or not m.view.placed():
		return
	var refs: Array = m.view.root.find_children("*", "MeshInstance3D", true, false).filter(func(q): return MECM.is_reference(q))
	if not refs.is_empty():
		MECM.adopt(m.model.ed, refs)
