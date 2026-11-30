extends "res://scripts/editor/mesh/edge_net/net_trace.gd"
## EdgeNet 2/7 - flat caps and faces laid out again as grids of quads, and the columns of a wall made straight.
## EdgeNet is one class in a chain of files, each extending the one before: edge_net/net_trace < net_caps <
## net_tidy < net_quads < net_fill < net_rims < edge_net.gd. Call it all through edge_net.gd (EdgeNet / EN);
## a function may call any in its own file or the files below it. The settings (static vars) are in net_trace.

## A baked mesh's flat faces rebuilt as quads: each flat face (between the solid's edges `feat`) laid out
## in columns across it - at every point of its edges and every `L` - each column from edge to edge (none
## across a hole), its points at rows the whole face shares (every L), neighbouring columns zipped row
## to row (quads; a triangle where an edge cuts across) - only those square to `up` (the solid's way up:
## its walls are rows of quads already); a column's end that falls between two edge
## points becomes a new point on that edge, and the wall beyond it is split there too (no cracks).
## `fv` gets the new edge points (each on its chain, its place between its neighbours').
## {v, t, fv} ({} - no flat face to rebuild).
static func quad_caps(v_in: PackedVector3Array, t: PackedInt32Array, fv: Array, feat: Dictionary, L: float, up := Vector3.ZERO, chains := []) -> Dictionary:
	var v := []
	for q in v_in:
		v.append(q)
	var nt := t.size() / 3
	var by_edge := _tri_sides(t)
	var face := PackedInt32Array()
	face.resize(nt)
	face.fill(-1)
	var groups := []
	for t0 in nt:
		if face[t0] >= 0:
			continue
		var g := [t0]
		face[t0] = groups.size()
		var k := 0
		while k < g.size():
			var ti: int = g[k]
			k += 1
			var tn_i := (v_in[t[ti * 3 + 2]] - v_in[t[ti * 3]]).cross(v_in[t[ti * 3 + 1]] - v_in[t[ti * 3]])
			for j in 3:
				var e := _pk(t[ti * 3 + j], t[ti * 3 + (j + 1) % 3])
				for o in by_edge[e]:
					if face[o] >= 0:
						continue
					if feat.has(e):
						# (an edge of the solid's - unless the two sides lie flat in one plane: a sliver
						# along a gently curved edge, no real edge between them)
						var tn_o := (v_in[t[o * 3 + 2]] - v_in[t[o * 3]]).cross(v_in[t[o * 3 + 1]] - v_in[t[o * 3]])
						if tn_i.length() < 1e-14 or tn_o.length() < 1e-14 or tn_i.normalized().dot(tn_o.normalized()) < 0.9999:
							continue
					face[o] = groups.size()
					g.append(o)
		groups.append(g)
	var tris := []   # every triangle as [a, b, c] (null: gone)
	for i in nt:
		tris.append([t[i * 3], t[i * 3 + 1], t[i * 3 + 2]])
	# each chain's points in order along it (param, vertex), and each point's chains: {vertex: {ci: param}}
	var on_chain := {}
	var chain_pts := {}
	var chain_closed := {}
	for e in fv:
		var vi := int(e[0])
		var ci := int(e[1])
		if not on_chain.has(vi):
			on_chain[vi] = {}
		on_chain[vi][ci] = float(e[2])
		if not chain_pts.has(ci):
			chain_pts[ci] = []
		chain_pts[ci].append([float(e[2]), vi])
	for ci in chain_pts:
		(chain_pts[ci] as Array).sort_custom(func(x, y): return float(x[0]) < float(y[0]))
		chain_closed[ci] = ci < chains.size() and bool(chains[ci].get("closed", false))
	var splits := {}   # edge key -> {t (0..1 from its smaller end): new vertex}
	var changed := false
	var new_tris := []
	for g: Array in groups:
		if g.size() < 2:
			continue
		# its rim: the edges only one of its triangles has (each the way its triangle runs)
		var cnt := {}
		for ti in g:
			var tr: Array = tris[ti]
			for j in 3:
				var e := _pk(int(tr[j]), int(tr[(j + 1) % 3]))
				cnt[e] = int(cnt.get(e, 0)) + 1
		var rim := []   # [a, b] pairs, a -> b
		for ti in g:
			var tr: Array = tris[ti]
			for j in 3:
				var a := int(tr[j])
				var b := int(tr[(j + 1) % 3])
				if int(cnt[_pk(a, b)]) == 1:
					rim.append([a, b])
		var n := Vector3.ZERO
		for ti in g:
			var tr: Array = tris[ti]
			n += ((v[tr[2]] as Vector3) - v[tr[0]]).cross((v[tr[1]] as Vector3) - v[tr[0]])
		if n.length() < 1e-12:
			continue
		var nn := n.normalized()
		if up != Vector3.ZERO and absf(nn.dot(up)) < 0.99:
			continue   # (a wall - already rows of quads)
		var flat := true
		for ti in g:
			var tr: Array = tris[ti]
			var tn: Vector3 = ((v[tr[2]] as Vector3) - v[tr[0]]).cross((v[tr[1]] as Vector3) - v[tr[0]])
			if tn.length() > 1e-14 and tn.normalized().dot(nn) < 0.9999:
				flat = false
				break
		if not flat:
			continue
		# (each rim edge along one of the solid's edges: every point that edge has between its ends
		# - the walls' - put in, so the cap meets them point for point)
		var full := []
		for e in rim:
			full.append_array(_along_chain(e[0], e[1], on_chain, chain_pts, chain_closed))
		rim = full
		if rim.size() < 3:
			continue
		var out := _cap_grid(v, rim, nn, L, splits)
		if out.is_empty():
			continue
		for ti in g:
			tris[ti] = null
		new_tris.append_array(out)
		changed = true
	if not changed:
		return {}
	# the triangles beyond a split edge (a wall's) split there too
	var vt := {}
	for i in tris.size():
		if tris[i] == null:
			continue
		for x in tris[i]:
			if not vt.has(x):
				vt[x] = []
			vt[x].append(i)
	for e in splits:
		var ab := _unpk(str(e))
		var pts: Dictionary = splits[e]
		var ks := pts.keys()
		ks.sort()
		for ti in vt.get(ab[0], []):
			var tr = tris[ti]
			if tr == null or not ab[1] in tr:
				continue
			var ia: int = (tr as Array).find(ab[0])
			var ib: int = (tr as Array).find(ab[1])
			var c: int = tr[3 - ia - ib]
			var x0: int = ab[0] if (ia + 1) % 3 == ib else ab[1]   # (its own way round: x0 -> x1)
			var x1: int = ab[1] if x0 == ab[0] else ab[0]
			var seq := [x0]
			var mids := []
			for kk in ks:
				mids.append(pts[kk])
			if x0 != ab[0]:
				mids.reverse()
			seq.append_array(mids)
			seq.append(x1)
			tris[ti] = null
			for m in seq.size() - 1:
				new_tris.append([seq[m], seq[m + 1], c])
	var ot := PackedInt32Array()
	for tr in tris:
		if tr != null:
			ot.append_array(PackedInt32Array(tr))
	for tr in new_tris:
		ot.append_array(PackedInt32Array(tr))
	# the new edge points: on their chain, between their edge's ends
	var on := {}
	for e in fv:
		if not on.has(int(e[0])):
			on[int(e[0])] = []
		on[int(e[0])].append([int(e[1]), float(e[2])])
	var nfv := fv.duplicate(true)
	for e in splits:
		var ab := _unpk(str(e))
		for ca in on.get(ab[0], []):
			for cb in on.get(ab[1], []):
				if int(ca[0]) != int(cb[0]):
					continue
				var ta := float(ca[1])
				var tb := float(cb[1])
				if absf(ta - tb) > 0.5:   # (across a closed chain's start)
					if ta < tb:
						ta += 1.0
					else:
						tb += 1.0
				var pts: Dictionary = splits[e]
				for kk in pts:
					nfv.append([int(pts[kk]), int(ca[0]), fposmod(lerpf(ta, tb, float(kk) / 1e6), 1.0 + 1e-9)])
	var pv := PackedVector3Array()
	for q in v:
		pv.append(q)
	return {"v": pv, "t": ot, "fv": nfv}


## Rim edge a -> b as the run of edge points between them along the chain they're both on ([[a, b]]
## if none): [[a, p1], [p1, p2], ... [pk, b]].
static func _along_chain(a: int, b: int, on_chain: Dictionary, chain_pts: Dictionary, chain_closed: Dictionary) -> Array:
	if not on_chain.has(a) or not on_chain.has(b):
		return [[a, b]]
	for ci in on_chain[a]:
		if not (on_chain[b] as Dictionary).has(ci):
			continue
		var ta: float = on_chain[a][ci]
		var tb: float = on_chain[b][ci]
		var lst: Array = chain_pts[ci]
		var mids := []
		var fwd := tb > ta
		var wrap := bool(chain_closed.get(ci, false)) and absf(tb - ta) > 0.5
		for e in lst:
			var tp := float(e[0])
			var vi := int(e[1])
			if vi == a or vi == b:
				continue
			var between := false
			if not wrap:
				between = (tp > minf(ta, tb) + 1e-7) and (tp < maxf(ta, tb) - 1e-7)
			else:
				between = tp > maxf(ta, tb) + 1e-7 or tp < minf(ta, tb) - 1e-7
			if between:
				mids.append([tp, vi])
		if mids.is_empty():
			return [[a, b]]
		# (in the order from a to b)
		if not wrap:
			mids.sort_custom(func(x, y): return float(x[0]) < float(y[0]) if fwd else float(x[0]) > float(y[0]))
		else:
			# (round the loop's start: from a's side on past 1 to 0 and on to b)
			mids.sort_custom(func(x, y): return fposmod(float(x[0]) - ta, 1.0) < fposmod(float(y[0]) - ta, 1.0) if tb < ta else fposmod(ta - float(x[0]), 1.0) < fposmod(ta - float(y[0]), 1.0))
		var seq := [a]
		for m in mids:
			seq.append(int(m[1]))
		seq.append(b)
		var out := []
		for k in seq.size() - 1:
			out.append([seq[k], seq[k + 1]])
		return out
	return [[a, b]]


## One flat face (its rim edges [a, b], facing `n`) as columns of quads - see quad_caps. New points go
## onto `v`; a column's end between two rim points: splits[edge][t] = its vertex. [] - couldn't.
static func _cap_grid(v: Array, rim: Array, n: Vector3, L: float, splits: Dictionary, snap_ends := false) -> Array:
	# across it along its longest straight rim edge, so a box's top is a plain grid
	var u := CT._any_perp(n)
	var bl := 0.0
	for e in rim:
		var d: Vector3 = (v[e[1]] as Vector3) - v[e[0]]
		d -= n * d.dot(n)
		if d.length() > bl:
			bl = d.length()
			u = d.normalized()
	var w := n.cross(u)
	var s_of := func(i: int) -> float: return (v[i] as Vector3).dot(u)
	var h_of := func(i: int) -> float: return (v[i] as Vector3).dot(w)
	# stations: the rim's points - where it turns back (across the columns) and its far ends always,
	# the others not closer than a third of L to a kept one (where the rim runs across, its points bunch
	# up: no paper-thin columns) - and every L between
	var nb_r := {}   # rim point -> its two neighbours along the rim
	for e in rim:
		for pr in [[e[0], e[1]], [e[1], e[0]]]:
			if not nb_r.has(pr[0]):
				nb_r[pr[0]] = []
			nb_r[pr[0]].append(pr[1])
	var must := []
	var rest := []
	var smin := INF
	var smax := -INF
	for x in nb_r:
		var sx: float = s_of.call(x)
		smin = minf(smin, sx)
		smax = maxf(smax, sx)
		var ns: Array = nb_r[x]
		var turn := ns.size() != 2
		if not turn:
			var d0: float = s_of.call(ns[0]) - sx
			var d1: float = s_of.call(ns[1]) - sx
			turn = d0 * d1 >= 0.0   # (both neighbours on one side: it turns back here)
		(must if turn else rest).append(sx)
	var ss := must.duplicate()
	rest.sort()
	for sx in rest:
		var near := false
		for k in ss:
			if absf(float(k) - float(sx)) < L / 3.0:
				near = true
				break
		if not near:
			ss.append(sx)
	var nst := maxi(1, ceili((smax - smin) / L))
	var stp := (smax - smin) / nst
	var fixed := ss.duplicate()
	for k in range(1, nst):
		var sx := smin + stp * k
		var near := false
		for f in fixed:
			if absf(float(f) - sx) < stp * 0.3:
				near = true
				break
		if not near:
			ss.append(sx)
	ss.sort()
	var st := []
	for sx in ss:
		if st.is_empty() or float(sx) - float(st[st.size() - 1]) > 1e-6:
			st.append(sx)
	# a crossing of the rim at station sx: its vertex (an existing point, or new on that edge)
	var cross_at := func(e: Array, sx: float) -> int:
		var sa: float = s_of.call(e[0])
		var sb: float = s_of.call(e[1])
		var tt := clampf((sx - sa) / (sb - sa), 0.0, 1.0) if absf(sb - sa) > 1e-12 else 0.0
		if tt < 1e-6:
			return e[0]
		if tt > 1.0 - 1e-6:
			return e[1]
		if snap_ends:
			# (onto the rim's own nearer point when it's close - the wall beyond untouched)
			var near_e: int = e[0] if tt < 0.5 else e[1]
			var at_p: Vector3 = (v[e[0]] as Vector3).lerp(v[e[1]], tt)
			if at_p.distance_to(v[near_e]) < L * 0.34:
				return near_e
		var key := _pk(e[0], e[1])
		var lo: int = mini(e[0], e[1])
		var tk := int(round((tt if lo == e[0] else 1.0 - tt) * 1e6))
		if not splits.has(key):
			splits[key] = {}
		if not (splits[key] as Dictionary).has(tk):
			v.append((v[e[0]] as Vector3).lerp(v[e[1]], tt))
			splits[key][tk] = v.size() - 1
		return splits[key][tk]
	var stations := []   # each: [segments on its left, on its right] - a segment: [low end, high end]
	for sx in st:
		var sides := []
		for dx in [-1e-5, 1e-5]:
			var xs: float = float(sx) + dx
			var hits := []
			for e in rim:
				var sa: float = s_of.call(e[0])
				var sb: float = s_of.call(e[1])
				if (sa <= xs and xs < sb) or (sb <= xs and xs < sa):
					var vi: int = cross_at.call(e, float(sx))
					hits.append([vi, (v[vi] as Vector3).dot(w)])
			hits.sort_custom(func(p, q): return float(p[1]) < float(q[1]))
			var segs := []
			for k in range(0, hits.size() - 1, 2):
				segs.append([hits[k][0], hits[k + 1][0]])   # (a single point too - where the face narrows to a corner: its wedge fans from it)
			sides.append(segs)
		stations.append(sides)
	# rows the whole face shares
	var hmin := INF
	for e in rim:
		for x in e:
			hmin = minf(hmin, h_of.call(x))
	var welded := {}
	var col := func(sg: Array) -> Array:   # [vertices low to high, their heights]
		var a: Vector3 = v[sg[0]]
		var b: Vector3 = v[sg[1]]
		var h0 := a.dot(w)
		var h1 := b.dot(w)
		var vs := PackedInt32Array([sg[0]])
		var hs := PackedFloat32Array([h0])
		var k0 := ceili((h0 - hmin) / L + 0.3)
		var hk := hmin + L * k0
		while hk < h1 - L * 0.3:
			var q := a.lerp(b, (hk - h0) / (h1 - h0))
			var qk := key(q)
			if not welded.has(qk):   # (two columns at one station - either side of a rim point - share it)
				v.append(q)
				welded[qk] = v.size() - 1
			vs.append(welded[qk])
			hs.append(hk)
			hk += L
		vs.append(sg[1])
		hs.append(h1)
		return [vs, hs]
	# the rim with every point on it (split points too), for the strips' ends between their columns
	var rdir := {}   # rim point -> the next one the way the face runs round it
	var rn := {}   # point -> [neighbours along the rim]
	for e in rim:
		var seq := [e[0]]
		var key2 := _pk(e[0], e[1])
		if splits.has(key2):
			var lo2: int = mini(e[0], e[1])
			var ks2: Array = (splits[key2] as Dictionary).keys()
			ks2.sort()
			var mids2 := []
			for kk in ks2:
				mids2.append(splits[key2][kk])
			if lo2 != e[0]:
				mids2.reverse()
			seq.append_array(mids2)
		seq.append(e[1])
		for m in seq.size() - 1:
			rdir[seq[m]] = seq[m + 1]
			for pr in [[seq[m], seq[m + 1]], [seq[m + 1], seq[m]]]:
				if not rn.has(pr[0]):
					rn[pr[0]] = []
				if not pr[1] in rn[pr[0]]:
					rn[pr[0]].append(pr[1])
	# the rim's points strictly between stations s0 and s1 on the way from point a to point b ([] - straight)
	var rim_between := func(a0: int, b0: int, s0: float, s1: float) -> Array:
		if a0 == b0:
			return []
		for first in rn.get(a0, []):
			var path := []
			var prev := a0
			var cur: int = first
			var ok := false
			for guard in 500:
				if cur == b0:
					ok = true
					break
				var sc: float = s_of.call(cur)
				if sc <= s0 + 1e-7 or sc >= s1 - 1e-7:
					break
				path.append(cur)
				var nx := -1
				for o in rn.get(cur, []):
					if o != prev:
						nx = o
						break
				if nx < 0:
					break
				prev = cur
				cur = nx
			if ok:
				return path
		return []
	var cols := {}   # segment (as string) -> its column - made once, shared by both sides
	var tris := []
	var rim_tris := []   # (the strips' ends along the rim: turned by the rim, not by their shape)
	for c in stations.size() - 1:
		for sa_ in stations[c][1]:
			for sb_ in stations[c + 1][0]:
				var ka := str(sa_)
				var kb := str(sb_)
				if not cols.has(ka):
					cols[ka] = col.call(sa_)
				if not cols.has(kb):
					cols[kb] = col.call(sb_)
				var A: PackedInt32Array = cols[ka][0]
				var Ah: PackedFloat32Array = cols[ka][1]
				var B: PackedInt32Array = cols[kb][0]
				var Bh: PackedFloat32Array = cols[kb][1]
				if minf(Ah[Ah.size() - 1], Bh[Bh.size() - 1]) - maxf(Ah[0], Bh[0]) < -1e-6:
					continue   # (not side by side: a hole or a notch between)
				# (its ends: the rim's points between the two columns' ends, if any - fanned from the column
				# end beside them; then zipped bottom to top)
				var s0: float = float(st[c])
				var s1: float = float(st[c + 1])
				for pair in [[A[0], B[0]], [A[A.size() - 1], B[B.size() - 1]]]:
					var mid: Array = rim_between.call(pair[0], pair[1], s0, s1)
					if mid.is_empty():
						continue
					var chain := [pair[0]]
					chain.append_array(mid)
					chain.append(pair[1])
					for m in range(1, chain.size() - 1):
						# (its way round from the rim edge it has - however thin, never inside out)
						if rdir.get(chain[m], -1) == chain[m + 1]:
							rim_tris.append([chain[0], chain[m], chain[m + 1]])
						else:
							rim_tris.append([chain[0], chain[m + 1], chain[m]])
				var ia := 0
				var ib := 0
				var ea := Ah.size() - 1
				var eb := Bh.size() - 1
				while ia < ea or ib < eb:
					if ia < ea and ib < eb and absf(Ah[ia + 1] - Bh[ib + 1]) < 1e-6:
						tris.append([A[ia], B[ib], B[ib + 1]])
						tris.append([A[ia], B[ib + 1], A[ia + 1]])
						ia += 1
						ib += 1
					elif ib < eb and (ia >= ea or Bh[ib + 1] < Ah[ia + 1]):
						tris.append([A[ia], B[ib], B[ib + 1]])
						ib += 1
					else:
						tris.append([A[ia], B[ib], A[ia + 1]])
						ia += 1
	var out := []
	for tr in tris:
		if tr[0] == tr[1] or tr[1] == tr[2] or tr[0] == tr[2]:
			continue
		var tn := _turn(v, tr, n)
		if absf(tn) < 1e-14:
			continue
		out.append(tr if tn > 0.0 else [tr[0], tr[2], tr[1]])
	for tr in rim_tris:
		if tr[0] != tr[1] and tr[1] != tr[2] and tr[0] != tr[2]:
			out.append(tr)
	return out


## (settling) Each four-sided face touching a reshaped edge (`moved_ci`: chain indices) made again as a
## grid for its shape now - a Coons patch between its four sides: its two longer sides the rails, a
## column wherever either rail has a point (the other rail given one there, on its curve), its rows from
## its two other sides; zipped side to side, quads where rows match. Its old inner points left unused;
## the faces beyond meet its new edge points once close_seams runs. Changes `v`, `t`, `fv`; true -
## something was rebuilt.
static func _rebuild_faces(v: Array, t: Array, fv: Array, chains: Array, now: Dictionary, feat: Dictionary, moved_ci: Dictionary, L: float) -> bool:
	var nt := t.size()
	var by_edge := {}
	for i in nt:
		for j in 3:
			var e := _pk(int(t[i][j]), int(t[i][(j + 1) % 3]))
			if not by_edge.has(e):
				by_edge[e] = []
			by_edge[e].append(i)
	var on := {}   # vertex -> {chain index: place}
	for e in fv:
		if not on.has(int(e[0])):
			on[int(e[0])] = {}
		on[int(e[0])][int(e[1])] = float(e[2])
	var face := PackedInt32Array()
	face.resize(nt)
	face.fill(-1)
	var groups := []
	for t0 in nt:
		if face[t0] >= 0:
			continue
		var g := [t0]
		face[t0] = groups.size()
		var k := 0
		while k < g.size():
			var ti: int = g[k]
			k += 1
			for j in 3:
				var e := _pk(int(t[ti][j]), int(t[ti][(j + 1) % 3]))
				if feat.has(e):
					continue
				for o in by_edge[e]:
					if face[o] < 0:
						face[o] = groups.size()
						g.append(o)
		groups.append(g)
	var drop := {}
	var add := []
	var splits := []   # [a, b, share from a, new point] - points put on side a-b of a rebuilt face
	for g: Array in groups:
		# (touching a reshaped edge)
		var touches := false
		for ti in g:
			for x in t[ti]:
				if on.has(x):
					for ci in on[x]:
						if moved_ci.has(ci):
							touches = true
		if not touches or g.size() < 2:
			continue
		# its boundary: one loop
		var cnt := {}
		for ti in g:
			for j in 3:
				var e := _pk(int(t[ti][j]), int(t[ti][(j + 1) % 3]))
				cnt[e] = int(cnt.get(e, 0)) + 1
		var nxt := {}
		var bad := false
		for ti in g:
			for j in 3:
				var a := int(t[ti][j])
				var b := int(t[ti][(j + 1) % 3])
				if int(cnt[_pk(a, b)]) == 1:
					if nxt.has(a):
						bad = true
					nxt[a] = b
		if bad or nxt.size() < 4:
			continue
		var loop := []
		var st: int = nxt.keys()[0]
		var cur := st
		for guard in nxt.size() + 1:
			loop.append(cur)
			cur = nxt[cur]
			if cur == st:
				break
		if cur != st or loop.size() != nxt.size():
			continue   # (more than one loop - a hole: left as it is)
		# its corners: points on two curves or more, or where the boundary turns sharply
		var corners := []
		for i in loop.size():
			var x: int = loop[i]
			var is_c := on.has(x) and (on[x] as Dictionary).size() > 1
			if not is_c:
				var p0: Vector3 = v[loop[(i - 1 + loop.size()) % loop.size()]]
				var p1: Vector3 = v[x]
				var p2: Vector3 = v[loop[(i + 1) % loop.size()]]
				if (p1 - p0).length() > 1e-9 and (p2 - p1).length() > 1e-9 and (p1 - p0).normalized().dot((p2 - p1).normalized()) < 0.5:
					is_c = true
			if is_c:
				corners.append(i)
		if corners.size() != 4:
			continue
		var sides := []   # each: [vertices from its corner to the next]
		var slen := []
		for c in 4:
			var i0: int = corners[c]
			var i1: int = corners[(c + 1) % 4]
			var sd := []
			var i := i0
			while true:
				sd.append(loop[i])
				if i == i1:
					break
				i = (i + 1) % loop.size()
			sides.append(sd)
			var ln := 0.0
			for m in range(1, sd.size()):
				ln += (v[sd[m]] as Vector3).distance_to(v[sd[m - 1]])
			slen.append(ln)
		var k0 := 0 if float(slen[0]) + float(slen[2]) >= float(slen[1]) + float(slen[3]) else 1
		var A: Array = sides[k0]   # rail A: corner c0 -> c1
		var B: Array = (sides[k0 + 2] as Array).duplicate()
		B.reverse()   # rail B: c3 -> c2 (along A)
		var Lft: Array = (sides[(k0 + 3) % 4] as Array).duplicate()
		Lft.reverse()   # c0 -> c3
		var Rgt: Array = sides[k0 + 1]   # c1 -> c2
		if float(slen[k0]) < 1e-6 or float(slen[k0 + 2]) < 1e-6:
			continue
		# each rail's points by their share along it
		var frac := func(pts: Array) -> PackedFloat32Array:
			var out := PackedFloat32Array([0.0])
			var tot := 0.0
			for m in range(1, pts.size()):
				tot += (v[pts[m]] as Vector3).distance_to(v[pts[m - 1]])
				out.append(tot)
			for m in out.size():
				out[m] = out[m] / maxf(tot, 1e-12)
			return out
		var fa: PackedFloat32Array = frac.call(A)
		var fb: PackedFloat32Array = frac.call(B)
		var fl: PackedFloat32Array = frac.call(Lft)
		var fr: PackedFloat32Array = frac.call(Rgt)
		# the columns: every rail point's share (close ones as one), and every L along the longer rail
		var longer := maxf(float(slen[k0]), float(slen[k0 + 2]))
		# (every point either rail has: a column of its own - the faces beyond meet them; the other rail's
		# shares close to one of its own snapped onto it)
		var nmin := maxi(1, ceili(longer / L))
		var tol := minf(0.3 * L / maxf(longer, 1e-9), 0.3 / nmin)
		var shares := []
		for x in fa:
			shares.append(float(x))
		for x in fb:
			var near := false
			for y in fa:
				if absf(float(y) - float(x)) < tol:
					near = true   # (B's point paired with A's column there)
			if not near:
				shares.append(float(x))
		for m in range(1, nmin):
			var x := float(m) / nmin
			var near := false
			for y in shares:
				if absf(float(y) - x) < tol:
					near = true
					break
			if not near:
				shares.append(x)
		shares.sort()
		var F := []
		for x in shares:
			if F.is_empty() or float(x) - float(F[F.size() - 1]) > 1e-6:
				F.append(x)
		if float(F[0]) > 1e-6:
			F.push_front(0.0)
		if 1.0 - float(F[F.size() - 1]) > 1e-6:
			F.append(1.0)
		var used_r := {}
		# a rail's point at share f: its own when it has one there, else a new one on its curve
		var rail_pt := func(rail: Array, fr_: PackedFloat32Array, f: float) -> int:
			var bm := -1
			for m in rail.size():
				if absf(fr_[m] - f) <= 1e-6:
					return rail[m]
				if absf(fr_[m] - f) < tol and (bm < 0 or absf(fr_[m] - f) < absf(fr_[bm] - f)):
					bm = m
			if bm >= 0 and not used_r.has(rail[bm]):
				used_r[rail[bm]] = true
				return rail[bm]
			var m := 1
			while m < fr_.size() - 1 and fr_[m] < f:
				m += 1
			var a: int = rail[m - 1]
			var b: int = rail[m]
			var w := (f - fr_[m - 1]) / maxf(fr_[m] - fr_[m - 1], 1e-12)
			var q: Vector3 = (v[a] as Vector3).lerp(v[b], w)
			var put := []
			if on.has(a) and on.has(b):
				for ci in on[a]:
					if (on[b] as Dictionary).has(ci):
						var ta: float = on[a][ci]
						var tb: float = on[b][ci]
						if absf(ta - tb) > 0.5:
							if ta < tb:
								ta += 1.0
							else:
								tb += 1.0
						var tm := fposmod(lerpf(ta, tb, w), 1.0 + 1e-9)
						var id := int(chains[ci]["id"])
						if now.has(id):
							q = at(now[id], tm)
						put.append([ci, tm])
						break
			v.append(q)
			var nv := v.size() - 1
			on[nv] = {}
			for pf in put:
				fv.append([nv, pf[0], pf[1]])
				on[nv][pf[0]] = pf[1]
			splits.append([a, b, w, nv])   # (the face beyond split through it: no T-junction there)
			return nv
		var at_side := func(pts: Array, fs: PackedFloat32Array, f: float) -> Vector3:
			var m := 1
			while m < fs.size() - 1 and fs[m] < f:
				m += 1
			var w := (f - fs[m - 1]) / maxf(fs[m] - fs[m - 1], 1e-12)
			return (v[pts[m - 1]] as Vector3).lerp(v[pts[m]], clampf(w, 0.0, 1.0))
		var rows := maxi(1, ceili(maxf(float(slen[(k0 + 1) % 4]), float(slen[(k0 + 3) % 4])) / L))
		var P00: Vector3 = v[A[0]]
		var P10: Vector3 = v[A[A.size() - 1]]
		var P01: Vector3 = v[B[0]]
		var P11: Vector3 = v[B[B.size() - 1]]
		var cols := []   # [vertices from A to B, their shares]
		for ci in F.size():
			var f: float = F[ci]
			if ci == 0:
				cols.append([Lft.duplicate(), fl])
				continue
			if ci == F.size() - 1:
				cols.append([Rgt.duplicate(), fr])
				continue
			var a_i: int = rail_pt.call(A, fa, f)
			var b_i: int = rail_pt.call(B, fb, f)
			var vs := [a_i]
			var hs := PackedFloat32Array([0.0])
			for r in range(1, rows):
				var s := float(r) / rows
				var pa: Vector3 = v[a_i]
				var pb: Vector3 = v[b_i]
				var lp: Vector3 = at_side.call(Lft, fl, s)
				var rp: Vector3 = at_side.call(Rgt, fr, s)
				var q := pa * (1.0 - s) + pb * s + lp * (1.0 - f) + rp * f \
					- (P00 * (1.0 - f) * (1.0 - s) + P10 * f * (1.0 - s) + P01 * (1.0 - f) * s + P11 * f * s)
				v.append(q)
				vs.append(v.size() - 1)
				hs.append(s)
			vs.append(b_i)
			hs.append(1.0)
			cols.append([vs, hs])
		# zipped column to column
		var ref := Vector3.ZERO
		for ti in g:
			var tr: Array = t[ti]
			ref += ((v[tr[2]] as Vector3) - v[tr[0]]).cross((v[tr[1]] as Vector3) - v[tr[0]])
		var tris := []
		for ci in cols.size() - 1:
			var Av: Array = cols[ci][0]
			var Ah: PackedFloat32Array = cols[ci][1]
			var Bv: Array = cols[ci + 1][0]
			var Bh: PackedFloat32Array = cols[ci + 1][1]
			var ia := 0
			var ib := 0
			while ia < Av.size() - 1 or ib < Bv.size() - 1:
				if ia < Av.size() - 1 and ib < Bv.size() - 1 and absf(Ah[ia + 1] - Bh[ib + 1]) < 1e-4:
					tris.append([Av[ia], Bv[ib], Bv[ib + 1]])
					tris.append([Av[ia], Bv[ib + 1], Av[ia + 1]])
					ia += 1
					ib += 1
				elif ib < Bv.size() - 1 and (ia >= Av.size() - 1 or Bh[ib + 1] < Ah[ia + 1]):
					tris.append([Av[ia], Bv[ib], Bv[ib + 1]])
					ib += 1
				else:
					tris.append([Av[ia], Bv[ib], Av[ia + 1]])
					ia += 1
		var ok := true
		var outs := []
		for tr in tris:
			if tr[0] == tr[1] or tr[1] == tr[2] or tr[0] == tr[2]:
				continue
			var n: Vector3 = ((v[tr[2]] as Vector3) - v[tr[0]]).cross((v[tr[1]] as Vector3) - v[tr[0]])
			if n.length() < 1e-14:
				continue
			outs.append(tr if n.dot(ref) >= 0.0 else [tr[0], tr[2], tr[1]])
		if outs.is_empty() or not ok:
			continue
		# (the grid looked over: folded inside - two of its triangles meeting at more than 100 degrees, or one
		# facing against the face it replaces - and the face keeps its triangles; a thin piece's face can be
		# one no four-sided grid fits)
		var folded := false
		var nrm := []
		var by_e2 := {}
		for oi in outs.size():
			var tr2: Array = outs[oi]
			var n2: Vector3 = ((v[tr2[2]] as Vector3) - v[tr2[0]]).cross((v[tr2[1]] as Vector3) - v[tr2[0]])
			nrm.append(n2.normalized())
			if ref.length_squared() > 0.0 and n2.normalized().dot(ref.normalized()) < -0.2:
				folded = true
			for j in 3:
				var e2 := _pk(int(tr2[j]), int(tr2[(j + 1) % 3]))
				if not by_e2.has(e2):
					by_e2[e2] = []
				by_e2[e2].append(oi)
		if not folded:
			for e2 in by_e2:
				var ts2: Array = by_e2[e2]
				if ts2.size() == 2 and (nrm[ts2[0]] as Vector3).dot(nrm[ts2[1]]) < -0.17:
					folded = true
					break
		if folded:
			continue
		for ti in g:
			drop[ti] = true
		add.append_array(outs)
	if drop.is_empty() and splits.is_empty():
		return false
	var keep := []
	for ti in nt:
		if not drop.has(ti):
			keep.append(t[ti])
	t.clear()
	t.append_array(keep)
	t.append_array(add)
	_split_through(t, splits)
	return true


## Triangles `t` split through the points put on their sides (`splits`: [a, b, share from a, point]) - a
## triangle with a side a-b that has points on it made a fan through them; again till none has. The mesh
## stays joined where a rebuilt face added points along a side it shares (no T-junctions, no seams to close).
static func _split_through(t: Array, splits: Array) -> void:
	if splits.is_empty():
		return
	var on_edge := {}   # "lo|hi" -> [[share from lo, point]...] sorted
	for sp in splits:
		var a := int(sp[0])
		var b := int(sp[1])
		var w := float(sp[2])
		var k := _pk(a, b)
		if not on_edge.has(k):
			on_edge[k] = []
		on_edge[k].append([w if a < b else 1.0 - w, int(sp[3])])
	for k in on_edge.keys():
		(on_edge[k] as Array).sort_custom(func(x, y): return float(x[0]) < float(y[0]))
	# (every stretch between two of a side's points knows the points between them: two faces rebuilt either
	# side of it each put their own points on it - each one's sides split through the other's)
	for k in on_edge.keys():
		var ab := _unpk(k)
		var row := [[0.0, ab[0]]] + (on_edge[k] as Array) + [[1.0, ab[1]]]
		for x in row.size():
			for y in range(x + 2, row.size()):
				var kk := _pk(int(row[x][1]), int(row[y][1]))
				if kk == k or on_edge.has(kk):
					continue
				var lo_first: bool = int(row[x][1]) < int(row[y][1])
				var inner := []
				for z in range(x + 1, y):
					var f := (float(row[z][0]) - float(row[x][0])) / maxf(float(row[y][0]) - float(row[x][0]), 1e-12)
					inner.append([f if lo_first else 1.0 - f, int(row[z][1])])
				inner.sort_custom(func(p1, p2): return float(p1[0]) < float(p2[0]))
				on_edge[kk] = inner
	var i := 0
	var guard := 0
	while i < t.size() and guard < 200000:
		guard += 1
		var tr: Array = t[i]
		var done := false
		for j in 3:
			var a := int(tr[j])
			var b := int(tr[(j + 1) % 3])
			var c := int(tr[(j + 2) % 3])
			var k := _pk(a, b)
			if not on_edge.has(k):
				continue
			var pts: Array = on_edge[k]
			var mids := []
			for e in pts:
				if int(e[1]) != a and int(e[1]) != b and int(e[1]) != c:
					mids.append(int(e[1]))
			if mids.is_empty():
				continue
			if a > b:
				mids.reverse()   # (from a to b)
			var chain := [a] + mids + [b]
			var fan := []
			for m in chain.size() - 1:
				fan.append([chain[m], chain[m + 1], c])
			t[i] = fan[0]
			for m in range(1, fan.size()):
				t.append(fan[m])
			done = true
			break
		if not done:
			i += 1


## (settling) The columns of the walls made straight again after an edit: each point of a reshaped edge
## (`moved`: chain ids) that ends a wall's column (one rising along `up`, however it leans) slides along its
## curve to the place nearest the column's other end (two columns - above and below: between them),
## kept in order between
## its edge's corners; the points up each column follow its ends (keeping how far they were off it - a
## side edge's bend). `pv` the points now, `fv` the edge points ([vertex, chain, place]), `bw` the move's
## set-up (its faces' columns). Changes `pv` and `fv`.
static func straighten_columns(pv: PackedVector3Array, fv: Array, chains: Array, now: Dictionary, moved: Dictionary, bw: Dictionary, up: Vector3, t := PackedInt32Array()) -> void:
	if up == Vector3.ZERO:
		return
	up = up.normalized()
	var on := {}   # vertex -> [fv indices]
	for k in fv.size():
		var vi := int(fv[k][0])
		if not on.has(vi):
			on[vi] = []
		on[vi].append(k)
	# each column's two ends (edge points), standing along `up`
	var partner := {}
	var cols_in := []   # [inner vertex, lo, hi, w_lo, w_hi]
	for f: Dictionary in bw.get("faces", []):
		var cols: Dictionary = f.get("cols", {})
		for vi in cols:
			if on.has(vi):
				continue
			var ce: Array = cols[vi]
			var ends: PackedInt32Array = ce[0]
			if ends.size() != 2:
				continue
			var lo := ends[0]
			var hi := ends[1]
			var d := pv[hi] - pv[lo]
			if d.length() < 1e-9 or absf(d.normalized().dot(up)) < 0.3:
				continue   # (a flat face's column, across it - not a wall's)
			cols_in.append([vi, lo, hi, float(ce[1][0]), float(ce[1][1])])
			for pr in [[lo, hi], [hi, lo]]:
				if not partner.has(pr[0]):
					partner[pr[0]] = {}
				partner[pr[0]][pr[1]] = true
	# (and a strip too short for points between its edges: its triangles' sides rising from one edge's
	# point straight to another edge's)
	var chains_of := {}
	for e in fv:
		if not chains_of.has(int(e[0])):
			chains_of[int(e[0])] = {}
		chains_of[int(e[0])][int(e[1])] = true
	for i in range(0, t.size(), 3):
		for j in 3:
			var a := t[i + j]
			var b := t[i + (j + 1) % 3]
			if not chains_of.has(a) or not chains_of.has(b):
				continue
			var share := false
			for ci in chains_of[a]:
				if (chains_of[b] as Dictionary).has(ci):
					share = true
			if share:
				continue
			var d := pv[b] - pv[a]
			if d.length() < 1e-9 or absf(d.normalized().dot(up)) < 0.3:
				continue
			for pr in [[a, b], [b, a]]:
				if not partner.has(pr[0]):
					partner[pr[0]] = {}
				partner[pr[0]][pr[1]] = true
	var old := pv.duplicate()
	# per moved chain: its points in order; corners (on two chains or more) and ends anchored
	var by_chain := {}
	for k in fv.size():
		var ci := int(fv[k][1])
		if not by_chain.has(ci):
			by_chain[ci] = []
		by_chain[ci].append(k)
	for ci in by_chain:
		var id := int(chains[ci]["id"])
		if not moved.has(id) or not now.has(id):
			continue
		var c: Dictionary = now[id]
		var s := CT.sample(c)
		var closed := bool(chains[ci].get("closed", false))
		if closed:
			s.append(s[0])
		if s.size() < 2:
			continue
		# (the curve finely: places and points)
		var fine := PackedVector3Array()
		var ft := PackedFloat32Array()
		var lens := PackedFloat32Array([0.0])
		for i in range(1, s.size()):
			lens.append(lens[i - 1] + s[i - 1].distance_to(s[i]))
		var total := maxf(lens[lens.size() - 1], 1e-9)
		for i in range(1, s.size()):
			for k2 in 8:
				var w := float(k2) / 8.0
				fine.append(s[i - 1].lerp(s[i], w))
				ft.append((lens[i - 1] + (lens[i] - lens[i - 1]) * w) / total)
		fine.append(s[s.size() - 1])
		ft.append(1.0)
		var ks: Array = by_chain[ci]
		ks.sort_custom(func(a, b): return float(fv[a][2]) < float(fv[b][2]))
		var want := PackedFloat32Array()
		var anchor := PackedByteArray()
		for j in ks.size():
			var k: int = ks[j]
			var vi := int(fv[k][0])
			var t0 := float(fv[k][2])
			var is_anchor := (on[vi] as Array).size() > 1 or (not closed and (j == 0 or j == ks.size() - 1)) or not partner.has(vi)
			anchor.append(1 if is_anchor else 0)
			if is_anchor:
				want.append(t0)
				continue
			# straight across from its partners: the nearest place on its curve to them (a slanted wall's
			# columns run square across it, not plumb)
			var tgt := Vector3.ZERO
			var np := 0
			for o in partner[vi]:
				if on.has(o) and (on[o] as Array).size() > 1:
					continue   # (a corner: many columns end at it - not one to line up with)
				tgt += old[o]
				np += 1
			if np == 0:
				want.append(t0)
				anchor[anchor.size() - 1] = 1
				continue
			tgt /= np
			var best := t0
			var bd := INF
			for i in fine.size():
				var dd: float = fine[i].distance_squared_to(tgt)
				if dd < bd:
					bd = dd
					best = ft[i]
			want.append(best)
		# kept in order between the anchors (a small gap between neighbours)
		var gap := 0.002
		var j := 0
		while j < ks.size():
			if anchor[j] == 1:
				j += 1
				continue
			var a := j - 1
			var b := j
			while b < ks.size() and anchor[b] == 0:
				b += 1
			var lo_t := want[a] if a >= 0 else 0.0
			var hi_t := want[b] if b < ks.size() else 1.0
			if hi_t < lo_t:
				hi_t += 1.0   # (round a loop's start)
			var n_run := b - j
			# (never bunched: each at least half an even share from the next - forward, then back)
			var g2 := maxf(gap, 0.5 * (hi_t - lo_t) / float(n_run + 1))
			var prev := lo_t
			for m in range(j, b):
				var tw := want[m]
				if tw < lo_t - 1e-9 and hi_t > 1.0:
					tw += 1.0
				tw = maxf(tw, prev + g2)
				want[m] = tw
				prev = tw
			var nxt_t := hi_t
			for m in range(b - 1, j - 1, -1):
				want[m] = minf(want[m], nxt_t - g2)
				nxt_t = want[m]
			j = b
		for m in ks.size():
			if anchor[m] == 1:
				continue
			var k: int = ks[m]
			var tm := fposmod(want[m], 1.0 + 1e-9)
			fv[k][2] = tm
			pv[int(fv[k][0])] = at(c, tm)
	# the points up each column: on the line between its ends (where an end moved - straight again)
	for e in cols_in:
		var vi: int = e[0]
		var lo: int = e[1]
		var hi: int = e[2]
		if pv[lo] == old[lo] and pv[hi] == old[hi]:
			continue
		pv[vi] = pv[lo] * float(e[3]) + pv[hi] * float(e[4])


## Which way triangle `tr` faces along `n` (+: as the face's own; about 0: no area).
static func _turn(v: Array, tr: Array, n: Vector3) -> float:
	var a: Vector3 = v[tr[0]]
	var b: Vector3 = v[tr[1]]
	var c: Vector3 = v[tr[2]]
	return (c - a).cross(b - a).dot(n)
