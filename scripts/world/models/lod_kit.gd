class_name LodKit
extends RefCounted
## The game's levels of detail for every kind of 3D asset (the plants have their
## own, finer chain on top of it: FloraLods). Each mesh gets a chain of simpler
## versions of itself - meshoptimizer through ImporterMesh, seams and skin
## weights kept - stored with the mesh's surfaces, so the renderer picks, per
## instance and per frame, the coarsest one whose error stays under a pixel on
## screen (Viewport.mesh_lod_threshold): a far station, a far herd, a far crowd
## drawn with a fraction of their triangles, and the shadow passes too; nothing
## visibly changes - each step is under a pixel.
##
## Meshes are given their chains off the main thread and once each (most are
## shared): the builder hands over the arrays it made the mesh from -
##   LodKit.later(mesh, [arrays...])          # (main thread) chain made on a worker,
##                                            # the mesh's surfaces swapped for ones with it, a few a frame
##   LodKit.later(mesh, [arrays...], 0, true) # the big things (stations, ships, towns, bridges, monsters):
##                                            # LodMorph's chain - fine steps all the way down, each
##                                            # vertex sliding onto the one it joins (their shaders include
##                                            # lod_morph.gdshaderinc; their nodes LodDriver.bind)
##   var lods := LodKit.lods(arrays)          # (worker) the chain, for add_surface_from_arrays
##   LodKit.reach(node, size_m)               # visibility range by size: small things stop drawing far out
## LodKit.pump() (each frame, Cosmos) swaps the finished ones in within the frame's budget.

const MERGE_ANGLE := 25.0       # (normals merged under this angle: seams kept above it)
const SPLIT_ANGLE := 60.0
const MIN_TRIS := 64            # (smaller meshes: no chain - nothing to gain)
const FINE := true              # (the fine chain - lods())
const STEP := 0.15              # each targeted level this share fewer triangles than the last
const FINE_MIN := 0.1           # (levels kept at least this share apart)
const MIN_FLOOR := 24           # (no targeted level under this many triangles)
const MAX_LEVELS := 28
const HUGE_TRIS := 60000        # (meshes this big: fewer levels - their index memory)
const MAX_LEVELS_HUGE := 14
const STEP_HUGE := 0.2
const BIG_TRIS := 20000         # (meshes this big: their chain's indices at most BUDGET_HUGE x theirs, else BUDGET x)
const BUDGET := 6
const BUDGET_HUGE := 3
const PUMP_LOOKS := 16          # jobs looked at a frame (each asks the worker pool: hundreds waiting cost 1.5 ms)
static var _pump_at := 0
const PUMP_US := 600            # main-thread time a frame swapping chains in
const MORPH_TASKS := 3          # LodMorph's chains made so many at a time - the rest wait their turn (one, when they were GDScript: in C++ since
                                # 2026-12-23; a waiting one keeps its mesh's arrays - 260 MB of them as a game began)
const REACH_PER_M := 600.0      # a thing stops drawing this many of its sizes away

static var _done := {}          # mesh instance id -> true (has its chain or is being given one)
static var swap_lock := Mutex.new()   # (held while a mesh's surfaces are swapped - or read whole on a worker: town_cache.gd; the main thread never waits for it)
static var _lock := Mutex.new()  # (meshes are made on workers too)
static var _jobs: Array = []    # [task id, mesh (weak), arrays per surface, out]
static var _quitting := false
static var _stop: Array = [false]   # (LodMorph's chains: given up when leaving)
static var hold := false        # (Cosmos, each frame: the ground or its plants building - no morphing chain started meanwhile: theirs come first)
static var made := 0            # (chains made: tests, the HUD's debug line)
static var tris_in := 0         # (their full triangles / their coarsest levels' - the saving at a distance)
static var tris_low := 0


## (Worker) The chain for `arrays` (one surface): {screen error: index array, ...}
## as ArrayMesh.add_surface_from_arrays takes it ({} when too small or no gain).
## `fmt`: the surface's extra format flags (custom channels).
##
## Fine: not the halving steps of ImporterMesh.generate_lods alone (4-6 levels, each
## about half the last - a visible step at each). Its levels (meshoptimizer, normals
## merged under MERGE_ANGLE, nothing locked: they reach a few dozen triangles) are
## the backbone and give the real geometric errors; between them, levels of every
## STEP fewer triangles from the same simplifier aimed at a triangle count
## (SurfaceTool.generate_lod on the mesh welded by position - each new triangle's
## corners its original vertices whose normals face it best: normals, colours, skin
## weights and custom channels kept), each given the error the backbone's curve
## (log error over log triangles) has at its count. Where the targeted simplifier
## stalls (open, boxy assemblies: towns, stations - their borders stay put) the
## backbone carries on. Levels kept at least FINE_MIN fewer triangles apart, at
## most MAX_LEVELS, errors rising. `fine` false: the backbone alone.
static func lods(arrays: Array, fmt := 0, fine := FINE) -> Dictionary:
	var ix = arrays[Mesh.ARRAY_INDEX]
	if ix == null or (ix as PackedInt32Array).size() < MIN_TRIS * 3:
		return {}
	var full := (ix as PackedInt32Array).size() / 3
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, null, "", fmt)
	im.generate_lods(MERGE_ANGLE, SPLIT_ANGLE, [])
	var back: Array = []   # [triangles, error, indices]
	for i in im.get_surface_lod_count(0):
		var li := im.get_surface_lod_indices(0, i)
		back.append([li.size() / 3, im.get_surface_lod_size(0, i), li])
	if not fine or back.is_empty():
		var out := {}
		for b: Array in back:
			out[b[1]] = b[2]
		return out
	var tg := _Targeted.new(arrays, full >= HUGE_TRIS)
	var cand: Array = back.duplicate()
	for f: Array in tg.levels(full, int(back[back.size() - 1][0])):
		cand.append([f[0], _error_at(back, full, f[0]), f[1], true])
	cand.sort_custom(func(a, b): return a[0] > b[0])
	var keep: Array = []
	var last_n := full
	var last_e := 0.0
	var cap := MAX_LEVELS if full < HUGE_TRIS else MAX_LEVELS_HUGE
	for c: Array in cand:
		var n: int = c[0]
		var e: float = c[1]
		if n > last_n * (1.0 - FINE_MIN) or e <= last_e * 1.0001:
			continue
		keep.append(c)
		last_n = n
		last_e = e
	# (index memory and levels: the chain's indices at most BUDGET times the full mesh's,
	# at most `cap` levels - targeted levels dropped where the steps round them are
	# smallest, until it fits; the backbone always kept)
	var budget := full * (BUDGET_HUGE if full >= BIG_TRIS else BUDGET)
	var total := 0
	for c: Array in keep:
		total += int(c[0])
	while total > budget or keep.size() > cap:
		var bi := -1
		var bg := INF
		for i in keep.size():   # (the targeted level whose going leaves the smallest gap)
			if keep[i].size() <= 3:
				continue
			var up := float(full) if i == 0 else float(keep[i - 1][0])
			var dn := float(keep[i + 1][0]) if i + 1 < keep.size() else 1.0
			if up / dn < bg:
				bg = up / dn
				bi = i
		if bi < 0:
			break
		total -= int(keep[bi][0])
		keep.remove_at(bi)
	var out := {}
	for c: Array in keep:
		out[c[1]] = tg.indices(c[2]) if c.size() > 3 else c[2]
	return out


## lods(), once per distinct mesh: kept on disk beside the morphing chains (LodMorph: its files, checked and tidied the
## same way) - 25 s of the workers' time in a new game's first half minute, the same meshes in every game.
static func _kept(arrays: Array, fmt: int) -> Dictionary:
	var ix = arrays[Mesh.ARRAY_INDEX]
	if ix == null or (ix as PackedInt32Array).size() < MIN_TRIS * 3:
		return {}
	var path := LodMorph.CACHE_DIR.path_join("k" + _key(arrays, fmt) + ".bin")
	if FileAccess.file_exists(path):
		LodMorph.CJ.touch(path)
		var v: Variant = LodMorph._read(path)
		if v is Dictionary and (v as Dictionary).has("k"):
			return v["k"]
		DirAccess.remove_absolute(path)   # (not whole: made again)
	var r := lods(arrays, fmt)
	DirAccess.make_dir_recursive_absolute(LodMorph.CACHE_DIR)
	LodMorph._write(path, {"k": r})
	return r


## All of `arrays` a chain is made from (every array: the engine's own levels look at each) and this kit's settings.
static func _key(arrays: Array, fmt: int) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	h.update(str([1, fmt, MERGE_ANGLE, SPLIT_ANGLE, MIN_TRIS, FINE, STEP, FINE_MIN, MIN_FLOOR, MAX_LEVELS, HUGE_TRIS, MAX_LEVELS_HUGE, STEP_HUGE,
		BIG_TRIS, BUDGET, BUDGET_HUGE, Engine.get_version_info()["hex"]]).to_utf8_buffer())   # (the first number: this code's own version)
	for a in arrays:
		var b := var_to_bytes(a)
		h.update(b)
	return h.finish().hex_encode()


## The backbone's error at `n` triangles: its curve, log error over log triangles
## (from 0 at the full mesh, as error ~ the first level's at its count; past the
## coarsest, along its last slope).
static func _error_at(back: Array, full: int, n: int) -> float:
	var pts: Array = [[float(full), float(back[0][1]) * 0.25]]
	for b: Array in back:
		pts.append([float(b[0]), float(b[1])])
	for i in range(pts.size() - 1):
		var a: Array = pts[i]
		var b: Array = pts[i + 1]
		if n <= a[0] and n >= b[0]:
			var t := log(a[0] / maxf(n, 1.0)) / maxf(log(a[0] / b[0]), 1e-6)
			return exp(lerpf(log(a[1]), log(b[1]), t))
	var l: Array = pts[pts.size() - 1]
	return float(l[1]) * pow(float(l[0]) / maxf(n, 1.0), 0.75)


## Levels aimed at triangle counts STEP apart: SurfaceTool.generate_lod (meshoptimizer)
## on the mesh welded by position - levels() their counts and welded indices (cheap:
## stops where it no longer simplifies), indices() one kept level's in the original
## vertices: each corner the original vertex there whose normal faces the triangle best.
class _Targeted:
	extends RefCounted
	var wv := PackedVector3Array()
	var members: Array = []   # welded -> its original vertices
	var ns: PackedVector3Array
	var st := SurfaceTool.new()
	var step := STEP
	var nat: RefCounted = null   # (ways.cpp's weld, facing: _init's and indices()')
	var _from := PackedInt32Array()
	var _of := PackedInt32Array()

	## (`fast` false: the scripts' own way - the tests')
	func _init(arrays: Array, huge: bool, fast := true) -> void:
		step = STEP_HUGE if huge else STEP
		nat = LodMorph.NATIVE.make(&"AtrWays") if fast else null
		var vs: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if arrays[Mesh.ARRAY_NORMAL] != null:
			ns = arrays[Mesh.ARRAY_NORMAL]
		var ix: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		for p in vs:
			lo = lo.min(p)
			hi = hi.max(p)
		var q := maxf((hi - lo).length() * 1e-5, 1e-6)
		if nat != null:
			var w: Array = nat.weld(vs, ix, q)
			wv = w[0]
			_from = w[2]
			_of = w[3]
			_simple(w[1])
			return
		var key_of := {}
		var weld := PackedInt32Array()
		weld.resize(vs.size())
		for i in vs.size():
			var k := vs[i].snapped(Vector3.ONE * q)
			var w: int = key_of.get(k, -1)
			if w < 0:
				w = wv.size()
				key_of[k] = w
				wv.append(vs[i])
				members.append([])
			weld[i] = w
			(members[w] as Array).append(i)
		var wi := PackedInt32Array()
		wi.resize(ix.size())
		for i in ix.size():
			wi[i] = weld[ix[i]]
		_simple(wi)

	func _simple(wi: PackedInt32Array) -> void:
		var pa := []
		pa.resize(Mesh.ARRAY_MAX)
		pa[Mesh.ARRAY_VERTEX] = wv
		pa[Mesh.ARRAY_INDEX] = wi
		st.create_from_arrays(pa)

	func levels(full: int, floor_n: int) -> Array:
		var out: Array = []
		var target := full
		var last := full
		while true:
			target = int(target * (1.0 - step))
			if target < maxi(floor_n, MIN_FLOOR):
				break
			var li: PackedInt32Array = st.generate_lod(1e9, target * 3)
			var n := li.size() / 3
			if n > last * (1.0 - step * 0.5):
				break   # (stalled: its borders hold)
			last = n
			out.append([n, li])
		return out

	func indices(li: PackedInt32Array) -> PackedInt32Array:
		if nat != null:
			return nat.facing(li, wv, _from, _of, ns)
		var oi := PackedInt32Array()
		oi.resize(li.size())
		for t in range(0, li.size(), 3):
			var a := wv[li[t]]
			var fn := (wv[li[t + 2]] - a).cross(wv[li[t + 1]] - a)
			for c in 3:
				var m: Array = members[li[t + c]]
				var best: int = m[0]
				if m.size() > 1 and not ns.is_empty():
					var bd := -INF
					for o: int in m:
						var d := ns[o].dot(fn)
						if d > bd:
							bd = d
							best = o
				oi[t + c] = best
		return oi


## The coarsest level's triangles in a chain (or `full` without one).
static func coarsest(chain: Dictionary, full: int) -> int:
	var n := full
	for k in chain:
		n = mini(n, (chain[k] as PackedInt32Array).size() / 3)
	return n


## (Main thread) Give `mesh` its chain: `surfaces` - the arrays each of its surfaces
## was made from (in order) - simplified on a worker, then the surfaces swapped for
## ones with the chain (materials kept) by pump(), a few a frame. Once per mesh.
## `on`: the one node showing it, when it's the only one - then a mesh of its own is made whole on the worker, levels and
## all, and put on the node in its place (a station's 480 000 corners swapped on the main thread were a 30 ms frame).
static func later(mesh: ArrayMesh, surfaces: Array, fmt := 0, morph := false, on: MeshInstance3D = null) -> void:
	if mesh == null or surfaces.is_empty():
		return
	var id := mesh.get_instance_id()
	_lock.lock()
	if _done.has(id):
		_lock.unlock()
		return
	_done[id] = true
	var job := [-1, weakref(mesh), surfaces, [], fmt, morph]
	if on != null:
		job.append(weakref(on))   # (6: its node; 7: the mesh made for it)
		job.append(null)
	if not morph:
		job[0] = WorkerThreadPool.add_task(_work.bind(job), false, "lod chain")
	_jobs.append(job)   # (a morphing one started by pump(), MORPH_TASKS at a time: a town's arrival not every core busy)
	_lock.unlock()


## (Any thread) The arrays `mesh`'s surface `s` was made from, while its chain's still being made ([] after): asking the
## mesh itself on a worker reads it back from the graphics card - the whole game waits for that.
static func source(mesh: Mesh, s := 0) -> Array:
	_lock.lock()
	for job: Array in _jobs:
		if (job[1] as WeakRef).get_ref() == mesh:
			var got: Array = job[2][s] if s < (job[2] as Array).size() else []
			_lock.unlock()
			return got
	_lock.unlock()
	return []


static func _work(job: Array) -> void:
	var out: Array = job[3]
	for arr: Array in job[2]:
		if _quitting:
			return   # (leaving: a task waited for before it began runs on the waiting thread - nothing to do)
		out.append(LodMorph.cached(arr, _stop) if job[5] else _kept(arr, int(job[4])))
	if job.size() > 7 and not _quitting and not _stop[0]:
		var m := ArrayMesh.new()
		for s: int in out.size():
			_surface(m, job[2][s], out[s], int(job[4]), out.any(func(c: Dictionary) -> bool: return c.has("custom2")))
		job[7] = m


## One surface with its chain added to `m` (any thread). `morph`: with LodMorph's slides, zero where it has none.
static func _surface(m: ArrayMesh, arr: Array, c: Dictionary, fmt: int, morph: bool) -> void:
	if morph:   # (LodMorph's: its slides in CUSTOM2 / CUSTOM3)
		arr = LodMorph.with_slides(arr, c)
		c = c.get("lods", {})
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], c, fmt | (LodMorph.FMT if morph else 0))


## Jobs let go whose mesh is gone (the world it stood in left): not begun - nothing to make; made - nothing to give it to.
## Their meshes' arrays stayed for good otherwise: 280 MB back at the title after one game. One at work is left for the
## next look. (ProcArt, twice a second at the title, where nothing pumps; pump, now and then in a game.)
static func sweep() -> void:
	if _jobs.is_empty():
		return
	var over: Array = []
	_lock.lock()
	for i in range(_jobs.size() - 1, -1, -1):
		var job: Array = _jobs[i]
		if (job[1] as WeakRef).get_ref() == null and (int(job[0]) < 0 or WorkerThreadPool.is_task_completed(job[0])):
			_jobs.remove_at(i)
			if int(job[0]) >= 0:
				over.append(job[0])
	_lock.unlock()
	for t: int in over:
		WorkerThreadPool.wait_for_task_completion(t)   # (done: collected)


static var _pumps := 0


## (Each frame) Chains made swapped in, within PUMP_US.
static func pump() -> void:
	if _jobs.is_empty():
		return
	var until := Time.get_ticks_usec() + PUMP_US
	_pumps += 1
	if _pumps % 300 == 0:
		sweep()
	if _pumps % 6 == 1:   # (the queue looked over whole - hundreds of jobs in a town: every sixth time)
		_lock.lock()
		var running := 0
		for job: Array in _jobs:
			if job[5] and int(job[0]) >= 0:
				running += 1
		for job: Array in _jobs:   # (the morphing chains waiting: started one at a time, never while the ground builds)
			if hold or running >= (1 if Jobs.loading else MORPH_TASKS):   # (under a loading screen the world itself comes first)
				break
			if job[5] and int(job[0]) < 0:
				job[0] = WorkerThreadPool.add_task(_work.bind(job), false, "lod morph")
				running += 1
		_lock.unlock()
	# (a long queue - a town, a harbour come in: PUMP_LOOKS of its jobs asked after a frame, the next ones the next)
	var i := _pump_at if _pump_at < _jobs.size() else 0
	var looks := PUMP_LOOKS
	while true:
		_lock.lock()
		if i >= _jobs.size() or looks <= 0:
			_pump_at = i if i < _jobs.size() else 0
			_lock.unlock()
			return
		looks -= 1
		var job: Array = _jobs[i]
		if int(job[0]) < 0 or not WorkerThreadPool.is_task_completed(job[0]):
			_lock.unlock()
			i += 1
			continue
		if Time.get_ticks_usec() > until:
			_lock.unlock()
			return
		if not swap_lock.try_lock():   # (a worker's reading a mesh: the next frame - never waited for here, it may need this thread)
			_lock.unlock()
			return
		_jobs.remove_at(i)
		_lock.unlock()
		WorkerThreadPool.wait_for_task_completion(job[0])
		var mesh: ArrayMesh = (job[1] as WeakRef).get_ref()
		if mesh != null and job.size() > 7:
			_hand_over(mesh, job)
		elif mesh != null:
			_swap(mesh, job[2], job[3], int(job[4]))
		swap_lock.unlock()


## The mesh made whole on the worker put on its node (its materials taken along).
static func _hand_over(mesh: ArrayMesh, job: Array) -> void:
	var on := (job[6] as WeakRef).get_ref() as MeshInstance3D
	var m: ArrayMesh = job[7]
	if on == null or m == null or on.mesh != mesh or m.get_surface_count() != mesh.get_surface_count():
		return
	for s in m.get_surface_count():
		m.surface_set_material(s, mesh.surface_get_material(s))
		m.surface_set_name(s, mesh.surface_get_name(s))
		var full: int = indices(m, s) / 3
		made += 1
		tris_in += full
		tris_low += coarsest((job[3][s] as Dictionary).get("lods", job[3][s]), full)
	_lock.lock()
	_done[m.get_instance_id()] = true
	_lock.unlock()
	on.mesh = m


static func _swap(mesh: ArrayMesh, surfaces: Array, chains: Array, fmt: int) -> void:
	if mesh.get_surface_count() != surfaces.size() or chains.size() != surfaces.size():
		return   # (changed meanwhile: left as it is)
	var any := false
	for c: Dictionary in chains:
		any = any or not c.is_empty()
	var morph := false
	for c: Dictionary in chains:
		morph = morph or c.has("custom2")
	if not any:
		return
	var mats: Array = []
	var names: Array = []
	for s in mesh.get_surface_count():
		mats.append(mesh.surface_get_material(s))
		names.append(mesh.surface_get_name(s))
	var bs := mesh.get_blend_shape_count()
	if bs > 0:
		return   # (blend shapes: kept as they are)
	mesh.clear_surfaces()
	for s in surfaces.size():
		var arr: Array = surfaces[s]
		var c: Dictionary = chains[s]
		var levels: Dictionary = c.get("lods", {}) if morph else c
		var full := (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if arr[Mesh.ARRAY_INDEX] != null else 0
		_surface(mesh, arr, c, fmt, morph)
		mesh.surface_set_material(s, mats[s])
		mesh.surface_set_name(s, names[s])
		made += 1
		tris_in += full
		tris_low += coarsest(levels, full)


## A SurfaceTool's mesh (indexed), given its chain as later() does.
static func commit(st: SurfaceTool) -> ArrayMesh:
	st.index()
	var arr := st.commit_to_arrays()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	later(m, [arr])
	return m


## Wait for every chain under way (leaving the game: no task left in the pool).
static func finish_tasks() -> void:
	_quitting = true
	_stop[0] = true
	_lock.lock()
	var jobs := _jobs.duplicate()
	_jobs.clear()
	_lock.unlock()
	for job: Array in jobs:
		if int(job[0]) >= 0:   # (one never started: nothing to wait for)
			WorkerThreadPool.wait_for_task_completion(job[0])
	_quitting = false
	_stop[0] = false


## Chains still being made.
static func pending() -> int:
	return _jobs.size()


## A thing `size_m` across stops drawing REACH_PER_M of its sizes away - a pixel or
## two on screen by then: small things go first, big ones are seen far.
## `at_least` / `at_most` bound it (m).
static func reach(gi: GeometryInstance3D, size_m: float, at_least := 60.0, at_most := 40000.0) -> void:
	if gi == null:
		return
	gi.visibility_range_end = clampf(size_m * REACH_PER_M, at_least, at_most)


## A surface's primitive type for any Mesh: only ArrayMesh answers surface_get_primitive_type() - a
## PrimitiveMesh (box, sphere, ...) has no such call and its arrays are triangles (a PointMesh's points).
static func prim(m: Mesh, s: int) -> int:
	if m is ArrayMesh:
		return (m as ArrayMesh).surface_get_primitive_type(s)
	return Mesh.PRIMITIVE_POINTS if m is PointMesh else Mesh.PRIMITIVE_TRIANGLES


## A surface's vertex count for any Mesh (a PrimitiveMesh has no surface_get_array_len(): its arrays counted).
static func verts(m: Mesh, s: int) -> int:
	if m is ArrayMesh:
		return (m as ArrayMesh).surface_get_array_len(s)
	var a := m.surface_get_arrays(s)
	return (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() if a.size() > 0 and a[Mesh.ARRAY_VERTEX] != null else 0


## A surface's index count for any Mesh (0: not indexed).
static func indices(m: Mesh, s: int) -> int:
	if m is ArrayMesh:
		return (m as ArrayMesh).surface_get_array_index_len(s)
	var a := m.surface_get_arrays(s)
	return (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if a.size() > 0 and a[Mesh.ARRAY_INDEX] != null else 0


## A surface's triangles for any Mesh.
static func tris(m: Mesh, s: int) -> int:
	var ix := indices(m, s)
	return (ix if ix > 0 else verts(m, s)) / 3


## A surface's format for any Mesh (a primitive's: what its arrays have).
static func fmt(m: Mesh, s: int) -> int:
	if m is ArrayMesh:
		return (m as ArrayMesh).surface_get_format(s)
	return 0   # (a primitive: no bones, no blend shapes - nothing a format test here asks about)
