class_name CyOverlay
extends Control
## Cyclops over the code: the step's lines in a spotlight (the rest of the file dimmed), framed in the
## step's colour; each part of the line (CyExplain's `parts`: its name, its type, its value, the test, the
## inputs...) bracketed under its characters and labelled in a chip below the lines - leaders from the
## brackets to their labels. A child of the CodeEdit it's over (drawn after the code), mouse-transparent; it
## follows the editor's scrolling.

const DIM := Color(0.0, 0.0, 0.0, 0.52)
const FS := 14

var edit: CodeEdit
var step := {}
var accent := Color(1.0, 0.7, 0.3)
var t := 0.0
var _seen := []   # [scroll, size, step line] when last drawn
var _font: Font


func attach(c: CodeEdit) -> void:
	if edit == c and get_parent() == c:
		return
	if get_parent():
		get_parent().remove_child(self)
	edit = c
	c.add_child(self)
	name = "CyclopsOverlay"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_font = NeonTheme.body_font()
	queue_redraw()


func show_step(s: Dictionary, col: Color) -> void:
	step = s
	accent = col
	t = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if edit == null or not is_instance_valid(edit) or not is_visible_in_tree():
		return
	t += delta
	var seen := [edit.scroll_vertical, edit.scroll_horizontal, size, edit.get_line_count()]
	if t < 1.6 or seen != _seen:
		_seen = seen
		queue_redraw()


## The y of the top of `line` (0-based) in the editor: above the view -> 0, below it -> its height.
func _line_y(line: int, bottom := false) -> float:
	var first := edit.get_first_visible_line()
	var last := edit.get_last_full_visible_line()
	if line < first:
		return 0.0
	if line > last + 1:
		return size.y
	var r := edit.get_rect_at_line_column(line, 0)
	if r.position.y < 0:
		return size.y if line > first else 0.0
	var y := float(r.position.y)
	if bottom:
		y += edit.get_line_height() * (edit.get_line_wrap_count(line) + 1)
	return y


## Where (x, the line's top y) the character at `col` of `line` (0-based) is drawn; null if off view.
func _at(line: int, col: int) -> Variant:
	if line < edit.get_first_visible_line() or line > edit.get_last_full_visible_line():
		return null
	var r := edit.get_rect_at_line_column(line, clampi(col, 0, edit.get_line(line).length()))
	if r.position.x < 0:
		return null
	return Vector2(r.position.x, r.position.y)


func _draw() -> void:
	if edit == null or step.is_empty():
		return
	var lh := float(edit.get_line_height())
	var intro := bool(step.get("intro", false))
	if intro:
		return
	var l0 := int(step["line"]) - 1
	var l1 := int(step["end"]) - 1
	var y0 := _line_y(l0)
	var y1 := _line_y(l1, true)
	var a := clampf(t / 0.35, 0.0, 1.0)
	draw_rect(Rect2(0, 0, size.x, y0), Color(DIM, DIM.a * a))
	draw_rect(Rect2(0, y1, size.x, size.y - y1), Color(DIM, DIM.a * a))
	var x_text := 0.0
	var p0 = _at(l0, 0)
	if p0 != null:
		x_text = (p0 as Vector2).x
	if y1 > y0:
		var glow := 0.55 + 0.45 * sin(t * 3.2)
		var fr := Rect2(Vector2(maxf(x_text - 6.0, 0.0), y0 - 2), Vector2(size.x - maxf(x_text - 6.0, 0.0) - 84, y1 - y0 + 4))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(accent, 0.07)
		sb.border_color = Color(accent.lightened(0.25 * glow), a)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(5)
		sb.shadow_color = Color(accent, 0.25 * glow * a)
		sb.shadow_size = 8
		sb.anti_aliasing = true
		draw_style_box(sb, fr)
	# The parts: a bracket under each, its label in a chip under the lines.
	var parts: Array = step.get("parts", [])
	var placed: Array = []   # [row, x0, x1] of the chips
	var k := 0
	for p in parts:
		if k >= 9:
			break
		var a0 := CyCode.line_col(step, int(p["a0"]))
		var a1 := CyCode.line_col(step, int(p["a1"]))
		var s = _at(int(a0[0]) - 1, int(a0[1]))
		if s == null:
			continue
		var e = _at(int(a0[0]) - 1, int(a1[1]) if a1[0] == a0[0] else edit.get_line(int(a0[0]) - 1).length())
		if e == null:
			continue
		var sv: Vector2 = s
		var ev: Vector2 = e
		if ev.x <= sv.x + 2:
			continue
		var col: Color = p.get("col", accent)
		var by := sv.y + lh - 1.0
		var pa := clampf((t - 0.25 - k * 0.08) / 0.3, 0.0, 1.0)
		if pa <= 0.0:
			k += 1
			continue
		draw_line(Vector2(sv.x + 1, by - 4), Vector2(sv.x + 1, by), Color(col, pa), 2.0)
		draw_line(Vector2(sv.x + 1, by), Vector2(ev.x - 1, by), Color(col, pa), 2.0)
		draw_line(Vector2(ev.x - 1, by), Vector2(ev.x - 1, by - 4), Color(col, pa), 2.0)
		var label := str(p["label"])
		var w := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x + 18
		var cx := clampf((sv.x + ev.x) / 2.0 - w / 2.0, x_text, maxf(size.x - w - 90, x_text))
		var row := 0
		while placed.any(func(q): return int(q[0]) == row and cx < float(q[2]) + 6 and cx + w > float(q[1]) - 6):
			row += 1
		placed.append([row, cx, cx + w])
		var cy := y1 + 6 + row * 28
		if cy + 24 > size.y:
			k += 1
			continue
		draw_line(Vector2((sv.x + ev.x) / 2.0, by), Vector2(cx + w / 2.0, cy), Color(col, 0.6 * pa), 1.5, true)
		_chip(Rect2(Vector2(cx, cy), Vector2(w, 24)), label, col, pa)
		k += 1


func _chip(r: Rect2, s: String, col: Color, a := 1.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col.darkened(0.72), 0.96 * a)
	sb.border_color = Color(col, a)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	sb.anti_aliasing = true
	draw_style_box(sb, r)
	draw_string(_font, Vector2(r.position.x + 9, r.get_center().y + FS * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, FS, Color(col.lightened(0.55), a))
