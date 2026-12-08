extends CanvasLayer
## The quick pause: P stops the game where it stands - no menu - and P again lets it run on. "Paused" in the
## upper-left corner while it holds. A child of the Cosmos ("QuickPause", made if missing - cw_frame), working while the
## tree is paused (the rest of the game isn't). Esc while it holds opens the menu over it; closing the menu leaves the
## game paused, still waiting for P.

const ACTION := "pause_game"
const TEXT := "Paused"
const AT := Vector2(28, 8)
const SIZE := 30

var cosmos: Node = null
var _mine := false   # (the pause is this one's - not a dialogue's or a menu's)
var _label: Label = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 90
	_label = Label.new()
	_label.text = TEXT
	_label.position = AT
	_label.add_theme_font_override("font", NeonTheme.title_font())
	_label.add_theme_font_size_override("font_size", maxi(SIZE, Settings.MIN_FONT))
	_label.add_theme_color_override("font_color", NeonTheme.HEAD)
	_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	_label.add_theme_constant_override("shadow_offset_x", 2)
	_label.add_theme_constant_override("shadow_offset_y", 2)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.visible = false
	add_child(_label)


func _process(_delta: float) -> void:
	if not InputMap.has_action(ACTION):
		Keybinds.load_binds()   # (the action came in with live code: the bindings read again)
	if _mine and not get_tree().paused:
		_mine = false   # (let go by something else - the menu's Resume, a load)
	_label.visible = _mine


func _unhandled_input(event: InputEvent) -> void:
	if not ((event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed() and not event.is_echo()):
		return
	if Keybinds.pressed(event, ACTION):
		if _mine:
			toggle(false)
			get_viewport().set_input_as_handled()
		elif not get_tree().paused and Keybinds.active_menu() == null and cosmos and bool(cosmos.get("built")):
			toggle(true)
			get_viewport().set_input_as_handled()
	elif _mine and Keybinds.pressed(event, "pause"):
		var m: Node = cosmos.get("pause_menu") if cosmos else null
		if m and not (m as CanvasItem).visible:
			m.call("open")   # (Esc over the quick pause: the menu - it keeps the game paused when it closes)
			get_viewport().set_input_as_handled()


## Paused (true) or running again (false) - by this pause.
func toggle(on: bool) -> void:
	_mine = on
	get_tree().paused = on
	_label.visible = on


func holding() -> bool:
	return _mine
