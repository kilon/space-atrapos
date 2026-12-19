extends RefCounted
## Grid fill (Shift+F): a hole's rim - one closed loop of selected open-rim edges, an even number of points 2(a + b) -
## filled with an a x b grid of quads (ec_kit.cap: the inner points from the rim's Coons patch). An odd count (or 3)
## - since 2026-12-18, n-gons allowed in every edit - is filled with one face round the hole instead (a triangle, an
## n-gon); so is a hole the grid can't fill.
##   run(o, sel, {span: a (default count / 4)}) -> {o, sel, error}

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const ECO := U.ECO
const K := U.K


static func run(o: Dictionary, sel: Dictionary, args := {}) -> Dictionary:
	var edges := U.edges_of(o, sel)
	var ch := U.chains(edges)
	if ch.size() != 1 or not bool(ch[0]["closed"]):
		return U.fail(o, sel, "Grid fill: select one closed loop of edges round a hole")
	var ef: Dictionary = ECO.adj(o)["edge_faces"]
	for k: Vector2i in edges:
		if (ef[k] as PackedInt32Array).size() != 1:
			return U.fail(o, sel, "Grid fill: refused - edge %d-%d isn't on the hole's rim" % [k.x, k.y])
	var ring: PackedInt32Array = ch[0]["pts"]
	var n := ring.size()
	var slot0 := ECO.face_slot(o, (ef[edges[0]] as PackedInt32Array)[0])
	if n < 4 or n % 2 != 0:
		return _one_face(o, sel, ring, slot0)
	var a := clampi(int(args.get("span", n / 4)), 1, n / 2 - 1)
	var w := ECO.copy(o)
	var slot := ECO.face_slot(w, (ef[edges[0]] as PackedInt32Array)[0])
	var made := K.cap(w, ring, a, n / 2 - a, slot)
	if made.is_empty():
		return _one_face(o, sel, ring, slot0)
	var out := U.checked(w, U.faces_sel(w, made), o, sel, "Grid fill")
	return out if str(out["error"]) == "" else _one_face(o, sel, ring, slot0)


## The hole closed by one face on its rim's points (wound against the faces beside it).
static func _one_face(o: Dictionary, sel: Dictionary, ring: PackedInt32Array, slot: int) -> Dictionary:
	var w := ECO.copy(o)
	var r := ring.duplicate()
	# (the rim's faces run each rim edge one way: the new face runs it the other)
	var runs := false
	for c: PackedInt32Array in ECO.rings(w):
		var i := c.find(r[0])
		if i >= 0 and c[(i + 1) % c.size()] == r[1]:
			runs = true
	if runs:
		r.reverse()
	var fi := ECO.add_poly(w, r, slot)
	if r.size() == 4:
		fi = ECO.face_count(w) - 1
	return U.checked(w, U.faces_sel(w, PackedInt32Array([fi])), o, sel, "Fill")
