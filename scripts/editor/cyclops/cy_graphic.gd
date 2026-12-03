class_name CyGraphic
extends Control
## Cyclops's picture of a step (CyExplain's `graphic` spec), drawn at the panel's size and animated in - one
## element after another: the file's map; a value (a number on its ruler, a vector's arrow in its axes, a
## colour's swatch, a list's cells, a dictionary's rows, a text, a switch - or its expression's tree); a
## function's card (its inputs flowing in, what it gives back flowing out, where it's called); a test's fork;
## a loop going round (its rounds counted); a match's fan; an assignment; a call's tree; a return; a class
## on its base; a signal; named numbers. Text never under 14 px (Settings.MIN_FONT).
##   graphic.show_spec(step["graphic"], CyExplain.KINDS[step["kind"]], triangles)

const BG := Color(0.035, 0.045, 0.08)
const PANEL := Color(0.1, 0.12, 0.19)
const LINE := Color(0.55, 0.65, 0.8)
const WHITE := Color(0.95, 0.95, 0.97)
const DIM := Color(0.62, 0.68, 0.78)
const FS := 15
const FS_SMALL := 14
const FS_BIG := 22
const STEP_T := 0.07   # s between one element's fade-in and the next's

var spec := {}
var accent := Color(1.0, 0.7, 0.3)
var tris := -1
var t := 0.0
var _n := 0            # (the element being drawn: its fade)
var _font: Font
var _code: Font


func _ready() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	_font = NeonTheme.body_font()
	_code = NeonTheme.code_font()


func show_spec(s: Dictionary, col: Color, triangles := -1) -> void:
	spec = s
	accent = col
	tris = triangles
	t = 0.0
	queue_redraw()


func set_tris(n: int) -> void:
	if n != tris:
		tris = n
		queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	t += delta
	if t < 3.0 or str(spec.get("kind", "")) == "loop":   # (the fade-ins; a loop's rounds go on)
		queue_redraw()


# --- Drawing helpers ---------------------------------------------------------------------------------

## The next element's opacity (each fades in after the last).
func _a() -> float:
	_n += 1
	return clampf((t - _n * STEP_T) / 0.3, 0.0, 1.0)


func _fit(s: String, w: float, fs: int, code := false) -> String:
	var f := _code if code else _font
	if f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w:
		return s
	var out := s
	while out.length() > 1 and f.get_string_size(out + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		out = out.substr(0, out.length() - 1)
	return out + "…"


func _tw(s: String, fs: int, code := false) -> float:
	return (_code if code else _font).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


## Text centred on `c` (or left at it), fitted into `w`.
func _text(c: Vector2, s: String, fs: int, col: Color, a: float, w := 9999.0, code := false, centred := true) -> void:
	if a <= 0.0 or s == "":
		return
	var f := _code if code else _font
	var fitted := _fit(s, w, fs, code)
	var x := c.x - (_tw(fitted, fs, code) / 2.0 if centred else 0.0)
	draw_string(f, Vector2(x, c.y + fs * 0.35), fitted, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col, col.a * a))


func _box(r: Rect2, col: Color, a: float, fill := PANEL, radius := 8, border := 2) -> void:
	if a <= 0.0:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(fill, fill.a * a)
	sb.border_color = Color(col, a)
	sb.set_border_width_all(border)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	draw_style_box(sb, r)


## A box with a label (and a caption under it).
func _labelled(r: Rect2, label: String, sub: String, col: Color, a: float, code := true, fill := PANEL) -> void:
	_box(r, col, a, fill)
	if sub == "":
		_text(r.get_center(), label, FS, WHITE, a, r.size.x - 12, code)
	else:
		_text(r.get_center() - Vector2(0, 9), label, FS, WHITE, a, r.size.x - 12, code)
		_text(r.get_center() + Vector2(0, 10), sub, FS_SMALL, DIM, a, r.size.x - 10)


func _arrow(p0: Vector2, p1: Vector2, col: Color, a: float, label := "", w := 2.5, bend := 0.0) -> void:
	if a <= 0.0 or p0.distance_to(p1) < 2.0:
		return
	var mid := (p0 + p1) / 2.0 + (p1 - p0).orthogonal().normalized() * bend
	var pts := PackedVector2Array()
	var n := 20
	for i in int(n * a) + 1:
		var u := float(i) / n
		pts.append(p0.lerp(mid, u).lerp(mid.lerp(p1, u), u))
	if pts.size() >= 2:
		draw_polyline(pts, Color(col, a), w, true)
		if a >= 1.0:
			var tip := pts[-1]
			var dir := (tip - pts[-2]).normalized()
			var h := 7.0 + w * 1.6
			draw_colored_polygon(PackedVector2Array([tip + dir * 2.0, tip - dir * h + dir.orthogonal() * h * 0.55, tip - dir * h - dir.orthogonal() * h * 0.55]), Color(col, a))
	if label != "" and a >= 1.0:
		var lc := (p0 + p1) / 2.0 + (p1 - p0).orthogonal().normalized() * (bend * 0.5 - 12.0)
		_text(lc, label, FS_SMALL, Color(col.lightened(0.35), 1.0), 1.0)


## A rounded chip with text (centred on `c`): its rect.
func _chip(c: Vector2, s: String, col: Color, a: float, code := true, max_w := 220.0) -> Rect2:
	var fitted := _fit(s, max_w, FS_SMALL, code)
	var w := _tw(fitted, FS_SMALL, code) + 20.0
	var r := Rect2(c - Vector2(w / 2.0, 13), Vector2(w, 26))
	if a > 0.0:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(col.darkened(0.65), 0.95 * a)
		sb.border_color = Color(col, a)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(13)
		sb.anti_aliasing = true
		draw_style_box(sb, r)
		_text(c, fitted, FS_SMALL, col.lightened(0.55), a, 9999.0, code)
	return r


func _draw() -> void:
	_n = 0
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	for x in range(0, int(size.x) + 1, 32):
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(0.3, 0.5, 0.8, 0.05), 1.0)
	for y in range(0, int(size.y) + 1, 32):
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(0.3, 0.5, 0.8, 0.05), 1.0)
	if size.x < 60 or size.y < 60:
		return
	var r := Rect2(Vector2(14, 12), size - Vector2(28, 24))
	if tris > 0:
		r.position.y += 30
		r.size.y -= 30
	match str(spec.get("kind", "")):
		"file_map":
			_file_map(r)
		"value":
			_value(r)
		"func":
			_func(r)
		"branch":
			_branch(r)
		"loop":
			_loop(r)
		"match":
			_match(r)
		"assign":
			_assign(r)
		"call":
			_tree(spec.get("tree", {}), r)
		"return":
			_return(r)
		"class":
			_class(r)
		"signal":
			_signal(r)
		"enum":
			_enum(r)
		"jump":
			_jump(r)
		_:
			_text(r.get_center(), str(spec.get("text", "")), FS, DIM, _a(), r.size.x)
	if tris > 0:   # (what this made in the build: lit in the viewport)
		var s := "%s triangle%s made here - lit in the viewport" % [_thousands(tris), "" if tris == 1 else "s"]
		var c := Vector2(size.x - 14 - (_tw(s, FS_SMALL) + 20) / 2.0, 24)
		var glow := 0.5 + 0.5 * sin(t * 3.0)
		_chip(c, s, Color(0.45, 0.95, 1.0).lightened(0.2 * glow), 1.0, false, size.x - 40)


static func _thousands(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out


# --- The pictures ------------------------------------------------------------------------------------

func _file_map(r: Rect2) -> void:
	var n := maxi(int(spec.get("lines", 1)), 1)
	_text(Vector2(r.position.x, r.position.y + 8), "%s - %d lines" % [str(spec.get("name", "")), n], 16, WHITE, _a(), r.size.x, false, false)
	var bar := Rect2(r.position + Vector2(0, 30), Vector2(r.size.x, 26))
	var a := _a()
	_box(bar, LINE, a, Color(0.08, 0.1, 0.15), 6, 1)
	var secs: Array = spec.get("sections", [])
	for s in secs:
		var x0 := bar.position.x + bar.size.x * (float(s["from"]) - 1.0) / n
		var x1 := bar.position.x + bar.size.x * float(s["to"]) / n
		var col: Color = CyExplain.KINDS.get(str(s["kind"]), DIM)
		draw_rect(Rect2(x0, bar.position.y + 3, maxf(x1 - x0 - 1.0, 1.5), bar.size.y - 6), Color(col, 0.85 * a))
	# The biggest parts, listed (as many as fit), in the file's order.
	var big := secs.duplicate()
	big.sort_custom(func(x, y): return int(x["to"]) - int(x["from"]) > int(y["to"]) - int(y["from"]))
	var rows := int((r.size.y - 100) / 24)
	var cols := 2 if r.size.x > 520 else 1
	var shown := big.slice(0, maxi(rows * cols, 0))
	shown.sort_custom(func(x, y): return int(x["from"]) < int(y["from"]))
	var cw := r.size.x / cols
	for i in shown.size():
		var s: Dictionary = shown[i]
		var col: Color = CyExplain.KINDS.get(str(s["kind"]), DIM)
		var p := r.position + Vector2(cw * (i / rows) if rows > 0 else 0.0, 76 + 24 * (i % maxi(rows, 1)))
		var ai := _a()
		draw_circle(p + Vector2(7, 0), 6, Color(col, ai))
		_text(p + Vector2(20, 0), "%s  · lines %d-%d" % [str(s["name"]), int(s["from"]), int(s["to"])], FS_SMALL, WHITE, ai, cw - 30, false, false)
	var counts: Dictionary = spec.get("counts", {})
	var chips: Array = []
	for k in ["const", "var", "func", "class", "signal"]:
		if int(counts.get(k, 0)) > 0:
			chips.append(["%d %s" % [int(counts[k]), {"const": "constants", "var": "variables", "func": "functions", "class": "classes", "signal": "signals"}[k]],
				CyExplain.KINDS[{"const": "data", "var": "data", "func": "func", "class": "class", "signal": "event"}[k]]])
	var x := r.position.x
	for c in chips:
		var w := _tw(str(c[0]), FS_SMALL) + 20.0
		if x + w > r.end.x:
			break
		_chip(Vector2(x + w / 2.0, r.end.y - 14), str(c[0]), c[1], _a(), false)
		x += w + 8


func _value(r: Rect2) -> void:
	var role := str(spec.get("role", ""))
	var name_r := Rect2(r.position + Vector2(0, r.size.y / 2.0 - 30), Vector2(minf(180.0, r.size.x * 0.32), 60))
	var a := _a()
	_text(Vector2(name_r.get_center().x, name_r.position.y - 16), role, FS_SMALL, accent, a)
	_labelled(name_r, str(spec.get("name", "")), str(spec.get("type", "")), accent, a)
	var vr := Rect2(Vector2(name_r.end.x + 70, r.position.y), Vector2(r.end.x - name_r.end.x - 70, r.size.y))
	var lit: Dictionary = spec.get("value", {})
	var aa := _a()
	_arrow(Vector2(vr.position.x - 8, name_r.get_center().y), Vector2(name_r.end.x + 6, name_r.get_center().y), accent, aa, "holds")
	match str(lit.get("t", "")):
		"num":
			_number(vr, float(lit["v"]), str(lit.get("s", "")))
		"vec":
			_vector(vr, lit["v"], str(lit.get("s", "")))
		"color":
			_colour(vr, lit["c"])
		"array":
			_cells(vr, lit["items"])
		"dict":
			_rows(vr, lit["items"])
		"str":
			var b := Rect2(vr.position + Vector2(0, vr.size.y / 2.0 - 24), Vector2(vr.size.x, 48))
			var ab := _a()
			_box(b, Color(0.62, 0.86, 0.5), ab, PANEL)
			_text(b.get_center(), str(lit["s"]), FS, Color(0.62, 0.86, 0.5), ab, b.size.x - 16, true)
			_text(Vector2(b.get_center().x, b.position.y - 14), "text", FS_SMALL, DIM, ab)
		"bool":
			_switch(vr, bool(lit["v"]))
		"none":
			var b := Rect2(vr.position + Vector2(0, vr.size.y / 2.0 - 22), Vector2(minf(vr.size.x, 220), 44))
			_labelled(b, "null", "nothing yet", DIM, _a(), true, Color(0.06, 0.07, 0.1))
		_:
			_tree(spec.get("tree", {}), vr)


func _number(r: Rect2, v: float, s: String) -> void:
	var a := _a()
	_text(Vector2(r.get_center().x, r.position.y + r.size.y * 0.3), s if s != "" else str(v), 26, WHITE, a, r.size.x, true)
	var m := 1.0
	while m < absf(v) * 1.0001:
		m *= 10.0
	if absf(v) > 0.0 and absf(v) < 0.1:
		m = 0.1
	var lo := -m if v < 0.0 else 0.0
	var y := r.position.y + r.size.y * 0.62
	var x0 := r.position.x + 10
	var x1 := r.end.x - 10
	var ar := _a()
	draw_line(Vector2(x0, y), Vector2(x1, y), Color(LINE, ar), 2.0, true)
	for i in 11:
		var x := lerpf(x0, x1, i / 10.0)
		draw_line(Vector2(x, y - (8 if i % 5 == 0 else 4)), Vector2(x, y + (8 if i % 5 == 0 else 4)), Color(LINE, ar), 1.5)
	_text(Vector2(x0, y + 22), _num_s(lo), FS_SMALL, DIM, ar)
	_text(Vector2(x1, y + 22), _num_s(m), FS_SMALL, DIM, ar)
	var u := clampf(inverse_lerp(lo, m, v), 0.0, 1.0)
	var am := _a()
	var px := lerpf(x0, x1, u * am)
	draw_line(Vector2(x0, y), Vector2(px, y), Color(accent, am), 5.0, true)
	draw_circle(Vector2(px, y), 8.0, Color(accent, am))


static func _num_s(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else str(snappedf(v, 0.001))


func _vector(r: Rect2, comps: Array, kind: String) -> void:
	var c := r.get_center() + Vector2(-r.size.x * 0.12, r.size.y * 0.1)
	var L := minf(r.size.x * 0.3, r.size.y * 0.38)
	var axes := [[Vector2(1, 0.45).normalized(), Color(1.0, 0.4, 0.35), "x"], [Vector2(0, -1), Color(0.45, 0.9, 0.45), "y"], [Vector2(-0.9, 0.5).normalized(), Color(0.4, 0.6, 1.0), "z"]]
	if comps.size() == 2:
		axes = [[Vector2(1, 0), Color(1.0, 0.4, 0.35), "x"], [Vector2(0, -1) if kind.begins_with("Vector2") else Vector2(0, 1), Color(0.45, 0.9, 0.45), "y"]]
	var a := _a()
	for ax in axes:
		draw_line(c, c + ax[0] * L, Color(ax[1], 0.5 * a), 2.0, true)
		_text(c + ax[0] * (L + 14), str(ax[2]), FS_SMALL, ax[1], a)
	var big := 0.0
	for v in comps:
		big = maxf(big, absf(float(v)))
	if big <= 0.0:
		big = 1.0
	var p := c
	var av := _a()
	for i in mini(comps.size(), axes.size()):
		p += axes[i][0] * L * float(comps[i]) / big * av
	_arrow(c, p, accent, av, "", 3.0)
	draw_circle(c, 4, Color(WHITE, a))
	var label := "(%s)" % ", ".join(comps.map(func(x): return _num_s(float(x))))
	_text(Vector2(r.end.x - _tw(label, FS, true) / 2.0 - 6, r.position.y + 16), label, FS, WHITE, _a(), r.size.x, true)


func _colour(r: Rect2, col: Color) -> void:
	var sw := Rect2(r.position + Vector2(0, r.size.y * 0.15), Vector2(minf(r.size.x * 0.55, 220.0), r.size.y * 0.55))
	var a := _a()
	if col.a < 1.0:   # (a checkerboard behind a see-through colour)
		for i in int(sw.size.x / 12) + 1:
			for j in int(sw.size.y / 12) + 1:
				var cr := Rect2(sw.position + Vector2(i * 12, j * 12), Vector2(12, 12)).intersection(sw)
				draw_rect(cr, Color(0.8, 0.8, 0.8, a) if (i + j) % 2 == 0 else Color(0.5, 0.5, 0.5, a))
	_box(sw, WHITE, a, Color(col, col.a), 10, 2)
	var tx := sw.end.x + 16
	var ab := _a()
	for i in 4:
		var nm: String = ["red", "green", "blue", "alpha"][i]
		var v: float = [col.r, col.g, col.b, col.a][i]
		var y := sw.position.y + 12 + i * 26
		_text(Vector2(tx, y), "%s %s" % [nm, _num_s(v)], FS_SMALL, [Color(1.0, 0.45, 0.4), Color(0.45, 0.9, 0.45), Color(0.45, 0.65, 1.0), DIM][i], ab, r.end.x - tx, false, false)
	_text(Vector2(sw.get_center().x, sw.end.y + 18), "#" + col.to_html(col.a < 1.0), FS_SMALL, DIM, ab, sw.size.x, true)


func _cells(r: Rect2, items: Array) -> void:
	var n := mini(items.size(), 8)
	if n == 0:
		_labelled(Rect2(r.position + Vector2(0, r.size.y / 2.0 - 22), Vector2(120, 44)), "[ ]", "empty", accent, _a())
		return
	var cw := minf((r.size.x - 10) / n, 130.0)
	var y := r.get_center().y - 20
	for i in n:
		var a := _a()
		var cr := Rect2(Vector2(r.position.x + i * cw, y), Vector2(cw - 6, 44))
		_box(cr, accent, a, PANEL, 6)
		_text(cr.get_center(), str(items[i]), FS_SMALL, WHITE, a, cr.size.x - 8, true)
		_text(Vector2(cr.get_center().x, cr.position.y - 12), str(i), FS_SMALL, DIM, a)
	if items.size() > n:
		_text(Vector2(r.get_center().x, y + 66), "+%d more" % (items.size() - n), FS_SMALL, DIM, _a())


func _rows(r: Rect2, items: Array) -> void:
	var n := mini(items.size(), int(r.size.y / 32))
	var kw := r.size.x * 0.42
	for i in n:
		var a := _a()
		var y := r.position.y + 6 + i * 32
		_chip(Vector2(r.position.x + kw / 2.0, y + 13), str(items[i][0]), Color(1.0, 0.82, 0.4), a, true, kw - 24)
		_arrow(Vector2(r.position.x + kw + 2, y + 13), Vector2(r.position.x + kw + 30, y + 13), LINE, a, "", 2.0)
		_text(Vector2(r.position.x + kw + 40, y + 13), str(items[i][1]), FS_SMALL, WHITE, a, r.size.x - kw - 44, true, false)
	if items.size() > n:
		_text(Vector2(r.get_center().x, r.end.y - 10), "+%d more" % (items.size() - n), FS_SMALL, DIM, _a())


func _switch(r: Rect2, on: bool) -> void:
	var a := _a()
	var sr := Rect2(r.position + Vector2(10, r.size.y / 2.0 - 20), Vector2(84, 40))
	_box(sr, accent if on else DIM, a, Color(accent.darkened(0.5), 1.0) if on else Color(0.1, 0.1, 0.13), 20)
	draw_circle(Vector2(sr.end.x - 20 if on else sr.position.x + 20, sr.get_center().y), 14, Color(WHITE, a))
	_text(Vector2(sr.end.x + 40, sr.get_center().y), "true" if on else "false", 18, WHITE, a, 200, true)


## An expression's tree in `r`: leaves at the bottom, operations and calls over them.
func _tree(v: Dictionary, r: Rect2) -> void:
	if v.is_empty():
		_text(r.get_center(), "-", FS, DIM, _a())
		return
	var leaves := _leaves(v)
	var depth := _depth(v)
	var lh := clampf(r.size.y / depth, 56.0, 86.0)
	var cw := r.size.x / maxf(leaves, 1.0)
	var places := []   # [node, center, level]
	var walk := func(walk: Callable, n: Dictionary, x0: float, level: int) -> float:
		var kids: Array = (n.get("kids", []) as Array).filter(func(k): return not (k as Dictionary).is_empty())
		var cx := 0.0
		if kids.is_empty():
			cx = x0 + cw / 2.0
		else:
			var x := x0
			var first := 0.0
			var last := 0.0
			for i in kids.size():
				var kc: float = walk.call(walk, kids[i], x, level + 1)
				if i == 0:
					first = kc
				last = kc
				x += cw * _leaves(kids[i])
			cx = (first + last) / 2.0
		places.append([n, Vector2(cx, r.position.y + 24 + level * lh), level])
		return cx
	walk.call(walk, v, r.position.x, 0)
	places.sort_custom(func(p, q): return int(p[2]) < int(q[2]))
	var at := {}
	for p in places:
		at[p[0]] = p[1]
	for p in places:   # (the edges, under the boxes)
		var n: Dictionary = p[0]
		for k in n.get("kids", []):
			if at.has(k):
				draw_line(p[1] + Vector2(0, 20), at[k] - Vector2(0, 20), Color(LINE, 0.55 * clampf(t * 2.0, 0.0, 1.0)), 2.0, true)
	for p in places:
		var n: Dictionary = p[0]
		var a := _a()
		var col := accent if str(n.get("kind", "")) == "op" else (Color(0.45, 0.92, 0.55) if str(n.get("kind", "")) == "call" else LINE)
		var w := minf(cw * maxf(_leaves(n), 1.0) - 8.0, maxf(_tw(str(n.get("label", "")), FS, true), _tw(str(n.get("sub", "")), FS_SMALL)) + 24.0)
		w = clampf(w, 40.0, maxf(cw * _leaves(n) - 6.0, 40.0))
		var br := Rect2(p[1] - Vector2(w / 2.0, 20), Vector2(w, 40))
		_labelled(br, str(n.get("label", "")), str(n.get("sub", "")), col, a, true, PANEL if str(n.get("kind", "")) != "leaf" else Color(0.07, 0.085, 0.13))
		if n.has("tag"):
			_text(Vector2(br.get_center().x, br.position.y - 9), str(n["tag"]), FS_SMALL, accent.lightened(0.3), a, br.size.x + 30)


func _leaves(n: Dictionary) -> float:
	var kids: Array = (n.get("kids", []) as Array).filter(func(k): return not (k as Dictionary).is_empty())
	if kids.is_empty():
		return 1.0
	var s := 0.0
	for k in kids:
		s += _leaves(k)
	return s


func _depth(n: Dictionary) -> int:
	var d := 0
	for k in n.get("kids", []):
		if not (k as Dictionary).is_empty():
			d = maxi(d, _depth(k))
	return d + 1


func _func(r: Rect2) -> void:
	var params: Array = spec.get("params", [])
	var callers: Array = spec.get("callers", [])
	var bh := 64.0
	var bw := clampf(r.size.x * 0.3, 140.0, 260.0)
	var box := Rect2(Vector2(r.get_center().x - bw / 2.0, r.position.y + (r.size.y - (40 if not callers.is_empty() else 0)) / 2.0 - bh / 2.0), Vector2(bw, bh))
	var a := _a()
	_labelled(box, str(spec.get("name", "")) + "()", "static function" if spec.get("static", false) else "function", accent, a)
	var lx := r.position.x
	var lw := box.position.x - lx - 40
	var n := params.size()
	for i in n:
		var ai := _a()
		var y := box.get_center().y + (i - (n - 1) / 2.0) * 34
		var p: Dictionary = params[i]
		var s := str(p["name"]) + (": " + str(p["type"]) if str(p["type"]) != "" else "") + (" = " + str(p["def"]) if str(p["def"]) != "" else "")
		var cr := _chip(Vector2(lx + minf(lw, _tw(s, FS_SMALL, true) + 20) / 2.0, y), s, CyExplain.PART["input"], ai, true, lw - 20)
		_arrow(Vector2(cr.end.x + 4, y), Vector2(box.position.x - 4, box.get_center().y + (i - (n - 1) / 2.0) * 10), CyExplain.PART["input"], ai, "", 2.0)
	if n == 0:
		_text(Vector2(box.position.x - 60, box.get_center().y), "no inputs", FS_SMALL, DIM, _a())
	var ret := str(spec.get("ret", ""))
	var ar := _a()
	var rs := ret if ret != "" and ret != "void" else "nothing"
	var rx := box.end.x + 60
	var rw := minf(r.end.x - rx, _tw(rs, FS_SMALL, true) + 20)
	if r.end.x - rx >= minf(_tw(rs, FS_SMALL, true) + 20, 90.0):
		_arrow(Vector2(box.end.x + 4, box.get_center().y), Vector2(rx - 4, box.get_center().y), CyExplain.PART["type"], ar, "gives", 2.5)
		_chip(Vector2(rx + rw / 2.0, box.get_center().y), rs, CyExplain.PART["type"], ar, true, r.end.x - rx - 10)
	else:   # (no room on its right: under it)
		var cy := box.end.y + 46
		_arrow(Vector2(box.get_center().x + 30, box.end.y + 4), Vector2(box.get_center().x + 30, cy - 15), CyExplain.PART["type"], ar, "", 2.5)
		_chip(Vector2(box.get_center().x + 30, cy), "gives " + rs, CyExplain.PART["type"], ar, true, r.size.x - 20)
	if not callers.is_empty():
		var y := r.end.y - 14
		var s := "called on line%s %s" % ["s" if callers.size() > 1 else "", ", ".join(callers.slice(0, 10).map(func(l): return str(l))) + ("..." if callers.size() > 10 else "")]
		var ac := _a()
		_chip(Vector2(r.get_center().x, y), s, LINE, ac, false, r.size.x - 20)
		_arrow(Vector2(r.get_center().x, y - 16), Vector2(r.get_center().x, box.end.y + 4), LINE, ac, "", 2.0)


func _branch(r: Rect2) -> void:
	var word := str(spec.get("word", "if"))
	var dw := clampf(r.size.x * 0.36, 150.0, 300.0)
	var dh := 74.0
	var c := Vector2(r.position.x + dw / 2.0 + 4, r.position.y + r.size.y * 0.36)
	var a := _a()
	var label := str(spec.get("code", ""))
	if word == "else":
		_labelled(Rect2(c - Vector2(dw / 2.0, 26), Vector2(dw, 52)), "otherwise", "none of the tests above", accent, a, false)
	else:
		var pts := PackedVector2Array([c + Vector2(0, -dh / 2.0), c + Vector2(dw / 2.0, 0), c + Vector2(0, dh / 2.0), c + Vector2(-dw / 2.0, 0)])
		draw_colored_polygon(pts, Color(PANEL, a))
		pts.append(pts[0])
		draw_polyline(pts, Color(accent, a), 2.0, true)
		_text(c - Vector2(0, 8), label + ("?" if word != "when" else ""), FS, WHITE, a, dw * 0.62, true)
		_text(c + Vector2(0, 12), {"if": "the test", "elif": "or else, the test", "when": "is it this?"}.get(word, ""), FS_SMALL, DIM, a, dw * 0.6)
	var yes := Rect2(Vector2(c.x + dw / 2.0 + 50, r.position.y + r.size.y * 0.06), Vector2(minf(r.end.x - c.x - dw / 2.0 - 50, 260.0), 48))
	var no := Rect2(Vector2(c.x + dw / 2.0 + 50, r.position.y + r.size.y * 0.6), yes.size)
	var ay := _a()
	_arrow(c + Vector2(dw / 4.0, -dh / 4.0 if word != "else" else -26.0), Vector2(yes.position.x - 4, yes.get_center().y), Color(0.45, 0.92, 0.55), ay, "yes" if word != "else" else "", 2.5, -20.0)
	_labelled(yes, "the lines under it", "run", Color(0.45, 0.92, 0.55), ay, false)
	if word != "else":
		var an := _a()
		_arrow(c + Vector2(dw / 4.0, dh / 4.0), Vector2(no.position.x - 4, no.get_center().y), Color(1.0, 0.45, 0.4), an, "no", 2.5, 20.0)
		_labelled(no, "skipped", {"if": "an elif or else next, if any", "elif": "the next elif or else", "when": "the next pattern"}.get(word, ""), Color(1.0, 0.45, 0.4), an, false)
	var cond: Dictionary = spec.get("cond", {})
	if not (cond.get("kids", []) as Array).is_empty() and r.size.y > 300:
		_tree(cond, Rect2(Vector2(r.position.x, r.position.y + r.size.y * 0.62), Vector2(c.x + dw / 2.0 - r.position.x, r.size.y * 0.38)))


func _loop(r: Rect2) -> void:
	var word := str(spec.get("word", "for"))
	var v := str(spec.get("var", ""))
	var count := int(spec.get("count", -1))
	var c := Vector2(r.position.x + minf(r.size.x * 0.3, 170.0), r.position.y + r.size.y * 0.42)
	var rad := minf(minf(r.size.y * 0.32, r.size.x * 0.2), 90.0)
	var a := _a()
	draw_arc(c, rad, -PI * 0.75, PI * 1.05, 48, Color(accent, a), 3.0, true)
	var tip := c + Vector2(cos(PI * 1.05), sin(PI * 1.05)) * rad
	var dir := Vector2(-sin(PI * 1.05), cos(PI * 1.05))
	draw_colored_polygon(PackedVector2Array([tip + dir * 12, tip - dir * 2 + dir.orthogonal() * 8, tip - dir * 2 - dir.orthogonal() * 8]), Color(accent, a))
	var body := Rect2(c - Vector2(rad * 0.8, 20), Vector2(rad * 1.6, 40))
	_labelled(body, "its lines" if body.size.x < 110 else "the lines under it", "each round", accent, a, false)
	var ang := -PI * 0.75 + fmod(t * 1.6, PI * 1.8)   # (a round going round)
	var orbit := c + Vector2(cos(ang), sin(ang)) * rad
	if word == "for":
		_chip(orbit, v, CyExplain.PART["name"], a, true, 120)
	else:
		draw_circle(orbit, 7, Color(CyExplain.PART["test"], a))
	var tx := c.x + rad + 40
	var aw := _a()
	_text(Vector2(tx, r.position.y + 14), ("for each %s in" % v) if word == "for" else "while", FS, DIM, aw, r.end.x - tx, false, false)
	var it: Dictionary = spec.get("iter", {})
	var tr := Rect2(Vector2(tx, r.position.y + 30), Vector2(r.end.x - tx, r.size.y * 0.55))
	if not it.is_empty() and (it.get("kids", []) as Array).size() > 0 and tr.size.x > 160:
		_tree(it, tr)
	else:
		_chip(Vector2(tx + minf(tr.size.x, _tw(str(spec.get("code", "")), FS_SMALL, true) + 20) / 2.0, r.position.y + 50), str(spec.get("code", "")), CyExplain.PART["value"], aw, true, tr.size.x - 10)
	if count > 0:   # (its rounds, one lit at a time)
		var n := mini(count, 12)
		var cw := minf((r.size.x - 10) / n, 56.0)
		var y := r.end.y - 26
		var cur := int(t * 2.0) % count
		for i in n:
			var ai := _a()
			var cr := Rect2(Vector2(r.position.x + i * cw, y - 16), Vector2(cw - 5, 32))
			var lit := i == cur if cur < n else false
			_box(cr, accent if lit else LINE, ai, Color(accent.darkened(0.45), 1.0) if lit else PANEL, 6, 2 if lit else 1)
			_text(cr.get_center(), str(i), FS_SMALL, WHITE, ai, cr.size.x - 4, true)
		if count > n:
			_text(Vector2(r.position.x + n * cw + 26, y), "… %d" % (count - 1), FS_SMALL, DIM, _a())
		_text(Vector2(r.position.x, y - 30), "%s = round %d of %d" % [v, cur + 1, count], FS_SMALL, DIM, 1.0 if t > 1.0 else 0.0, r.size.x, false, false)


func _match(r: Rect2) -> void:
	var a := _a()
	var sb := Rect2(Vector2(r.position.x, r.get_center().y - 26), Vector2(minf(r.size.x * 0.3, 200.0), 52))
	_labelled(sb, str(spec.get("code", "")), "the value", accent, a)
	var labels := ["pattern 1", "pattern 2", "_  (anything else)"]
	for i in 3:
		var ai := _a()
		var pr := Rect2(Vector2(sb.end.x + 80, r.position.y + 10 + i * (r.size.y - 20) / 3.0), Vector2(minf(r.end.x - sb.end.x - 80, 240.0), 44))
		_arrow(Vector2(sb.end.x + 4, sb.get_center().y), Vector2(pr.position.x - 4, pr.get_center().y), CyExplain.PART["test"], ai, "fits?" if i == 0 else "", 2.0)
		_labelled(pr, labels[i], "its lines run" if i == 0 else "", CyExplain.PART["test"], ai, true)


func _assign(r: Rect2) -> void:
	var tw := clampf(_tw(str(spec.get("target", "")), FS, true) + 30, 90.0, r.size.x * 0.34)
	var tb := Rect2(Vector2(r.position.x, r.get_center().y - 30), Vector2(tw, 60))
	var a := _a()
	_labelled(tb, str(spec.get("target", "")), "changes", CyExplain.PART["name"], a)
	var vr := Rect2(Vector2(tb.end.x + 90, r.position.y), Vector2(r.end.x - tb.end.x - 90, r.size.y))
	var aa := _a()
	var op := str(spec.get("op", "="))
	_arrow(Vector2(vr.position.x - 8, tb.get_center().y), Vector2(tb.end.x + 6, tb.get_center().y), CyExplain.PART["how"], aa, str(spec.get("word", "")))
	if op != "=":
		_text(Vector2(tb.get_center().x, tb.end.y + 22), "%s = %s %s ..." % [str(spec.get("target", "")), str(spec.get("target", "")), op.trim_suffix("=")], FS_SMALL, DIM, aa, r.size.x * 0.5, true)
	_tree(spec.get("value", {}), vr)


func _return(r: Rect2) -> void:
	var a := _a()
	var fb := Rect2(Vector2(r.position.x, r.get_center().y - 30), Vector2(minf(r.size.x * 0.28, 180.0), 60))
	_labelled(fb, str(spec.get("fn", "")) + "()", "stops here", accent, a)
	var v: Dictionary = spec.get("value", {})
	var vr := Rect2(Vector2(fb.end.x + 100, r.position.y), Vector2(r.end.x - fb.end.x - 100, r.size.y))
	var aa := _a()
	_arrow(Vector2(fb.end.x + 6, fb.get_center().y), Vector2(vr.position.x - 8, fb.get_center().y), accent, aa, "gives back" if not v.is_empty() else "back to the caller")
	if v.is_empty():
		_labelled(Rect2(vr.position + Vector2(0, vr.size.y / 2.0 - 22), Vector2(minf(vr.size.x, 200.0), 44)), "the caller", "goes on", DIM, _a(), false)
	else:
		_tree(v, vr)


func _class(r: Rect2) -> void:
	var w := minf(r.size.x * 0.5, 280.0)
	var base := Rect2(Vector2(r.get_center().x - w / 2.0, r.position.y + 6), Vector2(w, 52))
	var me := Rect2(Vector2(base.position.x, r.end.y - 64), Vector2(w, 58))
	var a := _a()
	var about := CyExplain.class_words(str(spec.get("base", "")))
	_labelled(base, str(spec.get("base", "")), CyExplain._short(about, 44) if about != "" else "what it builds on", LINE, a)
	var b := _a()
	_labelled(me, str(spec.get("name", "")), "this script", accent, b)
	_arrow(Vector2(me.get_center().x, me.position.y - 4), Vector2(base.get_center().x, base.end.y + 6), accent, b, "is a", 3.0)


func _signal(r: Rect2) -> void:
	var c := Vector2(r.position.x + r.size.x * 0.3, r.get_center().y)
	var a := _a()
	_labelled(Rect2(c - Vector2(80, 26), Vector2(160, 52)), str(spec.get("name", "")), "signal", accent, a)
	for i in 3:   # (it's sent out)
		var ph := fmod(t * 0.8 + i / 3.0, 1.0)
		draw_arc(c + Vector2(80, 0), 20 + ph * 90, -0.6, 0.6, 16, Color(accent, (1.0 - ph) * a), 2.0, true)
	var params: Array = spec.get("params", [])
	for i in params.size():
		_chip(Vector2(r.end.x - 90, r.position.y + 30 + i * 34), str(params[i]["name"]), CyExplain.PART["input"], _a(), true, 160)
	_text(Vector2(c.x, c.y + 50), ".emit()  sends it - .connect(f)  hooks f to it", FS_SMALL, DIM, _a(), r.size.x)


func _enum(r: Rect2) -> void:
	var items: Array = spec.get("items", [])
	var n := mini(items.size(), int(r.size.y / 32) * 2)
	for i in n:
		var col := i / maxi(int(r.size.y / 32), 1)
		var row := i % maxi(int(r.size.y / 32), 1)
		var a := _a()
		var p := r.position + Vector2(col * r.size.x / 2.0, 14 + row * 32)
		_chip(p + Vector2(18, 0), str(i), DIM, a, false)
		_text(p + Vector2(44, 0), "=  " + str(items[i]), FS, WHITE, a, r.size.x / 2.0 - 50, true, false)


func _jump(r: Rect2) -> void:
	var word := str(spec.get("word", ""))
	var a := _a()
	var c := r.get_center()
	if word == "pass":
		_labelled(Rect2(c - Vector2(90, 24), Vector2(180, 48)), "pass", "nothing happens", DIM, a, true, Color(0.06, 0.07, 0.1))
		return
	var rad := minf(r.size.y * 0.32, 80.0)
	var lc := c - Vector2(r.size.x * 0.15, 0)
	draw_arc(lc, rad, 0, TAU, 48, Color(LINE, 0.6 * a), 2.0, true)
	_text(lc, "the loop", FS_SMALL, DIM, a)
	var b := _a()
	if word == "break":
		_arrow(lc + Vector2(rad, 0), lc + Vector2(rad + 140, 0), accent, b, "out", 3.0)
		_text(lc + Vector2(rad + 150, 0), "what's after the loop", FS_SMALL, WHITE, b, r.end.x - lc.x - rad - 150, false, false)
	else:
		_arrow(lc + Vector2(rad * 0.7, rad * 0.7), lc + Vector2(rad * 0.7, -rad * 0.7), accent, b, "next round", 3.0, -60.0)
