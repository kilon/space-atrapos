extends TestCase
## The solids' modifier stacks (MeshMods; Morpheas's Modifiers tab - ModifiersPanel): Boolean (Intersect, Union,
## Difference with another solid - its operand, hidden), Mirror; worked out live (a worker) on top of the solid's own
## mesh, which stays as it is; undo; Apply; saved (the result in the model, the stack, the solid's own mesh and the
## hidden operands beside it) and opened again as they were.

const ECurvesAt := preload("res://tests/ecurves_at.gd")   # (ECurves: Morpheas's modelling)
const MeshIO := preload("res://scripts/editor/mesh/mesh_io.gd")


func _editor() -> Control:
	var ed: Control = ECurvesAt.open(tree)
	await tree.process_frame
	return ed


func _done(ed: Control) -> void:
	ed.queue_free()
	await tree.process_frame


func _vol(m: Mesh) -> float:
	return load("res://scripts/editor/mesh/shapes.gd").volume(m)


## Two boxes a metre across, half overlapping: a Boolean modifier on A with B its operand - union 1.5 m3,
## difference and intersection 0.5 - while A's own mesh stays the box; B hidden; undo, redo.
func test_boolean_modifier() -> void:
	var ed := await _editor()
	var results := {"union": 1.5, "difference": 0.5, "intersection": 0.5}
	for op in results:
		var a: MeshInstance3D = ed.add_primitive("box")
		var b: MeshInstance3D = ed.add_primitive("box")
		b.position = Vector3(0.5, 0, 0)
		ed.select_part(b)
		ed.select_part(a, true)   # (the operand first, then the solid it works on: that one last - active)
		var n0: int = ed.parts().size()
		check(ed.boolean(op, null, null, true), op + ": a Boolean modifier added")
		var st: Array = MeshMods.stack_of(a)
		check(st.size() == 1 and st[0]["type"] == "boolean" and st[0]["op"] == op and st[0]["object"] == str(b.name), op + ": on A's stack, B its operand")
		check(absf(_vol(a.mesh) - 1.0) < 1e-3, op + ": A's own mesh is still the box")
		var r: Mesh = ed.mods.result_of(a)
		check(absf(_vol(r) - results[op]) < 1e-3, "%s: the result %.3f m3 (%.3f)" % [op, _vol(r), results[op]])
		check(not b.visible and ed.parts().size() == n0, op + ": B kept, hidden")
		check(ed.mods._shown.has(a) and a.layers == 0, op + ": the result drawn in A's place")
		ed.undo()
		check(MeshMods.stack_of(a).is_empty() and b.visible, op + " undone: no modifier, B shown")
		ed.redo()
		check(MeshMods.stack_of(a).size() == 1 and not b.visible, op + " redone")
		ed.mods.remove(a, 0)
		check(MeshMods.stack_of(a).is_empty() and b.visible, op + ": the modifier deleted - B shown again")
		await tree.process_frame
		check(not ed.mods._shown.has(a) and a.layers != 0, op + ": A drawn as itself again")
		for p in [a, b]:
			ed.select_part(p)
			ed.delete_part()
	await _done(ed)


## Live: the operand moved, the result follows (worked out on a worker); a modifier turned off is skipped; the
## operation switched; an open operand (a plane) can't - said in its card, the rest of the stack still worked out.
func test_live() -> void:
	var ed := await _editor()
	var a: MeshInstance3D = ed.add_primitive("box")
	var b: MeshInstance3D = ed.add_primitive("box")
	b.position = Vector3(0.5, 0, 0)
	ed.boolean("difference", a, b)
	var done := func() -> bool:
		return str(ed.mods._results.get(a, {}).get("sig", "")) == ed.mods._sig(a)
	for i in patience(300):
		if done.call():
			break
		await tree.process_frame
	check(done.call(), "worked out on a worker")
	check(absf(_vol(ed.mods._results[a]["mesh"]) - 0.5) < 1e-3, "difference: 0.5 m3")
	b.position = Vector3(0.75, 0, 0)
	await tree.process_frame
	for i in patience(300):
		if done.call():
			break
		await tree.process_frame
	check(absf(_vol(ed.mods._results[a]["mesh"]) - 0.75) < 1e-3, "B moved: the result follows (%.3f)" % _vol(ed.mods._results[a]["mesh"]))
	ed.mods.set_field(a, 0, "op", "intersection")
	check(absf(_vol(ed.mods.result_of(a)) - 0.25) < 1e-3, "switched to Intersect: 0.25 m3")
	ed.mods.set_field(a, 0, "on", false)
	check(absf(_vol(ed.mods.result_of(a)) - 1.0) < 1e-3, "turned off: skipped")
	ed.undo()
	ed.undo()
	check(str(MeshMods.stack_of(a)[0]["op"]) == "difference", "undone: Difference again")
	var pl: MeshInstance3D = ed.add_primitive("plane")
	ed.mods.add(a, "boolean", {"op": "union", "object": str(pl.name)})
	ed.mods.refresh_now(a)
	check(ed.mods.error_of(a, 1) == "", "a plane (an open sheet): taken, thickened a hair (%s)" % ed.mods.error_of(a, 1))
	var v2 := _vol(ed.mods.result_of(a))
	check(v2 > 0.75 - 1e-3 and v2 < 0.76, "the rest of the stack still worked out, the sheet a thin plate (%.4f)" % v2)
	await _done(ed)


## The stack: a Mirror and a Boolean, moved, duplicated, its operand renamed (the reference follows), applied
## (A's own mesh becomes the result; a mesh object from then on), undone.
func test_stack() -> void:
	var ed := await _editor()
	var a: MeshInstance3D = ed.add_primitive("box")
	ed.enter_edit(true)
	ed.select_all(true)
	ed.move_selection(Vector3(0.5, 0, 0))   # (its own mesh from x 0 to 1: the mirror makes it -1 to 1)
	ed.toggle_edit()
	var b: MeshInstance3D = ed.add_primitive("box")
	b.position = Vector3(1.0, 0, 0)
	b.scale = Vector3(0.5, 2, 2)
	check_eq(ed.mods.add(a, "mirror"), 0, "a Mirror added")
	check(a.has_meta("mesh_mirror"), "its mirror is what edit mode clips by")
	check_eq((ed._ghosts.get(a, []) as Array).size(), 1, "a mirror alone: drawn as its mirrored copy")
	ed.mods.add(a, "boolean", {"op": "difference", "object": str(b.name)})
	check(not ed._ghosts.has(a), "with a boolean: the whole result drawn in its place (no copies)")
	ed.mods.refresh_now(a)
	var both := _vol(ed.mods.result_of(a))
	ed.mods.move(a, 1, -1)
	check_eq(str(MeshMods.stack_of(a)[0]["type"]), "boolean", "moved up: the boolean first")
	var other := _vol(ed.mods.result_of(a))
	check(absf(both - other) > 1e-3, "the order matters (%.3f / %.3f)" % [both, other])
	ed.undo()
	ed.mods.duplicate_mod(a, 0)
	check_eq(MeshMods.stack_of(a).size(), 3, "duplicated")
	ed.undo()
	ed.select_part(b)
	ed.rename_part("Cutter")
	check_eq(str(MeshMods.stack_of(a)[1]["object"]), "Cutter", "the operand renamed: the stack follows")
	ed.undo()
	check_eq(str(MeshMods.stack_of(a)[1]["object"]), str(b.name), "rename undone: back")
	var before: Mesh = a.mesh
	ed.mods.apply(a, 0)
	check(MeshMods.stack_of(a).size() == 1 and absf(_vol(a.mesh) - 2.0) < 1e-3, "the mirror applied: its mesh both halves, the boolean left")
	ed.undo()
	check(a.mesh == before and MeshMods.stack_of(a).size() == 2, "apply undone")
	await _done(ed)


## Saved: the model holds the result (what the game draws), not the hidden operand; opened again, the stack, the
## solid's own mesh and the operand (hidden) are back.
func test_saved() -> void:
	var ed := await _editor()
	var a: MeshInstance3D = ed.add_primitive("box")
	var b: MeshInstance3D = ed.add_primitive("box")
	b.position = Vector3(0.5, 0, 0)
	ed.boolean("difference", a, b, true)
	var id: String = Mods.create("t_modifiers")
	EditTarget.mod_id = id
	var path := "res://art/test_modifiers/boxes.glb"
	check_eq(ed.write_to(path), OK, "saved")
	check(absf(_vol(a.mesh) - 1.0) < 1e-3 and b.get_parent() != null, "after saving: as it was")
	var n: Node3D = MeshIO.read(EditTarget.read_path(path))
	var ms := n.find_children("*", "MeshInstance3D", true, false)
	check_eq(ms.size(), 1, "the game's file: one solid (the hidden operand kept beside it)")
	if ms.size() == 1:
		check(absf(_vol((ms[0] as MeshInstance3D).mesh) - 0.5) < 1e-3, "drawn as the result: 0.5 m3")
	n.free()
	check(FileAccess.file_exists(EditTarget.read_path(path) + MeshMods.SIDE), "beside it: " + MeshMods.SIDE)
	check(ed.open_now(path), "opened again")
	var a2: MeshInstance3D = null
	var b2: MeshInstance3D = null
	for p in ed.parts():
		if str(p.name) == str(a.name):
			a2 = p
		elif str(p.name) == str(b.name):
			b2 = p
	check(a2 != null and b2 != null, "both solids back")
	if a2 and b2:
		check(MeshMods.stack_of(a2).size() == 1 and str(MeshMods.stack_of(a2)[0]["object"]) == str(b2.name), "the stack back")
		check(absf(_vol(a2.mesh) - 1.0) < 1e-3, "the solid's own mesh back (the box)")
		check(not b2.visible, "the operand back, hidden")
		check(absf(_vol(ed.mods.result_of(a2)) - 0.5) < 1e-3, "worked out again: 0.5 m3")
	EditTarget.mod_id = ""
	Mods.remove(id)
	await _done(ed)


## The Modifiers tab (Morpheas's tools): the selected solid's cards - Add Modifier, a card for each, the Boolean's
## operation buttons and operand list, the eyedropper (the next solid clicked is the operand).
func test_panel() -> void:
	var ed := await _editor()
	var m: Node = ed.host
	var tabs := m.find_child("ToolTabs", true, false) as TabContainer
	check(tabs != null and ["Modelling", "Modifiers", "Materials", "Properties"].all(func(n): return tabs.get_node_or_null(n) != null), "the tool tabs (Modelling, Modifiers, Materials, Properties...)")
	var mods_tab := tabs.get_node_or_null("Modifiers")
	check(mods_tab != null and mods_tab.find_child("ModifierStack", true, false) != null and mods_tab.find_child("Steps", true, false) != null,
		"the Modifiers tab: the stack, the recipe steps under it")
	check(tabs.get_node_or_null("Steps") == null, "no Steps tab of its own")
	tabs.current_tab = mods_tab.get_index()
	var panel: ModifiersPanel = mods_tab.find_child("ModifierStack", true, false)
	var a: MeshInstance3D = ed.add_primitive("box")
	var b: MeshInstance3D = ed.add_primitive("box")
	b.position = Vector3(0.5, 0, 0)
	ed.select_part(a)
	panel._refresh()
	check(panel._empty.visible, "no modifiers yet: said")
	(panel._add.get_popup() as PopupMenu).id_pressed.emit(0)   # (Add Modifier > Boolean)
	panel._refresh()
	var cards := panel.find_child("ModCards", true, false)
	check_eq(cards.get_child_count(), 1, "a card")
	var card := cards.get_child(0)
	var ops := card.find_child("Operation", true, false)
	check(ops != null and ops.get_child_count() == 3, "Intersect | Union | Difference")
	var ob := card.find_child("Operand", true, false) as OptionButton
	check(ob != null and ob.item_count == ed.parts().size(), "the operand list: (none) and the other solids")
	(card.find_child("Eyedropper", true, false) as Button).pressed.emit()
	check(ed.mods.picking.get("part") == a, "the eyedropper on")
	ed.select_part(b)   # (as a click in the view does)
	await tree.process_frame
	check(str(MeshMods.stack_of(a)[0]["object"]) == str(b.name) and ed.part == a and not b.visible, "the solid clicked: the operand (hidden); A selected again")
	panel._refresh()
	ops = cards.get_child(0).find_child("Operation", true, false)   # (the cards made again: the operand changed its eye)
	(ops.get_child(1) as Button).pressed.emit()   # (Union)
	check_eq(str(MeshMods.stack_of(a)[0]["op"]), "union", "Union picked")
	(panel._add.get_popup() as PopupMenu).id_pressed.emit(1)   # (Add Modifier > Mirror)
	panel._refresh()
	check_eq(cards.get_child_count(), 2, "a Mirror's card too")
	check(cards.get_child(1).find_child("Axes", true, false) != null, "its axes")
	panel._more(2, a, 1)   # (its menu: Delete)
	panel._refresh()
	check_eq(cards.get_child_count(), 1, "deleted")
	await _done(ed)


## A card's eye switches its modifier off and on again (each click from the stack as it is now); folding or renaming
## a card works nothing out again; a duplicate gets a name of its own; a switched-off modifier isn't applied.
func test_card_details() -> void:
	var ed := await _editor()
	var m: Node = ed.host
	var tabs := m.find_child("ToolTabs", true, false) as TabContainer
	var mods_tab := tabs.get_node_or_null("Modifiers")
	tabs.current_tab = mods_tab.get_index()
	var panel: ModifiersPanel = mods_tab.find_child("ModifierStack", true, false)
	var a: MeshInstance3D = ed.add_primitive("box")
	var b: MeshInstance3D = ed.add_primitive("box")
	b.position = Vector3(0.5, 0, 0)
	ed.select_part(b)
	ed.select_part(a, true)
	check(ed.boolean("difference", null, null, true), "a Boolean modifier")
	panel._refresh()
	var cards := panel.find_child("ModCards", true, false)
	for want in [false, true, false]:
		(cards.get_child(0).find_child("Show", true, false) as Button).pressed.emit()
		panel._refresh()
		check_eq(bool(MeshMods.stack_of(a)[0].get("on", true)), want, "the eye: on = %s" % want)
	(cards.get_child(0).find_child("Show", true, false) as Button).pressed.emit()
	panel._refresh()
	var sig: String = ed.mods._sig(a)
	ed.mods.set_open(a, 0, false)
	ed.mods.set_field(a, 0, "name", "Cut")
	check_eq(ed.mods._sig(a), sig, "folded and renamed: the same inputs")
	ed.mods.duplicate_mod(a, 0)
	ed.mods.duplicate_mod(a, 0)
	var names := MeshMods.stack_of(a).map(func(x): return str(x["name"]))
	check_eq(names, ["Cut", "Cut.002", "Cut.001"], "duplicates named apart")
	ed.mods.set_field(a, 1, "on", false)
	var before: Mesh = a.mesh
	ed.mods.apply(a, 1)
	check(a.mesh == before and MeshMods.stack_of(a).size() == 3, "a switched-off modifier not applied")
	await _done(ed)


## A solid made of pieces, some open (as a generated hull is: a closed body, an open fin far off, coloured): the
## operand cuts the body (each piece made solid on its own), the fin is kept exactly as it was, the cut part keeps its
## colours; errors name the solids.
func test_open_pieces() -> void:
	var ed := await _editor()
	var body := BoxMesh.new().get_mesh_arrays()
	var n: int = (body[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var cols := PackedColorArray()
	cols.resize(n)
	cols.fill(Color(0.25, 0.5, 0.75))
	body[Mesh.ARRAY_COLOR] = cols
	body[Mesh.ARRAY_TANGENT] = null
	var fin := PackedVector3Array([Vector3(3, 0, 0), Vector3(4, 0, 0), Vector3(4, 1, 0), Vector3(3, 0, 0), Vector3(4, 1, 0), Vector3(3, 1, 0)])
	var bv: PackedVector3Array = body[Mesh.ARRAY_VERTEX]
	var bi: PackedInt32Array = body[Mesh.ARRAY_INDEX]
	var bn: PackedVector3Array = body[Mesh.ARRAY_NORMAL]
	var buv: PackedVector2Array = body[Mesh.ARRAY_TEX_UV]
	for k in fin.size():
		bi.append(bv.size())
		bv.append(fin[k])
		bn.append(Vector3(0, 0, 1))
		buv.append(Vector2.ZERO)
		cols.append(Color(1, 0, 0))
	body[Mesh.ARRAY_VERTEX] = bv
	body[Mesh.ARRAY_INDEX] = bi
	body[Mesh.ARRAY_NORMAL] = bn
	body[Mesh.ARRAY_TEX_UV] = buv
	body[Mesh.ARRAY_COLOR] = cols
	var hull := ArrayMesh.new()
	hull.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, body)
	var a: MeshInstance3D = ed.add_primitive("box")
	a.mesh = hull
	a.name = "Hull"
	var b: MeshInstance3D = ed.add_primitive("sphere")
	b.position = Vector3(0.5, 0.5, 0.5)
	check(ed.boolean("difference", a, b, true), "a Boolean modifier on the pieced hull")
	check_eq(ed.mods.error_of(a, 0), "", "taken: no error")
	var r: Mesh = ed.mods.result_of(a)
	var faces := r.get_faces()
	var fin_tris := 0
	for k in range(0, faces.size(), 3):
		if faces[k].x >= 3.0 - 1e-4 and faces[k + 1].x >= 3.0 - 1e-4 and faces[k + 2].x >= 3.0 - 1e-4:
			fin_tris += 1
	check_eq(fin_tris, 2, "the fin kept as it was (not thickened: the sphere doesn't reach it)")
	var cut_vol := _vol(r)
	check(cut_vol < 1.0 - 0.05 and cut_vol > 0.5, "a bite out of the body (%.3f m3)" % cut_vol)
	var painted := true
	for sf in r.get_surface_count():
		var arr := r.surface_get_arrays(sf)
		if arr[Mesh.ARRAY_COLOR] == null:
			painted = false
	check(painted, "every surface keeps colours (the cut one painted from the body's)")
	var MB: GDScript = load("res://scripts/editor/mesh/mesh_bool.gd")
	var bad: Dictionary = MB.run(null, BoxMesh.new(), Transform3D(), "difference", [], ["Hull", "Sphere"])
	check(str(bad["error"]).begins_with("Hull "), "errors name the solid (%s)" % bad["error"])
	await _done(ed)


## The faces made only so the solver has a solid - an open box's cap, a sheet's back and rims - aren't in the result:
## no new faces (painted with whatever is nearest) where the part was open; with paint or without.
func test_no_solver_faces_left() -> void:
	var MB: GDScript = load("res://scripts/editor/mesh/mesh_bool.gd")
	var sphere := SphereMesh.new()
	sphere.radius = 0.3
	sphere.height = 0.6
	for painted in [true, false]:
		var arr := BoxMesh.new().get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var keep := PackedInt32Array()   # (the top's two triangles left out: open there)
		for k in range(0, idx.size(), 3):
			if not (v[idx[k]].y > 0.49 and v[idx[k + 1]].y > 0.49 and v[idx[k + 2]].y > 0.49):
				keep.append_array([idx[k], idx[k + 1], idx[k + 2]])
		arr[Mesh.ARRAY_INDEX] = keep
		arr[Mesh.ARRAY_TANGENT] = null
		if painted:
			var cols := PackedColorArray()
			cols.resize(v.size())
			cols.fill(Color(1.0 / 16.0, 0, 0))
			arr[Mesh.ARRAY_COLOR] = cols
		var box := ArrayMesh.new()
		box.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		check_eq(str(MB.pieces(box, "Box")["pieces"][0]["how"]), "capped", "the open box capped for the solver")
		var r: Dictionary = MB.run(box, sphere, Transform3D(Basis(), Vector3(0.5, 0.5, 0.0)), "difference", [], ["Box", "Sphere"])
		check_eq(str(r["error"]), "", "cut")
		var faces: PackedVector3Array = (r["meshes"][0] as Mesh).get_faces()
		var on_top := 0
		for k in range(0, faces.size(), 3):
			if faces[k].y > 0.4999 and faces[k + 1].y > 0.4999 and faces[k + 2].y > 0.4999:
				on_top += 1
		check_eq(on_top, 0, "no face where the box was open (painted %s)" % painted)
		check(faces.size() > 0, "the rest kept")
	# a sheet: thickened for the solver, its back and rims not kept
	var sheet := PlaneMesh.new().get_mesh_arrays()
	sheet[Mesh.ARRAY_TANGENT] = null
	var cols := PackedColorArray()
	cols.resize((sheet[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	cols.fill(Color(0, 0, 0))
	sheet[Mesh.ARRAY_COLOR] = cols
	var sm := ArrayMesh.new()
	sm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sheet)
	var rs: Dictionary = MB.run(sm, sphere, Transform3D(Basis(), Vector3(0.5, 0.0, 0.0)), "difference", [], ["Sheet", "Sphere"])
	check_eq(str(rs["error"]), "", "the sheet cut")
	var sf: PackedVector3Array = (rs["meshes"][0] as Mesh).get_faces()
	var off := 0
	for k in range(0, sf.size(), 3):
		var fn := (sf[k + 2] - sf[k]).cross(sf[k + 1] - sf[k])
		if absf(sf[k].y) > 1e-4 or absf(sf[k + 1].y) > 1e-4 or absf(sf[k + 2].y) > 1e-4 or fn.normalized().y < 0.99:
			off += 1
	check_eq(off, 0, "only the sheet's own side left (its back and rims dropped), %d triangles" % (sf.size() / 3))


## Parts the cutter doesn't reach come out exactly as they were: a curved decal sheet floating 2 cm over a wing (its
## bounds overlapping the cutter's) isn't sent to the solver - which had capped it along its own outline into a pillow
## crossing itself and dropped a triangle of it, the wing showing through. And what does meet goes: a box set on a box
## (faces touching), a cutter wholly inside.
func test_untouched_parts_kept() -> void:
	var MB: GDScript = load("res://scripts/editor/mesh/mesh_bool.gd")
	var SH: GDScript = load("res://scripts/editor/mesh/shapes.gd")
	var wing := BoxMesh.new()
	wing.size = Vector3(6, 0.4, 3)
	var arr := wing.get_mesh_arrays()
	arr[Mesh.ARRAY_TANGENT] = null
	var cols := PackedColorArray()
	cols.resize((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	cols.fill(Color(0, 0, 0))
	arr[Mesh.ARRAY_COLOR] = cols
	var hull := ArrayMesh.new()
	hull.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# the decal: a 4 x 2 m sheet, 8 x 4 squares, bent 6 cm along its length, 2 cm over the wing's top
	var grid_n := Vector2i(8, 4)
	for i in grid_n.x:
		for j in grid_n.y:
			var q := []
			for c in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var u := float(i + c.x) / grid_n.x
				var x := -2.5 + u * 4.0
				q.append(Vector3(x, 0.22 + 0.06 * sin(u * PI), -1.0 + float(j + c.y) / grid_n.y * 2.0))
			for t in [[q[0], q[2], q[1]], [q[0], q[3], q[2]]]:
				for v: Vector3 in t:
					st.set_color(Color(14.0 / 16.0, 0, 0))
					st.set_normal(Vector3.UP)
					st.add_vertex(v)
	st.commit(hull)
	var decal_before := _decal(hull)
	check_eq(decal_before.size(), 64 * 3, "the decal's 64 triangles")
	var sphere := SphereMesh.new()
	sphere.radius = 0.6
	sphere.height = 1.2
	var r: Dictionary = MB.run(hull, sphere, Transform3D(Basis(), Vector3(1.9, -0.1, 1.5)), "difference", [], ["Wing", "Ball"])
	check_eq(str(r["error"]), "", "cut")
	var out: Mesh = r["meshes"][0]
	var decal_after := _decal(out)
	decal_after.sort()
	decal_before.sort()
	check(decal_after == decal_before, "the decal exactly as it was (%d corners)" % decal_after.size())
	check_eq(SH.open_edges(out, 1e-5), SH.open_edges(hull, 1e-5), "no new open edges")
	var faces := out.get_faces()
	var top := 0   # (the wing's top under the decal kept)
	for k in range(0, faces.size(), 3):
		if absf(faces[k].y - 0.2) < 1e-4 and absf(faces[k + 1].y - 0.2) < 1e-4 and absf(faces[k + 2].y - 0.2) < 1e-4:
			top += 1
	check(top > 0, "the wing's top still there (%d triangles)" % top)
	check(_vol(out) < 6.0 * 0.4 * 3.0 - 0.01, "the ball took a bite out of the wing (%.3f m3)" % _vol(out))
	# touching only: a box set on a box, joined
	var b1 := BoxMesh.new()
	var on_top: Dictionary = MB.run(b1, b1, Transform3D(Basis(), Vector3(0, 1, 0)), "union", [], ["Low", "High"])
	check_eq(str(on_top["error"]), "", "joined")
	check_eq(SH.open_edges(on_top["meshes"][0], 1e-5), 0, "one closed solid")
	check_eq((on_top["meshes"][0] as Mesh).get_faces().size() / 3 < 24, true, "the faces between them gone (one solid, not two boxes)")
	# wholly inside: a cavity
	var small := BoxMesh.new()
	small.size = Vector3(0.2, 0.2, 0.2)
	var hollow: Dictionary = MB.run(b1, small, Transform3D(), "difference", [], ["Box", "Core"])
	check_eq(str(hollow["error"]), "", "carved")
	check(absf(_vol(hollow["meshes"][0]) - (1.0 - 0.008)) < 1e-3, "a cavity inside (%.4f m3)" % _vol(hollow["meshes"][0]))


## The corners of `m`'s triangles above the wing's top (the decal's), rounded to 0.1 mm.
func _decal(m: Mesh) -> Array:
	var out := []
	var f := m.get_faces()
	for k in range(0, f.size(), 3):
		if f[k].y > 0.21 and f[k + 1].y > 0.21 and f[k + 2].y > 0.21:
			for c in 3:
				out.append(str((f[k + c] * 1e4).round()))
	return out


## The pieces of a mesh are kept between booleans (a cutter dragged round: its part isn't split again each time) - but a
## mesh changed in place is split afresh: the same mesh object, other triangles, another result.
func test_pieces_cache() -> void:
	var MB: GDScript = load("res://scripts/editor/mesh/mesh_bool.gd")
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, BoxMesh.new().get_mesh_arrays())
	var p1: Dictionary = MB.pieces(m, "Box")
	check(MB.pieces(m, "Box") == p1, "asked again: the same pieces")
	var ball := SphereMesh.new()
	var r1: Dictionary = MB.run(m, ball, Transform3D(Basis(), Vector3(0.5, 0.5, 0.5)), "difference")
	var r2: Dictionary = MB.run(m, ball, Transform3D(Basis(), Vector3(0.6, 0.5, 0.5)), "difference")
	check(absf(_vol(r1["meshes"][0]) - _vol(r2["meshes"][0])) > 1e-4, "moved, cut again where it is now")
	m.clear_surfaces()
	var big := BoxMesh.new()
	big.size = Vector3(2, 2, 2)
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, big.get_mesh_arrays())
	var p2: Dictionary = MB.pieces(m, "Box")
	check(p2 != p1, "changed in place: split again")
	check(((p2["pieces"][0]["aabb"]) as AABB).size.is_equal_approx(Vector3(2, 2, 2)), "the new shape's pieces")
	var r3: Dictionary = MB.run(m, ball, Transform3D(Basis(), Vector3(0.5, 0.5, 0.5)), "difference")
	check(absf(_vol(r3["meshes"][0]) - (8.0 - 4.0 / 3.0 * PI * 0.125)) < 0.02, "the ball cut out of the new 8 m3 box (%.3f m3)" % _vol(r3["meshes"][0]))


## A painted hull cut twice: the first cut's painting splits the solver's big flat triangles along the paint's own,
## and the triangles across each split edge take the same points - the result as closed as the solver left it, so the
## second cut takes it whole (not as an open sheet thickened: the gaps it left).
func test_chained_cuts() -> void:
	var MB: GDScript = load("res://scripts/editor/mesh/mesh_bool.gd")
	var box := BoxMesh.new()
	box.subdivide_width = 3
	box.subdivide_height = 3
	box.subdivide_depth = 3
	var arr := box.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var cols := PackedColorArray()
	for p in v:
		cols.append(Color(1, 0, 0) if p.x + p.y * 0.5 > 0.1 else Color(0, 0, 1))
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TANGENT] = null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var sphere := SphereMesh.new()
	sphere.radius = 0.3
	sphere.height = 0.6
	var cut: Mesh = m
	for at: Vector3 in [Vector3(0.5, 0.5, 0.2), Vector3(-0.5, 0.1, -0.5)]:
		var r: Dictionary = MB.run(cut, sphere, Transform3D(Basis(), at), "difference", [], ["Hull", "Sphere"])
		check_eq(str(r["error"]), "", "cut at %s" % at)
		if r["meshes"].is_empty():
			break
		cut = r["meshes"][0]
		check_eq((load("res://scripts/editor/mesh/shapes.gd") as GDScript).open_edges(cut, 1e-5), 0, "closed after the cut at %s (no cracks where the paint split it)" % at)
		var ps: Dictionary = MB.pieces(cut, "Hull")
		var hows := {}
		for e: Dictionary in ps["pieces"]:
			hows[e["how"]] = true
		check(hows.keys() == ["closed"], "taken whole by the next cut (%s)" % str(hows.keys()))
	check(_vol(cut) < 1.0 - 0.05 and _vol(cut) > 0.5, "two bites out of it (%.3f m3)" % _vol(cut))



## Shading after a cut: the solver shades every face flat - the skin that's left takes its own normals back (a sphere stays
## round), the cut's walls are auto smoothed (a box's flat sides stay flat, its edges and the rim sharp).
func test_cut_shading() -> void:
	var MB: GDScript = load("res://scripts/editor/mesh/mesh_bool.gd")
	var ball := SphereMesh.new()   # (radius 0.5, smooth normals, no colours)
	var box := BoxMesh.new()
	box.size = Vector3(0.6, 0.6, 0.6)
	var r: Dictionary = MB.run(ball, box, Transform3D(Basis(), Vector3(0.4, 0.4, 0.4)), "difference", [], ["Ball", "Box"])
	check_eq(str(r["error"]), "", "cut")
	if r["meshes"].is_empty():
		return
	var m: Mesh = r["meshes"][0]
	var skin := 0
	var skin_round := 0
	var wall := 0
	var wall_flat := 0
	for sf in m.get_surface_count():
		var arr := m.surface_get_arrays(sf)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for k in range(0, ix.size(), 3):
			var p := [v[ix[k]], v[ix[k + 1]], v[ix[k + 2]]]
			var fn: Vector3 = ((p[2] as Vector3) - p[0]).cross((p[1] as Vector3) - p[0]).normalized()
			var on_ball := true
			for c in 3:
				on_ball = on_ball and absf((p[c] as Vector3).length() - 0.5) < 0.002
			for c in 3:
				var n := nn[ix[k + c]]
				if on_ball:
					skin += 1
					skin_round += int(n.dot((p[c] as Vector3).normalized()) > 0.995)
				elif absf(fn.x) > 0.999 or absf(fn.y) > 0.999 or absf(fn.z) > 0.999:   # (on a side of the box)
					wall += 1
					wall_flat += int(n.dot(fn) > 0.999)
	check(skin > 100 and skin_round >= skin * 0.98, "the ball's skin keeps its round shading (%d of %d corners)" % [skin_round, skin])
	check(wall > 6 and wall_flat == wall, "the box's sides flat, their edges and the rim sharp (%d of %d corners)" % [wall_flat, wall])


## The preview while a cutter is dragged (MeshBool.run's quick): the same cut, its paint taken roughly - most of it still
## the colour the full paint gives; MeshMods doesn't remember a preview as a step's result.
func test_quick_preview() -> void:
	var MB: GDScript = load("res://scripts/editor/mesh/mesh_bool.gd")
	var MM: GDScript = load("res://scripts/editor/mesh/mesh_mods.gd")
	var box := BoxMesh.new()
	box.subdivide_width = 3
	box.subdivide_height = 3
	box.subdivide_depth = 3
	var arr := box.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var cols := PackedColorArray()
	for p in v:
		cols.append(Color(1, 0, 0) if p.x > 0.0 else Color(0, 0, 1))
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TANGENT] = null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var sphere := SphereMesh.new()
	sphere.radius = 0.3
	sphere.height = 0.6
	var xf := Transform3D(Basis(), Vector3(0.5, 0.5, 0.2))
	var full: Dictionary = MB.run(m, sphere, xf, "difference", [], ["Hull", "Sphere"])
	var quick: Dictionary = MB.run(m, sphere, xf, "difference", [], ["Hull", "Sphere"], true)
	check_eq(str(quick["error"]), "", "the preview cut")
	if quick["meshes"].is_empty() or full["meshes"].is_empty():
		return
	var qm: Mesh = quick["meshes"][0]
	check(absf(_vol(qm) - _vol(full["meshes"][0])) < 1e-3, "the same shape (%.4f / %.4f m3)" % [_vol(qm), _vol(full["meshes"][0])])
	var q_ok := _paint_right(qm)
	var f_ok := _paint_right(full["meshes"][0])
	check(q_ok > 0.0 and q_ok > f_ok - 0.05, "the paint where it was (%.0f%% of the area, the full paint %.0f%%)" % [q_ok * 100.0, f_ok * 100.0])
	var st := [MM.fresh("boolean")]
	st[0]["mesh"] = sphere
	st[0]["xf"] = xf.translated(Vector3(0, 0, 0.0123))
	var inputs := {"base": m, "steps": st, "name": "Hull"}
	var r1: Dictionary = MM.run(inputs, [], true)
	var r2: Dictionary = MM.run(inputs, [], false)
	check(r1["mesh"] != r2["mesh"], "a preview isn't remembered as the step's result")


## The share of `m`'s area (away from x = 0) painted red where x > 0, blue where x < 0 (0: not painted).
func _paint_right(m: Mesh) -> float:
	var red := 0.0
	var all := 0.0
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var pc: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		if pc.size() != pv.size():
			return 0.0
		for t in range(0, ix.size(), 3):
			var c := (pv[ix[t]] + pv[ix[t + 1]] + pv[ix[t + 2]]) / 3.0
			var area := (pv[ix[t + 1]] - pv[ix[t]]).cross(pv[ix[t + 2]] - pv[ix[t]]).length() / 2.0
			all += area
			if absf(c.x) > 0.05 and (pc[ix[t]].r > 0.5) == (c.x > 0.0):
				red += area
	return red / maxf(all, 1e-9)
