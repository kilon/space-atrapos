extends "res://scripts/editor/mesh/curve/ct_panel.gd"
## The mesh editor's CURVE MODELING (its own tab on the right, and in the right-click menu): curves
## sketched on a construction plane, then made into solids - the quick way to model hard surfaces.
##
## - **Curves** (the model's, kept beside it: <model file>.curves.json): a line (a polyline, its
##   corners rounded by Fillet corners), a spline (a smooth curve through its points), a circle, a
##   three-point arc, a bezier (a bridge, its two handles), rectangles and polygons (closed lines).
##   Each is its control points `ctrl` in the model's own space, `closed`, the normal of its plane
##   `n`, a line's corner radii `radii`. sample(c) turns one into points along it.
## - **Sketching**: a tool (Line L, Spline P, Circle C, Arc Shift+C, Rectangle Shift+R, Polygon
##   Shift+P) clicks points onto the construction plane - Auto: the surface under the first click
##   (a face of a part: the curve drawn on it), else the ground; or Ground / Front / Side / View /
##   the selection's. Points snap to the plane's grid and to the curves' and parts' points (Ctrl: off).
##   Typed numbers give sizes: a length, a radius, "w h" (Enter takes them).
## - **Editing**: a click picks a curve (Shift: more); its points dragged (snapped), the curve dragged
##   by its line moves along its plane. Delete, duplicate, mirror, radial array, offset, fillet
##   corners, join, reverse, close / open, bridge two ends.
## - **Solids** (new parts, one undo step each): extrude (the mouse sets how far - or typed), revolve,
##   loft, sweep (a profile along a path), pipe, fill (a flat face). Closed outlines make closed
##   solids, so the booleans work on them.
## - **Procedural**: a solid keeps its recipe on its part (meta "curve_solid": {kind, ids - its curves'
##   ids, value - height / angle / radius, segs, axis - a revolve's axis curve}; saved in the glb's extras
##   as "atrapos_curves") and is made again from its curves whenever they change - a point dragged, a
##   corner filleted, an undo - or its settings do (the tab's SOLID box). Editing its mesh (edit mode) or
##   a boolean makes it a plain mesh. Closed curves inside a closed curve are holes (extrude, fill).
## Drawn over the view by a layer of its own (curves, handles, the plane's grid, the snap marker).
##
## This file: the editor's hooks (setup, attach, _process, _exit_tree) and undo.
## It is one class in a chain of files, each extending the one before (scripts/editor/mesh/curve/):
## ct_base < ct_solids < ct_ecurve < ct_bake < ct_pick < ct_input < ct_ops < ct_mesh_ops < ct_view < ct_panel
## < curve_tools.gd - the class the editor makes and calls. A function may call any in its own file or below;
## one defined higher up but called lower down is declared @abstract at the end of ct_base.

func setup(editor: Control) -> void:
	ed = editor
	name = "CurveTools"


## The overlay, once the view is made.
func attach(view: Control) -> void:
	layer = Control.new()
	layer.name = "CurveLayer"
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.draw.connect(_draw_layer)
	view.add_child(layer)


func _process(_dt: float) -> void:
	if layer == null or ed.view == null or ed.view.cam == null:
		return
	if has_meta("solids_pending") and Time.get_ticks_msec() - int(get_meta("bool_at", 0)) >= 120:
		remove_meta("solids_pending")
		refresh_solids()
	if has_meta("settling"):
		_settle_finish(false)   # (a let-go drag's settling: applied once worked out)
	_quads_step()
	if has_meta("finer_due") and not has_meta("settling"):
		var fd: Array = get_meta("finer_due")
		var fp = fd[0]
		if not is_instance_valid(fp) or not (fp as Node).has_meta("force_settle"):
			remove_meta("finer_due")
		else:
			var fsp: Dictionary = (fp as Node).get_meta("curve_solid", {})
			var bnet := -absi(int(fsp.get("net", 0))) - 1
			var fc = _edge_bases().get(bnet)
			if fc is Dictionary and (fc as Dictionary).has("bw") and not (fc as Dictionary).has("bw_job"):
				_changed_async("Finer mesh", fd[1])   # (its solver ready: made again from the finer bake)
				remove_meta("finer_due")
			elif not (fc is Dictionary) or (fc as Dictionary).is_empty():
				# (its bake's solver not made - it's made only while an edge differs from its last settle: made
				# now, on a worker; looked at again next frame)
				set_meta("cg_full", true)
				_edge_mesh(fp, _orig_view(fsp))
				remove_meta("cg_full")
	if has_meta("knife_due"):
		_knife_step()
	if has_meta("drag_due") and Engine.get_process_frames() > int((get_meta("drag_due") as Array)[2]):
		_flush_drag_due()   # (a frame after it began)
	if has_meta("panel_after_drag") and _drag.is_empty():
		# (held while something was dragged: filled the frame after it's over - not with the let-go's own work)
		if not has_meta("panel_after_at"):
			set_meta("panel_after_at", Engine.get_process_frames())
		elif Engine.get_process_frames() > int(get_meta("panel_after_at")):
			remove_meta("panel_after_drag")
			remove_meta("panel_after_at")
			_refresh_panel()
	if has_meta("lines_due"):
		remove_meta("lines_due")
		layer.queue_redraw()   # (the edges' lines still being made: on with them this frame)
	var idle_due := Time.get_ticks_msec() >= int(get_meta("warm_idle_at", 0))   # (all made ahead last time: looked at again 5 times a second, not every frame)
	if idle_due and not curves.is_empty() and guides_on() and not has_meta("settling") and not _converting():
		if _warm_face_levels() and (not has_meta("guides_warm_at") or Time.get_ticks_msec() - int(get_meta("guides_warm_at")) > 250):
			set_meta("guides_warm_at", Time.get_ticks_msec())   # (looked at four times a second, not every frame)
			_warm_guides()
	if idle_due and ed.model and not has_meta("settling") and not _converting():
		if not _warm_faces():
			set_meta("warm_idle_at", Time.get_ticks_msec() + 200)
		if not has_meta("pick_mi") and _drag.is_empty() and ed.model.get_parent():
			_pick_mi()
	if has_meta("remesh_job"):
		_remesh_step()
	if has_meta("join_job"):
		_join_step()
	elif has_meta("remesh_after") and not has_meta("remesh_job") and not has_meta("join_after") and not _converting():
		# (a bake done - and its joining: the full layout, field-aligned fill and all, worked out in the background)
		var ra = get_meta("remesh_after")
		remove_meta("remesh_after")
		var only_ch: Array = get_meta("remesh_after_only", [])
		remove_meta("remesh_after_only")
		var merge: bool = get_meta("remesh_after_merge", false)
		remove_meta("remesh_after_merge")
		if is_instance_valid(ra) and (ra as Node).is_inside_tree():
			remesh_solid(ra, "Lay out (the edit's faces)" if merge else ("Lay out (the knife's faces)" if not only_ch.is_empty() else "Lay out (the bake's topology)"), only_ch, merge)
	elif has_meta("join_after") and not _converting():
		# (a conversion done: the solids it made that meet along an edge joined)
		var ja: Array = get_meta("join_after")
		remove_meta("join_after")
		auto_join(ja.filter(func(x): return is_instance_valid(x)), true)
	_mats_step()
	_paint_step()
	if _converting():
		_convert_step()
	else:
		if has_meta("panel_due"):
			remove_meta("panel_due")
			ed._fill_parts()
			_refresh_panel()
		if has_meta("convert_batches"):
			_batches_step()
	if has_meta("orphans") and not (get_meta("orphans") as Array).is_empty():
		var left := []
		for id in get_meta("orphans"):
			if WorkerThreadPool.is_task_completed(int(id)):
				WorkerThreadPool.wait_for_task_completion(int(id))
			else:
				left.append(id)
		set_meta("orphans", left)
	if has_meta("edge_jobs"):
		# (a drag's frame worked out on a worker: shown once it's done)
		var waiting := false
		for p: MeshInstance3D in ed.parts():
			var sp: Dictionary = p.get_meta("curve_solid", {})
			if str(sp.get("kind", "")) != "edges":
				continue
			# (its own caches only - its mesh and its bake's: one solid's frame done doesn't make the
			# other ninety made again)
			var nid := int(sp.get("net", 0))
			for k in [nid, -absi(nid) - 1]:
				var cc = _edge_bases().get(k)
				if not (cc is Dictionary):
					continue
				for jk in ["drag_job", "look_job", "bw_job"]:
					if jk == "bw_job" and (_drag.is_empty() and op.is_empty() or not (cc as Dictionary).has("bw_wait")):
						continue   # (weights done for a solid no drag's waiting on: nothing to show for them)
					if (cc as Dictionary).has(jk):
						if WorkerThreadPool.is_task_completed(int(cc[jk][0])):
							p.remove_meta("curve_solid_key")
						else:
							waiting = true
		if not waiting:
			remove_meta("edge_jobs")
		refresh_solids()
	var t: Transform3D = ed.view.cam.global_transform
	if t != _cam_was:
		_cam_was = t
		if not curves.is_empty() or tool != "":
			layer.queue_redraw()
	# (a solid carrying curves moved - G, the gizmo, a drag, typed numbers: its curves drawn with it at once)
	if not curves.is_empty() and ed.model:
		var sig := 0
		for p: MeshInstance3D in ed.parts():
			if p.has_meta("curve_solid"):
				sig = hash([sig, p.global_transform])   # (its collection moved: its edges with it)
		if sig != int(get_meta("placed_sig", 0)):
			set_meta("placed_sig", sig)
			layer.queue_redraw()
	# (the ghosts of the solids inside recipes: made again when a recipe, a place or a part's showing changes)
	var gs := ghost_sig()
	if gs != int(get_meta("ghost_sig", 0)):
		set_meta("ghost_sig", gs)
		update_ghosts()


func _exit_tree() -> void:
	if has_meta("remesh_job"):
		WorkerThreadPool.wait_for_task_completion(int(get_meta("remesh_job")[0]))   # (a remesh being worked out: never left running)
	for id in get_meta("orphans", []):
		WorkerThreadPool.wait_for_task_completion(int(id))
	for j in get_meta("convert_running", []):
		WorkerThreadPool.wait_for_task_completion(int(j[0]))   # (every solid still being made: never left running)
	if has_meta("edge_bases"):
		for k in (get_meta("edge_bases") as Dictionary):
			var c = get_meta("edge_bases")[k]
			if c is Dictionary and (c as Dictionary).has("drag_job"):
				WorkerThreadPool.wait_for_task_completion(int(c["drag_job"][0]))   # (a drag frame still being worked out)
	if has_meta("settling"):
		for h in (get_meta("settling") as Dictionary)["jobs"]:
			WorkerThreadPool.wait_for_task_completion(int(h[0]))
	for k in ["pick_mi", "lines_mi"]:
		if has_meta(k) and is_instance_valid(get_meta(k)):
			(get_meta(k) as Node).queue_free()   # (the picked patch's shading, the curves' lines: not left in the view)
	# (a baked solid's weights still being worked out on a worker: waited for - never left running)
	if has_meta("edge_bases"):
		for k in (get_meta("edge_bases") as Dictionary):
			var c = get_meta("edge_bases")[k]
			if c is Dictionary and (c as Dictionary).has("bw_job"):
				WorkerThreadPool.wait_for_task_completion(int(c["bw_job"][0]))
				(c as Dictionary).erase("bw_job")


func active() -> bool:
	return tool != "" or not op.is_empty() or not _drag.is_empty()


# --- undo -----------------------------------------------------------------------------------

func _state() -> Array:
	if has_meta("knife_due"):
		_knife_step(true)   # (a knife cut still being finished: done first - this edit builds on it)
	_settle_finish()   # (a let-go drag still settling: landed first - an edit starting now builds on it)
	# (baked solids' recipes too: an edit settles their meshes - undo puts each back as it was)
	var specs := {}
	if ed and ed.model:
		for p: MeshInstance3D in ed.parts():
			var sp: Dictionary = p.get_meta("curve_solid", {})
			if str(sp.get("kind", "")) == "edges" and sp.has("mesh"):
				# (the copy made last time, when it's still the same - copies are never changed, so undo
				# states share them: ninety solids copied on every press were most of 10 ms)
				var last = p.get_meta("spec_snap") if p.has_meta("spec_snap") else null
				if last is Dictionary and _same_spec(sp, last):
					specs[p.get_instance_id()] = last
				else:
					var cp := _spec_copy(sp)
					p.set_meta("spec_snap", cp)
					specs[p.get_instance_id()] = cp
	return [curves.duplicate(true), sel.duplicate(), specs]


## Baked solid recipes `a` (as it is) and `b` (a copy for undo) the same - their meshes the very same lists
## (shared by _spec_copy: only ever replaced), the rest equal.
static func _same_spec(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for k in a:
		if not b.has(k):
			return false
		if k == "mesh" or k == "orig":
			var am = a[k]
			var bm = b[k]
			if not (am is Dictionary and bm is Dictionary) or (am as Dictionary).size() != (bm as Dictionary).size():
				return false
			for k2 in am:
				if not (bm as Dictionary).has(k2):
					return false
				var x = am[k2]
				var y = bm[k2]
				if k2 == "mesh" and x is Dictionary and y is Dictionary:
					if not (is_same(x.get("v"), y.get("v")) and is_same(x.get("t"), y.get("t"))):
						return false
				elif (x is Array and y is Array and (x as Array).size() > 64) or k2 in ["v", "t"]:
					if not is_same(x, y):
						return false
				elif x != y:
					return false
		elif k == "fv":
			if not is_same(a[k], b[k]):
				return false
		elif a[k] != b[k]:
			return false
	return true


## A baked solid's recipe copied for undo - all of it but its meshes' point and triangle lists, shared
## (those are only ever replaced, never changed in place: ninety solids' meshes copied on every press
## were 20 ms of it).
static func _spec_copy(sp: Dictionary) -> Dictionary:
	var top := sp.duplicate(false)
	var mesh = top.get("mesh")
	var orig = top.get("orig")
	var fv = top.get("fv")
	for k in ["mesh", "orig", "fv"]:
		top.erase(k)
	var out := top.duplicate(true)   # (its edges' curves as made, chains, ids: changed in place at times - copied)
	if mesh is Dictionary:
		out["mesh"] = (mesh as Dictionary).duplicate(false)
	if fv != null:
		out["fv"] = fv   # (edge points: a new list each time they change)
	if orig is Dictionary:
		var o: Dictionary = (orig as Dictionary).duplicate(false)   # (the bake: its parts only ever replaced)
		if o.get("mesh") is Dictionary:
			o["mesh"] = (o["mesh"] as Dictionary).duplicate(false)
		out["orig"] = o
	return out


func _set_state(st: Array) -> void:
	curves = st[0].duplicate(true)
	sel = st[1].duplicate()
	if st.size() > 2:
		for pid in st[2]:
			var p = instance_from_id(int(pid))
			if p is MeshInstance3D and is_instance_valid(p):
				if _same_spec((p as MeshInstance3D).get_meta("curve_solid", {}), st[2][pid]):
					continue   # (as it was: its mesh, solver and look kept - not ninety solids made again)
				var sp: Dictionary = _spec_copy(st[2][pid])
				(p as MeshInstance3D).set_meta("curve_solid", sp)
				(p as MeshInstance3D).remove_meta("curve_solid_key")
				_edge_bases().erase(int(sp.get("net", 0)))
	refresh_solids()
	_refresh_panel()
	layer.queue_redraw()


## One undo step from `before` to now (a baked solid an edit reshaped: settled first - in the step).
func _changed(name: String, before: Array) -> void:
	_settle_finish()
	refresh_solids()
	settle_edges()
	_record(name, before)


## The undo step from `before` to now.
func _record(name: String, before: Array) -> void:
	var after := _state()
	var e := {"name": name, "undo": _set_state.bind(before), "redo": _set_state.bind(after)}
	if ed.mode == "edit":
		ed._eundo.append(e)
		ed._eredo.clear()
		ed.dirty = true
		ed._update_ui()
	else:
		ed._push(name, _set_state.bind(before), _set_state.bind(after))
	refresh_solids()
	_refresh_panel()
	layer.queue_redraw()
