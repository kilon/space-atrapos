extends TestCase
## Morpheas's asset browser (scripts/editor/morpheas/morpheas_asset_browser.gd): the assets in folders by category,
## each category's by empire (one entry a ship class an empire), the rest straight in their category; a search over
## every folder; a folder opened fills the contents and the breadcrumb; an asset double-clicked opens in Morpheas and
## the browser closes; it opens again on the folder of what's shown.

const SCENE := "res://scenes/editor/morpheas.tscn"
const BROWSER := "res://scripts/editor/morpheas/morpheas_asset_browser.gd"


func _wait(cond: Callable, frames := 300) -> bool:
	for i in frames:
		if cond.call():
			return true
		await tree.process_frame
	return cond.call()


func _open() -> Control:
	Engine.set_meta("morpheas_auto_cage", false)   # (the generated parts kept: the ship's cages tested in test_ship_opens_as_cages)
	var m: Control = load(SCENE).instantiate()
	tree.root.add_child(m)
	return m


## Morpheas freed once no build of it runs (a worker never left with a freed screen).
func _free(m: Control) -> void:
	await _wait(func(): return m._task < 0 and not m._want, 900)
	m.free()


func test_folders_by_category_and_empire() -> void:
	var m := _open()
	await tree.process_frame
	var B: GDScript = load(BROWSER)
	var b: Control = B.open(m)
	check(b != null and b.name == "AssetBrowser" and b.get_parent() == m and b.visible, "the browser over Morpheas")
	check(B.open(m) == b and m.get_children().filter(func(c): return c.name == "AssetBrowser").size() == 1, "opened again: the same one")
	var all: Array = m.model.entries()
	var t: Dictionary = b.entries_tree()
	var cats := {}
	for e in all:
		cats["Yours" if e.get("custom", false) else str(e["cat"])] = true
	check(t["folders"].keys().all(func(c): return cats.has(c)) and cats.keys().all(func(c): return t["folders"].has(c)), "a folder each category (%s)" % str(t["folders"].keys()))
	for c in ["Ships", "Stations", "Monsters", "Characters", "Flora", "Fauna"]:
		check(t["folders"].has(c), "a %s folder" % c)
	check((t["assets"] as Array).is_empty(), "nothing loose at the top")
	# Ships: an empire's folder each, a ship class each in it (and its insides beside it).
	var ships: Dictionary = t["folders"]["Ships"]
	for emp in ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades", "pirates", ""]:
		var nm := MorpheasModel.whose(emp)
		check(ships["folders"].has(nm), "Ships > %s" % nm)
	check(ships["folders"].keys()[0] == "Minoan" and ships["folders"].keys().find("Independent") > ships["folders"].keys().find("Sea People"), "the empires in order (%s)" % str(ships["folders"].keys()))
	var a: Dictionary = MorpheasAdapters.find(m.adapters, "ship")
	var classes: Array = (MorpheasModel.type_knob(a)[2] as Array).filter(func(v): return MorpheasModel._entry("ship", v))
	var spartan: Array = ships["folders"]["Spartan"]["assets"]
	for v in classes:
		var want := MorpheasModel.asset_name(a, "sparta", v)
		check(spartan.count(want) == 1, "Spartan: %s once" % want)
	check(spartan.all(func(l): return str(l).begins_with("Spartan")), "only Spartan assets there")
	check(spartan.has("Spartan %s inside" % str(classes[0]).to_lower()), "an inside beside its ship (%s)" % str(spartan.slice(0, 4)))
	var sp_i: int = spartan.find(MorpheasModel.asset_name(a, "sparta", classes[0]))
	check(sp_i >= 0 and sp_i + 1 < spartan.size() and str(spartan[sp_i + 1]).ends_with("inside"), "its inside right after it")
	# A category with no empires: its assets straight in it.
	var flora: Dictionary = t["folders"]["Flora"]
	check((flora["folders"] as Dictionary).is_empty() and (flora["assets"] as Array).has("Plants - Olive"), "Flora: the plants straight in it")
	# Every entry once, somewhere.
	var n := [0]
	var count := func(f: Dictionary, me: Callable) -> void:
		n[0] += (f["assets"] as Array).size()
		for k in f["folders"]:
			me.call(f["folders"][k], me)
	count.call(t, count)
	check(n[0] == all.size(), "every entry in a folder (%d / %d)" % [n[0], all.size()])
	var counts := []
	for c in t["folders"]:
		var cf: Dictionary = t["folders"][c]
		var parts := []
		for s in cf["folders"]:
			parts.append("%s %d" % [s, (cf["folders"][s]["assets"] as Array).size()])
		counts.append("%s: %d loose%s" % [c, (cf["assets"] as Array).size(), (" (" + ", ".join(parts) + ")") if not parts.is_empty() else ""])
	print("    browser folders: " + "; ".join(counts))
	B.close(m)
	check(not b.visible, "closed")
	await _free(m)


func test_open_folders_search_and_pick() -> void:
	var m := _open()
	await tree.process_frame
	var B: GDScript = load(BROWSER)
	var b: Control = B.open(m)
	# Opening a folder: its contents, the breadcrumb, the tree's selection.
	b.go([])
	check(b.crumb_names() == ["All assets"], "at the top: All assets")
	check(b.shown().all(func(md): return md.has("folder")) and b.shown().size() == b.entries_tree()["folders"].size(), "the top: the categories' folders")
	b.go(["Ships"])
	check(b.crumb_names() == ["All assets", "Ships"], "the breadcrumb follows (%s)" % str(b.crumb_names()))
	var sp_at: int = b.shown().find({"folder": ["Ships", "Spartan"]})
	check(sp_at >= 0, "Ships shows its empires' folders")
	b.activate(sp_at)
	check(b.dir == ["Ships", "Spartan"] and b.crumb_names() == ["All assets", "Ships", "Spartan"], "double-click a folder: opened (%s)" % str(b.crumb_names()))
	var sel: TreeItem = b.tree.get_selected()
	check(sel != null and sel.get_metadata(0) == ["Ships", "Spartan"], "the tree's selection follows")
	var spartan: Array = b.shown()
	check(not spartan.is_empty() and spartan.all(func(md): return md.has("entry") and str(md["entry"]["emp"]) == "sparta"), "the contents: the Spartan ships (%d)" % spartan.size())
	b.go_up()
	check(b.dir == ["Ships"], "up: Ships")
	b.go_back()
	check(b.dir == ["Ships", "Spartan"], "back: Spartan again")
	# A crumb clicked.
	(b.crumbs.get_node("Crumb1") as Button).pressed.emit()
	check(b.dir == ["Ships"], "a crumb opens its folder")
	# The views.
	b.set_view("list")
	check(b.list.max_columns == 1 and m.get_meta("asset_browser_view") == "list", "the details view, remembered")
	b.set_view("icons")
	check(b.list.icon_mode == ItemList.ICON_MODE_TOP, "the icons view")
	check(b._view_btns["icons"].button_pressed and not b._view_btns["list"].button_pressed, "only the view shown has its button lit")
	# Search: every folder's assets with the words.
	b.set_search("hydra")
	var found: Array = b.shown()
	check(found.size() >= 1 and found.all(func(md): return md.has("entry") and str(md["entry"]["label"]).to_lower().contains("hydra")), "the search finds across folders (%d)" % found.size())
	b.set_search("spartan fighter")
	check(b.shown().any(func(md): return str(md["entry"]["label"]) == "Spartan ships - Fighter") and b.shown().all(func(md): return str(md["entry"]["label"]).begins_with("Spartan")), "every word must be in it")
	b.set_search("")
	check(b.dir == ["Ships"] and b.shown().any(func(md): return md.has("folder")), "the search cleared: the folder again")
	# Double-click an asset: opened in Morpheas, the browser closed.
	b.go(["Ships", "Spartan"])
	var at := -1
	for i in b.shown().size():
		if b.shown()[i].has("entry") and str(b.shown()[i]["entry"]["label"]) == "Spartan ships - Fighter":
			at = i
	check(at >= 0, "the Spartan fighter listed")
	if at >= 0:
		b.activate(at)
		check(str(m.adapter.get("id", "")) == "ship" and m.emp == "sparta" and str(m.params.get("size")) == "fighter", "opened in Morpheas: the ship, Spartan, a fighter (%s %s %s)" % [m.adapter.get("id"), m.emp, m.params.get("size")])
		check(not b.visible, "the browser closed")
		# Opened again: on that asset's folder, it highlighted.
		var b2: Control = B.open(m)
		check(b2 == b and b.dir == ["Ships", "Spartan"], "opens on the folder of what's shown (%s)" % str(b.dir))
		var s: PackedInt32Array = b.list.get_selected_items()
		check(s.size() == 1 and str(b.list.get_item_metadata(s[0])["entry"]["label"]) == "Spartan ships - Fighter", "the shown asset highlighted")
		# A folder left (the same asset shown): opened there again.
		b.go(["Fauna"])
		B.close(m)
		B.open(m)
		check(b.dir == ["Fauna"], "the folder last left remembered (%s)" % str(b.dir))
	# Esc closes it.
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	b._input(esc)
	check(not b.visible, "Esc closes it")
	await _free(m)


## The start's previews (morpheas_preview_warm.gd) never run in a test, a tool or headless - started in every test
## process that reached the title, they once slowed the machine to a crawl - and the title made here starts none.
func test_previews_never_in_tests() -> void:
	var W: GDScript = load("res://scripts/editor/morpheas/morpheas_preview_warm.gd")
	check(not W.allowed(tree), "not allowed here (headless, a -s run)")
	check(W.ensure(tree) == null, "ensure: nothing made")
	var title: Node = load("res://scenes/ui/main_menu.tscn").instantiate()
	tree.root.add_child(title)
	await tree.process_frame
	await tree.process_frame
	check(tree.root.get_node_or_null("AssetPreviews") == null, "the title started none")
	title.free()
