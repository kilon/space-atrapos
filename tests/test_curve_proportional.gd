extends "res://tests/curve_case.gd"
## Proportional editing (O) in ECurves, on both kinds of object: moving vertices in Edit mode pulls the ones
## within the radius along, less the further they are (the falloff) - an ECurve object's vertices (its edges'
## points, moved with G or dragged) and a mesh object's points; off, nothing else moves. The toolbar's
## proportional controls (the toggle, falloff, radius, Connected only) show in Edit mode only.


func _press(ct, at: Vector2, down := true) -> bool:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.position = at
	return ct.view_input(ev)


func _move(ct, at: Vector2) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = at
	ct.view_input(mv)


## A block 3 x 1 x 0.4 (an extrude of a rectangle: its vertices (0,0,0) (3,0,0) (3,0,1) (0,0,1)), in Edit mode.
func _block_edit(ed: Control) -> MeshInstance3D:
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.ec_edit = false
	ct.ec_kind = 0
	ct.add_curve(_rect(3.0, 1.0))
	ct.select(0)
	var b: MeshInstance3D = ct.make_part("extrude", 0.4)
	ct.select(-1)
	ed.select_part(b)
	ct.set_edit_mode(true, [b])
	ct.set_edit_kind(0)
	ed.view.set_view("front")
	ed.view.frame(AABB(Vector3(-0.5, -0.5, -0.5), Vector3(4, 1.4, 2)))
	await tree.process_frame
	return b


func _pt(ct, j: int) -> Vector3:
	return (ct.curves[0]["ctrl"] as PackedVector3Array)[j]


## G on one vertex: with proportional editing the one 1 m away follows part of the way, the ones 3 m away stay;
## the wheel's radius (set_radius) mid-move works the pull out again; off, nothing else moves.
func test_ecurve_vertex_move_pulls_neighbours() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var b := await _block_edit(ed)
	check(ct.ec_edit and ct.edit_parts() == [b], "Edit mode on the ECurve object")
	ed.prop_on = true
	ed.prop_radius = 2.0
	ed.prop_falloff = "smooth"
	ed.prop_connected = false
	ct._set_points([[0, 3]])   # (0, 0, 1)
	ct.begin_xf("move")
	check(ct.op.has("prop_base"), "the move keeps what proportional editing pulls")
	check(ct.prop_moving(), "a proportional move going on (the wheel sets its radius)")
	ct.op["axis"] = 0
	ct.op["value"] = 0.5
	ct._op_update()
	check(absf(_pt(ct, 3).x - 0.5) < 1e-4, "the picked vertex moved all the way (%.3f)" % _pt(ct, 3).x)
	var x0 := _pt(ct, 0).x
	check(x0 > 0.0 and x0 < 0.5, "the vertex 1 m away moved part of the way (%.3f)" % x0)
	check(absf(x0 - 0.5 * ct.EditMeshK.falloff("smooth", 1.0, 2.0)) < 1e-4, "by the falloff's weight")
	check(absf(_pt(ct, 2).x - 3.0) < 1e-6 and absf(_pt(ct, 1).x - 3.0) < 1e-6, "those outside the radius stayed")
	check(ed.view.circle_r > 0.0, "the radius drawn as a circle")
	# the wheel: a smaller radius - the near one no longer reached, put back
	ed.set_radius(0.8)
	check(absf(_pt(ct, 0).x) < 1e-6, "radius 0.8: the vertex 1 m away back where it was (%.3f)" % _pt(ct, 0).x)
	ed.set_radius(2.0)
	check(absf(_pt(ct, 0).x - x0) < 1e-4, "radius 2 again: pulled again")
	ct.confirm_op()
	await tree.process_frame
	check(ed.view.circle_r == 0.0, "done: the circle gone")
	check(absf(_pt(ct, 0).x - x0) < 1e-4, "kept")
	ed.undo()
	await tree.process_frame
	check(absf(_pt(ct, 0).x) < 1e-6 and absf(_pt(ct, 3).x) < 1e-6, "one undo step puts both back")
	# off: only the picked vertex moves
	ed.prop_on = false
	ct._set_points([[0, 3]])
	ct.begin_xf("move")
	check(not ct.op.has("prop_base"), "off: no pull")
	ct.op["axis"] = 0
	ct.op["value"] = 0.5
	ct._op_update()
	ct.confirm_op()
	check(absf(_pt(ct, 3).x - 0.5) < 1e-4 and absf(_pt(ct, 0).x) < 1e-6, "off: the neighbour stays")
	await _done(ed)


## A vertex dragged with the mouse: the same pull; Connected only measures along the edges.
func test_ecurve_vertex_drag_pulls_neighbours() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var b := await _block_edit(ed)
	ed.prop_on = true
	ed.prop_radius = 2.0
	ed.prop_falloff = "linear"
	var mx: Transform3D = ct._mx()
	var x: Transform3D = ct.cx(ct.curves[0], ct.owner_xfs())
	var at: Vector2 = ed.view.project(mx * (x * _pt(ct, 3)))
	await tree.process_frame
	check(_press(ct, at), "a press on the vertex taken")
	check(ct.picked_points() == [[0, 3]], "that vertex picked (%s)" % str(ct.picked_points()))
	_move(ct, at + Vector2(40, 0))
	_move(ct, at + Vector2(80, 0))
	ct._flush_drag_due()
	var moved := _pt(ct, 3).x
	var x0 := _pt(ct, 0).x
	check(moved > 0.05, "dragged: the vertex moved (%.3f)" % moved)
	check(x0 > 0.0 and x0 < moved, "the vertex 1 m away pulled part of the way (%.3f of %.3f)" % [x0, moved])
	check(absf(x0 - moved * 0.5) < 1e-3, "linear falloff: half way at half the radius")
	check(absf(_pt(ct, 2).x - 3.0) < 1e-6, "the one 3 m away stayed")
	_press(ct, at + Vector2(80, 0), false)
	await tree.process_frame
	check(b.has_meta("curve_solid"), "still an ECurve object")
	ed.undo()
	await tree.process_frame
	check(absf(_pt(ct, 0).x) < 1e-6 and absf(_pt(ct, 3).x) < 1e-6, "one undo step")
	# the pull's weights by straight distance and along the edges
	ed.prop_connected = true
	var base: Dictionary = ct._prop_base([[0, 3]])
	var pull: Array = ct._prop_pull(base)
	check(pull.size() == 1 and int(pull[0][1]) == 0, "connected: the joined vertex 1 m along the edge pulled (%s)" % str(pull))
	ed.prop_connected = false
	await _done(ed)


## A mesh object's Edit mode: the same on its points.
func test_mesh_object_proportional_move() -> void:
	var ed := await _editor()
	ed.curve_tools.ec_edit = false
	var mi: MeshInstance3D = ed.add_primitive("plane")
	var pm := PlaneMesh.new()
	pm.size = Vector2(2, 2)
	pm.subdivide_width = 9
	pm.subdivide_depth = 9
	var a := pm.get_mesh_arrays()
	a[Mesh.ARRAY_TANGENT] = null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	mi.mesh = m
	ed.enter_edit(true)
	check_eq(ed.mode, "edit", "a mesh object's Edit mode")
	var em = ed.em
	var near := _nearest(em, Vector3(0.2, 0, 0))
	var out := _nearest(em, Vector3(1.0, 0, 1.0))
	var c := _nearest(em, Vector3.ZERO)
	ed.prop_on = true
	ed.prop_radius = 0.5
	ed.prop_falloff = "smooth"
	ed.prop_connected = false
	ed.select_points(PackedInt32Array([c]))
	ed.move_selection(Vector3(0, 1, 0))
	var y_near: float = ed.em.points[near].y
	check(absf(ed.em.points[c].y - 1.0) < 1e-4, "the picked point moved all the way")
	check(y_near > 0.0 and y_near < 1.0, "a neighbour within the radius moved part of the way (%.3f)" % y_near)
	check(absf(ed.em.points[out].y) < 1e-6, "outside the radius nothing moved")
	ed.undo()
	ed.prop_on = false
	ed.select_points(PackedInt32Array([c]))
	ed.move_selection(Vector3(0, 1, 0))
	check(absf(ed.em.points[c].y - 1.0) < 1e-4 and absf(ed.em.points[near].y) < 1e-6, "off: the neighbour stays")
	ed.toggle_edit()
	await _done(ed)


func _nearest(em, at: Vector3) -> int:
	var best := -1
	var bd := INF
	for i in em.points.size():
		var d: float = em.points[i].distance_to(at)
		if d < bd:
			bd = d
			best = i
	return best


## The toolbar: the proportional controls in Edit mode only (a mesh object's or an ECurve object's), the toggle
## following prop_on.
func test_toolbar_proportional_in_edit_mode_only() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var b := await _block_edit(ed)
	var ctrls := [ed._prop_btn, ed._falloff, ed._radius, ed._connected]
	ed._sync_prop_ui()
	check(ctrls.all(func(c): return c.visible), "an ECurve object's Edit mode: shown")
	ct.set_edit_mode(false)
	ed._sync_prop_ui()
	check(not ct.ec_edit, "Object mode")
	check(ctrls.all(func(c): return not c.visible), "Object mode: hidden")
	# a mesh object's Edit mode
	var mi: MeshInstance3D = ed.add_primitive("box")
	ed.select_part(mi)
	ed.enter_edit(true)
	check_eq(ed.mode, "edit", "a mesh object's Edit mode")
	check(ctrls.all(func(c): return c.visible), "a mesh object's Edit mode: shown")
	# the toggle: pressing it turns proportional editing on and off; prop_on set elsewhere (O) shows on it
	ed.prop_on = false
	ed._sync_prop_ui()
	ed._prop_btn.button_pressed = true
	check(ed.prop_on, "the toggle pressed: on")
	ed._prop_btn.button_pressed = false
	check(not ed.prop_on, "again: off")
	ed.prop_on = true
	ed._sync_prop_ui()
	check(ed._prop_btn.button_pressed, "on by the key: the toggle shows it")
	ed.toggle_edit()
	check_eq(ed.mode, "object", "back to Object mode")
	check(ctrls.all(func(c): return not c.visible), "hidden again")
	ed.prop_on = false
	check(b != null, "the block made")
	await _done(ed)
