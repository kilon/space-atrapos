extends RefCounted
## Bridge two edge loops: quads between two chains of selected rim edges with the same number of points (`segs`
## across). Different counts (since 2026-12-18 - n-gons allowed in every edit; before, refused): one band, quads
## where both loops step on together, a triangle where only the longer one does - spread along by their lengths.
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
	var closed: bool = ch[0]["closed"]
	if la.size() != lb.size():
		return _uneven(o, sel, la, lb, closed)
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


## Loops of different counts bridged: one band of quads and triangles (the triangles where the longer loop has a point
## more), walked along both by their lengths.
static func _uneven(o: Dictionary, sel: Dictionary, la: PackedInt32Array, lb: PackedInt32Array, closed: bool) -> Dictionary:
	var p: PackedVector3Array = o["p"]
	lb = lb.duplicate()
	if closed:
		# (b turned to start nearest a's start, and run the same way round)
		var best := 0
		for i in lb.size():
			if p[lb[i]].distance_to(p[la[0]]) < p[lb[best]].distance_to(p[la[0]]):
				best = i
		var r := PackedInt32Array()
		for i in lb.size():
			r.append(lb[(best + i) % lb.size()])
		lb = r
		if p[lb[lb.size() - 1]].distance_to(p[la[1]]) < p[lb[1]].distance_to(p[la[1]]):
			var r2 := PackedInt32Array([lb[0]])
			for i in range(lb.size() - 1, 0, -1):
				r2.append(lb[i])
			lb = r2
		la = la.duplicate()
		la.append(la[0])
		lb.append(lb[0])
	elif p[la[0]].distance_to(p[lb[lb.size() - 1]]) + p[la[la.size() - 1]].distance_to(p[lb[0]]) < p[la[0]].distance_to(p[lb[0]]) + p[la[la.size() - 1]].distance_to(p[lb[lb.size() - 1]]):
		lb.reverse()
	var ta := _params(p, la)
	var tb := _params(p, lb)
	var made: Array = []
	var i := 0
	var j := 0
	var na := la.size() - 1
	var nb := lb.size() - 1
	while i < na or j < nb:
		var ra := na - i
		var rb := nb - j
		var step := "both"
		if ra == 0:
			step = "b"
		elif rb == 0:
			step = "a"
		elif ra != rb:
			var d_both := absf(ta[i + 1] - tb[j + 1])
			var d_one := absf(ta[i + 1] - tb[j]) if ra > rb else absf(ta[i] - tb[j + 1])
			if d_one < d_both * 0.999:
				step = "a" if ra > rb else "b"
		match step:
			"both":
				made.append(PackedInt32Array([la[i], la[i + 1], lb[j + 1], lb[j]]))
				i += 1
				j += 1
			"a":
				made.append(PackedInt32Array([la[i], la[i + 1], lb[j]]))
				i += 1
			"b":
				made.append(PackedInt32Array([la[i], lb[j + 1], lb[j]]))
				j += 1
	# (wound against the faces already on the rims)
	var flip := false
	for c: PackedInt32Array in ECO.rings(o):
		var k := c.find(la[0])
		if k >= 0 and c[(k + 1) % c.size()] == la[1]:
			flip = true
	var added: Array = []
	for c: PackedInt32Array in made:
		var r := c
		if flip:
			r = c.duplicate()
			r.reverse()
		added.append([r, 0])
	var w := ECO.copy(o)
	var got: PackedInt32Array = U.set_faces(w, {}, added)["added"]
	var faces := PackedInt32Array()
	for fi in got:
		if fi >= 0:
			faces.append(fi)
	return U.checked(w, U.faces_sel(w, faces), o, sel, "Bridge")


## Each point's share of the way along the chain (0 at the start, 1 at the end).
static func _params(p: PackedVector3Array, l: PackedInt32Array) -> PackedFloat32Array:
	var t := PackedFloat32Array([0.0])
	var tot := 0.0
	for i in range(1, l.size()):
		tot += p[l[i - 1]].distance_to(p[l[i]])
		t.append(tot)
	for i in t.size():
		t[i] = t[i] / maxf(tot, 1e-9)
	return t
