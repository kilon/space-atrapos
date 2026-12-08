extends TestCase
## Your ship wears the hull of the design you own (CosmosShip: ShipDesigns.hull_of - the same as whoever else flies
## it): the Atrapos its hand-made Minoan hull (MinoanShip, CosmosShipInterior), any other its empire's (EmpireHulls) with
## its insides fitted to it (your_hull_interior.gd - over CosmosNpcInterior) and what your ship has: the pilot's seat,
## your terminals, your hold, its ramp. Bought another: made again in place.

## [design, what it is] - a fighter, a freighter of a trader's hull, one of a hauler's, the Atrapos.
const DESIGNS := [["traced_athens_dromeus", "fighter"], ["traced_sparta_helot", "trader"], ["traced_minoa_rosette", "hauler"], ["traced_minoa_atrapos", "atrapos"]]

var _old_system := ""
var _old_class := ""


func setup() -> void:
	_old_system = Galaxy.current_system
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)
	Cosmos.arrive_from = ""
	_old_class = str(CosmosGame.data.ship_class) if CosmosGame.data else ""


func teardown() -> void:
	Galaxy.current_system = _old_system
	Cosmos.arrive_from = ""
	if CosmosGame.data:
		CosmosGame.data.ship_class = _old_class


func _cosmos(sid := "atrapos") -> Cosmos:
	Galaxy.current_system = sid
	var c: Cosmos = load(Cosmos.SCENE).instantiate()
	tree.root.add_child(c)
	var t0 := Time.get_ticks_msec()
	while not c.build_settled() and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
	return c


func _ground_index(c: Cosmos) -> int:
	for i in c.planets.size():
		if (c.planets[i] as CosmosPlanet).shape.sea == 1:
			return i
	return 0


## Your ship made again as design `id` has it (its hull's build waited for).
func _wear(c: Cosmos, id: String) -> bool:
	CosmosGame.data.ship_class = id
	var want := str(CosmosShip.spec_of(id))
	var t0 := Time.get_ticks_msec()
	while str(c.ship.get_meta("hull_plan", "")) != want and Time.get_ticks_msec() - t0 < patience(90000):
		c.ship._hull_heal(1.0)
		await tree.process_frame
	return str(c.ship.get_meta("hull_plan", "")) == want


## The hull from the design (ShipDesigns.hull_of): the Atrapos's hand-made one for it (and the old "player", no ship, an
## unknown id), its empire's at its class's size for the others.
func test_the_hull_is_the_designs() -> void:
	var at := CosmosShip.spec_of("traced_minoa_atrapos")
	check(bool(at["minoan"]), "the Atrapos: its hand-made Minoan hull")
	for id in ["", "player", "no_such_design"]:
		check(bool(CosmosShip.spec_of(id)["minoan"]), "'%s': the Atrapos's hull" % id)
	var f := CosmosShip.spec_of("traced_athens_dromeus")
	check(not bool(f["minoan"]) and f["emp"] == "athens" and f["kind"] == "fighter", "an Athenian fighter: Athens's fighter hull (%s)" % str(f))
	check_eq(CosmosShip.spec_of("traced_minoa_rosette")["kind"], "hauler", "the dearest Minoan freighter: a hauler's hull")
	check_eq(CosmosShip.spec_of("traced_sparta_helot")["kind"], "trader", "a cheap Spartan freighter: a trader's hull")


## Each design flown: made in place, landed, out of the pilot's seat, down its ramp onto the ground and back up it, in the
## seat again, off and flying; its hold's places (the cargo arm's contract), its terminals within reach.
func test_every_hull_boarded_and_flown() -> void:
	var c := await _cosmos()
	c.dry_run = true
	var i := _ground_index(c)
	var pl: CosmosPlanet = c.planets[i]
	for d: Array in DESIGNS:
		var id: String = d[0]
		var tag: String = d[1]
		if not check(await _wear(c, id), "%s: your ship made again as the %s" % [tag, id]):
			continue
		var sh := c.ship
		check_eq(sh.fitted(), tag != "atrapos", "%s: its hull (%s)" % [tag, str(sh.hull_spec())])
		check(sh.parts_in(true), "%s: its hull and rooms in" % tag)
		if tag != "atrapos":
			check(sh.get_node_or_null("Hull/Body") != null and ShipRig.layout(sh).has("door"), "%s: the design's hull, its door and ramp" % tag)
			check(sh.interior.get_script() == load(CosmosShip.FITTED) and bool(sh.interior.get("ok")), "%s: its insides fitted to it" % tag)
		# Down on the ground.
		c.warp_to(i, maxf(40.0, sh.gear_h() + 30.0), 0.0, 0.0, c.land_up(i))
		check_eq(c.landing_check(), "", "%s: it can land" % tag)
		check(c.land(), "%s: L lands" % tag)
		for k in 200:
			sh._process(1.0 / 30.0)
		check_eq(sh.state, "landed", "%s: settled on the ground" % tag)
		var local := pl.to_local(sh.global_position)
		var over := local.length() - pl.radius - pl.shape.height(local.normalized())
		check(absf(over - sh.gear_h()) < 1.0, "%s: on its legs (%.2f m, its gear %.2f)" % [tag, over, sh.gear_h()])
		# Up from the seat; down the ramp, onto the ground.
		c.get_out()
		var w := c.walker
		check(w != null and w.deck == sh.interior, "%s: up from the pilot's seat, aboard" % tag)
		check(sh.interior.at_seat(sh.interior.to_local(sh.interior.to_global(sh.seat_point()))), "%s: the pilot's seat" % tag)
		for k in 150:
			sh._process(1.0 / 30.0)
			sh.interior._process(1.0 / 30.0)
		check(bool(sh.interior.ramp_down), "%s: landed - its ramp down" % tag)
		var rg := sh.ramp_geom()
		w.global_position = sh.interior.to_global(Vector3(0, float(rg[1]), float(rg[0]) - 1.0))
		w.set_deck(sh.interior)
		w.heading = sh.global_basis.z
		w.drive = {"move": Vector2(0, 1)}
		for k in 240:
			w._process(1.0 / 30.0)
			c._ramp_crossing()
			if w.deck == null:
				break
		w.drive = {}
		check(w.deck == null and w.planet == pl, "%s: down the ramp, on the ground" % tag)
		# Back up it, to the seat.
		w.global_position = sh.interior.to_global(sh.interior.ramp_foot() + Vector3(0, 0.05, 0.3))
		w.heading = -sh.global_basis.z
		w.drive = {"move": Vector2(0, 1)}
		for k in 30:
			w._process(1.0 / 30.0)
			c._ramp_crossing()
		w.drive = {}
		check(w.deck == sh.interior, "%s: up the ramp, aboard" % tag)
		# Its hold, its terminals.
		var slots: Array = sh.get_meta("hold_slots", [])
		if tag != "fighter":
			check(slots.size() > 0, "%s: its hold's places for containers (%d)" % [tag, slots.size()])
		check(sh.has_meta("hold_aisle") and sh.has_meta("hold_count"), "%s: the cargo arm's contract" % tag)
		if sh.fitted():
			var terms: Array = sh.interior.get("terminals")
			check(terms.size() == 4, "%s: your four terminals aboard (%s)" % [tag, str(terms.map(func(t): return t[0]))])
			for t: Array in terms:
				check_eq(sh.interior.terminal_near(t[2]), t, "%s: the %s within reach" % [tag, t[0]])
		# In the seat, off, flying.
		check(c.embark() and c.walker == null, "%s: at the controls again" % tag)
		sh.take_off()
		for k in 60:
			sh._process(1.0 / 30.0)
		check_eq(sh.state, "fly", "%s: off the ground, flying" % tag)
		sh.drive = {"throttle": 1.0}
		for k in 60:
			sh._process(1.0 / 30.0)
		sh.drive = {}
		check(sh.speed() > 40.0, "%s: it flies (%.0f m/s)" % [tag, sh.speed()])
	c.queue_free()
	await tree.process_frame
	await tree.process_frame


## Another bought while you're aboard it, landed: you're walked off down its old ramp first, onto the ground; the new
## hull stands where the old one did, on its own legs, its ramp down as it was.
func test_rebuilt_with_you_aboard() -> void:
	var c := await _cosmos()
	c.dry_run = true
	var i := _ground_index(c)
	var pl: CosmosPlanet = c.planets[i]
	await _wear(c, "traced_minoa_atrapos")
	c.warp_to(i, 40.0, 0.0, 0.0, c.land_up(i))
	c.land()
	for k in 200:
		c.ship._process(1.0 / 30.0)
	c.get_out()
	for k in 150:
		c.ship.interior._process(1.0 / 30.0)
	var old: Node = c.ship.interior
	check(c.walker.deck == old, "aboard, landed")
	check(await _wear(c, "traced_sparta_helot"), "bought a Spartan freighter: made again in place")
	check(c.walker.deck == null and c.walker.planet == pl, "walked off the old one first: on the ground")
	check(c.ship.interior != old and c.ship.fitted(), "the new insides")
	check_eq(c.ship.state, "landed", "still landed")
	var local := pl.to_local(c.ship.global_position)
	var over := local.length() - pl.radius - pl.shape.height(local.normalized())
	check(absf(over - c.ship.gear_h()) < 1.0, "on its own legs (%.2f m, its gear %.2f)" % [over, c.ship.gear_h()])
	check(bool(c.ship.interior.get("want_open")), "its ramp down as the old one's was")
	c.queue_free()
	await tree.process_frame
	await tree.process_frame
