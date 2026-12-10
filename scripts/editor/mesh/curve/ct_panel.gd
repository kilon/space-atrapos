@abstract
extends "res://scripts/editor/mesh/curve/ct_view.gd"
## CurveTools 10/11 - the tab: the SOLID box, the recipe editor, the overview tree, parts (groups), the overview's menu.
## CurveTools is one class in a chain of files, each extending the one before (scripts/editor/mesh/curve/):
## ct_base < ct_solids < ct_ecurve < ct_bake < ct_pick < ct_input < ct_ops < ct_mesh_ops < ct_view < ct_panel
## < curve_tools.gd - the class the editor makes and calls. A function may call any in its own file or below;
## one defined higher up but called lower down is declared @abstract at the end of ct_base.

## A setting of the selected solid changed (`key`: value / segs) - it's made again; one undo step.
func set_spec(key: String, v: float) -> void:
	var p: MeshInstance3D = ed.part
	var old := part_spec()
	if old.is_empty() or is_equal_approx(float(old.get(key, 0.0)), v):
		return
	var new := old.duplicate(true)
	new[key] = int(v) if key == "segs" else v
	var apply := func(spec: Dictionary):
		if is_instance_valid(p):
			p.set_meta("curve_solid", spec)
			refresh_solids()
			_refresh_panel()
	apply.call(new)
	ed._push("ECurve object " + key, apply.bind(old), apply.bind(new))


## The selected solid made a plain mesh: its curves no longer change it (one undo step).
func unlink_part() -> void:
	var p: MeshInstance3D = ed.part
	var old := part_spec()
	if old.is_empty():
		return
	var key: String = p.get_meta("curve_solid_key", "")
	p.remove_meta("curve_solid")
	p.set_meta(ed.MESH_OBJECT, true)
	ed._push("Convert to mesh", func():
		p.set_meta("curve_solid", old)
		p.set_meta("curve_solid_key", key)
		p.remove_meta(ed.MESH_OBJECT)
		_refresh_panel(), func():
		p.remove_meta("curve_solid")
		p.set_meta(ed.MESH_OBJECT, true)
		_refresh_panel())
	ed._say("%s is a mesh object now: its edges no longer change it - Tab edits its vertices, edges and faces as a mesh." % p.name)
	_refresh_panel()


## The right-click menu's Convert to mesh for ECurve object `p`: unlink_part on it.
func convert_item(p: MeshInstance3D) -> Array:
	return ["m_to_mesh", "Convert to mesh", "", "The ECurve object made a mesh object: it stops following its edges - Tab edits its vertices,\nedges and faces as a mesh (extrude, inset, knife, loop cut...). Undo brings the link back.",
		func():
			ed.select_part(p)
			unlink_part(), p != null and is_instance_valid(p) and p.has_meta("curve_solid")]


## Mesh object `p` (none: the selected one) made an ECurve object: its edges traced into curves, in the
## background (as an imported model's are) - then Tab edits it by its edges.
func make_ecurve(p: MeshInstance3D = null) -> void:
	if p == null:
		p = ed.part
	if not ed.is_mesh_object(p):
		return
	if ed.mode == "edit":
		ed._leave_edit(true)
	p.remove_meta(ed.MESH_OBJECT)
	p.remove_meta("ecurve_failed")
	convert_parts([p])
	ed._say("%s: being made an ECurve object (its edges traced into curves)..." % p.name)


## Mesh objects made ECurve objects, in the background (the mesh half of Morpheas's one Convert to ECurve objects -
## MorpheasModel.convert_to_ecurves): `ps` - none given: the selected ones, else every one in the model; the model
## changed (Save keeps it - nothing stored by itself).
func convert_to_ecurves(ps: Array = []) -> void:
	if ps.is_empty():
		ps = ed.sel_parts.duplicate() if not ed.sel_parts.is_empty() else ([ed.part] if ed.part != null and is_instance_valid(ed.part) else [])
		ps = ps.filter(func(p): return ed.is_mesh_object(p))
		if ps.is_empty():
			ps = ed.parts().filter(func(p): return ed.is_mesh_object(p))
	ps = ps.filter(func(p): return ed.is_mesh_object(p))
	if ps.is_empty():
		ed._say("Nothing to convert: no mesh objects here - they're ECurve objects already.")
		return
	if ed.mode == "edit":
		ed._leave_edit(true)
	for p: Node in ps:
		p.remove_meta(ed.MESH_OBJECT)
		p.remove_meta("ecurve_failed")
	convert_parts(ps)
	ed.dirty = true
	ed._update_ui()
	ed._say("%d mesh object%s being made ECurve object%s (in the background) - Save keeps them." % [ps.size(), "" if ps.size() == 1 else "s", "" if ps.size() == 1 else "s"])


## The selected solid's curves picked (to reshape them).
func pick_part_curves() -> void:
	var spec := part_spec()
	sel = []
	for id in spec_ids(spec):
		for i in curves.size():
			if int(curves[i].get("id", -1)) == int(id):
				sel.append(i)
	_refresh_panel()
	layer.queue_redraw()


# --- the recipe: every step of a solid, editable ----------------------------------------------------

## The selected solid's recipe changed to `new` (made again at once; one undo step called `what`).
func set_recipe(new: Dictionary, what: String) -> void:
	var p: MeshInstance3D = ed.part
	var old := part_spec()
	if p == null or old.is_empty() or JSON.stringify(old) == JSON.stringify(new):
		return
	var apply := func(spec: Dictionary):
		if is_instance_valid(p):
			p.set_meta("curve_solid", spec)
			refresh_solids()
			_refresh_panel()
	apply.call(new)
	ed._push(what, apply.bind(old), apply.bind(new))


## A setting `key` of the step at `path` set to `v`.
func set_node(path: Array, key: String, v: Variant) -> void:
	var spec := part_spec()
	var node := node_at(spec, path).duplicate(true)
	if node.is_empty() or node.get(key) == v:
		return
	node[key] = v
	set_recipe(with_node(spec, path, node), "ECurve object: " + key)


func _node_value(v: float, path: Array, pid := 0) -> void:
	if has_meta("recipe_rebuild") or (pid != 0 and (ed.part == null or ed.part.get_instance_id() != pid)):
		return   # (a row of another solid's recipe, going: not this one's)
	set_node(path, "value", v)


func _node_segs(v: float, path: Array, pid := 0) -> void:
	if has_meta("recipe_rebuild") or (pid != 0 and (ed.part == null or ed.part.get_instance_id() != pid)):
		return
	set_node(path, "segs", int(v))


## A curve's own height inside the step at `path` (the step's height again: its own setting dropped).
func _curve_value(v: float, path: Array, id: String) -> void:
	var node := node_at(part_spec(), path)
	var per: Dictionary = (node.get("per", {}) as Dictionary).duplicate(true) if node.get("per") is Dictionary else {}
	var o: Dictionary = per.get(id, {})
	o["value"] = v
	if absf(v - float(node.get("value", 0.0))) < 1e-6 and not o.has("both"):
		per.erase(id)
	else:
		per[id] = o
	set_node(path, "per", per)


func _curve_both(on: bool, path: Array, id: String) -> void:
	var node := node_at(part_spec(), path)
	var per: Dictionary = (node.get("per", {}) as Dictionary).duplicate(true) if node.get("per") is Dictionary else {}
	var o: Dictionary = per.get(id, {"value": float(node.get("value", 0.0))})
	o["both"] = on
	per[id] = o
	set_node(path, "per", per)


## A curve's role inside the step at `path` (0 add, 1 cut).
func _curve_role(i: int, path: Array, id: String) -> void:
	var spec := part_spec()
	var node := node_at(spec, path)
	var roles: Dictionary = (node.get("roles", {}) as Dictionary).duplicate()
	if roles.is_empty():
		for cid in node.get("ids", []):
			roles[str(int(cid))] = "add"
	roles[id] = ["add", "cut"][i]
	set_node(path, "roles", roles)


func _node_both(on: bool, path: Array) -> void:
	set_node(path, "both", on)


## The recipe tree's rows: made again when its shape changes (steps added or taken apart), else just
## their values brought up to date (so a spin box being typed into keeps its focus).
func _fill_recipe(box: VBoxContainer, spec: Dictionary) -> void:
	var shape := str(ed.part.get_instance_id()) + "|" + _recipe_shape(spec, [])
	if str(box.get_meta("shape", "")) == shape:
		_recipe_values(box, spec)
		return
	box.set_meta("shape", shape)
	set_meta("recipe_rebuild", true)   # (the old rows going: a spin box let go of says its value - not for this solid)
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	remove_meta("recipe_rebuild")
	_recipe_rows(box, spec, [], 0)
	UI.scale_fonts(box, "menu", 1.0)
	_recipe_values(box, spec)


static func _recipe_shape(spec: Dictionary, _path: Array) -> String:
	return str(spec.get("kind", ""))


func _recipe_rows(box: VBoxContainer, node: Dictionary, path: Array, depth: int) -> void:
	var kind := str(node.get("kind", ""))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 4)
	var pad := Control.new()
	pad.custom_minimum_size.x = depth * 14
	row.add_child(pad)
	var key := "/".join(path)
	var name := UI.label({"extrude": "Extrusion", "baked": "Baked", "edges": "Baked", "revolve": "Revolve", "pipe": "Pipe", "loft": "Loft", "sweep": "Sweep", "fill": "Fill"}.get(kind, kind.capitalize()), 14, UI.TEXT_DIM)
	name.custom_minimum_size.x = 64
	name.tooltip_text = "A step of this ECurve object made from %d edge%s." % [(node.get("ids", []) as Array).size(), "" if (node.get("ids", []) as Array).size() == 1 else "s"]
	if kind in ["baked", "edges"]:
		name.tooltip_text = "A baked ECurve object: shaped by its %d edges only - pick them (Pick its edges) and reshape them; it follows." % (node.get("ids", []) as Array).size()
	name.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(name)
	if kind in ["extrude", "revolve", "pipe"]:
		var sp := SpinBox.new()
		sp.min_value = {"extrude": -100.0, "revolve": 1.0, "pipe": 0.001}[kind]
		sp.max_value = {"extrude": 100.0, "revolve": 360.0, "pipe": 10.0}[kind]
		sp.step = 1.0 if kind == "revolve" else 0.001
		sp.allow_greater = kind != "revolve"
		sp.allow_lesser = kind == "extrude"
		sp.custom_minimum_size.x = 84
		sp.suffix = {"extrude": "m", "revolve": "°", "pipe": "m"}[kind]
		sp.tooltip_text = EditorIcons.tip({"extrude": "Height", "revolve": "Angle", "pipe": "Radius"}[kind], "", "This step's %s - change it any time: the ECurve object is made again at once." % {"extrude": "height (minus: the other way)", "revolve": "angle", "pipe": "radius"}[kind])
		sp.value_changed.connect(_node_value.bind(path, ed.part.get_instance_id() if ed.part else 0))
		sp.set_meta("recipe", [key, "value"])
		row.add_child(sp)
	if kind == "revolve":
		var st := SpinBox.new()
		st.min_value = 3
		st.max_value = 256
		st.custom_minimum_size.x = 70
		st.tooltip_text = EditorIcons.tip("Steps round", "", "How many steps the revolve takes for a whole turn.")
		st.value_changed.connect(_node_segs.bind(path, ed.part.get_instance_id() if ed.part else 0))
		st.set_meta("recipe", [key, "segs"])
		row.add_child(st)
	if kind == "extrude":
		var both := CheckBox.new()
		both.text = "Both ways"
		both.focus_mode = Control.FOCUS_NONE
		both.tooltip_text = EditorIcons.tip("Both ways", "", "The extrusion goes half its height each way from its edges' plane.")
		both.toggled.connect(_node_both.bind(path))
		both.set_meta("recipe", [key, "both"])
		row.add_child(both)
	box.add_child(row)
	# each of its curves' role (an extrusion or fill of several): add, or cut from the others
	if kind in ["extrude", "fill"] and (node.get("ids", []) as Array).size() >= 2:
		for id in node.get("ids", []):
			var c := curve_by_id(int(id))
			var cr := HFlowContainer.new()   # (its name, role, own height, both ways: one row)
			cr.add_theme_constant_override("h_separation", 3)
			var pad2 := Control.new()
			pad2.custom_minimum_size.x = depth * 14 + 10
			cr.add_child(pad2)
			var cl := UI.label(str(c.get("name", "Curve")) if not c.is_empty() else "(gone)", 14, UI.TEXT_DIM)
			cl.custom_minimum_size.x = 64
			cl.clip_text = true
			cl.tooltip_text = "One of the edges this step is made from."
			cl.mouse_filter = Control.MOUSE_FILTER_STOP
			cr.add_child(cl)
			var ob := OptionButton.new()
			ob.focus_mode = Control.FOCUS_NONE
			ob.add_item("Add")
			ob.add_item("Cut")
			ob.tooltip_text = EditorIcons.tip("Edge role", "", "Add: this edge's outline is part of the ECurve object. Cut: it's taken out of the others (a hole or\na bite) - one clean ECurve object, made again from its edges live. (No roles set: an edge inside\nanother is a hole, as drawn.)")
			ob.item_selected.connect(_curve_role.bind(path, str(int(id))))
			ob.set_meta("recipe", [key, "role:" + str(int(id))])
			cr.add_child(ob)
			box.add_child(cr)
			if kind == "extrude":
				# its own height and both ways (the step's till changed) - on its row
				var hr := cr
				var hs := SpinBox.new()
				hs.min_value = -100.0
				hs.max_value = 100.0
				hs.step = 0.001
				hs.allow_greater = true
				hs.allow_lesser = true
				hs.suffix = "m"
				hs.custom_minimum_size.x = 84
				hs.tooltip_text = EditorIcons.tip("Edge's height", "", "This edge's own extrusion height (minus: the other way) - the step's until you change it.\nA cut edge with its own height: a pocket that deep, or right through.")
				hs.value_changed.connect(_curve_value.bind(path, str(int(id))))
				hs.set_meta("recipe", [key, "per_value:" + str(int(id))])
				hr.add_child(hs)
				var hb := CheckBox.new()
				hb.text = "Both"
				hb.focus_mode = Control.FOCUS_NONE
				hb.tooltip_text = EditorIcons.tip("Edge both ways", "", "This edge extruded half its height each way from its plane.")
				hb.toggled.connect(_curve_both.bind(path, str(int(id))))
				hb.set_meta("recipe", [key, "per_both:" + str(int(id))])
				hr.add_child(hb)


## The recipe rows' controls showing the recipe's values (without signals).
func _recipe_values(box: VBoxContainer, spec: Dictionary) -> void:
	for c in box.find_children("*", "", true, false):
		if not c.has_meta("recipe"):
			continue
		var m: Array = c.get_meta("recipe")
		var path: Array = [] if str(m[0]) == "" else Array(str(m[0]).split("/"))
		var node := node_at(spec, path)
		match str(m[1]):
			"value": (c as SpinBox).set_value_no_signal(float(node.get("value", 0.0)))
			"segs": (c as SpinBox).set_value_no_signal(int(node.get("segs", segs)))
			"both": (c as CheckBox).set_pressed_no_signal(bool(node.get("both", false)))
			_:
				if str(m[1]).begins_with("role:"):
					var r := str((node.get("roles", {}) as Dictionary).get(str(m[1]).substr(5), "add"))
					(c as OptionButton).select(1 if r == "cut" else 0)
				elif str(m[1]).begins_with("per_"):
					var id := str(m[1]).get_slice(":", 1)
					var per: Dictionary = node.get("per", {}) if node.get("per") is Dictionary else {}
					var o: Dictionary = per.get(id, {})
					if str(m[1]).begins_with("per_value:"):
						(c as SpinBox).set_value_no_signal(float(o.get("value", node.get("value", 0.0))))
					else:
						(c as CheckBox).set_pressed_no_signal(bool(o.get("both", node.get("both", false))))


## The picked curve's own properties (its name, a circle's radius, a line's corner radius, closed) -
## changed here at any time, live: the solids made from it follow. (Several picked: set on all that
## have it.)
func build_curve_box(box: VBoxContainer) -> void:
	var cb := HFlowContainer.new()   # (name, radius / corner, closed - flowing onto as few rows as fit)
	cb.add_theme_constant_override("h_separation", 4)
	cb.add_theme_constant_override("v_separation", 1)
	var nr := HBoxContainer.new()
	nr.custom_minimum_size.x = 200
	var nl := UI.label("Name", 14, UI.TEXT_DIM)
	nr.add_child(nl)
	var name_e := LineEdit.new()
	name_e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_e.tooltip_text = EditorIcons.tip("Edge name", "Enter", "The picked edge's name.")
	name_e.text_submitted.connect(_cv_name)
	nr.add_child(name_e)
	cb.add_child(nr)
	for f in [["radius", "Radius", "The picked circles' radius (metres) - the ECurve objects made from them follow.", 0.001, 100.0],
			["corner", "Corner radius", "The picked lines', rectangles' and polygons' corners rounded by this radius (0: sharp).", 0.0, 100.0]]:
		var r := HBoxContainer.new()
		var l := UI.label(f[1], 14, UI.TEXT_DIM)
		r.add_child(l)
		var sp := SpinBox.new()
		sp.min_value = f[3]
		sp.max_value = f[4]
		sp.step = 0.001
		sp.allow_greater = true
		sp.suffix = "m"
		sp.custom_minimum_size.x = 84
		sp.tooltip_text = EditorIcons.tip(f[1], "", f[2])
		sp.value_changed.connect(_cv_radius if f[0] == "radius" else _cv_corner)
		r.add_child(sp)
		cb.add_child(r)
		_panel_btns["w_cv_" + f[0]] = sp
		_panel_btns["w_cv_" + f[0] + "_row"] = r
	var closed := CheckBox.new()
	closed.text = "Closed"
	closed.focus_mode = Control.FOCUS_NONE
	closed.tooltip_text = EditorIcons.tip("Closed", "", "The picked lines, splines and paths as loops (closed) or open.")
	closed.toggled.connect(_cv_closed)
	cb.add_child(closed)
	box.add_child(cb)
	_panel_btns["w_cv_box"] = cb
	_panel_btns["w_cv_name"] = name_e
	_panel_btns["w_cv_closed"] = closed


func _cv_name(t: String) -> void:
	if sel.is_empty() or t.strip_edges() == "":
		return
	var before := _state()
	curves[sel[0]]["name"] = t.strip_edges()
	_changed("Rename edge", before)


func _cv_radius(v: float) -> void:
	var before := _state()
	var any := false
	for i in sel:
		var c: Dictionary = curves[i]
		if str(c["kind"]) == "circle":
			var k: PackedVector3Array = (c["ctrl"] as PackedVector3Array).duplicate()
			var d := k[1] - k[0]
			k[1] = k[0] + (d.normalized() if d.length() > 1e-9 else _any_perp(c.get("n", Vector3.UP))) * maxf(v, 1e-4)
			c["ctrl"] = k
			any = true
	if any:
		_changed("Edge radius", before)


func _cv_corner(v: float) -> void:
	var before := _state()
	var any := false
	for i in sel:
		var c: Dictionary = curves[i]
		if str(c["kind"]) == "line":
			var r := PackedFloat32Array()
			r.resize((c["ctrl"] as PackedVector3Array).size())
			r.fill(maxf(v, 0.0))
			c["radii"] = r
			any = true
	if any:
		_changed("Corner radius", before)


func _cv_closed(on: bool) -> void:
	var before := _state()
	var any := false
	for i in sel:
		var c: Dictionary = curves[i]
		if str(c["kind"]) in ["line", "spline", "path"] and (c["ctrl"] as PackedVector3Array).size() >= 3 and bool(c.get("closed", false)) != on:
			c["closed"] = on
			any = true
	if any:
		_changed("Close / open edges", before)


## The CURVE box showing the first picked curve (hidden with none).
func _curve_box_values() -> void:
	var cb = _w("cv_box")
	if cb == null:
		return
	(cb as Control).visible = not sel.is_empty()
	if sel.is_empty():
		return
	var c: Dictionary = curves[sel[0]]
	var kind := str(c["kind"])
	var ne: LineEdit = _w("cv_name")
	if not ne.has_focus():
		ne.text = str(c.get("name", ""))
	var kinds := []
	for i in sel:
		kinds.append(str(curves[i]["kind"]))
	(_w("cv_radius_row") as Control).visible = "circle" in kinds
	(_w("cv_corner_row") as Control).visible = "line" in kinds
	for i in sel:
		var ci: Dictionary = curves[i]
		if str(ci["kind"]) == "circle":
			(_w("cv_radius") as SpinBox).set_value_no_signal((ci["ctrl"][0] as Vector3).distance_to(ci["ctrl"][1]))
			break
	for i in sel:
		var ci: Dictionary = curves[i]
		if str(ci["kind"]) == "line":
			var r: PackedFloat32Array = ci.get("radii", PackedFloat32Array())
			(_w("cv_corner") as SpinBox).set_value_no_signal(r[0] if not r.is_empty() else 0.0)
			break
	var cl: CheckBox = _w("cv_closed")
	cl.visible = kind in ["line", "spline", "path"]
	cl.set_pressed_no_signal(bool(c.get("closed", false)))


## The SOLID box (the selected procedural part's settings) at the top of the tab's `box`.
func build_solid_box(box: VBoxContainer) -> void:
	var _solid_box := VBoxContainer.new()
	_solid_box.add_theme_constant_override("separation", 1)
	_solid_box.add_child(EditorIcons.tipped(UI.section("RECIPE"), EditorIcons.tip("Recipe", "", "The selected ECurve object: what it's made of (its recipe - every step and edge, editable any time),\nand what you can do with it (pick its edges, bake it, make it a plain mesh).")))
	var _solid_label := UI.label("", 14, UI.TEXT_DIM)
	_solid_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_solid_box.add_child(_solid_label)
	# the recipe: every step of the solid and its settings - editable any time
	var recipe := VBoxContainer.new()
	recipe.add_theme_constant_override("separation", 2)
	_solid_box.add_child(recipe)
	_panel_btns["w_recipe"] = recipe
	var _solid_value_row := HBoxContainer.new()
	var _solid_value_label := UI.label("Height", 14, UI.TEXT_DIM)
	_solid_value_label.custom_minimum_size.x = 70
	_solid_value_row.add_child(_solid_value_label)
	var _solid_value := SpinBox.new()
	_solid_value.min_value = -100.0
	_solid_value.max_value = 100.0
	_solid_value.step = 0.001
	_solid_value.allow_greater = true
	_solid_value.allow_lesser = true
	_solid_value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_solid_value.tooltip_text = EditorIcons.tip("The ECurve object's setting", "", "An extrusion's height (minus: the other way), a revolve's angle, a pipe's radius.\nChanged, the ECurve object is made again at once from its edges.")
	_solid_value.value_changed.connect(_spec_value)
	_solid_value_row.add_child(_solid_value)
	_solid_box.add_child(_solid_value_row)
	var _solid_segs_row := HBoxContainer.new()
	var sl := UI.label("Steps", 14, UI.TEXT_DIM)
	sl.custom_minimum_size.x = 70
	_solid_segs_row.add_child(sl)
	var _solid_segs := SpinBox.new()
	_solid_segs.min_value = 3
	_solid_segs.max_value = 256
	_solid_segs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_solid_segs.tooltip_text = EditorIcons.tip("Steps round", "", "How many steps the revolve takes for a whole turn: more is smoother.")
	_solid_segs.value_changed.connect(_spec_segs)
	_solid_segs_row.add_child(_solid_segs)
	_solid_box.add_child(_solid_segs_row)
	var sb := HFlowContainer.new()
	sb.add_theme_constant_override("h_separation", 2)
	sb.add_child(ed._small("Pick its edges", EditorIcons.tip("Pick its edges", "", "Picks the edges this ECurve object is made from: drag their vertices and the ECurve object follows."), pick_part_curves))
	sb.add_child(ed._small("Bake", EditorIcons.tip("Bake", "", "Its edges worked out into new edges on its surfaces - the outlines they make together, a set\nfor each level. Reshape the new ones and the ECurve object follows. (Its modifiers stay as they are.)"), _bake_btn))
	sb.add_child(ed._small("Convert to mesh", EditorIcons.tip("Convert to mesh", "", "The ECurve object stops following its edges: a mesh object from now on - Tab edits its vertices,\nedges and faces as a mesh (editing its mesh, or applying a modifier, does this too). Undo brings the link back."), unlink_part))
	_solid_box.add_child(sb)
	_solid_box.visible = false
	box.add_child(_solid_box)
	var tr = _w("tree")
	box.move_child(_solid_box, (tr as Node).get_index() + 1 if tr and (tr as Node).get_parent() == box else 0)   # (under the overview)
	for k in [["solid_box", _solid_box], ["solid_label", _solid_label], ["solid_value_row", _solid_value_row], ["solid_value_label", _solid_value_label],
			["solid_value", _solid_value], ["solid_segs_row", _solid_segs_row], ["solid_segs", _solid_segs]]:
		_panel_btns["w_" + k[0]] = k[1]


# --- the overview: every solid and curve of the model, as a tree ----------------------------------

## The OVERVIEW at the top of the tab: the solids (each with the curves it's made from under it), the
## plain meshes, and the curves no solid uses. Click to select (Ctrl / Shift: more - solids and curves
## together: the same selection the view and the boxes below use); double-click a name to rename it;
## the eye hides or shows it.
func build_overview(box: VBoxContainer) -> void:
	box.add_child(EditorIcons.tipped(UI.section("OVERVIEW"), EditorIcons.tip("Overview", "Ctrl / Shift: more", "Every collection, ECurve object (its edges under it), mesh and edge of the model. Click a row to select it -\none or several - and edit it in the boxes below or the view; double-click a name to rename it;\nthe eye hides or shows it; right-click a row for its menu.")))
	var t := Tree.new()
	t.hide_root = true
	t.select_mode = Tree.SELECT_MULTI
	t.columns = 2
	t.set_column_expand(1, false)
	t.set_column_custom_minimum_width(1, 58)
	t.custom_minimum_size.y = 84
	t.add_theme_font_size_override("font_size", 14)
	t.tooltip_text = ""   # (each row its own tooltip - none for the list as a whole)
	t.auto_tooltip = false   # (nor Godot's own - a row's name as its tooltip, over PinTips' one)
	t.set_meta("tip_fn", func(at: Vector2) -> String: return ed.tree_tip(t, at))   # (PinTips: the row's under the mouse - rows keep theirs for it alone)
	t.multi_selected.connect(_tree_selected)
	t.item_collapsed.connect(_tree_folded)
	t.item_edited.connect(_tree_edited.bind(t))
	t.button_clicked.connect(_tree_button)
	t.allow_rmb_select = true
	t.item_mouse_selected.connect(_tree_click.bind(t))
	t.item_activated.connect(_tree_rename_row.bind(t))
	box.add_child(t)
	_panel_btns["w_tree"] = t


func _tree_sig() -> int:
	var sig := hash([sel, _unfolded().keys()])
	if ed == null or ed.model == null:
		return sig
	for g in groups():
		sig = hash([sig, g.get_instance_id(), str(g.name), g.visible])
	var selp := {}
	for q in ed.selected_parts():
		selp[q] = true   # (once - not asked again for each of ninety solids)
	for p: MeshInstance3D in ed.parts():
		sig = hash([sig, p.get_instance_id(), str(p.name), p.visible, p.has_meta("no_select"), _spec_brief(p.get_meta("curve_solid", {})), selp.has(p)])
	for c in curves:
		sig = hash([sig, c.get("id"), c.get("name"), c.get("hidden", false)])
	return sig


## A recipe as the overview sees it: its steps, kinds and curve ids - not a baked solid's mesh, edge
## points or curves as made (thousands of numbers: hashing them on every panel refresh cost ~15 ms).
static func _spec_brief(spec: Dictionary) -> int:
	# (a hash, not text: written out, ninety recipes were 7 ms a refresh)
	var out := []
	for k in spec:
		if k in ["mesh", "fv", "c0", "chains"]:
			continue
		var v = spec[k]
		out.append(k)
		out.append(_spec_brief(v) if v is Dictionary else v)
	return hash(out)


## The overview made again when what it shows changed.
func _fill_tree() -> void:
	var t = _w("tree")
	if t == null or ed.model == null:
		return
	var tree: Tree = t
	var sig := _tree_sig()
	if sig == int(tree.get_meta("sig", 0)):   # (kept on the tree: a panel built anew fills its own)
		return
	tree.set_meta("sig", sig)
	set_meta("tree_sync", true)
	var idx_of := {}
	for i in curves.size():
		idx_of[int(curves[i].get("id", -1))] = i
	set_meta("idx_of", idx_of)
	tree.clear()
	var root := tree.create_item()
	var eye_on := EditorIcons.get_icon("visible")
	var eye_off := EditorIcons.get_icon("eye_off")
	var used := {}
	var selp: Array = ed.selected_parts()
	var groups := {}
	for g in [["solids", "ECurve objects"], ["meshes", "Meshes"], ["curves", "Edges (not in an object)"]]:
		var gi := tree.create_item(root)
		gi.set_text(0, g[1])
		gi.set_meta("tip_0", {"solids": "The ECurve objects in no collection: each with the edges it's made from under it.", "meshes": "The mesh objects in no collection: edited as meshes (Tab: their vertices, edges and faces).",
			"curves": "Edges no ECurve object is made from yet."}[g[0]])   # (PinTips only - never Godot's own beside it)
		gi.set_selectable(0, false)
		gi.set_selectable(1, false)
		gi.set_custom_color(0, UI.TEXT_DIM)
		gi.set_icon(0, EditorIcons.get_icon("m_cv_ol_edge" if g[0] == "curves" else "m_cv_ol_collection"))
		gi.set_icon_modulate(0, Color(1, 1, 1, 0.55))
		groups[g[0]] = gi
	# parts (groups) first: each with its solids and meshes under it
	var gitem := {}
	for g in groups():
		var gi := tree.create_item(root, 0)
		gi.set_text(0, str(g.name))
		gi.set_meta("renamable", true)   # (renamed on a double-click only - a click picks)
		gi.set_metadata(0, {"group": g})
		gi.set_icon(0, EditorIcons.get_icon("m_cv_ol_collection"))
		gi.set_meta("tip_0", EditorIcons.tip(str(g.name), "", "A collection: a group of ECurve objects (a collection of the model - as in the Mesh tab). Click: select its ECurve objects.\nRight-click: more."))   # (PinTips only - never Godot's own beside it)
		gi.add_button(1, eye_on if g.visible else eye_off, 0, false, "")
		gi.set_meta("btip_%d" % (0), "Hide / show this collection.")
		gi.add_button(1, EditorIcons.get_icon("m_cv_ol_sel_off" if locked(g) else "m_cv_ol_sel"), 1, false, "")
		gi.set_meta("btip_%d" % (1), "Selectable or not: off - nothing in this collection (its ECurve objects, their faces, edges, vertices)\ncan be picked or let go.")
		gitem[g] = gi
	for p: MeshInstance3D in ed.parts():
		var spec: Dictionary = p.get_meta("curve_solid", {})
		var pg := group_of(p)
		var it := tree.create_item(gitem[pg] if pg and gitem.has(pg) else groups["solids" if not spec.is_empty() else "meshes"])
		it.set_text(0, str(p.name))
		it.set_meta("renamable", true)   # (renamed on a double-click only - a click picks)
		it.set_metadata(0, {"part": p})
		it.set_icon(0, EditorIcons.get_icon("m_cv_ol_solid" if not spec.is_empty() else "m_cv_ol_mesh"))
		var words := _spec_words(spec) if not spec.is_empty() else "a mesh"
		it.set_meta("tip_0", EditorIcons.tip(str(p.name), "", words.left(1).to_upper() + words.substr(1) + ".\nClick: select; double-click: rename."))   # (PinTips only - never Godot's own beside it)
		it.add_button(1, eye_on if p.visible else eye_off, 0, false, "")
		it.set_meta("btip_%d" % (0), "Hide / show this ECurve object.")
		it.add_button(1, EditorIcons.get_icon("m_cv_ol_sel_off" if locked(p) else "m_cv_ol_sel"), 1, false, "")
		it.set_meta("btip_%d" % (1), "Selectable or not: off - neither this ECurve object nor its faces, edges or vertices can be picked\nor let go.")
		if locked(p):
			it.set_custom_color(0, UI.TEXT_DIM)
		if p in selp:
			it.select(0)
		for id in spec_ids(spec):
			used[int(id)] = true
		# (a solid's edges folded away until it's opened - rows made only then: a converted character's
		# thousands of edges don't fill the overview, nor take half a second to list)
		if spec.is_empty():
			pass
		elif _unfolded().has(p.get_instance_id()):
			_tree_steps(tree, it, p, spec, [])
			it.collapsed = false
		else:
			var ph := tree.create_item(it)
			ph.set_text(0, "%d edges" % spec_ids(spec).size())
			ph.set_icon(0, EditorIcons.get_icon("m_cv_ol_edge"))
			ph.set_icon_modulate(0, Color(1, 1, 1, 0.55))
			ph.set_custom_color(0, UI.TEXT_DIM)
			ph.set_selectable(0, false)
			ph.set_metadata(0, {"fold": p})
			it.collapsed = true
	for i in curves.size():
		if used.has(int(curves[i].get("id", -1))):
			continue
		var ci := tree.create_item(groups["curves"])
		ci.set_text(0, str(curves[i].get("name", "Curve")))
		ci.set_meta("renamable", true)   # (renamed on a double-click only - a click picks)
		ci.set_metadata(0, {"curve": i})
		ci.set_icon(0, EditorIcons.get_icon("m_cv_ol_edge"))
		ci.set_meta("tip_0", "A %s. Click: pick it (Ctrl / Shift: more)." % str(curves[i]["kind"]))   # (PinTips only - never Godot's own beside it)
		ci.add_button(1, eye_off if curves[i].get("hidden", false) else eye_on, 0, false, "")
		ci.set_meta("btip_%d" % (0), "Hide / show this edge.")
		if i in sel:
			ci.select(0)
	# (as tall as its rows, no taller - 3 to 9 rows)
	var rows := 0
	var it2 := root.get_first_child()
	while it2:
		rows += 1
		it2 = it2.get_next_in_tree()
	tree.custom_minimum_size.y = clampi(rows, 3, 9) * 30 + 8
	set_meta("tree_sync", false)
	remove_meta("idx_of")


## The model's parts (groups), in tree order.
func groups() -> Array:
	if ed == null or ed.model == null:
		return []
	return ed.model.find_children("*", "Node3D", true, false).filter(func(n): return is_group(n))


## `n` moved under `to` at `index` (-1: last), keeping where it is in the world.
static func _reparent(n: Node3D, to: Node, index := -1) -> void:
	var gx := n.global_transform
	n.get_parent().remove_child(n)
	to.add_child(n)
	if index >= 0:
		to.move_child(n, mini(index, to.get_child_count() - 1))
	n.owner = to.owner if to.owner else to
	n.global_transform = gx
	for c in n.find_children("*", "", true, false):
		c.owner = n.owner


## A new part made of solids / meshes `ps` (one undo step): a group they're moved into.
func make_group(ps: Array) -> Node3D:
	ps = ps.filter(func(p): return is_instance_valid(p) and p.get_parent())
	if ps.is_empty() or ed.model == null:
		ed._say("New collection: select the ECurve objects / meshes to put in it.")
		return null
	var model: Node3D = ed.model
	var g := Node3D.new()
	g.name = ed._unique("Collection")
	_mark_group(g)
	var was := []
	for p in ps:
		was.append([p, p.get_parent(), p.get_index()])
	var do_it := func():
		model.add_child(g)
		g.owner = model
		for w in was:
			_reparent(w[0], g)
		ed._fill_parts()
		ed.select_part(ps[0])
		_refresh_panel()
	var undo_it := func():
		for k in range(was.size() - 1, -1, -1):
			_reparent(was[k][0], was[k][1], was[k][2])
		model.remove_child(g)
		ed._fill_parts()
		_refresh_panel()
	ed._do("New collection", do_it, undo_it, [g])
	ed._say("%s: %d ECurve object%s in it." % [g.name, ps.size(), "" if ps.size() == 1 else "s"])
	return g


## Part `g` taken apart: its solids / meshes back where it is (one undo step).
func ungroup(g: Node3D) -> void:
	if not is_group(g):
		return
	var parent := g.get_parent()
	var at := g.get_index()
	var kids := g.get_children().filter(func(c): return c is Node3D)
	var do_it := func():
		for c in kids:
			_reparent(c, parent)
		parent.remove_child(g)
		ed._fill_parts()
		_refresh_panel()
	var undo_it := func():
		parent.add_child(g)
		parent.move_child(g, mini(at, parent.get_child_count() - 1))
		g.owner = ed.model
		for c in kids:
			_reparent(c, g)
		ed._fill_parts()
		_refresh_panel()
	ed._do("Ungroup", do_it, undo_it, [g])


## Solids / meshes `ps` moved into part `g` (null: out of any part, to the top). One undo step.
func move_to_group(ps: Array, g: Node3D) -> void:
	var to: Node = g if g else ed.model
	var was := []
	for p in ps:
		if is_instance_valid(p) and p.get_parent() != to:
			was.append([p, p.get_parent(), p.get_index()])
	if was.is_empty():
		return
	var do_it := func():
		for w in was:
			_reparent(w[0], to)
		ed._fill_parts()
		_refresh_panel()
	var undo_it := func():
		for k in range(was.size() - 1, -1, -1):
			_reparent(was[k][0], was[k][1], was[k][2])
		ed._fill_parts()
		_refresh_panel()
	ed._do("Move to " + (str(g.name) if g else "no collection"), do_it, undo_it)


## Part `g` and what's in it deleted / duplicated (one undo step).
func delete_group(g: Node3D) -> void:
	var parent := g.get_parent()
	var at := g.get_index()
	var edges_before := _state()   # (its ECurve objects' edges go with them - undo brings them back)
	ed._do("Delete collection", func():
		parent.remove_child(g)
		drop_edges_of([g])
		if ed.part and g.is_ancestor_of(ed.part):
			ed.part = null
			ed.sel_parts = []
		ed._fill_parts()
		ed._show_part()
		_refresh_panel()
		ed.view.request(), func():
		parent.add_child(g)
		parent.move_child(g, mini(at, parent.get_child_count() - 1))
		_set_state(edges_before)
		ed._fill_parts()
		_refresh_panel()
		ed.view.request(), [g])


func duplicate_group(g: Node3D) -> void:
	var d: Node3D = g.duplicate()
	d.name = ed._unique(str(g.name))
	_mark_group(d)
	var parent := g.get_parent()
	ed._do("Duplicate collection", func():
		parent.add_child(d)
		d.owner = ed.model
		for c in d.find_children("*", "", true, false):
			c.owner = ed.model
		ed._fill_parts()
		_refresh_panel()
		ed.view.request(), func():
		parent.remove_child(d)
		ed._fill_parts()
		_refresh_panel()
		ed.view.request(), [d])


## Part `g`'s solids and meshes selected.
func select_group(g: Node3D) -> void:
	var ps := group_parts(g)
	if ps.is_empty():
		return
	ed.select_parts(ps)


## The Mesh tab's parts list's right-click menu (a part / group row): the common actions.
func parts_menu(target: Node) -> PopupMenu:
	var pm := _new_menu()
	var acts: Array = pm.get_meta("acts")
	var add := func(menu: PopupMenu, text: String, act: Callable, on := true):
		menu.add_item(text, acts.size())
		menu.set_item_disabled(menu.item_count - 1, not on)
		acts.append(act)
	if is_group(target):
		var g: Node3D = target
		add.call(pm, "Select its ECurve objects", select_group.bind(g))
		add.call(pm, "Rename", start_rename.bind(g))
		add.call(pm, "Show" if not g.visible else "Hide", _act_toggle_node.bind(g))
		add.call(pm, "Auto join its ECurve objects", func(): auto_join(g.find_children("*", "MeshInstance3D", true, false)))
		add.call(pm, "Duplicate", duplicate_group.bind(g))
		add.call(pm, "Ungroup", ungroup.bind(g))
		add.call(pm, "Delete (with its ECurve objects)", delete_group.bind(g))
	elif target is MeshInstance3D:
		var p: MeshInstance3D = target
		var sel_ps: Array = ed.selected_parts() if p in ed.selected_parts() else [p]
		add.call(pm, "Rename", start_rename.bind(p))
		add.call(pm, "Show" if not p.visible else "Hide", _act_toggle_node.bind(p))
		add.call(pm, "Duplicate", _act_part.bind(p, "duplicate"))
		add.call(pm, "Delete", _act_part.bind(p, "delete"))
		add.call(pm, "Bake (its tools into its edges)", _act_part.bind(p, "bake"), can_bake(p))
		add.call(pm, "Auto join (%s)" % ("the selected" if sel_ps.size() >= 2 else "with what meets it"), func(): auto_join(sel_ps if sel_ps.size() >= 2 else [], false, [] if sel_ps.size() >= 2 else [p]))
		add.call(pm, "Remesh (quads along its edges)", func(): remesh_solid(p), str((p.get_meta("curve_solid", {}) as Dictionary).get("kind", "")) == "edges")
		pm.add_separator()
		add.call(pm, "New collection from the selected (%d)" % sel_ps.size(), make_group.bind(sel_ps))
		var sub := PopupMenu.new()
		sub.add_theme_font_size_override("font_size", 14)
		for g in groups():
			if g != group_of(p):
				sub.add_item(str(g.name), acts.size())
				acts.append(move_to_group.bind(sel_ps, g))
		if group_of(p):
			sub.add_item("(no collection - the top)", acts.size())
			acts.append(move_to_group.bind(sel_ps, null))
		sub.id_pressed.connect(_menu_act)
		pm.add_submenu_node_item("Move to", sub)
		pm.set_item_disabled(pm.item_count - 1, sub.item_count == 0)
	return pm


func _new_menu() -> PopupMenu:
	var old = get_meta("tree_menu") if has_meta("tree_menu") else null
	if old and is_instance_valid(old):
		old.queue_free()
	var pm := PopupMenu.new()
	pm.name = "OverviewMenu"
	pm.add_theme_font_size_override("font_size", 14)
	pm.set_meta("acts", [])
	pm.id_pressed.connect(_menu_act)
	ed.add_child(pm)
	set_meta("tree_menu", pm)
	return pm


func _act_toggle_node(n: Node3D) -> void:
	n.visible = not n.visible
	ed._place_ghosts()
	ed._fill_parts()
	ed.view.request()
	_refresh_panel()


## The Mesh tab's parts list: a right click on a row - its menu.
func parts_click(_pos: Vector2, button: int, t: Tree) -> void:
	if button != MOUSE_BUTTON_RIGHT:
		return
	var it := t.get_selected()
	if it == null or not it.get_metadata(0) is Node:
		return
	parts_menu(it.get_metadata(0)).popup(Rect2i(Vector2i(t.get_global_mouse_position()), Vector2i.ZERO))


## A part / group renamed in the Mesh tab's list (double-click).
func parts_renamed(t: Tree) -> void:
	var it := t.get_edited()
	if it == null or not it.get_metadata(0) is Node:
		return
	var n: Node = it.get_metadata(0)
	var text := it.get_text(0).replace("  (mirror)", "").replace("  (bound)", "").strip_edges().validate_node_name()
	if text == "" or text == str(n.name):
		ed._fill_parts()
		return
	var old := str(n.name)
	ed._do("Rename", func(): n.name = text; ed._fill_parts(); _refresh_panel(), func(): n.name = old; ed._fill_parts(); _refresh_panel())


## Rename (the menus' Rename, F2): `target`'s row - a node in the Mesh tab's list, or a
## {"group"|"part"|"curve": ...} row in the overview - opened for typing, holding its plain name.
func start_rename(target) -> void:
	var t: Tree = ed._parts if target is Node else _w("tree")
	if t == null:
		return
	var it := _find_row(t.get_root(), target)
	if it == null or not (it.is_editable(0) or it.has_meta("renamable")):
		return
	var plain := ""
	if target is Node:
		plain = str(target.name)
	elif target.has("group"):
		plain = str(target["group"].name)
	elif target.has("part"):
		plain = str(target["part"].name)
	elif target.has("curve") and int(target["curve"]) < curves.size():
		plain = str(curves[int(target["curve"])].get("name", ""))
	var was: bool = ed._syncing
	ed._syncing = true   # (selecting the row: no list rebuilt under the typing)
	set_meta("tree_sync", true)
	it.uncollapse_tree()
	t.set_selected(it, 0)
	ed._syncing = was
	set_meta("tree_sync", false)
	it.set_text(0, plain)
	t.scroll_to_item(it)
	t.edit_selected(true)


## A row double-clicked in the overview: its name opened for typing (a collection's, a solid's, an edge's).
func _tree_rename_row(t: Tree) -> void:
	var it := t.get_selected()
	if it == null or not it.has_meta("renamable"):
		return
	var m = it.get_metadata(0)
	if not m is Dictionary:
		return
	for k in ["group", "part"]:
		if m.has(k):
			start_rename({k: m[k]})
			return
	if m.has("curve"):
		start_rename({"curve": m["curve"]} if not m.has("of") else {"curve": m["curve"], "of": m["of"], "leaf": m["leaf"]})


func _find_row(it: TreeItem, target) -> TreeItem:
	if it == null:
		return null
	var m = it.get_metadata(0)
	if target is Node:
		if m is Node and m == target:
			return it
	elif m is Dictionary:
		var same := true
		for k in target:
			if not m.has(k) or typeof(m[k]) != typeof(target[k]) or m[k] != target[k]:
				same = false
		if same:
			return it
	for c in it.get_children():
		var r := _find_row(c, target)
		if r:
			return r
	return null


## F2: the selection renamed - the part moving as one (a group) or the selected solid; in the
## overview when the Curve modeling tab is shown, else in the Mesh tab's list.
func rename_selected() -> void:
	if ed.part == null:
		return
	var ns: Array = ed.xf_nodes()
	var n: Node3D = ns[0] if ns.size() == 1 else ed.part
	if ed.curve_tab_shown():
		start_rename({"group": n} if is_group(n) else {"part": n})
	else:
		start_rename(n)


# --- the overview's right-click menu ------------------------------------------------------------

## A right click on an overview row: its menu (what fits a collection, a solid or a curve).
func _tree_click(_pos: Vector2, button: int, t: Tree) -> void:
	if button != MOUSE_BUTTON_RIGHT:
		return
	var it := t.get_selected()
	if it == null:
		return
	var m = it.get_metadata(0)
	if not m is Dictionary:
		return
	tree_menu(m).popup(Rect2i(Vector2i(t.get_global_mouse_position()), Vector2i.ZERO))


## The menu for overview row metadata `m` (made anew each time; its actions methods bound to their row).
func tree_menu(m: Dictionary) -> PopupMenu:
	var old = get_meta("tree_menu") if has_meta("tree_menu") else null
	if old and is_instance_valid(old):
		old.queue_free()
	var pm := PopupMenu.new()
	pm.name = "OverviewMenu"
	pm.add_theme_font_size_override("font_size", 14)
	var acts := []
	var item := func(menu: PopupMenu, text: String, act: Callable, on := true):
		menu.add_item(text, acts.size())
		menu.set_item_disabled(menu.item_count - 1, not on)
		acts.append(act)
	var solids := []
	for q: MeshInstance3D in ed.parts():
		if q.has_meta("curve_solid"):
			solids.append(q)
	if m.has("group") and is_instance_valid(m["group"]):
		var g: Node3D = m["group"]
		item.call(pm, "Select its ECurve objects", select_group.bind(g))
		item.call(pm, "Rename", start_rename.bind({"group": g}))
		item.call(pm, "Show" if not g.visible else "Hide", _act_toggle_node.bind(g))
		item.call(pm, "Duplicate", duplicate_group.bind(g))
		item.call(pm, "Ungroup", ungroup.bind(g))
		item.call(pm, "Delete (with its ECurve objects)", delete_group.bind(g))
	elif m.has("part") and is_instance_valid(m["part"]):
		var p: MeshInstance3D = m["part"]
		var spec: Dictionary = p.get_meta("curve_solid", {})
		var sel_ps: Array = ed.selected_parts() if p in ed.selected_parts() else [p]
		item.call(pm, "Rename", start_rename.bind({"part": p}))
		item.call(pm, "New collection from the selected (%d)" % sel_ps.size(), make_group.bind(sel_ps))
		var mv := PopupMenu.new()
		mv.add_theme_font_size_override("font_size", 14)
		for g in groups():
			if g != group_of(p):
				mv.add_item(str(g.name), acts.size())
				acts.append(move_to_group.bind(sel_ps, g))
		if group_of(p):
			mv.add_item("(no collection - the top)", acts.size())
			acts.append(move_to_group.bind(sel_ps, null))
		mv.id_pressed.connect(_menu_act)
		pm.add_submenu_node_item("Move to collection", mv)
		pm.set_item_disabled(pm.item_count - 1, mv.item_count == 0)
		item.call(pm, "Show" if not p.visible else "Hide", _act_toggle_part.bind(p))
		item.call(pm, "Duplicate", _act_part.bind(p, "duplicate"))
		item.call(pm, "Delete", _act_part.bind(p, "delete"))
		pm.add_separator()
		item.call(pm, "Pick its edges", _act_part.bind(p, "pick"), not spec.is_empty())
		item.call(pm, "Bake (into its edges)", _act_part.bind(p, "bake"), can_bake(p))
		item.call(pm, "Convert to mesh", _act_part.bind(p, "plain"), not spec.is_empty())
		var hm = ed.host.get("model") if ed.host != null and is_instance_valid(ed.host) else null
		if hm != null and hm.has_method("revert_to_procedural"):   # (Morpheas: made from a generator's part - put that back)
			if MorpheasModel.is_base(p):
				item.call(pm, "Revert back to default", func(): hm.revert_to_default(p))
			else:
				item.call(pm, "Revert back to procedural", func(): hm.revert_to_procedural(p), hm.source_of(p) != null)
	elif m.has("curve"):
		var i := int(m["curve"])
		if i >= curves.size():
			return pm
		item.call(pm, "Show" if curves[i].get("hidden", false) else "Hide", _act_curve.bind(i, "hide"))
		item.call(pm, "Pick", _act_curve.bind(i, "pick"))
		item.call(pm, "Duplicate", _act_curve.bind(i, "duplicate"))
		item.call(pm, "Delete", _act_curve.bind(i, "delete"))
		pm.add_separator()
		var of = m.get("of")
		item.call(pm, "Detach from %s" % (of.name if of and is_instance_valid(of) else "its ECurve object"), _act_detach_curve.bind(i, of, m.get("leaf", [])), of != null and is_instance_valid(of))
	pm.id_pressed.connect(_menu_act)
	pm.set_meta("acts", acts)
	ed.add_child(pm)
	set_meta("tree_menu", pm)
	return pm


## A menu's item `id` chosen: its action.
func _menu_act(id: int) -> void:
	var pm = get_meta("tree_menu") if has_meta("tree_menu") else null
	if pm == null or not is_instance_valid(pm):
		return
	var acts: Array = (pm as Node).get_meta("acts", [])
	if id >= 0 and id < acts.size():
		(acts[id] as Callable).call()


func _act_toggle_part(p: MeshInstance3D) -> void:
	p.visible = not p.visible
	ed._place_ghosts()
	ed._fill_parts()
	ed.view.request()
	_refresh_panel()


func _act_part(p: MeshInstance3D, what: String) -> void:
	ed.select_part(p)
	match what:
		"duplicate": ed.duplicate_part()
		"delete": ed.delete_part()
		"pick": pick_part_curves()
		"plain": unlink_part()
		"bake": bake_solid(p)


func _act_curve(i: int, what: String) -> void:
	if i >= curves.size():
		return
	match what:
		"hide":
			var before := _state()
			curves[i]["hidden"] = not curves[i].get("hidden", false)
			_changed("Hide edge" if curves[i]["hidden"] else "Show edge", before)
		"pick":
			select(i)
		"duplicate":
			select(i)
			duplicate_selected()
		"delete":
			select(i)
			delete_selected()


## Curve `i` taken out of solid `p`'s recipe: it keeps its other curves; a solid's last own curve can't (delete
## the solid instead).
func _act_detach_curve(i: int, p, leaf: Array) -> void:
	if p == null or not is_instance_valid(p):
		return
	ed.select_part(p)
	var spec := part_spec()
	var node := node_at(spec, leaf)
	var id := int(curves[i].get("id", -1))
	var ids: Array = (node.get("ids", []) as Array).duplicate()
	if ids.size() > 1:
		ids.erase(id)
		ids = ids.filter(func(x): return int(x) != id)
		var n2 := node.duplicate(true)
		n2["ids"] = ids
		for k in ["roles", "per"]:
			if n2.get(k) is Dictionary:
				(n2[k] as Dictionary).erase(str(id))
		set_recipe(with_node(spec, leaf, n2), "Detach edge")
	else:
		ed._say("%s is the only edge %s is made from - delete the ECurve object instead." % [curves[i].get("name", "This edge"), p.name])


## A solid's recipe under its row: its own curves.
func _tree_steps(tree: Tree, parent: TreeItem, p: MeshInstance3D, node: Dictionary, path: Array) -> void:
	var eye_on := EditorIcons.get_icon("visible")
	var eye_off := EditorIcons.get_icon("eye_off")
	var roles: Dictionary = node.get("roles", {}) if node.get("roles") is Dictionary else {}
	for id in spec_ids(node):
		var i := _curve_index(int(id))
		if i < 0:
			continue
		var ci := tree.create_item(parent)
		var baked := str(node.get("kind", "")) in ["baked", "edges"]
		ci.set_text(0, "%s%s" % [curves[i].get("name", "Curve"), "  (cut)" if str(roles.get(str(int(id)), "")) == "cut" and not baked else ""])
		ci.set_meta("renamable", true)   # (renamed on a double-click only - a click picks)
		ci.set_metadata(0, {"curve": i, "of": p, "leaf": path})
		ci.set_icon(0, EditorIcons.get_icon("m_cv_ol_edge"))
		ci.set_meta("tip_0", ("An edge on %s's surface: one of the edges that shape it. Click: pick it (Ctrl / Shift: more) and\nreshape it - the ECurve object follows. Right-click: more." if baked else "An edge %s is made from. Click: pick it (Ctrl / Shift: more). The eye hides it (and its ghost).\nRight-click: more.") % p.name)   # (PinTips only - never Godot's own beside it)
		ci.add_button(1, eye_off if curves[i].get("hidden", false) else eye_on, 0, false, "")
		ci.set_meta("btip_%d" % (0), "Hide / show this edge (and its ghost).")
		if i in sel:
			ci.select(0)


static func _spec_words(spec: Dictionary) -> String:
	var k := str(spec.get("kind", ""))
	return {"extrude": "an extrusion", "baked": "a baked ECurve object", "edges": "a baked ECurve object", "revolve": "a revolve", "pipe": "a pipe", "loft": "a loft", "sweep": "a sweep", "fill": "a fill"}.get(k, "an ECurve object")


## The solids opened in the overview (their edges listed), by instance id.
func _unfolded() -> Dictionary:
	if not has_meta("unfolded"):
		set_meta("unfolded", {})
	return get_meta("unfolded")


## A solid's row opened or closed: its edge rows made (or dropped) the next time the overview's filled.
func _tree_folded(item: TreeItem) -> void:
	if bool(get_meta("tree_sync", false)):
		return
	var md = item.get_metadata(0)
	if not (md is Dictionary and (md as Dictionary).has("part")):
		return
	var p = md["part"]
	if not is_instance_valid(p):
		return
	var id: int = (p as Object).get_instance_id()
	if item.collapsed:
		_unfolded().erase(id)
	else:
		_unfolded()[id] = true
	_fill_tree.call_deferred()


## (Clicks come one item at a time: the whole selection is read once they're in.)
func _tree_selected(_item: TreeItem, _col: int, _on: bool) -> void:
	if bool(get_meta("tree_sync", false)) or bool(get_meta("tree_pending", false)):
		return
	set_meta("tree_pending", true)
	_tree_apply.call_deferred()


## The overview's selection made the editor's: its solids the selected parts, its curves the picked ones.
func _tree_apply() -> void:
	set_meta("tree_pending", false)
	var t = _w("tree")
	if t == null:
		return
	var parts := []
	var cidx := []
	var it: TreeItem = (t as Tree).get_next_selected(null)
	while it:
		var m = it.get_metadata(0)
		if m is Dictionary:
			var nd = m.get("part", m.get("group", m.get("of")))
			if nd is Node and is_instance_valid(nd) and locked(nd):
				pass   # (not selectable: left as it is)
			elif m.has("part") and is_instance_valid(m["part"]):
				parts.append(m["part"])
			elif m.has("group") and is_instance_valid(m["group"]):
				for q in group_parts(m["group"]):
					if not q in parts:
						parts.append(q)
			elif m.has("curve") and not int(m["curve"]) in cidx:
				cidx.append(int(m["curve"]))
		it = (t as Tree).get_next_selected(it)
	sel = cidx
	var only_group: Node3D = null
	var it2: TreeItem = (t as Tree).get_next_selected(null)
	var rows := 0
	while it2:
		rows += 1
		var m2 = it2.get_metadata(0)
		if m2 is Dictionary and m2.has("group") and is_instance_valid(m2["group"]):
			only_group = m2["group"]
		it2 = (t as Tree).get_next_selected(it2)
	if rows == 1 and only_group != null and not locked(only_group):
		pick_group(only_group)   # (a collection's row: the collection picked whole)
		return
	set_meta("group_pick", 0)
	if not parts.is_empty():
		ed.select_parts(parts)
		if cidx.is_empty() and parts.size() == 1:
			solid_chosen(parts[0])
	elif sel.is_empty():
		ed.select_part(null)
	_refresh_panel()
	layer.queue_redraw()


## A name typed in the overview: the solid or the curve renamed (one undo step).
func _tree_edited(t: Tree) -> void:
	var it := t.get_edited()
	if it == null:
		return
	var m = it.get_metadata(0)
	var text := it.get_text(0).strip_edges()
	if not m is Dictionary or text == "":
		return
	if m.has("group") and is_instance_valid(m["group"]):
		var g: Node = m["group"]
		var old := str(g.name)
		var nm := text.validate_node_name()
		ed._do("Rename", func(): g.name = nm; ed._fill_parts(); _refresh_panel(), func(): g.name = old; ed._fill_parts(); _refresh_panel())
	elif m.has("part") and is_instance_valid(m["part"]):
		ed.select_part(m["part"])
		ed.rename_part(text)
	elif m.has("curve"):
		var i := int(m["curve"])
		if i < curves.size():
			var before := _state()
			curves[i]["name"] = text.trim_suffix("  (cut)")
			_changed("Rename edge", before)


## The eye: a solid shown / hidden (as the parts list's eye), a curve hidden from the view (one undo step).
func _tree_button(it: TreeItem, _col: int, _id: int, _mb: int) -> void:
	var m = it.get_metadata(0)
	if not m is Dictionary:
		return
	if _id == 1:
		var n = m.get("group", m.get("part"))
		if n is Node and is_instance_valid(n):
			if locked(n) and not (n as Node).has_meta("no_select"):
				ed._say("%s: its collection isn't selectable - turn its collection's arrow on." % n.name)
				return
			set_selectable(n, (n as Node).has_meta("no_select"))
		return
	if m.has("group") and is_instance_valid(m["group"]):
		_act_toggle_node(m["group"])
		var t = _w("tree")
		if t:
			(t as Node).set_meta("sig", 0)
		_refresh_panel()
		return
	if m.has("part") and is_instance_valid(m["part"]):
		var p: MeshInstance3D = m["part"]
		p.visible = not p.visible
		ed._place_ghosts()
		ed._fill_parts()
		ed.view.request()
		var t = _w("tree")
		if t:
			(t as Node).set_meta("sig", 0)
		_refresh_panel()
	elif m.has("curve"):
		var i := int(m["curve"])
		var before := _state()
		curves[i]["hidden"] = not curves[i].get("hidden", false)
		if curves[i]["hidden"]:
			sel.erase(i)
		_changed("Hide edge" if curves[i]["hidden"] else "Show edge", before)


## The Curve modeling tab's contents.
func build_panel(box: VBoxContainer) -> void:
	build_overview(box)
	build_solid_box(box)
	box.add_child(EditorIcons.tipped(UI.section("SKETCH"), EditorIcons.tip("Sketch", "", "Draw edges on the construction plane: lines, splines, circles, arcs, rectangles, polygons -\nsnapped to the grid and to vertices.")))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 2)
	row.add_theme_constant_override("v_separation", 2)
	for t in ["line", "spline", "circle", "arc", "rect", "polygon"]:
		var d: Array = TOOLS[t]
		var b: Button = ed._btn(d[0], d[1], d[2], d[3], begin.bind(t))
		b.toggle_mode = true
		_panel_btns["tool_" + t] = b
		row.add_child(b)
	box.add_child(row)
	# the construction plane (a dropdown) and snapping, one row under the tools
	var sr := HFlowContainer.new()
	sr.add_theme_constant_override("h_separation", 4)
	sr.add_theme_constant_override("v_separation", 2)
	var po := OptionButton.new()
	po.focus_mode = Control.FOCUS_NONE
	po.add_theme_font_size_override("font_size", 14)
	for p in PLANES:
		po.add_item(p[1])
	po.tooltip_text = EditorIcons.tip("Construction plane", "", "Where new edges are drawn - Auto: the surface under your first click (a collection's face: drawn on\nit), else the ground; Ground (X Z); Front (X Y); Side (Z Y); View (square to the view); Selection\n(the selected faces in edit mode, or the picked edge).")
	po.item_selected.connect(_plane_picked)
	_panel_btns["w_plane"] = po
	sr.add_child(po)
	var g := CheckBox.new()
	g.text = "Grid"
	g.button_pressed = snap_grid
	g.focus_mode = Control.FOCUS_NONE
	g.add_theme_font_size_override("font_size", 14)
	g.tooltip_text = EditorIcons.tip("Snap to the grid", "Ctrl: off while held", "Vertices land on the construction plane's grid.")
	g.toggled.connect(_set_snap_grid)
	sr.add_child(g)
	var step := SpinBox.new()
	step.min_value = 0.001
	step.max_value = 10.0
	step.step = 0.001
	step.value = grid_step
	step.custom_minimum_size.x = 70
	step.tooltip_text = EditorIcons.tip("Grid step", "", "The grid's spacing in metres (also the step of a dragged extrusion).")
	step.value_changed.connect(_set_grid_step)
	sr.add_child(step)
	var sp := CheckBox.new()
	sp.text = "Points"
	sp.button_pressed = snap_points
	sp.focus_mode = Control.FOCUS_NONE
	sp.add_theme_font_size_override("font_size", 14)
	sp.tooltip_text = EditorIcons.tip("Snap to vertices", "Ctrl: off while held", "Vertices land on the edges' vertices, ends, middles and centres, and on the collections' corners.")
	sp.toggled.connect(_set_snap_points)
	sr.add_child(sp)
	var gd := CheckBox.new()
	gd.text = "Guides"
	gd.button_pressed = guides_on()
	gd.focus_mode = Control.FOCUS_NONE
	gd.add_theme_font_size_override("font_size", 14)
	gd.tooltip_text = EditorIcons.tip("Guides", "Alt: off while dragging", "A dragged vertex lines up with the others: when its X, Y or Z comes close to another vertex's\n(its own edge's first) or to a flat face's level, it snaps there - a dashed guide shows to what.")
	gd.toggled.connect(func(on): set_meta("guides_off", not on))
	sr.add_child(gd)
	var gh := CheckBox.new()
	gh.text = "Ghosts"
	gh.button_pressed = ghosts_on()
	gh.focus_mode = Control.FOCUS_NONE
	gh.add_theme_font_size_override("font_size", 14)
	gh.tooltip_text = EditorIcons.tip("Ghosts", "", "The ECurve objects inside recipes shown where they are, see-through: red - cutting, green - joined,\nblue - common. (Only a preview: never saved.)")
	gh.toggled.connect(_set_ghosts)
	sr.add_child(gh)
	box.add_child(sr)
	box.add_child(EditorIcons.tipped(UI.section("EDGES"), EditorIcons.tip("Edges", "", "Change the picked edges: move, turn, scale, offset, fillet, join, bridge, close, mirror,\nand combine them (union, subtract, intersect).")))
	_info = UI.label("", 14, UI.TEXT_DIM)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_info)
	build_curve_box(box)
	var er := HFlowContainer.new()
	er.add_theme_constant_override("h_separation", 2)
	er.add_theme_constant_override("v_separation", 2)
	for it in edit_items():
		er.add_child(_item_button(it))
	box.add_child(er)
	box.add_child(EditorIcons.tipped(UI.section("ECURVE OBJECTS FROM EDGES"), EditorIcons.tip("ECurve objects from edges", "", "Make the picked edges into ECurve objects - extrude, revolve, loft, sweep, pipe, fill. They stay\nmade from the edges: reshape an edge and its ECurve object follows.")))
	var so := HFlowContainer.new()
	so.add_theme_constant_override("h_separation", 2)
	so.add_theme_constant_override("v_separation", 2)
	for it in solid_items():
		so.add_child(_item_button(it))
	box.add_child(so)
	var nr := so   # (steps round: on the same row as the solid buttons)
	nr.add_child(UI.label("Steps", 14, UI.TEXT_DIM))
	var st := SpinBox.new()
	st.min_value = 6
	st.max_value = 128
	st.value = segs
	st.tooltip_text = EditorIcons.tip("Steps round", "", "How many steps a revolve takes for a whole turn.")
	st.value_changed.connect(_set_segs)
	nr.add_child(st)
	var mr := HFlowContainer.new()   # (the mesh's tools: in the right-click menu - kept here hidden, for their state)
	mr.visible = false
	for it in mesh_items():
		mr.add_child(_item_button(it))
	box.add_child(mr)
	_refresh_panel()


## A panel button for item `it`: pressed, it runs the item looked up by its name then (a method, not
## a lambda kept from when the panel was built: those go stale when the script's hot reloaded - the
## buttons stuck disabled and dead).
func _item_button(it: Array) -> Button:
	var b: Button = ed._btn(it[1], it[0], it[2], it[3], _run_item.bind(str(it[1])))
	_panel_btns["op_" + str(it[1])] = [b]
	return b


func _all_items() -> Array:
	return edit_items() + solid_items() + mesh_items()


## The item called `name` run (as the items are now).
func _run_item(name: String) -> void:
	for it in _all_items():
		if str(it[1]) == name:
			(it[4] as Callable).call()
			return


func _spec_value(v: float) -> void:
	set_spec("value", v)


func _spec_segs(v: float) -> void:
	set_spec("segs", v)


func _set_snap_grid(on: bool) -> void:
	snap_grid = on


func _set_grid_step(v: float) -> void:
	grid_step = v
	if layer:
		layer.queue_redraw()


func _set_snap_points(on: bool) -> void:
	snap_points = on
