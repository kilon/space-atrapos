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
	var hit_at := _first_hit(r[0], r[1])
	if hit_at != Vector3.INF:
		return hit_at
	return view.on_view_plane(at, view.target)


## Zooming in towards `at` never takes the camera through the model (the user, 2026-12-10: "the viewport camera clips the
## geometry when it gets too close ... especially when i zoom in with the scroll wheel"): a surface between the camera and
## `at` (the mouse over empty space - `at` on the plane through the target, often inside the model) becomes the point
## zoomed towards, so the camera closes on it by a share each step and never reaches it.
func _zoom_toward(f: float, at: Vector3) -> Vector3:
	if f >= 1.0 or at == Vector3.INF or view.cam == null:
		return at
	var c0: Vector3 = view.cam.global_position
	var d := at - c0
	if d.length() < 1e-6:
		return at
	var h := _first_hit(c0, d.normalized())
	if h != Vector3.INF and c0.distance_to(h) < d.length():
		return h
	return at


## The nearest point of the shown parts on the ray `o + t * d` (Vector3.INF: none).
func _first_hit(o: Vector3, d: Vector3) -> Vector3:
	var r := [o, d]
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
		var dd := w.distance_to(r[0])
		if dd < best:
			best = dd
			hit_at = w
	return hit_at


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


## A double-click (as Blender's): in Object mode on an object - selected and into its Edit mode (an ECurve object's
## or a mesh object's); in a mesh's Edit mode on empty space - back to Object mode. ECurves' Edit mode: CurveTools'
## (selected faces extrude, empty space - Object mode). No vertex is added or taken out by a double-click any more
## (2026-12-10: loop cut and dissolve loop do that, keeping every face a quad). True: taken.
func _double_click_mode(e: InputEvent) -> bool:
	var ct = curve_tools
	if has_meta("dbl_drag"):
		remove_meta("dbl_drag")   # (an old knife drag's state: gone)
	var mb := e as InputEventMouseButton
	if mb == null or not mb.pressed or not mb.double_click or mb.button_index != MOUSE_BUTTON_LEFT \
			or mb.alt_pressed or mb.shift_pressed or mb.ctrl_pressed or model == null:
		return false
	if not knife.is_empty() or not xf.is_empty() or not ct.op.is_empty():
		return false
	var at := mb.position
	if ct.ec_edit:
		return ct.double_click(at)
	var p := _pick_part(at)
	if mode == "edit":
		if p == null and (em == null or _pick_tri(at) < 0):
			ct.set_edit_mode(false)
			return true
		return false
	if p == null:
		return false
	if not ct.is_eco(p) and not is_mesh_object(p) and not p.has_meta("ec_reference"):
		return false   # (nothing to edit)
	select_part(p)
	ct.set_edit_mode(true)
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
		if not add:
			curve_tools.edit_click({})   # (a click off the edited objects: nothing selected - their parts are CurveTools')
		return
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
				best = _point_near(at, GRAB_POINT_PX)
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
const AUTO_POINT_PX := 20.0   # (generous: a point is small - and edge-on after the view turns; 2026-12-18 the user: "the
# area of selection for a vertex to be a bit more generous" - the ECurve objects' POINT_PX the same)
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
		var p := _point_near(at, AUTO_POINT_PX)   # (just off the outline: a point within reach still picked)
		return [0, p] if p >= 0 else [-1, -1]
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


## The point nearest `at` on screen within `px` (-1: none) - any of the mesh's, turned away or not.
func _point_near(at: Vector2, px: float) -> int:
	var best := -1
	var bd := px * px
	var g := part.global_transform
	for p in em.points.size():
		var w: Vector3 = g * (em.points[p] as Vector3)
		if view.behind(w):
			continue
		var d := view.project(w).distance_squared_to(at)
		if d < bd:
			bd = d
			best = p
	return best


## What a press at `at` is on: 1 - something selected (a point, edge or face - as the select mode picks, itself selected:
## not merely touching what is), 0 - something not selected, -1 - nothing.
func _press_pick(at: Vector2) -> int:
	match sel_kind:
		3:
			var pk := _auto_pick(at)
			match int(pk[0]):
				0: return 1 if sel_pa[int(pk[1])] else 0
				1: return 1 if sel_e[int(pk[1])] else 0
				2: return 1 if sel_t[int(pk[1])] else 0
			return -1
		0:
			var p := _point_near(at, AUTO_POINT_PX)
			if p < 0:
				return -1
			return 1 if sel_p[p] else 0
		1:
			var t := _pick_tri(at)
			if t < 0:
				return -1
			var loop: PackedInt32Array = em.poly_loop(t) if not view.show_tris else PackedInt32Array()
			if loop.is_empty():
				loop = em.tris.slice(t * 3, t * 3 + 3)
			var best := -1
			var bd := AUTO_EDGE_PX + 4.0
			for k in loop.size():
				var d := Geometry2D.get_closest_point_to_segment(at, _screen(loop[k]), _screen(loop[(k + 1) % loop.size()])).distance_to(at)
				if d < bd:
					bd = d
					best = em.edge(loop[k], loop[(k + 1) % loop.size()])
			if best < 0:
				return -1
			return 1 if sel_e[best] else 0
		2:
			var t := _pick_tri(at)
			if t < 0:
				return -1
			return 1 if sel_t[t] else 0
	return -1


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
## anywhere) draws a selection box; a right drag from the selection turns it (both buttons: scale), a right click cancels, right drag pans; middle drag
## turns (Shift: pans), a middle click frames the whole model (the zoom and pan reset); the wheel zooms (while moving with proportional editing: its radius).
func _view_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).double_click:
		view.accept_event()   # (a double-click in the view is the view's: never on to its panel - Morpheas's maximises it)
	if host and host.has_method("viewport_input") and host.viewport_input(e):
		view.accept_event()   # (the host's first: Morpheas - a joint of the generator's skeleton picked or dragged)
		return
	if load("res://scripts/editor/mesh/annotate.gd").view_input(self, e):   # (Annotate: the pen draws and erases)
		view.accept_event()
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
			var zf := 1.0 / 1.12 if up else 1.12
			view.zoom(zf, _zoom_toward(zf, _zoom_point(mb.position)))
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
				_cancel_xf()   # (a right-click cancels what's running)
				return
			_rpress = mb.position
			set_meta("rpress_sel", false)   # (the right button pans the view and flies with W A S D - in every mode, on the
			# selection too: no turn or scale gestures since 2026-12-10, the user: "remove the right click for rotating an
			# element, and left and right for scale" ... "meaning panning viewport and right plus wsad for the old fly
			# navigation" ... "this applies for any mode")
			get_viewport().gui_release_focus()   # (the keys are the view's while it's held: W A S D Q E R F fly - not typed into a field)
		else:
			if not xf.is_empty() and str(get_meta("gesture", "")) in ["R", "S"]:
				remove_meta("gesture")
				_gizmo_drag = false
				confirm_transform()   # (a turn or scale gesture let go: kept)
			elif _drag == "pan" or _drag == "fly":
				_drag = ""
			elif _rpress.x >= 0 and (mb.position - _rpress).length() <= 5.0:
				menu(mb.position)   # (a right-click with no drag: the icon menu - back since 2026-12-10, ec_menu.gd)
			_rpress = Vector2(-1, -1)
		return
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if deform.mouse_button(mb):   # (curve deform: its ends and handles dragged)
		return
	if not mb.pressed and _gizmo_drag:
		_gizmo_drag = false
		remove_meta("gesture")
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
		# (a press on a point, edge or face not selected: picked now, and a drag moves it at once - one click and drag, as
		# the ECurve objects' Edit mode does; the user, 2026-12-18: "click once and drag and move them immediately")
		# (2026-12-18 the user: "I click over an edge, it moves that edge. If I click on a vertex, it moves the vertex. If I click
		# over a face, it moves that face. And it doesn't matter what I already have selected": what's under the mouse decides -
		# picked alone and moved when it isn't selected; the whole selection moved only when it's one of it)
		if mode == "edit" and em != null and not mb.shift_pressed:
			var hit := _press_pick(mb.position)
			if hit == 0:
				click_select(mb.position, false)
			_press_move = hit >= 0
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
		var hit := _pick_part(at)
		return part != null and hit != null and (hit == part or hit in selected_parts())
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
		pivot = xf_centre(xf_nodes())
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


## The right-click icon menu at `at` (the view's point) - back since 2026-12-10 (the user: "bring back the right click icon
## menu as it was"): scripts/editor/mesh/ec_menu.gd. A right drag still turns the selection, both buttons scale.
func menu(at: Vector2) -> PopupPanel:
	return load("res://scripts/editor/mesh/ec_menu.gd").open(self, at)


## (Nothing is hidden as a menu's twin: the toolbar keeps its tools - grouped in drop-downs - beside the menu.)
func hide_menu_twins() -> void:
	pass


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
	elif p.call("ec_annotate"): load("res://scripts/editor/mesh/annotate.gd").toggle(self)
	elif p.call("talos_back") and load("res://scripts/editor/mesh/annotate.gd").is_on(self): load("res://scripts/editor/mesh/annotate.gd").set_on(self, false)
	elif p.call("ec_screenshot"): load("res://scripts/editor/mesh/view_shot.gd").take(self)
	elif p.call("ec_maximize"): set_maximized(not maximized)
	elif p.call("ec_left_panel"): set_left_panel(not left_shown)
	elif p.call("ec_right_panel"): set_right_panel(not (host.panels.is_shown("tools") if host != null and host.get("panels") != null else right_shown))
	elif p.call("ec_tpose"): toggle_tpose()
	elif p.call("ec_weapons"): set_weapons(not weapons_shown)
	elif p.call("ec_wire"): toggle_wire()
	elif p.call("ec_dissolve_loop") and em: dissolve_selected()
	elif p.call("ec_loop_cut") and em: mesh_ops.begin_loopcut()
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
	elif p.call("ec_weld"):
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
			curve_tools.add_primitive("box")   # (an ECurve object: 6 quads)
	elif p.call("ec_join") and mode == "object" and curve_tools: curve_tools.join_objects()
	elif p.call("ec_duplicate_linked") and mode == "object" and curve_tools and curve_tools.is_eco(part): curve_tools.duplicate_objects(true, true)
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
		if curve_tools and curve_tools.ec_edit and mode == "object":
			at = curve_tools.selection_centre() if curve_tools.op.is_empty() else Vector3.INF
		elif mode == "object" and part and is_instance_valid(part) and part.is_inside_tree():
			at = xf_centre(xf_nodes())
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
