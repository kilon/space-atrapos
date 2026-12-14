extends RefCounted
## The knife's general fill (2026-12-12, the user: "the knife tools restrictions are lifted now it can draw triangles and
## ngons" - drawn freely, STORED AS QUADS): one face's patch (a unit square, u along side 0, v along side 3) split by the
## cut's segments, whatever they make - a closed triangle or n-gon inside it, a path that crosses itself, an end inside,
## chords that no grid honours - into quads. Pure maths on the uv square; knife.gd lays the result on the surface.
##   plan(ring, inner, segs) -> {error, need: [[side, share]...], verts: [{uv, ring (index or -1), key}...], quads: [[v0..v3]...]}
##   ring: the face's boundary, counter-clockwise from corner 0: [{uv, side, share}] (corners and the side points);
##   inner: the cut's points inside the face [{uv, key}]; segs: [[a, b]...] vertex numbers (the ring's first, then inner).
## How: the segments are split where they cross each other; every part of the cut not joined to the boundary (a loop
## inside the face, an end stopping inside it) is bridged to the boundary (each vertex of a floating loop to the nearest
## boundary point it sees, an end to the nearest one); the planar graph's regions are read off by walking half-edges.
## A region of 4 corners stays a quad. An odd region cannot be made of quads (a quad mesh's boundary is even), so odd regions
## are paired along shared edges (a point at each such edge's middle - the cut's edges stay edges) or, when only one is
## left, one on the face's side (the caller adds it and the knife's evening-up carries it to the neighbour face: no
## T-junction). Every even region of 6 or more: a fan of quads round a centre point inside, else an inset ring of quads
## and the same again inside it. Never a triangle, a 5-corner face or a zero-area quad. No class_name (loaded by path).
## Since 2026-12-14 the knife (knife.gd) uses only arrange() - the regions as they come, kept as triangles / quads /
## n-gons (the user: "i want the knife to be able to make triangles and ngons"); plan() (into quads) stays for reuse.


static func _cross2(a: Vector2, b: Vector2) -> float:
	return a.x * b.y - a.y * b.x


static func _ek(a: int, b: int) -> Vector2i:
	return Vector2i(mini(a, b), maxi(a, b))


## Segments p0 - p1 and q0 - q1 meeting: [t on p, s on q] (0..1), else [].
static func _xseg(p0: Vector2, p1: Vector2, q0: Vector2, q1: Vector2) -> Array:
	var r := p1 - p0
	var s := q1 - q0
	var den := _cross2(r, s)
	if absf(den) < 1e-12:
		return []
	var qp := q0 - p0
	var t := _cross2(qp, s) / den
	var u := _cross2(qp, r) / den
	if t < -1e-6 or t > 1.0 + 1e-6 or u < -1e-6 or u > 1.0 + 1e-6:
		return []
	return [t, u]


## Edge k (a < b) is one of the boundary ring's (the ring being vertices 0..R-1 in order).
## The regions of the planar graph (half-edges walked, the face on the left of each): counter-clockwise polygons; `holes`
## gets the loops of a region that touch it at one point and run the other way.
static func _regions(V: Array, E: Array, holes: Array) -> Array:
	var regions: Array = []
	var nb := {}
	for e in E:
		for pr in [[e[0], e[1]], [e[1], e[0]]]:
			if not nb.has(pr[0]):
				nb[pr[0]] = []
			(nb[pr[0]] as Array).append(pr[1])
	for v in nb:
		var l: Array = nb[v]
		var pv: Vector2 = V[v]
		l.sort_custom(func(a, b): return (V[a] - pv).angle() < (V[b] - pv).angle())
	var done := {}
	for e in E:
		for pr in [[e[0], e[1]], [e[1], e[0]]]:
			var u: int = pr[0]
			var w: int = pr[1]
			if done.has(Vector2i(u, w)):
				continue
			var poly: Array = []
			var g := 0
			while not done.has(Vector2i(u, w)) and g < 10000:
				g += 1
				done[Vector2i(u, w)] = true
				poly.append(u)
				var l: Array = nb[w]
				var x: int = l[(l.find(u) - 1 + l.size()) % l.size()]
				u = w
				w = x
			if _area(V, poly) > 1e-14:
				for part in _simple_parts(V, poly, holes):
					regions.append(part)
	return regions


## A walked region that passes a vertex twice (a loop touching the boundary at one point, a spike) as the simple polygons
## it is made of (parts of 2 corners - a spike's edge both ways - dropped).
static func _simple_parts(V: Array, poly: Array, holes: Array) -> Array:
	var at := {}
	for i in poly.size():
		if at.has(poly[i]):
			var j: int = at[poly[i]]
			var loop: Array = poly.slice(j, i)
			var rest: Array = poly.slice(0, j) + poly.slice(i)
			var out: Array = []
			if (loop.size() >= 3 and _area(V, loop) < 0.0) or (rest.size() >= 3 and _area(V, rest) < 0.0):
				holes.append(loop if _area(V, loop) < 0.0 else rest)
				return [poly]   # (a hole touching the boundary: left whole - or bridged and read again)
			for part: Array in [loop, rest]:
				if part.size() >= 3:
					out.append_array(_simple_parts(V, part, holes))
			return out
		at[poly[i]] = i
	return [poly]


static func _is_ring(k: Vector2i, R: int) -> bool:
	return k.y < R and (k.y == k.x + 1 or (k.x == 0 and k.y == R - 1))


static func _same_side(a: Vector2, b: Vector2) -> bool:
	for c in 2:
		if (absf(a[c]) < 1e-6 and absf(b[c]) < 1e-6) or (absf(a[c] - 1.0) < 1e-6 and absf(b[c] - 1.0) < 1e-6):
			return true
	return false


static func _find(par: Array, x: int) -> int:
	while int(par[x]) != x:
		par[x] = par[int(par[x])]
		x = int(par[x])
	return x


static func _area(V: Array, poly: Array) -> float:
	var a := 0.0
	for i in poly.size():
		a += _cross2(V[poly[i]], V[poly[(i + 1) % poly.size()]])
	return a * 0.5


static func _inside(pt: Vector2, V: Array, poly: Array) -> bool:
	var inside := false
	var n := poly.size()
	for i in n:
		var a: Vector2 = V[poly[i]]
		var b: Vector2 = V[poly[(i + 1) % n]]
		if (a.y > pt.y) != (b.y > pt.y) and pt.x < (b.x - a.x) * (pt.y - a.y) / (b.y - a.y) + a.x:
			inside = not inside
	return inside


## Quad (4 vertex numbers, counter-clockwise): positive area, no bow-tie; `strict`: convex too.
static func _valid(V: Array, q: Array, strict: bool) -> bool:
	var p: Array = q.map(func(i): return V[i])
	if q[0] == q[1] or q[0] == q[2] or q[0] == q[3] or q[1] == q[2] or q[1] == q[3] or q[2] == q[3]:
		return false
	if _area(V, q) < 1e-6:
		return false
	if not _xseg(p[0], p[1], p[2], p[3]).is_empty() and not _near_end(_xseg(p[0], p[1], p[2], p[3])):
		return false
	if not _xseg(p[1], p[2], p[3], p[0]).is_empty() and not _near_end(_xseg(p[1], p[2], p[3], p[0])):
		return false
	if strict:
		for i in 4:
			if _cross2(p[(i + 1) % 4] - p[i], p[(i + 2) % 4] - p[(i + 1) % 4]) < 1e-7:
				return false
	return true


static func _near_end(h: Array) -> bool:
	return (float(h[0]) < 1e-3 or float(h[0]) > 1.0 - 1e-3) and (float(h[1]) < 1e-3 or float(h[1]) > 1.0 - 1e-3)


# --- the planar graph -----------------------------------------------------------------------------------------------

static func _visible(V: Array, E: Array, a: int, b: int) -> bool:
	var pa: Vector2 = V[a]
	var pb: Vector2 = V[b]
	if pa.distance_to(pb) < 1e-3:
		return false
	for e in E:
		var c: int = e[0]
		var d: int = e[1]
		var sa := c == a or d == a
		var sb := c == b or d == b
		if sa and sb:
			return false
		if sa or sb:
			var sh: int = a if sa else b
			var other: int = d if c == sh else c
			var dirb: Vector2 = ((pb - pa) if sa else (pa - pb)).normalized()
			var dire: Vector2 = ((V[other] as Vector2) - (V[sh] as Vector2)).normalized()
			if absf(_cross2(dirb, dire)) < 0.06 and dirb.dot(dire) > 0.0:
				return false
			continue
		if not _xseg(pa, pb, V[c], V[d]).is_empty():
			return false
	for v in V.size():
		if v == a or v == b:
			continue
		var cp := Geometry2D.get_closest_point_to_segment(V[v], pa, pb)
		if cp.distance_to(V[v]) < 2e-3:
			return false
	return true


## Bridge v to the nearest vertex of `cands` it sees: true if one was made.
static func _bridge(V: Array, E: Array, v: int, cands: Array) -> bool:
	var order := cands.duplicate()
	order.sort_custom(func(a, b): return (V[a] as Vector2).distance_to(V[v]) < (V[b] as Vector2).distance_to(V[v]))
	for t in order:
		if int(t) != v and _visible(V, E, v, int(t)):
			E.append([v, int(t)])
			return true
	return false


## The face's patch cut by the segments into regions (the knife since 2026-12-14 keeps them as faces: triangles, quads,
## n-gons): the segments split where they cross, what's not joined to the boundary bridged to it, the regions read off.
## ring entries may carry `mask` (bits: the face's sides the point is on - else a unit square's sides are worked out from
## its uv). {error} or {V: [uv...] (ring first, inner next, crossings last), keys: [inner's key or ""...], R: ring size,
## regions: [[vertex numbers, counter-clockwise]...]}.
static func arrange(ring: Array, inner: Array, segs: Array) -> Dictionary:
	var V: Array = []
	var keys: Array = []
	for r in ring:
		V.append(r["uv"])
		keys.append("")
	var R := V.size()
	for n in inner:
		V.append(n["uv"])
		keys.append(str(n.get("key", "")))
	var cuts: Array = []
	var seen := {}
	for sg in segs:
		var a: int = sg[0]
		var b: int = sg[1]
		if a == b or (a < R and b < R and (int(ring[a]["mask"]) & int(ring[b]["mask"]) != 0 if ring[a].has("mask") and ring[b].has("mask") else _same_side(V[a], V[b]))):
			continue
		if seen.has(_ek(a, b)):
			continue
		seen[_ek(a, b)] = true
		cuts.append([a, b])
	# (the segments split where they cross each other)
	var again := true
	var guard := 0
	while again and guard < 100:
		again = false
		guard += 1
		for i in cuts.size():
			for j in range(i + 1, cuts.size()):
				var A: Array = cuts[i]
				var B: Array = cuts[j]
				if A[0] == B[0] or A[0] == B[1] or A[1] == B[0] or A[1] == B[1]:
					continue
				var h := _xseg(V[A[0]], V[A[1]], V[B[0]], V[B[1]])
				if h.is_empty():
					continue
				var t: float = h[0]
				var s: float = h[1]
				var xp: Vector2 = (V[A[0]] as Vector2).lerp(V[A[1]], t)
				var vt := -1
				var bd := 2e-3   # (a crossing this close to a vertex IS that vertex: no slivers)
				for q in V.size():
					if (V[q] as Vector2).distance_to(xp) < bd:
						bd = (V[q] as Vector2).distance_to(xp)
						vt = q
				if vt < 0:
					V.append(xp)
					keys.append("")
					vt = V.size() - 1
				var add: Array = []
				for P: Array in [A, B]:
					if vt != P[0] and vt != P[1]:
						add.append([P[0], vt])
						add.append([vt, P[1]])
					else:
						add.append(P)
				cuts.remove_at(j)
				cuts.remove_at(i)
				cuts.append_array(add)
				again = true
				break
			if again:
				break
	var E: Array = []
	for i in R:
		E.append([i, (i + 1) % R])
	var have := {}
	for e in E:
		have[_ek(e[0], e[1])] = true
	for c in cuts:
		if c[0] != c[1] and not have.has(_ek(c[0], c[1])):
			have[_ek(c[0], c[1])] = true
			E.append(c)
	# (what's not joined to the boundary is bridged to it)
	var par: Array = []
	for i in V.size():
		par.append(i)
	for e in E:
		par[_find(par, e[0])] = _find(par, e[1])
	var comps := {}
	for c in cuts:
		for v in c:
			if v >= R:
				var rt := _find(par, v)
				if not comps.has(rt):
					comps[rt] = []
				if not (comps[rt] as Array).has(v):
					(comps[rt] as Array).append(v)
	var ringv: Array = range(R)
	for rt in comps:
		if rt == _find(par, 0):
			continue
		var own: Array = comps[rt]
		var first := true
		for v in own:
			var ok := _bridge(V, E, v, ringv)
			if not ok and first:
				var anyv: Array = []
				for q in V.size():
					if _find(par, q) == _find(par, 0) and not own.has(q):
						anyv.append(q)
				ok = _bridge(V, E, v, anyv)
			if ok:
				first = false
				par[_find(par, v)] = _find(par, 0)
	var deg := {}
	for e in E:
		deg[e[0]] = int(deg.get(e[0], 0)) + 1
		deg[e[1]] = int(deg.get(e[1], 0)) + 1
	for v in range(R, V.size()):
		if int(deg.get(v, 0)) == 1:
			if not _bridge(V, E, v, ringv):
				var anyv: Array = []
				for q in V.size():
					if q != v and int(deg.get(q, 0)) > 0:
						anyv.append(q)
				_bridge(V, E, v, anyv)
	for e in E:
		par[_find(par, e[0])] = _find(par, e[1])
	for e in E:
		if _find(par, e[0]) != _find(par, 0):
			return {"error": "a cut inside the face couldn't be joined to its sides"}
	# (the regions: half-edges walked, the face on the left of each; a hole touching the rest at one point - a pinch - gets
	# bridged too, and they're read again)
	var regions: Array = []
	for attempt in 12:
		var holes: Array = []
		regions = _regions(V, E, holes)
		if holes.is_empty():
			break
		var bridged := false
		for hl: Array in holes:
			for v in hl:
				if v >= R and _bridge(V, E, v, ringv):
					bridged = true
					break
			if not bridged:
				var others: Array = []
				for q in V.size():
					if not hl.has(q):
						others.append(q)
				for v in hl:
					if v >= R and _bridge(V, E, v, others):
						bridged = true
						break
			if bridged:
				break
		if not bridged:
			break
	return {"V": V, "keys": keys, "R": R, "regions": regions}


static func plan(ring: Array, inner: Array, segs: Array) -> Dictionary:
	var ar := arrange(ring, inner, segs)
	if ar.has("error"):
		return ar
	var V: Array = ar["V"]
	var keys: Array = ar["keys"]
	var R: int = ar["R"]
	var regions: Array = ar["regions"]
	var emap := {}
	for ri in regions.size():
		var poly: Array = regions[ri]
		for i in poly.size():
			var k := _ek(poly[i], poly[(i + 1) % poly.size()])
			if not emap.has(k):
				emap[k] = []
			(emap[k] as Array).append(ri)
	# (odd regions paired along their shared edges, the last one onto the face's side)
	var splits := {}
	var count := func(ri: int) -> int:
		var poly: Array = regions[ri]
		var n := poly.size()
		for i in poly.size():
			if splits.has(_ek(poly[i], poly[(i + 1) % poly.size()])):
				n += 1
		return n
	var rounds := 0
	while rounds < 400:
		rounds += 1
		var oddr := -1
		for ri in regions.size():
			if int(count.call(ri)) % 2 == 1:
				oddr = ri
				break
		if oddr < 0:
			break
		var prev := {oddr: null}
		var queue: Array = [oddr]
		var qi := 0
		var found := -1
		var ringc: Array = []
		while qi < queue.size():
			var r: int = queue[qi]
			qi += 1
			if r != oddr and int(count.call(r)) % 2 == 1:
				found = r
				break
			var poly: Array = regions[r]
			for i in poly.size():
				var k := _ek(poly[i], poly[(i + 1) % poly.size()])
				var rs: Array = emap[k]
				if rs.size() == 1:
					if ringc.is_empty() and not splits.has(k) and _is_ring(k, R):
						ringc = [r, k]
					continue
				var other: int = rs[0] if rs[0] != r else rs[1]
				if other != r and not prev.has(other):
					prev[other] = [r, k]
					queue.append(other)
		var tail := -1
		if found >= 0:
			tail = found
		elif not ringc.is_empty():
			tail = ringc[0]
			splits[ringc[1]] = true   # (an edge's point is made once: a path through it twice leaves it as it was - toggled below)
		else:
			return {"error": "a region of the face can't be made of quads"}
		while tail != oddr:
			var pv: Array = prev[tail]
			if splits.has(pv[1]):
				splits.erase(pv[1])
			else:
				splits[pv[1]] = true
			tail = pv[0]
	var need: Array = []
	for k: Vector2i in splits:
		if _is_ring(k, R):
			var i0: int = k.x if k.y == (k.x + 1) % R else k.y
			var nx := (i0 + 1) % R
			var s: int = ring[i0]["side"]
			var sa: float = ring[i0]["share"]
			var sb: float = ring[nx]["share"] if int(ring[nx]["side"]) == s else 1.0
			need.append([s, (sa + sb) * 0.5])
	if not need.is_empty():
		return {"need": need}
	var mid := {}
	for k: Vector2i in splits:
		V.append(((V[k.x] as Vector2) + (V[k.y] as Vector2)) * 0.5)
		keys.append("")
		mid[k] = V.size() - 1
	var quads: Array = []
	for poly: Array in regions:
		var full: Array = []
		for i in poly.size():
			full.append(poly[i])
			var k := _ek(poly[i], poly[(i + 1) % poly.size()])
			if mid.has(k):
				full.append(mid[k])
		if not _quadr(V, keys, quads, full, 0):
			return {"error": "a region of the face can't be made of quads"}
	var verts: Array = []
	for i in V.size():
		verts.append({"uv": V[i], "ring": i if i < R else -1, "key": keys[i]})
	return {"verts": verts, "quads": quads}


# --- one region into quads ------------------------------------------------------------------------------------------

## Where a fan or an inset can centre in polygon `poly`: the middle first, then points inside, nearest the middle first.
static func _centres(V: Array, poly: Array) -> Array:
	var c := Vector2.ZERO
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for v in poly:
		c += V[v]
		lo = lo.min(V[v])
		hi = hi.max(V[v])
	c /= poly.size()
	var out: Array = []
	if _inside(c, V, poly):
		out.append(c)
	var more: Array = []
	for i in 7:
		for j in 7:
			var q := lo + (hi - lo) * Vector2((i + 0.5) / 7.0, (j + 0.5) / 7.0)
			if _inside(q, V, poly):
				more.append(q)
	more.sort_custom(func(a, b): return a.distance_to(c) < b.distance_to(c))
	out.append_array(more.slice(0, 12))
	return out


## The chord a - b lies inside `poly`: it crosses none of its edges and its middle is inside.
static func _chord_ok(V: Array, poly: Array, a: int, b: int) -> bool:
	var pa: Vector2 = V[a]
	var pb: Vector2 = V[b]
	var n := poly.size()
	for i in n:
		var c: int = poly[i]
		var d: int = poly[(i + 1) % n]
		if c == a or c == b or d == a or d == b:
			continue
		if not _xseg(pa, pb, V[c], V[d]).is_empty():
			return false
	for v in poly:
		if v != a and v != b and Geometry2D.get_closest_point_to_segment(V[v], pa, pb).distance_to(V[v]) < 1e-4:
			return false
	return _inside((pa + pb) * 0.5, V, poly)


static func _quadr(V: Array, keys: Array, quads: Array, poly: Array, depth: int) -> bool:
	var n := poly.size()
	if n < 4 or n % 2 == 1:
		return false
	if n == 4:
		if (depth > 0 or poly[0] == poly[2] or poly[1] == poly[3]) and not _valid(V, poly, false):
			return false
		quads.append(poly)
		return true
	for strict in [true, false]:
		for c: Vector2 in _centres(V, poly):
			for off in 2:
				var made: Array = []
				var C := V.size()
				var ok := true
				for i in n / 2:
					var q := [poly[(off + 2 * i) % n], poly[(off + 2 * i + 1) % n], poly[(off + 2 * i + 2) % n], C]
					V.append(c)
					var good := _valid(V, q, strict)
					V.pop_back()
					if not good:
						ok = false
						break
					made.append(q)
				if ok:
					V.append(c)
					keys.append("")
					quads.append_array(made)
					return true
	# (not star-shaped: a chord between two of its corners splits it into two even polygons, each laid out the same way)
	var chords: Array = []
	for i in n:
		for j in range(i + 3, n, 2):
			if n - (j - i) < 3:
				continue
			chords.append([i, j, (V[poly[i]] as Vector2).distance_to(V[poly[j]])])
	chords.sort_custom(func(a, b): return a[2] < b[2])
	for ch in chords.slice(0, 40):
		var a: int = poly[ch[0]]
		var b: int = poly[ch[1]]
		if not _chord_ok(V, poly, a, b):
			continue
		var vm := V.size()
		var qm := quads.size()
		var p1: Array = poly.slice(ch[0], ch[1] + 1)
		var p2: Array = poly.slice(ch[1]) + poly.slice(0, ch[0] + 1)
		if _area(V, p1) < 1e-9 or _area(V, p2) < 1e-9:
			continue
		if _quadr(V, keys, quads, p1, depth) and _quadr(V, keys, quads, p2, depth):
			return true
		V.resize(vm)
		keys.resize(vm)
		quads.resize(qm)
	if depth >= 3:
		return false
	for k in [0.5, 0.35, 0.65]:
		for c: Vector2 in _centres(V, poly).slice(0, 3):
			var vm := V.size()
			var qm := quads.size()
			var w: Array = []
			for v in poly:
				V.append(c + ((V[v] as Vector2) - c) * k)
				keys.append("")
				w.append(V.size() - 1)
			var ok := true
			for i in n:
				var q := [poly[i], poly[(i + 1) % n], w[(i + 1) % n], w[i]]
				if not _valid(V, q, false):
					ok = false
					break
				quads.append(q)
			if ok and _quadr(V, keys, quads, w, depth + 1):
				return true
			V.resize(vm)
			keys.resize(vm)
			quads.resize(qm)
	return false
