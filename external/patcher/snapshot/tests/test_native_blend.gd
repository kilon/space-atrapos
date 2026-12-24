extends TestCase
## The native code's skins grown into each other, arrays cut into pieces and ships' armour (AtrBlend, AtrFaces.shell)
## against the scripts' own: the same to the last bit.

const SB := preload("res://scripts/world/looks/skin_blend.gd")


class Plain extends EmpireKit.Mesher:   # (a class made of the Mesher draws by the script)
	pass


func _ball(at: Vector3, r: Vector3, tint: Color) -> Dictionary:
	var sm := SphereMesh.new()
	sm.radial_segments = 18
	sm.rings = 10
	var a := sm.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var c := PackedColorArray()
	for i in v.size():
		v[i] = at + v[i] * r
		c.append(tint if i % 9 else Color(tint, 0.5))
	return {"v": v, "n": a[Mesh.ARRAY_NORMAL], "c": c, "j": PackedFloat32Array(), "idx": a[Mesh.ARRAY_INDEX], "k": 0.3}


func _parts() -> Array:
	return [_ball(Vector3.ZERO, Vector3(1, 0.8, 1.6), Color.RED), _ball(Vector3(0.1, 0.4, 0.8), Vector3(0.5, 0.9, 0.5), Color.BLUE),
		_ball(Vector3(0.4, -0.6, -0.3), Vector3(0.3, 1.1, 0.3), Color.GREEN), _ball(Vector3(9, 0, 0), Vector3.ONE, Color.WHITE)]


func _bytes(a: Variant) -> PackedByteArray:
	return var_to_bytes(a)


func test_skins() -> void:
	if SB._nat() == null:
		return
	var got: Array = []
	for nat in [true, false]:
		SB.native = nat
		var fine: Array = SB.refine(_parts(), 2)
		var p := _parts()
		SB.run(p)
		var q := _parts()
		for e: Dictionary in q:
			e.erase("c")
			e.erase("j")
			e["k"] = 0.17
		SB.run(q)
		got.append([fine, p, q, SB.facing(p, 0.25), SB.facing(_parts(), 0.6)])
	SB.native = true
	check((got[0][0][0]["born"] as Array).size() > 20 and got[0][1][0]["v"] != _parts()[0]["v"], "the skins meet")
	for i in 5:
		check(_bytes(got[0][i]) == _bytes(got[1][i]), ["finer", "grown", "grown, no colours", "the way each point faces", "the way (untouched skins)"][i] + ": the same")


func test_cut() -> void:
	if SB._nat() == null:
		return
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var s := _ball(Vector3.ZERO, Vector3.ONE, Color.RED)
	a[Mesh.ARRAY_VERTEX] = s["v"]
	a[Mesh.ARRAY_NORMAL] = s["n"]
	a[Mesh.ARRAY_COLOR] = s["c"]
	a[Mesh.ARRAY_INDEX] = s["idx"]
	var n: int = s["v"].size()
	var own := PackedInt32Array()
	var cu := PackedFloat32Array()
	var bo := PackedInt32Array()
	for i in n:
		own.append([0, 1, -1, 3][i * 4 / n])
		for q in 4:
			cu.append(i + q * 0.1)
			bo.append(i * q)
	a[Mesh.ARRAY_CUSTOM0] = cu
	a[Mesh.ARRAY_BONES] = bo
	var three := a.duplicate(true)   # (the kits' pieces: no triangle crosses from one to the next)
	for k in 2:
		for i in Mesh.ARRAY_MAX:
			if a[i] != null and i != Mesh.ARRAY_INDEX:
				three[i].append_array(a[i])
		for i: int in s["idx"]:
			three[Mesh.ARRAY_INDEX].append(i + n * (k + 1))
	var got: Array = []
	for nat in [true, false]:
		SB.native = nat
		got.append([MorpheasAdapters.split_by_vertex(a, own, 4), load("res://scripts/world/life/creature_ec.gd").split(three, [[0, "a"], [n, "b"], [n * 2, "a"], [n * 3, "c"]])])
	SB.native = true
	check((got[0][0][2] as Array).is_empty() and (got[0][0][0][Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > 0, "an empty piece is empty")
	check(_bytes(got[0][0]) == _bytes(got[1][0]), "cut by its vertices: the same")
	check(_bytes(got[0][1]) == _bytes(got[1][1]), "cut by its marks: the same")


func test_armour() -> void:
	if EmpireKit.Mesher.new().fa == null:
		return
	var A: GDScript = load("res://scripts/world/models/ship_armour.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var a := EmpireKit.Mesher.new()
	var b := Plain.new()
	for t in 60:
		var n := 4 + t % 7
		var rings: Array = []
		var zones: Array = []
		for i in 2 + t % 4:
			var r: Array = []
			for j in n:
				var an := TAU * j / n
				r.append(Vector3(cos(an) * rng.randf_range(0.6, 1.4), sin(an) * rng.randf_range(0.6, 1.4), i * (0.3 + t % 3) + rng.randf() * 0.2))
			rings.append(r)
			if i:
				zones.append(range(n) if t % 2 else 3)
		for m: EmpireKit.Mesher in [a, b]:
			m.tone = 0.25
			A.shell(m, rings, zones, [[], [1], [0, 1], [n - 1]][t % 4], [t % 3 != 0, t % 5 != 0], 6, 0.1 + 0.01 * (t % 3))
	check(a.n == b.n and a.n > 1000, "as many triangles (%d, %d)" % [a.n, b.n])
	var x := a.arrays()
	var y := b.arrays()
	for i in Mesh.ARRAY_MAX:
		check(_bytes(x[i]) == _bytes(y[i]), "armour: array %d the same" % i)
