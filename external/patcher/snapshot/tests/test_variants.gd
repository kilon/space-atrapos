extends TestCase
## Recipes and variants (scripts/world/assets/variants.gd): a library of named recipes per asset (new, save, save as,
## duplicate, rename, delete), variants per kind (an In game / Stored switch, a weight, a recipe, params), the game's
## weighted pick (the same copy always the same one) and ec_build laying a picked variant's recipe on the code's model.

const V := "res://scripts/world/assets/variants.gd"
const ECB := "res://scripts/world/ecurve/ec_build.gd"
const CRATE := "res://scripts/world/looks/ec_crate_look.gd"
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")



## (The game builds plain meshes; Morpheas, ECurve cages - ec_edited.gd: on, as Morpheas does when it opens.)
func setup() -> void:
	load("res://scripts/world/ecurve/ec_edited.gd").call("set_all", true)

func _dir() -> String:
	var d := "user://test_variants_%d/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(d)
	var s: GDScript = load(V)
	s.dir = d
	s.forget()
	return d


func _done() -> void:
	var s: GDScript = load(V)
	s.dir = str(Engine.get_meta("test_variants_dir", s.DIR))   # (the run's empty store again - run_tests.gd)
	s.forget()


func test_recipe_library() -> void:
	_dir()
	var s: GDScript = load(V)
	var a: String = s.new_recipe("crate", "Spiky")
	check(a == "Spiky" and s.has_recipe("crate", "Spiky"), "a new recipe from scratch: kept, empty")
	check(s.new_recipe("crate", "Spiky") == "Spiky 2", "a name taken: made unique")
	var r := {"format": 2, "overrides": {"body/x": null}}
	check(s.save_recipe("crate", "Spiky", r) == OK, "saved")
	check((s.recipe("crate", "Spiky")["overrides"] as Dictionary).has("body/x"), "read back")
	var c: String = s.duplicate_recipe("crate", "Spiky")
	check(c == "Spiky copy" and (s.recipe("crate", c)["overrides"] as Dictionary).has("body/x"), "duplicated: the same edits")
	var l: Dictionary = s.list("crate", {"kind": "red"})
	var id: int = s.add(l, "Red one", "Spiky")
	s.save_list(l)
	var n: String = s.rename_recipe("crate", "Spiky", "Thorny")
	check(n == "Thorny" and not s.has_recipe("crate", "Spiky") and s.has_recipe("crate", "Thorny"), "renamed")
	check(str(s.find(s.list("crate", {"kind": "red"}), id)["recipe"]) == "Thorny", "the variant using it follows the rename")
	s.delete_recipe("crate", "Thorny")
	check(not s.has_recipe("crate", "Thorny"), "deleted")
	check(str(s.find(s.list("crate", {"kind": "red"}), id)["recipe"]) == "", "its variant keeps the code's own objects")
	check("Spiky copy" in s.recipes("crate") and "Spiky 2" in s.recipes("crate"), "the library listed")
	_done()


func test_variants_and_the_weighted_pick() -> void:
	_dir()
	var s: GDScript = load(V)
	var kind := {"emp": "athens", "design": "hauler"}
	var params := {"emp": "athens", "design": "hauler", "seed": 5}
	check(s.kind_of(params) == kind, "a kind: the params but the seed")
	check(int(s.pick("ship", params, 1)["id"]) == 0, "nothing saved: the Original")
	var l: Dictionary = s.list("ship", kind)
	var a: int = s.add(l, "Long wings")
	check(str(s.find(l, a)["state"]) == "game" and str(l["original"]["state"]) == "stored", "the first variant replaces the Original")
	var b: int = s.duplicate_variant(l, a)
	check(str(s.find(l, b)["state"]) == "stored" and str(s.find(l, b)["name"]) == "Long wings copy", "a duplicate: stored, named a copy")
	s.rename_variant(l, b, "Short wings")
	check(str(s.find(l, b)["name"]) == "Short wings", "renamed")
	s.save_list(l)
	for i in 20:
		check(int(s.pick("ship", params, i)["id"]) == a, "only one In game: every copy it") if i == 0 else null
	l = s.list("ship", kind)
	s.find(l, b)["state"] = "game"
	l["original"]["state"] = "game"
	s.save_list(l)
	var seen := {}
	for i in 300:
		var p: Dictionary = s.pick("ship", {"emp": "athens", "design": "hauler", "seed": i}, i)
		seen[int(p["id"])] = int(seen.get(int(p["id"]), 0)) + 1
	check(seen.size() == 3, "three In game: all three met (%s)" % str(seen))
	check(int(s.pick("ship", params, 77)["id"]) == int(s.pick("ship", params, 77)["id"]), "the same copy: the same one")
	check(int(s.pick("ship", {"emp": "sparta", "design": "hauler"}, 3)["id"]) == 0, "another kind: untouched")
	l = s.list("ship", kind)
	s.find(l, b)["weight"] = 0.0
	l["original"]["weight"] = 0.0
	s.save_list(l)
	check(int(s.pick("ship", params, 9)["id"]) == a, "weight 0: never picked")
	l = s.list("ship", kind)
	s.delete_variant(l, a)
	s.delete_variant(l, b)
	check(str(l["original"]["state"]) == "game", "none left: the Original back")
	check(s.params_with({"emp": "athens", "len": 1.0}, {"params": {"emp": "sparta", "len": 2.0}}, ["emp"]) == {"emp": "athens", "len": 2.0},
		"a variant's params: its own over the copy's, never the kind's (KIND_PARAMS: emp)")
	_done()


func test_the_game_builds_the_picked_variant() -> void:
	_dir()
	var s: GDScript = load(V)
	var B: GDScript = load(ECB)
	var orig: Dictionary = B.run(load(CRATE), 3, {}, {})["model"]
	var objs: Array = []
	for L: Dictionary in orig["layers"]:
		objs.append_array(L["objects"])
	check(objs.size() >= 2, "the crate has objects (%d)" % objs.size())
	var gone := str(objs[0]["id"])
	s.save_recipe("ec_crate_look", "No lid", {"format": 2, "overrides": {gone: null}})
	var l: Dictionary = s.list("ec_crate_look", {})
	s.add(l, "Lidless", "No lid")
	s.save_list(l)
	var got: Dictionary = B.run(load(CRATE), 3, {})["model"]
	check(ECM.find(got, gone).is_empty(), "the variant's recipe on the code's model: %s deleted" % gone)
	check(not ECM.find(B.run(load(CRATE), 3, {}, null, {"original": true})["model"], gone).is_empty(), "the Original asked for: untouched")
	_done()


## Morpheas: the crate opened, an object deleted on it (a recipe loaded), Save makes a variant - In game in the
## Original's place, its recipe in the library - and the game's build of the crate is that variant.
func test_morpheas_saves_a_variant_the_game_builds() -> void:
	_dir()
	var s: GDScript = load(V)
	Engine.set_meta("morpheas_auto_cage", true)
	var m: Control = load("res://scenes/editor/morpheas.tscn").instantiate()
	tree.root.add_child(m)
	var MECM: GDScript = load("res://scripts/editor/morpheas/morpheas_ecm.gd")
	var built := func() -> bool:
		_tab_all(m)
		return m._task < 0 and not m._want and not m.view.busy() and str(m.adapter.get("id", "")) == "ec_crate" \
			and MECM.root_of(m.model.ed) != null and not MECM.tree_layers(MECM.root_of(m.model.ed)).is_empty() and not MECM.busy(m.model.ed)
	m.select("ec_crate")
	var ok := false
	for i in 1200:
		await tree.process_frame
		if built.call():
			ok = true
			break
	check(ok, "the crate built")
	var vt: Node = load("res://scripts/editor/morpheas/morpheas_variants.gd").ensure(m)
	check(vt != null and m.find_child("ToolTabs", true, false).get_node_or_null("Variants") != null, "Tools > Variants made")
	check(bool(vt.call("generated")), "a generated asset shown")
	var entry: String = vt.call("entry")
	check(entry == "ec_crate_look", "the entry: the look's file (%s)" % entry)
	var root: Node3D = MECM.root_of(m.model.ed)
	var gen: Dictionary = root.get_meta(MECM.GEN_META)
	var gone := ""
	for L: Dictionary in ECM.flatten(gen):
		if gone == "" and not (L.get("objects", []) as Array).is_empty():
			gone = str(L["objects"][0]["id"])
	check(gone != "", "an object of the code's to delete")
	m.model.ed.model.set_meta("ec_recipe_load", {"format": 2, "overrides": {gone: null}})
	m.request_build(0.0)
	ok = false
	for i in 1200:
		await tree.process_frame
		if built.call() and not (vt.call("edits") as Dictionary).is_empty():
			ok = true
			break
	check(ok and (vt.call("edits")["overrides"] as Dictionary).has(gone), "the edit on the scene: %s deleted" % gone)
	m.save()
	var l: Dictionary = s.list(entry, vt.call("kind"))
	check((l["variants"] as Array).size() == 1, "Save on the Original with edits: a variant made")
	var v: Dictionary = l["variants"][0] if not (l["variants"] as Array).is_empty() else {}
	check(str(v.get("state", "")) == "game" and str(l["original"]["state"]) == "stored", "in the game in the Original's place")
	check(s.has_recipe(entry, str(v.get("recipe", ""))), "its recipe in the library (%s)" % str(v.get("recipe", "")))
	var B: GDScript = load(ECB)
	check(ECM.find(B.run(load(CRATE), 11, {})["model"], gone).is_empty(), "the game's crate: the variant (%s gone)" % gone)
	m.queue_free()
	await tree.process_frame
	_done()


## Morpheas: your edits ride a rebuild of the same asset (a knob turned - the seed), never into another asset loaded
## after it - that one starts from scratch (the user, 2026-12-17).
func test_morpheas_new_asset_starts_clean() -> void:
	_dir()
	Engine.set_meta("morpheas_auto_cage", true)
	var m: Control = load("res://scenes/editor/morpheas.tscn").instantiate()
	tree.root.add_child(m)
	var MECM: GDScript = load("res://scripts/editor/morpheas/morpheas_ecm.gd")
	var built := func(id: String) -> bool:
		_tab_all(m)
		return m._task < 0 and not m._want and not m.view.busy() and str(m.adapter.get("id", "")) == id \
			and MECM.root_of(m.model.ed) != null and not MECM.tree_layers(MECM.root_of(m.model.ed)).is_empty() and not MECM.busy(m.model.ed) \
			and str(MECM.root_of(m.model.ed).get_meta(MECM.ASSET_META, "")) == id
	var edits := func() -> Dictionary:
		var r: Node3D = MECM.root_of(m.model.ed)
		return MECM.recipe_of(r) if r != null and r.has_meta(MECM.GEN_META) else {}
	var wait := func(id: String, also: Callable) -> bool:
		for i in 1500:
			await tree.process_frame
			if built.call(id) and also.call():
				return true
		return false
	m.select("ec_crate")
	check(await wait.call("ec_crate", func(): return true), "the crate built")
	var gen: Dictionary = MECM.root_of(m.model.ed).get_meta(MECM.GEN_META)
	var gone := ""
	for L: Dictionary in ECM.flatten(gen):
		if gone == "" and not (L.get("objects", []) as Array).is_empty():
			gone = str(L["objects"][0]["id"])
	m.model.ed.model.set_meta("ec_recipe_load", {"format": 2, "overrides": {gone: null}})
	m.request_build(0.0)
	var has_edit := func() -> bool:
		return (edits.call().get("overrides", {}) as Dictionary).has(gone)
	check(await wait.call("ec_crate", has_edit), "the edit on the crate: %s deleted" % gone)
	m.seed = int(m.seed) + 1
	m.request_build(0.0)
	await tree.process_frame
	check(await wait.call("ec_crate", has_edit), "the seed turned: the crate rebuilt with your edit kept")
	m.select("pirate_camp")
	check(await wait.call("pirate_camp", func(): return true), "another asset loaded")
	var e: Dictionary = edits.call()
	check(Recipes.is_empty(e) if not e.is_empty() else true, "it starts from scratch: nothing of the crate's edits on it (%s)" % str(e).substr(0, 120))
	check(not m.model.ed.model.has_meta("ec_recipe_keep"), "no recipe waiting to be laid on it")
	m.queue_free()
	await tree.process_frame
	_done()


## Ships: a variant of a kind (Minoan, small, design 1) made of a recipe deleting one of the code's objects - the ids
## the game's recorders are walked by are the ones Morpheas's model shows; the design built with the recipe lacks it;
## the ships of that kind are that variant; the game's NPC ships' kinds are named as Morpheas names them.
func test_ship_variants() -> void:
	_dir()
	var s: GDScript = load(V)
	var EH := EmpireHulls
	var reach: float = EH.SMALL
	var plain: Dictionary = EH.design("minoa", false, 0, reach)
	var ecm: Dictionary = plain["ecm"]
	var ids: Array = []
	for L: Dictionary in ecm["layers"]:
		for o: Dictionary in L["objects"]:
			ids.append(str(o["id"]))
	check(ids.size() > 20, "the ship's objects (%d)" % ids.size())
	var gone := ""
	for id: String in ids:
		if gone == "" and not id.begins_with("glass") and not id.contains("#"):
			gone = id
	var with: Dictionary = EH.design("minoa", false, 0, reach, {"recipe": {"format": 2, "overrides": {gone: null}}})
	var ids2: Array = []
	for L: Dictionary in with["ecm"]["layers"]:
		for o: Dictionary in L["objects"]:
			ids2.append(str(o["id"]))
	check(not gone in ids2 and ids2.size() == ids.size() - 1, "the recipe's object gone, the rest the same (%s)" % gone)
	check((with["full"][Mesh.ARRAY_VERTEX] as PackedVector3Array).size() < (plain["full"][Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), "drawn without it")
	var k: Dictionary = EH.kind_of("minoa", false, 0, reach)
	check(k == {"emp": "minoa", "size": "small", "design": "1"}, "the kind as Morpheas names it (%s)" % str(k))
	s.save_recipe("empire_hulls", "No %s" % gone, {"format": 2, "overrides": {gone: null}})
	var l: Dictionary = s.list("empire_hulls", k)
	s.add(l, "Stripped", "No %s" % gone)
	s.save_list(l)
	check(int(EH.variant_of("minoa", false, 0, reach, 5)["id"]) == 1, "every ship of that kind: the variant")
	check(int(EH.variant_of("athens", false, 0, reach, 5)["id"]) == 0, "another empire's: the Original")
	var sizes := {}
	for id in ShipDesigns.ids():
		var h := ShipDesigns.hull_of(id)
		if h["minoan"]:
			continue
		var big: bool = CosmosHull.DESIGN.get(h["kind"], h["kind"]) in EH.BIG_KINDS
		sizes[str(EH.kind_of(EH._emp(str(h["emp"])), big, int(h["variant"]), float(h["reach"]), str(h["kind"]))["size"])] = true
	check(not sizes.has("small") and not sizes.has("big") and sizes.size() >= 6, "every game ship named by its class (%s)" % str(sizes.keys()))
	_done()


## (an asset opens as its code makes it since 2026-12-17) Every plain part made ECurve objects - Tab on all of it.
func _tab_all(m: Control) -> void:
	var MECM: GDScript = load("res://scripts/editor/morpheas/morpheas_ecm.gd")
	if m._task >= 0 or m._want or m.view.busy() or not m.view.placed():
		return
	var refs: Array = m.view.root.find_children("*", "MeshInstance3D", true, false).filter(func(q): return MECM.is_reference(q))
	if not refs.is_empty():
		MECM.adopt(m.model.ed, refs)
