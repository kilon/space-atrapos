extends TestCase
## The towns and their buildings as ECurve quad cages (town_ec.gd - track D3; switched by CosmosTown.use_ec, the Engine
## meta "town_ec"): every empire's town recorded as quads only - each object valid and neutral, a layer a building
## (the layers declared: town_ec.LAYERS), its materials the building slots; every contract the game reads (solids -
## collision, floors and roof heights -, doors, spots, homes, lamps, streets, places, canals) as the old build gives
## them; the meshes the same surface (area, bounds); the lamps' corner colours kept (flames sunk by day); the looks
## drawn in the town's builder (the farmhouse, the market, the farm warehouse, the statue, the harbour, the depot).

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const TE := preload("res://scripts/world/life/town_ec.gd")
const EMPIRES := ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades"]


func teardown() -> void:
	Engine.set_meta("town_ec", false)
	Engine.set_meta("town_ec_shader", "building")


## Both builds of a town: [old, ec].
func _both(kind: String, seed: int, emp: String) -> Array:
	Engine.set_meta("town_ec", false)
	var old := CosmosTown._make(kind, seed, emp)
	Engine.set_meta("town_ec", true)
	var ec := CosmosTown._make(kind, seed, emp)
	Engine.set_meta("town_ec", false)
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
			check(str(_plain(old[k])) == str(_plain(ec[k])), "%s: %s as the old build's" % [emp, k])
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
		check(str(_plain(both[0][k])) == str(_plain(ec[k])), "the city's %s as the old build's" % k)
	# (the same surface: every face's area kept - triangles made quads, fans grid caps)
	var a0 := _area(both[0]["meshes"])
	var a1 := _area(ec["meshes"])
	check(absf(a1 - a0) / a0 < 0.002, "the city's surface %.0f m2 vs %.0f m2" % [a1, a0])
	var st: Dictionary = ec["ec_stats"]
	check(int(st["errors"]) == 0, "every object meshed")
	check(float(st["tris"]) / float(st["old_tris"]) < 1.2, "triangles drawn %d vs %d" % [st["tris"], st["old_tris"]])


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


func test_ec_shader_meshes_and_switch() -> void:
	Engine.set_meta("town_ec", true)
	Engine.set_meta("town_ec_shader", "ec")
	var ec := CosmosTown._make("village", 7, "athens")
	var m: ArrayMesh = ec["meshes"][0]
	check(m.has_meta("ec"), "the ECurve shader's blocks marked")
	var arr := m.surface_get_arrays(0)
	check(arr[Mesh.ARRAY_CUSTOM0] != null and arr[Mesh.ARRAY_TEX_UV2] != null, "with the material numbers and the faces' UV2")
	Engine.set_meta("town_ec", false)
	check(not CosmosTown.use_ec(), "off by default")
	check((CosmosTown._make("village", 7, "athens")["ecm"] as Dictionary).is_empty(), "off: no cages")


func test_looks_in_the_town_builder() -> void:
	Engine.set_meta("town_ec", true)
	var FL: GDScript = load("res://scripts/world/looks/farmland_look.gd")
	var FW: GDScript = load("res://scripts/world/looks/farm_warehouse_look.gd")
	var TS: GDScript = load("res://scripts/world/looks/temple_statue_look.gd")
	var HL: GDScript = load("res://scripts/world/looks/harbour_look.gd")
	for e: Array in [["farmhouse", FL.call("farmhouse", "athens", 3, 0.6)["arrays"]], ["market", FL.call("market", "minoa", 3, 0.6)["arrays"]],
			["warehouse", FW.call("warehouse", "sparta", 3, 0.6)["arrays"]], ["crane", HL.call("crane", "minoa")]]:
		var a: Array = e[1]
		check(a[Mesh.ARRAY_TEX_UV2] == null and (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() % 6 == 0 and \
			(a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() == (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 6 * 4,
			"%s: meshed from its cages (a face 4 vertices, 6 indices)" % e[0])
	var st: Dictionary = TS.call("build", 1, {"empire": "athens"})
	check(int(st["tris"]) > 100, "the statue: %d triangles from its cages" % int(st["tris"]))
	var r := TE.of_arrays(_farm_arrays(FL), [], {"threads": false,
		"layer_of": func(_p): return "body", "object_of": func(_p): return "body/farmhouse"})
	_cage_ok(r["ecm"], "farmhouse")
	var WL: GDScript = load("res://scripts/world/looks/warehouse_look.gd")
	var w: Dictionary = WL.call("build")
	check(w.get("ec", false) == true and (w["shell"] as ArrayMesh).get_surface_count() > 0, "the depot's shell from the ships' recorder")
	Engine.set_meta("town_ec", false)
	WL.call("build")   # (its cache made the old way again)


## A farmhouse's own builder faces (before any meshing).
func _farm_arrays(FL: GDScript) -> Array:
	Engine.set_meta("town_ec", false)
	var a: Array = FL.call("farmhouse", "ionia", 2, 0.6)["arrays"]
	Engine.set_meta("town_ec", true)
	return a


## The dungeons (dungeon_look.gd draws in the town's builder - track D2's handover): their halls and torches from
## cages, every contract as before (walls - solids -, spots, rooms, the way in and out, the chest, the lights, a cave's
## boulders), the same surface.
func test_dungeons_from_cages() -> void:
	var DL: GDScript = load("res://scripts/world/looks/dungeon_look.gd")
	for st in ["dungeon", "cave", "labyrinth"]:
		Engine.set_meta("town_ec", false)
		var old: Dictionary = DL.call("make", st, 5)
		Engine.set_meta("town_ec", true)
		var ec: Dictionary = DL.call("make", st, 5)
		Engine.set_meta("town_ec", false)
		for k in ["solids", "grid", "spots", "rooms", "start", "exit", "chest", "lights", "rocks", "chests", "throne"]:
			check(str(_plain(old.get(k))) == str(_plain(ec.get(k))), "%s: %s as the old build's" % [st, k])
		var a0 := _area([old["mesh"]])
		var a1 := _area([ec["mesh"]])
		check(a0 > 0.0 and absf(a1 - a0) / a0 < 0.002, "%s: its halls' surface %.0f m2 vs %.0f m2" % [st, a1, a0])
		var arr := (ec["mesh"] as ArrayMesh).surface_get_arrays(0)
		check((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 6 == (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() * 4,
			"%s: meshed from its cages (a face 4 vertices, 6 indices)" % st)
		check(_area([ec["flames"]]) > 0.0 == (_area([old["flames"]]) > 0.0), "%s: its torches' flames" % st)
