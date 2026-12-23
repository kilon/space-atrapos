class_name MorpheasBuild
extends RefCounted
## Morpheas's build, on its worker: the edited file compiled (MorpheasCompile), the
## adapter's build run with the copy (MorpheasAdapters), what it gave checked and
## made ready for the main thread - big surfaces cut into pieces of at most
## PIECE vertices, each with a triangle mesh for picking - all before the main
## thread sees it. And the little helpers around it: the script's constants for
## the inspector, the paused build's mesh so far, which line made a triangle (the
## trace), find in files.

const PIECE := 60000
const SEARCH_ROOTS := ["res://scripts", "res://shaders", "res://data/docs"]
const SEARCH_EXT := ["gd", "gdshader", "gdshaderinc", "md"]


## (Worker) Compile, build, prepare: into `out` - compile {ok, script, errors, ms}, result, build_ms, surface_tris.
## One generator build at a time (the scene's, a part's, a preview's: generators keep static caches - two threads
## filling one corrupt it). Recursive: a build inside a build is fine.
static var lock := Mutex.new()


## Looks whose cages are recorded only by the game's own script (an inner recorder class the side-compiled copy lacks).
const OWN_CAGES := ["res://scripts/world/life/cosmos_flora.gd", "res://scripts/world/looks/equipment_look.gd"]


static func work(out: Dictionary, path: String, src: String, debug: bool, build: Callable, ctx: Dictionary) -> void:
	lock.lock()
	_work(out, path, src, debug, build, ctx)   # (as its code makes it: ECurves only for a part you edit - Tab; your edits' parts made again after - MorpheasModel.after_rebuild)
	stage(out, "")   # (the last step logged with its time - the loading bar's list complete)
	lock.unlock()


## (Worker) What the build is doing now, for the viewport's loading bar (Morpheas._load_bar): `text` the step, `frac` how
## far through it (0..1, -1 unknown). The step before is logged with its time. Under the out's own lock ("plock" - the
## main thread reads it while this thread writes); a build without one (a part's, a preview's) reports nothing.
static func stage(out: Dictionary, text: String, frac := -1.0) -> void:
	var lk: Variant = out.get("plock")
	if not lk is Mutex:
		return
	(lk as Mutex).lock()
	var now := Time.get_ticks_usec()
	var prev := str(out.get("stage", ""))
	if prev.get_slice(":", 0) != text.get_slice(":", 0):   # (a new step - "Meshing: 3 / 76" and "Meshing: 4 / 76" are one)
		if prev != "" and now - int(out.get("stage_t", now)) >= 1000:   # (a step under a millisecond - a hand-over - not listed)
			(out["log"] as Array).append([prev.get_slice(":", 0), (now - int(out.get("stage_t", now))) / 1000.0])
		out["stage_t"] = now
	out["stage"] = text
	out["frac"] = frac
	(lk as Mutex).unlock()


static func _work(out: Dictionary, path: String, src: String, debug: bool, build: Callable, ctx: Dictionary) -> void:
	stage(out, "Compiling %s" % path.get_file())
	var c := MorpheasCompile.compile(path, src, debug)
	out["compile"] = c
	if not c["ok"]:
		return
	MorpheasCompile.keep(c["script"])
	var t0 := Time.get_ticks_usec()
	MorpheasDebug.build_thread = OS.get_thread_caller_id()
	stage(out, "Running the generator")
	var r: Variant = build.call(c["script"], ctx)
	if r is Dictionary and not (r as Dictionary).has("model") and not (r as Dictionary).has("error") and path in OWN_CAGES \
			and MorpheasAdapters.cage_wanted():
		# (a look whose cage recorder is an inner class of the game's script - the side-compiled copy's builders are
		# plain, they record no cage: built again with the game's own script, saved edits hot-reloaded into it, its
		# ECurve model the asset - plants, armour)
		stage(out, "Recording its spline cages")
		var again: Variant = build.call(load(path), ctx)
		if again is Dictionary and (again as Dictionary).get("model") is Dictionary:
			r = again
	MorpheasDebug.build_thread = -1
	out["build_ms"] = (Time.get_ticks_usec() - t0) / 1000.0
	if not r is Dictionary:
		out["result"] = {"error": "the build stopped (a runtime error - see Output)"}
		return
	var res: Dictionary = r
	if res.has("error"):
		out["result"] = res
		return
	stage(out, "Its parts and sockets")
	AssetParts.after_build(c["script"], res, ctx.get("params", {}))   # (its parts: their shared properties, their sockets)
	if res.get("model") is Dictionary and str((res["model"] as Dictionary).get("format", "")) == "ecm" \
			and not bool(load("res://scripts/world/ecurve/ec_edited.gd").cages()):
		# (a look whose code is written as cages, nothing edited: shown as its code makes it - plain parts, no ECurve object
		# till one's edited: morpheas_ecm.gd plain_of_model)
		stage(out, "Meshing it as the game draws it")
		load("res://scripts/editor/morpheas/morpheas_ecm.gd").plain_of_model(res, str(ctx.get("emp", "")), str(out.get("adapter", "")), str(out.get("title", "")))
	if res.get("model") is Dictionary and str((res["model"] as Dictionary).get("format", "")) == "ecm":
		# (a ported look: its ECurve model is the scene - every object meshed here, by its key: morpheas_ecm.gd)
		res["ecm_meshes"] = load("res://scripts/editor/morpheas/morpheas_ecm.gd").premesh(res["model"],
			func(i: int, n: int) -> void: stage(out, "Meshing it as the game draws it: %d / %d" % [i + 1, n], float(i) / maxf(n, 1)), true)
		res["ecm_light"] = true   # (light: Edit mode makes an object a full ECurve object - MECM.make_full)
		stage(out, "Placing it in the scene")
		out["result"] = res
		return
	var surfaces: Array = []
	var tris_of: Array = []
	var all_sf: Array = res.get("surfaces", [])
	for si in all_sf.size():
		var sf: Variant = all_sf[si]
		if not sf is Dictionary:
			continue
		stage(out, "Cutting surfaces into pieces: %d / %d" % [si + 1, all_sf.size()], float(si) / maxf(all_sf.size(), 1))
		var pieces: Array = []
		var total := 0
		if sf.get("mesh") is Mesh:
			var m: Mesh = sf["mesh"]
			LodKit.swap_lock.lock()   # (read whole here: its levels of detail swapped in on the main thread left it empty in between)
			var tm := m.generate_triangle_mesh()
			var n: int = MorpheasView.mesh_surface_stats(m, 0)[0] if m.get_surface_count() > 0 else 0
			var g := []   # (what it's made of - a knob turned: the same part kept, MorpheasView.update_in_place)
			for k in m.get_surface_count():
				g.append(hash(m.surface_get_arrays(k)))
			LodKit.swap_lock.unlock()
			if n == 0 and tm == null:
				continue   # (an empty mesh - a station without lanes: no part)
			pieces.append({"mesh": m, "tm": tm, "tris": n, "sig": hash(g)})
			total = n
		elif sf.get("arrays") is Array and (sf["arrays"] as Array).size() == Mesh.ARRAY_MAX and sf["arrays"][Mesh.ARRAY_VERTEX] is PackedVector3Array \
				and not (sf["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			for a in MorpheasAdapters.split(sf["arrays"], PIECE):
				var faces := faces_of(a)
				var tm := TriangleMesh.new()
				tm.create_from_faces(faces)
				pieces.append({"arrays": a, "tm": tm, "tris": faces.size() / 3, "sig": hash(a)})
				total += faces.size() / 3
		else:
			continue
		sf["pieces"] = pieces
		sf.erase("arrays")
		surfaces.append(sf)
		tris_of.append(total)
	res["surfaces"] = surfaces
	var has_model: bool = res.get("model") is Dictionary and str((res["model"] as Dictionary).get("format", "")) == "ecm" \
		and not ((res["model"] as Dictionary).get("layers", []) as Array).is_empty()   # (a look made of ECurve cages: its objects are the build)
	if surfaces.is_empty() and not res.get("node") is Node3D and not has_model:
		out["result"] = {"error": "it built nothing (no surfaces with vertices)"}
		return
	stage(out, "Placing it in the scene")
	out["result"] = res
	out["surface_tris"] = tris_of


static var _later: Array = []


## A task waited for once it's done - not now: a build may be waiting on the main thread itself
## (a node's resources made on the worker sync with it), so blocking on it here could hang.
static func wait_later(id: int) -> void:
	if id < 0:
		return
	if WorkerThreadPool.is_task_completed(id):
		WorkerThreadPool.wait_for_task_completion(id)
		return
	_later.append(id)
	var tree := Engine.get_main_loop() as SceneTree
	if tree and not tree.process_frame.is_connected(_drain_later):
		tree.process_frame.connect(_drain_later)


static func _drain_later() -> void:
	for id in _later.duplicate():
		if WorkerThreadPool.is_task_completed(id):
			WorkerThreadPool.wait_for_task_completion(id)
			_later.erase(id)
	var tree := Engine.get_main_loop() as SceneTree
	if _later.is_empty() and tree and tree.process_frame.is_connected(_drain_later):
		tree.process_frame.disconnect(_drain_later)


## A mesh's arrays as a triangle list (by its index, if it has one).
static func faces_of(a: Array) -> PackedVector3Array:
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: Variant = a[Mesh.ARRAY_INDEX]
	if not ix is PackedInt32Array or (ix as PackedInt32Array).is_empty():
		return vs.slice(0, vs.size() - vs.size() % 3)
	var idx: PackedInt32Array = ix
	var out := PackedVector3Array()
	out.resize(idx.size() - idx.size() % 3)
	for i in out.size():
		out[i] = vs[idx[i]]
	return out


## The compiled script's constants the inspector can edit: numbers, colours, vectors, text, booleans.
static func consts_of(s: Variant) -> Dictionary:
	var out := {}
	if not s is Script:
		return out
	var m: Dictionary = (s as Script).get_script_constant_map()
	for k in m:
		var v: Variant = m[k]
		if typeof(v) in [TYPE_INT, TYPE_FLOAT, TYPE_BOOL, TYPE_STRING, TYPE_COLOR, TYPE_VECTOR2, TYPE_VECTOR3]:
			out[k] = v
	return out


## The paused build's mesh so far: the biggest builder among the frames' locals and selves
## ({arrays, name, tris} or {}). (Main thread, the worker waiting.)
static func partial_of(at: Dictionary) -> Dictionary:
	var best: Object = null
	var best_n := 0
	for f in at.get("frames", []):
		var cands: Array = (f.get("locals", {}) as Dictionary).values()
		cands.append(f.get("obj"))
		for v in cands:
			if typeof(v) == TYPE_OBJECT and is_instance_valid(v):
				var n := MorpheasDebug.tris_of(v)
				if n > best_n:
					best_n = n
					best = v
	if best == null:
		return {}
	var arr := arrays_of(best)
	if arr.is_empty():
		return {}
	var s: Script = best.get_script()
	var name := s.resource_path.get_file().replace(MorpheasCompile.SUFFIX, "") if s and s.resource_path != "" else ("a Mesher" if best.get("st") is SurfaceTool else "a builder")
	return {"arrays": arr, "name": name, "tris": best_n}


## A builder's arrays as they are now (a Mesher's SurfaceTool, or its own vertex / index arrays).
static func arrays_of(v: Object) -> Array:
	if v.get("st") is SurfaceTool:
		if int(v.get("n")) <= 0:
			return []
		return (v.get("st") as SurfaceTool).commit_to_arrays()
	var verts: Variant = v.get("verts") if v.get("verts") is PackedVector3Array else v.get("v")
	if not verts is PackedVector3Array or (verts as PackedVector3Array).is_empty():
		return []
	var n: int = (verts as PackedVector3Array).size()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	for k in [["norms", Mesh.ARRAY_NORMAL], ["nr", Mesh.ARRAY_NORMAL], ["cols", Mesh.ARRAY_COLOR], ["c", Mesh.ARRAY_COLOR]]:
		var a: Variant = v.get(k[0])
		if typeof(a) >= TYPE_PACKED_BYTE_ARRAY and a.size() == n and arr[k[1]] == null:
			arr[k[1]] = a
	for k in ["idx", "ix"]:
		var ix: Variant = v.get(k)
		if ix is PackedInt32Array:
			var good := PackedInt32Array()
			var src: PackedInt32Array = ix
			var m := src.size() - src.size() % 3
			for i in range(0, m, 3):
				if src[i] < n and src[i + 1] < n and src[i + 2] < n:
					good.append(src[i])
					good.append(src[i + 1])
					good.append(src[i + 2])
			if good.is_empty():
				return []
			arr[Mesh.ARRAY_INDEX] = good
			break
	return arr


## Which line made triangle `face` of surface `si` (its builder's records: the line whose run
## took its triangle count past `face`); face < 0: the line that made most of it.
## {line, from, to} or {}.
static func line_for(trace: Dictionary, si: int, face: int) -> Dictionary:
	var recs: Array = trace.get("records", [])
	var st: Array = trace.get("surfaces", [])
	if recs.is_empty() or si < 0 or si >= st.size():
		return {}
	var want := int(st[si])
	# The builder whose last count is the surface's (else the nearest).
	var last := {}
	for r in recs:
		last[r[0]] = maxi(int(last.get(r[0], 0)), int(r[1]))
	var bid: Variant = null
	var gap := INF
	for b in last:
		var g := absf(float(last[b]) - want)
		if g < gap:
			gap = g
			bid = b
	if bid == null:
		return {}
	var prev := 0
	var most := {}
	for r in recs:
		if r[0] != bid:
			continue
		var n := int(r[1])
		if n > prev:
			if face >= 0 and face >= prev and face < n:
				return {"line": int(r[2]), "from": prev, "to": n}
			if face < 0:
				most[int(r[2])] = int(most.get(int(r[2]), 0)) + n - prev
		prev = maxi(prev, n)
	if face < 0 and not most.is_empty():
		var bl := -1
		var bn := -1
		for l in most:
			if int(most[l]) > bn:
				bn = int(most[l])
				bl = int(l)
		return {"line": bl, "from": 0, "to": 0}
	return {}


## (Worker) Every line of the game's scripts and shaders matching `q`: [[path, line, text]...].
static func search(q: String, regex := false) -> Array:
	var re := RegEx.new()
	if re.compile(q if regex else "(?i)" + MorpheasCode._escape(q)) != OK:
		return []
	var out: Array = []
	for r in SEARCH_ROOTS:
		_search_dir(r, re, out)
	return out


static func _search_dir(dir: String, re: RegEx, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null or out.size() >= 2000:
		return
	for f in d.get_files():
		if not f.get_extension() in SEARCH_EXT:
			continue
		var p := dir.path_join(f)
		var lines := FileAccess.get_file_as_string(p).split("\n")
		for i in lines.size():
			if re.search(lines[i]):
				out.append([p, i + 1, lines[i]])
				if out.size() >= 2000:
					return
	for s in d.get_directories():
		if not s.begins_with("."):
			_search_dir(dir.path_join(s), re, out)
