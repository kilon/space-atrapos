extends TestCase
## The ECurves knife (scripts/editor/ecurve/ops/knife.gd): since 2026-12-14 Blender's - only the faces the path crosses
## split, into triangles, quads and n-gons as the cut makes them (ECO ng / ngc / ngm), a neighbour gaining the new
## points as corners (no T-junction), nothing carried round a ring - straight across, turning a corner, ending inside a
## face, across several faces, a closed loop round a tube, a closed triangle inside a face, right through (the back cut
## too); the results valid, meshed, closed where they were, saved and loaded.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const K := preload("res://scripts/world/ecurve/ec_kit.gd")
const KN := preload("res://scripts/editor/ecurve/ops/knife.gd")
const Mesher := preload("res://scripts/world/ecurve/ec_mesher.gd")
const IO := preload("res://scripts/world/ecurve/ec_io.gd")


static func _sel() -> Dictionary:
	return {"p": PackedInt32Array(), "e": [], "f": PackedInt32Array()}


func _ok(r: Dictionary, faces: int, what: String) -> Dictionary:
	check_eq(str(r["error"]), "", what + ": cut")
	var o: Dictionary = r["o"]
	check_eq(ECO.validate(o), "", what + ": valid")
	check_eq((o["f"] as PackedInt32Array).size() % 4, 0, what + ": quads in f")
	if faces >= 0:
		check_eq(ECO.all_faces(o), faces, what + ": faces")
	return o


## The corner counts of `o`'s faces, sorted.
static func _counts(o: Dictionary) -> Array:
	var out: Array = []
	for c: PackedInt32Array in ECO.rings(o):
		out.append(c.size())
	out.sort()
	return out


## `o` meshes, stays closed (when `closed`), and comes back the same from its JSON.
func _sound(o: Dictionary, closed: bool, what: String) -> void:
	var m := Mesher.mesh_object(o)
	check_eq(str(m["error"]), "", what + ": meshed")
	for lv in [0, 3]:   # (the n-gons' half sides at every level; smooth too)
		var sm := ECO.copy(o)
		sm["smooth"] = true
		check_eq(str(Mesher.mesh_object(sm, {"level": lv})["error"]), "", what + ": meshed smooth at level %d" % lv)
	if ECO.ngon_count(o) > 0:   # (CUSTOM0's face: an n-gon's quads carry the n-gon's index)
		var top_face := 0
		for sf: Dictionary in m["surfaces"]:
			var c0: PackedFloat32Array = (sf["arrays"] as Array)[Mesh.ARRAY_CUSTOM0]
			for vi in c0.size() / 4:
				top_face = maxi(top_face, int(c0[vi * 4 + 2] + 0.5))
		check_eq(top_face, ECO.all_faces(o) - 1, what + ": the mesh names the n-gons' faces")
	check(not (m["surfaces"] as Array).is_empty(), what + ": a surface")
	if closed:
		check(ECO.is_closed(o), what + ": still closed")
		check_eq(int(m["open_edges"]), 0, what + ": no open edge in the mesh")
	var back := IO.of_json(JSON.parse_string(JSON.stringify(IO.to_json(o))))
	check_eq(back.get("ng"), o.get("ng"), what + ": n-gons saved and loaded")
	check_eq(back.get("ngc"), o.get("ngc"), what + ": n-gon sizes saved and loaded")
	check_eq(ECO.validate(back), "", what + ": valid after loading")
	check_eq(back.get("ngm"), o.get("ngm"), what + ": n-gon materials saved and loaded")


static func _top(b: Dictionary) -> int:
	for fi in ECO.face_count(b):
		if K._newell_of(b, fi).normalized().y > 0.9:
			return fi
	return -1


## A strip of n quads along x (z from 0 to 1, facing +Y, open all round).
static func _strip(n: int) -> Dictionary:
	var o := ECO.make("strip")
	for i in n + 1:
		ECO.add_point(o, Vector3(i, 0, 0))
		ECO.add_point(o, Vector3(i, 0, 1))
	for i in n:
		ECO.add_face(o, i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2)
	return o


static func _box() -> Dictionary:
	var b := K.box("b", Vector3(2, 2, 2))
	K._unemit(b)
	return b


func test_straight_across_a_face() -> void:
	var o := _strip(1)
	var r := KN.run(o, _sel(), {"path": [{"e": Vector2i(0, 1), "t": 0.5}, {"e": Vector2i(2, 3), "t": 0.5}]})
	var c := _ok(r, 2, "straight across one quad")
	check(c["p"].has(Vector3(0, 0, 0.5)) and c["p"].has(Vector3(1, 0, 0.5)), "the cut's points on the edges' middles")
	check_eq((r["sel"]["p"] as PackedInt32Array).size(), 2, "the cut's points selected")
	# a box's top face cut straight across, edge to opposite edge: 2 quads there, the 2 faces beside it 5-gons (each gains
	# the new point), the rest as they were - nothing carried round the ring
	var b := _box()
	var before := ECO.copy(b)
	var top := _top(b)
	var e0 := ECO.side(b, top, 0)
	var e2 := ECO.side(b, top, 2)
	var rb := KN.run(b, _sel(), {"path": [{"e": e0, "t": 0.5}, {"e": Vector2i(e2.y, e2.x), "t": 0.5}], "eye": Vector3(0, 10, 0)})
	var cb := _ok(rb, 7, "a box's face cut across")
	check_eq(_counts(cb), [4, 4, 4, 4, 4, 5, 5], "2 quads + 3 untouched quads + 2 five-gons")
	check_eq((cb["p"] as PackedVector3Array).size(), 10, "2 new points only")
	var bottom := -1
	for fi in ECO.face_count(b):
		if K._newell_of(b, fi).normalized().y < -0.9:
			bottom = fi
	var kept := false
	for c4: PackedInt32Array in ECO.rings(cb):
		kept = kept or c4 == ECO.face(b, bottom)
	check(kept, "the bottom face untouched (no loop round the box)")
	check(ECO.copy(b) == before, "the object given is never changed (undo restores it)")
	_sound(cb, true, "box cut across")


func test_turning_a_corner() -> void:
	var o := _strip(1)
	# from the side x = 0 (0 -> 1) to the side z = 1 (1 -> 3): the corner at point 1 cut off - a triangle and a 5-gon
	var r := KN.run(o, _sel(), {"path": [{"e": Vector2i(0, 1), "t": 0.5}, {"e": Vector2i(1, 3), "t": 0.5}]})
	var c := _ok(r, 2, "a corner cut off")
	check_eq(_counts(c), [3, 5], "a triangle and a 5-gon")
	# across a box's corner: the triangle, the top's 5-gon, both faces beside it 5-gons
	var b := _box()
	var top := _top(b)
	var e0 := ECO.side(b, top, 0)
	var e1 := ECO.side(b, top, 1)
	var cb := _ok(KN.run(b, _sel(), {"path": [{"e": e0, "t": 0.5}, {"e": e1, "t": 0.5}], "eye": Vector3(0, 10, 0)}), 7, "a box's corner cut off")
	check_eq(_counts(cb), [3, 4, 4, 4, 5, 5, 5], "a triangle, 3 quads, three 5-gons")
	_sound(cb, true, "box corner")
	# a point placed inside on the way: a corner of the faces made
	var r2 := KN.run(o, _sel(), {"path": [{"e": Vector2i(0, 1), "t": 0.5}, {"f": 0, "uv": Vector2(0.8, 0.2)}, {"e": Vector2i(1, 3), "t": 0.5}]})
	var c2 := _ok(r2, 2, "a corner turned through a placed point")
	check_eq(_counts(c2), [4, 6], "a quad and a hexagon")
	check_eq((c2["p"] as PackedVector3Array).size(), 7, "the placed point is a corner")


func test_ending_inside_a_face() -> void:
	var o := _strip(1)
	var r := KN.run(o, _sel(), {"path": [{"e": Vector2i(0, 1), "t": 0.5}, {"f": 0, "uv": Vector2(0.5, 0.5)}]})
	var c := _ok(r, -1, "ending mid-face")
	var found := false
	for q in (c["p"] as PackedVector3Array):
		found = found or q.distance_to(Vector3(0.5, 0, 0.5)) < 1e-4
	check(found, "the end a point of the cage")
	var b := _box()
	var r2 := KN.run(b, _sel(), {"path": [{"e": ECO.side(b, 0, 0), "t": 0.5}, {"f": 0, "uv": Vector2(0.5, 0.5)}]})
	_sound(_ok(r2, -1, "ending mid-face on a box"), true, "box end inside")


func test_across_several_faces() -> void:
	var o := _strip(3)
	var r := KN.run(o, _sel(), {"path": [{"e": Vector2i(0, 1), "t": 0.5}, {"e": Vector2i(6, 7), "t": 0.5}]})
	_ok(r, 6, "across three quads")
	# a slanted cut: in at one side, out through the far quad's top
	var r2 := KN.run(o, _sel(), {"path": [{"e": Vector2i(0, 1), "t": 0.3}, {"e": Vector2i(5, 7), "t": 0.5}]})
	_ok(r2, -1, "slanted across")


func test_closed_loop_round_a_tube() -> void:
	var t := K.tube("t", Vector3(0, -1, 0), Vector3(0, 1, 0), 1.0, 1.0, 8, {"caps": "open"})
	K._unemit(t)
	var p: PackedVector3Array = t["p"]
	var up: Array = ECO.edges(t).filter(func(k): return absf(p[k.x].y - p[k.y].y) > 1.0)
	up.sort_custom(func(a, b): return atan2(p[a.x].z, p[a.x].x) < atan2(p[b.x].z, p[b.x].x))
	var path: Array = []
	for k in up:
		path.append({"e": k, "t": 0.5})
	path.append(path[0])
	var n := ECO.face_count(t)
	var c := _ok(KN.run(t, _sel(), {"path": path}), n * 2, "a closed loop round a tube")
	check_eq(ECO.ngon_count(c), 0, "each face cut side to side: quads")


func _f(fi: int, u: float, v: float) -> Dictionary:
	return {"f": fi, "uv": Vector2(u, v)}


## 2026-12-12: the knife draws any shape; 2026-12-14: kept as it's drawn (a triangle a triangle).
func test_closed_triangle_inside_a_face() -> void:
	var o := _strip(1)
	var path := [_f(0, 0.25, 0.25), _f(0, 0.75, 0.3), _f(0, 0.5, 0.75), _f(0, 0.25, 0.25)]
	var r := KN.run(o, _sel(), {"path": path})
	var c := _ok(r, -1, "a triangle closed inside one face")
	check_eq((c["p"] as PackedVector3Array).size(), 4 + 3, "the triangle's 3 points only")
	var tri := false
	for g: PackedInt32Array in ECO.ngons(c):
		tri = tri or (g.size() == 3 and g[0] >= 4 and g[1] >= 4 and g[2] >= 4)
	check(tri, "the triangle is a face (%s)" % str(_counts(c)))
	# on a box: the same, the box still closed
	var b := _box()
	var top := _top(b)
	var cb := _ok(KN.run(b, _sel(), {"path": [_f(top, 0.3, 0.3), _f(top, 0.7, 0.35), _f(top, 0.5, 0.7), _f(top, 0.3, 0.3)]}), -1, "a triangle on a box")
	check(_counts(cb).has(3), "a triangle there")
	_sound(cb, true, "box triangle")
	# and cut again: a cut across the faces the first made (n-gons cut too)
	var nt := ECO.all_faces(cb)
	var path2: Array = []
	for fi in range(ECO.face_count(cb), nt):
		path2 = [{"f": fi, "uv": Vector2(0.5, 0.5)}]
		break
	if not path2.is_empty():
		var e := ECO.side(cb, 0, 0)
		path2.push_front({"e": e, "t": 0.5})
		var r3 := KN.run(cb, _sel(), {"path": path2})
		if str(r3["error"]) == "":
			_sound(_ok(r3, -1, "a second cut"), true, "second cut")


func test_pentagon_across_faces() -> void:
	var o := _strip(3)
	var path := [_f(0, 0.6, 0.3), _f(1, 0.5, 0.15), _f(2, 0.5, 0.5), _f(1, 0.4, 0.85), _f(0, 0.5, 0.7), _f(0, 0.6, 0.3)]
	var r := KN.run(o, _sel(), {"path": path})
	var c := _ok(r, -1, "a pentagon across three faces")
	check(ECO.all_faces(c) > 3, "faces made (%d)" % ECO.all_faces(c))
	var q := _strip(2)
	var r2 := KN.run(q, _sel(), {"path": [_f(0, 0.5, 0.2), _f(1, 0.4, 0.2), _f(1, 0.5, 0.8), _f(0, 0.6, 0.8), _f(0, 0.5, 0.2)]})
	_ok(r2, -1, "a quad shape across two faces")


func test_figure_eight() -> void:
	var o := _strip(1)
	var path := [_f(0, 0.2, 0.2), _f(0, 0.8, 0.8), _f(0, 0.8, 0.2), _f(0, 0.2, 0.8), _f(0, 0.2, 0.2)]
	var c := _ok(KN.run(o, _sel(), {"path": path}), -1, "a self-crossing figure eight")
	check(ECO.all_faces(c) > 4, "the crossing splits the face (%d)" % ECO.all_faces(c))


func test_closed_loop_through_vertices() -> void:
	var o := _strip(2)
	# vertex 0 to 3 through a point inside face 0, back along its edges (nothing to cut there)
	var c := _ok(KN.run(o, _sel(), {"path": [{"v": 0}, _f(0, 0.6, 0.5), {"v": 3}, {"v": 2}, {"v": 0}]}), -1, "a loop through vertices")
	check(ECO.all_faces(c) >= 2, "cut (%d)" % ECO.all_faces(c))
	# a triangle across a box's corner, in through edges
	var b := _box()
	var top := -1
	for fi in ECO.face_count(b):
		if K._newell_of(b, fi).normalized().y > 0.9:
			top = fi
	var rb := KN.run(b, _sel(), {"path": [_f(top, 0.3, 0.3), _f(top, 0.7, 0.35), _f(top, 0.5, 0.7), _f(top, 0.3, 0.3)]})
	_ok(rb, -1, "a triangle on a box's face")


## Shapes drawn at random - closed n-gons and open paths of points in faces: never refused for their shape, always valid quads.
func test_random_shapes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var bad := 0
	var made := 0
	for round in 150:
		var o := _strip(3) if round % 2 == 0 else _box()
		var nf := ECO.face_count(o)
		var f0 := rng.randi() % nf
		var path: Array = []
		var np := 3 + rng.randi() % 5
		for i in np:
			var fi := f0 if (rng.randf() < 0.6 or round % 2 == 1) else (f0 + rng.randi() % 2) % nf
			path.append(_f(fi, rng.randf_range(0.1, 0.9), rng.randf_range(0.1, 0.9)))
		if round % 3 != 0:
			path.append(path[0])
		var r := KN.run(o, _sel(), {"path": path})
		var err := str(r["error"])
		if err != "":
			bad += 1
			print("  random shape %d refused: %s  %s" % [round, err, path])
			continue
		made += 1
		check_eq(ECO.validate(r["o"]), "", "random shape %d valid" % round)
		check_eq(str(Mesher.mesh_object(r["o"])["error"]), "", "random shape %d meshed" % round)
		if round % 2 == 1:
			check(ECO.is_closed(r["o"]), "random shape %d: the box still closed" % round)
	check(bad == 0, "no shape refused (%d of 150), %d cut" % [bad, made])


func test_knife_through() -> void:
	var o := ECO.make("two")
	for z in [1.0, -1.0]:
		ECO.add_point(o, Vector3(-1, -1, z))
		ECO.add_point(o, Vector3(1, -1, z))
		ECO.add_point(o, Vector3(1, 1, z))
		ECO.add_point(o, Vector3(-1, 1, z))
	ECO.add_face(o, 0, 1, 2, 3)
	ECO.add_face(o, 4, 5, 6, 7)
	var args := {"path": [{"e": Vector2i(0, 3), "t": 0.5}, {"e": Vector2i(1, 2), "t": 0.5}], "eye": Vector3(0, 0, 10)}
	_ok(KN.run(o, _sel(), args), 3, "front only: the face behind kept")
	args["through"] = true
	_ok(KN.run(o, _sel(), args), 4, "through: the face behind cut too")


## An n-gon's surface (ec_ngon.gd): its domain's corners are its corners, its sides' shares on its edges, the middle
## its centre - and the mesh along a side shared with a quad is that quad's (no crack).
func test_ngon_surface() -> void:
	var o := ECO.make("pent")
	for i in 5:
		var a := TAU * i / 5.0
		ECO.add_point(o, Vector3(cos(a), 0.0, -sin(a)))
	ECO.add_point(o, Vector3(1.0, 0.0, -2.0))
	ECO.add_point(o, Vector3(2.0, 0.0, -1.0))
	ECO.add_poly(o, PackedInt32Array([0, 1, 2, 3, 4]))
	ECO.add_poly(o, PackedInt32Array([1, 0, 6, 5]))
	check_eq(ECO.validate(o), "", "a 5-gon beside a quad: valid")
	check_eq([ECO.face_count(o), ECO.ngon_count(o)], [1, 1], "one quad, one n-gon")
	var c := ECO.ring(o, 1)
	var p: PackedVector3Array = o["p"]
	var NGS: GDScript = load("res://scripts/world/ecurve/ec_ngon.gd")
	var dc: Array = NGS.dom_corners(5)
	for i in 5:
		check((KN.coons(o, 1, dc[i]) as Vector3).distance_to(p[c[i]]) < 1e-4, "corner %d on the surface" % i)
	check((KN.coons(o, 1, NGS.dom_side(5, 0, 0.25)) as Vector3).distance_to(p[c[0]].lerp(p[c[1]], 0.25)) < 1e-4, "a side's share")
	check((KN.coons(o, 1, Vector2(0.5, 0.5)) as Vector3).distance_to(NGS.centre(o, c)) < 1e-4, "the middle its centre")
	var m := Mesher.mesh_object(o, {"level": 2})
	check_eq(str(m["error"]), "", "meshed")
	check_eq(int(m["stats"]["faces"]), 2, "2 faces meshed")
	check_eq(int(m["open_edges"]), 7, "the open rim: 7 edges")
	# a cut across the 5-gon: an n-gon cut too
	var r := KN.run(o, _sel(), {"path": [{"e": Vector2i(1, 2), "t": 0.5}, {"e": Vector2i(3, 4), "t": 0.5}], "eye": Vector3(0, 10, 0)})
	var cut := _ok(r, 3, "a 5-gon cut across")
	check_eq(_counts(cut), [4, 4, 5], "a quad and a 5-gon from the 5-gon, the quad untouched")


func test_refusals() -> void:
	var o := _strip(1)
	check(str(KN.run(o, _sel(), {"path": [{"v": 0}]})["error"]) != "", "one point: refused")
	check(str(KN.run(o, _sel(), {"path": [{"v": 0}, {"v": 99}]})["error"]) != "", "a point off the object: refused")
	var along := KN.run(o, _sel(), {"path": [{"v": 0}, {"v": 1}]})
	check(str(along["error"]) != "" and along["o"] == o, "along an edge: refused, the object given back")
	# corner to corner (since 2026-12-14): two triangles
	var diag := KN.run(o, _sel(), {"path": [{"v": 0}, {"v": 3}]})
	check_eq(_counts(_ok(diag, 2, "corner to corner")), [3, 3], "two triangles")
