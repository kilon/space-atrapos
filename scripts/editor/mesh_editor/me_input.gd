@abstract
extends "res://scripts/editor/mesh_editor/me_edit.gd"
## MeshEditor 5/7 - picking and the view's input: clicks, Auto select, box select, keys, the right-click menu, the panels,
## the gizmo and the selection's outline.
## MeshEditor is one class in a chain of files, each extending the one before (scripts/editor/mesh_editor/):
## me_base < me_model < me_files < me_edit < me_input < me_screen < mesh_editor.gd - the class the scene uses.
## A function may call any in its own file or below; one defined higher up but called lower down is declared
## @abstract at the end of me_base.

# --- picking ---------------------------------------------------------------------

func _pick_part(at: Vector2) -> MeshInstance3D:
	var r := view.ray(at)
	var best: MeshInstance3D = null
	var bd := INF
	for p: MeshInstance3D in parts():
		if not p.is_visible_in_tree() or (curve_tools and curve_tools.locked(p)) or local_out(p):
			continue   # (hidden - by you or a local view - or not selectable: clicks go through it)
		var tm: TriangleMesh = p.mesh.generate_triangle_mesh()
		if tm == null:
			continue
		var inv := p.global_transform.affine_inverse()
		var hit := tm.intersect_ray(inv * (r[0] as Vector3), (inv.basis * (r[1] as Vector3)).normalized())
		if hit.is_empty():
			continue
		var d: float = (p.global_transform * (hit["position"] as Vector3)).distance_to(r[0])
		if d < bd:
			bd = d
			best = p
			_pick_face = int(hit.get("face_index", -1))
	return best


var _pick_face := -1   # (the last _pick_part's triangle, in the part's mesh)


## Part `p` kept out of sight by a local view (Morpheas's: meta "local_keep" - the nodes it shows): clicks go through it.
func local_out(p: Node) -> bool:
	return has_meta("local_keep") and not p in (get_meta("local_keep") as Array)


## What the wheel zooms towards: the model's surface under the mouse, else the point under it at the
## depth of the view's centre.
func _zoom_point(at: Vector2) -> Vector3:
	var r := view.ray(at)
	var best := INF
	var hit_at := Vector3.INF
	for p: MeshInstance3D in parts():
		if not p.is_visible_in_tree() or p.mesh == null or local_out(p):
			continue
		var tm: TriangleMesh = p.mesh.generate_triangle_mesh()
		if tm == null:
			continue
		var inv := p.global_transform.affine_inverse()
		var hit := tm.intersect_ray(inv * (r[0] as Vector3), (inv.basis * (r[1] as Vector3)).normalized())
		if hit.is_empty():
			continue
		var w: Vector3 = p.global_transform * (hit["position"] as Vector3)
		var d := w.distance_to(r[0])
		if d < best:
			best = d
			hit_at = w
	if hit_at != Vector3.INF:
		return hit_at
	return view.on_view_plane(at, view.target)


## The surface of `p`'s mesh that triangle `face` (in surface order) is in (-1: none).
func _surface_of_face(p: MeshInstance3D, face: int) -> int:
	if p == null or p.mesh == null or face < 0:
		return -1
	var n := 0
	for i in p.mesh.get_surface_count():
		n += LodKit.tris(p.mesh, i)
		if face < n:
			return i
	return -1


## The MATERIAL panel on surface `s` of the selected part (the list and the panel), if it isn't already.
func _show_surface(s: int, note := "") -> void:
	if part == null or s < 0 or s >= part.mesh.get_surface_count():
		return
	var surf: OptionButton = _mat["surface"]
	if surf.item_count != part.mesh.get_surface_count():
		_show_material_list()
	if surf.selected != s:
		surf.select(s)
		_show_material()
	if note != "":
		_say(note)


## Edit mode: the panel follows the selection - the surface (and material) most of the selected faces
## are on; several: that one, and how many others.
func _material_follows_selection() -> void:
	if em == null or part == null or mode != "edit":
		return
	var count := {}
	for t in mini(sel_t.size(), em.tri_count()):
		if sel_t[t]:
			var sf: int = em.tri_surf[t]
			count[sf] = int(count.get(sf, 0)) + 1
	if count.is_empty():
		return
	var best := -1
	for sf in count:
		if best < 0 or count[sf] > count[best]:
			best = sf
	var m: Material = part.mesh.surface_get_material(best) if best < part.mesh.get_surface_count() else null
	_show_surface(best, ("The selected faces use %d materials - showing %s (most of them)." % [count.size(), m.resource_name if m else "surface %d" % (best + 1)]) if count.size() > 1 else "")


## The triangle under the mouse (-1: none).
## Edit mode: the area under the mouse at `at` shows its wireframe and points (a circle
## of HOVER_PX on screen, as big on the model as that is where the mouse touches it).
func _hover(at: Vector2) -> void:
	if em == null or part == null:
		return
	var now := Time.get_ticks_msec()
	if now - _hover_ms < 16:
		_hover_due = true
		return
	_hover_ms = now
	_hover_due = false
	var t := _pick_tri(at)
	_auto_preview(at if t >= 0 else Vector2(-1, -1))
	if t < 0:
		if _focus != Vector3.INF:
			_focus = Vector3.INF
			_focus_seeds = PackedInt32Array()
			_hovering = true
			_overlays()
			_hovering = false
		return
	_focus = _last_hit
	_focus_seeds = PackedInt32Array([em.tris[t * 3], em.tris[t * 3 + 1], em.tris[t * 3 + 2]])
	var g := part.global_transform * _focus
	var px_world := 0.0
	if view.cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
		px_world = view.cam.size / maxf(view.size.y, 1.0)
	else:
		px_world = 2.0 * view.cam.global_position.distance_to(g) * tan(deg_to_rad(view.cam.fov * 0.5)) / maxf(view.size.y, 1.0)
	var sc := part.global_transform.basis.get_scale()
	_focus_r = HOVER_PX * px_world / maxf((sc.x + sc.y + sc.z) / 3.0, 0.0001)
	_hovering = true
	_overlays()
	_hovering = false


## A double-click (as Blender's): in Object mode on an object - picked and into its Edit mode (an ECurve object's
## or a mesh object's); in either Edit mode on empty space - back to Object mode. Double-click and drag from an
## edge (or a vertex) of the object: the knife, from there (snapped onto the vertex, the edge) to where it's let
## go - then on as ever (more points, Enter / Space cuts). Let go without dragging on the edited ECurve object:
## what a double-click does there (a vertex added on an edge, taken out on a vertex). True: taken.
const DBL_DRAG_PX := 6.0

func _double_click_mode(e: InputEvent) -> bool:
	var ct = curve_tools
	if has_meta("dbl_drag"):
		return _dbl_drag(e)
	var mb := e as InputEventMouseButton
	if mb == null or not mb.pressed or not mb.double_click or mb.button_index != MOUSE_BUTTON_LEFT \
			or mb.alt_pressed or mb.shift_pressed or mb.ctrl_pressed or model == null:
		return false
	if not knife.is_empty() or ct.has_meta("knife") or not xf.is_empty() or not ct.op.is_empty() or ct.tool != "":
		return false
	var at := mb.position
	var p := _pick_part(at)
	if mode == "edit":
		if p != null or (em != null and _pick_tri(at) >= 0):
			# (on it: a drag from an edge - the knife; let go without one - on an edge a vertex put in there, on a
			# vertex it's taken out, as the ECurve object's)
			var kc := _knife_click(at, true) if em != null else {}
			set_meta("dbl_drag", {"at": at, "kind": "mesh", "node": kc.get("node", {})})
			return true
		ct.set_edit_mode(false)
		return true
	if ct.ec_edit:
		var hd: Array = ct._edit_handle(at, ct.edit_ids())
		var on_edge: bool = not ct.pick_at(at).is_empty()
		if hd.is_empty() and not on_edge:
			if p != null or not ct._baked_hit(at).is_empty():
				set_meta("dbl_drag", {"at": at, "kind": "ecurve"})   # (on it, off its curves: a drag - the knife)
				return true
			ct.set_edit_mode(false)
			return true
		set_meta("dbl_drag", {"at": at, "kind": "ecurve", "release": "point"})   # (let go here: a vertex added / taken out)
		return true
	if p == null:
		return false
	if host and host.has_method("part_edit_mode") and host.part_edit_mode(p):
		return true   # (a generated asset's part: its Edit mode is its shape curves - Morpheas)
	var li: int = ct.pick(at)
	if li >= 0 and ct.solid_of_curve(int(ct.curves[li].get("id", -1))) == null:
		return false   # (a loose edge: its own double-click)
	if not (p as Node).has_meta("curve_solid") and not is_mesh_object(p):
		return false   # (a plain part not yet either: as before)
	select_part(p)
	ct.set_edit_mode(true)
	if mode == "edit" and em != null:
		set_meta("dbl_drag", {"at": at, "kind": "mesh"})
	elif ct.ec_edit:
		set_meta("dbl_drag", {"at": at, "kind": "ecurve"})
	return true


## The button still held after a double-click (dbl_drag): dragged from an edge or a vertex - the knife from there,
## its cut shown as it goes; let go - its point there (a drag), or the double-click's own (none).
func _dbl_drag(e: InputEvent) -> bool:
	var ct = curve_tools
	var d: Dictionary = get_meta("dbl_drag")
	var mm := e as InputEventMouseMotion
	if mm:
		if not (mm.button_mask & MOUSE_BUTTON_MASK_LEFT):
			remove_meta("dbl_drag")   # (let go out of the view: the release never came - over)
			return false
		if not bool(d.get("started", false)):
			if mm.position.distance_to(d["at"]) < DBL_DRAG_PX:
				return true
			if not _dbl_knife_start(d):
				remove_meta("dbl_drag")
				return true
			d["started"] = true
		if str(d["kind"]) == "mesh":
			_knife_show(mm.position)
			_mouse = mm.position
		else:
			ct._knife_input(mm)
		return true
	var mb := e as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT or mb.pressed:
		return mb != null and mb.button_index == MOUSE_BUTTON_LEFT
	remove_meta("dbl_drag")
	if bool(d.get("started", false)):
		# (let go: the cut's second point there - snapped as the knife snaps; the knife stays on)
		if str(d["kind"]) == "mesh":
			knife_add(mb.position, not mb.ctrl_pressed)
		else:
			var pr := InputEventMouseButton.new()
			pr.button_index = MOUSE_BUTTON_LEFT
			pr.pressed = true
			pr.position = mb.position
			pr.ctrl_pressed = mb.ctrl_pressed
			ct._knife_input(pr)
		_say("Knife: from the edge to here - click more points, Enter or Space cuts, Esc stops.")
		return true
	var nd: Dictionary = d.get("node", {})
	if str(d["kind"]) == "mesh" and mode == "edit" and em != null and not nd.is_empty():
		match int(nd.get("k", 2)):
			0: dissolve_vertex(int(nd["p"]))
			1: split_edge_at(int(nd["e"]), float(nd["t"]))
		return true
	if str(d.get("release", "")) == "point" and ct.ec_edit:
		var at: Vector2 = d["at"]
		var hd: Array = ct._edit_handle(at, ct.edit_ids())
		if not hd.is_empty():
			ct.dissolve_point(int(hd[0]), int(hd[1]))
		else:
			ct.insert_point(at)
	return true


## The knife started from the double-click's press: its first point there - snapped onto a vertex or an edge near
## it, else where it's pressed on the surface. False: not on the object.
func _dbl_knife_start(d: Dictionary) -> bool:
	var ct = curve_tools
	var at: Vector2 = d["at"]
	if str(d["kind"]) == "mesh":
		if mode != "edit" or em == null:
			return false
		if _knife_click(at, true).is_empty():
			return false
		begin_knife()
		return knife_add(at, true)
	if not ct.ec_edit:
		return false
	# (the object pressed on - or the one whose edge it's on, just off its surface - else the edited one)
	var o = _pick_part(at)
	if o == null:
		var hit: Dictionary = ct.pick_at(at)
		if not hit.is_empty():
			o = ct.solid_of_curve(int(ct.curves[int(hit["i"])].get("id", -1)))
	if o == null:
		o = part
	if not (o is MeshInstance3D) or not ct._knife_ready(o):
		return false   # (one made from its shapes: baked to edges first - the knife cuts edges)
	ct.begin_knife()
	(ct.get_meta("knife") as Dictionary)["part"] = o
	var pr := InputEventMouseButton.new()
	pr.button_index = MOUSE_BUTTON_LEFT
	pr.pressed = true
	pr.position = at
	ct._knife_input(pr)
	var kn: Dictionary = ct.get_meta("knife") if ct.has_meta("knife") else {}
	if kn.is_empty() or (kn["clicks"] as Array).is_empty():
		ct.knife_stop()
		return false
	return true


## (Each frame) The Tools panel kept as wide as the widest it's needed (what's picked shows wider controls than
## nothing picked): a column sized by it no longer narrows and widens - the viewport resizing - as the
## selection or the mode changes. (Its splitter still widens it.)
func _keep_tools_width() -> void:
	var t = get("_right_tabs")
	var hp = host.get("panels") if host != null and is_instance_valid(host) else null
	if hp is Object and (hp as Object).get("panels") is Dictionary and ((hp as Object).get("panels") as Dictionary).has("tools"):
		t = ((hp as Object).get("panels") as Dictionary)["tools"]["body"]   # (hosted: Morpheas's Tools panel holds them)
	if not (t is Control) or not is_instance_valid(t) or not (t as Control).is_visible_in_tree():
		return
	var tc := t as Control
	var keep := float(get_meta("tools_w", 0.0))
	var need := tc.get_minimum_size().x   # (its content's need - not counting the width kept here)
	if need > keep:
		keep = need
		set_meta("tools_w", keep)
	if tc.custom_minimum_size.x < keep:
		tc.custom_minimum_size.x = keep


## (Each frame) The view panned, turned or zoomed: in Edit mode the area lit under the mouse (its wireframe
## and points) and the knife's coming cut worked out again for where the mouse now is over the model.
func _view_moved() -> void:
	if view == null or view.cam == null:
		return
	var c: Camera3D = view.cam
	var sig := hash([c.global_transform, c.size, c.fov, c.projection, view.size])
	if sig == int(get_meta("cam_sig", 0)):
		return
	set_meta("cam_sig", sig)
	if mode != "edit" or em == null:
		return
	if not knife.is_empty():
		_knife_show(_mouse)
	elif _drag == "" and xf.is_empty():
		_hover_due = true


const HOVER_PX := 110.0
var _hover_ms := 0
var _hover_due := false


func click_select(at: Vector2, add: bool) -> void:
	if curve_tools.ec_edit and mode == "object":
		return   # (Edit mode: the edited solids' vertices, edges, faces are picked - no other solid; Tab: back)
	if mode == "object":
		var p := _pick_part(at)
		if p:
			select_part(p, add)
			_show_surface(_surface_of_face(p, _pick_face))   # (the material clicked on, in the panel)
			curve_tools.solid_chosen(p if not add else null)
		elif not add:
			curve_tools.solid_chosen(null)
			part = null
			sel_parts = []
			_fill_parts()
			_show_part()
			_show_material_list()
			_update_ui()
		return
	var t := _pick_tri(at)
	if not add:
		sel_p.fill(0)
		sel_e.fill(0)
		sel_t.fill(0)
		sel_pa.fill(0)
	match sel_kind:
		3:
			var pick := _auto_pick(at)
			match int(pick[0]):
				0:
					var p: int = pick[1]
					var st := 0 if add and sel_pa[p] else 1
					_twin_set = {p: true}
					_twins(0, p, st)
					for q in _twin_set:
						sel_pa[q] = st
				1:
					var e: int = pick[1]
					sel_e[e] = 0 if add and sel_e[e] else 1
					_twins(1, e, sel_e[e])
				2:
					_set_poly(pick[1], 0 if add and sel_t[pick[1]] else 1)
		0:
			var best := -1
			if t >= 0:
				var bd := INF
				for k in 3:
					var p: int = em.tris[t * 3 + k]
					var d := _screen(p).distance_to(at)
					if d < bd:
						bd = d
						best = p
			else:
				var bd := GRAB_POINT_PX * GRAB_POINT_PX
				var g := part.global_transform
				for p in em.points.size():
					var w: Vector3 = g * (em.points[p] as Vector3)
					if view.behind(w):
						continue
					var d := view.project(w).distance_squared_to(at)
					if d < bd:
						bd = d
						best = p
			if best >= 0:
				sel_p[best] = 0 if add and sel_p[best] else 1
				_twins(0, best, sel_p[best])
		1:
			if t >= 0:
				# (the nearest side of the face under the mouse - its diagonals aren't edges you see)
				var loop: PackedInt32Array = em.poly_loop(t) if not view.show_tris else PackedInt32Array()
				if loop.is_empty():
					loop = em.tris.slice(t * 3, t * 3 + 3)
				var best := -1
				var bd := INF
				for k in loop.size():
					var a: int = loop[k]
					var b: int = loop[(k + 1) % loop.size()]
					var q := Geometry2D.get_closest_point_to_segment(at, _screen(a), _screen(b))
					var d := q.distance_to(at)
					if d < bd:
						bd = d
						best = em.edge(a, b)
				if best >= 0:
					sel_e[best] = 0 if add and sel_e[best] else 1
					_twins(1, best, sel_e[best])
		2:
			if t >= 0:
				_set_poly(t, 0 if add and sel_t[t] else 1)
	_derive_sel()
	_overlays()
const AUTO_POINT_PX := 14.0   # (generous: a point is small - and edge-on after the view turns)
const AUTO_EDGE_PX := 9.0
const GRAB_POINT_PX := 18.0   # a press this near a selected point starts dragging the selection
const GRAB_EDGE_PX := 10.0


## Auto select's toolbar button.
func _auto_select_button() -> Button:
	var b := Button.new()
	b.name = "AutoSelectButton"
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = true
	b.pressed.connect(func(): curve_tools.set_edit_kind(3))
	_auto_btn = b
	return EditorIcons.dress(b, "m_auto_select", EditorIcons.tip("Auto select", Keybinds.ref("ec_auto"),
		"Edit mode: a click picks what's under the mouse - a point when it's on one, else an edge\nwhen it's on one, else the face (shown before you click). Shift+click adds; a box picks the\npoints in it, the edges and the faces wholly in it. Points, edges and faces mixed are moved together."))


## What a click at `at` picks in Auto: [0, point] / [1, edge] / [2, triangle (its face)] / [-1, -1].
func _auto_pick(at: Vector2) -> Array:
	var t := _pick_tri(at)
	if t < 0:
		return [-1, -1]
	var loop: PackedInt32Array = em.poly_loop(t) if not view.show_tris else PackedInt32Array()
	if loop.is_empty():
		loop = em.tris.slice(t * 3, t * 3 + 3)
	var best := -1
	var bd := AUTO_POINT_PX
	for p in loop:
		var d := _screen(p).distance_to(at)
		if d < bd:
			bd = d
			best = p
	if best >= 0:
		return [0, best]
	bd = AUTO_EDGE_PX
	for k in loop.size():
		var a: int = loop[k]
		var b: int = loop[(k + 1) % loop.size()]
		var d := Geometry2D.get_closest_point_to_segment(at, _screen(a), _screen(b)).distance_to(at)
		if d < bd:
			bd = d
			best = em.edge(a, b)
	if best >= 0:
		return [1, best]
	return [2, t]


## Auto: what a click at `at` would pick, shown faintly (`at` x < 0: nothing).
func _auto_preview(at: Vector2) -> void:
	var pts := PackedVector3Array()
	var kind := -1
	if sel_kind == 3 and at.x >= 0.0 and knife.is_empty():
		var pick := _auto_pick(at)
		kind = pick[0]
		var g := part.global_transform
		match kind:
			0: pts.append(g * (em.points[pick[1]] as Vector3))
			1:
				pts.append(g * (em.points[em.edges[int(pick[1]) * 2]] as Vector3))
				pts.append(g * (em.points[em.edges[int(pick[1]) * 2 + 1]] as Vector3))
			2:
				for u in em.poly_tris(pick[1]):
					for k in 3:
						pts.append(g * (em.points[em.tris[u * 3 + k]] as Vector3))
	if kind != view.pre_kind or pts != view.pre_pts:
		view.pre_kind = kind
		view.pre_pts = pts
		view.queue_redraw()


## Triangle `t`'s whole face (n-gon) selected (`state` 1) or not - and with symmetry on, its twins.
func _set_poly(t: int, state: int) -> void:
	sel_t[t] = state
	_twin_set = {t: true}
	_twins(2, t, state)
	for g in _twin_set.keys():
		for u in em.poly_tris(g):
			sel_t[u] = state
var _mm_key := ""


func box_select(r: Rect2, add: bool) -> void:
	r = r.abs()
	if mode == "object":
		return
	var inside := PackedByteArray()
	inside.resize(em.points.size())
	var g := part.global_transform
	for p in em.points.size():
		var w: Vector3 = g * (em.points[p] as Vector3)
		if not view.behind(w) and r.has_point(view.project(w)):
			inside[p] = 1
	if not add:
		sel_p.fill(0)
		sel_e.fill(0)
		sel_t.fill(0)
	if sel_kind == 3 and not add:
		sel_pa.fill(0)
	match sel_kind:
		3:
			for p in inside.size():
				if inside[p]:
					sel_pa[p] = 1
			for e in em.edge_count():
				if inside[em.edges[e * 2]] and inside[em.edges[e * 2 + 1]] and (view.show_tris or not em.edge_inner[e]):
					sel_e[e] = 1
			for t in em.tri_count():
				if inside[em.tris[t * 3]] and inside[em.tris[t * 3 + 1]] and inside[em.tris[t * 3 + 2]]:
					sel_t[t] = 1
			em.close_to_polys(sel_t)
		0:
			for p in inside.size():
				if inside[p]:
					sel_p[p] = 1
		1:
			for e in em.edge_count():
				if inside[em.edges[e * 2]] and inside[em.edges[e * 2 + 1]] and (view.show_tris or not em.edge_inner[e]):
					sel_e[e] = 1
		2:
			for t in em.tri_count():
				if inside[em.tris[t * 3]] and inside[em.tris[t * 3 + 1]] and inside[em.tris[t * 3 + 2]]:
					sel_t[t] = 1
			em.close_to_polys(sel_t)
	if sym.has(true):   # (symmetry on: the box's mirror images too)
		for kind in ([0, 1, 2] if sel_kind == 3 else [sel_kind]):
			var arr: PackedByteArray = [sel_pa if sel_kind == 3 else sel_p, sel_e, sel_t][kind]
			var ids := []
			for i in arr.size():
				if arr[i]:
					ids.append(i)
			for i in ids:
				_twin_set = {}
				_twins(kind, i, 1)
				if kind == 0 and sel_kind == 3:
					for q in _twin_set:
						sel_pa[q] = 1
	_derive_sel()
	_overlays()


func frame_selected() -> void:
	if em and part:
		var ids := selected_points()
		if not ids.is_empty():
			var g := part.global_transform
			var b := AABB(g * (em.points[ids[0]] as Vector3), Vector3.ZERO)
			for p in ids:
				b = b.expand(g * (em.points[p] as Vector3))
			view.frame(b.grow(0.05))
			return
	if part:
		view.frame(part.global_transform * part.get_aabb())
		return
	frame_all()


func frame_all() -> void:
	var b := AABB()
	var first := true
	for p: MeshInstance3D in parts():
		var a := p.global_transform * p.get_aabb() if p.is_inside_tree() else p.get_aabb()
		b = a if first else b.merge(a)
		first = false
	if first:
		b = AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2))
	view.frame(b)


# --- input ---------------------------------------------------------------------

## The view's mouse: left click selects (a part; in edit mode its points / edges / faces), left drag
## in empty space turns the view round, left drag starting on the model in edit mode (or Shift+drag
## anywhere) draws a selection box; right click: the menu (menu()), right drag pans; middle drag
## turns (Shift: pans), a middle click frames the whole model (the zoom and pan reset); the wheel zooms (while moving with proportional editing: its radius).
func _view_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).double_click:
		view.accept_event()   # (a double-click in the view is the view's: never on to its panel - Morpheas's maximises it)
	if host and host.has_method("viewport_input") and host.viewport_input(e):
		view.accept_event()   # (the host's first: Morpheas - a joint of the generator's skeleton picked or dragged)
		return
	if mesh_ops.view_input(e):   # (the loop cut's hover and click; Alt+click: a loop)
		view.accept_event()
		return
	if _double_click_mode(e):   # (a double-click: into an object's Edit mode, or out of it on empty space)
		view.accept_event()
		return
	if curve_tools.view_input(e):   # (sketching, the curves' points dragged, extrude's drag)
		view.accept_event()
		return
	var mm := e as InputEventMouseMotion
	if mm:
		_mouse = mm.position
		if _drag == "fly":
			view.orbit(mm.relative, view.cam.global_position)   # (flying: the mouse turns your head where you are)
		elif _drag == "orbit":
			view.orbit(mm.relative, _orbit_pivot())
		elif _drag == "pan":
			if _pan_depth == 0.0:
				_pan_depth = view.depth_at(_zoom_point(mm.position - mm.relative))   # (what's under the mouse: held under it)
			view.pan(mm.relative, _pan_depth)
		elif not xf.is_empty():
			if not deform.hover(mm.position):   # (curve deform: only a dragged handle works the step out)
				_xf_update()
		elif _rpress.x >= 0 and (mm.position - _rpress).length() > 5.0:
			_drag = "pan"
			_pan_depth = view.depth_at(_zoom_point(_rpress))
			_rpress = Vector2(-1, -1)
		elif _press.x >= 0 and (mm.position - _press).length() > 5.0:
			if _press_move:
				_drag_move(mm.position)
			elif _press_box:
				_drag = "box"
				view.box = Rect2(_press, mm.position - _press)
				view.queue_redraw()
			else:
				_drag = "orbit"
				_press = Vector2(-1, -1)
				view.orbit(mm.relative, _orbit_pivot())
		elif _drag == "box":
			view.box = Rect2(_press, mm.position - _press)
			view.queue_redraw()
		elif mode == "edit" and _drag == "":
			_hover(mm.position)
			if not knife.is_empty():
				_knife_show(mm.position)
		if xf.is_empty() and _drag == "" and knife.is_empty():
			var hot: String = view.gizmo_pick(mm.position).get("id", "")
			if hot != view.gizmo_hot:
				view.gizmo_hot = hot
				view.queue_redraw()
		return
	var mb := e as InputEventMouseButton
	if mb == null:
		return
	_mouse = mb.position
	view.accept_event()
	if mb.pressed:
		_drag_started += 1   # (what the view turns about worked out again for this drag)
	if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		if not mb.pressed:
			return
		var up := mb.button_index == MOUSE_BUTTON_WHEEL_UP
		if _drag == "fly" or (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and _rpress.x >= 0):
			fly_speed = _fly_speed() * (1.25 if up else 0.8)   # (flying: the wheel sets how fast)
			_say("Flying at %.1f m/s - the wheel: faster or slower; Shift: four times as fast." % fly_speed)
			_show_fly_speed()
			return
		if (not xf.is_empty() and prop_on and mode == "edit") or (curve_tools and curve_tools.prop_moving()):
			set_radius(prop_radius * (1.0 / 1.15 if up else 1.15))   # (a mesh's or an ECurve object's vertices moving)
		else:
			view.zoom(1.0 / 1.12 if up else 1.12, _zoom_point(mb.position))
		return
	if mb.button_index == MOUSE_BUTTON_MIDDLE or (mb.button_index == MOUSE_BUTTON_LEFT and mb.alt_pressed and xf.is_empty()):
		_drag = ("pan" if mb.shift_pressed else "orbit") if mb.pressed else ""
		_pan_depth = 0.0   # (worked out on the first move)
		if mb.button_index == MOUSE_BUTTON_MIDDLE:   # (a middle click, not a drag: the view's zoom and pan reset - Frame all)
			if mb.pressed:
				set_meta("mid_press", mb.position)
			elif has_meta("mid_press"):
				if (get_meta("mid_press") as Vector2).distance_to(mb.position) < 4.0:
					frame_all()
				remove_meta("mid_press")
		return
	if not knife.is_empty():
		# (the knife: a left click places a point, a right click stops)
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if not knife_add(mb.position, not mb.ctrl_pressed):
				_say("Knife: click on the ECurve object.")
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			knife_cancel()
			_say("Knife stopped.")
		return
	if mb.button_index == MOUSE_BUTTON_RIGHT:
		if mb.pressed:
			if not xf.is_empty():
				_cancel_xf()
				return
			_rpress = mb.position
			get_viewport().gui_release_focus()   # (the keys are the view's while it's held: W A S D Q E R F fly - not typed into a field)
		else:
			if _drag == "pan" or _drag == "fly":
				_drag = ""
			elif _rpress.x >= 0:
				menu(mb.position)
			_rpress = Vector2(-1, -1)
		return
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if deform.mouse_button(mb):   # (curve deform: its ends and handles dragged)
		return
	if not mb.pressed and _gizmo_drag:
		_gizmo_drag = false
		if not xf.is_empty():
			confirm_transform()
		_sync_gizmo()
		return
	if mb.pressed:
		if not xf.is_empty():
			confirm_transform()
			return
		var h := view.gizmo_pick(mb.position)
		if not h.is_empty():
			_gizmo_drag = true
			begin_transform(h["kind"], h["axis"])
			var hid: String = h["id"]
			if hid.length() == 2:
				xf["axis_k"] = "xyz".find(hid[1])   # (the gizmo's own axis: its colour and name)
			_sync_gizmo()
			return
		_press = mb.position
		# (a drag from the model in edit mode - or with Shift - selects with a box; from empty space it turns the view)
		_press_box = mb.shift_pressed or (mode == "edit" and _pick_part(mb.position) != null)
		# (a drag that starts on what's selected moves it - along the axis the drag goes)
		_press_move = not mb.shift_pressed and _on_selection(mb.position)
	else:
		if _drag == "box":
			box_select(view.box, mb.shift_pressed)
			view.box = Rect2()
			view.queue_redraw()
		elif _drag == "orbit":
			pass
		elif _press.x >= 0:
			click_select(mb.position, mb.shift_pressed or mb.ctrl_pressed)
			if host and host.has_method("viewport_clicked"):
				host.viewport_clicked(mb.position, mb.ctrl_pressed)   # (Morpheas: the generator's part and triangle under it; Ctrl - its code line)
		_drag = ""
		_press = Vector2(-1, -1)


var _press_move := false
## How a drag on the selection moves it: "smart" - along the one of its own axes the drag goes
## (along its surface, across it, its normal); "perspective" - freely over the plane the view
## looks at most squarely (the ground from above, the upright one facing you...), snapping to
## one of that plane's axes while the drag runs along it.
var move_mode := "smart"
var _move_btns := {}
const SNAP_DEG := 9.0


func set_move_mode(m: String) -> void:
	move_mode = m
	for k in _move_btns:
		(_move_btns[k] as Button).set_pressed_no_signal(k == m)
	var c := ConfigFile.new()
	c.load(LAYOUT)
	c.set_value("mesh", "move_mode", m)
	c.save(LAYOUT)
	_say("Drag moves: " + ("smart axis - along the selection's own axis the drag goes." if m == "smart" else "perspective - freely over the plane you're looking at, snapping to its axes."))


## A perspective move's step: the mouse followed over the plane (world axes) the view looks at most
## squarely, through what's moving; while the drag runs within SNAP_DEG of one of the plane's two axes
## on screen, along that axis only (drawn).
func _perspective_step(pivot: Vector3, m0: Vector2, m: Vector2) -> Vector3:
	var n: Vector3 = xf["plane"]
	var p0 = view.on_plane(m0, pivot, n)
	var p1 = view.on_plane(m, pivot, n)
	if p0 == null or p1 == null:
		return Vector3.ZERO
	var d: Vector3 = p1 - p0
	view.axis_line = {}
	var drag := m - m0
	if drag.length() > 8.0:
		var c := view.project(pivot)
		for k in 3:
			var ax: Vector3 = [Vector3.RIGHT, Vector3.UP, Vector3.BACK][k]
			if absf(ax.dot(n)) > 0.5:
				continue   # (the plane's normal: not one of its axes)
			var sd := view.project(pivot + ax * 0.1) - c
			if sd.length() < 0.5:
				continue
			if absf(rad_to_deg(drag.angle_to(sd))) < SNAP_DEG or absf(rad_to_deg(drag.angle_to(-sd))) < SNAP_DEG:
				d = ax * d.dot(ax)
				view.axis_line = {"at": pivot, "dir": ax, "col": MeshView.AXIS_COL[k]}
				view.hint = "on " + "XYZ"[k] + "  "
				return d
	view.hint = "on the " + {0: "side (YZ)", 1: "ground (XZ)", 2: "front (XY)"}[int(xf["plane_k"])] + " plane  "
	return d
var _header: Control
var _col: Control
var _left_panel: Control
var _right_panel: Control
var _left_btn: Button
var _right_btn: Button
var _max_btn: Button
var left_shown := true
var right_shown := true
var maximized := false


func _panel_toggle(icon: String, name: String, keys: String, help: String, cb: Callable) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.button_pressed = true
	b.focus_mode = Control.FOCUS_NONE
	b.icon = EditorIcons.get_icon(icon)
	b.tooltip_text = EditorIcons.tip(name, keys, help)
	b.toggled.connect(func(_on): cb.call())
	IconAnim.attach(b, icon)
	return _compact(b)


## The left panel (models, shapes, parts) shown or collapsed (remembered).
func set_left_panel(on: bool) -> void:
	if host != null and host.has_method("ecurves_panel"):
		host.ecurves_panel("left", on)   # (hosted: the browser is the host's Assets panel)
		return
	left_shown = on
	_apply_panels()
	_save_panels()


## The right panel (the part, edit mesh, booleans, shapes, mirror, material) shown or collapsed (remembered).
func set_right_panel(on: bool) -> void:
	if host != null and host.has_method("ecurves_panel"):
		host.ecurves_panel("right", on)
		return
	right_shown = on
	_apply_panels()
	_save_panels()


## The 3D view filling the screen: both panels, the toolbar and Talos's header and rail hidden - or all back.
func set_maximized(on: bool) -> void:
	maximized = on
	if host != null and host.has_method("ecurves_panel"):
		host.ecurves_panel("max", on)   # (hosted: the viewport panel maximised)
		return
	_apply_panels()


func _apply_panels() -> void:
	if _left_panel == null:
		return
	if host != null:
		for b in [_left_btn, _right_btn, _max_btn]:
			if b:
				(b as Control).visible = false   # (hosted: the host's panels have their own buttons)
		if view:
			view.request()
		return
	_left_panel.visible = left_shown and not maximized
	_right_panel.visible = right_shown and not maximized
	_toolbar.visible = not maximized
	_header.visible = not maximized
	if not embedded and _col and _col.get_parent():
		for c in _col.get_parent().get_children():   # (Talos's rail and its divider beside the screen)
			if c != _col:
				(c as CanvasItem).visible = not maximized
	_left_btn.set_pressed_no_signal(left_shown)
	_right_btn.set_pressed_no_signal(right_shown)
	_max_btn.icon = EditorIcons.get_icon("m_restore" if maximized else "m_maximize")
	_left_btn.visible = not maximized   # (maximised: no panels to show - the button above brings them back)
	_right_btn.visible = not maximized
	_max_btn.tooltip_text = EditorIcons.tip("Restore the view" if maximized else "Maximise the view", Keybinds.ref("ec_maximize"),
		"Everything back: the panels, the toolbar, Talos's header and rail." if maximized else "The 3D view fills the screen: the side panels, the toolbar and Talos's header and rail hidden.\nAgain: everything back.")
	if view:
		view.request()


func _save_panels() -> void:
	var c := ConfigFile.new()
	c.load(LAYOUT)
	c.set_value("mesh", "left_shown", left_shown)
	c.set_value("mesh", "right_shown", right_shown)
	c.save(LAYOUT)
var _frame_key := -1
var _frame := Basis()


## The selection's own axes (global): X along its surface, Y across it, Z its normal - the
## selected faces' normals (area-weighted), else those of the faces round the selected points;
## X a selected edge's direction laid on the surface, else the world's up (or right) laid on it.
## Object mode: the part's own axes.
func sel_frame() -> Basis:
	if mode == "object" or em == null or part == null:
		return part.global_basis.orthonormalized() if part else Basis()
	if _frame_key == _sel_version:
		return _frame
	_frame_key = _sel_version
	var g := part.global_transform
	var n := Vector3.ZERO
	var nt: int = em.tri_count()
	var any_face := false
	for t in mini(nt, sel_t.size()):
		if sel_t[t]:
			any_face = true
			break
	for t in nt:
		var take := false
		if any_face:
			take = t < sel_t.size() and sel_t[t] == 1
		else:
			for k in 3:
				if sel_p[em.tris[t * 3 + k]]:
					take = true
					break
		if not take:
			continue
		var a: Vector3 = em.points[em.tris[t * 3]]
		var b: Vector3 = em.points[em.tris[t * 3 + 1]]
		var c: Vector3 = em.points[em.tris[t * 3 + 2]]
		n += (b - a).cross(c - a)   # (its length: twice its area - bigger faces count more)
	n = (g.basis * n)
	if n.length() < 1e-9:
		_frame = Basis()
		return _frame
	n = n.normalized()
	var x := Vector3.ZERO
	for e in mini(em.edge_count(), sel_e.size()):
		if sel_e[e]:
			var d: Vector3 = g.basis * ((em.points[em.edges[e * 2 + 1]] as Vector3) - (em.points[em.edges[e * 2]] as Vector3))
			x = d - n * d.dot(n)
			if x.length() > 1e-6:
				break
	if x.length() < 1e-6:
		var w := Vector3.UP if absf(n.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
		x = w - n * w.dot(n)
	x = x.normalized()
	var y := n.cross(x).normalized()
	_frame = Basis(x, y, n)
	return _frame
var _sel_spins: Array = []
var _sel_count: Label
var _sel_syncing := false
var _sel_shown_ms := 0


## The selection's coordinates shown (live: at most 30 times a second while it moves).
func _sync_sel_coords(force := false) -> void:
	if _sel_spins.is_empty():
		return
	var now := Time.get_ticks_msec()
	if not force and now - _sel_shown_ms < 33:
		return
	_sel_shown_ms = now
	var sel := selected_points() if em and mode == "edit" else PackedInt32Array()
	_sel_syncing = true
	var c: Vector3 = em.centroid(sel) if not sel.is_empty() else Vector3.ZERO
	for a in 3:
		var sp: SpinBox = _sel_spins[a]
		sp.editable = not sel.is_empty()
		sp.set_value_no_signal(snappedf(c[a], 0.0001))
	_sel_count.text = str(sel.size()) if not sel.is_empty() else "-"
	_sel_syncing = false


func _sel_coord_typed(a: int, v: float) -> void:
	if _sel_syncing or em == null:
		return
	var sel := selected_points()
	if sel.is_empty():
		return
	var d := Vector3.ZERO
	d[a] = v - em.centroid(sel)[a]
	if absf(d[a]) > 1e-7:
		move_selection(d)
	_sync_sel_coords(true)


## A press on what's selected (object mode: the selected part; edit mode: a face, edge or
## point of the selection).
func _on_selection(at: Vector2) -> bool:
	if mode == "object":
		return part != null and _pick_part(at) == part
	if em == null:
		return false
	var sel := selected_points()
	if sel.is_empty():
		return false
	# Near a selected point or edge on screen: on it - with or without a face under the mouse
	# (a point on the outline, an edge seen edge-on after the view turns).
	var g := part.global_transform
	var near2 := GRAB_POINT_PX * GRAB_POINT_PX
	var step := maxi(1, sel.size() / 4000)   # (a huge selection: every so many points)
	for i in range(0, sel.size(), step):
		var w: Vector3 = g * (em.points[sel[i]] as Vector3)
		if not view.behind(w) and view.project(w).distance_squared_to(at) <= near2:
			return true
	var ne: int = mini(em.edge_count(), sel_e.size())
	if sel.size() < 4000:
		for e in ne:
			if not sel_e[e]:
				continue
			var a: Vector3 = g * (em.points[em.edges[e * 2]] as Vector3)
			var b: Vector3 = g * (em.points[em.edges[e * 2 + 1]] as Vector3)
			if view.behind(a) or view.behind(b):
				continue
			var q := Geometry2D.get_closest_point_to_segment(at, view.project(a), view.project(b))
			if q.distance_to(at) <= GRAB_EDGE_PX:
				return true
	var t := _pick_tri(at)
	if t < 0:
		return false
	for k in 3:
		if sel_p[em.tris[t * 3 + k]]:
			return true
	return false


## The drag from a press on the selection: a perspective move (move_mode "perspective"), or a smart
## axis move - along the axis (X, Y or Z)
## whose direction on screen is the closest to the drag's (the same move as G with that
## axis: proportional editing, symmetry, undo); letting go keeps it.
func _drag_move(now: Vector2) -> void:
	if move_mode == "perspective":
		_mouse = _press
		_press = Vector2(-1, -1)
		_gizmo_drag = true
		begin_transform("G")
		var fwd: Vector3 = -view.cam.global_basis.z
		var best_k := 1
		for k in 3:
			if absf(fwd[k]) > absf(fwd[best_k]):
				best_k = k
		xf["plane"] = [Vector3.RIGHT, Vector3.UP, Vector3.BACK][best_k]   # (the plane the view looks at most squarely)
		xf["plane_k"] = best_k
		_mouse = now
		_xf_update()
		return
	var pivot: Vector3
	if mode == "object":
		pivot = part.global_position
	else:
		pivot = part.global_transform * em.centroid(selected_points())
	var d := (now - _press).normalized()
	var c := view.project(pivot)
	var f := sel_frame()
	var best: Vector3 = f.x.normalized()
	var best_k := 0
	var bd := -1.0
	for k in 3:
		var ax: Vector3 = f[k].normalized()
		var sdir := view.project(pivot + ax * 0.1) - c
		if sdir.length() < 0.5:
			continue   # (an axis pointing at the camera: not one a drag across the screen means)
		var al := absf(d.dot(sdir.normalized()))
		if al > bd:
			bd = al
			best = ax
			best_k = k
	_mouse = _press
	_press = Vector2(-1, -1)
	_gizmo_drag = true   # (letting go keeps it, as the gizmo's drag)
	begin_transform("G", best)
	xf["axis_k"] = best_k   # (its colour and name: along the surface X, across it Y, the normal Z)
	_mouse = now
	_xf_update()
	_say("Moving along %s (as you drag) - let go to keep it, right-click to cancel." % (["its surface (X)", "across its surface (Y)", "its normal (Z)"][best_k] if mode == "edit" else "its own " + "XYZ"[best_k]))


var _rpress := Vector2(-1, -1)
var _pan_depth := -1.0   # (a pan: how far ahead the model under the mouse was when it began; 0 - not looked yet)
var _press_box := false
var _menu: PopupPanel


## The right-click menu at `at` (the view's point): icons only - each with its tooltip -
## in groups for what can be done now: the part under the mouse picked first (object
## mode); edit mode's tools on its selection.
func menu(at: Vector2) -> PopupPanel:
	if mode == "object":
		var p := _pick_part(at)
		if p and not p in selected_parts():
			var prev := part
			select_part(p)
			_menu_prev = prev   # (the one selected before: a boolean's A, this one its B)
			_update_ui()
	if _menu and is_instance_valid(_menu):
		_menu.queue_free()
	_menu = PopupPanel.new()
	_menu.name = "MeshMenu"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	_menu.add_child(box)
	var groups := mesh_menu_groups(mode)
	# One page, only what fits the mode and what's picked: Edit mode - the tools for the vertices, edges or
	# faces picked (a mesh object's or an ECurve object's); Object mode with a solid selected - what's done to
	# whole solids, mesh objects and ECurve objects alike (no merging, knife or symmetry - Edit mode's);
	# nothing selected - drawing and adding; a sketch going on - its own; the view's always.
	var ct = curve_tools
	var general: Array = groups[groups.size() - 1]
	var page_groups := []
	if ct.active() or not ct.sel.is_empty():   # (a sketch going on, curves picked: their tools)
		page_groups = ct.menu_groups(at)
	elif mode == "edit":   # (a mesh object's Edit mode)
		page_groups = groups.slice(0, groups.size() - 1)
	elif ct.ec_edit:   # (an ECurve object's Edit mode)
		page_groups = ct.menu_groups(at)
	elif part != null:   # (Object mode, a solid selected)
		page_groups = groups.slice(0, groups.size() - 1)
		page_groups.append(ct.object_items())
	else:   # (Object mode, nothing selected)
		page_groups = ct.menu_groups(at)
	page_groups.append(general)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 4)
	page.name = "Page"
	box.add_child(page)
	_menu_page(page, page_groups, "ecurve")
	add_child(_menu)
	# (where it fits: its size measured, then kept inside the window - shifted left / up from the edges)
	var sz := Vector2(_menu.get_contents_minimum_size())
	var win := get_viewport().get_visible_rect().size
	var pos := view.get_global_rect().position + at
	pos.x = clampf(pos.x, 4.0, maxf(4.0, win.x - sz.x - 4.0))
	pos.y = clampf(pos.y, 4.0, maxf(4.0, win.y - sz.y - 4.0))
	_menu.popup(Rect2i(Vector2i(pos), Vector2i(sz)))
	_fit_menu.call_deferred()   # (again with its real size, once it's laid out)
	_menu.popup_hide.connect(_menu_hidden.bind(_menu))
	# (a glint running round its edge - on the panel's own border, out past the content's margins)
	var shine: Control = load("res://scripts/ui/edge_shine.gd").call("add_to", _menu)
	var sb := _menu.get_theme_stylebox("panel")
	if sb:
		shine.set("inset", 1.5 - sb.get_margin(SIDE_LEFT))
	_menu_fold.call_deferred(_menu, true)   # (unfolds from where you clicked, once it has its size)
	return _menu


## The right-click menu folding open from where it was clicked (_menu_unroll); shut: _menu_close.
func _menu_fold(m: PopupPanel, open: bool) -> void:
	if m == null or not is_instance_valid(m) or not m.visible:
		return
	if open:
		_fit_menu()
		_menu_unroll(m)
	else:
		_menu_close(m)


## (opening) A window can't be drawn smaller than what's in it - so a stand-in panel in its look and
## place unrolls down from the top while the menu's own panel waits see-through and its icons fold
## open row by row (scaled from the top) and fade in; then the menu shows as itself.
func _menu_unroll(m: PopupPanel) -> void:
	var sb := m.get_theme_stylebox("panel")
	var box: Control = m.get_child(0) as Control if m.get_child_count() > 0 else null
	m.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var ghost := Panel.new()
	ghost.name = "MenuFoldIn"
	ghost.top_level = true
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if sb:
		ghost.add_theme_stylebox_override("panel", sb)
	ghost.position = Vector2(m.position)
	ghost.size = Vector2(m.size.x, 4)
	add_child(ghost)
	var h := float(m.size.y)
	if box:
		box.pivot_offset = Vector2.ZERO
		box.scale = Vector2(1, 0.02)
		box.modulate.a = 0.0
	# (by their ids: the menu may be gone before the fold ends - a lambda holding it would hold freed things)
	var mid := m.get_instance_id()
	var bid := box.get_instance_id() if box else 0
	var tw := ghost.create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(_unroll_step.bind(ghost.get_instance_id(), mid, bid, h), 0.0, 1.0, 0.5)
	tw.tween_callback(_unroll_end.bind(ghost.get_instance_id(), mid, bid))


func _unroll_step(f: float, gid: int, mid: int, bid: int, h: float) -> void:
	var ghost := instance_from_id(gid) as Control
	var m := instance_from_id(mid) as Window
	var box := instance_from_id(bid) as Control
	if ghost:
		ghost.size = Vector2(ghost.size.x, maxf(4.0, h * f))
		if m:
			ghost.position = Vector2(m.position)
	if box:
		box.scale = Vector2(1, maxf(0.02, f))
		box.modulate.a = clampf(f * 1.5 - 0.3, 0.0, 1.0)


func _unroll_end(gid: int, mid: int, bid: int) -> void:
	var m := instance_from_id(mid) as Window
	if m:
		m.remove_theme_stylebox_override("panel")
	var box := instance_from_id(bid) as Control
	if box:
		box.scale = Vector2.ONE
		box.modulate.a = 1.0
	var ghost := instance_from_id(gid) as Node
	if ghost:
		ghost.queue_free()


## The menu folded shut, then gone (its stand-in rolls up where it was - _menu_hidden).
func _menu_close(m: PopupPanel) -> void:
	if m == null or not is_instance_valid(m) or not m.visible:
		return
	m.hide()


## (closed by a click elsewhere or Esc - hidden at once by the popup itself) its fold played by a
## stand-in: a panel in its look and place, rolling up and fading, then gone.
func _menu_hidden(m: PopupPanel) -> void:
	if not is_instance_valid(m) or m.has_meta("closing") or m.is_queued_for_deletion():
		return
	m.set_meta("closing", true)
	var ghost := Panel.new()
	ghost.name = "MenuFoldOut"
	ghost.top_level = true
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := m.get_theme_stylebox("panel")
	if sb:
		ghost.add_theme_stylebox_override("panel", sb)
	ghost.position = Vector2(m.position)
	ghost.size = Vector2(m.size)
	add_child(ghost)
	var h := float(m.size.y)
	var tw := ghost.create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_method(func(f: float):
		ghost.size = Vector2(ghost.size.x, maxf(4.0, h * f))
		ghost.modulate.a = clampf(f * 1.4, 0.0, 1.0), 1.0, 0.0, 0.4)
	tw.tween_callback(ghost.queue_free)


## What the right-click menu has isn't shown anywhere else: every icon button of the toolbar, the side
## panels and the header (not the variants') whose icon one of the menu's tools has is hidden - it
## still works (its keys, its state), the menu is where it's used from.
func hide_menu_twins() -> void:
	var icons := {}
	for g in mesh_menu_groups("object") + mesh_menu_groups("edit") + [curve_tools.every_menu_item()]:
		for it in g:
			icons[EditorIcons.get_icon(str(it[0]))] = true
	var roots: Array = [_toolbar, _right_tabs, _header]
	for r in roots:
		if r == null or not is_instance_valid(r):
			continue
		for b in (r as Node).find_children("*", "Button", true, false):
			if b in _variant_btns or b is OptionButton or b is CheckBox or b.has_meta("keep_shown"):
				continue
			var ic: Texture2D = (b as Button).icon
			if b.has_meta("icon_anim") and (b.get_meta("icon_anim") as Object).get("tex") != null and (b.get_meta("icon_anim") as Object).get("_amt") > 0.0:
				ic = (b.get_meta("icon_anim") as Object).get("tex")
			if ic != null and icons.has(ic):
				(b as Button).visible = false


## The right-click menu's Mesh page: its groups of tools for mode `as_mode` ("object" / "edit").
func mesh_menu_groups(as_mode: String) -> Array:
	var groups: Array = []
	var has := part != null
	if as_mode == "object":
		groups.append([
			["m_tpose", "T-pose" + (" off" if is_tposed() else ""), Keybinds.ref("ec_tpose"), "A character laid out for editing: arms out, its weapon beside it (saved in its own pose).", toggle_tpose, not _rig().is_empty()],
			["m_weapons", "Hide weapons" if weapons_shown else "Show weapons", Keybinds.ref("ec_weapons"), "The model's weapons hidden or shown (still saved).", func(): set_weapons(not weapons_shown), not _rig().is_empty()],
			["m_move", "Move", Keybinds.ref("ec_move"), "Moves the ECurve object with the mouse (X / Y / Z: along an axis; click keeps, right-click cancels).", func(): begin_transform("G"), has],
			["m_rotate", "Turn", Keybinds.ref("ec_rotate"), "Turns the ECurve object with the mouse (X / Y / Z: about an axis).", func(): begin_transform("R"), has],
			["m_scale", "Scale", Keybinds.ref("ec_scale"), "Scales the ECurve object with the mouse (X / Y / Z: along an axis).", func(): begin_transform("S"), has],
			["duplicate", "Duplicate ECurve object", Keybinds.ref("ec_duplicate"), "A copy of the ECurve object, beside it.", duplicate_part, has],
			["rename", "Rename ECurve object", "", "Its name, in the panel on the right.", func(): (_fields["name"] as LineEdit).grab_focus(), has],
			["eye_off" if has and part.visible else "visible", "Hide / show ECurve object", "", "Hides the ECurve object in the view (or shows it again).", func():
				part.visible = not part.visible; _place_ghosts(); _fill_parts(); view.request(), has],
			["delete", "Delete ECurve object", Keybinds.ref("ec_delete"), "Removes the ECurve object.", delete_part, has],
			["m_edit", "Edit mesh", Keybinds.ref("ec_edit_mode"), "The mesh object's vertices, edges and faces (1 / 2 / 3): extrude, inset, knife, loop cut, bevel...", func(): curve_tools.set_edit_mode(true), is_mesh_object(part)],
			["m_to_mesh", "Convert to mesh", "", "The ECurve object made a mesh object: it stops following its edges - Tab edits it as a mesh. Undo brings the link back.", func(): curve_tools.unlink_part(), has and part.has_meta("curve_solid")],
			["m_bind_auto", "Auto-bind to the skeleton", "", "Skins the ECurve object to the character's skeleton: each vertex to its nearest bones - it moves with the animations.", func(): bind_part(), has and _can_bind()],
			["m_bind_bone", "Bind to bone", "", "Skins the whole ECurve object to one bone (the one picked in the panel, else the nearest) - it moves rigidly with it.", func(): bind_part(null, _picked_bind()), has and _can_bind()],
			["unlock", "Unbind", "", "Lets the ECurve object go of the skeleton: it stays where it's drawn now and no longer animates.", func(): unbind_part(), has and part.has_meta("bound_part")],
			["m_bone_parts", "ECurve object from bone", "", "A body ECurve object for the bone picked in the panel (else the one nearest the ECurve object): a rounded loft along it, skinned to it.", func(): parts_from_bones("bone"), not _rig().is_empty()],
			["m_bone_parts", "ECurve objects from bone and children", "", "A body ECurve object for that bone and for every bone below it (an arm from the shoulder down).", func(): parts_from_bones("children"), not _rig().is_empty()],
			["m_bone_parts", "ECurve objects from all bones", "", "A body ECurve object for every bone of the skeleton, each skinned to its bone.", func(): parts_from_bones("all"), not _rig().is_empty()],
		])
		var bools := []   # (a Boolean modifier on the solid clicked, with the other selected one its operand - the Modifiers tab)
		var other: MeshInstance3D = null
		for q in selected_parts():
			if q != part:
				other = q
		for o in [["m_union", "union", "Union"], ["m_difference", "difference", "Difference"], ["m_intersect", "intersection", "Intersection"]]:
			bools.append([o[0], o[2] + " (modifier)", "", "A Boolean modifier on %s: %s %s (hidden - its operand; the Modifiers tab has it).\nSelect the operand, then Ctrl+click the ECurve object it works on." % [
				part.name if has else "the ECurve object", {"union": "joined to", "difference": "cut from", "intersection": "only what it shares with"}[o[1]], other.name if other else "the other selected ECurve object"],
				(func(op, a, b): boolean(op, a, b)).bind(o[1], part, other), has and other != null])
		groups.append(bools)
		var mm: Dictionary = part.get_meta("mesh_mirror", {}) if has else {}
		var mir := []
		for a in 3:
			var on: bool = has and bool((mm.get("axes", [false, false, false]) as Array)[a])
			mir.append(["m_mirror_" + "xyz"[a], ("Mirror off " if on else "Mirror across ") + "XYZ"[a], "",
				"The mirror modifier: the ECurve object mirrored across its %s axis, live (applied when saved)." % "XYZ"[a], func(): _toggle_mirror(a), has])
		mir.append(["m_mirror_apply", "Apply the mirror", "", "Makes the mirror modifier part of the mesh.", apply_mirror, has and not mm.is_empty()])
		groups.append(mir)
	else:
		groups.append([
			["m_object", "Object mode", Keybinds.ref("ec_edit_mode"), "Back to whole ECurve objects.", toggle_edit, true],
			["m_auto_select", "Auto select", Keybinds.ref("ec_auto"), "A click picks what's under the mouse: a point, else an edge, else the face.", func(): set_kind(3), true],
			["m_vertex", "Vertex select", Keybinds.ref("ec_vertex"), "Pick vertices.", func(): set_kind(0), true],
			["m_edge", "Edge select", Keybinds.ref("ec_edge"), "Pick edges.", func(): set_kind(1), true],
			["m_face", "Face select", Keybinds.ref("ec_face"), "Pick faces.", func(): set_kind(2), true],
			["m_sel_all", "Select all", Keybinds.ref("ec_select_all"), "Selects everything.", func(): select_all(true), true],
			["m_sel_none", "Select none", Keybinds.ref("ec_deselect_all"), "Clears the selection.", func(): select_all(false), true],
			["m_sel_invert", "Invert selection", "", "Selects what isn't, and the other way round.", _invert_selection, true],
			["m_spherize", "Spherize", Keybinds.ref("ec_spherize"), "The selected points pushed onto a sphere round their middle (the mouse sets how far).", spherize, true],
			["m_curve", "Curve deform", Keybinds.ref("ec_curve_deform"), "A curve along the selection: drag its ends and handles, the points bend with it (Enter keeps).", func(): deform.begin_curve(), true],
			["m_flatten", "Flatten", Keybinds.ref("ec_flatten"), "The selected points pressed onto their best-fit plane (X / Y / Z: an axis plane; the mouse sets how far).", func(): deform.begin_flatten(), true],
			["m_sel_material", "Material island", Keybinds.ref("ec_select_island"), "Every face joined to the selected ones that has the same material (up to where another starts).", func(): select_material_island(), true],
			["m_ngons", "Show faces (n-gons)" if view.show_tris else "Show triangles", "", "The wireframe shows the faces - quads and n-gons - or every triangle of them.", func(): set_tris_view(not view.show_tris), true],
		])
		var any := not selected_points().is_empty()
		groups.append([
			["m_move", "Move", Keybinds.ref("ec_move"), "Moves the selection with the mouse (X / Y / Z: along an axis).", func(): begin_transform("G"), any],
			["m_rotate", "Turn", Keybinds.ref("ec_rotate"), "Turns the selection with the mouse.", func(): begin_transform("R"), any],
			["m_scale", "Scale", Keybinds.ref("ec_scale"), "Scales the selection with the mouse.", func(): begin_transform("S"), any],
			["m_extrude", "Extrude", Keybinds.ref("ec_extrude"), "Pulls new faces out of the selected ones, then moves them.", func(): extrude(), any],
			["m_subdivide", "Subdivide", "", "Splits the selected faces in four.", subdivide, any],
			["m_dissolve", "Dissolve", Keybinds.ref("ec_dissolve"), "Points: the faces round each one made one; edges: the faces either side made one; faces: those side by side made one.", dissolve_selected, any],
			["m_knife", "Knife", Keybinds.ref("ec_knife") + " / " + Keybinds.ref("ec_knife_through"), "Cuts the faces along a path: click points on the surface, Enter cuts (Shift+K: right through the ECurve object).", func(): begin_knife(), true],
			["m_merge", "Merge", Keybinds.ref("ec_merge"), "Joins the selected points into one at their centre.", merge_selected, any],
			["delete", "Delete", Keybinds.ref("ec_delete"), "Removes the selection.", delete_selected, any],
			["m_flip", "Flip normals", "", "Turns the selected faces the other way.", flip_normals, any],
			["m_normals", "Recalculate normals", "", "Points the faces outward again and smooths their shading.", recalc_normals, true],
		])
		groups.append(mesh_ops.menu_items())   # (duplicate, inset, loop cut, select loop / ring, merge by distance)
		groups.append([
			["m_prop", "Proportional editing " + ("off" if prop_on else "on"), Keybinds.ref("ec_proportional"), "Moving points drags their neighbours along, less the further they are.", func(): _prop_btn.button_pressed = not _prop_btn.button_pressed, true],
			["m_falloff", "Falloff: " + prop_falloff + " (next)", Keybinds.ref("ec_falloff"), "How the pull fades with distance.", func():
				_falloff.select((EditMesh.FALLOFFS.find(prop_falloff) + 1) % EditMesh.FALLOFFS.size())
				prop_falloff = EditMesh.FALLOFFS[_falloff.selected]
				_say("Falloff: " + prop_falloff), true],
			["m_connected", "Connected only " + ("off" if prop_connected else "on"), Keybinds.ref("ec_connected"), "Only points joined by edges are pulled.", func(): _connected.button_pressed = not _connected.button_pressed, true],
			["m_sym_x", "Symmetry X " + ("off" if sym[0] else "on"), "", "Edits mirror across X.", func(): sym[0] = not sym[0]; _update_ui(), true],
			["m_sym_y", "Symmetry Y " + ("off" if sym[1] else "on"), "", "Edits mirror across Y.", func(): sym[1] = not sym[1]; _update_ui(), true],
			["m_sym_z", "Symmetry Z " + ("off" if sym[2] else "on"), "", "Edits mirror across Z.", func(): sym[2] = not sym[2]; _update_ui(), true],
			["m_symmetrize", "Symmetrize +X to -X", "", "Copies the + side onto the - side.", func(): symmetrize(_sym_axis(), true), true],
			["m_symmetrize_back", "Symmetrize -X to +X", "", "Copies the - side onto the + side.", func(): symmetrize(_sym_axis(), false), true],
			["m_symmetrize_topo", "Symmetrize topology", Keybinds.ref("ec_symmetrize_topo"), "Rebuilds the other side as the mirror of the side you've changed: its faces and points too, welded at the seam.", func(): symmetrize_topology(_sym_axis(), true, true), true],
		])
	groups.append([
		["m_move_smart", "Smart axis move", "", "Dragging the selection moves it along its own axis the drag goes.", func(): set_move_mode("smart"), move_mode != "smart"],
		["m_move_persp", "Perspective move", "", "Dragging the selection moves it over the plane you're looking at, snapping to its axes.", func(): set_move_mode("perspective"), move_mode != "perspective"],
		["m_gizmo", "Hide the gizmo" if gizmo_on else "Show the gizmo", Keybinds.ref("ec_gizmo"), "The move / turn / scale handles on the selection.", toggle_gizmo, true],
		["m_frame", "Frame selected", Keybinds.ref("ec_frame_selected"), "Centres the view on the selection.", frame_selected, true],
		["m_frame_all", "Frame all", Keybinds.ref("ec_frame_all"), "The whole model in view.", frame_all, true],
		["m_front", "Front view", Keybinds.ref("ec_view_front"), "From the front.", func(): view.set_view("front"), true],
		["m_side", "Side view", Keybinds.ref("ec_view_side"), "From the right side.", func(): view.set_view("side"), true],
		["m_top", "Top view", Keybinds.ref("ec_view_top"), "From above.", func(): view.set_view("top"), true],
		["m_ortho", "Perspective / orthographic", Keybinds.ref("ec_ortho"), "Flat or in perspective.", func(): view.ortho = not view.ortho; view.update_camera(), true],
	])
	# (undo, redo, save, open and the wireframe: on the toolbars, not in this menu)
	return groups


## One page of the right-click menu (`page`: "mesh" or "curve"): its groups of icon buttons, each its own
## icon, a thin line between groups.
func _menu_page(box: VBoxContainer, groups: Array, page := "mesh") -> void:
	# (only what can be done now: tools that can't run here aren't shown at all)
	var items := []
	for g in groups:
		for it in g:
			if bool(it[5]):
				items.append(it)
	# (sorted into categories of operations - MENU_CATS, by the tool's name - each a row: its name, its icons)
	var by_cat := {}
	for it in items:
		var c := menu_cat(str(it[1]))
		if not by_cat.has(c):
			by_cat[c] = []
		(by_cat[c] as Array).append(it)
	var order: Array = MENU_CATS.map(func(e): return e[0]) + ["Other"]
	var grid := GridContainer.new()
	grid.name = "Categories"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 4)
	box.add_child(grid)
	for c in order:
		if not by_cat.has(c):
			continue
		var l := Label.new()
		l.name = "Cat_" + str(c).validate_node_name()
		l.text = c
		l.add_theme_font_size_override("font_size", 14)
		l.modulate = Color(1, 1, 1, 0.65)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		l.custom_minimum_size.y = 36
		grid.add_child(l)
		var row := HFlowContainer.new()
		row.custom_minimum_size.x = 8 * 40
		row.add_theme_constant_override("h_separation", 4)
		row.add_theme_constant_override("v_separation", 4)
		grid.add_child(row)
		for it in by_cat[c]:
			var cb: Callable = it[4]
			var b := Button.new()
			b.icon = EditorIcons.get_icon(it[0])
			IconAnim.attach(b, it[0])
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.custom_minimum_size = Vector2(36, 36)
			b.focus_mode = Control.FOCUS_NONE
			b.tooltip_text = EditorIcons.tip(it[1], it[2], it[3])
			b.disabled = not it[5]
			b.name = "Menu_" + str(it[1]).validate_node_name()
			b.pressed.connect(func():
				_menu_close(_menu)   # (folds shut as the tool starts)
				cb.call())
			row.add_child(b)


## The right-click menu's categories of operations, in order: [name, the tools' names in it (a name matches by its
## start)]. A tool in none: "Other".
const MENU_CATS := [
	["Select", ["Object mode", "Edit mesh", "Auto select", "Vertex select", "Edge select", "Face select", "Select", "Invert selection", "Material island"]],
	["Transform", ["Move", "Turn", "Scale", "Smart axis move", "Perspective move", "Show the gizmo", "Hide the gizmo"]],
	["Add", ["Add ", "Line", "Spline", "Circle", "Arc", "Rectangle", "Polygon", "Duplicate"]],
	["Extrude & cut", ["Extrude", "Push / pull", "Inset", "Knife", "Loop cut", "Subdivide", "Unsubdivide", "Fillet", "Offset edge", "Bridge edge", "Connect vertices", "Revolve", "Loft", "Sweep", "Pipe", "Fill"]],
	["Merge & delete", ["Merge", "Auto merge", "Auto join", "Join edges", "Separate vertices", "Dissolve", "Delete"]],
	["Booleans", ["Union", "Difference", "Intersection", "Subtract edges", "Intersect edges"]],
	["Shape", ["Spherize", "Curve deform", "Flatten", "Smooth vertex", "Sharp vertex", "Manual vertex", "Simplify edge", "Reverse edge", "Close / open", "Radial array"]],
	["Normals", ["Flip normals", "Recalculate normals"]],
	["Symmetry", ["Symmetry", "Symmetrize", "Mirror", "Apply the mirror", "Proportional editing", "Falloff", "Connected only"]],
	["Rig", ["T-pose", "Hide weapons", "Show weapons", "Auto-bind", "Bind to bone", "Unbind", "ECurve object from bone", "ECurve objects from"]],
	["Object", ["Rename", "Hide / show", "Make ", "Convert", "Bake", "Remesh"]],
	["View", ["Frame", "Front view", "Side view", "Top view", "Perspective / orthographic", "Show triangles", "Show faces"]],
]


## The category (MENU_CATS) a tool named `name` is in.
static func menu_cat(name: String) -> String:
	for e in MENU_CATS:
		for k: String in e[1]:
			if name.begins_with(k):
				return e[0]
	return "Other"


## The menu kept inside the window, by its real size.
func _fit_menu() -> void:
	if _menu == null or not is_instance_valid(_menu) or not _menu.visible:
		return
	_menu.reset_size()
	var win := get_viewport().get_visible_rect().size
	var p := Vector2(_menu.position)
	var sz := Vector2(_menu.size)
	p.x = clampf(p.x, 4.0, maxf(4.0, win.x - sz.x - 4.0))
	p.y = clampf(p.y, 4.0, maxf(4.0, win.y - sz.y - 4.0))
	_menu.position = Vector2i(p)


func _toggle_mirror(a: int) -> void:
	var mm: Dictionary = part.get_meta("mesh_mirror", {}).duplicate(true)
	var axes: Array = (mm.get("axes", [false, false, false]) as Array).duplicate()
	axes[a] = not bool(axes[a])
	mm["axes"] = axes
	if not mm.has("merge"):
		mm["merge"] = 0.001
	if not mm.has("clip"):
		mm["clip"] = true
	set_mirror(part, mm if axes.has(true) else {})
	_show_part()


func _invert_selection() -> void:
	if em == null:
		return
	if sel_kind == 3:
		for arr: PackedByteArray in [sel_pa, sel_e, sel_t]:
			for i in arr.size():
				arr[i] = 0 if arr[i] else 1
		_derive_sel()
		_overlays()
		return
	var arr: PackedByteArray = [sel_p, sel_e, sel_t][sel_kind]
	for i in arr.size():
		arr[i] = 0 if arr[i] else 1
	match sel_kind:
		0: sel_p = arr
		1: sel_e = arr
		2: sel_t = arr
	_derive_sel()
	_overlays()


func set_radius(r: float) -> void:
	prop_radius = clampf(r, 0.001, 100.0)
	_radius.set_value_no_signal(prop_radius)
	if not xf.is_empty() and mode == "edit":
		# the pull's reach changed: start again from where the points were
		em.restore(xf["snap"])
		_xf_influence(xf)
		_xf_update()
	elif curve_tools and curve_tools.prop_moving():
		curve_tools.prop_restep()   # (an ECurve object's vertices moving: pulled again with the new reach)


## Flying through the scene: the right button held in the view, W / S forward and back, A / D left and right,
## E or R up, Q or F down (as the ship's thrusters), Shift four times as fast; the mouse turns your head, the
## wheel sets the speed. (A right drag without them: a pan, as ever; a right click: the menu.)
var fly_speed := -1.0   # m/s (-1: from how far the view is from what it looks at)


## The flying speed shown in the view (top, in the middle) - as fast as you go now (Shift: four times).
func _show_fly_speed() -> void:
	var fast := _fly_held("fly_fast")
	var sp := _fly_speed() * (4.0 if fast else 1.0)
	var t := "Flying  %s m/s%s   ·   wheel: speed" % [("%.1f" % sp) if sp < 100.0 else ("%d" % roundi(sp)), ("  (%s ×4)" % Keybinds.keys_text("fly_fast")) if fast else ""]
	if view.fly_text != t:
		view.fly_text = t
		view.queue_redraw()


func _fly_speed() -> float:
	return fly_speed if fly_speed > 0.0 else clampf(view.dist * 0.8, 1.5, 400.0)


## (Each frame - mesh_editor.gd's _process) The flight, while the right button's held and its keys are.
func fly_step(dt: float) -> void:
	if view == null or not is_visible_in_tree():
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or not (_rpress.x >= 0 or _drag == "pan" or _drag == "fly"):
		if _drag == "fly":
			_drag = ""
		if view.fly_text != "":
			view.fly_text = ""   # (let go: the speed's badge gone)
			view.queue_redraw()
		return
	var mv := Vector3(float(_fly_held("fly_right")) - float(_fly_held("fly_left")),
		float(_fly_held("fly_up")) - float(_fly_held("fly_down")),
		float(_fly_held("fly_back")) - float(_fly_held("fly_forward")))
	if mv == Vector3.ZERO:
		return
	if _drag != "fly":
		_drag = "fly"
		_rpress = Vector2(-1, -1)   # (no menu when it's let go)
	_show_fly_speed()
	var b := view.cam.global_basis
	var step := (b.x * mv.x + b.z * mv.z).normalized() * Vector2(mv.x, mv.z).length() + Vector3.UP * mv.y
	view.target += step.normalized() * _fly_speed() * (4.0 if _fly_held("fly_fast") else 1.0) * minf(dt, 0.05)
	view.update_camera()


## A flight action held (Keybinds' "Talos - ECurves flight": rebindable).
func _fly_held(id: String) -> bool:
	return InputMap.has_action(id) and Input.is_action_pressed(id)


func _unhandled_key_input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k == null or not k.pressed or not is_visible_in_tree():
		return
	if _fly_key(k) and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and (_rpress.x >= 0 or _drag == "pan" or _drag == "fly"):
		get_viewport().set_input_as_handled()   # (flying: the keys are the flight's, not the shortcuts')
		return
	var f := get_viewport().gui_get_focus_owner()
	if f is LineEdit or f is TextEdit:
		return
	var undo_key := Keybinds.pressed_repeat(k, "talos_undo")
	var redo_key := Keybinds.pressed_repeat(k, "talos_redo")
	if k.echo and not (undo_key or redo_key):
		return
	if mesh_ops.key(k):   # (an inset's typed width, the loop cut's Esc)
		get_viewport().set_input_as_handled()
		return
	if curve_tools.key(k):   # (the sketch tools; typed sizes; the selected curves' Delete / Shift+D)
		get_viewport().set_input_as_handled()
		return
	var handled := true
	var kc := k.keycode
	# (the shortcuts are Keybinds actions - Settings > Controls, "Talos - ECurves" and "... operation"; what stays
	# fixed: a running knife's or transform's Enter / Space / Esc / Backspace, and the typed 0-9 of a spherize / flatten)
	if undo_key:
		if not knife.is_empty():
			knife_back()
		else:
			undo()
	elif redo_key:
		redo()
	elif not knife.is_empty():
		if kc in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			knife_confirm()
		elif kc == KEY_ESCAPE:
			knife_cancel()
			_say("Knife stopped.")
		elif kc == KEY_BACKSPACE:
			knife_back()
		elif Keybinds.pressed(k, "ec_knife") or Keybinds.pressed(k, "ec_knife_through"):
			begin_knife(Keybinds.pressed(k, "ec_knife_through"))   # (again: start over)
		else:
			handled = false
	elif not xf.is_empty():
		var a := _xf_axis(k)
		if a >= 0:
			xf["axis"] = -1 if xf["axis"] == a else a
			xf["dir"] = Vector3.ZERO
			_xf_update()
		elif kc in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			confirm_transform()
		elif kc == KEY_ESCAPE:
			_cancel_xf()
		elif Keybinds.pressed_repeat(k, "ec_radius_more"):
			set_radius(prop_radius * 1.15)
		elif Keybinds.pressed_repeat(k, "ec_radius_less"):
			set_radius(prop_radius / 1.15)
		elif kc >= KEY_0 and kc <= KEY_9 and xf.get("kind", "") in ["SPH", "FLT"]:
			xf["sph_f" if xf["kind"] == "SPH" else "flt_f"] = 1.0 if kc == KEY_0 else float(kc - KEY_0) / 10.0   # (1-9: 10-90%, 0: all the way)
			_xf_update()
		else:
			handled = false
	else:
		handled = _plain_key(k)
		if handled and not is_inside_tree():
			return   # (left Talos)
	if handled:
		get_viewport().set_input_as_handled()


## A key that moves the flight (the "Talos - ECurves flight" actions; any modifiers - Shift speeds it).
func _fly_key(k: InputEventKey) -> bool:
	for id in ["fly_forward", "fly_back", "fly_left", "fly_right", "fly_up", "fly_down"]:
		if InputMap.has_action(id) and k.is_action(id, false):
			return true
	return false


## The axis a running move / turn / scale is held to by this key (-1: none).
func _xf_axis(k: InputEventKey) -> int:
	for i in 3:
		if Keybinds.pressed(k, ["ec_axis_x", "ec_axis_y", "ec_axis_z"][i]):
			return i
	return -1


## The shortcuts with nothing running (no knife, no transform): true when one was used.
func _plain_key(k: InputEventKey) -> bool:
	var p := func(id: String) -> bool: return Keybinds.pressed(k, id)
	if p.call("talos_save"): save()
	elif p.call("ec_save_as"): save_as()
	elif p.call("talos_new"): _ask_unsaved(func(): new_model())
	elif p.call("ec_import"): _import()
	elif p.call("ec_gizmo"): toggle_gizmo()
	elif p.call("ec_maximize"): set_maximized(not maximized)
	elif p.call("ec_left_panel"): set_left_panel(not left_shown)
	elif p.call("ec_right_panel"): set_right_panel(not right_shown)
	elif p.call("ec_tpose"): toggle_tpose()
	elif p.call("ec_weapons"): set_weapons(not weapons_shown)
	elif p.call("ec_wire"): toggle_wire()
	elif p.call("ec_dissolve") and em: dissolve_selected()
	elif p.call("ec_loop_cut") and em: mesh_ops.begin_loopcut()
	elif p.call("ec_symmetrize_topo") and em: symmetrize_topology(_sym_axis(), true, true)
	elif p.call("ec_view_front"): view.set_view("front")
	elif p.call("ec_view_back"): view.set_view("front", true)
	elif p.call("ec_view_side"): view.set_view("side")
	elif p.call("ec_view_side2"): view.set_view("side", true)
	elif p.call("ec_view_top"): view.set_view("top")
	elif p.call("ec_view_bottom"): view.set_view("top", true)
	elif p.call("ec_ortho"):
		view.ortho = not view.ortho
		view.update_camera()
	elif p.call("ec_edit_mode"): curve_tools.toggle_edit_mode()   # (Object mode <-> Edit mode: the picked objects' vertices, edges, faces)
	elif p.call("ec_rename") and mode == "object": curve_tools.rename_selected()
	elif (p.call("ec_knife") or p.call("ec_knife_through")) and (mode == "edit" or is_mesh_object(part)):
		begin_knife(p.call("ec_knife_through"))   # (a mesh object in Object mode: says Tab first)
	elif p.call("ec_move"): begin_transform("G")
	elif p.call("ec_rotate"): begin_transform("R")
	elif p.call("ec_scale"): begin_transform("S")
	elif p.call("ec_spherize"): spherize()
	elif p.call("ec_flatten"): deform.begin_flatten()
	elif _select_kind(k) >= 0 and (curve_tools.ec_edit or mode == "edit" or is_mesh_object(part)):
		curve_tools.set_edit_kind(_select_kind(k))   # (a mesh object's Edit mode - into it first)
	elif p.call("ec_select_island"):
		if em:
			select_material_island()
	elif p.call("ec_extrude"):
		if em:
			extrude()
	elif p.call("ec_merge_distance"):
		if em:
			mesh_ops.merge_by_distance()
	elif p.call("ec_merge"):
		if em:
			merge_selected()
	elif p.call("ec_inset") and em: mesh_ops.begin_inset()
	elif p.call("ec_select_all") or p.call("ec_deselect_all"):
		var on: bool = p.call("ec_select_all")
		if curve_tools.ec_edit:
			curve_tools.edit_select_all(on)
		elif em:
			select_all(on)
		elif mode == "object":   # (Object mode, as Blender's: every object shown and pickable - or none)
			if on:
				select_parts(parts().filter(func(q): return q.is_visible_in_tree()))
			else:
				select_part(null)
	elif p.call("ec_add_box"):
		if not em and not curve_tools.ec_edit:
			add_primitive("box")
	elif p.call("ec_duplicate") and mode == "object": duplicate_part()
	elif p.call("ec_duplicate") and em: mesh_ops.duplicate_selection()
	elif p.call("ec_delete"):
		if em:
			delete_selected()
		else:
			delete_part()
	elif p.call("ec_falloff"):
		_falloff.select((EditMesh.FALLOFFS.find(prop_falloff) + 1) % EditMesh.FALLOFFS.size())
		prop_falloff = EditMesh.FALLOFFS[_falloff.selected]
		_say("Falloff: " + prop_falloff)
	elif p.call("ec_connected"): _connected.button_pressed = not _connected.button_pressed
	elif p.call("ec_proportional"):
		_prop_btn.button_pressed = not _prop_btn.button_pressed
		_say("Proportional editing " + ("on" if prop_on else "off"))
	elif p.call("ec_frame_selected"): frame_selected()
	elif p.call("ec_curve_deform") and em: deform.begin_curve()
	elif p.call("ec_frame_all"): frame_all()
	elif p.call("help"): EditorDocs.open(self, "mesh", EditorDocs.FILE)
	elif p.call("talos_back"):
		if _drag == "box":
			_drag = ""
			view.box = Rect2()
			view.queue_redraw()
		elif not embedded:
			get_viewport().set_input_as_handled()
			TalosNav.go(get_tree(), "menu", guard)
		else:
			return false
	else:
		return false
	return true


## The select kind this key picks (0 vertices, 1 edges, 2 faces, 3 auto; -1: none).
func _select_kind(k: InputEventKey) -> int:
	var ids := ["ec_vertex", "ec_edge", "ec_face", "ec_auto"]
	for i in ids.size():
		if Keybinds.pressed(k, ids[i]):
			return i
	return -1


# --- the gizmo -------------------------------------------------------------------

var _gizmo_drag := false
## The gizmo shown (off at first: Ctrl+G, or its toolbar button; remembered).
var gizmo_on := false
var _gizmo_btn: Button


func toggle_gizmo() -> void:
	gizmo_on = not gizmo_on
	if _gizmo_btn:
		_gizmo_btn.set_pressed_no_signal(gizmo_on)
	var c := ConfigFile.new()
	c.load(LAYOUT)
	c.set_value("mesh", "gizmo", gizmo_on)
	c.save(LAYOUT)
	_sync_gizmo()
	_say("Gizmo " + ("shown." if gizmo_on else "hidden (%s shows it)." % Keybinds.keys_text("ec_gizmo")))


## The gizmo at the selection: the part (object mode) or the selected points' middle (edit
## mode); none while a transform runs, or with nothing selected.
func _sync_gizmo() -> void:
	if view == null:
		return
	var at := Vector3.INF
	if gizmo_on and (xf.is_empty() or _gizmo_drag):
		if mode == "object" and part and is_instance_valid(part) and part.is_inside_tree():
			at = part.global_position
		elif mode == "edit" and em and part:
			var sel := selected_points()
			if not sel.is_empty():
				at = part.global_transform * em.centroid(sel)
	if _gizmo_drag and not xf.is_empty():
		at = Vector3.INF   # (hidden while it's dragged: the transform's own hint shows)
	if not knife.is_empty():
		at = Vector3.INF   # (none while the knife draws)
	if at != Vector3.INF and not _hovering:
		var fb := sel_frame()
		if not fb.is_equal_approx(view.gizmo_basis):
			view.gizmo_basis = fb
			view.queue_redraw()
	if at != view.gizmo_at:
		view.gizmo_at = at
		view.queue_redraw()


## The selected part outlined (amber; in edit mode fainter - its points and faces are the selection there).
func _outline_part() -> void:
	var want: MeshInstance3D = part if part and is_instance_valid(part) and part.is_inside_tree() and not part.has_meta("gen_locked") else null
	if _outlined == want and (want == null or want.get_meta("outline_mode", "") == mode):
		_outline_others()
		return
	if _outlined and is_instance_valid(_outlined):
		SelectOutline.show(_outlined, false, Color.WHITE, false)
	_outlined = want
	if want:
		SelectOutline.show(want, true, Color(1.0, 0.42, 0.0, 1.0 if mode == "object" else 0.6), false)
		want.set_meta("outline_mode", mode)
	_outline_others()
	if view:
		view.request()


## The other selected parts outlined fainter (gold).
func _outline_others() -> void:
	var want: Array = selected_parts().filter(func(p): return p != part) if mode == "object" else []
	for p in _outlined_more:
		if is_instance_valid(p) and not p in want and p != part:
			SelectOutline.show(p, false, Color.WHITE, false)
	for p in want:
		if not p in _outlined_more:
			SelectOutline.show(p, true, Color(1.0, 0.75, 0.1, 0.9), false)
	_outlined_more = want
