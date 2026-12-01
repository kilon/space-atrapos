extends TestCase
## The animals and the sea's life are models (art/models/fauna/<species>.glb, art/models/sea/<kind>.glb - ECurve
## objects): every part an ECurve solid - a sweep along its rings, finished by RingSolid (its frames, its warp, its
## paint in the file); the kit's species grouped by what moves them (CreatureLook's pivots), the rigged ones skinned to
## their bones; the game reads them on workers (FaunaModels), a creature puts its species' meshes on its pivots, a
## planet's own species rides on a species' body, a sea world recolours its kinds; opened in ECurves each part a live
## ECurve solid - its path edited, its rings follow with their paint.

const FINISH := "res://scripts/world/models/ring_solid.gd"


func _species() -> Array:
	return CosmosFauna.SPECIES.keys().filter(func(id): return not (CosmosFauna.SPECIES[id][11] as Dictionary).has("model"))


## The parts with their extras (the glTF read as the editor reads it).
func _parts(path: String) -> Array:
	var ps := ModelParts.read_gltf(path)
	return ModelParts.parts(ps) if ps else []


## Every species of the kit a model: its solids ECurve sweeps with RingSolid's finish in the file, their groups the
## species' pivots (a body, a head, its legs, a tail if it has one, its wings), painted (skin, eyes), light.
func test_kit_species_are_ecurve_models() -> void:
	for id in _species():
		var path := FaunaModels.fauna(id)
		check(FileAccess.file_exists(path), "%s: its model" % id)
		var parts := _parts(path)
		var bad := []
		var groups := {}
		var eyes := 0
		var tris := 0
		for p: Array in parts:
			var ex: Dictionary = p[3]
			var rec = ex.get("atrapos_ecurve")
			if not (ex.get("atrapos_curves") is Dictionary and rec is Dictionary and str(rec.get("kind", "")) == "sweep" and str(rec["finish"][0]) == FINISH):
				bad.append(p[0])
			groups[str(p[0]).get_slice("_", 0)] = true
			var a: Array = (p[2] as ArrayMesh).surface_get_arrays(0)
			if a[Mesh.ARRAY_COLOR] is PackedColorArray and (a[Mesh.ARRAY_COLOR] as PackedColorArray).size() > 0 and (a[Mesh.ARRAY_COLOR] as PackedColorArray)[0].r < 0.5:
				eyes += 1
			tris += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		var k := CosmosFauna.species(id, RandomNumberGenerator.new())
		var want := CreatureLook.rest(k).keys()
		check(bad.is_empty(), "%s: each an ECurve sweep, RingSolid's finish in the file %s" % [id, str(bad)])
		check(want.all(func(g): return groups.has(g)) and groups.size() == want.size(), "%s: its groups its pivots (%s / %s)" % [id, str(groups.keys()), str(want)])
		check_eq(eyes, 2, "%s: two eyes" % id)
		check(tris > 300 and tris < 5000, "%s: %d triangles" % [id, tris])


## A creature of the kit: its species' meshes (one a group, shared) on its pivots, its legs swinging with its gait; a
## planet's own species on the body it was matched to.
func test_a_creature_wears_its_model() -> void:
	var made := []
	for id in ["goat", "mantis", "eagle", "jelly"]:
		for n in 2:
			var cr := CosmosCreature.new()
			cr.setup(CosmosFauna.species(id, RandomNumberGenerator.new()), null, 3 + n)
			tree.root.add_child(cr)
			made.append(cr)
	for i in patience(120):
		if made.all(func(c): return not c._kit_wait):
			break
		for c in made:
			c._process(0.016)
		await tree.process_frame
	for j in range(0, made.size(), 2):
		var a: CosmosCreature = made[j]
		var b: CosmosCreature = made[j + 1]
		var ma := a.find_children("Mesh_*", "MeshInstance3D", true, false)
		var mb := b.find_children("Mesh_*", "MeshInstance3D", true, false)
		check(ma.size() >= 3 and ma.size() == mb.size(), "%s: its groups' meshes on its pivots (%d)" % [a.kind["id"], ma.size()])
		check(ma.size() > 0 and (ma[0] as MeshInstance3D).mesh == (mb[0] as MeshInstance3D).mesh, "%s: shared by its kind" % a.kind["id"])
		var legs: Array = a._legs
		if not legs.is_empty():
			var piv: Node3D = legs[0][0]
			check(piv.get_child_count() == 1, "%s: a leg's mesh under its hip" % a.kind["id"])
			a.animate(0.2, float(a.kind["walk"]), false, false)
			a.animate(0.2, float(a.kind["walk"]), false, false)
			check(absf(piv.rotation.x) > 0.01, "%s: the leg swings" % a.kind["id"])
	# The body at rest where the model has it: the head's mesh drawn where the model's head is.
	var g: CosmosCreature = made[0]
	var head: Node3D = g._head
	var hm: MeshInstance3D = head.get_node_or_null("Mesh_Head")
	check(hm != null and (hm.global_transform * hm.mesh.get_aabb().get_center()).distance_to(head.global_position) < 0.6 * float(g.kind["size"]), "the head's mesh round its pivot")
	for c in made:
		c.queue_free()
	# A planet's own species (not the 2D game's): a species' body.
	var sh := PlanetShape.new()
	var own := CosmosFauna.design(sh, 77, "rocky")
	check(not own.is_empty() and own.all(func(k): return FileAccess.file_exists(FaunaModels.fauna(str(k.get("body_of", ""))))), "a planet's own species each on a species' model")
	check(own.all(func(k): return not k.has("id") and str(k["name"]) != ""), "their own names")
	await tree.process_frame


## The rigged animals' models: skinned to their bones (weights kept in the file), the dragonfly's wings its second
## surface; the aeromanta's tail knows how far along it is.
func test_rigged_and_shaded_models() -> void:
	var fox: Array = (FaunaModels.arrays(CosmosFox.MODEL) as Array)[0]
	check(fox[Mesh.ARRAY_BONES] is PackedInt32Array and (fox[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array).size() == (fox[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 4, "the fox: its bones and weights")
	var mam: Array = (FaunaModels.arrays(CosmosMammoth.MODEL) as Array)[0]
	check((mam[Mesh.ARRAY_CUSTOM0] as PackedFloat32Array).size() == (mam[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 4, "the mammoth: its rest places (CUSTOM0)")
	var dr: Array = FaunaModels.arrays(CosmosDragonfly.MODEL, "wings")
	check_eq(dr.size(), 2, "the dragonfly: body and wings")
	var wn: PackedVector3Array = dr[1][Mesh.ARRAY_NORMAL]
	check(wn.size() > 0 and wn[0].dot(Vector3.UP) > 0.999, "its wings' given normals")
	for p: Array in _parts(CosmosFox.MODEL):
		var a: Array = (p[2] as ArrayMesh).surface_get_arrays(0)
		if a[Mesh.ARRAY_BONES] == null:
			check(false, "fox's %s: no bones in the file" % p[0])
			break


## The sea's kinds: each a model; a sea world's design recolours them (a copy - the model's own colours kept).
func test_sea_models_and_their_colours() -> void:
	for kind in UnderwaterLook.REF:
		var path := FaunaModels.sea(str(kind))
		var parts := _parts(path)
		check(not parts.is_empty() and parts.all(func(p): return (p[3] as Dictionary).get("atrapos_ecurve") is Dictionary), "%s: a model of ECurve solids (%d)" % [kind, parts.size()])
	var a := UnderwaterLook.arrays_of("coral_branch")
	var red := UnderwaterLook.model("coral_branch", Color(0.9, 0.1, 0.1))
	var blue := UnderwaterLook.model("coral_branch", Color(0.1, 0.3, 0.95))
	var c0: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var cr: PackedColorArray = red[Mesh.ARRAY_COLOR]
	var cb: PackedColorArray = blue[Mesh.ARRAY_COLOR]
	check(cr[0].r > cr[0].b and cb[0].b > cb[0].r, "recoloured to the world's own")
	check((UnderwaterLook.arrays_of("coral_branch")[Mesh.ARRAY_COLOR] as PackedColorArray)[0] == c0[0], "the model's own colours kept")
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var top := 0.0
	for u in uv:
		top = maxf(top, u.y)
	check(top > 0.5, "its height up it in its UVs (the sway)")
	var sh := PlanetShape.new()
	var dz := UnderwaterLook.design_of(sh, 5)
	check_eq((dz["plants"] as Array).size(), 7, "the plants' kinds")
	check(UnderwaterLook.rock_mesh().get_surface_count() == 1, "the boulder")


## Opened in ECurves (Morpheas's modelling) a part is an ECurve solid: its path's end moved, its rings follow - remade
## by RingSolid with its paint.
func test_opens_as_ecurve_solids() -> void:
	var ed: Control = load("res://tests/ecurves_at.gd").open(tree)
	await tree.process_frame
	ed.open_now(FaunaModels.fauna("deer"))
	for i in 240:
		await tree.process_frame
		if not ed.curve_tools._converting():
			break
	var ct = ed.curve_tools
	var head: MeshInstance3D = null
	for p in ed.parts():
		if str(p.name) == "Head_Snout":
			head = p
	check(head != null and head.has_meta("curve_solid") and head.has_meta(ECurveKit.META), "the snout: an ECurve solid, its recipe on it")
	if head:
		var rec: Dictionary = head.get_meta(ECurveKit.META)
		check(str(rec["finish"][0]) == FINISH and (rec["finish"][2] as Dictionary).has("rings"), "its finish back (its rings)")
		var z := head.get_aabb().size
		var spec: Dictionary = head.get_meta("curve_solid")
		var ci: int = ct._curve_index(int(spec["ids"][1]))   # (its path)
		var k: PackedVector3Array = ct.curves[ci]["ctrl"]
		var last := k.size() - 1
		var dir := (k[last] - k[0]).normalized()
		for i in k.size():
			k[i] += dir * 0.3 * float(i) / last   # (stretched along itself)
		ct.curves[ci]["ctrl"] = k
		ct.refresh_solids()
		var a := ECurveKit.arrays_of(head.mesh)
		check(head.get_aabb().size.length() > z.length() + 0.1, "its path edited: the snout follows (%s -> %s)" % [str(z), str(head.get_aabb().size)])
		check(a.size() == Mesh.ARRAY_MAX and a[Mesh.ARRAY_COLOR] is PackedColorArray, "made again with its paint")
	ed.get_parent().queue_free()
	await tree.process_frame


## (Printed) Solids, triangles, file sizes and read times.
func test_cost() -> void:
	var tot := 0
	for id in ["fox", "mammoth", "dragonfly", "aeromanta", "goat", "deer", "mantis"]:
		FaunaModels.forget(FaunaModels.fauna(id))
		var t0 := Time.get_ticks_usec()
		var parts := FaunaModels.read(FaunaModels.fauna(id))
		var arr := FaunaModels.merge(parts)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		var tris := (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		tot += tris
		var f := FileAccess.open(FaunaModels.fauna(id), FileAccess.READ)
		print("  %-10s %3d solids %6d triangles, %4d KB, read and merged in %.1f ms" % [id, parts.size(), tris, (f.get_length() / 1024) if f else 0, ms])
	check(tot > 0, "%d triangles in all" % tot)
