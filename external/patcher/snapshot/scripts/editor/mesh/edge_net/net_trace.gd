extends RefCounted
## EdgeNet 1/7 - a baked solid's sharp edges traced into curves, the mesh moved with them, its faces made
## again from their edges, and a clean even remesh of it (plus every layout setting and the shared helpers).
## EdgeNet is one class in a chain of files, each extending the one before: edge_net/net_trace < net_caps <
## net_tidy < net_quads < net_fill < net_rims < edge_net.gd. Call it all through edge_net.gd (EdgeNet / EN);
## a function may call any in its own file or the files below it. The settings (static vars) are in net_trace.

const CT := preload("res://scripts/editor/mesh/curve_tools.gd")
const SHARP_DEG := 30.0   # (faces meeting at more than this: an edge)
const Q := 1e4   # (positions welded at a tenth of a millimetre)

# --- settings and tuning state of the layouts (grid_faces and the rest: tests and the editor set them) ---
static var grid_why := ""   # (why grid_faces made nothing - for the tests and messages)
static var grid_fail := -1   # (the face it stopped at)
static var grid_log := []
static var pair_why := {}
static var grid_keep_counts := true
static var kept_why := {}
static var field_fill_on := true   # (faces the templates can't do: a field-aligned fill - field_remesh.gd)
static var field_fill_all := false   # (experiment: every face field-filled)
static var fill_compare := true   # (each face: the fill tried too, the better kept)
static var fill_margin := 2.0
static var fill_skip_above := 101.0   # (a face's grid scoring this or more: no fill tried)   # (score points the fill must win by)
static var fill_won := 0
static var small_why := ""
static var progress := [0.0, ""]   # (the layout running: how far, 0..1, and what it's doing - read by the editor's bar)
static var _pbase := 0.0
static var _pspan := 1.0
static var prof := {}   # (debug: ms by stage - fill, score, grid)
static var fill_count := 0
static var fill_out_v := PackedVector3Array()
static var fill_out_t := PackedInt32Array()
static var fill_fixed := {}   # (faces filled on their own rim points: their edges' points kept)
static var fill_retry := []
static var fill_cache := {}   # (a face's fill by its triangles and rim samples - the rounds of grid_faces_best)
static var fill_log := []   # (debug: [triangles, filled?, why] a kept face)
static var crease_on := true   # (tuning switches)
static var uneven_limit := 10.0   # (a grid with a quad this many times the mean size: not used)
static var big_face := 0.0   # (a face of more quads than this cut in two, again till none is: 0 - off)
static var crease_min_len := 0.0   # (a crease line shorter than this many quads: a facet's nick)
static var crease_both := true   # (grid_any: laid out with short and with only long crease lines - the better kept)
static var crease_short := 4.0
static var crease_long := 8.0
static var crease_loop_min := 6.0   # (a closed crease line shorter than this many quads: dropped)
static var crease_deg := 35.0   # (a bend sharper than this, not an edge, gets a row of mesh along it)
static var fold_fallback_on := false   # (the plain average where cotangents fold: slightly worse on the player - off)
static var paths_on := true
static var ring_cut_on := false   # (cutting lopsided rings in two: worse on the player - off)
static var split_closed_on := false   # (cutting closed edgeless shapes in two: fewer slivers, but more non-manifold sides - to fix first)
static var no_chain_side := []   # (tuning: the last rim side on no edge)   # (tuning: why faces were kept as they were - counts)
static var dome_as_grid := false   # (tuning: a round dome as one grid of four corners on its rim, not rings)
static var phong_amount := 0.75   # (how far new points are pulled to the smooth surface - 0: flat facets; the rim needs the same before it helps: to do)
static var last_quality := ""   # (the last face's quads: mean aspect, slivers - for tuning)   # (each edge's count from its length alone - see the balancing)   # (why triangle pairs weren't made quads - for tuning)   # (each face: [face, how it was laid out, its corners, why another way failed] - for tuning)
## (tuning) A layout's quads measured: last_quality / last_counts - how square, how many slivers.
static var last_counts := [0, 0]


static func key(p: Vector3) -> Vector3i:
	return Vector3i((p * Q).round())


## The points two chains or more share (traced chains [{pts, closed}...]): {key(point): true} - kept on every
## curve made of them, so the edges stay joined.
static func shared_points(chains: Array) -> Dictionary:
	var must_keep := {}
	var seen_k := {}
	for ch0: Dictionary in chains:
		var mine := {}
		for q in (ch0["pts"] as PackedVector3Array):
			var kq: Vector3i = key(q)
			if mine.has(kq):
				continue
			mine[kq] = true
			if seen_k.has(kq):
				must_keep[kq] = true
			seen_k[kq] = true
	return must_keep


## The mesh's sharp edges as chains of points: {chains: [{pts: PackedVector3Array, closed: bool}]}.
static func trace(m, sharp_deg := SHARP_DEG) -> Dictionary:   # (an ArrayMesh, or MeshData - its arrays, safe on a worker; `sharp_deg`: how sharp an edge must be)
	var pos := {}   # weld key -> position
	var tris := []   # [k0, k1, k2] keys
	for si in m.get_surface_count():
		var a: Array = m.surface_get_arrays(si)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vs.size()))
		for t in range(0, ix.size(), 3):
			var ks := [key(vs[ix[t]]), key(vs[ix[t + 1]]), key(vs[ix[t + 2]])]
			if ks[0] == ks[1] or ks[1] == ks[2] or ks[0] == ks[2]:
				continue
			for j in 3:
				pos[ks[j]] = vs[ix[t + j]]
			tris.append(ks)
	# each edge's faces (their normals)
	var faces := {}   # "a|b" (sorted) -> [normals]
	var ends := {}    # "a|b" -> [a, b]
	for ks in tris:
		var nrm: Vector3 = (pos[ks[2]] - pos[ks[0]]).cross(pos[ks[1]] - pos[ks[0]])
		if nrm.length() < 1e-14:
			continue
		nrm = nrm.normalized()
		for j in 3:
			var a: Vector3i = ks[j]
			var b: Vector3i = ks[(j + 1) % 3]
			var e := _ekey(a, b)
			if not faces.has(e):
				faces[e] = []
				ends[e] = [a, b]
			(faces[e] as Array).append(nrm)
	var lim := cos(deg_to_rad(sharp_deg))
	var adj := {}   # key -> [neighbour keys along sharp edges]
	for e in faces:
		var ns: Array = faces[e]
		var sharp := ns.size() != 2 or (ns[0] as Vector3).dot(ns[1]) < lim
		if not sharp:
			continue
		var a: Vector3i = ends[e][0]
		var b: Vector3i = ends[e][1]
		if not adj.has(a):
			adj[a] = []
		if not adj.has(b):
			adj[b] = []
		adj[a].append(b)
		adj[b].append(a)
	# loose ends pruned: a sharp run that dies out on a surface (one end touching no other edge - a crease
	# of a curved wall fading out, not an edge of the solid) taken away, again till none is left
	for round_ in 50:
		var cut := false
		for v in adj.keys():
			if not adj.has(v) or (adj[v] as Array).size() != 1:
				continue
			# (from the loose end along to the next junction)
			var prev: Vector3i = v
			var cur: Vector3i = adj[v][0]
			var run := [prev]
			while adj.has(cur) and (adj[cur] as Array).size() == 2 and not cur in run:
				run.append(cur)
				var nb2: Array = adj[cur]
				var nx: Vector3i = nb2[0] if nb2[1] == prev else nb2[1]
				prev = cur
				cur = nx
			run.append(cur)
			for i in run.size() - 1:
				var a: Vector3i = run[i]
				var b: Vector3i = run[i + 1]
				if adj.has(a):
					adj[a].erase(b)
					if (adj[a] as Array).is_empty():
						adj.erase(a)
				if adj.has(b):
					adj[b].erase(a)
					if (adj[b] as Array).is_empty():
						adj.erase(b)
			cut = true
		if not cut:
			break
	# at a junction (not two sharp edges) the edges that carry on from each other - running on nearly
	# straight, within 45° - are paired: one edge of the solid goes on through it (one curve, the junction
	# a point on it), the others end there
	var through := {}   # "node|from" -> the neighbour it carries on to
	var c45 := cos(deg_to_rad(80.0))   # (carrying on - not turning back: a kink a boolean left is a corner on one edge)
	for v in adj:
		var nb: Array = adj[v]
		if nb.size() == 2:
			continue
		var pairs := []
		for i in nb.size():
			for j in range(i + 1, nb.size()):
				var di: Vector3 = _away(v, nb[i], adj, pos)
				var dj: Vector3 = _away(v, nb[j], adj, pos)
				var straight := -di.dot(dj)   # (1: straight on)
				if straight > c45:
					pairs.append([straight, nb[i], nb[j]])
		pairs.sort_custom(func(a, b): return a[0] > b[0])
		var taken := {}
		for pr in pairs:
			if taken.has(pr[1]) or taken.has(pr[2]):
				continue
			taken[pr[1]] = true
			taken[pr[2]] = true
			through[str(v) + "|" + str(pr[1])] = pr[2]
			through[str(v) + "|" + str(pr[2])] = pr[1]
	# chains: from each junction edge that doesn't carry on, along to where it ends; what's left - loops
	var used := {}
	var chains := []
	for v in adj:
		if (adj[v] as Array).size() == 2:
			continue
		for w in adj[v]:
			if used.has(_ekey(v, w)) or through.has(str(v) + "|" + str(w)):
				continue
			chains.append({"pts": _walk(v, w, adj, used, pos, through), "closed": false})
	for v in adj:
		for w in adj[v]:
			if used.has(_ekey(v, w)):
				continue
			var pts := _walk(v, w, adj, used, pos, through)
			if pts.size() > 2 and key(pts[0]) == key(pts[pts.size() - 1]):
				pts.remove_at(pts.size() - 1)
			chains.append({"pts": pts, "closed": true})
	return {"chains": tidy_chains(chains.filter(func(c): return (c["pts"] as PackedVector3Array).size() >= 2))}


## The traced edges tidied: an open one with an end touching no other edge dropped (a crease dying out),
## again till none is; then two open edges meeting end to end where nothing else meets made one (the
## point between a corner of it if it turns there) - an edge of the solid one curve.
static func tidy_chains(chains: Array) -> Array:
	var out := chains.duplicate()
	for round_ in 30:
		var count := {}   # point key -> how many chains have it
		for c in out:
			var seen := {}
			for q in (c["pts"] as PackedVector3Array):
				var k := key(q)
				if not seen.has(k):
					seen[k] = true
					count[k] = int(count.get(k, 0)) + 1
		var keep := []
		var dropped := false
		for c in out:
			var pts: PackedVector3Array = c["pts"]
			if not bool(c["closed"]) and (int(count[key(pts[0])]) == 1 or int(count[key(pts[pts.size() - 1])]) == 1):
				dropped = true
				continue
			keep.append(c)
		out = keep
		if not dropped:
			break
	for round_ in 200:
		var count := {}
		var ends := {}   # point key -> [[chain index, at its start?]...]
		for i in out.size():
			var pts: PackedVector3Array = out[i]["pts"]
			var seen := {}
			for q in pts:
				var k := key(q)
				if not seen.has(k):
					seen[k] = true
					count[k] = int(count.get(k, 0)) + 1
			if not bool(out[i]["closed"]):
				for e in [[key(pts[0]), true], [key(pts[pts.size() - 1]), false]]:
					if not ends.has(e[0]):
						ends[e[0]] = []
					ends[e[0]].append([i, e[1]])
		var joined := false
		for k in ends:
			var es: Array = ends[k]
			if es.size() != 2 or int(count[k]) != 2 or int(es[0][0]) == int(es[1][0]):
				continue
			var a: PackedVector3Array = out[int(es[0][0])]["pts"]
			var b: PackedVector3Array = out[int(es[1][0])]["pts"]
			# (a running into the point, b running out of it)
			if bool(es[0][1]):
				a = a.duplicate()
				a.reverse()
			if not bool(es[1][1]):
				b = b.duplicate()
				b.reverse()
			var m := a.duplicate()
			for j in range(1, b.size()):
				m.append(b[j])
			var closed := m.size() > 3 and key(m[0]) == key(m[m.size() - 1])
			if closed:
				m.remove_at(m.size() - 1)
			var hi := maxi(int(es[0][0]), int(es[1][0]))
			var lo := mini(int(es[0][0]), int(es[1][0]))
			out.remove_at(hi)
			out[lo] = {"pts": m, "closed": closed}
			joined = true
			break
		if not joined:
			break
	return out


## The way a run of sharp edges leaves junction `v` through `w`: towards a point a few steps along it (a
## boolean's seam can kink at its first step).
static func _away(v: Vector3i, w: Vector3i, adj: Dictionary, pos: Dictionary) -> Vector3:
	var prev := v
	var cur := w
	var total := 0.0
	for i in 4:
		total += (pos[cur] as Vector3).distance_to(pos[prev])
		var nb: Array = adj.get(cur, [])
		if nb.size() != 2 or total > 0.03:
			break
		var nx: Vector3i = nb[0] if nb[1] == prev else nb[1]
		prev = cur
		cur = nx
	return ((pos[cur] as Vector3) - (pos[v] as Vector3)).normalized()


static func _ekey(a: Vector3i, b: Vector3i) -> String:
	return str(a) + "|" + str(b) if str(a) < str(b) else str(b) + "|" + str(a)


static func _walk(v: Vector3i, w: Vector3i, adj: Dictionary, used: Dictionary, pos: Dictionary, through := {}) -> PackedVector3Array:
	var pts := PackedVector3Array([pos[v]])
	var prev := v
	var cur := w
	used[_ekey(v, w)] = true
	while true:
		pts.append(pos[cur])
		var nb: Array = adj[cur]
		if cur == v:
			break   # (round to where it began)
		var nxt: Vector3i
		if nb.size() == 2:
			nxt = nb[0] if nb[1] == prev else nb[1]
		elif through.has(str(cur) + "|" + str(prev)):
			nxt = through[str(cur) + "|" + str(prev)]   # (a junction it carries on through)
		else:
			break   # (a corner)
		if used.has(_ekey(cur, nxt)):
			break
		used[_ekey(cur, nxt)] = true
		prev = cur
		cur = nxt
	return pts


## A chain of points as a curve with as few points as keep its shape: a straight edge - its two ends;
## an arc (its points on one circle) - three; a closed circle - a circle; else a lean path (corners
## kept sharp) or, not flat, a polyline through the points that matter.
## An open chain of points as one curve between its two ends only - no vertices in between: a straight line, or a
## cubic bend (a path of its two ends, shaped by hand: their handles fitted to the points, least squares) when that
## keeps within `tol_frac` of its length of every point. {} - it bends too much for one span.
static func two_point_curve(pts: PackedVector3Array, tol_frac := 0.01) -> Dictionary:
	if pts.size() < 2:
		return {}
	var a := pts[0]
	var b := pts[pts.size() - 1]
	var length := 0.0
	for i in range(1, pts.size()):
		length += pts[i - 1].distance_to(pts[i])
	var tol := maxf(length * tol_frac, 1e-4)
	var straight := true
	var tol_line := maxf(length * minf(tol_frac, 0.002), 1e-4)   # (straight only if it is - a loose fit's bend kept)
	for q in pts:
		if Geometry3D.get_closest_point_to_segment(q, a, b).distance_to(q) > tol_line:
			straight = false
			break
	if straight:
		return {"kind": "line", "ctrl": PackedVector3Array([a, b]), "closed": false, "n": _any_n(a, b)}
	# (each point's place along it by length; the two inner control points solved for, the ends fixed)
	var ts := PackedFloat32Array([0.0])
	var run := 0.0
	for i in range(1, pts.size()):
		run += pts[i - 1].distance_to(pts[i])
		ts.append(run / maxf(length, 1e-12))
	var c11 := 0.0
	var c12 := 0.0
	var c22 := 0.0
	var x1 := Vector3.ZERO
	var x2 := Vector3.ZERO
	for i in pts.size():
		var t := ts[i]
		var u := 1.0 - t
		var b1 := 3.0 * u * u * t
		var b2 := 3.0 * u * t * t
		var r := pts[i] - (a * (u * u * u) + b * (t * t * t))
		c11 += b1 * b1
		c12 += b1 * b2
		c22 += b2 * b2
		x1 += r * b1
		x2 += r * b2
	var det := c11 * c22 - c12 * c12
	if absf(det) < 1e-12:
		return {}
	var p1 := (x1 * c22 - x2 * c12) / det
	var p2 := (x2 * c11 - x1 * c12) / det
	# (close enough everywhere: each point's distance from the curve, sampled finely)
	var smp := PackedVector3Array()
	for j in 65:
		var t := j / 64.0
		var u := 1.0 - t
		smp.append(a * (u * u * u) + p1 * (3.0 * u * u * t) + p2 * (3.0 * u * t * t) + b * (t * t * t))
	for q in pts:
		var best := INF
		for j in 64:
			best = minf(best, Geometry3D.get_closest_point_to_segment(q, smp[j], smp[j + 1]).distance_to(q))
		if best > tol:
			return {}
	return {"kind": "path", "ctrl": PackedVector3Array([a, b]), "closed": false, "sharp": PackedByteArray([2, 2]),
		"tout": PackedVector3Array([(p1 - a) * 3.0, Vector3.ZERO]), "tin": PackedVector3Array([Vector3.ZERO, (b - p2) * 3.0]), "n": _any_n(a, b)}


static func chain_curve(pts: PackedVector3Array, closed: bool, must := {}) -> Dictionary:
	var inner_must := false
	for i in range(1, pts.size() - 1):
		if must.has(key(pts[i])):
			inner_must = true
	if closed and not must.is_empty():
		for q in pts:
			if must.has(key(q)):
				inner_must = true
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for q in pts:
		lo = lo.min(q)
		hi = hi.max(q)
	var size := maxf((hi - lo).length(), 1e-6)
	var tol := maxf(size * 2e-3, 2e-4)
	var n := _normal(pts, closed)
	var flat := n != Vector3.ZERO
	if flat:
		for q in pts:
			if absf((q - pts[0]).dot(n)) > tol:
				flat = false
				break
	if not closed:
		var a := pts[0]
		var b := pts[pts.size() - 1]
		var straight := true
		for q in pts:
			if Geometry3D.get_closest_point_to_segment(q, a, b).distance_to(q) > tol:
				straight = false
				break
		if straight and not inner_must:
			return {"kind": "line", "ctrl": PackedVector3Array([a, b]), "closed": false, "n": n if flat else _any_n(a, b)}
		var mid := pts[pts.size() / 2]
		var ctr := CT.circumcentre(a, mid, b)
		if ctr != Vector3.INF and flat and not inner_must:
			var r := ctr.distance_to(a)
			var round_ := true
			for q in pts:
				if absf(q.distance_to(ctr) - r) > tol:
					round_ = false
					break
			if round_:
				return {"kind": "arc", "ctrl": PackedVector3Array([a, mid, b]), "closed": false, "n": n}
		# (bending gently through its points: a path, smooth there - sharp only where it turns hard - with
		# as few points as keep the smooth path on the edge)
		var fp := fit_points(pts, false, must, maxf(size * 0.004, 5e-4))
		var ln: PackedVector3Array = fp["ctrl"]
		var sharp: PackedByteArray = fp["sharp"]
		var smooth_n := 0
		for i in range(1, ln.size() - 1):
			if sharp[i] == 0:
				smooth_n += 1
		if smooth_n > 0:
			return {"kind": "path", "ctrl": ln, "closed": false, "sharp": sharp, "n": n if flat else _any_n(a, b)}
		return {"kind": "line", "ctrl": ln, "closed": false, "n": n if flat else _any_n(a, b)}
	if inner_must:
		# (a loop other edges meet: a path through those points, smooth between)
		var fp2 := fit_points(pts, true, must, maxf(size * 0.004, 5e-4))
		return {"kind": "path", "ctrl": fp2["ctrl"], "closed": true, "sharp": fp2["sharp"], "n": n if n != Vector3.ZERO else Vector3.UP}
	if flat:
		var ctr := Vector3.ZERO
		for q in pts:
			ctr += q
		ctr /= pts.size()
		var r := 0.0
		for q in pts:
			r += q.distance_to(ctr)
		r /= pts.size()
		var round_ := pts.size() >= 8
		for q in pts:
			if absf(q.distance_to(ctr) - r) > tol:
				round_ = false
				break
		if round_:
			return {"kind": "circle", "ctrl": PackedVector3Array([ctr, pts[0]]), "closed": true, "n": n}
		var u := CT._any_perp(n)
		var v := n.cross(u)
		var f := PackedVector2Array()
		for q in pts:
			f.append(Vector2((q - pts[0]).dot(u), (q - pts[0]).dot(v)))
		var fit: Dictionary = CT.fit_path(CT._tidy(f))
		if not fit.is_empty():
			var k3 := PackedVector3Array()
			for q: Vector2 in fit["pts"]:
				k3.append(pts[0] + u * q.x + v * q.y)
			var e := {"kind": "path" if fit["curved"] else "line", "ctrl": k3, "closed": true, "n": n}
			if fit["curved"]:
				e["sharp"] = fit["sharp"]
			return e
	return {"kind": "line", "ctrl": _lean(pts, tol, true), "closed": true, "n": n if n != Vector3.ZERO else Vector3.UP}


## A chain's points for a smooth path: its ends, the points other edges meet (`must`) and its corners
## (where it turns over 30° in a step) - those sharp at corners - then, one at a time, the point the path
## through them strays furthest from, till none is `tol` off. {ctrl, sharp}.
static func fit_points(pts: PackedVector3Array, closed: bool, must: Dictionary, tol: float) -> Dictionary:
	var n := pts.size()
	var keep := PackedByteArray()
	keep.resize(n)
	var corner := PackedByteArray()
	corner.resize(n)
	if not closed:
		keep[0] = 1
		keep[n - 1] = 1
	for i in n:
		if must.has(key(pts[i])):
			keep[i] = 1
		var has_prev := closed or i > 0
		var has_next := closed or i < n - 1
		if has_prev and has_next:
			var d0 := (pts[i] - pts[(i - 1 + n) % n]).normalized()
			var d1 := (pts[(i + 1) % n] - pts[i]).normalized()
			if d0.angle_to(d1) > deg_to_rad(30.0):
				keep[i] = 1
				corner[i] = 1
	if closed:
		var cnt := 0
		for i in n:
			cnt += keep[i]
		if cnt < 3:
			keep[0] = 1
			keep[n / 3] = 1
			keep[2 * n / 3] = 1
	for it in n:
		var ctrl := PackedVector3Array()
		var sharp := PackedByteArray()
		var idx := []
		for i in n:
			if keep[i]:
				ctrl.append(pts[i])
				sharp.append(corner[i])
				idx.append(i)
		if (not closed and ctrl.size() >= n) or (closed and ctrl.size() >= n):
			return {"ctrl": ctrl, "sharp": sharp}
		var c := {"kind": "path", "ctrl": ctrl, "closed": closed, "sharp": sharp}
		var smp := CT.sample(c)
		if closed:
			smp.append(smp[0])
		var worst := -1.0
		var wi := -1
		for i in n:
			if keep[i]:
				continue
			var best := INF
			for m in range(1, smp.size()):
				best = minf(best, Geometry3D.get_closest_point_to_segment(pts[i], smp[m - 1], smp[m]).distance_squared_to(pts[i]))
			if best > worst:
				worst = best
				wi = i
		if wi < 0 or sqrt(worst) <= tol:
			return {"ctrl": ctrl, "sharp": sharp}
		keep[wi] = 1
	return {"ctrl": pts.duplicate(), "sharp": corner}


static func _normal(pts: PackedVector3Array, closed: bool) -> Vector3:
	var n := Vector3.ZERO
	var m := pts.size()
	for i in m:   # (Newell's)
		var a := pts[i]
		var b := pts[(i + 1) % m]
		n += Vector3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
	if n.length() > 1e-9:
		return n.normalized()
	if m >= 3:   # (a straight-ish open chain: any plane through it)
		for i in range(1, m - 1):
			var c := (pts[i] - pts[0]).cross(pts[m - 1] - pts[0])
			if c.length() > 1e-9:
				return c.normalized()
	return Vector3.ZERO


static func _any_n(a: Vector3, b: Vector3) -> Vector3:
	var d := (b - a).normalized()
	if d == Vector3.ZERO:
		return Vector3.UP
	return CT._any_perp(d)


## The points that matter (Douglas-Peucker within `tol`).
static func _lean(pts: PackedVector3Array, tol: float, closed: bool, must := {}) -> PackedVector3Array:
	if pts.size() <= 2:
		return pts.duplicate()
	var keep := PackedByteArray()
	keep.resize(pts.size())
	keep[0] = 1
	keep[pts.size() - 1] = 1
	if closed:   # (a loop: split at its point furthest from the first)
		var best := -1.0
		var far := 0
		for i in pts.size():
			var d := pts[i].distance_to(pts[0])
			if d > best:
				best = d
				far = i
		keep[far] = 1
	for i in pts.size():
		if must.has(key(pts[i])):
			keep[i] = 1   # (a point other edges meet: kept - the curves stay joined there)
	var fixed := []
	for i in pts.size():
		if keep[i]:
			fixed.append(i)
	for j in fixed.size() - 1:
		_dp(pts, fixed[j], fixed[j + 1], tol, keep)
	var out := PackedVector3Array()
	for i in pts.size():
		if keep[i]:
			out.append(pts[i])
	return out


static func _dp(pts: PackedVector3Array, i0: int, i1: int, tol: float, keep: PackedByteArray) -> void:
	if i1 <= i0 + 1:
		return
	var best := -1.0
	var bi := -1
	for i in range(i0 + 1, i1):
		var d := Geometry3D.get_closest_point_to_segment(pts[i], pts[i0], pts[i1]).distance_to(pts[i])
		if d > best:
			best = d
			bi = i
	if best > tol:
		keep[bi] = 1
		_dp(pts, i0, bi, tol, keep)
		_dp(pts, bi, i1, tol, keep)


## Where each point of a chain sits along its curve: a fraction (0..1) along the curve's sampled line.
static func params(pts: PackedVector3Array, c: Dictionary) -> PackedFloat32Array:
	var s := CT.sample(c)
	if c.get("closed", false):
		s.append(s[0])
	var lens := PackedFloat32Array([0.0])
	for i in range(1, s.size()):
		lens.append(lens[i - 1] + s[i - 1].distance_to(s[i]))
	var total := maxf(lens[lens.size() - 1], 1e-9)
	var out := PackedFloat32Array()
	for q in pts:
		var best := INF
		var bt := 0.0
		for i in range(1, s.size()):
			var cp := Geometry3D.get_closest_point_to_segment(q, s[i - 1], s[i])
			var d := cp.distance_to(q)
			if d < best:
				best = d
				bt = (lens[i - 1] + s[i - 1].distance_to(cp)) / total
		out.append(bt)
	return out


## How a place along curve `c0` (a fraction of its length) carries over to `c1` - the same curve
## reshaped: span by span between its points, so pulling one stretch of a long edge out doesn't slide the
## points on its other stretches along it (past its corners). [[place on c0, place on c1]...] in order,
## or [] - the same fraction (a different number of points, a circle...).
static func span_map(c0: Dictionary, c1: Dictionary) -> Array:
	var k0: PackedVector3Array = c0.get("ctrl", PackedVector3Array())
	var k1: PackedVector3Array = c1.get("ctrl", PackedVector3Array())
	if str(c0["kind"]) != str(c1["kind"]) or not str(c0["kind"]) in ["path", "spline", "line"] or k0.size() != k1.size() or k0.size() < 3 or bool(c0.get("closed", false)) != bool(c1.get("closed", false)):
		return []
	var f0 := params(k0, c0)
	var f1 := params(k1, c1)
	var pairs := []
	for i in f0.size():
		pairs.append([f0[i], f1[i]])
	pairs.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	if float(pairs[0][0]) > 1e-6:
		pairs.push_front([0.0, 0.0])
	if float(pairs[pairs.size() - 1][0]) < 1.0 - 1e-6:
		pairs.append([1.0, 1.0])
	for i in range(1, pairs.size()):
		if float(pairs[i][1]) < float(pairs[i - 1][1]) - 1e-6:
			return []   # (its points not in the same order along it: as a whole)
	return pairs


## A place along a curve carried over by span_map's `m`.
static func map_t(m: Array, t: float) -> float:
	if m.is_empty():
		return t
	for i in range(1, m.size()):
		var a0 := float(m[i - 1][0])
		var b0 := float(m[i][0])
		if t <= b0 or i == m.size() - 1:
			var w := clampf((t - a0) / maxf(b0 - a0, 1e-9), 0.0, 1.0)
			return lerpf(float(m[i - 1][1]), float(m[i][1]), w)
	return t


## The point a fraction `t` along curve `c`'s sampled line.
static func at(c: Dictionary, t: float) -> Vector3:
	var s := CT.sample(c)
	if c.get("closed", false):
		s.append(s[0])
	if s.size() == 1:
		return s[0]
	var lens := PackedFloat32Array([0.0])
	for i in range(1, s.size()):
		lens.append(lens[i - 1] + s[i - 1].distance_to(s[i]))
	var d := clampf(t, 0.0, 1.0) * lens[lens.size() - 1]
	for i in range(1, s.size()):
		if lens[i] >= d:
			var w := (d - lens[i - 1]) / maxf(lens[i] - lens[i - 1], 1e-9)
			return s[i - 1].lerp(s[i], w)
	return s[s.size() - 1]


## Mesh `base` with its edges where the curves are now: each chain's points moved as their curve moved
## there (from `old` - the curve when the chain was traced - to `now`); a point on two edges (a corner)
## the bigger move. Shaded again.
static func deform(base: ArrayMesh, chains: Array, old: Dictionary, now: Dictionary, shade := true) -> ArrayMesh:
	var moves := {}   # weld key -> move
	var on_edge := {}   # every edge point (moved or not): held where its edge puts it
	for ch: Dictionary in chains:
		for q in (ch["pts"] as Array):
			on_edge[key(_v3(q))] = true
	for ch: Dictionary in chains:
		var id := int(ch["id"])
		if not old.has(id) or not now.has(id):
			continue
		var c0: Dictionary = old[id]
		var c1: Dictionary = now[id]
		if JSON.stringify(CT.to_json([c0])) == JSON.stringify(CT.to_json([c1])):
			continue
		var pts: Array = ch["pts"]
		var ts: Array = ch["t"]
		var round_ := str(c0["kind"]) == "circle" and str(c1["kind"]) == "circle"
		for i in pts.size():
			var p := _v3(pts[i])
			# (a round edge: each point by its angle round the centre - resized, moved or tilted, the
			# rim keeps its points where they were round it, not turned with the handle)
			var d := _round_move(p, c0, c1) if round_ else at(c1, float(ts[i])) - at(c0, float(ts[i]))
			var k := key(p)
			if not moves.has(k) or (moves[k] as Vector3).length() < d.length():
				moves[k] = d
	if moves.is_empty():
		return base
	_spread(base, moves, on_edge)
	var out := ArrayMesh.new()
	for si in base.get_surface_count():
		var a := base.surface_get_arrays(si)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for i in vs.size():
			var k := key(vs[i])
			if moves.has(k):
				vs[i] += moves[k]
		a[Mesh.ARRAY_VERTEX] = vs
		a[Mesh.ARRAY_NORMAL] = null
		a[Mesh.ARRAY_TANGENT] = null
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(si, base.surface_get_material(si))
	return CT.auto_smooth(out) if shade else out


static func _round_move(p: Vector3, c0: Dictionary, c1: Dictionary) -> Vector3:
	var k0: PackedVector3Array = c0["ctrl"]
	var k1: PackedVector3Array = c1["ctrl"]
	var n0: Vector3 = (c0.get("n", Vector3.UP) as Vector3).normalized()
	var n1: Vector3 = (c1.get("n", Vector3.UP) as Vector3).normalized()
	var r0 := maxf(k0[0].distance_to(k0[1]), 1e-9)
	var r1 := k1[0].distance_to(k1[1])
	var rel := p - k0[0]
	var off := n0 * rel.dot(n0)
	var flat := rel - off
	var turn := Basis.IDENTITY
	var ax := n0.cross(n1)
	if ax.length() > 1e-6:
		turn = Basis(ax.normalized(), n0.angle_to(n1))
	return k1[0] + turn * (flat * (r1 / r0) + off) - p


## The points of the mesh on no edge (a boolean leaves some partway up a wall, inside a face) moved
## too - each as its neighbours on the mesh move, blended out from the edges round it - so a face
## follows its edges smoothly instead of folding round the points left behind.
static func _spread(base: ArrayMesh, moves: Dictionary, on_edge: Dictionary) -> void:
	var nb := {}   # weld key -> neighbour keys
	for si in base.get_surface_count():
		var a := base.surface_get_arrays(si)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vs.size()))
		for t in range(0, ix.size(), 3):
			for j in 3:
				var p := key(vs[ix[t + j]])
				var q := key(vs[ix[t + (j + 1) % 3]])
				if p == q:
					continue
				if not nb.has(p):
					nb[p] = {}
				if not nb.has(q):
					nb[q] = {}
				nb[p][q] = true
				nb[q][p] = true
	var free := []
	for k in nb:
		if not on_edge.has(k):
			free.append(k)
	if free.is_empty():
		return
	for k in free:
		moves[k] = Vector3.ZERO
	for it in 80:   # (each free point the average of its neighbours' moves - the edges' held)
		var most := 0.0
		for k in free:
			var sum := Vector3.ZERO
			var cnt := 0
			for o in nb[k]:
				sum += moves.get(o, Vector3.ZERO)
				cnt += 1
			var nv: Vector3 = sum / maxf(cnt, 1)
			most = maxf(most, (nv - (moves[k] as Vector3)).length())
			moves[k] = nv
		if most < 1e-6:
			break


static func _v3(v: Variant) -> Vector3:
	if v is Vector3:
		return v
	if v is Array:
		return Vector3(v[0], v[1], v[2])
	return Vector3.ZERO


# --- faces: made again from their edges ---------------------------------------------------------

## The mesh's faces (its triangles in groups bounded by the edges) and the edges round each:
## [{type: flat | ruled | mesh, loops: [[[chain, reversed]...]...], n0, p0, rails?, tris?}].
## flat: its triangles all facing one way - made again by filling its edge loops; ruled: a band between
## two edges (four edges round it - two straight sides - or two closed loops) - made again as a strip
## between those two; mesh: anything else - its triangles moved with the edges.
static func faces(m, chains: Array) -> Array:
	var cedge := {}   # edge -> chain index
	var ends := []   # each chain's [start key, end key]
	for ci in chains.size():
		var pts: PackedVector3Array = _pv(chains[ci]["pts"])
		var closed := bool(chains[ci].get("closed", false))
		for j in pts.size() - 1:
			cedge[_ekey(key(pts[j]), key(pts[j + 1]))] = ci
		if closed:
			cedge[_ekey(key(pts[pts.size() - 1]), key(pts[0]))] = ci
		ends.append([key(pts[0]), key(pts[pts.size() - 1])])
	var tk := []   # each triangle: [keys, normal (area), centre, global index]
	var g := 0
	for si in m.get_surface_count():
		var a: Array = m.surface_get_arrays(si)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vs.size()))
		for t in range(0, ix.size(), 3):
			var p0 := vs[ix[t]]
			var p1 := vs[ix[t + 1]]
			var p2 := vs[ix[t + 2]]
			tk.append([[key(p0), key(p1), key(p2)], (p2 - p0).cross(p1 - p0), (p0 + p1 + p2) / 3.0, g])
			g += 1
	var by_edge := {}
	for ti in tk.size():
		var ks: Array = tk[ti][0]
		for j in 3:
			var e := _ekey(ks[j], ks[(j + 1) % 3])
			if not by_edge.has(e):
				by_edge[e] = []
			by_edge[e].append(ti)
	var face_of := PackedInt32Array()
	face_of.resize(tk.size())
	face_of.fill(-1)
	var out := []
	for t0 in tk.size():
		if face_of[t0] >= 0 or (tk[t0][1] as Vector3).length() < 1e-14:
			continue
		var fi := out.size()
		var todo := [t0]
		face_of[t0] = fi
		var members := []
		var on := {}   # chains round it
		while not todo.is_empty():
			var t: int = todo.pop_back()
			members.append(t)
			var ks: Array = tk[t][0]
			for j in 3:
				var e := _ekey(ks[j], ks[(j + 1) % 3])
				if cedge.has(e):
					on[cedge[e]] = true
					continue
				for o in by_edge.get(e, []):
					if face_of[o] < 0 and (tk[o][1] as Vector3).length() >= 1e-14:
						face_of[o] = fi
						todo.append(o)
		var nsum := Vector3.ZERO
		for t in members:
			nsum += tk[t][1]
		var flat := nsum.length() > 1e-12
		if flat:
			var nn := nsum.normalized()
			for t in members:
				if (tk[t][1] as Vector3).normalized().dot(nn) < cos(deg_to_rad(3.0)):
					flat = false
					break
		var loops := _loops(on.keys(), ends, chains)
		var probe: Array = tk[members[0]]
		var f := {"loops": loops, "p0": _arr((probe[2] as Vector3)), "n0": _arr(((nsum if flat else probe[1]) as Vector3).normalized())}
		var tris := []
		for t in members:
			tris.append(tk[t][3])
		if flat and not loops.is_empty():
			f["type"] = "flat"
		elif loops.size() == 2 and loops[0].size() == 1 and loops[1].size() == 1:
			f["type"] = "ruled"
			f["rails"] = [loops[0][0], loops[1][0]]
		elif loops.size() == 2 and loops[0].size() <= 2 and loops[1].size() <= 2:
			f["type"] = "band"   # (a band between two loops of an edge or two each: a ring each)
		elif loops.size() == 1 and loops[0].size() == 4:
			# (the two opposite edges that aren't straight - else the longer pair - its rails)
			var lp: Array = loops[0]
			var straight := func(c: Array) -> bool: return _pv(chains[int(c[0])]["pts"]).size() == 2 or _is_straight(_pv(chains[int(c[0])]["pts"]))
			var pair_a := [lp[0], lp[2]]
			var pair_b := [lp[1], lp[3]]
			if straight.call(lp[1]) and straight.call(lp[3]) and not (straight.call(lp[0]) and straight.call(lp[2])):
				f["rails"] = pair_a
			elif straight.call(lp[0]) and straight.call(lp[2]) and not (straight.call(lp[1]) and straight.call(lp[3])):
				f["rails"] = pair_b
			else:
				f["rails"] = pair_a if _len(chains, lp[0]) + _len(chains, lp[2]) >= _len(chains, lp[1]) + _len(chains, lp[3]) else pair_b
			f["type"] = "ruled"
		else:
			f["type"] = "mesh"
			f["tris"] = tris
		out.append(f)
	return out


static func _is_straight(pts: PackedVector3Array) -> bool:
	var a := pts[0]
	var b := pts[pts.size() - 1]
	var tol := maxf(a.distance_to(b) * 2e-3, 1e-5)
	for q in pts:
		if Geometry3D.get_closest_point_to_segment(q, a, b).distance_to(q) > tol:
			return false
	return true


static func _len(chains: Array, c: Array) -> float:
	var pts := _pv(chains[int(c[0])]["pts"])
	var l := 0.0
	for i in pts.size() - 1:
		l += pts[i].distance_to(pts[i + 1])
	return l


## The chains round a face put in order into loops: [[chain, reversed]...] each (a closed chain: a loop
## of its own).
static func _loops(cis: Array, ends: Array, chains: Array) -> Array:
	var left := cis.duplicate()
	var loops := []
	for ci in cis:
		if bool(chains[ci].get("closed", false)):
			loops.append([[ci, false]])
			left.erase(ci)
	while not left.is_empty():
		var first: int = left.pop_front()
		var lp := [[first, false]]
		var start: Vector3i = ends[first][0]
		var cur: Vector3i = ends[first][1]
		var guard := 0
		while cur != start and guard < 1000:
			guard += 1
			var found := false
			for ci in left:
				if ends[ci][0] == cur:
					lp.append([ci, false])
					cur = ends[ci][1]
					left.erase(ci)
					found = true
					break
				if ends[ci][1] == cur:
					lp.append([ci, true])
					cur = ends[ci][0]
					left.erase(ci)
					found = true
					break
			if not found:
				break
		loops.append(lp)
	return loops


## The solid made again from its edges as they are now: flat faces filled from their edge loops, walls
## between two edges made as strips between them, any other face's triangles moved with the edges
## (`moved`: the base's arrays with its edges moved - deform's). One surface; shaded after.
static func build(fs: Array, chains: Array, now: Dictionary, moved: Array, mat: Material) -> ArrayMesh:
	var b := CT.Shapes.B.new()
	var curve_pts := func(c: Array) -> PackedVector3Array:
		var ch: Dictionary = chains[int(c[0])]
		var cv: Dictionary = now.get(int(ch["id"]), {})
		var s := CT.sample(cv) if not cv.is_empty() else _pv(ch["pts"])
		if bool(c[1]):
			s.reverse()
		return s
	for f: Dictionary in fs:
		var n0 := _v3(f["n0"])
		match str(f["type"]):
			"flat":
				var rings := []
				for lp in f["loops"]:
					var ring := PackedVector3Array()
					for c in lp:
						var s: PackedVector3Array = curve_pts.call(c)
						if lp.size() > 1 and s.size() > 1:
							s.remove_at(s.size() - 1)   # (its end: the next edge's start)
						ring.append_array(s)
					if ring.size() >= 3:
						rings.append(ring)
				if rings.is_empty():
					continue
				rings.sort_custom(func(x, y): return absf(CT._winding(x, n0)) > absf(CT._winding(y, n0)))
				var outer: PackedVector3Array = rings[0]
				if CT._winding(outer, n0) < 0.0:
					outer.reverse()
				var holes := []
				for i in range(1, rings.size()):
					var h: PackedVector3Array = rings[i]
					if CT._winding(h, n0) > 0.0:
						h.reverse()
					holes.append(h)
				var u := (outer[1] - outer[0]).normalized()
				CT.cap(b, CT.keyhole(outer, holes), n0, u if u != Vector3.ZERO else CT._any_perp(n0))
			"ruled":
				var ra: PackedVector3Array = curve_pts.call(f["rails"][0])
				var rb: PackedVector3Array = curve_pts.call(f["rails"][1])
				var closed := bool(chains[int(f["rails"][0][0])].get("closed", false))
				var m := maxi(ra.size(), rb.size())
				if closed:
					if ra.size() != m:
						ra = CT._resample_loop(ra, m)
					if rb.size() != m:
						rb = CT._resample_loop(rb, m)
					var nr := _normal(ra, true)
					rb = CT._matched(ra, rb, nr if nr != Vector3.ZERO else Vector3.UP)
				else:
					if ra[0].distance_to(rb[0]) + ra[ra.size() - 1].distance_to(rb[rb.size() - 1]) > ra[0].distance_to(rb[rb.size() - 1]) + ra[ra.size() - 1].distance_to(rb[0]):
						rb.reverse()
					if ra.size() != m:
						ra = _resample_open(ra, m)
					if rb.size() != m:
						rb = _resample_open(rb, m)
				var P := []
				for i in m:
					P.append(PackedVector3Array([ra[i], rb[i]]))
				if closed:
					P.append(P[0])
				# (which way it faces: as the face did - its normal near where it was)
				var p0 := _v3(f["p0"])
				var best := 0
				var bd := INF
				for i in m - 1:
					var d := ((ra[i] + rb[i]) * 0.5).distance_to(p0)
					if d < bd:
						bd = d
						best = i
				var tn := (ra[best + 1] - ra[best]).cross(rb[best] - ra[best])
				if tn.dot(n0) < 0.0:
					P.reverse()
				b.sheet(P, PackedInt32Array(), PackedInt32Array(), false)
			"band":
				var rings := []
				for lp in f["loops"]:
					var ring := PackedVector3Array()
					for c in lp:
						var s: PackedVector3Array = curve_pts.call(c)
						if lp.size() > 1 and s.size() > 1:
							s.remove_at(s.size() - 1)
						ring.append_array(s)
					rings.append(ring)
				if (rings[0] as PackedVector3Array).size() < 3 or (rings[1] as PackedVector3Array).size() < 3:
					continue
				var m := maxi(96, maxi(rings[0].size(), rings[1].size()))
				var ra: PackedVector3Array = CT._resample_loop(rings[0], m)
				var rb: PackedVector3Array = CT._resample_loop(rings[1], m)
				var nr := _normal(ra, true)
				rb = CT._matched(ra, rb, nr if nr != Vector3.ZERO else Vector3.UP)
				var P := []
				for i in m:
					P.append(PackedVector3Array([ra[i], rb[i]]))
				P.append(P[0])
				var p0 := _v3(f["p0"])
				var best := 0
				var bd := INF
				for i in m - 1:
					var d := ((ra[i] + rb[i]) * 0.5).distance_to(p0)
					if d < bd:
						bd = d
						best = i
				if (ra[best + 1] - ra[best]).cross(rb[best] - ra[best]).dot(n0) < 0.0:
					P.reverse()
				b.sheet(P, PackedInt32Array(), PackedInt32Array(), false)
			_:
				var want := {}
				for t in f.get("tris", []):
					want[int(t)] = true
				var g := 0
				for a in moved:
					var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
					var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vs.size()))
					for t in range(0, ix.size(), 3):
						if want.has(g):
							var i0 := b.add(vs[ix[t]], Vector3.UP, Vector2.ZERO)
							var i1 := b.add(vs[ix[t + 1]], Vector3.UP, Vector2.ZERO)
							var i2 := b.add(vs[ix[t + 2]], Vector3.UP, Vector2.ZERO)
							b.tri(i0, i2, i1)   # (the builder's way round, as the filled faces are - all turned out at the end)
						g += 1
	var m := CT._commit(b, true)
	if m == null:
		return null
	m.surface_set_material(0, mat)
	return CT.auto_smooth(m)


static func _resample_open(s: PackedVector3Array, m: int) -> PackedVector3Array:
	var lens := PackedFloat32Array([0.0])
	for i in range(1, s.size()):
		lens.append(lens[i - 1] + s[i - 1].distance_to(s[i]))
	var total := lens[lens.size() - 1]
	var out := PackedVector3Array()
	var k := 0
	for j in m:
		var d := total * j / maxf(m - 1, 1)
		while k < s.size() - 2 and lens[k + 1] < d:
			k += 1
		var w := (d - lens[k]) / maxf(lens[k + 1] - lens[k], 1e-9)
		out.append(s[k].lerp(s[k + 1], clampf(w, 0.0, 1.0)))
	return out


## The base's arrays with its edges moved (and its other points with them) - unshaded.
static func moved_arrays(base: ArrayMesh, chains: Array, old: Dictionary, now: Dictionary) -> Array:
	var m := deform(base, chains, old, now, false)
	var out := []
	for si in m.get_surface_count():
		out.append(m.surface_get_arrays(si))
	return out


static func _pv(v: Variant) -> PackedVector3Array:
	if v is PackedVector3Array:
		return v
	var out := PackedVector3Array()
	for q in v:
		out.append(_v3(q))
	return out


static func _arr(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


# --- a clean, even mesh, moved smoothly with its edges ---------------------------------------------

## Mesh `m`'s triangles welded (points at one place made one - key()): {V: [Vector3], idx: {key: index},
## T: [PackedInt32Array]} - triangles that weld to a line or a point dropped.
static func _weld(m) -> Dictionary:
	var V := []
	var idx := {}
	var T := []
	for si in m.get_surface_count():
		var a: Array = m.surface_get_arrays(si)
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(vs.size()))
		for t in range(0, ix.size(), 3):
			var tri := PackedInt32Array()
			for j in 3:
				var k := key(vs[ix[t + j]])
				if not idx.has(k):
					idx[k] = V.size()
					V.append(vs[ix[t + j]])
				tri.append(idx[k])
			if tri[0] != tri[1] and tri[1] != tri[2] and tri[0] != tri[2]:
				T.append(tri)
	return {"V": V, "idx": idx, "T": T}


## Mesh `m` remeshed into even triangles about `L` across - its edges (the chains' points, in order)
## kept exactly: long edges split (an edge's halves on it), then edges flipped and points eased toward
## their neighbours for well-shaped triangles (only inside faces, across nearly flat edges).
## {v: PackedVector3Array, t: PackedInt32Array, chains: [vertex indices along each chain]}.
static func remesh(m, chains: Array, L: float) -> Dictionary:
	var wd := _weld(m)
	var V: Array = wd["V"]
	var idx: Dictionary = wd["idx"]
	var T: Array = wd["T"]
	# the edges: each chain's points as vertices (in order); its segments - feature edges
	var feat := {}   # "a,b" (sorted) -> chain index
	var cv := []   # each chain's vertices in order (grows as its segments split)
	for ci in chains.size():
		var pts: PackedVector3Array = _pv(chains[ci]["pts"])
		var vs := []
		for q in pts:
			vs.append(idx.get(key(q), -1))
		if bool(chains[ci].get("closed", false)) and vs.size() > 1:
			vs.append(vs[0])
		for j in vs.size() - 1:
			if vs[j] >= 0 and vs[j + 1] >= 0:
				feat[_pk(vs[j], vs[j + 1])] = ci
		cv.append(vs)
	var E := _edge_map(T)
	# split: the longest first, until none is over 4/3 L
	var hi := L * 4.0 / 3.0
	for pass_ in 12:   # (passes: every edge over the length split, the longest first)
		var long := []
		for e in E:
			var ab: PackedInt32Array = _unpk(e)
			var l: float = (V[ab[0]] as Vector3).distance_to(V[ab[1]])
			if l > hi:
				long.append([l, e])
		if long.is_empty():
			break
		long.sort_custom(func(x, y): return x[0] > y[0])
		for le in long:
			var e: String = le[1]
			if E.has(e):
				_split(e, V, T, E, feat, cv)
	# shape: flips (towards wider angles) and easing (points inside faces toward their neighbours)
	var fixed := {}
	for vs in cv:
		for v in vs:
			if v >= 0:
				fixed[v] = true
	for it in 4:
		_flips(V, T, E, feat)
		_ease(V, T, E, fixed)
	_flips(V, T, E, feat)
	var tv := PackedInt32Array()
	for tri in T:
		if tri != null:
			tv.append_array(tri)
	var pv := PackedVector3Array()
	for q in V:
		pv.append(q)
	return {"v": pv, "t": tv, "chains": cv}


static func _pk(a: int, b: int) -> String:
	return "%d,%d" % [mini(a, b), maxi(a, b)]


static func _unpk(e: String) -> PackedInt32Array:
	var p := e.split(",")
	return PackedInt32Array([int(p[0]), int(p[1])])


## Mesh `t`'s sides: {_pk(a, b): [the triangles having it...]}.
static func _tri_sides(t: PackedInt32Array) -> Dictionary:
	var by_edge := {}
	for i in t.size() / 3:
		for j in 3:
			var e := _pk(t[i * 3 + j], t[i * 3 + (j + 1) % 3])
			if not by_edge.has(e):
				by_edge[e] = []
			by_edge[e].append(i)
	return by_edge


## Triangles `tris`' open sides (each on one of them only) as they run: {vertex: the next vertex}.
static func _open_next(t: PackedInt32Array, tris: Array) -> Dictionary:
	var cnt := {}
	for ti in tris:
		for j in 3:
			var k := _pk(t[ti * 3 + j], t[ti * 3 + (j + 1) % 3])
			cnt[k] = int(cnt.get(k, 0)) + 1
	var nxt := {}
	for ti in tris:
		for j in 3:
			var a := t[ti * 3 + j]
			var b := t[ti * 3 + (j + 1) % 3]
			if int(cnt[_pk(a, b)]) == 1:
				nxt[a] = b
	return nxt


## The loops a {vertex: next vertex} map makes, each walked from the first vertex not yet taken till it's
## back (a loop that doesn't close: its last vertex's next isn't its first).
static func _loops_of(nxt: Dictionary) -> Array:
	var loops := []
	var left := nxt.duplicate()
	while not left.is_empty():
		var st: int = left.keys()[0]
		var loop := [st]
		var cur: int = left[st]
		left.erase(st)
		while cur != st and left.has(cur):
			loop.append(cur)
			var nx: int = left[cur]
			left.erase(cur)
			cur = nx
		loops.append(loop)
	return loops


## Each chain's points (edge points fv: [vertex, chain, place]) in order along it: {chain: [[place, vertex]...]},
## the chains in fv's order.
static func _by_chain(fv: Array) -> Dictionary:
	var by_c := {}
	for e in fv:
		if not by_c.has(int(e[1])):
			by_c[int(e[1])] = []
		by_c[int(e[1])].append([float(e[2]), int(e[0])])
	for ci in by_c:
		(by_c[ci] as Array).sort_custom(func(x, y): return float(x[0]) < float(y[0]))
	return by_c


## The solid's edges as sides of the mesh: each pair of points next to each other along a chain, as _pk
## keys - round past its last point back to its first, every chain.
static func _chain_sides_round(fv: Array) -> Dictionary:
	var out := {}
	var by_c := _by_chain(fv)
	for ci in by_c:
		var lst: Array = by_c[ci]
		for m in lst.size():
			var a0: int = lst[m][1]
			var b0: int = lst[(m + 1) % lst.size()][1]
			if a0 != b0:
				out[_pk(a0, b0)] = true
	return out


## The same, never round past the last point.
static func _chain_sides_open(fv: Array) -> Dictionary:
	var out := {}
	var by_c := _by_chain(fv)
	for ci in by_c:
		var lst: Array = by_c[ci]
		for m in lst.size() - 1:
			out[_pk(int(lst[m][1]), int(lst[m + 1][1]))] = true
	return out


## The same, round past the last point only on a closed chain (of more than two points).
static func _chain_sides(fv: Array, chains: Array) -> Dictionary:
	var feat := {}
	var by_c := _by_chain(fv)
	for ci in by_c:
		var lst: Array = by_c[ci]
		for m in range(1, lst.size()):
			if int(lst[m - 1][1]) != int(lst[m][1]):
				feat[_pk(int(lst[m - 1][1]), int(lst[m][1]))] = true
		if ci < chains.size() and bool(chains[ci].get("closed", false)) and lst.size() > 2:
			feat[_pk(int(lst.back()[1]), int(lst[0][1]))] = true
	return feat


static func _edge_map(T: Array) -> Dictionary:
	var E := {}
	for ti in T.size():
		if T[ti] == null:
			continue
		var tri: PackedInt32Array = T[ti]
		for j in 3:
			var e := _pk(tri[j], tri[(j + 1) % 3])
			if not E.has(e):
				E[e] = []
			E[e].append(ti)
	return E


static func _set_tri(ti: int, tri: Variant, T: Array, E: Dictionary) -> void:
	if T[ti] != null:
		var old: PackedInt32Array = T[ti]
		for j in 3:
			var e := _pk(old[j], old[(j + 1) % 3])
			if E.has(e):
				(E[e] as Array).erase(ti)
				if (E[e] as Array).is_empty():
					E.erase(e)
	T[ti] = tri
	if tri != null:
		var nt: PackedInt32Array = tri
		for j in 3:
			var e := _pk(nt[j], nt[(j + 1) % 3])
			if not E.has(e):
				E[e] = []
			E[e].append(ti)


static func _split(e: String, V: Array, T: Array, E: Dictionary, feat: Dictionary, cv: Array) -> void:
	var ab := _unpk(e)
	var a := ab[0]
	var b := ab[1]
	var m := V.size()
	V.append(((V[a] as Vector3) + (V[b] as Vector3)) * 0.5)
	for ti in (E[e] as Array).duplicate():
		var tri: PackedInt32Array = T[ti]
		var k := 0
		while not ((tri[k] == a and tri[(k + 1) % 3] == b) or (tri[k] == b and tri[(k + 1) % 3] == a)):
			k += 1
		var p := tri[k]
		var q := tri[(k + 1) % 3]
		var r := tri[(k + 2) % 3]
		_set_tri(ti, PackedInt32Array([p, m, r]), T, E)
		T.append(null)
		_set_tri(T.size() - 1, PackedInt32Array([m, q, r]), T, E)
	if feat.has(e):
		var ci: int = feat[e]
		feat.erase(e)
		feat[_pk(a, m)] = ci
		feat[_pk(m, b)] = ci
		var vs: Array = cv[ci]
		for j in vs.size() - 1:
			if (vs[j] == a and vs[j + 1] == b) or (vs[j] == b and vs[j + 1] == a):
				vs.insert(j + 1, m)
				break


static func _tri_n(V: Array, tri: PackedInt32Array) -> Vector3:
	return ((V[tri[2]] as Vector3) - V[tri[0]]).cross((V[tri[1]] as Vector3) - V[tri[0]]).normalized()


static func _flips(V: Array, T: Array, E: Dictionary, feat: Dictionary) -> void:
	for e in E.keys():
		if feat.has(e) or not E.has(e) or (E[e] as Array).size() != 2:
			continue
		var ab := _unpk(e)
		var t1: int = E[e][0]
		var t2: int = E[e][1]
		var A: PackedInt32Array = T[t1]
		var B: PackedInt32Array = T[t2]
		if _tri_n(V, A).dot(_tri_n(V, B)) < cos(deg_to_rad(12.0)):
			continue   # (a bend: flipping would change the shape)
		# (A as a, b, c with a -> b its edge; B the other way, its far point d)
		var k := 0
		while not (A[k] in ab and A[(k + 1) % 3] in ab):
			k += 1
		var a := A[k]
		var b := A[(k + 1) % 3]
		var c := A[(k + 2) % 3]
		var d := -1
		for x in B:
			if x != a and x != b:
				d = x
		if d < 0 or E.has(_pk(c, d)):
			continue
		var pa: Vector3 = V[a]
		var pb: Vector3 = V[b]
		var pc: Vector3 = V[c]
		var pd: Vector3 = V[d]
		if (pa - pc).angle_to(pb - pc) + (pa - pd).angle_to(pb - pd) <= PI + 1e-6:
			continue   # (already the wider way)
		var n1 := (pd - pc).cross(pa - pc)
		var n2 := (pb - pc).cross(pd - pc)
		if n1.dot(_tri_n(V, A)) > 0.0 or n2.dot(_tri_n(V, A)) > 0.0:
			continue   # (it would fold)
		_set_tri(t1, PackedInt32Array([c, a, d]), T, E)
		_set_tri(t2, PackedInt32Array([d, b, c]), T, E)


static func _ease(V: Array, T: Array, E: Dictionary, fixed: Dictionary) -> void:
	var nb := {}
	var nrm := {}
	for tri in T:
		if tri == null:
			continue
		var n := _tri_n(V, tri)
		for j in 3:
			var v: int = tri[j]
			if not nb.has(v):
				nb[v] = {}
				nrm[v] = Vector3.ZERO
			nb[v][tri[(j + 1) % 3]] = true
			nb[v][tri[(j + 2) % 3]] = true
			nrm[v] += n
	for v in nb:
		if fixed.has(v):
			continue
		var c := Vector3.ZERO
		for o in nb[v]:
			c += V[o]
		c /= (nb[v] as Dictionary).size()
		var n: Vector3 = (nrm[v] as Vector3).normalized()
		var d := c - (V[v] as Vector3)
		V[v] = (V[v] as Vector3) + (d - n * d.dot(n)) * 0.5


## Each vertex's neighbours (for the smooth move).
static func neighbours(t: PackedInt32Array, nv: int) -> Array:
	var nb := []
	for i in nv:
		nb.append({})
	for i in range(0, t.size(), 3):
		for j in 3:
			var a := t[i + j]
			nb[a][t[i + (j + 1) % 3]] = true
			nb[a][t[i + (j + 2) % 3]] = true
	var out := []
	for d in nb:
		out.append(PackedInt32Array((d as Dictionary).keys()))
	return out


## The edge points' moves (vertex -> move): each as its curve moved there, a corner the largest. Curves
## that didn't change move none of their points (nothing worked out for them); each changed curve sampled
## once (its line and lengths), its points' places looked up on that by halving.
static func edge_moves(fv: Array, chains: Array, old: Dictionary, now: Dictionary, v: PackedVector3Array) -> Dictionary:
	var moves := {}
	var maps := {}
	var polys := {}   # id -> [old line, old lengths, new line, new lengths] ({} - unchanged)
	for e in fv:
		var vi := int(e[0])
		var ch: Dictionary = chains[int(e[1])]
		var id := int(ch["id"])
		if not old.has(id) or not now.has(id):
			continue
		if not polys.has(id):
			var c0: Dictionary = old[id]
			var c1: Dictionary = now[id]
			if _same_curve(c0, c1):
				polys[id] = []
			else:
				var pa := _poly(c0)
				var pb := _poly(c1)
				polys[id] = [pa[0], pa[1], pb[0], pb[1]]
				maps[id] = span_map(c0, c1)
		var pl: Array = polys[id]
		var d := Vector3.ZERO
		if not pl.is_empty():
			var c0: Dictionary = old[id]
			var c1: Dictionary = now[id]
			if str(c0["kind"]) == "circle" and str(c1["kind"]) == "circle":
				d = _round_move(v[vi], c0, c1)
			else:
				var t := float(e[2])
				d = _at_poly(pl[2], pl[3], map_t(maps[id], t)) - _at_poly(pl[0], pl[1], t)
		if not moves.has(vi) or (moves[vi] as Vector3).length() < d.length():
			moves[vi] = d
	return moves


## Two curves the same shape (the same kind, points and settings).
static func _same_curve(a: Dictionary, b: Dictionary) -> bool:
	if str(a.get("kind", "")) != str(b.get("kind", "")) or bool(a.get("closed", false)) != bool(b.get("closed", false)):
		return false
	# (within a hair: a curve read back from text isn't moved for its last digits)
	for k in ["ctrl", "tin", "tout"]:
		var pa = a.get(k)
		var pb = b.get(k)
		if pa == null and pb == null:
			continue
		if pa == null or pb == null or (pa as PackedVector3Array).size() != (pb as PackedVector3Array).size():
			if k == "ctrl" or not (_all_zero(pa) and _all_zero(pb)):
				return false
			continue
		for i in (pa as PackedVector3Array).size():
			if (pa[i] as Vector3).distance_squared_to(pb[i]) > 1e-12:
				return false
	if Array(a.get("sharp", PackedByteArray())) != Array(b.get("sharp", PackedByteArray())):
		return false
	var ra = a.get("radii", PackedFloat32Array())
	var rb = b.get("radii", PackedFloat32Array())
	if (ra as PackedFloat32Array).size() != (rb as PackedFloat32Array).size():
		return false
	for i in (ra as PackedFloat32Array).size():
		if absf(float(ra[i]) - float(rb[i])) > 1e-6:
			return false
	return (a.get("n", Vector3.UP) as Vector3).distance_squared_to(b.get("n", Vector3.UP)) < 1e-12


static func _all_zero(v) -> bool:
	if v == null:
		return true
	for q in (v as PackedVector3Array):
		if q != Vector3.ZERO:
			return false
	return true


## Curve `c`'s sampled line (closed: back to its start) and the length along it at each point.
static func _poly(c: Dictionary) -> Array:
	var s := CT.sample(c)
	if c.get("closed", false) and s.size() > 0:
		s.append(s[0])
	var lens := PackedFloat32Array([0.0])
	for i in range(1, s.size()):
		lens.append(lens[i - 1] + s[i - 1].distance_to(s[i]))
	return [s, lens]


## The point a fraction `t` along a sampled line (`_poly`), found by halving.
static func _at_poly(s: PackedVector3Array, lens: PackedFloat32Array, t: float) -> Vector3:
	if s.size() == 1:
		return s[0]
	var d := clampf(t, 0.0, 1.0) * lens[lens.size() - 1]
	var lo := 1
	var hi := s.size() - 1
	while lo < hi:
		var mid := (lo + hi) >> 1
		if lens[mid] >= d:
			hi = mid
		else:
			lo = mid + 1
	var w := (d - lens[lo - 1]) / maxf(lens[lo] - lens[lo - 1], 1e-9)
	return s[lo - 1].lerp(s[lo], w)

## Every point's move: the edge points' as given, the others blended smoothly from them across the
## mesh (each the average of its neighbours', worked out from `start` - the last time's - till still).
static func smooth_moves(nv: int, nb: Array, fixed: Dictionary, start: PackedVector3Array, max_it := 400) -> PackedVector3Array:
	var d := start.duplicate() if start.size() == nv else PackedVector3Array()
	if d.size() != nv:
		d.resize(nv)
	for v in fixed:
		d[v] = fixed[v]
	for it in max_it:
		var most := 0.0
		for i in nv:
			if fixed.has(i):
				continue
			var n: PackedInt32Array = nb[i]
			if n.is_empty():
				continue
			var s := Vector3.ZERO
			for o in n:
				s += d[o]
			s /= n.size()
			most = maxf(most, s.distance_squared_to(d[i]))
			d[i] = s
		if most < 1e-12:
			break
	return d


## A baked mesh's points lying on its edges but not yet counted as theirs (a wall's rows up its side
## edge - the walls either side each with their own) welded into one and put in `fv` in their place along
## the edge, so moving that edge moves them. `old`: chain id -> its curve as the mesh was made.
## {fv, t} - the new edge points and the triangles with the welded points (null: nothing to do).
static func tie_edges(v: PackedVector3Array, t: PackedInt32Array, fv: Array, chains: Array, old: Dictionary) -> Variant:
	var on := {}
	for e in fv:
		on[int(e[0])] = true
	var used := {}
	for i in t:
		used[i] = true
	var extra := {}   # chain index -> [[vertex, t]...]
	var weld := {}   # vertex -> the one it's welded to
	var at_key := {}   # weld key -> vertex
	for e in fv:
		at_key[key(v[int(e[0])])] = int(e[0])
	for ci in chains.size():
		var id := int(chains[ci]["id"])
		if not old.has(id):
			continue
		var c: Dictionary = old[id]
		var s := CT.sample(c)
		if c.get("closed", false):
			s.append(s[0])
		if s.size() < 2:
			continue
		var box := AABB(s[0], Vector3.ZERO)
		var total := 0.0
		for i in range(1, s.size()):
			box = box.expand(s[i])
			total += s[i - 1].distance_to(s[i])
		var tol := maxf(total * 1e-4, 1e-6)
		box = box.grow(tol)
		var pts := PackedVector3Array()
		var vis := []
		for vi in used:
			if on.has(vi) or weld.has(vi) or not box.has_point(v[vi]):
				continue
			var best := INF
			for i in range(1, s.size()):
				best = minf(best, Geometry3D.get_closest_point_to_segment(v[vi], s[i - 1], s[i]).distance_to(v[vi]))
				if best < tol:
					break
			if best < tol:
				var k := key(v[vi])
				if at_key.has(k):
					if int(at_key[k]) != vi:
						weld[vi] = at_key[k]
					continue
				at_key[k] = vi
				pts.append(v[vi])
				vis.append(vi)
		if vis.is_empty():
			continue
		var ts := params(pts, c)
		var lst := []
		for j in vis.size():
			lst.append([vis[j], ts[j]])
		extra[ci] = lst
	if extra.is_empty() and weld.is_empty():
		return null
	var nt := t.duplicate()
	for i in nt.size():
		if weld.has(nt[i]):
			nt[i] = weld[nt[i]]
	var by_chain := {}
	for e in fv:
		var ci := int(e[1])
		if not by_chain.has(ci):
			by_chain[ci] = []
		by_chain[ci].append([int(e[0]), float(e[2])])
	for ci in extra:
		var lst: Array = by_chain.get(ci, [])
		lst.append_array(extra[ci])
		var closed := bool(chains[ci].get("closed", false))
		var first: float = float(lst[0][1]) if closed and not lst.is_empty() else 0.0
		lst.sort_custom(func(a, b): return fposmod(float(a[1]) - first, 1.0) < fposmod(float(b[1]) - first, 1.0) if closed else float(a[1]) < float(b[1]))
		by_chain[ci] = lst
	var out := []
	for ci in chains.size():
		for e in by_chain.get(ci, []):
			out.append([e[0], ci, e[1]])
	return {"fv": out, "t": nt}


## The mesh's edges lying along the solid's edges: {_pk(a, b): true} for each mesh edge whose ends are both
## on one chain (fv) and whose middle is on that chain's curve (`old`: id -> the curve the mesh was made
## for) - not a chord across a cap between two points of one rim.
static func feature_edges(v: PackedVector3Array, t: PackedInt32Array, fv: Array, chains: Array, old: Dictionary) -> Dictionary:
	var on := {}   # vertex -> [chain indices]
	for e in fv:
		var vi := int(e[0])
		if not on.has(vi):
			on[vi] = []
		on[vi].append(int(e[1]))
	var polys := {}
	var tols := {}
	var out := {}
	for i in range(0, t.size(), 3):
		for j in 3:
			var a := t[i + j]
			var b := t[i + (j + 1) % 3]
			if not on.has(a) or not on.has(b):
				continue
			var k := _pk(a, b)
			if out.has(k):
				continue
			var mid := (v[a] + v[b]) * 0.5
			for ci in on[a]:
				if not ci in on[b]:
					continue
				if not polys.has(ci):
					var id := int(chains[ci]["id"])
					var s := CT.sample(old[id]) if old.has(id) else PackedVector3Array()
					if not s.is_empty() and bool(chains[ci].get("closed", false)):
						s.append(s[0])
					var total := 0.0
					for m in range(1, s.size()):
						total += s[m - 1].distance_to(s[m])
					polys[ci] = s
					tols[ci] = maxf(total * 2e-3, 1e-5)
				var s: PackedVector3Array = polys[ci]
				if s.size() < 2:
					out[k] = true   # (no curve to check against: as before)
					break
				var best := INF
				for m in range(1, s.size()):
					best = minf(best, Geometry3D.get_closest_point_to_segment(mid, s[m - 1], s[m]).distance_to(mid))
				if best < float(tols[ci]):
					out[k] = true
					break
	# (and wherever faces meet at a real corner - over 45° - an edge, curve or not: a wall never runs
	# on into the top beside it)
	corner_edges(v, t, out)
	return out


## The mesh's edges where its faces meet at a real corner (over 80°) put into `out` ({_pk(a, b): true}).
static func corner_edges(v: PackedVector3Array, t: PackedInt32Array, out: Dictionary) -> void:
	var by_n := {}
	for i in range(0, t.size(), 3):
		var nrm := (v[t[i + 2]] - v[t[i]]).cross(v[t[i + 1]] - v[t[i]])
		for j in 3:
			var e := _pk(t[i + j], t[i + (j + 1) % 3])
			if not by_n.has(e):
				by_n[e] = []
			by_n[e].append(nrm)
	var c45 := cos(deg_to_rad(80.0))   # (carrying on - not turning back: a kink a boolean left is a corner on one edge)
	for e in by_n:
		var ns: Array = by_n[e]
		if ns.size() == 2 and (ns[0] as Vector3).length() > 1e-14 and (ns[1] as Vector3).length() > 1e-14 and (ns[0] as Vector3).normalized().dot((ns[1] as Vector3).normalized()) < c45:
			out[e] = true
