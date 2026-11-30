extends "res://scripts/editor/mesh/edge_net/net_fill.gd"
## EdgeNet 6/7 - a solid's faces made ready for grids: rims as chains, closed shapes and big faces cut,
## crease lines and the paths between edges.
## EdgeNet is one class in a chain of files, each extending the one before: edge_net/net_trace < net_caps <
## net_tidy < net_quads < net_fill < net_rims < edge_net.gd. Call it all through edge_net.gd (EdgeNet / EN);
## a function may call any in its own file or the files below it. The settings (static vars) are in net_trace.

## The shortest way along the mesh's sides (`adj`) from any of `from` to any of `to` - not through `used`
## points nor rim points (`bnd`) other than its two ends. [points...] or [].
static func _shortest(v: PackedVector3Array, adj: Dictionary, from: Array, to: Dictionary, used: Dictionary, bnd: Dictionary) -> Array:
	var dist := {}
	var prev := {}
	var open := []   # [distance, point] - kept sorted cheaply (a binary heap would be quicker on huge faces)
	for s in from:
		if used.has(s) and not bnd.has(s):
			continue
		dist[s] = 0.0
		prev[s] = -1
		open.append([0.0, s])
	var src := {}
	for s in from:
		src[s] = true
	while not open.is_empty():
		var bi := 0
		for i in open.size():
			if float(open[i][0]) < float(open[bi][0]):
				bi = i
		var cur: Array = open[bi]
		open[bi] = open.back()
		open.pop_back()
		var x: int = cur[1]
		if float(cur[0]) > float(dist.get(x, INF)):
			continue
		if to.has(x) and not src.has(x):
			var path := [x]
			while int(prev[path.back()]) >= 0:
				path.append(prev[path.back()])
			path.reverse()
			return path
		for y in adj.get(x, {}):
			if used.has(y) and not to.has(y):
				continue
			if bnd.has(y) and not to.has(y):
				continue   # (along a rim: not a cut through the face)
			var nd: float = float(cur[0]) + v[x].distance_to(v[y])
			if nd < float(dist.get(y, INF)):
				dist[y] = nd
				prev[y] = x
				open.append([nd, y])
	return []


## The mesh's open borders that none of its edges runs along, made edges for the layout (appended after
## `chains`; let go of after, like the cuts) - a face with such a rim can be laid out like any other. Each
## border a loop (closed) or, where an edge meets it, runs between those points. {fv, chains}.
static func rim_chains(v: PackedVector3Array, t: PackedInt32Array, fv_in: Array, chains_in: Array) -> Dictionary:
	var fv := fv_in.duplicate(true)
	var chains := chains_in.duplicate(true)
	var on := {}
	for e in fv:
		on[int(e[0])] = true
	var edge_side := _chain_sides_round(fv)
	var cnt := {}
	for i in range(0, t.size(), 3):
		for j in 3:
			var k := _pk(t[i + j], t[i + (j + 1) % 3])
			cnt[k] = int(cnt.get(k, 0)) + 1
	var nxt := {}   # open sides no edge runs along, as the triangles run
	for i in range(0, t.size(), 3):
		for j in 3:
			var a := t[i + j]
			var b := t[i + (j + 1) % 3]
			var k := _pk(a, b)
			if int(cnt[k]) == 1 and not edge_side.has(k):
				nxt[a] = b
	if nxt.is_empty():
		return {"fv": fv, "chains": chains}
	var prv := {}
	for a in nxt:
		prv[nxt[a]] = a
	var done := {}
	for s0 in nxt.keys():
		if done.has(s0):
			continue
		# (start where an edge meets the border, or anywhere on a loop with none)
		var st: int = s0
		var guard := 0
		while prv.has(st) and not on.has(st) and prv[st] != s0 and guard < 100000:
			st = prv[st]
			guard += 1
		var run := [st]
		var cur := st
		while nxt.has(cur) and not done.has(cur):
			done[cur] = true
			cur = nxt[cur]
			run.append(cur)
			if cur == st or on.has(cur):
				break
		var closed: bool = run.size() > 2 and run.back() == run[0]
		if closed:
			run.pop_back()
		if run.size() < 2:
			continue
		var ci := chains.size()
		chains.append({"id": -2000 - ci, "closed": closed})
		var total := 0.0
		for i in range(1, run.size()):
			total += v[run[i - 1]].distance_to(v[run[i]])
		if closed:
			total += v[run.back()].distance_to(v[run[0]])
		var acc := 0.0
		for i in run.size():
			if i > 0:
				acc += v[run[i - 1]].distance_to(v[run[i]])
			fv.append([int(run[i]), ci, acc / maxf(total, 1e-12)])
	return {"fv": fv, "chains": chains}


## An edge's listed points cleaned up (for the layout): points no triangle uses dropped, and a point that
## breaks the edge's run - its neighbours along the edge are joined by a side of the mesh, it isn't - dropped
## (left over by edits: the run went round it). The rest as they were. [[vertex, chain, place]...].
static func clean_edge_points(t: PackedInt32Array, fv: Array, chains: Array) -> Array:
	var used := {}
	var side := {}
	for i in range(0, t.size(), 3):
		for j in 3:
			used[t[i + j]] = true
			side[_pk(t[i + j], t[i + (j + 1) % 3])] = true
	var by_c := {}
	for e in fv:
		if not used.has(int(e[0])):
			continue
		if not by_c.has(int(e[1])):
			by_c[int(e[1])] = []
		by_c[int(e[1])].append(e)
	var out := []
	for ci in by_c:
		var lst: Array = by_c[ci]
		lst.sort_custom(func(x, y): return float(x[2]) < float(y[2]))
		var closed: bool = ci < chains.size() and bool(chains[ci].get("closed", false))
		var changed := false   # (dropping a run-breaking point broke more than it mended - unused points only, for now)
		var guard := 0
		while changed and guard < 50:
			changed = false
			guard += 1
			var n := lst.size()
			if n < 3:
				break
			for i in n:
				if not closed and (i == 0 or i == n - 1):
					continue
				var a: int = lst[(i - 1 + n) % n][0]
				var m: int = lst[i][0]
				var b: int = lst[(i + 1) % n][0]
				if a == m or m == b:
					continue
				if not side.has(_pk(a, m)) and side.has(_pk(a, b)):
					lst.remove_at(i)
					changed = true
					break
				if not side.has(_pk(m, b)) and side.has(_pk(a, b)):
					lst.remove_at(i)
					changed = true
					break
		out.append_array(lst)
	return out


## Each closed piece of the mesh with no edge on it (a blob, a capsule) cut across its middle - square to its
## longest way, through its centre - by a loop of the mesh's sides: a chain of its own (appended, let go of
## after), so it's two caps the layout can grid. {fv, chains}.
static func split_closed(v: PackedVector3Array, t: PackedInt32Array, fv_in: Array, chains_in: Array) -> Dictionary:
	var fv := fv_in.duplicate(true)
	var chains := chains_in.duplicate(true)
	var on := {}
	for e in fv:
		on[int(e[0])] = true
	var nt := t.size() / 3
	var by_e := _tri_sides(t)
	var comp := PackedInt32Array()
	comp.resize(nt)
	comp.fill(-1)
	var nc := 0
	for t0 in nt:
		if comp[t0] >= 0:
			continue
		var members := [t0]
		comp[t0] = nc
		var todo := [t0]
		while not todo.is_empty():
			var ti: int = todo.pop_back()
			for j in 3:
				for o in by_e[_pk(t[ti * 3 + j], t[ti * 3 + (j + 1) % 3])]:
					if comp[o] < 0:
						comp[o] = nc
						todo.append(o)
						members.append(o)
		nc += 1
		# (closed - every side two triangles - and no edge on it)
		var closed := true
		var bare := true
		var lo := Vector3.INF
		var hi := -Vector3.INF
		var ctr := Vector3.ZERO
		for ti in members:
			for j in 3:
				var vi := t[ti * 3 + j]
				if on.has(vi):
					bare = false
				if (by_e[_pk(vi, t[ti * 3 + (j + 1) % 3])] as Array).size() != 2:
					closed = false
				lo = lo.min(v[vi])
				hi = hi.max(v[vi])
				ctr += v[vi]
		if not closed or not bare or members.size() < 8:
			continue
		ctr /= members.size() * 3
		var ext := hi - lo
		var axis := Vector3.RIGHT if ext.x >= ext.y and ext.x >= ext.z else (Vector3.UP if ext.y >= ext.z else Vector3.BACK)
		# the triangles on the far side of the middle; the loop between them and the rest
		var far := {}
		for ti in members:
			var c := (v[t[ti * 3]] + v[t[ti * 3 + 1]] + v[t[ti * 3 + 2]]) / 3.0
			if (c - ctr).dot(axis) >= 0.0:
				far[ti] = true
		var nxt := {}
		for ti in far:
			for j in 3:
				var a := t[ti * 3 + j]
				var b := t[ti * 3 + (j + 1) % 3]
				var other: Array = (by_e[_pk(a, b)] as Array).filter(func(x): return x != ti)
				if not other.is_empty() and not far.has(other[0]):
					nxt[a] = b
		if nxt.size() < 3:
			continue
		var st: int = nxt.keys()[0]
		var loop := [st]
		var cur: int = nxt[st]
		var guard := 0
		while cur != st and nxt.has(cur) and guard < nxt.size() + 2:
			loop.append(cur)
			cur = nxt[cur]
			guard += 1
		if cur != st or loop.size() != nxt.size():
			continue   # (not one clean loop round it: left as it is)
		var ci := chains.size()
		chains.append({"id": -3000 - ci, "closed": true})
		var total := 0.0
		for i in loop.size():
			total += v[loop[i]].distance_to(v[loop[(i + 1) % loop.size()]])
		var acc := 0.0
		for i in loop.size():
			if i > 0:
				acc += v[loop[i - 1]].distance_to(v[loop[i]])
			fv.append([int(loop[i]), ci, acc / maxf(total, 1e-12)])
	return {"fv": fv, "chains": chains}


## The mesh's sharp bends that none of its edges runs along (sides where its surface turns over 35 degrees,
## in lines three sides long or more) made edges for the layout (appended, let go of after) - so rows of the
## new mesh lie exactly on them: a bend falling inside quads makes lumps and folds. {fv, chains}.
static func crease_chains(v: PackedVector3Array, t: PackedInt32Array, fv_in: Array, chains_in: Array, L := 0.0, min_len := -1.0) -> Dictionary:
	if min_len < 0.0:
		min_len = crease_min_len
	var fv := fv_in.duplicate(true)
	var chains := chains_in.duplicate(true)
	var edge_side := _chain_sides_round(fv)
	var by_e := {}
	var nt := t.size() / 3
	var tn := []
	for ti in nt:
		var n := (v[t[ti * 3 + 2]] - v[t[ti * 3]]).cross(v[t[ti * 3 + 1]] - v[t[ti * 3]])
		tn.append(n.normalized() if n.length_squared() > 1e-30 else Vector3.ZERO)
		for j in 3:
			var k := _pk(t[ti * 3 + j], t[ti * 3 + (j + 1) % 3])
			if not by_e.has(k):
				by_e[k] = []
			(by_e[k] as Array).append(ti)
	var lim := cos(deg_to_rad(crease_deg))
	var adj := {}   # crease graph: vertex -> [vertex...]
	for k in by_e:
		var tl: Array = by_e[k]
		if tl.size() != 2 or edge_side.has(k):
			continue
		var n0: Vector3 = tn[tl[0]]
		var n1: Vector3 = tn[tl[1]]
		if n0 == Vector3.ZERO or n1 == Vector3.ZERO or n0.dot(n1) > lim:
			continue
		var ab := _unpk(k)
		for x in [0, 1]:
			var a: int = ab[x]
			var b: int = ab[1 - x]
			if not adj.has(a):
				adj[a] = []
			(adj[a] as Array).append(b)
	if adj.is_empty():
		return {"fv": fv, "chains": chains}
	# lines: walked from their ends (or anywhere on a loop), breaking where three or more meet
	var used := {}
	var starts := adj.keys().filter(func(x): return (adj[x] as Array).size() != 2)
	starts.append_array(adj.keys())
	for st in starts:
		for nb in adj[st]:
			if used.has(_pk(st, nb)):
				continue
			var line := [st]
			var prev: int = st
			var cur: int = nb
			used[_pk(st, nb)] = true
			while true:
				line.append(cur)
				if (adj[cur] as Array).size() != 2 or cur == st:
					break
				var nx: int = adj[cur][0] if adj[cur][0] != prev else adj[cur][1]
				if used.has(_pk(cur, nx)):
					break
				used[_pk(cur, nx)] = true
				prev = cur
				cur = nx
			var closed: bool = line.size() > 3 and line.back() == line[0]
			if closed:
				line.pop_back()
			if line.size() < (3 if closed else 4):
				continue   # (a short nick: noise, not a bend to follow)
			var llen := 0.0
			for i in range(1, line.size()):
				llen += v[line[i - 1]].distance_to(v[line[i]])
			if closed:
				llen += v[line.back()].distance_to(v[line[0]])
				if llen < crease_loop_min * L:
					continue   # (a loop round a facet or two - a spike, not a fold: nothing lays its little face out)
			if llen < min_len * L:
				continue   # (shorter than three quads: a facet's nick, not a fold - it would cut slivers of faces)
			var ci := chains.size()
			chains.append({"id": -4000 - ci, "closed": closed})
			var total := 0.0
			for i in range(1, line.size()):
				total += v[line[i - 1]].distance_to(v[line[i]])
			if closed:
				total += v[line.back()].distance_to(v[line[0]])
			var acc := 0.0
			for i in line.size():
				if i > 0:
					acc += v[line[i - 1]].distance_to(v[line[i]])
				fv.append([int(line[i]), ci, acc / maxf(total, 1e-12)])
	return {"fv": fv, "chains": chains}


## Each edge's listed points put in the order its path really runs through the mesh: the sides of the mesh
## joining its points walked from one end (a closed one: from its first place), at a fork the way its places
## go on; its places along it worked out again by length; points the walk never reaches dropped (strays from
## old edits - in place order they made sides that aren't there, and the edge didn't cut the surface).
static func chain_paths(v: PackedVector3Array, t: PackedInt32Array, fv: Array, chains: Array) -> Array:
	var side := {}   # side -> its triangles
	for i in range(0, t.size(), 3):
		for j in 3:
			var k := _pk(t[i + j], t[i + (j + 1) % 3])
			if not side.has(k):
				side[k] = []
			(side[k] as Array).append(i / 3)
	var bent := func(k: String) -> float:   # (how sharply the surface turns over a side; an open side: 180)
		var tl: Array = side[k]
		if tl.size() != 2:
			return 180.0
		var n0 := (v[t[tl[0] * 3 + 2]] - v[t[tl[0] * 3]]).cross(v[t[tl[0] * 3 + 1]] - v[t[tl[0] * 3]])
		var n1 := (v[t[tl[1] * 3 + 2]] - v[t[tl[1] * 3]]).cross(v[t[tl[1] * 3 + 1]] - v[t[tl[1] * 3]])
		if n0.length_squared() < 1e-30 or n1.length_squared() < 1e-30:
			return 0.0
		return rad_to_deg(n0.angle_to(n1))
	var by_c := {}
	for e in fv:
		if not by_c.has(int(e[1])):
			by_c[int(e[1])] = {}
		by_c[int(e[1])][int(e[0])] = float(e[2])   # (vertex -> its place)
	var open_adj := {}   # (the mesh's open sides: vertex -> [vertex...])
	for k in side:
		if (side[k] as Array).size() == 1:
			var ab := _unpk(k)
			for x in [0, 1]:
				if not open_adj.has(ab[x]):
					open_adj[ab[x]] = []
				(open_adj[ab[x]] as Array).append(ab[1 - x])
	var out := []
	for ci in by_c:
		var place: Dictionary = by_c[ci]
		# (an open rim the edge runs along, through a point or two it never listed: those points taken in,
		# so the walk goes on round the rim)
		for x in place.keys():
			for y0 in open_adj.get(x, []):
				if place.has(y0):
					continue
				var run := [y0]
				var prev_v: int = x
				var cur_v: int = y0
				var reached := -1
				for step in 8:
					var nx := -1
					for z in open_adj.get(cur_v, []):
						if z != prev_v:
							nx = z
							break
					if nx < 0:
						break
					if place.has(nx):
						reached = nx
						break
					run.append(nx)
					prev_v = cur_v
					cur_v = nx
				if reached >= 0 and reached != x:
					for i in run.size():
						place[run[i]] = lerpf(float(place[x]), float(place[reached]), float(i + 1) / (run.size() + 1))
		var pts := place.keys()
		var closed: bool = ci < chains.size() and bool(chains[ci].get("closed", false))
		var adj := {}
		for a in pts:
			adj[a] = []
		for i in pts.size():
			for j in range(i + 1, pts.size()):
				if side.has(_pk(pts[i], pts[j])):
					(adj[pts[i]] as Array).append(pts[j])
					(adj[pts[j]] as Array).append(pts[i])
		# the start: a closed edge's lowest place; an open one's end (one neighbour), the lowest place of them
		var start: int = pts[0]
		var best := INF
		for a in pts:
			var ends_here: bool = closed or (adj[a] as Array).size() <= 1
			if ends_here and float(place[a]) < best:
				best = float(place[a])
				start = a
		var walk := [start]
		var seen := {start: true}
		var cur := start
		while true:
			var nxt := -1
			var gap := INF
			# (at a fork: the way an edge really runs - along an open rim, else along a sharp bend - before its
			# places, which old edits can leave out of order)
			var open_ones := []
			var sharp_ones := []
			for b in adj[cur]:
				if seen.has(b):
					continue
				var bb: float = bent.call(_pk(cur, b))
				if bb >= 179.0:
					open_ones.append(b)
				elif bb > 45.0:
					sharp_ones.append(b)
			var allowed: Array = open_ones if not open_ones.is_empty() else (sharp_ones if not sharp_ones.is_empty() else adj[cur])
			for b in allowed:
				if seen.has(b):
					continue
				# (the next place on: a fork resolved by the places, wrapping round a closed edge)
				var d: float = float(place[b]) - float(place[cur])
				if closed and d < 0.0:
					d += 1.0
				if d < 0.0:
					d += 10.0   # (going back: only if nothing goes on)
				if d < gap:
					gap = d
					nxt = b
			if nxt < 0:
				break
			walk.append(nxt)
			seen[nxt] = true
			cur = nxt
		if walk.size() < 2:
			for a in pts:
				out.append([a, ci, float(place[a])])   # (no path through the mesh at all: as it was)
			continue
		var total := 0.0
		for i in range(1, walk.size()):
			total += v[walk[i - 1]].distance_to(v[walk[i]])
		if closed:
			total += v[walk.back()].distance_to(v[walk[0]])
		var acc := 0.0
		for i in walk.size():
			if i > 0:
				acc += v[walk[i - 1]].distance_to(v[walk[i]])
			out.append([int(walk[i]), ci, acc / maxf(total, 1e-12)])
	return out


## Faces bigger than big_face quads cut in two, again and again till none is: across each, the shortest path
## through it between two points of its rim roughly opposite each other - short for the rim it divides - a
## chain of its own (appended, let go of after). Flattened in one piece, a big curved face's grid comes back
## uneven; its pieces flatten with far less distortion. {fv, chains}.
static func split_big(v: PackedVector3Array, t: PackedInt32Array, fv_in: Array, chains_in: Array, L: float) -> Dictionary:
	var fv := fv_in.duplicate(true)
	var chains := chains_in.duplicate(true)
	for round_i in 40:
		var feat := _chain_sides(fv, chains)
		var face: PackedInt32Array = face_of(v, t, feat)
		var nf := 0
		for f in face:
			nf = maxi(nf, f + 1)
		var f_tris := []
		var f_area := PackedFloat64Array()
		f_tris.resize(nf)
		f_area.resize(nf)
		for f in nf:
			f_tris[f] = []
		for ti in face.size():
			(f_tris[face[ti]] as Array).append(ti)
			f_area[face[ti]] += (v[t[ti * 3 + 1]] - v[t[ti * 3]]).cross(v[t[ti * 3 + 2]] - v[t[ti * 3]]).length() * 0.5
		var biggest := -1
		for f in nf:
			if f_area[f] / (L * L) > big_face and (biggest < 0 or f_area[f] > f_area[biggest]):
				biggest = f
		if biggest < 0:
			break
		var tris: Array = f_tris[biggest]
		var cnt := {}
		var adj := {}
		for ti in tris:
			for j in 3:
				var a := t[ti * 3 + j]
				var b := t[ti * 3 + (j + 1) % 3]
				var k := _pk(a, b)
				cnt[k] = int(cnt.get(k, 0)) + 1
				if not adj.has(a):
					adj[a] = {}
				if not adj.has(b):
					adj[b] = {}
				adj[a][b] = true
				adj[b][a] = true
		var nxt := {}
		for ti in tris:
			for j in 3:
				var a := t[ti * 3 + j]
				var b := t[ti * 3 + (j + 1) % 3]
				if int(cnt[_pk(a, b)]) == 1:
					nxt[a] = b
		if nxt.is_empty():
			break
		# its outer rim, in order
		var bnd := {}
		for a in nxt:
			bnd[a] = [nxt[a]]
		var st: int = nxt.keys()[0]
		var rim := [st]
		var cur: int = nxt[st]
		var guard := 0
		while cur != st and nxt.has(cur) and guard < nxt.size() + 2:
			rim.append(cur)
			cur = nxt[cur]
			guard += 1
		var M := rim.size()
		if M < 8:
			break
		var cum := PackedFloat64Array([0.0])
		for i in M:
			cum.append(cum[i] + v[rim[i]].distance_to(v[rim[(i + 1) % M]]))
		var per := cum[M]
		# candidate cuts: from a dozen points round the rim to the points about half way round from each
		var best_path := []
		var best_sc := INF
		for c in 12:
			var i0 := (c * M) / 12
			var to := {}
			for j in M:
				var d := fposmod(cum[j] - cum[i0], per)
				if d > per * 0.35 and d < per * 0.65:
					to[rim[j]] = true
			var path := _shortest(v, adj, [rim[i0]], to, {}, bnd)
			if path.size() < 3:
				continue
			var plen := 0.0
			for q in range(1, path.size()):
				plen += v[path[q - 1]].distance_to(v[path[q]])
			var sc := plen / per
			if sc < best_sc:
				best_sc = sc
				best_path = path
		if best_path.is_empty():
			break
		var ci := chains.size()
		chains.append({"id": -5000 - ci, "closed": false})
		var total := 0.0
		for q in range(1, best_path.size()):
			total += v[best_path[q - 1]].distance_to(v[best_path[q]])
		var acc := 0.0
		for q in best_path.size():
			if q > 0:
				acc += v[best_path[q - 1]].distance_to(v[best_path[q]])
			fv.append([int(best_path[q]), ci, acc / maxf(total, 1e-12)])
	return {"fv": fv, "chains": chains}
