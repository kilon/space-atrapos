extends TestCase
## The gas giants (GasGiants, CosmosGas, CosmosGasBase, CosmosSkyWhale): no ground to land on - a ship dives
## into their air; the pressure crushes below the safe layer, more the deeper; floating bases hang in the safe
## layer as stations of their systems; pods of sky whales swim it; a save made in the air loads back there.

var _old_system := ""


func setup() -> void:
	_old_system = Galaxy.current_system
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)
	Cosmos.arrive_from = ""


func teardown() -> void:
	Galaxy.current_system = _old_system
	Cosmos.arrive_from = ""


func _cosmos(sid := "atrapos") -> Cosmos:
	Galaxy.current_system = sid
	var c: Cosmos = load(Cosmos.SCENE).instantiate()
	tree.root.add_child(c)
	var t0 := Time.get_ticks_msec()
	while not c.build_settled() and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
	return c


func _frames(n: int) -> void:
	for i in n:
		await tree.process_frame


## Frames until the camera's caught up and CosmosGas sees it in giant `pl`'s air (its look round is paced).
func _settle_in(c: Cosmos, pl: CosmosPlanet, n := 20) -> void:
	for i in n:
		c.gas._tick = 0.0
		await tree.process_frame
	var t0 := Time.get_ticks_msec()
	while c.gas.planet != pl and Time.get_ticks_msec() - t0 < 3000:
		c.gas._tick = 0.0
		await tree.process_frame


func _giant(c: Cosmos) -> CosmosPlanet:
	for p: CosmosPlanet in c.planets:
		if p.shape.kind == "gas":
			return p
	return null


func test_pressure_law() -> void:
	var R := 15000.0
	var safe := GasGiants.safe_depth(R)
	check_eq(GasGiants.crush_dps(R, -500.0), 0.0, "nothing over the cloud tops")
	check_eq(GasGiants.crush_dps(R, R * GasGiants.BASE_DEPTH), 0.0, "nothing at the floating bases' depth")
	check_eq(GasGiants.crush_dps(R, safe), 0.0, "nothing down to the safe depth")
	var last := 0.0
	for i in range(1, 40):
		var d := safe + i * R * 0.01
		var v := GasGiants.crush_dps(R, d)
		check(v > last, "more the deeper (%.0f m: %.2f a second)" % [d, v])
		last = v
	check_lt(GasGiants.crush_dps(R, safe + 1.0), 0.01, "smooth from nothing past the safe depth")
	check(GasGiants.crush_dps(R, safe + R * GasGiants.CRUSH_SCALE * 3.0) > 60.0, "crushing three scales down")
	check(GasGiants.state(R, -10.0) == "above" and GasGiants.state(R, safe * 0.5) == "safe" and GasGiants.state(R, safe * 1.05) == "strain"
		and GasGiants.state(R, GasGiants.depth_of_dps(R, GasGiants.CRITICAL_DPS) + 10.0) == "critical", "its states")
	# A stronger ship goes deeper.
	var r1 := GasGiants.rating(CosmosShip.MAX_HULL, CosmosShip.MAX_SHIELD)
	var r2 := GasGiants.rating(CosmosShip.MAX_HULL * 2.5, CosmosShip.MAX_SHIELD * 2.0)
	check(r2 > r1, "better hull and shields rate deeper (%.2f > %.2f)" % [r2, r1])
	check(GasGiants.crush_dps(R, safe * 1.1, r2) == 0.0 and GasGiants.crush_dps(R, safe * 1.1, r1) > 0.0, "... safe where the first ship strains")
	check(GasGiants.pressure(R, safe) > GasGiants.pressure(R, 0.0), "the pressure grows with the depth")


func test_bases_deterministic_and_stations() -> void:
	var recs: Array = Galaxy.system_planets(Galaxy.HOME)
	var a := GasGiants.bases_of("minoa", recs)
	var b := GasGiants.bases_of("minoa", recs)
	check(not a.is_empty(), "the home system's gas giant carries floating bases")
	check_eq(str(a), str(b), "the same every time")
	check(GasGiants.bases_of("", recs).is_empty(), "none in an ownerless system")
	var n := 0
	for sid in Galaxy.systems:
		for stid in Galaxy.systems[sid]["stations"]:
			var st: Dictionary = Galaxy.stations[stid]
			if st.get("floating", false):
				n += 1
				check(st["economy"] == "refinery", "%s: a refinery" % stid)
				check(not (st["stock"] as Dictionary).is_empty(), "%s: stocked" % stid)
				check(float(st["k"]) < GasGiants.SAFE, "%s: hangs in the safe layer" % stid)
	check(n > 3, "floating bases across the galaxy (%d)" % n)
	# Through a save: the same bases.
	var before := Galaxy.stations.keys().filter(func(k): return Galaxy.stations[k].get("floating", false))
	Galaxy.load_save_data(JSON.parse_string(JSON.stringify(Galaxy.get_save_data())))
	var after := Galaxy.stations.keys().filter(func(k): return Galaxy.stations[k].get("floating", false))
	check_eq(str(before), str(after), "the same floating bases after loading")


func test_whales_deterministic_in_safe_layer() -> void:
	var rec := {"id": "kronos", "type": "gas_giant", "template": "ringed_giant", "size": 1500.0, "seed": 4242}
	var pods := GasGiants.pods_of(rec)
	check(pods.size() >= 4, "pods of whales")
	check_eq(str(pods), str(GasGiants.pods_of(rec)), "the same pods every time")
	check(GasGiants.pods_of({"id": "x", "type": "rocky"}).is_empty(), "none on a rocky world")
	var R := GasGiants.radius_of(rec)
	for pod: Dictionary in pods:
		for i in int(pod["n"]):
			for t in [0.0, 1000.0, 54321.0]:
				var p := GasGiants.whale_at(R, pod, i, t)
				var k := 1.0 - p.length() / R
				check(k >= GasGiants.WHALE_DEPTH.x - 0.001 and k <= GasGiants.WHALE_DEPTH.y + 0.001, "in the safe layer (%.3f)" % k)
				check(k < GasGiants.SAFE, "never in the crushing depths")
			check(GasGiants.whale_at(R, pod, i, 10.0) == GasGiants.whale_at(R, pod, i, 10.0), "a pure function of time")
			var L := GasGiants.whale_length(pod, i)
			check(L >= 100.0 and L <= 400.0, "100 to 400 m long (%.0f)" % L)


func test_whale_mesh() -> void:
	for sp in GasGiants.SPECIES.size():
		var d := SkyWhaleLook.build(7 + sp, {"species": sp})
		var m := SkyWhaleLook.mesh_of(d["arrays"])
		check_eq(m.get_surface_count(), 1, "one surface (kind %d)" % sp)
		check(int(d["made"]["arms"]) >= 4, "tentacles (%d)" % int(d["made"]["arms"]))
		check(not (d["spheres"] as Array).is_empty(), "solid as balls along it")
		check_lt(float(d["made"]["tris"]), 60000.0, "a modest mesh (%d triangles)" % int(d["made"]["tris"]))


func test_in_the_giant() -> void:
	var c := await _cosmos()
	c.dry_run = true
	var pl := _giant(c)
	check(pl != null, "a gas giant at home")
	if pl == null:
		c.queue_free()
		return
	# Floating bases: stations of the system, in the giant's clouds.
	var bases := c.stations.filter(func(s): return s is CosmosGasBase)
	check(not bases.is_empty(), "its floating bases built")
	for s: CosmosGasBase in bases:
		var k := CosmosGas.depth_at(pl, s.global_position) / pl.radius
		check(absf(k - GasGiants.BASE_DEPTH) < 0.005, "hangs at its depth (%.3f)" % k)
		check(s.pads.size() >= 4, "landing pads (%d)" % s.pads.size())
		check(s.push_out(s.global_position + Vector3(0, 8, 0), 5.0) != Vector3.ZERO, "solid")
	# Into its air: no landing, the pressure.
	var ship: CosmosShip = c.ship
	var up := (ship.global_position - pl.global_position).normalized()
	if up.length() < 0.5:
		up = Vector3.UP
	ship.global_position = pl.global_position + up * (pl.radius * (1.0 - 0.06))
	ship.velocity = Vector3.ZERO
	await _frames(3)
	check(c.landing_check() != "", "no landing in a gas giant: %s" % c.landing_check())
	c.bump(ship)
	check(CosmosGas.depth_at(pl, ship.global_position) > pl.radius * 0.05, "no ground pushes it out")
	await _settle_in(c, pl)
	check(c.gas.planet == pl, "in its air")
	check_eq(c.gas.dps, 0.0, "no damage in the safe layer")
	# The whales near you come in.
	c.gas._whales_tick()
	var pod: Dictionary = c.gas.pods[0]
	var wp := GasGiants.whale_at(pl.radius, pod, 0, Galaxy.time)
	var side := wp.cross(Vector3.UP if absf(wp.normalized().y) < 0.9 else Vector3.RIGHT).normalized()
	ship.global_position = pl.to_global(wp + side * 1500.0)
	await _settle_in(c, pl)
	check(not c.gas.whales.is_empty(), "sky whales made near you")
	c.gas.settle_whales()
	await _frames(2)
	for w: CosmosSkyWhale in c.gas.whales:
		check(w.built, "its mesh in")
	# Deep: crushed, damage growing.
	ship.global_position = pl.global_position + up * (pl.radius * (1.0 - GasGiants.SAFE * 1.6))
	ship.hull = ship.max_hull
	ship.shield = ship.max_shield
	await _settle_in(c, pl, 10)
	check(c.gas.dps > 0.0 and c.gas.state != "safe", "crushed down here (%.1f a second, %s)" % [c.gas.dps, c.gas.state])
	check(ship.shield < ship.max_shield or ship.hull < ship.max_hull, "and it hurts")
	# A save made in the air: back there.
	ship.global_position = pl.global_position + up * (pl.radius * (1.0 - 0.07))
	ship.hull = ship.max_hull
	await _settle_in(c, pl, 5)
	var depth0 := CosmosGas.depth_at(pl, ship.global_position)
	var pid := str(pl.rec["id"])
	var st: Dictionary = JSON.parse_string(JSON.stringify(CosmosGame.snapshot(c)))
	check(st["cosmos3d"].has("gas_at"), "the save notes the giant's air")
	c.queue_free()
	await _frames(2)
	CosmosGame.begin_state(st)
	var c2 := await _cosmos()
	var pl2: CosmosPlanet = null
	for p: CosmosPlanet in c2.planets:
		if str(p.rec["id"]) == pid:
			pl2 = p
	check(pl2 != null, "the giant again")
	if pl2:
		var d2 := CosmosGas.depth_at(pl2, c2.ship.global_position)
		check(absf(d2 - depth0) < 50.0, "back as deep in its air (%.0f m, saved %.0f m)" % [d2, depth0])
	c2.queue_free()
	await _frames(2)
	CosmosGame.begin_state({})
