extends RefCounted
## The vehicles and props as ECurve quad cages (design §3, §10 - track D4), beside the old code and switched OFF until
## the user approves them: USE_EC, with the Engine meta "props_ec" over it (`set_ec(on)` - live, the tests, the sheets).
## When it's on, each look draws into a recorder instead of the old mesher, and gives the SAME arrays out (meshed by the
## one shared ECurve mesher, ec_mesher.gd) plus "model": its ECM (layers "body" + one a moving piece, every object
## neutral, no booleans) - so every contract the game reads (keys, meshes, sockets, joints, moving parts, collision)
## is unchanged.
## - EmpireKit.Mesher looks (hover barge, farm vehicles, loader, cargo arm, container, crates, waystone): ship_ec.gd's
##   `Rec` (D1's drop-in recorder) - `mesher()`, `commit(m)` (an ArrayMesh carrying its objects in the meta
##   "ec_objects"), `concat` (several recorders' arrays as one surface).
## - EquipmentLook.Mesher (helmets, arm guards, shields, the weapons): `EqRec`, the same recorder idea for pbr_vc's
##   format (COLOR the linear albedo, CUSTOM0 metal / roughness / glow / slot - from each face's corners).
## - Raw arrays (the loot pouch): `Quads`, the recorder under EqRec - faces given by their corners (positions,
##   normals, colours, custom), meshed back to indexed arrays.
## A face's material is "gear.<name>" / "loot.<name>" (data/ecurve/material_ids.json); its colour and custom data
## ride on the face (fa; the corners' kept for the arrays out). Shading as drawn before: an edge is sharp where the
## recorded corner normals of its two faces differ (ship_ec's crease rule).
## Plain data; any thread. No class_name (loaded by path - live code).

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const MESH := preload("res://scripts/world/ecurve/ec_mesher.gd")
const EQL := preload("res://scripts/world/looks/equipment_look.gd")

const USE_EC := false
const META := "props_ec"
## Faces an object holds before the next group starts another (whole groups - a box, a cylinder - never split): each
## object a worker's task, so a prop meshes on several at once.
const CHUNK := 160


static var _off := {}            # thread id -> depth: building the old way now (old())
static var _lock := Mutex.new()
static var _soon := {}           # key -> {"v": made} or {"job": Jobs id, "out": {v}} (soon())


## Whether the props are made as ECurve cages (USE_EC; the Engine meta "props_ec" over it) - on this thread (old():
## off while it runs).
static func use_ec() -> bool:
	if not bool(Engine.get_meta(META, USE_EC)):
		return false
	_lock.lock()
	var off := _off.has(OS.get_thread_caller_id())
	_lock.unlock()
	return not off


## `fn`'s result built the old way (the switch off on this thread only, while it runs): what's drawn meanwhile when a
## cage isn't made yet - the same contract, fast.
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


## (The title - CosmosWarm; set_ec(true)) The cages the game makes on the main thread - the loader, the containers,
## the crates, every equipment look - started on workers now, so none is ever made in a frame (nothing when off).
static func warm() -> void:
	if not use_ec():
		return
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


## Switched on or off for the next builds (every cache of a look is kept apart by it: nothing stale either way) - on,
## the cages the game makes on the main thread started on workers (`warm_up`: warm()).
static func set_ec(on: bool, warm_up := true) -> void:
	Engine.set_meta(META, on)
	if not on:
		_soon.clear()   # (made again from the code as it is then, when switched back on)
	var rig: Variant = load("res://scripts/world/models/equip_rig.gd")
	if rig is GDScript and (rig as GDScript).has_method("forget"):
		(rig as GDScript).call("forget")
	if warm_up:
		warm()


## A cache key's tail for what's made now ("|ec" when cages).
static func tag() -> String:
	return "|ec" if use_ec() else ""


# --- EmpireKit.Mesher looks: D1's recorder ---------------------------------------------------------------------

## A mesher: the old one, or (use_ec) ship_ec.gd's Rec - the same arrays out, made of quad cages.
static func mesher() -> EmpireKit.Mesher:
	if not use_ec():
		return EmpireKit.Mesher.new()
	var r := ShipKit.ec_rec()
	r.set_meta("ec_chunk", CHUNK)   # (its loose faces in objects of ~CHUNK faces: meshed on workers side by side)
	return r


static func is_rec(m: Variant) -> bool:
	return m is Object and ((m as Object).has_method("ec_objects") or (m as Object).has_method("ec_object"))


## `m`'s mesh (a recorder's carries its objects: meta "ec_objects").
static func commit(m: EmpireKit.Mesher) -> ArrayMesh:
	var mesh := m.commit()
	if is_rec(m):
		mesh.set_meta("ec_objects", m.call("ec_objects"))
	return mesh


## Recorders meshed at once (a worker each: ship_ec.prime) - their arrays() ready, cached.
static func prime(recs: Array) -> void:
	load(ShipKit.SHIP_EC).call("prime", recs)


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


## An effect's recorder (level 0: each quad its four corners - the vertex colours exactly as drawn before).
static func fx() -> Quads:
	var q := Quads.new("glow", 0)
	q.own_normals = true   # (level 0, its own normals: drawn straight from the corners - no mesher pass)
	return q


static func _fx_face(q: Quads, ps: Array, cs: Array, grp: int) -> void:
	var n: Vector3 = (ps[1] - ps[0]).cross(ps[3] - ps[0])
	n = n.normalized() if n.length_squared() > 1e-16 else Vector3.UP
	var x := Color(0, 0, 0, 0)
	q.face(ps, [n, n, n, n], cs, [x, x, x, x], FX_MAT, grp)


## A cone of light from `a` (radius ra, colour ca) to `b` (rb, clear): `seg` quads round.
static func fx_cone(q: Quads, a: Vector3, b: Vector3, ra: float, rb: float, ca: Color, seg := 14) -> void:
	var ax := (b - a).normalized()
	var side := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := ax.cross(side)
	var clear := Color(0, 0, 0, 0)
	q.group()
	var g := q.smooth_group()
	for i in seg:
		var d0 := side * cos(TAU * i / seg) + up * sin(TAU * i / seg)
		var d1 := side * cos(TAU * (i + 1) / seg) + up * sin(TAU * (i + 1) / seg)
		_fx_face(q, [a + d0 * ra, a + d1 * ra, b + d1 * rb, b + d0 * rb], [ca, ca, clear, clear], g)


## A flat ring on the ground round `c` (y up): clear at r0, `col` at its middle, clear at r1 - two quads a step.
static func fx_ring(q: Quads, c: Vector3, r0: float, r1: float, col: Color, seg := 20) -> void:
	var clear := Color(0, 0, 0, 0)
	var rm := (r0 + r1) * 0.5
	q.group()
	var g := q.smooth_group()
	for i in seg:
		var d0 := Vector3(cos(TAU * i / seg), 0, sin(TAU * i / seg))
		var d1 := Vector3(cos(TAU * (i + 1) / seg), 0, sin(TAU * (i + 1) / seg))
		_fx_face(q, [c + d0 * r0, c + d1 * r0, c + d1 * rm, c + d0 * rm], [clear, clear, col, col], g)
		_fx_face(q, [c + d0 * rm, c + d1 * rm, c + d1 * r1, c + d0 * r1], [col, col, clear, clear], g)


## A disc of light round `c` in the plane of `u`, `v` (radius r): `col` at the middle, clear at the rim - each of its
## `seg` slices a triangle as three quads.
static func fx_disc(q: Quads, c: Vector3, u: Vector3, v: Vector3, r: float, col: Color, seg := 16) -> void:
	var clear := Color(0, 0, 0, 0)
	var x := Color(0, 0, 0, 0)
	q.group()
	var g := q.smooth_group()
	var n := u.cross(v).normalized()
	for i in seg:
		var p0 := c + (u * cos(TAU * i / seg) + v * sin(TAU * i / seg)) * r
		var p1 := c + (u * cos(TAU * (i + 1) / seg) + v * sin(TAU * (i + 1) / seg)) * r
		q.tri([c, p0, p1], [n, n, n], [col, clear, clear], [x, x, x], FX_MAT, g)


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
		if list.size() > 1:
			WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(one, list.size(), -1, false, "Prop cages"))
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
		var r: Dictionary = MESH.mesh_object(x, {"lods": false, "split_material": false})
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


## EquipmentLook's Mesher recording ECurve quads (pbr_vc's arrays out: COLOR the linear albedo, CUSTOM0 metal,
## roughness, glow, slot). A grid is one smooth group; boxes, blades and ribbons flat (the crease rule).
class EqRec extends EQL.Mesher:
	var q: Quads
	static var _names := {}

	func _init() -> void:
		q = Quads.new("gear")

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
		var pts := PackedVector3Array()
		for j in nv + 1:
			for i in cols:
				pts.append(f.call(float(i) / nu, float(j) / nv))
		var acc := PackedVector3Array()
		acc.resize(pts.size())
		for j in nv:
			for i in nu:
				var i1 := (i + 1) % cols if wrap_u else i + 1
				var a := j * cols + i
				var b := j * cols + i1
				var c := (j + 1) * cols + i1
				var d := (j + 1) * cols + i
				for t in [[a, b, c], [a, c, d]]:
					var fn := (pts[t[2]] - pts[t[0]]).cross(pts[t[1]] - pts[t[0]])
					for k in t:
						acc[k] += fn
		var mid := Vector3.ZERO
		for p in pts:
			mid += p
		mid /= maxf(1.0, pts.size())
		var outward := 0.0
		for k in pts.size():
			outward += acc[k].normalized().dot(pts[k] - mid)
		var turn := (outward < 0.0) != flip
		var id := _mid(mat)
		var cx := _cx(mat)
		for pass_i in (2 if both else 1):
			var inv := turn != (pass_i == 1)
			q.group()
			var grp := q.smooth_group()
			for j in nv:
				for i in nu:
					var i1 := (i + 1) % cols if wrap_u else i + 1
					var ids := [j * cols + i, j * cols + i1, (j + 1) * cols + i1, (j + 1) * cols + i]
					if not inv:
						ids = [ids[0], ids[3], ids[2], ids[1]]
					var ps: Array = []
					var ns: Array = []
					for k: int in ids:
						ps.append(pts[k])
						var n := acc[k].normalized() if acc[k].length() > 1e-12 else Vector3.UP
						ns.append(-n if inv else n)
					q.face(ps, ns, cx[0], cx[1], id, grp)
		q.group()

	func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, mat: Array, face := Vector3.ZERO) -> void:
		var n := (c - a).cross(b - a).normalized()
		if face != Vector3.ZERO and n.dot(face) < 0.0:
			var t := b
			b = d
			d = t
			n = -n
		var cx := _cx(mat)
		q.face([a, d, c, b], [n, n, n, n], cx[0], cx[1], _mid(mat))

	func box(xf: Transform3D, s: Vector3, mat: Array) -> void:
		q.group()
		super.box(xf, s, mat)
		q.group()

	func ribbon(pts: Array, w: float, mat: Array) -> void:
		q.group()
		super.ribbon(pts, w, mat)
		q.group()

	func blade(poly: PackedVector2Array, thick: Callable, mat: Array) -> void:
		var tri := Geometry2D.triangulate_polygon(poly)
		if tri.is_empty():
			return
		q.group()
		var cx := _cx(mat)
		var id := _mid(mat)
		for sx in [1.0, -1.0]:
			var pts := []
			for p in poly:
				pts.append(Vector3(sx * float(thick.call(p)) * 0.5, p.x, p.y))
			for k in range(0, tri.size(), 3):
				var a: Vector3 = pts[tri[k]]
				var b: Vector3 = pts[tri[k + 1]]
				var c: Vector3 = pts[tri[k + 2]]
				var n := (b - a).cross(c - a).normalized()   # (counter-clockwise from outside: its normal out along x)
				if n.x * sx < 0.0:
					var tmp := b
					b = c
					c = tmp
					n = -n
				q.tri([a, b, c], [n, n, n], [cx[0][0], cx[0][0], cx[0][0]], [cx[1][0], cx[1][0], cx[1][0]], id)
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
		q.group()

	func arrays() -> Array:
		return q.arrays(true)

	func ec_objects() -> Array:
		return q.ec_objects()
