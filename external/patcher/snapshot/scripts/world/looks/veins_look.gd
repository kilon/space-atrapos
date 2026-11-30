class_name VeinsLook
extends RefCounted
## The mineral veins' look (CosmosVeins finds them in a world's ground): a vein's
## body - a ragged, lumpy lode wandering under the ground and the tendrils off it
## (body: chains of points and radii) - and the scanner's hologram of it (holo_mesh:
## a glass tube along each chain under a wireframe cage, vein_holo.gdshader).
## Edited live in Morpheas (Talos): this file is the "Mineral veins" entry's source.

const HOLO_SIDES := 10           # the hologram tube's sides
const HOLO_SUB := 4              # its rings between two of a vein's points (a smooth curve through them)

static var _holo_mats: Array = []   # [skin, wire] (shared)


## A vein of `mineral`'s colour from `start` under `shape`'s ground, as its hologram:
## {mesh (the skin, the cage), chains, length} (any thread - the materials: holo_mats, main).
static func build(seed: int, params: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var shape: PlanetShape = params["shape"]
	var start: Vector3 = params.get("start", Vector3(0, shape.radius - 6.0, 0))
	var b := body(rng, start, shape, shape.radius)
	var col: Color = params.get("color", Color(1.0, 0.6, 0.2, 1.0))
	return {"mesh": holo_mesh([{"chains": b[0], "col": col}]), "chains": b[0], "length": b[1]}


## (Worker) A vein's body from `start`: a ragged, lumpy main lode wandering under the
## ground (swelling and pinching), and tendrils branching off it - thinning to nothing,
## kinking as they go, now and then forking again. Each chain [Vector4(point, radius)...]
## (planet-local); kept a little under the ground. [chains (the main one first), their length (m)].
static func body(rng: RandomNumberGenerator, start: Vector3, shape: PlanetShape, radius: float) -> Array:
	var under := func(p: Vector3, dmin: float, dmax: float) -> Vector3:
		var u := p.normalized()
		var top := radius + shape.height(u)
		return u * (top - clampf(top - p.length(), dmin, dmax))
	var d := start.normalized()
	var e := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized().rotated(d, rng.randf() * TAU)
	var base := rng.randf_range(0.8, 1.5)
	var main: Array = [Vector4(start.x, start.y, start.z, base * rng.randf_range(0.6, 1.0))]
	var p := start
	var length := 0.0
	for k in rng.randi_range(3, 5):   # (its core: short, ragged - a lump, not a worm)
		e = e.rotated(p.normalized(), rng.randf_range(-1.5, 1.5))
		var step := rng.randf_range(1.5, 3.2)
		var q: Vector3 = under.call(p + e * step + p.normalized() * rng.randf_range(-1.6, 1.6), 2.2, 12.0)
		length += q.distance_to(p)
		p = q
		main.append(Vector4(p.x, p.y, p.z, base * rng.randf_range(0.5, 1.7)))   # (swelling and pinching)
	var tip: Vector4 = main[-1]
	main[-1] = Vector4(tip.x, tip.y, tip.z, base * 0.3)
	var chains: Array = [main]
	var todo: Array = []   # [from point, direction, radius, forks left]
	for t in rng.randi_range(3, 7):   # (tendrils, every way out of it)
		var at: Vector4 = main[rng.randi_range(0, main.size() - 1)]
		var o := Vector3(at.x, at.y, at.z)
		var dir := e.rotated(o.normalized(), rng.randf_range(-PI, PI))
		dir = (dir + o.normalized() * rng.randf_range(-0.6, 0.35)).normalized()   # (mostly down or level)
		todo.append([o, dir, at.w * rng.randf_range(0.35, 0.6), 2])
	while not todo.is_empty() and chains.size() < 15:
		var tb: Array = todo.pop_back()
		var q: Vector3 = tb[0]
		var dir: Vector3 = tb[1]
		var r0: float = tb[2]
		var n := rng.randi_range(4, 8) - (2 - int(tb[3]))   # (forks shorter)
		var ch: Array = [Vector4(q.x, q.y, q.z, r0)]
		for k in n:
			dir = (dir.rotated(q.normalized(), rng.randf_range(-0.9, 0.9)) + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3))).normalized()
			var nq: Vector3 = under.call(q + dir * rng.randf_range(1.4, 3.2), 1.6, 15.0)
			length += nq.distance_to(q)
			q = nq
			var r := r0 * pow(1.0 - float(k + 1) / n, 0.8) + 0.04   # (thinning to a point)
			ch.append(Vector4(q.x, q.y, q.z, r))
			if int(tb[3]) > 0 and k >= 1 and k < n - 1 and rng.randf() < 0.3:   # (a fork)
				todo.append([q, dir.rotated(q.normalized(), rng.randf_range(0.6, 1.2) * (1.0 if rng.randf() < 0.5 else -1.0)), r * 0.8, int(tb[3]) - 1])
		chains.append(ch)
	return [chains, length]


## A vein's chains (Vector4 point + radius); an old record without them: its one chain, as thick all along.
static func chains_of(v: Dictionary) -> Array:
	if v.has("chains"):
		return v["chains"]
	var ch: Array = []
	for q: Vector3 in v["pts"]:
		ch.append(Vector4(q.x, q.y, q.z, float(v["r"])))
	return [ch]


## The hologram's two materials: the glass skin, the wire cage (made once, shared; warmed at the title).
static func holo_mats() -> Array:
	if _holo_mats.is_empty():
		var sh: Shader = load("res://shaders/world/vein_holo.gdshader")
		for w in [0.0, 1.0]:
			var m := ShaderMaterial.new()
			m.shader = sh
			m.set_shader_parameter("wire", w)
			m.set_shader_parameter("cut_n", 0)
			m.render_priority = 2
			_holo_mats.append(m)
	return _holo_mats


## One chain of a vein (Vector4 point + radius) into the hologram's arrays: a smooth
## curve through its points (HOLO_SUB rings between two), its radius eased between them.
static func _holo_chain(ch: Array, col: Color, sv: PackedVector3Array, sn: PackedVector3Array, sc: PackedColorArray,
		si: PackedInt32Array, lv: PackedVector3Array, lc: PackedColorArray) -> void:
	if ch.size() < 2:
		return
	var ps: Array = []
	for q: Vector4 in ch:
		ps.append(Vector3(q.x, q.y, q.z))
	var path: Array = []   # [point, is one of the vein's own points, radius]
	for i in ps.size() - 1:
		var p0: Vector3 = ps[maxi(i - 1, 0)]
		var p1: Vector3 = ps[i]
		var p2: Vector3 = ps[i + 1]
		var p3: Vector3 = ps[mini(i + 2, ps.size() - 1)]
		for j in HOLO_SUB:
			var t := float(j) / HOLO_SUB
			var t2 := t * t
			var t3 := t2 * t
			path.append([0.5 * (2.0 * p1 + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (3.0 * p1 - p0 - 3.0 * p2 + p3) * t3), j == 0,
				lerpf((ch[i] as Vector4).w, (ch[i + 1] as Vector4).w, smoothstep(0.0, 1.0, t))])
	path.append([ps[-1], true, (ch[-1] as Vector4).w])
	var n := path.size()
	var side := Vector3.ZERO   # (carried along the curve: the rings don't twist)
	var base := sv.size()
	var rings: Array = []
	for i in n:
		var p: Vector3 = path[i][0]
		var tan: Vector3 = ((path[mini(i + 1, n - 1)][0] as Vector3) - (path[maxi(i - 1, 0)][0] as Vector3)).normalized()
		if side == Vector3.ZERO:
			side = tan.cross(p.normalized())
			if side.length() < 0.1:
				side = tan.cross(Vector3.RIGHT)
		side = (side - tan * side.dot(tan)).normalized()
		var up := tan.cross(side)
		var rr: float = path[i][2]
		var ring := PackedVector3Array()
		for s in HOLO_SIDES:
			var a := TAU * s / HOLO_SIDES
			var dir := side * cos(a) + up * sin(a)
			var q := p + dir * rr
			sv.append(q)
			sn.append(dir)
			sc.append(col)
			ring.append(q)
		rings.append(ring)
		if bool(path[i][1]) or i == 0 or i == n - 1:   # (the cage's rings: at the vein's own points)
			for s in HOLO_SIDES:
				lv.append(ring[s])
				lv.append(ring[(s + 1) % HOLO_SIDES])
				lc.append(col)
				lc.append(col)
	for i in n - 1:
		for s in HOLO_SIDES:
			var a0 := base + i * HOLO_SIDES + s
			var a1 := base + i * HOLO_SIDES + (s + 1) % HOLO_SIDES
			var b0 := a0 + HOLO_SIDES
			var b1 := a1 + HOLO_SIDES
			si.append_array([a0, b0, a1, a1, b0, b1])
			lv.append((rings[i] as PackedVector3Array)[s])   # (the cage's lines along it)
			lv.append((rings[i + 1] as PackedVector3Array)[s])
			lc.append(col)
			lc.append(col)


## Veins as a hologram mesh: each [{chains (Vector4 point + radius) - or pts and r - , col}] its chains as
## tubes along smooth curves through their points (_holo_chain), HOLO_SIDES round, as thick as its
## ore there - surface 0 its skin (triangles), surface 1 its cage (lines: a ring at each of
## its points, and HOLO_SIDES lines along it). Vertex colour: its ore's, alpha what's left.
static func holo_mesh(list: Array) -> ArrayMesh:
	var sv := PackedVector3Array()
	var sn := PackedVector3Array()
	var sc := PackedColorArray()
	var si := PackedInt32Array()
	var lv := PackedVector3Array()
	var lc := PackedColorArray()
	for v: Dictionary in list:
		var col: Color = v["col"]
		for ch: Array in chains_of(v):
			_holo_chain(ch, col, sv, sn, sc, si, lv, lc)
	var mesh := ArrayMesh.new()
	if si.is_empty():
		return mesh
	var skin := []
	skin.resize(Mesh.ARRAY_MAX)
	skin[Mesh.ARRAY_VERTEX] = sv
	skin[Mesh.ARRAY_NORMAL] = sn
	skin[Mesh.ARRAY_COLOR] = sc
	skin[Mesh.ARRAY_INDEX] = si
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, skin)
	var cage := []
	cage.resize(Mesh.ARRAY_MAX)
	cage[Mesh.ARRAY_VERTEX] = lv
	cage[Mesh.ARRAY_COLOR] = lc
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, cage)
	return mesh
