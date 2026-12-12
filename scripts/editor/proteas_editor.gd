extends Control
## Talos > Proteas: the game's code in Proteas (scripts/proteas/ - the language; the Archive's Proteas book teaches it).
## On the left every script (res://scripts: the .gd files - shown in Proteas, saved back as GDScript, the lines you didn't
## touch kept as written - and the .cpc files, Proteas's own, each compiled to the .gd beside it that the game runs).
## In the middle the code: each block of it (a method, a class, the state, the constants) on a panel of its own in the
## look of Morpheas's right-click menu - the block's name in the panel's label column, the orange-to-blue gradient, the
## cut corners and lit brackets - inside the menu's frame. GDScript (the button) shows what it compiles to. Save
## (Ctrl+S) writes it and hot-reloads it into the running game. Run (F5) calls the script's run / main on the main thread;
## Debug (Ctrl+F5) runs it on a worker through MorpheasDebug's hooks: breakpoints (click the gutter), Continue / Step over /
## Step into / Step out / Stop, the stack and each frame's locals on the right, its prints and errors below them.
## No class_name (load by path: scenes/editor/proteas_editor.tscn).

const P := preload("res://scripts/proteas/proteas.gd")
const RUN := "res://scripts/proteas/pt_run.gd"
const MENU := "res://scripts/editor/mesh/ec_menu.gd"
const ACCENT := Color(1.0, 0.62, 0.08)
const ROOTS := ["res://scripts"]
const KEYWORDS := ["self", "super", "nil", "true", "false", "static", "const", "signal", "enum", "class", "subclass",
	"await", "not", "and", "or", "in", "is", "as", "pass", "break", "continue", "breakpoint", "ifTrue", "ifFalse",
	"whileTrue", "do", "match", "when", "new", "with", "thisContext", "preload", "load"]

var dirty := false
var path := ""            # the script open
var _gd_old := ""         # (a .gd: its text as opened / saved - save_gd keeps its untouched lines)
var _pt_old := ""
var _blocks: Array = []   # [first line, last line, label] (0-based)
var _task := -1           # a debugged run's worker task (-1 none)
var _box := {}
var _showing_gd := false

var _note: Label
var _tree: Tree
var _filter: LineEdit
var _code: CodeEdit
var _gd_view: CodeEdit
var _back: Control
var _stack: ItemList
var _locals: Tree
var _out: RichTextLabel
var _dbg_btns: Array = []
var _gd_btn: Button
var _relayout: Timer


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_build()
	_fill_tree()
	var first := "res://scripts/proteas/pt_game.gd"
	if FileAccess.file_exists(first):
		open_file(first)


# --- The screen ------------------------------------------------------------------------------------------------------

func _build() -> void:
	var col := TalosNav.wrap(UI.modal(self, ACCENT, Vector2.ZERO, true), "proteas", func(id): TalosNav.go(get_tree(), id, guard))
	var hd: Array = TalosNav.header("PROTEAS", "", ACCENT)
	var header: HBoxContainer = hd[0]
	_note = hd[1]
	header.add_child(_btn("New", "add", "", "A new Proteas script (.cpc) - in the folder picked on the left. It compiles to the\n.gd beside it, which the game runs.", _new_dialog))
	header.add_child(_btn("Save", "save", Keybinds.ref("talos_save"), "Writes the script - a .gd as GDScript (the lines you didn't touch kept as written), a .cpc\nas it is and compiled to its .gd - and reloads it into the running game.", save))
	_gd_btn = _btn("GDScript", "code", "", "Shows the GDScript this compiles to (read only) - again: back to Proteas.", _toggle_gd)
	_gd_btn.toggle_mode = true
	header.add_child(_gd_btn)
	header.add_child(_btn("Run", "play", Keybinds.ref("proteas_run"), "Calls the script's run (or main) on the main thread and shows what it returns.", run))
	header.add_child(_btn("Debug", "debug", Keybinds.ref("proteas_debug"), "Runs the script's run (or main) on a worker, stopping at the breakpoints (click the gutter\nbeside a line): the stack and its locals on the right.", debug))
	for d in [["Continue", "forward", Keybinds.ref("proteas_continue"), MorpheasDebug.RUN], ["Step over", "step_over", Keybinds.ref("proteas_step_over"), MorpheasDebug.STEP_OVER],
			["Step into", "step_into", Keybinds.ref("proteas_step_into"), MorpheasDebug.STEP_INTO], ["Step out", "step_out", Keybinds.ref("proteas_step_out"), MorpheasDebug.STEP_OUT]]:
		var how: int = d[3]
		var b := _btn(d[0], d[1], d[2], d[0] + " - the stopped run goes on.", func(): _resume(how))
		b.disabled = true
		_dbg_btns.append(b)
		header.add_child(b)
	var stop := _btn("Stop", "stop", Keybinds.ref("proteas_stop"), "Ends the debugged run.", stop_debug)
	stop.disabled = true
	_dbg_btns.append(stop)
	header.add_child(stop)
	header.add_child(EditorIcons.docs_button(self, "proteas"))
	col.add_child(header)

	var row := HBoxContainer.new()
	row.size_flags_vertical = SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	# the scripts
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 300
	row.add_child(left)
	_filter = LineEdit.new()
	_filter.placeholder_text = "Find a script"
	_filter.tooltip_text = "Shows only the scripts whose names have this in them."
	_filter.text_changed.connect(func(_t): _fill_tree())
	left.add_child(_filter)
	_tree = Tree.new()
	_tree.name = "Scripts"
	_tree.size_flags_vertical = SIZE_EXPAND_FILL
	_tree.hide_root = true
	_tree.tooltip_text = "The game's scripts: .gd files shown in Proteas, .cpc files (orange) Proteas's own. Click one to open it."
	_tree.item_activated.connect(_tree_open)
	_tree.item_selected.connect(_tree_open)
	left.add_child(_tree)
	# the code: the block panels behind a see-through CodeEdit
	var mid := Control.new()
	mid.name = "CodeArea"
	mid.size_flags_horizontal = SIZE_EXPAND_FILL
	mid.clip_contents = true
	row.add_child(mid)
	_back = Control.new()
	_back.name = "Blocks"
	_back.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_back.mouse_filter = MOUSE_FILTER_IGNORE
	_back.draw.connect(_draw_blocks)
	mid.add_child(_back)
	_code = _make_code(false)
	_code.name = "Code"
	_code.text_changed.connect(_changed)
	_code.breakpoint_toggled.connect(func(_l): _sync_breakpoints())
	_code.get_v_scroll_bar().value_changed.connect(func(_v): _back.queue_redraw())
	_code.resized.connect(_back.queue_redraw)
	mid.add_child(_code)
	_gd_view = _make_code(true)
	_gd_view.name = "GDScriptView"
	_gd_view.visible = false
	mid.add_child(_gd_view)
	# the debugger
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 360
	row.add_child(right)
	right.add_child(UI.label("Stack", 15, NeonTheme.TEXT_DIM))
	_stack = ItemList.new()
	_stack.name = "Stack"
	_stack.custom_minimum_size.y = 140
	_stack.tooltip_text = "Where the debugged run stopped: the innermost call first. Click one to see its locals."
	_stack.item_selected.connect(_show_frame)
	right.add_child(_stack)
	right.add_child(UI.label("Locals", 15, NeonTheme.TEXT_DIM))
	_locals = Tree.new()
	_locals.name = "Locals"
	_locals.columns = 2
	_locals.hide_root = true
	_locals.tooltip_text = "The picked call's local variables and their values."
	_locals.size_flags_vertical = SIZE_EXPAND_FILL
	right.add_child(_locals)
	right.add_child(UI.label("Output", 15, NeonTheme.TEXT_DIM))
	_out = RichTextLabel.new()
	_out.name = "Output"
	_out.scroll_following = true
	_out.selection_enabled = true
	_out.size_flags_vertical = SIZE_EXPAND_FILL
	_out.tooltip_text = "What runs print and return, and their errors."
	_out.add_theme_font_override("normal_font", NeonTheme.code_font())
	_out.add_theme_font_size_override("normal_font_size", 14)
	right.add_child(_out)
	_relayout = Timer.new()
	_relayout.one_shot = true
	_relayout.wait_time = 0.2
	_relayout.timeout.connect(func():
		_blocks = blocks_of(_code.text)
		_back.queue_redraw())
	add_child(_relayout)


func _make_code(read_only: bool) -> CodeEdit:
	var c := CodeEdit.new()
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	c.editable = not read_only
	c.tooltip_text = "The GDScript this compiles to (read only)." if read_only else "The script in Proteas: each block on its panel. Click the gutter beside a line for a breakpoint."
	c.gutters_draw_line_numbers = true
	c.gutters_draw_breakpoints_gutter = not read_only
	c.gutters_draw_executing_lines = not read_only
	c.indent_use_spaces = false
	c.auto_brace_completion_enabled = true
	c.add_theme_font_override("font", NeonTheme.code_font())
	c.add_theme_font_size_override("font_size", 15)
	c.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	c.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	c.add_theme_stylebox_override("read_only", StyleBoxEmpty.new())
	c.add_theme_color_override("background_color", Color(0, 0, 0, 0))
	c.add_theme_color_override("current_line_color", Color(1, 1, 1, 0.05))
	c.syntax_highlighter = highlighter(read_only)
	# the label column: each block's name on its first line (the menu's category labels)
	c.add_gutter(0)
	c.set_gutter_type(0, TextEdit.GUTTER_TYPE_CUSTOM)
	c.set_gutter_width(0, 130)
	c.set_gutter_custom_draw(0, func(line: int, _g: int, r: Rect2): _draw_label(c, line, r))
	return c


## Proteas's colours (`gd`: GDScript's).
static func highlighter(gd: bool) -> CodeHighlighter:
	var h := CodeHighlighter.new()
	h.number_color = Color(0.55, 0.85, 1.0)
	h.symbol_color = Color(1.0, 0.8, 0.55)
	h.function_color = Color(1.0, 0.89, 0.76)
	h.member_variable_color = Color(0.85, 0.85, 0.95)
	var kw := Color(1.0, 0.55, 0.25)
	if gd:
		for k in ["func", "var", "const", "if", "elif", "else", "for", "while", "match", "return", "class", "extends",
				"static", "signal", "enum", "self", "null", "true", "false", "and", "or", "not", "in", "is", "as", "await",
				"pass", "break", "continue", "super", "when"]:
			h.add_keyword_color(k, kw)
		h.add_color_region("#", "", Color(0.5, 0.7, 0.5), true)
		h.add_color_region("\"", "\"", Color(1.0, 0.75, 0.4))
		h.add_color_region("'", "'", Color(1.0, 0.75, 0.4))
		h.add_color_region("@", " ", Color(0.75, 0.6, 1.0))
		return h
	for k in KEYWORDS:
		h.add_keyword_color(k, kw)
	h.add_color_region("\"", "\"", Color(0.5, 0.7, 0.5))   # comments
	h.add_color_region("'", "'", Color(1.0, 0.75, 0.4))    # strings
	h.add_color_region("`", "`", Color(0.75, 0.6, 1.0), true)   # GDScript kept as it is
	h.add_color_region("<", ">", Color(0.55, 0.85, 0.75))  # types and pragmas
	return h


func _btn(name: String, icon: String, keys: String, help: String, cb: Callable) -> Button:
	var b := UI.button("", cb, 14)
	b.focus_mode = FOCUS_NONE
	b.name = name.validate_node_name()
	return EditorIcons.dress(b, icon, EditorIcons.tip(name, keys, help), name)


func _say(t: String) -> void:
	if _note:
		_note.text = t


func _print(t: String, color := Color(1, 1, 1, 0.9)) -> void:
	_out.push_color(color)
	_out.add_text(t + "\n")
	_out.pop()


# --- The blocks ------------------------------------------------------------------------------------------------------

## Proteas text's blocks: [first line, last line, label] - a method (its comment lines above it with it), a class, the
## state (| x |), constants, signals, enums, the class's pragmas; blank lines between them.
static func blocks_of(text: String) -> Array:
	var out: Array = []
	var lines := text.split("\n")
	var cur: Array = []
	var single := ""
	for i in lines.size():
		var l: String = lines[i]
		if l.strip_edges() == "":
			if not cur.is_empty():
				out.append(cur)
				cur = []
			continue
		var top := not (l.begins_with("\t") or l.begins_with(" "))
		if not top:
			if cur.is_empty():
				cur = [i, i, "Code"]
			cur[1] = i
			continue
		if l.begins_with("\""):   # a comment: with what follows it
			if cur.is_empty() or str(cur[2]) != "":
				if not cur.is_empty():
					out.append(cur)
				cur = [i, i, ""]
			cur[1] = i
			continue
		var kind := _kind(l)
		var one := kind in ["State", "Constants", "Signals", "Class", "Annotations"]
		if not cur.is_empty() and str(cur[2]) == "":   # (the comments above it)
			cur[1] = i
			cur[2] = kind
			single = kind if one else ""
			continue
		if not cur.is_empty() and one and single == kind:
			cur[1] = i
			continue
		if not cur.is_empty():
			out.append(cur)
		cur = [i, i, kind]
		single = kind if one else ""
	if not cur.is_empty():
		out.append(cur)
	for b: Array in out:
		if str(b[2]) == "":
			b[2] = "Notes"
	return out


static func _kind(l: String) -> String:
	var s := l.strip_edges()
	if s.begins_with("static "):
		s = s.substr(7).strip_edges()
	if s.begins_with("|"):
		return "State"
	if s.begins_with("const "):
		return "Constants"
	if s.begins_with("signal "):
		return "Signals"
	if s.begins_with("enum "):
		return "Enum " + s.substr(5).get_slice(" ", 0)
	if s.begins_with("<extends") or s.begins_with("<class_name") or s.begins_with("<tool") or s.begins_with("<icon"):
		return "Class"
	if s.begins_with("<"):
		return "Annotations"
	if s.begins_with("`"):
		return "GDScript"
	if s.begins_with("class "):
		return "Class " + s.substr(6).get_slice(" ", 0)
	if s.contains(" subclass: #"):
		return "Class " + s.get_slice(" subclass: #", 1).get_slice(" ", 0)
	# a method: its selector's first part
	var name := s.get_slice(" ", 0)
	return name


func _changed() -> void:
	dirty = true
	_relayout.start()
	if _gd_btn and _gd_btn.button_pressed:
		_refresh_gd()


func _draw_blocks() -> void:
	if _code == null or _showing_gd:
		return
	var lh := float(_code.get_line_height())
	var top := float(_code.scroll_vertical)
	var w := _back.size.x - _code.get_v_scroll_bar().size.x - 4.0
	var y0 := -lh
	var y1 := _back.size.y + lh
	for b: Array in _blocks:
		var ya := (float(b[0]) - top) * lh + 2.0
		var yb := (float(b[1]) + 1.0 - top) * lh + 2.0
		if yb < y0 or ya > y1:
			continue
		_panel(Rect2(2.0, ya - 3.0, w - 2.0, yb - ya + 6.0))
	load(MENU)._frame(_back, Rect2(Vector2.ZERO, _back.size), false)


## One block's panel: the right-click menu's category look (a gradient from orange to blue, cut corners, lit brackets,
## a bar down the left, ticks along the top) in `r`.
func _panel(r: Rect2) -> void:
	var cut := minf(7.0, r.size.y * 0.3)
	var arm := minf(14.0, r.size.y * 0.35)
	var x0 := r.position.x
	var y0 := r.position.y
	var x1 := r.end.x
	var y1 := r.end.y
	var shape := PackedVector2Array([Vector2(x0 + cut, y0), Vector2(x1 - cut, y0), Vector2(x1, y0 + cut), Vector2(x1, y1 - cut),
		Vector2(x1 - cut, y1), Vector2(x0 + cut, y1), Vector2(x0, y1 - cut), Vector2(x0, y0 + cut)])
	var warm := Color(NeonTheme.BG_LIGHT.lightened(0.12).lerp(Color(0.55, 0.26, 0.04), 0.45), 0.85)
	var cool := Color(0.07, 0.17, 0.36, 0.85)
	var cols := PackedColorArray()
	for q in shape:
		cols.append(warm.lerp(cool, clampf((q.x - x0) / maxf(1.0, x1 - x0), 0.0, 1.0)))
	_back.draw_polygon(shape, cols)
	var loop := shape.duplicate()
	loop.append(shape[0])
	var cyan := Color(0.2, 0.95, 1.0)
	_back.draw_polyline(loop, Color(cyan, 0.28), 1.0, true)
	for cn in [[Vector2(x0, y0), 1.0, 1.0], [Vector2(x1, y0), -1.0, 1.0], [Vector2(x1, y1), -1.0, -1.0], [Vector2(x0, y1), 1.0, -1.0]]:
		var o: Vector2 = cn[0]
		var sx: float = cn[1]
		var sy: float = cn[2]
		_back.draw_polyline(PackedVector2Array([o + Vector2(0, sy * (cut + arm)), o + Vector2(0, sy * cut), o + Vector2(sx * cut, 0), o + Vector2(sx * (cut + arm), 0)]), Color(cyan, 0.95), 1.5, true)
	if y1 - y0 > 2.0 * (cut + arm) + 8.0:
		_back.draw_line(Vector2(x0 + 2.5, y0 + cut + arm + 4.0), Vector2(x0 + 2.5, y1 - cut - arm - 4.0), Color(cyan, 0.6), 2.0)
	for i in 5:
		var tx := x1 - cut - arm - 10.0 - i * 6.0
		if tx > x0 + cut + arm + 10.0:
			_back.draw_line(Vector2(tx, y0 + 2.5), Vector2(tx - 3.0, y0 + 2.5), Color(cyan, 0.7 - i * 0.1), 1.5)


func _draw_label(c: CodeEdit, line: int, r: Rect2) -> void:
	if c != _code:
		return
	for b: Array in _blocks:
		if int(b[0]) == line:
			var f := NeonTheme.code_font()
			var t := str(b[2])
			if t.length() > 15:
				t = t.substr(0, 14) + "…"
			c.draw_string(f, Vector2(r.position.x + 10.0, r.position.y + r.size.y * 0.5 + 5.0), t, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 12.0, 14, Color(1, 1, 1, 0.65))
			return


# --- Files -----------------------------------------------------------------------------------------------------------

func _fill_tree() -> void:
	_tree.clear()
	var root := _tree.create_item()
	var want := _filter.text.strip_edges().to_lower() if _filter else ""
	for r in ROOTS:
		_add_dir(root, r, want)


func _add_dir(parent: TreeItem, dir: String, want: String) -> bool:
	var item := _tree.create_item(parent)
	item.set_text(0, dir.get_file() + "/")
	item.set_metadata(0, dir)
	item.collapsed = want == "" and dir != "res://scripts"
	var any := false
	var subs := DirAccess.get_directories_at(dir)
	for s in subs:
		if _add_dir(item, dir.path_join(s), want):
			any = true
	for f in DirAccess.get_files_at(dir):
		if not (f.ends_with(".gd") or f.ends_with("." + P.EXT)):
			continue
		if f.ends_with(".gd") and FileAccess.file_exists(dir.path_join(f.get_basename() + "." + P.EXT)):
			continue   # (a .cpc's own compiled .gd: the .cpc is listed)
		if want != "" and not f.to_lower().contains(want):
			continue
		var it := _tree.create_item(item)
		it.set_text(0, f)
		it.set_metadata(0, dir.path_join(f))
		if f.ends_with("." + P.EXT):
			it.set_custom_color(0, ACCENT)
		any = true
	if not any and want != "":
		item.free()
		return false
	return true


func _tree_open() -> void:
	var it := _tree.get_selected()
	if it == null:
		return
	var p := str(it.get_metadata(0))
	if p.ends_with(".gd") or p.ends_with("." + P.EXT):
		if p != path:
			guard(func(): open_file(p))


func open_file(p: String) -> void:
	var src := FileAccess.get_file_as_string(p)
	path = p
	if p.ends_with("." + P.EXT):
		_gd_old = ""
		_pt_old = src
		_code.text = src
		_say(p.get_file() + " - Proteas")
	else:
		var r: Dictionary = P.to_pt(src)
		_gd_old = src
		_pt_old = r["text"]
		_code.text = _pt_old
		var raw := int(r["raw"])
		_say("%s - shown in Proteas%s" % [p.get_file(), "" if raw == 0 else " (%d lines kept as GDScript: `...`)" % raw])
	_code.clear_undo_history()
	_code.set_v_scroll(0)
	_blocks = blocks_of(_code.text)
	_back.queue_redraw()
	for l in MorpheasDebug.breakpoints:
		if int(l) - 1 < _code.get_line_count():
			_code.set_line_as_breakpoint(int(l) - 1, false)
	MorpheasDebug.clear_breakpoints()
	dirty = false
	if _gd_btn.button_pressed:
		_refresh_gd()


## The GDScript of what's in the view now -> [text, error, line].
func gd_now() -> Array:
	if path.ends_with("." + P.EXT) or _gd_old == "":
		var r: Dictionary = P.to_gd(_code.text)
		return [r["text"], r["error"], int(r["line"])]
	var s: Dictionary = P.save_gd(_gd_old, _pt_old, _code.text)
	return [s["text"], s["error"], int(s["line"])]


func save() -> bool:
	if path == "":
		return false
	if not EditTarget.writable():
		_say("can't save here (an exported game)")
		return false
	var g := gd_now()
	if str(g[1]) != "":
		_say("not saved - line %d: %s" % [int(g[2]) + 1, g[1]])
		if int(g[2]) >= 0:
			_code.set_caret_line(int(g[2]))
		return false
	var gd_path := path
	if path.ends_with("." + P.EXT):
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			_say("couldn't write " + path)
			return false
		f.store_string(_code.text)
		f.close()
		gd_path = path.get_basename() + ".gd"
	var w := FileAccess.open(gd_path, FileAccess.WRITE)
	if w == null:
		_say("couldn't write " + gd_path)
		return false
	w.store_string(str(g[0]))
	w.close()
	if not path.ends_with("." + P.EXT):
		_gd_old = str(g[0])
		_pt_old = _code.text
	dirty = false
	var live: Node = get_node_or_null("/root/LiveLink")
	var said := "saved " + gd_path.get_file()
	if live and ResourceLoader.has_cached(gd_path):
		var r: Variant = live.call("reload", [gd_path])
		if r is Dictionary and str((r as Dictionary).get("error", "")) != "":
			said += " - reload: " + str(r["error"])
		else:
			said += " and reloaded into the game"
	_say(said)
	return true


func discard() -> void:
	dirty = false
	if path != "":
		open_file(path)


func guard(next: Callable) -> void:
	if not dirty:
		next.call()
		return
	UI.unsaved(self, "Proteas (" + path.get_file() + ")", func(): save(), discard, next)


func _new_dialog() -> void:
	var it := _tree.get_selected()
	var dir := "res://scripts/proteas/user"
	if it:
		var p := str(it.get_metadata(0))
		dir = p if not (p.ends_with(".gd") or p.ends_with("." + P.EXT)) else p.get_base_dir()
	var d := ConfirmationDialog.new()
	d.title = "A new Proteas script"
	var e := LineEdit.new()
	e.text = dir.path_join("my_script." + P.EXT)
	e.custom_minimum_size.x = 520
	d.add_child(e)
	add_child(d)
	d.confirmed.connect(func():
		var p := e.text.strip_edges()
		if not p.ends_with("." + P.EXT):
			p += "." + P.EXT
		DirAccess.make_dir_recursive_absolute(p.get_base_dir())
		if not FileAccess.file_exists(p):
			var f := FileAccess.open(p, FileAccess.WRITE)
			f.store_string("<extends: RefCounted>\n\"# What this script does.\"\n\n\n\"# Run (F5) calls this.\"\nrun [\n\tGame say: 'Hello from Proteas'.\n\t^Game credits ]\n")
			f.close()
			P.compile_cpc(p)
		_fill_tree()
		open_file(p)
		d.queue_free())
	d.canceled.connect(d.queue_free)
	d.popup_centered()
	e.grab_focus()


# --- GDScript view ---------------------------------------------------------------------------------------------------

func _toggle_gd() -> void:
	_showing_gd = _gd_btn.button_pressed
	_gd_view.visible = _showing_gd
	_code.visible = not _showing_gd
	if _showing_gd:
		_refresh_gd()
	_back.queue_redraw()


func _refresh_gd() -> void:
	var g := gd_now()
	var line := _code.get_first_visible_line()
	_gd_view.text = str(g[0]) if str(g[1]) == "" else "# doesn't compile - line %d: %s" % [int(g[2]) + 1, g[1]]
	_gd_view.set_line_as_first_visible(mini(line, maxi(0, _gd_view.get_line_count() - 1)))


# --- Running and debugging -------------------------------------------------------------------------------------------

## The view's code in a scratch file beside nothing: [path of a temporary .gd, error].
func _scratch() -> Array:
	var g := gd_now()
	if str(g[1]) != "":
		return ["", "line %d: %s" % [int(g[2]) + 1, g[1]]]
	var dir := "user://proteas_runs"
	DirAccess.make_dir_recursive_absolute(dir)
	var p := dir.path_join(path.get_file().get_basename() + ".gd")
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(str(g[0]))
	f.close()
	return [p, ""]


func run() -> void:
	var s := _scratch()
	if str(s[1]) != "":
		_print("doesn't compile: " + str(s[1]), Color(1, 0.45, 0.4))
		return
	var R: GDScript = load(RUN)
	_print("run %s" % path.get_file(), NeonTheme.TEXT_DIM)
	var v: Variant = R.run_file(str(s[0]))
	_print("=> " + _show(v))


func debug() -> void:
	if _task >= 0:
		return
	var s := _scratch()
	if str(s[1]) != "":
		_print("doesn't compile: " + str(s[1]), Color(1, 0.45, 0.4))
		return
	_sync_breakpoints()
	var R: GDScript = load(RUN)
	var r: Dictionary = R.debug_file(str(s[0]))
	if str(r["error"]) != "":
		_print(str(r["error"]), Color(1, 0.45, 0.4))
		return
	_task = int(r["task"])
	_box = r["box"]
	_print("debug %s" % path.get_file(), NeonTheme.TEXT_DIM)
	_dbg_btns[-1].disabled = false


func _sync_breakpoints() -> void:
	MorpheasDebug.clear_breakpoints()
	for l in _code.get_breakpointed_lines():
		MorpheasDebug.set_breakpoint(int(l) + 1, true)


func _resume(how: int) -> void:
	if _task < 0:
		return
	_code.set_line_as_executing(maxi(0, int(MorpheasDebug.at.get("line", 1)) - 1), false)
	MorpheasDebug.resume(how)


func stop_debug() -> void:
	if _task < 0:
		return
	var R: GDScript = load(RUN)
	R.debug_cancel(_task)
	_finish("stopped")


func _finish(why: String) -> void:
	for i in _code.get_line_count():
		if _code.is_line_executing(i):
			_code.set_line_as_executing(i, false)
	_task = -1
	for b: Button in _dbg_btns:
		b.disabled = true
	_print(why, NeonTheme.TEXT_DIM)


func _process(_delta: float) -> void:
	if _task < 0 or has_meta("talos_off"):
		return
	for o: Array in MorpheasDebug.drain():
		_print(str(o[1]), Color(1, 0.45, 0.4) if str(o[0]) == "error" else (Color(1, 0.8, 0.4) if str(o[0]) == "warning" else Color(1, 1, 1, 0.9)))
	if WorkerThreadPool.is_task_completed(_task):
		var R: GDScript = load(RUN)
		R.debug_done(_task)
		_finish("=> " + _show(_box.get("value")))
		return
	var stopped := MorpheasDebug.is_stopped()
	for i in 4:
		(_dbg_btns[i] as Button).disabled = not stopped
	if stopped and not has_meta("shown_stop"):
		set_meta("shown_stop", true)
		var at: Dictionary = MorpheasDebug.at
		var line := int(at.get("line", 1)) - 1
		_code.set_line_as_executing(line, true)
		_code.set_caret_line(line)
		_code.center_viewport_to_caret()
		_stack.clear()
		for f: Dictionary in at.get("frames", []):
			_stack.add_item("%s  line %d" % [f["fn"], int(f["line"])])
		if _stack.item_count > 0:
			_stack.select(0)
			_show_frame(0)
		_say("stopped at line %d (%s)" % [line + 1, at.get("reason", "")])
	elif not stopped and has_meta("shown_stop"):
		remove_meta("shown_stop")


func _show_frame(i: int) -> void:
	_locals.clear()
	var root := _locals.create_item()
	var frames: Array = MorpheasDebug.at.get("frames", [])
	if i < 0 or i >= frames.size():
		return
	var loc: Dictionary = frames[i]["locals"]
	for k in loc:
		var it := _locals.create_item(root)
		it.set_text(0, str(k))
		it.set_text(1, _show(loc[k]))


static func _show(v: Variant) -> String:
	var t := str(v)
	if v is String:
		t = "'" + t + "'"
	return t.substr(0, 400) + ("…" if t.length() > 400 else "")


# --- Keys ------------------------------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or has_meta("talos_off"):
		return
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	var handled := true
	if Keybinds.pressed(k, "talos_save"):
		save()
	elif Keybinds.pressed(k, "proteas_stop"):
		stop_debug()
	elif Keybinds.pressed(k, "proteas_debug"):
		debug()
	elif Keybinds.pressed(k, "proteas_run"):
		run()
	elif Keybinds.pressed(k, "proteas_continue"):
		_resume(MorpheasDebug.RUN)
	elif Keybinds.pressed(k, "proteas_step_over"):
		_resume(MorpheasDebug.STEP_OVER)
	elif Keybinds.pressed(k, "proteas_step_out"):
		_resume(MorpheasDebug.STEP_OUT)
	elif Keybinds.pressed(k, "proteas_step_into"):
		_resume(MorpheasDebug.STEP_INTO)
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()
