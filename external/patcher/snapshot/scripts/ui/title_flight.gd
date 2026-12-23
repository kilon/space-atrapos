extends Node3D
## The title screen's flight: a real 3D land under its sky (synthwave.gd's, drawn as the 3D's background) - a neon grid that
## rises into mountains either side of a winding valley, cities along it - flown over for ever: new mountains and cities
## rise over the horizon, come near and pass. And the word ATRAPOS in solid letters, each turning slowly.
## The camera stays at the middle; the land slides under it (title_land.gdshader makes its heights: nothing built as you
## fly), the cities (made on a worker, one at a time) come towards it. No class name: loaded by path.

const LAND := preload("res://shaders/title_land.gdshader")
const CITY := preload("res://shaders/title_city.gdshader")
const LETTERS := preload("res://shaders/title_letters.gdshader")

const CELL := 14.0            # (m: the land's cells - title_land.gdshader's)
const PERIOD := 4096.0        # (cells till it comes round again: 57 km, 40 minutes' flight)
const ACROSS := 150           # cells either way in all
const AHEAD := 84             # cells
const SPEED := 24.0           # m/s
const HIGH := 11.0            # the camera over the valley, m
const BEND := 0.00012         # the land's curve down with the distance
const FOV := 60.0
const HORIZON := 0.66         # (down the screen: the sky's)
const CITY_EVERY := 330.0     # m from one city to the next
const CITY_LONG := 170.0
const CITIES := 5
const LETTER_AT := 14.0       # the letters' distance, m
const TURN := 18.0            # s a letter's turn
const LINGER := 0.93          # (how much it slows facing you)
const THICK := 0.26           # a letter's depth, of its height
const BEVEL := 0.030          # its bevel, of its height

var _cam: Camera3D
var _land: ShaderMaterial
var _city_mat: ShaderMaterial
var _run := 300.0             # m flown
var _t := 0.0
var _cities := {}             # number -> MeshInstance3D
var _task := -1
var _made := {}               # (the worker's: {"i", "arrays"})
var _letters: Array = []      # [MeshInstance3D, its middle in the word (px, of its size), its height]
var _placed := Rect2()


func _ready() -> void:
	_run += randf() * 20000.0   # (another stretch of it every time)
	_cam = Camera3D.new()
	_cam.fov = FOV
	_cam.near = 0.5
	_cam.far = 1500.0
	add_child(_cam)
	_cam.position.y = HIGH
	_cam.current = true
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS   # (the sky: the canvas under the menu)
	env.background_canvas_max_layer = -1
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_land = ShaderMaterial.new()
	_land.shader = LAND
	_land.set_shader_parameter("bend", BEND)
	var ground := MeshInstance3D.new()
	ground.mesh = _grid()
	ground.material_override = _land
	ground.custom_aabb = AABB(Vector3(-3000, -400, -3000), Vector3(6000, 800, 6000))
	add_child(ground)
	_city_mat = ShaderMaterial.new()
	_city_mat.shader = CITY
	_city_mat.set_shader_parameter("bend", BEND)
	var sky: CanvasItem = get_meta("sky")
	(sky.material as ShaderMaterial).set_shader_parameter("flight", 1.0)
	_word()
	_process(0.0)


## The valley's middle (m) at `z` m flown - the shader's way().
static func way(z: float) -> float:
	var a := z / CELL / PERIOD * TAU
	return 60.0 * sin(a * 32.0) + 34.0 * sin(a * 75.0 + 1.0)


func _process(delta: float) -> void:
	_t += delta
	_run += SPEED * minf(delta, 0.1)
	# Along the valley, looking a little into its bends; a slow drift of its own.
	var x := way(_run) + 9.0 * sin(_t * 0.13)
	var bend := (way(_run + 140.0) - way(_run)) / 140.0
	var yaw := clampf(-bend * 0.22, -0.13, 0.13)
	_cam.position = Vector3(x, HIGH + 1.6 * sin(_t * 0.21), 0.0)
	var level := atan((HORIZON - 0.5) * 2.0 * tan(deg_to_rad(FOV) * 0.5)) - atan(2.0 * sqrt(_cam.position.y * BEND))
	_cam.rotation = Vector3(level, yaw, 0.0)
	var pan := tan(yaw) / (2.0 * tan(deg_to_rad(FOV) * 0.5))
	var sky: CanvasItem = get_meta("sky")
	if is_instance_valid(sky):
		(sky.material as ShaderMaterial).set_shader_parameter("pan", pan)
	var cells := floorf(_run / CELL)
	_land.set_shader_parameter("run_cells", fposmod(cells, PERIOD))
	_land.set_shader_parameter("run_part", _run - cells * CELL)
	_land.set_shader_parameter("side_cells", roundf(x / CELL))
	_fly_cities()
	_turn_letters()


# --- The land ------------------------------------------------------------------------

## A flat grid of cells, three behind the camera (its heights: the shader's).
static func _grid() -> ArrayMesh:
	var v := PackedVector3Array()
	var ix := PackedInt32Array()
	var w := ACROSS + 1
	for r in AHEAD + 4:
		for c in w:
			v.append(Vector3((c - ACROSS / 2) * CELL, 0.0, (3 - r) * CELL))
	for r in AHEAD + 3:
		for c in ACROSS:
			var a := r * w + c
			ix.append_array([a, a + w, a + 1, a + 1, a + w, a + w + 1])   # (cut across the way the shader draws it)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


# --- The cities ----------------------------------------------------------------------

func _fly_cities() -> void:
	var first := int(ceilf((_run - CITY_LONG) / CITY_EVERY))
	for i: int in _cities.keys():
		var n: MeshInstance3D = _cities[i]
		if i < first:   # (passed)
			n.queue_free()
			_cities.erase(i)
		else:
			n.position.z = _run - i * CITY_EVERY
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _made["arrays"])
		var n := MeshInstance3D.new()
		n.mesh = m
		n.material_override = _city_mat
		n.extra_cull_margin = 400.0   # (the shader's bend)
		n.position.z = _run - int(_made["i"]) * CITY_EVERY
		add_child(n)
		_cities[int(_made["i"])] = n
		return
	for i in range(first, first + CITIES):
		if not _cities.has(i):
			_task = WorkerThreadPool.add_task(func(): _made = {"i": i, "arrays": city(i)}, false, "title city")
			return


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## City number `i`: its blocks on one side of the valley (a smaller quarter over the way), stepped houses with columns and
## horns on their roofs, round towers under domes - lower to its edges. Its own z 0 at its near end, x the world's.
static func city(i: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("title city %d" % i)
	var o := Out.new()
	var side := 1.0 if i % 2 == 0 else -1.0
	for half in 2:
		var sd := side if half == 0 else -side
		var rows := 6 if half == 0 else 3
		var from := 0.0 if half == 0 else rng.randf_range(10.0, 60.0)
		for r in rows:
			var z := from + 14.0 + r * 25.0
			var mid := way(i * CITY_EVERY + z)
			for k in 3 if half == 0 else 2:
				if rng.randf() < 0.12:
					continue
				var s := 47.0 + k * 25.0 + rng.randf_range(-3.0, 3.0)
				var heart := 1.0 - absf(r - (rows - 1) * 0.5) / rows   # (tallest in its middle)
				var tall := (9.0 + rng.randf() * 13.0 + (rng.randf_range(8.0, 24.0) if rng.randf() < 0.4 else 0.0)) * lerpf(0.55, 1.2, heart) * (1.0 if half == 0 else 0.7) * lerpf(0.6, 1.15, k * 0.5)   # (low by the way, tall behind)
				var at := Vector3(mid + sd * s, -1.0, -z + rng.randf_range(-3.0, 3.0))
				if rng.randf() < 0.26:
					_tower(o, rng, at, tall * 1.25)
				else:
					_house(o, rng, at, tall)
	return o.arrays()


static func _house(o: Out, rng: RandomNumberGenerator, at: Vector3, tall: float) -> void:
	var w := rng.randf_range(14.0, 21.0)
	var d := rng.randf_range(14.0, 20.0)
	var y := at.y
	var steps := 1 + int(tall > 11.0) + int(tall > 22.0)
	var id := rng.randf()
	for s in steps:
		var h := tall / steps * (1.15 if s == 0 else 0.92)
		o.box(Vector3(at.x, y, at.z), Vector3(w, h, d), id, 1.0)
		o.box(Vector3(at.x, y + h, at.z), Vector3(w + 1.2, 0.7, d + 1.2), id, 0.0)   # (its cornice)
		y += h + 0.7
		if s < steps - 1:
			w *= rng.randf_range(0.62, 0.8)
			d *= rng.randf_range(0.62, 0.8)
	if rng.randf() < 0.45:   # (a loggia: columns under a roof)
		for cx in [-1.0, -0.33, 0.33, 1.0]:
			for cz in [-1.0, 1.0]:
				o.round_(Vector3(at.x + cx * (w * 0.5 - 1.0), y, at.z + cz * (d * 0.5 - 1.0)), [[0.42, 0.0], [0.62, 3.4]], 6, id, 0.0, 0.25)
		o.box(Vector3(at.x, y + 3.4, at.z), Vector3(w, 0.8, d), id, 0.0)
		y += 4.2
	if rng.randf() < 0.6:
		_horns(o, Vector3(at.x, y, at.z), minf(w, 11.0) * 0.5, id)
	elif rng.randf() < 0.5:
		o.dome(Vector3(at.x, y, at.z), minf(w, d) * 0.36, id)


static func _tower(o: Out, rng: RandomNumberGenerator, at: Vector3, tall: float) -> void:
	var r := rng.randf_range(4.2, 7.0)
	var id := rng.randf()
	o.round_(at, [[r * 1.18, 0.0], [r, tall * 0.12], [r * 0.9, tall]], 14, id, 1.0, 0.0)
	o.round_(at + Vector3.UP * tall, [[r * 0.9, 0.0], [r * 1.22, 1.2], [r * 1.22, 2.0], [r * 0.95, 2.1]], 14, id, 0.0, 0.12)
	o.dome(at + Vector3.UP * (tall + 2.0), r * 0.95, id)


## The horns of consecration on a roof: two curved points.
static func _horns(o: Out, at: Vector3, w: float, id: float) -> void:
	o.box(at, Vector3(w * 1.5, 0.7, 1.5), id, 0.0)
	for s in [-1.0, 1.0]:
		var a := at + Vector3(s * w * 0.45, 0.7, 0.0)
		for k in 3:   # (three lengths of it, leaning out and in again)
			var t0 := k / 3.0
			var t1 := (k + 1) / 3.0
			var p0 := a + Vector3(s * w * 0.28 * sin(t0 * 2.2), w * 0.75 * t0, 0)
			var p1 := a + Vector3(s * w * 0.28 * sin(t1 * 2.2), w * 0.75 * t1, 0)
			o.prism(p0, p1, lerpf(0.75, 0.12, t0), lerpf(0.75, 0.12, t1), id)


## A mesh being gathered (title_city.gdshader's UV, UV2, colour).
class Out:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, size: Vector2, tint: Color, edges := true, u0 := 0.0) -> void:
		# (a its lower left seen from outside, then up the way round: b lower right, c upper right, d upper left)
		var p := [a, c, b, a, d, c]
		var u := [Vector2(u0, 0), Vector2(u0 + size.x, size.y), Vector2(u0 + size.x, 0), Vector2(u0, 0), Vector2(u0, size.y), Vector2(u0 + size.x, size.y)]
		for i in 6:
			v.append(p[i])
			uv.append(u[i])
			uv2.append(size if edges else Vector2.ZERO)
			col.append(tint)

	## A box standing at `at` (its foot's middle).
	func box(at: Vector3, s: Vector3, id: float, windows: float) -> void:
		var x := s.x * 0.5
		var z := s.z * 0.5
		var t := Color(id, windows, 0.0)
		var p := func(a: float, h: float, b: float) -> Vector3: return at + Vector3(a, h, b)
		quad(p.call(-x, 0, z), p.call(x, 0, z), p.call(x, s.y, z), p.call(-x, s.y, z), Vector2(s.x, s.y), t)
		quad(p.call(x, 0, -z), p.call(-x, 0, -z), p.call(-x, s.y, -z), p.call(x, s.y, -z), Vector2(s.x, s.y), t)
		quad(p.call(x, 0, z), p.call(x, 0, -z), p.call(x, s.y, -z), p.call(x, s.y, z), Vector2(s.z, s.y), t)
		quad(p.call(-x, 0, -z), p.call(-x, 0, z), p.call(-x, s.y, z), p.call(-x, s.y, -z), Vector2(s.z, s.y), t)
		quad(p.call(-x, s.y, z), p.call(x, s.y, z), p.call(x, s.y, -z), p.call(-x, s.y, -z), Vector2(s.x, s.z), Color(id, 0.0, 0.0))

	## Something round standing at `at`: rings of [radius, height], `n` sides.
	func round_(at: Vector3, rings: Array, n: int, id: float, windows: float, glow: float) -> void:
		for r in rings.size() - 1:
			var r0: float = rings[r][0]
			var r1: float = rings[r + 1][0]
			var y0: float = rings[r][1]
			var y1: float = rings[r + 1][1]
			for k in n:
				var a := TAU * k / n
				var b := TAU * (k + 1) / n
				var d0 := Vector3(sin(a), 0, cos(a))
				var d1 := Vector3(sin(b), 0, cos(b))
				var w := TAU * maxf(r0, r1) / n
				quad(at + d0 * r0 + Vector3.UP * y0, at + d1 * r0 + Vector3.UP * y0, at + d1 * r1 + Vector3.UP * y1, at + d0 * r1 + Vector3.UP * y1,
					Vector2(w, y1 - y0), Color(id, windows, glow), false, w * k)

	func dome(at: Vector3, r: float, id: float) -> void:
		var rings: Array = []
		for k in 6:
			var a := PI * 0.5 * k / 5.0
			rings.append([maxf(r * cos(a), 0.05), r * sin(a) * 0.9])
		round_(at, rings, 14, fposmod(id + 0.4, 1.0), 0.0, 0.16)
		prism(at + Vector3.UP * r * 0.85, at + Vector3.UP * r * 1.7, 0.22, 0.04, id, 1.0)   # (its spire, lit)

	func prism(p0: Vector3, p1: Vector3, w0: float, w1: float, id: float, glow := 0.3) -> void:
		var c := [Vector3(-1, 0, 1), Vector3(1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]
		for k in 4:
			var a: Vector3 = c[k]
			var b: Vector3 = c[(k + 1) % 4]
			quad(p0 + a * w0, p0 + b * w0, p1 + b * w1, p1 + a * w1, Vector2(w0 * 2.0, p0.distance_to(p1)), Color(id, 0.0, glow), false)

	func arrays() -> Array:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = uv2
		a[Mesh.ARRAY_COLOR] = col
		return a


# --- The word ------------------------------------------------------------------------

## ATRAPOS in solid letters, where the flat word stood (retro_title.gd leaves its place).
func _word() -> void:
	var title: Control = get_meta("title")
	var f := NeonTheme.title_font()
	var word: String = title.main_text
	var big: float = title.big_size
	var mat := ShaderMaterial.new()
	mat.shader = LETTERS
	var made := {}
	var x := 0.0
	for i in word.length():
		var adv := f.get_string_size(word.substr(0, i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, int(big)).x
		if not made.has(word[i]):
			made[word[i]] = letter(f, word.unicode_at(i))
		var L: Dictionary = made[word[i]]
		if L.is_empty():
			return   # (no outlines: the flat word stays)
		var n := MeshInstance3D.new()
		n.mesh = L["mesh"]
		n.material_override = mat
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cam.add_child(n)
		var mid: Vector2 = L["mid"]
		_letters.append([n, Vector2(x + mid.x * big, -mid.y * big)])
		x = adv
	title.set_meta("solid", true)


func _turn_letters() -> void:
	var title: Control = get_meta("title")
	if not is_instance_valid(title):
		return
	var on := title.is_visible_in_tree()
	var hgt := maxf(get_viewport().get_visible_rect().size.y, 1.0)
	var m := 2.0 * LETTER_AT * tan(deg_to_rad(FOV) * 0.5) / hgt   # (m a pixel there)
	var base: Vector2 = title.get_global_transform_with_canvas() * title._main_pos()
	var k := title.get_global_transform_with_canvas().get_scale().y
	var mid := get_viewport().get_visible_rect().size * 0.5
	for i in _letters.size():
		var n: MeshInstance3D = _letters[i][0]
		n.visible = on
		if not on:
			continue
		var p: Vector2 = base + (_letters[i][1] as Vector2) * k - mid
		var a := _t * TAU / TURN - i * 0.3   # (each a little after the one before it)
		a -= LINGER * sin(a)                 # (slow while it faces you, quicker round its back)
		n.transform = Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * float(title.big_size) * k * m),
			Vector3(p.x * m, -p.y * m + 0.05 * sin(_t * 0.8 + i * 0.9), -LETTER_AT))


## The glyph of `ch` as a solid: {"mesh", "mid"} in units of the font's size, its middle at 0 - a front and a back, bevels, sides.
static func letter(f: Font, ch: int) -> Dictionary:
	var ts := TextServerManager.get_primary_interface()
	var rid: RID = f.get_rids()[0]
	const S := 256
	var g := ts.font_get_glyph_index(rid, S, ch, 0)
	var con: Dictionary = ts.font_get_glyph_contours(rid, S, g)
	var loops := _loops(con)
	if loops.is_empty():
		return {}
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for L: PackedVector2Array in loops:
		for p in L:
			lo = lo.min(p)
			hi = hi.max(p)
	var mid := (lo + hi) * 0.5
	var tall := hi.y - lo.y
	var big := 0
	for i in loops.size():
		if absf(_area(loops[i])) > absf(_area(loops[big])):
			big = i
	var o := Solid.new()
	o.tall = tall
	var z := tall * THICK * 0.5
	var b := tall * BEVEL
	var inner: Array = []
	for i in loops.size():
		var L: PackedVector2Array = loops[i]
		if _area(L) < 0.0:
			L.reverse()
		# (its bevel's inner line - the outline drawn in, a hole's drawn out: Clipper's, so no short edge of it crosses another)
		var off := Geometry2D.offset_polygon(L, -b if i == big else b, Geometry2D.JOIN_MITER)
		if off.is_empty():
			return {}
		var I: PackedVector2Array = off[0]
		for q: PackedVector2Array in off:
			if absf(_area(q)) > absf(_area(I)):
				I = q
		if _area(I) < 0.0:
			I.reverse()
		for k in L.size():
			L[k] -= mid
		for k in I.size():
			I[k] -= mid
		inner.append(I)
		var out := 1.0 if i == big else -1.0   # (a hole's walls look into it)
		var N := L.size()
		for k in N:
			var a := L[k]
			var c := L[(k + 1) % N]
			var n := _way_out(a, c) * out
			var n0 := _soft(_way_out(L[(k + N - 1) % N], a) * out, n)
			var n1 := _soft(_way_out(c, L[(k + 2) % N]) * out, n)
			o.tri(Vector3(a.x, a.y, b - z), Vector3(a.x, a.y, z - b), Vector3(c.x, c.y, z - b), n0, n0, n1, 0.0)
			o.tri(Vector3(a.x, a.y, b - z), Vector3(c.x, c.y, z - b), Vector3(c.x, c.y, b - z), n0, n1, n1, 0.0)
		o.stitch(L, I, z - b, z, out)
	var face := PackedVector2Array()
	var tri := PackedInt32Array()
	for gap: float in [0.02, -0.02, 0.1, -0.1]:   # (the cut's two lips: which way they part depends on the corners it joins)
		face = _bridged(inner, big, gap)
		tri = Geometry2D.triangulate_polygon(face)
		if not tri.is_empty():
			break
	if tri.is_empty():
		return {}
	for t in range(0, tri.size(), 3):
		for s in [-1.0, 1.0]:
			var p := []
			for k in 3:
				p.append(Vector3(face[tri[t + k]].x, face[tri[t + k]].y, z * s))
			var up := Vector3(0, 0, s)
			o.tri(p[0], p[1], p[2], up, up, up, 1.0)
	for k in o.v.size():
		o.v[k] /= float(S)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = o.v
	arr[Mesh.ARRAY_NORMAL] = o.n
	arr[Mesh.ARRAY_TEX_UV] = o.uv
	arr[Mesh.ARRAY_COLOR] = o.c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return {"mesh": m, "mid": mid / float(S)}


## A letter being gathered (title_letters.gdshader's UV and colour).
class Solid:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var tall := 1.0

	## A triangle, wound to look the way its normals do.
	func tri(p0: Vector3, p1: Vector3, p2: Vector3, n0: Vector3, n1: Vector3, n2: Vector3, tone: float) -> void:
		var P := [p0, p1, p2]
		var M := [n0, n1, n2]
		if (p1 - p0).cross(p2 - p0).dot(n0 + n1 + n2) > 0.0:   # (Godot's fronts: clockwise)
			P = [p0, p2, p1]
			M = [n0, n2, n1]
		for k in 3:
			v.append(P[k])
			n.append((M[k] as Vector3).normalized())
			uv.append(Vector2(0.0, (P[k].y + tall * 0.5) / tall))
			c.append(Color(tone, 0, 0))

	## The bevels, front and back: the outline `L` at `z0` joined to its inner line `I` at `z1`, going round both together.
	func stitch(L: PackedVector2Array, I: PackedVector2Array, z0: float, z1: float, out: float) -> void:
		var j0 := 0
		for k in I.size():
			if I[k].distance_squared_to(L[0]) < I[j0].distance_squared_to(L[0]):
				j0 = k
		var a := 0
		var b := 0
		while a < L.size() or b < I.size():
			var p := L[a % L.size()]
			var q := I[(j0 + b) % I.size()]
			var p2 := L[(a + 1) % L.size()]
			var q2 := I[(j0 + b + 1) % I.size()]
			var on_l := b >= I.size() or (a < L.size() and p2.distance_squared_to(q) <= q2.distance_squared_to(p))
			var r := p2 if on_l else q2
			var way := (p2 - p) if on_l else (q2 - q)
			var flat := Vector2(way.y, -way.x).normalized() * out
			for s: float in [-1.0, 1.0]:
				var nm := Vector3(flat.x, flat.y, s)
				tri(Vector3(p.x, p.y, z0 * s), Vector3(q.x, q.y, z1 * s), Vector3(r.x, r.y, (z0 if on_l else z1) * s), nm, nm, nm, 0.5)
			if on_l:
				a += 1
			else:
				b += 1


static func _way_out(a: Vector2, b: Vector2) -> Vector3:
	var e := (b - a).normalized()
	return Vector3(e.y, -e.x, 0.0)


## An edge's way out at a corner: rounded with its neighbour's when they nearly line up, else its own.
static func _soft(other: Vector3, own: Vector3) -> Vector3:
	return (other + own).normalized() if other.dot(own) > 0.8 else own


static func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		a += p[i].cross(p[(i + 1) % p.size()])
	return a * 0.5


## The font's outlines as loops of points, its curves cut fine.
static func _loops(con: Dictionary) -> Array:
	var pts: PackedVector3Array = con.get("points", PackedVector3Array())
	var ends: PackedInt32Array = con.get("contours", PackedInt32Array())
	var out: Array = []
	var from := 0
	for e in ends:
		var P: Array = []   # ([place, on the line?, cubic?])
		for i in range(from, e + 1):
			P.append([Vector2(pts[i].x, -pts[i].y), int(pts[i].z) == TextServer.CONTOUR_CURVE_TAG_ON, int(pts[i].z) == TextServer.CONTOUR_CURVE_TAG_OFF_CUBIC])
		from = e + 1
		if P.size() < 3:
			continue
		var s := 0
		while s < P.size() and not P[s][1]:
			s += 1
		if s == P.size():   # (curves only: begun halfway between two of its points)
			P.push_front([((P[0][0] as Vector2) + (P[-1][0] as Vector2)) * 0.5, true, false])
			s = 0
		var N := P.size()
		var L := PackedVector2Array([P[s][0]])
		var at: Vector2 = P[s][0]
		var k := 1
		while k <= N:
			var c: Array = P[(s + k) % N]
			if c[1]:
				at = c[0]
				L.append(at)
				k += 1
			elif c[2]:
				var c2: Array = P[(s + k + 1) % N]
				var to: Vector2 = P[(s + k + 2) % N][0]
				for q in range(1, 9):
					L.append(at.bezier_interpolate(c[0], c2[0], to, q / 8.0))
				at = to
				k += 3
			else:
				var nx: Array = P[(s + k + 1) % N]
				var to: Vector2 = nx[0] if nx[1] else ((c[0] as Vector2) + (nx[0] as Vector2)) * 0.5
				for q in range(1, 7):
					var t := q / 6.0
					L.append(at.lerp(c[0], t).lerp((c[0] as Vector2).lerp(to, t), t))
				at = to
				k += 2 if nx[1] else 1
		var clean := PackedVector2Array()   # (no point twice)
		for p in L:
			if clean.is_empty() or clean[-1].distance_to(p) > 0.05:
				clean.append(p)
		if clean.size() > 1 and clean[0].distance_to(clean[-1]) < 0.05:
			clean.remove_at(clean.size() - 1)
		if clean.size() > 2:
			out.append(clean)
	return out


## One loop of an outline and its holes: each hole joined to it by a cut, there and back.
static func _bridged(loops: Array, big: int, gap: float) -> PackedVector2Array:
	var o: PackedVector2Array = loops[big]
	for i in loops.size():
		if i == big:
			continue
		var h: PackedVector2Array = loops[i].duplicate()
		h.reverse()
		var best := INF
		var bo := 0
		var bh := 0
		for a in o.size():
			for b in h.size():
				var d := o[a].distance_squared_to(h[b])
				if d < best:   # (the nearest two: nothing can lie between them)
					best = d
					bo = a
					bh = b
		# (the way back a hair beside the way there: the triangulation takes no point twice)
		var off := (h[bh] - o[bo]).orthogonal().normalized() * gap
		var r := o.slice(0, bo)
		r.append(o[bo] + off)
		r.append(h[bh] + off)
		for k in range(1, h.size()):
			r.append(h[(bh + k) % h.size()])
		r.append(h[bh] - off)
		r.append(o[bo] - off)
		r.append_array(o.slice(bo + 1))
		o = r
	return o
