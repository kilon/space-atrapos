extends RefCounted
## Bevel edges (Ctrl+B): each picked edge between two faces gets a chamfer strip - two loop cuts run parallel to it,
## `width` metres either side (through the rings of its two faces, so every face stays a quad and the corners get
## their quad patches by themselves), then the edge's points moved in: `segments` 1 a flat chamfer, 2 or more a
## round one (the edge's points on the quarter-round, the strip's edges arcs - the object's level makes the steps).
## Refused: an open-rim edge (one face). An edge an earlier one in the same call already cut is skipped (said so).
##   run(o, sel, {width: float, segments: int}) -> {o, sel, error, skipped}

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const ECO := U.ECO


static func run(o: Dictionary, sel: Dictionary, args := {}) -> Dictionary:
	var edges := U.edges_of(o, sel)
	if edges.is_empty():
		return U.fail(o, sel, "Bevel: pick edges first")
	var width := float(args.get("width", 0.05))
	var segs := clampi(int(args.get("segments", 1)), 1, 8)
	if width <= 0.0:
		return U.fail(o, sel, "Bevel: a width above 0")
	var ef0: Dictionary = ECO.adj(o)["edge_faces"]
	for k: Vector2i in edges:
		if (ef0[k] as PackedInt32Array).size() != 2:
			return U.fail(o, sel, "Bevel: refused - edge %d-%d is on an open rim (bevel needs an edge between two faces)" % [k.x, k.y])
		for fi in (ef0[k] as PackedInt32Array):
			if fi >= ECO.face_count(o):
				return U.fail(o, sel, "Bevel: refused - edge %d-%d is on a triangle or an n-gon (bevel works between quads)" % [k.x, k.y])
	var w := ECO.copy(o)
	var skipped := 0
	var done_pts := PackedInt32Array()
	for k: Vector2i in edges:
		var ef: Dictionary = ECO.adj(w)["edge_faces"]
		if not ef.has(k) or (ef[k] as PackedInt32Array).size() != 2:
			skipped += 1
			continue
		if not _bevel_edge(w, k.x, k.y, width, segs):
			skipped += 1
			continue
		done_pts.append(k.x)
		done_pts.append(k.y)
	if skipped == edges.size():
		return U.fail(o, sel, "Bevel: refused - the edges meet at a corner: bevel them one at a time")
	var out := U.checked(w, {"p": done_pts, "e": [], "f": PackedInt32Array()}, o, sel, "Bevel")
	out["skipped"] = skipped
	return out


## One edge a-b bevelled in place: false - it couldn't be (a face of it isn't a plain quad side).
static func _bevel_edge(o: Dictionary, a: int, b: int, width: float, segs: int) -> bool:
	var near := {a: [], b: []}   # each end: the cut points next to it (one a face)
	var ef: Dictionary = ECO.adj(o)["edge_faces"]
	var first_faces: PackedInt32Array = ef[ECO.ekey(a, b)]
	var other := _side_at(o, first_faces[0], a, b)
	if other.x < 0:
		return false
	var got := _cut_beside(o, a, b, other.x, other.y, width)
	if got.is_empty():
		return false
	near[a].append(got[0])
	near[b].append(got[1])
	# the second face: the one of a-b that doesn't hold the first cut's point
	ef = ECO.adj(o)["edge_faces"]
	var fs: PackedInt32Array = ef.get(ECO.ekey(a, b), PackedInt32Array())
	var f: PackedInt32Array = o["f"]
	var second := -1
	for fi in fs:
		var cs := f.slice(fi * 4, fi * 4 + 4)
		if not cs.has(got[0]):
			second = fi
	if second < 0:
		return false
	var other2 := _side_at(o, second, a, b)
	if other2.x < 0:
		return false
	var got2 := _cut_beside(o, a, b, other2.x, other2.y, width)
	if got2.is_empty():
		return false
	near[a].append(got2[0])
	near[b].append(got2[1])
	var p: PackedVector3Array = o["p"]
	for q: int in [a, b]:
		var q1: Vector3 = p[near[q][0]]
		var q2: Vector3 = p[near[q][1]]
		var c := p[q]
		if segs == 1:
			p[q] = (q1 + q2) * 0.5
		else:
			# (the quarter-round: a quadratic through q1, the corner, q2 - its middle the point, its quarters on the arcs)
			p[q] = q1 * 0.25 + c * 0.5 + q2 * 0.25
		o["p"] = p
		if segs > 1:
			var m1 := q1 * 0.5625 + c * 0.375 + q2 * 0.0625
			var m2 := q1 * 0.0625 + c * 0.375 + q2 * 0.5625
			ECO.set_edge(o, near[q][0], q, ECO.ARC, PackedVector3Array([m1]), 0)
			ECO.set_edge(o, q, near[q][1], ECO.ARC, PackedVector3Array([m2]), 0)
	return true


## Face `fi`'s sides beside edge a-b: Vector2i(the point after a away from b, the point after b away from a) - the
## ends of the sides at a and at b ((-1, -1): not a side of it).
static func _side_at(o: Dictionary, fi: int, a: int, b: int) -> Vector2i:
	var f: PackedInt32Array = o["f"]
	var cs := f.slice(fi * 4, fi * 4 + 4)
	var ia := cs.find(a)
	var ib := cs.find(b)
	if ia < 0 or ib < 0:
		return Vector2i(-1, -1)
	if (ia + 1) % 4 == ib:
		return Vector2i(cs[(ia + 3) % 4], cs[(ib + 1) % 4])
	if (ib + 1) % 4 == ia:
		return Vector2i(cs[(ia + 1) % 4], cs[(ib + 3) % 4])
	return Vector2i(-1, -1)


## The ring through side a-x cut `width` from a (the same share all along the ring): [the cut point by a, the one by b].
static func _cut_beside(o: Dictionary, a: int, b: int, x: int, y: int, width: float) -> Array:
	var p: PackedVector3Array = o["p"]
	var len_a := p[a].distance_to(p[x])
	if len_a < 1e-6:
		return []
	var t := clampf(width / len_a, 0.02, 0.45)
	var cut := U.cut_ring(o, Vector2i(a, x), PackedFloat32Array([t]))
	if cut.is_empty():
		return []
	var la: PackedInt32Array = cut["pts"].get(ECO.ekey(a, x), PackedInt32Array())
	var lb: PackedInt32Array = cut["pts"].get(ECO.ekey(b, y), PackedInt32Array())
	if la.size() != 3 or lb.size() != 3:
		return []
	return [la[1], lb[1]]
