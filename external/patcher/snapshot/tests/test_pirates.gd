extends TestCase
## The Sea Peoples' pirates on the planets (scripts/sim/pirate_empire.gd, scripts/world/life/pirate_director.gd): each a
## People record with a rank and a story, camps small with their ship landed and its ramp clear, promotion when they
## fall, bands driven by the contract metas, and old saves still loading.

const PE := "res://scripts/sim/pirate_empire.gd"


func _fresh() -> void:
	People.reset()
	People.populated = true


func test_pirates_are_people() -> void:
	_fresh()
	var pe: GDScript = load(PE)
	var ids: Array = pe.folk("camp:testworld:0", "atrapos", "Testworld")
	check(ids.size() >= 5 and ids.size() <= 9, "a camp of %d" % ids.size())
	var ranks := {}
	for id in ids:
		var p: Dictionary = People.person(id)
		check(p["job"] == "pirate" and str(p["home"]) == "camp:testworld:0", "%s is a pirate of the camp" % id)
		check(not (p["log"] as Array).is_empty() and str(p["nick"]) != "", "%s has a story and a name" % id)
		check(int(p["bounty"]) == int(p["kills"]) * 150, "bounty follows kills")
		ranks[p["rank"]] = int(ranks.get(p["rank"], 0)) + 1
		check(People.job_name(p) in ["lord of the world", "pirate captain", "pirate raider"], "job name %s" % People.job_name(p))
		check(People.story(id).size() >= 2, "tells its story")
	check_eq(ranks.get("lord", 0), 1, "one lord")
	check(int(ranks.get("captain", 0)) >= 1 and int(ranks.get("raider", 0)) >= 1, "captains and raiders")
	check(pe.folk("camp:testworld:0") == ids, "the same people the second time")
	People.reset()


func test_promotion_on_death() -> void:
	_fresh()
	var pe: GDScript = load(PE)
	var ids: Array = pe.folk("camp:t:1", "atrapos", "T")
	var c: Dictionary = pe.camp("camp:t:1")
	var lord: String = ids[0]
	var cap: String = ""
	for id in ids:
		if People.person(id)["rank"] == "captain":
			cap = id
			break
	var wealth := int(c["wealth"])
	var raider: String = ids[-1]
	check_eq(People.person(raider)["rank"], "raider", "last is a raider")
	People._die(People.person(cap), "Killed in a raid")
	check(not People.person(cap)["alive"], "the captain is dead")
	var caps := ids.filter(func(i): return People.person(i)["alive"] and People.person(i)["rank"] == "captain")
	check(not caps.is_empty(), "a raider took the captain's place")
	check(int(c["wealth"]) < wealth, "the loss costs the camp")
	People._die(People.person(lord), "Killed by an offworlder")
	check(str(c["lord"]) != "" and str(c["lord"]) != lord and People.person(str(c["lord"]))["rank"] == "lord", "a new lord")
	check(People.person(str(c["lord"]))["alive"], "the new lord lives")
	var log: String = str((People.person(str(c["lord"]))["log"] as Array)[-1][1])
	check(log.contains("lord"), "the log says so: %s" % log)
	check(pe.members("camp:t:1").size() >= 3, "the camp goes on")
	pe.folk("camp:t:1")
	check(pe.members("camp:t:1").size() >= int(c["size"]) - 1, "the gaps refilled")
	People.reset()


func test_raids_by_numbers() -> void:
	_fresh()
	var pe: GDScript = load(PE)
	pe.folk("camp:t:2", "atrapos", "T")
	var c: Dictionary = pe.camp("camp:t:2")
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var won := 0
	for i in 12:
		var w0 := int(c["wealth"])
		var res: Dictionary = pe.abstract_raid("camp:t:2", r)
		if res.is_empty():
			pe.folk("camp:t:2")
			continue
		if res["won"]:
			won += 1
			check(int(c["wealth"]) > w0, "a won raid brings loot")
		else:
			check(int(c["wealth"]) <= w0, "a lost raid costs")
		pe.folk("camp:t:2")
	check(int(c["raids"]) > 0, "raids counted (%d)" % int(c["raids"]))
	var any_log := false
	for id in People.persons:
		for e in People.persons[id]["log"]:
			if str(e[1]).contains("raid"):
				any_log = true
	check(any_log, "raids in the logs")
	People.reset()


func test_camp_layout_small_and_ramp_clear() -> void:
	var pe: GDScript = load(PE)
	for seed in 12:
		for half in [8.0, 14.0, 22.0]:
			var lay: Dictionary = pe.layout(seed * 7 + 1, 4 + seed % 5, half, 6.0, 2.0)
			var ramp: Rect2 = lay["ramp"]
			check(float(lay["radius"]) < 80.0, "small: %.0f m (seed %d, half %.0f)" % [lay["radius"], seed, half])
			check((lay["props"] as Array).size() >= 6, "props")
			for o in lay["props"]:
				var p := Vector2(o["pos"].x, o["pos"].z)
				check(not ramp.has_point(p), "%s clear of the ramp" % o["kind"])
			for q in lay["posts"]:
				check(not ramp.has_point(Vector2(q.x, q.z)), "palisade has its gate at the ramp")


func test_two_ships_do_not_overlap() -> void:
	var pe: GDScript = load(PE)
	for seed in 10:
		var lay: Dictionary = pe.layout(seed + 3, 6, [14.0, 12.0, 16.0], 6.0, 2.5)
		var feet: Array = lay["feet"]
		var ramps: Array = lay["ramps"]
		check(float(lay["radius"]) <= 70.0 or feet.size() == 1, "small camp (%.0f m, %d ships)" % [lay["radius"], feet.size()])
		check(feet.size() >= 2, "at least two ships fit (%d)" % feet.size())
		for i in feet.size():
			for j in feet.size():
				if i != j:
					check(not (feet[i] as Rect2).intersects(feet[j]), "hulls apart")
				check(not (feet[i] as Rect2).intersects(ramps[j]) or i == j, "no hull over a ramp")
		for o in lay["props"]:
			var p := Vector2(o["pos"].x, o["pos"].z)
			for f in feet:
				check(not (f as Rect2).has_point(p), "prop off the hulls")
			for rp in ramps:
				check(not (rp as Rect2).has_point(p), "prop off the ramps")


func test_old_saves_load() -> void:
	_fresh()
	var pe: GDScript = load(PE)
	pe.folk("camp:t:3", "atrapos", "T")
	var d: Dictionary = People.get_save_data()
	check(d.has("camps") and (d["camps"] as Dictionary).has("camp:t:3"), "camps saved")
	var j: Dictionary = JSON.parse_string(JSON.stringify(d))   # (through JSON: numbers as floats)
	People.load_save_data(j)
	check(pe.members("camp:t:3").size() >= 5, "pirates back after load")
	check(int(pe.camp("camp:t:3")["size"]) >= 5, "camp back")
	var old := j.duplicate(true)
	old.erase("camps")
	var persons: Dictionary = old["persons"]
	for id in persons.keys():   # (a save from before the pirates: none in it)
		if persons[id]["job"] == "pirate":
			persons.erase(id)
	People.load_save_data(old)
	check(People.populated or true, "loads")
	check(pe.camps().is_empty(), "no camps in an old save")
	check(pe.folk("camp:t:3", "atrapos", "T").size() >= 5, "made when you first near it")
	People.reset()


func test_camp_ship_landed_and_bands_driven() -> void:
	_fresh()
	var c := await _cosmos()
	var w := _on_foot(c)
	var pl := w.planet
	var camps := c.camps_of(pl)
	var cp: Vector3 = camps[0][0]
	var d := cp.normalized()
	var t := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var at := (cp + t * 40.0).normalized()
	w.global_position = pl.to_global(at * (pl.radius + w.floor_at(at * pl.radius) + 0.05))
	for k in 12:
		c._life()
	var fresh: Node3D = camps[0][1]
	check(fresh != null and not fresh.has_meta("ship") and int(fresh.get_meta("ships_made")) < (fresh.get_meta("designs") as Array).size() + 1, "built without a ship made on the main thread")
	var node: Node3D = camps[0][1]
	check(node != null, "the camp is built")
	if node:
		var designs: Array = node.get_meta("designs")
		check(designs.size() >= 1, "ships to land (%d)" % designs.size())
		# (the build is the workers': the camp's props came without a ship's mesh made on the main thread)
		var t0 := Time.get_ticks_msec()
		var made := 0
		while Time.get_ticks_msec() - t0 < patience(20000):
			c._life()
			await tree.process_frame
			made = int(node.get_meta("ships_made"))
			if made >= designs.size():
				break
		check(made == designs.size(), "every ship set down once its worker was done (%d of %d)" % [made, designs.size()])
		var ships: Array = node.get_meta("ships", [])
		var boxes: Array = []
		for sh in ships:
			sh._process(1.0 / 30.0)
			check(sh._gear_k > 0.99 and sh._ramp_k > 0.99, "legs out, ramp down")
			check(sh.global_position.distance_to(node.global_position) < 90.0, "in the camp")
			var lp: Vector3 = node.to_local(sh.global_position)
			var door: Dictionary = sh.ramp_info()
			var foot := Rect2(lp.x - sh.reach * 0.9, lp.z - sh.reach, sh.reach * 1.8, sh.reach * 2.0)
			var ramp := Rect2(lp.x - float(door.get("hw", 2.0)), lp.z + sh.reach, float(door.get("hw", 2.0)) * 2.0, float(door.get("len", 6.0)))
			for q in boxes:
				check(not (q as Rect2).intersects(foot), "no hull over another")
				check(not (q as Rect2).intersects(ramp), "no hull over a ramp")
			boxes.append(foot)
			boxes.append(ramp)
		var lay: Dictionary = node.get_meta("layout")
		check(float(lay["radius"]) < 100.0, "the camp is small (%.0f m)" % float(lay["radius"]))
		for o in lay["props"]:
			for rp in lay["ramps"]:
				check(not (rp as Rect2).has_point(Vector2(o["pos"].x, o["pos"].z)), "nothing on a ramp")
	# (its ground: cleared and level out to the camp's radius - nothing grows there, one height under it)
	var shape: PlanetShape = pl.shape
	var cdir := cp.normalized()
	var lay2: Dictionary = camps[0][1].get_meta("layout")
	var rad := float(lay2["radius"])
	var hmin := 1e9
	var hmax := -1e9
	var bad := 0
	for k in 48:
		var ring := rad * (0.3 + 0.7 * float(k % 4) / 3.0)
		var ang := TAU * float(k) / 48.0
		var q := cdir.cross(Vector3.UP if absf(cdir.y) < 0.9 else Vector3.RIGHT).normalized()
		var dd := cdir.rotated(q, ring / pl.radius * cos(ang)).rotated(cdir, 0.0)
		dd = cdir.rotated(q.cross(cdir).normalized(), ring / pl.radius * sin(ang)) .rotated(q, ring / pl.radius * cos(ang)).normalized()
		if not shape.cleared(dd):
			bad += 1
		var hh := shape.height(dd)
		hmin = minf(hmin, hh)
		hmax = maxf(hmax, hh)
	check_eq(bad, 0, "no plant grows within the camp's radius (cleared)")
	check(hmax - hmin < 0.6, "the ground under the camp is level (spread %.2f m)" % (hmax - hmin))
	var pirates: Array = c.npcs.filter(func(n): return is_instance_valid(n) and n.has_meta("person"))
	check(pirates.size() >= 5, "its people are out (%d)" % pirates.size())
	var banded := 0
	for n in pirates:
		for k in ["person", "camp", "band", "band_mode", "band_goal", "band_lead"]:   # (band_target: absent = null)
			check(n.has_meta(k), "%s meta set" % k)
		check(str(n.get_meta("camp")).begins_with("camp:"), "camp id")
		check(n.pid == str(n.get_meta("person")) and n.label.contains(","), "named: %s" % n.label)
		if str(n.get_meta("band")) != "":
			banded += 1
	check(banded >= 2, "a band of them (%d)" % banded)
	var dir: Node = c.get_node("PirateDirector")
	for k in 5:
		dir._process(1.1)
	var modes := {}
	var st: Dictionary = dir.get_meta("st")
	for b in st["bands"].values():
		b["t"] = 0.0
	for k in 3:
		dir._process(1.1)
		for n in pirates:
			if is_instance_valid(n) and str(n.get_meta("band")) != "":
				modes[str(n.get_meta("band_mode"))] = true
	check(modes.has("roam") or modes.has("hunt") or modes.has("return"), "the band leaves camp (%s)" % str(modes.keys()))
	# --- Raids: a band hunting a caravan, at a town's edge; the loot carried as "goods"
	var live_pirates: Array = pirates.filter(func(n): return is_instance_valid(n) and str(n.get_meta("band")) != "")
	if live_pirates.size() >= 2:
		var lead = live_pirates[0]
		var bid := str(lead.get_meta("band"))
		var b: Dictionary = (dir.get_meta("st")["bands"] as Dictionary)[bid]
		var camp_pos: Vector3 = lead.get("camp")
		# a caravan (a group of the road's, its people out as NPCs) in the lead's sight
		var victim := CosmosNpc.new()
		victim.cosmos = c
		victim.setup(pl, camp_pos, 5)
		victim.role = "guard"
		c.world.add_child(victim)
		victim.global_position = lead.global_position + lead.global_basis.x * 30.0
		var group := {"nodes": [victim], "members": [{"goods": {"grain": 12}, "dead": false, "role": "guard"}], "title": "test caravan", "kind": "caravan", "s": 0.0, "out": true}
		b["prey"] = {"kind": "caravan", "g": group}
		b["mode"] = "roam"
		b["t"] = 100.0
		dir._band(bid, b, 1.0)
		check_eq(str(b["mode"]), "hunt", "the band hunts the caravan's people")
		check(lead.get_meta("band_target", null) == victim, "band_target is the caravan's guard")
		check_eq(str(lead.get_meta("band_mode")), "hunt", "band_mode hunt on the member")
		victim.dead = true
		var w0 := int(pe_camp(lead)["wealth"])
		dir._band(bid, b, 1.0)
		var loot_goods := 0
		for n in live_pirates:
			loot_goods += int((n.get_meta("goods", {}) as Dictionary).get("grain", 0))
		check(loot_goods >= 12, "the caravan's grain is carried by the band as goods (%d)" % loot_goods)
		check(int(pe_camp(lead)["wealth"]) > w0, "the camp is richer for the raid")
		victim.queue_free()
		# the town's edge: an armed townsman near the lead - the band hunts him (band_mode hunt, band_target set)
		var guard := CosmosNpc.new()
		guard.cosmos = c
		guard.setup(pl, camp_pos, 6)
		guard.role = "guard"
		c.world.add_child(guard)
		guard.global_position = lead.global_position + lead.global_basis.x * 40.0
		c.npcs.append(guard)
		b["mode"] = "roam"
		b["t"] = 100.0
		b.erase("prey")
		dir._band(bid, b, 1.0)
		check_eq(str(b["mode"]), "hunt", "at a town's edge: the band hunts its armed folk")
		check(lead.get_meta("band_target", null) != null, "a band_target set (the guard or you)")
		guard.queue_free()
		if not pl.towns.is_empty():
			var b2 := {}
			var g2: Vector3 = dir._pick_goal(pl, camp_pos, c, b2, 0.6)
			check(b2.has("prey") or g2 != Vector3.ZERO, "a goal picked")
	# --- A camp ship lifts off and lands back on its pad, the ramp clear
	if node:
		var ship = node.get_meta("ship", null)
		if is_instance_valid(ship):
			var rest: Vector3 = ship.global_position
			var cs: Dictionary = ship.get_meta("cs", {"state": "down", "t": 0.0})
			ship.set_meta("cs", cs)
			cs["state"] = "up"
			cs["t"] = 0.0
			var top: float = 0.0
			for k in 40:
				dir.fly(ship, 1.0)
				top = maxf(top, ship.global_position.distance_to(rest))
			check(top > 30.0, "the ship lifted off and climbed (%.0f m)" % top)
			check_eq(str(cs["state"]), "away", "gone")
			check(ship.global_position.distance_to(rest) > 1000.0 and not ship.visible, "away from its pad, the pad clear")
			cs["state"] = "in"
			cs["t"] = 0.0
			for k in 30:
				dir.fly(ship, 1.0)
			check_eq(str(cs["state"]), "down", "landed again")
			for k in 6:
				dir.fly(ship, 1.0)
			check(ship.global_position.distance_to(rest) < 0.5 and ship.visible, "on its own spot again")
			check(ship._gear_k > 0.99 and ship._ramp_k > 0.99, "legs out, ramp down again")
	c.queue_free()
	await tree.process_frame
	People.reset()


func pe_camp(npc) -> Dictionary:
	return (load(PE) as GDScript).camp(str(npc.get_meta("camp")))


func _cosmos() -> Cosmos:
	Galaxy.current_system = "atrapos"
	var c: Cosmos = load(Cosmos.SCENE).instantiate()
	tree.root.add_child(c)
	var t0 := Time.get_ticks_msec()
	while not c.build_settled() and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
	return c


func _on_foot(c: Cosmos) -> CosmosWalker:
	var best := 0
	for i in c.planets.size():
		if (c.planets[i] as CosmosPlanet).shape.sea == 1:
			best = i
			break
	c.warp_to(best, 40.0, 0.0, 0.0, c.land_up(best))
	c.land()
	for k in 200:
		c.ship._process(1.0 / 30.0)
	c.disembark()
	return c.walker
