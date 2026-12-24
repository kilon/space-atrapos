@abstract
extends "res://scripts/editor/mesh/curve/ct_base.gd"
## CurveTools 2/6 - Edit mode in and out, the select modes, what's under the mouse (a cage's vertex, edge or face) and
## the selection made by clicks, boxes, loops and A.

const EC_KIND_NAMES := ["Vertex", "Edge", "Face", "Auto"]
const SAMPLES := 8   # (points along a curved edge, for picking and drawing it)


# --- Edit mode ------------------------------------------------------------------------------------------------------

## The objects in Edit mode (those still there).
func edit_parts() -> Array:
	return edit_nodes()


func edit_nodes() -> Array:
	var out: Array = []
	for v in ec_parts:
		var n: Variant = instance_from_id(int(v)) if (v is int) else v
		if is_eco(n) and (n as Node).is_inside_tree() and not n in out:
			out.append(n)
	return out


func toggle_edit_mode() -> void:
	set_edit_mode(not (ec_edit or ed.mode == "edit"))


## Edit mode on (the ECurve objects `parts` - none given: the selected ones) or off (Object mode: the edited objects
## selected whole). A mesh object picked alone: its mesh's own Edit mode (MeshEditor.enter_edit). Reference meshes (a
## look not ported yet) and locked objects can't be edited.
func set_edit_mode(on: bool, parts: Array = []) -> void:
	if not on and ed.mode == "edit":
		ed._leave_edit(true)
		_sync_mode_ui()
		return
	if on and ed.mode == "edit":
		return
	if not on:
		if not op.is_empty():
			confirm_op()
		var was := edit_nodes()
		ec_edit = false
		ec_parts = []
		clear_sel()
		_drag = {}
		# (parts Tab converted and left as they were: their ECurve objects deleted, the plain part back - the user, 2026-12-17:
		# "Only store e-curves that have modified the mesh")
		var back: Array = load("res://scripts/editor/morpheas/morpheas_ecm.gd").revert_unused(ed)
		was = was.filter(func(x): return is_instance_valid(x) and not (x as Node).is_queued_for_deletion()) + back
		if not was.is_empty():
			ed.select_parts(was)
		ed._say("Object mode: a click picks an ECurve object whole - Tab edits its vertices, edges and faces.")
	else:
		var ps: Array = parts if not parts.is_empty() else ed.selected_parts()
		if ps.is_empty() and ed.part != null:
			ps = [ed.part]
		if ps.size() == 1 and not is_eco(ps[0]) and ed.is_mesh_object(ps[0]):
			ed.enter_edit()   # (a mesh object: its own Edit mode)
			_sync_mode_ui()
			return
		var MO: GDScript = load("res://scripts/editor/morpheas/morpheas_mesh_obj.gd")
		var meshes := ps.filter(func(p): return MO.is_mesh_node(p))
		if not meshes.is_empty():   # (a mesh object of the Layers tool: the mesh editor's Edit mode on its polygons)
			var n: MeshInstance3D = meshes[0]
			if locked(n):
				ed._say("%s is locked (the Layers tool's lock): unlock it to edit it." % n.name)
				_sync_mode_ui()
				return
			var o := eco_of(n)
			var mat: Material = n.material_override if n.material_override else (n.get_surface_override_material(0) if n.mesh and n.mesh.get_surface_count() > 0 else null)
			if mat == null and n.mesh and n.mesh.get_surface_count() > 0:
				mat = n.mesh.surface_get_material(0)
			n.set_meta(MO.EDITING, {"o": o, "mesh": n.mesh})
			n.mesh = MO.edit_mesh_of(o, mat)
			ed.select_parts([n])
			ed.enter_edit(true)
			_sync_mode_ui()
			return
		var refs := ps.filter(func(p): return not is_eco(p))
		ps = ps.filter(func(p): return is_eco(p) and not locked(p))
		if ps.is_empty() and not refs.is_empty():   # (a look's reference meshes: made exact ECurve objects, then edited)
			var MECM: GDScript = load("res://scripts/editor/morpheas/morpheas_ecm.gd")
			var refm := refs.filter(func(p): return MECM.is_reference(p))
			if not refm.is_empty():
				ed._say("Converting %d reference mesh%s to ECurve objects..." % [refm.size(), "" if refm.size() == 1 else "es"])
				ps = MECM.adopt(ed, refm)
				if not ps.is_empty():
					ed.select_parts(ps)
		if ps.is_empty():
			ed._say("A reference mesh (its look isn't made of ECurve objects yet): seen and snapped to, not edited." if not refs.is_empty() \
				else "Pick an ECurve object first: Edit mode (Tab) edits its vertices, edges and faces.")
			_sync_mode_ui()
			return
		var MECf: GDScript = load("res://scripts/editor/morpheas/morpheas_ecm.gd")
		for p in ps:   # (loaded light - drawn as the game draws it: only these are made full ECurve objects, on a worker)
			if p is MeshInstance3D:
				MECf.make_full(p)
		ec_parts = ps.map(func(p): return (p as Object).get_instance_id())
		ec_edit = true
		clear_sel()
		ed._say("Edit mode: %s - %s select (1 vertices, 2 edges, 3 faces, 4 auto; A all; Tab: back)." % [", ".join(ps.map(func(p): return str((p as Node).name))), EC_KIND_NAMES[ec_kind].to_lower()])
	_sync_mode_ui()
	_refresh_panel()
	if layer:
		layer.queue_redraw()


## Edit mode's select mode: 0 vertices, 1 edges, 2 faces, 3 Auto (in Object mode: into Edit mode first). The selection
## turned into the new kind (faces -> their edges -> their points; going up, what's wholly selected).
func set_edit_kind(k: int) -> void:
	if ed.mode != "edit" and not ec_edit and ed.is_mesh_object(ed.part) and not is_eco(ed.part):
		ed.enter_edit()
	if ed.mode == "edit":
		ed.set_kind(clampi(k, 0, 3))
		_sync_mode_ui()
		return
	var was := ec_kind
	ec_kind = clampi(k, 0, 3)
	if not ec_edit:
		set_edit_mode(true)
		if not ec_edit:
			_sync_mode_ui()
			return
	if was != ec_kind and ec_kind != 3:
		var U: GDScript = load(OPS + "op_util.gd")
		for n in edit_nodes():
			var o := eco_of(n)
			var s := sel_of(n)
			var pts: PackedInt32Array = U.points_of(o, s)
			match ec_kind:
				0:
					set_sel(n, {"p": pts, "e": [], "f": PackedInt32Array()})
				1:
					set_sel(n, {"p": PackedInt32Array(), "e": _edges_within(o, pts), "f": PackedInt32Array()})
				2:
					set_sel(n, {"p": PackedInt32Array(), "e": [], "f": _faces_within(o, pts)})
	ed._say("%s select%s." % [EC_KIND_NAMES[ec_kind], " - a click picks a vertex, else an edge, else a face" if ec_kind == 3 else ""])
	_sync_mode_ui()
	_refresh_panel()
	if layer:
		layer.queue_redraw()


func set_ec_kind(k: int) -> void:
	set_edit_kind(k)


func _sync_mode_ui() -> void:
	if ed and ed.has_method("_sync_ec_mode"):
		ed._sync_ec_mode()


## A part chosen in the view or the Layers (Object mode): nothing to do but show it.
func solid_chosen(_p: MeshInstance3D) -> void:
	_refresh_panel()
	if layer:
		layer.queue_redraw()


static func _edges_within(o: Dictionary, pts: PackedInt32Array) -> Array:
	var on := {}
	for i in pts:
		on[i] = true
	var out: Array = []
	for k: Vector2i in ECO.edges(o):
		if on.has(k.x) and on.has(k.y):
			out.append(k)
	return out


static func _faces_within(o: Dictionary, pts: PackedInt32Array) -> PackedInt32Array:
	var on := {}
	for i in pts:
		on[i] = true
	var out := PackedInt32Array()
	var all := ECO.rings(o)   # (quads, then the knife's triangles and n-gons)
	for fi in all.size():
		var every := true
		for q in (all[fi] as PackedInt32Array):
			every = every and on.has(q)
		if every:
			out.append(fi)
	return out


# --- what's under the mouse -----------------------------------------------------------------------------------------

## Object `n`'s cage in world space.
static func world_points(n: Node3D) -> PackedVector3Array:
	var o := eco_of(n)
	var p: PackedVector3Array = o.get("p", PackedVector3Array())
	var t := n.global_transform
	var out := PackedVector3Array()
	out.resize(p.size())
	for i in p.size():
		out[i] = t * p[i]
	return out


## Object `n`'s cage in the native library (native/src/shape.cpp, AtrShape: what the scripts below work out, step for step -
## change both; tests/test_native_cage.gd), standing where `n` does: made once and kept (ct's meta "shapes") till the cage
## changes. Null: the scripts do it (no library, or the meta "plain").
func _shape(n: Node3D, o: Dictionary) -> RefCounted:
	if has_meta("plain"):
		return null
	var all: Dictionary = get_meta("shapes") if has_meta("shapes") else {}
	var id := n.get_instance_id()
	var key := hash([o.get("p"), o.get("f"), o.get("ng"), o.get("ngc"), o.get("e", {})])
	var c: Array = all.get(id, [])
	if c.is_empty() or int(c[0]) != key:
		var s: RefCounted = (load("res://scripts/core/native.gd") as GDScript).call("make", &"AtrShape")
		if s == null:
			return null
		var rec := ECC.packed(o)
		if s.setup([o["p"], o["f"], o.get("ng", PackedInt32Array()), o.get("ngc", PackedInt32Array()), rec[0], rec[1], rec[2], rec[3]]) != 1:
			return null
		var es: PackedInt32Array = s.edges()
		var keys: Array[Vector2i] = []
		keys.resize(es.size() / 2)
		for i in keys.size():
			keys[i] = Vector2i(es[i * 2], es[i * 2 + 1])
		c = [key, s, keys, null]
		if all.size() > 64:
			all.clear()
		all[id] = c
		set_meta("shapes", all)
	var g := n.global_transform
	if c[3] == null or c[3] != g:
		c[1].place(PackedFloat32Array([g.basis.x.x, g.basis.y.x, g.basis.z.x, g.basis.x.y, g.basis.y.y, g.basis.z.y,
			g.basis.x.z, g.basis.y.z, g.basis.z.z, g.origin.x, g.origin.y, g.origin.z]))
		c[3] = g
	return c[1]


## The edges as `n`'s _shape numbers them.
func _shape_edges(n: Node3D) -> Array:
	return (get_meta("shapes") as Dictionary)[n.get_instance_id()][2]


## The view's camera as AtrShape takes it: [its transform, projection, screen size and near; its place; flat; its axis;
## everything seen (the wireframe mode)].
func _shape_cam() -> Array:
	var cam: Camera3D = ed.view.cam
	var g := cam.get_camera_transform()
	var m := cam.get_camera_projection()
	var v := PackedFloat32Array([g.basis.x.x, g.basis.y.x, g.basis.z.x, g.basis.x.y, g.basis.y.y, g.basis.z.y,
		g.basis.x.z, g.basis.y.z, g.basis.z.z, g.origin.x, g.origin.y, g.origin.z])
	for c in 4:
		for r in 4:
			v.append(m[c][r])
	var s := cam.get_viewport().get_visible_rect().size
	v.append_array([s.x, s.y, cam.near])
	return [v, cam.global_position, cam.projection == Camera3D.PROJECTION_ORTHOGONAL, cam.global_basis.z, _xray()]


## "Hide edges behind geometry" on (ct_view's occlude_on - its meta read here): the shown geometry that can hide what's
## behind it from picking - every visible mesh of the edited objects and their neighbours - as [node, TriangleMesh]
## (each mesh's made once, kept on it while its bounds stay). Off: [] (everything pickable, as drawn - see-through).
## Object `n`'s edges as world points along their curves ({Vector2i edge: PackedVector3Array}; a straight one: its two
## ends) - worked out once and kept (ct's meta "epolys") till its cage, its edges' shapes or its place change: drawing
## and hover picking want them every frame while the view turns (1,140 curved edges were ~40 ms a frame). Ask once
## per object per frame (the key hashes its points and edges).
func edge_polys(n: Node3D, o: Dictionary, wp: PackedVector3Array, g: Transform3D) -> Dictionary:
	var all: Dictionary = get_meta("epolys") if has_meta("epolys") else {}
	var id := n.get_instance_id()
	var key := hash([wp, g, o.get("e", {}), o.get("level", 0)])
	var c: Array = all.get(id, [])
	if not c.is_empty() and int(c[0]) == key:
		return c[1]
	var d := {}
	var es: Dictionary = o["e"]
	for k: Vector2i in ECO.edges(o):
		d[k] = PackedVector3Array([wp[k.x], wp[k.y]]) if not es.has(k) else edge_world(o, k.x, k.y, g)
	if all.size() > 64:
		all.clear()
	all[id] = [key, d]
	set_meta("epolys", all)
	return d


## The viewport in its wireframe mode (mesh_view.view_mode): nothing solid - Edit mode sees and picks through.
func _xray() -> bool:
	return ed != null and ed.view != null and ed.view.has_method("view_mode") and str(ed.view.call("view_mode")) == "wireframe"


func _occluders() -> Array:
	if not bool(get_meta("occlude_on", true)) or _xray():
		return []
	var out: Array = []
	var seen := {}
	for n: Node in edit_nodes():
		var top := n   # (the model's root: up through its layers' nodes - every object of it can hide what's behind)
		while top.get_parent() is Node3D and not (top.get_parent() == ed.view.get("world") if ed.view else false) and top.get_parent().get_parent() != null \
				and top.get_parent() != ed.view.cam.get_parent():
			top = top.get_parent()
		for c in [n] + top.find_children("*", "MeshInstance3D", true, false):
			if not (c is MeshInstance3D) or seen.has(c) or not (c as MeshInstance3D).is_visible_in_tree():
				continue
			seen[c] = true
			var m := (c as MeshInstance3D).mesh
			if m == null:
				continue
			var key := [m.get_aabb(), m.get_surface_count()]
			var tm: Variant = m.get_meta("ct_occ_tm") if m.has_meta("ct_occ_tm") else null
			if tm == null or m.get_meta("ct_occ_key", []) != key:
				tm = m.generate_triangle_mesh()
				m.set_meta("ct_occ_tm", tm)
				m.set_meta("ct_occ_key", key)
			if tm is TriangleMesh:
				out.append([c, tm])
	return out


## World point `w` hidden from the camera by `occ` (_occluders'): something drawn nearer along the line to it.
func _occluded(w: Vector3, occ: Array) -> bool:
	if occ.is_empty():
		return false
	var eye: Vector3 = ed.view.cam.global_position
	var to := w - eye
	var dist := to.length()
	if dist < 1e-6:
		return false
	var eps := maxf(0.002, dist * 0.004)   # (a point on the surface itself - a flat object's - isn't hidden by it)
	for e: Array in occ:
		var n: MeshInstance3D = e[0]
		var inv := n.global_transform.affine_inverse()
		var r: Dictionary = (e[1] as TriangleMesh).intersect_ray(inv * eye, (inv.basis * to).normalized())
		if not r.is_empty() and eye.distance_to(n.global_transform * (r["position"] as Vector3)) < dist - eps:
			return true
	return false


## The faces of `n` turned towards the camera ({face: true}) - what's behind them isn't picked.
func _facing(n: Node3D, wp: PackedVector3Array) -> Dictionary:
	var o := eco_of(n)
	var cam: Camera3D = ed.view.cam
	var eye := cam.global_position
	var out := {}
	var nat := _shape(n, o)
	if nat != null:
		for fi: int in nat.facing(_shape_cam().slice(1)):
			out[fi] = true
		return out
	var xray := _xray()   # (the viewport's wireframe mode: no surfaces - every face seen, its back too)
	var all := ECO.rings(o)   # (quads, then the knife's triangles and n-gons)
	for fi in all.size():
		if xray:
			out[fi] = true
			continue
		var c: PackedInt32Array = all[fi]
		var nn := Vector3.ZERO   # (Newell's normal)
		var mid := Vector3.ZERO
		for j in c.size():
			var a := wp[c[j]]
			var b := wp[c[(j + 1) % c.size()]]
			nn += Vector3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
			mid += a
		mid /= c.size()
		var to := (eye - mid) if not cam.projection == Camera3D.PROJECTION_ORTHOGONAL else cam.global_basis.z
		if nn.dot(to) > 0.0:
			out[fi] = true
	return out


## Face `fi` of `o` as a grid of world points over its patch ((n + 1) x (n + 1) - Coons from its four edges as they
## curve): what it covers on screen, from any side - its outline alone folds over itself seen edge-on (2026-12-12).
static func face_grid(o: Dictionary, fi: int, t: Transform3D, n := 6) -> Array:
	var f: PackedInt32Array = o["f"]
	var p: PackedVector3Array = o["p"]
	var c: Array = []
	var es: Array = []
	for j in 4:
		var a := f[fi * 4 + j]
		var b := f[fi * 4 + (j + 1) % 4]
		c.append(p[a])
		es.append([ECC.of(o, a, b), p[a], p[b]])
	var E := func(j: int, s: float) -> Vector3:
		return ECC.point(es[j][0], es[j][1], es[j][2], s)
	var rows: Array = []
	for vi in n + 1:
		var v := float(vi) / n
		var row := PackedVector3Array()
		for ui in n + 1:
			var u := float(ui) / n
			var q: Vector3 = (1.0 - v) * (E.call(0, u) as Vector3) + v * (E.call(2, 1.0 - u) as Vector3) \
				+ (1.0 - u) * (E.call(3, 1.0 - v) as Vector3) + u * (E.call(1, v) as Vector3) \
				- ((1.0 - u) * (1.0 - v) * (c[0] as Vector3) + u * (1.0 - v) * (c[1] as Vector3) + u * v * (c[2] as Vector3) + (1.0 - u) * v * (c[3] as Vector3))
			row.append(t * q)
		rows.append(row)
	return rows


## Face `fi`'s grids over its patch: a quad's one (face_grid), an n-gon's one a sub-quad round its centre (ec_ngon.gd).
static func face_grids(o: Dictionary, fi: int, t: Transform3D, n := 6) -> Array:
	if fi < ECO.face_count(o):
		return [face_grid(o, fi, t, n)]
	return load("res://scripts/world/ecurve/ec_ngon.gd").grids(o, ECO.ring(o, fi), t, n)


## Edge a-b of `o` as world points along it (SAMPLES + 1; a straight one: its two ends).
static func edge_world(o: Dictionary, a: int, b: int, t: Transform3D) -> PackedVector3Array:
	var p: PackedVector3Array = o["p"]
	var e: Dictionary = ECC.of(o, a, b)
	if int(e.get("k", 0)) == ECO.LINE:
		return PackedVector3Array([t * p[a], t * p[b]])
	var out := PackedVector3Array()
	for i in SAMPLES + 1:
		out.append(t * ECC.point(e, p[a], p[b], float(i) / SAMPLES))
	return out


## What's under `at` of kind `kind` (0 vertex, 1 edge, 2 face, 3 auto: a vertex, else an edge, else a face):
## {node, kind, i (a point / face) or e (Vector2i), world} - {} nothing.
func edit_hit(at: Vector2, kind := -1) -> Dictionary:
	if ed == null or ed.view == null or ed.view.cam == null:
		return {}
	if kind < 0:
		kind = ec_kind
	var best := {}
	var best_d := INF
	var view = ed.view
	var occ := _occluders()
	for n: MeshInstance3D in edit_nodes():
		var o := eco_of(n)
		var nat := _shape(n, o)
		if nat != null:
			var others0: Array = occ.filter(func(e: Array) -> bool: return e[0] != n) if kind >= 2 else []
			for kd: int in ([0, 1, 2] if kind == 3 else [kind]):
				var r: Array = nat.hit(_shape_cam() + [at.x, at.y, kd, POINT_PX if kd == 0 else PICK_PX])
				for i in (r[0] as PackedInt32Array).size():   # (the nearest first: the first one not hidden)
					var d: float = r[2][i] + (1e6 if kd == 2 else 0.0)   # (a face: behind any vertex or edge)
					if d >= best_d:
						break
					if _occluded(r[3][i], others0 if kd == 2 else occ):
						continue
					best_d = d
					best = {"node": n, "kind": kd, "i": r[0][i], "world": r[3][i]} if kd != 1 else {"node": n, "kind": 1, "e": _shape_edges(n)[r[0][i]], "world": r[3][i]}
					break
				if kd < 2 and not best.is_empty():
					return best
			continue
		var wp := world_points(n)
		var facing := _facing(n, wp)
		var seen := {}   # (points / edges on a face turned to us)
		for fi in facing:
			for q in ECO.ring(o, fi):
				seen[q] = true
		if kind == 0 or kind == 3:
			for i in wp.size():
				if view.behind(wp[i]) or (not facing.is_empty() and not seen.has(i)):
					continue
				var d: float = (view.project(wp[i]) as Vector2).distance_to(at)
				if d < POINT_PX and d < best_d and not _occluded(wp[i], occ):
					best_d = d
					best = {"node": n, "kind": 0, "i": i, "world": wp[i]}
			if not best.is_empty():
				return best
		if kind == 1 or kind == 3:
			var polys := edge_polys(n, o, wp, n.global_transform)
			for k: Vector2i in ECO.edges(o):
				if not facing.is_empty() and not (seen.has(k.x) and seen.has(k.y)):
					continue
				var pts: PackedVector3Array = polys[k]
				for s in pts.size() - 1:
					if view.behind(pts[s]) or view.behind(pts[s + 1]):
						continue
					var sa: Vector2 = view.project(pts[s])
					var sb: Vector2 = view.project(pts[s + 1])
					var q := Geometry2D.get_closest_point_to_segment(at, sa, sb)
					var d := q.distance_to(at)
					if d < PICK_PX and d < best_d and not _occluded(pts[s].lerp(pts[s + 1], clampf(sa.distance_to(q) / maxf(sa.distance_to(sb), 1e-6), 0.0, 1.0)), occ):
						best_d = d
						best = {"node": n, "kind": 1, "e": k, "world": pts[s].lerp(pts[s + 1], clampf(sa.distance_to(q) / maxf(sa.distance_to(sb), 1e-6), 0.0, 1.0))}
			if not best.is_empty():
				return best
		if kind == 2 or kind == 3:
			var eye: Vector3 = view.cam.global_position
			var others: Array = occ.filter(func(e: Array) -> bool: return e[0] != n)   # (its own surface: the nearest face wins below)
			var xf := n.global_transform
			for fi in ECO.all_faces(o):
				if not facing.is_empty() and not facing.has(fi):
					continue
				# (the face as drawn: the grid over its curved patch - a click in any of its little triangles; its middle the
				# patch's own: a quarter of a 4-arc ring has its corners' middle inside the jar - never picked, 2026-12-12;
				# an n-gon: a grid for each of its sub-quads, its middle their shared corner)
				var grs := face_grids(o, fi, xf, 4)
				var ok := true
				var inside := false
				for gr: Array in grs:
					var sg: Array = []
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
						break
					for vi in sg.size() - 1:
						for ui in (sg[0] as PackedVector2Array).size() - 1:
							var a2: Vector2 = sg[vi][ui]
							var b2: Vector2 = sg[vi][ui + 1]
							var c2: Vector2 = sg[vi + 1][ui + 1]
							var d2: Vector2 = sg[vi + 1][ui]
							if Geometry2D.point_is_inside_triangle(at, a2, b2, c2) or Geometry2D.point_is_inside_triangle(at, a2, c2, d2):
								inside = true
								break
						if inside:
							break
					if inside:
						break
				var mid: Vector3 = grs[0][2][2] if grs.size() == 1 else grs[0][4][4]
				if not ok or not inside or _occluded(mid, others):
					continue
				var d := eye.distance_to(mid) + 1e6   # (behind any vertex or edge hit: those won above)
				if d < best_d:
					best_d = d
					best = {"node": n, "kind": 2, "i": fi, "world": mid}
	return best


## Is what `h` points at selected?
func hit_selected(h: Dictionary) -> bool:
	if h.is_empty():
		return false
	var s := sel_of(h["node"])
	match int(h["kind"]):
		# (itself picked - not merely a corner or side of a picked face: a press on it then moves it alone; the user,
		# 2026-12-18: "I click on a vertex, it moves the vertex ... it doesn't matter what I already have selected")
		0:
			return int(h["i"]) in (s["p"] as PackedInt32Array)
		1:
			var k: Vector2i = h["e"]
			return (s["e"] as Array).has(k) or (s["e"] as Array).has(Vector2i(k.y, k.x))
		2:
			return int(h["i"]) in (s["f"] as PackedInt32Array)
	return false


## A click in Edit mode on `h` (edit_hit's): it alone selected; `add` (Shift): added, or taken off when it was.
## `loop` (Alt): the edge loop through an edge (vertex select: its points; face select: the ring of faces across it).
func edit_click(h: Dictionary, add := false, loop := false) -> void:
	if h.is_empty():
		if not add:
			clear_sel()
			_after_select()
		return
	var n: Node = h["node"]
	if not add:
		clear_sel()
	var s := sel_of(n)
	var P: PackedInt32Array = PackedInt32Array(s["p"])
	var E: Array = (s["e"] as Array).duplicate()
	var F: PackedInt32Array = PackedInt32Array(s["f"])
	var U: GDScript = load(OPS + "op_util.gd")
	var o := eco_of(n)
	match int(h["kind"]):
		0:
			var i := int(h["i"])
			if add and i in P:
				P.remove_at(P.find(i))
			elif not i in P:
				P.append(i)
		1:
			var k: Vector2i = h["e"]
			var ks: Array = [k]
			if loop:
				var lp: Dictionary = U.edge_loop(o, k.x, k.y)
				var pts: PackedInt32Array = lp["pts"]
				ks = []
				for j in pts.size() - (0 if bool(lp["closed"]) else 1):
					ks.append(ECO.ekey(pts[j], pts[(j + 1) % pts.size()]))
				if ec_kind == 0:
					for q in pts:
						if not q in P:
							P.append(q)
					ks = []
				elif ec_kind == 2:
					for fi: int in (U.ring(o, k)["faces"] as Dictionary):
						if not fi in F:
							F.append(fi)
					ks = []
			for kk in ks:
				if add and not loop and E.has(kk):
					E.erase(kk)
				elif not E.has(kk):
					E.append(kk)
		2:
			var fi := int(h["i"])
			if add and fi in F:
				F.remove_at(F.find(fi))
			elif not fi in F:
				F.append(fi)
	set_sel(n, {"p": P, "e": E, "f": F})
	_after_select()


## (the right-click menu's Select loop / Select ring - the user, 2026-12-10) Each selected edge's whole edge loop (`ring`
## false - along it, through the vertices) or edge ring (true - across the quads, each one's opposite side) added to
## the selection.
func select_loop_ring(ring := false) -> void:
	var U: GDScript = load(OPS + "op_util.gd")
	var n_got := 0
	for n in edit_nodes():
		var o := eco_of(n)
		var s := sel_of(n)
		var E: Array = (s["e"] as Array).duplicate()
		for k: Vector2i in (s["e"] as Array):
			var ks: Array = []
			if ring:
				ks = (U.ring(o, k)["dir"] as Dictionary).keys()
			else:
				var lp: Dictionary = U.edge_loop(o, k.x, k.y)
				var pts: PackedInt32Array = lp["pts"]
				for j in pts.size() - (0 if bool(lp["closed"]) else 1):
					ks.append(ECO.ekey(pts[j], pts[(j + 1) % pts.size()]))
			for kk in ks:
				if not E.has(kk):
					E.append(kk)
		n_got += E.size()
		set_sel(n, {"p": PackedInt32Array(s["p"]), "e": E, "f": PackedInt32Array(s["f"])})
	_after_select()
	if ed:
		ed._say("%s: %d edge%s selected." % ["Ring" if ring else "Loop", n_got, "" if n_got == 1 else "s"])


## The elements of the select mode inside screen rectangle `r` selected (`add`: added to the selection). Only what's
## turned to the camera.
func box_select(r: Rect2, add := false) -> void:
	if not add:
		clear_sel()
	var view = ed.view
	var occ := _occluders()
	for n: MeshInstance3D in edit_nodes():
		var o := eco_of(n)
		var wp := world_points(n)
		var inside := {}
		var nat := _shape(n, o)
		if nat != null:
			for i: int in nat.box(_shape_cam() + [r.position.x, r.position.y, r.end.x, r.end.y]):
				if not _occluded(wp[i], occ):
					inside[i] = true
		var facing := _facing(n, wp) if nat == null else {}
		var seen := {}
		for fi in facing:
			for q in ECO.ring(o, fi):
				seen[q] = true
		for i in (wp.size() if nat == null else 0):
			if not view.behind(wp[i]) and r.has_point(view.project(wp[i])) and (facing.is_empty() or seen.has(i)) and not _occluded(wp[i], occ):
				inside[i] = true
		var s := sel_of(n)
		var P := PackedInt32Array(s["p"])
		var E: Array = (s["e"] as Array).duplicate()
		var F := PackedInt32Array(s["f"])
		match ec_kind:
			1:
				for k: Vector2i in ECO.edges(o):
					if inside.has(k.x) and inside.has(k.y) and not E.has(k):
						E.append(k)
			2:
				var all := ECO.rings(o)
				for fi in all.size():
					var every := true
					for q in (all[fi] as PackedInt32Array):
						every = every and inside.has(q)
					if every and not fi in F:
						F.append(fi)
			_:
				for i in inside:
					if not int(i) in P:
						P.append(int(i))
		set_sel(n, {"p": P, "e": E, "f": F})
	_after_select()


## A: everything of the select mode in the edited objects (`on`), or nothing (Alt+A).
func edit_select_all(on: bool) -> void:
	if not ec_edit:
		return
	clear_sel()
	if on:
		for n in edit_nodes():
			var o := eco_of(n)
			match ec_kind:
				1:
					set_sel(n, {"p": PackedInt32Array(), "e": ECO.edges(o), "f": PackedInt32Array()})
				2:
					var F := PackedInt32Array()
					for fi in ECO.all_faces(o):
						F.append(fi)
					set_sel(n, {"p": PackedInt32Array(), "e": [], "f": F})
				_:
					var P := PackedInt32Array()
					for i in (o["p"] as PackedVector3Array).size():
						P.append(i)
					set_sel(n, {"p": P, "e": [], "f": PackedInt32Array()})
	_after_select()


## The selected faces of `n` (op_util faces_of: the selected ones, else those with every corner selected).
func faces_selected(n: Node) -> PackedInt32Array:
	return load(OPS + "op_util.gd").any_faces_of(eco_of(n), sel_of(n))   # (the knife's triangles and n-gons too)


func _after_select() -> void:
	_refresh_panel()
	if layer:
		layer.queue_redraw()
	if ed:
		ed.call_deferred("_sync_gizmo")


# --- Bezier handles (a freestyle vertex's - ops/vertex_type.gd) ---------------------------------------------------

## The handles at `n`'s picked vertices to drag: each Bezier edge's (not auto-smooth) control at that vertex -
## [{node, v, nb (the edge's other end), world}].
func edit_handles(n: Node3D) -> Array:
	var out: Array = []
	if not is_eco(n):
		return out
	var o := eco_of(n)
	var pts := sel_points(n)
	if pts.is_empty() or pts.size() > 64:
		return out
	var pe: Array = ECO.adj(o)["point_edges"]
	var t := n.global_transform
	for v in pts:
		for nb in (pe[v] as PackedInt32Array):
			var e := ECO.edge(o, v, nb)
			if int(e["k"]) != ECO.BEZIER or int(e["s"]) & ECO.AUTO or (e["c"] as PackedVector3Array).size() < 2:
				continue
			if not int(e["s"]) & (8 if v < nb else 16):
				continue   # (not made Freestyle at this end - vertex_type.gd's FREE_LO / FREE_HI: smooth or sharp, no handle)
			out.append({"node": n, "v": v, "nb": nb, "world": t * (e["c"] as PackedVector3Array)[0]})
	return out


## The handle under `at` (within HANDLE_PX) - {} none.
func handle_hit(at: Vector2) -> Dictionary:
	if not ec_edit or not (ec_kind == 0 or ec_kind == 3):
		return {}
	var best := {}
	var bd := HANDLE_PX
	for n in edit_nodes():
		for h: Dictionary in edit_handles(n):
			if ed.view.behind(h["world"]):
				continue
			var d: float = ed.view.project(h["world"]).distance_to(at)
			if d < bd:
				bd = d
				best = h
	return best
