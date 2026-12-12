extends Control
## Talos > Proteas: the game's code in Proteas (scripts/proteas/ - the language; the Archive's Proteas book teaches it) in a
## System Browser like Pharo's (Calypso). Four panes along the top: Packages (the folders under res://scripts), Classes (the
## scripts of the folder - .cpc files, Proteas's own, shown in place of the .gd they compile to, in colour - with their inner
## classes under them; "Hierarchy" shows a script's superclasses and subclasses), Protocols (the sections the code names with
## `# --- Name ---` comment lines, "-- all --", and the declarations; "Class side" keeps the static methods) and Methods. Below
## them the source of what's picked: a method's lines (and the comment lines above it), or a class's definition (all of it
## but its methods). Save (Ctrl+S) splices the pane's text back into the file's whole Proteas text, writes the file (a .gd
## through save_gd, a .cpc and the .gd it compiles to) and reloads it into the running game. The toolbar: Senders and
## Implementors of the picked selector, References to the picked class, Find class / Find method, Browse hierarchy, New
## method, Remove method, the class's Comment, the Debugger. Results fill a list below the source; clicking one goes there.
## Searches read every .gd of res://scripts once (a worker; the texts kept, a saved file's dropped).
## GDScript (the button) shows what the file compiles to. Run (F5) calls the script's run / main on the main thread; Debug
## (Ctrl+F5) runs it on a worker through MorpheasDebug's hooks: breakpoints (click the gutter), Continue / Step over / Step
## into / Step out / Stop, the stack, each frame's locals and the prints in the Debugger column.
## No class_name (load by path: scenes/editor/proteas_editor.tscn).

const P := preload("res://scripts/proteas/proteas.gd")
const GD := preload("res://scripts/proteas/pt_gd.gd")
const RUN := "res://scripts/proteas/pt_run.gd"
const ACCENT := Color(1.0, 0.62, 0.08)
const ROOT := "res://scripts"
const ALL := "-- all --"
const UNSORTED := "as yet unclassified"
const P_VARS := "instance variables"
const P_CONSTS := "constants"
const P_SIGNALS := "signals"
const MAX_HITS := 600
const KEYWORDS := ["self", "super", "nil", "true", "false", "static", "const", "signal", "enum", "class", "subclass",
	"await", "not", "and", "or", "in", "is", "as", "pass", "break", "continue", "breakpoint", "ifTrue", "ifFalse",
	"whileTrue", "do", "match", "when", "new", "with", "thisContext", "preload", "load"]

var dirty := false
var path := ""            # the script open (a .cpc, or a .gd)
var _gd_old := ""         # (a .gd: its text as opened / saved - save_gd keeps its untouched lines)
var _pt_old := ""
var _pt_text := ""        # the whole file in Proteas as opened / saved (the pane's edits are not in it till Save)
var _model: Dictionary = {}   # the file's classes (model_of, from its GDScript)
var _cur: Dictionary = {}     # the class picked
var _cls_path: Array = []     # its inner-class names from the script's own class
var _proto := ALL
var _meth: Dictionary = {}    # the member picked ({} none)
var _segs: Array = []         # the pane's lines in the file: [[first, last]...] (0-based; an insertion: last = first - 1)
var _old_lines: Array = []    # the pane's text as shown
var _map: Array = []          # pane line -> file line
var _new_pending := false     # the pane shows a new method not in the file yet
var _pkg := ""
var _cls_pkg := ""
var _cls_hier := false
var _lock := false
var _bps := {}                # breakpoints: file line -> true
var _task := -1               # a debugged run's worker task (-1 none)
var _box := {}
var _showing_gd := false
var _src: Dictionary = {}     # every .gd's text (the searches)
var _idx: Dictionary = {}     # path -> {cn, ext} (the hierarchy)
var _inner: Dictionary = {}   # script path -> its inner classes' names
var _jt := -1                 # a search worker's task
var _jres: Variant = null
var _jdone := Callable()
var _jnext: Array = []

var _note: Label
var _pkg_tree: Tree
var _pkg_items := {}
var _cls_tree: Tree
var _proto_list: ItemList
var _meth_list: ItemList
var _hier_btn: Button
var _side_btn: Button
var _find: LineEdit
var _comment: TextEdit
var _comment_btn: Button
var _dbg_col: Control
var _dbg_btn: Button
var _code: CodeEdit
var _gd_view: CodeEdit
var _res_box: Control
var _res_title: Label
var _results: ItemList
var _stack: ItemList
var _locals: Tree
var _out: RichTextLabel
var _dbg_btns: Array = []
var _gd_btn: Button
var _new_btn: Button
var _rm_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_build()
	_fill_packages()
	var first := "res://scripts/proteas/pt_game.gd"
	if FileAccess.file_exists(first):
		open_file(first)


# --- The screen ------------------------------------------------------------------------------------------------------

func _build() -> void:
	var col := TalosNav.wrap(UI.modal(self, ACCENT, Vector2.ZERO, true), "proteas", func(id): TalosNav.go(get_tree(), id, guard))
	var hd: Array = TalosNav.header("PROTEAS", "", ACCENT)
	var header: HBoxContainer = hd[0]
	_note = hd[1]
	header.add_child(_btn("New", "add", "", "A new Proteas script (.cpc) - in the folder picked. It compiles to the\n.gd beside it, which the game runs.", _new_dialog))
	header.add_child(_btn("Save", "save", Keybinds.ref("talos_save"), "Splices the pane's text into the file and writes it - a .gd as GDScript (the lines you didn't touch kept as\nwritten), a .cpc as it is and compiled to its .gd - and reloads it into the running game.", save))
	_gd_btn = _btn("GDScript", "code", "", "Shows the GDScript this compiles to (read only) - again: back to Proteas.", _toggle_gd)
	_gd_btn.toggle_mode = true
	header.add_child(_gd_btn)
	header.add_child(_btn("Run", "play", Keybinds.ref("proteas_run"), "Calls the script's run (or main) on the main thread and shows what it returns.", run))
	header.add_child(_btn("Debug", "debug", Keybinds.ref("proteas_debug"), "Runs the script's run (or main) on a worker, stopping at the breakpoints (click the gutter\nbeside a line): the stack and its locals in the Debugger column.", debug))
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

	# the browser's toolbar
	var bar := HFlowContainer.new()
	bar.add_theme_constant_override("h_separation", 6)
	col.add_child(bar)
	bar.add_child(_btn("Senders", "forward", "", "Every line in the game's scripts that calls the picked method (or the name in the search field).", senders))
	bar.add_child(_btn("Implementors", "node", "", "Every script that defines the picked method (or the name in the search field).", implementors))
	bar.add_child(_btn("References", "back", "", "Every line that names the picked class - its class_name, or its path in a load / preload.", references))
	_find = LineEdit.new()
	_find.name = "Find"
	_find.placeholder_text = "Search"
	_find.custom_minimum_size.x = 200
	_find.tooltip_text = "A class or method name for Find class / Find method, Senders and Implementors (Enter finds a class)."
	_find.text_submitted.connect(func(_t): find_class())
	bar.add_child(_find)
	bar.add_child(_btn("Find class", "select", "", "The scripts whose file or class_name has the search field's text in it.", find_class))
	bar.add_child(_btn("Find method", "code", "", "Every method of the game's scripts with the search field's text in its name.", find_method))
	bar.add_child(_btn("Hierarchy", "library", "", "Lists the picked class's superclasses and the game's scripts that extend it.", browse_hierarchy))
	_new_btn = _btn("New method", "add", "", "A method template at the end of the class (or of the picked protocol's section) - Save puts it in the file.", new_method)
	bar.add_child(_new_btn)
	_rm_btn = _btn("Remove method", "delete", "", "Takes the picked method out of the file (asks first).", remove_method)
	bar.add_child(_rm_btn)
	_comment_btn = _btn("Comment", "docs", "", "Shows the class comment: the ## lines at the top of the script.", _toggle_comment)
	_comment_btn.toggle_mode = true
	bar.add_child(_comment_btn)
	_dbg_btn = _btn("Debugger", "debug", "", "Shows or hides the debugger column: the stack, the locals and what runs print.", _toggle_dbg)
	_dbg_btn.toggle_mode = true
	bar.add_child(_dbg_btn)

	var body := HSplitContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(body)
	var main := VSplitContainer.new()
	main.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_child(main)
	# the four panes
	var top := HBoxContainer.new()
	top.custom_minimum_size.y = 210
	top.add_theme_constant_override("separation", 8)
	main.add_child(top)
	_pkg_tree = _pane_tree(top, "Packages", "The folders under res://scripts. Pick one for its scripts.", 0.8)
	_pkg_tree.item_selected.connect(func():
		var it := _pkg_tree.get_selected()
		if it and not _lock:
			var d := str(it.get_metadata(0))
			_nav(func(): pick_package(d)))
	var chead := _pane_head(top, "Classes", 1.2)
	_hier_btn = UI.button("Hierarchy", func(): _fill_classes(), 14)
	_hier_btn.toggle_mode = true
	_hier_btn.focus_mode = FOCUS_NONE
	_hier_btn.tooltip_text = "Shows the picked class's superclasses (up to Object) and the game's scripts that extend it, in place of the folder's scripts."
	chead.add_child(_hier_btn)
	_cls_tree = chead.get_meta("tree")
	_cls_tree.tooltip_text = "The scripts of the picked folder (.cpc ones in colour), their inner classes under them: pick one for its protocols and methods."
	_cls_tree.item_selected.connect(func():
		var it := _cls_tree.get_selected()
		if it == null or _lock or not (it.get_metadata(0) is Dictionary):
			return
		var m: Dictionary = it.get_metadata(0)
		_nav(func(): pick_class(str(m["path"]), m["cls"])))
	var phead := _pane_head(top, "Protocols", 0.9, true)
	_side_btn = UI.button("Class side", func(): _side_changed(), 14)
	_side_btn.toggle_mode = true
	_side_btn.focus_mode = FOCUS_NONE
	_side_btn.tooltip_text = "Shows only the static methods (Pharo's class side) - off: the others."
	phead.add_child(_side_btn)
	_proto_list = phead.get_meta("list")
	_proto_list.tooltip_text = "The sections of the class (`# --- Name ---` comments): pick one for its methods; the declarations have theirs."
	_proto_list.item_selected.connect(func(i: int):
		if _lock:
			return
		var nm := _proto_list.get_item_text(i)
		_nav(func(): pick_protocol(nm)))
	var mhead := _pane_head(top, "Methods", 1.1, true)
	_meth_list = mhead.get_meta("list")
	_meth_list.tooltip_text = "The picked protocol's methods (or declarations): pick one to read and edit it."
	_meth_list.item_selected.connect(func(i: int):
		if _lock:
			return
		var nm := _meth_list.get_item_text(i)
		_nav(func(): pick_method(nm)))
	# the source and the results
	var low := VSplitContainer.new()
	low.size_flags_vertical = SIZE_EXPAND_FILL
	main.add_child(low)
	var src := VBoxContainer.new()
	src.size_flags_vertical = SIZE_EXPAND_FILL
	low.add_child(src)
	_comment = TextEdit.new()
	_comment.name = "Comment"
	_comment.editable = false
	_comment.visible = false
	_comment.custom_minimum_size.y = 90
	_comment.tooltip_text = "The class comment: the ## lines at the top of the script."
	_comment.add_theme_font_size_override("font_size", 15)
	src.add_child(_comment)
	var area := Control.new()
	area.name = "CodeArea"
	area.size_flags_vertical = SIZE_EXPAND_FILL
	area.custom_minimum_size.y = 180
	area.clip_contents = true
	src.add_child(area)
	_code = _make_code(false)
	_code.name = "Code"
	_code.text_changed.connect(_changed)
	_code.breakpoint_toggled.connect(_breakpoint_toggled)
	area.add_child(_code)
	_gd_view = _make_code(true)
	_gd_view.name = "GDScriptView"
	_gd_view.visible = false
	area.add_child(_gd_view)
	_res_box = VBoxContainer.new()
	_res_box.visible = false
	_res_box.custom_minimum_size.y = 130
	low.add_child(_res_box)
	_res_title = UI.label("Results", 15, NeonTheme.TEXT_DIM)
	_res_box.add_child(_res_title)
	_results = ItemList.new()
	_results.name = "Results"
	_results.size_flags_vertical = SIZE_EXPAND_FILL
	_results.tooltip_text = "The search's results: click one to go to its class and method."
	_results.item_selected.connect(func(i: int):
		var m: Variant = _results.get_item_metadata(i)
		if m is Array:
			_nav(func(): goto(str(m[0]), int(m[1]))))
	_res_box.add_child(_results)
	# the debugger
	_dbg_col = VBoxContainer.new()
	_dbg_col.custom_minimum_size.x = 340
	_dbg_col.visible = false
	body.add_child(_dbg_col)
	_dbg_col.add_child(UI.label("Stack", 15, NeonTheme.TEXT_DIM))
	_stack = ItemList.new()
	_stack.name = "Stack"
	_stack.custom_minimum_size.y = 140
	_stack.tooltip_text = "Where the debugged run stopped: the innermost call first. Click one to see its locals."
	_stack.item_selected.connect(_show_frame)
	_dbg_col.add_child(_stack)
	_dbg_col.add_child(UI.label("Locals", 15, NeonTheme.TEXT_DIM))
	_locals = Tree.new()
	_locals.name = "Locals"
	_locals.columns = 2
	_locals.hide_root = true
	_locals.tooltip_text = "The picked call's local variables and their values."
	_locals.size_flags_vertical = SIZE_EXPAND_FILL
	_dbg_col.add_child(_locals)
	_dbg_col.add_child(UI.label("Output", 15, NeonTheme.TEXT_DIM))
	_out = RichTextLabel.new()
	_out.name = "Output"
	_out.scroll_following = true
	_out.selection_enabled = true
	_out.size_flags_vertical = SIZE_EXPAND_FILL
	_out.tooltip_text = "What runs print and return, and their errors."
	_out.add_theme_font_override("normal_font", NeonTheme.code_font())
	_out.add_theme_font_size_override("normal_font_size", 14)
	_dbg_col.add_child(_out)


## A pane's head (its title and the buttons beside it) over its list: returns the head row (metas "list" / "tree").
func _pane_head(row: Control, title: String, ratio: float, as_list := false) -> HBoxContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.size_flags_stretch_ratio = ratio
	row.add_child(v)
	var h := HBoxContainer.new()
	h.add_child(UI.label(title, 15, NeonTheme.TEXT_DIM))
	var sp := Control.new()
	sp.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(sp)
	v.add_child(h)
	if as_list:
		var l := ItemList.new()
		l.name = title
		l.size_flags_vertical = SIZE_EXPAND_FILL
		l.allow_reselect = true
		v.add_child(l)
		h.set_meta("list", l)
	else:
		var t := Tree.new()
		t.name = title
		t.size_flags_vertical = SIZE_EXPAND_FILL
		t.hide_root = true
		v.add_child(t)
		h.set_meta("tree", t)
	return h


func _pane_tree(row: Control, title: String, tip: String, ratio: float) -> Tree:
	var t: Tree = _pane_head(row, title, ratio).get_meta("tree")
	t.tooltip_text = tip
	return t


func _make_code(read_only: bool) -> CodeEdit:
	var c := CodeEdit.new()
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	c.editable = not read_only
	c.tooltip_text = "The GDScript this compiles to (read only)." if read_only else "The picked method's (or class's) source in Proteas. Click the gutter beside a line for a breakpoint."
	c.gutters_draw_line_numbers = read_only
	c.gutters_draw_breakpoints_gutter = not read_only
	c.gutters_draw_executing_lines = not read_only
	c.indent_use_spaces = false
	c.auto_brace_completion_enabled = true
	c.add_theme_font_override("font", NeonTheme.code_font())
	c.add_theme_font_size_override("font_size", 15)
	c.syntax_highlighter = highlighter(read_only)
	if not read_only:
		# the file's real line numbers
		c.add_gutter()
		var g := c.get_gutter_count() - 1
		c.set_gutter_type(g, TextEdit.GUTTER_TYPE_CUSTOM)
		c.set_gutter_width(g, 58)
		c.set_gutter_custom_draw(g, func(line: int, _g: int, r: Rect2):
			c.draw_string(NeonTheme.code_font(), Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 5), str(_file_line(line) + 1),
				HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 6, 14, Color(1, 1, 1, 0.4)))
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


# --- The model: a script's classes, methods and sections --------------------------------------------------------------

## The classes of a GDScript text as the browser shows them: {n (the class's name, "" the script's own), cn (class_name),
## ext (extends), l0 / l1 (its lines, 0-based), comment, methods: [{n, k, l0, l1, static, sec}], decls: [{n, k, l0, l1, sec}],
## subs: [the inner classes the same way]}. A method's l0 includes the comment (and @annotation) lines directly above it.
static func model_of(gd: String) -> Dictionary:
	var lines := gd.replace("\r\n", "\n").split("\n")
	while lines.size() > 1 and lines[-1].strip_edges() == "":
		lines.remove_at(lines.size() - 1)
	var r: Dictionary = GD.parse(gd)
	var c := _class_of("", r["items"], 0, lines.size() - 1, lines, -1)
	for it: Dictionary in r["items"]:
		if it["k"] == "classname":
			c["cn"] = str(it["n"])
		elif it["k"] == "extends":
			c["ext"] = str(it["v"]) if it["v"] != null else '"%s"' % str(it.get("path", ""))
	return c


static func _is_sec(l: String) -> String:
	var s := l.strip_edges()
	if not s.begins_with("#"):
		return ""
	s = s.trim_prefix("#").strip_edges()
	if not s.begins_with("--"):
		return ""
	s = s.lstrip("-").strip_edges().rstrip("-").strip_edges()
	return s


static func _class_of(name: String, items: Array, l0: int, l1: int, lines: PackedStringArray, _prev: int) -> Dictionary:
	var c := {"n": name, "cn": "", "ext": "", "l0": l0, "l1": l1, "comment": "", "methods": [], "decls": [], "subs": []}
	var secs: Array = []
	for i in range(maxi(l0, 0), mini(l1 + 1, lines.size())):
		var t := _is_sec(lines[i])
		if t != "":
			secs.append([i, t])
	var end := l0 if name != "" else -1   # the last line taken by an earlier member
	for it: Dictionary in items:
		var k := str(it["k"])
		if not k in ["func", "var", "const", "signal", "enum", "class"]:
			continue
		var a: int = it.get("l0", -1)
		var b: int = it.get("l1", -1)
		if a < 0 or b < a:   # (the last statement of a file: the parser has no lines for it)
			a = end + 1
			while a <= l1 and lines[a].strip_edges() == "":
				a += 1
			b = l1
		b = mini(b, mini(l1, lines.size() - 1))
		while b > a and lines[b].strip_edges() == "":
			b -= 1   # (the parser's range runs on over the blank lines after it)
		var a0 := a
		while a - 1 > end and a - 1 >= 0 and _is_sec(lines[a - 1]) == "" and (lines[a - 1].strip_edges().begins_with("#") or lines[a - 1].strip_edges().begins_with("@")):
			a -= 1
		end = b
		var sec := UNSORTED
		for s: Array in secs:
			if int(s[0]) < a0:
				sec = str(s[1])
		if k == "class":
			var sub := _class_of(str(it["n"]), it.get("body", []), a, b, lines, end)
			sub["ext"] = str(it.get("ext", "")) if it.get("ext") != null else ""
			c["subs"].append(sub)
		elif k == "func":
			c["methods"].append({"n": str(it["n"]), "k": "func", "l0": a, "l1": b, "static": bool(it.get("static", false)), "sec": sec})
		else:
			c["decls"].append({"n": str(it["n"]) if str(it["n"]) != "" else k, "k": k, "l0": a, "l1": b, "sec": sec})
	# the class comment: the ## lines at the top (after extends / class_name / annotations)
	var cm: Array = []
	for i in range(l0 + 1 if name != "" else 0, mini(l1 + 1, lines.size())):
		var s := lines[i].strip_edges()
		if s.begins_with("##"):
			cm.append(s.trim_prefix("##").strip_edges())
		elif s == "" or s.begins_with("@") or s.begins_with("extends") or s.begins_with("class_name"):
			if not cm.is_empty() and s == "":
				break
		else:
			break
	c["comment"] = "\n".join(cm)
	return c


## The lines of a class's definition: its range minus its methods and inner classes - as [[first, last]...].
static func definition_segs(c: Dictionary, lines: PackedStringArray) -> Array:
	var a := int(c["l0"])
	var b := mini(int(c["l1"]), lines.size() - 1)
	var skip := {}
	for m: Dictionary in c["methods"]:
		for i in range(int(m["l0"]), int(m["l1"]) + 1):
			skip[i] = true
	for s: Dictionary in c["subs"]:
		for i in range(int(s["l0"]), int(s["l1"]) + 1):
			skip[i] = true
	var out: Array = []
	var run := -1
	var live := false
	for i in range(a, b + 2):
		if i <= b and not skip.has(i):
			if run < 0:
				run = i
				live = false
			if lines[i].strip_edges() != "":
				live = true
		elif run >= 0:
			if live:
				out.append([run, i - 1])
			run = -1
	return out


## `text` with the lines `old` (shown from the file's segments `segs`) replaced by `new`: {text, error}. Only the changed
## middle is replaced, and it must lie in one segment; the line count may change.
static func splice(text: String, segs: Array, old: Array, new: Array) -> Dictionary:
	var ls := text.split("\n")
	var pre := 0
	while pre < old.size() and pre < new.size() and old[pre] == new[pre]:
		pre += 1
	var suf := 0
	while suf < old.size() - pre and suf < new.size() - pre and old[old.size() - 1 - suf] == new[new.size() - 1 - suf]:
		suf += 1
	var o_end := old.size() - suf
	if segs.is_empty():
		return {"text": text, "error": "nothing picked to put it in"}
	var off := 0
	var hit := segs.size() - 1
	var hit_off := 0
	for i in segs.size():
		var n := int(segs[i][1]) - int(segs[i][0]) + 1
		if pre < off + n:
			hit = i
			hit_off = off
			break
		off += n
		hit_off = off
	var seg_n := int(segs[hit][1]) - int(segs[hit][0]) + 1
	if o_end > hit_off + seg_n:
		return {"text": text, "error": "the edit spans two parts of the class - edit them one at a time"}
	var start := int(segs[hit][0]) + (pre - hit_off)
	var out := Array(ls.slice(0, start))
	out.append_array(new.slice(pre, new.size() - suf))
	out.append_array(Array(ls.slice(start + (o_end - pre))))
	return {"text": "\n".join(PackedStringArray(out)), "error": ""}


func _lines() -> PackedStringArray:
	return _pt_text.split("\n")


func _file_line(pane_line: int) -> int:
	if _map.is_empty():
		return pane_line
	if pane_line < _map.size():
		return int(_map[pane_line])
	return int(_map[-1]) + (pane_line - _map.size() + 1)


func _pane_line(file_line: int) -> int:
	var i := _map.find(file_line)
	return i


# --- Packages and classes --------------------------------------------------------------------------------------------

func _fill_packages() -> void:
	_pkg_tree.clear()
	_pkg_items.clear()
	var root := _pkg_tree.create_item()
	_add_dir(root, ROOT, 0)


func _add_dir(parent: TreeItem, dir: String, depth: int) -> void:
	var item := _pkg_tree.create_item(parent)
	item.set_text(0, dir.get_file())
	item.set_metadata(0, dir)
	item.collapsed = depth > 0
	_pkg_items[dir] = item
	var subs := Array(DirAccess.get_directories_at(dir))
	subs.sort()
	for s in subs:
		_add_dir(item, dir.path_join(s), depth + 1)


## The scripts of a folder as the browser lists them: .cpc files in place of their compiled .gd.
static func scripts_in(dir: String) -> Array:
	var out: Array = []
	var files := Array(DirAccess.get_files_at(dir))
	files.sort()
	for f: String in files:
		if f.ends_with("." + P.EXT):
			out.append(dir.path_join(f))
		elif f.ends_with(".gd") and not FileAccess.file_exists(dir.path_join(f.get_basename() + "." + P.EXT)):
			out.append(dir.path_join(f))
	return out


func _fill_classes() -> void:
	_cls_pkg = _pkg
	_cls_hier = _hier_btn.button_pressed
	_cls_tree.clear()
	var root := _cls_tree.create_item()
	if _cls_hier:
		if path == "":
			return
		_job(func(): load_sources(), func(_r): _fill_hier(root))
		_say("reading the scripts for the hierarchy")
		return
	var missing: Array = []
	for p: String in scripts_in(_pkg):
		var it := _class_item(root, p, [])
		if p == path and not _model.is_empty():
			_inner[p] = _model["subs"].map(func(s): return s["n"])
		if _inner.has(p):
			for n in _inner[p]:
				_class_item(it, p, [n])
		else:
			missing.append(p)
	if not missing.is_empty():
		var pkg := _pkg
		_job(func(): return _read_inner(missing), func(r):
			if pkg != _pkg or _cls_hier:
				return
			for p in r:
				_inner[p] = r[p]
			_lock = true
			var it := _cls_tree.get_root().get_first_child()
			while it:
				var m: Dictionary = it.get_metadata(0)
				if r.has(m["path"]) and it.get_child_count() == 0:
					for n in r[m["path"]]:
						_class_item(it, m["path"], [n])
				it = it.get_next()
			_lock = false)


func _class_item(parent: TreeItem, p: String, cls: Array) -> TreeItem:
	var it := _cls_tree.create_item(parent)
	it.set_text(0, p.get_file().get_basename() if cls.is_empty() else str(cls[-1]))
	it.set_metadata(0, {"path": p, "cls": cls})
	if p.ends_with("." + P.EXT):
		it.set_custom_color(0, ACCENT)
	return it


## (worker) The inner classes' names of each script: {path: [names]} - one read of each, lines starting `class `.
func _read_inner(paths: Array) -> Dictionary:
	var out := {}
	for p: String in paths:
		var names: Array = []
		var gd := p if p.ends_with(".gd") else p.get_basename() + ".gd"
		var t := FileAccess.get_file_as_string(gd)
		var at := t.find("\nclass ")
		while at >= 0:
			var nm := t.substr(at + 7, 80).get_slice(":", 0).get_slice(" ", 0).strip_edges()
			if nm != "":
				names.append(nm)
			at = t.find("\nclass ", at + 7)
		out[p] = names
	return out


func _select_class_item() -> void:
	var it := _cls_tree.get_root().get_first_child() if _cls_tree.get_root() else null
	var want: String = _cls_path[0] if not _cls_path.is_empty() else ""
	var found: TreeItem = null
	var stack: Array = []
	if it:
		stack.append(it)
	while not stack.is_empty():
		var x: TreeItem = stack.pop_back()
		var nxt := x.get_next()
		if nxt:
			stack.append(nxt)
		var m: Variant = x.get_metadata(0)
		if m is Dictionary and str(m["path"]) == path and ((m["cls"] as Array).is_empty() == (want == "") and (want == "" or (m["cls"] as Array)[-1] == want)):
			found = x
			break
		var ch := x.get_first_child()
		if ch:
			stack.append(ch)
	if found:
		found.select(0)
		var par := found.get_parent()
		while par:
			par.collapsed = false
			par = par.get_parent()


func pick_package(dir: String) -> void:
	_pkg = dir
	_refresh_panes()


func pick_class(p: String, cls := []) -> void:
	if p != path:
		open_file(p)
	_cls_path = cls
	_cur = _class_by_path(cls)
	_proto = ALL
	_meth = {}
	_show_definition()
	_refresh_panes()


func _class_by_path(cls: Array) -> Dictionary:
	var c := _model
	for n in cls:
		var nxt := {}
		for s: Dictionary in c.get("subs", []):
			if s["n"] == n:
				nxt = s
		if nxt.is_empty():
			break
		c = nxt
	return c


func pick_protocol(name: String) -> void:
	_proto = name
	_meth = {}
	_clear_pane()
	_refresh_panes()


func pick_method(name: String) -> void:
	var all: Array = _members() + (_cur["methods"] as Array) + (_cur["decls"] as Array)
	for m: Dictionary in all:
		if m["n"] == name:
			_meth = m
			if m["k"] == "func":
				_side_btn.set_pressed_no_signal(bool(m["static"]))
			_show_range(int(m["l0"]), int(m["l1"]))
			_refresh_panes()
			return


func _side_changed() -> void:
	_nav(func():
		_proto = ALL
		_meth = {}
		_clear_pane()
		_refresh_panes())


func _members() -> Array:
	if _cur.is_empty():
		return []
	var out: Array = []
	var class_side := _side_btn.button_pressed
	match _proto:
		P_VARS:
			return (_cur["decls"] as Array).filter(func(d): return d["k"] == "var")
		P_CONSTS:
			return (_cur["decls"] as Array).filter(func(d): return d["k"] in ["const", "enum"])
		P_SIGNALS:
			return (_cur["decls"] as Array).filter(func(d): return d["k"] == "signal")
	for m: Dictionary in _cur["methods"]:
		if bool(m["static"]) == class_side and (_proto == ALL or m["sec"] == _proto):
			out.append(m)
	return out


func _protocols() -> Array:
	var out := [ALL]
	if _cur.is_empty():
		return out
	var class_side := _side_btn.button_pressed
	for m: Dictionary in _cur["methods"]:
		if bool(m["static"]) == class_side and not m["sec"] in out:
			out.append(m["sec"])
	if not class_side:
		for d: Dictionary in _cur["decls"]:
			var p: String = P_VARS if d["k"] == "var" else (P_SIGNALS if d["k"] == "signal" else P_CONSTS)
			if not p in out:
				out.append(p)
	return out


func _refresh_panes() -> void:
	_lock = true
	var it: TreeItem = _pkg_items.get(_pkg)
	if it:
		it.select(0)
		var par := it.get_parent()
		while par:
			par.collapsed = false
			par = par.get_parent()
	if _cls_pkg != _pkg or _cls_hier != _hier_btn.button_pressed or _cls_tree.get_root() == null:
		_fill_classes()
	_select_class_item()
	_proto_list.clear()
	var protos := _protocols()
	if not _proto in protos:
		_proto = ALL
	for p in protos:
		_proto_list.add_item(str(p))
	_proto_list.select(protos.find(_proto))
	_meth_list.clear()
	var sel := -1
	for m: Dictionary in _members():
		_meth_list.add_item(str(m["n"]))
		if not _meth.is_empty() and m["n"] == _meth["n"] and m["l0"] == _meth["l0"]:
			sel = _meth_list.item_count - 1
	if sel >= 0:
		_meth_list.select(sel)
	_comment.text = str(_cur.get("comment", ""))
	_new_btn.disabled = path == ""
	_rm_btn.disabled = _meth.is_empty() or _meth.get("k", "") != "func"
	_lock = false


## Navigates (`next`) - after asking what to do with the pane's unsaved edits.
func _nav(next: Callable) -> void:
	if dirty and not _lock:
		_refresh_panes()   # (the picks back where they were)
		guard(next)
	else:
		next.call()


# --- The source pane -------------------------------------------------------------------------------------------------

func _show_range(a: int, b: int) -> void:
	_show([[a, b]])


func _show_definition() -> void:
	_show(definition_segs(_cur, _lines()) if not _cur.is_empty() else [])


func _clear_pane() -> void:
	_show([])


func _show(segs: Array, extra: Array = []) -> void:
	var ls := _lines()
	var lines: Array = []
	_map = []
	for s in segs:
		for i in range(int(s[0]), int(s[1]) + 1):
			if i < ls.size():
				lines.append(ls[i])
				_map.append(i)
	if segs.is_empty():
		_map = []
	_segs = segs
	_old_lines = lines.duplicate()
	if not extra.is_empty():
		lines = extra
		_map = []
		_old_lines = []
	_new_pending = not extra.is_empty()
	_lock = true
	_code.text = "\n".join(PackedStringArray(lines))
	_code.clear_undo_history()
	_code.set_v_scroll(0)
	_code.set_caret_line(0)
	for i in _code.get_line_count():
		_code.set_line_as_breakpoint(i, _bps.has(_file_line(i)))
	_lock = false
	dirty = not extra.is_empty()
	if _gd_btn.button_pressed:
		_refresh_gd()
	_code.queue_redraw()


## The pane's lines.
func pane_text() -> String:
	return _code.text


func _changed() -> void:
	if _lock:
		return
	dirty = true
	if _gd_btn and _gd_btn.button_pressed:
		_refresh_gd()


## The whole file in Proteas with the pane's edits spliced in.
func _whole_text() -> String:
	if not dirty or _segs.is_empty():
		return _pt_text
	var new: Array = Array(_code.text.split("\n"))
	if _new_pending:
		new = ["", ""] + new
	var r: Dictionary = splice(_pt_text, _segs, _old_lines, new)
	if str(r["error"]) != "":
		_say(str(r["error"]))
		return _pt_text
	return str(r["text"])


## Goes to a line of a script (0-based, in its GDScript - the same as in Proteas): its class, its method.
func goto(p: String, line: int) -> void:
	var shown := p
	if p.ends_with(".gd") and FileAccess.file_exists(p.get_basename() + "." + P.EXT):
		shown = p.get_basename() + "." + P.EXT
	if shown != path:
		open_file(shown)
	_select_at(line)


func _select_at(fl: int) -> void:
	var c := _model
	var names: Array = []
	while true:
		var nxt := {}
		for s: Dictionary in c.get("subs", []):
			if int(s["l0"]) <= fl and fl <= int(s["l1"]):
				nxt = s
		if nxt.is_empty():
			break
		c = nxt
		names.append(c["n"])
	_cls_path = names
	_cur = c
	_proto = ALL
	_meth = {}
	for m: Dictionary in c["methods"]:
		if int(m["l0"]) <= fl and fl <= int(m["l1"]):
			_meth = m
			_side_btn.set_pressed_no_signal(bool(m["static"]))
	if _meth.is_empty():
		for d: Dictionary in c["decls"]:
			if int(d["l0"]) <= fl and fl <= int(d["l1"]):
				_meth = d
				_proto = P_VARS if d["k"] == "var" else (P_SIGNALS if d["k"] == "signal" else P_CONSTS)
	if _meth.is_empty():
		_show_definition()
	else:
		_show_range(int(_meth["l0"]), int(_meth["l1"]))
	_refresh_panes()


func _breakpoint_toggled(l: int) -> void:
	if _lock:
		return
	var fl := _file_line(l)
	if _code.is_line_breakpointed(l):
		_bps[fl] = true
	else:
		_bps.erase(fl)
	_sync_breakpoints()


# --- Files -----------------------------------------------------------------------------------------------------------

## Opens a script (a .gd, or a .cpc) in the browser: its class, nothing picked in it yet.
func open_file(p: String) -> void:
	var src := FileAccess.get_file_as_string(p)
	path = p
	var gd := src
	if p.ends_with("." + P.EXT):
		_gd_old = ""
		_pt_old = src
		var g: Dictionary = P.to_gd(src)
		gd = str(g["text"]) if str(g["error"]) == "" else FileAccess.get_file_as_string(p.get_basename() + ".gd")
		_say(p.get_file() + " - Proteas")
	else:
		var r: Dictionary = P.to_pt(src)
		_gd_old = src
		_pt_old = r["text"]
		var raw := int(r["raw"])
		_say("%s - shown in Proteas%s" % [p.get_file(), "" if raw == 0 else " (%d lines kept as GDScript: `...`)" % raw])
	_pt_text = _pt_old
	_model = model_of(gd)
	_cur = _model
	_cls_path = []
	_proto = ALL
	_meth = {}
	_pkg = p.get_base_dir()
	_bps.clear()
	for l in MorpheasDebug.breakpoints:
		_bps[int(l) - 1] = true
	MorpheasDebug.clear_breakpoints()
	dirty = false
	_show_definition()
	_refresh_panes()


## The GDScript of what's in the view now (the pane's edits in) -> [text, error, line].
func gd_now() -> Array:
	return _gd_of(_whole_text())


func _gd_of(whole: String) -> Array:
	if path.ends_with("." + P.EXT) or _gd_old == "":
		var r: Dictionary = P.to_gd(whole)
		return [r["text"], r["error"], int(r["line"])]
	var s: Dictionary = P.save_gd(_gd_old, _pt_old, whole)
	return [s["text"], s["error"], int(s["line"])]


func save() -> bool:
	if path == "":
		return false
	var keep := int(_segs[0][0]) + (2 if _new_pending else 0) if not _segs.is_empty() else 0
	var ok := _save_text(_whole_text())
	if ok:
		goto(path, keep)
	return ok


## Writes `whole` (the file's whole Proteas text) as the script.
func _save_text(whole: String) -> bool:
	if path == "":
		return false
	if not EditTarget.writable():
		_say("can't save here (an exported game)")
		return false
	var g := _gd_of(whole)
	if str(g[1]) != "":
		_say("not saved - line %d: %s" % [int(g[2]) + 1, g[1]])
		var pl := _pane_line(int(g[2]))
		if pl >= 0:
			_code.set_caret_line(pl)
		return false
	var gd_path := path
	if path.ends_with("." + P.EXT):
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			_say("couldn't write " + path)
			return false
		f.store_string(whole)
		f.close()
		var c: Dictionary = P.compile_cpc(path)
		if str(c.get("error", "")) != "":
			_say("compiled with an error: " + str(c["error"]))
			return false
		gd_path = str(c.get("gd_path", path.get_basename() + ".gd"))
	else:
		var w := FileAccess.open(gd_path, FileAccess.WRITE)
		if w == null:
			_say("couldn't write " + gd_path)
			return false
		w.store_string(str(g[0]))
		w.close()
	_src.erase(gd_path)
	_idx.erase(gd_path)
	_inner.erase(path)
	dirty = false
	var live: Node = get_node_or_null("/root/LiveLink")
	var said := "saved " + gd_path.get_file()
	if live and ResourceLoader.has_cached(gd_path):
		var r: Variant = live.call("reload", [gd_path])
		if r is Dictionary and str((r as Dictionary).get("error", "")) != "":
			said += " - reload: " + str(r["error"])
		else:
			said += " and reloaded into the game"
	open_file(path)
	_say(said)
	return true


func discard() -> void:
	dirty = false
	_new_pending = false
	if path == "":
		return
	if _meth.is_empty():
		_show_definition()
	else:
		_show_range(int(_meth["l0"]), int(_meth["l1"]))


func guard(next: Callable) -> void:
	if not dirty:
		next.call()
		return
	UI.unsaved(self, "Proteas (" + path.get_file() + ")", func(): save(), discard, next)


func _new_dialog() -> void:
	var dir := _pkg if _pkg != "" else "res://scripts/proteas/user"
	var d := ConfirmationDialog.new()
	d.title = "A new Proteas script"
	var e := LineEdit.new()
	e.text = dir.path_join("my_script." + P.EXT)
	e.tooltip_text = "Where the new script goes (res:// path, ending in .cpc)."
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
			f.store_string(_template("extends RefCounted\n\n## What this script does.\n\n\n## Run (F5) calls this.\nfunc run():\n\treturn 42\n"))
			f.close()
			P.compile_cpc(p)
		_fill_packages()
		_cls_pkg = ""
		open_file(p)
		d.queue_free())
	d.canceled.connect(d.queue_free)
	d.popup_centered()
	e.grab_focus()


## GDScript as Proteas (the language as it's now): a template's text.
func _template(gd: String) -> String:
	var r: Dictionary = P.to_pt(gd)
	return str(r["text"]) if str(r["error"]) == "" else gd


# --- Methods: new, remove --------------------------------------------------------------------------------------------

func new_method() -> void:
	if path == "" or _cur.is_empty():
		return
	_nav(func():
		var at := int(_cur["l1"]) + 1
		var sec_last := -1
		for m: Dictionary in _cur["methods"]:
			if _proto != ALL and m["sec"] == _proto and bool(m["static"]) == _side_btn.button_pressed:
				sec_last = maxi(sec_last, int(m["l1"]))
		if sec_last >= 0:
			at = sec_last + 1
		var gd := ("static " if _side_btn.button_pressed else "") + "func new_method():\n\tpass\n"
		var tpl := Array(_template(gd).rstrip("\n").split("\n"))
		if str(_cur["n"]) != "":
			tpl = tpl.map(func(l): return "\t" + l if l != "" else l)
		_meth = {}
		_show([[at, at - 1]], tpl)
		_refresh_panes()
		_say("a new method: write it, then Save"))


func remove_method() -> void:
	if _meth.is_empty() or _meth.get("k", "") != "func":
		return
	var m := _meth
	var d := ConfirmationDialog.new()
	d.title = "Remove method"
	d.dialog_text = "Remove %s from %s?" % [m["n"], path.get_file()]
	add_child(d)
	d.confirmed.connect(func():
		_remove(m)
		d.queue_free())
	d.canceled.connect(d.queue_free)
	d.popup_centered()


func _remove(m: Dictionary) -> void:
	var ls := Array(_lines())
	var a := int(m["l0"])
	var b := int(m["l1"])
	while b + 1 < ls.size() and str(ls[b + 1]).strip_edges() == "" and a > 0 and str(ls[a - 1]).strip_edges() == "":
		b += 1   # (one gap of blank lines, not two)
	ls = ls.slice(0, a) + ls.slice(b + 1)
	dirty = false
	var cur_path := _cls_path.duplicate()
	if _save_text("\n".join(PackedStringArray(ls))):
		pick_class(path, cur_path)


# --- Searches --------------------------------------------------------------------------------------------------------

## Reads every .gd of res://scripts that isn't in the cache yet (a worker's job; a saved file is dropped from it).
func load_sources() -> void:
	var files: Array = []
	_gd_files(ROOT, files)
	for p: String in files:
		if _src.has(p):
			continue
		var t := FileAccess.get_file_as_string(p)
		_src[p] = t
		var cn := ""
		var ext := ""
		var n := 0
		for l in t.split("\n"):
			if l.begins_with("class_name "):
				cn = l.get_slice(" ", 1).strip_edges()
			elif l.begins_with("extends "):
				ext = l.substr(8).strip_edges()
			n += 1
			if n > 40 or l.begins_with("func "):
				break
		_idx[p] = {"cn": cn, "ext": ext}


static func _gd_files(d: String, out: Array) -> void:
	for f in DirAccess.get_files_at(d):
		if f.ends_with(".gd"):
			out.append(d.path_join(f))
	for s in DirAccess.get_directories_at(d):
		_gd_files(d.path_join(s), out)


static func _ident(c: String) -> bool:
	return c != "" and (c == "_" or (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or (c >= "0" and c <= "9"))


static func _has_word(l: String, w: String) -> bool:
	var at := l.find(w)
	while at >= 0:
		var before := l[at - 1] if at > 0 else ""
		var after := l[at + w.length()] if at + w.length() < l.length() else ""
		if not _ident(before) and not _ident(after):
			return true
		at = l.find(w, at + 1)
	return false


## [[path, line (0-based), the line]...]: every line that calls `name` - `.name(` or a bare `name(` (not its `func`).
func senders_of(name: String) -> Array:
	var out: Array = []
	var key := name + "("
	for p: String in _src:
		var t: String = _src[p]
		if not t.contains(key):
			continue
		var ls := t.split("\n")
		for i in ls.size():
			var l := ls[i]
			var at := l.find(key)
			while at >= 0:
				if (at == 0 or not _ident(l[at - 1])) and not l.substr(0, at).strip_edges().ends_with("func") and not l.strip_edges().begins_with("#"):
					out.append([p, i, l.strip_edges()])
					break
				at = l.find(key, at + 1)
			if out.size() >= MAX_HITS:
				return out
	return out


## Every `func name(` of the scripts.
func implementors_of(name: String) -> Array:
	var out: Array = []
	var key := "func " + name + "("
	for p: String in _src:
		var t: String = _src[p]
		if not t.contains(key):
			continue
		var ls := t.split("\n")
		for i in ls.size():
			var s := ls[i].strip_edges()
			if s.begins_with(key) or s.begins_with("static " + key):
				out.append([p, i, s])
	return out


## The lines naming a class: its class_name as a word, or its script's path.
func references_to(class_name_: String, gd_path: String) -> Array:
	var out: Array = []
	for p: String in _src:
		var t: String = _src[p]
		var by_path := gd_path != "" and t.contains(gd_path)
		if not by_path and (class_name_ == "" or not t.contains(class_name_)):
			continue
		var ls := t.split("\n")
		for i in ls.size():
			var l := ls[i]
			if l.begins_with("class_name ") or l.strip_edges().begins_with("#"):
				continue
			if (gd_path != "" and l.contains(gd_path)) or (class_name_ != "" and _has_word(l, class_name_)):
				out.append([p, i, l.strip_edges()])
				if out.size() >= MAX_HITS:
					return out
	return out


## Every method whose name has `text` in it.
func methods_named(text: String) -> Array:
	var out: Array = []
	var want: String = text.to_lower()
	for p: String in _src:
		var t: String = _src[p]
		if not t.to_lower().contains(want):
			continue
		var ls := t.split("\n")
		for i in ls.size():
			var s := ls[i].strip_edges()
			if s.begins_with("static func "):
				s = s.substr(7)
			if s.begins_with("func ") and s.get_slice("(", 0).substr(5).to_lower().contains(want):
				out.append([p, i, s])
				if out.size() >= MAX_HITS:
					return out
	return out


## The scripts whose file name or class_name has `text` in it (the line 0 of each).
func classes_named(text: String) -> Array:
	var out: Array = []
	var want: String = text.to_lower()
	for p: String in _src:
		if p.get_file().get_basename().to_lower().contains(want) or str(_idx.get(p, {}).get("cn", "")).to_lower().contains(want):
			out.append([p, 0, "%s %s" % [str(_idx.get(p, {}).get("cn", "")), "extends " + str(_idx.get(p, {}).get("ext", ""))]])
	return out


func _selector() -> String:
	var t := _find.text.strip_edges()
	if not _meth.is_empty() and _meth.get("k", "") == "func":
		return str(_meth["n"])
	return t


func senders() -> void:
	var s := _selector()
	if s != "":
		_search("Senders of " + s, func(): load_sources(); return senders_of(s))


func implementors() -> void:
	var s := _selector()
	if s != "":
		_search("Implementors of " + s, func(): load_sources(); return implementors_of(s))


func references() -> void:
	var cn := str(_model.get("cn", ""))
	if not _cls_path.is_empty():
		cn = str(_cls_path[-1])
	var gd := path if path.ends_with(".gd") else path.get_basename() + ".gd"
	if path == "":
		return
	_search("References to " + (cn if cn != "" else path.get_file()), func(): load_sources(); return references_to(cn, gd))


func find_class() -> void:
	var t := _find.text.strip_edges()
	if t != "":
		_search("Classes named " + t, func(): load_sources(); return classes_named(t))


func find_method() -> void:
	var t := _find.text.strip_edges()
	if t != "":
		_search("Methods named " + t, func(): load_sources(); return methods_named(t))


func browse_hierarchy() -> void:
	if path == "":
		return
	_search("Hierarchy of " + path.get_file(), func(): load_sources(); return hierarchy_hits(path))


func _search(title: String, job: Callable) -> void:
	_say("searching...")
	_job(job, func(r):
		_show_results(title, r))


func _show_results(title: String, hits: Array) -> void:
	_res_box.visible = true
	_res_title.text = "%s - %d" % [title, hits.size()]
	_results.clear()
	for h: Array in hits:
		var shown := str(h[0]).trim_prefix(ROOT + "/")
		_results.add_item("%s:%d  %s" % [shown, int(h[1]) + 1, str(h[2]).left(160)])
		_results.set_item_metadata(_results.item_count - 1, [h[0], h[1]])
	_say("%s: %d" % [title, hits.size()])


# --- The hierarchy ---------------------------------------------------------------------------------------------------

func _resolve(ext: String) -> String:
	if ext.begins_with("\""):
		return ext.trim_prefix("\"").get_slice("\"", 0)
	var n := ext.get_slice(".", 0).strip_edges()
	for p: String in _idx:
		if str(_idx[p]["cn"]) == n:
			return p
	return ""


## {chain: [[label, path]...] from the root class down to the script (ending with it), subs: [[label, path]...]}: the
## superclasses through the game's scripts and Godot's classes (ClassDB), the scripts that extend it.
func hierarchy_of(p: String) -> Dictionary:
	var gd := p if p.ends_with(".gd") else p.get_basename() + ".gd"
	var chain: Array = [[_label_of(gd), gd]]
	var cur := gd
	var guard_n := 0
	while guard_n < 40:
		guard_n += 1
		var ext := str(_idx.get(cur, {}).get("ext", "")).get_slice(":", 0).strip_edges()
		if ext == "":
			ext = "RefCounted"
		var up := _resolve(ext)
		if up != "":
			chain.push_front([_label_of(up), up])
			cur = up
			continue
		var b := ext.get_slice(".", 0)
		while b != "":
			chain.push_front([b, ""])
			b = ClassDB.get_parent_class(b) if ClassDB.class_exists(b) else ""
		break
	var subs: Array = []
	for q: String in _idx:
		if q != gd and _resolve(str(_idx[q]["ext"]).get_slice(":", 0).strip_edges()) == gd:
			subs.append([_label_of(q), q])
	subs.sort()
	return {"chain": chain, "subs": subs}


func _label_of(gd: String) -> String:
	var cn := str(_idx.get(gd, {}).get("cn", ""))
	return cn if cn != "" else gd.get_file().get_basename()


func hierarchy_hits(p: String) -> Array:
	var h := hierarchy_of(p)
	var out: Array = []
	for c: Array in h["chain"]:
		if str(c[1]) != "":
			out.append([c[1], 0, "superclass " + str(c[0]) if c[1] != (p if p.ends_with(".gd") else p.get_basename() + ".gd") else "this class"])
	for s: Array in h["subs"]:
		out.append([s[1], 0, "subclass " + str(s[0])])
	return out


func _fill_hier(root: TreeItem) -> void:
	if _cls_tree.get_root() != root or path == "":
		return
	var h := hierarchy_of(path)
	var at := root
	var gd := path if path.ends_with(".gd") else path.get_basename() + ".gd"
	_lock = true
	for c: Array in h["chain"]:
		var it := _cls_tree.create_item(at)
		it.set_text(0, str(c[0]))
		if str(c[1]) != "":
			var shown := str(c[1]).get_basename() + "." + P.EXT if FileAccess.file_exists(str(c[1]).get_basename() + "." + P.EXT) else str(c[1])
			it.set_metadata(0, {"path": shown, "cls": []})
			if c[1] == gd:
				it.select(0)
		at = it
	for s: Array in h["subs"]:
		var it2 := _cls_tree.create_item(at)
		it2.set_text(0, str(s[0]))
		var sp := str(s[1])
		it2.set_metadata(0, {"path": sp.get_basename() + "." + P.EXT if FileAccess.file_exists(sp.get_basename() + "." + P.EXT) else sp, "cls": []})
	_lock = false
	_say("%d superclasses, %d subclasses" % [h["chain"].size() - 1, h["subs"].size()])


# --- A worker for the searches ---------------------------------------------------------------------------------------

func _job(work: Callable, done: Callable) -> void:
	if _jt >= 0:
		_jnext = [work, done]
		return
	_jdone = done
	_jres = null
	_jt = WorkerThreadPool.add_task(func(): _jres = work.call())


func _poll_job() -> void:
	if _jt >= 0 and WorkerThreadPool.is_task_completed(_jt):
		WorkerThreadPool.wait_for_task_completion(_jt)
		_jt = -1
		var r: Variant = _jres
		_jres = null
		var d := _jdone
		_jdone = Callable()
		if d.is_valid():
			d.call(r)
		if not _jnext.is_empty():
			var n := _jnext
			_jnext = []
			_job(n[0], n[1])


func _exit_tree() -> void:
	if _jt >= 0 and not WorkerThreadPool.is_task_completed(_jt):
		WorkerThreadPool.wait_for_task_completion(_jt)
	_jt = -1


# --- Toggles ---------------------------------------------------------------------------------------------------------

func _toggle_comment() -> void:
	_comment.visible = _comment_btn.button_pressed


func _toggle_dbg() -> void:
	_dbg_col.visible = _dbg_btn.button_pressed


func _toggle_gd() -> void:
	_showing_gd = _gd_btn.button_pressed
	_gd_view.visible = _showing_gd
	_code.visible = not _showing_gd
	if _showing_gd:
		_refresh_gd()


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
	_print("=> " + _show_val(v))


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
	_dbg_btn.button_pressed = true
	_toggle_dbg()


func _sync_breakpoints() -> void:
	MorpheasDebug.clear_breakpoints()
	# (the pane's own lines now, the others as they were)
	for i in _code.get_line_count():
		var fl := _file_line(i)
		if _code.is_line_breakpointed(i):
			_bps[fl] = true
		elif _segs.size() > 0 and i < _map.size():
			_bps.erase(fl)
	for fl in _bps:
		MorpheasDebug.set_breakpoint(int(fl) + 1, true)


func _resume(how: int) -> void:
	if _task < 0:
		return
	_clear_executing()
	MorpheasDebug.resume(how)


func _clear_executing() -> void:
	for i in _code.get_line_count():
		if _code.is_line_executing(i):
			_code.set_line_as_executing(i, false)


func stop_debug() -> void:
	if _task < 0:
		return
	var R: GDScript = load(RUN)
	R.debug_cancel(_task)
	_finish("stopped")


func _finish(why: String) -> void:
	_clear_executing()
	_task = -1
	for b: Button in _dbg_btns:
		b.disabled = true
	_print(why, NeonTheme.TEXT_DIM)


func _process(_delta: float) -> void:
	_poll_job()
	if _task < 0 or has_meta("talos_off"):
		return
	for o: Array in MorpheasDebug.drain():
		_print(str(o[1]), Color(1, 0.45, 0.4) if str(o[0]) == "error" else (Color(1, 0.8, 0.4) if str(o[0]) == "warning" else Color(1, 1, 1, 0.9)))
	if WorkerThreadPool.is_task_completed(_task):
		var R: GDScript = load(RUN)
		R.debug_done(_task)
		_finish("=> " + _show_val(_box.get("value")))
		return
	var stopped := MorpheasDebug.is_stopped()
	for i in 4:
		(_dbg_btns[i] as Button).disabled = not stopped
	if stopped and not has_meta("shown_stop"):
		set_meta("shown_stop", true)
		var at: Dictionary = MorpheasDebug.at
		var line := int(at.get("line", 1)) - 1
		if not dirty and _pane_line(line) < 0:
			_select_at(line)
		var pl := _pane_line(line)
		if pl >= 0:
			_code.set_line_as_executing(pl, true)
			_code.set_caret_line(pl)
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
		it.set_text(1, _show_val(loc[k]))


static func _show_val(v: Variant) -> String:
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
