extends TestCase
## A station's body: baked and given its levels of detail whole on workers, then handed to its node.


func test_corners_joined_the_same_triangles() -> void:
	var m := EmpireKit.Mesher.new()
	for i in 6:
		m.box(Vector3(2, 1, 3), Transform3D(Basis(Vector3.UP, i * 0.3), Vector3(i * 4.0, 0, 0)), EmpireKit.MAIN)
	var plain := m.arrays()
	m.st.index()
	var a := m.arrays()
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var full: PackedVector3Array = plain[Mesh.ARRAY_VERTEX]
	check(a[Mesh.ARRAY_VERTEX].size() < full.size(), "fewer corners (%d of %d)" % [a[Mesh.ARRAY_VERTEX].size(), full.size()])
	var px = plain[Mesh.ARRAY_INDEX]
	var n: int = px.size() if px != null else full.size()
	check(ix.size() == n, "as many triangles")
	var same := ix.size() == n
	for i in mini(ix.size(), n):
		var k: int = px[i] if px != null else i
		same = same and a[Mesh.ARRAY_VERTEX][ix[i]] == full[k] and a[Mesh.ARRAY_NORMAL][ix[i]] == plain[Mesh.ARRAY_NORMAL][k]
	check(same, "each corner where it was, facing as it did")


func test_levels_handed_to_the_node() -> void:
	var sm := SphereMesh.new()
	sm.radial_segments = 48
	sm.rings = 24
	var arr := sm.get_mesh_arrays()
	arr[Mesh.ARRAY_TANGENT] = null
	arr[Mesh.ARRAY_TEX_UV] = null
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := StandardMaterial3D.new()
	am.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	Engine.get_main_loop().root.add_child(mi)
	LodKit.hold = false
	LodKit.later(am, [arr], 0, true, mi)
	var t0 := Time.get_ticks_msec()
	while mi.mesh == am and Time.get_ticks_msec() - t0 < 20000:
		LodKit.pump()
		await Engine.get_main_loop().process_frame
	var got := mi.mesh as ArrayMesh
	check(got != am, "a mesh of its own put on the node")
	check(got.get_surface_count() == 1 and got.surface_get_material(0) == mat, "its material taken along")
	check(LodKit.verts(got, 0) == LodKit.verts(am, 0) and got.get_aabb().is_equal_approx(am.get_aabb()), "the same shape")
	mi.queue_free()
