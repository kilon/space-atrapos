extends TestCase
## The sea (the 3D game): harbours on sea worlds' shores (SeaPorts), the sea routes between
## them (SeaRoutes), the ships on them a function of the galaxy's clock (SeaTraffic), the goods
## they carry between the towns' stocks, and passage aboard (CosmosSea): bought from a
## harbourmaster, up the gangway only while she's moored, done at the right harbour, a save made
## aboard loaded back aboard.

const SID := "atrapos"
const WORLD := "Amnissos"      # (the home system's sea world: harbours and routes)

static var _sea := {}           # {shape, towns, ports, routes, lines} (worked out once)
var _old_system := ""


func setup() -> void:
	_old_system = Galaxy.current_system
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)
	Cosmos.arrive_from = ""
	tree.paused = false


## (The harbourmaster's words - Cosmos.converse - pause the game till they're read: a cosmos freed with them open
## left the tree paused, and the next test's worlds never built - its waits all ran out, 30 s each.)
func teardown() -> void:
	tree.paused = false
	Galaxy.current_system = _old_system
	Cosmos.arrive_from = ""
	CosmosGame.extra.erase("sea")
	CosmosGame.extra.erase("sea_ticket")


func _rec(sid: String, pname: String) -> Dictionary:
	for r in Cosmos.planet_records(sid):
		if str(r.get("name", "")) == pname:
			return r
	return {}


func _world() -> Dictionary:
	if _sea.is_empty():
		var rec := _rec(SID, WORLD)
		var sh := PlanetShape.of(rec, false)
		var towns := CosmosTown.sites(sh, rec, Galaxy.owner_of(SID))
		var ports := SeaPorts.sites(sh, towns)
		var routes := SeaRoutes.network(sh, ports)
		_sea = {"rec": rec, "shape": sh, "towns": towns, "ports": ports, "routes": routes, "lines": SeaTraffic.lines(sh, ports, routes)}
	return _sea


func _frames(n: int) -> void:
	for i in n:
		await tree.process_frame


func test_ports_only_on_shores_with_deep_water() -> void:
	var W := _world()
	var sh: PlanetShape = W["shape"]
	var ports: Array = W["ports"]
	check(ports.size() >= 2, "%s has harbours (%d)" % [WORLD, ports.size()])
	check_eq(str(SeaPorts.sites(sh, W["towns"])), str(ports), "the same harbours every time (nothing thrown)")
	var R := sh.radius
	for p: Dictionary in ports:
		var pl := SeaPorts.plan(p)
		check(str(p["kind"]) in ["harbour", "jetty"], "%s: a harbour or a jetty" % p["name"])
		for b: Dictionary in pl["berths"]:
			var at := SeaPorts.to_world(p, R, Vector3(float(b["edge"]) + float(b["side"]) * 4.0, 0, float(b["z"]))).normalized()
			check(SeaRoutes.is_water(sh, at, SeaPorts.BERTH_DEPTH * 0.6), "%s: water deep enough at its berth (%.1f m)" % [p["name"], sh.raw_height(at)])
		var mouth := SeaPorts.to_world(p, R, pl["mouth"]).normalized()
		check(SeaRoutes.is_water(sh, mouth, SeaPorts.FAIR_DEPTH * 0.6), "%s: open water at its mouth" % p["name"])
		var yard := SeaPorts.to_world(p, R, Vector3(0, 0, SeaPorts.YARD_Z)).normalized()
		check(sh.raw_height(yard) > -SeaPorts.BERTH_DEPTH, "%s: its yard on the land, not out at sea (%.1f m)" % [p["name"], sh.raw_height(yard)])
	for i in ports.size():
		for j in range(i + 1, ports.size()):
			var a: Vector3 = ports[i]["dir"]
			check(a.angle_to(ports[j]["dir"]) * R > SeaPorts.APART * 0.9, "two harbours apart")
	# No sea, no harbours.
	for sid in Galaxy.systems.keys().slice(0, 6):
		for rec in Cosmos.planet_records(sid):
			var s2 := PlanetShape.of(rec, false)
			if s2.kind == "rocky" and s2.sea != 1:
				var towns := CosmosTown.sites(s2, rec, Galaxy.owner_of(sid))
				check(SeaPorts.sites(s2, towns).is_empty(), "%s (no sea): no harbour" % rec.get("name", "?"))


func test_routes_stay_on_water() -> void:
	var W := _world()
	var sh: PlanetShape = W["shape"]
	var routes: Array = W["routes"]
	check(routes.size() >= 1, "the harbours are joined by sea (%d routes)" % routes.size())
	for r: Dictionary in routes:
		var worst := -INF
		for d: Vector3 in r["pts"]:
			worst = maxf(worst, sh.raw_height(d))
		check_lt(worst, -1.0, "route %d-%d: all on water (shallowest %.1f m)" % [r["a"], r["b"], worst])
	for ln: Dictionary in W["lines"]:
		for tr: Dictionary in ln["tracks"]:
			var worst := -INF
			for d: Vector3 in tr["pts"]:
				worst = maxf(worst, sh.raw_height(d))
			check_lt(worst, 0.0, "%s's track in and out of harbour on water (%.1f m)" % [ln["name"], worst])
	# Two harbours no sea joins: no route.
	var lake := SeaRoutes.network(sh, [])
	check(lake.is_empty(), "no harbours, no routes")


func test_ships_place_is_a_function_of_time() -> void:
	var W := _world()
	var R: float = (W["shape"] as PlanetShape).radius
	for ln: Dictionary in W["lines"]:
		var cyc := float(ln["cycle"])
		var t0 := 123456.0
		var a := SeaTraffic.state(ln, t0)
		var b := SeaTraffic.state(ln, t0)
		var c := SeaTraffic.state(ln, t0 + cyc)
		check_eq(str(a), str(b), "%s: the same clock, the same place" % ln["name"])
		check_lt((a["dir"] as Vector3).distance_to(c["dir"]) * R, 0.5, "%s: a round later, back where it was" % ln["name"])
		var prev := {}
		var worst := 0.0
		var t := t0
		var moored := 0
		while t < t0 + cyc:
			var st := SeaTraffic.state(ln, t)
			if st["moored"]:
				moored += 1
			if not prev.is_empty():
				worst = maxf(worst, (st["dir"] as Vector3).distance_to(prev["dir"]) * R)
			prev = st
			t += 1.0
		check_lt(worst, float(ln["cruise"]) * 1.5 + 0.5, "%s: never jumps (%.2f m in 1 s at most)" % [ln["name"], worst])
		check(moored > 0 and moored < int(cyc), "%s: moored for some of its round, sailing the rest" % ln["name"])
		var ev := SeaTraffic.events(ln, t0, t0 + cyc)
		check_eq(ev.size(), 4, "%s: a round is two departures and two arrivals" % ln["name"])
		var dep := SeaTraffic.next_sailing(ln, int(ln["a"]), t0)
		check(dep >= t0 and dep <= t0 + cyc, "%s: sails from %d within a round" % [ln["name"], ln["a"]])
		check(SeaTraffic.fare(ln) > 0, "a fare")


func test_goods_conserve_the_stocks() -> void:
	var W := _world()
	var ports: Array = W["ports"]
	var towns: Array = W["towns"]
	var goods := ["grain", "wine", "oil", "ore", "cloth"]
	var stock: Array = []
	var makes: Array = []
	for i in towns.size():
		var s := {}
		for k in goods.size():
			s[goods[k]] = float((i * 7 + k * 13) % 40) + 2.0
		stock.append(s)
		makes.append([goods[i % goods.size()], goods[(i + 2) % goods.size()]])
	var cw := {"stock": stock, "makes": makes}
	var cargo := {}
	var total := func() -> float:
		var n := 0.0
		for s: Dictionary in stock:
			for g in s:
				n += float(s[g])
		for id in cargo:
			for g in cargo[id]:
				n += float(cargo[id][g])
		return n
	var before: float = total.call()
	var t := 5000.0
	var moved := false
	for step in 60:
		for ln: Dictionary in W["lines"]:
			CosmosSea.trade(ln, ports, cw, cargo, t, t + 200.0)
		t += 200.0
		if not cargo.is_empty():
			moved = true
		check_lt(absf(float(total.call()) - before), 0.001, "nothing made or lost by the ships (step %d)" % step)
		for s: Dictionary in stock:
			for g in s:
				check(float(s[g]) >= 0.0, "no stock below nothing")
	check(moved, "the ships carried goods")


func _cosmos() -> Cosmos:
	Galaxy.current_system = SID
	var c: Cosmos = load(Cosmos.SCENE).instantiate()
	tree.root.add_child(c)
	var t0 := Time.get_ticks_msec()
	while not c.build_settled() and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
	return c


func _planet(c: Cosmos) -> CosmosPlanet:
	for p: CosmosPlanet in c.planets:
		if str(p.rec.get("name", "")) == WORLD:
			return p
	return null


## A cosmos set down on the quay of a merchantman's first harbour (the game's own harbours and lines: its
## rivers known, those by them dropped - SeaPorts.dry), Galaxy.time halfway through its stay there (or its crossing).
func _at_quay(mode := "port") -> Array:
	var c := await _cosmos()
	var pl := _planet(c)
	var sea := CosmosSea.of(c)
	var t0 := Time.get_ticks_msec()
	var ports: Array = []
	while Time.get_ticks_msec() - t0 < patience(60000):
		ports = CosmosSea.ports_of(pl)
		if pl.water_ready and ports.size() > 0:
			break
		await tree.process_frame
	var quay := SeaPorts.to_world(ports[0], pl.radius, Vector3(0, 0.2, SeaPorts.FRONT_Z - 6.0))
	c.call("_set_down_on_world", WORLD, [quay.x, quay.y, quay.z])
	var ln := {}
	while Time.get_ticks_msec() - t0 < patience(90000) and ln.is_empty():
		await tree.process_frame
		var w := sea.world(pl)
		if not w.is_empty() and w["ready"]:
			for l: Dictionary in w["lines"]:
				if str(l["kind"]) == "merchant" and ln.is_empty():
					ln = l
	if ln.is_empty():
		return [c, pl, sea, ln, null]
	# (The clock set before the system's built: a jump in it moves the worlds under you. Its harbours and lines
	# kept from the first build - SeaPorts' and CosmosSea's caches.)
	var stay := float(ln["stay"])
	var cyc := float(ln["cycle"])
	c.queue_free()
	await _frames(3)
	Galaxy.time = cyc * 40.0 - float(ln["phase"]) + (stay * 0.5 if mode == "port" else stay + float(ln["trip"][0]) * 0.5)
	c = await _cosmos()
	pl = _planet(c)
	sea = CosmosSea.of(c)
	while Time.get_ticks_msec() - t0 < patience(120000) and not pl.water_ready:
		await tree.process_frame
	var at: Vector3 = SeaPorts.to_world(ports[int(ln["a"])], pl.radius, Vector3(0, 0.2, SeaPorts.FRONT_Z - 6.0))
	if mode != "port":
		at = (SeaTraffic.state(ln, Galaxy.time)["dir"] as Vector3) * (pl.radius + 2.0)
	c.call("_set_down_on_world", WORLD, [at.x, at.y, at.z])
	var ship: SeaShip = null
	while Time.get_ticks_msec() - t0 < patience(150000):
		await tree.process_frame
		ship = (sea.world(pl)["ships"] as Dictionary).get(str(ln["id"]))
		if ship != null and (mode != "port" or ship.gang_down()):
			break
	return [c, pl, sea, ln, ship]


func test_passage_fare_boarding_and_arrival() -> void:
	var got := await _at_quay("port")
	var c: Cosmos = got[0]
	var pl: CosmosPlanet = got[1]
	var sea: CosmosSea = got[2]
	var ln: Dictionary = got[3]
	var ship: SeaShip = got[4]
	check(ship != null, "the merchantman is there by its pier")
	if ship == null:
		c.queue_free()
		await _frames(2)
		return
	check(ship.moored() and ship.gang_down(), "moored, its gangway down")
	var hb: Array = sea.world(pl)["harbours"]
	check(hb[int(ln["a"])] != null, "its harbour built near you")
	# The harbourmaster's timetable, and passage bought.
	var tt := sea.timetable(pl, int(ln["a"]), Galaxy.time)
	check(tt.any(func(e): return str(e[0]["id"]) == str(ln["id"]) and e[1]), "the harbourmaster's timetable: she's in now")
	var fare := SeaTraffic.fare(ln)
	CosmosGame.data.credits = fare - 1
	sea._buy(pl, ln, int(ln["a"]), int(ln["b"]), fare, "test")
	check(sea.ticket.is_empty(), "no passage without the fare")
	CosmosGame.data.credits = fare + 50
	sea._buy(pl, ln, int(ln["a"]), int(ln["b"]), fare, "test")
	check_eq(CosmosGame.data.credits, 50, "the fare taken")
	check_eq(int(sea.ticket.get("to", -1)), int(ln["b"]), "passage to the other harbour")
	check(CosmosGame.extra.has("sea_ticket"), "kept with your save")
	# Up the gangway: walked onto its foot, moving up it.
	var w := c.walker
	await _frames(2)
	w.global_position = ship.to_global(ship.gang_end) + ship.global_basis.y * 0.1
	w.velocity = -ship.global_basis.x * ship.gang_side * 1.5
	sea._walker(0.016)
	check(w.deck == ship, "up the gangway of the ship you've passage on")
	# Off at the wrong harbour: the passage still yours; at the right one: done.
	ship.st["port"] = int(ln["a"])
	sea._ashore(ship)
	check(not sea.ticket.is_empty(), "back down at the harbour you came from: the passage still yours")
	ship.st["port"] = int(ln["b"])
	sea._ashore(ship)
	check(sea.ticket.is_empty(), "down the gangway at the harbour bound for: the passage done")
	check(not CosmosGame.extra.has("sea_ticket"), "...and gone from the save")
	# Without passage the crew turn you back.
	w.set_deck(null)
	w.planet = pl
	w.global_position = ship.to_global(ship.gang_end) + ship.global_basis.y * 0.1
	w.velocity = -ship.global_basis.x * ship.gang_side * 1.5
	sea._walker(0.016)
	check(w.deck == null, "no passage, no boarding")
	c.queue_free()
	await _frames(3)


func test_no_boarding_at_sea_and_saved_aboard() -> void:
	var got := await _at_quay("sea")
	var c: Cosmos = got[0]
	var pl: CosmosPlanet = got[1]
	var sea: CosmosSea = got[2]
	var ln: Dictionary = got[3]
	var ship: SeaShip = got[4]
	check(ship != null, "the merchantman out at sea, near enough to be there")
	if ship == null:
		c.queue_free()
		await _frames(2)
		return
	check(not ship.moored() and not ship.gang_down(), "under way: no gangway down")
	# Aboard (as a save made aboard would put you), then saved and loaded.
	var w := c.walker
	w.planet = pl
	w.set_deck(ship)
	w.global_position = ship.to_global(ship.on_deck(Vector3(0.5, 0, 1.0)))
	w.set_deck(ship)
	for i in 40:
		await tree.process_frame
	check(w.deck == ship, "on its deck as it sails")
	check(CosmosGame.extra.has("sea"), "where you are aboard kept for the save")
	var saved: Dictionary = (CosmosGame.extra["sea"] as Dictionary).duplicate()
	check_eq(str(saved.get("line", "")), str(ln["id"]), "...which ship")
	c.queue_free()
	await _frames(3)
	CosmosGame.extra["sea"] = saved
	var c2 := await _cosmos()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < patience(60000):
		await tree.process_frame
		if c2.walker != null and c2.walker.deck is SeaShip:
			break
	check(c2.walker != null and c2.walker.deck is SeaShip, "loaded back aboard")
	if c2.walker != null and c2.walker.deck is SeaShip:
		check_eq(str((c2.walker.deck as SeaShip).ln["id"]), str(ln["id"]), "...the same ship")
		var l: Vector3 = (c2.walker.deck as SeaShip).to_local(c2.walker.global_position)
		check(absf(l.y - float((c2.walker.deck as SeaShip).deck["y"])) < 1.5, "...standing on its deck (%.2f)" % l.y)
	c2.queue_free()
	await _frames(3)
