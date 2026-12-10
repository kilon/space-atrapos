extends RefCounted
## Loop cut (Ctrl+R; it replaces the knife): the ring of quads across the picked edge - walked through each quad's
## opposite side to an open rim or round to the start - cut `cuts` times evenly (or once at share `t` from the picked
## edge's first point): every quad of the ring split, the cut edges keeping their shape. All quads by construction.
##   run(o, sel, {edge: Vector2i (else the first selected edge), cuts: int, t: float (optional)}) -> {o, sel, error}
## The new selection: the cut points.

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const ECO := U.ECO


static func run(o: Dictionary, sel: Dictionary, args := {}) -> Dictionary:
	var e: Variant = args.get("edge")
	if not e is Vector2i:
		var es := U.edges_of(o, sel)
		if es.is_empty():
			return U.fail(o, sel, "Loop cut: pick an edge first")
		e = es[0]
	var ef: Dictionary = ECO.adj(o)["edge_faces"]
	if not ef.has(ECO.ekey(e.x, e.y)):
		return U.fail(o, sel, "Loop cut: no such edge")
	var ts := PackedFloat32Array()
	if args.has("t"):
		ts.append(clampf(float(args["t"]), 0.02, 0.98))
	else:
		var n := clampi(int(args.get("cuts", 1)), 1, 32)
		for i in n:
			ts.append(float(i + 1) / (n + 1))
	var w := ECO.copy(o)
	var cut := U.cut_ring(w, e, ts)
	if cut.is_empty():
		return U.fail(o, sel, "Loop cut: nothing to cut")
	var made := PackedInt32Array()
	for k in cut["pts"]:
		var l: PackedInt32Array = cut["pts"][k]
		for i in range(1, l.size() - 1):
			made.append(l[i])
	return U.checked(w, {"p": made, "e": [], "f": PackedInt32Array()}, o, sel, "Loop cut")
