extends RefCounted
## Apply mirror: the object's `mirror` property made real geometry (ECO.mirrored: points on the plane welded, the
## mirrored faces wound back outward), its mirror 0.
##   run(o, sel, {}) -> {o, sel, error}

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const ECO := U.ECO


static func run(o: Dictionary, sel: Dictionary, _args := {}) -> Dictionary:
	if int(o.get("mirror", 0)) == 0:
		return U.fail(o, sel, "Apply mirror: the object has no mirror")
	var w := ECO.mirrored(o)
	return U.checked(w, U.sel_empty(), o, sel, "Apply mirror")
