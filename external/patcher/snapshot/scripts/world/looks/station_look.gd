class_name StationLook
extends RefCounted
## The space stations' look: their models - art/models/stations/<empire>.glb (each empire's station, "plain" the
## independents'), platform_big / platform_small (a landing platform, four a station) and turret (its guns) - ECurve
## objects modelled in Morpheas (baked once from the old layout code: on 2026-12-01), loaded on workers at the
## title (start) and shared by every station; CosmosStation places them and keeps them solid (each solid's "atrapos_hit"
## extras). Every solid's paint zones (EmpireKit's: empire.gdshader paints by them) are its finish - zones(), decal() -
## made again by ECurves after an edit, so an edited part keeps its look.

const SELF := "res://scripts/world/looks/station_look.gd"
const DIR := "res://art/models/stations/"
## Every model of the family (an empire's station by its id, "plain" for the independents').
const MODELS := ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades", "pirates", "plain", "platform_big", "platform_small", "turret"]
const EPS := 0.08              # m: a point on a drum's side (the revolve's points are its profile's, turned)


static func _r_at(d: Array, y: float) -> float:
	var h := float(d[1]) - float(d[0])
	return lerpf(float(d[2]), float(d[3]), clampf((y - float(d[0])) / h, 0.0, 1.0) if h > 0.0 else 0.0)


## (Finish: every mesh made of a station's solid, in the game and after an edit) Its zones as the vertices'
## colours (EmpireKit.Mesher's: zone / 16 in red): `zone` all over, or by face and segment (`rules`, a ring's),
## or by the drum each face is of (`drums`, the tower's); `flat`: each face its own normal (few sides: a hard
## edge between each, as the old boxes had). Faces fallen to nothing (along the axis) left out; no index (the
## station's baked mesh has none: added to it as it is).
static func zones(mesh: ArrayMesh, args: Dictionary) -> Array:
	var a := ECurveKit.arrays_of(mesh)   # (the builder's own data: never asked of the renderer - on a worker that waits for the main thread)
	if a.is_empty():
		return []
	var zone := int(args.get("zone", 0))
	var rules: Array = args.get("rules", [])
	var drums: Array = args.get("drums", [])
	var flat := bool(args.get("flat", false))
	var rim: Array = args.get("rim", [])   # ([zone, its faces' normal]: a slab's rim - faces across it - in that zone)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
	var ax: Array = args.get("axis", [0.0, 0.0])
	var ox := float(ax[0])
	var oz := float(ax[1])
	var segs := int(args.get("segs", 1))
	var seen := {}   # (a tower's faces by where they are on its outline: each side's zone found once)
	var ov := PackedVector3Array()
	var on := PackedVector3Array()
	var ou := PackedVector2Array()
	var oc := PackedColorArray()
	for t in range(0, idx.size(), 3):
		var i0 := idx[t]
		var i1 := idx[t + 1]
		var i2 := idx[t + 2]
		var p0 := v[i0]
		var p1 := v[i1]
		var p2 := v[i2]
		var cr := (p1 - p0).cross(p2 - p0)
		if cr.length() < 1e-6:
			continue
		var fn := cr.normalized()
		if fn.dot(nn[i0] + nn[i1] + nn[i2]) < 0.0:
			fn = -fn
		var c := (p0 + p1 + p2) / 3.0
		var z := zone
		if not rules.is_empty():
			var rd := Vector3(c.x - ox, 0, c.z - oz).normalized()
			var nr := fn.dot(rd)
			var cls := 1 if nr > 0.9 else 2 if nr < -0.9 else 4 if fn.y > 0.9 else 8 if fn.y < -0.9 else 16 if fn.y > 0.0 else 32
			var seg := int(fposmod(atan2(c.z - oz, c.x - ox), TAU) / TAU * segs) % segs
			# (where it is in the section: its corners' distance from the axis - on the outline turned - less R)
			var sx := (Vector2(p0.x - ox, p0.z - oz).length() + Vector2(p1.x - ox, p1.z - oz).length() + Vector2(p2.x - ox, p2.z - oz).length()) / 3.0 + ox
			for r in rules:
				var bx: Array = r[4] if (r as Array).size() > 4 else []
				if not bx.is_empty() and (sx < float(bx[0]) - 0.01 or sx > float(bx[1]) + 0.01 or c.y < float(bx[2]) - 0.01 or c.y > float(bx[3]) + 0.01):
					continue
				if int(r[0]) & cls and (int(r[1]) <= 0 or (r[2] as Array).has(seg % int(r[1]))):
					z = int(r[3])
					break
		elif not drums.is_empty():
			var ra := Vector2(p0.x - ox, p0.z - oz).length()
			var rb := Vector2(p1.x - ox, p1.z - oz).length()
			var rc := Vector2(p2.x - ox, p2.z - oz).length()
			var key := Vector4(snappedf(minf(ra, minf(rb, rc)), 0.01), snappedf(maxf(ra, maxf(rb, rc)), 0.01),
				snappedf(minf(p0.y, minf(p1.y, p2.y)), 0.01), snappedf(maxf(p0.y, maxf(p1.y, p2.y)), 0.01))
			if not seen.has(key):
				seen[key] = _drum_zone(drums, [p0, p1, p2], ox, oz, zone)
			z = seen[key]
		elif not rim.is_empty() and absf(fn.dot(rim[1])) < 0.5:
			z = int(rim[0])
		for i in [i0, i1, i2]:
			ov.append(v[i])
			on.append(fn if flat else nn[i])
			ou.append(uv[i] if not uv.is_empty() else Vector2.ZERO)
			oc.append(Color(z / 16.0, 0, 0, 1))
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = ov
	out[Mesh.ARRAY_NORMAL] = on
	out[Mesh.ARRAY_TEX_UV] = ou
	out[Mesh.ARRAY_COLOR] = oc
	return out if not ov.is_empty() else []   # (the kit makes the mesh of them, keeping them on it: ECurveKit.arrays_of)


## The zone of the drum a face is of: the closest one holding all its corners (inside it or on its side).
static func _drum_zone(drums: Array, ps: Array, ox: float, oz: float, fallback: int) -> int:
	var best := INF
	var z := fallback
	var near := INF
	var nz := fallback
	for d in drums:
		var fits := true
		var gap := 0.0
		var worst := 0.0
		for p: Vector3 in ps:
			var r := Vector2(p.x - ox, p.z - oz).length()
			var ra := _r_at(d, p.y)
			worst = maxf(worst, absf(ra - r) + maxf(float(d[0]) - p.y, 0.0) + maxf(p.y - float(d[1]), 0.0))
			if p.y < float(d[0]) - EPS or p.y > float(d[1]) + EPS or r > ra + EPS:
				fits = false
			gap += ra - r
		if fits and gap < best:
			best = gap
			z = int(d[4])
		if worst < near:
			near = worst
			nz = int(d[4])
	return z if best < INF else nz


## (Finish: a decal's solids - friezes, banners, roundels: thin slabs) Its zone as zones() puts it, `g` (the frieze's
## repeats / 40) in green, and each face's UV across the decal it's of ([middle, right, down]: the nearest - 0..1 from
## its corner at -right -down), as the shader reads them.
static func decal(mesh: ArrayMesh, args: Dictionary) -> Array:
	var out := zones(mesh, {"zone": int(args.get("zone", 0)), "flat": true})
	if out.is_empty():
		return out
	var ds: Array = args.get("decals", [])
	var g := float(args.get("g", 0.0))
	var v: PackedVector3Array = out[Mesh.ARRAY_VERTEX]
	var uv := PackedVector2Array()
	uv.resize(v.size())
	var col: PackedColorArray = out[Mesh.ARRAY_COLOR]
	for t in range(0, v.size(), 3):
		var c := (v[t] + v[t + 1] + v[t + 2]) / 3.0
		var best := -1
		var score := INF
		for i in ds.size():
			var p: Vector3 = c - (ds[i][0] as Vector3)
			var r: Vector3 = ds[i][1]
			var d: Vector3 = ds[i][2]
			var s := maxf(absf(p.dot(r)) / maxf(r.length_squared(), 1e-6), absf(p.dot(d)) / maxf(d.length_squared(), 1e-6))
			if s < score:
				score = s
				best = i
		for k in 3:
			col[t + k] = Color(col[t + k].r, g, 0, 1)
			if best < 0:
				continue
			var p: Vector3 = v[t + k] - (ds[best][0] as Vector3)
			var r: Vector3 = ds[best][1]
			var d: Vector3 = ds[best][2]
			uv[t + k] = Vector2(0.5 + 0.5 * p.dot(r) / maxf(r.length_squared(), 1e-6), 0.5 + 0.5 * p.dot(d) / maxf(d.length_squared(), 1e-6))
	out[Mesh.ARRAY_TEX_UV] = uv
	out[Mesh.ARRAY_COLOR] = col
	return out


# --- The models -----------------------------------------------------------------------------------------------------

static var _asked := {}
static var _scenes := {}


static func path_of(id: String) -> String:
	return DIR + (id if id != "" else "plain") + ".glb"


## (the title: CosmosWarm) Every station model loaded on a worker now: the first station built doesn't wait for a file.
static func start() -> void:
	for id: String in MODELS:
		request(id)


## Model `id` asked for on a worker (a station laid out asks for its own: ready by its next loading step). Not
## headless: the dummy renderer's meshes made on a worker race the main thread's (scene() loads it there).
static func request(id: String) -> void:
	var p := path_of(id)
	if _scenes.has(p) or DisplayServer.get_name() == "headless":
		return
	ModelParts.request(p)
	_asked[p] = true


## Model `id` loaded (or not asked for on a worker: scene() loads it at once).
static func loaded(id: String) -> bool:
	var p := path_of(id)
	return _scenes.has(p) or not _asked.has(p) or ModelParts.loaded(p) != null


## Model `id` (kept for the run: every station of it shares its meshes) - waits if it's still loading.
static func scene(id: String) -> PackedScene:
	var p := path_of(id)
	if _scenes.has(p):
		return _scenes[p]
	var ps := ModelParts.now(p)   # (its variant saved in Morpheas if there is one)
	_asked.erase(p)
	_scenes[p] = ps
	return ps


## (Live reload: model `path` saved in Morpheas) Read again for the next station made.
static func forget(path: String) -> void:
	if path.begins_with(DIR):
		_scenes.erase(path)
		_solids_of.erase(path)
		_asked.erase(path)


## A model's solids, laid out as saved: [[name, mesh, transform, its solid parts' boxes and cylinders ([cylinder?,
## transform, half size] in the model's space)]...] - read once a model, from one instance of it.
static var _solids_of := {}


static func solids(id: String) -> Array:
	var p := path_of(id)
	if _solids_of.has(p):
		return _solids_of[p]
	var out: Array = []
	var ps := scene(id)
	if ps:
		var root := ps.instantiate() as Node3D
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			var xf := _xf_in(root, mi)
			var hits: Array = []
			var ex: Variant = mi.get_meta("extras", {})
			if ex is Dictionary:
				for h in (ex as Dictionary).get("atrapos_hit", []):
					var f: Array = h[1]
					var hx := Transform3D(Basis(Vector3(f[0], f[1], f[2]), Vector3(f[3], f[4], f[5]), Vector3(f[6], f[7], f[8])), Vector3(f[9], f[10], f[11]))
					hits.append([int(h[0]) == 1, xf * hx, Vector3(h[2][0], h[2][1], h[2][2])])
			out.append([str(mi.name), mi.mesh, xf, hits])
		root.free()
	_solids_of[p] = out
	return out


static func _xf_in(root: Node3D, n: Node3D) -> Transform3D:
	var xf := n.transform
	var p := n.get_parent() as Node3D
	while p != null and p != root:
		xf = p.transform * xf
		p = p.get_parent() as Node3D
	return xf
