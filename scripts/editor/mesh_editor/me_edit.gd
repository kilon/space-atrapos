@abstract
extends "res://scripts/editor/mesh_editor/me_files.gd"
## MeshEditor 4/7 - edit mode and its tools (extrude, delete, merge, symmetrize...), transforms (G / R / S), the old knife (unreachable),
## dissolve, symmetrize topology.
## MeshEditor is one class in a chain of files, each extending the one before (scripts/editor/mesh_editor/):
## me_base < me_model < me_files < me_edit < me_input < me_screen < mesh_editor.gd - the class the scene uses.
## A function may call any in its own file or below; one defined higher up but called lower down is declared
## @abstract at the end of me_base.

# --- edit mode -----------------------------------------------------------------

func toggle_edit() -> void:
	if mode == "edit":
		_leave_edit(true)
	else:
		enter_edit()


## Edit mode on the selected part (`now`: prepared on this thread whatever its size).
func enter_edit(now := false) -> void:
	if part == null or part.mesh == null or _task >= 0:
		_update_ui()
		return
	if part.has_meta("morpheas_part") and host and host.has_method("base_to_layer"):
		select_part(host.base_to_layer(part))   # (a generator's part: a copy of it in your layer edited - the edit stays through a rebuild)
	var nv := 0
	for i in part.mesh.get_surface_count():
		nv += LodKit.verts(part.mesh, i)
	var m: Mesh = part.mesh
	if now or nv <= BIG:
		_edit_ready(EditMesh.from_mesh(m))
		return
	loading = true
	_say("Preparing %s for editing (%d vertices)..." % [part.name, nv])
	_task_out = []
	_task_kind = "edit"
	_task_part = part
	_task = WorkerThreadPool.add_task(func(): _task_out = [EditMesh.from_mesh(m)], false, "ECurves editor: edit mode")


func _edit_ready(e) -> void:
	em = e
	_ref_key = ""
	_sym_ref()   # (the points as edit mode begins: the sides' pairing)
	mode = "edit"
	_part_mesh_before = part.mesh
	em.update_mesh()
	part.mesh = em.mesh
	_em_tm = null
	_eundo.clear()
	_eredo.clear()
	sel_p = PackedByteArray(); sel_p.resize(em.points.size())
	sel_e = PackedByteArray(); sel_e.resize(em.edge_count())
	sel_t = PackedByteArray(); sel_t.resize(em.tri_count())
	sel_pa = PackedByteArray(); sel_pa.resize(em.points.size())   # (Auto's own points: Auto is the default)
	_place_ghosts()
	_overlays()
	_update_ui()
	_say("Editing %s: %d points, %d faces. 1 / 2 / 3: vertices, edges, faces; Tab: back to the ECurve objects." % [part.name, em.points.size(), em.poly_count()])


## Back to object mode; the edits become one step of the model's undo.
func _leave_edit(keep := true) -> void:
	if em == null:
		mode = "object"
		return
	_cancel_xf()
	knife_cancel()
	_wait_tm()
	var p := part
	if p != null and p.has_meta("mesh_obj_editing"):
		_leave_mesh_obj(p, keep)
		return
	var before := _part_mesh_before
	if em.unused:   # (points dissolved: the vertices nothing uses dropped from the mesh kept)
		em.compact()
		em.update_mesh()
	var after: Mesh = em.mesh
	if not keep:
		p.mesh = before
	elif not _eundo.is_empty():
		# (its vertices edited: a part made from a shape is a plain mesh from now on)
		# (and one made from curves stops following them)
		var shp: Dictionary = p.get_meta("mesh_shape", {})
		var cso: Dictionary = p.get_meta("curve_solid", {})
		p.remove_meta("mesh_shape")
		p.remove_meta("curve_solid")
		var was_obj := p.has_meta(MESH_OBJECT)
		p.set_meta(MESH_OBJECT, true)   # (a mesh as you've edited it: a mesh object - kept so, not made a solid again)
		if not cso.is_empty():
			_say("%s's mesh edited: a plain mesh now - its curves no longer change it (undo: linked again)." % p.name)
		_push("Edit " + str(p.name), func():
			p.mesh = before
			if not shp.is_empty():
				p.set_meta("mesh_shape", shp)
			if not cso.is_empty():
				p.set_meta("curve_solid", cso)
			if not was_obj:
				p.remove_meta(MESH_OBJECT)
			_place_ghosts(); _update_ui(); view.request(), func():
			p.mesh = after
			p.remove_meta("mesh_shape")
			p.remove_meta("curve_solid")
			p.set_meta(MESH_OBJECT, true)
			_place_ghosts(); _update_ui(); view.request())
	em = null
	_em_tm = null
	_eundo.clear()
	_eredo.clear()
	mode = "object"
	view.show_overlays(null, Transform3D(), 0, sel_p, sel_e, sel_t)
	_place_ghosts()
	_update_ui()
	_say("Object mode.")


## A mesh object of the Layers tool (morpheas_mesh_obj.gd) out of Edit mode: its polygons as edited written back to it
## - one undo step (CurveTools.apply_eco), re-meshed (its mirror, subdivision and shading on them again).
func _leave_mesh_obj(p: MeshInstance3D, keep: bool) -> void:
	var MO: GDScript = load("res://scripts/editor/morpheas/morpheas_mesh_obj.gd")
	var st: Dictionary = p.get_meta(MO.EDITING)
	p.remove_meta(MO.EDITING)
	var o0: Dictionary = st["o"]
	var changed := keep and not _eundo.is_empty()
	if em.unused:
		em.compact()
	var o1: Dictionary = MO.from_edit(em, o0) if changed else {}
	em = null
	_em_tm = null
	_eundo.clear()
	_eredo.clear()
	mode = "object"
	view.show_overlays(null, Transform3D(), 0, sel_p, sel_e, sel_t)
	p.mesh = st["mesh"]   # (as it was drawn: re-meshed below when it changed)
	if changed and curve_tools:
		curve_tools.apply_eco(p, o1, "Edit " + str(p.name))
	_place_ghosts()
	_update_ui()
	_say("Object mode." if not changed else "Object mode: %s's mesh kept (%d faces)." % [p.name, (o1["f"] as PackedInt32Array).size() / 4 + (o1.get("ngc", PackedInt32Array()) as PackedInt32Array).size()])


func set_kind(k: int) -> void:
	if k == 3 and sel_kind != 3 and em:
		# (into Auto: the points picked so far kept as points, edges and faces as they are)
		sel_pa = sel_p.duplicate() if sel_kind == 0 else PackedByteArray()
		sel_pa.resize(em.points.size())
	sel_kind = k
	if em:
		_derive_sel()
		_overlays()
	_update_ui()


## The selection's other two forms from the one being edited.
func _derive_sel() -> void:
	_material_follows_selection.call_deferred()
	_sel_version += 1
	var nt: int = em.tri_count()
	var ne: int = em.edge_count()
	if sel_kind == 3:
		# Auto: points, edges and faces each picked as they are; the points moved are all of theirs
		sel_pa.resize(em.points.size())
		em.close_to_polys(sel_t)
		sel_p = sel_pa.duplicate()
		for e in mini(ne, sel_e.size()):
			if sel_e[e]:
				sel_p[em.edges[e * 2]] = 1
				sel_p[em.edges[e * 2 + 1]] = 1
		for t in mini(nt, sel_t.size()):
			if sel_t[t]:
				for k in 3:
					sel_p[em.tris[t * 3 + k]] = 1
		return
	if sel_kind == 1:
		sel_p.fill(0)
		for e in ne:
			if sel_e[e]:
				sel_p[em.edges[e * 2]] = 1
				sel_p[em.edges[e * 2 + 1]] = 1
	elif sel_kind == 2:
		sel_p.fill(0)
		for t in nt:
			if sel_t[t]:
				for k in 3:
					sel_p[em.tris[t * 3 + k]] = 1
	if sel_kind != 1:
		for e in ne:
			sel_e[e] = 1 if sel_p[em.edges[e * 2]] and sel_p[em.edges[e * 2 + 1]] else 0
		if sel_kind == 2:
			# (in face mode an edge is selected only if a selected face has it)
			sel_e.fill(0)
			for t in nt:
				if sel_t[t]:
					for k in 3:
						var ed: int = em.edge(em.tris[t * 3 + k], em.tris[t * 3 + (k + 1) % 3])
						if ed >= 0:
							sel_e[ed] = 1
	if sel_kind != 2:
		for t in nt:
			sel_t[t] = 1 if sel_p[em.tris[t * 3]] and sel_p[em.tris[t * 3 + 1]] and sel_p[em.tris[t * 3 + 2]] else 0
		em.close_to_polys(sel_t)   # (a face selected whole or not at all)


func _resize_sel() -> void:
	sel_pa.resize(em.points.size())
	sel_p.resize(em.points.size())
	sel_e.resize(em.edge_count())
	sel_t.resize(em.tri_count())


## Selects points `ids` (and what they make up), replacing the selection unless `add`.
func select_points(ids: PackedInt32Array, add := false) -> void:
	if not add:
		sel_p.fill(0)
		sel_e.fill(0)
		sel_t.fill(0)
	for p in ids:
		sel_p[p] = 1
	var keep := sel_kind
	sel_kind = 0
	_derive_sel()
	sel_kind = keep
	if keep == 3:
		sel_pa = sel_p.duplicate()
		sel_e.fill(0)
		sel_t.fill(0)
	_overlays()


var _hovering := false   # (an overlay refresh for the hover only: the whole wireframe kept)


func _overlays() -> void:
	_sync_gizmo()
	_sync_sel_coords(true)
	if em == null or part == null:
		return
	view.show_overlays(em, part.global_transform, sel_kind, sel_p, sel_e, sel_t, _focus, _focus_r, _focus_seeds, not _hovering)
	if not _hovering:
		show_stats()


## Records an edit-mode change (before: em.snapshot() taken before it).
func _edit_done(name: String, before: Dictionary) -> void:
	_sel_version += 1
	_edit_count += 1
	_sym_ref()   # (points added or removed - extrude, delete, subdivide: paired again as they are now)
	before["sel"] = [before.get("sel_p", sel_p), before.get("sel_e", sel_e), before.get("sel_t", sel_t), before.get("sel_pa", sel_pa)]
	var after: Dictionary = em.snapshot()
	after["sel"] = [sel_p.duplicate(), sel_e.duplicate(), sel_t.duplicate(), sel_pa.duplicate()]
	_eundo.append({"name": name, "undo": _restore.bind(before), "redo": _restore.bind(after)})
	# (each step holds two copies of the mesh: a big one keeps fewer steps - ~200 MB at most)
	var cap := clampi(int(UNDO_BYTES / maxf(1.0, 2.0 * em.snapshot_bytes())), 8, UNDO_MAX)
	while _eundo.size() > cap:
		_eundo.pop_front()
	_eredo.clear()
	dirty = true
	_mesh_changed()


func _restore(snap: Dictionary) -> void:
	em.restore(snap)
	var s: Array = snap["sel"]
	sel_p = s[0].duplicate()
	sel_e = s[1].duplicate()
	sel_t = s[2].duplicate()
	sel_pa = s[3].duplicate() if s.size() > 3 else sel_p.duplicate()
	_resize_sel()
	_mesh_changed()


func _mesh_changed() -> void:
	set_meta("wire_ver", int(get_meta("wire_ver", 0)) + 1)   # (the wireframe view: drawn again)
	em.update_mesh()
	_start_tm()
	_overlays()


# The picking mesh (a TriangleMesh of the edit mesh) is made again on a worker after each
# edit; the next pick waits for it (by then it's usually done).
var _tm_task := -1
var _tm_out: Array = []


func _start_tm() -> void:
	_wait_tm()
	_em_tm = null
	var pts: PackedVector3Array = em.points.duplicate()
	var tr: PackedInt32Array = em.tris   # (never changed in place)
	var out: Array = []
	_tm_out = out
	_tm_task = WorkerThreadPool.add_task(func(): out.append(EditMesh.make_triangle_mesh(pts, tr)), false, "ECurves editor: picking")


func _wait_tm() -> void:
	if _tm_task < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_tm_task)
	_tm_task = -1
	if not _tm_out.is_empty():
		_em_tm = _tm_out[0]
	_tm_out = []


## An edit-mode operation: Extrude, Delete, Merge, Subdivide, Flip normals,
## Recalc normals, Select all.
func _edit_action(what: String) -> void:
	if em == null:
		enter_edit(true)
		if em == null:
			return
	match what:
		"Extrude": extrude()
		"Delete": delete_selected()
		"Merge": merge_selected()
		"Subdivide": subdivide()
		"Dissolve": dissolve_selected()
		"Flip normals": flip_normals()
		"Recalc normals": recalc_normals()
		"Select all": select_all(true)
		"Material island": select_material_island()
		"Spherize": spherize()
		"Curve deform": deform.begin_curve()
		"Flatten": deform.begin_flatten()


## Select island by material: from each selected face (none selected: the faces round the selected
## points, else the face under the mouse), every face reached across shared edges whose surface has
## the same material - stopping where another material starts. Adds to the selection.
## Spherize (Shift+Alt+S): the selected points pushed onto a sphere round their middle - as big as
## they are from it on average - by a strength from 0 (as they were) to 1 (a sphere): the mouse's
## distance from the middle (twice as far as it began: all the way), or a digit typed (1-9: 10-90%,
## 0: 100%). Click keeps it, right-click / Esc cancels; proportional editing and symmetry apply.
func spherize() -> void:
	if mode != "edit" or em == null:
		_say("Spherize works on points: Tab into edit mode and select some.")
		return
	if selected_points().size() < 3:
		_say("Spherize needs at least three points selected.")
		return
	begin_transform("SPH")


func _spherize_step(m0: Vector2, m: Vector2, ps: Vector2) -> void:
	var f: float = xf["sph_f"]
	if f < 0.0:
		f = clampf((m - ps).length() / maxf(1.0, (m0 - ps).length()) - 1.0, 0.0, 1.0)
	var c: Vector3 = xf["sph_c"]
	var r: float = xf["sph_r"]
	var ids: PackedInt32Array = xf["ids"]
	var orig: PackedVector3Array = xf["orig"]
	var w: PackedFloat32Array = xf["w"]
	for k in ids.size():
		var o := orig[k]
		var d := o - c
		var on := c + d.normalized() * r if d.length() > 1e-7 else o
		em.points[ids[k]] = o.lerp(on, f * w[k])
	view.hint = "Spherize  %d%%   (mouse: further out - rounder · 1-9: 10-90%%, 0: 100%% · click: done · right-click / Esc: cancel)" % roundi(f * 100.0)


func select_material_island() -> int:
	if em == null or part == null:
		return 0
	var nt: int = em.tri_count()
	var seeds := PackedInt32Array()
	for t in mini(nt, sel_t.size()):
		if sel_t[t]:
			seeds.append(t)
	if seeds.is_empty():
		for t in nt:
			for k in 3:
				if sel_p[em.tris[t * 3 + k]]:
					seeds.append(t)
					break
	if seeds.is_empty():
		var t := _pick_tri(_mouse)
		if t >= 0:
			seeds.append(t)
	if seeds.is_empty():
		_say("Select a face (or point at one) first.")
		return 0
	var mat_of := func(t: int) -> Variant:
		var sf: int = em.tri_surf[t]
		return part.mesh.surface_get_material(sf) if sf < part.mesh.get_surface_count() else sf
	var seen := PackedByteArray()
	seen.resize(nt)
	var stack: Array = []
	for t in seeds:
		seen[t] = 1
		stack.append(t)
	var n := 0
	while not stack.is_empty():
		var t: int = stack.pop_back()
		n += 1
		var m = mat_of.call(t)
		for k in 3:
			var e: int = em.tri_edges[t * 3 + k]
			if e < 0:
				continue
			var across := [em.edge_tris[e * 2], em.edge_tris[e * 2 + 1]]
			if em.edge_more.has(e):
				across.append_array(Array(em.edge_more[e]))
			for o in across:
				if o < 0 or o >= nt or seen[o]:
					continue
				if mat_of.call(o) != m:
					continue   # (another material: the island's edge)
				seen[o] = 1
				stack.append(o)
	for t in nt:
		if seen[t]:
			sel_t[t] = 1
	if sel_kind == 0 or sel_kind == 1:
		set_kind(2)   # (faces picked: shown as faces)
	_derive_sel()
	_overlays()
	_say("Material island: %d triangles of the same material selected." % n)
	return n


func _snap() -> Dictionary:
	var s: Dictionary = em.snapshot()
	s["sel_p"] = sel_p.duplicate()
	s["sel_e"] = sel_e.duplicate()
	s["sel_t"] = sel_t.duplicate()
	s["sel_pa"] = sel_pa.duplicate()
	return s


## The faces the selection makes up (face mode: those picked).
func _sel_tris() -> PackedByteArray:
	return sel_t.duplicate()


func select_all(on: bool) -> void:
	if em == null:
		return
	sel_p.fill(1 if on else 0)
	sel_e.fill(1 if on else 0)
	sel_t.fill(1 if on else 0)
	sel_pa.resize(sel_p.size())
	sel_pa.fill(1 if on else 0)
	_overlays()


## Extrude, as Blender's: whole faces in the selection - the faces pulled out (along their normal); else edges - each
## a new face strip (vertices selected: the edges between them); a vertex alone can't be (no loose edges here - said so).
func extrude(then_move := true) -> PackedInt32Array:
	var ts := _sel_tris()
	if not ts.has(1):   # (whole faces in the selection - any select mode: the faces, as Blender's extrude region)
		var es := PackedInt32Array()
		for e in em.edge_count():
			var on: bool = sel_e[e] if sel_kind == 1 or sel_kind == 3 else (sel_p[em.edges[e * 2]] and sel_p[em.edges[e * 2 + 1]])
			if sel_kind == 3 and not on:
				on = sel_pa[em.edges[e * 2]] and sel_pa[em.edges[e * 2 + 1]]
			if on and not em.edge_inner[e]:
				es.append(e)
		if not es.is_empty():
			return extrude_edges(es, then_move)
		_say("Extrude: select faces, edges or two vertices joined by an edge (a vertex alone: no loose edges in a mesh object).")
		return PackedInt32Array()
	var before := _snap()
	# their average normal (local): the way the new faces go
	var n := Vector3.ZERO
	for t in ts.size():
		if ts[t]:
			var a: Vector3 = em.points[em.tris[t * 3]]
			var b: Vector3 = em.points[em.tris[t * 3 + 1]]
			var c: Vector3 = em.points[em.tris[t * 3 + 2]]
			n += (a - c).cross(a - b)
	var top: PackedInt32Array = em.extrude(ts)
	_resize_sel()
	var flag := PackedByteArray()
	flag.resize(em.points.size())
	for p in top:
		flag[p] = 1
	sel_p.fill(0)
	sel_e.fill(0)
	sel_t.fill(0)
	for p in top:
		sel_p[p] = 1
	for t in em.tri_count():
		sel_t[t] = 1 if flag[em.tris[t * 3]] and flag[em.tris[t * 3 + 1]] and flag[em.tris[t * 3 + 2]] else 0
	var keep := sel_kind
	sel_kind = 2
	_derive_sel()
	sel_kind = keep
	if keep != 2:
		sel_kind = 0
		_derive_sel()
		sel_kind = keep
	if keep == 3:   # (Auto: the new faces picked)
		sel_pa.fill(0)
		sel_e.fill(0)
		_derive_sel()
	_edit_done("Extrude", before)
	if then_move and n.length() > 1e-9:
		begin_transform("G", (part.global_basis * n).normalized())
	return top


## Edges `es` extruded (EditMesh.extrude_edges): the new edges selected, then moved with the mouse (G, free).
func extrude_edges(es: PackedInt32Array, then_move := true) -> PackedInt32Array:
	var before := _snap()
	var top: PackedInt32Array = em.extrude_edges(es)
	if top.is_empty():
		_say("Extrude: nothing to extrude.")
		return top
	_resize_sel()
	sel_p.fill(0)
	sel_e.fill(0)
	sel_t.fill(0)
	sel_pa.fill(0)
	for p in top:
		sel_p[p] = 1
		sel_pa[p] = 1
	var keep := sel_kind
	sel_kind = 0
	_derive_sel()   # (the new edges between the new points: selected)
	sel_kind = keep
	if keep == 3:
		sel_pa.fill(0)   # (Auto: the new edges picked, not their points alone)
	_edit_done("Extrude edges", before)
	_say("Extruded %d edge%s - move them (click keeps, right-click leaves them in place)." % [es.size(), "" if es.size() == 1 else "s"])
	if then_move:
		begin_transform("G")
	return top


func delete_selected() -> void:
	var ts := PackedByteArray()
	ts.resize(em.tri_count())
	for t in em.tri_count():
		var a: int = em.tris[t * 3]; var b: int = em.tris[t * 3 + 1]; var c: int = em.tris[t * 3 + 2]
		match sel_kind:
			0: ts[t] = 1 if sel_p[a] or sel_p[b] or sel_p[c] else 0
			1:
				var ab: int = em.edge(a, b); var bc: int = em.edge(b, c); var ca: int = em.edge(c, a)
				ts[t] = 1 if (ab >= 0 and sel_e[ab]) or (bc >= 0 and sel_e[bc]) or (ca >= 0 and sel_e[ca]) else 0
			2: ts[t] = sel_t[t]
			3:
				var ab: int = em.edge(a, b); var bc: int = em.edge(b, c); var ca: int = em.edge(c, a)
				ts[t] = 1 if sel_t[t] or sel_pa[a] or sel_pa[b] or sel_pa[c] or (ab >= 0 and sel_e[ab]) or (bc >= 0 and sel_e[bc]) or (ca >= 0 and sel_e[ca]) else 0
	ts = em.grow_to_polys(ts)   # (a face goes whole)
	if not ts.has(1):
		_say("Nothing selected to delete.")
		return
	var before := _snap()
	em.delete_tris(ts)
	_resize_sel()
	select_all(false)
	_edit_done("Delete", before)


func merge_selected() -> void:
	var ids := selected_points()
	if ids.size() < 2:
		_say("Merge: select two points or more.")
		return
	var before := _snap()
	var p: int = em.merge(ids)
	_resize_sel()
	select_all(false)
	if p >= 0:
		sel_p[p] = 1
		if sel_kind == 3:
			sel_pa[p] = 1
		set_kind(sel_kind)
	_edit_done("Merge", before)


func subdivide() -> void:
	var ts := _sel_tris()
	if not ts.has(1):
		_say("Subdivide: select faces first.")
		return
	var before := _snap()
	var pts: PackedInt32Array = em.subdivide(ts)
	_resize_sel()
	select_points(pts)
	_edit_done("Subdivide", before)


func flip_normals() -> void:
	var before := _snap()
	var ts := _sel_tris()
	em.flip(ts if ts.has(1) else PackedByteArray())
	_edit_done("Flip normals", before)


func recalc_normals() -> void:
	var before := _snap()
	em.recalc_normals()
	_edit_done("Recalc normals", before)


func _sym_axis() -> int:
	for a in 3:
		if sym[a]:
			return a
	return 0


## Copies the `positive` side of `axis` onto the other (in edit mode: the part being edited).
## Symmetrize: one side copied onto the other across `axis` - each point's twin found where
## the two sides last matched (the points as edit mode began, or as the last symmetrize left
## them: SymRef), so twins are still paired after one side's been moved. `auto`: from the
## side that's been changed since then onto the other (else `positive`: + onto -).
func symmetrize(axis := 0, positive := true, auto := false) -> void:
	if em == null:
		enter_edit(true)
		if em == null:
			return
	_sym_ref()
	var ref: PackedVector3Array = _ref_pts
	var m := _mirror_map(axis)
	var tol: float = maxf(em.aabb().size.length() * 0.0005, 0.0005)
	if auto:
		var moved := [0.0, 0.0]   # (how far each side's points moved since they matched: - side, + side)
		for i in mini(ref.size(), em.points.size()):
			if absf(ref[i][axis]) > tol:
				moved[1 if ref[i][axis] > 0.0 else 0] += (em.points[i] as Vector3).distance_to(ref[i])
		if moved[0] > 0.0 or moved[1] > 0.0:
			positive = moved[1] >= moved[0]
	var sgn := 1.0 if positive else -1.0
	var before := _snap()
	var pts: PackedVector3Array = em.points
	var changed := 0
	var unpaired := 0
	for i in mini(ref.size(), pts.size()):
		var side := ref[i][axis] * sgn
		if absf(ref[i][axis]) <= tol:
			if pts[i][axis] != 0.0:   # (on the seam: kept on it)
				pts[i][axis] = 0.0
				changed += 1
			continue
		if side < 0.0:
			continue
		var j: int = m[i]
		if j < 0 or j == i:
			unpaired += 1
			continue
		var want: Vector3 = em.mirrored(pts[i], axis)
		if not pts[j].is_equal_approx(want):
			pts[j] = want
			changed += 1
	if changed == 0:
		_say("Symmetrize: the two sides already match." + (" (%d points have no twin)" % unpaired if unpaired > 0 else ""))
		return
	em.points = pts
	em.sync()
	em.recalc_normals()
	_edit_done("Symmetrize", before)
	_ref_key = ""
	_sym_ref()   # (the sides match again: pairing from here on)
	_say("Symmetrize: %d points moved (%s%s onto the other side)%s." % [changed, "+" if positive else "-", "XYZ"[axis],
		(" - %d points have no twin" % unpaired) if unpaired > 0 else ""])
var _ref_key := ""


func _sym_ref() -> void:
	var k := "%d|%d|%d" % [em.get_instance_id(), em.topo, em.points.size()]
	if k != _ref_key:
		_ref_key = k
		_ref_pts = em.points.duplicate()
		_mm.clear()
		_tri_of.clear()


# --- transforms -------------------------------------------------------------

## Starts moving (G), rotating (R) or scaling (S) the selection - the part in
## object mode, the points in edit mode - with the mouse; `axis`: a locked
## direction (world) for a move.
func begin_transform(kind: String, axis := Vector3.ZERO) -> void:
	if curve_tools and curve_tools.ec_edit and mode == "object":
		curve_tools.begin_xf(kind, axis, _mouse, "gizmo" if bool(get("_gizmo_drag")) else "")   # (ECurves' Edit mode: its cage's points)
		return
	_cancel_xf()
	var x := {"kind": kind, "axis": -1, "dir": axis, "m0": _mouse}
	if mode == "object":
		if part == null or kind in ["SPH", "CRV", "FLT"]:
			return   # (spherize: points - edit mode)
		x["orig"] = part.global_transform
		# (every selected solid moves; a part - a group - whose solids are all selected moves as one)
		var nodes := xf_nodes()
		var origs := []
		for n: Node3D in nodes:
			origs.append(n.global_transform)
		x["nodes"] = nodes
		x["origs"] = origs
		x["pivot"] = xf_centre(nodes)   # (the objects' own middle - their nodes often sit at the world's origin)
	else:
		if em == null:
			return
		var sel := selected_points()
		if sel.is_empty():
			_say("Select something first.")
			return
		x["sel"] = sel
		x["snap"] = _snap()
		x["pivot"] = part.global_transform * em.centroid(sel)
		_xf_influence(x)
		if kind == "SPH":
			# (the sphere: round the selection's middle, as big as its points are from it on average)
			var c: Vector3 = em.centroid(sel)
			var r := 0.0
			for i in sel:
				r += (em.points[i] as Vector3).distance_to(c)
			x["sph_c"] = c
			x["sph_r"] = r / maxf(1.0, sel.size())
			x["sph_f"] = -1.0   # (by the mouse until a digit's typed)
	xf = x
	_xf_update()


## The points a transform moves: the selection, its proportional falloff, the
## symmetry twins and the clipping sides - and their vertices.
func _xf_influence(x: Dictionary) -> void:
	var r := prop_radius if prop_on else 0.0
	var inf: Array = em.influence(x["sel"], r, prop_falloff, prop_connected)
	var ids: PackedInt32Array = inf[0]
	var w: PackedFloat32Array = inf[1]
	var moving := PackedByteArray()
	moving.resize(em.points.size())
	for p in ids:
		moving[p] = 1
	# symmetry: each moved point's twin follows it (both moved: the + side leads)
	var pairs := PackedInt32Array()
	var lead := ids.duplicate()
	var driven := PackedByteArray()
	driven.resize(em.points.size())
	for a in 3:
		if not sym[a]:
			continue
		var mm: PackedInt32Array = em.mirror_map(a)
		var now := lead.duplicate()
		for p in now:
			var q := mm[p]
			if q < 0 or q == p or driven[p]:
				continue
			if moving[q] and em.points[p][a] < 0.0:
				continue   # (its twin leads)
			if not driven[q]:
				driven[q] = 1
				pairs.append_array(PackedInt32Array([p, q, a]))
				if not moving[q]:
					moving[q] = 1
					lead.append(q)
	# the twins led by others aren't moved by the transform themselves
	var ids2 := PackedInt32Array()
	var w2 := PackedFloat32Array()
	for k in ids.size():
		if not driven[ids[k]]:
			ids2.append(ids[k])
			w2.append(w[k])
	var all := ids2.duplicate()
	for i in range(0, pairs.size(), 3):
		all.append(pairs[i + 1])
	var orig := PackedVector3Array()
	for p in ids2:
		orig.append(em.points[p])
	# the mirror modifier's clipping
	var mm: Dictionary = part.get_meta("mesh_mirror", {})
	var clip_axes := [false, false, false]
	var side := PackedFloat32Array()
	if not mm.is_empty() and mm.get("clip", true):
		clip_axes = mm["axes"]
		var tol := float(mm.get("merge", 0.001))
		for p in all:
			for a in 3:
				var c: float = em.points[p][a]
				side.append(0.0 if absf(c) <= tol else signf(c))
	x["ids"] = ids2
	x["w"] = w2
	x["orig"] = orig
	x["pairs"] = pairs
	x["all"] = all
	x["clip_axes"] = clip_axes
	x["side"] = side
	x["verts"] = em.verts_of(all)


func _xf_update() -> void:
	if xf.is_empty():
		return
	if xf.has("step"):   # (a tool's own: mesh_ops' inset and loop slide)
		(xf["step"] as Callable).call()
		return
	var pivot: Vector3 = xf["pivot"]
	var m0: Vector2 = xf["m0"]
	var m := _mouse
	var t := Transform3D()
	var ax: int = xf["axis"]
	var dir: Vector3 = xf["dir"]
	var lock := Vector3.ZERO
	if ax >= 0:
		lock = Vector3.ZERO
		lock[ax] = 1.0
	elif dir != Vector3.ZERO:
		lock = dir
	var ps := view.project(pivot)
	# The locked axis drawn through what's moving (in its colour - X red, Y green, Z blue).
	if xf.has("plane"):
		pass   # (a perspective move draws its own snapped axis: _perspective_step)
	elif lock != Vector3.ZERO:
		var ln := lock.normalized()
		var col := Color(1, 1, 1, 0.9)
		if xf.has("axis_k"):
			col = MeshView.AXIS_COL[int(xf["axis_k"])]
		else:
			for k in 3:
				if absf(absf(ln[k]) - 1.0) < 0.001:
					col = MeshView.AXIS_COL[k]
		view.axis_line = {"at": pivot, "dir": ln, "col": col}
	else:
		view.axis_line = {}
	if xf.has("plane"):
		view.hint = ""
	match xf["kind"]:
		"G":
			var d: Vector3
			if xf.has("plane"):
				d = _perspective_step(pivot, m0, m)
			elif lock != Vector3.ZERO:
				d = view.on_line(m, pivot, lock) - view.on_line(m0, pivot, lock)
			else:
				d = view.on_view_plane(m, pivot) - view.on_view_plane(m0, pivot)
			if mode == "object" and curve_tools and curve_tools.has_method("snap_object_move"):
				d = curve_tools.snap_object_move(xf, d)   # (Snap enable: onto other objects' vertices, lined up with them - §4.5)
			elif mode == "edit" and curve_tools and curve_tools.has_method("snap_mesh_move"):
				d = curve_tools.snap_mesh_move(xf, d)   # (the same, for a mesh's points: onto vertices, lined up with them)
			t = Transform3D(Basis(), d)
			view.hint = (view.hint if xf.has("plane") else "") + "Move  %.3f, %.3f, %.3f" % [d.x, d.y, d.z]
		"R":
			var a0 := (m0 - ps).angle()
			var a1 := (m - ps).angle()
			var ang := a1 - a0
			var vz: Vector3 = view.cam.global_basis.z
			var axis := vz if lock == Vector3.ZERO else lock * (1.0 if lock.dot(vz) >= 0.0 else -1.0)
			var b := Basis(axis.normalized(), -ang)
			t = Transform3D(b, pivot - b * pivot)
			view.hint = "Rotate  %.1f°" % rad_to_deg(-ang)
		"S":
			var f := (m - ps).length() / maxf(1.0, (m0 - ps).length())
			var b := Basis.from_scale(Vector3(f, f, f))
			if lock != Vector3.ZERO:   # (an axis - typed X / Y / Z, or the gizmo's box on one: stretched along it only)
				var l := lock.normalized()
				b = Basis(Vector3.RIGHT + l * ((f - 1.0) * l.x), Vector3.UP + l * ((f - 1.0) * l.y), Vector3.BACK + l * ((f - 1.0) * l.z))
			t = Transform3D(b, pivot - b * pivot)
			view.hint = "Scale  %.3f" % f
	var dir_name := ""
	if dir != Vector3.ZERO and xf.has("axis_k"):
		dir_name = "   " + (["along its surface (X)", "across its surface (Y)", "along its normal (Z)"][int(xf["axis_k"])] if mode == "edit" else "its own " + "XYZ"[int(xf["axis_k"])])
	elif dir != Vector3.ZERO:
		dir_name = "   along the normal"
		for k in 3:
			if absf(absf(dir.normalized()[k]) - 1.0) < 0.001:
				dir_name = "   axis " + "XYZ"[k]
	view.hint += ("   axis " + "XYZ"[ax] if ax >= 0 else dir_name) + "   (X / Y / Z: lock an axis · click / Enter: done · right-click / Esc: cancel%s)" % (" · wheel: radius" if prop_on and mode == "edit" else "")
	if mode == "object":
		_set_xfs(xf, t)
		_syncing = true
		_show_part()
		_syncing = false
		_place_ghosts()
		view.request()
		return
	var g := part.global_transform
	var local := g.affine_inverse() * t * g
	if xf["kind"] == "SPH":
		_spherize_step(m0, m, ps)
	elif xf["kind"] in DeformTools.KINDS:
		deform.step(m0, m, ps)
	else:
		em.place(xf["ids"], xf["orig"], xf["w"], local)
	em.follow(xf["pairs"])
	if (xf["clip_axes"] as Array).has(true):
		em.clip(xf["all"], xf["side"], xf["clip_axes"])
	em.sync(xf["verts"])
	_refill = true
	_sync_sel_coords()
	if prop_on:
		view.circle_at = ps
		var r_world := prop_radius * g.basis.get_scale().x
		view.circle_r = (view.project(pivot + view.cam.global_basis.x * r_world) - ps).length()
	view.request()


## Done: the transform stays (one undo step).
func confirm_transform() -> void:
	if view:
		view.axis_line = {}
		view.queue_redraw()
	call_deferred("_sync_gizmo")
	if xf.is_empty():
		return
	var x := xf
	xf = {}
	_clear_snap_marks()
	view.hint = ""
	view.circle_r = 0.0
	if mode == "object":
		var nodes: Array = x.get("nodes", [part])
		var before: Array = x.get("origs", [x["orig"]])
		var after := nodes.map(func(n: Node3D): return n.global_transform)
		if host and host.has_method("snap_after_move"):
			host.snap_after_move(nodes)   # (Morpheas: a part moved near a socket of its kind snapped onto it)
			after = nodes.map(func(n: Node3D): return n.global_transform)
		if before != after:
			_push("Transform", _put_xfs.bind(nodes, before), _put_xfs.bind(nodes, after))
		_transformed()
		return
	_refill = false
	em.recalc_normals(x["verts"])
	mesh_ops.after_transform(x)   # (Auto merge: what it moved onto other points welded - in the same step)
	if x.has("name"):
		_edit_done(x["name"], x["snap"])
		return
	_edit_done({"G": "Move", "R": "Rotate", "S": "Scale", "SPH": "Spherize", "CRV": "Curve deform", "FLT": "Flatten"}.get(x["kind"], "Edit"), x["snap"])


## The middle of what an object-mode transform moves: the centre of the nodes' meshes' bounds in
## the world (an ECurve object's node sits at its layer's origin, its points carry the place);
## the nodes' positions only when nothing has a mesh.
func xf_centre(nodes: Array) -> Vector3:
	var box := AABB()
	var got := false
	var mid := Vector3.ZERO
	for n: Node3D in nodes:
		if n == null or not is_instance_valid(n):
			continue
		mid += n.global_position
		var vis: Array = [n] if n is VisualInstance3D else []
		vis.append_array(n.find_children("*", "VisualInstance3D", true, false))
		for v: VisualInstance3D in vis:
			var b := v.get_aabb()
			if b.size == Vector3.ZERO and b.position == Vector3.ZERO:
				continue
			b = v.global_transform * b
			box = b if not got else box.merge(b)
			got = true
	if got:
		return box.get_center()
	return mid / maxf(1.0, float(nodes.size())) if not nodes.is_empty() else (part.global_position if part else Vector3.ZERO)


## What an object-mode transform moves: the selected parts - each part (a group of solids) whose
## solids are all selected as one - and nothing whose parent moves already.
func xf_nodes() -> Array:
	var sel := selected_parts()
	var out: Array = []
	for p: Node3D in sel:
		var n: Node3D = p
		var g := curve_tools.group_of(p)
		while g and curve_tools.group_parts(g).all(func(q): return q in sel):
			n = g
			g = curve_tools.group_of(g)
		if not n in out:
			out.append(n)
	out = out.filter(func(n): return not out.any(func(o): return o != n and o.is_ancestor_of(n)))
	return out if not out.is_empty() else [part]


func _set_xfs(x: Dictionary, t: Transform3D) -> void:
	var nodes: Array = x.get("nodes", [part])
	var origs: Array = x.get("origs", [x["orig"]])
	for i in nodes.size():
		if is_instance_valid(nodes[i]):
			(nodes[i] as Node3D).global_transform = t * (origs[i] as Transform3D)
	if host and host.has_method("snap_while_moving"):
		host.snap_while_moving(nodes)   # (Morpheas: a part brought right up to a socket of its kind snaps there as it moves)


func _put_xfs(nodes: Array, xfs: Array) -> void:
	for i in nodes.size():
		if is_instance_valid(nodes[i]):
			(nodes[i] as Node3D).global_transform = xfs[i]
	_transformed()


## A move's snap marks (the guides it lined up with, the vertex it landed on - ct_input.gd snap_mesh_move /
## snap_object_move) gone the moment it ends, not left drawn till the view next moves.
func _clear_snap_marks() -> void:
	if curve_tools == null:
		return
	curve_tools.set_meta("obj_guides", [])
	curve_tools.set_meta("obj_snapped", Vector3.INF)
	var l: Variant = curve_tools.get("layer")
	if l is CanvasItem:
		(l as CanvasItem).queue_redraw()


func _cancel_xf() -> void:
	if view:
		view.axis_line = {}
		view.queue_redraw()
	if xf.is_empty():
		return
	var x := xf
	xf = {}
	_clear_snap_marks()
	view.hint = ""
	view.circle_r = 0.0
	if mode == "object":
		if part:
			_put_xfs(x.get("nodes", [part]), x.get("origs", [x["orig"]]))
		return
	if x.has("on_cancel"):   # (a tool's own: an inset undone, a loop slide kept in the middle)
		(x["on_cancel"] as Callable).call(x)
		return
	if em:
		_refill = false
		em.restore(x["snap"])
		_mesh_changed()


## Edit-mode move by `d` (local units) of the selection, as G would (with
## proportional editing, symmetry and clipping) - for tests and typed moves.
func move_selection(d: Vector3) -> void:
	if em == null:
		return
	var x := {"kind": "G", "axis": -1, "dir": Vector3.ZERO, "m0": _mouse}
	x["sel"] = selected_points()
	if (x["sel"] as PackedInt32Array).is_empty():
		return
	x["snap"] = _snap()
	x["pivot"] = part.global_transform * em.centroid(x["sel"])
	_xf_influence(x)
	em.place(x["ids"], x["orig"], x["w"], Transform3D(Basis(), d))
	em.follow(x["pairs"])
	if (x["clip_axes"] as Array).has(true):
		em.clip(x["all"], x["side"], x["clip_axes"])
	em.sync(x["verts"])
	xf = x
	confirm_transform()
var _focus := Vector3.INF          # the hovered spot (the part's space)
var _focus_r := 0.0
var _focus_seeds := PackedInt32Array()


# --- Auto select (4): a click picks what's under it - a point, else an edge, else the face ---------

## The points picked as points in Auto (sel_p: theirs and those of the edges and faces picked).
var sel_pa := PackedByteArray()


var _edit_count := 0    # (each edit: the mirror maps made again when next needed)
var _sel_version := 0     # (each selection change or edit: the selection's frame worked out again when next needed)


# --- the knife (no button or key since 2026-12-10: loop cut replaces it - its state kept for running objects) ---
# Click points on the surface: the cut runs over the faces between them (each click snaps
# to a face's corner or the middle of a side when near - Ctrl: not); Enter or Space cuts,
# Backspace takes the last point back, Esc or a right click stops. Shift+K cuts right
# through the part, front and back, along the line drawn on the screen. With symmetry
# on, the mirror images are cut too.

## The cut being drawn ({} - none): "clicks" ([{o, d: the ray (part space), eye, persp,
## pos, node}]), "through".
var knife := {}
var _knife_centre := Vector3.ZERO
var _ngons_btn: Button
const SNAP_PX := 14.0


func begin_knife(through := false) -> void:
	if mode != "edit" or em == null or part == null:
		_say("Knife: select an object and press Tab for edit mode first.")
		return
	_cancel_xf()
	knife = {"clicks": [], "through": through}
	_knife_centre = em.aabb().get_center()
	view.knife_on = true
	view.knife_through = through
	_sync_gizmo()
	_knife_show()
	_say(("Cut through: click two points across the object" if through else "Knife: click points on the surface (the first again closes a shape: a triangle, any n-gon)") +
		" - Enter or Space cuts, Backspace takes one back, Esc stops (Ctrl: no snapping).")


## The pointer over the view a knife while a knife is on (the mesh's, K - or ECurves', its knife), its tip
## where the cut lands; the plain pointer again when it's off or off the view. Checked each frame.
func knife_cursor() -> void:
	var on: bool = view != null and is_visible_in_tree() and (not knife.is_empty() or (curve_tools != null and curve_tools.has_meta("knife"))) \
		and view.get_global_rect().has_point(view.get_global_mouse_position())
	if on == bool(get_meta("knife_cursor", false)):
		return
	set_meta("knife_cursor", on)
	if on:
		Input.set_custom_mouse_cursor(EditorIcons.knife_cursor(), Input.CURSOR_ARROW, EditorIcons.KNIFE_TIP)
	else:
		load("res://scripts/ui/neon_cursor.gd").use(true)   # (the game's cursor back)


func knife_cancel() -> void:
	if knife.is_empty():
		return
	knife = {}
	_sync_gizmo()
	if view:
		view.knife_on = false
		view.knife_pts = PackedVector3Array()
		view.knife_kinds = PackedInt32Array()
		view.knife_next = Vector3.INF
		view.hint = ""
		view.queue_redraw()


## The last point placed taken back.
func knife_back() -> void:
	if knife.is_empty():
		return
	var cl: Array = knife["clicks"]
	if not cl.is_empty():
		cl.pop_back()
	knife.erase("closed")
	knife.erase("path_n")
	_knife_show()


## A point placed where screen point `at` meets the surface (`snap`: onto a corner or a side's
## middle near it). False: not on the part.
func knife_add(at: Vector2, snap := true) -> bool:
	if knife.is_empty():
		return false
	var cl: Array = knife["clicks"]
	if bool(knife.get("closed", false)):
		_say("Knife: the shape is closed - Enter or Space cuts, Backspace opens it again.")
		return true
	if cl.size() >= 3 and not bool(knife.get("through", false)):
		# (the first point again: the path closes - a triangle, any n-gon; as the ECurve objects' knife)
		var w: Vector3 = part.global_transform * (cl[0]["pos"] as Vector3)
		if not view.behind(w) and view.project(w).distance_to(at) < 12.0:
			cl.append((cl[0] as Dictionary).duplicate(true))
			knife["closed"] = true
			_knife_show()
			_say("Knife: the shape is closed - Enter or Space cuts, Backspace opens it again.")
			return true
	var c := _knife_click(at, snap)
	if c.is_empty():
		return false
	cl.append(c)
	_knife_show()
	return true


func _tm_ready() -> void:
	if _em_tm == null:
		_wait_tm()
	if _em_tm == null:
		_em_tm = em.triangle_mesh()


func _knife_click(at: Vector2, snap: bool) -> Dictionary:
	var r := view.ray(at)
	var g := part.global_transform
	var inv := g.affine_inverse()
	var c := {"o": inv * (r[0] as Vector3), "d": (inv.basis * (r[1] as Vector3)).normalized(),
		"eye": inv * view.cam.global_position, "persp": view.cam.projection == Camera3D.PROJECTION_PERSPECTIVE, "node": {}}
	if knife.get("through", false):
		c["pos"] = inv * view.on_view_plane(at, g * _knife_centre)
		return c
	var t := _pick_tri(at)
	if t < 0:
		return {}
	var node: Dictionary = em.node_face(t, _last_hit)
	if snap:
		# (as Blender's knife: onto a vertex near the mouse, else an edge's middle, else anywhere along an
		# edge - the spot on it nearest the mouse - else the face's centre; else the face where it's clicked)
		var loop: PackedInt32Array = em.poly_loop(t)
		if loop.is_empty():
			loop = em.tris.slice(t * 3, t * 3 + 3)
		var got := false
		var bd := SNAP_PX
		for p in loop:
			var d := _screen(p).distance_to(at)
			if d < bd:
				bd = d
				node = em.node_point(p, em.points[p])
				got = true
		if not got:
			var ro: Vector3 = c["o"]
			var rd: Vector3 = c["d"]
			var far: float = em.aabb().size.length() * 4.0 + ro.distance_to(em.aabb().get_center())
			bd = SNAP_PX
			for i in loop.size():
				var e: int = em.edge(loop[i], loop[(i + 1) % loop.size()])
				if e < 0:
					continue
				var pa: Vector3 = em.points[em.edges[e * 2]]
				var pb: Vector3 = em.points[em.edges[e * 2 + 1]]
				var mid := (pa + pb) * 0.5
				var dm := view.project(g * mid).distance_to(at)
				if dm < SNAP_PX * 0.6 and dm < bd:
					bd = dm * 0.5   # (the middle: wins over the rest of the edge)
					node = em.node_on_edge(e, 0.5)
					got = true
					continue
				var cp := Geometry3D.get_closest_points_between_segments(ro, ro + rd * far, pa, pb)
				var q: Vector3 = cp[1]
				var d := view.project(g * q).distance_to(at)
				if d < bd:
					bd = d
					node = em.node_on_edge(e, clampf((q - pa).dot(pb - pa) / maxf((pb - pa).length_squared(), 1e-20), 0.0, 1.0))
					got = true
		if not got:
			var mid := Vector3.ZERO
			for p in loop:
				mid += em.points[p]
			mid /= maxf(loop.size(), 1)
			if view.project(g * mid).distance_to(at) < SNAP_PX:
				for u in em.poly_tris(t):
					var bc := Geometry3D.get_triangle_barycentric_coords(mid, em.points[em.tris[u * 3]], em.points[em.tris[u * 3 + 1]], em.points[em.tris[u * 3 + 2]])
					if bc.x >= -1e-4 and bc.y >= -1e-4 and bc.z >= -1e-4:
						node = em.node_face(u, mid)
						node["centre"] = true
						break
	c["node"] = node
	c["pos"] = node["pos"]
	return c


## The cut from click `c0` to click `c1` over the surface (the part's space): the points it runs
## through - where it crosses each edge - as knife_confirm will cut it; [] if it can't follow the surface.
func _knife_path(c0: Dictionary, c1: Dictionary) -> PackedVector3Array:
	var a: Vector3 = c0["pos"]
	var b: Vector3 = c1["pos"]
	var n: Vector3
	if c0["persp"] and c1["persp"] and (c0["eye"] as Vector3).distance_to(c1["eye"]) < 1e-5:
		n = (a - (c0["eye"] as Vector3)).cross(b - (c0["eye"] as Vector3))
	else:
		n = (b - a).cross(((c0["d"] as Vector3) + (c1["d"] as Vector3)).normalized())
	var w: Dictionary = em.knife_walk(c0["node"], c1["node"], n, (c0["d"] as Vector3) + (c1["d"] as Vector3))
	var out := PackedVector3Array()
	var ns: Array = w.get("nodes", [])
	for i in ns.size():
		var x: Dictionary = ns[i]
		if i > 0 and i < ns.size() - 1 and int(x["k"]) == 1 and em.edge_inner[int(x["e"])]:
			continue   # (a diagonal inside a face - not an edge you see: no point of its own)
		out.append(x["pos"])
	return out


## The cut drawn in the view (and the spot the mouse at `at` would add, if given).
func _knife_show(at := Vector2(-1, -1)) -> void:
	if knife.is_empty() or part == null:
		return
	var g := part.global_transform
	var pts := PackedVector3Array()
	var kinds := PackedInt32Array()
	for c in knife["clicks"]:
		pts.append(g * (c["pos"] as Vector3))
		kinds.append(int((c["node"] as Dictionary).get("k", 2)))
	view.knife_pts = pts
	view.knife_kinds = kinds
	view.knife_next = Vector3.INF
	view.knife_mouse = at
	# (the cut over the surface: the placed points' (solid) and on to the mouse's (dashed) - each through the
	# edges it crosses, where they'll be cut; worked out for the placed ones once)
	var cl: Array = knife["clicks"]
	var through: bool = knife["through"]
	if not through and int(knife.get("path_n", -1)) != cl.size():
		var done := PackedVector3Array()
		for i in cl.size() - 1:
			var seg := _knife_path(cl[i], cl[i + 1])
			if seg.is_empty():
				seg = PackedVector3Array([cl[i]["pos"], cl[i + 1]["pos"]])
			for q in seg:
				if done.is_empty() or not done[done.size() - 1].is_equal_approx(q):
					done.append(q)
		knife["path"] = done
		knife["path_n"] = cl.size()
	var path := PackedVector3Array()
	for q in knife.get("path", PackedVector3Array()):
		path.append(g * q)
	view.set_meta("knife_path", path)
	view.set_meta("knife_ghost", PackedVector3Array())
	view.set_meta("knife_centre", false)
	view.set_meta("knife_hl", PackedVector3Array())
	if at.x >= 0.0:
		var c := _knife_click(at, not Input.is_key_pressed(KEY_CTRL))
		if not c.is_empty():
			# (what it snaps to under the mouse lit: the vertex, or the whole edge)
			var nd: Dictionary = c["node"]
			if int(nd.get("k", 2)) == 0:
				view.set_meta("knife_hl", PackedVector3Array([g * (nd["pos"] as Vector3)]))
			elif int(nd.get("k", 2)) == 1:
				var e := int(nd["e"])
				view.set_meta("knife_hl", PackedVector3Array([g * em.points[em.edges[e * 2]], g * em.points[em.edges[e * 2 + 1]]]))
			view.knife_next = g * (c["pos"] as Vector3)
			view.knife_next_kind = int((c["node"] as Dictionary).get("k", 2))
			view.set_meta("knife_centre", bool((c["node"] as Dictionary).get("centre", false)))
			if not through and not cl.is_empty():
				var ghost := PackedVector3Array()
				for q in _knife_path(cl[cl.size() - 1], c):
					ghost.append(g * q)
				view.set_meta("knife_ghost", ghost)
	view.hint = "%s  %d point%s" % ["Cut through" if knife["through"] else "Knife", pts.size(), "" if pts.size() == 1 else "s"]
	view.request()


## The mirror images of the cut to make too: [[axes flipped], ...] (none flipped first).
func _knife_variants() -> Array:
	var out := [[]]
	for a in 3:
		if sym[a]:
			for v in out.duplicate():
				out.append((v as Array) + [a])
	return out


static func _flip(v: Vector3, axes: Array) -> Vector3:
	for a in axes:
		v[a] = -v[a]
	return v


## The cut's chains (EditMesh.knife_walk / knife_slice) for the clicks mirrored across `axes`
## ([] - can't follow the surface between two of them).
func _knife_chains(clicks: Array, axes: Array) -> Array:
	var cl := []
	for c: Dictionary in clicks:
		var m := {"o": _flip(c["o"], axes), "d": _flip(c["d"], axes), "eye": _flip(c["eye"], axes), "persp": c["persp"],
			"pos": _flip(c["pos"], axes), "node": c["node"]}
		if not knife["through"] and not axes.is_empty():
			# (the mirror image found on the mesh: the mirrored ray, snapped as the click was)
			_tm_ready()
			var hit := _em_tm.intersect_ray(m["o"], m["d"])
			if hit.is_empty():
				return []
			m["node"] = em.knife_node(int(hit["face_index"]), hit["position"], int((c["node"] as Dictionary).get("k", 2)))
			m["pos"] = m["node"]["pos"]
		cl.append(m)
	var chains := []
	if knife["through"]:
		for i in cl.size() - 1:
			var c0: Dictionary = cl[i]
			var c1: Dictionary = cl[i + 1]
			var o: Vector3
			var n: Vector3
			var sides := []
			if c0["persp"] and c1["persp"] and (c0["eye"] as Vector3).distance_to(c1["eye"]) < 1e-5:
				o = c0["eye"]
				var d0: Vector3 = c0["d"]
				var d1: Vector3 = c1["d"]
				n = d0.cross(d1)
				var m0 := n.cross(d0)
				var m1 := n.cross(d1)
				sides = [[o, m0 if m0.dot(d1) > 0.0 else -m0], [o, m1 if m1.dot(d0) > 0.0 else -m1]]
			else:
				var dv: Vector3 = ((c0["d"] as Vector3) + (c1["d"] as Vector3)).normalized()
				var span: Vector3 = (c1["o"] as Vector3) - (c0["o"] as Vector3)
				o = c0["o"]
				n = span.cross(dv)
				var side := span - dv * span.dot(dv)
				sides = [[c0["o"], side], [c1["o"], -side]]
			if n.length_squared() < 1e-20:
				continue
			chains += em.knife_slice(o, n, sides)
		return chains
	var nodes := []
	var segs := PackedInt32Array()
	for i in cl.size() - 1:
		var c0: Dictionary = cl[i]
		var c1: Dictionary = cl[i + 1]
		var a: Vector3 = c0["pos"]
		var b: Vector3 = c1["pos"]
		var n: Vector3
		if c0["persp"] and c1["persp"] and (c0["eye"] as Vector3).distance_to(c1["eye"]) < 1e-5:
			n = (a - (c0["eye"] as Vector3)).cross(b - (c0["eye"] as Vector3))
		else:
			n = (b - a).cross(((c0["d"] as Vector3) + (c1["d"] as Vector3)).normalized())
		var w: Dictionary = em.knife_walk(c0["node"], c1["node"], n, (c0["d"] as Vector3) + (c1["d"] as Vector3))
		if w.is_empty():
			return []
		var wn: Array = w["nodes"]
		nodes += wn if nodes.is_empty() else wn.slice(1)
		segs.append_array(w["segs"])
	return [{"nodes": nodes, "segs": segs}]


## Makes the cut drawn (one undo step); the new edges selected. False: nothing cut (the note says why).
func knife_confirm(record := true) -> bool:
	if knife.is_empty() or em == null:
		return false
	var clicks: Array = knife["clicks"]
	if clicks.size() < 2:
		_say("Knife: place two points or more (Esc: stop).")
		return false
	if record and bool(knife.get("closed", false)) and clicks.all(func(c): return int((c["node"] as Dictionary).get("k", -1)) == 2):
		return _knife_inner_shape(clicks)
	var t0 := Time.get_ticks_usec()
	var chains := []
	var variants := _knife_variants()
	for vi in variants.size():
		var axes: Array = variants[vi]
		# (a cut across the seam: its mirror image would cross it - made once)
		if not axes.is_empty() and not chains.is_empty():
			var across := false
			for a in axes:
				var sides := [false, false]
				for c in chains[0]["nodes"]:
					var v: float = (c["pos"] as Vector3)[a]
					if absf(v) > 1e-5:
						sides[0 if v < 0.0 else 1] = true
				across = across or (sides[0] and sides[1]) or not (sides[0] or sides[1])
			if across:
				continue
		var cs := _knife_chains(clicks, axes)
		if cs.is_empty():
			if vi == 0:
				_say("Knife: it can't follow the surface from one point to the next (a gap or an open edge between them).")
				return false
			continue
		chains += cs
	var before := _snap()
	var res: Dictionary = em.knife_apply(chains)
	if not res["ok"]:
		_say("Knife: %s - nothing cut." % res["why"])
		return false
	knife_cancel()
	_resize_sel()
	sel_p.fill(0)
	sel_e.fill(0)
	sel_t.fill(0)
	sel_pa.fill(0)
	var cut: PackedInt32Array = res["cut"]
	for i in range(0, cut.size(), 2):
		var e: int = em.edge(cut[i], cut[i + 1])
		if e >= 0:
			sel_e[e] = 1
	var keep := 2 if sel_kind == 2 else sel_kind
	sel_kind = 1
	_derive_sel()
	sel_kind = 1 if keep == 2 else keep
	if record:
		_edit_done("Knife", before)
	else:
		_sym_ref()
		_mesh_changed()   # (one pass of a bigger cut - _knife_inner_shape: its picking mesh made again for the next)
	_update_ui()
	_say("Knife: %d new points, %d new edges (%.1f ms)." % [(res["points"] as PackedInt32Array).size(), cut.size() / 2, (Time.get_ticks_usec() - t0) / 1000.0])
	return true


## A shape closed inside one face (every point on the face, none on its sides - a triangle, any n-gon drawn in it): a
## cut can't start from nowhere, so it's made in two (one undo step) - from the face's corner nearest the first point
## through the shape's first side to the corner nearest its second, then the rest of its outline between those two:
## the shape a face of its own, the face round it clean n-gons (Blender's knife joins an inner shape to its face so).
func _knife_inner_shape(clicks: Array) -> bool:
	var g := part.global_transform
	var scr := func(local: Vector3) -> Vector2: return view.project(g * local)
	var inner: Array = clicks.slice(0, clicks.size() - 1)   # (the shape's points; the last click is the first again)
	var t0i := int((inner[0]["node"] as Dictionary).get("tri", -1))
	if t0i < 0 or inner.size() < 3:
		return knife_confirm(true)
	var loop: PackedInt32Array = em.poly_loop(t0i)
	if loop.is_empty():
		loop = em.tris.slice(t0i * 3, t0i * 3 + 3)
	var p0: Vector3 = inner[0]["pos"]
	var p1: Vector3 = inner[1]["pos"]
	var a := -1
	var b := -1
	for q in loop:
		if a < 0 or (em.points[q] as Vector3).distance_to(p0) < (em.points[a] as Vector3).distance_to(p0):
			a = q
	for q in loop:
		if q != a and (b < 0 or (em.points[q] as Vector3).distance_to(p1) < (em.points[b] as Vector3).distance_to(p1)):
			b = q
	var where: Array = inner.map(func(c): return c["pos"])
	var before := _snap()
	var through := bool(knife.get("through", false))
	# 1: corner a - the first point - the second - corner b
	var mid := Vector3.ZERO
	for q in loop:
		mid += em.points[q]
	mid /= float(loop.size())
	# (a corner aimed at a few pixels inside the face - right on the outline the pick can miss; the snap takes the corner)
	var corner := func(q: int) -> Vector2:
		var sc: Vector2 = scr.call(em.points[q])
		return sc + (scr.call(mid) - sc).limit_length(4.0)
	var first := [_knife_click(corner.call(a), true), _knife_click(scr.call(p0), false), _knife_click(scr.call(p1), false), _knife_click(corner.call(b), true)]
	if first.any(func(c): return c.is_empty()):
		_say("Knife: the shape's face isn't all in view - turn the view to it and cut again.")
		return false
	knife = {"clicks": first, "through": through}
	if not knife_confirm(false):
		_knife_undo_to(before)
		return false
	# 2: the rest of its outline - the second point round to the first (both now the mesh's points)
	var rest := [_knife_click(scr.call(where[1]), true)]
	for i in range(2, where.size()):
		rest.append(_knife_click(scr.call(where[i]), false))
	rest.append(_knife_click(scr.call(where[0]), true))
	if rest.any(func(c): return c.is_empty()):
		_knife_undo_to(before)
		_say("Knife: the shape couldn't be cut - nothing changed.")
		return false
	knife = {"clicks": rest, "through": through}
	if not knife_confirm(false):
		_knife_undo_to(before)
		return false
	_edit_done("Knife", before)
	_update_ui()
	_say("Knife: the shape cut into its face - a face of %d sides." % where.size())
	return true


## Back to `before` (a _snap()) - a cut that couldn't be finished leaves nothing behind.
func _knife_undo_to(before: Dictionary) -> void:
	before["sel"] = [before.get("sel_p", sel_p), before.get("sel_e", sel_e), before.get("sel_t", sel_t), before.get("sel_pa", sel_pa)]
	_restore(before)
	_sym_ref()
	_mesh_changed()


# --- dissolve (Ctrl+X) -----------------------------------------------------------------

## Dissolves the selection (EditMesh.dissolve): vertex mode the points, edge mode the edges,
## face mode the faces, Auto all it has picked - and with symmetry on their mirror twins.
## One undo step; the faces made are selected (face and Auto mode).
func dissolve_selected() -> void:
	if em == null:
		return
	knife_cancel()
	var kinds: Array = [[0], [1], [2], [0, 1, 2]][sel_kind]
	var pts := {}
	var eds := {}
	var ts := PackedByteArray()
	ts.resize(em.tri_count())
	for kind in kinds:
		var arr: PackedByteArray = [sel_pa if sel_kind == 3 else sel_p, sel_e, sel_t][kind]
		var ids := []
		for i in arr.size():
			if arr[i]:
				ids.append(i)
		for i in ids:
			_twin_set = {i: true}
			_twins(kind, i, 1)
			for j in _twin_set:
				match kind:
					0: pts[j] = true
					1: eds[j] = true
					2: ts[j] = 1
	if pts.is_empty() and eds.is_empty() and not ts.has(1):
		_say("Dissolve: select points, edges or faces first.")
		return
	var t0 := Time.get_ticks_usec()
	var before := _snap()
	# (as Blender: an edge's end left joining two edges goes, they made one; can't - a face would be left with
	# too few corners: those ends kept)
	var res: Dictionary = em.dissolve(PackedInt32Array(pts.keys()), PackedInt32Array(eds.keys()), ts, true)
	if not res["ok"] and not eds.is_empty():
		em.restore(before)
		res = em.dissolve(PackedInt32Array(pts.keys()), PackedInt32Array(eds.keys()), ts, false)
	if not res["ok"]:
		em.restore(before)
		_say("Dissolve: %s - nothing changed." % res["why"])
		return
	_resize_sel()
	sel_p.fill(0)
	sel_e.fill(0)
	sel_t.fill(0)
	sel_pa.fill(0)
	if sel_kind == 2 or sel_kind == 3:
		for k in res["keep"]:
			var e: int = em.edge(k[0], k[1])
			if e >= 0:
				for u in em.poly_tris(em.edge_tris[e * 2]):
					sel_t[u] = 1
		_derive_sel()
	_edit_done("Dissolve", before)
	_update_ui()
	_say("Dissolved: %d faces made, %d points gone (%.1f ms)." % [(res["keep"] as Array).size(), int(res["points"]), (Time.get_ticks_usec() - t0) / 1000.0])


# --- symmetrize topology (Ctrl+Shift+M) ------------------------------------------------

## One side of `axis` rebuilt as the mirror of the other (EditMesh.symmetrize_topology): its
## faces and points, not only their places. `auto`: from the side changed since the two last
## matched (moved, or with points the other hasn't); else `positive` (+ onto -). One undo
## step; the new half selected.
func symmetrize_topology(axis := 0, positive := true, auto := false) -> void:
	if em == null:
		enter_edit(true)
		if em == null:
			return
	knife_cancel()
	_cancel_xf()
	if auto:
		positive = _changed_side(axis)
	var before := _snap()
	var t0 := Time.get_ticks_usec()
	var res: Dictionary = em.symmetrize_topology(axis, positive, -1.0, _bones_twin())
	if not res["ok"]:
		em.restore(before)
		_say("Symmetrize topology: %s." % res["why"])
		return
	_resize_sel()
	select_all(false)
	var keep := sel_kind
	sel_kind = 0
	for p in res["new"]:
		sel_p[p] = 1
	_derive_sel()
	sel_kind = keep
	if keep == 3:
		sel_pa = sel_p.duplicate()
		sel_e.fill(0)
		sel_t.fill(0)
		_derive_sel()
	_edit_done("Symmetrize topology", before)
	_ref_key = ""
	_sym_ref()
	_update_ui()
	_say("Symmetrize topology: %s%s mirrored onto the other side - %d points, %d faces (%.0f ms)." % ["+" if positive else "-", "XYZ"[axis],
		em.points.size(), em.poly_count(), (Time.get_ticks_usec() - t0) / 1000.0])


## The side of `axis` changed since the two last matched (true: +): the one whose points moved
## more, else the one with more points that have no twin on the other side.
func _changed_side(axis: int) -> bool:
	_sym_ref()
	var tol: float = maxf(em.aabb().size.length() * 0.0005, 0.0005)
	var moved := [0.0, 0.0]
	for i in mini(_ref_pts.size(), em.points.size()):
		if absf(_ref_pts[i][axis]) > tol:
			moved[1 if _ref_pts[i][axis] > 0.0 else 0] += (em.points[i] as Vector3).distance_to(_ref_pts[i])
	if moved[0] > 0.0 or moved[1] > 0.0:
		return moved[1] >= moved[0]
	var m: PackedInt32Array = em.mirror_map(axis, tol)
	var lone := [0, 0]
	for i in em.points.size():
		if m[i] < 0 and absf(em.points[i][axis]) > tol:
			lone[1 if em.points[i][axis] > 0.0 else 0] += 1
	return lone[1] >= lone[0]


## Each bone's twin for the mirrored half (a skinned part's binds: .L <-> .R, _L <-> _R,
## Left <-> Right by their names; a bone in the middle its own); empty if not skinned.
func _bones_twin() -> PackedInt32Array:
	var out := PackedInt32Array()
	if part == null or part.skin == null:
		return out
	var sk: Skin = part.skin
	var skel := part.get_node_or_null(part.skeleton) as Skeleton3D
	var names := []
	for i in sk.get_bind_count():
		var nm := str(sk.get_bind_name(i))
		if nm == "" and skel and sk.get_bind_bone(i) >= 0 and sk.get_bind_bone(i) < skel.get_bone_count():
			nm = skel.get_bone_name(sk.get_bind_bone(i))
		names.append(nm)
	for i in names.size():
		var tw := twin_bone_name(names[i])
		var j: int = names.find(tw) if tw != names[i] else i
		out.append(j if j >= 0 else i)
	return out


## The name of a bone's mirror twin (.L <-> .R, _L <-> _R, Left <-> Right, any place in the
## name: "upper.L.001" too); the name itself for a bone in the middle.
static func twin_bone_name(nm: String) -> String:
	for pair in [[".L", ".R"], ["_L", "_R"], [".l", ".r"], ["_l", "_r"], ["Left", "Right"], ["left", "right"]]:
		for k in 2:
			var a: String = pair[k]
			var b: String = pair[1 - k]
			var at := nm.rfind(a)
			if at >= 0 and (at + a.length() == nm.length() or nm[at + a.length()] in [".", "_"]):
				return nm.substr(0, at) + b + nm.substr(at + a.length())
	return nm
