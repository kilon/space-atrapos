class_name WatersLook
extends RefCounted
## A sea world's waters' look (CosmosWaters streams them in, moves the waves, plays
## their sound): its lakes' and rivers' surfaces over PlanetWater's (each river a
## ribbon along it at its water's level, sloping down with it - u metres down it, v
## across, its colour the current's speed, its rapids, its depth, a fade at its ends;
## each lake its basin's water, flat at its level, out to under its lip), the sea's
## near grid (rings round the camera), all drawn with water_surface.gdshader (`body`:
## 0 the far sea, 1 the near grid, 2 a lake, 3 a river) in the world's colours.
## Edited live in Morpheas (Talos): this file is the "Lakes and rivers" entry's source.

const SHADER := preload("res://shaders/world/water_surface.gdshader")
const NEAR_R := 420.0            # m: the near grid's reach
const OVER_LO := 0.1               # a lake's field: its water reaches no further over low ground (a river's banks) than this

## Morpheas's properties (AssetProps) - the game makes its waters without (each at its default: as the game has them).
const PROPS := [
	["All waters", [
		["water_hue", 0.0, -0.5, 0.5, "Every water's colour - the sea's, the lakes', the rivers' - turned round the colour wheel."],
		["water_light", 1.0, 0.3, 2.0, "How light every water's colour is (x its own)."],
	]],
]
## Its parts (AssetParts): each river's stretch, each lake, the sea they run into.
const PARTS := [
	["rivers", "River", "Rivers", [
		["Course", [
			["river_width", 1.0, 0.3, 3.0, "How wide the rivers run (x their own)."],
			["river_banks", 1.0, 0.6, 1.6, "How far the water reaches up its banks, past its bed's width (x its own)."],
			["river_columns", 5, 3, 11, "Strips of the ribbon across the river: a flat sheet (few) or a rounded one (many)."],
			["river_lift", 0.0, -0.3, 1.0, "The water's surface raised (over 0) or lowered (m) in its bed."],
			["river_crown", 0.0, -0.5, 0.5, "The water heaped up in the middle (over 0) or dished (under 0), m."],
			["river_meander", 0.0, 0.0, 3.0, "The water's line swung from side to side along its bed (m)."],
			["river_min_run", 3, 2, 40, "The shortest stretch drawn (in its points): the trickles dropped."],
			["river_fade", 3.0, 0.5, 10.0, "How long the fade where a river runs into the sea or a lake is (its points)."],
		]],
		["Flow", [
			["river_speed", 1.0, 0.2, 3.0, "How fast the current looks: its streaks and stir (x its own)."],
			["river_rapids", 0.0, -1.5, 1.5, "White water sooner (under 0) or later (over 0): the speed rapids start at, m/s."],
			["river_depth", 1.0, 0.2, 3.0, "How deep the water looks: its colour darkened with depth (x its own)."],
		]],
		["Colour", [
			["river_deep_hue", 0.0, -0.5, 0.5, "The rivers' deep water turned round the colour wheel."],
			["river_shallow_hue", 0.0, -0.5, 0.5, "The rivers' shallows turned round the colour wheel."],
			["river_murk", 1.0, 0.2, 4.0, "How murky the rivers are (x their own)."],
			["river_absorb", 1.0, 0.2, 4.0, "How fast the light fades into the rivers (x its own)."],
		]],
	], ["0", "1"]],
	["lakes", "Lake", "Lakes", [
		["Surface", [
			["lake_level", 0.0, -2.0, 2.0, "The lakes' water higher (over 0) or lower (m): its shores out or in."],
			["lake_grid", 1.0, 0.4, 2.5, "How coarse the lakes' surface grid is (x its own): finer shores under 1."],
			["lake_shore", 0.33, 0.05, 0.9, "How far out to its lip the water reaches: wider (low) or kept off the shore (high)."],
			["lake_reach", 1.0, 0.5, 1.5, "How far round its middle a lake's water is looked for (x its own): its grid with it."],
			["lake_flat", 0.0, 0.0, 1.0, "The water laid flat on its plane (1) instead of curving with the world (0)."],
		]],
		["Water", [
			["lake_depth", 0.5, 0.0, 1.0, "How deep the lakes look: darker water (high) or clear shallows (low)."],
			["lake_stir", 0.0, 0.0, 1.0, "The lakes' water stirred as by a current: ripples and streaks."],
			["lake_fade", 1.0, 0.0, 1.0, "How solid the lakes' water is drawn (1) or faded (0)."],
			["lake_peat", 1.0, 0.0, 1.8, "How peaty and green the lakes are (x their own)."],
		]],
		["Colour", [
			["lake_deep_hue", 0.0, -0.5, 0.5, "The lakes' deep water turned round the colour wheel."],
			["lake_shallow_hue", 0.0, -0.5, 0.5, "The lakes' shallows turned round the colour wheel."],
			["lake_light", 1.0, 0.3, 2.0, "How light the lakes' water is (x its own)."],
			["lake_murk", 1.0, 0.2, 4.0, "How murky the lakes are (x their own)."],
			["lake_absorb", 1.0, 0.2, 4.0, "How fast the light fades into the lakes (x its own)."],
			["lake_sky", 1.0, 0.3, 2.0, "How bright the sky the lakes mirror is (x its own)."],
		]],
	], ["0", "1"]],
	["sea", "Sea", "Planet seas", [
		["Water", [
			["sea_rise", 0.0, -40.0, 40.0, "The sea's surface raised (over 0) or lowered (m): more or less of the shores under it."],
			["sea_detail", 64, 16, 128, "How finely the sea's sphere is made (segments round it)."],
			["sea_oblate", 0.0, -0.1, 0.1, "The sea flattened at its poles (over 0) or drawn out along its axis (under 0)."],
			["sea_murk", 1.0, 0.2, 4.0, "How murky the sea is: its own colour scattered back (x its own)."],
			["sea_absorb", 1.0, 0.2, 4.0, "How fast the light fades into the sea, reds first (x its own)."],
			["sea_clarity", 1.0, 0.2, 3.0, "How far the view goes into the sea (x its own)."],
		]],
		["Colour", [
			["shallow_hue", 0.0, -0.5, 0.5, "The sea's shallows turned round the colour wheel."],
			["shallow_sat", 1.0, 0.0, 2.0, "How vivid the sea's shallows are (x their own)."],
			["shallow_light", 1.0, 0.3, 2.0, "How light the sea's shallows are (x their own)."],
			["deep_hue", 0.0, -0.5, 0.5, "The deep sea turned round the colour wheel."],
			["deep_sat", 1.0, 0.0, 2.0, "How vivid the deep sea is (x its own)."],
			["deep_light", 1.0, 0.3, 3.0, "How light the deep sea is (x its own)."],
			["sky_hue", 0.0, -0.5, 0.5, "The sky the sea mirrors: its hue turned round the colour wheel."],
			["sky_sat", 1.0, 0.0, 2.0, "How vivid the mirrored sky is (x its own)."],
			["sky_light", 1.0, 0.3, 2.0, "How bright the mirrored sky is (x its own)."],
		]],
	]],
]


## The lakes' and rivers' surfaces of params.shape (its water made: PlanetWater) - [kind, arrays, middle, which] each
## (params.props: Morpheas's properties).
static func build(_seed: int, params: Dictionary) -> Array:
	return make(params["shape"], [false], params.get("props", {}))


## The water's material for `body` (1 the sea's near grid, 2 a lake, 3 a river) on a world of look `L` (`P`: Morpheas's
## properties - the game's none).
static func material(L: Dictionary, body: int, P: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.render_priority = -1   # (before the air's shells: they draw over it)
	m.set_shader_parameter("body", body)
	m.set_shader_parameter("noise_tex", Cosmos.noise_ready())
	var deep: Color = L.get("water_deep", Color(0.03, 0.12, 0.3))
	var shallow: Color = L.get("water_shallow", Color(0.12, 0.5, 0.6))
	var air: Color = L.get("atmosphere", Color(0.5, 0.75, 1.0))
	if not P.is_empty():   # (Morpheas: its colours as the properties turn them - each body's own, then all of them)
		var pre: String = ["", "", "lake_", "river_"][clampi(body, 0, 3)]
		var all_h := float(P.get("water_hue", 0.0))
		var all_v := float(P.get("water_light", 1.0))
		if pre == "":
			deep = _hsv(deep, all_h + float(P.get("deep_hue", 0.0)), float(P.get("deep_sat", 1.0)), all_v * float(P.get("deep_light", 1.0)))
			shallow = _hsv(shallow, all_h + float(P.get("shallow_hue", 0.0)), float(P.get("shallow_sat", 1.0)), all_v * float(P.get("shallow_light", 1.0)))
			air = _hsv(air, float(P.get("sky_hue", 0.0)), float(P.get("sky_sat", 1.0)), float(P.get("sky_light", 1.0)))
		else:
			var lv := all_v * float(P.get(pre + "light", 1.0))
			deep = _hsv(deep, all_h + float(P.get(pre + "deep_hue", 0.0)), 1.0, lv)
			shallow = _hsv(shallow, all_h + float(P.get(pre + "shallow_hue", 0.0)), 1.0, lv)
			air = _hsv(air, 0.0, 1.0, float(P.get(pre + "sky", 1.0)))
	m.set_shader_parameter("sky_top", air.lerp(Color(0.25, 0.45, 0.9), 0.3))
	m.set_shader_parameter("sky_low", air.lerp(Color(0.92, 0.94, 0.96), 0.6))
	match body:
		2:   # (a lake: darker, peaty, a little green; the view in shorter)
			var pk := float(P.get("lake_peat", 1.0))
			m.set_shader_parameter("deep", deep.lerp(Color(0.02, 0.06, 0.05), 0.55 * pk))
			m.set_shader_parameter("shallow", shallow.lerp(Color(0.18, 0.32, 0.22), 0.5 * pk))
			m.set_shader_parameter("absorb", Vector3(0.45, 0.16, 0.2) * float(P.get("lake_absorb", 1.0)))
			m.set_shader_parameter("murk", 0.12 * float(P.get("lake_murk", 1.0)))
		3:   # (a river: clear green-brown, stirred)
			m.set_shader_parameter("deep", deep.lerp(Color(0.04, 0.09, 0.06), 0.6))
			m.set_shader_parameter("shallow", shallow.lerp(Color(0.3, 0.42, 0.3), 0.5))
			m.set_shader_parameter("absorb", Vector3(0.4, 0.13, 0.16) * float(P.get("river_absorb", 1.0)))
			m.set_shader_parameter("murk", 0.09 * float(P.get("river_murk", 1.0)))
		_:
			m.set_shader_parameter("deep", deep)
			m.set_shader_parameter("shallow", shallow)
			if not P.is_empty():
				for e: Array in [["sea_murk", "murk", 0.06], ["sea_clarity", "clear_k", 1.0]]:
					if float(P.get(e[0], 1.0)) != 1.0:
						m.set_shader_parameter(e[1], float(e[2]) * float(P[e[0]]))
				if float(P.get("sea_absorb", 1.0)) != 1.0:
					m.set_shader_parameter("absorb", Vector3(0.32, 0.07, 0.045) * float(P["sea_absorb"]))
	return m


static func _hsv(c: Color, dh: float, ks: float, kv: float) -> Color:
	if dh == 0.0 and ks == 1.0 and kv == 1.0:
		return c
	return Color.from_hsv(fposmod(c.h + dh, 1.0), clampf(c.s * ks, 0.0, 1.0), clampf(c.v * kv, 0.0, 1.0), c.a)


## The sea's far sphere's material (CosmosPlanet._add_sea: a sea of water).
static func sea_material(L: Dictionary, radius: float, P: Dictionary = {}) -> ShaderMaterial:
	var m := material(L, 0, P)
	m.set_shader_parameter("obj_scale", radius)
	m.set_shader_parameter("radius", radius)
	return m


## The near grid: rings round its middle, finer near it (x, z in m; the shader puts it on the sphere).
static var _near_mesh: ArrayMesh


static func near_mesh() -> ArrayMesh:
	if _near_mesh:
		return _near_mesh
	var seg := 96
	var rings := 44
	var verts := PackedVector3Array([Vector3.ZERO])
	var idx := PackedInt32Array()
	var r0 := 0.7
	var g := pow(NEAR_R / r0, 1.0 / (rings - 1))
	for j in rings:
		var r := r0 * pow(g, j)
		for i in seg:
			var a := TAU * (i + 0.5 * (j % 2)) / seg
			verts.append(Vector3(cos(a) * r, 0.0, sin(a) * r))
	for i in seg:
		idx.append_array([0, 1 + (i + 1) % seg, 1 + i])
	for j in rings - 1:
		var a0 := 1 + j * seg
		var b0 := 1 + (j + 1) * seg
		for i in seg:
			var i1 := (i + 1) % seg
			idx.append_array([a0 + i, a0 + i1, b0 + i, a0 + i1, b0 + i1, b0 + i])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	_near_mesh = m
	return m


## (Worker) The lakes' and rivers' surfaces of `shape`: [kind, arrays, middle (planet-local), which (a river's stretch:
## [its first point, its last]; a lake: its index)] each. `stop` [true]: its world gone - given up where it is (a wait
## on it never long). `P`: Morpheas's properties (the game's none: its waters as they are).
static func make(shape: PlanetShape, stop: Array = [false], P: Dictionary = {}) -> Array:
	var w := shape.water
	var out: Array = []
	var R := shape.radius
	for ri in w.rivers.size():
		if stop[0]:
			return []
		var rv: Dictionary = w.rivers[ri]
		var first := int(rv["first"])
		var n := int(rv["count"])
		var run: Array = []
		var lo := first - (1 if int(rv.get("from", -1)) >= 0 else 0)   # (a fork's branch faded in where it leaves its river, like a join)
		var min_run := int(P.get("river_min_run", 3))
		for i in range(first, first + n):
			var d := w.pts[i] / R
			var wet := w.lake_at(d) < 0 and not (w.lvl[i] < 0.05 and shape.height(d) < -0.2)
			if wet:
				run.append(i)
			elif not run.is_empty():
				if run.size() >= min_run:
					out.append(["river", _ribbon(w, run, lo, first + n - 1, P), w.pts[run[run.size() / 2]], [run[0], run[run.size() - 1]]])
				run = []
		if run.size() >= min_run:
			out.append(["river", _ribbon(w, run, lo, first + n - 1, P), w.pts[run[run.size() / 2]], [run[0], run[run.size() - 1]]])
	for li in w.lakes.size():
		if stop[0]:
			return []
		out.append(["lake", _lake(w, li, stop, P, shape), (w.lakes[li]["dir"] as Vector3) * R, li])
	return out


## A river's ribbon over its points `run` (a stretch of one river: `lo` .. `hi` its whole).
static func _ribbon(w: PlanetWater, run: Array, lo: int, hi: int, P: Dictionary = {}) -> Array:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var X := [-1.08, -0.55, 0.0, 0.55, 1.08]
	var cols_n := int(P.get("river_columns", 5))
	var bank := float(P.get("river_banks", 1.0))
	if cols_n != 5 or bank != 1.0:   # (Morpheas: its strips across, out to its banks)
		X = []
		for k in cols_n:
			var f := -1.0 + 2.0 * k / (cols_n - 1)
			X.append(f * 1.08 * bank if cols_n != 5 or absf(f) > 0.9 else f * 1.1)   # (the bed's width inside, its banks out to `bank`)
	var wk := float(P.get("river_width", 1.0))
	var lift := 0.03 + float(P.get("river_lift", 0.0))
	var crown := float(P.get("river_crown", 0.0))
	var mean := float(P.get("river_meander", 0.0))
	var fade_n := float(P.get("river_fade", 3.0))
	var sk := float(P.get("river_speed", 1.0))
	var rapid := PlanetWater.RAPID_SPEED + float(P.get("river_rapids", 0.0))
	var dk := float(P.get("river_depth", 1.0))
	var n := run.size()
	for q in n:
		var i: int = run[q]
		var a: int = run[maxi(q - 1, 0)]
		var b: int = run[mini(q + 1, n - 1)]
		var p := w.pts[i]
		var u := p.normalized()
		var fw := (w.pts[b] - w.pts[a])
		fw = (fw - u * fw.dot(u)).normalized()
		var side := fw.cross(u)
		# (a fade where it runs into the sea, a lake or the river it joins, and out of a lake - not at a spring)
		var fade := clampf(float(n - 1 - q) / fade_n, 0.0, 1.0)
		if run[0] > lo:
			fade = minf(fade, clampf(float(q) / fade_n, 0.0, 1.0))
		var col := Color(w.spd[i] * sk / 5.0, smoothstep(rapid - 0.4, rapid + 0.6, w.spd[i]), w.dep[i] * dk / 4.0, fade)
		var sway := side * mean * sin(w.along[i] / 40.0) if mean != 0.0 else Vector3.ZERO
		for x: float in X:
			var v := (p + sway + side * w.hw[i] * wk * x).normalized() * (w.radius + w.lvl[i] + lift + (crown * (1.0 - x * x) if crown != 0.0 else 0.0))
			verts.append(v)
			norms.append(u)
			uvs.append(Vector2(w.along[i], x))
			cols.append(col)
	var C := X.size()
	for q in n - 1:
		for k in C - 1:
			var a := q * C + k
			idx.append_array([a, a + 1, a + C, a + 1, a + C + 1, a + C])
	_wind(verts, idx)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


## A lake's water: a grid on its plane round its middle, kept where it's the lake's (its
## field over its shore's line, out to under its lip), at its level.
static func _lake(w: PlanetWater, li: int, stop: Array = [false], P: Dictionary = {}, shape: PlanetShape = null) -> Array:
	var L: Dictionary = w.lakes[li]
	var c: Vector3 = L["dir"]
	var reach := float(L["reach"]) * float(P.get("lake_reach", 1.0))
	var lv := float(L["level"]) + float(P.get("lake_level", 0.0))
	var shore := float(P.get("lake_shore", 0.33))
	var flat := float(P.get("lake_flat", 0.0))
	var lc := Color(0.0, 0.0, 0.5, 1.0)
	if not P.is_empty():
		lc = Color(float(P.get("lake_stir", 0.0)), 0.0, float(P.get("lake_depth", 0.5)), float(P.get("lake_fade", 1.0)))
	var R := w.radius
	var t1 := c.cross(Vector3.UP if absf(c.y) < 0.9 else Vector3.RIGHT).normalized()
	var t2 := c.cross(t1)
	var n := clampi(int(reach * 2.0 / (4.5 * float(P.get("lake_grid", 1.0)))), 8, 170)
	var sp := reach * 2.0 / n
	if PlanetWater._reads and w._nat != null and (shape == null or shape._nat != null):   # (native/src/ways.cpp's lake: all of what's below)
		var g: Array = [] if stop[0] else PlanetShape.NATIVE.make(&"AtrWays").lake([w._nat.handle(), shape._nat.handle() if shape != null else 0, li, c, R, t1, t2,
			reach, n, lv, shore, flat, OVER_LO])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		if g.is_empty():
			g = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedInt32Array()]
		var cc := PackedColorArray()
		cc.resize((g[0] as PackedVector3Array).size())
		cc.fill(lc)
		a[Mesh.ARRAY_VERTEX] = g[0]
		a[Mesh.ARRAY_NORMAL] = g[1]
		a[Mesh.ARRAY_COLOR] = cc
		a[Mesh.ARRAY_TEX_UV] = g[2]
		a[Mesh.ARRAY_INDEX] = g[3]
		return a
	var G := n + 1
	var m := PackedFloat32Array()
	m.resize(G * G)
	var dirs := PackedVector3Array()
	dirs.resize(G * G)
	for j in G:
		if stop[0]:
			break
		for i in G:
			var d := (c * R + t1 * (-reach + i * sp) + t2 * (-reach + j * sp)).normalized()
			dirs[j * G + i] = d
			var mk := w.lake_mask(d, li)
			# (out past its shore's line, where the ground still lies under its water - a river leaving it has cut its lip
			# down to the river's banks: the lake's water over it too, fading out further off (OVER_LO .. +0.06), not a
			# bare wet bed beside the water. Where the ground is over the water, it hides the edge as ever.)
			if shape != null and mk > OVER_LO and mk < shore and shape.height(d) < lv - 0.03:
				mk = maxf(mk, shore + (mk - OVER_LO) - 0.06)
			m[j * G + i] = mk
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var at := {}
	# (its edge: not the cells' stairs - a cell kept when any corner is the lake's, each vertex its field over the shore's
	# line in UV.x (UV.y 1: a lake's), the shader cutting the water where that crosses 0 and fading it just inside: a
	# smooth line where the edge shows - over a river leaving it, its lip cut by the river's channel)
	for j in n:
		for i in n:
			var k := j * G + i
			if maxf(maxf(m[k], m[k + 1]), maxf(m[k + G], m[k + G + 1])) < shore:
				continue
			var q := []
			for kk in [k, k + 1, k + G, k + G + 1]:
				if not at.has(kk):
					at[kk] = verts.size()
					var vp := dirs[kk] * (R + lv + 0.02)
					if flat > 0.0:   # (towards its plane through its middle)
						vp = vp.lerp(vp - c * (vp.dot(c) - (R + lv + 0.02)), flat)
					verts.append(vp)
					norms.append(dirs[kk])
					cols.append(lc)
					uvs.append(Vector2(m[kk] - shore, 1.0))
				q.append(at[kk])
			idx.append_array([q[0], q[1], q[2], q[1], q[3], q[2]])
	_wind(verts, idx)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


## Its triangles wound to face up (out from the planet: Godot's front faces are clockwise).
static func _wind(verts: PackedVector3Array, idx: PackedInt32Array) -> void:
	if idx.size() < 3:
		return
	var a := verts[idx[0]]
	var nrm := (verts[idx[1]] - a).cross(verts[idx[2]] - a)
	if nrm.dot(a) > 0.0:
		for t in range(0, idx.size(), 3):
			var x := idx[t + 1]
			idx[t + 1] = idx[t + 2]
			idx[t + 2] = x
