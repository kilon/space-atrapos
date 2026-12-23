extends TestCase
## Edit mode's cages of flat walls (flat_loops.gd): the lines that only cut one flat face in two taken out - along a wall
## and round its corners - and nothing else: other colours, bends, corners of other faces and round things' points stay.

const FL := preload("res://scripts/world/life/flat_loops.gd")


func _q(o: Vector3, u: Vector3, v: Vector3, c := Color.WHITE) -> Array:
	var n := u.cross(v).normalized()
	return [o, o + u, o + u + v, o + v, n, n, n, n, c, "m"]


## A wall `u` x `v` cut in `a` x `b`.
func _wall(o: Vector3, u: Vector3, v: Vector3, a: int, b: int) -> Array:
	var out: Array = []
	for i in a:
		for j in b:
			out.append(_q(o + u * (float(i) / a) + v * (float(j) / b), u / a, v / b))
	return out


func _area(q: Array) -> float:
	var s := 0.0
	for f: Array in q:
		s += ((f[2] as Vector3) - f[0]).cross((f[3] as Vector3) - f[1]).length() * 0.5
	return s


func test_a_wall_of_pieces_is_one_face() -> void:
	var w := _wall(Vector3.ZERO, Vector3(12, 0, 0), Vector3(0, 6, 0), 7, 4)
	var r := FL.run(w, {})
	check_eq(r.size(), 1, "a wall in 28 pieces")
	check(absf(_area(r) - 72.0) < 0.001, "the same surface: %.3f" % _area(r))
	check((r[0][4] as Vector3).is_equal_approx(Vector3(0, 0, 1)), "facing as it did")


func test_lines_go_round_a_house() -> void:
	var h: Array = []
	h.append_array(_wall(Vector3(0, 0, 4), Vector3(8, 0, 0), Vector3(0, 6, 0), 2, 3))
	h.append_array(_wall(Vector3(8, 0, 4), Vector3(0, 0, -4), Vector3(0, 6, 0), 1, 3))
	h.append_array(_wall(Vector3(8, 0, 0), Vector3(-8, 0, 0), Vector3(0, 6, 0), 2, 3))
	h.append_array(_wall(Vector3(0, 0, 0), Vector3(0, 0, 4), Vector3(0, 6, 0), 1, 3))
	var r := FL.run(h, {})
	check_eq(r.size(), 4, "a house of 18 pieces: its four walls")
	check(absf(_area(r) - 144.0) < 0.001, "the same surface: %.3f" % _area(r))


func test_what_must_stay() -> void:
	var two := [_q(Vector3.ZERO, Vector3(2, 0, 0), Vector3(0, 2, 0)), _q(Vector3(2, 0, 0), Vector3(2, 0, 0), Vector3(0, 2, 0), Color.RED)]
	check_eq(FL.run(two, {}).size(), 2, "another colour")
	var bent := [_q(Vector3.ZERO, Vector3(2, 0, 0), Vector3(0, 2, 0)), _q(Vector3(2, 0, 0), Vector3(2, 0, 1), Vector3(0, 2, 0))]
	check_eq(FL.run(bent, {}).size(), 2, "a bend")
	var w := _wall(Vector3.ZERO, Vector3(4, 0, 0), Vector3(0, 2, 0), 2, 1)
	check_eq(FL.run(w, {FL.key(Vector3(2, 0, 0)): true}).size(), 2, "a round thing's point on the line")
	var t := w + [_q(Vector3(2, 2, 0), Vector3(2, 0, 0), Vector3(0, 1, 0))]
	check_eq(FL.run(t, {}).size(), 3, "another face's corner on the line")
	# (wound the other way: two pieces drawn in opposite senses are one wall still)
	var a: Array = w[0]
	var b: Array = w[1]
	var back := [b[1], b[0], b[3], b[2], b[5], b[4], b[7], b[6], b[8], b[9]]
	var r := FL.run([a, back], {})
	check(r.size() == 1 and absf(_area(r) - 8.0) < 0.001, "drawn in opposite senses: %d, %.3f" % [r.size(), _area(r)])


func test_two_triangles_one_quad() -> void:
	var z := Vector3(0, 0, 1)
	var a := [Vector3.ZERO, Vector3(4, 0, 0), Vector3(0, 3, 0), z, Color.WHITE, "m"]
	var b := [Vector3(4, 0, 0), Vector3(4, 3, 0), Vector3(0, 3, 0), z, Color.WHITE, "m"]
	var r := FL.pair([a, b])
	check(r[0].size() == 1 and r[1].is_empty() and absf(_area(r[0]) - 12.0) < 0.001, "a square in two triangles: %s" % [r])
	var c := b.duplicate()
	c[4] = Color.RED
	check(FL.pair([a, c])[1].size() == 2, "another colour: left")
	var d := [Vector3(4, 0, 0), Vector3(0.5, 0.5, 0), Vector3(0, 3, 0), z, Color.WHITE, "m"]   # (folds back in: no quad)
	check(FL.pair([a, d])[1].size() == 2, "a dent: left")
