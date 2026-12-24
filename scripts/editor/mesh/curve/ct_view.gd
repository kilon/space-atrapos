@abstract
extends "res://scripts/editor/mesh/curve/ct_ops.gd"
## CurveTools 5/6 - what's drawn over the view (Edit mode's cage: its edges as they curve, its vertices, the selection;
## a move's snap marker and guides) and the toolbar's ECurves buttons (ec_actions' "toolbar" place, made when missing,
## enabled as the selection allows).

## ECurve edges an opaque green - apart from the wireframe's light see-through cyan and the vertices' pale green (the
## user, 2026-12-10: "apply the same rule for ecurve edges as well").
const CAGE_COL := Color(0.2, 0.85, 0.5, 1.0)   # (green - the user, 2026-12-10: "a more green color")
## Vertices a paler, brighter green than the edges and the wireframe (the user, 2026-12-10: "slightly different color").
const VERT_COL := Color(0.55, 1.0, 0.6, 1.0)   # (a lighter green than the edges)
const CAGE_BACK_COL := Color(0.2, 0.85, 0.5, 0.18)
const SEL_FACE_COL := Color(1.0, 0.62, 0.15, 0.28)
## Edit mode's display settings (sizes, colours - Settings > Editor, Tools > Properties): CAGE_COL / VERT_COL are only
## their old defaults now.
const CagePrefs := preload("res://scripts/editor/mesh/curve/cage_prefs.gd")
const GUIDE_COL := [Color(1.0, 0.35, 0.35, 0.9), Color(0.45, 1.0, 0.45, 0.9), Color(0.45, 0.6, 1.0, 0.9)]


func _draw_layer() -> void:
	if ed == null or ed.view == null or ed.view.cam == null or layer == null:
		return
	var view = ed.view
	var drawn := {}
	if ec_edit:
		for n: MeshInstance3D in edit_nodes():
			_draw_cage(n)
			drawn[n.get_instance_id()] = true
			for h: Dictionary in (edit_handles(n) if ec_kind == 0 or ec_kind == 3 else []):   # (freestyle handles)
				if view.behind(h["world"]):
					continue
				var hp: Vector2 = view.project(h["world"])
				layer.draw_line(view.project(n.global_transform * (eco_of(n)["p"] as PackedVector3Array)[int(h["v"])]), hp, PICKED_PT_COL, 1.0, true)
				layer.draw_rect(Rect2(hp - Vector2(3.5, 3.5), Vector2(7, 7)), PICKED_PT_COL)
	_occ_prune(drawn)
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
	_draw_knife()


## The knife (ct_input's, K): what the mouse would snap to lit (the vertex, or the whole edge), the points placed joined
## (the cut - a straight line on the screen, as it's made), on to the mouse dashed; each point marked by what it's on (a
## square a vertex, a diamond an edge, a dot a face, a ring a face's middle).
const KNIFE_COL := Color(0.35, 1.0, 0.8)
const KNIFE_HL := Color(1.0, 0.85, 0.25)

func _draw_knife() -> void:
	if not has_meta("knife") or not ec_edit:
		return
	var view = ed.view
	var kn: Dictionary = get_meta("knife")
	var sn: Dictionary = kn.get("snap", {})
	var lit := PackedVector2Array()
	for w: Vector3 in (sn.get("lit", PackedVector3Array()) as PackedVector3Array):
		if not view.behind(w):
			lit.append(view.project(w))
	if lit.size() >= 2:
		layer.draw_polyline(lit, Color(0, 0, 0, 0.6), 7.0, true)
		layer.draw_polyline(lit, KNIFE_HL, 4.0, true)
	elif lit.size() == 1:
		layer.draw_circle(lit[0], 9.0, Color(0, 0, 0, 0.6))
		layer.draw_circle(lit[0], 7.0, KNIFE_HL)
	var n: Variant = kn["node"]
	var pts := PackedVector2Array()
	var kinds: Array = []
	if n != null and is_instance_valid(n):
		var g: Transform3D = (n as Node3D).global_transform
		for c: Dictionary in kn["clicks"]:
			var w: Vector3 = g * (c["pos"] as Vector3)
			if not view.behind(w):
				pts.append(view.project(w))
				kinds.append(str(c["kind"]))
	if pts.size() >= 2:
		layer.draw_polyline(pts, Color(0, 0, 0, 0.6), 5.0, true)
		layer.draw_polyline(pts, KNIFE_COL, 2.5, true)
	var closed: bool = kn.get("closed", false)
	var nxt := Vector2(-1, -1)
	if closed:
		pass   # (closed: the path already runs back to its first point)
	elif not sn.is_empty() and not view.behind(sn["world"]):
		nxt = view.project(sn["world"])
	elif kn.has("mouse"):
		nxt = kn["mouse"]
	if not pts.is_empty() and nxt.x >= 0.0:
		var on_first: bool = pts.size() >= 3 and bool(call("knife_on_first", nxt))
		if on_first:
			nxt = pts[0]
			layer.draw_arc(nxt, 11.0, 0.0, TAU, 24, KNIFE_HL, 2.5)
		layer.draw_dashed_line(pts[pts.size() - 1], nxt, KNIFE_COL, 2.0, 8.0)
		# (the closing segment to come: from the mouse back to the first point)
		if pts.size() >= 2 and not on_first:
			layer.draw_dashed_line(nxt, pts[0], Color(KNIFE_COL, 0.35), 1.5, 8.0)
	if not sn.is_empty() and nxt.x >= 0.0:
		pts.append(nxt)
		kinds.append(str(sn["kind"]))
	for i in pts.size():
		var q := pts[i]
		match kinds[i]:
			"vertex":
				layer.draw_rect(Rect2(q - Vector2(5, 5), Vector2(10, 10)), Color(0, 0, 0, 0.7))
				layer.draw_rect(Rect2(q - Vector2(3.5, 3.5), Vector2(7, 7)), KNIFE_COL)
			"edge", "mid":
				var dia := PackedVector2Array([q + Vector2(0, -6), q + Vector2(6, 0), q + Vector2(0, 6), q + Vector2(-6, 0)])
				layer.draw_colored_polygon(dia, KNIFE_COL)
			"centre":
				layer.draw_arc(q, 7.0, 0.0, TAU, 20, KNIFE_COL, 2.0)
				layer.draw_circle(q, 2.5, KNIFE_COL)
			_:
				layer.draw_circle(q, 4.5, Color(0, 0, 0, 0.7))
				layer.draw_circle(q, 3.0, KNIFE_COL)


## Object `n`'s cage: its edges as they curve (the far side faint), the selected faces filled, the selected edges and
## vertices lit, the vertices (vertex / auto select).
func _draw_cage(n: MeshInstance3D) -> void:
	var view = ed.view
	var o := eco_of(n)
	var wp := world_points(n)
	var occ := occlude_on() or _xray()   # (the cage as lines in the view's world - drawn by the GPU; see-through in the wireframe mode)
	var facing := _facing(n, wp) if not occ else {}   # (then only the picked is drawn here: nothing asks which faces it's on)
	var nat := _shape(n, o)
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
	if nat != null and not (s["f"] as PackedInt32Array).is_empty():
		var t2: PackedVector2Array = nat.fill([_shape_cam()[0], s["f"], 6])
		if not t2.is_empty():
			var idx := PackedInt32Array(range(t2.size()))
			var cols := PackedColorArray()
			cols.resize(t2.size())
			cols.fill(CagePrefs.face_tint())
			RenderingServer.canvas_item_add_triangle_array(layer.get_canvas_item(), idx, t2, cols)
	for fi in (s["f"] as PackedInt32Array if nat == null else PackedInt32Array()):
		if fi >= ECO.all_faces(o):
			continue
		var tint: Color = CagePrefs.face_tint()   # (Settings > Editor)
		for gr: Array in face_grids(o, fi, n.global_transform, 6):   # (the grid over its curved patch: whole from any
			var sg: Array = []                                         # side - its outline folds over itself seen edge-on,
			var ok := true                                             # 2026-12-12; an n-gon: one a sub-quad)
			for row: PackedVector3Array in gr:
				var r2 := PackedVector2Array()
				for w in row:
					if view.behind(w):
						ok = false
						break
					r2.append(view.project(w))
				if not ok:
					break
				sg.append(r2)
			if not ok:
				continue
			var tris := PackedVector2Array()
			for vi in sg.size() - 1:
				for ui in (sg[0] as PackedVector2Array).size() - 1:
					tris.append_array([sg[vi][ui], sg[vi][ui + 1], sg[vi + 1][ui + 1], sg[vi][ui], sg[vi + 1][ui + 1], sg[vi + 1][ui]])
			var idx := PackedInt32Array()
			for q in tris.size():
				idx.append(q)
			var cols := PackedColorArray()
			cols.resize(tris.size())
			cols.fill(tint)
			RenderingServer.canvas_item_add_triangle_array(layer.get_canvas_item(), idx, tris, cols)
	var sel_e := {}
	for k in (s["e"] as Array):
		sel_e[k] = true
	var g := n.global_transform
	if occ:
		_occ_build(n, o, wp, sel_e, sp, g)
	var polys: Dictionary = edge_polys(n, o, wp, g) if not occ or not sel_e.is_empty() or not sp.is_empty() else {}   # (cached)
	var ec: Color = CagePrefs.value("edge_color")
	var ew := float(CagePrefs.value("edge_width"))
	for k: Vector2i in (ECO.edges(o) if not polys.is_empty() else []):
		if behind[k.x] == 1 or behind[k.y] == 1:
			continue
		var lit := sel_e.has(k) or (sp.has(k.x) and sp.has(k.y))
		if occ and not lit:
			continue   # (drawn in the view, hidden behind the geometry - _occ_build)
		var col := SEL_COL if lit else (ec if front.is_empty() or front.has(k) else Color(ec, 0.18))
		var w := maxf(2.5, ew + 1.3) if lit else maxf(1.2, ew)
		var r: Variant = (o["e"] as Dictionary).get(k)
		if r == null:
			layer.draw_line(scr[k.x], scr[k.y], col, w, true)
		else:
			var pts: PackedVector3Array = polys[k]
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
		for q in ECO.ring(o, int(fi)):
			seen[q] = true
	var show_pts := ec_kind == 0 or ec_kind == 3
	for i in wp.size():
		if behind[i] == 1:
			continue
		if sp.has(i) and (s["p"] as PackedInt32Array).has(i):
			layer.draw_circle(scr[i], float(CagePrefs.value("vertex_size")) * 0.8, PICKED_PT_COL)
		elif show_pts and not occ and (facing.is_empty() or seen.has(i)):
			layer.draw_circle(scr[i], float(CagePrefs.value("vertex_size")) * 0.5, CagePrefs.value("vertex_color"))


# --- edges hidden by the geometry (the toolbar's Occlude toggle) ----------------------------------------------------

## Whether Edit mode's cage is hidden behind the geometry (the toolbar's toggle; on unless turned off).
func occlude_on() -> bool:
	return bool(get_meta("occlude_on", true)) and not _xray()   # (the viewport's wireframe mode: see-through)


func set_occlude(on: bool) -> void:
	set_meta("occlude_on", on)
	var b: Variant = ed.get_meta("occ_btn") if ed and ed.has_meta("occ_btn") else null
	if b is Button and is_instance_valid(b):
		(b as Button).set_pressed_no_signal(on)
	if not on:
		_occ_prune({})
	if ed:
		ed._say("Edges %s." % ("hidden behind the geometry" if on else "drawn over everything (see-through)"))
		if ed.view:
			ed.view.request()
	if layer:
		layer.queue_redraw()


## The overlays' parent in the view's world (made when missing).
func _occ_root() -> Node3D:
	if ed == null or ed.view == null or ed.view.get("sv") == null:
		return null
	var sv: Node = ed.view.sv
	var r := sv.get_node_or_null("CageOcc") as Node3D
	if r == null:
		r = Node3D.new()
		r.name = "CageOcc"
		sv.add_child(r)
	return r


## Object `n`'s plain edges (as they curve) and vertices as lines and points in the view's world, depth-tested - made
## again only when the cage, its place or the selection changed.
func _occ_build(n: MeshInstance3D, o: Dictionary, wp: PackedVector3Array, sel_e: Dictionary, sp: Dictionary, g: Transform3D) -> void:
	var root := _occ_root()
	if root == null:
		return
	var nm := "o%d" % n.get_instance_id()
	var show_pts := ec_kind == 0 or ec_kind == 3
	var cam: Vector3 = ed.view.cam.global_position
	var xr := _xray()   # (the viewport's wireframe mode: the far side too, drawn through everything)
	var key := hash([wp, g, sel_e.keys(), sp.keys(), show_pts, (o["e"] as Dictionary).size(), 6, cam.snapped(Vector3.ONE * 0.01), CagePrefs.version(), xr])
	var ecol: Color = CagePrefs.value("edge_color")
	var ew := float(CagePrefs.value("edge_width"))
	# (wider than a pixel: each segment a strip facing the camera, as wide on screen as asked - GPU lines are 1 px)
	var strip := ew > 1.01
	var px_world := 2.0 * tan(deg_to_rad(ed.view.cam.fov * 0.5)) / maxf(1.0, float(ed.view.sv.size.y)) if strip else 0.0
	var mi := root.get_node_or_null(nm) as MeshInstance3D
	if mi and int(mi.get_meta("key", 0)) == key:
		mi.visible = n.is_visible_in_tree()
		return
	# (the view turning: only the camera changed - the lines kept as built (their width / far side a hair off for a
	# moment), made again at most every 250 ms and once it stops; rebuilding them each frame was ~20 ms a frame)
	var cage_key := hash([wp, g, sel_e.keys(), sp.keys(), show_pts, (o["e"] as Dictionary).size(), CagePrefs.version(), xr])
	if mi and int(mi.get_meta("cage_key", 0)) == cage_key and Time.get_ticks_msec() - int(mi.get_meta("built", 0)) < 250:
		mi.visible = n.is_visible_in_tree()
		if not mi.has_meta("settle"):
			mi.set_meta("settle", true)
			var lay := layer
			get_tree().create_timer(0.3).timeout.connect(func():
				if is_instance_valid(mi):
					mi.remove_meta("settle")
				if is_instance_valid(lay):
					lay.queue_redraw())
		return
	if mi == null:
		mi = MeshInstance3D.new()
		mi.name = nm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	var got := _occ_lines(n, o, wp, sel_e, sp, g, cam, xr, strip, ew, px_world, show_pts)
	var lines: PackedVector3Array = got[0]
	var ln: PackedVector3Array = got[1]
	var lc := PackedColorArray()
	lc.resize(lines.size())
	lc.fill(ecol)
	var am := ArrayMesh.new()
	if not lines.is_empty():
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = lines
		a[Mesh.ARRAY_NORMAL] = ln
		a[Mesh.ARRAY_COLOR] = lc
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES if strip else Mesh.PRIMITIVE_LINES, a)
		var lm := _occ_mat(false, xr)
		am.surface_set_material(am.get_surface_count() - 1, lm)
	if show_pts:
		var pts: PackedVector3Array = got[2]
		var pn: PackedVector3Array = got[3]
		var pc := PackedColorArray()
		pc.resize(pts.size())
		pc.fill(CagePrefs.value("vertex_color"))
		if not pts.is_empty():
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = pts
			a[Mesh.ARRAY_NORMAL] = pn
			a[Mesh.ARRAY_COLOR] = pc
			am.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, a)
			var pm := _occ_mat(true, xr)
			am.surface_set_material(am.get_surface_count() - 1, pm)
	mi.mesh = am
	mi.set_meta("key", key)
	mi.set_meta("cage_key", cage_key)
	mi.set_meta("built", Time.get_ticks_msec())
	mi.visible = n.is_visible_in_tree()
	if ed.view:
		ed.view.request()


## What _occ_build draws, worked out: [the lines (`strip`: strips facing the camera at `cam`), their normals, the points, their
## normals] - by the native library when it's there (AtrShape's lines, step for step).
func _occ_lines(n: MeshInstance3D, o: Dictionary, wp: PackedVector3Array, sel_e: Dictionary, sp: Dictionary, g: Transform3D, cam: Vector3,
		xr: bool, strip: bool, ew: float, px_world: float, show_pts: bool) -> Array:
	var nat := _shape(n, o)
	if nat != null:
		var picked := PackedInt32Array()
		for k: Vector2i in sel_e:
			picked.append(k.x)
			picked.append(k.y)
		var on := PackedByteArray()
		on.resize(wp.size())
		for i in sp:
			if int(i) < wp.size():
				on[int(i)] = 1
		return nat.lines([cam, xr, picked, on, strip, ew, px_world, show_pts])
	# each point's normal (its quads' normals summed) and the lift off the surface: a hair of the object's size
	var nrm := PackedVector3Array()
	nrm.resize(wp.size())
	# (a point or an edge is on the far side only when every face it's on faces away - not by its faces' normals
	# summed: at a fold a big face turned away outweighed two small ones facing you, and a point in plain sight went
	# undrawn till picked; what's covered is the depth test's)
	var pfront := PackedByteArray()
	pfront.resize(wp.size())
	var efront := {}
	for c: PackedInt32Array in ECO.rings(o):   # (quads, then the knife's triangles and n-gons: Newell's normal)
		var fn := Vector3.ZERO
		var mid := Vector3.ZERO
		for j in c.size():
			var a := wp[c[j]]
			var b := wp[c[(j + 1) % c.size()]]
			fn += Vector3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
			mid += a
		mid /= maxf(1.0, c.size())
		var faces_me := fn.dot(cam - mid) >= -0.02 * fn.length() * (cam - mid).length()
		for j in c.size():
			nrm[c[j]] += fn
			if faces_me:
				pfront[c[j]] = 1
				efront[ECO.ekey(c[j], c[(j + 1) % c.size()])] = true
	var box := AABB(wp[0] if not wp.is_empty() else Vector3.ZERO, Vector3.ZERO)
	for i in wp.size():
		nrm[i] = nrm[i].normalized()
		box = box.expand(wp[i])
	var lift := clampf(box.get_longest_axis_size() * 0.0003, 0.0003, 0.003)   # (a hair: on the surface to the eye, over it to the depth test)
	var lines := PackedVector3Array()
	var ln := PackedVector3Array()
	var polys := edge_polys(n, o, wp, g)
	for k: Vector2i in ECO.edges(o):
		if sel_e.has(k) or (sp.has(k.x) and sp.has(k.y)):
			continue
		var line: PackedVector3Array = polys[k]
		var na := nrm[k.x]
		var nb := nrm[k.y]
		var mid := (wp[k.x] + wp[k.y]) * 0.5
		if not xr and not efront.has(k) and (na + nb).normalized().dot((cam - mid).normalized()) < -0.02:
			continue   # (every face it's on faces away: the far side, hidden even where nothing covers it)
		var last := maxi(1, line.size() - 1)
		for i in line.size() - 1:
			var n0 := na.lerp(nb, float(i) / last).normalized()
			var n1 := na.lerp(nb, float(i + 1) / last).normalized()
			var p0 := line[i] + n0 * lift
			var p1 := line[i + 1] + n1 * lift
			if strip:
				var d := p1 - p0
				var s0 := d.cross(cam - p0).normalized() * (ew * 0.5 * px_world * cam.distance_to(p0))
				var s1 := d.cross(cam - p1).normalized() * (ew * 0.5 * px_world * cam.distance_to(p1))
				for q in [p0 - s0, p0 + s0, p1 + s1, p0 - s0, p1 + s1, p1 - s1]:
					lines.append(q)
					ln.append(n0)
				continue
			lines.append(p0)
			lines.append(p1)
			ln.append(n0)
			ln.append(n1)
	var pts := PackedVector3Array()
	var pn := PackedVector3Array()
	for i in (wp.size() if show_pts else 0):
		if not sp.has(i) and (xr or pfront[i] == 1 or nrm[i].dot((cam - wp[i]).normalized()) >= -0.02):
			pts.append(wp[i] + nrm[i] * lift)
			pn.append(nrm[i])
	return [lines, ln, pts, pn]


## The overlay's material: unshaded, its vertex colours, depth-tested (a points' one: the Vertex size setting).
static func _occ_mat(points: bool, xray := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.no_depth_test = xray   # (the wireframe mode's: seen through)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true   # (the colours as picked - else read as linear: the saturated green came out pastel)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	# (drawn after the wireframe - its rows lie on every ECurve edge and its see-through cyan washed the edges out)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.render_priority = 10
	if points:
		m.use_point_size = true
		m.point_size = float(CagePrefs.value("vertex_size"))   # (Settings > Editor; 8.5 px by default - the user, 2026-12-10)
	return m


## Overlays of objects not drawn now (out of Edit mode, deselected, freed) taken away.
func _occ_prune(keep: Dictionary) -> void:
	var root := _occ_root() if ed and ed.view else null
	if root == null:
		return
	var off := not occlude_on() and not _xray()
	for c in root.get_children():
		if off or not keep.has(int(str(c.name).trim_prefix("o"))):
			root.remove_child(c)
			c.queue_free()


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
	var fs := ECO.all_faces(o)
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
	if n == null or not is_instance_valid(n) or not (n is Node) or not is_eco(n):
		return 0   # (validity first: `is` on a freed object is an error - a part freed under the selection, e.g. by a rebuild)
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
	["extrude", "Extrude and cut", ["ec_extrude", "ec_inset", "ec_loop_cut", "ec_knife", "ec_bevel", "ec_subdivide"]],
	["fill", "Fill", ["ec_bridge", "ec_grid_fill"]],
	["merge", "Merge, separate, join and delete", ["ec_weld", "ec_dissolve_loop", "ec_collapse_ring", "ec_separate", "ec_join", "ec_delete"]],
	["edge", "Edge shape", ["ec_edge_straight", "ec_edge_arc", "ec_edge_curve", "ec_edge_seam"]],
	["vertex", "Smooth, sharp or Freestyle", ["ec_vertex_smooth", "ec_vertex_sharp", "ec_vertex_free"]],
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
	if bool(Engine.get_meta("bar_no_menu_twins", true)):
		want = []   # (every one of them is in the right-click menu - the user, 2026-12-10: "anything that appears in right
		# click menu does not need to be also in top toolbar")
	var sig := mode + "g3" + str(want.map(func(e): return e[A.ID]).hash())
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
	if bool(Engine.get_meta("bar_no_menu_twins", true)):   # (the editor's own buttons the menu has: off the bar)
		var M: GDScript = load("res://scripts/editor/mesh/ec_menu.gd")
		var titles: Dictionary = M.twin_titles(ed)
		for c in (tb as Control).get_children():
			if c is BaseButton and not c.has_meta("action"):
				var tip := str(c.get_meta("tip", (c as Control).tooltip_text)).get_slice("\n", 0).get_slice("      [", 0).strip_edges()
				if M.is_twin(tip, titles):
					(c as CanvasItem).visible = false
					c.set_meta("menu_twin", true)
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
