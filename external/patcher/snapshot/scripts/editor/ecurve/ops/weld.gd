extends RefCounted
## Weld / merge vertices (M): the selected points made one - at their middle (at: "centre"), or at the first / last
## picked ("first" / "last"). Since 2026-12-18 (n-gons allowed in every edit) never refused for the faces: a face that
## loses a corner becomes a triangle (a 5-gon a quad), one left with two corners - or squashed flat onto another - goes.
##   run(o, sel, {at: "centre" | "first" | "last"}) -> {o, sel, error}

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const ECO := U.ECO


static func run(o: Dictionary, sel: Dictionary, args := {}) -> Dictionary:
	var pts := U.points_of(o, sel)
	var s := U.sel_of(sel)
	if (s["p"] as PackedInt32Array).size() >= 2:
		pts = s["p"]   # (picked points: their order kept - first / last)
	if pts.size() < 2:
		return U.fail(o, sel, "Merge: select two or more vertices")
	var w := ECO.copy(o)
	var p: PackedVector3Array = w["p"]
	var keep := pts[0]
	var at := str(args.get("at", "centre"))
	var pos := Vector3.ZERO
	match at:
		"first": pos = p[pts[0]]
		"last":
			keep = pts[pts.size() - 1]
			pos = p[keep]
		_:
			for q in pts:
				pos += p[q]
			pos /= pts.size()
	p[keep] = pos
	w["p"] = p
	var to := {}
	for q in pts:
		if q != keep:
			to[q] = keep
	U.merge_points(w, to)
	U.tidy_faces(w)
	var pm := U.compact(w)
	return U.checked(w, {"p": PackedInt32Array([pm[keep]]), "e": [], "f": PackedInt32Array()}, o, sel, "Merge")
