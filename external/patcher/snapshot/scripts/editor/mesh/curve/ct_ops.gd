@abstract
extends "res://scripts/editor/mesh/curve/ct_input.gd"
## CurveTools 4/6 - the actions (scripts/editor/ecurve/ec_actions.gd calls these by name): the ops on Edit mode's
## selection (scripts/editor/ecurve/ops/*.gd - pure functions, each edit one undo step), new objects (primitives),
## duplicate / delete / revert in Object mode, Snap enable.

## The old sketch primitives' list, for the Primitives browser: each [kind, icon, name, help] - now ECurve objects of
## quads (ops/primitive.gd).
const CURVE_PRIMS := [
	["box", "m_box", "Box", "A 1 m cube: 6 quads."],
	["sphere", "m_sphere", "Sphere", "1 m across: a cube-sphere of quads (no poles)."],
	["tube", "m_cylinder", "Tube", "1 m across, 1 m high: quads round it, quad caps."],
	["torus", "m_torus", "Torus", "1 m across: a ring of quads."],
	["plane", "m_plane", "Plane", "A 1 m grid of quads."],
]
const PRIM_KIND := {"cylinder": "tube", "prism": "tube", "cone": "tube"}


## Can an action whose rule is `when` run now? (ec_actions' enabled test.)
func action_ok(when: String) -> bool:
	if ed == null or ed.model == null:
		return false
	if ec_edit and when in ["faces", "edges", "points", "edges_any", "points_any"]:   # (asked by every button after every change: worked out once a selection)
		var sig := hash(edit_nodes().map(func(n): return [n.get_instance_id(), sel_of(n), eco_of(n).get("f"), eco_of(n).get("ngc")]))
		var kept: Dictionary = get_meta("action_ok") if has_meta("action_ok") else {}
		if int(kept.get("sig", 0)) != sig:
			kept = {"sig": sig}
			set_meta("action_ok", kept)
		if not kept.has(when):
			kept[when] = _picked_any(when)
		return kept[when]
	match when:
		"always":
			return true
		"object":
			return not ec_edit
		"object_sel":
			return not ec_edit and not selected_ecos().is_empty()
		"object_multi":
			return not ec_edit and selected_ecos().size() >= 2
		"mesh_sel":   # (Convert to mesh: a plain part of the code's, or an ECurve object not a mesh object yet)
			if ec_edit:
				return false
			var MO: GDScript = load("res://scripts/editor/morpheas/morpheas_mesh_obj.gd")
			var M: GDScript = load(MECM_PATH)
			return ed.selected_parts().any(func(p): return (is_eco(p) and not MO.is_mesh_node(p)) or (not is_eco(p) and M.is_reference(p)))
		"part_sel":   # (Export selected: anything drawn)
			return not ec_edit and ed.selected_parts().any(func(p): return p is MeshInstance3D and (p as MeshInstance3D).mesh != null)
		"code_sel":
			return not ec_edit and selected_ecos().any(func(n): return bool(load(MECM_PATH).is_code_twin(n)))
		"generated_sel":
			if ec_edit:
				return false
			var M: GDScript = load(MECM_PATH)
			return selected_ecos().any(func(n): return bool(M.edited(n)))
		"edit":
			return ec_edit and not edit_nodes().is_empty()
		"knife":   # (an ECurve object's Edit mode, or a mesh object's - the mesh editor's knife)
			return (ec_edit and not edit_nodes().is_empty()) or (str(ed.get("mode")) == "edit" and ed.get("em") != null)
		"any":
			return has_selection() if ec_edit else not selected_ecos().is_empty()
		"mirrored":
			var ns := edit_nodes() if ec_edit else selected_ecos()
			return ns.any(func(n): return int(eco_of(n).get("mirror", 0)) != 0)
	return false


## Edit mode's selection has something for an action on `when` (action_ok's: faces, edges, points...).
func _picked_any(when: String) -> bool:
	var U: GDScript = load(OPS + "op_util.gd")
	match when:
		"faces":
			return edit_nodes().any(func(n): return not (U.faces_of(eco_of(n), sel_of(n)) as PackedInt32Array).is_empty())
		"edges":
			return edit_nodes().any(func(n): return not (U.edges_of(eco_of(n), sel_of(n)) as Array).is_empty())
		"points":
			return edit_nodes().any(func(n): return not sel_points(n).is_empty())
		"edges_any":   # (edges, or a face's sides, or the edges between picked vertices)
			return edit_nodes().any(func(n): return not (U.edges_touched(eco_of(n), sel_of(n)) as Array).is_empty())
		"points_any":   # (vertices, or an edge's ends, or a face's corners)
			return edit_nodes().any(func(n): return not (U.points_of(eco_of(n), sel_of(n)) as PackedInt32Array).is_empty())
	return false


## The selected ECurve objects (Object mode's selection - reference meshes left out).
func selected_ecos() -> Array:
	if ed == null:
		return []
	return ed.selected_parts().filter(func(p): return is_eco(p))


# --- Snap enable ----------------------------------------------------------------------------------------------------

func toggle_snap() -> void:
	set_snap(not bool(get_meta("snap_on", true)))


## Snap enable on or off (the toolbar's toggle; Shift+Tab).
func set_snap(on: bool) -> void:
	set_meta("snap_on", on)
	var b: Variant = snap_button()
	if b != null:
		(b as Button).set_pressed_no_signal(on)
	if ed:
		ed._say("Snapping %s (Ctrl held: the other way)." % ("on: moves land on other objects' vertices and line up with them" if on else "off"))


## The toolbar's Snap enable button (Morpheas's bar makes it - morpheas_bar.gd; null - none).
func snap_button() -> Variant:
	var host: Variant = ed.get("host") if ed else null
	var root: Node = host if host is Node and is_instance_valid(host) else ed
	if root == null:
		return null
	var b := root.find_child("SnapToggle", true, false)
	return b if b is Button else null


# --- the ops on Edit mode's selection -------------------------------------------------------------------------------

## Op `name` (ops/<name>.gd) on every edited object it applies to - Object mode: the selected objects (Apply mirror) -
## one undo step for them all. True: something changed. Refusals are said.
func run_op(name: String, args := {}) -> bool:
	if not op.is_empty():
		confirm_op()
	var S: GDScript = op_script(name)
	if S == null:
		return false
	var nodes := edit_nodes() if ec_edit else selected_ecos()
	var changes: Array = []
	var why := ""
	for n: MeshInstance3D in nodes:
		if locked(n):
			continue
		var o := eco_of(n)
		var s := sel_of(n) if ec_edit else {"p": PackedInt32Array(), "e": [], "f": PackedInt32Array()}
		var r: Dictionary = S.run(o, s, args)
		if str(r.get("error", "")) != "":
			why = str(r["error"])
			continue
		var no: Dictionary = r["o"]
		if no.is_empty() or same_eco(no, o):
			continue
		changes.append([n, o, no, s, r.get("sel", s)])
	if changes.is_empty():
		if why != "":
			ed._say("%s: %s" % [name.capitalize(), why])
		return false
	commit(name.capitalize(), changes)
	if why != "":
		ed._say("%s - not on every object: %s" % [name.capitalize(), why])
	_refresh_panel()
	return true


## Delete: Edit mode - the selected faces (or those on the selected edges / vertices); Object mode - the objects.
func delete_selection() -> void:
	if ec_edit:
		run_op("delete", {})
	else:
		delete_objects()


## Separate (P): Edit mode's selected faces (or the faces all round the picked vertices / edges) out of each edited
## object into an object of their own - beside it in its layer, in the same place - one undo step. Edit mode stays on
## what's left (as in Blender).
func separate_selection() -> bool:
	if not ec_edit:
		ed._say("Separate: in Edit mode - pick the faces to take out first.")
		return false
	if not op.is_empty():
		confirm_op()
	var S: GDScript = op_script("separate")
	var M: GDScript = load(MECM_PATH)
	var changes: Array = []
	var made: Array = []
	var why := ""
	for n: MeshInstance3D in edit_nodes():
		if locked(n):
			continue
		var o := eco_of(n)
		var s := sel_of(n)
		var r: Dictionary = S.run(o, s, {})
		if str(r.get("error", "")) != "" or not r.has("part"):
			why = str(r.get("error", ""))
			continue
		var part: Dictionary = r["part"]
		part["id"] = fresh_id(str(o.get("id", "object")).get_file().rstrip("0123456789") + "_")
		part["name"] = "%s part" % str(o.get("name", o.get("id", "object")))
		var c: MeshInstance3D = M.add_object(n.get_parent(), part)
		c.transform = n.transform
		made.append([c, n.get_parent(), c.get_index()])
		changes.append([n, o, r["o"], s, r["sel"]])
	if changes.is_empty():
		ed._say("Separate: %s." % (why if why != "" else "nothing to take out"))
		return false
	var redo_st := changes.map(func(c): return [c[0], c[2], c[4]])
	var undo_st := changes.map(func(c): return [c[0], c[1], c[3]])
	_put_states(redo_st)
	var out := func():
		for w in made:
			var q: Node = w[0]
			if is_instance_valid(q) and q.get_parent():
				q.get_parent().remove_child(q)
		_put_states(undo_st)
	var back := func():
		for w in made:
			var q: Node = w[0]
			var par: Node = w[1]
			if is_instance_valid(q) and is_instance_valid(par) and q.get_parent() == null:
				par.add_child(q)
				par.move_child(q, mini(int(w[2]), par.get_child_count() - 1))
				q.owner = par.owner if par.owner else par
		_put_states(redo_st)
	ed._push("Separate", out, back)
	ed.dirty = true
	if ed.has_method("_update_ui"):
		ed._update_ui()
	_refresh_panel()
	ed._say("Separated: %d new object%s." % [made.size(), "" if made.size() == 1 else "s"])
	return true


# --- objects (Object mode) ------------------------------------------------------------------------------------------

## A new ECurve object: primitive `kind` (ops/primitive.gd: box, sphere, tube, torus, plane) in the active layer, at
## `at` (model space; INF - the middle, on the ground) - selected, one undo step.
func add_primitive(kind: String, at := Vector3.INF) -> MeshInstance3D:
	if ed == null or ed.model == null:
		return null
	if ec_edit:
		set_edit_mode(false)
	kind = str(PRIM_KIND.get(kind, kind))
	var P: GDScript = op_script("primitive")
	var o: Dictionary = P.make(kind, {})
	if o.is_empty() or str(ECO.validate(o)) != "":
		ed._say("Can't make a %s." % kind)
		return null
	var ln := target_layer()
	if ln == null:
		return null
	o["id"] = fresh_id(kind)
	o["name"] = o["id"]
	var M: GDScript = load(MECM_PATH)
	var mi: MeshInstance3D = M.add_object(ln, o)
	var place := Vector3.ZERO if at == Vector3.INF else at
	if at == Vector3.INF:
		var bb := AABB()
		var p: PackedVector3Array = o["p"]
		for i in p.size():
			bb = AABB(p[i], Vector3.ZERO) if i == 0 else bb.expand(p[i])
		place = Vector3(0, -bb.position.y, 0)   # (standing on the ground)
	mi.global_position = ed.model.global_transform * place
	_added("Add " + kind, [mi])
	return mi


## The old name (the Primitives browser, a dropped primitive).
func add_curve_primitive(kind: String, at := Vector3.INF) -> MeshInstance3D:
	return add_primitive(kind, at)


## An object id not used in the model, from `base`.
func fresh_id(base: String) -> String:
	var used := {}
	for n in eco_nodes():
		used[str(eco_of(n).get("id", ""))] = true
	var i := 1
	while used.has("%s%d" % [base, i]):
		i += 1
	return "%s%d" % [base, i]


## Objects `made` (just added) kept - one undo step (undo takes them out, redo puts them back), selected.
func _added(name: String, made: Array) -> void:
	var where := made.map(func(n): return [n, (n as Node).get_parent(), (n as Node).get_index()])
	var out := func():
		for w in where:
			var n: Node = w[0]
			if is_instance_valid(n) and n.get_parent():
				n.get_parent().remove_child(n)
		ed.select_part(null)
	var back := func():
		for w in where:
			var n: Node = w[0]
			var par: Node = w[1]
			if is_instance_valid(n) and is_instance_valid(par) and n.get_parent() == null:
				par.add_child(n)
				par.move_child(n, mini(int(w[2]), par.get_child_count() - 1))
				n.owner = par.owner if par.owner else par
		ed.select_parts(made.filter(func(q): return is_instance_valid(q)))
	ed._push(name, out, back)
	ed.dirty = true
	ed.select_parts(made)
	if ed.has_method("_update_ui"):
		ed._update_ui()
	_refresh_panel()


## A copy of each selected ECurve object beside it (same layer, same place; a new id) - selected, one undo step; `grab`:
## then moved with the mouse (Blender's Shift+D). `linked` (Blender's Alt+D): the copy shares its original's shape - both
## carry one `link` id, and an edit to any of them is copied to the rest (morpheas_ecm.gd sync_links).
func duplicate_objects(grab := true, linked := false) -> void:
	var made: Array = []
	var M: GDScript = load(MECM_PATH)
	for n: MeshInstance3D in selected_ecos():
		var src := eco_of(n)
		var o := ECO.copy(src)
		o["id"] = fresh_id(str(src.get("id", "object")).get_file().rstrip("0123456789") + "_")
		o["name"] = o["id"]
		o.erase("gen")
		if linked:
			var lk := str(src.get("link", ""))
			if lk == "":
				lk = "link_%s_%d" % [str(src.get("id", "object")).get_file(), randi() % 100000]
				var s2 := ECO.copy(src)
				s2["link"] = lk
				n.set_meta("eco", s2)   # (the original joins the link - its shape unchanged, no re-mesh)
			o["link"] = lk
		else:
			o.erase("link")
		var ln: Node3D = n.get_parent()
		var c: MeshInstance3D = M.add_object(ln, o)
		c.transform = n.transform
		made.append(c)
	var what := "Linked duplicate" if linked else "Duplicate"
	if made.is_empty():
		ed._say("%s: select ECurve objects first." % what)
		return
	_added(what, made)
	if grab and ed.has_method("begin_transform"):
		ed.begin_transform("G")   # (as in Blender: the copies follow the mouse - a click puts them down, Esc / right-click leaves them in place)


## The selected ECurve objects removed - one undo step (undo puts them back where they were).
func delete_objects() -> void:
	var gone := selected_ecos().filter(func(n): return not locked(n))
	if gone.is_empty():
		ed._say("Delete: select ECurve objects first.")
		return
	var where := gone.map(func(n): return [n, (n as Node).get_parent(), (n as Node).get_index()])
	var out := func():
		for w in where:
			var n: Node = w[0]
			if is_instance_valid(n) and n.get_parent():
				n.get_parent().remove_child(n)
		ed.select_part(null)
	var back := func():
		for i in range(where.size() - 1, -1, -1):
			var w: Array = where[i]
			var n: Node = w[0]
			var par: Node = w[1]
			if is_instance_valid(n) and is_instance_valid(par) and n.get_parent() == null:
				par.add_child(n)
				par.move_child(n, mini(int(w[2]), par.get_child_count() - 1))
				n.owner = par.owner if par.owner else par
		ed.select_parts(gone.filter(func(q): return is_instance_valid(q)))
	out.call()
	ed._push("Delete", back, out)
	ed.dirty = true
	if ed.has_method("_update_ui"):
		ed._update_ui()
	_refresh_panel()


## Join (Ctrl+J): the selected ECurve objects merged into the active one (the one picked last - ed.part) - the others'
## cages brought into its space, their materials, paint and edges along (ops/join.gd); the others removed. One undo step.
func join_objects() -> bool:
	if ec_edit:
		set_edit_mode(false)
	var objs := selected_ecos().filter(func(n): return not locked(n))
	if objs.size() < 2:
		ed._say("Join: select two or more ECurve objects (the one picked last takes the rest).")
		return false
	var act: MeshInstance3D = ed.part if ed.part in objs else objs.back()
	var others: Array = objs.filter(func(n): return n != act)
	var inv: Transform3D = act.global_transform.affine_inverse()
	var J: GDScript = op_script("join")
	var r: Dictionary = J.run(eco_of(act), others.map(func(n): return [eco_of(n), inv * (n as Node3D).global_transform]))
	if str(r.get("error", "")) != "":
		ed._say("Join: %s." % r["error"])
		return false
	var before := eco_of(act)
	var after: Dictionary = r["o"]
	var where := others.map(func(n): return [n, (n as Node).get_parent(), (n as Node).get_index()])
	var out := func():
		for w in where:
			var n: Node = w[0]
			if is_instance_valid(n) and n.get_parent():
				n.get_parent().remove_child(n)
		if is_instance_valid(act):
			put_eco(act, after)
			ed.select_parts([act])
	var back := func():
		for i in range(where.size() - 1, -1, -1):
			var w: Array = where[i]
			var n: Node = w[0]
			var par: Node = w[1]
			if is_instance_valid(n) and is_instance_valid(par) and n.get_parent() == null:
				par.add_child(n)
				par.move_child(n, mini(int(w[2]), par.get_child_count() - 1))
				n.owner = par.owner if par.owner else par
		if is_instance_valid(act):
			put_eco(act, before)
		ed.select_parts(objs.filter(func(q): return is_instance_valid(q)))
	out.call()
	ed._push("Join", back, out)
	ed.dirty = true
	if ed.has_method("_update_ui"):
		ed._update_ui()
	_refresh_panel()
	ed._say("Joined %d objects into %s." % [objs.size(), str(after.get("name", act.name))])
	return true


## Object view: the selected ECurve objects drawn as `mode` - "rendered" (their materials), "solid" (white) or "wire"
## (their lines) - whatever the view's own shading (object_display.gd). One undo step; saved with them (the editor's only).
func set_display(mode: String) -> bool:
	var objs := view_targets()
	if objs.is_empty() or not mode in ["rendered", "solid", "wire"]:
		return false
	var D: GDScript = load("res://scripts/editor/mesh/object_display.gd")
	var changes: Array = []
	var plain: Array = []   # [node, before, after] - parts made by code: their view on themselves
	for n: MeshInstance3D in objs:
		if D.mode_of(n) == mode:
			continue
		if not n.has_meta("eco"):
			var was: Dictionary = n.get_meta(D.PLAIN, {})
			var now: Dictionary = was.duplicate()
			if mode == "rendered":
				now.erase("display")
			else:
				now["display"] = mode
			plain.append([n, was, now])
			continue
		var o := eco_of(n)
		var no := o.duplicate(true)
		if mode == "rendered":
			no.erase("display")
		else:
			no["display"] = mode
		var s := sel_of(n) if ec_edit else {"p": PackedInt32Array(), "e": [], "f": PackedInt32Array()}
		changes.append([n, o, no, s, s])
	if changes.is_empty() and plain.is_empty():
		return false
	if not changes.is_empty():
		commit("Object view: %s" % mode, changes)
	if not plain.is_empty():
		ed._do("Object view: %s" % mode, _plain_view.bind(plain, 2), _plain_view.bind(plain, 1))
	ed.view.request()
	return true


## Parts made by code: each one's view set to its record's [before 1 / after 2].
static func _plain_view(plain: Array, k: int) -> void:
	var D: GDScript = load("res://scripts/editor/mesh/object_display.gd")
	for it in plain:
		var n: Node = it[0]
		if not is_instance_valid(n):
			continue
		if (it[k] as Dictionary).is_empty():
			n.remove_meta(D.PLAIN)
		else:
			n.set_meta(D.PLAIN, it[k])


## The objects Object view works on: the selected ECurve objects and parts made by code (a plain mesh each).
func view_targets() -> Array:
	return ed.selected_parts().filter(func(n): return n is MeshInstance3D and is_instance_valid(n) and (n.has_meta("eco") or n.has_meta("ec_reference") or n.has_meta("morpheas_part")))


## Object view's wire colour: the colour picker for the selected objects' lines (their Wireframe display) - shown live as
## it's dragged (no undo steps meanwhile), one undo step when it closes. `c` alpha 0: back to the default colour.
func pick_wire_color() -> void:
	var objs := view_targets()
	if objs.is_empty():
		ed._say("Wire colour: select objects first.")
		return
	var D: GDScript = load("res://scripts/editor/mesh/object_display.gd")
	var was := {}
	for n in objs:
		was[n] = eco_of(n) if n.has_meta("eco") else (n.get_meta(D.PLAIN, {}) as Dictionary).duplicate()
	var put := func(n: Node, c: Variant) -> void:   # (a colour, or null: the default)
		var o: Dictionary = (eco_of(n) if n.has_meta("eco") else n.get_meta(D.PLAIN, {})).duplicate(true)
		if c == null:
			o.erase("wire_color")
		else:
			o["wire_color"] = (c as Color).to_html(false)
		if n.has_meta("eco"):
			n.set_meta("eco", o)   # (a look only: no re-mesh)
		elif o.is_empty():
			n.remove_meta(D.PLAIN)
		else:
			n.set_meta(D.PLAIN, o)
	var pop := PopupPanel.new()
	pop.name = "WireColour"
	var box := VBoxContainer.new()
	pop.add_child(box)
	var lab := Label.new()
	lab.text = "Wire colour"
	lab.add_theme_font_size_override("font_size", 16)
	box.add_child(lab)
	var cp := ColorPicker.new()
	cp.name = "Picker"
	cp.color = D.wire_color_of(objs.back())
	cp.edit_alpha = false
	cp.tooltip_text = "The colour the selected objects' lines are drawn in when they're shown as a wireframe (Object view)."
	cp.add_theme_font_size_override("font_size", 14)
	box.add_child(cp)
	var reset := Button.new()
	reset.text = "Default colour"
	reset.tooltip_text = "Back to the wireframe's own colour."
	reset.add_theme_font_size_override("font_size", 14)
	box.add_child(reset)
	cp.color_changed.connect(func(c: Color):
		for n in objs:
			if is_instance_valid(n):
				put.call(n, c))
	reset.pressed.connect(func():
		for n in objs:
			if is_instance_valid(n):
				put.call(n, null)
		pop.hide())
	pop.popup_hide.connect(func():
		var changes: Array = []
		var plain: Array = []
		for n in objs:
			if not is_instance_valid(n):
				continue
			var now: Dictionary = eco_of(n) if n.has_meta("eco") else n.get_meta(D.PLAIN, {})
			if str(now.get("wire_color", "")) == str((was[n] as Dictionary).get("wire_color", "")):
				continue
			if n.has_meta("eco"):
				var s := sel_of(n) if ec_edit else {"p": PackedInt32Array(), "e": [], "f": PackedInt32Array()}
				changes.append([n, was[n], now, s, s])
			else:
				plain.append([n, was[n], now.duplicate()])
		if not changes.is_empty():
			commit("Wire colour", changes)
		if not plain.is_empty():
			ed._push("Wire colour", _plain_view.bind(plain, 1), _plain_view.bind(plain, 2))
		pop.queue_free())
	ed.add_child(pop)
	pop.popup(Rect2i(Vector2i(ed.get_global_mouse_position()), Vector2i.ZERO))
	set_meta("wire_pop", pop)


## Whether every selected object is drawn as `mode` (Object view's buttons lit).
func display_is(mode: String) -> bool:
	var objs := view_targets()
	if objs.is_empty():
		return false
	var D: GDScript = load("res://scripts/editor/mesh/object_display.gd")
	return objs.all(func(n): return D.mode_of(n) == mode)


## Convert back to procedural mesh: the selected ECurve objects that are parts made by code given back as their code
## makes them, every edit on them dropped (morpheas_ecm.gd to_code).
func to_code() -> bool:
	var n: int = load(MECM_PATH).to_code(ed, selected_ecos())
	ed._say("Back to procedural mesh: %d part%s as its code makes %s." % [n, "" if n == 1 else "s", "it" if n == 1 else "them"] if n > 0 else "Convert back to procedural mesh: pick ECurve objects made from the code's parts.")
	return n > 0


## Convert to mesh: each selected object - a part as the code makes it (made an object first, as Tab does), an ECurve
## object - a mesh object (morpheas_mesh_obj.gd) in its place: its mesh as it's drawn now, its polygons the cage, level 0;
## in its layer, name and state. One undo step.
func to_mesh() -> bool:
	if ec_edit:
		set_edit_mode(false)
	var MO: GDScript = load("res://scripts/editor/morpheas/morpheas_mesh_obj.gd")
	var M: GDScript = load(MECM_PATH)
	var plain: Array = ed.selected_parts().filter(func(p): return not is_eco(p) and M.is_reference(p))
	var objs: Array = selected_ecos().filter(func(n): return not MO.is_mesh_node(n))
	if not plain.is_empty():
		objs += M.adopt(ed, plain)
	M.settle(ed)   # (their meshes in: what's converted is what's drawn)
	var changes: Array = []
	for n: MeshInstance3D in objs:
		if not is_instance_valid(n) or locked(n) or n.mesh == null:
			continue
		var o := eco_of(n)
		var no: Dictionary = MO.convert_node(n, o)
		if (no["f"] as PackedInt32Array).is_empty() and (no.get("ngc", PackedInt32Array()) as PackedInt32Array).is_empty():
			continue
		changes.append([n, o, no, {}, {}])
	if changes.is_empty():
		ed._say("Convert to mesh: pick an ECurve object or a part of the code's first.")
		return false
	commit("Convert to mesh", changes)
	ed.select_parts(changes.map(func(c): return c[0]))
	_refresh_panel()
	var faces := 0
	for c: Array in changes:
		faces += (c[2]["f"] as PackedInt32Array).size() / 4 + (c[2].get("ngc", PackedInt32Array()) as PackedInt32Array).size()
	ed._say("Converted to mesh: %d object%s, %d faces - Tab edits its vertices, edges and faces as a mesh." % [changes.size(), "" if changes.size() == 1 else "s", faces])
	return true



## Import a model file (glb / gltf / obj) as mesh objects (morpheas_mesh_obj.gd): each of its meshes one, placed as in the
## file, into the active layer - added to the asset (Import from disk replaces the whole model). Selected, one undo step.
func import_meshes() -> void:
	var fd := FileDialog.new()
	fd.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.filters = PackedStringArray(["*.glb, *.gltf, *.obj ; 3D models"])
	fd.title = "Import meshes"
	fd.use_native_dialog = true
	ed.add_child(fd)
	fd.file_selected.connect(func(f: String):
		fd.queue_free()
		import_mesh_file(f))
	fd.canceled.connect(fd.queue_free)
	fd.popup_centered_ratio(0.6)


## The file's meshes as mesh objects in the active layer (import_meshes; the tests call it straight). The count made.
func import_mesh_file(f: String) -> int:
	if ec_edit:
		set_edit_mode(false)
	var root: Node3D = load("res://scripts/editor/mesh/mesh_io.gd").read(f)
	if root == null:
		ed._say("Couldn't read %s." % f)
		return 0
	var MO: GDScript = load("res://scripts/editor/morpheas/morpheas_mesh_obj.gd")
	var M: GDScript = load(MECM_PATH)
	var ln: Node3D = M.active_layer(ed)
	if ln == null:
		root.free()
		ed._say("Import meshes: no layer to put them in.")
		return 0
	var found: Array = []
	_meshes_in(root, Transform3D.IDENTITY, found)
	var made: Array = []
	for e: Array in found:
		var mi: MeshInstance3D = e[0]
		var mats := PackedStringArray()
		for si in mi.mesh.get_surface_count():
			mats.append("default")
		var id := fresh_id(str(mi.name).to_snake_case().validate_node_name().rstrip("0123456789") + "_")
		var o: Dictionary = MO.from_mesh(mi.mesh, {"id": id, "name": id, "mats": mats, "xf": e[1]})
		if (o["f"] as PackedInt32Array).is_empty() and (o.get("ngc", PackedInt32Array()) as PackedInt32Array).is_empty():
			continue
		made.append(M.add_object(ln, o))
	root.free()
	if made.is_empty():
		ed._say("Import meshes: no meshes of triangles in %s." % f.get_file())
		return 0
	_added("Import meshes", made)
	ed._say("Imported %d mesh object%s from %s - Tab edits one as a mesh." % [made.size(), "" if made.size() == 1 else "s", f.get_file()])
	return made.size()


func _meshes_in(n: Node, xf: Transform3D, out: Array) -> void:
	var t := xf * (n as Node3D).transform if n is Node3D else xf
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out.append([n, t])
	for c in n.get_children():
		_meshes_in(c, t, out)


## The selected objects (any part drawn: mesh objects, ECurve objects, the code's parts) saved as one glTF binary, as they
## look now, placed as in the asset.
func export_selected() -> void:
	var parts: Array = ed.selected_parts().filter(func(p): return p is MeshInstance3D and (p as MeshInstance3D).mesh != null)
	if parts.is_empty():
		ed._say("Export selected: select the objects to export first.")
		return
	var fd := FileDialog.new()
	fd.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.filters = PackedStringArray(["*.glb ; glTF binary"])
	fd.title = "Export selected as GLB"
	fd.current_file = str((parts[0] as Node).name).to_snake_case() + ".glb"
	fd.use_native_dialog = true
	ed.add_child(fd)
	fd.file_selected.connect(func(f: String):
		fd.queue_free()
		export_parts(parts, f if f.get_extension().to_lower() in ["glb", "gltf"] else f + ".glb"))
	fd.canceled.connect(fd.queue_free)
	fd.popup_centered_ratio(0.6)


## `parts` (MeshInstance3Ds) written to `f` (glb): copies of their meshes and materials, each where it's drawn relative to
## the model. OK or the error.
func export_parts(parts: Array, f: String) -> int:
	var root := Node3D.new()
	root.name = f.get_file().get_basename().validate_node_name()
	var model: Node3D = ed.model
	var inv := model.global_transform.affine_inverse() if model and model.is_inside_tree() else Transform3D.IDENTITY
	var names := {}
	for p: MeshInstance3D in parts:
		if not is_instance_valid(p) or p.mesh == null:
			continue
		var mi := MeshInstance3D.new()
		var nm := str(p.name)
		while names.has(nm):
			nm += "_"
		names[nm] = true
		mi.name = nm
		mi.mesh = p.mesh
		mi.material_override = p.material_override
		for si in p.mesh.get_surface_count():
			if p.get_surface_override_material(si):
				mi.set_surface_override_material(si, p.get_surface_override_material(si))
		mi.transform = inv * p.global_transform if p.is_inside_tree() else p.transform
		root.add_child(mi)
		mi.owner = root
	var err: int = load("res://scripts/editor/mesh/mesh_io.gd").write(root, f)
	root.free()
	ed._say(("Exported %d object%s to %s." % [parts.size(), "" if parts.size() == 1 else "s", f]) if err == OK else "Couldn't write %s (%s)." % [f, error_string(err)])
	return err


## Loft: a skin of quads through the selected ECurve objects' open rims (ops/loft.gd) - a new object in the first one's
## layer, selected; the sections kept. One undo step.
func loft_objects() -> bool:
	if ec_edit:
		set_edit_mode(false)
	var objs := selected_ecos()
	if objs.size() < 2:
		ed._say("Loft: select two or more ECurve objects with an open rim (planes, discs, open tubes).")
		return false
	var ln: Node3D = (objs[0] as Node).get_parent()
	var inv: Transform3D = ln.global_transform.affine_inverse()
	var r: Dictionary = op_script("loft").run(objs.map(func(n): return [eco_of(n), inv * (n as Node3D).global_transform]), {"id": fresh_id("loft")})
	if str(r.get("error", "")) != "":
		ed._say("Loft: %s." % r["error"])
		return false
	var o: Dictionary = r["o"]
	o["id"] = fresh_id("loft")
	o["name"] = o["id"]
	var M: GDScript = load(MECM_PATH)
	var mi: MeshInstance3D = M.add_object(ln, o)
	mi.position = r["at"]
	_added("Loft", [mi])
	ed._say("Lofted through %d sections." % objs.size())
	return true


## Lathe: each selected ECurve object's rim turned a full circle round the model's up axis (ops/lathe.gd) - a new object
## for each, in its layer, selected; the profiles kept. One undo step.
func lathe_objects() -> bool:
	if ec_edit:
		set_edit_mode(false)
	var objs := selected_ecos()
	if objs.is_empty():
		ed._say("Lathe: select ECurve objects with an open rim (a plane or a disc standing beside the up axis) first.")
		return false
	var M: GDScript = load(MECM_PATH)
	var made: Array = []
	var why := ""
	for n: MeshInstance3D in objs:
		var ln: Node3D = n.get_parent()
		var r: Dictionary = op_script("lathe").run(eco_of(n), ln.global_transform.affine_inverse() * n.global_transform, {"id": fresh_id("lathe")})
		if str(r.get("error", "")) != "":
			why = str(r["error"])
			continue
		var o: Dictionary = r["o"]
		o["id"] = fresh_id("lathe")
		o["name"] = o["id"]
		made.append(M.add_object(ln, o))
	if made.is_empty():
		ed._say("Lathe: %s." % why)
		return false
	_added("Lathe", made)
	if why != "":
		ed._say("Lathe - not every object: %s." % why)
	return true


# --- the Materials tab (track M: ec_material_panel.gd) ----------------------------------------------------------------

## Object `n`'s ECO changed outside (a material assigned - the Materials tab made its own undo step and mesh): the
## overlay and the panel as it now is.
func object_changed(n: Node, _o: Dictionary) -> void:
	_refresh_panel()
	if layer:
		layer.queue_redraw()


## Faces `faces` of object `n` selected (the Materials tab's "Select faces using it"): Edit mode on it, face select.
func select_faces(n: Node, faces: PackedInt32Array) -> void:
	if not is_eco(n):
		return
	if not ec_edit or not n in edit_nodes():
		set_edit_mode(true, [n])
		if not ec_edit:
			return
	if ec_kind != 2:
		ec_kind = 2
		_sync_mode_ui()
	clear_sel()
	set_sel(n, {"p": PackedInt32Array(), "e": [], "f": PackedInt32Array(faces)})
	_after_select()
