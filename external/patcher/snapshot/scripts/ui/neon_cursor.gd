extends RefCounted
## The game's mouse cursor, in the HUD's look (NeonTheme): an angular pointer, a dark glassy body edged in the theme's
## accent, its tip and a cut notch lit brighter, a soft glow round it. Drawn by code (no art file) at the screen's scale
## (24 px tall at 1080p, never under 20); the cursor everywhere - the title, Talos, the settings, the game (the user,
## 2026-12-14): set at start (Settings._ready), put back by whatever changed it (the knife, a conversation).
## No class name (live reload): `load("res://scripts/ui/neon_cursor.gd").use(true)`.

const SS := 4   # (each pixel sampled 4 x 4: smooth edges)
## The pointer's outline (units of its 24-high design; the tip at 0,0): a long left edge, the right edge in to the waist,
## the tail cut square across - the HUD's chamfered corners.
const SHAPE := [Vector2(0, 0), Vector2(0, 19.5), Vector2(4.6, 15.4), Vector2(8.2, 23.0), Vector2(11.6, 21.4), Vector2(8.1, 14.2), Vector2(14.2, 14.2)]
const NOTCH := [Vector2(2.2, 6.2), Vector2(2.2, 13.6), Vector2(3.6, 12.4), Vector2(3.6, 7.6)]   # (the lit slit along the left edge)
## The text cursor (over text fields): an I-beam in the same look - a stem with chamfered serifs top and bottom, its slit
## lit down the middle; the hot spot at its middle.
const IBEAM := [Vector2(0, 0), Vector2(3.0, 0), Vector2(4.5, 1.2), Vector2(6.0, 0), Vector2(9.0, 0), Vector2(9.0, 2.4),
	Vector2(6.1, 2.4), Vector2(6.1, 21.6), Vector2(9.0, 21.6), Vector2(9.0, 24.0), Vector2(6.0, 24.0), Vector2(4.5, 22.8),
	Vector2(3.0, 24.0), Vector2(0, 24.0), Vector2(0, 21.6), Vector2(2.9, 21.6), Vector2(2.9, 2.4), Vector2(0, 2.4)]
const IBEAM_SLIT := [Vector2(4.1, 5.0), Vector2(4.9, 5.0), Vector2(4.9, 19.0), Vector2(4.1, 19.0)]

static var _cache := {}


## The cursor on (the game's own, at this screen's size - the arrow and the pointing hand over what you click) or off
## (the system's).
static func use(on: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not on:
		Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)
		Input.set_custom_mouse_cursor(null, Input.CURSOR_POINTING_HAND)
		Input.set_custom_mouse_cursor(null, Input.CURSOR_IBEAM)
		return
	var h := clampi(roundi(24.0 * DisplayServer.screen_get_size().y / 1080.0), 20, 64)
	var tex: Texture2D = _cache.get(h)
	if tex == null:
		tex = ImageTexture.create_from_image(image(h))
		_cache[h] = tex
	var pad := float(h) / 24.0 * 3.0
	Input.set_custom_mouse_cursor(tex, Input.CURSOR_ARROW, Vector2(pad, pad))
	Input.set_custom_mouse_cursor(tex, Input.CURSOR_POINTING_HAND, Vector2(pad, pad))
	var beam: Texture2D = _cache.get("ibeam%d" % h)
	if beam == null:
		beam = ImageTexture.create_from_image(image(h, IBEAM, IBEAM_SLIT))
		_cache["ibeam%d" % h] = beam
	var k := float(h) / 24.0
	Input.set_custom_mouse_cursor(beam, Input.CURSOR_IBEAM, (Vector2(4.5, 12.0) * k + Vector2(pad, pad)).round())


## A cursor's picture, `h` px tall (its top left `h/8` in - the glow's room): the pointer, or another outline
## (`outline`, `slit` in the 24-high design's units - the text cursor's).
static func image(h := 24, outline: Array = SHAPE, slit_shape: Array = NOTCH) -> Image:
	var k := float(h) / 24.0
	var pad := 3.0 * k
	var wide := 0.0
	for p: Vector2 in outline:
		wide = maxf(wide, p.x)
	var size := int(ceil(maxf(h, wide * k) + pad * 2.0 + 2.0))
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var shape := PackedVector2Array()
	for p: Vector2 in outline:
		shape.append(p * k + Vector2(pad, pad))
	var notch := PackedVector2Array()
	for p: Vector2 in slit_shape:
		notch.append(p * k + Vector2(pad, pad))
	var edge_w := maxf(1.6 * k, 1.4)
	var accent: Color = NeonTheme.CYAN   # (the theme's accent - orange in the default look)
	var lit: Color = NeonTheme.PINK
	var body: Color = NeonTheme.BG_LIGHT
	for y in size:
		for x in size:
			var cov := 0.0     # (inside the shape)
			var rim := 0.0     # (within the edge's width of its outline, inside)
			var glow := 0.0    # (outside, near: the soft halo)
			var slit := 0.0
			for sy in SS:
				for sx in SS:
					var q := Vector2(x + (sx + 0.5) / SS, y + (sy + 0.5) / SS)
					var d := _edge_dist(q, shape)
					if Geometry2D.is_point_in_polygon(q, shape):
						cov += 1.0
						if d < edge_w:
							rim += 1.0
						if Geometry2D.is_point_in_polygon(q, notch):
							slit += 1.0
					else:
						glow += clampf(1.0 - d / (2.6 * k), 0.0, 1.0)
			var n := float(SS * SS)
			cov /= n
			rim /= n
			glow /= n
			slit /= n
			var c := Color(accent.r, accent.g, accent.b, glow * glow * 0.45)   # (the halo)
			if cov > 0.0:
				# (the body: dark glass, a little lighter towards the tip; the rim the accent, brighter near the tip)
				var t := clampf((y - pad) / float(h), 0.0, 1.0)
				var inside := Color(body.r + 0.05 * (1.0 - t), body.g + 0.03 * (1.0 - t), body.b + 0.01, 0.94)
				var edge := accent.lerp(lit, clampf(1.0 - t * 2.2, 0.0, 1.0))
				var px := inside.lerp(edge, clampf(rim / maxf(cov, 1e-4), 0.0, 1.0))
				px = px.lerp(lit, clampf(slit / maxf(cov, 1e-4), 0.0, 1.0) * 0.85)
				px.a = 1.0
				c = c.blend(Color(px.r, px.g, px.b, cov))
			img.set_pixel(x, y, c)
	return img


## Distance from `q` to the closed outline `poly`.
static func _edge_dist(q: Vector2, poly: PackedVector2Array) -> float:
	var best := INF
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		best = minf(best, q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b)))
	return best
