extends Control
## A stat's badge (the Workshop's upgrades): a cut-cornered plate with the stat's sign on it, a ring of ticks round it lit
## as far as it's raised. `glyph_of(key)` picks the sign; drawn as lines, so it's sharp at any size. No class_name (loaded by path).

var key := ""
var level := 0
var most := 5


static func make(k: String, lvl: int, top: int, px := 58.0) -> Control:
	var g: Control = load("res://scripts/ui/stat_glyph.gd").new()
	g.key = k
	g.level = lvl
	g.most = top
	g.custom_minimum_size = Vector2(px, px)
	g.size_flags_vertical = SIZE_SHRINK_CENTER
	g.mouse_filter = MOUSE_FILTER_IGNORE
	return g


static func glyph_of(k: String) -> String:
	if k.begins_with("resist_") or k in ["hull_taken_mult", "hurt_taken_mult", "max_hull", "max_shields"]:
		return "shield"
	return {"accuracy": "sight", "range_mult": "range", "crit_chance": "star", "crit_mult": "star", "damage_mult": "blast", "fire_rate_mult": "rounds",
		"probe_strength": "waves", "mining_yield": "ore", "mining_speed": "ore", "shield_regen_mult": "bolt", "overcharge_mult": "bolt", "regen_delay": "clock",
		"afterburner_cd_mult": "clock", "refine_speed": "gear", "handling_mult": "turn", "evasion": "turn", "speed_mult": "speed", "fuel_efficiency": "drop",
		"fuel_capacity": "drop", "jump_range": "range", "cargo": "box", "max_hp": "cross", "regen_mult": "cross", "jet_pack": "jet"}.get(k, "gear")


func _draw() -> void:
	var s := minf(size.x, size.y) * 0.5
	var c := size * 0.5
	var hot: Color = NeonTheme.HEAD
	var dim := Color(hot, 0.28)
	var n := mini(most, 12)
	for i in n:   # (its levels: arcs round it, from the top)
		var a0 := -PI * 0.5 + TAU * i / n + 0.09
		var on := i < int(ceil(float(level) * n / maxf(most, 1)))
		draw_arc(c, s * 0.94, a0, a0 + TAU / n - 0.18, 8, hot if on else dim, 3.0 if on else 1.5, true)
	var plate := PackedVector2Array()
	for k in 6:
		plate.append(c + Vector2.from_angle(k * TAU / 6.0) * s * 0.76)
	draw_colored_polygon(plate, Color(hot, 0.12))
	plate.append(plate[0])
	draw_polyline(plate, Color(hot, 0.7), 1.5, true)
	_sign(c, s * 0.44, hot.lightened(0.35))


func _sign(c: Vector2, s: float, col: Color) -> void:
	var w := maxf(1.6, s * 0.14)
	var line := func(a: Array, closed := false):
		var q := PackedVector2Array()
		for p in a:
			q.append(c + Vector2(p[0], p[1]) * s)
		if closed:
			q.append(q[0])
		draw_polyline(q, col, w, true)
	var solid := func(a: Array, k := 1.0):
		var q := PackedVector2Array()
		for p in a:
			q.append(c + Vector2(p[0], p[1]) * s)
		draw_colored_polygon(q, Color(col, k))
	match glyph_of(key):
		"sight":
			draw_arc(c, s * 0.66, 0, TAU, 28, col, w, true)
			for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				draw_line(c + d * s * 0.42, c + d * s, col, w, true)
			draw_circle(c, w * 0.8, col, true, -1.0, true)
		"range":
			for k in 3:
				draw_arc(c + Vector2(-0.8, 0) * s, s * (0.55 + 0.5 * k), -0.62, 0.62, 12, Color(col, 1.0 - 0.25 * k), w, true)
			draw_circle(c + Vector2(-0.8, 0) * s, s * 0.17, col, true, -1.0, true)
		"waves":
			for k in 3:
				draw_arc(c + Vector2(0, 0.7) * s, s * (0.5 + 0.5 * k), PI * 1.22, PI * 1.78, 14, col, w, true)
			draw_circle(c + Vector2(0, 0.7) * s, s * 0.17, col, true, -1.0, true)
		"star":
			var q := []
			for k in 8:
				var v := Vector2.from_angle(-PI * 0.5 + k * TAU / 8.0) * (1.0 if k % 2 == 0 else 0.3)
				q.append([v.x, v.y])
			solid.call(q)
		"blast":
			for k in 8:
				var v := Vector2.from_angle(k * TAU / 8.0 + 0.2)
				draw_line(c + v * s * 0.5, c + v * s * (1.0 if k % 2 == 0 else 0.78), col, w, true)
			draw_circle(c, s * 0.3, col, true, -1.0, true)
		"rounds":
			for x in [-0.6, 0.0, 0.6]:
				solid.call([[x - 0.18, 0.75], [x - 0.18, -0.35], [x, -0.85], [x + 0.18, -0.35], [x + 0.18, 0.75]])
		"ore":
			line.call([[-0.45, -0.75], [0.45, -0.75], [0.9, -0.2], [0.0, 0.9], [-0.9, -0.2]], true)
			line.call([[-0.9, -0.2], [-0.3, -0.2], [0.0, 0.9], [0.3, -0.2], [0.9, -0.2]])
			line.call([[-0.3, -0.2], [0.3, -0.2]])
		"bolt":
			solid.call([[0.2, -1.0], [-0.55, 0.15], [-0.05, 0.15], [-0.2, 1.0], [0.55, -0.2], [0.05, -0.2]])
		"clock":
			draw_arc(c, s * 0.8, 0, TAU, 28, col, w, true)
			line.call([[0.0, -0.5], [0.0, 0.0], [0.38, 0.24]])
		"gear":
			draw_arc(c, s * 0.52, 0, TAU, 24, col, w, true)
			for k in 8:
				var v := Vector2.from_angle(k * TAU / 8.0)
				draw_line(c + v * s * 0.56, c + v * s * 0.92, col, w * 1.5, true)
			draw_circle(c, s * 0.16, col, true, -1.0, true)
		"turn":
			draw_arc(c + Vector2(0, 0.25) * s, s * 0.7, PI, TAU * 0.97, 18, col, w, true)
			solid.call([[0.36, 0.1], [1.05, 0.1], [0.7, 0.62]])
			solid.call([[-0.86, 0.25], [-0.54, 0.25], [-0.54, 0.7], [-0.86, 0.7]])
		"speed":
			for k in 3:
				var x := -0.8 + 0.55 * k
				line.call([[x, -0.65], [x + 0.5, 0.0], [x, 0.65]])
		"drop":
			var q := [[0.0, -0.95]]
			for k in 15:
				var v := Vector2(0, 0.28) + Vector2.from_angle(-0.45 + (PI + 0.9) * k / 14.0) * 0.62
				q.append([v.x, v.y])
			solid.call(q)
		"box":
			line.call([[0.0, -0.9], [0.8, -0.45], [0.8, 0.45], [0.0, 0.9], [-0.8, 0.45], [-0.8, -0.45]], true)
			line.call([[-0.8, -0.45], [0.0, 0.0], [0.8, -0.45]])
			line.call([[0.0, 0.0], [0.0, 0.9]])
		"cross":
			solid.call([[-0.27, -0.85], [0.27, -0.85], [0.27, -0.27], [0.85, -0.27], [0.85, 0.27], [0.27, 0.27], [0.27, 0.85], [-0.27, 0.85], [-0.27, 0.27], [-0.85, 0.27], [-0.85, -0.27], [-0.27, -0.27]])
		"jet":
			line.call([[-0.45, -0.85], [0.45, -0.85], [0.3, -0.05], [-0.3, -0.05]], true)
			solid.call([[-0.3, 0.12], [0.3, 0.12], [0.0, 1.0]])
		_:
			line.call([[0.0, -0.95], [0.78, -0.62], [0.72, 0.2], [0.0, 0.95], [-0.72, 0.2], [-0.78, -0.62]], true)
			var fill: int = {"resist_heat": 1, "resist_cold": 2, "resist_energy": 3, "resist_beam": 4, "resist_electric": 3, "resist_explosive": 5}.get(key, 0)
			match fill:
				1: solid.call([[0.0, -0.5], [0.34, 0.1], [0.2, 0.48], [-0.2, 0.48], [-0.34, 0.1]])
				2:
					for k in 3:
						var v := Vector2.from_angle(k * PI / 3.0 + PI / 6.0) * s * 0.44
						draw_line(c - v, c + v, col, w * 0.8, true)
				3: solid.call([[0.1, -0.55], [-0.3, 0.08], [-0.03, 0.08], [-0.1, 0.55], [0.3, -0.1], [0.03, -0.1]])
				4: line.call([[-0.42, 0.3], [0.42, -0.3]])
				5:
					for k in 6:
						var v := Vector2.from_angle(k * TAU / 6.0) * s
						draw_line(c + v * 0.15, c + v * 0.46, col, w * 0.8, true)
				_: solid.call([[0.0, -0.62], [0.0, 0.6], [-0.46, 0.08], [-0.5, -0.42]], 0.6)
