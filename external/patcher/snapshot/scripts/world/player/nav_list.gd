extends Control
## The HUD's navigation list (a child of CosmosHud, "NavList" - made by it if missing;
## no class name: loaded by path, so it hot-reloads): on the left while you fly -
## the system round you (its star, worlds, stations: their distances) and the stars
## nearest it (their distances in light-years, each in or out of your hyperdrive's
## range). Click a line (the mouse freed) or step through them with the nav keys
## (Keybinds nav_prev / nav_next, [ and ]): a body becomes your target (the
## Hyperion drive's, J); a star your hyperdrive's (Galaxy.jump_target) - the jump
## key (Shift + J) jumps to it, no galaxy map needed. The drive's target star is also
## marked on the screen where it lies across the galaxy (a diamond, its name, ly).
## Its look: NeonTheme, text never under Settings.MIN_FONT.

const W := 360.0
const ROW := 23.0
const STARS := 6                 # nearby stars listed
const BODIES := 7                # the system's bodies listed (nearest first)
const HZ := 6.0                  # the list made again this often (distances)
const TOP := 0.28                # its top: this far down the screen (under the gauge)...
const BOTTOM := 0.77             # ... its foot no lower (the event log's under it)

var cosmos: Node
var rows: Array = []             # [{kind "head"/"body"/"star", text, right, node/id, col}]
var _t := 0.0
var _hover := -1
var _cursor := -1                # (the nav keys' place in the list)
var _panel: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = Control.new()
	_panel.name = "Panel"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)
	_panel.draw.connect(_draw_panel)
	_panel.gui_input.connect(_panel_input)
	_panel.mouse_exited.connect(func(): _hover = -1; _panel.queue_redraw())
	if not InputMap.has_action("nav_next"):
		Keybinds.load_binds()   # (a live reload: the new actions into the InputMap)


## Shown: flying your ship (not on foot, docked, riding, in a dungeon).
func wanted() -> bool:
	if cosmos == null or not cosmos.built or cosmos.ship == null:
		return false
	return cosmos.walker == null and not cosmos.docked and cosmos.dungeon == null and cosmos.riding() == null \
		and str(cosmos.ship.get("state")) in ["fly", "landing", "landed"]


func _process(delta: float) -> void:
	var on := wanted()
	if _panel.visible != on:
		_panel.visible = on
		queue_redraw()
	if not on:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 1.0 / HZ
		_make_rows()
		_panel.queue_redraw()
	if Galaxy.jump_target() != "":
		queue_redraw()   # (the marker follows the view)


func _unhandled_input(ev: InputEvent) -> void:
	if not wanted() or not ev.is_pressed() or ev.is_echo() or not (ev is InputEventKey or ev is InputEventJoypadButton):
		return
	var step := 0
	if Keybinds.pressed(ev, "nav_next"):
		step = 1
	elif Keybinds.pressed(ev, "nav_prev"):
		step = -1
	if step == 0:
		return
	get_viewport().set_input_as_handled()
	_make_rows()
	var picks: Array = []
	for i in rows.size():
		if rows[i]["kind"] != "head":
			picks.append(i)
	if picks.is_empty():
		return
	var at := picks.find(_cursor)
	if at < 0:
		at = picks.find(_current_row())
	at = clampi(at + step, 0, picks.size() - 1) if at >= 0 else (0 if step > 0 else picks.size() - 1)
	_cursor = picks[at]
	pick(_cursor)


## The row of what's targeted now (the drive's star, else the target), or -1.
func _current_row() -> int:
	var jt := Galaxy.jump_target()
	for i in rows.size():
		var r: Dictionary = rows[i]
		if r["kind"] == "star" and r["id"] == jt:
			return i
		if r["kind"] == "body" and r["node"] == cosmos.target:
			return i
	return -1


## Row `i` picked: a body your target, a star your hyperdrive's.
func pick(i: int) -> void:
	if i < 0 or i >= rows.size():
		return
	var r: Dictionary = rows[i]
	match r["kind"]:
		"body":
			if is_instance_valid(r["node"]):
				cosmos.target = r["node"]
		"star":
			Galaxy.set_jump_target(str(r["id"]))
			var reach := Galaxy.player_reach()
			if float(r["ly"]) > reach:
				cosmos.hud.flash("%s targeted - %.1f ly, beyond your drive's %.1f ly: plot a route on the galaxy map" % [r["text"], float(r["ly"]), reach], 3.5)
			else:
				cosmos.hud.flash("Hyperdrive set on %s - %.1f ly, %.1f fuel" % [r["text"], float(r["ly"]), Galaxy.jump_fuel(float(r["ly"]))], 3.0)
	_panel.queue_redraw()


func _make_rows() -> void:
	rows = []
	if cosmos == null or cosmos.ship == null:
		return
	var p: Vector3 = cosmos.ship.global_position
	var here := str(cosmos.system_id)
	rows.append({"kind": "head", "text": str(Galaxy.system(here).get("name", here)).to_upper() + " SYSTEM"})
	var bodies: Array = []
	if cosmos.star:
		bodies.append(cosmos.star)
	for pl in cosmos.planets:
		if is_instance_valid(pl):
			bodies.append(pl)
	for st in cosmos.stations:
		if is_instance_valid(st):
			bodies.append(st)
	var near: Array = []
	for b in bodies:
		near.append([maxf(cosmos.surface_distance(b, p), 0.0), b])
	near.sort_custom(func(a, b): return a[0] < b[0])
	for e in near.slice(0, BODIES):
		var b: Node3D = e[1]
		rows.append({"kind": "body", "text": cosmos.label_of(b), "right": CosmosHud._dist(float(e[0])), "node": b,
			"glyph": _glyph(b)})
	var reach := Galaxy.player_reach()
	rows.append({"kind": "head", "text": "NEARBY STARS  ·  RANGE %.1f LY" % reach})
	var listed := {}
	var jt := Galaxy.jump_target()
	var stars: Array = Galaxy.nearest_stars(here, STARS)
	if jt != "" and not stars.any(func(s): return s[0] == jt):
		stars.append([jt, Galaxy.ly(here, jt)])   # (the drive's target, wherever it is)
	for s in stars:
		var id := str(s[0])
		if listed.has(id):
			continue
		listed[id] = true
		rows.append({"kind": "star", "id": id, "text": str(Galaxy.SYSTEMS[id]["name"]), "ly": float(s[1]),
			"right": "%.1f ly" % float(s[1]), "in": float(s[1]) <= reach, "route": Galaxy.route.size() >= 2 and Galaxy.route[1] == id,
			"col": Color(Galaxy.STARS.get(str(Galaxy.SYSTEMS[id]["star"]), {}).get("color", Color.WHITE))})


func _glyph(b: Node3D) -> String:
	if b is CosmosStar:
		return "star"
	if b is CosmosStation:
		return "station"
	if b is CosmosPlanet:
		if (b as CosmosPlanet).shape.kind == "gas":
			return "gas"
		return "moon" if str(b.rec.get("moon_of", "")) != "" else "planet"
	return "planet"


func _layout() -> void:
	var h := 0.0
	for r in rows:
		h += ROW + (6.0 if r["kind"] == "head" else 0.0)
	h += 12.0
	var x := 16.0   # (on the left - the target's window is on the right: CosmosTargetView._place)
	var hud = cosmos.get("hud") if cosmos else null
	var top := size.y * TOP
	if hud and is_instance_valid(hud) and hud.has_method("readout_at"):
		top = maxf(top, float((hud.readout_at() as Vector2).y) + 142.0)   # (under the ship's readout)
	_panel.position = Vector2(x, minf(top, size.y * BOTTOM - h))
	_panel.size = Vector2(W, h)


## `text` cut to `w` pixels (an ellipsis where it's cut).
static func fit(font: Font, text: String, w: float, fs: int) -> String:
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= w:
		return text
	var t := text
	while t.length() > 1 and font.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
		t = t.left(t.length() - 1)
	return t + "…"


func _draw_panel() -> void:
	_layout()
	var font := NeonTheme.heavy_font()
	var fs := maxi(Settings.MIN_FONT, 15)
	var small := maxi(Settings.MIN_FONT, 14)
	var acc := NeonTheme.CYAN
	var dim := Color(NeonTheme.TEXT_DIM, 0.95)
	var orange := Color(1.0, 0.68, 0.3)
	var frame := NeonTheme.box(Color(acc, 0.5), Color(NeonTheme.BG, 0.85), 1, 2, 10)   # (its glass: the markers under it kept out of its rows)
	frame.accent = Color(acc, 0.85)
	_panel.draw_style_box(frame, Rect2(Vector2.ZERO, _panel.size))
	var y := 6.0
	var cur := _current_row()
	var jt := Galaxy.jump_target()
	for i in rows.size():
		var r: Dictionary = rows[i]
		if r["kind"] == "head":
			y += 6.0
			_panel.draw_string(font, Vector2(12, y + ROW - 7), r["text"], HORIZONTAL_ALIGNMENT_LEFT, W - 20, small, Color(acc, 0.9))
			_panel.draw_line(Vector2(12, y + ROW - 1), Vector2(W - 10, y + ROW - 1), Color(acc, 0.25), 1.0)
			y += ROW
			continue
		var hi := i == cur
		if i == _hover or hi:
			_panel.draw_rect(Rect2(Vector2(6, y + 1), Vector2(W - 12, ROW - 2)), Color(orange if hi else acc, 0.16 if hi else 0.1))
		var col: Color = NeonTheme.TEXT
		var right_col := dim
		var mark := ""
		if r["kind"] == "body":
			MapIcons.glyph(_panel, Vector2(22, y + ROW * 0.5), 5.5, Color(acc, 0.85), r["glyph"])
		else:
			_panel.draw_circle(Vector2(22, y + ROW * 0.5), 4.5, r["col"])
			_panel.draw_circle(Vector2(22, y + ROW * 0.5), 7.5, Color(r["col"], 0.25))
			if not r["in"]:
				col = Color(NeonTheme.TEXT_DIM, 0.75)
				mark = "OUT"
				right_col = Color(1.0, 0.45, 0.35, 0.85)
			else:
				mark = "IN RANGE"
				right_col = acc
			if r["id"] == jt:
				col = orange
			elif r["route"]:
				col = col.lerp(orange, 0.5)
		if hi:
			col = orange
		var name_w := (W - 36 - 190) if r["kind"] == "star" else (W - 36 - 96)
		_panel.draw_string(font, Vector2(36, y + ROW - 7), fit(font, r["text"], name_w, fs), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		if r["kind"] == "star":
			_panel.draw_string(font, Vector2(W - 186, y + ROW - 7), r["right"], HORIZONTAL_ALIGNMENT_RIGHT, 76, small, right_col)
			_panel.draw_string(font, Vector2(W - 104, y + ROW - 7), mark, HORIZONTAL_ALIGNMENT_RIGHT, 94, small, right_col)
		else:
			_panel.draw_string(font, Vector2(W - 92, y + ROW - 7), r["right"], HORIZONTAL_ALIGNMENT_RIGHT, 82, small, dim)
		y += ROW


func _row_at(p: Vector2) -> int:
	var y := 6.0
	for i in rows.size():
		var h := ROW + (6.0 if rows[i]["kind"] == "head" else 0.0)
		if p.y >= y and p.y < y + h:
			return i if rows[i]["kind"] != "head" else -1
		y += h
	return -1


func _panel_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		var h := _row_at(ev.position)
		if h != _hover:
			_hover = h
			_panel.queue_redraw()
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var i := _row_at(ev.position)
		if i >= 0:
			_cursor = i
			pick(i)
			_panel.accept_event()


## The drive's target star on the screen, where it lies across the galaxy (a diamond,
## its name and distance) - an arrow at the edge when it's behind you.
func _draw() -> void:
	if not wanted():
		return
	var jt := Galaxy.jump_target()
	var cam: Camera3D = get_viewport().get_camera_3d()
	if jt == "" or cam == null or not Galaxy.SYSTEMS.has(cosmos.system_id):
		return
	var g: Vector3 = (Galaxy.SYSTEMS[jt]["pos3"] as Vector3) - (Galaxy.SYSTEMS[cosmos.system_id]["pos3"] as Vector3)
	if g.length() < 0.01:
		return
	var far := cam.global_position + g.normalized() * 1.0e6
	var c := size * 0.5
	var d := Galaxy.ly(cosmos.system_id, jt)
	var reach := Galaxy.player_reach()
	var col := Color(1.0, 0.68, 0.3) if d <= reach else Color(1.0, 0.45, 0.35)
	var font := NeonTheme.heavy_font()
	var fs := maxi(Settings.MIN_FONT, 15)
	if cam.is_position_behind(far) or not Rect2(Vector2.ZERO, size).grow(-30).has_point(cam.unproject_position(far)):
		var s := cam.unproject_position(far) - c if not cam.is_position_behind(far) else -(cam.unproject_position(far) - c)
		if s.length() < 1.0:
			return
		var e := c + s.normalized() * minf(c.x, c.y) * 0.86
		var dir := s.normalized()
		draw_colored_polygon(PackedVector2Array([e + dir * 12.0, e + dir.orthogonal() * 7.0, e - dir.orthogonal() * 7.0]), Color(col, 0.85))
		return
	var p := cam.unproject_position(far)
	var r := 9.0
	draw_polyline(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0), p + Vector2(0, -r)]), col, 2.0, true)
	draw_circle(p, 2.5, col)
	draw_string(font, p + Vector2(16, -4), str(Galaxy.SYSTEMS[jt]["name"]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	draw_string(font, p + Vector2(16, 14), "%.1f LY" % d, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(Settings.MIN_FONT, 14), Color(col, 0.8))
