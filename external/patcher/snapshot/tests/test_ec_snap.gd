extends "res://tests/curve_case.gd"
## Snapping (design.md §4.5): an object moved (G - the editor's own move, Object mode) whose nearest vertex comes within
## 12 px of another object's cage vertex lands on it exactly; an axis within 8 px of another vertex's level lines up
## with it (a guide drawn); Snap enable off - it moves freely; Ctrl held turns it the other way. The toolbar's toggle.


## Two boxes 3 m apart; B selected; the camera on them. [ed, a, b]
func _two(ed: Control) -> Array:
	var a := await _add(ed, "box", Vector3(0, 0, 0))
	var b := await _add(ed, "box", Vector3(3, 0, 0))
	ed.view.frame(AABB(Vector3(-1, -1, -1), Vector3(5, 3, 2)))
	await tree.process_frame
	ed.select_part(b)
	return [a, b]


static func _world(n: MeshInstance3D, i: int) -> Vector3:
	return n.global_transform * (ECO_of(n)["p"] as PackedVector3Array)[i]


## B's vertex nearest its corner (-x, +y, +z) and A's (+x, +y, +z): [b index, a index].
static func _corners(a: MeshInstance3D, b: MeshInstance3D) -> Array:
	var bi := 0
	var ai := 0
	var bp: PackedVector3Array = ECO_of(b)["p"]
	var ap: PackedVector3Array = ECO_of(a)["p"]
	for i in bp.size():
		if bp[i].x < -0.4 and bp[i].y > 0.4 and bp[i].z > 0.4:
			bi = i
	for i in ap.size():
		if ap[i].x > 0.4 and ap[i].y > 0.4 and ap[i].z > 0.4:
			ai = i
	return [bi, ai]


## The editor's move of B from its vertex `bi` (pressed there) so that the vertex comes to the screen point `to` (as the
## mouse would bring it: the move runs over the view plane through B's middle).
func _move_to(ed: Control, b: MeshInstance3D, bi: int, to: Vector2) -> void:
	var view = ed.view
	var anchor := _world(b, bi)
	var m0: Vector2 = view.project(anchor)
	var p0: Vector3 = view.on_view_plane(m0, b.global_position)
	var q: Vector3 = view.on_view_plane(to, anchor)
	ed._mouse = m0
	ed.begin_transform("G")
	ed._mouse = view.project(p0 + (q - anchor))
	ed._xf_update()


func test_lands_on_a_vertex_within_12_px() -> void:
	var ed := await _editor()
	var ab := await _two(ed)
	var a: MeshInstance3D = ab[0]
	var b: MeshInstance3D = ab[1]
	var c := _corners(a, b)
	var target := _world(a, c[1])
	var near: Vector2 = ed.view.project(target) + Vector2(7, -5)   # (8.6 px off)
	ed.curve_tools.set_snap(true)
	_move_to(ed, b, c[0], near)
	check(_world(b, c[0]).distance_to(target) < 1e-4, "within 12 px: landed on the vertex exactly (%.5f m off)" % _world(b, c[0]).distance_to(target))
	check_eq(ed.curve_tools.snap_kind, "vertex", "snapped to a vertex")
	ed.confirm_transform()
	check(_world(b, c[0]).distance_to(target) < 1e-4, "kept")
	# too far (20 px): no snap to it
	ed.undo()
	_move_to(ed, b, c[0], ed.view.project(target) + Vector2(20, -12))
	check(_world(b, c[0]).distance_to(target) > 1e-3, "20 px off: not on it")
	ed._cancel_xf()
	await _done(ed)


func test_lines_up_within_8_px_with_a_guide() -> void:
	var ed := await _editor()
	var ab := await _two(ed)
	var a: MeshInstance3D = ab[0]
	var b: MeshInstance3D = ab[1]
	var c := _corners(a, b)
	var target := _world(a, c[1])
	ed.curve_tools.set_snap(true)
	# B's corner moved (snap_delta - the move's snapping) to where its height is 4 px off A's corner's level, far from any
	# vertex
	var ct = ed.curve_tools
	var anchor := _world(b, c[0])
	var view = ed.view
	var spot := Vector3(anchor.x + 0.6, target.y, anchor.z)
	var px_m: float = (view.project(spot + Vector3.UP * 0.01) - view.project(spot)).length() / 0.01
	var d := spot + Vector3.UP * (4.0 / px_m) - anchor
	var state := {"anchor": anchor}
	var out: Vector3 = ct.snap_delta(state, d, [b])
	check(absf((anchor + out).y - target.y) < 1e-4, "within 8 px of the level: lined up with it (%.5f m off)" % absf((anchor + out).y - target.y))
	check_eq(ct.snap_kind, "align", "lined up (not on a vertex)")
	check(not (state.get("guides", []) as Array).is_empty(), "a guide drawn")
	# 20 px off: left as it is
	var state2 := {"anchor": anchor}
	var d2 := spot + Vector3.UP * (20.0 / px_m) - anchor
	var out2: Vector3 = ct.snap_delta(state2, d2, [b])
	check(absf((anchor + out2).y - target.y) > 1e-3, "20 px off: not lined up")
	await _done(ed)



func test_snap_off_and_ctrl_inverts() -> void:
	var ed := await _editor()
	var ab := await _two(ed)
	var a: MeshInstance3D = ab[0]
	var b: MeshInstance3D = ab[1]
	var ct = ed.curve_tools
	var c := _corners(a, b)
	var target := _world(a, c[1])
	var near: Vector2 = ed.view.project(target) + Vector2(7, -5)
	ct.toggle_snap()
	check(not bool(ct.get_meta("snap_on", true)), "Snap enable toggled off")
	_move_to(ed, b, c[0], near)
	check(_world(b, c[0]).distance_to(target) > 1e-3, "off: moves freely (not onto the vertex)")
	check_eq(ct.snap_kind, "", "no snap")
	ed._cancel_xf()
	check(ct.snap_on_now(true) and not ct.snap_on_now(false), "off - Ctrl held: on")
	ct.toggle_snap()
	check(not ct.snap_on_now(true) and ct.snap_on_now(false), "on - Ctrl held: off")
	# the toolbar's toggle (Morpheas's bar: beside the gizmo's) follows it
	var btn: Variant = ct.snap_button()
	check(btn != null and (btn as Button).button_pressed, "the Snap enable button on the bar, pressed")
	ct.set_snap(false)
	check(not (btn as Button).button_pressed, "turned off: not pressed")
	(btn as Button).button_pressed = true
	check(bool(ct.get_meta("snap_on", false)), "pressed again: on")
	await _done(ed)


## Edit mode: a dragged vertex lands on another object's vertex.
func test_edit_mode_vertex_snaps() -> void:
	var ed := await _editor()
	var ab := await _two(ed)
	var a: MeshInstance3D = ab[0]
	var b: MeshInstance3D = ab[1]
	var ct = ed.curve_tools
	var c := _corners(a, b)
	var target := _world(a, c[1])
	_edit(ed, b, 0)
	ct.set_sel(b, {"p": PackedInt32Array([c[0]]), "e": [], "f": PackedInt32Array()})
	ct.set_snap(true)
	var from: Vector2 = ed.view.project(_world(b, c[0]))
	ct.begin_xf("G", Vector3.ZERO, from)
	var to: Vector2 = ed.view.project(target) + Vector2(5, 6)
	ed._mouse = to
	ct._op_motion(to, false)
	ct.confirm_op()
	check(_world(b, c[0]).distance_to(target) < 1e-4, "the vertex landed on A's (%.5f m off)" % _world(b, c[0]).distance_to(target))
	await _done(ed)
