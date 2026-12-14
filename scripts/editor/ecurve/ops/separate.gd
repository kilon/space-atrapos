extends RefCounted
## Separate (P - Blender's "Separate selection"): the selected faces - or, picking vertices or edges, every face whose four
## corners are all picked - taken out of the object into an object of their own (the knife's triangles and n-gons too). Both keep the faces' materials, paint
## and edge shapes; points and edge records a side no longer uses go. Refused when nothing would be left behind, and on a
## positive or negative object when either side would be left open (a boolean operand must stay closed).
##   run(o, sel, {}) -> {o (what stays), part (the new object's ECO, no id yet), sel, error}

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const ECO := U.ECO


static func run(o: Dictionary, sel: Dictionary, _args := {}) -> Dictionary:
	var faces := U.any_faces_of(o, sel)
	if faces.is_empty():
		return U.fail(o, sel, "select faces (or the vertices / edges all round them) first")
	var nf := ECO.all_faces(o)
	if faces.size() >= nf:
		return U.fail(o, sel, "everything is selected - nothing would be left (that's the whole object)")
	var take := {}
	for fi in faces:
		take[fi] = true
	var rest := {}
	for fi in nf:
		if not take.has(fi):
			rest[fi] = true
	var stay := _without(o, take)
	var part := _without(o, rest)
	if int(o.get("state", 0)) != ECO.NEUTRAL and (not ECO.is_closed(stay) or not ECO.is_closed(part)):
		return U.fail(o, sel, "refused - a %s object must stay closed (make it neutral first)" % ("positive" if int(o["state"]) == ECO.POSITIVE else "negative"))
	part.erase("gen")
	part.erase("link")
	var r := U.checked(stay, U.sel_empty(), o, sel, "Separate")
	if str(r.get("error", "")) != "":
		return r
	var bad := str(ECO.validate(part))
	if bad != "":
		return U.fail(o, sel, "the separated part isn't valid (%s)" % bad)
	r["part"] = part
	return r


## `o` with the faces in `gone` taken out (and what only they used).
static func _without(o: Dictionary, gone: Dictionary) -> Dictionary:
	var w := ECO.copy(o)
	U.remove_faces(w, gone)
	U.drop_dead_edges(w)
	U.compact(w)
	return w
