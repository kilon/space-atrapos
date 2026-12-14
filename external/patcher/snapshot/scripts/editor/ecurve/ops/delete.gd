extends RefCounted
## Delete (X / Delete): faces taken out - the selected faces, else every face on a selected edge, else every face round
## a selected point; points and edge records nothing uses any more go with them. An open rim is fine on a neutral
## object; a positive or negative one must stay closed (refused). Whole quads only: no edge is ever dissolved out
## of a quad (two quads made one hexagon). The knife's triangles and n-gons (face indices past the quads) go the same way.
##   run(o, sel, {}) -> {o, sel, error}

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const ECO := U.ECO


static func run(o: Dictionary, sel: Dictionary, _args := {}) -> Dictionary:
	var s := U.sel_of(sel)
	var gone := {}
	var f: PackedInt32Array = o["f"]
	if not (s["f"] as PackedInt32Array).is_empty():
		for fi in s["f"]:
			if fi >= 0 and fi < ECO.all_faces(o):
				gone[fi] = true
	elif not (s["e"] as Array).is_empty():
		var ef: Dictionary = ECO.adj(o)["edge_faces"]
		for k: Vector2i in s["e"]:
			for fi in (ef.get(k, PackedInt32Array()) as PackedInt32Array):
				gone[fi] = true
	elif not (s["p"] as PackedInt32Array).is_empty():
		var pf: Array = ECO.adj(o)["point_faces"]
		for q in s["p"]:
			if q < pf.size():
				for fi in (pf[q] as PackedInt32Array):
					gone[fi] = true
	if gone.is_empty():
		return U.fail(o, sel, "Delete: select something first")
	if int(o.get("state", 0)) != ECO.NEUTRAL:
		return U.fail(o, sel, "Delete: refused - a %s object must stay closed (make it neutral first)" % ("positive" if int(o["state"]) == ECO.POSITIVE else "negative"))
	var w := ECO.copy(o)
	U.remove_faces(w, gone)
	U.drop_dead_edges(w)
	U.compact(w)
	if ECO.all_faces(w) == 0:
		return U.ok(w, U.sel_empty())   # (everything gone: the caller removes the object)
	return U.checked(w, U.sel_empty(), o, sel, "Delete")
