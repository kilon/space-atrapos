extends RefCounted
## Grid fill (Shift+F): a hole's rim - one closed loop of selected open-rim edges, an even number of points 2(a + b) -
## filled with an a x b grid of quads (ec_kit.cap: the inner points from the rim's Coons patch). An odd count is refused.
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
	if n < 4 or n % 2 != 0:
		return U.fail(o, sel, "Grid fill: refused - %d points round the hole (an even count, 4 or more: loop cut to make it even)" % n)
	var a := clampi(int(args.get("span", n / 4)), 1, n / 2 - 1)
	var w := ECO.copy(o)
	var slot := (w["fm"] as PackedInt32Array)[(ef[edges[0]] as PackedInt32Array)[0]]
	var made := K.cap(w, ring, a, n / 2 - a, slot)
	if made.is_empty():
		return U.fail(o, sel, "Grid fill: nothing made")
	return U.checked(w, U.faces_sel(w, made), o, sel, "Grid fill")
