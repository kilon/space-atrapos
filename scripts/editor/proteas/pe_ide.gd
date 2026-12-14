@abstract
extends Control
## Proteas's IDE 1/2 - the screen (menus, speed buttons, the panes), files, the Project Manager, the Structure, find in
## files, the Object Inspector's event handlers. proteas_editor.gd (2/2, the class the scene uses) extends it with
## running, debugging, the frame's polling and the keys; what this file calls of it is declared @abstract at its end.
## (The IDE as a whole: proteas_editor.gd's header.) No class_name (load by path).

const P := preload("res://scripts/proteas/proteas.gd")
const RUN := "res://scripts/proteas/pt_run.gd"
const CODE := "res://scripts/editor/proteas/pe_code.gd"
const INSPECTOR := "res://scripts/editor/proteas/pe_inspector.gd"
const ACCENT := Color(1.0, 0.62, 0.08)
const ROOT := "res://scripts"
const UNIT_DIR := "res://scripts/proteas/units"
const MAX_HITS := 500
const RED := Color(1, 0.45, 0.4)

var code: MorpheasCode
var index := GdIndex.new()
var project: Tree
var structure: Tree
var messages: ItemList
var bottom: TabContainer
var inspector: Control
var dbg := MorpheasDebugPanel.new()
## Unsaved edits in any open unit (Talos asks before leaving).
var dirty: bool:
	get:
		return code != null and code.any_dirty()
	set(_v):
		pass

var _note: Label
var _left: Control
var _right: Control
var _ask_bar: HBoxContainer
var _ask_label: Label
var _ask_edit: LineEdit
var _ask_ok := Callable()
var _run_btns := {}         # id -> Button (enabled as a run goes)
var _index_task := -1
var _find_task := -1
var _find_res: Array = []
var _task := -1              # a debugged run's worker task (-1 none)
var _box := {}
var _shown_stop := false
var _temp_bp := -1           # run to the cursor's breakpoint (line, 1-based; -1 none)
var _struct_due := -1.0
var _handlers: Array = []    # objects made to answer events (kept alive)


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_build()
	if not has_meta("embedded"):
		fill_project()
	var ix := index
	_index_task = WorkerThreadPool.add_task(func(): ix.build(), false, "proteas index")
	var first := "res://scripts/proteas/pt_game.gd"
	if FileAccess.file_exists(first) and not has_meta("embedded"):
		open_file(first)


# --- The screen ------------------------------------------------------------------------------------------------------

func _build() -> void:
	# Embedded (Morpheas's Code pane: meta "embedded" set before it enters the tree): the same IDE without Talos's frame,
	# the Project Manager, the Object Inspector, the run buttons and the debugger's panes - the code, the Structure, Messages.
	var emb := has_meta("embedded")
	var col: VBoxContainer
	if emb:
		col = VBoxContainer.new()
		col.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		col.add_theme_constant_override("separation", 4)
		add_child(col)
		_note = UI.label("", 15, NeonTheme.TEXT_DIM)
		_note.name = "Note"
		col.add_child(_note)
	else:
		col = TalosNav.wrap(UI.modal(self, ACCENT, Vector2.ZERO, true), "proteas", func(id): TalosNav.go(get_tree(), id, guard))
		var hd: Array = TalosNav.header("PROTEAS", "", ACCENT)
		var header: HBoxContainer = hd[0]
		_note = hd[1]
		header.add_child(EditorIcons.docs_button(self, "proteas"))
		col.add_child(header)
	col.add_child(_menu_bar())
	col.add_child(_speed_bar())
	col.add_child(_build_ask())

	var body := HSplitContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(body)
	# left: the Project Manager over the Structure
	var left := VSplitContainer.new()
	left.name = "Left"
	left.custom_minimum_size.x = 170 if emb else 250
	_left = left
	body.add_child(left)
	project = _tree("Project", "Project Manager", "Every folder and script under res://scripts: .cpc units (Proteas's own) in colour,\nthe .gd made from one dimmed. Double-click a file to open it; a folder picked is where New unit goes.")
	project.item_activated.connect(func():
		var it := project.get_selected()
		if it and str(it.get_metadata(0)).get_extension() in ["gd", P.EXT]:
			open_file(str(it.get_metadata(0))))
	left.add_child(project.get_parent())
	project.get_parent().visible = not emb
	structure = _tree("Structure", "Structure", "The open unit's outline (a Code Explorer): its class and inner classes, signals, constants,\nvariables and functions - click one to go to it.")
	structure.item_selected.connect(func():
		var it := structure.get_selected()
		if it and it.get_metadata(0) is int and int(it.get_metadata(0)) > 0:
			code.goto_line(int(it.get_metadata(0))))
	left.add_child(structure.get_parent())
	var mid := HSplitContainer.new()
	mid.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_child(mid)
	# centre: the source over the messages
	var centre := VSplitContainer.new()
	centre.size_flags_horizontal = SIZE_EXPAND_FILL
	centre.split_offset = 420
	mid.add_child(centre)
	code = load(CODE).new()
	code.name = "Source"
	code.index = index
	code.size_flags_vertical = SIZE_EXPAND_FILL
	code.custom_minimum_size.y = 200
	code.ensure_built()
	code.toggle_outline()   # (the Structure view is the outline here)
	for n in ["OutlineToggle", "SymbolFilter"]:
		var ctl := code.find_child(n, true, false) as Control
		if ctl:
			ctl.visible = false
	code.shown.connect(func(_p): _structure_soon(0.0))
	code.edited.connect(func(_p): _structure_soon(0.6))
	code.saved.connect(_saved)
	code.goto_requested.connect(func(p, l): open_file(p, l))
	if not emb:
		code.breakpoints_changed.connect(func(_p): dbg.show_breakpoints(_bp_dict()))
	centre.add_child(code)
	bottom = TabContainer.new()
	bottom.name = "Bottom"
	bottom.custom_minimum_size.y = 170
	bottom.add_theme_font_size_override("font_size", 14)
	centre.add_child(bottom)
	messages = ItemList.new()
	messages.name = "Messages"
	messages.add_theme_font_size_override("font_size", 14)
	messages.focus_mode = FOCUS_NONE
	messages.tooltip_text = EditorIcons.tip("Messages", "", "Compile errors, search hits and what runs return, newest last. Click one with a place to go there.")
	messages.item_clicked.connect(func(i, _p, _b): _message_go(i))
	bottom.add_child(messages)
	for t: Array in ([] if emb else dbg.tabs()):
		var c: Control = t[1]
		bottom.add_child(c)
	for i in bottom.get_tab_count():
		var tc := bottom.get_tab_control(i)
		bottom.get_tab_bar().set_tab_tooltip(i, tc.tooltip_text if tc.tooltip_text != "" else EditorIcons.tip(tc.name, "", "The debugger's %s." % tc.name.to_lower()))
	dbg.jump.connect(func(l): code.goto_line(l))
	dbg.breakpoint_removed.connect(func(l): code.set_breakpoint(code.current, l, false))
	dbg.breakpoint_edited.connect(func(l, cond, hit): MorpheasDebug.set_condition(l, cond, hit))
	# right: the Object Inspector
	inspector = load(INSPECTOR).new()
	inspector.custom_minimum_size.x = 300
	inspector.connect("event_picked", func(n, s): generate_handler(n, s))
	inspector.connect("said", func(t, k): say(t, RED if k == "error" else NeonTheme.TEXT))
	_right = inspector
	mid.add_child(inspector)
	if emb:
		inspector.visible = false
		for id in _run_btns:
			if id != "Save" and id != "Save all":
				(_run_btns[id] as Control).visible = false
		var rm := col.find_child("RunMenu", true, false) as Control
		if rm:
			rm.visible = false
		for n in ["New unit", "Open"]:
			if _run_btns.has(n):
				(_run_btns[n] as Control).visible = false


func _tree(n: String, title: String, tip: String) -> Tree:
	var box := VBoxContainer.new()
	box.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(UI.label(title, 15, NeonTheme.TEXT_DIM))
	var t := Tree.new()
	t.name = n
	t.hide_root = true
	t.size_flags_vertical = SIZE_EXPAND_FILL
	t.add_theme_font_size_override("font_size", 14)
	t.tooltip_text = EditorIcons.tip(title, "", tip)
	box.add_child(t)
	return t


## The menu bar: each menu's items [title, action (a Keybinds id or ""), callable, tooltip].
func _menus() -> Array:
	return [
		["File", [["New unit", "talos_new", _new_unit_ask, "A new .cpc unit in the folder picked in the Project Manager."],
			["Open...", "proteas_open", open_ask, "Opens a script by its path or a piece of its file name."],
			["Save", "talos_save", save, "Saves the unit (a .cpc compiles to its .gd) and reloads it into the game."],
			["Save all", "proteas_save_all", save_all, "Saves every open unit."],
			["Revert", "", func(): code.revert(), "Drops the unit's unsaved edits (the file as it is on disk)."],
			["Close", "proteas_close", close_current, "Closes the unit's tab (asks about unsaved edits)."]]],
		["Edit", [["Undo", "talos_undo", func(): _edit_do("undo"), "Undoes the last edit."],
			["Redo", "talos_redo", func(): _edit_do("redo"), "Redoes it."],
			["Cut", "", func(): _edit_do("cut"), "Cuts the selection."],
			["Copy", "talos_copy", func(): _edit_do("copy"), "Copies the selection."],
			["Paste", "talos_paste", func(): _edit_do("paste"), "Pastes."],
			["Select all", "", func(): _edit_do("select_all"), "Selects the whole unit."],
			["Toggle comment", "code_comment", func(): code.toggle_comment(), "Comments the lines, or uncomments them."]]],
		["Search", [["Find", "code_find", func(): code.open_find(false), "The find bar under the source: every match lit."],
			["Replace", "code_replace", func(): code.open_find(true), "Find and replace (regular expressions, case, whole words)."],
			["Find in files", "proteas_find_files", _find_files_ask, "Every line of the game's scripts with a text in it - in the Messages."],
			["Go to line", "proteas_goto_line", _goto_line_ask, "Jumps to a line number."],
			["Go to definition", "code_definition", func(): code.goto_definition_at_caret(), "Where the name under the caret is defined (Ctrl+click works too)."],
			["Peek definition", "code_peek", func(): load("res://scripts/editor/morpheas/code_peek.gd").peek_at_caret(code, code.edit()), "The definition of the name under the caret in a box under its line (the right-click menu has it too)."]]],
		["View", [["Project Manager / Structure", "", func(): _left.visible = not _left.visible, "Shows or hides the left column."],
			["Structure", "", func(): show_structure(not (structure.get_parent() as Control).visible), "Shows or hides the Structure (the speed bar's Structure button)."],
			["Object Inspector", "", func(): _right.visible = not _right.visible, "Shows or hides the inspector of the running game."],
			["Messages and debugger", "", func(): bottom.visible = not bottom.visible, "Shows or hides the panes under the source."],
			["Word wrap", "code_wrap", func(): code.toggle_wrap(), "Wraps long lines at the editor's edge."]]],
		["Project", [["Refresh the project", "", fill_project, "Reads the folders and files again."],
			["Check syntax", "proteas_check", func(): check_syntax(), "Compiles the unit on the side: its errors in the Messages and the gutter."],
			["Compile all units", "", compile_all, "Compiles every .cpc under res://scripts to its .gd and reloads the changed ones."]]],
		["Run", [["Run", "proteas_run", run, "Runs the unit's run (or main): under the debugger when it has breakpoints, a paused run goes on."],
			["Run without debugging", "proteas_run_plain", run_plain, "Calls the unit's run (or main) on the main thread and shows what it returns."],
			["Pause", "proteas_pause", pause, "Stops the debugged run at its next statement."],
			["Program reset", "proteas_stop", stop_debug, "Ends the debugged run."],
			["Step over", "proteas_step_over", func(): step(MorpheasDebug.STEP_OVER), "The next line in this function (calls run through)."],
			["Trace into", "proteas_step_into", func(): step(MorpheasDebug.STEP_INTO), "Into the call on this line."],
			["Run until return", "proteas_step_out", func(): step(MorpheasDebug.STEP_OUT), "On till this function returns to its caller."],
			["Run to cursor", "proteas_to_cursor", run_to_cursor, "On (or starts) till the caret's line."],
			["Toggle breakpoint", "proteas_breakpoint", toggle_breakpoint, "A breakpoint on the caret's line, or off."],
			["Clear breakpoints", "", clear_breakpoints, "Every breakpoint of the unit off."]]],
	]


func _menu_bar() -> Control:
	var row := HBoxContainer.new()
	row.name = "MenuBar"
	row.add_theme_constant_override("separation", 2)
	for m: Array in _menus():
		var mb := MenuButton.new()
		mb.name = str(m[0]) + "Menu"
		mb.text = m[0]
		mb.flat = true
		mb.switch_on_hover = true
		mb.add_theme_font_size_override("font_size", 15)
		mb.tooltip_text = EditorIcons.tip(str(m[0]), "", "The %s menu." % str(m[0]).to_lower())
		var pop := mb.get_popup()
		pop.add_theme_font_size_override("font_size", 15)
		var calls: Array = []
		for it: Array in m[1]:
			var keys := Keybinds.keys_text(str(it[1])) if str(it[1]) != "" else ""
			pop.add_item(str(it[0]) + ("      " + keys if keys != "" and keys != "unbound" else ""), calls.size())
			pop.set_item_tooltip(calls.size(), str(it[3]))
			calls.append(it[2])
		pop.id_pressed.connect(func(id: int): (calls[id] as Callable).call())
		row.add_child(mb)
	return row


func _speed_bar() -> Control:
	var bar := HFlowContainer.new()
	bar.name = "SpeedBar"
	bar.add_theme_constant_override("h_separation", 4)
	for b: Array in [["New unit", "new", "talos_new", "A new .cpc unit (Proteas source) in the folder picked in the Project Manager.", _new_unit_ask],
			["Open", "open", "proteas_open", "Opens a script by its path or a piece of its file name.", open_ask],
			["Save", "save", "talos_save", "Saves the unit: a .cpc compiles to its .gd; it reloads into the running game.", save],
			["Save all", "duplicate", "proteas_save_all", "Saves every open unit.", save_all],
			["|"],
			["Run", "play", "proteas_run", "Runs the unit's run (or main): under the debugger (on a worker) when it has breakpoints,\nelse on the main thread. A paused run goes on.", run],
			["Pause", "pause", "proteas_pause", "Stops the debugged run at its next statement.", pause],
			["Stop", "stop", "proteas_stop", "Ends the debugged run (program reset).", stop_debug],
			["|"],
			["Step over", "step_over", "proteas_step_over", "The next line in this function (calls run through).", func(): step(MorpheasDebug.STEP_OVER)],
			["Step into", "step_into", "proteas_step_into", "Into the call on this line.", func(): step(MorpheasDebug.STEP_INTO)],
			["Step out", "step_out", "proteas_step_out", "On till this function returns.", func(): step(MorpheasDebug.STEP_OUT)],
			["Run to cursor", "skip", "proteas_to_cursor", "Runs (or goes on) till the caret's line.", run_to_cursor],
			["Toggle breakpoint", "debug", "proteas_breakpoint", "A breakpoint on the caret's line, or off (click the gutter too).", toggle_breakpoint]]:
		if b.size() == 1:
			var sep := VSeparator.new()
			bar.add_child(sep)
			continue
		var btn := UI.button("", b[4], 14)
		btn.focus_mode = FOCUS_NONE
		btn.name = str(b[0]).validate_node_name().replace(" ", "")
		EditorIcons.dress(btn, b[1], EditorIcons.tip(b[0], Keybinds.ref(b[2]), b[3]))
		_run_btns[b[0]] = btn
		bar.add_child(btn)
	for id in ["Pause", "Stop", "Step over", "Step into", "Step out"]:
		(_run_btns[id] as Button).disabled = true
	_structure_toggle(bar)
	return bar


## The speed bar's Structure toggle (after Save all; made if missing - an IDE made before it gets it too). The button.
func _structure_toggle(bar: Control) -> Button:
	var t := bar.get_node_or_null("StructureToggle") as Button
	if t:
		return t
	t = UI.button("", func(): pass, 14)
	t.name = "StructureToggle"
	t.toggle_mode = true
	t.button_pressed = true
	t.focus_mode = FOCUS_NONE
	EditorIcons.dress(t, "m_list", EditorIcons.tip("Structure", "", "Shows or hides the Structure: the open unit's outline beside the code (more room for the code when hidden)."))
	t.toggled.connect(func(on): show_structure(on))
	bar.add_child(t)
	var after := bar.get_node_or_null("Saveall")
	if after:
		bar.move_child(t, after.get_index() + 1)
	return t


## The Structure shown or hidden (the left column with it when nothing else is in it); its toggle follows.
func show_structure(on: bool) -> void:
	if structure == null:
		return
	(structure.get_parent() as Control).visible = on
	if _left:
		_left.visible = _left.get_children().any(func(c): return (c as Control).visible)
	var t := find_child("StructureToggle", true, false) as Button
	if t and t.button_pressed != on:
		t.set_pressed_no_signal(on)
	if on:
		_structure_soon(0.0)


## A one-line question under the speed buttons (a name, a line, a text to find).
func _build_ask() -> Control:
	_ask_bar = HBoxContainer.new()
	_ask_bar.name = "AskBar"
	_ask_bar.visible = false
	_ask_label = UI.label("", 15, NeonTheme.TEXT_DIM)
	_ask_bar.add_child(_ask_label)
	_ask_edit = LineEdit.new()
	_ask_edit.name = "Answer"
	_ask_edit.size_flags_horizontal = SIZE_EXPAND_FILL
	_ask_edit.add_theme_font_size_override("font_size", 15)
	_ask_edit.tooltip_text = EditorIcons.tip("Answer", "Enter", "Type it and press Enter (Esc or the cross: never mind).")
	_ask_edit.text_submitted.connect(func(t):
		_ask_bar.visible = false
		var ok := _ask_ok
		_ask_ok = Callable()
		if ok.is_valid() and t.strip_edges() != "":
			ok.call(t.strip_edges()))
	_ask_bar.add_child(_ask_edit)
	var x := UI.button("", func(): _ask_bar.visible = false, 14)
	x.focus_mode = FOCUS_NONE
	EditorIcons.dress(x, "close", EditorIcons.tip("Never mind", "", "Closes the question."))
	_ask_bar.add_child(x)
	return _ask_bar


func ask(question: String, initial: String, ok: Callable) -> void:
	_ask_label.text = question
	_ask_edit.text = initial
	_ask_ok = ok
	_ask_bar.visible = true
	_ask_edit.grab_focus()
	_ask_edit.select_all()


## (the console's input colours: GDScript's)
static func highlighter(_gd := true) -> CodeHighlighter:
	var h := CodeHighlighter.new()
	h.number_color = NeonTheme.INFO
	h.symbol_color = Color(1.0, 0.8, 0.55)
	h.function_color = NeonTheme.HEAD.lightened(0.2)
	h.member_variable_color = NeonTheme.TEXT
	for k in GdIndex.KEYWORDS:
		h.add_keyword_color(k, Color(1.0, 0.55, 0.25))
	h.add_keyword_color("Game", NeonTheme.PINK)
	h.add_color_region("#", "", Color(0.5, 0.7, 0.5), true)
	h.add_color_region("\"", "\"", Color(1.0, 0.75, 0.4))
	h.add_color_region("'", "'", Color(1.0, 0.75, 0.4))
	return h


func _say(t: String) -> void:
	if _note:
		_note.text = t


## A line in the Messages (`at`: [path, line] to go to, or []).
func say(t: String, color := NeonTheme.TEXT, at: Array = []) -> void:
	if messages == null:
		return
	var i := messages.add_item(t.left(400))
	messages.set_item_custom_fg_color(i, color)
	messages.set_item_metadata(i, at)
	messages.set_item_tooltip(i, t + ("\n%s:%d - click to go there" % [at[0], int(at[1])] if at.size() == 2 else ""))
	while messages.item_count > 2000:
		messages.remove_item(0)
	messages.ensure_current_is_visible()
	if bottom:
		bottom.current_tab = 0


func _message_go(i: int) -> void:
	var at: Variant = messages.get_item_metadata(i)
	if at is Array and (at as Array).size() == 2:
		open_file(str(at[0]), int(at[1]))


# --- The Project Manager ---------------------------------------------------------------------------------------------

func fill_project() -> void:
	project.clear()
	var r := project.create_item()
	_add_dir(r, ROOT, 0)


func _add_dir(parent: TreeItem, dir: String, depth: int) -> void:
	var it := project.create_item(parent)
	it.set_text(0, dir.get_file() + "/")
	it.set_metadata(0, dir)
	it.set_icon(0, EditorIcons.get_icon("library"))
	it.set_icon_max_width(0, 18)
	it.set_tooltip_text(0, dir)
	it.collapsed = depth > 0 and not "proteas" in dir
	var subs := Array(DirAccess.get_directories_at(dir))
	subs.sort()
	for s: String in subs:
		if not s.begins_with("."):
			_add_dir(it, dir.path_join(s), depth + 1)
	var files := Array(DirAccess.get_files_at(dir)).filter(func(f): return f.get_extension() in ["gd", P.EXT])
	files.sort()
	for f: String in files:
		var p := dir.path_join(f)
		var fi := project.create_item(it)
		fi.set_metadata(0, p)
		var from := P.cpc_of(p) if f.ends_with(".gd") else ""
		if f.ends_with("." + P.EXT):
			fi.set_text(0, f)
			fi.set_custom_color(0, ACCENT)
			fi.set_icon(0, EditorIcons.get_icon("proteas"))
			fi.set_tooltip_text(0, p + "\nA Proteas unit: saved, it compiles to %s.gd and reloads into the game." % f.get_basename())
		elif from != "":
			fi.set_text(0, f + "  (from .cpc)")
			fi.set_custom_color(0, Color(NeonTheme.TEXT_DIM, 0.7))
			fi.set_tooltip_text(0, p + "\nGenerated from %s - open that to edit it." % from.get_file())
		else:
			fi.set_text(0, f)
			fi.set_icon(0, EditorIcons.get_icon("code"))
			fi.set_tooltip_text(0, p)
		fi.set_icon_max_width(0, 18)


## Every file the Project Manager lists (tests).
func project_files() -> Array:
	var out: Array = []
	_collect(project.get_root(), out)
	return out


func _collect(it: TreeItem, out: Array) -> void:
	if it == null:
		return
	for c in it.get_children():
		var m := str(c.get_metadata(0))
		if m.get_extension() in ["gd", P.EXT]:
			out.append(m)
		_collect(c, out)


## The folder picked in the Project Manager (a file's own folder), else the units' folder.
func picked_dir() -> String:
	var it := project.get_selected() if project else null
	if it:
		var m := str(it.get_metadata(0))
		return m.get_base_dir() if m.get_extension() in ["gd", P.EXT] else m
	return UNIT_DIR


# --- Files -----------------------------------------------------------------------------------------------------------

func open_file(p: String, line := -1) -> void:
	if not FileAccess.file_exists(p):
		say("no such file: " + p, RED)
		return
	code.open_file(p, line)
	var from := P.cpc_of(p)
	var c := code.edit()
	if c:
		c.editable = from == ""
	_say(p.get_file() + (" - generated from %s (read only: edit the .cpc)" % from.get_file() if from != "" else ""))
	_structure_soon(0.0)


func current() -> String:
	return code.current if code else ""


func save() -> bool:
	if current() == "":
		return false
	if not EditTarget.writable():
		_say("can't save here (an exported game)")
		return false
	var c := code.edit()
	if c and not c.editable:
		_say("generated from a .cpc - edit that")
		return false
	return code.save()


func save_all() -> void:
	for p in code.order.duplicate():
		if code.is_dirty(p):
			code.save(p)


func close_current() -> void:
	if current() != "":
		code.close_file(current())


func revert_all() -> void:
	for p in code.order.duplicate():
		if code.is_dirty(p):
			code.revert(p)


func guard(next: Callable) -> void:
	if not dirty:
		next.call()
		return
	UI.unsaved(self, "Proteas", save_all, revert_all, next)


## A file written: a .cpc compiled to its .gd; either reloaded into the running game; its syntax checked.
func _saved(p: String) -> void:
	var gd := p
	if p.ends_with("." + P.EXT):
		var c: Dictionary = P.compile_cpc(EditTarget.write_path(p))
		if str(c["error"]) != "":
			say("%s: %s" % [p.get_file(), c["error"]], RED, [p, maxi(1, int(c["line"]) + 1)])
			return
		gd = str(c["gd_path"])
	var errs := check_syntax(p)
	var said := "saved " + p.get_file() + (" (compiled to %s)" % gd.get_file() if gd != p else "")
	if errs.is_empty():
		said += " - " + P.reload_into_game(get_tree(), gd)
	_say(said)
	say(said, NeonTheme.TEXT_DIM, [p, 1])
	fill_project_if_new(p, gd)


func fill_project_if_new(p: String, gd: String) -> void:
	if has_meta("embedded"):
		return
	var known := project_files()
	if not known.has(p) or not known.has(gd):
		fill_project()


func _new_unit_ask() -> void:
	ask("New unit in %s - its name:" % picked_dir(), "unit1", func(n): new_unit(picked_dir(), n))


## A new .cpc unit (a template: run() saying hello) in `dir`, opened, compiled. -> its path ("" not made).
func new_unit(dir: String, unit_name: String) -> String:
	var n := unit_name.get_basename().to_snake_case().validate_filename()
	if n == "" or not n.is_valid_identifier():
		say("not a unit name: " + unit_name, RED)
		return ""
	DirAccess.make_dir_recursive_absolute(dir)
	var p := dir.path_join(n + "." + P.EXT)
	if FileAccess.file_exists(p):
		say(p.get_file() + " is there already - opened", NeonTheme.TEXT_DIM)
		open_file(p)
		return p
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		say("can't write " + p, RED)
		return ""
	f.store_string(unit_template(n))
	f.close()
	P.compile_cpc(p)
	fill_project()
	open_file(p)
	say("new unit " + p, NeonTheme.TEXT_DIM, [p, 1])
	return p


static func unit_template(n: String) -> String:
	return "extends RefCounted\n## %s: a Proteas unit (GDScript). Saved, it compiles to %s.gd and reloads into the running game;\n## Run (F9) calls run().\n\nconst Game := preload(\"res://scripts/proteas/pt_game.gd\")\n\n\nfunc run():\n\tGame.say(\"Hello from %s\")\n\treturn Game.credits()\n" % [n.to_pascal_case(), n, n]


func open_ask() -> void:
	ask("Open (a path, or part of a file name):", "", func(t): open_named(t))


## Opens a path, or the first script whose file name contains `t`. -> the path ("" none).
func open_named(t: String) -> String:
	if FileAccess.file_exists(t):
		open_file(t)
		return t
	var low := t.to_lower()
	for p: String in project_files():
		if p.get_file().to_lower().contains(low):
			open_file(p)
			return p
	say("nothing called " + t, RED)
	return ""


func compile_all() -> void:
	var n := 0
	for p: String in project_files():
		if p.ends_with("." + P.EXT):
			var c: Dictionary = P.compile_cpc(p)
			if str(c["error"]) != "":
				say("%s: %s" % [p.get_file(), c["error"]], RED, [p, maxi(1, int(c["line"]) + 1)])
			else:
				P.reload_into_game(get_tree(), str(c["gd_path"]))
				n += 1
	say("compiled %d unit(s)" % n, NeonTheme.TEXT_DIM)


## The open unit compiled on the side: its errors in the Messages and the gutter. -> [[message, line]...]
func check_syntax(p := "") -> Array:
	if p == "":
		p = current()
	if p == "":
		return []
	var R: GDScript = load(RUN)
	var errs: Array = R.check(code.text_of(p), p)
	code.set_errors(p, errs.map(func(e): return [int(e[1]), str(e[0])]))
	for e in errs:
		say("%s:%d: %s" % [p.get_file(), int(e[1]), e[0]], RED, [p, int(e[1])])
	if errs.is_empty() and p == current():
		_say(p.get_file() + " compiles")
	return errs


func _edit_do(what: String) -> void:
	var c := code.edit()
	if c == null:
		return
	match what:
		"undo": c.undo()
		"redo": c.redo()
		"cut": c.cut()
		"copy": c.copy()
		"paste": c.paste()
		"select_all": c.select_all()


func _goto_line_ask() -> void:
	ask("Go to line:", "", func(t): if t.is_valid_int(): code.goto_line(int(t)))


# --- Structure -------------------------------------------------------------------------------------------------------

func _structure_soon(after: float) -> void:
	_struct_due = Time.get_ticks_msec() / 1000.0 + after


## The open unit's outline: [[kind, name, line, class]...] - kinds as GdIndex reads them.
func structure_of(p: String, text: String) -> Array:
	var tmp := GdIndex.new()
	tmp.scan(p, text)
	return (tmp.files.get(p, []) as Array).map(func(m): return [str(m["kind"]), str(m["name"]), int(m["line"]), str(m["cls"])])


func refresh_structure() -> void:
	structure.clear()
	var r := structure.create_item()
	var p := current()
	if p == "":
		return
	var text := code.text_of(p)
	var tmp := GdIndex.new()
	tmp.scan(p, text)
	var top := structure.create_item(r)
	var base := str(tmp.bases.get(p, ""))
	top.set_text(0, p.get_file().get_basename().to_pascal_case() + (" (extends %s)" % base if base != "" else ""))
	top.set_metadata(0, 1)
	top.set_icon(0, EditorIcons.get_icon("proteas" if p.ends_with("." + P.EXT) else "code"))
	top.set_icon_max_width(0, 18)
	var groups := {"": {}}
	var names := {"signal": "Signals", "enum": "Enums", "const": "Constants", "var": "Variables", "func": "Functions", "class": "Classes"}
	var cols := {"func": NeonTheme.HEAD.lightened(0.2), "const": NeonTheme.INFO, "var": NeonTheme.TEXT, "signal": EditorIcons.GREEN, "enum": NeonTheme.PINK, "class": NeonTheme.PINK}
	var cls_items := {"": top}
	for m: Dictionary in tmp.files.get(p, []):
		var cls := str(m["cls"])
		var owner_it: TreeItem = cls_items.get(cls, top)
		if not groups.has(cls):
			groups[cls] = {}
		var kind := str(m["kind"])
		if kind == "class":
			var ci := structure.create_item(_group(owner_it, groups[cls], "class", names["class"]))
			ci.set_text(0, str(m["name"]))
			ci.set_metadata(0, int(m["line"]))
			ci.set_custom_color(0, cols["class"])
			cls_items[str(m["name"])] = ci
			continue
		var it := structure.create_item(_group(owner_it, groups[cls], kind, names.get(kind, kind)))
		it.set_text(0, str(m["name"]) + (str(m["sig"]) if kind == "func" else ""))
		it.set_metadata(0, int(m["line"]))
		it.set_custom_color(0, cols.get(kind, NeonTheme.TEXT))
		it.set_tooltip_text(0, "%s%s %s %s - line %d" % ["static " if m["static"] else "", kind, m["name"], m["sig"], int(m["line"])])


func _group(parent: TreeItem, groups: Dictionary, kind: String, title: String) -> TreeItem:
	if not groups.has(kind):
		var g := structure.create_item(parent)
		g.set_text(0, title)
		g.set_metadata(0, -1)
		g.set_custom_color(0, NeonTheme.TEXT_DIM)
		groups[kind] = g
	return groups[kind]


# --- Find in files ---------------------------------------------------------------------------------------------------

func _find_files_ask() -> void:
	var c := code.edit()
	ask("Find in files:", c.get_selected_text() if c and c.has_selection() else "", func(t): find_in_files(t))


## Every line of the scripts (.gd, .cpc) under res://scripts with `q` in it: [[path, line, text]...] (a worker's).
static func search_files(q: String, root := ROOT) -> Array:
	var out: Array = []
	_search_dir(root, q.to_lower(), out)
	return out


static func _search_dir(dir: String, q: String, out: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if out.size() >= MAX_HITS:
			return
		if not f.get_extension() in ["gd", P.EXT]:
			continue
		var p := dir.path_join(f)
		var lines := FileAccess.get_file_as_string(p).split("\n")
		for i in lines.size():
			if lines[i].to_lower().contains(q):
				out.append([p, i + 1, lines[i].strip_edges()])
				if out.size() >= MAX_HITS:
					return
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			_search_dir(dir.path_join(d), q, out)


func find_in_files(q: String) -> void:
	if _find_task >= 0:
		return
	say("find in files: " + q, NeonTheme.TEXT_DIM)
	var box := _find_res
	box.clear()
	_find_task = WorkerThreadPool.add_task(func(): box.append_array(search_files(q)), false, "proteas find")
	set_meta("find_q", q)


func _find_done() -> void:
	WorkerThreadPool.wait_for_task_completion(_find_task)
	_find_task = -1
	for h: Array in _find_res:
		say("%s:%d: %s" % [str(h[0]).trim_prefix("res://scripts/"), int(h[1]), h[2]], NeonTheme.TEXT, [h[0], h[1]])
	say("%d line(s)%s" % [_find_res.size(), " (the first %d)" % MAX_HITS if _find_res.size() >= MAX_HITS else ""], NeonTheme.TEXT_DIM)


# --- The Object Inspector's events -----------------------------------------------------------------------------------

## A handler for `node`'s signal `sig` written into the open unit (Delphi's double-click on an event): `func
## _on_<node>_<signal>(<its arguments>) -> void:` at the end (if it isn't there), the unit saved and reloaded, and the
## signal connected to it - on the node itself when it runs this script, else on one that does (an ancestor, or any in
## the game), else on an object of the unit made for it. -> the handler's name ("" none).
func generate_handler(node: Object, sig: String) -> String:
	var p := current()
	var c := code.edit()
	if p == "" or c == null or not c.editable or node == null:
		say("open a unit you can edit first (File > New unit)", RED)
		return ""
	var args: Array = []
	for s: Dictionary in node.get_signal_list():
		if s["name"] == sig:
			args = (s["args"] as Array).map(func(a): return str(a["name"]) if str(a["name"]).is_valid_identifier() else "arg")
	var who := str(node.get("name")) if node.get("name") != null else node.get_class()
	var fname := "_on_%s_%s" % [who.to_snake_case().validate_filename().replace(" ", "_").replace("-", "_"), sig]
	if not fname.is_valid_identifier():
		fname = "_on_" + sig
	if not ("func %s(" % fname) in c.text:
		var t := c.text.rstrip("\n")
		c.text = t + "\n\n\nfunc %s(%s) -> void:\n\tpass\n" % [fname, ", ".join(args)]
		code.goto_line(c.get_line_count() - 1)
	if not save():
		return fname
	var gd := p if p.ends_with(".gd") else p.get_basename() + ".gd"
	var target := _handler_target(node, gd)
	if target == null or not target.has_method(fname):
		say("%s written; nothing to connect it to (the unit doesn't load)" % fname, RED)
		return fname
	var cb := Callable(target, fname)
	if not node.is_connected(sig, cb):
		node.connect(sig, cb)
	say("%s.%s connected to %s" % [who, sig, fname], NeonTheme.TEXT_DIM, [p, c.get_line_count() - 1])
	if inspector:
		inspector.call("refresh_events")
	return fname


func _handler_target(node: Object, gd: String) -> Object:
	var runs := func(o: Object) -> bool: return o != null and o.get_script() != null and (o.get_script() as Script).resource_path == gd
	if runs.call(node):
		return node
	if node is Node:
		var up := (node as Node).get_parent()
		while up:
			if runs.call(up):
				return up
			up = up.get_parent()
	for o in _handlers:
		if runs.call(o):
			return o
	var s := load(gd) as GDScript
	if s == null or not s.can_instantiate():
		return null
	var o: Object = s.new()
	if o is Node:
		var holder := get_node_or_null("Handlers")
		if holder == null:
			holder = Node.new()
			holder.name = "Handlers"
			add_child(holder)
		holder.add_child(o)
	_handlers.append(o)
	return o


# --- In proteas_editor.gd --------------------------------------------------------------------------------------------

@abstract func run() -> void
@abstract func run_plain() -> Variant
@abstract func pause() -> void
@abstract func stop_debug() -> void
@abstract func step(how: int) -> void
@abstract func run_to_cursor() -> void
@abstract func toggle_breakpoint() -> void
@abstract func clear_breakpoints() -> void
@abstract func _bp_dict() -> Dictionary
