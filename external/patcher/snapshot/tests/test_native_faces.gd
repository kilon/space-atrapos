extends TestCase
## The native code's faces and hulls (AtrFaces, AtrSkin) against the scripts' own: the same to the last bit.


class Plain extends EmpireKit.Mesher:   # (a class made of the Mesher draws by the script)
	pass


func _same(a: Array, b: Array, what: String) -> void:
	for i in Mesh.ARRAY_MAX:
		var x: Variant = a[i]
		var y: Variant = b[i]
		var ok := (x == null) == (y == null)
		if ok and x != null:
			ok = x.size() == y.size() and (x as Variant).to_byte_array() == (y as Variant).to_byte_array()
		check(ok, "%s: array %d the same (%s / %s)" % [what, i, x.size() if x != null else -1, y.size() if y != null else -1])


func _draw(m: EmpireKit.Mesher, what: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var v := func() -> Vector3: return Vector3(rng.randf_range(-5, 5), rng.randf_range(-5, 5), rng.randf_range(-5, 5))
	for i in 40:
		m.tone = rng.randf()
		var g := rng.randf()
		var z := rng.randi() % 16
		var xf := Transform3D(Basis.from_euler(v.call()).scaled(Vector3(1, 1.5, 0.7)), v.call())
		match what:
			"tri": m.tri(v.call(), v.call(), v.call(), z, v.call(), [Vector2(g, 0), Vector2(1, g), Vector2(0.2, 1)], g)
			"tri_n": m.tri_n(v.call(), v.call(), v.call(), v.call(), v.call(), v.call(), z, [Vector2(g, 0), Vector2(1, g), Vector2(0.2, 1)], g)
			"quad": m.quad(v.call(), v.call(), v.call(), v.call(), z, v.call(), g)
			"quad_n": m.quad_n(v.call(), v.call(), v.call(), v.call(), v.call(), v.call(), v.call(), v.call(), z, g)
			"plate": m.plate(v.call(), v.call(), v.call(), v.call(), g, z, v.call())
			"box": m.box(v.call(), xf, z)
			"flat box": m.box(Vector3(2, 0, 1), xf, z)
			"panel": m.panel(v.call(), v.call(), v.call(), z, v.call(), g)
			"disc": m.disc(v.call(), (v.call() as Vector3).normalized(), Vector3.UP, g * 3.0, z, 5 + i)
			"cyl": m.cyl(v.call(), v.call(), g, rng.randf(), z, 3 + i % 20, i % 2 == 0, g * TAU)
			"standing cyl": m.cyl(Vector3.ZERO, Vector3(0, g, 0), 0.4, 0.0, z, 9)
			"lathe": m.lathe(g, 1.0, [[0, 1, 3], [1.5, g, 4], [2.0, 2, 5]], 7)
			"loft":
				var keys: Array = []
				for k in 2 + i % 6:
					keys.append([v.call(), v.call(), v.call(), 2 + k * 0.5 if k else 2])
				if i % 5 == 4 and keys.size() > 4:
					keys[-1][0] = keys[0][0]   # (a ring)
				ShipKit.loft(m, keys, z if i % 2 else range(keys.size() - 1), [i % 3 != 0, i % 4 != 0], 3 + i % 14, g)
			"copy": m.copy(PackedVector3Array([v.call(), v.call(), v.call()]), PackedVector3Array([v.call(), v.call(), v.call()]), PackedColorArray([Color(g, 0, 1), Color.RED, Color.BLUE]),
				PackedVector2Array([Vector2(g, 1), Vector2.ONE, Vector2.ZERO]) if i % 2 else PackedVector2Array(), xf, xf.basis, i % 3 == 0)


func test_faces() -> void:
	if EmpireKit.Mesher.new().fa == null:
		return   # (no native code here: the script draws)
	check(Plain.new().fa == null, "a class made of it draws by the script")
	_same(EmpireKit.Mesher.new().arrays(), Plain.new().arrays(), "nothing")
	for what: String in ["tri", "tri_n", "quad", "quad_n", "plate", "box", "flat box", "panel", "disc", "cyl", "standing cyl", "lathe", "loft", "copy"]:
		var a := EmpireKit.Mesher.new()
		var b := Plain.new()
		_draw(a, what)
		_draw(b, what)
		check(a.n == b.n and a.n > 0, "%s: as many triangles (%d, %d)" % [what, a.n, b.n])
		_same(a.arrays(), b.arrays(), what)
		var ma := a.commit()
		var mb := b.commit()
		check(ma.get_aabb() == mb.get_aabb() and ma.surface_get_format(0) == mb.surface_get_format(0), what + ": the same mesh")
		a.st.index()
		b.st.index()
		_same(a.arrays(), b.arrays(), what + " joined")


func test_hull() -> void:
	var h := ShipKit.Hull.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var st: Array = []
	for i in 14:
		st.append({"z": -7.0 + i * 1.1, "hw": rng.randf_range(0.5, 3), "top": rng.randf_range(1, 3), "bot": rng.randf_range(-2, 0), "mid": rng.randf_range(0.2, 0.9), "et": rng.randf_range(2, 4), "eb": 2})
	h.st = st
	if h.sk == null:
		return
	var p := ShipKit.Hull.new()
	p.st = st
	p.sk = null
	var same := [true, true, true, true]
	for i in 4000:
		var z := rng.randf_range(-9, 9)
		var t := rng.randf_range(-0.2, 1.2)
		var y := rng.randf_range(-3, 4)
		same[0] = same[0] and h.pt(z, t) == p.pt(z, t)
		same[1] = same[1] and h.nrm(z, t) == p.nrm(z, t)
		same[2] = same[2] and h.hw_at(z, y) == p.hw_at(z, y)
		same[3] = same[3] and h.t_at(z, y) == p.t_at(z, y)
	check(same == [true, true, true, true], "the skin's points, normals, half widths and turns: %s" % [same])
