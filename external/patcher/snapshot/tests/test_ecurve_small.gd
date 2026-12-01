extends TestCase
## The loot pouch and the mineral deposits are models (art/models/loot/pouch.glb, art/models/deposits/*.glb - ECurve
## objects): the pouch's sack and the deposits' crystals ECurve solids with their recipes and finishes in the file, as
## light as their old shapes, closed where they should be; the game's meshes made of them; opened in ECurves, an edit
## to a curve remakes the solid with its finish. (Your ship is a model too: test_ecurve_ships.)

const MB_PATH := "res://scripts/editor/mesh/mesh_bool.gd"


func _tris(m: Mesh) -> int:
	return m.get_faces().size() / 3 if m else 0


func _parts(path: String) -> Array:
	var ps := ModelParts.now(path)
	return ModelParts.parts(ps) if ps else []


## The pouch: one revolved profile (its recipe and finish in the file), lumped, the cord and the clasp coloured -
## lighter than before; the game's pouch is its mesh.
func test_loot_pouch() -> void:
	check(ResourceLoader.exists(LootLook.MODEL), "its model")
	var parts := _parts(LootLook.MODEL)
	check(parts.size() == 1 and parts[0][0] == "Sack", "one part, the sack (%s)" % str(parts.map(func(p): return p[0])))
	if parts.is_empty():
		return
	var rec = (parts[0][3] as Dictionary).get("atrapos_ecurve")
	check((parts[0][3] as Dictionary).get("atrapos_curves") is Dictionary and rec is Dictionary and rec["kind"] == "revolve"
		and str(rec["finish"][0]) == "res://scripts/world/looks/loot_look.gd" and str(rec["finish"][1]) == "pouch", "an ECurve solid: its recipe and finish in the file")
	var arr := ECurveKit.arrays_of(parts[0][2])
	var n: int = (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	check(n <= 320 and n > 200, "as light as before (%d triangles; was 320)" % n)
	var alphas := {}
	for c: Color in arr[Mesh.ARRAY_COLOR]:
		alphas[snappedf(c.a, 0.1)] = true
	check(alphas.has(1.0) and alphas.has(0.5) and alphas.has(0.0), "leather, cord and the clasp (%s)" % str(alphas.keys()))
	var size := (parts[0][2] as Mesh).get_aabb().size
	check(size.x > 0.33 and size.x < 0.45 and size.y > 0.3 and size.y < 0.34, "its size (%s)" % str(size))
	check(CosmosLoot.mesh() == parts[0][2], "the game's pouch: the model's sack")


## The deposits: nine crystals, each a revolved profile (six facets and a point - its recipe and finish in the file),
## out of a stub of rock; the cluster as light as before, the crystals marked; an ore boulder.
func test_deposit_crystals() -> void:
	var parts := _parts(DepositsLook.MODELS[0])
	var crystals := parts.filter(func(p): return str(p[0]).begins_with("Crystal"))
	check(crystals.size() == 9 and parts.any(func(p): return p[0] == "Stub"), "nine crystals and a stub (%s)" % str(parts.map(func(p): return p[0])))
	var each := 0
	for p: Array in crystals:
		each = maxi(each, _tris(p[2]))
		var rec = (p[3] as Dictionary).get("atrapos_ecurve")
		check(rec is Dictionary and rec["kind"] == "revolve" and str(rec["finish"][1]) == "faceted", "%s: its recipe and finish" % p[0])
	check(each <= 18, "a crystal: six sides and a point (%d triangles)" % each)
	var d := DepositsLook.build()
	var a: Array = d["crystal"]
	var n := (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	check(n <= 386, "the cluster as light as before (%d; was 386)" % n)
	var red := {}
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var cols: PackedColorArray = a[Mesh.ARRAY_COLOR]
	for t in ix.size():
		if cols[ix[t]].r > 0.5:
			red[t / 3] = true
	check(red.size() == 9 * each, "the crystals marked (%d triangles)" % red.size())
	# (facing out: each facet's normal away from its crystal's middle)
	var fa := ECurveKit.arrays_of(crystals[3][2])
	var out := 0
	var v: PackedVector3Array = fa[Mesh.ARRAY_VERTEX]
	var nr: PackedVector3Array = fa[Mesh.ARRAY_NORMAL]
	var mid := (crystals[3][2] as Mesh).get_aabb().get_center()
	for i in v.size():
		if nr[i].dot(v[i] - mid) > -0.01:
			out += 1
	check(out == v.size(), "its facets face out (%d of %d)" % [out, v.size()])
	var ore: Array = d["ore"]
	check((ore[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 >= 400, "the ore boulder (%d triangles)" % ((ore[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3))
	var ms := CosmosDeposits.meshes()
	check(ms.size() == 2 and (ms[0] as Mesh).get_surface_count() == 1 and (ms[1] as Mesh).get_surface_count() == 1, "the game's two shared meshes")


## Opened in ECurves (Morpheas's modelling): a crystal an ECurve solid, its finish back on it - an edit lengthens it,
## faceted again.
func test_crystals_open_as_ecurve_solids() -> void:
	var ed: Control = load("res://tests/ecurves_at.gd").open(tree)
	await tree.process_frame
	ed.open_now(DepositsLook.MODELS[0])
	for i in 120:
		await tree.process_frame
		if not ed.curve_tools._converting():
			break
	var ct = ed.curve_tools
	var c1: MeshInstance3D = null
	for p in ed.parts():
		if str(p.name) == "Crystal1":
			c1 = p
	check(c1 != null and c1.has_meta("curve_solid") and c1.has_meta(ECurveKit.META), "Crystal1: an ECurve solid, its recipe on it")
	if c1:
		var t := c1.get_aabb().end.y
		var spec: Dictionary = c1.get_meta("curve_solid")
		var ci: int = ct._curve_index(int(spec["ids"][0]))
		var k: PackedVector3Array = ct.curves[ci]["ctrl"]
		k[2] = k[2] + Vector3.UP * 0.8
		ct.curves[ci]["ctrl"] = k
		ct.refresh_solids()
		var a := ECurveKit.arrays_of(c1.mesh)
		check(c1.get_aabb().end.y > t + 0.5, "an edit: its point higher (%.2f -> %.2f)" % [t, c1.get_aabb().end.y])
		check(a.size() == Mesh.ARRAY_MAX and (a[Mesh.ARRAY_COLOR] as PackedColorArray).size() > 0 and (a[Mesh.ARRAY_COLOR] as PackedColorArray)[0].r > 0.5, "faceted again: marked crystal")
	ed.get_parent().queue_free()
	await tree.process_frame


## The models' parts merged on a worker while the main thread waits (their data kept by the importer - no mesh read
## back from the renderer: nothing to wait on).
func test_merged_on_a_worker() -> void:
	var parts := [_parts(DepositsLook.MODELS[0]), _parts(DepositsLook.MODELS[1]), _parts(LootLook.MODEL)]
	check(parts.all(func(p): return ModelParts.kept(p)), "their data kept on their meshes")
	var out := []
	var id := WorkerThreadPool.add_task(func():
		for p in parts:
			out.append(ModelParts.merged(p)))
	WorkerThreadPool.wait_for_task_completion(id)
	check(out.size() == 3 and out.all(func(a): return (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() > 0), "merged on a worker")
