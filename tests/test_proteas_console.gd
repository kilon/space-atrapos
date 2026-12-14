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
