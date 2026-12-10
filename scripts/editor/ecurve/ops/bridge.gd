extends RefCounted
## Bridge two edge loops: quads between two chains of selected rim edges with the same number of points (`segs`
## across). Different counts are refused ("Loop cut to match"): no tool makes an n-gon or a triangle.
##   run(o, sel, {segs: int}) -> {o, sel, error}

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const ECO := U.ECO
const K := U.K


static func run(o: Dictionary, sel: Dictionary, args := {}) -> Dictionary:
	var edges := U.edges_of(o, sel)
	var ch := U.chains(edges)
	if ch.size() != 2:
		return U.fail(o, sel, "Bridge: select two edge loops (%d found)" % ch.size())
	var ef: Dictionary = ECO.adj(o)["edge_faces"]
	for k: Vector2i in edges:
		if (ef[k] as PackedInt32Array).size() != 1:
			return U.fail(o, sel, "Bridge: refused - edge %d-%d isn't on an open rim" % [k.x, k.y])
	var la: PackedInt32Array = ch[0]["pts"]
	var lb: PackedInt32Array = ch[1]["pts"]
	if bool(ch[0]["closed"]) != bool(ch[1]["closed"]):
		return U.fail(o, sel, "Bridge: one loop is closed, the other open")
	if la.size() != lb.size():
		return U.fail(o, sel, "Bridge: loops of %d and %d points - loop cut to match" % [la.size(), lb.size()])
	var closed: bool = ch[0]["closed"]
	lb = _aligned(o, la, lb, closed)
	var w := ECO.copy(o)
	var nf := ECO.face_count(w)
	K.bridge(w, la, lb, maxi(1, int(args.get("segs", 1))), closed, 0)
	var made := PackedInt32Array()
	for fi in range(nf, ECO.face_count(w)):
		made.append(fi)
	return U.checked(w, U.faces_sel(w, made), o, sel, "Bridge")


## Loop b turned (and maybe reversed) to lie point for point along loop a: the least total distance.
static func _aligned(o: Dictionary, la: PackedInt32Array, lb: PackedInt32Array, closed: bool) -> PackedInt32Array:
	var p: PackedVector3Array = o["p"]
	var n := la.size()
	var best := lb
	var bd := INF
	for rev in [false, true]:
		var base := lb.duplicate()
		if rev:
			base.reverse()
		for sh in (n if closed else 1):
			var c := PackedInt32Array()
			for i in n:
				c.append(base[(i + sh) % n])
			var d := 0.0
			for i in n:
				d += p[la[i]].distance_to(p[c[i]])
			if d < bd:
				bd = d
				best = c
	return best
