class_name TitleProgress
extends PanelContainer
## The title screen's right side: the game's version and its newest patch, a bar for how full the version is (a
## version holds VERSION_SIZE patches - the 25th starts the next one), and below it a bar for each item of the work
## still to do (data/todo.json: its steps done of all; hover one for its steps).

const VERSION_SIZE := 24   # (tools/patch.py's VERSION_SIZE)
const PATCHES := "res://data/patches"
const TODO := "res://data/todo.json"
const WIDTH := 340.0


func _ready() -> void:
	name = "TitleProgress"
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grow_vertical = Control.GROW_DIRECTION_BOTH
	offset_right = -32.0
	var st := NeonTheme.box(Color(NeonTheme.CYAN, 0.45), NeonTheme.BG, 1, 6, 10)
	st.set_content_margin_all(14)
	add_theme_stylebox_override("panel", st)
	_col = VBoxContainer.new()
	_col.custom_minimum_size.x = WIDTH
	_col.add_theme_constant_override("separation", 6)
	add_child(_col)
	build()


var _col: VBoxContainer


## The panel from what's on disk now (called again, it refreshes - e.g. from live code).
func build() -> void:
	for c in _col.get_children():
		c.free()
	var v := version()
	if not v.is_empty():
		_col.add_child(UI.label("VERSION %s" % v.id, 24, NeonTheme.HEAD))
		_col.add_child(_line(str(v.title), 17, NeonTheme.TEXT))
		if str(v.patch) != "":
			_col.add_child(_line("Patch %s  ·  %s" % [v.patch, v.patch_title], 15, NeonTheme.TEXT_DIM))
		_col.add_child(_bar(int(v.count), VERSION_SIZE, "%d of %d patches" % [int(v.count), VERSION_SIZE],
			"Version %s holds %d patches; patch %d starts the next version." % [v.id, VERSION_SIZE, VERSION_SIZE + 1]))
	var items := todo()
	if items.is_empty():
		return
	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	_col.add_child(gap)
	_col.add_child(UI.label("TO DO", 24, NeonTheme.HEAD))
	for it: Dictionary in items:
		_col.add_child(_line(str(it.title), 16, NeonTheme.TEXT))
		var tip := ""
		for s: Dictionary in it.steps:
			tip += ("✓ " if s.get("done", false) else "·  ") + str(s.get("text", "")) + "\n"
		_col.add_child(_bar(int(it.done), int(it.total), "%d of %d" % [int(it.done), int(it.total)], tip.strip_edges()))


## The open version (else the newest): {id, title, count, patch, patch_title}; empty without one.
static func version() -> Dictionary:
	var best: Dictionary = {}
	var d := DirAccess.open(PATCHES)
	if d == null:
		return best
	for f in d.get_files():
		if not (f.begins_with("version_") and f.ends_with(".json")):
			continue
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATCHES + "/" + f))
		if not j is Dictionary:
			continue
		var open: bool = j.get("open", false)
		if best.is_empty() or (open and not best.open) or (open == best.open and float(j.get("id", 0)) > float(best.id)):
			var ps: Array = j.get("patches", [])
			best = {"id": str(j.get("id", "")), "title": str(j.get("title", "")), "count": ps.size(), "open": open,
				"patch": str(ps[-1]) if not ps.is_empty() else "", "patch_title": ""}
	if not best.is_empty() and best.patch != "":
		for f in d.get_files():
			if f.begins_with(best.patch + "_") and f.ends_with(".json"):
				best.patch_title = _head_title(PATCHES + "/" + f)
	return best


## A patch's title from the top of its file (they're large: their code reviews - not parsed whole for one line).
static func _head_title(path: String) -> String:
	var fa := FileAccess.open(path, FileAccess.READ)
	if fa == null:
		return ""
	var head := fa.get_buffer(1024).get_string_from_utf8()
	var re := RegEx.create_from_string("\"title\"\\s*:\\s*\"((?:[^\"\\\\]|\\\\.)*)\"")
	var m := re.search(head)
	return str(JSON.parse_string("\"%s\"" % m.get_string(1))) if m != null else ""


## data/todo.json's items: [{title, steps, done, total}].
static func todo() -> Array:
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(TODO)) if FileAccess.file_exists(TODO) else null
	var out: Array = []
	if not j is Dictionary:
		return out
	for it: Variant in j.get("items", []):
		if not it is Dictionary:
			continue
		var steps: Array = it.get("steps", [])
		var n := 0
		for s: Variant in steps:
			if s is Dictionary and s.get("done", false):
				n += 1
		out.append({"title": str(it.get("title", "")), "steps": steps.filter(func(s): return s is Dictionary), "done": n, "total": steps.size()})
	return out


func _line(text: String, size: int, col: Color) -> Label:
	var l := UI.label(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = WIDTH
	return l


func _bar(value: int, total: int, text: String, tip: String) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.tooltip_text = tip
	v.mouse_filter = Control.MOUSE_FILTER_STOP if tip != "" else Control.MOUSE_FILTER_IGNORE
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = maxi(total, 1)
	bar.value = value
	bar.custom_minimum_size = Vector2(WIDTH, 8)
	bar.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_child(bar)
	var l := UI.label(text, 14, NeonTheme.TEXT_DIM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_child(l)
	return v
