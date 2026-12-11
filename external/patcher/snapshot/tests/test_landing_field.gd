extends TestCase
## The towns' landing pads (CosmosLandingField): a city's pads, the ships that come
## down on them and lift off on their schedule, their pilots down the ramp into the
## town and back, a ride asked of one (stations, systems, their prices, the fee
## taken) flown end to end - to a station, by hyperdrive to another star - and a save mid-stay.

var _old_system := ""
var LF: GDScript


func setup() -> void:
	_old_system = Galaxy.current_system
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)
	Cosmos.arrive_from = ""
	LF = load("res://scripts/world/life/cosmos_landing_field.gd")


func teardown() -> void:
	Galaxy.current_system = _old_system
	Cosmos.arrive_from = ""
	LF.test_busy = -1.0
	CosmosGame.extra.erase("pads_taken")


func _cosmos() -> Cosmos:
	Galaxy.current_system = "atrapos"
	var c: Cosmos = load(Cosmos.SCENE).instantiate()
	tree.root.add_child(c)
	var t0 := Time.get_ticks_msec()
	while not c.build_settled() and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
	return c


func _frames(n: int) -> void:
	for i in n:
		await tree.process_frame


## The first world with a city: [planet index, its site].
func _city(c: Cosmos) -> Array:
	for k in c.planets.size():
		for s in c.planets[k].towns:
			if str(s["kind"]) == "city":
				return [k, s]
	return []


## On foot by the city's landing field, its town built: the town.
func _at_field(c: Cosmos, k: int, site: Dictionary) -> CosmosTown:
	var pl: CosmosPlanet = c.planets[k]
	var xf := CosmosTown.frame(site, pl.radius)
	c.warp_to(k, 30.0, 0.0, 0.0, pl.dir_world((xf * Vector3(123, 0, 0)).normalized()))
	c._towns_tick()
	var t: CosmosTown = null
	for x in c._towns[pl]:
		if x != null and x.site == site:
			t = x
	for i in patience(6000):   # (a wait: longer under load)
		if t.poll():
			break
		await tree.process_frame
	c.land()
	for i in 200:
		c.ship._process(1.0 / 30.0)
	c.disembark()
	for i in 6:
		c._towns_tick()
	return t


## The galaxy's clock set (the worlds moved to it).
func _clock(c: Cosmos, time: float) -> void:
	Galaxy.time = time
	c._orbit_tick(1.0 / 60.0)


func _hull_ready(sl: Dictionary) -> void:
	var t0 := Time.get_ticks_msec()
	while not (CosmosHull.ready_design(str(sl["design"])) if sl.has("design") else CosmosHull.ready(str(sl["hull"]), str(sl["empire"]))) and Time.get_ticks_msec() - t0 < patience(20000):
		await tree.process_frame


func test_cities_have_pads() -> void:
	var cities := 0
	var c := await _cosmos()
	for pl: CosmosPlanet in c.planets:
		for s in pl.towns:
			var pads: Array = LF.pads_of(s)
			var lay := CosmosTown.layout(str(s["kind"]))
			var port: Vector3 = lay["port"]
			if str(s["kind"]) == "city":
				cities += 1
				check(pads.size() >= 3 and pads.size() <= 6, "%s: a city's 3-6 pads (%d)" % [s["name"], pads.size()])
				check(pads.filter(func(p): return p["big"]).size() >= 2, "%s: big pads for the shuttles" % s["name"])
			else:
				check(pads.size() <= 1, "%s: a village's 0-1 pads (%d)" % [s["name"], pads.size()])
			for i in pads.size():
				var a: Dictionary = pads[i]
				var ra := Rect2(Vector2(a["at"].x, a["at"].z) - a["size"] * 0.5, a["size"])
				var far := Vector2(absf(ra.position.x) + ra.size.x, maxf(absf(ra.position.y), absf(ra.end.y))).length()
				check(far < float(s["r"]), "%s pad %d on its levelled ground (%.0f of %.0f m)" % [s["name"], a["id"], far, s["r"]])
				check(ra.position.x > float(lay["half"]), "%s pad %d out of the town's square" % [s["name"], a["id"]])
				var field := Rect2(Vector2(port.x - 34.0, -35.6 - 0.5), Vector2(70.0, 72.2))
				check(not ra.intersects(field), "%s pad %d clear of the field's stone, its lamps and its middle (a ride's landing)" % [s["name"], a["id"]])
				if a["big"]:
					var sh := CosmosHull.size_of("shuttle", str(s["empire"])) * 22.0
					check(ra.size.x >= sh + 3.0, "a shuttle's length on it (%.0f of %.0f m)" % [ra.size.x, sh])
				for j in range(i + 1, pads.size()):
					var b: Dictionary = pads[j]
					var rb := Rect2(Vector2(b["at"].x, b["at"].z) - b["size"] * 0.5, b["size"])
					check(not ra.grow(0.5).intersects(rb), "pads %d and %d apart" % [a["id"], b["id"]])
	check(cities >= 1, "a city in the home system")
	var e := _city(c)
	var t: CosmosTown = await _at_field(c, e[0], e[1])
	var lf = LF.of(c)
	for i in patience(200):   # (a wait: longer under load)
		lf._meshes()
		if t.has_node("LandingField"):
			break
		await tree.process_frame
	check(t.has_node("LandingField"), "its pads' meshes put in the town")
	var node := t.get_node_or_null("LandingField")
	if node:
		check(node.get_node("Pads").mesh.get_surface_count() == 1 and node.get_node("Lamps").mesh.get_surface_count() == 1, "one mesh of pads, one of lamps")
	var p: Dictionary = LF.pads_of(t.site)[0]
	var on: Vector3 = p["at"] + Vector3(2.0, 0.0, 1.0)
	check(absf(t.floor_top(Vector3(on.x, 0.05, on.z)) - LF.DECK) < 0.01, "a pad's deck walked on (%.2f m)" % t.floor_top(Vector3(on.x, 0.05, on.z)))
	var tw = LF.tower_of(t.site)
	check(tw != null, "the field's control tower")
	if tw != null:   # (a city's: its spaceport's - town_spaceport.gd, made beside the pads)
		for i in patience(400):
			lf._meshes()
			var sp := t.get_node_or_null("Spaceport")
			if sp:
				sp._process(1.0)
				if (sp.get("st") as Dictionary).has("solids_of"):
					break
			await tree.process_frame
		var pushed := t.push((tw as Vector3) + Vector3(0.0, 20.0, 1.9), 0.4)
		check(pushed.length() > 0.2, "the tower solid (pushed %.2f m)" % pushed.length())
	TownLamps.test_night = 1.0
	t.set_lit(1.0)
	lf._meshes()
	if node:
		check(float(node.get_meta("lit", 0.0)) > 0.99, "its lamps lit by night")
	TownLamps.test_night = -1.0
	c.queue_free()
	await _frames(2)


## A ship comes down on its pad (from the sky, slowing, onto it), its pilot walks
## down the ramp into the town and back up it when its time's up; it lifts off and
## is gone - the pad free again. None comes down on a pad your ship is on.
func test_ship_lands_pilot_ashore_and_back_takes_off() -> void:
	var c := await _cosmos()
	LF.test_busy = 1.0
	var e := _city(c)
	var pl: CosmosPlanet = c.planets[e[0]]
	var site: Dictionary = e[1]
	var p: Dictionary = LF.pads_of(site)[0]
	var key: String = LF.key_of(pl, site, p)
	var sl: Dictionary = LF.next_busy(key, p, Galaxy.time + 5.0, str(site["empire"]))
	check(not sl.is_empty(), "its next round")
	_clock(c, float(sl["arrive"]) - 1.0)
	var t: CosmosTown = await _at_field(c, e[0], site)
	await _hull_ready(sl)
	var lf = LF.of(c)
	Galaxy.time = float(sl["arrive"]) + 0.5
	lf.tick()
	check(lf.live.has(key), "a ship on its way to the pad")
	if not lf.live.has(key):
		c.queue_free()
		return
	var r: Dictionary = lf.live[key]
	var s: CosmosNpcShip = r["ship"]
	var deck: Transform3D = t.global_transform * LF.pad_frame(p)
	var rest: Vector3 = deck.origin + deck.basis.y * s.rest_height()
	check(s.global_position.distance_to(rest) > 800.0, "coming in from the sky (%.0f m off)" % s.global_position.distance_to(rest))
	check(c.npc_ships.has(s), "one of the system's ships")
	var dt := 1.0 / 30.0
	var lowest := INF
	var steps := 0
	while r["state"] == "in" and steps < 2000:
		Galaxy.time += dt
		s._process(dt)
		steps += 1
		lowest = minf(lowest, (s.global_position - rest).dot(deck.basis.y))
	check_eq(r["state"], "down", "down on the pad")
	check(s.global_position.distance_to(rest) < 0.05 and s.global_basis.y.dot(deck.basis.y) > 0.999, "on its deck, level (%.2f m)" % s.global_position.distance_to(rest))
	check(lowest > -0.05, "never through it (%.2f m)" % lowest)
	check(s._gear_k > 0.99, "on its legs")
	lf.tick()
	check_eq(c.npc_ships.filter(func(y): return is_instance_valid(y) and str(y.get_meta("field_key", "")) == key).size(), 1, "no second ship on it")
	# Its pilot: down the ramp into the town.
	var x: CosmosNpc = null
	var on_ramp := false
	var max_step := 0.0
	var last := Vector3.INF
	var ashore_at := -1
	for k in 4000:
		Galaxy.time += dt
		s._process(dt)
		if k % 8 == 0:
			lf.tick()
		x = r["pilot"] if is_instance_valid(r["pilot"]) else null
		if x == null:
			continue
		x._process(dt)
		var l := s.to_local(x.global_position)
		if x._off == 1 and l.y < -0.3 and l.y > -s.rest_height() + 0.2:
			on_ramp = true
		if last != Vector3.INF:
			max_step = maxf(max_step, x.global_position.distance_to(last))
		last = x.global_position
		if x._off == 2 and ashore_at < 0:
			ashore_at = k
		if ashore_at > 0 and k > ashore_at + 200 and t.to_local(x.global_position).distance_to(x.stay_at) < 1.0:
			break
	check(x != null, "its pilot out")
	if x == null:
		c.queue_free()
		return
	check(on_ramp, "down its ramp")
	check(max_step < CosmosNpc.CREW_RUN * 0.15 + 0.1, "walking, never a jump (%.2f m a step at most)" % max_step)
	check(ashore_at > 0, "off it, into the town")
	check(x in c.citizens and x.role == "captain", "one of the town's people a while")
	var far_from := s.global_position.distance_to(x.global_position)
	check(far_from > 15.0, "away from his ship into the town (%.0f m)" % far_from)
	check(str(x.get_meta("who", "")) == str(sl["pilot"]) and x.label.begins_with(str(sl["pilot"])), "a named pilot (%s)" % x.label)
	var pr := c.sandbox.prompt_for(x)
	check(str(pr[0]).begins_with("Talk to " + str(sl["pilot"])), "talked to by his name (%s)" % str(pr[0]))
	# His time up: back to it - walking, every step of it - up its ramp, along its deck to its
	# pilot's seat; it lifts off only once he's sat down. Never put aboard: no jump, nor walking on the spot.
	Galaxy.time = float(sl["leave"]) + 0.1
	lf.tick()
	check_eq(r["state"], "call", "its time up: its pilot called back")
	var up_ramp := false
	var sat_before_up := false
	var back_step := 0.0
	var prev := x.global_position
	var still_walk := 0.0
	var worst_still := 0.0
	var frames := 0
	for k in 20000:
		Galaxy.time += dt
		s._process(dt)
		if k % 8 == 0:
			lf.tick()
		if not is_instance_valid(x):
			break
		x._process(dt)
		frames += 1
		if s.interior:
			s.interior._process(dt)   # (its insides made on a worker meanwhile)
		back_step = maxf(back_step, x.global_position.distance_to(prev))
		var moved := x.global_position.distance_to(prev)
		if x._clip in ["walk", "run", "carry", "gun_walk"] and moved < 0.2 * CosmosNpc.CREW_SPEED * dt:
			still_walk += dt
			worst_still = maxf(worst_still, still_walk)
		else:
			still_walk = 0.0
		prev = x.global_position
		if x._crew >= 2:
			up_ramp = true
		if r["state"] == "up":
			sat_before_up = x.seated()
			break
	check(up_ramp, "back up its ramp, aboard (off %d, crew %d, %.0f m from its foot, after %.0f s)" % [x._off if is_instance_valid(x) else -1, x._crew if is_instance_valid(x) else -1, t.to_local(x.global_position).distance_to(x._ramp_foot()) if is_instance_valid(x) else -1.0, frames * dt])
	check(back_step < CosmosNpc.CREW_RUN * dt * 1.5 + 0.05, "walked back, never put aboard (%.2f m a step at most)" % back_step)
	check(worst_still < 2.0, "never walking on the spot (%.1f s at most)" % worst_still)
	check_eq(r["state"], "up", "lifting off with him aboard")
	check(sat_before_up, "only once he's in his pilot's seat")
	check(is_instance_valid(x) and x.get_parent() == s.interior, "him aboard, in its insides (carried off with it)")
	var climbed := 0.0
	for k in 1200:
		Galaxy.time += dt
		if not is_instance_valid(s) or s.is_queued_for_deletion():
			break
		s._process(dt)
		climbed = maxf(climbed, (s.global_position - rest).dot(deck.basis.y))
	check(climbed > 800.0, "up and away (%.0f m)" % climbed)
	check(not lf.live.has(key) and (not is_instance_valid(s) or s.is_queued_for_deletion()), "gone: the pad free")
	check(not c.npc_ships.has(s), "out of the system's ships")
	# Your ship on a pad: none comes down on it.
	var sl2: Dictionary = LF.next_busy(key, p, Galaxy.time + 1.0, str(site["empire"]))
	c.ship.global_position = t.to_global(p["at"] + Vector3(0, 3.0, 0))
	c.ship.visible = true
	Galaxy.time = float(sl2["arrive"]) + 0.5
	lf.tick()
	check(not lf.live.has(key), "none coming down on your ship")
	check_eq(int(CosmosGame.extra.get("pads_taken", {}).get(key, -1)), int(sl2["c"]), "that round gone elsewhere")
	c.queue_free()
	await _frames(2)


## A ship down, its pilot ashore: [cosmos, town, record, pilot, slot] (or [] with a failed check).
func _pilot_ashore(c: Cosmos, mid := 30.0) -> Array:
	LF.test_busy = 1.0
	var e := _city(c)
	var pl: CosmosPlanet = c.planets[e[0]]
	var site: Dictionary = e[1]
	var pads: Array = LF.pads_of(site)
	var p: Dictionary = pads[0]
	var key: String = LF.key_of(pl, site, p)
	var sl: Dictionary = {}
	var s0 := Galaxy.time
	for k in 6:   # (a shuttle's round: its pilot takes passengers)
		sl = LF.next_busy(key, p, s0, str(site["empire"]))
		if sl["kind"] != "courier":
			break
		s0 = float(sl["gone"]) + 1.0
	_clock(c, float(sl["land"]) + mid)
	var t: CosmosTown = await _at_field(c, e[0], site)
	await _hull_ready(sl)
	var lf = LF.of(c)
	Galaxy.time = float(sl["land"]) + mid
	lf.tick()
	check(lf.live.has(key), "a ship down on the pad mid-stay")
	if not lf.live.has(key):
		return []
	var r: Dictionary = lf.live[key]
	for k in 20:
		lf.tick()
		if is_instance_valid(r["pilot"]):
			break
	var x: CosmosNpc = r["pilot"] if is_instance_valid(r["pilot"]) else null
	check(x != null and x._off == 2, "its pilot ashore")
	if x == null:
		return []
	return [t, r, x, sl, key]


## Asked for a ride: the system's stations and the stars its hyperdrive reaches, each its
## price (the jumps dearer), the fee taken; flown to a station end to end.
func test_ride_from_a_pad_to_a_station() -> void:
	var c := await _cosmos()
	c.dry_run = true
	var a := await _pilot_ashore(c)
	if a.is_empty():
		c.queue_free()
		return
	var t: CosmosTown = a[0]
	var r: Dictionary = a[1]
	var x: CosmosNpc = a[2]
	var s: CosmosNpcShip = r["ship"]
	var offers: Array = c.sandbox.ride_offers(t)
	var st_n := offers.filter(func(o): return o[2]["kind"] == "station").size()
	var sys := offers.filter(func(o): return o[2]["kind"] == "system")
	check_eq(st_n, mini(c.stations.size(), 6), "every station of the system offered")
	check(sys.size() >= 1, "and the stars its hyperdrive reaches (%d)" % sys.size())
	var most := 0
	for o in offers:
		if o[2]["kind"] != "system":
			most = maxi(most, int(o[1]))
	for o in sys:
		check(int(o[1]) > most, "a jump dearer than any ride in the system (%s: %d dr)" % [o[0], o[1]])
		check(Galaxy.systems.has(str(o[2]["sys"])) and Galaxy.ly(c.system_id, str(o[2]["via"])) <= CosmosSandbox.RIDE_REACH, "its first jump within a shuttle's reach")
	CosmosGame.data.add_credits(2000)
	var cr0: int = CosmosGame.data.credits
	var o: Array = offers.filter(func(o): return o[2]["kind"] == "station")[0]
	check(c.sandbox.hire_captain(x, o[2], int(o[1])), "hired")
	c._dialogue.hide()
	c._talk_end()
	check_eq(CosmosGame.data.credits, cr0 - int(o[1]), "the fee taken (%d dr)" % int(o[1]))
	check(s.traffic == null and s.hire_state() == "wait" and s.hire.get("pilot") == x, "his ship a hired ride, waiting on its pad")
	var inn: CosmosNpcInterior = s.make_interior()
	var t0 := Time.get_ticks_msec()
	while not inn.built and Time.get_ticks_msec() - t0 < patience(10000):
		await tree.process_frame
	check(inn.ok, "its insides made")
	if not inn.ok:
		c.queue_free()
		return
	var w := c.walker
	w.global_position = inn.to_global(Vector3(0, inn.sill, inn.z_aft - 3.0))
	w.velocity = Vector3.ZERO
	w.set_deck(inn)
	var dt := 1.0 / 30.0
	var walked_back := false
	for k in 12000:
		s._process(dt)
		x._process(dt)
		if x._off == 3:
			walked_back = true
		if s.hire_state() == "climb":
			break
	check(walked_back, "he walked back through the town to it")
	check_eq(s.hire_state(), "climb", "off once you're aboard and he's in his seat")
	check(x.seated() and x.get_parent() == inn, "in its pilot's seat (off %d, crew %d, aboard %.1f s, %.1f m from the ramp's foot)" % [x._off, x._crew, float(s.hire.get("aboard_t", 0.0)), x.global_position.distance_to(s.to_global(inn.foot))])
	var lf = LF.of(c)
	for k in 3000:
		s._process(dt)
		if s.hire.is_empty():
			break
	lf.tick()
	check(s.hire.is_empty() and s.dest is CosmosStation, "across the system: in to the station (%s)" % str(s.dest))
	check(s.dest == c._station_by_id(str(o[2]["id"])), "the one you paid for")
	check(c.riding() == s, "you still aboard")
	check(not lf.live.has(a[4]), "its pad free again")
	check_eq(int(CosmosGame.extra.get("pads_taken", {}).get(a[4], -1)), int(a[3]["c"]), "no other ship on it this round")
	c.queue_free()
	await _frames(2)


## A ride to another star: flown out clear of the worlds, its hyperdrive's jump - the next system, on foot at its station; your ship left where it was.
func test_ride_from_a_pad_to_another_system() -> void:
	var c := await _cosmos()
	c.dry_run = true
	var a := await _pilot_ashore(c)
	if a.is_empty():
		c.queue_free()
		return
	var t: CosmosTown = a[0]
	var r: Dictionary = a[1]
	var x: CosmosNpc = a[2]
	var s: CosmosNpcShip = r["ship"]
	var sys: Array = c.sandbox.ride_offers(t).filter(func(o): return o[2]["kind"] == "system")
	check(not sys.is_empty(), "a system to fly to")
	if sys.is_empty():
		c.queue_free()
		return
	CosmosGame.data.add_credits(2000)
	var o: Array = sys[0]
	check(c.sandbox.hire_captain(x, o[2], int(o[1])), "hired for %s" % o[0])
	c._dialogue.hide()
	c._talk_end()
	var inn: CosmosNpcInterior = s.make_interior()
	var t0 := Time.get_ticks_msec()
	while not inn.built and Time.get_ticks_msec() - t0 < patience(10000):
		await tree.process_frame
	var w := c.walker
	w.global_position = inn.to_global(Vector3(0, inn.sill, inn.z_aft - 3.0))
	w.velocity = Vector3.ZERO
	w.set_deck(inn)
	var dt := 1.0 / 30.0
	var exit: Node3D = s.hire["to"]["exit"]
	check(Cosmos.is_exit(exit), "it flies out to jump")
	var nearest := INF
	for k in 20000:
		s._process(dt)
		x._process(dt)
		if is_instance_valid(exit):
			nearest = minf(nearest, s.global_position.distance_to(exit.global_position))
		if c.jumped_to != "":
			break
	check_eq(c.jumped_to, str(o[2]["sys"]), "its jump to %s" % o[0])
	check(nearest < 300.0, "flown out to where it jumps (%.0f m)" % nearest)
	check(CosmosGame.extra.has("foot_at"), "to be set down on foot at its station")
	check(CosmosGame.extra.has("ship_at") and str(CosmosGame.extra["ship_at"]["system"]) == "atrapos", "your ship left behind here")
	CosmosGame.extra.erase("foot_at")
	CosmosGame.extra.erase("ship_at")
	c.queue_free()
	await _frames(2)


## Saved with a ship on its pad, its pilot ashore: loaded, the same ship there, the same pilot in the town.
func test_save_round_trips_mid_stay() -> void:
	var c := await _cosmos()
	var a := await _pilot_ashore(c, 40.0)
	if a.is_empty():
		c.queue_free()
		return
	var key: String = a[4]
	var who := str(a[3]["pilot"])
	var hull := str(a[1]["ship"].hull_kind)
	var snap := CosmosGame.snapshot(c)
	c.queue_free()
	await _frames(2)
	CosmosGame.begin_state(snap)
	var c2 := await _cosmos()
	var e := _city(c2)
	_clock(c2, float(snap["galaxy"]["time"]))
	var t: CosmosTown = await _at_field(c2, e[0], e[1])
	var lf = LF.of(c2)
	Galaxy.time = float(snap["galaxy"]["time"])
	var x: CosmosNpc = null
	for k in 20:
		lf.tick()
		if lf.live.has(key) and is_instance_valid(lf.live[key]["pilot"]):
			x = lf.live[key]["pilot"]
			break
	check(lf.live.has(key), "the ship on its pad again")
	if lf.live.has(key):
		check_eq(lf.live[key]["state"], "down", "down on it")
		check_eq(str(lf.live[key]["ship"].hull_kind), hull, "the same ship")
	check(x != null and str(x.get_meta("who", "")) == who, "its pilot (%s)" % who)
	if x:
		check(x._off == 2 and t.to_local(x.global_position).distance_to(x.stay_at) < 0.5, "ashore, where he spends his time")
	c2.queue_free()
	await _frames(2)


## Steps a pad's ship, its pilot, the warden (if any), its insides and you by `dt`, `n` times
## (the field looked at every 8th): `each` called each step (false: stop).
func _steps(c: Cosmos, lf, r: Dictionary, n: int, dt: float, each: Callable) -> void:
	for k in n:
		Galaxy.time += dt
		var s: CosmosNpcShip = r["ship"] if is_instance_valid(r["ship"]) else null
		if s:
			s._process(dt)
			if s.interior:
				s.interior._process(dt)
		if k % 8 == 0:
			lf.tick()
		for who in [r.get("pilot"), r.get("warden")]:
			if is_instance_valid(who):
				who._process(dt)
		for g in lf._wardens:
			if is_instance_valid(g) and g != r.get("warden"):
				g._process(dt)
		c.walker._process(dt)
		if not each.call(k):
			return


## A courier's skiff down on its pad: its pilot down the ramp with a parcel, through the
## town to its logistics house, the parcel set down on its pallet - its store one more -
## then round the town's other stops; walking all the way, never on the spot.
func test_courier_pilot_takes_a_parcel_to_the_logistics_house() -> void:
	var c := await _cosmos()
	LF.test_busy = 1.0
	var e := _city(c)
	var pl: CosmosPlanet = c.planets[e[0]]
	var site: Dictionary = e[1]
	var t: CosmosTown = await _at_field(c, e[0], site)
	var lf = LF.of(c)
	var p: Dictionary = LF.pads_of(site)[0]
	var sl: Dictionary = LF.slot_at(LF.key_of(pl, site, p), p, Galaxy.time, str(site["empire"]))
	await _hull_ready({"hull": "fighter", "empire": sl["empire"]})
	var s: CosmosNpcShip = lf.stage(t, p, LF.APPROACH + 2.0, "courier")
	check(s != null, "a courier's skiff down on its pad")
	if s == null:
		c.queue_free()
		return
	var r: Dictionary = lf.live[LF.key_of(pl, site, p)]
	(r["slot"] as Dictionary)["leave"] = Galaxy.time + 900.0   # (a long stay: his round's time)
	var i := CosmosCaravans.town_index(t)
	var n0 := CosmosCaravans.parcels(pl, i)
	var dt := 1.0 / 30.0
	var st := {"x": null, "carried_off": false, "stock": n0, "dropped": false, "stops": {}, "still": 0.0, "worst": 0.0, "prev": Vector3.INF, "jump": 0.0}
	await _steps(c, lf, r, 30000, dt, func(_k):
		var x: CosmosNpc = r["pilot"] if is_instance_valid(r["pilot"]) else null
		if x == null:
			return true
		st["x"] = x
		if x._box != null and x._off == 1:
			st["carried_off"] = true
		var now := CosmosCaravans.parcels(pl, i)
		if now == n0 + 1 and not st["dropped"]:
			st["dropped"] = true
			st["drop_at"] = t.to_local(x.global_position)
		if x._off == 2 and x._stop_t > 0.0:
			st["stops"][x._stop_i] = true
		var at := x.global_position
		if st["prev"] != Vector3.INF:
			var mv: float = at.distance_to(st["prev"])
			st["jump"] = maxf(st["jump"], mv)
			if x._clip in ["walk", "run", "carry"] and mv < 0.2 * CosmosNpc.CREW_SPEED * dt:
				st["still"] += dt
				st["worst"] = maxf(st["worst"], st["still"])
			else:
				st["still"] = 0.0
		st["prev"] = at
		return not (st["dropped"] and (st["stops"] as Dictionary).size() >= 2))
	var x: CosmosNpc = st["x"]
	check(x != null, "its pilot out")
	check(st["carried_off"], "down its ramp with a parcel in his hands")
	check(st["dropped"], "the parcel set down in the logistics house: its store %d -> %d" % [n0, CosmosCaravans.parcels(pl, i)])
	if st["dropped"]:
		var d: Vector3 = st["drop_at"]
		check(Vector2(d.x - CosmosTown.DROP.x, d.z - CosmosTown.DROP.z).length() < 1.6, "at its pallet, inside its loading arch (%.1f m off)" % Vector2(d.x - CosmosTown.DROP.x, d.z - CosmosTown.DROP.z).length())
	check((st["stops"] as Dictionary).size() >= 2, "round the town's stops (%d of %d)" % [(st["stops"] as Dictionary).size(), x.stops.size() if x else 0])
	check(float(st["jump"]) < CosmosNpc.CREW_RUN * dt * 1.5 + 0.05, "walking, never a jump (%.2f m)" % float(st["jump"]))
	check(float(st["worst"]) < 2.0, "never walking on the spot (%.1f s at most)" % float(st["worst"]))
	lf._parcels(t)
	var mmi := t.get_node_or_null("Parcels") as MultiMeshInstance3D
	check(mmi != null and mmi.multimesh.visible_instance_count == mini(CosmosCaravans.parcels(pl, i), 27), "its store stacked on the pallet (%d crates)" % (mmi.multimesh.visible_instance_count if mmi else -1))
	c.queue_free()
	await _frames(2)


## Aboard a pad's ship as its pilot comes back to it: he comes to you and warns you off;
## still aboard 15 s on, the town's warden comes up its ramp, takes your arm and walks you
## out down it (you moved step by step, no jump) - his warning of a fine next time, your
## standing down, no fine yet. Back aboard again: walked out again, no one fires - a fine
## issued across its empire (owed, not taken), in the save.
func test_trespass_warned_escorted_then_fined() -> void:
	var c := await _cosmos()
	c.dry_run = true
	CosmosGame.extra.erase("trespass")
	CosmosGame.extra.erase("fines")
	var a := await _pilot_ashore(c)
	if a.is_empty():
		c.queue_free()
		return
	var t: CosmosTown = a[0]
	var r: Dictionary = a[1]
	var x: CosmosNpc = a[2]
	var sl: Dictionary = a[3]
	var s: CosmosNpcShip = r["ship"]
	var lf = LF.of(c)
	var emp := str(sl["empire"])
	var inn: CosmosNpcInterior = s.make_interior()
	var t0 := Time.get_ticks_msec()
	while not inn.built and Time.get_ticks_msec() - t0 < patience(10000):
		await tree.process_frame
	check(inn.ok, "its insides made")
	if not inn.ok:
		c.queue_free()
		return
	var w := c.walker
	w.global_position = inn.to_global(Vector3(0, inn.sill, inn.z_aft - 2.5))
	w.velocity = Vector3.ZERO
	w.set_deck(inn)
	var rep0: float = Galaxy.reputation.get(emp, 0.0)
	Galaxy.time = float(sl["leave"]) + 0.1
	lf.tick()
	var dt := 1.0 / 30.0
	# Back aboard, he comes to you: his warning.
	await _steps(c, lf, r, 20000, dt, func(_k): return not (r.has("tres") and (r["tres"] as Dictionary).get("said", false)))
	check(r.has("tres") and (r["tres"] as Dictionary).get("said", false), "the pilot came to you and warned you off (crew %d)" % x._crew)
	check(x.facing_you() and x.global_position.distance_to(w.global_position) < 2.0, "facing you, near (%.1f m)" % x.global_position.distance_to(w.global_position))
	check(r["state"] == "call", "the ship waits")
	# 15 s on, still aboard: the warden.
	await _steps(c, lf, r, 600, dt, func(_k): return not r.has("warden"))
	check(r.has("warden") and is_instance_valid(r["warden"]), "the town's guard called")
	if not r.has("warden"):
		c.queue_free()
		return
	var g: CosmosNpc = r["warden"]
	check(g.role == "warden" and g.weapon == "rifle" and g.town == t, "one of the town's guards, armed")
	check(g.global_position.distance_to(s.global_position) > 25.0, "from the town (%.0f m off)" % g.global_position.distance_to(s.global_position))
	var st := {"boarded": false, "held": false, "prev": w.global_position, "jump": 0.0, "out": false}
	await _steps(c, lf, r, 30000, dt, func(_k):
		if is_instance_valid(g) and g._crew >= 2:
			st["boarded"] = true
		if w.escort != null:
			st["held"] = true
		st["jump"] = maxf(st["jump"], w.global_position.distance_to(st["prev"]))
		st["prev"] = w.global_position
		if st["held"] and w.escort == null:
			st["out"] = true
			return false
		return true)
	check(st["boarded"], "he came up its ramp, aboard")
	check(st["held"], "took your arm")
	check(st["out"] and w.deck == null and w.planet == t.planet, "walked you out, onto the ground (deck %s)" % str(w.deck))
	var l := inn.to_local(w.global_position)
	check(l.z > inn.foot.z - 0.5, "out past its ramp's foot (%.1f m)" % (l.z - inn.foot.z))
	check(float(st["jump"]) < 3.0 * dt + 0.05, "you moved with him step by step - never a jump (%.2f m)" % float(st["jump"]))
	await _steps(c, lf, r, 12, dt, func(_k): return true)
	check_eq(LF.trespasses(emp), 1, "the trespass on your record")
	check(lf._said.keys().any(func(k): return str(k).contains("Trespass again and you'll be fined")), "the guard's warning: a fine next time (%s)" % str(lf._said.keys()))
	check_eq(CosmosLaw.empire_fine(emp), 0, "no fine yet")
	check(Galaxy.reputation.get(emp, 0.0) < rep0, "your standing with them down (%.1f -> %.1f)" % [rep0, Galaxy.reputation.get(emp, 0.0)])
	# Off it: he sits again, it lifts off.
	await _steps(c, lf, r, 9000, dt, func(_k): return r["state"] != "up")
	check_eq(r["state"], "up", "off once you're out and he's in his seat")
	check(is_instance_valid(x) and x.seated(), "him in it")
	# Back aboard another: warned off again, walked out again - no one fires; your standing falls further.
	var p: Dictionary = r["pad"]
	var s2: CosmosNpcShip = lf.stage(t, p, LF.APPROACH + 40.0)
	check(s2 != null, "another ship down")
	if s2 == null:
		c.queue_free()
		return
	var r2: Dictionary = lf.live[LF.key_of(t.planet, t.site, p)]
	(r2["slot"] as Dictionary)["empire"] = emp
	var inn2: CosmosNpcInterior = s2.make_interior()
	t0 = Time.get_ticks_msec()
	while not inn2.built and Time.get_ticks_msec() - t0 < patience(10000):   # (its insides made on a worker - waited for here, no frame let
		OS.delay_msec(5)                                                      # through: the field's own round would see the world turned by the time skipped above)
		inn2._process(0.0)
	w.global_position = inn2.to_global(Vector3(0, inn2.sill, inn2.z_aft - 2.5))
	w.set_deck(inn2)
	(r2["slot"] as Dictionary)["leave"] = Galaxy.time + 0.5
	var rep1: float = Galaxy.reputation.get(emp, 0.0)
	var bolts := {"n": 0}
	await _steps(c, lf, r2, 30000, dt, func(_k):
		for b in c.world.get_children():
			if b is CosmosBolt and b.side == "enemy" and not b.has_meta("counted"):
				b.set_meta("counted", true)
				bolts["n"] += 1
		return LF.trespasses(emp) < 2)
	var x2: CosmosNpc = r2["pilot"] if is_instance_valid(r2["pilot"]) else null
	check(x2 == null or not x2._hostile, "the pilot doesn't turn on you")
	check_eq(bolts["n"], 0, "no one fires")
	check(not LF.hostile_town(t), "nor the town's guards")
	check_eq(LF.trespasses(emp), 2, "twice now - walked out again")
	check(rep1 - Galaxy.reputation.get(emp, 0.0) >= LF.TRESPASS_REP_AGAIN - 0.01, "your standing down further (%.1f -> %.1f)" % [rep1, Galaxy.reputation.get(emp, 0.0)])
	await _steps(c, lf, r2, 12, dt, func(_k): return true)
	check_eq(CosmosLaw.empire_fine(emp), CosmosLaw.FINE_TRESPASS, "a fine issued across the empire (%d dr)" % CosmosLaw.empire_fine(emp))
	check_eq(int(CosmosLaw.fine_record(emp).get("count", 0)), 1, "its first fine")
	check(lf._said.keys().any(func(k): return str(k).contains("%d drachmas" % CosmosLaw.FINE_TRESPASS)), "the guard tells you the fine")
	check(CosmosLaw.refusal(emp, "cities").contains("%d dr owed" % CosmosLaw.FINE_TRESPASS), "its cities refuse you (%s)" % CosmosLaw.refusal(emp, "cities"))
	var saved: Dictionary = JSON.parse_string(JSON.stringify(CosmosGame.snapshot(c)))
	CosmosGame.extra.erase("fines")
	CosmosGame.extra = (saved.get("cosmos3d", {}) as Dictionary).duplicate(true)   # (as a load does: CosmosGame.begin_state)
	check_eq(CosmosLaw.empire_fine(emp), CosmosLaw.FINE_TRESPASS, "the fine in the save, loaded again")
	check_eq(CosmosLaw.next_trespass_fine(emp), CosmosLaw.FINE_TRESPASS * 2, "the next one dearer")
	CosmosGame.extra.erase("fines")
	CosmosGame.extra.erase("trespass")
	c.queue_free()
	await _frames(2)


## A city's logistics house: its warehouse by the field (solid, walked into), the courier's
## office its clerk behind the counter; a parcel taken from its store for another city's
## house, carried there, handed over and paid for - that store one more.
func test_logistics_house_courier_job() -> void:
	var c := await _cosmos()
	var e := _city(c)
	var pl: CosmosPlanet = c.planets[e[0]]
	var site: Dictionary = e[1]
	var t: CosmosTown = await _at_field(c, e[0], site)
	var lay := CosmosTown.layout("city")
	check(lay.has("logistics"), "a city has its logistics house")
	check(CosmosTown.places("city").any(func(q): return q[0] == "courier" and str(q[1]).begins_with("Logistics")), "on its plan")
	var L: Vector3 = lay["logistics"]
	check(t.push(L + Vector3(8.0, 1.0, -6.0), 0.4).length() > 0.1, "its walls solid")
	check(t.push(Vector3(CosmosTown.DROP.x, 1.0, CosmosTown.DROP.z), 0.4).length() < 0.05, "room inside its loading arch")
	check(t.doors.any(func(d): return (d[0] as Vector3).distance_to(L + Vector3(8, CosmosTown.FLOOR, -2)) < 1.5), "its door onto the field's side")
	for k in 4:
		c._towns_tick()
	var clerk: CosmosNpc = null
	for x in c.citizens:
		if is_instance_valid(x) and x.town == t and x.role == "courier":
			clerk = x
	check(clerk != null, "the courier's office")
	if clerk == null:
		c.queue_free()
		return
	var cl := t.to_local(clerk.global_position)
	check(Rect2(L.x - 8, L.z - 12, 16, 24).has_point(Vector2(cl.x, cl.z)), "its clerk inside the house (%s)" % str(cl))
	var i := CosmosCaravans.town_index(t)
	CosmosCaravans.add_parcels(pl, i, 5)
	var n0 := CosmosCaravans.parcels(pl, i)
	var jobs: Array = c.sandbox.jobs_from(t).filter(func(j): return j["kind"] == "town")
	check(not jobs.is_empty(), "a parcel for another city's house")
	if jobs.is_empty():
		c.queue_free()
		return
	var job: Dictionary = jobs[0]
	var talk: Array = c.sandbox.courier_talk(clerk)
	check(str(talk[0][0][1]).contains("%d parcels" % n0), "the clerk tells his store (%s)" % str(talk[0][0][1]))
	c.sandbox._accept(clerk, job)
	c._dialogue.hide()
	c._talk_end()
	check_eq(CosmosCaravans.parcels(pl, i), n0 - 1, "off its racks")
	check(not c.sandbox.package().is_empty(), "yours to carry")
	c.walker.set_carry(true)
	c.walker._hands = ""
	# At the other city's house: its clerk signs for it.
	var dpl: CosmosPlanet = null
	var dsite: Dictionary = {}
	for q: CosmosPlanet in c.planets:
		if str(q.rec.get("name", "")) == str(job["planet"]):
			for s in q.towns:
				if str(s["name"]) == str(job["town"]):
					dpl = q
					dsite = s
	check(dpl != null and str(dsite.get("kind", "")) == "city", "a city's")
	var dt := CosmosTown.new()
	dt.setup(dpl, dsite)
	var dclerk := CosmosNpc.new()
	dclerk.citizen_of(dt, 1, "courier")
	var di := CosmosCaravans.town_index(dt)
	var d0 := CosmosCaravans.parcels(dpl, di)
	var cr0: int = CosmosGame.data.credits
	var dtalk: Array = c.sandbox.courier_talk(dclerk)
	var hand: Array = (dtalk[1] as Array).filter(func(ch): return str(ch[0]).begins_with("Hand over"))
	check(not hand.is_empty(), "his clerk takes it")
	if not hand.is_empty():
		(hand[0][1] as Callable).call()
		c._dialogue.hide()
		c._talk_end()
	check_eq(CosmosGame.data.credits, cr0 + int(job["reward"]), "paid on delivery (%d dr)" % int(job["reward"]))
	check_eq(CosmosCaravans.parcels(dpl, di), d0 + 1, "onto his racks")
	check(c.sandbox.package().is_empty(), "delivered")
	dclerk.free()
	dt.free()
	c.queue_free()
	await _frames(2)


## Its pilot back in his seat, you come aboard: he gets up out of it (the sit undone), walks
## aft to you round the seat - never back and forth on the spot - and warns you off; you go,
## he goes back and sits down again, and it lifts off.
func test_pilot_up_from_his_seat_to_you() -> void:
	var c := await _cosmos()
	c.dry_run = true
	CosmosGame.extra.erase("trespass")
	var a := await _pilot_ashore(c)
	if a.is_empty():
		c.queue_free()
		return
	var r: Dictionary = a[1]
	var x: CosmosNpc = a[2]
	var sl: Dictionary = a[3]
	var s: CosmosNpcShip = r["ship"]
	var lf = LF.of(c)
	var inn: CosmosNpcInterior = s.make_interior()
	var t0 := Time.get_ticks_msec()
	while not inn.built and Time.get_ticks_msec() - t0 < patience(10000):
		await tree.process_frame
	Galaxy.time = float(sl["leave"]) + 0.1
	lf.tick()
	var dt := 1.0 / 30.0
	var w := c.walker
	await _steps(c, lf, r, 20000, dt, func(_k):
		if x.seated() and r["state"] == "call":
			w.global_position = inn.to_global(Vector3(0, inn.sill + 0.05, inn.z_aft - 3.0))
			w.velocity = Vector3.ZERO
			w.set_deck(inn)   # (aboard the moment he sits: it waits for you)
			return false
		return r["state"] == "call")
	check(x.seated() and w.deck == inn, "seated, you aboard (state %s)" % r["state"])
	var st := {"stood": false, "prev": x.global_position, "back": 0.0, "still": 0.0, "worst": 0.0}
	await _steps(c, lf, r, 3000, dt, func(_k):
		if x._crew == 9:
			st["stood"] = true
		var at := x.global_position
		var mv: float = at.distance_to(st["prev"])
		if x._clip == "walk" and mv < 0.2 * CosmosNpc.CREW_SPEED * dt:
			st["still"] += dt
			st["worst"] = maxf(st["worst"], st["still"])
		else:
			st["still"] = 0.0
		st["prev"] = at
		return not (r.get("tres", {}) as Dictionary).get("said", false))
	check(st["stood"], "up out of his seat")
	check((r.get("tres", {}) as Dictionary).get("said", false), "came to you and warned you off (crew %d, %.1f m off)" % [x._crew, x.global_position.distance_to(w.global_position)])
	check(float(st["worst"]) < 1.0, "never walking on the spot (%.1f s at most)" % float(st["worst"]))
	# Off it: back to his seat, and off it goes.
	w.set_deck(null)
	w.planet = a[0].planet
	w.global_position = inn.to_global(Vector3(0, inn.foot.y, inn.foot.z + 6.0))
	await _steps(c, lf, r, 6000, dt, func(_k): return r["state"] != "up")
	check_eq(r["state"], "up", "lifting off once you're off")
	check(is_instance_valid(x) and x.seated(), "him back in his seat")
	check(not r.has("tres"), "the matter dropped")
	c.queue_free()
	await _frames(2)


## A fine owed to a city's empire (CosmosLaw.issue_empire_fine): its ore buyer, courier's
## office, local pilot and the pads' pilots won't deal with you - the pads' rides refused, no
## fee taken; another empire's fine refuses nothing here. Paid at its logistics house's clerk
## (not enough drachmas: nothing taken, still owed) - everyone deals with you again.
func test_city_services_refused_while_fined() -> void:
	var c := await _cosmos()
	c.dry_run = true
	CosmosGame.extra.erase("fines")
	var a := await _pilot_ashore(c)
	if a.is_empty():
		c.queue_free()
		return
	var t: CosmosTown = a[0]
	var x: CosmosNpc = a[2]
	for k in 4:
		c._towns_tick()
	var by := {}
	for q in c.citizens:
		if is_instance_valid(q) and q.town == t and q.role in CosmosSandbox.ROLES:
			by[q.role] = q
	check(by.has("vendor") and by.has("courier") and by.has("pilot"), "the city's ore buyer, courier's office, local pilot (%s)" % str(by.keys()))
	if by.size() < 3:
		c.queue_free()
		return
	var emp := CosmosSandbox.empire_of(t)
	var other := "athens" if emp != "athens" else "sparta"
	CosmosLaw.issue_empire_fine(other, 250, "trespassing aboard their ships")
	check(c.sandbox.refused_talk(by["vendor"]).is_empty(), "another empire's fine: this city still deals with you")
	CosmosGame.extra.erase("fines")
	CosmosLaw.issue_empire_fine(emp, 500, "trespassing aboard their ships")
	for role in ["vendor", "courier", "pilot"]:
		var no: Array = c.sandbox.refused_talk(by[role])
		check(not no.is_empty() and str(no[0][0][1]).contains("won't deal with you: 500 dr owed"), "the %s refuses you (%s)" % [role, str(no[0][0][1]) if not no.is_empty() else "-"])
	check(not c.sandbox.refused_talk(x).is_empty(), "the pad's pilot too")
	var talk: Array = c.sandbox.courier_talk(by["courier"])
	check(str(talk[0][0][1]).contains("Pay it at the logistics house"), "told where to pay (%s)" % str(talk[0][0][1]))
	check(not (talk[1] as Array).any(func(ch): return str(ch[0]).begins_with("A package")), "no courier jobs")
	var pay: Array = (talk[1] as Array).filter(func(ch): return str(ch[0]).begins_with("Pay the fine"))
	check(not pay.is_empty(), "the clerk takes the fine")
	var offers: Array = c.sandbox.ride_offers(t)
	CosmosGame.data.add_credits(2000)
	var cr0: int = CosmosGame.data.credits
	check(not offers.is_empty() and not c.sandbox.hire_captain(x, offers[0][2], int(offers[0][1])), "the pad's pilot's ride refused")
	check_eq(CosmosGame.data.credits, cr0, "no fee taken")
	c._dialogue.hide()
	c._talk_end()
	# Not enough drachmas: nothing taken, still owed.
	CosmosGame.data.add_credits(300 - int(CosmosGame.data.credits))
	(pay[0][1] as Callable).call()
	c._dialogue.hide()
	c._talk_end()
	check_eq(CosmosGame.data.credits, 300, "not enough: nothing taken")
	check_eq(CosmosLaw.empire_fine(emp), 500, "still owed")
	# Paid: everyone deals with you again.
	CosmosGame.data.add_credits(700)
	pay = (c.sandbox.courier_talk(by["courier"])[1] as Array).filter(func(ch): return str(ch[0]).begins_with("Pay the fine"))
	(pay[0][1] as Callable).call()
	c._dialogue.hide()
	c._talk_end()
	check_eq(CosmosGame.data.credits, 500, "500 dr paid")
	check_eq(CosmosLaw.empire_fine(emp), 0, "the fine cleared")
	for role in ["vendor", "courier", "pilot"]:
		check(c.sandbox.refused_talk(by[role]).is_empty(), "the %s deals with you again" % role)
	check(str(c.sandbox.courier_talk(by["courier"])[0][0][1]).begins_with("Logistics") or str(c.sandbox.courier_talk(by["courier"])[0][0][1]).contains("racks"), "the courier's office its own again")
	CosmosGame.extra.erase("fines")
	c.queue_free()
	await _frames(2)
