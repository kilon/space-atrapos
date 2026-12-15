extends TestCase
## The controls (Keybinds): no two actions on one key - not in the defaults, and the
## Controls screen refuses a key another action of the game already uses.


func test_no_clashes_in_the_defaults() -> void:
	var out := []
	for a in Keybinds.ACTIONS:
		for spec in a[3]:
			if str(spec) == "":
				continue
			for o in Keybinds.clashes(str(a[0]), str(spec)):
				out.append("%s: %s / %s" % [spec, a[0], o])
	check(out.is_empty(), "no key on two of the game's actions at once (%s)" % ", ".join(out))
	var g := ""
	var u := ""
	for a in Keybinds.ACTIONS:
		if a[0] == "galaxy_map":
			g = str(a[3][0])
		elif a[0] == "stand_up":
			u = str(a[3][0])
	check(g == "k:G" and u == "k:U", "G the galaxy map, U up from the pilot's seat (%s, %s)" % [g, u])


func test_controls_screen_refuses_a_clash() -> void:
	var src: String = FileAccess.get_file_as_string("res://scripts/ui/main_menu.gd")
	var i := src.find("var others := Keybinds.clashes(id, spec)")
	var j := src.find("Keybinds.set_bind(id, _listen_slot, spec)")
	check(i >= 0 and j > i and src.substr(i, j - i).contains("if others.is_empty()"), "a rebind: set only when nothing else uses the key")


## Every action: a unique id, registered in the InputMap (a hot reload's new ones too - Keybinds.heal), its
## default keys written as the Controls page writes a key pressed (else a clash or a match would be missed).
func test_every_action_registered() -> void:
	Keybinds.heal()
	var seen := {}
	var bad := []
	for a in Keybinds.ACTIONS:
		var id := str(a[0])
		if seen.has(id) or not InputMap.has_action(id) or not Keybinds.binds.has(id):
			bad.append(id)
		seen[id] = true
		for spec in a[3]:
			var sp := str(spec)
			var ev := Keybinds.to_event(sp)
			if ev is InputEventKey and not sp in ["k:Shift", "k:Ctrl", "k:Alt"]:   # (a modifier held alone: as typed)
				ev.pressed = true
				if Keybinds.spec_of(ev) != sp:
					bad.append("%s %s (as pressed: %s)" % [id, sp, Keybinds.spec_of(ev)])
			elif sp != "" and Keybinds.to_event(sp) == null:
				bad.append("%s %s (no input)" % [id, sp])
	check(bad.is_empty(), "every action registered, once, its keys as pressed (%s)" % ", ".join(bad))
	check(Keybinds.groups().size() >= 15, "the actions in groups (%d)" % Keybinds.groups().size())


## A key is a clash only with actions that work at the same time: the game's E (strafe) and ECurves' E
## (extrude) aren't; Talos's Ctrl+S on an ECurves key is; Everywhere's F1 is everywhere's.
func test_clashes_only_within_a_context() -> void:
	check(Keybinds.clashes("ec_extrude", "k:E").is_empty(), "ECurves' E: not the game's E")
	check(Keybinds.clashes("anim_play", "k:Space").is_empty(), "Animation's Space: not Effects' or the game's")
	check("talos_save" in Keybinds.clashes("ec_extrude", "k:Ctrl+S"), "ECurves' extrude on Ctrl+S: Talos's Save")
	check("ec_extrude" in Keybinds.clashes("talos_save", "k:E"), "Talos's Save on E: ECurves' extrude")
	check(not "fx_frame" in Keybinds.clashes("ec_extrude", "k:F"), "two tools never at once: no clash")
	check("help" in Keybinds.clashes("forward", "k:F1"), "Everywhere's F1 against the game's")
	check("strafe_left" in Keybinds.clashes("use", "k:Q"), "the game's own groups: still one context")
	check(not Keybinds.contexts_meet("Menus", "Talos - ECurves") and Keybinds.contexts_meet("Talos", "Talos - Animation") \
		and not Keybinds.contexts_meet("Talos - Animation", "Talos - Effects"), "the contexts")


## A rebound editor shortcut works (Effects' loop toggle on P): the new key toggles it, the old one doesn't; the
## tooltips name the binding of the moment (Keybinds.fill).
func test_rebound_editor_shortcut() -> void:
	Keybinds.set_bind("fx_loop", 0, "k:P")
	var ed: Control = load("res://scenes/editor/fx_editor.tscn").instantiate()
	tree.root.add_child(ed)
	await tree.process_frame
	var was: bool = ed.loop_play
	var p := Keybinds.to_event("k:P") as InputEventKey
	p.pressed = true
	ed._unhandled_input(p)
	check(ed.loop_play != was, "P toggles the loop once rebound")
	var l := Keybinds.to_event("k:L") as InputEventKey
	l.pressed = true
	ed._unhandled_input(l)
	check(ed.loop_play != was, "L no longer does")
	check(Keybinds.fill("Loop      [{key:fx_loop}]") == "Loop      [P]" and Keybinds.fill("{key1:forward}") == "W", "tooltips read the binding")
	Keybinds.reset("fx_loop")
	check(Keybinds.keys_text("fx_loop") == "L", "reset: back to L")
	ed.queue_free()
	await tree.process_frame


## No key named in code outside Keybinds: every shortcut is an action (Settings > Controls). What stays
## fixed, and why: Esc / Enter / Space / Backspace confirming, cancelling or stepping back what's under way
## (a dialog, a pose being made, a knife cut, a move, a sketch, a rebind being listened for, a text being
## typed) - every window's own, never a shortcut; digits typed as a number (a width, a spherize's amount);
## Delete on a list of its own (the debugger's watches, breakpoints); CodeEdit's own Ctrl edits (undo, cut,
## paste...) held back on a locked file.
## Held modifiers (Input.is_key_pressed(KEY_SHIFT / CTRL / ALT)) change a drag or a click: not shortcuts.
const FIXED := {
	"scripts/core/keybinds.gd": "the bindings themselves",
	"scripts/ui/main_menu.gd": "Esc cancels listening for a new key",
	"scripts/ui/file_browser.gd": "Esc cancels the dialog",
	"scripts/ui/proteas_console.gd": "the REPL's input line: Enter runs it, Up / Down walk its history, Esc leaves it",
	"scripts/editor/anim_editor.gd": "Enter / Esc confirm or cancel a pose being made",
	"scripts/editor/mesh_editor/me_input.gd": "a knife cut's / a move's Enter, Space, Esc, Backspace; a spherize's typed 0-9",
	"scripts/editor/mesh/curve/ct_ops.gd": "a sketch's / a typed size's Enter, Esc, Backspace",
	"scripts/editor/mesh/curve/ct_input.gd": "a running operation's / the knife's Enter, Space, Esc, Backspace; an axis lock's X / Y / Z",
	"scripts/editor/mesh/mesh_ops.gd": "an inset's typed width (digits, point, Backspace); a loop cut's Esc",
	"scripts/editor/morpheas/morpheas_code.gd": "CodeEdit's own Ctrl edits blocked on a locked file; Esc closes the find bar and the peek box",
	"scripts/editor/morpheas/morpheas_refs.gd": "Esc closes the reference picture",
	"scripts/editor/morpheas/code_peek.gd": "Esc closes the peek box",
	"scripts/world/game/asset_pick.gd": "Esc closes the asset menu (the mouse captured again)",
	"scripts/world/space/cosmos.gd": "Esc closes the asset menu before the game's own Esc",
	"scripts/editor/morpheas/morpheas_asset_browser.gd": "Esc closes the browser",
	"scripts/editor/morpheas/morpheas_debug_panel.gd": "Delete on its own lists (watches, breakpoints)",
}


func test_no_hard_coded_keys() -> void:
	var re := RegEx.create_from_string("\\bKEY_(?!MASK|CODE_MASK|NONE\\b|SHIFT\\b|CTRL\\b|ALT\\b|META\\b)[A-Z0-9_]+|is_key_pressed\\((?!KEY_(SHIFT|CTRL|ALT|META)\\))")
	var out := []
	for f in _scripts("res://scripts"):
		var rel: String = str(f).trim_prefix("res://")
		if FIXED.has(rel):
			continue
		var src := FileAccess.get_file_as_string(str(f))
		var n := 0
		for line in src.split("\n"):
			var t := line.strip_edges()
			if t.begins_with("#") or re.search(line) == null:
				continue
			n += 1
		if n > 0:
			out.append("%s (%d)" % [rel, n])
	check(out.is_empty(), "keys only through Keybinds (%s)" % ", ".join(out))
	var src := FileAccess.get_file_as_string("res://scripts/ui/main_menu.gd")
	check(src.count("KEY_") == 1, "the Controls page: Esc alone (it cancels a rebind)")


static func _scripts(dir: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(d)))
	return out
