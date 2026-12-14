extends "res://scripts/editor/mesh_editor/me_screen.gd"
## ECurves - Morpheas's modelling (F6; hosted there by MorpheasModel, `host` set): the game's models and your own - their
## parts, moved, rotated, scaled, added from primitives; a part's vertices,
## edges and faces in edit mode (Tab) with proportional editing, symmetry and
## a mirror modifier; its surfaces' materials. Saves glb (GLTFDocument) where
## EditTarget says - the game, or the mod being made - keeping a character's
## skeleton, skin and animations.
##
## The pieces: mesh/edit_mesh.gd (a part's editable copy: welded points over
## the vertex arrays, the edits), mesh/mesh_view.gd (the 3D view, camera,
## overlays), mesh/mesh_io.gd (files, primitives, materials).
## Embedded (the Mod Editor: `embedded = true` before it enters the tree):
##
## This file: the editor's life (_ready, _exit_tree, _process, live rebuilds).
## It is one class in a chain of files, each extending the one before (scripts/editor/mesh_editor/):
## me_base < me_model < me_files < me_edit < me_input < me_screen < mesh_editor.gd - the class the scene uses.
## A function may call any in its own file or below; one defined higher up but called lower down is declared
## @abstract at the end of me_base.

func _ready() -> void:
	_build()
	new_model(true)
	_say("Double-click a model on the left to open it, or add ECurve objects from the panel on the right.")
	_start_scan()


func _exit_tree() -> void:
	if bool(get_meta("knife_cursor", false)):
		load("res://scripts/ui/neon_cursor.gd").use(true)   # (closed with the knife on: the game's pointer back)
	for e in (get_meta("tip_models", {}) as Dictionary).values():
		if int(e[0]) >= 0:
			WorkerThreadPool.wait_for_task_completion(int(e[0]))   # (a model read for a tooltip: never left running)
			e[1] = (e[2] as Array)[0]
		if e[1] is Node and is_instance_valid(e[1]) and not (e[1] as Node).is_inside_tree():
			(e[1] as Node).free()
	remove_meta("tip_models")
	for t in [_task, _scan_task, _tpose_task, _tm_task]:
		if t >= 0:
			WorkerThreadPool.wait_for_task_completion(t)
	# (a drop being read, a store's weights or its writing: waited for - never left running)
	if has_meta("drop_job"):
		WorkerThreadPool.wait_for_task_completion(int(get_meta("drop_job")[0]))
	if has_meta("store_job"):
		WorkerThreadPool.wait_for_task_completion(int(get_meta("store_job")["weighted"][0]))
	if has_meta("store_write"):
		WorkerThreadPool.wait_for_task_completion(int(get_meta("store_write")[0]))
	_task = -1
	_scan_task = -1
	_tm_task = -1
	_drop_entries(_undo + _redo)


func _notification(what: int) -> void:
	if view == null:
		return
	if what == NOTIFICATION_DISABLED:
		view.set_off(true)   # (Talos shows another tool: no rendering)
	elif what == NOTIFICATION_ENABLED:
		view.set_off(false)


## Talos shows the editor again.
## What it had open, to come back to after a live rebuild (LiveLink): the model's path, the part.
func live_state() -> Dictionary:
	return {"path": path, "part": str(part.name) if part and is_instance_valid(part) else ""}


func live_restore(st: Dictionary) -> void:
	if str(st.get("path", "")) != "" and open_now(str(st["path"])):
		for p in parts():
			if str(p.name) == str(st.get("part", "")):
				select_part(p)
		frame_all()
	_say("Live update: the ECurves editor built again with the new code.")


func talos_shown() -> void:
	view.set_off(false)
	_start_scan()


func _process(_dt: float) -> void:
	fly_step(_dt)   # (right button + W A S D Q E R F: flying through the scene)
	knife_cursor()   # (the knife on: the pointer a knife over the view)
	_view_moved()   # (panned, turned, zoomed: what's lit under the mouse worked out again)
	_keep_tools_width()   # (the side panel as wide as it's needed to be: it doesn't jump with the selection)
	if not has_meta("wire_btn_ok"):
		_ensure_wire_button()
	if not has_meta("tip_views3_ok") and _files != null:
		set_meta("tip_views3_ok", true)
		_tip_pics()
	if not has_meta("save_as_ok") and _header != null and _save_btn != null and _save_btn.get_parent() == _header:
		# (an editor opened before: its Save as moved next to Save)
		set_meta("save_as_ok", true)
		for b in _header.get_children():
			if b is Button and (b as Button).icon == EditorIcons.get_icon("export"):
				_header.move_child(b, _save_btn.get_index() + 1)
	if not has_meta("main_btns_ok") and _header != null:
		# (an editor opened before they left the right-click menu: their header buttons shown again)
		set_meta("main_btns_ok", true)
		hide_menu_twins()
		for b in _header.find_children("*", "Button", true, false):
			if (b as Button).icon in [EditorIcons.get_icon("undo"), EditorIcons.get_icon("redo"), EditorIcons.get_icon("save")]:
				(b as Button).visible = true
	if has_meta("drop_marker") or has_meta("drop_reads"):
		var mk = (get_meta("drop_marker") if has_meta("drop_marker") else null)
		var over: bool = view != null and view.get_global_rect().has_point(view.get_global_mouse_position())
		if not get_viewport().gui_is_dragging():
			_drop_marker_end()
		elif not over and mk != null and is_instance_valid(mk):
			(mk as Node3D).visible = false   # (dragged out of the view)
	if has_meta("drop_job"):
		_drop_step()
	if has_meta("store_gather"):
		_store_gather_step()
	if has_meta("store_job"):
		_store_step()
	if has_meta("store_write"):
		_store_write_step()
	update_convert_bar()
	_sync_prop_ui()   # (the proportional editing controls: Edit mode's only)
	if view and view.has_method("hook_cursor"):
		view.hook_cursor()   # (a view made before a live reload: given what it's missing)
	if wire_on() or has_meta("wire_mi"):
		update_wire()
	load("res://scripts/editor/mesh/object_display.gd").update(self)   # (Object view: each ECurve object's own display)
	load("res://scripts/editor/mesh/annotate.gd").update(self)   # (the annotations' strokes drawn again when changed)
	if _tpose_task >= 0 and WorkerThreadPool.is_task_completed(_tpose_task):
		WorkerThreadPool.wait_for_task_completion(_tpose_task)
		_tpose_task = -1
		if not _tpose_out.is_empty():
			_tpose_done()
	if _hover_due and Time.get_ticks_msec() - _hover_ms >= 16 and mode == "edit" and _drag == "" and xf.is_empty():
		_hover(_mouse)   # (the last move inside the throttle: shown too)
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		loading = false
		var out = _task_out[0] if not _task_out.is_empty() else null
		_task_out = []
		if _task_kind.begins_with("open:"):
			var p := _task_kind.trim_prefix("open:")
			if out is Node3D:
				_set_model(out, p)
			else:
				_say("Couldn't read %s." % p)
		elif _task_kind == "edit" and out != null and part != null and part == _task_part and mode == "object":
			_edit_ready(out)
	if _scan_task >= 0 and WorkerThreadPool.is_task_completed(_scan_task):
		WorkerThreadPool.wait_for_task_completion(_scan_task)
		_scan_task = -1
		if not _scan_out.is_empty():
			_all_files = _scan_out[0]
			_fill_files()
	if _refill and em:
		_refill = false
		em.update_mesh()
		view.move_overlays(em)
		if em.points.size() <= 20000:
			set_meta("wire_ver", int(get_meta("wire_ver", 0)) + 1)   # (the wireframe view follows a drag - a big mesh: once it's let go)
