class_name CyMap
extends CyGraphic
## Cyclops's interactive, animated pictures (the older kinds drawn by CyGraphic):
##  arch   - the game's layers (core, rules, 3D world, menus, editors): the file in its layer, the files it uses
##           and the files that use it, linked - pulses running along the links; its folder's principles.
##  inside - the file's blocks; which call which (pulses); its ways in glowing (called from outside / by the engine).
##  links  - a function between its callers (left) and what it calls (right): this file's helpers, the game's other
##           classes, the engine; pulses run from the callers through it to what it calls.
##  flow   - a function's body as a flowchart; a marker runs it - down the steps, round each loop, into each choice,
##           out at a return - again and again.
##  tune   - what comes in (its inputs), the dials (the constants it reads), who depends on it.
##  table  - a run of constants / variables: each one's value and how much it's used.
## Every box can be clicked: a card with more (its doc, its value, the statement explained...) and, where it
## leads somewhere, Go there (the `go` signal: {path, line} / {line} / {cls, fn}). Hovered boxes light up.
##   map.show_spec(page["graphic"], colour)    map.card_text = func(info) -> [title, text]   (a flow node's words)

signal go(link: Dictionary)

const NEW := ["arch", "inside", "links", "flow", "tune", "table"]
const K_COL := {"file": Color(0.45, 0.85, 1.0), "game": Color(1.0, 0.78, 0.35), "engine": Color(0.62, 0.7, 0.95),
	"make": Color(0.5, 0.95, 0.6), "caller": Color(1.0, 0.55, 0.75), "func": Color(0.45, 0.85, 1.0), "data": Color(0.62, 0.9, 0.55),
	"class": Color(1.0, 0.72, 0.35), "event": Color(0.95, 0.55, 0.95)}
const LAYER_COL := {"core": Color(0.6, 0.7, 0.95), "sim": Color(0.5, 0.95, 0.65), "world": Color(1.0, 0.72, 0.35),
	"ui": Color(0.95, 0.55, 0.85), "editor": Color(0.45, 0.85, 1.0)}
const FLOW_COL := {"do": Color(0.62, 0.72, 0.95), "var": Color(0.62, 0.9, 0.55), "loop": Color(0.4, 0.85, 1.0),
	"branch": Color(1.0, 0.75, 0.35), "give": Color(1.0, 0.55, 0.75), "wait": Color(0.85, 0.65, 1.0), "stop": Color(0.75, 0.75, 0.8)}

## Words for a clicked box that needs the lesson (a flow step's statement): func(info) -> [title, text].
var card_text: Callable
var _hits: Array = []      # [{r, info}] - this frame's boxes
var _hover := -1
var _card := {}            # the open card: {info, title, text}
var _card_r := Rect2()
var _go_r := Rect2()
var _close_r := Rect2()


func _ready() -> void:
	super._ready()
	mouse_filter = MOUSE_FILTER_STOP


func show_spec(s: Dictionary, col: Color, triangles := -1) -> void:
	_card = {}
	_hover = -1
	super.show_spec(s, col, triangles)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if str(spec.get("kind", "")) in NEW:
		t += delta
		queue_redraw()   # (always moving: pulses, the flow's marker)
	else:
		super._process(delta)


func _draw() -> void:
	var k := str(spec.get("kind", ""))
	if not k in NEW:
		_hits.clear()
		super._draw()
		return
	_n = 0
	_hits.clear()
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	for x in range(0, int(size.x) + 1, 32):
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(0.3, 0.5, 0.8, 0.05), 1.0)
	for y in range(0, int(size.y) + 1, 32):
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(0.3, 0.5, 0.8, 0.05), 1.0)
	if size.x < 120 or size.y < 90:
		return
	var r := Rect2(Vector2(12, 10), size - Vector2(24, 20))
	match k:
		"arch":
			_arch(r)
		"inside":
			_inside(r)
		"links":
			_links(r)
		"flow":
			_flow(r)
		"tune":
			_tune(r)
		"table":
			_table(r)
	if _hover >= 0 and _hover < _hits.size():
		var hr: Rect2 = _hits[_hover]["r"]
		_box(hr.grow(3), Color(1, 1, 1, 0.9), 1.0, Color(1, 1, 1, 0.06), 9, 2)
	_draw_card()


# --- Interaction -----------------------------------------------------------------------------------------

func _hit(r: Rect2, info: Dictionary) -> void:
	_hits.append({"r": r, "info": info})


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var h := -1
		if _card.is_empty() or not _card_r.has_point(e.position):
			for i in range(_hits.size() - 1, -1, -1):
				if (_hits[i]["r"] as Rect2).has_point(e.position):
					h = i
					break
		if h != _hover:
			_hover = h
			queue_redraw()
		var on_btn: bool = not _card.is_empty() and (_go_r.has_point(e.position) or _close_r.has_point(e.position))
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if h >= 0 or on_btn else CURSOR_ARROW
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not _card.is_empty():
			if _go_r.has_area() and _go_r.has_point(e.position):
				var link: Dictionary = _card["info"].get("link", {})
				_card = {}
				go.emit(link)
				return
			if _close_r.has_point(e.position) or not _card_r.has_point(e.position):
				_card = {}
				queue_redraw()
				if _card_r.has_point(e.position):
					return
			else:
				return
		for i in range(_hits.size() - 1, -1, -1):
			if (_hits[i]["r"] as Rect2).has_point(e.position):
				_open_card(_hits[i]["info"], _hits[i]["r"])
				return


func _open_card(info: Dictionary, at: Rect2) -> void:
	var title := str(info.get("title", ""))
	var text := str(info.get("text", ""))
	if info.has("stmt") and card_text.is_valid():
		var got: Array = card_text.call(info)
		title = str(got[0])
		text = str(got[1])
	_card = {"info": info, "title": title, "text": text, "at": at}
	queue_redraw()


func _draw_card() -> void:
	_go_r = Rect2()
	_close_r = Rect2()
	if _card.is_empty():
		return
	var w := minf(size.x - 24, 460.0)
	var tw := w - 28
	var text := str(_card["text"])
	var th := _font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, tw, FS_SMALL).y if text != "" else 0.0
	var has_go := not (_card["info"].get("link", {}) as Dictionary).is_empty()
	var h := 16 + 22 + 6 + minf(th, size.y * 0.55) + (40 if has_go else 12)
	var at: Rect2 = _card["at"]
	var x := clampf(at.get_center().x - w / 2.0, 12, size.x - w - 12)
	var y := at.end.y + 8 if at.end.y + 8 + h < size.y - 6 else maxf(at.position.y - h - 8, 6)
	_card_r = Rect2(x, y, w, h)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.1, 0.98)
	sb.border_color = Color(accent, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(9)
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 10
	draw_style_box(sb, _card_r)
	draw_string(_font, Vector2(x + 14, y + 28), _fit(str(_card["title"]), tw - 30, FS), HORIZONTAL_ALIGNMENT_LEFT, -1, FS, WHITE)
	_close_r = Rect2(x + w - 30, y + 8, 22, 22)
	draw_string(_font, Vector2(_close_r.position.x + 5, _close_r.position.y + 17), "×", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, DIM)
	if text != "":
		var max_lines := int(minf(th, size.y * 0.55) / _font.get_height(FS_SMALL))
		draw_multiline_string(_font, Vector2(x + 14, y + 52), text, HORIZONTAL_ALIGNMENT_LEFT, tw, FS_SMALL, max_lines, Color(0.85, 0.88, 0.94))
	if has_go:
		var label := str(_card["info"].get("go", "Go there ›"))
		var bw := _tw(label, FS_SMALL) + 26
		_go_r = Rect2(x + w - bw - 12, y + h - 34, bw, 26)
		_box(_go_r, accent, 1.0, Color(accent.darkened(0.6), 0.95), 13)
		_text(_go_r.get_center(), label, FS_SMALL, accent.lightened(0.6), 1.0)


# --- Drawing helpers --------------------------------------------------------------------------------------

## A cubic link from p0 to p1 (bent along x): its points.
func _curve(p0: Vector2, p1: Vector2, n := 24) -> PackedVector2Array:
	var dx := (p1.x - p0.x) * 0.5
	if absf(dx) < 20:
		dx = 40.0 * signf(p1.x - p0.x + 0.001)
	var c0 := p0 + Vector2(dx, 0)
	var c1 := p1 - Vector2(dx, 0)
	var pts := PackedVector2Array()
	for i in n + 1:
		var u := float(i) / n
		var v := 1.0 - u
		pts.append(p0 * v * v * v + c0 * 3 * v * v * u + c1 * 3 * v * u * u + p1 * u * u * u)
	return pts


## A link drawn and a pulse running along it (phase 0..1 offsets it).
func _link(pts: PackedVector2Array, col: Color, a: float, phase := 0.0, speed := 0.45, w := 2.0) -> void:
	if a <= 0.0 or pts.size() < 2:
		return
	draw_polyline(pts, Color(col, 0.45 * a), w, true)
	var u := fposmod(t * speed + phase, 1.0)
	var p := pts[int(u * (pts.size() - 1))]
	draw_circle(p, 7.0, Color(col, 0.18 * a))
	draw_circle(p, 3.5, Color(col.lightened(0.4), a))
	var tip := pts[-1]
	var dir := (tip - pts[-2]).normalized()
	draw_colored_polygon(PackedVector2Array([tip, tip - dir * 9 + dir.orthogonal() * 5, tip - dir * 9 - dir.orthogonal() * 5]), Color(col, 0.8 * a))


## A node box: its label (and a caption), a glow when `glow` > 0; registered for clicks.
func _node(r: Rect2, label: String, sub: String, col: Color, a: float, info: Dictionary, glow := 0.0, code := true) -> void:
	if a <= 0.0:
		return
	if glow > 0.0:
		var g := 0.5 + 0.5 * sin(t * 2.6 + r.position.y * 0.05)
		_box(r.grow(4 + 3 * g), Color(col, 0.35 * glow * a), a, Color(col, 0.08 * glow * a), 11, 2)
	_box(r, col, a, Color(col.darkened(0.78), 0.95), 8, 2)
	if sub == "" or r.size.y < 36:
		_text(r.get_center(), label, FS_SMALL if r.size.y < 30 else FS, WHITE, a, r.size.x - 12, code)
	else:
		_text(r.get_center() - Vector2(0, 8), label, FS, WHITE, a, r.size.x - 12, code)
		_text(r.get_center() + Vector2(0, 10), sub, FS_SMALL, DIM, a, r.size.x - 10)
	_hit(r, info)


## A column's nodes laid out in `area`: at most `room` boxes, the rest in a "+N more" box. Returns their rects.
func _column(area: Rect2, items: Array, room: int, box_h: float) -> Array:
	var n := mini(items.size(), room)
	var out: Array = []
	if n == 0:
		return out
	var gap := minf(12.0, maxf(4.0, (area.size.y - n * box_h) / maxf(n, 1)))
	var total := n * box_h + (n - 1) * gap
	var y := area.position.y + (area.size.y - total) / 2.0
	for i in n:
		out.append(Rect2(area.position.x, y + i * (box_h + gap), area.size.x, box_h))
	return out


# --- arch ---------------------------------------------------------------------------------------------------

func _arch(r: Rect2) -> void:
	var layers: Array = spec.get("layers", [])
	var nl := maxi(layers.size(), 1)
	var rules := str(spec.get("focus", "")) == "rules"
	var pr_h := 92.0 if rules else 62.0
	var band := Rect2(r.position, Vector2(r.size.x, r.size.y - pr_h - 10))
	var cw := band.size.x / nl
	var col_of := {}
	for i in nl:
		var l: Array = layers[i]
		var c: Color = LAYER_COL.get(l[0], LINE)
		var cr := Rect2(band.position.x + i * cw + 3, band.position.y, cw - 6, band.size.y)
		var mine := str(l[0]) == str(spec.get("layer", ""))
		var a := _a()
		draw_rect(cr, Color(c, (0.1 if mine else 0.045) * a))
		var hr := Rect2(cr.position, Vector2(cr.size.x, 26))
		_box(hr, Color(c, a), a, Color(c.darkened(0.7), 0.9), 6, 1)
		_text(hr.get_center(), str(l[1]), FS_SMALL, c.lightened(0.4), a, hr.size.x - 8, false)
		_hit(hr, {"title": str(l[1]), "text": str(l[2])})
		col_of[str(l[0])] = cr
	# This file, its links.
	var me_layer := str(spec.get("layer", ""))
	var me_col: Rect2 = col_of.get(me_layer, Rect2(band.get_center() - Vector2(cw / 2, 0), Vector2(cw, band.size.y)))
	var me_r := Rect2(Vector2(me_col.position.x + 6, band.get_center().y - 26), Vector2(me_col.size.x - 12, 52))
	var uses: Array = spec.get("uses", [])
	var used_by: Array = spec.get("used_by", [])
	var placed := {}   # layer -> count placed
	var slots := func(layer: String) -> int:
		var k := int(placed.get(layer, 0))
		placed[layer] = k + 1
		return k
	var node_h := 28.0
	var top_y := band.position.y + 36
	var room := int((band.size.y - 44) / (node_h + 6))
	var draw_group := func(items: Array, incoming: bool) -> void:
		var shown := 0
		for it in items:
			var lay := str(it["layer"])
			var cr: Rect2 = col_of.get(lay, Rect2())
			if not cr.has_area():
				continue
			var k: int = slots.call(lay)
			if k >= room - 1:
				continue
			var y := top_y + k * (node_h + 6)
			if lay == me_layer and y + node_h > me_r.position.y - 6 and y < me_r.end.y + 6:
				y = me_r.end.y + 8 + (k * 0)
				placed[lay] = int(placed[lay]) + 2
			var nr := Rect2(cr.position.x + 8, y, cr.size.x - 16, node_h)
			var c: Color = K_COL["caller"] if incoming else K_COL["game"]
			var a := _a()
			var p0 := Vector2(nr.end.x if nr.get_center().x < me_r.get_center().x else nr.position.x, nr.get_center().y)
			var p1 := Vector2(me_r.position.x if nr.get_center().x < me_r.get_center().x else me_r.end.x, me_r.get_center().y)
			if absf(nr.get_center().x - me_r.get_center().x) < 4:
				p0 = Vector2(nr.get_center().x, nr.position.y if nr.position.y > me_r.position.y else nr.end.y)
				p1 = Vector2(me_r.get_center().x, me_r.end.y if nr.position.y > me_r.position.y else me_r.position.y)
			var pts := _curve(p0, p1) if incoming else _curve(p1, p0)
			_link(pts, c, a, float(shown) * 0.17, 0.4, 1.6)
			_node(nr, str(it["label"]), "", c, a, {"title": str(it["label"]) + ("  - uses this file" if incoming else "  - used by this file"),
				"text": "%s\n%s - %d lines." % [str(it["doc"]) if str(it["doc"]) != "" else "(no comment at its top)", str(it["path"]).trim_prefix("res://"), int(it["lines"])],
				"link": {"path": str(it["path"]), "line": 1}, "go": "Open it in Cyclops ›"})
			shown += 1
	draw_group.call(uses, false)
	draw_group.call(used_by, true)
	var a_me := _a()
	_node(me_r, str(spec.get("label", "")), "this file", accent, a_me, {"title": str(spec.get("label", "")), "text": str(spec.get("doc", "")) + "\n\n" + str(spec.get("principle", ""))}, 1.0)
	# Legend and the principles.
	var lg := Vector2(r.position.x + 4, band.end.y + 2)
	draw_circle(lg + Vector2(6, -2), 4, K_COL["game"])
	draw_string(_font, lg + Vector2(14, 3), "it uses (%d)" % uses.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, FS_SMALL, DIM)
	draw_circle(lg + Vector2(126, -2), 4, K_COL["caller"])
	draw_string(_font, lg + Vector2(134, 3), "uses it (%d)" % used_by.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, FS_SMALL, DIM)
	var pr := Rect2(r.position.x, r.end.y - pr_h + 4, r.size.x, pr_h - 4)
	var a := _a()
	_box(pr, Color(accent, (1.0 if rules else 0.5)), a, Color(accent.darkened(0.8), 0.9), 8, 2 if rules else 1)
	var head := str(spec.get("sub", spec.get("layer", "")))
	draw_string(_font, pr.position + Vector2(12, 22), _fit("Principles of %s" % head, pr.size.x - 24, FS), HORIZONTAL_ALIGNMENT_LEFT, -1, FS, Color(accent.lightened(0.5), a))
	draw_multiline_string(_font, pr.position + Vector2(12, 44), str(spec.get("principle", "")), HORIZONTAL_ALIGNMENT_LEFT, pr.size.x - 24, FS_SMALL, int((pr_h - 40) / _font.get_height(FS_SMALL)), Color(0.85, 0.88, 0.94, a))
	_hit(pr, {"title": "Principles of %s" % head, "text": str(spec.get("principle", ""))})


# --- inside -------------------------------------------------------------------------------------------------

func _inside(r: Rect2) -> void:
	var nodes: Array = spec.get("nodes", [])
	if nodes.is_empty():
		_text(r.get_center(), "No blocks - only the file's header.", FS, DIM, _a(), r.size.x)
		return
	var n := nodes.size()
	var cols := clampi(int(ceil(sqrt(n * r.size.x / maxf(r.size.y, 1.0) / 3.2))), 1, 6)
	var rows := int(ceil(float(n) / cols))
	var area := Rect2(r.position + Vector2(30, 0), r.size - Vector2(30, 22))
	var cw := area.size.x / cols
	var rh := minf(area.size.y / rows, 46.0)
	var rects: Array = []
	for i in n:
		var cx := i / rows
		var cy := i % rows
		rects.append(Rect2(area.position.x + cx * cw + 6, area.position.y + cy * rh + 3, cw - 18, rh - 7))
	# Calls between them (under the boxes), pulses along.
	var a_links := _a()
	var k := 0
	for i in n:
		for j in nodes[i]["to"]:
			if int(j) == i or int(j) >= n:
				continue
			var ri: Rect2 = rects[i]
			var rj: Rect2 = rects[int(j)]
			var p0 := Vector2(ri.end.x, ri.get_center().y)
			var p1 := Vector2(rj.position.x, rj.get_center().y)
			if rj.position.x <= ri.position.x + 2:
				p0 = Vector2(ri.position.x, ri.get_center().y)
				p1 = Vector2(rj.end.x, rj.get_center().y) if rj.end.x < ri.position.x else Vector2(rj.position.x, rj.get_center().y)
			_link(_curve(p0, p1, 18), Color(K_COL["file"], 0.8), a_links, float(k % 7) * 0.13, 0.35, 1.3)
			k += 1
	for i in n:
		var nd: Dictionary = nodes[i]
		var c: Color = K_COL.get(str(nd["kind"]), LINE)
		var rr: Rect2 = rects[i]
		var a := _a()
		if bool(nd["entry"]) and a > 0.0:
			var p := Vector2(r.position.x + 4, rr.get_center().y)
			_link(_curve(p, Vector2(rr.position.x - 2, rr.get_center().y), 10), K_COL["caller"], a, float(i % 5) * 0.2, 0.5, 1.5)
		var about := str(nd["about"])
		_node(rr, str(nd["label"]), "", c, a, {"title": str(nd["label"]),
			"text": (about if about != "" else "(no comment says what it's for)") + ("\n\nCalled from %d place%s in other files." % [int(nd["outside"]), "" if int(nd["outside"]) == 1 else "s"] if int(nd["outside"]) > 0 else ""),
			"link": {"line": int(nd["line"])}, "go": "Its pages ›"}, 1.0 if bool(nd["entry"]) else 0.0)
	var lg := Vector2(r.position.x + 4, r.end.y - 4)
	draw_string(_font, lg, "glowing: its ways in    lines: calls inside", HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 8, FS_SMALL, DIM)


# --- links --------------------------------------------------------------------------------------------------

func _links(r: Rect2) -> void:
	var callers: Array = spec.get("callers", [])
	var calls: Array = spec.get("calls", [])
	var focus := str(spec.get("focus", ""))
	var cw := r.size.x * 0.28
	var mid := Rect2(Vector2(r.get_center().x - r.size.x * 0.17, r.get_center().y - 34), Vector2(r.size.x * 0.34, 68))
	var left := Rect2(r.position + Vector2(0, 22), Vector2(cw, r.size.y - 22))
	var right := Rect2(Vector2(r.end.x - cw, r.position.y + 22), Vector2(cw, r.size.y - 22))
	draw_string(_font, r.position + Vector2(2, 14), "called by (%d)" % callers.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, FS_SMALL, Color(K_COL["caller"], 0.9))
	var rt := "it calls (%d)" % calls.size()
	draw_string(_font, Vector2(r.end.x - _tw(rt, FS_SMALL) - 2, r.position.y + 14), rt, HORIZONTAL_ALIGNMENT_LEFT, -1, FS_SMALL, Color(K_COL["engine"], 0.9))
	var room := clampi(int(left.size.y / 34.0), 1, 9)
	var cb := str(spec.get("callback", ""))
	var lefts: Array = []
	if cb != "":
		lefts.append({"label": "the engine", "about": "It " + cb + ".", "k": "engine"})
	for c in callers:
		lefts.append({"label": str(c["label"]), "about": "%s, line %d" % [str(c["path"]).trim_prefix("res://"), int(c["line"])], "link": {"path": str(c["path"]), "line": int(c["line"])}})
	var more_l := 0
	if lefts.size() > room:
		more_l = lefts.size() - (room - 1)
		lefts = lefts.slice(0, room - 1)
		lefts.append({"label": "+%d more" % more_l, "about": "\n".join(callers.slice(room - 1).map(func(c): return "%s - line %d" % [str(c["label"]), int(c["line"])])), "k": "more"})
	var rights: Array = calls.duplicate()
	var room_r := clampi(int(right.size.y / 34.0), 1, 9)
	if rights.size() > room_r:
		var rest := rights.slice(room_r - 1)
		rights = rights.slice(0, room_r - 1)
		rights.append({"name": "+%d more" % rest.size(), "k": "more", "about": "\n".join(rest.map(func(c): return "%s - %s" % [str(c["name"]), str(c.get("about", ""))]))})
	var lr := _column(left, lefts, room, 28.0)
	var rr := _column(right, rights, room_r, 28.0)
	var dim_l := 1.0 if focus != "change" else 0.6
	var dim_r := 0.55 if focus == "callers" else 1.0
	for i in lr.size():
		var it: Dictionary = lefts[i]
		var c: Color = K_COL["engine"] if str(it.get("k", "")) == "engine" else (DIM if str(it.get("k", "")) == "more" else K_COL["caller"])
		var a := _a() * dim_l
		var box: Rect2 = lr[i]
		_link(_curve(Vector2(box.end.x, box.get_center().y), Vector2(mid.position.x, mid.get_center().y)), c, a, float(i) * 0.15)
		_node(box, str(it["label"]), "", c, a, {"title": str(it["label"]), "text": str(it.get("about", "")), "link": it.get("link", {}), "go": "Go to the call ›"}, 0.6 if focus == "callers" else 0.0)
	if lefts.is_empty():
		_text(Vector2(left.get_center().x, left.get_center().y), "nothing calls it by name", FS_SMALL, DIM, _a(), cw)
	for i in rr.size():
		var it: Dictionary = rights[i]
		var k := str(it.get("k", ""))
		var c: Color = K_COL.get(k, DIM)
		var a := _a() * dim_r
		var box: Rect2 = rr[i]
		_link(_curve(Vector2(mid.end.x, mid.get_center().y), Vector2(box.position.x, box.get_center().y)), c, a, 0.5 + float(i) * 0.15)
		var link := {}
		if k == "file":
			link = {"line": int(it.get("to", 0))}
		elif k == "game":
			link = {"cls": str(it.get("cls", "")), "fn": str(it.get("fn", ""))}
		var what: String = {"file": "a function of this file", "game": "another part of the game", "engine": "the engine", "make": "makes a new one", "more": ""}.get(k, "")
		_node(box, str(it["name"]), "", c, a, {"title": str(it["name"]) + ("  - " + what if what != "" else ""), "text": str(it.get("about", "")) + ("\n\nFirst used on line %d." % int(it["line"]) if it.has("line") else ""),
			"link": link, "go": "Go there ›"})
	if rights.is_empty():
		_text(Vector2(right.get_center().x, right.get_center().y), "calls nothing", FS_SMALL, DIM, _a(), cw)
	var a_m := _a()
	var params: Array = spec.get("params", [])
	var ret := str(spec.get("ret", ""))
	var sub := "in: %s" % (", ".join(params.map(func(p): return str(p["name"]))) if not params.is_empty() else "nothing")
	sub += "   out: %s" % (ret if ret != "" and ret != "void" else "nothing")
	_node(mid, str(spec.get("name", "")), sub, accent, a_m, {"title": str(spec.get("name", "")), "text": "Its inputs: %s\nIt gives back: %s" % [
		", ".join(params.map(func(p): return "%s (%s)" % [str(p["name"]), str(p.get("type", "")) if str(p.get("type", "")) != "" else "any"])) if not params.is_empty() else "none",
		ret if ret != "" else "nothing said"], "link": {"line": int(spec.get("line", 0))}, "go": "Show it in the code ›"}, 1.0)
	var lg_y := r.end.y - 2
	var x := r.position.x + cw + 10
	for kk in ["file", "game", "engine", "make"]:
		var lab: String = {"file": "this file", "game": "the game", "engine": "engine", "make": "makes"}[kk]
		draw_circle(Vector2(x + 4, lg_y - 5), 4, K_COL[kk])
		draw_string(_font, Vector2(x + 12, lg_y), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, FS_SMALL, DIM)
		x += _tw(lab, FS_SMALL) + 26


# --- flow ---------------------------------------------------------------------------------------------------

func _flow(r: Rect2) -> void:
	var fl: Array = spec.get("flow", [])
	var params: Array = spec.get("params", [])
	var ret := str(spec.get("ret", ""))
	var n := fl.size()
	var x0 := r.position.x + 30
	var w := minf(r.size.x - 120, 520.0)
	var pill_h := 26.0
	var avail := r.size.y - 2 * pill_h - 24
	var h := clampf(avail / maxf(n, 1) - 8, 22.0, 40.0)
	var gap := clampf((avail - n * h) / maxf(n + 1, 1), 4.0, 16.0)
	var y := r.position.y
	var start := Rect2(x0, y, w, pill_h)
	var rects: Array = []
	y += pill_h + gap
	for i in n:
		rects.append(Rect2(x0, y, w, h))
		y += h + gap
	var end_r := Rect2(x0, minf(y, r.end.y - pill_h), w, pill_h)
	# The spine.
	var a0 := _a()
	draw_line(Vector2(x0 + 24, start.end.y), Vector2(x0 + 24, end_r.position.y), Color(LINE, 0.35 * a0), 2.0)
	_box(start, accent, a0, Color(accent.darkened(0.7), 0.95), 13)
	_text(start.get_center(), "%s  starts%s" % [str(spec.get("name", "")), (" with " + ", ".join(params.map(func(p): return str(p["name"])))) if not params.is_empty() else ""], FS_SMALL, accent.lightened(0.5), a0, w - 16)
	_hit(start, {"title": "Where it starts", "text": "Its inputs: %s" % (", ".join(params.map(func(p): return str(p["name"]))) if not params.is_empty() else "none"), "link": {"line": int(spec.get("line", 0))}, "go": "Show it in the code ›"})
	for i in n:
		var nd: Dictionary = fl[i]
		var k := str(nd["kind"])
		var c: Color = FLOW_COL.get(k, LINE)
		var rr: Rect2 = rects[i]
		var a := _a()
		var tag: String = {"do": "", "var": "keeps", "loop": "repeats", "branch": "chooses", "give": "gives back", "wait": "waits", "stop": "stops"}.get(k, "")
		_box(rr, c, a, Color(c.darkened(0.78), 0.95), 6 if k != "branch" else 14, 2)
		if k == "loop":   # (its way back round)
			var ax := rr.end.x + 14
			draw_arc(Vector2(ax, rr.get_center().y), rr.size.y * 0.42, -PI / 2, PI / 2, 16, Color(c, 0.8 * a), 2.0, true)
		if tag != "":
			var tw := _tw(tag, FS_SMALL) + 14
			var tr := Rect2(rr.end.x - tw - 6, rr.get_center().y - 10, tw, 20)
			_box(tr, c, a, Color(c.darkened(0.6), 0.9), 10, 1)
			_text(tr.get_center(), tag, FS_SMALL, c.lightened(0.5), a)
		var inner := int(nd["inner"])
		var label := str(nd["label"])
		_text(Vector2(rr.position.x + 12, rr.get_center().y), label, FS_SMALL, WHITE, a, rr.size.x - (_tw(tag, FS_SMALL) + 40 if tag != "" else 24), true, false)
		_hit(rr, {"title": label, "stmt": nd["sts"], "line": int(nd["line"]), "inner": inner, "kind": k, "link": {"line": int(nd["line"])}, "go": "Show it in the code ›"})
	var a_e := _a()
	_box(end_r, K_COL["caller"], a_e, Color(K_COL["caller"].darkened(0.7), 0.95), 13)
	_text(end_r.get_center(), "done%s" % (" - gives back " + ret if ret != "" and ret != "void" else ""), FS_SMALL, K_COL["caller"].lightened(0.5), a_e, w - 16)
	# The marker: down the steps - round a loop twice, a flash at a choice, out at a return.
	if t > 0.8 and n > 0:
		var seq: Array = [[start.get_center(), 0.6, ""]]
		for i in n:
			var rr: Rect2 = rects[i]
			var k := str(fl[i]["kind"])
			seq.append([Vector2(rr.position.x + 24, rr.get_center().y), 1.6 if k == "loop" else 0.7, k])
			if k == "give" and i < n - 1:
				break
		seq.append([end_r.get_center(), 0.8, "end"])
		var total := 0.0
		for s in seq:
			total += float(s[1])
		var tt := fposmod(t - 0.8, total)
		var p := Vector2.ZERO
		var acc := 0.0
		for si in seq.size():
			var d := float(seq[si][1])
			if tt <= acc + d or si == seq.size() - 1:
				var u := clampf((tt - acc) / d, 0.0, 1.0)
				var here: Vector2 = seq[si][0]
				var nxt: Vector2 = seq[mini(si + 1, seq.size() - 1)][0]
				var k := str(seq[si][2])
				if k == "loop" and u < 0.75:   # (twice round its way back)
					var rr: Rect2 = rects[si - 1]
					var ang := -PI / 2 + fposmod(u / 0.375, 1.0) * TAU
					p = Vector2(rr.end.x + 14, rr.get_center().y) + Vector2(cos(ang), sin(ang)) * rr.size.y * 0.42
				else:
					var uu := 0.0 if u < 0.5 else (u - 0.5) * 2.0
					if k == "loop":
						uu = (u - 0.75) * 4.0
					p = here.lerp(nxt, smoothstep(0.0, 1.0, uu))
				if k == "branch" and u < 0.5:
					var rr2: Rect2 = rects[si - 1]
					_box(rr2.grow(3), Color(FLOW_COL["branch"], 0.9 * (1.0 - u * 2.0)), 1.0, Color(0, 0, 0, 0), 14, 2)
				break
			acc += d
		draw_circle(p, 10.0, Color(accent, 0.22))
		draw_circle(p, 5.5, accent.lightened(0.5))
	var lx := r.position.x + 30 + w + 50
	if lx < r.end.x - 140:
		var ly := r.position.y + 10
		draw_string(_font, Vector2(lx, ly + 4), "the marker runs it:", HORIZONTAL_ALIGNMENT_LEFT, -1, FS_SMALL, DIM)
		for kk in ["loop", "branch", "give", "var"]:
			ly += 22
			draw_circle(Vector2(lx + 5, ly), 4, FLOW_COL[kk])
			draw_string(_font, Vector2(lx + 14, ly + 5), {"loop": "repeats", "branch": "chooses a way", "give": "gives back, ends", "var": "keeps a value"}[kk], HORIZONTAL_ALIGNMENT_LEFT, -1, FS_SMALL, DIM)


# --- tune ---------------------------------------------------------------------------------------------------

func _tune(r: Rect2) -> void:
	var params: Array = spec.get("params", [])
	var tun: Array = spec.get("tunables", [])
	var callers: Array = spec.get("callers", [])
	var cw := r.size.x / 3.0
	var heads := ["what comes in", "dials to turn", "who depends on it"]
	var cols := [K_COL["make"], K_COL["game"], K_COL["caller"]]
	for i in 3:
		draw_string(_font, Vector2(r.position.x + i * cw + 6, r.position.y + 14), heads[i], HORIZONTAL_ALIGNMENT_LEFT, -1, FS_SMALL, Color(cols[i], 0.95))
	var area_y := r.position.y + 26
	var area_h := r.size.y - 60
	var room := clampi(int(area_h / 34.0), 1, 9)
	var mid := Rect2(Vector2(r.get_center().x - 90, r.end.y - 30), Vector2(180, 28))
	var a_m := _a()
	_node(mid, str(spec.get("name", "")), "", accent, a_m, {"title": str(spec.get("name", "")), "link": {"line": int(spec.get("line", 0))}, "go": "Show it in the code ›", "text": "Change it in Your code first - it runs on a copy."}, 1.0)
	var groups := [params.map(func(p): return {"label": str(p["name"]) + (": " + str(p["type"]) if str(p.get("type", "")) != "" else ""), "text": "An input: whoever calls it chooses it." + ((" Default: " + str(p["default"])) if str(p.get("default", "")) != "" else ""), "link": {}}),
		tun.map(func(c): return {"label": "%s = %s" % [str(c["name"]), CyExplain._short(str(c["value"]), 18)], "text": "A constant it reads (line %d): %s.\nChange it there - everything reading it follows." % [int(c["line"]), str(c["value"])], "link": {"line": int(c["line"])}, "go": "Go to it ›"}),
		callers.map(func(c): return {"label": str(c["label"]), "text": "%s, line %d - relies on what it gives back." % [str(c["path"]).trim_prefix("res://"), int(c["line"])], "link": {"path": str(c["path"]), "line": int(c["line"])}, "go": "Go to the call ›"})]
	for gi in 3:
		var items: Array = groups[gi]
		if items.size() > room:
			var rest := items.size() - (room - 1)
			items = items.slice(0, room - 1)
			items.append({"label": "+%d more" % rest, "text": "", "link": {}})
		var rects := _column(Rect2(r.position.x + gi * cw + 6, area_y, cw - 12, area_h - 10), items, room, 28.0)
		for i in rects.size():
			var a := _a()
			var box: Rect2 = rects[i]
			var c: Color = cols[gi]
			if gi == 1:   # (a dial: its knob turning)
				var kc := Vector2(box.position.x + 14, box.get_center().y)
				draw_circle(kc, 9, Color(c, 0.25 * a))
				var ang := t * 1.3 + i
				draw_line(kc, kc + Vector2(cos(ang), sin(ang)) * 8, Color(c, a), 2.0)
			var inner := box if gi != 1 else Rect2(box.position + Vector2(28, 0), box.size - Vector2(28, 0))
			_link(_curve(Vector2(inner.get_center().x, inner.end.y), Vector2(mid.get_center().x, mid.position.y), 14) if gi != 2 else _curve(Vector2(mid.get_center().x, mid.position.y), Vector2(inner.get_center().x, inner.end.y), 14), c, a * 0.8, float(i) * 0.2, 0.35, 1.4)
			_node(inner, str(items[i]["label"]), "", c, a, items[i])
		if items.is_empty():
			_text(Vector2(r.position.x + gi * cw + cw / 2.0, area_y + 30), ["none", "none (no constants)", "nothing by name"][gi], FS_SMALL, DIM, _a(), cw - 12)


# --- table --------------------------------------------------------------------------------------------------

func _table(r: Rect2) -> void:
	var rows: Array = spec.get("rows", [])
	var word := str(spec.get("word", "const"))
	var rh := 30.0
	var room := maxi(int((r.size.y - 30) / rh), 1)
	var shown := rows.slice(0, room if rows.size() <= room else room - 1)
	var max_uses := 1
	for row in rows:
		max_uses = maxi(max_uses, (row["uses"] as Array).size())
	var name_w := r.size.x * 0.3
	var val_w := r.size.x * 0.42
	draw_string(_font, r.position + Vector2(6, 14), "name", HORIZONTAL_ALIGNMENT_LEFT, -1, FS_SMALL, DIM)
	draw_string(_font, r.position + Vector2(name_w + 10, 14), "value" if word != "signal" else "carries", HORIZONTAL_ALIGNMENT_LEFT, -1, FS_SMALL, DIM)
	draw_string(_font, r.position + Vector2(name_w + val_w + 16, 14), "used (lines)", HORIZONTAL_ALIGNMENT_LEFT, -1, FS_SMALL, DIM)
	var c: Color = K_COL["data"] if word != "signal" else K_COL["event"]
	for i in shown.size():
		var row: Dictionary = shown[i]
		var y := r.position.y + 24 + i * rh
		var a := _a()
		var rr := Rect2(r.position.x, y, r.size.x, rh - 4)
		draw_rect(rr, Color(c, (0.07 if i % 2 == 0 else 0.03) * a))
		_text(Vector2(rr.position.x + 8, rr.get_center().y), str(row["name"]), FS_SMALL, WHITE, a, name_w - 10, true, false)
		_text(Vector2(rr.position.x + name_w + 10, rr.get_center().y), str(row["value"]), FS_SMALL, c.lightened(0.4), a, val_w - 10, true, false)
		var n := (row["uses"] as Array).size()
		var bw := (r.size.x - name_w - val_w - 60) * clampf(t * 1.2 - i * 0.05, 0.0, 1.0) * float(n) / max_uses
		draw_rect(Rect2(rr.position.x + name_w + val_w + 16, rr.get_center().y - 5, bw, 10), Color(c, 0.7 * a))
		draw_string(_font, Vector2(rr.position.x + name_w + val_w + 22 + bw, rr.get_center().y + 5), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, FS_SMALL, Color(DIM, a))
		var uses: Array = row["uses"]
		_hit(rr, {"title": str(row["name"]), "text": "%s = %s\n%s\n%s" % [str(row["name"]), str(row["value"]), str(row["doc"]) if str(row["doc"]) != "" else "(no note)",
			("Used on lines " + ", ".join(uses.slice(0, 14).map(func(l): return str(l))) + (" ..." if uses.size() > 14 else "")) if not uses.is_empty() else "Not used elsewhere in this file."],
			"link": {"line": int(row["line"])}, "go": "Go to it ›"})
	if rows.size() > shown.size():
		_text(Vector2(r.get_center().x, r.end.y - 8), "+%d more - scroll the code" % (rows.size() - shown.size()), FS_SMALL, DIM, _a(), r.size.x)
