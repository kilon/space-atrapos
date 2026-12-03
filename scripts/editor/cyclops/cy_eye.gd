class_name CyEye
extends Button
## Cyclops's switch (Morpheas's and Proteas's header, at its right end): the automaton's eye - a lens of blue
## glass in a navy socket trimmed with gold, between cream armour plates (red spirals at their corners). Off -
## the plates shut over it, dimmed. On - they part: an amber iris looks around (left, right, up, down, back)
## with a display playing on the glass about it (range rings, a ship, a ringed world), then the plates blink,
## and again. Drawn, not an icon; four times the header's icons' width. A toggle button (its `toggled` turns
## Cyclops on and off); named "CyclopsButton".

const WIDTH := 112.0               # (its height the header's - about 44 at 1080p)
const CYCLE := 6.0                 # s: the look around and the blink
## Where the iris looks, through the cycle: [time (s), x, y] (-1..1, the eye's half width / height).
const LOOKS := [[0.0, 0.0, 0.0], [0.9, 0.0, 0.0], [1.3, -0.85, 0.05], [2.1, -0.85, 0.05], [2.5, 0.85, -0.1], [3.3, 0.85, -0.1],
	[3.7, 0.3, -0.6], [4.2, 0.3, -0.6], [4.6, -0.4, 0.45], [5.0, 0.0, 0.0], [6.0, 0.0, 0.0]]
const BLINK_AT := 5.15             # s into the cycle
const BLINK_S := 0.28
const WAKE_S := 0.3                # s: the plates parting (switched on) or shutting (off)
# The palette: the Minoan automaton's armour and eye.
const PLATE := Color(0.97, 0.88, 0.69)
const PLATE_LO := Color(0.86, 0.75, 0.56)
const RED := Color(0.82, 0.17, 0.13)
const NAVY := Color(0.17, 0.23, 0.46)
const GOLD := Color(1.0, 0.74, 0.18)
const GLASS := Color(0.05, 0.13, 0.38)
const GLASS_HI := Color(0.22, 0.55, 0.92)
const HUD := Color(0.4, 0.97, 1.0)
const IRIS := Color(1.0, 0.58, 0.08)
const IRIS_HI := Color(1.0, 0.87, 0.25)
## The ship on the glass, nose right: its outline in lengths of itself.
const SHIP := [[-0.5, 0.04], [-0.38, -0.1], [-0.1, -0.15], [0.0, -0.32], [0.09, -0.15], [0.3, -0.08], [0.5, 0.02], [0.3, 0.1],
	[0.0, 0.13], [-0.12, 0.3], [-0.2, 0.12], [-0.5, 0.04]]

var _t := 0.0
var _awake := 0.0   # 0 shut .. 1 open: follows the switch over WAKE_S


func _init() -> void:
	name = "CyclopsButton"
	toggle_mode = true
	flat = true
	focus_mode = FOCUS_NONE
	clip_contents = true   # (the display's rings reach past the plates: cut at the button's edge)
	custom_minimum_size = Vector2(WIDTH, 0.0)   # (as tall as the header's icons: never taller - the views under it keep their room)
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
	if is_visible_in_tree():
		var want := 1.0 if button_pressed else 0.0
		if _awake != want:
			_awake = move_toward(_awake, want, delta / WAKE_S)
			queue_redraw()
		if button_pressed:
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


## How far the plates are parted by the blink alone (1 open, 0 shut).
func _blink(ct: float) -> float:
	var d := ct - BLINK_AT
	if d < 0.0 or d > BLINK_S:
		return 1.0
	return absf(cos(d / BLINK_S * PI))   # (down and up again)


## A lid's edge: an arch from the eye's left corner to its right, `half` wide each way and `rise` tall at
## the middle (up: negative).
static func _arch(c: Vector2, half: float, rise: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := 28
	for i in n + 1:
		var u := float(i) / n * 2.0 - 1.0
		pts.append(c + Vector2(u * half, rise * (1.0 - u * u)))
	return pts


static func _ellipse(c: Vector2, rx: float, ry: float, n := 32) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


## `col` at brightness `lit` (the eye dims as it shuts).
static func _lit(col: Color, lit: float, alpha := 1.0) -> Color:
	return Color(col.r * lit, col.g * lit, col.b * lit, col.a * alpha)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var c := size / 2.0
	var ew := w * 0.33                       # the eye's half width
	var eh := minf(h * 0.37, w * 0.17)       # and half height, wide open
	var fw := maxf(2.0, h * 0.075)           # the socket's rim
	var awake := smoothstep(0.0, 1.0, _awake)
	var ct := fposmod(_t, CYCLE)
	var open := _blink(ct) * awake
	var lit := 0.6 + 0.4 * awake + (0.1 if is_hovered() else 0.0)
	if open > 0.02:
		var look := _look(ct)
		var ic := c + Vector2(look.x * ew * 0.36, look.y * eh * 0.28)
		_glass(c, ew, eh, lit)
		_display(c, ic, ew, eh, lit)
		_iris(ic, eh * 0.92, lit)
	_plates(c, ew, eh, fw, open, lit)


## The glass behind everything: deep blue, lighter toward its middle (the plates hide what's past the lids).
func _glass(c: Vector2, ew: float, eh: float, lit: float) -> void:
	draw_rect(Rect2(c - Vector2(ew, eh) * 1.1, Vector2(ew, eh) * 2.2), _lit(GLASS, lit))
	for k in 4:
		var s := 1.0 - k * 0.22
		draw_colored_polygon(_ellipse(c, ew * s, eh * s), _lit(GLASS_HI, lit, 0.2))


## What plays on the glass: range rings about the iris (their ticks turning), a ship to its left, a ringed
## world to its right, data flickering in the corners.
func _display(c: Vector2, ic: Vector2, ew: float, eh: float, lit: float) -> void:
	var r := eh * 0.92
	var px := maxf(1.0, eh * 0.06)
	var col := _lit(HUD, lit, 0.85)
	var dim := _lit(HUD, lit, 0.45)
	draw_arc(ic, r * 1.2, 0.0, TAU, 48, dim, px, true)
	var turn := _t * 0.35
	for i in 24:
		var a := turn + TAU * i / 24.0
		var d := Vector2(cos(a), sin(a))
		draw_line(ic + d * r * 1.34, ic + d * r * (1.5 if i % 3 == 0 else 1.44), col, px, true)
	draw_arc(ic, r * 1.62, -turn * 1.7, -turn * 1.7 + 1.9, 16, dim, px, true)
	draw_arc(ic, r * 1.62, -turn * 1.7 + PI, -turn * 1.7 + PI + 1.9, 16, dim, px, true)
	# the ship (bobbing), the world (its ring tilted)
	var sc := c + Vector2(-ew * 0.7, eh * (0.06 + 0.04 * sin(_t * 1.3)))
	var ship := PackedVector2Array()
	for p in SHIP:
		ship.append(sc + Vector2(p[0], p[1]) * ew * 0.36)
	draw_colored_polygon(ship, _lit(HUD, lit, 0.18))
	draw_polyline(ship, col, px, true)
	var wc := c + Vector2(ew * 0.7, eh * 0.05)
	var wr := eh * 0.2
	draw_arc(wc, wr, 0.0, TAU, 20, col, px, true)
	draw_arc(wc, wr * 0.55, -1.2, 1.2, 8, dim, px, true)
	var ring := _ellipse(Vector2.ZERO, wr * 1.9, wr * 0.5, 24)
	var tilt := Transform2D(-0.35 + 0.08 * sin(_t * 0.7), wc)
	ring.append(ring[0])
	draw_polyline(tilt * ring, col, px, true)
	# data: little blocks that come and go
	var cell := Vector2(maxf(1.5, ew * 0.035), maxf(1.2, eh * 0.075))
	for g in [[-0.52, -0.5], [0.4, 0.38], [-0.46, 0.44], [0.44, -0.52]]:
		for i in 6:
			if hash(Vector3i(i, int(_t * 3.0), int(float(g[0]) * 100.0))) % 5 < 3:
				draw_rect(Rect2(c + Vector2(float(g[0]) * ew + (i % 3) * cell.x * 1.4, float(g[1]) * eh + (i / 3) * cell.y * 1.5), cell), dim)


## The iris: amber, streaked from its bright middle ring out to its rim, a black pupil, the glass's shine.
func _iris(ic: Vector2, r: float, lit: float) -> void:
	var pulse := 0.75 + 0.25 * sin(_t * 3.1)
	for k in 4:
		draw_circle(ic, r * (1.12 + k * 0.16), _lit(IRIS, lit, 0.1 * pulse * (1.0 - k / 4.0)))
	draw_circle(ic, r, _lit(IRIS.darkened(0.35), lit))
	draw_circle(ic, r * 0.93, _lit(IRIS, lit))
	for i in 36:
		var a := TAU * i / 36.0 + 0.04
		var d := Vector2(cos(a), sin(a))
		var from := r * (0.5 + 0.12 * (i % 3))
		draw_line(ic + d * from, ic + d * r * 0.92, _lit(IRIS.darkened(0.4) if i % 2 == 0 else IRIS_HI, lit, 0.55), maxf(1.0, r * 0.05), true)
	var mid := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		mid.append(ic + Vector2(cos(a), sin(a)) * r * (0.64 if i % 2 == 0 else 0.52))
	draw_colored_polygon(mid, _lit(IRIS_HI.lightened(0.15 * pulse), lit))
	draw_circle(ic, r * (0.3 + 0.03 * sin(_t * 1.7)), Color(0.03, 0.02, 0.02))
	draw_arc(ic, r, 0.0, TAU, 48, _lit(IRIS.darkened(0.5), lit), maxf(1.0, r * 0.07), true)
	# the shine: a window's light on the glass, up and left - and a glint opposite
	var shine := Transform2D(-0.6, ic + Vector2(-r * 0.5, -r * 0.5)) * PackedVector2Array([Vector2(-r * 0.2, -r * 0.13),
		Vector2(r * 0.2, -r * 0.13), Vector2(r * 0.2, r * 0.13), Vector2(-r * 0.2, r * 0.13)])
	draw_colored_polygon(shine, Color(1, 1, 1, 0.55 * lit))
	draw_circle(ic + Vector2(r * 0.52, r * 0.5), r * 0.09, Color(1, 1, 1, 0.35 * lit))


## The armour over the glass: an upper and a lower plate, parted `open` (0 shut .. 1), each edged with the
## socket's navy rim and its gold trim and lamps - the lids. Spirals and stripes painted on the plates.
func _plates(c: Vector2, ew: float, eh: float, fw: float, open: float, lit: float) -> void:
	var w := size.x
	var h := size.y
	var m := 0.0                             # (the plates reach the button's edges: nothing of the display past them)
	var ch := h * 0.24                       # the plate's cut corners
	var half_out := ew + fw * 1.8
	var up_in := _arch(c, ew, -eh * open)
	var lo_in := _arch(c, ew, eh * 0.9 * open)
	var up_out := _arch(c, half_out, -(eh * open + fw * 1.25))
	var lo_out := _arch(c, half_out, eh * 0.9 * open + fw * 1.25)
	var top := PackedVector2Array([Vector2(m, c.y), Vector2(m, m + ch), Vector2(m + ch, m), Vector2(w - m - ch, m), Vector2(w - m, m + ch), Vector2(w - m, c.y)])
	var bot := PackedVector2Array([Vector2(m, c.y), Vector2(m, h - m - ch), Vector2(m + ch, h - m), Vector2(w - m - ch, h - m), Vector2(w - m, h - m - ch), Vector2(w - m, c.y)])
	var plates := []
	for half in [[top, up_out], [bot, lo_out]]:
		var poly := PackedVector2Array(half[0])
		var edge: PackedVector2Array = half[1]
		for i in range(edge.size() - 1, -1, -1):
			poly.append(edge[i])
		var cols := PackedColorArray()
		for p in poly:   # (lit from above: paler at the top, in shade toward the bottom)
			cols.append(_lit(PLATE.lerp(PLATE_LO, clampf(p.y / h * 1.15 - 0.1, 0.0, 1.0)), lit))
		draw_polygon(poly, cols)
		plates.append(poly)
	# paint on the plates (kept to them): a spiral at each upper corner, a stripe sweeping round each lower one
	var paint := maxf(1.5, h * 0.05)
	for side: float in [-1.0, 1.0]:
		var sp := PackedVector2Array()
		var s0 := Vector2(c.x + side * w * 0.365, c.y - h * 0.21)
		for i in 40:
			var a := i / 39.0 * TAU * 1.7
			sp.append(s0 + Vector2(cos(a + 0.6) * side, -sin(a + 0.6)) * (h * 0.035 + h * 0.2 * i / 39.0))
		for piece in Geometry2D.intersect_polyline_with_polygon(sp, plates[0]):
			draw_polyline(piece, _lit(RED, lit), paint, true)
		var stripe := PackedVector2Array()
		var a0 := Vector2(c.x + side * w * 0.48, h * 1.5)
		for i in 20:
			var a := -PI / 2.0 + (0.1 + 1.1 * i / 19.0) * -side
			stripe.append(a0 + Vector2(cos(a), sin(a)) * h * 0.97)
		for piece in Geometry2D.intersect_polyline_with_polygon(stripe, plates[1]):
			draw_polyline(piece, _lit(RED, lit), paint, true)
	# seams: the brow plate over the eye, the chin plate under it; a rivet beside each
	var seam := _lit(PLATE_LO.darkened(0.45), lit, 0.7)
	var n := up_out.size() - 1
	for side: float in [-1.0, 1.0]:
		var k := int(round((0.5 + side * 0.17) * n))
		draw_line(Vector2(c.x + side * w * 0.2, m), up_out[k], seam, 1.0, true)
		draw_line(Vector2(c.x + side * w * 0.2, h - m), lo_out[k], seam, 1.0, true)
		draw_circle(Vector2(c.x + side * w * 0.27, m + h * 0.1), maxf(1.0, h * 0.022), seam)
	# the rims: navy, a gold trim along the plate, a dark line along the glass
	for pair in [[up_out, up_in], [lo_out, lo_in]]:
		var rim := PackedVector2Array(pair[0])
		var inner: PackedVector2Array = pair[1]
		for i in range(inner.size() - 1, -1, -1):
			rim.append(inner[i])
		draw_colored_polygon(rim, _lit(NAVY, lit))
		draw_polyline(pair[0], _lit(GOLD, lit, 0.95), maxf(1.2, h * 0.035), true)
		draw_polyline(inner, _lit(NAVY.darkened(0.55), lit), 1.0, true)
	# the lamps in the rims: a long one over and under the middle, short ones toward the corners - lit while it's awake
	var glow := 0.45 + 0.55 * _awake * (0.85 + 0.15 * sin(_t * 2.3))
	for pair in [[up_out, up_in, 0.5, 0.2], [lo_out, lo_in, 0.5, 0.14], [up_out, up_in, 0.2, 0.07], [up_out, up_in, 0.8, 0.07],
			[lo_out, lo_in, 0.22, 0.06], [lo_out, lo_in, 0.78, 0.06]]:
		var outer: PackedVector2Array = pair[0]
		var inner: PackedVector2Array = pair[1]
		var lamp := PackedVector2Array()
		for i in range(int((float(pair[2]) - float(pair[3]) * 0.5) * n), int((float(pair[2]) + float(pair[3]) * 0.5) * n) + 1):
			lamp.append(outer[i].lerp(inner[i], 0.55))
		if lamp.size() >= 2:
			draw_polyline(lamp, _lit(GOLD.lightened(0.25), glow), fw * 0.5, true)
	# its outline: seated in the header - cyan under the pointer
	var out := PackedVector2Array()
	for p in top:
		out.append(p)
	for i in range(bot.size() - 2, 0, -1):
		out.append(bot[i])
	out.append(top[0])
	for i in out.size():   # (half a pixel in: the line whole inside the button)
		out[i] = out[i].move_toward(c, 0.7)
	draw_polyline(out, Color(HUD, 0.8) if is_hovered() else _lit(PLATE_LO.darkened(0.6), lit, 0.9), 1.5 if is_hovered() else 1.0, true)
