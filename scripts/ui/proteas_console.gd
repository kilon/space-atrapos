extends VBoxContainer
## The console's third tab: Proteas's REPL (Proteas is the game's own GDScript - the Archive's Proteas book). Type GDScript
## below, Enter runs it (Shift+Enter: a new line; Up / Down: what you typed before) - the last expression's value printed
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
	name = "ProteasConsole"
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 3)
	_out = RichTextLabel.new()
	_out.bbcode_enabled = true
	_out.scroll_following = true
	_out.selection_enabled = true
	_out.size_flags_vertical = SIZE_EXPAND_FILL
	_out.mouse_filter = MOUSE_FILTER_STOP
	_out.tooltip_text = "What you ran and what it gave back."
	_out.add_theme_font_override("normal_font", NeonTheme.code_font())
	_out.add_theme_font_size_override("normal_font_size", 14)
	add_child(_out)
	_in = CodeEdit.new()
	_in.name = "Input"
	_in.custom_minimum_size.y = 34
	_in.placeholder_text = "Proteas"
	_in.tooltip_text = "Proteas (GDScript), run as you type it: Enter runs it, Shift+Enter a new line, Up / Down what you typed before,\nEsc gives the keys back to the game. A var at the top lasts to the next run; Game.help() lists what Game can do."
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
		_in.grab_focus()


## Whether you're typing in it (the console is big then: GameLog._fit).
func is_focused() -> bool:
	return _in != null and _in.has_focus()


## The console sized again: big while you type, its own size when you're done.
func _refit() -> void:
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
	if k.keycode == KEY_ESCAPE:
		_in.release_focus()
		accept_event()
	elif (k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER) and not k.shift_pressed:
		accept_event()
		var code := _in.text.strip_edges()
		if code != "":
			_in.text = ""
			_at = -1
			run(code)
	elif k.keycode == KEY_UP and _in.get_caret_line() == 0 and not history.is_empty():
		accept_event()
		_at = history.size() - 1 if _at < 0 else maxi(0, _at - 1)
		_in.text = str(history[_at])
	elif k.keycode == KEY_DOWN and _in.get_caret_line() == _in.get_line_count() - 1 and _at >= 0:
		accept_event()
		_at += 1
		if _at >= history.size():
			_at = -1
			_in.text = ""
		else:
			_in.text = str(history[_at])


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
	history.append(code)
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
