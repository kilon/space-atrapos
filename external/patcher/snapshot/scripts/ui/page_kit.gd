extends RefCounted
## The pieces the Automaton's pages are built of (2026-12-22): segmented bars, an experience bar, an item's stage (its
## picture large over a lit pad), a material's chip (its picture, how many of how many), a radar of values. Drawn in the
## palette (NeonTheme) by what the control carries in its metas. No class_name (live reload): loaded by path.

const CELL := 13.0
const SLANT := 5.0
const BAD := Color(1.0, 0.45, 0.38)


## A row of slanted cells filling `r`, lit up to `v` (0..1) in `col` - the last one part lit.
static func cells(ci: CanvasItem, r: Rect2, v: float, col: Color, cell := CELL) -> void:
	var n := maxi(3, int((r.size.x - SLANT) / cell))
	var w := (r.size.x - SLANT) / n
	for i in n:
		var x := r.position.x + i * w
		var k := clampf(v * n - i, 0.0, 1.0)
		var t := i / float(n - 1)
		var p := PackedVector2Array([Vector2(x + SLANT, r.position.y), Vector2(x + SLANT + w - 2.5, r.position.y),
			Vector2(x + w - 2.5, r.end.y), Vector2(x, r.end.y)])
		var dark := Color(col.darkened(0.74), 0.85)
		var on := col.darkened(0.42).lerp(col.lightened(0.08), t)
		var top := dark.lerp(on.lightened(0.12), k)
		var low := dark.lerp(on.darkened(0.3), k)
		ci.draw_polygon(p, PackedColorArray([top, top, low, low]))
	if v > 0.0:   # (how far: a lit marker at the fill's end)
		var mx := r.position.x + SLANT * 0.5 + (r.size.x - SLANT) * clampf(v, 0.0, 1.0)
		ci.draw_line(Vector2(mx + SLANT * 0.5, r.position.y - 3.0), Vector2(mx - SLANT * 0.5, r.end.y + 3.0), col.lightened(0.55), 2.0, true)


## `t` on a dark plate from (x, the middle of `r`).
static func figure(ci: Control, r: Rect2, x: float, t: String, size: int, col := Color.WHITE) -> void:
	var f := ci.get_theme_font("font", "Label")
	var y := r.position.y + (r.size.y + f.get_ascent(size) - f.get_descent(size)) * 0.5
	ci.draw_string_outline(f, Vector2(x, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0.02, 0.012, 0.005, 0.95))
	ci.draw_string(f, Vector2(x, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


## A bar made of cells following a ProgressBar's value (the level's experience).
static func xp_bar(w := 300.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(w, 16)
	b.show_percentage = false
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_stylebox_override("fill", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	b.draw.connect(func(): cells(b, Rect2(Vector2.ZERO, b.size), b.value / maxf(b.max_value, 1.0), NeonTheme.CYAN))
	return b


## Item `id`'s picture large over a pad of light: rings, a scale round it, brackets at the corners. set_meta("id" / "col")
## + queue_redraw to change it.
static func stage(sz: Vector2) -> Control:
	var c := Control.new()
	c.custom_minimum_size = sz
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	c.add_to_group("item_slots")   # (redrawn when the pictures are taken)
	c.draw.connect(_draw_stage.bind(c))
	return c


static func _draw_stage(c: Control) -> void:
	var col: Color = c.get_meta("col", NeonTheme.CYAN)
	var sz := c.size
	var r := Rect2(Vector2.ZERO, sz)
	c.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(sz.x, 0), sz, Vector2(0, sz.y)]),
		PackedColorArray([Color(col.darkened(0.9), 0.25), Color(col.darkened(0.9), 0.25), Color(col.darkened(0.7), 0.5), Color(col.darkened(0.7), 0.5)]))
	var at := Vector2(sz.x * 0.5, sz.y * float(c.get_meta("pad", 0.8)))
	var R := minf(sz.x * 0.36, sz.y * 0.62)
	for k in 3:   # (the pad, seen from a little above)
		var ring := PackedVector2Array()
		for i in 65:
			var a := TAU * i / 64.0
			ring.append(at + Vector2(cos(a), sin(a) * 0.24) * R * (1.0 - k * 0.2))
		c.draw_polyline(ring, Color(col, [0.65, 0.3, 0.18][k]), [2.0, 1.0, 1.0][k], true)
	var marks := PackedVector2Array()
	for i in 48:
		var a := TAU * i / 48.0
		var d := Vector2(cos(a), sin(a) * 0.24)
		marks.append(at + d * R * 1.04)
		marks.append(at + d * R * (1.12 if i % 4 == 0 else 1.07))
	c.draw_multiline(marks, Color(col, 0.4), 1.0)
	var L := 16.0
	for q in [[Vector2(1, 1), Vector2.ZERO], [Vector2(-1, 1), Vector2(sz.x, 0)], [Vector2(1, -1), Vector2(0, sz.y)], [Vector2(-1, -1), sz]]:
		var o: Vector2 = q[1] + q[0] * 1.0
		c.draw_polyline(PackedVector2Array([o + Vector2(q[0].x * L, 0), o, o + Vector2(0, q[0].y * L)]), Color(col, 0.8), 2.0)
	var id := str(c.get_meta("id", ""))
	if id != "":
		var s := minf(sz.x, sz.y) * float(c.get_meta("big", 0.84))
		Items.draw_icon(c, id, Rect2((sz - Vector2(s, s)) * 0.5 - Vector2(0, sz.y * 0.02), Vector2(s, s)))


## A material a recipe takes: its picture, how many you have of how many - red while it's short.
static func chip(id: String, have: int, need: int, px := 34.0, named := false) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	h.tooltip_text = "%s: %d of %d" % [Items.display_name(id), have, need]
	var s := ItemSlot.make(id, 0, px)
	s.show_count = false
	s.mouse_filter = Control.MOUSE_FILTER_PASS
	s.tooltip_text = h.tooltip_text
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(s)
	var ok := have >= need
	var l := UI.label(("%s   %d / %d" if named else "%s%d/%d") % [Items.display_name(id) if named else "", mini(have, 999), need], 15 if named else 14, NeonTheme.TEXT if ok else BAD)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	return h


## A radar: metas "rows" [[name, 0..1, the figure, colour]...]. Rings at each quarter, a spoke each, the values one lit shape.
static func radar(sz: Vector2) -> Control:
	var c := Control.new()
	c.custom_minimum_size = sz
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(_draw_radar.bind(c))
	return c


static func _draw_radar(c: Control) -> void:
	var rows: Array = c.get_meta("rows", [])
	var n := rows.size()
	if n < 3:
		return
	var fs := Settings.fs("menu", 15)
	var f := c.get_theme_font("font", "Label")
	var at := c.size * 0.5
	var R := minf(c.size.x * 0.5 - fs * 7.0, c.size.y * 0.5 - fs * 2.6)
	var dir := func(i: int) -> Vector2: return Vector2.UP.rotated(TAU * i / n)
	for k in range(1, 5):
		var loop := PackedVector2Array()
		for i in n + 1:
			loop.append(at + dir.call(i % n) * R * k / 4.0)
		if k == 4:
			c.draw_colored_polygon(loop.slice(0, n), Color(NeonTheme.CYAN.darkened(0.8), 0.35))
		c.draw_polyline(loop, Color(NeonTheme.CYAN, 0.75 if k == 4 else 0.2), 2.0 if k == 4 else 1.0, true)
	var shape := PackedVector2Array()
	for i in n:
		var d: Vector2 = dir.call(i)
		c.draw_line(at, at + d * R, Color(NeonTheme.CYAN, 0.22), 1.0, true)
		shape.append(at + d * R * maxf(float(rows[i][1]), 0.045))
	c.draw_colored_polygon(shape, Color(NeonTheme.CYAN, 0.38))
	var loop := shape.duplicate()
	loop.append(shape[0])
	c.draw_polyline(loop, NeonTheme.PINK, 2.0, true)
	for i in n:
		var col: Color = rows[i][3]
		var d: Vector2 = dir.call(i)
		c.draw_circle(shape[i], 4.5, col, true, -1.0, true)
		c.draw_circle(at + d * R, 3.0, Color(col, 0.9), true, -1.0, true)
		var p := at + d * (R + fs * 1.0)
		var lines := [str(rows[i][0]), str(rows[i][2])]
		for j in 2:
			var w := f.get_string_size(lines[j], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var x := p.x - w * 0.5 + d.x * w * 0.5
			var y := p.y + d.y * fs * 0.8 + fs * (0.0 if j == 0 else 1.15)
			c.draw_string(f, Vector2(x, y), lines[j], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, NeonTheme.TEXT_DIM if j == 0 else col)
