extends "res://tests/curve_case.gd"
## ECurve objects: models' solids converted to edges, auto join, merge by distance, bones, mirror and
## symmetry, weapons and the T-pose, manual vertices, the knife on converted solids, quad layouts.
## (Shared helpers: tests/curve_case.gd.)


func test_ecurve_objects() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	# a plain mesh solid (a box part) made an ECurve object in the background: its edges traced
	var bx: MeshInstance3D = ed.add_primitive("box")
	check(not bx.has_meta("curve_solid"), "a plain mesh to start with")
	await _convert_and_wait(ct, bx)
	check(bx.has_meta("curve_solid"), "made an ECurve object (%s)" % bx.get_meta("ecurve_failed", ""))
	if bx.has_meta("curve_solid"):
		var spec: Dictionary = bx.get_meta("curve_solid")
		check(str(spec["kind"]) == "edges" and (spec["ids"] as Array).size() >= 6, "its edges: curves (%d)" % (spec["ids"] as Array).size())
		var v := Shapes.volume(bx.mesh)
		check(absf(v - 1.0) < 0.05, "the same shape (volume %.3f)" % v)
		check(bx.mesh.get_surface_count() == 1, "one surface")
	# associated with bones: kept with its recipe (bound as it's saved)
	# (no character here: the association needs a rig - checked by the menu's state elsewhere)
	# the Primitives tab: the ECurve primitives; the variants browser under the models
	ed.set_left_tab("shapes")
	var pl: ItemList = (ed.get_meta("prims") as Node).find_child("Primitives", true, false)
	check(pl.item_count == ct.CURVE_PRIMS.size(), "the primitives browser")
	var n0: int = ed.parts().size()
	pl.item_activated.emit(0)
	check(ed.parts().size() == n0 + 1, "double-click: added")
	check(ed._can_drop_shape(Vector2.ZERO, {"ecurve_prim": "sphere"}) and ed._can_drop_shape(Vector2.ZERO, {"ecurve_model": "res://models/test_curve_modeling.glb"}), "the view takes a dragged primitive or object")
	ed.fill_variant_browser("res://art/pirate_3d/pirate.glb")
	var vb: ItemList = ed.get_meta("variant_browser")
	check(vb.item_count >= 1 and vb.get_item_text(0).contains("original"), "the variants: the original first")
	# an ECurve object dropped in: added in a collection of its own
	var g: Node3D = ed.add_model_into("res://models/test_curve_modeling.glb", Vector3(2, 0, 0), true)
	check(g != null and ct.is_group(g) and g.get_child_count() >= 1, "dropped in: a collection of its solids")
	check(g.position.distance_to(Vector3(2, 0, 0)) < 1e-4, "where it was dropped")
	# no mesh editing: Tab does nothing, the menu has no edit mode
	var tab := InputEventKey.new()
	tab.pressed = true
	tab.keycode = KEY_TAB
	ed._unhandled_key_input(tab)
	check(ed.mode == "object", "Tab: no edit mode")
	var m: PopupPanel = ed.menu(Vector2(5, 5))
	check(m.find_child("Menu_Edit mode".validate_node_name(), true, false) == null, "the menu: no edit mode")
	m.hide()
	await _done(ed)


## An object dragged over the view: a marker where it'll land (on the surface under the pointer), its
## bounds once read; dropped: added there at once from that read; the drag over: the marker gone.
func test_drop_marker_shows_where() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var box: MeshInstance3D = ct.add_curve_primitive("box", Vector3(0, 0.5, 0))
	ed.view.frame(box.global_transform * box.get_aabb())
	await tree.process_frame
	var at: Vector2 = ed.view.project(box.global_transform * box.get_aabb().get_center())
	var data := {"ecurve_model": "res://models/test_curve_modeling.glb"}
	check(ed._can_drop_shape(at, data), "the view takes it")
	var mk: Node3D = ed.get_meta("drop_marker")
	var ring: MeshInstance3D = mk.get_node("Ring")
	var hit: Array = ed.shape_tools.drop_hit(at)
	check(mk.visible and ring.global_position.distance_to(hit[0]) < 1e-4, "the marker where it'll land")
	check((hit[0] as Vector3).distance_to(ed.shape_tools.drop_point(at)) < 1e-6, "the same point the drop uses")
	check(box.get_aabb().grow(0.01).has_point(box.global_transform.affine_inverse() * (hit[0] as Vector3)), "on the solid under the pointer")
	check((ring.global_basis.y.normalized()).dot(hit[1]) > 0.99, "lying on its surface")
	var bx: MeshInstance3D = mk.get_node("Bounds")
	for i in patience(200):   # (a wait: longer under load)
		ed._can_drop_shape(at, data)
		if bx.visible:
			break
		await tree.process_frame
	check(bx.visible and bx.mesh != null, "its bounds shown once read")
	var n0: int = ed.parts().size()
	ed._drop_shape(at, data)
	check(ed.parts().size() > n0 and not ed.has_meta("drop_job"), "dropped: added at once (read while dragged)")
	check(not mk.visible, "the drag over: the marker gone")
	# a primitive: the ring only
	ed._can_drop_shape(at, {"ecurve_prim": "sphere"})
	check(mk.visible and not bx.visible, "a primitive: the ring, no bounds")
	await tree.process_frame
	check(not mk.visible, "not dragging: hidden")
	await _done(ed)


## Two solids meeting along an edge (two halves of a tube, each its own material): converted, they're
## joined by themselves - one solid, the shared edge once, welded with no gap, quads kept, both materials;
## Auto join finds nothing more; undo puts the two back.
func test_auto_join_after_converting() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color.RED
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color.GRAY
	var parts := []
	for half in [[0.0, 0.4, red, "Low"], [0.4, 0.8, grey, "High"]]:
		var mi := MeshInstance3D.new()
		mi.name = half[3]
		mi.mesh = _tube(half[0], half[1], half[2])
		ed.model.add_child(mi)
		parts.append(mi)
	ed._fill_parts()
	ct.convert_parts(parts)
	for k in patience(1200):   # (a wait: longer under load)
		if not ct._converting() and not ct.has_meta("join_after") and not ct.has_meta("join_job") and ed.parts().size() == 1:
			break
		await tree.process_frame
	check_eq(ed.parts().size(), 1, "the two halves joined into one solid")
	if ed.parts().size() != 1:
		await _done(ed)
		return
	var p: MeshInstance3D = ed.parts()[0]
	var sp: Dictionary = p.get_meta("curve_solid")
	check(str(sp["kind"]) == "edges" and int(sp.get("joined", 0)) == 2, "an ECurve object made of both")
	check_eq((sp["ids"] as Array).size(), 3, "three edges: the bottom, the top, the shared one once")
	# no gap: the only open sides are the tube's two ends
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	var t := PackedInt32Array(sp["mesh"]["t"])
	var mv: Array = sp["mesh"]["v"]
	var v := PackedVector3Array()
	for i in range(0, mv.size(), 3):
		v.append(Vector3(mv[i], mv[i + 1], mv[i + 2]))
	var AJ: GDScript = load("res://scripts/editor/mesh/auto_join.gd")
	var open: Dictionary = AJ.open_sides(Array(t))
	var at_seam := 0
	for k in open:
		if absf(v[k.x].y - 0.4) < 0.05 or absf(v[k.y].y - 0.4) < 0.05:
			at_seam += 1
	check(open.size() > 0 and at_seam == 0, "open only at its two ends - nothing open at the seam (%d of %d)" % [at_seam, open.size()])
	# quads kept
	var fs: Array = EN._pair_faces(v, t, sp["fv"])
	var quads := fs.filter(func(f): return (f as Array).size() == 4).size()
	check(quads >= fs.size() * 0.9, "quads (%d of %d faces)" % [quads, fs.size()])
	# both materials: a surface each, each in its own half
	for i in 10:
		await tree.process_frame
	check_eq(p.mesh.get_surface_count(), 2, "a surface a material")
	if p.mesh.get_surface_count() == 2:
		var ys := []
		for si in 2:
			var sv: PackedVector3Array = p.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
			var sum := 0.0
			for q in sv:
				sum += q.y
			ys.append([p.mesh.surface_get_material(si), sum / maxf(sv.size(), 1)])
		var low = ys[0] if float(ys[0][1]) < float(ys[1][1]) else ys[1]
		var high = ys[1] if low == ys[0] else ys[0]
		check(low[0] == red and high[0] == grey, "each half its own material still")
		# no shading seam: the normals either side of the weld the same
		var worst := 0.0
		var na: Array = p.mesh.surface_get_arrays(0)
		var nb: Array = p.mesh.surface_get_arrays(1)
		for i in (na[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			var q: Vector3 = na[Mesh.ARRAY_VERTEX][i]
			if absf(q.y - 0.4) > 1e-4:
				continue
			for j in (nb[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
				if (nb[Mesh.ARRAY_VERTEX][j] as Vector3).distance_to(q) < 1e-5:
					worst = maxf(worst, rad_to_deg((na[Mesh.ARRAY_NORMAL][i] as Vector3).angle_to(nb[Mesh.ARRAY_NORMAL][j])))
		check(worst < 1.0, "smooth across the weld (normals differ %.2f deg)" % worst)
	check(not ct.auto_join([], true), "nothing more to join (one solid)")
	# undo: the two again
	ed.undo()
	check_eq(ed.parts().size(), 2, "undo: the two solids back")
	ed.redo()
	check_eq(ed.parts().size(), 1, "redo: one again")
	await _done(ed)


## Merge by distance: two vertices of one edge within the merge distance - one dissolved; two edges'
## ends within it - moved together, so they meet; vertices farther apart left alone; one undo step.
func test_merge_by_distance() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	var a: Dictionary = ct._fresh({"kind": "line", "ctrl": PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(1.0004, 0, 0), Vector3(2, 0, 0)]), "closed": false, "n": Vector3.UP})
	var b: Dictionary = ct._fresh({"kind": "line", "ctrl": PackedVector3Array([Vector3(2.0006, 0, 0.0002), Vector3(3, 0, 1)]), "closed": false, "n": Vector3.UP})
	ct.curves = [a, b]
	ct.set_merge_dist(0.001)
	var n: int = ct.merge_by_distance()
	check_eq(n, 2, "two merged: one dissolved, one pair welded")
	var ka: PackedVector3Array = ct.curves[0]["ctrl"]
	var kb: PackedVector3Array = ct.curves[1]["ctrl"]
	check_eq(ka.size(), 3, "the close pair on one edge: one point now")
	check(ka[ka.size() - 1].distance_to(kb[0]) < 1e-6, "the two edges' ends in one place")
	check(ka[0] == Vector3.ZERO and kb[1] == Vector3(3, 0, 1), "points farther apart left where they were")
	check_eq(ct.merge_by_distance(), 0, "nothing left to merge")
	ed.undo()
	check_eq((ct.curves[0]["ctrl"] as PackedVector3Array).size(), 4, "undo: as it was")
	await _done(ed)


func test_ecurve_solid_bones() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	check(ed.open_now("res://art/pirate_3d/pirate.glb"), "the pirate opens")
	var p: MeshInstance3D = ct.add_curve_primitive("box", Vector3(0, 1.2, 0))
	ed.select_part(p)
	check(p.has_meta("curve_solid") and str((p.get_meta("curve_solid") as Dictionary).get("bone", "")) == "auto", "added to a character: associated with its bones at once, still an ECurve object")
	var sp0: Dictionary = (p.get_meta("curve_solid") as Dictionary).duplicate()
	sp0.erase("bone")
	p.set_meta("curve_solid", sp0)
	check(ed.bind_part(p), "bound")
	check(str((p.get_meta("curve_solid") as Dictionary).get("bone", "")) == "auto", "an ECurve object: associated with its nearest bones, kept with its recipe")
	check(p.skin == null and p.has_meta("curve_solid"), "its mesh still its own (edits stay free)")
	ed.undo()
	check(not (p.get_meta("curve_solid") as Dictionary).has("bone"), "undo: not associated")
	ed.redo()
	# as it's saved: bound for the write, then back
	var boned: Array = ed._apply_bone_links()
	check(boned.size() == 1 and p.skin != null, "saving: bound to the bones (skinned)")
	for b in boned:
		ed._set_bind_state(b[0], b[1])
	check(p.skin == null and p.has_meta("curve_solid"), "and back as it was")
	await _done(ed)


func test_ecurve_mirror_solid() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	var p: MeshInstance3D = ct.add_curve_primitive("box", Vector3(1, 0, 0))
	p.name = "Fore L Armor"
	ed.select_part(p)
	var n0: int = ed.parts().size()
	var c0: int = ct.curves.size()
	check(not ct._mirror_targets().is_empty(), "a solid selected: Mirror solid offered")
	ct.mirror_solids(0)
	check(ed.parts().size() == n0 + 1, "a mirrored copy added (%d solids)" % ed.parts().size())
	var d: MeshInstance3D = null
	for q in ed.parts():
		if q != p:
			d = q
	check(d != null and str(d.name) == "Fore R Armor", "named for the other side (%s)" % (d.name if d else "none"))
	check(d != null and absf(d.global_transform.origin.x + p.global_transform.origin.x) < 1e-4, "on the other side of X")
	check(d != null and d.global_transform.basis.determinant() < 0.0, "mirrored, not just moved")
	check(ct.curves.size() == c0 * 2, "its own edges (%d -> %d)" % [c0, ct.curves.size()])
	var a_ids: Array = ct.spec_ids(p.get_meta("curve_solid"))
	var b_ids: Array = ct.spec_ids(d.get_meta("curve_solid")) if d else []
	var shared := a_ids.filter(func(x): return x in b_ids)
	check(shared.is_empty() and not b_ids.is_empty(), "no edge shared between them")
	check(CT._side_swap("upper_arm.L") == "upper_arm.R" and CT._side_swap("Left Hand") == "Right Hand" and CT._side_swap("Lamp") == "Lamp", "sides swapped in names, not inside words")
	ed.undo()
	check(ed.parts().size() == n0 and ct.curves.size() == c0, "undo: gone, its edges too")
	await _done(ed)


func test_ecurve_symmetry_drag() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve({"kind": "line", "ctrl": PackedVector3Array([Vector3(0.5, 0, 0), Vector3(0.5, 1, 0)]), "closed": false, "n": Vector3.BACK})
	ct.add_curve({"kind": "line", "ctrl": PackedVector3Array([Vector3(-0.5, 0, 0), Vector3(-0.5, 1, 0)]), "closed": false, "n": Vector3.BACK})
	ct.add_curve({"kind": "line", "ctrl": PackedVector3Array([Vector3(0, 0.5, 0), Vector3(0, 0.5, 1)]), "closed": false, "n": Vector3.UP})
	ed.sym[0] = true
	var tw: Array = ct._find_twins([[0, 0], [2, 0]])
	check(tw.size() == 2, "each dragged vertex's twin found (%d)" % tw.size())
	check(tw.size() == 2 and int(tw[0][0]) == 1 and int(tw[0][1]) == 0 and not tw[0][4], "the mirror image's vertex on the other edge")
	check(tw.size() == 2 and bool(tw[1][4]), "a vertex on the plane: its own twin")
	ct._drag = {"handle": [0, 0], "multi": [[2, 0]]}
	var k0: PackedVector3Array = ct.curves[0]["ctrl"]
	k0[0] = Vector3(0.7, 0.1, 0.2)
	ct.curves[0]["ctrl"] = k0
	var k2: PackedVector3Array = ct.curves[2]["ctrl"]
	k2[0] = Vector3(0.3, 0.6, 0)
	ct.curves[2]["ctrl"] = k2
	ct._move_twins(tw)
	var m: Vector3 = (ct.curves[1]["ctrl"] as PackedVector3Array)[0]
	check(m.distance_to(Vector3(-0.7, 0.1, 0.2)) < 1e-5, "the twin follows, mirrored (%s)" % m)
	var on: Vector3 = (ct.curves[2]["ctrl"] as PackedVector3Array)[0]
	check(absf(on.x) < 1e-6 and absf(on.y - 0.6) < 1e-5, "the vertex on the plane stays on it (%s)" % on)
	ct._drag = {}
	ed.sym[0] = false
	check(ct.sym_items().size() == 6, "the symmetry tools in the menu: X / Y / Z, mirror across each")
	await _done(ed)


func test_ecurve_weapons_and_tpose() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	check(ed.open_now("res://art/pirate_3d/pirate.glb"), "the pirate opens")
	var sk: Skeleton3D = ed.model.find_children("*", "Skeleton3D", true, false)[0]
	var arm := ""
	for b in sk.get_bone_count():
		if ed.TPose._is_arm(sk.get_bone_name(b)) and sk.get_bone_name(b).to_lower().contains("upper"):
			arm = sk.get_bone_name(b)
			break
	check(arm != "", "an arm bone (%s)" % arm)
	var sleeve: MeshInstance3D = ct.add_curve_primitive("box", Vector3(0.4, 1.4, 0))
	var sp: Dictionary = (sleeve.get_meta("curve_solid") as Dictionary).duplicate()
	sp["bone_name"] = arm
	sleeve.set_meta("curve_solid", sp)
	var gun: MeshInstance3D = ct.add_curve_primitive("box", Vector3(0.6, 1.0, 0))
	var gp: Dictionary = (gun.get_meta("curve_solid") as Dictionary).duplicate()
	gp["bone_name"] = "Gun"
	gun.set_meta("curve_solid", gp)
	check(ed._whole_weapon(gun) and not ed._whole_weapon(sleeve), "a solid moving with the gun's bone is a weapon")
	ed.set_weapons(false)
	check(not gun.visible and gun.has_meta("weapon_hidden") and sleeve.visible, "weapons hidden: the gun solid hidden whole")
	ed.set_weapons(true)
	check(gun.visible and not gun.has_meta("weapon_hidden"), "and shown again")
	var xf0 := sleeve.transform
	ed.toggle_tpose()
	check(sleeve.has_meta("tpose_xf") and not sleeve.transform.is_equal_approx(xf0), "T-pose: the solid turned by its arm bone")
	check(ed.is_tposed(), "T-posed")
	for i in patience(600):   # (a wait: longer under load)
		if ed._tpose_task < 0:
			break
		await tree.process_frame
	ed.toggle_tpose()
	for i in patience(600):   # (a wait: longer under load)
		if ed._tpose_task < 0:
			break
		await tree.process_frame
	check(not sleeve.has_meta("tpose_xf") and sleeve.transform.is_equal_approx(xf0), "back in its own pose, exactly")
	await _done(ed)


## Solids that name their bones but no rig in the model (a collection brought in from a file saved without
## one): T-pose borrows the game characters' rig - never into the model - and puts them back exactly.
func test_tpose_without_a_rig_in_the_model() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	var sleeve: MeshInstance3D = ct.add_curve_primitive("box", Vector3(0.4, 1.4, 0))
	var sp: Dictionary = (sleeve.get_meta("curve_solid") as Dictionary).duplicate()
	sp["bone_name"] = "upper.L"
	sleeve.set_meta("curve_solid", sp)
	check(ed.model.find_children("*", "Skeleton3D", true, false).is_empty(), "no rig in the model")
	var xf0 := sleeve.transform
	ed.toggle_tpose()
	check(sleeve.has_meta("tpose_xf") and not sleeve.transform.is_equal_approx(xf0), "T-pose: the solid turned by its arm bone")
	check(ed.model.find_children("*", "Skeleton3D", true, false).is_empty(), "the borrowed rig not put in the model")
	ed.toggle_tpose()
	check(not sleeve.has_meta("tpose_xf") and sleeve.transform.is_equal_approx(xf0), "back in its own pose, exactly")
	await _done(ed)


func test_manual_vertex() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve({"kind": "spline", "ctrl": PackedVector3Array([Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(1, 0, 0)]), "closed": false, "n": Vector3.BACK})
	var s0: PackedVector3Array = CT.sample(ct.curves[0])
	var items: Array = ct.point_items(ct._screen((ct.curves[0]["ctrl"] as PackedVector3Array)[1]))
	check(items.any(func(it): return str(it[0]) == "m_cv_pt_manual" and bool(it[5])), "the vertex's menu: Manual vertex")
	ct.set_point_manual(0, 1)
	var c: Dictionary = ct.curves[0]
	check(str(c["kind"]) == "path" and int((c["sharp"] as PackedByteArray)[1]) == 2 and (c["tin"] as PackedVector3Array).size() == 3, "a manual vertex: its mode and its two tangents")
	check(CT.point_mode(c, 1) == 2 and CT.point_mode(c, 0) != 2, "its mode: manual (the others as they were)")
	var s1: PackedVector3Array = CT.sample(c)
	var dev := 0.0
	for q in s1:
		var dmin := INF
		for r in s0:
			dmin = minf(dmin, q.distance_to(r))
		dev = maxf(dev, dmin)
	check(dev < 0.12, "made manual: the edge keeps its shape, about (%.3f)" % dev)
	# each side on its own: the leaving tangent bent - the arriving half untouched
	var before_in := CT._path_span(c["ctrl"], c["sharp"], false, c["tin"], c["tout"], 0, 16)
	var c2: Dictionary = c.duplicate(true)
	var to: PackedVector3Array = c2["tout"]
	to[1] = Vector3(0, -3, 0)
	c2["tout"] = to
	var after_in := CT._path_span(c2["ctrl"], c2["sharp"], false, c2["tin"], c2["tout"], 0, 16)
	var after_out := CT._path_span(c2["ctrl"], c2["sharp"], false, c2["tin"], c2["tout"], 1, 16)
	check(before_in == after_in, "the arriving side as it was")
	check(after_out[4].y < 0.6, "the leaving side bends where it was dragged (%s)" % after_out[4])
	# dragged in the view: the part of the edge beside it pressed, moved - the tangent follows, one undo step
	var sp := CT._path_span(c["ctrl"], c["sharp"], false, c["tin"], c["tout"], 1, 16)
	var at: Vector2 = ct._screen(sp[3])
	var tg: Array = ct.pick_tangent(at)
	check(tg.size() == 4 and int(tg[0]) == 0 and int(tg[1]) == 1 and bool(tg[2]), "pressing beside the vertex: its leaving side (%s)" % [tg.slice(0, 3)])
	var t_was: Vector3 = (ct.curves[0]["tout"] as PackedVector3Array)[1]
	ct.view_input(_mouse_btn(at, true))
	check(ct._drag.has("tangent"), "a tangent drag started")
	var mv := InputEventMouseMotion.new()
	mv.position = at + Vector2(0, 40)
	ct.view_input(mv)
	ct.layer.queue_redraw()   # (the green glow drawn while it's dragged - no errors)
	await tree.process_frame
	ct.view_input(_mouse_btn(at + Vector2(0, 40), false))
	var t_now: Vector3 = (ct.curves[0]["tout"] as PackedVector3Array)[1]
	check(not t_now.is_equal_approx(t_was), "dragged: the edge's bend into the vertex changed")
	check((ct.curves[0]["tin"] as PackedVector3Array)[1].is_equal_approx((c["tin"] as PackedVector3Array)[1]), "the other side untouched")
	ed.undo()
	check((ct.curves[0]["tout"] as PackedVector3Array)[1].is_equal_approx(t_was), "undo: back")
	# kept when saved
	var back: Array = CT.from_json(CT.to_json(ct.curves))
	check(back[0].has("tin") and (back[0]["tout"] as PackedVector3Array)[1].is_equal_approx(t_was), "saved and read back with its tangents")
	# a converted solid's edge: a manual vertex shapes the solid too
	var bx: MeshInstance3D = ed.add_primitive("box")
	await _convert_and_wait(ct, bx)
	if bx.has_meta("curve_solid"):
		var id0 := int((bx.get_meta("curve_solid")["ids"] as Array)[0])
		var ci: int = ct._curve_index(id0)
		var n: int = (ct.curves[ci]["ctrl"] as PackedVector3Array).size()
		ct.set_point_manual(ci, mini(1, n - 1))
		check(CT.point_mode(ct.curves[ci], mini(1, n - 1)) == 2, "a solid's edge can have a manual vertex")
		ct.refresh_solids()
		check(bx.mesh != null and bx.mesh.get_surface_count() == 1, "its solid still made")
	await _done(ed)


func test_ecurve_object_not_stored_twice() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	var p: MeshInstance3D = ct.add_curve_primitive("box")
	check(p.has_meta("curve_solid"), "an ECurve object already")
	ct.convert_parts([p], {"kind": "drop", "path": "res://art/player_3d/player.glb", "group": p.get_parent()})
	check((ct.get_meta("convert_batches", []) as Array).is_empty(), "nothing to convert: nothing stored again (no new variant)")
	check(not ct._converting(), "and nothing queued")
	await _done(ed)


func test_saved_character_keeps_bone_names() -> void:
	var MeshIO: GDScript = load("res://scripts/editor/mesh/mesh_io.gd")
	var root: Node = MeshIO.read("res://art/player_3d/player.glb")
	var out := "user://bone_names_kept.glb"
	check(MeshIO.write(root, out) == OK, "written")
	root.free()
	var back: Node = MeshIO.read(out)
	var sk: Skeleton3D = back.find_children("*", "Skeleton3D", true, false)[0] if back else null
	check(sk != null and sk.find_bone("upper.L") >= 0 and sk.find_bone("hand.R") >= 0, "its bones' names as they were (the game finds \"hand.R\" by name), not upper_L")
	if back:
		back.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(out))


func test_collection_picked_and_moved_whole() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	var a: MeshInstance3D = ct.add_curve_primitive("box", Vector3(0, 0, 0))
	var b: MeshInstance3D = ct.add_curve_primitive("box", Vector3(2, 0, 0))
	var g: Node3D = ct.make_group([a, b])
	check(g != null, "a collection of two solids")
	ed.view.set_view("front")
	ed.view.frame(AABB(Vector3(-1, -1, -1), Vector3(4, 2, 2)))
	await tree.process_frame
	# its row in the overview: the collection picked whole
	ct.pick_group(g)
	check(ct.picked_group() == g and ed.selected_parts().size() == 2, "the collection picked: both its solids selected")
	# dragged in the view by one of its solids: the whole collection moves - its solids' own places untouched
	var a0 := a.transform
	var b0 := b.transform
	var ga0 := a.global_position
	var at: Vector2 = ed.view.project(a.global_position + Vector3(0, 0, 0.5))
	ct.view_input(_mouse_btn(at, true))
	check(ct._drag.has("coll"), "pressing on its solid: a collection drag")
	var mv := InputEventMouseMotion.new()
	mv.position = at + Vector2(60, 0)
	ct.view_input(mv)
	ct.view_input(_mouse_btn(at + Vector2(60, 0), false))
	check(a.global_position.x > ga0.x + 0.1, "the collection moved (%.2f -> %.2f)" % [ga0.x, a.global_position.x])
	check(a.transform == a0 and b.transform == b0, "as one: its solids kept their places in it")
	check(absf((b.global_position - a.global_position).x - 2.0) < 1e-4, "still the same distance apart")
	ed.undo()
	check(a.global_position.distance_to(ga0) < 1e-4, "undo: back where it was")
	await _done(ed)


func test_overview_renames_on_double_click_only() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	var a: MeshInstance3D = ct.add_curve_primitive("box")
	ct._refresh_panel()
	var t: Tree = ct._w("tree")
	var row: TreeItem = null
	for it in _tree_items(t):
		var m = it.get_metadata(0)
		if m is Dictionary and m.get("part") == a:
			row = it
	check(row != null and not row.is_editable(0), "a row isn't opened for typing by a click")
	check(row != null and row.get_icon(0) != null, "a solid's row has its icon")
	ed.select_part(a)
	t.set_selected(row, 0)
	t.item_activated.emit()
	check(_type_in(t, "Plate"), "a double-click opens its name for typing")
	check(str(a.name) == "Plate", "renamed so")
	await _done(ed)


func test_pan_follows_the_mouse_at_any_zoom() -> void:
	var ed := await _editor()
	ed.new_model(true)
	var v = ed.view
	for d in [0.08, 4.0, 60.0]:
		v.target = Vector3.ZERO
		v.dist = d
		v.update_camera()
		await tree.process_frame
		var p := Vector3(0, 0, 0)
		var s0: Vector2 = v.project(p)
		v.pan(Vector2(50, -30), v.depth_at(p))
		var s1: Vector2 = v.project(p)
		check((s1 - s0).distance_to(Vector2(50, -30)) < 1.0, "zoomed to %.2f m: what's grabbed moves with the mouse, 1:1 (%s)" % [d, s1 - s0])
	await _done(ed)


func test_not_selectable() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	var a: MeshInstance3D = ct.add_curve_primitive("box", Vector3(0, 0, 0))
	var b: MeshInstance3D = ct.add_curve_primitive("box", Vector3(2, 0, 0))
	ed.select_part(a)
	ct.set_selectable(a, false)
	check(ct.locked(a) and not ct.locked(b), "the solid made not selectable")
	ed.select_part(b)
	check(a in ed.selected_parts() and b in ed.selected_parts(), "it can't be let go: picking another keeps it")
	ed.select_part(null)
	check(a in ed.selected_parts(), "nor by clicking nothing")
	ct.set_selectable(a, true)
	ed.select_part(null)
	check(ed.selected_parts().is_empty(), "selectable again: let go")
	ct.set_selectable(a, false)
	ed.select_part(a)
	check(not a in ed.selected_parts(), "nor picked")
	var ida := int((a.get_meta("curve_solid") as Dictionary)["ids"][0])
	var sel0: Array = ct.sel.duplicate()
	ct.select(ct._curve_index(ida))
	check(ct.sel == sel0, "nor any of its edges picked or let go (%s -> %s)" % [sel0, ct.sel])
	ed.undo()
	check(not ct.locked(a), "undo: selectable")
	# a collection's arrow: everything in it
	ct.set_selectable(a, true)
	var g: Node3D = ct.make_group([a, b])
	ct.set_selectable(g, false)
	check(ct.locked(a) and ct.locked(b), "a collection not selectable: its contents neither")
	ct._refresh_panel()
	var btns := 0
	for it in _tree_items(ct._w("tree")):
		if it.get_metadata(0) is Dictionary and (it.get_metadata(0) as Dictionary).has("part"):
			btns = it.get_button_count(1)
	check(btns == 2, "each solid's row: the eye and the arrow")
	var off_icon: Texture2D = EditorIcons.get_icon("m_cv_ol_sel_off")
	var all_off := true
	for it in _tree_items(ct._w("tree")):
		var m3 = it.get_metadata(0)
		if m3 is Dictionary and (m3 as Dictionary).has("part") and it.get_button(1, 1) != off_icon:
			all_off = false
	check(all_off, "the collection's arrow off: each of its solids' arrows shows off too")
	await _done(ed)


func test_knife_cuts_a_new_edge() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	var bx: MeshInstance3D = ed.add_primitive("box")
	await _convert_and_wait(ct, bx)
	check(bx.has_meta("curve_solid"), "a box made of edges")
	if not bx.has_meta("curve_solid"):
		await _done(ed)
		return
	var spec0: Dictionary = bx.get_meta("curve_solid")
	var ids0: int = (spec0["ids"] as Array).size()
	var nv0: int = (spec0["mesh"]["v"] as Array).size() / 3
	var b := bx.get_aabb()
	var z := b.end.z
	var y := b.get_center().y
	var eye := Vector3(0, y, z + 3.0)
	var c0: int = ct.curves.size()
	var before: Array = ct._state()
	var res: Dictionary = ct.knife_apply_to(bx, [{"pos": Vector3(b.position.x, y, z), "eye": eye}, {"pos": Vector3(b.end.x, y, z), "eye": eye}])
	check(not res.has("error"), "cut across the front face from side to side (%s)" % res.get("error", ""))
	ct._changed("Knife", before)
	var spec1: Dictionary = bx.get_meta("curve_solid")
	check((spec1["ids"] as Array).size() == ids0 + 1 and ct.curves.size() == c0 + 1, "a new edge of the solid (%d -> %d)" % [ids0, (spec1["ids"] as Array).size()])
	var v := Shapes.volume(bx.mesh)
	check(absf(v - 1.0) < 0.05, "the solid's shape kept (volume %.3f)" % v)
	var cut_id := int(res.get("id", -1))
	var on_cut := (spec1["fv"] as Array).filter(func(e): return int(e[1]) == (spec1["chains"] as Array).size() - 1)
	check(on_cut.size() >= 2, "the cut's vertices belong to the new edge (%d)" % on_cut.size())
	check(ct.curve_by_id(cut_id).size() > 0, "its curve there to reshape")
	ed.undo()
	check(((bx.get_meta("curve_solid") as Dictionary)["ids"] as Array).size() == ids0, "undo: no cut")
	# off the mesh's lines: the faces really cut
	var y2 := b.position.y + b.size.y * 0.37
	var res2: Dictionary = ct.knife_apply_to(bx, [{"pos": Vector3(b.position.x, y2, z), "eye": Vector3(0, y2, z + 3.0)}, {"pos": Vector3(b.end.x, y2, z), "eye": Vector3(0, y2, z + 3.0)}])
	check(not res2.has("error") and ((bx.get_meta("curve_solid") as Dictionary)["mesh"]["v"] as Array).size() / 3 > nv0, "a cut across faces: new vertices along it (%s)" % res2.get("error", ""))
	check(absf(Shapes.volume(bx.mesh) - 1.0) < 0.05, "the shape kept")
	# the tool: K starts it - in Edit mode only - Esc stops it; leaving Edit mode stops it too
	var kk := InputEventKey.new()
	kk.keycode = KEY_K
	kk.pressed = true
	ed.select_part(bx)
	if ct.ec_edit:
		ct.set_edit_mode(false)
	ct.key(kk)
	check(not ct.has_meta("knife"), "K in Object mode: no knife")
	check(not ct.knife_item()[5], "nor in the menu")
	ct.set_edit_mode(true)
	check(ct.ec_edit, "Tab: Edit mode")
	check(ct.key(kk) and ct.has_meta("knife"), "K: the knife")
	kk.keycode = KEY_ESCAPE
	check(ct.key(kk) and not ct.has_meta("knife"), "Esc: stopped")
	kk.keycode = KEY_K
	ct.key(kk)
	ct.set_edit_mode(false)
	check(not ct.has_meta("knife"), "back to Object mode: the knife stopped")
	await _done(ed)


## After a knife cut the faces either side of it are laid out again (only those): quads, closed, the shape
## and the new edge kept.
func test_knife_faces_laid_out_again() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	var bx: MeshInstance3D = ed.add_primitive("box")
	await _convert_and_wait(ct, bx)
	if not bx.has_meta("curve_solid"):
		check(false, "a box made of edges")
		await _done(ed)
		return
	var b := bx.get_aabb()
	var z := b.end.z
	var y2 := b.position.y + b.size.y * 0.37
	var eye := Vector3(0, y2, z + 3.0)
	var res: Dictionary = ct.knife_apply_to(bx, [{"pos": Vector3(b.position.x, y2, z), "eye": eye}, {"pos": Vector3(b.end.x, y2, z), "eye": eye}])
	check(not res.has("error") and not (res.get("chains", []) as Array).is_empty(), "cut (%s)" % res.get("error", ""))
	var s0: Dictionary = (bx.get_meta("curve_solid") as Dictionary).duplicate(true)
	ct.remesh_solid(bx, "Lay out (the knife's faces)", res.get("chains", []))
	var t_end := Time.get_ticks_msec() + 60000
	while ct.has_meta("remesh_job") and Time.get_ticks_msec() < t_end:
		await tree.process_frame
	var s1: Dictionary = bx.get_meta("curve_solid")
	check(s1["mesh"]["t"] != s0["mesh"]["t"], "the faces along the cut laid out again")
	var EN = load("res://scripts/editor/mesh/edge_net.gd")
	check_eq(EN._open_edges(PackedInt32Array(s1["mesh"]["t"])), 0, "still closed")
	check(absf(Shapes.volume(bx.mesh) - 1.0) < 0.05, "the shape kept (volume %.3f)" % Shapes.volume(bx.mesh))
	var last := (s1["chains"] as Array).size() - 1
	check((s1["fv"] as Array).filter(func(e): return int(e[1]) == last).size() >= 2, "the cut still an edge of it")
	var mv: Array = s1["mesh"]["v"]
	var v := PackedVector3Array()
	for i in range(0, mv.size(), 3):
		v.append(Vector3(mv[i], mv[i + 1], mv[i + 2]))
	var fs: Array = EN._pair_faces(v, PackedInt32Array(s1["mesh"]["t"]), s1["fv"])
	var q := fs.filter(func(f): return (f as Array).size() == 4).size()
	check(q >= fs.size() * 0.85, "quads (%d of %d)" % [q, fs.size()])
	await _done(ed)


func test_vertex_modes_for_picked_vertices() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve({"kind": "spline", "ctrl": PackedVector3Array([Vector3(-1, 0, 0), Vector3(-0.3, 1, 0), Vector3(0.3, 1, 0), Vector3(1, 0, 0)]), "closed": false, "n": Vector3.BACK})
	ct.select(0)
	ct.pick_point(0, 1)
	ct.pick_point(0, 2, true)
	check(ct.picked_points().size() == 2, "two vertices picked")
	var labels := []
	for g in ct.menu_groups():
		for it in g:
			labels.append(str(it[1]))
	check(labels.count("Smooth vertex") == 1 and labels.count("Sharp vertex") == 1 and labels.count("Manual vertex") == 1, "the menu: Smooth / Sharp / Manual vertex, once each (%s)" % [labels])
	ct.set_points_mode(1)
	check(CT.point_mode(ct.curves[0], 1) == 1 and CT.point_mode(ct.curves[0], 2) == 1, "both made sharp at once")
	ed.undo()
	check(str(ct.curves[0]["kind"]) == "spline", "one undo step: back")
	await _done(ed)


func test_right_click_cancels_a_drag() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve({"kind": "spline", "ctrl": PackedVector3Array([Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(1, 0, 0)]), "closed": false, "n": Vector3.BACK})
	ct.select(0)
	ed.view.set_view("front")
	ed.view.frame(AABB(Vector3(-1.5, -0.5, -0.5), Vector3(3, 2, 1)))
	await tree.process_frame
	var was: Vector3 = (ct.curves[0]["ctrl"] as PackedVector3Array)[1]
	var at: Vector2 = ct._screen(was)
	var undo0: int = ed._undo.size()
	ct.view_input(_mouse_btn(at, true))
	var mv := InputEventMouseMotion.new()
	mv.position = at + Vector2(60, 30)
	ct.view_input(mv)
	check(not (ct.curves[0]["ctrl"] as PackedVector3Array)[1].is_equal_approx(was), "dragging: the vertex moves")
	var rc := _mouse_btn(at + Vector2(60, 30), true)
	rc.button_index = MOUSE_BUTTON_RIGHT
	check(ct.view_input(rc), "a right-click while dragging is taken")
	check((ct.curves[0]["ctrl"] as PackedVector3Array)[1].is_equal_approx(was), "and the drag called off: the vertex back where it was")
	ct.view_input(_mouse_btn(at + Vector2(60, 30), false))
	check((ct.curves[0]["ctrl"] as PackedVector3Array)[1].is_equal_approx(was) and ed._undo.size() == undo0, "letting go after: nothing moves, no undo step")
	await _done(ed)


func test_cut_picked_from_its_ghost() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	var blk: MeshInstance3D = ct.make_part("extrude", 0.5)
	# a tall cylinder cut out of the block: it stands out of the block's top - its ghost there
	ct.add_curve(_circle(Vector3(0.5, 0, 0.5), 0.2))
	ct.select(ct.curves.size() - 1)
	var cyl: MeshInstance3D = ct.make_part("extrude", 1.5)
	check(ct.cut_from(cyl, blk), "cut")
	ct.select(-1)
	ed.select_part(null)
	ct.update_ghosts()
	ed.frame_all()
	await tree.process_frame
	var top: Vector3 = blk.global_transform * Vector3(0.5, 1.3, 0.5)
	var at: Vector2 = ed.view.project(top)
	var gh: Dictionary = ct._ghost_hit(at)
	check(not gh.is_empty() and gh["part"] == blk, "the cut's ghost found under the mouse")
	# pressed there: the cut step picked - its solid selected, the circle picked
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = true
	b.position = at
	ct.view_input(b)
	check(ed.part == blk, "its solid selected")
	check(ct.sel.size() == 1 and int(ct.curves[ct.sel[0]].get("id", -1)) == int(ct.spec_ids(blk.get_meta("curve_solid")["b"])[0]), "the cut's edge picked (%s)" % [ct.sel])
	check(ct.has_meta("step_pick"), "its ghost shown picked")
	# dragged: the cut moves whole - its place in the recipe, its edge's shape kept
	var k0: PackedVector3Array = (ct.curves[ct.sel[0]]["ctrl"] as PackedVector3Array).duplicate()
	var xf0: Array = (blk.get_meta("curve_solid")["b_xf"] as Array).duplicate()
	var v0 := Shapes.volume(blk.mesh)
	for i in 6:
		var m := InputEventMouseMotion.new()
		m.position = at + Vector2(8 + i * 6, 0)
		ct.view_input(m)
	b.pressed = false
	b.position = at + Vector2(44, 0)
	ct.view_input(b)
	check(ct.curves[ct.sel[0]]["ctrl"] == k0, "the cut's edge kept its shape")
	check(blk.get_meta("curve_solid")["b_xf"] != xf0, "the cut moved")
	ed.undo()
	check(blk.get_meta("curve_solid")["b_xf"] == xf0, "undone: back where it was (%.4f vs %.4f)" % [Shapes.volume(blk.mesh), v0])
	# the overview lists the step even with the solid folded
	ct._unfolded().erase(blk.get_instance_id())
	ct._refresh_panel()
	var found := false
	var it: TreeItem = (ct._w("tree") as Tree).get_root()
	while it:
		if it.get_text(0).begins_with("Cut:"):
			found = true
		it = it.get_next_in_tree()
	check(found, "the cut's row in the overview, the solid folded")
	await _done(ed)


func test_revolve_near_axis_is_closed_and_cuts() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	# a half circle whose ends sit a hair off the axis (left so by a drag): revolved, it's still a closed solid
	var arc := {"kind": "arc", "ctrl": PackedVector3Array([Vector3(0.0002, -0.5, 0), Vector3(0.5, 0, 0), Vector3(0.0002, 0.5, 0)]), "closed": false, "n": Vector3.BACK}
	var m: ArrayMesh = ct.revolve_mesh([arc], TAU, 32, [Vector3.ZERO, Vector3.UP, -1])
	var MB: GDScript = load("res://scripts/editor/mesh/mesh_bool.gd")
	var big := BoxMesh.new()
	big.size = Vector3(2, 2, 2)
	var box := ArrayMesh.new()
	box.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, big.get_mesh_arrays())
	var r: Dictionary = MB.run(box, m, Transform3D(), "difference")
	check(str(r.get("error", "")) == "", "cut from a box: a solid (%s)" % r.get("error", ""))
	await _done(ed)


func test_lines_follow_a_moved_step() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	var blk: MeshInstance3D = ct.make_part("extrude", 0.5)
	ct.add_curve(_circle(Vector3(0.5, 0, 0.5), 0.2))
	ct.select(ct.curves.size() - 1)
	var cyl: MeshInstance3D = ct.make_part("extrude", 1.5)
	ct.cut_from(cyl, blk)
	ct.select(-1)
	await tree.process_frame
	await tree.process_frame
	var mi: MeshInstance3D = ct.get_meta("lines_mi")
	var sig0 = mi.get_meta("sig", 0)
	var spec: Dictionary = blk.get_meta("curve_solid").duplicate(true)
	spec["b_xf"] = ct.xf_arr(Transform3D(Basis.IDENTITY, Vector3(0.1, 0, 0)) * ct.xf_of(spec["b_xf"]))
	blk.set_meta("curve_solid", spec)
	ct.layer.queue_redraw()
	await tree.process_frame
	await tree.process_frame
	check(mi.get_meta("sig", 0) != sig0, "the cut's edge lines drawn where it went")
	await _done(ed)


func test_simplify_keeps_a_curved_rim() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	# a rim round a curved solid: a closed line of 48 points, not flat (a saddle), its plane's normal wrong
	var k := PackedVector3Array()
	for i in 48:
		var a := TAU * i / 48.0
		k.append(Vector3(cos(a), 0.3 * sin(2.0 * a), sin(a)))
	var c := {"kind": "line", "ctrl": k, "closed": true, "n": Vector3.UP}
	var e: Dictionary = ct.simplified(c)
	check(not e.is_empty() and (e["ctrl"] as PackedVector3Array).size() < 24, "made lean (%d vertices)" % (e["ctrl"] as PackedVector3Array).size() if not e.is_empty() else 0)
	var s: PackedVector3Array = ct.sample(e)
	s.append(s[0])
	var worst := 0.0
	for q in k:
		var best := INF
		for j in range(1, s.size()):
			best = minf(best, Geometry3D.get_closest_point_to_segment(q, s[j - 1], s[j]).distance_to(q))
		worst = maxf(worst, best)
	check(worst < 0.02, "its shape kept - not flattened (%.4f off at most)" % worst)
	await _done(ed)


func test_baked_cut_sphere_has_few_slivers() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var EN: GDScript = load("res://scripts/editor/mesh/edge_net.gd")
	ed.new_model(true)
	# a revolved sphere, a smaller revolved sphere cut out of its side, baked into one solid
	ct.add_curve({"kind": "arc", "ctrl": PackedVector3Array([Vector3(0, 0, 0), Vector3(0.69, 0.68, 0), Vector3(0, 1.36, 0)]), "closed": false, "n": Vector3.BACK})
	ct.select(0)
	var big: MeshInstance3D = ct.make_part("revolve", 360.0)
	ct.add_curve({"kind": "arc", "ctrl": PackedVector3Array([Vector3(0, 0.5, 0), Vector3(0.5, 1.0, 0), Vector3(0, 1.5, 0)]), "closed": false, "n": Vector3.BACK})
	ct.select(1)
	var small: MeshInstance3D = ct.make_part("revolve", 360.0)
	small.position = Vector3(0.6, 0, 0)
	check(ct.cut_from(small, big), "cut")
	ed.select_part(big)
	check(ct.bake_solid(big), "baked")
	var sp: Dictionary = big.get_meta("curve_solid")
	var flat: Array = sp["mesh"]["v"]
	var v := PackedVector3Array()
	for i in range(0, flat.size(), 3):
		v.append(Vector3(flat[i], flat[i + 1], flat[i + 2]))
	var t := PackedInt32Array(sp["mesh"]["t"])
	var thin := 0
	for i in range(0, t.size(), 3):
		if ct._min_angle(v[t[i]], v[t[i + 1]], v[t[i + 2]]) < 15.0:
			thin += 1
	check(thin * 10 < t.size() / 3, "few slivers - halves of quads over 4 to 1: %d of %d triangles" % [thin, t.size() / 3])
	check(EN._open_edges(t) == 0, "still closed")
	check(t.size() / 3 < 12000, "not too dense (%d triangles)" % (t.size() / 3))
	await _done(ed)


func test_bake_lays_quads_along_the_edges() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	# a block with a tilted block cut into its corner (faces of many corners: rings round a middle grid)
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	var blk: MeshInstance3D = ct.make_part("extrude", 0.6)
	ct.add_curve(_rect(0.5, 0.5))
	ct.select(1)
	var cut: MeshInstance3D = ct.make_part("extrude", 0.5)
	cut.position = Vector3(0.75, 0.35, 0.75)
	cut.rotation = Vector3(0.3, 0.5, 0.2)
	check(ct.cut_from(cut, blk), "cut")
	ed.select_part(blk)
	check(ct.bake_solid(blk), "baked")
	var st := _quad_stats(blk)
	check(st[3] == 3 and st[2] == 0, "made as grids of quads, closed (dense %d, open %d - %s)" % [st[3], st[2], load("res://scripts/editor/mesh/edge_net.gd").grid_why])
	check(st[1] * 100 < st[0] * 15, "quads: %d of %d faces are triangles" % [st[1], st[0]])
	await _done(ed)


func test_baked_dome_rings_follow_its_rim() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	# a revolved sphere with a smaller one cut out of its side: the dome round the cut's rim made rings
	ct.add_curve({"kind": "arc", "ctrl": PackedVector3Array([Vector3(0, 0, 0), Vector3(0.69, 0.68, 0), Vector3(0, 1.36, 0)]), "closed": false, "n": Vector3.BACK})
	ct.select(0)
	var big: MeshInstance3D = ct.make_part("revolve", 360.0)
	ct.add_curve({"kind": "arc", "ctrl": PackedVector3Array([Vector3(0, 0.5, 0), Vector3(0.5, 1.0, 0), Vector3(0, 1.5, 0)]), "closed": false, "n": Vector3.BACK})
	ct.select(1)
	var small: MeshInstance3D = ct.make_part("revolve", 360.0)
	small.position = Vector3(0.6, 0, 0)
	check(ct.cut_from(small, big), "cut")
	ed.select_part(big)
	check(ct.bake_solid(big), "baked")
	var st := _quad_stats(big)
	check(st[3] == 3 and st[2] == 0, "made as grids of quads, closed (dense %d, open %d - %s)" % [st[3], st[2], load("res://scripts/editor/mesh/edge_net.gd").grid_why])
	check(st[1] * 100 < st[0] * 15, "quads: %d of %d faces are triangles" % [st[1], st[0]])
	await _done(ed)


func test_baked_tunnel_rows_run_between_its_rims() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	# a sphere with a tunnel bored through it: the outer surface between two rims, the tunnel's wall too -
	# ring-shaped faces, their rows running from one rim to the other
	ct.add_curve({"kind": "arc", "ctrl": PackedVector3Array([Vector3(0, 0, 0), Vector3(0.69, 0.68, 0), Vector3(0, 1.36, 0)]), "closed": false, "n": Vector3.BACK})
	ct.select(0)
	var big: MeshInstance3D = ct.make_part("revolve", 360.0)
	ct.add_curve(_circle(Vector3(0, 0, 0), 0.25, Vector3.BACK))
	ct.select(1)
	var bore: MeshInstance3D = ct.make_part("extrude", 3.0)
	bore.position = Vector3(0.0, 0.68, -1.5)
	check(ct.cut_from(bore, big), "bored")
	ed.select_part(big)
	check(ct.bake_solid(big), "baked")
	var st := _quad_stats(big)
	check(st[3] == 3 and st[2] == 0, "made as grids of quads, closed (dense %d, open %d - %s)" % [st[3], st[2], load("res://scripts/editor/mesh/edge_net.gd").grid_why])
	check(st[1] * 100 < st[0] * 15, "quads: %d of %d faces are triangles" % [st[1], st[0]])
	await _done(ed)


## A knife cut that stops inside a face (not across it from side to side) stays an edge of the mesh after
## the faces are laid out again - its points in triangles, joined by the mesh's own sides; a whole Remesh too.
func test_knife_cut_ending_inside_a_face_stays_in_the_mesh() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	var bx: MeshInstance3D = ed.add_primitive("box")
	await _convert_and_wait(ct, bx)
	if not bx.has_meta("curve_solid"):
		check(false, "a box made of edges")
		await _done(ed)
		return
	var b := bx.get_aabb()
	var z := b.end.z
	var y2 := b.position.y + b.size.y * 0.37
	var eye := Vector3(0, y2, z + 3.0)
	var res: Dictionary = ct.knife_apply_to(bx, [{"pos": Vector3(b.position.x, y2, z), "eye": eye}, {"pos": Vector3(b.position.x + b.size.x * 0.55, y2 + b.size.y * 0.2, z), "eye": eye}])
	check(not res.has("error") and not (res.get("chains", []) as Array).is_empty(), "cut (%s)" % res.get("error", ""))
	var cut_ci := ((bx.get_meta("curve_solid") as Dictionary)["chains"] as Array).size() - 1
	var on_mesh := func(label: String) -> void:
		var s: Dictionary = bx.get_meta("curve_solid")
		var t: Array = s["mesh"]["t"]
		var used := {}
		var sides := {}
		for i in range(0, t.size(), 3):
			for j in 3:
				used[int(t[i + j])] = true
				var a := int(t[i + j])
				var c := int(t[i + (j + 1) % 3])
				sides[Vector2i(mini(a, c), maxi(a, c))] = true
		var pts := (s["fv"] as Array).filter(func(e): return int(e[1]) == cut_ci)
		pts.sort_custom(func(x, y): return float(x[2]) < float(y[2]))
		check(pts.size() >= 2, "%s: the cut still an edge (%d points)" % [label, pts.size()])
		var loose := pts.filter(func(e): return not used.has(int(e[0]))).size()
		check_eq(loose, 0, "%s: every point of the cut in the mesh" % label)
		var gaps := 0
		for i in pts.size() - 1:
			var a := int(pts[i][0])
			var c := int(pts[i + 1][0])
			gaps += 0 if sides.has(Vector2i(mini(a, c), maxi(a, c))) else 1
		check_eq(gaps, 0, "%s: the cut's points joined by the mesh's sides" % label)
	on_mesh.call("cut")
	ct.remesh_solid(bx, "Lay out (the knife's faces)", res.get("chains", []))
	var t_end := Time.get_ticks_msec() + 60000
	while ct.has_meta("remesh_job") and Time.get_ticks_msec() < t_end:
		await tree.process_frame
	on_mesh.call("its faces laid out")
	ct.remesh_solid(bx)
	t_end = Time.get_ticks_msec() + 60000
	while ct.has_meta("remesh_job") and Time.get_ticks_msec() < t_end:
		await tree.process_frame
	on_mesh.call("remeshed")
	await _done(ed)
