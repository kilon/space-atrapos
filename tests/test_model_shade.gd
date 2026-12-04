extends TestCase
## A character's baked shading (ModelShade): its sharp edges found - the ones that stick out and the inner
## corners - and given to the triangles as exact distances; its gaps darker than its open faces; the shared
## vertices kept first (the levels of detail's indices still fit); read back from the disk the second time;
## and the swap through LodKit's worker.


func _box(inside_out := false) -> Array:
	var b := BoxMesh.new()
	b.size = Vector3.ONE * 0.2
	b.flip_faces = inside_out
	return b.get_mesh_arrays()


## The box's arrays as CosmosModels merges a character: colours, looks (slot 2), no sharp edges yet.
func _merged(src: Array) -> Array:
	var n: int = (src[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = src[Mesh.ARRAY_VERTEX]
	arr[Mesh.ARRAY_NORMAL] = src[Mesh.ARRAY_NORMAL]
	arr[Mesh.ARRAY_INDEX] = src[Mesh.ARRAY_INDEX]
	var cols := PackedColorArray()
	var custom := PackedFloat32Array()
	var far := PackedFloat32Array()
	for i in n:
		cols.append(Color(0.5, 0.4, 0.3, 1.0))
		custom.append_array([0.0, 0.36, 0.0, 2.0 + ModelShade.EDGE_SPAN * 0.5])
		far.append_array([ModelShade.FAR, ModelShade.FAR, ModelShade.FAR])
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_CUSTOM0] = custom
	arr[Mesh.ARRAY_CUSTOM2] = far
	return arr


static func _kinds(code: int) -> Array:
	var out := [0, 0, 0]
	for e in 3:
		out[(code >> (e * 2)) & 3] += 1
	return out   # [edges not sharp, sticking out, inner corners]


func test_a_boxs_edges_stick_out() -> void:
	var a := _box()
	var n: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var tn: int = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var bytes := ModelShade.compute(a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], a[Mesh.ARRAY_INDEX])
	check_eq(bytes.size(), n * 2 + tn, "two bytes a vertex and one a triangle")
	var ok := true
	for t in tn:
		ok = ok and _kinds(bytes[n * 2 + t]) == [1, 2, 0]
	check(ok, "every triangle of a box: its two outer edges stick out, its diagonal isn't an edge")
	var open := true
	var flat := true
	for i in n:
		open = open and bytes[i * 2] > 230
		flat = flat and absi(bytes[i * 2 + 1] - 127) <= 1
	check(open, "a box alone: open to the sky everywhere")
	check(flat, "its corners' smooth edge left flat (the triangles carry the sharp ones)")


func test_inner_corners_are_creases_and_darker() -> void:
	var a := _box(true)
	var n: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var tn: int = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var bytes := ModelShade.compute(a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], a[Mesh.ARRAY_INDEX])
	var ok := true
	for t in tn:
		ok = ok and _kinds(bytes[n * 2 + t]) == [1, 0, 2]
	check(ok, "a box seen from inside: every edge an inner corner")
	var shut := true
	for i in n:
		shut = shut and bytes[i * 2] < 150
	check(shut, "its corners shut in by the walls round them")


func test_fine_arrays_hold_the_distances() -> void:
	var arr := _merged(_box())
	var n: int = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var bytes := ModelShade.compute(arr[Mesh.ARRAY_VERTEX], arr[Mesh.ARRAY_NORMAL], idx)
	var fine := ModelShade.fine(arr, bytes.slice(n * 2))
	var fv: PackedVector3Array = fine[Mesh.ARRAY_VERTEX]
	var fi: PackedInt32Array = fine[Mesh.ARRAY_INDEX]
	var fd: PackedFloat32Array = fine[Mesh.ARRAY_CUSTOM2]
	check_eq(fv.size(), n + idx.size(), "corners of its own for each of the box's triangles, after the shared ones")
	check_eq(fv.slice(0, n), arr[Mesh.ARRAY_VERTEX], "the shared vertices first, as they were")
	check_eq((fine[Mesh.ARRAY_COLOR] as PackedColorArray).size(), fv.size(), "colours for them all")
	check_eq((fine[Mesh.ARRAY_CUSTOM0] as PackedFloat32Array).size(), fv.size() * 4, "looks for them all")
	check_eq(fd.size(), fv.size() * 3, "three distances a vertex")
	check_eq(fi.size(), idx.size(), "as many triangles")
	var same := true
	var right := true
	for t in idx.size() / 3:
		for c in 3:
			var v := fi[t * 3 + c]
			same = same and v >= n and fv[v] == fv[idx[t * 3 + c]]
			for e in 3:
				var d := fd[v * 3 + e]
				if d > 50.0:
					continue   # (the diagonal: no edge)
				# (the distance to the edge across from corner e: none along it, the box's side at that corner)
				right = right and absf(d - (0.2 if c == e else 0.0)) < 1e-4
	check(same, "each new corner where its original is")
	check(right, "0 along a sharp edge, the triangle's height over it at the corner across")
	var far := true
	for i in n * 3:
		far = far and fd[i] == ModelShade.FAR
	check(far, "the shared vertices: no sharp edge (what the levels of detail draw)")
	# seen from inside: below zero
	var inner := _merged(_box(true))
	var ib := ModelShade.compute(inner[Mesh.ARRAY_VERTEX], inner[Mesh.ARRAY_NORMAL], inner[Mesh.ARRAY_INDEX])
	var id: PackedFloat32Array = ModelShade.fine(inner, ib.slice(n * 2))[Mesh.ARRAY_CUSTOM2]
	var neg := true
	for i in range(n * 3, id.size()):
		neg = neg and (id[i] > 50.0 or id[i] <= -ModelShade.NEG + 1e-6)
	check(neg, "an inner corner's distances kept below zero")


func test_bake_writes_the_vertices_and_reads_back() -> void:
	var arr := _merged(_box())
	var n: int = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var before := ModelShade.baked
	var fine: Variant = ModelShade.bake(arr)
	check(fine is Array, "baked")
	check_eq(ModelShade.baked, before + 1, "counted")
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var custom: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
	check(cols[0].a > 0.9 and is_equal_approx(cols[0].r, 0.5), "the occlusion in COLOR's alpha, the colour kept")
	check(absf(custom[3] - (2.0 + ModelShade.EDGE_SPAN * 0.5)) < 0.01, "the slot kept, the smooth edge beside it")
	var dir := DirAccess.open(ModelShade.DIR)
	check(dir != null and not dir.get_files().is_empty(), "kept on disk")
	var again: Variant = ModelShade.bake(_merged(_box()))
	check(again is Array and (again as Array)[Mesh.ARRAY_CUSTOM2] == (fine as Array)[Mesh.ARRAY_CUSTOM2], "the same read back")
	check(ModelShade.bake([]) == null, "nothing to bake: null")
	check_eq((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), n, "the arrays given keep their own vertices")


func test_swapped_in_by_the_lod_worker() -> void:
	var arr := _merged(_box())
	var n: int = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var fmt := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, fmt)
	m.surface_set_name(0, "pbr")
	LodKit.later(m, [arr], fmt, false, ModelShade.bake)
	var t0 := Time.get_ticks_msec()
	while LodKit.pending() > 0 and Time.get_ticks_msec() - t0 < patience(20000):
		OS.delay_msec(5)
		LodKit.pump()
	check_eq(m.get_surface_count(), 1, "one surface still")
	check_eq(m.surface_get_name(0), "pbr", "its name kept")
	var got := m.surface_get_arrays(0)
	check_eq((got[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), n + 36, "the fine arrays swapped in")
	check(got[Mesh.ARRAY_CUSTOM2] != null, "with their distances")
