extends TestCase
## The ECurves knife (scripts/editor/ecurve/ops/knife.gd): every cut quads only (ECO.validate, 4 corners a face, no
## T-junction) - straight across, turning a corner, ending inside a face, across several faces, a closed loop round a
## tube, and right through (the back cut too).

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const K := preload("res://scripts/world/ecurve/ec_kit.gd")
const KN := preload("res://scripts/editor/ecurve/ops/knife.gd")


static func _sel() -> Dictionary:
	return {"p": PackedInt32Array(), "e": [], "f": PackedInt32Array()}


func _ok(r: Dictionary, faces: int, what: String) -> Dictionary:
	check_eq(str(r["error"]), "", what + ": cut")
	var o: Dictionary = r["o"]
	check_eq(ECO.validate(o), "", what + ": valid")
	check_eq((o["f"] as PackedInt32Array).size() % 4, 0, what + ": quads only")
	if faces >= 0:
		check_eq(ECO.face_count(o), faces, what + ": faces")
	return o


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
	# a box's top face cut straight across: the cut carries on round its ring (a loop round the box)
	var b := _box()
	var top := -1
	for fi in ECO.face_count(b):
		if K._newell_of(b, fi).normalized().y > 0.9:
			top = fi
	var e0 := ECO.side(b, top, 0)
	var e2 := ECO.side(b, top, 2)
	var rb := KN.run(b, _sel(), {"path": [{"e": e0, "t": 0.5}, {"e": Vector2i(e2.y, e2.x), "t": 0.5}]})
	_ok(rb, 10, "a box's face cut across - round its ring")


func test_turning_a_corner() -> void:
	var o := _strip(1)
	# from the side x = 0 (0 -> 1) to the side z = 1 (1 -> 3): the corner at point 1 cut off
	var r := KN.run(o, _sel(), {"path": [{"e": Vector2i(0, 1), "t": 0.5}, {"e": Vector2i(1, 3), "t": 0.5}]})
	_ok(r, 3, "a corner turned: 3 quads round an inner point")
	# a point placed inside on the way: it's the inner point
	var r2 := KN.run(o, _sel(), {"path": [{"e": Vector2i(0, 1), "t": 0.5}, {"f": 0, "uv": Vector2(0.8, 0.2)}, {"e": Vector2i(1, 3), "t": 0.5}]})
	var c2 := _ok(r2, 3, "a corner turned through a placed point")
	check((c2["p"] as PackedVector3Array).size() == 7, "the placed point the inner one (%d points)" % (c2["p"] as PackedVector3Array).size())


func test_ending_inside_a_face() -> void:
	var o := _strip(1)
	var r := KN.run(o, _sel(), {"path": [{"e": Vector2i(0, 1), "t": 0.5}, {"f": 0, "uv": Vector2(0.5, 0.5)}]})
	var c := _ok(r, 4, "ending mid-face: 4 quads round the end")
	var found := false
	for q in (c["p"] as PackedVector3Array):
		found = found or q.distance_to(Vector3(0.5, 0, 0.5)) < 1e-4
	check(found, "the end a point of the cage")
	# on a closed box: the points through the end carry on round their rings - still all quads
	var b := _box()
	var r2 := KN.run(b, _sel(), {"path": [{"e": ECO.side(b, 0, 0), "t": 0.5}, {"f": 0, "uv": Vector2(0.5, 0.5)}]})
	_ok(r2, -1, "ending mid-face on a box")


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
	_ok(KN.run(t, _sel(), {"path": path}), n * 2, "a closed loop round a tube")


func _f(fi: int, u: float, v: float) -> Dictionary:
	return {"f": fi, "uv": Vector2(u, v)}


## 2026-12-12: the knife draws any shape, the result stored as quads.
func test_closed_triangle_inside_a_face() -> void:
	var o := _strip(1)
	var path := [_f(0, 0.25, 0.25), _f(0, 0.75, 0.3), _f(0, 0.5, 0.75), _f(0, 0.25, 0.25)]
	var r := KN.run(o, _sel(), {"path": path})
	var c := _ok(r, -1, "a triangle closed inside one face")
	check(ECO.face_count(c) > 3 and ECO.face_count(c) < 40, "a sensible number of quads (%d)" % ECO.face_count(c))
	check((c["p"] as PackedVector3Array).size() >= 4 + 3, "the triangle's points are in")


func test_pentagon_across_faces() -> void:
	var o := _strip(3)
	var path := [_f(0, 0.6, 0.3), _f(1, 0.5, 0.15), _f(2, 0.5, 0.5), _f(1, 0.4, 0.85), _f(0, 0.5, 0.7), _f(0, 0.6, 0.3)]
	var r := KN.run(o, _sel(), {"path": path})
	var c := _ok(r, -1, "a pentagon across three faces")
	check(ECO.face_count(c) > 3, "faces made (%d)" % ECO.face_count(c))
	var q := _strip(2)
	var r2 := KN.run(q, _sel(), {"path": [_f(0, 0.5, 0.2), _f(1, 0.4, 0.2), _f(1, 0.5, 0.8), _f(0, 0.6, 0.8), _f(0, 0.5, 0.2)]})
	_ok(r2, -1, "a quad shape across two faces")


func test_figure_eight() -> void:
	var o := _strip(1)
	var path := [_f(0, 0.2, 0.2), _f(0, 0.8, 0.8), _f(0, 0.8, 0.2), _f(0, 0.2, 0.8), _f(0, 0.2, 0.2)]
	var c := _ok(KN.run(o, _sel(), {"path": path}), -1, "a self-crossing figure eight")
	check(ECO.face_count(c) > 4, "the crossing splits the face (%d)" % ECO.face_count(c))


func test_closed_loop_through_vertices() -> void:
	var o := _strip(2)
	# vertex 0 to 3 through a point inside face 0, back along its edges (nothing to cut there)
	var c := _ok(KN.run(o, _sel(), {"path": [{"v": 0}, _f(0, 0.6, 0.5), {"v": 3}, {"v": 2}, {"v": 0}]}), -1, "a loop through vertices")
	check(ECO.face_count(c) >= 2, "cut (%d)" % ECO.face_count(c))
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
		check_eq((r["o"]["f"] as PackedInt32Array).size() % 4, 0, "random shape %d quads" % round)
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


func test_refusals() -> void:
	var o := _strip(1)
	check(str(KN.run(o, _sel(), {"path": [{"v": 0}]})["error"]) != "", "one point: refused")
	check(str(KN.run(o, _sel(), {"path": [{"v": 0}, {"v": 99}]})["error"]) != "", "a point off the object: refused")
	var diag := KN.run(o, _sel(), {"path": [{"v": 0}, {"v": 3}]})
	check(str(diag["error"]) != "" and diag["o"] == o, "corner to corner: refused, the object given back")
