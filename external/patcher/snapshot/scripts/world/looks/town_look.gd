class_name TownLook
extends RefCounted
## The towns' family of models (ECurve objects - each piece's solids edited in Morpheas, the game loads them): each
## empire's town buildings (art/models/towns/<look>/: house_a..f, palace, shrine, storehouse, logistics), the common
## pieces (towns/common: gardens, the landing field's corner posts), the lamps (towns/lamps/<look>.glb: post, sconce,
## hang, brazier...), the landing field (towns/landing_field.glb: pads, tower), the bridges' pieces (towns/bridges/<look>.glb)
## and the building kit (art/models/build/<piece>.glb: every tier and style of a piece - BuildKit). Baked once from the
## old build code (on 2026-12-01) - laid out by code as
## before (CosmosTown, TownLamps, CosmosLandingField, RoadBridges, BuildKit: where each goes stays the game's).
##
## A model read (digest - any thread, from its loaded scene: ModelParts) is a list of pieces, each {arrays (its parts'
## surfaces merged: the building shader's slots in COLOR), solids (AABBs), and what its parts' extras say: doors, spots,
## flames...}. into() lays a piece into a CosmosTown.Builder where it goes (turned, moved - its frescoes' bands kept
## level with the world: COLOR.b, the foot's height mod 8, follows it). request() at the title (CosmosWarm) or when a
## town's wanted; ready() says when they're in (main thread); a town builds on its worker after.

const ModelParts := preload("res://scripts/world/models/model_parts.gd")
const FLAME := 14              # (the building shader's slot: a town lamp's flame - TownLamps.FLAME)
const DIR := "res://art/models/towns/"
const KIT_DIR := "res://art/models/build/"
## The towns' looks (their buildings' folders): an empire's own - else "plain" (the independents').
const LOOKS := ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades", "plain"]
const BUILDINGS := ["house_a", "house_b", "house_c", "house_d", "house_e", "house_f", "palace", "shrine", "storehouse", "logistics"]
const COMMON := ["garden_a", "garden_b", "field_post"]

static var _lock := Mutex.new()
static var _pieces := {}       # path -> {piece name -> piece}  (digested)
static var _jobs := {}         # path -> worker task digesting it


# --- The finishes (the models' solids' - made again after an edit in ECurves) -----------------------------------------

## A town piece's solid painted: COLOR = (its slot / 255, a little variation `g`, its foot's height mod 8 / 8 - `base`, 1);
## `bands` [[top, slot]...] (bottom up): each face by its middle's height (a turned piece's stretches); `flat`: flat faces.
static func paint(mesh: ArrayMesh, args: Dictionary) -> Array:
	var a := ECurveKit.arrays_of(mesh)
	if a.is_empty():
		return []
	var slot := int(args.get("slot", 0))
	var g := float(args.get("g", 0.5))
	var b := fposmod(float(args.get("base", 0.0)), 8.0) / 8.0
	var bands: Array = args.get("bands", [])
	var flat := bool(args.get("flat", false))
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	if bands.is_empty() and not flat:
		var c := PackedColorArray()
		c.resize(v.size())
		c.fill(Color(slot / 255.0, g, b, 1.0))
		out[Mesh.ARRAY_VERTEX] = v
		out[Mesh.ARRAY_NORMAL] = nn
		out[Mesh.ARRAY_COLOR] = c
		if a[Mesh.ARRAY_TEX_UV] != null:
			out[Mesh.ARRAY_TEX_UV] = a[Mesh.ARRAY_TEX_UV]
		out[Mesh.ARRAY_INDEX] = idx
		return out
	var ov := PackedVector3Array()
	var on := PackedVector3Array()
	var oc := PackedColorArray()
	for t in range(0, idx.size(), 3):
		var p0 := v[idx[t]]
		var p1 := v[idx[t + 1]]
		var p2 := v[idx[t + 2]]
		var s := slot
		if not bands.is_empty():
			var y := (p0.y + p1.y + p2.y) / 3.0
			s = int(bands[-1][1])
			for bd in bands:
				if y <= float(bd[0]) + 0.0005:
					s = int(bd[1])
					break
		var col := Color(s / 255.0, g, b, 1.0)
		var fn := (p1 - p0).cross(p2 - p0).normalized()
		if fn.dot(nn[idx[t]] + nn[idx[t + 1]] + nn[idx[t + 2]]) < 0.0:
			fn = -fn
		for k in 3:
			ov.append(v[idx[t + k]])
			on.append(fn if flat else nn[idx[t + k]])
			oc.append(col)
	out[Mesh.ARRAY_VERTEX] = ov
	out[Mesh.ARRAY_NORMAL] = on
	out[Mesh.ARRAY_COLOR] = oc
	return out


## A lamp's flame (its foot at the part's origin, `h` high): the FLAME slot, how far up it each point is (g) and its
## height (b) - the building shader sways it and sinks it into its bowl by day.
static func flame(mesh: ArrayMesh, args: Dictionary) -> Array:
	var a := ECurveKit.arrays_of(mesh)
	if a.is_empty():
		return []
	var h := maxf(float(args.get("h", 0.3)), 0.01)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var c := PackedColorArray()
	for p in v:
		c.append(Color(FLAME / 255.0, clampf(p.y / h, 0.0, 1.0), h, 1.0))
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = a[Mesh.ARRAY_NORMAL]
	out[Mesh.ARRAY_COLOR] = c
	out[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
	return out


# --- The models: where, loaded, read -----------------------------------------------------------------------------------

## A town's look: its empire's, else the independents' ("plain").
static func look_of(emp: String) -> String:
	return emp if emp in LOOKS and emp != "plain" else "plain"


## A town building's model: `look`'s `building` (BUILDINGS), or a common piece (COMMON).
static func building(look: String, b: String) -> String:
	return DIR + ("common/" if b in COMMON else look + "/") + b + ".glb"


## The lamps of `look` (TownLamps' pieces: post, post_hang, sconce, hang, brazier, horns).
static func lamps(look: String) -> String:
	return DIR + "lamps/" + look + ".glb"


## The bridges' pieces of `look` (RoadBridges).
static func bridges(look: String) -> String:
	return DIR + "bridges/" + look + ".glb"


const FIELD := DIR + "landing_field.glb"


## A building kit piece's model (BuildKit: every tier and style of it).
static func kit(id: String) -> String:
	return KIT_DIR + id + ".glb"


## Everything a town of `emp` is made of (its buildings, the common pieces, its lamps, the landing field).
static func town_set(emp: String) -> Array:
	var lk := look_of(emp)
	var out: Array = BUILDINGS.map(func(b): return building(lk, b))
	out.append_array(COMMON.map(func(b): return building(lk, b)))
	out.append(lamps(lamp_look(emp)))
	out.append(FIELD)
	return out


## Every kit piece's model.
static func kit_set() -> Array:
	var ids: Array = BuildKit.PIECES.keys()
	ids.append("post")
	return ids.map(func(i): return kit(str(i)))


## Their files loaded on workers now (the title: CosmosWarm; a town wanted).
static func request(paths: Array) -> void:
	for p in paths:
		ModelParts.request(p)


## (Main thread) Are they all in - loaded and read? Those loaded are read on workers (started here); false meanwhile.
static func ready(paths: Array) -> bool:
	var all := true
	for p: String in paths:
		_lock.lock()
		var have := _pieces.has(p)
		var job := int(_jobs.get(p, -1))
		_lock.unlock()
		if have:
			continue
		all = false
		if job >= 0:
			if WorkerThreadPool.is_task_completed(job):
				WorkerThreadPool.wait_for_task_completion(job)
				_lock.lock()
				_jobs.erase(p)
				_lock.unlock()
			continue
		var ps := ModelParts.loaded(p)
		if ps == null:
			continue
		if not ModelParts.kept(ModelParts.parts(ps)) or DisplayServer.get_name() == "headless":
			_digest(p, ps)   # (its parts' data not kept on its meshes - a variant read headless: read here)
			continue
		_lock.lock()
		_jobs[p] = WorkerThreadPool.add_task(_digest.bind(p, ps), false, "town model")
		_lock.unlock()
	if not all:   # (read here just now - headless, or a variant: in already)
		_lock.lock()
		all = paths.all(func(q): return _pieces.has(q))
		_lock.unlock()
	return all


## (Main thread) Them loaded and read now (tests, a town's map, a kit piece wanted at once).
static func now(paths: Array) -> void:
	for p: String in paths:
		_lock.lock()
		var have := _pieces.has(p)
		var job := int(_jobs.get(p, -1))
		_lock.unlock()
		if have:
			continue
		if job >= 0:
			WorkerThreadPool.wait_for_task_completion(job)
			_lock.lock()
			_jobs.erase(p)
			_lock.unlock()
			continue
		var ps := ModelParts.now(p)
		if ps:
			_digest(p, ps)


## (Any thread) A model's pieces read ({} not yet: ready / now first): piece name -> {arrays, solids, ex}.
static func pieces(path: String) -> Dictionary:
	_lock.lock()
	var d: Dictionary = _pieces.get(path, {})
	_lock.unlock()
	return d


## (Any thread) One piece of a model ({} if there's none such or it isn't read yet).
static func piece(path: String, name := "") -> Dictionary:
	return pieces(path).get(name, {})


## (Live reload: a model saved in Morpheas) Read again next time - `path`, or every one.
static func forget(path := "") -> void:
	_lock.lock()
	var jobs := _jobs.duplicate()
	_lock.unlock()
	for p in jobs:
		if path == "" or p == path:
			WorkerThreadPool.wait_for_task_completion(int(jobs[p]))
	_lock.lock()
	if path == "":
		_pieces.clear()
		_jobs.clear()
	else:
		_pieces.erase(path)
		_jobs.erase(path)
	_lock.unlock()


## (Any thread) A model read into its pieces: its parts by the piece their extras say ("atrapos_piece": {piece, at} - a
## lamp, a pad; "atrapos_kit": {v, at} - a kit piece's variant, "atrapos_leaf" its leaves: "<v>#<k>"; else "" - the
## whole model), each piece's parts' surfaces merged in its own frame (where it stands in the file taken off),
## its solids (AABBs: "atrapos_solids") and its extras gathered.
static func _digest(path: String, ps: PackedScene) -> void:
	var by := {}   # piece -> {parts, at, ex}
	for p: Array in ModelParts.parts(ps):
		var ex: Dictionary = p[3] if p[3] is Dictionary else {}
		var key := ""
		var at := Vector3.ZERO
		var info := {}
		if ex.get("atrapos_piece") is Dictionary:
			info = ex["atrapos_piece"]
			key = str(info.get("piece", ""))
		elif ex.get("atrapos_leaf") is Dictionary:
			info = ex["atrapos_leaf"]
			key = "%s#%d" % [str(info.get("v", "")), int(info.get("k", 0))]
		elif ex.get("atrapos_kit") is Dictionary:
			info = ex["atrapos_kit"]
			key = str(info.get("v", ""))
		if info.get("at") is Array and (info["at"] as Array).size() == 3:
			at = Vector3(float(info["at"][0]), float(info["at"][1]), float(info["at"][2]))
		if not by.has(key):
			by[key] = {"parts": [], "at": at, "info": info, "solids": [], "ex": {}}
		var e: Dictionary = by[key]
		var xf: Transform3D = p[1]
		e["parts"].append([p[0], Transform3D(xf.basis, xf.origin - at), p[2], ex])
		for s in ex.get("atrapos_solids", []):
			var o := xf.origin - at
			e["solids"].append(AABB(Vector3(float(s[0]), float(s[1]), float(s[2])) + o, Vector3(float(s[3]), float(s[4]), float(s[5]))))
		for k in ex:   # (other data the parts carry: doors, spots, a lamp's flame...)
			if str(k) in ["atrapos_curves", "atrapos_ecurve", "atrapos_solids", "atrapos_piece", "atrapos_kit", "atrapos_leaf"]:
				continue
			var lst: Array = e["ex"].get(k, [])
			for item in (ex[k] if ex[k] is Array else [ex[k]]):
				if not lst.has(item):
					lst.append(item)
			e["ex"][k] = lst
	var out := {}
	for key in by:
		var e: Dictionary = by[key]
		out[key] = {"arrays": _merged(e["parts"]), "solids": e["solids"], "info": e["info"], "ex": e["ex"]}
	_lock.lock()
	_pieces[path] = out
	_lock.unlock()


## Parts' surfaces as one, each where it is (ModelParts.merged's - with their UVs: zeros where a part has none).
static func _merged(ps: Array) -> Array:
	var a := ModelParts.merged(ps)
	var uv := PackedVector2Array()
	for p: Array in ps:
		var pa := ECurveKit.arrays_of(p[2])
		if pa.is_empty():
			continue
		var n := (pa[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var u: PackedVector2Array = pa[Mesh.ARRAY_TEX_UV] if pa[Mesh.ARRAY_TEX_UV] is PackedVector2Array else PackedVector2Array()
		if u.size() != n:
			u.resize(n)
			u.fill(Vector2.ZERO)
		uv.append_array(u)
	a[Mesh.ARRAY_TEX_UV] = uv
	return a


# --- Laid in where it goes ---------------------------------------------------------------------------------------------

## A piece's surface into builder `b` (CosmosTown.Builder or the like: verts, norms, cols, idx - uvs too if it has them)
## moved by `xf`: its frescoes' bands (COLOR.b, the foot's height mod 8) moved up with it; COLOR.a `alpha` (BuildKit's
## paint and wear) if under 1. `deform`: a Callable(Vector3) -> Vector3 on each point first (in the piece's frame: a
## foundation's foot pushed down, a pad stretched, a bridge's span bent along its road), `deform_n` on each normal.
static func into(b, pc: Dictionary, xf: Transform3D, alpha := 1.0, deform := Callable(), deform_n := Callable()) -> void:
	var a: Array = pc.get("arrays", [])
	if a.is_empty() or a[Mesh.ARRAY_VERTEX] == null:
		return
	var v0: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	if v0.is_empty():
		return
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var base: int = b.verts.size()
	var v := v0
	if deform.is_valid():
		v = v0.duplicate()
		for i in v.size():
			v[i] = deform.call(v[i])
	if deform_n.is_valid():
		n = n.duplicate()
		for i in n.size():
			n[i] = deform_n.call(n[i])
	var w := xf * v
	b.verts.append_array(w)
	if xf.basis.is_conformal():
		b.norms.append_array(Transform3D(xf.basis.orthonormalized(), Vector3.ZERO) * n)
	else:   # (stretched: its normals by the inverse transpose)
		var nb := xf.basis.inverse().transposed()
		for q in n:
			b.norms.append((nb * q).normalized())
	if "uvs" in b:   # (a builder that keeps UVs: the landing field's - its roundels)
		var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] is PackedVector2Array else PackedVector2Array()
		if u.size() != v.size():
			u = PackedVector2Array()
			u.resize(v.size())
		b.uvs.append_array(u)
	var plain := not deform.is_valid() and absf(xf.origin.y) < 0.0001 and xf.basis.y.is_equal_approx(Vector3.UP)
	if plain and alpha >= 1.0:
		b.cols.append_array(c)
	else:
		for i in c.size():
			var col := c[i]
			if int(round(col.r * 255.0)) == FLAME:
				b.cols.append(col)   # (a lamp's flame: its own .g and .b)
			else:
				var dy := w[i].y - v0[i].y   # (how far up it's gone: its band's foot with it)
				b.cols.append(Color(col.r, col.g, fposmod(col.b * 8.0 + dy, 8.0) / 8.0, minf(col.a, alpha)))
	if base == 0:
		b.idx.append_array(ix)
	else:
		var j := ix.duplicate()
		for i in j.size():
			j[i] += base
		b.idx.append_array(j)


## A piece's solids where it goes (`xf`: a quarter turn and a move - they stay boxes).
static func solids_at(pc: Dictionary, xf: Transform3D) -> Array:
	var out: Array = []
	for s: AABB in pc.get("solids", []):
		out.append(xf * s)
	return out


## A point of a piece's extras ([x, y, z]) - Vector3.
static func vec(a: Variant) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2])) if a is Array and (a as Array).size() >= 3 else Vector3.ZERO


## The lamps' look of `emp`: its own - the Minoans' for the independents and the Sea Peoples (as the old posts were).
static func lamp_look(emp: String) -> String:
	return emp if emp in ["athens", "sparta", "mycenae", "ionia", "cyclades"] else "minoa"


## Every model of the family (CosmosWarm loads them at the title).
static func everything() -> Array:
	var out: Array = []
	for lk in LOOKS:
		for b in BUILDINGS:
			out.append(building(lk, b))
		out.append(bridges(lk))
	for b in COMMON:
		out.append(building("", b))
	for lk in ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades"]:
		out.append(lamps(lk))
	out.append(FIELD)
	out.append_array(kit_set())
	return out
