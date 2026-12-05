class_name HudIcons
## The HUD's own small pictures, drawn on any CanvasItem: the weather (sun or moon, cloud, rain, a
## storm's bolt, snow, ash), the thermometer, the sun on the horizon (rising, setting), the radiation
## trefoil, the hand at the crosshair, a toolbar slot's lock. Lines, so sharp at any size: smoothed
## edges, one line weight a size (LINE of the icon's box, 1.5 px at least), the HUD's own colours.
## The marks of places and things (the compass bar's, the maps') are MapIcons'.

const LINE := 0.075
const SUN := Color(1.0, 0.82, 0.35)
const MOON := Color(0.85, 0.88, 1.0)
const RAIN := Color(0.5, 0.75, 1.0)
const BOLT := Color(1.0, 0.72, 0.3)


static func _w(s: float) -> float:
	return maxf(1.5, s * LINE)


## A solid shape, its edge smoothed.
static func _solid(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	ci.draw_colored_polygon(pts, col)
	if col.a > 0.99:
		pts.append(pts[0])
		ci.draw_polyline(pts, col, 1.0, true)


static func _sun(ci: CanvasItem, c: Vector2, r: float, rays: float, s: float, col: Color) -> void:
	ci.draw_circle(c, r, col, true, -1.0, true)
	for i in 8:
		var d := Vector2.from_angle(i * TAU / 8.0)
		ci.draw_line(c + d * (r + s * 0.07), c + d * rays, col, _w(s), true)


## A crescent: the moon, its horns to the right.
static func _crescent(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 15:
		pts.append(c + Vector2.from_angle(0.95 + (TAU - 1.9) * k / 14.0) * r)
	var tip := Vector2.from_angle(0.95) * r
	var c2 := Vector2(r * 0.5, 0.0)
	var r2 := (tip - c2).length()
	var a2 := (tip - c2).angle()
	for k in range(1, 10):   # (back round its hollow, between the horns)
		pts.append(c + c2 + Vector2.from_angle(-a2 - (TAU - 2.0 * a2) * k / 10.0) * r2)
	_solid(ci, pts, col)


static func _cloud(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	ci.draw_circle(c + Vector2(-s * 0.2, s * 0.02), s * 0.17, col, true, -1.0, true)
	ci.draw_circle(c + Vector2(s * 0.02, -s * 0.1), s * 0.25, col, true, -1.0, true)
	ci.draw_circle(c + Vector2(s * 0.26, s * 0.03), s * 0.16, col, true, -1.0, true)
	ci.draw_rect(Rect2(c + Vector2(-s * 0.2, s * 0.0), Vector2(s * 0.46, s * 0.19)), col)


## The weather's icon in a box `s` across round `c`: `st` "clear", "cloudy", "rain", "storm", "snow",
## "blizzard", "ash" or "ash storm"; by day the sun, by night the moon.
static func weather(ci: CanvasItem, c: Vector2, s: float, st: String, day: bool) -> void:
	if StormIcons.draw(ci, c, s, st):   # (a twister, a cyclone, a solar storm: their own)
		return
	var w := _w(s)
	if st == "clear":
		if day:
			_sun(ci, c, s * 0.2, s * 0.45, s, SUN)
		else:
			_crescent(ci, c, s * 0.36, MOON)
		return
	var ash := st.begins_with("ash")
	var cc := Color(0.6, 0.56, 0.53) if ash else (Color(0.62, 0.66, 0.72) if st in ["storm", "blizzard"] else Color(0.86, 0.9, 0.95))
	if st == "cloudy":   # (the sun, or the moon, looking out from behind it)
		if day:
			_sun(ci, c + Vector2(s * 0.2, -s * 0.2), s * 0.14, s * 0.3, s, SUN)
		else:
			_crescent(ci, c + Vector2(s * 0.2, -s * 0.2), s * 0.2, MOON)
		_cloud(ci, c + Vector2(-s * 0.04, s * 0.06), s, cc)
		return
	_cloud(ci, c + Vector2(0, -s * 0.12), s, cc)
	match st:
		"rain", "storm":
			for i in 3:
				var x := -s * 0.2 + i * s * 0.22
				if st == "storm" and i == 1:
					continue   # (the bolt's place)
				ci.draw_line(c + Vector2(x, s * 0.19), c + Vector2(x - s * 0.08, s * 0.42), RAIN, w, true)
		"snow", "blizzard":
			for i in 3:
				if st == "blizzard" and i == 1:
					continue
				var p := c + Vector2(-s * 0.22 + i * s * 0.22, s * 0.3 + (i % 2) * s * 0.08)
				var r := s * 0.075
				ci.draw_line(p - Vector2(r, 0), p + Vector2(r, 0), Color.WHITE, 1.5, true)
				ci.draw_line(p - Vector2(0, r), p + Vector2(0, r), Color.WHITE, 1.5, true)
		_:
			for i in 4:
				ci.draw_circle(c + Vector2(-s * 0.27 + i * s * 0.18, s * 0.28 + (i % 2) * s * 0.1), s * 0.045, Color(0.66, 0.6, 0.55), true, -1.0, true)
	if st in ["storm", "blizzard", "ash storm"]:
		_solid(ci, PackedVector2Array([c + Vector2(s * 0.08, s * 0.04), c + Vector2(-s * 0.1, s * 0.3), c + Vector2(0.0, s * 0.3),
			c + Vector2(-s * 0.06, s * 0.52), c + Vector2(s * 0.13, s * 0.22), c + Vector2(s * 0.03, s * 0.22)]), BOLT)


## A thermometer: its tube, the bulb, filled to `level` (0-1) in `col`.
static func thermo(ci: CanvasItem, c: Vector2, s: float, col: Color, level: float) -> void:
	var top := c + Vector2(0, -s * 0.36)
	var bulb := c + Vector2(0, s * 0.28)
	var tube := s * 0.2
	var glass := PackedVector2Array([bulb + Vector2(-tube * 0.5, 0), top + Vector2(-tube * 0.5, 0)])
	for i in 9:   # (its round top)
		glass.append(top + Vector2.from_angle(PI + PI * i / 8.0) * tube * 0.5)
	glass.append(bulb + Vector2(tube * 0.5, 0))
	ci.draw_colored_polygon(glass, Color(col, 0.3))
	ci.draw_circle(bulb, s * 0.17, col, true, -1.0, true)
	var fill := Vector2(c.x, lerpf(bulb.y, top.y, clampf(level, 0.0, 1.0)))
	ci.draw_line(fill, bulb, col, tube * 0.5, true)
	for i in 3:   # (its scale)
		var y := lerpf(top.y, bulb.y - s * 0.2, i / 2.0)
		ci.draw_line(Vector2(c.x + tube * 0.9, y), Vector2(c.x + tube * 1.5, y), Color(col, 0.7), 1.5)


## The sun on the horizon: half a sun over a line, an arrow up (rising) or down (setting).
static func horizon(ci: CanvasItem, c: Vector2, s: float, rising: bool, col: Color) -> void:
	var w := _w(s)
	var base := c + Vector2(-s * 0.08, s * 0.18)
	ci.draw_line(base + Vector2(-s * 0.42, 0), base + Vector2(s * 0.42, 0), col, w, true)
	var pts := PackedVector2Array()
	for i in 13:
		pts.append(base + Vector2(0, -w * 0.5) + Vector2.from_angle(PI + PI * i / 12.0) * s * 0.2)
	_solid(ci, pts, col)
	for i in 5:
		var d := Vector2.from_angle(PI + PI * (i + 0.5) / 5.0)
		ci.draw_line(base + d * s * 0.28, base + d * s * 0.4, col, w, true)
	var ax := c.x + s * 0.42
	var y0 := c.y + (s * 0.2 if rising else -s * 0.34)
	var y1 := c.y + (-s * 0.34 if rising else s * 0.2)
	var back := s * (0.16 if rising else -0.16)
	ci.draw_line(Vector2(ax, y0), Vector2(ax, y1 + back * 0.6), col, w, true)
	_solid(ci, PackedVector2Array([Vector2(ax, y1), Vector2(ax - s * 0.1, y1 + back), Vector2(ax + s * 0.1, y1 + back)]), col)


## The radiation trefoil: three blades round a dot.
static func trefoil(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	for i in 3:
		var a0 := -PI * 0.5 + i * TAU / 3.0 - PI / 6.0
		var pts := PackedVector2Array()
		for j in 4:
			pts.append(c + Vector2.from_angle(a0 + PI / 3.0 * j / 3.0) * r * 0.32)
		for j in 9:
			pts.append(c + Vector2.from_angle(a0 + PI / 3.0 - PI / 3.0 * j / 8.0) * r)
		_solid(ci, pts, col)
	ci.draw_circle(c, r * 0.18, col, true, -1.0, true)


## The grab hand (40 px round `c`): a palm, four fingers and a thumb - the left click takes, talks, sits, uses.
static func hand(ci: CanvasItem, c: Vector2, col: Color) -> void:
	var palm := PackedVector2Array([c + Vector2(-9, -1), c + Vector2(9, -1), c + Vector2(9, 9), c + Vector2(5, 14), c + Vector2(-5, 14), c + Vector2(-9, 9)])
	ci.draw_colored_polygon(palm, Color(col, 0.25))
	palm.append(palm[0])
	ci.draw_polyline(palm, col, 2.0, true)
	for k in 4:
		var x := c.x - 7.2 + k * 4.8
		var tip := Vector2(x, c.y - 13.0 + absf(k - 1.5) * 2.2)
		ci.draw_line(Vector2(x, c.y - 1), tip, col, 3.4, true)
		ci.draw_circle(tip, 1.7, col, true, -1.0, true)
	ci.draw_line(c + Vector2(-9, 7), c + Vector2(-15.5, 0), col, 3.4, true)
	ci.draw_circle(c + Vector2(-15.5, 0), 1.7, col, true, -1.0, true)


## A padlock (24 px round `c`): a toolbar slot locked.
static func lock(ci: CanvasItem, c: Vector2, col: Color) -> void:
	ci.draw_arc(c + Vector2(0, -3), 4.5, PI, TAU, 14, col, 2.0, true)
	ci.draw_line(c + Vector2(-4.5, -3), c + Vector2(-4.5, -1), col, 2.0)
	ci.draw_line(c + Vector2(4.5, -3), c + Vector2(4.5, -1), col, 2.0)
	_solid(ci, PackedVector2Array([c + Vector2(-7, -1), c + Vector2(7, -1), c + Vector2(7, 6), c + Vector2(5.5, 7.5), c + Vector2(-5.5, 7.5), c + Vector2(-7, 6)]), col)
	ci.draw_circle(c + Vector2(0, 2.4), 1.7, Color(0.1, 0.08, 0.06), true, -1.0, true)
	ci.draw_line(c + Vector2(0, 2.4), c + Vector2(0, 5.2), Color(0.1, 0.08, 0.06), 1.5)
