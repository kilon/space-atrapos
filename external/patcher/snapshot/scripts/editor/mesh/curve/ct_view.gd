@abstract
extends "res://scripts/editor/mesh/curve/ct_mesh_ops.gd"
## CurveTools 9/11 - what's seen: the ghosts (solids inside recipes, seen through) and the drawing over the view.
## CurveTools is one class in a chain of files, each extending the one before (scripts/editor/mesh/curve/):
## ct_base < ct_solids < ct_ecurve < ct_bake < ct_pick < ct_input < ct_ops < ct_mesh_ops < ct_view < ct_panel
## < curve_tools.gd - the class the editor makes and calls. A function may call any in its own file or below;
## one defined higher up but called lower down is declared @abstract at the end of ct_base.

# --- ghosts: the solids inside recipes, seen through -----------------------------------------------

## Ghosts on (the Ghosts box; kept as a meta - hot reload safe).
func ghosts_on() -> bool:
	return bool(get_meta("ghosts_on", true))


func _set_ghosts(on: bool) -> void:
	set_meta("ghosts_on", on)
	update_ghosts()


## What the ghosts show, as a number (made again when it changes).
func ghost_sig() -> int:
	var sig := hash(ghosts_on())
	for c in curves:
		if c.get("hidden", false):
			sig = hash([sig, c.get("id")])
	if ed == null or ed.model == null:
		return sig
	for p: MeshInstance3D in ed.parts():
		if p.has_meta("curve_solid"):
			sig = hash([sig, p.get_instance_id(), str(p.get_meta("curve_solid_key", "")), p.global_transform, p.is_visible_in_tree()])
	return sig


## Every solid used inside a recipe (a cut, joined or common one) shown where it is, see-through: red
## for a cut, green joined, blue common - drawn through the solid, never saved (in the view's world,
## not the model).
func update_ghosts() -> void:
	for n in get_meta("ghost_nodes", []):
		if is_instance_valid(n):
			n.queue_free()
	var nodes := []
	if ghosts_on() and ed and ed.model:
		for p: MeshInstance3D in ed.parts():
			var spec: Dictionary = p.get_meta("curve_solid", {})
			if not spec.is_empty() and p.is_visible_in_tree():
				_ghost_walk(spec, p.global_transform, nodes, p, [])
	set_meta("ghost_nodes", nodes)
	if ed and ed.view:
		ed.view.request()


func _ghost_walk(spec: Dictionary, xf: Transform3D, nodes: Array, part: MeshInstance3D = null, path := []) -> void:
	if str(spec.get("kind", "")) == "baked":
		return   # (a baked solid is one solid: its curves shape it - no tools, no ghosts)
	if str(spec.get("kind", "")) != "bool":
		# (a step's curves with the Cut role: each one made as the step would make it alone - a red ghost)
		var roles: Dictionary = spec.get("roles", {}) if spec.get("roles") is Dictionary else {}
		for id in roles:
			if str(roles[id]) == "cut" and not _all_hidden([id]):
				var one := spec.duplicate(true)
				one.erase("roles")
				one.erase("per")
				one["ids"] = [int(id)]
				var per: Dictionary = spec.get("per", {}) if spec.get("per") is Dictionary else {}
				if per.has(str(id)):
					one["value"] = float(per[str(id)].get("value", one.get("value", 0.0)))
					one["both"] = bool(per[str(id)].get("both", one.get("both", false)))
				_ghost_add(solid_of(one), xf, "difference", nodes)
		return
	_ghost_walk(spec.get("a", {}), xf, nodes, part, path + ["a"])
	var bx := xf * xf_of(spec.get("b_xf", []))
	var b: Dictionary = spec.get("b", {})
	if not bool(b.get("ghost_hidden", false)) and not _all_hidden(spec_ids(b)):
		var picked_step := false
		if part != null and has_meta("step_pick"):
			var spk: Array = get_meta("step_pick")
			picked_step = spk.size() == 2 and spk[0] == part and spk[1] == path + ["b"]
		_ghost_add(solid_of(b), bx, str(spec.get("op", "difference")) + ("_picked" if picked_step else ""), nodes)
		if not nodes.is_empty() and part != null:
			(nodes.back() as Node).set_meta("step", [part, path + ["b"]])   # (clicked in the view: this step picked)
	_ghost_walk(spec.get("b", {}), bx, nodes, part, path + ["b"])


## The tool step whose ghost is under `at` (the nearest, when several): {part, step, world} ({} - none).
func _ghost_hit(at: Vector2) -> Dictionary:
	if ed == null or ed.view == null or not ghosts_on():
		return {}
	var o: Vector3 = ed.view.cam.project_ray_origin(at)
	var dir: Vector3 = ed.view.cam.project_ray_normal(at)
	var best := INF
	var got := {}
	for g in get_meta("ghost_nodes", []):
		if not is_instance_valid(g) or not (g as Node).has_meta("step"):
			continue
		var st: Array = (g as Node).get_meta("step")
		if not is_instance_valid(st[0]) or locked(st[0]):
			continue
		var d := _ray_mesh(g, o, dir)
		if d < best:
			best = d
			got = {"part": st[0], "step": st[1], "world": o + dir * d}
	return got   # (ghosts are drawn over everything: one seen under the mouse is the one clicked, a solid in front or not)


## How far along the ray (world space) mesh instance `mi` is first hit (INF: missed) - its triangles kept per mesh.
func _ray_mesh(mi: MeshInstance3D, o: Vector3, dir: Vector3) -> float:
	if mi.mesh == null:
		return INF
	var tmc: Array = mi.get_meta("hit_tm", [])
	if tmc.is_empty() or tmc[0] != mi.mesh:
		tmc = [mi.mesh, mi.mesh.generate_triangle_mesh()]
		mi.set_meta("hit_tm", tmc)
	if tmc[1] == null:
		return INF
	var inv := mi.global_transform.affine_inverse()
	var r: Dictionary = (tmc[1] as TriangleMesh).intersect_ray(inv * o, (inv.basis * dir).normalized())
	if r.is_empty():
		return INF
	return o.distance_to(mi.global_transform * (r["position"] as Vector3))


## Tool step `step` (a path in solid `p`'s recipe) picked: its solid selected, the step's edges picked - as
## its row in the overview does.
func pick_step(p: MeshInstance3D, step: Array) -> void:
	set_meta("patch", {})
	set_meta("solid", 0)
	set_meta("group_pick", 0)
	set_meta("points", [])
	if ed.part != p:
		ed.select_part(p)
	var cidx := []
	for id in spec_ids(node_at(p.get_meta("curve_solid", {}), step)):
		var ci := _curve_index(int(id))
		if ci >= 0:
			cidx.append(ci)
	sel = cidx
	set_meta("step_pick", [p, step])
	update_ghosts()
	_refresh_panel()
	layer.queue_redraw()
	ed.view.request()
	var node := node_at(p.get_meta("curve_solid", {}), step.slice(0, -1))
	ed._say("%s's %s step picked - drag it to move the %s whole (its edges reshape it)." % [p.name, {"union": "join", "difference": "cut", "intersection": "common"}.get(str(node.get("op", "")), "tool"),
		{"union": "join", "difference": "cut", "intersection": "common part"}.get(str(node.get("op", "")), "tool")])


## (dragging a tool step) The step moved whole - its placement in the recipe, not its edges: a revolved
## cut keeps its shape and goes where it's dragged; along the axis nearest the drag, as any drag.
func _step_to(at: Vector2, stepped: bool) -> void:
	var p = _drag["step"][0]
	if not is_instance_valid(p):
		return
	var d := _drag_delta(at, stepped)
	if d == Vector3.INF:
		return
	_drag["moved"] = true
	var rel: Transform3D = _mx().affine_inverse() * (p as Node3D).global_transform
	var dl: Vector3 = rel.basis.inverse() * d
	var step: Array = _drag["step"][1]
	var parent := step.slice(0, -1)
	var spec: Dictionary = (_drag["spec0"] as Dictionary).duplicate(true)
	var node := node_at(spec, parent).duplicate(true)
	node["b_xf"] = xf_arr(Transform3D(Basis.IDENTITY, dl) * (_drag["xf0"] as Transform3D))
	(p as Node).set_meta("curve_solid", with_node(spec, parent, node))
	refresh_solids()
	update_ghosts()
	layer.queue_redraw()


## A tool step's word: cut, join or common part.
func _step_word(p: MeshInstance3D, step: Array) -> String:
	var node := node_at(p.get_meta("curve_solid", {}), step.slice(0, -1))
	return {"union": "join", "difference": "cut", "intersection": "common part"}.get(str(node.get("op", "")), "tool step")


## Every one of these curves hidden in the overview (a ghost made only of hidden curves isn't shown).
func _all_hidden(ids: Array) -> bool:
	if ids.is_empty():
		return false
	for id in ids:
		var c := curve_by_id(int(id))
		if c.is_empty() or not c.get("hidden", false):
			return false
	return true


func _ghost_add(m: Mesh, xf: Transform3D, op: String, nodes: Array) -> void:
	if m == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = "Ghost"
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = _ghost_mat(op)
	ed.view.world.add_child(mi)
	mi.global_transform = xf
	nodes.append(mi)


func _ghost_mat(op: String) -> StandardMaterial3D:
	var mats: Dictionary = get_meta("ghost_mats", {})
	if not mats.has(op):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.no_depth_test = true
		m.albedo_color = {"difference": Color(1.0, 0.3, 0.25, 0.16), "union": Color(0.35, 1.0, 0.45, 0.16), "intersection": Color(0.4, 0.65, 1.0, 0.16)}.get(op, Color(1, 1, 1, 0.16))
		if op.ends_with("_picked"):
			m.albedo_color = Color(PICKED_PT_COL, 0.38)   # (the picked step: in the picked colour, stronger)
		mats[op] = m
		set_meta("ghost_mats", mats)
	return mats[op]


func _set_segs(v: float) -> void:
	segs = int(v)


## [icon, name, keys, help, callable, enabled (for the menu), needs (Callable -> bool)]
func edit_items() -> Array:
	var any := func(): return not sel.is_empty()
	var two := func(): return sel.size() >= 2
	return [
		["m_move", "Move edges", "G", "Moves the picked edges in 3D with the mouse (over the plane facing you; X / Y / Z: along an\naxis; a typed number: that far). Snapped to the grid (Ctrl: free). Their solids follow.", func(): begin_xf("move"), any.call(), any],
		["m_rotate", "Turn edges", "R", "Turns the picked edges about their middle (the line of sight; X / Y / Z: an axis) - by 15°\n(Ctrl: free), or type the degrees.", func(): begin_xf("turn"), any.call(), any],
		["m_scale", "Scale edges", "S", "Scales the picked edges about their middle (X / Y / Z: along one axis), or type the factor.", func(): begin_xf("scale"), any.call(), any],
		["delete", "Delete edges", "X / Delete", "Removes the selected edges.", delete_selected, any.call(), any],
		["duplicate", "Duplicate edges", "Shift+D", "Copies of the selected edges, beside them.", duplicate_selected, any.call(), any],
		["m_mirror_x", "Mirror edges", "", "Copies of the selected edges mirrored across the model's X (left-right).", func(): mirror_selected(0), any.call(), any],
		["m_cv_radial", "Radial array", "", "Six copies of the selected edges round the model's Y axis (the originals among them).", func(): radial_array(6), any.call(), any],
		["m_cv_offset", "Offset edge", "", "A copy of the edge moved out (or in) by a distance in its plane: the mouse sets it, or type it.", begin_offset, any.call(), any],
		["m_cv_fillet", "Fillet corners", "", "Rounds the corners of the selected lines, rectangles and polygons: the mouse sets the radius,\nor type it (0: sharp again). Kept with the edge - change it any time.", begin_fillet_corners, any.call(), any],
		["m_cv_merge", "Merge edges", "Ctrl+J", "The picked edges joined wherever their ends meet - a vertex they share, or ends within the\nmerge distance (the panel): the two running on straightest through each vertex made one\n(an edge meeting itself: closed). Baked solids' edges too - their meshes as they are.", merge_curves_selected, two.call() or picked_solid() != null, two],
		["m_cv_join", "Join edges", "", "The two selected open edges made one, at their nearest ends.", join_selected, two.call(), two],
		["m_cv_bridge", "Bridge edge", "", "A smooth edge between the nearest ends of the two selected edges, leaving each along\nits own direction (its two handles drag).", bridge_selected, two.call(), two],
		["m_cv_reverse", "Reverse edge", "", "The selected edges run the other way (a loft or sweep follows their direction).", reverse_selected, any.call(), any],
		["m_union", "Union edges", "", "The picked closed edges (on one plane) made one outline. Edges round a gap leave it as a hole.", func(): curve_boolean("union"), two.call(), two],
		["m_difference", "Subtract edges", "", "The first picked closed edge minus the others (on its plane): what's inside it becomes holes.\nExtrude the results together: a solid with its holes, still following its edges.", func(): curve_boolean("subtract"), two.call(), two],
		["m_cv_spline", "Simplify edge", "", "The picked closed edges with more vertices than they need (a dense outline) made lean: corners\nand straight sides kept, a vertex every ~40° along the bends. Solids made from them follow.", simplify_selected, any.call(), any],
		["m_intersect", "Intersect edges", "", "Only what the picked closed edges all share (on one plane).", func(): curve_boolean("intersect"), two.call(), two],
		["m_cv_close", "Close / open", "", "Closes the selected lines and splines into loops, or opens them.", toggle_closed, any.call(), any],
	]


func solid_items() -> Array:
	var any := func(): return not sel.is_empty()
	var two := func(): return sel.size() >= 2
	return [
		["m_cv_extrude", "Extrude", "E", "The selected edges pushed out along their plane's normal: closed ones become solids, open\nones walls. The mouse sets how far (snapped to the grid; Ctrl: free) - or type it.", begin_extrude, any.call(), any],
		["m_cv_revolve", "Revolve", "", "The profile turned round an axis: a two-vertex line selected with it, else the model's Y axis.\nThe mouse sets the angle (or type it): 360° makes a closed solid.", begin_revolve, any.call(), any],
		["m_cv_loft", "Loft", "", "A skin through the selected edges, in the order you picked them (closed ones: capped) - made of edges:\nthey're its own after, move them and its faces follow; the knife cuts it.", func(): make_loft(), two.call(), two],
		["m_cv_sweep", "Sweep", "", "The first selected edge (the profile) carried along the second (the path).", func(): make_part("sweep"), two.call(), two],
		["m_cv_pipe", "Pipe", "", "A round tube along each selected edge: the mouse sets its radius (or type it).", begin_pipe, any.call(), any],
		["m_cv_fill", "Fill", "", "The selected closed edges filled with flat faces.", func(): make_part("fill"), any.call(), any],
	]


func mesh_items() -> Array:
	var edit := func(): return ed.mode == "edit"
	var items := [
		["m_extrude", "Push / pull faces", "E", "The selected faces pulled out (or pushed in) along their normal, walls round them.", func(): ed.extrude(), edit.call(), edit],
	]
	var can_fillet := func(): return ed.mode == "edit" and ed.mesh_ops.has_method("begin_fillet")
	items.append(["m_fillet", "Fillet edges", "Ctrl+B", "The selected edges rounded: the mouse sets the width, the wheel the steps.", func(): ed.mesh_ops.call("begin_fillet"), can_fillet.call(), can_fillet])
	items.append(["m_inset", "Inset faces", "I", "A smaller copy of the selected faces inside them.", func(): ed.mesh_ops.begin_inset(), edit.call(), edit])
	items.append(["m_flatten", "Flatten", "Shift+Alt+F", "The selected vertices pressed onto a plane.", func(): ed.deform.begin_flatten(), edit.call(), edit])
	return items


## The right-click menu's Curve modeling tab: its groups (as the menu takes them).
func menu_groups(at := Vector2(-1e6, -1e6)) -> Array:
	var pts := point_items(at)
	var sketch := []
	for t in ["line", "spline", "circle", "arc", "rect", "polygon"]:
		var d: Array = TOOLS[t]
		sketch.append([d[1], d[0], d[2], d[3], begin.bind(t), true])
	var planes := []
	for p in [["auto", "Auto plane", "The surface under your first click, else the ground."], ["ground", "Ground plane", "X and Z, facing up."],
			["front", "Front plane", "X and Y."], ["side", "Side plane", "Z and Y."], ["view", "View plane", "Square to the view."], ["selection", "Selection's plane", "The selected faces' or edge's."]]:
		planes.append([{"auto": "m_cv_plane", "ground": "m_top", "front": "m_front", "side": "m_side", "view": "m_ortho", "selection": "m_face"}[p[0]], p[1] + (" (on)" if plane_mode == p[0] else ""), "", p[2], set_plane_mode.bind(p[0]), plane_mode != p[0]])
	# (only what fits what's picked: a point under the mouse - what it can be; points picked - their
	# tools; a patch - its tools; curves - what's done to curves; nothing - drawing new ones)
	var xf := []
	for it in edit_items():
		if str(it[0]) in ["m_move", "m_rotate", "m_scale"]:
			xf.append([it[0], it[1].replace("curves", "points" if not picked_points().is_empty() else "patch"), it[2], it[3], it[4], true])
	var out := []
	if not pts.is_empty() and picked_points().is_empty():
		out.append(pts)   # (picked vertices: their own list has the modes - not twice)
	if not picked_points().is_empty():
		out.append(points_items() + [merge_dist_item()])
		out.append(xf)
		out.append(sym_items())
		return out
	if not pts.is_empty():
		var one := pick_handle(at)
		if one.is_empty():
			one = _any_handle(at)
		out.append(points_items().filter(func(it): return str(it[0]) in ["m_cv_pt_separate", "m_cv_pt_extrude", "m_cv_pt_delete"]).map(func(it):
			return [it[0], it[1], it[2], it[3], func(): pick_point(int(one[0]), int(one[1])); (it[4] as Callable).call(), true]))
		return out
	if not picked_patch().is_empty():
		out.append(patch_items() + [knife_item(), _remesh_of(_patch_part())])
		out.append(xf)
		return out
	if picked_solid() != null:
		out.append(xf.map(func(it): return [it[0], str(it[1]).replace("patch", "solid"), it[2], it[3], it[4], true]))
		out.append([merge_dist_item(), ["m_cv_merge", "Merge edges", "Ctrl+J", "The solid's edges joined wherever their ends meet (a shared vertex, or within the merge\ndistance): the straightest pairs made one edge - its mesh as it is.", merge_curves_selected, true]])
		out.append(sym_items() + [knife_item(), _remesh_of(picked_solid()), convert_item(picked_solid())])
		return out
	var p: MeshInstance3D = ed.part
	var bake := [["bake", "Bake solid", "", "The selected solid's tools and edges worked out into new edges on its surfaces: one Baked\nsolid, shaped by them only. Tools not touching it stay live.", _bake_btn, p != null and can_bake(p)]]
	bake.append(join_item())
	bake.append(remesh_item())
	bake.append(merge_dist_item())
	if not sel.is_empty():
		for g in [edit_items(), solid_items()]:
			var grp := []
			for it in g:
				grp.append([it[0], it[1], it[2], it[3], it[4], it[5]])
			out.append(grp)
		out.append(bake)
		return out
	out.append(sketch)
	out.append(prim_items())
	out.append(planes)
	out.append(bake + [knife_item()])
	out.append(sym_items())
	if ed.mode == "edit":
		var grp := []
		for it in mesh_items():
			grp.append([it[0], it[1], it[2], it[3], it[4], it[5]])
		out.append(grp)
	return out


## The menu's Auto join.
func join_item() -> Array:
	return ["m_cv_merge", "Auto join", "", "Solids that meet along an edge (an edge of each in the same place, the same shape, the surface\nstopping there on both sides) made one solid: one of the two edges kept, the meshes welded\nalong it - no gap, quads kept, each part its own material and bone weights still. Only solids\non the same bone join. The selected solids (two or more), else all. Done by itself after a\nconversion and a bake too.", func(): auto_join(), ed.model != null]


## Every tool the right-click menu's Curve modeling page can show, whatever's picked (one group).
func every_menu_item() -> Array:
	var out := []
	for t in TOOLS:
		out.append([TOOLS[t][1], TOOLS[t][0], "", "", Callable(), true])
	for ic in ["m_cv_plane", "m_cv_pt_smooth", "m_cv_pt_sharp", "bake"]:
		out.append([ic, ic, "", "", Callable(), true])
	return out + _all_items() + points_items() + patch_items() + prim_items() + sym_items() + [knife_item(), join_item(), merge_dist_item(), remesh_item()]


const PLANES := [["auto", "Plane: Auto"], ["ground", "Plane: Ground"], ["front", "Plane: Front"], ["side", "Plane: Side"],
	["view", "Plane: View"], ["selection", "Plane: Selection"]]


func _plane_picked(i: int) -> void:
	set_plane_mode(PLANES[i][0])


func set_plane_mode(m: String) -> void:
	plane_mode = m
	plane = {}
	for k in _plane_btns:
		if is_instance_valid(_plane_btns[k]):
			(_plane_btns[k] as Button).set_pressed_no_signal(k == m)
	_refresh_panel()
	_hint()
	if layer:
		layer.queue_redraw()


## The merge distance row (under the curves' line; made the first time it's needed).
func _merge_row() -> Control:
	var r = _panel_btns.get("w_merge_row")
	if r != null and is_instance_valid(r):
		return r
	if _info == null or not is_instance_valid(_info) or _info.get_parent() == null:
		return null
	var row := HBoxContainer.new()
	row.name = "MergeRow"
	row.add_theme_constant_override("separation", 6)
	var l := UI.label("Merge distance", 14, UI.TEXT_DIM)
	l.tooltip_text = EditorIcons.tip("Merge distance", "", "Merge edges joins edges whose ends are this close (metres) - a vertex they share is 0 apart.")
	l.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(l)
	var sp := SpinBox.new()
	sp.min_value = 0.0
	sp.max_value = 1.0
	sp.step = 0.0001
	sp.value = merge_dist()
	sp.custom_minimum_size.x = 80
	sp.tooltip_text = l.tooltip_text
	sp.value_changed.connect(set_merge_dist)
	row.add_child(sp)
	_info.get_parent().add_child(row)
	_info.get_parent().move_child(row, _info.get_index() + 1)
	_panel_btns["w_merge_row"] = row
	return row


## The patch's resolution row (under the curves' line in the panel; made the first time it's needed).
func _patch_row() -> Control:
	var r = _panel_btns.get("w_patch_row")
	if r != null and is_instance_valid(r):
		return r
	if _info == null or not is_instance_valid(_info) or _info.get_parent() == null:
		return null
	var row := HBoxContainer.new()
	row.name = "PatchRow"
	row.add_theme_constant_override("separation", 6)
	var l := UI.label("Face subdivisions", 14, UI.TEXT_DIM)
	l.tooltip_text = EditorIcons.tip("Face subdivisions", "", "How many times the picked face has been subdivided - its quads cut in four (0: as baked),\neach cut a loop running on through the quads beyond, so the surface stays quads. Lower: back\nas it was.")
	l.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_child(l)
	var sp := SpinBox.new()
	sp.min_value = 0
	sp.max_value = 3
	sp.step = 1
	sp.tooltip_text = l.tooltip_text
	sp.value_changed.connect(set_patch_level)
	row.add_child(sp)
	_info.get_parent().add_child(row)
	_info.get_parent().move_child(row, _info.get_index() + 1)
	_panel_btns["w_patch_row"] = row
	return row


func _refresh_panel() -> void:
	if has_meta("panel_hold") or not _drag.is_empty() and (_drag.has("group") or _drag.has("surface") or _drag.has("baked_curve")) and not _drag.has("coll"):
		set_meta("panel_after_drag", true)   # (a drag beginning: the overview filled once it's over - 10 ms off its first frame)
		return
	# (each item's enabled state worked out now, from the items as they are - looked up by name)
	var on := {}
	for it in _all_items():
		on["op_" + str(it[1])] = bool(it[5])
	for k in _panel_btns:
		var e = _panel_btns[k]
		if e is Button:
			(e as Button).set_pressed_no_signal(k == "tool_" + tool)
		elif e is Array and on.has(k) and is_instance_valid(e[0]):
			(e[0] as Button).disabled = not on[k]
	for k in _plane_btns:
		if is_instance_valid(_plane_btns[k]):
			(_plane_btns[k] as Button).set_pressed_no_signal(k == plane_mode)
	var pob = _w("plane")
	if pob:
		(pob as OptionButton).select(maxi(0, PLANES.map(func(q): return q[0]).find(plane_mode)))
	var _solid_box: VBoxContainer = _w("solid_box")
	var _solid_label: Label = _w("solid_label")
	var _solid_value_row: Control = _w("solid_value_row")
	var _solid_value_label: Label = _w("solid_value_label")
	var _solid_value: SpinBox = _w("solid_value")
	var _solid_segs_row: Control = _w("solid_segs_row")
	var _solid_segs: SpinBox = _w("solid_segs")
	if _solid_box:
		var spec := part_spec()
		_solid_box.visible = not spec.is_empty()
		if not spec.is_empty():
			var kind := str(spec.get("kind", ""))
			var cs := curves_of(spec.get("ids", []))
			var ids := spec_ids(spec)
			cs = curves_of(ids)
			_solid_label.text = "%s · %d edge%s · %s" % [
				{"extrude": "Extrusion", "baked": "Baked", "edges": "Baked", "revolve": "Revolve", "pipe": "Pipe", "loft": "Loft", "sweep": "Sweep", "fill": "Fill",
					"bool": "Live " + {"union": "join", "difference": "cut", "intersection": "common"}.get(str(spec.get("op", "")), "boolean")}.get(kind, "Solid"),
				ids.size(), "" if ids.size() == 1 else "s", "follows its edges" if not cs.is_empty() else "edges gone: kept as is"]
			_solid_label.tooltip_text = "Made from its edges: it's made again whenever they (or its settings below) change."
			_solid_label.mouse_filter = Control.MOUSE_FILTER_STOP
			_solid_value_row.visible = kind in ["extrude", "revolve", "pipe"]
			_solid_value_label.text = {"extrude": "Height", "revolve": "Angle", "pipe": "Radius"}.get(kind, "")
			_solid_value.set_block_signals(true)   # (its range changed for this solid: clamping it isn't an edit)
			_solid_value.min_value = {"extrude": -100.0, "revolve": 1.0, "pipe": 0.001}.get(kind, -100.0)
			_solid_value.max_value = {"extrude": 100.0, "revolve": 360.0, "pipe": 10.0}.get(kind, 100.0)
			_solid_value.allow_lesser = kind == "extrude"
			_solid_value.allow_greater = kind != "revolve"
			_solid_value.step = 1.0 if kind == "revolve" else 0.001
			_solid_value.set_value_no_signal(float(spec.get("value", 0.0)))
			_solid_value.set_block_signals(false)
			_solid_segs_row.visible = kind == "revolve"
			var rrow = _w("role_row")
			if rrow:
				(rrow as Control).visible = kind != "bool"   # (a boolean's role: in its recipe below)
				var ob: OptionButton = (rrow as Node).get_child(1)
				ob.select(0)
			var recipe = _w("recipe")
			if recipe:
				# (the recipe tree shows every setting: the single rows aren't needed)
				_solid_value_row.visible = false
				_solid_segs_row.visible = false
				_fill_recipe(recipe, spec)
			var nb = _w("neg")
			var pb = _w("pos")
			if nb:
				(nb as Control).visible = true
			if pb:
				(pb as Control).visible = kind == "bool" and str(spec.get("op", "")) == "difference"
			_solid_segs.set_value_no_signal(int(spec.get("segs", segs)))
	_curve_box_values()
	_fill_tree()
	_merge_row()
	if ed and ed.has_method("update_side_panel"):
		ed.update_side_panel()
	var mr = _panel_btns.get("w_merge_row")
	if mr != null and is_instance_valid(mr):
		(mr as Control).visible = sel.size() >= 2 or picked_solid() != null
	var pr = _patch_row()
	var pa_now := picked_patch()
	if pr:
		(pr as Control).visible = not pa_now.is_empty()
		if not pa_now.is_empty():
			((pr as Node).get_child(1) as SpinBox).set_value_no_signal(patch_level())
	if _info and picked_solid() != null:
		_info.text = "The whole solid picked (G / R / S move, turn, scale it; click its face for a face)."
	elif _info and not pa_now.is_empty():
		_info.text = "A face picked: %d edges (G / R / S move, turn, scale it)." % (pa_now["ids"] as Array).size()
	elif _info and not picked_points().is_empty():
		_info.text = "%d vertex%s picked (Shift+click: more) - the right-click menu: separate, merge, extrude..." % [picked_points().size(), "" if picked_points().size() == 1 else "s"]
	elif _info:
		if curves.is_empty():
			_info.text = "No edges yet - pick a sketch tool."
		elif sel.is_empty():
			_info.text = "%d edges - click one to pick it (Shift: more)." % curves.size()
		else:
			var names := []
			for i in sel:
				names.append(str(curves[i].get("name", "Curve")))
			_info.text = "%d of %d picked: %s" % [sel.size(), curves.size(), ", ".join(names)]


# --- drawing ----------------------------------------------------------------------------------

func _draw_layer() -> void:
	if ed.model == null:
		return
	# the construction plane's grid round the cursor while sketching
	if tool != "":
		var pl := plane if not plane.is_empty() else _hover_plane
		if not pl.is_empty():
			_draw_plane(pl)
	var own := owner_xfs()
	var picked := {}
	var pt_of := {}
	for e in picked_points():
		picked[Vector2i(int(e[0]), int(e[1]))] = true
		pt_of[int(e[0])] = true
	var gone := _solid_curve_ids()
	# (the curves themselves: lines in the 3D view, the solids hiding them - made again only when they change)
	_sync_curve_lines(own, pt_of, gone)
	# (Edit mode, vertex select: every vertex of the edited solids shown - picked or not)
	var verts_of: Dictionary = edit_ids() if ec_edit and ec_kind == 0 else {}
	var occ := (not sel.is_empty() or not verts_of.is_empty()) and _drag.is_empty() and op.is_empty()
	if occ:
		_begin_occ(true)   # (only the picked curves' points are drawn here: they need to know what hides them)
	else:
		set_meta("occlusion", {})   # (while something's dragged: its solid changes every frame - points drawn plain)
	for i in curves.size():
		if curves[i].get("hidden", false) or gone.has(int(curves[i].get("id", -1))):
			continue   # (hidden in the overview - or its solid picked whole: the solid alone shows)
		var on := i in sel or verts_of.has(int(curves[i].get("id", -1)))
		var x := cx(curves[i], own)
		if on:
			var k: PackedVector3Array = baked(curves[i], x)["ctrl"]
			if str(curves[i]["kind"]) == "bezier" and k.size() == 4:
				layer.draw_dashed_line(_screen(k[0]), _screen(k[1]), Color(1, 1, 1, 0.6), 1.2, 4.0)
				layer.draw_dashed_line(_screen(k[3]), _screen(k[2]), Color(1, 1, 1, 0.6), 1.2, 4.0)
			for qj in k.size():
				var q := k[qj]
				var s := _screen(q)
				var a := 0.3 if _hidden(_mx() * q) else 1.0   # (a point behind the solid: faint)
				if picked.has(Vector2i(i, qj)):
					# (picked: bigger, in the picked colour, a ring round it)
					layer.draw_rect(Rect2(s - Vector2(7, 7), Vector2(14, 14)), Color(0, 0, 0, 0.7 * a))
					layer.draw_rect(Rect2(s - Vector2(5.5, 5.5), Vector2(11, 11)), Color(PICKED_PT_COL, a))
					layer.draw_arc(s, 10.0, 0, TAU, 20, Color(PICKED_PT_COL, 0.8 * a), 1.5)
				else:
					layer.draw_rect(Rect2(s - Vector2(5, 5), Vector2(10, 10)), Color(0, 0, 0, 0.6 * a))
					layer.draw_rect(Rect2(s - Vector2(3.5, 3.5), Vector2(7, 7)), Color(1, 1, 1, a))
	if occ:
		_end_occ()
	_sync_pick_overlay()
	_draw_drag()
	_draw_knife()
	if tool != "":
		var d := _draft()
		if not d.is_empty():
			_draw_curve(d, Color(1, 1, 1, 0.9), 1.6)
		for q in placed:
			layer.draw_circle(_screen(q), 4.0, Color.WHITE)
		if cursor != Vector3.INF:
			var s := _screen(cursor)
			var col: Color = {"grid": Color(0.7, 0.7, 0.7), "point": Color(1, 0.85, 0.3), "end": Color(1, 0.5, 0.3), "mid": Color(0.4, 1, 0.5), "centre": Color(0.5, 0.8, 1), "vertex": Color(1, 0.6, 1)}.get(snap_kind, Color.WHITE)
			layer.draw_arc(s, 7.0, 0, TAU, 20, Color(0, 0, 0, 0.6), 3.0)
			layer.draw_arc(s, 7.0, 0, TAU, 20, col, 1.5)
			if not placed.is_empty():
				var a := placed[placed.size() - 1]
				var dist := a.distance_to(cursor)
				var f := layer.get_theme_default_font()
				layer.draw_string(f, s + Vector2(12, -10), "%.3f m" % dist, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(Settings.MIN_FONT, 14), Color(1, 0.92, 0.8))

func _sync_curve_lines(own: Dictionary, pt_of: Dictionary, gone: Dictionary) -> void:
	if ed.model == null or ed.model.get_parent() == null:
		return
	var mi: MeshInstance3D = get_meta("lines_mi") if has_meta("lines_mi") and is_instance_valid(get_meta("lines_mi")) else null
	if mi == null:
		mi = MeshInstance3D.new()
		mi.name = "CurveLines"
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var sh: Shader = load("res://shaders/curve_line.gdshader")
		var rim := ShaderMaterial.new()
		rim.shader = sh
		rim.set_shader_parameter("dark", true)
		rim.set_shader_parameter("extra", 2.0)
		rim.render_priority = 10
		var top := ShaderMaterial.new()
		top.shader = sh
		top.render_priority = 11
		rim.next_pass = top
		mi.material_override = rim   # (its chunks' look; it draws nothing itself)
		mi.extra_cull_margin = 16384.0   # (pushed out on screen: never culled for its box)
		set_meta("lines_mi", mi)
	if mi.get_parent() != ed.model.get_parent():
		if mi.get_parent():
			mi.get_parent().remove_child(mi)
		ed.model.get_parent().add_child(mi)
	if mi.global_transform != _mx():
		mi.global_transform = _mx()
	if _drag.has("coll") and is_instance_valid(_drag["coll"]):
		_coll_lines(mi)   # (a collection dragged: its edges' lines carried along whole - none sampled again)
		return
	# (a drag: only the curves of the solids it changes can differ from last time - the rest's keys taken as
	# they were, nothing else hashed; the whole set hashed every frame was most of 8 ms)
	var ctx := hash([gone.keys(), get_meta("placed_sig", 0), own, curves.size()])   # (the placements themselves: a moved tool step's edges go with it)
	var drag_cis: Dictionary = _drag_line_curves()
	if not drag_cis.is_empty():
		mi.set_meta("last_cis", drag_cis)
	elif mi.has_meta("last_cis"):
		drag_cis = mi.get_meta("last_cis")   # (just let go or called off: only that drag's edges can have changed)
		mi.remove_meta("last_cis")
	var reuse: bool = not drag_cis.is_empty() and int(mi.get_meta("ctx", 0)) == ctx and (mi.get_meta("keys_by_i", PackedInt64Array()) as PackedInt64Array).size() == curves.size()
	if reuse:
		# (the picked ones then and now looked at again too - picked or not, a line's colour changes)
		var cur_sel := {}
		for i in sel:
			cur_sel[int(i)] = true
		var was_sel: Dictionary = mi.get_meta("sel_was", {})
		var was_pt: Dictionary = mi.get_meta("pt_was", {})
		if cur_sel != was_sel or pt_of != was_pt:
			drag_cis = drag_cis.duplicate()
			for d in [cur_sel, was_sel, pt_of, was_pt]:
				for i in d:
					drag_cis[int(i)] = true
	if not reuse:
		var sig := hash([curves, sel, pt_of.keys(), gone.keys(), get_meta("placed_sig", 0), own])
		if int(mi.get_meta("sig", 0)) == sig:
			return   # (nothing changed: turning the view costs one hash)
		mi.set_meta("sig", sig)
	else:
		mi.set_meta("sig", 0)
	var old_keys: PackedInt64Array = mi.get_meta("keys_by_i", PackedInt64Array())
	var keys_by_i := PackedInt64Array()
	keys_by_i.resize(curves.size())
	var clips := edge_clips()
	# (each curve's strip kept by its shape, place and look: a drag samples only the curves it changes)
	var memo: Dictionary = mi.get_meta("memo", {})
	var memo2 := {}
	# (strips not made yet sampled ~6 ms a frame at most - thousands of edges at once, after a conversion,
	# show over a few frames instead of freezing the editor for a third of a second)
	var spent := 0
	var whole := true
	# (the lines in chunks of LINE_CHUNK edges, a mesh each: a chunk is put together again only when one of
	# its strips changed - a drag on a model of thousands of edges remakes one small mesh, not all of them)
	var chunks := []
	var keys := []
	var ready := true
	for i in curves.size():
		if i % LINE_CHUNK == 0 and i > 0:
			chunks.append([keys, ready])
			keys = []
			ready = true
		var c: Dictionary = curves[i]
		if c.get("hidden", false) or gone.has(int(c.get("id", -1))):
			continue
		var ck: int
		if reuse and not drag_cis.has(i) and old_keys[i] != 0 and (memo.has(old_keys[i]) or memo2.has(old_keys[i])):
			ck = old_keys[i]   # (not one the drag changes: as it was)
		else:
			var lit := i in sel and not pt_of.has(i)
			var x := cx(c, own)
			var clip: Dictionary = clips.get(int(c.get("id", -1)), {})
			ck = hash([c, lit, x, clip])
			if not memo.has(ck) and not memo2.has(ck):
				keys.append(ck)
				if spent > 6000:
					whole = false
					ready = false
					continue   # (made next frame - its key not noted, so it's looked at again)
				var t0 := Time.get_ticks_usec()
				memo2[ck] = _line_strip(c, x, clip, SEL_COL if lit else CURVE_COL, 3.0 if lit else 2.2)
				spent += Time.get_ticks_usec() - t0
				keys_by_i[i] = ck
				continue
		keys_by_i[i] = ck
		keys.append(ck)
		if not memo2.has(ck):
			memo2[ck] = memo[ck]
	if not keys.is_empty():
		chunks.append([keys, ready])
	var parts := mi.get_children()
	for k in chunks.size():
		var ck_keys: Array = chunks[k][0]
		if not chunks[k][1]:
			continue   # (strips still to make: its old lines shown meanwhile)
		var cm: MeshInstance3D = parts[k] if k < parts.size() else null
		if cm == null:
			cm = MeshInstance3D.new()
			cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cm.material_override = mi.material_override
			cm.extra_cull_margin = 16384.0
			mi.add_child(cm)
			parts.append(cm)
		var h := hash(ck_keys)
		if int(cm.get_meta("sig", 0)) == h and (cm.mesh != null or ck_keys.is_empty()):
			continue
		cm.set_meta("sig", h)
		cm.transform = Transform3D()   # (carried along by a collection's drag till now: made where it is)
		var pos := PackedVector3Array()
		var oth := PackedFloat32Array()
		var cols := PackedColorArray()
		var uvs := PackedVector2Array()
		for key in ck_keys:
			var strip: Array = memo2[key]
			pos.append_array(strip[0])
			oth.append_array(strip[1])
			cols.append_array(strip[2])
			uvs.append_array(strip[3])
		if pos.is_empty():
			cm.mesh = null
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pos
		arr[Mesh.ARRAY_CUSTOM0] = oth
		arr[Mesh.ARRAY_COLOR] = cols
		arr[Mesh.ARRAY_TEX_UV] = uvs
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		cm.mesh = m
	for k in range(parts.size() - 1, chunks.size() - 1, -1):
		mi.remove_child(parts[k])
		parts[k].queue_free()
	if not whole:
		for k in memo:
			if not memo2.has(k):
				memo2[k] = memo[k]   # (strips made earlier this round kept till it's done)
		mi.set_meta("sig", 0)   # (the rest next frame)
		set_meta("lines_due", true)   # (_process asks for the next frame's drawing - a deferred redraw ran again in the same frame, every pass in one)
	mi.set_meta("memo", memo2)
	mi.set_meta("keys_by_i", keys_by_i)
	mi.set_meta("ctx", ctx)
	var sel_now := {}
	for i in sel:
		sel_now[int(i)] = true
	mi.set_meta("sel_was", sel_now)
	mi.set_meta("pt_was", pt_of.duplicate())
	ed.view.request()


## (a drag) The curves (indices) whose lines it can change - every curve of the solids it changes, and
## the dragged ones; {} when nothing's dragged (every line looked at).
func _drag_line_curves() -> Dictionary:
	if _drag.is_empty() or not _drag.has("solids_only"):
		return {}
	if _drag.has("line_cis"):
		return _drag["line_cis"]
	var out := {}
	for p in _drag["solids_only"]:
		if p == null or not is_instance_valid(p):
			continue
		for id in spec_ids((p as Node).get_meta("curve_solid", {})):
			var j := _curve_index(int(id))
			if j >= 0:
				out[j] = true
	for e in _dragged_points():
		out[int(e[0])] = true
	for e in _drag.get("twins", []):
		out[int(e[0])] = true
	if not _drag.has("group") and not _drag.has("handle"):
		for i in sel:
			out[int(i)] = true
	out[-1] = true   # (never empty: a drag)
	return out


## One curve's strip of line quads (see _sync_curve_lines): [points, other ends + sides, colours, widths,
## triangles (from 0)].
func _line_strip(c: Dictionary, x: Transform3D, clip: Dictionary, col: Color, w: float) -> Array:
	var pos := PackedVector3Array()
	var oth := PackedFloat32Array()
	var cols := PackedColorArray()
	var uvs := PackedVector2Array()
	var s := sample(c)
	if c.get("closed", false) and s.size() > 1:
		s.append(s[0])
	for j in s.size() - 1:
		if not clip.is_empty() and (not _in_clip(s[j], clip) or not _in_clip(s[j + 1], clip)):
			continue
		var a := x * s[j]
		var b := x * s[j + 1]
		if a.distance_squared_to(b) < 1e-14:
			continue
		# (a's two sides, then b's - seen from b the way to a runs backwards: its sides swap; two triangles
		# written out whole - no index buffer, so the strips join by appending, no renumbering)
		for corner in [[a, b, -1.0], [a, b, 1.0], [b, a, -1.0], [a, b, -1.0], [b, a, -1.0], [b, a, 1.0]]:
			pos.append(corner[0])
			var o: Vector3 = corner[1]
			oth.append_array(PackedFloat32Array([o.x, o.y, o.z, corner[2]]))
			cols.append(col)
			uvs.append(Vector2(w, 0))
	return [pos, oth, cols, uvs]


## The picked patch (or the whole picked solid) shaded in the 3D view: a see-through orange skin a hair
## outside its surface, drawn with the scene - hidden wherever the solid itself hides it (no faces from
## behind showing through). Kept beside the model (not one of its parts, never saved), placed where the
## part is; made again only when the patch or the part's mesh changes.
func _sync_pick_overlay() -> void:
	var pa := picked_patch()
	var ps := picked_solid()
	var target: MeshInstance3D = ps if ps != null else (pa["part"] if not pa.is_empty() else null)
	var mi: MeshInstance3D = get_meta("pick_mi") if has_meta("pick_mi") and is_instance_valid(get_meta("pick_mi")) else null
	if target == null or target.mesh == null or ed.model == null or ed.model.get_parent() == null:
		if mi and mi.visible:
			mi.visible = false
			ed.view.request()   # (the view draws on request: shown again without it)
		return
	if mi == null:
		mi = _pick_mi()
	if mi.get_parent() != ed.model.get_parent():
		if mi.get_parent():
			mi.get_parent().remove_child(mi)
		ed.model.get_parent().add_child(mi)
	var moved := mi.global_transform != target.global_transform
	mi.global_transform = target.global_transform
	if moved:
		ed.view.request()
	# (a face's overlay follows the drawn mesh only when it has the face's own triangles - a drag's frame
	# from its recipe's mesh; else it's the recipe's points, made again only when they change)
	var mk := target.mesh.get_instance_id()
	if ps == null and not pa.is_empty():
		var srcm: Array = target.mesh.get_meta("src", [])
		if srcm.size() != 2 or (srcm[1] as PackedInt32Array).size() != (pa["spec"]["mesh"]["t"] as Array).size():
			mk = hash(pa["spec"]["mesh"]["v"])
	var key := [target.get_instance_id(), mk, pa.get("tris", PackedInt32Array()) if ps == null else "all"]
	if mi.get_meta("key", []) != key:
		mi.set_meta("key", key)
		if ps != null:
			mi.mesh = target.mesh   # (the whole solid: its own mesh, shared)
		else:
			mi.mesh = _patch_mesh(target, pa)
	(mi.material_override as StandardMaterial3D).grow_amount = maxf(0.0015, target.mesh.get_aabb().get_longest_axis_size() * 0.002)
	var show := mi.mesh != null
	if mi.visible != show or mi.global_transform != target.global_transform or mi.get_meta("drawn_key", []) != key:
		mi.set_meta("drawn_key", key)
		ed.view.request()   # (the view draws on request)
	mi.visible = show


## The picked face's / solid's overlay (made once - ahead, while nothing's going on: its material made at the
## first pick was 7 ms of that frame).
func _pick_mi() -> MeshInstance3D:
	if has_meta("pick_mi") and is_instance_valid(get_meta("pick_mi")):
		return get_meta("pick_mi")
	var mi := MeshInstance3D.new()
	mi.name = "PickOverlay"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(PICKED_PT_COL, 0.3)
	mat.grow = true
	mat.grow_amount = 0.002
	mi.material_override = mat
	set_meta("pick_mi", mi)
	if ed and ed.model and ed.model.get_parent():
		ed.model.get_parent().add_child(mi)   # (in the scene at once - freed with it)
	return mi


## The patch's triangles as a mesh of their own, where the part shows them now (its drawn mesh when it
## has the same triangles, else the solid's own points).
static func _patch_mesh(p: MeshInstance3D, pa: Dictionary) -> ArrayMesh:
	var tris: PackedInt32Array = pa["tris"]
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var spec: Dictionary = pa["spec"]
	var st: Array = spec["mesh"]["t"]
	var made: Array = p.mesh.get_meta("patch_arrays", []) if p.mesh else []
	if made.size() == 3 and (made[0] as PackedInt32Array) == tris and not (made[1] as PackedVector3Array).is_empty():
		var arr1 := []
		arr1.resize(Mesh.ARRAY_MAX)
		arr1[Mesh.ARRAY_VERTEX] = made[1]
		arr1[Mesh.ARRAY_NORMAL] = made[2]
		var m1 := ArrayMesh.new()
		m1.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr1)
		return m1   # (made on the worker with the drag's frame)
	var src: Array = p.mesh.get_meta("src", []) if p.mesh else []
	if src.size() == 2 and (src[1] as PackedInt32Array).size() == st.size():
		# (a drag's frame: its points as worked out - smooth normals over the patch's own triangles)
		var pv: PackedVector3Array = src[0]
		var tt: PackedInt32Array = src[1]
		var vn := {}
		for ti in tris:
			var a := pv[tt[ti * 3]]
			var fn := (pv[tt[ti * 3 + 2]] - a).cross(pv[tt[ti * 3 + 1]] - a)
			for j in 3:
				var vi := tt[ti * 3 + j]
				vn[vi] = (vn.get(vi, Vector3.ZERO) as Vector3) + fn
		for ti in tris:
			for j in 3:
				var vi := tt[ti * 3 + j]
				verts.append(pv[vi])
				norms.append((vn[vi] as Vector3).normalized())
		if verts.is_empty():
			return null
		var arr0 := []
		arr0.resize(Mesh.ARRAY_MAX)
		arr0[Mesh.ARRAY_VERTEX] = verts
		arr0[Mesh.ARRAY_NORMAL] = norms
		var m0 := ArrayMesh.new()
		m0.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr0)
		return m0
	# (otherwise its own points - the mesh drawn at rest is made of them; not read back from the drawn mesh)
	var dv := PackedVector3Array()
	var dn := PackedVector3Array()
	var di := PackedInt32Array()
	var same := false
	var mv: Array = spec["mesh"]["v"]
	for ti in tris:
		for j in 3:
			var q: Vector3
			var n := Vector3.ZERO
			if same:
				q = dv[di[ti * 3 + j]]
				if not dn.is_empty():
					n = dn[di[ti * 3 + j]]
			else:
				var vi := int(st[ti * 3 + j])
				q = Vector3(mv[vi * 3], mv[vi * 3 + 1], mv[vi * 3 + 2])
			verts.append(q)
			norms.append(n)
		if norms[norms.size() - 1] == Vector3.ZERO:
			var fn := (verts[verts.size() - 1] - verts[verts.size() - 3]).cross(verts[verts.size() - 2] - verts[verts.size() - 3]).normalized()
			for j in 3:
				norms[norms.size() - 1 - j] = fn
	if verts.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


func _draw_curve(c: Dictionary, col: Color, w: float, x := Transform3D(), clip := {}) -> void:
	var s := sample(c)
	if s.size() < 2:
		return
	if c.get("closed", false):
		s.append(s[0])
	var pts := PackedVector2Array()
	var mx := _mx() * x
	# (the solid hides what's behind it: a curve's run behind the surface isn't drawn - where it goes
	# out of sight between two points found closer, so the line ends there)
	var inv := mx.affine_inverse()
	var w3s := PackedVector3Array()
	var off := PackedByteArray()
	for j in s.size():
		var w3 := mx * s[j]
		var gone: bool = ed.view.behind(w3) or (not clip.is_empty() and not _in_clip(s[j], clip))
		var hid: bool = not gone and _hidden(w3)
		if j > 0 and not gone and off[off.size() - 1] != 2 and hid != (off[off.size() - 1] == 1):
			var a: Vector3 = w3s[w3s.size() - 1]
			var b := w3
			for it in 5:
				var m := a.lerp(b, 0.5)
				if _hidden(m) == hid:
					b = m
				else:
					a = m
			w3s.append(a)
			off.append(0 if hid else 1)
			w3s.append(b)
			off.append(1 if hid else 0)
		w3s.append(w3)
		off.append(2 if gone else (1 if hid else 0))
	for j in w3s.size():
		if off[j] != 0:
			if pts.size() >= 2:
				layer.draw_polyline(pts, Color(0, 0, 0, 0.5), w + 2.0, true)
				layer.draw_polyline(pts, col, w, true)
			pts = PackedVector2Array()
			continue
		pts.append(ed.view.project(w3s[j]))
	if pts.size() >= 2:
		layer.draw_polyline(pts, Color(0, 0, 0, 0.5), w + 2.0, true)
		layer.draw_polyline(pts, col, w, true)


## (while drawing or picking: meta "occlusion") what hides the curves behind it - {o: [[world -> part,
## TriangleMesh]...] of the visible parts, quick: the camera moving (one ray a point, the outline
## tolerance left till it stops), cache: point -> hidden, kept while the view and the parts stay}.
func _begin_occ(drawing: bool) -> void:
	var o := _occluders()
	var cam: Transform3D = ed.view.cam.global_transform
	var sig := hash([cam, ed.view.cam.fov, ed.view.cam.projection, ed.view.cam.size, ed.view.sv.size, o.map(func(e): return [e[0], (e[1] as Object).get_instance_id()])])
	var st: Dictionary = get_meta("occlusion", {})
	var quick := false
	if drawing:
		quick = cam != st.get("cam_was", cam)   # (moved since the last drawing)
		if quick:
			layer.queue_redraw.call_deferred()   # (drawn again exactly once it's still)
	var cache: Dictionary = st.get("cache", {}) if int(st.get("sig", 0)) == sig else {}
	set_meta("occlusion", {"o": o, "quick": quick, "cache": cache, "sig": sig, "cam_was": cam})


func _end_occ() -> void:
	var st: Dictionary = get_meta("occlusion", {})
	st["o"] = []
	if st.get("cache", {}).size() > 20000:
		st["cache"] = {}


func _occluders() -> Array:
	var out := []
	for p: MeshInstance3D in ed.parts():
		if not p.is_visible_in_tree() or p.mesh == null or p.has_meta("see_through"):
			continue   # (hidden - or a see-through ghost: nothing behind it hidden)
		var tm := p.mesh.generate_triangle_mesh()   # (the mesh keeps it - built once a mesh)
		if tm:
			out.append([p.global_transform.affine_inverse(), tm])
	return out


## A world point hidden from the camera by a part's surface (one it lies on doesn't hide it).
func _hidden(w3: Vector3) -> bool:
	var st: Dictionary = get_meta("occlusion", {})
	if (st.get("o", []) as Array).is_empty() or ed.view.behind(w3):
		return false
	var cache: Dictionary = st["cache"]
	if cache.has(w3):
		return cache[w3]
	var cam: Camera3D = ed.view.cam
	var sp: Vector2 = ed.view.project(w3)
	if not _blocked(cam.project_ray_origin(sp), w3):
		cache[w3] = false
		return false
	if st.get("quick", false):
		return true
	# (on the outline as seen - a wall edge-on: hidden only if it's still behind 3 px off each way - as
	# wide as the line drawn)
	var depth := -(cam.global_transform.affine_inverse() * w3).z
	var out := true
	for d in [Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3)]:
		var q: Vector2 = sp + d
		if not _blocked(cam.project_ray_origin(q), cam.project_position(q, depth)):
			out = false
			break
	cache[w3] = out
	return out


func _blocked(o: Vector3, w3: Vector3) -> bool:
	var d := w3.distance_to(o)
	if d < 1e-6:
		return false
	var tip := w3 + (o - w3) * (maxf(0.002, d * 0.004) / d)   # (a hair in front of the point)
	for e: Array in get_meta("occlusion", {}).get("o", []):
		var t: Transform3D = e[0]
		if not (e[1] as TriangleMesh).intersect_segment(t * o, t * tip).is_empty():
			return true
	return false


## A baked solid's hole and recess edges, shown only where they're on or in it: curve id -> {u, v,
## polys - the body's cross-section at that edge's height (between the body's bottom and top edges, a
## hair wider)}.
func edge_clips() -> Dictionary:
	var out := {}
	if ed == null or ed.model == null:
		return out
	for p: MeshInstance3D in ed.parts():
		var spec: Dictionary = p.get_meta("curve_solid", {})
		while str(spec.get("kind", "")) == "bool":
			spec = spec.get("a", {})
		if not spec.has("pieces"):
			continue
		var bodies := []   # each body outline: [bottom points, top points, its piece]
		var n := Vector3.UP
		for pc: Dictionary in spec["pieces"]:
			if str(pc.get("role", "add")) != "add" or (pc.get("loops", []) as Array).is_empty():
				continue
			var pair: Array = pc["loops"][0]
			var b := curve_by_id(int(pair[0]))
			var t := curve_by_id(int(pair[1]))
			if b.is_empty() or t.is_empty():
				continue
			n = (b.get("n", Vector3.UP) as Vector3).normalized()
			var sb := sample(b)
			var st := sample(t)
			var m := maxi(sb.size(), st.size())
			bodies.append([_resample_loop(sb, m) if sb.size() != m else sb, _resample_loop(st, m) if st.size() != m else st, pc])
		if bodies.is_empty():
			continue
		var u := _any_perp(n)
		var v := n.cross(u)
		for pc: Dictionary in spec["pieces"]:
			var cut := str(pc.get("role", "add")) == "cut"
			for pair in pc.get("loops", []):
				for id in pair:
					var c := curve_by_id(int(id))
					if c.is_empty():
						continue
					var h := _plane_height(sample(c), n)
					# (a hole's or recess's edge: only where it's in the body - a hair wider; a body's
					# edge: not where it's inside another body piece - a hair narrower)
					var ins := []
					var outs := []
					for bd in bodies:
						if not cut and bd[2] == pc:
							continue
						var f := _section(bd[0], bd[1], h, n, u, v)
						if f.size() >= 3:
							(ins if cut else outs).append_array(Geometry2D.offset_polygon(f, 2e-3 if cut else -2e-3))
					if cut or not outs.is_empty():
						out[int(id)] = {"u": u, "v": v, "polys": ins, "not": outs, "cut": cut}
	return out


## A body's cross-section at height `h` (between its bottom and top edges, point by point) in 2D.
static func _section(sb: PackedVector3Array, st: PackedVector3Array, h: float, n: Vector3, u: Vector3, v: Vector3) -> PackedVector2Array:
	var f := PackedVector2Array()
	for k in sb.size():
		var hb := sb[k].dot(n)
		var ht := st[k].dot(n)
		if h < minf(hb, ht) - 1e-3 or h > maxf(hb, ht) + 1e-3:
			return PackedVector2Array()
		var w := clampf((h - hb) / (ht - hb), 0.0, 1.0) if absf(ht - hb) > 1e-6 else 0.0
		var q := sb[k].lerp(st[k], w)
		f.append(Vector2(q.dot(u), q.dot(v)))
	if Geometry2D.is_polygon_clockwise(f):
		f.reverse()
	return f


static func _in_clip(q: Vector3, clip: Dictionary) -> bool:
	var p2 := Vector2(q.dot(clip["u"]), q.dot(clip["v"]))
	for f: PackedVector2Array in clip.get("not", []):
		if Geometry2D.is_point_in_polygon(p2, f):
			return false
	if not bool(clip.get("cut", false)):
		return true
	for f: PackedVector2Array in clip["polys"]:
		if Geometry2D.is_point_in_polygon(p2, f):
			return true
	return false


func _draw_plane(pl: Dictionary) -> void:
	var o: Vector3 = pl["o"]
	var u: Vector3 = pl["u"]
	var v: Vector3 = pl["v"]
	var c := cursor if cursor != Vector3.INF else o
	var step := grid_step
	while step < 0.02:
		step *= 5.0
	# (about 20 cells each way round the cursor, on the grid)
	var cu := snappedf((c - o).dot(u), step)
	var cv := snappedf((c - o).dot(v), step)
	var n := 10
	for i in range(-n, n + 1):
		var al := 0.22 * (1.0 - absf(i) / (n + 1))
		var a := o + u * (cu + i * step) + v * (cv - n * step)
		var b := o + u * (cu + i * step) + v * (cv + n * step)
		layer.draw_line(_screen(a), _screen(b), Color(0.6, 0.85, 1.0, al), 1.0)
		a = o + v * (cv + i * step) + u * (cu - n * step)
		b = o + v * (cv + i * step) + u * (cu + n * step)
		layer.draw_line(_screen(a), _screen(b), Color(0.6, 0.85, 1.0, al), 1.0)
