extends PanelContainer
## Peek Definition for the code editor (MorpheasCode - Proteas's IDE, Morpheas's Code pane): the right-click menu's "Peek
## Definition" (or Alt+F12, code_peek) on a name opens, under its line, a box with where that name is defined - a function
## whole (its ## comments above it, its body), else the definition's line and a few around it - from whichever file it's
## in. The box: its file and line, Open (goes there, as F12), the cross (Esc too). Read-only (Open to edit: an editable copy
## of a file open beside it would drift from it). It keeps under its line as the code scrolls; off screen, hidden.
## One a CodeEdit: its child "Peek". No class name: loaded by path.
##   load("res://scripts/editor/morpheas/code_peek.gd").install(code, c)      # the menu item (once a CodeEdit)
##   load("res://scripts/editor/morpheas/code_peek.gd").peek_at_caret(code, c)

const SELF := "res://scripts/editor/morpheas/code_peek.gd"
const MENU_ID := 9100
const MAX_LINES := 14
const AROUND := 3

var code: Object          # the MorpheasCode
var host: CodeEdit        # the editor it's under
var at_line := 0          # the host's line it's under (0-based)
var target := []          # [path, line]
var view: CodeEdit


## The right-click menu's item on `c` (once): enabled while the caret's word has a definition.
static func install(code: Object, c: CodeEdit) -> void:
	if c.has_meta("peek_menu"):
		return
	c.set_meta("peek_menu", true)
	var menu := c.get_menu()
	menu.add_separator()
	menu.add_item("Peek Definition", MENU_ID)
	var idx := menu.get_item_index(MENU_ID)
	menu.set_item_tooltip(idx, EditorIcons.tip("Peek Definition", Keybinds.ref("code_peek"), "The definition of the name under the caret in a box under its line - read it\nwithout leaving your place (Open in the box goes there)."))
	menu.id_pressed.connect(func(id): if id == MENU_ID: peek_at_caret(code, c))
	menu.about_to_popup.connect(func(): menu.set_item_disabled(menu.get_item_index(MENU_ID), find_at_caret(code, c).is_empty()))


## The caret's word: [word, line, col of its start] ([] none).
static func word_at_caret(c: CodeEdit) -> Array:
	var l := c.get_line(c.get_caret_line())
	var col := c.get_caret_column()
	var s := col
	while s > 0 and (l[s - 1] == "_" or l[s - 1].is_valid_identifier() or l[s - 1].is_valid_int()):
		s -= 1
	var e := col
	while e < l.length() and (l[e] == "_" or l[e].is_valid_identifier() or l[e].is_valid_int()):
		e += 1
	return [] if e <= s else [l.substr(s, e - s), c.get_caret_line(), s]


## Where the caret's word is defined: [path, line] or [].
static func find_at_caret(code: Object, c: CodeEdit) -> Array:
	var w := word_at_caret(c)
	if w.is_empty():
		return []
	var hit: Array = code.call("_definition", str(code.get("current")), c, w[0], w[1], w[2])
	if hit.is_empty():   # (the index not ready yet - or not knowing it: a function, class or constant of this file)
		var re := RegEx.create_from_string("^\\s*(?:static\\s+)?(?:func|class|const|var|signal|enum)\\s+" + str(w[0]) + "\\b")
		for i in c.get_line_count():
			if re.search(c.get_line(i)):
				return [str(code.get("current")), i + 1]
	return hit


## The box for the caret's word (one a host: a new peek replaces it). The box, or null (no definition).
static func peek_at_caret(code: Object, c: CodeEdit) -> Control:
	var hit := find_at_caret(code, c)
	close(c)
	if hit.is_empty():
		return null
	var p: Control = (load(SELF) as GDScript).new()
	p.name = "Peek"
	p.set("code", code)
	p.set("host", c)
	p.set("at_line", c.get_caret_line())
	p.set("target", hit)
	c.add_child(p)
	return p


static func close(c: CodeEdit) -> void:
	var old := c.get_node_or_null("Peek")
	if old:
		c.remove_child(old)
		old.queue_free()
		c.grab_focus()


## What the box shows of `text` around 1-based `line`: [first line (1-based), the lines]. A function: from its ## comments
## to its body's last line; else AROUND lines either side.
static func excerpt(text: String, line: int) -> Array:
	var ls := text.split("\n")
	var i := clampi(line - 1, 0, maxi(ls.size() - 1, 0))
	var head := ls[i] if i < ls.size() else ""
	var st := head.strip_edges()
	var is_fn := st.begins_with("func ") or st.begins_with("static func ") or st.begins_with("class ")
	var a := i
	var b := i
	if is_fn:
		while a > 0 and ls[a - 1].strip_edges().begins_with("##"):
			a -= 1
		var ind := head.length() - head.lstrip("\t ").length()
		for l in range(i + 1, ls.size()):
			var t := ls[l]
			var s2 := t.strip_edges()
			if s2 == "":
				continue
			if t.length() - t.lstrip("\t ").length() <= ind and not s2.begins_with("#"):
				break
			b = l
	else:
		a = maxi(0, i - AROUND)
		b = mini(ls.size() - 1, i + AROUND)
	return [a + 1, ls.slice(a, b + 1)]


func _ready() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.03, 0.012, 0.98)
	sb.border_color = NeonTheme.CYAN
	sb.set_border_width_all(1)
	sb.border_width_top = 2
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(4)
	add_theme_stylebox_override("panel", sb)
	mouse_filter = MOUSE_FILTER_STOP
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	add_child(col)
	var top := HBoxContainer.new()
	top.name = "PeekBar"
	col.add_child(top)
	var path := str(target[0])
	var ex := excerpt(str(code.call("text_of", path)), int(target[1]))
	var where := UI.label("%s   line %d" % [path.get_file(), int(target[1])], 15, NeonTheme.CYAN)
	where.size_flags_horizontal = SIZE_EXPAND_FILL
	where.tooltip_text = EditorIcons.tip("Where it's defined", "", path)
	where.mouse_filter = MOUSE_FILTER_PASS
	top.add_child(where)
	var open := UI.button("", func(): _open(), 14)
	open.name = "PeekOpen"
	open.focus_mode = FOCUS_NONE
	EditorIcons.dress(open, "open", EditorIcons.tip("Open", Keybinds.ref("code_definition"), "Goes to the definition (its file opened at its line) - the box closes."))
	top.add_child(open)
	var x := UI.button("", func(): close(host), 14)
	x.name = "PeekClose"
	x.focus_mode = FOCUS_NONE
	EditorIcons.dress(x, "close", EditorIcons.tip("Close", "Esc", "Closes the peek."))
	top.add_child(x)
	view = CodeEdit.new()
	view.name = "PeekCode"
	view.editable = false
	view.text = "\n".join(ex[1])
	view.size_flags_vertical = SIZE_EXPAND_FILL
	view.gutters_draw_line_numbers = true
	view.line_folding = false
	view.highlight_current_line = false
	view.scroll_past_end_of_file = false
	view.context_menu_enabled = false
	view.syntax_highlighter = code.call("_highlighter_for", path)
	view.delimiter_strings = host.delimiter_strings
	view.delimiter_comments = host.delimiter_comments
	view.add_theme_font_override("font", host.get_theme_font("font"))
	view.add_theme_font_size_override("font_size", host.get_theme_font_size("font_size"))
	for k in ["background_color", "font_color", "font_readonly_color", "line_number_color", "selection_color"]:
		if host.has_theme_color_override(k):
			view.add_theme_color_override(k, host.get_theme_color(k))
	view.add_theme_color_override("font_readonly_color", NeonTheme.TEXT)
	view.add_theme_color_override("background_color", Color(0.02, 0.012, 0.005, 1.0))
	# Line numbers as in the file: the gutter drawn from the excerpt's first line.
	view.gutters_draw_line_numbers = false
	view.add_gutter(0)
	view.set_gutter_type(0, TextEdit.GUTTER_TYPE_STRING)
	view.set_gutter_width(0, 48)
	for l in view.get_line_count():
		view.set_line_gutter_text(l, 0, str(int(ex[0]) + l))
		view.set_line_gutter_item_color(l, 0, Color(UI.TEXT_DIM, 0.6))
	view.gui_input.connect(func(e): if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE: close(host))
	view.wrap_mode = host.wrap_mode   # (long lines wrapped as the editor wraps them)
	view.autowrap_mode = host.autowrap_mode
	col.add_child(view)
	custom_minimum_size.y = 34 + host.get_line_height() * (mini(view.get_line_count(), MAX_LINES) + 0.6)
	host.get_v_scroll_bar().value_changed.connect(func(_v): _place())
	host.resized.connect(_place)
	_place()
	_fit.call_deferred()


## Once laid out: as tall as its lines as shown (wrapped ones counted), MAX_LINES at most - and the code scrolled so the
## box fits under its line (its line near the top when it wouldn't).
func _fit() -> void:
	if view == null or host == null or not is_instance_valid(host) or not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree() or not is_instance_valid(host):
		return   # (closed meanwhile)
	var shown := 0
	for l in view.get_line_count():
		shown += view.get_line_wrap_count(l) + 1
	set_meta("want_h", 34 + host.get_line_height() * (mini(shown, MAX_LINES) + 0.6))
	custom_minimum_size.y = float(get_meta("want_h"))
	_place()
	if position.y + custom_minimum_size.y > host.size.y:
		host.set_line_as_first_visible(at_line)   # (its line at the top: the most room under it)
	_place()
	var def := int(target[1]) - int(view.get_line_gutter_text(0, 0).to_int())   # (the definition's line in the box)
	if def > 0 and def < view.get_line_count():
		view.set_line_as_first_visible(def)   # (opened on the definition; its ## comments a scroll up)


func _process(_d: float) -> void:
	_place()


## Under its line, the editor's width (past the gutters, short of the minimap); hidden while the line is off screen.
func _place() -> void:
	if host == null or not is_instance_valid(host):
		return
	var r := host.get_rect_at_line_column(at_line, 0)
	var lh := host.get_line_height()
	if r.position.y < 0 or at_line < host.get_first_visible_line() or at_line > host.get_last_full_visible_line():
		visible = false
		return
	visible = true
	var left := float(host.get_total_gutter_width())
	var right := float(host.minimap_width if host.minimap_draw else 0) + 14.0
	position = Vector2(left, r.position.y + lh * (host.get_line_wrap_count(at_line) + 1))
	# As tall as it wants, but inside the editor (6 lines at least): the rest scrolls in the box.
	var want := float(get_meta("want_h", custom_minimum_size.y))
	custom_minimum_size.y = clampf(host.size.y - position.y - 6.0, minf(want, 34.0 + lh * 6.0), want)
	size = Vector2(maxf(200.0, host.size.x - left - right), custom_minimum_size.y)


func _open() -> void:
	var t := target.duplicate()
	var h := host
	close(h)
	code.emit_signal("goto_requested", str(t[0]), int(t[1]))


func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE and host and host.has_focus():
		close(host)
		get_viewport().set_input_as_handled()
