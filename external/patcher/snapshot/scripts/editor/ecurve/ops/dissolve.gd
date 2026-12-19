extends RefCounted
## Dissolve (the right-click menu, back 2026-12-10 - the user: "bring back to right click menu dissolve for vertices,
## edges and faces"): what's picked taken out and the faces round it joined. Quads first - through whole edge loops
## (dissolve_loop.gd, each loop once) whenever that can be done:
##   vertices - the loops along the picked vertices (two or more in a row: the edges between them);
##   edges    - the loops through the picked edges;
##   faces    - the picked faces merged: the loops between them (each edge shared by two picked faces), each loop lying
##              wholly inside the pick.
## Where it can't (a pole, a loop running on past the pick, a triangle or n-gon in the way, one vertex alone) - since
## 2026-12-18, the user: "N-gons is fine, is allowed it for all edit modes" - the Blender way: the faces round what's
## picked merged into one (U.merge_across; a quad if it comes out four-sided, else an n-gon), picked vertices taken out
## of their faces, points left mid-side between two edges taken out too.
##   run(o, sel, {}) -> {o, sel, error}
## No class_name (loaded by path - ct_ops.op_script).

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const ES := preload("res://scripts/editor/ecurve/ops/element_state.gd")
const DL := preload("res://scripts/editor/ecurve/ops/dissolve_loop.gd")
const ECO := U.ECO


static func run(o: Dictionary, sel: Dictionary, _args := {}) -> Dictionary:
	var kind := ES.kind_of(sel)
	var targets: Array = []   # (edges whose loops go)
	match kind:
		"vertex", "edge":
			targets = U.edges_of(o, sel)
			if targets.is_empty():
				return _ngons(o, sel, kind)
		"face":
			var s := U.sel_of(sel)
			var picked := {}
			for fi in U.any_faces_of(o, s):
				picked[fi] = true
			var ef: Dictionary = ECO.adj(o)["edge_faces"]
			var inner := {}
			for k: Vector2i in ef:
				var fs: PackedInt32Array = ef[k]
				if fs.size() == 2 and picked.has(fs[0]) and picked.has(fs[1]):
					inner[k] = true
			if inner.is_empty():
				return U.fail(o, sel, "Dissolve: pick two or more faces side by side")
			for k: Vector2i in inner:   # (only loops wholly between picked faces - another would leave a face of 6 sides)
				var lp := U.edge_loop(o, k.x, k.y)
				var pts: PackedInt32Array = lp["pts"]
				var whole := true
				for i in (pts.size() if lp["closed"] else pts.size() - 1):
					whole = whole and inner.has(ECO.ekey(pts[i], pts[(i + 1) % pts.size()]))
				if whole:
					targets.append(k)
			if targets.is_empty():
				return _ngons(o, sel, kind)
		_:
			return U.fail(o, sel, "Dissolve: pick vertices, edges or faces first (Edit mode)")
	# Each loop once: the targets kept by their ends' places (a dissolve renumbers the points).
	var p0: PackedVector3Array = o["p"]
	var want: Array = targets.map(func(k: Vector2i): return [p0[k.x], p0[k.y]])
	var w := ECO.copy(o)
	var done := 0
	for ab: Array in want:
		var at := {}
		var p: PackedVector3Array = w["p"]
		for i in p.size():
			at[p[i]] = i
		if not at.has(ab[0]) or not at.has(ab[1]):
			continue   # (its loop already gone)
		var k := ECO.ekey(int(at[ab[0]]), int(at[ab[1]]))
		if not (ECO.adj(w)["edge_faces"] as Dictionary).has(k):
			continue
		var r: Dictionary = DL._quads(w, U.sel_empty(), {"edge": k})   # (the quad way only: the n-gon way is below, whole)
		if str(r.get("error", "")) != "":
			if kind == "face":
				continue   # (faces: a loop between them ending on poles - kept; the others go)
			return _ngons(o, sel, kind)
		w = r["o"]
		done += 1
	if done == 0:
		return _ngons(o, sel, kind)
	var out := U.checked(w, U.sel_empty(), o, sel, "Dissolve")
	return out if str(out["error"]) == "" else _ngons(o, sel, kind)


## The Blender way (n-gons where they come): vertices - every face round each merged into one, the vertex taken out;
## edges - the faces either side of each merged; faces - the picked faces merged into one round their outline. Points
## left mid-side between two edges go.
static func _ngons(o: Dictionary, sel: Dictionary, kind: String) -> Dictionary:
	var s := U.sel_of(sel)
	var ad := ECO.adj(o)
	var ef: Dictionary = ad["edge_faces"]
	var edges: Array = []
	var strip := {}
	var cand := {}
	match kind:
		"vertex":
			for q in s["p"]:
				strip[q] = true
				for x in (ad["point_edges"][q] as PackedInt32Array):
					edges.append(ECO.ekey(q, x))
					cand[x] = true
		"edge":
			edges = U.edges_of(o, sel)
			for k: Vector2i in edges:
				cand[k.x] = true
				cand[k.y] = true
		"face":
			var picked := {}
			for fi in U.any_faces_of(o, s):
				picked[fi] = true
			for k: Vector2i in ef:
				var fs: PackedInt32Array = ef[k]
				if fs.size() == 2 and picked.has(fs[0]) and picked.has(fs[1]):
					edges.append(k)
					cand[k.x] = true
					cand[k.y] = true
	if edges.is_empty() and strip.is_empty():
		return U.fail(o, sel, "Dissolve: pick vertices, edges or faces first (Edit mode)" if kind == "" else "Dissolve: nothing to take out")
	var w := ECO.copy(o)
	var pp: PackedVector3Array = o["p"]
	var at := {}
	for q: int in cand:
		if not strip.has(q):
			at[pp[q]] = true
	if U.merge_across(w, edges, strip) == 0:
		return U.fail(o, sel, "Dissolve: nothing to take out (the faces round it would have a hole in them)")
	var c2 := {}
	var wp: PackedVector3Array = w["p"]
	for i in wp.size():
		if at.has(wp[i]):
			c2[i] = true
	U.strip_two_valent(w, c2)
	return U.checked(w, U.sel_empty(), o, sel, "Dissolve")
