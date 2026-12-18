extends RefCounted
## The viewport's right-click icon menu (back 2026-12-10, the user: "bring back the right click icon menu as it was" - as it
## was in patch 0069): a right click without a drag unrolls it from the click - rows of icon tools by kind (Select,
## Transform, Add, Extrude & cut, Merge & delete, Shape, Normals, Symmetry, Rig, Object, View), only what can run now.
## Its tools are today's: ECurve objects' from the action registry (ec_actions.gd - quads only), a mesh object's Edit
## mode its own; no knife, modifiers or conversion. A right drag still turns the selection, both buttons scale.
## No class name (live reload): `load("res://scripts/editor/mesh/ec_menu.gd").open(ed, at)`; the menu node is ed's
## member `_menu` (kept from before).

const PATH := "res://scripts/editor/mesh/ec_menu.gd"
const ACTIONS := "res://scripts/editor/ecurve/ec_actions.gd"

## The categories of operations, in order: [name, the tools' names in it (a name matches by its start)]. In none: "Other".
## Merge & delete's order (the user, 2026-12-10: "rename weld to merge and the order should be delete, dissolve and merge").
const MERGE_ORDER := ["Delete", "Dissolve", "Collapse", "Merge", "Separate", "Join"]
const MENU_CATS := [
	["Select", ["Object mode", "Edit mode", "Auto select", "Vertex select", "Edge select", "Face select", "Select", "Invert selection", "Material island"]],
	["Transform", ["Move", "Turn", "Scale", "Smart axis move", "Perspective move", "Show the gizmo", "Hide the gizmo", "Snap"]],
	["Add", ["Add ", "Duplicate", "Linked duplicate", "Loft", "Lathe"]],
	["Extrude & cut", ["Extrude", "Inset", "Loop cut", "Knife", "Bevel", "Subdivide", "Bridge", "Grid fill"]],
	["Merge & delete", ["Merge", "Weld", "Dissolve", "Collapse", "Separate", "Join", "Delete"]],
	["Shape", ["Smooth ", "Sharp ", "Freestyle ", "Smooth vertex", "Sharp vertex", "Freestyle vertex", "Spherize", "Curve deform", "Flatten", "Straight edge", "Arc edge", "Curve edge", "Auto-smooth", "Sharp edge", "Seam"]],
	["Normals", ["Flip normals", "Recalculate normals"]],
	["Symmetry", ["Symmetry", "Symmetrize", "Apply mirror", "Proportional editing", "Falloff", "Connected only"]],
	["Rig", ["T-pose", "Hide weapons", "Show weapons", "Auto-bind", "Bind to bone", "Unbind", "ECurve object from bone", "ECurve objects from"]],
	["Object", ["Rename", "Hide / show", "Revert"]],
	["Object view", ["Object: "]],
	["Asset", ["Edit asset", "Target", "Capture mouse"]],
	["View", ["Frame", "Front view", "Side view", "Top view", "Perspective / orthographic", "Rendered", "Solid", "Wireframe", "Hide edges", "Show triangles", "Show faces", "Screenshot", "Annotat"]],
]


## An item: [icon, name, keys, tip, Callable, enabled].
static func _it(icon: String, name: String, key: String, tip: String, cb: Callable, on: bool) -> Array:
	return [icon, name, Keybinds.ref(key) if key != "" else "", tip, cb, on]


## `it` lit as a pressed toggle when `on` (what the select mode already is) - an item left out stays out.
static func _lit(it: Array, on: bool) -> Array:
	return it + [on] if not it.is_empty() else it


## `ed`'s method `m` (with `args`) as an item - left out quietly where the editor has no such method.
static func _m(ed: Object, icon: String, name: String, key: String, tip: String, m: String, args := [], on := true) -> Array:
	if not ed.has_method(m):
		return []
	return _it(icon, name, key, tip, Callable(ed, m).bindv(args), on)


## The registry's entries for `place` / `mode` as items (their own icons, names, keys, tips; run through the registry).
static func _actions(ct: Object, places: Array, mode: String) -> Array:
	var A: GDScript = load(ACTIONS)
	var out: Array = []
	var seen := {}
	for p in places:
		for e: Array in A.for_place(p, mode):
			var id := str(e[A.ID])
			if seen.has(id) or id == "ec_snap":
				continue
			seen[id] = true
			var label := str(e[A.LABEL])
			if id.begins_with("ec_vertex_"):   # (named for what's picked - the user: "context sensitive ... only for the element selected")
				var kind := _picked_kind(ct)
				if kind == "":
					continue
				label = "%s %s" % [label, kind]
			out.append([str(e[A.ICON]), label, Keybinds.ref(str(e[A.KEY])) if str(e[A.KEY]) != "" else "", str(e[A.TIP]),
				Callable(A, "run").bind(id, ct), bool((e[A.ENABLED] as Callable).call(ct)), _active(id, ct)])
	return out


## Whether action `id` is what the selection already is (the menu lights it - the user, 2026-12-10: "highlight buttons
## that are enabled, like smooth vertex when the vertex selected is set to smooth"): the state (smooth / sharp /
## Freestyle) everything picked shares; an edge shape / flag every touched edge has.
static func _active(id: String, ct: Object) -> bool:
	if not (id.begins_with("ec_vertex_") or id.begins_with("ec_edge_")) or ct == null or not ct.has_method("edit_nodes"):
		return false
	const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
	const ES := preload("res://scripts/editor/ecurve/ops/element_state.gd")
	var any := false
	for n: Node in ct.call("edit_nodes"):
		var o: Dictionary = ct.call("eco_of", n)
		var s: Dictionary = ct.call("sel_of", n)
		if o.is_empty() or ES.kind_of(s) == "":
			continue
		if id.begins_with("ec_vertex_"):
			if ES.state_of(o, s) != id.trim_prefix("ec_vertex_"):
				return false
			any = true
		else:
			for k: Vector2i in U.edges_touched(o, s):
				any = true
				if not _edge_is(o, k, id.trim_prefix("ec_edge_")):
					return false
	return any


## What the picked things are, for the state items' names: "face" / "edge" / "vertex" (the first object with a pick), or
## "" (nothing picked).
static func _picked_kind(ct: Object) -> String:
	if ct == null or not ct.has_method("edit_nodes"):
		return ""
	const ES := preload("res://scripts/editor/ecurve/ops/element_state.gd")
	for n: Node in ct.call("edit_nodes"):
		var k: String = ES.kind_of(ct.call("sel_of", n))
		if k != "":
			return k
	return ""


## Edge `k` is `what`: straight / arc / curve / auto (its shape), sharp / seam (its flags).
static func _edge_is(o: Dictionary, k: Vector2i, what: String) -> bool:
	const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
	var r: Variant = (o["e"] as Dictionary).get(k)
	var kind := int((r as Dictionary).get("k", 0)) if r is Dictionary else ECO.LINE
	var fl := int((r as Dictionary).get("s", 0)) if r is Dictionary else 0
	match what:
		"straight": return kind == ECO.LINE and not fl & ECO.AUTO
		"arc": return kind == ECO.ARC
		"curve": return kind == ECO.BEZIER and not fl & ECO.AUTO
		"auto": return bool(fl & ECO.AUTO)
		"sharp": return bool(fl & ECO.SHARP)
		"seam": return bool(fl & ECO.SEAM)
	return false


## Every group for what's going on now: [[item...]...].
static func groups(ed: Control, at: Vector2) -> Array:
	var ct: Object = ed.get("curve_tools")
	var gs: Array = []
	var part: Variant = ed.get("part")
	var has: bool = part != null and is_instance_valid(part)
	var rig: bool = ed.has_method("_rig") and not (ed.call("_rig") as Dictionary).is_empty()
	if str(ed.get("mode")) == "edit":   # (a mesh object's own Edit mode)
		var any: bool = not (ed.call("selected_points") as PackedInt32Array).is_empty()
		gs.append([
			_m(ed, "m_object", "Object mode", "ec_edit_mode", "Back to whole objects.", "toggle_edit"),
			_lit(_m(ed, "m_auto_select", "Auto select", "ec_auto", "A click picks what's under the mouse: a point, else an edge, else the face.", "set_kind", [3]), int(ed.get("sel_kind")) == 3),
			_lit(_m(ed, "m_vertex", "Vertex select", "ec_vertex", "Pick vertices.", "set_kind", [0]), int(ed.get("sel_kind")) == 0),
			_lit(_m(ed, "m_edge", "Edge select", "ec_edge", "Pick edges.", "set_kind", [1]), int(ed.get("sel_kind")) == 1),
			_lit(_m(ed, "m_face", "Face select", "ec_face", "Pick faces.", "set_kind", [2]), int(ed.get("sel_kind")) == 2),
			_m(ed, "m_sel_all", "Select all", "ec_select_all", "Selects everything.", "select_all", [true]),
			_m(ed, "m_sel_none", "Select none", "ec_deselect_all", "Clears the selection.", "select_all", [false]),
			_m(ed, "m_sel_invert", "Invert selection", "", "Selects what isn't, and the other way round.", "_invert_selection"),
			_m(ed, "m_spherize", "Spherize", "ec_spherize", "The selected points pushed onto a sphere round their middle (the mouse sets how far).", "spherize"),
			_m(ed, "m_sel_material", "Material island", "ec_select_island", "Every face joined to the selected ones that has the same material.", "select_material_island"),
			_m(ed, "m_move", "Move", "ec_move", "Moves the selection with the mouse (X / Y / Z: along an axis).", "begin_transform", ["G"], any),
			_m(ed, "m_rotate", "Turn", "ec_rotate", "Turns the selection with the mouse.", "begin_transform", ["R"], any),
			_m(ed, "m_scale", "Scale", "ec_scale", "Scales the selection with the mouse.", "begin_transform", ["S"], any),
			_m(ed, "m_extrude", "Extrude", "ec_extrude", "Pulls new faces out of the selected ones, then moves them.", "extrude", [], any),
			_m(ed, "m_subdivide", "Subdivide", "", "Splits the selected faces in four.", "subdivide", [], any),
			_m(ed, "m_dissolve", "Dissolve", "ec_dissolve_loop", "Points: the faces round each one made one; edges: the faces either side made one.", "dissolve_selected", [], any),
			_m(ed, "m_merge", "Merge", "ec_weld", "Joins the selected points into one at their centre.", "merge_selected", [], any),
			_m(ed, "delete", "Delete", "ec_delete", "Removes the selection.", "delete_selected", [], any),
			_m(ed, "m_flip", "Flip normals", "", "Turns the selected faces the other way.", "flip_normals", [], any),
			_m(ed, "m_normals", "Recalculate normals", "", "Points the faces outward again and smooths their shading.", "recalc_normals"),
		])
		var mo: Variant = ed.get("mesh_ops")
		if mo is Object and (mo as Object).has_method("menu_items"):
			gs.append(((mo as Object).call("menu_items") as Array).filter(func(it): return not str(it[1]).begins_with("Knife")))
		gs.append([   # (the mesh's own knife - MeshEditor.begin_knife: points over the surface, the first again closes a shape)
			_m(ed, "m_knife", "Knife", "ec_knife", "Cuts across the faces: click points over the surface (the first again closes a shape - a triangle, any n-gon); Enter or Space cuts, Backspace takes one back, Esc stops; Ctrl: no snapping.", "begin_knife", [false]),
			_m(ed, "m_knife", "Knife through", "ec_knife_through", "Cuts straight through the whole mesh, front and back, along the line of two points.", "begin_knife", [true]),
		].filter(func(it): return not it.is_empty()))
	elif ct != null and bool(ct.get("ec_edit")):   # (an ECurve object's Edit mode: the registry's tools)
		var sel := [
			_it("m_object", "Object mode", "ec_edit_mode", "Back to whole ECurve objects.", Callable(ct, "set_edit_mode").bind(false), true),
			_it("m_vertex", "Vertex select", "ec_vertex", "Pick vertices.", Callable(ct, "set_edit_kind").bind(0), true) + [int(ct.get("ec_kind")) == 0],
			_it("m_edge", "Edge select", "ec_edge", "Pick edges.", Callable(ct, "set_edit_kind").bind(1), true) + [int(ct.get("ec_kind")) == 1],
			_it("m_face", "Face select", "ec_face", "Pick faces.", Callable(ct, "set_edit_kind").bind(2), true) + [int(ct.get("ec_kind")) == 2],
			_it("m_auto_select", "Auto select", "ec_auto", "A click picks a vertex, again its edge, then a face.", Callable(ct, "set_edit_kind").bind(3), true) + [int(ct.get("ec_kind")) == 3],
			_it("m_sel_all", "Select all", "ec_select_all", "Selects everything.", Callable(ct, "edit_select_all").bind(true), true),
			_it("m_sel_none", "Select none", "ec_deselect_all", "Clears the selection.", Callable(ct, "edit_select_all").bind(false), true),
		]
		var any: bool = bool(ct.call("has_selection"))
		for k in [["m_move", "Move", "ec_move", "G"], ["m_rotate", "Turn", "ec_rotate", "R"], ["m_scale", "Scale", "ec_scale", "S"]]:
			sel.append(_it(k[0], k[1], k[2], "%s the selection with the mouse (X / Y / Z: along an axis)." % k[1].replace("Turn", "Turns").replace("Move", "Moves").replace("Scale", "Scales"),
				Callable(ed, "begin_transform").bind(k[3]), any))
		gs.append(sel)
		gs.append(_actions(ct, ["toolbar", "edge_menu"], "edit"))
		gs.append(_symmetry(ed))
	else:   # (Object mode: what's done to whole objects, adding them)
		gs.append([
			_m(ed, "m_tpose", "T-pose" + (" off" if ed.has_method("is_tposed") and bool(ed.call("is_tposed")) else ""), "ec_tpose", "A character laid out for editing: arms out, its weapon beside it (saved in its own pose).", "toggle_tpose", [], rig),
			_m(ed, "m_weapons", "Hide weapons" if bool(ed.get("weapons_shown")) else "Show weapons", "ec_weapons", "The model's weapons hidden or shown (still saved).", "set_weapons", [not bool(ed.get("weapons_shown"))], rig),
			_m(ed, "m_move", "Move", "ec_move", "Moves the ECurve object with the mouse (X / Y / Z: along an axis; click keeps, right-click cancels).", "begin_transform", ["G"], has),
			_m(ed, "m_rotate", "Turn", "ec_rotate", "Turns the ECurve object with the mouse (X / Y / Z: about an axis).", "begin_transform", ["R"], has),
			_m(ed, "m_scale", "Scale", "ec_scale", "Scales the ECurve object with the mouse (X / Y / Z: along an axis).", "begin_transform", ["S"], has),
			_it("m_edit", "Edit mode", "ec_edit_mode", "The selected objects' vertices, edges and faces (1 / 2 / 3).", Callable(ct, "set_edit_mode").bind(true), has),
			_it("eye_off" if has and (part as Node3D).visible else "visible", "Hide / show ECurve object", "", "Hides the ECurve object in the view (or shows it again).", Callable(load(PATH), "_toggle_shown").bind(ed), has),
			_m(ed, "m_bind_auto", "Auto-bind to the skeleton", "", "Skins the ECurve object to the character's skeleton: each vertex to its nearest bones.", "bind_part", [], has and ed.has_method("_can_bind") and bool(ed.call("_can_bind"))),
			_m(ed, "unlock", "Unbind", "", "Lets the ECurve object go of the skeleton: it stays where it's drawn now.", "unbind_part", [], has and (part as Node).has_meta("bound_part")),
		])
		gs.append(_actions(ct, ["toolbar", "layers_object"], "object"))
	gs.append(_object_view_items(ct))
	gs.append([
		_m(ed, "m_move_smart", "Smart axis move", "", "Dragging the selection moves it along its own axis the drag goes.", "set_move_mode", ["smart"], str(ed.get("move_mode")) != "smart"),
		_m(ed, "m_move_persp", "Perspective move", "", "Dragging the selection moves it over the plane you're looking at, snapping to its axes.", "set_move_mode", ["perspective"], str(ed.get("move_mode")) != "perspective"),
		(_m(ed, "m_gizmo", "Hide the gizmo" if bool(ed.get("gizmo_on")) else "Show the gizmo", "ec_gizmo", "The move / turn / scale handles on the selection (lit when on).", "toggle_gizmo")
			+ [bool(ed.get("gizmo_on"))]) if ed.has_method("toggle_gizmo") else [],
		_m(ed, "m_frame", "Frame selected", "ec_frame_selected", "Centres the view on the selection.", "frame_selected"),
		_m(ed, "m_frame_all", "Frame all", "ec_frame_all", "The whole model in view.", "frame_all"),
		_it("m_front", "Front view", "ec_view_front", "From the front.", Callable(ed.get("view"), "set_view").bind("front"), true),
		_it("m_side", "Side view", "ec_view_side", "From the right side.", Callable(ed.get("view"), "set_view").bind("side"), true),
		_it("m_top", "Top view", "ec_view_top", "From above.", Callable(ed.get("view"), "set_view").bind("top"), true),
		_it("m_ortho", "Perspective / orthographic", "ec_ortho", "Flat or in perspective.", Callable(load(PATH), "_toggle_ortho").bind(ed), true),
		_view_mode_item(ed, "visible", "Rendered view", "rendered", "The model with its materials and lights (lit when on)."),
		_view_mode_item(ed, "m_cv_ol_solid", "Solid view", "solid", "The model's shape alone: white surfaces under the lights (lit when on)."),
		_view_mode_item(ed, "m_cv_wire", "Wireframe view", "wireframe", "Only the mesh's lines, seen through - no surfaces (lit when on)."),
		(_m(ed, "m_cv_wire", "Wireframe on top", "ec_wire", "The mesh's lines drawn over the model (lit when on).", "toggle_wire") + [bool(ed.get_meta("wire_on", false))]) if ed.has_method("wire_on") and ed.has_method("toggle_wire") else [],
		_it("annotate", "Annotate", "ec_annotate", "Draw notes in the view with the mouse: left-drag draws, right-drag erases, Esc stops (lit when on). Saved with the model.",
			Callable(load("res://scripts/editor/mesh/annotate.gd"), "toggle").bind(ed), ed.get("view") != null) + [bool(ed.get_meta("annotate_on", false))],
		_it("paint", "Annotation colour", "", "The colour annotation strokes are drawn in - a colour picker (and Recolour all for the ones drawn).",
			Callable(load("res://scripts/editor/mesh/annotate.gd"), "pick_color").bind(ed), ed.get("view") != null),
		_it("delete", "Annotations: clear", "", "Every annotation stroke removed (one undo step).",
			Callable(load("res://scripts/editor/mesh/annotate.gd"), "clear").bind(ed), not load("res://scripts/editor/mesh/annotate.gd").strokes(ed).is_empty()),
		_it("screenshot", "Screenshot of the view", "ec_screenshot", "The view as it is now saved as a PNG picture (in the game's screenshots folder; its path is shown).",
			Callable(load("res://scripts/editor/mesh/view_shot.gd"), "take").bind(ed), ed.get("view") != null),
		(_it("m_cv_wire", "Hide edges behind the geometry", "", "Edit mode's edges and vertices hidden where the geometry covers them (lit when on); off - drawn over everything.",
			Callable(ct, "set_occlude").bind(not bool(ct.call("occlude_on"))), true) + [bool(ct.call("occlude_on"))]) if ct != null and ct.has_method("occlude_on") else [],
	])
	return gs.map(func(g): return (g as Array).filter(func(it): return not (it as Array).is_empty()))


## Symmetry X / Y / Z (lit when on) and Symmetrize - off the top toolbar, here (the user, 2026-12-10: "move symmetry
## buttons from top toolbar to right click menu").
static func _symmetry(ed: Control) -> Array:
	var out: Array = []
	var sym: Variant = ed.get("sym")
	if not sym is Array:
		return out
	for a in 3:
		out.append(_it("m_sym_" + "xyz"[a], "Symmetry " + "XYZ"[a], "", "Edits mirror across the %s axis: what you do to a point is done to its twin on the other side." % "XYZ"[a],
			Callable(load(PATH), "_toggle_sym").bind(ed, a), true) + [bool((sym as Array)[a])])
	if ed.has_method("symmetrize"):
		out.append(_it("m_symmetrize", "Symmetrize", "", "Copies the side you've changed onto the other; the axis is the first symmetry axis turned on (X if none).",
			Callable(load(PATH), "_symmetrize").bind(ed), true))
	return out


static func _toggle_sym(ed: Control, a: int) -> void:
	var sym: Array = ed.get("sym")
	sym[a] = not sym[a]
	var bs: Variant = ed.get("_sym_btns")
	if bs is Array and a < (bs as Array).size() and is_instance_valid(bs[a]):
		(bs[a] as Button).set_pressed_no_signal(sym[a])
	if ed.has_method("_say"):
		ed.call("_say", "Symmetry %s %s." % ["XYZ"[a], "on" if sym[a] else "off"])


static func _symmetrize(ed: Control) -> void:
	ed.call("symmetrize", ed.call("_sym_axis"), true, true)


## The top toolbar's buttons the right-click menu has too (by their names): hidden there (the user, 2026-12-10:
## "anything that appears in right click menu does not need to be also in top toolbar").
static func twin_titles(ed: Control) -> Dictionary:
	var out := {"Symmetry X": true, "Symmetry Y": true, "Symmetry Z": true, "Symmetrize": true}
	for g in groups(ed, Vector2.ZERO):
		for it in g:
			out[str(it[1])] = true
	return out


static func is_twin(title: String, titles: Dictionary) -> bool:
	if title == "" or titles.has(title):
		return title != ""
	for t: String in titles:
		if t.begins_with(title + " ") or (title == "Weapons" and t.ends_with(" weapons")):
			return true
	return false


static func _toggle_shown(ed: Control) -> void:
	var p: Variant = ed.get("part")
	if p is Node3D and is_instance_valid(p):
		(p as Node3D).visible = not (p as Node3D).visible
		if ed.has_method("_fill_parts"):
			ed.call("_fill_parts")
		ed.get("view").call("request")


## A viewport shading mode's item (lit when it's the one on); none without a view that has them.
## Object view's row: the selected ECurve objects drawn as wireframe, solid or rendered - each object its own, whatever
## the view's shading (object_display.gd); the one they all are lit.
static func _object_view_items(ct: Object) -> Array:
	if ct == null or not ct.has_method("set_display") or not ct.has_method("view_targets") or (ct.call("view_targets") as Array).is_empty():
		return []
	var out: Array = []
	for m in [["m_cv_wire", "wire", "Object: wireframe", "The selected objects drawn as their lines alone, seen through - the rest as the view shows them (lit when they are)."],
			["m_cv_ol_solid", "solid", "Object: solid", "The selected objects drawn plain white under the lights - their shape alone (lit when they are)."],
			["visible", "rendered", "Object: rendered", "The selected objects drawn with their materials, as the game shows them (lit when they are)."]]:
		out.append(_it(m[0], m[2], "", m[3], Callable(ct, "set_display").bind(m[1]), true) + [bool(ct.call("display_is", m[1]))])
	if ct.has_method("pick_wire_color"):
		out.append(_it("paint", "Object: wire colour", "", "The colour of the selected objects' lines when they're drawn as a wireframe - a colour picker, shown live.",
			Callable(ct, "pick_wire_color"), true))
	return out


static func _view_mode_item(ed: Control, icon: String, name: String, mode: String, tip: String) -> Array:
	var v: Object = ed.get("view")
	if v == null or not v.has_method("set_view_mode"):
		return []
	return _it(icon, name, "", tip, Callable(load(PATH), "_set_view_mode").bind(ed, mode), true) + [str(v.call("view_mode")) == mode]


## The viewport's shading set, and Edit mode's cage drawn again for it (the wireframe mode's is see-through).
static func _set_view_mode(ed: Control, mode: String) -> void:
	ed.get("view").call("set_view_mode", mode)
	var ct: Object = ed.get("curve_tools")
	if ct != null:
		if ct.has_method("_occ_prune"):
			ct.call("_occ_prune", {})   # (the cage's hidden-behind overlays made again as the mode wants)
		var l: Variant = ct.get("layer")
		if l is CanvasItem:
			(l as CanvasItem).queue_redraw()
	if ed.has_method("_say"):
		ed.call("_say", "View: %s." % mode)


static func _toggle_ortho(ed: Control) -> void:
	var v: Object = ed.get("view")
	v.set("ortho", not bool(v.get("ortho")))
	v.call("update_camera")


## The menu at `at` (the view's point), unrolling from there. In Object mode the object under the mouse picked first.
static func open(ed: Control, at: Vector2) -> PopupPanel:
	var ct: Object = ed.get("curve_tools")
	if str(ed.get("mode")) == "object" and not (ct != null and bool(ct.get("ec_edit"))):
		var p: Variant = ed.call("_pick_part", at)
		if p != null and not p in (ed.call("selected_parts") as Array):
			ed.call("select_part", p)
	return popup_at(ed, groups(ed, at), (ed.get("view") as Control).get_global_rect().position + at)


## The shared menu (Morpheas's viewport and the game's asset menu): `groups` ([[item...]...], an item as _it makes
## it) in the same panels and fold, unrolling from `pos` (in `ed`'s viewport); `ed` is any Control - the menu node is
## its member `_menu`, or, with none, its meta "_menu".
static func popup_at(ed: Control, groups: Array, pos: Vector2) -> PopupPanel:
	var old: Variant = _menu_of(ed)
	if old is PopupPanel and is_instance_valid(old):
		(old as Node).queue_free()
	var menu := PopupPanel.new()
	menu.name = "MeshMenu"
	if ed.get("_menu") != null or "_menu" in ed:
		ed.set("_menu", menu)
	else:
		ed.set_meta("_menu", menu)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	menu.add_child(box)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 4)
	page.name = "Page"
	box.add_child(page)
	_page(ed, page, groups)
	ed.add_child(menu)
	var dark: StyleBox = menu.get_theme_stylebox("panel").duplicate()   # (darker behind the categories' panels - the
	if "bg_color" in dark:                                              # user, 2026-12-10: "darken the background")
		var bc: Color = dark.get("bg_color")
		dark.set("bg_color", Color(bc.darkened(0.6), maxf(bc.a, 0.97)))
	if "light" in dark:
		dark.set("light", 0.0)   # (no lift toward the border's colour at the top)
	if "border_color" in dark:   # (its border: the reference frame, drawn round the content below)
		dark.set("border_color", Color(0, 0, 0, 0))
	if "accent" in dark:
		dark.set("accent", Color(0, 0, 0, 0))
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		dark.set_content_margin(side, 14.0)
	box.draw.connect(func():   # (the frame out at the panel's own edge - the box sits inside the margins)
		box.draw_set_transform(Vector2.ZERO)
		load(PATH).call("_frame", box, Rect2(Vector2(-14, -14), box.size + Vector2(28, 28)), false))
	menu.add_theme_stylebox_override("panel", dark)
	# (where it fits: its size measured, then kept inside the window - shifted left / up from the edges)
	var sz := Vector2(menu.get_contents_minimum_size())
	var win := ed.get_viewport().get_visible_rect().size
	pos.x = clampf(pos.x, 4.0, maxf(4.0, win.x - sz.x - 4.0))
	pos.y = clampf(pos.y, 4.0, maxf(4.0, win.y - sz.y - 4.0))
	menu.popup(Rect2i(Vector2i(pos), Vector2i(sz)))
	var S: GDScript = load(PATH)
	Callable(S, "_fit").call_deferred(ed)   # (again with its real size, once it's laid out)
	menu.popup_hide.connect(Callable(S, "_hidden").bind(ed, menu))
	# (a glint running round its edge - on the panel's own border, out past the content's margins)
	var shine: Control = load("res://scripts/ui/edge_shine.gd").call("add_to", menu)
	var sb := menu.get_theme_stylebox("panel")
	if sb and shine:
		shine.set("inset", 1.5 - sb.get_margin(SIDE_LEFT))
	Callable(S, "_unroll").call_deferred(ed, menu)   # (unfolds from where you clicked, once it has its size)
	return menu


## One page: its groups sorted into categories (MENU_CATS) - each a row: its name, its icons. Only what can run now.
static func _page(ed: Control, box: VBoxContainer, groups: Array) -> void:
	var by_cat := {}
	for g in groups:
		for it in g:
			if not bool(it[5]):
				continue
			var c := cat(str(it[1]))
			if not by_cat.has(c):
				by_cat[c] = []
			(by_cat[c] as Array).append(it)
	if by_cat.has("Merge & delete"):   # (Delete, Dissolve, Merge - the user's order, 2026-12-10)
		var rank := func(it: Array) -> int:
			var nm := str(it[1])
			for i in MERGE_ORDER.size():
				if nm.begins_with(MERGE_ORDER[i]):
					return i
			return MERGE_ORDER.size()
		(by_cat["Merge & delete"] as Array).sort_custom(func(a, b): return rank.call(a) < rank.call(b))
	var grid := VBoxContainer.new()   # (each category a panel of its own - the user, 2026-12-10: "enclose each category in
	grid.name = "Categories"          # the right click menu in its own panel")
	grid.add_theme_constant_override("separation", 6)
	box.add_child(grid)
	var S: GDScript = load(PATH)
	for c in MENU_CATS.map(func(e): return e[0]) + ["Other"]:
		if not by_cat.has(c):
			continue
		var pan := PanelContainer.new()
		pan.name = "Panel_" + str(c).validate_node_name()
		var sb := StyleBoxFlat.new()   # (its fill; the frame drawn below)
		sb.bg_color = Color(0, 0, 0, 0)   # (the fill is the frame's gradient, drawn below)
		sb.set_content_margin_all(6)
		pan.add_theme_stylebox_override("panel", sb)
		pan.draw.connect(Callable(load(PATH), "_panel_frame").bind(pan))
		grid.add_child(pan)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		pan.add_child(line)
		var l := Label.new()
		l.name = "Cat_" + str(c).validate_node_name()
		l.text = c
		l.add_theme_font_size_override("font_size", 14)
		l.modulate = Color(1, 1, 1, 0.65)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		l.custom_minimum_size = Vector2(118, 36)   # (one width: the panels' buttons start in one column)
		line.add_child(l)
		var row := HFlowContainer.new()
		row.custom_minimum_size.x = 8 * 40
		row.add_theme_constant_override("h_separation", 4)
		row.add_theme_constant_override("v_separation", 4)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(row)
		for it in by_cat[c]:
			var b := Button.new()
			b.icon = EditorIcons.get_icon(it[0])
			IconAnim.attach(b, it[0])
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.custom_minimum_size = Vector2(36, 36)
			b.focus_mode = Control.FOCUS_NONE
			b.tooltip_text = EditorIcons.tip(it[1], it[2], it[3])
			b.name = "Menu_" + str(it[1]).validate_node_name()
			b.pressed.connect(Callable(S, "_pressed").bind(ed, it[4]))
			if it.size() > 6 and bool(it[6]):   # (what the selection already is: lit, as a pressed toggle)
				b.toggle_mode = true
				b.set_pressed_no_signal(true)
				b.name += "_On"
			row.add_child(b)


## A category panel's look (2026-12-10: the user's picks - "brighten", "more orange", "a gradient ... more blue", left to
## right; "more futuristic lines"): a gradient fill from the orange (left) to a blue (right), a faint outline with cut
## corners, bright brackets on the corners, a lit bar down the left, ticks along the top.
static func _panel_frame(pan: Control) -> void:
	var r := Rect2(Vector2(0.5, 0.5), pan.size - Vector2.ONE)
	var cut := 7.0
	var arm := 14.0
	var x0 := r.position.x
	var y0 := r.position.y
	var x1 := r.end.x
	var y1 := r.end.y
	var shape := PackedVector2Array([Vector2(x0 + cut, y0), Vector2(x1 - cut, y0), Vector2(x1, y0 + cut), Vector2(x1, y1 - cut),
		Vector2(x1 - cut, y1), Vector2(x0 + cut, y1), Vector2(x0, y1 - cut), Vector2(x0, y0 + cut)])
	var warm := Color(NeonTheme.BG_LIGHT.lightened(0.12).lerp(Color(0.55, 0.26, 0.04), 0.45), 0.95)
	var cool := Color(0.07, 0.17, 0.36, 0.95)
	var cols := PackedColorArray()
	for q in shape:
		cols.append(warm.lerp(cool, clampf((q.x - x0) / maxf(1.0, x1 - x0), 0.0, 1.0)))
	pan.draw_polygon(shape, cols)
	var loop := shape.duplicate()
	loop.append(shape[0])
	pan.draw_polyline(loop, Color(NeonTheme.CYAN, 0.28), 1.0, true)
	var lit := Color(NeonTheme.CYAN, 0.95)
	for cn in [[Vector2(x0, y0), 1.0, 1.0], [Vector2(x1, y0), -1.0, 1.0], [Vector2(x1, y1), -1.0, -1.0], [Vector2(x0, y1), 1.0, -1.0]]:
		var o: Vector2 = cn[0]
		var sx: float = cn[1]
		var sy: float = cn[2]
		pan.draw_polyline(PackedVector2Array([o + Vector2(0, sy * (cut + arm)), o + Vector2(0, sy * cut), o + Vector2(sx * cut, 0), o + Vector2(sx * (cut + arm), 0)]), lit, 1.5, true)
	pan.draw_line(Vector2(x0 + 2.5, y0 + cut + arm + 4.0), Vector2(x0 + 2.5, y1 - cut - arm - 4.0), Color(NeonTheme.CYAN, 0.6), 2.0)
	for i in 5:
		var tx := x1 - cut - arm - 10.0 - i * 6.0
		if tx > x0 + cut + arm + 10.0:
			pan.draw_line(Vector2(tx, y0 + 2.5), Vector2(tx - 3.0, y0 + 2.5), Color(NeonTheme.CYAN, 0.7 - i * 0.1), 1.5)


## The right-click menu's border, drawn as the user's reference (2026-12-10: "use that reference for the border of the
## right click menu" - a glowing orange outer line, its corners cut, the top and bottom stepping in along their middles and
## the sides along theirs; a cyan line just inside it, broken in places; orange hazard stripes at the top right and the
## bottom left) in `r0` (all of `pan` by default), over a fill (`fill`: the orange-to-blue gradient) or none.
static func _frame(pan: Control, r0 := Rect2(), fill := true) -> void:
	if r0.size == Vector2.ZERO:
		r0 = Rect2(Vector2.ZERO, pan.size)
	var o0 := r0.position
	var w := r0.size.x
	var h := r0.size.y
	var cut := minf(9.0, h * 0.22)    # (the corners' cut)
	var step := minf(4.0, h * 0.08)   # (how far the middles step in)
	var outer := _frame_shape(Rect2(o0 + Vector2(1.5, 1.5), Vector2(w - 3.0, h - 3.0)), cut, step)
	var inner := _frame_shape(Rect2(o0 + Vector2(5.5, 5.5), Vector2(w - 11.0, h - 11.0)), maxf(2.0, cut - 3.0), step)
	# the fill
	var warm := Color(NeonTheme.BG_LIGHT.lightened(0.12).lerp(Color(0.55, 0.26, 0.04), 0.45), 0.95)
	var cool := Color(0.07, 0.17, 0.36, 0.95)
	var cols := PackedColorArray()
	for q in outer:
		cols.append(warm.lerp(cool, clampf((q.x - o0.x) / maxf(1.0, w), 0.0, 1.0)))
	if fill:
		pan.draw_polygon(outer, cols)
	# the orange line: a glow under it, the line, a darker edge outside
	var orange := Color(1.0, 0.62, 0.08)
	var loop := outer.duplicate()
	loop.append(outer[0])
	pan.draw_polyline(loop, Color(orange, 0.18), 6.0, true)
	pan.draw_polyline(loop, Color(orange, 0.35), 3.5, true)
	pan.draw_polyline(loop, orange, 1.6, true)
	# the cyan line inside, broken: three runs of it (the top's middle, round the right, the bottom-left corner)
	var cyan := Color(0.2, 0.95, 1.0)
	var n := inner.size()
	for run in [[1, 4], [5, 8], [n - 3, n + 1]]:
		var pts := PackedVector2Array()
		for i in range(int(run[0]), int(run[1]) + 1):
			pts.append(inner[posmod(i, n)])
		pan.draw_polyline(pts, Color(cyan, 0.3), 3.5, true)
		pan.draw_polyline(pts, cyan, 1.4, true)
	# the hazard stripes
	var sh := minf(6.0, h * 0.14)
	for c in [[o0 + Vector2(w - cut - 12.0, 5.0), -1.0], [o0 + Vector2(cut + 12.0, h - 5.0 - sh), 1.0]]:
		var at: Vector2 = c[0]
		for i in 4:
			var x: float = at.x + float(c[1]) * i * 7.0
			pan.draw_colored_polygon(PackedVector2Array([Vector2(x, at.y + sh), Vector2(x + 3.0, at.y), Vector2(x + 6.0, at.y), Vector2(x + 3.0, at.y + sh)]), Color(orange, 0.9))


## The frame's outline in `r`: corners cut by `cut`, the top's and bottom's middle thirds stepped in by `step`, the sides'
## middle halves too (when it's tall enough). Clockwise from the top-left corner.
static func _frame_shape(r: Rect2, cut: float, step: float) -> PackedVector2Array:
	var x0 := r.position.x
	var y0 := r.position.y
	var x1 := r.end.x
	var y1 := r.end.y
	var w := r.size.x
	var hh := r.size.y
	var a := x0 + w * 0.33
	var b := x0 + w * 0.66
	var pts := PackedVector2Array([Vector2(x0 + cut, y0), Vector2(a, y0), Vector2(a + step, y0 + step), Vector2(b - step, y0 + step),
		Vector2(b, y0), Vector2(x1 - cut, y0), Vector2(x1, y0 + cut)])
	if hh > 40.0:
		pts.append_array([Vector2(x1, y0 + hh * 0.3), Vector2(x1 - step, y0 + hh * 0.3 + step), Vector2(x1 - step, y1 - hh * 0.3 - step), Vector2(x1, y1 - hh * 0.3)])
	pts.append_array([Vector2(x1, y1 - cut), Vector2(x1 - cut, y1), Vector2(b, y1), Vector2(b - step, y1 - step), Vector2(a + step, y1 - step),
		Vector2(a, y1), Vector2(x0 + cut, y1), Vector2(x0, y1 - cut)])
	if hh > 40.0:
		pts.append_array([Vector2(x0, y1 - hh * 0.3), Vector2(x0 + step, y1 - hh * 0.3 - step), Vector2(x0 + step, y0 + hh * 0.3 + step), Vector2(x0, y0 + hh * 0.3)])
	pts.append(Vector2(x0, y0 + cut))
	return pts


static func _menu_of(ed: Object) -> Variant:
	var m: Variant = ed.get("_menu")
	return m if m != null else (ed.get_meta("_menu") if ed.has_meta("_menu") else null)


static func _pressed(ed: Control, cb: Callable) -> void:
	var m: Variant = _menu_of(ed)
	if m is PopupPanel and is_instance_valid(m) and (m as Window).visible:
		(m as Window).hide()   # (folds shut as the tool starts - _hidden)
	if cb.is_valid():
		cb.call()


## The category a tool named `name` is in.
static func cat(name: String) -> String:
	for e in MENU_CATS:
		for k: String in e[1]:
			if name.begins_with(k):
				return e[0]
	return "Other"


## The menu kept inside the window, by its real size.
static func _fit(ed: Control) -> void:
	var m: Variant = _menu_of(ed) if is_instance_valid(ed) else null
	if not (m is PopupPanel) or not is_instance_valid(m) or not (m as Window).visible:
		return
	var w := m as Window
	w.reset_size()
	var win := ed.get_viewport().get_visible_rect().size
	var p := Vector2(w.position)
	var sz := Vector2(w.size)
	p.x = clampf(p.x, 4.0, maxf(4.0, win.x - sz.x - 4.0))
	p.y = clampf(p.y, 4.0, maxf(4.0, win.y - sz.y - 4.0))
	w.position = Vector2i(p)


## (opening) A window can't be drawn smaller than what's in it - so a stand-in panel in its look and place unrolls down
## from the top while the menu's own panel waits see-through and its icons fold open row by row and fade in.
static func _unroll(ed: Control, m: PopupPanel) -> void:
	if not is_instance_valid(ed) or not is_instance_valid(m) or not m.visible:
		return
	_fit(ed)
	var sb := m.get_theme_stylebox("panel")
	var box: Control = m.get_child(0) as Control if m.get_child_count() > 0 else null
	var clear := StyleBoxEmpty.new()   # (see-through with the panel's own margins: the content keeps its size - no resize
	if sb:                             # as it opens, the user, 2026-12-10)
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			clear.set_content_margin(side, sb.get_margin(side))
	m.add_theme_stylebox_override("panel", clear)
	m.set_meta("own_panel", sb)   # (put back at the end - the darker style, not the theme's)
	var ghost := Panel.new()
	ghost.name = "MenuFoldIn"
	ghost.top_level = true
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if sb:
		ghost.add_theme_stylebox_override("panel", sb)
	ghost.position = Vector2(m.position)
	ghost.size = Vector2(m.size.x, 4)
	ed.add_child(ghost)
	var h := float(m.size.y)
	if box:
		box.pivot_offset = Vector2.ZERO
		box.scale = Vector2(1, 0.02)
		box.modulate.a = 0.0
	var S: GDScript = load(PATH)
	var ids := [ghost.get_instance_id(), m.get_instance_id(), box.get_instance_id() if box else 0]
	var tw := ghost.create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(Callable(S, "_unroll_step").bind(ids, h), 0.0, 1.0, 0.5)
	tw.tween_callback(Callable(S, "_unroll_end").bind(ids))


static func _unroll_step(f: float, ids: Array, h: float) -> void:
	var ghost := instance_from_id(ids[0]) as Control
	var m := instance_from_id(ids[1]) as Window
	var box := instance_from_id(ids[2]) as Control if int(ids[2]) != 0 else null
	if ghost:
		ghost.size = Vector2(ghost.size.x, maxf(4.0, h * f))
		if m:
			ghost.position = Vector2(m.position)
	if box:
		box.scale = Vector2(1, maxf(0.02, f))
		box.modulate.a = clampf(f * 1.5 - 0.3, 0.0, 1.0)


static func _unroll_end(ids: Array) -> void:
	var m := instance_from_id(ids[1]) as Window
	if m:
		var own: Variant = m.get_meta("own_panel", null)
		if own is StyleBox:
			m.add_theme_stylebox_override("panel", own)
		else:
			m.remove_theme_stylebox_override("panel")
	var box := instance_from_id(ids[2]) as Control if int(ids[2]) != 0 else null
	if box:
		box.scale = Vector2.ONE
		box.modulate.a = 1.0
	var ghost := instance_from_id(ids[0]) as Node
	if ghost:
		ghost.queue_free()


## (closed - a tool picked, a click elsewhere, Esc) its fold played by a stand-in rolling up and fading, then gone.
static func _hidden(ed: Control, m: PopupPanel) -> void:
	if not is_instance_valid(m) or m.has_meta("closing") or m.is_queued_for_deletion() or not is_instance_valid(ed):
		return
	m.set_meta("closing", true)
	var ghost := Panel.new()
	ghost.name = "MenuFoldOut"
	ghost.top_level = true
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := m.get_theme_stylebox("panel")
	if sb:
		ghost.add_theme_stylebox_override("panel", sb)
	ghost.position = Vector2(m.position)
	ghost.size = Vector2(m.size)
	ed.add_child(ghost)
	var tw := ghost.create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_method(Callable(load(PATH), "_fold_step").bind(ghost.get_instance_id(), float(m.size.y)), 1.0, 0.0, 0.4)
	tw.tween_callback(ghost.queue_free)


static func _fold_step(f: float, gid: int, h: float) -> void:
	var ghost := instance_from_id(gid) as Control
	if ghost:
		ghost.size = Vector2(ghost.size.x, maxf(4.0, h * f))
		ghost.modulate.a = clampf(f * 1.4, 0.0, 1.0)
