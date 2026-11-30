extends Control
## Morpheas (Talos > Morpheas, the rail's first tool; Ctrl+1): the game's procedural
## assets live - their code and a preview of what it builds, side by side.
## On the left every generator (MorpheasAdapters: ships, stations, monsters, towns,
## bridges, plants, animals, rocks - and your own assets, data/assets.json); in the
## middle the preview (MorpheasView: orbit, wireframe, the counts, the build time,
## the seed, the empire, the generator's knobs) over the inspector (MorpheasInspect:
## what was built, every value live); on the right the code (MorpheasCode) and its
## dock - the output, the debugger's panels (MorpheasDebugPanel), find in files.
## Each edit (after DEBOUNCE s of quiet) compiles a copy of the file on a worker
## (MorpheasCompile - the file on disk and the game's own class untouched till you
## save) and the build runs on the worker too; the meshes come in a piece a frame.
## A file that doesn't compile keeps the last good preview, its errors marked.
## Ctrl+S saves (EditTarget: the game, or the mod being made) - the running game's
## hot reload (LiveLink) applies it there, a playtest window's too.
## With breakpoints (or Debug on) builds run instrumented (MorpheasDebug): they stop
## at a breakpoint, step, show the stack and the variables, evaluate - the worker
## waits, the frame never does. New asset / Duplicate as new asset: MorpheasNew.
## What moves plays under the preview (MorpheasAnim's bar: an animal's Rig, a
## character's clips, a shader's beat) and its skeleton's bones are drawn over it
## (Bones): pick one by its joint or in the inspector's tree; its rest position edits
## (the inspector, or dragging the joint) rewrite the code's BONES row.

const ACCENT := Color(1.0, 0.62, 0.3)
const DEBOUNCE := 0.3
const DOCS := "morpheas"

var embedded := false
var adapters: Array = []
var adapter: Dictionary = {}
var seed := 1
var emp := "minoa"
var params := {}
var debug_on := false
var dirty: bool:
	get:
		return code != null and code.any_dirty()

var code: MorpheasCode
var view: MorpheasView
var inspect: MorpheasInspect
var dbg := MorpheasDebugPanel.new()
## The panels' frames: minimise / maximise / restore (MorpheasPanels).
var panels := MorpheasPanels.new()
var index := GdIndex.new()
## The shaders live, the textures in 2D, a material's values written back (MorpheasMaterials).
var mats := MorpheasMaterials.new()
## The last build: {ms (compile, build, meshes), ok, errors, stats}.
var last := {}

var _note: Label
var _stats: Label
var _list: Tree
var _search: LineEdit
var _seed_box: SpinBox
var _emp_pick: OptionButton
var _params_box: GridContainer
var _params_btn: Button
var _params_pop: PopupPanel
var _gap_before: Control          # (the header's gaps that keep the FPS counter's corner clear)
var _gap_after: Control
var _fps: FpsCounter
var _dock: TabContainer
var _debug_btn: Button
var _spawn_btn: Button
var _wire: Button
var _find_files: LineEdit
var _find_regex: CheckBox
var _find_results: ItemList
var _find_task := -1
var _find_out: Array = []
var _index_task := -1
var _task := -1
var _out := {}
var _want := false
var _due := 0
var _frame_next := true
var _shown_stop := false
var _consts := {}
var _trace := {}                 # {src, records: [[builder, tris, line]...], surfaces: [tris...]}
var _pending_jump := {}
var _t_stats := 0.0
var _start_mode := MorpheasDebug.RUN
var _start_line := -1
var _built := false
var _shown_src := ""
var _shown_anim := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	MorpheasDebug.install_logger()
	Cosmos.start_noise()   # (the game's shared 3D noise, which most world shaders sample: made at the title in a game)
	_build()
	var ix := index
	_index_task = WorkerThreadPool.add_task(func(): ix.build(), false, "morpheas index")
	reload_adapters()
	select(str(adapters[0]["id"]) if not adapters.is_empty() else "")


func _exit_tree() -> void:
	MorpheasDebug.cancel_build()   # (a paused build let go: every hook off)
	mats.stop()
	for t in [_task, _index_task, _find_task]:
		MorpheasBuild.wait_later(t)   # (waited for as they finish - never blocking the frame they may need)
	_task = -1
	_index_task = -1
	_find_task = -1
	if not MorpheasDebug.is_stopped():
		MorpheasDebug.end()


# --- The screen ------------------------------------------------------------------------

func _build() -> void:
	var col: VBoxContainer
	if embedded:
		col = VBoxContainer.new()
		col.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		add_child(col)
	else:
		col = TalosNav.wrap(UI.modal(self, ACCENT, Vector2.ZERO, true), "morpheas", func(id): TalosNav.go(get_tree(), id, guard))
	col.add_theme_constant_override("separation", 4)
	var hd: Array = TalosNav.header("MORPHEAS", "", ACCENT)
	var header: HBoxContainer = hd[0]
	header.name = "Header"
	header.add_theme_constant_override("separation", 4)
	_note = hd[1]
	# The FPS counter's corner kept clear (_keep_clear_of_fps: one of these gaps spans it).
	_gap_before = _gap("FpsGapBefore")
	header.add_child(_gap_before)
	header.add_child(_icon("New asset", "new", "Ctrl+N", "A generator of your own from the template (PARAMS and build(seed, params)) in\nscripts/world/assets/, listed in data/assets.json - in your mod in the Mod Editor.", new_asset_dialog))
	header.add_child(_icon("Duplicate as new asset", "duplicate", "", "A copy of this generator as an asset of your own: its code as a kit beside it,\nyours to change - the game's own stays as it is.", duplicate_dialog))
	_spawn_btn = _icon("Spawn in game", "land", "", "Places this asset (as saved) in front of you in the game Talos is open over:\nby your ship in space, a few steps ahead on foot.", spawn_in_game)
	header.add_child(_spawn_btn)
	header.add_child(_icon("Revert", "reload", "", "Drops the unsaved edits of the file shown: back to it as saved.", func(): code.revert(); _say("reverted")))
	header.add_child(_btn("Save", "save", "Ctrl+S", "Writes the file shown - into the game, or your mod in the Mod Editor. The running game hot reloads it\n(this window's and a playtest's); until then the game runs the saved code.", save, "Save"))
	var help := EditorIcons.docs_button(self, DOCS)
	header.add_child(EditorIcons.small(help, "docs", help.tooltip_text))
	_gap_after = _gap("FpsGapAfter")
	header.add_child(_gap_after)
	col.add_child(header)
	# The code on the left; on the right the preview (the assets' panel beside it, folding away),
	# the inspector and the dock (output, debugger, search) under it - every splitter draggable.
	var split := HSplitContainer.new()
	split.name = "Split"
	split.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(split)
	split.add_child(panels.frame(_build_code(), "code", "Code", code.top_row))
	split.add_child(_build_middle())
	panels.settle(split)
	if not embedded:
		UI.scale_fonts(col, "menu", 1.15)
	_built = true
	_say("")


## A button with its icon and a short label (Save, Create...): compact.
func _btn(title: String, icon: String, keys: String, help: String, cb: Callable, label := "") -> Button:
	var b := UI.button("", cb, 14)
	b.focus_mode = FOCUS_NONE
	EditorIcons.dress(b, icon, EditorIcons.tip(title, keys, help), label)
	b.custom_minimum_size = Vector2(0, 28)
	return EditorIcons.compact(b, 6)


## A small icon-only button: its name, keys and help in its tooltip.
func _icon(title: String, icon: String, keys: String, help: String, cb: Callable) -> Button:
	var b := UI.button("", cb, 14)
	return EditorIcons.small(b, icon, EditorIcons.tip(title, keys, help))


## A small icon-only toggle.
func _toggle(name: String, title: String, icon: String, keys: String, help: String, on: bool, cb: Callable) -> Button:
	var b := Button.new()
	b.name = name
	b.toggle_mode = true
	b.button_pressed = on
	b.toggled.connect(cb)
	return EditorIcons.small(b, icon, EditorIcons.tip(title, keys, help))


func _gap(name: String) -> Control:
	var g := Control.new()
	g.name = name
	g.mouse_filter = MOUSE_FILTER_IGNORE
	return g


var _list_box: Control


func _build_list() -> Control:
	var box := VBoxContainer.new()
	_list_box = box
	box.name = "AssetPanel"
	box.custom_minimum_size.x = 224
	box.add_theme_constant_override("separation", 4)
	var top := HBoxContainer.new()   # (the search, and the panel's buttons at its end)
	top.name = "AssetTop"
	top.add_theme_constant_override("separation", 4)
	box.add_child(top)
	_search = LineEdit.new()
	_search.placeholder_text = "Find an asset"
	_search.size_flags_horizontal = SIZE_EXPAND_FILL
	_search.custom_minimum_size.x = 60
	_search.add_theme_font_size_override("font_size", 14)
	EditorIcons.compact_field(_search)
	_search.tooltip_text = EditorIcons.tip("Find an asset", "", "Narrows the list to the generators whose name, category or file has this in it.")
	_search.text_changed.connect(func(_t): _fill_list())
	top.add_child(_search)
	_list = Tree.new()
	_list.name = "Assets"
	_list.hide_root = true
	_list.size_flags_vertical = SIZE_EXPAND_FILL
	_list.add_theme_font_size_override("font_size", 14)
	_list.add_theme_constant_override("v_separation", 0)
	_list.add_theme_constant_override("item_margin", 12)
	_list.tooltip_text = EditorIcons.tip("Assets", "", "Every procedural generator of the game, by category, and your own (Custom).\nClick one: its code opens, its preview builds.")
	_list.item_selected.connect(func():
		var it := _list.get_selected()
		if it and it.get_metadata(0) is String:
			select(str(it.get_metadata(0))))
	box.add_child(_list)
	return box


func _build_middle() -> Control:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	box.size_flags_stretch_ratio = 1.0
	box.custom_minimum_size.x = 420
	box.add_theme_constant_override("separation", 4)
	var vs := VSplitContainer.new()
	vs.size_flags_vertical = SIZE_EXPAND_FILL
	vs.size_flags_horizontal = SIZE_EXPAND_FILL
	vs.split_offset = 0
	box.add_child(vs)
	var hs := HSplitContainer.new()
	hs.name = "StageSplit"
	hs.size_flags_vertical = SIZE_EXPAND_FILL
	vs.add_child(hs)
	var assets := _build_list()
	hs.add_child(panels.frame(assets, "assets", "Assets", assets.get_node("AssetTop")))
	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = SIZE_EXPAND_FILL
	vbox.size_flags_vertical = SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 4)
	# The preview's toolbar: one row (it wraps only when the preview is narrow), the panel's buttons at its end.
	var bar := HBoxContainer.new()
	bar.name = "PreviewBar"
	bar.add_theme_constant_override("separation", 4)
	vbox.add_child(bar)
	var row := HFlowContainer.new()
	row.name = "PreviewTools"
	row.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_theme_constant_override("h_separation", 4)
	row.add_theme_constant_override("v_separation", 4)
	bar.add_child(row)
	row.add_child(_toggle("AssetsToggle", "Assets", "library", "Ctrl+B", "Shows or hides the list of every generator beside the preview (pick one to edit).", true, func(_on): toggle_assets()))
	_seed_box = SpinBox.new()
	_seed_box.name = "Seed"
	_seed_box.min_value = 0
	_seed_box.max_value = 2147483647
	_seed_box.step = 1
	_seed_box.value = seed
	_seed_box.prefix = "Seed"
	_seed_box.custom_minimum_size.x = 92
	EditorIcons.compact_field(_seed_box)
	_seed_box.tooltip_text = EditorIcons.tip("Seed", "", "The generator's seed: the same seed, the same asset.")
	_seed_box.value_changed.connect(func(v): seed = int(v); request_build(0.05))
	row.add_child(_seed_box)
	row.add_child(_icon("Reroll", "restart", "R", "A new random seed.", reroll))
	_emp_pick = OptionButton.new()
	_emp_pick.name = "Empire"
	_emp_pick.focus_mode = FOCUS_NONE
	_emp_pick.add_theme_font_size_override("font_size", 14)
	_emp_pick.custom_minimum_size = Vector2(112, 28)
	_emp_pick.fit_to_longest_item = false   # (as wide as the empire shown: the toolbar stays one row)
	EditorIcons.compact(_emp_pick, 6)
	_emp_pick.tooltip_text = EditorIcons.tip("Empire", "", "Whose look it's built in: the empire's own design, colours and emblem.")
	_emp_pick.item_selected.connect(func(i): emp = str(_emp_pick.get_item_metadata(i)); request_build(0.05))
	row.add_child(_emp_pick)
	_params_btn = _icon("Parameters", "knobs", "", "The generator's own knobs (a ship's size, a monster's kind, a plant's design...):\nset them here, or in the inspector's Generator section.", _show_params)
	_params_btn.name = "ParamsButton"
	row.add_child(_params_btn)
	_wire = _toggle("Wire", "Wireframe", "wire", "W", "Shows the triangles (the build is made again with its wireframe).", false, func(on): view.set_wire(on); request_build(0.0))
	row.add_child(_wire)
	row.add_child(_toggle("Ground", "Ground", "ground", "G", "A dark floor under the asset (off: it floats, as in space).", true, func(on): view.set_ground(on)))
	row.add_child(_toggle("Bones", "Bones", "bones", "K", "The skeleton drawn over the model: each bone to its parent, its joints.\nClick a joint to pick its bone; drag the picked one to move it (in the code's BONES).", true, func(on): view.set_bones(on)))
	row.add_child(_icon("Frame", "fit_all", "F", "Zooms to fit the asset.", func(): view.frame()))
	# The generator's knobs: in a popover (Parameters) - dropdowns, colour pickers, fields.
	_params_pop = PopupPanel.new()
	_params_pop.name = "ParamsPopup"
	_params_box = GridContainer.new()
	_params_box.name = "Params"
	_params_box.columns = 2
	_params_box.add_theme_constant_override("h_separation", 8)
	_params_box.add_theme_constant_override("v_separation", 4)
	_params_pop.add_child(_params_box)
	add_child(_params_pop)
	hs.add_child(panels.frame(vbox, "preview", "Preview", bar))
	view = MorpheasView.new()
	view.name = "Preview"
	view.size_flags_vertical = SIZE_EXPAND_FILL
	view.custom_minimum_size = Vector2(320, 220)
	view.picked.connect(_on_picked)
	view.ready_shown.connect(_on_shown)
	view.bone_picked.connect(func(sk, b): inspect.select_bone(sk, b))
	view.bone_moved.connect(_on_bone_edited)
	vbox.add_child(view)
	vbox.add_child(view.anim.build_bar())
	_stats = UI.label("", 14, UI.TEXT_DIM)
	_stats.name = "Stats"
	_stats.mouse_filter = MOUSE_FILTER_STOP   # (its tooltip: the whole breakdown)
	vbox.add_child(_stats)
	inspect = MorpheasInspect.new()
	inspect.name = "Inspector"
	inspect.view = view
	inspect.custom_minimum_size.y = 160
	inspect.param_edited.connect(_on_param_edited)
	inspect.const_edited.connect(_on_const_edited)
	inspect.jump_to_maker.connect(func(n, s): jump_to_maker(n, s, -1))
	inspect.node_picked.connect(func(_n): pass)
	inspect.bone_selected.connect(func(sk, b): view.select_bone(sk, b))
	inspect.bone_edited.connect(_on_bone_edited)
	mats.attach(self, vbox, row)
	inspect.custom_minimum_size.x = 260
	var lower := HSplitContainer.new()
	lower.name = "LowerSplit"
	lower.custom_minimum_size.y = 300
	vs.add_child(lower)
	lower.add_child(panels.frame(inspect, "inspector", "Inspector"))
	var dock := _build_dock()
	lower.add_child(panels.frame(dock, "dock", "Debugger and output", dock.get_node("DebugRow")))
	return box


## The Parameters popover, under its button.
func _show_params() -> void:
	if _params_box.get_child_count() == 0:
		return
	_params_pop.reset_size()
	var r := _params_btn.get_global_rect()
	_params_pop.popup(Rect2i(Vector2i(int(r.position.x), int(r.end.y) + 2), Vector2i.ZERO))


func toggle_assets() -> void:
	var on: bool = panels.panels["assets"]["hidden"]
	panels.set_hidden("assets", not on)
	var t := find_child("AssetsToggle", true, false) as Button
	if t:
		t.set_pressed_no_signal(not panels.panels["assets"]["hidden"])


func _build_code() -> Control:
	code = MorpheasCode.new()
	code.name = "Code"
	code.index = index
	code.ensure_built()
	code.size_flags_vertical = SIZE_EXPAND_FILL
	code.edited.connect(_on_edited)
	code.saved.connect(_on_saved)
	code.breakpoints_changed.connect(_on_breakpoints)
	code.goto_requested.connect(func(p, l): code.open_file(p, l))
	code.shown.connect(func(_p): _say(""))
	code.custom_minimum_size.x = 460
	code.size_flags_stretch_ratio = 0.95
	code.size_flags_horizontal = SIZE_EXPAND_FILL
	return code


func _build_dock() -> Control:
	var lower := VBoxContainer.new()
	lower.size_flags_horizontal = SIZE_EXPAND_FILL
	lower.size_flags_stretch_ratio = 1.3
	lower.add_theme_constant_override("separation", 4)
	var top := HBoxContainer.new()   # (the debugger's buttons, the panel's at its end; the tabs under it)
	top.name = "DebugRow"
	top.add_theme_constant_override("separation", 4)
	var bar := HBoxContainer.new()
	bar.name = "DebugBar"
	bar.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.add_theme_constant_override("separation", 4)
	top.add_child(bar)
	_debug_btn = _icon("Debug", "debug", "", "Builds run under the debugger: breakpoints stop them (on as soon as you set one).\nOff: the plain code, full speed.", toggle_debug)
	_debug_btn.toggle_mode = true
	bar.add_child(_debug_btn)
	bar.add_child(_icon("Continue", "play", "F5", "Goes on to the next breakpoint (not paused: builds now under the debugger).", debug_continue))
	bar.add_child(_icon("Pause", "pause", "F8", "Stops the debugged build at its next statement.", debug_pause))
	bar.add_child(_icon("Step over", "next", "F10", "The next line in this function (calls run through).", func(): debug_step(MorpheasDebug.STEP_OVER)))
	bar.add_child(_icon("Step into", "down", "F11", "Into the call on this line (or the next line).", func(): debug_step(MorpheasDebug.STEP_INTO)))
	bar.add_child(_icon("Step out", "up", "Shift+F11", "On till this function returns to its caller.", func(): debug_step(MorpheasDebug.STEP_OUT)))
	bar.add_child(_icon("Run to cursor", "skip", "Ctrl+F10", "On till the line the caret is on.", debug_to_cursor))
	bar.add_child(_icon("Stop debugging", "close", "Shift+F5", "Lets the paused build go with every breakpoint off (it finishes in the background).", debug_stop))
	lower.add_child(top)
	_dock = TabContainer.new()
	_dock.name = "Dock"
	_dock.size_flags_vertical = SIZE_EXPAND_FILL
	_dock.add_theme_font_size_override("font_size", 14)
	lower.add_child(_dock)
	var tips := {"Output": "The asset's prints, warnings and errors.", "Stack": "The paused build's call stack.", "Variables": "The picked frame's locals and self.",
		"Watches": "Expressions evaluated at each stop.", "Console": "Evaluate at the paused frame.", "Breakpoints": "Every breakpoint: its condition, its hit count.",
		"Search": "Find in files: every script and shader of the game."}
	for t in dbg.tabs():
		_dock.add_child(t[1])
		t[1].name = t[0]
	_dock.add_child(_build_find_files())
	for i in _dock.get_tab_count():
		_dock.get_tab_bar().set_tab_tooltip(i, EditorIcons.tip(_dock.get_tab_title(i), "", str(tips.get(_dock.get_tab_title(i), ""))))
	dbg.jump.connect(func(l): code.goto_line(l, str(adapter.get("source", ""))))
	dbg.breakpoint_edited.connect(func(l, c, h): MorpheasDebug.set_condition(l, c, h))
	dbg.breakpoint_removed.connect(func(l): code.set_breakpoint(str(adapter.get("source", "")), l, false); _on_breakpoints(str(adapter.get("source", ""))))
	return lower


func _build_find_files() -> Control:
	var box := VBoxContainer.new()
	box.name = "Search"
	var row := HBoxContainer.new()
	_find_files = LineEdit.new()
	_find_files.name = "FindInFiles"
	_find_files.placeholder_text = "Find in files"
	_find_files.size_flags_horizontal = SIZE_EXPAND_FILL
	_find_files.add_theme_font_size_override("font_size", 14)
	_find_files.tooltip_text = EditorIcons.tip("Find in files", "Ctrl+Shift+F", "Searches every script and shader of the game (Enter). Click a result to open it there.")
	_find_files.text_submitted.connect(func(t): find_in_files(t))
	row.add_child(_find_files)
	row.add_theme_constant_override("separation", 4)
	_find_regex = CheckBox.new()
	_find_regex.text = "Regex"
	_find_regex.focus_mode = FOCUS_NONE
	_find_regex.tooltip_text = EditorIcons.tip("Regular expression", "", "The search is a regular expression.")
	row.add_child(_find_regex)
	box.add_child(row)
	_find_results = ItemList.new()
	_find_results.name = "Results"
	_find_results.size_flags_vertical = SIZE_EXPAND_FILL
	_find_results.add_theme_font_size_override("font_size", 14)
	_find_results.focus_mode = FOCUS_NONE
	_find_results.set_meta("tip_on_tab", true)
	_find_results.tooltip_text = EditorIcons.tip("Results", "", "Each match: its file and line. Click one to open it.")
	_find_results.item_clicked.connect(func(i, _p, _b):
		var md: Array = _find_results.get_item_metadata(i)
		code.open_file(str(md[0]), int(md[1])))
	box.add_child(_find_results)
	return box


# --- The assets ----------------------------------------------------------------------

func reload_adapters() -> void:
	MorpheasAdapters._builtin = []
	adapters = MorpheasAdapters.all(EditTarget.read_path(CustomAssets.REGISTRY))
	_fill_list()


func _fill_list() -> void:
	if _list == null:
		return
	_list.clear()
	var r := _list.create_item()
	var f := _search.text.strip_edges().to_lower()
	var cats := {}
	for a in adapters:
		var hay := ("%s %s %s" % [a["label"], a["category"], a["source"]]).to_lower()
		if f != "" and not hay.contains(f):
			continue
		var c := str(a["category"])
		if not cats.has(c):
			var ci := _list.create_item(r)
			ci.set_text(0, c)
			ci.set_custom_color(0, NeonTheme.HEAD)
			ci.set_selectable(0, false)
			ci.set_tooltip_text(0, "%s: %d" % [c, adapters.filter(func(x): return x["category"] == c).size()])
			cats[c] = ci
		var it := _list.create_item(cats[c])
		it.set_text(0, str(a["label"]))
		it.set_metadata(0, str(a["id"]))
		it.set_tooltip_text(0, "%s\n%s" % [a["about"], a["source"]])
		if str(a["id"]) == str(adapter.get("id", "")):
			_list.set_block_signals(true)
			it.select(0)
			_list.set_block_signals(false)


## Shows generator `id`: its code opens, its knobs set to their defaults, a build.
func select(id: String) -> void:
	var a := MorpheasAdapters.find(adapters, id)
	if a.is_empty():
		return
	if not adapter.is_empty() and MorpheasDebug.active:
		MorpheasDebug.cancel_build()
	adapter = a
	params = MorpheasAdapters.defaults(a)
	mats.selected(a)
	var es: Array = a.get("empires", [])
	if not es.is_empty() and not emp in es:
		emp = str(es[0])
	_frame_next = true
	_trace = {}
	code.open_file(str(a["source"]))
	_fill_empires()
	_fill_params()
	MorpheasDebug.clear_breakpoints()
	_on_breakpoints(str(a["source"]))
	_spawn_btn.visible = a.get("custom", false)
	inspect.target = null
	_fill_list()
	request_build(0.0)
	_say("")


func _fill_empires() -> void:
	_emp_pick.clear()
	var es: Array = adapter.get("empires", [])
	_emp_pick.visible = not es.is_empty()
	for e in es:
		_emp_pick.add_item(str(e).capitalize() if str(e) != "" else "Independents")
		_emp_pick.set_item_metadata(_emp_pick.item_count - 1, str(e))
		if str(e) == emp:
			_emp_pick.select(_emp_pick.item_count - 1)


func _fill_params() -> void:
	for c in _params_box.get_children():
		_params_box.remove_child(c)
		c.queue_free()
	for d in adapter.get("params", []):
		_params_box.add_child(UI.label(str(d[0]).capitalize(), 14, UI.TEXT_DIM))
		_params_box.add_child(_param_control(d))
	_params_btn.disabled = _params_box.get_child_count() == 0


func _param_control(d: Array) -> Control:
	var k := str(d[0])
	var v: Variant = params.get(k, d[1])
	var tip := EditorIcons.tip(k.capitalize(), "", "The generator's knob \"%s\" (the inspector shows them all)." % k)
	if d.size() >= 3 and d[2] is Array:
		var o := OptionButton.new()
		o.focus_mode = FOCUS_NONE
		o.add_theme_font_size_override("font_size", 14)
		for x in d[2]:
			o.add_item(str(x))
			o.set_item_metadata(o.item_count - 1, x)
			if x == v:
				o.select(o.item_count - 1)
		o.item_selected.connect(func(i): _set_param(k, o.get_item_metadata(i)))
		o.tooltip_text = tip
		return o
	if v is Color:
		var cp := ColorPickerButton.new()
		cp.color = v
		cp.custom_minimum_size = Vector2(44, 28)
		cp.tooltip_text = tip
		cp.color_changed.connect(func(c): _set_param(k, c))
		return cp
	if v is bool:
		var cb := CheckBox.new()
		cb.button_pressed = v
		cb.focus_mode = FOCUS_NONE
		cb.tooltip_text = tip
		cb.toggled.connect(func(on): _set_param(k, on))
		return cb
	var sb := SpinBox.new()
	sb.min_value = float(d[2]) if d.size() >= 4 else -100000.0
	sb.max_value = float(d[3]) if d.size() >= 4 else 100000.0
	sb.step = 1.0 if v is int else 0.01
	sb.value = float(v) if v is float or v is int else 0.0
	sb.custom_minimum_size.x = 96
	sb.tooltip_text = tip
	var as_int: bool = v is int
	sb.value_changed.connect(func(x): _set_param(k, int(x) if as_int else x))
	return sb


func _set_param(k: String, v: Variant) -> void:
	params[k] = v
	inspect.refresh(params, adapter.get("params", []), _consts)   # (its Generator section: the same knobs)
	request_build(0.12)


func reroll() -> void:
	_seed_box.value = randi() % 1000000


# --- Building --------------------------------------------------------------------------

## A build after `after` s of quiet (edits, knobs).
func request_build(after := DEBOUNCE) -> void:
	_want = true
	_due = Time.get_ticks_msec() + int(after * 1000.0)


func _process(delta: float) -> void:
	if _index_task >= 0 and WorkerThreadPool.is_task_completed(_index_task):
		WorkerThreadPool.wait_for_task_completion(_index_task)
		_index_task = -1
		code.index_ready()
	if _find_task >= 0 and WorkerThreadPool.is_task_completed(_find_task):
		WorkerThreadPool.wait_for_task_completion(_find_task)
		_find_task = -1
		_show_find()
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_finish_build(_out)
	if _want and _task < 0 and Time.get_ticks_msec() >= _due and not adapter.is_empty():
		_start_build(bool(_pending_jump.get("trace", false)))
	_poll_debug()
	mats.poll()
	var said := MorpheasDebug.drain()
	if not said.is_empty():
		dbg.add_output(said)
		for o in said:
			if str(o[0]) == "error" and not (o[3] as Array).is_empty():
				dbg.show_error_stack(o[3])
				if int(o[2]) > 0:
					code.goto_line(int(o[2]), str(adapter.get("source", "")))
	_t_stats -= delta
	if _t_stats <= 0.0:
		_t_stats = 0.5
		_show_stats()


func _start_build(trace := false) -> void:
	_want = false
	var path := str(adapter["source"])
	var src := code.text_of(path)
	var debug := debug_on or trace or _start_mode != MorpheasDebug.RUN or _start_line > 0
	if debug:
		MorpheasDebug.begin(src.count("\n") + 1, trace)
		MorpheasDebug.mode = _start_mode
		MorpheasDebug.step_depth = 0
		MorpheasDebug.to_line = _start_line
	_start_mode = MorpheasDebug.RUN
	_start_line = -1
	MorpheasCompile.current_path = path
	var ctx := {"seed": seed, "emp": emp, "params": params.duplicate(true), "anim": view.anim.ctx_for(str(adapter["id"]))}
	var build: Callable = adapter["build"]
	var out := {"src": src, "path": path, "trace": trace, "debug": debug, "adapter": str(adapter["id"]), "t0": Time.get_ticks_usec()}
	_out = out
	_task = WorkerThreadPool.add_task(func(): MorpheasBuild.work(out, path, src, debug, build, ctx), false, "morpheas build")
	_say("building...")


func _finish_build(out: Dictionary) -> void:
	if bool(out.get("debug", false)):
		MorpheasDebug.end()
	_clear_stop()
	if str(out.get("adapter", "")) != str(adapter.get("id", "")):
		return   # (another asset picked meanwhile)
	var c: Dictionary = out.get("compile", {})
	var path := str(out["path"])
	if _want and code.text_of(path) != str(out["src"]):
		return   # (stale: the code changed since - the next build's coming)
	code.set_errors(path, c.get("errors", []))
	if not c.get("ok", false):
		var e: Array = c.get("errors", [[0, "doesn't compile"]])
		dbg.add_output(e.map(func(x): return ["error", "Parse error, line %d: %s" % [int(x[0]), str(x[1])], int(x[0]), []]))
		last = {"ok": false, "errors": e}
		_say("doesn't compile (line %d): %s - the preview is the last build that did" % [int(e[0][0]), str(e[0][1])])
		return
	if c.has("debug_error"):
		dbg.say(str(c["debug_error"]), "warning")
	var r: Dictionary = out.get("result", {})
	if bool(out.get("trace", false)):
		_trace = {"src": str(out["src"]), "records": MorpheasDebug.trace.duplicate(), "surfaces": out.get("surface_tris", [])}
	if r.has("error"):
		last = {"ok": false, "errors": [[0, str(r["error"])]]}
		dbg.say(str(r["error"]), "error")
		_say("the build failed: %s - the preview is the last build that worked" % str(r["error"]))
		return
	_consts = MorpheasBuild.consts_of(c.get("script"))
	if adapter.get("custom", false) and not adapter.has("kit_of"):
		_refresh_custom_params(c.get("script"))
	if bool(out.get("trace", false)) and str(out["src"]) == _shown_src and not view.parts.is_empty():
		pass   # (a trace of what's shown: the preview stays, what's picked stays picked)
	else:
		last = {"ok": true, "compile_ms": float(c.get("ms", 0.0)), "build_ms": float(out.get("build_ms", 0.0)), "note": str(r.get("note", ""))}
		_shown_src = str(out["src"])
		_shown_anim = r.get("anim", {})
		mats.built(r, adapter)
		view.show_result(r, _frame_next)
		_frame_next = false
	if not _pending_jump.is_empty() and bool(_pending_jump.get("trace", false)):
		var pj := _pending_jump
		_pending_jump = {}
		_resolve_jump.call_deferred(pj)


func _on_shown(ms: float) -> void:
	last["mesh_ms"] = ms
	mats.shown()
	view.anim.bind(_shown_anim, view.root, str(adapter.get("id", "")))
	inspect.bones_editable = view.anim.bones_editable
	inspect.refresh(params, adapter.get("params", []), _consts)
	if view.reselect_bone():
		inspect.select_bone(view.bone_sk, view.bone)
	_show_stats()
	_say("")


func _show_stats() -> void:
	if view == null or _stats == null:
		return
	_keep_clear_of_fps()
	var s := view.stats()
	var t := "%s tris · %s verts" % [_num(int(s["tris"])), _num(int(s["verts"]))]
	var tip := "%s triangles, %s vertices, %d surfaces" % [_num(int(s["tris"])), _num(int(s["verts"])), int(s["surfaces"])]
	if last.get("ok", false):
		var total := float(last.get("compile_ms", 0.0)) + float(last.get("build_ms", 0.0)) + float(last.get("mesh_ms", 0.0))
		t += " · %d ms" % int(total)
		tip += "\nBuilt in %d ms: compile %d, build %d, meshes %d" % [int(total), int(last.get("compile_ms", 0.0)), int(last.get("build_ms", 0.0)), int(last.get("mesh_ms", 0.0))]
		if str(last.get("note", "")) != "":
			tip += "\n" + str(last["note"])
	if _stats.text != t:
		_stats.text = t
	tip = EditorIcons.tip("The build", "", tip)
	if _stats.tooltip_text != tip:
		_stats.tooltip_text = tip


## Nothing under the FPS counter (a CanvasLayer over every screen, at the top right): where
## it's over the header, the actions sit right of it if they fit there (the gap before them
## spans it), else left of it (the gap after them does).
func _keep_clear_of_fps() -> void:
	if _gap_before == null or not is_visible_in_tree():
		return
	var before := 0.0
	var after := 0.0
	if Settings.fps_counter and not is_instance_valid(_fps):
		for n in get_tree().root.get_children():
			if n is FpsCounter:
				_fps = n
	var header := _gap_before.get_parent() as Control
	if Settings.fps_counter and is_instance_valid(_fps) and _fps.label:
		var r: Rect2 = _fps.label.get_global_rect()
		if _fps.graph:
			r = r.merge(_fps.graph.get_global_rect())
		r = r.grow_individual(6, 0, 6, 0)
		var h := header.get_global_rect()
		var sep := 4.0
		var acts := 0.0   # (the actions' width, their separations in)
		for c in header.get_children().slice(_gap_before.get_index() + 1, _gap_after.get_index()):
			if c is Control and c.visible:
				acts += (c as Control).get_combined_minimum_size().x + sep
		if r.position.y < h.end.y and r.end.y > h.position.y and r.end.x > h.position.x and r.position.x < h.end.x:
			if h.end.x - r.end.x >= acts:
				before = maxf(0.0, (h.end.x - acts) - r.position.x)
			else:
				after = maxf(0.0, h.end.x - r.position.x)
	if absf(_gap_before.custom_minimum_size.x - before) > 0.5:
		_gap_before.custom_minimum_size.x = before
	if absf(_gap_after.custom_minimum_size.x - after) > 0.5:
		_gap_after.custom_minimum_size.x = after


static func _num(n: int) -> String:
	var s := str(n)
	var o := ""
	while s.length() > 3:
		o = "," + s.right(3) + o
		s = s.left(s.length() - 3)
	return s + o


func _refresh_custom_params(s: Script) -> void:
	var defs := MorpheasAdapters.params_of(s)
	if str(defs) == str(adapter.get("params", [])):
		return
	adapter["params"] = defs
	for d in defs:
		if not params.has(d[0]):
			params[d[0]] = d[1]
	_fill_params()


func _on_edited(path: String) -> void:
	_say("")
	mats.edited(path)
	if path == str(adapter.get("source", "")):
		if MorpheasDebug.is_stopped():
			MorpheasDebug.cancel_build()   # (the paused build is stale: let it go)
		_trace = {}
		request_build(DEBOUNCE)


func _on_saved(path: String) -> void:
	_say("saved " + path.get_file())
	mats.saved(path)
	if not LiveLink.auto_reload and DisplayServer.get_name() != "headless" and not EditTarget.is_mod():
		LiveLink.reload([path])   # (this window's hot reload, when it doesn't watch the files itself)
	if path == EditTarget.read_path(CustomAssets.REGISTRY) or path.begins_with(CustomAssets.DIR):
		var id := str(adapter.get("id", ""))
		reload_adapters()
		adapter = MorpheasAdapters.find(adapters, id) if not MorpheasAdapters.find(adapters, id).is_empty() else adapter


func save() -> bool:
	if not EditTarget.writable():
		_say("can't save here: make a mod (the Mod Editor)")
		return false
	var ok := code.save()
	if not ok:
		_say("couldn't save")
	return ok


func save_all() -> void:
	for p in code.order:
		if code.is_dirty(p):
			code.save(p)


func discard() -> void:
	for p in code.order:
		if code.is_dirty(p):
			code.revert(p)


## Asks about unsaved code (save / discard / stay), then `next`.
func guard(next: Callable) -> void:
	if not dirty:
		next.call()
		return
	UI.unsaved(self, "Morpheas", save_all, discard, next)


func _say(msg: String) -> void:
	if _note == null:
		return
	var p := str(adapter.get("source", ""))
	var st := ""
	if MorpheasDebug.is_stopped():
		st = "  ·  paused at line %d (%s)" % [int(MorpheasDebug.at.get("line", 0)), str(MorpheasDebug.at.get("reason", ""))]
	elif _task >= 0:
		st = "  ·  building" + (" under the debugger" if bool(_out.get("debug", false)) else "")
	_note.text = (msg + "  -  " if msg != "" else "") + "%s%s  ·  saving into %s%s" % [p.get_file(), "  (unsaved)" if code and code.is_dirty(p) else "", EditTarget.label(), st]


# --- Debugging -------------------------------------------------------------------------

func toggle_debug() -> void:
	debug_on = not debug_on
	_debug_btn.set_pressed_no_signal(debug_on)
	request_build(0.0)


func _on_breakpoints(path: String) -> void:
	if path != str(adapter.get("source", "")):
		return
	var lines := code.breakpoints_of(path)
	for l in MorpheasDebug.breakpoints.keys():
		if not int(l) in lines:
			MorpheasDebug.set_breakpoint(int(l), false)
	for l in lines:
		if not MorpheasDebug.breakpoints.has(l):
			MorpheasDebug.set_breakpoint(l, true)
	dbg.show_breakpoints(MorpheasDebug.breakpoints)
	if not lines.is_empty() and not debug_on:
		debug_on = true
		_debug_btn.set_pressed_no_signal(true)
		request_build(0.0)


func debug_continue() -> void:
	if MorpheasDebug.is_stopped():
		MorpheasDebug.resume(MorpheasDebug.RUN)
		return
	if not debug_on:
		debug_on = true
		_debug_btn.set_pressed_no_signal(true)
	request_build(0.0)


func debug_step(how: int) -> void:
	if MorpheasDebug.is_stopped():
		MorpheasDebug.resume(how)
		return
	debug_on = true
	_debug_btn.set_pressed_no_signal(true)
	_start_mode = MorpheasDebug.STEP_INTO   # (not running: a build that stops at its first line)
	request_build(0.0)


func debug_to_cursor() -> void:
	var c := code.edit()
	if c == null or code.current != str(adapter.get("source", "")):
		return
	var line := c.get_caret_line() + 1
	if MorpheasDebug.is_stopped():
		MorpheasDebug.resume(MorpheasDebug.RUN, line)
		return
	_start_line = line
	request_build(0.0)


func debug_pause() -> void:
	if MorpheasDebug.active:
		MorpheasDebug.pause()


func debug_stop() -> void:
	MorpheasDebug.cancel_build()


func _poll_debug() -> void:
	var stopped := MorpheasDebug.active and MorpheasDebug.is_stopped()
	if stopped and not _shown_stop:
		_shown_stop = true
		var at: Dictionary = MorpheasDebug.at
		dbg.show_stop(at)
		dbg.show_breakpoints(MorpheasDebug.breakpoints)
		code.set_executing(str(adapter.get("source", "")), int(at.get("line", 0)))
		var part := MorpheasBuild.partial_of(at)
		view.show_partial(part.get("arrays"), true)
		inspect.set_partial({"name": part.get("name", ""), "tris": part.get("tris", 0)} if part.has("arrays") else {})
		_dock.current_tab = _dock.get_tab_idx_from_control(dbg.vars)
		_say("")
	elif not stopped and _shown_stop:
		_clear_stop()


func _clear_stop() -> void:
	if not _shown_stop:
		return
	_shown_stop = false
	code.set_executing("", 0)
	view.show_partial(null)
	inspect.set_partial({})
	dbg.clear_stop()
	_say("")


# --- The inspector, picking, the code that made a part ---------------------------------------

func _on_picked(hit: Dictionary) -> void:
	view.select_bone(null, -1)
	if not hit.has("node"):
		inspect.select(null)
		view.highlight(-1)
		return
	var pi := int(hit.get("part", -1))
	var si: int = int(view.parts[pi]["surface"]) if pi >= 0 else -1
	inspect.select(hit["node"], 0 if pi >= 0 else -1)
	view.highlight(pi)
	if hit.get("ctrl", false):
		jump_to_maker(hit["node"], si, int(hit.get("face", -1)))


## Goes to the line that made node `n`'s surface `si` (its triangle `face`, if given): from the
## build's trace (a trace build first, if the code changed since the last).
func jump_to_maker(n: Node, si: int, face: int) -> void:
	var pj := {"node": n, "surface": si, "face": face}
	if _trace.is_empty() or str(_trace.get("src", "")) != code.text_of(str(adapter["source"])):
		pj["trace"] = true
		_pending_jump = pj
		request_build(0.0)
		_say("tracing which line makes what...")
		return
	_resolve_jump(pj)


func _resolve_jump(pj: Dictionary) -> void:
	var si := int(pj.get("surface", -1))
	if si < 0:
		for p in view.parts:
			if p["node"] == pj.get("node"):
				si = int(p["surface"])
	var hit := MorpheasBuild.line_for(_trace, si, int(pj.get("face", -1)))
	if hit.is_empty():
		_say("not tracked: no builder Morpheas follows made this (a node's own meshes, or code outside this file)")
		return
	code.goto_line(int(hit["line"]), str(adapter["source"]))
	for i in view.parts.size():
		if int(view.parts[i]["surface"]) == si and (int(pj.get("face", -1)) < 0 or (int(pj["face"]) >= int(view.parts[i]["tri_offset"]) and int(pj["face"]) < int(view.parts[i]["tri_offset"]) + int(view.parts[i]["tris"]))):
			view.highlight(i, int(hit["from"]), int(hit["to"]))
			inspect.select(view.parts[i]["node"], 0)
			break
	_say("made by line %d (%d triangles)" % [int(hit["line"]), int(hit["to"]) - int(hit["from"])])


func _on_param_edited(k: String, v: Variant) -> void:
	if adapter.get("custom", false) and not adapter.has("kit_of"):
		var src := code.text_of(str(adapter["source"]))
		var rw := MorpheasInspect.rewrite_param(src, k, v)
		if not rw.is_empty():
			code.rewrite_line(str(adapter["source"]), int(rw[0]), str(rw[1]))
	params[k] = v
	_fill_params()
	request_build(0.05)


func _on_const_edited(name: String, v: Variant) -> void:
	var path := str(adapter["source"])
	var rw := MorpheasInspect.rewrite_const(code.text_of(path), name, v)
	if rw.is_empty():
		_say("%s isn't a one-line literal: edit it in the code" % name)
		return
	code.rewrite_line(path, int(rw[0]), str(rw[1]))
	_say("%s = %s (line %d)" % [name, MorpheasInspect.literal(v), int(rw[0])])


## A bone's rest position edited (the inspector, a dragged joint): its row of the code's BONES
## rewritten (one undo step) - the preview rebuilds from the code.
func _on_bone_edited(sk: Skeleton3D, b: int, rest: Vector3) -> void:
	if not view.anim.bones_editable or sk == null or not is_instance_valid(sk):
		_say("this skeleton isn't the code's: read-only here")
		return
	var path := str(adapter["source"])
	var name := sk.get_bone_name(b)
	var rw := MorpheasInspect.rewrite_bone(code.text_of(path), name, rest)
	if rw.is_empty():
		_say("%s isn't a one-line row of BONES: edit it in the code" % name)
		return
	code.rewrite_line(path, int(rw[0]), str(rw[1]))
	request_build(0.05)
	_say("%s's rest at %s (line %d)" % [name, MorpheasInspect.literal(rest), int(rw[0])])


# --- New assets, the game --------------------------------------------------------------

func new_asset_dialog() -> void:
	_name_dialog("NEW ASSET", "My asset", func(label):
		var r := MorpheasNew.create(label)
		_after_new(r))


func duplicate_dialog() -> void:
	if adapter.is_empty():
		return
	_name_dialog("DUPLICATE AS NEW ASSET", str(adapter["label"]) + " copy", func(label):
		var r := MorpheasNew.duplicate_adapter(adapter, label, emp, params)
		_after_new(r))


func _after_new(r: Dictionary) -> void:
	if r.has("error"):
		_say(str(r["error"]))
		return
	reload_adapters()
	select("asset:" + str(r["id"]))
	_say("new asset %s: %s" % [r["id"], r["path"]])


## A small panel asking for a name (Enter / Create, Esc / Cancel).
func _name_dialog(title: String, fill: String, done: Callable) -> void:
	var pp := PopupPanel.new()
	pp.name = "NameDialog"
	pp.theme = NeonTheme.build()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	pp.add_child(box)
	box.add_child(UI.label(title, 18, ACCENT))
	var le := LineEdit.new()
	le.text = fill
	le.custom_minimum_size.x = 360
	le.add_theme_font_size_override("font_size", 16)
	le.tooltip_text = EditorIcons.tip("Name", "Enter", "The asset's name (its file and id are made from it).")
	box.add_child(le)
	var row := HBoxContainer.new()
	var ok := func():
		var t := le.text.strip_edges()
		pp.hide()
		pp.queue_free()
		if t != "":
			done.call(t)
	le.text_submitted.connect(func(_t): ok.call())
	row.add_child(_btn("Create", "accept", "Enter", "Makes it and opens its code.", ok, "Create"))
	row.add_child(_btn("Cancel", "close", "Esc", "Makes nothing.", func(): pp.hide(); pp.queue_free(), "Cancel"))
	box.add_child(row)
	add_child(pp)
	pp.popup_centered()
	le.grab_focus()
	le.select_all()


func spawn_in_game() -> void:
	if not adapter.get("custom", false):
		return
	if code.is_dirty(str(adapter["source"])):
		_say("save first: the game builds the asset as saved")
		return
	var n := CustomAssets.spawn_near(get_tree(), str(adapter["asset"]), seed, params)
	_say("placed in front of you" if n else "no game running under Talos (open Talos from a game: F8)")


# --- Find in files -----------------------------------------------------------------------

func find_in_files(q: String) -> void:
	if q.strip_edges() == "" or _find_task >= 0:
		return
	_dock.current_tab = _dock.get_tab_idx_from_control(_find_results.get_parent())
	var out: Array = []
	_find_out = out
	var rx := _find_regex.button_pressed
	_find_task = WorkerThreadPool.add_task(func(): out.append_array(MorpheasBuild.search(q, rx)), false, "morpheas find")


func _show_find() -> void:
	_find_results.clear()
	for m in _find_out:
		var i := _find_results.add_item("%s:%d   %s" % [str(m[0]).trim_prefix("res://"), int(m[1]), str(m[2]).strip_edges().left(160)])
		_find_results.set_item_metadata(i, [m[0], m[1]])
		_find_results.set_item_tooltip(i, "%s, line %d - click to open it there" % [m[0], int(m[1])])
	if _find_out.is_empty():
		var i := _find_results.add_item("nothing found")
		_find_results.set_item_metadata(i, ["", 0])
		_find_results.set_item_tooltip(i, "No script or shader has it.")


# --- Keys, Talos -------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or has_meta("talos_parked") or has_meta("talos_off"):
		return
	var k := event as InputEventKey
	if k == null or not k.pressed:
		return
	var f := get_viewport().gui_get_focus_owner()
	if f is CodeEdit and code.is_ancestor_of(f) and code.key(k):
		get_viewport().set_input_as_handled()
		return
	if k.echo:
		return
	var act := Callable()
	if k.ctrl_pressed and k.keycode == KEY_S:
		act = save
	elif k.ctrl_pressed and k.keycode == KEY_N:
		act = new_asset_dialog
	elif k.ctrl_pressed and k.keycode == KEY_B:
		act = toggle_assets
	elif k.ctrl_pressed and k.shift_pressed and k.keycode == KEY_F:
		act = func(): _dock.current_tab = _dock.get_tab_idx_from_control(_find_results.get_parent()); _find_files.grab_focus()
	elif k.keycode == KEY_F5:
		act = debug_stop if k.shift_pressed else debug_continue
	elif k.keycode == KEY_F8:
		act = debug_pause
	elif k.keycode == KEY_F10:
		act = debug_to_cursor if k.ctrl_pressed else func(): debug_step(MorpheasDebug.STEP_OVER)
	elif k.keycode == KEY_F11:
		act = func(): debug_step(MorpheasDebug.STEP_OUT if k.shift_pressed else MorpheasDebug.STEP_INTO)
	elif k.keycode == KEY_F9 and f is CodeEdit:
		act = func():
			var c := f as CodeEdit
			c.set_line_as_breakpoint(c.get_caret_line(), not c.is_line_breakpointed(c.get_caret_line()))
	elif k.keycode == KEY_F1:
		act = func(): EditorDocs.open(self, DOCS)
	if act.is_valid():
		get_viewport().set_input_as_handled()
		act.call()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or has_meta("talos_parked"):
		return
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit:
		return
	match k.keycode:
		KEY_R:
			reroll()
		KEY_W:
			_wire.button_pressed = not _wire.button_pressed
		KEY_K:
			var bn := find_child("Bones", true, false) as Button
			if bn:
				bn.button_pressed = not bn.button_pressed
		KEY_SPACE:
			if not view.anim.has_motion():
				return
			view.anim.toggle()
		KEY_ESCAPE:
			if not embedded:
				get_viewport().set_input_as_handled()
				TalosNav.go(get_tree(), "menu", guard)
				return
		_:
			return
	get_viewport().set_input_as_handled()


func talos_shown() -> void:
	_say("")


## The Mod Editor switched mods: your assets are the new target's.
func target_changed() -> void:
	reload_adapters()
	_say("")


## (LiveLink, rebuilding Talos's tools after their code changed) What to reopen.
func live_state() -> Dictionary:
	return {"adapter": str(adapter.get("id", "")), "seed": seed, "emp": emp, "params": params, "files": code.order.duplicate()}


func live_restore(st: Dictionary) -> void:
	for p in st.get("files", []):
		if FileAccess.file_exists(str(p)):
			code.open_file(str(p))
	seed = int(st.get("seed", seed))
	emp = str(st.get("emp", emp))
	_seed_box.set_value_no_signal(seed)
	select(str(st.get("adapter", "")))
	params.merge(st.get("params", {}), true)
	_fill_params()
	request_build(0.0)
