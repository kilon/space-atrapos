@abstract
extends "res://scripts/editor/mesh/curve/ct_pick.gd"
## CurveTools 6/11 - the view's input: sketching, clicks and drags, clicking again to pick bigger, manual vertices, the knife.
## CurveTools is one class in a chain of files, each extending the one before (scripts/editor/mesh/curve/):
## ct_base < ct_solids < ct_ecurve < ct_bake < ct_pick < ct_input < ct_ops < ct_mesh_ops < ct_view < ct_panel
## < curve_tools.gd - the class the editor makes and calls. A function may call any in its own file or below;
## one defined higher up but called lower down is declared @abstract at the end of ct_base.

# --- sketching ----------------------------------------------------------------------------

func begin(t: String) -> void:
	if not TOOLS.has(t):
		return
	cancel_op()
	if ed.model == null:
		ed.new_model(true)
	tool = t
	placed = PackedVector3Array()
	typed = ""
	plane = {}
	cursor = Vector3.INF
	ed.show_right_tab(1)
	_hint()
	_refresh_panel()
	layer.queue_redraw()


func _hint() -> void:
	if tool == "":
		return
	var t: Array = TOOLS[tool]
	var what := ""
	match tool:
		"line", "spline": what = "click vertices · Enter / right-click: done · click the first: closed · Backspace: back"
		"circle": what = "centre, then the rim" if placed.is_empty() else "the rim (or type the radius)"
		"arc": what = ["its start", "its end", "a vertex it passes through"][mini(placed.size(), 2)]
		"rect": what = "a corner" if placed.is_empty() else "the opposite corner (or type \"w h\")"
		"polygon": what = ("the centre" if placed.is_empty() else "a corner (or type the radius)") + " · %d sides (wheel / + -)" % sides
	var pl: String = ["Auto", "Ground", "Front", "Side", "View", "Selection"][["auto", "ground", "front", "side", "view", "selection"].find(plane_mode)]
	ed.view.hint = "%s:  %s   [%s plane%s]%s" % [t[0], what, pl, "" if snap_kind == "" else " · snap: " + snap_kind, ("   typed: " + typed) if typed != "" else ""]
	ed.view.queue_redraw()


## A sketch click at `at` (`free`: no snapping). True - taken.
func click(at: Vector2, free := false) -> bool:
	if tool == "":
		return false
	if plane.is_empty():
		plane = _plane_for(at)
	var p := snap(at, plane, free)
	if p == Vector3.INF:
		ed._say("The construction plane is edge-on: turn the view a little.")
		return true
	var now := Time.get_ticks_msec()
	# (a double click: quick, and on the point just placed)
	var dbl := now - _last_click < 300 and not placed.is_empty() and _screen(placed[placed.size() - 1]).distance_to(at) < SNAP_PX
	_last_click = now
	match tool:
		"line", "spline":
			if placed.size() >= 3 and _screen(placed[0]).distance_to(at) < SNAP_PX:
				_finish(true)
				return true
			if dbl and placed.size() >= 2:
				_finish(false)
				return true
			if placed.is_empty() or placed[placed.size() - 1].distance_to(p) > 1e-6:
				placed.append(p)
		"circle":
			placed.append(p)
			if placed.size() == 2:
				_finish(true)
		"arc":
			placed.append(p)
			if placed.size() == 3:
				_finish(false)
		"rect":
			placed.append(p)
			if placed.size() == 2:
				_finish(true)
		"polygon":
			placed.append(p)
			if placed.size() == 2:
				_finish(true)
	_hint()
	layer.queue_redraw()
	return true


## The curve sketched so far for the tool (with the cursor as its next point).
func _draft() -> Dictionary:
	var pts := placed.duplicate()
	if cursor != Vector3.INF:
		pts.append(cursor)
	var n: Vector3 = plane.get("n", Vector3.UP)
	match tool:
		"line": return {"kind": "line", "ctrl": pts, "closed": false, "n": n}
		"spline": return {"kind": "spline", "ctrl": pts, "closed": false, "n": n}
		"circle":
			return {"kind": "circle", "ctrl": pts, "closed": true, "n": n} if pts.size() >= 2 else {}
		"arc":
			if pts.size() == 2:
				return {"kind": "line", "ctrl": pts, "closed": false, "n": n}
			if pts.size() >= 3:
				return {"kind": "arc", "ctrl": PackedVector3Array([pts[0], pts[2], pts[1]]), "closed": false, "n": n}
			return {}
		"rect":
			if pts.size() < 2:
				return {}
			return {"kind": "line", "ctrl": rect_pts(pts[0], pts[1], plane, Input.is_key_pressed(KEY_ALT)), "closed": true, "n": n}
		"polygon":
			if pts.size() < 2:
				return {}
			return {"kind": "line", "ctrl": polygon_pts(pts[0], pts[1], n, sides), "closed": true, "n": n}
	return {}


## A rectangle's corners from `a` to `b` on plane `pl` (`centred`: `a` is its middle).
static func rect_pts(a: Vector3, b: Vector3, pl: Dictionary, centred := false) -> PackedVector3Array:
	var u: Vector3 = pl.get("u", Vector3.RIGHT)
	var v: Vector3 = pl.get("v", Vector3.BACK)
	var d := b - a
	var du := u * d.dot(u)
	var dv := v * d.dot(v)
	if centred:
		return PackedVector3Array([a - du - dv, a + du - dv, a + du + dv, a - du + dv])
	return PackedVector3Array([a, a + du, a + du + dv, a + dv])


## A regular polygon's corners round `c`, one of them at `corner`.
static func polygon_pts(c: Vector3, corner: Vector3, n: Vector3, count: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var r := corner - c
	for i in count:
		out.append(c + r.rotated(n.normalized(), TAU * i / count))
	return out


func _finish(closed: bool) -> void:
	var save_cursor := cursor
	cursor = Vector3.INF
	var c := _draft()
	cursor = save_cursor
	if tool in ["line", "spline"]:
		if placed.size() < 2:
			stop()
			return
		c["closed"] = closed and placed.size() >= 3
	if c.is_empty():
		stop()
		return
	var kept_tool := tool
	add_curve(c)
	placed = PackedVector3Array()
	plane = {} if plane_mode in ["auto", "view"] else plane
	typed = ""
	tool = kept_tool   # (the tool stays on: another one, at once - Esc stops it)
	_hint()


## Typed numbers while sketching: a length / radius / "w h".
func apply_typed() -> bool:
	var nums := []
	for s in typed.replace(",", " ").split(" ", false):
		if s.is_valid_float():
			nums.append(float(s))
	typed = ""
	if nums.is_empty() or placed.is_empty():
		return false
	var a := placed[placed.size() - 1]
	var dir: Vector3 = (cursor - a) if cursor != Vector3.INF else plane.get("u", Vector3.RIGHT)
	if dir.length() < 1e-6:
		dir = plane.get("u", Vector3.RIGHT)
	dir = dir.normalized()
	match tool:
		"line", "spline":
			placed.append(a + dir * nums[0])
		"circle", "polygon":
			cursor = Vector3.INF
			placed.append(a + dir * nums[0])
			_finish(true)
		"rect":
			var u: Vector3 = plane["u"]
			var v: Vector3 = plane["v"]
			var sx := signf((cursor - a).dot(u)) if cursor != Vector3.INF and absf((cursor - a).dot(u)) > 1e-6 else 1.0
			var sy := signf((cursor - a).dot(v)) if cursor != Vector3.INF and absf((cursor - a).dot(v)) > 1e-6 else 1.0
			cursor = Vector3.INF
			placed.append(a + u * nums[0] * sx + v * (nums[1] if nums.size() > 1 else nums[0]) * sy)
			_finish(true)
	_hint()
	layer.queue_redraw()
	return true


# --- the view's input (the editor asks first) ---------------------------------------------------

## True - the event was the curve tools'.
func view_input(e: InputEvent) -> bool:
	if e is InputEventMouseMotion and has_meta("drag_due"):
		remove_meta("drag_due")   # (a newer move: it's made instead - moves are from the press, not added up)
	_flush_drag_due()
	if layer == null or ed.model == null and tool == "":
		return false
	if has_meta("knife"):
		return _knife_input(e)
	var mm := e as InputEventMouseMotion
	if mm:
		if not op.is_empty():
			_op_motion(mm.position)
			return true
		if _drag.has("tangent"):
			if mm.position.distance_to(_drag["press"]) >= DRAG_DEAD_PX or _drag.get("moved", false):
				_tangent_to(mm.position, mm.ctrl_pressed)
			return true
		if _drag.has("coll"):
			if mm.position.distance_to(_drag["press"]) >= DRAG_DEAD_PX or _drag.get("moved", false):
				_coll_to(mm.position, mm.ctrl_pressed)
			return true
		if _drag.has("step"):
			_step_to(mm.position, mm.ctrl_pressed)
			return true
		if not _drag.is_empty():
			if _drag.has("surface") or _drag.has("baked_curve"):
				if mm.position.distance_to(_drag["press"]) < DRAG_DEAD_PX:
					return true
				_begin_group_drag()
				# (what's picked worked out this frame, the move made next - or at the next event, whichever's
				# first: the two in one frame were ~90 ms on a character)
				set_meta("drag_due", [mm.position, mm.ctrl_pressed, Engine.get_process_frames()])
				return true
			_drag_to(mm.position, mm.ctrl_pressed)
			return true
		if tool == "" and _has_manual():
			# (over the part of an edge beside a manual vertex: it glows green - what a drag would shape)
			var hv := pick_tangent(mm.position)
			if hv != get_meta("tan_hover", []):
				set_meta("tan_hover", hv)
				layer.queue_redraw()
		if tool != "":
			if plane.is_empty():
				var pl := _plane_for(mm.position)
				cursor = snap(mm.position, pl, mm.ctrl_pressed)
				_hover_plane = pl
			else:
				cursor = snap(mm.position, plane, mm.ctrl_pressed)
			_hint()
			layer.queue_redraw()
		return false   # (the view still turns with the middle button / Alt)
	var mb := e as InputEventMouseButton
	if mb == null:
		return false
	if not op.is_empty():
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			confirm_op()
			return true
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			cancel_op()
			return true
		if mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and op.get("kind", "") == "revolve":
			return false
		return false
	if tool != "":
		if mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and tool == "polygon" and mb.pressed and not placed.is_empty():
			sides = clampi(sides + (1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -1), 3, 64)
			_hint()
			layer.queue_redraw()
			return true
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and not mb.alt_pressed:
			click(mb.position, mb.ctrl_pressed)
			return true
		if mb.button_index == MOUSE_BUTTON_LEFT:
			return not mb.alt_pressed
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if tool in ["line", "spline"] and placed.size() >= 2:
				_finish(false)
			elif not placed.is_empty():
				placed = PackedVector3Array()
				plane = {}
				_hint()
				layer.queue_redraw()
			else:
				stop()
			return true
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			return true
		return false
	if _drag.has("grab"):
		# (extruded points following the mouse: a click keeps them, a right-click takes them back)
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var g := _drag
			_drag = {}
			ed.view.hint = ""
			_changed(str(g["grab"]), g["before"])
			return true
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			var g := _drag
			_drag = {}
			ed.view.hint = ""
			_set_state(g["before"])
			set_meta("points", [])
			return true
		return mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]
	if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT and not _drag.is_empty():
		# (a right-click while dragging: the drag called off - everything back as it was when it began)
		cancel_drag()
		return true
	if mb.button_index != MOUSE_BUTTON_LEFT or mb.alt_pressed:
		return false
	if mb.pressed:
		if not ed.xf.is_empty():
			return false
		_settle_finish()   # (the last drag's settling, if it's still being worked out: taken first)
		var by_mode := _mode_press(mb)   # (Object mode: solids whole; Edit mode: the picked kind of the edited solids)
		if by_mode >= 0:
			return by_mode == 1
		if mb.double_click:
			var hd := pick_handle(mb.position)
			if (dissolve_point(int(hd[0]), int(hd[1])) if not hd.is_empty() else insert_point(mb.position)):
				_drag = {}
				return true
		var pg := picked_group()
		if pg != null and not mb.shift_pressed and not locked(pg):
			# (its collection picked: pressing on any of its solids - a face, an edge - drags the whole
			# collection; a click picks down to the face)
			var sh0 := _baked_hit(mb.position)
			var hit_p = sh0.get("part") if not sh0.is_empty() else _part_hit(mb.position)
			if hit_p != null and pg.is_ancestor_of(hit_p):
				var at_w: Vector3 = sh0["world"] if not sh0.is_empty() else (hit_p as Node3D).global_position
				_drag = {"coll": pg, "orig": pg.transform, "press": mb.position, "start": _mx().affine_inverse() * at_w, "moved": false}
				return true
		var h := pick_handle(mb.position)
		var own := owner_xfs()
		if not h.is_empty():
			# (Shift+click: picked too - or left out again; a click: picked, and dragged with the other
			# picked points - on its plane as it's placed, the part it belongs to moved or turned too)
			if mb.shift_pressed:
				pick_point(int(h[0]), int(h[1]), true)
				return true
			# (clicked again where it was just picked: the next bigger thing - the point, its curve, a
			# patch it bounds, the point again... - on letting go, unless it was dragged)
			var grow := -1
			if not (point_picked(int(h[0]), int(h[1])) and picked_points().size() > 1):
				var lv := _cycle_level(int(h[0]), int(h[1]))
				grow = 0 if lv < 0 else (lv + 1) % 4
				if grow == 0:
					pick_only_point(int(h[0]), int(h[1]))
			set_meta("last_handle", [int(h[0]), int(h[1])])   # (the view turns round it now)
			var hx := cx(curves[h[0]], own)
			var multi := []
			for pe in picked_points():
				if int(pe[0]) == int(h[0]) and int(pe[1]) == int(h[1]):
					continue
				var ex := cx(curves[int(pe[0])], own)
				multi.append([int(pe[0]), int(pe[1]), ex * (curves[int(pe[0])]["ctrl"][int(pe[1])] as Vector3), ex])
			_drag = {"handle": h, "before": _state(), "x": hx, "own": own, "press": mb.position,
				"start": hx * (curves[h[0]]["ctrl"][h[1]] as Vector3), "moved": false, "multi": multi, "grow": grow}
			return true
		var tg := pick_tangent(mb.position)
		if not tg.is_empty():
			# (the part of an edge beside a manual vertex pressed: dragging it shapes the edge's bend into
			# that vertex - this edge, this side, alone)
			var c_t: Dictionary = curves[int(tg[0])]
			var x_t := cx(c_t, own)
			var kt: PackedVector3Array = c_t["ctrl"]
			var tv: Vector3 = (c_t["tout"] if bool(tg[2]) else c_t["tin"])[int(tg[1])]
			var hl: Vector3 = kt[int(tg[1])] + tv / 3.0 if bool(tg[2]) else kt[int(tg[1])] - tv / 3.0
			_drag = {"tangent": tg, "before": _state(), "press": mb.position, "start": x_t * hl, "x": x_t, "moved": false, "what": "edge's bend at its vertex"}
			layer.queue_redraw()
			return true
		var i := pick(mb.position)
		if i >= 0:
			var grow_c := false
			if mb.shift_pressed:
				select(i, true)
				return true
			var id := int(curves[i].get("id", -1))
			var pa := picked_patch()
			if (not pa.is_empty() and id in (pa["ids"] as Array)) or picked_solid() != null:
				select(i)   # (a patch or the solid picked, one of its edges clicked: just that curve)
			elif sel == [i] and picked_points().is_empty() and pa.is_empty():
				grow_c = true   # (the curve clicked again: the patch beside it, on letting go)
			elif not i in sel or not picked_points().is_empty() or not pa.is_empty():
				select(i)
			set_meta("cycle", {})
			if _any_baked([i]):
				# (a baked solid's edge: a drag moves its points - the faces beside it follow; a click
				# picks on letting go)
				var hb := pick_at(mb.position)
				var at_b: Vector3 = cx(curves[i], own) * (hb["p"] as Vector3) if not hb.is_empty() else cx(curves[i], own) * (curves[i]["ctrl"][0] as Vector3)
				_drag = {"baked_curve": i, "before": _state(), "press": mb.position, "start": at_b, "moved": false, "grow_c": grow_c}
				return true
			var hit := pick_at(mb.position)
			var at3: Vector3 = cx(curves[i], own) * (hit["p"] as Vector3) if not hit.is_empty() else cx(curves[i], own) * (curves[i]["ctrl"][0] as Vector3)
			_drag = {"curve": i, "before": _state(), "press": mb.position, "start": at3, "orig": curves.duplicate(true), "moved": false, "own": own, "grow_c": grow_c}
			return true
		if not mb.shift_pressed:
			var gh := _ghost_hit(mb.position)
			if not gh.is_empty():
				# (a tool step's ghost - a cut's, a join's - under the mouse: that step picked, its solid selected;
				# a drag moves the whole step - its place in the recipe - the solid following)
				pick_step(gh["part"], gh["step"])
				var gp: MeshInstance3D = gh["part"]
				var parent: Array = (gh["step"] as Array).slice(0, -1)
				_drag = {"step": [gp, gh["step"]], "spec0": (gp.get_meta("curve_solid") as Dictionary).duplicate(true), "press": mb.position,
					"start": _mx().affine_inverse() * (gh["world"] as Vector3), "xf0": xf_of(node_at(gp.get_meta("curve_solid"), parent).get("b_xf", [])), "moved": false}
				return true
		if ed.curve_tab_shown() and not mb.shift_pressed:
			var sh := _baked_hit(mb.position)
			if not sh.is_empty():
				# (a baked solid's face pressed: a click picks - its patch, again the solid...; a drag
				# moves what's picked there, picking its patch first if nothing of it is)
				_drag = {"surface": true, "before": _state(), "press": mb.position, "start": _mx().affine_inverse() * (sh["world"] as Vector3), "moved": false}
				return true
		var lk := _locked_hit(mb.position)
		if lk != null:
			# (a click on something that can't be picked: why nothing happens, said)
			var why: Node = lk if lk.has_meta("no_select") else group_of(lk)
			while why != null and not why.has_meta("no_select"):
				why = group_of(why)
			ed._say("%s can't be picked: %s isn't selectable - its arrow in the overview (next to the eye) turns that back on." % [lk.name, why.name if why else lk.name])
		if not mb.shift_pressed and (not sel.is_empty() or not picked_points().is_empty() or not (get_meta("patch", {}) as Dictionary).is_empty() or picked_solid() != null):
			select(-1)   # (a click on nothing: everything let go - a picked solid's or patch's shading too)
		return false
	if _drag.has("step"):
		var ds := _drag
		_drag = {}
		ed.view.hint = ""
		var sp: MeshInstance3D = ds["step"][0]
		if ds.get("moved", false) and is_instance_valid(sp):
			var new_spec: Dictionary = sp.get_meta("curve_solid")
			var apply := func(spec: Dictionary):
				if is_instance_valid(sp):
					sp.set_meta("curve_solid", spec)
					refresh_solids()
					update_ghosts()
					_refresh_panel()
			ed._push("Move %s" % _step_word(sp, ds["step"][1]), apply.bind(ds["spec0"]), apply.bind(new_spec.duplicate(true)))
			ed.dirty = true
		layer.queue_redraw()
		return true
	if _drag.has("coll"):
		var dc := _drag
		_drag = {}
		ed.view.hint = ""
		var g: Node3D = dc["coll"]
		if dc.get("moved", false) and is_instance_valid(g):
			var to := g.transform
			var from: Transform3D = dc["orig"]
			ed._do("Move collection", func(): g.transform = to; ed.view.request(), func(): g.transform = from; ed.view.request())
			ed.dirty = true
		else:
			pick_patch(dc["press"])   # (a click, not a drag: down to the face under it)
		return true
	if not _drag.is_empty():
		var d := _drag
		_drag = {}
		ed.view.hint = ""
		if d.get("moved", false):
			_changed_async("Shape edge at vertex" if d.has("tangent") else ("Move edge vertex" if d.has("handle") else ("Move " + str(d.get("what", "curve")))), d["before"])
		elif d.has("surface"):
			pick_patch(d["press"], not d.get("face", false))
		elif int(d.get("grow", -1)) > 0:
			_grow_selection(d["handle"], int(d["grow"]), d["press"])
		elif d.get("grow_c", false):
			grow_to_patch(int(d.get("curve", d.get("baked_curve", -1))), d["press"])
		return true
	return false


# --- Object mode and Edit mode (Tab), as in Blender -----------------------------------------------------
# Object mode: a click picks a solid whole (the editor's pick) - its vertices, edges and faces aren't picked;
# loose edges (in no solid: a sketch) are picked and shaped as ever. Edit mode (Tab, on the picked solids):
# their vertices (1), edges (2) or faces (3) - a click picks one, Shift+click more, A all, Alt+A none - moved,
# turned, scaled (a drag; G / R / S), extruded, merged, deleted with the edge tools; the solids follow and stay
# ECurve objects. 4 - Auto: a click picks a vertex, again its edge, a face, the solid.

const EC_KIND_NAMES := ["Vertex", "Edge", "Face", "Auto"]


## The solid whose recipe uses curve id `id` - its edges, or what it's made from (an extrude's outline, a
## revolve's profile and axis...) - null: a loose edge.
func solid_of_curve(id: int) -> MeshInstance3D:
	if ed == null or ed.model == null or id < 0:
		return null
	for p: MeshInstance3D in ed.parts():
		if p.has_meta("curve_solid") and spec_ids(p.get_meta("curve_solid")).any(func(x): return int(x) == id):
			return p
	return null


## The solids in Edit mode (those still there).
func edit_parts() -> Array:
	var out: Array = []
	for iid in ec_parts:
		var p = instance_from_id(int(iid))
		if p is MeshInstance3D and is_instance_valid(p) and (p as Node).is_inside_tree() and (p as Node).has_meta("curve_solid"):
			out.append(p)
	return out


## Edit mode's curves: every curve id of the edited solids ({id: true}).
func edit_ids() -> Dictionary:
	var out := {}
	for p: MeshInstance3D in edit_parts():
		for id in spec_ids(p.get_meta("curve_solid")):
			out[int(id)] = true
	return out


## What Tab edits: the picked solid, the solid of the picked face or edges, the solids picked in the view
## or the overview.
func _parts_to_edit() -> Array:
	var out: Array = []
	var add := func(p):
		if p is MeshInstance3D and is_instance_valid(p) and not p in out:
			out.append(p)
	add.call(picked_solid())
	var pa: Dictionary = get_meta("patch", {})
	if not pa.is_empty():
		add.call(instance_from_id(int(pa.get("part", 0))))
	for i in sel:
		if i < curves.size():
			add.call(solid_of_curve(int(curves[i].get("id", -1))))
	for p in ed.selected_parts():
		add.call(p)
	if out.is_empty():
		add.call(ed.part)
	return out


func toggle_edit_mode() -> void:
	set_edit_mode(not (ec_edit or ed.mode == "edit"))


## Edit mode on (the solids `parts` - none given: what's picked) or off (back to Object mode: the edited
## solid picked whole). A mesh object picked: the mesh's own Edit mode (its vertices, edges and faces as
## they are - MeshEditor.enter_edit); other plain meshes are made ECurve objects first, in the background.
func set_edit_mode(on: bool, parts: Array = []) -> void:
	if not on and ed.mode == "edit":
		ed._leave_edit(true)   # (a mesh object's Edit mode: back to Object mode, its edits one step)
		_sync_mode_ui()
		return
	if on and ed.mode == "edit":
		return
	if on and parts.is_empty() and ed.is_mesh_object(ed.part):
		if ec_edit:
			set_edit_mode(false)
		ed.enter_edit()
		_sync_mode_ui()
		return
	if not on:
		if has_meta("knife"):
			knife_stop()   # (the knife: Edit mode's only)
		var was := edit_parts()
		ec_edit = false
		ec_parts = []
		select(-1)
		if not was.is_empty():
			if ed.part != was[0]:
				ed.select_part(was[0])
			solid_chosen(was[0])
		ed._say("Object mode: a click picks a solid whole - Tab edits its vertices, edges and faces.")
	else:
		var ps: Array = parts if not parts.is_empty() else _parts_to_edit()
		var plain := ps.filter(func(p): return not (p as Node).has_meta("curve_solid"))
		ps = ps.filter(func(p): return (p as Node).has_meta("curve_solid"))
		if not plain.is_empty():
			convert_parts(plain)
		if ps.is_empty():
			ed._say("Being made an ECurve object - Tab again once it is." if not plain.is_empty() else "Pick a solid first: Edit mode (Tab) edits its vertices, edges and faces.")
			_sync_mode_ui()
			return
		ec_parts = ps.map(func(p): return (p as Object).get_instance_id())
		ec_edit = true
		select(-1)
		ed._say("Edit mode: %s - %s select (1 vertices, 2 edges, 3 faces, 4 auto; A all; Tab: back)." % [", ".join(ps.map(func(p): return str((p as Node).name))), EC_KIND_NAMES[ec_kind].to_lower()])
	_sync_mode_ui()
	_refresh_panel()
	if layer:
		layer.queue_redraw()


## Edit mode's select mode: 0 vertices, 1 edges, 2 faces, 3 Auto (in Object mode: into Edit mode first).
func set_edit_kind(k: int) -> void:
	if ed.mode != "edit" and not ec_edit and ed.is_mesh_object(ed.part):
		ed.enter_edit()   # (a mesh object: its own Edit mode)
	if ed.mode == "edit":
		ed.set_kind(clampi(k, 0, 3))
		_sync_mode_ui()
		return
	ec_kind = clampi(k, 0, 3)
	if not ec_edit:
		set_edit_mode(true)
		if not ec_edit:
			_sync_mode_ui()
			return
	# (what's picked of another kind let go - the vertices' curves stay lit only while they have points picked)
	match ec_kind:
		0:
			set_meta("patch", {})
			var pts := picked_points()
			sel = []
			for e in pts:
				if not int(e[0]) in sel:
					sel.append(int(e[0]))
		1:
			set_meta("points", [])
			set_meta("patch", {})
		2:
			set_meta("points", [])
			if (get_meta("patch", {}) as Dictionary).is_empty():
				sel = []
	ed._say("%s select%s." % [EC_KIND_NAMES[ec_kind], " - a click picks a vertex, again its edge, a face, the solid" if ec_kind == 3 else ""])
	_sync_mode_ui()
	_refresh_panel()
	_sync_pick_overlay()
	if layer:
		layer.queue_redraw()


## A: every vertex / edge of the edited solids picked (`on`), or none (Alt+A).
func edit_select_all(on: bool) -> void:
	if not ec_edit:
		return
	if not on:
		select(-1)
		return
	var mine := edit_ids()
	var all_c: Array = []
	for i in curves.size():
		if mine.has(int(curves[i].get("id", -1))) and not curves[i].get("hidden", false):
			all_c.append(i)
	set_meta("patch", {})
	set_meta("solid", 0)
	sel = all_c
	if ec_kind == 0 or ec_kind == 3:
		var pts: Array = []
		for i in all_c:
			for j in (curves[i]["ctrl"] as PackedVector3Array).size():
				pts.append([i, j])
		_set_points(pts)
	else:
		set_meta("points", [])
	_refresh_panel()
	_sync_pick_overlay()
	layer.queue_redraw()


## The toolbar's mode and select-mode buttons as the mode is (the editor's).
func _sync_mode_ui() -> void:
	if ed and ed.has_method("_sync_ec_mode"):
		ed._sync_ec_mode()


## An edited solid's vertex under `at` (any of its edges', picked or not): [curve, point] ([] - none). The
## nearest within HANDLE_PX; one behind the solid isn't.
func _edit_handle(at: Vector2, mine: Dictionary) -> Array:
	var own := owner_xfs()
	var best := HANDLE_PX
	var got: Array = []
	_begin_occ(false)
	for i in curves.size():
		var c: Dictionary = curves[i]
		if c.get("hidden", false) or not mine.has(int(c.get("id", -1))):
			continue
		var x := cx(c, own)
		var k: PackedVector3Array = c["ctrl"]
		for j in k.size():
			var d := _screen(x * k[j]).distance_to(at)
			if d < best and not _hidden(_mx() * (x * k[j])):
				best = d
				got = [i, j]
	_end_occ()
	return got


## A left press as the mode has it: 1 - taken; 0 - not the edge tools' (the editor's: a solid picked, the
## view turned); -1 - on as ever (a loose edge, a tool step, a collection, Auto).
func _mode_press(mb: InputEventMouseButton) -> int:
	var at := mb.position
	if not ec_edit:
		if picked_group() != null or not _ghost_hit(at).is_empty():
			return -1
		var h := pick_handle(at)
		if not h.is_empty() and solid_of_curve(int(curves[int(h[0])].get("id", -1))) == null:
			return -1   # (a loose edge's vertex)
		var i := pick(at)
		if i >= 0 and solid_of_curve(int(curves[i].get("id", -1))) == null:
			return -1   # (a loose edge)
		if not sel.is_empty() or not picked_points().is_empty() or not (get_meta("patch", {}) as Dictionary).is_empty():
			select(-1)   # (a solid's edges or vertices picked before: let go - the editor picks the solid)
		return 0
	if ec_kind == 3:
		return -1
	var mine := edit_ids()
	var own := owner_xfs()
	match ec_kind:
		0:
			var h := _edit_handle(at, mine)
			if h.is_empty():
				return _edit_miss(mb)
			var ci := int(h[0])
			var j := int(h[1])
			if mb.shift_pressed:
				pick_point(ci, j, true)
				_tidy_vertex_sel()
				return 1
			if not point_picked(ci, j):
				sel = [ci]
				set_meta("patch", {})
				set_meta("solid", 0)
				set_meta("points", [])
				pick_point(ci, j)
			set_meta("last_handle", [ci, j])
			var hx := cx(curves[ci], own)
			var multi := []
			for pe in picked_points():
				if int(pe[0]) == ci and int(pe[1]) == j:
					continue
				var ex := cx(curves[int(pe[0])], own)
				multi.append([int(pe[0]), int(pe[1]), ex * (curves[int(pe[0])]["ctrl"][int(pe[1])] as Vector3), ex])
			_drag = {"handle": h, "before": _state(), "x": hx, "own": own, "press": at,
				"start": hx * (curves[ci]["ctrl"][j] as Vector3), "moved": false, "multi": multi, "grow": -1}
			layer.queue_redraw()
			return 1
		1:
			var hit := pick_at(at, mine)
			if hit.is_empty():
				return _edit_miss(mb)
			var i := int(hit["i"])
			if mb.shift_pressed:
				set_meta("points", [])
				select(i, true)
				return 1
			if not i in sel or not picked_points().is_empty() or not (get_meta("patch", {}) as Dictionary).is_empty():
				select(i)
			var at3: Vector3 = cx(curves[i], own) * (hit["p"] as Vector3)
			if _any_baked([i]):
				_drag = {"baked_curve": i, "before": _state(), "press": at, "start": at3, "moved": false, "grow_c": false}
			else:
				_drag = {"curve": i, "before": _state(), "press": at, "start": at3, "orig": curves.duplicate(true), "moved": false, "own": own, "grow_c": false}
			return 1
		2:
			var sh := _baked_hit(at)
			if sh.is_empty() or not sh["part"] in edit_parts():
				if sh.is_empty() and edit_parts().all(func(p): return str((p.get_meta("curve_solid") as Dictionary).get("kind", "")) != "edges"):
					ed._say("This solid is made from its edges' shapes (an extrude, a revolve...): pick its vertices or edges (1 / 2) - its faces follow them.")
				return _edit_miss(mb)
			_drag = {"surface": true, "face": true, "before": _state(), "press": at, "start": _mx().affine_inverse() * (sh["world"] as Vector3), "moved": false}
			return 1
	return -1


## Edit mode, a press on none of the edited solids' vertices / edges / faces: what's picked let go (Shift:
## kept); the press is the editor's (a drag turns the view) - it picks no other solid while editing.
func _edit_miss(mb: InputEventMouseButton) -> int:
	if not mb.shift_pressed and (not sel.is_empty() or not picked_points().is_empty() or not (get_meta("patch", {}) as Dictionary).is_empty()):
		select(-1)
	return 0


## Vertex select: only the curves with a vertex picked lit.
func _tidy_vertex_sel() -> void:
	var keep: Array = []
	for e in picked_points():
		if not int(e[0]) in keep:
			keep.append(int(e[0]))
	sel = keep
	_refresh_panel()
	layer.queue_redraw()


# --- clicking again picks bigger: point -> its curve -> a patch it bounds -> the point ... ----------

## Only point `j` of curve `ci` picked (its curve's points shown, nothing else picked).
func pick_only_point(ci: int, j: int) -> void:
	sel = [ci]
	set_meta("patch", {})
	set_meta("solid", 0)
	set_meta("points", [])
	pick_point(ci, j)
	set_meta("cycle", {"id": int(curves[ci].get("id", -1)), "j": j, "level": 0})


## What's picked now, seen from point `j` of curve `ci` as the last click left it: 0 the point, 1 its
## curve, 2 a patch beside it; -1 - something else (a fresh click starts at the point).
func _cycle_level(ci: int, j: int) -> int:
	var m: Dictionary = get_meta("cycle", {})
	if m.is_empty() or int(m.get("id", -2)) != int(curves[ci].get("id", -1)) or int(m.get("j", -1)) != j:
		return -1
	match int(m.get("level", -1)):
		0:
			return 0 if picked_points() == [[ci, j]] else -1
		1:
			return 1 if sel == [ci] and picked_points().is_empty() and picked_patch().is_empty() else -1
		2:
			var pa := picked_patch()
			return 2 if not pa.is_empty() and int(curves[ci].get("id", -1)) in (pa["ids"] as Array) else -1
		3:
			var ps := picked_solid()
			return 3 if ps != null and ps == _edges_part_of(int(curves[ci].get("id", -1))) else -1
	return -1


## The pick grown to `level` from the point `h` [curve, point] clicked at `at`: its curve (1), a patch
## beside it (2 - none: back to the point).
func _grow_selection(h: Array, level: int, at: Vector2) -> void:
	var ci := int(h[0])
	var j := int(h[1])
	if level == 1:
		sel = [ci]
		set_meta("points", [])
		set_meta("patch", {})
		set_meta("solid", 0)
		set_meta("cycle", {"id": int(curves[ci].get("id", -1)), "j": j, "level": 1})
		ed._say("The edge (click again: a face it bounds).")
	elif level == 2 and grow_to_patch(ci, at):
		set_meta("cycle", {"id": int(curves[ci].get("id", -1)), "j": j, "level": 2})
	elif level == 3 and _edges_part_of(int(curves[ci].get("id", -1))) != null:
		pick_solid(_edges_part_of(int(curves[ci].get("id", -1))))
		set_meta("cycle", {"id": int(curves[ci].get("id", -1)), "j": j, "level": 3})
	else:
		pick_only_point(ci, j)
	_refresh_panel()
	layer.queue_redraw()


## A patch curve `ci` bounds picked - the one under `at` if it's one of them, else the first beside it.
## False - it bounds none (not a baked solid's edge).
func grow_to_patch(ci: int, at: Vector2) -> bool:
	var id := int(curves[ci].get("id", -1))
	var p := _edges_part_of(id)
	if p == null:
		return false
	if pick_patch(at) and id in (picked_patch().get("ids", []) as Array):
		return true
	var spec: Dictionary = p.get_meta("curve_solid")
	var fs := _faces_of(spec)
	var face: PackedInt32Array = fs["face"]
	var seen := {}
	var v: PackedVector3Array = fs["v"]
	var t: PackedInt32Array = fs["t"]
	for ti in face.size():
		var f := face[ti]
		if seen.has(f):
			continue
		seen[f] = true
		var ids := _face_ids(spec, fs, f)
		if id in ids:
			set_meta("patch", {"part": p.get_instance_id(), "ids": ids, "seed": (v[t[ti * 3]] + v[t[ti * 3 + 1]] + v[t[ti * 3 + 2]]) / 3.0})
			set_meta("points", [])
			sel = []
			for pid in ids:
				var k := _curve_index(int(pid))
				if k >= 0:
					sel.append(k)
			_refresh_panel()
			layer.queue_redraw()
			ed._say("A face it bounds (click again: back to the edge).")
			return true
	return false


var _hover_plane := {}


## The curve ids baked solids are made of (their curves are part of them: reshaped by their points, not
## moved off them).
func baked_ids() -> Dictionary:
	var out := {}
	if ed == null or ed.model == null:
		return out
	for p: MeshInstance3D in ed.parts():
		if p.has_meta("curve_solid"):
			_baked_walk(p.get_meta("curve_solid"), out)
	return out


static func _baked_walk(spec: Dictionary, out: Dictionary) -> void:
	if str(spec.get("kind", "")) == "bool":
		_baked_walk(spec.get("a", {}), out)
		_baked_walk(spec.get("b", {}), out)
	elif str(spec.get("kind", "")) in ["baked", "edges"]:
		for id in spec.get("ids", []):
			out[int(id)] = true


## One of curves `idx` (indices) is a baked solid's.
func _any_baked(idx: Array) -> bool:
	var b := baked_ids()
	for i in idx:
		if int(i) < curves.size() and b.has(int(curves[int(i)].get("id", -1))):
			return true
	return false


## A baked solid's edge point moved from `was` to `to`: the same corner on its other edges moves too (the
## edges stay joined).
func _move_corner(ci: int, was: Vector3, to: Vector3) -> void:
	var id := int(curves[ci].get("id", -1))
	var nets := _corner_nets()
	if not nets.has(id):
		return
	for j0 in nets[id]:
		var j := _curve_index(int(j0))
		if j < 0 or j == ci:
			continue
		var k: PackedVector3Array = curves[j]["ctrl"]
		var hit := false
		for m in k.size():
			if k[m].distance_to(was) < 1e-4:
				k[m] = to
				hit = true
		if hit:
			curves[j]["ctrl"] = k


## The curves (indices) of points `group` ([curve, point, ...] each) whose solid moves whole with them -
## every point of every edge of it in the group: no corner of theirs left to carry along.
func _whole_nets(group: Array) -> Dictionary:
	var count := {}
	for e in group:
		count[int(e[0])] = int(count.get(int(e[0]), 0)) + 1
	var nets := _corner_nets()
	var out := {}
	for ci in count:
		var id := int(curves[ci].get("id", -1))
		if not nets.has(id):
			continue
		var whole := true
		for j0 in nets[id]:
			var j := _curve_index(int(j0))
			if j < 0 or int(count.get(j, 0)) < (curves[j]["ctrl"] as PackedVector3Array).size():
				whole = false
				break
		if whole:
			out[ci] = true
	return out


## A drag's first move held over from the frame it began in (drag_due): made now.
func _flush_drag_due() -> void:
	if not has_meta("drag_due"):
		return
	var dd: Array = get_meta("drag_due")
	remove_meta("drag_due")
	if not _drag.is_empty() and _drag.has("group"):
		_drag_to(dd[0], dd[1])


## The solids a drag can change: those of its points' curves (and their twins'), the whole solid of each
## (its corners move along) - {part: true}; a placeholder entry when it's none, so the rest still aren't looked at.
func _drag_solids() -> Dictionary:
	var cis := {}
	for e in _dragged_points():
		cis[int(e[0])] = true
	for e in _drag.get("twins", []):
		cis[int(e[0])] = true
	if not _drag.has("group") and not _drag.has("handle"):
		for i in sel:
			cis[int(i)] = true
	var ids := {}
	var nets := _corner_nets()
	for ci in cis:
		if int(ci) < 0 or int(ci) >= curves.size():
			continue
		var id := int(curves[int(ci)].get("id", -1))
		ids[id] = true
		if nets.has(id):
			for x in nets[id]:
				ids[int(x)] = true
	var out := {}
	for p: MeshInstance3D in ed.parts():
		var sp: Dictionary = p.get_meta("curve_solid", {})
		if sp.is_empty():
			continue
		for id in spec_ids(sp):
			if ids.has(int(id)):
				out[p] = true
				break
	if out.is_empty():
		out[null] = true
	return out


## Each baked solid's curve id -> the ids of its solid's curves (made once a frame: a solid dragged moves
## hundreds of corners, each looked up here, not in every solid and curve).
func _corner_nets() -> Dictionary:
	var fr := Engine.get_process_frames()
	if has_meta("corner_nets") and int(get_meta("corner_nets_at", -1)) == fr and int(get_meta("corner_nets_n", -1)) == curves.size():
		return get_meta("corner_nets")
	var out := {}
	if ed and ed.model:
		for p: MeshInstance3D in ed.parts():
			var spec: Dictionary = p.get_meta("curve_solid", {})
			if str(spec.get("kind", "")) != "edges":
				continue
			var ids := PackedInt64Array()
			for x in spec.get("ids", []):
				ids.append(int(x))
			for x in ids:
				out[x] = ids
	set_meta("corner_nets", out)
	set_meta("corner_nets_at", fr)
	set_meta("corner_nets_n", curves.size())
	return out


## Dragging points and curves in 3D, measured from where the press was (nothing jumps): still for the
## first few pixels, then - Smart axis move (the editor's move mode) - along the model's X, Y or Z,
## whichever runs closest to the drag on screen (drawn through it, in its colour); X / Y / Z while
## dragging pick one (again: free); Shift, or Perspective move: free over the axis plane facing the view
## most squarely. Smooth - no snapping (Ctrl held: whole grid steps).
const DRAG_DEAD_PX := 6.0
const AXIS_COLS := [Color(1.0, 0.36, 0.33), Color(0.45, 0.95, 0.4), Color(0.4, 0.62, 1.0)]


## The model's axis `k` as the screen shows it at model point `o` (ZERO: pointing at the camera).
func _axis_on_screen(o: Vector3, k: int) -> Vector2:
	var mx := _mx()
	var a: Vector2 = ed.view.project(mx * o)
	var b: Vector2 = ed.view.project(mx * (o + ([Vector3.RIGHT, Vector3.UP, Vector3.BACK][k] as Vector3) * 0.1))
	return b - a if (b - a).length() > 0.5 else Vector2.ZERO


## Where along the line through `o` along `a` (model space) the mouse at `at` is nearest (INF: looking
## straight along it).
func _line_t(at: Vector2, o: Vector3, a: Vector3) -> float:
	var inv := _mx().affine_inverse()
	var r: Array = ed.view.ray(at)
	var r0: Vector3 = inv * (r[0] as Vector3)
	var rd: Vector3 = (inv.basis * (r[1] as Vector3)).normalized()
	var w := o - r0
	var b := a.dot(rd)
	var den := 1.0 - b * b
	if den < 1e-6:
		return INF
	return (b * rd.dot(w) - a.dot(w)) / den


## The drag's move so far (model space; INF - none yet). Smooth - `stepped` (Ctrl held): in whole grid steps.
func _drag_delta(at: Vector2, stepped: bool) -> Vector3:
	var press: Vector2 = _drag["press"]
	var o: Vector3 = _drag["start"]
	if not _drag.has("axis") and not _drag.has("plane_n"):
		if at.distance_to(press) < DRAG_DEAD_PX:
			return Vector3.INF
		if ed.get("move_mode") == "perspective" or Input.is_key_pressed(KEY_SHIFT):
			_drag["plane_n"] = _facing_axis()
		else:
			var d := (at - press).normalized()
			var best := 1
			var bd := -1.0
			for k in 3:
				var sd := _axis_on_screen(o, k)
				if sd == Vector2.ZERO:
					continue   # (pointing at the camera: not what a drag across the screen means)
				var al := absf(d.dot(sd.normalized()))
				if al > bd:
					bd = al
					best = k
			_drag["axis"] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK][best]
		_drag_hint()
	var step := grid_step if stepped else 0.0
	if _drag.has("axis"):
		var a: Vector3 = _drag["axis"]
		var t0 := _line_t(press, o, a)
		var t1 := _line_t(at, o, a)
		if t0 == INF or t1 == INF:
			return Vector3.INF
		var t := t1 - t0
		if step > 0.0:
			t = snappedf(t, step)
		return a * t
	var n: Vector3 = _drag["plane_n"]
	var pl := _plane(o, n, Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.UP)
	var h0 := _on_plane(press, pl)
	var h1 := _on_plane(at, pl)
	if h0 == Vector3.INF or h1 == Vector3.INF:
		return Vector3.INF
	var dv := h1 - h0
	if step > 0.0:
		dv = dv.snapped(Vector3.ONE * step)
		dv -= n * dv.dot(n)   # (kept on the plane)
	return dv


## The model's axis plane the view looks at most squarely: its normal (model space).
func _facing_axis() -> Vector3:
	var fwd: Vector3 = _mx().basis.inverse() * (-ed.view.cam.global_basis.z)
	var k := 0
	for i in 3:
		if absf(fwd[i]) > absf(fwd[k]):
			k = i
	return [Vector3.RIGHT, Vector3.UP, Vector3.BACK][k]


func _drag_hint() -> void:
	if _drag.has("axis"):
		var k := [Vector3.RIGHT, Vector3.UP, Vector3.BACK].find(_drag["axis"])
		ed.view.hint = "Along %s - X / Y / Z: another axis (again: free), Ctrl: grid steps" % "XYZ"[k]
	elif _drag.has("plane_n"):
		var k := [Vector3.RIGHT, Vector3.UP, Vector3.BACK].find(_drag["plane_n"])
		ed.view.hint = "Free on the %s plane - X / Y / Z: along an axis, Ctrl: grid steps" % ["YZ", "XZ", "XY"][k]


## Guides on (the Guides box; a meta - hot reload safe).
func guides_on() -> bool:
	return not bool(get_meta("guides_off", false))


const GUIDE_PX := 8.0


## What a dragged point can line up with (model space), once a drag - an axis each: {v: its levels
## (PackedFloat64Array), at: a point there each, kind: 0 its own curve's point / 1 a point / 2 a flat
## face square to that axis}. Packed - tens of thousands of them, no dictionary each.
const GUIDE_KINDS := ["own", "point", "face"]


## What the guide levels were made for: the edges' number, newest id, places and which are hidden, and
## the solids' places - when any of these change they're made again.
func _guide_sig() -> int:
	var places := []
	if ed and ed.model:
		var inv := _mx().affine_inverse()
		for p: MeshInstance3D in ed.parts():
			places.append([p.get_instance_id(), inv * p.global_transform, p.mesh.get_instance_id() if p.mesh else 0, p.is_visible_in_tree()])
	return hash([curves, places])   # (the edges as they are - hidden ones too: one native hash)


## Model axis `a`'s guide levels - every edge vertex and flat face square to it: [values (sorted), their
## points, their curves (-1: a face), their vertices] - kept (guide_static) till _guide_sig changes;
## a drag's own points are passed over where they're used.
func _guide_static(a: int) -> Array:
	var gs: Dictionary = get_meta("guide_static", {})
	# (checked once a drag, as it begins - its own moves don't count)
	if not _drag.has("guide_checked"):
		if not _drag.is_empty():
			_drag["guide_checked"] = true
		var sig := _guide_sig()
		if gs.is_empty() or int(gs.get("sig", 0)) != sig:
			gs = {"sig": sig, "axes": [null, null, null]}
			set_meta("guide_static", gs)
	if (gs["axes"] as Array)[a] == null:
		(gs["axes"] as Array)[a] = _guide_axis_make(a)
	return gs["axes"][a]


func _guide_axis_make(a: int) -> Array:
	var vs := PackedFloat64Array()
	var ats := PackedVector3Array()
	var cis := PackedInt32Array()
	var js := PackedInt32Array()
	var own := owner_xfs()
	for ci in curves.size():
		if curves[ci].get("hidden", false):
			continue
		var x := cx(curves[ci], own)
		var k: PackedVector3Array = curves[ci]["ctrl"]
		var circle := str(curves[ci]["kind"]) == "circle"
		for j in k.size():
			if circle and j == 1:
				continue   # (a circle's rim handle: not a point on it worth lining up with)
			var q := x * k[j]
			vs.append(q[a])
			ats.append(q)
			cis.append(ci)
			js.append(j)
	var inv := _mx().affine_inverse()
	for p: MeshInstance3D in ed.parts():
		if not p.is_visible_in_tree() or p.mesh == null or p.mesh.get_surface_count() == 0:
			continue
		for fe in _face_levels(p, inv * p.global_transform)[2]:
			if int(fe[0]) != a:
				continue
			vs.append(float(fe[1]))
			ats.append(fe[2])
			cis.append(-1)
			js.append(-1)
	var order := PackedVector2Array()
	order.resize(vs.size())
	for i in vs.size():
		order[i] = Vector2(vs[i], i)
	order.sort()
	var sv := PackedFloat64Array()
	var sa := PackedVector3Array()
	var sc := PackedInt32Array()
	var sj := PackedInt32Array()
	sv.resize(vs.size())
	sa.resize(vs.size())
	sc.resize(vs.size())
	sj.resize(vs.size())
	for i in order.size():
		var o := int(order[i].y)
		sv[i] = vs[o]
		sa[i] = ats[o]
		sc[i] = cis[o]
		sj[i] = js[o]
	return [sv, sa, sc, sj]


## The curves (indices) this drag moves whole - no guide from them ({curve: true}).
func _guide_moving() -> Dictionary:
	if _drag.has("guide_moving"):
		return _drag["guide_moving"]
	var moving := {}
	if not _drag.has("handle"):
		for i in sel:
			moving[int(i)] = true
	for e in _drag.get("group", []):
		moving[int(e[0])] = true
	_drag["guide_moving"] = moving
	return moving


## (nothing being dragged) The guide levels made ahead, an axis a frame, when the edges changed.
func _warm_guides() -> void:
	if not _drag.is_empty() or not op.is_empty() or curves.is_empty():
		return
	var gs: Dictionary = get_meta("guide_static", {})
	var sig := _guide_sig()
	if gs.is_empty() or int(gs.get("sig", 0)) != sig:
		gs = {"sig": sig, "axes": [null, null, null]}
		set_meta("guide_static", gs)
	for a in 3:
		if (gs["axes"] as Array)[a] == null:
			(gs["axes"] as Array)[a] = _guide_axis_make(a)
			return


## Part `p`'s flat faces square to an axis, `rel` its place in the model: [mesh, rel, [[axis, level,
## middle]...]] - kept till its mesh or place changes (worked out over every triangle of ninety solids at
## each drag's start was its first frame's 80 ms; made ahead while nothing's going on: _warm_face_levels).
func _face_levels(p: MeshInstance3D, rel: Transform3D) -> Array:
	var fc: Array = p.get_meta("face_levels", [])
	if fc.size() == 3 and fc[0] == p.mesh and fc[1] == rel:
		return fc
	var levels := {}
	for si in p.mesh.get_surface_count():
		var arr := p.mesh.surface_get_arrays(si)
		var pv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(pv.size()))
		for t in range(0, ix.size(), 3):
			var a3 := rel * pv[ix[t]]
			var b3 := rel * pv[ix[t + 1]]
			var c3 := rel * pv[ix[t + 2]]
			var cr := (b3 - a3).cross(c3 - a3)
			var ar := cr.length()
			if ar < 1e-10:
				continue
			var n := cr / ar
			for ax in 3:
				if absf(n[ax]) > 0.9995:
					var lk := "%d:%.4f" % [ax, a3[ax]]
					var le: Array = levels.get(lk, [ax, a3[ax], 0.0, Vector3.ZERO])
					le[2] = float(le[2]) + ar
					le[3] = (le[3] as Vector3) + (a3 + b3 + c3) / 3.0 * ar
					levels[lk] = le
	var flist := []
	for lk in levels:
		var le: Array = levels[lk]
		if float(le[2]) > 1e-6:
			flist.append([int(le[0]), float(le[1]), (le[3] as Vector3) / float(le[2])])
	fc = [p.mesh, rel, flist]
	p.set_meta("face_levels", fc)
	return fc


## One solid's guide levels worked out ahead, a frame at a time while nothing's dragged (a drag's first
## frame then finds them ready).
func _warm_face_levels() -> bool:
	if ed == null or ed.model == null or not _drag.is_empty() or not op.is_empty():
		return false
	var t0 := Time.get_ticks_usec()
	var inv := _mx().affine_inverse()
	for p: MeshInstance3D in ed.parts():
		if not p.is_visible_in_tree() or p.mesh == null or p.mesh.get_surface_count() == 0:
			continue
		var fc: Array = p.get_meta("face_levels", [])
		var rel := inv * p.global_transform
		if fc.size() == 3 and fc[0] == p.mesh and fc[1] == rel:
			continue
		_face_levels(p, rel)
		if Time.get_ticks_usec() - t0 > 3000:
			set_meta("face_levels_done", false)
			return false
	set_meta("face_levels_done", true)
	return true   # (all ready)


func _warm_face_levels_done() -> bool:
	return bool(get_meta("face_levels_done", true))


## Point `p` (model space) lined up with the guides along the axes it's free to move on: snapped to the
## nearest level within GUIDE_PX on screen (its own curve's points first); _drag["guides"]: those used.
func _apply_guides(p: Vector3) -> Vector3:
	_drag["guides"] = []
	if not guides_on() or Input.is_key_pressed(KEY_ALT):
		return p
	var free_k := []
	if _drag.has("axis"):
		free_k = [[Vector3.RIGHT, Vector3.UP, Vector3.BACK].find(_drag["axis"])]
	elif _drag.has("plane_n"):
		var nk := [Vector3.RIGHT, Vector3.UP, Vector3.BACK].find(_drag["plane_n"])
		for a in 3:
			if a != nk:
				free_k.append(a)
	var out := p
	for a in free_k:
		var sd := _axis_on_screen(p, a)
		if sd == Vector2.ZERO:
			continue
		var tol := GUIDE_PX / (sd.length() / 0.1)   # (the screen's GUIDE_PX in metres along this axis, here)
		var best = null
		var bs := INF
		# (every vertex's and flat face's level along this axis, sorted, kept till the edges change - made
		# ahead while nothing's going on; this drag's own moving points passed over here)
		var ax: Array = _guide_static(a)
		var vs: PackedFloat64Array = ax[0]
		var cis: PackedInt32Array = ax[2]
		var js: PackedInt32Array = ax[3]
		var mv := _guide_moving()
		var mine: Array = _drag.get("handle", [-1, -1])
		var from := vs.bsearch(p[a] - tol)
		var upto := vs.bsearch(p[a] + tol, false)
		for gi in range(from, upto):
			var gci := cis[gi]
			if gci >= 0 and (mv.has(gci) or (gci == int(mine[0]) and js[gi] == int(mine[1]))):
				continue
			var g := {"k": a, "v": vs[gi], "at": (ax[1] as PackedVector3Array)[gi], "kind": GUIDE_KINDS[2 if gci < 0 else (0 if gci == int(mine[0]) else 1)]}
			var dv := absf(float(g["v"]) - p[a])
			if dv > tol:
				continue
			var score: float = dv / tol + {"own": 0.0, "point": 0.15, "face": 0.3}[g["kind"]]
			if score < bs:
				bs = score
				best = g
		if best != null:
			out[a] = float(best["v"])
			(_drag["guides"] as Array).append(best)
	return out


func _drag_to(at: Vector2, stepped: bool) -> void:
	var d := _drag_delta(at, stepped)
	if d == Vector3.INF:
		return
	if not stepped:
		d = _apply_guides((_drag["start"] as Vector3) + d) - (_drag["start"] as Vector3)
	_drag["moved"] = true
	_drag["delta"] = d
	if _sym_on() and not _drag.has("twins"):
		_drag["twins"] = _find_twins(_dragged_points())   # (found once, where they started)
	if not _drag.has("solids_only") or (_drag.has("twins") and not _drag.has("solids_twins")):
		_drag["solids_only"] = _drag_solids()   # (with the twins' solids, once they're known)
		if _drag.has("twins"):
			_drag["solids_twins"] = true
		_drag.erase("line_cis")
	if _drag.has("group"):
		var moved := []
		for e in _drag["group"]:
			var km: PackedVector3Array = curves[int(e[0])]["ctrl"]
			var wm := km[int(e[1])]
			km[int(e[1])] = (e[3] as Transform3D).affine_inverse() * ((e[2] as Vector3) + d)
			curves[int(e[0])]["ctrl"] = km
			moved.append([int(e[0]), wm, km[int(e[1])]])
		if not _drag.has("corner_skip"):
			_drag["corner_skip"] = _whole_nets(_drag["group"])
		var skip: Dictionary = _drag["corner_skip"]
		for m in moved:
			if not skip.has(int(m[0])):
				_move_corner(int(m[0]), m[1], m[2])
	elif _drag.has("handle"):
		var h: Array = _drag["handle"]
		var p: Vector3 = (_drag["start"] as Vector3) + d
		var k: PackedVector3Array = curves[h[0]]["ctrl"]
		var was := k[h[1]]
		k[h[1]] = (_drag.get("x", Transform3D()) as Transform3D).affine_inverse() * p
		curves[h[0]]["ctrl"] = k
		_move_corner(h[0], was, k[h[1]])
		for e in _drag.get("multi", []):
			# (the other picked points: the same move)
			var km: PackedVector3Array = curves[int(e[0])]["ctrl"]
			var wm := km[int(e[1])]
			km[int(e[1])] = (e[3] as Transform3D).affine_inverse() * ((e[2] as Vector3) + d)
			curves[int(e[0])]["ctrl"] = km
			_move_corner(int(e[0]), wm, km[int(e[1])])
	else:
		for i in sel:
			var k: PackedVector3Array = (_drag["orig"][i]["ctrl"] as PackedVector3Array).duplicate()
			var dl: Vector3 = cx(curves[i], _drag.get("own", {})).basis.inverse() * d   # (the move in the curve's own space)
			for j in k.size():
				k[j] += dl
			curves[i]["ctrl"] = k
	if _drag.has("twins"):
		_move_twins(_drag["twins"])
	refresh_solids()   # (the solids made of them follow as they're dragged)
	layer.queue_redraw()


# --- manual vertices: an edge's bend into a vertex shaped by hand ----------------------------------

## Whether any edge has a manual vertex (the hover check is skipped otherwise).
func _has_manual() -> bool:
	for c in curves:
		if str(c.get("kind", "")) == "path" and (c.get("sharp", PackedByteArray()) as PackedByteArray).has(2):
			return true
	return false


## The part of an edge beside a manual vertex under `at` (the half of the span nearest the vertex, within
## PICK_PX on screen): [curve, vertex, leaving it (true) or arriving, the span's points (model space)] -
## [] when none. Several edges meeting at one vertex: the one under the mouse.
func pick_tangent(at: Vector2) -> Array:
	var own := owner_xfs()
	var gone := _solid_curve_ids()
	gone.merge(_locked_ids())
	var best := PICK_PX
	var got := []
	for ci in curves.size():
		var c: Dictionary = curves[ci]
		if str(c.get("kind", "")) != "path" or c.get("hidden", false) or gone.has(int(c.get("id", -1))):
			continue
		var sh: PackedByteArray = c.get("sharp", PackedByteArray())
		if not sh.has(2):
			continue
		var k: PackedVector3Array = c["ctrl"]
		var n := k.size()
		var closed := bool(c.get("closed", false))
		var x := cx(c, own)
		var tin: PackedVector3Array = c.get("tin", PackedVector3Array())
		var tout: PackedVector3Array = c.get("tout", PackedVector3Array())
		for j in mini(n, sh.size()):
			if sh[j] != 2:
				continue
			for leaving in [true, false]:
				var a := j if leaving else j - 1
				if not closed and (a < 0 or a >= n - 1):
					continue
				a = (a + n) % n
				var sp := _path_span(k, sh, closed, tin, tout, a, 16)
				var half := sp.slice(0, 9) if leaving else sp.slice(8)
				for m in half.size() - 1:
					var s0 := _screen(x * half[m])
					var s1 := _screen(x * half[m + 1])
					var d := Geometry2D.get_closest_point_to_segment(at, s0, s1).distance_to(at)
					if d < best:
						best = d
						var model_pts := PackedVector3Array()
						for q in sp:
							model_pts.append(x * q)
						got = [ci, j, leaving, model_pts]
	return got


## (dragging the part of an edge beside a manual vertex) its tangent there set so the edge's handle on
## that side - a third of the way along it - follows the mouse.
func _tangent_to(at: Vector2, stepped: bool) -> void:
	var d := _drag_delta(at, stepped)
	if d == Vector3.INF:
		return
	_drag["moved"] = true
	_drag["delta"] = d
	var tg: Array = _drag["tangent"]
	var ci := int(tg[0])
	var j := int(tg[1])
	var c: Dictionary = curves[ci]
	var x: Transform3D = _drag["x"]
	var hl := x.affine_inverse() * ((_drag["start"] as Vector3) + d)
	var v: Vector3 = (c["ctrl"] as PackedVector3Array)[j]
	var key_ := "tout" if bool(tg[2]) else "tin"
	var tv: PackedVector3Array = (c[key_] as PackedVector3Array).duplicate()
	tv[j] = (hl - v) * 3.0 if bool(tg[2]) else (v - hl) * 3.0
	c[key_] = tv
	curves[ci] = c
	refresh_solids()   # (a solid made of it follows)
	layer.queue_redraw()


## The part of the edge being shaped (or under the mouse, ready to be) glowing green: the span beside the
## manual vertex, and its handle.
func _draw_tangent_glow() -> void:
	var tg: Array = []
	if _drag.has("tangent"):
		var t0: Array = _drag["tangent"]
		var c: Dictionary = curves[int(t0[0])]
		var k: PackedVector3Array = c["ctrl"]
		var n := k.size()
		var a := int(t0[1]) if bool(t0[2]) else (int(t0[1]) - 1 + n) % n
		var x := cx(c, owner_xfs())
		var sp := _path_span(k, c.get("sharp", PackedByteArray()), bool(c.get("closed", false)), c.get("tin", PackedVector3Array()), c.get("tout", PackedVector3Array()), a, 16)
		var mp := PackedVector3Array()
		for q in sp:
			mp.append(x * q)
		tg = [t0[0], t0[1], t0[2], mp]
	elif has_meta("tan_hover"):
		tg = get_meta("tan_hover")
	if tg.is_empty() or int(tg[0]) >= curves.size():
		return
	var pts := PackedVector2Array()
	for q in (tg[3] as PackedVector3Array):
		var s2 := _screen(q)
		if s2.x > -1e5:
			pts.append(s2)
	if pts.size() < 2:
		return
	var live := _drag.has("tangent")
	var green := Color(0.3, 1.0, 0.45)
	layer.draw_polyline(pts, Color(green, 0.22 if live else 0.14), 14.0, true)   # (the glow)
	layer.draw_polyline(pts, Color(green, 0.45 if live else 0.3), 7.0, true)
	layer.draw_polyline(pts, Color(green.lightened(0.4), 1.0 if live else 0.8), 2.5, true)
	# its handle: from the vertex to a third of the way along
	var c2: Dictionary = curves[int(tg[0])]
	var x2 := cx(c2, owner_xfs())
	var v: Vector3 = (c2["ctrl"] as PackedVector3Array)[int(tg[1])]
	var tv: PackedVector3Array = c2.get("tout" if bool(tg[2]) else "tin", PackedVector3Array())
	if int(tg[1]) < tv.size():
		var hpt: Vector3 = v + tv[int(tg[1])] / 3.0 if bool(tg[2]) else v - tv[int(tg[1])] / 3.0
		var sv := _screen(x2 * v)
		var sh2 := _screen(x2 * hpt)
		if sv.x > -1e5 and sh2.x > -1e5:
			layer.draw_line(sv, sh2, Color(green, 0.9), 1.5, true)
			layer.draw_circle(sh2, 5.0, Color(0, 0, 0, 0.6))
			layer.draw_circle(sh2, 3.5, green.lightened(0.5))


# --- the knife: a new edge cut across a solid's surface ---------------------------------------------

const EditMeshK := preload("res://scripts/editor/mesh/edit_mesh.gd")
## After a cut: the faces either side of it laid out again by the topology rules (in the background).
const KNIFE_RELAYOUT := true


func knife_item() -> Array:
	return ["m_knife", "Knife", "K", "Cuts a new edge across a solid's surface: click points along it (the cut follows the surface\nbetween them; near a vertex or an edge a point snaps onto it - Ctrl: free),\nEnter or right-click to cut, Backspace to take a point back, Esc to stop. The new edge splits the faces it crosses, and shapes the solid like any of its edges.\nEdit mode (Tab) only.", begin_knife, ec_edit]


## The knife started: clicks on a solid now place the cut's points.
func begin_knife() -> void:
	if not ec_edit:
		ed._say("Knife: the ECurve object's Edit mode only - pick it and press Tab first.")   # (as a mesh's knife: its Edit mode)
		return
	cancel_op()
	set_meta("knife", {"part": null, "clicks": []})
	ed._say("Knife: click points across a solid's surface - Enter or right-click cuts, Backspace takes one back, Esc stops.")
	layer.queue_redraw()


func knife_stop() -> void:
	remove_meta("knife")
	ed._say("")
	layer.queue_redraw()


func knife_back() -> void:
	var kn: Dictionary = get_meta("knife")
	var cl: Array = kn["clicks"]
	if not cl.is_empty():
		cl.pop_back()
	if cl.is_empty():
		kn["part"] = null
	layer.queue_redraw()


## The knife's mouse: a click on the solid places a point (the first picks the solid); moving shows where
## the next would go.
func _knife_input(e: InputEvent) -> bool:
	var kn: Dictionary = get_meta("knife")
	var mm := e as InputEventMouseMotion
	if mm:
		kn["mouse"] = mm.position
		kn["snap"] = _knife_snap(mm.position, kn["part"]) if not mm.ctrl_pressed else {}
		layer.queue_redraw()
		return false   # (the view still turns with the middle button)
	var mb := e as InputEventMouseButton
	if mb == null or not mb.pressed:
		return mb != null and mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		knife_cut()
		return true
	if mb.button_index != MOUSE_BUTTON_LEFT or mb.alt_pressed:
		return false
	var hit := _baked_hit(mb.position)
	var sn: Dictionary = _knife_snap(mb.position, kn["part"]) if not mb.ctrl_pressed else {}
	if not sn.is_empty():
		hit = {"part": sn["part"], "world": sn["world"]}   # (on a vertex or an edge: exactly there)
	if hit.is_empty():
		ed._say("Knife: click on a solid's surface.")
		return true
	var p: MeshInstance3D = hit["part"]
	if kn["part"] != null and kn["part"] != p:
		ed._say("Knife: the cut stays on one solid (%s)." % (kn["part"] as Node).name)
		return true
	kn["part"] = p
	var inv := p.global_transform.affine_inverse()
	(kn["clicks"] as Array).append({"pos": inv * (hit["world"] as Vector3), "eye": inv * ed.view.cam.global_position})
	if mb.double_click:
		knife_cut()
	layer.queue_redraw()
	return true


## Where the knife snaps near `at` (Blender's way): a vertex of the solid's edges within SNAP_PX first, else
## the nearest point of one of its edges within SNAP_PX - only ones in sight (not behind the surface).
## {part, world, screen, kind ("vertex" / "edge")} or {} - free. `part`: the knife's solid (null: the one
## under the mouse).
func _knife_snap(at: Vector2, part) -> Dictionary:
	var p = part
	if not (p is MeshInstance3D) or not is_instance_valid(p):
		var h := _baked_hit(at)
		p = h.get("part")
	if not (p is MeshInstance3D) or not is_instance_valid(p):
		return {}
	var mx := _mx()
	var own := owner_xfs()
	var best_v := SNAP_PX
	var best_e := SNAP_PX
	var got_v := {}
	var got_e := {}
	for id in spec_ids((p as Node).get_meta("curve_solid", {})):
		var c := curve_by_id(int(id))
		if c.is_empty() or c.get("hidden", false):
			continue
		var x := mx * cx(c, own)
		if str(c.get("kind", "")) in ["line", "spline", "path"]:
			for q in (c["ctrl"] as PackedVector3Array):
				var w: Vector3 = x * q
				if ed.view.cam.is_position_behind(w):
					continue
				var sp: Vector2 = ed.view.cam.unproject_position(w)
				var d := sp.distance_to(at)
				if d < best_v:
					best_v = d
					got_v = {"part": p, "world": w, "screen": sp, "kind": "vertex"}
		var smp := sample(c)
		if bool(c.get("closed", false)) and smp.size() > 1:
			smp.append(smp[0])
		for i in range(1, smp.size()):
			var a: Vector3 = x * smp[i - 1]
			var b: Vector3 = x * smp[i]
			if ed.view.cam.is_position_behind(a) or ed.view.cam.is_position_behind(b):
				continue
			var sa: Vector2 = ed.view.cam.unproject_position(a)
			var sb: Vector2 = ed.view.cam.unproject_position(b)
			var cp := Geometry2D.get_closest_point_to_segment(at, sa, sb)
			var d := cp.distance_to(at)
			if d < best_e:
				# (the point of the edge nearest the mouse's line of sight - in 3D: a blend made on the screen
				# is off in perspective)
				var ro: Vector3 = ed.view.cam.project_ray_origin(cp)
				var rd: Vector3 = ed.view.cam.project_ray_normal(cp)
				var cl := Geometry3D.get_closest_points_between_segments(ro, ro + rd * 1e5, a, b)
				best_e = d
				got_e = {"part": p, "world": cl[1], "screen": ed.view.cam.unproject_position(cl[1]), "kind": "edge"}
	for g in [got_v, got_e]:
		if g.is_empty():
			continue
		# (in sight: nothing of the solids nearer the camera along its line)
		var hit := _baked_hit(g["screen"])
		var cam: Vector3 = ed.view.cam.global_position
		if hit.is_empty() or (hit["world"] as Vector3).distance_to(cam) >= (g["world"] as Vector3).distance_to(cam) - _snap_slack(g["world"]):
			return g
	return {}


## How far behind the surface a point on it may seem (the mesh between its points is flat - a curved
## edge's point lies a little under or over it): a hundredth of the way to the camera.
func _snap_slack(w: Vector3) -> float:
	return maxf(w.distance_to(ed.view.cam.global_position) * 0.01, 1e-4)


## The cut's path drawn: its points, the lines between them, and on to the mouse.
func _draw_knife() -> void:
	if not has_meta("knife"):
		return
	var kn: Dictionary = get_meta("knife")
	var p = kn["part"]
	var pts := PackedVector2Array()
	if p is MeshInstance3D and is_instance_valid(p):
		var m := _mx().affine_inverse() * (p as MeshInstance3D).global_transform
		for c in kn["clicks"]:
			pts.append(_screen(m * (c["pos"] as Vector3)))
	var sn: Dictionary = kn.get("snap", {})
	if kn.has("mouse"):
		pts.append(sn["screen"] if not sn.is_empty() else kn["mouse"])
	var col := Color(1.0, 0.85, 0.3)
	if not sn.is_empty():
		# (snapped: a square on a vertex, a ring on an edge - as Blender's knife shows it)
		var sp: Vector2 = sn["screen"]
		if str(sn["kind"]) == "vertex":
			layer.draw_rect(Rect2(sp - Vector2(7, 7), Vector2(14, 14)), Color(0, 0, 0, 0.6), false, 4.0)
			layer.draw_rect(Rect2(sp - Vector2(7, 7), Vector2(14, 14)), PICKED_PT_COL, false, 2.0)
		else:
			layer.draw_arc(sp, 8.0, 0.0, TAU, 24, Color(0, 0, 0, 0.6), 4.0, true)
			layer.draw_arc(sp, 8.0, 0.0, TAU, 24, PICKED_PT_COL, 2.0, true)
	if pts.size() >= 2:
		layer.draw_polyline(pts, Color(0, 0, 0, 0.6), 4.0, true)
		layer.draw_polyline(pts, col, 2.0, true)
	for i in pts.size() - (1 if kn.has("mouse") else 0):
		layer.draw_circle(pts[i], 5.0, Color(0, 0, 0, 0.6))
		layer.draw_circle(pts[i], 3.5, col)


## The cut made: the solid's mesh cut along the path (EditMesh's knife: across each face it crosses, the
## surface followed between the points), the cut a new edge of the solid - its faces split by it, its other
## edges kept as they were. One undo step.
func knife_cut() -> void:
	var kn: Dictionary = get_meta("knife")
	var p = kn["part"]
	var clicks: Array = kn["clicks"]
	if not (p is MeshInstance3D) or not is_instance_valid(p) or clicks.size() < 2:
		ed._say("Knife: place two points or more on a solid (Esc: stop).")
		return
	var before := _state()
	var res := knife_apply_to(p, clicks, false)
	if res.has("error"):
		ed._say("Knife: %s - nothing cut." % res["error"])
		return
	remove_meta("knife")
	# (the cut made this frame; the solid drawn anew the next (its look on a worker), the undo step the
	# frame after - all in one frame was ~90 ms. Anything done meanwhile finishes it first)
	set_meta("knife_due", {"before": before, "stage": 0, "at": Engine.get_process_frames(), "part": p, "edges": res.get("chains", [])})
	ed._say("Knife: a new edge across %s (%d vertices)." % [(p as Node).name, int(res["n"])])


## A knife cut's drawing and undo step, a frame each (`all`: whatever's left, now).
func _knife_step(all := false) -> void:
	if not has_meta("knife_due"):
		return
	var kd: Dictionary = get_meta("knife_due")
	if not all and Engine.get_process_frames() <= int(kd["at"]):
		return
	if int(kd["stage"]) == 0:
		set_meta("look_async", true)   # (the cut solid's new look made on a worker - the view keeps its frame rate)
		refresh_solids()
		remove_meta("look_async")
		kd["stage"] = 1
		kd["at"] = Engine.get_process_frames()
		if not all:
			return
	remove_meta("knife_due")
	set_meta("panel_hold", true)   # (the overview filled the frame after)
	_changed("Knife", kd["before"])
	remove_meta("panel_hold")
	# (the faces either side of the cut laid out again by the topology rules - only those, the rest as it was -
	# in the background, its own undo step)
	if KNIFE_RELAYOUT and kd.has("part") and is_instance_valid(kd["part"]) and not (kd["edges"] as Array).is_empty():
		set_meta("remesh_after", kd["part"])
		set_meta("remesh_after_only", kd["edges"])


## Solid `p` (a baked solid) cut along `clicks` ([{pos, eye}] in its own space): its spec made again -
## its mesh with the cut, its edges remapped to it, the cut a new edge. {n: the new edge's vertices} or
## {error}.
func knife_apply_to(p: MeshInstance3D, clicks: Array, redraw := true) -> Dictionary:
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	var spec: Dictionary = p.get_meta("curve_solid", {})
	if str(spec.get("kind", "")) != "edges" or not spec.has("mesh"):
		return {"error": "only a solid made of edges can be cut"}
	var flat: Array = spec["mesh"]["v"]
	var v := PackedVector3Array()
	for i in range(0, flat.size(), 3):
		v.append(Vector3(flat[i], flat[i + 1], flat[i + 2]))
	var t := PackedInt32Array(spec["mesh"]["t"])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = t
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	# (each triangle a face of its own: a flat side with points inside it - a finer solid's - isn't one
	# face with points in it, which the knife can't cut)
	EditMeshK._keep_faces(am, [PackedInt32Array(range(t.size() / 3))])
	var em = EditMeshK.from_mesh(am)
	var tm: TriangleMesh = em.triangle_mesh()
	var tol: float = em.aabb().size.length() * 0.002
	# each click: where it is on the surface (a ray from where it was seen), a node of the cut
	var nodes := []
	for c in clicks:
		var eye: Vector3 = c["eye"]
		var pos: Vector3 = c["pos"]
		var dir := (pos - eye).normalized()
		var hit := tm.intersect_ray(eye, dir)
		if hit.is_empty():
			hit = tm.intersect_ray(pos - dir * tol * 10.0, dir)
		if hit.is_empty():
			return {"error": "a point isn't on the solid"}
		nodes.append([em.knife_node(int(hit["face_index"]), hit["position"], -1, tol), eye])
	# (walked over the surface from each point to the next; where it can't be - a gap between a solid's
	# pieces - the cut ends there and a new one starts: each run its own edge)
	var runs := []
	var path := []
	var segs := PackedInt32Array()
	for i in nodes.size() - 1:
		var a: Dictionary = nodes[i][0]
		var b: Dictionary = nodes[i + 1][0]
		var eye: Vector3 = nodes[i][1]
		var n := ((a["pos"] as Vector3) - eye).cross((b["pos"] as Vector3) - eye)
		if n.length_squared() < 1e-20:
			n = ((b["pos"] as Vector3) - (a["pos"] as Vector3)).cross(Vector3.UP)
		var w: Dictionary = em.knife_walk(a, b, n, (a["pos"] as Vector3) - eye)
		if w.is_empty():
			if not path.is_empty():
				runs.append([path, segs])
			path = []
			segs = PackedInt32Array()
			# (no surface between them - a gap between pieces: the plane through the eye and both points
			# slices what's between them instead, only the side facing the eye kept - each piece crossed
			# its own cut)
			var d0 := ((a["pos"] as Vector3) - eye).normalized()
			var d1 := ((b["pos"] as Vector3) - eye).normalized()
			var m0 := n.cross(d0)
			var m1 := n.cross(d1)
			var sides := [[eye, m0 if m0.dot(d1) > 0.0 else -m0], [eye, m1 if m1.dot(d0) > 0.0 else -m1]]
			var mid_d: float = ((em.aabb() as AABB).get_center() - eye).length()
			for ch in em.knife_slice(eye, n, sides):
				var cn: Array = ch["nodes"]
				if cn.size() < 2:
					continue
				var avg := Vector3.ZERO
				for x in cn:
					avg += x["pos"]
				avg /= cn.size()
				if (avg - eye).length() <= mid_d:
					runs.append([cn, ch["segs"]])
			continue
		var wn: Array = w["nodes"]
		path += wn if path.is_empty() else wn.slice(1)
		segs.append_array(w["segs"])
	if not path.is_empty():
		runs.append([path, segs])
	# (each run's ends: a cut runs from side to side of the faces it crosses - inside a face, let go)
	var chains := []
	var paths := []
	for r in runs:
		var rp: Array = r[0]
		var i0 := 0
		while i0 < rp.size() and not em._border(rp[i0]):
			i0 += 1
		var i1 := rp.size() - 1
		while i1 > i0 and not em._border(rp[i1]):
			i1 -= 1
		if i1 <= i0:
			continue
		var pts := PackedVector3Array()
		for k in range(i0, i1 + 1):
			var q: Vector3 = rp[k]["pos"]
			if pts.is_empty() or pts[pts.size() - 1].distance_to(q) > 1e-7:
				pts.append(q)
		if pts.size() < 2:
			continue
		chains.append({"nodes": rp, "segs": r[1]})
		paths.append(pts)
	if chains.is_empty():
		return {"error": "it can't follow the surface across a face from side to side there" if runs.is_empty() else "the cut doesn't cross a face from side to side"}
	var res: Dictionary = em.knife_apply(chains)
	if not bool(res.get("ok", false)) and chains.size() > 1:
		# (one of the cuts crosses a face it can't split cleanly: the others made without it - each tried
		# on a fresh copy, kept if it cuts)
		var keep := []
		var keep_paths := []
		var why := str(res.get("why", ""))
		for ci2 in chains.size():
			var em2 = EditMeshK.from_mesh(am)
			if bool(em2.knife_apply(keep + [chains[ci2]]).get("ok", false)):
				keep.append(chains[ci2])
				keep_paths.append(paths[ci2])
		if keep.is_empty():
			return {"error": why if why != "" else "the mesh couldn't be cut there"}
		em = EditMeshK.from_mesh(am)
		res = em.knife_apply(keep)
		paths = keep_paths
	if not bool(res.get("ok", false)):
		# (the path runs along the mesh's own edges, point to point: nothing to split - the new edge is
		# made through those points as they are)
		var along := str(res.get("why", "")) == "nothing to cut"
		for ch in chains:
			for x in ch["nodes"]:
				if int(x["k"]) != 0:
					along = false
		if not along:
			return {"error": str(res.get("why", "the mesh couldn't be cut"))}
	var cut: ArrayMesh = em.to_mesh()
	# the cut mesh welded: its points by place, the old ones kept by where they were
	var key_of := {}
	var nv := PackedVector3Array()
	var nt := PackedInt32Array()
	for si in cut.get_surface_count():
		var a2 := cut.surface_get_arrays(si)
		var cv: PackedVector3Array = a2[Mesh.ARRAY_VERTEX]
		var cx2: PackedInt32Array = a2[Mesh.ARRAY_INDEX] if a2[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(cv.size()))
		var remap := PackedInt32Array()
		remap.resize(cv.size())
		for i in cv.size():
			var kq: Vector3i = EN.key(cv[i])
			if not key_of.has(kq):
				key_of[kq] = nv.size()
				nv.append(cv[i])
			remap[i] = key_of[kq]
		for ti in range(0, cx2.size(), 3):
			var x0 := remap[cx2[ti]]
			var x1 := remap[cx2[ti + 1]]
			var x2 := remap[cx2[ti + 2]]
			if x0 != x1 and x1 != x2 and x0 != x2:
				nt.append_array(PackedInt32Array([x0, x1, x2]))
	var old_to_new := {}
	for i in v.size():
		var kq: Vector3i = EN.key(v[i])
		if not key_of.has(kq):
			return {"error": "the cut moved the solid's points"}
		old_to_new[i] = key_of[kq]
	var fv := []
	for e in spec.get("fv", []):
		fv.append([int(old_to_new[int(e[0])]), int(e[1]), float(e[2])])
	# the new edges: a curve through each cut, its vertices the cut's points
	var sp: Dictionary = spec.duplicate(true)
	var c0: Dictionary = sp.get("c0", {})
	var made := []
	var n_pts := 0
	for pts: PackedVector3Array in paths:
		var closed := pts.size() > 3 and pts[0].distance_to(pts[pts.size() - 1]) < tol
		if closed:
			pts.remove_at(pts.size() - 1)
		var c := _fresh(EN.chain_curve(pts, closed, {}).duplicate(true))
		c["name"] = "%s cut %d" % [p.name, (sp.get("ids", []) as Array).size() + 1]
		var ci: int = (sp.get("chains", []) as Array).size()
		var ts: PackedFloat32Array = EN.params(pts, c)
		var seen := {}
		for j in pts.size():
			var kq: Vector3i = EN.key(pts[j])
			if not key_of.has(kq) or seen.has(key_of[kq]):
				continue
			seen[key_of[kq]] = true
			fv.append([int(key_of[kq]), ci, ts[j]])
		(sp["chains"] as Array).append({"id": int(c["id"]), "closed": closed})
		(sp["ids"] as Array).append(int(c["id"]))
		c0[str(int(c["id"]))] = to_json([c])[0]
		made.append(c)
		n_pts += pts.size()
	sp["c0"] = c0
	var flat2 := []
	flat2.resize(nv.size() * 3)
	for i in nv.size():
		flat2[i * 3] = nv[i].x
		flat2[i * 3 + 1] = nv[i].y
		flat2[i * 3 + 2] = nv[i].z
	sp["mesh"] = {"v": flat2, "t": Array(nt)}
	sp["fv"] = fv
	sp.erase("orig")
	sp.erase("res_stack")
	sp.erase("faces")
	_edge_bases().erase(int(spec.get("net", 0)))
	sp["net"] = int(Time.get_ticks_usec() % 2000000000)
	curves.append_array(made)
	p.set_meta("curve_solid", sp)
	p.remove_meta("curve_solid_key")
	p.remove_meta("settled_key")
	p.remove_meta("hit_tm")
	if redraw:
		refresh_solids()
	var new_ci := []
	for k in made.size():
		new_ci.append((sp["chains"] as Array).size() - made.size() + k)
	return {"n": n_pts, "id": int(made[0]["id"]), "edges": made.size(), "chains": new_ci}


## The drag going on called off (a right-click while dragging, as Esc does in a transform): what it moved
## put back as it was when it began - a collection to its place, edges and solids to their state - and no
## undo step made.
func cancel_drag() -> void:
	if _drag.is_empty():
		return
	var d := _drag
	_drag = {}
	ed.view.hint = ""
	if d.has("step"):
		var sp0 = d["step"][0]
		if is_instance_valid(sp0):
			(sp0 as Node).set_meta("curve_solid", d["spec0"])
			update_ghosts()
	elif d.has("coll"):
		var g = d["coll"]
		if is_instance_valid(g):
			(g as Node3D).transform = d["orig"]
	elif d.get("moved", false) and d.has("before"):
		# (only the edges it moved put back, only their solids made again - a drag changes no solid's recipe:
		# setting the whole state back remade all ninety of a character's solids)
		var was: Array = d["before"][0]
		var changed := {}
		for c in was:
			var now_c := curve_by_id(int(c.get("id", -1)))
			if now_c.is_empty() or hash(now_c) != hash(c):
				changed[int(c.get("id", -1))] = true
		curves = was.duplicate(true)
		sel = (d["before"][1] as Array).duplicate()
		for p: MeshInstance3D in ed.parts():
			var sp: Dictionary = p.get_meta("curve_solid", {})
			if sp.is_empty():
				continue
			var hit := false
			for id in spec_ids(sp):
				if changed.has(int(id)):
					hit = true
					break
			if not hit:
				continue
			var cache = _edge_bases().get(int(sp.get("net", 0)))
			if cache is Dictionary:
				_drag_job_drop(cache)   # (a drag frame still being worked out: let go)
			p.remove_meta("curve_solid_key")
		set_meta("panel_hold", true)   # (the overview filled the frame after - not with the solid put back)
		_refresh_panel()
		remove_meta("panel_hold")
	refresh_solids()
	layer.queue_redraw()
	ed.view.request()
	ed._say("Drag cancelled.")
