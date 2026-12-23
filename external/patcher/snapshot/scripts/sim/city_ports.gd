extends RefCounted
## The cities' spaceports as markets of the economy (Galaxy's, beside its stations) - no class name (the live-code
## rule): load("res://scripts/sim/city_ports.gd"); Galaxy holds it as its const CityPorts. Its state lives in Galaxy's
## meta "cp" (a dictionary - made when missing, so a running game starts its city ports by itself).
##
## - Every city of every inhabited world (CosmosTown.sites: kind "city" - worked out a few worlds at a time on a worker,
##   the system you're in first; a world's again when its system changes hands - its cities' names are its owner's) has
##   a port: a market like a station's - its stock and its prices (Galaxy.price / cache_prices / price_cache: the same
##   rule - a good at 100 units its base price, dearer as it runs short, down to 0.4x when the stores are full).
## - What it makes: its farms' produce, from the crops its empire and its world sow (town_farms.gd's WARM / COLD /
##   EMPIRE_CROPS / CROP_GOODS / WARM_GOODS / COLD_GOODS - read from there, never copied out of date): grain, olive oil,
##   wine, lentils, barley beer, honey, cheese, figs or wool, and provisions ("food") from its grain and greens - each
##   city's shares a little its own (its site's seed). Its farms need tools (short of them, they make less).
## - What it uses: the town's needs from the stations (CITY_NEEDS: tools, medicine, clothing, timber, pottery, lamp oil,
##   glass, soap, salt, electronics, luxuries, furniture, leather) - CITY_SHARE of what the galaxy's stations make of each, shared
##   among the cities - and its people's table: FARM_EAT of the cities' whole harvest of each farm good, shared evenly,
##   so a cold world's city buys the warm worlds' wine and oil and a warm world's the cold worlds' wool.
## - Ticked every TICK s (paced by time, spread evenly: PER_FRAME ports a frame at most).
## - The traders (Galaxy's) carry goods to and from them as containers (UNITS a container - container_look.gd's): the
##   ports are in the traders' pool (weighted by their pads - CosmosLandingField.pads_of's big ones: a freighter's - the
##   small ones a courier's, too short for a hold's ship) and in every run's plan
##   (Galaxy._plan_trade: by profit per second of travel; DRAW - the guilds' charters - on runs to or from a city). A run's time grows with the way: another city of the same
##   world (a hop: LIFT_S up and LIFT_S down) < another world of the system (the flight between them too) < another
##   system (its lanes and jumps). Goods are conserved: what a trader loads leaves the port's stock, what it unloads
##   is added to the other's; only the farms make and the towns use.
##
## The 3D side's API (static; ids are "cp:<planet id>:<the city's index in its world's sites>"):
##   CP.port_id(planet_id: String, city: String) -> String          the port's market id ("" - not known yet / no city)
##   CP.port(id: String) -> Dictionary                              its record (the market: Galaxy.market(id) - read only)
##   CP.ports_on(planet_id: String) -> Array[String]                its world's ports, in site order
##   CP.ports_in(system_id: String) -> Array[String]                a system's
##   CP.view(planet_id: String, city: String, horizon := 900.0) -> Dictionary
##       {} if none, else {id, name, city, planet, system, empire, pads, closed, efficiency,
##        stock: {good: units (int)}, containers: {good: whole containers in store}, prices: {good: [buy, sell]},
##        makes: [goods], uses: [goods], ships: schedule(id, horizon)}
##   CP.schedule(id: String, horizon := 900.0) -> Array             the ships at its pads and due there, each:
##       {trader (Galaxy.traders id), name, empire, design (ShipDesigns id), role,
##        state: "docked" | "due",
##        pad: 1..pads (CosmosLandingField.pads_of's ids - its big pads, first) - 0: none free, holding over the field,
##        eta: s till it lands (0 docked), leave: s till it lifts off (docked: its wait left; due: eta + its turn),
##        from: the market it comes from ("due"), to: where it goes next ("docked": its planned run's port),
##        unload: {good: containers}, load: {good: containers} (containers: ceil(units / UNITS)),
##        unload_units: {good: units}, load_units: {good: units}, containers_in: n, containers_out: n}
##       Docked first (by pad), then due (by eta). A due ship lands on the pad it's given here (its "cp_due_pad" - or
##       the 3D side's "cp_pad_want", the pad its ship came down on), if that's free as it lands (arrived).
##       A docked ship's trade is done in the economy as it lands: sold on arriving (Galaxy._arrive - its "unload"), its
##       next load bought a frame or so later (plan_pending, one a frame: "load" is {} till then) - the loaders show it
##       over its stay: TURN_BASE + TURN_PER_CONTAINER a container.
##   CP.plan_now(trader id) -> {unload, load}                      a landed trader's next load bought now (the loaders')
##   CP.know_sites(rec: Dictionary, sites: Array, cold: bool) -> void  a world's sites the 3D side has worked out
##       (CosmosPlanet): its ports made at once if missing (else they come with the catalogue).
##   CP.containers(units: int) -> int                              ceil(units / UNITS)
##   CP.ready() -> bool                                             every world catalogued
## Galaxy's own (they take a station id or a city port id alike): Galaxy.market(id), has_market(id), price(id, good),
## buy_price / sell_price, player_buy / player_sell, station_owner, pads_at, trend.

const LATE := preload("res://scripts/core/late.gd")   # (the world's classes, by name when needed: late.gd)
const SELF := "res://scripts/sim/city_ports.gd"
const FARMS := "res://scripts/world/life/town_farms.gd"
const KIND := "city_port"
const UNITS := 24               # cargo units a container (container_look.gd's UNITS - tests/test_city_ports.gd checks)
const TICK := 12.0              # s between a port's economy ticks (twice the stations': the farms' seasons are slow)
const PER_FRAME := 4            # ports ticked a frame at most (~30 goods each)
## The cities' guilds charter haulers: a run to or from a city's field scores this much over its margin alone (as a
## palace's pads draw ships) - farm goods are cheap a unit, carried by the container load; without it the stations'
## dear goods would take nearly every hold.
const DRAW := 3.0
const SHAPES_PER_FRAME := 3     # worlds' shapes made a frame for the catalogue (~0.3 ms each)
const BATCH := 12               # worlds a catalogue job (their sites on a worker: ~13 ms a world)
const OWNER_CHECK := 15.0       # s between looks for worlds that changed hands
const LIFT_S := 25.0            # s down to a city's field or up from it (its atmosphere, its approach)
const CAP := 320.0              # units of a good its stores hold at most (a station's)
const PLAN_V := 3               # (its rates' rule: changed, every port's worked out again - live)
const BIG_PADS := 3             # a city's big pads at the most (CosmosLandingField.pads_of: the first three - its rows 0-1)
## A new port's stores as they'd stand: what it has more of than it uses SURPLUS units, what it's short of SHORT (each
## x 0.7-1.3) - its trade under way from the start.
const START_SURPLUS := 230.0
const START_SHORT := 35.0
const TOOLS_FULL := 40.0        # units of tools its farms want in store to work at full pace
## Its farms' output (rate units - Galaxy's: x Galaxy.RATE units a second at full pace): its crops' goods share
## FARM_OUTPUT (each by sqrt(12 / its value): cheap goods come by the cartload), provisions FOOD_OUTPUT by its grain and
## greens (for the stations: the cities eat their own goods), each of its world's farm goods (honey, cheese, figs /
## wool) EXTRA_OUTPUT. A city grows mostly a few crops (SPECIALISE: its seed's shares sharpened) - what it has too much
## of it sells, what it lacks it buys: the cities' trade.
const FARM_OUTPUT := 8.0
const FOOD_OUTPUT := 1.0
const EXTRA_OUTPUT := 0.6
const SPECIALISE := 2.5
const FARM_EAT := 0.9           # the cities eat this share of their whole harvest (each good, shared evenly - one diet)
const CITY_SHARE := 0.2         # ...and use this share of what the stations make of each of the town's needs
## The town's needs (not the stations' production chains' inputs - machinery, fuel - so the cities don't starve them).
const CITY_NEEDS := ["tools", "medicine", "clothing", "timber", "pottery", "lamp_oil", "glass", "soap", "salt", "electronics",
	"luxury_goods", "furniture", "leather"]
const TURN_BASE := 30.0         # s a trader stays at a city's pad...
const TURN_PER_CONTAINER := 12.0   # ...and this a container its loaders carry off or on
const NO_TOWNS := ["moon", "volcanic", "akrotiri", "selene", "gas_giant"]   # (CosmosTown.sites: none on these)
# (town_farms.gd's tables, if it can't be read - the other side's file mid-edit)
const _WARM := {"wheat": 3.0, "barley": 2.0, "olives": 2.5, "vines": 2.5, "greens": 1.5, "fallow": 1.0, "stubble": 1.0}
const _COLD := {"barley": 4.0, "wheat": 1.5, "greens": 2.0, "fallow": 1.5, "stubble": 1.0}
const _EMPIRE_CROPS := {"athens": {"olives": 2.0}, "minoa": {"vines": 1.0, "olives": 1.0}, "sparta": {"barley": 2.0, "wheat": 1.0},
	"mycenae": {"wheat": 1.0, "vines": 1.0}, "ionia": {"vines": 2.0, "greens": 1.0}, "cyclades": {"vines": 1.0, "barley": 1.0}}
const _CROP_GOODS := {"wheat": ["grain"], "barley": ["grain", "barley_beer"], "olives": ["olive_oil"], "vines": ["wine"], "greens": ["lentils"]}
const _WARM_GOODS := ["honey", "cheese", "figs"]
const _COLD_GOODS := ["honey", "cheese", "wool"]


# --- State (Galaxy's meta "cp") ----------------------------------------------------------------------------------------

static func _fresh() -> Dictionary:
	return {"ports": {}, "by_sys": {}, "by_planet": {}, "cat": {}, "todo": [], "todo_made": false, "pending": [],
		"job": [], "queue": [], "acc": 0.0, "round": 0, "tick": 0.0, "owner_t": OWNER_CHECK, "index": {}, "index_t": -1.0, "docked": {}, "to_plan": []}


static func state() -> Dictionary:
	if not Galaxy.has_meta("cp"):
		Galaxy.set_meta("cp", _fresh())
	return Galaxy.get_meta("cp")


## A new galaxy (a new game, a load): no ports - the catalogue starts again (a job under way let go).
static func reset() -> void:
	if Galaxy.has_meta("cp"):
		var job: Array = (Galaxy.get_meta("cp") as Dictionary).get("job", [])
		if not job.is_empty():
			Jobs.drop(int(job[0]))
	Galaxy.set_meta("cp", _fresh())


static func ports() -> Dictionary:
	return state()["ports"]


static func port(id: String) -> Dictionary:
	return (state()["ports"] as Dictionary).get(id, {})


static func is_port(m: Dictionary) -> bool:
	return str(m.get("kind", "")) == KIND


static func ports_in(system_id: String) -> Array:
	return (state()["by_sys"] as Dictionary).get(system_id, [])


static func ports_on(planet_id: String) -> Array:
	return (state()["by_planet"] as Dictionary).get(planet_id, [])


static func port_id(planet_id: String, city: String) -> String:
	var P: Dictionary = state()["ports"]
	for id in ports_on(planet_id):
		if str((P.get(id, {}) as Dictionary).get("city", "")) == city:
			return str(id)
	return ""


static func containers(units: int) -> int:
	return ceili(maxf(units, 0) / float(UNITS))


static func ready() -> bool:
	var S := state()
	return bool(S["todo_made"]) and (S["todo"] as Array).is_empty() and (S["pending"] as Array).is_empty() and (S["job"] as Array).is_empty()


## Ports open for trade (not on a world the pirates hold).
static func open_ids() -> Array:
	var out: Array = []
	var P: Dictionary = state()["ports"]
	for id in P:
		if not bool(P[id].get("closed", false)):
			out.append(id)
	return out


## Where a port is now on its system's map (map units): its world's place on its orbit, its city's side of it.
static func pos_of(p: Dictionary) -> Vector2:
	var a := float(p.get("phase", 0.0)) + Galaxy.time * TAU / float(LATE.of("Cosmos").orbit_period(p))
	return Vector2.from_angle(a) * float(p.get("orbit", 3000.0)) + Vector2(p.get("off", Vector2.ZERO))


# --- Each frame (Galaxy._process) --------------------------------------------------------------------------------------

static func process(delta: float) -> void:
	var S := state()
	if not S.has("to_plan"):
		S["to_plan"] = []   # (a state from before it)
	_catalogue_step(S)
	plan_pending(1)
	if int(S.get("plan_v", 0)) != PLAN_V and not (S["ports"] as Dictionary).is_empty():   # (an older rule's rates: again)
		var T := _farm_tables()
		for id in S["ports"]:
			var p: Dictionary = S["ports"][id]
			p["produce"] = produce_of(str(p["empire"]), bool(p["cold"]), int(p["seed"]), T)
			p["pads"] = clampi(int(p.get("pads", 1)), 1, BIG_PADS)   # (its big pads: a freighter's)
		_replan(S)
	var P: Dictionary = S["ports"]
	S["tick"] = float(S["tick"]) - delta
	if float(S["tick"]) <= 0.0:
		S["tick"] = TICK
		(S["queue"] as Array).append_array(P.keys())
		S["round"] = (S["queue"] as Array).size()
	S["acc"] = float(S["acc"]) + int(S["round"]) * delta / TICK
	var q: Array = S["queue"]
	var n := 0
	while not q.is_empty() and n < PER_FRAME and float(S["acc"]) >= 1.0:
		S["acc"] = float(S["acc"]) - 1.0
		var id = q.pop_back()
		var p: Dictionary = P.get(id, {})
		if not p.is_empty() and not bool(p.get("closed", false)):
			tick(p)
			Galaxy.cache_prices(str(id))
		n += 1
	S["acc"] = minf(float(S["acc"]), float(PER_FRAME))
	S["owner_t"] = float(S["owner_t"]) - delta
	if float(S["owner_t"]) <= 0.0:
		S["owner_t"] = OWNER_CHECK
		_owner_check(S)


## One port's economy tick: its farms make (as many tools as they have allow), its town uses, its last prices kept.
static func tick(p: Dictionary, note := true) -> void:
	var id := str(p["id"])
	var stock: Dictionary = p["stock"]
	if note:
		var row: Dictionary = Galaxy.price_cache.get(id, {})
		for c in stock:
			p["last"][c] = row[c][3] if row.has(c) else Galaxy.price(id, c)
	var imp: Dictionary = p.get("impact", {})
	for c in imp.keys():
		imp[c] *= Galaxy.IMPACT_DECAY
		if absf(imp[c]) < 0.002:
			imp.erase(c)
	var state_d: Dictionary = Galaxy.STATES[Galaxy.state_of(str(p["system"]))]
	var tools := clampf(float(stock.get("tools", 0.0)) / TOOLS_FULL, 0.0, 1.0)
	var use := 0.5 + 0.5 * tools
	var eff := (0.4 + 0.6 * tools) * float(state_d.get("produce", 1.0))
	p["efficiency"] = eff
	var k := TICK * Galaxy.RATE
	var prod: Dictionary = p["produce"]
	for c in prod:
		stock[c] = minf(CAP, float(stock.get(c, 0.0)) + float(prod[c]) * k * eff)
	var war := Galaxy.WAR_DEMAND if Galaxy._empire_at_war(str(p.get("empire", ""))) else 1.0
	var dem: Dictionary = state_d.get("demand", {})
	var cons: Dictionary = p["consume"]
	for c in cons:
		var m: float = (war if c in Galaxy.WAR_GOODS else 1.0) * use * float(dem.get(c, 1.0))
		stock[c] = maxf(0.0, float(stock.get(c, 0.0)) - float(cons[c]) * k * m)
	p["pos"] = pos_of(p)


# --- What a city makes and uses ----------------------------------------------------------------------------------------

static func _farm_tables() -> Dictionary:
	var m: Dictionary = {}
	if ResourceLoader.has_cached(FARMS):   # (loaded by the game's farmland - else asked for on a thread, this copy meanwhile:
		var s: Variant = load(FARMS)         # its first compile was a 95 ms frame)
		if s is GDScript:
			m = (s as GDScript).get_script_constant_map()
	elif ResourceLoader.load_threaded_get_status(FARMS) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(FARMS)
	return {"warm": m.get("WARM", _WARM), "cold": m.get("COLD", _COLD), "emp": m.get("EMPIRE_CROPS", _EMPIRE_CROPS),
		"crop_goods": m.get("CROP_GOODS", _CROP_GOODS), "warm_goods": m.get("WARM_GOODS", _WARM_GOODS),
		"cold_goods": m.get("COLD_GOODS", _COLD_GOODS)}


## Its crops' shares of its sown fields (fallow and stubble left out): its world's (warm / cold), its empire's lean,
## each its own by the city's seed (x 0.3-1.7), sharpened (^ SPECIALISE: a few crops a city). {crop: share} summing to 1.
static func crops_of(emp: String, cold: bool, seed: int, T := {}) -> Dictionary:
	if T.is_empty():
		T = _farm_tables()
	var w: Dictionary = (T["cold"] if cold else T["warm"]).duplicate()
	var lean: Dictionary = (T["emp"] as Dictionary).get(emp, {})
	for k in lean:
		if w.has(k):
			w[k] = float(w[k]) + float(lean[k])
	var out := {}
	var total := 0.0
	for k in w:
		if not (T["crop_goods"] as Dictionary).has(k):
			continue   # (fallow, stubble)
		var v := pow(float(w[k]) * (0.3 + 1.4 * float(absi(hash("%d:%s" % [seed, k])) % 1000) / 1000.0), SPECIALISE)
		out[k] = v
		total += v
	for k in out:
		out[k] = float(out[k]) / maxf(total, 0.001)
	return out


## What a city's farms make: {good: rate} (Galaxy's rate units).
static func produce_of(emp: String, cold: bool, seed: int, T := {}) -> Dictionary:
	if T.is_empty():
		T = _farm_tables()
	var crops := crops_of(emp, cold, seed, T)
	var out := {}
	var staple := 0.0
	for crop in crops:
		var goods: Array = (T["crop_goods"] as Dictionary).get(crop, [])
		for g in goods:
			var v := float(Items.ITEMS.get(g, {}).get("value", 12))
			out[g] = float(out.get(g, 0.0)) + float(crops[crop]) * FARM_OUTPUT * sqrt(12.0 / v) / goods.size()
		if crop in ["wheat", "barley", "greens"]:
			staple += float(crops[crop])
	out["food"] = staple * FOOD_OUTPUT
	for g in (T["cold_goods"] if cold else T["warm_goods"]):
		out[g] = float(out.get(g, 0.0)) + EXTRA_OUTPUT * 2.0 * pow(_jitter(seed, g) - 0.2, 2.0)   # (x 0.5-2.4: its own)
	return out


## Every port's use of each good worked out again (the cities known so far): the town's needs - CITY_SHARE of what
## the stations make of each, shared among the cities - and its table - FARM_EAT of the cities' whole harvest (but
## provisions, the stations'). A new port's stores set as they'd stand (START_SURPLUS / START_SHORT).
static func _replan(S: Dictionary) -> void:
	var P: Dictionary = S["ports"]
	S["plan_v"] = PLAN_V
	if P.is_empty():
		return
	var n := float(P.size())
	var made: Dictionary = S.get("made", {})   # (what the stations make of the town's needs: once a catalogue)
	if made.is_empty() or int(S.get("made_n", -1)) != Galaxy.stations.size():
		made = {}
		for sid in Galaxy.stations:
			var e := str(Galaxy.stations[sid]["economy"])
			var base: Dictionary = Galaxy.ECONOMIES.get(e, {}).get("produce", {})
			var more: Dictionary = Galaxy._econ_goods.get(e, {}).get("produce", {})
			for c in CITY_NEEDS:
				made[c] = float(made.get(c, 0.0)) + float(base.get(c, 0.0)) + float(more.get(c, 0.0))
		S["made"] = made
		S["made_n"] = Galaxy.stations.size()
	var harvest := {}
	for id in P:
		var prod: Dictionary = P[id]["produce"]
		for g in prod:
			harvest[g] = float(harvest.get(g, 0.0)) + float(prod[g])
	var use := {}
	for c in CITY_NEEDS:
		if float(made.get(c, 0.0)) > 0.0:
			use[c] = CITY_SHARE * float(made[c]) / n
	for g in harvest:
		if g != "food":
			use[g] = float(use.get(g, 0.0)) + FARM_EAT * float(harvest[g]) / n
	var new_goods := use.size() != int(S.get("use_n", -1))   # (a good the cities didn't use before: in every store)
	S["use_n"] = use.size()
	S["use"] = use
	S["plan_n"] = P.size()
	for id in P:   # (one plan shared by them all - read only; only the new ports' stores, or a new good, looked at)
		var p: Dictionary = P[id]
		p["consume"] = use
		if bool(p.get("fresh", false)) or new_goods:
			_stock_fresh(p)


## A port's stores: a new one's as they'd stand (START_SURPLUS what it makes more of than it uses, START_SHORT what
## it's short of); an old one's - only goods it didn't have yet.
static func _stock_fresh(p: Dictionary) -> void:
	var fresh := bool(p.get("fresh", false))
	p.erase("fresh")
	var prod: Dictionary = p["produce"]
	var use: Dictionary = p["consume"]
	var stock: Dictionary = p["stock"]
	for c in prod.keys() + use.keys():
		if fresh or not stock.has(c):
			var more := float(prod.get(c, 0.0)) > float(use.get(c, 0.0))
			stock[c] = (START_SURPLUS if more else START_SHORT) * _jitter(int(p["seed"]), c)


static func _jitter(seed: int, c: String) -> float:
	return 0.7 + 0.6 * float(absi(hash("%d|%s" % [seed, c])) % 1000) / 1000.0


# --- The catalogue: every inhabited world's cities ---------------------------------------------------------------------

## The worlds that may have towns, the system you're in first, then its neighbours, then the rest.
static func _candidates() -> Array:
	var order: Array = [Galaxy.current_system]
	for nb in Galaxy.neighbors(Galaxy.current_system):
		order.append(nb)
	for sid in Galaxy.systems:
		if not sid in order:
			order.append(sid)
	var out: Array = []
	for sid in order:
		if not Galaxy.systems.has(sid):
			continue
		for rec in LATE.of("Cosmos").planet_records(str(sid)):
			if str(rec.get("type", "")) in NO_TOWNS:
				continue
			out.append([rec, str(sid)])
	return out


static func _catalogue_step(S: Dictionary) -> void:
	if LATE.busy():
		return   # (the world's code still coming in behind the title)
	var job: Array = S["job"]
	if not job.is_empty():
		if not Jobs.done(int(job[0])):
			return
		Jobs.wait(int(job[0]))
		S["job"] = []
		_ingest(S, job[1])
		return   # (the next worlds' shapes next frame: one or the other a frame)
	if not bool(S["todo_made"]):
		if Galaxy.systems.is_empty():
			return
		S["todo_made"] = true
		var cat: Dictionary = S["cat"]
		S["todo"] = _candidates().filter(func(t): return not cat.has(str(t[0].get("id", ""))))
	var todo: Array = S["todo"]
	var pending: Array = S["pending"]
	var made := 0
	while not todo.is_empty() and made < SHAPES_PER_FRAME and pending.size() < BATCH:
		var t: Array = todo.pop_front()
		var rec: Dictionary = t[0]
		var sid: String = t[1]
		var emp := Galaxy.owner_of(sid)
		if emp == "pirates":   # (no towns on a pirates' world - CosmosTown.sites: its ports shut)
			S["cat"][str(rec.get("id", ""))] = [emp, sid]
			for id in ports_on(str(rec.get("id", ""))):
				S["ports"][id]["closed"] = true
			continue
		var sh: Object = LATE.of("PlanetShape").of(rec, false)
		made += 1
		pending.append([sh, rec, emp, sid, sh.sea == 2])
	if not pending.is_empty() and (pending.size() >= BATCH or todo.is_empty()):
		var batch := pending.duplicate()
		pending.clear()
		var out := {}
		S["job"] = [Jobs.add(func(): _sites_job(batch, out), false, "city ports"), out]


## (A worker's) Each world's cities: {planet id: {emp, sid, rec, cold, cities [{index, name, seed, dir, pads}]}}.
static func _sites_job(batch: Array, out: Dictionary) -> void:
	for t: Array in batch:
		var rec: Dictionary = t[1]
		var sites: Array = LATE.of("CosmosTown").sites(t[0], rec, str(t[2]))
		out[str(rec.get("id", ""))] = {"emp": t[2], "sid": t[3], "rec": rec, "cold": t[4], "cities": _cities(sites)}


static func _cities(sites: Array) -> Array:
	var out: Array = []
	for i in sites.size():
		var s: Dictionary = sites[i]
		if str(s.get("kind", "")) != "city":
			continue
		out.append({"index": i, "name": str(s.get("name", "")), "seed": int(s.get("seed", 0)), "dir": s.get("dir", Vector3.FORWARD),
			"pads": maxi(1, (LATE.of("CosmosLandingField").pads_of(s) as Array).filter(func(q): return bool(q["big"])).size())})
	return out


## A world's sites worked out by the 3D side (CosmosPlanet): its ports made now if they're missing.
static func know_sites(rec: Dictionary, sites: Array, cold: bool) -> void:
	var pid := str(rec.get("id", ""))
	if pid == "" or Galaxy.systems.is_empty():
		return
	var sid := str(rec.get("system", Galaxy.current_system))
	var S := state()
	var emp := Galaxy.owner_of(sid)
	if (S["cat"] as Dictionary).get(pid, ["", ""])[0] == emp:
		return
	_ingest(S, {pid: {"emp": emp, "sid": sid, "rec": rec, "cold": cold, "cities": _cities(sites)}})


static func _ingest(S: Dictionary, out: Dictionary) -> void:
	if S != state():
		return   # (a job of a galaxy gone since)
	if not S.has("T"):
		S["T"] = _farm_tables()
	var T: Dictionary = S["T"]
	var P: Dictionary = S["ports"]
	var fresh: Array = []
	for pid in out:
		var e: Dictionary = out[pid]
		var emp := str(e["emp"])
		var sid := str(e["sid"])
		if Galaxy.owner_of(sid) != emp:
			(S["todo"] as Array).push_front([e["rec"], sid])   # (it changed hands meanwhile: again)
			continue
		S["cat"][pid] = [emp, sid]
		var rec: Dictionary = e["rec"]
		var ids: Array = []
		for c: Dictionary in e["cities"]:
			var id := "cp:%s:%d" % [pid, int(c["index"])]
			ids.append(id)
			var p: Dictionary = P.get(id, {})
			if p.is_empty():
				var d: Vector3 = c["dir"]
				p = {"id": id, "kind": KIND, "economy": "city", "planet": pid, "planet_name": str(rec.get("name", "")),
					"index": int(c["index"]), "system": sid, "seed": int(c["seed"]), "cold": bool(e["cold"]),
					"orbit": float(rec.get("orbit", 3000.0)), "phase": float(rec.get("phase", 0.0)), "moon_of": "",
					"off": Vector2(d.x, d.z) * float(rec.get("size", 500.0)) * 0.5,
					"stock": {}, "last": {}, "impact": {}, "consume": {}, "efficiency": 1.0, "health": 100.0, "fresh": true}
				P[id] = p
				fresh.append(id)
			p["city"] = str(c["name"])
			p["name"] = "%s Spaceport" % str(c["name"])
			p["empire"] = emp
			p["pads"] = int(c["pads"])
			p["closed"] = false
			p["produce"] = produce_of(emp, bool(p["cold"]), int(p["seed"]), T)
			p["pos"] = pos_of(p)
		S["by_planet"][pid] = ids
		var in_sys: Array = (S["by_sys"] as Dictionary).get_or_add(sid, [])
		for id in ids:
			if not id in in_sys:
				in_sys.append(id)
	var use: Dictionary = S.get("use", {})
	for id in fresh:
		var p: Dictionary = P[id]
		p["consume"] = use
		_stock_fresh(p)
		(S["queue"] as Array).append(id)   # (priced at its first tick - or when a trader or a page asks first: Galaxy's lazy cache)
	# (the plan again once the ports known have grown a tenth, or all are in: ~2 ms, never a batch's every frame)
	if P.size() >= int(S.get("plan_n", 0)) * 1.1 or ((S["todo"] as Array).is_empty() and (S["pending"] as Array).is_empty()):
		_replan(S)


## Worlds whose systems changed hands catalogued again (their cities' names are the new owner's; a pirates' world's
## ports shut).
static func _owner_check(S: Dictionary) -> void:
	if LATE.busy():
		return
	var cat: Dictionary = S["cat"]
	for pid in cat.keys():
		var sid := str(cat[pid][1])
		if Galaxy.owner_of(sid) == str(cat[pid][0]):
			continue
		cat.erase(pid)
		for rec in LATE.of("Cosmos").planet_records(sid):
			if str(rec.get("id", "")) == str(pid):
				(S["todo"] as Array).push_front([rec, sid])
				break


# --- The traders at a port (Galaxy's _arrive calls arrived) -----------------------------------------------------------

## A trader down at a city's field (from market `came`): a pad of its own (the lowest free - 0: none, holding), when
## it came, its next load bought now (so the loaders can carry it aboard) and its stay by the containers its loaders carry.
static func arrived(r: Dictionary, p: Dictionary, came := "") -> void:
	var id := str(p["id"])
	var tid := str(r.get("id", ""))
	r["cp_at"] = Galaxy.time
	r["cp_from"] = came
	r["cp_pad"] = _free_pad(id, int(p.get("pads", 1)), tid, int(r.get("cp_pad_want", r.get("cp_due_pad", 0))))
	r.erase("cp_pad_want")
	r.erase("cp_due_pad")
	(state()["docked"] as Dictionary).get_or_add(id, {})[tid] = true
	r["wait"] = TURN_BASE + TURN_PER_CONTAINER * _count(_boxes(r.get("unload", {})))
	r["cp_plan"] = true
	(state()["to_plan"] as Array).append(tid)
	index_dirty()


## The traders landed at a city's field: their next loads bought, `n` at most (a frame's: one - planning a run prices
## the markets round it; several in one frame were a spike) - their stays lengthened by the containers they load.
static func plan_pending(n := 1) -> void:
	var q: Array = state()["to_plan"]
	while n > 0 and not q.is_empty():
		var r: Dictionary = Galaxy.traders.get(q.pop_front(), {})
		if r.is_empty() or not r.get("cp_plan", false):
			continue
		r.erase("cp_plan")
		var p := port(str(r.get("station", "")))
		if r["state"] != "docked" or p.is_empty() or r.has("planned"):
			continue
		r["planned"] = Galaxy._buy_load(r, p)
		r["wait"] = float(r["wait"]) + TURN_PER_CONTAINER * _count(_boxes(r.get("load", {})))
		n -= 1


## Trader `tid` landed at a city's field: its next load bought now if it isn't yet (plan_pending's, for the one the 3D
## side's loaders serve) - {unload: {good: units}, load: {good: units}} ({} not docked at a port).
static func plan_now(tid: String) -> Dictionary:
	var r: Dictionary = Galaxy.traders.get(tid, {})
	if r.is_empty() or r.get("state", "") != "docked" or port(str(r.get("station", ""))).is_empty():
		return {}
	if r.get("cp_plan", false) and not r.has("planned"):
		r.erase("cp_plan")
		r["planned"] = Galaxy._buy_load(r, port(str(r["station"])))
		r["wait"] = float(r["wait"]) + TURN_PER_CONTAINER * _count(_boxes(r.get("load", {})))
	return Galaxy.plan_load(tid)


## The traders' index to be made again (one set off for a port, one landed).
static func index_dirty() -> void:
	state()["index_t"] = -1.0


## A trader lifting off from a port: its pad free.
static func left(r: Dictionary, id: String) -> void:
	var d: Dictionary = (state()["docked"] as Dictionary).get(id, {})
	d.erase(str(r.get("id", "")))
	r.erase("cp_pad")


static func _free_pad(id: String, pads: int, except := "", want := 0) -> int:
	var taken := {}
	var d: Dictionary = (state()["docked"] as Dictionary).get(id, {})
	for tid in d.keys():
		var r: Dictionary = Galaxy.traders.get(tid, {})
		if r.get("state", "") != "docked" or str(r.get("station", "")) != id:
			d.erase(tid)   # (gone, or moved on unseen)
		elif str(tid) != except:
			taken[int(r.get("cp_pad", 0))] = true
	if want >= 1 and want <= pads and not taken.has(want):
		return want   # (the pad it was due on - the 3D side's ship came down on it)
	for k in range(1, pads + 1):
		if not taken.has(k):
			return k
	return 0


## The traders at or bound for each port: {port id: [trader ids]} - made again when asked (schedule) at most twice a
## second, or after a trader set off for a port or landed at one; the docked ones' sets (_free_pad's) made up from it
## too (after a load).
static func _index() -> Dictionary:
	var S := state()
	var t := float(S["index_t"])
	var now := Time.get_ticks_msec() / 1000.0
	if t >= 0.0 and now >= t and now - t < 0.5:
		return S["index"]
	var P: Dictionary = S["ports"]
	var docked: Dictionary = S["docked"]
	var idx := {}
	for tid in Galaxy.traders:
		var r: Dictionary = Galaxy.traders[tid]
		var at := str(r.get("station", "")) if r.get("state", "") == "docked" else str(r.get("dest", ""))
		if P.has(at):
			idx.get_or_add(at, []).append(tid)
			if r.get("state", "") == "docked":
				docked.get_or_add(at, {})[str(tid)] = true
	S["index"] = idx
	S["index_t"] = now
	return idx


## s a travelling trader has to go (its legs' rest, at the traders' speed).
static func eta(r: Dictionary) -> float:
	var px := 0.0
	var legs: Array = r.get("legs", [])
	for i in legs.size():
		var leg: Dictionary = legs[i]
		var len := Vector2(leg["from"][0], leg["from"][1]).distance_to(Vector2(leg["to"][0], leg["to"][1])) + float(leg.get("pad", 0.0))
		px += len * (1.0 - clampf(float(r.get("t", 0.0)), 0.0, 1.0) if i == 0 else 1.0)
	return px / Galaxy.TRADER_SPEED


static func _boxes(m: Dictionary) -> Dictionary:
	var out := {}
	for c in m:
		if int(m[c]) > 0:
			out[c] = containers(int(m[c]))
	return out


static func _count(m: Dictionary) -> int:
	var n := 0
	for c in m:
		n += int(m[c])
	return n


static func schedule(id: String, horizon := 900.0) -> Array:
	var p := port(id)
	if p.is_empty():
		return []
	var pads := int(p.get("pads", 1))
	var docked: Array = []
	var due: Array = []
	for tid in _index().get(id, []):
		var r: Dictionary = Galaxy.traders.get(tid, {})
		if r.is_empty():
			continue
		if r["state"] == "docked" and str(r["station"]) == id:
			docked.append(r)
		elif r["state"] == "travel" and str(r.get("dest", "")) == id:
			var e := eta(r)
			if e <= horizon:
				due.append([e, r])
	docked.sort_custom(func(a, b): return float(a.get("cp_at", 0.0)) < float(b.get("cp_at", 0.0)))
	var free_at := {}   # pad -> s till it's free
	for k in range(1, pads + 1):
		free_at[k] = 0.0
	var out: Array = []
	var used := {}
	for r: Dictionary in docked:   # (one holding over the field, or on a pad taken twice: the first that's free now)
		var pad := int(r.get("cp_pad", 0))
		if pad < 1 or pad > pads or used.has(pad):
			pad = 0
			for k in range(1, pads + 1):
				if not used.has(k):
					pad = k
					break
			r["cp_pad"] = pad
		if pad > 0:
			used[pad] = true
		var leave := maxf(0.0, float(r.get("wait", 0.0)))
		if pad > 0:
			free_at[pad] = leave
		var un: Dictionary = r.get("unload", {})
		var ld: Dictionary = r.get("load", {})
		out.append(_ship(r, "docked", pad, 0.0, leave, str(r.get("cp_from", "")), str((r.get("planned", {}) as Dictionary).get("dest", "")), un, ld))
	due.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	for d: Array in due:
		var r: Dictionary = d[1]
		var e := float(d[0])
		var best := 1
		for k in range(1, pads + 1):
			if float(free_at[k]) < float(free_at[best]):
				best = k
		var want := int(r.get("cp_pad_want", 0))   # (the pad the 3D side's ship is coming down on)
		if want >= 1 and want <= pads:
			best = want
		var land := maxf(e, float(free_at[best]))
		var cargo: Dictionary = r.get("cargo", {})
		var turn: float = TURN_BASE + TURN_PER_CONTAINER * _count(_boxes(cargo)) * 2   # (its containers off, as many on)
		free_at[best] = land + turn
		r["cp_due_pad"] = best   # (the pad it lands on - arrived takes it, free)
		var s := _ship(r, "due", best, e, land + turn, str(r.get("station", "")), "", cargo, {})
		s["holding"] = land > e + 0.01
		out.append(s)
	return out


static func _ship(r: Dictionary, st: String, pad: int, e: float, leave: float, from: String, to: String, un: Dictionary, ld: Dictionary) -> Dictionary:
	var ub := _boxes(un)
	var lb := _boxes(ld)
	return {"trader": str(r.get("id", "")), "name": str(r.get("name", "")), "empire": str(r.get("empire", "")),
		"design": str(r.get("type", "")), "role": str(r.get("role", "trader")), "state": st, "pad": pad, "eta": e,
		"leave": leave, "from": from, "to": to, "unload": ub, "load": lb, "unload_units": un.duplicate(),
		"load_units": ld.duplicate(), "containers_in": _count(ub), "containers_out": _count(lb)}


static func view(planet_id: String, city: String, horizon := 900.0) -> Dictionary:
	var id := port_id(planet_id, city)
	if id == "":
		return {}
	var p := port(id)
	var row: Dictionary = Galaxy.price_cache.get(id, {})
	if row.is_empty():
		Galaxy.cache_prices(id)
		row = Galaxy.price_cache.get(id, {})
	var stock := {}
	var boxes := {}
	var prices := {}
	for c in p["stock"]:
		var u := int(float(p["stock"][c]))
		stock[c] = u
		boxes[c] = u / UNITS
		if row.has(c):
			prices[c] = [int(row[c][0]), int(row[c][1])]
	return {"id": id, "name": str(p["name"]), "city": str(p["city"]), "planet": planet_id, "system": str(p["system"]),
		"empire": str(p["empire"]), "pads": int(p["pads"]), "closed": bool(p.get("closed", false)),
		"efficiency": float(p.get("efficiency", 1.0)), "stock": stock, "containers": boxes, "prices": prices,
		"makes": (p["produce"] as Dictionary).keys(), "uses": (p["consume"] as Dictionary).keys(),
		"ships": schedule(id, horizon)}


# --- Saves -------------------------------------------------------------------------------------------------------------

## {ports: {id: {its own fields: where it is, what it has}}, cat: {planet id: [empire, system]}} (JSON-safe).
static func save_data() -> Dictionary:
	var S := state()
	var out := {}
	for id in S["ports"]:
		var p: Dictionary = S["ports"][id]
		var off: Vector2 = p["off"]
		out[id] = {"planet": p["planet"], "planet_name": p["planet_name"], "index": p["index"], "system": p["system"],
			"seed": p["seed"], "cold": p["cold"], "orbit": p["orbit"], "phase": p["phase"], "off": [off.x, off.y],
			"city": p["city"], "empire": p["empire"], "pads": p["pads"], "closed": p.get("closed", false),
			"stock": p["stock"], "impact": p.get("impact", {})}
	return {"ports": out, "cat": S["cat"]}


## A save's ports back (an older save without them: none - the catalogue makes them).
static func load_data(d: Dictionary) -> void:
	reset()
	var S := state()
	var T := _farm_tables()
	var P: Dictionary = S["ports"]
	for id in d.get("ports", {}):
		var e: Dictionary = d["ports"][id]
		var sid := str(e.get("system", ""))
		if not Galaxy.systems.has(sid):
			continue
		var off: Array = e.get("off", [0.0, 0.0])
		var p := {"id": str(id), "kind": KIND, "economy": "city", "planet": str(e.get("planet", "")),
			"planet_name": str(e.get("planet_name", "")), "index": int(e.get("index", 0)), "system": sid,
			"seed": int(e.get("seed", 0)), "cold": bool(e.get("cold", false)), "orbit": float(e.get("orbit", 3000.0)),
			"phase": float(e.get("phase", 0.0)), "moon_of": "", "off": Vector2(float(off[0]), float(off[1])),
			"city": str(e.get("city", "")), "name": "%s Spaceport" % str(e.get("city", "")), "empire": str(e.get("empire", "")),
			"pads": clampi(int(e.get("pads", 3)), 1, BIG_PADS), "closed": bool(e.get("closed", false)), "stock": {}, "last": {}, "impact": {},
			"consume": {}, "efficiency": 1.0, "health": 100.0}
		for c in e.get("stock", {}):
			p["stock"][str(c)] = float(e["stock"][c])
		for c in e.get("impact", {}):
			p["impact"][str(c)] = float(e["impact"][c])
		p["produce"] = produce_of(str(p["empire"]), bool(p["cold"]), int(p["seed"]), T)
		p["pos"] = pos_of(p)
		P[str(id)] = p
		(S["by_planet"] as Dictionary).get_or_add(p["planet"], []).append(str(id))
		(S["by_sys"] as Dictionary).get_or_add(sid, []).append(str(id))
	for pid in d.get("cat", {}):
		var c: Array = d["cat"][pid]
		S["cat"][str(pid)] = [str(c[0]), str(c[1])]
	for pid in S["by_planet"]:   # (in site order)
		(S["by_planet"][pid] as Array).sort_custom(func(a, b): return int(P[a]["index"]) < int(P[b]["index"]))
	_replan(S)
	for id in P:
		Galaxy.cache_prices(str(id))


# --- Now, at once (tests, tools) ---------------------------------------------------------------------------------------

## Every world catalogued here and now, every port priced (a test's: ~3 s) - the game does it a few worlds a frame.
static func build_now() -> void:
	var S := state()
	var guard := 0
	while not ready() and guard < 100000:
		guard += 1
		var job: Array = S["job"]
		if not job.is_empty():
			Jobs.wait(int(job[0]))
			S["job"] = []
			_ingest(S, job[1])
			continue
		_catalogue_step(S)
	for id in S["ports"]:
		Galaxy.cache_prices(str(id))
