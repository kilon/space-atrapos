extends Node
## The mouse wheel scrolls - it never changes a value. Godot's number fields (SpinBox) and sliders take the wheel
## while the mouse is over them and step their value: in a long panel (Morpheas's Properties, the settings) scrolling
## past one changed it. Here, before the GUI sees it, a wheel over a number field or a slider (or the text box inside
## a SpinBox) is taken: the panel round it (its nearest ScrollContainer) scrolled instead, as if over empty space; with
## no panel round it, nothing happens. Settings makes it (a child, "WheelScrolls"); no class name - loaded by path.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or not mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
		return
	var vp := get_viewport()
	var c: Control = vp.gui_get_hovered_control() if vp else null
	if c == null or not _over_value(c):
		return
	vp.set_input_as_handled()
	var sc := _scroller(c)
	if sc == null:
		return
	var f := maxf(mb.factor, 1.0) if mb.factor > 0.0 else 1.0
	match mb.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			var bar := sc.get_v_scroll_bar()
			var step := maxf(bar.page / 8.0, 20.0) * f
			sc.scroll_vertical += int(step * (-1.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0))
		_:
			var hbar := sc.get_h_scroll_bar()
			var hstep := maxf(hbar.page / 8.0, 20.0) * f
			sc.scroll_horizontal += int(hstep * (-1.0 if mb.button_index == MOUSE_BUTTON_WHEEL_LEFT else 1.0))


## Is control `c` a number field or a slider - or inside one (a SpinBox's text box)?
static func _over_value(c: Control) -> bool:
	var n: Node = c
	for i in 3:   # (the control itself, a SpinBox's LineEdit and its parent)
		if n == null:
			return false
		if n is SpinBox or n is Slider:
			return true
		n = n.get_parent()
	return false


## The nearest ScrollContainer round `c` (null - none).
static func _scroller(c: Control) -> ScrollContainer:
	var n: Node = c.get_parent()
	while n != null:
		if n is ScrollContainer:
			return n
		n = n.get_parent()
	return null


## Makes it under `host` when missing (Settings at start; a live reload calls it too).
static func ensure(host: Node) -> void:
	if host.get_node_or_null("WheelScrolls") == null:
		var n: Node = load("res://scripts/ui/wheel_scrolls.gd").new()
		n.name = "WheelScrolls"
		host.add_child(n)
