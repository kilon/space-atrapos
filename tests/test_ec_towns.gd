extends TestCase
## The towns and their buildings as ECurve quad cages, always (town_ec.gd - tracks D3 / S3): every empire's town recorded as quads only - each object valid and neutral, a layer a building
## (the layers declared: town_ec.LAYERS), its materials the building slots; every contract the game reads (solids -
## collision, floors and roof heights -, doors, spots, homes, lamps, streets, places, canals) as the plain builder's
## (the reference: _make with rec false) gives them; the meshes about the same surface; round things rings of the fewest
## points on arcs, flat faces in objects of their own at level 0; the lamps' corner colours kept (flames sunk by day);
## the looks drawn in the town's builder (the farmhouse, the market, the farm warehouse, the statue, the harbour, the
## depot) and the dungeons.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const TE := preload("res://scripts/world/life/town_ec.gd")
const EMPIRES := ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades"]


## Both builds of a town: [the plain builder's, the cages'].

## (The game builds plain meshes; these tests are of the cages - ec_edited.gd: on, as in Morpheas.)
func setup() -> void:
	load("res://scripts/world/ecurve/ec_edited.gd").call("set_all", true)

func _both(kind: String, seed: int, emp: String) -> Array:
	var old := CosmosTown._make(kind, seed, emp, [false], false, false, false, true, false)
	var ec := CosmosTown._make(kind, seed, emp)
	return [old, ec]


## Every object of `ecm` a valid, neutral quad cage in a declared layer; [layers, objects, faces].
func _cage_ok(ecm: Dictionary, tag: String) -> Array:
	var objs := 0
	var faces := 0
	var bad: Array = []
	for L: Dictionary in ecm["layers"]:
		check(TE.layer_allowed(str(L["id"])), "%s: layer %s declared (town_ec LAYERS)" % [tag, L["id"]])
		for o: Dictionary in L["objects"]:
			objs += 1
			faces += ECO.face_count(o)
			var err := ECO.validate(o)
			if err != "" and bad.size() < 3:
				bad.append("%s: %s" % [o["id"], err])
			if int(o.get("state", 0)) != ECO.NEUTRAL:
				bad.append("%s: not neutral" % o["id"])
			for m: String in (o["mats"] as PackedStringArray):
				if not m.begins_with("building."):
					bad.append("%s: material %s" % [o["id"], m])
					break
	check(bad.is_empty(), "%s: every object a valid neutral quad cage (%s)" % [tag, str(bad)])
	return [(ecm["layers"] as Array).size(), objs, faces]


## A value's plain form (solids hold AABBs and kit pieces - RefCounted: compared by their properties, not their ids).
func _plain(v: Variant) -> Variant:
	if v is Array:
		return (v as Array).map(func(x): return _plain(x))
	if v is Dictionary:
		var d := {}
		for k in v:
			d[k] = _plain(v[k])
		return d
	if v is Object:
		var d := {}
		for p: Dictionary in (v as Object).get_property_list():
			if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				d[p["name"]] = _plain((v as Object).get(p["name"]))
		return d
	return v


func _area(meshes: Array) -> float:
	var a := 0.0
	for m: ArrayMesh in meshes:
		for s in m.get_surface_count():
			var arr := m.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			for t in range(0, ix.size(), 3):
				a += (v[ix[t + 1]] - v[ix[t]]).cross(v[ix[t + 2]] - v[ix[t]]).length() * 0.5
	return a


func test_every_empire_a_valid_quad_cage_with_its_contracts() -> void:
	for emp: String in EMPIRES:
		var both := _both("village", 7, emp)
		var old: Dictionary = both[0]
		var ec: Dictionary = both[1]
		check(not (ec["ecm"] as Dictionary).is_empty(), "%s: its cages" % emp)
		if (ec["ecm"] as Dictionary).is_empty():
			continue
		var n := _cage_ok(ec["ecm"], emp)
		check(n[1] > 50 and n[2] > 10000, "%s: %d layers, %d objects, %d faces" % [emp, n[0], n[1], n[2]])
		check((ec["ecm"]["layers"] as Array).any(func(L): return str(L["id"]).begins_with("part:houses#")), "%s: a layer a house" % emp)
		for k in ["solids", "doors", "spots", "homes", "lamps", "streets", "haunts", "wet", "ways", "port", "plan", "grid"]:
			check(str(_plain(old[k])) == str(_plain(ec[k])), "%s: %s as the plain build's" % [emp, k])
		check_eq(old["meshes"].size(), ec["meshes"].size(), "%s: its blocks" % emp)


func test_a_city_every_building_its_own_layer() -> void:
	var both := _both("city", 1234, "minoa")
	var ec: Dictionary = both[1]
	var n := _cage_ok(ec["ecm"], "city")
	var ids: Array = (ec["ecm"]["layers"] as Array).map(func(L): return str(L["id"]))
	for want in ["part:houses#palace", "part:shrine", "part:storehouse", "part:storehouse#logistics", "part:streets", "part:places", "part:props"]:
		check(want in ids, "the city's layer %s" % want)
	for kind in ["part:houses#", "part:gardens#", "part:offices#", "part:plazas#", "part:parks#"]:
		check(ids.any(func(i): return str(i).begins_with(kind)), "the city's %s* layers" % kind)
	check(ids.size() > 40, "the city: %d layers, %d objects, %d faces" % n)
	for k in ["solids", "doors", "homes", "lamps", "plan"]:
		check(str(_plain(both[0][k])) == str(_plain(ec[k])), "the city's %s as the plain build's" % k)
	# (about the same surface: rings of the fewest points on arcs, level 1 - a round thing a little rounder)
	var a0 := _area(both[0]["meshes"])
	var a1 := _area(ec["meshes"])
	check(absf(a1 - a0) / a0 < 0.02, "the city's surface %.0f m2 vs %.0f m2" % [a1, a0])
	var st: Dictionary = ec["ec_stats"]
	check(int(st["errors"]) == 0, "every object meshed")
	print("city: lone %d rings %d fans %d; %d points, %d mesh vertices, %d plain triangles, %d drawn, %d ms" % [st["lone"], st["rings"], st["fans"], st["points"], st["verts"], st["old_tris"], st["tris"], int(st["us"]) / 1000])
	check(float(st["points"]) < float(st["old_tris"]) * 2.0 * 0.6, "points %d under 0.6 of the plain mesh's vertices (%d triangles, 4 vertices a pair)" % [st["points"], st["old_tris"]])


## Round things (lathes, tubes, discs): level-2 objects whose ring edges are arcs; flat faces: level-0 objects.
func test_rings_on_arcs_and_flat_faces_level_0() -> void:
	var ec: Dictionary = _both("city", 1234, "minoa")[1]
	var arcs := 0
	var flat0 := 0
	var round2 := 0
	var bad := 0
	for L: Dictionary in ec["ecm"]["layers"]:
		for o: Dictionary in L["objects"]:
			var lv := int(o.get("level", 0))
			if str(o["id"]).ends_with("_round"):
				round2 += 1
				if lv != 2:
					bad += 1
				for k in (o["e"] as Dictionary):
					if int(o["e"][k]["k"]) == ECO.ARC:
						arcs += 1
			elif lv != 0:
				bad += 1
			else:
				flat0 += 1
	check(bad == 0, "every object level 0 (flat) or 2 (round)")
	check(round2 > 20 and arcs > 500, "round objects %d with %d arc edges" % [round2, arcs])
	check(flat0 > 100, "flat objects at level 0: %d" % flat0)


## A column (a lathe of 12) as rings of 6 on arcs; a disc of 8 as a ring of 8 on arcs.
func test_a_column_a_ring_of_the_fewest_points() -> void:
	var b := CosmosTown.Builder.new()
	b.emp = "minoa"
	b.column(Vector3.ZERO, 3.0)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = b.verts
	arr[Mesh.ARRAY_NORMAL] = b.norms
	arr[Mesh.ARRAY_COLOR] = b.cols
	arr[Mesh.ARRAY_INDEX] = b.idx
	var r := TE.of_arrays(arr, [], {"threads": false})
	var st: Dictionary = r["stats"]
	_cage_ok(r["ecm"], "column")
	check(int(st["errors"]) == 0, "meshed")
	check(int(st["points"]) * 2 < b.verts.size(), "the column %d points vs %d vertices" % [st["points"], b.verts.size()])
	var d := CosmosTown.Builder.new()
	d.disc(Vector3.ZERO, Vector3.BACK, 0.4, 0.2, CosmosTown.WOOD, 8)
	var da := []
	da.resize(Mesh.ARRAY_MAX)
	da[Mesh.ARRAY_VERTEX] = d.verts
	da[Mesh.ARRAY_NORMAL] = d.norms
	da[Mesh.ARRAY_COLOR] = d.cols
	da[Mesh.ARRAY_INDEX] = d.idx
	var rd := TE.of_arrays(da, [], {"threads": false})
	var arcs := 0
	for L: Dictionary in rd["ecm"]["layers"]:
		for o: Dictionary in L["objects"]:
			for k in (o["e"] as Dictionary):
				if int(o["e"][k]["k"]) == ECO.ARC:
					arcs += 1
	check(arcs >= 8, "the disc's ring edges arcs (%d)" % arcs)
	check(int(rd["stats"]["points"]) <= 17, "the disc: %d points (two rings of 8 and the cap's middle)" % rd["stats"]["points"])


func test_lamps_keep_their_corner_colours() -> void:
	var ec: Dictionary = _both("village", 7, "minoa")[1]
	var painted := 0
	for L: Dictionary in ec["ecm"]["layers"]:
		for o: Dictionary in L["objects"]:
			if "fuv_colour" in (o.get("tags", PackedStringArray()) as PackedStringArray):
				painted += 1
				check((o["fuv"] as PackedFloat32Array).size() == ECO.face_count(o) * 8, "%s: a fuv a face" % o["id"])
	check(painted > 0, "flames / pictures with their corners' colours (%d objects)" % painted)
	var ups := {}   # (a flame's vertices: how far up it, COLOR.g - 0 at its foot, 1 its tip: sunk by day)
	for m: ArrayMesh in ec["meshes"]:
		var arr := m.surface_get_arrays(0)
		for c: Color in (arr[Mesh.ARRAY_COLOR] as PackedColorArray):
			if roundi(c.r * 255.0) == 14:
				ups[snappedf(c.g, 0.1)] = true
	check(ups.size() >= 2, "a flame's colours run up it (%s)" % str(ups.keys()))


func test_blocks_are_the_building_shaders() -> void:
	var ec := CosmosTown._make("village", 7, "athens")
	var m: ArrayMesh = ec["meshes"][0]
	check(not m.has_meta("ec"), "the building shader's blocks (no ECurve channels)")
	var arr := m.surface_get_arrays(0)
	check(arr[Mesh.ARRAY_CUSTOM0] == null and arr[Mesh.ARRAY_TEX_UV2] == null, "no ECurve shader channels")
	check(m.get_surface_count() == 1, "one surface a block")


func test_looks_in_the_town_builder() -> void:
	var FL: GDScript = load("res://scripts/world/looks/farmland_look.gd")
	var FW: GDScript = load("res://scripts/world/looks/farm_warehouse_look.gd")
	var TS: GDScript = load("res://scripts/world/looks/temple_statue_look.gd")
	var HL: GDScript = load("res://scripts/world/looks/harbour_look.gd")
	for e: Array in [["farmhouse", FL.call("farmhouse", "athens", 3, 0.6)["arrays"]], ["market", FL.call("market", "minoa", 3, 0.6)["arrays"]],
			["warehouse", FW.call("warehouse", "sparta", 3, 0.6)["arrays"]], ["crane", HL.call("crane", "minoa")]]:
		var a: Array = e[1]
		check(a[Mesh.ARRAY_TEX_UV2] == null and (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > 0 and (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() % 6 == 0,
			"%s: meshed from its cages" % e[0])
	var st: Dictionary = TS.call("build", 1, {"empire": "athens"})
	check(int(st["tris"]) > 100, "the statue: %d triangles from its cages" % int(st["tris"]))
	var WL: GDScript = load("res://scripts/world/looks/warehouse_look.gd")
	var w: Dictionary = WL.call("build")
	check((w["shell"] as ArrayMesh).get_surface_count() > 0, "the depot's shell from the stations' recorder")


## The dungeons (dungeon_look.gd draws in the town's builder): their halls and torches from cages, every contract
## (walls - solids -, spots, rooms, the way in and out, the chest, the lights, a cave's boulders) there.
func test_dungeons_from_cages() -> void:
	var DL: GDScript = load("res://scripts/world/looks/dungeon_look.gd")
	for st in ["dungeon", "cave", "labyrinth"]:
		var ec: Dictionary = DL.call("make", st, 5)
		check(not (ec["solids"] as Array).is_empty() and not (ec["spots"] as Array).is_empty(), "%s: solids and spots" % st)
		for k in ["rooms", "lights"]:
			check(not (ec[k] as Array).is_empty(), "%s: %s" % [st, k])
		var arr := (ec["mesh"] as ArrayMesh).surface_get_arrays(0)
		check((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > 0 and _area([ec["mesh"]]) > 0.0, "%s: its halls meshed from cages" % st)
		check(_area([ec["flames"]]) > 0.0 or st != "dungeon", "%s: its torches' flames" % st)
