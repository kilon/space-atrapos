extends TestCase
## The stations, their ports, the ships' insides, the spaceports and the landing fields as ECurve quad cages
## (station_ec.gd - track D2; switched by the Engine meta "station_ec", off by default): each built both ways - the
## cages valid quads, every object neutral, the layers the ones declared (body, part:<module>#n, a room each
## "part:rooms#...", glass), and every contract the game reads (parts, pads, solids, joints; the rooms, walks, blocks,
## seats, doors, lifts) the same data as the old build's.

const SEC := preload("res://scripts/world/models/station_ec.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const EMPIRES := ["athens", "sparta", "minoa", "mycenae", "ionia", "cyclades", "pirates", ""]


func teardown() -> void:
	SEC.set_on(false)


## Every object of `ecm` valid, quads, neutral; its layers declared: [layers, objects, faces].
func _cage_ok(ecm: Dictionary, tag: String) -> Array:
	var objs := 0
	var faces := 0
	var bad: Array = []
	var ids := {}
	check(not ecm.is_empty(), "%s: its cage" % tag)
	for L: Dictionary in ecm.get("layers", []):
		if not SEC.layer_allowed(str(L["id"])):
			bad.append("layer %s undeclared" % L["id"])
		for o: Dictionary in L["objects"]:
			objs += 1
			faces += ECO.face_count(o)
			var err := ECO.validate(o)
			if err != "" and bad.size() < 4:
				bad.append("%s: %s" % [o["id"], err])
			if int(o.get("state", 0)) != ECO.NEUTRAL:
				bad.append("%s: not neutral" % o["id"])
			if ids.has(o["id"]):
				bad.append("%s: id twice" % o["id"])
			ids[o["id"]] = true
	check(bad.is_empty(), "%s: every object a valid neutral quad cage in a declared layer (%s)" % [tag, str(bad.slice(0, 4))])
	check(faces > 0, "%s: %d faces in %d objects" % [tag, faces, objs])
	return [(ecm.get("layers", []) as Array).size(), objs, faces]


## A value's plain data (Objects left out) as text: for "the same contract" checks.
static func _plain(v: Variant) -> String:
	if v is Object:
		return "<obj>"
	if v is Array:
		return "[" + ",".join((v as Array).map(func(x): return _plain(x))) + "]"
	if v is Dictionary:
		var ks: Array = (v as Dictionary).keys()
		ks.sort_custom(func(a, b): return str(a) < str(b))
		return "{" + ",".join(ks.map(func(k): return "%s:%s" % [k, _plain(v[k])])) + "}"
	return var_to_str(v)


func _station(emp: String, ec: bool) -> Node3D:
	SEC.set_on(ec)
	var st := CosmosStation.new()
	st.setup({"id": "ec-test-" + emp, "name": "Station", "empire": emp})
	tree.root.add_child(st)
	var t0 := Time.get_ticks_msec()
	while st.get_node_or_null("Body") == null and Time.get_ticks_msec() - t0 < patience(20000):
		await tree.process_frame
	return st


func _contract(st: CosmosStation) -> Dictionary:
	var parts: Array = []
	for p: CosmosStation.Part in st._parts:
		parts.append([p.kind, p.size, p.position, p.basis, p.look, p.tag, p.seg])
	return {"parts": _plain(parts), "pads": _plain(st.pads), "solids": _plain(st._solids), "joints": _plain(st.joints), "reach": st.reach,
		"bound": st._bound, "platforms": _plain(st.platforms)}


func test_every_station_a_valid_cage_and_the_same_contract() -> void:
	for emp: String in EMPIRES:
		var tag := emp if emp != "" else "plain"
		var old: CosmosStation = await _station(emp, false)
		var ec: CosmosStation = await _station(emp, true)
		check(old.get_node_or_null("Body") != null and ec.get_node_or_null("Body") != null, "%s: both baked" % tag)
		check(not old.has_meta("ec_model"), "%s: off - no cage" % tag)
		var n := _cage_ok(ec.get_meta("ec_model", {}), tag)
		var ids: Array = (ec.get_meta("ec_model", {}).get("layers", []) as Array).map(func(L): return str(L["id"]))
		check("body" in ids or emp == "minoa", "%s: a body layer (%s...)" % [tag, str(ids.slice(0, 4))])
		check(int(n[0]) > 5, "%s: its modules layers of their own (%d)" % [tag, n[0]])
		var a := _contract(old)
		var b := _contract(ec)
		for k in a:
			check(str(a[k]) == str(b[k]), "%s: %s the same" % [tag, k])
		for pd: Dictionary in ec.pads:   # (the decks' solids: a box cage's bounds are its size)
			var deck := pd["deck"] as MeshInstance3D
			check(not (deck.mesh is BoxMesh), "%s: pad %d's deck a cage" % [tag, int(pd["id"])])
		var ta: int = (old.get_node("Body").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		var tb: int = (ec.get_node("Body").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		check(tb > ta * 0.8 and tb < ta * 1.6, "%s: drawn %d triangles (old %d)" % [tag, tb, ta])
		var p := ec.to_global(Vector3(0, 0, 9000))
		check(ec.push_out(p, 5.0) == old.push_out(old.to_global(Vector3(0, 0, 9000)), 5.0), "%s: push_out the same" % tag)
		old.queue_free()
		ec.queue_free()
		await tree.process_frame


func test_small_meshes_are_cages() -> void:
	SEC.set_on(true)
	var s := Vector3(90.0, 2.0, 90.0)
	var m := CosmosStation._box(s)
	check(not (m is BoxMesh) and m.get_aabb().size.is_equal_approx(s), "a box cage, its bounds its size (%s)" % m.get_aabb().size)
	check(CosmosStation._box(s) == m, "one a size, kept")
	var c := CosmosStation._cyl(1.0, 2.0, 4.0, 12)
	check(not (c is CylinderMesh) and absf(c.get_aabb().size.y - 4.0) < 1e-4, "a cylinder cage")
	var g: Array = CosmosStation.gun_meshes()
	check(g.size() == 2 and (g[0] as Mesh).get_surface_count() == 1, "the turrets' meshes")
	SEC.set_on(false)
	check(CosmosStation._box(s) is BoxMesh, "off: a BoxMesh as before")
	check(not SEC.USE_EC and not SEC.on(), "off by default")


func _port(emp: String, ec: bool) -> HangarLook.Port:
	SEC.set_on(ec)
	var port := HangarLook.plan(emp, 80.0, 175.0)
	port.make([[-100.0, 90.0], [0.0, 90.0], [100.0, 90.0]], 7)
	return port


func test_ports_valid_cages_a_room_a_layer() -> void:
	for emp: String in ["athens", "minoa", "pirates", ""]:
		var tag := "port " + (emp if emp != "" else "plain")
		var old := _port(emp, false)
		var ec := _port(emp, true)
		_cage_ok(ec.get_meta("ec_model", {}), tag)
		var ids: Array = (ec.get_meta("ec_model", {}).get("layers", []) as Array).map(func(L): return str(L["id"]))
		check("body" in ids and "part:rooms#hall" in ids, "%s: the walls and the hall layers" % tag)
		check(ids.filter(func(i): return str(i).begins_with("part:rooms#")).size() == ec.rooms.size() + 1, "%s: a layer a room (%d rooms)" % [tag, ec.rooms.size()])
		for k in ["rooms", "terminals", "seats", "_walk", "_blocks", "_boxes", "_glass", "_lamps", "_spots"]:
			check(_plain(old.get(k)) == _plain(ec.get(k)), "%s: %s the same" % [tag, k])
		check(ec.mesh != null and ec.mesh.get_surface_count() == 1, "%s: its mesh" % tag)


func test_your_insides_a_room_a_layer() -> void:
	SEC.set_on(false)
	var old := ShipInteriorLook.build(0, {})
	SEC.set_on(true)
	var ec := ShipInteriorLook.build(0, {})
	check(not old.has("ecm"), "off: no cage")
	_cage_ok(ec.get("ecm", {}), "your insides")
	var ids: Array = (ec.get("ecm", {}).get("layers", []) as Array).map(func(L): return str(L["id"]))
	for r in ["body", "part:rooms#bridge", "part:rooms#quarters", "part:rooms#lounge", "part:rooms#hold", "part:rooms#engine", "part:rooms#lock"]:
		check(r in ids, "your insides: layer %s" % r)
	check(_plain(old["layout"]) == _plain(ec["layout"]), "the layout the same (decks, stair, lift, blocks)")
	for k in ["door", "plank", "leaf"]:
		check(old[k].get_aabb().is_equal_approx(ec[k].get_aabb()) or old[k].get_aabb().grow(0.02).encloses(ec[k].get_aabb()), "the %s's mesh the same size" % k)
	var split := ShipInteriorLook.build(0, {"split": true})
	check(split.has("pieces") and not split.has("ecm"), "split (Morpheas's pieces): the old Mesher, cut by triangle")


func test_trader_insides_a_room_a_layer() -> void:
	for emp: String in ["athens", "minoa", ""]:
		var dz: Dictionary = EmpireHulls.design(emp, true, 0, EmpireHulls.BIG)
		var lay: Dictionary = dz["lay"]
		var door: Dictionary = lay["door"]
		var args := [dz["shell"], Transform3D.IDENTITY, dz["box"], float(door["sill"]), float(door["z"]), float(door["hw"]), float(door["h"]), lay.get("hatch", {}), lay.get("ports", []), lay.get("canopy", {})]
		SEC.set_on(false)
		var old := TraderInteriorLook.make(args, {}, false)
		SEC.set_on(true)
		var ec := TraderInteriorLook.make(args, {}, false)
		var tag := "trader " + (emp if emp != "" else "plain")
		check(not old.is_empty() and not ec.is_empty(), "%s: rooms" % tag)
		if ec.is_empty():
			continue
		var ecm: Dictionary = (ec["mesh"] as Mesh).get_meta("ec_model", {})
		_cage_ok(ecm, tag)
		var ids: Array = (ecm.get("layers", []) as Array).map(func(L): return str(L["id"]))
		check(ids.filter(func(i): return str(i).begins_with("part:rooms#")).size() >= (ec["rooms"] as Array).size(), "%s: a layer a room (%s)" % [tag, str(ids)])
		for k in old:
			if k in ["mesh", "leaf"]:
				continue
			check(_plain(old[k]) == _plain(ec[k]), "%s: %s the same" % [tag, k])


func test_spaceport_and_field() -> void:
	var L: GDScript = load("res://scripts/world/looks/spaceport_look.gd")
	for emp: String in ["athens", "minoa"]:
		SEC.set_on(false)
		var old: Dictionary = L.build(0, {"site": {"kind": "city", "empire": emp}})
		SEC.set_on(true)
		var ec: Dictionary = L.build(0, {"site": {"kind": "city", "empire": emp}})
		_cage_ok(ec["ecm"], "spaceport " + emp)
		for k in ["solids", "doors", "posts", "floods", "inner"]:
			check(_plain(old[k]) == _plain(ec[k]), "spaceport %s: %s the same" % [emp, k])
		var site := {"kind": "city", "seed": 3, "r": 175.0, "empire": emp, "name": "Test"}
		SEC.set_on(false)
		var fo := LandingFieldLook.make(site)
		SEC.set_on(true)
		var fe := LandingFieldLook.make(site)
		_cage_ok(fe["ecm"], "field " + emp)
		check(_plain(fo["solids"]) == _plain(fe["solids"]), "field %s: solids the same" % emp)
		var ids: Array = (fe["ecm"]["layers"] as Array).map(func(L2): return str(L2["id"]))
		check(ids.any(func(i): return str(i).begins_with("part:pads#")), "field %s: its pads layers (%s)" % [emp, str(ids.slice(0, 5))])
