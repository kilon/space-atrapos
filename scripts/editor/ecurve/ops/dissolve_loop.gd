extends RefCounted
## Dissolve edge loop (Alt+X): the edge loop through the picked edge taken out - its points removed, each pair of quads
## either side of a loop edge made one quad (the two edges through a removed point joined into one, curved through
## where the point was). Where that can't be done (a pole on the loop, a triangle or an n-gon beside it) - since
## 2026-12-18, n-gons allowed in every edit - the faces either side of the loop's edges are merged instead (U.merge_across:
## n-gons where they must be), the loop's points left mid-side taken out.
##   run(o, sel, {edge: Vector2i (else the first selected)}) -> {o, sel, error}

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const ECO := U.ECO


static func run(o: Dictionary, sel: Dictionary, args := {}) -> Dictionary:
	var r := _quads(o, sel, args)
	if str(r["error"]) == "" or str(r["error"]).begins_with("Dissolve loop: pick"):
		return r
	var e: Variant = args.get("edge")
	if not e is Vector2i:
		e = U.edges_of(o, sel)[0]
	return ngon_way(o, sel, U.edge_loop(o, e.x, e.y), r)


## The loop's edges merged across (n-gons allowed): the faster quad way's refusal `quad_r` given back if even this fails.
static func ngon_way(o: Dictionary, sel: Dictionary, lp: Dictionary, quad_r: Dictionary) -> Dictionary:
	var pts: PackedInt32Array = lp["pts"]
	var closed: bool = lp["closed"]
	var edges: Array = []
	for i in (pts.size() if closed else pts.size() - 1):
		edges.append(ECO.ekey(pts[i], pts[(i + 1) % pts.size()]))
	var w := ECO.copy(o)
	var pp: PackedVector3Array = o["p"]
	var at: Array = []
	for q in pts:
		at.append(pp[q])
	if U.merge_across(w, edges) == 0:
		return quad_r
	var cand := {}
	var wp: PackedVector3Array = w["p"]
	for i in wp.size():
		if at.has(wp[i]):
			cand[i] = true
	U.strip_two_valent(w, cand)
	return U.checked(w, U.sel_empty(), o, sel, "Dissolve loop")


static func _quads(o: Dictionary, sel: Dictionary, args := {}) -> Dictionary:
	var e: Variant = args.get("edge")
	if not e is Vector2i:
		var es := U.edges_of(o, sel)
		if es.is_empty():
			return U.fail(o, sel, "Dissolve loop: pick an edge first")
		e = es[0]
	var lp := U.edge_loop(o, e.x, e.y)
	var pts: PackedInt32Array = lp["pts"]
	var closed: bool = lp["closed"]
	var ad := ECO.adj(o)
	var ef: Dictionary = ad["edge_faces"]
	var f: PackedInt32Array = o["f"]
	var loop_edges: Array = []
	for i in (pts.size() if closed else pts.size() - 1):
		loop_edges.append(Vector2i(pts[i], pts[(i + 1) % pts.size()]))
	var on_loop := {}
	for q in pts:
		on_loop[q] = true
	var loop_faces := {}
	for le: Vector2i in loop_edges:
		var fs: PackedInt32Array = ef.get(ECO.ekey(le.x, le.y), PackedInt32Array())
		if fs.size() != 2:
			return U.fail(o, sel, "Dissolve loop: refused - edge %d-%d is on an open rim" % [le.x, le.y])
		if fs[0] >= ECO.face_count(o) or fs[1] >= ECO.face_count(o):
			return U.fail(o, sel, "Dissolve loop: refused - edge %d-%d is on a triangle or an n-gon" % [le.x, le.y])
		for fi in fs:
			loop_faces[fi] = true
	for q in pts:
		for fi in (ad["point_faces"][q] as PackedInt32Array):
			if not loop_faces.has(fi):
				return U.fail(o, sel, "Dissolve loop: refused - point %d is a pole (other faces round it: an n-gon would be left)" % q)
	var w := ECO.copy(o)
	var p: PackedVector3Array = w["p"]
	var made: Array = []
	var bends := {}   # new edge key -> [from, through, to]
	for le: Vector2i in loop_edges:
		var fs: PackedInt32Array = ef[ECO.ekey(le.x, le.y)]
		var F := _from_side(f, fs[0], le.x, le.y)
		var G := _from_side(f, fs[1], le.y, le.x)
		if F.is_empty() or G.is_empty():
			F = _from_side(f, fs[1], le.x, le.y)
			G = _from_side(f, fs[0], le.y, le.x)
		if F.is_empty() or G.is_empty():
			return U.fail(o, sel, "Dissolve loop: refused - the faces at edge %d-%d aren't wound alike" % [le.x, le.y])
		# F = [x, y, u, v], G = [y, x, g2, g3]: the quad left is [u, v, g2, g3]
		var q := [F[2], F[3], G[2], G[3]]
		for c in q:
			if on_loop.has(c):
				return U.fail(o, sel, "Dissolve loop: refused - the loop runs beside itself at point %d" % c)
		made.append([q, (o["fm"] as PackedInt32Array)[fs[0]], fs[0]])
		bends[ECO.ekey(F[3], G[2])] = [F[3], le.x, G[2]]
		bends[ECO.ekey(G[3], F[2])] = [G[3], le.y, F[2]]
	U.remove_faces(w, loop_faces)
	for m: Array in made:
		var q: Array = m[0]
		ECO.add_face(w, q[0], q[1], q[2], q[3], m[1])
	for k: Vector2i in bends:
		var b: Array = bends[k]
		var a: Vector3 = p[b[0]]
		var mid: Vector3 = p[b[1]]
		var c: Vector3 = p[b[2]]
		if _off_line(a, mid, c) > 1e-5:
			var h := (mid * 8.0 - a - c) / 6.0   # (a cubic through `mid` at its half way: both handles there)
			ECO.set_edge(w, b[0], b[2], ECO.BEZIER, PackedVector3Array([h, h]), 0)
	U.drop_dead_edges(w)
	U.compact(w)
	return U.checked(w, U.sel_empty(), o, sel, "Dissolve loop")


## Face fi's corners turned to start a -> b ([] - it doesn't run a -> b).
static func _from_side(f: PackedInt32Array, fi: int, a: int, b: int) -> Array:
	for s in 4:
		if f[fi * 4 + s] == a and f[fi * 4 + (s + 1) % 4] == b:
			return [f[fi * 4 + s], f[fi * 4 + (s + 1) % 4], f[fi * 4 + (s + 2) % 4], f[fi * 4 + (s + 3) % 4]]
	return []


static func _off_line(a: Vector3, m: Vector3, c: Vector3) -> float:
	var d := c - a
	if d.length() < 1e-9:
		return m.distance_to(a)
	var t := clampf((m - a).dot(d) / d.length_squared(), 0.0, 1.0)
	return m.distance_to(a + d * t)
