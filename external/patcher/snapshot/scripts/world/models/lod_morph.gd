class_name LodMorph
extends RefCounted
## Levels of detail that morph (the big things: stations, ships, towns, bridges,
## space monsters - LodKit.later(..., true)): one simplifier of our own that
## records how each level comes from the last, so the shader can slide each
## vertex that goes onto the one it joins while the camera backs off - no step
## at any switch, and fine steps all the way down to a few dozen triangles
## (boxy assemblies too: their borders and seams simplified like the rest).
##
## The simplifier: the mesh welded by position (a box's faces one surface), each
## vertex's quadric (the planes of its faces - unweighted: the error the root of the
## squared distances to them summed, never under the furthest one's, so a parapet
## by a great roof is as dear as it looks; an open edge its own plane - borders keep
## their line but go too), then vertices joined onto a
## neighbour one at a time, cheapest first (half-edge collapses: no new places),
## none that would turn a face over. Every STEP fewer triangles: a level - its
## triangles (the originals, their corners followed onto where they joined) and
## its error (the largest so far, RMS distance: m). Each original vertex: the level
## it goes at (d), the vertex it joins there, followed while those go at the same
## level (its offset to it: CUSTOM2.xyz), the errors of levels d - 1 and d (it
## slides between them: CUSTOM2.w, CUSTOM3.x) and its normal there (CUSTOM3.yz,
## octahedral). The engine still picks the level (from the errors, as for every
## mesh - Viewport.mesh_lod_threshold); lod_morph.gdshaderinc works out the same
## number (LodDriver) and slides the vertices of the level being left - so the
## level it switches to is already on screen when it does.

const STEP := 0.15            # each level this share fewer triangles than the last
const STEP_HUGE := 0.2        # (meshes over HUGE triangles: fewer levels - their index memory, under
const HUGE := 20000           # 4 x the full mesh's; under 6 x for the rest - LodKit's budgets)
const MIN_TRIS := 64          # (smaller meshes: no chain)
const FLOOR := 24             # no level under this many triangles
const FLOOR_SHARE := 0.006    # (nor under this share of the full mesh)
const MAX_LEVELS := 26
const BORDER_W := 1.0         # an open edge's plane weight (a face's is 1)
const SEAM_COST := 4.0        # (a seam between colours - a building's slots - joined onto plain wall: this much dearer)
const NATIVE := preload("res://scripts/core/native.gd")
const FLIP := 0.2             # (a face's normal may turn at most to this cosine)
const SLACK := 1.25           # (a join dearer than when it was queued still taken if within this of the cheapest: fewer looks again)
const NEVER := 65000.0        # (a vertex that never goes: no slide)
const FMT := (Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT)


## (Worker) The morphing chain of one surface: {"lods": {error: indices} (as
## add_surface_from_arrays takes them), "custom2", "custom3": PackedByteArray
## (half floats), "keys": the levels' errors, "tris": their triangles; "index"
## when it had none - with_slides()} - {} when too small. `stop` [true]: given up ({}).
static func chain(arrays: Array, stop: Array = []) -> Dictionary:
	var ix = arrays[Mesh.ARRAY_INDEX]
	var made := false
	if ix == null:   # (not indexed: each vertex its own corner - "index" in the result, for the mesh)
		var n := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		if n < MIN_TRIS * 3:
			return {}
		var own := PackedInt32Array()
		own.resize(n)
		for i in n:
			own[i] = i
		arrays = arrays.duplicate()
		arrays[Mesh.ARRAY_INDEX] = own
		made = true
	elif (ix as PackedInt32Array).size() < MIN_TRIS * 3:
		return {}
	var r := _native(arrays, stop)
	if r.is_empty():
		var s := _Simplifier.new(arrays)
		if not s.run(stop):
			return {}
		r = s.result()
	elif r.has("none"):
		return {}
	if made:
		r["index"] = arrays[Mesh.ARRAY_INDEX]
	return r


## _Simplifier's work done by the native library (native/src/simplify.cpp: the same steps, the same result) - {}: no
## library here; {"none"}: nothing to join, or stopped.
static func _native(arrays: Array, stop: Array) -> Dictionary:
	var nat: RefCounted = NATIVE.make(&"AtrSimplify")
	if nat == null:
		return {}
	var ns = arrays[Mesh.ARRAY_NORMAL]
	var cs = arrays[Mesh.ARRAY_COLOR]
	var ix: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var full := ix.size() / 3
	var o: Array = nat.chain([arrays[Mesh.ARRAY_VERTEX], ns if ns != null else PackedVector3Array(), cs if cs != null else PackedColorArray(), ix,
		PackedFloat64Array([STEP_HUGE if full >= HUGE else STEP, maxi(FLOOR, int(full * FLOOR_SHARE)), MAX_LEVELS, SEAM_COST, BORDER_W, FLIP, SLACK, NEVER]), stop])
	if o.is_empty():
		return {"none": true}
	var keys: PackedFloat32Array = o[0]
	var lods := {}
	for k in keys.size():
		lods[keys[k]] = o[7 + k]
	return {"lods": lods, "custom2": o[2], "custom3": o[3], "keys": keys, "tris": o[1], "slide": o[4], "dies": o[5], "weld": o[6]}


const CACHE_FORMAT := 1       # (the cache's files: a new number when the chain's make-up changes)
const CACHE_DIR := "user://cache/lod"
const CJ := preload("res://scripts/core/cache_janitor.gd")   # (the caches' janitor: what's read stamped, kept)
const CACHE_MEM := 64 * 1048576   # bytes of chains kept in memory (the oldest dropped)
static var _mem := {}            # key -> chain (without its test-only parts)
static var _mem_order: Array = []
static var _mem_bytes := 0
static var _mem_lock := Mutex.new()
static var hits := 0             # (tests, the HUD's debug line: chains found, made)
static var made := 0


## (Worker) chain(), once per distinct mesh: kept in memory and on disk (CACHE_DIR,
## one file a mesh, by a hash of its arrays and the simplifier's settings) - a town's
## blocks, a station, a ship's hull simplified the first time they're ever built.
static func cached(arrays: Array, stop: Array = []) -> Dictionary:
	var key := cache_key(arrays)
	_mem_lock.lock()
	var have = _mem.get(key)
	_mem_lock.unlock()
	if have != null:
		hits += 1
		return have
	var path := CACHE_DIR.path_join(key + ".bin")
	if FileAccess.file_exists(path):
		CJ.touch(path)
		var v: Variant = _read(path)
		if v is Dictionary and int((v as Dictionary).get("v", -1)) == CACHE_FORMAT:
			var d: Dictionary = v
			d.erase("v")
			_remember(key, d)
			hits += 1
			return d
		DirAccess.remove_absolute(path)   # (not whole, or not ours: made again below)
	var r := chain(arrays, stop)
	if not stop.is_empty() and stop[0]:
		return r
	var keep := {}
	for k in ["lods", "custom2", "custom3", "keys", "tris", "index"]:
		if r.has(k):
			keep[k] = r[k]
	_remember(key, keep)
	made += 1
	DirAccess.make_dir_recursive_absolute(CACHE_DIR)
	var out := keep.duplicate()
	out["v"] = CACHE_FORMAT
	_write(path, out)
	return keep


const MAGIC := "LODC"


## A cache file: MAGIC, the payload's length and md5, the payload (var_to_bytes) - written to a temp file of this
## thread's own, then renamed into place: whole or not at all. (Two workers making the same mesh once wrote one shared
## temp file at the same time - their bytes mixed, a broken file kept, and reading it crashed the game at every start.)
static func _write(path: String, value: Variant) -> void:
	var bytes := var_to_bytes(value)
	var tmp := "%s.%d.tmp" % [path, OS.get_thread_caller_id()]
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_buffer(MAGIC.to_ascii_buffer())
	f.store_32(bytes.size())
	f.store_buffer(_md5(bytes))
	f.store_buffer(bytes)
	f.close()
	DirAccess.rename_absolute(tmp, path)


## A cache file's value - or null when it isn't whole and right (its length and checksum checked before it's decoded:
## a broken file is never handed to the decoder).
static func _read(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var n := f.get_length()
	if n < 24:
		return null
	if f.get_buffer(4).get_string_from_ascii() != MAGIC:   # (a file from before the checksums: its length checked, then read)
		f.seek(0)
		if n < 8 or f.get_32() != n - 4:
			return null
		f.seek(0)
		var old: Variant = f.get_var()
		f.close()
		return old
	var size := f.get_32()
	if size != n - 24:
		return null
	var sum := f.get_buffer(16)
	var bytes := f.get_buffer(size)
	f.close()
	if bytes.size() != size or _md5(bytes) != sum:
		return null
	return bytes_to_var(bytes)


static func _md5(b: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	h.update(b)
	return h.finish()


## A mesh's key in the cache: its arrays' bytes and the simplifier's settings, hashed.
static func cache_key(arrays: Array) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	h.update(("%d|%f|%f|%d|%d|%d|%f|%d|%f|%f|%f|%f" % [CACHE_FORMAT, STEP, STEP_HUGE, HUGE, MIN_TRIS, FLOOR, FLOOR_SHARE, MAX_LEVELS, BORDER_W, SEAM_COST, FLIP, SLACK]).to_utf8_buffer())
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_INDEX]:
		var a = arrays[k]
		if a == null:
			h.update(PackedByteArray([k]))
		elif a is PackedVector3Array:
			h.update((a as PackedVector3Array).to_byte_array())
		elif a is PackedColorArray:
			h.update((a as PackedColorArray).to_byte_array())
		elif a is PackedInt32Array:
			h.update((a as PackedInt32Array).to_byte_array())
	return h.finish().hex_encode()


static func _remember(key: String, d: Dictionary) -> void:
	var b := 0
	for k in d.get("lods", {}):
		b += (d["lods"][k] as PackedInt32Array).size() * 4
	b += (d.get("custom2", PackedByteArray()) as PackedByteArray).size() * 2
	_mem_lock.lock()
	if not _mem.has(key):
		_mem[key] = d
		_mem_order.append([key, b])
		_mem_bytes += b
		while _mem_bytes > CACHE_MEM and _mem_order.size() > 1:
			var old: Array = _mem_order.pop_front()
			_mem.erase(old[0])
			_mem_bytes -= int(old[1])
	_mem_lock.unlock()


## A surface's arrays with a chain's slides (CUSTOM2, CUSTOM3 - zero without one, and
## its index if it made one) - for add_surface_from_arrays with FMT and r["lods"].
static func with_slides(arrays: Array, r: Dictionary) -> Array:
	var a := arrays.duplicate()
	var nv := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var z := PackedByteArray()
	z.resize(nv * 8)
	a[Mesh.ARRAY_CUSTOM2] = r.get("custom2", z)
	a[Mesh.ARRAY_CUSTOM3] = r.get("custom3", z)
	if r.has("index"):
		a[Mesh.ARRAY_INDEX] = r["index"]
	return a


## The engine's pick (RenderingServer: the coarsest level whose error is under
## `s`): 0 the full mesh, k the k-th level of `keys` (ascending).
static func level_at(keys: PackedFloat32Array, s: float) -> int:
	var k := 0
	for i in keys.size():
		if keys[i] > s:
			break
		k = i + 1
	return k


## Where an original vertex is at selection value `s` - the shader's sums
## (lod_morph.gdshaderinc): its rest place slid towards its target over its band.
static func morph_at(rest: Vector3, c2: Vector4, c3: Vector4, s: float) -> Vector3:
	if c3.x <= c2.w:
		return rest
	return rest + Vector3(c2.x, c2.y, c2.z) * clampf((s - c2.w) / (c3.x - c2.w), 0.0, 1.0)


## CUSTOM2 / CUSTOM3 of vertex `i` as floats (from the half floats).
static func custom_of(r: Dictionary, i: int) -> Array:
	var c2: PackedByteArray = r["custom2"]
	var c3: PackedByteArray = r["custom3"]
	return [Vector4(c2.decode_half(i * 8), c2.decode_half(i * 8 + 2), c2.decode_half(i * 8 + 4), c2.decode_half(i * 8 + 6)),
		Vector4(c3.decode_half(i * 8), c3.decode_half(i * 8 + 2), c3.decode_half(i * 8 + 4), c3.decode_half(i * 8 + 6))]


static func _oct(n: Vector3) -> Vector2:
	var a := absf(n.x) + absf(n.y) + absf(n.z)
	if a < 1e-9:
		return Vector2.ZERO
	var p := Vector2(n.x, n.y) / a
	if n.z < 0.0:
		p = Vector2((1.0 - absf(p.y)) * signf(p.x), (1.0 - absf(p.x)) * signf(p.y))
	return p


class _Simplifier:
	extends RefCounted
	var vs: PackedVector3Array
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var ix: PackedInt32Array
	var full := 0
	var wv := PackedVector3Array()      # welded places
	var weld := PackedInt32Array()      # original -> welded
	var members: Array = []             # welded -> its originals
	var seam := PackedByteArray()       # welded: its originals of more than one colour
	var wt := PackedInt32Array()        # triangles' welded corners (changed as vertices join)
	var tdeath := PackedInt32Array()    # step a triangle went at (0: alive; -1 degenerate from the start)
	var vtris: Array = []               # welded -> its triangles (Arrays; dead ones skipped)
	var q := PackedFloat64Array()       # quadrics, 10 a vertex
	var qw := PackedFloat64Array()      # their weights (area)
	var vdeath := PackedInt32Array()    # step a welded vertex went at (0: never)
	var target := PackedInt32Array()    # the vertex it joined
	var levels: Array = []              # [step, triangles, error]
	var hc := PackedFloat64Array()      # (the heap: costs, vertices)
	var hu := PackedInt32Array()
	var inheap := PackedByteArray()
	var _cand := PackedInt32Array()     # (scratch: _best's - no new arrays a call)
	var _costs := PackedFloat64Array()
	var _errs := PackedFloat64Array()

	func _init(arrays: Array) -> void:
		vs = arrays[Mesh.ARRAY_VERTEX]
		if arrays[Mesh.ARRAY_NORMAL] != null:
			ns = arrays[Mesh.ARRAY_NORMAL]
		if arrays[Mesh.ARRAY_COLOR] != null:
			cs = arrays[Mesh.ARRAY_COLOR]
		ix = arrays[Mesh.ARRAY_INDEX]
		full = ix.size() / 3

	func run(stop: Array) -> bool:
		_weld()
		_quadrics()
		var live := 0
		for t in full:
			if tdeath[t] == 0:
				live += 1
		var step := STEP_HUGE if full >= HUGE else STEP
		var floor_n := maxi(FLOOR, int(full * FLOOR_SHARE))
		var next := int(live * (1.0 - step))
		var nw := wv.size()
		vdeath.resize(nw)
		target.resize(nw)
		target.fill(-1)
		inheap.resize(nw)
		for u in nw:
			var b := _best(u)
			if b[1] >= 0:
				_push(b[0], u)
		var s := 0
		var err := 0.0
		while hu.size() > 0 and live > floor_n:
			if s % 512 == 0 and not stop.is_empty() and stop[0]:
				return false
			var c := hc[0]
			var u := _pop()
			inheap[u] = 0
			if vdeath[u] != 0:
				continue
			var b := _best(u)
			var v: int = b[1]
			if v < 0:
				continue
			if hu.size() > 0 and float(b[0]) > hc[0] * SLACK + 1e-12 and float(b[0]) > c:
				_push(b[0], u)   # (dearer than when it was queued, and than the next: later)
				continue
			s += 1
			vdeath[u] = s
			target[u] = v
			var near := {}
			for t: int in vtris[u]:
				if tdeath[t] != 0:
					continue
				var a := wt[t * 3]
				var bb := wt[t * 3 + 1]
				var cc := wt[t * 3 + 2]
				if a == v or bb == v or cc == v:
					tdeath[t] = s
					live -= 1
				else:
					for k in 3:
						if wt[t * 3 + k] == u:
							wt[t * 3 + k] = v
					(vtris[v] as Array).append(t)
				near[a] = true
				near[bb] = true
				near[cc] = true
			for k in 10:
				q[v * 10 + k] += q[u * 10 + k]
			qw[v] += qw[u]
			if seam[u] != 0:
				seam[v] = 1
			err = maxf(err, sqrt(maxf(float(b[2]), 0.0)))
			for n: int in near:   # (its neighbours: looked at again - those out of the queue back in)
				if n != u and vdeath[n] == 0 and inheap[n] == 0:
					_push(err * err, n)
			if live <= next:
				levels.append([s, live, err])
				next = int(live * (1.0 - step))
				if levels.size() >= MAX_LEVELS:
					break
		return not levels.is_empty()

	func _weld() -> void:
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		for p in vs:
			lo = lo.min(p)
			hi = hi.max(p)
		var qs := maxf((hi - lo).length() * 1e-5, 1e-6)
		var key_of := {}
		weld.resize(vs.size())
		var col0: Array = []
		for i in vs.size():
			var k := vs[i].snapped(Vector3.ONE * qs)
			var w: int = key_of.get(k, -1)
			if w < 0:
				w = wv.size()
				key_of[k] = w
				wv.append(vs[i])
				members.append([])
				seam.append(0)
				col0.append(cs[i] if not cs.is_empty() else Color())
			elif not cs.is_empty() and not cs[i].is_equal_approx(col0[w]):
				seam[w] = 1
			weld[i] = w
			(members[w] as Array).append(i)
		wt.resize(ix.size())
		tdeath.resize(full)
		vtris.resize(wv.size())
		for w in wv.size():
			vtris[w] = []
		for t in full:
			var a := weld[ix[t * 3]]
			var b := weld[ix[t * 3 + 1]]
			var c := weld[ix[t * 3 + 2]]
			wt[t * 3] = a
			wt[t * 3 + 1] = b
			wt[t * 3 + 2] = c
			if a == b or b == c or a == c:
				tdeath[t] = -1
				continue
			(vtris[a] as Array).append(t)
			(vtris[b] as Array).append(t)
			(vtris[c] as Array).append(t)

	func _quadrics() -> void:
		q.resize(wv.size() * 10)
		qw.resize(wv.size())
		var edges := {}   # (an edge (lo x 2^32 + hi) -> its one face (t x 4 + which edge), -1 when shared)
		var nw := wv.size()
		for t in full:
			if tdeath[t] != 0:
				continue
			var a := wt[t * 3]
			var b := wt[t * 3 + 1]
			var c := wt[t * 3 + 2]
			var n := (wv[b] - wv[a]).cross(wv[c] - wv[a])
			var l := n.length()
			if l < 1e-12:
				continue
			n /= l
			var d := -n.dot(wv[a])
			_add(a, n, d, 1.0)   # (each face's plane once a corner, unweighted: the error a distance - never under the furthest plane's)
			_add(b, n, d, 1.0)
			_add(c, n, d, 1.0)
			for k in 3:
				var e0 := wt[t * 3 + k]
				var e1 := wt[t * 3 + (k + 1) % 3]
				var key := mini(e0, e1) * nw + maxi(e0, e1)
				edges[key] = t * 4 + k if not edges.has(key) else -1   # (two faces or more: not a border)
		for key: int in edges:
			var code: int = edges[key]
			if code < 0:
				continue
			var t := code >> 2
			var k := code & 3
			var ia := wt[t * 3 + k]
			var ib := wt[t * 3 + (k + 1) % 3]
			var pa := wv[ia]
			var dd := wv[ib] - pa
			var fn := dd.cross(wv[wt[t * 3 + (k + 2) % 3]] - pa)
			var bn := dd.cross(fn)
			if bn.length() < 1e-12:
				continue
			bn = bn.normalized()
			_add(ia, bn, -bn.dot(pa), BORDER_W)
			_add(ib, bn, -bn.dot(pa), BORDER_W)

	func _add(w: int, n: Vector3, d: float, a: float) -> void:
		var o := w * 10
		q[o] += a * n.x * n.x
		q[o + 1] += a * n.x * n.y
		q[o + 2] += a * n.x * n.z
		q[o + 3] += a * n.x * d
		q[o + 4] += a * n.y * n.y
		q[o + 5] += a * n.y * n.z
		q[o + 6] += a * n.y * d
		q[o + 7] += a * n.z * n.z
		q[o + 8] += a * n.z * d
		q[o + 9] += a * d * d
		qw[w] += a

	## u's cheapest join: [cost (weighted), the vertex, its error squared (m^2)] (-1: none).
	func _best(u: int) -> Array:
		var p := wv[u]
		var mine: Array = vtris[u]
		var dead := 0
		for t: int in mine:
			if tdeath[t] != 0:
				dead += 1
		if dead != 0:   # (its live faces only - its list kept to them: a vertex that took many joins stays cheap)
			var live: Array = []
			for t: int in mine:
				if tdeath[t] == 0:
					live.append(t)
			vtris[u] = live
			mine = live
		var cand := _cand
		cand.resize(0)
		for t: int in mine:
			var t3: int = t * 3
			for k in 3:
				var c := wt[t3 + k]
				if c != u and not cand.has(c):
					cand.append(c)
		var ou := u * 10
		var costs := _costs   # (each neighbour's cost first - cheap; the dearer flip check only for the cheapest)
		var errs := _errs
		costs.resize(cand.size())
		errs.resize(cand.size())
		for ci in cand.size():
			var v := cand[ci]
			var pv := wv[v]
			var ov := v * 10
			var x := pv.x
			var y := pv.y
			var z := pv.z
			var e := (q[ou] + q[ov]) * x * x + 2.0 * (q[ou + 1] + q[ov + 1]) * x * y + 2.0 * (q[ou + 2] + q[ov + 2]) * x * z \
				+ 2.0 * (q[ou + 3] + q[ov + 3]) * x + (q[ou + 4] + q[ov + 4]) * y * y + 2.0 * (q[ou + 5] + q[ov + 5]) * y * z \
				+ 2.0 * (q[ou + 6] + q[ov + 6]) * y + (q[ou + 7] + q[ov + 7]) * z * z + 2.0 * (q[ou + 8] + q[ov + 8]) * z + (q[ou + 9] + q[ov + 9])
			var e2 := maxf(e, 0.0)   # (the squared distances to its faces' planes, summed: m^2)
			errs[ci] = e2
			costs[ci] = e2 * (SEAM_COST if seam[u] != 0 and seam[v] == 0 else 1.0) + p.distance_squared_to(pv) * 1e-6
		while true:
			var bi := -1
			var best := INF
			for ci in cand.size():
				if costs[ci] < best:
					best = costs[ci]
					bi = ci
			if bi < 0:
				return [INF, -1, 0.0]
			var v := cand[bi]
			var pv := wv[v]
			var ok := true
			for t: int in mine:   # (no face turned over, nor squashed flat)
				var a := wt[t * 3]
				var b := wt[t * 3 + 1]
				var c := wt[t * 3 + 2]
				if a == v or b == v or c == v:
					continue
				var pa := wv[a]
				var pb := wv[b]
				var pc := wv[c]
				var n0 := (pb - pa).cross(pc - pa)
				if a == u:
					pa = pv
				elif b == u:
					pb = pv
				else:
					pc = pv
				var n1 := (pb - pa).cross(pc - pa)
				var l0 := n0.length()
				var l1 := n1.length()
				if l0 > 1e-12 and (l1 < l0 * 1e-3 or n0.dot(n1) < FLIP * l0 * l1):
					ok = false
					break
			if ok:
				return [best, v, errs[bi]]
			costs[bi] = INF   # (that one turns a face over: the next cheapest)
		return [INF, -1, 0.0]

	func _push(c: float, u: int) -> void:
		hc.append(c)
		hu.append(u)
		inheap[u] = 1
		var i := hc.size() - 1
		while i > 0:
			var pi := (i - 1) >> 1
			if hc[pi] <= hc[i]:
				break
			var tc := hc[pi]
			hc[pi] = hc[i]
			hc[i] = tc
			var tu := hu[pi]
			hu[pi] = hu[i]
			hu[i] = tu
			i = pi

	func _pop() -> int:
		var top := hu[0]
		var last := hc.size() - 1
		hc[0] = hc[last]
		hu[0] = hu[last]
		hc.resize(last)
		hu.resize(last)
		var i := 0
		var n := last
		while true:
			var l := i * 2 + 1
			if l >= n:
				break
			var m := l
			if l + 1 < n and hc[l + 1] < hc[l]:
				m = l + 1
			if hc[i] <= hc[m]:
				break
			var tc := hc[m]
			hc[m] = hc[i]
			hc[i] = tc
			var tu := hu[m]
			hu[m] = hu[i]
			hu[i] = tu
			i = m
		return top

	## The level a welded vertex goes at (1..levels; 0 never in them).
	func _dies_at(w: int, steps: PackedInt32Array) -> int:
		var sd := vdeath[w]
		if sd == 0:
			return 0
		for k in steps.size():
			if steps[k] >= sd:
				return k + 1
		return 0

	## The original vertex of welded `w` that best stands for original `o` (its colour, then its normal).
	func _member(w: int, o: int) -> int:
		var m: Array = members[w]
		var best: int = m[0]
		var bd := -INF
		for c: int in m:
			var d := 0.0
			if not ns.is_empty():
				d = ns[c].dot(ns[o])
			if not cs.is_empty() and cs[c].is_equal_approx(cs[o]):
				d += 4.0
			if d > bd:
				bd = d
				best = c
		return best

	func result() -> Dictionary:
		var steps := PackedInt32Array()
		var keys := PackedFloat32Array()
		var tris := PackedInt32Array()
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		for p in wv:
			lo = lo.min(p)
			hi = hi.max(p)
		var lastk := 0.0
		var least := maxf((hi - lo).length() * 1e-4, 1e-3)   # (flat faces joined cost nothing - their levels still a size: half floats hold it)
		# (each level's error the larger of its own and the last's x an even ratio - the first to
		# the last error in equal steps: a boxy model's errors come in clumps (flat faces free,
		# then a jump), drawn so its levels would come in clumps too, a few at once)
		var e0 := maxf(float(levels[0][2]), least)
		var e1 := maxf(float(levels[levels.size() - 1][2]), e0 * 1.03)
		var ratio := maxf(pow(e1 / e0, 1.0 / maxf(levels.size() - 1, 1)), 1.03)
		for l: Array in levels:
			steps.append(int(l[0]))
			lastk = maxf(maxf(float(l[2]), least), lastk * ratio)   # (rising, apart: the engine sorts by them; each band some width to slide over)
			keys.append(lastk)
			tris.append(int(l[1]))
		var nl := steps.size()
		var dl := PackedInt32Array()     # welded -> the level it goes at
		dl.resize(wv.size())
		for w in wv.size():
			dl[w] = _dies_at(w, steps)
		var nxt := PackedInt32Array()    # original -> the original it becomes when its welded vertex goes
		nxt.resize(vs.size())
		for o in vs.size():
			var w := weld[o]
			nxt[o] = _member(target[w], o) if dl[w] > 0 else o
		var lods := {}
		for k in nl:   # (each level: its live triangles, their corners followed on)
			var sk := steps[k]
			var li := PackedInt32Array()
			for t in full:
				var td := tdeath[t]
				if td != 0 and (td < 0 or td <= sk):
					continue
				for c in 3:
					var o := ix[t * 3 + c]
					while dl[weld[o]] > 0 and dl[weld[o]] <= k + 1:
						o = nxt[o]
					li.append(o)
			lods[keys[k]] = li
		var c2 := PackedByteArray()
		c2.resize(vs.size() * 8)
		var c3 := PackedByteArray()
		c3.resize(vs.size() * 8)
		var slide := PackedVector3Array()   # (the slides in full: tests - the half floats are the mesh's)
		slide.resize(vs.size())
		for o in vs.size():
			var d := dl[weld[o]]
			if d == 0:
				c2.encode_half(o * 8 + 6, NEVER)
				c3.encode_half(o * 8, NEVER)
				continue
			var m := o
			while dl[weld[m]] > 0 and dl[weld[m]] <= d:
				m = nxt[m]
			var off := vs[m] - vs[o]
			slide[o] = off
			c2.encode_half(o * 8, off.x)
			c2.encode_half(o * 8 + 2, off.y)
			c2.encode_half(o * 8 + 4, off.z)
			c2.encode_half(o * 8 + 6, keys[d - 2] * 1.003 if d >= 2 else 0.0)   # (a hair over the last level's: still till the engine draws that one)
			var on := LodMorph._oct(ns[m]) if not ns.is_empty() else Vector2.ZERO
			c3.encode_half(o * 8, keys[d - 1] * 0.997)   # (a hair under its level's error: fully joined when the engine switches, half floats or not)
			c3.encode_half(o * 8 + 2, on.x)
			c3.encode_half(o * 8 + 4, on.y)
		return {"lods": lods, "custom2": c2, "custom3": c3, "keys": keys, "tris": tris, "slide": slide, "dies": dl, "weld": weld}
