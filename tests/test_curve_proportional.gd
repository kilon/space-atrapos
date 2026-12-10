extends "res://tests/curve_case.gd"
## Proportional editing and symmetry in ECurves' Edit mode (since 2026-12-10, on ECurve objects of quads): a vertex
## moved pulls those within the radius along, less the further they are (the falloff), Connected only keeps to what
## its edges reach; off, nothing else moves; a symmetry axis on moves each point's mirror twin the mirrored way.


## A plane of 4 x 4 quads (25 points, 2 m) - its middle point and the move's distance.
func _plane(ed: Control) -> MeshInstance3D:
	var P: GDScript = load("res://scripts/editor/ecurve/ops/primitive.gd")
	var o: Dictionary = P.grid("plane", 2.0, 4)
	var n: MeshInstance3D = ed.curve_tools.add_primitive("plane")
	ed.curve_tools.put_eco(n, o)
	return n


static func _middle(n: MeshInstance3D) -> int:
	var p: PackedVector3Array = ECO_of(n)["p"]
	for i in p.size():
		if p[i].length() < 1e-4:
			return i
	return -1


## Point `i` of `n` moved up by `d` (the selection's G, typed: Z... as a key would - the op's own state).
func _move_up(ed: Control, n: MeshInstance3D, i: int, d: float) -> void:
	var ct = ed.curve_tools
	ct.set_sel(n, {"p": PackedInt32Array([i]), "e": [], "f": PackedInt32Array()})
	ct.set_snap(false)
	ct.begin_xf("G", Vector3.ZERO, Vector2(500, 350))
	ct.op["axis"] = 1
	ct.typed = str(d)
	ct._op_motion(Vector2(500, 300), false)
	ct.confirm_op()


func test_falloff_pulls_neighbours() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var n := _plane(ed)
	_edit(ed, n, 0)
	var mid := _middle(n)
	check(mid >= 0, "the plane's middle point")
	var p0: PackedVector3Array = ECO_of(n)["p"]
	# off: only the point moves
	ed.prop_on = false
	_move_up(ed, n, mid, 0.5)
	var p1: PackedVector3Array = ECO_of(n)["p"]
	check(absf(p1[mid].y - 0.5) < 1e-4, "the point up 0.5 m")
	var others := 0
	for i in p1.size():
		if i != mid and absf(p1[i].y) > 1e-6:
			others += 1
	check_eq(others, 0, "off: nothing else moved")
	ed.undo()
	check(ECO_of(n)["p"] == p0, "undo: flat again")
	# on: within the radius, less the further
	ed.prop_on = true
	ed.prop_radius = 0.8
	ed.prop_falloff = "linear"
	_move_up(ed, n, mid, 0.5)
	var p2: PackedVector3Array = ECO_of(n)["p"]
	var near := -1
	var far := -1
	for i in p2.size():
		var r := Vector2(p0[i].x, p0[i].z).length()
		if absf(r - 0.5) < 1e-3:
			near = i
		elif r > 0.9:
			far = i
	check(near >= 0 and p2[near].y > 0.05 and p2[near].y < 0.5, "0.5 m away: pulled part of the way (%.3f)" % (p2[near].y if near >= 0 else -1.0))
	check(far >= 0 and absf(p2[far].y) < 1e-6, "beyond the radius: not moved")
	check_eq(ECO.validate(ECO_of(n)), "", "still a valid cage")
	ed.prop_on = false
	await _done(ed)


func test_symmetry_moves_the_twin() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var n := _plane(ed)
	_edit(ed, n, 0)
	var p0: PackedVector3Array = ECO_of(n)["p"]
	var a := -1
	var twin := -1
	for i in p0.size():
		if absf(p0[i].x - 0.5) < 1e-4 and absf(p0[i].z) < 1e-4:
			a = i
		if absf(p0[i].x + 0.5) < 1e-4 and absf(p0[i].z) < 1e-4:
			twin = i
	ed.sym = [true, false, false]
	ed.prop_on = false
	ct.set_sel(n, {"p": PackedInt32Array([a]), "e": [], "f": PackedInt32Array()})
	ct.set_snap(false)
	ct.begin_xf("G", Vector3.ZERO, Vector2(500, 350))
	ct.op["axis"] = 0
	ct.typed = "0.2"
	ct._op_motion(Vector2(520, 350), false)
	ct.confirm_op()
	var p1: PackedVector3Array = ECO_of(n)["p"]
	check(absf(p1[a].x - 0.7) < 1e-4, "the point moved +X 0.2")
	check(absf(p1[twin].x + 0.7) < 1e-4, "its twin -X 0.2 (symmetry X)")
	ed.sym = [false, false, false]
	await _done(ed)
