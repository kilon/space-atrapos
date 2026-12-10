extends "res://tests/curve_case.gd"
## Curve modeling's editing of baked solids: picked points and patches, extrude face, the knife, remesh,
## clicking again to pick bigger, press-drag, merging curves, primitives.
## (Shared helpers: tests/curve_case.gd.)


func test_points_pick_separate_merge() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	var r := _block_with_side_point(ed)
	var blk: MeshInstance3D = r[0]
	var side: int = r[1]
	check(side >= 0, "its standing corner edge")
	if side < 0:
		await _done(ed)
		return
	# picking: a click picks one point, Shift adds - the picked ones shown and listed
	ct.select(side)
	ct.pick_point(side, 1)
	check(ct.picked_points() == [[side, 1]], "one vertex picked")
	ct.pick_point(side, 0, true)
	check(ct.picked_points().size() == 2, "Shift: two")
	ct.pick_point(side, 0, true)
	check(ct.picked_points() == [[side, 1]], "Shift again: left out")
	# separate at the middle point: two curves, the mesh as it was, the solid's edge split with them
	var n0: int = ct.curves.size()
	var spec0: Dictionary = (blk.get_meta("curve_solid") as Dictionary).duplicate(true)
	var v0 := _mesh_pts(blk)
	check(ct.separate_points(), "separated")
	check(ct.curves.size() == n0 + 1, "one more edge (%d -> %d)" % [n0, ct.curves.size()])
	var spec1: Dictionary = blk.get_meta("curve_solid")
	check((spec1["chains"] as Array).size() == (spec0["chains"] as Array).size() + 1, "the solid's edge split too")
	check(_mesh_pts(blk) == v0, "its mesh as it was")
	var top := -1
	var bot := -1
	for i in ct.curves.size():
		var k: PackedVector3Array = ct.curves[i]["ctrl"]
		if k.size() == 2 and k[0].distance_to(Vector3(1, 0.5, 1)) < 1e-4:
			top = i
		if k.size() == 2 and k[1].distance_to(Vector3(1, 0.5, 1)) < 1e-4:
			bot = i
	check(top >= 0 and bot >= 0, "the two pieces meet halfway up")
	if top < 0 or bot < 0:
		await _done(ed)
		return
	# each piece still shapes the solid: their shared point pulled out, the mesh follows
	var before: Array = ct._state()
	var kt: PackedVector3Array = ct.curves[top]["ctrl"]
	var was := kt[0]
	kt[0] = Vector3(1.3, 0.5, 1.3)
	ct.curves[top]["ctrl"] = kt
	ct._move_corner(top, was, kt[0])
	ct._changed("Move edge vertex", before)
	var far := 0.0
	for q in _mesh_pts(blk):
		if absf(q.y - 0.5) < 0.06:
			far = maxf(far, q.x + q.z)
	check(far > 2.5, "pulled out with its edges (x + z %.3f)" % far)
	ed.undo()
	# merge: the two pieces' meeting ends picked - one curve again, the mesh as it is
	ct.select(-1)
	for i in ct.curves.size():
		var k: PackedVector3Array = ct.curves[i]["ctrl"]
		if k.size() == 2 and k[0].distance_to(Vector3(1, 0.5, 1)) < 1e-4:
			top = i
		if k.size() == 2 and k[1].distance_to(Vector3(1, 0.5, 1)) < 1e-4:
			bot = i
	var v1 := _mesh_pts(blk)
	ct.pick_point(bot, 1)
	ct.pick_point(top, 0, true)
	check(ct.merge_points(), "merged")
	check(ct.curves.size() == n0, "one edge again (%d)" % ct.curves.size())
	var spec2: Dictionary = blk.get_meta("curve_solid")
	check((spec2["chains"] as Array).size() == (spec0["chains"] as Array).size(), "the solid's edges joined too")
	check(_mesh_pts(blk) == v1, "its mesh as it was")
	var ids := {}
	for e in spec2["fv"]:
		check(int(e[1]) < (spec2["chains"] as Array).size(), "every edge vertex on a chain that's there")
		ids[int(e[1])] = true
	await _done(ed)


func test_points_extrude_connect_delete_and_move() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve({"kind": "line", "ctrl": PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(2, 0, 0)]), "closed": false})
	ct.select(0)
	# extrude its end: a new point follows the mouse till a click keeps it
	ct.pick_point(0, 2)
	check(ct.extrude_points(), "extruding")
	check((ct.curves[0]["ctrl"] as PackedVector3Array).size() == 4 and ct._drag.has("grab"), "a new end vertex, following the mouse")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(300, 300)
	check(ct.view_input(click), "a click keeps it")
	check(ct._drag.is_empty(), "done")
	# two points picked and moved together (the others stay)
	ct.select(0)
	ct.pick_point(0, 0)
	ct.pick_point(0, 1, true)
	ct.begin_xf("move")
	ct.op["delta"] = Vector3(0, 0.5, 0)
	ct._op_update()
	ct.confirm_op()
	var k: PackedVector3Array = ct.curves[0]["ctrl"]
	check(k[0].distance_to(Vector3(0, 0.5, 0)) < 1e-4 and k[1].distance_to(Vector3(1, 0.5, 0)) < 1e-4 and k[2].distance_to(Vector3(2, 0, 0)) < 1e-4, "the two picked moved, the rest stayed (%s)" % k)
	# connect two points: a line between them
	ct.select(0)
	ct.pick_point(0, 0)
	ct.pick_point(0, 2, true)
	var n: int = ct.curves.size()
	check(ct.connect_points() and ct.curves.size() == n + 1, "connected: a new line")
	# delete a point
	ct.select(0)
	ct.pick_point(0, 1)
	var m: int = (ct.curves[0]["ctrl"] as PackedVector3Array).size()
	check(ct.delete_points() and (ct.curves[0]["ctrl"] as PackedVector3Array).size() == m - 1, "a vertex taken out")
	# subdivide between two neighbours: a point between, the shape kept
	ct.select(0)
	ct.pick_point(0, 0)
	ct.pick_point(0, 1, true)
	m = (ct.curves[0]["ctrl"] as PackedVector3Array).size()
	check(ct.subdivide_points() and (ct.curves[0]["ctrl"] as PackedVector3Array).size() == m + 1, "a vertex put between")
	await _done(ed)


## Extrude face: a baked block's top face pulled up 0.5 m - the block taller, still closed (no holes), walls
## of quads, the top's edges copied up and a side edge up each corner; pushed in it's shorter; one undo.
func test_extrude_face() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var blk := _block(ed, ct)
	ed.select_part(blk)
	check(ct.bake_solid(blk), "baked")
	for i in patience(60):   # (a wait: longer under load)
		if not ct.has_meta("join_job"):
			break
		await tree.process_frame
	var spec: Dictionary = blk.get_meta("curve_solid")
	var fs: Dictionary = ct._faces_of(spec)
	var top_f := _top_face(fs)
	var ids: Array = ct._face_ids(spec, fs, top_f)
	ct.set_meta("patch", {"part": blk.get_instance_id(), "ids": ids, "seed": Vector3(0.5, 1, 0.5)})
	var n_ids: int = (spec["ids"] as Array).size()
	ct.begin_face_extrude()
	check(ct.op.get("kind", "") == "face_extrude", "the operation starts")
	check(((ct.op["n_local"] as Vector3) - Vector3.UP).length() < 1e-3, "along the face's normal (up)")
	ct.op["value"] = 0.5
	ct._op_update()
	ct.confirm_op()
	var s1: Dictionary = blk.get_meta("curve_solid")
	var EN = load("res://scripts/editor/mesh/edge_net.gd")
	var t1 := PackedInt32Array(s1["mesh"]["t"])
	check_eq(EN._open_edges(t1), 0, "still closed - no holes")
	var mv: Array = s1["mesh"]["v"]
	var top := -INF
	for i in range(1, mv.size(), 3):
		top = maxf(top, float(mv[i]))
	check(absf(top - 1.5) < 1e-4, "the top now at 1.5 m (%.3f)" % top)
	var added: int = (s1["ids"] as Array).size() - n_ids
	check(added >= 5, "its edges copied up and a side edge at each corner (%d new)" % added)
	await tree.process_frame
	ct.refresh_solids()
	check(Shapes.volume(blk.mesh) > 1.4, "the block 1.5 m tall (volume %.3f)" % Shapes.volume(blk.mesh))
	var v2 := PackedVector3Array()
	for i in range(0, mv.size(), 3):
		v2.append(Vector3(mv[i], mv[i + 1], mv[i + 2]))
	var faces: Array = EN._pair_faces(v2, t1, s1["fv"])
	var quads := faces.filter(func(f): return (f as Array).size() == 4).size()
	check(quads >= faces.size() * 0.8, "quads (%d of %d)" % [quads, faces.size()])
	ed.undo()
	check_eq(((blk.get_meta("curve_solid") as Dictionary)["ids"] as Array).size(), n_ids, "undo: as it was")
	await _done(ed)


## The knife snaps (Blender's way): a click near a vertex of the solid's edges lands on it, near an edge on
## it; Ctrl: free.
func test_knife_snaps_to_vertices_and_edges() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var blk := _block(ed, ct)
	ed.select_part(blk)
	check(ct.bake_solid(blk), "baked")
	for i in patience(60):   # (a wait: longer under load)
		if not ct.has_meta("join_job"):
			break
		await tree.process_frame
	ed.view.frame(blk.global_transform * blk.get_aabb())
	await tree.process_frame
	# (a top corner in sight)
	var cam: Vector3 = ed.view.cam.global_position
	var corner := Vector3.ZERO
	var best := INF
	for q in [Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(0, 1, 1), Vector3(1, 1, 1)]:
		var w: Vector3 = blk.global_transform * q
		if w.distance_to(cam) < best:
			best = w.distance_to(cam)
			corner = w
	var sc: Vector2 = ed.view.cam.unproject_position(corner)
	ed.select_part(blk)
	ct.set_edit_mode(true)   # (the knife: Edit mode's)
	ct.begin_knife()
	var sn: Dictionary = ct._knife_snap(sc + Vector2(5, 4), null)
	check(not sn.is_empty() and str(sn["kind"]) == "vertex" and (sn["world"] as Vector3).distance_to(corner) < 1e-3, "near a corner: snapped onto it (%s)" % str(sn.get("kind", "none")))
	# an edge: between that corner and the next one along the top
	var other: Vector3 = blk.global_transform * Vector3(0.5, 1, 0.5)
	var mid := corner.lerp(corner + Vector3((other - corner).x * 2.0, 0, 0), 0.5)
	var sm: Vector2 = ed.view.cam.unproject_position(mid)
	var se: Dictionary = ct._knife_snap(sm + Vector2(0, 6), null)
	check(not se.is_empty() and str(se["kind"]) == "mid" and (se["world"] as Vector3).distance_to(mid) < 1e-3, "near an edge's middle: onto the middle (%s)" % str(se.get("kind", "none")))
	check((se.get("lit", PackedVector3Array()) as PackedVector3Array).size() >= 2, "the whole edge lit")
	var along := corner.lerp(corner + Vector3((other - corner).x * 2.0, 0, 0), 0.25)
	var sa: Dictionary = ct._knife_snap(ed.view.cam.unproject_position(along) + Vector2(0, 6), null)
	check(not sa.is_empty() and str(sa["kind"]) == "edge" and absf((sa["world"] as Vector3).y - corner.y) < 1e-3, "near an edge, off its middle: onto it where the mouse is (%s)" % str(sa.get("kind", "none")))
	var sv: Dictionary = ct._knife_snap(sc + Vector2(5, 4), null)
	check((sv.get("lit", PackedVector3Array()) as PackedVector3Array).size() == 1, "a vertex: it lit")
	var scen: Dictionary = ct._knife_snap(ed.view.cam.unproject_position(other) + Vector2(3, 2), null)
	check(not scen.is_empty() and str(scen["kind"]) == "centre" and (scen["world"] as Vector3).distance_to(other) < 0.02, "near a face's middle: onto it (%s)" % str(scen.get("kind", "none")))
	# a click there places the knife's point exactly on the vertex
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	mb.position = sc + Vector2(5, 4)
	ct._knife_input(mb)
	var kn: Dictionary = ct.get_meta("knife")
	check((kn["clicks"] as Array).size() == 1 and (blk.global_transform * (kn["clicks"][0]["pos"] as Vector3)).distance_to(corner) < 1e-3, "the click: on the vertex")
	mb.ctrl_pressed = true
	ct._knife_input(mb)
	check((blk.global_transform * (kn["clicks"][1]["pos"] as Vector3)).distance_to(corner) > 1e-3, "Ctrl: where the mouse is, not snapped")
	# the cut to come: over the surface to where the mouse would place the next point
	var mm := InputEventMouseMotion.new()
	mm.position = ed.view.cam.unproject_position(other)
	ct._knife_input(mm)
	check((kn.get("ghost", PackedVector3Array()) as PackedVector3Array).size() >= 2, "moving: the cut to come worked out over the surface")
	ct.layer.queue_redraw()
	await tree.process_frame
	check(int(kn.get("path_n", -1)) == 2 and (kn["path"] as PackedVector3Array).size() >= 2, "the placed cut drawn over the surface")
	# right-click: stops (as the mesh's knife)
	var rb := InputEventMouseButton.new()
	rb.button_index = MOUSE_BUTTON_RIGHT
	rb.pressed = true
	ct._knife_input(rb)
	check(not ct.has_meta("knife"), "right-click: the knife stopped")
	await _done(ed)


## Remesh: a baked solid laid out again by the topology rules, in the background - still closed, mostly
## quads, its edges as they were; one undo step.
func test_remesh_solid() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var blk := _block(ed, ct)
	ed.select_part(blk)
	check(ct.bake_solid(blk), "baked")
	for i in patience(60):   # (a wait: longer under load)
		if not ct.has_meta("join_job"):
			break
		await tree.process_frame
	var s0: Dictionary = blk.get_meta("curve_solid")
	var ids0: Array = (s0["ids"] as Array).duplicate()
	ct.remesh_solid(blk)
	var in_background: bool = ct.has_meta("remesh_job")   # (a block's faces all four-sided: laid out as grids at once, grid_quads)
	var t_end := Time.get_ticks_msec() + 60000
	var bar_seen := not in_background
	while ct.has_meta("remesh_job") and Time.get_ticks_msec() < t_end:
		await tree.process_frame
		if ct.has_meta("remesh_bar") and is_instance_valid(ct.get_meta("remesh_bar")):
			var bx: Control = ct.get_meta("remesh_bar")
			bar_seen = bar_seen or (bx.get_parent() == ed.view and bx.position.x < ed.view.size.x * 0.5 and bx.position.y > ed.view.size.y * 0.5)
	check(bar_seen, "a progress bar in the view's lower left corner while it works")
	check(not ct.has_meta("remesh_bar"), "the bar gone when it's done")
	var s1: Dictionary = blk.get_meta("curve_solid")
	check(s1 != s0 and s1["mesh"]["t"] != s0["mesh"]["t"], "laid out again")
	var EN = load("res://scripts/editor/mesh/edge_net.gd")
	check_eq(EN._open_edges(PackedInt32Array(s1["mesh"]["t"])), 0, "still closed")
	check_eq(s1["ids"], ids0, "its edges as they were")
	var mv: Array = s1["mesh"]["v"]
	var v := PackedVector3Array()
	for i in range(0, mv.size(), 3):
		v.append(Vector3(mv[i], mv[i + 1], mv[i + 2]))
	var fs: Array = EN._pair_faces(v, PackedInt32Array(s1["mesh"]["t"]), s1["fv"])
	var q := fs.filter(func(f): return (f as Array).size() == 4).size()
	check(q >= fs.size() * 0.9, "mostly quads (%d of %d)" % [q, fs.size()])
	ed.undo()
	check((blk.get_meta("curve_solid") as Dictionary)["mesh"]["t"] == s0["mesh"]["t"], "undo: as it was")
	await _done(ed)


## Remesh in the right-click menu whatever's picked on a solid: a face of it, the whole solid, or nothing.
func test_remesh_in_every_solid_menu() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var blk := _block(ed, ct)
	ed.select_part(blk)
	check(ct.bake_solid(blk), "baked")
	var has_remesh := func() -> bool:
		for g in ct.menu_groups():
			for it in g:
				if str(it[1]) == "Remesh" and bool(it[5]):
					return true
		return false
	ct.sel = []
	check(has_remesh.call(), "the solid selected: Remesh")
	var spec: Dictionary = blk.get_meta("curve_solid")
	var fs: Dictionary = ct._faces_of(spec)
	ct.set_meta("patch", {"part": blk.get_instance_id(), "ids": ct._face_ids(spec, fs, 0), "seed": Vector3(0.5, 1, 0.5)})
	check(not ct.picked_patch().is_empty() and has_remesh.call(), "a face picked: Remesh too")
	ct.remove_meta("patch")
	ct.set_meta("solid", blk.get_instance_id())
	check(ct.picked_solid() != null and has_remesh.call(), "the whole solid picked: Remesh too")
	await _done(ed)


## A bake lays its solid out quickly (grids), then fully in the background (the field-aligned fill where it's
## cleaner) - its own undo step; the solid stays closed.
func test_bake_lays_out_in_background() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	# (a revolved sphere with a smaller one cut out of its side - the even-mesh path, laid out as grids)
	ct.add_curve({"kind": "arc", "ctrl": PackedVector3Array([Vector3(0, 0, 0), Vector3(0.69, 0.68, 0), Vector3(0, 1.36, 0)]), "closed": false, "n": Vector3.BACK})
	ct.select(0)
	var blk: MeshInstance3D = ct.make_part("revolve", 360.0)
	ct.add_curve({"kind": "arc", "ctrl": PackedVector3Array([Vector3(0, 0.5, 0), Vector3(0.5, 1.0, 0), Vector3(0, 1.5, 0)]), "closed": false, "n": Vector3.BACK})
	ct.select(1)
	var small: MeshInstance3D = ct.make_part("revolve", 360.0)
	small.position = Vector3(0.6, 0, 0)
	check(_cut_into(ed, ct, blk, small), "cut (a Boolean modifier's result)")
	ed.select_part(blk)
	var t0 := Time.get_ticks_msec()
	check(ct.bake_solid(blk), "baked")
	check(Time.get_ticks_msec() - t0 < patience(3000), "the bake itself quick (%d ms)" % (Time.get_ticks_msec() - t0))
	check(ct.has_meta("remesh_after") or ct.has_meta("remesh_job"), "the full layout queued")
	var steps: int = ed._undo.size()
	var t_end := Time.get_ticks_msec() + 60000
	while (ct.has_meta("remesh_after") or ct.has_meta("remesh_job") or ct.has_meta("join_job")) and Time.get_ticks_msec() < t_end:
		await tree.process_frame
	check(not ct.has_meta("remesh_job") and not ct.has_meta("remesh_after"), "laid out within a minute")
	check(ed._undo.size() == steps, "the layout in the bake's undo step, not one of its own: one Ctrl+Z takes the bake back (%d -> %d steps)" % [steps, ed._undo.size()])
	var s1: Dictionary = blk.get_meta("curve_solid")
	var EN = load("res://scripts/editor/mesh/edge_net.gd")
	check_eq(EN._open_edges(PackedInt32Array(s1["mesh"]["t"])), 0, "still closed")
	await _done(ed)


func test_patch_pick_move_and_resolution() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var blk := _block(ed, ct)
	ed.select_part(blk)
	check(ct.bake_solid(blk), "baked")
	# its top face as a patch (as a click on it picks it)
	var spec: Dictionary = blk.get_meta("curve_solid")
	var fs: Dictionary = ct._faces_of(spec)
	var top_f := _top_face(fs)
	var ids: Array = ct._face_ids(spec, fs, top_f)
	check(ids.size() >= 1, "the top face's edges (%d)" % ids.size())
	ct.set_meta("patch", {"part": blk.get_instance_id(), "ids": ids, "seed": Vector3(0.5, 1, 0.5)})
	var pa: Dictionary = ct.picked_patch()
	check(not pa.is_empty() and (pa["tris"] as PackedInt32Array).size() > 0, "picked: its triangles")
	# finer: more triangles, still closed; coarser: as it was
	var n0: int = (spec["mesh"]["t"] as Array).size()
	check(ct.patch_finer(), "finer")
	var s1: Dictionary = blk.get_meta("curve_solid")
	var n1: int = (s1["mesh"]["t"] as Array).size()
	check(n1 > n0, "finer: more triangles (%d -> %d)" % [n0 / 3, n1 / 3])
	var EN = load("res://scripts/editor/mesh/edge_net.gd")
	check(EN._open_edges(PackedInt32Array(s1["mesh"]["t"])) == 0, "still closed")
	check(ct.patch_level() == 1, "level 1")
	check(ct.patch_coarser(), "coarser")
	check(((blk.get_meta("curve_solid") as Dictionary)["mesh"]["t"] as Array).size() == n0, "as it was")
	# moved as a whole: G on the patch moves its edges' points (the walls follow)
	ct.begin_xf("move")
	check(ct.op.has("points"), "moving its vertices")
	ct.op["delta"] = Vector3(0, 0.25, 0)
	ct._op_update()
	ct.confirm_op()
	ct._settle_finish()   # (settled on a worker: taken)
	var hi := -INF
	for q in _mesh_pts(blk):
		hi = maxf(hi, q.y)
	check(absf(hi - 1.25) < 0.01, "the top went up with it (%.3f)" % hi)
	await _done(ed)


## An edit let go: it settles, no remesh (the user's call - a vertex move only moves); one undo step, the
## solid closed, the edit's shape kept.
func test_settle_does_not_remesh() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var blk := _block(ed, ct)
	ed.select_part(blk)
	check(ct.bake_solid(blk), "baked")
	var t_end := Time.get_ticks_msec() + 60000
	while (ct.has_meta("remesh_after") or ct.has_meta("remesh_job") or ct.has_meta("join_job")) and Time.get_ticks_msec() < t_end:
		await tree.process_frame
	var spec: Dictionary = blk.get_meta("curve_solid")
	var fs: Dictionary = ct._faces_of(spec)
	var top_f := _top_face(fs)
	ct.set_meta("patch", {"part": blk.get_instance_id(), "ids": ct._face_ids(spec, fs, top_f), "seed": Vector3(0.5, 1, 0.5)})
	ct.begin_xf("move")
	ct.op["delta"] = Vector3(0, 0.25, 0)
	ct._op_update()
	ct.confirm_op()
	ct._settle_finish()
	var steps: int = ed._eundo.size() if ed.mode == "edit" else ed._undo.size()
	check(not ct.has_meta("remesh_after") and not ct.has_meta("remesh_job"), "no remesh after the edit")
	t_end = Time.get_ticks_msec() + 60000
	while (ct.has_meta("remesh_after") or ct.has_meta("remesh_job")) and Time.get_ticks_msec() < t_end:
		await tree.process_frame
	check_eq(ed._eundo.size() if ed.mode == "edit" else ed._undo.size(), steps, "no undo step of its own")
	var s1: Dictionary = blk.get_meta("curve_solid")
	var EN = load("res://scripts/editor/mesh/edge_net.gd")
	check_eq(EN._open_edges(PackedInt32Array(s1["mesh"]["t"])), 0, "still closed")
	var hi := -INF
	for q in _mesh_pts(blk):
		hi = maxf(hi, q.y)
	check(absf(hi - 1.25) < 0.01, "the edit kept (top %.3f)" % hi)
	await _done(ed)


func test_menu_icons_fold_and_no_twins() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ed.show_right_tab(1)
	var m: PopupPanel = ed.menu(Vector2(200, 200))
	await tree.process_frame
	check(ed.find_child("MenuFoldIn", true, false) != null, "it unrolls as it opens")
	var cp: Control = m.find_child("Page", true, false)
	check(cp.find_children("Group_*", "", true, false).is_empty(), "every tool its own icon - no groups")
	var circ: Button = cp.find_child("Menu_Circle", true, false)
	check(circ != null and circ.get_parent() is HFlowContainer, "the circle tool its own icon in the row")
	if circ:
		circ.pressed.emit()
		check(ct.tool == "circle", "pressed: runs")
		ct.stop()
	m.hide()
	await tree.process_frame
	# what the menu has isn't on the bars and panels too
	ct.ec_edit = false
	ed._sync_ec_mode()
	check(not ed._kind_btns[0].visible, "the select modes: not on the bar in Object mode")
	ct.ec_edit = true
	ed._sync_ec_mode()
	check(ed._kind_btns[0].visible, "on it in Edit mode (as in Blender's header)")
	var kb := ed.find_child("KnifeButton", true, false) as Button
	check(kb == null or not kb.visible, "the knife: only in the menu")
	check(not (ct._panel_btns["tool_line"] as Button).visible, "the sketch tools: only in the menu")
	check(not (ct._panel_btns["op_Extrude"][0] as Button).visible, "the solid tools: only in the menu")
	await _done(ed)


func test_click_again_picks_bigger() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	var r := _block_with_side_point(ed)
	var side: int = r[1]
	check(side >= 0, "a baked block's side edge")
	if side < 0:
		await _done(ed)
		return
	ct.select(side)
	ed.view.set_view("front")
	ed.view.frame(AABB(Vector3(-0.2, -0.2, -0.2), Vector3(1.6, 1.4, 1.6)))
	await tree.process_frame
	var at: Vector2 = ct._screen(Vector3(1, 0.5, 1))
	var click := func():
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = down
			e.position = at
			ct.view_input(e)
	# a click on its point: only the point picked
	click.call()
	check(ct.picked_points() == [[side, 1]] and ct.picked_patch().is_empty(), "the vertex (%s)" % [ct.picked_points()])
	# again: the curve (the point let go)
	click.call()
	check(ct.picked_points().is_empty() and ct.sel == [side], "then its edge")
	# again: a patch it bounds
	click.call()
	var pa: Dictionary = ct.picked_patch()
	check(not pa.is_empty() and int(ct.curves[side]["id"]) in (pa["ids"] as Array), "then a face beside it")
	# again: the whole solid
	click.call()
	check(ct.picked_solid() == r[0] and ct.picked_patch().is_empty(), "then the whole solid")
	check(ct.sel.is_empty() and ct.picked_points().is_empty(), "the solid alone: none of its edges or vertices picked")
	check(ct.pick(at) == -1 and ct.pick_handle(at).is_empty(), "... nor shown (nothing to click there)")
	# chosen in the parts list or clicked in object mode: the same - the solid alone
	ct.select(-1)
	ct.select(side)
	ct.solid_chosen(r[0])
	check(ct.picked_solid() == r[0] and ct.sel.is_empty(), "chosen as a collection: the solid alone")
	# a face clicked: its patch; again: the solid; again: the patch
	var face_at: Vector2 = ct._screen(Vector3(0.5, 0.5, 1))
	ct.select(-1)
	check(ct.pick_patch(face_at) and not ct.picked_patch().is_empty(), "a face: its face")
	check(ct.pick_patch(face_at) and ct.picked_solid() == r[0], "the face again: the whole solid")
	ct.begin_xf("move")
	check(ct.op.has("points") and (ct.op["points"] as Array).size() > 8, "G moves all its vertices")
	ct.cancel_op()
	check(ct.pick_patch(face_at) and not ct.picked_patch().is_empty() and ct.picked_solid() == null, "again: the face")
	await _done(ed)


func test_press_drag_moves_click_picks() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	var blk := _block(ed, ct)
	ed.select_part(blk)
	check(ct.bake_solid(blk), "baked")
	ed.show_right_tab(1)
	ct.select(-1)
	ed.view.set_view("front")
	ed.view.frame(AABB(Vector3(-0.2, -0.2, -0.2), Vector3(1.6, 1.4, 1.6)))
	await tree.process_frame
	var at: Vector2 = ct._screen(Vector3(0.5, 0.5, 1))
	var ev := func(kind: String, pos: Vector2):
		var e: InputEvent
		if kind == "move":
			e = InputEventMouseMotion.new()
			(e as InputEventMouseMotion).position = pos
		else:
			e = InputEventMouseButton.new()
			(e as InputEventMouseButton).button_index = MOUSE_BUTTON_LEFT
			(e as InputEventMouseButton).pressed = kind == "down"
			(e as InputEventMouseButton).position = pos
		return ct.view_input(e)
	# a press and a drag up on the front face, nothing picked: its patch picked and moved up with it
	var v0 := _mesh_pts(blk)
	check(ev.call("down", at), "the press is the edge tools'")
	check(ct.picked_patch().is_empty(), "nothing picked on the press itself")
	for k in 6:
		ev.call("move", at + Vector2(0, -10.0 * (k + 1)))
	ev.call("up", at + Vector2(0, -60))
	check(ct.has_meta("settling"), "let go: settling on a worker")
	var t_settle := Time.get_ticks_msec()   # (by time, not frames: headless frames are quick and a busy machine's worker slow)
	while ct.has_meta("settling") and Time.get_ticks_msec() - t_settle < patience(5000):
		await tree.process_frame   # (taken when it's done, a frame at a time)
	check(not ct.has_meta("settling"), "settled")
	var pa: Dictionary = ct.picked_patch()
	check(not pa.is_empty(), "the face pressed: its face picked")
	var hi := -INF
	for q in _mesh_pts(blk):
		if q.z > 0.99:
			hi = maxf(hi, q.y)
	check(hi > 1.05, "... and dragged up (its top %.3f)" % hi)
	ed.undo()
	check(_mesh_pts(blk) == v0, "one undo: back")
	# a click (no drag) on it: the pick grows - the whole solid - and nothing moves
	var v1 := _mesh_pts(blk)
	ct.set_meta("patch", {})
	ct.pick_patch(at)
	ev.call("down", at)
	ev.call("up", at)
	check(ct.picked_solid() == blk, "a click on the picked face: the whole solid")
	check(_mesh_pts(blk) == v1, "nothing moved")
	await _done(ed)


func test_merge_curves_by_shared_points() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	# three lines: a and b meet end to end (0.5 mm apart), c starts there too (0.5 mm off) but turns sharply;
	# d far away
	ct.add_curve({"kind": "line", "ctrl": PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0)]), "closed": false})
	ct.add_curve({"kind": "line", "ctrl": PackedVector3Array([Vector3(1.0005, 0, 0), Vector3(2, 0, 0.1)]), "closed": false})
	ct.add_curve({"kind": "line", "ctrl": PackedVector3Array([Vector3(1, 0, 0.0005), Vector3(0.9, 0, 1)]), "closed": false})
	ct.add_curve({"kind": "line", "ctrl": PackedVector3Array([Vector3(5, 0, 0), Vector3(6, 0, 0)]), "closed": false})
	for i in 4:
		ct.select(i, i > 0)
	ct.set_merge_dist(0.0001)
	check(ct.merge_curves_selected() == 0 and ct.curves.size() == 4, "ends 0.5 mm apart, a 0.1 mm merge distance: nothing joined")
	ct.set_merge_dist(0.001)
	check(ct.merge_curves_selected() == 1, "within 1 mm: one join")
	check(ct.curves.size() == 3, "three edges now (%d)" % ct.curves.size())
	var long_one := -1
	for i in ct.curves.size():
		if (ct.curves[i]["ctrl"] as PackedVector3Array).size() == 3:
			long_one = i
	check(long_one >= 0, "the straight pair made one - the sharp turn left apart")
	if long_one >= 0:
		var k: PackedVector3Array = ct.curves[long_one]["ctrl"]
		check(k[0].distance_to(Vector3(0, 0, 0)) < 1e-4 and k[2].distance_to(Vector3(2, 0, 0.1)) < 1e-4, "from one's start to the other's end (%s)" % k)
	ed.undo()
	check(ct.curves.size() == 4, "one undo: apart again")
	# a baked block's edges split, then merged back: one curve each again, its mesh as it was
	ed.new_model(true)
	var r := _block_with_side_point(ed)
	var blk: MeshInstance3D = r[0]
	var side: int = r[1]
	if side < 0:
		check(false, "a side edge")
		await _done(ed)
		return
	var n0: int = ct.curves.size()
	ct.select(side)
	ct.pick_point(side, 1)
	ct.separate_points()
	var v0 := _mesh_pts(blk)
	ct.select(-1)
	ct.solid_chosen(blk)
	check(ct.merge_curves_selected() >= 1, "the solid's edges merged")
	check(_mesh_pts(blk) == v0, "its mesh as it was")
	check(ct.curves.size() < n0 + 1, "the split edge one edge again (%d edges, was %d)" % [ct.curves.size(), n0])
	await _done(ed)


func test_curve_primitives() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	var want := {"box": 1.0, "cylinder": PI * 0.25, "prism": 1.5 * sqrt(3.0) * 0.25, "cone": PI * 0.25 / 3.0, "sphere": PI / 6.0,
		"torus": 2.0 * PI * PI * 0.35 * 0.0225}
	# (the whole of each shape curves: every edge of it - a box's 12 - and lines over its round walls)
	var edges := {"box": 12, "cylinder": 6, "prism": 8, "cone": 5, "sphere": 5, "torus": 8}
	for k in want:
		var u0: int = ed._undo.size()
		var p: MeshInstance3D = ct.add_curve_primitive(k)
		check(p != null and p.has_meta("curve_solid"), "%s: a solid from edges" % k)
		if p == null:
			continue
		var sp: Dictionary = p.get_meta("curve_solid")
		check(str(sp["kind"]) == "edges" and (sp["ids"] as Array).size() == int(edges[k]), "%s: %d edges, each a curve (%d)" % [k, edges[k], (sp["ids"] as Array).size()])
		check(ed._undo.size() == u0 + 1, "%s: added in one undo step" % k)
		var vol := Shapes.volume(p.mesh)
		check(absf(vol - float(want[k])) < float(want[k]) * 0.06, "%s: its volume %.4f (want %.4f)" % [k, vol, want[k]])
		var box: AABB = p.mesh.get_aabb()
		check(box.position.y > -0.01 and box.position.y < 0.01, "%s: on the ground (%.3f)" % [k, box.position.y])
	# the menu offers them with nothing picked
	ct.select(-1)
	var names := []
	for g in ct.menu_groups():
		for it in g:
			names.append(str(it[1]))
	check("Add sphere" in names and "Add box" in names, "the menu: Add edge box, sphere...")
	# reshaped: the solid follows its curve
	var bx: MeshInstance3D = ed.parts()[0]
	var top := -1
	for id in (bx.get_meta("curve_solid") as Dictionary)["ids"]:
		var ci: int = ct._curve_index(int(id))
		var on_top := true
		for q: Vector3 in ct.curves[ci]["ctrl"]:
			on_top = on_top and q.y > 0.99
		if on_top:
			top = ci
			break
	check(top >= 0, "an edge of its top face")
	if top >= 0:
		var before: Array = ct._state()
		var k: PackedVector3Array = ct.curves[top]["ctrl"]
		for j in k.size():
			k[j] += Vector3(0, 1, 0)
		ct.curves[top]["ctrl"] = k
		ct._changed("Move edge", before)
		check(bx.mesh.get_aabb().size.y > 1.4, "the box grew with its top edge (%.2f)" % bx.mesh.get_aabb().size.y)
	await _done(ed)


func test_picked_patch_shaded_in_3d() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	var r := _block_with_side_point(ed)
	var blk: MeshInstance3D = r[0]
	ct.solid_chosen(blk)
	ct._sync_pick_overlay()
	var mi: MeshInstance3D = ct.get_meta("pick_mi") if ct.has_meta("pick_mi") else null
	check(mi != null and mi.visible and mi.mesh == blk.mesh, "the solid picked: shaded in the 3D view (its own mesh, a skin over it)")
	check(not (mi in ed.parts()), "not one of the model's collections")
	check((mi.material_override as BaseMaterial3D).no_depth_test == false, "hidden where the solid hides it")
	var spec: Dictionary = blk.get_meta("curve_solid")
	var fs: Dictionary = ct._faces_of(spec)
	ct.set_meta("solid", 0)
	ct.set_meta("patch", {"part": blk.get_instance_id(), "ids": ct._face_ids(spec, fs, 0), "seed": Vector3.INF})
	ct._sync_pick_overlay()
	check(mi.visible and mi.mesh != blk.mesh and mi.mesh.get_surface_count() == 1, "a face: a mesh of its own triangles")
	ct.select(-1)
	ct._sync_pick_overlay()
	check(not mi.visible, "nothing picked: gone")
	await _done(ed)


func test_click_away_drops_the_solids_shading() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	var r := _block_with_side_point(ed)
	ct.solid_chosen(r[0])
	var mi: MeshInstance3D = ct.get_meta("pick_mi")
	check(mi.visible, "the solid picked: shaded")
	# a click on nothing (far off in a corner of the sky)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = Vector2(3, 3)
	ct.view_input(e)
	check(ct.picked_solid() == null, "let go")
	check(not mi.visible, "its shading gone with it")
	await _done(ed)
