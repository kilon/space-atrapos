extends RefCounted
## Bevel edges (Ctrl+B): each picked edge between two faces gets a chamfer strip - two loop cuts run parallel to it,
## `width` metres either side (through the rings of its two faces, so every face stays a quad and the corners get
## their quad patches by themselves), then the edge's points moved in: `segments` 1 a flat chamfer, 2 or more a
## round one (the edge's points on the quarter-round, the strip's edges arcs - the object's level makes the steps).
## An edge beside a triangle or an n-gon (since 2026-12-18 - n-gons allowed in every edit) is chamfered where it is
## instead (_bevel_any: a strip of one quad along it, its ends' faces given the new points - n-gons where they must
## be, a small cap at an end met by more faces); flat (segments ignored there).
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
	var w := ECO.copy(o)
	var skipped := 0
	var done_pts := PackedInt32Array()
	for k: Vector2i in edges:
		var ef: Dictionary = ECO.adj(w)["edge_faces"]
		if not ef.has(k) or (ef[k] as PackedInt32Array).size() != 2:
			skipped += 1
			continue
		var fs: PackedInt32Array = ef[k]
		var quads := fs[0] < ECO.face_count(w) and fs[1] < ECO.face_count(w)
		if not (quads and _bevel_edge(w, k.x, k.y, width, segs)) and not _bevel_any(w, k.x, k.y, width):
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


## One edge a-b chamfered locally, whatever its faces' corner counts (2026-12-18): beside each end v a point on each
## of the two faces' other sides at v (`width` along), each face given its new point in place of v, a quad strip along
## a-b; v's faces round the far side given both new points (one face: v taken out of it; more: a triangle cap closes
## the gap; none: v goes). False - it couldn't be.
static func _bevel_any(o: Dictionary, a: int, b: int, width: float) -> bool:
	var ef: Dictionary = ECO.adj(o)["edge_faces"]
	var fs: PackedInt32Array = ef.get(ECO.ekey(a, b), PackedInt32Array())
	if fs.size() != 2:
		return false
	# (F1 runs a -> b, F2 b -> a)
	var r0 := ECO.ring(o, fs[0])
	var i0 := r0.find(a)
	var f1 := fs[0] if r0[(i0 + 1) % r0.size()] == b else fs[1]
	var f2 := fs[1] if f1 == fs[0] else fs[0]
	var made := {}   # end -> [point on F1's side, point on F2's side]
	for v: int in [a, b]:
		var w := b if v == a else a
		var pair := []
		for fi in [f1, f2]:
			var c := ECO.ring(o, fi)
			var iv := c.find(v)
			var nx := c[(iv + 1) % c.size()]
			var pv := c[(iv + c.size() - 1) % c.size()]
			var x := pv if nx == w else nx
			var p: PackedVector3Array = o["p"]
			var ln := p[v].distance_to(p[x])
			if ln < 1e-6:
				return false
			pair.append([x, clampf(width / ln, 0.02, 0.45)])
		made[v] = pair
	# the cuts (each side v-x split at its share; a side both ends share - a triangle's third - split once each way)
	var pts := {}
	var newp := {}
	for v: int in [a, b]:
		var got := []
		for xt: Array in made[v]:
			var x: int = xt[0]
			var m := U.split_edge_mid(o, v, x, float(xt[1]))
			got.append(m)
			var k := ECO.ekey(v, x)
			if pts.has(k):
				var l: PackedInt32Array = pts[k]
				# (already split from the other end: v, m2.. x -> put m next to v)
				if l[0] == v:
					l.insert(1, m)
				else:
					l.insert(l.size() - 1, m)
				pts[k] = l
			else:
				pts[k] = PackedInt32Array([v, m, x])
		newp[v] = got
	# faces: F1 / F2 take the new points in place of v; others on a split side gain it as a corner
	var all := ECO.rings(o)
	var change := {}
	for fi in all.size():
		var c: PackedInt32Array = all[fi]
		var r := PackedInt32Array()
		for i in c.size():
			var q := c[i]
			var q2 := c[(i + 1) % c.size()]
			if (fi == f1 or fi == f2) and newp.has(q):
				r.append(newp[q][0 if fi == f1 else 1])
			else:
				r.append(q)
			var k := ECO.ekey(q, q2)
			if pts.has(k) and fi != f1 and fi != f2:
				var l: PackedInt32Array = (pts[k] as PackedInt32Array).duplicate()
				if l[0] != q:
					l.reverse()
				for j in range(1, l.size() - 1):
					r.append(l[j])
			elif pts.has(k) and (fi == f1 or fi == f2):
				# (F1 / F2's own side at the other end of a split side - a triangle: the points between)
				var l: PackedInt32Array = (pts[k] as PackedInt32Array).duplicate()
				if l[0] != q:
					l.reverse()
				for j in range(1, l.size() - 1):
					var mid := l[j]
					if mid != newp[a][0 if fi == f1 else 1] and mid != newp[b][0 if fi == f1 else 1] and not (newp.has(q) and (newp[q] as Array).has(mid)) and not (newp.has(q2) and (newp[q2] as Array).has(mid)):
						r.append(mid)
		change[fi] = r
	# the strip: F1 holds a1 -> b1, F2 b2 -> a2
	var a1: int = newp[a][0]
	var a2: int = newp[a][1]
	var b1: int = newp[b][0]
	var b2: int = newp[b][1]
	var slot := ECO.face_slot(o, f1)
	var added := [[PackedInt32Array([b1, a1, a2, b2]), slot]]
	# each end: the faces round v besides F1 / F2
	for v: int in [a, b]:
		var others: Array = []
		for fi in all.size():
			if fi != f1 and fi != f2 and (change[fi] as PackedInt32Array).has(v):
				others.append(fi)
		var v1: int = newp[v][0]
		var v2: int = newp[v][1]
		if others.size() == 1:
			# (one face: v out of it - it runs v1, v2 there instead)
			var c: PackedInt32Array = change[others[0]]
			var r := PackedInt32Array()
			for q in c:
				if q != v:
					r.append(q)
			change[others[0]] = r
		elif others.size() >= 2:
			# (a cap: wound so its sides run against the strip's end and the faces' new sides)
			var cap := PackedInt32Array([v, v2, v1]) if v == a else PackedInt32Array([v, v1, v2])
			added.append([cap, slot])
	U.set_faces(o, change, added)
	U.compact(o)
	return true
