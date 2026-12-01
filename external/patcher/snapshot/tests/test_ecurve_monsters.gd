extends TestCase
## The space monsters are models (art/models/monsters/<kind>.glb - ECurve objects): every part an ECurve solid - a
## sweep (a section along its path) or an extrude (a fin's outline) - with its recipe and finish in the file, closed,
## each creature as light as its old tubes; the game merges a model into one mesh with its sway (the finish's colours
## and CUSTOM0) and its hit spheres; opened in ECurves (Morpheas's modelling) each part a live ECurve solid.

## Triangles before the parts were ECurve solids (the old kit's, 400 m) - none heavier now.
const BUDGET := {"void_leviathan": 5982, "cetus": 4822, "charybdis": 10166, "skylla": 11508, "hydra": 18912,
	"cerberus": 8916, "chimera": 6768, "echidna": 5784, "minotaur": 3828}
const FINISH := "res://scripts/world/space/cosmos_monster.gd"


func _parts(k: String) -> Array:
	var ps := ModelParts.now(CosmosMonster.model_path(k))
	return ModelParts.parts(ps) if ps else []


## Each kind a model: its parts named once, each an ECurve solid (sweep or extrude) with its recipe and finish in the
## file, closed, coloured and swaying (COLOR, CUSTOM0 - kept by the importer); as light as before.
func test_models_are_ecurve_solids() -> void:
	var MB: GDScript = load("res://scripts/editor/mesh/mesh_bool.gd")
	for k in CosmosMonster.KINDS:
		check(ResourceLoader.exists(CosmosMonster.model_path(k)), "%s: its model" % k)
		var parts := _parts(k)
		var names := {}
		var open := []
		var bad := []
		var tris := 0
		for p: Array in parts:
			names[p[0]] = true
			var ex: Dictionary = p[3]
			var sol = ex.get("atrapos_curves")
			var rec = ex.get("atrapos_ecurve")
			if not (sol is Dictionary and rec is Dictionary and ["sweep", "extrude"].has(str(rec.get("kind", ""))) and str(rec["finish"][0]) == FINISH):
				bad.append(p[0])
			var a := ECurveKit.arrays_of(p[2])
			var nv := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			if not (a[Mesh.ARRAY_COLOR] is PackedColorArray and (a[Mesh.ARRAY_COLOR] as PackedColorArray).size() == nv
					and a[Mesh.ARRAY_CUSTOM0] is PackedFloat32Array and (a[Mesh.ARRAY_CUSTOM0] as PackedFloat32Array).size() == nv * 4):
				bad.append(str(p[0]) + " (data)")
			if MB.problem(p[2], str(p[0])) != "":
				open.append(p[0])
			tris += (p[2] as Mesh).get_faces().size() / 3
		check(parts.size() > 10 and names.size() == parts.size(), "%s: %d parts, each its own name" % [k, parts.size()])
		check(bad.is_empty(), "%s: each an ECurve solid, its recipe and finish in the file, its colour and sway %s" % [k, str(bad)])
		check(open.is_empty(), "%s: every part a closed solid %s" % [k, str(open)])
		check(tris <= int(BUDGET[k]), "%s: %d triangles (%d before)" % [k, tris, BUDGET[k]])
		check(ModelParts.kept(parts), "%s: its parts' data kept by the importer (merged on a worker)" % k)


## The game's mesh: one surface, its colours and sway (CUSTOM0), no UVs; hit spheres along its body - the tentacles'
## tips swaying more than their roots.
func test_one_mesh_with_its_sway() -> void:
	for k in CosmosMonster.KINDS:
		var out := CosmosMonster.merge(_parts(k))
		var m: ArrayMesh = out["mesh"]
		var a := m.surface_get_arrays(0)
		var nv := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		check(m.get_surface_count() == 1 and (a[Mesh.ARRAY_CUSTOM0] as PackedFloat32Array).size() == nv * 4 and (a[Mesh.ARRAY_COLOR] as PackedColorArray).size() == nv,
			"%s: one mesh, every vertex its colour and sway" % k)
		var box := m.get_aabb().grow(5.0)
		var inside := (out["spheres"] as Array).all(func(s): return box.has_point(s[0]))
		check((m.surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV) == 0 and (out["spheres"] as Array).size() >= 4 and inside,
			"%s: no UVs drawn, %d hit spheres, all in its body" % [k, (out["spheres"] as Array).size()])
	var L := float(EnemyTypes.MONSTERS["void_leviathan"]["length"])
	for p: Array in _parts("void_leviathan"):
		if str(p[0]) == "Tentacle1":
			var cu: PackedFloat32Array = ECurveKit.arrays_of(p[2])[Mesh.ARRAY_CUSTOM0]
			var lo := INF
			var hi := 0.0
			for i in range(1, cu.size(), 4):
				lo = minf(lo, cu[i])
				hi = maxf(hi, cu[i])
			check(lo < 0.5 and hi > L * 0.045 and int(cu[3]) == 3, "a tentacle writhes (group 3), still at its root, its tip most (%.1f .. %.1f m)" % [lo, hi])


## In the game: a creature met loads its model on a worker, merged there (once a kind - shared), and is hit along its body.
func test_a_creature_built_from_its_model() -> void:
	var a := CosmosMonster.new()
	a.setup("cetus", null, 1, {})
	for i in patience(600):
		a.poll()
		if a.built:
			break
		await tree.process_frame
	check(a.built and a.get_node_or_null("Body") is MeshInstance3D, "built from its model")
	var b := CosmosMonster.new()
	b.setup("cetus", null, 2, {})
	b.poll()
	check(b.built and (b.get_node("Body") as MeshInstance3D).mesh == (a.get_node("Body") as MeshInstance3D).mesh, "the next of its kind at once: the same mesh")
	tree.root.add_child(a)
	a.global_position = Vector3(1000, 0, 0)
	var s: Array = a._spheres[0]
	var c: Vector3 = a.to_global(s[0])
	check(a.bolt_hit(c + Vector3(0, 0, -200), Vector3.BACK, 400.0), "a bolt through its body hits it")
	check(not a.bolt_hit(c + Vector3(0, 2000, -200), Vector3.BACK, 400.0), "one far above misses")
	a.free()
	b.free()


## Opened in ECurves (Morpheas's modelling): its parts ECurve solids of the model's own curves, their recipes (a finish)
## back on them - an edit to a tube's path remakes it, its finish (taper, sway) made again.
func test_opens_as_ecurve_solids() -> void:
	var ed: Control = load("res://tests/ecurves_at.gd").open(tree)
	await tree.process_frame
	ed.open_now(CosmosMonster.model_path("cetus"))
	for i in 240:
		await tree.process_frame
		if not ed.curve_tools._converting():
			break
	var ct = ed.curve_tools
	var body: MeshInstance3D = null
	for p in ed.parts():
		if str(p.name) == "Body":
			body = p
	check(body != null and body.has_meta("curve_solid") and body.has_meta(ECurveKit.META), "its body: an ECurve solid, its recipe on it")
	if body:
		var rec: Dictionary = body.get_meta(ECurveKit.META)
		check(str(rec["finish"][1]) == "finish" and (rec["finish"][2] as Dictionary).has("r"), "its finish back (its taper's radii)")
		var h := body.get_aabb().size.y
		var spec: Dictionary = body.get_meta("curve_solid")
		var ci: int = ct._curve_index(int(spec["ids"][1]))   # (its path)
		var k: PackedVector3Array = ct.curves[ci]["ctrl"]
		for i in k.size():
			k[i] += Vector3(0, 80.0 * float(i) / k.size(), 0)   # (its tail raised)
		ct.curves[ci]["ctrl"] = k
		ct.refresh_solids()
		var a := ECurveKit.arrays_of(body.mesh)
		check(body.get_aabb().size.y > h + 40.0, "its path edited: the body follows (%.0f -> %.0f m high)" % [h, body.get_aabb().size.y])
		check(a.size() == Mesh.ARRAY_MAX and a[Mesh.ARRAY_CUSTOM0] is PackedFloat32Array, "made again with its finish (its sway)")
	ed.get_parent().queue_free()
	await tree.process_frame


## (Printed) Triangles, file sizes and merge times.
func test_cost() -> void:
	var tot := 0
	for k in CosmosMonster.KINDS:
		var parts := _parts(k)
		var t0 := Time.get_ticks_usec()
		var out := CosmosMonster.merge(parts)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		var tris: int = (out["mesh"] as ArrayMesh).get_faces().size() / 3
		tot += tris
		var f := FileAccess.open(CosmosMonster.model_path(k), FileAccess.READ)
		print("  %-15s %3d parts %6d triangles, %4d KB, merged in %.1f ms" % [k, parts.size(), tris, (f.get_length() / 1024) if f else 0, ms])
	check(tot > 0, "%d triangles in all" % tot)
