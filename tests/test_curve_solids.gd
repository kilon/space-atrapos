extends "res://tests/curve_case.gd"
## Curve modeling (scripts/editor/mesh/curve_tools.gd): the curves' shapes, the solids made of them (closed,
## facing out, the right volume), sketching by clicks, booleans of curves and live ones, the recipe and the
## SOLID box, roles, ghosts of cut solids.
## (Shared helpers: tests/curve_case.gd.)


func test_curve_shapes() -> void:
	var circ := CT.sample(_circle(Vector3(1, 0, 0), 0.5))
	check(circ.size() == 64, "a circle: 64 vertices (%d)" % circ.size())
	var off := 0.0
	for q in circ:
		off = maxf(off, absf(q.distance_to(Vector3(1, 0, 0)) - 0.5))
		check(absf(q.y) < 1e-6, "in its plane")
	check(off < 1e-5, "all on its radius")
	# a spline goes through its points
	var k := PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0.5), Vector3(2, 0, 0), Vector3(3, 0, 1)])
	var sp := CT.sample({"kind": "spline", "ctrl": k, "closed": false, "n": Vector3.UP})
	for q in k:
		var near := INF
		for s in sp:
			near = minf(near, s.distance_to(q))
		check(near < 1e-4, "the spline passes through %s" % q)
	# a three-point arc: through its middle point, ends where it should
	var a := CT.arc3(Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, 1))
	check(a[0].distance_to(Vector3(-1, 0, 0)) < 1e-5 and a[a.size() - 1].distance_to(Vector3(1, 0, 0)) < 1e-5, "the arc from its start to its end")
	var through := INF
	for q in a:
		through = minf(through, q.distance_to(Vector3(0, 0, 1)))
		check(absf(q.length() - 1.0) < 1e-4, "on the circle")
	check(through < 0.05, "through the third vertex (%.3f)" % through)
	check(CT.circumcentre(Vector3.ZERO, Vector3.RIGHT, Vector3.RIGHT * 2.0) == Vector3.INF, "three in a row: no circle")
	# a rectangle's corners rounded: the arcs stay inside the corners
	var r := _rect(1.0, 1.0)
	r["radii"] = PackedFloat32Array([0.2, 0.2, 0.2, 0.2])
	var rs := CT.sample(r)
	check(rs.size() > 12, "rounded corners add vertices (%d)" % rs.size())
	for q in rs:
		check(q.x > -1e-5 and q.x < 1.0 + 1e-5 and q.z > -1e-5 and q.z < 1.0 + 1e-5, "inside the square")
	check(not Vector3(0, 0, 0) in rs, "the sharp corner's gone")


func test_offset_join_bridge() -> void:
	for ccw in [true, false]:
		var o := CT.offset(_rect(1.0, 1.0, ccw), 0.1)
		var k: PackedVector3Array = o["ctrl"]
		var lo := Vector3.INF
		var hi := -Vector3.INF
		for q in k:
			lo = lo.min(q)
			hi = hi.max(q)
		check((hi - lo).distance_to(Vector3(1.2, 0, 1.2)) < 1e-4, "offset out by 0.1 each side, either winding (%s)" % (hi - lo))
	var c := CT.offset(_circle(Vector3.ZERO, 0.5), -0.1)
	check(absf((c["ctrl"][1] as Vector3).length() - 0.4) < 1e-5, "a circle offset in: radius 0.4")
	var l1 := {"kind": "line", "ctrl": PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0)]), "closed": false, "n": Vector3.UP}
	var l2 := {"kind": "line", "ctrl": PackedVector3Array([Vector3(2, 0, 1), Vector3(1, 0, 0)]), "closed": false, "n": Vector3.UP}
	var j := CT.join(l1, l2)
	check((j["ctrl"] as PackedVector3Array).size() == 3, "joined at the shared end: 3 vertices (%d)" % (j["ctrl"] as PackedVector3Array).size())
	check(str(j["kind"]) == "line", "two lines: a line")
	var br := CT.bridge(CT.sample(l1), PackedVector3Array([Vector3(2, 0, 0.5), Vector3(3, 0, 0.5)]))
	var bk: PackedVector3Array = br["ctrl"]
	check(bk[0].distance_to(Vector3(1, 0, 0)) < 1e-5 and bk[3].distance_to(Vector3(2, 0, 0.5)) < 1e-5, "the bridge joins the nearest ends")
	check((bk[1] - bk[0]).normalized().dot(Vector3.RIGHT) > 0.99, "leaving the first along its direction")


func test_solids_from_curves() -> void:
	_closed_solid(CT.extrude_mesh([_rect(1.0, 0.5)], 0.2), "extruded rectangle", 0.1, 0.01)
	_closed_solid(CT.extrude_mesh([_rect(1.0, 0.5, false)], 0.2), "extruded rectangle (wound the other way)", 0.1, 0.01)
	_closed_solid(CT.extrude_mesh([_rect(1.0, 0.5)], -0.2), "extruded downward", 0.1, 0.01)
	var rr := _rect(1.0, 1.0)
	rr["radii"] = PackedFloat32Array([0.25, 0.25, 0.25, 0.25])
	_closed_solid(CT.extrude_mesh([rr], 0.1), "extruded rounded square", (1.0 - (4.0 - PI) * 0.0625) * 0.1, 0.02)
	_closed_solid(CT.extrude_mesh([_circle(Vector3.ZERO, 0.5)], 1.0), "extruded circle", PI * 0.25, 0.01)
	var open_m := CT.extrude_mesh([{"kind": "line", "ctrl": PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3(1, 0, 1)]), "closed": false, "n": Vector3.UP}], 0.5)
	check(open_m != null and Shapes.open_edges(open_m) > 0, "an open edge extrudes into a wall (open)")
	# revolve: a square profile (0.2 side, 1 from the axis) round Y - a torus of square section: 2 pi R A
	var prof := {"kind": "line", "ctrl": PackedVector3Array([Vector3(0.9, 0, 0), Vector3(1.1, 0, 0), Vector3(1.1, 0.2, 0), Vector3(0.9, 0.2, 0)]), "closed": true, "n": Vector3.BACK}
	_closed_solid(CT.revolve_mesh([prof], TAU, 48, [Vector3.ZERO, Vector3.UP, -1]), "revolved square", TAU * 1.0 * 0.04, 0.02)
	# loft: two circles, one above the other - a cylinder
	_closed_solid(CT.loft_mesh([_circle(Vector3.ZERO, 0.5), _circle(Vector3(0, 1, 0), 0.5)]), "lofted circles", PI * 0.25, 0.02)
	# the second circle wound the other way: still a clean cylinder
	var c2 := _circle(Vector3(0, 1, 0), 0.5)
	c2["n"] = Vector3.DOWN
	_closed_solid(CT.loft_mesh([_circle(Vector3.ZERO, 0.5), c2]), "lofted circles (one reversed)", PI * 0.25, 0.02)
	# pipe along a straight line: pi r^2 L (16 sides: a little less)
	var path := {"kind": "line", "ctrl": PackedVector3Array([Vector3.ZERO, Vector3(0, 0, 2)]), "closed": false, "n": Vector3.UP}
	_closed_solid(CT.pipe_mesh([path], 0.1, 16), "pipe", PI * 0.01 * 2.0 * 0.974, 0.02)
	# pipe round a closed loop: a ring, no ends
	_closed_solid(CT.pipe_mesh([_circle(Vector3.ZERO, 1.0)], 0.1, 16), "pipe round a loop", TAU * 1.0 * PI * 0.01 * 0.974, 0.03)
	# sweep: a 0.2 square along a 2 m line
	var sq := {"kind": "line", "ctrl": PackedVector3Array([Vector3(-0.1, -0.1, 0), Vector3(0.1, -0.1, 0), Vector3(0.1, 0.1, 0), Vector3(-0.1, 0.1, 0)]), "closed": true, "n": Vector3.BACK}
	_closed_solid(CT.sweep_mesh(sq, path), "swept square", 0.04 * 2.0, 0.01)
	var f := CT.fill_mesh([_rect(1.0, 1.0)])
	check(f != null and f.surface_get_array_index_len(0) == 6, "fill: a square's two triangles")


func test_tabs_and_menu() -> void:
	var ed := await _editor()
	var tabs: TabContainer = ed._right_tabs
	check(tabs != null and tabs.get_tab_count() == 1 and not tabs.tabs_visible, "the side panel: one page, the mesh's and ECurves's together")
	var secs: Dictionary = ed.get_meta("side_secs", {})
	for t in ["OVERVIEW", "SOLID", "SKETCH", "EDGES", "MATERIAL"]:
		check(secs.has(t), "its section " + t)
	# only what's about the selection: nothing picked - the overview, sketching; a part - its sections
	ed.new_model(true)
	ed.select_part(null)
	ed.update_side_panel()
	check((secs["SKETCH"] as Control).visible and not (secs["SOLID"] as Control).visible and not (secs["MATERIAL"] as Control).visible and not (secs["EDGES"] as Control).visible, "nothing picked: no collection, material or edge sections")
	var bx: MeshInstance3D = ed.add_primitive("box")
	ed.select_part(bx)
	ed.update_side_panel()
	check((secs["SOLID"] as Control).visible and (secs["MATERIAL"] as Control).visible and not (secs["BOOLEAN"] as Control).visible, "a collection: its sections (not the booleans - one collection)")
	check(not (secs["EDIT MESH"] as Control).visible, "object mode: no mesh editing")
	ed.select_part(null)
	check(ed.curve_tab_shown(), "object mode: ECurves's keys work")
	var m: PopupPanel = ed.menu(Vector2(200, 200))
	check(m.find_child("MenuTabs", true, false) == null, "the right-click menu: one page, no tabs")
	var cp: Control = m.find_child("Page", true, false)
	check(cp != null and cp.find_child("Menu_Line", true, false) != null, "nothing picked: its ECurves page has the sketch tools")
	check(cp.find_child("Menu_Extrude", true, false) == null, "... and nothing for edges (none picked)")
	# every button on both pages has a tooltip
	for b in m.find_children("Menu_*", "Button", true, false):
		check((b as Button).tooltip_text != "", "tooltip on " + str(b.name))
	m.hide()
	# a curve picked: what's done to curves - not the sketch tools
	ed.new_model(true)
	ed.curve_tools.add_curve(_rect(1.0, 1.0))
	ed.curve_tools.select(0)
	m = ed.menu(Vector2(200, 200))
	cp = m.find_child("Page", true, false)
	check(cp.find_child("Menu_Extrude", true, false) != null and cp.find_child("Menu_Move edges".validate_node_name(), true, false) != null, "an edge picked: Extrude, Move edges")
	check(cp.find_child("Menu_Line", true, false) == null, "... no sketch tools")
	check(cp.find_child("Menu_Loft", true, false) == null, "... nor what needs two edges")
	m.hide()
	# its points picked: the points' tools only
	ed.curve_tools.pick_point(0, 1)
	m = ed.menu(Vector2(200, 200))
	cp = m.find_child("Page", true, false)
	check(cp.find_child("Menu_Separate vertices".validate_node_name(), true, false) != null, "vertices picked: Separate vertices")
	check(cp.find_child("Menu_Extrude", true, false) == null and cp.find_child("Menu_Union edges".validate_node_name(), true, false) == null, "... not the edges' tools")
	m.hide()
	# the panel's buttons all have tooltips and icons
	var page: Control = tabs.get_child(0)
	for b in page.find_children("*", "Button", true, false):
		check((b as Button).tooltip_text != "", "panel tooltip on " + str(b.name) + " " + (b as Button).text)
	for n in ["m_cv_line", "m_cv_extrude", "m_cv_revolve", "m_cv_loft", "m_cv_pipe", "m_cv_plane"]:
		check(EditorIcons.get_icon(n) != null, "icon " + n)
	await _done(ed)


func test_sketch_by_clicks_and_extrude() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.view.size = Vector2(1000, 700)
	ed.view.sv.size = Vector2i(1000, 700)
	ed.view.set_view("top")
	ed.view.target = Vector3.ZERO
	ed.view.dist = 4.0
	ed.view.update_camera()
	await tree.process_frame
	ct.grid_step = 0.05
	ct.snap_points = false
	ct.begin("rect")
	check(ct.tool == "rect", "the rectangle tool's on")
	check(ed.curve_tab_shown(), "the ECurves tab shown with it")
	check(ct.click(ct._screen(Vector3(0.01, 0, -0.01))), "first corner clicked")
	check(ct.click(ct._screen(Vector3(0.49, 0, 0.31))), "the opposite corner")
	check(ct.curves.size() == 1, "a rectangle made (%d edges)" % ct.curves.size())
	if ct.curves.size() == 1:
		var k: PackedVector3Array = ct.curves[0]["ctrl"]
		check(k.size() == 4 and ct.curves[0]["closed"], "4 corners, closed")
		check(k[0].distance_to(Vector3(0, 0, 0)) < 1e-4 and k[2].distance_to(Vector3(0.5, 0, 0.3)) < 1e-4, "snapped to the grid (%s .. %s)" % [k[0], k[2]])
	check(ct.tool == "rect", "the tool stays on for the next one")
	# a line: three clicks, Enter
	ct.begin("line")
	for p in [Vector3(-1, 0, 0), Vector3(-1, 0, 1), Vector3(-0.5, 0, 1)]:
		ct.click(ct._screen(p))
	var ev := InputEventKey.new()
	ev.keycode = KEY_ENTER
	ev.pressed = true
	check(ct.key(ev), "Enter ends the line")
	check(ct.curves.size() == 2 and (ct.curves[1]["ctrl"] as PackedVector3Array).size() == 3, "an open line of three vertices")
	# typed sizes: a circle of radius 0.25
	ct.begin("circle")
	ct.click(ct._screen(Vector3(1, 0, 1)))
	for ch in "0.25":
		var e2 := InputEventKey.new()
		e2.pressed = true
		e2.unicode = ch.unicode_at(0)
		ct.key(e2)
	ct.key(ev)
	check(ct.curves.size() == 3 and str(ct.curves[2]["kind"]) == "circle", "a circle from a typed radius")
	if ct.curves.size() == 3:
		var ck: PackedVector3Array = ct.curves[2]["ctrl"]
		check(absf(ck[0].distance_to(ck[1]) - 0.25) < 1e-5, "radius 0.25 (%.4f)" % ck[0].distance_to(ck[1]))
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	ct.key(esc)
	check(ct.tool == "", "Esc stops the tool")
	# undo takes the circle back, redo brings it
	ed.undo()
	check(ct.curves.size() == 2, "undo: the circle gone")
	ed.redo()
	check(ct.curves.size() == 3, "redo: back")
	# picking by clicking its line
	ct.select(-1)
	var at: Vector2 = ct._screen(Vector3(0.25, 0, 0))
	check(ct.pick(at) == 0, "a click on the rectangle's edge picks it")
	# extrude it into a solid part
	ct.select(0)
	var n0: int = ed.parts().size()
	var part: MeshInstance3D = ct.make_part("extrude", 0.2)
	check(part != null and ed.parts().size() == n0 + 1, "extruded: a new collection")
	if part:
		check(Shapes.open_edges(part.mesh) == 0, "closed solid")
		check(absf(Shapes.volume(part.mesh) - 0.5 * 0.3 * 0.2) < 0.001, "0.5 x 0.3 x 0.2 (%.4f)" % Shapes.volume(part.mesh))
	ed.undo()
	check(ed.parts().size() == n0, "undo removes the collection")
	# the interactive extrude: typed height, Enter
	ct.select(0)
	ct.begin_extrude()
	check(not ct.op.is_empty(), "extrude running")
	for ch in "0.4":
		var e3 := InputEventKey.new()
		e3.pressed = true
		e3.unicode = ch.unicode_at(0)
		ct.key(e3)
	ct.key(ev)
	check(ct.op.is_empty() and ed.parts().size() == n0 + 1, "typed 0.4 + Enter: made")
	if ed.parts().size() == n0 + 1:
		var p2: MeshInstance3D = ed.parts()[-1]
		check(absf(Shapes.volume(p2.mesh) - 0.5 * 0.3 * 0.4) < 0.001, "0.4 high (%.4f)" % Shapes.volume(p2.mesh))
	# fillet the rectangle's corners (kept on the curve), then offset it
	ct.select(0)
	ct.begin_fillet_corners()
	ct.op["value"] = 0.05
	ct._op_update()
	ct.confirm_op()
	check(ct.curves[0].has("radii") and is_equal_approx((ct.curves[0]["radii"] as PackedFloat32Array)[0], 0.05), "corners rounded, kept on the edge")
	ct.select(0)
	ct.begin_offset()
	ct.op["value"] = 0.1
	ct._op_update()
	ct.confirm_op()
	check(ct.curves.size() == 4, "offset: a new edge (%d)" % ct.curves.size())
	await _done(ed)


func test_keys_and_saving() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.show_right_tab(1)
	var k := InputEventKey.new()
	k.pressed = true
	k.keycode = KEY_L
	check(ct.key(k), "L in object mode: the line tool")
	check(ct.tool == "line", "line on")
	ct.stop()
	ed.mode = "edit"
	check(not ct.key(k), "in edit mode L is the mesh's own")
	ed.mode = "object"
	# kept beside the model, read back
	ct.curves = [_rect(1, 2), _circle(Vector3(0, 1, 0), 0.3, Vector3.BACK)]
	ct.curves[0]["radii"] = PackedFloat32Array([0.1, 0, 0, 0.1])
	var f := "user://test_curves/model.glb"
	DirAccess.make_dir_recursive_absolute("user://test_curves")
	ct.save_beside(f)
	check(FileAccess.file_exists(f + ".curves.json"), "saved beside the model")
	var back := CT.from_json(JSON.parse_string(FileAccess.get_file_as_string(f + ".curves.json"))["curves"])
	check(back.size() == 2 and str(back[1]["kind"]) == "circle", "read back: both edges")
	check(is_equal_approx((back[0]["radii"] as PackedFloat32Array)[0], 0.1), "with their corner radii")
	check((back[1]["n"] as Vector3).is_equal_approx(Vector3.BACK), "and their planes")
	ct.curves = []
	ct.save_beside(f)
	check(not FileAccess.file_exists(f + ".curves.json"), "no edges: the file's removed")
	await _done(ed)


func test_procedural_solids() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 0.5))
	ct.select(0)
	var part: MeshInstance3D = ct.make_part("extrude", 0.2)
	check(part != null and part.has_meta("curve_solid"), "the extrusion keeps its recipe")
	if part == null:
		await _done(ed)
		return
	check(absf(_vol(part) - 0.1) < 1e-3, "1 x 0.5 x 0.2 (%.4f)" % _vol(part))
	var mat: Material = part.mesh.surface_get_material(0)
	# the curve made wider: the solid follows
	var before: Array = ct._state()
	var k: PackedVector3Array = ct.curves[0]["ctrl"]
	k[1].x = 2.0
	k[2].x = 2.0
	ct.curves[0]["ctrl"] = k
	ct._changed("Widen", before)
	check(absf(_vol(part) - 0.2) < 1e-3, "the edge widened to 2 m: the solid follows (%.4f)" % _vol(part))
	check(part.mesh.surface_get_material(0) == mat, "its material kept")
	check(Shapes.open_edges(part.mesh) == 0, "still closed")
	ed.undo()
	check(absf(_vol(part) - 0.1) < 1e-3, "undo: the edge and the solid back (%.4f)" % _vol(part))
	ed.redo()
	check(absf(_vol(part) - 0.2) < 1e-3, "redo: wide again")
	# corners filleted on the curve: the solid's corners round
	ct.select(0)
	ct.begin_fillet_corners()
	ct.op["value"] = 0.1
	ct._op_update()
	ct.confirm_op()
	check(_vol(part) < 0.2 - 1e-4 and _vol(part) > 0.19, "corners rounded on the edge: the solid's too (%.4f)" % _vol(part))
	# its settings: the height
	ed.select_part(part)
	ct.set_spec("value", 0.4)
	check(_vol(part) > 0.38, "height 0.4: made again (%.4f)" % _vol(part))
	check((ct._w("solid_box") as Control).visible, "the SOLID box shows for it")
	check(is_equal_approx((ct._w("solid_value") as SpinBox).value, 0.4), "showing its height")
	ed.undo()
	check(_vol(part) < 0.2, "undo: height 0.2 again (%.4f)" % _vol(part))
	ct.pick_part_curves()
	check(ct.sel == [0], "Pick its edges picks the rectangle")
	# a copy of the part (duplicate) follows the same curves: an instance
	ed.duplicate_part()
	var copy: MeshInstance3D = ed.part
	check(copy != part and copy.has_meta("curve_solid"), "a duplicate keeps the recipe")
	# a curve deleted: the solids stay as they were
	var v0 := _vol(part)
	ct.select(0)
	ct.delete_selected()
	check(is_equal_approx(_vol(part), v0), "its edge deleted: it stays as it is")
	ed.undo()
	# made a plain mesh: no longer follows
	ed.select_part(part)
	ct.unlink_part()
	check(not part.has_meta("curve_solid"), "plain mesh now")
	before = ct._state()
	k = ct.curves[0]["ctrl"]
	k[1].x = 3.0
	ct.curves[0]["ctrl"] = k
	ct._changed("Move", before)
	check(is_equal_approx(_vol(part), v0), "the edge changed: the plain mesh didn't")
	check(not is_equal_approx(_vol(copy), v0), "... but the linked copy did")
	ed.undo()
	ed.undo()
	check(part.has_meta("curve_solid"), "undo: linked again")
	# the recipe through JSON (as saved in the glb's extras): ids come back as floats - still found
	var spec: Dictionary = JSON.parse_string(JSON.stringify(part.get_meta("curve_solid")))
	check(ct.solid_of(spec) != null, "the recipe works after a round trip through JSON")
	await _done(ed)


func test_holes() -> void:
	var outer := _rect(1.0, 0.5)
	var hole := _circle(Vector3(0.5, 0, 0.25), 0.1)
	var rs := CT.regions([outer, hole])
	check(rs.size() == 1 and (rs[0]["holes"] as Array).size() == 1, "the circle is the rectangle's hole")
	_closed_solid(CT.extrude_mesh([outer, hole], 0.2), "a plate with a round hole", (0.5 - PI * 0.01) * 0.2, 0.01)
	_closed_solid(CT.extrude_mesh([hole, outer], -0.2), "the same, picked the other way, pushed down", (0.5 - PI * 0.01) * 0.2, 0.01)
	var two := _circle(Vector3(0.2, 0, 0.25), 0.05)
	var hole2 := _circle(Vector3(0.7, 0, 0.25), 0.08)
	_closed_solid(CT.extrude_mesh([outer, two, hole2], 0.1), "two holes", (0.5 - PI * (0.0025 + 0.0064)) * 0.1, 0.01)
	# an island in the hole: a solid of its own
	var island := _circle(Vector3(0.5, 0, 0.25), 0.04)
	_closed_solid(CT.extrude_mesh([outer, hole, island], 0.1), "a hole with an island", (0.5 - PI * 0.01 + PI * 0.0016) * 0.1, 0.01)
	var f := CT.fill_mesh([outer, hole])
	var area := 0.0
	var a := f.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for t in range(0, ix.size(), 3):
		area += (v[ix[t + 1]] - v[ix[t]]).cross(v[ix[t + 2]] - v[ix[t]]).length() * 0.5
	check(absf(area - (0.5 - PI * 0.01)) < 0.005, "fill with a hole: the ring's area (%.4f)" % area)


func test_moved_solid_takes_its_curves() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.view.size = Vector2(1000, 700)
	ed.view.sv.size = Vector2i(1000, 700)
	ed.new_model(true)
	ed.view.set_view("top")
	ed.view.target = Vector3.ZERO
	ed.view.dist = 4.0
	ed.view.update_camera()
	ct.add_curve(_rect(1.0, 0.5))
	ct.select(0)
	var part: MeshInstance3D = ct.make_part("extrude", 0.2)
	part.position = Vector3(0.5, 0.7, 0.0)   # (moved - as a drag of the part does)
	var own: Dictionary = ct.owner_xfs()
	check(own.has(int(ct.curves[0]["id"])) and (own[int(ct.curves[0]["id"])] as Transform3D).origin.is_equal_approx(Vector3(0.5, 0.7, 0)), "the edge is placed by its solid")
	# picked where it's drawn now (with the part), not where its points were
	ct.select(-1)
	check(ct.pick(ct._screen(Vector3(1.0, 0.7, 0.0))) == 0, "picked at its new place")
	ct.select(0)
	var h: Array = ct.pick_handle(ct._screen(Vector3(1.5, 0.7, 0.0)))
	check(h == [0, 1], "its corner handle where it's drawn (%s)" % [h])
	# a copy made from it lands where it shows
	ct.duplicate_selected()
	var dk: PackedVector3Array = ct.curves[1]["ctrl"]
	check(absf(dk[0].y - 0.7) < 1e-5, "a copy of a placed edge shows where it does (y %.2f)" % dk[0].y)
	# a new solid from the placed curve sits on it
	ct.select(0)
	var p2: MeshInstance3D = ct.make_part("pipe", 0.02)
	check(p2 != null and p2.position.is_equal_approx(Vector3(0.5, 0.7, 0.0)), "a new solid from it is placed with it")
	await _done(ed)


func test_curve_booleans() -> void:
	var a := _rect(1.0, 1.0)
	var b := {"kind": "line", "ctrl": PackedVector3Array([Vector3(0.5, 0, 0.5), Vector3(1.5, 0, 0.5), Vector3(1.5, 0, 1.5), Vector3(0.5, 0, 1.5)]), "closed": true, "n": Vector3.UP}
	var u: Array = CT.curve_bool([a, b], "union")
	check(u.size() == 1, "two overlapping squares: one outline (%d)" % u.size())
	if u.size() == 1:
		check(absf(absf(CT._winding(CT.sample(u[0]), Vector3.UP)) * 0.5 - 1.75) < 1e-3, "its area 1.75 (%.3f)" % (absf(CT._winding(CT.sample(u[0]), Vector3.UP)) * 0.5))
		check((u[0]["ctrl"] as PackedVector3Array).size() == 8, "an L-ish outline: 8 corners (%d)" % (u[0]["ctrl"] as PackedVector3Array).size())
	var i: Array = CT.curve_bool([a, b], "intersect")
	check(i.size() == 1 and absf(absf(CT._winding(CT.sample(i[0]), Vector3.UP)) * 0.5 - 0.25) < 1e-3, "intersect: the 0.5 x 0.5 they share")
	var d: Array = CT.curve_bool([a, b], "subtract")
	check(d.size() == 1 and absf(absf(CT._winding(CT.sample(d[0]), Vector3.UP)) * 0.5 - 0.75) < 1e-3, "subtract: 0.75 left")
	# a circle inside the square: subtract makes a hole - extruded, a holed plate
	var hole := _circle(Vector3(0.5, 0, 0.5), 0.2)
	var cut: Array = CT.curve_bool([a, hole], "subtract")
	check(cut.size() == 2, "the square minus a circle inside it: outline + hole (%d)" % cut.size())
	_closed_solid(CT.extrude_mesh(cut, 0.1), "the cut edges extruded", (1.0 - PI * 0.04) * 0.1, 0.01)
	# not on one plane: nothing
	var up := _rect(1.0, 1.0)
	var k: PackedVector3Array = up["ctrl"]
	for j in k.size():
		k[j].y = 0.5
	var lifted: Array = CT.curve_bool([a, up], "union")
	check(lifted.size() == 1 and absf((lifted[0]["ctrl"] as PackedVector3Array)[0].y) < 1e-5, "a parallel plane above: brought down onto the first's plane")
	# in the editor: the picked curves replaced by the result, one undo step
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(a)
	ct.add_curve(hole)
	ct.select(0)
	ct.select(1, true)
	ct.curve_boolean("subtract")
	check(ct.curves.size() == 2 and ct.sel.size() == 2, "replaced by the outline and its hole")
	var part: MeshInstance3D = ct.make_part("extrude", 0.1)
	check(part != null and absf(Shapes.volume(part.mesh) - (1.0 - PI * 0.04) * 0.1) < 0.002, "extruded: the holed plate")
	ed.undo()
	ed.undo()
	check(ct.curves.size() == 2 and str(ct.curves[1]["kind"]) == "circle", "undo: the square and the circle back")
	await _done(ed)


func test_live_boolean() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	var a: MeshInstance3D = ct.make_part("extrude", 0.4)
	ct.add_curve(_circle(Vector3(0.5, 0, 0.5), 0.2))
	ct.select(1)
	var b: MeshInstance3D = ct.make_part("extrude", 0.4)
	b.position = Vector3(0, -0.1, 0)   # (through A: taller than it, from below)
	b.mesh = CT.extrude_mesh([ct.curves[1]], 0.6)
	b.set_meta("curve_solid", {"kind": "extrude", "ids": [int(ct.curves[1]["id"])], "value": 0.6, "segs": 32, "axis": -1})
	ed.shape_tools.keep_b = false
	check(ed.shape_tools.boolean("difference", a, b, true), "the boolean ran")
	var spec: Dictionary = a.get_meta("curve_solid", {})
	check(str(spec.get("kind", "")) == "bool", "the result keeps a live recipe")
	var v0 := Shapes.volume(a.mesh)
	check(absf(v0 - (1.0 - PI * 0.04) * 0.4) < 0.01, "a 1 x 1 x 0.4 block with a round hole (%.4f)" % v0)
	# the hole's circle made bigger: the result follows
	var before: Array = ct._state()
	var k: PackedVector3Array = ct.curves[1]["ctrl"]
	k[1] = Vector3(0.8, 0, 0.5)
	ct.curves[1]["ctrl"] = k
	ct._changed("Bigger hole", before)
	var v1 := Shapes.volume(a.mesh)
	check(absf(v1 - (1.0 - PI * 0.09) * 0.4) < 0.01, "the hole's edge widened: the hole is wider (%.4f)" % v1)
	# A's curve changed: follows too
	before = ct._state()
	k = ct.curves[0]["ctrl"]
	k[1].x = 2.0
	k[2].x = 2.0
	ct.curves[0]["ctrl"] = k
	ct._changed("Wider block", before)
	check(Shapes.volume(a.mesh) > v1 + 0.3, "the block's edge widened: the result too (%.4f)" % Shapes.volume(a.mesh))
	check(ct.owner_xfs().has(int(ct.curves[1]["id"])), "B's edges still placed (through the recipe)")
	ed.undo()
	ed.undo()
	ed.undo()
	check(str(a.get_meta("curve_solid", {}).get("kind", "")) == "extrude", "undo the boolean: A is its extrusion again")
	await _done(ed)


func test_curve_boolean_results_are_lean() -> void:
	var sq := _rect(1.0, 1.0)
	# a circle biting into the square's side
	var bite := _circle(Vector3(1.0, 0, 0.5), 0.3)
	var r: Array = CT.curve_bool([sq, bite], "subtract")
	check(r.size() == 1, "one outline")
	if r.size() == 1:
		var k: PackedVector3Array = r[0]["ctrl"]
		check(str(r[0]["kind"]) == "path", "a path: straight sides and an arc (%s)" % r[0]["kind"])
		check(k.size() <= 12, "few vertices: %d (the boolean gave ~40)" % k.size())
		var want := 1.0 - PI * 0.09 * 0.5
		var got := absf(CT._winding(CT.sample(r[0]), Vector3.UP)) * 0.5
		check(absf(got - want) < want * 0.01, "its shape kept: area %.4f, want %.4f" % [got, want])
		var corners := 0
		for b in (r[0]["sharp"] as PackedByteArray):
			corners += b
		check(corners == 6, "6 corners: the square's 4 and where the arc meets it (%d)" % corners)
		_closed_solid(CT.extrude_mesh(r, 0.1), "the bitten square extruded", want * 0.1, 0.015)
	# a circle inside: the hole is that circle itself
	var r2: Array = CT.curve_bool([sq, _circle(Vector3(0.5, 0, 0.5), 0.2)], "subtract")
	check(r2.size() == 2, "outline + hole")
	if r2.size() == 2:
		var kinds := [str(r2[0]["kind"]), str(r2[1]["kind"])]
		check("circle" in kinds and "line" in kinds, "the square stays a 4-corner line, the hole a circle (%s)" % [kinds])
		for c in r2:
			if str(c["kind"]) == "line":
				check((c["ctrl"] as PackedVector3Array).size() == 4, "4 corners")
	# two circles unioned: a smooth path with two corners where they meet
	var u: Array = CT.curve_bool([_circle(Vector3.ZERO, 0.5), _circle(Vector3(0.6, 0, 0), 0.5)], "union")
	check(u.size() == 1 and (u[0]["ctrl"] as PackedVector3Array).size() <= 14, "two circles: one lean path (%d vertices)" % ((u[0]["ctrl"] as PackedVector3Array).size() if u.size() == 1 else -1))
	if u.size() == 1:
		var d := 0.6
		var lens := 2.0 * 0.25 * acos(d / 1.0) - 0.5 * d * sqrt(1.0 - d * d)   # (the overlap of two r 0.5 circles d apart)
		var want := 2.0 * PI * 0.25 - lens
		var got := absf(CT._winding(CT.sample(u[0]), Vector3.UP)) * 0.5
		check(absf(got - want) < want * 0.01, "the union's area %.4f, want %.4f" % [got, want])
	# kept with the model: the path's corners too
	var back := CT.from_json(JSON.parse_string(JSON.stringify(CT.to_json(r))))
	check(back.size() == 1 and (back[0]["sharp"] as PackedByteArray) == (r[0]["sharp"] as PackedByteArray), "a path's corners saved and read back")


func test_simplify_curve() -> void:
	# a dense outline (as the old curve booleans left them): a square with a round bite, 40-odd points
	var sq := _rect(1.0, 1.0)
	var r: Array = CT.curve_bool([sq, _circle(Vector3(1.0, 0, 0.5), 0.3)], "subtract")
	var full := {"kind": "line", "ctrl": CT.sample(r[0]), "closed": true, "n": Vector3.UP}
	check((full["ctrl"] as PackedVector3Array).size() > 30, "a dense line to start (%d vertices)" % (full["ctrl"] as PackedVector3Array).size())
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(full)
	ct.select(0)
	var part: MeshInstance3D = ct.make_part("extrude", 0.1)
	var v0 := Shapes.volume(part.mesh)
	var id0: int = ct.curves[0]["id"]
	ct.select(0)
	ct.simplify_selected()
	var k: PackedVector3Array = ct.curves[0]["ctrl"]
	check(k.size() <= 12, "simplified to %d vertices" % k.size())
	check(int(ct.curves[0]["id"]) == id0, "the same edge (its id kept)")
	check(absf(Shapes.volume(part.mesh) - v0) < v0 * 0.015, "its solid follows, its shape kept (%.4f vs %.4f)" % [Shapes.volume(part.mesh), v0])
	ed.undo()
	check((ct.curves[0]["ctrl"] as PackedVector3Array).size() > 30, "undo: dense again")
	await _done(ed)


func test_curve_boolean_keeps_true_arcs() -> void:
	# (the user's case: a small circle minus a big one overlapping it - a short arc of the big one bites in)
	var big := {"kind": "circle", "ctrl": PackedVector3Array([Vector3(-1.7, 0, -0.35), Vector3(-0.8, 0, -0.85)]), "closed": true, "n": Vector3.UP}
	var small := {"kind": "circle", "ctrl": PackedVector3Array([Vector3(-0.45, 0, -0.45), Vector3(-0.05, 0, -0.75)]), "closed": true, "n": Vector3.UP}
	var circles := [[Vector3(-1.7, 0, -0.35), Vector3(-1.7, 0, -0.35).distance_to(Vector3(-0.8, 0, -0.85))], [Vector3(-0.45, 0, -0.45), 0.5]]
	for op in ["subtract", "intersect", "union"]:
		var r: Array = CT.curve_bool([small, big], op)
		check(r.size() == 1, "%s: one edge" % op)
		if r.size() != 1:
			continue
		var off := _off_circles(r[0], circles)
		check(off < 0.002, "%s: on the true circles (%.4f m off at worst)" % [op, off])
		check((r[0]["ctrl"] as PackedVector3Array).size() <= 14, "%s: lean (%d vertices)" % [op, (r[0]["ctrl"] as PackedVector3Array).size()])
	# a point of a path's arc moved off its circle: the run is a smooth spline instead, through its points
	var r2: Array = CT.curve_bool([small, big], "subtract")
	var c: Dictionary = r2[0].duplicate(true)
	var k: PackedVector3Array = c["ctrl"]
	var j := 0
	while (c["sharp"] as PackedByteArray)[j] == 1:
		j += 1
	k[j] += Vector3(0.05, 0, 0.05)
	c["ctrl"] = k
	var s := CT.sample(c)
	var near := INF
	for i in s.size():
		var p := Geometry3D.get_closest_point_to_segment(k[j], s[i], s[(i + 1) % s.size()])
		near = minf(near, p.distance_to(k[j]))
	check(near < 1e-3, "a moved vertex: the edge still passes through it (%.5f)" % near)


func test_small_intersections_stay_lean() -> void:
	# a small lens where a big circle and a small one overlap: two arcs, two corners
	var big := {"kind": "circle", "ctrl": PackedVector3Array([Vector3(-1.7, 0, -0.35), Vector3(-0.8, 0, -0.85)]), "closed": true, "n": Vector3.UP}
	var small := {"kind": "circle", "ctrl": PackedVector3Array([Vector3(-0.45, 0, -0.45), Vector3(-0.05, 0, -0.75)]), "closed": true, "n": Vector3.UP}
	for order in [[small, big], [big, small]]:
		var r: Array = CT.curve_bool(order, "intersect")
		check(r.size() == 1, "one lens")
		if r.size() == 1:
			var k: PackedVector3Array = r[0]["ctrl"]
			check(k.size() == 4, "the lens: 2 corners + an arc's middle each (%d vertices)" % k.size())
			var circles := [[Vector3(-1.7, 0, -0.35), Vector3(-1.7, 0, -0.35).distance_to(Vector3(-0.8, 0, -0.85))], [Vector3(-0.45, 0, -0.45), 0.5]]
			check(_off_circles(r[0], circles) < 0.002, "on the true circles")
	# a tiny square cut by a big circle: straight sides stay straight, the arc an arc
	var sq := _rect(0.2, 0.2)
	var c := _circle(Vector3(0.2, 0, 0.2), 0.12)
	var r2: Array = CT.curve_bool([sq, c], "intersect")
	check(r2.size() == 1 and (r2[0]["ctrl"] as PackedVector3Array).size() <= 5, "a quarter disc: corner, two sides, an arc (%d vertices)" % ((r2[0]["ctrl"] as PackedVector3Array).size() if r2.size() == 1 else -1))


func test_curves_move_turn_scale_in_3d() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 0.5))
	ct.select(0)
	var part: MeshInstance3D = ct.make_part("extrude", 0.2)
	ct.select(0)
	# G, Y, 0.5, Enter: up half a metre - off its plane, into 3D; its solid follows
	check(_key(ct, KEY_G), "G with an edge picked: move it")
	check(str(ct.op.get("kind", "")) == "move", "moving")
	_key(ct, KEY_Y)
	_type(ct, "0.5")
	_key(ct, KEY_ENTER)
	var k: PackedVector3Array = ct.curves[0]["ctrl"]
	check(absf(k[0].y - 0.5) < 1e-5 and absf(k[2].y - 0.5) < 1e-5, "lifted 0.5 m on Y (%s)" % k[0])
	check(absf(part.mesh.get_aabb().position.y - 0.5) < 1e-4, "its solid follows (%.3f)" % part.mesh.get_aabb().position.y)
	# R, X, 90: stood up on edge - its plane turned too
	_key(ct, KEY_R)
	_key(ct, KEY_X)
	_type(ct, "90")
	_key(ct, KEY_ENTER)
	var n: Vector3 = ct.curves[0]["n"]
	check(absf(n.y) < 1e-4 and absf(absf(n.z) - 1.0) < 1e-4, "turned 90° about X: facing along Z now (%s)" % n)
	check(absf(Shapes.volume(part.mesh) - 0.1) < 1e-3, "the solid turned with it, the same size (%.4f)" % Shapes.volume(part.mesh))
	check(Shapes.open_edges(part.mesh) == 0, "and closed")
	# S, 2: twice the size about its middle
	_key(ct, KEY_S)
	_type(ct, "2")
	_key(ct, KEY_ENTER)
	check(absf(Shapes.volume(part.mesh) - 0.4) < 2e-3, "scaled x2: the outline 4x the area (%.4f)" % Shapes.volume(part.mesh))
	# undo: back step by step
	ed.undo()
	ed.undo()
	ed.undo()
	k = ct.curves[0]["ctrl"]
	check(absf(k[0].y) < 1e-5 and (ct.curves[0]["n"] as Vector3).is_equal_approx(Vector3.UP), "undo x3: back on the ground")
	check(absf(Shapes.volume(part.mesh) - 0.1) < 1e-3, "the solid too")
	# Esc cancels; X while moving is an axis, not Delete
	_key(ct, KEY_G)
	_key(ct, KEY_X)
	check(ct.curves.size() == 1 and int(ct.op.get("axis", -1)) == 0, "X while moving: the X axis (nothing deleted)")
	_key(ct, KEY_ESCAPE)
	check(ct.op.is_empty() and absf((ct.curves[0]["ctrl"] as PackedVector3Array)[0].y) < 1e-5, "Esc: nothing moved")
	await _done(ed)


func test_curve_booleans_across_planes() -> void:
	var sq := _rect(1.0, 1.0)
	# a circle lifted 0.3 m above the square (a parallel plane): cut out as the same circle, on the square's plane
	var lifted := _circle(Vector3(0.5, 0.3, 0.5), 0.2)
	var r: Array = CT.curve_bool([sq, lifted], "subtract")
	check(r.size() == 2, "outline + hole (%d)" % r.size())
	var hole := {}
	for c in r:
		if str(c["kind"]) == "circle":
			hole = c
	check(not hole.is_empty(), "the hole is still a circle")
	if not hole.is_empty():
		check(absf((hole["ctrl"] as PackedVector3Array)[0].y) < 1e-6 and absf((hole["ctrl"] as PackedVector3Array)[1].y) < 1e-6, "brought down onto the square's plane")
	_closed_solid(CT.extrude_mesh(r, 0.1), "extruded with its hole", (1.0 - PI * 0.04) * 0.1, 0.01)
	# a circle tilted 60° (standing at an angle): projected - seen square-on from the square, an ellipse
	var tilt := Vector3.UP.rotated(Vector3.RIGHT, deg_to_rad(60.0))
	var tilted := {"kind": "circle", "ctrl": PackedVector3Array([Vector3(0.5, 0.2, 0.5), Vector3(0.7, 0.2, 0.5)]), "closed": true, "n": tilt}
	var r2: Array = CT.curve_bool([sq, tilted], "subtract")
	check(r2.size() == 2, "outline + a projected hole (%d)" % r2.size())
	var area := 0.0
	for c in r2:
		for q in CT.sample(c):
			check(absf(q.y) < 1e-5, "on the square's plane")
			break
		area += CT._winding(CT.sample(c), Vector3.UP) * 0.5 * (1.0 if CT._winding(CT.sample(c), Vector3.UP) > 0 else 1.0)
	var holes_area := 0.0
	for c in r2:
		var w := absf(CT._winding(CT.sample(c), Vector3.UP)) * 0.5
		if w < 0.5:
			holes_area += w
	var want := PI * 0.04 * cos(deg_to_rad(60.0))
	check(absf(holes_area - want) < want * 0.02, "the hole is the circle as seen from above: an ellipse of area %.4f (want %.4f)" % [holes_area, want])
	# standing exactly edge-on: left out (nothing to cut)
	var edge := {"kind": "circle", "ctrl": PackedVector3Array([Vector3(0.5, 0.2, 0.5), Vector3(0.7, 0.2, 0.5)]), "closed": true, "n": Vector3.BACK}
	check(not CT.projectable(edge, Vector3.UP), "edge-on: can't be projected")
	check(CT.curve_bool([sq, edge], "subtract").is_empty(), "nothing to do with only an edge-on one")
	var r3: Array = CT.curve_bool([sq, edge, _circle(Vector3(0.5, 0, 0.5), 0.1)], "subtract")
	check(r3.size() == 2, "the edge-on one left out, the rest done (%d)" % r3.size())


func test_panel_buttons_enable_and_run() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.add_curve(_circle(Vector3(1.0, 0, 0.5), 0.3))
	ct.select(0)
	var union: Button = ct._panel_btns["op_Union edges"][0]
	check(union.disabled, "one edge picked: Union off")
	ct.select(1, true)
	for n in ["Union edges", "Subtract edges", "Intersect edges", "Join edges", "Bridge edge", "Loft", "Sweep"]:
		check(not (ct._panel_btns["op_" + n][0] as Button).disabled, n + " on with two picked")
	union.pressed.emit()
	check(ct.curves.size() == 1 and str(ct.curves[0]["kind"]) == "path", "pressing Union ran it: one outline")
	# the panel's connections are methods (they survive a hot reload), not lambdas
	for k in ct._panel_btns:
		var e = ct._panel_btns[k]
		if not (e is Button or e is Array):
			continue   # (the SOLID box's controls, kept there too)
		var b: Button = e if e is Button else e[0]
		for c in b.pressed.get_connections():
			check(not (c["callable"] as Callable).is_custom() or (c["callable"] as Callable).get_object() == ct, "%s: pressed goes to a method of the edge tools" % k)
	await _done(ed)


func test_negative_extrusions() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	# a block (positive), then a circle on its top
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	var block: MeshInstance3D = ct.make_part("extrude", 0.4)
	ct.add_curve(_circle(Vector3(0.5, 0.4, 0.5), 0.2))
	ct.select(1)
	# extruding down: positive by default - a new solid, nothing cut
	ct.begin_extrude()
	ct.op["value"] = -0.2
	ct._op_update()
	check(not ct.op.get("neg", false), "positive by default")
	ct.confirm_op()
	check(ed.parts().size() == 2 and absf(Shapes.volume(block.mesh) - 0.4) < 1e-3, "positive: a solid of its own, the block whole")
	ed.undo()
	check(ed.parts().size() == 1, "undo: gone")
	# N: negative - cut from the block it's in, live
	ct.select(1)
	ct.begin_extrude()
	ct.op["value"] = -0.2
	_key(ct, KEY_N)
	check(ct.op.get("neg", false) and ct.op.get("target") == block, "N: negative, cutting the block")
	ct.confirm_op()
	check(ed.parts().size() == 1, "the cutter's collection went into the cut")
	var want := 0.4 - PI * 0.04 * 0.2
	check(absf(Shapes.volume(block.mesh) - want) < 0.005, "a 0.2 deep round pocket (%.4f, want %.4f)" % [Shapes.volume(block.mesh), want])
	check(str(block.get_meta("curve_solid", {}).get("kind", "")) == "bool", "live: the block keeps the cut as a recipe")
	# the pocket's curve made bigger: the cut follows
	var before: Array = ct._state()
	var k: PackedVector3Array = ct.curves[1]["ctrl"]
	k[1] = Vector3(0.8, 0.4, 0.5)
	ct.curves[1]["ctrl"] = k
	ct._changed("Bigger", before)
	want = 0.4 - PI * 0.09 * 0.2
	check(absf(Shapes.volume(block.mesh) - want) < 0.006, "the circle widened: the pocket too (%.4f, want %.4f)" % [Shapes.volume(block.mesh), want])
	# made positive again: the cutter its own part, the block whole
	ed.select_part(block)
	ct.make_positive()
	check(ed.parts().size() == 2 and absf(Shapes.volume(block.mesh) - 0.4) < 1e-3, "positive again: the block whole, the cutter a collection")
	var cutter: MeshInstance3D = ed.parts()[1]
	check(cutter.has_meta("curve_solid") and absf(Shapes.volume(cutter.mesh) - PI * 0.09 * 0.2) < 0.005, "the cutter: the 0.3-radius disc, still following its edge")
	# and negative again, from the SOLID box's button
	ed.select_part(cutter)
	ct.make_negative()
	check(ed.parts().size() == 1 and Shapes.volume(block.mesh) < 0.4 - 0.05, "Negative: cut from the block again")
	ed.undo()
	check(ed.parts().size() == 2, "undo: positive")
	await _done(ed)


func test_curves_redrawn_when_their_solid_moves() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	var part: MeshInstance3D = ct.make_part("extrude", 0.2)
	await tree.process_frame
	await tree.process_frame
	var drawn := [0]
	var count := func(): drawn[0] += 1
	ct.layer.draw.connect(count)
	part.position += Vector3(0, 0.5, 0)   # (moved as G / the gizmo / a drag do)
	await tree.process_frame
	await tree.process_frame
	check(drawn[0] > 0, "the edges' layer redrawn as their solid moved (%d)" % drawn[0])
	ct.layer.draw.disconnect(count)
	await _done(ed)


func test_recipe_tree_editable_any_time() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	var block: MeshInstance3D = ct.make_part("extrude", 0.4)
	ct.add_curve(_circle(Vector3(0.5, 0.4, 0.5), 0.2))
	ct.select(1)
	var cyl: MeshInstance3D = ct.make_part("extrude", -0.2)
	ct.cut_from(cyl, block)
	ed.select_part(block)
	ct._refresh_panel()
	var recipe: VBoxContainer = ct._w("recipe")
	check(recipe != null and (ct._w("solid_box") as Control).visible, "the recipe shows for the cut block")
	var spins := recipe.find_children("*", "SpinBox", true, false)
	var roles := recipe.find_children("*", "OptionButton", true, false)
	check(spins.size() == 2 and roles.size() == 1, "two extrusions' heights and one role (%d, %d)" % [spins.size(), roles.size()])
	# the block's own height, inside the cut: 0.4 -> 0.6 (still cut 0.2 deep from its old top: now a hole
	# further down... the pocket stays where its curve is)
	var v0 := Shapes.volume(block.mesh)
	(spins[0] as SpinBox).value = 0.6
	check(absf(Shapes.volume(block.mesh) - (v0 + 0.2)) < 0.01, "the block's height changed inside its recipe (%.4f)" % Shapes.volume(block.mesh))
	# the cutter's depth: 0.2 -> 0.4
	(spins[1] as SpinBox).value = -0.4
	check(absf(Shapes.volume(block.mesh) - (0.6 - PI * 0.04 * 0.4)) < 0.01, "the cut's depth changed (%.4f)" % Shapes.volume(block.mesh))
	# the role: Cut -> Join -> Common
	(roles[0] as OptionButton).select(0)
	(roles[0] as OptionButton).item_selected.emit(0)
	check(str(block.get_meta("curve_solid")["op"]) == "union", "role: Join")
	(roles[0] as OptionButton).item_selected.emit(2)
	check(str(block.get_meta("curve_solid")["op"]) == "intersection" and absf(Shapes.volume(block.mesh) - PI * 0.04 * 0.4) < 0.01, "role: Common - only the shared cylinder (%.4f)" % Shapes.volume(block.mesh))
	(roles[0] as OptionButton).item_selected.emit(1)
	# the block back to 0.4 high; Both ways on the 0.4 cutter: centred on the block's top, half of it inside
	(spins[0] as SpinBox).value = 0.4
	var boths := recipe.find_children("*", "CheckBox", true, false)
	(boths[1] as CheckBox).button_pressed = true
	check(bool(ct.node_at(block.get_meta("curve_solid"), ["b"]).get("both", false)), "Both ways set on the cutter")
	check(absf(Shapes.volume(block.mesh) - (0.4 - PI * 0.04 * 0.2)) < 0.01, "both ways: only half the cut goes into the block (%.4f)" % Shapes.volume(block.mesh))
	# undo each (height, depth, 3 roles, height, both ways), all the way back to the cut as made
	for i in 7:
		ed.undo()
	check(absf(Shapes.volume(block.mesh) - (0.4 - PI * 0.04 * 0.2)) < 0.01, "undo x5: the cut as it was made (%.4f)" % Shapes.volume(block.mesh))
	# separate: the cutter its own part again
	ct.separate_node([])
	check(ed.parts().size() == 2 and str(block.get_meta("curve_solid")["kind"]) == "extrude", "separated: the block plain, the cutter a collection")
	await _done(ed)


func test_curve_box_properties_live() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_circle(Vector3.ZERO, 0.2))
	ct.select(0)
	var part: MeshInstance3D = ct.make_part("extrude", 0.5)
	ct.select(0)
	check((ct._w("cv_box") as Control).visible and (ct._w("cv_radius_row") as Control).visible, "a picked circle: its radius shown")
	check(absf((ct._w("cv_radius") as SpinBox).value - 0.2) < 1e-5, "0.2")
	(ct._w("cv_radius") as SpinBox).value = 0.3
	check(absf(Shapes.volume(part.mesh) - PI * 0.09 * 0.5) < 0.005, "radius 0.3 typed: the cylinder follows (%.4f)" % Shapes.volume(part.mesh))
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(1)
	check((ct._w("cv_corner_row") as Control).visible and not (ct._w("cv_radius_row") as Control).visible, "a rectangle: its corner radius, no circle radius")
	(ct._w("cv_corner") as SpinBox).value = 0.1
	check(is_equal_approx((ct.curves[1]["radii"] as PackedFloat32Array)[2], 0.1), "corners rounded 0.1")
	(ct._w("cv_closed") as CheckBox).button_pressed = false
	check(not ct.curves[1]["closed"], "opened")
	(ct._w("cv_name") as LineEdit).text_submitted.emit("Base")
	check(str(ct.curves[1]["name"]) == "Base", "renamed")
	ed.undo()
	ed.undo()
	ed.undo()
	ed.undo()
	ed.undo()
	check(absf(Shapes.volume(part.mesh) - PI * 0.04 * 0.5) < 0.005, "undo all the way: the cylinder's radius 0.2 again")
	await _done(ed)


func test_roles_for_every_solid_and_curve() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	# one extrusion of two overlapping circles (as the user made): each curve gets a role
	ct.add_curve(_circle(Vector3.ZERO, 0.5))
	ct.add_curve(_circle(Vector3(0.6, 0, 0), 0.4))
	ct.select(0)
	ct.select(1, true)
	var p: MeshInstance3D = ct.make_part("extrude", 0.2)
	ed.select_part(p)
	ct._refresh_panel()
	var recipe: VBoxContainer = ct._w("recipe")
	var obs := recipe.find_children("*", "OptionButton", true, false)
	check(obs.size() == 2, "both circles listed with a role (%d)" % obs.size())
	var role_row: Control = ct._w("role_row")
	check(role_row.visible, "the solid's own role shown")
	# circle 2: Cut - circle 1 with a bite, one clean closed solid
	(obs[1] as OptionButton).item_selected.emit(1)
	var r1 := 0.5
	var r2 := 0.4
	var d := 0.6
	# (the lens of two circles r1, r2, d apart)
	var a1 := acos((d * d + r1 * r1 - r2 * r2) / (2 * d * r1))
	var a2 := acos((d * d + r2 * r2 - r1 * r1) / (2 * d * r2))
	var lens := r1 * r1 * (a1 - sin(2 * a1) / 2) + r2 * r2 * (a2 - sin(2 * a2) / 2)
	var want := (PI * r1 * r1 - lens) * 0.2
	check(Shapes.open_edges(p.mesh) == 0, "closed")
	check(absf(Shapes.volume(p.mesh) - want) < want * 0.02, "circle 1 minus circle 2, extruded (%.4f, want %.4f)" % [Shapes.volume(p.mesh), want])
	# both Add: joined into one outline (no overlap inside)
	(obs[1] as OptionButton).item_selected.emit(0)
	want = (PI * (r1 * r1 + r2 * r2) - lens) * 0.2
	check(absf(Shapes.volume(p.mesh) - want) < want * 0.02, "both added: one joined solid (%.4f, want %.4f)" % [Shapes.volume(p.mesh), want])
	ed.undo()
	ed.undo()
	check(not ct.node_at(p.get_meta("curve_solid"), []).has("roles"), "undo: no roles again")
	# a solid's own role: a small cylinder inside a block - Cut the solid it's in
	ct.add_curve(_rect(2.0, 2.0))
	ct.curves[2]["ctrl"] = PackedVector3Array([Vector3(-1, -0.5, -1), Vector3(1, -0.5, -1), Vector3(1, -0.5, 1), Vector3(-1, -0.5, 1)])
	ct.select(2)
	var block: MeshInstance3D = ct.make_part("extrude", 1.0)
	ed.select_part(p)
	ct.set_solid_role(1)
	check(ed.parts().size() == 1 and str(block.get_meta("curve_solid")["kind"]) == "bool", "Cut the solid it's in: the block cut, live")
	check(str(block.get_meta("curve_solid")["op"]) == "difference", "as a cut")
	await _done(ed)


func test_ghosts_of_cut_solids() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	var block: MeshInstance3D = ct.make_part("extrude", 0.4)
	ct.add_curve(_circle(Vector3(0.5, 0.4, 0.5), 0.2))
	ct.select(1)
	var cyl: MeshInstance3D = ct.make_part("extrude", -0.2)
	ct.cut_from(cyl, block)
	ct.update_ghosts()
	var gs: Array = ct.get_meta("ghost_nodes", [])
	check(gs.size() == 1, "the cutter shows as a ghost (%d)" % gs.size())
	if gs.size() == 1:
		var g: MeshInstance3D = gs[0]
		check(g.get_parent() == ed.view.world and not ed.model.is_ancestor_of(g), "in the view, not the model (never saved)")
		check((g.material_override as StandardMaterial3D).albedo_color.r > 0.9, "red: a cut")
		check(absf(Shapes.volume(g.mesh) - PI * 0.04 * 0.2) < 0.005, "the cutter's shape")
	# the role changed to Join: green
	ed.select_part(block)
	ct.set_node([], "op", "union")
	ct.update_ghosts()
	gs = ct.get_meta("ghost_nodes", [])
	check(gs.size() == 1 and (gs[0].material_override as StandardMaterial3D).albedo_color.g > 0.9, "joined: green")
	# off with the Ghosts box; separated: none
	ct._set_ghosts(false)
	check((ct.get_meta("ghost_nodes", []) as Array).is_empty(), "Ghosts off: none")
	ct._set_ghosts(true)
	ct.separate_node([])
	ct.update_ghosts()
	check((ct.get_meta("ghost_nodes", []) as Array).is_empty(), "separated: no ghost (the cutter's a collection again)")
	await _done(ed)


func test_ghosts_of_cut_curves() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_circle(Vector3.ZERO, 0.5))
	ct.add_curve(_circle(Vector3(0.6, 0, 0), 0.4))
	ct.select(0)
	ct.select(1, true)
	var p: MeshInstance3D = ct.make_part("extrude", 0.2)
	ed.select_part(p)
	ct._curve_role(1, [], str(int(ct.curves[1]["id"])))
	ct.update_ghosts()
	var gs: Array = ct.get_meta("ghost_nodes", [])
	check(gs.size() == 1, "the cut circle shows as a ghost (%d)" % gs.size())
	if gs.size() == 1:
		check(absf(Shapes.volume(gs[0].mesh) - PI * 0.16 * 0.2) < 0.005, "the whole cut circle, extruded as the step is (%.4f)" % Shapes.volume(gs[0].mesh))
	await _done(ed)


func test_cut_curve_own_height() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.add_curve(_circle(Vector3(0.5, 0, 0.5), 0.2))
	ct.select(0)
	ct.select(1, true)
	var p: MeshInstance3D = ct.make_part("extrude", 0.4)
	ed.select_part(p)
	var cid := str(int(ct.curves[1]["id"]))
	ct._curve_role(1, [], cid)
	check(absf(Shapes.volume(p.mesh) - (1.0 - PI * 0.04) * 0.4) < 0.005, "the circle cut right through (the step's height)")
	ct._refresh_panel()
	var spins := (ct._w("recipe") as Node).find_children("*", "SpinBox", true, false)
	check(spins.size() == 3, "the step's height + each edge's own (%d)" % spins.size())
	# the circle's own height: from the top down 0.1 - a pocket: its plane at y 0, so both ways off and
	# height 0.1 cuts the bottom 0.1 only
	ct._curve_value(0.1, [], cid)
	var want := 0.4 - PI * 0.04 * 0.1
	check(absf(Shapes.volume(p.mesh) - want) < 0.005, "own height 0.1: a 0.1 deep pocket (%.4f, want %.4f)" % [Shapes.volume(p.mesh), want])
	check(Shapes.open_edges(p.mesh) == 0, "closed")
	ct.update_ghosts()
	var gs: Array = ct.get_meta("ghost_nodes", [])
	check(gs.size() == 1 and absf(Shapes.volume(gs[0].mesh) - PI * 0.04 * 0.1) < 0.003, "its ghost has its own height")
	# the rectangle's own height too (an added curve): 0.6 - the block taller, the pocket the same
	ct._curve_value(0.6, [], str(int(ct.curves[0]["id"])))
	want = 0.6 - PI * 0.04 * 0.1
	check(absf(Shapes.volume(p.mesh) - want) < 0.006, "the block's own height 0.6 (%.4f, want %.4f)" % [Shapes.volume(p.mesh), want])
	ed.undo()
	ed.undo()
	check(absf(Shapes.volume(p.mesh) - (1.0 - PI * 0.04) * 0.4) < 0.005, "undo: through again")
	await _done(ed)


func test_added_curve_own_height_still_cut() -> void:
	# (the user's case: two overlapping circles, the second cuts; the first given a lower height of its
	# own - it must still be cut)
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_circle(Vector3.ZERO, 0.5))
	ct.add_curve(_circle(Vector3(0.6, 0, 0), 0.4))
	ct.select(0)
	ct.select(1, true)
	var p: MeshInstance3D = ct.make_part("extrude", 0.6)
	ed.select_part(p)
	var a := str(int(ct.curves[0]["id"]))
	var b := str(int(ct.curves[1]["id"]))
	ct._curve_role(1, [], b)
	ct._curve_value(0.3, [], a)
	var r1 := 0.5
	var r2 := 0.4
	var d := 0.6
	var a1 := acos((d * d + r1 * r1 - r2 * r2) / (2 * d * r1))
	var a2 := acos((d * d + r2 * r2 - r1 * r1) / (2 * d * r2))
	var lens := r1 * r1 * (a1 - sin(2 * a1) / 2) + r2 * r2 * (a2 - sin(2 * a2) / 2)
	var want := (PI * r1 * r1 - lens) * 0.3
	check(absf(Shapes.volume(p.mesh) - want) < want * 0.03, "the lower added circle still cut by the other (%.4f, want %.4f)" % [Shapes.volume(p.mesh), want])
	check(Shapes.open_edges(p.mesh) == 0, "closed")
	await _done(ed)
