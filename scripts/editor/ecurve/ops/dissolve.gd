extends RefCounted
## Dissolve (the right-click menu, back 2026-12-10 - the user: "bring back to right click menu dissolve for vertices,
## edges and faces"): what's picked taken out and the quads round it joined, always quads (the golden rule) - so it works
## through whole edge loops (dissolve_loop.gd, each loop once):
##   vertices - the loops along the picked vertices (two or more in a row: the edges between them);
##   edges    - the loops through the picked edges;
##   faces    - the picked faces merged: the loops between them (each edge shared by two picked faces) - only when each
##              such loop lying wholly inside the pick; none - refused (a face of more than four sides would be left).
## A pole on a loop is refused (dissolve_loop's rule).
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
				return U.fail(o, sel, "Dissolve: pick two or more vertices in a row (along a loop), or edges")
		"face":
			var s := U.sel_of(sel)
			var picked := {}
			for fi in U.quad_faces(o, s["f"]):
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
				return U.fail(o, sel, "Dissolve: refused - the loops between these faces run on past them (a face of more than four sides would be left); pick the faces either side of a whole loop")
		_:
			return U.fail(o, sel, "Dissolve: pick vertices, edges or faces first (Edit mode)")
	# Each loop once: the targets kept by their ends' places (a dissolve renumbers the points).
	var p0: PackedVector3Array = o["p"]
	var want: Array = targets.map(func(k: Vector2i): return [p0[k.x], p0[k.y]])
	var w := ECO.copy(o)
	var done := 0
	var why := "Dissolve: nothing to take out"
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
		var r: Dictionary = DL.run(w, U.sel_empty(), {"edge": k})
		if str(r.get("error", "")) != "":
			if kind != "face":
				return U.fail(o, sel, str(r["error"]).replace("Dissolve loop", "Dissolve"))
			why = str(r["error"]).replace("Dissolve loop", "Dissolve")
			continue   # (faces: a loop between them ending on poles - kept; the others go)
		w = r["o"]
		done += 1
	if done == 0:
		return U.fail(o, sel, why)
	return U.checked(w, U.sel_empty(), o, sel, "Dissolve")
