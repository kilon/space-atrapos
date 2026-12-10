extends RefCounted
## The mesh editor's boolean operations between two parts - union, difference
## (A minus B), intersection, and slice (A cut by B into two parts: what's inside
## B and what's outside) - by Godot's CSG (its manifold-based solver): the two
## meshes as CSGMesh3Ds under a CSGCombiner3D, baked into one mesh. The nodes
## never enter the scene tree, so it runs on a worker thread (roots made ready
## a frame ahead: prepare() / take()). Each surface keeps
## its material (the faces B cuts into A carry B's materials). Both meshes must be
## closed (every edge shared by two faces): an open one is refused, with the reason.
##   MeshBool.run(a_mesh, b_mesh, b_in_a, "difference") -> {meshes: [ArrayMesh], error: ""}

const Shapes := preload("res://scripts/editor/mesh/shapes.gd")
const OPS := ["union", "difference", "intersection", "slice"]
const LABEL := {"union": "Union", "difference": "Difference", "intersection": "Intersection", "slice": "Slice"}


## Why `mesh` can't take part in a boolean ("" - it can).
## `mesh` with its holes capped (a generated hull's opening under its canopy, a tube's open ends): each open rim that's
## a closed loop and roughly flat filled with a cap facing out - so a boolean can take it. The same mesh when it's closed
## already; null when a rim can't be capped (it isn't a loop, it isn't flat, its outline can't be filled).
static func closed(mesh: Mesh, weld := 1e-5) -> Mesh:
	if mesh == null or mesh.get_surface_count() == 0:
		return null
	var open := Shapes.open_edges(mesh, weld)
	if open == 0:
		return mesh
	if open < 0:
		return null
	var size := maxf(mesh.get_aabb().get_longest_axis_size(), 1e-6)
	var q := 1.0 / (size * weld)
	var ids := {}
	var pos := PackedVector3Array()
	var dir := {}   # Vector2i(a, b) -> true: each triangle's edges, in its winding
	for sf in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(sf)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx.resize(v.size())
			for k in v.size():
				idx[k] = k
		var wid := PackedInt32Array()
		wid.resize(v.size())
		for k in v.size():
			var key := Vector3i((v[k] * q).round())
			if not ids.has(key):
				ids[key] = ids.size()
				pos.append(v[k])
			wid[k] = ids[key]
		for k in range(0, idx.size() - 2, 3):
			var t := [wid[idx[k]], wid[idx[k + 1]], wid[idx[k + 2]]]
			if t[0] == t[1] or t[1] == t[2] or t[0] == t[2]:
				continue
			for e in 3:
				dir[Vector2i(t[e], t[(e + 1) % 3])] = true
	# The rim: edges with no triangle on their other side - followed from vertex to vertex into loops.
	var next := {}
	for e: Vector2i in dir:
		if not dir.has(Vector2i(e.y, e.x)):
			if next.has(e.x):
				return null   # (two rims through one vertex: not a simple hole)
			next[e.x] = e.y
	var caps := PackedVector3Array()
	var cap_n := PackedVector3Array()
	var seen := {}
	for start in next:
		if seen.has(start):
			continue
		var loop: Array = []
		var at: int = start
		while not seen.has(at):
			seen[at] = true
			loop.append(at)
			if not next.has(at):
				return null   # (a rim that doesn't close)
			at = next[at]
		if at != start or loop.size() < 3:
			return null
		var pts := PackedVector3Array()
		for i in loop:
			pts.append(pos[i])
		# Its plane (Newell's normal - the rim's winding, as the faces beside it have it), and flat enough.
		var n := Vector3.ZERO
		var c := Vector3.ZERO
		for k in pts.size():
			var p0 := pts[k]
			var p1 := pts[(k + 1) % pts.size()]
			n += Vector3((p0.y - p1.y) * (p0.z + p1.z), (p0.z - p1.z) * (p0.x + p1.x), (p0.x - p1.x) * (p0.y + p1.y))
			c += p0
		c /= pts.size()
		if n.length() < 1e-9:
			return null
		n = n.normalized()
		var ext := 0.0
		var off := 0.0
		for p in pts:
			ext = maxf(ext, (p - c).length())
			off = maxf(off, absf((p - c).dot(n)))
		if off > ext * 0.08:
			return null   # (not flat: no plain cap would fill it right)
		var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
		var w := n.cross(u)
		var flat := PackedVector2Array()
		for p in pts:
			flat.append(Vector2((p - c).dot(u), (p - c).dot(w)))
		var tri := Geometry2D.triangulate_polygon(flat)
		if tri.is_empty():
			return null
		for k in range(0, tri.size(), 3):
			var a := pts[tri[k]]
			var b := pts[tri[k + 1]]
			var d := pts[tri[k + 2]]
			# (facing out: wound against the rim - the faces beside it go along it, the cap back)
			if (b - a).cross(d - a).dot(n) > 0.0:
				var t2 := b
				b = d
				d = t2
			caps.append_array([a, b, d])
			var fn := (b - a).cross(d - a).normalized()
			cap_n.append_array([fn, fn, fn])
	var out := ArrayMesh.new()
	for sf in mesh.get_surface_count():
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(sf))
		if mesh.surface_get_material(sf):
			out.surface_set_material(sf, mesh.surface_get_material(sf))
	var ca := []
	ca.resize(Mesh.ARRAY_MAX)
	ca[Mesh.ARRAY_VERTEX] = caps
	ca[Mesh.ARRAY_NORMAL] = cap_n
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ca)
	if mesh.surface_get_material(0):
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(0))
	if Shapes.open_edges(out, weld) != 0:
		return null
	# (it must hold something: a flat sheet capped would be a solid of no thickness - no boolean means anything with it)
	var vol := _volume(out)
	if absf(vol) < size * size * size * 1e-4:
		return null
	# (nor hardly any: a curved sheet capped along its own outline - a decal - is a pillow thinner than its bend, the cap
	# crossing the sheet; the solver drops the parts turned inside out. Its mean thickness under the caps: a sheet's no
	# more than a hair of its size - thickened instead)
	var cap_area := 0.0
	for k in range(0, caps.size(), 3):
		cap_area += (caps[k + 1] - caps[k]).cross(caps[k + 2] - caps[k]).length() * 0.5
	if absf(vol) < cap_area * size * 0.02:
		return null
	return out


## `mesh` capped when it can be (closed()), else as it is - what a boolean takes.
static func capped(mesh: Mesh) -> Mesh:
	var c := closed(mesh)
	return c if c != null else mesh


static func problem(mesh: Mesh, who := "the part") -> String:
	if mesh == null or mesh.get_surface_count() == 0:
		return "%s has no mesh" % who
	for s in mesh.get_surface_count():
		if LodKit.prim(mesh, s) != Mesh.PRIMITIVE_TRIANGLES:
			return "%s isn't made of triangles" % who
	var open := Shapes.open_edges(mesh, 1e-5)
	if open > 0:
		return "%s isn't closed (%d open edge%s - a hole in its skin, or a flat sheet): a boolean needs a closed one" % [who, open, "" if open == 1 else "s"]
	return ""


## Roots for run() on a worker - made here, on the main thread, a frame ahead (`n`: one for
## each pass - slice needs 2). A CSG root queues a deferred rebuild on the main thread the
## first time it's changed; were that queued from the worker, the main thread would rebuild
## it while the worker does - a crash. So each root is changed here first (queued, dirty),
## parented hidden under a holder (so the queued rebuild finds it isn't a root and does
## nothing - and the holder's own rebuild skips it, a hidden child: it stays dirty); then
## take() a frame later frees the holders: dirty roots that queue nothing more.
static func prepare(n: int) -> Array:
	var out := []
	for i in n:
		var holder := CSGCombiner3D.new()
		var r := CSGCombiner3D.new()
		r.operation = CSGShape3D.OPERATION_INTERSECTION
		r.operation = CSGShape3D.OPERATION_UNION
		r.visible = false
		holder.add_child(r)
		out.append([holder, r])
	return out


## The roots prepare() made (call it a frame later - after the queued calls ran), the holders freed.
static func take(prepared: Array) -> Array:
	var roots := []
	for hr in prepared:
		var holder: Node = hr[0]
		holder.remove_child(hr[1])
		holder.free()
		roots.append(hr[1])
	return roots


## Roots for `n` passes made by whatever thread runs the solver - the game's recipes, on a worker with no main-thread
## step before it: prepare() here, then a call queued after its changes' and waited for (the main thread runs them in
## turn), then take(). On the main thread: [] (run() makes its own). null: the main thread didn't get to it in
## `wait_ms` (busy - waiting for this thread, say): no boolean now. Its holders are left then (a few nodes), not freed
## under the queued calls.
static func roots_here(n: int, wait_ms := 4000) -> Variant:
	if n <= 0 or OS.get_thread_caller_id() == OS.get_main_thread_id():
		return []
	var prepared := prepare(n)
	var done := Semaphore.new()
	(func(): done.post()).call_deferred()
	var t0 := Time.get_ticks_msec()
	while not done.try_wait():
		if Time.get_ticks_msec() - t0 > wait_ms:
			return null
		OS.delay_msec(1)
	return take(prepared)


## The boolean `op` of mesh `a` and mesh `b` (placed by `b_in_a` in a's space): the
## result's meshes in a's space (slice: [inside B, outside B]) - or an error. On a worker:
## pass `roots` (prepare() / take()); without them it runs on the main thread. `names`: what
## the two are called in an error ("Hull2 isn't ...").
## Either may be made of many pieces, some open (a generated hull: its skin, plates, fins - each
## its own sheet): each piece is made solid on its own (closed as it is, capped, or given a hair of
## thickness - pieces()); only the pieces the other one reaches go through the solver, the rest
## are kept exactly as they were (their colours, normals, every array).
static func run(a: Mesh, b: Mesh, b_in_a: Transform3D, op: String, roots := [], names := ["A", "B"], quick := false) -> Dictionary:
	var why := _basic(a, str(names[0]))
	if why == "":
		why = _basic(b, str(names[1]))
	if why == "" and not op in OPS:
		why = "no such operation: " + op
	var pa: Dictionary = pieces(a, str(names[0])) if why == "" else {}
	var pb: Dictionary = pieces(b, str(names[1])) if why == "" else {}
	if why == "":
		why = str(pa.get("error", ""))
	if why == "":
		why = str(pb.get("error", ""))
	if why != "":
		for r in roots:
			(r as Node).free()
		return {"meshes": [], "error": why}
	# which pieces of each the other really reaches - their surfaces crossing, or one inside the other - not only their
	# bounds: a piece the other doesn't touch never goes through the solver, it's kept exactly as it was (the solver's
	# rounding, a piece's caps, can't change what the cut doesn't reach)
	# (the pieces are shared - cached, maybe in use on another thread: what this run works out stays here)
	var a_ps: Array = pa["pieces"]
	var b_ps: Array = pb["pieces"]
	var a_on := []
	a_on.resize(a_ps.size())
	a_on.fill(false)
	var b_on := []
	b_on.resize(b_ps.size())
	b_on.fill(false)
	var b_boxes := []
	for e: Dictionary in b_ps:
		b_boxes.append((b_in_a * (e["aabb"] as AABB)).grow(_GROW))
	var b_faces := {}   # (B's pieces' triangles placed in A's space - those it comes to)
	for i in a_ps.size():
		var box_a: AABB = (a_ps[i]["aabb"] as AABB).grow(_GROW)
		for j in b_ps.size():
			if (a_on[i] and b_on[j]) or not box_a.intersects(b_boxes[j]):
				continue
			if not b_faces.has(j):
				b_faces[j] = _placed(b_ps[j]["faces"], b_in_a)
			if _touch(a_ps[i]["faces"], b_faces[j], box_a.intersection(b_boxes[j])):
				a_on[i] = true
				b_on[j] = true
	var a_hit := []
	var b_hit := []
	for i in a_ps.size():
		if a_on[i]:
			a_hit.append(a_ps[i])
	for j in b_ps.size():
		if b_on[j]:
			b_hit.append(b_ps[j])
	var outs := []
	var ops: Array = [op] if op != "slice" else ["intersection", "difference"]
	var err := ""
	var solved := not a_hit.is_empty() and not b_hit.is_empty()   # (else neither reaches the other: nothing to solve)
	for k in ops.size():
		var o: String = ops[k]
		var root: CSGCombiner3D = roots[k] if k < roots.size() else null
		var cut: ArrayMesh = null
		if solved:
			cut = _bake(a_hit, b_hit, b_in_a, o, root)
			if cut != null:
				# (the faces added to make the pieces solid aren't the parts' own: dropped where they're left - A's, and B's in a
				# union; B's caps in a difference or intersection are the cut's walls, kept)
				var drops := PackedVector3Array()
				var thin := 0.0   # (B's faces inside a thickened sheet: the cut through a plate that isn't there - dropped too)
				for e: Dictionary in a_hit:
					drops.append_array(e["extra"])
					thin = maxf(thin, float(e["thin"]))
				if o == "union":
					for e: Dictionary in b_hit:
						for x: Vector3 in (e["extra"] as PackedVector3Array):
							drops.append(b_in_a * x)
				if quick:
					_paint_quick(cut, a, a_hit, drops)
				else:
					_paint(cut, a, a_hit, drops, thin)
		elif root:
			root.free()
		# what the solver didn't touch, as it was: A's other pieces (kept by union and difference), B's
		# (union only - in A's space)
		var keep := ArrayMesh.new()
		var remap := {}
		if o != "intersection":
			_keep(keep, a, a_hit, not solved, Transform3D(), remap)
		if o == "union":
			_keep(keep, b, b_hit, not solved, b_in_a)
		var n_cut := cut.get_surface_count() if cut != null else 0
		var m := _join(cut, keep)
		if err != "":
			continue
		if m == null or m.get_surface_count() == 0:
			if op == "slice":
				err = "%s doesn't cut %s in two (nothing %s it)" % [names[1], names[0], "inside" if o == "intersection" else "outside"]
			else:
				err = "nothing is left (the parts don't overlap)" if o == "intersection" else "nothing is left"
			continue
		outs.append(m)
		if o != "union" or b_on.count(true) == b_ps.size():   # (B's kept pieces would be in B's space: not passed on)
			var kept := []
			for i in a_ps.size():
				if o != "intersection" and not (solved and a_on[i]):
					kept.append(a_ps[i])
			_pass_on(m, n_cut, kept, remap, str(names[0]))
	for k in range(ops.size(), roots.size()):
		(roots[k] as Node).free()
	if err != "":
		return {"meshes": [], "error": err}
	return {"meshes": outs, "error": ""}


## Many closed meshes folded together in one solver pass (ECurve layers' object states - ec_bool.gd): every mesh a
## CSGMesh3D under one CSGCombiner3D, in order, each with its `ops` entry ("union" / "difference" / "intersection";
## the first one's is ignored - it's what the rest act on), placed by `xfs` when given. So positives first, then the
## negatives: (P1 u P2 ...) - N1 - N2. Each surface keeps its material (the faces a negative cuts carry the
## negative's). `closed_known`: the caller checked every mesh is closed (an ECurve cage is checked by its edges) - else
## each is checked here and an open one refused. On a worker pass `roots` (one: prepare() / take(), or roots_here()).
## {mesh: ArrayMesh (the solver's triangles; null when nothing's left), error}.
static func run_many(meshes: Array, ops: Array, roots := [], xfs := [], closed_known := false) -> Dictionary:
	var root: CSGCombiner3D = roots[0] if roots.size() > 0 else null
	var why := ""
	if meshes.is_empty():
		why = "nothing to combine"
	for i in meshes.size():
		if why != "":
			break
		why = _basic(meshes[i], "operand %d" % i)
		if why == "" and not closed_known:
			var open := Shapes.open_edges(meshes[i], 1e-5)
			if open != 0:
				why = "operand %d isn't closed: a boolean needs a closed one" % i
		var op := str(ops[i]) if i < ops.size() else "union"
		if why == "" and not op in ["union", "difference", "intersection"]:
			why = "no such operation: " + op
	if why != "":
		for r in roots:
			(r as Node).free()
		return {"mesh": null, "error": why}
	if root == null:
		root = CSGCombiner3D.new()
	for k in range(1, roots.size()):
		(roots[k] as Node).free()
	# (children parented before they're changed: their changes go to the root - dirty already)
	for i in meshes.size():
		var pm := CSGMesh3D.new()
		root.add_child(pm)
		if i > 0:
			pm.operation = {"union": CSGShape3D.OPERATION_UNION, "difference": CSGShape3D.OPERATION_SUBTRACTION,
				"intersection": CSGShape3D.OPERATION_INTERSECTION}[str(ops[i]) if i < ops.size() else "union"]
		if i < xfs.size():
			pm.transform = xfs[i]
		pm.mesh = meshes[i]
	root.call("_update_shape")   # (out of the tree: built now, not deferred)
	var baked := root.bake_static_mesh()
	root.free()
	if baked == null or baked.get_surface_count() == 0:
		return {"mesh": null, "error": ""}
	return {"mesh": baked, "error": ""}


const _GROW := 1e-4
## The format bits of the four custom channels (kept surfaces carry theirs).
const _CUSTOMS := (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) \
	| (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT) | (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT)
const SMOOTH_DEG := 35.0   # (the cut's walls shaded as ECurve objects are: auto smooth to this angle - CurveTools.auto_smooth)


## What stops `mesh` taking part at all ("" - nothing): no mesh, or not triangles.
static func _basic(mesh: Mesh, who: String) -> String:
	if mesh == null or mesh.get_surface_count() == 0:
		return "%s has no mesh" % who
	for s in mesh.get_surface_count():
		if LodKit.prim(mesh, s) != Mesh.PRIMITIVE_TRIANGLES:
			return "%s isn't made of triangles" % who
	return ""


## `mesh` as pieces the solver can take: {pieces: [{tris ({surface: its triangles' numbers in it}), solid (a closed
## ArrayMesh - a surface for each surface it's on, with that one's material), aabb, how ("closed" / "capped" /
## "thickened"), extra (the faces added to make it solid - caps, a plate's back and rims: 3 corners a triangle), thin (a
## thickened one's thickness, else 0)}], error}. A piece: triangles joined across edges two triangles share - whatever surface each is on (a
## boolean's own result: the skin in one, the cut's walls in the other); a third or fourth on an edge - pieces
## touching - parts them. A closed one is used as it is; an open one capped where its holes are flat (closed()), else
## thickened a hair - a sheet becomes a thin plate (_thicken()); one that's neither (a tangle) is the error.
static func pieces(mesh: Mesh, who := "the part") -> Dictionary:
	var key := _cache_key(mesh, who)
	_cache_lock.lock()
	var hit: Variant = _cache.get(key)
	_cache_lock.unlock()
	if hit != null and hit[1] != null:
		return hit[1]
	if hit != null:   # (a boolean's result: its pieces from what it knew - see _pass_on)
		var known := _from_known(hit[0], hit[2])
		_cache_lock.lock()
		_cache[key] = [hit[0], known]
		_cache_lock.unlock()
		return known
	var made := _pieces_made(mesh, who)
	_cache_lock.lock()
	_cache[key] = [mesh, made]   # (the mesh held: its id isn't reused while it's a key)
	while _cache.size() > CACHE_N:
		_cache.erase(_cache.keys()[0])
	_cache_lock.unlock()
	return made


## The pieces worked out lately, by what they were worked out from (_cache_key) -> [mesh, pieces]: a cutter dragged
## round, its part and itself unchanged, needn't be split again each time (most of a boolean's time on a big hull).
static var _cache := {}
static var _cache_lock := Mutex.new()
const CACHE_N := 16


## A boolean's result `m` (its first `n_cut` surfaces the solver's, then the kept ones) told to the cache as pieces it can
## give without splitting `m` again (a stack's next boolean asks for them): `kept` - the pieces of A it didn't touch, as
## they were, their triangles renumbered by `remap` (_keep's: surface -> [its kept surface, each triangle's number there]) -
## and the solver's part split when asked (_from_known). A big hull cut twice: the second cut needn't split it all again.
static func _pass_on(m: ArrayMesh, n_cut: int, kept: Array, remap: Dictionary, who: String) -> void:
	var moved := []
	for e: Dictionary in kept:
		var tris := {}
		for sf: int in e["tris"]:
			var r: Array = remap.get(sf, [])
			if r.is_empty():
				return   # (a kept piece not in the kept surfaces: something else happened - left to pieces())
			var at: PackedInt32Array = r[1]
			var nt := PackedInt32Array()
			for t in (e["tris"][sf] as PackedInt32Array):
				nt.append(at[t])
			tris[n_cut + int(r[0])] = nt
		var c := e.duplicate()   # (the rest - solid, faces, bounds - as it was: the same triangles, the same place)
		c["tris"] = tris
		moved.append(c)
	var key := _cache_key(m, who)
	_cache_lock.lock()
	_cache[key] = [m, null, {"n_cut": n_cut, "kept": moved, "who": who}]
	while _cache.size() > CACHE_N:
		_cache.erase(_cache.keys()[0])
	_cache_lock.unlock()


## The pieces of a boolean's result from what _pass_on kept (`known`): the solver's surfaces split now (only they - a few
## hundred triangles, not the hull), then the kept pieces.
static func _from_known(m: Mesh, known: Dictionary) -> Dictionary:
	var n_cut := int(known["n_cut"])
	var out: Array = []
	if n_cut > 0:
		var cut := ArrayMesh.new()
		for sf in n_cut:
			cut.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(sf))
			cut.surface_set_material(sf, m.surface_get_material(sf))
		var pc := _pieces_made(cut, str(known["who"]))
		if str(pc["error"]) != "":
			return pc
		out.append_array(pc["pieces"])
	out.append_array(known["kept"])
	return {"pieces": out, "error": ""}


## What `mesh`'s pieces depend on: the mesh, its triangles' corners (a hash - edited in place, it's another key), its
## surfaces' materials; and the name the errors give it.
static func _cache_key(mesh: Mesh, who: String) -> String:
	var mats := []
	for sf in mesh.get_surface_count():
		var m := mesh.surface_get_material(sf)
		mats.append(m.get_instance_id() if m else 0)
	return "%d %d %s %s %s" % [mesh.get_instance_id(), hash(mesh.get_faces()), mats, mesh.get_aabb(), who]


## pieces() worked out (not asked of the cache).
static func _pieces_made(mesh: Mesh, who: String) -> Dictionary:
	var size := maxf(mesh.get_aabb().get_longest_axis_size(), 1e-6)
	var q := 1.0 / (size * 1e-5)
	# every surface's triangles numbered together, their corners welded by position across surfaces, edges counted
	var ids := {}
	var wpos := PackedVector3Array()
	var tri := PackedInt32Array()   # (welded corners, 3 a triangle; -1: a degenerate one, left out)
	var where := PackedInt32Array()   # (surface, triangle number in it - 2 a triangle)
	var uses := {}
	for sf in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(sf)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx := PackedInt32Array()
		if arr[Mesh.ARRAY_INDEX] != null:
			idx = arr[Mesh.ARRAY_INDEX]
		else:
			idx.resize(v.size())
			for k in v.size():
				idx[k] = k
		var wid := PackedInt32Array()
		wid.resize(v.size())
		for k in v.size():
			var key := Vector3i((v[k] * q).round())
			if not ids.has(key):
				ids[key] = ids.size()
				wpos.append(v[k])
			wid[k] = ids[key]
		for t in idx.size() / 3:
			var g := tri.size() / 3
			var x := wid[idx[t * 3]]
			var y := wid[idx[t * 3 + 1]]
			var z := wid[idx[t * 3 + 2]]
			where.append_array([sf, t])
			if x == y or y == z or x == z:
				tri.append_array([-1, -1, -1])
				continue
			tri.append_array([x, y, z])
			for e in [Vector2i(mini(x, y), maxi(x, y)), Vector2i(mini(y, z), maxi(y, z)), Vector2i(mini(z, x), maxi(z, x))]:
				if not uses.has(e):
					uses[e] = []
				(uses[e] as Array).append(g)
	var nt := tri.size() / 3
	# pieces: triangles joined across edges exactly two of them share
	var par := PackedInt32Array()
	par.resize(nt)
	for t in nt:
		par[t] = t
	for e in uses:
		var ts: Array = uses[e]
		if ts.size() == 2:
			var r0 := _root(par, ts[0])
			var r1 := _root(par, ts[1])
			if r0 != r1:
				par[r1] = r0
	var groups := {}
	for t in nt:
		if tri[t * 3] < 0:
			continue
		var r := _root(par, t)
		if not groups.has(r):
			groups[r] = []   # (an Array: a packed one in a Dictionary is copied when appended to)
		(groups[r] as Array).append(t)
	var out := []
	for r in groups:
		var ts: Array = groups[r]
		var pv := PackedVector3Array()
		var remap := {}
		var pidx := PackedInt32Array()
		var by_sf := {}   # surface -> [its triangles' numbers in it]
		var sf_idx := {}   # surface -> the piece's corners for its triangles
		for g: int in ts:
			var sf := where[g * 2]
			if not by_sf.has(sf):
				by_sf[sf] = []
				sf_idx[sf] = []
			(by_sf[sf] as Array).append(where[g * 2 + 1])
			for c in 3:
				var w := tri[g * 3 + c]
				if not remap.has(w):
					remap[w] = pv.size()
					pv.append(wpos[w])
				pidx.append(remap[w])
				(sf_idx[sf] as Array).append(remap[w])
		var pm := ArrayMesh.new()
		var how := "closed"
		var solid: ArrayMesh = pm
		var whole := []
		whole.resize(Mesh.ARRAY_MAX)
		whole[Mesh.ARRAY_VERTEX] = pv
		whole[Mesh.ARRAY_INDEX] = pidx
		pm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, whole)
		var extra := PackedVector3Array()   # (the faces made only so the solver has a solid: 3 corners a triangle)
		var thin := 0.0
		if Shapes.open_edges(pm, 1e-5) != 0:
			solid = closed(pm) as ArrayMesh
			how = "capped"
			if solid != null:   # (its caps: the last surface)
				extra = solid.surface_get_arrays(solid.get_surface_count() - 1)[Mesh.ARRAY_VERTEX]
			else:
				thin = _thickness(pv, size)
				solid = _thicken(pv, pidx, thin)
				how = "thickened"
				if solid != null:   # (the copy set back and the walls along the rims: every triangle after the sheet's own)
					var sa := solid.surface_get_arrays(0)
					var sv: PackedVector3Array = sa[Mesh.ARRAY_VERTEX]
					var si: PackedInt32Array = sa[Mesh.ARRAY_INDEX]
					for k in range(pidx.size(), si.size()):
						extra.append(sv[si[k]])
			if solid == null:
				return {"pieces": [], "error": "%s has a piece the solver can't make solid (%d triangles tangled - edges shared by more than two at once)" % [who, ts.size()]}
			solid.surface_set_material(0, mesh.surface_get_material(by_sf.keys()[0]))
		else:   # (a surface for each it's on: the solver keeps their materials apart)
			solid = ArrayMesh.new()
			for sf: int in by_sf:
				var sa := []
				sa.resize(Mesh.ARRAY_MAX)
				sa[Mesh.ARRAY_VERTEX] = pv
				sa[Mesh.ARRAY_INDEX] = PackedInt32Array(sf_idx[sf])
				solid.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sa)
				solid.surface_set_material(solid.get_surface_count() - 1, mesh.surface_get_material(sf))
		var tris := {}
		for sf: int in by_sf:
			tris[sf] = PackedInt32Array(by_sf[sf])
		out.append({"tris": tris, "solid": solid, "aabb": solid.get_aabb(), "how": how, "extra": extra, "faces": solid.get_faces(),
			"thin": thin if how == "thickened" else 0.0})
	return {"pieces": out, "error": ""}


## Triangles' corners `f` placed by `xf` (a copy).
static func _placed(f: PackedVector3Array, xf: Transform3D) -> PackedVector3Array:
	var out := f.duplicate()
	for k in out.size():
		out[k] = xf * out[k]
	return out


## Whether two closed solids (their triangles, 3 corners each, in one space) meet within `box` (where their bounds
## overlap): an edge of one through a face of the other, or - nothing crossing - one inside the other.
static func _touch(fa: PackedVector3Array, fb: PackedVector3Array, box: AABB) -> bool:
	var cell := maxf(box.get_longest_axis_size(), 1e-6) / 16.0
	var grid := {}   # (B's triangles in the overlap, by every cell their bounds cross)
	for k in range(0, fb.size(), 3):
		var bb := AABB(fb[k], Vector3.ZERO).expand(fb[k + 1]).expand(fb[k + 2])
		if not bb.grow(cell * 1e-3).intersects(box):
			continue
		var g0 := Vector3i(((bb.position - box.position) / cell).floor()).clamp(Vector3i.ZERO, Vector3i(15, 15, 15))
		var g1 := Vector3i(((bb.end - box.position) / cell).floor()).clamp(Vector3i.ZERO, Vector3i(15, 15, 15))
		for gx in range(g0.x, g1.x + 1):
			for gy in range(g0.y, g1.y + 1):
				for gz in range(g0.z, g1.z + 1):
					var g := Vector3i(gx, gy, gz)
					if not grid.has(g):
						grid[g] = []
					(grid[g] as Array).append(k)
	if not grid.is_empty():
		for k in range(0, fa.size(), 3):
			var bb := AABB(fa[k], Vector3.ZERO).expand(fa[k + 1]).expand(fa[k + 2])
			if not bb.grow(cell * 1e-3).intersects(box):
				continue
			var g0 := Vector3i(((bb.position - box.position) / cell).floor()).clamp(Vector3i.ZERO, Vector3i(15, 15, 15))
			var g1 := Vector3i(((bb.end - box.position) / cell).floor()).clamp(Vector3i.ZERO, Vector3i(15, 15, 15))
			var seen := {}
			for gx in range(g0.x, g1.x + 1):
				for gy in range(g0.y, g1.y + 1):
					for gz in range(g0.z, g1.z + 1):
						for j: int in grid.get(Vector3i(gx, gy, gz), []):
							if seen.has(j):
								continue
							seen[j] = true
							if _tris_cross(fa[k], fa[k + 1], fa[k + 2], fb[j], fb[j + 1], fb[j + 2], cell * 1e-3):
								return true
	# nothing crossing: one wholly inside the other, or apart
	return (box.has_point(fa[0]) and _inside(fa[0], fb)) or (box.has_point(fb[0]) and _inside(fb[0], fa))


## Whether two triangles cross or touch: an edge of either through the other, or a corner of either within `eps` of
## the other (faces lying on each other - a box set on a box - cross nowhere).
static func _tris_cross(a0: Vector3, a1: Vector3, a2: Vector3, b0: Vector3, b1: Vector3, b2: Vector3, eps: float) -> bool:
	for q in [a0, a1, a2]:
		if (q as Vector3).distance_squared_to(_on_tri(q, b0, b1, b2)) <= eps * eps:
			return true
	for q in [b0, b1, b2]:
		if (q as Vector3).distance_squared_to(_on_tri(q, a0, a1, a2)) <= eps * eps:
			return true
	for e in [[a0, a1], [a1, a2], [a2, a0]]:
		if Geometry3D.segment_intersects_triangle(e[0], e[1], b0, b1, b2) != null:
			return true
	for e in [[b0, b1], [b1, b2], [b2, b0]]:
		if Geometry3D.segment_intersects_triangle(e[0], e[1], a0, a1, a2) != null:
			return true
	return false


## Whether `p` is inside the closed solid of triangles `f`: a ray from it crosses its faces an odd number of times (a
## slanted ray: not along a grid's faces).
static func _inside(p: Vector3, f: PackedVector3Array) -> bool:
	var d := Vector3(0.5773, 0.5775, 0.5771).normalized()
	var n := 0
	for k in range(0, f.size(), 3):
		if Geometry3D.ray_intersects_triangle(p, d, f[k], f[k + 1], f[k + 2]) != null:
			n += 1
	return n % 2 == 1


## How thick an open sheet (its corners `pv`, in a mesh `size` across) is made for the solver: a thousandth of the sheet's
## own size, never over 0.02% of the mesh's - a few mm on a ship. (Thicker reaches into what lies near it - a decal 2 cm
## over a wing went into the wing, and the union took the wing's skin under it.)
static func _thickness(pv: PackedVector3Array, size: float) -> float:
	var bb := AABB(pv[0], Vector3.ZERO)
	for x in pv:
		bb = bb.expand(x)
	return maxf(minf(bb.get_longest_axis_size() * 1e-3, size * 2e-4), size * 1e-5)


static func _root(par: PackedInt32Array, x: int) -> int:
	while par[x] != x:
		par[x] = par[par[x]]
		x = par[x]
	return x


## An open sheet (`v`, its triangles `idx` - corners shared) made a closed plate `t` thick: its faces, a copy of them set
## back along the corners' normals (wound the other way), and walls along its rims - the way a modeller's Solidify does.
## Set back on the side that keeps it facing out. null: it isn't a sheet (an edge with more than two triangles).
static func _thicken(v: PackedVector3Array, idx: PackedInt32Array, t: float) -> ArrayMesh:
	var n := v.size()
	var nrm := PackedVector3Array()
	nrm.resize(n)
	var dir := {}
	for k in range(0, idx.size(), 3):
		var a := idx[k]
		var b := idx[k + 1]
		var c := idx[k + 2]
		var fn := (v[b] - v[a]).cross(v[c] - v[a])
		for i in [a, b, c]:
			nrm[i] += fn
		for e in [Vector2i(a, b), Vector2i(b, c), Vector2i(c, a)]:
			if dir.has(e):
				return null   # (an edge two triangles run the same way: not one sheet)
			dir[e] = true
	for side in [-1.0, 1.0]:
		var pv := PackedVector3Array(v)
		for i in n:
			pv.append(v[i] + nrm[i].normalized() * t * side)
		var pidx := PackedInt32Array(idx)
		for k in range(0, idx.size(), 3):
			pidx.append_array([idx[k] + n, idx[k + 2] + n, idx[k + 1] + n])
		for e: Vector2i in dir:
			if not dir.has(Vector2i(e.y, e.x)):   # (a rim edge a -> b: a wall b -> a -> a' -> b')
				pidx.append_array([e.y, e.x, e.x + n, e.y, e.x + n, e.y + n])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pv
		arr[Mesh.ARRAY_INDEX] = pidx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		if _volume(m) * _outward_sign() > 0.0:
			return m
	return null


## The sign a closed mesh's volume has when it faces out (the engine's winding: its own box's).
static func _outward_sign() -> float:
	if _outward == 0.0:
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, BoxMesh.new().get_mesh_arrays())
		_outward = signf(_volume(m))
	return _outward


static var _outward := 0.0


static func _volume(m: Mesh) -> float:
	var f := m.get_faces()
	if f.is_empty():
		return 0.0
	var o := f[0]   # (measured from a corner of its own, not the origin: a tiny piece far out keeps its sign)
	var vol := 0.0
	for k in range(0, f.size(), 3):
		vol += (f[k] - o).dot((f[k + 1] - o).cross(f[k + 2] - o)) / 6.0
	return vol


## Into `out`: `mesh`'s triangles but those of the pieces the solver took (`taken`; all of them when `all`), with every one
## of their arrays as they were, placed by `xf` - a surface for each of its surfaces that keeps any.
static func _keep(out: ArrayMesh, mesh: Mesh, ps: Array, all: bool, xf: Transform3D, remap := {}) -> void:
	var taken := {}
	if not all:
		for e: Dictionary in ps:
			for sf: int in e["tris"]:
				if not taken.has(sf):
					taken[sf] = {}
				for t in (e["tris"][sf] as PackedInt32Array):
					taken[sf][t] = true
	for sf in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(sf)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx := PackedInt32Array()
		if arr[Mesh.ARRAY_INDEX] != null:
			idx = arr[Mesh.ARRAY_INDEX]
		else:
			idx.resize(v.size())
			for k in v.size():
				idx[k] = k
		var gone: Dictionary = taken.get(sf, {})
		var kept := PackedInt32Array()
		var at := PackedInt32Array()   # (each triangle's number in the kept surface; -1: taken)
		at.resize(idx.size() / 3)
		for t in idx.size() / 3:
			if not gone.has(t):
				at[t] = kept.size() / 3
				kept.append_array([idx[t * 3], idx[t * 3 + 1], idx[t * 3 + 2]])
			else:
				at[t] = -1
		if kept.is_empty():
			continue
		remap[sf] = [out.get_surface_count(), at]
		arr[Mesh.ARRAY_INDEX] = kept
		if xf != Transform3D():
			var pv := PackedVector3Array()
			pv.resize(v.size())
			for k in v.size():
				pv[k] = xf * v[k]
			arr[Mesh.ARRAY_VERTEX] = pv
			if arr[Mesh.ARRAY_NORMAL] != null:
				var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
				var pn := PackedVector3Array()
				pn.resize(nn.size())
				for k in nn.size():
					pn[k] = (xf.basis * nn[k]).normalized()
				arr[Mesh.ARRAY_NORMAL] = pn
			arr[Mesh.ARRAY_TANGENT] = null
		var fmt := (mesh as ArrayMesh).surface_get_format(sf) & _CUSTOMS if mesh is ArrayMesh else 0   # (arrays with custom channels need their formats)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fmt)
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(sf))


## _paint's quick stand-in while a cutter is dragged (run's `quick`): the solver's triangles kept as they are - not cut
## along the sources, nothing mended (they're the solver's own: no T-junctions) - each corner given its source's colour
## and normal when the triangle is a source's own (most), else the nearest source corner's facing about the same way
## (shaded flat); the triangles on dropped faces left out. A rough look in a fraction of the time - the full one follows.
static func _paint_quick(m: ArrayMesh, a: Mesh, ps: Array, drops: PackedVector3Array) -> void:
	var size := maxf(m.get_aabb().get_longest_axis_size(), 1e-6)
	var q := 1.0 / (size * 1e-5)
	var exact := {}   # _tri_key -> [3 corners, 3 colours, 3 normals] (a dropped one: [])
	var corners := {}   # welded corner -> [[colour, normal]...] (every source triangle there)
	var painted := false
	var cell := size / 32.0
	var near := {}   # (the corners by grid cell: the nearest one for a corner that isn't a source's)
	for e: Dictionary in ps:
		for sf: int in e["tris"]:
			var arr := a.surface_get_arrays(sf)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var col: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
			var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			painted = painted or not col.is_empty()
			var idx = arr[Mesh.ARRAY_INDEX]
			for t in (e["tris"][sf] as PackedInt32Array):
				var ix := [idx[t * 3] if idx != null else t * 3, idx[t * 3 + 1] if idx != null else t * 3 + 1, idx[t * 3 + 2] if idx != null else t * 3 + 2]
				var pts := [v[ix[0]], v[ix[1]], v[ix[2]]]
				var fn: Vector3 = ((pts[2] as Vector3) - pts[0]).cross((pts[1] as Vector3) - pts[0]).normalized()
				var cs := []
				var ns := []
				for c in 3:
					var cc: Color = col[ix[c]] if not col.is_empty() else Color.WHITE
					var nn: Vector3 = nrm[ix[c]] if not nrm.is_empty() else fn
					cs.append(cc)
					ns.append(nn)
					var key := Vector3i(((pts[c] as Vector3) * q).round())
					if not corners.has(key):
						corners[key] = []
						var g := Vector3i(((pts[c] as Vector3) / cell).floor())
						if not near.has(g):
							near[g] = []
						(near[g] as Array).append([pts[c], key])
					(corners[key] as Array).append([cc, nn])
				exact[_tri_key(pts[0], pts[1], pts[2], q)] = [pts, cs, ns]
	for k in range(0, drops.size() - 2, 3):
		exact[_tri_key(drops[k], drops[k + 1], drops[k + 2], q)] = []
	var surfaces := []
	for sf in m.get_surface_count():
		var st := SurfaceTool.new()
		st.create_from_arrays(m.surface_get_arrays(sf))
		st.deindex()
		var arr := st.commit_to_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var ov := PackedVector3Array()
		var on := PackedVector3Array()
		var oc := PackedColorArray()
		var ouv := PackedVector2Array()
		for k in range(0, v.size() - 2, 3):
			var pts := [v[k], v[k + 1], v[k + 2]]
			var hit: Variant = exact.get(_tri_key(pts[0], pts[1], pts[2], q))
			if hit != null and (hit as Array).is_empty():
				continue   # (a face made for the solver)
			var fn: Vector3 = ((pts[2] as Vector3) - pts[0]).cross((pts[1] as Vector3) - pts[0])
			fn = fn.normalized() if fn.length_squared() > 0.0 else Vector3.UP
			for c in 3:
				var p: Vector3 = pts[c]
				var cc := Color.WHITE
				var nn := fn
				if hit != null:   # (a source's own: its corner's colour and normal)
					for j in 3:
						if ((hit[0][j] as Vector3) * q).round() == (p * q).round():
							cc = hit[1][j]
							nn = hit[2][j]
				else:
					var key := Vector3i((p * q).round())
					var at: Array = corners.get(key, [])
					if at.is_empty():   # (a new corner: the nearest source corner's)
						key = _near_corner(near, p, cell)
						at = corners.get(key, [])
					var best := -2.0
					for x: Array in at:   # (of the triangles there, the one facing most as this one: its side of an edge)
						var d := (x[1] as Vector3).dot(fn)
						if d > best:
							best = d
							cc = x[0]
				ov.append(p)
				on.append(nn)
				oc.append(cc)
				if not uv.is_empty():
					ouv.append(uv[k + c])
		if ov.is_empty():
			continue
		var na := []
		na.resize(Mesh.ARRAY_MAX)
		na[Mesh.ARRAY_VERTEX] = ov
		na[Mesh.ARRAY_NORMAL] = on
		if painted:
			na[Mesh.ARRAY_COLOR] = oc
		if not ouv.is_empty():
			na[Mesh.ARRAY_TEX_UV] = ouv
		var st2 := SurfaceTool.new()
		st2.create_from_arrays(na)
		st2.index()
		surfaces.append([st2.commit_to_arrays(), m.surface_get_material(sf)])
	m.clear_surfaces()
	for e in surfaces:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, e[0])
		m.surface_set_material(m.get_surface_count() - 1, e[1])


## The welded key of the corner in `near` (grid cell -> [[point, key]...]) nearest `p` - its cell and the rings round it,
## out to 3 (none: Vector3i.MAX).
static func _near_corner(near: Dictionary, p: Vector3, cell: float) -> Vector3i:
	var g := Vector3i((p / cell).floor())
	var best := Vector3i.MAX
	var bd := INF
	for r in 4:
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				for dz in range(-r, r + 1):
					if maxi(absi(dx), maxi(absi(dy), absi(dz))) != r:
						continue
					for x: Array in near.get(g + Vector3i(dx, dy, dz), []):
						var d := p.distance_squared_to(x[0])
						if d < bd:
							bd = d
							best = x[1]
		if bd < INF and r >= 1:
			break
	return best


## The solver's output painted and shaded again (the solver keeps no colours - a hull's paint zones are its corners'
## colours - and shades every face flat): each new triangle finds the triangle of `a` it lies on (among the pieces `ps`
## it came from) and its corners take that triangle's colours and normals where they are on it - so each zone stays
## whole and the skin keeps its shading; B's faces in the cut take the colour of the skin they meet, and auto smooth
## (SMOOTH_DEG). Colours only when `a` has them. Whatever lies on `drops` (3 corners a triangle: the caps and plates' backs
## made only for the solver - not the parts' own faces) is left out: an open part stays open where it was; so is a face on no
## source with every corner within `thin` of a dropped one (the cut's wall through a thickened sheet's thickness).
static func _paint(m: ArrayMesh, a: Mesh, ps: Array, drops := PackedVector3Array(), thin := 0.0) -> void:
	var src := []   # [p0, p1, p2, c0, c1, c2, n0, n1, n2] a source triangle (white without colours; no normals: [])
	var cache := {}
	var painted := false
	for e: Dictionary in ps:
		for sf: int in e["tris"]:
			if not cache.has(sf):
				cache[sf] = a.surface_get_arrays(sf)
			var arr: Array = cache[sf]
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var col: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
			var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
			painted = painted or not col.is_empty()
			var idx = arr[Mesh.ARRAY_INDEX]
			for t in (e["tris"][sf] as PackedInt32Array):
				var i0: int = idx[t * 3] if idx != null else t * 3
				var i1: int = idx[t * 3 + 1] if idx != null else t * 3 + 1
				var i2: int = idx[t * 3 + 2] if idx != null else t * 3 + 2
				var tr := [v[i0], v[i1], v[i2]]
				tr.append_array([col[i0], col[i1], col[i2]] if not col.is_empty() else [Color.WHITE, Color.WHITE, Color.WHITE])
				if not nrm.is_empty():
					tr.append_array([nrm[i0], nrm[i1], nrm[i2]])
				src.append(tr)
	if src.is_empty():
		return
	for k in range(0, drops.size() - 2, 3):   # (a dropped one: its 3 corners alone)
		src.append([drops[k], drops[k + 1], drops[k + 2]])
	var split := painted or not drops.is_empty()   # (cut along the sources: each zone apart, the dropped faces apart)
	var box := AABB(src[0][0], Vector3.ZERO)
	for tr in src:
		box = box.expand(tr[0]).expand(tr[1]).expand(tr[2])
	var cell := maxf(box.get_longest_axis_size(), 1e-6) / 32.0
	var grid := {}   # (each source triangle in every cell its bounds cross: a long one is found from anywhere along it)
	for k in src.size():
		var bb := AABB(src[k][0], Vector3.ZERO).expand(src[k][1]).expand(src[k][2])
		var g0 := Vector3i((bb.position / cell).floor())
		var g1 := Vector3i((bb.end / cell).floor())
		for gx in range(g0.x, g1.x + 1):
			for gy in range(g0.y, g1.y + 1):
				for gz in range(g0.z, g1.z + 1):
					var g := Vector3i(gx, gy, gz)
					if not grid.has(g):
						grid[g] = []
					(grid[g] as Array).append(k)
	var centres := PackedVector3Array()   # (each source's bounding sphere: _nearest_tri skips the ones too far to win)
	var radii := PackedFloat32Array()
	for tr: Array in src:
		var c: Vector3 = ((tr[0] as Vector3) + tr[1] + tr[2]) / 3.0
		centres.append(c)
		radii.append(sqrt(maxf(c.distance_squared_to(tr[0]), maxf(c.distance_squared_to(tr[1]), c.distance_squared_to(tr[2])))))
	var norms := PackedVector3Array()   # (and its unit normal - ZERO for a degenerate one: _split_on's facing test)
	for tr: Array in src:
		var sn: Vector3 = ((tr[1] as Vector3) - tr[0]).cross((tr[2] as Vector3) - tr[0])
		norms.append(sn.normalized() if sn.length_squared() >= 1e-18 else Vector3.ZERO)
	grid[_BOUNDS] = [centres, radii, norms]
	var dropped := {}   # (the dropped ones alone, by cell: _in_drops looks only at them)
	for k in src.size():
		if (src[k] as Array).size() != 3:
			continue
		var bb := AABB(src[k][0], Vector3.ZERO).expand(src[k][1]).expand(src[k][2])
		var g0 := Vector3i((bb.position / cell).floor())
		var g1 := Vector3i((bb.end / cell).floor())
		for gx in range(g0.x, g1.x + 1):
			for gy in range(g0.y, g1.y + 1):
				for gz in range(g0.z, g1.z + 1):
					var g := Vector3i(gx, gy, gz)
					if not dropped.has(g):
						dropped[g] = []
					(dropped[g] as Array).append(k)
	grid[_DROPS] = dropped
	var q := 1.0 / maxf(m.get_aabb().get_longest_axis_size() * 1e-5, 1e-9)
	var exact := {}   # (each source by its 3 corners, welded: a solver's triangle that is one - most are - takes it whole)
	for k in src.size():
		exact[_tri_key(src[k][0], src[k][1], src[k][2], q)] = k
	grid[_EXACT] = [exact, q]
	var tol := maxf(m.get_aabb().get_longest_axis_size() * 1e-4, 5e-5)   # (this near an edge is on it: the cutting in 2D rounds)
	# every surface's triangles cut (each triangle its own corners: two zones meeting don't share one), the parts'
	# corners snapped onto their triangle's edges; where a corner falls on an edge it's noted on that edge (by its two
	# corners' numbers, welded across all the surfaces) - the triangle across it, whichever surface it's in, gets the
	# same point (no T-junction: a crack the next boolean would find open)
	var ids := {}
	var wpos := PackedVector3Array()
	var on_edge := {}   # Vector2i(lower id, higher id) -> [t along it from the lower]
	var work := []   # [arrays, vid, cuts] a surface
	for sf in m.get_surface_count():
		var st := SurfaceTool.new()
		st.create_from_arrays(m.surface_get_arrays(sf))
		st.deindex()
		var arr := st.commit_to_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var vid := PackedInt32Array()
		vid.resize(v.size())
		for k in v.size():
			var key := Vector3i((v[k] * q).round())
			if not ids.has(key):
				ids[key] = ids.size()
				wpos.append(v[k])
			vid[k] = ids[key]
		var cuts := []
		for k in range(0, v.size() - 2, 3):
			var parts := _split_on(src, grid, cell, [v[k], v[k + 1], v[k + 2]], split)
			var a2 := (v[k + 1] - v[k]).cross(v[k + 2] - v[k]).length()   # (twice its area: a corner's height is that / the edge across)
			var eps := Vector3.ZERO
			for j in 3:
				eps[j] = minf(tol * v[k + (j + 1) % 3].distance_to(v[k + (j + 2) % 3]) / maxf(a2, 1e-12), 0.01)   # (a sliver thinner than that: a hundredth of it)
			for part: Array in parts:
				for c in 3:
					var w := _snap((part[0] as Array)[c], eps)
					(part[0] as Array)[c] = w
					var j := _zero(w)
					if j >= 0 and _nonzero(w) == 2:
						var e := _edge_key(vid, k, j)
						if e.x != e.y:
							if not on_edge.has(e):
								on_edge[e] = []
							(on_edge[e] as Array).append(_edge_t(vid, k, j, w))
			cuts.append(parts)
		work.append([arr, vid, cuts])
	for e: Vector2i in on_edge:   # (sorted, near ones merged)
		var ts: Array = on_edge[e]
		ts.sort()
		var near := tol / maxf(wpos[e.x].distance_to(wpos[e.y]), 1e-12)
		var merged := []
		for t: float in ts:
			if t > near and t < 1.0 - near and (merged.is_empty() or t - float(merged[-1]) > near):
				merged.append(t)
		on_edge[e] = merged
	# the output's triangles: [3 points, 3 weights, source triangle, on it, surface's corner of k] - then shaded: a corner
	# lying on the skin it came from takes that skin's own normals (the hull's shading kept as it was), any other (the
	# cut's walls) auto smooth - the faces round it within SMOOTH_DEG of its own face averaged, sharper ones not
	var tris := []   # per surface
	var around := {}   # welded position -> [face normal, angle there] of every output triangle there (where it's needed)
	var need := {}   # (the welded positions of corners not on a skin with normals: auto smoothed)
	var snap := {}   # (every corner made the first one within a hair of it - the same point worked out two ways, the same bits)
	for sf in work.size():
		var vid: PackedInt32Array = work[sf][1]
		var cuts: Array = work[sf][2]
		var v: PackedVector3Array = (work[sf][0] as Array)[Mesh.ARRAY_VERTEX]
		var list := []
		for ti in cuts.size():
			var k := ti * 3
			for part: Array in _mend(cuts[ti], on_edge, vid, k, wpos, v, tol):
				# part: [[weights on this triangle (Vector3), 3 a triangle], source triangle, lies on it]
				if (part[1] as Array).size() == 3:   # (on a face made for the solver: left out)
					continue
				var ws: Array = part[0]
				if thin > 0.0 and not part[2] and _in_drops(src, grid, cell, [_at(ws[0], vid, k, wpos, v), _at(ws[1], vid, k, wpos, v),
						_at(ws[2], vid, k, wpos, v)], thin * 1.05):
					continue
				var own: bool = ws.size() == 3 and ws[0] == Vector3(1, 0, 0) and ws[1] == Vector3(0, 1, 0) and ws[2] == Vector3(0, 0, 1)
				for f in range(0, ws.size(), 3):
					var ps3: Array
					if own:   # (the triangle itself - most: its own welded corners)
						ps3 = [_weld(wpos[vid[k]], snap, tol * 0.01), _weld(wpos[vid[k + 1]], snap, tol * 0.01), _weld(wpos[vid[k + 2]], snap, tol * 0.01)]
					else:
						ps3 = [_weld(_at(ws[f], vid, k, wpos, v), snap, tol * 0.01), _weld(_at(ws[f + 1], vid, k, wpos, v), snap, tol * 0.01),
							_weld(_at(ws[f + 2], vid, k, wpos, v), snap, tol * 0.01)]
					var k0 := Vector3i(((ps3[0] as Vector3) * q).round())
					var k1 := Vector3i(((ps3[1] as Vector3) * q).round())
					var k2 := Vector3i(((ps3[2] as Vector3) * q).round())
					if k0 == k1 or k1 == k2 or k2 == k0:   # (two corners one: nothing to draw - left out)
						continue
					var fn: Vector3 = ((ps3[2] as Vector3) - ps3[0]).cross((ps3[1] as Vector3) - ps3[0])   # (Godot's clockwise fronts: out)
					if fn.length_squared() > 0.0:
						fn = fn.normalized()
					list.append([ps3, ws if ws.size() == 3 else [ws[f], ws[f + 1], ws[f + 2]], part[1], part[2], k, fn, part[3] if part.size() > 3 else [],
						[k0, k1, k2]])
					if not part[2] or (part[1] as Array).size() <= 6:   # (its corners shaded by the faces round them, below)
						need[k0] = true
						need[k1] = true
						need[k2] = true
		tris.append(list)
	for list: Array in tris:   # (the faces round each corner that needs them - not every corner: most lie on the skin)
		for t: Array in list:
			var fn: Vector3 = t[5]
			if fn.length_squared() == 0.0:
				continue
			var ps3: Array = t[0]
			for c in 3:
				var key: Vector3i = t[7][c]
				if not need.has(key):
					continue
				var e1: Vector3 = ps3[(c + 1) % 3] - ps3[c]
				var e2: Vector3 = ps3[(c + 2) % 3] - ps3[c]
				if not around.has(key):
					around[key] = []
				(around[key] as Array).append([fn, e1.angle_to(e2)])
	var lim := cos(deg_to_rad(SMOOTH_DEG))
	var surfaces := []
	for sf in work.size():
		var arr: Array = work[sf][0]
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var ov := PackedVector3Array()
		var on := PackedVector3Array()
		var ouv := PackedVector2Array()
		var oc := PackedColorArray()
		for t: Array in tris[sf]:
			var k: int = t[4]
			var own: Vector3 = t[5]
			for c in 3:
				var p: Vector3 = t[0][c]
				var w: Vector3 = t[1][c]
				var tr: Array = t[2]
				if not (t[6] as Array).is_empty():   # (whole: the source under this corner - a corner of the triangle's)
					for j in 3:
						if w[j] >= 1.0:
							tr = t[6][j]
				ov.append(p)
				if not uv.is_empty():
					ouv.append(uv[k] * w.x + uv[k + 1] * w.y + uv[k + 2] * w.z)
				var b := Vector3.ZERO
				if not tr.is_empty():
					b = Geometry3D.get_triangle_barycentric_coords(p, tr[0], tr[1], tr[2])
					b = Vector3(maxf(b.x, 0.0), maxf(b.y, 0.0), maxf(b.z, 0.0))
					b /= maxf(b.x + b.y + b.z, 1e-9)
				if painted:
					if tr.is_empty():
						oc.append(Color.WHITE)
					elif tr[3] == tr[4] and tr[3] == tr[5]:   # (one colour: that one exactly - blended, it'd come out a hair off)
						oc.append(tr[3])
					else:
						oc.append((tr[3] as Color) * b.x + (tr[4] as Color) * b.y + (tr[5] as Color) * b.z)
				var n := Vector3.ZERO
				if t[3] and tr.size() > 6:   # (on its skin: the skin's normal there)
					n = (tr[6] as Vector3) * b.x + (tr[7] as Vector3) * b.y + (tr[8] as Vector3) * b.z
				else:   # (auto smooth - each face counted by its angle here: a sliver's hardly at all)
					for f: Array in around.get(Vector3i((p * q).round()), []):
						if (f[0] as Vector3).dot(own) >= lim:
							n += (f[0] as Vector3) * float(f[1])
				on.append(n.normalized() if n.length_squared() > 1e-24 else own)
		if ov.is_empty():   # (all of it on faces made for the solver: no surface)
			continue
		var na := []
		na.resize(Mesh.ARRAY_MAX)
		na[Mesh.ARRAY_VERTEX] = ov
		na[Mesh.ARRAY_NORMAL] = on
		if not ouv.is_empty():
			na[Mesh.ARRAY_TEX_UV] = ouv
		if painted:
			na[Mesh.ARRAY_COLOR] = oc
		var st2 := SurfaceTool.new()
		st2.create_from_arrays(na)
		st2.index()
		surfaces.append([st2.commit_to_arrays(), m.surface_get_material(sf)])
	m.clear_surfaces()
	for e in surfaces:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, e[0])
		m.surface_set_material(m.get_surface_count() - 1, e[1])


## A triangle of the solver's output (`tri`: 3 points) as parts each lying on one source triangle: [[[weights of its
## corners on `tri`] x3, source triangle]...]. Lying flat on the source (the skin it came from) it's cut along the
## source triangles under it - the solver merges flat stretches into big triangles that cross a hull's paint zones;
## cut, each part takes its own zone. Not lying on any (B's faces in the cut) it's one part: the nearest triangle's.
static func _split_on(src: Array, grid: Dictionary, cell: float, tri: Array, split := true) -> Array:
	var a: Vector3 = tri[0]
	var b: Vector3 = tri[1]
	var c: Vector3 = tri[2]
	var whole := [[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)]]
	var n := (b - a).cross(c - a)
	var area := n.length() * 0.5
	if area < 1e-12:
		whole.append_array([_nearest_tri(src, grid, cell, (a + b + c) / 3.0), false])
		return [whole]
	var ex: Array = grid.get(_EXACT, [])
	if not ex.is_empty():   # (the very triangle of a source: on it whole - no looking round)
		var j: int = (ex[0] as Dictionary).get(_tri_key(a, b, c, float(ex[1])), -1)
		if j >= 0:
			var s: Array = src[j]
			return [[whole[0], s, true, [s, s, s]]] if s.size() > 3 else [[whole[0], s, true]]
	n = n.normalized()
	var tol := cell * 0.04   # (the solver merges what's flat within its own tolerance: as loose here)
	# the source triangles flat on it, near it
	var box := AABB(a, Vector3.ZERO).expand(b).expand(c).grow(tol)
	var g0 := Vector3i((box.position / cell).floor())   # (the cells its bounds cross: a source near enough is in one of them -
	var g1 := Vector3i((box.end / cell).floor())        # each is in every cell its own bounds cross)
	var flat := []
	var seen := {}
	var bounds: Array = grid.get(_BOUNDS, [])
	var norms: PackedVector3Array = bounds[2] if not bounds.is_empty() else PackedVector3Array()
	for gx in range(g0.x, g1.x + 1):
		for gy in range(g0.y, g1.y + 1):
			for gz in range(g0.z, g1.z + 1):
				for j in grid.get(Vector3i(gx, gy, gz), []):
					if seen.has(j):
						continue
					seen[j] = true
					var s: Array = src[j]
					var s0: Vector3 = s[0]
					var sn: Vector3
					if not norms.is_empty():   # (worked out once in _paint: ZERO for a degenerate one)
						sn = norms[j]
					else:
						sn = ((s[1] as Vector3) - s0).cross((s[2] as Vector3) - s0)
						sn = sn.normalized() if sn.length_squared() >= 1e-18 else Vector3.ZERO
					if sn.dot(n) < 0.995:   # (facing the same way: not the back of a thin plate; a degenerate one never)
						continue
					if absf((s0 - a).dot(n)) > tol:
						continue
					flat.append(s)
	if flat.is_empty():
		whole.append_array([_nearest_tri(src, grid, cell, (a + b + c) / 3.0), false])
		return [whole]
	if split and _one_paint(flat):   # (all of one colour, nothing to drop: nothing to keep apart - as uncoloured)
		split = false
	if not split:   # (no paint to keep apart: whole, each corner shaded by the source it's on - the shape's own edges stay lean)
		var under := []
		for q: Vector3 in [a, b, c]:
			var best: Array = []
			for s: Array in flat:   # (the first it lies in - a corner's almost always in one: no distances worked out)
				var w := Geometry3D.get_triangle_barycentric_coords(q, s[0], s[1], s[2])
				if w.x >= -1e-5 and w.y >= -1e-5 and w.z >= -1e-5:
					best = s
					break
			if best.is_empty():   # (else the nearest)
				var bd := INF
				best = flat[0]
				for s: Array in flat:
					var d := q.distance_squared_to(_on_tri(q, s[0], s[1], s[2]))
					if d < bd:
						bd = d
						best = s
			under.append(best)
		return [[whole[0], flat[0], true, under]]
	# in the triangle's plane: what's left of it cut by each flat source triangle in turn, the nearest first - each
	# takes only what none before it took (two lying on each other - a plate on the skin - don't both cover it)
	flat.sort_custom(func(x: Array, y: Array) -> bool:   # (a part's own face before a dropped one as near: a cap on a face)
		var dx := absf(((x[0] as Vector3) - a).dot(n)) + (tol * 0.01 if x.size() == 3 else 0.0)
		var dy := absf(((y[0] as Vector3) - a).dot(n)) + (tol * 0.01 if y.size() == 3 else 0.0)
		return dx < dy)
	var u := (b - a).normalized()
	var w := n.cross(u)
	var t2 := PackedVector2Array([Vector2.ZERO, Vector2((b - a).dot(u), (b - a).dot(w)), Vector2((c - a).dot(u), (c - a).dot(w))])
	var parts := []
	var covered := 0.0
	var tiny := area * 1e-7
	var rest: Array = [t2]   # (what no source has taken yet: convex pieces)
	for s: Array in flat:
		var s2 := PackedVector2Array()
		for q in 3:
			var d: Vector3 = (s[q] as Vector3) - a
			s2.append(Vector2(d.dot(u), d.dot(w)))
		var sgn := signf((s2[1] - s2[0]).cross(s2[2] - s2[0]))
		if sgn == 0.0:
			continue
		var left := []
		for piece: PackedVector2Array in rest:
			var inside := piece
			for q in 3:   # (outside each of its edges in turn: a convex piece left; inside all three: its own)
				var out := _clip(inside, s2[q], s2[(q + 1) % 3], -sgn)
				if _area2(out) > tiny:
					left.append(out)
				inside = _clip(inside, s2[q], s2[(q + 1) % 3], sgn)
				if inside.size() < 3:
					break
			if inside.size() < 3 or _area2(inside) <= tiny:
				continue
			for f in range(1, inside.size() - 1):   # (convex: a fan, wound as the triangle is - the cuts keep it)
				var cr := (inside[f] - inside[0]).cross(inside[f + 1] - inside[0])
				if absf(cr) * 0.5 <= tiny:
					continue
				parts.append([[_weights(inside[0], t2), _weights(inside[f], t2), _weights(inside[f + 1], t2)], s, true])
				covered += absf(cr) * 0.5
		rest = left
		if rest.is_empty():
			break
	for piece: PackedVector2Array in rest:   # (what no source lies on - past a source's edge, a gap between them: kept, the nearest's)
		if _area2(piece) <= tiny:
			continue
		var mid := Vector2.ZERO
		for x in piece:
			mid += x
		mid /= piece.size()
		var near := _nearest_tri(src, grid, cell, a + u * mid.x + w * mid.y)
		for f in range(1, piece.size() - 1):
			if absf((piece[f] - piece[0]).cross(piece[f + 1] - piece[0])) * 0.5 > tiny:
				parts.append([[_weights(piece[0], t2), _weights(piece[f], t2), _weights(piece[f + 1], t2)], near, false])
	if covered < area * 0.98:   # (the source doesn't cover it - a cut wall, an edge): one part, the nearest's
		whole.append_array([_nearest_tri(src, grid, cell, (a + b + c) / 3.0), false])
		return [whole]
	return parts


## Whether the source triangles `flat` are all one paint - every corner the same colour - and none is a dropped one: a
## solver's triangle over them needn't be cut along them (most of a cut's skin: cutting a big flat stretch along the small
## triangles under it was most of a boolean's time, and multiplied its triangles).
static func _one_paint(flat: Array) -> bool:
	var c0: Variant = null
	for s: Array in flat:
		if s.size() == 3:
			return false
		if c0 == null:
			c0 = s[3]
		if not (c0 as Color).is_equal_approx(s[3]) or not (c0 as Color).is_equal_approx(s[4]) or not (c0 as Color).is_equal_approx(s[5]):
			return false
	return true


## Point `p` as the first point `seen` has within `eps` of it (else it, kept for the next): the cells round it looked in.
static func _weld(p: Vector3, seen: Dictionary, eps: float) -> Vector3:
	var f := p / (eps * 2.0)   # (cells twice eps: what's within eps is in the 2 x 2 x 2 of them round p)
	var g := Vector3i(f.floor())
	var lo := Vector3i((f - Vector3(0.5, 0.5, 0.5)).floor())
	for dx in 2:
		for dy in 2:
			for dz in 2:
				for x: Vector3 in seen.get(lo + Vector3i(dx, dy, dz), []):
					if x.distance_squared_to(p) <= eps * eps:
						return x
	if not seen.has(g):
		seen[g] = []
	(seen[g] as Array).append(p)
	return p


## Weights `w` with the near-nothing ones (under `eps`'s, each corner's) made nothing (a point a hair off an edge put on it).
static func _snap(w: Vector3, eps: Vector3) -> Vector3:
	w = Vector3(w.x if w.x > eps.x else 0.0, w.y if w.y > eps.y else 0.0, w.z if w.z > eps.z else 0.0)
	return w / maxf(w.x + w.y + w.z, 1e-12)


static func _zero(w: Vector3) -> int:
	for j in 3:
		if w[j] == 0.0:
			return j
	return -1


static func _nonzero(w: Vector3) -> int:
	return int(w.x != 0.0) + int(w.y != 0.0) + int(w.z != 0.0)


## The edge of triangle `k` (its first corner's number) across from its corner `j`, by its corners' welded numbers.
static func _edge_key(vid: PackedInt32Array, k: int, j: int) -> Vector2i:
	var a := vid[k + (j + 1) % 3]
	var b := vid[k + (j + 2) % 3]
	return Vector2i(mini(a, b), maxi(a, b))


## How far along that edge (from its lower-numbered corner) weights `w` are.
static func _edge_t(vid: PackedInt32Array, k: int, j: int, w: Vector3) -> float:
	var ia := (j + 1) % 3
	var ib := (j + 2) % 3
	return w[ib] if vid[k + ia] < vid[k + ib] else w[ia]


## The weights at `t` along the edge across from corner `j`.
static func _edge_w(vid: PackedInt32Array, k: int, j: int, t: float) -> Vector3:
	var ia := (j + 1) % 3
	var ib := (j + 2) % 3
	var w := Vector3.ZERO
	if vid[k + ia] < vid[k + ib]:
		w[ia] = 1.0 - t
		w[ib] = t
	else:
		w[ia] = t
		w[ib] = 1.0 - t
	return w


## Where weights `w` are on triangle `k`: a corner or a point on an edge worked out from the welded corners alone
## (the same to the bit from both triangles that share them), else blended.
static func _at(w: Vector3, vid: PackedInt32Array, k: int, wpos: PackedVector3Array, v: PackedVector3Array) -> Vector3:
	var j := _zero(w)
	if j < 0:
		return v[k] * w.x + v[k + 1] * w.y + v[k + 2] * w.z
	if _nonzero(w) == 1:
		for c in 3:
			if w[c] != 0.0:
				return wpos[vid[k + c]]
	var e := _edge_key(vid, k, j)
	var t := _edge_t(vid, k, j, w)
	return wpos[e.x] + (wpos[e.y] - wpos[e.x]) * t


## Triangle `k`'s parts (`parts`: [[3 corners' weights], source triangle]...) made to meet the parts round them with no
## T-junction: every corner on one of its edges first snapped onto the merged point `on_edge` keeps there; then each part
## split at every point lying inside one of its edges - points `on_edge` puts on the triangle's edges (from the triangles
## across) and the corners of the triangle's own other parts (the cuts run on past a source's corner: a part's corner
## can sit midway along its neighbour's edge). Returns [[weights, 3 a triangle], source triangle] a part.
static func _mend(parts: Array, on_edge: Dictionary, vid: PackedInt32Array, k: int, wpos: PackedVector3Array,
		v: PackedVector3Array, tol: float) -> Array:
	if parts.size() == 1:   # (most: the triangle whole, nothing put on its edges - as it is)
		var ws: Array = parts[0][0]
		var plain := ws.size() == 3
		if plain:
			for w: Vector3 in ws:
				if _nonzero(w) != 1:
					plain = false
					break
		if plain:
			for j in 3:
				if on_edge.has(_edge_key(vid, k, j)):
					plain = false
					break
		if plain:
			return [[ws] + (parts[0] as Array).slice(1)]
	var corners := []   # [weights, where] every part's corners, once each
	for part: Array in parts:
		var c := []
		for w0: Vector3 in part[0]:
			var w := w0
			var j := _zero(w)
			if j >= 0 and _nonzero(w) == 2:   # (onto the merged point it was counted in)
				var e := _edge_key(vid, k, j)
				var t := _edge_t(vid, k, j, w)
				var near := tol / maxf(wpos[e.x].distance_to(wpos[e.y]), 1e-12)
				var best := -1.0
				for x: float in on_edge.get(e, []):
					if absf(x - t) <= near * 2.0 and (best < 0.0 or absf(x - t) < absf(best - t)):
						best = x
				if best < 0.0 and (t <= near or t >= 1.0 - near):   # (at one of the edge's ends: that corner)
					best = 0.0 if t <= near else 1.0
				if best >= 0.0:
					w = _edge_w(vid, k, j, best)
			c.append(w)
			var p := _at(w, vid, k, wpos, v)
			var dup := false
			for q: Array in corners:
				if (q[1] as Vector3).distance_to(p) <= tol * 0.01:
					dup = true
					break
			if not dup:
				corners.append([w, p])
		part[0] = c
	var out := []
	for part: Array in parts:
		var c: Array = part[0]
		var extra := []   # (the points inside each of its edges, in order along it)
		for i in 3:
			var a: Vector3 = c[i]
			var b: Vector3 = c[(i + 1) % 3]
			var pa := _at(a, vid, k, wpos, v)
			var pb := _at(b, vid, k, wpos, v)
			var len2 := pa.distance_squared_to(pb)
			if len2 <= 0.0:
				extra.append([])
				continue
			var near := tol / sqrt(len2)
			var found := []   # [t, weights]
			for j in 3:
				if a[j] == 0.0 and b[j] == 0.0:   # (both on the triangle's edge across from corner j: the points put on it)
					var ta := _edge_t(vid, k, j, a)
					var tb := _edge_t(vid, k, j, b)
					for t: float in on_edge.get(_edge_key(vid, k, j), []):
						var f := (t - ta) / (tb - ta) if tb != ta else -1.0
						if f > near and f < 1.0 - near:
							found.append([f, _edge_w(vid, k, j, t)])
					break
			for q: Array in corners:   # (the other parts' corners on it - not its own: a sliver's third corner is near its long edge)
				if q[0] in c:
					continue
				var p: Vector3 = q[1]
				var f := (p - pa).dot(pb - pa) / len2
				if f > near and f < 1.0 - near and p.distance_to(pa + (pb - pa) * f) <= tol * 0.05:
					found.append([f, q[0]])
			found.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
			var pts := []
			var last := -1.0
			for x: Array in found:
				if float(x[0]) - last > near:
					pts.append(x[1])
					last = float(x[0])
			extra.append(pts)
		out.append([_fan(c[0], c[1], c[2], extra[0], extra[1], extra[2])] + part.slice(1))
	return out


## Triangle `a b c` split at the points inside its edges (`ab`, `bc`, `ca`: in order along each): 3 weights a triangle.
static func _fan(a: Vector3, b: Vector3, c: Vector3, ab: Array, bc: Array, ca: Array) -> Array:
	if not ab.is_empty():
		var h := ab.size() / 2
		var m: Vector3 = ab[h]
		return _fan(a, m, c, ab.slice(0, h), [], ca) + _fan(m, b, c, ab.slice(h + 1), bc, [])
	if not bc.is_empty():
		return _fan(b, c, a, bc, ca, ab)
	if not ca.is_empty():
		return _fan(c, a, b, ca, ab, bc)
	return [a, b, c]


## Convex polygon `poly` cut by the line through `p` and `q`: the part on side `side` (+1 left of p -> q, -1 right).
static func _clip(poly: PackedVector2Array, p: Vector2, q: Vector2, side: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var d := q - p
	var n := poly.size()
	for i in n:
		var x := poly[i]
		var y := poly[(i + 1) % n]
		var fx := d.cross(x - p) * side
		var fy := d.cross(y - p) * side
		if fx >= 0.0:
			out.append(x)
		if (fx >= 0.0) != (fy >= 0.0):
			out.append(x + (y - x) * (fx / (fx - fy)))
	return out


## The area of polygon `poly`.
static func _area2(poly: PackedVector2Array) -> float:
	if poly.size() < 3:
		return 0.0
	var s := 0.0
	for i in range(1, poly.size() - 1):
		s += (poly[i] - poly[0]).cross(poly[i + 1] - poly[0])
	return absf(s) * 0.5


## The weights of 2D point `p` on triangle `t` (3 points).
static func _weights(p: Vector2, t: PackedVector2Array) -> Vector3:
	var v0 := t[1] - t[0]
	var v1 := t[2] - t[0]
	var v2 := p - t[0]
	var den := v0.cross(v1)
	if absf(den) < 1e-18:
		return Vector3(1, 0, 0)
	var y := v2.cross(v1) / den
	var z := v0.cross(v2) / den
	return Vector3(1.0 - y - z, y, z)


## The source triangle nearest point `p` (its closest point on the triangle): the grid cell's, then rings round it. With
## `facing` (a face's outward normal, Godot's winding), only those facing about the same way.
static func _nearest_tri(src: Array, grid: Dictionary, cell: float, p: Vector3, facing := Vector3.ZERO) -> Array:
	var g := Vector3i((p / cell).floor())
	var best: Array = []
	var bd := INF
	var seen := {}
	var bounds: Array = grid.get(_BOUNDS, [])
	for r in 4:
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				for dz in range(-r, r + 1):
					if maxi(absi(dx), maxi(absi(dy), absi(dz))) != r:
						continue
					for j in grid.get(g + Vector3i(dx, dy, dz), []):
						if seen.has(j):   # (a big triangle is in many cells: looked at once)
							continue
						seen[j] = true
						if not bounds.is_empty():   # (its bounding sphere farther than the best so far: it can't be nearer)
							var lb := p.distance_to((bounds[0] as PackedVector3Array)[j]) - (bounds[1] as PackedFloat32Array)[j]
							if lb > 0.0 and lb * lb >= bd:
								continue
						var tr: Array = src[j]
						if tr.size() == 3:   # (a face made for the solver: no paint of its own)
							continue
						if facing != Vector3.ZERO and ((tr[2] as Vector3) - tr[0]).cross((tr[1] as Vector3) - tr[0]).normalized().dot(facing) < 0.9:
							continue   # (facing another way - the back of a thin plate, the next side round a corner)
						var d := p.distance_squared_to(_on_tri(p, tr[0], tr[1], tr[2]))
						if d < bd:
							bd = d
							best = tr
		if not best.is_empty() and r >= 1:
			break
		if not best.is_empty() and r == 0:   # (nearer than any of its cell's sides: nothing in another cell can be nearer)
			var f := p / cell - Vector3(g)
			var side := minf(minf(minf(f.x, 1.0 - f.x), minf(f.y, 1.0 - f.y)), minf(f.z, 1.0 - f.z)) * cell
			if bd <= side * side:
				break
	return best


## Whether every point of `pts` is within `d` of a dropped source triangle (one of 3 corners alone).
static func _in_drops(src: Array, grid: Dictionary, cell: float, pts: Array, d: float) -> bool:
	var dropped: Dictionary = grid.get(_DROPS, grid)
	var bounds: Array = grid.get(_BOUNDS, [])
	for p: Vector3 in pts:
		var g := Vector3i((p / cell).floor())
		var near := false
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				for dz in range(-1, 2):
					for j in dropped.get(g + Vector3i(dx, dy, dz), []):
						var tr: Array = src[j]
						if not bounds.is_empty():
							var sn: Vector3 = (bounds[2] as PackedVector3Array)[j]
							if sn != Vector3.ZERO and absf((p - (tr[0] as Vector3)).dot(sn)) > d:
								continue   # (its plane farther than that)
							if p.distance_to((bounds[0] as PackedVector3Array)[j]) - (bounds[1] as PackedFloat32Array)[j] > d:
								continue   # (its bounding sphere farther than that)
						if tr.size() == 3 and p.distance_squared_to(_on_tri(p, tr[0], tr[1], tr[2])) <= d * d:
							near = true
							break
					if near:
						break
				if near:
					break
			if near:
				break
		if not near:
			return false
	return true


## The key in _paint's grid under which the dropped sources alone are, by cell ({Vector3i: [source's number]}).
const _DROPS := "drops"


## The key in _paint's grid under which the sources are by their corners: [{_tri_key: source's number}, the weld's scale].
const _EXACT := "exact"


## A triangle's corners welded (`q`: 1 / the weld's step) and put in order - the same key whichever corner it starts at.
static func _tri_key(a: Vector3, b: Vector3, c: Vector3, q: float) -> Array:
	var ks := [Vector3i((a * q).round()), Vector3i((b * q).round()), Vector3i((c * q).round())]
	ks.sort()
	return ks


## The key in _paint's grid under which the sources' bounding spheres and unit normals are: [centres, radii, normals] (not a
## cell - cells are Vector3i).
const _BOUNDS := "bounds"


## The point of triangle `a b c` nearest `p`.
static func _on_tri(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var n := (b - a).cross(c - a)
	if n.length_squared() < 1e-18:
		return a
	var q := p - n.normalized() * (p - a).dot(n.normalized())
	var w := Geometry3D.get_triangle_barycentric_coords(q, a, b, c)
	if w.x >= 0.0 and w.y >= 0.0 and w.z >= 0.0:
		return q
	var best := Geometry3D.get_closest_point_to_segment(p, a, b)
	for e in [[b, c], [c, a]]:
		var x := Geometry3D.get_closest_point_to_segment(p, e[0], e[1])
		if p.distance_squared_to(x) < p.distance_squared_to(best):
			best = x
	return best


## The solver's result and what it didn't touch, one mesh (null when there's nothing).
static func _join(cut: ArrayMesh, keep: ArrayMesh) -> ArrayMesh:
	if cut == null or cut.get_surface_count() == 0:
		return keep if keep.get_surface_count() > 0 else null
	for sf in keep.get_surface_count():
		cut.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, keep.surface_get_arrays(sf), [], {}, keep.surface_get_format(sf) & _CUSTOMS)
		cut.surface_set_material(cut.get_surface_count() - 1, keep.surface_get_material(sf))
	return cut


## The solver run on the pieces each side gives it (each piece a shape of its own, A's joined, B's joined, then
## `op` between them).
static func _bake(a_ps: Array, b_ps: Array, b_in_a: Transform3D, op: String, root: CSGCombiner3D = null) -> ArrayMesh:
	if root == null:
		root = CSGCombiner3D.new()
	# (children parented before they're changed: their changes go to the root - dirty already)
	var ca := CSGCombiner3D.new()
	root.add_child(ca)
	for e: Dictionary in a_ps:
		var pm := CSGMesh3D.new()
		ca.add_child(pm)
		pm.mesh = e["solid"]
	var cb := CSGCombiner3D.new()
	root.add_child(cb)
	cb.operation = {"union": CSGShape3D.OPERATION_UNION, "difference": CSGShape3D.OPERATION_SUBTRACTION,
		"intersection": CSGShape3D.OPERATION_INTERSECTION}[op]
	cb.transform = b_in_a
	for e: Dictionary in b_ps:
		var pm := CSGMesh3D.new()
		cb.add_child(pm)
		pm.mesh = e["solid"]
	root.call("_update_shape")   # (out of the tree: built now, not deferred)
	var baked := root.bake_static_mesh()
	root.free()
	if baked == null:
		return null
	# each surface indexed (shared corners welded) - lighter, and edit mode welds less
	var out := ArrayMesh.new()
	for s in baked.get_surface_count():
		var arr := baked.surface_get_arrays(s)
		if (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			continue
		var st := SurfaceTool.new()
		st.create_from_arrays(arr)
		st.index()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
		out.surface_set_material(out.get_surface_count() - 1, baked.surface_get_material(s))
	return out if out.get_surface_count() > 0 else null
