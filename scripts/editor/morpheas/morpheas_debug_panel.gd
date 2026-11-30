class_name MorpheasDebugPanel
extends RefCounted
## Morpheas's debugger panels (MorpheasDebug runs the build; these show it): the
## call stack (pick a frame), its variables (locals, then `self`'s members - arrays,
## dictionaries and objects open into their contents), the watches (expressions
## evaluated at each stop), a console (an expression at the picked frame), the
## breakpoints (each one's condition and the hit it stops at, its hits so far) and
## the output (the asset's prints, warnings and errors - click one for its line; a
## runtime error's stack in its tooltip). Made into Morpheas's dock (tabs()).
## Values in the variables, the watches and the console follow DevInspector's look
## (the developer menu's Inspector): name, value, containers opened lazily.

signal jump(line: int)
signal frame_picked(i: int)
signal breakpoint_edited(line: int, cond: String, hit_at: int)
signal breakpoint_removed(line: int)

var stack: ItemList
var vars: Tree
var watches: Tree
var watch_edit: LineEdit
var console_log: RichTextLabel
var console_edit: LineEdit
var bps: Tree
var output: ItemList
var frame := 0
var _watch_list: Array = []
var _at := {}


func tabs() -> Array:   # [[title, control, tip]...]
	stack = ItemList.new()
	stack.name = "Stack"
	stack.add_theme_font_size_override("font_size", 14)
	stack.focus_mode = Control.FOCUS_NONE
	stack.item_clicked.connect(func(i, _p, _b): pick_frame(i))
	stack.tooltip_text = EditorIcons.tip("Call stack", "", "Where the paused build is: the innermost call first. Click a frame to see its variables\nand go to its line.")
	vars = _tree("Variables", ["Name", "Value"])
	vars.item_collapsed.connect(func(it): if not it.collapsed: _fill.call_deferred(vars, it))
	vars.tooltip_text = EditorIcons.tip("Variables", "", "The picked frame's locals (as they were when it stopped), then self's members.\nArrays, dictionaries and objects open into their contents.")
	var wbox := VBoxContainer.new()
	wbox.name = "Watches"
	watch_edit = LineEdit.new()
	watch_edit.placeholder_text = "Add a watch: an expression"
	watch_edit.add_theme_font_size_override("font_size", 14)
	watch_edit.tooltip_text = EditorIcons.tip("Add a watch", "Enter", "An expression evaluated at every stop, in the picked frame (its locals and self):\nm.n, verts.size(), rng.seed * 2...")
	watch_edit.text_submitted.connect(func(t): add_watch(t); watch_edit.clear())
	wbox.add_child(watch_edit)
	watches = _tree("WatchList", ["Watch", "Value"])
	watches.size_flags_vertical = Control.SIZE_EXPAND_FILL
	watches.tooltip_text = EditorIcons.tip("Watches", "Delete", "Each expression's value at the picked frame. Select one and press Delete to remove it.")
	watches.gui_input.connect(_watch_key)
	watches.item_collapsed.connect(func(it): if not it.collapsed: _fill.call_deferred(watches, it))
	wbox.add_child(watches)
	var cbox := VBoxContainer.new()
	cbox.name = "Console"
	console_log = RichTextLabel.new()
	console_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	console_log.scroll_following = true
	console_log.selection_enabled = true
	console_log.add_theme_font_size_override("normal_font_size", 14)
	console_log.tooltip_text = EditorIcons.tip("Console", "", "What you evaluated at the paused frame, and its value.")
	cbox.add_child(console_log)
	console_edit = LineEdit.new()
	console_edit.placeholder_text = "Evaluate at the paused frame"
	console_edit.add_theme_font_size_override("font_size", 14)
	console_edit.tooltip_text = EditorIcons.tip("Evaluate", "Enter", "An expression at the picked frame: its locals and self are in scope (methods can be called).")
	console_edit.text_submitted.connect(func(t): evaluate(t); console_edit.clear())
	cbox.add_child(console_edit)
	bps = _tree("BreakpointList", ["Line", "Condition", "Stop at hit", "Hits"])
	bps.item_edited.connect(_bp_edited)
	bps.item_activated.connect(func():
		var it := bps.get_selected()
		if it:
			jump.emit(int(it.get_metadata(0))))
	bps.gui_input.connect(_bp_key)
	bps.tooltip_text = EditorIcons.tip("Breakpoints", "Delete", "Every breakpoint of the file: its condition (an expression - it stops only when true) and the hit\nit stops at (0: every one); double-click to go to its line, Delete removes it. Click the gutter to add one.")
	output = ItemList.new()
	output.name = "Output"
	output.add_theme_font_size_override("font_size", 14)
	output.focus_mode = Control.FOCUS_NONE
	output.item_clicked.connect(func(i, _p, _b):
		var l := int(output.get_item_metadata(i))
		if l > 0:
			jump.emit(l))
	output.set_meta("tip_on_tab", true)
	output.tooltip_text = EditorIcons.tip("Output", "", "The asset's prints, warnings and errors (build and compile), newest last. Click one with a line to go there.")
	return [["Output", output], ["Stack", stack], ["Variables", vars], ["Watches", wbox], ["Console", cbox], ["Breakpoints", bps]]


func _tree(n: String, cols: Array) -> Tree:
	var t := Tree.new()
	t.name = n
	t.columns = cols.size()
	t.hide_root = true
	t.column_titles_visible = true
	for i in cols.size():
		t.set_column_title(i, cols[i])
		t.set_column_expand_ratio(i, 2 if i == 0 else 3)
	t.add_theme_font_size_override("font_size", 14)
	t.add_theme_font_size_override("title_button_font_size", 14)
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return t


# --- A stop ----------------------------------------------------------------------------

## The paused build (MorpheasDebug.at) shown: its stack, frame 0's variables, the watches.
func show_stop(at: Dictionary) -> void:
	_at = at
	stack.clear()
	var i := 0
	for f in at.get("frames", []):
		var k := stack.add_item("%s   line %d" % [str(f["fn"]), int(f["line"])])
		stack.set_item_metadata(k, int(f["line"]))
		stack.set_item_tooltip(k, "%s - line %d\nclick: its variables, its line" % [str(f["fn"]), int(f["line"])])
		i += 1
	if stack.item_count > 0:
		stack.select(0)
	frame = 0
	_show_vars()
	refresh_watches()


## A runtime error's stack shown in the stack panel ([[file, line, fn]...]).
func show_error_stack(st: Array) -> void:
	_at = {}
	stack.clear()
	for f in st:
		var k := stack.add_item("%s   %s:%d" % [str(f[2]), str(f[0]).get_file(), int(f[1])])
		stack.set_item_metadata(k, int(f[1]))
		stack.set_item_tooltip(k, "%s:%d (%s)" % [str(f[0]), int(f[1]), str(f[2])])


func clear_stop() -> void:
	_at = {}
	stack.clear()
	vars.clear()
	refresh_watches()


func pick_frame(i: int) -> void:
	frame = i
	_show_vars()
	refresh_watches()
	frame_picked.emit(i)
	if i < stack.item_count:
		jump.emit(int(stack.get_item_metadata(i)))


func frame_info() -> Dictionary:
	var fs: Array = _at.get("frames", [])
	return fs[frame] if frame < fs.size() else {}


func _show_vars() -> void:
	vars.clear()
	var r := vars.create_item()
	var f := frame_info()
	if f.is_empty():
		return
	var loc: Dictionary = f.get("locals", {})
	if loc.is_empty() and frame > 0:
		var it := vars.create_item(r)
		it.set_text(0, "(locals)")
		it.set_text(1, "not taken - this frame hasn't stopped since it was entered")
	for k in loc:
		_row(vars, r, str(k), loc[k], [loc, k])
	var obj: Object = f.get("obj")
	if obj and is_instance_valid(obj):
		var s := vars.create_item(r)
		s.set_text(0, "self")
		s.set_text(1, brief(obj))
		s.set_metadata(0, [obj])
		_placeholder(vars, s, obj)


## A value's row: its name, its brief value, openable if it's a container or an object.
## `where`: how to read it again ([container, key] / [object]).
func _row(t: Tree, parent: TreeItem, name: String, v: Variant, where: Array) -> TreeItem:
	var it := t.create_item(parent)
	it.set_text(0, name)
	it.set_text(1, brief(v))
	it.set_metadata(0, where)
	it.set_custom_color(1, NeonTheme.INFO if typeof(v) in [TYPE_INT, TYPE_FLOAT] else (NeonTheme.PINK if typeof(v) == TYPE_OBJECT else NeonTheme.TEXT))
	_placeholder(t, it, v)
	return it


func _placeholder(t: Tree, it: TreeItem, v: Variant) -> void:
	var opens: bool = (typeof(v) == TYPE_OBJECT and is_instance_valid(v)) or ((v is Array or v is Dictionary or typeof(v) >= TYPE_PACKED_BYTE_ARRAY) and v.size() > 0)
	if opens:
		t.create_item(it).set_text(0, "...")
		it.collapsed = true


static func _value(where: Array) -> Variant:
	if where.size() == 1:
		return where[0]
	var c: Variant = where[0]
	var k: Variant = where[1]
	if typeof(c) == TYPE_OBJECT:
		return c.get(k) if is_instance_valid(c) else null
	if c is Dictionary:
		return c.get(k)
	if (c is Array or typeof(c) >= TYPE_PACKED_BYTE_ARRAY) and typeof(k) == TYPE_INT and k < c.size():
		return c[k]
	return null


## An opened row filled (deferred: not inside the tree's own signal).
func _fill(t: Tree, it: TreeItem) -> void:
	if not is_instance_valid(it) or it.get_tree() != t:
		return
	var where: Variant = it.get_metadata(0)
	if not where is Array:
		return
	for c in it.get_children():
		c.free()
	var v: Variant = _value(where)
	var n := 0
	if typeof(v) == TYPE_OBJECT and is_instance_valid(v):
		for p in v.get_property_list():
			if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				_row(t, it, str(p["name"]), v.get(p["name"]), [v, p["name"]])
				n += 1
		if n == 0:
			for p in v.get_property_list():
				if int(p["usage"]) & PROPERTY_USAGE_EDITOR and n < 60:
					_row(t, it, str(p["name"]), v.get(p["name"]), [v, p["name"]])
					n += 1
	elif v is Dictionary:
		for k in (v as Dictionary).keys().slice(0, 300):
			_row(t, it, str(k), v[k], [v, k])
	elif v is Array or typeof(v) >= TYPE_PACKED_BYTE_ARRAY:
		for i in mini(v.size(), 300):
			_row(t, it, "[%d]" % i, v[i], [v, i])
		if v.size() > 300:
			t.create_item(it).set_text(0, "... %d more" % (v.size() - 300))


static func brief(v: Variant) -> String:
	match typeof(v):
		TYPE_NIL:
			return "null"
		TYPE_FLOAT:
			return str(snappedf(v, 0.0001))
		TYPE_STRING, TYPE_STRING_NAME:
			return "\"%s\"" % str(v).left(200)
		TYPE_OBJECT:
			if not is_instance_valid(v):
				return "<freed>"
			var s: Script = v.get_script()
			var cls: String = s.resource_path.get_file().replace(MorpheasCompile.SUFFIX, "") if s and s.resource_path != "" else v.get_class()
			if v is Node:
				return "%s <%s>" % [v.name, cls]
			var n := MorpheasDebug.tris_of(v)
			if n >= 0:
				return "<%s: %d triangles>" % ["a Mesher" if v.get("st") is SurfaceTool else (cls if s and s.resource_path != "" else "a builder"), n]
			return "<%s>" % cls
		TYPE_ARRAY:
			return "Array (%d)" % v.size()
		TYPE_DICTIONARY:
			return "Dictionary (%d)" % v.size()
	if typeof(v) >= TYPE_PACKED_BYTE_ARRAY:
		return "%s (%d)" % [type_string(typeof(v)), v.size()]
	return str(v).left(200)


# --- Watches, the console ------------------------------------------------------------

func add_watch(text: String) -> void:
	text = text.strip_edges()
	if text != "" and not text in _watch_list:
		_watch_list.append(text)
	refresh_watches()


func remove_watch(text: String) -> void:
	_watch_list.erase(text)
	refresh_watches()


func refresh_watches() -> void:
	watches.clear()
	var r := watches.create_item()
	var f := frame_info()
	for w in _watch_list:
		if f.is_empty():
			var it := watches.create_item(r)
			it.set_text(0, w)
			it.set_text(1, "(not paused)")
			it.set_metadata(0, null)
			continue
		var res := MorpheasDebug.evaluate(w, f.get("locals", {}), f.get("obj"))
		var it2 := _row(watches, r, w, res[1] if res[0] else null, [res[1]])
		if not res[0]:
			it2.set_text(1, "error: " + str(res[1]))
			it2.set_custom_color(1, EditorIcons.RED)


func _watch_key(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k and k.pressed and k.keycode == KEY_DELETE:
		var it := watches.get_selected()
		if it and it.get_parent() == watches.get_root():
			remove_watch(it.get_text(0))


## The console: `text` evaluated at the picked frame. Returns [ok, value].
func evaluate(text: String) -> Array:
	text = text.strip_edges()
	if text == "":
		return [false, ""]
	var f := frame_info()
	if f.is_empty():
		console_log.append_text("[color=#%s]> %s[/color]\n  not paused - stop at a breakpoint first\n" % [UI.TEXT_DIM.to_html(false), text])
		return [false, "not paused"]
	var r := MorpheasDebug.evaluate(text, f.get("locals", {}), f.get("obj"))
	console_log.append_text("[color=#%s]> %s[/color]\n" % [NeonTheme.CYAN.to_html(false), text])
	if r[0]:
		console_log.append_text("  %s\n" % brief(r[1]))
	else:
		console_log.append_text("[color=#%s]  %s[/color]\n" % [EditorIcons.RED.to_html(false), str(r[1])])
	return r


# --- Breakpoints, output ----------------------------------------------------------------

func show_breakpoints(list: Dictionary) -> void:
	bps.clear()
	var r := bps.create_item()
	var lines := list.keys()
	lines.sort()
	for l in lines:
		var b: Dictionary = list[l]
		var it := bps.create_item(r)
		it.set_text(0, str(l))
		it.set_metadata(0, int(l))
		it.set_text(1, str(b.get("cond", "")))
		it.set_editable(1, true)
		it.set_cell_mode(2, TreeItem.CELL_MODE_RANGE)
		it.set_range_config(2, 0, 100000, 1)
		it.set_range(2, int(b.get("hit_at", 0)))
		it.set_editable(2, true)
		it.set_text(3, str(int(b.get("hits", 0))))


func _bp_edited() -> void:
	var it := bps.get_edited()
	if it == null:
		return
	breakpoint_edited.emit(int(it.get_metadata(0)), it.get_text(1).strip_edges(), int(it.get_range(2)))


func _bp_key(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k and k.pressed and k.keycode == KEY_DELETE:
		var it := bps.get_selected()
		if it:
			breakpoint_removed.emit(int(it.get_metadata(0)))


## Lines said by the build: [[kind, text, line, stack]...].
func add_output(items: Array) -> void:
	for o in items:
		var kind := str(o[0])
		var i := output.add_item(("%s  " % ("✕" if kind == "error" else ("!" if kind == "warning" else "›"))) + str(o[1]).left(400))
		output.set_item_metadata(i, int(o[2]))
		output.set_item_custom_fg_color(i, EditorIcons.RED if kind == "error" else (NeonTheme.PINK if kind == "warning" else NeonTheme.TEXT))
		var tip := str(o[1])
		if int(o[2]) > 0:
			tip += "\nline %d - click to go there" % int(o[2])
		for f in o[3]:
			tip += "\n  at %s:%d (%s)" % [str(f[0]).get_file(), int(f[1]), str(f[2])]
		output.set_item_tooltip(i, tip)
	while output.item_count > 1500:
		output.remove_item(0)
	if output.item_count > 0:
		output.ensure_current_is_visible()
		output.call_deferred("ensure_current_is_visible")


func say(text: String, kind := "print") -> void:
	add_output([[kind, text, -1, []]])
