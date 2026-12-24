class_name HealthGauge
extends Control
## The health panel (top left, in the ship and on foot), after the user's reference picture (external/refs/hud/health.png,
## 2026-12-24): an armoured frame (hud_frames.gd), a window with the automaton's head and shoulders (in the ship: your
## ship), and two rows - the shield, blue, and the health (a ship's hull), orange - each an icon, its name, a bar of
## slanted segments and its number. The lit plate low in the frame's middle is the third: the stamina (a ship's fuel, with
## a mark at what a jump needs), running out from its right. What a hit took stays pale on the bar a moment, then runs
## off; health low - it turns red. Every number out of how much: in its tooltip.
##   var g := HealthGauge.new(); g.which = "ship"; g.read = func(): return [hull, max_hull, shields, max_shields]
##   g.silhouette = the window's picture
## Drawn again only when something in it changed.

const FRAMES := preload("res://scripts/ui/hud_frames.gd")
const PIC := Rect2(20, 152, 2118, 404)   # (the panel's place in the reference picture)
const W := 540.0
const H := 103.0
const LOW := 0.3                      # red under this much health
const RED := Color(1.0, 0.3, 0.2)
const SHIELD := Color(0.3, 0.86, 1.0)
const WORDS := Color(1.0, 0.82, 0.56)
const LOOK := 5                       # (the panel's build: a running game's older one is made over - _build)
const RUN_OFF := 0.55                 # a second: how fast what a hit took runs off the bar

var which := "ship"
## [hull, max hull, shields, max shields] - read a few times a second.
var read: Callable
## The outline's picture, looked at a few times a second (a new ship: its outline).
var shape_source: Callable
## [fuel, max fuel, too little to jump below] - the third bar (none if not given).
var fuel: Callable
var hull_name := "HULL"
## The third bar's name (tooltip) and colours.
var fuel_name := "Fuel"
var fuel_liquid := Color(1.0, 0.62, 0.15)
var fuel_rim := Color(1.0, 0.82, 0.45)
var fuel_low_note := "  (not enough to jump)"
var shield_name := "SHIELDS"
var silhouette: Texture2D:
	set(t):
		silhouette = t
		queue_redraw()

var _ring: ColorRect             # (unused since 2026-12-24, as the next and _shape: the rings it had - kept for live reloading)
var _fuel_ring: ColorRect        # (unused, as _ring)
var _fuel_shown := [-1.0, false]
var _shape: TextureRect
var _vals := [1.0, 1.0, 1.0, 1.0]
var _shown := [-1.0, -1.0]
var _t := 0.0
var _fuel_f := []


func _ready() -> void:
	_build()
	_refresh()


## Its parts, made when missing or of an older look (live code).
func _build() -> void:
	set_meta("look", LOOK)
	for old in [_ring, _fuel_ring, _shape]:
		if old != null and is_instance_valid(old):
			old.queue_free()
	_ring = null
	_fuel_ring = null
	_shape = null
	mouse_filter = MOUSE_FILTER_PASS   # (its tooltip)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var f := get_node_or_null("Frame") as TextureRect
	if f == null:
		f = TextureRect.new()
		f.name = "Frame"
		f.show_behind_parent = true
		f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		f.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(f)
	f.texture = FRAMES.texture(self, "health", LOOK)
	f.material = FRAMES.material()
	_shown = [-1.0, -1.0]
	_fit()


## As wide as there's room for left of the compass (a narrow window: smaller).
func _fit() -> void:
	var vs := get_viewport_rect().size if is_inside_tree() else Vector2(1920, 1080)
	var k := clampf((vs.x * 0.5 - vs.y * 0.3148 - 40.0) / W, 0.55, 1.0) if vs.y > 0.0 else 1.0
	var want := Vector2(W, H) * k
	if custom_minimum_size.is_equal_approx(want) and get_meta("fit", Vector2.ZERO) == size:
		return
	custom_minimum_size = want
	reset_size()
	set_meta("fit", size)
	var s := want.x / PIC.size.x
	var f := get_node_or_null("Frame") as TextureRect
	if f:
		f.position = (FRAMES.HEALTH.position - PIC.position) * s
		f.size = FRAMES.HEALTH.size * s
	queue_redraw()


func _process(delta: float) -> void:
	if int(get_meta("look", 0)) != LOOK:
		_build()
	_run_off(delta)
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.1
	_fit()
	_refresh()


## What the last hits took, pale on the bars, running off to where they stand now.
func _run_off(delta: float) -> void:
	var was: Array = get_meta("was", [0.0, 0.0])
	var moved := false
	for i in 2:
		var now := maxf(float(_shown[i]), 0.0)
		if float(was[i]) > now:
			was[i] = maxf(now, float(was[i]) - RUN_OFF * delta)
			moved = true
		elif float(was[i]) < now:
			was[i] = now
	set_meta("was", was)
	if moved:
		queue_redraw()


## Looked at again now.
func refresh() -> void:
	_refresh()


func _refresh() -> void:
	if shape_source.is_valid():
		var t = shape_source.call()
		if t is Texture2D and t != silhouette:
			silhouette = t
	if read.is_valid():
		_vals = read.call()
	_fuel_f = fuel.call() if fuel.is_valid() else []
	var hk := clampf(float(_vals[0]) / maxf(1.0, float(_vals[1])), 0.0, 1.0)
	var sk := clampf(float(_vals[2]) / float(_vals[3]), 0.0, 1.0) if float(_vals[3]) > 0.0 else 0.0
	# (all that's drawn: the same as last time - nothing to do)
	var now := [which, hull_name, ceili(float(_vals[0])), ceili(float(_vals[1])), ceili(float(_vals[2])), ceili(float(_vals[3])),
		floori(float(_fuel_f[0])) if _fuel_f.size() > 1 else -1, ceili(float(_fuel_f[1])) if _fuel_f.size() > 1 else -1, _fuel_low()]
	if now == get_meta("drawn", []) and float(_shown[0]) >= 0.0:
		return
	set_meta("drawn", now)
	_shown = [hk, sk]
	_retip()
	queue_redraw()


func _fuel_low() -> bool:
	return _fuel_f.size() > 2 and float(_fuel_f[0]) < float(_fuel_f[2])


# --- Drawing (in the reference picture's own pixels, `p` puts them on the panel) ------------------

func p(x: float, y: float) -> Vector2:
	return (Vector2(x, y) - PIC.position) * custom_minimum_size.x / PIC.size.x


func _draw() -> void:
	var hk := maxf(float(_shown[0]), 0.0)
	var sk := maxf(float(_shown[1]), 0.0)
	var was: Array = get_meta("was", [hk, sk])
	var low := hk < LOW
	var hc: Color = RED if low else FRAMES.ORANGE
	var k := custom_minimum_size.x / PIC.size.x
	_portrait(low)
	# The shield: 20 segments; the health: 18 - as the picture's.
	_bar(787.0, 1850.0, 271.0, 319.0, 20, sk, float(was[1]), SHIELD)
	_bar(775.0, 1853.0, 383.0, 437.0, 18, hk, float(was[0]), hc)
	load("res://scripts/world/player/weather_panel.gd").shield(self, p(490, 288), 64.0 * k, WORDS if sk > 0.0 else Color(WORDS, 0.4))
	var c := p(490, 407)
	var a := 32.0 * k
	var b := 11.0 * k
	draw_rect(Rect2(c - Vector2(a, b), Vector2(a, b) * 2.0), hc)
	draw_rect(Rect2(c - Vector2(b, a), Vector2(b, a) * 2.0), hc)
	var fs := 14
	_text(p(537, 288), "SHIELD", fs, WORDS, -1)
	_text(p(537, 407), "HULL" if which == "ship" else "HEALTH", fs, WORDS, -1)
	var ns := maxi(14, roundi(17.0 * custom_minimum_size.x / W))
	_text(p(1955, 295), str(ceili(float(_vals[2]))) if float(_vals[3]) > 0.0 else "-", ns, WORDS, 0)
	_text(p(1955, 408), str(ceili(float(_vals[0]))), ns, RED if low else WORDS, 0)
	_third()


## A text of the panel's, its capitals' middle at `at`'s height (`side` -1: from there on, 0: its middle there).
func _text(at: Vector2, s: String, fs: int, col: Color, side: int) -> void:
	FRAMES.text(self, at + Vector2(0, fs * 0.36), s, fs, col, side)


## The window's picture, cut to its eight sides (warmed to red when the health's low).
func _portrait(low: bool) -> void:
	var hole: PackedVector2Array = FRAMES.points(FRAMES.H_HOLE)
	var pts := PackedVector2Array()
	for v in hole:
		pts.append(p(v.x, v.y))
	draw_colored_polygon(pts, Color(0.2, 0.03, 0.02, 0.6) if low else Color(0.1, 0.045, 0.015, 0.55))
	if silhouette != null:
		var full := Rect2(49, 186, 330, 330) if which != "ship" else Rect2(72, 185, 318, 318)   # (where the picture stands, in the reference's pixels)
		var cut := PackedVector2Array([full.position, Vector2(full.end.x, full.position.y), full.end, Vector2(full.position.x, full.end.y)])
		for q in Geometry2D.intersect_polygons(hole, cut):
			var at := PackedVector2Array()
			var uv := PackedVector2Array()
			for v in q:
				at.append(p(v.x, v.y))
				uv.append((v - full.position) / full.size)
			draw_colored_polygon(at, Color(1.0, 0.55, 0.48) if low else Color.WHITE, uv, silhouette)
	pts.append(pts[0])
	draw_polyline(pts, RED if low else FRAMES.ORANGE, 1.4, true)


## A bar of `n` slanted segments between `x0` (its foot's left) and `x1` (its top's right), lit to `k`, pale from there
## to `was`, its glow behind it.
func _bar(x0: float, x1: float, y0: float, y1: float, n: int, k: float, was: float, col: Color) -> void:
	const LEAN := 40.0
	const GAP := 8.0
	var w := (x1 - LEAN - x0 + GAP) / n
	if k > 0.0:
		var e := x0 + w * n * k - GAP
		for g in [16.0, 9.0, 4.0]:
			_slab(x0 - g, e + g, y0 - g, y1 + g, LEAN, Color(col, 0.09))
	for i in n:
		var a := x0 + i * w
		var on := clampf(k * n - i, 0.0, 1.0)
		var pale := clampf(was * n - i, 0.0, 1.0)
		_slab(a, a + w - GAP, y0, y1, LEAN, Color(col, 0.12))
		if pale > on:
			_slab(a, a + (w - GAP) * pale, y0, y1, LEAN, Color(1.0, 0.9, 0.78, 0.8))
		if on > 0.0:
			_slab(a, a + (w - GAP) * on, y0, y1, LEAN, col, col.darkened(0.14))


func _slab(a: float, b: float, y0: float, y1: float, lean: float, top: Color, foot: Variant = null) -> void:
	var f: Color = top if foot == null else foot
	draw_polygon(PackedVector2Array([p(a + lean, y0), p(b + lean, y0), p(b, y1), p(a, y1)]), PackedColorArray([top, top, f, f]))


## The stamina (the fuel): the lit plate in the frame's middle, as long as there's much of it left.
func _third() -> void:
	if _fuel_f.size() < 2:
		return
	var k := clampf(float(_fuel_f[0]) / maxf(1.0, float(_fuel_f[1])), 0.0, 1.0)
	var col: Color = RED if _fuel_low() else Color(1.0, 0.72, 0.12)
	var h: Array = FRAMES.H_THIRD
	if k > 0.0:
		var top := lerpf(h[0], h[2], k)
		var foot := lerpf(h[6], h[4], k)
		for g in [14.0, 8.0, 3.0]:
			draw_colored_polygon(PackedVector2Array([p(h[0] - g, h[1] - g), p(top + g, h[1] - g), p(foot + g, h[5] + g), p(h[6] - g, h[5] + g)]), Color(col, 0.1))
		draw_colored_polygon(PackedVector2Array([p(h[0], h[1]), p(top, h[1]), p(foot, h[5]), p(h[6], h[5])]), col)
	if _fuel_f.size() > 2 and float(_fuel_f[2]) > 0.0:
		var need := clampf(float(_fuel_f[2]) / maxf(1.0, float(_fuel_f[1])), 0.0, 1.0)
		draw_line(p(lerpf(h[0], h[2], need), h[1] - 7.0), p(lerpf(h[6], h[4], need), h[5] + 5.0), Color(1, 0.95, 0.88), 1.6, true)


## The tooltip: each number by its name.
func _retip() -> void:
	var t := "%s %d / %d    %s %d / %d" % [hull_name.capitalize(), ceili(float(_vals[0])), ceili(float(_vals[1])),
		shield_name.capitalize(), ceili(float(_vals[2])), ceili(float(_vals[3]))]
	if _fuel_f.size() > 1:
		t += "    %s %d / %d%s" % [fuel_name, floori(float(_fuel_f[0])), ceili(float(_fuel_f[1])), fuel_low_note if _fuel_low() else ""]
	tooltip_text = t
