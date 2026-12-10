extends Control
## Morpheas's Material browser (click the Materials tab's preview): every predefined ECurve material - the registry's
## (ec_materials.gd, data/ecurve/material_ids.json), the game's and yours - as a file browser like the asset browser's
## (morpheas_asset_browser.gd): the families as folders on the left (Hull, Building, Character, Creature, Nature, Flora,
## FX, Glass, Yours), the open family's materials as thumbnails on the right, a path bar and a search over them.
## Double-click a material (or Select) gives it to the selected faces (the panel's assign_to: one undo step; the tab and
## the view follow). Yours can be made, copied, renamed, deleted and saved here (the panel's library actions).
## The thumbnails: a swatch colour at once, then a lit ball each made in the background, one per few frames, with a bar
## under the contents ("Making previews 12 / 60"); kept in meta "mat_thumbs" of the panel. Esc or Close close it.
## Over the game's window (a child of it, named MaterialBrowser). No class_name.
##   var b = load("res://scripts/editor/morpheas/morpheas_material_browser.gd").open(panel)
##   b.go("Hull"); b.shown() -> ids; b.set_search("gold"); b.select_id(id); b.assign_selected()

const NODE_NAME := "MaterialBrowser"
const ROOT := "All materials"
const FAMILIES := ["Hull", "Building", "Character", "Creature", "Nature", "Flora", "FX", "Glass", "Yours"]
const THUMB := 72

var panel: Control
var dir := ROOT
var tree: Tree
var list: ItemList
var search: LineEdit
var crumbs: HBoxContainer
var bar: ProgressBar
var status: Label
var _ids := PackedStringArray()
var _filling := false
var _vp: SubViewport
var _ball: MeshInstance3D
var _job := {}                 # the thumbnail being made: {id, wait}
var _todo: Array = []
var _total := 0


static func open(pn: Control) -> Control:
	var host: Node = pn.ed.get_window() if pn.ed and pn.ed.is_inside_tree() else null
	if host == null:
		return null
	var b: Control = host.get_node_or_null(NODE_NAME)
	if b == null:
		b = load("res://scripts/editor/morpheas/morpheas_material_browser.gd").new()
		b.name = NODE_NAME
		b.panel = pn
		b.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		host.add_child(b)
		b._build()
	b.panel = pn
	b.visible = true
	host.move_child(b, -1)
	b.refresh()
	return b


func hide_browser() -> void:
	visible = false
	_job = {}
	_todo.clear()


static func family_of(id: String) -> String:
	var MAT: GDScript = load("res://scripts/world/ecurve/ec_materials.gd")
	if MAT.mine_ids().has(id):
		return "Yours"
	if MAT.is_glass(id):
		return "Glass"
	match id.get_slice(".", 0):
		"building":
			return "Building"
		"char":
			return "Character"
		"creature", "monster":
			return "Creature"
		"nature":
			return "Nature"
		"flora":
			return "Flora"
		"fx":
			return "FX"
	return "Hull"


func _build() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var vs := get_viewport_rect().size
	var want := Vector2(1000, 640)
	if vs.x > 0 and vs.y > 0:
		want = Vector2(minf(want.x, vs.x * 0.92), minf(want.y, vs.y * 0.9))
	var box := UI.modal(self, NeonTheme.HEAD, want)
	box.add_theme_constant_override("separation", 8)
	var head := HBoxContainer.new()
	head.add_child(UI.label("Materials", 24, NeonTheme.HEAD))
	head.add_child(UI.spacer())
	var x := Button.new()
	x.name = "Close"
	EditorIcons.small(x, "close", EditorIcons.tip("Close", "Esc", "Closes the browser: the materials unchanged."), 34)
	x.pressed.connect(hide_browser)
	head.add_child(x)
	box.add_child(head)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	box.add_child(top)
	crumbs = HBoxContainer.new()
	crumbs.name = "Crumbs"
	crumbs.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(crumbs)
	search = LineEdit.new()
	search.name = "Search"
	search.placeholder_text = "Find a material..."
	search.custom_minimum_size.x = 220
	search.clear_button_enabled = true
	search.add_theme_font_size_override("font_size", 15)
	search.tooltip_text = EditorIcons.tip("Find a material", "", "Every family searched: the materials whose id has these letters.")
	search.text_changed.connect(func(_t): _fill())
	top.add_child(search)
	var split := HSplitContainer.new()
	split.size_flags_vertical = SIZE_EXPAND_FILL
	split.split_offset = 200
	box.add_child(split)
	tree = Tree.new()
	tree.name = "Folders"
	tree.custom_minimum_size.x = 190
	tree.hide_root = true
	tree.add_theme_font_size_override("font_size", 15)
	tree.item_selected.connect(func():
		var it := tree.get_selected()
		if it and not _filling:
			go(str(it.get_metadata(0))))
	split.add_child(tree)
	list = ItemList.new()
	list.name = "Contents"
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.size_flags_vertical = SIZE_EXPAND_FILL
	list.icon_mode = ItemList.ICON_MODE_TOP
	list.max_columns = 0
	list.fixed_icon_size = Vector2i(THUMB, THUMB)
	list.same_column_width = true
	list.add_theme_font_size_override("font_size", 14)
	list.item_activated.connect(func(_i): assign_selected())
	list.item_selected.connect(func(i): _say_sel(str(list.get_item_metadata(i))))
	split.add_child(list)
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 4)
	box.add_child(acts)
	var sel := Button.new()
	sel.name = "Select"
	EditorIcons.dress(sel, "apply", EditorIcons.tip("Select", "", "Gives the picked material to the selected faces (or, with none, to the whole object). Double-click does the same."), "Select")
	sel.pressed.connect(assign_selected)
	acts.add_child(sel)
	for b: Array in [["New", "new", "A new material of yours (a solid layer)."], ["Duplicate", "duplicate", "A copy of the picked material, yours to change."],
			["Rename", "rename", "The picked material of yours renamed."], ["Delete", "delete", "Your picked material deleted - a game material back to its own look."],
			["Save", "save", "Your materials written (data/ecurve/materials.json)."]]:
		var btn := Button.new()
		btn.name = str(b[0])
		EditorIcons.small(btn, str(b[1]), EditorIcons.tip(str(b[0]), "", str(b[2])))
		btn.pressed.connect(_action.bind(str(b[0])))
		acts.add_child(btn)
	acts.add_child(UI.spacer())
	status = UI.label("", 14, UI.TEXT_DIM)
	acts.add_child(status)
	bar = ProgressBar.new()
	bar.name = "Progress"
	bar.custom_minimum_size = Vector2(0, 18)
	bar.show_percentage = false
	bar.tooltip_text = EditorIcons.tip("Previews", "", "The thumbnails being made in the background.")
	box.add_child(bar)
	_make_ball()


func _make_ball() -> void:
	_vp = SubViewport.new()
	_vp.size = Vector2i(THUMB * 2, THUMB * 2)
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0, 2.4)
	cam.fov = 40.0
	_vp.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, -0.6, 0)
	sun.light_energy = 1.5
	_vp.add_child(sun)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.6, 0.7)
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = e
	_vp.add_child(we)
	_ball = MeshInstance3D.new()
	_ball.rotation = Vector3(0.3, -0.5, 0)
	_vp.add_child(_ball)


func _input(ev: InputEvent) -> void:
	if visible and ev is InputEventKey and ev.pressed and (ev as InputEventKey).keycode == KEY_ESCAPE:
		hide_browser()
		get_viewport().set_input_as_handled()


# --- the folders and the materials ---------------------------------------------------------------------------

func refresh() -> void:
	search.text = ""
	_fill_tree()
	go(dir if dir == ROOT or FAMILIES.has(dir) else ROOT)


func _fill_tree() -> void:
	_filling = true
	tree.clear()
	var r := tree.create_item()
	var all := tree.create_item(r)
	all.set_text(0, ROOT)
	all.set_metadata(0, ROOT)
	for f in FAMILIES:
		var it := tree.create_item(r)
		it.set_text(0, f)
		it.set_metadata(0, f)
	_filling = false


func go(d: String) -> void:
	dir = d
	_filling = true
	var it := tree.get_root().get_first_child() if tree.get_root() else null
	while it:
		if str(it.get_metadata(0)) == d:
			it.select(0)
		it = it.get_next()
	_filling = false
	_fill_crumbs()
	_fill()


func _fill_crumbs() -> void:
	for c in crumbs.get_children():
		c.queue_free()
	var path: Array = [ROOT] if dir == ROOT else [ROOT, dir]
	for i in path.size():
		if i > 0:
			crumbs.add_child(UI.label(">", 15, UI.TEXT_DIM))
		var b := Button.new()
		b.text = str(path[i])
		b.flat = true
		b.add_theme_font_size_override("font_size", 15)
		b.tooltip_text = EditorIcons.tip(str(path[i]), "", "Open this folder.")
		var d := str(path[i])
		b.pressed.connect(func(): go(d))
		crumbs.add_child(b)


func set_search(t: String) -> void:
	search.text = t
	_fill()


func shown() -> PackedStringArray:
	return _ids


func _fill() -> void:
	var MAT: GDScript = load("res://scripts/world/ecurve/ec_materials.gd")
	var words := search.text.strip_edges()
	_ids = PackedStringArray()
	for id in MAT.all_ids():
		if id.begins_with("test."):
			continue
		if words != "" and not id.containsn(words):
			continue
		if words == "" and dir != ROOT and family_of(id) != dir:
			continue
		_ids.append(id)
	list.clear()
	var thumbs := _thumbs()
	var pc: Dictionary = MAT.palette_of(panel.pal[0], panel.pal[1])
	_todo.clear()
	for id in _ids:
		var tex: Texture2D = thumbs.get(id)
		var i := list.add_item(id.get_slice(".", 1) if id.contains(".") and words == "" else id, tex if tex else panel._swatch_icon(id, pc))
		list.set_item_metadata(i, id)
		list.set_item_tooltip(i, id)
		if tex == null:
			_todo.append(id)
		if id == panel.picked:
			list.select(i)
	_total = _todo.size()
	status.text = "%d materials" % _ids.size()
	bar.visible = _total > 0 and DisplayServer.get_name() != "headless"


## The thumbnails kept on the panel (cleared when the table changed: a material edited).
func _thumbs() -> Dictionary:
	var MAT: GDScript = load("res://scripts/world/ecurve/ec_materials.gd")
	if int(panel.get_meta("mat_thumbs_v", -1)) != MAT.table_version():
		panel.set_meta("mat_thumbs", {})
		panel.set_meta("mat_thumbs_v", MAT.table_version())
	return panel.get_meta("mat_thumbs", {})


func _process(_dt: float) -> void:
	if not visible or DisplayServer.get_name() == "headless" or _ball == null:
		return
	if _job.is_empty():
		if _todo.is_empty():
			bar.visible = false
			return
		var id: String = _todo.pop_front()
		_start(id)
		return
	_job["wait"] = int(_job["wait"]) - 1
	if int(_job["wait"]) > 0:
		return
	var img := _vp.get_texture().get_image()
	var id2: String = _job["id"]
	_job = {}
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if img != null:
		img.resize(THUMB, THUMB, Image.INTERPOLATE_BILINEAR)
		var tex := ImageTexture.create_from_image(img)
		_thumbs()[id2] = tex
		var at := _ids.find(id2)
		if at >= 0 and at < list.item_count and str(list.get_item_metadata(at)) == id2:
			list.set_item_icon(at, tex)
	bar.max_value = maxi(_total, 1)
	bar.value = _total - _todo.size()
	status.text = "Making previews %d / %d" % [_total - _todo.size(), _total]


func _start(id: String) -> void:
	var MAT: GDScript = load("res://scripts/world/ecurve/ec_materials.gd")
	if panel._ball_mesh == null:
		panel._update_preview()
	if panel._ball_mesh == null:
		return
	_ball.mesh = panel.recoded(panel._ball_mesh, MAT.number_of("default"), MAT.number_of(id))
	var want: String = MAT.palette_kind_for(id)
	var kind := "hull" if want == "hull" else want
	var name_ := "minoa" if kind != "char" else "minoan"
	_ball.material_override = MAT.palette_mat(name_, ("glass" if kind == "hull" else kind + "_glass") if MAT.is_glass(id) else kind)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_job = {"id": id, "wait": 3}


# --- choosing ------------------------------------------------------------------------------------------------

func _say_sel(id: String) -> void:
	status.text = id


func selected_id() -> String:
	var s := list.get_selected_items()
	return str(list.get_item_metadata(s[0])) if not s.is_empty() else ""


func select_id(id: String) -> void:
	for i in list.item_count:
		if str(list.get_item_metadata(i)) == id:
			list.select(i)
			_say_sel(id)
			return


## The picked material given to the selected faces (one undo step); the browser closes.
func assign_selected() -> void:
	var id := selected_id()
	if id == "":
		return
	panel.assign_to(panel._part(), id)
	panel.pick(id)
	hide_browser()


func _action(what: String) -> void:
	if what == "Rename":
		var id := selected_id()
		if not load("res://scripts/world/ecurve/ec_materials.gd").mine_ids().has(id):
			status.text = "Only your own materials are renamed."
			return
		var dlg := ConfirmationDialog.new()
		dlg.title = "Rename " + id
		var le := LineEdit.new()
		le.text = id.get_slice(".", 1)
		le.add_theme_font_size_override("font_size", 15)
		dlg.add_child(le)
		dlg.confirmed.connect(func():
			panel.rename_mine(id, le.text)
			dlg.queue_free()
			_fill())
		dlg.canceled.connect(dlg.queue_free)
		add_child(dlg)
		dlg.popup_centered(Vector2i(320, 110))
		return
	if what in ["Duplicate", "Delete"] and selected_id() != "":
		panel.pick(selected_id())
	panel._library_action(what)
	_fill()
	select_id(panel.picked)
