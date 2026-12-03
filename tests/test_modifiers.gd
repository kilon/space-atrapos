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
	check(ed.mods.error_of(a, 1).contains("isn't closed"), "a plane: can't - said (%s)" % ed.mods.error_of(a, 1))
	check(absf(_vol(ed.mods.result_of(a)) - 0.75) < 1e-3, "the rest of the stack still worked out")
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
	check(tabs != null and tabs.get_child_count() == 4, "four tool tabs")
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
