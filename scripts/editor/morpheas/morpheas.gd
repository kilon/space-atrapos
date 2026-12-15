extends Control
## Morpheas (Talos > Morpheas, the rail's first tool; Ctrl+1): the game's assets in one
## editor - its procedural generators live (their code and what it builds, side by
## side) and its models as ECurve objects, modelled with ECurves (F6; MorpheasModel:
## the MeshEditor hosted, its viewport, browser, toolbar and side panel Morpheas's).
## On the left the assets (ECurves' browser: the models, primitives, materials - and
## every generator, MorpheasAdapters, as its Code tab: ships, stations, monsters, towns,
## bridges, plants, animals, rocks, your own assets from data/assets.json) over the tools
## (ECurves' side panel, the inspector - MorpheasInspect: what was built, every value
## live - the recipe's steps); in the middle the one viewport (ECurves': a generator's
## build as plain meshes beside the ECurve object being modelled - MorpheasView: the
## seed, the empire, the knobs, bones, the animation bar). One bar over it all (morpheas_bar.gd):
## the tools, the modes, the viewport's tools, the actions. No code panel or debugger dock since
## 2026-12-10: Morpheas keeps a copy of the asset's files out of sight (MorpheasCode) that its builds
## read and its own edits (a colour, a bone, a constant) write.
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
const BAR := "res://scripts/editor/morpheas/morpheas_bar.gd"
const LINK := "res://scripts/editor/morpheas/morpheas_link.gd"

var embedded := false
var adapters: Array = []
var adapter: Dictionary = {}
var seed := 1
var emp := "minoa"
var params := {}
var debug_on := false
var dirty: bool:
	get:
		var pane := find_child("CodePane", true, false)
		return (code != null and code.any_dirty()) or (model.ed != null and model.ed.dirty) or (pane != null and bool(pane.get("dirty")))

var code: MorpheasCode
var view: MorpheasView
var inspect: MorpheasInspect
var props_tab: MorpheasPropsTab     # (Tools > Properties: the asset's PROPS as sliders)
var prop_schema: Array = []         # (the asset's PROPS, from its last compiled build)
var prop_script: Script             # (that build's script: its parts' properties - AssetParts)
var prop_group := ""                # (whose properties: assets sharing them share their values - AssetProps.group_of)
## Values set on an asset's properties, by group: one set for the assets sharing them (a ship and its insides - what's
## changed on one is changed on the other), put in when either is picked.
static var shared_props := {}
var parts: MorpheasParts            # (the Parts tab: parts added, made again, snapped)
var curves: MorpheasCurves          # (a part's shape curves: Tab on a part - its Edit mode)
var _gen_thumbs: MorpheasThumbs     # (the Generated and Parts tabs' turntables: gen_thumbs())
var _props_ctx := ""                # (what the Properties tab shows: "" the asset, else a part)
var _props_node: Node3D             # (a part on its own the Properties tab shows: its changes made on it)
var dbg := MorpheasDebugPanel.new()
## The panels closed when Morpheas opens (their switches in the header open them).
const DEFAULT_CLOSED := []
## Panels off Morpheas's UI: the code and its dock (output, debugger, find in files) - Morpheas models.
const RETIRED: Array = []   # (none left to retire: since 2026-12-10 the code and the debugger's dock aren't made at all)
## The panels' frames: switches in the header open and close them, a divider dragged past a panel closes it, a title double-clicked maximises (MorpheasPanels).
var panels := MorpheasPanels.new()
var index := GdIndex.new()
## The shaders live, the textures in 2D, a material's values written back (MorpheasMaterials).
var mats := MorpheasMaterials.new()
## The last build: {ms (compile, build, meshes), ok, errors, stats}.
var last := {}
## Modelling: ECurves (the MeshEditor) hosted - its viewport, browser, toolbar and side panel are Morpheas's.
var model := MorpheasModel.new()
## The asset's recipe: its steps (a base, your layer, code modifiers), guides, saved beside the model (MorpheasRecipe).
var recipe: MorpheasRecipe
## The Tools panel's Steps tab (MorpheasSteps).
var mat_tab: MorpheasMaterialTab
var steps_panel: MorpheasSteps
var mods_panel = null   # (unused since 2026-12-10: no Modifiers tool)
## The file the debugger is on (the generator's source, or one of the recipe's modifiers).
var _dbg_path := ""
## What to open on: "" a generator (the first), "model" ECurves (F6 from elsewhere, the Mod Editor, tests).
var start_on := ""
## The modelling focus asked for before Morpheas is opened standalone (TalosNav.open("mesh")).
static var start_model := false

var _note: Label
var _stats: Label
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
	add_to_group("live_settle")   # (LiveLink waits for its workers before a hot reload - live_settle)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	MorpheasDebug.install_logger()
	Cosmos.start_noise()   # (the game's shared 3D noise, which most world shaders sample: made at the title in a game)
	if TalosNav.focus_model:
		start_on = "model"
		TalosNav.focus_model = false
	recipe = MorpheasRecipe.new(self)
	_build()
	reload_adapters()
	if start_on == "model":
		focus("model")   # (ECurves first: no generator built till one's picked)
	else:
		open_first()


## The Generated tab's first entry opened (Morpheas's start): as if double-clicked - its name over the
## viewport, its row highlighted (not the generator's bare defaults, which may be no entry's: a ship's
## "small" is a size the list doesn't show).
func open_first() -> void:
	var es: Array = model.entries() if model else []
	if not es.is_empty():
		var e: Dictionary = es[0]
		select(str(e["id"]), e["set"], e.get("emp"))
	else:
		select(str(adapters[0]["id"]) if not adapters.is_empty() else "")


## The code's index (completion, go to definition) made on a worker - once, when code is first shown.
func _ensure_index() -> void:
	if _index_started:
		return
	_index_started = true
	var ix := index
	_index_task = WorkerThreadPool.add_task(func(): ix.build(), false, "morpheas index")


var _index_started := false


## (LiveLink, before a hot reload) Work on the workers: LiveLink puts the reload off till it's done (no blocking wait on
## the main thread - a build that needed the main thread meanwhile froze the playtest twice, 2026-12-11).
func live_busy() -> bool:
	for t in [_task, _index_task, _find_task, recipe._task if recipe else -1]:
		if int(t) >= 0 and not WorkerThreadPool.is_task_completed(int(t)):
			return true
	var ct = model.ed.curve_tools if model and model.ed else null
	if ct:
		for j in ct.get_meta("convert_running", []):
			if not WorkerThreadPool.is_task_completed(int(j[0])):
				return true
	return false


## (LiveLink, before it hot reloads scripts) Its work on worker threads finished first: a script's code changed under a
## lambda still running on a worker corrupts memory (it crashed playtests). Its results let go - a build cut short is
## made again.
func live_settle() -> void:
	MorpheasDebug.cancel_build()
	var was_building := _task >= 0
	for t in [_task, _index_task, _find_task, recipe._task if recipe else -1]:
		if t >= 0:
			WorkerThreadPool.wait_for_task_completion(t)
	_task = -1
	_index_task = -1
	_find_task = -1
	if recipe:
		recipe._task = -1
	var ct = model.ed.curve_tools if model and model.ed else null
	if ct:
		for j in ct.get_meta("convert_running", []):
			WorkerThreadPool.wait_for_task_completion(int(j[0]))
		ct.set_meta("convert_running", [])
	if was_building and is_inside_tree():
		request_build.call_deferred(0.2)


func _exit_tree() -> void:
	MorpheasDebug.cancel_build()   # (a paused build let go: every hook off)
	mats.stop()
	model.stop()
	for t in [_task, _index_task, _find_task, recipe._task if recipe else -1]:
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
		col = TalosNav.wrap(UI.modal(self, ACCENT, Vector2.ZERO, true), "morpheas", func(id):
			if id == "mesh":
				focus("model")   # (F6: ECurves is Morpheas's modelling)
			else:
				TalosNav.go(get_tree(), id, guard))
	col.add_theme_constant_override("separation", 4)
	var hd: Array = TalosNav.header("MORPHEAS", "", ACCENT)
	var header: HBoxContainer = hd[0]
	header.name = "Header"
	header.add_theme_constant_override("separation", 4)
	_note = hd[1]
	# The actions of what's open: the generator's code (new, duplicate, spawn, revert, save) or the ECurve
	# object's (ECurves' own: new, import, save, save as, variants, undo, redo) - one group shown at a time.
	var acts := HBoxContainer.new()
	acts.name = "CodeActions"
	acts.add_theme_constant_override("separation", 4)
	header.add_child(acts)
	acts.add_child(_icon("New asset", "new", Keybinds.ref("talos_new"), "A generator of your own from the template (PARAMS and build(seed, params)) in\nscripts/world/assets/, listed in data/assets.json - in your mod in the Mod Editor.", new_asset_dialog))
	acts.add_child(_icon("Duplicate as new asset", "duplicate", "", "A copy of this generator as an asset of your own: its code as a kit beside it,\nyours to change - the game's own stays as it is.", duplicate_dialog))
	_spawn_btn = _icon("Spawn in game", "land", "", "Places this asset (as saved) in front of you in the game Talos is open over:\nby your ship in space, a few steps ahead on foot.", spawn_in_game)
	acts.add_child(_spawn_btn)
	acts.add_child(_icon("Revert", "reload", "", "The asset as its code makes it: every part of the generator's back as it was made, your layer's\nECurve objects deleted, the parts' own knobs at their defaults - and the code's unsaved edits dropped.\nIts empire, size and seed stay. One undo step.", revert_all))
	acts.add_child(_btn("Save", "save", Keybinds.ref("talos_save"), "Writes the file shown - into the game, or your mod in the Mod Editor. The running game hot reloads it\n(this window's and a playtest's); until then the game runs the saved code. Your ECurve objects beside\nthe build are saved too (the model and its recipe; the first time, it asks where).", save, "Save"))
	var macts := HBoxContainer.new()
	macts.name = "ModelActions"
	macts.add_theme_constant_override("separation", 4)
	macts.visible = false
	header.add_child(macts)
	var help := EditorIcons.docs_button(self, DOCS)
	help.pressed.disconnect(help.pressed.get_connections()[0]["callable"])
	help.pressed.connect(func(): EditorDocs.open(self, docs_section()))
	header.add_child(EditorIcons.small(help, "docs", help.tooltip_text))
	col.add_child(header)   # (laid out as one bar with the viewport's tools - morpheas_bar.gd, at the end of _build)
	# The assets (ECurves' browser: models, primitives, materials - and the generators, Code) over the tools
	# (ECurves' side panel, the inspector) on the left; the viewport (ECurves', the generator's build in it)
	# with its toolbar over the dock (output, debugger, search) in the middle; the code on the right (it
	# closes) - every splitter draggable, every panel framed and switched (MorpheasPanels).
	var split := HSplitContainer.new()
	split.name = "Split"
	split.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(split)
	_build_middle(split)
	model.take_header(macts)
	panels.order = ["tools", "preview"]   # (left to right)
	panels.retired = RETIRED.duplicate()
	panels.settle(split)
	# The panels' switches (open / close each) in the header, before the docs button: the header always shown.
	var sw := panels.switches()
	header.add_child(sw)
	header.move_child(sw, macts.get_index() + 1)
	# The code and the debugger's dock closed at first: the viewport and the assets have the room (their switches open them).
	for id in DEFAULT_CLOSED:
		panels.close(id)
	if not embedded:
		UI.scale_fonts(col, "menu", 1.15)
	_built = true
	_add_tutorial_button()
	load(BAR).apply(self)   # (one bar: the header and the viewport's tools merged, every control its height)
	_link()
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


## The panels, left to right: the tools, the viewport (the code's buffer and the debugger kept out of sight, unshown).
func _build_middle(split: HSplitContainer) -> void:
	var left := VSplitContainer.new()
	left.name = "LeftSplit"
	left.size_flags_horizontal = SIZE_FILL   # (its own width: the viewport takes the rest)
	left.size_flags_vertical = SIZE_EXPAND_FILL
	left.custom_minimum_size.x = 240
	split.add_child(left)
	split.split_offset = 90   # (330 px at the start: ECurves' panel and the browser's pictures fit)
	var right := HSplitContainer.new()
	right.name = "CodeSplit"
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.size_flags_vertical = SIZE_EXPAND_FILL
	split.add_child(right)
	var box := VBoxContainer.new()
	box.name = "Middle"
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	box.size_flags_stretch_ratio = 1.0
	box.custom_minimum_size.x = 300
	box.add_theme_constant_override("separation", 4)
	right.add_child(box)   # (in the tree before ECurves is made in it: it builds once, where it stays)
	var kept := Control.new()   # (what Morpheas keeps working out of sight: the code's copy, the debugger's tabs, ECurves' panels)
	kept.name = "KeptOutOfSight"
	kept.visible = false
	kept.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(kept)
	kept.add_child(_build_code())   # (the asset's files as the builds read them: no panel)
	var vs := VSplitContainer.new()
	vs.name = "MiddleSplit"
	vs.size_flags_vertical = SIZE_EXPAND_FILL
	vs.size_flags_horizontal = SIZE_EXPAND_FILL
	vs.split_offset = 0
	box.add_child(vs)
	var hs2 := VBoxContainer.new()
	hs2.name = "ViewSplit"
	hs2.size_flags_horizontal = SIZE_EXPAND_FILL
	hs2.size_flags_vertical = SIZE_EXPAND_FILL
	vs.add_child(hs2)
	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = SIZE_EXPAND_FILL
	vbox.size_flags_vertical = SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 4)
	# The viewport's toolbar: one row - the generator's controls (seed, empire, knobs, ground, bones, 2D),
	# then ECurves' tools, the panel's buttons at its end.
	var bar := HBoxContainer.new()
	bar.name = "PreviewBar"
	bar.add_theme_constant_override("separation", 4)
	vbox.add_child(bar)
	var row := HBoxContainer.new()   # (the generator's group: the first of ECurves' toolbar's flow - they wrap as one)
	row.name = "PreviewTools"
	row.add_theme_constant_override("separation", 4)
	bar.add_child(row)
	# (since 2026-12-09 no seed, reroll, empire or knobs here - an entry of the asset browser is its empire and type,
	# its knobs in Tools > Properties)
	row.add_child(_tools_toggle())
	var ab := _icon("Assets", "generated", Keybinds.ref("morpheas_assets"), "The asset browser: every asset in folders by category and empire - double-click one to open it.", open_asset_browser)
	ab.name = "AssetBrowserButton"
	row.add_child(ab)
	row.add_child(_toggle("Ground", "Ground", "ground", "", "A dark floor under the scene (off: it floats, as in space).", true, func(on): view.set_ground(on)))
	var cb := _toggle("CodeButton", "Code", "code", Keybinds.ref("morpheas_code"), "Edit this asset's code in Proteas, beside the viewport: its look script opens in the real IDE (the code, its\nStructure, the Messages). Saving compiles it and the asset builds again here at once; Ctrl+S saves while the caret is in\nthe pane. Another asset opened: the pane follows it.", false, func(on): toggle_code_pane(on))
	row.add_child(cb)
	row.add_child(_toggle("Bones", "Show bones", "bones", Keybinds.ref("morpheas_bones"), "Shows or hides the skeleton over what's in the viewport - a generator's build or a model of\nyours (a character's rig): each bone to its parent, its joints. On a generator's build, click a\njoint to pick its bone; drag the picked one to move it (in the code's BONES).", true, func(on): view.set_bones(on)))
	var gi := _icon("Add the generator here", "morpheas", "", "The generator's build added to this model: your ECurve objects stay, the build is its base from now\non (a rebuild - the code, the seed, the knobs - replaces just that).", func(): model.generate_into())
	gi.name = "GenerateInto"
	gi.visible = false
	row.add_child(gi)
	hs2.add_child(panels.frame(vbox, "preview", "Viewport", bar))
	# The one viewport: ECurves' (its camera, light, grid, tools), the generator's build in it as the scene's
	# base (MorpheasView, laid over it); under it the build's motion bar and counts.
	model.make(self, vbox)
	model.take_toolbar(bar)
	bar.move_child(model.ed._toolbar, 0)   # (the panel's buttons stay at the row's end)
	bar.remove_child(row)
	model.ed._toolbar.add_child(row)
	model.ed._toolbar.move_child(row, 0)
	view = MorpheasView.new()
	view.name = "Preview"
	view.picked.connect(_on_picked)
	view.ready_shown.connect(_on_shown)
	view.clearing.connect(func(): model.unlink_ecurves())   # (a new build: your edits to its ECurve objects kept)
	view.bone_picked.connect(func(sk, b): inspect.select_bone(sk, b))
	view.bone_moved.connect(_on_bone_edited)
	view.attach(model.ed)
	var gen := VBoxContainer.new()
	gen.name = "BuildBar"
	gen.add_theme_constant_override("separation", 4)
	vbox.add_child(gen)
	gen.add_child(view.anim.build_bar())
	_stats = UI.label("", 14, UI.TEXT_DIM)
	_stats.name = "Stats"
	_stats.mouse_filter = MOUSE_FILTER_STOP   # (its tooltip: the whole breakdown)
	gen.add_child(_stats)
	inspect = MorpheasInspect.new()
	inspect.name = "Inspector"
	inspect.view = view
	inspect.model_of = _ed_model   # (a method, not a lambda: a lambda's code goes with a hot reload of this script - kept, it corrupts)
	inspect.param_edited.connect(_on_param_edited)
	inspect.const_edited.connect(_on_const_edited)
	inspect.jump_to_maker.connect(func(n, s): jump_to_maker(n, s, -1))
	inspect.node_picked.connect(func(_n): pass)
	inspect.bone_selected.connect(func(sk, b): view.select_bone(sk, b))
	inspect.bone_edited.connect(_on_bone_edited)
	mats.attach(self, vbox, row)
	var t2 := row.get_node_or_null("Toggle2D") as Control
	if t2:
		t2.visible = false   # (no 2D preview button on the toolbar since 2026-12-09: a texture's generator shows its 2D itself)
	# The tools (since 2026-12-09; no Modifiers since 2026-12-10): Object (the objects' list, the selection's place, turn
	# and size), Layers (the scene's layers and their objects), Materials, Properties (what's about the selection), References.
	# ECurves' own side panel and browser are kept, out of sight (their code, keys and the material editor work on);
	# the inspector too (bone picks, the debugger's partial parts and Ctrl+click to the code use it) - no tab of its own.
	kept.add_child(inspect)
	var tabs := TabContainer.new()
	tabs.name = "ToolTabs"
	tabs.custom_minimum_size = Vector2(220, 160)
	tabs.add_theme_font_size_override("font_size", 14)
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.size_flags_stretch_ratio = 1.0
	var side: Control = MorpheasModel.detach(model.ed._right_panel)
	side.name = "Modelling"
	kept.add_child(side)
	mat_tab = MorpheasMaterialTab.new()
	mat_tab.setup(model.ed, side.find_child("Sec_MATERIAL", true, false))   # (ECurves' material editor: a tab of its own)
	tabs.add_child(_object_tab(side))
	kept.add_child(_steps_panel())   # (the recipe's steps: no UI - the Layers tool replaces them; the recipe runs on underneath)
	tabs.add_child(_layers_tab())
	tabs.add_child(mat_tab)
	props_tab = MorpheasPropsTab.new()
	props_tab.changed.connect(_on_prop_changed)   # (a property is a knob: the asset rebuilt, kept with the scene - or a part on its own made again)
	tabs.add_child(props_tab)
	_knobs_box()
	_props_heal()
	_dress_tabs(tabs)
	var assets: Control = MorpheasModel.detach(model.ed._left_panel)
	kept.add_child(assets)   # (the browser's lists, out of sight: the asset browser - a button on the toolbar - is the way in)
	left.add_child(panels.frame(tabs, "tools", "Tools"))
	model.build_gen_tab()
	_make_parts()
	kept.add_child(_build_dock())   # (the debugger's widgets, unshown since 2026-12-10: the build's code reaches them)


## The asset browser (a button on the viewport's toolbar, Ctrl+O): every asset in folders by category and empire.
func open_asset_browser() -> Node:
	return load("res://scripts/editor/morpheas/morpheas_asset_browser.gd").open(self)


## (the old Assets panel's switch) The asset browser.
func toggle_assets() -> Node:
	return open_asset_browser()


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
	code.shown.connect(func(p): _say(""); _debug_follows(p))
	code.custom_minimum_size.x = 240
	code.size_flags_stretch_ratio = 0.5   # (a third of the width right of the browser: the viewport the rest)
	code.size_flags_horizontal = SIZE_EXPAND_FILL
	return code


func _build_dock() -> Control:
	var lower := VBoxContainer.new()
	lower.name = "MorpheasDebugger"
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
	bar.add_child(_icon("Continue", "play", Keybinds.ref("debug_continue"), "Goes on to the next breakpoint (not paused: builds now under the debugger).", debug_continue))
	bar.add_child(_icon("Pause", "pause", Keybinds.ref("debug_pause"), "Stops the debugged build at its next statement.", debug_pause))
	bar.add_child(_icon("Step over", "next", Keybinds.ref("debug_step_over"), "The next line in this function (calls run through).", func(): debug_step(MorpheasDebug.STEP_OVER)))
	bar.add_child(_icon("Step into", "down", Keybinds.ref("debug_step_into"), "Into the call on this line (or the next line).", func(): debug_step(MorpheasDebug.STEP_INTO)))
	bar.add_child(_icon("Step out", "up", Keybinds.ref("debug_step_out"), "On till this function returns to its caller.", func(): debug_step(MorpheasDebug.STEP_OUT)))
	bar.add_child(_icon("Run to cursor", "skip", Keybinds.ref("debug_to_cursor"), "On till the line the caret is on.", debug_to_cursor))
	bar.add_child(_icon("Stop debugging", "close", Keybinds.ref("debug_stop"), "Lets the paused build go with every breakpoint off (it finishes in the background).", debug_stop))
	lower.add_child(top)
	_dock = TabContainer.new()
	_dock.name = "Dock"
	_dock.size_flags_vertical = SIZE_EXPAND_FILL
	_dock.add_theme_font_size_override("font_size", 14)
	lower.add_child(_dock)
	var tips := {"Output": "The asset's prints, warnings and errors.", "Stack": "The paused build's call stack.", "Variables": "The picked frame's locals and self.",
		"Watches": "Expressions evaluated at each stop.", "Console": "Evaluate at the paused frame.", "Breakpoints": "Every breakpoint: its condition, its hit count."}
	for t in dbg.tabs():
		_dock.add_child(t[1])
		t[1].name = t[0]
	for i in _dock.get_tab_count():
		_dock.get_tab_bar().set_tab_tooltip(i, EditorIcons.tip(_dock.get_tab_title(i), "", str(tips.get(_dock.get_tab_title(i), ""))))
	dbg.jump.connect(func(l): code.goto_line(l, dbg_path()))
	dbg.breakpoint_edited.connect(func(l, c, h): MorpheasDebug.set_condition(l, c, h))
	dbg.breakpoint_removed.connect(func(l): code.set_breakpoint(dbg_path(), l, false); _on_breakpoints(dbg_path()))
	return lower


# --- The assets ----------------------------------------------------------------------

func reload_adapters() -> void:
	MorpheasAdapters._builtin = []
	adapters = MorpheasAdapters.all(EditTarget.read_path(CustomAssets.REGISTRY))
	_fill_list()


## The generators in the browser (its Code tab) made again.
func _fill_list() -> void:
	if model.ed != null:
		model.fill_gens()


## Shows generator `id`: its code opens, its knobs set to their defaults - and to `set` ({knob: value}: an
## entry's type or size, from the Generated tab), its empire `whose` if it's an entry's - a build.
func select(id: String, set := {}, whose: Variant = null) -> void:
	var a := MorpheasAdapters.find(adapters, id)
	if a.is_empty():
		return
	if model != null and model.ed != null and model.ed.dirty and str(model.base_info().get("adapter", "")) != id:
		# (another asset, the scene's unsaved: asked first, nothing switched yet - Stay leaves it all as it was; before,
		# the code and knobs had switched already and the build replaced the scene's base under your layers)
		var was: String = model.stage
		focus("model")
		model.ed.guard(func():
			model.ed.new_model(true)
			focus(was)
			select(id, set, whose), func(): focus(was))
		return
	if not adapter.is_empty() and MorpheasDebug.active:
		MorpheasDebug.cancel_build()
	adapter = a
	_ensure_index()
	params = MorpheasAdapters.defaults(a)
	for k in set:
		params[k] = set[k]
	var src_path := str(a["source"])
	prop_group = AssetProps.group_of(load(src_path)) if ResourceLoader.exists(src_path) and not a.get("custom", false) else ""
	var shared: Dictionary = shared_props.get(prop_group, {})
	for k in shared:   # (what was set on an asset sharing its properties: a ship's on its insides, and back)
		params[k] = shared[k]
	_props_ctx = "?"
	mats.selected(a)
	var es: Array = a.get("empires", [])
	if whose != null and str(whose) in es:
		emp = str(whose)   # (an entry's empire)
	elif not es.is_empty() and not emp in es:
		emp = str(es[0])
	_frame_next = true
	_trace = {}
	code.open_file(str(a["source"]))
	_code_pane_follow()
	_fill_empires()
	_fill_params()
	MorpheasDebug.clear_breakpoints()
	_on_breakpoints(str(a["source"]))
	_spawn_btn.visible = a.get("custom", false)
	inspect.target = null
	_fill_list()
	model.open_generator()   # (the scene it builds into: this one if it's its, else a new one)
	request_build(0.0)
	model.set_stage("code")
	_say("")


func _fill_empires() -> void:
	if _emp_pick == null:
		return   # (no empire drop-down since 2026-12-09: the asset browser's entries are each an empire's)
	_emp_pick.clear()
	var es: Array = adapter.get("empires", [])
	_emp_pick.set_meta("has_empires", not es.is_empty())
	_emp_pick.visible = not es.is_empty() and model.scene_is_gen()
	for e in es:
		_emp_pick.add_item(str(e).capitalize() if str(e) != "" else "Independents")
		_emp_pick.set_item_metadata(_emp_pick.item_count - 1, str(e))
		if str(e) == emp:
			_emp_pick.select(_emp_pick.item_count - 1)


## The generator's knobs (its PARAMS: a ship's size, a monster's kind...) in Tools > Properties' Generator section.
func _fill_params() -> void:
	if _params_box == null or not is_instance_valid(_params_box):
		return
	for c in _params_box.get_children():
		_params_box.remove_child(c)
		c.queue_free()
	for d in adapter.get("params", []):
		_params_box.add_child(UI.label(str(d[0]).capitalize(), 14, UI.TEXT_DIM))
		_params_box.add_child(_param_control(d))
	_props_ctx = "?"   # (the Properties tab shows them again as the selection has it)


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


## A new random seed, built (no button since 2026-12-09: an asset is its entry; kept for code and tests).
func reroll() -> void:
	seed = randi() % 1000000
	request_build(0.05)


# --- Building --------------------------------------------------------------------------

## A build after `after` s of quiet (edits, knobs).
func request_build(after := DEBOUNCE) -> void:
	_want = true
	_due = Time.get_ticks_msec() + int(after * 1000.0)


func _process(delta: float) -> void:
	if recipe == null or steps_panel == null:
		_heal()   # (hot reloaded over a Morpheas made before recipes: what it lacks made now)
	if _built and not has_meta("tut_button"):
		_add_tutorial_button()   # (the tutorial's button: made if missing - a Morpheas made before it too)
	if _built and not has_meta("refs_tab"):
		_add_refs_tab()   # (Tools > References: made if missing - a Morpheas made before it too)
	if _built and (not has_meta("gen_tab") or _generator_stale()):
		_add_generator_tab()   # (Tools > Generator: made if missing - or again, made by older code)
	if _built and not has_meta("layout_0209b"):
		set_meta("layout_0209b", true)
		TalosNav.heal_title(self)   # (the switcher made before it was a title-sized button with icons)
	if _built and not has_meta("layout_0209"):
		_heal_layout()   # (a Morpheas made before the 2026-12-09 layout - one with unsaved work LiveLink didn't rebuild)
	if _built and get_node_or_null("LocalView") == null:
		local_view()   # (the local view and its toolbar toggle: made if missing)
	if _built and str(get_meta("layout_bar", "")) != load(BAR).VERSION:
		load(BAR).apply(self)   # (one bar - a Morpheas laid out by older code: its code and debugger panels, Modifiers, gone)
	if _built and get_node_or_null("TopToolbarLink") == null:
		_link()
	if _built and panels:
		var tt := find_child("ToolsToggle", true, false) as Button
		if tt == null:   # (made if missing - a Morpheas made before it: first among the viewport's tools)
			var pt := find_child("PreviewTools", true, false)
			if pt:
				tt = _tools_toggle()
				pt.add_child(tt)
				pt.move_child(tt, 0)
		if tt and tt.button_pressed != panels.is_shown("tools"):
			tt.set_pressed_no_signal(panels.is_shown("tools"))   # (its key or a divider dragged shut it: the button follows)
	if _index_task >= 0 and WorkerThreadPool.is_task_completed(_index_task):
		WorkerThreadPool.wait_for_task_completion(_index_task)
		_index_task = -1
		code.index_ready()
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_finish_build(_out)
	if _want and _task < 0 and Time.get_ticks_msec() >= _due and not adapter.is_empty():
		_start_build(bool(_pending_jump.get("trace", false)))
	_poll_debug()
	_load_bar()
	if parts == null and model and model.ed and _built:
		_make_parts()   # (hot reloaded over a Morpheas made before parts)
	if parts:
		parts.poll()
	if curves == null and parts:
		curves = MorpheasCurves.new()   # (hot reloaded over a Morpheas made before the shape curves)
		curves.setup(self)
	if curves:
		curves.poll()
	_props_context()
	mats.poll()
	model.poll()
	if recipe:
		recipe.poll(delta)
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
		if steps_panel and steps_panel.is_visible_in_tree():
			steps_panel.refresh()   # (its guides, its marks: twice a second while it's shown)


## The viewport's loading bar (lower left - the user, 2026-12-11: "a progress bar in the lower left corner of the viewport
## when you load an asset"): while an asset builds on a worker (a moving bar - how long a generator takes isn't known),
## then while its pieces come into the scene one a frame (done / all). A child of the view (made if missing: live reload).
const HOLD_MS := 0   # the loading bar kept this long when done (the user, 2026-12-15: "fade out immediately")
const FADE_MS := 2000.0   # then faded out over this ("in a 2 second duration")


func _load_bar() -> void:
	if view == null or not is_instance_valid(view):
		return
	var box: Control = view.get_node_or_null("LoadBar")
	if box and not box.has_meta("v5"):   # (a bar made by older code - not the menu's look: made again)
		box.free()
		box = null
	var q: int = view._queue.size()
	var building := _task >= 0 or (_want and not adapter.is_empty())
	var now := Time.get_ticks_msec()
	if box and (building or q > 0) and not box.visible:
		box.set_meta("t0", now)
		box.set_meta("total", 0)
	if not building and q == 0:
		if box and box.visible:
			if int(box.get_meta("hide_at", 0)) == 0:
				box.set_meta("hide_at", now + HOLD_MS)   # (done: its report shown as it fades - at once, over 2 s since 2026-12-15)
				var secs := (now - int(box.get_meta("t0", now))) / 1000.0
				(box.get_node("Inner/Col/Row/Text") as Label).text = "%s loaded in %.1f s" % [_bar_name(), secs]
				if _out.get("plock") is Mutex:
					box.set_meta("log", (_out.get("log", []) as Array).duplicate())
				var fin: Array = []
				var told := 0.0
				for e: Array in (box.get_meta("log", []) as Array):
					told += float(e[1])
					fin.append(_step_line(e))
				if secs * 1000.0 - told >= 300.0:   # (the main thread's own work - the scene's objects made, the pieces placed)
					fin.append(_step_line(["Putting it in the scene", secs * 1000.0 - told]))
				_bar_lines(box, fin)
				if model and model.ed and model.ed.has_method("show_stats"):
					model.ed.show_stats()   # (the view's counts: the scene's objects as they are now in, 2026-12-12)
				var bar0: ProgressBar = box.get_node("Inner/Col/Row/Bar")
				bar0.indeterminate = false
				bar0.max_value = 1.0
				bar0.value = 1.0
			else:
				var k := clampf(float(now - int(box.get_meta("hide_at", 0))) / FADE_MS, 0.0, 1.0)
				box.modulate.a = 1.0 - k
				if k >= 1.0:
					box.visible = false
					box.modulate.a = 1.0
					box.set_meta("hide_at", 0)
		return
	if box == null:
		box = _make_load_bar()
		view.add_child(box)
		box.set_meta("t0", now)
	box.set_meta("hide_at", 0)
	box.modulate.a = 1.0
	var bar: ProgressBar = box.get_node("Inner/Col/Row/Bar")
	var lab: Label = box.get_node("Inner/Col/Row/Text")
	var text := "Waiting to build"
	var frac := -1.0
	var stage_s := 0.0
	var log: Array = []
	if _out.get("plock") is Mutex:   # (the build's steps - its worker's log, the main thread's own steps added to it)
		var lk0: Mutex = _out["plock"]
		lk0.lock()
		log = (_out.get("log", []) as Array).duplicate()
		lk0.unlock()
		box.set_meta("log", log)
	if _task >= 0 and _out.get("plock") is Mutex:
		var lk: Mutex = _out["plock"]
		lk.lock()
		text = str(_out.get("stage", "")) if str(_out.get("stage", "")) != "" else "Starting"
		frac = float(_out.get("frac", -1.0))
		stage_s = (Time.get_ticks_usec() - int(_out.get("stage_t", Time.get_ticks_usec()))) / 1000000.0
		log = (_out.get("log", []) as Array).duplicate()
		lk.unlock()
		box.set_meta("log", log)
	elif q > 0:
		var total: int = maxi(int(box.get_meta("total", 0)), q)
		box.set_meta("total", total)
		text = "Placing pieces: %d / %d" % [total - q, total]
		frac = float(total - q) / maxf(total, 1)
	bar.indeterminate = frac < 0.0
	if frac >= 0.0:
		bar.max_value = 1.0
		bar.value = frac
	lab.text = "%s - %s%s" % [_bar_name(), text, "  %.1f s" % stage_s if stage_s >= 0.5 else ""]
	var lines: Array = []
	for e: Array in log:
		lines.append(_step_line(e))
	_bar_lines(box, lines)
	box.visible = true


## The asset as the bar names it: the scene's title (e.g. "Minoan towns - Village"), else its generator's label.
func _bar_name() -> String:
	var t: String = str(model.current_name()) if model else ""
	return t if t != "" else str(adapter.get("label", "asset"))


## A finished step as an info line: its name, its time.
static func _step_line(e: Array) -> String:
	var ms := float(e[1])
	return "%s   %s" % [str(e[0]), ("%.1f s" % (ms / 1000.0)) if ms >= 1000.0 else "%d ms" % int(ms)]


## The info panel's lines, one under another (labels made / dropped to match); the panel hidden while there are none.
func _bar_lines(box: Control, lines: Array) -> void:
	var holder: Control = box.get_node("Inner/Info/Lines")
	while holder.get_child_count() < lines.size():
		var pan := _menu_panel(load("res://scripts/editor/mesh/ec_menu.gd"), "Step%d" % holder.get_child_count())
		var l := UI.label("", 14, UI.TEXT_DIM)
		l.name = "Text"
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pan.add_child(l)
		holder.add_child(pan)
	while holder.get_child_count() > lines.size():
		var c := holder.get_child(holder.get_child_count() - 1)
		holder.remove_child(c)
		c.queue_free()
	for i in lines.size():
		(holder.get_child(i).get_node("Text") as Label).text = str(lines[i])
	(box.get_node("Inner/Info") as Control).visible = not lines.is_empty()


## The loading bar in the right-click menu's design (scripts/editor/mesh/ec_menu.gd - the user, 2026-12-11: "use the right
## click menu design, put the progress bar in the bottom"): the menu's darkened panel and its frame drawn round the content,
## inside it panels like the menu's categories (the orange-to-blue fill, lit corners) - the steps done, a line each, and at
## the bottom the asset, its step and the bar. Node paths: Inner/Info/Lines, Inner/Col/Row/Text, Inner/Col/Row/Bar.
func _make_load_bar() -> Control:
	var M: GDScript = load("res://scripts/editor/mesh/ec_menu.gd")
	var box := PanelContainer.new()
	box.name = "LoadBar"
	box.set_meta("v5", true)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.anchor_left = 0.0
	box.anchor_right = 0.0
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_left = 16.0
	box.offset_bottom = -16.0
	var dark: StyleBox = NeonTheme.box(Color(NeonTheme.CYAN, 0.7), Color(NeonTheme.BG, 0.97), 1, 6, 6)   # (the menu's own: PopupPanel's)
	if "bg_color" in dark:
		var bc: Color = dark.get("bg_color")
		dark.set("bg_color", Color(bc.darkened(0.6), maxf(bc.a, 0.97)))
	for k in ["light"]:
		if k in dark:
			dark.set(k, 0.0)
	for k in ["border_color", "accent"]:
		if k in dark:
			dark.set(k, Color(0, 0, 0, 0))
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		dark.set_content_margin(side, 14.0)
	box.add_theme_stylebox_override("panel", dark)
	var inner := VBoxContainer.new()
	inner.name = "Inner"
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_theme_constant_override("separation", 6)
	inner.draw.connect(func(): M.call("_frame", inner, Rect2(Vector2(-14, -14), inner.size + Vector2(28, 28)), false))
	box.add_child(inner)
	var info := VBoxContainer.new()   # (every step its own panel - the user, 2026-12-11: "put every line of info in its own panel")
	info.name = "Info"
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.visible = false
	inner.add_child(info)
	var lines := VBoxContainer.new()
	lines.name = "Lines"
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override("separation", 6)
	info.add_child(lines)
	var top := _menu_panel(M, "Col")
	inner.add_child(top)
	var row := HBoxContainer.new()
	row.name = "Row"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	top.add_child(row)
	var lab := UI.label("", 14, NeonTheme.TEXT)
	lab.name = "Text"
	lab.custom_minimum_size = Vector2(380, 0)
	row.add_child(lab)
	var bar := ProgressBar.new()
	bar.name = "Bar"
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size = Vector2(240, 10)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	return box


## A panel like the right-click menu's categories (ec_menu.gd _panel_frame: its fill and frame drawn).
static func _menu_panel(M: GDScript, name: String) -> PanelContainer:
	var pan := PanelContainer.new()
	pan.name = name
	pan.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	pan.add_theme_stylebox_override("panel", sb)
	pan.draw.connect(Callable(M, "_panel_frame").bind(pan))
	return pan


func _start_build(trace := false) -> void:
	_want = false
	_fresh_adapters()
	var path := str(adapter["source"])
	var src := build_src(path)
	var dpath := dbg_path()
	var pre: Array = recipe.pre_job(dpath if debug_on or _start_mode != MorpheasDebug.RUN or _start_line > 0 else "") if view.placed() else []
	var step_debug := pre.any(func(j): return bool(j["debug"]))
	var debug := (debug_on or trace or _start_mode != MorpheasDebug.RUN or _start_line > 0) and (dpath == path or trace) and not step_debug
	if step_debug:   # (the debugger on a step before your layer: it's instrumented, the generator runs plain)
		MorpheasDebug.begin(code.text_of(dpath).count("\n") + 1, false)
		MorpheasDebug.mode = _start_mode
		MorpheasDebug.step_depth = 0
		MorpheasDebug.to_line = _start_line
	if debug:
		MorpheasDebug.begin(src.count("\n") + 1, trace)
		MorpheasDebug.mode = _start_mode
		MorpheasDebug.step_depth = 0
		MorpheasDebug.to_line = _start_line
	_start_mode = MorpheasDebug.RUN
	_start_line = -1
	MorpheasCompile.current_path = dpath if step_debug else path
	recipe.guides_now = recipe.guides()
	var ctx := {"seed": seed, "emp": emp, "params": params.duplicate(true), "anim": view.anim.ctx_for(str(adapter["id"])), "guides": recipe.guides_now, "pre": pre}
	var build: Callable = adapter["build"]
	var out := {"src": src, "path": path, "trace": trace, "debug": debug or step_debug, "adapter": str(adapter["id"]), "t0": Time.get_ticks_usec(),
		"guides_all": int(recipe._guides_sig()[1]),
		"plock": Mutex.new(), "stage": "", "stage_t": Time.get_ticks_usec(), "frac": -1.0, "log": []}   # (the loading bar's channel: MorpheasBuild.stage)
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
	if _want and build_src(path) != str(out["src"]):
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
	if c.get("script") is Script:   # (the asset's properties as its code has them now: the Properties tab)
		prop_script = c["script"]
		prop_schema = AssetProps.of(c["script"])
		_props_ctx = "?"   # (shown again: the asset's, or the selected part's)
	var r: Dictionary = out.get("result", {})
	recipe.base_asked = out.get("asked", [])
	if out.has("guides_all"):
		var gs: Array = recipe._guides_sig()
		if int(gs[1]) == int(out["guides_all"]):
			recipe._gsig = gs   # (the guides this build followed, by what it asked for: a change from here rebuilds)
	recipe._scripts.merge(out.get("step_scripts", {}), true)
	for k in recipe.errors.keys():
		if int(k) in recipe.pre_steps():
			recipe.errors.erase(k)
	for e in out.get("step_errors", []):
		recipe.errors[int(e[0])] = str(e[1])
		dbg.say("step %d: %s" % [int(e[0]) + 1, str(e[1])], "error")
	if steps_panel:
		steps_panel.refresh()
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
		if view.placed():
			model.before_rebuild()
			view.show_result(r, _frame_next)   # (the scene's base replaced: your layer kept)
			_frame_next = false
		else:
			_held = [r, _frame_next]   # (the scene isn't the generator's yet - a question about the open model first)
	if not _pending_jump.is_empty() and bool(_pending_jump.get("trace", false)):
		var pj := _pending_jump
		_pending_jump = {}
		_resolve_jump.call_deferred(pj)


## A build held back (the scene wasn't the generator's yet) shown, now that it is.
func show_held() -> void:
	if _held.is_empty() or not view.placed():
		return
	var h := _held
	_held = []
	model.before_rebuild()
	view.show_result(h[0], bool(h[1]))
	_frame_next = false


var _held: Array = []


## (ECurves' view, before ECurves) A joint of the generator's skeleton picked or dragged: taken.
func viewport_input(e: InputEvent) -> bool:
	if curves and curves.view_input(e):   # (a part's shape curves open: their points first)
		return true
	return view != null and view.view_input(e)


## (ECurves, about to change a generated part - edit mode) Nothing is copied any more (2026-12-10): an object of a
## ported look is the scene's own ECurve object, edited where it is (its change a recipe override); a reference object
## (a look not ported yet - meta ec_reference) isn't edited at all. The part itself.
func base_to_layer(p: MeshInstance3D) -> MeshInstance3D:
	return p


## (ECurves' view, after its click selected) The generator's part and triangle under it: the inspector's.
func viewport_clicked(at: Vector2, ctrl: bool) -> void:
	if view:
		view.clicked(at, ctrl)


func _on_shown(ms: float) -> void:
	model.after_rebuild()
	recipe.request_after(0.0)   # (the steps after your layer: on the new build)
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


## The Code pane (Proteas's IDE embedded, beside the viewport): shown or hidden (made the first time; kept after, so its
## index task is never torn down mid-run). It opens the asset's source and follows the asset; saving there rebuilds the asset.
func toggle_code_pane(on = null) -> Control:
	var btn := find_child("CodeButton", true, false) as Button
	var pane := find_child("CodePane", true, false) as Control
	if on == null:
		on = pane == null or not pane.visible
	if btn and btn.button_pressed != on:
		btn.set_pressed_no_signal(on)
	if not on:
		if pane:
			pane.visible = false
		return pane
	if pane == null:
		pane = load("res://scripts/editor/proteas_editor.gd").new()
		pane.name = "CodePane"
		pane.set_meta("embedded", true)
		pane.size_flags_horizontal = SIZE_EXPAND_FILL
		pane.size_flags_vertical = SIZE_EXPAND_FILL
		pane.size_flags_stretch_ratio = 0.9
		pane.custom_minimum_size.x = 380
		var host := find_child("CodeSplit", true, false)
		host.add_child(pane)
		pane.code.saved.connect(_code_pane_saved)
	pane.visible = true
	load("res://scripts/editor/morpheas/morpheas_code_sync.gd").of(self)   # (the selection's code selected in the pane)
	_code_pane_follow()
	return pane


## What was edited here (the asset's file, by the inspector's rewrites) is written first: the pane reads the file.
func _code_pane_follow() -> void:
	var pane := find_child("CodePane", true, false)
	if pane == null or not pane.visible:
		return
	var src := str(adapter.get("source", ""))
	if src == "" or not FileAccess.file_exists(src):
		return
	if code.is_dirty(src) and EditTarget.writable():
		code.save(src)
	pane.open_file(src)


## The pane saved a file: this copy of it reads the disk, and the asset builds again (as after an edit here).
func _code_pane_saved(path: String) -> void:
	code.text_of(path)
	mats.saved(path)
	_on_edited(path)


func _on_edited(path: String) -> void:
	_say("")
	mats.edited(path)
	var si := recipe.step_of(path) if recipe else -1
	if si >= 0:   # (a modifier of the recipe edited: the steps from it on run again)
		if MorpheasDebug.is_stopped():
			MorpheasDebug.cancel_build()
		if si in recipe.pre_steps():
			request_build(DEBOUNCE)
		else:
			recipe.request_after(DEBOUNCE)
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
		_say("can't save here (an exported game)")
		return false
	var ok := code.save()
	if not ok:
		_say("couldn't save")
	if model.ed != null and model.ed.dirty and model.stage != "model":
		model.ed.save()   # (your ECurve objects beside the build too - its own Save: the model and its recipe; a new one asks where)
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
	var pane := find_child("CodePane", true, false)
	if pane != null and bool(pane.get("dirty")):
		pane.guard(func(): guard(next))   # (the Code pane's unsaved edits first: Proteas's own question)
		return
	var then := func():
		if model.ed != null and model.ed.dirty:
			var was: String = model.stage
			focus("model")
			model.ed.guard(next, func(): focus(was))   # (ECurves' own question: save, discard, stay - Stay: back as it was)
		else:
			next.call()
	if code == null or not code.any_dirty():
		then.call()
		return
	UI.unsaved(self, "Morpheas", save_all, discard, then)


func _say(msg: String) -> void:
	if _note == null or model.stage == "model":
		return   # (modelling: the note is ECurves')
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


## The file the debugger is on: the recipe's modifier it was last set on (breakpoints there, or its step
## picked), else the generator's source.
func dbg_path() -> String:
	if _dbg_path != "" and recipe != null and recipe.has_script(_dbg_path):
		return _dbg_path
	return str(adapter.get("source", ""))


func _on_breakpoints(path: String) -> void:
	if not _debug_follows(path):
		return
	var lines := code.breakpoints_of(path)
	if not lines.is_empty() and not debug_on:
		debug_on = true
		_debug_btn.set_pressed_no_signal(true)
		_rerun_debugged()


## The debugger on file `path` (shown, or its breakpoints changed) when it's the generator's source or one
## of the recipe's modifiers: its breakpoints the debugger's. False: another file.
func _debug_follows(path: String) -> bool:
	if path != str(adapter.get("source", "")) and not (recipe != null and recipe.has_script(path)):
		return false
	if path != dbg_path():
		_dbg_path = path if path != str(adapter.get("source", "")) else ""
		MorpheasDebug.clear_breakpoints()
	var lines := code.breakpoints_of(path)
	for l in MorpheasDebug.breakpoints.keys():
		if not int(l) in lines:
			MorpheasDebug.set_breakpoint(int(l), false)
	for l in lines:
		if not MorpheasDebug.breakpoints.has(l):
			MorpheasDebug.set_breakpoint(l, true)
	dbg.show_breakpoints(MorpheasDebug.breakpoints)
	return true


## The build that runs the debugged file again: the generator's (and the steps before your layer), or the
## steps after your layer.
func _rerun_debugged() -> void:
	var si := recipe.step_of(dbg_path()) if recipe else -1
	if si >= 0 and not si in recipe.pre_steps():
		recipe.request_after(0.0)
	else:
		request_build(0.0)


func debug_continue() -> void:
	if MorpheasDebug.is_stopped():
		MorpheasDebug.resume(MorpheasDebug.RUN)
		return
	if not debug_on:
		debug_on = true
		_debug_btn.set_pressed_no_signal(true)
	_rerun_debugged()


func debug_step(how: int) -> void:
	if MorpheasDebug.is_stopped():
		MorpheasDebug.resume(how)
		return
	debug_on = true
	_debug_btn.set_pressed_no_signal(true)
	_start_mode = MorpheasDebug.STEP_INTO   # (not running: a build that stops at its first line)
	_rerun_debugged()


func debug_to_cursor() -> void:
	var c := code.edit()
	if c == null or code.current != dbg_path():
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
		code.set_executing(dbg_path(), int(at.get("line", 0)))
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
	if prop_group != "" and prop_script and AssetProps.values_of(AssetProps.full(prop_script), {}).has(k):
		if not shared_props.has(prop_group):
			shared_props[prop_group] = {}
		shared_props[prop_group][k] = v   # (the assets sharing these properties: the same value there)
	_fill_params()
	_props_ctx = "?"   # (its value and default button as they are now)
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


# --- Keys, Talos -------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or has_meta("talos_parked") or has_meta("talos_off"):
		return
	var k := event as InputEventKey
	if k == null or not k.pressed:
		return
	var f := get_viewport().gui_get_focus_owner()
	if k.echo:
		return
	if Keybinds.pressed(k, "ec_edit_mode") and not (f is LineEdit or f is TextEdit) and model.ed:
		# (Tab: Object / Edit mode - before the GUI takes it to move the focus)
		get_viewport().set_input_as_handled()
		model.ed.curve_tools.toggle_edit_mode()   # (a generated asset's part: its shape curves - part_edit_mode)
		return
	# (the keys: Keybinds' actions - Settings > Controls)
	var act := Callable()
	var modelling := model.stage == "model"
	var typing := f is LineEdit or f is TextEdit
	if Keybinds.pressed(k, "morpheas_code"):
		get_viewport().set_input_as_handled()
		toggle_code_pane()
		return
	var pn := find_child("CodePane", true, false)
	if pn != null and f != null and pn.is_ancestor_of(f):
		return   # (the pane's own keys: Proteas's)
	if Keybinds.pressed(k, "talos_save"):
		act = save if not modelling else Callable()   # (modelling: ECurves' Save, its own key)
	elif Keybinds.pressed(k, "talos_new"):
		act = new_asset_dialog if not modelling else Callable()
	elif Keybinds.pressed(k, "morpheas_assets") and not (model.ed and model.ed.mode == "edit" and Keybinds.pressed(k, "ec_bevel")):
		act = toggle_assets   # (in a mesh's Edit mode - a model of yours or an object beside a generator's build - the
		                      # same key's Fillet, when they share one: Ctrl+B)
	elif Keybinds.pressed(k, "morpheas_local") and not typing:
		act = func(): local_view().toggle()   # (Numpad /: local <-> global view)
	elif Keybinds.pressed(k, "debug_stop"):
		act = debug_stop
	elif Keybinds.pressed(k, "debug_continue"):
		act = debug_continue
	elif Keybinds.pressed(k, "debug_pause"):
		act = debug_pause
	elif Keybinds.pressed(k, "debug_to_cursor"):
		act = debug_to_cursor
	elif Keybinds.pressed(k, "debug_step_over"):
		act = func(): debug_step(MorpheasDebug.STEP_OVER)
	elif Keybinds.pressed(k, "debug_step_out"):
		act = func(): debug_step(MorpheasDebug.STEP_OUT)
	elif Keybinds.pressed(k, "debug_step_into"):
		act = func(): debug_step(MorpheasDebug.STEP_INTO)
	elif Keybinds.pressed(k, "debug_breakpoint") and f is CodeEdit:
		act = func():
			var c := f as CodeEdit
			c.set_line_as_breakpoint(c.get_caret_line(), not c.is_line_breakpointed(c.get_caret_line()))
	elif Keybinds.pressed(k, "help"):
		act = func(): EditorDocs.open(self, docs_section())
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
	var back := Keybinds.pressed(k, "talos_back")
	if not model.scene_is_gen() and not back:
		return   # (a model of yours: the keys are ECurves')
	# (what ECurves' view left: its own keys - G, R, S, W... - come first)
	if Keybinds.pressed(k, "morpheas_bones"):
		var bn := find_child("Bones", true, false) as Button
		if bn:
			bn.button_pressed = not bn.button_pressed
	elif Keybinds.pressed(k, "morpheas_play"):
		if not view.anim.has_motion():
			return
		view.anim.toggle()
	elif back:
		if not embedded:
			get_viewport().set_input_as_handled()
			TalosNav.go(get_tree(), "menu", guard)
			return
	else:
		return
	get_viewport().set_input_as_handled()


func talos_shown() -> void:
	if model.ed != null:
		model.ed._start_scan()
		model.set_stage(model.stage)   # (Talos turned the tools back on: only what's shown draws)
	_say("")


## The Mod Editor switched mods: your assets are the new target's (and your models).
func target_changed() -> void:
	reload_adapters()
	if model.ed != null:
		model.ed._start_scan()
	_say("")


# --- Modelling: ECurves, a part of Morpheas ---------------------------------------------------

## The viewport on "code" (the generator's build) or "model" (the ECurve object, ECurves' tools).
func focus(which: String) -> void:
	model.set_stage(which)


## Model `res_path` opened for modelling (the Mod Editor, F6 with a model).
func open_model(res_path: String) -> void:
	model.open_model(res_path)


## The documentation's section for what's shown.
func docs_section() -> String:
	return "mesh" if model.stage == "model" else DOCS


## The top bar's Tools toggle ("ToolsToggle"): the Tools panel (ECurves' tools, the inspector, layers, properties) shown or
## hidden - the viewport takes its room.
func _tools_toggle() -> Button:
	var b := _toggle("ToolsToggle", "Tools", "m_pane_tools", Keybinds.ref("ec_right_panel"), "Shows or hides the Tools panel (the modelling tools, Layers, Properties, the inspector):
hidden, the viewport takes its room.", true, func(on): panels.open("tools", on))
	return b


## ECurves' panel keys (Ctrl+[ / Ctrl+] / Ctrl+M) on Morpheas's panels: the assets, the tools, the viewport.
func ecurves_panel(kind: String, on: bool) -> void:
	match kind:
		"left":
			pass   # (no Assets panel since 2026-12-09: the asset browser - Ctrl+B, the toolbar's first button)
		"right":
			panels.set_hidden("tools", not on)
			var tt := find_child("ToolsToggle", true, false) as Button
			if tt:
				tt.set_pressed_no_signal(panels.is_shown("tools"))
		"max":
			if on:
				panels.maximize("preview")
			else:
				panels.restore("preview")


## ECurves' browser switched between icons and details: the generators' list too.
func ecurves_list_view(v: String) -> void:
	model.list_view(v)


## (LiveLink, rebuilding Talos's tools after their code changed) What to reopen.
func live_state() -> Dictionary:
	return {"adapter": str(adapter.get("id", "")), "seed": seed, "emp": emp, "params": params, "files": code.order.duplicate(),
		"stage": model.stage, "ecurves": model.ed.live_state() if model.ed != null else {}}


func live_restore(st: Dictionary) -> void:
	for p in st.get("files", []):
		if FileAccess.file_exists(str(p)):
			code.open_file(str(p))
	seed = int(st.get("seed", seed))
	emp = str(st.get("emp", emp))
	if _seed_box:
		_seed_box.set_value_no_signal(seed)
	select(str(st.get("adapter", "")))
	params.merge(st.get("params", {}), true)
	_fill_params()
	request_build(0.0)
	if model.ed != null and not (st.get("ecurves", {}) as Dictionary).is_empty():
		model.ed.live_restore(st["ecurves"])
	if str(st.get("stage", "code")) == "model":
		focus("model")


# --- Recipes: the asset's steps (MorpheasRecipe), ECurves' hooks ------------------------------------

## Tools > Object: the objects' list (ECurves' overview - its right-click menu too) over the selection's name, place,
## turn and size (ECurves' own fields, moved in). Nothing else: the rest of ECurves' side panel stays out of sight.
func _object_tab(side: Control) -> Control:
	var sc := ScrollContainer.new()
	sc.name = "Object"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var box := VBoxContainer.new()
	box.name = "ObjectBox"
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 4)
	sc.add_child(box)
	var ov := side.find_child("Sec_OVERVIEW", true, false)
	if ov:
		ov.get_parent().remove_child(ov)
		box.add_child(ov)
	var f: Dictionary = model.ed._fields
	var head := VBoxContainer.new()
	head.name = "Transform"
	head.add_theme_constant_override("separation", 3)
	head.add_child(EditorIcons.tipped(UI.section("OBJECT"), EditorIcons.tip("Object", Keybinds.ref("ec_move") + " / " + Keybinds.ref("ec_rotate") + " / " + Keybinds.ref("ec_scale"), "The selected object's name, where it is (location), how it's turned (rotation) and its size (scale).")))
	box.add_child(head)
	var ne: Control = f.get("name")
	if ne:
		ne.get_parent().remove_child(ne)
		head.add_child(ne)
	var ps: Array = f.get("position", [])
	if not ps.is_empty():
		var grid: Control = (ps[0] as Node).get_parent()
		grid.get_parent().remove_child(grid)
		grid.name = "TransformGrid"
		head.add_child(grid)
	return sc


## Tools > Layers: the scene's layers and their ECurve objects (scripts/editor/morpheas/morpheas_layers.gd).
func _layers_tab() -> Control:
	var lt: Control = load("res://scripts/editor/morpheas/morpheas_layers.gd").new()
	lt.name = "Layers"
	lt.call("setup", self)
	return lt


## Tools > Properties' Generator section: the generator's knobs (the old Parameters popover), over the asset's properties.
func _knobs_box() -> void:
	if props_tab == null or props_tab.get_node_or_null("Box/GenKnobs") != null:
		return
	var fc := FoldableContainer.new()
	fc.name = "GenKnobs"
	fc.title = "Generator"
	fc.add_theme_font_size_override("font_size", 14)
	fc.tooltip_text = EditorIcons.tip("Generator", "", "The generator's own knobs: what it makes, its size, its kind.")
	_params_box = GridContainer.new()
	_params_box.name = "Params"
	_params_box.columns = 2
	_params_box.add_theme_constant_override("h_separation", 8)
	_params_box.add_theme_constant_override("v_separation", 4)
	fc.add_child(_params_box)
	var pbox: Node = props_tab.get_child(0)
	pbox.name = "Box"
	pbox.add_child(fc)
	pbox.move_child(fc, 1)
	_fill_params()


## Properties holds the asset's generation knobs only (the user, 2026-12-10: the display's colours and widths "should be in
## setting not in properties tool" - Settings > Editor, cage_prefs.gd): an older "Edit mode display" section taken out.
## And a rebuild of the asset (a knob changed) made as spline cages again when the scene's asset is made of them.
func _props_heal() -> void:
	var old := props_tab.find_child("ViewPrefs", true, false) if props_tab else null
	if old:
		old.get_parent().remove_child(old)
		old.queue_free()
	if model and not model.base_changed.is_connected(_cage_after_build):
		model.base_changed.connect(_cage_after_build)


## (a build's base in) The asset made of spline cages: its cages made again from the new knobs, the old parts out.
func _cage_after_build(_root: Node3D) -> void:
	if is_instance_valid(view.root) and view.root.has_meta("ec_cage_made"):
		return   # (the cages came with the build's model, made and named on its worker - MorpheasCage.prepare)
	var top := _cage_top()
	if top == null and (str(adapter.get("id", "")) != "ship" or not Engine.get_meta("morpheas_auto_cage", true)):
		return   # (Engine meta "morpheas_auto_cage" off: the generator's parts kept - the tests of the generic preview)   # (the empires' ships are made of spline cages whenever they're built - the user, 2026-12-10: "why my
		# playtest still shows the engine with the old ecurve layout?"; the other assets as their tracks come)
	var title := str((load("res://scripts/editor/morpheas/morpheas_ecm.gd") as GDScript).call("info", top).get("name", "")) if top else \
		"%s ships - %s" % [{"minoa": "Minoan", "athens": "Athenian", "sparta": "Spartan", "mycenae": "Mycenaean", "ionia": "Ionian",
			"cyclades": "Cycladic", "pirates": "Pirate"}.get(emp, str(emp).capitalize()), str(params.get("size", "small")).capitalize()]
	var ed: Node = model.ed
	var MC: GDScript = load("res://scripts/editor/morpheas/morpheas_cage.gd")
	var ct: Variant = ed.get("curve_tools")
	if ct != null and ct.get("ec_edit"):
		ct.set_edit_mode(false)
	# (the build's own collection may carry an ECM root's mark (after_rebuild built the look's model into it): the cages
	# must go into a root of their own - else they're made into the collection drop_old_parts takes out next, and the
	# scene is left empty. 2026-12-11)
	if is_instance_valid(view.root) and view.root.has_meta("ec_model"):
		view.root.remove_meta("ec_model")
	var er: Node3D = (load("res://scripts/editor/morpheas/morpheas_ecm.gd") as GDScript).call("ensure_root", ed)
	if er:
		er.set_meta("ec_palette", emp if str(emp) != "" else "minoa")   # (the empire's paint - a fresh root had none: Minoan)
	var t_cage := Time.get_ticks_usec()
	MC.replace(ed, MC.design({"emp": emp, "params": params})["ecm"], title)
	drop_old_parts()
	ed._fill_parts()
	ed.view.request()
	_props_ctx = "?"
	if _out.get("plock") is Mutex:   # (the loading bar's list: this step runs on the main thread - the bar can't move meanwhile)
		var lkc: Mutex = _out["plock"]
		lkc.lock()
		(_out["log"] as Array).append(["Making the spline cages", (Time.get_ticks_usec() - t_cage) / 1000.0])
		lkc.unlock()


## The scene's top layer of an asset made of spline cages (MorpheasCage: id "asset"), or null.
func _cage_top() -> Node:
	const MECM := preload("res://scripts/editor/morpheas/morpheas_ecm.gd")
	if str(adapter.get("id", "")) != "ship":
		return null   # (only the ships are made of spline cages in Morpheas yet - every ported look's top layer is "asset" too)
	var r: Node3D = MECM.ensure_root(model.ed) if model and model.ed else null
	if r == null:
		return null
	for ln in MECM.tree_layers(r):
		if str(MECM.info(ln).get("id", "")) == "asset" and MECM.parent_layer(ln) == null:
			return ln
	return null


## ECurve object `q`'s generated part when it belongs to an asset made of spline cages: its layer's part (the nearest
## layer naming one; the body - "hull"), else "".
func _cage_part(q: Node) -> String:
	const MECM := preload("res://scripts/editor/morpheas/morpheas_ecm.gd")
	var top := _cage_top()
	if top == null or not top.is_ancestor_of(q):
		return ""
	var ln: Node = MECM.layer_of(q)
	while ln != null and ln != top:
		var part := str(MECM.info(ln).get("part", ""))
		if part != "":
			return part
		ln = MECM.parent_layer(ln)
	return "hull"


## The tool tabs as icons (each one's name and what it is in its tooltip).
func _dress_tabs(tabs: TabContainer) -> void:
	var info := {
		"Object": ["m_object", "Object", "{key:ec_right_panel}", "The objects (every one, in its collections) and the selected one's name, location, rotation and scale."],
		"Layers": ["m_layers", "Layers", "", "The scene's layers and the ECurve objects in each: eyes, locks, states, levels, weights.\nRight-click a layer or an object for its menu; drag objects between layers."],
		"Materials": ["m_materials", "Materials", "", "The picked ECurve object's materials: its own (colour, metal, roughness, glow, textures - saved with\nthe model) or the game's shader for it (its parameters, live)."],
		"Properties": ["knobs", "Properties", "", "What's about the selection: the asset's knobs and properties, or the selected part's - nothing for\nan object of your own."],
		"References": ["m_ref_image", "References", "", "The pictures this asset was designed from."],
	}
	for ti in tabs.get_tab_count():
		var n := str(tabs.get_tab_control(ti).name)
		var e: Array = info.get(n, ["m_object", n, "", ""])
		var ic: Texture2D = EditorIcons.get_icon(str(e[0]))
		tabs.set_tab_icon(ti, ic if ic else EditorIcons.get_icon("m_object"))
		tabs.set_tab_title(ti, "")
		tabs.set_tab_tooltip(ti, EditorIcons.tip(str(e[1]), str(e[2]), str(e[3])))


## The recipe's steps (MorpheasSteps): no UI since 2026-12-09 - the Layers tool replaces them; kept out of sight, the
## recipe runs on underneath.
func _steps_panel() -> Control:
	steps_panel = MorpheasSteps.new()
	steps_panel.name = "Steps"
	steps_panel.m = self
	steps_panel.visible = false
	return steps_panel


## What a Morpheas made by older code lacks (hot reload): its recipe, the recipe's steps panel (out of sight).
func _heal() -> void:
	if recipe == null:
		recipe = MorpheasRecipe.new(self)
	var kept := get_node_or_null("KeptOutOfSight")
	if steps_panel == null and kept and model and model.ed:
		if model.ed.get("mods") == null:
			var mm := MeshMods.new()   # (a model's saved modifiers still worked out: it shows as saved)
			mm.name = "MeshMods"
			model.ed.add_child(mm)
			mm.setup(model.ed)
			model.ed.mods = mm
		kept.add_child(_steps_panel())


## (The header's Undo / Redo - TalosNav) The open scene's history - ECurves' (Edit mode's own steps while editing).
func undo_steps() -> Array:
	return model.ed.undo_steps() if model and model.ed and model.ed.has_method("undo_steps") else [null, null]


func undo() -> void:
	if model and model.ed:
		model.ed.undo()


func redo() -> void:
	if model and model.ed:
		model.ed.redo()


## The viewport's local view (the toolbar's Local / Global toggle, Numpad /) - scripts/editor/morpheas/morpheas_local.gd.
func local_view() -> Node:
	return load("res://scripts/editor/morpheas/morpheas_local.gd").of(self)


## A Morpheas made before the 2026-12-09 layout, healed in place (once): the rail gone - the header's X and tools'
## drop-down in - and the Layers tab and the Properties' Generator section added. (The rest - the toolbar, the Object
## tab - comes with the next rebuild: LiveLink rebuilds Morpheas once its work is saved.)
func _heal_layout() -> void:
	set_meta("layout_0209", true)
	TalosNav.heal(self)
	var tabs := find_child("ToolTabs", true, false) as TabContainer
	if tabs == null:
		return
	if tabs.get_node_or_null("Layers") == null:
		var lt := _layers_tab()
		tabs.add_child(lt)
		tabs.move_child(lt, mini(2, tabs.get_tab_count() - 1))
		var ti := lt.get_index()
		tabs.set_tab_icon(ti, EditorIcons.get_icon("m_layers"))
		tabs.set_tab_title(ti, "")
		tabs.set_tab_tooltip(ti, EditorIcons.tip("Layers", "", "The scene's layers and the ECurve objects in each: eyes, locks, states, levels, weights.\nRight-click a layer or an object for its menu; drag objects between layers."))
	_knobs_box()
	_props_heal()


## (ECurves opened a model - "" a new one) Its recipe read: a generator's rebuilt into it, the steps run.
## ECurves' open model's root (the inspector lists its solids).
func _ed_model() -> Node:
	return model.ed.model if model and model.ed else null


func model_opened(res_path: String) -> void:
	if recipe:
		recipe.opened(res_path)
	if steps_panel:
		steps_panel.refresh()
	if inspect:
		inspect.target = null
		inspect.refresh(params, adapter.get("params", []), _consts)   # (the inspector on the new model)
	if model:
		model.shown_tools.call_deferred()   # (the seed, Reroll, Parameters: only while a generator's build is the scene)


## (ECurves saved the model `res_path` to `file`) The recipe written beside it.
func model_saved(res_path: String, file: String) -> void:
	if recipe:
		recipe.saved(res_path, file)


## A saved recipe's base: its generator picked again - seed, empire, knobs as saved - and built into the
## scene that was opened (its base collection taken over: the parts replaced, your layer kept).
func open_recipe(b: Dictionary) -> void:
	var id := str(b.get("adapter", ""))
	if MorpheasAdapters.find(adapters, id).is_empty():
		_say("this model's recipe names a generator that isn't here: %s" % id)
		return
	if str(adapter.get("id", "")) != id:
		select(id)
	params = MorpheasAdapters.defaults(adapter)
	params.merge(b.get("params", {}), true)
	seed = int(b.get("seed", seed))
	emp = str(b.get("emp", emp))
	if _seed_box:
		_seed_box.set_value_no_signal(seed)
	_fill_empires()
	_fill_params()
	model.open_generator()
	_frame_next = false
	request_build(0.0)
	model.set_stage("code")


## The steps changed (the Steps panel, a test): its list again.
func steps_changed() -> void:
	if steps_panel:
		steps_panel.refresh()


## The steps after your layer ran: the Steps panel's marks (errors).
func steps_ran(_out: Dictionary) -> void:
	if steps_panel:
		steps_panel.refresh()


## A step picked in the Steps panel: a code step's file opened (the debugger on it); your layer or the base -
## the scene as it is under the steps after your layer, to model.
func pick_step(i: int) -> void:
	var st: Array = recipe.steps()
	if i < 0:   # (the base)
		recipe.show_at_layer(true)
		_dbg_path = ""
		if recipe.is_code_base() and not adapter.is_empty():
			code.open_file(str(adapter["source"]))
			model.set_stage("code")
		else:
			focus("model")
		return
	if i >= st.size():
		return
	match str(st[i].get("kind", "")):
		"layer":
			recipe.show_at_layer(true)
			focus("model")
		"code":
			recipe.show_at_layer(false)
			var path := str(st[i].get("script", ""))
			if path != "":
				code.open_file(path)
				_dbg_path = path
				_on_breakpoints(path)


## The name of what the viewport shows (ECurves' statistics, top left): the asset as the Generated tab names
## it - its empire, what it is, its type or size - while the scene is the generator's; "" else (a model: its file).
func view_name() -> String:
	return model.current_name() if model and model.scene_is_gen() else ""


## The source a build of `path` compiles: Morpheas's copy of the file (its own edits in it).
func build_src(path: String) -> String:
	return code.text_of(path)


# --- The tutorial ------------------------------------------------------------------------------------------

## The header's tutorial button (the bar's right end): the tutorial on changing a character on or off.
func _add_tutorial_button() -> void:
	set_meta("tut_button", true)
	var header := find_child("TopToolbar", true, false) as HBoxContainer
	if header == null:
		header = find_child("Header", true, false) as HBoxContainer
	if header == null or header.find_child("TutorialButton", true, false) != null:
		return
	var b := _icon("Tutorial: change a character", "characters", "", "A guided tour, step by step: a variant of the automaton made, recoloured, a part of your own\nbound to its skeleton, saved and seen as the game draws it. Each step's control is outlined;\nit moves on when you've done it.", toggle_tutorial)
	b.name = "TutorialButton"
	header.add_child(b)


## The tutorial (morpheas_tutorial.gd, loaded by path) shown, or hidden if it's showing; made the first time.
func toggle_tutorial() -> Node:
	var t := get_node_or_null("MorpheasTutorial")
	if t == null:
		var sc := load("res://scripts/editor/morpheas/morpheas_tutorial.gd") as GDScript
		if sc == null or not sc.can_instantiate():
			_say("the tutorial's script doesn't load")
			return null
		t = sc.new()
		t.setup(self)
	else:
		t.visible = not t.visible
	return t


## Tools > References (morpheas_refs.gd, loaded by path): the open asset's reference pictures (data/asset_refs.json),
## shown over the viewport. Made once, after the panels.
func _add_refs_tab() -> void:
	set_meta("refs_tab", true)
	var tabs := find_child("ToolTabs", true, false) as TabContainer
	if tabs == null or tabs.get_node_or_null("References") != null:
		return
	var r: Control = load("res://scripts/editor/morpheas/morpheas_refs.gd").new()
	r.setup(self)
	tabs.add_child(r)
	var ti := r.get_index()
	tabs.set_tab_tooltip(ti, EditorIcons.tip("References", "", "The pictures this asset was designed from (its reference sheets): click one to see it over\nthe viewport, beside the model. Add your own - kept with the asset (data/asset_refs.json)."))
	tabs.set_tab_icon(ti, EditorIcons.get_icon("m_ref_image"))
	tabs.set_tab_title(ti, "")


## Tools > Generator (morpheas_generator.gd, loaded by path): the open asset's code with its seed, empire, knobs and
## properties as inputs, Randomize, and Generate (a new asset calling that code). Made once, after the panels.
## A Generator tab made by older code (no Store as asset): taken off, to be made again from the code as it is.
func _generator_stale() -> bool:
	var tabs := find_child("ToolTabs", true, false) as TabContainer
	var g := tabs.get_node_or_null("Generator") if tabs else null
	if g == null or g.find_child("GenStore", true, false) != null:
		return false
	var was := tabs.current_tab == g.get_index()
	tabs.remove_child(g)
	g.queue_free()
	set_meta("gen_tab_current", was)
	return true


func _add_generator_tab() -> void:
	set_meta("gen_tab", true)
	var tabs := find_child("ToolTabs", true, false) as TabContainer
	if tabs == null or tabs.get_node_or_null("Generator") != null:
		return
	var g: Control = load("res://scripts/editor/morpheas/morpheas_generator.gd").new()
	g.setup(self)
	tabs.add_child(g)
	var ti := g.get_index()
	tabs.set_tab_tooltip(ti, EditorIcons.tip("Generator", "", "The open asset's code with its inputs: the seed, the empire, every knob and property.\nChange them and the viewport shows the result; Randomize rolls them all; Generate makes the new asset\n(each Generate replaces the last until it's stored); Store as asset keeps it as an asset of its own."))
	tabs.set_tab_icon(ti, EditorIcons.get_icon("generated"))
	tabs.set_tab_title(ti, "")
	if bool(get_meta("gen_tab_current", false)):
		remove_meta("gen_tab_current")
		tabs.current_tab = ti


## The top toolbar's helper (made if missing): the tools kept in one line, the FPS counter in the bar, More's list.
func _link() -> Node:
	return load(LINK).of(self)


## Where Preview in game stands you in what's shown, if it's an interior (its build gave an "eye"): [your eyes'
## place, the way you look - both in the build's own space - the build's frame (world)]; [] not an interior.
func preview_eye() -> Array:
	if not (model and model.scene_is_gen()):
		return []
	var r: Dictionary = _out.get("result", {})
	if not r.get("eye") is Array or view == null or not is_instance_valid(view.root):
		return []
	return [r["eye"][0], r["eye"][1], view.root.global_transform]


## The generators' list made again if its code changed since (a live update: the entries it made hold the
## old code's build functions - a build after it would run the old code, as if nothing had changed).
func _fresh_adapters() -> void:
	var sig := 0
	for f in ["res://scripts/editor/morpheas/morpheas_adapters.gd", "res://scripts/editor/morpheas/morpheas_adapters_world.gd", "res://scripts/editor/morpheas/morpheas_adapters_tex.gd"]:
		var sc := load(f) as GDScript
		sig = hash([sig, sc.source_code if sc else ""])
	var was := int(get_meta("adapters_sig", 0))   # (a meta, not a member: a live update takes it without a restart)
	if sig == was:
		return
	set_meta("adapters_sig", sig)
	if was == 0:
		return   # (the list made with this code already)
	var id := str(adapter.get("id", ""))
	reload_adapters()
	var a := MorpheasAdapters.find(adapters, id)
	if not a.is_empty():
		adapter = a   # (its knobs, its empire, its seed kept)


# --- Parts (AssetParts): the Parts tab, the Properties tab's context ----------------------------------

func _make_parts() -> void:
	parts = MorpheasParts.new()
	parts.setup(self, model.ed)
	parts.build_tab()
	curves = MorpheasCurves.new()
	curves.setup(self)


## The Properties tab shows what's selected: one part (or its pieces) - that part's own properties and its shape
## and warp (a generated one: the asset's knobs; one on its own: its own, it's made again); else - the asset's
## collection, several parts, nothing - the asset's properties.
func _props_context() -> void:
	if props_tab == null or model == null or model.ed == null:
		return
	var ed: Control = model.ed
	if model.has_method("picks_pending") and model.picks_pending():
		return   # (a rebuild under way, its parts picked again when they're back: the panel stays on them - no flicker)
	var sel: Array = ed.selected_parts() if ed.has_method("selected_parts") else []
	# (an object of yours picked - an ECurve object, a mesh - not the generator's: no properties of the asset; a layer
	# made from a generated part: that part's)
	var mine: Node = null
	for i in sel.size():
		var q = sel[i]
		if is_instance_valid(q) and not MorpheasModel.is_base(q) and not (q as Node).has_meta("asset_ref"):
			if str(((q as Node).get_meta("eco", {}) as Dictionary).get("gen", "")) != "":
				continue   # (one of the look's own ECurve objects: the asset's properties)
			if _cage_part(q) != "":
				continue   # (a spline cage of the asset's: its part's properties)
			if mine == null:
				mine = q
	if mine != null:
		var mk := "mine|%d" % mine.get_instance_id()
		if mk != _props_ctx:
			_props_ctx = mk
			_props_node = null
			props_tab.show_props([], {}, "")
			_show_knobs(false)
			props_tab._head.text = "%s: an object of your own - no generated properties." % mine.name
		return
	var id := ""
	var node: Node3D = null
	for p in sel:
		var cp := _cage_part(p) if is_instance_valid(p) and not (p as Node).has_meta("asset_part") else ""
		if not is_instance_valid(p) or (not (p as Node).has_meta("asset_part") and cp == ""):
			id = ""
			break
		var pid := str((p as Node).get_meta("asset_part")) if cp == "" else cp
		var own: bool = (p as Node).has_meta("asset_ref")
		if id != "" and (pid != id or own != (node != null)):
			id = ""
			break
		id = pid
		if own:
			node = p
	var key := "%s|%s|%d" % [id, str(node.get_instance_id()) if node else "", prop_schema.size()]
	if key == _props_ctx:
		return
	_props_ctx = key
	_props_node = node
	_show_knobs(node == null and not (adapter.get("params", []) as Array).is_empty())   # (the generator's knobs: the asset's, or its part's)
	if node != null:   # (a part on its own: its asset's parts, its own values)
		var ref: Dictionary = node.get_meta("asset_ref")
		var s: Variant = load(str(ref["source"])) if ResourceLoader.exists(str(ref["source"])) else null
		var ps := AssetParts.of(s) if s is Script else []
		props_tab.show_props(AssetParts.schema_of(ps, id), ref["params"], "%s (on its own)" % AssetParts.label_of(ps, id))
	elif id != "" and prop_script:
		var ps2 := AssetParts.of(prop_script)
		props_tab.show_props(AssetParts.schema_of(ps2, id), params, AssetParts.label_of(ps2, id))
	else:
		props_tab.show_props(prop_schema, params, str(adapter.get("label", "")))


## The Properties tab's Generator section (the generator's knobs) shown or not.
func _show_knobs(on: bool) -> void:
	var g := props_tab.find_child("GenKnobs", true, false) as Control if props_tab else null
	if g:
		g.visible = on


func _on_prop_changed(k: String, v: Variant) -> void:
	if _props_node != null and is_instance_valid(_props_node):
		parts.set_prop(_props_node, k, v)
		_props_ctx = "?"
		return
	_on_param_edited(k, v)


## (ECurves: a double-click on part `p` - into its Edit mode) A generated asset's part: its shape curves opened
## (MorpheasCurves) - true; else false (ECurves' own Edit mode).
func part_edit_mode(p: Node) -> bool:
	if curves == null or not p.has_meta("asset_cage"):
		return false
	model.ed.select_part(p)
	if curves.on:
		curves.close()
	return curves.open(p)


## The generated assets' and their parts' turntables (made the first time they're wanted).
func gen_thumbs() -> MorpheasThumbs:
	if _gen_thumbs == null:
		_gen_thumbs = MorpheasThumbs.new()
		_gen_thumbs.setup(self)
	return _gen_thumbs


## The header's Revert: the code's unsaved edits dropped and the asset as its code makes it (MorpheasModel.revert_asset).
func revert_all() -> void:
	code.revert()
	if _cage_revert():
		return
	var n: int = model.revert_asset() if model else 0
	_say("reverted - %d change%s undone" % [n, "" if n == 1 else "s"] if n > 0 else "reverted - nothing on the asset to undo")


## (Revert on an asset made of spline cages - its top layer "asset", MorpheasCage) The asset's cages made again from its
## design (the new version, never the old generated meshes - the user, 2026-12-10: "make sure the revert button reverts
## back to the new one"), every old generated part dropped; one undo step. Whether it did.
func _cage_revert() -> bool:
	const MECM := preload("res://scripts/editor/morpheas/morpheas_ecm.gd")
	var ed: Node = model.ed if model else null
	var r: Node3D = MECM.ensure_root(ed) if ed else null
	if r == null:
		return false
	var top: Node = null
	for ln in MECM.tree_layers(r):
		if str(MECM.info(ln).get("id", "")) == "asset" and MECM.parent_layer(ln) == null:
			top = ln
	if top == null:
		return false
	var title := str(MECM.info(top).get("name", "Asset"))
	var before: Dictionary = MECM.to_ecm(r)
	var mecm: GDScript = MECM   # (a lambda doesn't see a function's const)
	var redo := func():
		var MC: GDScript = load("res://scripts/editor/morpheas/morpheas_cage.gd")
		var ct: Variant = ed.get("curve_tools")
		if ct != null and ct.get("ec_edit"):
			ct.set_edit_mode(false)
		ed.select_parts([])
		MC.replace(ed, MC.design({"emp": emp, "params": params})["ecm"], title)
		drop_old_parts()
		ed._fill_parts()
		ed.view.request()
	var undo := func():
		mecm.build(r, before, {}, str(r.get_meta("ec_palette", emp)))
		ed._fill_parts()
		ed.view.request()
	ed._do("Revert the asset", redo, undo)
	_say("reverted - the asset's spline cages made again")
	return true


## The generated parts' groups (the old meshes - "Empire ships (generated)") taken out of the scene once the asset is
## made of spline cages. How many went.
func drop_old_parts() -> int:
	var m: Node = model.ed.model if model and model.ed else null
	if m == null:
		return 0
	var n := 0
	for c in m.get_children():
		if c.has_meta("part_group") or c.has_meta("morpheas_base"):
			n += c.find_children("*", "MeshInstance3D", true, false).size()
			m.remove_child(c)
			c.queue_free()
	# (an empty collection put back for the next build: without one the view isn't placed, and a build coming in after -
	# the asset just picked, a knob changed - was held back for good: the scene stayed empty. 2026-12-11)
	if view and view.place_in(m) and is_instance_valid(view.root):
		view.root.set_meta(MorpheasView.BASE_META, view.base_info.duplicate(true))
		view.parts.clear()
		if not _held.is_empty():
			show_held.call_deferred()   # (one held back already: in now)
	return n


## (ECurves) A part's shape curves open: its Edit mode.
func part_editing() -> bool:
	return curves != null and curves.on


## (ECurves: back to Object mode) A part's shape curves open: closed - true; none - false.
func part_edit_close() -> bool:
	if curves == null or not curves.on:
		return false
	curves.close()
	return true


## (ECurves: parts being moved - each step) Snapped onto a socket of their kind as they go, if right up to one.
func snap_while_moving(nodes: Array) -> void:
	if parts:
		parts.snap_while_moving(nodes)


## (ECurves: parts just moved) Snapped onto a socket of their kind, if one's near.
func snap_after_move(nodes: Array) -> void:
	if parts:
		parts.snap_after_move(nodes)
