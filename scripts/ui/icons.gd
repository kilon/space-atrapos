class_name Icons
## Small GUI icons (the editors' and menus' button icons, checkboxes, switches, slider grabbers, the
## reset arrow) painted straight into images: filled polygons and stroked lines.
##
## One painter, so one look: every icon is painted at DENSITY pixels a point (a 20-point icon is a
## 40-pixel picture shown 20 points wide - sharp on a 4K screen, where a point is two pixels, and on a
## 1080p one, where its pixels average out exactly), its edges by exact coverage (how much of each
## pixel a shape covers - no steps, no blur), strokes with round ends and round joins, their widths in
## whole pixels (WIDTH_STEP), straight strokes moved the fraction of a pixel that puts their edges on
## the pixels' own, and fills lit from above (SHADE: lighter at a shape's top, darker at its foot).

const DENSITY := 2         # pixels painted per point of an icon
const SHADE_TOP := 0.10    # a fill's top: this much lighter
const SHADE_FOOT := 0.20   # its foot: this much darker
const ARC_FINE := 8.0      # (strokes are outlined at this many times the pixels: their round ends smooth)


## layers: [{"pts": PackedVector2Array, "fill": Color, "stroke": Color,
## "width": float, "closed": bool, "flat": bool}, ...] in icon points; drawn in order
## ("flat": the fill one colour, not lit from above).
static func paint(w: int, h: int, layers: Array, density := DENSITY) -> ImageTexture:
	# Painted once ever: the picture is kept on disk under a hash of what it
	# draws (painting one in script takes a few ms - a screen of icons, half a
	# second - loading it back, a fraction of a millisecond).
	var key := _key(w, h, layers, density)
	if FileAccess.file_exists(key):
		var cached := Image.load_from_file(key)
		if cached != null and cached.get_width() == w * density and cached.get_height() == h * density:
			return _texture(cached, w, h)
	var img := _paint(w, h, layers, density)
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)
	img.save_png(key)
	return _texture(img, w, h)


## The picture as a texture w x h points in size, whatever its pixels (drawn that size by buttons, lists, trees).
static func _texture(img: Image, w: int, h: int) -> ImageTexture:
	var t := ImageTexture.create_from_image(img)
	if img.get_width() != w or img.get_height() != h:
		t.set_size_override(Vector2i(w, h))
	return t


## Where a picture is kept: the painter's version, the density, the size, and a hash of every layer -
## a drawing changed is a new file (the old one left behind, a few hundred bytes).
static func _key(w: int, h: int, layers: Array, density: int) -> String:
	return "%s%d_%d_%d_%d_%d.png" % [CACHE_DIR, VERSION, density, w, h, var_to_str(layers).hash()]


## Paints an icon not yet on disk on a worker thread (the painter only uses
## Images: safe off the main thread), so paint() finds it there later.
static func warm(w: int, h: int, layers: Array, density := DENSITY) -> void:
	if layers.is_empty():
		return
	var key := _key(w, h, layers, density)
	if FileAccess.file_exists(key):
		return
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)
	tasks.append(WorkerThreadPool.add_task(func():
		var img := _paint(w, h, layers, density)
		img.save_png(key + ".tmp")
		DirAccess.rename_absolute(key + ".tmp", key)))   # (whole or not at all: paint() never reads half a file)


## The painting tasks (waited for at exit: Settings).
static var tasks: Array = []

static func wait_all() -> void:
	for t in tasks:
		WorkerThreadPool.wait_for_task_completion(t)
	tasks.clear()


const CACHE_DIR := "user://cache/icons/"
const VERSION := 2   # (raise it if the painter changes how things look)


## A stroke's width as painted: whole pixels (half points at DENSITY 2), a point at least - one set of
## line weights for every icon (1, 1.5, 2, 2.5, 3...).
static func stroke_width(w: float, density := DENSITY) -> float:
	return maxf(1.0, roundf(w * density) / density) if w > 0.0 else 0.0


static func _paint(w: int, h: int, layers: Array, density := DENSITY) -> Image:
	var d := float(density)
	var W := w * density
	var H := h * density
	var stride := W + 2
	var acc := PackedFloat32Array()
	acc.resize(stride * H)
	var n := W * H
	var R := PackedFloat32Array()   # (the picture so far: colours times their alpha)
	var G := PackedFloat32Array()
	var B := PackedFloat32Array()
	var A := PackedFloat32Array()
	R.resize(n)
	G.resize(n)
	B.resize(n)
	A.resize(n)
	for l: Dictionary in layers:
		var pts: PackedVector2Array = l["pts"]
		if pts.size() < 2:
			continue
		var closed: bool = l.get("closed", true)
		var fill: Color = l.get("fill", Color(0, 0, 0, 0))
		var sw := stroke_width(float(l.get("width", 0.0)), density)
		var px := PackedVector2Array()   # (the layer in pixels, its straight strokes on the pixels' edges)
		var off := _snap(pts, closed, sw, d) if sw > 0.0 else Vector2.ZERO
		for q in pts:
			px.append((q + off) * d)
		if closed and fill.a > 0.0 and px.size() >= 3:
			_cover(acc, stride, W, H, [px])
			_blend(acc, stride, W, H, _bounds([px]), fill, not l.get("flat", false), R, G, B, A)
		if sw > 0.0:
			var fine := PackedVector2Array()
			for q in px:
				fine.append(q * ARC_FINE)
			var outline := Geometry2D.offset_polyline(fine, sw * 0.5 * d * ARC_FINE, Geometry2D.JOIN_ROUND,
				Geometry2D.END_JOINED if closed else Geometry2D.END_ROUND)
			var polys := []
			for o: PackedVector2Array in outline:
				var p := PackedVector2Array()
				for q in o:
					p.append(q / ARC_FINE)
				polys.append(p)
			if not polys.is_empty():
				_cover(acc, stride, W, H, polys)
				_blend(acc, stride, W, H, _bounds(polys), l["stroke"], false, R, G, B, A)
	var bytes := PackedByteArray()
	bytes.resize(n * 4)
	for i in n:
		var a := A[i]
		if a > 0.0:
			var k := 255.0 / a
			bytes[i * 4] = clampi(roundi(R[i] * k), 0, 255)
			bytes[i * 4 + 1] = clampi(roundi(G[i] * k), 0, 255)
			bytes[i * 4 + 2] = clampi(roundi(B[i] * k), 0, 255)
			bytes[i * 4 + 3] = clampi(roundi(a * 255.0), 0, 255)
	return Image.create_from_data(W, H, false, Image.FORMAT_RGBA8, bytes)


## How far to move a stroked layer (under half a pixel) so its upright and level strokes' edges fall on
## the pixels' edges: sharp lines, not two half-lit rows.
static func _snap(pts: PackedVector2Array, closed: bool, sw: float, d: float) -> Vector2:
	var off := Vector2.ZERO
	var got_x := false
	var got_y := false
	var n := pts.size() if closed else pts.size() - 1
	for i in n:
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		if not got_x and absf(a.x - b.x) < 0.001 and absf(a.y - b.y) > 0.5:
			var e := (a.x - sw * 0.5) * d
			off.x = (roundf(e) - e) / d
			got_x = true
		if not got_y and absf(a.y - b.y) < 0.001 and absf(a.x - b.x) > 0.5:
			var e := (a.y - sw * 0.5) * d
			off.y = (roundf(e) - e) / d
			got_y = true
		if got_x and got_y:
			break
	return off


static func _bounds(polys: Array) -> Rect2:
	var r := Rect2()
	var first := true
	for p: PackedVector2Array in polys:
		for q in p:
			if first:
				r = Rect2(q, Vector2.ZERO)
				first = false
			else:
				r = r.expand(q)
	return r


## Adds the polygons' coverage to `acc` as differences along each row (a running sum along a row gives
## how much of each pixel they cover): exact areas, an edge at a time. Holes (polygons wound the other
## way - a stroke's inside) take away.
static func _cover(acc: PackedFloat32Array, stride: int, W: int, H: int, polys: Array) -> void:
	var fw := float(W)
	for p: PackedVector2Array in polys:
		var n := p.size()
		for i in n:
			var a := p[i]
			var b := p[(i + 1) % n]
			if absf(a.y - b.y) < 1e-6:
				continue
			if a.x >= 0.0 and a.x <= fw and b.x >= 0.0 and b.x <= fw:
				_edge(acc, stride, H, a, b)
				continue
			# (partly off the sides: cut where it crosses them - what's outside counts at the side itself)
			var ts := [0.0, 1.0]
			for side in [0.0, fw]:
				if (a.x - side) * (b.x - side) < 0.0:
					ts.append((side - a.x) / (b.x - a.x))
			ts.sort()
			for k in ts.size() - 1:
				var q0 := a.lerp(b, ts[k])
				var q1 := a.lerp(b, ts[k + 1])
				var mid := (q0.x + q1.x) * 0.5
				if mid < 0.0:
					q0.x = 0.0
					q1.x = 0.0
				elif mid > fw:
					q0.x = fw
					q1.x = fw
				else:
					q0.x = clampf(q0.x, 0.0, fw)
					q1.x = clampf(q1.x, 0.0, fw)
				_edge(acc, stride, H, q0, q1)


static func _edge(acc: PackedFloat32Array, stride: int, H: int, a: Vector2, b: Vector2) -> void:
	var dir := 1.0
	if a.y > b.y:
		dir = -1.0
		var t := a
		a = b
		b = t
	if b.y <= 0.0 or a.y >= float(H) or b.y - a.y < 1e-6:
		return
	var dxdy := (b.x - a.x) / (b.y - a.y)
	var x := a.x
	if a.y < 0.0:
		x -= a.y * dxdy
	var y0 := maxi(0, floori(a.y))
	var y1 := mini(H, ceili(b.y))
	for y in range(y0, y1):
		var row := y * stride
		var dy := minf(y + 1.0, b.y) - maxf(float(y), a.y)
		var xn := x + dxdy * dy
		var dd := dy * dir
		var x0 := minf(x, xn)
		var x1 := maxf(x, xn)
		var x0f := floorf(x0)
		var x0i := int(x0f)
		var x1c := ceilf(x1)
		var x1i := int(x1c)
		if x1i <= x0i + 1:
			var xmf := 0.5 * (x + xn) - x0f
			acc[row + x0i] += dd - dd * xmf
			acc[row + x0i + 1] += dd * xmf
		else:
			var s := 1.0 / (x1 - x0)
			var f0 := x0 - x0f
			var a0 := 0.5 * s * (1.0 - f0) * (1.0 - f0)
			var f1 := x1 - x1c + 1.0
			var am := 0.5 * s * f1 * f1
			acc[row + x0i] += dd * a0
			if x1i == x0i + 2:
				acc[row + x0i + 1] += dd * (1.0 - a0 - am)
			else:
				var a1 := s * (1.5 - f0)
				acc[row + x0i + 1] += dd * (a1 - a0)
				for xi in range(x0i + 2, x1i - 1):
					acc[row + xi] += dd * s
				var a2 := a1 + (x1i - x0i - 3) * s
				acc[row + x1i - 1] += dd * (1.0 - a2 - am)
			acc[row + x1i] += dd * am
		x = xn


## Lays `col` over the picture where `acc` says, and clears `acc`. `lit`: lighter at the shape's top,
## darker at its foot.
static func _blend(acc: PackedFloat32Array, stride: int, W: int, H: int, box: Rect2, col: Color, lit: bool,
		R: PackedFloat32Array, G: PackedFloat32Array, B: PackedFloat32Array, A: PackedFloat32Array) -> void:
	var y0 := clampi(floori(box.position.y), 0, H)
	var y1 := clampi(ceili(box.end.y) + 1, 0, H)
	var x0 := clampi(floori(box.position.x) - 1, 0, W)
	var x1 := clampi(ceili(box.end.x) + 2, 0, W + 2)
	var span := maxf(box.size.y, 1.0)
	for y in range(y0, y1):
		var c := col
		if lit:
			var t := clampf((y + 0.5 - box.position.y) / span, 0.0, 1.0)
			c = col.lightened(SHADE_TOP * (1.0 - t * 2.0)) if t < 0.5 else col.darkened(SHADE_FOOT * (t * 2.0 - 1.0))
			c.a = col.a
		var row := y * stride
		var o := y * W
		var sum := 0.0
		for x in range(x0, x1):
			var i := row + x
			var v := acc[i]
			if v != 0.0:
				sum += v
				acc[i] = 0.0
			if x >= W:
				continue
			var k := minf(absf(sum), 1.0) * c.a
			if k > 0.003:
				var j := o + x
				var inv := 1.0 - k
				R[j] = c.r * k + R[j] * inv
				G[j] = c.g * k + G[j] * inv
				B[j] = c.b * k + B[j] * inv
				A[j] = k + A[j] * inv


# --- The painter as it was (version 1): kept for the one picture that must stay as it is - Cyclops's eye
# (EditorIcons "eye": the emblem at the head of Cyclops's panel) - four samples a pixel each way.

const SS_V1 := 4

static func paint_v1(w: int, h: int, layers: Array) -> ImageTexture:
	var key := "%s1_%d_%d_%d.png" % [CACHE_DIR, w, h, var_to_str(layers).hash()]
	if FileAccess.file_exists(key):
		var cached := Image.load_from_file(key)
		if cached != null and cached.get_width() == w and cached.get_height() == h:
			return ImageTexture.create_from_image(cached)
	var img := _paint_v1(w, h, layers)
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)
	img.save_png(key)
	return ImageTexture.create_from_image(img)


static func _paint_v1(w: int, h: int, layers: Array) -> Image:
	var big := Image.create_empty(w * SS_V1, h * SS_V1, false, Image.FORMAT_RGBA8)
	var boxes := []
	for l in layers:
		var pts: PackedVector2Array = l["pts"]
		var r := Rect2(pts[0], Vector2.ZERO) if not pts.is_empty() else Rect2()
		for q in pts:
			r = r.expand(q)
		boxes.append(r.grow(float(l.get("width", 0.0)) * 0.5 + 0.5))
	for y in h * SS_V1:
		for x in w * SS_V1:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / SS_V1
			var c := Color(0, 0, 0, 0)
			for li in layers.size():
				if not (boxes[li] as Rect2).has_point(p):
					continue
				var l: Dictionary = layers[li]
				var pts: PackedVector2Array = l["pts"]
				var closed: bool = l.get("closed", true)
				var fill: Color = l.get("fill", Color(0, 0, 0, 0))
				if closed and fill.a > 0.0 and Geometry2D.is_point_in_polygon(p, pts):
					c = c.blend(fill)
				var sw: float = l.get("width", 0.0)
				if sw > 0.0:
					var n := pts.size() if closed else pts.size() - 1
					for i in n:
						var q := Geometry2D.get_closest_point_to_segment(p, pts[i], pts[(i + 1) % pts.size()])
						if p.distance_to(q) <= sw * 0.5:
							c = c.blend(l["stroke"])
							break
			big.set_pixel(x, y, c)
	big.resize(w, h, Image.INTERPOLATE_CUBIC)
	return big


static func poly(pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(Vector2(p[0], p[1]))
	return out


static func arc(c: Vector2, r: float, a0: float, a1: float, n := 24) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n + 1:
		out.append(c + Vector2.from_angle(lerpf(a0, a1, float(i) / n)) * r)
	return out
