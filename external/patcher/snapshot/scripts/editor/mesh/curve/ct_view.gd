@abstract
extends "res://scripts/editor/mesh/curve/ct_ops.gd"
## CurveTools 5/6 - what's drawn over the view (Edit mode's cage: its edges as they curve, its vertices, the selection;
## a move's snap marker and guides) and the toolbar's ECurves buttons (ec_actions' "toolbar" place, made when missing,
## enabled as the selection allows).

const CAGE_COL := Color(0.45, 0.85, 1.0, 0.85)
const CAGE_BACK_COL := Color(0.45, 0.85, 1.0, 0.18)
const SEL_FACE_COL := Color(1.0, 0.62, 0.15, 0.28)
const GUIDE_COL := [Color(1.0, 0.35, 0.35, 0.9), Color(0.45, 1.0, 0.45, 0.9), Color(0.45, 0.6, 1.0, 0.9)]


func _draw_layer() -> void:
	if ed == null or ed.view == null or ed.view.cam == null or layer == null:
		return
	var view = ed.view
	if ec_edit:
		for n: MeshInstance3D in edit_nodes():
			_draw_cage(n)
	# (a move's snap: the vertex it landed on, the guides it lined up with)
	var guides: Array = op.get("guides", []) if not op.is_empty() else get_meta("obj_guides", []) if not ed.xf.is_empty() else []
	for g in guides:
		var a: Vector3 = g[0]
		var b: Vector3 = g[1]
		if view.behind(a) or view.behind(b):
			continue
		layer.draw_dashed_line(view.project(a), view.project(b), GUIDE_COL[int(g[2])], 1.5, 6.0)
	var snapped: Vector3 = op.get("snapped", Vector3.INF) if not op.is_empty() else get_meta("obj_snapped", Vector3.INF) if not ed.xf.is_empty() else Vector3.INF
	if snapped != Vector3.INF and not view.behind(snapped):
		var s: Vector2 = view.project(snapped)
		layer.draw_arc(s, 7.0, 0.0, TAU, 20, PICKED_PT_COL, 2.0)
		layer.draw_line(s + Vector2(-10, 0), s + Vector2(10, 0), PICKED_PT_COL, 1.0)
		layer.draw_line(s + Vector2(0, -10), s + Vector2(0, 10), PICKED_PT_COL, 1.0)


## Object `n`'s cage: its edges as they curve (the far side faint), the selected faces filled, the selected edges and
## vertices lit, the vertices (vertex / auto select).
func _draw_cage(n: MeshInstance3D) -> void:
	var view = ed.view
	var o := eco_of(n)
	var wp := world_points(n)
	var facing := _facing(n, wp)
	var f: PackedInt32Array = o["f"]
	var s := sel_of(n)
	var sp := {}
	for i in sel_points(n):
		sp[i] = true
	var front := {}
	for fi in facing:
		for k in ECO.face_edges(o, int(fi)):
			front[k] = true
	var scr := PackedVector2Array()
	scr.resize(wp.size())
	var behind := PackedByteArray()
	behind.resize(wp.size())
	for i in wp.size():
		behind[i] = 1 if view.behind(wp[i]) else 0
		if behind[i] == 0:
			scr[i] = view.project(wp[i])
	for fi in (s["f"] as PackedInt32Array):
		if fi * 4 + 3 >= f.size():
			continue
		var q := PackedVector2Array()
		var ok := true
		for j in 4:
			var pi := f[fi * 4 + j]
			if behind[pi] == 1:
				ok = false
				break
			q.append(scr[pi])
		if ok and Geometry2D.triangulate_polygon(q).size() > 0:
			layer.draw_colored_polygon(q, SEL_FACE_COL)
	var sel_e := {}
	for k in (s["e"] as Array):
		sel_e[k] = true
	var g := n.global_transform
	for k: Vector2i in ECO.edges(o):
		if behind[k.x] == 1 or behind[k.y] == 1:
			continue
		var lit := sel_e.has(k) or (sp.has(k.x) and sp.has(k.y))
		var col := SEL_COL if lit else (CAGE_COL if front.is_empty() or front.has(k) else CAGE_BACK_COL)
		var w := 2.5 if lit else 1.2
		var r: Variant = (o["e"] as Dictionary).get(k)
		if r == null:
			layer.draw_line(scr[k.x], scr[k.y], col, w, true)
		else:
			var pts := edge_world(o, k.x, k.y, g)
			var line := PackedVector2Array()
			for p in pts:
				if view.behind(p):
					line = PackedVector2Array()
					break
				line.append(view.project(p))
			if line.size() >= 2:
				layer.draw_polyline(line, col, w, true)
	var seen := {}
	for fi in facing:
		for j in 4:
			seen[f[int(fi) * 4 + j]] = true
	var show_pts := ec_kind == 0 or ec_kind == 3
	for i in wp.size():
		if behind[i] == 1:
			continue
		if sp.has(i) and (s["p"] as PackedInt32Array).has(i):
			layer.draw_circle(scr[i], 4.0, PICKED_PT_COL)
		elif show_pts and (facing.is_empty() or seen.has(i)):
			layer.draw_circle(scr[i], 2.5, CAGE_COL)


# --- the panel and the toolbar --------------------------------------------------------------------------------------

func _refresh_panel() -> void:
	_sync_bar()
	if _info and is_instance_valid(_info):
		_info.text = _status_text()
	if ed and ed.has_method("update_side_panel"):
		ed.update_side_panel()
	if layer:
		layer.queue_redraw()


## The view's stats lines for ECurve object `n` (its cage, not a mesh's: points, edges, quads - and the triangles its
## meshing made; in Edit mode what's selected of each). Empty: not an ECurve object.
func stats_lines(n: Node) -> PackedStringArray:
	var out := PackedStringArray()
	if not is_eco(n):
		return out
	var o := eco_of(n)
	var pts := (o.get("p", PackedVector3Array()) as PackedVector3Array).size()
	var es := ECO.edges(o).size()
	var fs := ECO.face_count(o)
	var tris := 0
	var m: Mesh = (n as MeshInstance3D).mesh if n is MeshInstance3D else null
	if m is ArrayMesh:
		for si in m.get_surface_count():
			var a: int = (m as ArrayMesh).surface_get_array_index_len(si)
			tris += (a if a > 0 else m.surface_get_array_len(si)) / 3
	if ec_edit and n in edit_nodes():
		var s := sel_of(n)
		out.append("%s  (edit)" % n.name)
		out.append("Points  %d   selected %d" % [pts, sel_points(n).size()])
		out.append("Edges  %d   selected %d" % [es, (s["e"] as Array).size()])
		out.append("Faces  %d   selected %d" % [fs, faces_selected(n).size()])
		out.append("Triangles  %d" % tris)
	else:
		out.append("%s:  %d points, %d faces, %d triangles" % [n.name, pts, fs, tris])
	return out


## What the view's stats show changed (the cage, the meshing, the selection): a signature.
func stats_sig() -> int:
	var n: Variant = ed.get("part") if ed else null
	if not (n is Node) or not is_instance_valid(n) or not is_eco(n):
		return 0
	var m: Mesh = (n as MeshInstance3D).mesh
	return hash([n.get_instance_id(), ec_edit, hash(eco_of(n).get("f")), (eco_of(n).get("p") as PackedVector3Array).size(),
		m.get_rid() if m else RID(), str(sel_of(n))])


func _status_text() -> String:
	if not ec_edit:
		var n := selected_ecos().size()
		var refs: int = ed.selected_parts().size() - n if ed else 0
		if n == 0 and refs == 0:
			return "Object mode: click an ECurve object to select it (Shift: more), Tab edits its vertices, edges and faces."
		return "%d ECurve object%s selected%s - drag to move (right-drag: turn, both buttons: scale), Tab: Edit mode." % [n, "" if n == 1 else "s",
			(" (+%d reference mesh%s: seen and snapped to, not edited)" % [refs, "" if refs == 1 else "es"]) if refs > 0 else ""]
	var pts := 0
	var es := 0
	var fs := 0
	for n in edit_nodes():
		var s := sel_of(n)
		pts += sel_points(n).size()
		es += (s["e"] as Array).size()
		fs += faces_selected(n).size()
	return "Edit mode, %s select: %d vertices, %d edges, %d faces selected. Drag the selection to move it; double-click selected faces to extrude." % [
		EC_KIND_NAMES[ec_kind].to_lower(), pts, es, fs]


## The toolbar's ECurves buttons (ec_actions' "toolbar" place for the mode, made when missing - "ECActions" in the
## editor's toolbar row), each enabled as its rule allows now.
const BAR_GROUP := "res://scripts/editor/morpheas/bar_group.gd"
## The toolbar's tools grouped by kind - [name, title, the registry's ids] - each one drop-down (bar_group.gd).
const TOOL_GROUPS := [
	["add", "Add", ["ec_add_box", "ec_add_sphere", "ec_add_tube", "ec_add_torus", "ec_add_plane"], "add"],
	["extrude", "Extrude and cut", ["ec_extrude", "ec_inset", "ec_loop_cut", "ec_bevel", "ec_subdivide"]],
	["fill", "Fill", ["ec_bridge", "ec_grid_fill"]],
	["merge", "Merge and delete", ["ec_weld", "ec_dissolve_loop", "ec_collapse_ring", "ec_delete"]],
	["edge", "Edge shape", ["ec_edge_straight", "ec_edge_arc", "ec_edge_curve", "ec_edge_auto", "ec_edge_sharp", "ec_edge_seam"]],
	["shape", "Shape and normals", ["ec_flip", "ec_spherize", "ec_flatten", "ec_mirror_apply"]],
]


func _sync_bar() -> void:
	if ed == null:
		return
	var tb: Variant = ed.get("_toolbar")
	if not (tb is Control) or not is_instance_valid(tb):
		return
	var A: GDScript = load(ACTIONS)
	var mode := "edit" if ec_edit else "object"
	var want: Array = A.for_place("toolbar", mode).filter(func(e): return str(e[A.ID]) != "ec_snap")   # (Snap enable: its own toggle beside the gizmo's)
	var sig := mode + "g2" + str(want.map(func(e): return e[A.ID]).hash())
	var old := (tb as Control).get_node_or_null("ECActions")   # (an HBox of them before: one block the bar couldn't wrap)
	if old != null:
		old.get_parent().remove_child(old)
		old.queue_free()
	# The registry's buttons straight in the tools' row (each wraps on its own - the bar's More lists what doesn't fit),
	# first after the generator's tools: the mode's own (Edit mode's tools in Edit mode, adding objects in Object mode).
	if str((tb as Control).get_meta("ec_act_sig", "")) != sig:
		(tb as Control).set_meta("ec_act_sig", sig)
		for c in (tb as Control).get_children():
			if c.has_meta("action") or c.has_meta("ec_grp"):
				(tb as Control).remove_child(c)
				c.queue_free()
		var pt := (tb as Control).get_node_or_null("PreviewTools")
		var at := pt.get_index() + 1 if pt else 0
		for e in want:
			var b: Button = ed._btn(str(e[A.LABEL]), str(e[A.ICON]), Keybinds.keys_text(str(e[A.KEY])) if str(e[A.KEY]) != "" else "", str(e[A.TIP]), _run_action.bind(str(e[A.ID])))
			b.name = "Act_" + str(e[A.ID])
			b.set_meta("action", str(e[A.ID]))
			(tb as Control).add_child(b)
			(tb as Control).move_child(b, at)
			at += 1
		# Related tools one drop-down each (the user's call, 2026-12-10) - bar_group.gd; a kind with one tool stays a button.
		var BG: GDScript = load(BAR_GROUP)
		for gk: Array in TOOL_GROUPS:
			var bs: Array = (gk[2] as Array).map(func(id): return (tb as Control).get_node_or_null("Act_" + str(id))).filter(func(b): return b != null)
			if bs.size() < 2:
				continue
			var g: MenuButton = BG.make(tb, "Grp_" + str(gk[0]), bs, str(gk[1]), false, (bs[0] as Node).get_index())
			g.set_meta("ec_grp", true)
			if gk.size() > 3:
				g.set_meta("grp_icon", str(gk[3]))   # (its own icon, whatever was picked last: Add's)
				BG.refresh(g)
	for c in (tb as Control).get_children():
		var bs: Array = [c] if c is Button and c.has_meta("action") else (load(BAR_GROUP).held(c) if c.has_meta("ec_grp") else [])
		for b in bs:
			var e: Array = A.find(str(b.get_meta("action")))
			var on: bool = not e.is_empty() and bool((e[A.ENABLED] as Callable).call(self))
			if (b as Button).disabled == on:
				(b as Button).disabled = not on
		if c.has_meta("ec_grp"):
			load(BAR_GROUP).refresh(c)


## A toolbar button's action run (looked up by id now: no lambda kept across a hot reload).
func _run_action(id: String) -> void:
	var A: GDScript = load(ACTIONS)
	if not A.run(id, self):
		ed._say("%s: not now - select what it works on first." % str(A.find(id)[A.LABEL]) if not A.find(id).is_empty() else id)
	_refresh_panel()
