@abstract
extends "res://scripts/editor/mesh_editor/me_base.gd"
## MeshEditor 2/7 - the model: its parts (added, duplicated, deleted), the mirror modifier, the T-pose and weapons,
## surface materials, binding parts to a skeleton, parts made from bones.
## MeshEditor is one class in a chain of files, each extending the one before (scripts/editor/mesh_editor/):
## me_base < me_model < me_files < me_edit < me_input < me_screen < mesh_editor.gd - the class the scene uses.
## A function may call any in its own file or below; one defined higher up but called lower down is declared
## @abstract at the end of me_base.

# --- the model -----------------------------------------------------------------

## An empty model (`quiet`: at start - nothing to ask, nothing changed).
func new_model(quiet := false) -> void:
	var root := Node3D.new()
	root.name = "Model"
	_set_model(root, "")
	if not quiet:
		_say("A new, empty model: add ECurve objects from the panel on the right.")


## Opens the model at `res_path` (the mod's copy, in a mod) - read on a worker thread.
func open(res_path: String) -> void:
	_ask_unsaved(func(): _open(res_path))


func _open(res_path: String, v := -1) -> void:
	if _task >= 0:
		return
	if res_path.ends_with(".ecm.json"):
		open_now(res_path, v)   # (an ECurve model: plain data - built here, its objects meshed on workers)
		return
	_pending_variant = _variant_to_open(res_path, v)
	var file := _model_source(res_path, _pending_variant)
	loading = true
	_say("Opening %s..." % res_path)
	_task_out = []
	_task_kind = "open:" + res_path
	_task = WorkerThreadPool.add_task(func(): _task_out = [MeshIO.read(file)], false, "ECurves editor: open")


## The same, on this thread (tests, and the Mod Editor when it must have it now).
func open_now(res_path: String, v := -1) -> bool:
	if res_path.ends_with(".ecm.json"):
		var root := Node3D.new()
		root.name = "Model"
		_set_model(root, res_path)   # (its ECM built into it once it's in the view - CurveTools._open_ecm)
		return true
	_pending_variant = _variant_to_open(res_path, v)
	var n := MeshIO.read(_model_source(res_path, _pending_variant))
	if n == null:
		_say("Couldn't read %s." % res_path)
		return false
	set_meta("open_now", true)   # (opened here and now - tests, the Mod Editor: as it is; opening it from the list converts it)
	_set_model(n, res_path)
	remove_meta("open_now")
	return true


func _set_model(root: Node3D, res_path: String) -> void:
	variant = _pending_variant
	_pending_variant = 0
	_refresh_variants(res_path)
	if mode == "edit":
		_leave_edit(false)
	_cancel_xf()
	if model:
		for p in _ghosts:
			for g in _ghosts[p]:
				g.queue_free()
		_ghosts.clear()
		model.queue_free()
	_drop_entries(_undo + _redo)
	_undo.clear()
	_redo.clear()
	model = root
	path = res_path
	mods.clear()
	ref_images.model_opened(res_path)
	curve_tools.model_opened(res_path)
	part = null
	sel_parts = []
	_menu_prev = null
	_outlined_more = []
	for p in model.find_children("*", "MeshInstance3D", true, false):   # (parts made from shapes: their recipes back)
		var ex = p.get_meta("extras", {})
		if ex is Dictionary and ex.get("atrapos_shape") is Dictionary:
			p.set_meta("mesh_shape", ex["atrapos_shape"])
		if ex is Dictionary and ex.get("atrapos_curves") is Dictionary:
			p.set_meta("curve_solid", ex["atrapos_curves"])
			if ex.get("atrapos_ecurve") is Dictionary:
				p.set_meta(ECurveKit.META, ECurveKit.unlean(ex["atrapos_ecurve"]))   # (made as it was saved: its finish too)
			_ecurve_skin(p as MeshInstance3D)
		if ex is Dictionary and bool(ex.get("morpheas_part", false)):
			p.set_meta("morpheas_part", true)   # (a generator's part, saved: a plain mesh still)
		if ex is Dictionary and bool(ex.get("mesh_object", false)) and not p.has_meta("curve_solid"):
			p.set_meta(MESH_OBJECT, true)   # (a mesh object, saved: one still - not made an ECurve object)
	mods.model_opened(model, _model_source(res_path, variant))   # (the solids' modifier stacks, their own meshes, the hidden operands)
	ModelLooks.dress(res_path, model)   # (a model of the game's: in the materials the game dresses it in)
	for g in model.get_children():   # (a generator's base, saved: its collection knows the generator again)
		var gx = g.get_meta("extras", {})
		if gx is Dictionary and gx.get("morpheas_base") is Dictionary:
			g.set_meta("morpheas_base", gx["morpheas_base"])
			g.set_meta("part_group", true)
	view.world.add_child(model)
	for sk in model.find_children("*", "Skeleton3D", true, false):
		(sk as Skeleton3D).reset_bone_poses()   # (the rest pose: as the mesh is stored)
	for ap in model.find_children("*", "AnimationPlayer", true, false):
		(ap as AnimationPlayer).stop()
	_model_mats = []
	for p in parts():
		var m: Mesh = p.mesh
		for i in m.get_surface_count():
			var mat := m.surface_get_material(i)
			if mat and not mat in _model_mats:
				_model_mats.append(mat)
		if p.has_meta("mesh_mirror"):
			_make_ghosts(p)
	dirty = false
	mat_tools.model_changed()
	_fill_parts()
	frame_all()
	# (opened as it is: a part that isn't an ECurve object stays a mesh - a mesh object - until Convert to ECurve
	# objects (the toolbar) makes it one; nothing converted or stored by itself)
	mark_mesh_objects(parts())
	var ps := parts()
	if not ps.is_empty():
		select_part(ps[0])
	_update_ui()
	if res_path != "":
		var nv := 0
		for p in ps:
			for i in p.mesh.get_surface_count():
				nv += LodKit.verts(p.mesh, i)
		_say("%s: %d ECurve objects, %d vertices." % [res_path, ps.size(), nv])
	if host != null and host.has_method("model_opened"):
		host.model_opened(res_path)   # (Morpheas: its recipe read - a generator's base rebuilt, the steps run)


## The model's parts: its MeshInstance3Ds, in tree order.
func parts() -> Array:
	if model == null:
		return []
	var out := []
	for n in model.find_children("*", "MeshInstance3D", true, false):
		if n.has_meta("weapons_of") or n.has_meta("ec_view"):
			continue   # (a model's weapons, hidden: TPose / set_weapons; a layer's boolean drawing - morpheas_ecm.gd)
		if (n as MeshInstance3D).mesh != null:
			out.append(n)
	return out


func _fill_parts() -> void:
	_syncing = true
	_parts.clear()
	var root := _parts.create_item()
	var eye := EditorIcons.get_icon("visible")
	var eye_off := EditorIcons.get_icon("eye_off")
	# parts (groups of solids, curve_tools.is_group) as rows with what's in them under them
	var rows := {}
	if model:
		for g in curve_tools.groups():
			var up: Node = curve_tools.group_of(g)
			var gi := _parts.create_item(rows.get(up, root))
			gi.set_text(0, str(g.name))
			gi.set_metadata(0, g)
			gi.set_editable(0, true)
			gi.set_tooltip_text(0, "A collection: a group of ECurve objects. Click: select them all. Right-click: more; double-click: rename.")
			gi.add_button(0, eye if g.visible else eye_off, 0, false, "Hide / show")
			rows[g] = gi
	for p: MeshInstance3D in parts():
		var g: Node = curve_tools.group_of(p)
		var it := _parts.create_item(rows.get(g, root))
		var depth := 0
		var n := p.get_parent()
		while n and n != model and n != g:
			depth += 1
			n = n.get_parent()
		it.set_text(0, "  ".repeat(depth) + str(p.name) + ("  (%s)" % ", ".join(MeshMods.stack_of(p).map(func(m): return str(m.get("name", "")))) if not MeshMods.stack_of(p).is_empty() else "") + ("  (bound)" if p.has_meta("bound_part") else ""))
		it.set_metadata(0, p)
		it.set_editable(0, true)
		it.set_tooltip_text(0, "%s - %s. Click: select (Ctrl+click: more, two for a boolean); double-click: rename;\nright-click: more." % [p.name, "an ECurve object made from curves" if p.has_meta("curve_solid") else "a mesh"])
		it.add_button(0, eye if p.visible else eye_off, 0, false, "Hide / show")
		if p == part or p in sel_parts:
			it.select(0)
	_syncing = false


## Selects part `p` (null: none); `add`: Ctrl / Shift - added to the selection (or taken out
## of it, if it's in) - the multi-selection a boolean works on.
func select_part(p: MeshInstance3D, add := false) -> void:
	if mode == "edit" and p != part:
		_leave_edit(true)
	_menu_prev = null
	var kept: Array = selected_parts().filter(func(q): return curve_tools and curve_tools.locked(q) and not q.has_meta("gen_locked"))   # (not selectable: stays as it is - one its generator locked never stays)
	if p and curve_tools and curve_tools.locked(p) and not p in kept:
		return
	if add and p:
		sel_parts = selected_parts()
		if p in sel_parts and sel_parts.size() > 1 and not p in kept:
			sel_parts.erase(p)
			p = sel_parts.back()
		elif not p in sel_parts:
			sel_parts.append(p)
	else:
		sel_parts = ([p] if p else []) + kept.filter(func(q): return q != p)
	part = p
	_selected_now()


## Parts `ps` all selected at once (a collection picked: its solids) - the panels filled once, not once a
## part (ninety solids were ninety overview refills, over a second); the last of them the current part.
func select_parts(ps: Array) -> void:
	var on := ps.filter(func(q): return q != null and not (curve_tools and curve_tools.locked(q)))
	if on.is_empty():
		select_part(null)
		return
	if mode == "edit" and on.back() != part:
		_leave_edit(true)
	_menu_prev = null
	var kept: Array = selected_parts().filter(func(q): return curve_tools and curve_tools.locked(q) and not q.has_meta("gen_locked"))
	var seen := {}
	sel_parts = []
	for q in on + kept:
		if not seen.has(q):
			seen[q] = true
			sel_parts.append(q)
	part = on.back()
	_selected_now()


## The selection just set (sel_parts, part): the parts list, panels and view brought up to it.
func _selected_now() -> void:
	var inset := {}
	for q in sel_parts:
		inset[q] = true
	_syncing = true
	_parts.deselect_all()
	for it in (_parts.get_root().get_children() if _parts.get_root() else []):
		if inset.has(it.get_metadata(0)):
			it.select(0)
	_syncing = false
	_show_part()
	_show_material_list()
	_update_ui()
	view.request()


func _show_part() -> void:
	_syncing = true
	var on := part != null
	(_fields["name"] as LineEdit).text = str(part.name) if on else ""
	(_fields["name"] as LineEdit).editable = on
	for f in ["position", "rotation", "scale"]:
		var v := Vector3.ZERO
		if on:
			v = part.position if f == "position" else (part.rotation_degrees if f == "rotation" else part.scale)
		for a in 3:
			var s: SpinBox = _fields[f][a]
			s.editable = on
			s.set_value_no_signal(v[a])
	_fill_bones()
	_syncing = false


func _field_changed(f: String) -> void:
	if _syncing or part == null:
		return
	var v := Vector3(_fields[f][0].value, _fields[f][1].value, _fields[f][2].value)
	var p := part
	var before := p.transform
	match f:
		"position": p.position = v
		"rotation": p.rotation_degrees = v
		"scale": p.scale = v
	var after := p.transform
	_push("Set " + f, func(): p.transform = before; _transformed(), func(): p.transform = after; _transformed())
	_transformed()


func _transformed() -> void:
	_place_ghosts()
	if not _syncing:
		_show_part()
	if em:
		_overlays()
	view.request()


func rename_part(t: String) -> void:
	t = t.strip_edges().validate_node_name()
	if part == null or t == "" or t == str(part.name):
		return
	var p := part
	var old := str(p.name)
	_do("Rename", func(): p.name = t; mods.renamed(old, t); _fill_parts(); _show_part(), func(): p.name = old; mods.renamed(t, old); _fill_parts(); _show_part())


## Mesh primitives (the Mesh tab): [kind, icon, name, what it is] - each a mesh object (MESH_OBJECT): its
## vertices, edges and faces edited as they are (Tab: the mesh's Edit mode - extrude, inset, knife, loop cut...).
const MESH_PRIMS := [
	["plane", "m_plane", "Plane", "A 1 m square: one face."],
	["box", "m_box", "Box", "A 1 m cube: six faces."],
	["cylinder", "m_cylinder", "Cylinder", "1 m across, 1 m high: 24 faces round it, its ends one face each."],
	["prism", "m_cv_polygon", "Prism", "A hexagon 1 m across, 1 m high."],
	["cone", "m_cone", "Cone", "1 m across, 1 m high: 24 faces to its tip."],
	["sphere", "m_sphere", "Sphere", "1 m across: 24 x 12 faces."],
	["torus", "m_torus", "Torus", "1 m across, its tube 0.2 m: 24 x 12 faces."],
]
## A mesh object: a plain mesh edited as such - never made an ECurve object unless asked (CurveTools.make_ecurve).
const MESH_OBJECT := "mesh_object"


## Is `p` a mesh object (a plain mesh kept one - not an ECurve object)?
static func is_mesh_object(p: Object) -> bool:
	return p != null and is_instance_valid(p) and p is MeshInstance3D and (p as Node).has_meta(MESH_OBJECT) and not (p as Node).has_meta("curve_solid") \
		and not (p as Node).has_meta("eco") and not (p as Node).has_meta("ec_reference")   # (ECurve objects and reference meshes: never edited as meshes)


## The parts of `ps` that aren't ECurve objects marked mesh objects (a generator's parts, a character's ink shells
## left as they are): edited as meshes, made ECurve objects only when asked (convert_to_ecurves).
func mark_mesh_objects(ps: Array) -> void:
	for p in ps:
		if p is MeshInstance3D and is_instance_valid(p) and not (p as Node).has_meta("curve_solid") and not (p as Node).has_meta("morpheas_part") \
				and (p as MeshInstance3D).mesh != null and not curve_tools._all_ink(p):
			(p as Node).set_meta(MESH_OBJECT, true)


## A mesh primitive (MESH_PRIMS' kind) added as a mesh object - at `at` (the model's space; INF: its middle).
func add_primitive(kind: String, at := Vector3.INF) -> MeshInstance3D:
	if mode == "edit":
		_leave_edit(true)
	if curve_tools and curve_tools.ec_edit:
		curve_tools.set_edit_mode(false)
	if model == null:
		new_model(true)
	var mi := MeshInstance3D.new()
	mi.mesh = MeshIO.primitive(kind)
	if mi.mesh == null:
		return null
	mi.mesh.surface_set_material(0, MeshIO.default_material())
	mi.set_meta(MESH_OBJECT, true)
	if at != Vector3.INF:
		mi.position = at + Vector3(0, -mi.mesh.get_aabb().position.y, 0)   # (standing on where it's put - the Mesh tab: the ground at the middle)
	mi.name = _unique(kind.capitalize())
	var m := model
	var add := func():
		m.add_child(mi)
		mi.owner = m
		_bind_new(mi)
		_fill_parts()
		select_part(mi)
	var remove := func():
		m.remove_child(mi)
		if part == mi:
			part = null
		_fill_parts()
		_show_part()
		_update_ui()
		view.request()
	_do("Add " + kind, add, remove, [mi])
	return mi


func duplicate_part() -> void:
	if part == null:
		return
	if curve_tools and curve_tools.is_eco(part):
		curve_tools.duplicate_objects()   # (ECurve objects: copies with ids of their own)
		return
	if mode == "edit":
		_leave_edit(true)
	var src := part
	var d: MeshInstance3D = src.duplicate()
	d.mesh = src.mesh.duplicate()
	d.name = _unique(str(src.name))
	var parent := src.get_parent()
	var add := func():
		parent.add_child(d)
		parent.move_child(d, src.get_index() + 1)
		d.owner = model
		_bind_new(d)
		if d.has_meta("mesh_mirror"):
			_make_ghosts(d)
		_fill_parts()
		select_part(d)
	var remove := func():
		_free_ghosts(d)
		parent.remove_child(d)
		_fill_parts()
		select_part(src)
	_do("Duplicate", add, remove, [d])


func delete_part() -> void:
	if part == null:
		return
	if curve_tools and curve_tools.is_eco(part):
		curve_tools.delete_objects()   # (every selected ECurve object, one undo step)
		return
	if mode == "edit":
		_leave_edit(true)
	var p := part
	var parent := p.get_parent()
	var at := p.get_index()
	var ct = curve_tools
	var edges_before: Array = ct._state() if ct and p.has_meta("curve_solid") else []   # (its edges go with it - undo brings them back)
	var remove := func():
		_free_ghosts(p)
		parent.remove_child(p)
		if not edges_before.is_empty():
			ct.drop_edges_of([p])
		part = null
		_fill_parts()
		_show_part()
		_show_material_list()
		_update_ui()
		view.request()
	var add := func():
		parent.add_child(p)
		parent.move_child(p, at)
		p.owner = model
		if not edges_before.is_empty():
			ct._set_state(edges_before)
		if p.has_meta("mesh_mirror"):
			_make_ghosts(p)
		_fill_parts()
		select_part(p)
	_do("Delete ECurve object", remove, add, [p])


func _unique(base: String) -> String:
	var names := {}
	for p in parts():
		names[str(p.name)] = true
	if not names.has(base):
		return base
	var i := 2
	while names.has("%s%d" % [base, i]):
		i += 1
	return "%s%d" % [base, i]


# --- the mirror modifier (one of a solid's modifiers - MeshMods) ---------------------------

## The part's mirror modifier set to `mm` ({axes: [x, y, z] bools, clip, merge}; {}: none) - its stack's first
## mirror changed, added or taken off (one undo step).
func set_mirror(p: MeshInstance3D, mm: Dictionary) -> void:
	var st: Array = MeshMods.stack_of(p).duplicate(true)
	var at := -1
	for i in st.size():
		if str(st[i].get("type", "")) == "mirror":
			at = i
			break
	var on: bool = not mm.is_empty() and (mm.get("axes", []) as Array).has(true)
	if not on:
		if at < 0:
			return
		st.remove_at(at)
	else:
		var m: Dictionary = st[at] if at >= 0 else MeshMods.fresh("mirror")
		m["axes"] = (mm["axes"] as Array).duplicate()
		m["clip"] = bool(mm.get("clip", true))
		m["merge"] = float(mm.get("merge", 0.001))
		m["on"] = true
		if at >= 0:
			st[at] = m
		else:
			st.append(m)
	mods.set_stack(p, st, "Mirror modifier")
	_fill_parts()
	if p == part:
		_show_part()


## The mirrored copies shown for a part with a mirror modifier: instances
## of its own mesh, reflected (one for each axis and each pair of axes...).
func _make_ghosts(p: MeshInstance3D) -> void:
	_free_ghosts(p)
	var mm: Dictionary = p.get_meta("mesh_mirror", {})
	if mm.is_empty() or MeshMods.has_boolean(p):   # (a boolean in its stack: its whole result is drawn in its place - MeshMods)
		return
	var axes: Array = mm["axes"]
	var list := []
	for combo in range(1, 8):
		var ok := true
		for a in 3:
			if combo & (1 << a) and not axes[a]:
				ok = false
		if not ok:
			continue
		var g := MeshInstance3D.new()
		g.name = "MirrorGhost"
		g.mesh = p.mesh
		g.set_meta("combo", combo)
		view.sv.add_child(g)
		list.append(g)
	_ghosts[p] = list
	_place_ghosts()


func _free_ghosts(p: MeshInstance3D) -> void:
	for g in _ghosts.get(p, []):
		g.queue_free()
	_ghosts.erase(p)


func _place_ghosts() -> void:
	for p: MeshInstance3D in _ghosts:
		if not is_instance_valid(p):
			continue
		for g: MeshInstance3D in _ghosts[p]:
			var c: int = g.get_meta("combo")
			var s := Vector3(-1 if c & 1 else 1, -1 if c & 2 else 1, -1 if c & 4 else 1)
			g.mesh = p.mesh
			g.visible = p.is_inside_tree() and p.is_visible_in_tree()
			if p.is_inside_tree():
				g.global_transform = p.global_transform * Transform3D(Basis.from_scale(s), Vector3.ZERO)


## The mesh of `p` with its mirror modifier applied.
func mirrored_mesh(p: MeshInstance3D) -> Mesh:
	var mm: Dictionary = p.get_meta("mesh_mirror", {})
	if mm.is_empty():
		return p.mesh
	var e = EditMesh.from_mesh(p.mesh)
	e.apply_mirror(mm["axes"], float(mm.get("merge", 0.001)), bool(mm.get("clip", true)))
	return e.to_mesh()


## Applies the selected part's mirror modifier into its mesh (the modifier goes) - MeshMods.apply.
func apply_mirror() -> void:
	var st: Array = MeshMods.stack_of(part) if part else []
	for i in st.size():
		if str(st[i].get("type", "")) == "mirror":
			mods.apply(part, i)
			return
	_say("The ECurve object has no mirror modifier.")


# --- the T-pose and the weapons ----------------------------------------------------

const TPose := preload("res://scripts/editor/mesh/tpose.gd")
var weapons_shown := true
var _tpose_task := -1
var _tpose_out: Array = []


## The model's characters laid out in a T-pose for editing (arms out, the weapon beside
## them) - or back in their own pose. On a worker; undoable. Saving always writes them
## in their own pose.
func toggle_tpose() -> void:
	if model == null or _tpose_task >= 0:
		return
	if mode == "edit":
		_leave_edit(true)
	var jobs := []   # [part, mesh, mats, back]
	var any_on := false
	for p: MeshInstance3D in parts():
		if p.has_meta("tpose") or p.has_meta("tpose_xf"):
			any_on = true
	var all := parts()
	for p: MeshInstance3D in parts():
		if p.has_meta("weapons_part"):
			all.append(p.get_meta("weapons_part"))   # (hidden weapons turn with the body)
	for p: MeshInstance3D in all:
		if any_on and p.has_meta("tpose"):
			jobs.append([p, p.mesh, p.get_meta("tpose_mats"), true])
		elif not any_on and TPose.can(p):
			var sk := TPose.skeleton_of(p)
			jobs.append([p, p.mesh, TPose.matrices(p, sk, TPose.pose(sk)), false])
	var turned := _tpose_ecurves(any_on)
	if jobs.is_empty():
		if not turned:
			_say("No character here to T-pose (an ECurve object skinned to a skeleton, or ECurve objects moving with bones).")
		return
	_say("Laying it out..." if not any_on else "Back in its own pose...")
	_tpose_out = []
	_tpose_task = WorkerThreadPool.add_task(func():
		var out := []
		for j in jobs:
			out.append(TPose.bake(j[1], j[2], j[3]))
		_tpose_out = [jobs, out], false, "ECurves editor: T-pose")


func _tpose_done() -> void:
	var jobs: Array = _tpose_out[0]
	var outs: Array = _tpose_out[1]
	var before := []
	var after := []
	for i in jobs.size():
		var p: MeshInstance3D = jobs[i][0]
		var back: bool = jobs[i][3]
		var m := TPose.mesh_from(outs[i])
		var mt := func(k: String): return p.get_meta(k) if p.has_meta(k) else null
		before.append([p, p.mesh, p.skin, p.skeleton, mt.call("tpose"), mt.call("tpose_mats"), mt.call("tpose_skin"), mt.call("tpose_skel")])
		if back:
			after.append([p, m, p.get_meta("tpose_skin"), p.get_meta("tpose_skel"), null, null, null, null])
		else:
			after.append([p, m, null, NodePath(""), true, jobs[i][2], p.skin, p.skeleton])
	var put := func(st: Array):
		for e in st:
			var p: MeshInstance3D = e[0]
			p.mesh = e[1]
			p.skin = e[2]
			p.skeleton = e[3]
			for k in 4:
				var key: String = ["tpose", "tpose_mats", "tpose_skin", "tpose_skel"][k]
				if e[4 + k] == null:
					p.remove_meta(key)
				else:
					p.set_meta(key, e[4 + k])

		_em_tm = null
		_place_ghosts()
		_update_ui()
		view.request()
	_do("T-pose", put.bind(after), put.bind(before))
	dirty = true
	var on: bool = not after.is_empty() and after[0][4] == true
	_say("T-pose: arms out, its weapon beside it - edit away; it's saved in its own pose." if on else "Back in its own pose.")
	if on:
		frame_all()


func is_tposed() -> bool:
	for p: MeshInstance3D in parts():
		if p.has_meta("tpose") or p.has_meta("tpose_xf"):
			return true
	return false


## ECurve objects laid out in the T-pose (or back, `back`): each turned whole by the bone it moves with
## (its recipe's "bone_name") - from that bone's rest to its T-pose - its edges with it, nothing reshaped.
## One undo step; saved in its own pose. Whether any was.
func _tpose_ecurves(back: bool) -> bool:
	var before := []
	var after := []
	for p: MeshInstance3D in parts():
		var spec: Dictionary = p.get_meta("curve_solid", {})
		if back:
			if p.has_meta("tpose_xf"):
				before.append([p, p.transform, p.get_meta("tpose_xf")])
				after.append([p, p.get_meta("tpose_xf"), null])
			continue
		var bn := str(spec.get("bone_name", ""))
		if bn == "" or p.has_meta("tpose_xf"):
			continue
		var sk := _rig_of(p)
		if sk == null:
			continue
		var b := sk.find_bone(bn)
		if b < 0:
			b = sk.find_bone(bn.validate_node_name())   # (a model written before bone names were kept: "upper_L")
		if b < 0:
			for k in sk.get_bone_count():
				if sk.get_bone_name(k).validate_node_name() == bn.validate_node_name():
					b = k
					break
		if b < 0:
			continue
		if not sk.has_meta("tpose_g"):
			sk.set_meta("tpose_g", TPose.pose(sk))
		var g: Array = sk.get_meta("tpose_g")
		var delta: Transform3D = (g[b] as Transform3D) * sk.get_bone_global_rest(b).affine_inverse()
		var S: Transform3D = p.get_parent().global_transform.affine_inverse() * sk.global_transform if p.is_inside_tree() and sk.is_inside_tree() else Transform3D()
		before.append([p, p.transform, null])
		after.append([p, S * delta * S.affine_inverse() * p.transform, p.transform])
	if after.is_empty():
		return false
	var put := func(st: Array):
		for e in st:
			(e[0] as Node3D).transform = e[1]
			if e[2] == null:
				(e[0] as Node).remove_meta("tpose_xf")
			else:
				(e[0] as Node).set_meta("tpose_xf", e[2])
		curve_tools.refresh_solids()
		_update_ui()
		view.request()
	_do("T-pose", put.bind(after), put.bind(before))
	dirty = true
	_say("Back in its own pose." if back else "T-pose: arms out, its weapon beside it - edit away; it's saved in its own pose.")
	if not back:
		frame_all()
	return true


## The skeleton ECurve object `p` moves with: its own, else one beside it in its collection (a dropped
## character's "Rig"), else the model's.
func _rig_of(p: MeshInstance3D) -> Skeleton3D:
	var own := p.get_node_or_null(p.skeleton) as Skeleton3D if p.skeleton != NodePath("") else null
	if own:
		return own
	var n: Node = p.get_parent()
	while n != null and n != model.get_parent():
		for c in n.get_children():
			if c is Skeleton3D:
				return c
		n = n.get_parent()
	var all := model.find_children("*", "Skeleton3D", true, false)
	if not all.is_empty():
		return all[0]
	return _borrowed_rig(str((p.get_meta("curve_solid", {}) as Dictionary).get("bone_name", "")))


## (_rig_of) No skeleton in the model - solids that name their bones, brought in from a file saved without
## its rig: the game's characters' own rig (they all share the automaton's bones), the first with that bone.
## Kept beside the editor, never in the model (nothing saved with it); T-pose only.
const RIG_SOURCES := ["player", "minoan", "pirate"]   # (characters - made by the game's code: Stage3D.Characters)

func _borrowed_rig(bone: String) -> Skeleton3D:
	if bone == "":
		return null
	var have: Array = get_meta("tpose_rigs", [])
	for sk in have:
		if is_instance_valid(sk) and (sk as Skeleton3D).find_bone(bone) >= 0:
			return sk
	for f in RIG_SOURCES:
		if have.any(func(sk): return is_instance_valid(sk) and (sk as Node).get_meta("rig_of", "") == f):
			continue
		var ps := Stage3D._scene(f) if Stage3D.has_model(f) else null
		if ps == null:
			continue
		var inst := ps.instantiate()
		var sks := inst.find_children("*", "Skeleton3D", true, false)
		if sks.is_empty():
			inst.free()
			continue
		var sk: Skeleton3D = sks[0]
		sk.get_parent().remove_child(sk)
		for c in sk.get_children():
			c.free()   # (the bones only - no meshes)
		inst.free()
		sk.name = "BorrowedRig"
		sk.set_meta("rig_of", f)
		sk.visible = false
		add_child(sk)
		have = have.filter(func(x): return is_instance_valid(x))
		have.append(sk)
		set_meta("tpose_rigs", have)
		if sk.find_bone(bone) >= 0:
			return sk
	return null


## The model's weapons shown or hidden: hidden, each part's weapon surfaces (by their
## materials: TPose.WEAPON_MATS) are taken out into a part of their own, hidden - not
## drawn, not edited, not picked - and put back when shown, and while saving (the file
## keeps them). Undoable.
func set_weapons(on: bool) -> void:
	if mode == "edit":
		_leave_edit(true)
	var before := []
	var after := []
	var made := []
	var wb := []   # (whole solids that are weapons - an ECurve object's rifle: [solid, shown])
	var wa := []
	for p: MeshInstance3D in parts():
		if p.has_meta("weapon_hidden") or (not p.has_meta("weapons_part") and _whole_weapon(p)):
			if on == p.has_meta("weapon_hidden"):
				wb.append([p, not on])
				wa.append([p, on])
			continue
		var w: MeshInstance3D = p.get_meta("weapons_part") if p.has_meta("weapons_part") else null
		if on and w:
			before.append([p, p.mesh, w, true])
			after.append([p, TPose.join(p.mesh, w.mesh), w, false])
		elif not on and not w:
			var sp := TPose.split_weapons(p)
			if sp[1] == null:
				continue
			var nw := MeshInstance3D.new()
			nw.name = str(p.name) + "_Weapons"
			nw.mesh = sp[1]
			nw.skin = p.skin
			nw.skeleton = p.skeleton
			nw.transform = p.transform
			nw.visible = false
			nw.set_meta("weapons_of", p)
			for k in ["tpose", "tpose_mats", "tpose_skin", "tpose_skel"]:
				if p.has_meta(k):
					nw.set_meta(k, p.get_meta(k))
			made.append(nw)
			before.append([p, p.mesh, nw, false])
			after.append([p, sp[0], nw, true])
	weapons_shown = on
	if after.is_empty() and wa.is_empty():
		_update_ui()
		_say("No weapons on this model." if not on else "Weapons shown.")
		return
	var put := func(st: Array, ws: Array):
		for e in ws:
			# (a weapon solid hidden whole: not drawn, not picked - still saved)
			(e[0] as Node3D).visible = e[1]
			if e[1]:
				(e[0] as Node).remove_meta("weapon_hidden")
			else:
				(e[0] as Node).set_meta("weapon_hidden", true)
		for e in st:
			var p: MeshInstance3D = e[0]
			var w: MeshInstance3D = e[2]
			p.mesh = e[1]
			if e[3]:
				if w.get_parent() == null:
					p.get_parent().add_child(w)
				p.set_meta("weapons_part", w)
			else:
				if w.get_parent():
					w.get_parent().remove_child(w)
				p.remove_meta("weapons_part")
		weapons_shown = (st.is_empty() or not st[0][3]) and (ws.is_empty() or bool(ws[0][1]))
		_em_tm = null
		_outlined = null
		_fill_parts()
		_update_ui()
		view.request()
	_do("Weapons shown" if on else "Weapons hidden", put.bind(after, wa), put.bind(before, wb), made)
	_say("Weapons shown." if on else "Weapons hidden - they're still there and still saved.")


## Whether solid `p` is all weapon (every surface a weapon's material: TPose.WEAPON_MATS) - an ECurve
## object's rifle or bow is a solid of its own.
func _whole_weapon(p: MeshInstance3D) -> bool:
	if p.mesh == null or p.mesh.get_surface_count() == 0:
		return false
	var ws := TPose.weapon_surfaces(p)
	if ws.size() == p.mesh.get_surface_count():
		return true
	# (an ECurve object moving with a weapon's bone - the gun's grey parts)
	var bn := str((p.get_meta("curve_solid", {}) as Dictionary).get("bone_name", "")).to_lower()
	if bn in TPose.WEAPON_BONES:
		return true
	# (its material set on the part, not the mesh)
	var m := p.material_override if p.material_override else p.get_surface_override_material(0)
	return m != null and p.mesh.get_surface_count() == 1 and TPose.is_weapon_material(m.resource_name)


## What the view turns about: in edit mode the selected elements' middle (none selected:
## the view's own target).
func _orbit_pivot() -> Vector3:
	if _pivot_ms == _drag_started:
		return _pivot_cache   # (worked out once a drag)
	_pivot_ms = _drag_started
	_pivot_cache = Vector3.INF
	# (round the selection - the smallest thing picked first: mesh points in edit mode, a curve's point
	# last pressed, the picked curves, the selected solids)
	if mode == "edit" and em and part:
		var sel := selected_points()
		if not sel.is_empty():
			_pivot_cache = part.global_transform * em.centroid(sel)
			return _pivot_cache
	if curve_tools:
		var cp: Vector3 = curve_tools.selection_centre()
		if cp != Vector3.INF:
			_pivot_cache = cp
			return _pivot_cache
	var box := AABB()
	var first := true
	for p: MeshInstance3D in selected_parts():
		if p.mesh == null:
			continue
		var b := p.global_transform * p.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if not first:
		_pivot_cache = box.get_center()
	return _pivot_cache


var _pivot_cache := Vector3.INF
var _pivot_ms := -1
var _drag_started := 0


# --- the selection's outline ----------------------------------------------------

var _outlined: MeshInstance3D


# --- materials ------------------------------------------------------------------

func _show_material_list() -> void:
	var surf: OptionButton = _mat["surface"]
	surf.clear()
	if part:
		for i in part.mesh.get_surface_count():
			var m := part.mesh.surface_get_material(i)
			var nm := ""
			if part.mesh is ArrayMesh:
				nm = (part.mesh as ArrayMesh).surface_get_name(i)
			surf.add_item("%d: %s" % [i + 1, (m.resource_name if m and m.resource_name != "" else nm) if (m or nm != "") else "surface"])
	_show_material()


func _show_material() -> void:
	mat_tools.show_surface(part, _surface_index())


## Gives surface `s` of part `p` material `mat` (undoable).
func set_surface_material(p: MeshInstance3D, s: int, mat: Material) -> void:
	if p == null or s < 0 or s >= p.mesh.get_surface_count():
		return
	_own_materials(p)   # (a generated part's shader on its surfaces first: one changed, the rest kept)
	var mesh: Mesh = p.mesh
	var old := mesh.surface_get_material(s)
	var put := func(m: Material):
		mesh.surface_set_material(s, m)
		if em and p == part and p.mesh == mesh:
			_em_surf_material(s, m)
		if p == part:
			_show_material_list()
			(_mat["surface"] as OptionButton).select(s)
			_show_material()
		view.request()
	_do("Material", put.bind(mat), put.bind(old))


func _em_surf_material(s: int, m: Material) -> void:
	var k := 0
	for es in em.surfs:
		if not es.idx.is_empty():
			if k == s:
				es.material = m
				return
			k += 1


## Changes one property of the selected surface's material (a BaseMaterial3D property name) -
## on every surface using it (the MATERIAL panel: mat_tools.set_value).
func _mat_set(prop: String, v: Variant) -> void:
	_show_material()
	var key := {"albedo_color": "color", "metallic": "metal", "roughness": "rough", "emission_energy_multiplier": "emit", "emission": "emission"}.get(prop, prop) as String
	if v is Color:
		var c: Color = v
		v = [c.r, c.g, c.b, c.a] if key == "color" else [c.r, c.g, c.b]
	mat_tools.set_value(key, v)


# --- binding parts to a character's skeleton (MeshBind) ---------------------------------

const MeshBind := preload("res://scripts/editor/mesh/mesh_bind.gd")
var _bone_pick: OptionButton
var _bones_key := ""


func _build_bind(box: Control) -> void:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 2)
	row.add_theme_constant_override("v_separation", 2)
	row.add_child(_btn("Auto-bind to the skeleton", "m_bind_auto", "", "Skins the selected ECurve object to the character's skeleton: each vertex weighted to its nearest\nbones (up to four), so it moves with the animations. ECurve objects added to a character are bound\nlike this by themselves; again after moving one: it's bound where it is now.", func(): bind_part()))
	_bone_pick = OptionButton.new()
	_bone_pick.focus_mode = Control.FOCUS_NONE
	_bone_pick.add_theme_font_size_override("font_size", 14)
	_bone_pick.custom_minimum_size.x = 110
	_bone_pick.tooltip_text = EditorIcons.tip("Bone to bind to", "", "The bone Bind to bone puts the whole ECurve object on, and ECurve objects from bones starts from (Nearest:\nthe bone nearest the selected ECurve object).")
	row.add_child(_bone_pick)
	row.add_child(_btn("Bind to bone", "m_bind_bone", "", "Skins the whole selected ECurve object to the bone picked beside it - it moves rigidly with that\nbone (a helmet on the head, a sword in the hand).", func(): bind_part(null, _picked_bind())))
	row.add_child(_btn("Unbind", "unlock", "", "Lets the selected ECurve object go of the skeleton: it stays where it's drawn now, unanimated\n(a boolean needs it unbound).", func(): unbind_part()))
	_bone_scope = OptionButton.new()
	_bone_scope.focus_mode = Control.FOCUS_NONE
	_bone_scope.add_theme_font_size_override("font_size", 14)
	for s in BONE_SCOPE_LABELS:
		_bone_scope.add_item(s)
	_bone_scope.tooltip_text = EditorIcons.tip("Bones to make ECurve objects for", "", "Which bones ECurve objects from bones makes an ECurve object for: the bone picked beside Bind to bone (Nearest:\nthe one nearest the selected ECurve object), that bone and every bone below it, or all the bones.")
	row.add_child(_bone_scope)
	row.add_child(_btn("ECurve objects from bones", "m_bone_parts", "", "Makes a body ECurve object for each bone chosen beside it: a rounded loft from the bone to its child,\nas thick as the body's vertices weighted to that bone (else a share of its length), named after\nthe bone and skinned all to it - it moves with the animations. One undo step.", func(): parts_from_bones()))
	box.add_child(row)


## The model's rig ({} - no skinned part).
func _rig() -> Dictionary:
	return MeshBind.rig_of(parts())


func _can_bind() -> bool:
	return part != null and part.mesh != null and not _rig().is_empty() and _rig()["body"] != part


## The bind picked in the panel (-1: the nearest bone to the part).
func _picked_bind() -> int:
	_fill_bones()
	if _bone_pick == null or _bone_pick.selected <= 0:
		return -2
	return int(_bone_pick.get_item_metadata(_bone_pick.selected))


func _fill_bones() -> void:
	if _bone_pick == null:
		return
	var rig := _rig()
	var key := str(rig.get("skin", null)) + str(rig.get("tpose", false))
	if key == _bones_key:
		return
	_bones_key = key
	_bone_pick.clear()
	_bone_pick.add_item("Nearest")
	_bone_pick.set_item_metadata(0, -2)
	if rig.is_empty():
		_bone_pick.disabled = true
		return
	_bone_pick.disabled = false
	var bs := MeshBind.binds(rig)
	for k in bs.size():
		_bone_pick.add_item(str(bs[k][1]))
		_bone_pick.set_item_metadata(_bone_pick.item_count - 1, k)


## A part's binding as it is: [mesh, skin, skeleton, global transform, its metas].
func _bind_state(p: MeshInstance3D) -> Array:
	var mt := {}
	for k in ["tpose", "tpose_mats", "tpose_skin", "tpose_skel", "bound_part", "mesh_shape", "curve_solid"]:
		if p.has_meta(k):
			mt[k] = p.get_meta(k)
	return [p.mesh, p.skin, p.skeleton, p.global_transform, mt]


func _set_bind_state(p: MeshInstance3D, st: Array) -> void:
	p.mesh = st[0]
	p.skin = st[1]
	p.skeleton = st[2]
	if p.is_inside_tree():
		p.global_transform = st[3]
	for k in ["tpose", "tpose_mats", "tpose_skin", "tpose_skel", "bound_part", "mesh_shape", "curve_solid"]:
		if (st[4] as Dictionary).has(k):
			p.set_meta(k, st[4][k])
		else:
			p.remove_meta(k)


## Every ECurve object associated with bones (its recipe's "bone": "auto" - its nearest bones, or a skin
## bind's index) bound to them for now - as it's written, so it moves with the animations in the game;
## a converted skinned solid's weights taken from its old mesh, point by nearest point. [[solid, its
## state before]...] - put back after.
func _apply_bone_links() -> Array:
	var out := []
	var rig := _rig()
	for p: MeshInstance3D in parts():
		var spec: Dictionary = p.get_meta("curve_solid", {})
		if not spec.has("bone") or p.mesh == null:
			continue
		var was := _bind_state(p)
		if p.has_meta("weight_src") and p.has_meta("ecurve_skin"):
			var wc: Array = p.get_meta("weighted", [])
			var m: ArrayMesh = wc[1] if wc.size() == 2 and wc[0] == p.mesh else MeshBind.transfer_weights(p.mesh, p.get_meta("weight_src"))
			if m:
				out.append([p, was])
				p.mesh = m
				p.skin = p.get_meta("ecurve_skin")
			continue
		if rig.is_empty() or rig["body"] == p:
			continue
		var b = spec["bone"]
		var st := _bound_state(p, rig, -1 if str(b) == "auto" else int(b))
		(st[4] as Dictionary)["curve_solid"] = spec
		out.append([p, was])
		_set_bind_state(p, st)
	return out


## Part `p` bound to `rig` (bind >= 0: all to that skin bind) - its state after.
func _bound_state(p: MeshInstance3D, rig: Dictionary, bind := -1) -> Array:
	var m := MeshBind.bound_mesh(p, rig, bind)
	var body: MeshInstance3D = rig["body"]
	var skel: Skeleton3D = rig["skel"]
	var path := p.get_path_to(skel)
	var mt := {"bound_part": true}
	if rig["tpose"]:
		mt["tpose"] = true
		mt["tpose_mats"] = body.get_meta("tpose_mats")
		mt["tpose_skin"] = rig["skin"]
		mt["tpose_skel"] = path
		return [m, null, NodePath(""), body.global_transform, mt]
	return [m, rig["skin"], path, body.global_transform, mt]


## Binds part `p` (the selected one) to the character's skeleton - to its nearest bones,
## or (`bind` >= 0) all to that skin bind, -2: the bone nearest it. One undo step.
func bind_part(p: MeshInstance3D = null, bind := -1) -> bool:
	if p == null:
		p = part
	if mode == "edit":
		_leave_edit(true)
	var rig := _rig()
	if p == null or p.mesh == null or rig.is_empty() or rig["body"] == p:
		_say("Bind: select an ECurve object beside a character's skinned body.")
		return false
	if bind == -2:
		bind = MeshBind.nearest_bind(rig, p.global_transform * p.get_aabb().get_center())
	if p.has_meta("curve_solid"):
		# (an ECurve object: associated with the bones - kept with its recipe, bound as it's saved, so its
		# edits stay free; one undo step)
		var sp0: Dictionary = p.get_meta("curve_solid")
		var sp1: Dictionary = sp0.duplicate()
		sp1["bone"] = "auto" if bind < 0 else bind
		_do("Bones for " + str(p.name), func(): p.set_meta("curve_solid", sp1); _show_part(), func(): p.set_meta("curve_solid", sp0); _show_part())
		_say("%s associated with %s - it moves with the animations once saved." % [p.name, "its nearest bones" if bind < 0 else MeshBind.binds(rig)[bind][1]])
		return true
	var was := _bind_state(p)
	if p.has_meta("bound_part"):   # (bound again: from where it's drawn now)
		_set_bind_state(p, _unbound_state(p, rig))
	var now := _bound_state(p, rig, bind)
	_set_bind_state(p, was)
	_do("Bind " + str(p.name), func(): _set_bind_state(p, now); _fill_parts(); _show_part(); view.request(),
		func(): _set_bind_state(p, was); _fill_parts(); _show_part(); view.request())
	_say("%s bound to %s - it moves with the animations." % [p.name, "the skeleton (its nearest bones)" if bind < 0 else MeshBind.binds(rig)[bind][1]])
	return true


func _unbound_state(p: MeshInstance3D, rig: Dictionary) -> Array:
	var body: MeshInstance3D = rig["body"]
	return [MeshBind.unbound_mesh(p, rig), null, NodePath(""), body.global_transform, {}]


## Lets part `p` (the selected one) go of the skeleton, where it's drawn now. One undo step.
func unbind_part(p: MeshInstance3D = null) -> bool:
	if p == null:
		p = part
	if mode == "edit":
		_leave_edit(true)
	var rig := _rig()
	if p == null or not p.has_meta("bound_part") or rig.is_empty():
		_say("Unbind: select a bound ECurve object.")
		return false
	var was := _bind_state(p)
	var now := _unbound_state(p, rig)
	_do("Unbind " + str(p.name), func(): _set_bind_state(p, now); _fill_parts(); _show_part(); view.request(),
		func(): _set_bind_state(p, was); _fill_parts(); _show_part(); view.request())
	_say("%s unbound: it stays where it is, unanimated." % p.name)
	return true


## A part just added beside a character: bound to its skeleton by itself (once - part of
## the step that added it).
func _bind_new(p: MeshInstance3D) -> void:
	if p.has_meta("bind_tried"):
		return
	p.set_meta("bind_tried", true)
	if p.has_meta("bound_part") or p.mesh == null:
		return
	var rig := _rig()
	if rig.is_empty() or rig["body"] == p:
		return
	if p.has_meta("curve_solid"):
		# (an ECurve object: associated with its nearest bones - bound as it's saved, its edits free)
		var sp: Dictionary = (p.get_meta("curve_solid") as Dictionary).duplicate()
		sp["bone"] = "auto"
		p.set_meta("curve_solid", sp)
		return
	_set_bind_state(p, _bound_state(p, rig))


# --- parts made from a character's bones (BoneParts) -----------------------------------

const BoneParts := preload("res://scripts/editor/mesh/bone_parts.gd")
const BONE_SCOPE_LABELS := ["This bone", "Bone and children", "All bones"]
var _bone_scope: OptionButton


## The bones Parts from bones makes parts for, as picked in the panel ("bone", "children", "all").
func _picked_bone_scope() -> String:
	if _bone_scope == null or _bone_scope.selected < 0:
		return "bone"
	return BoneParts.SCOPES[_bone_scope.selected]


## Makes a body part for each bone of `scope` ("bone": the one picked in the panel - Nearest:
## the bone nearest the selected part; "children": it and every bone below it; "all": every
## bone; "": as picked in the panel) - a rounded loft along the bone, fitted to the Body's
## vertices weighted to it, named after it and skinned all to it, so it moves with the
## animations. `bind`: a skin bind (-3: the one picked in the panel). One undo step; the parts.
func parts_from_bones(scope := "", bind := -3) -> Array:
	if scope == "":
		scope = _picked_bone_scope()
	if mode == "edit":
		_leave_edit(true)
	var rig := _rig()
	if rig.is_empty() or model == null:
		_say("ECurve objects from bones: open a character with a skeleton.")
		return []
	if bind == -3:
		bind = _picked_bind()
	if bind < 0 and scope != "all":
		if part != null and part != rig["body"] and part.mesh != null:
			bind = MeshBind.nearest_bind(rig, part.global_transform * part.get_aabb().get_center())
		else:
			_say("ECurve objects from bones: pick a bone in the panel (or select an ECurve object beside it).")
			return []
	var mat := MeshIO.default_material()
	mat.resource_name = "Bone ECurve objects"
	var made := BoneParts.make(rig, scope, bind, mat)
	if made.is_empty():
		_say("ECurve objects from bones: no bone to make an ECurve object for.")
		return []
	var skel: Skeleton3D = rig["skel"]
	var body: MeshInstance3D = rig["body"]
	var m := model
	var path := NodePath("../" + str(m.get_path_to(skel)))   # (from a part under the model)
	var taken := {}
	for p in parts():
		taken[str(p.name)] = true
	var nodes := []
	for e: Dictionary in made:
		var nm: String = e["name"]
		var i := 2
		while taken.has(nm):
			nm = "%s%d" % [e["name"], i]
			i += 1
		taken[nm] = true
		var mi := MeshInstance3D.new()
		mi.name = nm
		mi.mesh = e["mesh"]
		mi.set_meta("bind_tried", true)
		mi.set_meta("bound_part", true)
		mi.set_meta("bone_part", e["bone"])
		if rig["tpose"]:
			mi.set_meta("tpose", true)
			mi.set_meta("tpose_mats", body.get_meta("tpose_mats"))
			mi.set_meta("tpose_skin", rig["skin"])
			mi.set_meta("tpose_skel", path)
		else:
			mi.skin = rig["skin"]
			mi.skeleton = path
		nodes.append(mi)
	var at := body.global_transform
	var add := func():
		for mi: MeshInstance3D in nodes:
			m.add_child(mi)
			mi.owner = m
			mi.global_transform = at
		_fill_parts()
		select_part(nodes[0])
	var remove := func():
		for mi: MeshInstance3D in nodes:
			m.remove_child(mi)
		if part in nodes:
			part = null
		_fill_parts()
		_show_part()
		_update_ui()
		view.request()
	_do("ECurve objects from bones", add, remove, nodes)
	_say("%d ECurve object%s made from %s - each skinned to its bone, it moves with the animations." % [nodes.size(), "" if nodes.size() == 1 else "s",
		str(made[0]["bone"]) if scope == "bone" else ("the bones below " + str(made[0]["bone"]) if scope == "children" else "every bone")])
	return nodes


# --- a generator's build in the scene (Morpheas: its base) ------------------------------------------

## A part the generator made (Morpheas's base: meta "morpheas_part") - a plain mesh, replaced by a rebuild.
static func is_base(n: Node) -> bool:
	return n != null and is_instance_valid(n) and n.has_meta("morpheas_part")


## The generator's parts going (a rebuild puts new ones in their place): let go of - the selection, edit
## mode on one, a move under way, and the undo steps made on them (nothing to undo them on any more).
func base_parts_gone(gone: Array) -> void:
	var hit := func(n) -> bool:
		if not is_instance_valid(n):
			return true
		for g in gone:
			if is_instance_valid(g) and (n == g or (g as Node).is_ancestor_of(n)):
				return true
		return false
	if mode == "edit" and part and hit.call(part):
		_leave_edit(false)
		_eundo.clear()
		_eredo.clear()
	if not xf.is_empty():
		_cancel_xf()
	sel_parts = sel_parts.filter(func(p): return not hit.call(p))
	if part and hit.call(part):
		part = null
	if _menu_prev and hit.call(_menu_prev):
		_menu_prev = null
	_outlined_more = _outlined_more.filter(func(p): return not hit.call(p))
	for p in _ghosts.keys():
		if hit.call(p):
			_free_ghosts(p)
	_undo = _undo.filter(func(e): return not e.get("base", false))
	_redo = _redo.filter(func(e): return not e.get("base", false))
	_update_ui()


## The generator's parts in (a build shown): the overview and the selection see them.
func base_parts_shown() -> void:
	_fill_parts()
	_update_ui()
	view.request()


## (before a material's given to `p` on its surfaces) Its node-wide material (a generated part's: the
## generator's shader on it) moved onto its surfaces - a mesh of its own first when it's the generator's
## (shared with the build) - so a surface given another keeps the rest as they look.
func _own_materials(p: MeshInstance3D) -> void:
	if p == null or p.material_override == null or p.mesh == null:
		return
	var m: Material = p.material_override
	if is_base(p) and not p.has_meta("own_mesh"):
		p.mesh = p.mesh.duplicate()
		p.set_meta("own_mesh", true)
	for i in p.mesh.get_surface_count():
		if p.mesh.surface_get_material(i) == null:
			p.mesh.surface_set_material(i, m)
	p.material_override = null
