extends TestCase
## The in-game Proteas console (the console's Proteas tab): ~ opens it focused, twice as wide and three times as tall
## while you type; every key is its own then (no game shortcut, no held control); Esc gives the keys back and shrinks it.


func _console() -> Array:
	var hud := Control.new()
	hud.size = Vector2(1600, 900)
	tree.root.add_child(hud)
	var log := GameLog.new()
	hud.add_child(log)
	await tree.process_frame
	log.place(Vector2(440, 220))
	return [hud, log]


static func _key(code: Key, uni := 0) -> InputEventKey:
	var k := InputEventKey.new()
	k.keycode = code
	k.physical_keycode = code
	k.unicode = uni
	k.pressed = true
	return k


func test_tilde_opens_big_esc_shrinks() -> void:
	var made := await _console()
	var hud: Control = made[0]
	var log: GameLog = made[1]
	var was_tab := GameLog.tab
	GameLog.tab = "events"
	log.show_tab("events")
	await tree.process_frame
	var small := log.size
	check(Keybinds.keys_text("console") != "", "the console has a key")
	# ~ (the "console" key): the Proteas tab, its input focused, the console big
	log._unhandled_key_input(_key(KEY_QUOTELEFT, 96))
	await tree.process_frame
	await tree.process_frame
	check_eq(GameLog.tab, "proteas", "the Proteas tab shown")
	check(log.typing_in(), "its input focused")
	check(Keybinds.typing(), "the keyboard is a text field's (the held controls ignore it)")
	check(absf(log.size.x - small.x * 2.0) < 2.0 and absf(log.size.y - small.y * 3.0) < 2.0, "twice as wide, three times as tall (%s from %s)" % [log.size, small])
	# typing: a key that would be the game's (L, a toolbar digit) goes nowhere but the console
	var pt: Node = log.find_child("ProteasConsole", true, false)
	var k := _key(KEY_L, 108)
	pt.call("_shortcut_input", k)
	check(tree.root.is_input_handled(), "a key while typing: handled - no game shortcut sees it")
	# Esc: the keys back to the game, its own size again
	var esc := _key(KEY_ESCAPE)
	(pt.get("_in") as CodeEdit).gui_input.emit(esc)
	await tree.process_frame
	await tree.process_frame
	check(not log.typing_in() and not Keybinds.typing(), "Esc: not typing any more")
	check(absf(log.size.x - small.x) < 2.0 and absf(log.size.y - small.y) < 2.0, "its own size again (%s)" % log.size)
	GameLog.tab = was_tab
	hud.queue_free()
	await tree.process_frame


## Auto-completion (TODO Proteas 4): after Game. its API and objects, after Game.Player. its members, after a workspace
## variable its value's members, with no dot your variables and Game; the console's list filled from it.
func test_completion() -> void:
	var C: GDScript = load("res://scripts/proteas/pt_complete.gd")
	var names := func(before: String) -> Array: return (C.options(before)["items"] as Array).map(func(i): return i[0])
	check("credits" in names.call("Game.") and "Player" in names.call("Game."), "Game.: its functions and objects")
	check_eq(names.call("Game.cr"), ["credits"], "Game.cr: credits alone")
	check("Credits" in names.call("Game.Player.") and "Give" in names.call("Game.Player."), "Game.Player.: TPlayer's members")
	check("Repair" in names.call("Game.Player.Ship."), "Game.Player.Ship.: TShip's members")
	var R: GDScript = load("res://scripts/proteas/pt_run.gd")
	R.env.clear()
	var r: Dictionary = await R.eval("var node = Node3D.new()")
	check(r["ok"], "a workspace variable (%s)" % str(r))
	check("node" in names.call("no"), "a workspace variable offered")
	check("global_position" in names.call("node.glo"), "its value's members (Node3D's)")
	check("Game" in names.call("Ga"), "Game offered")
	check_eq(names.call("ga")[0], "Game", "ga: Game first (before Galaxy)")
	check_eq(names.call("Ga")[0], "Game", "Ga: Game first")
	check(names.call("Game.say(\"Ga").is_empty(), "nothing inside a string")
	if R.env.get("node") is Node:
		(R.env["node"] as Node).free()
	R.env.clear()
	# the console fills its list from it
	var made := await _console()
	var log: GameLog = made[1]
	log.open_console()
	await tree.process_frame
	var pt: Node = log.find_child("ProteasConsole", true, false)
	var inp: CodeEdit = pt.get("_in")
	inp.text = "Game.Pla"
	inp.set_caret_column(8)
	pt.call("_complete")
	var pager: ItemList = pt.get_node("Pager")
	var opts: Array = range(pager.item_count).map(func(i): return pager.get_item_text(i))
	check("Planet" in opts and "Planets" in opts and "Player" in opts, "the console's list: %s" % str(opts))
	# the list stays inside the window
	var box := Rect2(pager.global_position, pager.size)
	check(tree.root.get_visible_rect().encloses(box), "the list inside the window (%s in %s)" % [box, tree.root.get_visible_rect()])
	inp.gui_input.emit(_key(KEY_ENTER))
	check(inp.text.begins_with("Game.Pla") and inp.text.length() > 8 and not pager.visible, "Enter takes a name: %s" % inp.text)
	inp.release_focus()
	(made[0] as Node).queue_free()
	await tree.process_frame


## Completion the fish shell's way: the greyed suggestion (history first, then names), → takes it, Alt+→ a word, Tab
## completes the one name / the shared part / opens the list, Up walks the history lines holding what was typed.
func test_fish_completion() -> void:
	var made := await _console()
	var log: GameLog = made[1]
	log.open_console()
	await tree.process_frame
	var pt: Node = log.find_child("ProteasConsole", true, false)
	var inp: CodeEdit = pt.get("_in")
	var H: Array = pt.get("history")
	var was := H.duplicate()
	H.clear()
	H.append_array(["Game.say(\"hello world\")", "var n := 5", "Game.credits()"])
	var type := func(t: String) -> void:
		inp.text = t
		inp.set_caret_column(t.length())
		pt.call("_suggest")
	type.call("Game.s")
	check_eq(pt.call("suggestion"), "ay(\"hello world\")", "from the history first")
	var alt := _key(KEY_RIGHT)
	alt.alt_pressed = true
	inp.gui_input.emit(alt)
	check_eq(inp.text, "Game.say", "Alt+→: one word of it")
	inp.gui_input.emit(_key(KEY_RIGHT))
	check_eq(inp.text, "Game.say(\"hello world\")", "→: all of it")
	type.call("Game.Play")
	check_eq(pt.call("suggestion"), "er", "else the first name that fits")
	type.call("Game.cr")
	inp.gui_input.emit(_key(KEY_TAB))
	check_eq(inp.text, "Game.credits(", "Tab: the one name that fits")
	type.call("Game.Pla")
	inp.gui_input.emit(_key(KEY_TAB))
	check(inp.text.begins_with("Game.Pla"), "Tab with several: the shared part (%s)" % inp.text)
	pt.get_node("Pager").hide()
	# case aside: what's typed takes the name's case
	type.call("Game.CRE")
	inp.gui_input.emit(_key(KEY_TAB))
	check_eq(inp.text, "Game.credits(", "Tab, any case: credits")
	type.call("game.s")
	check_eq(pt.call("suggestion"), "ay(\"hello world\")", "the history, any case")
	inp.gui_input.emit(_key(KEY_END))
	check_eq(inp.text, "Game.say(\"hello world\")", "taken as it was written")
	type.call("Game.cREd")
	inp.gui_input.emit(_key(KEY_RIGHT))
	check_eq(inp.text, "Game.credits()", "any case: the history line, written as it was")
	var kept := H.duplicate()
	H.clear()
	type.call("ga")
	check_eq(pt.call("suggestion"), "me", "ga: Game")
	inp.gui_input.emit(_key(KEY_RIGHT))
	check_eq(inp.text, "Game", "taken: Game, its case")
	# the case fixed as you type: no key needed
	type.call("ga")
	pt.call("_maybe_complete")
	check_eq(inp.text, "Ga", "ga: Ga at once (Game - g alone could be give(), group()...)")
	type.call("Game.Player.cre")
	pt.call("_maybe_complete")
	check_eq(inp.text, "Game.Player.Cre", "a member: its case (Credits)")
	type.call("var g")
	pt.call("_maybe_complete")
	check_eq(inp.text, "var g", "a new name declared: left as typed")
	type.call("Game.cre")
	pt.call("_maybe_complete")
	check_eq(inp.text, "Game.cre", "one fits as typed (credits): left")
	pt.get_node("Pager").hide()
	type.call("ga")
	pt.call("_complete")
	inp.gui_input.emit(_key(KEY_TAB))
	check_eq(inp.text, "Game", "Tab with the list up: Game, its case")
	type.call("ga")
	pt.get_node("Pager").hide()
	inp.gui_input.emit(_key(KEY_TAB))
	check(inp.text.begins_with("Ga"), "Tab, the list not up: the shared part in its case (%s)" % inp.text)
	pt.get_node("Pager").hide()
	H.append_array(kept)
	type.call("Game.pla")
	check_eq(pt.call("suggestion"), "net", "the case typed first (planet before Planet)")
	# the list as you type: up by itself, 12 rows before it scrolls
	type.call("Game.Player.")
	pt.call("_maybe_complete")
	var pager: ItemList = pt.get_node("Pager")
	check(pager.visible, "the list shows as you type")
	check(pager.item_count > 12, "Game.Player. has more than 12 (%d)" % pager.item_count)
	await tree.process_frame
	check(pager.get_v_scroll_bar().page >= 11.5 * pager.get_v_scroll_bar().max_value / pager.item_count, "12 rows shown (%s of %s)" % [pager.get_v_scroll_bar().page, pager.get_v_scroll_bar().max_value])
	pager.hide()
	type.call("Game")
	inp.set_caret_column(4)
	pt.set("_at", -1)
	inp.gui_input.emit(_key(KEY_UP))
	check_eq(inp.text, "Game.credits()", "Up: the newest line holding it")
	inp.gui_input.emit(_key(KEY_UP))
	check_eq(inp.text, "Game.say(\"hello world\")", "Up again: the one before (var n skipped)")
	inp.gui_input.emit(_key(KEY_DOWN))
	inp.gui_input.emit(_key(KEY_DOWN))
	check_eq(inp.text, "Game", "Down past the newest: what you'd typed")
	# nothing typed: Up brings the newest line back, and the one before
	type.call("")
	pt.set("_at", -1)
	inp.gui_input.emit(_key(KEY_UP))
	check_eq(inp.text, "Game.credits()", "Up on an empty line: the newest")
	inp.gui_input.emit(_key(KEY_UP))
	check_eq(inp.text, "var n := 5", "Up again: the one before")
	inp.gui_input.emit(_key(KEY_DOWN))
	inp.gui_input.emit(_key(KEY_DOWN))
	check_eq(inp.text, "", "Down past the newest: empty again")
	# the list that opened by itself as you typed doesn't take the arrows: they're the history's (fish)
	type.call("Game.cr")
	pt.call("_maybe_complete")
	pt.set("_at", -1)
	inp.gui_input.emit(_key(KEY_UP))
	check_eq(inp.text, "Game.credits()", "Up with the list up by itself: the history")
	check(not pt.get_node("Pager").visible, "and the list gone")
	# one opened with Tab does
	type.call("Game.Pla")
	pt.set("_at", -1)
	inp.gui_input.emit(_key(KEY_TAB))
	inp.gui_input.emit(_key(KEY_TAB))
	if pt.get_node("Pager").visible:
		inp.gui_input.emit(_key(KEY_DOWN))
		check(inp.text.begins_with("Game.Pla"), "Down in a list opened with Tab: the list (%s)" % inp.text)
	pt.get_node("Pager").hide()
	# kept between sessions: a file, each line once (a repeat moves to the newest)
	pt.remember("var n := 5")
	var f := FileAccess.get_file_as_string("user://proteas_history.txt").strip_edges().split("\n")
	check_eq(f[f.size() - 1], JSON.stringify("var n := 5"), "the newest last in the file")
	check_eq(H.count("var n := 5"), 1, "a repeat kept once")
	H.clear()
	H.append_array(was)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://proteas_history.txt"))
	inp.release_focus()
	(made[0] as Node).queue_free()
	await tree.process_frame
