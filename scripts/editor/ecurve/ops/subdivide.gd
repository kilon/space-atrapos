extends RefCounted
## Subdivide faces: each selected face cut in four by two loop cuts through its two rings - a lone face can't be
## split without breaking its neighbours into n-gons, so the cuts run on through the rings (design §4.1). `cuts`: how
## many each way. All quads.
##   run(o, sel, {cuts: int}) -> {o, sel, error}

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const ECO := U.ECO


static func run(o: Dictionary, sel: Dictionary, args := {}) -> Dictionary:
	var faces := U.faces_of(o, sel)
	if faces.is_empty():
		return U.fail(o, sel, "Subdivide: select faces first")
	var n := clampi(int(args.get("cuts", 1)), 1, 8)
	var ts := PackedFloat32Array()
	for i in n:
		ts.append(float(i + 1) / (n + 1))
	var w := ECO.copy(o)
	# (the rings' edges picked before any cut: side 0 and side 1 of each face - an edge already split by an earlier
	# ring is gone, its ring cut)
	var todo: Array = []
	for fi in faces:
		todo.append(ECO.side(w, fi, 0))
		todo.append(ECO.side(w, fi, 1))
	for e: Vector2i in todo:
		var ef: Dictionary = ECO.adj(w)["edge_faces"]
		if ef.has(ECO.ekey(e.x, e.y)):
			U.cut_ring(w, e, ts)
	return U.checked(w, U.sel_empty(), o, sel, "Subdivide")
