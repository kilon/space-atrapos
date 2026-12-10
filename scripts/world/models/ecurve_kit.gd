class_name ECurveKit
extends RefCounted
## Generators building ECurve objects: a look's code draws curves (ECurves' own data - circles, outlines, lines)
## and makes solids of them (extrude, revolve, loft, pipe, sweep, fill - ECurves' own builders, so a solid's mesh
## here is the very mesh ECurves makes of it), each a MeshInstance3D carrying its recipe (meta "ecurve"). In the
## game it's just its mesh; in Morpheas the build's curves join ECurves' scene - its solids are live, their edges
## dragged as your own objects' are - and your edits (each curve's points, by "<part>/<curve>") are kept in the
## asset's recipe and made again every build: in Morpheas after a rebuild, in the game by part() itself (edits()).
##
##   var ring := ECurveKit.part("Ring", "revolve", [ECurveKit.circle("Profile", Vector3(354, 0, 0), 17.0, Vector3.UP)],
##       360.0, {"axis": [Vector3.ZERO, Vector3.FORWARD], "segs": 96}, "gate")
##
## Any thread: plain data in, a mesh out (meshes cached: the same recipe, the same mesh - shared).

const CTS := preload("res://scripts/editor/mesh/curve/curve_meshes.gd")   # (the old curves' meshes: static, outside the ECurves editor since 2026-12-10)
## A part's recipe, on it as meta: {asset, kind, curves: [curve dicts], value, segs, axis: [origin, direction] or []}.
const META := "ecurve"

static var _cache := {}
static var _lock := Mutex.new()
## Edits by asset: asset id -> {"<part>/<curve>": PackedVector3Array} (read from the recipes registered for it).
static var _edits := {}
static var _edits_read := {}


# --- Curves (ECurves' data: kind, ctrl - its points in the part's own space -, closed, n - its plane's normal) ---

## A circle (`steps` points round it - ECurves' own have 64: a thin tube needs fewer).
static func circle(name: String, centre: Vector3, radius: float, n := Vector3.FORWARD, steps := 64) -> Dictionary:
	var u := n.cross(Vector3.UP if absf(n.normalized().y) < 0.9 else Vector3.RIGHT).normalized()
	return {"kind": "circle", "name": name, "ctrl": PackedVector3Array([centre, centre + u * radius]), "closed": true, "n": n.normalized(), "steps": steps}


## A closed outline through `pts` (a polygon, straight sides) in the plane with normal `n`.
static func outline(name: String, pts: PackedVector3Array, n := Vector3.FORWARD) -> Dictionary:
	return {"kind": "line", "name": name, "ctrl": pts, "closed": true, "n": n.normalized()}


## A rectangle w x h centred on `centre`, in the plane with normal `n`.
static func rect(name: String, centre: Vector3, w: float, h: float, n := Vector3.FORWARD) -> Dictionary:
	n = n.normalized()
	var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := n.cross(u)
	var a := u * w * 0.5
	var b := v * h * 0.5
	return outline(name, PackedVector3Array([centre - a - b, centre + a - b, centre + a + b, centre - a + b]), n)


# --- Solids ------------------------------------------------------------------------------------

## A solid part: `kind` ("extrude" - `value` its height along the curves' normal; "revolve" - `value` degrees about
## opts.axis [origin, direction]; "loft"; "pipe" - `value` its radius; "sweep" - curves [profile, path]; "fill") made
## of `curves`, named `name`. opts: segs (a revolve's steps), both (an extrude both ways), material, xform. `asset`:
## the generator's id - your edits to it (its recipe) made on its curves first. opts.finish: [script path, static
## func name, args] - `func(mesh: ArrayMesh, args) -> ArrayMesh or Array` run on the mesh the curves make (a look's zones,
## colours, custom data the builders don't give): the same in the game, in Morpheas, and after every edit. It reads the
## mesh's data with arrays_of(mesh) - never surface_get_arrays: on a worker that asks the renderer, which waits for the main
## thread - and a main thread waiting for that worker never answers. It returns a mesh, or its surface's arrays (Array:
## the kit makes the mesh, the data kept on it).
static func part(name: String, kind: String, curves: Array, value: float, opts := {}, asset := "") -> MeshInstance3D:
	var rec := recipe(name, kind, curves, value, opts, asset)
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh_of(rec)
	mi.set_meta(META, rec)
	if opts.has("material"):
		mi.material_override = opts["material"]
	if opts.has("xform"):
		mi.transform = opts["xform"]
	return mi


## A part's recipe (part()'s, without the node): your edits made on its curves. warm() a generator's solids with it.
static func recipe(name: String, kind: String, curves: Array, value: float, opts := {}, asset := "") -> Dictionary:
	var cs: Array = []
	var ed := edits(asset)
	for c in curves:
		var d: Dictionary = (c as Dictionary).duplicate(true)
		var key := "%s/%s" % [name, str(d.get("name", ""))]
		d["orig"] = d["ctrl"]   # (the generator's own points: an edit is what differs from them)
		if ed.has(key):
			d["ctrl"] = ed[key]
		cs.append(d)
	return {"name": name, "asset": asset, "kind": kind, "curves": cs, "value": value, "segs": int(opts.get("segs", 48)),
		"axis": opts.get("axis", []), "both": bool(opts.get("both", false)), "finish": opts.get("finish", [])}


## A recipe as a model file keeps it (a solid's glTF extras, "atrapos_ecurve" - JSON): its kind, value, steps, axis and
## finish (its script's path, its function, its arguments as text) - not its curves (the model's own, by id).
static func lean(rec: Dictionary) -> Dictionary:
	var out := {"name": str(rec.get("name", "")), "kind": str(rec.get("kind", "")), "value": float(rec.get("value", 0.0)),
		"segs": int(rec.get("segs", 48)), "both": bool(rec.get("both", false))}
	var ax: Array = rec.get("axis", [])
	if ax.size() >= 2:
		out["axis"] = [var_to_str(ax[0]), var_to_str(ax[1])]
	var fin: Array = rec.get("finish", [])
	if fin.size() >= 2:
		out["finish"] = [str(fin[0]), str(fin[1]), var_to_str(fin[2] if fin.size() > 2 else {})]
	return out


## lean()'s recipe back (its curves given by the model: rebuild(rec, curves)).
static func unlean(d: Dictionary) -> Dictionary:
	var ax: Array = []
	if d.get("axis") is Array and (d["axis"] as Array).size() >= 2:
		ax = [str_to_var(str(d["axis"][0])), str_to_var(str(d["axis"][1]))]
	var fin: Array = []
	if d.get("finish") is Array and (d["finish"] as Array).size() >= 2:
		fin = [str(d["finish"][0]), str(d["finish"][1]), str_to_var(str(d["finish"][2])) if (d["finish"] as Array).size() > 2 else {}]
	return {"name": str(d.get("name", "")), "asset": "", "kind": str(d.get("kind", "")), "curves": [], "value": float(d.get("value", 0.0)),
		"segs": int(d.get("segs", 48)), "axis": ax, "both": bool(d.get("both", false)), "finish": fin}


## (ECurves, after an edit) The part's mesh made again of `curves` (its curves as they are now - in its recipe's order).
static func rebuild(rec: Dictionary, curves: Array) -> ArrayMesh:
	var r := rec.duplicate()
	r["curves"] = curves
	return mesh_of(r)


## (Any thread) A generator's solids' meshes made now, into the cache - [[name, kind, curves, value, opts]...]: its
## first build after is quick (a look's start(), on a worker at the title).
static func warm(solids: Array, asset := "") -> void:
	for s in solids:
		mesh_of(recipe(s[0], s[1], s[2], s[3], s[4], asset))


static var _tasks: Array = []


## warm() on a worker, tracked: waited for at exit (wait_all - a task left unwaited aborts Godot on quitting).
static func start_warm(solids: Array, asset := "", what := "ecurve meshes") -> int:
	var id := WorkerThreadPool.add_task(func(): warm(solids, asset), false, what)
	_lock.lock()
	_tasks.append(id)
	_lock.unlock()
	return id


## Every warm-up waited for (Settings at exit; a look before it builds - wait(id)).
static func wait_all() -> void:
	_lock.lock()
	var ids := _tasks.duplicate()
	_tasks.clear()
	_lock.unlock()
	for id in ids:
		WorkerThreadPool.wait_for_task_completion(id)


## One warm-up waited for (a look's first build).
static func wait(id: int) -> void:
	_lock.lock()
	var had := _tasks.has(id)
	_tasks.erase(id)
	_lock.unlock()
	if had:
		WorkerThreadPool.wait_for_task_completion(id)


## The mesh a recipe makes (ECurves' builders - the same as it makes of the same curves), cached.
static func mesh_of(rec: Dictionary) -> ArrayMesh:
	var shape := (rec["curves"] as Array).map(func(c): return [c.get("kind"), c.get("ctrl"), c.get("closed"), c.get("n"), c.get("steps", 64)])
	var key := var_to_str([rec["kind"], shape, rec["value"], rec["segs"], rec["axis"], rec.get("both", false), rec.get("finish", [])]).hash()
	_lock.lock()
	var hit: Variant = _cache.get(key)
	_lock.unlock()
	if hit is ArrayMesh:
		return hit
	var cs: Array = rec["curves"]
	var v := float(rec["value"])
	var m: ArrayMesh = null
	match str(rec["kind"]):
		"extrude":
			m = CTS._ext(cs, v, bool(rec.get("both", false)))
		"revolve":
			var ax: Array = rec["axis"]
			var axis: Array = [ax[0], (ax[1] as Vector3).normalized(), -1] if ax.size() >= 2 else CTS.default_axis(cs[0])
			m = CTS.revolve_mesh(cs, deg_to_rad(v), int(rec["segs"]), axis)
		"loft":
			m = CTS.loft_mesh(cs)
		"pipe":
			m = CTS.pipe_mesh(cs, v, 16)
		"sweep":
			m = CTS.sweep_mesh(cs[0], cs[1]) if cs.size() >= 2 else null
		"fill":
			m = CTS.fill_mesh(cs)
	if m == null:
		m = ArrayMesh.new()
	var fin: Array = rec.get("finish", [])
	if fin.size() >= 2 and m.get_surface_count() > 0:
		var s: Script = load(str(fin[0]))
		var fa: Variant = fin[2] if fin.size() > 2 else {}
		if fa is Dictionary and bool((fa as Dictionary).get("curves_in", false)):   # (a finish that reads the curves themselves - RingSolid)
			fa = (fa as Dictionary).duplicate()
			fa["_curves"] = cs
		var done: Variant = s.call(str(fin[1]), m, fa)
		if done is ArrayMesh:
			m = done
		elif done is Array and not (done as Array).is_empty():
			m = of_arrays(done)
	_lock.lock()
	if _cache.size() > 512:
		_cache.clear()
	_cache[key] = m
	_lock.unlock()
	return m


## A mesh's surface data without asking the renderer (any thread): what the builder made it of (kept on it as meta
## "arrays" - ECurves' builders and of_arrays keep it); on the main thread only, a mesh without it read the usual way.
static func arrays_of(m: Mesh) -> Array:
	if m == null:
		return []
	if m.has_meta("arrays"):
		return m.get_meta("arrays")
	if OS.get_thread_caller_id() == OS.get_main_thread_id() and m.get_surface_count() > 0:
		return m.surface_get_arrays(0)
	push_error("ECurveKit.arrays_of: a mesh with no data of its own, read off the main thread (it would wait on the renderer)")
	return []


## A mesh made of a surface's arrays, the arrays kept on it (arrays_of reads them back on any thread).
static func of_arrays(a: Array, flags := 0) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
	m.set_meta("arrays", a)
	return m


# --- Your edits ---------------------------------------------------------------------------------

## Generator `asset`'s edits ({"<part>/<curve>": points}): from the recipes registered as its layers ("curves" in
## their layer record) - read once; Morpheas sets them as you edit (set_edits).
static func edits(asset: String) -> Dictionary:
	if asset == "":
		return {}
	_lock.lock()
	var known := _edits_read.has(asset)
	var out: Dictionary = _edits.get(asset, {})
	_lock.unlock()
	if known:
		return out
	var found := {}
	for e in Recipes.layers_for(asset):
		var layer: Dictionary = (e["recipe"] as Dictionary).get("layer", {})
		var cv: Dictionary = layer.get("curves", {}) if layer.get("curves") is Dictionary else {}
		for k in cv:
			found[k] = points_of(cv[k])
	_lock.lock()
	_edits[asset] = found
	_edits_read[asset] = true
	_lock.unlock()
	return found


## (Morpheas) `asset`'s edits as they are now - its builds from now on make them.
static func set_edits(asset: String, e: Dictionary) -> void:
	_lock.lock()
	_edits[asset] = e.duplicate(true)
	_edits_read[asset] = true
	_cache.clear()
	_lock.unlock()


## Edits read again (a recipe saved or registered).
static func reload() -> void:
	_lock.lock()
	_edits = {}
	_edits_read = {}
	_cache.clear()
	_lock.unlock()


## Points as a recipe keeps them ([[x, y, z]...]) and back.
static func points_json(p: PackedVector3Array) -> Array:
	var out := []
	for v in p:
		out.append([v.x, v.y, v.z])
	return out


static func points_of(a: Variant) -> PackedVector3Array:
	if a is PackedVector3Array:
		return a
	var out := PackedVector3Array()
	if a is Array:
		for v in a:
			out.append(Vector3(float(v[0]), float(v[1]), float(v[2])))
	return out
