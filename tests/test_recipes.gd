extends TestCase
## Morpheas's recipes (Recipes, MorpheasGuides, the modifiers in scripts/world/assets/modifiers/): since 2026-12-10
## format 2 (overrides of a look's ECurve objects, states, levels, materials, layers, weights - kept beside the model,
## <model>.recipe.json; format 1 dropped); curve guides given to generators and modifiers; the plain-part helpers
## (matching, modifiers); with no recipe, every generator's output exactly as before.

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
	# (format 1's hidden / moved / taken: ignored since format 2)
	var parts := Recipes.parts_of([{"arrays": _tri(), "name": "Wing", "material": "hull:athens"}, {"arrays": _tri(), "name": "Wing", "material": "hull:athens"},
		{"arrays": _tri(), "name": "Tail", "material": "glass"}])
	var r := Recipes.apply_layer(parts, {"hidden": ["Wing_2"], "taken": [], "moved": {"Fin": Transform3D(Basis(), Vector3(0, 0, 9))}, "materials": [],
		"keys": {"Fin": Recipes.key_of("Fin", 2, "glass")}}, {}, [{"arrays": _tri(), "name": "Mine", "material": "plain"}])
	var names: Array = (r["parts"] as Array).map(func(p): return str(p.get("path", p.get("name", ""))))
	check(names == ["Wing", "Wing_2", "Tail", "Mine"] and not (r["parts"][2] as Dictionary).has("xform"), "format 1's layer record ignored: the parts as given, yours added (%s)" % str(names))


static func _tri() -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3(1, 0, 0), Vector3(0, 0, 1)])
	return a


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
	check(not Recipes.has_layers("ship"), "no surface-level layer step")
	check(hash(EmpireHulls.build("sparta", true, 1)[0][Mesh.ARRAY_VERTEX]) == hash(plain[0][Mesh.ARRAY_VERTEX]), "the hull as before")
	var arr: Array = LootLook.build()["arrays"]
	check(Recipes.apply_merged("loot", arr, 0) == arr, "the pouch as built")
	Recipes.use_registry(Recipes.LAYERS_REGISTRY)


func _open() -> Control:
	Engine.set_meta("morpheas_auto_cage", false)   # (the generated parts kept: the ship's cages tested in test_ship_opens_as_cages)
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


## A reroll (another seed) of a ported look (the store crate): the recipe - format 2 - put on the new build: each
## generated object's override (moved, its state, its level, hidden), your own layer and object, the layers' weights.
func test_reroll_keeps_the_layer() -> void:
	var MECM: GDScript = load("res://scripts/editor/morpheas/morpheas_ecm.gd")
	var m := _open()
	check(await _settled(m), "built")
	m.select("ec_crate")
	var ready := func(): return m._task < 0 and not m._want and MECM.root_of(m.model.ed) != null and not MECM.busy(m.model.ed)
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
