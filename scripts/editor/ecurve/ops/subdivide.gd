extends RefCounted
## Subdivide faces: each selected face cut in four by two loop cuts through its two rings - a lone face can't be
## split without breaking its neighbours into n-gons, so the cuts run on through the rings (design §4.1). `cuts`: how
## many each way. A triangle or an n-gon picked (since 2026-12-18) is cut into quads round a middle point, one a corner
## (Catmull-Clark's split), its sides' middles given to the faces beside it too (they gain a corner each).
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
	var nq0 := ECO.face_count(o)
	var gons := PackedInt32Array()
	for fi in faces:
		if fi >= nq0:
			gons.append(fi - nq0)
	faces = U.quad_faces(o, faces)
	# (the rings' edges picked before any cut: side 0 and side 1 of each face - an edge already split by an earlier
	# ring is gone, its ring cut)
	var todo: Array = []
	for fi in faces:
		todo.append(ECO.side(w, fi, 0))
		todo.append(ECO.side(w, fi, 1))
	# (quads alone: the edges' faces kept up to date cut by cut - asking for them anew read every face, 37 s for a ship's
	# hull; an n-gon's number moves with every quad added: asked anew)
	var own: bool = ECO.ngon_count(w) == 0 and not args.has("anew")   # (anew: the tests')
	var ef: Dictionary = (ECO.adj(w)["edge_faces"] as Dictionary).duplicate() if own else ECO.adj(w)["edge_faces"]
	for e: Vector2i in todo:
		if ef.has(ECO.ekey(e.x, e.y)):
			U.cut_ring(w, e, ts, ef if own else null)
			if not own:
				ef = ECO.adj(w)["edge_faces"]
	if not gons.is_empty():
		_split_ngons(w, gons)
	return U.checked(w, U.sel_empty(), o, sel, "Subdivide")


## N-gons `gons` (their numbers among the n-gons) each cut into quads round its middle: a middle point on each side
## (kept on its curve), every face on a split side given the middle as a corner.
static func _split_ngons(o: Dictionary, gons: PackedInt32Array) -> void:
	var nq := ECO.face_count(o)
	var mids := {}
	var change := {}
	var added: Array = []
	var rings: Array = []
	for g in gons:
		rings.append([nq + g, ECO.ring(o, nq + g)])
	for it: Array in rings:
		var c: PackedInt32Array = it[1]
		for s in c.size():
			var k := ECO.ekey(c[s], c[(s + 1) % c.size()])
			if not mids.has(k):
				mids[k] = U.split_edge_mid(o, k.x, k.y)
	for it: Array in rings:
		var fi: int = it[0]
		var c: PackedInt32Array = it[1]
		var ctr := ECO.add_point(o, U.centre(o, fi))
		var slot := ECO.face_slot(o, fi)
		var n := c.size()
		for s in n:
			var m_here: int = mids[ECO.ekey(c[s], c[(s + 1) % n])]
			var m_prev: int = mids[ECO.ekey(c[(s + n - 1) % n], c[s])]
			added.append([PackedInt32Array([c[s], m_here, ctr, m_prev]), slot])
		change[fi] = PackedInt32Array()
	# (the faces beside: the middles as corners)
	var all := ECO.rings(o)
	for fi in all.size():
		if change.has(fi):
			continue
		var c: PackedInt32Array = all[fi]
		var r := PackedInt32Array()
		var grew := false
		for s in c.size():
			r.append(c[s])
			var k := ECO.ekey(c[s], c[(s + 1) % c.size()])
			if mids.has(k):
				r.append(mids[k])
				grew = true
		if grew:
			change[fi] = r
	U.set_faces(o, change, added)
