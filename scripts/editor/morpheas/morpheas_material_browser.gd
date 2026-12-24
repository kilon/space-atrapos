extends Control
## Morpheas's Material browser (click the Materials tab's preview): every predefined ECurve material - the registry's
## (ec_materials.gd, data/ecurve/material_ids.json), the game's and yours - as a file browser like the asset browser's
## (morpheas_asset_browser.gd): the families as folders on the left (Hull, Building, Character, Creature, Nature, Flora,
## FX, Glass, Yours), the open family's materials as thumbnails on the right, a path bar and a search over them.
## Double-click a material (or Select) gives it to the selected faces (the panel's assign_to: one undo step; the tab and
## the view follow). Yours can be made, copied, renamed, deleted and saved here (the panel's library actions).
## The thumbnails: a swatch colour at once, then a lit ball each, a sheet of GRID balls drawn in one picture (one ball a
## picture took five frames each and stopped the editor to fetch it), with a bar under the contents ("Making previews
## 48 / 260"); kept in meta "mat_thumbs" of the panel and in one file on disk (PACK), each under what it's made of
## (sig_of): the next opening has them all at once. Esc or Close close it.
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
var _job := {}                 # the sheet being made: {ids, sigs, serial, task, meshes, wait, asked, img}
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
	_todo.clear()
	_keep()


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


const GRID := Vector2i(8, 5)
const CELL := 1.68             # a ball's place on the sheet (its diameter 1.6)
const PACK := "user://cache/material_previews.pack"
## What a picture depends on beside its material's own definition.
const MADE_BY := ["res://scripts/editor/morpheas/morpheas_material_browser.gd", "res://scripts/world/ecurve/ec_materials.gd", "res://scripts/world/ecurve/ec_mesher.gd",
	"res://scripts/world/models/empire_kit.gd", "res://shaders/world/ecurve/ec_material.gdshader", "res://shaders/world/ecurve/ec_glass.gdshader",
	"res://shaders/world/ecurve/ec_body.gdshaderinc", "res://shaders/world/ecurve/ec_layers.gdshaderinc", "res://shaders/world/ecurve/ec_devices.gdshaderinc",
	"res://shaders/world/ecurve/ec_pictures.gdshaderinc"]


## The sheet: a little lit world seen straight on (every ball at the same angle), its balls in rows.
func _make_sheet() -> void:
	_vp = SubViewport.new()
	_vp.name = "Sheet"
	_vp.size = GRID * THUMB * 2
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = CELL * GRID.y
	cam.position = Vector3(0, 0, 4)
	cam.far = 10.0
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
	for i in GRID.x * GRID.y:
		var b := MeshInstance3D.new()
		b.name = "Ball%d" % i
		b.rotation = Vector3(0.3, -0.5, 0)
		b.position = Vector3((i % GRID.x - (GRID.x - 1) * 0.5) * CELL, ((GRID.y - 1) * 0.5 - i / GRID.x) * CELL, 0)
		_vp.add_child(b)


func _input(ev: InputEvent) -> void:
	if visible and Keybinds.pressed(ev, "menu_back"):   # (Esc - yours to rebind)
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


## What material `id`'s picture is made of: its definition and the code that draws it - as it was, the picture kept is
## right (whatever the table's version says: that's this run's count).
static func sig_of(id: String) -> String:
	var MAT: GDScript = load("res://scripts/world/ecurve/ec_materials.gd")
	var now := Time.get_ticks_msec()
	if now - _code_at > 1000:
		_code_at = now
		_code = "|".join(MADE_BY.map(func(p): return str(FileAccess.get_modified_time(p))))
	return ("%s|%d|%s|%s" % [id, THUMB, _code, var_to_str(MAT.def_of(id))]).md5_text()


static var _code := ""
static var _code_at := -10000


## The thumbnails (id -> its picture) - those whose material is as it was when they were made; the ones of the last
## runs read in from disk the first time.
func _thumbs() -> Dictionary:
	var MAT: GDScript = load("res://scripts/world/ecurve/ec_materials.gd")
	if not panel.has_meta("mat_packed"):
		var pack := _read_pack()
		panel.set_meta("mat_packed", pack)
		panel.set_meta("mat_thumbs", {})
		panel.set_meta("mat_thumbs_v", -1)
	var all: Dictionary = panel.get_meta("mat_thumbs", {})
	if int(panel.get_meta("mat_thumbs_v", -1)) != MAT.table_version():
		panel.set_meta("mat_thumbs_v", MAT.table_version())
		var kept: Dictionary = panel.get_meta("mat_packed")
		var was: Dictionary = panel.get_meta("mat_sigs", {})
		var sigs := {}
		for id: String in MAT.all_ids():
			var s := sig_of(id)
			if kept.has(s):
				if not all.has(id) or str(was.get(id, "")) != s:
					all[id] = ImageTexture.create_from_image(Image.create_from_data(THUMB, THUMB, false, Image.FORMAT_RGBA8, kept[s]))
				sigs[id] = s
			else:
				all.erase(id)
		panel.set_meta("mat_sigs", sigs)
		panel.set_meta("mat_thumbs", all)
	return all


static func _read_pack() -> Dictionary:
	var f := FileAccess.open_compressed(PACK, FileAccess.READ, FileAccess.COMPRESSION_ZSTD) if FileAccess.file_exists(PACK) else null
	var d: Variant = f.get_var() if f != null else null
	var out := {}
	if d is Dictionary:
		for k in d:
			if k is String and d[k] is PackedByteArray and (d[k] as PackedByteArray).size() == THUMB * THUMB * 4:
				out[k] = d[k]
	return out


## New ones written: those of the materials there are now (older looks of them let go).
func _keep() -> void:
	if not has_meta("mat_new") or not is_instance_valid(panel):
		return
	remove_meta("mat_new")
	var packed: Dictionary = panel.get_meta("mat_packed", {})
	var now := {}
	var sigs: Dictionary = panel.get_meta("mat_sigs", {})
	for id in sigs:
		if packed.has(sigs[id]):
			now[sigs[id]] = packed[sigs[id]]
	panel.set_meta("mat_packed", now)
	WorkerThreadPool.add_task(func():
		DirAccess.make_dir_recursive_absolute(PACK.get_base_dir())
		var f := FileAccess.open_compressed(PACK + ".tmp", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
		if f == null:
			return
		f.store_var(now)
		f.close()
		DirAccess.rename_absolute(PACK + ".tmp", PACK), false, "material previews: kept")


func _exit_tree() -> void:
	if int(_job.get("task", -1)) >= 0:
		WorkerThreadPool.wait_for_task_completion(int(_job["task"]))
		_job = {}


## A sheet at a time: its balls' meshes made on a worker, drawn in one picture, the picture fetched without waiting for
## it, cut up on a worker, shown.
func _process(_dt: float) -> void:
	if DisplayServer.get_name() == "headless" or (not visible and _job.is_empty()):
		return
	if _job.is_empty():
		if _todo.is_empty():
			if bar.visible:
				bar.visible = false
				status.text = "%d materials" % _ids.size()
				_keep()
			return
		_start()
		return
	if int(_job["task"]) >= 0:
		if not WorkerThreadPool.is_task_completed(int(_job["task"])):
			return
		WorkerThreadPool.wait_for_task_completion(int(_job["task"]))
		_job["task"] = -1
		if _job.has("cut"):
			_show_cut()
		else:
			_draw_sheet()
		return
	_job["wait"] = int(_job["wait"]) - 1
	if int(_job["wait"]) > 0:
		return
	if not _job["asked"]:
		_job["asked"] = true
		_fetch(_job)
	var img: Image = _job["img"]
	if img == null:
		return   # (on its way from the GPU)
	var n := (_job["ids"] as Array).size()
	var cut: Array = []
	_job["cut"] = cut
	_job["task"] = WorkerThreadPool.add_task(func():
		for i in n:
			var one := img.get_region(Rect2i(Vector2i(i % GRID.x, i / GRID.x) * THUMB * 2, Vector2i.ONE * THUMB * 2))
			var blank := one.is_invisible()
			one.resize(THUMB, THUMB, Image.INTERPOLATE_BILINEAR)
			cut.append(null if blank else one), false, "material previews: cut")


func _show_cut() -> void:
	var ids: Array = _job["ids"]
	var sigs: Array = _job["sigs"]
	var cut: Array = _job["cut"]
	_job = {}
	var all := _thumbs()
	var packed: Dictionary = panel.get_meta("mat_packed", {})
	var rows: Dictionary = panel.get_meta("mat_sigs", {})
	for i in ids.size():
		var id: String = ids[i]
		if cut[i] == null:   # (nothing there: not kept - its swatch stays)
			continue
		var tex := ImageTexture.create_from_image(cut[i])
		all[id] = tex
		packed[sigs[i]] = (cut[i] as Image).get_data()
		rows[id] = sigs[i]
		var at := _ids.find(id)
		if at >= 0 and at < list.item_count and str(list.get_item_metadata(at)) == id:
			list.set_item_icon(at, tex)
	panel.set_meta("mat_sigs", rows)
	set_meta("mat_new", true)
	bar.max_value = maxi(_total, 1)
	bar.value = _total - _todo.size()
	status.text = "Making previews %d / %d" % [_total - _todo.size(), _total]


func _start() -> void:
	var MAT: GDScript = load("res://scripts/world/ecurve/ec_materials.gd")
	if panel._ball_mesh == null:
		panel._update_preview()
	if panel._ball_mesh == null:
		_todo.clear()
		return
	var ids: Array = _todo.slice(0, GRID.x * GRID.y)
	_todo = _todo.slice(ids.size())
	var nums := ids.map(func(id): return MAT.number_of(id))
	MAT.table()
	var from: int = MAT.number_of("default")
	var base: Mesh = panel._ball_mesh
	var P: GDScript = panel.get_script()
	var meshes: Array = []
	_job = {"ids": ids, "sigs": ids.map(func(id): return sig_of(id)), "meshes": meshes, "wait": 2, "asked": false, "img": null}
	_job["task"] = WorkerThreadPool.add_task(func():
		meshes.append_array(P.recoded_many(base, from, nums)), false, "material previews: balls")


func _draw_sheet() -> void:
	var MAT: GDScript = load("res://scripts/world/ecurve/ec_materials.gd")
	if _vp == null or not _vp.has_node("Ball1"):
		_make_sheet()
	var ids: Array = _job["ids"]
	for i in GRID.x * GRID.y:
		var b := _vp.get_node("Ball%d" % i) as MeshInstance3D
		b.visible = i < ids.size()
		if not b.visible:
			b.mesh = null
			continue
		var id: String = ids[i]
		b.mesh = _job["meshes"][i]
		var want: String = MAT.palette_kind_for(id)
		var kind := "hull" if want == "hull" else want
		b.material_override = MAT.palette_mat("minoa" if kind != "char" else "minoan", ("glass" if kind == "hull" else kind + "_glass") if MAT.is_glass(id) else kind)
	_job["meshes"] = []
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _fetch(job: Dictionary) -> void:
	var rd := RenderingServer.get_rendering_device()
	var rid := RenderingServer.texture_get_rd_texture(_vp.get_texture().get_rid()) if rd != null else RID()
	var fmt := rd.texture_get_format(rid) if rid.is_valid() else null
	if fmt != null and fmt.format in [RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM, RenderingDevice.DATA_FORMAT_R8G8B8A8_SRGB]:
		var w := fmt.width
		var h := fmt.height
		if rd.texture_get_data_async(rid, 0, func(data: PackedByteArray):
				job["img"] = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data) if data.size() == w * h * 4 else Image.create_empty(w, h, false, Image.FORMAT_RGBA8)) == OK:
			return
	var img := _vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	job["img"] = img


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
