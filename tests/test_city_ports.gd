extends TestCase
## The cities' spaceports as markets (scripts/sim/city_ports.gd, Galaxy.market): a port for every city of every
## inhabited world, its farms' produce and its town's needs, prices that follow its stock, the traders carrying goods
## between them and the stations as containers - to another city of the same world, another world, another system -
## goods conserved on the way, the ships due and at its pads for the 3D side, and saves.

const CP := preload("res://scripts/sim/city_ports.gd")


func setup() -> void:
	if Galaxy.systems.is_empty() or CP.ports().is_empty() or not CP.ready():
		Galaxy._new_game_begin(true, false)
		CP.build_now()


## Every good's units in every market and every trader's hold.
func _goods_total() -> float:
	var n := 0.0
	for sid in Galaxy.stations:
		for c in Galaxy.stations[sid]["stock"]:
			n += float(Galaxy.stations[sid]["stock"][c])
	for id in CP.ports():
		for c in CP.ports()[id]["stock"]:
			n += float(CP.ports()[id]["stock"][c])
	for tid in Galaxy.traders:
		for c in Galaxy.traders[tid]["cargo"]:
			n += float(Galaxy.traders[tid]["cargo"][c])
	return n


## A trader of its own at market `at` (its hold empty, credits enough for a full load).
func _trader(at: String) -> Dictionary:
	var r: Dictionary = Galaxy._spawn_trader(at)
	r["role"] = "trader"
	r["capacity"] = 60
	r["credits"] = 100000
	r["cargo"] = {}
	r["wait"] = 0.0
	return r


## Only good `c` worth carrying from `from`: plenty of it there, cheap everywhere `reach` can go but at `to` - out of
## it there; every other good at `from` too few to load.
func _rig(from: String, to: String, c: String) -> void:
	var A: Dictionary = Galaxy.market(from)
	for g in A["stock"]:
		A["stock"][g] = 5.0
	A["stock"][c] = 300.0
	var reach: Array = [A["system"]] + Galaxy.neighbors(A["system"])
	for sys in reach:
		for id in Galaxy.system(sys).get("stations", []) + CP.ports_in(sys):
			var m: Dictionary = Galaxy.market(str(id))
			if m.is_empty():
				continue
			if (m["stock"] as Dictionary).has(c) and str(id) != from:
				m["stock"][c] = 320.0
			Galaxy.cache_prices(str(id))
	Galaxy.market(to)["stock"][c] = 0.0
	Galaxy.cache_prices(to)
	Galaxy.cache_prices(from)


func _fly(r: Dictionary) -> void:
	var guard := 0
	while r["state"] == "travel" and guard < 50:
		guard += 1
		Galaxy.leg_done(str(r["id"]))


func test_every_city_has_a_port() -> void:
	check(CP.ready(), "every world catalogued")
	check(CP.ports().size() > 200, "the cities' ports (%d)" % CP.ports().size())
	check_eq(CP.UNITS, int((load("res://scripts/world/looks/container_look.gd") as GDScript).get_script_constant_map()["UNITS"]), "a container's units: the containers' own")
	# Each city of some worlds (their sites worked out here, as the 3D game does) has its port; no village has one.
	var cities := 0
	for sid in Galaxy.systems.keys().slice(0, 12):
		for rec in Cosmos.planet_records(sid):
			if str(rec.get("type", "")) in CP.NO_TOWNS:
				continue
			var sites: Array = CosmosTown.sites(PlanetShape.of(rec, false), rec, Galaxy.owner_of(sid))
			var n := 0
			for s in sites:
				if s["kind"] != "city":
					continue
				n += 1
				cities += 1
				var id := CP.port_id(str(rec["id"]), str(s["name"]))
				if check(id != "", "%s on %s: a port" % [s["name"], rec["name"]]):
					var m := Galaxy.market(id)
					check(Galaxy.is_city_port(id) and m["system"] == sid and int(m["pads"]) >= 1, "%s: a market of its system with its pads" % id)
			check_eq(CP.ports_on(str(rec["id"])).size(), n, "%s: a port a city" % rec["name"])
	check(cities > 5, "cities looked at (%d)" % cities)
	# What each makes and uses: its farms' goods, the town's needs; its world's own farm goods.
	for id in CP.ports().keys().slice(0, 40):
		var p: Dictionary = CP.port(id)
		var made: Dictionary = p["produce"]
		check(made.has("grain") and made.has("honey") and made.has("food") and made.has("wool" if p["cold"] else "figs"), "%s: its farms' goods" % id)
		check(p["consume"].has("tools") and p["consume"].has("wine"), "%s: the town's needs and its table" % id)
		check(Galaxy.price_cache.has(id) and Galaxy.price(id, "grain") > 0.0, "%s: priced" % id)
	# A cold world's barley and wool; a warm world's vines and figs.
	var warm := CP.produce_of("ionia", false, 1)
	var cold := CP.produce_of("ionia", true, 1)
	check(warm.has("wine") and not cold.has("wine") and cold.has("wool") and not warm.has("wool"), "warm wine, cold wool")


func test_prices_follow_stock_and_the_ticks() -> void:
	var id: String = CP.ports().keys()[0]
	var p: Dictionary = CP.port(id)
	p["stock"]["wine"] = 10.0
	Galaxy.cache_prices(id)
	var short := Galaxy.price(id, "wine")
	p["stock"]["wine"] = 300.0
	Galaxy.cache_prices(id)
	var full := Galaxy.price(id, "wine")
	check(short > full * 2.0, "short of it, dear (%.1f); stores full, cheap (%.1f)" % [short, full])
	check_eq(int(Galaxy.price_cache[id]["wine"][1]), Galaxy.sell_price(id, "wine"), "the cached price is the market's")
	# Its farms make, its town uses (with tools in store at full pace, without at less).
	p["stock"]["clothing"] = 100.0
	p["stock"]["tools"] = 100.0
	CP.tick(p)
	check(float(p["stock"]["clothing"]) < 100.0, "the town uses clothing")
	var good: String = (p["produce"] as Dictionary).keys().reduce(func(a, b): return a if float(p["produce"][a]) >= float(p["produce"][b]) else b)
	var use: Dictionary = p["consume"]
	p["consume"] = {}   # (what's made alone: the plan's shared dictionary left as it is)
	p["stock"][good] = 100.0
	p["stock"]["tools"] = 100.0
	CP.tick(p)
	var with_tools := float(p["stock"][good]) - 100.0
	var eff := float(p["efficiency"])
	p["stock"][good] = 100.0
	p["stock"]["tools"] = 0.0
	CP.tick(p)
	var without := float(p["stock"][good]) - 100.0
	p["consume"] = use
	check(with_tools > without and without > 0.0 and float(p["efficiency"]) < eff, "fewer tools, less %s made (%.2f with, %.2f without)" % [good, with_tools, without])


func test_shipment_conserves_goods_in_containers() -> void:
	# From a city's port to a station: what leaves the city arrives at the station.
	var from := ""
	var to := ""
	for id in CP.ports():
		var sys := str(CP.port(id)["system"])
		var sts: Array = Galaxy.system(sys).get("stations", [])
		if not sts.is_empty():
			from = id
			to = str(sts[0])
			break
	check(from != "", "a city with a station in its system")
	_rig(from, to, "olive_oil")
	var r := _trader(from)
	var before := _goods_total()
	var at_city := float(Galaxy.market(from)["stock"]["olive_oil"])
	var at_station := float(Galaxy.market(to)["stock"].get("olive_oil", 0.0))
	Galaxy._depart(r)
	check_eq(str(r["dest"]), to, "bound for the station short of it")
	var units := int(r["cargo"].get("olive_oil", 0))
	check(units >= CP.UNITS and units % CP.UNITS == 0, "loaded in whole containers (%d units: %d containers)" % [units, CP.containers(units)])
	check(absf(float(Galaxy.market(from)["stock"]["olive_oil"]) - (at_city - units)) < 0.01, "it left the city's stock")
	check(absf(_goods_total() - before) < 0.01, "conserved in its hold")
	_fly(r)
	check_eq(str(r["station"]), to, "landed at the station")
	check(absf(float(Galaxy.market(to)["stock"]["olive_oil"]) - (at_station + units)) < 0.01, "and arrived in its stock")
	check(absf(_goods_total() - before) < 0.01, "nothing made or lost on the way (%.2f / %.2f)" % [_goods_total(), before])
	Galaxy.traders.erase(str(r["id"]))


## A city's goods carried to another city of its world, of another world of its system, of another system: each
## chosen by profit (Galaxy._plan_trade), each farther, each landing on a pad of the city's field.
func test_traders_route_through_city_ports() -> void:
	var same := []    # [from, to]: cities of one world
	var other := []   # ...of two worlds of one system
	var far := []     # ...of neighbouring systems
	for pid in CP.state()["by_planet"]:
		var ids: Array = CP.ports_on(pid)
		if ids.size() >= 2 and same.is_empty():
			same = [ids[0], ids[1]]
	for sys in CP.state()["by_sys"]:
		var ids: Array = CP.ports_in(sys)
		for a in ids:
			for b in ids:
				if other.is_empty() and CP.port(a)["planet"] != CP.port(b)["planet"]:
					other = [a, b]
		if far.is_empty() and not ids.is_empty():
			var emp := Galaxy.owner_of(sys)
			for nb in Galaxy.neighbors(sys):
				if not CP.ports_in(nb).is_empty() and not Galaxy.at_war(emp, Galaxy.owner_of(nb)) and Galaxy.owner_of(nb) != "pirates" \
						and Galaxy.find_route(sys, nb, emp).size() == 2:
					far = [ids[0], CP.ports_in(nb)[0]]
					break
	check(not same.is_empty() and not other.is_empty() and not far.is_empty(), "pairs of cities: one world, one system, two systems")
	var etas := []
	for pair in [same, other, far]:
		if pair.is_empty():
			continue
		_rig(pair[0], pair[1], "wine")
		var r := _trader(str(pair[0]))
		r["empire"] = Galaxy.station_owner(str(pair[0]))
		var plan: Dictionary = Galaxy._plan_trade(r, Galaxy.market(str(pair[0])))
		check_eq([plan["item"], str(plan["dest"]["id"])], ["wine", str(pair[1])], "%s -> %s: its best run" % pair)
		Galaxy._depart(r)
		check(r["state"] == "travel" and str(r["dest"]) == str(pair[1]), "on its way")
		etas.append(CP.eta(r))
		# The 3D side sees it coming: due at the port, its containers to unload.
		var due: Array = CP.schedule(str(pair[1]), 100000.0).filter(func(s): return s["trader"] == str(r["id"]))
		if check(due.size() == 1 and due[0]["state"] == "due", "due at the port"):
			check(int(due[0]["unload"].get("wine", 0)) == CP.containers(int(r["cargo"]["wine"])) and due[0]["pad"] >= 1, "its containers, a pad for it")
		_fly(r)
		CP.plan_pending(100)   # (its next load: a frame or so after it lands)
		check_eq(str(r["station"]), str(pair[1]), "landed at the city")
		check(int(r.get("cp_pad", 0)) >= 1 and r.has("planned"), "on a pad, its next load bought (its loaders')")
		var at: Array = CP.schedule(str(pair[1])).filter(func(s): return s["trader"] == str(r["id"]))
		if check(at.size() == 1 and at[0]["state"] == "docked", "docked at the port's field"):
			check(int(at[0]["containers_in"]) >= 1 and float(at[0]["leave"]) >= CP.TURN_BASE, "its containers off, its stay by them")
		Galaxy._depart(r)   # (it lifts off: its pad free)
		check(not r.has("cp_pad"), "off its pad")
		Galaxy.traders.erase(str(r["id"]))
	check(etas.size() == 3 and etas[0] < etas[1] and etas[1] < etas[2], "a hop < another world < another system (%s s)" % str(etas))
	# City ports are in the traders' pool (by their pads).
	var pool: Array = Galaxy._trader_ports()[0]
	check(pool.any(func(id): return Galaxy.is_city_port(str(id))), "new traders may start at a city's field")


func test_save_round_trip() -> void:
	var id: String = CP.ports().keys()[3]
	CP.port(id)["stock"]["cheese"] = 123.0
	var r := _trader(id)
	r["cargo"] = {"tools": 24}
	r["dest"] = id
	Galaxy._arrive(r)
	var pad := int(r["cp_pad"])
	var tid := str(r["id"])
	var n := CP.ports().size()
	var d: Dictionary = JSON.parse_string(JSON.stringify(Galaxy.get_save_data()))
	Galaxy.load_save_data(d)
	check_eq(CP.ports().size(), n, "every port back")
	check(absf(float(CP.port(id)["stock"]["cheese"]) - 123.0) < 0.01, "its stock back")
	check(Galaxy.traders.has(tid) and str(Galaxy.traders[tid]["station"]) == id and int(Galaxy.traders[tid]["cp_pad"]) == pad, "its trader back on its pad")
	check(Galaxy.price_cache.has(id), "priced again")
	# An older save (no city ports): loads, the catalogue makes them.
	d.erase("city_ports")
	for t in d["traders"].keys():
		if str(d["traders"][t].get("station", "")).begins_with("cp:") or str(d["traders"][t].get("dest", "")).begins_with("cp:"):
			d["traders"].erase(t)
	Galaxy.load_save_data(d)
	check(CP.ports().is_empty(), "an old save: none yet")
	CP.build_now()
	check_eq(CP.ports().size(), n, "made by the catalogue")
	Galaxy.active = false


## The 3D side and the economy agree on the pads: a due ship lands on the pad the schedule gave it (or the one its ship
## in the 3D game came down on: "cp_pad_want") if that's free; a landed one's next load bought at once for its loaders
## (plan_now).
func test_pads_agree_with_the_3d_side() -> void:
	var id := ""
	for pid in CP.ports():
		if int(CP.port(pid)["pads"]) >= 3:
			id = str(pid)
			break
	if not check(id != "", "a port of three pads or more"):
		return
	# One docked on pad 1; another due: the schedule gives it pad 2 - it lands there.
	var a := _trader(id)
	a["cargo"] = {"grain": CP.UNITS * 2}
	a["dest"] = id
	Galaxy._arrive(a)
	check_eq(int(a["cp_pad"]), 1, "the first down: pad 1")
	var b := _trader(id)
	b["cargo"] = {"wine": CP.UNITS}
	Galaxy._depart(b)
	b["dest"] = id
	b["state"] = "travel"
	CP.index_dirty()
	var due: Array = CP.schedule(id, 1e9).filter(func(s): return s["trader"] == str(b["id"]))
	if check(due.size() == 1 and due[0]["state"] == "due", "the second due"):
		check_eq(int(due[0]["pad"]), 2, "its pad: the next free")
		check_eq(int(b.get("cp_due_pad", 0)), 2, "kept on it")
	# Its 3D ship comes down on pad 3 instead: the schedule and its landing follow it.
	b["cp_pad_want"] = 3
	CP.index_dirty()
	due = CP.schedule(id, 1e9).filter(func(s): return s["trader"] == str(b["id"]))
	check(due.size() == 1 and int(due[0]["pad"]) == 3, "the schedule: the pad its ship's coming down on")
	b["legs"] = []
	Galaxy._arrive(b)
	check_eq(int(b["cp_pad"]), 3, "landed on it")
	check(not b.has("cp_pad_want") and not b.has("cp_due_pad"), "its wish let go")
	# A wish for a pad that's taken: the lowest free one.
	var c := _trader(id)
	c["dest"] = id
	c["cp_pad_want"] = 1
	Galaxy._arrive(c)
	check_eq(int(c["cp_pad"]), 2, "pad 1 taken: pad 2")
	# Its loaders' manifest: its next load bought now (not a frame later).
	check(a.get("cp_plan", false) or a.has("planned"), "a's load to be planned")
	var w0 := float(a["wait"])
	var plan := CP.plan_now(str(a["id"]))
	check(not plan.is_empty() and a.has("planned") and (plan["unload"] as Dictionary).has("grain"), "its manifest: what it sold, its next load")
	check(float(a["wait"]) >= w0, "its stay by the containers it loads")
	check(CP.plan_now("nobody").is_empty(), "no trader: none")
	for r in [a, b, c]:
		CP.left(r, id)
		Galaxy.traders.erase(str(r["id"]))
