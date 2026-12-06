extends "res://tests/curve_case.gd"
## Curve modeling's bake: a solid's recipe made into edge curves of its own, its mesh following them as
## points are dragged (smoothly, without folding), settling, lean joined curves.
## (Shared helpers: tests/curve_case.gd.)


func test_bake_solid() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	# a block 1 x 1 x 0.4 with a pocket in it (a circle cutting 0.2 deep from the bottom) and a round hole
	# right through it (a circle cutting the step's whole height) - edge roles inside one extrusion
	ct.add_curve(_rect(1.0, 1.0))
	ct.add_curve(_circle(Vector3(0.3, 0, 0.3), 0.15))
	ct.add_curve(_circle(Vector3(0.7, 0, 0.7), 0.1))
	ct.select(0)
	ct.select(1, true)
	ct.select(2, true)
	var block: MeshInstance3D = ct.make_part("extrude", 0.4)
	var spec: Dictionary = (block.get_meta("curve_solid") as Dictionary).duplicate(true)   # (a copy: set_recipe sees the change)
	spec["roles"] = {str(int(ct.curves[1]["id"])): "cut", str(int(ct.curves[2]["id"])): "cut", str(int(ct.curves[0]["id"])): "add"}
	spec["per"] = {str(int(ct.curves[1]["id"])): {"value": 0.2}}
	ed.select_part(block)
	ct.set_recipe(spec, "pocket")
	var v0 := Shapes.volume(block.mesh)
	var n_parts: int = ed.parts().size()
	ed.select_part(block)
	# the right-click menus have it: the view's (Curve modeling tab), the overview's, the Mesh tab's list
	var in_view := false
	for g in ct.menu_groups():
		for it in g:
			if str(it[1]) == "Bake ECurve object" and bool(it[5]):
				in_view = true
	check(in_view, "the view's right-click menu: Bake ECurve object")
	var lm: PopupMenu = ct.parts_menu(block)
	var in_list := false
	for i in lm.item_count:
		if lm.get_item_text(i).begins_with("Bake") and not lm.is_item_disabled(i):
			in_list = true
	check(in_list, "the Mesh tab's list menu: Bake")
	check(ct.bake_solid(block), "baked")
	var baked: Dictionary = block.get_meta("curve_solid")
	check(str(baked.get("kind")) == "edges", "one solid, its curves its edges (%s)" % baked.get("kind"))
	check(str(block.name).begins_with("Baked"), "named a baked solid (%s)" % block.name)
	check(ed.parts().size() == n_parts, "one solid before, one after")
	check(absf(Shapes.volume(block.mesh) - v0) < 0.002, "the same solid (%.4f vs %.4f)" % [Shapes.volume(block.mesh), v0])
	# its edges: the block's 12 straight ones, the hole's rim top and bottom, the pocket's mouth and floor
	var kinds := {}
	for id in baked["ids"]:
		var c: Dictionary = ct.curve_by_id(int(id))
		kinds[c["kind"]] = int(kinds.get(c["kind"], 0)) + 1
	check(int(kinds.get("line", 0)) == 12 and int(kinds.get("circle", 0)) == 4 and kinds.size() == 2, "12 straight edges, 4 round ones (%s)" % [kinds])
	check(ct.curves.size() == 16, "only its edges - the old edges gone (%d)" % ct.curves.size())
	for id in baked["ids"]:
		check((ct.curve_by_id(int(id))["ctrl"] as PackedVector3Array).size() <= 2, "each edge a few vertices")
	ed.select_part(block)
	ct._refresh_panel()
	check(not (ct._w("solid_value_row") as Control).visible, "no extrusion settings: only its edges shape it")
	ct.update_ghosts()
	check((ct.get_meta("ghost_nodes", []) as Array).is_empty(), "no ghosts: one solid")
	# a corner of the top raised 0.2: the edges meeting there go with it, the mesh's corner rises, the
	# bottom stays
	var corner := Vector3(1, 0.4, 1)
	var moved := 0
	for id in baked["ids"]:
		var ci: int = ct._curve_index(int(id))
		var k: PackedVector3Array = ct.curves[ci]["ctrl"]
		for m in k.size():
			if k[m].distance_to(corner) < 1e-4 and moved == 0:
				k[m] = corner + Vector3(0, 0.2, 0)
				ct.curves[ci]["ctrl"] = k
				ct._move_corner(ci, corner, corner + Vector3(0, 0.2, 0))
				moved += 1
	check(moved == 1, "a top corner found on an edge")
	var at_corner := 0
	for id in baked["ids"]:
		for q in (ct.curve_by_id(int(id))["ctrl"] as PackedVector3Array):
			if q.distance_to(corner + Vector3(0, 0.2, 0)) < 1e-4:
				at_corner += 1
	check(at_corner == 3, "the three edges at that corner all moved with it (%d)" % at_corner)
	ct.refresh_solids()
	var top := -INF
	var bottom := INF
	for vtx in (block.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		top = maxf(top, (vtx as Vector3).y)
		bottom = minf(bottom, (vtx as Vector3).y)
	check(absf(top - 0.6) < 1e-3 and absf(bottom) < 1e-3, "the mesh's corner rose to 0.6, the bottom stayed (%.3f, %.3f)" % [top, bottom])
	check(Shapes.volume(block.mesh) > v0 + 0.01, "more solid under the raised corner")
	# undo: the solid and its curves as before the bake
	ed.undo()
	check(str(block.get_meta("curve_solid").get("kind")) == "extrude" and block.get_meta("curve_solid").has("roles"), "undone: its recipe back")
	await _done(ed)


func test_bake_stacked_into_one() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	# a slab, and a smaller one stacked on it (only touching): the bake takes it in
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	var low: MeshInstance3D = ct.make_part("extrude", 0.2)
	var top := _circle(Vector3(0.5, 0.2, 0.5), 0.3)
	ct.add_curve(top)
	ct.select(1)
	var high: MeshInstance3D = ct.make_part("extrude", 0.3)
	var v0 := Shapes.volume(low.mesh) + Shapes.volume(high.mesh)
	ed.select_part(low)
	check(ct.bake_solid(low), "baked")
	check(not high.is_inside_tree() and ed.parts().size() == 1, "the stacked solid baked in")
	var spec: Dictionary = low.get_meta("curve_solid")
	check(str(spec.get("kind")) == "edges", "one solid, its curves its edges")
	check(absf(Shapes.volume(low.mesh) - v0) < 0.003, "the same solid (%.4f vs %.4f)" % [Shapes.volume(low.mesh), v0])
	await _done(ed)


func test_bake_takes_in_touching_solids() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	# a block, a separate positive solid overlapping it (not a tool of it), and one far away
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	var block: MeshInstance3D = ct.make_part("extrude", 0.4)
	ct.add_curve(_circle(Vector3(1.0, 0, 0.5), 0.3))
	ct.select(1)
	var knob: MeshInstance3D = ct.make_part("extrude", 0.6)
	ct.add_curve(_circle(Vector3(6, 0, 6), 0.3))
	ct.select(2)
	var far: MeshInstance3D = ct.make_part("extrude", 0.6)
	var v0 := Shapes.volume(block.mesh)
	var vk := Shapes.volume(knob.mesh)
	var overlap := 0.4 * PI * 0.09 * 0.5   # (half the knob's circle inside the block, 0.4 high)
	ed.select_part(block)
	check(ct.can_bake(block), "a plain solid with others around: Bake offered")
	check(ct.bake_solid(block), "baked")
	check(not knob.is_inside_tree() and far.is_inside_tree(), "the touching solid baked in (gone as a collection); the far one kept")
	check(ed.parts().size() == 2, "the baked solid and the far one")
	check(absf(Shapes.volume(block.mesh) - (v0 + vk - overlap)) < 0.01, "their union (%.4f vs %.4f)" % [Shapes.volume(block.mesh), v0 + vk - overlap])
	var spec: Dictionary = block.get_meta("curve_solid")
	check(str(spec.get("kind")) == "edges", "one baked solid: the block and the knob joined, its curves its edges")
	ed.undo()
	check(knob.is_inside_tree() and ed.parts().size() == 3, "undone: the knob a solid of its own again")
	await _done(ed)


func test_point_drag_free_and_baked_follows() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	ct.snap_grid = false
	# a point dragged along Y (the axis key while dragging): lifted off the plane - free in any axis
	var k: PackedVector3Array = ct.curves[0]["ctrl"]
	ct._drag = {"handle": [0, 2], "before": ct._state(), "x": Transform3D(), "own": {}, "moved": false,
		"press": ed.view.project(ed.model.global_transform * k[2]), "start": k[2], "axis": Vector3.UP}
	var up: Vector3 = ed.model.global_transform * (k[2] + Vector3(0, 0.3, 0))
	ct._drag_to(ed.view.project(up), false)
	ct._drag = {}
	var q: Vector3 = ct.curves[0]["ctrl"][2]
	check(absf(q.y - 0.3) < 0.02 and absf(q.x - 1.0) < 0.02, "the vertex went up along Y (%s)" % q)
	# a baked solid of it follows: its corner lifted 0.3 with the point
	var spec := {"kind": "baked", "ids": [int(ct.curves[0]["id"])], "value": 0.2, "segs": 30, "axis": -1}
	var m: ArrayMesh = ct.solid_of(spec)
	var hi := -INF
	for vtx in m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if (vtx as Vector3).distance_to(Vector3(1, (vtx as Vector3).y, 1)) < 1e-3:
			hi = maxf(hi, (vtx as Vector3).y)
	check(absf(hi - (q.y + 0.2)) < 0.02, "the baked solid's corner rose with the vertex (top %.3f)" % hi)
	await _done(ed)


func test_edges_matched_however_drawn() -> void:
	# a piece's top edge drawn from another corner and the other way round: its walls still run straight up
	var bot := _rect(1.0, 1.0)
	var top := _rect(1.0, 1.0)
	var k: PackedVector3Array = top["ctrl"]
	var r := PackedVector3Array()
	for i in [2, 1, 0, 3]:
		r.append(k[i] + Vector3(0, 0.5, 0))
	top["ctrl"] = r
	var m: ArrayMesh = CT.loft_piece([[bot, top]])
	check(m != null and absf(Shapes.volume(m) - 0.5) < 1e-3, "a straight block, not twisted (%.4f)" % (Shapes.volume(m) if m else -1.0))


func test_baked_mesh_follows_its_edges_smoothly() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	# a cylinder r 0.5, 1 high, baked: its faces - top, bottom (flat), its wall (a strip between the rims)
	ct.add_curve(_circle(Vector3.ZERO, 0.5))
	ct.select(0)
	var cyl: MeshInstance3D = ct.make_part("extrude", 1.0)
	ed.select_part(cyl)
	check(ct.bake_solid(cyl), "baked")
	var spec: Dictionary = cyl.get_meta("curve_solid")
	check(spec.has("mesh") and (spec["mesh"]["t"] as Array).size() / 3 > 200, "an even mesh of its own (%d triangles)" % ((spec["mesh"]["t"] as Array).size() / 3))
	# the top rim widened to r 0.75: the wall made again between the rims - a cone's frustum, smooth
	var top := {}
	for id in spec["ids"]:
		var c: Dictionary = ct.curve_by_id(int(id))
		if str(c["kind"]) == "circle" and (c["ctrl"][0] as Vector3).y > 0.5:
			top = c
	check(not top.is_empty(), "the top rim")
	var k: PackedVector3Array = top["ctrl"]
	k[1] = k[0] + (k[1] - k[0]) * 1.5
	top["ctrl"] = k
	ct.refresh_solids()
	var want := PI * 1.0 / 3.0 * (0.25 + 0.5 * 0.75 + 0.5625)
	check(absf(Shapes.volume(cyl.mesh) - want) < want * 0.04, "a frustum's volume (%.4f vs %.4f)" % [Shapes.volume(cyl.mesh), want])
	# smooth: neighbouring faces on the wall meet nearly flat (no folds)
	var a := (cyl.mesh as ArrayMesh).surface_get_arrays(0)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var fn := {}
	for i in range(0, ix.size(), 3):
		var nn := (vs[ix[i + 2]] - vs[ix[i]]).cross(vs[ix[i + 1]] - vs[ix[i]]).normalized()
		for j in 3:
			var p0 := Vector3i((vs[ix[i + j]] * 1e4).round())
			var p1 := Vector3i((vs[ix[i + (j + 1) % 3]] * 1e4).round())
			var ek := str([p0, p1]) if str(p0) < str(p1) else str([p1, p0])
			if not fn.has(ek):
				fn[ek] = []
			fn[ek].append(nn)
	var folds := 0
	for ek in fn:
		var f: Array = fn[ek]
		if f.size() == 2:
			var d := rad_to_deg((f[0] as Vector3).angle_to(f[1]))
			if d > 25.0 and d < 60.0:
				folds += 1
	check(folds == 0, "no folds - every edge inside a face nearly flat (%d)" % folds)
	await _done(ed)


func test_curves_hidden_behind_solids() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	ct.make_part("extrude", 0.4)
	ct.add_curve(_circle(Vector3(0.5, 0, 0.5), 0.2))   # (under the block's top: on its bottom face)
	ed.view.set_view("top")
	ed.view.frame(AABB(Vector3(-0.5, -0.5, -0.5), Vector3(2, 2, 2)))
	await tree.process_frame
	ct._begin_occ(false)
	var mx: Transform3D = ct._mx()
	check(ct._hidden(mx * Vector3(0.7, 0, 0.5)), "an edge under the block's top is hidden from above")
	check(not ct._hidden(mx * Vector3(0.5, 0.4, 0.0)), "the top's own edge isn't hidden by the face it bounds")
	check(not ct._hidden(mx * Vector3(1.5, 0, 0.5)), "a vertex beside the block shows")
	ct._end_occ()
	# picking skips the hidden curve: a click over it picks nothing of it
	var i: int = ct.pick(ed.view.project(mx * Vector3(0.7, 0, 0.5)))
	check(i != 1, "the hidden circle isn't picked (%d)" % i)
	await _done(ed)


func test_double_click_inserts_point() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.add_curve(_circle(Vector3(3, 0, 0.5), 0.5))
	ed.view.set_view("top")
	ed.view.frame(AABB(Vector3(-0.5, -0.5, -0.5), Vector3(4.5, 1, 2)))
	await tree.process_frame
	var mx: Transform3D = ct._mx()
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.double_click = true
	ev.position = ed.view.project(mx * Vector3(0.5, 0, 0))
	check(ct.view_input(ev), "the double-click was the edge tools'")
	var k: PackedVector3Array = ct.curves[0]["ctrl"]
	check(k.size() == 5 and k[1].distance_to(Vector3(0.5, 0, 0)) < 0.02, "a vertex put in between the first two (%s)" % k)
	var sh: PackedByteArray = ct.curves[0].get("sharp", PackedByteArray())
	check(str(ct.curves[0]["kind"]) == "path" and sh.size() == 5 and sh[1] == 0 and sh[0] == 1 and sh[2] == 1, "the new vertex smooth, the old corners kept (%s %s)" % [ct.curves[0]["kind"], sh])
	ed.undo()
	check((ct.curves[0]["ctrl"] as PackedVector3Array).size() == 4, "undone")
	# a circle: a path through points on it, the same shape, the new point where clicked
	var before: PackedVector3Array = CT.sample(ct.curves[1])
	var on := Vector3(3, 0, 0.5) + Vector3(0.5, 0, 0).rotated(Vector3.UP, 1.0)
	check(ct.insert_point(ed.view.project(mx * on)), "a vertex put into the circle")
	var c: Dictionary = ct.curves[1]
	check(str(c["kind"]) == "path" and (c["ctrl"] as PackedVector3Array).size() == 9, "the circle as a path of 9 vertices (%s %d)" % [c["kind"], (c["ctrl"] as PackedVector3Array).size()])
	var worst := 0.0
	for q in CT.sample(c):
		worst = maxf(worst, absf(q.distance_to(Vector3(3, 0, 0.5)) - 0.5))
	check(worst < 0.003, "still the same circle (off by %.4f)" % worst)
	check(CT.sample(c)[0].distance_to(before[0]) < 1e-3, "starting where it did")
	await _done(ed)


func test_baked_side_edge_shapes_its_walls() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	# a block 1 x 1 x 1, baked; a point put in the middle of one of its standing corner edges and pulled out
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	var blk: MeshInstance3D = ct.make_part("extrude", 1.0)
	ed.select_part(blk)
	check(ct.bake_solid(blk), "baked")
	var spec: Dictionary = blk.get_meta("curve_solid")
	var side := -1
	for i in ct.curves.size():
		var k: PackedVector3Array = ct.curves[i]["ctrl"]
		if k.size() == 2 and absf(k[0].x - k[1].x) < 1e-4 and absf(k[0].z - k[1].z) < 1e-4 and k[0].distance_to(Vector3(1, k[0].y, 1)) < 1e-4:
			side = i
	check(side >= 0, "its corner edge at (1, 1) standing up")
	if side < 0:
		await _done(ed)
		return
	var c: Dictionary = ct.curves[side]
	var k: PackedVector3Array = c["ctrl"]
	k.insert(1, Vector3(1.3, 0.5, 1.3))   # (pulled out 0.3 each way at half height)
	c["ctrl"] = k
	ct.refresh_solids()
	# the mesh's points at half height near that corner went out with it; the walls bent smoothly
	var vs: PackedVector3Array = (blk.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var far := 0.0
	var mid_wall := 0.0
	for q in vs:
		if absf(q.y - 0.5) < 0.06:
			far = maxf(far, q.x + q.z)
			if absf(q.z - 0.5) < 0.06:
				mid_wall = maxf(mid_wall, q.x)   # (the x = 1 wall halfway along: bent part way)
	check(far > 2.5, "the corner went out with its edge (x + z %.3f, want 2.6)" % far)
	check(mid_wall > 1.03 and mid_wall < 1.2, "the wall beside it followed part way (x %.3f)" % mid_wall)
	check((spec.get("fv", []) as Array).size() > 0 and spec.get("tied", false), "its side rows made its edge's vertices")
	await _done(ed)


func test_point_smooth_or_sharp_menu() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	ed.view.set_view("top")
	ed.view.frame(AABB(Vector3(-0.5, -0.5, -0.5), Vector3(2, 1, 2)))
	await tree.process_frame
	var at: Vector2 = ct._screen(Vector3(1, 0, 0))
	var items: Array = ct.point_items(at)
	check(items.size() == 2 and str(items[0][1]) == "Smooth vertex" and bool(items[0][5]) and not bool(items[1][5]), "a line's corner: Smooth on offer, Sharp not (%s)" % [items.map(func(x): return [x[1], x[5]])])
	var groups: Array = ct.menu_groups(at)
	check(str(groups[0][0][1]) == "Smooth vertex", "first in the right-click menu")
	(items[0][4] as Callable).call()
	var c: Dictionary = ct.curves[0]
	check(str(c["kind"]) == "path" and (c["sharp"] as PackedByteArray) == PackedByteArray([1, 0, 1, 1]), "a path now, that vertex smooth (%s %s)" % [c["kind"], c.get("sharp")])
	var s := CT.sample(c)
	var bent := false
	for q in s:
		if q.x > 1.02:
			bent = true   # (the side round the smooth point bulges past the old corner's line)
	check(bent and s.size() > 8, "curved through it (%d vertices)" % s.size())
	(ct.point_items(at)[1][4] as Callable).call()
	check((ct.curves[0]["sharp"] as PackedByteArray)[1] == 1, "sharp again")
	check(CT.sample(ct.curves[0]).size() == 4, "straight sides again")
	ed.undo()
	ed.undo()
	check(str(ct.curves[0]["kind"]) == "line", "undone to the line")
	check(ct.point_items(Vector2(-500, -500)).is_empty(), "nothing away from a vertex")
	await _done(ed)


func test_double_click_dissolves_point() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	ed.view.set_view("top")
	ed.view.frame(AABB(Vector3(-0.5, -0.5, -0.5), Vector3(2, 1, 2)))
	await tree.process_frame
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.double_click = true
	ev.position = ct._screen(Vector3(1, 0, 0))
	check(ct.view_input(ev), "the double-click on the vertex was the edge tools'")
	var k: PackedVector3Array = ct.curves[0]["ctrl"]
	check(k.size() == 3 and not Vector3(1, 0, 0) in k, "that corner gone - a triangle (%s)" % k)
	ev.position = ct._screen(Vector3(1, 0, 1))
	ct.view_input(ev)
	check((ct.curves[0]["ctrl"] as PackedVector3Array).size() == 3, "a closed edge keeps three vertices")
	ct._drag = {}
	ed.undo()
	check((ct.curves[0]["ctrl"] as PackedVector3Array).size() == 4, "undone (%s, %s)" % [ct.curves[0]["ctrl"], ed._undo.map(func(e): return e.get("name") if e is Dictionary else str(e))])
	# an arc's middle point: a straight line between its ends
	ct.add_curve({"kind": "arc", "ctrl": PackedVector3Array([Vector3(3, 0, 0), Vector3(3.5, 0, 0.5), Vector3(4, 0, 0)]), "closed": false, "n": Vector3.UP})
	check(ct.dissolve_point(1, 1) and str(ct.curves[1]["kind"]) == "line", "the arc made a line")
	await _done(ed)


func test_baked_recess_side_edge_stays_in_its_walls() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	# a block 1 x 1 x 1 with a recess cut in its x = 1 side, from the bottom to half way up (the recess's
	# outline a Cut edge of the block's extrusion, 0.5 high of its own)
	ct.add_curve(_rect(1.0, 1.0))
	ct.add_curve({"kind": "line", "ctrl": PackedVector3Array([Vector3(0.8, 0, 0.3), Vector3(1.2, 0, 0.3), Vector3(1.2, 0, 0.7), Vector3(0.8, 0, 0.7)]), "closed": true, "n": Vector3.UP})
	ct.select(0)
	ct.select(1, true)
	var blk: MeshInstance3D = ct.make_part("extrude", 1.0)
	var rs: Dictionary = (blk.get_meta("curve_solid") as Dictionary).duplicate(true)
	rs["roles"] = {str(int(ct.curves[0]["id"])): "add", str(int(ct.curves[1]["id"])): "cut"}
	rs["per"] = {str(int(ct.curves[1]["id"])): {"value": 0.5}}
	ed.select_part(blk)
	ct.set_recipe(rs, "recess")
	var v_before := Shapes.volume(blk.mesh)
	check(ct.bake_solid(blk), "baked")
	check(absf(Shapes.volume(blk.mesh) - v_before) < 1e-3, "the same solid - the recess kept (%.4f vs %.4f)" % [Shapes.volume(blk.mesh), v_before])
	var spec: Dictionary = blk.get_meta("curve_solid")
	# the recess's side edge on the block's face: x = 1, z = 0.3, from y 0 to 0.5
	var side := -1
	for i in ct.curves.size():
		var k: PackedVector3Array = ct.curves[i]["ctrl"]
		if k.size() == 2 and k[0].distance_to(Vector3(1, k[0].y, 0.3)) < 1e-3 and k[1].distance_to(Vector3(1, k[1].y, 0.3)) < 1e-3 and absf(k[0].y - k[1].y) > 0.4:
			side = i
	check(side >= 0, "the recess's side edge")
	if side < 0:
		await _done(ed)
		return
	var a := (blk.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var k: PackedVector3Array = ct.curves[side]["ctrl"]
	ct.curves[side]["ctrl"] = PackedVector3Array([k[0], Vector3(1.1, 0.25, 0.3), k[1]])   # (a point put in its middle, pulled out - its own way round kept)
	ct.refresh_solids()
	var b := (blk.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	# above the recess (y > 0.55) nothing moved; the edge's middle went out with it
	var worst := 0.0
	var out := 0.0
	for q in b:
		if q.y > 0.55:
			var near := INF
			for p in a:
				near = minf(near, p.distance_to(q))
			worst = maxf(worst, near)
		if absf(q.y - 0.25) < 0.04 and absf(q.z - 0.3) < 0.02:
			out = maxf(out, q.x)
	check(worst < 5e-3, "the wall above the recess stays put - a few mm at most, the bend fading past its corner (moved %.4f)" % worst)
	var ci := -1
	for j in spec["chains"].size():
		if int(spec["chains"][j]["id"]) == int(ct.curves[side]["id"]):
			ci = j
	var n_on := 0
	for e in spec.get("fv", []):
		if int(e[1]) == ci:
			n_on += 1
	check(out > 1.08, "the edge's middle went out (x %.3f; %d vertices on it)" % [out, n_on])
	# closed all over: every edge of its mesh has a face either side (no cracks between walls)
	var tt: Array = spec["mesh"]["t"]
	var ecount := {}
	for ti in range(0, tt.size(), 3):
		for j in 3:
			var x: int = tt[ti + j]
			var y: int = tt[ti + (j + 1) % 3]
			var ek := "%d,%d" % [mini(x, y), maxi(x, y)]
			ecount[ek] = int(ecount.get(ek, 0)) + 1
	var open_n := 0
	for ek in ecount:
		if int(ecount[ek]) == 1:
			open_n += 1
	check(open_n == 0, "its mesh closed - no open edges (%d)" % open_n)
	await _done(ed)


func test_point_drag_smart_axis() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	ct.snap_grid = false
	ed.view.yaw = deg_to_rad(-30.0)
	ed.view.pitch = deg_to_rad(-25.0)
	ed.view.frame(AABB(Vector3(-0.5, -0.5, -0.5), Vector3(2, 1, 2)))
	await tree.process_frame
	var mx: Transform3D = ed.model.global_transform
	var k: PackedVector3Array = ct.curves[0]["ctrl"]
	var press: Vector2 = ed.view.project(mx * k[2]) + Vector2(4, 3)   # (pressed a little off the point)
	ct._drag = {"handle": [0, 2], "before": ct._state(), "x": Transform3D(), "own": {}, "press": press, "start": k[2], "moved": false}
	# a couple of pixels: nothing moves (no jump to under the mouse)
	ct._drag_to(press + Vector2(2, 1), false)
	check((ct.curves[0]["ctrl"][2] as Vector3).is_equal_approx(Vector3(1, 0, 1)), "still for the first pixels")
	# dragged straight up the screen: along Y, and only Y
	var up_dir: Vector2 = ct._axis_on_screen(k[2], 1).normalized()
	ct._drag_to(press + up_dir * 80.0, false)
	var q: Vector3 = ct.curves[0]["ctrl"][2]
	check(ct._drag.get("axis") == Vector3.UP, "Y picked from the drag's direction (%s)" % [ct._drag.get("axis")])
	check(absf(q.x - 1.0) < 1e-5 and absf(q.z - 1.0) < 1e-5 and q.y > 0.05, "moved along Y only (%s)" % q)
	# X while dragging: along X now, from where it started
	var ev := InputEventKey.new()
	ev.keycode = KEY_X
	ev.pressed = true
	ct.key(ev)
	ct._drag_to(press + ct._axis_on_screen(k[2], 0).normalized() * 60.0, false)
	q = ct.curves[0]["ctrl"][2]
	check(absf(q.y) < 1e-5 and absf(q.z - 1.0) < 1e-5 and q.x > 1.05, "then along X only (%s)" % q)
	# smooth - no snapping, even with the grid on; Ctrl: whole grid steps from where it started
	ct.snap_grid = true
	ct._drag_to(press + ct._axis_on_screen(k[2], 0).normalized() * 61.0, false)
	q = ct.curves[0]["ctrl"][2]
	var steps: float = (q.x - 1.0) / ct.grid_step
	check(absf(steps - roundf(steps)) > 1e-3, "smooth, not on a grid step (%.4f)" % q.x)
	ct._drag_to(press + ct._axis_on_screen(k[2], 0).normalized() * 61.0, true)
	q = ct.curves[0]["ctrl"][2]
	steps = (q.x - 1.0) / ct.grid_step
	check(absf(steps - roundf(steps)) < 1e-4, "Ctrl: grid steps from the start (%.4f)" % q.x)
	ct._drag = {}
	await _done(ed)


func test_point_drag_guides() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.add_curve({"kind": "line", "ctrl": PackedVector3Array([Vector3(2, 0.3, 0), Vector3(2, 0.3, 1)]), "closed": false, "n": Vector3.UP})
	ct.add_curve(_rect(0.5, 0.5))
	ct.curves[2]["ctrl"] = PackedVector3Array([Vector3(3, 0, 0), Vector3(3.5, 0, 0), Vector3(3.5, 0, 0.5), Vector3(3, 0, 0.5)])
	ct.select(2)
	ct.make_part("extrude", 0.5)   # (a block: its top a flat face at y 0.5)
	ct.select(0)
	ed.view.yaw = deg_to_rad(-30.0)
	ed.view.pitch = deg_to_rad(-20.0)
	ed.view.frame(AABB(Vector3(-0.5, -0.5, -0.5), Vector3(4.5, 1.5, 2)))
	await tree.process_frame
	var mx: Transform3D = ed.model.global_transform
	var k: PackedVector3Array = ct.curves[0]["ctrl"]
	var press: Vector2 = ed.view.project(mx * k[2])
	ct._drag = {"handle": [0, 2], "before": ct._state(), "x": Transform3D(), "own": {}, "press": press, "start": k[2], "moved": false, "axis": Vector3.UP}
	# near the other line's height (0.3): snapped onto it, its guide shown
	ct._drag_to(ed.view.project(mx * Vector3(1, 0.297, 1)), false)
	var q: Vector3 = ct.curves[0]["ctrl"][2]
	check(absf(q.y - 0.3) < 1e-6, "snapped to the other vertex's height (%.4f)" % q.y)
	var gs: Array = ct._drag.get("guides", [])
	check(gs.size() == 1 and str(gs[0]["kind"]) == "point", "a guide from that vertex (%s)" % [gs.map(func(g): return g["kind"])])
	# well away from any level: smooth, no guide
	ct._drag_to(ed.view.project(mx * Vector3(1, 0.4, 1)), false)
	q = ct.curves[0]["ctrl"][2]
	check(absf(q.y - 0.4) < 0.01, "free between (%.4f)" % q.y)
	check((ct._drag.get("guides", []) as Array).is_empty(), "no guide there")
	# near the block's top (y 0.5): level with that flat face
	ct._drag_to(ed.view.project(mx * Vector3(1, 0.497, 1)), false)
	q = ct.curves[0]["ctrl"][2]
	check(absf(q.y - 0.5) < 1e-6, "level with the flat face (%.4f)" % q.y)
	gs = ct._drag.get("guides", [])
	check(gs.size() == 1 and str(gs[0]["kind"]) == "face", "a face guide")
	# Guides off: smooth there too
	ct.set_meta("guides_off", true)
	ct._drag_to(ed.view.project(mx * Vector3(1, 0.497, 1)), false)
	q = ct.curves[0]["ctrl"][2]
	check(absf(q.y - 0.5) > 1e-4, "guides off: not snapped (%.4f)" % q.y)
	ct.remove_meta("guides_off")
	ct._drag = {}
	await _done(ed)


func test_baked_flat_face_follows_without_folding() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	# a block 1 x 1 x 0.4 with a round notch cut in its side (a Cut edge of its extrusion); baked; the notch's
	# top arc pushed well out
	ct.add_curve(_rect(1.0, 1.0))
	ct.add_curve(_circle(Vector3(1.0, 0, 0.5), 0.3))
	ct.select(0)
	ct.select(1, true)
	var blk: MeshInstance3D = ct.make_part("extrude", 0.4)
	var rs: Dictionary = (blk.get_meta("curve_solid") as Dictionary).duplicate(true)
	rs["roles"] = {str(int(ct.curves[0]["id"])): "add", str(int(ct.curves[1]["id"])): "cut"}
	ed.select_part(blk)
	ct.set_recipe(rs, "notch")
	check(ct.bake_solid(blk), "baked")
	var spec: Dictionary = blk.get_meta("curve_solid")
	var top := -1
	for i in ct.curves.size():
		var c: Dictionary = ct.curves[i]
		if str(c["kind"]) == "arc" and absf((c["ctrl"][0] as Vector3).y - 0.4) < 1e-3:
			top = i
	check(top >= 0, "the notch's top arc")
	if top < 0:
		await _done(ed)
		return
	# the top face has points inside it now (not just its edges')
	var tv: Array = spec["mesh"]["v"]
	var inner := 0
	for j in range(0, tv.size(), 3):
		if absf(tv[j + 1] - 0.4) < 1e-4 and tv[j] > 0.1 and tv[j] < 0.6 and tv[j + 2] > 0.2 and tv[j + 2] < 0.8:
			inner += 1
	check(inner > 5, "vertices inside the top face (%d)" % inner)
	var before: Array = ct._state()
	var k: PackedVector3Array = ct.curves[top]["ctrl"]
	k[1] = Vector3(0.55, 0.4, 0.5)   # (the arc's middle pushed 0.15 into the block)
	ct.curves[top]["ctrl"] = k
	ct.refresh_solids()
	ct._changed("Move edge vertex", before)   # (let go: settled, folds untangled)
	# no triangle of the top face turned over
	var a := (blk.mesh as ArrayMesh).surface_get_arrays(0)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var flipped := 0
	var on_top := 0
	var area_all := 0.0
	var area_bad := 0.0
	for i in range(0, ix.size(), 3):
		var p0 := vs[ix[i]]
		var p1 := vs[ix[i + 1]]
		var p2 := vs[ix[i + 2]]
		if absf(p0.y - 0.4) < 1e-3 and absf(p1.y - 0.4) < 1e-3 and absf(p2.y - 0.4) < 1e-3:
			on_top += 1
			var cr := (p2 - p0).cross(p1 - p0)
			area_all += cr.length() * 0.5
			if cr.y < -1e-9:
				flipped += 1
				area_bad += cr.length() * 0.5
	# (an edge pushed this far: at most a few specks - slivers along the rim where it curves in)
	check(on_top > 10 and area_bad < area_all * 0.015, "the top face faces up - turned over: %d of %d, %.3f%% of it" % [flipped, on_top, area_bad / maxf(area_all, 1e-9) * 100.0])
	# quads: most of it in pairs of triangles making squares-ish quads (its columns and rows)
	check(on_top < 1200, "a lean grid, not a fan of slivers (%d)" % on_top)
	await _done(ed)


func test_edit_settles_baked_mesh_and_wireframe() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	# a cylinder baked; its top rim widened as one edit (the way a drag ends): the mesh settles
	ct.add_curve(_circle(Vector3.ZERO, 0.5))
	ct.select(0)
	var cyl: MeshInstance3D = ct.make_part("extrude", 1.0)
	ed.select_part(cyl)
	check(ct.bake_solid(cyl), "baked")
	var spec0: Dictionary = (cyl.get_meta("curve_solid") as Dictionary).duplicate(true)
	var n0: int = (spec0["mesh"]["t"] as Array).size() / 3
	var top := -1
	for i in ct.curves.size():
		if str(ct.curves[i]["kind"]) == "circle" and (ct.curves[i]["ctrl"][0] as Vector3).y > 0.5:
			top = i
	var before: Array = ct._state()
	var k: PackedVector3Array = ct.curves[top]["ctrl"]
	k[1] = k[0] + (k[1] - k[0]) * 2.0   # (a cone's flare: the wall bends a lot - finer there)
	ct.curves[top]["ctrl"] = k
	ct.refresh_solids()
	ct._changed("Move edge vertex", before)
	var spec: Dictionary = cyl.get_meta("curve_solid")
	var n1: int = (spec["mesh"]["t"] as Array).size() / 3
	check(JSON.stringify(spec["c0"][str(int(ct.curves[top]["id"]))]) == JSON.stringify(ct.to_json([ct.curves[top]])[0]), "settled: its edges now its start")
	# closed, and the same shape (a frustum r 0.5 -> 1.0, 1 high)
	var tt: Array = spec["mesh"]["t"]
	var ecount := {}
	for ti in range(0, tt.size(), 3):
		for j in 3:
			var x: int = tt[ti + j]
			var y: int = tt[ti + (j + 1) % 3]
			var ek := "%d,%d" % [mini(x, y), maxi(x, y)]
			ecount[ek] = int(ecount.get(ek, 0)) + 1
	var open_n := 0
	for ek in ecount:
		if int(ecount[ek]) == 1:
			open_n += 1
	check(open_n == 0, "closed after settling (%d open)" % open_n)
	var want := PI / 3.0 * (0.25 + 0.5 + 1.0)
	check(absf(Shapes.volume(cyl.mesh) - want) < want * 0.05, "the frustum's volume (%.4f vs %.4f)" % [Shapes.volume(cyl.mesh), want])
	check(n1 >= n0, "as fine or finer (%d -> %d triangles)" % [n0, n1])
	# every triangle facing out (the wall away from the axis, the caps up and down): none inside out
	var am := (cyl.mesh as ArrayMesh).surface_get_arrays(0)
	var mvs: PackedVector3Array = am[Mesh.ARRAY_VERTEX]
	var mix: PackedInt32Array = am[Mesh.ARRAY_INDEX]
	var a_all := 0.0
	var a_in := 0.0
	for i in range(0, mix.size(), 3):
		var q0 := mvs[mix[i]]
		var q1 := mvs[mix[i + 1]]
		var q2 := mvs[mix[i + 2]]
		var nn := (q2 - q0).cross(q1 - q0)
		var cen := (q0 + q1 + q2) / 3.0
		var out := Vector3(cen.x, 0, cen.z)
		if absf(cen.y - 1.0) < 1e-3:
			out = Vector3.UP
		elif absf(cen.y) < 1e-3:
			out = Vector3.DOWN
		a_all += nn.length()
		if nn.dot(out) < 0.0:
			a_in += nn.length()
	check(a_in < a_all * 0.005, "facing out (inside out: %.3f%%)" % (a_in / maxf(a_all, 1e-9) * 100.0))
	# quads: most triangles paired across their longest side into a quad (lying nearly flat together)
	var st: Array = spec["mesh"]["t"]
	var smv: Array = spec["mesh"]["v"]
	var sv := PackedVector3Array()
	for i in range(0, smv.size(), 3):
		sv.append(Vector3(smv[i], smv[i + 1], smv[i + 2]))
	var e_t := {}
	var t_long := []
	var t_n := []
	for i in range(0, st.size(), 3):
		var tr := [int(st[i]), int(st[i + 1]), int(st[i + 2])]
		t_n.append((sv[tr[2]] - sv[tr[0]]).cross(sv[tr[1]] - sv[tr[0]]).normalized())
		var lk := ""
		var ll := -1.0
		for j in 3:
			var ek := "%d,%d" % [mini(tr[j], tr[(j + 1) % 3]), maxi(tr[j], tr[(j + 1) % 3])]
			if not e_t.has(ek):
				e_t[ek] = []
			e_t[ek].append(i / 3)
			var l := sv[tr[j]].distance_to(sv[tr[(j + 1) % 3]])
			if l > ll:
				ll = l
				lk = ek
		t_long.append(lk)
	var in_quads := 0
	for ek in e_t:
		var ts: Array = e_t[ek]
		if ts.size() == 2 and t_long[ts[0]] == ek and t_long[ts[1]] == ek and (t_n[ts[0]] as Vector3).dot(t_n[ts[1]]) > 0.85:
			in_quads += 2
	check(in_quads >= (st.size() / 3) * 0.8, "quads: %d of %d triangles in quads" % [in_quads, st.size() / 3])
	# undo: the mesh as it was
	ed.undo()
	var back: Dictionary = cyl.get_meta("curve_solid")
	check((back["mesh"]["t"] as Array).size() / 3 == n0, "undo: the mesh as it was")
	# the wireframe: on, drawn over the part, its quads' diagonals left out
	ed.toggle_wire()
	ed.update_wire()
	var wm: MeshInstance3D = ed.get_meta("wire_mi")
	var lines: int = (wm.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 2 if (wm.mesh as ArrayMesh).get_surface_count() > 0 else 0
	var tris: int = (cyl.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3
	check(wm.visible and lines > 0 and lines < tris * 1.4, "a wireframe of quads (%d lines for %d triangles)" % [lines, tris])
	# a primitive part (a SphereMesh - no surface_get_primitive_type()) wired too, not an error
	var ball := MeshInstance3D.new()
	ball.mesh = SphereMesh.new()
	cyl.get_parent().add_child(ball)
	ball.owner = cyl.owner
	ed.update_wire()
	var lines2: int = (wm.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 2
	check(ed.parts().has(ball) and lines2 > lines, "a sphere part wired too (%d lines, %d before)" % [lines2, lines])
	check(ed._surface_of_face(ball, 10) == 0, "a click on a sphere part: its surface found (no error)")
	check(LodKit.tris(ball.mesh, 0) > 0 and LodKit.verts(ball.mesh, 0) > 0, "a primitive's counts")
	ball.free()
	ed.toggle_wire()
	check(not wm.visible, "off again")
	await _done(ed)


func test_settle_rebuilds_stretched_walls() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	var blk: MeshInstance3D = ct.make_part("extrude", 0.5)
	ed.select_part(blk)
	check(ct.bake_solid(blk), "baked")
	# a top corner pulled 0.6 out (on every edge that has it): the two walls at it stretched at the top
	var before: Array = ct._state()
	var hit := 0
	for i in ct.curves.size():
		var k: PackedVector3Array = ct.curves[i]["ctrl"]
		var ch := false
		for j in k.size():
			if k[j].distance_to(Vector3(1, 0.5, 1)) < 1e-3:
				k[j] = Vector3(1.6, 0.5, 1.6)
				ch = true
		if ch:
			ct.curves[i]["ctrl"] = k
			hit += 1
	check(hit >= 2, "the corner on its edges (%d)" % hit)
	ct.refresh_solids()
	ct._changed("Move edge vertex", before)
	var spec: Dictionary = blk.get_meta("curve_solid")
	var EN = load("res://scripts/editor/mesh/edge_net.gd")
	check(EN._open_edges(PackedInt32Array(spec["mesh"]["t"])) == 0, "closed after settling")
	# the stretched wall's columns: none much longer than the wall is tall (no fanning)
	var mv: Array = spec["mesh"]["v"]
	var t: Array = spec["mesh"]["t"]
	var worst := 0.0
	for i in range(0, t.size(), 3):
		for j in 3:
			var a := int(t[i + j])
			var b := int(t[i + (j + 1) % 3])
			var pa := Vector3(mv[a * 3], mv[a * 3 + 1], mv[a * 3 + 2])
			var pb := Vector3(mv[b * 3], mv[b * 3 + 1], mv[b * 3 + 2])
			if absf(pa.y - pb.y) > 0.4:   # (bottom to top)
				worst = maxf(worst, Vector2(pa.x - pb.x, pa.z - pb.z).length())
	check(worst < 0.75, "columns run across the walls, not fanned (longest lean %.3f)" % worst)
	await _done(ed)


func test_cut_into_baked_solid_follows_its_curve() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	var blk: MeshInstance3D = ct.make_part("extrude", 0.5)
	ed.select_part(blk)
	check(ct.bake_solid(blk), "baked")
	# a new circle extruded and cut from the baked solid: a Boolean modifier (Difference) on it, the
	# cylinder its operand - the baked solid itself kept as it is
	ct.add_curve(_circle(Vector3(0.5, 0, 0.5), 0.2))
	ct.select(ct.curves.size() - 1)
	var cyl: MeshInstance3D = ct.make_part("extrude", 0.5)
	var vb := Shapes.volume(blk.mesh)
	check(ed.boolean("difference", blk, cyl, true), "a Boolean modifier on the baked solid")
	var spec: Dictionary = blk.get_meta("curve_solid")
	check(str(spec.get("kind", "")) == "edges" and absf(Shapes.volume(blk.mesh) - vb) < 1e-4, "the baked solid itself as it was (%s)" % spec.get("kind"))
	var v0 := Shapes.volume(ed.mods.result_of(blk))
	check(absf(v0 - (vb - PI * 0.04 * 0.5)) < 0.01, "the result: the hole cut (%.4f)" % v0)
	# the circle grown: the hole with it - the solid loses more
	var c: Dictionary = ct.curves[ct.curves.size() - 1]
	var k: PackedVector3Array = c["ctrl"]
	k[1] = k[0] + (k[1] - k[0]) * 1.5
	c["ctrl"] = k
	ct.refresh_solids()
	var v1 := Shapes.volume(ed.mods.result_of(blk))
	check(v1 < v0 - 0.02, "the cut grew with its circle (%.4f -> %.4f)" % [v0, v1])
	await _done(ed)


func test_view_turns_round_the_selection() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	var blk: MeshInstance3D = ct.make_part("extrude", 0.5)
	ct.add_curve(_circle(Vector3(3, 0, 0), 0.2))
	var mx: Transform3D = ed.model.global_transform
	# a solid selected (no curve): round its middle
	ct.select(-1)
	ed.select_part(blk)
	ed._drag_started += 1
	var pv: Vector3 = ed._orbit_pivot()
	check(pv.distance_to(blk.global_transform * blk.mesh.get_aabb().get_center()) < 1e-3, "a solid: round its middle (%s)" % pv)
	# a curve picked: round the curve (smaller than the solid)
	ct.select(1)
	ed._drag_started += 1
	pv = ed._orbit_pivot()
	check(pv.distance_to(mx * Vector3(3, 0, 0)) < 1e-3, "an edge: round its middle (%s)" % pv)
	# a point of it pressed: round that point
	ct.set_meta("last_handle", [1, 1])
	ed._drag_started += 1
	pv = ed._orbit_pivot()
	check(pv.distance_to(mx * Vector3(3.2, 0, 0)) < 1e-3, "a vertex: round it (%s)" % pv)
	await _done(ed)


func test_bake_makes_lean_joined_curves() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	# a block with a round cut through its corner (a Cut edge of its extrusion), baked (creases of curved
	# walls, junctions). (It was: a block baked, a cylinder cut from it as a live step, baked again - a cut
	# from a baked solid is a Boolean modifier now, which the bake leaves a modifier.)
	ct.add_curve(_rect(1.0, 1.0))
	ct.add_curve(_circle(Vector3(1.0, 0, 1.0), 0.3))
	ct.select(0)
	ct.select(1, true)
	var blk: MeshInstance3D = ct.make_part("extrude", 0.5)
	var rs: Dictionary = (blk.get_meta("curve_solid") as Dictionary).duplicate(true)
	rs["roles"] = {str(int(ct.curves[0]["id"])): "add", str(int(ct.curves[1]["id"])): "cut"}
	ed.select_part(blk)
	ct.set_recipe(rs, "corner cut")
	check(ct.bake_solid(blk), "baked")
	var spec: Dictionary = blk.get_meta("curve_solid")
	var cs := []
	for id in spec["ids"]:
		cs.append(ct.curve_by_id(int(id)))
	var samples := []
	for c in cs:
		samples.append(CT.sample(c))
	var loose := 0
	var pairs := 0
	for i in cs.size():
		if cs[i].get("closed", false):
			continue
		var s: PackedVector3Array = samples[i]
		for q in [s[0], s[s.size() - 1]]:
			var ends := 0
			var through := 0
			for j in cs.size():
				if j == i:
					continue
				var k: PackedVector3Array = cs[j]["ctrl"]
				var hit := false
				for p in k:
					if p.distance_to(q) < 1e-4:
						hit = true
				if hit and not cs[j].get("closed", false) and (k[0].distance_to(q) < 1e-4 or k[k.size() - 1].distance_to(q) < 1e-4):
					ends += 1
				elif hit:
					through += 1
			if ends == 0 and through == 0:
				loose += 1
			elif ends == 1 and through == 0:
				pairs += 1
	check(loose == 0, "every edge's ends meet other edges (%d loose)" % loose)
	check(pairs == 0, "no two edges that are one edge (%d ends meeting only one other)" % pairs)
	var most := 0
	for c in cs:
		most = maxi(most, (c["ctrl"] as PackedVector3Array).size())
	check(cs.size() <= 24 and most <= 16, "lean: %d edges, the most vertices on one %d" % [cs.size(), most])
	await _done(ed)


func test_far_pull_keeps_edge_points_in_their_spans() -> void:
	var EN = load("res://scripts/editor/mesh/edge_net.gd")
	# an edge of three stretches (a rim, down a side, along the bottom - one curve, corners sharp); its
	# middle stretch pulled far out: the points on the other stretches stay where they were (they
	# don't slide along it past its corners), the ones on the pulled stretch go with it
	var k0 := PackedVector3Array([Vector3(0, 1, 0), Vector3(1, 1, 0), Vector3(1, 0, 0), Vector3(2, 0, 0)])
	var c0 := {"kind": "path", "ctrl": k0, "sharp": PackedByteArray([0, 1, 1, 0]), "closed": false}
	var k1 := k0.duplicate()
	k1[1] = Vector3(1, 1, 3)
	k1[2] = Vector3(1, 0, 3)
	var c1 := {"kind": "path", "ctrl": k1, "sharp": PackedByteArray([0, 1, 1, 0]), "closed": false}
	var v := PackedVector3Array([EN.at(c0, 1.0 / 6.0), EN.at(c0, 0.5), EN.at(c0, 5.0 / 6.0)])
	var fv := [[0, 0, 1.0 / 6.0], [1, 0, 0.5], [2, 0, 5.0 / 6.0]]
	var chains := [{"id": 7}]
	var mv: Dictionary = EN.edge_moves(fv, chains, {7: c0}, {7: c1}, v)
	# (the first and last stretches turned about their fixed ends - their points' moves well under the pull)
	var p0: Vector3 = v[0] + mv[0]
	var p2: Vector3 = v[2] + mv[2]
	check(p0.distance_to(Vector3(0, 1, 0).lerp(Vector3(1, 1, 3), 0.5)) < 1e-3, "the rim's vertex halfway along its stretch (%s)" % p0)
	check(p2.distance_to(Vector3(1, 0, 3).lerp(Vector3(2, 0, 0), 0.5)) < 1e-3, "the bottom's vertex halfway along its stretch (%s)" % p2)
	check((v[1] + mv[1]).distance_to(Vector3(1, 0.5, 3)) < 1e-3, "the side's vertex halfway down it (%s)" % (v[1] + mv[1]))
	# a different number of points: as a whole (no map)
	var c2 := c1.duplicate()
	c2["ctrl"] = PackedVector3Array([k1[0], k1[1], k1[3]])
	check((EN.span_map(c0, c2) as Array).is_empty(), "vertices added or taken: the plain fraction")
	# merges and turns in tidying never pinch the mesh (an edge with three triangles) or fold a face:
	# a strip of quads with one point pulled across its neighbours, tidied with fairing
	var sv := PackedVector3Array()
	for j in 3:
		for i in 6:
			sv.append(Vector3(i * 0.2, 0, j * 0.2))
	var st := PackedInt32Array()
	for j in 2:
		for i in 5:
			var a := j * 6 + i
			st.append_array(PackedInt32Array([a, a + 6, a + 1, a + 1, a + 6, a + 7]))
	sv[8] = Vector3(0.75, 0, 0.21)   # (an inner point pushed past its neighbour)
	var sfv := []
	for i in 6:
		sfv.append([i, 0, i / 5.0])
		sfv.append([12 + i, 1, i / 5.0])
	var td: Dictionary = EN.tidy_mesh(sv, st, sfv, [{"id": 1}, {"id": 2}], {}, 0.02, {0: true}, 20)
	check(EN._crowded_edges(_tri_rows(td["t"])) == 0, "no edge with three triangles")
	var tv: PackedVector3Array = td["v"]
	var tt: PackedInt32Array = td["t"]
	var down := 0
	for i in range(0, tt.size(), 3):
		if (tv[tt[i + 2]] - tv[tt[i]]).cross(tv[tt[i + 1]] - tv[tt[i]]).y > 0.0:
			down += 1   # (they face -y, the way the strip was made)
	check(down == 0, "every triangle facing the same way (%d turned over)" % down)


## In an ECurve object's Edit mode too: a double-click on an edge puts a vertex in there, a double-click on a
## vertex takes it out (Edit mode's own picking had taken the clicks first).
func test_double_click_in_edit_mode() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	var p: MeshInstance3D = ct.add_curve_primitive("box")
	ed.select_part(p)
	ct.set_edit_mode(true)
	check(ct.ec_edit, "Edit mode")
	ed.view.set_view("top")
	ed.view.frame(AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE))
	await tree.process_frame
	# the box's top edge along x at z = 0.5 (y = 1)
	var ci := -1
	for i in ct.curves.size():
		var k: PackedVector3Array = ct.curves[i]["ctrl"]
		if k.size() == 2 and absf(k[0].y - 1.0) < 1e-3 and absf(k[1].y - 1.0) < 1e-3 and absf(k[0].z - 0.5) < 1e-3 and absf(k[1].z - 0.5) < 1e-3:
			ci = i
	check(ci >= 0, "the top front edge")
	var cid := int(ct.curves[ci]["id"])
	var mx: Transform3D = ct._mx()
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.double_click = true
	ev.position = ed.view.project(mx * (p.global_transform * Vector3(0.2, 1.0, 0.5)))
	check(ct.view_input(ev), "the double-click taken")
	var c: Dictionary = ct.curve_by_id(cid)
	check((c["ctrl"] as PackedVector3Array).size() == 3, "a vertex put into the edge (%d)" % (c["ctrl"] as PackedVector3Array).size())
	ct.select(-1)
	ct.set_meta("points", [])
	ev.position = ed.view.project(mx * (p.global_transform * (c["ctrl"] as PackedVector3Array)[1]))
	check(ct.view_input(ev), "the double-click on it taken")
	check((ct.curve_by_id(cid)["ctrl"] as PackedVector3Array).size() == 2, "the vertex taken out again (%d)" % (ct.curve_by_id(cid)["ctrl"] as PackedVector3Array).size())
	await _done(ed)


## A double-click on an object: into its Edit mode (an ECurve object's, a mesh object's); on empty space while
## editing: back to Object mode.
func test_double_click_enters_and_leaves_edit_mode() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	var p: MeshInstance3D = ct.add_curve_primitive("box", Vector3(-1, 0, 0))
	var m: MeshInstance3D = ed.add_primitive("box", Vector3(1, 0, 0))
	ed.view.set_view("front")
	ed.view.frame(AABB(Vector3(-2, 0, -1), Vector3(4, 1.2, 2)))
	await tree.process_frame
	var press := func(at: Vector2) -> void:   # (the double-click's second press, held)
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = true
		ev.double_click = true
		ev.position = at
		ed._view_input(ev)
	var dbl := func(at: Vector2) -> void:   # (a double-click: pressed and let go)
		press.call(at)
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = false
		ev.position = at
		ed._view_input(ev)
	var mx: Transform3D = ct._mx()
	var empty := Vector2(6, 6)
	ed.select_part(null)
	dbl.call(ed.view.project(Vector3(-1, 0.45, 0.5)))
	check(ct.ec_edit and ed.part == p, "an ECurve object double-clicked: its Edit mode")
	dbl.call(empty)
	check(not ct.ec_edit and ed.mode == "object", "empty space double-clicked: Object mode")
	dbl.call(ed.view.project(Vector3(1, 0.45, 0.5)))
	check(ed.mode == "edit" and ed.part == m, "a mesh object double-clicked: its Edit mode")
	dbl.call(empty)
	check(ed.mode == "object" and not ct.ec_edit, "empty space: Object mode again")
	var up := func(at: Vector2) -> void:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = false
		ev.position = at
		ed._view_input(ev)
	var drag := func(at: Vector2) -> void:
		var ev := InputEventMouseMotion.new()
		ev.position = at
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT
		ed._view_input(ev)
	# double-click and drag from an ECurve object's edge (Object mode): its Edit mode, the knife from the edge
	var e0: Vector2 = ed.view.project(Vector3(-1.2, 1.0, 0.5)) + Vector2(0, 3)   # (its top front edge)
	var e1: Vector2 = ed.view.project(Vector3(-0.8, 0.2, 0.5))
	press.call(e0)
	check(ct.ec_edit and ed.part == p, "double-click on its edge: Edit mode")
	for t in [0.3, 0.6, 1.0]:
		drag.call(e0.lerp(e1, t))
	check(ct.has_meta("knife"), "dragged: the knife on")
	var kn: Dictionary = ct.get_meta("knife") if ct.has_meta("knife") else {}
	check(not kn.is_empty() and str(kn["clicks"][0].get("kind", "")) in ["edge", "mid", "vertex"], "its first point on the edge (%s)" % (kn["clicks"][0].get("kind", "") if not kn.is_empty() else "none"))
	up.call(e1)
	check(not kn.is_empty() and (kn["clicks"] as Array).size() == 2 and ct.has_meta("knife"), "let go: the second point; the knife still on")
	ct.knife_stop()
	# a double-click without a drag on its edge (Edit mode): a vertex added on letting go
	var ids0: int = 0
	for id in (p.get_meta("curve_solid") as Dictionary)["ids"]:
		ids0 += (ct.curve_by_id(int(id))["ctrl"] as PackedVector3Array).size()
	press.call(e0)
	up.call(e0)
	var ids1: int = 0
	for id in (p.get_meta("curve_solid") as Dictionary)["ids"]:
		ids1 += (ct.curve_by_id(int(id))["ctrl"] as PackedVector3Array).size()
	check(ids1 == ids0 + 1 and ct.ec_edit, "no drag: a vertex added there (%d -> %d)" % [ids0, ids1])
	dbl.call(empty)
	# a mesh object: double-click and drag from its edge - its Edit mode and the mesh's knife
	var m0: Vector2 = ed.view.project(Vector3(1.2, 1.0, 0.5)) + Vector2(0, 3)
	var m1: Vector2 = ed.view.project(Vector3(0.8, 0.2, 0.5))
	press.call(m0)
	check(ed.mode == "edit" and ed.part == m, "a mesh object's edge double-clicked: its Edit mode")
	for t in [0.3, 0.6, 1.0]:
		drag.call(m0.lerp(m1, t))
	check(not ed.knife.is_empty() and (ed.knife["clicks"] as Array).size() == 1, "dragged: the mesh's knife from the edge")
	up.call(m1)
	check(not ed.knife.is_empty() and (ed.knife["clicks"] as Array).size() == 2, "let go: its second point")
	ed.knife_cancel()
	await _done(ed)


## The knife on an ECurve object still made from its shapes (an extrude - a loft, a revolve...): double-click and
## drag from its edge - never baked by the knife (the user's call): left as it is, the knife not started, said why.
func test_knife_on_a_procedural_object() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	var p: MeshInstance3D = ct.make_part("extrude", 1.0)
	check(str((p.get_meta("curve_solid") as Dictionary).get("kind", "")) == "extrude", "an extrusion (made from its shape)")
	ed.select_part(p)
	ct.set_edit_mode(true)
	ed.view.set_view("front")
	ed.view.frame(AABB(Vector3(-0.2, -0.2, -0.2), Vector3(1.4, 1.4, 1.4)))
	await tree.process_frame
	var g: Transform3D = p.global_transform
	var a: Vector2 = ed.view.project(g * Vector3(0.3, 1.0, 1.0)) + Vector2(0, 3)
	var b: Vector2 = ed.view.project(g * Vector3(0.6, 0.3, 1.0))
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.double_click = true
	ev.position = a
	ed._view_input(ev)
	for t in [0.3, 0.6, 1.0]:
		var mm := InputEventMouseMotion.new()
		mm.position = a.lerp(b, t)
		mm.button_mask = MOUSE_BUTTON_MASK_LEFT
		ed._view_input(mm)
	check(str((p.get_meta("curve_solid") as Dictionary).get("kind", "")) == "extrude", "not baked: still an extrusion")
	check(not ct.has_meta("knife"), "the knife not started on it")
	await _done(ed)


## A loft (an open sheet made from its edges) in Edit mode: double-click and drag from the middle of its surface -
## not baked (left a loft), no knife; baked by hand (Bake solid), the same drag starts the knife there.
func test_knife_dragged_on_a_loft() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve({"kind": "spline", "ctrl": PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0.3), Vector3(2, 0, 0)]), "closed": false, "n": Vector3.UP})
	ct.add_curve({"kind": "spline", "ctrl": PackedVector3Array([Vector3(0, 1, 1), Vector3(1, 1.2, 1.3), Vector3(2, 1, 1)]), "closed": false, "n": Vector3.UP})
	ct.sel = [0, 1]
	var p: MeshInstance3D = ct.make_part("loft", 0.0)
	check(p != null and str((p.get_meta("curve_solid") as Dictionary).get("kind")) == "loft", "a loft")
	ed.select_part(p)
	ct.set_edit_mode(true)
	ed.view.set_view("front")
	ed.view.frame(p.global_transform * p.get_aabb())
	await tree.process_frame
	var mid: Vector2 = ed.view.project(p.global_transform * p.get_aabb().get_center())
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.double_click = true
	ev.position = mid
	ed._view_input(ev)
	for t in [0.3, 0.6, 1.0]:
		var mm := InputEventMouseMotion.new()
		mm.position = mid + Vector2(60, 40) * t
		mm.button_mask = MOUSE_BUTTON_MASK_LEFT
		ed._view_input(mm)
	check(str((p.get_meta("curve_solid") as Dictionary).get("kind")) == "loft" and not ct.has_meta("knife"), "a loft still, no knife")
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = mid + Vector2(60, 40)
	ed._view_input(up)
	check(ct.bake_edges(p, [], true), "baked by hand")
	ed._view_input(ev)
	for t in [0.3, 0.6, 1.0]:
		var mm := InputEventMouseMotion.new()
		mm.position = mid + Vector2(60, 40) * t
		mm.button_mask = MOUSE_BUTTON_MASK_LEFT
		ed._view_input(mm)
	check(ct.has_meta("knife") and (ct.get_meta("knife")["clicks"] as Array).size() == 1, "baked: the knife on, from the middle of its surface")
	await _done(ed)


## A loft made from the menu (make_loft) is an ECurve object of edges, as the primitives are: the edges it goes
## through kept as its edges, its rims too; one undo step; the knife cuts it as it is (no bake).
func test_loft_made_of_edges() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve({"kind": "spline", "ctrl": PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0.3), Vector3(2, 0, 0)]), "closed": false, "n": Vector3.UP})
	ct.add_curve({"kind": "spline", "ctrl": PackedVector3Array([Vector3(0, 1, 1), Vector3(1, 1.2, 1.3), Vector3(2, 1, 1)]), "closed": false, "n": Vector3.UP})
	ct.add_curve({"kind": "spline", "ctrl": PackedVector3Array([Vector3(0, 2, 0.5), Vector3(1, 2.1, 0.8), Vector3(2, 2, 0.5)]), "closed": false, "n": Vector3.UP})
	ct.sel = [0, 1, 2]
	var u0: int = ed._undo.size()
	var p: MeshInstance3D = ct.make_loft()
	check(p != null, "a loft")
	var sp: Dictionary = p.get_meta("curve_solid")
	check(str(sp["kind"]) == "edges", "made of edges")
	check((sp["ids"] as Array).size() == 7, "its three sections and its sides between them: 7 edges (%d)" % (sp["ids"] as Array).size())
	# (every edge from corner to corner - two vertices, no stray ones along it - every corner shared)
	var ends := {}
	var spans := true
	for id in sp["ids"]:
		var k: PackedVector3Array = ct.curve_by_id(int(id))["ctrl"]
		spans = spans and k.size() == 2
		for q in [k[0], k[k.size() - 1]]:
			var key := str((q * 1000.0).round())
			ends[key] = int(ends.get(key, 0)) + 1
	check(spans, "each edge two vertices, its ends")
	var lone := 0
	for key in ends:
		if int(ends[key]) < 2:
			lone += 1
	check(ends.size() == 6 and lone == 0, "six corners, each shared (%d, %d not)" % [ends.size(), lone])
	check(ed._undo.size() == u0 + 1, "one undo step")
	# the knife: on it as it is
	ed.select_part(p)
	ct.set_edit_mode(true)
	check(ct._knife_ready(p), "the knife cuts it - no bake")
	ct.set_edit_mode(false)
	ed.undo()
	check(ed.parts().is_empty() and ct.curves.size() == 3, "undone: the three edges as they were")
	await _done(ed)


## Smooth on a corner where edges end (a knife cut's end on a split side, a loft's corner): the edge picked and the
## one carrying on straightest from it run through the corner smoothly - one line there; the others as they were.
## Sharp: back to a corner.
func test_smooth_through_a_corner() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve({"kind": "line", "ctrl": PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0)]), "closed": false, "n": Vector3.BACK})
	ct.add_curve({"kind": "line", "ctrl": PackedVector3Array([Vector3(1, 0, 0), Vector3(2, 0.4, 0)]), "closed": false, "n": Vector3.BACK})
	ct.add_curve({"kind": "line", "ctrl": PackedVector3Array([Vector3(1, 0, 0), Vector3(1, 1, 0)]), "closed": false, "n": Vector3.BACK})
	ct.set_point_sharp(0, 1, false)
	var a: Dictionary = ct.curves[0]
	var b: Dictionary = ct.curves[1]
	check(str(a["kind"]) == "path" and int(a["sharp"][1]) == 2 and str(b["kind"]) == "path" and int(b["sharp"][0]) == 2, "the two carrying on: their ends there shaped by hand")
	var sa: PackedVector3Array = CT.sample(a)
	var sb: PackedVector3Array = CT.sample(b)
	var da := (sa[sa.size() - 1] - sa[sa.size() - 2]).normalized()
	var db := (sb[1] - sb[0]).normalized()
	check(da.dot(db) > 0.99, "one line through the corner (%.3f)" % da.dot(db))
	check(str(ct.curves[2]["kind"]) == "line", "the branch as it was")
	ct.set_point_sharp(0, 1, true)
	check(int(ct.curves[0]["sharp"][1]) == 1 and int(ct.curves[1]["sharp"][0]) == 1, "sharp: a corner again")
	await _done(ed)


## Smooth on a corner picked by a branch (a cut ending on a side): the side's two halves run on smoothly.
func test_smooth_a_corner_picked_by_its_branch() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve({"kind": "line", "ctrl": PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0)]), "closed": false, "n": Vector3.BACK})
	ct.add_curve({"kind": "line", "ctrl": PackedVector3Array([Vector3(1, 0, 0), Vector3(2, 0.4, 0)]), "closed": false, "n": Vector3.BACK})
	ct.add_curve({"kind": "line", "ctrl": PackedVector3Array([Vector3(1, 0, 0), Vector3(1, 1, 0)]), "closed": false, "n": Vector3.BACK})
	ct.set_point_sharp(2, 0, false)   # (picked by the branch)
	check(int(ct.curves[0]["sharp"][1]) == 2 and int(ct.curves[1]["sharp"][0]) == 2, "the two halves smoothed through it")
	check(str(ct.curves[2]["kind"]) == "line", "the branch as it was")
	await _done(ed)


## The knife on an object whose edges were moved since it was made (its mesh shown bent from the stored one): the
## cut is made where it's seen - Enter cuts; and Enter ends the knife even when nothing can be cut.
func test_knife_on_a_reshaped_object() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve({"kind": "spline", "ctrl": PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0.3), Vector3(2, 0, 0)]), "closed": false, "n": Vector3.UP})
	ct.add_curve({"kind": "spline", "ctrl": PackedVector3Array([Vector3(0, 1, 1), Vector3(1, 1.2, 1.3), Vector3(2, 1, 1)]), "closed": false, "n": Vector3.UP})
	ct.sel = [0, 1]
	var p: MeshInstance3D = ct.make_loft()
	# a corner moved well away: the shown mesh bends from the stored one
	var before: Array = ct._state()
	var q0 := Vector3(2, 1, 1)
	for c in ct.curves:
		var k: PackedVector3Array = c["ctrl"]
		for j in k.size():
			if k[j].distance_to(q0) < 1e-3:
				k[j] = q0 + Vector3(0.6, 0.8, 0.4)
		c["ctrl"] = k
	ct._changed("Move edge vertex", before)
	ed.select_part(p)
	ct.set_edit_mode(true)
	ed.view.set_view("front")
	ed.view.frame(p.global_transform * p.get_aabb())
	await tree.process_frame
	# two points across the shown surface (found by rays at the shown mesh)
	var tm: TriangleMesh = p.mesh.generate_triangle_mesh()
	var cam: Camera3D = ed.view.cam
	ct.begin_knife()
	for w in [Vector3(0.3, 0.6, 0.6), Vector3(1.9, 0.9, 0.9)]:
		var sp2: Vector2 = cam.unproject_position(p.global_transform * w)
		var hit := tm.intersect_ray(p.global_transform.affine_inverse() * cam.project_ray_origin(sp2), (p.global_transform.basis.inverse() * cam.project_ray_normal(sp2)).normalized())
		if not hit.is_empty():
			sp2 = cam.unproject_position(p.global_transform * (hit["position"] as Vector3))
		var mb := InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = true
		mb.ctrl_pressed = true   # (no snapping: on the surface)
		mb.position = sp2
		ct._knife_input(mb)
	check((ct.get_meta("knife")["clicks"] as Array).size() == 2, "two points on it")
	var ids0: int = ((p.get_meta("curve_solid") as Dictionary)["ids"] as Array).size()
	var kk := InputEventKey.new()
	kk.keycode = KEY_ENTER
	kk.pressed = true
	check(ct.key(kk), "Enter taken")
	check(not ct.has_meta("knife"), "Enter: the knife ended")
	check(((p.get_meta("curve_solid") as Dictionary)["ids"] as Array).size() > ids0, "cut where it's seen (%s)" % ed._note.text)
	# nothing to cut: Enter ends it all the same
	ct.begin_knife()
	(ct.get_meta("knife") as Dictionary)["part"] = p
	(ct.get_meta("knife")["clicks"] as Array).append({"pos": Vector3(50, 50, 50), "eye": Vector3(50, 50, 60)})
	(ct.get_meta("knife")["clicks"] as Array).append({"pos": Vector3(60, 50, 50), "eye": Vector3(60, 50, 60)})
	ct.key(kk)
	check(not ct.has_meta("knife"), "Enter with nothing to cut: the knife ended too")
	await _done(ed)


## Two knife cuts crossing on a loft: the second cut in two where it crosses the first, the first split there too -
## every edge one span between corners, every corner shared; and a loft's whole border on its edges.
func test_knife_cuts_crossing_on_a_loft() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve({"kind": "spline", "ctrl": PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0.3), Vector3(2, 0, 0)]), "closed": false, "n": Vector3.UP})
	ct.add_curve({"kind": "spline", "ctrl": PackedVector3Array([Vector3(0, 2, 1), Vector3(1, 2.2, 1.3), Vector3(2, 2, 1)]), "closed": false, "n": Vector3.UP})
	ct.sel = [0, 1]
	var p: MeshInstance3D = ct.make_loft()
	var mid_of := func(a: Vector3, b: Vector3) -> Vector3: return (a + b) * 0.5
	var eye_off := Vector3(0, 0, 5)
	# first: from the bottom section's middle to the top's (on its edges, as drawn)
	var bot := Vector3.ZERO
	var top := Vector3.ZERO
	for id in (p.get_meta("curve_solid") as Dictionary)["ids"]:
		var c: Dictionary = ct.curve_by_id(int(id))
		var k: PackedVector3Array = c["ctrl"]
		var smp: PackedVector3Array = CT.sample(c)
		if absf(k[0].y) < 1e-3 and absf(k[1].y) < 1e-3:
			bot = smp[smp.size() / 2]
		if absf(k[0].y - 2.0) < 1e-3 and absf(k[1].y - 2.0) < 1e-3:
			top = smp[smp.size() / 2]
	var r1: Dictionary = ct.knife_apply_to(p, [{"pos": bot, "eye": bot + Vector3(0, -3, 3)}, {"pos": top, "eye": top + Vector3(0, 3, 3)}])
	check(not r1.has("error"), "first cut (%s)" % r1.get("error", ""))
	# second: from side to side, across it
	var a: Vector3 = mid_of.call(Vector3(0, 0, 0), Vector3(0, 2, 1))
	var b: Vector3 = mid_of.call(Vector3(2, 0, 0), Vector3(2, 2, 1))
	var r2: Dictionary = ct.knife_apply_to(p, [{"pos": a, "eye": a + Vector3(-1, 0, 4)}, {"pos": b, "eye": b + Vector3(1, 0, 4)}])
	check(not r2.has("error"), "second cut, across it (%s)" % r2.get("error", ""))
	var sp: Dictionary = p.get_meta("curve_solid")
	var ends := {}
	var spans := true
	for id in sp["ids"]:
		var k: PackedVector3Array = ct.curve_by_id(int(id))["ctrl"]
		spans = spans and k.size() == 2
		for q in [k[0], k[k.size() - 1]]:
			var key := str((q * 100.0).round())
			ends[key] = int(ends.get(key, 0)) + 1
	check(spans, "every edge one span, two vertices")
	var lone := 0
	var four := 0
	for key in ends:
		if int(ends[key]) < 2:
			lone += 1
		if int(ends[key]) >= 4:
			four += 1
	check(lone == 0, "every corner shared (%d not)" % lone)
	check(four >= 1, "the crossing a corner of four edges")
	check((sp["ids"] as Array).size() == 12, "4 sides, each split by a cut's end (8), and the two cuts in two each (4): 12 edges (%d)" % (sp["ids"] as Array).size())
	# soft by default: through the crossing each cut runs on smoothly (its two pieces leave it along one line)
	var cross := Vector3.ZERO
	for key in ends:
		if int(ends[key]) >= 4:
			for id in sp["ids"]:
				var k: PackedVector3Array = ct.curve_by_id(int(id))["ctrl"]
				for q in [k[0], k[k.size() - 1]]:
					if str((q * 100.0).round()) == key:
						cross = q
	var leaving := []
	for id in sp["ids"]:
		var c: Dictionary = ct.curve_by_id(int(id))
		var k: PackedVector3Array = c["ctrl"]
		var smp: PackedVector3Array = CT.sample(c)
		if k[0].distance_to(cross) < 1e-3:
			leaving.append((smp[1] - smp[0]).normalized())
		elif k[k.size() - 1].distance_to(cross) < 1e-3:
			leaving.append((smp[smp.size() - 2] - smp[smp.size() - 1]).normalized())
	var straight_pairs := 0
	for la in leaving.size():
		for lb in range(la + 1, leaving.size()):
			if (leaving[la] as Vector3).dot(leaving[lb]) < -0.995:
				straight_pairs += 1
	check(leaving.size() == 4 and straight_pairs == 2, "through the crossing both cuts run on smoothly (%d of %d)" % [straight_pairs, leaving.size()])
	await _done(ed)


## Remesh on an object whose faces all have four sides (a loft cut in two): each face a grid of quads along its
## edges - the faces meeting point to point, the border on the edges exactly; one undo step.
func test_grid_quads_on_four_sided_faces() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve({"kind": "spline", "ctrl": PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0.3), Vector3(2, 0, 0)]), "closed": false, "n": Vector3.UP})
	ct.add_curve({"kind": "spline", "ctrl": PackedVector3Array([Vector3(0, 2, 1), Vector3(1, 2.2, 1.3), Vector3(2, 2, 1)]), "closed": false, "n": Vector3.UP})
	ct.sel = [0, 1]
	var p: MeshInstance3D = ct.make_loft()
	var mids := []
	for id in (p.get_meta("curve_solid") as Dictionary)["ids"]:
		var c: Dictionary = ct.curve_by_id(int(id))
		if str(c["kind"]) == "path":
			var smp: PackedVector3Array = CT.sample(c)
			mids.append(smp[smp.size() / 2])
	ct.knife_apply_to(p, [{"pos": mids[0], "eye": mids[0] + Vector3(0, -30, 0)}, {"pos": mids[1], "eye": mids[1] + Vector3(0, 30, 0)}])
	ct.refresh_solids()
	var u0: int = ed._undo.size()
	check(ct.grid_quads(p, "Remesh"), "laid out as grids")
	check(ed._undo.size() == u0 + 1, "one undo step")
	var sp: Dictionary = p.get_meta("curve_solid")
	var t: Array = sp["mesh"]["t"]
	check(t.size() % 6 == 0, "all quads (two triangles each)")
	var shown: PackedVector3Array = ct._border_loop(p.mesh)
	var worst := 0.0
	for q in shown:
		var bd := INF
		for id in sp["ids"]:
			var smp: PackedVector3Array = CT.sample(ct.curve_by_id(int(id)))
			for i in range(1, smp.size()):
				bd = minf(bd, Geometry3D.get_closest_point_to_segment(q, smp[i - 1], smp[i]).distance_to(q))
		worst = maxf(worst, bd)
	check(shown.size() > 8 and worst < 1e-3, "the border on its edges (%.5f off)" % worst)
	ed.undo()
	check(str((p.get_meta("curve_solid") as Dictionary)["mesh"]["t"]) != str(t), "undone")
	await _done(ed)


## A baked solid baked again keeps its new recipe (its edges' curves all there) - and undo / redo too. (The old
## recipe was snapshotted with the step and put back over the new one: its curves gone, the solid broken.)
func test_rebake_keeps_its_new_edges() -> void:
	var ed := await _editor()
	var ct = ed.curve_tools
	ed.new_model(true)
	ct.add_curve(_rect(1.0, 1.0))
	ct.select(0)
	var blk: MeshInstance3D = ct.make_part("extrude", 0.5)
	ed.select_part(blk)
	check(ct.bake_solid(blk), "baked once")
	var ids1: Array = (blk.get_meta("curve_solid") as Dictionary)["ids"].duplicate()
	check(ct.bake_solid(blk), "baked again")
	var ids2: Array = (blk.get_meta("curve_solid") as Dictionary)["ids"].duplicate()
	check(ids2 != ids1, "new edges")
	for id in ids2:
		check(not ct.curve_by_id(int(id)).is_empty(), "edge %d there" % int(id))
	ed.undo()
	for id in (blk.get_meta("curve_solid") as Dictionary)["ids"]:
		check(not ct.curve_by_id(int(id)).is_empty(), "undone: edge %d there" % int(id))
	check((blk.get_meta("curve_solid") as Dictionary)["ids"] == ids1, "undone: the first bake's edges")
	ed.redo()
	check((blk.get_meta("curve_solid") as Dictionary)["ids"] == ids2, "redone: the second bake's edges")
	for id in ids2:
		check(not ct.curve_by_id(int(id)).is_empty(), "redone: edge %d there" % int(id))
