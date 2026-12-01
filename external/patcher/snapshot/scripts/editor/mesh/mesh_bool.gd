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
	var faces := out.get_faces()
	var vol := 0.0
	for f in range(0, faces.size(), 3):
		vol += faces[f].dot(faces[f + 1].cross(faces[f + 2])) / 6.0
	if absf(vol) < size * size * size * 1e-4:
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
		return "%s isn't closed (%d open edge%s - a hole in its skin, or a flat sheet): a boolean needs a solid" % [who, open, "" if open == 1 else "s"]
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


## The boolean `op` of mesh `a` and mesh `b` (placed by `b_in_a` in a's space): the
## result's meshes in a's space (slice: [inside B, outside B]) - or an error. On a worker:
## pass `roots` (prepare() / take()); without them it runs on the main thread.
static func run(a: Mesh, b: Mesh, b_in_a: Transform3D, op: String, roots := []) -> Dictionary:
	a = capped(a)   # (holes that can be capped: capped - a generated hull's opening under its canopy)
	b = capped(b)
	var why := problem(a, "A")
	if why == "":
		why = problem(b, "B")
	if why == "" and not op in OPS:
		why = "no such operation: " + op
	if why != "":
		for r in roots:
			(r as Node).free()
		return {"meshes": [], "error": why}
	var outs := []
	var ops: Array = [op] if op != "slice" else ["intersection", "difference"]
	var err := ""
	for k in ops.size():
		var o: String = ops[k]
		var m := _bake(a, b, b_in_a, o, roots[k] if k < roots.size() else null)
		if err != "":
			continue
		if m == null or m.get_surface_count() == 0:
			if op == "slice":
				err = "B doesn't cut A in two (nothing %s B)" % ("inside" if o == "intersection" else "outside")
			else:
				err = "nothing is left (the parts don't overlap)" if o == "intersection" else "nothing is left"
			continue
		outs.append(m)
	for k in range(ops.size(), roots.size()):
		(roots[k] as Node).free()
	if err != "":
		return {"meshes": [], "error": err}
	return {"meshes": outs, "error": ""}


static func _bake(a: Mesh, b: Mesh, b_in_a: Transform3D, op: String, root: CSGCombiner3D = null) -> ArrayMesh:
	if root == null:
		root = CSGCombiner3D.new()
	# (children parented before they're changed: their changes go to the root - dirty already)
	var ca := CSGMesh3D.new()
	root.add_child(ca)
	ca.mesh = a
	var cb := CSGMesh3D.new()
	root.add_child(cb)
	cb.operation = {"union": CSGShape3D.OPERATION_UNION, "difference": CSGShape3D.OPERATION_SUBTRACTION,
		"intersection": CSGShape3D.OPERATION_INTERSECTION}[op]
	cb.transform = b_in_a
	cb.mesh = b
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
