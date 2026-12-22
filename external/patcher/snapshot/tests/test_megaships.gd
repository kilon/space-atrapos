extends TestCase
## The megaships (scripts/sim/megaships.gd, scripts/world/space/megaship.gd, mega_fleet.gd, mega_city.gd): one to
## each empire's system with worlds to sail between - a station in every way, sailing from world to world (low over
## a town, its keel in a gas giant's clouds), its escorts, its whales, its city decks reached by a lift from its ports.

const MS := "res://scripts/sim/megaships.gd"
const FLEET := "res://scripts/world/space/mega_fleet.gd"
const CITY := "res://scripts/world/space/mega_city.gd"
const SHIP := "res://scripts/world/space/megaship.gd"
var _old_system := ""
var _old_time := 0.0


func setup() -> void:
	_old_system = Galaxy.current_system
	_old_time = Galaxy.time
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)
	Cosmos.arrive_from = ""


func teardown() -> void:
	Galaxy.current_system = _old_system
	Galaxy.time = _old_time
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


## The first galaxy time from `t` its leg is `want` (a hold over a world whose kind is `kind`: "rocky" with towns, "gas").
func _time_over(c: Cosmos, kind: String, t := 0.0) -> float:
	var MSs = load(MS)
	for i in 400:
		var tt := t + i * 120.0
		var L: Dictionary = MSs.leg(c.system_id, tt)
		if not bool(L["hold"]) or float(L["k"]) > 0.5:
			continue
		for p: CosmosPlanet in c.planets:
			if str(p.rec["id"]) == str(L["from"]) and p.shape.kind == ("gas" if kind == "gas" else "rocky") and (kind == "gas" or not p.towns.is_empty()):
				return tt
	return -1.0


func test_records_and_their_way() -> void:
	var MSs = load(MS)
	var st: Dictionary = MSs.record("atrapos")
	check(not st.is_empty(), "the home system has one")
	check_eq(str(st.get("empire", "")), "minoa", "its empire's")
	check(str(st["name"]) in MSs.NAMES["minoa"], "a Minoan ship's name (%s)" % st.get("name", ""))
	check(Galaxy.stations.has(str(st["id"])), "a station of the economy's (its market, its stock)")
	check(not Galaxy.system("atrapos")["stations"].has(st["id"]), "not built where the system's stations stand")
	check(Galaxy.ECONOMIES.has(str(st["economy"])), "an economy of the game's")
	var pirate := ""
	for sid in Galaxy.systems:
		if Galaxy.owner_of(sid) == "pirates":
			pirate = sid
	if pirate != "":
		check(MSs.record(pirate).is_empty(), "none in the pirates' systems")
	var ids: Array = MSs.route("atrapos")
	check_eq(ids.size(), Galaxy.system_planets("atrapos").size(), "its way round every world")
	var holds := 0
	var travels := 0
	var seen := {}
	for i in 200:
		var L: Dictionary = MSs.leg("atrapos", i * 97.0)
		check_eq(L, MSs.leg("atrapos", i * 97.0), "where it is: the time's (nothing saved)")
		if bool(L["hold"]):
			holds += 1
			seen[L["from"]] = true
		else:
			travels += 1
	check(holds > 0 and travels > 0, "over worlds and between them (%d / %d)" % [holds, travels])
	check_eq(seen.size(), ids.size(), "over each world in turn")


func test_the_city_walked() -> void:
	var C = load(CITY)
	var P: Dictionary = C.plan(77)
	var city: Node3D = C.new()
	city._walk = P["walk"]
	city._blocks = P["blocks"]
	city._boxes = P["boxes"]
	check(P["seats"].size() >= 40, "seats at its windows and on its benches (%d)" % P["seats"].size())
	check(P["stands"].size() >= 20, "places in its homes and shops (%d)" % P["stands"].size())
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	city._rng = rng
	var off := 0
	for a in ["P", "W", "E"]:
		for i in 60:
			var q: Vector3 = city._lane_point(a)
			if city.confine(q, 0.45).distance_to(q) > 0.05:
				off += 1
	check_eq(off, 0, "its walking lanes clear (walkable, nothing in the way)")
	for a in ["P", "W", "E"]:   # (the ways between: every turn on its floor)
		for b in ["P", "W", "E"]:
			var way: Array = city._way(city._lane_point(a), a, city._lane_point(b), b)
			for q: Vector3 in way:
				check(city.confine(q, 0.3).distance_to(q) < 0.05, "%s -> %s through %s" % [a, b, q])
	check(city.confine(C.LIFT, 0.45).distance_to(C.LIFT) < 0.6, "its lift's cabin walked into")
	check(city.in_lift(C.LIFT) and not city.in_lift(C.ARRIVE), "out of the lift where you arrive")
	check(city.ceiling_y(Vector3(0, 0, 40)) >= 16.0, "the promenade high")
	check(city.ceiling_y(Vector3(-50, 0, 40)) >= 8.5, "the lounges' windows tall")
	var out: Array = C.build(77)
	check((out[0] as Array)[Mesh.ARRAY_VERTEX].size() > 20000, "its mesh: rooms, furniture, trees (%d vertices)" % (out[0] as Array)[Mesh.ARRAY_VERTEX].size())
	city.free()


func test_high_over_a_town() -> void:
	var c: Cosmos = await _cosmos()
	var f: Node = load(FLEET).of(c)
	f.ensure()
	var m: Node3D = f.mega()
	check(m != null and m in c.stations, "the megaship: one of its stations")
	if m == null:
		c.queue_free()
		return
	check(m.reach >= 700.0 and m.pads.size() >= 8, "big, its pads (%d) on its flight decks" % m.pads.size())
	var t := _time_over(c, "rocky")
	check(t >= 0.0, "it holds over a town some time")
	Galaxy.time = t
	await _frames(3)
	var L: Dictionary = load(MS).leg(c.system_id, t)
	var pl: CosmosPlanet = f._planet(str(L["from"]))
	var town: Dictionary = pl.towns[posmod(int(L["n"]), pl.towns.size())]
	var ground: Vector3 = pl.to_global((town["dir"] as Vector3) * (pl.radius + float(town["h"])))
	var up := (ground - pl.global_position).normalized()
	var to: Vector3 = m.global_position - ground
	var high := to.dot(up)
	check(high > 8200.0 and high < 11000.0, "well up over it, never close (%.0f m)" % high)
	var aside: float = (to - up * high).length()
	check(aside > 400.0 and aside < 4500.0, "beside it: its landing field clear (%.0f m)" % aside)
	var near_end: Vector3 = m.global_position + m.global_basis.z * 2500.0 - ground
	var far_end: Vector3 = m.global_position - m.global_basis.z * 2500.0 - ground
	var across := rad_to_deg(near_end.angle_to(far_end))
	check(across > 20.0, "a great ship in its sky from the town (%.0f degrees end to end)" % across)
	check(m.global_basis.y.dot(up) > 0.95, "level over it")
	for k in 25:   # (never into the ground: its belly over every hill under it)
		var o: Vector3 = m.global_basis.x * (k % 5 - 2) * 240.0 + m.global_basis.z * (k / 5 - 2) * 1250.0
		var p: Vector3 = m.global_position + o - m.global_basis.y * float(m.get_script().B)
		var d: Vector3 = p - pl.global_position
		check(d.length() - pl.radius > pl.shape.height(pl.global_basis.inverse() * d.normalized()) + 7500.0, "clear of the ground under it")
	c.queue_free()
	await _frames(2)


## All the way round its route, not only where it stops: no part of it near any world (it used to sail past them low, and through some).
func test_never_near_a_world_on_its_way() -> void:
	var c: Cosmos = await _cosmos()
	var f: Node = load(FLEET).of(c)
	f.ensure()
	var MSs = load(MS)
	var near := INF
	var fastest := 0.0
	for n in (MSs.route(c.system_id) as Array).size():
		Galaxy.time = n * float(MSs.LEG)
		await _frames(4)
		var was := Vector3.INF
		for k in 97:
			f.s["shift"] = k * 5.0
			var T: Transform3D = f._target()
			if was != Vector3.INF:
				fastest = maxf(fastest, was.distance_to(T.origin) / 5.0)
			was = T.origin
			for p: CosmosPlanet in c.planets:
				var q := Geometry3D.get_closest_point_to_segment(p.global_position, T.origin - T.basis.z * 2500.0, T.origin + T.basis.z * 2500.0)
				near = minf(near, q.distance_to(p.global_position) - p.radius - 330.0)
	check(near > 4000.0, "its nearest to any world, prow to stern: %.0f m" % near)
	check(fastest < 2500.0, "never leaping on its way: %.0f m/s at most" % fastest)
	c.queue_free()
	await _frames(2)


func test_over_a_gas_giant_and_carrying_you() -> void:
	var c: Cosmos = await _cosmos()
	var f: Node = load(FLEET).of(c)
	f.ensure()
	var m: Node3D = f.mega()
	var t := _time_over(c, "gas")
	check(t >= 0.0, "it holds in a gas giant's cloud tops some time")
	if t >= 0.0:
		Galaxy.time = t
		await _frames(3)
		var L: Dictionary = load(MS).leg(c.system_id, t)
		var g: CosmosPlanet = f._planet(str(L["from"]))
		var r := m.global_position.distance_to(g.global_position)
		var keel: float = r - g.radius - float(load(SHIP).B)
		check(keel > 7000.0 and keel < 9500.0, "over the clouds, clear of them (%.0f m)" % keel)
	# Docked in its port: carried with it as it sails.
	var tt: float = t + float(load(MS).HOLD) + 40.0 if t >= 0.0 else 600.0
	Galaxy.time = tt
	await _frames(2)
	c._enter_hangar(m)
	await _frames(2)
	var rel: Vector3 = m.to_local(c.ship.global_position)
	var was: Vector3 = m.global_position
	for i in 10:
		Galaxy.time += 1.5
		await tree.process_frame
	check(m.global_position.distance_to(was) > 100.0, "it sails on (%.0f m)" % m.global_position.distance_to(was))
	check(m.to_local(c.ship.global_position).distance_to(rel) < 1.0, "your docked ship with it (%.2f m off)" % m.to_local(c.ship.global_position).distance_to(rel))
	# Down the ramp, along the concourse to the lift: up to its city - and back down.
	c.disembark()
	await _frames(3)
	var h: CosmosHangar = c.hangar
	check(h != null and h.station == m and c.walker.deck == h, "on foot in its port")
	var lift_at: Vector3 = f.port_lift(h)
	check(h.inside(lift_at, 0.45).distance_to(lift_at) < 0.5, "its lift's door on the concourse's floor")
	var city: Node3D = m.get_node("City")
	var t0 := Time.get_ticks_msec()
	while not city.built and Time.get_ticks_msec() - t0 < patience(8000):
		await tree.process_frame
	c.walker.global_position = h.to_global(lift_at)
	c.walker.set_deck(h)
	t0 = Time.get_ticks_msec()
	while c.walker.deck != city and Time.get_ticks_msec() - t0 < patience(5000):
		await tree.process_frame
	check(c.walker.deck == city, "up the lift into its city")
	check(c.in_port(), "its city lit as indoors")
	c.walker.global_position = city.to_global(load(CITY).LIFT)
	c.walker.set_deck(city)
	t0 = Time.get_ticks_msec()
	while c.walker.deck == city and Time.get_ticks_msec() - t0 < patience(5000):
		await tree.process_frame
	check(c.walker.deck == c.hangar and c.hangar.station == m, "down again to its ports")
	c.queue_free()
	await _frames(2)


func test_escorts_and_whales() -> void:
	var c: Cosmos = await _cosmos()
	var f: Node = load(FLEET).of(c)
	f.ensure()
	var m: Node3D = f.mega()
	c.ship.global_position = m.global_position + m.global_basis.y * 2500.0
	var t0 := Time.get_ticks_msec()
	while (f.s.get("escorts", []) as Array).size() < f.SLOTS.size() and Time.get_ticks_msec() - t0 < patience(20000):
		f.s["esc_t"] = 0.0
		await tree.process_frame
	var esc: Array = f.s.get("escorts", [])
	check_eq(esc.size(), f.SLOTS.size(), "its escorts round it")
	for i in 30:
		await tree.process_frame
	for x in esc:
		check(x.traffic == f and x.faction == str(m.record["empire"]), "its empire's warships, flown by its fleet")
	var pz := CosmosNpcShip.new()
	pz.setup("pirate", c, 9, "pirates")
	c.world.add_child(pz)
	pz.global_position = m.global_position + m.global_basis.x * 3000.0
	c.npc_ships.append(pz)
	f.s["foe_t"] = 0.0
	var before := {}
	for x in esc:
		before[x] = x.global_position.distance_to(pz.global_position)
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 2500:
		await tree.process_frame
	var near := 0
	for x in esc:
		if is_instance_valid(x) and is_instance_valid(pz) and (x.global_position.distance_to(pz.global_position) < float(before[x]) - 50.0 or pz.dead):
			near += 1
	check(near >= 3, "a raider near it: its escorts go for it (%d)" % near)
	t0 = Time.get_ticks_msec()
	var whales := 0
	while Time.get_ticks_msec() - t0 < patience(20000):
		whales = 0
		for w in f.s.get("whales", []):
			if w["node"] != null:
				whales += 1
		if whales == f.WHALES.size():
			break
		await tree.process_frame
	check_eq(whales, f.WHALES.size(), "its pod of space whales with it")
	await _frames(2)
	for w in f.s.get("whales", []):   # (whale-sized: hundreds of metres, kept so as they swim)
		if w["node"] != null:
			var sz: float = (w["node"] as Node3D).global_basis.get_scale().x
			check(sz > 200.0, "a whale %.0f m long" % sz)
	c.queue_free()
	await _frames(2)
