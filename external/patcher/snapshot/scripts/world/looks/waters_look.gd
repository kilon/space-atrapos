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


## The lakes' and rivers' surfaces of params.shape (its water made: PlanetWater) - [kind, arrays, middle] each.
static func build(_seed: int, params: Dictionary) -> Array:
	return make(params["shape"])


## The water's material for `body` (1 the sea's near grid, 2 a lake, 3 a river) on a world of look `L`.
static func material(L: Dictionary, body: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.render_priority = -1   # (before the air's shells: they draw over it)
	m.set_shader_parameter("body", body)
	m.set_shader_parameter("noise_tex", Cosmos.noise_ready())
	var deep: Color = L.get("water_deep", Color(0.03, 0.12, 0.3))
	var shallow: Color = L.get("water_shallow", Color(0.12, 0.5, 0.6))
	var air: Color = L.get("atmosphere", Color(0.5, 0.75, 1.0))
	m.set_shader_parameter("sky_top", air.lerp(Color(0.25, 0.45, 0.9), 0.3))
	m.set_shader_parameter("sky_low", air.lerp(Color(0.92, 0.94, 0.96), 0.6))
	match body:
		2:   # (a lake: darker, peaty, a little green; the view in shorter)
			m.set_shader_parameter("deep", deep.lerp(Color(0.02, 0.06, 0.05), 0.55))
			m.set_shader_parameter("shallow", shallow.lerp(Color(0.18, 0.32, 0.22), 0.5))
			m.set_shader_parameter("absorb", Vector3(0.45, 0.16, 0.2))
			m.set_shader_parameter("murk", 0.12)
		3:   # (a river: clear green-brown, stirred)
			m.set_shader_parameter("deep", deep.lerp(Color(0.04, 0.09, 0.06), 0.6))
			m.set_shader_parameter("shallow", shallow.lerp(Color(0.3, 0.42, 0.3), 0.5))
			m.set_shader_parameter("absorb", Vector3(0.4, 0.13, 0.16))
			m.set_shader_parameter("murk", 0.09)
		_:
			m.set_shader_parameter("deep", deep)
			m.set_shader_parameter("shallow", shallow)
	return m


## The sea's far sphere's material (CosmosPlanet._add_sea: a sea of water).
static func sea_material(L: Dictionary, radius: float) -> ShaderMaterial:
	var m := material(L, 0)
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


## (Worker) The lakes' and rivers' surfaces of `shape`: [kind, arrays, middle (planet-local)] each.
## `stop` [true]: its world gone - given up where it is (a wait on it never long).
static func make(shape: PlanetShape, stop: Array = [false]) -> Array:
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
		for i in range(first, first + n):
			var d := w.pts[i] / R
			var wet := w.lake_at(d) < 0 and not (w.lvl[i] < 0.05 and shape.height(d) < -0.2)
			if wet:
				run.append(i)
			elif not run.is_empty():
				if run.size() >= 3:
					out.append(["river", _ribbon(w, run, first, first + n - 1), w.pts[run[run.size() / 2]]])
				run = []
		if run.size() >= 3:
			out.append(["river", _ribbon(w, run, first, first + n - 1), w.pts[run[run.size() / 2]]])
	for li in w.lakes.size():
		if stop[0]:
			return []
		out.append(["lake", _lake(w, li, stop), (w.lakes[li]["dir"] as Vector3) * R])
	return out


## A river's ribbon over its points `run` (a stretch of one river: `lo` .. `hi` its whole).
static func _ribbon(w: PlanetWater, run: Array, lo: int, hi: int) -> Array:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var X := [-1.08, -0.55, 0.0, 0.55, 1.08]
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
		var fade := clampf(float(n - 1 - q) / 3.0, 0.0, 1.0)
		if run[0] > lo:
			fade = minf(fade, clampf(float(q) / 3.0, 0.0, 1.0))
		var col := Color(w.spd[i] / 5.0, smoothstep(PlanetWater.RAPID_SPEED - 0.4, PlanetWater.RAPID_SPEED + 0.6, w.spd[i]), w.dep[i] / 4.0, fade)
		for x: float in X:
			var v := (p + side * w.hw[i] * x).normalized() * (w.radius + w.lvl[i] + 0.03)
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
static func _lake(w: PlanetWater, li: int, stop: Array = [false]) -> Array:
	var L: Dictionary = w.lakes[li]
	var c: Vector3 = L["dir"]
	var reach := float(L["reach"])
	var lv := float(L["level"])
	var R := w.radius
	var t1 := c.cross(Vector3.UP if absf(c.y) < 0.9 else Vector3.RIGHT).normalized()
	var t2 := c.cross(t1)
	var n := clampi(int(reach * 2.0 / 4.5), 8, 170)
	var sp := reach * 2.0 / n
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
			m[j * G + i] = w.lake_mask(d, li)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var at := {}
	for j in n:
		for i in n:
			var k := j * G + i
			if m[k] < 0.33 or m[k + 1] < 0.33 or m[k + G] < 0.33 or m[k + G + 1] < 0.33:
				continue
			var q := []
			for kk in [k, k + 1, k + G, k + G + 1]:
				if not at.has(kk):
					at[kk] = verts.size()
					verts.append(dirs[kk] * (R + lv + 0.02))
					norms.append(dirs[kk])
					cols.append(Color(0.0, 0.0, 0.5, 1.0))
				q.append(at[kk])
			idx.append_array([q[0], q[1], q[2], q[1], q[3], q[2]])
	_wind(verts, idx)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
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
