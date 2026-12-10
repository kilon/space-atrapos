extends RefCounted
## Collapse edge ring (Alt+C): the ring of quads across the picked edge taken out - each edge across the ring
## collapsed to its middle, the ring's quads gone, the faces either side joined. Stays quads.
##   run(o, sel, {edge: Vector2i (else the first selected)}) -> {o, sel, error}

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const ECO := U.ECO


static func run(o: Dictionary, sel: Dictionary, args := {}) -> Dictionary:
	var e: Variant = args.get("edge")
	if not e is Vector2i:
		var es := U.edges_of(o, sel)
		if es.is_empty():
			return U.fail(o, sel, "Collapse ring: pick an edge first")
		e = es[0]
	var w := ECO.copy(o)
	var rg := U.ring(w, e)
	var dir: Dictionary = rg["dir"]
	var faces: Dictionary = rg["faces"]
	if faces.is_empty():
		return U.fail(o, sel, "Collapse ring: no quads across that edge")
	var p: PackedVector3Array = w["p"]
	var to := {}
	var used := {}
	for k: Vector2i in dir:
		if used.has(k.x) or used.has(k.y):
			return U.fail(o, sel, "Collapse ring: refused - the ring touches itself (it would fold the cage)")
		used[k.x] = true
		used[k.y] = true
		p[k.x] = (p[k.x] + p[k.y]) * 0.5
		to[k.y] = k.x
	w["p"] = p
	U.remove_faces(w, faces)
	U.merge_points(w, to)
	U.compact(w)
	U.drop_dead_edges(w)
	if ECO.face_count(w) == 0:
		return U.fail(o, sel, "Collapse ring: refused - nothing would be left")
	return U.checked(w, U.sel_empty(), o, sel, "Collapse ring")
