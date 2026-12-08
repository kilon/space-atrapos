extends TestCase
## The other ships fly designs of the one catalogue (ShipDesigns - the ships you can buy too): traders their
## economy record's class, patrols and invaders their empire's warships, raiders the pirates' - each carrying its
## design (meta "design_id"), its hull exactly ShipDesigns.hull_of's (the one you'd fly of that design), its hull,
## shields and speed that design's (Shipyard.stats) scaled into 3D as yours are.

const EMPIRES := ["athens", "sparta", "minoa", "mycenae", "ionia", "cyclades", ""]

var _old_system := ""


func setup() -> void:
	_old_system = Galaxy.current_system
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)
	Cosmos.arrive_from = ""


func teardown() -> void:
	Galaxy.current_system = _old_system
	EmpireHulls.finish()


func _ship(k: String, seed: int, emp: String, design := "") -> CosmosNpcShip:
	var s := CosmosNpcShip.new()
	tree.root.add_child(s)
	s.setup(k, null, seed, emp, "", design)
	return s


## Its hull as hull_of has it: the kind, the size, the very meshes (shared with anyone of that design - you too).
func _check_hull(s: CosmosNpcShip, tag: String) -> void:
	var id := s.design_id()
	if not check(ShipDesigns.types().has(id), "%s: flies a design (%s)" % [tag, id]):
		return
	var h := ShipDesigns.hull_of(id)
	check_eq(s.hull_kind, str(h["kind"]), "%s (%s): its hull's kind" % [tag, id])
	check(is_equal_approx(s.reach, float(h["reach"])), "%s (%s): its size (%.1f, %.1f)" % [tag, id, s.reach, float(h["reach"])])
	var rig := ShipRig.of(s)
	if h["minoan"]:
		check(not rig.is_empty() and rig["full"] == MinoanShip.meshes()["full"], "%s (%s): MinoanShip's own hull" % [tag, id])
		return
	var kind := str(h["kind"])
	var big: bool = CosmosHull.DESIGN.get(kind, kind) in EmpireHulls.BIG_KINDS
	var e := EmpireHulls._meshes(EmpireHulls._emp(str(h["emp"])), big, int(h["variant"]), float(h["reach"]))
	check(not rig.is_empty() and rig["full"] == e["full"], "%s (%s): the design's own hull (%s, variant %d)" % [tag, id, h["emp"], h["variant"]])


## Its numbers: the design's, scaled as yours (CosmosShip.apply_upgrades), theirs a share of that.
func _check_stats(s: CosmosNpcShip, tag: String) -> void:
	var st := Shipyard.stats(s.design_id())
	var hull := roundf(float(st["hull"]) * CosmosShip.MAX_HULL / CosmosNpcShip.SIM_REF.x * CosmosNpcShip.NPC_HULL_K)
	var spd := roundf(float(st["speed"]) * CosmosShip.MAX_SPEED / CosmosNpcShip.SIM_REF.z)
	check(is_equal_approx(s.max_hull, hull) and s.hull == s.max_hull, "%s: its design's hull (%.0f, %.0f)" % [tag, s.max_hull, hull])
	check(is_equal_approx(s.speed_max, spd), "%s: its design's speed (%.0f, %.0f)" % [tag, s.speed_max, spd])
	check(s.max_shield > 0.0 and s.shield == s.max_shield, "%s: its shields up (%.0f)" % [tag, s.max_shield])


func test_patrols_fly_their_empires_warships() -> void:
	for emp in EMPIRES:
		for seed in [1, 2, 3, 4]:
			var s := _ship("patrol", seed, emp)
			var tag := "%s patrol %d" % [emp if emp != "" else "independent", seed]
			_check_hull(s, tag)
			_check_stats(s, tag)
			var t: Dictionary = ShipDesigns.types().get(s.design_id(), {})
			check(str(t.get("class", "")) in ["fighter", "interceptor", "gunship", "frigate"], "%s: a warship (%s)" % [tag, t.get("class", "?")])
			var o := ShipDesigns.owner_of(s.design_id())
			check(o == (emp if emp != "" else "independent") or o == "independent", "%s: its empire's own, or an independent's (%s)" % [tag, o])
			s.free()


func test_pirates_fly_pirate_designs() -> void:
	var seen := {}
	for seed in 12:
		var s := _ship("pirate", seed, "pirates")
		var tag := "raider %d" % seed
		_check_hull(s, tag)
		_check_stats(s, tag)
		check_eq(ShipDesigns.owner_of(s.design_id()), "pirates", "%s: a pirate design" % tag)
		check(not ShipDesigns.types()[s.design_id()].get("capital", false), "%s: no capital ship" % tag)
		seen[s.design_id()] = true
		s.free()
	check(seen.size() >= 3, "raiders of several designs (%d)" % seen.size())


## The same seed, the same ship; and about as tough as the raiders always were.
func test_raiders_kept_in_balance() -> void:
	var a := _ship("pirate", 7, "pirates")
	var b := _ship("pirate", 7, "pirates")
	check_eq(a.design_id(), b.design_id(), "the same seed: the same design")
	a.free()
	b.free()
	var total := 0.0
	var n := 0
	for seed in 40:
		var s := _ship("pirate", seed, "pirates")
		total += s.max_hull + s.max_shield
		n += 1
		s.free()
	var avg := total / n
	check(avg > 100.0 and avg < 260.0, "a raider's hull and shields together near the old 140 (%.0f on average)" % avg)


func test_invaders_and_escorts_fly_warships() -> void:
	var s := _ship("invader", 5, "sparta")
	_check_hull(s, "sparta invader")
	check(str(ShipDesigns.types()[s.design_id()]["class"]) in ["fighter", "interceptor", "gunship", "frigate"], "a warship")
	s.free()


func test_a_given_design_is_flown() -> void:
	for id in ["traced_athens_parthenon", "traced_sparta_phalanx", "traced_ionia_lyra", "traced_pirate_corsair"]:
		if not ShipDesigns.types().has(id):
			continue
		var s := _ship("trader", 3, ShipDesigns.owner_of(id), id)
		check_eq(s.design_id(), id, "%s: flown as given" % id)
		_check_hull(s, id)
		_check_stats(s, id)
		s.free()


func test_minoans_fly_the_atrapos_too() -> void:
	if not ShipDesigns.types().has(CosmosNpcShip.ATRAPOS) or not ShipDesigns.hull_of(CosmosNpcShip.ATRAPOS)["minoan"]:
		return   # (not in the catalogue as MinoanShip's hull yet)
	var t0 := Time.get_ticks_msec()
	while not CosmosHull.ready_design(CosmosNpcShip.ATRAPOS) and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
	var s := _ship("patrol", 1, "minoa", CosmosNpcShip.ATRAPOS)
	_check_hull(s, "minoan Atrapos")
	check((s.get_node("Hull") as Node3D).get_child_count() >= 2 and not EmpireHulls.engines_of(s).is_empty(), "its body, windows and engines")
	check(s.make_interior() == null or not s.make_interior().ok, "no rooms fitted in another's Atrapos")
	s._gear_step(1.0, 1.0, 5.0)   # (landed: its legs out - posed as yours)
	s.free()
	var picks := 0
	for seed in 60:
		var r := RandomNumberGenerator.new()
		r.seed = seed
		if CosmosNpcShip.design_for("patrol", "minoa", r) == CosmosNpcShip.ATRAPOS:
			picks += 1
	check(picks > 5 and picks < 40, "Minoan patrols fly the Atrapos now and then (%d of 60)" % picks)


## A town field's pads: a round's ship a design too - a courier on a big pad (short enough for it), an interceptor on a small.
func test_field_ships_fly_designs() -> void:
	var LF: GDScript = load("res://scripts/world/life/cosmos_landing_field.gd")
	for emp in ["athens", "minoa", "mycenae"]:
		for big in [true, false]:
			var p := {"big": big, "size": Vector2(48.0 if big else 24.0, 27.0)}
			for c in 6:
				var sl: Dictionary = LF.call("slot", "k%s%d" % [emp, int(big)], p, c, emp)
				if not check(sl.has("design"), "%s: a round's ship a design" % emp):
					continue
				var h := ShipDesigns.hull_of(str(sl["design"]))
				check_eq(str(sl["hull"]), str(h["kind"]), "%s: its hull kind hull_of's" % sl["design"])
				check(float(h["reach"]) * 2.0 <= float(p["size"].x) + 3.0, "%s: fits its pad (%.0f m on %.0f)" % [sl["design"], float(h["reach"]) * 2.0, float(p["size"].x)])


## The economy's traders flown in the system: each its record's class.
func test_traders_fly_their_records_class() -> void:
	Galaxy.current_system = "atrapos"
	var c: Cosmos = load(Cosmos.SCENE).instantiate()
	tree.root.add_child(c)
	var t0 := Time.get_ticks_msec()
	while not c.build_settled() and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
	if Galaxy.traders.values().filter(func(r): return str(r.get("system", "")) == "atrapos").is_empty():
		for sid in Galaxy.system("atrapos").get("stations", []):
			Galaxy.spawn_trader(str(sid))
	var flown: Array = []
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < patience(30000):
		c._sync_traders()
		flown = c.npc_ships.filter(func(x): return is_instance_valid(x) and x.rec_id != "")
		if flown.size() >= 2:
			break
		await tree.process_frame
	check(not flown.is_empty(), "traders flown here")
	for x: CosmosNpcShip in flown:
		var r: Dictionary = Galaxy.traders.get(x.rec_id, {})
		check_eq(x.design_id(), str(r.get("type", "")), "the %s: its record's class" % r.get("name", "?"))
		_check_hull(x, "the %s" % r.get("name", "?"))
	c.queue_free()
	await tree.process_frame


## Every design a trader may fly (the civil ones - the economy's traders, miners, explorers; they dock on pads and
## take you aboard): its hull at its own size has a doorway and rooms fitted inside with a boarding bay at it.
func test_every_traders_design_is_boardable() -> void:
	var seen := {}
	for id in ShipDesigns.ids():
		var t: Dictionary = ShipDesigns.types()[id]
		if str(t.get("role", "")) == "":
			continue
		var h := ShipDesigns.hull_of(id)
		if h["minoan"]:
			continue
		var kind := str(h["kind"])
		var big: bool = CosmosHull.DESIGN.get(kind, kind) in EmpireHulls.BIG_KINDS
		var emp := EmpireHulls._emp(str(h["emp"]))
		var key := EmpireHulls._key(emp, big, int(h["variant"]), float(h["reach"]))
		if seen.has(key):
			continue
		seen[key] = true
		var dz := EmpireHulls.design(emp, big, int(h["variant"]), float(h["reach"]))
		var door: Dictionary = dz["lay"].get("door", {})
		if not check(not door.is_empty(), "%s: a doorway in its stern" % id):
			continue
		var out := TraderInteriorLook.make([dz["shell"], Transform3D.IDENTITY, dz["box"], float(door["sill"]), float(door["z"]), float(door["hw"]), float(door["h"])])
		if check(not out.is_empty(), "%s (%s %.0f m): rooms fitted inside it" % [id, kind, float(h["reach"]) * 2.0]):
			var rooms: Array = out["rooms"]
			check(str(rooms[-1][0]) in ["Boarding bay", "Cabin"] and out.has("pilot"), "%s: its boarding bay at the door, a pilot's seat (%s)" % [id, rooms.map(func(r): return r[0])])
	check(seen.size() >= 10, "the traders' hulls (%d)" % seen.size())
