extends Node
## The keys of a talk in the 3D game (Cosmos: its dialogue and its choices' menu): W / S - or A / D, or the arrows -
## step through the choices (round from the last to the first), Space / Enter picks the one lit (the button's own
## accept), Esc leaves the talk at once (Cosmos.talk_quit - whatever's showing, its line or its choices). A child of
## the talk's layer (made by Cosmos._talk_keys, after a hot reload too); runs while the game's paused. No class name.

var menu: Control = null        # (the choices' panel)
var cosmos: Node = null
var dialogue: Control = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed:
		return
	var showing := (menu != null and is_instance_valid(menu) and menu.visible) or (dialogue != null and is_instance_valid(dialogue) and dialogue.visible)
	if not showing or UI.esc_menu_open():
		return
	if Keybinds.pressed(e, "menu_back"):
		get_viewport().set_input_as_handled()
		if cosmos and cosmos.has_method("talk_quit"):
			cosmos.talk_quit()
		return
	if not menu or not menu.visible:
		return
	var step := 0   # (the menus' directions - Settings > Controls: W / A / Up / Left the one before, S / D / Down / Right the next)
	if Keybinds.pressed_repeat(e, "menu_up") or Keybinds.pressed(e, "menu_left"):
		step = -1
	elif Keybinds.pressed_repeat(e, "menu_down") or Keybinds.pressed(e, "menu_right"):
		step = 1
	if step == 0:
		return
	get_viewport().set_input_as_handled()
	var buttons: Array = menu.find_children("*", "Button", true, false).filter(func(b): return b.visible and not b.is_queued_for_deletion() and not b.disabled)
	if buttons.is_empty():
		return
	var at := buttons.find(get_viewport().gui_get_focus_owner())
	var to := 0 if at < 0 and step > 0 else (buttons.size() - 1 if at < 0 else posmod(at + step, buttons.size()))
	(buttons[to] as Button).grab_focus()
