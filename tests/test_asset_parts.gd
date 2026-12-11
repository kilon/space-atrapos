extends TestCase
## Assets in parts (AssetParts, AssetProps - the ship the reference): each part's properties (its own + the shared
## shape and warp, 36 at least), the parts tagged and socketed, shaping a part keeping it joined - a part riding its
## parent where they share a skin (the cockpit's glass in the hull: no gap), the parts on a part carried with it -
## a part made on its own and snapped onto its socket exactly, the Parts tab listing the ship's parts, and the
## Properties tab showing the asset's properties or a selected part's.

const SCENE := "res://scenes/editor/morpheas.tscn"
## The ship the tests take apart: one with a wing a side, its emblems and legs each a part (the Mycenaean keep -
## the Minoan fighters' wings are their hull's rim since 2026-12-10, no wing parts of their own).
const EMP := "mycenae"


func _ship(params := {}) -> Dictionary:
	var a := MorpheasAdapters.find(MorpheasAdapters.all(), "ship")
	var s: Script = load(str(a["source"]))
	var p := MorpheasAdapters.defaults(a)
	p.merge(params, true)
	var was: Variant = Engine.get_meta("morpheas_auto_cage") if Engine.has_meta("morpheas_auto_cage") else null
	Engine.set_meta("morpheas_auto_cage", false)   # (the plain parts, as built - not the ECurve model Morpheas opens since 2026-12-11)
	var r: Dictionary = (a["build"] as Callable).call(s, {"seed": 1, "emp": EMP, "params": p, "anim": {}, "guides": {}, "pre": []})
	if was == null:
		Engine.remove_meta("morpheas_auto_cage")
	else:
		Engine.set_meta("morpheas_auto_cage", was)
	AssetParts.after_build(s, r, p)
	return r


func _verts(r: Dictionary, part: String, name := "") -> PackedVector3Array:
	var out := PackedVector3Array()
	for sf: Dictionary in r["surfaces"]:
		if str(sf.get("part", "")) == part and (name == "" or str(sf["name"]) == name):
			out.append_array(sf["arrays"][Mesh.ARRAY_VERTEX])
	return out


func test_ship_props_and_parts_valid() -> void:
	var s: Script = load("res://scripts/world/models/empire_hulls.gd")
	check_eq(AssetProps.problems_all(s), "", "the ship's properties and its parts' are sound")
	var ps := AssetParts.of(s)
	check(ps.size() >= 5, "the ship in parts (%d)" % ps.size())
	for p in ps:
		check(AssetProps.count(AssetParts.schema_of(ps, str(p[0]))) >= AssetProps.MIN_PROPS, "%s: 36 properties at least" % p[0])
	var inside: Script = load("res://scripts/world/looks/trader_interior_look.gd")
	check_eq(AssetProps.group_of(inside), AssetProps.group_of(s), "the ships' insides share the ship's properties")


func test_parts_tagged_and_socketed() -> void:
	var r := _ship()
	var ids := {}
	var kinds := {}
	for sf: Dictionary in r["surfaces"]:
		check(sf.has("part"), "%s: a part's" % sf["name"])
		ids[str(sf.get("part"))] = true
		kinds[AssetParts.kind_of(str(sf.get("part")))] = true
	for id in ["hull", "cockpit", "wings", "engines", "emblem", "fittings"]:
		check(kinds.has(id), "a %s" % id)
	# (each entity a part of its own: each wing, each emblem, each leg)
	check(ids.has("wings#L") and ids.has("wings#R"), "each wing its own part (%s)" % str(ids.keys()))
	check(ids.keys().filter(func(i): return str(i).begins_with("emblem#")).size() >= 2, "each emblem its own part")
	check(ids.keys().filter(func(i): return str(i).begins_with("fittings#leg")).size() >= 3, "each leg its own part")
	var socks: Dictionary = r["sockets"]
	for jj: Array in r["joints"]:
		var plug: Array = (socks.get(str(jj[1]), []) as Array).filter(func(k): return k["plug"])
		var mount: Array = (socks.get(str(jj[0]), []) as Array).filter(func(k): return not k["plug"] and k["kind"] == AssetParts.kind_of(str(jj[1])) and plug.size() == 1 and (k["at"] as Vector3).is_equal_approx(plug[0]["at"]))
		check(mount.size() >= 1 and plug.size() == 1, "%s on %s: a mount and a plug at one point" % [jj[1], jj[0]])


## The cockpit's glass shares the hull's skin: bent with the hull, every glass point that was on the hull's is still
## on it - no gap opens; shaped itself, its rim stays where it meets the hull.
func test_seams_hold() -> void:
	var base := _ship()
	var hull0 := _verts(base, "hull")
	var glass0 := _verts(base, "cockpit", "Glass")
	check(glass0.size() > 0, "it has glass")
	var on := {}
	for v in hull0:
		on[Vector3i((v * 1000.0).round())] = true
	var rim: Array = []
	for i in glass0.size():
		if on.has(Vector3i((glass0[i] * 1000.0).round())):
			rim.append(i)
	check(rim.size() > 8, "the glass's rim lies on the hull's skin (%d points)" % rim.size())
	for params in [{"hull.bend_up": 20.0, "hull.twist": 15.0}, {"cockpit.size": 1.6, "cockpit.bulge": 0.5}]:
		var r := _ship(params)
		var hull := _verts(r, "hull")
		var glass := _verts(r, "cockpit", "Glass")
		var grid := {}
		for v in hull:
			grid[Vector3i((v * 100.0).round())] = true
		var off := 0
		for i: int in rim:
			var g := Vector3i((glass[i] * 100.0).round())
			var near := false
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					for dz in [-1, 0, 1]:
						if grid.has(g + Vector3i(dx, dy, dz)):
							near = true
			if not near:
				off += 1
		check(off == 0, "%s: the glass's rim still on the hull (%d of %d off it)" % [str(params), off, rim.size()])
		check(glass != glass0, "%s: and it changed" % str(params))


## A part shaped about its joint: the wings grown stay at their root; the hull grown - the wings carried where their
## joint went.
func test_joints_hold() -> void:
	var base := _ship()
	var r := _ship({"hull.size": 1.4, "wings.size": 1.5, "wings#L.twist": 30.0})
	var plug: Dictionary = (r["sockets"]["wings#L"] as Array).filter(func(k): return k["plug"])[0]
	var mounts: Array = (r["sockets"]["hull"] as Array).filter(func(k): return k["kind"] == "wings" and (k["at"] as Vector3).is_equal_approx(plug["at"]))
	check(mounts.size() == 1, "the left wing's plug on the hull's mount")
	var p0: Dictionary = (base["sockets"]["wings#L"] as Array).filter(func(k): return k["plug"])[0]
	check(not (plug["at"] as Vector3).is_equal_approx(p0["at"]), "the hull grown: its joint moved with it")
	check(_verts(r, "wings#L") != _verts(_ship({"hull.size": 1.4, "wings.size": 1.5}), "wings#L"), "one wing's own twist shapes it alone")


## A part made on its own (the Parts tab), snapped near its socket: exactly onto it.
func test_part_snaps_onto_socket() -> void:
	var a := MorpheasAdapters.find(MorpheasAdapters.all(), "ship")
	var s: Script = load(str(a["source"]))
	var ctx := {"seed": 1, "emp": EMP, "params": MorpheasAdapters.defaults(a), "anim": {}, "guides": {}, "pre": []}
	var was: Variant = Engine.get_meta("morpheas_auto_cage") if Engine.has_meta("morpheas_auto_cage") else null
	Engine.set_meta("morpheas_auto_cage", false)   # (the parts as plain meshes - not the ECurve model Morpheas opens)
	var hull := MorpheasParts.make(s, a["build"], ctx, "hull")
	var wings := MorpheasParts.make(s, a["build"], ctx, "wings")
	if was == null:
		Engine.remove_meta("morpheas_auto_cage")
	else:
		Engine.set_meta("morpheas_auto_cage", was)
	check(hull.has("mesh") and wings.has("mesh"), "the hull and the wings made on their own")
	var root := Node3D.new()
	tree.root.add_child(root)
	var h := MeshInstance3D.new()
	h.mesh = hull["mesh"]
	h.set_meta("asset_sockets", hull["sockets"])
	h.position = Vector3(5, 1, -3)
	h.rotation = Vector3(0, 0.7, 0)
	root.add_child(h)
	var w := MeshInstance3D.new()
	w.mesh = wings["mesh"]
	w.set_meta("asset_sockets", wings["sockets"])
	root.add_child(w)
	w.global_transform = h.global_transform.translated(Vector3(0.3, -0.2, 0.25))   # (near, a little off)
	var sn := AssetParts.snap(w, [h], 2.0)
	check(not sn.is_empty(), "a socket of its kind in reach")
	w.global_transform = sn["xform"]
	check(w.global_transform.is_equal_approx(h.global_transform), "snapped exactly where the ship has it (%s / %s)" % [w.global_transform, h.global_transform])
	w.global_transform = h.global_transform.translated(Vector3(30, 0, 0))
	check(AssetParts.snap(w, [h], 2.0).is_empty(), "too far: no snap")
	# (Morpheas's reach: right up to it - a few centimetres; half a metre off: none)
	var reach := MorpheasParts.reach_of(w)
	check(reach <= MorpheasParts.SNAP_MAX, "a small reach (%.2f m)" % reach)
	w.global_transform = h.global_transform.translated(Vector3(0.5, 0, 0))
	check(AssetParts.snap(w, [h], reach).is_empty(), "half a metre off: no snap")
	w.global_transform = h.global_transform.translated(Vector3(0.6 * reach, 0, 0))
	check(not AssetParts.snap(w, [h], reach).is_empty(), "right up to it: it snaps")
	root.free()


## Morpheas: the Parts tab lists the ship's parts; the Properties tab shows the asset's properties, then a selected
## part's (its own and its shape and warp).
func test_parts_tab_and_context() -> void:
	Engine.set_meta("morpheas_auto_cage", false)   # (the generated parts kept: the ship's cages tested in test_ship_opens_as_cages)
	var m: Control = load(SCENE).instantiate()
	tree.root.add_child(m)
	m.panels.restore_all()
	await _wait(func(): return m._task < 0 and not m._want and not m.view.busy(), 600)
	check(m.parts != null and m.parts.browser != null, "a Parts tab")
	check(m.parts.browser.count() >= 6, "the ship's parts in it (%d)" % m.parts.browser.count())
	m.select("ship", {}, EMP)
	await _wait(func(): return m._task < 0 and not m._want and not m.view.busy() and not m.view.parts.is_empty() and m.prop_script != null, 900)
	await tree.process_frame
	var head: Label = m.props_tab._head
	var all := AssetProps.count(m.prop_schema)
	check(("%d properties" % all) in head.text, "the asset's properties shown (%s)" % head.text)
	var wing: Node = null
	for p in m.view.parts:
		if str((p["node"] as Node).get_meta("asset_part", "")).begins_with("wings#"):
			wing = p["node"]
	check(wing != null, "a wings part in the view")
	if wing:
		check(not (wing.get_meta("asset_sockets", []) as Array).is_empty(), "with its sockets")
		m.model.ed.select_part(wing)
		await tree.process_frame
		check(head.text.begins_with("Wings"), "a part selected: its properties (%s)" % head.text)
		m.model.ed.select_part(null)
		await tree.process_frame
		check(("%d properties" % all) in head.text, "none: the asset's again (%s)" % head.text)
	# The snapping points are never drawn (since 2026-12-10 - the design's §4.5): nothing picked or a part picked, no
	# marks in the viewport and no Sockets switch; the parts keep their socket data.
	await tree.process_frame
	check(m.view._socks == null, "nothing selected: no snapping points drawn")
	if wing:
		m.model.ed.select_part(wing)
	await tree.process_frame
	await tree.process_frame
	check(m.view._socks == null, "a part selected: still no snapping points drawn")
	check(m.find_child("Sockets", true, false) == null, "no Sockets switch")
	if wing:
		check(not (wing.get_meta("asset_sockets", []) as Array).is_empty(), "its socket data kept")
	# A property of the picked part changed: the asset built again - the wing still picked, its properties still shown.
	if wing:
		check(head.text.begins_with("Wings"), "the wing picked: its properties (%s)" % head.text)
		var key := ""
		for e in AssetProps.flat(m.props_tab._schema):
			var d: Array = e[1]
			if not AssetProps.is_choice(d) and (key == "" or "span" in str(d[0])):
				key = str(d[0])
		check(key != "", "a wing's number to change")
		if key != "":
			m.props_tab.changed.emit(key, float(m.props_tab._values.get(key, 1.0)) * 1.1 + 0.01)
			await _wait(func(): return m._want or m._task >= 0, 120)
			await _wait(func(): return m._task < 0 and not m._want and not m.view.busy(), 900)
			await tree.process_frame
			await tree.process_frame
			var sel: Array = m.model.ed.selected_parts()
			check(sel.size() == 1 and str((sel[0] as Node).get_meta("asset_part", "")).begins_with("wings#"), "rebuilt: the wing still picked (%s)" % str(sel.map(func(q): return q.name)))
			check(head.text.begins_with("Wings"), "and its properties still shown (%s)" % head.text)
	m.free()


## A part's shape curves: a point of its cage moved - its skin follows (its triangles, its surfaces as they were),
## the cockpit's glass still on the hull (no gap); the cage drawn where it shows, the drag undone exactly.
func test_shape_curves_deform() -> void:
	var base := _ship()
	check((base.get("cages", {}) as Dictionary).has("hull") and (base["cages"] as Dictionary).has("wings#L"), "each part a cage")
	var c: Dictionary = base["cages"]["hull"]
	var i := 2 * AssetParts.SIDES + 2   # (a point of its third ring, up the side - clear of the cockpit's wide glass)
	var p0 := AssetParts.cage_points(c, PackedFloat32Array())
	var off := AssetParts.cage_drag(c, PackedFloat32Array(), i, Vector3(0, 1.5, 0))
	var p1 := AssetParts.cage_points(c, off)
	check((p1[i] - p0[i]).is_equal_approx(Vector3(0, 1.5, 0)), "the point dragged is where the mouse took it (%s)" % (p1[i] - p0[i]))
	var r := _ship({"hull.curves": Array(off)})
	var h0 := _verts(base, "hull")
	var h1 := _verts(r, "hull")
	check(h0.size() == h1.size() and h0 != h1, "the hull reshaped, its vertices as many (%d / %d)" % [h0.size(), h1.size()])
	var names0: Array = base["surfaces"].map(func(sf): return [str(sf["name"]), str(sf.get("material", ""))])
	var names1: Array = r["surfaces"].map(func(sf): return [str(sf["name"]), str(sf.get("material", ""))])
	check(names0 == names1, "its surfaces and materials untouched")
	# (the glass's rim still on the hull: it rides the hull's curves)
	var on := {}
	for v in h0:
		on[Vector3i((v * 1000.0).round())] = true
	var g0 := _verts(base, "cockpit", "Glass")
	var g1 := _verts(r, "cockpit", "Glass")
	var grid := {}
	for v in h1:
		grid[Vector3i((v * 100.0).round())] = true
	var off_rim := 0
	var rim := 0
	for k in g0.size():
		if not on.has(Vector3i((g0[k] * 1000.0).round())):
			continue
		rim += 1
		var gk := Vector3i((g1[k] * 100.0).round())
		var near := false
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					if grid.has(gk + Vector3i(dx, dy, dz)):
						near = true
		if not near:
			off_rim += 1
	check(rim > 8 and off_rim == 0, "the glass still on the hull (%d of %d off)" % [off_rim, rim])
	check(_verts(_ship({"hull.curves": Array(AssetParts._zeros())}), "hull") == h0, "curves at rest: the part as it was")


## Morpheas: a part picked, Tab - its shape curves open (drawn); a point dragged with the mouse: the asset made
## again with them; undone - as it was; Tab again closes them.
func test_shape_curves_in_morpheas() -> void:
	Engine.set_meta("morpheas_auto_cage", false)   # (the generated parts kept: the ship's cages tested in test_ship_opens_as_cages)
	var m: Control = load(SCENE).instantiate()
	tree.root.add_child(m)
	m.panels.restore_all()
	m.select("ship")
	await _wait(func(): return m._task < 0 and not m._want and not m.view.busy() and not m.view.parts.is_empty(), 900)
	var ed: Control = m.model.ed
	ed.view.size = Vector2(800, 600)
	m.view.size = Vector2(800, 600)
	m.view.frame()
	await tree.process_frame
	var hull: Node = null
	for p in m.view.parts:
		if str((p["node"] as Node).get_meta("asset_part", "")) == "hull":
			hull = p["node"]
	check(hull != null and hull.has_meta("asset_cage"), "the hull with its cage")
	if hull == null:
		m.free()
		return
	ed.select_part(hull)
	check(m.curves._mark == null or not is_instance_valid(m.curves._mark), "Object mode: no shape curves shown")
	ed.curve_tools.toggle_edit_mode()
	check(m.curves.on and ed.mode != "edit" and not ed.curve_tools.ec_edit, "Tab: its Edit mode - its shape curves")
	await tree.process_frame
	await tree.process_frame
	var pts: PackedVector3Array = m.curves.points()
	check(pts.size() == AssetParts.RINGS * AssetParts.SIDES and m.curves._mark != null, "drawn: %d points" % pts.size())
	var i := -1
	for k in pts.size():
		if ed.view.cam.is_position_in_frustum(pts[k]) and m.curves.pick(ed.view.project(pts[k])) == k:
			i = k
			break
	check(i >= 0, "a point to pick in view")
	if i >= 0:
		var at: Vector2 = ed.view.project(pts[i])
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.pressed = true
		check(m.viewport_input(e), "pressed on a point: the curves'")
		for t in 4:
			var mm := InputEventMouseMotion.new()
			mm.position = at + Vector2(0, -12.0 * (t + 1))
			m.viewport_input(mm)
		e = e.duplicate()
		e.pressed = false
		e.position = at + Vector2(0, -48)
		m.viewport_input(e)
		check(not AssetParts.cage_of(m.params, "hull").is_empty(), "dragged: the hull's curves among its values")
		await _wait(func(): return m._task < 0 and not m._want and not m.view.busy(), 900)
		ed.undo()
		check(AssetParts.cage_of(m.params, "hull").is_empty(), "undone: at rest again")
	ed.curve_tools.toggle_edit_mode()
	check(not m.curves.on, "Tab again: back to Object mode, closed")
	await tree.process_frame
	check(m.curves._mark == null or not is_instance_valid(m.curves._mark) or m.curves._mark.is_queued_for_deletion(), "and not shown")
	m.free()


## Snapping as it moves: a part made on its own brought right up to its socket on the ship snaps there at once
## (each step of a move - MeshEditor._set_xfs); a metre off - it stays where it's put.
func test_snaps_as_it_moves() -> void:
	Engine.set_meta("morpheas_auto_cage", false)   # (the generated parts kept: the ship's cages tested in test_ship_opens_as_cages)
	var m: Control = load(SCENE).instantiate()
	tree.root.add_child(m)
	m.panels.restore_all()
	m.select("ship", {}, EMP)
	await _wait(func(): return m._task < 0 and not m._want and not m.view.busy() and not m.view.parts.is_empty() and m.parts != null, 900)
	var ed: Control = m.model.ed
	var a := MorpheasAdapters.find(m.adapters, "ship")
	var made := MorpheasParts.make(load(str(a["source"])), a["build"], {"seed": 1, "emp": EMP, "params": MorpheasAdapters.defaults(a), "anim": {}, "guides": {}, "pre": []}, "wings#L")
	var w := MeshInstance3D.new()
	w.mesh = made["mesh"]
	w.set_meta("asset_sockets", made["sockets"])
	w.set_meta("asset_part", "wings#L")
	ed.model.add_child(w)
	var plug: Dictionary = (made["sockets"] as Array).filter(func(k): return k["plug"])[0]
	var hull: Node3D = null
	for p in m.view.parts:
		if str((p["node"] as Node).get_meta("asset_part", "")) == "hull":
			hull = p["node"]
	var mount: Dictionary = (hull.get_meta("asset_sockets") as Array).filter(func(k): return not k["plug"] and k["kind"] == "wings" and (hull.global_transform * (k["at"] as Vector3)).is_equal_approx(hull.global_transform * (plug["at"] as Vector3)))[0]
	var target := hull.global_transform * (mount["at"] as Vector3)
	w.global_transform = hull.global_transform.translated(Vector3(1.0, 0, 0))
	m.snap_while_moving([w])
	check((w.global_transform * (plug["at"] as Vector3)).distance_to(target) > 0.5, "a metre off: not snapped")
	w.global_transform = hull.global_transform.translated(Vector3(0.03, 0.01, 0))
	m.snap_while_moving([w])
	check((w.global_transform * (plug["at"] as Vector3)).distance_to(target) < 0.001, "right up to it: snapped onto its socket as it moves")
	m.free()


func _wait(cond: Callable, frames := 600) -> bool:
	for i in frames:
		if cond.call():
			return true
		await tree.process_frame
	return cond.call()


## The asset browser's turntables: a plant made as the viewport draws it (its per-instance data - else its shader
## draws nothing), framed by its mesh; a part only some empires' or types' builds have found where it is; no entries
## that can't build (a grass's levels of detail).
func test_turntables_show_everything() -> void:
	var ads := MorpheasAdapters.all()
	var flora := MorpheasAdapters.find(ads, "flora")
	var n: Variant = MorpheasThumbs.make(flora, null, {"design": "tuft"})
	check(n is Node3D, "a grass tuft's turntable made")
	if n is Node3D:
		var mm := (n as Node).find_children("*", "MultiMeshInstance3D", true, false)
		check(not mm.is_empty() and (mm[0] as MultiMeshInstance3D).multimesh.use_custom_data, "drawn with its per-instance data")
		if not mm.is_empty():
			var b := MeshThumbs._box_of(mm[0])
			check(b.size.y > 0.1, "framed by its mesh (%s)" % str(b))
		(n as Node).free()
	var ship := MorpheasAdapters.find(ads, "ship")
	var r := MorpheasParts.make_any(ship, "fittings#temple", "minoa")
	check(not r.has("error") and r.get("mesh") is Mesh, "a temple fitting found in some empire's ship (%s)" % str(r.get("error", "")))
	var model := MorpheasModel.new()
	model.m = _Host.new(ads)
	var es: Array = model.entries()
	check(not es.any(func(e): return e["id"] == "flora_lods" and str(e["set"].get("design", "")) == "tuft"), "no levels of detail for a grass")
	check(es.any(func(e): return e["id"] == "flora_lods" and str(e["set"].get("design", "")) == "oak"), "an oak's levels of detail listed")
	(model.m as Node).free()


const MeshThumbs := preload("res://scripts/editor/mesh/mesh_thumbs.gd")


class _Host extends Node:
	var adapters: Array = []
	func _init(a: Array) -> void:
		adapters = a
