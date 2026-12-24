extends RefCounted
## What the editor's ECurve operations share (scripts/editor/ecurve/ops/*.gd; design.md §4.1). Every op is a pure static
## function on plain data: `run(o, sel, args) -> {o: a new ECO, sel: the new selection, error: ""}` - the object given
## is never changed (a deep copy is worked on), a refusal gives the object back as it was with `error` saying why.
## A selection: {p: PackedInt32Array points, e: Array of Vector2i(min, max) edges, f: PackedInt32Array faces}.
## Every op keeps every face a quad: its result passes ECO.validate or the op is refused - but for the knife's triangles
## and n-gons (ECO ng / ngc / ngm, 2026-12-14): a face index past ECO.face_count is an n-gon (quads first); the quad ops
## leave n-gons alone (faces_of / quad_faces give them only quads), delete, separate and join carry them.
## No class name (live reload): `const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")`.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECC := preload("res://scripts/world/ecurve/ec_curve.gd")
const K := preload("res://scripts/world/ecurve/ec_kit.gd")


# --- results --------------------------------------------------------------------------------------------------------

static func ok(o: Dictionary, sel: Dictionary) -> Dictionary:
	return {"o": o, "sel": sel, "error": ""}


static func fail(o: Dictionary, sel: Dictionary, why: String) -> Dictionary:
	return {"o": o, "sel": sel, "error": why}


## The op's result checked: valid (ECO.validate) - else refused with the reason, the object `was` given back.
static func checked(o: Dictionary, sel: Dictionary, was: Dictionary, was_sel: Dictionary, what: String) -> Dictionary:
	var err := ECO.validate(o)
	if err != "":
		return fail(was, was_sel, "%s: refused - %s" % [what, err])
	return ok(o, clean_sel(o, sel))


# --- selections -----------------------------------------------------------------------------------------------------

static func sel_empty() -> Dictionary:
	return {"p": PackedInt32Array(), "e": [], "f": PackedInt32Array()}


## A selection in its normal form (missing keys made, types fixed).
static func sel_of(sel: Variant) -> Dictionary:
	var s: Dictionary = sel if sel is Dictionary else {}
	var e: Array = []
	for k in s.get("e", []):
		if k is Vector2i:
			e.append(ECO.ekey(k.x, k.y))
	return {"p": PackedInt32Array(s.get("p", PackedInt32Array())), "e": e, "f": PackedInt32Array(s.get("f", PackedInt32Array()))}


## The selection with what's no longer in `o` dropped (points past the end, edges no face has, faces past the end).
static func clean_sel(o: Dictionary, sel: Dictionary) -> Dictionary:
	var s := sel_of(sel)
	var np := (o["p"] as PackedVector3Array).size()
	var nf := ECO.all_faces(o)
	var ef: Dictionary = ECO.adj(o)["edge_faces"]
	var p := PackedInt32Array()
	for i in s["p"]:
		if i >= 0 and i < np and not p.has(i):
			p.append(i)
	var e: Array = []
	for k: Vector2i in s["e"]:
		if ef.has(k) and not e.has(k):
			e.append(k)
	var f := PackedInt32Array()
	for i in s["f"]:
		if i >= 0 and i < nf and not f.has(i):
			f.append(i)
	return {"p": p, "e": e, "f": f}


## The faces an op on faces works on: those selected, else every face whose corners are all selected points - quads
## and n-gons alike (since 2026-12-18 every op takes n-gons too).
static func faces_of(o: Dictionary, sel: Dictionary) -> PackedInt32Array:
	return any_faces_of(o, sel)


## Of `faces`, the quads only (an n-gon - a face index from ECO.face_count on - left out: the quad ops' faces).
static func quad_faces(o: Dictionary, faces: PackedInt32Array) -> PackedInt32Array:
	var nq := ECO.face_count(o)
	var out := PackedInt32Array()
	for fi in faces:
		if fi >= 0 and fi < nq:
			out.append(fi)
	return out


## Like faces_of, n-gons included (whose every corner is selected) - what delete and separate take.
static func any_faces_of(o: Dictionary, sel: Dictionary) -> PackedInt32Array:
	var s := sel_of(sel)
	var nall := ECO.all_faces(o)
	if not (s["f"] as PackedInt32Array).is_empty():
		var out0 := PackedInt32Array()
		for fi in s["f"]:
			if fi >= 0 and fi < nall:
				out0.append(fi)
		return out0
	var pts := {}
	for i in s["p"]:
		pts[i] = true
	for k: Vector2i in s["e"]:
		pts[k.x] = true
		pts[k.y] = true
	var out := PackedInt32Array()
	if pts.is_empty():
		return out
	var all := ECO.rings(o)
	for fi in all.size():
		var every := true
		for q in (all[fi] as PackedInt32Array):
			every = every and pts.has(q)
		if every:
			out.append(fi)
	return out


## The edges an op on edges works on: those selected, else every edge between two selected points.
static func edges_of(o: Dictionary, sel: Dictionary) -> Array:
	var s := sel_of(sel)
	var ef: Dictionary = ECO.adj(o)["edge_faces"]
	if not (s["e"] as Array).is_empty():
		return (s["e"] as Array).filter(func(k): return ef.has(k))
	var pts := {}
	for i in s["p"]:
		pts[i] = true
	var out: Array = []
	for k: Vector2i in ef:
		if pts.has(k.x) and pts.has(k.y):
			out.append(k)
	return out


## Every edge the selection touches, whatever the mode (the user, 2026-12-10: "selecting a ecurve face and marking it
## sharp marks all its edges as sharp ... the same applies for the other modes too"): its edges, the edges between its
## points, its faces' four sides. What an edge's shape / flags (edge_shape) work on.
static func edges_touched(o: Dictionary, sel: Dictionary) -> Array:
	var s := sel_of(sel)
	var ef: Dictionary = ECO.adj(o)["edge_faces"]
	var seen := {}
	for k in (s["e"] as Array):
		if ef.has(k):
			seen[k] = true
	var pts := {}
	for i in s["p"]:
		pts[i] = true
	if not pts.is_empty():
		for k: Vector2i in ef:
			if pts.has(k.x) and pts.has(k.y):
				seen[k] = true
	var nall := ECO.all_faces(o)
	for fi in s["f"]:
		if fi >= 0 and fi < nall:
			for k in ECO.face_edges(o, fi):
				seen[k] = true
	return seen.keys()


## Every point the selection touches: its points, its edges' ends, its faces' corners.
static func points_of(o: Dictionary, sel: Dictionary) -> PackedInt32Array:
	var s := sel_of(sel)
	var seen := {}
	for i in s["p"]:
		seen[i] = true
	for k: Vector2i in s["e"]:
		seen[k.x] = true
		seen[k.y] = true
	var nall := ECO.all_faces(o)
	for fi in s["f"]:
		if fi >= 0 and fi < nall:
			for q in ECO.ring(o, fi):
				seen[q] = true
	var out := PackedInt32Array()
	for i in seen:
		out.append(int(i))
	out.sort()
	return out


## The selection given as its faces' points and edges too (what a face selection shows).
static func faces_sel(o: Dictionary, faces: PackedInt32Array) -> Dictionary:
	var s := {"p": PackedInt32Array(), "e": [], "f": faces.duplicate()}
	s["p"] = points_of(o, s)
	var seen := {}
	for fi in faces:
		for k in ECO.face_edges(o, fi):
			if not seen.has(k):
				seen[k] = true
				(s["e"] as Array).append(k)
	return s


# --- geometry -------------------------------------------------------------------------------------------------------

## Face `fi`'s normal (Newell; not normalised: its length twice the cage quad's area).
static func normal(o: Dictionary, fi: int) -> Vector3:
	if fi < ECO.face_count(o):
		return K._newell_of(o, fi)
	var p: PackedVector3Array = o["p"]
	var pts: Array = []
	for q in ECO.ring(o, fi):
		pts.append(p[q])
	return K._newell(pts)


static func centre(o: Dictionary, fi: int) -> Vector3:
	var p: PackedVector3Array = o["p"]
	var c := ECO.ring(o, fi)
	var s := Vector3.ZERO
	for q in c:
		s += p[q]
	return s / maxf(c.size(), 1)


## Faces joined by edges grouped: [[face...]...].
static func regions(o: Dictionary, faces: PackedInt32Array) -> Array:
	var parent := {}
	for fi in faces:
		parent[fi] = fi
	var find := func(x: int) -> int:
		while parent[x] != x:
			x = parent[x]
		return x
	var by_edge := {}
	for fi in faces:
		for k in ECO.face_edges(o, fi):
			if by_edge.has(k):
				var ra: int = find.call(fi)
				var rb: int = find.call(by_edge[k])
				if ra != rb:
					parent[ra] = rb
			else:
				by_edge[k] = fi
	var groups := {}
	for fi in faces:
		var r: int = find.call(fi)
		if not groups.has(r):
			groups[r] = []
		(groups[r] as Array).append(fi)
	return groups.values()


# --- changing the cage ----------------------------------------------------------------------------------------------

## Faces (a set: {face: true}) taken out with their per-face data; returns the old -> new face index map (-1: gone).
static func remove_faces(o: Dictionary, gone: Dictionary) -> PackedInt32Array:
	var f: PackedInt32Array = o["f"]
	var fm: PackedInt32Array = o["fm"]
	var nf := f.size() / 4
	var map := PackedInt32Array()
	map.resize(nf)
	var nf2 := PackedInt32Array()
	var nfm := PackedInt32Array()
	var has_fa: bool = o.get("fa") is PackedColorArray
	var has_uv: bool = o.get("fuv") is PackedFloat32Array
	var fa: PackedColorArray = o["fa"] if has_fa else PackedColorArray()
	var fu: PackedFloat32Array = o["fuv"] if has_uv else PackedFloat32Array()
	var nfa := PackedColorArray()
	var nfu := PackedFloat32Array()
	for fi in nf:
		if gone.has(fi):
			map[fi] = -1
			continue
		map[fi] = nfm.size()
		nf2.append_array(f.slice(fi * 4, fi * 4 + 4))
		nfm.append(fm[fi])
		if has_fa:
			nfa.append(fa[fi])
		if has_uv:
			nfu.append_array(fu.slice(fi * 8, fi * 8 + 8))
	o["f"] = nf2
	o["fm"] = nfm
	if has_fa:
		o["fa"] = nfa
	if has_uv:
		o["fuv"] = nfu
	# (the n-gons: face indices nf.. - kept ones after the kept quads)
	var gs := ECO.ngons(o)
	if not gs.is_empty():
		var ng := PackedInt32Array()
		var ngc := PackedInt32Array()
		var ngm := PackedInt32Array()
		var old_m: PackedInt32Array = o["ngm"]
		var nq2 := nfm.size()
		for g in gs.size():
			map.append(-1)
			if gone.has(nf + g):
				continue
			map[nf + g] = nq2 + ngc.size()
			ng.append_array(gs[g])
			ngc.append((gs[g] as PackedInt32Array).size())
			ngm.append(old_m[g])
		o["ng"] = ng
		o["ngc"] = ngc
		o["ngm"] = ngm
	return map


## Edge records on pairs no face has any more dropped.
static func drop_dead_edges(o: Dictionary) -> void:
	var live := {}
	for c: PackedInt32Array in ECO.rings(o):
		for s in c.size():
			live[ECO.ekey(c[s], c[(s + 1) % c.size()])] = true
	var e: Dictionary = o["e"]
	for k in e.keys():
		if not live.has(k):
			e.erase(k)


## Points no face uses taken out; the old -> new point map (-1: gone).
static func compact(o: Dictionary) -> PackedInt32Array:
	var np := (o["p"] as PackedVector3Array).size()
	var used := PackedByteArray()
	used.resize(np)
	for i in (o["f"] as PackedInt32Array):
		used[i] = 1
	for i in (o.get("ng", PackedInt32Array()) as PackedInt32Array):
		used[i] = 1
	var map := PackedInt32Array()
	map.resize(np)
	var n := 0
	for i in np:
		map[i] = n if used[i] else -1
		if used[i]:
			n += 1
	K._compact(o)
	return map


## The selection's points / edges renumbered by point map `pm` and its faces by face map `fmap` (empty: unchanged).
static func remap_sel(sel: Dictionary, pm: PackedInt32Array, fmap := PackedInt32Array()) -> Dictionary:
	var s := sel_of(sel)
	var p := PackedInt32Array()
	for i in s["p"]:
		var j: int = pm[i] if not pm.is_empty() and i < pm.size() else i
		if j >= 0:
			p.append(j)
	var e: Array = []
	for k: Vector2i in s["e"]:
		var a: int = pm[k.x] if not pm.is_empty() and k.x < pm.size() else k.x
		var b: int = pm[k.y] if not pm.is_empty() and k.y < pm.size() else k.y
		if a >= 0 and b >= 0 and a != b:
			e.append(ECO.ekey(a, b))
	var f := PackedInt32Array()
	for i in s["f"]:
		var j: int = fmap[i] if not fmap.is_empty() and i < fmap.size() else i
		if j >= 0:
			f.append(j)
	return {"p": p, "e": e, "f": f}


## Points merged: every point `i` with map[i] != i becomes map[i] (faces re-pointed, edge records re-keyed - a record
## whose ends meet dropped, the first of two that land on one pair kept).
static func merge_points(o: Dictionary, to: Dictionary) -> void:
	var f: PackedInt32Array = o["f"]
	for i in f.size():
		if to.has(f[i]):
			f[i] = to[f[i]]
	o["f"] = f
	if o.get("ng") is PackedInt32Array:
		var g: PackedInt32Array = o["ng"]
		for i in g.size():
			if to.has(g[i]):
				g[i] = to[g[i]]
		o["ng"] = g
	var e: Dictionary = o["e"]
	var ne := {}
	for k: Vector2i in e:
		var a: int = to.get(k.x, k.x)
		var b: int = to.get(k.y, k.y)
		if a == b:
			continue
		var nk := ECO.ekey(a, b)
		if ne.has(nk):
			continue
		var r: Dictionary = (e[k] as Dictionary).duplicate(true)
		if (a > b) != (k.x > k.y) and r.has("c"):
			# (the key's order flipped: its controls run the other way now)
			var c := PackedVector3Array(r["c"])
			c.reverse()
			r["c"] = c
		ne[nk] = r
	o["e"] = ne


# --- rings and loops ------------------------------------------------------------------------------------------------

## The ring of quads across edge `e` (a Vector2i: a -> b): walked through each quad's opposite side both ways, to an
## open rim or round to the start. {dir: {edge key: Vector2i - the edge as the ring runs it}, faces: {face: its side
## entered}}. The edges' directions agree: a cut at share t from each edge's start is one straight loop.
static func ring(o: Dictionary, e: Vector2i, kept: Variant = null) -> Dictionary:
	var ef: Dictionary = kept if kept is Dictionary else ECO.adj(o)["edge_faces"]
	var f: PackedInt32Array = o["f"]
	var nq := ECO.face_count(o)
	var dir := {ECO.ekey(e.x, e.y): e}
	var faces := {}
	var queue := [e]
	while not queue.is_empty():
		var x: Vector2i = queue.pop_back()
		for fi in (ef.get(ECO.ekey(x.x, x.y), PackedInt32Array()) as PackedInt32Array):
			if faces.has(fi) or fi >= nq:
				continue   # (an n-gon: the ring stops there)
			var s := K._side_of(f, fi, x.x, x.y)
			if s < 0:
				continue
			faces[fi] = s
			var a := f[fi * 4 + s]
			var c := f[fi * 4 + (s + 2) % 4]
			var dd := f[fi * 4 + (s + 3) % 4]
			var opp := Vector2i(dd, c) if x.x == a else Vector2i(c, dd)
			var ok := ECO.ekey(opp.x, opp.y)
			if not dir.has(ok):
				dir[ok] = opp
				queue.append(opp)
	return {"dir": dir, "faces": faces}


## The ring across edge `e` cut at the shares `ts` (ascending, each in (0, 1), measured from each ring edge's start):
## every quad of the ring split into ts.size() + 1 (the cut edges keep their shape - split, not straightened; the new
## edges across the quads are lines). {pts: {old edge key: PackedInt32Array - its points from the ring's start side},
## dir, faces}; {} - no such edge. `kept` (many cuts one after the other - an object of quads alone): the caller's own copy
## of the edges' faces (ECO.adj's edge_faces, duplicated), used and kept up to date - only the ring's own faces looked at.
static func cut_ring(o: Dictionary, e: Vector2i, ts: PackedFloat32Array, kept: Variant = null) -> Dictionary:
	var ef: Dictionary = kept if kept is Dictionary else ECO.adj(o)["edge_faces"]
	if not ef.has(ECO.ekey(e.x, e.y)) or ts.is_empty():
		return {}
	var rg := ring(o, e, kept)
	var dir: Dictionary = rg["dir"]
	var faces: Dictionary = rg["faces"]
	var pts := {}
	for k: Vector2i in dir:
		var x: int = dir[k].x
		var y: int = dir[k].y
		var p: PackedVector3Array = o["p"]
		var cur := ECO.edge(o, x, y)
		var from := x
		var list := PackedInt32Array([x])
		var subs := []
		var done := 0.0
		for t in ts:
			var rel := clampf((t - done) / maxf(1.0 - done, 1e-6), 1e-4, 1.0 - 1e-4)
			p = o["p"]
			var sp := ECC.split(cur, p[from], p[y], rel)
			var m := ECO.add_point(o, sp["point"])
			subs.append([from, m, sp["first"]])
			list.append(m)
			from = m
			cur = sp["second"]
			done = t
		subs.append([from, y, cur])
		list.append(y)
		(o["e"] as Dictionary).erase(k)
		for sb: Array in subs:
			var ed: Dictionary = sb[2]
			ECO.set_edge(o, sb[0], sb[1], int(ed["k"]), ed["c"], int(ed["s"]))
		pts[k] = list
	var along := func(a: int, b: int) -> PackedInt32Array:
		var l: PackedInt32Array = pts[ECO.ekey(a, b)]
		if l[0] == a:
			return l
		var r := l.duplicate()
		r.reverse()
		return r
	var n := ts.size()
	for fi: int in faces:
		var s: int = faces[fi]
		var f: PackedInt32Array = o["f"]
		var a := f[fi * 4 + s]
		var b := f[fi * 4 + (s + 1) % 4]
		var c := f[fi * 4 + (s + 2) % 4]
		var dd := f[fi * 4 + (s + 3) % 4]
		if not pts.has(ECO.ekey(a, b)) or not pts.has(ECO.ekey(dd, c)):
			continue
		var A: PackedInt32Array = along.call(a, b)
		var D: PackedInt32Array = along.call(dd, c)
		var slot := (o["fm"] as PackedInt32Array)[fi]
		if kept is Dictionary:
			_sides_of(ef, [a, b, c, dd], fi, false)
			_sides_of(ef, [A[0], A[1], D[1], D[0]], fi, true)
		var first := [A[0], A[1], D[1], D[0]]
		for i in 4:
			f[fi * 4 + (s + i) % 4] = first[i]
		o["f"] = f
		for i in range(1, n + 1):
			var nf := ECO.add_face(o, A[i], A[i + 1], D[i + 1], D[i], slot)
			K._copy_fa(o, fi, nf)
			if kept is Dictionary:
				_sides_of(ef, [A[i], A[i + 1], D[i + 1], D[i]], nf, true)
	ngon_split_edges(o, pts)   # (an n-gon on a cut edge gains the new points as corners: no T-junction)
	return {"pts": pts, "dir": dir, "faces": faces}


## Face `fi` (corners `c`) added to its edges' lists in `ef` ({edge: faces}, each in the faces' order as ECO.adj has them) or
## taken out - the lists replaced, never changed in place (they may be the shared adjacency's).
static func _sides_of(ef: Dictionary, c: Array, fi: int, on: bool) -> void:
	for s in c.size():
		var k := ECO.ekey(c[s], c[(s + 1) % c.size()])
		var l: PackedInt32Array = (ef.get(k, PackedInt32Array()) as PackedInt32Array).duplicate()
		if on:
			l.insert(l.bsearch(fi), fi)
			ef[k] = l
			continue
		var at := l.find(fi)
		if at >= 0:
			l.remove_at(at)
		if l.is_empty():
			ef.erase(k)
		else:
			ef[k] = l


## Every n-gon with a side in `pts` ({edge key: PackedInt32Array - its points end to end, either way}) given those
## points as corners along that side.
static func ngon_split_edges(o: Dictionary, pts: Dictionary) -> void:
	var gs := ECO.ngons(o)
	if gs.is_empty() or pts.is_empty():
		return
	var ng := PackedInt32Array()
	var ngc := PackedInt32Array()
	for c: PackedInt32Array in gs:
		var r := PackedInt32Array()
		for i in c.size():
			var a := c[i]
			var b := c[(i + 1) % c.size()]
			r.append(a)
			var k := ECO.ekey(a, b)
			if pts.has(k):
				var l: PackedInt32Array = (pts[k] as PackedInt32Array).duplicate()
				if l[0] != a:
					l.reverse()
				for j in range(1, l.size() - 1):
					r.append(l[j])
		ng.append_array(r)
		ngc.append(r.size())
	o["ng"] = ng
	o["ngc"] = ngc


## The edge loop through edge a -> b: {pts: PackedInt32Array in order, closed: bool} - walked with ECO.loop_next both
## ways till it ends (an open rim's corner, a pole) or comes round.
static func edge_loop(o: Dictionary, a: int, b: int) -> Dictionary:
	var fwd := PackedInt32Array([a, b])
	var guard := (o["p"] as PackedVector3Array).size() + 2
	while fwd.size() < guard:
		var nx := ECO.loop_next(o, fwd[fwd.size() - 2], fwd[fwd.size() - 1])
		if nx < 0:
			break
		if nx == fwd[0]:
			return {"pts": fwd, "closed": true}
		if fwd.has(nx):
			break
		fwd.append(nx)
	var back := PackedInt32Array()
	var x := a
	var y := b
	while back.size() + fwd.size() < guard:
		var pv := ECO.loop_next(o, y, x)
		if pv < 0 or fwd.has(pv) or back.has(pv):
			break
		back.append(pv)
		y = x
		x = pv
	back.reverse()
	back.append_array(fwd)
	return {"pts": back, "closed": false}


## Edges (Vector2i keys) put in order as chains: [{pts: PackedInt32Array, closed: bool}...] (a point on 3 or more of
## them breaks the chains there).
static func chains(edges: Array) -> Array:
	var nb := {}
	for k: Vector2i in edges:
		for pair in [[k.x, k.y], [k.y, k.x]]:
			if not nb.has(pair[0]):
				nb[pair[0]] = []
			(nb[pair[0]] as Array).append(pair[1])
	var used := {}
	var out: Array = []
	var starts: Array = nb.keys().filter(func(q): return (nb[q] as Array).size() == 1)
	starts.append_array(nb.keys())
	for s in starts:
		var free: Array = (nb[s] as Array).filter(func(q): return not used.has(ECO.ekey(s, q)))
		if free.is_empty():
			continue
		var pts := PackedInt32Array([s])
		var cur: int = s
		var closed := false
		while true:
			var nxt := -1
			for q in nb[cur]:
				if not used.has(ECO.ekey(cur, q)):
					nxt = q
					break
			if nxt < 0:
				break
			used[ECO.ekey(cur, nxt)] = true
			if nxt == s:
				closed = true
				break
			pts.append(nxt)
			cur = nxt
			if (nb[cur] as Array).size() > 2:
				break
		out.append({"pts": pts, "closed": closed})
	return out


# --- faces of any corner count (2026-12-18) -------------------------------------------------------------------------
# The user: "lift the restriction for quads ... when I'm editing an e-curve, don't force any tool to make quads
# necessarily. N-gons is fine ... allowed for all edit modes" - quads still first (every op tries its quad way; only
# where that can't be done does it make triangles / n-gons instead of refusing). What follows lets an op rewrite any
# face with any number of corners.

## A face's corners tidied: a corner repeated in a row (the ring wrapping round too) kept once.
static func tidy_ring(c: PackedInt32Array) -> PackedInt32Array:
	var r := PackedInt32Array()
	for q in c:
		if r.is_empty() or r[r.size() - 1] != q:
			r.append(q)
	while r.size() > 1 and r[0] == r[r.size() - 1]:
		r.resize(r.size() - 1)
	return r


## The faces rewritten: `change` {face: PackedInt32Array - its new corners; empty: gone}, `added` [[corners, slot]...].
## Every ring tidied (tidy_ring; fewer than 3 corners left: the face gone; two faces on the very same points: both gone
## if wound against each other - a sliver squashed flat - else the second). Quads go in f (a quad whose corners didn't
## change keeps its paint and UVs), the rest in ng. {map: old -> new face index (-1: gone), added: the new faces'
## indices (-1: dropped)}.
static func set_faces(o: Dictionary, change: Dictionary, added := []) -> Dictionary:
	var nq := ECO.face_count(o)
	var all := ECO.rings(o)
	var has_fa: bool = o.get("fa") is PackedColorArray
	var has_uv: bool = o.get("fuv") is PackedFloat32Array
	var items: Array = []   # [corners, slot, old quad index or -1, source index (old face, or -1 - added #)]
	for fi in all.size():
		var c: PackedInt32Array = all[fi]
		var same := true
		if change.has(fi):
			c = tidy_ring(PackedInt32Array(change[fi]))
			same = c == all[fi]
		else:
			c = tidy_ring(c)
		items.append([c, ECO.face_slot(o, fi), fi if (fi < nq and same) else -1, fi])
	for i in added.size():
		items.append([tidy_ring(PackedInt32Array(added[i][0])), int(added[i][1]), -1, -1 - i])
	# (degenerate and duplicate faces out)
	var seen := {}
	var dead := {}
	for i in items.size():
		var c: PackedInt32Array = items[i][0]
		if c.size() < 3:
			dead[i] = true
			continue
		var key := c.duplicate()
		key.sort()
		var ks := str(key)
		if seen.has(ks):
			var j: int = seen[ks]
			dead[i] = true
			if _wound_against(items[j][0], c):
				dead[j] = true
			continue
		seen[ks] = i
	var f := PackedInt32Array()
	var fm := PackedInt32Array()
	var fa := PackedColorArray()
	var fu := PackedFloat32Array()
	var ng := PackedInt32Array()
	var ngc := PackedInt32Array()
	var ngm := PackedInt32Array()
	var old_fa: PackedColorArray = o["fa"] if has_fa else PackedColorArray()
	var old_uv: PackedFloat32Array = o["fuv"] if has_uv else PackedFloat32Array()
	var quad_at := {}
	var gon_at := {}
	for i in items.size():
		if dead.has(i):
			continue
		var c: PackedInt32Array = items[i][0]
		if c.size() == 4:
			quad_at[i] = fm.size()
			f.append_array(c)
			fm.append(int(items[i][1]))
			var oq: int = items[i][2]
			var src: int = items[i][3]
			if has_fa:
				fa.append(old_fa[oq] if oq >= 0 else (old_fa[src] if src >= 0 and src < nq else Color.WHITE))
			if has_uv:
				fu.append_array(old_uv.slice(oq * 8, oq * 8 + 8) if oq >= 0 else PackedFloat32Array([0, 0, 1, 0, 1, 1, 0, 1]))
		else:
			gon_at[i] = ngc.size()
			ng.append_array(c)
			ngc.append(c.size())
			ngm.append(int(items[i][1]))
	o["f"] = f
	o["fm"] = fm
	if has_fa:
		o["fa"] = fa
	if has_uv:
		o["fuv"] = fu
	if ngc.is_empty():
		o.erase("ng")
		o.erase("ngc")
		o.erase("ngm")
	else:
		o["ng"] = ng
		o["ngc"] = ngc
		o["ngm"] = ngm
	var nq2 := fm.size()
	var map := PackedInt32Array()
	var made := PackedInt32Array()
	for i in items.size():
		var to := -1
		if quad_at.has(i):
			to = quad_at[i]
		elif gon_at.has(i):
			to = nq2 + int(gon_at[i])
		if i < all.size():
			map.append(to)
		else:
			made.append(to)
	drop_dead_edges(o)
	return {"map": map, "added": made}


static func _wound_against(a: PackedInt32Array, b: PackedInt32Array) -> bool:
	if a.size() < 2 or b.size() < 2:
		return false
	var i := b.find(a[0])
	if i < 0:
		return false
	return b[(i + b.size() - 1) % b.size()] == a[1]


## Every face tidied (set_faces with no change: repeated corners, slivers and doubles out) - after points were merged.
static func tidy_faces(o: Dictionary) -> PackedInt32Array:
	return set_faces(o, {})["map"]


## The faces either side of each edge in `edges` merged into one (Blender's dissolve edges): each group of faces joined
## across those edges becomes one face round its outline (4 corners: a quad, else an n-gon); a group whose outline
## isn't one loop (a hole in it) is left as it was. `strip`: points taken out of every face they're a corner of (a
## dissolved vertex on an outline). Points no face uses go. `o` changed in place; how many groups merged (0: nothing).
static func merge_across(o: Dictionary, edges: Array, strip := {}) -> int:
	var all := ECO.rings(o)
	var ef: Dictionary = ECO.adj(o)["edge_faces"]
	var parent := {}
	var find := func(x: int) -> int:
		while parent[x] != x:
			x = parent[x]
		return x
	for k: Vector2i in edges:
		if not ef.has(k):
			continue
		var fs: PackedInt32Array = ef[k]
		if fs.size() != 2:
			continue
		for fi in fs:
			if not parent.has(fi):
				parent[fi] = fi
		var ra: int = find.call(fs[0])
		var rb: int = find.call(fs[1])
		if ra != rb:
			parent[ra] = rb
	var groups := {}
	for fi: int in parent:
		var r: int = find.call(fi)
		if not groups.has(r):
			groups[r] = []
		(groups[r] as Array).append(fi)
	var change := {}
	var n := 0
	for r in groups:
		var gf: Array = groups[r]
		var out := _outline(all, gf)
		if out.is_empty():
			continue
		change[gf[0]] = out
		for i in range(1, gf.size()):
			change[gf[i]] = PackedInt32Array()
		n += 1
	if not strip.is_empty():
		for fi in all.size():
			var c: PackedInt32Array = change.get(fi, all[fi])
			if c.is_empty():
				continue
			var r := PackedInt32Array()
			for q in c:
				if not strip.has(q):
					r.append(q)
			if r.size() != c.size() and r.size() >= 3:
				change[fi] = r
	if change.is_empty():
		return 0
	set_faces(o, change)
	compact(o)
	return maxi(n, 1)


## The one loop round faces `gf` (their sides used once, run as the faces run them) - empty when it isn't one loop.
static func _outline(all: Array, gf: Array) -> PackedInt32Array:
	var dir := {}
	for fi: int in gf:
		var c: PackedInt32Array = all[fi]
		for s in c.size():
			dir[Vector2i(c[s], c[(s + 1) % c.size()])] = true
	var nxt := {}
	for d: Vector2i in dir:
		if dir.has(Vector2i(d.y, d.x)):
			continue
		if nxt.has(d.x):
			return PackedInt32Array()   # (a point the outline passes twice)
		nxt[d.x] = d.y
	if nxt.is_empty():
		return PackedInt32Array()
	var start: int = nxt.keys()[0]
	var loop := PackedInt32Array([start])
	var cur: int = nxt[start]
	while cur != start:
		if loop.size() > nxt.size() or not nxt.has(cur):
			return PackedInt32Array()
		loop.append(cur)
		cur = nxt[cur]
	if loop.size() != nxt.size():
		return PackedInt32Array()   # (more than one loop: a hole)
	return loop


## Every face (quad or n-gon) with a side in `pts` ({edge key: PackedInt32Array - its points end to end, either way})
## given those points as corners along that side (a quad so split becomes an n-gon).
static func split_sides(o: Dictionary, pts: Dictionary) -> void:
	if pts.is_empty():
		return
	var all := ECO.rings(o)
	var change := {}
	for fi in all.size():
		var c: PackedInt32Array = all[fi]
		var r := PackedInt32Array()
		var grew := false
		for i in c.size():
			var a := c[i]
			var b := c[(i + 1) % c.size()]
			r.append(a)
			var k := ECO.ekey(a, b)
			if pts.has(k):
				var l: PackedInt32Array = (pts[k] as PackedInt32Array).duplicate()
				if l[0] != a:
					l.reverse()
				for j in range(1, l.size() - 1):
					r.append(l[j])
					grew = true
		if grew:
			change[fi] = r
	if not change.is_empty():
		set_faces(o, change)


## Edge a-b split at share `t` from a (keeping its shape: ECC.split): the new point's index; the edge's record split in
## two. The faces on it aren't changed (split_sides does that).
static func split_edge_mid(o: Dictionary, a: int, b: int, t := 0.5) -> int:
	var p: PackedVector3Array = o["p"]
	var sp := ECC.split(ECO.edge(o, a, b), p[a], p[b], t)
	var m := ECO.add_point(o, sp["point"])
	(o["e"] as Dictionary).erase(ECO.ekey(a, b))
	var e1: Dictionary = sp["first"]
	var e2: Dictionary = sp["second"]
	ECO.set_edge(o, a, m, int(e1["k"]), e1["c"], int(e1["s"]))
	ECO.set_edge(o, m, b, int(e2["k"]), e2["c"], int(e2["s"]))
	return m


## Of `cands` ({point: true}), each point left between just two edges inside the surface (both on two faces) taken out
## of its faces - a point in the middle of a side after a merge (what Blender's dissolve does). The faces left with
## fewer than 3 corners go. How many were taken out.
static func strip_two_valent(o: Dictionary, cands: Dictionary) -> int:
	var ad := ECO.adj(o)
	var pe: Array = ad["point_edges"]
	var ef: Dictionary = ad["edge_faces"]
	var strip := {}
	for q: int in cands:
		if q < 0 or q >= pe.size():
			continue
		var nb: PackedInt32Array = pe[q]
		if nb.size() != 2:
			continue
		var inner := true
		for x in nb:
			inner = inner and (ef.get(ECO.ekey(q, x), PackedInt32Array()) as PackedInt32Array).size() == 2
		if inner:
			strip[q] = true
	if strip.is_empty():
		return 0
	var all := ECO.rings(o)
	var change := {}
	for fi in all.size():
		var c: PackedInt32Array = all[fi]
		var r := PackedInt32Array()
		for q in c:
			if not strip.has(q):
				r.append(q)
		if r.size() != c.size():
			change[fi] = r
	set_faces(o, change)
	compact(o)
	return strip.size()
