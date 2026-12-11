extends RefCounted
## The effects' meshes as ECurve quad cages (design §13 - track D8; always, since S7 2026-12-11: the old mesh code and
## the switch "fx_ec" are gone). Cones, tubes and spheres are the fewest points: rings of 8 on arcs (Catmull-Rom AUTO
## smooth edges - `Rec.smooth`), cards and strips flat quads at level 0.
## Every mesh an effect draws - a glow's card, a lightning ribbon, a star's body, the Aegis dome, a twister's funnel, a
## plume's cone, the hyperspace tube, a rain streak, a debris shard, the far trees' impostor cards - is one ECurve
## object here (quads only, every object neutral, no booleans), meshed by the one shared mesher (ec_mesher.gd) into the
## SAME vertex channels the effect's shader reads: UV (the object's `fuv` - each face's corners), and per face corner
## what an ECurve object has no key for (`Rec`'s side channels, blended over the face like the mesher's UV): a
## ribbon's direction in NORMAL, a time in UV2, a colour. The shaders, blending and materials are as they were.
## - Particle systems stay particle systems (GPUParticles3D / CPUParticles3D); only a draw pass made by code is a cage.
## - A camera-facing ribbon (the shader moves its two sides apart) has its sides a hair apart in the cage (RAIL): no
##   zero-length edges.
## - A point a fan met (a cone's tip, a tube closed to a point) is a tiny ring closed by a grid cap (TIP).
## Plain data; any thread (shared(): under a lock). No class_name (loaded by path - live code).

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const EK := preload("res://scripts/world/ecurve/ec_kit.gd")
const MESH := preload("res://scripts/world/ecurve/ec_mesher.gd")

const RAIL := 2e-5      # a camera-facing ribbon's cage: its sides this far from its middle (x its length unit)
const TIP := 1e-3       # a cone's tip: a ring this wide (x its radius), closed by a grid cap

## Layers of an effect's model (§10): one object a layer; "body" the main one.
const LAYERS := [["body", "Body"], ["part:*", "Parts"]]

static var _shared := {}
static var _lock := Mutex.new()


## Every shared mesh forgotten (made again when next asked).
static func clear() -> void:
	_lock.lock()
	_shared.clear()
	_lock.unlock()


## One shared thing a key: made by `make` the first time (outside the lock: two at once may both make it, one kept).
static func shared(key: String, make: Callable) -> Variant:
	_lock.lock()
	var have := _shared.has(key)
	var v: Variant = _shared.get(key)
	_lock.unlock()
	if have:
		return v
	v = make.call()
	_lock.lock()
	if _shared.has(key):
		v = _shared[key]
	else:
		_shared[key] = v
	_lock.unlock()
	return v


# --- the recorder ------------------------------------------------------------------------------------------------

## An effect's mesh recorded as one ECurve object: points, quads (corner 0 the UV origin, counter-clockwise seen from
## the front - `quad_front` orders them by a front direction), each face's corner UVs in the object's `fuv`, and side
## channels per face corner (normal, UV2, colour) the effect's shader reads - meshed back (`arrays`) into exactly the
## channels asked for.
class Rec extends RefCounted:
	var o: Dictionary
	var cn := PackedVector3Array()    # per face corner: the normal the shader reads (own normals)
	var cu2 := PackedVector2Array()   # per face corner: UV2
	var cc := PackedColorArray()      # per face corner: COLOR
	var stats := {"faces": 0, "mesh_us": 0}
	var _slots := {}

	func _init(id := "fx", mat := "fx.glow", level := 0) -> void:
		o = ECO.make(id, id.get_file(), PackedStringArray([mat]), level)
		o["fuv"] = PackedFloat32Array()
		o["fa"] = PackedColorArray()
		o["split_material"] = false
		_slots[mat] = 0

	## A point at `v`: its index (never welded - the builders give the topology).
	func point(v: Vector3) -> int:
		var p: PackedVector3Array = o["p"]
		var pf: PackedByteArray = o["pf"]
		p.append(v)
		pf.append(0)
		o["p"] = p
		o["pf"] = pf
		return p.size() - 1

	func pos(i: int) -> Vector3:
		return (o["p"] as PackedVector3Array)[i]

	func slot(mat: String) -> int:
		if not _slots.has(mat):
			var m: PackedStringArray = o["mats"]
			m.append(mat)
			o["mats"] = m
			_slots[mat] = m.size() - 1
		return _slots[mat]

	## A quad on points `ix` (4, counter-clockwise from its front), its corners' UVs `uv` (Vector2s), normals `nn`,
	## UV2s `u2`, colours `cc4` (each list empty: none). Its index.
	func quad(ix: Array, uv: Array = [], nn: Array = [], u2: Array = [], cc4: Array = [], mat := "") -> int:
		var f: PackedInt32Array = o["f"]
		f.append_array(PackedInt32Array([ix[0], ix[1], ix[2], ix[3]]))
		o["f"] = f
		var fm: PackedInt32Array = o["fm"]
		fm.append(0 if mat == "" else slot(mat))
		o["fm"] = fm
		var fuv: PackedFloat32Array = o["fuv"]
		var fa: PackedColorArray = o["fa"]
		for k in 4:
			var q: Vector2 = uv[k] if uv.size() == 4 else Vector2.ZERO
			fuv.append(q.x)
			fuv.append(q.y)
			cn.append(nn[k] if nn.size() == 4 else Vector3.ZERO)
			cu2.append(u2[k] if u2.size() == 4 else Vector2.ZERO)
			cc.append(cc4[k] if cc4.size() == 4 else Color.WHITE)
		fa.append(cc4[0] if cc4.size() == 4 else Color.WHITE)
		o["fuv"] = fuv
		o["fa"] = fa
		stats["faces"] += 1
		return fm.size() - 1

	## A quad as `quad`, its corners put in the order whose turn faces `front` (the side the old mesh was drawn from).
	func quad_front(ix: Array, front: Vector3, uv: Array = [], nn: Array = [], u2: Array = [], cc4: Array = [], mat := "") -> int:
		var nw := Vector3.ZERO
		for k in 4:
			var a := pos(ix[k])
			var b := pos(ix[(k + 1) % 4])
			nw += Vector3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
		if nw.dot(front) < 0.0:
			var r := [0, 3, 2, 1]
			return quad(_pick(ix, r), _pick(uv, r), _pick(nn, r), _pick(u2, r), _pick(cc4, r), mat)
		return quad(ix, uv, nn, u2, cc4, mat)

	static func _pick(a: Array, order: Array) -> Array:
		if a.size() != 4:
			return a
		return [a[order[0]], a[order[1]], a[order[2]], a[order[3]]]

	## The faces from `from` on (made by a kit operation - ec_kit.cap) given their side data: every corner `uv`, `n`,
	## `u2`, `c`.
	func pad(from: int, uv := Vector2.ZERO, n := Vector3.ZERO, u2 := Vector2.ZERO, c := Color.WHITE) -> void:
		var nf := (o["f"] as PackedInt32Array).size() / 4
		var fuv: PackedFloat32Array = o["fuv"]
		var fa: PackedColorArray = o["fa"]
		for fi in range(from, nf):
			if fuv.size() >= (fi + 1) * 8:
				continue
			for k in 4:
				fuv.append(uv.x)
				fuv.append(uv.y)
				cn.append(n)
				cu2.append(u2)
				cc.append(c)
			fa.append(c)
			stats["faces"] += 1
		o["fuv"] = fuv
		o["fa"] = fa

	## Catmull-Rom AUTO smooth edges (the handles follow the points; none to drag) on every edge of the object - or,
	## with `only`, on the edges between two points of one row in `only` (rows of point indices: a ring's loop).
	func smooth(only: Array = []) -> void:
		var f: PackedInt32Array = o["f"]
		var ok := {}
		for row: PackedInt32Array in only:
			for i in row.size():
				ok[Vector2i(mini(row[i], row[(i + 1) % row.size()]), maxi(row[i], row[(i + 1) % row.size()]))] = true
		for fi in f.size() / 4:
			for sd in 4:
				var a := f[fi * 4 + sd]
				var b := f[fi * 4 + (sd + 1) % 4]
				if not only.is_empty() and not ok.has(Vector2i(mini(a, b), maxi(a, b))):
					continue
				ECO.set_edge(o, a, b, 1, PackedVector3Array(), ECO.AUTO)

	func face_count() -> int:
		return (o["f"] as PackedInt32Array).size() / 4

	## Every edge sharp (flat shading: each face its own normal).
	func sharp_all() -> void:
		var f: PackedInt32Array = o["f"]
		for fi in f.size() / 4:
			for s in 4:
				var a := f[fi * 4 + s]
				var b := f[fi * 4 + (s + 1) % 4]
				var e := ECO.edge(o, a, b)
				ECO.set_edge(o, a, b, int(e["k"]), e["c"], int(e["s"]) | ECO.SHARP)

	## The ECurve object (its own copy).
	func object() -> Dictionary:
		return o.duplicate(true)

	## Meshed: indexed arrays with only the channels in `ch` - "normal" (the mesher's), "own_normal" (the recorded,
	## blended over each face), "uv" (fuv's), "uv2" (the recorded), "face_uv2" (the mesher's: each face 0..1), "color"
	## (the recorded, blended). VERTEX and INDEX always.
	func arrays(ch: Array) -> Array:
		if int(o.get("level", 0)) == 0:
			return _flat(ch)
		var t0 := Time.get_ticks_usec()
		var r: Dictionary = MESH.mesh_object(o, {"lods": false, "split_material": false})
		if str(r.get("error", "")) != "":
			push_error("fx_ec: %s: %s" % [o["id"], r["error"]])
		var per := (1 << int(r["stats"]["level"])) + 1
		per *= per
		var V := PackedVector3Array()
		var N := PackedVector3Array()
		var U := PackedVector2Array()
		var U2 := PackedVector2Array()
		var C := PackedColorArray()
		var I := PackedInt32Array()
		var own_n := "own_normal" in ch
		var want_u2 := "uv2" in ch
		var want_c := "color" in ch
		for s: Dictionary in r.get("surfaces", []):
			var arr: Array = s["arrays"]
			var vp: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var fu2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var faces: PackedInt32Array = s["faces"]
			var base := V.size()
			V.append_array(vp)
			if "normal" in ch:
				N.append_array(arr[Mesh.ARRAY_NORMAL])
			if "uv" in ch:
				U.append_array(arr[Mesh.ARRAY_TEX_UV])
			if "face_uv2" in ch:
				U2.append_array(fu2)
			if own_n or want_u2 or want_c:
				for vi in vp.size():
					var f := faces[vi / per] * 4
					var q := fu2[vi]
					var w0 := (1.0 - q.x) * (1.0 - q.y)
					var w1 := q.x * (1.0 - q.y)
					var w2 := q.x * q.y
					var w3 := (1.0 - q.x) * q.y
					if own_n:
						var nb := cn[f] * w0 + cn[f + 1] * w1 + cn[f + 2] * w2 + cn[f + 3] * w3
						N.append(nb.normalized() if nb.length_squared() > 1e-20 else cn[f])
					if want_u2:
						U2.append(cu2[f] * w0 + cu2[f + 1] * w1 + cu2[f + 2] * w2 + cu2[f + 3] * w3)
					if want_c:
						C.append(cc[f] * w0 + cc[f + 1] * w1 + cc[f + 2] * w2 + cc[f + 3] * w3)
			for k in idx.size():
				I.append(base + idx[k])
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = V
		if "normal" in ch or own_n:
			out[Mesh.ARRAY_NORMAL] = N
		if "uv" in ch:
			out[Mesh.ARRAY_TEX_UV] = U
		if want_u2 or "face_uv2" in ch:
			out[Mesh.ARRAY_TEX_UV2] = U2
		if want_c:
			out[Mesh.ARRAY_COLOR] = C
		out[Mesh.ARRAY_INDEX] = I
		stats["mesh_us"] = Time.get_ticks_usec() - t0
		return out

	## Level 0 drawn without the mesher (each face its 4 corners - what the mesher gives at level 0, its edge table
	## skipped; split on the shorter diagonal, wound as the mesher winds): "normal" each face's own (flat).
	func _flat(ch: Array) -> Array:
		var t0 := Time.get_ticks_usec()
		var p: PackedVector3Array = o["p"]
		var f: PackedInt32Array = o["f"]
		var fuv: PackedFloat32Array = o["fuv"]
		var nf := f.size() / 4
		var V := PackedVector3Array()
		var N := PackedVector3Array()
		var U := PackedVector2Array()
		var U2 := PackedVector2Array()
		var C := PackedColorArray()
		var I := PackedInt32Array()
		var face_u2 := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		for fi in nf:
			var b := V.size()
			var nw := Vector3.ZERO
			for k in 4:
				var a := p[f[fi * 4 + k]]
				var c := p[f[fi * 4 + (k + 1) % 4]]
				nw += Vector3((a.y - c.y) * (a.z + c.z), (a.z - c.z) * (a.x + c.x), (a.x - c.x) * (a.y + c.y))
			nw = nw.normalized()
			for k in 4:
				var q := fi * 4 + k
				V.append(p[f[q]])
				if "normal" in ch:
					N.append(nw)
				elif "own_normal" in ch:
					N.append(cn[q])
				if "uv" in ch:
					U.append(Vector2(fuv[q * 2], fuv[q * 2 + 1]) if fuv.size() > q * 2 + 1 else Vector2.ZERO)
				if "uv2" in ch:
					U2.append(cu2[q])
				elif "face_uv2" in ch:
					U2.append(face_u2[k])
				if "color" in ch:
					C.append(cc[q])
			# (corners 0 1 2 3 = the mesher's q00 q10 q11 q01 at level 0)
			if V[b].distance_squared_to(V[b + 2]) <= V[b + 1].distance_squared_to(V[b + 3]):
				I.append_array(PackedInt32Array([b, b + 2, b + 1, b, b + 3, b + 2]))
			else:
				I.append_array(PackedInt32Array([b, b + 3, b + 1, b + 1, b + 3, b + 2]))
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = V
		if "normal" in ch or "own_normal" in ch:
			out[Mesh.ARRAY_NORMAL] = N
		if "uv" in ch:
			out[Mesh.ARRAY_TEX_UV] = U
		if "uv2" in ch or "face_uv2" in ch:
			out[Mesh.ARRAY_TEX_UV2] = U2
		if "color" in ch:
			out[Mesh.ARRAY_COLOR] = C
		out[Mesh.ARRAY_INDEX] = I
		stats["mesh_us"] = Time.get_ticks_usec() - t0
		return out

	## An ArrayMesh of `arrays(ch)` (main thread for one used at once by many - see gas_lightning_look.mesh_of), carrying
	## its object (meta "ec_objects").
	func mesh(ch: Array) -> ArrayMesh:
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays(ch))
		m.set_meta("ec_objects", [object()])
		return m


# --- shared builders ---------------------------------------------------------------------------------------------

## A card (QuadMesh's: `size` m, centred, facing +Z, UV (0, 0) at its top left), one face. `mat` its ECurve material id.
static func card_rec(size := Vector2.ONE, mat := "fx.glow", centre := Vector3.ZERO) -> Rec:
	var r := Rec.new("card", mat, 0)
	var h := size * 0.5
	var ix := [r.point(centre + Vector3(-h.x, -h.y, 0)), r.point(centre + Vector3(h.x, -h.y, 0)),
		r.point(centre + Vector3(h.x, h.y, 0)), r.point(centre + Vector3(-h.x, h.y, 0))]
	var n := Vector3.BACK
	r.quad(ix, [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)], [n, n, n, n])
	return r


## A card's mesh (QuadMesh's channels: VERTEX, NORMAL, UV), shared a size and material id; meta "card_size" its size.
static func card(size := Vector2.ONE, mat := "fx.glow") -> ArrayMesh:
	return shared("card|%s|%s|%s" % [size.x, size.y, mat], func() -> ArrayMesh:
		var m := card_rec(size, mat).mesh(["own_normal", "uv"])
		m.set_meta("card_size", size)
		return m)


## A mesh made once a key (`make` -> ArrayMesh): memory, else ec_cache (the user cache on disk, the bake) - a big one
## (a star's sphere) read back in a couple of ms instead of meshed again each run.
static func cached_mesh(key: String, make: Callable) -> ArrayMesh:
	return shared(key, func() -> ArrayMesh:
		var k := "fx_" + key.md5_text() + "_%d_%d" % [ECO.mesher_v(), MESH.table_version()]
		var res: Resource = load("res://scripts/world/ecurve/ec_cache.gd").call("get_or_build", k, make)
		return res as ArrayMesh if res is ArrayMesh else make.call())


## Crossed strips along Y (a streak a particle draws: rain, the solar stream): one quad an axis in `axes` (its half
## width), `h` m up and down; VERTEX only (as the old SurfaceTool streaks). Its own mesh (not shared: the caller may put
## a material on it).
static func strips(axes: Array, h: float, mat := "fx.glow") -> ArrayMesh:
	var r := Rec.new("streak", mat, 0)
	for ax: Vector3 in axes:
		var ix := [r.point(-ax + Vector3(0, -h, 0)), r.point(ax + Vector3(0, -h, 0)), r.point(ax + Vector3(0, h, 0)), r.point(-ax + Vector3(0, h, 0))]
		r.quad_front(ix, -ax.cross(Vector3.UP))
	return r.mesh([])


## A card's mesh of its own (not shared: the caller puts a material on it).
static func own_card(size := Vector2.ONE, mat := "fx.glow") -> ArrayMesh:
	var m := card_rec(size, mat).mesh(["own_normal", "uv"])
	m.set_meta("card_size", size)
	return m


## A grid of points `rows` x `cols` (`at(i, j)` its place; `closed`: each row a loop) as quads (front `front(i, j)` -
## or the order given when it's null), the corners' UVs from `uv_at(i, j)` (a loop's last face reaches u's end: `uv_at`
## is asked at j = cols). Its rows' point indices.
static func grid(r: Rec, rows: int, cols: int, at: Callable, uv_at: Callable, closed: bool, mat := "") -> Array:
	var ids: Array = []
	for i in rows:
		var row := PackedInt32Array()
		for j in cols:
			row.append(r.point(at.call(i, j)))
		ids.append(row)
	var span := cols if closed else cols - 1
	for i in rows - 1:
		for j in span:
			var j1 := (j + 1) % cols
			var ix := [ids[i][j], ids[i][j1], ids[i + 1][j1], ids[i + 1][j]]
			r.quad(ix, [uv_at.call(i, j), uv_at.call(i, j + 1), uv_at.call(i + 1, j + 1), uv_at.call(i + 1, j)], [], [], [], mat)
	return ids


## A ring of points (a loop) closed by a grid cap - a cone's tip, a tube's closed end: `ring` the loop's indices
## (an even count); the cap's faces given `uv` (every corner).
static func close_ring(r: Rec, ring: PackedInt32Array, uv := Vector2.ZERO) -> void:
	var from := r.face_count()
	EK.cap(r.o, ring)
	r.pad(from, uv)


## A cone: its mouth a circle of radius 1 at z 0 (a ring of `n` points on arcs - Catmull-Rom smooth, `level` meshes it
## finer), its point at z 1 - a tiny ring there closed by a grid cap; UV x round it (0..1), y along it (0 the mouth, 1 the
## tip). Faces wound outward.
static func cone_rec(n: int, mat := "fx.glow", level := 1) -> Rec:
	var r := Rec.new("cone", mat, level)
	var ids := grid(r, 2, n, func(i: int, j: int) -> Vector3:
			var a := TAU * j / n
			var rad := 1.0 if i == 0 else TIP
			return Vector3(cos(a) * rad, sin(a) * rad, float(i)),
		func(i: int, j: int) -> Vector2: return Vector2(float(j) / n, float(i)), true)
	close_ring(r, ids[1], Vector2(0.5, 1.0))
	r.smooth([ids[0]])
	return r


## A tube along Y, centred (CylinderMesh's place: `r_top` at y +height/2 - UV y 0 there - `r_bot` at -height/2): a ring of
## `n` points on arcs at each end (Catmull-Rom smooth, `level` meshes it finer), straight between, the ends closed by a
## grid cap when `caps`. UV x round it (0..1), y along it. Faces wound outward.
static func tube_rec(n: int, r_top: float, r_bot: float, height: float, level := 1, caps := true, mat := "fx.glow") -> Rec:
	var r := Rec.new("tube", mat, level)
	var ids := grid(r, 2, n, func(i: int, j: int) -> Vector3:
			var a := TAU * j / n
			var rad := r_top if i == 0 else r_bot
			return Vector3(cos(a) * rad, height * (0.5 - float(i)), sin(a) * rad),
		func(i: int, j: int) -> Vector2: return Vector2(float(j) / n, float(i)), true)
	if caps:
		close_ring(r, ids[0], Vector2(0.5, 0.0))
		close_ring(r, ids[1], Vector2(0.5, 1.0))
	r.smooth([ids[0], ids[1]])
	return r


## A tube's mesh (normals and UV), shared by its sizes.
static func tube(n: int, r_top: float, r_bot: float, height: float, level := 1, caps := true) -> ArrayMesh:
	return shared("tube|%d|%s|%s|%s|%d|%s" % [n, r_top, r_bot, height, level, caps], func() -> ArrayMesh:
		return tube_rec(n, r_top, r_bot, height, level, caps).mesh(["normal", "uv"]))


## A ball of `radius` (a cube-sphere cage, `res` quads a cube face's side, meshed at `level`): normals and UV2 (each face
## 0..1) - shared by its sizes; the cage carried is the unit one (the mesh's points scaled).
static func ball(radius: float, res := 1, level := 2) -> ArrayMesh:
	return shared("ball|%s|%d|%d" % [radius, res, level], func() -> ArrayMesh:
		var m: ArrayMesh = shared("ball_unit|%d|%d" % [res, level], func() -> ArrayMesh:
			return sphere_rec(res, level).mesh(["normal", "face_uv2"]))
		var arr := m.surface_get_arrays(0)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in vs.size():
			vs[i] *= radius
		arr[Mesh.ARRAY_VERTEX] = vs
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.set_meta("ec_objects", m.get_meta("ec_objects"))
		return out)


## A unit sphere's cage (a cube's, no poles), `res` quads a cube face's side at `level` (arc edges: on the sphere);
## `half`: only its northern half (y >= 0: `res` even), open at the equator.
static func sphere_rec(res: int, level: int, mat := "fx.glow", half := false) -> Rec:
	var r := Rec.new("sphere", mat, level)
	var s: Dictionary = EK.quad_sphere("sphere", 1.0, Transform3D.IDENTITY, maxi(res, 1), {"level": level, "mats": [mat]})
	if half:
		s = _upper_half(s)
	r.o["p"] = s["p"]
	r.o["pf"] = s["pf"]
	r.o["e"] = s["e"]
	var f: PackedInt32Array = s["f"]
	var p: PackedVector3Array = s["p"]
	for fi in f.size() / 4:
		var ix := [f[fi * 4], f[fi * 4 + 1], f[fi * 4 + 2], f[fi * 4 + 3]]
		var nn := []
		for k: int in ix:
			nn.append(p[k].normalized())
		r.quad(ix, [], nn)
	return r


## The faces of a sphere cage over its equator (a face's middle y > 0), its points and edge records kept to theirs.
static func _upper_half(s: Dictionary) -> Dictionary:
	var p: PackedVector3Array = s["p"]
	var f: PackedInt32Array = s["f"]
	var keep := PackedInt32Array()
	for fi in f.size() / 4:
		var c := Vector3.ZERO
		for k in 4:
			c += p[f[fi * 4 + k]]
		if c.y > 1e-4:
			keep.append(fi)
	var remap := {}
	var np := PackedVector3Array()
	var npf := PackedByteArray()
	var nf := PackedInt32Array()
	for fi in keep:
		for k in 4:
			var i := f[fi * 4 + k]
			if not remap.has(i):
				remap[i] = np.size()
				np.append(Vector3(p[i].x, maxf(p[i].y, 0.0) if absf(p[i].y) < 1e-5 else p[i].y, p[i].z))
				npf.append(0)
			nf.append(remap[i])
	var ne := {}
	for k: Vector2i in s["e"]:
		if remap.has(k.x) and remap.has(k.y):
			var a: int = remap[k.x]
			var b: int = remap[k.y]
			var rec: Dictionary = (s["e"][k] as Dictionary).duplicate(true)
			ne[Vector2i(mini(a, b), maxi(a, b))] = rec   # (an arc's control is a point on it: no direction to turn)
	var out := s.duplicate()
	out["p"] = np
	out["pf"] = npf
	out["f"] = nf
	out["e"] = ne
	var fm := PackedInt32Array()
	fm.resize(keep.size())
	out["fm"] = fm
	return out


## A ribbon's cage through `pts` (camera-facing: the shader moves its sides apart): two rails RAIL x `unit` either side
## of the line along a fixed perpendicular, one quad a segment (consecutive segments share their points). `corner(i,
## side, seg)` -> [uv, normal, uv2, colour] for point i's side (-1 / 1) in segment `seg`'s face (each face its own
## corners: a segment's direction in them).
static func ribbon_rails(r: Rec, pts: Array, unit: float, corner: Callable, mat := "") -> void:
	var n := pts.size()
	if n < 2:
		return
	var left := PackedInt32Array()
	var right := PackedInt32Array()
	for i in n:
		var a: Vector3 = pts[maxi(i - 1, 0)]
		var b: Vector3 = pts[mini(i + 1, n - 1)]
		var d := (b - a).normalized()
		if d == Vector3.ZERO:
			d = Vector3.UP
		var s := d.cross(Vector3.FORWARD if absf(d.z) < 0.9 else Vector3.RIGHT).normalized() * RAIL * unit
		left.append(r.point(pts[i] - s))
		right.append(r.point(pts[i] + s))
	for i in n - 1:
		var c0: Array = corner.call(i, -1.0, i)
		var c1: Array = corner.call(i, 1.0, i)
		var c2: Array = corner.call(i + 1, 1.0, i)
		var c3: Array = corner.call(i + 1, -1.0, i)
		r.quad([left[i], right[i], right[i + 1], left[i + 1]], [c0[0], c1[0], c2[0], c3[0]], [c0[1], c1[1], c2[1], c3[1]],
			[c0[2], c1[2], c2[2], c3[2]], [c0[3], c1[3], c2[3], c3[3]], mat)


## A ribbon through `pts` turned to the eye at `eye` (each piece's side across its line and the eye's direction - at a
## kink the two pieces' sides blended), `width(i)` m either side of point i; UV x along (0..1), y across (0 / 1); each
## quad facing as the old triangles did.
static func eye_ribbon(r: Rec, pts: Array, eye: Vector3, width: Callable, mat := "") -> void:
	var n := pts.size() - 1
	if n < 1:
		return
	var segs: Array = []
	for i in n:
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		segs.append((p1 - p0).cross(eye - p0).normalized())
	ribbon(r, pts, func(i: int) -> Vector3:
			var s: Vector3 = segs[0] if i == 0 else (segs[n - 1] if i == n else (segs[i - 1] as Vector3) + (segs[i] as Vector3))
			if s.length_squared() < 1e-12:
				s = segs[mini(i, n - 1)]
			return s.normalized() * float(width.call(i)),
		func(i: int, s: float) -> Vector2: return Vector2(float(i) / n, 0.0 if s < 0.0 else 1.0),
		func(i: int) -> Vector3: return -(segs[i] as Vector3).cross((pts[i + 1] as Vector3) - (pts[i] as Vector3)), mat)


## A ribbon through `pts` with its sides `side(i)` from each point (already its width; consecutive pieces share their
## points), each quad turned to `front_of(i)` (the old triangles' front), UV from `uv(i, s)` (s -1 / 1).
static func ribbon(r: Rec, pts: Array, side: Callable, uv: Callable, front_of: Callable, mat := "") -> void:
	var n := pts.size()
	if n < 2:
		return
	var lo := PackedInt32Array()
	var hi := PackedInt32Array()
	for i in n:
		var s: Vector3 = side.call(i)
		lo.append(r.point(pts[i] - s))
		hi.append(r.point(pts[i] + s))
	for i in n - 1:
		r.quad_front([lo[i], hi[i], hi[i + 1], lo[i + 1]], front_of.call(i),
			[uv.call(i, -1.0), uv.call(i, 1.0), uv.call(i + 1, 1.0), uv.call(i + 1, -1.0)], [], [], [], mat)


# --- the model ---------------------------------------------------------------------------------------------------

## An ECM of `entries` [[layer id, name, Rec or object, opts {part}]...] (§10: "body" the main one, "part:<id>" the
## others; every object neutral; ids "<layer's part or body>/<name>").
static func model(name: String, entries: Array) -> Dictionary:
	var layers: Array = []
	var by := {}
	for e: Array in entries:
		var lid := str(e[0])
		var o: Dictionary = (e[2] as Rec).object() if e[2] is Rec else (e[2] as Dictionary).duplicate(true)
		if (o["f"] as PackedInt32Array).is_empty():
			continue
		var part := "" if lid == "body" else lid.trim_prefix("part:")
		if not by.has(lid):
			by[lid] = ECM.layer(lid, str(e[1]), [], {"part": part})
			layers.append(by[lid])
		var objs: Array = by[lid]["objects"]
		o["id"] = "%s/%s" % ["body" if part == "" else part, str(o["id"]).get_file()]
		if objs.any(func(x: Dictionary) -> bool: return x["id"] == o["id"]):
			o["id"] = "%s.%d" % [o["id"], objs.size() + 1]
		o["state"] = ECO.NEUTRAL
		o["part"] = part
		objs.append(o)
	return ECM.make(name, layers)


## Every object of `ecm` valid and neutral, its layers within LAYERS: "" or why not.
static func check(ecm: Dictionary) -> String:
	for l: Dictionary in ecm.get("layers", []):
		var lid := str(l["id"])
		if lid != "body" and not lid.begins_with("part:"):
			return "layer %s not in LAYERS" % lid
		for o: Dictionary in l["objects"]:
			var why := ECO.validate(o)
			if why != "":
				return "%s: %s" % [o["id"], why]
			if int(o.get("state", 0)) != ECO.NEUTRAL:
				return "%s: not neutral" % o["id"]
	return ""


## The ECurve objects a mesh carries (meta "ec_objects"), or a node's meshes' (a tree).
static func objects_of(x: Variant) -> Array:
	if x is Resource and (x as Resource).has_meta("ec_objects"):
		return (x as Resource).get_meta("ec_objects")
	var out: Array = []
	if x is Node:
		if x is MeshInstance3D and (x as MeshInstance3D).mesh != null:
			out.append_array(objects_of((x as MeshInstance3D).mesh))
		if x is GPUParticles3D and (x as GPUParticles3D).draw_pass_1 != null:
			out.append_array(objects_of((x as GPUParticles3D).draw_pass_1))
		for c in (x as Node).get_children():
			out.append_array(objects_of(c))
	return out


## A node tree's model (each mesh's objects a layer: the node's name) - put on the look's root as meta "ec_model".
static func model_of(root: Node, name := "") -> Dictionary:
	var entries: Array = []
	var first := true
	for mi in _meshes_in(root):
		for o: Dictionary in objects_of((mi as MeshInstance3D).mesh if mi is MeshInstance3D else (mi as GPUParticles3D).draw_pass_1):
			entries.append(["body" if first else "part:" + str(mi.name).to_snake_case(), str(mi.name), o])
		first = false
	return model(name if name != "" else str(root.name), entries)


static func _meshes_in(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D or n is GPUParticles3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_meshes_in(c))
	return out
