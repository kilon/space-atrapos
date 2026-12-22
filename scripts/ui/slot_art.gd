extends RefCounted
## A slot's box - the toolbar's, the inventory's, the loadout's: smoked glass with the panels' two cut corners (NeonBox),
## lit from above, bracket marks on its square corners, a socket's hairline inside; its states "empty", "normal", "hover",
## "active" (lit amber from below, a bar along its foot). Painted once (Icons: a texture a state, kept on disk), so a page
## of a hundred slots draws in one batch. No class_name (loaded by path: hot-reloaded).

const S := 72              # points: painted at Icons.DENSITY pixels each
const LOOK := 2            # (raised when layers() changes: a running game paints them again)
static var _tex := {}      # state -> texture (the theme's colour in the key)


static func draw(ci: CanvasItem, r: Rect2, state := "normal", tint := Color(0, 0, 0, 0)) -> void:
	var col: Color = tint if tint.a > 0.0 else NeonTheme.CYAN
	if state == "active":   # (its glow, outside the box)
		for k in 3:
			ci.draw_rect(r.grow(2.0 + k * 2.0), Color(col, 0.2 - k * 0.055), false, 2.0)
	ci.draw_texture_rect(texture(state, col), r, false)


static func texture(state: String, col: Color) -> Texture2D:
	var key := "%d|%s|%s" % [LOOK, state, col.to_html()]
	if not _tex.has(key):
		_tex[key] = Icons.paint(S, S, layers(state, col))
	return _tex[key]


static func _shape(m: float, c: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(m + c, m), Vector2(S - m, m), Vector2(S - m, S - m - c), Vector2(S - m - c, S - m), Vector2(m, S - m), Vector2(m, m + c)])


static func layers(state: String, col: Color) -> Array:
	var bg := NeonTheme.BG
	var fill := Color(bg.lerp(col, 0.05), 0.86)
	var edge := Color(col, 0.55)
	var mark := Color(col, 0.8)
	match state:
		"empty":
			fill = Color(bg, 0.7)
			edge = Color(col, 0.26)
			mark = Color(col, 0.34)
		"hover":
			fill = Color(bg.lerp(col, 0.17), 0.93)
			edge = NeonTheme.PINK
			mark = NeonTheme.PINK
		"active":
			fill = Color(bg.lerp(col, 0.24), 0.95)
			edge = col
			mark = NeonTheme.PINK
	var out := [{"pts": _shape(1.0, 9.0), "fill": fill, "stroke": edge, "width": 1.5 if state != "active" else 2.0}]
	if state != "empty":   # (the socket: a hairline inside, broken at the middle of each side)
		var a := 6.0
		var b := S - 6.0
		var g := 9.0
		for q in [[[a + 6, a], [S * 0.5 - g, a]], [[S * 0.5 + g, a], [b, a], [b, S * 0.5 - g]], [[b, S * 0.5 + g], [b, b - 6], [b - 6, b], [S * 0.5 + g, b]], [[S * 0.5 - g, b], [a, b], [a, S * 0.5 + g]], [[a, S * 0.5 - g], [a, a + 6], [a + 6, a]]]:
			out.append({"pts": Icons.poly(q), "closed": false, "stroke": Color(col, 0.17), "width": 1.0})
	for q in [[[S - 11, 1.5], [S - 1.5, 1.5], [S - 1.5, 11]], [[11, S - 1.5], [1.5, S - 1.5], [1.5, S - 11]]]:   # (the square corners' brackets)
		out.append({"pts": Icons.poly(q), "closed": false, "stroke": mark, "width": 2.5})
	if state == "active":
		out.append({"pts": Icons.poly([[12, S - 5], [S - 14, S - 5]]), "closed": false, "stroke": NeonTheme.PINK, "width": 3.0})
	return out
