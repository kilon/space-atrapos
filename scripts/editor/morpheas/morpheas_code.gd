class_name MorpheasCode
extends VBoxContainer
## Morpheas's code editor: the open files as tabs (a CodeEdit each - its own undo
## history), an outline of the shown one's symbols (funcs, consts, vars, signals,
## classes - click to jump), a find / replace bar (regular expressions, case, whole
## words), and the editor itself - GDScript coloured in the theme's colours, line
## numbers, folding, matching brackets closed and lit, automatic indents, indent
## guides, a minimap, the current line lit, several carets (Alt+click, Ctrl+D,
## Ctrl+Shift+Up/Down), completion (keywords, the engine's classes and their
## methods, this script's members, other scripts' classes and theirs: GdIndex),
## go to definition (Ctrl+click, F12 - across the project's scripts), Peek Definition (right-click menu, Alt+F12 - code_peek.gd), comment
## toggle (Ctrl+/), duplicate (Ctrl+Shift+D) and move lines (Alt+Up/Down), undo /
## redo, breakpoints in the gutter (MorpheasDebug), the paused line lit, and the
## errors of the last compile marked in their own gutter and the first under it (no tooltips over the code). Ctrl+S saves (through EditTarget: the game, or the
## mod being made), Revert drops the edits.

signal opened                 # (a file's editor made: the code is being looked at)
signal edited(path: String)
signal saved(path: String)
signal shown(path: String)
signal breakpoints_changed(path: String)
signal goto_requested(path: String, line: int)

const ERR_GUTTER := 2
const PEEK := "res://scripts/editor/morpheas/code_peek.gd"
const FONT_SIZE := 16

var index: GdIndex
var docs := {}            # path -> Doc
var order: Array = []     # paths, in tab order
var current := ""

var _tabs: TabBar
var _outline: ItemList
var _outline_filter: LineEdit
var _stack: Control       # holds the CodeEdits
var _find_bar: HBoxContainer
var _find: LineEdit
var _replace: LineEdit
var _regex: CheckBox
var _case: CheckBox
var _word: CheckBox
var _find_count: Label
var _errors: Label
var _hl_cache: CodeHighlighter
var _outline_box: Control
## The row over the editor (the outline's toggle and filter, the files' tabs, Wrap): Morpheas
## puts its panel buttons at its end.
var top_row: HBoxContainer


## An open file.
class Doc:
	extends RefCounted
	var path := ""
	## Its editor - made the first time it's asked for: Morpheas shows no code panel, and a big file's text laid out,
	## coloured and outlined was a quarter of the wait for Talos to open.
	var edit: CodeEdit:
		get:
			if made == null and maker.is_valid():
				maker.call(self)
			return made
	var made: CodeEdit          # (the editor if it's there: never made by asking)
	var maker: Callable
	var saved_text := ""
	var errors: Array = []      # [line (1-based), message]
	## line (1-based) -> true: where a breakpoint can go (worked out when asked for; {} again after a change)
	var statements := {}:
		get:
			if statements.is_empty():
				statements = MorpheasDebug.statement_lines(text())
			return statements

	func text() -> String:
		return made.text if made != null else saved_text


func _ready() -> void:
	add_theme_constant_override("separation", 4)
	ensure_built()


## Builds it now (before it's in the tree: Morpheas frames its top row).
func ensure_built() -> void:
	if _tabs == null:
		_build()
	if not resized.is_connected(_fit):
		resized.connect(_fit)   # (a panel built before this: fitted too)


## Narrow (the panel squeezed beside the viewport and its panels): the outline folds away and the minimap
## goes, so the code keeps the room - both back once it's wide again (an outline you hid stays hidden).
const OUTLINE_FROM := 640
const MINIMAP_FROM := 520
var _outline_auto := false


func _fit() -> void:
	var w := size.x
	if w <= 0.0 or _outline_box == null:
		return
	if w < OUTLINE_FROM and _outline_box.visible:
		toggle_outline()
		_outline_auto = true
	elif w >= OUTLINE_FROM and _outline_auto and not _outline_box.visible:
		toggle_outline()
		_outline_auto = false
	for c in _stack.get_children():
		if c is CodeEdit:
			(c as CodeEdit).minimap_draw = w >= MINIMAP_FROM


func _build() -> void:
	_tabs = TabBar.new()
	_tabs.name = "Files"
	_tabs.tooltip_text = EditorIcons.tip("Open files", "", "A tab a file (an asterisk: unsaved) - click one to show it, its x closes it.")
	_tabs.tab_close_display_policy = TabBar.CLOSE_BUTTON_SHOW_ACTIVE_ONLY
	_tabs.clip_tabs = true
	_tabs.focus_mode = FOCUS_NONE
	_tabs.add_theme_font_size_override("font_size", 14)
	_tabs.tab_changed.connect(_on_tab)
	_tabs.tab_close_pressed.connect(func(i): close_file(order[i]))
	_tabs.size_flags_horizontal = SIZE_EXPAND_FILL
	var top := HBoxContainer.new()
	top.name = "TopRow"
	top_row = top
	top.add_theme_constant_override("separation", 4)
	var ot := _icon("Outline", "menu", Keybinds.ref("code_outline"), "Shows or hides the outline: the file's funcs, constants, vars, signals and classes.", toggle_outline)
	ot.name = "OutlineToggle"
	ot.toggle_mode = true
	ot.button_pressed = true
	top.add_child(ot)
	# The outline's filter, in this row (no row of its own over the outline).
	_outline_filter = LineEdit.new()
	_outline_filter.name = "SymbolFilter"
	_outline_filter.placeholder_text = "Symbol"
	_outline_filter.custom_minimum_size.x = 96
	_outline_filter.add_theme_font_size_override("font_size", 14)
	EditorIcons.compact_field(_outline_filter)
	_outline_filter.tooltip_text = EditorIcons.tip("Find a symbol", "", "Narrows the outline to the funcs, consts, vars, signals and classes whose names contain this.")
	_outline_filter.text_changed.connect(func(_t): _fill_outline())
	top.add_child(_outline_filter)
	top.add_child(_tabs)
	var wr := _icon("Word wrap", "wrap", Keybinds.ref("code_wrap"), "Wraps long lines at the editor's edge (a wrapped line keeps its indent), or lets them run on.", toggle_wrap)
	wr.name = "WrapToggle"
	wr.toggle_mode = true
	wr.button_pressed = wrap
	top.add_child(wr)
	add_child(top)
	var split := HSplitContainer.new()
	split.size_flags_vertical = SIZE_EXPAND_FILL
	split.split_offset = 0
	add_child(split)
	var ol := VBoxContainer.new()
	_outline_box = ol
	ol.custom_minimum_size.x = 160
	ol.add_theme_constant_override("separation", 4)
	split.add_child(ol)
	_outline = ItemList.new()
	_outline.name = "Outline"
	_outline.tooltip_text = EditorIcons.tip("Outline", Keybinds.ref("code_outline"), "The file's funcs, constants, vars, signals, enums and classes, in order - click one to go there.")
	_outline.size_flags_vertical = SIZE_EXPAND_FILL
	_outline.add_theme_font_size_override("font_size", 14)
	_outline.add_theme_constant_override("v_separation", 0)
	_outline.focus_mode = FOCUS_NONE
	_outline.item_clicked.connect(func(i, _at, _mb): goto_line(int(_outline.get_item_metadata(i))))
	ol.add_child(_outline)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 4)
	split.add_child(right)
	_stack = Control.new()
	_stack.size_flags_vertical = SIZE_EXPAND_FILL
	_stack.size_flags_horizontal = SIZE_EXPAND_FILL
	_stack.clip_contents = true
	right.add_child(_stack)
	right.add_child(_build_find())
	_errors = UI.label("", 14, EditorIcons.RED)
	_errors.name = "Errors"
	_errors.clip_text = true
	_errors.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_errors.mouse_filter = MOUSE_FILTER_STOP
	_errors.tooltip_text = EditorIcons.tip("Errors", "", "What the last compile of this file found wrong (the first; every one is marked in the gutter).\nClick to go to it. The preview stays on the last build that worked.")
	_errors.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and docs.has(current) and not (docs[current] as Doc).errors.is_empty():
			goto_line(int((docs[current] as Doc).errors[0][0])))
	right.add_child(_errors)


func _build_find() -> Control:
	_find_bar = HBoxContainer.new()
	_find_bar.name = "FindBar"
	_find_bar.visible = false
	_find_bar.add_theme_constant_override("separation", 4)
	_find = LineEdit.new()
	_find.name = "Find"
	_find.placeholder_text = "Find"
	_find.size_flags_horizontal = SIZE_EXPAND_FILL
	_find.add_theme_font_size_override("font_size", 14)
	_find.tooltip_text = EditorIcons.tip("Find", Keybinds.ref("code_find"), "Every match is lit; Enter goes to the next, Shift+Enter the one before.")
	_find.text_changed.connect(func(_t): _search_lit())
	_find.text_submitted.connect(func(_t): find_next(not Input.is_key_pressed(KEY_SHIFT)))
	_find_bar.add_child(_find)
	_replace = LineEdit.new()
	_replace.name = "Replace"
	_replace.placeholder_text = "Replace with"
	_replace.size_flags_horizontal = SIZE_EXPAND_FILL
	_replace.add_theme_font_size_override("font_size", 14)
	_replace.tooltip_text = EditorIcons.tip("Replace with", Keybinds.ref("code_replace"), "What Replace puts in place of the match ($1, $2... a regular expression's groups).")
	_find_bar.add_child(_replace)
	_regex = _check("Regex", "Regular expression", "The search is a regular expression (RegEx): groups for Replace as $1, $2...")
	_case = _check("Aa", "Match case", "Capitals count.")
	_word = _check("Word", "Whole words", "Only matches that are whole words.")
	for c in [_regex, _case, _word]:
		c.toggled.connect(func(_on): _search_lit())
		_find_bar.add_child(c)
	_find_count = UI.label("", 14, UI.TEXT_DIM)
	_find_count.custom_minimum_size.x = 64
	_find_bar.add_child(_find_count)
	_find_bar.add_child(_btn("Previous match", "up", "Shift+Enter", "The match before the caret.", func(): find_next(false)))
	_find_bar.add_child(_btn("Next match", "down", "Enter", "The next match after the caret.", func(): find_next(true)))
	_find_bar.add_child(_btn("Replace", "apply", "", "Replaces the match selected (then finds the next).", replace_one, "Replace"))
	_find_bar.add_child(_btn("Replace all", "duplicate", "", "Replaces every match in this file (one undo step).", replace_all, "All"))
	_find_bar.add_child(_btn("Close the find bar", "close", "Esc", "Hides the find bar.", close_find))
	return _find_bar


func _on_tab(i: int) -> void:
	if i >= 0 and i < order.size():
		show_file(order[i])


## Word wrap: on, long lines wrap at the editor's edge (kept for the session).
static var wrap := true


func toggle_wrap() -> void:
	wrap = not wrap
	for p in docs:
		if (docs[p] as Doc).made != null:
			_wrap_of((docs[p] as Doc).made)
	var t := find_child("WrapToggle", true, false) as Button
	if t:
		t.set_pressed_no_signal(wrap)


static func _wrap_of(c: CodeEdit) -> void:
	c.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY if wrap else TextEdit.LINE_WRAPPING_NONE
	c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.indent_wrapped_lines = true
	c.queue_redraw()


func toggle_outline() -> void:
	_outline_box.visible = not _outline_box.visible
	_outline_filter.visible = _outline_box.visible
	var t := find_child("OutlineToggle", true, false) as Button
	if t:
		t.set_pressed_no_signal(_outline_box.visible)


func close_find() -> void:
	_find_bar.visible = false
	_search_lit()


func _check(text: String, title: String, help: String) -> CheckBox:
	var c := CheckBox.new()
	c.text = text
	c.focus_mode = FOCUS_NONE
	c.add_theme_font_size_override("font_size", 14)
	c.tooltip_text = EditorIcons.tip(title, "", help)
	return c


func _btn(title: String, icon: String, keys: String, help: String, cb: Callable, label := "") -> Button:
	if label == "":
		return _icon(title, icon, keys, help, cb)
	var b := UI.button("", cb, 14)
	b.focus_mode = FOCUS_NONE
	EditorIcons.dress(b, icon, EditorIcons.tip(title, keys, help), label)
	b.custom_minimum_size = Vector2(0, 28)
	return EditorIcons.compact(b, 6)


## A small icon-only button (the name, keys and help in its tooltip).
func _icon(title: String, icon: String, keys: String, help: String, cb: Callable) -> Button:
	var b := UI.button("", cb, 14)
	return EditorIcons.small(b, icon, EditorIcons.tip(title, keys, help))


# --- Files ------------------------------------------------------------------------

## Opens `path` (or shows it if open), at `line` (1-based) if given.
func open_file(path: String, line := -1) -> Doc:
	if not docs.has(path):
		var text := FileAccess.get_file_as_string(EditTarget.read_path(path))
		var d := Doc.new()
		d.path = path
		d.saved_text = text
		d.maker = _edit_for
		docs[path] = d
		order.append(path)
		if is_visible_in_tree():
			_edit_for(d)
		_refresh_tabs()
	show_file(path)
	if line > 0:
		goto_line(line)
	return docs[path]


## `d`'s editor made, its text in it.
func _edit_for(d: Doc) -> void:
	var c := _make_edit(d.path)
	c.set_meta("filling", true)   # (its text put in isn't an edit; its signals not blocked: its own gutters count the lines by them)
	c.text = d.saved_text
	c.remove_meta("filling")
	c.clear_undo_history()
	d.made = c
	_stack.add_child(c)
	c.minimap_draw = size.x <= 0.0 or size.x >= MINIMAP_FROM
	c.visible = d.path == current
	if not d.errors.is_empty():
		set_errors(d.path, d.errors)
	if d.path == current:
		_fill_outline()
		_search_lit()
	opened.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _stack != null and is_visible_in_tree() and doc() != null:
		doc().edit   # (shown: the file's editor made)


func show_file(path: String) -> void:
	if not docs.has(path):
		return
	current = path
	if is_visible_in_tree():
		(docs[path] as Doc).edit
	for p in docs:
		var c := (docs[p] as Doc).made
		if c != null:
			c.visible = p == path
	_tabs.set_block_signals(true)
	_tabs.current_tab = order.find(path)
	_tabs.set_block_signals(false)
	_fill_outline()
	_show_errors()
	_search_lit()
	shown.emit(path)


func close_file(path: String) -> void:
	if not docs.has(path):
		return
	if is_dirty(path):
		UI.unsaved(self, path.get_file(), func(): save(path), func(): revert(path), func(): _close_now(path))
		return
	_close_now(path)


func _close_now(path: String) -> void:
	if not docs.has(path):
		return
	if (docs[path] as Doc).made != null:
		(docs[path] as Doc).made.queue_free()
	docs.erase(path)
	order.erase(path)
	_refresh_tabs()
	if current == path:
		current = ""
		if not order.is_empty():
			show_file(order[-1])


func doc() -> Doc:
	return docs.get(current)


func edit() -> CodeEdit:
	var d := doc()
	return d.edit if d else null


func text_of(path: String) -> String:
	if not docs.has(path):
		return FileAccess.get_file_as_string(EditTarget.read_path(path))
	var d: Doc = docs[path]
	if d.text() == d.saved_text:   # (unedited here: the file as it's now on disk - edited outside the game since it
		var disk := FileAccess.get_file_as_string(EditTarget.read_path(path))   # was opened, 2026-12-11; the main thread's)
		if disk != "" and disk != d.saved_text:
			d.saved_text = disk
			d.statements = {}
			if d.made != null:
				d.made.text = disk
	return d.text()


func is_dirty(path: String) -> bool:
	return docs.has(path) and (docs[path] as Doc).made != null and (docs[path] as Doc).made.text != (docs[path] as Doc).saved_text


func any_dirty() -> bool:
	for p in docs:
		if is_dirty(p):
			return true
	return false


## Writes the file (EditTarget: the game's file, or the mod's copy): the running game's hot
## reload (LiveLink) takes it from there - this window's, and a playtest's watching the folder.
func save(path := "") -> bool:
	if path == "":
		path = current
	if not docs.has(path):
		return false
	var d: Doc = docs[path]
	if not EditTarget.writable():
		return false
	var f := FileAccess.open(EditTarget.write_path(path), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(d.text())
	f.close()
	d.saved_text = d.text()
	_refresh_tabs()
	saved.emit(path)
	return true


func revert(path := "") -> void:
	if path == "":
		path = current
	if not docs.has(path):
		return
	var d: Doc = docs[path]
	d.saved_text = FileAccess.get_file_as_string(EditTarget.read_path(path))
	if d.made != null:
		d.made.text = d.saved_text
	_after_change(path)


func _refresh_tabs() -> void:
	_tabs.set_block_signals(true)
	_tabs.clear_tabs()
	for p in order:
		_tabs.add_tab(p.get_file() + (" *" if is_dirty(p) else ""))
		_tabs.set_tab_tooltip(_tabs.tab_count - 1, p + ("\n(unsaved changes - Ctrl+S saves)" if is_dirty(p) else ""))
	var at := order.find(current)
	if at >= 0:
		_tabs.current_tab = at   # (the last tab closed: nothing to show - a tab bar can't be set to none)
	_tabs.set_block_signals(false)


# --- The editor -------------------------------------------------------------------

func _make_edit(path: String) -> CodeEdit:
	var c := Editor.new()
	c.owner_code = self
	c.set_meta("no_tip", true)   # no tooltips over the code (errors: their gutter marks and the line under the editor)
	c.name = "Code_" + path.get_file().get_basename()
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	c.add_theme_font_size_override("font_size", FONT_SIZE)
	c.gutters_draw_line_numbers = true
	c.gutters_zero_pad_line_numbers = false
	c.gutters_draw_breakpoints_gutter = true
	c.gutters_draw_executing_lines = true
	c.gutters_draw_fold_gutter = true
	c.line_folding = true
	c.auto_brace_completion_enabled = true
	c.auto_brace_completion_highlight_matching = true
	c.indent_automatic = true
	c.indent_use_spaces = false
	c.indent_size = 4
	c.highlight_current_line = true
	c.highlight_all_occurrences = true
	c.minimap_draw = true
	_wrap_of(c)
	c.minimap_width = 70
	c.caret_multiple = true
	c.caret_blink = true
	c.code_completion_enabled = true
	c.code_completion_prefixes = [".", "(", ",", " "]
	c.symbol_lookup_on_click = true
	c.scroll_past_end_of_file = true
	c.draw_tabs = false
	c.delimiter_strings = ["' '", "\" \"", "\"\"\" \"\"\""]
	c.delimiter_comments = ["#"]
	c.add_gutter(ERR_GUTTER)
	c.set_gutter_name(ERR_GUTTER, "errors")
	c.set_gutter_type(ERR_GUTTER, TextEdit.GUTTER_TYPE_ICON)
	c.set_gutter_width(ERR_GUTTER, 20)
	c.set_gutter_clickable(ERR_GUTTER, false)
	var col := {"background_color": Color(0.03, 0.018, 0.008, 0.96), "current_line_color": Color(1.0, 0.6, 0.2, 0.07),
		"line_number_color": Color(UI.TEXT_DIM, 0.6), "caret_color": NeonTheme.CYAN, "selection_color": Color(1.0, 0.55, 0.15, 0.3),
		"executing_line_color": Color(0.45, 1.0, 0.55), "breakpoint_color": EditorIcons.RED, "brace_mismatch_color": EditorIcons.RED,
		"code_folding_color": NeonTheme.CYAN, "word_highlighted_color": Color(1.0, 0.8, 0.45, 0.14), "search_result_color": Color(1.0, 0.7, 0.2, 0.28),
		"search_result_border_color": Color(1.0, 0.7, 0.2, 0.7), "completion_background_color": Color(0.06, 0.035, 0.015, 0.98),
		"completion_selected_color": Color(1.0, 0.55, 0.15, 0.32), "completion_existing_color": Color(1.0, 0.8, 0.45, 0.18),
		"font_color": NeonTheme.TEXT, "font_readonly_color": UI.TEXT_DIM}
	for k in col:
		c.add_theme_color_override(k, col[k])
	c.syntax_highlighter = _highlighter_for(path)
	if MorpheasShader.is_shader(path):   # (shader code: its comments, no breakpoints)
		c.delimiter_comments = ["//", "/* */"]
		c.gutters_draw_breakpoints_gutter = false
	c.text_changed.connect(func():
		if not c.has_meta("filling"):
			_after_change(path))
	c.code_completion_requested.connect(func(): _complete(c, path))
	c.symbol_validate.connect(func(w): c.set_symbol_lookup_word_as_valid(not _definition(path, c, w, -1, -1).is_empty()))
	c.symbol_lookup.connect(func(w, l, col2): _goto_definition(path, c, w, l, col2))
	c.breakpoint_toggled.connect(func(line): _breakpoint_toggled(path, line))
	load(PEEK).install(self, c)   # (the right-click menu's Peek Definition)
	return c


## The colours: keywords amber, types and classes pale gold, functions the heading colour,
## numbers blue, strings green, comments dim (NeonTheme's palette).
func highlighter() -> CodeHighlighter:
	var hl := CodeHighlighter.new()
	hl.number_color = NeonTheme.INFO
	hl.symbol_color = Color(UI.TEXT_DIM, 0.95)
	hl.function_color = NeonTheme.HEAD.lightened(0.2)
	hl.member_variable_color = NeonTheme.TEXT
	hl.add_color_region("#", "", Color(UI.TEXT_DIM, 0.62), true)
	hl.add_color_region("\"\"\"", "\"\"\"", Color(0.62, 0.86, 0.5))
	hl.add_color_region("\"", "\"", Color(0.62, 0.86, 0.5))
	hl.add_color_region("'", "'", Color(0.62, 0.86, 0.5))
	hl.add_color_region("&\"", "\"", Color(0.62, 0.86, 0.5))
	for k in GdIndex.KEYWORDS:
		hl.add_keyword_color(k, NeonTheme.CYAN)
	for t in GdIndex.TYPES:
		hl.add_keyword_color(t, NeonTheme.PINK)
	for c in ClassDB.get_class_list():
		if not hl.has_keyword_color(c):
			hl.add_keyword_color(c, NeonTheme.PINK)
	if index:
		for c in index.class_names():
			hl.add_keyword_color(c, NeonTheme.PINK.lightened(0.15))
	return hl


## A file's colours: GDScript's, or shader code's (MorpheasShader).
func _highlighter_for(path: String) -> CodeHighlighter:
	return MorpheasShader.highlighter() if MorpheasShader.is_shader(path) else highlighter()


## The project's class names are known (GdIndex built): coloured as classes.
func index_ready() -> void:
	for p in docs:
		if (docs[p] as Doc).made != null:
			(docs[p] as Doc).made.syntax_highlighter = _highlighter_for(p)
	_fill_outline()


func _after_change(path: String) -> void:
	if not docs.has(path):
		return
	var d: Doc = docs[path]
	d.statements = {}
	if index and not MorpheasShader.is_shader(path):
		index.scan(path, d.text())
	_refresh_tabs()
	if path == current:
		_fill_outline()
	edited.emit(path)
	# (typing a name: its completions offered after two letters)
	var c := d.made
	if c != null and c.has_focus() and c.get_caret_count() == 1:
		var w := _word_before(c)
		if w.length() >= 2 and w.is_valid_identifier():
			c.request_code_completion()


func goto_line(line: int, path := "") -> void:
	if path != "" and path != current:
		open_file(path)
	var c := edit()
	if c == null or line < 1:
		return
	var l := clampi(line - 1, 0, c.get_line_count() - 1)
	c.unfold_line(l)
	c.set_caret_line(l)
	c.set_caret_column(c.get_line(l).length() - c.get_line(l).lstrip("\t ").length())
	c.center_viewport_to_caret()
	c.grab_focus()


# --- Outline ----------------------------------------------------------------------

func _fill_outline() -> void:
	if _outline == null:
		return
	_outline.clear()
	var d := doc()
	if d == null or d.made == null:
		return
	var tmp := GdIndex.new()
	tmp.scan(d.path, d.text())
	var f := _outline_filter.text.strip_edges().to_lower()
	var marks := {"func": "ƒ", "const": "C", "var": "v", "signal": "s", "enum": "E", "class": "▣"}
	var cols := {"func": NeonTheme.HEAD.lightened(0.2), "const": NeonTheme.INFO, "var": NeonTheme.TEXT, "signal": EditorIcons.GREEN, "enum": NeonTheme.PINK, "class": NeonTheme.PINK}
	var syms: Array = tmp.files.get(d.path, [])
	if MorpheasShader.is_shader(d.path):   # (a shader's: its uniforms, varyings, consts, structs and functions)
		marks.merge({"uniform": "U", "varying": "v", "struct": "S"})
		cols.merge({"uniform": NeonTheme.INFO, "varying": NeonTheme.TEXT, "struct": NeonTheme.PINK})
		syms = MorpheasShader.outline(d.text()).map(func(x): x["cls"] = ""; return x)
	for m in syms:
		var n := str(m["name"])
		if f != "" and not n.to_lower().contains(f):
			continue
		var label := "%s %s%s" % [marks.get(m["kind"], "·"), ("  " if str(m["cls"]) != "" else ""), n]
		var i := _outline.add_item(label)
		_outline.set_item_metadata(i, int(m["line"]))
		_outline.set_item_custom_fg_color(i, cols.get(m["kind"], NeonTheme.TEXT))
		var where := ("%s." % m["cls"]) if str(m["cls"]) != "" else ""
		_outline.set_item_tooltip(i, "%s %s%s %s\nline %d - click to go there" % [m["kind"], where, n, str(m["sig"]), int(m["line"])])
	if _outline.item_count == 0:
		var i := _outline.add_item("(no symbols)")
		_outline.set_item_metadata(i, 1)
		_outline.set_item_tooltip(i, "Nothing declared at the top of this file matches.")


# --- Completion and definitions -----------------------------------------------------

static func _word_before(c: CodeEdit) -> String:
	var line := c.get_line(c.get_caret_line())
	var col := c.get_caret_column()
	var s := col
	while s > 0 and (line[s - 1] == "_" or line.unicode_at(s - 1) > 127 or line[s - 1].is_valid_identifier() or line[s - 1].is_valid_int()):
		s -= 1
	return line.substr(s, col - s)


## The dotted name ending just before the caret's word: "EmpireKit.Mesher" in "EmpireKit.Mesher.bo|".
static func _chain_before(line: String, col: int) -> String:
	var s := col
	while s > 0 and (line[s - 1] == "_" or line[s - 1].is_valid_identifier() or line[s - 1].is_valid_int()):
		s -= 1
	if s == 0 or line[s - 1] != ".":
		return ""
	var e := s - 1
	var b := e
	while b > 0 and (line[b - 1] == "_" or line[b - 1] == "." or line[b - 1].is_valid_identifier() or line[b - 1].is_valid_int()):
		b -= 1
	return line.substr(b, e - b)


func _complete(c: CodeEdit, path: String) -> void:
	if MorpheasShader.is_shader(path):
		MorpheasShader.complete(c, path, text_of)
		return
	var line := c.get_line(c.get_caret_line())
	var col := c.get_caret_column()
	var chain := _chain_before(line, col)
	var prefix := _word_before(c).to_lower()
	var seen := {}
	var add := func(kind: int, name: String, insert := "", color := NeonTheme.TEXT) -> void:
		if seen.has(name) or (prefix != "" and not name.to_lower().begins_with(prefix) and not name.to_lower().contains(prefix)):
			return
		seen[name] = true
		c.add_code_completion_option(kind, name, insert if insert != "" else name, color)
	if chain != "":
		for m in members_of(path, c.text, chain, c.get_caret_line()):
			var k: int = {"func": CodeEdit.KIND_FUNCTION, "signal": CodeEdit.KIND_SIGNAL, "const": CodeEdit.KIND_CONSTANT, "enum": CodeEdit.KIND_ENUM,
				"class": CodeEdit.KIND_CLASS}.get(m[1], CodeEdit.KIND_MEMBER)
			add.call(k, str(m[0]), str(m[0]) + ("(" if m[1] == "func" else ""), NeonTheme.HEAD.lightened(0.2) if m[1] == "func" else NeonTheme.TEXT)
	else:
		for l in _locals(c.text, c.get_caret_line()):
			add.call(CodeEdit.KIND_VARIABLE, l)
		if index:
			for m in index.members(path):
				add.call(CodeEdit.KIND_FUNCTION if m["kind"] == "func" else CodeEdit.KIND_MEMBER, str(m["name"]), str(m["name"]) + ("(" if m["kind"] == "func" else ""))
			for n in index.class_names():
				add.call(CodeEdit.KIND_CLASS, n, n, NeonTheme.PINK)
		for k in GdIndex.KEYWORDS:
			add.call(CodeEdit.KIND_PLAIN_TEXT, k, k, NeonTheme.CYAN)
		for t in GdIndex.TYPES:
			add.call(CodeEdit.KIND_CLASS, t, t, NeonTheme.PINK)
		for f in GdIndex.GLOBAL_FUNCS:
			add.call(CodeEdit.KIND_FUNCTION, f, f + "(", NeonTheme.HEAD.lightened(0.2))
		if prefix.length() >= 2:
			for cl in ClassDB.get_class_list():
				add.call(CodeEdit.KIND_CLASS, cl, cl, NeonTheme.PINK)
	c.update_code_completion_options(true)


## The locals visible at `line` (0-based): params and vars above it, and the file's members.
static func _locals(text: String, line: int) -> Array:
	var out: Array = []
	var lines := text.split("\n")
	var re := RegEx.create_from_string("(?:var|const)\\s+([A-Za-z_]\\w*)|for\\s+([A-Za-z_]\\w*)\\s+in")
	var rp := RegEx.create_from_string("func\\s*[A-Za-z_]*\\s*\\(([^)]*)\\)")
	for i in range(line, -1, -1):
		var l: String = lines[i] if i < lines.size() else ""
		for m in re.search_all(l):
			var n := m.get_string(1) if m.get_string(1) != "" else m.get_string(2)
			if not n in out:
				out.append(n)
		var f := rp.search(l)
		if f and not l.begins_with("\t\t"):
			for p in f.get_string(1).split(","):
				var n := p.strip_edges().split(":")[0].split("=")[0].strip_edges()
				if n.is_valid_identifier() and not n in out:
					out.append(n)
			if not l.begins_with("\t"):
				break   # (the top of the function)
	return out


## [name, kind] of what `chain` (a class, a class.inner, a local of a known type) has.
func members_of(path: String, text: String, chain: String, line: int) -> Array:
	var out: Array = []
	var t := _type_of(text, chain, line)
	if t == "":
		return out
	var parts := t.split(".")
	var p := index.path_of(parts[0]) if index else ""
	if p == "" and index and not index.members(path, parts[0]).is_empty():
		p = path
		parts = [""] + Array(parts)
	if p != "":
		var cls := parts[parts.size() - 1] if parts.size() > 1 else ""
		var seen := {}
		var walk := p
		while walk != "" and not seen.has(walk):
			seen[walk] = true
			for m in index.members(walk, cls):
				out.append([m["name"], m["kind"]])
			if cls != "":
				break
			var b: String = index.bases.get(walk, "")
			if index.path_of(b) == "":
				t = b
				break
			walk = index.path_of(b)
		if cls != "" or not ClassDB.class_exists(t):
			return out
	if ClassDB.class_exists(t):
		for m in ClassDB.class_get_method_list(t):
			if not str(m["name"]).begins_with("_"):
				out.append([m["name"], "func"])
		for pr in ClassDB.class_get_property_list(t):
			if int(pr["usage"]) & PROPERTY_USAGE_EDITOR or int(pr["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				out.append([pr["name"], "var"])
		for s in ClassDB.class_get_signal_list(t):
			out.append([s["name"], "signal"])
		for k in ClassDB.class_get_integer_constant_list(t):
			out.append([k, "const"])
	return out


## The type `chain` names: itself (a class), or a local's / member's declared or built type.
func _type_of(text: String, chain: String, line: int) -> String:
	var head := chain.split(".")[0]
	if ClassDB.class_exists(head) or (index and index.path_of(head) != ""):
		return chain
	if chain.contains("."):
		return ""
	var lines := text.split("\n")
	var re := RegEx.create_from_string("\\b" + head + "\\s*(?::\\s*([A-Za-z_][\\w.]*)|:=\\s*([A-Za-z_][\\w.]*)\\.new\\(|:=\\s*([A-Za-z_][\\w.]*)\\()")
	for i in range(mini(line, lines.size() - 1), -1, -1):
		var m := re.search(lines[i])
		if m:
			for g in [1, 2, 3]:
				var t := m.get_string(g)
				if t != "" and (ClassDB.class_exists(t.split(".")[0]) or (index and (index.path_of(t.split(".")[0]) != "" or not index.members("", t).is_empty()))):
					return t
			return m.get_string(1) if m.get_string(1) != "" else m.get_string(2)
	return ""


## Where the symbol at (line, col) is defined: [path, line] or [].
func _definition(path: String, c: CodeEdit, word: String, line: int, col: int) -> Array:
	if line < 0:   # (Ctrl held over a word: where the mouse is)
		var lc := c.get_line_column_at_pos(Vector2i(c.get_local_mouse_pos()), false)
		if lc.y >= 0:
			line = lc.y
			col = lc.x
	if MorpheasShader.is_shader(path):
		return MorpheasShader.definition(path, c.text, word, line, text_of)
	if line >= 0:   # (a shader's path in a string - preload("res://shaders/...") - opens it)
		var sp := MorpheasShader.path_at(c.get_line(line), col)
		if sp != "":
			return [sp, 1]
	if index == null or word == "":
		return []
	var full := word
	if line >= 0:
		var l := c.get_line(line)
		var s := col
		while s > 0 and (l[s - 1] == "_" or l[s - 1].is_valid_identifier() or l[s - 1].is_valid_int()):
			s -= 1
		var chain := _chain_before(l, s + word.length()) if s > 0 and l[s - 1] == "." else ""
		if chain != "":
			var t := _type_of(c.text, chain, line)
			full = (t if t != "" else chain) + "." + word
	var hit := index.definition(path, full)
	if hit.is_empty() and not full.contains("."):
		# a local: its declaration above
		var lines := c.text.split("\n")
		var re := RegEx.create_from_string("(?:var|const)\\s+" + word + "\\b|for\\s+" + word + "\\s+in|func\\s*\\w*\\s*\\([^)]*\\b" + word + "\\b")
		for i in range(maxi(line, c.get_caret_line()), -1, -1):
			if i < lines.size() and re.search(lines[i]):
				return [path, i + 1]
	return hit


func _goto_definition(path: String, c: CodeEdit, word: String, line: int, col: int) -> void:
	var hit := _definition(path, c, word, line, col)
	if not hit.is_empty():
		goto_requested.emit(str(hit[0]), int(hit[1]))


## F12: the symbol under the caret.
func goto_definition_at_caret() -> void:
	var c := edit()
	if c == null:
		return
	var l := c.get_line(c.get_caret_line())
	var col := c.get_caret_column()
	var s := col
	while s > 0 and (l[s - 1] == "_" or l[s - 1].is_valid_identifier() or l[s - 1].is_valid_int()):
		s -= 1
	var e := col
	while e < l.length() and (l[e] == "_" or l[e].is_valid_identifier() or l[e].is_valid_int()):
		e += 1
	_goto_definition(current, c, l.substr(s, e - s), c.get_caret_line(), s)


# --- Line commands ------------------------------------------------------------------

## Ctrl+/: each caret's lines commented, or uncommented if they all were.
func toggle_comment() -> void:
	var c := edit()
	if c == null:
		return
	c.begin_complex_operation()
	for ci in c.get_caret_count():
		var a := c.get_selection_from_line(ci) if c.has_selection(ci) else c.get_caret_line(ci)
		var b := c.get_selection_to_line(ci) if c.has_selection(ci) else c.get_caret_line(ci)
		var all := true
		for l in range(a, b + 1):
			if c.get_line(l).strip_edges() != "" and not c.get_line(l).begins_with("#"):
				all = false
		for l in range(a, b + 1):
			var t := c.get_line(l)
			if all:
				c.set_line(l, t.substr(1) if t.begins_with("#") else t)
			elif t.strip_edges() != "":
				c.set_line(l, "#" + t)
	c.end_complex_operation()


# --- Find / replace -------------------------------------------------------------------

func open_find(replace := false) -> void:
	_find_bar.visible = true
	_replace.visible = true
	var c := edit()
	if c and c.has_selection() and not c.get_selected_text().contains("\n"):
		_find.text = c.get_selected_text()
	(_replace if replace else _find).grab_focus()
	(_replace if replace else _find).select_all()
	_search_lit()


## The matches of the find bar in `text`: [[from, to]...] (character offsets).
func matches(text: String) -> Array:
	var q := _find.text
	var out: Array = []
	if q == "" or not _find_bar.visible:
		return out
	var re := _regex_of()
	if re == null:
		return out
	for m in re.search_all(text):
		if m.get_end() > m.get_start():
			out.append([m.get_start(), m.get_end()])
	return out


func _regex_of() -> RegEx:
	var q := _find.text
	var pat := q if _regex.button_pressed else _escape(q)
	if _word.button_pressed:
		pat = "\\b" + pat + "\\b"
	if not _case.button_pressed:
		pat = "(?i)" + pat
	var re := RegEx.new()
	if re.compile(pat) != OK:
		return null
	return re


static func _escape(s: String) -> String:
	var out := ""
	for ch in s:
		out += ("\\" + ch) if ch in "\\^$.|?*+()[]{}" else ch
	return out


func _search_lit() -> void:
	var c: CodeEdit = doc().made if doc() != null else null   # (none made: nothing to light)
	if c == null:
		return
	var plain := _find_bar.visible and not _regex.button_pressed and _find.text != ""
	c.set_search_text(_find.text if plain else "")
	c.set_search_flags((TextEdit.SEARCH_MATCH_CASE if _case.button_pressed else 0) | (TextEdit.SEARCH_WHOLE_WORDS if _word.button_pressed else 0))
	c.queue_redraw()
	if _find_count:
		var n := matches(c.text).size() if _find_bar.visible and _find.text != "" else 0
		_find_count.text = "" if _find.text == "" or not _find_bar.visible else ("%d found" % n if n > 0 else "none")


## Offset <-> (line, column) in a CodeEdit's text.
static func _pos(c: CodeEdit, offset: int) -> Vector2i:
	var line := 0
	var acc := 0
	while line < c.get_line_count():
		var n := c.get_line(line).length() + 1
		if acc + n > offset:
			return Vector2i(line, offset - acc)
		acc += n
		line += 1
	return Vector2i(c.get_line_count() - 1, c.get_line(c.get_line_count() - 1).length())


static func _offset(c: CodeEdit, line: int, col: int) -> int:
	var acc := 0
	for l in line:
		acc += c.get_line(l).length() + 1
	return acc + col


func find_next(forward := true) -> bool:
	var c := edit()
	if c == null:
		return false
	var ms := matches(c.text)
	if ms.is_empty():
		return false
	var at := _offset(c, c.get_caret_line(), c.get_caret_column())
	var pick: Array = ms[0] if forward else ms[-1]
	if forward:
		for m in ms:
			if int(m[0]) >= at + (1 if c.has_selection() else 0):
				pick = m
				break
	else:
		var sel_from := _offset(c, c.get_selection_from_line(), c.get_selection_from_column()) if c.has_selection() else at
		for i in range(ms.size() - 1, -1, -1):
			if int(ms[i][0]) < sel_from:
				pick = ms[i]
				break
	var a := _pos(c, int(pick[0]))
	var b := _pos(c, int(pick[1]))
	c.remove_secondary_carets()
	c.select(a.x, a.y, b.x, b.y)
	c.set_caret_line(b.x)
	c.set_caret_column(b.y)
	c.center_viewport_to_caret()
	return true


func replace_one() -> void:
	var c := edit()
	if c == null or not c.has_selection():
		find_next(true)
		return
	var re := _regex_of()
	var sel := c.get_selected_text()
	var m := re.search(sel) if re else null
	if m == null or m.get_start() != 0 or m.get_end() != sel.length():
		find_next(true)
		return
	c.begin_complex_operation()
	c.insert_text_at_caret(re.sub(sel, _replace.text) if _regex.button_pressed else _replace.text)
	c.end_complex_operation()
	find_next(true)


## Every match replaced: one undo step. Returns how many.
func replace_all() -> int:
	var c := edit()
	if c == null:
		return 0
	var re := _regex_of()
	if re == null or _find.text == "":
		return 0
	var n := matches(c.text).size()
	if n == 0:
		return 0
	var out := re.sub(c.text, _replace.text if _regex.button_pressed else _replace.text.replace("$", "$$"), true)
	var line := c.get_caret_line()
	c.begin_complex_operation()
	c.select_all()
	c.insert_text_at_caret(out)
	c.end_complex_operation()
	c.set_caret_line(mini(line, c.get_line_count() - 1))
	_search_lit()
	return n


# --- Errors, breakpoints, the paused line ------------------------------------------

## The last compile's errors for `path`: [[line, message]...] marked in the gutter and listed.
func set_errors(path: String, errors: Array) -> void:
	if not docs.has(path):
		return
	var d: Doc = docs[path]
	if d.made == null:   # (no editor yet: marked in it when it's made)
		d.errors = errors
		if path == current:
			_show_errors()
		return
	var c := d.made
	for e in d.errors:
		var l := int(e[0]) - 1
		if l >= 0 and l < c.get_line_count():
			c.set_line_gutter_icon(l, ERR_GUTTER, null)
			c.set_line_background_color(l, Color(0, 0, 0, 0))
	d.errors = errors
	var icon := EditorIcons.get_icon("delete")
	for e in errors:
		var l := int(e[0]) - 1
		if l >= 0 and l < c.get_line_count():
			c.set_line_gutter_icon(l, ERR_GUTTER, icon)
			c.set_line_background_color(l, Color(1.0, 0.25, 0.2, 0.16))
	if path == current:
		_show_errors()


func _show_errors() -> void:
	var d := doc()
	if d == null or d.errors.is_empty():
		_errors.text = ""
		_errors.visible = false
		return
	_errors.visible = true
	_errors.text = "Line %d: %s%s" % [int(d.errors[0][0]), str(d.errors[0][1]), ("   (+%d more)" % (d.errors.size() - 1)) if d.errors.size() > 1 else ""]


## A breakpoint set in the gutter: kept on a statement (moved down to the next one).
func _breakpoint_toggled(path: String, line: int) -> void:
	var d: Doc = docs[path]
	var c := d.edit
	if c.is_line_breakpointed(line) and not d.statements.has(line + 1):
		c.set_block_signals(true)
		c.set_line_as_breakpoint(line, false)
		var n := line + 1
		while n < c.get_line_count() and not d.statements.has(n + 1):
			n += 1
		if n < c.get_line_count():
			c.set_line_as_breakpoint(n, true)
		c.set_block_signals(false)
	breakpoints_changed.emit(path)


## The breakpoints of `path`: their lines (1-based).
func breakpoints_of(path: String) -> Array:
	if not docs.has(path) or (docs[path] as Doc).made == null:
		return []
	return Array((docs[path] as Doc).edit.get_breakpointed_lines()).map(func(l): return int(l) + 1)


func set_breakpoint(path: String, line: int, on: bool) -> void:
	if not docs.has(path) or (not on and (docs[path] as Doc).made == null):
		return
	var c := (docs[path] as Doc).edit
	if line >= 1 and line <= c.get_line_count():
		c.set_line_as_breakpoint(line - 1, on)


## The paused line (1-based; 0: none) lit in `path`.
func set_executing(path: String, line: int) -> void:
	for p in docs:
		var c := (docs[p] as Doc).made
		if c != null:
			c.clear_executing_lines()
	if line > 0 and docs.has(path):
		if path != current:
			show_file(path)
		var c := (docs[path] as Doc).edit
		c.set_line_as_executing(line - 1, true)
		goto_line(line)


## Rewrites one line (1-based) of `path` as a single undo step (the inspector's edits of a constant).
func rewrite_line(path: String, line: int, text: String) -> void:
	if not docs.has(path):
		open_file(path)
	var c := (docs[path] as Doc).edit
	var l := line - 1
	if l < 0 or l >= c.get_line_count():
		return
	c.begin_complex_operation()
	c.select(l, 0, l, c.get_line(l).length())
	c.insert_text_at_caret(text)
	c.end_complex_operation()
	c.deselect()


# --- Keys ----------------------------------------------------------------------------

## CodeEdit's own editing keys with Ctrl (undo, redo, cut, paste, a caret at the next match): the text box's, not
## shortcuts of ours - only stopped while the file is locked (not editable).
const NATIVE_EDITS := [KEY_Z, KEY_Y, KEY_X, KEY_V, KEY_D]


## The editor's own shortcuts (Morpheas passes keys here while the code has focus): true if used.
func key(k: InputEventKey) -> bool:
	var c := edit()
	if c == null:
		return false
	var edits := ["code_comment", "code_replace", "code_duplicate", "code_lines_up", "code_lines_down"]
	if not c.editable and (edits.any(func(id): return Keybinds.pressed_repeat(k, id))
			or (k.ctrl_pressed and k.keycode in NATIVE_EDITS)):
		return true   # (a locked file: nothing changes it - these keys would)
	# (the keys: Keybinds' actions - Settings > Controls)
	if Keybinds.pressed(k, "code_comment"):
		toggle_comment()
		return true
	if Keybinds.pressed(k, "code_find"):
		open_find(false)
		return true
	if Keybinds.pressed(k, "code_replace"):
		open_find(true)
		return true
	if Keybinds.pressed(k, "code_outline"):
		toggle_outline()
		return true
	if Keybinds.pressed_repeat(k, "code_duplicate"):
		c.duplicate_lines()
		return true
	if Keybinds.pressed_repeat(k, "code_lines_up"):
		c.move_lines_up()
		return true
	if Keybinds.pressed(k, "code_wrap"):
		toggle_wrap()
		return true
	if Keybinds.pressed_repeat(k, "code_lines_down"):
		c.move_lines_down()
		return true
	if Keybinds.pressed(k, "code_definition"):
		goto_definition_at_caret()
		return true
	if Keybinds.pressed(k, "code_peek"):
		load(PEEK).peek_at_caret(self, c)
		return true
	if k.keycode == KEY_ESCAPE and c.get_node_or_null("Peek") != null:
		load(PEEK).close(c)
		return true
	if k.keycode == KEY_ESCAPE and _find_bar.visible:
		_find_bar.visible = false
		_search_lit()
		c.grab_focus()
		return true
	return false


## The CodeEdit: indent guides drawn (no tooltips over the code).
class Editor:
	extends CodeEdit
	var owner_code: MorpheasCode

	func _draw() -> void:
		if not has_meta("peek_menu") and owner_code:   # (an editor made before Peek Definition: its menu item, once)
			(func(): load(MorpheasCode.PEEK).install(owner_code, self)).call_deferred()
		var first := get_first_visible_line()
		var last := mini(get_last_full_visible_line() + 1, get_line_count() - 1)
		var col := Color(1.0, 0.7, 0.35, 0.13)
		var lh := float(get_line_height())
		for l in range(first, last + 1):
			var t := get_line(l)
			var tabs := 0
			while tabs < t.length() and t[tabs] == "\t":
				tabs += 1
			if t.strip_edges() == "":
				continue
			for k in range(1, tabs):
				var r := get_rect_at_line_column(l, k)
				if r.position.x < 0:
					continue
				draw_line(Vector2(r.position.x + 1, r.position.y), Vector2(r.position.x + 1, r.position.y + lh * (get_line_wrap_count(l) + 1)), col, 1.0)
