extends "res://tests/curve_case.gd"
## Curve modeling's overview: the tree of solids and curves, its menu, hiding, tools added to a solid, parts
## (groups) and saving them in the glb, the preview in the game.
## (Shared helpers: tests/curve_case.gd.)


func test_overview_tree() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.add_curve(_circle(Vector3(0.5, 0, 0.5), 0.2))
	ct.add_curve(_circle(Vector3(2, 0, 0), 0.3))   # (in no solid)
	ct.select(0)
	ct.select(1, true)
	var solid: MeshInstance3D = ct.make_part("extrude", 0.3)
	ed.add_primitive("box")
	ct._refresh_panel()
	var t: Tree = ct._w("tree")
	check(t != null, "the overview is there")
	var texts := []
	for it in _tree_items(t):
		texts.append(it.get_text(0))
		var m0 = it.get_metadata(0)
		check(not (m0 is Dictionary and m0.has("curve") and m0.has("of")), "a solid's edges folded away at first (%s)" % it.get_text(0))
	# opened: its edges listed
	for it in _tree_items(t):
		var m1 = it.get_metadata(0)
		if m1 is Dictionary and m1.get("part") == solid:
			it.collapsed = false
	ct._fill_tree()
	texts = []
	for it in _tree_items(t):
		texts.append(it.get_text(0))
	check(str(solid.name) in texts and "Box" in texts, "solids and meshes listed (%s)" % [texts])
	check("Edge 3" in texts or "Circle 3" in texts, "the edge in no solid listed")
	# select a solid's curve and the loose curve from the tree: both picked
	t.deselect_all()
	for it in _tree_items(t):
		var m = it.get_metadata(0)
		if m is Dictionary and m.has("curve") and int(m["curve"]) in [1, 2]:
			it.select(0)
	ct._tree_apply()
	check(ct.sel.size() == 2 and 1 in ct.sel and 2 in ct.sel, "two edges picked from the overview (%s)" % [ct.sel])
	# select the solid and the box together
	t.deselect_all()
	for it in _tree_items(t):
		var m = it.get_metadata(0)
		if m is Dictionary and m.has("part"):
			it.select(0)
	ct._tree_apply()
	check(ed.selected_parts().size() == 2, "both collections selected from the overview")
	# hide a curve with the eye: not drawn, not picked
	for it in _tree_items(t):
		var m = it.get_metadata(0)
		if m is Dictionary and m.has("curve") and int(m["curve"]) == 2:
			ct._tree_button(it, 1, 0, MOUSE_BUTTON_LEFT)
			break
	check(ct.curves[2].get("hidden", false), "the eye hid the edge")
	ed.undo()
	check(not ct.curves[2].get("hidden", false), "undo: shown")
	await _done(ed)


func test_cut_solids_shade_smoothly() -> void:
	# a cylinder cut by another: its round walls smooth (neighbouring wall normals close), its rim crisp
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_circle(Vector3.ZERO, 0.5))
	ct.select(0)
	var a: MeshInstance3D = ct.make_part("extrude", 0.5)
	ct.add_curve(_circle(Vector3(0.6, -0.1, 0), 0.4))
	ct.select(1)
	var b: MeshInstance3D = ct.make_part("extrude", 0.7)
	ct.cut_from(b, a)
	var arr := a.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var wall_ok := 0
	var wall := 0
	var cap_ok := 0
	var cap := 0
	for i in v.size():
		var p := v[i]
		var on_outer := absf(Vector2(p.x, p.z).length() - 0.5) < 1e-3
		if on_outer and absf(n[i].y) < 0.5:
			wall += 1
			# smooth: the normal points straight out from the axis (not a facet's)
			if n[i].dot(Vector3(p.x, 0, p.z).normalized()) > 0.995:
				wall_ok += 1
		if absf(p.y - 0.5) < 1e-4 and n[i].y > 0.5:
			cap += 1
			if n[i].dot(Vector3.UP) > 0.9999:
				cap_ok += 1
	check(wall > 0 and wall_ok >= wall * 0.95, "the round wall shades smoothly (%d of %d - the few off are at the cut's crease)" % [wall_ok, wall])
	check(cap > 0 and cap_ok == cap, "the top stays flat, its rim crisp (%d of %d)" % [cap_ok, cap])
	await _done(ed)


func test_add_tools_to_a_solid() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	var block: MeshInstance3D = ct.make_part("extrude", 0.4)
	# a circle on the ground, picked, added as a cut: through the whole block (both ways, its height)
	ct.add_curve(_circle(Vector3(0.3, 0, 0.5), 0.15))
	ed.select_part(block)
	ct.select(1)
	ct.add_tool_curves("difference")
	var spec: Dictionary = block.get_meta("curve_solid")
	check(str(spec["kind"]) == "bool" and str(spec["op"]) == "difference", "a cut step added")
	var want := 0.4 - PI * 0.0225 * 0.2   # (both ways from y 0: half of 0.4 inside)
	check(absf(Shapes.volume(block.mesh) - want) < 0.005, "cut (%.4f, want %.4f)" % [Shapes.volume(block.mesh), want])
	# another curve added as a join on top of that
	ct.add_curve(_circle(Vector3(0.75, 0.4, 0.5), 0.1))
	ct.select(2)
	ed.select_part(block)
	ct.add_tool_curves("union")
	spec = block.get_meta("curve_solid")
	check(str(spec["op"]) == "union" and str(spec["a"]["kind"]) == "bool", "a join on top of the cut: nested steps")
	check(Shapes.volume(block.mesh) > want + 0.005, "joined: more volume (%.4f)" % Shapes.volume(block.mesh))
	# the new tool's height is in the recipe, editable
	ct.set_node(["a", "b"], "value", 0.8)
	check(absf(float(ct.node_at(block.get_meta("curve_solid"), ["a", "b"])["value"]) - 0.8) < 1e-6, "the cut's height editable in the recipe")
	for i in 4:   # (the height, the join, the second circle, the cut)
		ed.undo()
	check(str(block.get_meta("curve_solid")["kind"]) == "extrude", "undo x4: the plain block again")
	# another solid added to it
	ct.add_curve(_circle(Vector3(0.5, 0.2, 0.5), 0.2))
	ct.select(ct.curves.size() - 1)
	var cyl: MeshInstance3D = ct.make_part("extrude", 0.5)
	ed.select_part(block)
	ed.select_part(cyl, true)
	ed.select_part(block, true)
	ed.select_part(block)
	ed.select_part(cyl, true)
	# (the solid being added to: selected last makes it the part - select block, then add cyl, then make block current)
	ed.part = block
	ct.add_tool_solid("difference")
	check(ed.parts().size() == 1 and str(block.get_meta("curve_solid")["kind"]) == "bool", "the other solid added as a cut")
	await _done(ed)


func test_hiding_in_overview_hides_ghosts() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	var block: MeshInstance3D = ct.make_part("extrude", 0.4)
	ct.add_curve(_circle(Vector3(0.3, 0, 0.5), 0.15))
	ed.select_part(block)
	ct.select(1)
	ct.add_tool_curves("difference")
	ct.update_ghosts()
	check((ct.get_meta("ghost_nodes", []) as Array).size() == 1, "the cut's ghost shows")
	var v0 := Shapes.volume(block.mesh)
	# its curve hidden in the overview: the ghost goes too - the cut stays
	ct._unfolded()[block.get_instance_id()] = true   # (the solid opened: its steps and edges listed)
	ct._refresh_panel()
	var t: Tree = ct._w("tree")
	var curve_item: TreeItem = null
	var step_item: TreeItem = null
	for it in _tree_items(t):
		var m = it.get_metadata(0)
		if m is Dictionary and m.has("curve") and int(m["curve"]) == 1:
			curve_item = it
		if m is Dictionary and m.has("step"):
			step_item = it
	check(step_item != null and step_item.get_text(0).begins_with("Cut"), "the cut is a step row in the overview")
	ct._tree_button(curve_item, 1, 0, MOUSE_BUTTON_LEFT)
	ct.update_ghosts()
	check((ct.get_meta("ghost_nodes", []) as Array).is_empty(), "its edge hidden: its ghost hidden")
	check(is_equal_approx(Shapes.volume(block.mesh), v0), "the cut itself stays")
	ed.undo()
	ct.update_ghosts()
	check((ct.get_meta("ghost_nodes", []) as Array).size() == 1, "undo: shown again")
	# the step's own eye: only its ghost
	ct._refresh_panel()
	for it in _tree_items(t):
		var m = it.get_metadata(0)
		if m is Dictionary and m.has("step"):
			step_item = it
	ct._tree_button(step_item, 1, 0, MOUSE_BUTTON_LEFT)
	ct.update_ghosts()
	check((ct.get_meta("ghost_nodes", []) as Array).is_empty(), "the step's eye: its ghost hidden")
	check(not ct.curves[1].get("hidden", false), "its edge still shown")
	# the solid hidden: its ghosts too (the step's ghost shown again first - the tree rebuilt: found anew)
	ct._refresh_panel()
	for it in _tree_items(t):
		var m = it.get_metadata(0)
		if m is Dictionary and m.has("step"):
			step_item = it
	ct._tree_button(step_item, 1, 0, MOUSE_BUTTON_LEFT)
	ct.update_ghosts()
	check((ct.get_meta("ghost_nodes", []) as Array).size() == 1, "its eye again: the ghost back")
	block.visible = false
	ct.update_ghosts()
	check((ct.get_meta("ghost_nodes", []) as Array).is_empty(), "the solid hidden: its ghosts hidden")
	await _done(ed)


func test_overview_menu() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	var block: MeshInstance3D = ct.make_part("extrude", 0.4)
	block.name = "Block"
	ct.add_curve(_circle(Vector3(0.5, 0.2, 0.5), 0.2))
	ct.select(1)
	var cyl: MeshInstance3D = ct.make_part("extrude", 0.4)
	cyl.name = "Cyl"
	# a solid's menu: Attach to > Cut from Block
	var pm: PopupMenu = ct.tree_menu({"part": cyl})
	check(_menu_pick(ct, pm, "Cut from Block"), "Attach to › Cut from Block")
	check(ed.parts().size() == 1 and str(block.get_meta("curve_solid")["op"]) == "difference", "Cyl attached to Block as a cut")
	# the step's menu: Role: Join, then Detach
	pm = ct.tree_menu({"step": ["b"], "of": block})
	check(_menu_pick(ct, pm, "Role: Join"), "Role: Join")
	check(str(block.get_meta("curve_solid")["op"]) == "union", "the step joins now")
	pm = ct.tree_menu({"step": ["b"], "of": block})
	check(_menu_pick(ct, pm, "Detach (a solid of its own)"), "Detach")
	check(ed.parts().size() == 2 and str(block.get_meta("curve_solid")["kind"]) == "extrude", "detached: two solids again")
	# a curve's menu: Attach to › Common with Block, then Detach from Block (the step goes)
	ct.add_curve(_circle(Vector3(0.2, 0, 0.2), 0.1))
	pm = ct.tree_menu({"curve": 2})
	check(_menu_pick(ct, pm, "Cut from Block"), "a loose edge: Attach to › Cut from Block")
	check(str(block.get_meta("curve_solid")["kind"]) == "bool", "the edge a cut step of Block")
	pm = ct.tree_menu({"curve": 2, "of": block, "leaf": ["b"]})
	check(_menu_pick(ct, pm, "Detach from Block"), "Detach from Block")
	check(str(block.get_meta("curve_solid")["kind"]) == "extrude", "its step gone with it")
	# delete a curve, delete a solid
	pm = ct.tree_menu({"curve": 2})
	_menu_pick(ct, pm, "Delete")
	check(ct.curves.size() == 2, "the edge deleted")
	pm = ct.tree_menu({"part": block})
	_menu_pick(ct, pm, "Delete")
	check(not block.is_inside_tree(), "the solid deleted")
	ed.undo()
	check(block.is_inside_tree(), "undo: back")
	await _done(ed)


func test_parts_group_solids() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	var a: MeshInstance3D = ct.make_part("extrude", 0.2)
	ct.add_curve(_circle(Vector3(2, 0, 0), 0.3))
	ct.select(1)
	var b: MeshInstance3D = ct.make_part("extrude", 0.4)
	# a part (group) of both
	var g: Node3D = ct.make_group([a, b])
	check(g != null and ct.is_group(g) and ct.group_parts(g).size() == 2, "a collection made of the two solids")
	check(ct.group_of(a) == g and ed.parts().size() == 2, "they're in it - still collections of the model")
	# the Mesh tab's list: the part a row, its solids under it
	var root: TreeItem = ed._parts.get_root()
	var top := root.get_children()
	check(top.size() == 1 and top[0].get_metadata(0) == g and top[0].get_child_count() == 2, "the Mesh tab lists the collection with its solids under it")
	# selecting the part's row selects its solids
	ed._parts.deselect_all()
	top[0].select(0)
	ed._sync_tree_selection()
	check(ed.selected_parts().size() == 2, "the collection's row selects both solids")
	# the curve overview: the part at the top, its solids under it
	ct._refresh_panel()
	var t: Tree = ct._w("tree")
	var first: TreeItem = t.get_root().get_child(0)
	check(first.get_metadata(0) is Dictionary and first.get_metadata(0).has("group") and first.get_child_count() == 2, "the overview: the collection first, its solids under it")
	# a new solid made with a solid of the part selected goes into the part
	ed.select_part(a)
	ct.add_curve(_circle(Vector3(0, 0, 2), 0.2))
	ct.select(2)
	var c: MeshInstance3D = ct.make_part("extrude", 0.3)
	check(ct.group_of(c) == g, "a new solid joins the selected solid's collection")
	# moving the part moves its solids - and their curves with them
	g.position += Vector3(0, 1, 0)
	var own: Dictionary = ct.owner_xfs()
	check(absf((own[int(ct.curves[0]["id"])] as Transform3D).origin.y - 1.0) < 1e-5, "the collection moved: its solids' edges with it")
	# G with the part's row selected: the part moves as one (its node), undone in one step
	ed._parts.deselect_all()
	ed._fill_parts()
	ed._parts.get_root().get_child(0).select(0)
	ed._sync_tree_selection()
	check(ed.xf_nodes() == [g], "all its solids selected: the transform moves the collection itself")
	var gy := g.global_position.y
	ed.begin_transform("G")
	ed._set_xfs(ed.xf, Transform3D(Basis(), Vector3(0, 0.5, 0)))
	ed.confirm_transform()
	check(absf(g.global_position.y - gy - 0.5) < 1e-5 and absf(a.position.y) < 1e-5, "moved the collection, its solids kept in it")
	ed.undo()
	check(absf(g.global_position.y - gy) < 1e-5, "undone in one step")
	# two loose-ish solids: one of the part only - it alone moves
	ed.select_part(a)
	check(ed.xf_nodes() == [a], "one solid of the collection selected: just it")
	# Rename: the menu's item opens the part's row for typing (its plain name); typed - renamed, one undo step
	ed._fill_parts()
	check(_menu_pick(ct, ct.parts_menu(g), "Rename"), "the collection's menu has Rename")
	var row: TreeItem = ed._parts.get_selected()
	check(row != null and row.get_metadata(0) == g and row.get_text(0) == str(g.name), "its row opened for typing, holding its name")
	check(_type_in(ed._parts, "Hull"), "typed into the row")
	check(str(g.name) == "Hull", "renamed")
	ed.undo()
	check(str(g.name) != "Hull", "the rename undone")
	ed.redo()
	# F2 in the overview: the selected solid's row (its plain name), typed there
	ct._refresh_panel()
	ed.select_part(a)
	ct.start_rename({"part": a})
	var orow: TreeItem = (ct._w("tree") as Tree).get_selected()
	check(orow != null and orow.get_metadata(0).get("part") == a and orow.get_text(0) == str(a.name), "the overview's row opened for typing")
	check(_type_in(ct._w("tree"), "Plate"), "typed into the overview's row")
	check(str(a.name) == "Plate", "a solid renamed in the overview")
	# menus: move out, ungroup, undo
	var pm: PopupMenu = ct.parts_menu(c)
	check(_menu_pick(ct, pm, "(no collection - the top)"), "Move to › out of the collection")
	check(ct.group_of(c) == null, "out")
	pm = ct.parts_menu(g)
	check(_menu_pick(ct, pm, "Ungroup"), "Ungroup")
	check(ct.groups().is_empty() and ed.parts().size() == 3, "the collection gone, its solids kept")
	ed.undo()
	check(ct.groups().size() == 1 and ct.group_parts(ct.groups()[0]).size() == 2, "undo: the collection back")
	# kept in the glb: its extras say it's a part
	check(bool(g.get_meta("extras", {}).get("atrapos_group", false)), "marked for the glb")
	await _done(ed)


func test_parts_saved_in_the_glb() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	var a: MeshInstance3D = ct.make_part("extrude", 0.2)
	var g: Node3D = ct.make_group([a])
	g.name = "Hull"
	var MeshIO: GDScript = load("res://scripts/editor/mesh/mesh_io.gd")
	a.set_meta("extras", {"atrapos_curves": a.get_meta("curve_solid")})
	DirAccess.make_dir_recursive_absolute("user://test_parts")
	check(MeshIO.write(ed.model, "user://test_parts/m.glb") == OK, "written")
	var back: Node = MeshIO.read("user://test_parts/m.glb")
	check(back != null, "read back")
	if back:
		var found: Array = back.find_children("Hull", "Node3D", true, false)
		check(found.size() == 1 and ct.is_group(found[0]), "the collection comes back as a collection")
		if found.size() == 1:
			var ms: Array = found[0].find_children("*", "MeshInstance3D", true, false)
			check(ms.size() == 1, "with its solid in it")
			if ms.size() == 1:
				var ex = ms[0].get_meta("extras", {})
				check(ex is Dictionary and ex.has("atrapos_curves"), "the solid's recipe too")
		back.free()
	await _done(ed)


func test_preview_in_game() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	ct.make_part("extrude", 0.4)
	# no game under Talos: nothing to preview in (the button off)
	check(ed.preview_in_game() == null, "no game: no preview")
	var pb: Button = ed._toolbar.get_node_or_null("PreviewInGame")
	check(pb != null, "the toolbar's Preview in game")
	# a stand-in game: a world, a camera, Talos's overlay over it
	var world := Node3D.new()
	ed.get_tree().root.add_child(world)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.global_position = Vector3(10, 0, 0)
	cam.look_at(Vector3(10, 0, -10))
	var overlay := CanvasLayer.new()
	overlay.name = "TalosOverlay"
	ed.get_tree().root.add_child(overlay)
	var sky := CanvasLayer.new()   # (Talos's own layers - its starfield, its ground - inside the overlay)
	overlay.add_child(sky)
	var P: GDScript = load("res://scripts/editor/mesh/model_preview.gd")
	var p: Node = P.new()
	ed.get_tree().root.add_child(p)
	p._begin(ed, world, cam)
	var copy: Node3D = p.copy
	check(copy != null and copy.get_parent() == world and copy != ed.model, "a copy of the model set in the game world")
	check(ed.model.get_parent() != world and ed.parts().size() == 1, "the editor's model as it was")
	var to := copy.global_position - cam.global_position
	check(to.dot(-cam.global_basis.z) > 1.5 and absf(to.y) < 1.0, "in front of the camera (%s)" % to)
	check(not overlay.visible and overlay.process_mode == Node.PROCESS_MODE_DISABLED and not ed.get_tree().paused, "Talos hidden, the game running")
	check(not sky.visible, "its own layers hidden too (they'd cover the game)")
	var shown := copy.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.material_overlay != null)
	check(shown.is_empty(), "no selection outline on the copy")
	# F8 / Esc: back - the copy gone, Talos back
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	p._input(esc)
	await ed.get_tree().process_frame
	check(not is_instance_valid(copy) and not is_instance_valid(p), "the preview over: the copy gone")
	check(overlay.visible and overlay.process_mode != Node.PROCESS_MODE_DISABLED, "Talos back")
	check(sky.visible, "its layers back")
	ed.get_tree().paused = false
	overlay.queue_free()
	world.queue_free()
	await _done(ed)
