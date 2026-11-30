extends "res://scripts/editor/mesh/edge_net/net_caps.gd"
## EdgeNet 3/7 - a moved mesh tidied and settled: slivers collapsed, bends split, seams closed, facing made one way,
## shading, and the blend weights that move a face smoothly with its edges.
## EdgeNet is one class in a chain of files, each extending the one before: edge_net/net_trace < net_caps <
## net_tidy < net_quads < net_fill < net_rims < edge_net.gd. Call it all through edge_net.gd (EdgeNet / EN);
## a function may call any in its own file or the files below it. The settings (static vars) are in net_trace.

## (settling) Slivers cleared: points closer than `collapse` to a neighbour merged into it (an edge or
## corner point kept over an inner one, a curve's point only into one on the same curves - nothing
## turned over), then thin triangles lying flat beside a neighbour turned to their best (edge flips,
## never across the solid's edges - `feat` taken afresh after the merges). {t, fv}.
static func tidy_mesh(v: PackedVector3Array, t_in: PackedInt32Array, fv_in: Array, chains: Array, now: Dictionary, collapse: float, ci_moved := {}, fair_rounds := 0) -> Dictionary:
	var t := t_in.duplicate()
	var fv := fv_in.duplicate(true)
	var on := {}
	for e in fv:
		if not on.has(int(e[0])):
			on[int(e[0])] = {}
		on[int(e[0])][int(e[1])] = true
	var tri_n := func(tt: PackedInt32Array, i: int) -> Vector3:
		return (v[tt[i + 2]] - v[tt[i]]).cross(v[tt[i + 1]] - v[tt[i]])
	# 1. merges
	for round_ in 4:
		var vt := {}
		for i in range(0, t.size(), 3):
			for j in 3:
				if not vt.has(t[i + j]):
					vt[t[i + j]] = []
				vt[t[i + j]].append(i)
		var gone := {}
		var into := {}
		for i in range(0, t.size(), 3):
			for j in 3:
				var a := t[i + j]
				var b := t[i + (j + 1) % 3]
				if gone.has(a) or gone.has(b) or into.has(a) or into.has(b) or a == b:
					continue
				if v[a].distance_to(v[b]) >= collapse:
					continue
				# (which one stays)
				var keep := a
				var drop := b
				var ca: Dictionary = on.get(a, {})
				var cb: Dictionary = on.get(b, {})
				var sub_ab := true
				for ci in cb:
					if not ca.has(ci):
						sub_ab = false
				var sub_ba := true
				for ci in ca:
					if not cb.has(ci):
						sub_ba = false
				if sub_ab:
					keep = a
					drop = b
				elif sub_ba:
					keep = b
					drop = a
				else:
					continue
				# (the mesh kept whole: the only points both have as neighbours the far corners of the two
				# triangles on their edge - else merging them would pinch it, an edge with three triangles)
				var ok := true
				var nk := {}
				var nd := {}
				var opp := {}
				for ti in vt[keep]:
					for k in 3:
						nk[t[ti + k]] = true
				for ti in vt[drop]:
					var has_k := false
					for k in 3:
						nd[t[ti + k]] = true
						if t[ti + k] == keep:
							has_k = true
					if has_k:
						for k in 3:
							if t[ti + k] != keep and t[ti + k] != drop:
								opp[t[ti + k]] = true
				for x in nd:
					if x != keep and x != drop and nk.has(x) and not opp.has(x):
						ok = false
						break
				if not ok:
					continue
				# (nothing turned over: every triangle at `drop` not holding `keep` keeps its facing)
				for ti in vt[drop]:
					var tr := PackedInt32Array([t[ti], t[ti + 1], t[ti + 2]])
					if keep in tr:
						continue
					var n0: Vector3 = tri_n.call(t, ti)
					var tt := t.duplicate()
					for k in 3:
						if tt[ti + k] == drop:
							tt[ti + k] = keep
					var n1: Vector3 = tri_n.call(tt, ti)
					if n0.length() > 1e-14 and n1.dot(n0) <= 0.0:
						ok = false
						break
				if not ok:
					continue
				gone[drop] = true
				into[keep] = true
				for ti in vt[drop]:
					for k in 3:
						if t[ti + k] == drop:
							t[ti + k] = keep
		if gone.is_empty():
			break
		var nt := PackedInt32Array()
		for i in range(0, t.size(), 3):
			if t[i] != t[i + 1] and t[i + 1] != t[i + 2] and t[i] != t[i + 2]:
				nt.append_array(PackedInt32Array([t[i], t[i + 1], t[i + 2]]))
		t = nt
		var nfv := []
		for e in fv:
			if not gone.has(int(e[0])):
				nfv.append(e)
		fv = nfv
	# 2. flips of slivers (within a face: nearly flat together, not across the solid's edges - those
	# joining neighbouring points of one curve; a chord skipping a point is no edge of the solid)
	var feat := {}
	var by_c := _by_chain(fv)
	for ci in by_c:
		var lst: Array = by_c[ci]
		for i in lst.size() - 1:
			feat[_pk(int(lst[i][1]), int(lst[i + 1][1]))] = true
		if ci < chains.size() and bool(chains[ci].get("closed", false)) and lst.size() > 2:
			feat[_pk(int(lst[lst.size() - 1][1]), int(lst[0][1]))] = true
	var by_n := {}
	for i in range(0, t.size(), 3):
		var nn: Vector3 = tri_n.call(t, i)
		for j in 3:
			var k := _pk(t[i + j], t[i + (j + 1) % 3])
			if not by_n.has(k):
				by_n[k] = []
			by_n[k].append(nn)
	for k in by_n:
		var ns: Array = by_n[k]
		if ns.size() == 2 and (ns[0] as Vector3).length() > 1e-14 and (ns[1] as Vector3).length() > 1e-14 and (ns[0] as Vector3).normalized().dot((ns[1] as Vector3).normalized()) < 0.7:
			feat[k] = true
	var min_ang := func(p0: Vector3, p1: Vector3, p2: Vector3) -> float:
		return minf((p1 - p0).angle_to(p2 - p0), minf((p0 - p1).angle_to(p2 - p1), (p0 - p2).angle_to(p1 - p2)))
	for round_ in 6:
		var by_e := {}
		for i in range(0, t.size(), 3):
			for j in 3:
				var k := _pk(t[i + j], t[i + (j + 1) % 3])
				if not by_e.has(k):
					by_e[k] = []
				by_e[k].append(i)
		var flipped := 0
		var touched := {}
		var made := {}
		for k in by_e:
			var ts: Array = by_e[k]
			if ts.size() != 2 or feat.has(k) or touched.has(ts[0]) or touched.has(ts[1]):
				continue
			var i0: int = ts[0]
			var i1: int = ts[1]
			var ab := _unpk(str(k))
			# (i0 as a -> b, its third c; i1's third d)
			var a := -1
			var b := -1
			var c := -1
			for j in 3:
				var x := t[i0 + j]
				var y := t[i0 + (j + 1) % 3]
				if (x == ab[0] and y == ab[1]) or (x == ab[1] and y == ab[0]):
					a = x
					b = y
					c = t[i0 + (j + 2) % 3]
			var d := -1
			for j in 3:
				if t[i1 + j] != a and t[i1 + j] != b:
					d = t[i1 + j]
			if c < 0 or d < 0 or c == d or by_e.has(_pk(c, d)) or made.has(_pk(c, d)):
				continue   # (c - d an edge already: turning onto it would give it three triangles)
			var n0: Vector3 = tri_n.call(t, i0)
			var n1: Vector3 = tri_n.call(t, i1)
			if n0.length() < 1e-14 or n1.length() < 1e-14 or n0.normalized().dot(n1.normalized()) < 0.9:
				continue
			var cur := minf(min_ang.call(v[a], v[b], v[c]), min_ang.call(v[b], v[a], v[d]))
			if cur > deg_to_rad(15.0):
				continue   # (no sliver here: a quad's two halves stay)
			var nw := minf(min_ang.call(v[a], v[d], v[c]), min_ang.call(v[d], v[b], v[c]))
			if nw <= cur * 1.2:
				continue
			# (the new pair c, a, d and c, d, b in i0's turn)
			var t0 := PackedInt32Array([a, d, c])
			var t1 := PackedInt32Array([d, b, c])
			var m0 := (v[t0[2]] - v[t0[0]]).cross(v[t0[1]] - v[t0[0]])
			var m1 := (v[t1[2]] - v[t1[0]]).cross(v[t1[1]] - v[t1[0]])
			if m0.dot(n0) <= 0.0 or m1.dot(n0) <= 0.0:
				continue
			for j in 3:
				t[i0 + j] = t0[j]
				t[i1 + j] = t1[j]
			touched[i0] = true
			made[_pk(c, d)] = true
			touched[i1] = true
			flipped += 1
		if flipped == 0:
			break
	# (lone triangles side by side made quads where turning their shared side does it)
	t = pair_quads(v, t, feat)
	# (points lying on the solid's edges but not counted as theirs - a column's end on a rim: held too)
	var held := _on_edges(v, t, fv, maxf(collapse * 0.25, 1e-4))
	# 3. the faces at reshaped edges faired: their inner points eased towards the middle of their
	# neighbours (each face shaped by its edges - no crease left where a bent edge pulled its first row)
	if fair_rounds > 0:
		var fx := held.duplicate()
		for e in fv:
			fx[int(e[0])] = true
		var nbr := {}
		for i in range(0, t.size(), 3):
			for j in 3:
				var x := t[i + j]
				if not nbr.has(x):
					nbr[x] = {}
				nbr[x][t[i + (j + 1) % 3]] = true
				nbr[x][t[i + (j + 2) % 3]] = true
		var near_moved := {}
		for e in fv:
			if ci_moved.has(int(e[1])):
				near_moved[int(e[0])] = 0
		# (the points within a few rings of a reshaped edge)
		var ring := near_moved.keys()
		for r in 12:
			var nxt := []
			for x in ring:
				for o in nbr.get(x, {}):
					if not near_moved.has(o):
						near_moved[o] = r + 1
						nxt.append(o)
			ring = nxt
		var vtf := {}
		for i in range(0, t.size(), 3):
			for j in 3:
				if not vtf.has(t[i + j]):
					vtf[t[i + j]] = []
				vtf[t[i + j]].append(i)
		# (each triangle's way out: as it faces - unless it's turned over against the triangles round its
		# corners: then theirs, so it's eased back; never one turned further round)
		var ring_n := {}
		for i in range(0, t.size(), 3):
			var nn := _tn(v, t, i)
			for j in 3:
				ring_n[t[i + j]] = (ring_n.get(t[i + j], Vector3.ZERO) as Vector3) + nn
		var ref_n := {}
		for i in range(0, t.size(), 3):
			var own := _tn(v, t, i).normalized()
			var rn: Vector3 = ((ring_n[t[i]] as Vector3) + ring_n[t[i + 1]] + ring_n[t[i + 2]]).normalized()
			ref_n[i] = own if own.dot(rn) > 0.0 else rn
		for it in fair_rounds:
			var vp := v.duplicate()   # (each round from the last one's points)
			for x in near_moved:
				if fx.has(x) or not nbr.has(x):
					continue
				var avg := Vector3.ZERO
				for o in nbr[x]:
					avg += vp[o]
				avg /= (nbr[x] as Dictionary).size()
				var was := v[x]
				var olds := []
				for i in vtf[x]:
					var n0 := _tn(v, t, i)
					olds.append(n0.normalized().dot(ref_n[i]) if n0.length() > 1e-14 else -1.0)
				v[x] = was.lerp(avg, 0.5)
				var k := 0
				for i in vtf[x]:
					var nn: Vector3 = _tn(v, t, i)
					if nn.length() < 1e-14 or nn.normalized().dot(ref_n[i]) < minf(0.85, float(olds[k])):
						v[x] = was   # (it would turn a triangle over - or further round from its way out: stays)
						break
					k += 1
	# 4. crumples smoothed: inner points where the triangles round them face very different ways (a face
	# pinched into a sharp corner) eased to the middle of their neighbours, a few rounds, never folding
	var fixed := held.duplicate()
	for e in fv:
		fixed[int(e[0])] = true
	var vt := {}
	var nb := {}
	for i in range(0, t.size(), 3):
		for j in 3:
			var x := t[i + j]
			if not vt.has(x):
				vt[x] = []
				nb[x] = {}
			vt[x].append(i)
			nb[x][t[i + (j + 1) % 3]] = true
			nb[x][t[i + (j + 2) % 3]] = true
	var c30 := cos(deg_to_rad(30.0))
	for round_ in 12:
		var moved_n := 0
		for x in vt:
			if fixed.has(x):
				continue
			var ns := []
			for i in vt[x]:
				var nn: Vector3 = _tn(v, t, i)
				if nn.length() > 1e-14:
					ns.append(nn.normalized())
			var crumpled := false
			for a in ns.size():
				for b in range(a + 1, ns.size()):
					if (ns[a] as Vector3).dot(ns[b]) < c30:
						crumpled = true
			if not crumpled:
				continue
			var avg := Vector3.ZERO
			for o in nb[x]:
				avg += v[o]
			avg /= (nb[x] as Dictionary).size()
			var was := v[x]
			var olds := []
			for i in vt[x]:
				olds.append(_tn(v, t, i))
			v[x] = was.lerp(avg, 0.7)
			var k := 0
			for i in vt[x]:
				if (_tn(v, t, i) as Vector3).dot(olds[k]) <= 0.0:
					v[x] = was
					break
				k += 1
			if v[x] != was:
				moved_n += 1
		if moved_n == 0:
			break
	return {"t": t, "fv": fv, "v": v}


## How many edges of triangles `t` ([[a, b, c]...]) have more than two triangles.
static func _crowded_edges(t: Array) -> int:
	var cnt := {}
	for tr in t:
		for j in 3:
			var k := _pk(int(tr[j]), int(tr[(j + 1) % 3]))
			cnt[k] = int(cnt.get(k, 0)) + 1
	var n := 0
	for k in cnt:
		if int(cnt[k]) > 2:
			n += 1
	return n


## Triangle `i`'s (its first index in `t`) facing, as long as twice its area.
static func _tn(v: PackedVector3Array, t: PackedInt32Array, i: int) -> Vector3:
	return (v[t[i + 2]] - v[t[i]]).cross(v[t[i + 1]] - v[t[i]])


## The mesh's points (used by `t`) lying within `tol` of a segment between neighbouring points of one
## of the solid's edges (fv) - on an edge without being one of its points. {vertex: true}.
static func _on_edges(v: PackedVector3Array, t: PackedInt32Array, fv: Array, tol: float) -> Dictionary:
	var isfv := {}
	for e in fv:
		isfv[int(e[0])] = true
	var by_c := _by_chain(fv)
	var segs := []
	for ci in by_c:
		var lst: Array = by_c[ci]
		for i in lst.size() - 1:
			segs.append([v[int(lst[i][1])], v[int(lst[i + 1][1])]])
	var cell := 0.05
	var grid := {}
	for si in segs.size():
		var a: Vector3 = segs[si][0]
		var b: Vector3 = segs[si][1]
		var lo := Vector3i((a.min(b) / cell).floor())
		var hi := Vector3i((a.max(b) / cell).floor())
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				for z in range(lo.z, hi.z + 1):
					var k := Vector3i(x, y, z)
					if not grid.has(k):
						grid[k] = []
					grid[k].append(si)
	var used := {}
	for i in t:
		used[i] = true
	var out := {}
	for x in used:
		if isfv.has(x):
			continue
		var k := Vector3i((v[x] / cell).floor())
		for si in grid.get(k, []):
			if Geometry3D.get_closest_point_to_segment(v[x], segs[si][0], segs[si][1]).distance_to(v[x]) < tol:
				out[x] = true
				break
	return out


## A baked solid's mesh settled after an edit (when the drag's let go) - the shape as it's now, made fine
## enough again, quads kept: where it bends more than `max_deg` between neighbouring quads, those quads
## split, each into four quads (each triangle into four), the new points on the curved surface (edge
## points on their curves), the triangles beyond the patch fanned to meet it - not below `min_len`.
## (Its points aren't moved: the smooth solve already spreads them evenly, each column straight.) `v` - the points
## where they are now, `t` the triangles, `fv` - [vertex, chain, place along it], `now`: chain id -> its
## curve now. {v, t, fv}.
static func settle(v_in: PackedVector3Array, t_in: PackedInt32Array, fv_in: Array, chains: Array, now: Dictionary, max_deg := 20.0, min_len := 0.01, moved := {}, L := 0.05) -> Dictionary:
	var v := []
	for q in v_in:
		v.append(q)
	var t := []
	for i in range(0, t_in.size(), 3):
		t.append([t_in[i], t_in[i + 1], t_in[i + 2]])
	var fv := fv_in.duplicate(true)
	# the faces at the edges reshaped: each made again as a grid for its shape now - kept only when the
	# mesh stays closed (else settled as it is)
	if not moved.is_empty():
		var mci := {}
		for ci in chains.size():
			if moved.has(int(chains[ci]["id"])):
				mci[ci] = true
		var v2 := v.duplicate()
		var t2 := t.duplicate(true)
		var fv2 := fv.duplicate(true)
		if _rebuild_faces(v2, t2, fv2, chains, now, _feat_now(v, t, fv, chains, now), mci, L):
			var vp2 := PackedVector3Array()
			for q in v2:
				vp2.append(q)
			var tp2 := PackedInt32Array()
			for tr in t2:
				tp2.append_array(PackedInt32Array(tr))
			var cs2 := close_seams(vp2, tp2, fv2)
			if not cs2.is_empty():
				tp2 = cs2["t"]
			if _open_edges(tp2) == 0:
				v = v2
				fv = cs2["fv"] if not cs2.is_empty() else fv2
				t = []
				for i in range(0, tp2.size(), 3):
					t.append([tp2[i], tp2[i + 1], tp2[i + 2]])
	# edges straying from their curves (a reshaped curve stretched its points apart): split through, a
	# loop cut across each - quads kept - till every edge segment lies within `fit` of its curve
	if not moved.is_empty():
		for level in 3:
			var seeds := _off_curve(v, t, fv, chains, now, moved, maxf(L * 0.04, 0.0015))
			if seeds.is_empty():
				break
			var keep := [v.duplicate(), t.duplicate(true), fv.duplicate(true)]
			var many0 := _crowded_edges(t)
			_split_bent(v, t, fv, chains, now, _feat_now(v, t, fv, chains, now), 180.0, 0.0, seeds)
			if _crowded_edges(t) > many0:
				# (a cut that left an edge with three triangles: undone - the mesh kept whole)
				v.assign(keep[0])
				t.assign(keep[1])
				fv.assign(keep[2])
				break
	# faces bending too much: split, quads into quads
	for level in (1 if max_deg < 179.0 else 0):
		var feat := _feat_now(v, t, fv, chains, now)
		var r := _split_bent(v, t, fv, chains, now, feat, max_deg, min_len)
		if not r:
			break
	# (edges two sides split differently: closed)
	var tp := PackedInt32Array()
	for tr in t:
		tp.append_array(PackedInt32Array(tr))
	var vp := PackedVector3Array()
	for q in v:
		vp.append(q)
	var cs := close_seams(vp, tp, fv)
	if not cs.is_empty():
		tp = cs["t"]
		fv = cs["fv"]
	# slivers cleared - near-coincident points merged, thin triangles turned (kept only if still closed)
	var cim := {}
	for ci in chains.size():
		if moved.has(int(chains[ci]["id"])):
			cim[ci] = true
	var td := tidy_mesh(vp.duplicate(), tp, fv, chains, now, L * 0.2, cim, 20)
	if _open_edges(td["t"]) == _open_edges(tp):
		tp = td["t"]
		fv = td["fv"]
		vp = td["v"]
	return {"v": vp, "t": tp, "fv": fv}


## The mesh's triangles all turned one way - outwards: from the triangle furthest out along X (facing
## +X), each neighbour turned to run their shared edge the other way round, across the whole closed
## mesh (each piece of it on its own). A copy of `t`.
static func orient(v: PackedVector3Array, t_in: PackedInt32Array) -> PackedInt32Array:
	var t := t_in.duplicate()
	var nt := t.size() / 3
	var by_edge := _tri_sides(t)
	var done := PackedByteArray()
	done.resize(nt)
	var order := range(nt)
	order.sort_custom(func(a, b): return (v[t[a * 3]] + v[t[a * 3 + 1]] + v[t[a * 3 + 2]]).x > (v[t[b * 3]] + v[t[b * 3 + 1]] + v[t[b * 3 + 2]]).x)
	for seed in order:
		if done[seed] == 1:
			continue
		# (the seed - furthest out of what's left: facing out along X)
		var sn := (v[t[seed * 3 + 2]] - v[t[seed * 3]]).cross(v[t[seed * 3 + 1]] - v[t[seed * 3]])
		if sn.x < 0.0:
			var x := t[seed * 3 + 1]
			t[seed * 3 + 1] = t[seed * 3 + 2]
			t[seed * 3 + 2] = x
		done[seed] = 1
		var todo := [seed]
		while not todo.is_empty():
			var ti: int = todo.pop_back()
			for j in 3:
				var a := t[ti * 3 + j]
				var b := t[ti * 3 + (j + 1) % 3]
				var nbs: Array = by_edge[_pk(a, b)]
				if nbs.size() != 2:
					continue   # (an edge with more than two: left as it is)
				for o in nbs:
					if o == ti or done[o] == 1:
						continue
					# (o must run b -> a)
					var runs_ab := false
					for k in 3:
						if t[o * 3 + k] == a and t[o * 3 + (k + 1) % 3] == b:
							runs_ab = true
					if runs_ab:
						var x := t[o * 3 + 1]
						t[o * 3 + 1] = t[o * 3 + 2]
						t[o * 3 + 2] = x
					done[o] = 1
					todo.append(o)
	return t


## Each triangle's face (flooded between the solid's edges `feat`) - for drawing a mesh as it is.
static func face_of(v: PackedVector3Array, t: PackedInt32Array, feat: Dictionary) -> PackedInt32Array:
	var nt := t.size() / 3
	var by_edge := _tri_sides(t)
	var face := PackedInt32Array()
	face.resize(nt)
	face.fill(-1)
	var nf := 0
	for t0 in nt:
		if face[t0] >= 0:
			continue
		var todo := [t0]
		face[t0] = nf
		while not todo.is_empty():
			var ti: int = todo.pop_back()
			for j in 3:
				var e := _pk(t[ti * 3 + j], t[ti * 3 + (j + 1) % 3])
				if feat.has(e):
					continue
				for o in by_edge[e]:
					if face[o] < 0:
						face[o] = nf
						todo.append(o)
		nf += 1
	return face


## How many edges of triangles `t` have a triangle on one side only (0: closed).
static func _open_edges(t: PackedInt32Array) -> int:
	var cnt := {}
	for i in range(0, t.size(), 3):
		for j in 3:
			var e := _pk(t[i + j], t[i + (j + 1) % 3])
			cnt[e] = int(cnt.get(e, 0)) + 1
	var n := 0
	for e in cnt:
		if int(cnt[e]) == 1:
			n += 1
	return n


## (settle) The mesh's edges along a reshaped curve whose middle strays more than `fit` from it: {key: true}.
static func _off_curve(v: Array, t: Array, fv: Array, chains: Array, now: Dictionary, moved: Dictionary, fit: float) -> Dictionary:
	var by_chain := {}
	for e in fv:
		var ci := int(e[1])
		if ci >= chains.size() or not moved.has(int(chains[ci]["id"])):
			continue
		if not by_chain.has(ci):
			by_chain[ci] = []
		by_chain[ci].append([float(e[2]), int(e[0])])
	var has_edge := {}
	for tr in t:
		for j in 3:
			has_edge[_pk(int(tr[j]), int(tr[(j + 1) % 3]))] = true
	var out := {}
	for ci in by_chain:
		var c: Dictionary = now.get(int(chains[ci]["id"]), {})
		if c.is_empty():
			continue
		var lst: Array = by_chain[ci]
		lst.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
		var closed := bool(chains[ci].get("closed", false))
		var n := lst.size()
		for i in (n if closed else n - 1):
			var a: Array = lst[i]
			var b: Array = lst[(i + 1) % n]
			var ta := float(a[0])
			var tb := float(b[0])
			if tb < ta:
				tb += 1.0
			var k := _pk(int(a[1]), int(b[1]))
			if not has_edge.has(k) or int(a[1]) == int(b[1]):
				continue
			var mid := ((v[a[1]] as Vector3) + (v[b[1]] as Vector3)) * 0.5
			var on := at(c, fposmod((ta + tb) * 0.5, 1.0 + 1e-9))
			if mid.distance_to(on) > fit:
				out[k] = true
	return out


## The solid's edges in the mesh as it is now (feature_edges against the curves now).
static func _feat_now(v: Array, t: Array, fv: Array, chains: Array, now: Dictionary) -> Dictionary:
	var vp := PackedVector3Array()
	for q in v:
		vp.append(q)
	var tp := PackedInt32Array()
	for tr in t:
		tp.append_array(PackedInt32Array(tr))
	var old := {}
	for ci in chains.size():
		var id := int(chains[ci]["id"])
		if now.has(id):
			old[id] = now[id]
	return feature_edges(vp, tp, fv, chains, old)


## (settle) Where neighbouring quads bend more than `max_deg` across the edge between them: a loop cut
## along each of the two strips of quads running beside that edge - every quad in a strip split in two
## (four where two cuts cross), the cut carried from quad to quad through the edges it splits, across
## the solid's edges too, till it closes or meets a triangle (that one fanned from the new point). New
## points on the curved surface, on the curve where an edge of the solid's is cut. Not where the quads
## are already shorter than `min_len`. Changes `v`, `t`, `fv`; true - something was cut.
static func _split_bent(v: Array, t: Array, fv: Array, chains: Array, now: Dictionary, feat: Dictionary, max_deg: float, min_len: float, seeds := {}) -> bool:
	var nt := t.size()
	var by_edge := {}
	for i in nt:
		for j in 3:
			var e := _pk(int(t[i][j]), int(t[i][(j + 1) % 3]))
			if not by_edge.has(e):
				by_edge[e] = []
			by_edge[e].append(i)
	var tn := []
	for i in nt:
		var tr: Array = t[i]
		tn.append(((v[tr[2]] as Vector3) - v[tr[0]]).cross((v[tr[1]] as Vector3) - v[tr[0]]))
	# quads: two triangles sharing each one's longest edge, nearly flat together - corners in their turn
	var quads := []   # [c0, c1, c2, c3]
	var quad_of := {}   # triangle -> quad
	var longest := []
	for i in nt:
		var tr: Array = t[i]
		var lk := ""
		var ll := -1.0
		for j in 3:
			var l := (v[tr[j]] as Vector3).distance_to(v[tr[(j + 1) % 3]])
			if l > ll:
				ll = l
				lk = _pk(int(tr[j]), int(tr[(j + 1) % 3]))
		longest.append(lk)
	for i in nt:
		if quad_of.has(i):
			continue
		var ts: Array = by_edge[longest[i]]
		if ts.size() != 2:
			continue
		var o: int = ts[0] if ts[1] == i else ts[1]
		if quad_of.has(o) or longest[o] != longest[i]:
			continue
		var n1: Vector3 = tn[i]
		var n2: Vector3 = tn[o]
		if n1.length() < 1e-14 or n2.length() < 1e-14 or n1.normalized().dot(n2.normalized()) < 0.85:
			continue
		var tr: Array = t[i]
		# i runs a -> b on the diagonal, its third c; o's third d: the quad a, d, b, c
		var a2: int = -1
		var b2: int = -1
		for j in 3:
			var x: int = tr[j]
			var y: int = tr[(j + 1) % 3]
			if _pk(x, y) == longest[i]:
				a2 = x
				b2 = y
		var c := -1
		for x in tr:
			if x != a2 and x != b2:
				c = x
		var d := -1
		for x in t[o]:
			if x != a2 and x != b2:
				d = x
		quads.append([a2, d, b2, c])
		quad_of[i] = quads.size() - 1
		quad_of[o] = quads.size() - 1
	var qn := []   # each quad's facing
	for q in quads:
		qn.append(((v[q[2]] as Vector3) - v[q[0]]).cross((v[q[3]] as Vector3) - v[q[1]]))
	var qside := {}   # quad side (edge key) -> [quad indices]
	for qi in quads.size():
		var q: Array = quads[qi]
		for j in 4:
			var e := _pk(int(q[j]), int(q[(j + 1) % 4]))
			if not qside.has(e):
				qside[e] = []
			qside[e].append(qi)
	# the cuts: for each bent side between two quads, the strips beside it - each quad cut across the
	# pair of its sides that meet that side
	var cos_max := cos(deg_to_rad(max_deg))
	var cut := {}   # quad -> {0: across sides 0 and 2, 1: across sides 1 and 3}
	var todo := []
	# (seeded: the edges given split - the cut runs through each, across its quads)
	for e in seeds:
		for qi in qside.get(e, []):
			var q: Array = quads[qi]
			for k in 4:
				if _pk(int(q[k]), int(q[(k + 1) % 4])) == str(e):
					todo.append([qi, k % 2])
	for e in (qside if seeds.is_empty() else {}):
		var qs: Array = qside[e]
		if qs.size() != 2:
			continue
		var n1: Vector3 = qn[qs[0]]
		var n2: Vector3 = qn[qs[1]]
		if n1.length() < 1e-14 or n2.length() < 1e-14:
			continue
		var dd := n1.normalized().dot(n2.normalized())
		if dd >= cos_max or dd < -0.2:
			continue
		var ab := _unpk(str(e))
		if (v[ab[0]] as Vector3).distance_to(v[ab[1]]) < min_len * 2.0:
			continue
		for qi in qs:
			var q: Array = quads[qi]
			var j := 0
			for k in 4:
				if _pk(int(q[k]), int(q[(k + 1) % 4])) == str(e):
					j = k
			# (the side `e` is side j: the cut runs beside it, across sides j+1 and j+3)
			todo.append([qi, (j + 1) % 2])
	if todo.is_empty():
		return false
	var split_e := {}   # edge key -> true: gets a new point
	var guard := 0
	while not todo.is_empty() and guard < 20000:
		guard += 1
		var it: Array = todo.pop_back()
		var qi: int = it[0]
		var dirn: int = it[1]
		if not cut.has(qi):
			cut[qi] = {}
		if (cut[qi] as Dictionary).has(dirn):
			continue
		cut[qi][dirn] = true
		var q: Array = quads[qi]
		# its sides dirn and dirn+2 split - the cut goes on through each into the quad beyond
		for k in [dirn, dirn + 2]:
			var e := _pk(int(q[k]), int(q[(k + 1) % 4]))
			split_e[e] = true
			for o in qside.get(e, []):
				if o == qi:
					continue
				var oq: Array = quads[o]
				for kk in 4:
					if _pk(int(oq[kk]), int(oq[(kk + 1) % 4])) == e:
						todo.append([o, kk % 2])
	if seeds.is_empty() and quads.size() > 0 and cut.size() > quads.size() / 2:
		return false   # (bends all over: creases, not curvature - left as it is)
	if not seeds.is_empty():
		# (a seed edge with no quad on it - beside a triangle: split all the same, its triangles fanned)
		for e in seeds:
			split_e[e] = true
	# smooth normals at the points of the quads cut (for points on the curved surface)
	var vn := {}
	for qi in cut:
		for x in quads[qi]:
			vn[x] = (vn.get(x, Vector3.ZERO) as Vector3) + (qn[qi] as Vector3)
	var on_chain := {}
	for e in fv:
		if not on_chain.has(int(e[0])):
			on_chain[int(e[0])] = {}
		on_chain[int(e[0])][int(e[1])] = float(e[2])
	var mids := {}
	for ek in split_e:
		var ab := _unpk(str(ek))
		var a: int = ab[0]
		var b: int = ab[1]
		var pa: Vector3 = v[a]
		var pb: Vector3 = v[b]
		var q := (pa + pb) * 0.5
		var put := []
		var shared := false
		if on_chain.has(a) and on_chain.has(b):
			for ci in on_chain[a]:
				if (on_chain[b] as Dictionary).has(ci):
					shared = true
		if shared:
			for ci in on_chain[a]:
				if not (on_chain[b] as Dictionary).has(ci):
					continue
				var ta: float = on_chain[a][ci]
				var tb: float = on_chain[b][ci]
				if absf(ta - tb) > 0.5:
					if ta < tb:
						ta += 1.0
					else:
						tb += 1.0
				var tm := fposmod((ta + tb) * 0.5, 1.0 + 1e-9)
				var id := int(chains[ci]["id"])
				if now.has(id):
					q = at(now[id], tm)
				put.append([ci, tm])
				break
		elif not feat.has(ek) and not on_chain.has(a) and not on_chain.has(b):
			# (inside a face, away from its edges: on the curved surface - by an edge, straight)
			var na: Vector3 = vn.get(a, Vector3.ZERO)
			var nb2: Vector3 = vn.get(b, Vector3.ZERO)
			if na.length() > 1e-14 and nb2.length() > 1e-14:
				na = na.normalized()
				nb2 = nb2.normalized()
				var nm := na + nb2
				if nm.length() > 1e-9:
					q += nm.normalized() * ((pb - pa).dot(na - nb2) / 8.0)
		v.append(q)
		mids[ek] = v.size() - 1
		for pf in put:
			fv.append([v.size() - 1, pf[0], pf[1]])
	# the new triangles
	var out := []
	var done_t := {}
	for qi in quads.size():
		var q: Array = quads[qi]
		var m := []
		for k in 4:
			m.append(mids.get(_pk(int(q[k]), int(q[(k + 1) % 4])), -1))
		var nsplit := 0
		for x in m:
			if x >= 0:
				nsplit += 1
		if nsplit == 0:
			continue
		var quads_new := []
		if m[0] >= 0 and m[2] >= 0 and m[1] >= 0 and m[3] >= 0:
			v.append(((v[m[0]] as Vector3) + v[m[1]] + v[m[2]] + v[m[3]]) * 0.25)
			var ctr := v.size() - 1
			quads_new = [[q[0], m[0], ctr, m[3]], [m[0], q[1], m[1], ctr], [ctr, m[1], q[2], m[2]], [m[3], ctr, m[2], q[3]]]
		elif m[0] >= 0 and m[2] >= 0 and m[1] < 0 and m[3] < 0:
			quads_new = [[q[0], m[0], m[2], q[3]], [m[0], q[1], q[2], m[2]]]
		elif m[1] >= 0 and m[3] >= 0 and m[0] < 0 and m[2] < 0:
			quads_new = [[q[0], q[1], m[1], m[3]], [m[3], m[1], q[2], q[3]]]
		else:
			continue   # (an odd split: its triangles fanned below)
		for sq in quads_new:
			out.append([sq[0], sq[1], sq[2]])
			out.append([sq[0], sq[2], sq[3]])
		# (this quad's two triangles replaced)
		for ti in by_edge[_pk(int(q[0]), int(q[2]))]:
			done_t[ti] = true
	# every other triangle: as it was, or fanned from the new points on its sides
	var keep := []
	for ti in nt:
		if done_t.has(ti):
			continue
		var tr: Array = t[ti]
		var ring := []
		for j in 3:
			ring.append(tr[j])
			var ek := _pk(int(tr[j]), int(tr[(j + 1) % 3]))
			if mids.has(ek):
				ring.append(mids[ek])
		if ring.size() == 3:
			keep.append(tr)
			continue
		var start := 0
		for j in ring.size():
			if not ring[j] in tr:
				start = j
				break
		for k in range(1, ring.size() - 1):
			keep.append([ring[start], ring[(start + k) % ring.size()], ring[(start + k + 1) % ring.size()]])
	t.clear()
	t.append_array(keep)
	t.append_array(out)
	return true


## Mesh points `pv` (moved from `v0`) with any triangle turned over (against how it faced in `v0`)
## untangled: the inner points (not in `fixed`) round each such triangle eased towards the middle of
## their neighbours till they all face right again (or a few rounds have gone). Changes `pv` in place
## (returns it).
static func untangle(pv: PackedVector3Array, v0: PackedVector3Array, t: PackedInt32Array, nb: Array, fixed: Dictionary) -> PackedVector3Array:
	var vt := {}
	for i in range(0, t.size(), 3):
		for j in 3:
			if not vt.has(t[i + j]):
				vt[t[i + j]] = []
			vt[t[i + j]].append(i)
	for round_ in 30:
		var bad := {}
		for i in range(0, t.size(), 3):
			var n0 := (v0[t[i + 2]] - v0[t[i]]).cross(v0[t[i + 1]] - v0[t[i]])
			var n1 := (pv[t[i + 2]] - pv[t[i]]).cross(pv[t[i + 1]] - pv[t[i]])
			if n0.length_squared() > 1e-20 and n1.dot(n0) <= 0.0:
				for j in 3:
					var vi := t[i + j]
					if not fixed.has(vi):
						bad[vi] = true
					for o in nb[vi]:
						if not fixed.has(o):
							bad[o] = true   # (and the ring round it - room to move)
		if bad.is_empty():
			break
		for it in 4:
			for vi in bad:
				var n: PackedInt32Array = nb[vi]
				if n.is_empty():
					continue
				var s := Vector3.ZERO
				for o in n:
					s += pv[o]
				pv[vi] = pv[vi].lerp(s / n.size(), 0.6 if round_ < 10 else 1.0)
	return pv


## (after untangle) Triangles still turned over - a rim point slid past its neighbours - fixed by turning
## the edge they share with a neighbour of the same face, when both then face right. {t, face} - the
## triangles to draw and each one's face (`t` itself when nothing's turned).
static func flip_fix(pv: PackedVector3Array, v0: PackedVector3Array, t: PackedInt32Array, face: PackedInt32Array) -> Dictionary:
	var bad := []
	var nt := t.size() / 3
	var n0s := []
	for i in nt:
		var n0 := (v0[t[i * 3 + 2]] - v0[t[i * 3]]).cross(v0[t[i * 3 + 1]] - v0[t[i * 3]])
		n0s.append(n0)
		var n1 := (pv[t[i * 3 + 2]] - pv[t[i * 3]]).cross(pv[t[i * 3 + 1]] - pv[t[i * 3]])
		if n0.length_squared() > 1e-20 and n1.dot(n0) <= 0.0:
			bad.append(i)
	if bad.is_empty():
		return {"t": t, "face": face}
	var out := t.duplicate()
	var by_edge := _tri_sides(out)
	var faces := face.duplicate()
	for i in bad:
		for j in 3:
			var a := out[i * 3 + j]
			var b := out[i * 3 + (j + 1) % 3]
			var c := out[i * 3 + (j + 2) % 3]
			var other := -1
			for o in by_edge.get(_pk(a, b), []):
				if o != i and (faces.is_empty() or faces[o] == faces[i]):
					other = o
			if other < 0:
				continue
			var d := -1
			for k in 3:
				var x := out[other * 3 + k]
				if x != a and x != b:
					d = x
			if d < 0:
				continue
			# (a -> b in i: the pair becomes c, a, d and c, d, b - the same turn)
			var nref: Vector3 = n0s[i]
			var t1 := [c, a, d]
			var t2 := [c, d, b]
			var ok := true
			for tr in [t1, t2]:
				var nn := (pv[tr[2]] - pv[tr[0]]).cross(pv[tr[1]] - pv[tr[0]])
				if nn.dot(nref) <= 0.0:
					ok = false
			if not ok:
				continue
			for k in 3:
				out[i * 3 + k] = t1[k]
				out[other * 3 + k] = t2[k]
			break
	return {"t": out, "face": faces}


## The mesh made whole where two sides of an edge have their points in different places (one side's
## point lying on the other's edge - a crack once it moves): each such edge's triangle split at those
## points; first any two points in one place made one (`fv` - the edge points - kept right). {t, fv},
## or {} - nothing to close.
static func close_seams(v: PackedVector3Array, t_in: PackedInt32Array, fv_in := []) -> Dictionary:
	var t := t_in.duplicate()
	var fv := fv_in.duplicate(true)
	var changed := false
	# (two points in one place - each side its own: one)
	var keep := {}
	var remap := {}
	for i in t.size():
		var k := key(v[t[i]])
		if not keep.has(k):
			keep[k] = t[i]
		elif keep[k] != t[i]:
			remap[t[i]] = keep[k]
	if not remap.is_empty():
		for i in t.size():
			if remap.has(t[i]):
				t[i] = remap[t[i]]
		var seen := {}
		var nfv := []
		for e in fv:
			var vi := int(e[0])
			if remap.has(vi):
				vi = remap[vi]
			var sk := "%d:%d" % [vi, int(e[1])]
			if seen.has(sk):
				continue
			seen[sk] = true
			nfv.append([vi, e[1], e[2]])
		fv = nfv
		# (no triangle left with a point twice)
		var nt0 := PackedInt32Array()
		for i in range(0, t.size(), 3):
			if t[i] != t[i + 1] and t[i + 1] != t[i + 2] and t[i] != t[i + 2]:
				nt0.append_array(PackedInt32Array([t[i], t[i + 1], t[i + 2]]))
		t = nt0
		changed = true
	var on_ch := {}   # point -> {chain: true}
	for e in fv:
		if not on_ch.has(int(e[0])):
			on_ch[int(e[0])] = {}
		on_ch[int(e[0])][int(e[1])] = true
	for round_ in 3:
		var cnt := {}
		for i in range(0, t.size(), 3):
			for j in 3:
				var e := _pk(t[i + j], t[i + (j + 1) % 3])
				cnt[e] = int(cnt.get(e, 0)) + 1
		var open_v := {}
		var open_e := []   # [a, b, triangle start] - each the way its triangle runs
		for i in range(0, t.size(), 3):
			for j in 3:
				var a := t[i + j]
				var b := t[i + (j + 1) % 3]
				if int(cnt[_pk(a, b)]) == 1:
					open_e.append([a, b, i])
					open_v[a] = true
					open_v[b] = true
		if open_e.is_empty():
			break
		var ov := open_v.keys()
		var cut := {}   # triangle start -> [a, b, [points on a-b, a to b]]
		for e in open_e:
			var a: int = e[0]
			var b: int = e[1]
			var pa := v[a]
			var ab := v[b] - pa
			var l2 := ab.length_squared()
			if l2 < 1e-16:
				continue
			var tight := maxf(sqrt(l2) * 1e-3, 1e-6)
			var loose := maxf(sqrt(l2) * 0.06, 1e-6)   # (on a curved edge a point bows off the other side's chord)
			var on := []
			for c in ov:
				if c == a or c == b:
					continue
				var tt := (v[c] - pa).dot(ab) / l2
				if tt <= 1e-4 or tt >= 1.0 - 1e-4:
					continue
				# (loosely only a point of the same curve as both ends - never a wall's point just under a rim)
				var same := false
				if on_ch.has(c) and on_ch.has(a) and on_ch.has(b):
					for ci in on_ch[c]:
						if (on_ch[a] as Dictionary).has(ci) and (on_ch[b] as Dictionary).has(ci):
							same = true
				if (pa + ab * tt).distance_to(v[c]) < (loose if same else tight):
					on.append([tt, c])
			if on.is_empty() or cut.has(e[2]):
				continue
			on.sort_custom(func(x, y): return float(x[0]) < float(y[0]))
			cut[e[2]] = [a, b, on.map(func(x): return x[1])]
		if cut.is_empty():
			break
		var nt := PackedInt32Array()
		for i in range(0, t.size(), 3):
			if not cut.has(i):
				nt.append_array(PackedInt32Array([t[i], t[i + 1], t[i + 2]]))
				continue
			var a: int = cut[i][0]
			var b: int = cut[i][1]
			var c := -1
			for j in 3:
				if t[i + j] != a and t[i + j] != b:
					c = t[i + j]
			var seq := [a]
			seq.append_array(cut[i][2])
			seq.append(b)
			for m in seq.size() - 1:
				nt.append_array(PackedInt32Array([seq[m], seq[m + 1], c]))
		t = nt
		changed = true
	return {"t": t, "fv": fv} if changed else {}


## Each edge of `tris` -> the triangles (indices) on it.
static func _tri_edges(tris: Array) -> Dictionary:
	var m := {}
	for i in tris.size():
		var tr: Array = tris[i]
		for j in 3:
			var e := _pk(int(tr[j]), int(tr[(j + 1) % 3]))
			if not m.has(e):
				m[e] = []
			m[e].append(i)
	return m


## The mesh's faces for the smooth move: [{inner: points inside it, rim: its edge points}] and, for each
## point inside, its face's edge points (the nearest 400) and how much each counts (1 / distance squared,
## adding up to 1) - a first guess at its move. Worked out once. {faces, w: {vertex: [[edge pt, weight]...]}}.
static func blend_weights(v: PackedVector3Array, t: PackedInt32Array, fixed: Dictionary, feat := {}, axis_given := Vector3.ZERO) -> Dictionary:
	return _blend(v, t, fixed, feat, axis_given)


## The mesh shaded by its faces: every point's normal the blend of its face's triangles round it (by
## their angle there) - smooth across a face however its triangles lean, sharp at the solid's edges.
## `face_of`: each triangle's face (blend_weights' "tri_face").
## Which corners meet at each point, once per mesh (for shaded): {start, corners} - point i's corners
## (triangle * 3 + j) at corners[start[i] .. start[i + 1]).
static func corner_topo(nv: int, t: PackedInt32Array) -> Dictionary:
	var cnt := PackedInt32Array()
	cnt.resize(nv + 1)
	for i in t.size():
		cnt[t[i] + 1] += 1
	for i in nv:
		cnt[i + 1] += cnt[i]
	var fill := cnt.duplicate()
	var corners := PackedInt32Array()
	corners.resize(t.size())
	for i in t.size():
		corners[fill[t[i]]] = i
		fill[t[i]] += 1
	return {"start": cnt, "corners": corners}


## shaded(), fast: one point per corner (no lookups by text), its normal the angle-weighted blend of the
## triangles round its point facing within `smooth_deg` of its own; `topo` from corner_topo.
## (`arrays_only`: its arrays, no mesh made - for a mesh made with levels of detail from them.)
static func shaded_fast(v: PackedVector3Array, t: PackedInt32Array, topo: Dictionary, mat: Material, smooth_deg := 40.0, arrays_only := false) -> Variant:
	var nt := t.size() / 3
	var tn := PackedVector3Array()
	tn.resize(nt)
	var ang := PackedFloat32Array()
	ang.resize(t.size())
	for ti in nt:
		var p0 := v[t[ti * 3]]
		var p1 := v[t[ti * 3 + 1]]
		var p2 := v[t[ti * 3 + 2]]
		var e01 := p1 - p0
		var e02 := p2 - p0
		var e12 := p2 - p1
		var n := e02.cross(e01)
		tn[ti] = n.normalized() if n.length_squared() > 1e-28 else Vector3.ZERO
		ang[ti * 3] = e01.angle_to(e02)
		ang[ti * 3 + 1] = (-e01).angle_to(e12)
		ang[ti * 3 + 2] = PI - ang[ti * 3] - ang[ti * 3 + 1]
	var start: PackedInt32Array = topo["start"]
	var corners: PackedInt32Array = topo["corners"]
	var cmin := cos(deg_to_rad(smooth_deg))
	var pv := PackedVector3Array()
	pv.resize(t.size())
	var nv := PackedVector3Array()
	nv.resize(t.size())
	var ix := PackedInt32Array()
	ix.resize(t.size())
	for c in t.size():
		var vi := t[c]
		var own: Vector3 = tn[c / 3]
		var n := Vector3.ZERO
		for k in range(start[vi], start[vi + 1]):
			var o := corners[k]
			var on: Vector3 = tn[o / 3]
			if own == Vector3.ZERO or on.dot(own) >= cmin:
				n += on * ang[o]
		pv[c] = v[vi]
		nv[c] = n.normalized() if n.length_squared() > 1e-24 else own
		ix[c] = c
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pv
	a[Mesh.ARRAY_NORMAL] = nv
	a[Mesh.ARRAY_INDEX] = ix
	if arrays_only:
		return a
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, mat)
	return m


static func shaded(v: PackedVector3Array, t: PackedInt32Array, face_of: PackedInt32Array, mat: Material, smooth_deg := 40.0) -> ArrayMesh:
	# (each corner's normal: the triangles round its point that face within `smooth_deg` of its own,
	# each by its angle there - smooth across a curve, sharp at a real edge; `face_of` unused - kept
	# for its callers)
	var nt := t.size() / 3
	var tn := PackedVector3Array()
	tn.resize(nt)
	var ang := PackedFloat32Array()
	ang.resize(nt * 3)
	var vt := {}
	for ti in nt:
		var p0 := v[t[ti * 3]]
		var p1 := v[t[ti * 3 + 1]]
		var p2 := v[t[ti * 3 + 2]]
		var n := (p2 - p0).cross(p1 - p0)
		tn[ti] = n.normalized() if n.length() > 1e-14 else Vector3.ZERO
		var ps := [p0, p1, p2]
		for j in 3:
			var e1: Vector3 = ps[(j + 1) % 3] - ps[j]
			var e2: Vector3 = ps[(j + 2) % 3] - ps[j]
			ang[ti * 3 + j] = e1.angle_to(e2) if e1.length() > 1e-12 and e2.length() > 1e-12 else 0.0
			var vi := t[ti * 3 + j]
			if not vt.has(vi):
				vt[vi] = []
			vt[vi].append(ti * 3 + j)
	var cmin := cos(deg_to_rad(smooth_deg))
	var pv := PackedVector3Array()
	var nv := PackedVector3Array()
	var ix := PackedInt32Array()
	var slot := {}
	for ti in nt:
		for j in 3:
			var vi := t[ti * 3 + j]
			var own: Vector3 = tn[ti]
			var n := Vector3.ZERO
			for c in vt[vi]:
				var o: Vector3 = tn[c / 3]
				if own == Vector3.ZERO or o.dot(own) >= cmin:
					n += o * ang[c]
			n = n.normalized() if n.length() > 1e-12 else own
			var k := "%d:%s" % [vi, str(n.snapped(Vector3.ONE * 0.001))]
			if not slot.has(k):
				slot[k] = pv.size()
				pv.append(v[vi])
				nv.append(n)
			ix.append(slot[k])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = pv
	a[Mesh.ARRAY_NORMAL] = nv
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, mat)
	return m


static func _blend(v: PackedVector3Array, t: PackedInt32Array, fixed: Dictionary, feat := {}, axis_given := Vector3.ZERO) -> Dictionary:
	var by_edge := {}
	for i in range(0, t.size(), 3):
		for j in 3:
			var e := _pk(t[i + j], t[i + (j + 1) % 3])
			if not by_edge.has(e):
				by_edge[e] = []
			by_edge[e].append(i / 3)
	var nt := t.size() / 3
	var face := PackedInt32Array()
	face.resize(nt)
	face.fill(-1)
	var nf := 0
	for t0 in nt:
		if face[t0] >= 0:
			continue
		var todo := [t0]
		face[t0] = nf
		while not todo.is_empty():
			var ti: int = todo.pop_back()
			for j in 3:
				var a := t[ti * 3 + j]
				var b := t[ti * 3 + (j + 1) % 3]
				if feat.has(_pk(a, b)):
					continue   # (along an edge of the solid: another face beyond)
				for o in by_edge[_pk(a, b)]:
					if face[o] < 0:
						face[o] = nf
						todo.append(o)
		nf += 1
	var inner := []
	var rim := []
	for f in nf:
		inner.append({})
		rim.append({})
	for ti in nt:
		var f := face[ti]
		for j in 3:
			var vi := t[ti * 3 + j]
			(rim[f] if fixed.has(vi) else inner[f])[vi] = true
	# the solid's axis: the way its flat faces (most of their area) face - its walls stand along it
	var fn := []
	for f in nf:
		fn.append(Vector3.ZERO)
	for ti in nt:
		var a := v[t[ti * 3]]
		fn[face[ti]] += (v[t[ti * 3 + 2]] - a).cross(v[t[ti * 3 + 1]] - a)
	var axis := Vector3.ZERO
	for f in nf:
		var n: Vector3 = fn[f]
		if n.length() > 1e-9:
			var nn := n.normalized()
			if absf(nn.dot(axis.normalized() if axis != Vector3.ZERO else nn)) > 0.9 or axis == Vector3.ZERO:
				axis += nn * n.length() * signf(nn.dot(axis) if axis != Vector3.ZERO else 1.0)
	axis = axis.normalized() if axis != Vector3.ZERO else Vector3.UP
	if axis_given != Vector3.ZERO:
		axis = axis_given.normalized()
	# (how much each face faces along the axis: its triangles' |normal . axis|, by area)
	var along := []
	var area := []
	for f in nf:
		along.append(0.0)
		area.append(0.0)
	for ti in nt:
		var a := v[t[ti * 3]]
		var cr := (v[t[ti * 3 + 2]] - a).cross(v[t[ti * 3 + 1]] - a)
		var ar := cr.length()
		if ar > 1e-14:
			along[face[ti]] += absf(cr.normalized().dot(axis)) * ar
			area[face[ti]] += ar
	# (each edge point's neighbours along its edges: a point on a standing edge - a wall's side - has
	# them only straight below and above it)
	var enb := {}
	for k in feat:
		var ab := _unpk(str(k))
		for pr in [[ab[0], ab[1]], [ab[1], ab[0]]]:
			if not enb.has(pr[0]):
				enb[pr[0]] = []
			enb[pr[0]].append(pr[1])
	var faces := []
	var w := {}
	for f in nf:
		var ins: Array = (inner[f] as Dictionary).keys()
		var eds: Array = (rim[f] as Dictionary).keys()
		if ins.is_empty():
			continue
		# (a wall - standing along the axis: each point moves with the edge points straight below and
		# above it (its rails - the bottom and top edges), mixed by its height between them, plus how
		# its side edges bend off straight between their rails, blended in from the nearest side points;
		# a flat face: blended from all its edge points)
		var wall: bool = float(along[f]) / maxf(float(area[f]), 1e-14) < 0.35
		var fax := axis
		if not wall and (fn[f] as Vector3).length() > float(area[f]) * 0.998:
			# (a flat face - its quads in columns across it, along its longest straight edge: each point
			# moves as the edge points at its column's two ends do, like a wall's)
			var nf_: Vector3 = (fn[f] as Vector3).normalized()
			fax = _cap_columns(v, t, face, f, ins, eds, nf_)
			wall = true
		var fd := {"inner": PackedInt32Array(ins), "rim": PackedInt32Array(eds), "wall": wall, "cols": {}}
		var eds_p := PackedInt32Array(eds)   # (its edge points, and a weight each - filled per inner point)
		var ewt := PackedFloat64Array()
		ewt.resize(eds_p.size())
		faces.append(fd)
		var fcols: Dictionary = fd["cols"]   # (a wall's points and side points -> their column: [rails, weights])
		var rails := []
		var sides := {}   # side point -> its own column's weights (rails below / above)
		if wall:
			for e in eds:
				var side := enb.has(e) and (enb[e] as Array).size() >= 2
				if side:
					for o in enb[e]:
						var dd: Vector3 = v[o] - v[e]
						if dd.length() < 1e-12 or absf(dd.normalized().dot(fax)) < 0.9:
							side = false
							break
				if side:
					sides[e] = true
				else:
					rails.append(e)
			for e in sides.keys():
				var col := _column(v, e, rails, fax)
				if col.is_empty():
					sides.erase(e)
				else:
					sides[e] = col
					fcols[e] = col
		for vi in ins:
			if wall:
				var col := _column(v, vi, rails, fax)
				if not col.is_empty():
					fcols[vi] = col
					var acc := {}
					for k in 2:
						acc[col[0][k]] = float(col[1][k])
					if not sides.is_empty():
						# side residuals (a side point's move less what its rails would give it), by 1 / d^4 -
						# the total over every edge point first (plain numbers), then only the side points
						# that count for something (a millionth of it or more) looked up and added: a wall's
						# hundreds of side points each, every one added, was most of a second on a big solid
						var pvi := v[vi]
						var tot := 0.0
						for e in ewt.size():
							var d2 := pvi.distance_squared_to(v[eds_p[e]])
							var wt := 1.0 / maxf(d2 * d2, 1e-18)
							ewt[e] = wt
							tot += wt
						var sw := {}
						var cut := tot * 1e-6
						for e in ewt.size():
							if ewt[e] > cut and sides.has(eds_p[e]):
								sw[eds_p[e]] = ewt[e]
						for e in sw:
							var f_: float = sw[e] / tot
							acc[e] = float(acc.get(e, 0.0)) + f_
							var sc: Array = sides[e]
							for k in 2:
								acc[sc[0][k]] = float(acc.get(sc[0][k], 0.0)) - f_ * float(sc[1][k])
					var es := PackedInt32Array()
					var ws := PackedFloat32Array()
					for e in acc:
						if absf(float(acc[e])) > 1e-6:
							es.append(int(e))
							ws.append(float(acc[e]))
					w[vi] = [es, ws, true, faces.size() - 1]
					continue
			# (1 / distance to the 4th: the near edge counts most - those under a millionth of the whole
			# left out, the rest scaled to one; no sorting of hundreds of edge points a point)
			var pv2 := v[vi]
			var all_sum := 0.0
			for e in ewt.size():
				var d2 := pv2.distance_squared_to(v[eds_p[e]])
				var wt := 1.0 / maxf(d2 * d2, 1e-18)
				ewt[e] = wt
				all_sum += wt
			var ws := PackedFloat32Array()
			var es := PackedInt32Array()
			var sum := 0.0
			var cut2 := all_sum * 1e-6
			for e in ewt.size():
				if ewt[e] > cut2:
					es.append(eds_p[e])
					ws.append(ewt[e])
					sum += ewt[e]
			for k in ws.size():
				ws[k] /= sum
			w[vi] = [es, ws]
	return {"faces": faces, "w": w, "tri_face": face}


## The way a flat face's columns run (its quads' grid - quad_caps): of the two ways its inner edges run
## most, the one along which its inner points have edge points straight across both ways.
static func _cap_columns(v: PackedVector3Array, t: PackedInt32Array, face: PackedInt32Array, f: int, ins: Array, eds: Array, n: Vector3) -> Vector3:
	var inner := {}
	for vi in ins:
		inner[vi] = true
	var u0 := CT._any_perp(n)
	var w0 := n.cross(u0)
	var bins := PackedFloat32Array()
	bins.resize(180)
	for ti in face.size():
		if face[ti] != f:
			continue
		for j in 3:
			var a := t[ti * 3 + j]
			var b := t[ti * 3 + (j + 1) % 3]
			if not inner.has(a) or not inner.has(b):
				continue
			var d := v[b] - v[a]
			var ang := fposmod(rad_to_deg(atan2(d.dot(w0), d.dot(u0))), 180.0)
			bins[int(ang) % 180] += 1.0
	var picks := []
	for k in 2:
		var bi := -1
		for i in 180:
			var taken := false
			for p in picks:
				var dd := absf(fposmod(float(i - int(p)) + 90.0, 180.0) - 90.0)
				if dd < 20.0:
					taken = true
			if not taken and (bi < 0 or bins[i] > bins[bi]):
				bi = i
		if bi >= 0 and bins[bi] > 0.0:
			picks.append(bi)
	var cands := []
	for p in picks:
		var a := deg_to_rad(float(p) + 0.5)
		cands.append((u0 * cos(a) + w0 * sin(a)).normalized())
	if cands.is_empty():
		cands = [w0, u0]
	var best: Vector3 = cands[0]
	var bs := INF
	for d: Vector3 in cands:
		var score := 0.0
		var step := maxi(1, ins.size() / 40)
		for ii in range(0, ins.size(), step):
			var p := v[ins[ii]]
			var lo := INF
			var hi := INF
			for e in eds:
				var q := v[e] - p
				var h := q.dot(d)
				var across := (q - d * h).length()
				if h < 0.0:
					lo = minf(lo, across)
				else:
					hi = minf(hi, across)
			score += lo + hi
		if score < bs:
			bs = score
			best = d
	return best


## A wall point's edge points straight below and above it (the nearest across, along the axis) and how
## much each counts by its height between them: [[below, above], [w, w]] ([] - none both ways).
static func _column(v: PackedVector3Array, vi: int, eds: Array, axis: Vector3) -> Array:
	var p := v[vi]
	var h := p.dot(axis)
	var best := [-1, -1]
	var bd := [INF, INF]
	for e in eds:
		var q := v[e]
		var dh := q.dot(axis) - h
		var across := (q - p - axis * dh).length()
		var side := 0 if dh < 0.0 else 1
		var score := across + absf(dh) * 0.05
		if score < bd[side]:
			bd[side] = score
			best[side] = e
	if best[0] < 0 or best[1] < 0:
		return []
	var h0 := v[best[0]].dot(axis)
	var h1 := v[best[1]].dot(axis)
	var f := clampf((h - h0) / maxf(h1 - h0, 1e-9), 0.0, 1.0)
	return [PackedInt32Array([best[0], best[1]]), PackedFloat32Array([1.0 - f, f])]


## The smooth solve's set-up (once a mesh): every face's inner points as unknowns, each coupled to its
## neighbours by the mesh's own shape (cotangent weights on the mesh as made - a fair spread however its
## triangles lie): a wall's or flat face's points solved for how far they are off their columns (zero
## at its rails, the side edges' bends at its sides), any other face's for their whole move.
static func cg_setup(v: PackedVector3Array, t: PackedInt32Array, bw: Dictionary) -> Dictionary:
	var wpair := {}   # "a,b" -> weight
	for i in range(0, t.size(), 3):
		for j in 3:
			var a := t[i + j]
			var b := t[i + (j + 1) % 3]
			var c := t[i + (j + 2) % 3]
			var ea := v[a] - v[c]
			var eb := v[b] - v[c]
			var cr := ea.cross(eb).length()
			var cot := ea.dot(eb) / maxf(cr, 1e-12)
			var k := _pk(a, b)
			wpair[k] = float(wpair.get(k, 0.0)) + 0.5 * cot
	var mean := 0.0
	for k in wpair:
		mean += absf(float(wpair[k]))
	mean /= maxf(1.0, float(wpair.size()))
	var floor_w := mean * 0.05   # (never negative or nought: an obtuse corner still holds its neighbour)
	var unk := {}   # vertex -> unknown index
	var ulist := PackedInt32Array()
	var ucol := PackedByteArray()   # 1: a column face's (solved off its columns)
	var uface := []
	var w: Dictionary = bw["w"]
	for fi in (bw["faces"] as Array).size():
		var f: Dictionary = bw["faces"][fi]
		for vi in (f["inner"] as PackedInt32Array):
			if unk.has(vi) or not w.has(vi):
				continue
			var e: Array = w[vi]
			var col_face := int(e[3]) if e.size() > 3 else fi
			var is_col := e.size() > 2 and ((bw["faces"][col_face] as Dictionary).get("cols", {}) as Dictionary).has(vi)
			unk[vi] = ulist.size()
			ulist.append(vi)
			ucol.append(1 if is_col else 0)
			uface.append(col_face if is_col else fi)
	var nbr := {}   # vertex -> [neighbours]
	for k in wpair:
		var ab := _unpk(str(k))
		for pr in [[ab[0], ab[1]], [ab[1], ab[0]]]:
			if not nbr.has(pr[0]):
				nbr[pr[0]] = []
			nbr[pr[0]].append(pr[1])
	var rs := PackedInt32Array([0])
	var rc := PackedInt32Array()
	var rv := PackedFloat32Array()
	var fs := PackedInt32Array([0])
	var fidx := PackedInt32Array()
	var fwt := PackedFloat32Array()
	var fmode := PackedByteArray()   # 0: a rail (none off), 1: a side point (its bend), 2: its whole move
	var diag := PackedFloat32Array()
	for ui in ulist.size():
		var vi := ulist[ui]
		var f: Dictionary = bw["faces"][uface[ui]]
		var cols: Dictionary = f.get("cols", {})
		var dsum := 0.0
		for o in nbr.get(vi, []):
			var wt := maxf(float(wpair[_pk(vi, int(o))]), floor_w)
			dsum += wt
			if unk.has(o) and int(uface[unk[o]]) == int(uface[ui]):
				rc.append(unk[o])
				rv.append(wt)
			else:
				fidx.append(int(o))
				fwt.append(wt)
				if ucol[ui] == 1:
					fmode.append(1 if cols.has(o) else 0)
				else:
					fmode.append(2)
		rs.append(rc.size())
		fs.append(fidx.size())
		diag.append(dsum)
	# (each column point's straight place - from its column's two ends - read from flat arrays each solve,
	# not looked up by name: [end a, end b, weight a, weight b], -1: none)
	var colv := func(fi: int, vi: int) -> Array:
		var cm: Dictionary = (bw["faces"][fi] as Dictionary).get("cols", {})
		if not cm.has(vi):
			return [-1, -1, 0.0, 0.0]
		var ce: Array = cm[vi]
		var ends: PackedInt32Array = ce[0]
		var ws: PackedFloat32Array = ce[1]
		if ends.size() == 1:
			return [ends[0], ends[0], ws[0], 0.0]
		return [ends[0], ends[1], ws[0], ws[1]]
	var ub := PackedInt32Array()   # per unknown: a, b
	var ubw := PackedFloat32Array()
	for ui in ulist.size():
		var e: Array = colv.call(int(uface[ui]), ulist[ui]) if ucol[ui] == 1 else [-1, -1, 0.0, 0.0]
		ub.append_array(PackedInt32Array([e[0], e[1]]))
		ubw.append_array(PackedFloat32Array([e[2], e[3]]))
	var fb := PackedInt32Array()   # per fixed-neighbour entry: its column's a, b (mode 1)
	var fbw := PackedFloat32Array()
	for ui in ulist.size():
		for k in range(fs[ui], fs[ui + 1]):
			var e: Array = colv.call(int(uface[ui]), fidx[k]) if fmode[k] == 1 else [-1, -1, 0.0, 0.0]
			fb.append_array(PackedInt32Array([e[0], e[1]]))
			fbw.append_array(PackedFloat32Array([e[2], e[3]]))
	return {"u": ulist, "ucol": ucol, "uface": uface, "rs": rs, "rc": rc, "rv": rv, "fs": fs, "fi": fidx, "fw": fwt, "fm": fmode, "diag": diag,
		"ub": ub, "ubw": ubw, "fb": fb, "fbw": fbw}


## Every point's move, solved smooth (cg_setup's system, by conjugate gradients from `warm` - the last
## solve's offsets - for at most `iters` rounds or till it's still to `tol`): the edge points' moves as
## given (`fixed`), each wall's and flat face's points straight between their rails plus the side edges'
## bends spread over it, any other face's points spread from its edges. {d: the moves, r: the offsets}.
static func cg_moves(nv: int, cg: Dictionary, bw: Dictionary, fixed: Dictionary, warm: PackedVector3Array, iters := 40, tol := 1e-7, smooth_rounds := 6) -> Dictionary:
	var d := PackedVector3Array()
	d.resize(nv)
	for vi in fixed:
		d[vi] = fixed[vi]
	var u: PackedInt32Array = cg["u"]
	var m := u.size()
	var ucol: PackedByteArray = cg["ucol"]
	var w: Dictionary = bw["w"]
	var fs: PackedInt32Array = cg["fs"]
	var fi_: PackedInt32Array = cg["fi"]
	var fw: PackedFloat32Array = cg["fw"]
	var fm: PackedByteArray = cg["fm"]
	var ub: PackedInt32Array = cg["ub"]
	var ubw: PackedFloat32Array = cg["ubw"]
	var fb: PackedInt32Array = cg["fb"]
	var fbw: PackedFloat32Array = cg["fbw"]
	# each column point's straight place between its column's ends (moved as they are)
	var base := PackedVector3Array()
	base.resize(m)
	for ui in m:
		if ucol[ui] == 1 and ub[ui * 2] >= 0:
			base[ui] = d[ub[ui * 2]] * ubw[ui * 2] + d[ub[ui * 2 + 1]] * ubw[ui * 2 + 1]
	# the right-hand side: what the fixed neighbours hold each unknown to
	var bvec := PackedVector3Array()
	bvec.resize(m)
	for ui in m:
		var s := Vector3.ZERO
		for k in range(fs[ui], fs[ui + 1]):
			var mode := fm[k]
			if mode == 0:
				continue
			var o := fi_[k]
			if mode == 2:
				s += d[o] * fw[k]
			else:
				var vo := d[o]
				if fb[k * 2] >= 0:
					vo = d[fb[k * 2]] * fbw[k * 2] + d[fb[k * 2 + 1]] * fbw[k * 2 + 1]
				s += (d[o] - vo) * fw[k]
		bvec[ui] = s
	var rs: PackedInt32Array = cg["rs"]
	var rc: PackedInt32Array = cg["rc"]
	var rv: PackedFloat32Array = cg["rv"]
	var diag: PackedFloat32Array = cg["diag"]
	# a first guess: the last solve's (a drag goes on from where it was) - else the blend from the edges
	var x := PackedVector3Array()
	x.resize(m)
	if warm.size() == m:
		x = warm.duplicate()
	else:
		for ui in m:
			if ucol[ui] == 1:
				continue
			var e: Array = w[u[ui]]
			var es: PackedInt32Array = e[0]
			var ws: PackedFloat32Array = e[1]
			var q := Vector3.ZERO
			for k in es.size():
				q += d[es[k]] * ws[k]
			x[ui] = q
	# conjugate gradients (each unknown's weight its own pull: Jacobi-preconditioned)
	var r := PackedVector3Array()
	r.resize(m)
	var bnorm := 0.0
	for ui in m:
		var ax := x[ui] * diag[ui]
		for k in range(rs[ui], rs[ui + 1]):
			ax -= x[rc[k]] * rv[k]
		r[ui] = bvec[ui] - ax
		bnorm += bvec[ui].length_squared()
	var z := PackedVector3Array()
	z.resize(m)
	var p := PackedVector3Array()
	p.resize(m)
	var rz := 0.0
	for ui in m:
		z[ui] = r[ui] / diag[ui]
		p[ui] = z[ui]
		rz += r[ui].dot(z[ui])
	var ap := PackedVector3Array()
	ap.resize(m)
	var lim := tol * tol * maxf(bnorm, 1e-30)
	for it in iters:
		var rr := 0.0
		for ui in m:
			rr += r[ui].length_squared()
		if rr <= lim:
			break
		var pap := 0.0
		for ui in m:
			var q := p[ui] * diag[ui]
			for k in range(rs[ui], rs[ui + 1]):
				q -= p[rc[k]] * rv[k]
			ap[ui] = q
			pap += p[ui].dot(q)
		if absf(pap) < 1e-30:
			break
		var alpha := rz / pap
		var rz2 := 0.0
		for ui in m:
			x[ui] += p[ui] * alpha
			r[ui] -= ap[ui] * alpha
			z[ui] = r[ui] / diag[ui]
			rz2 += r[ui].dot(z[ui])
		var beta := rz2 / maxf(rz, 1e-30)
		rz = rz2
		for ui in m:
			p[ui] = z[ui] + p[ui] * beta
	for ui in m:
		d[u[ui]] = base[ui] + x[ui]
	# (a light smoothing over it all: where two runs of columns meet at a step - a wall's part above a
	# recess beside its full-height part - their moves blended, a smooth bend for a kink)
	var dn := d.duplicate()
	for it in smooth_rounds:
		for ui in m:
			var s := Vector3.ZERO
			var ws := 0.0
			for k in range(rs[ui], rs[ui + 1]):
				s += d[u[rc[k]]] * rv[k]
				ws += rv[k]
			for k in range(fs[ui], fs[ui + 1]):
				s += d[fi_[k]] * fw[k]
				ws += fw[k]
			if ws > 0.0:
				dn[u[ui]] = d[u[ui]].lerp(s / ws, 0.5)
		for ui in m:
			d[u[ui]] = dn[u[ui]]
	return {"d": d, "r": x}


## Lone triangles paired into quads: two neighbouring triangles neither of which is half of a quad (a
## quad: two triangles sharing each one's longest side, lying nearly flat together) that would make
## one if their shared side were turned to the quad's other diagonal - turned, when the quad they make
## is convex, flat enough and not across one of the solid's edges (`feat`: edge keys). A copy of `t`.
static func pair_quads(v: PackedVector3Array, t_in: PackedInt32Array, feat: Dictionary) -> PackedInt32Array:
	var t := t_in.duplicate()
	var nt := t.size() / 3
	for round_ in 4:
		var longest := PackedStringArray()
		longest.resize(nt)
		var by_e := {}
		for i in nt:
			var ll := -1.0
			for j in 3:
				var a := t[i * 3 + j]
				var b := t[i * 3 + (j + 1) % 3]
				var k := _pk(a, b)
				if not by_e.has(k):
					by_e[k] = []
				by_e[k].append(i)
				var l := v[a].distance_squared_to(v[b])
				if l > ll:
					ll = l
					longest[i] = k
		var paired := PackedByteArray()
		paired.resize(nt)
		for k in by_e:
			var ts: Array = by_e[k]
			if ts.size() == 2 and longest[ts[0]] == k and longest[ts[1]] == k:
				paired[ts[0]] = 1
				paired[ts[1]] = 1
		var turned := 0
		var made := {}
		for k in by_e:
			var ts: Array = by_e[k]
			if ts.size() != 2 or feat.has(k):
				continue
			var i0: int = ts[0]
			var i1: int = ts[1]
			if paired[i0] == 1 or paired[i1] == 1:
				continue
			var ab := _unpk(str(k))
			var a := -1
			var b := -1
			var c := -1
			for j in 3:
				var x := t[i0 * 3 + j]
				var y := t[i0 * 3 + (j + 1) % 3]
				if (x == ab[0] and y == ab[1]) or (x == ab[1] and y == ab[0]):
					a = x
					b = y
					c = t[i0 * 3 + (j + 2) % 3]
			var d := -1
			for j in 3:
				if t[i1 * 3 + j] != a and t[i1 * 3 + j] != b:
					d = t[i1 * 3 + j]
			if c < 0 or d < 0 or c == d or by_e.has(_pk(c, d)) or made.has(_pk(c, d)):
				continue
			var n0 := (v[c] - v[a]).cross(v[b] - v[a])
			var n1 := (v[d] - v[a]).cross(v[b] - v[a]) * -1.0
			if n0.length() < 1e-14 or n1.length() < 1e-14 or n0.normalized().dot(n1.normalized()) < 0.9:
				continue
			# (the other diagonal the longest side of both new triangles - and both facing as before)
			var cd := v[c].distance_squared_to(v[d])
			if cd <= v[c].distance_squared_to(v[a]) or cd <= v[a].distance_squared_to(v[d]) or cd <= v[c].distance_squared_to(v[b]) or cd <= v[b].distance_squared_to(v[d]):
				continue
			var t0 := PackedInt32Array([a, d, c])
			var t1 := PackedInt32Array([d, b, c])
			var m0 := (v[t0[2]] - v[t0[0]]).cross(v[t0[1]] - v[t0[0]])
			var m1 := (v[t1[2]] - v[t1[0]]).cross(v[t1[1]] - v[t1[0]])
			if m0.dot(n0) <= 0.0 or m1.dot(n0) <= 0.0:
				continue
			for j in 3:
				t[i0 * 3 + j] = t0[j]
				t[i1 * 3 + j] = t1[j]
			paired[i0] = 1
			paired[i1] = 1
			made[_pk(c, d)] = true   # (taken: no other turn onto it this round)
			turned += 1
		if turned == 0:
			break
	return t
