extends RefCounted
## Flip normals (Alt+N): the faces turned the other way - every face joined to a selected one (a whole connected
## piece: half a piece flipped would wind its faces against each other), or the whole object with nothing selected.
##   run(o, sel, {}) -> {o, sel, error}

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const ECO := U.ECO
const K := U.K


static func run(o: Dictionary, sel: Dictionary, _args := {}) -> Dictionary:
	var nf := ECO.all_faces(o)
	if nf == 0:
		return U.fail(o, sel, "Flip: no faces")
	var seeds := U.faces_of(o, sel)
	var all := PackedInt32Array()
	for fi in nf:
		all.append(fi)
	var flip := {}
	for rg in U.regions(o, all):
		if seeds.is_empty() or (rg as Array).any(func(fi): return seeds.has(fi)):
			for fi in rg:
				flip[fi] = true
	var w := ECO.copy(o)
	var nq := ECO.face_count(w)
	var gons := {}
	for fi in flip:
		if fi < nq:
			K._flip(w, fi)
		else:
			# (an n-gon: its corners the other way round, corner 0 kept)
			var c := ECO.ring(w, fi)
			var r := PackedInt32Array([c[0]])
			for i in range(c.size() - 1, 0, -1):
				r.append(c[i])
			gons[fi] = r
	if not gons.is_empty():
		U.set_faces(w, gons)
	return U.checked(w, sel, o, sel, "Flip")
