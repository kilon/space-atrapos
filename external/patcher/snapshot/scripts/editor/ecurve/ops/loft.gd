extends RefCounted
## Loft (the right-click menu's Add row / an object's menu in Layers): a skin of quads through the selected ECurve
## objects' rims - each object one section: its open rim (the border of a plane or disc, a tube's open end; the longest
## when it has several), its curved edges followed. The sections are taken in order along the line they spread on,
## resampled to one count by arc length, each turned and run the same way as the one before (no twist), and skinned
## with the kit's loft - its rails smooth curves through them. The new object is open-ended (Grid fill closes an end).
##   run([[ECO, Transform3D object -> model]...], {count}) -> {o (the new ECO, in model space round its middle), at
##   (Vector3: that middle), error}
## Also the shared rim helpers: rims(o) (each rim a loop of point indices, in order) and section(o, xf) (the longest
## rim as a dense polyline in model space).

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const ECO := U.ECO
const ECC := U.ECC
const K := U.K
## Points sampled along each rim edge (its curve) before resampling.
const PER_EDGE := 8
const MAX_COUNT := 64


static func run(objs: Array, args := {}) -> Dictionary:
	if objs.size() < 2:
		return {"o": {}, "error": "select two or more ECurve objects with an open rim (planes, discs, open tubes)"}
	var secs: Array = []
	var counts := 0
	for it in objs:
		var s: Dictionary = section(it[0], it[1])
		if s.is_empty():
			return {"o": {}, "error": "%s has no open rim to loft through (a closed object - a box, a sphere)" % str((it[0] as Dictionary).get("name", "an object"))}
		secs.append(s)
		counts = maxi(counts, int(s["n"]))
	var n := int(args.get("count", 0))
	if n <= 0:
		n = clampi(counts + counts % 2, 4, MAX_COUNT)
	# in order along the line they spread on (their middles' main direction)
	var mids: Array = secs.map(func(s): return s["mid"])
	var far := [0, 0]
	var best := -1.0
	for i in mids.size():
		for j in range(i + 1, mids.size()):
			var d: float = (mids[i] as Vector3).distance_squared_to(mids[j])
			if d > best:
				best = d
				far = [i, j]
	var dir: Vector3 = ((mids[far[1]] as Vector3) - (mids[far[0]] as Vector3)).normalized()
	if dir == Vector3.ZERO:
		return {"o": {}, "error": "the objects' rims are all in one place - move them apart along the way the skin goes"}
	var order: Array = range(secs.size())
	order.sort_custom(func(a, b): return (mids[a] as Vector3).dot(dir) < (mids[b] as Vector3).dot(dir))
	var closed: bool = secs.all(func(s): return bool(s["closed"]))
	var rings: Array = []
	for k in order:
		var r := resample(secs[k]["pts"], bool(secs[k]["closed"]) and closed, n)
		if not rings.is_empty():
			r = align(rings.back(), r, closed)
		rings.append(r)
	var at := Vector3.ZERO
	var cnt := 0
	for r: PackedVector3Array in rings:
		for q in r:
			at += q
			cnt += 1
	at /= maxf(1.0, cnt)
	var local: Array = []
	for r: PackedVector3Array in rings:
		var l := PackedVector3Array()
		for q in r:
			l.append(q - at)
		local.append(l)
	var o: Dictionary = K.loft(str(args.get("id", "loft")), local, {"closed_ring": closed, "caps": "open", "rail_auto": true})
	K._unemit(o)
	var err := str(ECO.validate(o))
	if err != "":
		return {"o": {}, "error": "the skin isn't valid (%s)" % err}
	return {"o": o, "at": at, "error": ""}


## The object's rims: each a loop (or a chain, for an odd rim) of point indices in order.
static func rims(o: Dictionary) -> Array:
	var es: Array = ECO.rim_edges(o)
	if es.is_empty():
		return []
	var nb := {}
	for k: Vector2i in es:
		for pr in [[k.x, k.y], [k.y, k.x]]:
			if not nb.has(pr[0]):
				nb[pr[0]] = []
			nb[pr[0]].append(pr[1])
	var seen := {}
	var out: Array = []
	for start in nb.keys():
		if seen.has(start):
			continue
		# (a chain's end first, when there is one)
		var s0: int = start
		var loop := PackedInt32Array([s0])
		seen[s0] = true
		var prev := -1
		var cur := s0
		while true:
			var nxt := -1
			for x in nb[cur]:
				if x != prev and not seen.has(x):
					nxt = x
					break
			if nxt < 0:
				break
			loop.append(nxt)
			seen[nxt] = true
			prev = cur
			cur = nxt
		out.append(loop)
	return out


## The longest rim of `o` as a polyline in model space (`xf`: object -> model): {pts, closed, n (its corner count), mid}
## - {} when it has none.
static func section(o: Dictionary, xf: Transform3D) -> Dictionary:
	var best: PackedInt32Array = PackedInt32Array()
	var best_len := -1.0
	var p: PackedVector3Array = o["p"]
	for r: PackedInt32Array in rims(o):
		var l := 0.0
		for i in r.size():
			l += p[r[i]].distance_to(p[r[(i + 1) % r.size()]])
		if l > best_len:
			best_len = l
			best = r
	if best.size() < 3:
		return {}
	var ef: Dictionary = ECO.adj(o)["edge_faces"]
	var closed := ef.has(ECO.ekey(best[best.size() - 1], best[0]))
	var pts := PackedVector3Array()
	var m := best.size() if closed else best.size() - 1
	for i in m:
		var a := best[i]
		var b := best[(i + 1) % best.size()]
		var poly: PackedVector3Array = ECC.polyline(ECC.of(o, a, b), p[a], p[b], PER_EDGE)
		for j in poly.size() - 1:   # (each edge's end is the next one's start)
			pts.append(xf * poly[j])
	if not closed:
		pts.append(xf * p[best[best.size() - 1]])
	var mid := Vector3.ZERO
	for q in pts:
		mid += q
	return {"pts": pts, "closed": closed, "n": best.size(), "mid": mid / maxf(1.0, pts.size())}


## `pts` (a loop when `closed`) as `n` points evenly spaced by arc length.
static func resample(pts: PackedVector3Array, closed: bool, n: int) -> PackedVector3Array:
	var segs := pts.size() if closed else pts.size() - 1
	var cum := PackedFloat32Array([0.0])
	for i in segs:
		cum.append(cum[i] + pts[i].distance_to(pts[(i + 1) % pts.size()]))
	var total := cum[cum.size() - 1]
	var out := PackedVector3Array()
	var steps := n if closed else n - 1
	var j := 0
	for k in n:
		var x := total * k / maxf(1.0, steps)
		while j < segs - 1 and cum[j + 1] < x:
			j += 1
		var l := cum[j + 1] - cum[j]
		var t := (x - cum[j]) / l if l > 1e-9 else 0.0
		out.append(pts[j].lerp(pts[(j + 1) % pts.size()], clampf(t, 0.0, 1.0)))
	return out


## `cur` turned (its start) and run (its direction) to follow `prev` with the least twist.
static func align(prev: PackedVector3Array, cur: PackedVector3Array, closed: bool) -> PackedVector3Array:
	var n := cur.size()
	var best := cur
	var best_d := INF
	for rev in [false, true]:
		var c := cur.duplicate()
		if rev:
			c.reverse()
		for sh in (range(n) if closed else [0]):
			var d := 0.0
			for i in n:
				d += prev[i].distance_squared_to(c[(i + sh) % n])
			if d < best_d:
				best_d = d
				var r := PackedVector3Array()
				for i in n:
					r.append(c[(i + sh) % n])
				best = r
	return best
