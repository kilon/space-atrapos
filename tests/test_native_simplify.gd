extends TestCase
## The morphing levels of detail made in C++ (native/src/simplify.cpp) are the scripts' to the last bit: a model's shape
## far away - and the chains kept on disk - the same whichever made them.

const NATIVE := preload("res://scripts/core/native.gd")


func _arrays(vs: PackedVector3Array, ns: PackedVector3Array, cs: PackedColorArray, ix: PackedInt32Array) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vs
	if not ns.is_empty():
		a[Mesh.ARRAY_NORMAL] = ns
	if not cs.is_empty():
		a[Mesh.ARRAY_COLOR] = cs
	a[Mesh.ARRAY_INDEX] = ix
	return a


## A crumpled ball (its seam's vertices doubled), painted in bands; `open`: a hole left in it.
func _ball(rings: int, rough: float, bands: bool, open: bool, sd: int) -> Array:
	var m := SphereMesh.new()
	m.radial_segments = rings * 2
	m.rings = rings
	var a := m.get_mesh_arrays()
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n := FastNoiseLite.new()
	n.seed = sd
	n.frequency = 1.3
	var cs := PackedColorArray()
	for i in vs.size():
		if bands:
			cs.append(Color(0.8, 0.2, 0.1) if vs[i].y > 0.1 else Color(0.1, 0.4, 0.7))
		vs[i] *= 3.0 + rough * n.get_noise_3dv(vs[i])
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	return _arrays(vs, a[Mesh.ARRAY_NORMAL], cs, ix.slice(0, ix.size() * 3 / 4 / 3 * 3) if open else ix)


## Boxes apart and touching, each face's corners its own (hard edges, many vertices in one place).
func _boxes(count: int, sd: int, normals: bool) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = sd
	var st := SurfaceTool.new()
	for i in count:
		var b := BoxMesh.new()
		b.size = Vector3(r.randi_range(1, 4), r.randi_range(1, 6), r.randi_range(1, 4))
		b.subdivide_width = r.randi_range(0, 3)
		st.append_from(b, 0, Transform3D(Basis(), Vector3(r.randi_range(-8, 8), 0, r.randi_range(-8, 8))))
	var a := st.commit_to_arrays()
	return _arrays(a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL] if normals else PackedVector3Array(), PackedColorArray(), a[Mesh.ARRAY_INDEX])


func _script(a: Array) -> Dictionary:
	var s := LodMorph._Simplifier.new(a)
	return s.result() if s.run([]) else {}


func test_the_same_chain_to_the_last_bit() -> void:
	if not check(NATIVE.up(), "the library loads"):
		return
	var kinds := {"a smooth ball": _ball(24, 0.0, false, false, 1), "a painted, crumpled one": _ball(32, 0.8, true, false, 2),
		"an open one": _ball(28, 0.5, true, true, 3), "a big one": _ball(64, 0.6, false, false, 4),
		"boxes": _boxes(40, 5, true), "boxes with no normals": _boxes(60, 6, false)}
	var t_s := 0
	var t_n := 0
	for k: String in kinds:
		var a: Array = kinds[k]
		var t0 := Time.get_ticks_usec()
		var s := _script(a)
		var t1 := Time.get_ticks_usec()
		var n := LodMorph._native(a, [])
		t_s += t1 - t0
		t_n += Time.get_ticks_usec() - t1
		check(s.size() > 0 and n.size() > 0 and not n.has("none"), k + ": both make a chain")
		for part in s:
			check(n.has(part) and var_to_bytes(n[part]) == var_to_bytes(s[part]), "%s: its %s the same" % [k, part])
	print("  simplifying: scripts %.1f ms, C++ %.1f ms (%.0f x)" % [t_s / 1000.0, t_n / 1000.0, float(t_s) / maxf(t_n, 1.0)])


func test_too_little_or_stopped() -> void:
	if not check(NATIVE.up(), "the library loads"):
		return
	var a := _ball(24, 0.3, false, false, 7)
	check(LodMorph._native(a, [true]).has("none"), "stopped: given up")
	check(LodMorph.chain(a, [true]).is_empty(), "and nothing comes of it")
	check(not LodMorph.chain(a, [false]).is_empty(), "not stopped: made")
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX].duplicate()
	ix[5] = 999999
	check(LodMorph._native(_arrays(a[Mesh.ARRAY_VERTEX], PackedVector3Array(), PackedColorArray(), ix), []).has("none"), "a corner that isn't there: refused, no crash")
