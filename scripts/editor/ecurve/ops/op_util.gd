extends RefCounted
## What the editor's ECurve operations share (scripts/editor/ecurve/ops/*.gd; design.md §4.1). Every op is a pure static
## function on plain data: `run(o, sel, args) -> {o: a new ECO, sel: the new selection, error: ""}` - the object given
## is never changed (a deep copy is worked on), a refusal gives the object back as it was with `error` saying why.
## A selection: {p: PackedInt32Array points, e: Array of Vector2i(min, max) edges, f: PackedInt32Array faces}.
## Every op keeps every face a quad: its result passes ECO.validate or the op is refused.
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
	var nf := ECO.face_count(o)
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


## The faces an op on faces works on: those selected, else every face whose 4 corners are all selected points.
static func faces_of(o: Dictionary, sel: Dictionary) -> PackedInt32Array:
	var s := sel_of(sel)
	if not (s["f"] as PackedInt32Array).is_empty():
		return s["f"]
	var out := PackedInt32Array()
	var pts := {}
	for i in s["p"]:
		pts[i] = true
	for k: Vector2i in s["e"]:
		pts[k.x] = true
		pts[k.y] = true
	if pts.is_empty():
		return out
	var f: PackedInt32Array = o["f"]
	for fi in f.size() / 4:
		if pts.has(f[fi * 4]) and pts.has(f[fi * 4 + 1]) and pts.has(f[fi * 4 + 2]) and pts.has(f[fi * 4 + 3]):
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
	var f: PackedInt32Array = o["f"]
	for fi in s["f"]:
		for c in 4:
			seen[ECO.ekey(f[fi * 4 + c], f[fi * 4 + (c + 1) % 4])] = true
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
	var f: PackedInt32Array = o["f"]
	for fi in s["f"]:
		for c in 4:
			seen[f[fi * 4 + c]] = true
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
	return K._newell_of(o, fi)


static func centre(o: Dictionary, fi: int) -> Vector3:
	var p: PackedVector3Array = o["p"]
	var f: PackedInt32Array = o["f"]
	return (p[f[fi * 4]] + p[f[fi * 4 + 1]] + p[f[fi * 4 + 2]] + p[f[fi * 4 + 3]]) * 0.25


## Faces joined by edges grouped: [[face...]...].
static func regions(o: Dictionary, faces: PackedInt32Array) -> Array:
	var f: PackedInt32Array = o["f"]
	var parent := {}
	for fi in faces:
		parent[fi] = fi
	var find := func(x: int) -> int:
		while parent[x] != x:
			x = parent[x]
		return x
	var by_edge := {}
	for fi in faces:
		for s in 4:
			var k := ECO.ekey(f[fi * 4 + s], f[fi * 4 + (s + 1) % 4])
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
	return map


## Edge records on pairs no face has any more dropped.
static func drop_dead_edges(o: Dictionary) -> void:
	var live := {}
	var f: PackedInt32Array = o["f"]
	for fi in f.size() / 4:
		for s in 4:
			live[ECO.ekey(f[fi * 4 + s], f[fi * 4 + (s + 1) % 4])] = true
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
static func ring(o: Dictionary, e: Vector2i) -> Dictionary:
	var ef: Dictionary = ECO.adj(o)["edge_faces"]
	var f: PackedInt32Array = o["f"]
	var dir := {ECO.ekey(e.x, e.y): e}
	var faces := {}
	var queue := [e]
	while not queue.is_empty():
		var x: Vector2i = queue.pop_back()
		for fi in (ef.get(ECO.ekey(x.x, x.y), PackedInt32Array()) as PackedInt32Array):
			if faces.has(fi):
				continue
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
## dir, faces}; {} - no such edge.
static func cut_ring(o: Dictionary, e: Vector2i, ts: PackedFloat32Array) -> Dictionary:
	var ef: Dictionary = ECO.adj(o)["edge_faces"]
	if not ef.has(ECO.ekey(e.x, e.y)) or ts.is_empty():
		return {}
	var rg := ring(o, e)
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
		var first := [A[0], A[1], D[1], D[0]]
		for i in 4:
			f[fi * 4 + (s + i) % 4] = first[i]
		o["f"] = f
		for i in range(1, n + 1):
			var nf := ECO.add_face(o, A[i], A[i + 1], D[i + 1], D[i], slot)
			K._copy_fa(o, fi, nf)
	return {"pts": pts, "dir": dir, "faces": faces}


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
