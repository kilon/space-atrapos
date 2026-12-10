extends RefCounted
## Inset faces (I): each selected region (faces joined by edges) gets a ring of quads round a smaller copy of itself -
## the region's rim points pulled in `width` metres along its surface (mode "individual": each face on its own, a
## ring of 4 quads round it). The rim's shapes stay on the outer ring and are copied onto the inner one. All quads.
##   run(o, sel, {width: float, mode: "region" | "individual"}) -> {o, sel, error}

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const ECO := U.ECO
const K := U.K


static func run(o: Dictionary, sel: Dictionary, args := {}) -> Dictionary:
	var faces := U.faces_of(o, sel)
	if faces.is_empty():
		return U.fail(o, sel, "Inset: select faces first")
	var d := float(args.get("width", 0.05))
	if d <= 0.0:
		return U.fail(o, sel, "Inset: a width above 0")
	var w := ECO.copy(o)
	if str(args.get("mode", "region")) == "individual":
		K.inset(w, faces, d)
	else:
		for rg in U.regions(w, faces):
			_inset_region(w, rg, d)
	return U.checked(w, U.faces_sel(w, faces), o, sel, "Inset")


static func _inset_region(o: Dictionary, rf: Array, d: float) -> void:
	var f: PackedInt32Array = o["f"]
	var p: PackedVector3Array = o["p"]
	var uses := {}
	for fi: int in rf:
		for s in 4:
			var k := ECO.ekey(f[fi * 4 + s], f[fi * 4 + (s + 1) % 4])
			uses[k] = int(uses.get(k, 0)) + 1
	# rim edges, directed as their face runs them, and each rim point's pull inward (in its faces' planes)
	var rims: Array = []
	var pull := {}
	for fi: int in rf:
		var n := U.normal(o, fi).normalized()
		for s in 4:
			var a := f[fi * 4 + s]
			var b := f[fi * 4 + (s + 1) % 4]
			if int(uses[ECO.ekey(a, b)]) != 1:
				continue
			rims.append([a, b, fi])
			var inward := n.cross(p[b] - p[a]).normalized()
			for q in [a, b]:
				if not pull.has(q):
					pull[q] = []
				(pull[q] as Array).append(inward)
	var to := {}
	for q: int in pull:
		var dirs: Array = pull[q]
		var sum := Vector3.ZERO
		for v: Vector3 in dirs:
			sum += v
		if sum.length() < 1e-6:
			continue
		var dir := sum.normalized()
		var c := maxf(dir.dot(dirs[0]), 0.25)   # (at a corner: further, so each side lands `d` in)
		to[q] = ECO.add_point(o, p[q] + dir * d / c)
	p = o["p"]
	# interior edge records touching a moved point follow it; rim edges keep theirs and give a copy to the inner rim
	var e: Dictionary = o["e"]
	var moved_recs := []
	for k: Vector2i in e.keys():
		if not uses.has(k):
			continue
		var r: Dictionary = e[k]
		var nx: int = to.get(k.x, k.x)
		var ny: int = to.get(k.y, k.y)
		var off := ((p[nx] - p[k.x]) + (p[ny] - p[k.y])) * 0.5
		var c := PackedVector3Array()
		for q in (r.get("c", PackedVector3Array()) as PackedVector3Array):
			c.append(q + off)
		moved_recs.append([nx, ny, int(r.get("k", 0)), c, int(r.get("s", 0))])
		if int(uses[k]) != 1:
			e.erase(k)
	for fi: int in rf:
		for s in 4:
			f[fi * 4 + s] = to.get(f[fi * 4 + s], f[fi * 4 + s])
	o["f"] = f
	for m: Array in moved_recs:
		ECO.set_edge(o, m[0], m[1], m[2], m[3], m[4])
	for rm: Array in rims:
		var nf := ECO.add_face(o, rm[0], rm[1], to[rm[1]], to[rm[0]], (o["fm"] as PackedInt32Array)[rm[2]])
		K._copy_fa(o, rm[2], nf)
