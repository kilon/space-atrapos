class_name CyEye
extends Button
## Cyclops's switch (Morpheas's and Proteas's header, at its right end): an eye. Off - closed, its lashes
## down. On - open and alive: its glowing iris looks around (left, right, up, down, back), then it blinks, and
## again. Drawn, not an icon; four times the header's icons' width. A toggle button (its `toggled` turns
## Cyclops on and off); named "CyclopsButton".

const SIZE := Vector2(112, 56)   # (its width; its height the header's - about this at 1080p)
const CYCLE := 6.0                 # s: the look around and the blink
## Where the iris looks, through the cycle: [time (s), x, y] (-1..1, the eye's half width / height).
const LOOKS := [[0.0, 0.0, 0.0], [0.9, 0.0, 0.0], [1.3, -0.85, 0.05], [2.1, -0.85, 0.05], [2.5, 0.85, -0.1], [3.3, 0.85, -0.1],
	[3.7, 0.3, -0.6], [4.2, 0.3, -0.6], [4.6, -0.4, 0.45], [5.0, 0.0, 0.0], [6.0, 0.0, 0.0]]
const BLINK_AT := 5.15             # s into the cycle
const BLINK_S := 0.28
const LID := Color(0.45, 0.88, 1.0)
const IRIS := Color(1.0, 0.72, 0.25)

var _t := 0.0


func _init() -> void:
	name = "CyclopsButton"
	toggle_mode = true
	flat = true
	focus_mode = FOCUS_NONE
	custom_minimum_size = Vector2(SIZE.x, 0.0)   # (as tall as the header's icons: never taller - the views under it keep their room)
	size_flags_vertical = SIZE_FILL
	toggled.connect(func(_on): _t = 0.0; queue_redraw())
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


## The eye put at the right end of `header`, a gap before it (away from the other icons): returns it.
static func install(header: HBoxContainer, tip: String, on_toggle: Callable) -> CyEye:
	var gap := Control.new()
	gap.name = "CyclopsGap"
	gap.custom_minimum_size.x = 28
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(gap)
	var eye := CyEye.new()
	eye.tooltip_text = EditorIcons.tip("Cyclops", "", tip)
	eye.toggled.connect(on_toggle)
	header.add_child(eye)
	return eye


func _process(delta: float) -> void:
	if button_pressed and is_visible_in_tree():
		_t += delta
		queue_redraw()
	if is_visible_in_tree() and Time.get_ticks_msec() - int(get_meta("cy_fps_at", 0)) > 250:
		set_meta("cy_fps_at", Time.get_ticks_msec())
		_clear_of_fps()


## The header's icons kept out from under the FPS counter (a layer over every screen, top right): the gap
## before the eye widened until they sit left of it. (A header that clears it itself - Morpheas's FpsGap* -
## is left alone.)
func _clear_of_fps() -> void:
	var header := get_parent() as Control
	var gap := header.get_node_or_null("CyclopsGap") as Control if header else null
	if gap == null or header.has_node("FpsGapBefore"):
		return
	var want := 28.0
	var fps: Node = null
	if Settings.fps_counter:
		for n in get_tree().root.get_children():
			if n is FpsCounter:
				fps = n
	if fps and fps.get("label"):
		var r: Rect2 = (fps.label as Control).get_global_rect()
		if fps.get("graph"):
			r = r.merge((fps.graph as Control).get_global_rect())
		var h := header.get_global_rect()
		var left := global_position.x
		if r.position.y < h.end.y and r.end.y > h.position.y and r.position.x < left and r.end.x > h.position.x:
			want = maxf(want, left - r.position.x + 6.0)
	if absf(gap.custom_minimum_size.x - want) > 0.5:
		gap.custom_minimum_size.x = want


## Where the iris looks now (-1..1 each way): eased between the cycle's keys.
func _look(ct: float) -> Vector2:
	for k in LOOKS.size() - 1:
		var a: Array = LOOKS[k]
		var b: Array = LOOKS[k + 1]
		if ct >= float(a[0]) and ct <= float(b[0]):
			var u := smoothstep(float(a[0]), float(b[0]), ct)
			return Vector2(lerpf(a[1], b[1], u), lerpf(a[2], b[2], u))
	return Vector2.ZERO


## How open the lids are (1 open, 0 shut): the blink.
func _open(ct: float) -> float:
	var d := ct - BLINK_AT
	if d < 0.0 or d > BLINK_S:
		return 1.0
	return absf(cos(d / BLINK_S * PI))   # (down and up again)


## The eye's outline at `open` (0..1): [upper lid points, lower lid points] from the left corner to the right.
func _lids(c: Vector2, w: float, h: float, open: float) -> Array:
	var up := PackedVector2Array()
	var lo := PackedVector2Array()
	var n := 24
	for i in n + 1:
		var u := float(i) / n * 2.0 - 1.0
		var bulge := 1.0 - u * u
		up.append(c + Vector2(u * w, -h * bulge * open))
		lo.append(c + Vector2(u * w, h * 0.85 * bulge * maxf(open, 0.04)))
	return [up, lo]


func _draw() -> void:
	var c := size / 2.0
	var w := size.x * 0.4
	var h := minf(size.y * 0.36, size.x * 0.18)
	if is_hovered() or button_pressed:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(LID, 0.08 if button_pressed else 0.05)
		sb.border_color = Color(LID, 0.45 if is_hovered() else 0.25)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(10)
		draw_style_box(sb, Rect2(Vector2(2, 2), size - Vector2(4, 4)))
	if not button_pressed:
		_closed(c, w, h)
		return
	var ct := fposmod(_t, CYCLE)
	var open := _open(ct)
	var lids := _lids(c, w, h, open)
	var up: PackedVector2Array = lids[0]
	var lo: PackedVector2Array = lids[1]
	var shape := PackedVector2Array(up)
	for i in range(lo.size() - 2, 0, -1):
		shape.append(lo[i])
	# The iris's glow (soft, past the lids), then the eye, then the iris and pupil inside it.
	var look := _look(ct)
	var ic := c + Vector2(look.x * w * 0.48, look.y * h * 0.45)
	var r := h * 0.78
	var pulse := 0.75 + 0.25 * sin(_t * 3.1)
	for k in 6:
		var gr := r * (1.15 + k * 0.32)
		draw_circle(ic, gr, Color(IRIS, 0.07 * pulse * open * (1.0 - k / 6.0)))
	if open > 0.08:
		draw_colored_polygon(shape, Color(0.07, 0.09, 0.13))
		_clipped(_circle(ic, r), shape, Color(IRIS.darkened(0.15), 1.0))
		_clipped(_circle(ic, r * 0.72), shape, Color(IRIS.lightened(0.25 * pulse), 1.0))
		_clipped(_circle(ic, r * 0.4), shape, Color(0.02, 0.02, 0.03))
		_clipped(_circle(ic + Vector2(-r * 0.32, -r * 0.34), r * 0.16), shape, Color(1, 1, 1, 0.85))
	draw_polyline(up, LID, 2.5, true)
	draw_polyline(lo, Color(LID, 0.8), 2.0, true)
	# Lashes on the upper lid.
	for i in [5, 9, 12, 15, 19]:
		var p := up[i]
		var nrm := (up[i + 1] - up[i - 1]).orthogonal().normalized()
		if nrm.y > 0:
			nrm = -nrm
		draw_line(p, p + nrm * (5.0 + 2.0 * open), Color(LID, 0.85), 2.0, true)


## Off: the eye shut - a lid curving down, its lashes hanging.
func _closed(c: Vector2, w: float, h: float) -> void:
	var lid := PackedVector2Array()
	var n := 24
	for i in n + 1:
		var u := float(i) / n * 2.0 - 1.0
		lid.append(c + Vector2(u * w, h * 0.35 * (1.0 - u * u)))
	var col := Color(LID, 0.95 if is_hovered() else 0.7)
	draw_polyline(lid, col, 2.5, true)
	for i in [5, 9, 12, 15, 19]:
		var p := lid[i]
		var nrm := (lid[i + 1] - lid[i - 1]).orthogonal().normalized()
		if nrm.y < 0:
			nrm = -nrm
		draw_line(p, p + nrm * 7.0, col, 2.0, true)


func _circle(cc: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		pts.append(cc + Vector2(cos(a), sin(a)) * r)
	return pts


## A shape drawn only where it's inside the eye (the lids cut it).
func _clipped(poly: PackedVector2Array, eye: PackedVector2Array, col: Color) -> void:
	for part in Geometry2D.intersect_polygons(poly, eye):
		if part.size() >= 3:
			draw_colored_polygon(part, col)
