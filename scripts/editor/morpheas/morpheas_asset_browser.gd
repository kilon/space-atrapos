extends Control
## Morpheas's asset browser (the viewport toolbar's Assets button): every asset made by code laid out as a file
## browser - a folder each category (Ships, Stations, Monsters, Towns, Characters, Flora, Fauna...; your own assets
## in Yours), in it a folder each empire whose assets it has (Minoan, Athenian, Spartan... Sea People, Independent);
## what's no empire's sits in the category's folder itself, an asset's insides beside it. The folders on the left (a
## tree), the open folder's contents on the right (its subfolders, its assets with their turntables - or a list), a
## breadcrumb path over them (each segment clickable), back and up, a search over every folder. Double-click a folder
## to open it, an asset to open it in Morpheas (the browser closes). The asset shown now is highlighted in its folder;
## the browser opens there (or on the folder last left, if that asset is still the one shown), in the view last used.
## Over Morpheas (a child of it, found by its name - AssetBrowser), inside the game's window; Esc or Close close it.
##   var B = load("res://scripts/editor/morpheas/morpheas_asset_browser.gd")
##   var b = B.open(morpheas)   # shown (made if missing) - B.close(morpheas) hides it
##   b.entries_tree()           # {folders: {name: {folders, assets}}, assets: [labels]} - what it lays out
##   b.go(["Ships", "Spartan"]); b.shown(); b.activate(i); b.crumb_names(); b.set_view("list"); b.set_search("hydra")
## The pictures: made in the background from the first opening (morpheas_preview_warm.gd: kept on disk - later
## openings only read them), the open folder's first, each shown the moment it's in; a slim bar under the contents
## says how far ("Making previews 412 / 1196") while they're being made. The browser stays usable meanwhile.

const NODE_NAME := "AssetBrowser"
const ROOT_NAME := "All assets"
const YOURS := "Yours"
## The empires' folders in this order (any other after them); "" - the independents.
const EMP_ORDER := ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades", "pirates", ""]
const META_DIR := "asset_browser_dir"     # (on Morpheas: the folder last left - an Array of names)
const META_VIEW := "asset_browser_view"   # ("icons" or "list")
const META_AT := "asset_browser_at"       # (the name of the asset shown when it was left)

var m: Control                # Morpheas
var root := {}                # the folders: {name, path, icon, emp, folders: {name: folder}, order: [names], assets: [entries]}
var dir: Array = []           # the open folder's path ([] - All assets)
var view := "icons"
var tree: Tree
var list: ItemList
var search: LineEdit
var crumbs: HBoxContainer
var _back: Array = []
var _status: Label
var _view_btns := {}
var _filling := false


## The browser shown over Morpheas `mm` (made the first time, a child of it; its folders read again) - returned.
static func open(mm: Node) -> Node:
	var b: Control = mm.get_node_or_null(NODE_NAME)
	if b == null:
		b = load("res://scripts/editor/morpheas/morpheas_asset_browser.gd").new()
		b.name = NODE_NAME
		b.m = mm
		b.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		mm.add_child(b)
		b._build()
	b.visible = true
	mm.move_child(b, -1)   # (over everything of Morpheas's)
	load("res://scripts/editor/morpheas/morpheas_preview_warm.gd").ensure(mm.get_tree())   # (the previews made in the
	b.preview_row()                                                                      # background - none headless)
	b.refresh()
	return b


## The browser over Morpheas `mm` hidden (the folder and the view remembered).
static func close(mm: Node) -> void:
	var b: Control = mm.get_node_or_null(NODE_NAME)
	if b and b.visible:
		b.hide_browser()


## The previews' bar under the contents (made if missing): its count and a slim bar while they're at work, gone after.
func preview_row() -> void:
	if _status == null or _status.get_parent().get_node_or_null("PreviewRow") != null:
		return
	var row := HBoxContainer.new()
	row.name = "PreviewRow"
	row.add_theme_constant_override("separation", 8)
	row.visible = false
	var lab := UI.label("", 14, UI.TEXT_DIM)
	lab.name = "Text"
	row.add_child(lab)
	var bar := ProgressBar.new()
	bar.name = "Bar"
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(240, 8)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	var box := _status.get_parent()
	box.add_child(row)
	box.move_child(row, _status.get_index() + 1)
	var tick := Timer.new()
	tick.name = "Tick"
	tick.wait_time = 0.25
	tick.autostart = true
	tick.timeout.connect(_preview_tick)
	row.add_child(tick)
	_preview_tick()


func _preview_tick() -> void:
	var row: Control = _status.get_parent().get_node_or_null("PreviewRow") if _status else null
	if row == null:
		return
	var w: Node = get_tree().root.get_node_or_null("AssetPreviews") if is_inside_tree() else null
	var on: bool = w != null and w.has_method("busy") and w.busy()
	if row.visible != on:
		row.visible = on
	if not on:
		return
	var p: Array = w.progress()
	(row.get_node("Text") as Label).text = "%s  %d / %d" % [p[2], p[0], p[1]] if int(p[1]) > 0 else str(p[2])
	var bar: ProgressBar = row.get_node("Bar")
	bar.max_value = maxi(int(p[1]), 1)
	bar.value = int(p[0])


func hide_browser() -> void:
	m.set_meta(META_DIR, dir.duplicate())
	m.set_meta(META_AT, m.model.current_name())
	visible = false


# --- The window ---------------------------------------------------------------------------------

func _build() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var vs := get_viewport_rect().size
	var want := Vector2(1120, 700)
	if vs.x > 0 and vs.y > 0:
		want = Vector2(minf(want.x, vs.x * 0.92), minf(want.y, vs.y * 0.9))   # (inside the game's window)
	var box := UI.modal(self, NeonTheme.HEAD, want)
	box.add_theme_constant_override("separation", 8)
	var head := HBoxContainer.new()
	head.add_child(UI.label("Assets", 24, NeonTheme.HEAD))
	head.add_child(UI.spacer())
	var x := _tool("close", "Close", "Esc", "Closes the browser: back to Morpheas, what it shows unchanged.", hide_browser)
	x.name = "Close"
	head.add_child(x)
	box.add_child(head)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	box.add_child(bar)
	var bk := _tool("back", "Back", Keybinds.ref("nav_back"), "The folder shown before.", go_back)
	bk.name = "Back"
	bar.add_child(bk)
	var up := _tool("up", "Up", Keybinds.ref("files_up"), "The folder this one is in.", go_up)
	up.name = "Up"
	bar.add_child(up)
	crumbs = HBoxContainer.new()
	crumbs.name = "Crumbs"
	crumbs.size_flags_horizontal = SIZE_EXPAND_FILL
	crumbs.add_theme_constant_override("separation", 4)
	bar.add_child(crumbs)
	search = LineEdit.new()
	search.name = "Search"
	search.placeholder_text = "Find an asset..."
	search.custom_minimum_size.x = 220
	search.clear_button_enabled = true
	search.add_theme_font_size_override("font_size", 15)
	search.tooltip_text = EditorIcons.tip("Find an asset", "", "Every folder searched: the assets whose name, category or file has these words.")
	search.text_changed.connect(func(_t): _fill())
	bar.add_child(search)
	var group := ButtonGroup.new()
	for v in [["icons", "m_icons", "Icons", "The assets as their turntables, big, the name under each."], ["list", "m_list", "Details", "The assets as a list: a row each, its category and empire beside it."]]:
		var b := _tool(str(v[1]), str(v[2]), "", str(v[3]), Callable())
		b.name = "View_" + str(v[0])
		b.toggle_mode = true
		b.button_group = group
		var id := str(v[0])
		b.pressed.connect(func(): set_view(id))
		_view_btns[id] = b
		bar.add_child(b)
	var split := HSplitContainer.new()
	split.size_flags_vertical = SIZE_EXPAND_FILL
	split.split_offset = 240
	box.add_child(split)
	tree = Tree.new()
	tree.name = "Folders"
	tree.custom_minimum_size.x = 220
	tree.select_mode = Tree.SELECT_SINGLE
	tree.add_theme_font_size_override("font_size", 15)
	tree.item_selected.connect(func():
		var it := tree.get_selected()
		if it and not _filling:
			go(it.get_metadata(0)))
	split.add_child(tree)
	list = ItemList.new()
	list.name = "Contents"
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.size_flags_vertical = SIZE_EXPAND_FILL
	list.add_theme_font_size_override("font_size", 14)
	list.item_activated.connect(activate)
	list.gui_input.connect(func(ev: InputEvent):
		if Keybinds.pressed_repeat(ev, "files_up"):
			go_up()
			list.accept_event())
	split.add_child(list)
	_status = UI.label("", 14, UI.TEXT_DIM)
	box.add_child(_status)
	if not m.get("embedded"):
		UI.scale_fonts(box, "menu", 1.15)   # (as Morpheas's own text)


func _tool(icon: String, title: String, keys: String, body: String, fn: Callable) -> Button:
	var b := Button.new()
	EditorIcons.small(b, icon, EditorIcons.tip(title, keys, body), 34)
	if fn.is_valid():
		b.pressed.connect(fn)
	return b


func _input(ev: InputEvent) -> void:
	if not visible or not (ev is InputEventKey or ev is InputEventMouseButton) or not ev.pressed:
		return
	var k := ev as InputEventKey
	if k and k.keycode == KEY_ESCAPE:
		hide_browser()   # (Esc: a window's close - fixed, as every window's)
	elif Keybinds.pressed_repeat(ev, "nav_back"):
		go_back()
	else:
		return
	get_viewport().set_input_as_handled()


# --- The folders --------------------------------------------------------------------------------

## The folders read again from Morpheas's entries (MorpheasModel.entries()), the view as last left, and the folder:
## the one last left if the asset shown then is still the one shown, else the shown asset's.
func refresh() -> void:
	var all: Array = m.model.entries() + model_entries()
	root = make_tree(all)
	_back.clear()
	set_view(str(m.get_meta(META_VIEW, "icons")), false)
	var at: Array = []
	for e in all:
		if m.model.is_current(e):
			at = path_of(e)
			break
	var last: Variant = m.get_meta(META_DIR) if m.has_meta(META_DIR) else null
	if last is Array and not folder(last).is_empty() and (at.is_empty() or str(m.get_meta(META_AT, "")) == m.model.current_name()):
		at = last
	search.text = ""
	go(at, false)


## Your saved models (ECurves' model files - the game's and your mod's .glb / .gltf: every one is yours, the game's own
## assets are all made by code) as entries of Yours: {id "model:<path>", model: its path, ...} - double-click opens it
## for modelling (its recipe's base and layers with it).
func model_entries() -> Array:
	var out: Array = []
	var ed: Node = m.model.ed if m.model else null
	if ed == null:
		return out
	for p in ed._all_files:
		var path := str(p)
		out.append({"id": "model:" + path, "model": path, "set": {}, "emp": null, "cat": "Models", "custom": true,
			"label": path.get_file().get_basename().capitalize(), "about": "A model of yours (ECurve objects).", "source": path})
	return out


## The folder entry `e` sits in: [its category (Yours - your own), its empire's name if it has one].
static func path_of(e: Dictionary) -> Array:
	var p: Array = [YOURS if e.get("custom", false) else str(e["cat"])]
	if e.get("emp") != null:
		p.append(MorpheasModel.whose(str(e["emp"])))
	return p


static func _folder(nm: String, path: Array, icon: String, emp: Variant = null) -> Dictionary:
	return {"name": nm, "path": path, "icon": icon, "emp": emp, "folders": {}, "order": [], "assets": []}


## Entries `all` laid out in folders: categories in the order they come (Yours last), their empires' folders in
## EMP_ORDER; each folder's assets in the entries' order (an inside right after its asset).
static func make_tree(all: Array) -> Dictionary:
	var top := _folder(ROOT_NAME, [], "morpheas")
	for e: Dictionary in all:
		var p := path_of(e)
		var f := top
		for i in p.size():
			var nm := str(p[i])
			if not (f["folders"] as Dictionary).has(nm):
				var icon := str(MorpheasModel.CAT_ICONS.get("Custom" if nm == YOURS else nm, "morpheas")) if i == 0 else "open"
				f["folders"][nm] = _folder(nm, p.slice(0, i + 1), icon, e.get("emp") if i == 1 else null)
				f["order"].append(nm)
			f = f["folders"][nm]
		f["assets"].append(e)
	var tops: Array = top["order"]
	if YOURS in tops:
		tops.erase(YOURS)
		tops.append(YOURS)
	for c in tops:
		var cf: Dictionary = top["folders"][c]
		(cf["order"] as Array).sort_custom(func(a, b):
			var ia := EMP_ORDER.find(str(cf["folders"][a]["emp"]))
			var ib := EMP_ORDER.find(str(cf["folders"][b]["emp"]))
			ia = ia if ia >= 0 else 99
			ib = ib if ib >= 0 else 99
			return ia < ib if ia != ib else str(a) < str(b))
	return top


## The folder at `path` ({} - none).
func folder(path: Array) -> Dictionary:
	var f := root
	for nm in path:
		if f.is_empty() or not (f["folders"] as Dictionary).has(str(nm)):
			return {}
		f = f["folders"][str(nm)]
	return f


## The folders as tests read them: {folders: {name: {folders, assets}}, assets: [the assets' names]}.
func entries_tree(f: Dictionary = {}) -> Dictionary:
	if f.is_empty():
		f = root
	var out := {"folders": {}, "assets": (f["assets"] as Array).map(func(e): return str(e["label"]))}
	for nm in f["order"]:
		out["folders"][nm] = entries_tree(f["folders"][nm])
	return out


## Every asset in folder `f` and under it.
static func _under(f: Dictionary) -> Array:
	var out: Array = (f["assets"] as Array).duplicate()
	for nm in f["order"]:
		out.append_array(_under(f["folders"][nm]))
	return out


func _words() -> PackedStringArray:
	return search.text.to_lower().split(" ", false) if search else PackedStringArray()


static func _matches(e: Dictionary, words: PackedStringArray) -> bool:
	var hay := ("%s %s %s" % [e["label"], e["cat"], e["source"]]).to_lower()
	for w in words:
		if not hay.contains(w):
			return false
	return true


# --- Going about --------------------------------------------------------------------------------

## Folder `path` opened (`push`: the one left goes on Back's list); a search under way ends.
func go(path: Array, push := true) -> void:
	if folder(path).is_empty():
		path = []
	if push and path != dir:
		_back.append(dir)
	dir = path.duplicate()
	m.set_meta(META_DIR, dir.duplicate())
	if search.text != "":
		search.text = ""   # (no signal: filled below)
	_fill()


func go_back() -> void:
	if not _back.is_empty():
		go(_back.pop_back(), false)


func go_up() -> void:
	if not dir.is_empty():
		go(dir.slice(0, dir.size() - 1))


## "icons" (the turntables, big) or "list" (a row each) - remembered on Morpheas.
func set_view(v: String, fill := true) -> void:
	view = "list" if v == "list" else "icons"
	m.set_meta(META_VIEW, view)
	for id in _view_btns:   # (each set: set_pressed_no_signal doesn't release the group's other button)
		(_view_btns[id] as Button).set_pressed_no_signal(id == view)
	var icons := view == "icons"
	list.icon_mode = ItemList.ICON_MODE_TOP if icons else ItemList.ICON_MODE_LEFT
	list.max_columns = 0 if icons else 1
	list.fixed_icon_size = Vector2i(88, 88) if icons else Vector2i(22, 22)
	list.fixed_column_width = 140 if icons else 0
	list.same_column_width = icons
	list.max_text_lines = 3 if icons else 1
	if fill:
		_fill_list()


func set_search(t: String) -> void:
	search.text = t
	_fill()


## Item `i` of the contents double-clicked: a folder opened, an asset opened in Morpheas (the browser closed).
func activate(i: int) -> void:
	var md: Dictionary = list.get_item_metadata(i)
	if md.has("folder"):
		go(md["folder"])
		return
	var e: Dictionary = md["entry"]
	m.set_meta(META_DIR, path_of(e))
	visible = false
	if e.has("model"):
		m.open_model(str(e["model"]))   # (a model of yours: opened for modelling - ECurves asks about unsaved changes first)
		return
	m.select(str(e["id"]), e["set"], e.get("emp"))
	m.set_meta(META_AT, m.model.current_name())


## What the contents show: [{folder: path} or {entry}...] in order.
func shown() -> Array:
	var out: Array = []
	for i in list.item_count:
		out.append(list.get_item_metadata(i))
	return out


func crumb_names() -> Array:
	return crumbs.get_children().filter(func(c): return c is Button).map(func(c): return (c as Button).text)


# --- Filling ------------------------------------------------------------------------------------

func _fill() -> void:
	_fill_tree()
	_fill_crumbs()
	_fill_list()


## The folders' tree (while searching: only those with assets found), the open one selected, its way open. A folder
## picked in the tree itself (its selection already the open folder - a click on it: the tree can't be cleared inside
## its own mouse selection) filled again a moment later, deferred.
func _fill_tree() -> void:
	var sel := tree.get_selected()
	if sel != null and sel.get_metadata(0) is Array and sel.get_metadata(0) == dir and not tree.has_meta("fill_due"):
		tree.set_meta("fill_due", true)
		(func():
			if is_instance_valid(tree):
				tree.remove_meta("fill_due")
				_fill_tree_now()).call_deferred()
		return
	if tree.has_meta("fill_due"):
		return   # (one on its way)
	_fill_tree_now()


func _fill_tree_now() -> void:
	_filling = true
	tree.clear()
	_tree_item(null, root, _words())
	_filling = false


func _tree_item(parent: TreeItem, f: Dictionary, words: PackedStringArray) -> void:
	var n := _under(f).filter(func(e): return _matches(e, words)).size()
	if n == 0 and not words.is_empty() and parent != null:
		return
	var it := tree.create_item(parent)
	it.set_text(0, "%s  (%d)" % [f["name"], n])
	it.set_icon(0, EditorIcons.get_icon(str(f["icon"])))
	it.set_icon_max_width(0, 20)
	it.set_metadata(0, f["path"])
	it.set_tooltip_text(0, EditorIcons.tip(str(f["name"]), "click", "%d assets in it and its folders." % n))
	var p: Array = f["path"]
	it.collapsed = not (words.size() > 0 or p.is_empty() or (dir.size() >= p.size() and dir.slice(0, p.size()) == p))
	if p == dir:
		it.select(0)
		(func(): if tree.get_selected(): tree.scroll_to_item(tree.get_selected())).call_deferred()
	for nm in f["order"]:
		_tree_item(it, f["folders"][nm], words)


## The breadcrumb: All assets > Ships > Spartan, each a button to its folder.
func _fill_crumbs() -> void:
	for c in crumbs.get_children():
		crumbs.remove_child(c)
		c.queue_free()   # (a crumb pressed is still in its signal)
	var names := [ROOT_NAME] + dir
	for i in names.size():
		if i > 0:
			crumbs.add_child(UI.label(">", 15, UI.TEXT_DIM))
		var b := Button.new()
		b.name = "Crumb%d" % i
		b.text = str(names[i])
		b.focus_mode = FOCUS_NONE
		b.add_theme_font_size_override("font_size", 15)
		b.tooltip_text = EditorIcons.tip(str(names[i]), "click", "Opens this folder.")
		EditorIcons.compact(b, 6)
		var to := dir.slice(0, i)
		b.pressed.connect(func(): go(to))
		crumbs.add_child(b)


## The open folder's subfolders and assets - or, searching, every asset found - with their turntables.
func _fill_list() -> void:
	if list == null:
		return
	var th: MorpheasThumbs = null
	if DisplayServer.get_name() != "headless":   # (the tests: no pictures)
		th = m.gen_thumbs()
		if not list.has_meta("turntables"):
			list.set_meta("turntables", true)
			th.attach(list, func(md): return MorpheasModel.gen_key(md["entry"]) if md is Dictionary and md.has("entry") else "")
		th.clear_queue(list)
	list.clear()
	var words := _words()
	var icons := view == "icons"
	var f := folder(dir)
	var assets: Array = f["assets"]
	if words.is_empty():
		for nm in f["order"]:
			var sub: Dictionary = f["folders"][nm]
			var i := list.add_item(str(nm), EditorIcons.get_icon("open"))
			list.set_item_metadata(i, {"folder": sub["path"]})
			list.set_item_tooltip(i, EditorIcons.tip(str(nm), "double-click", "A folder: %d assets." % _under(sub).size()))
	else:
		assets = _under(root).filter(func(e): return _matches(e, words))
	var current := -1
	for e: Dictionary in assets:
		var label := str(e["label"])
		var where := " > ".join(path_of(e))
		var icon := "building" if e.get("inside", false) else ("mesh" if e.has("model") else str(MorpheasModel.CAT_ICONS.get(str(e["cat"]), "morpheas")))
		var i := list.add_item(MorpheasModel._wrapped(label, 15) if icons else "%s  ·  %s" % [label, where], EditorIcons.get_icon(icon))
		list.set_item_metadata(i, {"entry": e})
		list.set_item_tooltip(i, EditorIcons.tip(label, "double-click", "%s\n%s - %s" % [e["about"], where, e["source"]]))
		if e.get("custom", false):
			list.set_item_custom_fg_color(i, Color(0.55, 1.0, 0.6))   # (yours)
		elif e.get("inside", false):
			list.set_item_custom_fg_color(i, Color(0.62, 0.86, 1.0))   # (an inside)
		if e.has("model"):
			_model_picture(i, str(e["model"]))
		elif th:
			var ad: Dictionary = MorpheasAdapters.find(m.adapters, str(e["id"]))
			if not ad.is_empty():   # (its turntable: built as this entry builds it, in the background)
				var emp: Variant = e.get("emp")
				var st: Dictionary = e["set"]
				th.icon(list, i, MorpheasModel.gen_key(e), func(): return MorpheasThumbs.make(ad, emp, st))
		if current < 0 and m.model.is_current(e):
			current = i
	if current >= 0:
		list.select(current)
		list.ensure_current_is_visible.call_deferred()
	var n_dirs := list.item_count - assets.size()
	_status.text = ("%d found" % assets.size()) if not words.is_empty() else "%s: %d folders, %d assets" % [" > ".join([ROOT_NAME] + dir), n_dirs, assets.size()]


## A model's picture on item `i` - ECurves' own pictures of its model files (made in the background, put in when made).
func _model_picture(i: int, path: String) -> void:
	var ed: Node = m.model.ed if m.model else null
	var th: Node = ed.get("_thumbs") if ed else null
	if th == null or DisplayServer.get_name() == "headless":
		return
	var file := EditTarget.read_path(path)
	var tex: Texture2D = th.get_thumb(path, file)
	if tex != null:
		list.set_item_icon(i, tex)
		return
	th.ask(path, file)
	if not th.made.is_connected(_model_made):
		th.made.connect(_model_made)


func _model_made(path: String, tex: Texture2D) -> void:
	if list == null or not is_instance_valid(list):
		return
	for i in list.item_count:
		var md: Variant = list.get_item_metadata(i)
		if md is Dictionary and (md as Dictionary).has("entry") and str((md["entry"] as Dictionary).get("model", "")) == path:
			list.set_item_icon(i, tex)
