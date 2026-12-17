extends RefCounted
## The vehicles and props as spline cages (track S6 of "every asset as generator cages", always on - the switch USE_EC /
## Engine meta "props_ec" / set_ec is gone, 2026-12-11). Each look draws into a recorder and gives the arrays the game
## reads (meshed by the one shared ECurve mesher, ec_mesher.gd, at ship_cage.GAME_LEVEL - LodKit decimates them) plus
## "model": its ECM (layers "body" + one a moving piece, every object neutral, no booleans) - so every contract the
## game reads (keys, meshes, sockets, joints, moving parts, collision) is as it was.
## - EmpireKit.Mesher looks (hover barge, farm vehicles, loader, cargo arm, container, crates, waystone): station_ec's
##   cage Rec (ship_cage.gd's: boxes 8 corners in the part's level-0 "flat" object, cylinders rings of 8 on arcs, lathes
##   and domes with poles as 2 x 2 grids) - `mesher()`, `commit(m)` (an ArrayMesh carrying its objects in the meta
##   "ec_objects"), `concat` (several recorders' arrays as one surface).
## - EquipmentLook.Mesher (helmets, arm guards, shields, the weapons): `EqRec`, the same idea for pbr_vc's format (COLOR
##   the linear albedo, CUSTOM0 metal / roughness / glow / slot): boxes and blades flat (a box 8 points), a grid surface
##   a cage of the rows / columns its shape needs (Catmull-Rom AUTO smooth edges), not a point a vertex.
## - Raw arrays (the loot pouch, the light effects): `Quads`, faces given by their corners, meshed back to indexed arrays.
## A face's material is "gear.<name>" / "loot.<name>" (data/ecurve/material_ids.json); its colour and custom data
## ride on the face (fa; the corners' kept for the arrays out).
## `old()` is only the stand-in drawn while a cage is made on a worker (the plain mesher, same contract: soon()) - never
## kept. Plain data; any thread. No class_name (loaded by path - live code).

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const MESH := preload("res://scripts/world/ecurve/ec_mesher.gd")
const EQL := preload("res://scripts/world/looks/equipment_look.gd")

const EDITED := preload("res://scripts/world/ecurve/ec_edited.gd")
const GAME_LEVEL := 1   # (ship_cage.GAME_LEVEL)
const SEC := preload("res://scripts/world/models/station_ec.gd")
## Faces an object holds before the next group starts another (whole groups - a box, a cylinder - never split): each
## object a worker's task, so a prop meshes on several at once.
const CHUNK := 160


static var _off := {}            # thread id -> depth: building the old way now (old())
static var _lock := Mutex.new()
static var _soon := {}           # key -> {"v": made} or {"job": Jobs id, "out": {v}} (soon())


## Whether the props are made as cages on this thread (always, but inside old(): the stand-in while a cage is made).
static func use_ec() -> bool:
	_lock.lock()
	var off := _off.has(OS.get_thread_caller_id())
	_lock.unlock()
	return not off and EDITED.cages()   # (the game's props are plain meshes - ECurve cages only in Morpheas, the user 2026-12-17: ec_edited.gd)


## `fn`'s result built with the plain mesher (on this thread only, while it runs): the stand-in drawn while a cage isn't
## made yet - the same contract, fast, never kept.
static func old(fn: Callable) -> Variant:
	var id := OS.get_thread_caller_id()
	_lock.lock()
	_off[id] = int(_off.get(id, 0)) + 1
	_lock.unlock()
	var v: Variant = fn.call()
	_lock.lock()
	_off[id] = int(_off[id]) - 1
	if int(_off[id]) <= 0:
		_off.erase(id)
	_lock.unlock()
	return v


## (Main thread) What `fn` makes under `key` (a cage build - tens of ms): made on a worker the first time it's asked
## for; null until it's done (draw the old() build meanwhile), then the same value every time. Never blocks.
static func soon(key: String, fn: Callable) -> Variant:
	var j: Variant = _soon.get(key)
	if j == null:
		var out := {}
		_soon[key] = {"job": Jobs.add(func(): out["v"] = fn.call(), false, "Prop cages: " + key), "out": out}
		return null
	var d: Dictionary = j
	if d.has("v"):
		return d["v"]
	if not Jobs.done(int(d["job"])):
		return null
	Jobs.wait(int(d["job"]))
	var v: Variant = (d["out"] as Dictionary).get("v")
	_soon[key] = {"v": v}
	lod(v)
	return v


## (Tests, a warm-up's end) soon()'s value, waited for.
static func soon_now(key: String, fn: Callable) -> Variant:
	var v: Variant = soon(key, fn)
	if v == null:
		Jobs.wait(int(_soon[key]["job"]))
		v = soon(key, fn)
	return v


## Whether soon(key) has its value (asked for and done).
static func ready(key: String) -> bool:
	var j: Variant = _soon.get(key)
	return j is Dictionary and ((j as Dictionary).has("v") or Jobs.done(int(j["job"])))


## (The title - CosmosWarm) The cages the game makes on the main thread - the loader, the containers,
## the crates, every equipment look - started on workers now, so none is ever made in a frame.
static func warm() -> void:
	var LL: GDScript = load("res://scripts/world/looks/loader_look.gd")
	soon("loader|ec", func(): return LL.call("build", 0, {}))
	var CL: GDScript = load("res://scripts/world/looks/container_look.gd")
	for st in int(CL.get("STYLES")):
		soon("container|ec%d" % st, func(): return CL.call("_make", st))
	for red: bool in [false, true]:
		soon("crate|ec%s" % red, func(): return crate(red))
	var rig: GDScript = load("res://scripts/world/models/equip_rig.gd")
	if rig.has_method("warm_cages"):
		rig.call("warm_cages")


## A crate's cage mesh (EmpireKit.crate_mesh's, built here: any thread, nothing cached).
static func crate(red: bool) -> ArrayMesh:
	var m := mesher()
	EmpireKit.crate(m, Vector3.ZERO, Vector3(1.2, 0.88, 1.3), red)
	return commit(m)


## A cache key's tail for what's made now ("|ec" when cages).
static func tag() -> String:
	return "|ec" if use_ec() else ""


# --- EmpireKit.Mesher looks: D1's recorder ---------------------------------------------------------------------

## A mesher: station_ec's cage Rec - the same arrays out, made of spline cages (the plain one inside old()).
static func mesher() -> EmpireKit.Mesher:
	if not use_ec():
		return EmpireKit.Mesher.new()
	var r := SEC.mesher("body")
	r.set_meta("ec_chunk", CHUNK)   # (its loose faces in objects of ~CHUNK faces: meshed on workers side by side)
	return r


static func is_rec(m: Variant) -> bool:
	return m is Object and ((m as Object).has_method("ec_objects") or (m as Object).has_method("ec_object"))


## `m`'s mesh (a recorder's carries its objects: meta "ec_objects").
static func commit(m: EmpireKit.Mesher) -> ArrayMesh:
	var mesh := m.commit()
	if is_rec(m):
		mesh.set_meta("ec_objects", m.call("ec_objects"))
	lod(mesh)
	return mesh


## (Main thread) The levels of detail (LodKit: made on a worker, swapped in) of the meshes in `v` (a mesh, or a Dictionary / Array
## of them) - the game's meshes always go through LOD; once each; nothing on a worker (the main thread's asking for it later does it).
static func lod(v: Variant) -> void:
	if OS.get_thread_caller_id() != OS.get_main_thread_id():
		return
	if v is ArrayMesh:
		var mesh := v as ArrayMesh
		if mesh.has_meta("props_lod") or mesh.get_surface_count() == 0:
			return
		mesh.set_meta("props_lod", true)
		var sf: Array = []
		for i in mesh.get_surface_count():
			if mesh.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES or mesh.surface_get_format(i) & (Mesh.ARRAY_FORMAT_CUSTOM0 | Mesh.ARRAY_FORMAT_CUSTOM1):
				return
			sf.append(mesh.surface_get_arrays(i))
		LodKit.later(mesh, sf)
	elif v is Dictionary:
		for k in v:
			lod(v[k])
	elif v is Array:
		for x in v:
			lod(x)


## Recorders meshed at once (a worker each: ship_ec.prime) - their arrays() ready, cached.
static func prime(recs: Array) -> void:
	ShipKit.ec().call("prime", recs)


## Non-indexed surface arrays (vertex, normal, colour, uv - EmpireKit's) joined into one.
static func concat(list: Array) -> Array:
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for ch in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV]:
		var acc: Variant = null
		for a: Array in list:
			if a.size() != Mesh.ARRAY_MAX or a[ch] == null:
				continue
			if acc == null:
				acc = a[ch].duplicate()
			else:
				acc.append_array(a[ch])
		out[ch] = acc
	if out[Mesh.ARRAY_VERTEX] == null:
		out[Mesh.ARRAY_VERTEX] = PackedVector3Array()
	return out


# --- the model ------------------------------------------------------------------------------------------------

## The ECurve objects a source holds: a recorder (Rec, EqRec, Quads), a mesh made by commit(), or a list of them.
static func objects_of(src: Variant) -> Array:
	if src is Array:
		var all: Array = []
		for s in src:
			all.append_array(objects_of(s))
		return all
	if src is Resource and (src as Resource).has_meta("ec_objects"):
		return (src as Resource).get_meta("ec_objects")
	if src is Object and (src as Object).has_method("ec_objects"):
		return src.call("ec_objects")
	if src is Object and (src as Object).has_method("ec_object"):
		var o: Dictionary = src.call("ec_object")
		return [] if (o["f"] as PackedInt32Array).is_empty() else [o]
	return []


## An ECM (§1.2, §10) from `entries` [[layer id, layer name, source, opts {part, pivot, xf, bone}]...]: "body" the
## main mass, "part:<id>" a moving piece (its part `id`), "glow" the light effects' shapes (drawn additive, never
## moving); object ids "<layer's part or body>/<name>", unique; every
## object neutral.
static func model(name: String, entries: Array) -> Dictionary:
	var layers := {}
	var order: Array = []
	var taken := {}
	for e: Array in entries:
		var lid := str(e[0])
		var opts: Dictionary = e[3] if e.size() > 3 else {}
		var objs := objects_of(e[2])
		if objs.is_empty():
			continue
		var part := str(opts.get("part", lid.trim_prefix("part:") if lid.begins_with("part:") else ""))
		if not layers.has(lid):
			var lo := {"part": part}
			for k in ["pivot", "xf"]:
				if opts.has(k):
					lo[k] = opts[k]
			layers[lid] = ECM.layer(lid, str(e[1]), [], lo)
			order.append(lid)
		var pre := lid.trim_prefix("part:")
		for o: Dictionary in objs:
			var c := o.duplicate()
			var id := pre + "/" + str(o["id"]).get_file()
			if taken.has(id):
				var k := 2
				while taken.has("%s.%d" % [id, k]):
					k += 1
				id = "%s.%d" % [id, k]
			taken[id] = true
			c["id"] = id
			c["state"] = ECO.NEUTRAL
			c["part"] = part
			if opts.has("bone"):
				c["bone"] = str(opts["bone"])
			(layers[lid]["objects"] as Array).append(c)
	var ls: Array = []
	for lid in order:
		ls.append(layers[lid])
	return ECM.make(name, ls)


## Whether every layer id of `ecm` is one `allowed` lists ([[id, name]...]; an id ending "*": any with that start).
static func layers_ok(ecm: Dictionary, allowed: Array) -> String:
	for l: Dictionary in ecm.get("layers", []):
		var lid := str(l["id"])
		var ok := false
		for d: Array in allowed:
			var pat := str(d[0])
			ok = ok or lid == pat or pat.ends_with("*") and lid.begins_with(pat.trim_suffix("*"))
		if not ok:
			return "layer %s not in LAYERS" % lid
	return ""


## Every object of `ecm` valid (ECO.validate) and neutral: "" or why not.
static func check(ecm: Dictionary) -> String:
	for l: Dictionary in ecm.get("layers", []):
		for o: Dictionary in l["objects"]:
			var why := ECO.validate(o)
			if why != "":
				return "%s: %s" % [o["id"], why]
			if int(o["state"]) != ECO.NEUTRAL:
				return "%s: not neutral" % o["id"]
	return ""


# --- effects: the additive light shapes (design §13 - every mesh an ECurve object) --------------------------------

const FX_MAT := "fx.glow"
const FX_RING := 8


## An effect's recorder: a cage at level 2 (the game draws it at ship_cage.GAME_LEVEL), rings of 8 on smooth edges,
## each face its four corners' colours (bilinear over the mesh - bright roots, clear tips).
static func fx() -> Quads:
	return Quads.new("glow", 2)


static func _fx_face(q: Quads, ps: Array, cs: Array, grp: int) -> void:
	var n: Vector3 = (ps[2] - ps[0]).cross(ps[3] - ps[1])
	n = n.normalized() if n.length_squared() > 1e-16 else Vector3.UP
	var x := Color(0, 0, 0, 0)
	q.face(ps, [n, n, n, n], cs, [x, x, x, x], FX_MAT, grp)


## A ring of `seg` points round `c` in the plane of `side` / `up` (radius r) - the cage's own: the rest of a circle is the
## smooth edge's curve between them.
static func _fx_ring_pts(c: Vector3, side: Vector3, up: Vector3, r: float) -> Array:
	var out: Array = []
	for i in FX_RING:
		var t := TAU * i / FX_RING
		out.append(c + (side * cos(t) + up * sin(t)) * r)
	return out


## A cone of light from `a` (radius ra, colour ca) to `b` (rb, clear): a ring of 8 each end, 8 quads between (`seg`
## is no longer a point count - the smooth edges draw the rest).
static func fx_cone(q: Quads, a: Vector3, b: Vector3, ra: float, rb: float, ca: Color, _seg := 14) -> void:
	var ax := (b - a).normalized()
	var side := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := ax.cross(side)
	var clear := Color(0, 0, 0, 0)
	q.group()
	var g := q.smooth_group()
	var ra_p := _fx_ring_pts(a, side, up, ra)
	var rb_p := _fx_ring_pts(b, side, up, rb)
	for i in FX_RING:
		var j := (i + 1) % FX_RING
		_fx_face(q, [ra_p[i], ra_p[j], rb_p[j], rb_p[i]], [ca, ca, clear, clear], g)
	q.auto_ring(ra_p)
	q.auto_ring(rb_p)


## A flat ring on the ground round `c` (y up): clear at r0, `col` at its middle, clear at r1 - two rows of 8 quads.
static func fx_ring(q: Quads, c: Vector3, r0: float, r1: float, col: Color, _seg := 20) -> void:
	var clear := Color(0, 0, 0, 0)
	var rm := (r0 + r1) * 0.5
	q.group()
	var g := q.smooth_group()
	var rings := [_fx_ring_pts(c, Vector3.RIGHT, Vector3.BACK, r0), _fx_ring_pts(c, Vector3.RIGHT, Vector3.BACK, rm),
		_fx_ring_pts(c, Vector3.RIGHT, Vector3.BACK, r1)]
	var cols := [clear, col, clear]
	for k in 2:
		for i in FX_RING:
			var j := (i + 1) % FX_RING
			_fx_face(q, [rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]], [cols[k], cols[k], cols[k + 1], cols[k + 1]], g)
	for k in 3:
		q.auto_ring(rings[k])


## A disc of light round `c` in the plane of `u`, `v` (radius r): `col` at the middle, clear at the rim - a pole as a
## 2 x 2 grid: four quads a ring of 8 round it.
static func fx_disc(q: Quads, c: Vector3, u: Vector3, v: Vector3, r: float, col: Color, _seg := 16) -> void:
	var clear := Color(0, 0, 0, 0)
	q.group()
	var g := q.smooth_group()
	var ring := _fx_ring_pts(c, u, v, r)
	var n := u.cross(v).normalized()
	for k in FX_RING / 2:
		var ps := [c, ring[2 * k], ring[2 * k + 1], ring[(2 * k + 2) % FX_RING]]
		_fx_face(q, ps if (ps[1] - ps[0]).cross(ps[3] - ps[0]).dot(n) >= 0.0 else [ps[0], ps[3], ps[2], ps[1]],
			[col, clear, clear, clear], g)
	q.auto_ring(ring)


## An effect's arrays as the old SurfaceTool's: vertex and colour a triangle corner each (unshaded: no normals, no index).
static func fx_arrays(q: Quads) -> Array:
	var a: Array = q.arrays(false)
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var v0: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var c0: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var V := PackedVector3Array()
	var C := PackedColorArray()
	V.resize(idx.size())
	C.resize(idx.size())
	for k in idx.size():
		V[k] = v0[idx[k]]
		C[k] = c0[idx[k]]
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = V
	out[Mesh.ARRAY_COLOR] = C
	return out


## An effect's mesh, carrying its objects (meta "ec_objects").
static func fx_mesh(q: Quads) -> ArrayMesh:
	var am := ArrayMesh.new()
	var a := fx_arrays(q)
	if not (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	am.set_meta("ec_objects", q.ec_objects())
	return am


# --- recorders for raw arrays ------------------------------------------------------------------------------------

## Faces recorded as one ECurve object (quads only - a triangle becomes three quads; points welded within a group;
## a face that would make the cage non-manifold gets points of its own), each with its corners' normals (the crease
## rule), colours and custom data (CUSTOM0's four floats) - meshed back into indexed arrays (`arrays`).
class Quads extends RefCounted:
	const WELD := 1e4
	const CREASE := 0.9995
	const RING := 8              # points round a round thing (ship_cage.RING)
	const FIT_TOL := 0.0025      # m: a grid's row / column dropped within this of its neighbours' line
	const CREASE_DEG := 40.0     # a grid's row turning more than this a crease

	var o: Dictionary
	var weld := {}
	var dir := {}
	var sg := 0
	var stats := {"faces": 0, "split_tris": 0, "unwelded": 0, "mesh_us": 0, "objects": 0}
	var _out: Array = []
	var objs: Array = []        # every object made (o the one faces go to)
	var chunk := 0              # faces an object holds before the next group starts another (0: one object)
	var _name := ""
	var _level := 0
	var own_normals := false    # the recorded corner normals blended over each face (not the mesher's): the old shading exactly

	func _init(name := "piece", level := 0, chunk_faces := CHUNK) -> void:
		_name = name
		_level = level
		chunk = chunk_faces
		_new()

	func _new() -> void:
		o = ECO.make(_name, _name, PackedStringArray(), _level)
		o["split_material"] = false
		o["fa"] = PackedColorArray()
		o["_fn"] = PackedVector3Array()
		o["_fc"] = PackedColorArray()
		o["_fx"] = PackedColorArray()
		o["_sg"] = PackedInt32Array()
		o["_slots"] = {}
		objs.append(o)
		weld = {}
		dir = {}

	## A new group: nothing from here welds onto what came before (and, past `chunk` faces, into a new object).
	func group() -> void:
		weld = {}
		if chunk > 0 and (o["f"] as PackedInt32Array).size() >= 4 * chunk:
			_new()

	## A smooth group's number (its faces' shared edges never sharp).
	func smooth_group() -> int:
		sg += 1
		return sg

	func face_count() -> int:
		var n := 0
		for x: Dictionary in objs:
			n += (x["f"] as PackedInt32Array).size() / 4
		return n

	func _slot(id: String) -> int:
		var sl: Dictionary = o["_slots"]
		if not sl.has(id):
			var m: PackedStringArray = o["mats"]
			m.append(id)
			o["mats"] = m
			sl[id] = m.size() - 1
		return sl[id]

	func _pt(q: Vector3, fresh: bool) -> int:
		var k := Vector3i(roundi(q.x * WELD), roundi(q.y * WELD), roundi(q.z * WELD))
		if not fresh and weld.has(k):
			return weld[k]
		var p: PackedVector3Array = o["p"]
		var pf: PackedByteArray = o["pf"]
		p.append(q)
		pf.append(0)
		o["p"] = p
		o["pf"] = pf
		if not fresh:
			weld[k] = p.size() - 1
		return p.size() - 1

	## A face on `ps` (4 positions, counter-clockwise seen from outside) with its corners' normals `ns`, colours `cs`
	## and custom `xs` (Colors), material `mat`, smooth group `grp` (0: none).
	func face(ps: Array, ns: Array, cs: Array, xs: Array, mat: String, grp := 0) -> void:
		var ix: Array = []
		var keep: Array = []
		for k in 4:
			var i := _pt(ps[k], false)
			if not ix.has(i):
				ix.append(i)
				keep.append(k)
		if ix.size() < 3:
			return
		if ix.size() == 3:
			var a: int = keep[0]
			var b: int = keep[1]
			var c: int = keep[2]
			tri([ps[a], ps[b], ps[c]], [ns[a], ns[b], ns[c]], [cs[a], cs[b], cs[c]], [xs[a], xs[b], xs[c]], mat, grp)
			return
		var bad := false
		for k in 4:
			bad = bad or dir.has(Vector2i(ix[k], ix[(k + 1) % 4]))
		if bad:
			stats["unwelded"] += 1
			ix = []
			for k in 4:
				ix.append(_pt(ps[k], true))
		for k in 4:
			dir[Vector2i(ix[k], ix[(k + 1) % 4])] = true
		var f: PackedInt32Array = o["f"]
		f.append_array(PackedInt32Array([ix[0], ix[1], ix[2], ix[3]]))
		o["f"] = f
		var fm: PackedInt32Array = o["fm"]
		fm.append(_slot(mat))
		o["fm"] = fm
		var fa: PackedColorArray = o["fa"]
		fa.append(cs[0])
		o["fa"] = fa
		var fn: PackedVector3Array = o["_fn"]
		var fc: PackedColorArray = o["_fc"]
		var fx: PackedColorArray = o["_fx"]
		for k in 4:
			fn.append(ns[k])
			fc.append(cs[k])
			fx.append(xs[k])
		o["_fn"] = fn
		o["_fc"] = fc
		o["_fx"] = fx
		var sgs: PackedInt32Array = o["_sg"]
		sgs.append(grp)
		o["_sg"] = sgs
		o.erase("_done")
		_out = []
		stats["faces"] += 1

	## A triangle (counter-clockwise from outside) as three quads: its corners, its sides' middles, its middle.
	func tri(ps: Array, ns: Array, cs: Array, xs: Array, mat: String, grp := 0) -> void:
		var a: Vector3 = ps[0]
		var b: Vector3 = ps[1]
		var c: Vector3 = ps[2]
		if (b - a).cross(c - a).length_squared() < 1e-16:
			return
		stats["split_tris"] += 1
		var m3 := func(arr: Array, i: int, j: int) -> Variant:
			if arr[i] is Vector3:
				return ((arr[i] as Vector3) + (arr[j] as Vector3)).normalized()
			return (arr[i] as Color).lerp(arr[j], 0.5)
		var mid := func(arr: Array) -> Variant:
			if arr[0] is Vector3:
				return ((arr[0] as Vector3) + (arr[1] as Vector3) + (arr[2] as Vector3)).normalized()
			return ((arr[0] as Color) + (arr[1] as Color) + (arr[2] as Color)) / 3.0
		var P := [a, b, c, (a + b) * 0.5, (b + c) * 0.5, (c + a) * 0.5, (a + b + c) / 3.0]
		var N := [ns[0], ns[1], ns[2], m3.call(ns, 0, 1), m3.call(ns, 1, 2), m3.call(ns, 2, 0), mid.call(ns)]
		var C := [cs[0], cs[1], cs[2], m3.call(cs, 0, 1), m3.call(cs, 1, 2), m3.call(cs, 2, 0), mid.call(cs)]
		var X := [xs[0], xs[1], xs[2], m3.call(xs, 0, 1), m3.call(xs, 1, 2), m3.call(xs, 2, 0), mid.call(xs)]
		for q: Array in [[0, 3, 6, 5], [1, 4, 6, 3], [2, 5, 6, 4]]:
			face([P[q[0]], P[q[1]], P[q[2]], P[q[3]]], [N[q[0]], N[q[1]], N[q[2]], N[q[3]]], [C[q[0]], C[q[1]], C[q[2]], C[q[3]]],
				[X[q[0]], X[q[1]], X[q[2]], X[q[3]]], mat, grp)

	## The point at `p` in this group (-1: none).
	func _find(p: Vector3) -> int:
		return int(weld.get(Vector3i(roundi(p.x * WELD), roundi(p.y * WELD), roundi(p.z * WELD)), -1))

	## The edge pa - pb (if this group has it) a smooth Catmull-Rom curve (AUTO: its handles follow the points); `sharp`: a crease.
	func auto_edge(pa: Vector3, pb: Vector3, sharp := false) -> void:
		var a := _find(pa)
		var b := _find(pb)
		if a < 0 or b < 0 or a == b or not (dir.has(Vector2i(a, b)) or dir.has(Vector2i(b, a))):
			return
		var s := int(ECO.edge(o, a, b)["s"]) | ECO.AUTO
		if sharp:
			s |= ECO.SHARP
		ECO.set_edge(o, a, b, ECO.BEZIER, PackedVector3Array(), s)

	## The ring's edges (a closed loop of points) smooth.
	func auto_ring(ring: Array, sharp := false) -> void:
		for i in ring.size():
			auto_edge(ring[i], ring[(i + 1) % ring.size()], sharp)

	## A surface sampled `P` (rows of columns of points, `wrap`: the columns close round) as a cage with the fewest
	## points: a ring of 8 where there are more columns, the rows (and, open, the columns) kept where a line of the surface
	## is off its neighbours' by more than `tol` (Douglas-Peucker), poles (a row all one point) a 2 x 2 grid of quads
	## (four a ring of 8), every edge a smooth AUTO curve, a row where the surface turns more than CREASE_DEG a crease. Faces
	## counter-clockwise from outside (the surface turned to face out from its middle, `flip`: in; `both`: drawn both
	## ways), corners with their smooth vertex normals, colour `c`, custom `x`, material `mat`.
	func grid_cage(P: Array, wrap: bool, mat: String, c: Color, x: Color, flip := false, both := false, tol := FIT_TOL, row_cols := [], mats := []) -> void:
		var nr := P.size()
		var nc: int = (P[0] as Array).size()
		if nr < 2 or nc < 2:
			return
		var forced := {}   # (rows where a colour or a material changes stay)
		for j in range(1, nr - 1):
			if (not row_cols.is_empty() and (row_cols[j] != row_cols[j - 1] or row_cols[j] != row_cols[j + 1])) \
					or (not mats.is_empty() and mats[j] != mats[j - 1]):
				forced[j] = true
		var rk := _fit_lines(P, tol, forced)
		var ck: Array = []
		if wrap:
			if nc > RING:
				for k in RING:
					var ci := roundi(float(k) * nc / RING) % nc
					if not ck.has(ci):
						ck.append(ci)
			else:
				ck = range(nc)
		else:
			var T: Array = []
			for i in nc:
				var col: Array = []
				for j in nr:
					col.append(P[j][i])
				T.append(col)
			ck = _fit_lines(T, tol)
		var R: Array = []
		for j: int in rk:
			var row: Array = []
			for i: int in ck:
				row.append(P[j][i])
			R.append(row)
		var rn := R.size()
		var cn := ck.size()
		var cols := cn
		var span := cn if wrap else cn - 1
		# the faces' corner indices (row, column)
		var quads: Array = []
		for j in rn - 1:
			for i in span:
				quads.append([Vector2i(j, i), Vector2i(j, (i + 1) % cn), Vector2i(j + 1, (i + 1) % cn), Vector2i(j + 1, i)])
		var acc: Dictionary = {}
		var mid := Vector3.ZERO
		var cnt := 0
		for row: Array in R:
			for pt: Vector3 in row:
				mid += pt
				cnt += 1
		mid /= maxf(1.0, cnt)
		for qd: Array in quads:
			var pa: Vector3 = R[qd[0].x][qd[0].y]
			var pb: Vector3 = R[qd[1].x][qd[1].y]
			var pc: Vector3 = R[qd[2].x][qd[2].y]
			var fn := (pc - pa).cross(pb - pa)
			for v: Vector2i in qd:
				acc[v] = (acc.get(v, Vector3.ZERO) as Vector3) + fn
		var outward := 0.0
		for v: Vector2i in acc:
			var an: Vector3 = acc[v]
			if an.length() > 1e-12:
				outward += an.normalized().dot((R[v.x][v.y] as Vector3) - mid)
		var turn := (outward < 0.0) != flip
		var pole_a := _is_pole(R[0])
		var pole_b := _is_pole(R[rn - 1])
		var sharp_rows := {}
		for j in range(1, rn - 1):
			var d0 := Vector3.ZERO
			var d1 := Vector3.ZERO
			for i in cn:
				d0 += ((R[j][i] as Vector3) - (R[j - 1][i] as Vector3)).normalized()
				d1 += ((R[j + 1][i] as Vector3) - (R[j][i] as Vector3)).normalized()
			if d0.length() > 1e-6 and d1.length() > 1e-6 and rad_to_deg(d0.angle_to(d1)) > CREASE_DEG:
				sharp_rows[j] = true
		for pass_i in (2 if both else 1):
			var inv := turn != (pass_i == 1)
			group()
			var grp := smooth_group()
			var P3 := func(v: Vector2i) -> Vector3: return R[v.x][v.y]
			var N3 := func(v: Vector2i) -> Vector3:
				var an: Vector3 = acc.get(v, Vector3.UP)
				an = an.normalized() if an.length() > 1e-12 else Vector3.UP
				return -an if inv else an
			var emit := func(vs: Array, jj: int) -> void:
				if not inv:
					vs = [vs[0], vs[3], vs[2], vs[1]]
				var ps: Array = []
				var ns: Array = []
				var cs: Array = []
				for v: Vector2i in vs:
					ps.append(P3.call(v))
					ns.append(N3.call(v))
					cs.append(c if row_cols.is_empty() else row_cols[rk[v.x]])
				face(ps, ns, cs, [x, x, x, x], mat if mats.is_empty() else mats[rk[jj]], grp)
			var pole_ok := wrap and cn % 2 == 0
			for j in rn - 1:
				if pole_ok and ((j == 0 and pole_a) or (j == rn - 2 and pole_b)):
					for k in cn / 2:
						var i0 := 2 * k
						var i1 := 2 * k + 1
						var i2 := (2 * k + 2) % cn
						if j == 0 and pole_a:
							emit.call([Vector2i(0, 0), Vector2i(1, i2), Vector2i(1, i1), Vector2i(1, i0)], j)
						else:
							emit.call([Vector2i(j, i0), Vector2i(j, i1), Vector2i(j, i2), Vector2i(j + 1, 0)], j)
					continue
				for i in span:
					emit.call(quads[j * span + i], j)
			# the edges: a smooth curve where its neighbours along the line are about as far (Catmull-Rom between a short
			# span and a long one overshoots - those stay straight), a turned row's rings creases
			for j in rn:
				for i in span:
					var a: Vector3 = R[j][i]
					var b: Vector3 = R[j][(i + 1) % cn]
					var prv: Vector3 = R[j][(i + cn - 1) % cn] if wrap or i > 0 else Vector3.INF
					var nxt: Vector3 = R[j][(i + 2) % cn] if wrap or i + 2 < cn else Vector3.INF
					if _even(prv, a, b, nxt):
						auto_edge(a, b, sharp_rows.has(j))
					elif sharp_rows.has(j):
						sharp_edge(a, b)
			for j in rn - 1:
				for i in cn:
					var a: Vector3 = R[j][i]
					var b: Vector3 = R[j + 1][i]
					if _even(R[j - 1][i] if j > 0 else Vector3.INF, a, b, R[j + 2][i] if j + 2 < rn else Vector3.INF):
						auto_edge(a, b)
		group()

	## Whether the curve a -> b with its neighbours prev / next (INF: none) has spans of about one length.
	static func _even(prv: Vector3, a: Vector3, b: Vector3, nxt: Vector3) -> bool:
		var l := a.distance_to(b)
		for q: Vector3 in [prv, nxt]:
			if q == Vector3.INF:
				continue
			var m := q.distance_to(a) if q == prv else q.distance_to(b)
			if m > l * 2.0 or m * 2.0 < l:
				return false
		return true

	## The edge pa - pb a crease (straight).
	func sharp_edge(pa: Vector3, pb: Vector3) -> void:
		var a := _find(pa)
		var b := _find(pb)
		if a < 0 or b < 0 or a == b or not (dir.has(Vector2i(a, b)) or dir.has(Vector2i(b, a))):
			return
		var e := ECO.edge(o, a, b)
		ECO.set_edge(o, a, b, int(e["k"]), e["c"], int(e["s"]) | ECO.SHARP)

	## Whether a row of points is one point (a pole).
	static func _is_pole(row: Array) -> bool:
		for pt: Vector3 in row:
			if pt.distance_squared_to(row[0]) > 1e-10:
				return false
		return true

	## The lines (indices) of `L` (lines of points, the same count a line) a cage keeps: the ends, and one at a time the
	## line farthest off the straight blend of its kept neighbours while it's farther than `tol` (Douglas-Peucker).
	static func _fit_lines(L: Array, tol: float, forced := {}) -> Array:
		var n := L.size()
		var keep := {0: true, n - 1: true}
		keep.merge(forced)
		var last := 0
		for k in range(1, n):
			if keep.has(k):
				_dp_lines(L, last, k, tol, keep)
				last = k
		var out0: Array = keep.keys()
		out0.sort()
		return out0
	static func _dp_lines(L: Array, a: int, b: int, tol: float, keep: Dictionary) -> void:
		if b - a < 2:
			return
		var worst := -1
		var far := tol
		for i in range(a + 1, b):
			var dd := 0.0
			for m in (L[i] as Array).size():
				var pa: Vector3 = L[a][m]
				var pb: Vector3 = L[b][m]
				var seg := pb - pa
				var t := clampf((L[i][m] - pa).dot(seg) / maxf(seg.length_squared(), 1e-12), 0.0, 1.0)
				dd = maxf(dd, (L[i][m] as Vector3).distance_to(pa + seg * t))
			if dd > far:
				far = dd
				worst = i
		if worst < 0:
			return
		keep[worst] = true
		_dp_lines(L, a, worst, tol, keep)
		_dp_lines(L, worst, b, tol, keep)

	## Indexed surface arrays (vertex, normal, colour, CUSTOM0, index) joined into one.
	static func merge(list: Array) -> Array:
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		var V := PackedVector3Array()
		var N := PackedVector3Array()
		var C := PackedColorArray()
		var X := PackedFloat32Array()
		var I := PackedInt32Array()
		for a: Array in list:
			if a[Mesh.ARRAY_VERTEX] == null or (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
				continue
			var base := V.size()
			V.append_array(a[Mesh.ARRAY_VERTEX])
			N.append_array(a[Mesh.ARRAY_NORMAL])
			C.append_array(a[Mesh.ARRAY_COLOR])
			if a[Mesh.ARRAY_CUSTOM0] != null:
				X.append_array(a[Mesh.ARRAY_CUSTOM0])
			for i: int in a[Mesh.ARRAY_INDEX]:
				I.append(base + i)
		out[Mesh.ARRAY_VERTEX] = V
		out[Mesh.ARRAY_NORMAL] = N
		out[Mesh.ARRAY_COLOR] = C
		if not X.is_empty():
			out[Mesh.ARRAY_CUSTOM0] = X
		out[Mesh.ARRAY_INDEX] = I
		return out

	## Its objects' edges sharp where their faces' corner normals met unlike (the old shading), once each.
	func finalize() -> void:
		for x: Dictionary in objs:
			_finalize(x)

	func _finalize(x: Dictionary) -> void:
		if x.get("_done", false):
			return
		x["_done"] = true
		var f: PackedInt32Array = x["f"]
		var fn: PackedVector3Array = x["_fn"]
		var sgs: PackedInt32Array = x["_sg"]
		var seen := {}
		for fi in f.size() / 4:
			for s in 4:
				var a := f[fi * 4 + s]
				var b := f[fi * 4 + (s + 1) % 4]
				var k := Vector2i(mini(a, b), maxi(a, b))
				if not seen.has(k):
					seen[k] = [fi, s]
					continue
				var fj: int = seen[k][0]
				var sj: int = seen[k][1]
				if sgs[fi] != 0 and sgs[fi] == sgs[fj]:
					continue
				var na_i := fn[fi * 4 + s]
				var nb_i := fn[fi * 4 + (s + 1) % 4]
				var nb_j := fn[fj * 4 + sj]
				var na_j := fn[fj * 4 + (sj + 1) % 4]
				if na_i.dot(na_j) < CREASE or nb_i.dot(nb_j) < CREASE:
					var e := ECO.edge(x, k.x, k.y)
					ECO.set_edge(x, k.x, k.y, int(e["k"]), e["c"], int(e["s"]) | ECO.SHARP)

	## The objects, clean (no recording keys).
	func ec_objects() -> Array:
		var out: Array = []
		for x: Dictionary in objs:
			if (x["f"] as PackedInt32Array).is_empty():
				continue
			_finalize(x)
			var c := {}
			for k in x:
				if not str(k).begins_with("_"):
					c[k] = x[k]
			out.append(c)
		return out

	## Meshed (each object on a worker of its own): indexed arrays - vertex, normal, colour (the corners' blended over
	## each face), CUSTOM0 (likewise, 4 floats a vertex; `custom`), index. Objects in order, faces in order.
	func arrays(custom := false) -> Array:
		if not _out.is_empty():
			return _out
		var t0 := Time.get_ticks_usec()
		var list: Array = objs.filter(func(x): return not (x["f"] as PackedInt32Array).is_empty())
		var res: Array = []
		res.resize(list.size())
		var one := func(i: int) -> void:
			var x: Dictionary = list[i]
			_finalize(x)
			res[i] = _mesh(x, custom, own_normals)
		if list.size() > 1 and OS.get_thread_caller_id() != OS.get_main_thread_id():   # (never wait on a group inside a worker task: one after another)
			for i in list.size():
				one.call(i)
		elif list.size() > 1:
			WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(one, list.size(), -1, true, "Prop cages"))
		elif list.size() == 1:
			one.call(0)
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		var V := PackedVector3Array()
		var N := PackedVector3Array()
		var C := PackedColorArray()
		var X := PackedFloat32Array()
		var I := PackedInt32Array()
		for r: Array in res:
			var base := V.size()
			V.append_array(r[0])
			N.append_array(r[1])
			C.append_array(r[2])
			X.append_array(r[3])
			var idx: PackedInt32Array = r[4]
			for k in idx.size():
				idx[k] += base
			I.append_array(idx)
		out[Mesh.ARRAY_VERTEX] = V
		out[Mesh.ARRAY_NORMAL] = N
		out[Mesh.ARRAY_COLOR] = C
		if custom:
			out[Mesh.ARRAY_CUSTOM0] = X
		out[Mesh.ARRAY_INDEX] = I
		stats["mesh_us"] = Time.get_ticks_usec() - t0
		stats["objects"] = list.size()
		_out = out
		return out

	## One object meshed: [V, N, C, X, I] (its own indices).
	static func _mesh(x: Dictionary, custom: bool, own_n := false) -> Array:
		if own_n and int(x.get("level", 0)) == 0:
			return _flat(x, custom)
		var V := PackedVector3Array()
		var N := PackedVector3Array()
		var C := PackedColorArray()
		var X := PackedFloat32Array()
		var I := PackedInt32Array()
		var mo := {"lods": false, "split_material": false}
		if int(x.get("level", 0)) == 2:
			mo["level"] = GAME_LEVEL   # (the game draws the level-2 cages at ship_cage.GAME_LEVEL: LodKit decimates from there)
		var r: Dictionary = MESH.mesh_object(x, mo)
		if str(r.get("error", "")) != "":
			push_error("props_ec: %s: %s" % [x["id"], r["error"]])
		var fc: PackedColorArray = x["_fc"]
		var fx: PackedColorArray = x["_fx"]
		var fn: PackedVector3Array = x["_fn"]
		var per := (1 << int(r["stats"]["level"])) + 1
		per *= per
		for s: Dictionary in r["surfaces"]:
			var arr: Array = s["arrays"]
			var vp: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var u2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var faces: PackedInt32Array = s["faces"]
			var base := V.size()
			V.append_array(vp)
			N.append_array(arr[Mesh.ARRAY_NORMAL])
			var cn := C.size()
			C.resize(cn + vp.size())
			if own_n:
				N.resize(cn)
			if custom:
				X.resize((cn + vp.size()) * 4)
			for vi in vp.size():
				var f := faces[vi / per] * 4
				var uv := u2[vi]
				var w0 := (1.0 - uv.x) * (1.0 - uv.y)
				var w1 := uv.x * (1.0 - uv.y)
				var w2 := uv.x * uv.y
				var w3 := (1.0 - uv.x) * uv.y
				C[cn + vi] = fc[f] * w0 + fc[f + 1] * w1 + fc[f + 2] * w2 + fc[f + 3] * w3
				if own_n:
					N.append((fn[f] * w0 + fn[f + 1] * w1 + fn[f + 2] * w2 + fn[f + 3] * w3).normalized())
				if custom:
					var cx: Color = fx[f] * w0 + fx[f + 1] * w1 + fx[f + 2] * w2 + fx[f + 3] * w3
					var k := (cn + vi) * 4
					X[k] = cx.r
					X[k + 1] = cx.g
					X[k + 2] = cx.b
					X[k + 3] = cx.a
			for k in idx.size():
				I.append(base + idx[k])
		return [V, N, C, X, I]


	## (A level-0 object, its own normals - creature_ec's speed-up) Drawn as the mesher would without it: a face its
	## four corners (their recorded normal, colour, custom), split along the shorter diagonal, counter-clockwise from
	## outside -> Godot's clockwise fronts.
	static func _flat(x: Dictionary, custom: bool) -> Array:
		var pts: PackedVector3Array = x["p"]
		var f: PackedInt32Array = x["f"]
		var fc: PackedColorArray = x["_fc"]
		var fx: PackedColorArray = x["_fx"]
		var fn: PackedVector3Array = x["_fn"]
		var nf := f.size() / 4
		var V := PackedVector3Array()
		var I := PackedInt32Array()
		V.resize(nf * 4)
		I.resize(nf * 6)
		var X := PackedFloat32Array()
		if custom:
			X.resize(nf * 16)
		for fi in nf:
			var b := fi * 4
			for c in 4:
				V[b + c] = pts[f[b + c]]
				if custom:
					var cx := fx[b + c]
					X[(b + c) * 4] = cx.r
					X[(b + c) * 4 + 1] = cx.g
					X[(b + c) * 4 + 2] = cx.b
					X[(b + c) * 4 + 3] = cx.a
			var k := fi * 6
			if V[b].distance_squared_to(V[b + 2]) <= V[b + 1].distance_squared_to(V[b + 3]):
				I[k] = b; I[k + 1] = b + 2; I[k + 2] = b + 1
				I[k + 3] = b; I[k + 4] = b + 3; I[k + 5] = b + 2
			else:
				I[k] = b; I[k + 1] = b + 3; I[k + 2] = b + 1
				I[k + 3] = b + 1; I[k + 4] = b + 3; I[k + 5] = b + 2
		var N := fn.duplicate()
		for i in N.size():
			N[i] = N[i].normalized()
		return [V, N, fc.duplicate(), X, I]


## EquipmentLook's Mesher recording spline cages (pbr_vc's arrays out: COLOR the linear albedo, CUSTOM0 metal,
## roughness, glow, slot). A grid surface (a lathe, a tube, a ball, a shell) is one smooth cage of the rows and columns it
## needs (Quads.grid_cage: rings of 8, smooth edges, poles 2 x 2); boxes, blades and ribbons are flat faces (level 0,
## their own normals: a box 8 points, a blade its outline's points twice).
class EqRec extends EQL.Mesher:
	var q: Quads       # the smooth cages (level 2, drawn at GAME_LEVEL)
	var qf: Quads      # the flat faces (level 0)
	static var _names := {}

	func _init() -> void:
		q = Quads.new("gear", 2)
		qf = Quads.new("flat", 0)
		qf.own_normals = true

	## A material tuple's id: "gear.<its constant's name>" (EquipmentLook's), else "gear.field".
	func _mid(mat: Array) -> String:
		if _names.is_empty():
			var cm := (load("res://scripts/world/looks/equipment_look.gd") as GDScript).get_script_constant_map()
			for k: String in cm:
				var v: Variant = cm[k]
				if v is Array and (v as Array).size() == 5 and (v as Array)[0] is Color:
					_names[str(v)] = "gear." + k.to_lower()
		return str(_names.get(str(mat), "gear.field"))

	func _cx(mat: Array) -> Array:
		var c := (mat[0] as Color).srgb_to_linear()
		var x := Color(float(mat[1]), float(mat[2]), float(mat[3]), float(mat[4]))
		return [[c, c, c, c], [x, x, x, x]]

	func grid(nu: int, nv: int, f: Callable, mat: Array, wrap_u := false, flip := false, both := false) -> void:
		var cols := nu if wrap_u else nu + 1
		var P: Array = []
		for j in nv + 1:
			var row: Array = []
			for i in cols:
				row.append(f.call(float(i) / nu, float(j) / nv))
			P.append(row)
		var cx := _cx(mat)
		q.grid_cage(P, wrap_u, _mid(mat), cx[0][0], cx[1][0], flip, both)

	func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, mat: Array, face := Vector3.ZERO) -> void:
		var n := (c - a).cross(b - a).normalized()
		if face != Vector3.ZERO and n.dot(face) < 0.0:
			var t := b
			b = d
			d = t
			n = -n
		var cx := _cx(mat)
		qf.face([a, d, c, b], [n, n, n, n], cx[0], cx[1], _mid(mat))

	func box(xf: Transform3D, s: Vector3, mat: Array) -> void:
		qf.group()
		super.box(xf, s, mat)
		qf.group()

	func ribbon(pts: Array, w: float, mat: Array) -> void:
		qf.group()
		super.ribbon(pts, w, mat)
		qf.group()

	## A blade: the polygon's triangles paired into convex quads (a triangle left over three), each side; the edge round them a quad a side.
	func blade(poly: PackedVector2Array, thick: Callable, mat: Array) -> void:
		var tri := Geometry2D.triangulate_polygon(poly)
		if tri.is_empty():
			return
		qf.group()
		var cx := _cx(mat)
		var id := _mid(mat)
		var polys := _pair_tris(poly, tri)
		for sx in [1.0, -1.0]:
			var pts := []
			for p in poly:
				pts.append(Vector3(sx * float(thick.call(p)) * 0.5, p.x, p.y))
			for pg: Array in polys:
				var ps: Array = pg.map(func(i: int) -> Vector3: return pts[i])
				var n: Vector3 = (ps[1] - ps[0]).cross(ps[2] - ps[0]) if ps.size() == 3 else (ps[2] - ps[0]).cross(ps[3] - ps[1])
				if n.x * sx < 0.0:   # (counter-clockwise from outside: its normal out along x)
					ps.reverse()
					n = -n
				n = n.normalized()
				if ps.size() == 3:
					qf.tri(ps, [n, n, n], [cx[0][0], cx[0][0], cx[0][0]], [cx[1][0], cx[1][0], cx[1][0]], id)
				else:
					qf.face(ps, [n, n, n, n], cx[0], cx[1], id)
		var centre := Vector3.ZERO
		for p in poly:
			centre += Vector3(0, p.x, p.y)
		centre /= poly.size()
		for k in poly.size():
			var p0 := poly[k]
			var p1 := poly[(k + 1) % poly.size()]
			var t0: float = thick.call(p0) * 0.5
			var t1: float = thick.call(p1) * 0.5
			var mid := Vector3(0, (p0.x + p1.x) * 0.5, (p0.y + p1.y) * 0.5)
			_quad(Vector3(t0, p0.x, p0.y), Vector3(t1, p1.x, p1.y), Vector3(-t1, p1.x, p1.y), Vector3(-t0, p0.x, p0.y), mat, mid - centre)
		qf.group()

	## `poly`'s triangles (`idx`, three indices each) as polygons of indices: two triangles sharing an edge a convex quad
	## (cyclic, the triangles' winding), else the triangle alone.
	static func _pair_tris(poly: PackedVector2Array, idx: PackedInt32Array) -> Array:
		var nt := idx.size() / 3
		var by_edge := {}
		for ti in nt:
			for k in 3:
				var a := idx[ti * 3 + k]
				var b := idx[ti * 3 + (k + 1) % 3]
				var key := Vector2i(mini(a, b), maxi(a, b))
				if not by_edge.has(key):
					by_edge[key] = []
				(by_edge[key] as Array).append(ti)
		var used := {}
		var out: Array = []
		for ti in nt:
			if used.has(ti):
				continue
			used[ti] = true
			var done := false
			for k in 3:
				var a := idx[ti * 3 + k]
				var b := idx[ti * 3 + (k + 1) % 3]
				var c := idx[ti * 3 + (k + 2) % 3]
				for tj: int in by_edge[Vector2i(mini(a, b), maxi(a, b))]:
					if tj == ti or used.has(tj):
						continue
					var l := idx[tj * 3] + idx[tj * 3 + 1] + idx[tj * 3 + 2] - a - b
					var qd := [a, l, b, c]
					var sgn := 0.0
					var convex := true
					for m in 4:
						var e1: Vector2 = poly[qd[(m + 1) % 4]] - poly[qd[m]]
						var e2: Vector2 = poly[qd[(m + 2) % 4]] - poly[qd[(m + 1) % 4]]
						var cr := e1.cross(e2)
						if absf(cr) < 1e-9 or sgn != 0.0 and signf(cr) != sgn:
							convex = false
							break
						sgn = signf(cr)
					if convex:
						used[tj] = true
						out.append(qd)
						done = true
						break
				if done:
					break
			if not done:
				out.append([idx[ti * 3], idx[ti * 3 + 1], idx[ti * 3 + 2]])
		return out

	func arrays() -> Array:
		return Quads.merge([q.arrays(true), qf.arrays(true)])

	func ec_objects() -> Array:
		return q.ec_objects() + qf.ec_objects()
