extends Control
## The flight HUD's minimap (the toolbar's place at the bottom middle while you fly your ship; on foot
## the toolbar is back and this hides): a holographic disc of your ship's own plane (its wings') seen from above and
## behind, your ship at its middle, ahead up the disc - it turns, pitches and rolls with you. On it what
## you know or see - the star, worlds, moons, gas giants, stations, asteroid fields, signals (lairs),
## and the ships and monsters in sensor range, each its compass glyph (CompassIcons) on a stem from
## the disc to its height above or below you (solid up, dashed down; its foot ringed on the disc); hostile in red, friendly (patrols, hired) in blue,
## neutral dim. The target ringed; the star and the target, when out of range, at the rim's edge.
## The range eases by itself between near space and the whole system (the worlds' orbits then faint
## ellipses round the star) - or a click / the wheel over it picks one (Auto, 5 km, 20 km, 80 km,
## System). The fog's respected: worlds and stations known or seen (Galaxy.knows_planet /
## knows_station, the system charted or explored there), ships only in sensor range.
## No class_name (loaded by path - live reload): made under the 2D HUD by ensure(), found by NAME.
## Cheap: what's on it gathered four times a second, drawn at 30 Hz, the orbits worked out once.

const NAME := "FlightMinimap"
const W := 440.0
const H := 200.0
const RX := 190.0                # the disc's half width (px)
const TILT := 0.36               # its depth squashed: the plane seen from above and behind
const HK := 0.9                  # (unused since the stems' easing - HEIGHT_FULL)
const HMAX := 64.0               # (stems no longer than this: px)
const HEIGHT_FULL := 0.5         # (a height this share of the range: the longest stem; smaller ones eased up - sqrt - to read)
const LEVELS := [5000.0, 20000.0, 80000.0]   # m at the rim (then the system)
const LEVEL_NAMES := ["5 km", "20 km", "80 km", "System"]
const GATHER_MS := 250
const SHOW_MS := 150
const ORBIT_STEPS := 64
const ICON := 20.0               # a glyph's size (px)
const FRIEND := Color(0.45, 0.75, 1.0)

var cosmos: Node
var mode := -1                   # -1 auto, else LEVELS' index (LEVELS.size(): the system)
var level := 1                   # the level shown (auto or picked)
var shown_range := 20000.0       # m at the rim now (eased toward the level's)
var _contacts: Array = []        # [node, kind, colour, atlas cell, target?, at the rim when out?, label, icon px]
var _orbits: Array = []          # [star-relative points (PackedVector3Array)] - the known worlds'
var _orbit_key := ""
var _gathered_at := -100000
var _shown_at := -100000
var _fwd := Vector2(0, -1)       # the ship's heading on the plane (x, z)
var _icons: Texture2D
var _buf := PackedVector2Array()
var _sys_range := 150000.0


## The minimap under the 2D HUD `layer` (made when missing; found by name): its cosmos set.
static func ensure(layer: CanvasLayer, cos: Node) -> Control:
	if layer == null:
		return null
	var m := layer.get_node_or_null(NAME) as Control
	if m == null:
		m = load("res://scripts/world/player/flight_minimap.gd").new()
		m.name = NAME
		layer.add_child(m)
	m.cosmos = cos
	return m


## Whether you're flying your ship (the minimap on, the toolbar away): at its controls, out of a hangar.
static func flying(cos: Node) -> bool:
	if cos == null or not is_instance_valid(cos) or cos.get("ship") == null or not is_instance_valid(cos.ship):
		return false
	return cos.walker == null and not cos.docked and cos.dungeon == null and not cos.ship_elsewhere


func _ready() -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -W * 0.5
	offset_right = W * 0.5
	offset_top = -H - 10.0
	offset_bottom = -10.0
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_tip()


func _tip() -> void:
	tooltip_text = "Minimap - range %s%s\nClick or wheel: change the range" % [LEVEL_NAMES[level], " (auto)" if mode < 0 else ""]


func _process(delta: float) -> void:
	if cosmos == null or not is_instance_valid(cosmos):
		return
	var now := Time.get_ticks_msec()
	if now - _shown_at >= SHOW_MS:
		_shown_at = now
		_sync_shown()
	if not visible:
		return
	if now - _gathered_at >= GATHER_MS:
		_gathered_at = now
		_gather()
	var want := _range_of(level)
	shown_range = exp(lerpf(log(shown_range), log(want), 1.0 - exp(-delta * 5.0)))
	if UI.redraw_due(self, 30.0):
		queue_redraw()


## In flight: this on, the toolbar away (its 1-9 keys still the ship's - toolbar.gd's "flight_keys");
## on foot, docked: the toolbar back.
func _sync_shown() -> void:
	var fly := flying(cosmos)
	if visible != fly:
		visible = fly
		_gathered_at = -100000
	var tb: Control = get_parent().get("toolbar") if get_parent() else null
	if tb:
		if tb.visible == fly and not (get_parent().get("game_over") and get_parent().game_over.visible):
			tb.visible = not fly
		tb.set_meta("flight_keys", fly)


func _range_of(i: int) -> float:
	return LEVELS[i] if i < LEVELS.size() else _sys_range


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var step := 0
		match event.button_index:
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_WHEEL_UP:
				step = 1
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_WHEEL_DOWN:
				step = -1
		if step != 0:
			cycle(step)
			accept_event()


## The range picked: Auto, then each level, then the system (and round again).
func cycle(step := 1) -> void:
	var n := LEVELS.size() + 2   # (auto + the levels + the system)
	mode = posmod(mode + 1 + step, n) - 1
	if mode >= 0:
		level = mode
	_gathered_at = -100000
	_tip()


## Known (out of the fog) at a world place?
func _seen(p: Vector3) -> bool:
	if Galaxy.charted.has(Galaxy.current_system):
		return true
	var sp: Vector3 = p + cosmos.origin
	return Galaxy.explored_at(Vector2(sp.x, sp.z) / PlanetShape.PX_TO_M)


func _kind_of(b: Node3D) -> String:
	if b is CosmosStar:
		return "star"
	if b is CosmosPlanet:
		if (b as CosmosPlanet).shape.kind == "gas":
			return "gas"
		return "moon" if str(b.rec.get("moon_of", "")) != "" else "planet"
	if b is CosmosStation:
		return "station"
	if b is CosmosNpcShip:
		return "pirate" if _hostile(b) else "trader"
	if b is CosmosMonster:
		return "monster"
	if b is CosmosLair:
		return "lair"
	return "rock"


func _hostile(b: Node) -> bool:
	return b is CosmosMonster or (b is CosmosNpcShip and (b.hostile or b.kind == "pirate" or b.kind == "invader"))


func _colour(b: Node3D, kind: String) -> Color:
	if _hostile(b) or kind == "lair":
		return Color(1.0, 0.42, 0.3)
	match kind:
		"star":
			return NeonTheme.HEAD
		"station":
			return NeonTheme.INFO
		"rock":
			return NeonTheme.TEXT_DIM
		"trader":
			if b is CosmosNpcShip and (b.kind == "patrol" or not (b.hire as Dictionary).is_empty()):
				return FRIEND
			return Color(NeonTheme.TEXT_DIM, 0.95)
	return NeonTheme.TEXT


## What's on it (four times a second): the contacts the fog lets through, the orbits, the range.
func _gather() -> void:
	var ship: Node3D = cosmos.ship
	var at := ship.global_position
	var raw: Variant = cosmos.target
	var tgt: Node3D = raw if is_instance_valid(raw) else null
	var sensor := Galaxy.SENSOR_RANGE * PlanetShape.PX_TO_M
	_contacts.clear()
	var add := func(b: Node3D, rim: bool) -> void:
		var kind := _kind_of(b)
		var big := kind in ["star", "planet", "gas", "station"]
		_contacts.append([b, kind, _colour(b, kind), CompassIcons.cell(CompassIcons.index(kind)), b == tgt, rim or b == tgt,
			cosmos.label_of(b), ICON + (2.0 if big else -2.0)])
	if is_instance_valid(cosmos.star):
		add.call(cosmos.star, true)
	var near: Node3D = cosmos.nearest_planet(at)
	for p: CosmosPlanet in cosmos.planets:
		if p == near or p == tgt or Galaxy.knows_planet(str(p.rec.get("id", p.name))) or _seen(p.global_position):
			add.call(p, false)
	for s: CosmosStation in cosmos.stations:
		if s == tgt or Galaxy.knows_station(str(s.record.get("id", ""))) or _seen(s.global_position):
			add.call(s, false)
	for f in cosmos.fields:   # (untyped: a freed one is skipped, not an error)
		if is_instance_valid(f) and not f.has_meta("ring") and _seen(f.global_position):
			add.call(f, false)
	for lr in cosmos.lairs:
		if is_instance_valid(lr) and not is_instance_valid(lr.monster) and (lr == tgt or _seen(lr.global_position) or lr.global_position.distance_to(at) < sensor):
			add.call(lr, false)
	for x in cosmos.npc_ships:
		if is_instance_valid(x) and not x.dead and (x == tgt or x.global_position.distance_to(at) < sensor) and x != cosmos.riding():
			add.call(x, _hostile(x))   # (an enemy: always shown - out of the range shown, at the rim its way)
	for m in cosmos.monsters:
		if is_instance_valid(m) and not m.dead and (m == tgt or m.global_position.distance_to(at) < sensor):
			add.call(m, true)
	if tgt and not _contacts.any(func(c): return c[0] == tgt) and tgt != ship:
		add.call(tgt, true)   # (a target of another kind: still marked)
	_gather_orbits()
	# The system's reach: the furthest known world's orbit past the star, and you.
	var reach := 0.0
	var sp: Vector3 = cosmos.star.global_position if is_instance_valid(cosmos.star) else Vector3.ZERO
	for c: Array in _contacts:
		if c[1] in ["planet", "gas"]:
			reach = maxf(reach, (c[0] as Node3D).global_position.distance_to(sp))
	_sys_range = maxf(LEVELS[-1] * 1.5, (reach + at.distance_to(sp)) * 1.06)
	if mode < 0:
		_auto(at, tgt, ship)
	else:
		level = mode
	_tip()


## Auto: the system on the Hyperion drive; else the nearest level holding your target (or what's
## nearest you) and the enemies about you (within the widest near level) - growing at once, shrinking only with room to spare.
func _auto(at: Vector3, tgt: Node3D, ship: Node3D) -> void:
	if ship.get("cruise") == 2:
		level = LEVELS.size()
		return
	var d := INF
	if tgt and not tgt is CosmosStar:
		d = at.distance_to(tgt.global_position) - cosmos.radius_of(tgt)
	else:
		for c: Array in _contacts:
			if c[1] != "star" and is_instance_valid(c[0]):
				d = minf(d, at.distance_to((c[0] as Node3D).global_position) - cosmos.radius_of(c[0]))
	for c: Array in _contacts:   # (the nearest enemy in sensor range: on the disc too, not only at its rim)
		if is_instance_valid(c[0]) and _hostile(c[0]):
			var hd := at.distance_to((c[0] as Node3D).global_position)
			if hd < _range_of(LEVELS.size() - 1):
				d = maxf(d if d < INF else 0.0, hd)
	d = maxf(d, 0.0) * 1.3
	var want := LEVELS.size()
	for i in LEVELS.size():
		if d <= LEVELS[i]:
			want = i
			break
	if want < level and d > _range_of(want) * 0.8:
		return   # (not shrinking yet: it'd sit on the rim)
	level = want


## The known worlds' orbits round the star (not moons'), worked out once for the set known.
func _gather_orbits() -> void:
	var recs := []
	var key := str(cosmos.system_id)
	for c: Array in _contacts:
		if c[1] in ["planet", "gas"] and str((c[0] as CosmosPlanet).rec.get("moon_of", "")) == "":
			recs.append((c[0] as CosmosPlanet).rec)
			key += ":" + str(recs[-1].get("id", ""))
	if key == _orbit_key:
		return
	_orbit_key = key
	_orbits.clear()
	var C: GDScript = load("res://scripts/world/space/cosmos.gd")
	for r: Dictionary in recs:
		if not r.has("orbit"):
			continue
		var pts := PackedVector3Array()
		pts.resize(ORBIT_STEPS + 1)
		for i in ORBIT_STEPS + 1:
			pts[i] = C.orbit_point(r, TAU * i / ORBIT_STEPS)
		_orbits.append(pts)


## A world place on the minimap: [disc point, glyph point, share of the range out (1: the rim)].
## In your ship's own frame: the disc its wings' plane (ahead up the disc), a stem its height above or below them.
func project(p: Vector3) -> Array:
	var c := _centre()
	var d: Vector3 = p - cosmos.ship.global_position
	var b: Basis = cosmos.ship.global_basis.orthonormalized()
	var u := d.dot(b.x)
	var v := d.dot(-b.z)
	var k := RX / shown_range
	var foot := c + Vector2(u * k, -v * k * TILT)
	var hp := stem(d.dot(b.y))
	return [foot, foot - Vector2(0, hp), Vector2(u, v).length() / shown_range, Vector2(u, v)]


## A height `h` (m, above your wings: + up) as its stem (px): eased up so small ones read, HMAX at most.
func stem(h: float) -> float:
	var x := minf(absf(h) / (shown_range * HEIGHT_FULL), 1.0)
	return signf(h) * sqrt(x) * HMAX


func _centre() -> Vector2:
	return Vector2(size.x * 0.5, size.y - RX * TILT - 12.0)


## What it shows, for the tests: [label, kind, glyph point (px), on the disc?].
func contacts() -> Array:
	var out := []
	for c: Array in _contacts:
		if is_instance_valid(c[0]):
			var pr := project((c[0] as Node3D).global_position)
			out.append([c[6], c[1], pr[1], float(pr[2]) <= 1.0])
	return out


func _draw() -> void:
	if cosmos == null or not is_instance_valid(cosmos) or not flying(cosmos):
		return
	var ship: Node3D = cosmos.ship
	var f := -ship.global_basis.z
	var flat := Vector2(f.x, f.z)
	if flat.length() < 0.15:
		flat = Vector2(ship.global_basis.y.x, ship.global_basis.y.z)   # (nose up or down: the ship's top shows the way)
	if flat.length() > 0.05:
		_fwd = flat.normalized()
	if _icons == null:
		_icons = CompassIcons.make(self)
	var acc := NeonTheme.CYAN
	var c := _centre()
	# The disc: dark glass, the range rings, the cross, ticks round the rim, the view ahead.
	draw_set_transform(c, 0.0, Vector2(1.0, TILT))
	draw_circle(Vector2.ZERO, RX + 10.0, Color(NeonTheme.BG, 0.6))
	draw_circle(Vector2.ZERO, RX, Color(acc, 0.05))
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2.from_angle(-PI * 0.5 - 0.6) * RX, Vector2.from_angle(-PI * 0.5 - 0.3) * RX,
		Vector2(0, -RX), Vector2.from_angle(-PI * 0.5 + 0.3) * RX, Vector2.from_angle(-PI * 0.5 + 0.6) * RX]), Color(acc, 0.045))
	for i in [1, 2]:
		draw_arc(Vector2.ZERO, RX * i / 3.0, 0.0, TAU, 64, Color(acc, 0.22), 1.0, true)
	draw_line(Vector2(-RX, 0), Vector2(RX, 0), Color(acc, 0.14), 1.0)
	draw_line(Vector2(0, -RX), Vector2(0, RX), Color(acc, 0.14), 1.0)
	for i in 24:
		var dir := Vector2.from_angle(TAU * i / 24.0)
		draw_line(dir * (RX - (9.0 if i % 6 == 0 else 5.0)), dir * RX, Color(acc, 0.5), 1.0)
	draw_arc(Vector2.ZERO, RX + 4.0, 0.0, TAU, 96, Color(acc, 0.16), 5.0, true)
	draw_arc(Vector2.ZERO, RX, 0.0, TAU, 96, Color(acc, 0.85), 1.6, true)
	draw_set_transform(Vector2.ZERO)
	_draw_orbits(c)
	# The contacts: far ones first (nearer ones over them).
	var font := get_theme_default_font()
	var fs := Settings.fs("hud", 14)
	var tgt_at := Vector2.INF
	var tgt_col := acc
	for c2: Array in _contacts:
		if not is_instance_valid(c2[0]):
			continue   # (gone since it was gathered)
		var b: Node3D = c2[0]
		var pr := project(b.global_position)
		var col: Color = c2[2]
		var s: float = c2[7]
		var top: Vector2 = pr[1]
		if float(pr[2]) > 1.0:
			if not c2[5]:
				continue
			# (out of range: at the rim, its way)
			var dir := (pr[3] as Vector2).normalized()
			var e := c + Vector2(dir.x * RX, -dir.y * RX * TILT)
			var out := Vector2(dir.x, -dir.y * TILT).normalized()
			draw_colored_polygon(PackedVector2Array([e + out * 9.0, e + out.orthogonal() * 5.0, e - out.orthogonal() * 5.0]), col)
			top = e - out * (s * 0.7)
			draw_texture_rect_region(_icons, Rect2(top - Vector2(s, s) * 0.5, Vector2(s, s)), c2[3], col)
		else:
			var foot: Vector2 = pr[0]
			if foot.distance_to(top) > 1.0:   # (its height: a solid stem up from the disc - above you; dashed down - below)
				if top.y < foot.y:
					draw_line(foot, top, Color(col, 0.8), 1.5)
				else:
					draw_dashed_line(foot, top, Color(col, 0.8), 1.5, 4.0)
			draw_set_transform(foot, 0.0, Vector2(1.0, TILT))
			draw_arc(Vector2.ZERO, 4.0, 0.0, TAU, 12, Color(col, 0.85), 1.5 / TILT * 0.6, true)   # (where it stands on the disc)
			draw_set_transform(Vector2.ZERO)
			draw_texture_rect_region(_icons, Rect2(top - Vector2(s, s) * 0.5, Vector2(s, s)), c2[3], col)
		if c2[4]:
			tgt_at = top
			tgt_col = col
	# The target: ringed and bracketed, its name over it.
	if tgt_at != Vector2.INF:
		var r := ICON * 0.8
		draw_arc(tgt_at, r, 0.0, TAU, 24, tgt_col, 1.5, true)
		for q in 4:
			var d := Vector2.from_angle(PI * 0.25 + q * PI * 0.5) * (r + 5.0)
			draw_line(tgt_at + d, tgt_at + d * 1.35, tgt_col, 2.0)
	# You: a chevron at the middle, ahead up the disc.
	var me := PackedVector2Array([c + Vector2(0, -9), c + Vector2(6, 6), c + Vector2(0, 2), c + Vector2(-6, 6)])
	draw_colored_polygon(me, NeonTheme.TEXT)
	draw_polyline(PackedVector2Array([me[0], me[1], me[2], me[3], me[0]]), Color(acc, 0.9), 1.0, true)
	# Over the disc's corners: the system's name left, the range right (Auto or picked).
	var label: String = LEVEL_NAMES[level] + ("  AUTO" if mode < 0 else "")
	var ty := c.y - RX * TILT - 8.0
	var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_text(font, Vector2(c.x + RX - lw, ty), label, fs, Color(acc, 0.95))
	var nm: String = Galaxy.system(Galaxy.current_system).get("name", "")
	if nm != "":
		_text(font, Vector2(c.x - RX, ty), nm.to_upper(), fs, Color(NeonTheme.TEXT_DIM, 0.95))


func _text(font: Font, at: Vector2, s: String, fs: int, col: Color) -> void:
	draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.75))
	draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## The known worlds' orbits as faint ellipses round the star (the system's scale: wide enough to read).
func _draw_orbits(c: Vector2) -> void:
	if shown_range < LEVELS[-1] * 0.9 or _orbits.is_empty() or not is_instance_valid(cosmos.star):
		return
	var a := clampf((shown_range - LEVELS[-1] * 0.9) / (LEVELS[-1] * 0.6), 0.0, 1.0) * 0.45
	var o: Vector3 = cosmos.star.global_position - cosmos.ship.global_position
	var b: Basis = cosmos.ship.global_basis.orthonormalized()   # (your ship's frame, as project())
	var bx := b.x
	var bf := -b.z
	var k := RX / shown_range
	var n := 0
	_buf.resize(_orbits.size() * ORBIT_STEPS * 2)
	for pts: PackedVector3Array in _orbits:
		var last := Vector2.ZERO
		var last_in := false
		for i in pts.size():
			var d: Vector3 = o + pts[i]   # (as project(), without its arrays: many points a drawing)
			var u := d.dot(bx)
			var v := d.dot(bf)
			var here := c + Vector2(u * k, -v * k * TILT)
			var inside := u * u + v * v <= shown_range * shown_range
			if i > 0 and inside and last_in:
				_buf[n] = last
				_buf[n + 1] = here
				n += 2
			last = here
			last_in = inside
	if n == 0:
		return
	draw_multiline(_buf.slice(0, n), Color(NeonTheme.CYAN, a), 1.0, true)
