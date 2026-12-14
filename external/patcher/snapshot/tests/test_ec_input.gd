extends "res://tests/curve_case.gd"
## The ECurves editor's mouse and registry (design.md §4.6, §11): a double-click on selected faces extrudes them (one
## undo step), on an unselected face it only selects, on a vertex or an edge it adds nothing; a right-click opens no
## menu and cancels what runs; the knife's gestures (points clicked, Backspace, Enter cuts - one undo step, Esc stops);
## every action of ec_actions.gd has a key or a place; every tool the old right-click menu
## had is mapped to an action or a place, or listed as removed.

const A := preload("res://scripts/editor/ecurve/ec_actions.gd")
const ECIO := preload("res://scripts/world/ecurve/ec_io.gd")
## The old right-click menu's categories and tools (me_input.gd's MENU_CATS before 2026-12-10).
const OLD_MENU := ["Select", "Object mode", "Edit mesh", "Auto select", "Vertex select", "Edge select", "Face select", "Invert selection",
	"Material island", "Transform", "Move", "Turn", "Scale", "Smart axis move", "Perspective move", "Show the gizmo", "Hide the gizmo",
	"Add", "Line", "Spline", "Circle", "Arc", "Rectangle", "Polygon", "Duplicate", "Extrude & cut", "Extrude", "Push / pull", "Inset",
	"Knife", "Loop cut", "Subdivide", "Unsubdivide", "Fillet", "Offset edge", "Bridge edge", "Connect vertices", "Revolve", "Loft",
	"Sweep", "Pipe", "Fill", "Merge & delete", "Merge", "Auto merge", "Auto join", "Join edges", "Separate vertices", "Dissolve", "Delete",
	"Booleans", "Union", "Difference", "Intersection", "Subtract edges", "Intersect edges", "Shape", "Spherize", "Curve deform", "Flatten",
	"Smooth vertex", "Sharp vertex", "Manual vertex", "Simplify edge", "Reverse edge", "Close / open", "Radial array", "Normals",
	"Flip normals", "Recalculate normals", "Symmetry", "Symmetrize", "Mirror", "Apply the mirror", "Proportional editing", "Falloff",
	"Connected only", "Rig", "T-pose", "Hide weapons", "Show weapons", "Auto-bind", "Bind to bone", "Unbind", "ECurve object from bone",
	"ECurve objects from", "Object", "Rename", "Hide / show", "Make ", "Convert", "Bake", "Remesh", "View", "Frame", "Front view",
	"Side view", "Top view", "Perspective / orthographic", "Show triangles", "Show faces"]
const PLACES := ["keys", "layers", "material tool", "view", "toolbar", "removed"]


static func _popups(root: Node) -> int:
	return root.find_children("*", "PopupPanel", true, false).filter(func(p): return (p as Window).visible).size()


func test_double_click_extrudes_selected_faces() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var n := await _add(ed, "box")
	_edit(ed, n, 2)
	await tree.process_frame
	var fi := _front_face(ed, n)
	var at := _face_at(ed, n, fi)
	var faces0 := ECO.face_count(ECO_of(n))
	# a double-click on a face that wasn't selected: it's selected, nothing else
	var steps0 := _steps(ed)
	_in(ed, _mouse_btn(at, true))
	_in(ed, _mouse_btn(at, false))
	_in(ed, _mouse_btn(at, true, MOUSE_BUTTON_LEFT, true))
	_in(ed, _mouse_btn(at, false))
	check(ct.op.is_empty(), "an unselected face double-clicked: no operation")
	check_eq(ECO.face_count(ECO_of(n)), faces0, "nothing added")
	check_eq(_steps(ed), steps0, "no undo step")
	check(fi in ct.faces_selected(n), "the face selected")
	# now it's selected: a double-click and a drag extrude it - one undo step
	_in(ed, _mouse_btn(at, true))
	_in(ed, _mouse_btn(at, false))
	_in(ed, _mouse_btn(at, true, MOUSE_BUTTON_LEFT, true))
	check(not ct.op.is_empty() and str(ct.op.get("name", "")) == "extrude", "a double-click on the selected face: extrude runs")
	var was := at
	for i in 5:
		var p := at + Vector2(0, -12.0 * (i + 1)) + Vector2(8.0 * (i + 1), 0)
		_in(ed, _motion(p, p - was))
		was = p
	_in(ed, _mouse_btn(was, false))
	check(ct.op.is_empty(), "let go: done")
	check_eq(ECO.face_count(ECO_of(n)), faces0 + 4, "one face extruded: four side quads")
	check_eq(ECO.validate(ECO_of(n)), "", "valid, all quads")
	check_eq(_steps(ed), steps0 + 1, "one undo step")
	ed.undo()
	check_eq(ECO.face_count(ECO_of(n)), faces0, "undo: as before")
	await _done(ed)


func test_double_click_on_vertex_or_edge_adds_nothing() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var n := await _add(ed, "box")
	for kind in [0, 1]:
		_edit(ed, n, kind)
		await tree.process_frame
		var h: Dictionary = {}
		var at := Vector2.ZERO
		var o := ECO_of(n)
		for i in (o["p"] as PackedVector3Array).size():
			at = _pt(ed, n, i)
			h = ct.edit_hit(at, 0)
			if not h.is_empty():
				break
		if kind == 1:
			var k: Vector2i = ECO.edges(o)[0]
			for kk in ECO.edges(o):
				var mid: Vector2 = (_pt(ed, n, kk.x) + _pt(ed, n, kk.y)) * 0.5
				if not ct.edit_hit(mid, 1).is_empty():
					k = kk
					at = mid
					break
		var pts0: int = (ECO_of(n)["p"] as PackedVector3Array).size()
		var steps0 := _steps(ed)
		for twice in 2:
			_in(ed, _mouse_btn(at, true))
			_in(ed, _mouse_btn(at, false))
			_in(ed, _mouse_btn(at, true, MOUSE_BUTTON_LEFT, true))
			_in(ed, _mouse_btn(at, false))
		check(ct.op.is_empty(), "%s double-clicked: no operation" % ["a vertex", "an edge"][kind])
		check_eq((ECO_of(n)["p"] as PackedVector3Array).size(), pts0, "%s double-clicked: no point added or taken" % ["a vertex", "an edge"][kind])
		check_eq(_steps(ed), steps0, "no undo step")
		ct.set_edit_mode(false)
	await _done(ed)


## The right-click icon menu (back 2026-12-10, the user: "bring back the right click icon menu as it was"): a right-click
## without a drag unrolls it - rows of icon tools by kind, today's tools (the registry's); a right-click while something
## runs cancels it and opens nothing.
func test_right_click_menu_and_cancel() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var n := await _add(ed, "box")
	var shown := func() -> PopupPanel:
		var m: Variant = ed.get("_menu")
		return m if m is PopupPanel and is_instance_valid(m) and not (m as Node).is_queued_for_deletion() and not (m as Node).has_meta("closing") else null
	# Object mode: a right-click in empty space - the menu, Add among its rows
	ed.select_part(null)
	_in(ed, _mouse_btn(Vector2(5, 5), true, MOUSE_BUTTON_RIGHT))
	_in(ed, _mouse_btn(Vector2(5, 5), false, MOUSE_BUTTON_RIGHT))
	await tree.process_frame
	var m: PopupPanel = shown.call()
	check(m != null and m.find_child("Cat_Add", true, false) != null and m.find_child("Menu_Add a box", true, false) != null, "Object mode: a right-click unrolls the menu - Add a box in it (%s)" % (str(m.find_children("Menu_*", "", true, false).map(func(x): return str(x.name))) if m else "none"))
	check(m != null and m.find_child("Menu_Knife", true, false) == null and m.find_child("Menu_Convert to mesh", true, false) == null, "no knife, no conversion")
	if m:
		var faces := ECO.face_count(ECO_of(n))
		(m.find_child("Menu_Add a box", true, false) as Button).pressed.emit()
		check(ct.eco_nodes().size() == 2, "its Add a box: a second box")
		check(ECO.face_count(ECO_of(n)) == faces, "the first as it was")
		m.hide()
	# the gizmo's item: lit (a pressed toggle) while the gizmo is shown, plain when it isn't
	for on in [true, false]:
		if bool(ed.gizmo_on) != on:
			ed.toggle_gizmo()
		await tree.process_frame
		_in(ed, _mouse_btn(Vector2(5, 5), true, MOUSE_BUTTON_RIGHT))
		_in(ed, _mouse_btn(Vector2(5, 5), false, MOUSE_BUTTON_RIGHT))
		await tree.process_frame
		var gm: PopupPanel = shown.call()
		var gb: Button = null
		if gm:
			for b in gm.find_children("Menu_*", "Button", true, false):
				if str(b.name).contains("gizmo"):
					gb = b
		check(gb != null and gb.button_pressed == on, "gizmo %s: its menu button %s (%s)" % ["on" if on else "off", "lit" if on else "plain", gb.name if gb else "none"])
		if gm:
			gm.hide()
		await tree.process_frame
	# Object mode: a move cancelled by a right-click - no menu
	ed.select_part(n)
	var x0: Transform3D = n.global_transform
	ed._mouse = ed.view.project(n.global_position)
	ed.begin_transform("G")
	ed._mouse += Vector2(60, 0)
	ed._xf_update()
	check(not n.global_transform.is_equal_approx(x0), "moving")
	var was: Variant = ed.get("_menu")
	_in(ed, _mouse_btn(ed._mouse, true, MOUSE_BUTTON_RIGHT))
	_in(ed, _mouse_btn(ed._mouse, false, MOUSE_BUTTON_RIGHT))
	check(ed.xf.is_empty() and n.global_transform.is_equal_approx(x0), "a right-click: the move cancelled")
	check(ed.get("_menu") == was, "and no menu")
	# Edit mode: a right-click opens the menu of the registry's edit tools
	_edit(ed, n, 2)
	ct.edit_select_all(true)
	_in(ed, _mouse_btn(Vector2(5, 5), true, MOUSE_BUTTON_RIGHT))
	_in(ed, _mouse_btn(Vector2(5, 5), false, MOUSE_BUTTON_RIGHT))
	await tree.process_frame
	m = shown.call()
	check(m != null and m.find_child("Menu_Extrude", true, false) != null and m.find_child("Menu_Inset", true, false) != null and m.find_child("Menu_Add a box", true, false) == null, "Edit mode, faces selected: their tools (extrude, inset...), no adding")
	if m:
		m.hide()
	# Edit mode: a move cancelled by a right-click; no menu
	var o0 := ECO_of(n)
	ct.begin_xf("G", Vector3.ZERO, Vector2(500, 350))
	ed._mouse = Vector2(560, 330)
	ct._op_motion(ed._mouse, false)
	check(ECO_of(n)["p"] != o0["p"], "Edit mode: the points moving")
	was = ed.get("_menu")
	_in(ed, _mouse_btn(ed._mouse, true, MOUSE_BUTTON_RIGHT))
	_in(ed, _mouse_btn(ed._mouse, false, MOUSE_BUTTON_RIGHT))
	check(ct.op.is_empty() and ECO_of(n)["p"] == o0["p"], "a right-click: cancelled, the cage as it was")
	check(ed.get("_menu") == was, "and no menu")
	await _done(ed)


func test_every_action_has_a_key_or_a_place() -> void:
	var keys := {}
	for a in Keybinds.ACTIONS:
		keys[str(a[0])] = true
	var ids := {}
	for e in A.entries():
		var id := str(e[A.ID])
		check(not ids.has(id), "%s: once" % id)
		ids[id] = true
		var k := str(e[A.KEY])
		check((k != "" and keys.has(k)) or not (e[A.PLACES] as Array).is_empty(), "%s: a key or a place (%s, %s)" % [id, k, e[A.PLACES]])
		if k != "":
			check(keys.has(k), "%s: its key %s is a Keybinds action" % [id, k])
		check(EditorIcons.get_icon(str(e[A.ICON])) != null, "%s: its icon %s" % [id, e[A.ICON]])
		check(str(e[A.MODE]) in ["", "object", "edit"], "%s: its mode" % id)
	check(not A.for_place("toolbar", "edit").is_empty() and not A.for_place("toolbar", "object").is_empty(), "the toolbar has tools in both modes")


func test_every_old_menu_tool_mapped_or_removed() -> void:
	var keys := {}
	for a in Keybinds.ACTIONS:
		keys[str(a[0])] = true
	for name in OLD_MENU:
		check(A.FORMER.has(name), "\"%s\" is accounted for" % name)
		var to := str(A.FORMER.get(name, ""))
		check(to in PLACES or not A.find(to).is_empty() or keys.has(to), "\"%s\" -> %s: an action, a key or a place" % [name, to])


## The toolbar's ECurves buttons follow the mode and the selection: Object mode - the primitives; Edit mode - the tools,
## Extrude enabled only with faces selected. Pressing one runs it (an undo step).
func test_toolbar_from_the_registry() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	# (by default the bar holds none of the right-click menu's tools - "bar_no_menu_twins"; with it off, the registry's
	# buttons go straight in the tools' row, which this checks)
	var twins: bool = Engine.get_meta("bar_no_menu_twins", true)
	Engine.set_meta("bar_no_menu_twins", false)
	ct._refresh_panel()
	var row: Node = ed._toolbar   # (the registry's buttons straight in the tools' row - each wraps on its own)
	check(row.find_child("Act_ec_add_box", true, false) != null, "Object mode: Add a box on the toolbar")
	var steps0 := _steps(ed)
	(row.find_child("Act_ec_add_box", true, false) as Button).pressed.emit()
	var n: MeshInstance3D = ed.part
	check(ct.is_eco(n) and _steps(ed) == steps0 + 1, "pressed: an ECurve object added, one undo step")
	_edit(ed, n, 2)
	ct.clear_sel()
	ct._refresh_panel()
	var ex: Button = row.find_child("Act_ec_extrude", true, false)
	check(ex != null and ex.disabled, "Edit mode, no faces selected: Extrude there, disabled")
	ct.edit_select_all(true)
	ct._refresh_panel()
	check(ex != null and is_instance_valid(ex) and not ex.disabled, "faces selected: enabled")
	check(row.find_child("Act_ec_add_box", true, false) == null, "Edit mode: no Add a box")
	Engine.set_meta("bar_no_menu_twins", twins)
	await _done(ed)


## The knife (K - in any select mode): clicks place points (snapped onto edges' middles), Backspace takes one back, Enter
## cuts - Blender's way since 2026-12-14: the face crossed made 2, the 2 beside it 5-gons, one undo step - and ends it;
## Esc stops it with nothing cut.
func test_knife_gestures() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var n := await _add(ed, "box")
	_edit(ed, n, 0)
	await tree.process_frame
	var fi := _front_face(ed, n)
	var o := ECO_of(n)
	var f: PackedInt32Array = o["f"]
	var p: PackedVector3Array = o["p"]
	var mids: Array = []
	for s in [0, 2]:
		mids.append(ed.view.project(n.global_transform * ((p[f[fi * 4 + s]] + p[f[fi * 4 + (s + 1) % 4]]) * 0.5)))
	var faces0 := ECO.face_count(o)
	var steps0 := _steps(ed)
	check(A.run("ec_knife", ct) and ct.has_meta("knife"), "the knife on (vertex select)")
	for at: Vector2 in [mids[0], mids[1]]:
		_in(ed, _mouse_btn(at, true))
		_in(ed, _mouse_btn(at, false))
	check_eq((ct.get_meta("knife")["clicks"] as Array).size(), 2, "two points placed")
	check_eq(str(ct.get_meta("knife")["clicks"][0]["kind"]), "mid", "snapped onto the edge's middle")
	_key(ct, KEY_BACKSPACE)
	check_eq((ct.get_meta("knife")["clicks"] as Array).size(), 1, "Backspace: one taken back")
	_in(ed, _mouse_btn(mids[1], true))
	_in(ed, _mouse_btn(mids[1], false))
	_key(ct, KEY_ENTER)
	check(not ct.has_meta("knife"), "Enter: cut, the knife ends")
	var o2 := ECO_of(n)
	check_eq(ECO.validate(o2), "", "valid")
	check_eq([ECO.face_count(o2), ECO.ngon_count(o2)], [faces0 - 1, 2], "the face cut across into 2, the 2 beside it 5-gons - nothing round its ring")
	check(ECO.is_closed(o2), "still closed")
	check_eq(_steps(ed), steps0 + 1, "one undo step")
	ed.undo()
	check_eq([ECO.face_count(ECO_of(n)), ECO.ngon_count(ECO_of(n))], [faces0, 0], "undo: as before")
	A.run("ec_knife", ct)
	_in(ed, _mouse_btn(mids[0], true))
	_key(ct, KEY_ESCAPE)
	check(not ct.has_meta("knife") and ECO.face_count(ECO_of(n)) == faces0, "Esc: stopped, nothing cut")
	await _done(ed)


## The viewport's screenshot (TODO 13): the View row has it (Ctrl+F12 too); a shot is a new PNG in user://screenshots,
## never over an older one (headless there's no picture: nothing saved, no error).
func test_view_screenshot() -> void:
	var ed := await _editor()
	await _add(ed, "box")
	ed.select_part(null)
	_in(ed, _mouse_btn(Vector2(5, 5), true, MOUSE_BUTTON_RIGHT))
	_in(ed, _mouse_btn(Vector2(5, 5), false, MOUSE_BUTTON_RIGHT))
	await tree.process_frame
	var m: Variant = ed.get("_menu")
	var b: Button = (m as Node).find_child("Menu_Screenshot of the view", true, false) if m is PopupPanel else null
	check(b != null, "the View row has Screenshot of the view")
	check(Keybinds.keys_text("ec_screenshot") != "", "it has a key")
	var VS: GDScript = load("res://scripts/editor/mesh/view_shot.gd")
	var before := DirAccess.get_files_at(VS.DIR).size() if DirAccess.dir_exists_absolute(VS.DIR) else 0
	var path: String = VS.take(ed)
	if VS.grab(ed) != null:
		check(path.begins_with(VS.DIR) and FileAccess.file_exists(path), "a shot saved (%s)" % path)
		check(VS.next_path() != path, "the next shot gets a new name")
		var img := Image.load_from_file(path)
		check(img != null and img.get_width() > 0, "a picture in it")
	else:
		check_eq(path, "", "no picture to take: nothing saved")
		check_eq(DirAccess.get_files_at(VS.DIR).size() if DirAccess.dir_exists_absolute(VS.DIR) else 0, before, "no file")
	if m is PopupPanel:
		(m as PopupPanel).hide()
	await _done(ed)


## Annotations (TODO 14): Annotate on, a left-drag draws a stroke (one undo step) lying in the view, drawn in the view's
## world; a right-drag over it erases it (one step); undo brings it back; the strokes are saved with the model.
func test_annotate_draws_erases_saves() -> void:
	var ed := await _editor()
	await _add(ed, "box")
	ed.select_part(null)
	var AN: GDScript = load("res://scripts/editor/mesh/annotate.gd")
	AN.set_on(ed, true)
	check(AN.is_on(ed), "Annotate on")
	var steps0 := _steps(ed)
	var a := Vector2(200, 200)
	_in(ed, _mouse_btn(a, true))
	var was := a
	for i in 12:
		var p := a + Vector2(10.0 * (i + 1), 4.0 * sin(i))
		_in(ed, _motion(p, p - was))
		was = p
	_in(ed, _mouse_btn(was, false))
	var list: Array = AN.strokes(ed)
	check_eq(list.size(), 1, "one stroke drawn")
	check(list.size() == 1 and (list[0]["pts"] as PackedVector3Array).size() >= 10, "its points (%d)" % ((list[0]["pts"] as PackedVector3Array).size() if list.size() == 1 else 0))
	check_eq(_steps(ed), steps0 + 1, "one undo step")
	check(ed.curve_tools.op.is_empty() and ed.xf.is_empty() and ed.get("_drag") == "", "the drag drew - no move, no orbit")
	AN.update(ed)
	var mi := ed.view.sv.get_node_or_null("Annotations") as MeshInstance3D
	check(mi != null and mi.mesh != null and mi.mesh.get_surface_count() == 1, "drawn in the view")
	if list.size() == 1:
		var q: Vector2 = ed.view.project((list[0]["pts"] as PackedVector3Array)[5])
		check(q.distance_to(a + Vector2(60, 0)) < 12.0, "where the mouse drew it (%s)" % q)
	# the model's record has it: saved and read back
	var ecm: Dictionary = load("res://scripts/editor/morpheas/morpheas_ecm.gd").to_ecm(load("res://scripts/editor/morpheas/morpheas_ecm.gd").root_of(ed))
	var back := ECIO.model_of_json(JSON.parse_string(JSON.stringify(ECIO.model_to_json(ecm))))
	check((back.get("notes", []) as Array).size() == 1 and (back["notes"][0]["pts"] as PackedVector3Array).size() == (list[0]["pts"] as PackedVector3Array).size(), "saved with the model and read back")
	# a right-drag across it erases it - one step; undo: back
	_in(ed, _mouse_btn(a + Vector2(60, -30), true, MOUSE_BUTTON_RIGHT))
	_in(ed, _motion(a + Vector2(60, 30), Vector2(0, 60), MOUSE_BUTTON_MASK_RIGHT))
	_in(ed, _mouse_btn(a + Vector2(60, 30), false, MOUSE_BUTTON_RIGHT))
	check_eq((AN.strokes(ed) as Array).size(), 0, "a right-drag across it: erased")
	check_eq(_steps(ed), steps0 + 2, "one undo step")
	check(ed.get("_menu") == null or not (ed.get("_menu") as Window).visible, "and no menu")
	ed.undo()
	check_eq((AN.strokes(ed) as Array).size(), 1, "undo: the stroke back")
	AN.set_on(ed, false)
	AN.clear(ed)
	check_eq((AN.strokes(ed) as Array).size(), 0, "cleared")
	AN.update(ed)
	await tree.process_frame
	check(ed.view.sv.get_node_or_null("Annotations") == null or ed.view.sv.get_node("Annotations").is_queued_for_deletion(), "nothing drawn")
	await _done(ed)
