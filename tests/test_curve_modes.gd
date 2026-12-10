extends "res://tests/curve_case.gd"
## ECurves' Object mode and Edit mode (since 2026-12-10 on ECurve objects of quads): Tab edits the selected objects -
## vertex (1), edge (2), face (3), auto (4) select, A all, Alt+A none; the selection carried over between select modes;
## a double-click on an object goes into its Edit mode, on empty space back out; a reference mesh (a look not ported)
## is never edited; Tab again: Object mode, the edited objects selected.


func test_tab_edit_mode_and_back() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var n := await _add(ed, "box")
	ed.select_part(n)
	ct.toggle_edit_mode()
	check(ct.ec_edit and ct.edit_parts() == [n], "Tab: Edit mode on the box")
	check(ed.mode == "object", "ECurves' own Edit mode (not a mesh's)")
	ct.set_edit_kind(0)
	ct.edit_select_all(true)
	check_eq(ct.sel_points(n).size(), 8, "vertex select, A: its 8 vertices")
	ct.set_edit_kind(1)
	check_eq((ct.sel_of(n)["e"] as Array).size(), 12, "edge select: the 12 edges between them")
	ct.set_edit_kind(2)
	check_eq(ct.faces_selected(n).size(), 6, "face select: the 6 faces")
	check_eq(n.get_meta("ec_sel_faces", PackedInt32Array()).size(), 6, "the face selection on the object (meta ec_sel_faces - the Materials tab reads it)")
	ct.edit_select_all(false)
	check(not ct.has_selection(), "Alt+A: nothing")
	ct.toggle_edit_mode()
	check(not ct.ec_edit and ed.selected_parts() == [n], "Tab again: Object mode, the box selected")
	await _done(ed)


func test_click_selects_in_each_mode() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var n := await _add(ed, "box")
	_edit(ed, n, 2)
	await tree.process_frame
	var fi := _front_face(ed, n)
	var at := _face_at(ed, n, fi)
	_in(ed, _mouse_btn(at, true))
	_in(ed, _mouse_btn(at, false))
	check(ct.faces_selected(n) == PackedInt32Array([fi]), "face select: a click picks the face")
	# Shift+click the same face: taken off
	var e := _mouse_btn(at, true)
	e.shift_pressed = true
	_in(ed, e)
	_in(ed, _mouse_btn(at, false))
	check(ct.faces_selected(n).is_empty(), "Shift+click again: taken off")
	# vertex select: a click on a vertex
	ct.set_edit_kind(0)
	var o := ECO_of(n)
	var hit := {}
	var vi := -1
	for i in (o["p"] as PackedVector3Array).size():
		hit = ct.edit_hit(_pt(ed, n, i), 0)
		if not hit.is_empty() and int(hit["i"]) == i:
			vi = i
			break
	check(vi >= 0, "a vertex seen")
	_in(ed, _mouse_btn(_pt(ed, n, vi), true))
	_in(ed, _mouse_btn(_pt(ed, n, vi), false))
	check(ct.sel_points(n) == PackedInt32Array([vi]), "vertex select: a click picks it")
	# a box from the object: every vertex in it that faces the camera
	ct.edit_select_all(false)
	ct.box_select(Rect2(Vector2.ZERO, ed.view.size), false)
	check(ct.sel_points(n).size() >= 4 and ct.sel_points(n).size() < 8, "a box round it all: the vertices facing us (%d)" % ct.sel_points(n).size())
	await _done(ed)


func test_double_click_in_and_out() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var n := await _add(ed, "box")
	ed.select_part(null)
	var at: Vector2 = ed.view.project(n.global_position)
	_in(ed, _mouse_btn(at, true))
	_in(ed, _mouse_btn(at, false))
	_in(ed, _mouse_btn(at, true, MOUSE_BUTTON_LEFT, true))
	_in(ed, _mouse_btn(at, false))
	check(ct.ec_edit and ct.edit_parts() == [n], "a double-click on the object: its Edit mode")
	var off := Vector2(4, 4)
	_in(ed, _mouse_btn(off, true))
	_in(ed, _mouse_btn(off, false))
	_in(ed, _mouse_btn(off, true, MOUSE_BUTTON_LEFT, true))
	_in(ed, _mouse_btn(off, false))
	check(not ct.ec_edit, "a double-click on empty space: Object mode")
	await _done(ed)


func test_reference_mesh_not_edited() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var ref := MeshInstance3D.new()
	ref.mesh = BoxMesh.new()
	ref.name = "Ref"
	ref.set_meta("ec_reference", true)
	ed.model.add_child(ref)
	ref.owner = ed.model
	ed.select_part(ref)
	ct.set_edit_mode(true)
	# (since 2026-12-10 Tab on reference meshes makes them exact ECurve objects - MorpheasECM.adopt - and edits those:
	# the reference itself is never edited)
	check(not ed.is_mesh_object(ref), "the reference itself: never a mesh object to edit")
	check(not ct.ec_edit or not ref in ct.edit_nodes(), "the reference itself never in Edit mode")
	await _done(ed)
