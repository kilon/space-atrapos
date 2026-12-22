extends TestCase
## Nature as ECurve quad cages (nature_ec.gd, flora_ec.gd - always on): the rocks (asteroids, the ring ice, the ground's
## boulders, a carved rock), the mineral deposits, the veins' hologram and every plant species - each object a valid quad
## cage, neutral, in the declared layer; the cages' sizes (the budget); the leaves' materials flagged for the wind; the
## game's contracts (the arrays the shaders and FloraLods read).

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const NEC := preload("res://scripts/world/models/nature_ec.gd")


## Every object of `ecm` valid, quads, neutral, in a declared layer: the faces.

## (The game builds plain meshes; these tests are of the cages - ec_edited.gd: on, as in Morpheas.)
func setup() -> void:
	load("res://scripts/world/ecurve/ec_edited.gd").call("set_all", true)

func _cage_ok(ecm: Dictionary, tag: String) -> int:
	var faces := 0
	var bad: Array = []
	check(str(ecm.get("format", "")) == "ecm", "%s: an ECurve model" % tag)
	for L: Dictionary in ecm.get("layers", []):
		check(str(L["id"]) == "body", "%s: layer %s declared (nature_ec LAYERS: body)" % [tag, L["id"]])
		for o: Dictionary in L["objects"]:
			faces += ECO.face_count(o)
			var err := ECO.validate(o)
			if err != "" and bad.size() < 3:
				bad.append("%s: %s" % [o["id"], err])
			if int(o.get("state", 0)) != ECO.NEUTRAL:
				bad.append("%s: not neutral" % o["id"])
	check(bad.is_empty(), "%s: every object a valid neutral quad cage (%s)" % [tag, str(bad)])
	return faces


func test_rocks_quad_cages_within_budget() -> void:
	CosmosRocks._rock_mesh(2)   # (warmed: the scripts loaded)
	for seed in [1, 77, 9411, 9542, 9673, 123456789]:
		var t0 := Time.get_ticks_usec()
		var ec: Array = CosmosRocks._rock_mesh(seed)
		var us := Time.get_ticks_usec() - t0
		var m: ArrayMesh = ec[0]
		check(m.has_meta("ec_model"), "rock %d: its ECurve model" % seed)
		var faces := _cage_ok(m.get_meta("ec_model"), "rock %d" % seed)
		check_eq(faces, 48, "rock %d: 48 cage faces" % seed)
		var te := NEC.tris_of(m)
		check(te <= 400, "rock %d: triangles within the old sphere's 400 (%d)" % [seed, te])
		check(ec[1] is FastNoiseLite and ec[2] is Vector3, "rock %d: its noise and scale (surface_at's)" % seed)
		var o: Dictionary = m.get_meta("ec_model")["layers"][0]["objects"][0]
		check(not (NEC.MESH.mesh_object(o)["surfaces"][0]["lods"] as Dictionary).is_empty(), "rock %d: its level LOD (the cage)" % seed)
		check_lt(us, 40000.0, "rock %d: made in good time (%d us)" % [seed, us])
		var ee := _surface_gap(m, ec[1], ec[2])
		check(ee.x < 0.3 and ee.y < 0.07, "rock %d: close to the rock's surface (worst %.3f, mean %.4f)" % [seed, ee.x, ee.y])
		print("  rock %d: %d tris (gap %.3f, mean %.4f) %d us" % [seed, te, ee.x, ee.y, us])


## A mesh's worst and mean gap between its triangles' middles and the rock's surface (noise `n`, scale `sc`).
static func _surface_gap(m: ArrayMesh, n: FastNoiseLite, sc: Vector3) -> Vector2:
	var a := m.surface_get_arrays(0)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var worst := 0.0
	var sum := 0.0
	var cnt := 0
	for t in range(0, ix.size(), 3):
		var c := (vs[ix[t]] + vs[ix[t + 1]] + vs[ix[t + 2]]) / 3.0
		if c.length() < 1e-4 or (vs[ix[t + 1]] - vs[ix[t]]).cross(vs[ix[t + 2]] - vs[ix[t]]).length_squared() < 1e-12:
			continue
		var d := c.normalized()
		var g := absf(c.length() - (d * (1.0 + n.get_noise_3dv(d * 1.3) * 0.45) * sc).length())
		worst = maxf(worst, g)
		sum += g
		cnt += 1
	return Vector2(worst, sum / maxf(cnt, 1))


func test_carved_rock() -> void:
	var r: Variant = CosmosRocks._fine_arrays(5, Vector3(1, 0.8, 0.9), [[Vector3(1, 0, 0), 0.4, 0.2]])
	check(r is Dictionary, "a carved rock: the ECurve cage's arrays and LODs")
	if r is Dictionary:
		var tris := ((r["arrays"] as Array)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		check(tris <= 48 * 24 * 2, "carved: within the old sphere's triangles (%d)" % tris)
		check(not (r["lods"] as Dictionary).is_empty(), "carved: its level LOD")


func test_deposits_quad_cages_within_budget() -> void:
	var t0 := Time.get_ticks_usec()
	var ec := DepositsLook.build()
	var us := Time.get_ticks_usec() - t0
	for again in 2:   # (the best of three: a busy machine slows one, not all)
		t0 = Time.get_ticks_usec()
		DepositsLook.build()
		us = mini(us, Time.get_ticks_usec() - t0)
	for k in ["crystal", "ore"]:
		check(ec[k] is ArrayMesh, "deposit %s: a mesh" % k)
		var fa := _cage_ok(ec[k + "_model"], "deposit " + k)
		var te := NEC.tris_of(ec[k])
		check(te <= 3000, "deposit %s: triangles within budget (%d)" % [k, te])
		print("  deposit %s: %d faces, %d tris" % [k, fa, te])
		# the crystal mark (COLOR.r - deposit.gdshader): the cluster's crystals red
		var cs: PackedColorArray = (ec[k] as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var red := 0
		for c in cs:
			red += int(c.r > 0.5)
		check(red > 0 and red < cs.size(), "deposit %s: crystal (and an ore's cubes of metal) marked, rock not (%d)" % [k, red])
	check_lt(us, 60000.0, "deposits made in good time (%d us)" % us)
	var sp := DepositsLook.build(0, {"base_glints": 0.5}, true)
	check((sp["crystal_parts"][1] as Array).size() == DepositsLook.CRYSTALS and (sp["ore_parts"] as Array).size() == 2, "deposits: each part's arrays (Morpheas)")
	check((sp["crystal_joints"] as Array).size() == DepositsLook.CRYSTALS, "deposits: the crystals' joints")


func test_veins_hologram() -> void:
	var sh := PlanetShape.new()
	sh.radius = 3000.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	VeinsLook.holo_mesh([{"chains": VeinsLook.body(rng, Vector3(0, sh.radius - 6.0, 0), sh, sh.radius)[0], "col": Color.WHITE}])   # (warmed: the scripts loaded)
	for seed in [3, 41, 977]:
		rng.seed = seed
		var b := VeinsLook.body(rng, Vector3(0, sh.radius - 6.0, 0), sh, sh.radius)
		var list := [{"chains": b[0], "col": Color(1, 0.6, 0.2, 0.8)}]
		var t0 := Time.get_ticks_usec()
		var ec := VeinsLook.holo_mesh(list)
		var us := Time.get_ticks_usec() - t0
		check(ec.get_surface_count() == 2, "vein %d: its skin and its wire" % seed)
		var faces := _cage_ok(ec.get_meta("ec_model"), "vein %d" % seed)
		var te: int = (ec.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		check(te > 0, "vein %d: a skin (%d tris)" % [seed, te])
		var cs: PackedColorArray = ec.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		check(cs.size() > 0 and cs[0].is_equal_approx(Color(1, 0.6, 0.2, 0.8)), "vein %d: the ore's colour, what's left its alpha" % seed)
		check_lt(us, 50000.0, "vein %d: made in good time (%d us)" % [seed, us])
		print("  vein %d: %d chains, %d faces, %d tris, %d us" % [seed, (b[0] as Array).size(), faces, te, us])


## A plant species built with its cages kept.
static func _built(dname: String, seed := 7) -> Dictionary:
	var type := "ocean" if dname in CosmosFlora.GREEK_TREES + CosmosFlora.GREEK_BUSHES + CosmosFlora.GREEK_FLOWERS \
		+ ["olive", "cypress", "maquis", "phrygana", "turf", "golden", "reeds"] else "rocky"
	var rng := RandomNumberGenerator.new()
	Engine.set_meta("nature_ec_cages", true)
	rng.seed = seed
	var ec := CosmosFlora._species(dname, rng, {}, type)
	Engine.set_meta("nature_ec_cages", false)
	return ec


static func _atris(a: Variant) -> int:
	return (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if a is Array else 0


func test_flora_quad_cages() -> void:
	CosmosFlora._species("oak", RandomNumberGenerator.new(), {}, "ocean")   # (warmed)
	var mats: Script = load("res://scripts/world/ecurve/ec_materials.gd")
	for dname: String in CosmosFlora.KIND_OF:
		var t0 := Time.get_ticks_usec()
		var ec := _built(dname)
		var us := Time.get_ticks_usec() - t0
		var line := "  %-12s" % dname
		for key in ["near", "arrays", "far"]:
			if ec.has(key):
				check(_atris(ec[key]) > 0, "%s %s: drawn" % [dname, key])
				line += " %s %d" % [key, _atris(ec[key])]
		for lod in 3:
			if not ec.has("cage%d" % lod):
				continue
			check_eq(int(ec["strays%d" % lod]), 0, "%s lod %d: no lone triangles" % [dname, lod])
			var fa := _cage_ok(ec["cage%d" % lod], "%s lod %d" % [dname, lod])
			if lod == 1:
				var pts := 0
				for L: Dictionary in (ec["cage1"] as Dictionary)["layers"]:
					for o: Dictionary in L["objects"]:
						pts += (o["p"] as PackedVector3Array).size()
				var vs := ((ec["arrays"] as Array)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				check(pts <= vs * 3 / 2, "%s: cage points near the drawn vertices (%d / %d)" % [dname, pts, vs])
				line += " (%d faces, %d points / %d vertices)" % [fa, pts, vs]
			for L: Dictionary in (ec["cage%d" % lod] as Dictionary)["layers"]:
				for o: Dictionary in L["objects"]:
					var mid: String = (o["mats"] as PackedStringArray)[0]
					var wind := bool((mats.call("builtin", mid)["flags"] as Dictionary).get("wind", false))
					check(wind == (mid in ["flora.leaf", "flora.card", "flora.grass", "flora.bloom"]), "%s: %s's wind flag" % [dname, mid])
		check(ec.has("cage1"), "%s: its cage" % dname)
		print(line + " | %d us" % us)


## The stones' pictures (normal maps, heights, tones): there on everything stone - the rocks, the caves, the ore boulders.
func test_rock_pictures() -> void:
	(load("res://scripts/world/looks/surface_tex.gd") as GDScript).call("ensure")
	for n: String in ["rock", "cave", "deposit"]:
		var sh: Shader = load("res://shaders/world/%s.gdshader" % n)
		var t: TextureLayered = sh.get_default_texture_parameter("rock_tex") as TextureLayered
		check(t != null, "%s: has the stones' pictures" % n)
		if t != null:
			check_eq(t.get_layers(), 8, "%s: six stones, a grain, lichen" % n)
