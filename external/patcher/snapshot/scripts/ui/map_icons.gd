class_name MapIcons
## The marks of places and things - one drawing for each kind, wherever it shows: the system map, the
## planet map and the compass bar (CompassIcons paints its atlas with these), and the badges. Drawn on
## any CanvasItem, at any size (lines, so always sharp):
##   MapIcons.glyph(ci, at, size, colour, kind)       (the mark alone, about 2 x size across)
##   MapIcons.badge(ci, at, radius, colour, kind)     (in a glowing ring on dark glass)
## One hand for all of them: a line of one weight (WEIGHT of the size, 1.5 px at least) with round
## ends, solid shapes where a thing is solid (a ship, a rock, a moon's crescent), and each kind a
## silhouette of its own - told apart at 16 px, without its colour.
## In cyan (places), orange (you, your ship, what's active) or red (danger).

## Every kind glyph() draws (anything else: a dot).
const KINDS := ["star", "planet", "moon", "gas", "ringed", "station", "asteroid", "rock", "signal", "lair", "trader", "pirate",
	"monster", "ship", "you", "village", "city", "temple", "cave", "dungeon", "camp", "mountain", "ore", "vein", "creature", "package",
	"port", "quest", "warning", "fallen"]
const WEIGHT := 0.19   # the line's width, a share of the size

## (Stations, planets: the GUI's second colour, steel blue - NeonTheme.INFO. The name is older.)
const CYAN := Color(0.42, 0.7, 1.0)
const ORANGE := Color(1.0, 0.55, 0.15)
const RED := Color(1.0, 0.25, 0.2)


## A circled marker: soft glow, dark glass, a double ring and the glyph.
static func badge(ci: CanvasItem, at: Vector2, r: float, col: Color, kind: String, pulse := 0.0) -> void:
	# (discs as one texture, batched - draw_circle by the hundred on the galaxy
	# map was ~10 ms a redraw)
	var d := ExhaustTrail.disc()
	for k in 3:
		var rr := r * (1.25 + 0.22 * k) + pulse * 3.0
		ci.draw_texture_rect(d, Rect2(at - Vector2(rr, rr), Vector2(rr, rr) * 2.0), false, Color(col, 0.07 + 0.03 * pulse))
	ci.draw_texture_rect(d, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(NeonTheme.BG, 0.88))
	# (a six-sided plate with a fine inner line, its two side corners marked)
	var out := PackedVector2Array()
	var inner := PackedVector2Array()
	for k in 7:
		var v := Vector2.from_angle(PI / 6.0 + k * TAU / 6.0)
		out.append(at + v * r * 1.04)
		inner.append(at + v * r * 0.84)
	ci.draw_colored_polygon(out.slice(0, 6), Color(col.darkened(0.72), 0.75))
	ci.draw_polyline(out, col, maxf(1.5, r * 0.1), true)
	ci.draw_polyline(inner, Color(col, 0.35), 1.0, true)
	for sx: float in [-1.0, 1.0]:
		ci.draw_line(at + Vector2(sx * r * 0.98, -r * 0.2), at + Vector2(sx * r * 0.98, r * 0.2), col.lightened(0.35), maxf(2.0, r * 0.18), true)
	glyph(ci, at, r * 0.58, col.lightened(0.25), kind)


## The glyph for `kind`, about 2 x s across.
static func glyph(ci: CanvasItem, at: Vector2, s: float, col: Color, kind: String) -> void:
	var w := maxf(1.5, s * WEIGHT)
	var solid := col.a > 0.99   # (a solid shape's edge smoothed by a thin line of its own colour - not over a see-through one)
	var P := func(x: float, y: float) -> Vector2: return at + Vector2(x, y) * s
	var pts := func(arr: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for p in arr:
			out.append(at + Vector2(p[0], p[1]) * s)
		return out
	var line := func(arr: Array, closed := false, k := 1.0):
		var q: PackedVector2Array = pts.call(arr)
		if closed:
			q.append(q[0])
			q.append(q[1])   # (round the corner it closes at)
		ci.draw_polyline(q, col, w * k, true)
		if not closed:   # (round ends)
			ci.draw_circle(q[0], w * k * 0.5, col, true, -1.0, true)
			ci.draw_circle(q[q.size() - 1], w * k * 0.5, col, true, -1.0, true)
	var fill := func(arr: Array):
		var q: PackedVector2Array = pts.call(arr)
		ci.draw_colored_polygon(q, col)
		if solid:
			q.append(q[0])
			ci.draw_polyline(q, col, 1.0, true)
	var shape := func(q: PackedVector2Array):   # (points already placed)
		ci.draw_colored_polygon(q, col)
		if solid:
			q.append(q[0])
			ci.draw_polyline(q, col, 1.0, true)
	var disc := func(x: float, y: float, r: float):
		ci.draw_circle(P.call(x, y), r * s, col, true, -1.0, true)
	var ring := func(x: float, y: float, r: float, k := 1.0):
		ci.draw_arc(P.call(x, y), r * s, 0.0, TAU, 32, col, w * k, true)
	var bang := func(y0: float, y1: float, dot_y: float):   # (an exclamation mark)
		line.call([[0.0, y0], [0.0, y1]])
		ci.draw_circle(P.call(0.0, dot_y), w * 0.62, col, true, -1.0, true)
	match kind:
		"star":     # a sun: its disc, eight rays - long and short by turns
			disc.call(0.0, 0.0, 0.4)
			for k in 8:
				var d := Vector2.from_angle(k * TAU / 8.0)
				var a := at + d * s * 0.62
				var b := at + d * s * (1.0 if k % 2 == 0 else 0.84)
				ci.draw_line(a, b, col, w, true)
				ci.draw_circle(b, w * 0.5, col, true, -1.0, true)
		"planet":   # a world: its round, its night side filled
			ring.call(0.0, 0.0, 0.8)
			var night := PackedVector2Array()
			for k in 13:   # (the round's right edge, then the line where day ends)
				night.append(at + Vector2.from_angle(-PI * 0.5 + PI * k / 12.0) * s * 0.8)
			for k in range(1, 12):
				var a := PI * 0.5 - PI * k / 12.0
				night.append(at + Vector2(cos(a) * 0.4, sin(a) * 0.8) * s)
			shape.call(night)
		"moon":     # a crescent
			var horn := PackedVector2Array()
			for k in 17:
				horn.append(at + Vector2.from_angle(0.95 + (TAU - 1.9) * k / 16.0) * s * 0.82)
			var tip := Vector2.from_angle(0.95) * 0.82
			var c2 := Vector2(0.42, 0.0)
			var r2 := (tip - c2).length()
			var a2 := (tip - c2).angle()
			for k in range(1, 12):   # (back round its hollow, between the horns)
				horn.append(at + (c2 + Vector2.from_angle(-a2 - (TAU - 2.0 * a2) * k / 12.0) * r2) * s)
			shape.call(horn)
		"gas", "ringed":   # a giant with its rings
			disc.call(0.0, 0.0, 0.3)
			ring.call(0.0, 0.0, 0.54)
			_ellipse(ci, at, Vector2(s * 1.0, s * 0.3), col, w, -0.38)
		"station":  # a station: a spire through a ring, its hub
			line.call([[0.0, -0.92], [0.0, 0.92]], false, 1.15)
			_ellipse(ci, at, Vector2(s * 0.94, s * 0.36), col, w)
			disc.call(0.0, 0.0, 0.27)
		"asteroid", "rock":   # a lump of rock
			fill.call([[-0.82, -0.12], [-0.42, -0.72], [0.28, -0.78], [0.86, -0.22], [0.7, 0.5], [0.1, 0.82], [-0.6, 0.56]])
		"signal":   # radio waves from a point
			disc.call(-0.62, 0.0, 0.2)
			for k in 3:
				ci.draw_arc(P.call(-0.62, 0.0), s * (0.52 + k * 0.38), -0.78, 0.78, 12, col, w, true)
		"lair":     # a call from below: a point, its waves rising
			disc.call(0.0, 0.62, 0.22)
			ci.draw_arc(P.call(0.0, 0.62), s * 0.66, PI * 1.2, PI * 1.8, 12, col, w, true)
			ci.draw_arc(P.call(0.0, 0.62), s * 1.16, PI * 1.24, PI * 1.76, 14, col, w, true)
		"trader":   # a hauler: its hull in outline, the hold full
			line.call([[0.0, -0.92], [0.52, -0.42], [0.52, 0.84], [-0.52, 0.84], [-0.52, -0.42]], true)
			fill.call([[-0.2, -0.12], [0.2, -0.12], [0.2, 0.5], [-0.2, 0.5]])
		"pirate":   # a raider: barbed wings swept back
			fill.call([[0.0, -0.95], [0.3, -0.08], [0.95, 0.85], [0.0, 0.3], [-0.95, 0.85], [-0.3, -0.08]])
		"ship":     # your ship: a dart, nose up
			fill.call([[0.0, -0.95], [0.66, 0.82], [0.0, 0.46], [-0.66, 0.82]])
		"monster":  # a head, three arms trailing
			var head := PackedVector2Array()
			for k in 17:
				head.append(at + (Vector2(0.0, -0.3) + Vector2.from_angle(PI + PI * k / 16.0) * 0.6) * s)
			shape.call(head)
			for x in [-0.44, 0.0, 0.44]:
				line.call([[x, -0.3], [x - 0.16, 0.14], [x + 0.16, 0.5], [x, 0.9]])
		"you":      # a figure: head and shoulders
			disc.call(0.0, -0.5, 0.3)
			var body := PackedVector2Array()
			for k in 17:
				body.append(at + (Vector2(0.0, 0.92) + Vector2(cos(PI + PI * k / 16.0) * 0.68, sin(PI + PI * k / 16.0) * 0.9)) * s)
			shape.call(body)
		"village":  # a house
			line.call([[-0.7, 0.8], [-0.7, -0.05], [0.0, -0.8], [0.7, -0.05], [0.7, 0.8]], true)
			line.call([[-0.95, 0.1], [0.0, -0.85], [0.95, 0.1]])
		"city":     # a city's wall: its battlements
			line.call([[-0.9, 0.8], [-0.9, -0.78], [-0.5, -0.78], [-0.5, -0.3], [-0.2, -0.3], [-0.2, -0.78], [0.2, -0.78], [0.2, -0.3],
				[0.5, -0.3], [0.5, -0.78], [0.9, -0.78], [0.9, 0.8]], true)
		"temple":   # pediment, columns, base (a temple / the palace)
			line.call([[-0.9, -0.3], [0.0, -0.9], [0.9, -0.3]], true)
			for x in [-0.6, -0.2, 0.2, 0.6]:
				line.call([[x, -0.02], [x, 0.5]])
			line.call([[-0.92, 0.8], [0.92, 0.8]])
		"cave":     # a mouth in the ground
			ci.draw_arc(P.call(0.0, 0.6), s * 0.8, PI, TAU, 16, col, w * 1.2, true)
			line.call([[-0.98, 0.6], [0.98, 0.6]], false, 1.2)
		"dungeon":  # a mouth in the ground, steps going down
			ci.draw_arc(P.call(0.0, 0.6), s * 0.8, PI, TAU, 16, col, w * 1.2, true)
			line.call([[-0.98, 0.6], [0.98, 0.6]], false, 1.2)
			for k in 2:
				line.call([[-0.4 + k * 0.16, 0.26 - k * 0.32], [0.4 - k * 0.16, 0.26 - k * 0.32]], false, 0.8)
		"camp":     # a tent, its poles crossed
			line.call([[-0.9, 0.78], [0.22, -0.92]])
			line.call([[0.9, 0.78], [-0.22, -0.92]])
			line.call([[-0.98, 0.8], [0.98, 0.8]])
		"mountain":
			line.call([[-0.95, 0.75], [-0.3, -0.45], [0.02, 0.05], [0.36, -0.8], [0.95, 0.75]], true)
		"ore":      # a cut stone
			line.call([[-0.42, -0.8], [0.42, -0.8], [0.82, -0.25], [0.0, 0.9], [-0.82, -0.25]], true)
			line.call([[-0.82, -0.25], [0.82, -0.25]], false, 0.75)
		"vein":     # a seam through the rock, a stone over it
			line.call([[-0.92, 0.72], [-0.36, 0.26], [0.1, 0.62], [0.92, -0.06]], false, 1.2)
			fill.call([[0.2, -0.95], [0.6, -0.5], [0.2, -0.05], [-0.2, -0.5]])
		"creature": # a paw: its pad, four toes
			disc.call(0.0, 0.36, 0.42)
			for q in [[-0.66, -0.2, 0.2], [-0.24, -0.6, 0.22], [0.24, -0.6, 0.22], [0.66, -0.2, 0.2]]:
				disc.call(q[0], q[1], q[2])
		"package":  # a crate, strapped
			line.call([[-0.78, -0.66], [0.78, -0.66], [0.78, 0.7], [-0.78, 0.7]], true)
			line.call([[0.0, -0.66], [0.0, 0.7]], false, 0.75)
			line.call([[-0.78, 0.02], [0.78, 0.02]], false, 0.75)
		"fallen":   # where you fell: a marker pointing down at a line of ground
			fill.call([[-0.62, -0.72], [0.62, -0.72], [0.0, 0.3]])
			line.call([[-0.8, 0.72], [0.8, 0.72]])
		"port":     # a harbour: an anchor - its ring, shank, stock and flukes
			ci.draw_arc(P.call(0.0, -0.74), s * 0.18, 0, TAU, 12, col, w * 0.8, true)
			line.call([[0.0, -0.54], [0.0, 0.88]])
			line.call([[-0.46, -0.3], [0.46, -0.3]])
			ci.draw_arc(P.call(0.0, 0.16), s * 0.7, PI * 0.15, PI * 0.85, 14, col, w, true)
			for sx: float in [-1.0, 1.0]:
				line.call([[sx * 0.67, 0.38], [sx * 0.72, 0.1]], false, 0.9)
		"quest":    # an exclamation in a diamond
			line.call([[0.0, -0.95], [0.95, 0.0], [0.0, 0.95], [-0.95, 0.0]], true)
			bang.call(-0.42, 0.1, 0.44)
		"warning":  # a hazard triangle
			line.call([[0.0, -0.88], [0.92, 0.72], [-0.92, 0.72]], true)
			bang.call(-0.3, 0.14, 0.46)
		_:
			disc.call(0.0, 0.0, 0.35)


static func _ellipse(ci: CanvasItem, at: Vector2, r: Vector2, col: Color, w: float, rot := 0.0) -> void:
	var pts := PackedVector2Array()
	for k in 35:
		var a := k * TAU / 32.0
		pts.append(at + Vector2(cos(a) * r.x, sin(a) * r.y).rotated(rot))
	ci.draw_polyline(pts, col, w, true)


## A route between two points: a glowing orange curve (or a dotted cyan one),
## bowed sideways by `bend` px, with small nodes along it.
static func route(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, bend := 0.0, dotted := false, width := 3.0) -> void:
	var mid := (a + b) * 0.5 + (b - a).orthogonal().normalized() * bend
	var pts := PackedVector2Array()
	var n := 28
	for i in n + 1:
		var u := float(i) / n
		pts.append(a.lerp(mid, u).lerp(mid.lerp(b, u), u))
	if dotted:
		for i in range(0, n, 2):
			ci.draw_line(pts[i], pts[i + 1], Color(col, 0.85), width * 0.6, true)
		return
	ci.draw_polyline(pts, Color(col, 0.18), width * 4.0, true)
	ci.draw_polyline(pts, Color(col, 0.35), width * 2.0, true)
	ci.draw_polyline(pts, col.lightened(0.15), width, true)
	for i in [7, 14, 21]:
		ci.draw_circle(pts[i], width * 1.3, col.lightened(0.4))
