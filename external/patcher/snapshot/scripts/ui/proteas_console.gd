extends VBoxContainer
## The console's third tab: Proteas's REPL (Proteas is the game's own GDScript - the Archive's Proteas book). Type GDScript
## below, Enter runs it (Shift+Enter: a new line; Up / Down: what you typed before; completion the fish shell's way - below) - the last expression's value printed
## under it; a `var x := 1` at the top keeps x for the lines after; Game is the game (Game.help() lists it all). Esc gives the keys
## back to the game. No class_name (made by GameLog by path: live reload).

const RUN := "res://scripts/proteas/pt_run.gd"
const EDITOR := "res://scripts/editor/proteas_editor.gd"

## What was typed (the session's, every scene's console the same) and the output so far.
static var history: Array = []
static var lines: Array = []

var _out: RichTextLabel
var _in: CodeEdit
var _at := -1   # (walking the history: -1 not)


func _ready() -> void:
	load_history()
	name = "ProteasConsole"
	set_meta("no_tip", true)   # (no tooltips anywhere in the console)
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 3)
	_out = RichTextLabel.new()
	_out.bbcode_enabled = true
	_out.scroll_following = true
	_out.selection_enabled = true
	_out.size_flags_vertical = SIZE_EXPAND_FILL
	_out.mouse_filter = MOUSE_FILTER_STOP
	_out.set_meta("no_tip", true)   # (a bare work area, no tooltip - the user's call)
	_out.add_theme_font_override("normal_font", NeonTheme.code_font())
	_out.add_theme_font_size_override("normal_font_size", 14)
	add_child(_out)
	_in = CodeEdit.new()
	_in.name = "Input"
	_in.custom_minimum_size.y = 34
	_in.placeholder_text = "Proteas"
	_in.set_meta("no_tip", true)
	_in.caret_blink = true
	_in.scroll_fit_content_height = true
	_in.add_theme_font_override("font", NeonTheme.code_font())
	_in.add_theme_font_size_override("font_size", 14)
	_in.syntax_highlighter = load(EDITOR).highlighter(false)
	_in.gui_input.connect(_key)
	_in.focus_entered.connect(_refit)
	_in.focus_exited.connect(_refit)
	add_child(_in)
	if lines.is_empty():
		lines.append("[color=#c89060]Proteas - the game's GDScript. Try: Game.credits()   Game.say(\"hello\")   var n := 5   Game.help()[/color]")
	_out.append_text("\n".join(lines))


func focus() -> void:
	if _in:
		_ensure_completion()
		_in.grab_focus()


## Whether you're typing in it (the console is big then: GameLog._fit).
func is_focused() -> bool:
	return _in != null and _in.has_focus()


## The console sized again: big while you type, its own size when you're done.
func _refit() -> void:
	if not is_focused() and get_node_or_null("Pager") != null:
		get_node("Pager").hide()
	var n: Node = get_parent()
	while n != null and not n.has_method("_fit"):
		n = n.get_parent()
	if n != null:
		n.call_deferred("_fit")


## Typing: every key is the console's - none reaches the game's shortcuts or controls (the user: "all keyboard input
## should go to the console"; the held controls read Input themselves - Keybinds.typing() stops them).
func _shortcut_input(e: InputEvent) -> void:
	if e is InputEventKey and is_focused():
		get_viewport().set_input_as_handled()


func _key(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k == null or not k.pressed:
		return
	_ensure_completion()
	if completing() and k.keycode in [KEY_UP, KEY_DOWN] and not _pager().get_meta("browsing", false):
		_pager().hide()   # (the list opened by itself as you typed: the arrows are the history's, the fish shell's way -
		                  #  only a list opened with Tab takes them)
	if completing() and _pager_key(k):
		accept_event()
		return
	if _fish_key(k):
		accept_event()
		return
	if k.keycode == KEY_ESCAPE:
		_in.release_focus()
		accept_event()
	elif (k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER) and not k.shift_pressed:
		accept_event()
		var code := _in.text.strip_edges()
		if code != "":
			_set_text("")
			_at = -1
			run(code)
	elif k.keycode == KEY_UP and _in.get_caret_line() == 0 and not history.is_empty():
		accept_event()
		_walk(-1)
	elif k.keycode == KEY_DOWN and _in.get_caret_line() == _in.get_line_count() - 1 and _at >= 0:
		accept_event()
		_walk(1)


# --- Auto-completion, the fish shell's way (scripts/proteas/pt_complete.gd) ---------------------------------------------
# As you type, the rest of what you probably mean shows greyed after the caret - the newest line in the history that
# starts with what you've typed, else the first name that fits; → / End / Ctrl+F / Ctrl+E take it all, Alt+→ / Alt+F /
# Ctrl+→ one word of it. Tab completes: the one name that fits, else what all the names that fit share, else the list of
# them. Up / Down walk the history lines holding what you'd typed (all of it when nothing). State in metas (live reload).

const COMPLETE := "res://scripts/proteas/pt_complete.gd"
const GHOST := Color(0.6, 0.62, 0.68, 0.75)


## The input's completion turned on (here, not in _ready: a console from before it - live reload - gets it too).
func _ensure_completion() -> void:
	if _in == null:
		return
	if not _in.has_meta("completion"):
		_in.set_meta("completion", true)
		_in.code_completion_enabled = true
		_in.code_completion_requested.connect(_complete)
		_in.text_changed.connect(_maybe_complete)
	if not _in.has_meta("fish"):
		_in.set_meta("fish", true)
		_in.code_completion_prefixes = []   # (no list popping up by itself: Tab asks for it)
		_in.caret_changed.connect(_suggest)
		_in.draw.connect(_draw_suggestion)
	_in.code_completion_enabled = false   # (Godot's own list spills out of the window: ours - the pager - instead)


## Whether the completion list is up.
func completing() -> bool:
	var p := get_node_or_null("Pager") as ItemList
	return p != null and p.visible


## Typed: a history walk ends when you change its line; the suggestion made again.
func _maybe_complete() -> void:
	if _at >= 0 and _at < history.size() and _in.text != str(history[_at]):
		_at = -1
	_suggest()
	var quiet := _in.has_meta("quiet_text") and str(_in.get_meta("quiet_text")) == _in.text
	if _in.has_meta("quiet_text"):
		_in.remove_meta("quiet_text")
	if quiet:
		_pager().hide()   # (a line put in whole - the history, a suggestion taken: no list)
		return
	if _fix_case():
		return   # (the name rewritten in its case: its own text_changed carries on)
	var before := _before_caret()
	var m := RegEx.create_from_string("([A-Za-z_][A-Za-z_0-9]*)$").search(before)
	if before.ends_with(".") or m != null and not m.get_string(1)[0].is_valid_int():
		_complete()   # (the list as you type a name: what fits, case aside)
	elif completing():
		_pager().hide()


## As you type: a name that only fits in another case is written in that case at once ("g" -> "G" for Game) - unless
## one fits in the case typed, or it's a new name being declared (after var, const, func, for...). True when it rewrote.
func _fix_case() -> bool:
	var before := _before_caret()
	var m := RegEx.create_from_string("(^|[^A-Za-z_0-9.])((?:[A-Za-z_][A-Za-z_0-9]*\\.)*)([A-Za-z_][A-Za-z_0-9]*)$").search(before)
	if m == null:
		return false
	var pre := m.get_string(3)
	var head := before.substr(0, m.get_start(2)).strip_edges(false, true)
	if RegEx.create_from_string("(^|\\W)(var|const|func|for|class|signal|enum|class_name|extends|static)$").search(head) != null:
		return false   # (a new name: yours to spell)
	var o: Dictionary = load(COMPLETE).options(before)
	var items: Array = o["items"]
	if items.is_empty() or str(o["prefix"]) != pre:
		return false
	for it in items:
		if str(it[0]).begins_with(pre):
			return false   # (one fits as typed)
	var to := str(items[0][0]).left(pre.length())
	if to == pre or to.to_lower() != pre.to_lower():
		return false
	_put(to, pre.length())
	return true


## The greyed rest after the caret ("" none): only with the caret at the end of what's typed. Matched case aside:
## taking it puts in the whole line as it was written (`sugg_full`).
func suggestion() -> String:
	return str(_in.get_meta("sugg", "")) if _in != null and _in.has_meta("sugg") else ""


func _suggest() -> void:
	if _in == null:
		return
	var t := _in.text
	var low := t.to_lower()
	var rest := ""
	var full := ""
	var last := _in.get_line_count() - 1
	if t.strip_edges() != "" and _in.get_caret_line() == last and _in.get_caret_column() == _in.get_line(last).length():
		for i in range(history.size() - 1, -1, -1):
			var h := str(history[i])
			if h.to_lower().begins_with(low) and h.length() > t.length():
				full = h
				break
		if full == "":
			var o: Dictionary = load(COMPLETE).options(t)
			var pre := str(o["prefix"])
			if pre != "":
				for exact in [true, false]:   # (a name in the case typed first, then any case)
					for it in o["items"]:
						var n := str(it[0])
						if full == "" and n.length() > pre.length() and (n.begins_with(pre) if exact else n.to_lower().begins_with(pre.to_lower())):
							full = t.left(t.length() - pre.length()) + n
		rest = full.substr(t.length())
	_in.set_meta("sugg_full", full)
	if rest != suggestion():
		_in.set_meta("sugg", rest)
		_in.queue_redraw()


## Drawn on the input after its text: the suggestion's first line, greyed.
func _draw_suggestion() -> void:
	var rest := suggestion()
	if rest == "":
		return
	var at := _in.get_caret_draw_pos()   # (the caret's at the end: a suggestion shows only then)
	var font := _in.get_theme_font("font")
	var fs := _in.get_theme_font_size("font_size")
	var shown := rest.get_slice("\n", 0) + (" …" if rest.contains("\n") else "")
	_in.draw_string(font, Vector2(at.x, at.y - font.get_descent(fs)), shown, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, GHOST)


## The fish keys: true when the key was one (taken).
func _fish_key(k: InputEventKey) -> bool:
	var rest := suggestion()
	var all := k.keycode in [KEY_RIGHT, KEY_END] and not k.alt_pressed and not k.ctrl_pressed and not k.shift_pressed \
		or k.ctrl_pressed and k.keycode in [KEY_F, KEY_E] and not k.alt_pressed
	var word := k.alt_pressed and k.keycode in [KEY_RIGHT, KEY_F] or k.ctrl_pressed and k.keycode == KEY_RIGHT
	if rest != "" and all:
		_take(rest.length())
		return true
	if rest != "" and word:
		var m := RegEx.create_from_string("^[^A-Za-z_0-9]*[A-Za-z_0-9]*").search(rest)
		_take(m.get_string().length() if m and m.get_string() != "" else 1)
		return true
	if k.keycode == KEY_TAB and not k.shift_pressed and not k.ctrl_pressed and not k.alt_pressed:
		_tab()
		return true
	return false


## `n` letters of the suggestion taken - what's typed written as the suggestion has it (its case).
func _take(n: int) -> void:
	var full := str(_in.get_meta("sugg_full", "")) if _in.has_meta("sugg_full") else _in.text + suggestion()
	_set_text(full.left(_in.text.length() + n))


## A name put in for the `cut` letters typed before the caret (so their case becomes the name's).
func _put(name: String, cut: int) -> void:
	var line := _in.get_caret_line()
	var col := _in.get_caret_column()
	if cut > 0:
		_in.remove_text(line, maxi(0, col - cut), line, col)
		_in.set_caret_column(maxi(0, col - cut))
	_in.insert_text_at_caret(name)


## Tab: the one name that fits, else the part all of them share, else their list.
func _tab() -> void:
	var before := _before_caret()
	var o: Dictionary = load(COMPLETE).options(before)
	var items: Array = o["items"]
	var pre := str(o["prefix"])
	if items.is_empty():
		return
	if items.size() == 1:
		_put(str(items[0][0]) + ("(" if items[0][1] == "func" else ""), pre.length())
		return
	var common := str(items[0][0])
	for it in items:
		var n := str(it[0])
		var i := 0
		while i < common.length() and i < n.length() and common[i].to_lower() == n[i].to_lower():
			i += 1
		common = common.left(i)
	if common.length() > pre.length() or common.length() == pre.length() and common != pre:
		_put(common, pre.length())   # (what they share - in their case: "ga" -> "Ga")
	else:
		_complete()
		_pager().set_meta("browsing", true)   # (opened with Tab: the arrows walk it)


func _before_caret() -> String:
	var before := ""
	for i in _in.get_caret_line():
		before += _in.get_line(i) + "\n"
	return before + _in.get_line(_in.get_caret_line()).substr(0, _in.get_caret_column())


func _set_text(t: String) -> void:
	_in.set_meta("quiet_text", t)
	_in.text = t
	_in.set_caret_line(_in.get_line_count() - 1)
	_in.set_caret_column(_in.get_line(_in.get_line_count() - 1).length())
	_suggest()


## Up (-1) / Down (+1) through the history lines that hold what was typed before the walk began.
func _walk(dir: int) -> void:
	if _at < 0:
		_in.set_meta("search", _in.text)
	var find := str(_in.get_meta("search", "")) if _in.has_meta("search") else ""
	var i := (history.size() if _at < 0 else _at) + dir
	var cur := _in.text
	while i >= 0 and i < history.size():
		var h := str(history[i])
		if (find == "" or h.contains(find)) and h != cur and history.rfind(h) == i:   # (nothing typed: every line - "".contains is false)   # (each line once: its newest place)
			_at = i
			_set_text(h)
			return
		i += dir
	if dir > 0:
		_at = -1
		_set_text(find)


## The list (the pager) filled and shown: what can follow the text before the caret (Game's API and objects, your
## variables, the engine's); closed when nothing fits.
func _complete() -> void:
	var o: Dictionary = load(COMPLETE).options(_before_caret())
	var p := _pager()
	var was := p.get_item_text(p.get_selected_items()[0]) if p.visible and not p.get_selected_items().is_empty() else ""
	if not p.visible:
		p.set_meta("browsing", false)   # (newly opened: by typing, till Tab says otherwise)
	p.clear()
	for it in o["items"]:
		var n := str(it[0])
		var i := p.add_item(n + ("()" if it[1] == "func" else ""))
		p.set_item_metadata(i, [n + ("(" if it[1] == "func" else ""), str(o["prefix"]).length()])
		p.set_item_tooltip_enabled(i, false)
		if p.get_item_text(i) == was:
			p.select(i)
	if p.item_count == 0 or p.item_count == 1 and str(o["items"][0][0]) == str(o["prefix"]):
		p.hide()   # (nothing fits, or the name's typed out already)
		return
	if p.get_selected_items().is_empty():
		var first := 0
		for i in p.item_count:   # (the first in the case typed, else the first)
			if p.get_item_text(i).begins_with(str(o["prefix"])):
				first = i
				break
		p.select(first)
	_place_pager(p)
	p.show()
	p.ensure_current_is_visible()


## The pager: made when missing (a child found by name - live reload), drawn on top, never inside the input's clip.
func _pager() -> ItemList:
	var p := get_node_or_null("Pager") as ItemList
	if p != null:
		return p
	p = ItemList.new()
	p.name = "Pager"
	p.top_level = true
	p.visible = false
	p.focus_mode = Control.FOCUS_NONE
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.z_index = 100
	p.set_meta("no_tip", true)
	p.add_theme_font_override("font", NeonTheme.code_font())
	p.add_theme_font_size_override("font_size", 14)
	p.item_clicked.connect(func(i: int, _at_pos: Vector2, _b: int) -> void: _pick(i))
	add_child(p)
	return p


const PAGER_ROWS := 12


## Sized to its names (12 rows before it scrolls) and put by the caret - above it when there's room, else below - inside the window.
func _place_pager(p: ItemList) -> void:
	var font := p.get_theme_font("font")
	var fs := p.get_theme_font_size("font_size")
	var w := 0.0
	for i in p.item_count:
		w = maxf(w, font.get_string_size(p.get_item_text(i), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var row := font.get_height(fs) + float(p.get_theme_constant("v_separation"))
	var pad := p.get_theme_stylebox("panel").get_minimum_size()
	var vr := get_viewport_rect().size
	var size := Vector2(minf(w + 30.0 + pad.x, vr.x - 16.0), minf(row * mini(p.item_count, PAGER_ROWS) + pad.y + 2.0, vr.y - 16.0))
	var caret := _in.get_global_transform() * _in.get_caret_draw_pos()
	var box := _in.get_global_rect()
	var pos := Vector2(caret.x - 8.0, box.position.y - size.y - 2.0)   # (above the input)
	if pos.y < 8.0:
		pos.y = box.end.y + 2.0   # (below it)
	pos.x = clampf(pos.x, 8.0, vr.x - size.x - 8.0)
	pos.y = clampf(pos.y, 8.0, vr.y - size.y - 8.0)
	p.size = size
	p.global_position = pos


## The pager's keys: Tab takes the one chosen, Down the next, Shift+Tab / Up the one before, Page keys a page, Enter / → takes it, Esc closes.
func _pager_key(k: InputEventKey) -> bool:
	var p := _pager()
	var at := p.get_selected_items()[0] if not p.get_selected_items().is_empty() else 0
	var go := 0
	match k.keycode:
		KEY_TAB:
			p.set_meta("browsing", true)
			if not k.shift_pressed:
				_pick(at)   # (Tab completes: the name chosen, written in its own case)
				return true
			go = -1
		KEY_DOWN:
			go = 1
		KEY_UP:
			go = -1
		KEY_PAGEDOWN:
			go = PAGER_ROWS
		KEY_PAGEUP:
			go = -PAGER_ROWS
		KEY_ENTER, KEY_KP_ENTER, KEY_RIGHT:
			_pick(at)
			return true
		KEY_ESCAPE:
			p.hide()
			return true
		_:
			return false
	var n := p.item_count
	var to := posmod(at + go, n) if absi(go) == 1 else clampi(at + go, 0, n - 1)
	p.select(to)
	p.ensure_current_is_visible()
	return true


## A name from the list put in at the caret.
func _pick(i: int) -> void:
	var p := _pager()
	if i < 0 or i >= p.item_count:
		return
	var m: Array = p.get_item_metadata(i)
	p.hide()
	_put(str(m[0]), int(m[1]))
	_in.grab_focus()


func _shown(v: Variant) -> void:
	say(_esc(str(v)))


func _exit_tree() -> void:
	var game: GDScript = load("res://scripts/proteas/pt_game.gd")
	if game.get("out") == Callable(self, "_shown"):
		game.set("out", Callable())


func say(bb: String) -> void:
	lines.append(bb)
	if lines.size() > 400:
		lines = lines.slice(lines.size() - 300)
	if _out:
		_out.append_text("\n" + bb)


static func _esc(t: String) -> String:
	return t.replace("[", "[lb]")


func run(code: String) -> void:
	remember(code)
	say("[color=#ffb060]> [/color]" + _esc(code.replace("\n", "\n  ")))
	var game: GDScript = load("res://scripts/proteas/pt_game.gd")
	game.set("out", _shown)
	var R: GDScript = load(RUN)
	var r: Dictionary = await R.eval(code)
	if r["ok"]:
		if r["value"] != null:
			say("[color=#8fd8ff]" + _esc(_show(r["value"])) + "[/color]")
	else:
		var where := " (line %d)" % int(r["line"]) if int(r["line"]) > 0 and code.contains("\n") else ""
		say("[color=#ff7060]" + _esc(str(r["error"]) + where) + "[/color]")


static func _show(v: Variant) -> String:
	if v is String:
		return "\"" + v + "\""
	var t := str(v)
	return t.substr(0, 2000) + ("…" if t.length() > 2000 else "")


# --- The history kept between sessions (the fish shell's way: a file, each line once - a repeat moves to the newest).
# One JSON string a line (an entry may hold several lines). ------------------------------------------------------------
const HISTORY_FILE := "user://proteas_history.txt"
const HISTORY_MAX := 1000


## The file's lines put before this session's (once a run - an Engine meta, so a live reload doesn't read it again).
static func load_history() -> void:
	if Engine.has_meta("proteas_history_read"):
		return
	Engine.set_meta("proteas_history_read", true)
	var f := FileAccess.open(HISTORY_FILE, FileAccess.READ)
	if f == null:
		return
	var old: Array = []
	while not f.eof_reached():
		var l := f.get_line()
		if l == "":
			continue
		var v: Variant = JSON.parse_string(l)
		if v is String and v != "":
			old.erase(v)
			old.append(v)
	for h in history:
		old.erase(h)
		old.append(h)
	history.assign(old.slice(maxi(0, old.size() - HISTORY_MAX)))


## A line run: the newest in the history (an earlier copy dropped) and in the file.
static func remember(code: String) -> void:
	load_history()
	history.erase(code)
	history.append(code)
	if history.size() > HISTORY_MAX:
		history.assign(history.slice(history.size() - HISTORY_MAX))
	var f := FileAccess.open(HISTORY_FILE, FileAccess.WRITE)
	if f == null:
		return
	for h in history:
		f.store_line(JSON.stringify(h))
