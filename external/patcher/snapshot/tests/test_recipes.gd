extends TestCase
## Morpheas's recipes (Recipes, MorpheasGuides, the modifiers in scripts/world/assets/modifiers/): an asset's
## stack of steps - a base (a generator's code, or an ECurve model), your ECurves layer, code modifiers - kept
## beside its model (<model>.recipe.json), rebuilt when it's opened again and in the game; curve guides given
## to generators and modifiers; generator layers applied where the game builds a generator - and with none
## registered, every generator's output exactly as before.

const SCENE := "res://scenes/editor/morpheas.tscn"
const SCATTER := "res://scripts/world/assets/modifiers/scatter_studs.gd"
const BEND := "res://scripts/world/assets/modifiers/bend_along.gd"
## Every ship design ("<empire>|<big>|<variant>"): built with no guide and no layer, the very same ship every time.
const DESIGNS := ["athens|0|0", "athens|1|1", "cyclades|0|1", "cyclades|1|0", "ionia|0|0", "ionia|1|1", "minoa|0|1", "minoa|1|0", "mycenae|0|0", "mycenae|1|1",
	"pirates|0|1", "pirates|1|0", "sparta|0|0", "sparta|1|1", "|0|1", "|1|0"]

var _mod := ""


func teardown() -> void:
	Recipes.use_registry(Recipes.LAYERS_REGISTRY)
	EditTarget.mod_id = ""
	if _mod != "":
		Mods.remove(_mod)
		_mod = ""
	MorpheasDebug.cancel_build()
	MorpheasDebug.end()
	MorpheasDebug.clear_breakpoints()


func _wait(cond: Callable, frames := 600) -> bool:
	for i in frames:
		if cond.call():
			return true
		await tree.process_frame
	return cond.call()


## A straight guide `name` from a to b.
static func _line(name: String, pts: Array, n := Vector3.UP) -> Dictionary:
	var c := {"kind": "line", "ctrl": PackedVector3Array(pts), "closed": false, "n": n, "name": name}
	return {name: MorpheasGuides.of_curve(c, func(cc): return (cc["ctrl"] as PackedVector3Array).duplicate())}


func _ship_parts(emp := "athens", v := 0) -> Array:
	var b: Array = EmpireHulls.build(emp, false, v)
	return Recipes.parts_of([{"arrays": b[0], "name": "Hull", "material": "hull:" + emp}, {"arrays": b[1], "name": "Glass", "material": "glass"}])


# --- No guide, no layer: the game's generators as they were ---------------------------------------

func test_no_guide_no_layer_is_identical() -> void:
	check(not Recipes.has_layers("ship") and not Recipes.has_layers("rock") and not Recipes.has_layers("loot"), "no layers registered in the game")
	var bad: Array = []
	var plain := {}
	for k in DESIGNS:
		var e: Array = str(k).split("|")
		var b: Array = EmpireHulls.build(e[0], e[1] == "1", int(e[2]))
		plain[k] = hash(b[0][Mesh.ARRAY_VERTEX])
		MorpheasGuides.begin({})   # (guides on offer, none of them its outline: nothing changes)
		var g: Array = EmpireHulls.build(e[0], e[1] == "1", int(e[2]))
		MorpheasGuides.end()
		if hash(g[0][Mesh.ARRAY_VERTEX]) != int(plain[k]):
			bad.append(k)
	check(bad.is_empty(), "every empire's hull the same with no guide given (%s)" % str(bad))
	var b2: Array = EmpireHulls.build("sparta", true, 1)
	check(EmpireHulls._layered(b2, "sparta", true, 1) == b2, "no ship layer: the design passes untouched")
	var r0: Array = CosmosRocks._rock_mesh(5)
	var r1: Array = CosmosRocks.rock_mesh(5)
	check((r0[0] as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] == (r1[0] as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX], "no rock layer: the same rock")
	var arr: Array = LootLook.build()["arrays"]
	check(Recipes.apply_merged("loot", arr, 0) == arr, "no loot layer: the pouch as built")
	MorpheasGuides.begin({})
	var b3: Array = EmpireHulls.build("athens", false, 0)
	check(MorpheasGuides.end() == ["outline"] and hash(b3[0][Mesh.ARRAY_VERTEX]) == int(plain["athens|0|0"]), "a build with guides but no \"outline\": the same hull (it asked for one)")


# --- Guides ---------------------------------------------------------------------------------------

func test_guide_drives_a_generator() -> void:
	var g := _line("outline", [Vector3(0, 0, -13), Vector3(3, 0, -6), Vector3(5.5, 0, 4), Vector3(2.5, 0, 11)])
	MorpheasGuides.begin(g)
	var b: Array = EmpireHulls.build("athens", false, 0)
	var asked := MorpheasGuides.end()
	check("outline" in asked, "the ships ask for their outline")
	check(hash(b[0][Mesh.ARRAY_VERTEX]) != hash(EmpireHulls.build("athens", false, 0)[0][Mesh.ARRAY_VERTEX]), "the outline reshapes the hull")
	var wide := 0.0
	for v: Vector3 in b[0][Mesh.ARRAY_VERTEX]:
		if absf(v.z - 2.6) < 0.4:
			wide = maxf(wide, absf(v.x))
	check(wide > 3.0, "about as wide as drawn amidships (%.2f m)" % wide)
	check(MorpheasGuides.curve("outline").is_empty(), "the guides were the build's only: none after it")
	# the guide in the recipe file: written and read back as points
	var j := MorpheasGuides.to_json(g)
	var back := MorpheasGuides.from_json(JSON.parse_string(JSON.stringify(j)))
	check((back["outline"]["points"] as PackedVector3Array).size() == 4 and absf(float(back["outline"]["length"]) - float(g["outline"]["length"])) < 0.01, "kept and read back")


func test_guide_drives_a_modifier() -> void:
	var parts := _ship_parts()
	var sc: Script = load(SCATTER)
	var g := _line("studs", [Vector3(-1, 1, -5), Vector3(1, 1, 5)])
	var r := Recipes.modify(sc, parts, 3, {"over": "guide", "count": 12}, g)
	check(str(r[1]) == "" and (r[0] as Array).size() == 3, "studs along the guide: a part added (%s)" % str(r[1]))
	var studs: Dictionary = r[0][2]
	var vs: PackedVector3Array = studs["arrays"][Mesh.ARRAY_VERTEX]
	var aabb := AABB(vs[0], Vector3.ZERO)
	for v in vs:
		aabb = aabb.expand(v)
	check(aabb.position.z > -5.5 and aabb.end.z < 5.5 and aabb.position.y > 0.8, "on the guide (%s)" % str(aabb))
	check(str(studs["material"]) == "hull:athens", "in the hull's own look")
	check(parts.size() == 2 and (parts[0]["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > 0, "the parts given untouched")
	var none := Recipes.modify(sc, parts, 3, {"over": "guide", "guide": "nope"}, g)
	check((none[0] as Array).size() == 2, "no such guide: nothing scattered")
	var surf := Recipes.modify(sc, parts, 3, {"over": "surface", "count": 30, "sides": 6}, {})
	check((surf[0] as Array).size() == 3 and (surf[0][2]["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == 30 * (3 * 6 * 2 + 6) * 3, "30 studs over the surface, quads and a cap each")
	var surf2 := Recipes.modify(sc, parts, 3, {"over": "surface", "count": 30, "sides": 6}, {})
	check(surf2[0][2]["arrays"][Mesh.ARRAY_VERTEX] == surf[0][2]["arrays"][Mesh.ARRAY_VERTEX], "the same seed, the same studs")
	# bend: a straight spine end to end changes nothing; a curved one bends; no guide, an arc
	var bd: Script = load(BEND)
	var lo := INF
	var hi := -INF
	for p in parts:
		for v: Vector3 in p["arrays"][Mesh.ARRAY_VERTEX]:
			lo = minf(lo, v.z)
			hi = maxf(hi, v.z)
	var straight := Recipes.modify(bd, parts, 1, {}, _line("spine", [Vector3(0, 0, lo), Vector3(0, 0, hi)]))
	var most := 0.0
	var a0: PackedVector3Array = parts[0]["arrays"][Mesh.ARRAY_VERTEX]
	var a1: PackedVector3Array = straight[0][0]["arrays"][Mesh.ARRAY_VERTEX]
	for i in a0.size():
		most = maxf(most, a0[i].distance_to(a1[i]))
	check(most < 0.001, "a straight spine along it: unchanged (%.5f)" % most)
	var curved := Recipes.modify(bd, parts, 1, {}, _line("spine", [Vector3(0, 0, lo), Vector3(0, 3, 0), Vector3(0, 0, hi)]))
	var top := -INF
	for v: Vector3 in curved[0][0]["arrays"][Mesh.ARRAY_VERTEX]:
		top = maxf(top, v.y)
	check(top > 2.0, "a bent spine bends it (its top %.2f)" % top)
	var arc := Recipes.modify(bd, parts, 1, {"bend": 90.0, "taper": 0.5}, {})
	check(arc[0][0]["arrays"][Mesh.ARRAY_VERTEX] != a0, "no guide: bent round an arc, tapered")


# --- The recipe file, and a recipe built in the game --------------------------------------------

func test_recipe_file_round_trip() -> void:
	var r := Recipes.normalized({"base": {"kind": "code", "adapter": "ship", "seed": 4, "emp": "athens", "params": {"size": "small", "tint": Color(1, 0, 0)}},
		"steps": [{"kind": "layer"}, {"kind": "code", "script": SCATTER, "params": {"count": 7}, "on": false}],
		"layer": {"taken": ["Glass"], "hidden": [], "moved": {"Hull": Transform3D(Basis(), Vector3(0, 2, 0))}, "materials": [], "keys": {}},
		"guides": _line("studs", [Vector3.ZERO, Vector3(0, 0, 4)]), "layer_for": "ship"})
	var dir := "user://recipe_test"
	DirAccess.make_dir_recursive_absolute(dir)
	var f := dir + "/a.glb"
	check(Recipes.write(f, r) == OK and FileAccess.file_exists(f + Recipes.SUFFIX), "written beside the model")
	var back := Recipes.read(f, f)
	check(back["base"]["params"]["tint"] == Color(1, 0, 0) and int(back["base"]["seed"]) == 4, "the base's knobs back as values")
	check((back["steps"] as Array).size() == 2 and not bool(back["steps"][1]["on"]) and int(back["steps"][1]["params"]["count"]) == 7 and bool(back["steps"][0]["on"]), "the steps, their toggles and knobs")
	check((back["layer"]["moved"]["Hull"] as Transform3D).origin.is_equal_approx(Vector3(0, 2, 0)), "a move back as a transform")
	check((back["guides"]["studs"]["points"] as PackedVector3Array).size() == 2 and str(back["layer_for"]) == "ship", "the guides, the generator it's a layer of")
	check(Recipes.write(f, {}) == OK and not FileAccess.file_exists(f + Recipes.SUFFIX), "an empty recipe: the file removed")


func test_part_matching_across_rerolls() -> void:
	var keys := {"Wing": Recipes.key_of("Wing", 1, "hull:athens"), "Wing_3": Recipes.key_of("Wing_3", 1, "hull:athens"),
		"Fin": Recipes.key_of("Fin", 4, "glass"), "Mast": Recipes.key_of("Mast", 2, "hull:athens")}
	var now := []
	for e in [["Wing", 1, "hull:athens"], ["Wing_2", 1, "hull:athens"], ["Tail", 4, "glass"], ["Spar", 7, "metal"]]:
		now.append({"path": e[0], "key": Recipes.key_of(e[0], e[1], e[2])})
	var m := Recipes.match_paths(keys, now)
	check(m.get("Wing", "") == "Wing", "the same name and place: itself")
	check(not m.has("Wing_3"), "a third wing in a build that has two: none (not another wing)")
	check(m.get("Fin", "") == "Tail", "renamed by the code: the same surface of the same material")
	check(not m.has("Mast"), "gone with nothing like it: not matched (kept for a later build)")
	# applied: hidden / moved / taken by the matches
	var parts := Recipes.parts_of([{"arrays": _tri(), "name": "Wing", "material": "hull:athens"}, {"arrays": _tri(), "name": "Wing", "material": "hull:athens"},
		{"arrays": _tri(), "name": "Tail", "material": "glass"}])
	var r := Recipes.apply_layer(parts, {"hidden": ["Wing_2"], "taken": [], "moved": {"Fin": Transform3D(Basis(), Vector3(0, 0, 9))}, "materials": [],
		"keys": {"Fin": Recipes.key_of("Fin", 2, "glass")}}, {}, [{"arrays": _tri(), "name": "Mine", "material": "plain"}])
	var names: Array = (r["parts"] as Array).map(func(p): return str(p.get("path", p.get("name", ""))))
	check(names == ["Wing", "Tail", "Mine"], "the hidden one left out, yours added (%s)" % str(names))
	check(((r["parts"][1] as Dictionary)["xform"] as Transform3D).origin.z == 9.0, "the move on the renamed part")


## A generated part's modifier stack in the recipe (live: worked out on each build's own part): the record through the
## file and back, then applied as the game does - on this thread and on a worker (its solver's roots made there).
func test_live_modifiers_in_the_layer() -> void:
	var box := BoxMesh.new()
	var arrays := box.get_mesh_arrays()
	arrays[Mesh.ARRAY_TANGENT] = null
	var parts := Recipes.parts_of([{"arrays": arrays, "name": "Hull", "material": "hull:minoa"}])
	var ball := ArrayMesh.new()
	ball.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, SphereMesh.new().get_mesh_arrays())
	var at := Transform3D(Basis(), Vector3(0.5, 0.5, 0.5))
	var layer := {"taken": [], "hidden": [], "moved": {}, "materials": [], "keys": {"Hull": Recipes.key_of("Hull", 0, "hull:minoa")},
		"mods": {"Hull": [{"type": "boolean", "name": "Boolean", "on": true, "op": "difference", "object": "Ball", "xf": at}]}}
	var back := Recipes.normalized(JSON.parse_string(JSON.stringify(Recipes.to_json({"base": {}, "steps": [], "layer": layer}))))
	var st: Array = back["layer"]["mods"].get("Hull", [])
	check(st.size() == 1 and st[0].get("xf") is Transform3D and (st[0]["xf"] as Transform3D).is_equal_approx(at), "the stack through the file, its operand's place a transform again")
	var r := Recipes.apply_layer(parts, back["layer"], {}, [], {"Ball": ball})
	check(r["errors"].is_empty(), "worked out here (%s)" % str(r["errors"]))
	check(not r["parts"].is_empty() and _vol(r["parts"]) < 1.0 - 0.05 and _vol(r["parts"]) > 0.5, "the hull cut (%.3f m3)" % _vol(r["parts"]))
	check((r["parts"] as Array).all(func(q): return str(q.get("material", "")) == "hull:minoa"), "every piece of it with the hull's material")
	check(str((r["parts"][0] as Dictionary).get("path", "")) == "Hull", "its first piece keeps its path")
	var out := []
	var id := WorkerThreadPool.add_task(func(): out.append(Recipes.apply_layer(parts, back["layer"], {}, [], {"Ball": ball})))
	while not WorkerThreadPool.is_task_completed(id):
		await tree.process_frame
	WorkerThreadPool.wait_for_task_completion(id)
	check(out.size() == 1 and out[0]["errors"].is_empty() and absf(_vol(out[0]["parts"]) - _vol(r["parts"])) < 1e-4, "on a worker the same (%s)" % (str(out[0]["errors"]) if out.size() == 1 else "no result"))
	var none := Recipes.apply_layer(parts, back["layer"], {}, [], {})
	check(not none["errors"].is_empty() and _vol(none["parts"]) > 0.99, "no operand: said, the part as it was")


static func _vol(parts: Array) -> float:
	var v := 0.0
	for q: Dictionary in parts:
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q["arrays"])
		var f := m.get_faces()
		for k in range(0, f.size(), 3):
			v += f[k].dot(f[k + 1].cross(f[k + 2])) / 6.0
	return absf(v)


static func _tri() -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3(1, 0, 0), Vector3(0, 0, 1)])
	return a


## A recipe asset saved in a mod (a ship, a box of yours, studs), built as the game builds it - its base from the
## generator's code again (the hull's own shader) - and spawned; the same recipe made a layer of "ship": every
## ship design gets your box and the studs; taken off, the designs as before.
func test_recipe_asset_in_game_and_generator_layer() -> void:
	_mod = Mods.create("recipes test")
	EditTarget.mod_id = _mod
	var model := "res://models/test_recipe_ship.glb"
	var root := Node3D.new()
	root.name = "Model"
	var box := MeshInstance3D.new()
	box.name = "MyBox"
	var bm := BoxMesh.new()
	bm.size = Vector3(2, 1, 2)
	box.mesh = MeshIO_as_array(bm)
	box.position = Vector3(0, 3, 0)
	root.add_child(box)
	var file := EditTarget.write_path(model)
	check(load("res://scripts/editor/mesh/mesh_io.gd").write(root, file) == OK, "the model written into the mod")
	root.free()
	var r := {"base": {"kind": "code", "adapter": "ship", "seed": 0, "emp": "athens", "params": {"size": "small"}},
		"steps": [{"kind": "layer", "on": true}, {"kind": "code", "script": SCATTER, "params": {"over": "surface", "count": 20}, "on": true}],
		"layer": {"taken": [], "hidden": [], "moved": {}, "materials": [], "keys": {}}, "guides": {}, "layer_for": ""}
	check(Recipes.write(file, Recipes.normalized(r)) == OK, "its recipe beside it")
	var built := Recipes.build(model)
	check(not built.has("error"), "built from the recipe (%s)" % str(built.get("error", "")))
	var names: Array = (built.get("surfaces", []) as Array).map(func(p): return str(p.get("path", p.get("name", ""))))
	check("Hull" in names and "Glass" in names and "MyBox" in names and "Studs" in names, "the generator's parts, your box, the studs (%s)" % str(names))
	var n := CustomAssets.node(built)
	var hull_mat: Material = null
	for c in n.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh.get_faces().size() > 3000:
			hull_mat = (c as MeshInstance3D).material_override
	check(hull_mat is ShaderMaterial and hull_mat == EmpireKit.mat("hull", "athens"), "the hull drawn with the game's own shader (not a glb's copy)")
	n.free()
	# listed: spawnable like your assets
	check(MorpheasNew.register({"id": "test_recipe_ship", "label": "Test recipe ship", "category": "Custom", "recipe": model}), "listed")
	var reg := EditTarget.read_path(CustomAssets.REGISTRY)
	check(not CustomAssets.info("test_recipe_ship", reg).is_empty() and MorpheasAdapters.all(reg).all(func(a): return str(a["id"]) != "asset:test_recipe_ship"), "a recipe asset in the registry - not a generator of code")
	var host := Node3D.new()
	tree.root.add_child(host)
	var h := _spawn_recipe(host, model)
	check(await _wait(func(): return h.get_child_count() > 0, 600), "spawned: built on a worker, its meshes in")
	check(h.get_child(0).get_child_count() >= 4, "every part placed (%d)" % h.get_child(0).get_child_count())
	host.free()
	# a generator layer: every ship design
	var r2 := r.duplicate(true)
	r2["layer_for"] = "ship"
	r2["steps"][1]["params"]["count"] = 6
	check(Recipes.write(file, Recipes.normalized(r2)) == OK and MorpheasNew.register({"id": "test_layer", "label": "Studded ships", "recipe": model, "layer_for": "ship"}), "registered as a layer of the ships")
	Recipes.use_registry(reg)
	check(Recipes.has_layers("ship") and not Recipes.has_layers("rock"), "a ship layer, no rock layer")
	var b: Array = EmpireHulls.build("sparta", false, 1)
	var t0 := Time.get_ticks_usec()
	var lb: Array = EmpireHulls._layered(b, "sparta", false, 1)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	check(lb.size() == 3 and (lb[2] as Array).size() == 2, "your box and the studs added to the design (%d parts)" % (lb[2] as Array).size())
	check(lb[0][Mesh.ARRAY_VERTEX] == b[0][Mesh.ARRAY_VERTEX], "the hull itself as the game makes it")
	var t1 := Time.get_ticks_usec()
	var again: Array = EmpireHulls._layered(EmpireHulls.build("sparta", false, 1), "sparta", false, 1)
	check(again[2][1][0][Mesh.ARRAY_VERTEX] == lb[2][1][0][Mesh.ARRAY_VERTEX], "the same design again: from the cache (%.1f ms, first %.1f ms)" % [(Time.get_ticks_usec() - t1) / 1000.0, ms])
	# placed in a ship
	EmpireHulls._cache.erase(EmpireHulls._key("sparta", false, 1))
	var ship := Node3D.new()
	tree.root.add_child(ship)
	EmpireHulls.place(ship, "sparta", "fighter", 13.0, 1)
	var layer_nodes := ship.find_children("Layer*", "MeshInstance3D", true, false)
	check(layer_nodes.size() == 2, "the ship drawn with them (%d)" % layer_nodes.size())
	ship.free()
	# taken off: as before
	EmpireHulls._cache.erase(EmpireHulls._key("sparta", false, 1))
	Recipes.use_registry(Recipes.LAYERS_REGISTRY)
	check(EmpireHulls._layered(b, "sparta", false, 1) == b, "no layer again: the design untouched")


## A recipe asset spawned (CustomAssets.Holder.begin_recipe - spawn() reads the game's registry; the mod's here).
func _spawn_recipe(parent: Node, model: String) -> Node3D:
	var h := CustomAssets.Holder.new()
	parent.add_child(h)
	h.begin_recipe(model, -1)
	return h


static func MeshIO_as_array(m: Mesh) -> ArrayMesh:
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(0))
	return am


# --- In Morpheas: the steps, the layer, the guides, saving and opening again --------------------------

func _open() -> Control:
	var m: Control = load(SCENE).instantiate()
	tree.root.add_child(m)
	return m


## Built and the steps after the layer run.
func _settled(m: Control, frames := 900) -> bool:
	return await _wait(func(): return m._task < 0 and not m._want and not m.view.busy() and not m.view.parts.is_empty() and not m.recipe.busy(), frames)


func _base_node(m: Control, name: String) -> MeshInstance3D:
	return m.view.root.get_node_or_null(NodePath(name)) as MeshInstance3D if m.view.placed() else null


## The overlay's part named `name` (the steps after your layer drew it), or null.
func _over(m: Control, name: String) -> Node:
	for n in m.recipe.overlay_parts():
		if str(n.name).begins_with(name):
			return n
	return null


## A ship with a box of yours and studs scattered over everything after your layer; saved (into a mod), opened
## again: rebuilt from the generator, your box and the hidden glass as they were, the studs again.
func test_recipe_saved_reopened_rebuilt() -> void:
	_mod = Mods.create("recipes editor test")
	EditTarget.mod_id = _mod
	var m := _open()
	check(await _settled(m), "built")
	m.select("ship")
	check(await _settled(m), "the ship built")
	var ed: Control = m.model.ed
	var mt: Node = m.find_child("ToolTabs", true, false).get_node_or_null("Modifiers")
	check(mt != null and m.steps_panel != null and mt.is_ancestor_of(m.steps_panel), "the recipe steps in the Modifiers tab")
	check(m.recipe.steps().size() == 1 and m.recipe.steps()[0]["kind"] == "layer", "a generator's scene: your layer its one step")
	var box: MeshInstance3D = ed.add_primitive("box")
	box.position = Vector3(0, 4, 0)
	var glass := _base_node(m, "Glass")
	check(glass != null, "the ship's glass a part")
	if glass == null:
		m.free()
		return
	glass.visible = false
	var built: int = m.model.base_parts().size()   # (the ship in its parts: hull, cockpit, each wing...)
	m.recipe.add_code(SCATTER)
	m.recipe.set_param(1, "over", "surface")
	m.recipe.set_param(1, "count", 25)
	check(await _settled(m), "the steps ran")
	check(_over(m, "Studs") != null, "the studs drawn over the scene (after your layer)")
	check(built > 2 and m.model.base_parts().size() == built and not m.model.base_parts().any(func(p): return str(p.name) == "Studs"), "not a part of the scene: the generator's parts as built")
	var model := "res://models/test_recipe_ed.glb"
	check(ed.write_to(model) == OK, "saved")
	var file := EditTarget.read_path(model)
	check(file.begins_with(Mods.files_dir(_mod)) and FileAccess.file_exists(file + Recipes.SUFFIX), "its recipe beside it, in the mod")
	var r := Recipes.read(model)
	check(str(r["base"].get("adapter", "")) == "ship" and (r["steps"] as Array).size() == 2 and "Glass" in r["layer"]["hidden"], "the base, the steps, the glass hidden (%s)" % str(r["layer"]))
	# a new scene, then the saved one opened again
	ed.new_model(true)
	await tree.process_frame
	check(m.model.base_root() == null and m.recipe.steps().is_empty(), "a new scene: no build, no steps")
	ed.open(model)
	check(await _wait(func(): return ed.path == model, 600), "opened")
	check(await _settled(m), "rebuilt")
	await tree.process_frame
	check(await _settled(m), "and the steps run")
	check(str(m.adapter.get("id", "")) == "ship" and m.model.scene_is_gen(), "its generator picked again")
	check(not m.view.root.has_meta("morpheas_loaded") and m.model.base_parts().all(func(p): return p.has_meta("morpheas_xf")), "the base made again from the code (not the saved copies)")
	var g2 := _base_node(m, "Glass")
	check(g2 != null and not g2.visible, "the glass hidden again")
	check(m.model.layer_parts().any(func(p): return (p as Node3D).position.is_equal_approx(Vector3(0, 4, 0))), "your box there")
	check(m.recipe.steps().size() == 2 and _over(m, "Studs") != null, "the studs again")
	ed.dirty = false
	m.free()


## A reroll: your hidden and moved parts found again in the new build; a modifier after your layer runs on it.
func test_reroll_keeps_the_layer() -> void:
	var m := _open()
	check(await _settled(m), "built")
	m.select("ship")
	check(await _settled(m), "the ship built")
	var hull := _base_node(m, "Hull")
	var glass := _base_node(m, "Glass")
	glass.visible = false
	hull.position.y += 2.0
	m.recipe.add_code(SCATTER)
	m.recipe.set_param(1, "over", "surface")
	check(await _settled(m), "the studs")
	var studs: MeshInstance3D = _over(m, "Studs")
	var before: PackedVector3Array = studs.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if studs else PackedVector3Array()
	m.reroll()
	check(await _settled(m), "rerolled")
	await tree.process_frame
	check(await _settled(m), "settled")
	var h2 := _base_node(m, "Hull")
	var g2 := _base_node(m, "Glass")
	check(h2 != hull and h2 != null and absf(h2.position.y - (h2.get_meta("morpheas_xf") as Transform3D).origin.y - 2.0) < 0.001, "the hull moved as much again")
	check(g2 != null and not g2.visible, "the glass hidden again")
	var s2: MeshInstance3D = _over(m, "Studs")
	check(s2 != null and s2.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] != before, "the studs scattered on the new build")
	check(m.recipe.unmatched.is_empty(), "nothing unmatched")
	m.model.ed.dirty = false
	m.free()


## A modifier after your layer: its changed parts drawn over the scene (the scene's not drawn meanwhile); its
## code edited: run again from it; toggled off: the scene as it is; moved before your layer: it runs on the
## generator's build (the base's parts its result); picking your layer: the scene under the steps.
func test_modifier_steps_edited_toggled_reordered() -> void:
	var m := _open()
	check(await _settled(m), "built")
	m.select("ship")
	check(await _settled(m), "the ship built")
	var hull := _base_node(m, "Hull")
	var i: int = m.recipe.add_code(BEND)
	m.recipe.set_param(i, "taper", 0.4)
	check(await _settled(m), "bent")
	var bent: MeshInstance3D = _over(m, "Hull")
	check(bent != null and hull.layers == 0, "the tapered hull drawn over, the scene's not drawn")
	var aabb0: AABB = bent.mesh.get_aabb() if bent else AABB()
	# its code edited (not saved): run again from it
	m.pick_step(i)
	check(m.code.current == BEND and m.dbg_path() == BEND, "picked: its code open, the debugger on it")
	var c: CodeEdit = m.code.edit()
	c.text = c.text.replace("var taper := float(params[\"taper\"])", "var taper := float(params[\"taper\"]) * 0.25")
	m._on_edited(BEND)
	check(await _wait(func(): return m.recipe.busy(), 60), "an edit: the steps after your layer again")
	check(await _settled(m), "ran")
	var bent2: MeshInstance3D = _over(m, "Hull")
	check(bent2 != null and bent2.mesh.get_aabb().size.x < aabb0.size.x - 0.01, "the edit in it (%s -> %s)" % [str(aabb0.size), str(bent2.mesh.get_aabb().size if bent2 else Vector3.ZERO)])
	check(not FileAccess.get_file_as_string(BEND).contains("* 0.25"), "the file on disk untouched")
	m.code.revert(BEND)
	# picking your layer: the scene under the steps
	m.pick_step(0)
	check(await _settled(m), "at your layer")
	check(m.recipe.overlay_parts().is_empty() and hull.layers != 0, "the scene as it is, to model")
	m.pick_step(i)
	check(await _settled(m), "back")
	# toggled off
	m.recipe.toggle(i, false)
	check(await _settled(m), "off")
	check(m.recipe.overlay_parts().is_empty() and hull.layers != 0, "off: nothing over the scene")
	m.recipe.toggle(i, true)
	# moved before your layer: on the generator's build
	var j: int = m.recipe.add_code(SCATTER)
	m.recipe.set_param(j, "over", "surface")
	m.recipe.move(2, -1)
	m.recipe.move(1, -1)
	check((m.recipe.steps() as Array).map(func(s): return str(s.get("script", s["kind"])).get_file()) == ["scatter_studs.gd", "layer", "bend_along.gd"], "reordered")
	check(m.recipe.pre_steps() == [0] and m.recipe.post_steps() == [2], "one before your layer, one after")
	check(await _settled(m), "rebuilt")
	await tree.process_frame
	check(await _settled(m), "settled")
	check(m.model.base_parts().any(func(p): return str(p.name) == "Studs"), "the studs a part of the build now (before your layer)")
	check(_over(m, "Studs") != null and _over(m, "Hull") != null, "the bend after your layer: on them too")
	# the Steps panel shows it all
	m.steps_panel.refresh()
	var rows: Node = m.steps_panel.find_child("StepRows", true, false)
	check(rows != null and rows.get_child_count() == 4, "the base and three steps listed (%d)" % (rows.get_child_count() if rows else 0))
	m.model.ed.dirty = false
	m.free()


## A curve named "outline" drawn in the ship's scene: the generator follows it (a wider hull); a scatter step
## along a guide; the guide's point moved: rebuilt live.
func test_guides_drive_the_generator_and_a_modifier() -> void:
	var m := _open()
	check(await _settled(m), "built")
	m.select("ship")
	check(await _settled(m), "the ship built")
	check("outline" in m.recipe.base_asked, "the ships ask for an outline")
	var v0: PackedVector3Array = _base_node(m, "Hull").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var ct: Node = m.model.ed.curve_tools
	ct.add_curve({"kind": "line", "ctrl": PackedVector3Array([Vector3(0, 0, -13), Vector3(4, 0, -4), Vector3(6, 0, 4), Vector3(2, 0, 12)]), "closed": false, "n": Vector3.UP, "name": "outline"})
	check(await _wait(func(): return m._want or m._task >= 0, 120), "the guide drawn: a rebuild")
	check(await _settled(m), "rebuilt")
	var v1: PackedVector3Array = _base_node(m, "Hull").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	check(v1 != v0 and _width_at(v1, -4.0) > _width_at(v0, -4.0) + 1.0, "the hull follows the outline (%.1f -> %.1f m wide at z -4)" % [_width_at(v0, -4.0), _width_at(v1, -4.0)])
	check(m.recipe.guides().has("outline"), "a guide by its name")
	var i: int = m.recipe.add_code(SCATTER)
	m.recipe.set_param(i, "guide", "outline")
	m.recipe.set_param(i, "count", 10)
	check(await _settled(m), "studs along it")
	var studs: MeshInstance3D = _over(m, "Studs")
	check(studs != null and studs.mesh.get_aabb().end.x > 5.0, "on the guide (%s)" % str(studs.mesh.get_aabb() if studs else AABB()))
	# the guide edited: rebuilt
	var c: Dictionary = ct.curves[ct.curves.size() - 1]
	var k: PackedVector3Array = c["ctrl"]
	k[2] = Vector3(9, 0, 4)
	c["ctrl"] = k
	check(await _wait(func(): return m._want or m._task >= 0, 120), "a guide's point moved: rebuilt")
	check(await _settled(m), "settled")
	var v2: PackedVector3Array = _base_node(m, "Hull").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	check(v2 != v1, "made again from the moved guide")
	m.model.ed.dirty = false
	m.free()


## The fuselage's half width at `z`: the widest point near it under the wings' level.
static func _width_at(vs: PackedVector3Array, z: float) -> float:
	var w := 0.0
	for v in vs:
		if absf(v.z - z) < 0.3 and v.y > 0.3:
			w = maxf(w, absf(v.x))
	return w


## A breakpoint in a modifier after your layer: the steps' run stops there (its locals), goes on when let go.
func test_debugger_in_a_modifier() -> void:
	var m := _open()
	check(await _settled(m), "built")
	m.select("ship")
	check(await _settled(m), "the ship built")
	var i: int = m.recipe.add_code(BEND)
	m.recipe.set_param(i, "taper", 0.5)
	check(await _settled(m), "bent")
	m.pick_step(i)
	var lines := FileAccess.get_file_as_string(BEND).split("\n")
	var bl := -1
	for k in lines.size():
		if lines[k].strip_edges().begins_with("var moved := at + q"):
			bl = k + 1
	check(bl > 0, "a line of modify() (%d)" % bl)
	m.code.set_breakpoint(BEND, bl, true)
	check(m.debug_on and MorpheasDebug.breakpoints.has(bl), "the debugger on, the breakpoint in the modifier")
	check(await _wait(MorpheasDebug.is_stopped, 900), "the steps' run stopped at it")
	check(int(MorpheasDebug.at.get("line", 0)) == bl and (MorpheasDebug.at.get("frames", [{}])[0].get("locals", {}) as Dictionary).has("t"), "on its line, its locals (%s)" % str(MorpheasDebug.at.get("line")))
	m.code.set_breakpoint(BEND, bl, false)
	MorpheasDebug.resume(MorpheasDebug.RUN)
	check(await _settled(m), "let go: it finished")
	check(not MorpheasDebug.is_stopped() and _over(m, "Hull") != null, "the result drawn")
	m.debug_on = false
	m.model.ed.dirty = false
	m.free()
