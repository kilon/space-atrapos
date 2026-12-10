extends TestCase
## Nature as ECurve quad cages (track D5 - nature_ec.gd, flora_ec.gd; switched by the Engine meta "nature_ec"): the
## rocks (asteroids, the ring ice, the ground's boulders, a carved rock), the mineral deposits, the veins' hologram and
## every plant species - each object a valid quad cage, neutral, in the declared layer; triangle counts within the old
## meshes' (the budget); the leaves' materials flagged for the wind; the game's contracts (the arrays the shaders and
## FloraLods read) as the old builds give them.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const NEC := preload("res://scripts/world/models/nature_ec.gd")


func setup() -> void:
	Engine.set_meta("nature_ec", true)


func teardown() -> void:
	Engine.set_meta("nature_ec", false)


## Every object of `ecm` valid, quads, neutral, in a declared layer: the faces.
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


static func _old_rock(seed: int) -> Array:
	Engine.set_meta("nature_ec", false)
	var r: Array = CosmosRocks._rock_mesh(seed)
	Engine.set_meta("nature_ec", true)
	return r


func test_rocks_quad_cages_within_budget() -> void:
	CosmosRocks._rock_mesh(2)   # (warmed: the scripts loaded)
	for seed in [1, 77, 9411, 9542, 9673, 123456789]:
		var tq := Time.get_ticks_usec()
		var old := _old_rock(seed)
		var us_old := Time.get_ticks_usec() - tq
		var t0 := Time.get_ticks_usec()
		var ec: Array = CosmosRocks._rock_mesh(seed)
		var us := Time.get_ticks_usec() - t0
		var m: ArrayMesh = ec[0]
		check(m.has_meta("ec_model"), "rock %d: its ECurve model" % seed)
		var faces := _cage_ok(m.get_meta("ec_model"), "rock %d" % seed)
		check_eq(faces, 48, "rock %d: 48 cage faces" % seed)
		var to := NEC.tris_of(old[0])
		var te := NEC.tris_of(m)
		check(te <= to, "rock %d: triangles within the old's (%d / %d)" % [seed, te, to])
		check(ec[1] is FastNoiseLite and ec[2] is Vector3, "rock %d: its noise and scale (surface_at's)" % seed)
		var o: Dictionary = m.get_meta("ec_model")["layers"][0]["objects"][0]
		check(not (NEC.MESH.mesh_object(o)["surfaces"][0]["lods"] as Dictionary).is_empty(), "rock %d: its level LOD (the cage)" % seed)
		check_lt(us, 40000.0, "rock %d: made in good time (%d us)" % [seed, us])
		# the surface where the old one was: the worst gap between each triangle's middle and the rock's surface there,
		# against the old sphere's
		var eo := _surface_gap(old[0], ec[1], ec[2])
		var ee := _surface_gap(m, ec[1], ec[2])
		check(ee.x <= eo.x * 1.5 and ee.y <= eo.y * 1.2, "rock %d: as close to the rock's surface as the old (worst %.3f / %.3f, mean %.4f / %.4f)" % [seed, ee.x, eo.x, ee.y, eo.y])
		print("  rock %d: old %d tris (gap %.3f, mean %.4f), ec %d tris (gap %.3f, mean %.4f) %d us (old %d us)" % [seed, to, eo.x, eo.y, te, ee.x, ee.y, us, us_old])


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
		check(tris <= 48 * 24 * 2, "carved: within the old's triangles (%d)" % tris)
		check(not (r["lods"] as Dictionary).is_empty(), "carved: its level LOD")


static func _old_deposits(split := false) -> Dictionary:
	Engine.set_meta("nature_ec", false)
	var d := DepositsLook.build(0, {}, split)
	Engine.set_meta("nature_ec", true)
	return d


func test_deposits_quad_cages_within_budget() -> void:
	var old := _old_deposits()
	var t0 := Time.get_ticks_usec()
	var ec := DepositsLook.build()
	var us := Time.get_ticks_usec() - t0
	for k in ["crystal", "ore"]:
		check(ec[k] is ArrayMesh, "deposit %s: a mesh" % k)
		var fa := _cage_ok(ec[k + "_model"], "deposit " + k)
		var to: int = ((old[k] as SurfaceTool).commit_to_arrays()[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		var te := NEC.tris_of(ec[k])
		check(te <= to, "deposit %s: triangles within the old's (%d / %d)" % [k, te, to])
		print("  deposit %s: %d faces, old %d tris, ec %d tris" % [k, fa, to, te])
		# the crystal mark (COLOR.r - deposit.gdshader): the cluster's crystals red
		var cs: PackedColorArray = (ec[k] as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var red := 0
		for c in cs:
			red += int(c.r > 0.5)
		check((red > 0) == (k == "crystal"), "deposit %s: crystal faces marked (%d)" % [k, red])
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
		Engine.set_meta("nature_ec", false)
		var old := VeinsLook.holo_mesh(list)
		Engine.set_meta("nature_ec", true)
		var t0 := Time.get_ticks_usec()
		var ec := VeinsLook.holo_mesh(list)
		var us := Time.get_ticks_usec() - t0
		check(ec.get_surface_count() == 2, "vein %d: its skin and its wire" % seed)
		var faces := _cage_ok(ec.get_meta("ec_model"), "vein %d" % seed)
		var to: int = (old.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		var te: int = (ec.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		check(te <= to, "vein %d: triangles within the old's (%d / %d)" % [seed, te, to])
		var cs: PackedColorArray = ec.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		check(cs.size() > 0 and cs[0].is_equal_approx(Color(1, 0.6, 0.2, 0.8)), "vein %d: the ore's colour, what's left its alpha" % seed)
		check_lt(us, 50000.0, "vein %d: made in good time (%d us)" % [seed, us])
		print("  vein %d: %d chains, %d faces, old %d tris, ec %d tris, %d us" % [seed, (b[0] as Array).size(), faces, to, te, us])


## Every plant species with the switch off and on (the same draws): [old species, EC species, old us, EC us].
static func _both(dname: String, seed := 7) -> Array:
	var type := "ocean" if dname in CosmosFlora.GREEK_TREES + CosmosFlora.GREEK_BUSHES + CosmosFlora.GREEK_FLOWERS \
		+ ["olive", "cypress", "maquis", "phrygana", "turf", "golden", "reeds"] else "rocky"
	var rng := RandomNumberGenerator.new()
	Engine.set_meta("nature_ec", false)
	rng.seed = seed
	var t0 := Time.get_ticks_usec()
	var old := CosmosFlora._species(dname, rng, {}, type)
	var us_old := Time.get_ticks_usec() - t0
	Engine.set_meta("nature_ec", true)
	Engine.set_meta("nature_ec_cages", true)
	rng.seed = seed
	t0 = Time.get_ticks_usec()
	var ec := CosmosFlora._species(dname, rng, {}, type)
	var us := Time.get_ticks_usec() - t0
	Engine.set_meta("nature_ec_cages", false)
	return [old, ec, us_old, us]


static func _atris(a: Variant) -> int:
	return (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if a is Array else 0


func test_flora_quad_cages_within_budget() -> void:
	CosmosFlora._species("oak", RandomNumberGenerator.new(), {}, "ocean")   # (warmed)
	var mats: Script = load("res://scripts/world/ecurve/ec_materials.gd")
	for dname: String in CosmosFlora.KIND_OF:
		var b := _both(dname)
		var old: Dictionary = b[0]
		var ec: Dictionary = b[1]
		var line := "  %-12s" % dname
		for key in ["near", "arrays", "far"]:
			if not old.has(key) or key == "far" and old["far"] == old["arrays"]:
				continue
			var to := _atris(old[key])
			var te := _atris(ec[key])
			check(te <= to, "%s %s: triangles within the old's (%d / %d)" % [dname, key, te, to])
			line += " %s %d->%d" % [key, to, te]
		for lod in 3:
			if not ec.has("cage%d" % lod):
				continue
			check_eq(int(ec["strays%d" % lod]), 0, "%s lod %d: no lone triangles" % [dname, lod])
			var fa := _cage_ok(ec["cage%d" % lod], "%s lod %d" % [dname, lod])
			if lod == 1:
				line += " (%d faces)" % fa
			for L: Dictionary in (ec["cage%d" % lod] as Dictionary)["layers"]:
				for o: Dictionary in L["objects"]:
					var mid: String = (o["mats"] as PackedStringArray)[0]
					var wind := bool((mats.call("builtin", mid)["flags"] as Dictionary).get("wind", false))
					check(wind == (mid in ["flora.leaf", "flora.card", "flora.grass", "flora.bloom"]), "%s: %s's wind flag" % [dname, mid])
		check(ec.has("cage1"), "%s: its cage" % dname)
		if old.has("lods"):
			var lo := 0
			var le := 0
			for e: Array in old["lods"]:
				lo += _atris(e[0])
			for e: Array in ec["lods"]:
				le += _atris(e[0])
			var lv: Array = []
			for i in mini((old["lods"] as Array).size(), (ec["lods"] as Array).size()):
				lv.append("%d/%d" % [_atris(old["lods"][i][0]), _atris(ec["lods"][i][0])])
			# (the chain's levels are FloraLods's - its far blobs placed by k-means over the build's points: a level's
			# few triangles more or less where the clusters fall otherwise; the whole chain within 1%)
			check(le <= lo * 1.01, "%s: the chain's triangles within the old's (%d / %d: %s)" % [dname, le, lo, str(lv)])
			line += " chain %d->%d" % [lo, le]
		print(line + " | %d us -> %d us" % [b[2], b[3]])
