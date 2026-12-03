extends TestCase
## Shared by the Curve modeling tests (test_curve_*.gd): the editor opened and closed, curves and solids made
## the quick way, the overview's rows, the mouse.

const ECurvesAt := preload("res://tests/ecurves_at.gd")   # (ECurves: Morpheas's modelling)
const CT := preload("res://scripts/editor/mesh/curve_tools.gd")
const Shapes := preload("res://scripts/editor/mesh/shapes.gd")


func _editor() -> Control:
	var ed: Control = ECurvesAt.open(tree)
	# (these tests click on solids' edges, vertices and faces: Edit mode, Auto select - a click picks a vertex, again its
	# edge, a face, the solid - on every solid; test_curve_modes tests Object / Edit mode themselves)
	ed.curve_tools.ec_edit = true
	ed.curve_tools.ec_kind = 3
	await tree.process_frame
	await tree.process_frame
	return ed


func _done(ed: Control) -> void:
	ed.queue_free()
	await tree.process_frame


static func _rect(w: float, d: float, ccw := true) -> Dictionary:
	var k := PackedVector3Array([Vector3(0, 0, 0), Vector3(w, 0, 0), Vector3(w, 0, d), Vector3(0, 0, d)])
	if not ccw:
		k.reverse()
	return {"kind": "line", "ctrl": k, "closed": true, "n": Vector3.UP}


static func _circle(c: Vector3, r: float, n := Vector3.UP) -> Dictionary:
	var start := Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.BACK
	return {"kind": "circle", "ctrl": PackedVector3Array([c, c + start * r]), "closed": true, "n": n}


func _closed_solid(m: ArrayMesh, what: String, want_vol: float, tol: float) -> void:
	check(m != null, what + ": made")
	if m == null:
		return
	check(Shapes.open_edges(m) == 0, what + ": closed (%d open edges)" % Shapes.open_edges(m))
	var v := Shapes.volume(m)
	check(v > 0.0, what + ": facing out (volume %.4f)" % v)
	check(absf(v - want_vol) <= want_vol * tol, what + ": volume %.4f, about %.4f" % [v, want_vol])


func _vol(p: MeshInstance3D) -> float:
	return Shapes.volume(p.mesh)


static func _area(cs: Array) -> float:
	# (outlines plus, holes minus: by winding about the first's normal)
	var n: Vector3 = cs[0]["n"]
	var a := 0.0
	for c in cs:
		a += CT._winding(CT.sample(c), n) * 0.5 * signf(1.0)
	return a


## The farthest a curve's drawn points stray from the nearest of the given circles ([centre, r]...).
static func _off_circles(c: Dictionary, circles: Array) -> float:
	var worst := 0.0
	for q in CT.sample(c):
		var d := INF
		for ci in circles:
			d = minf(d, absf(q.distance_to(ci[0]) - float(ci[1])))
		worst = maxf(worst, d)
	return worst


func _key(ct, code: int, uni := 0) -> bool:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = code
	e.unicode = uni
	return ct.key(e)


func _type(ct, text: String) -> void:
	for ch in text:
		_key(ct, KEY_NONE, ch.unicode_at(0))


func _tree_items(t: Tree) -> Array:
	var out := []
	var stack := [t.get_root()]
	while not stack.is_empty():
		var it: TreeItem = stack.pop_back()
		if it == null:
			continue
		out.append(it)
		for c in it.get_children():
			stack.append(c)
	return out


func _menu_pick(ct, pm: PopupMenu, text: String) -> bool:
	# (an item by its text - in the menu or a submenu)
	for i in pm.item_count:
		if pm.get_item_text(i) == text:
			ct._menu_act(pm.get_item_id(i))
			return true
		var sub := pm.get_item_submenu_node(i)
		if sub:
			for j in sub.item_count:
				if sub.get_item_text(j) == text:
					ct._menu_act(sub.get_item_id(j))
					return true
	return false


## Types `text` into tree `t`'s open row editor (its own LineEdit) and presses Enter.
func _type_in(t: Tree, text: String) -> bool:
	var todo: Array = [t]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		if n is LineEdit and n.is_visible_in_tree():
			(n as LineEdit).text = text
			(n as LineEdit).text_submitted.emit(text)
			return true
		todo.append_array(n.get_children(true))
	return false


func _tri_rows(t: PackedInt32Array) -> Array:
	var out := []
	for i in range(0, t.size(), 3):
		out.append([t[i], t[i + 1], t[i + 2]])
	return out


func _block_with_side_point(ed: Control) -> Array:
	# a block 1 x 1 x 1 baked; its standing corner edge at (1, 1) given a point halfway up (on it)
	var ct = ed.curve_tools
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	var blk: MeshInstance3D = ct.make_part("extrude", 1.0)
	ed.select_part(blk)
	check(ct.bake_solid(blk), "baked")
	var side := -1
	for i in ct.curves.size():
		var k: PackedVector3Array = ct.curves[i]["ctrl"]
		if k.size() == 2 and absf(k[0].x - k[1].x) < 1e-4 and absf(k[0].z - k[1].z) < 1e-4 and k[0].distance_to(Vector3(1, k[0].y, 1)) < 1e-4:
			side = i
	if side < 0:
		return [blk, -1]
	var before: Array = ct._state()
	var k: PackedVector3Array = ct.curves[side]["ctrl"]
	k.insert(1, (k[0] + k[1]) * 0.5)
	ct.curves[side]["ctrl"] = k
	ct._changed("Insert edge vertex", before)
	ct._rebase_holding([int(ct.curves[side]["id"])])
	return [blk, side]


static func _mesh_pts(p: MeshInstance3D) -> PackedVector3Array:
	var spec: Dictionary = p.get_meta("curve_solid")
	var mv: Array = spec["mesh"]["v"]
	var v := PackedVector3Array()
	for i in range(0, mv.size(), 3):
		v.append(Vector3(mv[i], mv[i + 1], mv[i + 2]))
	return v


## An open tube between two heights, quads round it (outward), in material `mat`.
func _tube(y0: float, y1: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 24
	var rows := 5
	for r in rows:
		for k in n:
			var a0 := TAU * k / n
			var a1 := TAU * (k + 1) / n
			var ya := lerpf(y0, y1, float(r) / rows)
			var yb := lerpf(y0, y1, float(r + 1) / rows)
			var p00 := Vector3(cos(a0) * 0.3, ya, sin(a0) * 0.3)
			var p10 := Vector3(cos(a1) * 0.3, ya, sin(a1) * 0.3)
			var p01 := Vector3(cos(a0) * 0.3, yb, sin(a0) * 0.3)
			var p11 := Vector3(cos(a1) * 0.3, yb, sin(a1) * 0.3)
			for q in [p00, p01, p11, p00, p11, p10]:
				st.set_normal(Vector3(q.x, 0, q.z).normalized())
				st.add_vertex(q)
	st.index()
	var m := st.commit()
	m.surface_set_material(0, mat)
	return m


func _mouse_btn(pos: Vector2, pressed: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = pos
	return e


## (bakes' topology) The baked solid's quads: [faces, lone triangles, open edges, dense].
func _quad_stats(blk: MeshInstance3D) -> Array:
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	var sp: Dictionary = blk.get_meta("curve_solid")
	var flat: Array = sp["mesh"]["v"]
	var v := PackedVector3Array()
	for i in range(0, flat.size(), 3):
		v.append(Vector3(flat[i], flat[i + 1], flat[i + 2]))
	var t := PackedInt32Array(sp["mesh"]["t"])
	var faces: Array = EN._pair_faces(v, t, sp["fv"])
	var lone := 0
	for f in faces:
		if (f as Array).size() == 3:
			lone += 1
	return [faces.size(), lone, EN._open_edges(t), int(sp.get("dense", 0))]


## A new model with one block extruded `h` from a 1 m square (curve 0, selected).
func _block(ed: Control, ct: Node, h := 1.0) -> MeshInstance3D:
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	return ct.make_part("extrude", h)


## Part `bx` made an ECurve object (convert_parts), waited for (600 frames at most): it has its
## "curve_solid" then, or "ecurve_failed".
func _convert_and_wait(ct: Node, bx: MeshInstance3D) -> void:
	bx.remove_meta("mesh_object")   # (a mesh primitive: a mesh object - made a solid when asked, as here)
	ct.convert_parts([bx])
	for k in 600:
		if bx.has_meta("curve_solid") or bx.has_meta("ecurve_failed"):
			break
		await tree.process_frame


## The face (of a baked solid's faces `fs` - _faces_of) whose first triangle lies all at the top (y = 1): -1, none.
static func _top_face(fs: Dictionary) -> int:
	var v: PackedVector3Array = fs["v"]
	var t: PackedInt32Array = fs["t"]
	for ti in t.size() / 3:
		if v[t[ti * 3]].y > 0.999 and v[t[ti * 3 + 1]].y > 0.999 and v[t[ti * 3 + 2]].y > 0.999:
			return (fs["face"] as PackedInt32Array)[ti]
	return -1




## (bakes of cut shapes) Solid `cutter` cut out of `target` - a Boolean modifier (Difference) on it, worked out - and
## that result made `target`'s own mesh, the modifier and the cutter gone: what a live cut step used to hand the bake
## (the bake reads a solid's own mesh; a modifier stays a modifier). Baked right after - its recipe would make it
## again. False: the cut didn't work out.
func _cut_into(ed: Control, ct: Node, target: MeshInstance3D, cutter: MeshInstance3D) -> bool:
	if not ed.boolean("difference", target, cutter, true):
		return false
	var r := ed.mods.result_of(target) as ArrayMesh
	if r == null or r == target.mesh:
		return false
	ed.mods.remove(target, 0)
	ed.select_part(cutter)
	ed.delete_part()
	target.mesh = CT.auto_smooth(r)
	return true
