extends "res://tests/curve_case.gd"
## ECurves' Object mode and Edit mode, as in Blender: in Object mode a click picks a solid whole (not its
## edges); Tab edits the picked solid - vertex (1), edge (2), face (3) select, A all; a vertex dragged reshapes
## the solid, which stays an ECurve object; Tab again: back to Object mode, the solid picked.


func _press(ct, at: Vector2, shift := false, down := true) -> bool:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.shift_pressed = shift
	ev.position = at
	return ct.view_input(ev)


func _move(ct, at: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = at
	ct.view_input(mv)


## A block 1 x 1 x 0.4 (an extrude of a rectangle), seen from above.
func _make_block(ed: Control) -> MeshInstance3D:
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.ec_edit = false
	ct.ec_kind = 0
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	var b: MeshInstance3D = ct.make_part("extrude", 0.4)
	ct.select(-1)
	ed.view.set_view("top")
	ed.view.frame(AABB(Vector3(-0.5, -0.5, -0.5), Vector3(2, 1.4, 2)))
	await tree.process_frame
	return b


func test_object_mode_picks_solids_whole() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var b := await _make_block(ed)
	var mx: Transform3D = ct._mx()
	# a press on the solid's edge: not the edge tools' - the editor picks the solid
	var on_edge: Vector2 = ed.view.project(mx * Vector3(0.5, 0.4, 0))
	check(not _press(ct, on_edge), "Object mode: a click on a solid's edge is the editor's")
	check(ct.sel.is_empty() and ct.picked_points().is_empty(), "no edge or vertex picked")
	ed.click_select(ed.view.project(mx * Vector3(0.5, 0.4, 0.5)), false)
	check(ed.part == b, "the solid picked whole")
	# Tab: Edit mode on it
	ct.toggle_edit_mode()
	check(ct.ec_edit and ct.edit_parts() == [b], "Tab: Edit mode on the picked solid")
	check(ed._kind_btns[0].visible and (ed._mode_btn as OptionButton).selected == 1, "the bar: Edit Mode, the select modes shown")
	ct.toggle_edit_mode()
	check(not ct.ec_edit and ed.part == b, "Tab again: Object mode, the solid still picked")
	check(not ed._kind_btns[0].visible and (ed._mode_btn as OptionButton).selected == 0, "the bar: Object Mode, the select modes hidden")
	# nothing picked: Tab says so
	ed.click_select(Vector2(2, 2), false)
	ct.select(-1)
	ct.set_edit_mode(true)
	check(not ct.ec_edit, "Tab with nothing picked: stays in Object mode")
	await _done(ed)


func test_edit_mode_vertices_edges() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var b := await _make_block(ed)
	var mx: Transform3D = ct._mx()
	ed.select_part(b)
	ct.set_edit_mode(true)
	ct.set_edit_kind(0)
	ed.view.set_view("front")   # (the outline's front vertices and edge in sight - hidden ones aren't picked)
	ed.view.frame(AABB(Vector3(-0.5, -0.5, -0.5), Vector3(2, 1.4, 2)))
	await tree.process_frame
	var ci := 0
	var corner: Vector3 = (ct.curves[ci]["ctrl"] as PackedVector3Array)[2]   # (1, 0, 1) - the outline's far corner
	var x: Transform3D = ct.cx(ct.curves[ci], ct.owner_xfs())
	var at: Vector2 = ed.view.project(mx * (x * corner))
	await tree.process_frame
	check(_press(ct, at), "vertex select: a press on a vertex taken")
	check(ct.picked_points() == [[ci, 2]], "that vertex picked (%s)" % str(ct.picked_points()))
	var v0 := Shapes.volume(b.mesh)
	_move(ct, at + Vector2(40, 0))
	_move(ct, at + Vector2(80, 0))
	_press(ct, at + Vector2(80, 0), false, false)
	await tree.process_frame
	await tree.process_frame
	check((ct.curves[ci]["ctrl"] as PackedVector3Array)[2].distance_to(corner) > 0.05, "dragged: the vertex moved")
	check(b.has_meta("curve_solid") and absf(Shapes.volume(b.mesh) - v0) > 0.005, "the solid follows, still an ECurve object (%.3f -> %.3f)" % [v0, Shapes.volume(b.mesh)])
	ed.undo()
	await tree.process_frame
	# Shift+click: another vertex too; A: all; Alt+A: none
	var c0: Vector3 = (ct.curves[ci]["ctrl"] as PackedVector3Array)[3]   # (0, 0, 1)
	_press(ct, at)
	_press(ct, at, false, false)
	_press(ct, ed.view.project(mx * (x * c0)), true)
	check(ct.picked_points().size() == 2, "Shift+click: two vertices (%s)" % str(ct.picked_points()))
	ct.edit_select_all(true)
	check(ct.picked_points().size() == 4, "A: every vertex of the solid")
	ct.edit_select_all(false)
	check(ct.picked_points().is_empty() and ct.sel.is_empty(), "Alt+A: none")
	# edge select: a press on the edge picks the edge, not a vertex
	ct.set_edit_kind(1)
	var mid: Vector2 = ed.view.project(mx * (x * Vector3(0.5, 0, 1)))
	check(_press(ct, mid), "edge select: a press on an edge taken")
	_press(ct, mid, false, false)
	check(ct.sel == [ci] and ct.picked_points().is_empty(), "the edge picked (%s)" % str(ct.sel))
	# a press on nothing: let go, still editing - and no other solid picked
	check(not _press(ct, Vector2(3, 3)), "a press on nothing: the editor's (the view turns)")
	check(ct.sel.is_empty() and ct.ec_edit, "let go, still in Edit mode")
	ed.click_select(Vector2(3, 3), false)
	check(ct.ec_edit and ct.edit_parts() == [b], "the editor picks no solid while editing")
	await _done(ed)


func test_edit_mode_faces_of_a_baked_solid() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var b := await _make_block(ed)
	check(ct.bake_solid(b), "baked: a solid of faces, edges and vertices")
	await tree.process_frame
	var mx: Transform3D = ct._mx()
	ed.select_part(b)
	ct.set_edit_mode(true, [b])
	ct.set_edit_kind(2)
	var top: Vector2 = ed.view.project(mx * Vector3(0.5, 0.4, 0.5))
	check(_press(ct, top), "face select: a press on a face taken")
	_press(ct, top, false, false)
	var pa: Dictionary = ct.picked_patch()
	check(not pa.is_empty() and pa["part"] == b, "the face picked")
	_press(ct, top)
	_press(ct, top, false, false)
	check(not ct.picked_patch().is_empty() and ct.picked_solid() == null, "clicked again: still the face (not the solid)")
	await _done(ed)
