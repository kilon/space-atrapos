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

## The vein's properties (AssetProps: Morpheas's Properties tab), each at a default that is the vein as the game
## makes it (the game passes none): the hologram's, the whole vein's; its parts' own (PARTS).
const PROPS := [
	["Hologram", [
		["holo_sides", HOLO_SIDES, 3, 24, "The sides round the hologram's tubes: round, or flat-sided."],
		["holo_smooth", HOLO_SUB, 1, 10, "The rings between two of the vein's points: a smooth curve, or a jagged line."],
		["holo_thickness", 1.0, 0.3, 3.0, "How thick the hologram draws the ore (x its own)."],
		["holo_brightness", 0.0, -0.5, 0.6, "The hologram's colour lighter (over 0) or darker (under 0)."],
		["holo_fade", 1.0, 0.2, 1.0, "How much of the ore the hologram shows as left (its colour's alpha)."],
		["holo_hue", 0.0, -0.5, 0.5, "The hologram's colour turned round the colour wheel."],
	]],
	["Vein", [
		["vein_scale", 1.0, 0.4, 2.5, "The whole vein's size, about where it starts (x its own)."],
	]],
]

## Its parts (AssetParts): the main lode, and each tendril off it (its instances "tendrils#<n>", each joined to
## the lode or to the tendril it forks from).
const PARTS := [
	["lode", "Lode", "Vein lodes", [
		["Body", [
			["lode_size", 1.0, 0.3, 3.0, "How thick the lode is (x its own)."],
			["lode_first", 1.0, 0.3, 2.0, "How thick it is where it starts (x its own)."],
			["lode_swell", 1.0, 0.0, 2.5, "How much it swells and pinches along its length (x its own)."],
			["lode_taper", 1.0, 0.2, 2.0, "How thick it is at its last bend, against its first: thinning (under 1) or thickening along it."],
			["lode_tip", 1.0, 0.0, 3.0, "How thick its far end is (x its own)."],
		]],
		["Course", [
			["lode_steps", 0, -2, 6, "More (over 0) or fewer bends along the lode."],
			["lode_step", 1.0, 0.3, 3.0, "How far it runs between two bends (x its own)."],
			["lode_turn", 1.0, 0.0, 2.5, "How sharply it turns at each bend (x its own)."],
			["lode_curl", 0.0, -1.0, 1.0, "A steady turn the same way at every bend (rad): a curling lode."],
			["lode_heading", 0.0, -180.0, 180.0, "The way it sets off (degrees round)."],
			["lode_rise", 1.0, 0.0, 3.0, "How much it climbs and dips at each bend (x its own)."],
			["lode_lean", 0.0, -1.5, 1.5, "A steady climb (over 0) or dive (under 0) at every bend (m)."],
		]],
		["Depth", [
			["lode_depth_min", 1.0, 0.2, 3.0, "How near the surface it may come (x its own least depth)."],
			["lode_depth_max", 1.0, 0.2, 1.5, "How deep it may go (x its own greatest depth)."],
			["lode_sink", 0.0, -3.0, 6.0, "Where it starts, deeper (over 0) or shallower (under 0) under the ground (m)."],
		]],
	]],
	["tendrils", "Tendrils", "Vein tendrils", [
		["Branching", [
			["tendril_count", 0, -3, 6, "More (over 0) or fewer tendrils off the lode."],
			["tendril_most", 15, 2, 30, "The most chains a vein has, lode and tendrils together."],
			["tendril_fork", 1.0, 0.0, 3.0, "How often a tendril forks again (x its own chance)."],
			["fork_angle", 1.0, 0.2, 2.5, "How wide a fork splits off its tendril (x its own)."],
			["fork_thickness", 1.0, 0.3, 1.5, "How thick a fork starts, against its tendril (x its own)."],
		]],
		["Course", [
			["tendril_steps", 0, -3, 6, "More (over 0) or fewer bends along each tendril."],
			["tendril_step", 1.0, 0.3, 3.0, "How far a tendril runs between two bends (x its own)."],
			["tendril_kink", 1.0, 0.0, 3.0, "How sharply the tendrils kink at each bend (x their own)."],
			["tendril_jitter", 1.0, 0.0, 3.0, "How ragged their course is (x its own)."],
			["tendril_dip", 0.0, -0.8, 0.8, "The tendrils setting off upwards (over 0) or down (under 0)."],
			["tendril_depth_min", 1.0, 0.2, 3.0, "How near the surface the tendrils may come (x their own least depth)."],
			["tendril_depth_max", 1.0, 0.2, 1.5, "How deep they may go (x their own greatest depth)."],
		]],
		["Thickness", [
			["tendril_thickness", 1.0, 0.3, 3.0, "How thick the tendrils start, against the lode (x their own)."],
			["tendril_thinning", 1.0, 0.2, 3.0, "How fast they thin towards their ends (x their own)."],
			["tendril_tip", 1.0, 0.0, 5.0, "How thick their ends are (x their own)."],
		]],
	]],
]


## A vein of `mineral`'s colour from `start` under `shape`'s ground, as its hologram:
## {mesh (the skin, the cage), chains, length} (any thread - the materials: holo_mats, main). params "props": its
## properties (AssetProps.values - none: as the game makes it); with them also "parents" (each chain's parent
## chain, -1 the lode's) and the mesh's meta "chain_from" (each chain's first vertex: Morpheas's parts).
static func build(seed: int, params: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var shape: PlanetShape = params["shape"]
	var start: Vector3 = params.get("start", Vector3(0, shape.radius - 6.0, 0))
	var p: Dictionary = params.get("props", {})
	var b := body(rng, start, shape, shape.radius, p)
	var col: Color = params.get("color", Color(1.0, 0.6, 0.2, 1.0))
	if not p.is_empty():
		var hb := float(p.get("holo_brightness", 0.0))
		if hb != 0.0:
			col = col.lightened(hb) if hb > 0.0 else col.darkened(-hb)
		var hh := float(p.get("holo_hue", 0.0))
		if hh != 0.0:
			col = Color.from_hsv(fposmod(col.h + hh, 1.0), col.s, col.v, col.a)
		col.a *= float(p.get("holo_fade", 1.0))
	var out := {"mesh": holo_mesh([{"chains": b[0], "col": col}], p), "chains": b[0], "length": b[1]}
	if (out["mesh"] as ArrayMesh).has_meta("ec_model"):   # (as ECurve cages: the model - Morpheas's)
		out["model"] = (out["mesh"] as ArrayMesh).get_meta("ec_model")
	if b.size() > 2:
		out["parents"] = b[2]
	return out


## (Worker) A vein's body from `start`: a ragged, lumpy main lode wandering under the
## ground (swelling and pinching), and tendrils branching off it - thinning to nothing,
## kinking as they go, now and then forking again. Each chain [Vector4(point, radius)...]
## (planet-local); kept a little under the ground. [chains (the main one first), their length (m)] - and with
## properties `pp` (AssetProps.values - none: as the game makes it) a third: each chain's parent chain (-1 none).
static func body(rng: RandomNumberGenerator, start: Vector3, shape: PlanetShape, radius: float, pp := {}) -> Array:
	var under := func(p: Vector3, dmin: float, dmax: float) -> Vector3:
		var u := p.normalized()
		var top := radius + shape.height(u)
		return u * (top - clampf(top - p.length(), dmin, dmax))
	var sink := _k(pp, "lode_sink", 0.0)
	if sink != 0.0:
		start -= start.normalized() * sink
	var d := start.normalized()
	var e := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized().rotated(d, rng.randf() * TAU)
	var heading := _k(pp, "lode_heading", 0.0)
	if heading != 0.0:
		e = e.rotated(d, deg_to_rad(heading))
	var size := _k(pp, "lode_size", 1.0)
	var swell := _k(pp, "lode_swell", 1.0)
	var taper := _k(pp, "lode_taper", 1.0)
	var base := rng.randf_range(0.8, 1.5) * size
	var main: Array = [Vector4(start.x, start.y, start.z, base * rng.randf_range(0.6, 1.0) * _k(pp, "lode_first", 1.0))]
	var p := start
	var length := 0.0
	var l_min := 2.2 * _k(pp, "lode_depth_min", 1.0)
	var l_max := 12.0 * _k(pp, "lode_depth_max", 1.0)
	var steps := rng.randi_range(3, 5) + int(pp.get("lode_steps", 0))
	for k in steps:   # (its core: short, ragged - a lump, not a worm)
		e = e.rotated(p.normalized(), rng.randf_range(-1.5, 1.5) * _k(pp, "lode_turn", 1.0) + _k(pp, "lode_curl", 0.0))
		var step := rng.randf_range(1.5, 3.2) * _k(pp, "lode_step", 1.0)
		var q: Vector3 = under.call(p + e * step + p.normalized() * (rng.randf_range(-1.6, 1.6) * _k(pp, "lode_rise", 1.0) + _k(pp, "lode_lean", 0.0)), l_min, maxf(l_max, l_min))
		length += q.distance_to(p)
		p = q
		var sw := rng.randf_range(0.5, 1.7)
		if swell != 1.0:
			sw = maxf(1.1 + (sw - 1.1) * swell, 0.05)
		if taper != 1.0:
			sw *= lerpf(1.0, taper, float(k + 1) / steps)
		main.append(Vector4(p.x, p.y, p.z, base * sw))   # (swelling and pinching)
	var tip: Vector4 = main[-1]
	main[-1] = Vector4(tip.x, tip.y, tip.z, base * 0.3 * _k(pp, "lode_tip", 1.0))
	var chains: Array = [main]
	var parents: Array = [-1]
	var todo: Array = []   # [from point, direction, radius, forks left, parent chain]
	var t_min := 1.6 * _k(pp, "tendril_depth_min", 1.0)
	var t_max := 15.0 * _k(pp, "tendril_depth_max", 1.0)
	for t in maxi(rng.randi_range(3, 7) + int(pp.get("tendril_count", 0)), 0):   # (tendrils, every way out of it)
		var at: Vector4 = main[rng.randi_range(0, main.size() - 1)]
		var o := Vector3(at.x, at.y, at.z)
		var dir := e.rotated(o.normalized(), rng.randf_range(-PI, PI))
		dir = (dir + o.normalized() * (rng.randf_range(-0.6, 0.35) + _k(pp, "tendril_dip", 0.0))).normalized()   # (mostly down or level)
		todo.append([o, dir, at.w * rng.randf_range(0.35, 0.6) * _k(pp, "tendril_thickness", 1.0), 2, 0])
	var most := int(pp.get("tendril_most", 15))
	var thin := 0.8 * _k(pp, "tendril_thinning", 1.0)
	var tip_r := 0.04 * _k(pp, "tendril_tip", 1.0)
	while not todo.is_empty() and chains.size() < most:
		var tb: Array = todo.pop_back()
		var q: Vector3 = tb[0]
		var dir: Vector3 = tb[1]
		var r0: float = tb[2]
		var n := maxi(rng.randi_range(4, 8) - (2 - int(tb[3])) + int(pp.get("tendril_steps", 0)), 1)   # (forks shorter)
		var ch: Array = [Vector4(q.x, q.y, q.z, r0)]
		var me := chains.size()
		for k in n:
			var j := _k(pp, "tendril_jitter", 1.0)
			dir = (dir.rotated(q.normalized(), rng.randf_range(-0.9, 0.9) * _k(pp, "tendril_kink", 1.0)) + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3)) * j).normalized()
			var nq: Vector3 = under.call(q + dir * rng.randf_range(1.4, 3.2) * _k(pp, "tendril_step", 1.0), t_min, maxf(t_max, t_min))
			length += nq.distance_to(q)
			q = nq
			var r := r0 * pow(1.0 - float(k + 1) / n, thin) + tip_r   # (thinning to a point)
			ch.append(Vector4(q.x, q.y, q.z, r))
			if int(tb[3]) > 0 and k >= 1 and k < n - 1 and rng.randf() < 0.3 * _k(pp, "tendril_fork", 1.0):   # (a fork)
				todo.append([q, dir.rotated(q.normalized(), rng.randf_range(0.6, 1.2) * _k(pp, "fork_angle", 1.0) * (1.0 if rng.randf() < 0.5 else -1.0)),
					r * 0.8 * _k(pp, "fork_thickness", 1.0), int(tb[3]) - 1, me])
		chains.append(ch)
		parents.append(int(tb[4]))
	var vs := _k(pp, "vein_scale", 1.0)
	if vs != 1.0:   # (the whole vein, about where it starts)
		for ch: Array in chains:
			for i in ch.size():
				var v4: Vector4 = ch[i]
				var o := start + (Vector3(v4.x, v4.y, v4.z) - start) * vs
				ch[i] = Vector4(o.x, o.y, o.z, v4.w * vs)
		length *= vs
	if pp.is_empty():
		return [chains, length]
	return [chains, length, parents]


## Property `key` of `pp` (its default `d`: not set).
static func _k(pp: Dictionary, key: String, d: float) -> float:
	return float(pp.get(key, d))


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
## curve through its points (HOLO_SUB rings between two), its radius eased between them; `hp` the properties
## (AssetProps.values: the hologram's sides, rings and thickness).
static func _holo_chain(ch: Array, col: Color, sv: PackedVector3Array, sn: PackedVector3Array, sc: PackedColorArray,
		si: PackedInt32Array, lv: PackedVector3Array, lc: PackedColorArray, hp := {}) -> void:
	var sub := int(hp.get("holo_smooth", HOLO_SUB))
	var sides := int(hp.get("holo_sides", HOLO_SIDES))
	var thick := float(hp.get("holo_thickness", 1.0))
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
		for j in sub:
			var t := float(j) / sub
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
		var rr: float = float(path[i][2]) * thick
		var ring := PackedVector3Array()
		for s in sides:
			var a := TAU * s / sides
			var dir := side * cos(a) + up * sin(a)
			var q := p + dir * rr
			sv.append(q)
			sn.append(dir)
			sc.append(col)
			ring.append(q)
		rings.append(ring)
		if bool(path[i][1]) or i == 0 or i == n - 1:   # (the cage's rings: at the vein's own points)
			for s in sides:
				lv.append(ring[s])
				lv.append(ring[(s + 1) % sides])
				lc.append(col)
				lc.append(col)
	for i in n - 1:
		for s in sides:
			var a0 := base + i * sides + s
			var a1 := base + i * sides + (s + 1) % sides
			var b0 := a0 + sides
			var b1 := a1 + sides
			si.append_array([a0, b0, a1, a1, b0, b1])
			lv.append((rings[i] as PackedVector3Array)[s])   # (the cage's lines along it)
			lv.append((rings[i + 1] as PackedVector3Array)[s])
			lc.append(col)
			lc.append(col)


## Veins as a hologram mesh: each [{chains (Vector4 point + radius) - or pts and r - , col}] its chains as
## tubes along smooth curves through their points (_holo_chain), HOLO_SIDES round, as thick as its
## ore there - surface 0 its skin (triangles), surface 1 its cage (lines: a ring at each of
## its points, and HOLO_SIDES lines along it). Vertex colour: its ore's, alpha what's left.
## `p`: the properties (AssetProps.values - none: as the game makes it); with them the mesh's meta "chain_from":
## each chain's first vertex in the skin.
static func holo_mesh(list: Array, p := {}) -> ArrayMesh:
	if (load("res://scripts/world/models/nature_ec.gd") as GDScript).call("on"):   # (ECurve quad cages - _ec_holo)
		return _ec_holo(list, p)
	var sv := PackedVector3Array()
	var sn := PackedVector3Array()
	var sc := PackedColorArray()
	var si := PackedInt32Array()
	var lv := PackedVector3Array()
	var lc := PackedColorArray()
	var from := PackedInt32Array()
	for v: Dictionary in list:
		var col: Color = v["col"]
		for ch: Array in chains_of(v):
			from.append(sv.size())
			_holo_chain(ch, col, sv, sn, sc, si, lv, lc, p)
	var mesh := ArrayMesh.new()
	if not p.is_empty():
		mesh.set_meta("chain_from", from)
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


# --- As ECurve quad cages (track D5: nature_ec.gd - off till approved) ---------------------------------------------

## The hologram's tubes' sides in the cage (even: quads round; level 1 doubles them - 12 round, the old's 10).
const EC_SIDES := 6


## One chain (Vector4 point + radius) as a tube cage: a ring of EC_SIDES at each of the vein's points (its frame carried
## along: no twist), the rings' edges arcs on the circle, the lengthwise ones arcs through the Catmull-Rom curve the old
## tube followed - level 1 (2 rings a span, 12 round; `hp`'s holo_smooth sets the level, holo_sides the sides,
## holo_thickness the radius). Faces' aux colour `col` (the vertex colour vein_holo.gdshader reads).
static func _ec_chain(id: String, ch: Array, col: Color, hp := {}) -> Dictionary:
	var N: GDScript = load("res://scripts/world/models/nature_ec.gd")
	var sides := EC_SIDES if hp.is_empty() else maxi(4, roundi(float(hp.get("holo_sides", HOLO_SIDES)) * 0.3) * 2)
	var level := 1 if hp.is_empty() else clampi(roundi(log(maxf(float(hp.get("holo_smooth", HOLO_SUB)), 1.0)) / log(2.0)) - 1, 0, 3)
	var thick := float(hp.get("holo_thickness", 1.0))
	var ps: Array = []
	for q: Vector4 in ch:
		ps.append(Vector3(q.x, q.y, q.z))
	var n := ps.size()
	var rings: Array = []
	var mids: Array = []
	var side := Vector3.ZERO
	for i in n:
		var p: Vector3 = ps[i]
		var tan: Vector3 = ((ps[mini(i + 1, n - 1)] as Vector3) - (ps[maxi(i - 1, 0)] as Vector3)).normalized()
		if side == Vector3.ZERO:
			side = tan.cross(p.normalized())
			if side.length() < 0.1:
				side = tan.cross(Vector3.RIGHT)
		side = (side - tan * side.dot(tan)).normalized()
		var up := tan.cross(side)
		var rr := maxf((ch[i] as Vector4).w * thick, 0.005)
		var ring := PackedVector3Array()
		var mid := PackedVector3Array()
		for s in sides:
			var a := TAU * s / sides
			ring.append(p + (side * cos(a) + up * sin(a)) * rr)
			var am := TAU * (s + 0.5) / sides
			mid.append(p + (side * cos(am) + up * sin(am)) * rr)
		rings.append(ring)
		mids.append(mid)
	return N.call("tube_cage", id, rings, mids, {"mats": PackedStringArray([N.MAT["vein"]]), "fa": col, "level": level})


## holo_mesh as ECurve cages: each chain a tube cage (_ec_chain), meshed side by side on workers; surface 0 the skin
## (its faces' colour the ore's), surface 1 the wire - the cages' own edges, drawn along their curves. Meta "ec_model"
## (the ECM: layer "body", a tube a chain) and, with properties `p`, "chain_from" (each chain's first vertex).
static func _ec_holo(list: Array, p := {}) -> ArrayMesh:
	var N: GDScript = load("res://scripts/world/models/nature_ec.gd")
	var M: GDScript = load("res://scripts/world/ecurve/ec_mesher.gd")
	var ECO: GDScript = N.ECO
	var objs: Array = []
	for v: Dictionary in list:
		for ch: Array in chains_of(v):
			if ch.size() >= 2:
				objs.append(_ec_chain("body/chain%d" % objs.size(), ch, v["col"], p))
	var mesh := ArrayMesh.new()
	if objs.is_empty():
		return mesh
	var res: Array = []
	res.resize(objs.size())
	var wires: Array = []
	wires.resize(objs.size())
	var one := func(i: int) -> void:   # (a chain's skin and its wire - every cage edge along its curve, 4 steps an edge)
		var o: Dictionary = objs[i]
		res[i] = M.call("mesh_object", o, {"lods": false})
		var w := PackedVector3Array()
		for k: Vector2i in ECO.call("edges", o):
			var sp: PackedVector3Array = M.call("edge_samples", o, k.x, k.y, 4)[0]
			for j in sp.size() - 1:
				w.append(sp[j])
				w.append(sp[j + 1])
		wires[i] = w
	if objs.size() > 1:
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(one, objs.size(), -1, false, "vein cages"))
	else:
		one.call(0)
	var from := PackedInt32Array()
	var at := 0
	for r: Dictionary in res:
		from.append(at)
		at += ((r["surfaces"][0]["arrays"] as Array)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var skin: ArrayMesh = N.call("merged_mesh", res)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, skin.surface_get_arrays(0), [], {}, M.FORMAT)
	var lv := PackedVector3Array()
	var lc := PackedColorArray()
	for i in objs.size():
		var w: PackedVector3Array = wires[i]
		var cs := PackedColorArray()
		cs.resize(w.size())
		cs.fill((objs[i]["fa"] as PackedColorArray)[0])
		lv.append_array(w)
		lc.append_array(cs)
	var cage := []
	cage.resize(Mesh.ARRAY_MAX)
	cage[Mesh.ARRAY_VERTEX] = lv
	cage[Mesh.ARRAY_COLOR] = lc
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, cage)
	mesh.set_meta("ec_model", N.call("model", "veins", objs, "veins"))
	if not p.is_empty():
		mesh.set_meta("chain_from", from)
	return mesh
