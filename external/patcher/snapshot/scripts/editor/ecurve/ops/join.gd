extends RefCounted
## Join (Ctrl+J - Blender's Join): ECurve objects merged into one - the active object's. Each other object's cage is
## brought into the active one's space (its place, turn and scale applied; a mirroring scale turns its faces back the
## right way), its own mirror made real first; its points, faces, curved edges, materials (slots matched by material
## id, new ones added), paint and UVs come along. The result keeps the active object's id, name, level, smoothing,
## mirror and state. Bound to different bones, each piece keeps its own (weights). The knife's triangles and n-gons come along
## (no paint or UVs of their own).
##   run(active ECO, [[other ECO, Transform3D other -> active space]...]) -> {o, error}

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const ECO := U.ECO
const K := U.K


static func run(active: Dictionary, others: Array) -> Dictionary:
	if others.is_empty():
		return {"o": active, "error": "select two or more ECurve objects (the active one takes the rest)"}
	var parts: Array = [ECO.copy(active)]
	for it in others:
		var o: Dictionary = it[0]
		if int(o.get("mirror", 0)) != 0:
			o = ECO.mirrored(o)
		var xf: Transform3D = it[1]
		var w: Dictionary = ECO.moved(o, xf)
		if xf.basis.determinant() < 0.0:
			for fi in ECO.face_count(w):
				K._flip(w, fi)   # (a mirroring scale turned the faces inside out)
			if ECO.ngon_count(w) > 0:   # (the n-gons too: wound back, corner 0 kept)
				var ng := PackedInt32Array()
				for c: PackedInt32Array in ECO.ngons(w):
					ng.append(c[0])
					for q in range(c.size() - 1, 0, -1):
						ng.append(c[q])
				w["ng"] = ng
		parts.append(w)
	# bones: all bound or none. One bone between them: kept; else each keeps its own (weights over all their bones)
	var weighted := func(q: Dictionary) -> bool: return q.get("wb") is PackedInt32Array and (q["wb"] as PackedInt32Array).size() > 0
	var bones := PackedStringArray()
	var bound := parts.filter(func(q): return weighted.call(q) or str(q.get("bone", "")) != "")
	if not bound.is_empty() and bound.size() != parts.size():
		return {"o": active, "error": "some of them are bound to bones and some aren't - bind them all, or none"}
	var weigh: bool = bound.any(func(q): return weighted.call(q) or str(q.get("bone", "")) != str(bound[0].get("bone", "")))
	if weigh:
		for q in bound:
			for b in (PackedStringArray(q.get("bones", PackedStringArray())) if weighted.call(q) else PackedStringArray([str(q["bone"])])):
				if not bones.has(b):
					bones.append(b)
	# (one with its own UVs: every face gets some - the others' the mesher's own, metres along the face)
	var with_uv := parts.filter(func(q): return q.get("fuv") is PackedFloat32Array and (q["fuv"] as PackedFloat32Array).size() >= ECO.face_count(q) * 8)
	var any_uv := not with_uv.is_empty()
	var order: Array = with_uv + parts.filter(func(q): return not q in with_uv)
	var any_fa := parts.any(func(q): return q.get("fa") is PackedColorArray and (q["fa"] as PackedColorArray).size() > 0)
	var out := ECO.copy(active)
	var p := PackedVector3Array()
	var pf := PackedByteArray()
	var f := PackedInt32Array()
	var fm := PackedInt32Array()
	var mats := PackedStringArray(active.get("mats", PackedStringArray(["default"])))
	var fa := PackedColorArray()
	var fuv := PackedFloat32Array()
	var wb := PackedInt32Array()
	var ww := PackedFloat32Array()
	var ng := PackedInt32Array()
	var ngc := PackedInt32Array()
	var ngm := PackedInt32Array()
	var e := {}
	for q: Dictionary in order:
		var base := p.size()
		var qp: PackedVector3Array = q["p"]
		var qpf: PackedByteArray = q.get("pf", PackedByteArray())
		p.append_array(qp)
		for i in qp.size():
			pf.append(qpf[i] if i < qpf.size() else 0)
		var qm := PackedStringArray(q.get("mats", PackedStringArray(["default"])))
		var slot := PackedInt32Array()
		for m in qm:
			var at := mats.find(m)
			if at < 0:
				at = mats.size()
				mats.append(m)
			slot.append(at)
		var qf: PackedInt32Array = q["f"]
		var qfm: PackedInt32Array = q.get("fm", PackedInt32Array())
		var nq := qf.size() / 4
		for fi in nq:
			for k in 4:
				f.append(base + qf[fi * 4 + k])
			var s := qfm[fi] if fi < qfm.size() else 0
			fm.append(slot[s] if s >= 0 and s < slot.size() else 0)
		var qgm: PackedInt32Array = q.get("ngm", PackedInt32Array())
		var qgs := ECO.ngons(q)
		for g in qgs.size():
			for c in (qgs[g] as PackedInt32Array):
				ng.append(base + c)
			ngc.append((qgs[g] as PackedInt32Array).size())
			var sg := qgm[g] if g < qgm.size() else 0
			ngm.append(slot[sg] if sg >= 0 and sg < slot.size() else 0)
		if any_fa:
			var qa: PackedColorArray = q.get("fa", PackedColorArray())
			for fi in nq:
				fa.append(qa[fi] if fi < qa.size() else Color.WHITE)   # (the mesher's own default: no paint)
		if any_uv and q in with_uv:
			fuv.append_array((q["fuv"] as PackedFloat32Array).slice(0, nq * 8))
		elif any_uv:
			for fi in nq:
				var a := qp[qf[fi * 4]]
				var b := qp[qf[fi * 4 + 1]]
				var c := qp[qf[fi * 4 + 2]]
				var d := qp[qf[fi * 4 + 3]]
				fuv.append_array(PackedFloat32Array([0.0, 0.0, a.distance_to(b), 0.0, d.distance_to(c), b.distance_to(c), 0.0, a.distance_to(d)]))
		if weigh and weighted.call(q):
			var qb := PackedStringArray(q.get("bones", PackedStringArray()))
			for i in (q["wb"] as PackedInt32Array):
				wb.append(maxi(bones.find(qb[i]), 0) if i >= 0 and i < qb.size() else 0)
			ww.append_array(q["ww"])
		elif weigh:
			var bi := bones.find(str(q["bone"]))
			for i in qp.size():
				wb.append_array(PackedInt32Array([bi, 0, 0, 0]))
				ww.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
		for kk: Vector2i in (q.get("e", {}) as Dictionary):
			e[ECO.ekey(base + kk.x, base + kk.y)] = (q["e"][kk] as Dictionary).duplicate(true)
	out["p"] = p
	out["pf"] = pf
	out["f"] = f
	out["fm"] = fm
	out["mats"] = mats
	out["e"] = e
	out.erase("fa")
	out.erase("fuv")
	for k in ["ng", "ngc", "ngm"]:
		out.erase(k)
	if not ngc.is_empty():
		out["ng"] = ng
		out["ngc"] = ngc
		out["ngm"] = ngm
	if any_fa:
		out["fa"] = fa
	if any_uv:
		out["fuv"] = fuv
	if weigh:
		out["bone"] = ""
		out["wb"] = wb
		out["ww"] = ww
		out["bones"] = bones
	var err := str(ECO.validate(out))
	if err != "":
		return {"o": active, "error": "refused - %s" % err}
	return {"o": out, "error": ""}
