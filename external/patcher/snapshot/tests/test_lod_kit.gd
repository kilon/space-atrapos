extends TestCase
## The shared levels of detail (LodKit): every kind of 3D asset's mesh given a
## chain of simpler versions of itself - fewer triangles each level, the coarsest
## a small share of the full mesh, the same every time - swapped in off the main
## thread (the renderer then picks a level by its error on screen).


func _sphere() -> Array:
	var s := SphereMesh.new()
	s.radial_segments = 48
	s.rings = 24
	return s.get_mesh_arrays()


func _wait_chains() -> void:
	var t0 := Time.get_ticks_msec()
	while LodKit.pending() > 0 and Time.get_ticks_msec() - t0 < patience(20000):
		OS.delay_msec(5)
		LodKit.pump()


static func _levels(m: Mesh) -> Array:
	var out: Array = []
	for s in m.get_surface_count():
		var d: Dictionary = RenderingServer.mesh_get_surface(m.get_rid(), s)
		out.append((d.get("lods", []) as Array).size())
	return out


func test_chain_falls_and_is_deterministic() -> void:
	var arr := _sphere()
	var full := (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var a := LodKit.lods(arr)
	check(a.size() >= 3, "a chain of several levels (%d)" % a.size())
	var keys := a.keys()
	keys.sort()
	var last := full
	for k in keys:   # (the larger its error, the fewer its triangles: the renderer goes down them further out)
		var n := (a[k] as PackedInt32Array).size() / 3
		check(n < last, "fewer triangles each level (%d after %d)" % [n, last])
		last = n
	check(LodKit.coarsest(a, full) < full * 0.3, "the coarsest a small share of the full (%d of %d)" % [LodKit.coarsest(a, full), full])
	check_eq(str(LodKit.lods(arr)), str(a), "the same chain every time")


func test_later_swaps_the_chain_in() -> void:
	var arr := _sphere()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := StandardMaterial3D.new()
	m.surface_set_material(0, mat)
	LodKit.later(m, [arr])
	LodKit.later(m, [arr])   # (once a mesh)
	_wait_chains()
	check(int(_levels(m)[0]) >= 3, "the mesh has its levels (%s)" % str(_levels(m)))
	check(m.surface_get_material(0) == mat, "its material kept")


func test_each_asset_kind_has_a_chain() -> void:
	var kinds := {}
	kinds["fox"] = CosmosFox.mesh()
	kinds["dragonfly"] = CosmosDragonfly.mesh()
	kinds["aeromanta"] = CosmosAeromanta.mesh()
	kinds["rock"] = CosmosRocks._rock_mesh(77)[0]
	kinds["deposit"] = CosmosDeposits.meshes()[0]
	_wait_chains()
	for k in kinds:
		var lv := _levels(kinds[k])
		check(int(lv[0]) >= 2, "%s: levels of detail (%s)" % [k, str(lv)])


func test_fine_steps() -> void:
	# A smooth mesh: many levels, each at most a quarter fewer triangles than the last
	# down to the coarsest targeted level - no big jump; errors rising; the welded
	# simplifier's triangles keep their corners' normals facing them.
	var arr := _sphere()
	var full := (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var a := LodKit.lods(arr)
	var b := LodKit.lods(arr, 0, false)
	check(a.size() >= 16, "a fine chain (%d levels; the backbone alone %d)" % [a.size(), b.size()])
	var keys := a.keys()
	keys.sort()
	var last := full
	var worst := 0.0
	for k in keys:
		var n := (a[k] as PackedInt32Array).size() / 3
		if n > 120:
			worst = maxf(worst, 1.0 - float(n) / last)
		last = n
	check(worst <= 0.25, "each step at most 25%% fewer triangles (worst %.0f%%)" % (worst * 100.0))
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var ix: PackedInt32Array = a[keys[keys.size() / 2]]
	var facing := 0
	for t in range(0, ix.size(), 3):
		var fn := (vs[ix[t + 2]] - vs[ix[t]]).cross(vs[ix[t + 1]] - vs[ix[t]])
		if ns[ix[t]].dot(fn) > 0.0:
			facing += 1
	check(facing > ix.size() / 3 * 0.9, "its triangles' corners face them (%d of %d)" % [facing, ix.size() / 3])


func test_budget_caps_index_memory() -> void:
	# A big mesh: its chain's indices at most BUDGET_HUGE x the full mesh's.
	var s := SphereMesh.new()
	s.radial_segments = 256
	s.rings = 128
	var arr := s.get_mesh_arrays()
	var full := (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var a := LodKit.lods(arr)
	var total := 0
	for k in a:
		total += (a[k] as PackedInt32Array).size() / 3
	check(full >= LodKit.BIG_TRIS and total <= full * LodKit.BUDGET_HUGE, "within its index budget (%d x %d)" % [total, full])


func test_detail_setting_picks_the_levels() -> void:
	var st: Node = tree.root.get_node("Settings")
	var was: float = st.detail
	st.set_detail(4.0)
	check_eq(tree.root.mesh_lod_threshold, 4.0, "Detail sets the engine's error on screen")
	FloraLods.detail = 4.0
	var coarse := FloraLods.level_for(60.0, 10.0)
	FloraLods.detail = 0.5
	var fine := FloraLods.level_for(60.0, 10.0)
	check(fine < coarse, "a plant 60 m off: a finer level at a finer Detail (%d < %d)" % [fine, coarse])
	FloraLods.detail = 1.0
	st.set_detail(was)


# --- The morphing levels (LodMorph, LodDriver): the big things ----------------------

## A boxy assembly as the towns and stations are: boxes of many sizes, standing on and
## against each other, each face its own four vertices (hard edges), two colours.
func _boxes() -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 60:
		var size := Vector3(rng.randf_range(1, 8), rng.randf_range(1, 12), rng.randf_range(1, 8))
		var at := Vector3(rng.randf_range(-30, 30), size.y * 0.5, rng.randf_range(-30, 30))
		var b := BoxMesh.new()
		b.size = size
		b.subdivide_width = 2
		b.subdivide_height = 3
		b.subdivide_depth = 2
		var a := b.get_mesh_arrays()
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for k in ix:
			st.set_normal(ns[k])
			st.set_color(Color(0.1, 0, 0) if i % 3 == 0 else Color(0.2, 0, 0))
			st.add_vertex(vs[k] + at)
	st.index()
	return st.commit_to_arrays()


func test_morph_chain_fine_to_the_floor() -> void:
	var arr := _boxes()
	var full := (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var r := LodMorph.chain(arr)
	var tris: PackedInt32Array = r["tris"]
	var keys: PackedFloat32Array = r["keys"]
	check(tris.size() >= 14, "many levels for a boxy assembly - its borders and seams simplified too (%d: %s)" % [tris.size(), str(tris)])
	var last := full
	for k in tris.size():
		check(tris[k] < last and tris[k] >= last * 0.7, "level %d: a fine step (%d after %d)" % [k + 1, tris[k], last])
		check(k == 0 or keys[k] > keys[k - 1] * 1.019, "level %d: its error above the last's (%.4f)" % [k + 1, keys[k]])
		last = tris[k]
	check(last <= full * 0.06, "down to a few percent (%d of %d)" % [last, full])
	check_eq(str(LodMorph.chain(arr)["lods"]), str(r["lods"]), "the same chain every time")


## Each level fully slid (just before the engine draws the next) is the next one, triangle
## for triangle - no step at any switch; at a band's start nothing has moved yet.
func test_morph_levels_meet_at_each_switch() -> void:
	var arr := _boxes()
	var r := LodMorph.chain(arr)
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var keys: PackedFloat32Array = r["keys"]
	var sl: PackedVector3Array = r["slide"]
	var cu: Array = []
	for i in vs.size():
		var c: Array = LodMorph.custom_of(r, i)
		c[0] = Vector4(sl[i].x, sl[i].y, sl[i].z, c[0].w)
		cu.append(c)
	var lv: Array = [arr[Mesh.ARRAY_INDEX]]
	for k in keys:
		lv.append(r["lods"][k])
	var bad := 0
	var still := 0
	for k in range(lv.size() - 1):
		var next := {}   # (the next level's triangles by their centre, on a 5 cm grid)
		var b: PackedInt32Array = lv[k + 1]
		for t in range(0, b.size(), 3):
			var cen := (vs[b[t]] + vs[b[t + 1]] + vs[b[t + 2]]) / 3.0
			var key := Vector3i((cen / 0.05).floor())
			if not next.has(key):
				next[key] = []
			(next[key] as Array).append([vs[b[t]], vs[b[t + 1]], vs[b[t + 2]]])
		var a: PackedInt32Array = lv[k]
		var before := keys[k] * 0.999
		var start := keys[k - 1] * 1.001 if k > 0 else 0.0
		for t in range(0, a.size(), 3):
			var p: Array = []
			for c in 3:
				var cc: Array = cu[a[t + c]]
				p.append(LodMorph.morph_at(vs[a[t + c]], cc[0], cc[1], before))
				if LodMorph.morph_at(vs[a[t + c]], cc[0], cc[1], start).distance_to(vs[a[t + c]]) > 1e-5:
					still += 1
			var area: float = ((p[1] as Vector3) - p[0]).cross((p[2] as Vector3) - p[0]).length()
			if area > 1e-4 and not _has_tri(next, p):   # (slivers flat to a float's error aside)
				bad += 1
	check_eq(bad, 0, "every level slid onto the next: no triangle left over")
	check_eq(still, 0, "nothing moves before its band")


## Whether `cells` (by centre) holds triangle `p` (its corners within 0.1 mm, in any order).
static func _has_tri(cells: Dictionary, p: Array) -> bool:
	var cen: Vector3 = ((p[0] as Vector3) + p[1] + p[2]) / 3.0
	var key := Vector3i((cen / 0.05).floor())
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for q: Array in cells.get(key + Vector3i(dx, dy, dz), []):
					var all := true
					for v: Vector3 in p:
						var hit := false
						for w: Vector3 in q:
							if v.distance_to(w) < 1e-4:
								hit = true
						all = all and hit
					if all:
						return true
	return false


## The level's number as the engine picks it (LodDriver.select - the shader's sums): 0 inside
## the box, rising with distance, by the Detail setting (the viewport's threshold), over scale.
func test_driver_follows_distance_and_detail() -> void:
	var box := AABB(Vector3(-5, 0, -5), Vector3(10, 10, 10))
	var cam := Transform3D(Basis.IDENTITY, Vector3(0, 5, 100))
	var g1 := 0.002
	check_eq(LodDriver.select(box, Transform3D.IDENTITY, Transform3D(Basis.IDENTITY, Vector3(0, 5, 0)), g1), 0.0, "inside its box: the full mesh")
	var s1 := LodDriver.select(box, Transform3D.IDENTITY, cam, g1)
	check(is_equal_approx(s1, 95.0 * g1), "the distance to its box's nearest point x the number (%.5f)" % s1)
	check(is_equal_approx(LodDriver.select(box, Transform3D.IDENTITY, cam, g1 * 2.0), s1 * 2.0), "a coarser Detail: twice the number")
	var big := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 2.0), Vector3.ZERO)
	check(LodDriver.select(box, big, cam, g1) < s1, "a bigger model: finer at the same distance")
	check_eq(LodDriver.select(box, Transform3D.IDENTITY, cam, g1), s1, "the same every time")
	var keys := PackedFloat32Array([0.01, 0.02, 0.05])
	var last := 0
	for i in 200:
		var lv := LodMorph.level_at(keys, i * 0.0005)
		check(lv >= last, "never finer further out")
		last = lv
	check_eq(last, 3, "the coarsest far off")


func test_morph_later_swaps_the_slides_in() -> void:
	var arr := _boxes()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	LodKit.later(m, [arr], 0, true)
	_wait_chains()
	check(int(_levels(m)[0]) >= 14, "the mesh has its morphing levels (%s)" % str(_levels(m)))
	var f := m.surface_get_format(0)
	check((f & Mesh.ARRAY_FORMAT_CUSTOM2) != 0 and (f & Mesh.ARRAY_FORMAT_CUSTOM3) != 0, "its slides in CUSTOM2 and CUSTOM3")
	for sh in ["empire", "building", "monster"]:
		var code := (load("res://shaders/world/%s.gdshader" % sh) as Shader).code
		check(code.contains("lod_morph.gdshaderinc") and code.contains("lod_morph(VERTEX, NORMAL, CUSTOM2, CUSTOM3"), "%s.gdshader slides its levels" % sh)


## Each distinct mesh simplified once: kept in memory and on disk (user://cache/lod) by a
## hash of its arrays - a second call (another run's too) reads it back, the same chain.
func test_morph_chains_cached() -> void:
	var arr := _boxes()
	var vs: PackedVector3Array = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	vs[0] += Vector3(0.0, 0.001 + 0.001 * randf(), 0.0)   # (a mesh of its own: no file from before)
	arr[Mesh.ARRAY_VERTEX] = vs
	var key := LodMorph.cache_key(arr)
	var path := LodMorph.CACHE_DIR.path_join(key + ".bin")
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var made0 := LodMorph.made
	var a := LodMorph.cached(arr)
	check_eq(LodMorph.made, made0 + 1, "made the first time")
	check(FileAccess.file_exists(path), "written to the cache on disk")
	var hits0 := LodMorph.hits
	var b := LodMorph.cached(arr)
	check_eq(LodMorph.hits, hits0 + 1, "found the second time")
	check_eq(str(b["lods"]), str(a["lods"]), "the same levels")
	LodMorph._mem.clear()   # (another run: only the disk has it)
	LodMorph._mem_order.clear()
	LodMorph._mem_bytes = 0
	var c := LodMorph.cached(arr)
	check_eq(LodMorph.made, made0 + 1, "read back from disk, not made again")
	check_eq(c["custom2"], a["custom2"], "its slides as they were")
	check(LodMorph.cache_key(_boxes()) != key, "another mesh: another key")
	DirAccess.remove_absolute(path)


## A chain kept on disk is the one made, to the last index.
func test_kept_on_disk_the_same() -> void:
	var sm := SphereMesh.new()
	sm.radial_segments = 40
	sm.rings = 20
	var arr := sm.get_mesh_arrays()
	arr[Mesh.ARRAY_TANGENT] = null
	var path := LodMorph.CACHE_DIR.path_join("k" + LodKit._key(arr, 0) + ".bin")
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var plain := LodKit.lods(arr)
	var first := LodKit._kept(arr, 0)
	check(FileAccess.file_exists(path), "kept")
	var again := LodKit._kept(arr, 0)
	check(not plain.is_empty() and plain == first and plain == again and plain.keys() == again.keys(), "the same made, kept and read back")
	check(LodKit._key(arr, 1) != LodKit._key(arr, 0), "another format, another file")
