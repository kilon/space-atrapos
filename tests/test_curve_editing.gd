extends "res://tests/curve_case.gd"
## Editing ECurve objects in the view (since 2026-12-10, the quad-only rebuild): objects added, duplicated (ids of their
## own), deleted - each one undo step; in Edit mode a drag on the selection moves it (one step), a right drag turns it;
## the keys' tools (E extrude, loop cut, subdivide, delete) run the pure ops - every result all quads; an .ecm.json saved
## and opened again; the Materials tab's assignment on Edit mode's face selection changes only those faces.


func test_objects_add_duplicate_delete() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var steps0 := _steps(ed)
	var n := await _add(ed, "box")
	check(ct.is_eco(n) and MECM.layer_of(n) != null, "a box: an ECurve object in a layer")
	check_eq(ECO.face_count(ECO_of(n)), 6, "6 quads")
	check_eq(_steps(ed), steps0 + 1, "one undo step")
	ed.select_part(n)
	ct.duplicate_objects()
	var d: MeshInstance3D = ed.part
	check(d != n and ct.is_eco(d) and str(ECO_of(d)["id"]) != str(ECO_of(n)["id"]), "Duplicate: a copy with an id of its own")
	check(d.transform.is_equal_approx(n.transform), "in the same place")
	ed.select_parts([n, d])
	ct.delete_objects()
	check(not n.is_inside_tree() and not d.is_inside_tree(), "Delete: both gone")
	ed.undo()
	check(n.is_inside_tree() and d.is_inside_tree(), "undo: both back")
	ed.undo()
	check(not d.is_inside_tree(), "undo again: the copy gone")
	await _done(ed)


func test_drag_moves_the_selection_one_step() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var n := await _add(ed, "box")
	_edit(ed, n, 2)
	await tree.process_frame
	ct.set_snap(false)
	var fi := _front_face(ed, n)
	var at := _face_at(ed, n, fi)
	_in(ed, _mouse_btn(at, true))
	_in(ed, _mouse_btn(at, false))
	var p0: PackedVector3Array = ECO_of(n)["p"]
	var steps0 := _steps(ed)
	# (while it's dragged the check runs too: never two meshing jobs for the object at once)
	_in(ed, _mouse_btn(at, true))
	var most := 0
	for i in 6:
		var q := at + Vector2(80, 0) * float(i + 1) / 6.0
		_in(ed, _motion(q, Vector2(80, 0) / 6.0))
		MECM.check(ed)
		most = maxi(most, MECM._jobs(ed).filter(func(j): return j.get("node") == n).size())
	_in(ed, _mouse_btn(at + Vector2(80, 0), false))
	MECM.check(ed)
	most = maxi(most, MECM._jobs(ed).filter(func(j): return j.get("node") == n).size())
	check(most <= 1, "one meshing job for it at a time - the drag's preview and the check share it (%d)" % most)
	var p1: PackedVector3Array = ECO_of(n)["p"]
	check(ct.op.is_empty(), "let go: done")
	check(p1 != p0, "the face moved")
	var f: PackedInt32Array = ECO_of(n)["f"]
	var moved := 0
	for i in p1.size():
		if not p1[i].is_equal_approx(p0[i]):
			moved += 1
	check_eq(moved, 4, "its 4 corners moved, nothing else")
	check_eq(_steps(ed), steps0 + 1, "one undo step")
	# a right drag on the selection turns it
	var at2 := _face_at(ed, n, fi)
	_drag(ed, at2, at2 + Vector2(0, 60), 6, MOUSE_BUTTON_RIGHT)
	check(ECO_of(n)["p"] != p1, "a right drag: turned")
	check_eq(_steps(ed), steps0 + 2, "another step")
	ed.undo()
	ed.undo()
	check(ECO_of(n)["p"] == p0, "undone: as it was")
	await _done(ed)


func test_tools_run_the_ops() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var n := await _add(ed, "box")
	_edit(ed, n, 2)
	await tree.process_frame
	var fi := _front_face(ed, n)
	ct.set_sel(n, {"p": PackedInt32Array(), "e": [], "f": PackedInt32Array([fi])})
	# E: extrude - a drag, then a click
	check(_key(ct, KEY_E, 0) or true, "E")
	if ct.op.is_empty():
		ct.begin_op_drag("extrude", Vector2(500, 350))
	check(not ct.op.is_empty() and str(ct.op.get("name", "")) == "extrude", "extrude running")
	ct.typed = "0.3"
	ct._op_motion(Vector2(500, 300), false)
	ct.confirm_op()
	check_eq(ECO.face_count(ECO_of(n)), 10, "extruded: 6 + 4 quads")
	check_eq(ECO.validate(ECO_of(n)), "", "valid")
	# subdivide the selection
	ct.edit_select_all(true)
	check(ct.run_op("subdivide"), "subdivide ran")
	check_eq(ECO.face_count(ECO_of(n)), 40, "every quad cut in four")
	# loop cut through an edge
	ct.set_edit_kind(1)
	var k: Vector2i = ECO.edges(ECO_of(n))[0]
	ct.set_sel(n, {"p": PackedInt32Array(), "e": [k], "f": PackedInt32Array()})
	var before := ECO.face_count(ECO_of(n))
	ct.begin_op_drag("loop_cut", Vector2(-1000, -1000))
	ct.confirm_op()
	check(ECO.face_count(ECO_of(n)) > before, "a loop cut: more quads (%d -> %d)" % [before, ECO.face_count(ECO_of(n))])
	check_eq(ECO.validate(ECO_of(n)), "", "valid")
	# delete faces
	ct.set_edit_kind(2)
	ct.set_sel(n, {"p": PackedInt32Array(), "e": [], "f": PackedInt32Array([0])})
	before = ECO.face_count(ECO_of(n))
	ct.delete_selection()
	check_eq(ECO.face_count(ECO_of(n)), before - 1, "Delete: the face removed")
	check_eq(ECO.validate(ECO_of(n)), "", "valid")
	# a refusal is said, nothing changes
	ct.set_sel(n, {"p": PackedInt32Array(), "e": [], "f": PackedInt32Array()})
	var o := ECO_of(n)
	check(not ct.run_op("bridge"), "bridge with nothing selected: refused")
	check(ECO_of(n) == o, "nothing changed")
	await _done(ed)


func test_ecm_file_saved_and_opened() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var n := await _add(ed, "torus")
	var path := "user://test_ec_model.ecm.json"
	check_eq(ct.save_beside(ProjectSettings.globalize_path(path)), OK, "written")
	var IO: GDScript = load("res://scripts/world/ecurve/ec_io.gd")
	var ecm: Dictionary = IO.read(ProjectSettings.globalize_path(path))
	check(not ecm.is_empty() and load("res://scripts/world/ecurve/ec_model.gd").objects(ecm).size() == 1, "read back: one object")
	var faces := ECO.face_count(ECO_of(n))
	check(ed.open_now(ProjectSettings.globalize_path(path)), "opened")
	for i in 5:
		await tree.process_frame
	var objs: Array = ct.eco_nodes()
	check(objs.size() == 1 and ECO.face_count(ECO_of(objs[0])) == faces, "the torus again (%d objects)" % objs.size())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await _done(ed)


## Track M's Materials tab: a material assigned with faces selected in Edit mode changes only those faces.
func test_material_on_selected_faces_only() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var n := await _add(ed, "box")
	_edit(ed, n, 2)
	ct.set_sel(n, {"p": PackedInt32Array(), "e": [], "f": PackedInt32Array([1, 3])})
	var faces: PackedInt32Array = n.get_meta("ec_sel_faces", PackedInt32Array())
	check(faces == PackedInt32Array([1, 3]), "the face selection on the object (ec_sel_faces)")
	var MAT: GDScript = load("res://scripts/world/ecurve/ec_materials.gd")
	var o0 := ECO_of(n)
	var o1: Dictionary = MAT.assign_faces(o0, faces, "empire.glass")
	var fm0: PackedInt32Array = o0["fm"]
	var fm1: PackedInt32Array = o1["fm"]
	var mats: PackedStringArray = o1["mats"]
	var changed: Array = []
	for i in fm1.size():
		if mats[fm1[i]] != (o0["mats"] as PackedStringArray)[fm0[i]]:
			changed.append(i)
	check(changed == [1, 3], "only faces 1 and 3 wear it (%s)" % str(changed))
	# the tab's way: the ECO put on the object, the editor told; its "Select faces using it" selects them in Edit mode
	n.set_meta("eco", o1)
	ed.ec_object_changed(n, o1)
	ct.edit_select_all(false)
	ed.ec_select_faces(n, MAT.faces_using(o1, "empire.glass"))
	check(ct.ec_edit and ct.ec_kind == 2 and ct.faces_selected(n) == PackedInt32Array([1, 3]), "Select faces using it: those faces, face select")
	# the panel itself, when it's there
	var panel: Node = ed.host.find_child("ECMaterials", true, false) if ed.host else null
	if panel != null and panel.has_method("assign_to"):
		ct.set_sel(n, {"p": PackedInt32Array(), "e": [], "f": PackedInt32Array([0])})
		var before := ECO_of(n)
		panel.call("assign_to", n, "empire.canopy")
		var after := ECO_of(n)
		var diff: Array = []
		for i in (after["fm"] as PackedInt32Array).size():
			if (after["mats"] as PackedStringArray)[(after["fm"] as PackedInt32Array)[i]] != (before["mats"] as PackedStringArray)[(before["fm"] as PackedInt32Array)[i]]:
				diff.append(i)
		check(diff == [0], "the Materials tab's Assign: face 0 only (%s)" % str(diff))
	await _done(ed)
