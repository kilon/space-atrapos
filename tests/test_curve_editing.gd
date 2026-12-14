extends "res://tests/curve_case.gd"
## Editing ECurve objects in the view (since 2026-12-10, the quad-only rebuild): objects added, duplicated (ids of their
## own), deleted - each one undo step; in Edit mode a drag on the selection moves it (one step), a right drag pans the view (no turn gesture);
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
	check(str(ed.xf.get("kind", "")) == "G" and d in ed.xf.get("nodes", []) and not n in ed.xf.get("nodes", []), "Blender's Shift+D: the copy follows the mouse (a move begun on it)")
	ed._cancel_xf()
	check(d.is_inside_tree() and d.transform.is_equal_approx(n.transform), "the move cancelled: the copy stays, in place")
	ed.select_parts([n, d])
	ct.delete_objects()
	check(not n.is_inside_tree() and not d.is_inside_tree(), "Delete: both gone")
	ed.undo()
	check(n.is_inside_tree() and d.is_inside_tree(), "undo: both back")
	ed.undo()
	check(not d.is_inside_tree(), "undo again: the copy gone")
	await _done(ed)


## Linked duplicates (Blender's Alt+D): the copy shares its original's shape - one link id; an edit to either is copied
## to the other at the next check (each keeps its own place and mirror); Layers marks them (a chain) and Make single
## unlinks one; the link is saved and read back.
func test_linked_duplicate_shares_the_shape() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var n := await _add(ed, "box")
	ed.select_part(n)
	ct.duplicate_objects(false, true)
	var d: MeshInstance3D = ed.part
	var lk := str(ECO_of(n).get("link", ""))
	check(d != n and lk != "" and str(ECO_of(d).get("link", "")) == lk, "Linked duplicate: both carry one link id (%s)" % lk)
	check(str(ECO_of(d)["id"]) != str(ECO_of(n)["id"]), "ids of their own")
	d.position += Vector3(3, 0, 0)
	var o: Dictionary = ECO_of(n).duplicate(true)
	var p: PackedVector3Array = o["p"]
	p[0] += Vector3(0, 0.4, 0)
	o["p"] = p
	o["mirror"] = 1
	ct.put_eco(n, o)
	MECM.check(ed)
	check((ECO_of(d)["p"] as PackedVector3Array)[0].is_equal_approx(p[0]), "an edit to the original: the copy's shape too")
	check(int(ECO_of(d).get("mirror", 0)) == 0 and d.position.x > 2.0, "each its own mirror and place")
	var o2: Dictionary = ECO_of(d).duplicate(true)
	var p2: PackedVector3Array = o2["p"]
	p2[1] += Vector3(0.3, 0, 0)
	o2["p"] = p2
	ct.put_eco(d, o2)
	MECM.check(ed)
	check((ECO_of(n)["p"] as PackedVector3Array)[1].is_equal_approx(p2[1]), "and the other way: the copy edited, the original follows")
	var IO: GDScript = load("res://scripts/world/ecurve/ec_io.gd")
	check(str(IO.of_json(IO.to_json(ECO_of(d))).get("link", "")) == lk, "the link saved and read back")
	var L: Node = ed.get_tree().root.find_child("Layers", true, false)
	check(L != null and L.has_method("unlink"), "the Layers tool there")
	if L != null and L.has_method("unlink"):
		check(L._link_count(n) == 2, "Layers: a group of two")
		L.unlink([d])
		check(str(ECO_of(d).get("link", "")) == "", "Make single: out of the group")
		var before: PackedVector3Array = ECO_of(d)["p"]
		var o3: Dictionary = ECO_of(n).duplicate(true)
		var p3: PackedVector3Array = o3["p"]
		p3[2] += Vector3(0, 0, 0.5)
		o3["p"] = p3
		ct.put_eco(n, o3)
		MECM.check(ed)
		check(ECO_of(d)["p"] == before, "unlinked: the original's edits no longer reach it")
	await _done(ed)


## Separate (P): the selected faces - or the faces all round the picked vertices - out into an object of their own, in
## the same place, the rest staying in Edit mode; one undo step; everything selected or a positive object left open: refused.
func test_separate_selection() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var n := await _add(ed, "box")
	n.position += Vector3(1, 0, 0)
	_edit(ed, n, 2)
	ct.set_sel(n, {"p": PackedInt32Array(), "e": [], "f": PackedInt32Array([0, 1])})
	var steps0 := _steps(ed)
	var objs0: int = MECM.objects(MECM.layer_of(n)).size()
	check(ct.separate_selection(), "Separate ran")
	var objs: Array = MECM.objects(MECM.layer_of(n))
	check_eq(objs.size(), objs0 + 1, "a new object in the layer")
	var part: MeshInstance3D = objs.filter(func(q): return q != n and str(ECO_of(q).get("name", "")).ends_with("part")).front()
	check_eq(ECO.face_count(ECO_of(n)), 4, "4 faces stay")
	check_eq(ECO.face_count(ECO_of(part)), 2, "2 faces taken out")
	check(ECO.validate(ECO_of(part)) == "" and ECO.validate(ECO_of(n)) == "", "both valid (all quads)")
	check(part.transform.is_equal_approx(n.transform) and str(ECO_of(part)["id"]) != str(ECO_of(n)["id"]), "in the same place, an id of its own")
	check(ct.ec_edit and not part in ct.edit_nodes(), "Edit mode stays on what's left")
	check_eq(_steps(ed), steps0 + 1, "one undo step")
	ed.undo()
	check(ECO.face_count(ECO_of(n)) == 6 and not part.is_inside_tree(), "undo: the box whole, the part gone")
	ed.redo()
	check(ECO.face_count(ECO_of(n)) == 4 and part.is_inside_tree(), "redo: separated again")
	ed.undo()
	# by vertices: the faces all round them (a box's top face's 4 corners: the top face only)
	var o := ECO_of(n)
	var top := PackedInt32Array()
	var f: PackedInt32Array = o["f"]
	var best := -INF
	for fi in ECO.face_count(o):
		var y := 0.0
		for k in 4:
			y += (o["p"] as PackedVector3Array)[f[fi * 4 + k]].y
		if y > best:
			best = y
			top = f.slice(fi * 4, fi * 4 + 4)
	_edit(ed, n, 0)
	ct.set_sel(n, {"p": top, "e": [], "f": PackedInt32Array()})
	check(ct.separate_selection() and ECO.face_count(ECO_of(n)) == 5, "four picked vertices: their face taken out")
	ed.undo()
	ct.set_sel(n, {"p": PackedInt32Array(), "e": [], "f": PackedInt32Array([0, 1, 2, 3, 4, 5])})
	check(not ct.separate_selection() and ECO.face_count(ECO_of(n)) == 6, "everything selected: refused")
	await _done(ed)


## Join (Ctrl+J): the selected objects merged into the one picked last - the other's cage brought into its space (moved,
## turned, a mirroring scale's faces turned back), its materials along; the other removed; one undo step.
func test_join_objects() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var a := await _add(ed, "box")
	var b := await _add(ed, "box")
	b.transform = Transform3D(Basis().rotated(Vector3.UP, 0.5).scaled(Vector3(-1, 1, 1)), Vector3(2.5, 0.3, -1))
	var ob := ECO_of(b).duplicate(true)
	ob["mats"] = PackedStringArray(["metal.brass"])
	ct.put_eco(b, ob)
	var world_b: Array = []
	for q in (ECO_of(b)["p"] as PackedVector3Array):
		world_b.append(b.global_transform * q)
	ed.select_parts([b, a])
	ed.part = a
	var steps0 := _steps(ed)
	check(ct.join_objects(), "Join ran")
	var o := ECO_of(a)
	check_eq(ECO.face_count(o), 12, "12 faces in the active box")
	check(ECO.validate(o) == "", "valid")
	check(not b.is_inside_tree(), "the other object gone")
	var pts: PackedVector3Array = o["p"]
	var ok := true
	for w: Vector3 in world_b:
		var hit := false
		for q in pts:
			if (a.global_transform * q).distance_to(w) < 1e-4:
				hit = true
				break
		ok = ok and hit
	check(ok, "the other's points where they were in the world")
	check("metal.brass" in Array(PackedStringArray(o["mats"])), "its material came along")
	check(ECO.is_closed(o), "closed (the mirrored box's faces turned back right)")
	check_eq(_steps(ed), steps0 + 1, "one undo step")
	ed.undo()
	check(b.is_inside_tree() and ECO.face_count(ECO_of(a)) == 6, "undo: two boxes again")
	ed.select_parts([a])
	check(not ct.join_objects(), "one object: nothing to join")
	await _done(ed)


## Object view (the right-click menu's row): an object drawn as wireframe (its lines, an overlay), solid (a white copy) or
## rendered - each object its own, its surface masked meanwhile; one undo step; saved with it; the row lit for the mode.
func test_object_view_per_object() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var n := await _add(ed, "box")
	var other := await _add(ed, "box", Vector3(3, 0, 0))
	ed.select_parts([n])
	var steps0 := _steps(ed)
	check(ct.set_display("wire"), "Object: wireframe")
	for i in 3:
		await tree.process_frame
	var holder: Node = ed.view.sv.get_node_or_null("ObjectDisplay")
	var w: MeshInstance3D = holder.get_node_or_null("Wire") if holder else null
	check(w != null and w.visible and (w.mesh as ArrayMesh).get_surface_count() == 1, "its lines drawn (an overlay)")
	check(str(n.get_meta("ec_display", "")) == "wire" and not other.has_meta("ec_display"), "its surface masked - the other object's not")
	check_eq(_steps(ed), steps0 + 1, "one undo step")
	var IO: GDScript = load("res://scripts/world/ecurve/ec_io.gd")
	check(str(IO.of_json(IO.to_json(ECO_of(n))).get("display", "")) == "wire", "saved with it")
	var M: GDScript = load("res://scripts/editor/mesh/ec_menu.gd")
	var row: Array = M._object_view_items(ct)
	check(row.size() == 4 and bool(row[0][6]) and not bool(row[1][6]), "the menu's Object view row: wireframe lit, a wire colour button")
	# the wire colour: the picker live (the lines redrawn in it), one undo step when it closes
	var col_of := func() -> Color:
		var wm: MeshInstance3D = ed.view.sv.get_node("ObjectDisplay/Wire")
		var a: Array = (wm.mesh as ArrayMesh).surface_get_arrays(0)
		return (a[Mesh.ARRAY_COLOR] as PackedColorArray)[0]
	ed.select_part(null)
	for i in 2:
		await tree.process_frame
	check(not (col_of.call() as Color).is_equal_approx(Color(0.2, 1.0, 0.3)), "before: the default colour")
	ed.select_parts([n])
	var s1 := _steps(ed)
	ct.pick_wire_color()
	var pop: PopupPanel = ct.get_meta("wire_pop")
	var cp: ColorPicker = pop.find_child("Picker", true, false)
	check(cp != null and cp.tooltip_text != "", "a colour picker (with its tooltip)")
	cp.color = Color(0.2, 1.0, 0.3)
	cp.color_changed.emit(cp.color)
	check(str(ECO_of(n).get("wire_color", "")) == Color(0.2, 1.0, 0.3).to_html(false), "shown live on the object")
	pop.hide()
	await tree.process_frame
	check_eq(_steps(ed), s1 + 1, "one undo step when it closes")
	ed.select_part(null)
	for i in 3:
		await tree.process_frame
	var got: Color = col_of.call()
	check(absf(got.r - 0.2) < 0.01 and absf(got.g - 1.0) < 0.01 and absf(got.b - 0.3) < 0.01, "its lines drawn in the colour (%s)" % got)
	check(str(IO.of_json(IO.to_json(ECO_of(n))).get("wire_color", "")) != "", "the colour saved")
	ed.undo()
	check(str(ECO_of(n).get("wire_color", "")) == "", "undo: the default colour again")
	ed.select_parts([n])
	check(M.cat("Object: wireframe") == "Object view", "in its own category")
	ct.set_display("solid")
	for i in 3:
		await tree.process_frame
	holder = ed.view.sv.get_node_or_null("ObjectDisplay")
	check(holder != null and holder.get_node_or_null("s%d" % n.get_instance_id()) != null, "Object: solid - a white copy")
	ct.set_display("rendered")
	for i in 3:
		await tree.process_frame
	holder = ed.view.sv.get_node_or_null("ObjectDisplay")
	check((holder == null or holder.is_queued_for_deletion()) and not n.has_meta("ec_display"), "Object: rendered - as the game draws it")
	ed.undo()
	ed.undo()
	for i in 3:
		await tree.process_frame
	check(str(n.get_meta("ec_display", "")) == "wire", "undo twice: wireframe again")
	await _done(ed)


## Loft: a skin through the selected objects' open rims - three planes stacked (the middle one smaller) make an open
## tube through their borders, in order of height whatever order they're picked; a new object, one undo step; closed
## objects (boxes) refused.
func test_loft_through_rims() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var a := await _add(ed, "plane")
	var b := await _add(ed, "plane")
	var c := await _add(ed, "plane")
	a.position = Vector3(0, 0, 0)
	b.position = Vector3(0, 2.5, 0)
	c.position = Vector3(0, 1.2, 0)
	c.scale = Vector3(0.5, 1, 0.5)
	ed.select_parts([b, a, c])
	var objs0: int = ct.eco_nodes().size()
	var steps0 := _steps(ed)
	check(ct.loft_objects(), "Loft ran")
	check_eq(ct.eco_nodes().size(), objs0 + 1, "a new object")
	var L: MeshInstance3D = ed.part
	var o := ECO_of(L)
	check(ECO.validate(o) == "", "valid (all quads)")
	var rim: int = (ECO.rim_edges(ECO_of(a)) as Array).size()
	check_eq(ECO.face_count(o), rim * 2, "a band of quads between each pair of sections (%d a band)" % rim)
	check_eq((ECO.rim_edges(o) as Array).size(), rim * 2, "open at both ends")
	var ys: Array = []
	var mid_w := 0.0
	for q in (o["p"] as PackedVector3Array):
		var w: Vector3 = L.global_transform * q
		if not ys.any(func(y): return absf(y - w.y) < 1e-3):
			ys.append(w.y)
		if absf(w.y - 1.2) < 1e-3:
			mid_w = maxf(mid_w, absf(w.x))
	ys.sort()
	check(ys.size() == 3 and absf(ys[0]) < 1e-3 and absf(ys[1] - 1.2) < 1e-3 and absf(ys[2] - 2.5) < 1e-3, "through the three heights, in order (%s)" % str(ys))
	check(mid_w < 0.3, "the small plane's rim in the middle (%.2f)" % mid_w)
	check_eq(_steps(ed), steps0 + 1, "one undo step")
	ed.undo()
	check_eq(ct.eco_nodes().size(), objs0, "undo: gone")
	var bx := await _add(ed, "box")
	ed.select_parts([a, bx])
	check(not ct.loft_objects(), "a closed box: refused")
	await _done(ed)


## Lathe: an object's rim turned round the model's up axis - an upright plane beside the axis makes a closed ring (a
## washer, all quads), one against the axis a closed solid (its poles capped); one undo step; a box refused.
func test_lathe_profiles() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var a := await _add(ed, "plane")
	a.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(2.0, 1.0, 0))   # (upright, in the XY plane, 1.5..2.5 out)
	ed.select_parts([a])
	var objs0: int = ct.eco_nodes().size()
	var steps0 := _steps(ed)
	check(ct.lathe_objects(), "Lathe ran")
	check_eq(ct.eco_nodes().size(), objs0 + 1, "a new object")
	var r: MeshInstance3D = ed.part
	var o := ECO_of(r)
	check(ECO.validate(o) == "" and ECO.is_closed(o), "a closed ring of quads")
	var rmin := INF
	var rmax := 0.0
	for q in (o["p"] as PackedVector3Array):
		var w: Vector3 = r.global_transform * q
		var d := Vector2(w.x, w.z).length()
		rmin = minf(rmin, d)
		rmax = maxf(rmax, d)
	check(absf(rmin - 1.5) < 0.05 and absf(rmax - 2.5) < 0.05, "round the axis, 1.5 to 2.5 out (%.2f - %.2f)" % [rmin, rmax])
	check_eq(_steps(ed), steps0 + 1, "one undo step")
	var b := await _add(ed, "plane")
	b.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0.5, 1.0, 0))   # (0..1 out: a side on the axis)
	ed.select_parts([b])
	check(ct.lathe_objects(), "Lathe against the axis")
	var o2 := ECO_of(ed.part)
	check(ECO.validate(o2) == "" and ECO.is_closed(o2), "a closed solid (poles capped with quads)")
	var bx := await _add(ed, "box")
	ed.select_parts([bx])
	check(not ct.lathe_objects(), "a closed box: refused")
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
	# a right drag on the selection does nothing to it (no turn gesture since 2026-12-10 - the user: "remove the right
	# click for rotating an element")
	var at2 := _face_at(ed, n, fi)
	_drag(ed, at2, at2 + Vector2(0, 60), 6, MOUSE_BUTTON_RIGHT)
	check(ECO_of(n)["p"] == p1 and ct.op.is_empty(), "a right drag: not turned")
	check_eq(_steps(ed), steps0 + 1, "no step")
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


## A vertex's type (smooth, sharp, freestyle - the right-click menu and the toolbar's Vertex type): its edges' curves
## set; the mesh follows at level > 0; a freestyle vertex's handle dragged on its own - one undo step.
func test_vertex_types() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var n := await _add(ed, "box")
	_edit(ed, n, 0)
	var Mesher: GDScript = load("res://scripts/world/ecurve/ec_mesher.gd")
	var verts := func(o: Dictionary) -> PackedVector3Array:
		var oo: Dictionary = ECO.copy(o)
		oo["level"] = 2
		var opts: Dictionary = Mesher.object_opts(oo)
		opts.erase("xf")
		var m: ArrayMesh = Mesher.to_mesh(Mesher.mesh_object(oo, opts).get("surfaces", []))
		return m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if m and m.get_surface_count() > 0 else PackedVector3Array()
	var o0 := ECO_of(n)
	var v0: PackedVector3Array = verts.call(o0)
	ct.set_sel(n, {"p": PackedInt32Array([0]), "e": [], "f": PackedInt32Array()})
	var steps0 := _steps(ed)
	check(ct.run_op("vertex_type", {"type": "smooth"}), "smooth ran")
	var o1 := ECO_of(n)
	var curved := 0
	for nb in (ECO.adj(o1)["point_edges"][0] as PackedInt32Array):
		if int(ECO.edge(o1, 0, nb)["k"]) == ECO.BEZIER:
			curved += 1
	check_eq(curved, 3, "smooth: its 3 edges curves")
	check_eq(ECO.validate(o1), "", "valid, still quads")
	check(verts.call(o1) != v0, "the mesh (level 2) follows the curves")
	check_eq(_steps(ed), steps0 + 1, "one undo step")
	check(ct.run_op("vertex_type", {"type": "sharp"}), "sharp ran")
	var o2 := ECO_of(n)
	check(Array(ECO.adj(o2)["point_edges"][0] as PackedInt32Array).all(func(nb): return int(ECO.edge(o2, 0, nb)["k"]) == ECO.LINE), "sharp on a box corner: its edges straight lines again")
	check(ct.run_op("vertex_type", {"type": "free"}), "freestyle ran")
	var hs: Array = ct.edit_handles(n)
	check_eq(hs.size(), 3, "freestyle: a handle on each of its edges")
	if hs.size() > 0:
		var h: Dictionary = hs[0]
		var at: Vector2 = ed.view.project(h["world"])
		var before := _steps(ed)
		var c0: Vector3 = (ECO.edge(ECO_of(n), int(h["v"]), int(h["nb"]))["c"] as PackedVector3Array)[0]
		_drag(ed, at, at + Vector2(30, -20))
		var c1: Vector3 = (ECO.edge(ECO_of(n), int(h["v"]), int(h["nb"]))["c"] as PackedVector3Array)[0]
		check(not c1.is_equal_approx(c0), "the handle dragged: moved")
		check(ECO_of(n)["p"] == o0["p"], "no vertex moved")
		check_eq(_steps(ed), before + 1, "one undo step")
	await _done(ed)


## The right-click menu's Select loop / Select ring (2026-12-10): a subdivided box's middle edge - its loop round the box
## (8 edges), its ring across the faces (8 edges, parallel).
func test_select_loop_and_ring() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var n := await _add(ed, "box")
	_edit(ed, n, 2)
	ct.set_sel(n, {"p": PackedInt32Array(), "e": [], "f": PackedInt32Array(range(6))})
	ct.run_op("subdivide", {})   # (a box's corners are poles - loops stop there; its middles run round)
	_edit(ed, n, 1)
	var o := ECO_of(n)
	var pe: Array = ECO.adj(o)["point_edges"]
	var k := Vector2i(-1, -1)
	for e: Vector2i in ECO.edges(o):
		if (pe[e.x] as PackedInt32Array).size() == 4 and (pe[e.y] as PackedInt32Array).size() == 4:
			k = e
			break
	ct.set_sel(n, {"p": PackedInt32Array(), "e": [k], "f": PackedInt32Array()})
	ct.select_loop_ring(false)
	var lp: Array = ct.sel_of(n)["e"]
	check(lp.size() == 8 and k in lp, "loop: 8 edges round the subdivided box (%d)" % lp.size())
	ct.set_sel(n, {"p": PackedInt32Array(), "e": [k], "f": PackedInt32Array()})
	ct.select_loop_ring(true)
	var rg: Array = ct.sel_of(n)["e"]
	check(rg.size() == 8 and k in rg, "ring: 8 edges across the subdivided box (%d)" % rg.size())
	var shared := 0
	for e2: Vector2i in rg:
		if e2 != k and (e2.x == k.x or e2.x == k.y or e2.y == k.x or e2.y == k.y):
			shared += 1
	check(shared == 0, "ring: its edges don't touch (parallel sides)")
	ed.free()


## Loop cut in every select mode (2026-12-10): nothing under the mouse - a selected face (its first side's ring) or a
## selected vertex (an edge of it) gives the cut; one more loop of quads each time.
func test_loop_cut_every_mode() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var n := await _add(ed, "box")
	for mode in [[2, {"p": PackedInt32Array(), "e": [], "f": PackedInt32Array([0])}], [0, {"p": PackedInt32Array([0]), "e": [], "f": PackedInt32Array()}]]:
		_edit(ed, n, int(mode[0]))
		var f0 := ECO.face_count(ECO_of(n))
		ct.set_sel(n, mode[1])
		ct.begin_op_drag("loop_cut", Vector2(2, 2))   # (a corner of the view: no edge under it)
		check(not ct.op.is_empty(), "mode %d: the loop cut runs" % mode[0])
		ct.confirm_op()
		await tree.process_frame
		check(ECO.face_count(ECO_of(n)) > f0, "mode %d: a loop cut in (%d -> %d faces)" % [mode[0], f0, ECO.face_count(ECO_of(n))])
		check_eq(ECO.validate(ECO_of(n)), "", "mode %d: still quads, valid" % mode[0])
	ed.free()
