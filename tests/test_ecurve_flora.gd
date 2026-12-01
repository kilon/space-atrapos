extends TestCase
## The plants are ECurve models (FloraLook: art/models/flora/ - every species' variants): each solid made of the
## model's own curves (its recipe and finish in the file), finished with the flora shader's data (colours, leaves,
## sway, leaf cards); the game reads them as parts (the twigs, the leaf cards, the far crown's clumps) and cuts the
## levels of detail from them; a world's colours are its own; opened in ECurves they're live ECurve solids.


## Every model: there, read, its solids with their recipes in the file, within its budget.
func test_every_plant_is_an_ecurve_model() -> void:
	var total := 0
	for path: String in FloraLook.all_paths():
		check(FileAccess.file_exists(path), "%s: its model file" % path)
		check(FileAccess.file_exists(path + ".curves.json"), "%s: its curves" % path)
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_file(path, st) != OK:
			check(false, "%s: read as a glTF" % path)
			continue
		var solids := 0
		var bad := 0
		for n: GLTFNode in st.get_nodes():
			if n.mesh < 0:
				continue
			solids += 1
			var ex: Dictionary = n.get_meta("extras", {})
			if not (ex.get("atrapos_curves") is Dictionary and ex.get("atrapos_ecurve") is Dictionary):
				bad += 1
			elif str((ex["atrapos_ecurve"]["finish"] as Array)[0]) != FloraLook.ME:
				bad += 1
		check(solids >= 1 and bad == 0, "%s: %d ECurve solids, each its recipe and FloraLook's finish in the file (%d without)" % [path.get_file(), solids, bad])
		var p := FloraLook.read(path)
		var a: Array = p["arrays"]
		var tris := (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		total += tris
		check(tris > 20 and tris < 7000, "%s: within budget (%d triangles)" % [path.get_file(), tris])
		var n := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		check((a[Mesh.ARRAY_TEX_UV2] as PackedVector2Array).size() == n and (a[Mesh.ARRAY_COLOR] as PackedColorArray).size() == n
			and (p["el"] as PackedInt32Array).size() == n, "%s: its data on every vertex" % path.get_file())
	print("    %d models, %d triangles" % [FloraLook.all_paths().size(), total])


## A leafy tree's model as parts: its twigs, every leaf card on one of its clump's twigs, the far crown's clumps; the
## leaf cards cut by the shader, the leaves marked and swaying.
func test_a_tree_read_as_parts() -> void:
	for d in ["olive", "oak", "stone_pine"]:
		var p := FloraLook.plant(d, 0)
		var kinds := {}
		var bad := 0
		for e: Dictionary in p["els"]:
			kinds[e["kind"]] = int(kinds.get(e["kind"], 0)) + 1
			if e["kind"] == "card" and (int(e["twig"]) < 0 or p["els"][int(e["twig"])]["kind"] != "twig" or int(e["clump"]) < 0):
				bad += 1
			if e["kind"] == "twig" and (int(e["clump"]) < 0 or p["els"][int(e["clump"])]["kind"] != "clump"):
				bad += 1
		check(int(kinds.get("card", 0)) > 300 and int(kinds.get("twig", 0)) > 20 and int(kinds.get("clump", 0)) >= 6 and int(kinds.get("branch", 0)) > 5,
			"%s: cards, twigs, clumps, branches (%s)" % [d, str(kinds)])
		check_eq(bad, 0, "%s: each card on a twig of its clump, each twig in a clump" % d)
		check(bool(p["cards"]), "%s: leaf cards" % d)
		var u2: PackedVector2Array = p["arrays"][Mesh.ARRAY_TEX_UV2]
		var uv: PackedVector2Array = p["arrays"][Mesh.ARRAY_TEX_UV]
		var cards := 0
		var leaves := 0
		var sway := 0
		for i in u2.size():
			if u2[i].x > 2.5 and u2[i].x < 6.5:
				cards += 1
			elif u2[i].x > 0.5:
				leaves += 1
			if uv[i].y > 0.1:
				sway += 1
		check(cards > 1000 and leaves > 50, "%s: leaf cards and the crown's clumps marked (%d, %d)" % [d, cards, leaves])
		check(sway > u2.size() / 2, "%s: it sways (%d of %d)" % [d, sway, u2.size()])


## A world's colours: the model recoloured - its leaves the world's, its shading kept; frost stays white.
func test_recoloured_for_the_world() -> void:
	var p := FloraLook.plant("glowtree", 0)
	var red := FloraLook.recoloured(p, {"leaf": Color(0.9, 0.1, 0.1), "bark": Color(0.3, 0.05, 0.05)})
	var blue := FloraLook.recoloured(p, {"leaf": Color(0.1, 0.1, 0.9), "bark": Color(0.05, 0.05, 0.3)})
	var r := Color(0, 0, 0)
	var b := Color(0, 0, 0)
	for c in (red[Mesh.ARRAY_COLOR] as PackedColorArray):
		r += c
	for c in (blue[Mesh.ARRAY_COLOR] as PackedColorArray):
		b += c
	check(r.r > r.b * 3.0 and b.b > b.r * 3.0, "red on one world, blue on another (%s / %s)" % [str(r), str(b)])
	check(p["arrays"][Mesh.ARRAY_COLOR] != red[Mesh.ARRAY_COLOR], "the model's own data untouched")
	var f := FloraLook.plant("fir_frost", 0)
	var white := 0
	for c in (FloraLook.recoloured(f, {"leaf": Color(0.6, 0.1, 0.3)})[Mesh.ARRAY_COLOR] as PackedColorArray):
		if c.r > 0.8 and c.g > 0.8 and c.b > 0.8:
			white += 1
	check(white > 20, "the frost stays white (%d)" % white)


## A species of a world: its model's levels of detail - many for a leafy tree, its leaves on cards.
func test_species_from_models() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var sp := CosmosFlora._species("olive", rng, {"land_mid": Color(0.36, 0.42, 0.24)}, "ocean")
	check(str(sp["model"]).begins_with(FloraLook.DIR + "olive"), "an olive's model (%s)" % str(sp["model"]))
	check((sp["lods"] as Array).size() >= 7 and bool(sp.get("cards", false)), "its levels (%d), its leaf cards" % (sp["lods"] as Array).size())
	var g := CosmosFlora._species("turf", rng, {"land_mid": Color(0.36, 0.42, 0.24)}, "ocean")
	check(not g.has("lods") and (g["arrays"][Mesh.ARRAY_TEX_UV2] as PackedVector2Array)[0].y > 10.0, "grass: one mesh, fading out (UV2.y)")


## Read on a worker (the game's planets design their plants there): no renderer asked.
func test_read_on_a_worker() -> void:
	FloraLook.forget()
	var out := []
	var id := WorkerThreadPool.add_task(func():
		for d in ["carob", "reeds", "cactus"]:
			out.append(FloraLook.plant(d, 1)))
	WorkerThreadPool.wait_for_task_completion(id)
	check(out.size() == 3 and out.all(func(p): return (p["arrays"][Mesh.ARRAY_INDEX] as PackedInt32Array).size() > 0), "read on a worker")


## Opened in ECurves: live ECurve solids of the model's own curves - a twig's section edited remakes it, finished.
func test_a_plant_opens_as_ecurve_solids() -> void:
	var ed: Control = load("res://tests/ecurves_at.gd").open(tree)
	await tree.process_frame
	ed.open_now(FloraLook.path_of("fig", 0))
	for i in 120:
		await tree.process_frame
		if not ed.curve_tools._converting():
			break
	var ct = ed.curve_tools
	var trunk: MeshInstance3D = null
	var leaves: MeshInstance3D = null
	var solids := 0
	for p in ed.parts():
		if p.has_meta("curve_solid"):
			solids += 1
		if str(p.name) == "Trunk1":
			trunk = p
		if str(p.name) == "Leaves1":
			leaves = p
	check(solids > 50, "its parts ECurve solids (%d)" % solids)
	check(trunk != null and trunk.has_meta(ECurveKit.META) and leaves != null and leaves.has_meta(ECurveKit.META), "its trunk and leaves: ECurve solids, their recipes on them")
	if trunk:
		var w := trunk.get_aabb().size.x
		var spec: Dictionary = trunk.get_meta("curve_solid")
		var ci: int = ct._curve_index(int(spec["ids"][0]))
		var k: PackedVector3Array = ct.curves[ci]["ctrl"]
		k[1] = k[0] + (k[1] - k[0]) * 3.0   # (its foot three times as wide)
		ct.curves[ci]["ctrl"] = k
		ct.refresh_solids()
		var a := ECurveKit.arrays_of(trunk.mesh)
		check(trunk.get_aabb().size.x > w * 1.3, "an edit: its foot wider (%.2f -> %.2f)" % [w, trunk.get_aabb().size.x])
		check(a.size() == Mesh.ARRAY_MAX and a[Mesh.ARRAY_TEX_UV2] is PackedVector2Array and (a[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size() > 0,
			"finished again: the flora shader's data on it")
	ed.get_parent().queue_free()
	await tree.process_frame
