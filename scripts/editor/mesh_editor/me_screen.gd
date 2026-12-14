@abstract
extends "res://scripts/editor/mesh_editor/me_input.gd"
## MeshEditor 6/7 - the screen: its layout (left browser, toolbar, right tabs), the wireframe, the browsers' tooltips and
## the models browser's categories.
## MeshEditor is one class in a chain of files, each extending the one before (scripts/editor/mesh_editor/):
## me_base < me_model < me_files < me_edit < me_input < me_screen < mesh_editor.gd - the class the scene uses.
## A function may call any in its own file or below; one defined higher up but called lower down is declared
## @abstract at the end of me_base.

# --- building the screen ------------------------------------------------------------

func _build() -> void:
	var col: VBoxContainer
	if embedded:
		col = VBoxContainer.new()
		col.set_anchors_preset(Control.PRESET_FULL_RECT)
		col.add_theme_constant_override("separation", 4)
		add_child(col)
	else:
		col = TalosNav.wrap(UI.modal(self, ACCENT, Vector2.ZERO, true), "mesh", func(id): TalosNav.go(get_tree(), id, guard))
	shape_tools = ShapeTools.new()
	add_child(shape_tools)
	shape_tools.setup(self)
	mods = MeshMods.new()
	mods.name = "MeshMods"
	add_child(mods)
	mods.setup(self)
	mat_tools = MaterialTools.new()
	add_child(mat_tools)
	mat_tools.setup(self)
	mesh_ops = MeshOps.new()
	add_child(mesh_ops)
	mesh_ops.setup(self)
	deform = DeformTools.new()
	add_child(deform)
	deform.setup(self)
	ref_images = RefImages.new()
	add_child(ref_images)
	ref_images.setup(self)
	curve_tools = CurveTools.new()
	add_child(curve_tools)
	curve_tools.setup(self)
	var hn := TalosNav.header("ECURVES", "", ACCENT)
	var header: HBoxContainer = hn[0]
	_note = hn[1]
	header.add_child(_btn("New model", "new", Keybinds.ref("talos_new"), "An empty model: add primitives to it (the panel on the right).", func(): _ask_unsaved(func(): new_model())))
	header.add_child(_btn("Import from disk", "open", Keybinds.ref("ec_import"), "Opens a .glb, .gltf or .obj file from anywhere on this computer (save it into the game or your mod with Save as).", _import))
	_save_btn = _btn("Save", "save", Keybinds.ref("talos_save"), "Saves the model as glb where it was opened from.\nMirror modifiers are applied into the saved meshes; skeleton, skin and animations are kept.", func(): save())
	header.add_child(_save_btn)
	header.add_child(_btn("Save as", "export", Keybinds.ref("ec_save_as"), "Saves the model as another file (glb), picked in a file browser - any folder; a name that's\nthere is overwritten. That file is the model's from then on.", save_as))
	_revert_btn = _btn("Revert to original", "m_revert", "", "Deletes this model's variants and opens the original again - the game uses the original\nagain at once.", func(): revert_to_original())
	header.add_child(_revert_btn)
	_variant_opt = OptionButton.new()
	_variant_opt.focus_mode = Control.FOCUS_NONE
	_variant_opt.fit_to_longest_item = false
	_variant_opt.custom_minimum_size.x = 150
	_variant_opt.add_theme_font_size_override("font_size", 14)
	_variant_opt.tooltip_text = "Variants: versions of your override of this model.\nThe latest is the active one - the game uses it. Pick one to open it (Original: the game's own, kept as it was)."
	_variant_opt.item_selected.connect(func(i): open_variant(_variant_opt.get_item_id(i)))
	header.add_child(_variant_opt)
	_variant_btns = [
		_btn("Add variant", "add", "", "A new variant of this model, starting from the original - the latest, so the game uses it.\nSave to keep your edits in it.", func(): add_variant()),
		_btn("Duplicate variant", "duplicate", "", "A copy of the open variant (with your unsaved edits) as a new variant - the latest, so the game uses it.\nAn older variant duplicated becomes the active one again.", func(): duplicate_variant()),
		_btn("Erase variant", "delete", "", "Deletes the open variant (asks first). If it was the latest, the one before it becomes active; none left - the original.", func(): erase_variant())]
	for b in _variant_btns:
		header.add_child(b)
	# (Undo / Redo: the header's own, after its tools' switcher - TalosNav's, acting on undo_steps / undo / redo)
	header.add_child(EditorIcons.docs_button(self, "mesh"))
	if host == null:
		col.add_child(header)   # (hosted: the host takes its actions into its own header - ecurves_take)
	_header = header
	_col = col

	# The panels: models and parts | the view | the part's panel - each split dragged to any size
	# (the sizes kept: user://editor_layout.cfg).
	var body := _split("body", false)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	_left_panel = _build_left()
	body.add_child(_left_panel)
	var rest := _split("rest", false)
	rest.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(rest)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 3)
	rest.add_child(mid)
	_build_toolbar(mid)
	_right_btn = _panel_toggle("m_panel_right", "Right panel", Keybinds.ref("ec_right_panel"), "Shows or hides the right panel (the ECurve object, edit mesh, booleans, shapes, mirror, material).", func(): set_right_panel(not right_shown))
	# (the panels' toggles: in the view's corner, under its maximise button)
	view = MeshView.new()
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.custom_minimum_size = Vector2(320, 240) if host == null else Vector2(240, 180)
	view.tooltip_text = ""
	view.clip_contents = true   # (its lines - an axis, the gizmo, the knife - kept inside the view)
	view.gui_input.connect(_view_input)
	view.set_drag_forwarding(Callable(), _can_drop_shape, _drop_shape)   # (a shape dragged in from the Shapes tab)
	view.mouse_exited.connect(func():
		_mouse = view.size * 0.5
		if _focus != Vector3.INF and _drag == "" and xf.is_empty():
			_focus = Vector3.INF
			_overlays())
	mid.add_child(view)
	curve_tools.attach(view)
	# the view's maximise button, in its top-right corner
	_max_btn = Button.new()
	_max_btn.icon = EditorIcons.get_icon("m_maximize")
	_max_btn.focus_mode = Control.FOCUS_NONE
	_max_btn.tooltip_text = EditorIcons.tip("Maximise the view", Keybinds.ref("ec_maximize"), "The 3D view fills the screen: the side panels, the toolbar and Talos's header and rail hidden.\nAgain: everything back.")
	_max_btn.anchor_left = 1.0
	_max_btn.anchor_right = 1.0
	_max_btn.offset_left = -40
	_max_btn.offset_right = -6
	_max_btn.offset_top = 6
	_max_btn.offset_bottom = 38
	_max_btn.pressed.connect(func(): set_maximized(not maximized))
	IconAnim.attach(_max_btn, "m_maximize")
	view.add_child(_max_btn)
	for i in 2:
		var b: Button = [_left_btn, _right_btn][i]
		b.anchor_left = 1.0
		b.anchor_right = 1.0
		b.offset_left = -40
		b.offset_right = -6
		b.offset_top = 42 + i * 36
		b.offset_bottom = 74 + i * 36
		view.add_child(b)
	_right_panel = _build_right()
	rest.add_child(_right_panel)
	UI.scale_fonts(col, "menu", 1.0)
	hide_menu_twins()
	_update_ui()
	_load_layout.call_deferred()
var _splits := {}       # name -> SplitContainer


## A split (`vertical`: one above the other) whose divider is dragged to resize its two sides.
func _split(name: String, vertical: bool) -> SplitContainer:
	var sp: SplitContainer = VSplitContainer.new() if vertical else HSplitContainer.new()
	sp.name = "Split_" + name
	sp.add_theme_constant_override("separation", 6)
	sp.dragger_visibility = SplitContainer.DRAGGER_VISIBLE
	sp.tooltip_text = ""
	sp.dragged.connect(func(_o): _split_dragged(name))
	_splits[name] = sp
	return sp


## A divider dragged: a side panel pulled well past its smallest size collapses (as its toolbar
## toggle does - which brings it back); otherwise the sizes are kept.
const COLLAPSE_PAST := 48.0


func _split_dragged(name: String) -> void:
	var mx := get_global_mouse_position().x
	if name == "body" and _left_panel and _left_panel.visible:
		var want := mx - _left_panel.global_position.x
		if want < _left_panel.get_combined_minimum_size().x - COLLAPSE_PAST:
			set_left_panel(false)
			return
	elif name == "rest" and _right_panel and _right_panel.visible:
		var want := _right_panel.global_position.x + _right_panel.size.x - mx
		if want < _right_panel.get_combined_minimum_size().x - COLLAPSE_PAST:
			set_right_panel(false)
			return
	_save_layout()


func _load_layout() -> void:
	var c := ConfigFile.new()
	c.load(LAYOUT)
	set_list_view(str(c.get_value("mesh", "list_view", "icons")))
	gizmo_on = bool(c.get_value("mesh", "gizmo", false))
	move_mode = str(c.get_value("mesh", "move_mode", "smart"))
	for k in _move_btns:
		(_move_btns[k] as Button).set_pressed_no_signal(k == move_mode)
	left_shown = bool(c.get_value("mesh", "left_shown", true))
	right_shown = bool(c.get_value("mesh", "right_shown", true))
	_apply_panels()
	if _gizmo_btn:
		_gizmo_btn.set_pressed_no_signal(gizmo_on)
	_sync_gizmo()
	set_left_tab(str(c.get_value("mesh", "left_tab", "models")))
	if not c.has_section_key("mesh", "left") and _splits.has("left"):
		(_splits["left"] as SplitContainer).split_offset = 260   # (at first: the models list the taller - few parts)
	for n in _splits:
		if c.has_section_key("mesh", n):
			(_splits[n] as SplitContainer).split_offset = int(c.get_value("mesh", n))


func _save_layout() -> void:
	var c := ConfigFile.new()
	c.load(LAYOUT)
	for n in _splits:
		c.set_value("mesh", n, (_splits[n] as SplitContainer).split_offset)
	c.save(LAYOUT)


func _build_left() -> Control:
	var split := _split("left", true)
	split.custom_minimum_size.x = 160
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 160
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 3)
	split.add_child(left)
	var lower := VBoxContainer.new()
	lower.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lower.add_theme_constant_override("separation", 3)
	split.add_child(lower)
	var mh := HBoxContainer.new()
	mh.name = "LeftTabs"
	for t in [["models", "mesh", "Models", "The game's models (a mod's characters, art/*_3d/, first) and every .glb, .gltf, .obj and mesh resource\nin the game (and your mod) - and yours. Double-click one to open it; hover one: its picture, big."],
			["shapes", "m_shapes", "Primitives", "The primitives, in two subtabs: ECurves - box, cylinder, prism, cone, sphere, torus as ECurve\nsolids (each made of its edges: reshape them and it follows); Mesh - plane, box, cylinder, prism,\ncone, sphere, torus as mesh objects (Tab: their vertices, edges and faces - extrude, inset, knife...).\nDouble-click one to add it, or drag it into the view."],
			["materials", "m_materials", "Material library", "Every material: the open model's, the characters', the game's looks and your own, as balls.\nClick one to edit it (the MATERIAL panel), double-click it to give it to the selected surface\nor faces, or drag it onto a surface in the view.", "Materials"]]:
		mh.add_child(_left_tab_button(t[0], t[1], t[2], t[3], t[4] if t.size() > 4 else t[2]))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mh.add_child(gap)
	for v in [["icons", "m_icons", "Icons", "Every model as a picture of it (drawn once, in the background)."],
			["details", "m_list", "Details", "Every model by its path, with a small picture."]]:
		var b := Button.new()
		b.icon = EditorIcons.get_icon(v[1])
		IconAnim.attach(b, v[1])
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = EditorIcons.tip(v[2], "", v[3])
		b.name = "View_" + v[0]
		b.pressed.connect(func(): set_list_view(v[0]))
		_view_btns[v[0]] = b
		mh.add_child(b)
	left.add_child(mh)
	_filter = LineEdit.new()
	_filter.placeholder_text = "Find a model..."
	_filter.add_theme_font_size_override("font_size", 14)
	_filter.text_changed.connect(func(_t): _fill_files())
	_filter.tooltip_text = EditorIcons.tip("Find a model", "", "Narrows the list to the files whose path has these words.")
	_models_box = VBoxContainer.new()
	_models_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_models_box.add_theme_constant_override("separation", 3)
	left.add_child(_models_box)
	_models_box.add_child(_filter)
	_files = ItemList.new()
	_files.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_files.focus_mode = Control.FOCUS_NONE
	_files.add_theme_font_size_override("font_size", 14)
	_files.tooltip_text = ""   # (the list's own tooltip: on its tab - over the list, each model's own)
	_files.set_meta("tip_on_tab", "models")
	_files.item_activated.connect(func(i): open(str(_files.get_item_metadata(i))))
	_files.item_selected.connect(func(i): fill_variant_browser(str(_files.get_item_metadata(i))))
	_files.set_drag_forwarding(_drag_model, Callable(), Callable())   # (an ECurve object dragged into the view: added there)
	_models_box.add_child(_files)
	shape_tools.browser.visible = false
	left.add_child(shape_tools.browser)
	var prims: Control = load("res://scripts/editor/mesh/primitive_browser.gd").new()
	prims.name = "PrimitiveBrowser"
	prims.visible = false
	prims.set("ct", curve_tools)
	left.add_child(prims)
	set_meta("prims", prims)
	mat_tools.browser.visible = false
	left.add_child(mat_tools.browser)
	lower.add_child(EditorIcons.tipped(UI.section("VARIANTS"), EditorIcons.tip("Variants", "double-click", "The variants of the ECurve object picked above (or the open one): the original and each saved\nvariant (the latest is the one the game uses). Double-click one to open it.")))
	var vb := ItemList.new()
	vb.name = "VariantBrowser"
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.custom_minimum_size.y = 80
	vb.focus_mode = Control.FOCUS_NONE
	vb.add_theme_font_size_override("font_size", 14)
	vb.tooltip_text = EditorIcons.tip("Variants", "double-click", "Double-click a variant to open it.")
	vb.item_activated.connect(func(i):
		var d: Array = vb.get_item_metadata(i)
		if str(d[0]) == path:
			open_variant(int(d[1]))
		else:
			_ask_unsaved(func(): _open(str(d[0]), int(d[1]))))
	lower.add_child(vb)
	set_meta("variant_browser", vb)
	_parts = Tree.new()
	_parts.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_parts.custom_minimum_size.y = 80
	_parts.hide_root = true
	_parts.columns = 1
	_parts.focus_mode = Control.FOCUS_NONE
	_parts.add_theme_font_size_override("font_size", 14)
	_parts.tooltip_text = ""   # (each row its own tooltip - none for the list as a whole)
	_parts.set_meta("tip_fn", _parts.get_tooltip)   # (PinTips: the row's under the mouse)
	_parts.select_mode = Tree.SELECT_MULTI
	_parts.multi_selected.connect(func(it: TreeItem, _c, on: bool):
		if _syncing:
			return
		if on and it.get_metadata(0) is MeshInstance3D:
			_tree_active = it.get_metadata(0)
		if not _tree_due:
			_tree_due = true
			_sync_tree_selection.call_deferred())
	_parts.button_clicked.connect(func(it: TreeItem, _c, _id, _mb):
		var n: Node3D = it.get_metadata(0)
		n.visible = not n.visible
		_place_ghosts()
		_fill_parts()
		view.request())
	_parts.visible = false   # (never shown: the model's layers and objects are Morpheas's Tools > Layers - this list kept for its state)
	lower.add_child(_parts)
	return split


## A tab button of the left browser: `id`'s icon (and its word, on its own - hosted: the icon only).
func _left_tab_button(id: String, icon: String, title: String, help: String, label: String) -> Button:
	var tb := UI.button("", func(): pass, 14)
	tb.toggle_mode = true
	tb.focus_mode = Control.FOCUS_NONE
	EditorIcons.dress(tb, icon, EditorIcons.tip(title, "", help), label)
	if host != null:
		EditorIcons.small(tb, icon, tb.tooltip_text)
	tb.name = "Tab_" + id
	tb.pressed.connect(func(): set_left_tab(id))
	_tab_btns[id] = tb
	return tb


## A tab of the host's in the left browser (Morpheas: its generators): its button `at` among the tabs,
## `content` shown under them in place of the models while it's picked (set_left_tab). Again with the same
## id (a live rebuild): the old one replaced.
func add_left_tab(id: String, icon: String, title: String, help: String, content: Control, at := 0) -> void:
	if _models_box == null:
		return
	var extra: Dictionary = get_meta("extra_tabs", {})
	if extra.has(id) and is_instance_valid(extra[id]):
		(extra[id] as Node).queue_free()
	if _tab_btns.has(id) and is_instance_valid(_tab_btns[id]):
		(_tab_btns[id] as Node).queue_free()
	var mh := _left_panel.find_child("LeftTabs", true, false) as Control
	var tb := _left_tab_button(id, icon, title, help, title)
	mh.add_child(tb)
	mh.move_child(tb, at)
	content.visible = left_tab == id
	var left := _models_box.get_parent()
	left.add_child(content)
	left.move_child(content, _models_box.get_index() + 1)
	extra[id] = content
	set_meta("extra_tabs", extra)


## The ECurve conversion's progress, at the foot of the left panel (outside the view): a bar and what's
## being made - shown only while solids are being converted (or a dropped object read).
func update_convert_bar() -> void:
	var ct = curve_tools
	var st: Dictionary = ct.convert_progress() if ct else {}
	var reading := has_meta("drop_job")
	var box: Control = get_meta("convert_bar") if has_meta("convert_bar") and is_instance_valid(get_meta("convert_bar")) else null
	if st.is_empty() and not reading:
		if box and box.visible:
			box.visible = false
		return
	if box == null:
		if _parts == null or _parts.get_parent() == null:
			return
		box = VBoxContainer.new()
		box.name = "ConvertProgress"
		box.add_theme_constant_override("separation", 2)
		var l := UI.label("", 14, UI.TEXT_DIM)
		l.name = "What"
		l.clip_text = true
		box.add_child(l)
		var l2 := UI.label("", 14)
		l2.name = "Stage"
		l2.clip_text = true
		box.add_child(l2)
		var bar := ProgressBar.new()
		bar.name = "Bar"
		bar.min_value = 0.0
		bar.max_value = 1.0
		bar.custom_minimum_size.y = 14
		bar.show_percentage = false
		box.add_child(bar)
		box.tooltip_text = EditorIcons.tip("Making ECurve objects", "", "The model's meshes being made ECurve objects - their edges traced, a mesh of quads made\nbetween them - in the background: keep working meanwhile.")
		_parts.get_parent().add_child(box)
		set_meta("convert_bar", box)
	box.visible = true
	var lab: Label = box.get_node("What")
	var lab2: Label = box.get_node("Stage")
	var pb: ProgressBar = box.get_node("Bar")
	if reading and st.is_empty():
		lab.text = "Reading %s..." % str(get_meta("drop_job")[2]).get_file()
		lab2.text = ""
		pb.value = 0.05
		return
	lab.text = "Making ECurve objects: %d of %d" % [int(st["index"]) + 1, int(st["total"])]
	lab2.text = "%s - %s" % [st["name"], st["stage"]]
	pb.value = (float(st["index"]) + float(st["frac"])) / maxf(1.0, float(st["total"]))


## The variant browser filled for the ECurve object at `res_path`: its original and its variants.
func fill_variant_browser(res_path := "") -> void:
	var vb: ItemList = get_meta("variant_browser") if has_meta("variant_browser") else null
	if vb == null or not is_instance_valid(vb):
		return
	if res_path == "":
		res_path = path
	vb.clear()
	if res_path == "":
		return
	var vs: Array = [] if EditTarget.is_mod() else ModelOverride.variants(res_path)
	vb.add_item("%s - original" % res_path.get_file().get_basename())
	vb.set_item_metadata(0, [res_path, 0])
	for n in vs:
		var t := ModelOverride.saved_at(res_path, n)
		vb.add_item("Variant %d%s" % [n, "  · active" if n == vs[-1] else ""])
		vb.set_item_metadata(vb.item_count - 1, [res_path, n])
		vb.set_item_tooltip(vb.item_count - 1, ("Saved %s" % Time.get_datetime_string_from_unix_time(t, true)) if t > 0 else "Not saved yet")
	if res_path == path:
		for i in vb.item_count:
			if int(vb.get_item_metadata(i)[1]) == variant:
				vb.select(i)


## A model dragged from the list: {"ecurve_model": its path} (dropped in the view: added to the open one).
func _drag_model(at: Vector2) -> Variant:
	var i := _files.get_item_at_position(at, true)
	if i < 0:
		return null
	var pth := str(_files.get_item_metadata(i))
	var l := Label.new()
	l.text = pth.get_file().get_basename()
	_files.set_drag_preview(l)
	return {"ecurve_model": pth}


## Preview in game: the model, as it is now, set down in the game under Talos to look at - not saved.
func _preview_button() -> Button:
	var b := _small("Preview in game", EditorIcons.tip("Preview in game", "", "The model as it is now (unsaved edits too) set down in front of you in the game - Talos\nhidden, the game running: walk or fly round it. F8 or Esc: back here. Only a look: nothing\nis added to the game or its save. (Talos opened from the title: your latest save loaded first,\nTalos carried over it as it is - your model, its undo history, everything.)"), preview_in_game)
	b.name = "PreviewInGame"
	b.icon = EditorIcons.get_icon("play")
	b.text = ""   # (an icon only - its tooltip says what it does)
	return b


func _wire_button() -> Button:
	var b := _small("Wireframe on top", EditorIcons.tip("Wireframe on top", Keybinds.ref("ec_wire"), "The ECurve objects' edges drawn over them (in object mode too): every quad as a quad (its two triangles'\nshared edge left out), every lone triangle as one - to see the mesh's shape and spot a stretched\nor folded patch at a glance. Edges behind a surface stay hidden."), toggle_wire)
	b.name = "Wireframe"
	b.toggle_mode = true
	b.button_pressed = wire_on()
	b.icon = EditorIcons.get_icon("m_cv_wire")
	b.text = ""   # (an icon only)
	return b


## The Wireframe button beside Preview in game - put in when missing (a toolbar built before it was
## added, by a live update: there at once, no restart).
## A toolbar button by its name (hosted, the toolbar sits in the host's viewport panel: looked for there).
func _tool_btn(n: String) -> Button:
	var b: Node = _toolbar.find_child(n, true, false) if _toolbar != null and is_instance_valid(_toolbar) else null
	if b == null:
		b = find_child(n, true, false)
	return b as Button


func _ensure_wire_button() -> void:
	var pv := _tool_btn("PreviewInGame")
	if pv == null:
		return
	set_meta("wire_btn_ok", true)
	(pv as Button).text = ""   # (icons only, a live update too)
	var wb := _tool_btn("Wireframe")
	if wb != null:
		(wb as Button).text = ""
		(wb as Button).icon = EditorIcons.get_icon("m_cv_wire")
		return
	var b := _wire_button()
	pv.get_parent().add_child(b)
	pv.get_parent().move_child(b, pv.get_index() + 1)


## The wireframe over the parts on (a meta - hot reload safe).
func wire_on() -> bool:
	return bool(get_meta("wire_on", false)) or (view != null and view.has_method("view_mode") and str(view.call("view_mode")) == "wireframe")   # (the viewport's wireframe mode draws only it)


func toggle_wire() -> void:
	set_meta("wire_on", not bool(get_meta("wire_on", false)))
	var b = _tool_btn("Wireframe")
	if b is Button:
		(b as Button).set_pressed_no_signal(wire_on())
	set_meta("wire_sig", 0)
	update_wire()
	_say("Wireframe on top " + ("on" if bool(get_meta("wire_on", false)) else "off") + ".")


## (each frame, cheap) The wireframe drawn again when a part, its mesh or its place changed.
func update_wire() -> void:
	var mi: MeshInstance3D = get_meta("wire_mi") if has_meta("wire_mi") and is_instance_valid(get_meta("wire_mi")) else null
	# (every change to it drawn at once: the view renders only when asked - view.request)
	if not wire_on() or model == null or view == null:
		if mi and mi.visible:
			mi.visible = false
			if view:
				view.request()
		return
	if mi and mi.material_override is ShaderMaterial:   # (its colour and opacity: Settings > Editor - followed live)
		var tint: Color = (load("res://scripts/editor/mesh/curve/cage_prefs.gd") as GDScript).call("wire_tint")
		var sm := mi.material_override as ShaderMaterial
		if sm.get_shader_parameter("tint") != tint:
			sm.set_shader_parameter("tint", tint)
			view.request()
	var sig := hash([int(get_meta("wire_ver", 0)), (load("res://scripts/editor/mesh/curve/cage_prefs.gd") as GDScript).call("value", "wire_width")])   # (an edit to a mesh in place - Edit mode's: its version, _mesh_changed; the width set)
	var ps := parts()
	for p: MeshInstance3D in ps:
		if p.is_visible_in_tree() and p.mesh:
			sig = hash([sig, p.get_instance_id(), p.mesh.get_instance_id(), p.global_transform])
	if mi and sig == int(get_meta("wire_sig", 0)):
		if not mi.visible:
			mi.visible = true
			view.request()
		return
	if curve_tools and curve_tools.active() and mi:
		if mi.visible:
			mi.visible = false   # (a drag reshaping the mesh: drawn again once it's let go - ~100 ms a rebuild on a big mesh)
			view.request()
		return
	set_meta("wire_sig", sig)
	if mi == null:
		mi = view._overlay(Color(0.55, 0.85, 1.0, 0.55), 0.004, false, 1)
		mi.name = "PartsWire"
		set_meta("wire_mi", mi)
	var pts := PackedVector3Array()
	var idx := PackedInt32Array()
	for p: MeshInstance3D in ps:
		var pts_idx: Array = _part_wire(p, pts, idx)
		pts = pts_idx[0]
		idx = pts_idx[1]
	_wire_mesh(mi, pts, idx)
	mi.visible = true
	view.request()


## Part `p`'s mesh lines (its quads' sides - an ECurve object's grid diagonals left out) added to `pts` / `idx` (in the
## view's space); [pts, idx] back. The wireframe on top's and the per-object Wire display's (object_display.gd).
func _part_wire(p: MeshInstance3D, pts: PackedVector3Array, idx: PackedInt32Array) -> Array:
	if not p.is_visible_in_tree() or p.mesh == null:
		return [pts, idx]
	var xf := p.global_transform
	# (a converted part's painted copy has its triangles split at colour borders - the wire shows its edges' own)
	var wm: Mesh = p.mesh.get_meta("paint_of") if p.mesh.has_meta("paint_of") and p.mesh.get_meta("paint_of") is Mesh else p.mesh
	for si in wm.get_surface_count():
		if LodKit.prim(wm, si) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var a := wm.surface_get_arrays(si)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vs.size()))
		# (points welded by place - a shaded mesh splits them at its sharp edges)
		var weld := {}
		var wid := PackedInt32Array()
		wid.resize(vs.size())
		for i in vs.size():
			var k := Vector3i((vs[i] * 1e5).round())
			if not weld.has(k):
				weld[k] = pts.size()
				pts.append(xf * vs[i])
			wid[i] = weld[k]
		var edges := {}   # "a,b" -> [triangles with it]
		var tri_n := []
		var tri_long := []
		# (an ECurve object's mesh: each grid quad two triangles in a row (ec_mesher._indices) - the side the pair
		# shares is its diagonal, never drawn: the wire shows the quads (the user, 2026-12-10))
		var diag := {}
		if p.has_meta("eco"):
			for t in range(0, ix.size() - 5, 6):
				var t0 := [wid[ix[t]], wid[ix[t + 1]], wid[ix[t + 2]]]
				var t1 := [wid[ix[t + 3]], wid[ix[t + 4]], wid[ix[t + 5]]]
				var sh: Array = t0.filter(func(x): return x in t1)
				if sh.size() == 2:
					diag["%d,%d" % [mini(sh[0], sh[1]), maxi(sh[0], sh[1])]] = true
		for t in range(0, ix.size(), 3):
			var tr := [wid[ix[t]], wid[ix[t + 1]], wid[ix[t + 2]]]
			var n := (pts[tr[2]] - pts[tr[0]]).cross(pts[tr[1]] - pts[tr[0]])
			tri_n.append(n.normalized() if n.length() > 1e-14 else Vector3.ZERO)
			var lk := ""
			var ll := -1.0
			for j in 3:
				var x: int = tr[j]
				var y: int = tr[(j + 1) % 3]
				var ek := "%d,%d" % [mini(x, y), maxi(x, y)]
				if not edges.has(ek):
					edges[ek] = []
				edges[ek].append(t / 3)
				var l := pts[x].distance_to(pts[y])
				if l > ll:
					ll = l
					lk = ek
			tri_long.append(lk)
		for ek in edges:
			if diag.has(ek):
				continue
			var ts: Array = edges[ek]
			# (a quad's diagonal - the longest edge of both its flat-together triangles: not drawn; not for an ECurve
			# object - its diagonals are known exactly, and the guess took real grid sides out)
			if not p.has_meta("eco") and ts.size() == 2 and tri_long[ts[0]] == ek and tri_long[ts[1]] == ek and (tri_n[ts[0]] as Vector3).dot(tri_n[ts[1]]) > 0.85:
				continue
			var ab: PackedStringArray = (ek as String).split(",")
			idx.append(int(ab[0]))
			idx.append(int(ab[1]))
	return [pts, idx]


## The wireframe's mesh: lines (a pixel), or - Settings > Editor's "Wireframe width" over a pixel - strips opened out
## on screen to that width (shaders/editor/wire_wide.gdshader).
func _wire_mesh(mi: MeshInstance3D, pts: PackedVector3Array, idx: PackedInt32Array) -> void:
	var w := float((load("res://scripts/editor/mesh/curve/cage_prefs.gd") as GDScript).call("value", "wire_width"))
	var sm := mi.material_override as ShaderMaterial
	var wide: Shader = load("res://shaders/editor/wire_wide.gdshader")
	if w <= 1.01:
		if sm and sm.shader != view._shader:
			sm.shader = view._shader
		view._lines(mi.mesh as ArrayMesh, pts, idx)
		return
	if sm:
		sm.shader = wide
		sm.set_shader_parameter("width_px", w)
	var n := idx.size() / 2
	var vs := PackedVector3Array()
	vs.resize(n * 4)
	var cu := PackedFloat32Array()
	cu.resize(n * 16)
	var ix := PackedInt32Array()
	ix.resize(n * 6)
	for i in n:
		var a := pts[idx[i * 2]]
		var b := pts[idx[i * 2 + 1]]
		var at := [[a, b, 1.0], [a, b, -1.0], [b, a, -1.0], [b, a, 1.0]]   # (a's sides, then b's - its "other" reversed)
		for j in 4:
			var q: Array = at[j]
			vs[i * 4 + j] = q[0]
			var o: Vector3 = q[1]
			cu[(i * 4 + j) * 4] = o.x
			cu[(i * 4 + j) * 4 + 1] = o.y
			cu[(i * 4 + j) * 4 + 2] = o.z
			cu[(i * 4 + j) * 4 + 3] = q[2]
		var v0 := i * 4
		ix[i * 6] = v0
		ix[i * 6 + 1] = v0 + 1
		ix[i * 6 + 2] = v0 + 3
		ix[i * 6 + 3] = v0
		ix[i * 6 + 4] = v0 + 3
		ix[i * 6 + 5] = v0 + 2
	var m := mi.mesh as ArrayMesh
	m.clear_surfaces()
	if n == 0:
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_CUSTOM0] = cu
	arr[Mesh.ARRAY_INDEX] = ix
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)


func preview_in_game() -> Node:
	if model == null:
		return null
	var MP: GDScript = load("res://scripts/editor/mesh/model_preview.gd")
	var p: Node = MP.start(self)
	var scene := get_tree().current_scene
	if p == null and SaveGame.talos_overlay() == null and scene != null and not scene.has_method("get_save_data") and (scene == self or scene.is_ancestor_of(self)):
		MP.launch(self)   # (Talos from the title: into your latest save first, the model carried along)
		_say("Preview in game: loading your game...")
	elif p == null:
		_say("Preview in game: there's no game world here to preview in.")
	return p


func _build_toolbar(mid: VBoxContainer) -> void:
	var row := HFlowContainer.new()   # (one bar of icons; it wraps in a narrow window)
	row.add_theme_constant_override("h_separation", 2)
	row.add_theme_constant_override("v_separation", 2)
	mid.add_child(row)
	_toolbar = row
	_left_btn = _panel_toggle("m_panel_left", "Left panel", Keybinds.ref("ec_left_panel"), "Shows or hides the left panel (the models, the shapes, the ECurve objects).", func(): set_left_panel(not left_shown))
	# (as in Blender: the mode first - Object / Edit - then, editing, the select modes)
	var mode_pick := OptionButton.new()
	mode_pick.name = "ModePick"
	mode_pick.focus_mode = Control.FOCUS_NONE
	mode_pick.add_theme_font_size_override("font_size", 14)
	mode_pick.add_icon_item(EditorIcons.get_icon("m_object"), "Object")
	mode_pick.add_icon_item(EditorIcons.get_icon("m_edit"), "Edit")
	mode_pick.tooltip_text = EditorIcons.tip("Object / Edit mode", Keybinds.ref("ec_edit_mode"), "Object mode: a click picks an ECurve object whole - move, turn, scale, add, delete ECurve objects.\nEdit mode: the picked ECurve objects' vertices, edges and faces (1 / 2 / 3) - they stay ECurve objects.")
	mode_pick.item_selected.connect(func(i): curve_tools.set_edit_mode(i == 1))
	_mode_btn = mode_pick
	row.add_child(mode_pick)
	for i in 3:
		var b := _small(KINDS[i], EditorIcons.tip(KINDS[i] + " select", Keybinds.ref(["ec_vertex", "ec_edge", "ec_face"][i]), "Edit mode: pick %s - click, Shift+click more, {key1:ec_select_all} all, {key1:ec_deselect_all} none; drag (or {key1:ec_move} / {key1:ec_rotate} / {key1:ec_scale}) to\nmove, turn, scale them. In Object mode: into Edit mode on the picked ECurve object." % ["vertices", "edges", "faces"][i]), func(): curve_tools.set_edit_kind(i), true)
		b.name = KINDS[i] + "Select"
		b.set_meta("keep_shown", true)
		_kind_btns.append(b)
		row.add_child(b)
	var auto := _auto_select_button()
	auto.set_meta("keep_shown", true)
	row.add_child(_compact(auto))
	row.add_child(VSeparator.new())
	row.add_child(_small("Front", EditorIcons.tip("Front view", Keybinds.ref("ec_view_front"), "Looks at the model from the front (Ctrl: the back)."), func(): view.set_view("front")))
	row.add_child(_small("Side", EditorIcons.tip("Side view", Keybinds.ref("ec_view_side"), "From the right side (Ctrl: the left)."), func(): view.set_view("side")))
	row.add_child(_small("Top", EditorIcons.tip("Top view", Keybinds.ref("ec_view_top"), "From above (Ctrl: below)."), func(): view.set_view("top")))
	row.add_child(_small("Ortho", EditorIcons.tip("Perspective / orthographic", Keybinds.ref("ec_ortho"), "Switches between perspective and a flat (orthographic) view."), func(): view.ortho = not view.ortho; view.update_camera()))
	_tpose_btn = _small("T-pose", EditorIcons.tip("T-pose", Keybinds.ref("ec_tpose"), "A character laid out for editing: its arms straight out to the sides, its weapon beside it.\nEdits made so are put back in its own pose when saved (animations play as before)."), toggle_tpose, true)
	row.add_child(_tpose_btn)
	_weapons_btn = _small("Weapons", EditorIcons.tip("Weapons", Keybinds.ref("ec_weapons"), "Shows or hides the model's weapons (its rifle, bow, axe... - ECurve objects of weapon materials).\nHidden, they're still there and still saved."), func(): set_weapons(not weapons_shown), true)
	_weapons_btn.button_pressed = true
	row.add_child(_weapons_btn)
	for mm in [["smart", "m_move_smart", "Smart axis move", "A drag on the selection moves it along the one of its own axes the drag goes most -\nalong its surface, across it, or out along its normal (an ECurve object: its own axes)."],
			["perspective", "m_move_persp", "Perspective move", "A drag on the selection moves it freely over the plane you're looking at most squarely -\nthe ground from above or below, the upright one facing you from the front or side - snapping\nto one of that plane's axes while the drag runs along it."]]:
		var mb := Button.new()
		mb.toggle_mode = true
		mb.focus_mode = Control.FOCUS_NONE
		mb.icon = EditorIcons.get_icon(mm[1])
		mb.tooltip_text = EditorIcons.tip(mm[2], "", mm[3])
		mb.button_pressed = mm[0] == move_mode
		var which: String = mm[0]
		mb.pressed.connect(func(): set_move_mode(which))
		IconAnim.attach(mb, mm[1])
		_move_btns[which] = mb
		row.add_child(_compact(mb))
	_gizmo_btn = Button.new()
	_gizmo_btn.toggle_mode = true
	_gizmo_btn.focus_mode = Control.FOCUS_NONE
	_gizmo_btn.icon = EditorIcons.get_icon("m_gizmo")
	_gizmo_btn.tooltip_text = EditorIcons.tip("Gizmo", Keybinds.ref("ec_gizmo"), "Shows or hides the move / turn / scale handles on the selection (arrows move along an axis,\nrings turn about one, boxes scale along one). G, R and S work either way.")
	_gizmo_btn.toggled.connect(func(_on): toggle_gizmo())
	IconAnim.attach(_gizmo_btn, "m_gizmo")
	row.add_child(_compact(_gizmo_btn))
	row.add_child(_small("Frame", EditorIcons.tip("Frame selected", Keybinds.ref("ec_frame_selected"), "Centres the view on the selection (Home: the whole model)."), frame_selected))
	row.add_child(_preview_button())
	row.add_child(_wire_button())
	var row2 := row
	row2.add_child(VSeparator.new())
	_prop_btn = Button.new()
	_prop_btn.toggle_mode = true
	_prop_btn.icon = EditorIcons.get_icon("m_prop")
	IconAnim.attach(_prop_btn, "m_prop")
	_compact(_prop_btn)
	_prop_btn.focus_mode = Control.FOCUS_NONE
	_prop_btn.tooltip_text = EditorIcons.tip("Proportional editing", Keybinds.ref("ec_proportional"), "Moving points drags their neighbours along, less the further they are - within the radius\n(the circle; the mouse wheel while moving changes it), by the falloff curve.")
	_prop_btn.toggled.connect(func(on): prop_on = on; view.request())
	row2.add_child(_prop_btn)
	_falloff = OptionButton.new()
	for f in EditMesh.FALLOFFS:
		_falloff.add_item(f.capitalize())
	_falloff.focus_mode = Control.FOCUS_NONE
	_falloff.add_theme_font_size_override("font_size", 14)
	_falloff.tooltip_text = EditorIcons.tip("Falloff", Keybinds.ref("ec_falloff"), "How the pull fades with distance: smooth, sphere, root, linear, sharp or constant.")
	_falloff.item_selected.connect(func(i): prop_falloff = EditMesh.FALLOFFS[i])
	row2.add_child(_falloff)
	_radius = SpinBox.new()
	_radius.min_value = 0.001
	_radius.max_value = 100.0
	_radius.step = 0.001
	_radius.value = prop_radius
	_radius.custom_minimum_size.x = 70
	_radius.tooltip_text = EditorIcons.tip("Proportional radius", "wheel while moving", "How far the pull reaches (metres, in the ECurve object's own scale).")
	_radius.value_changed.connect(func(v): prop_radius = v)
	row2.add_child(_radius)
	_connected = Button.new()
	_connected.toggle_mode = true
	_connected.icon = EditorIcons.get_icon("m_connected")
	IconAnim.attach(_connected, "m_connected")
	_compact(_connected)
	_connected.focus_mode = Control.FOCUS_NONE
	_connected.tooltip_text = EditorIcons.tip("Connected only", Keybinds.ref("ec_connected"), "Only points joined to the selection by edges are pulled (distance measured along the edges) -\nan arm doesn't drag the body next to it.")
	_connected.toggled.connect(func(on): prop_connected = on)
	row2.add_child(_connected)
	row2.add_child(VSeparator.new())
	for a in 3:
		var b := _small("XYZ"[a], EditorIcons.tip("Symmetry " + "XYZ"[a], "", "Edits mirror across the %s axis: what you do to a point is done to its twin on the other side." % "XYZ"[a]), func(): sym[a] = not sym[a], true)
		_sym_btns.append(b)
		row2.add_child(b)
	row2.add_child(_small("Symmetrize", EditorIcons.tip("Symmetrize", "", "Copies the side you've changed onto the other (Shift+click: +X onto -X); the axis is the first\nsymmetry axis turned on (X if none). Each point's twin is the one it matched before your edits."), func(): symmetrize(_sym_axis(), true, not Input.is_key_pressed(KEY_SHIFT))))


func _build_right() -> Control:
	var sc := ScrollContainer.new()
	sc.custom_minimum_size.x = 220
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 3)
	sc.add_child(box)
	box.add_child(EditorIcons.tipped(UI.section("ECURVE OBJECT"), EditorIcons.tip("ECurve object", "", "The selected ECurve object: its name, where it is (place, turn, size), the primitives to add, and binding\nit to a character's skeleton.")))
	var name_e := LineEdit.new()
	name_e.add_theme_font_size_override("font_size", 14)
	name_e.placeholder_text = "(no ECurve object selected)"
	name_e.tooltip_text = EditorIcons.tip("Rename", "Enter", "The selected ECurve object's name (kept in the saved file).")
	name_e.text_submitted.connect(func(t): rename_part(t); name_e.release_focus())
	name_e.focus_exited.connect(func():
		if part and name_e.text != str(part.name):
			rename_part(name_e.text))
	_fields["name"] = name_e
	box.add_child(name_e)
	var grid := GridContainer.new()
	grid.columns = 4
	box.add_child(grid)
	for f in [["position", "Position", -1000.0, 1000.0, 0.01, "m_move"], ["rotation", "Rotation", -360.0, 360.0, 0.5, "m_rotate"], ["scale", "Scale", -100.0, 100.0, 0.01, "m_scale"]]:
		var ic := TextureRect.new()   # (its icon for its name: the row's tooltip says it)
		ic.texture = EditorIcons.get_icon(f[5])
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.tooltip_text = EditorIcons.tip(f[1], "", "The ECurve object's %s on X, Y and Z." % f[1].to_lower())
		ic.mouse_filter = Control.MOUSE_FILTER_STOP
		grid.add_child(ic)
		var spins := []
		for a in 3:
			var s := SpinBox.new()
			s.min_value = f[2]
			s.max_value = f[3]
			s.step = f[4]
			s.allow_greater = true
			s.allow_lesser = true
			s.custom_minimum_size.x = 56
			s.tooltip_text = EditorIcons.tip("%s %s" % [f[1], "XYZ"[a]], "G / R / S", "The ECurve object's %s on the %s axis%s." % [f[1].to_lower(), "XYZ"[a], " (degrees)" if f[0] == "rotation" else ""])
			s.value_changed.connect(func(_v): _field_changed(f[0]))
			spins.append(s)
			grid.add_child(s)
		_fields[f[0]] = spins
	var prims := HFlowContainer.new()
	prims.add_theme_constant_override("h_separation", 2)
	prims.add_theme_constant_override("v_separation", 2)
	for k in MeshIO.PRIMITIVES:
		prims.add_child(_small(k.capitalize(), EditorIcons.tip("Add " + k, Keybinds.ref("ec_add_box"), "Adds a %s (a metre across) as a new ECurve object, at the model's origin." % k), add_primitive.bind(k)))
	box.add_child(prims)
	var ops := prims   # (with the primitives: one row of icons)
	ops.add_child(_btn("Duplicate", "duplicate", Keybinds.ref("ec_duplicate"), "A copy of the selected ECurve object (beside it in the ECurve objects list).", duplicate_part))
	ops.add_child(_btn("Delete ECurve object", "delete", "X / Delete", "Removes the selected ECurve object.", delete_part))
	_build_bind(box)
	shape_tools.build_right(box)


	_edit_box = VBoxContainer.new()
	_edit_box.add_child(EditorIcons.tipped(UI.section("EDIT MESH"), EditorIcons.tip("Edit mesh", Keybinds.ref("ec_edit_mode"), "Edit mode's operations on the selected vertices, edges and faces.")))
	# The selection's coordinates (its one point, or the middle of several - in the part's own
	# space), live as it's moved; typed, the selection moves there.
	var sr := HBoxContainer.new()
	sr.add_theme_constant_override("separation", 2)
	_sel_count = UI.label("", 14, UI.TEXT_DIM)
	_sel_count.custom_minimum_size.x = 30
	_sel_count.tooltip_text = EditorIcons.tip("Selection", "", "How many points are selected; the numbers beside: where they are - one point's own place,\nor the middle of several - in the ECurve object's own space (metres).")
	_sel_count.mouse_filter = Control.MOUSE_FILTER_STOP
	sr.add_child(_sel_count)
	for a in 3:
		var sp := SpinBox.new()
		sp.min_value = -1000.0
		sp.max_value = 1000.0
		sp.step = 0.001
		sp.allow_greater = true
		sp.allow_lesser = true
		sp.custom_minimum_size.x = 56
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp.tooltip_text = EditorIcons.tip("Selection %s" % "XYZ"[a], "", "Where the selection is on %s (its one point, or the middle of several), live as it moves.\nType a value to move it there (proportional editing and symmetry apply)." % "XYZ"[a])
		sp.value_changed.connect(func(v): _sel_coord_typed(a, v))
		_sel_spins.append(sp)
		sr.add_child(sp)
	_edit_box.add_child(sr)
	var eg := HFlowContainer.new()
	eg.add_theme_constant_override("h_separation", 2)
	eg.add_theme_constant_override("v_separation", 2)
	for o in [["Extrude", Keybinds.ref("ec_extrude"), "The selected faces pulled out along their normal, with walls round them - then move them."],
			["Delete", Keybinds.ref("ec_delete"), "Vertex mode: the faces touching the selected points; edge: those along the edges; face: the faces."],
			["Merge", Keybinds.ref("ec_weld"), "The selected points made one, at their centre."],
			["Subdivide", "", "The selected faces cut in four (their neighbours split to match)."],
			["Dissolve", Keybinds.ref("ec_dissolve_loop"), "Points: the faces round each made one, the point gone. Edges: the faces either side made one.\nFaces: those side by side made one, the points inside them gone. (Auto: whatever's picked.)"],
			["Flip normals", "", "The selected faces (all, if none) turned to face the other way."],
			["Recalc normals", "", "The shading worked out again from the faces (hard edges kept)."],
			["Select all", Keybinds.ref("ec_select_all"), "Everything (" + Keybinds.ref("ec_deselect_all") + ": nothing)."],
			["Spherize", Keybinds.ref("ec_spherize"), "The selected points pushed onto a sphere round their middle - the mouse sets how far\n(further from the middle: rounder), or type 1-9 (10-90%) or 0 (100%); click to keep it."],
			["Curve deform", Keybinds.ref("ec_curve_deform"), "A curve laid along the selection, end to end: drag its two ends and two handles in the view\nand the points follow it, bent as it bends (X / Y / Z: drag along an axis). Enter keeps it."],
			["Flatten", Keybinds.ref("ec_flatten"), "The selected points pressed onto a plane through their middle - the one that fits them best\n(the selected faces' plane), or X / Y / Z: the ECurve object's axis plane. The mouse sets how far, or\ntype 1-9 (10-90%) or 0 (100%); click to keep it."],
			["Material island", Keybinds.ref("ec_select_island"), "From the selected faces, every face joined to them that has the same material - up to\nwhere another material starts (a face under the mouse with nothing selected: from it)."]]:
		eg.add_child(_small(o[0], EditorIcons.tip(o[0], o[1], o[2]), _edit_action.bind(o[0])))
	_edit_box.add_child(eg)
	mesh_ops.build_panel(_edit_box)
	box.add_child(_edit_box)

	box.add_child(EditorIcons.tipped(UI.section("MATERIAL"), EditorIcons.tip("Material", "", "The selected ECurve object's materials: colour, metal, roughness, glow - from the library or its own.")))
	var surf := OptionButton.new()
	surf.add_theme_font_size_override("font_size", 14)
	surf.focus_mode = Control.FOCUS_NONE
	surf.tooltip_text = EditorIcons.tip("Surface", "", "The ECurve object's surfaces - each has a material of its own: picked here, it shows below to edit\n(a change shows on every surface that uses the material).")
	surf.item_selected.connect(func(_i): _show_material())
	_mat["surface"] = surf
	box.add_child(surf)
	mat_tools.build_right(box)
	ref_images.build_right(box)
	box.move_child(_edit_box, 0)   # (edit mesh first: what's used most)
	# Two tabs: the mesh's tools, and Curve modeling (curves sketched on a plane, made into solids) -
	# each its own page, so neither gets crowded.
	_right_tabs = TabContainer.new()
	_right_tabs.custom_minimum_size.x = 220
	_right_tabs.add_theme_font_size_override("font_size", 14)
	sc.name = "Mesh"
	_right_tabs.add_child(sc)
	var csc := ScrollContainer.new()
	csc.name = "Curve modeling"
	csc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var cbox := VBoxContainer.new()
	cbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cbox.add_theme_constant_override("separation", 1)
	csc.add_child(cbox)
	curve_tools.build_panel(cbox)
	_right_tabs.add_child(csc)
	_right_tabs.set_tab_tooltip(0, "The ECurve object, edit mesh, booleans, shapes, mirror, materials, reference images.")
	_right_tabs.set_tab_tooltip(1, "Curve modeling: lines, splines, circles, arcs, rectangles and polygons drawn on a construction\nplane (snapped to its grid and to points), then extruded, revolved, lofted, swept or piped into ECurve objects.\nWith this tab open: L line, P spline, C circle, Shift+C arc, Shift+R rectangle, Shift+P polygon, E extrude.")
	_right_tabs.tab_changed.connect(func(_t): curve_tools._refresh_panel())
	merge_side_panel()
	return _right_tabs


## (the panel is one page now) The side panel shown.
func show_right_tab(_i: int) -> void:
	if not right_shown:
		set_right_panel(true)


## Curve modeling's keys and clicks work: in object mode (edit mode's keys are the mesh's).
func curve_tab_shown() -> bool:
	return mode == "object"


## The two tabs' pages made one: every section (its heading and what's under it, up to the next heading)
## gathered into a box of its own, in SIDE_ORDER, on the first page; the second page gone, the tab bar
## hidden. (Run on a panel built as tabs - at build, or live on one built before.)
func merge_side_panel() -> void:
	if _right_tabs == null or _right_tabs.get_tab_count() < 2:
		return
	var secs := {}
	var loose := []
	for pi in 2:
		var box: Node = _right_tabs.get_child(pi).get_child(0)
		var cur: VBoxContainer = null
		for c in box.get_children():
			var t := _section_title(c)
			if t != "":
				if c is VBoxContainer and c.get_child_count() > 0 and _section_title(c.get_child(0)) != "":
					secs[t] = c   # (a box of its own already: EDIT MESH, SOLID)
					box.remove_child(c)
					cur = null
					continue
				cur = VBoxContainer.new()
				cur.name = "Sec_" + t.validate_node_name()
				cur.add_theme_constant_override("separation", 3)
				secs[t] = cur
			box.remove_child(c)
			if cur:
				cur.add_child(c)
			else:
				loose.append(c)
	var page: ScrollContainer = _right_tabs.get_child(0)
	var main: VBoxContainer = page.get_child(0)
	for c in loose:
		main.add_child(c)
	for t in SIDE_ORDER:
		if secs.has(t):
			main.add_child(secs[t])
			secs.erase(t)
	for t in secs:
		main.add_child(secs[t])
	var second := _right_tabs.get_child(1)
	_right_tabs.remove_child(second)
	second.queue_free()
	page.name = "Panel"
	_right_tabs.tabs_visible = false
	set_meta("side_secs", _side_sections())
	update_side_panel()


func _side_sections() -> Dictionary:
	var out := {}
	if _right_tabs == null or _right_tabs.get_child_count() == 0:
		return out
	for c in _right_tabs.get_child(0).get_child(0).get_children():
		var t := _section_title(c)
		if t != "":
			out[t] = c
	return out


## Only what's about the selection shown: edit mode - the mesh's editing; a part - its place, shape, mirror
## and material (two: the booleans); curves, points, a patch or a whole baked solid picked - Curve
## modeling's (sketch settings while drawing or with curves picked; nothing picked: the overview, the
## sketch settings and the reference images).
func update_side_panel() -> void:
	var secs: Dictionary = get_meta("side_secs", {})
	if secs.is_empty():
		return
	var ct = curve_tools
	var has_part := part != null and is_instance_valid(part)
	var curve_pick: bool = ct != null and ct.ec_edit and ct.has_selection()
	var drawing := false   # (no sketching since 2026-12-10)
	var nothing := not has_part and not curve_pick
	var on := {
		"EDIT MESH": false,   # (no mesh editing: ECurve objects are edited by their solids, faces, edges and vertices)
		"OVERVIEW": model != null,
		"ECURVE OBJECT": has_part,
		"RECIPE": has_part and mode == "object",
		"EDGES": curve_pick,
		"SKETCH": drawing,
		"ECURVE OBJECTS FROM EDGES": false,
		"SHAPE": has_part and mode == "object" and part.has_meta("mesh_shape"),
		"MATERIAL": has_part,
		"REFERENCE IMAGES": nothing,
		"ON THE MESH": false,
	}
	for t in secs:
		var c = secs[t]
		if is_instance_valid(c):
			var want: bool = on.get(t, true)
			if t == "RECIPE":
				want = false   # (the old solids' recipes: gone - an ECurve object's generator is Morpheas's)
			(c as Control).visible = want


# --- the browsers' and the overview's tooltips: each item's own, the item itself turning in it ------------

## Each list's items' tooltips show the item itself, turning slowly (PinTips' "tip_view": a Mesh or a Node3D
## to copy, or null till it's ready): the models, primitives and materials, the overview's solids and
## collections as they are now. (The lists' own tooltips are on their tabs.)
func _tip_pics() -> void:
	_files.tooltip_text = ""
	_files.set_meta("tip_on_tab", "models")   # (the list's own tooltip: on its tab)
	_files.remove_meta("tip_pic")
	_files.set_meta("tip_view", func(i: int):
		var pth := str(_files.get_item_metadata(i))
		return tip_model(pth))
	var mb = mat_tools.browser if mat_tools else null
	if mb != null and mb.get("list") != null:
		var ml: ItemList = mb.list
		ml.tooltip_text = ""
		ml.set_meta("tip_on_tab", "materials")
		ml.set_meta("tip_view", func(i: int):
			var id := str(ml.get_item_metadata(i))
			var e: Dictionary = mb.lib.entry(id)
			var mat: Material = e["mat"] if e["group"] == "model" else mb.lib.make_material(id)
			var ML: GDScript = load("res://scripts/editor/mesh/material_library.gd")
			return ML.sphere_mesh(ML.sphere_arrays(), mat))
	var pl = get_meta("prims") if has_meta("prims") else null
	var plist: ItemList = (pl as Node).find_child("Primitives", true, false) if pl is Node else null
	if plist:
		plist.tooltip_text = ""
		plist.set_meta("tip_on_tab", "shapes")
		plist.set_meta("tip_view", func(i: int):
			var kind := str(plist.get_item_metadata(i))
			var m: PrimitiveMesh = {"box": BoxMesh.new(), "cylinder": CylinderMesh.new(), "prism": CylinderMesh.new(), "cone": CylinderMesh.new(),
				"sphere": SphereMesh.new(), "torus": TorusMesh.new()}.get(kind, BoxMesh.new())
			if kind == "prism":
				(m as CylinderMesh).radial_segments = 6
			if kind == "cone":
				(m as CylinderMesh).top_radius = 0.0
			m.material = MeshIO.preset(4)
			return m)
	var mlist: ItemList = (pl as Node).find_child("MeshPrimitives", true, false) if pl is Node else null
	if mlist:
		mlist.tooltip_text = ""
		mlist.set_meta("tip_on_tab", "shapes")
		mlist.set_meta("tip_view", func(i: int):
			var m: ArrayMesh = MeshIO.primitive(str(mlist.get_item_metadata(i)))
			if m:
				m.surface_set_material(0, MeshIO.preset(4))
			return m)
	var tr = curve_tools._w("tree") if curve_tools else null
	if tr is Tree:
		(tr as Tree).tooltip_text = ""
		(tr as Tree).auto_tooltip = false   # (Godot's own - the row's name - never over the item's tooltip)
		(tr as Tree).set_meta("tip_fn", func(at: Vector2) -> String: return tree_tip(tr, at))
		(tr as Tree).set_meta("tip_view", func(at: Vector2, probe: bool):
			var it := (tr as Tree).get_item_at_position(at)
			if (tr as Tree).get_button_id_at_position(at) >= 0:
				return false if probe else null   # (its eye or its arrow: that button's tooltip, no picture)
			if it == null or not (it.get_metadata(0) is Dictionary):
				return false if probe else null
			var md: Dictionary = it.get_metadata(0)
			if md.get("part") is MeshInstance3D and is_instance_valid(md["part"]):
				if probe:
					return true
				var p: MeshInstance3D = md["part"]
				if p.mesh == null:
					return null
				var mi := MeshInstance3D.new()
				mi.mesh = p.mesh
				mi.material_override = p.material_override
				return mi
			if md.get("group") is Node3D and is_instance_valid(md["group"]):
				if probe:
					return true
				var g: Node3D = md["group"]
				var root := Node3D.new()
				for q in g.find_children("*", "MeshInstance3D", true, false):
					if (q as MeshInstance3D).mesh != null and (q as Node3D).is_visible_in_tree():
						var mi := MeshInstance3D.new()
						mi.mesh = (q as MeshInstance3D).mesh
						mi.material_override = (q as MeshInstance3D).material_override
						mi.transform = g.global_transform.affine_inverse() * (q as Node3D).global_transform
						root.add_child(mi)
				return root if root.get_child_count() > 0 else null
			return false if probe else null)


## A tree row's (or its button's) tooltip under `at` - for PinTips only: taken from the row the first time it's
## hovered, so Godot's own tooltip never shows beside it.
static func tree_tip(t: Tree, at: Vector2) -> String:
	var it := t.get_item_at_position(at)
	if it == null:
		return ""
	var col := t.get_column_at_position(at)
	var bid := t.get_button_id_at_position(at)
	if bid >= 0 and it.has_meta("btip_%d" % bid):
		return str(it.get_meta("btip_%d" % bid))   # (a button's: kept for PinTips only)
	if bid >= 0 and col >= 0:
		var bi := it.get_button_by_id(col, bid)
		if bi >= 0:
			var key := "btip_%d_%d" % [col, bi]
			var bt := it.get_button_tooltip_text(col, bi)
			if bt != "":
				it.set_meta(key, bt)
				it.set_button_tooltip_text(col, bi, "")
			return str(it.get_meta(key, ""))
	for c in t.columns:
		var tt := it.get_tooltip_text(c)
		if tt != "":
			it.set_meta("tip_%d" % c, tt)
			it.set_tooltip_text(c, "")
	var own := str(it.get_meta("tip_%d" % maxi(col, 0), ""))
	return own if own != "" else str(it.get_meta("tip_0", ""))


## Model `res_path` read for its tooltip (on a worker the first time - null till then; the last few kept).
func tip_model(res_path: String) -> Node3D:
	var c: Dictionary = get_meta("tip_models", {})
	if c.has(res_path):
		var e: Array = c[res_path]
		if e[1] is Node3D:
			return e[1]
		if int(e[0]) >= 0 and WorkerThreadPool.is_task_completed(int(e[0])):
			WorkerThreadPool.wait_for_task_completion(int(e[0]))
			e[0] = -1
			e[1] = (e[2] as Array)[0]
			return e[1] if e[1] is Node3D else null
		return null
	if c.size() >= 6:
		# (the oldest let go - a model read a while ago is read again if it's wanted)
		for k in c.keys():
			var o: Array = c[k]
			if int(o[0]) < 0:
				if o[1] is Node and is_instance_valid(o[1]):
					(o[1] as Node).free()
				c.erase(k)
				break
	var file := EditTarget.read_path(res_path)
	var h := [null]
	var id := WorkerThreadPool.add_task(func(): h[0] = MeshIO.read(file), false, "ECurves: a model for its tooltip")
	c[res_path] = [id, null, h]
	set_meta("tip_models", c)
	return null


# --- the models browser's categories -----------------------------------------------------------------

## [id, label, what it holds] - the models browser's categories.
const MODEL_CATS := [["all", "All", "Every model."],
	["npcs", "NPCs", "The people: each empire's android, the guard, the pirate, Kilon Alios and you."],
	["creatures", "Creatures", "Monsters, animals and the sea's life."],
	["ships", "Ships", "Ships and their hulls."],
	["stations", "Stations", "Space stations."],
	["interiors", "Interiors", "Walk-in insides: the stations' ports, your ship's rooms, the traders', their furniture."],
	["buildings", "Buildings", "Towns' buildings."],
	["plants", "Plants", "The plants: every species' trees, shrubs, grasses and flowers."],
	["props", "Props", "Everything else - weapons, parts, things."],
	["yours", "Yours", "The models you've made (res://models/ and your mod's)."]]


## Which category model `res_path` is in (MODEL_CATS).
func model_category(res_path: String) -> String:
	var d := res_path.to_lower()
	var n := d.get_file().get_basename()
	if n in ["demon", "skeleton", "minotaur"] or d.contains("creature") or d.contains("monster") or d.contains("fauna") or d.contains("/sea/"):
		return "creatures"
	if MeshIO.is_character(res_path):
		return "npcs"
	if d.contains("/interiors/"):
		return "interiors"
	if d.contains("ship") or d.contains("hull"):
		return "ships"
	if d.contains("station"):
		return "stations"
	if d.contains("building") or d.contains("town") or d.contains("house") or d.contains("/build/"):
		return "buildings"
	if d.contains("/flora/"):
		return "plants"
	if d.begins_with("res://models/") or d.begins_with("user://"):
		return "yours"
	return "props"


## The categories' drop-down over the models list (made once - an editor made before it gets it too), their
## counts kept up to date; one empty: greyed.
func _model_cats_bar() -> void:
	if _models_box == null:
		return
	var drop := _models_box.get_node_or_null("ModelCats") as OptionButton
	if drop == null:
		drop = EditorIcons.cat_drop("ModelCats", EditorIcons.tip("Category", "", "Shows every model, or one category's."), func(id):
			set_meta("model_cat", id)
			_fill_files())
		_models_box.add_child(drop)
		_models_box.move_child(drop, _filter.get_index() + 1)
	var counts := {"all": _all_files.size()}
	for p in _all_files:
		var k := model_category(p)
		counts[k] = int(counts.get(k, 0)) + 1
	var items: Array = []
	for c in MODEL_CATS:
		var n := int(counts.get(c[0], 0))
		items.append([str(c[0]), "%s %d" % [c[1], n], n == 0 and str(c[0]) != "all", str(c[2]) + ("" if n > 0 or str(c[0]) == "all" else "\nNone yet.")])
	EditorIcons.fill_drop(drop, items, str(get_meta("model_cat", "all")))
