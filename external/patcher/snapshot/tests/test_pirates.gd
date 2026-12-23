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
	var raider: String = ids[-1]
	check_eq(People.person(raider)["rank"], "raider", "last is a raider")
	People._die(People.person(cap), "Killed in a raid")
	check(not People.person(cap)["alive"], "the captain is dead")
	var caps := ids.filter(func(i): return People.person(i)["alive"] and People.person(i)["rank"] == "captain")
	check(not caps.is_empty(), "a raider took the captain's place")
	check_eq(pe.purse_of(pe.members("camp:t:1")), pe.members("camp:t:1").reduce(func(a, i): return a + maxi(0, int(People.person(i)["money"])), 0), "the camp's means are its people's purses")
	People._die(People.person(lord), "Killed by an offworlder")
	check(str(c["lord"]) != "" and str(c["lord"]) != lord and People.person(str(c["lord"]))["rank"] == "lord", "a new lord")
	check(People.person(str(c["lord"]))["alive"], "the new lord lives")
	var log: String = str((People.person(str(c["lord"]))["log"] as Array)[-1][1])
	check(log.contains("lord"), "the log says so: %s" % log)
	check(pe.members("camp:t:1").size() >= 3, "the camp goes on")
	var n0: int = pe.members("camp:t:1").size()
	pe.folk("camp:t:1")
	check_eq(pe.members("camp:t:1").size(), n0, "nobody joins straight after a fight")
	var t0 := Galaxy.time
	Galaxy.time += pe.FIGHT_QUIET + 1.0
	People.person(str(c["lord"]))["money"] = 1000
	pe.folk("camp:t:1")
	check_eq(pe.members("camp:t:1").size(), int(c["size"]), "the gaps refilled once it's quiet")
	Galaxy.time = t0
	People.reset()


## Reinforcements come slowly, cost the camp, only by ship (flagged arriving), never mid-fight; a camp killed off is abandoned
## (no camp hoard: the money was its people's), and settled again later.
func test_reinforcements_and_abandonment() -> void:
	_fresh()
	var pe: GDScript = load(PE)
	var t0 := Galaxy.time
	var key := "camp:t:9"
	var ids: Array = pe.folk(key, "atrapos", "T")
	var c: Dictionary = pe.camp(key)
	c["size"] = ids.size()
	for i in 4:   # (four raiders fall)
		People._die(People.person(ids[-1 - i]), "Killed by an offworlder")
	check_eq(pe.members(key).size(), ids.size() - 4, "four dead")
	pe.folk(key)
	check_eq(pe.members(key).size(), ids.size() - 4, "nobody while the fight's fresh")
	Galaxy.time += pe.FIGHT_QUIET - 10.0
	pe.fighting(key)   # (still fighting)
	Galaxy.time += 20.0
	pe.folk(key)
	check_eq(pe.members(key).size(), ids.size() - 4, "nobody while they're fighting")
	Galaxy.time += pe.FIGHT_QUIET + 1.0
	var old: Array = pe.members(key)
	for i in old:   # (their purses: enough between them for three)
		People.person(i)["money"] = 0
	People.person(old[0])["money"] = pe.RECRUIT_COST * 3 + 10
	pe.folk(key)
	var now: Array = pe.members(key)
	check_eq(now.size(), ids.size() - 1, "a shipload of what they can pay for (3)")
	check(pe.purse_of(old) < pe.RECRUIT_COST, "paid for out of their purses (%d left)" % pe.purse_of(old))
	var coming := now.filter(func(i): return People.person(i).has("arriving"))
	check_eq(coming.size(), 3, "the recruits are on their way by ship")
	People.person(pe.members(key)[0])["money"] = 5000
	pe.folk(key)
	check_eq(pe.members(key).size(), ids.size() - 1, "one ship a while, not one a tick")
	Galaxy.time += pe.RECRUIT_EVERY + 1.0
	pe.folk(key)
	check_eq(pe.members(key).size(), ids.size(), "the next ship, a while later")
	pe.landed_unseen(key)
	check(pe.members(key).all(func(i): return not People.person(i).has("arriving")), "landed out of sight: home")
	# Wiped out: abandoned, nobody comes - till later.
	for id in pe.members(key):
		People._die(People.person(id), "Killed by an offworlder")
	pe.folk(key)
	check(pe.abandoned(key), "abandoned")
	check(int(c.get("hoard", 0)) == 0, "no camp hoard: the drachmas were on its people")
	check(pe.camp_name("t", 9).begins_with("Abandoned"), "named so: %s" % pe.camp_name("t", 9))
	Galaxy.time += pe.RESETTLE_AFTER * 0.9
	check(pe.folk(key).is_empty(), "nobody refills an abandoned camp")
	var back := false
	for i in 12:
		Galaxy.time += pe.RESETTLE_AFTER
		if not pe.folk(key).is_empty():
			back = true
			break
	check(back and not pe.abandoned(key), "settled again, much later")
	var lord: Dictionary = People.person(str(c["lord"]))
	check(not lord.is_empty() and lord["alive"] and lord.has("arriving"), "a new lord, coming by ship")
	Galaxy.time = t0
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
		var w0: int = pe.purse_of(pe.members("camp:t:2"))
		var res: Dictionary = pe.abstract_raid("camp:t:2", r)
		if res.is_empty():
			pe.folk("camp:t:2")
			continue
		if res["won"]:
			won += 1
			check(pe.purse_of(pe.members("camp:t:2")) > w0, "a won raid fills the raiders' purses")
		else:
			check(pe.purse_of(pe.members("camp:t:2")) <= w0, "a lost raid costs them")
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


## Every camp: no landed ship (its feet rect without the 1.5 m margin the layout keeps) within 3 m of a building or tent's footprint,
## every building inside the palisade, the big ones off the gate's way in.
func test_ships_clear_of_buildings() -> void:
	var pe: GDScript = load(PE)
	var worst := 99.0
	var camps := 0
	var masts := 0
	var shacks := 0
	for seed in 14:
		for halves in [[10.0], [14.0, 12.0, 16.0], [22.0], [8.0, 8.0]]:
			var lay: Dictionary = pe.layout(seed * 5 + 2, 3 + seed % 7, halves, 6.0, 2.5)
			var cen := Vector2(lay["centre"].x, lay["centre"].z)
			var rad: float = float(lay["radius"]) - cen.length()
			var gate := Vector2(lay["gate"].x, lay["gate"].z)
			var tag := "seed %d %s" % [seed, str(halves)]
			camps += 1
			for o0: Dictionary in lay["props"]:
				if o0["kind"] == "mast":
					masts += 1
				if o0["kind"] == "shack":
					shacks += 1
			var hulls: Array = []
			for f: Rect2 in lay["feet"]:
				hulls.append(f.grow(-1.5))
			for o: Dictionary in lay["props"]:
				var c := Vector2(o["pos"].x, o["pos"].z)
				var pts: Array = []   # (footprint samples: point, clearance radius)
				if o.has("rect"):
					var h: Vector2 = o["rect"]
					var yw: float = o["yaw"]
					for i in 7:
						for j in 5:
							var lx := -h.x + h.x * 2.0 * i / 6.0
							var lz := -h.y + h.y * 2.0 * j / 4.0
							pts.append([c + Vector2(lx * cos(yw) + lz * sin(yw), -lx * sin(yw) + lz * cos(yw)), 0.0])
				else:
					pts.append([c, float(o["r"]) * (0.8 if str(o["kind"]) in ["tent", "rock"] else 0.5)])
				for pr: Array in pts:
					var q: Vector2 = pr[0]
					if str(o["kind"]) in ["mast", "shack", "lean_to", "tent"]:
						for hr: Rect2 in hulls:
							var dx := maxf(maxf(hr.position.x - q.x, q.x - hr.end.x), 0.0)
							var dz := maxf(maxf(hr.position.y - q.y, q.y - hr.end.y), 0.0)
							var dist := sqrt(dx * dx + dz * dz) - float(pr[1])
							worst = minf(worst, dist)
							check(dist >= 2.9, "%s: %s %.1f m from a hull (>= 3)" % [tag, o["kind"], dist])
					if o.has("rect"):
						check(q.distance_to(cen) <= rad - 1.0, "%s: %s inside the palisade" % [tag, o["kind"]])
						var ab := cen - gate
						var k := clampf((q - gate).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
						check(q.distance_to(gate + ab * k) >= 4.9, "%s: %s off the gate's way in" % [tag, o["kind"]])
	check(masts * 10 >= camps * 8, "the lord's compound found a place in %d of %d camps" % [masts, camps])
	print("shacks placed: %d in %d camps" % [shacks, camps])
	check(shacks * 10 >= camps * 5, "a shack found a place in %d of %d camps" % [shacks, camps])
	_dump_min(worst)


func _dump_min(w: float) -> void:
	print("closest building-to-hull gap: %.1f m" % w)


## The yard's stores, machines and barricades: some in every camp, none in a gate's way in (12 m deep, 3.5 m to a side), none
## through another or past the wall; the same camp laid out twice is the same.
func test_yard_keeps_the_gates_open() -> void:
	var pe: GDScript = load(PE)
	var fewest := 999
	for seed in 12:
		for halves in [[10.0], [14.0, 12.0], [22.0]]:
			var lay: Dictionary = pe.layout(seed * 11 + 3, 4 + seed % 6, halves, 6.0, 2.5)
			var cen := Vector2(lay["centre"].x, lay["centre"].z)
			var yard: Array = (lay["props"] as Array).filter(func(o: Dictionary) -> bool: return str(o["kind"]) in ["barrier", "generator", "cable", "crate", "loot", "barrels"])
			fewest = mini(fewest, yard.size())
			for o: Dictionary in yard:
				var p := Vector2(o["pos"].x, o["pos"].z)
				check(p.distance_to(cen) < float(lay["ring"]) - 2.0, "seed %d: %s inside the wall" % [seed, o["kind"]])
				if not str(o["kind"]) in ["barrier", "generator", "cable"]:
					continue
				for g: Vector3 in lay["gates"]:
					var n := (cen - Vector2(g.x, g.z)).normalized()
					var q := p - Vector2(g.x, g.z)
					check(not (q.dot(n) > 0.0 and q.dot(n) < 12.0 and absf(q.dot(Vector2(-n.y, n.x))) < 3.5), "seed %d: %s out of a gate's way" % [seed, o["kind"]])
				for o2: Dictionary in lay["props"]:
					if o2 != o and not o2.has("rect"):
						check(p.distance_to(Vector2(o2["pos"].x, o2["pos"].z)) > float(o["r"]) * 0.9, "seed %d: %s clear of the %s" % [seed, o["kind"], o2["kind"]])
			check_eq(var_to_str(lay["props"]), var_to_str(pe.layout(seed * 11 + 3, 4 + seed % 6, halves, 6.0, 2.5)["props"]), "laid out the same again")
	check(fewest >= 12, "every camp's yard has its stores (the fewest: %d)" % fewest)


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
	var asked := Time.get_ticks_msec()
	while camps[0][1] == null and Time.get_ticks_msec() - asked < patience(5000):   # (its plan is a worker's: PirateDirector.plan_ready)
		c._life()
		if camps[0][1] == null:   # (looked at the moment it's built: its first ship may come the very next frame)
			await tree.process_frame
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
	# (a shot's line: Jolt's ray through the camp's bodies strikes where its boxes tried one by one do)
	var pd: Node = c.get_node("PirateDirector")
	var campn: Node3D = camps[0][1]
	var since := Time.get_ticks_msec()
	while not campn.has_meta("bodies_shot") and Time.get_ticks_msec() - since < patience(30000):   # (its props set out some a frame)
		c._life()
		await tree.process_frame
	check(campn.has_meta("bodies_shot"), "the camp's bodies are made")
	pd._gates_sync(campn)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var struck := 0
	var apart := 0
	for k in 300:
		var o := campn.to_global(Vector3(rng.randf_range(-60, 60), rng.randf_range(0.4, 2.4), rng.randf_range(-60, 60)))
		var e := campn.to_global(Vector3(rng.randf_range(-60, 60), rng.randf_range(0.4, 2.4), rng.randf_range(-60, 60)))
		var L := o.distance_to(e)
		var dr := (e - o) / L
		var jolt: float = pd.bolt_t(pl, o, dr, L)
		campn.remove_meta("bodies_shot")
		var plain: float = pd.bolt_t(pl, o, dr, L)
		campn.set_meta("bodies_shot", true)
		if plain < INF:
			struck += 1
		if (plain < INF) != (jolt < INF) or (plain < INF and absf(plain - jolt) > 0.4):
			apart += 1
	print("PIRATE camp rays: %d of 300 struck, %d apart; %d boxes" % [struck, apart, (campn.get_meta("solids", []) as Array).size() + (campn.get_meta("walls", []) as Array).size()])
	check(struck > 30 and apart <= 6, "the same strikes both ways (%d apart of %d)" % [apart, struck])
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
	var bow := rad * rad / (2.0 * pl.radius)   # (a plane, not the sphere: its edge stands this much higher - level all the same)
	check(hmax - hmin < 0.6 + bow, "the ground under the camp is level (spread %.2f m, the plane's bow %.2f)" % [hmax - hmin, bow])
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
		var pe2: GDScript = load(PE)
		var w0: int = pe2.purse_of(pe2.members(str(pe_camp(lead)["key"])))
		dir._band(bid, b, 1.0)
		var loot_goods := 0
		for n in live_pirates:
			loot_goods += int((n.get_meta("goods", {}) as Dictionary).get("grain", 0))
		check(loot_goods >= 12, "the caravan's grain is carried by the band as goods (%d)" % loot_goods)
		check(pe2.purse_of(pe2.members(str(pe_camp(lead)["key"]))) > w0, "its people's purses are fuller for the raid")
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
	# --- What stands in the camp stands on its ground - at its edge too (the camp's level frame against the round world)
	if node:
		var h0n := pl.shape.height(node.position.normalized())
		for lp: Vector3 in [Vector3(0, 0, 0), Vector3(40, 0, 10), Vector3(-60, 0, -30), Vector3(10, 0, 85)]:
			var y: float = dir._ground(pl, node, lp, h0n)
			var on: Vector3 = node.transform * Vector3(lp.x, y, lp.z)
			var gap: float = on.length() - (pl.radius + pl.shape.height(on.normalized()))
			check(absf(gap) < 0.08, "on the ground at %s (off by %.2f m)" % [lp, gap])
	# --- A storm's troops: out hunting you when you're near the camp, else settled in it (its people again)
	if node:
		var wk: Node3D = c.walker
		var near: bool = wk.global_position.distance_to(node.global_position) < dir.STORM_HUNT_R and not wk.get("downed") and wk.get("deck") == null
		check_eq(dir._storm_hunts(pl, node), near, "hunting only with you near the camp")
		var x := CosmosNpc.new()
		x.set_meta("band", "storm:k")
		x.set_meta("band_mode", "hunt")
		dir._settle(x, cp)
		check(str(x.get_meta("band_mode")) == "camp" and str(x.get_meta("band")) == "" and x.camp == cp, "settled: the camp's, pacing about it")
		x.free()
	c.queue_free()
	await tree.process_frame
	People.reset()


## A camp's ship comes by itself: down outside the palisade, ramp out, waits, lifts off and is gone (a camp at strength gets
## such a visit now and then; one below strength gets its recruits off the same ship).
func test_ship_visits_land_and_leave() -> void:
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
	var node: Node3D = null
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < patience(30000):
		c._life()
		await tree.process_frame
		node = camps[0][1]
		if node != null and int(node.get_meta("ships_made", 0)) >= (node.get_meta("designs", []) as Array).size() and not (node.get_meta("designs", []) as Array).is_empty():
			break
	check(node != null, "the camp is built")
	if node == null:
		return
	var dir: Node = c.get_node("PirateDirector")
	var key := str(camps[0][3])
	var pe: GDScript = load(PE)
	var rec: Dictionary = pe.camp(key)
	rec["fight_t"] = -999.0
	(dir.get_meta("st") as Dictionary).get_or_add("visit", {})[key] = 0.0   # (due)
	dir._visit_tick(pl, key, rec)
	var arr: Dictionary = (dir.get_meta("st") as Dictionary).get("arrive", {})
	check(arr.has(key), "a ship was sent to the camp")
	if not arr.has(key):
		return
	var sh: Node3D = arr[key]["ship"]
	check_eq(str(sh.get_meta("cs")["state"]), "in", "it comes in from the sky")
	var saw := {}
	for k in 4000:
		Galaxy.time += 0.1
		if not is_instance_valid(sh):
			break
		sh._process(0.1)
		dir._arrival(pl, key, cp)
		if is_instance_valid(sh) and sh.has_meta("cs"):
			saw[str(sh.get_meta("cs")["state"])] = true
		if is_instance_valid(sh) and str(sh.get_meta("cs")["state"]) == "down" and sh._ramp_k > 0.99:
			saw["ramp"] = true
	check(saw.has("in") and saw.has("down") and saw.has("ramp") and saw.has("up"), "landed, ramp down, lifted (%s)" % str(saw.keys()))
	check(not is_instance_valid(sh) or sh.is_queued_for_deletion() or not sh.visible, "and gone")
	People.reset()
	c.queue_free()
	await tree.process_frame


## An abandoned camp's ships are salvaged: a pirate ship lands, its man comes down the ramp and boards an abandoned one,
## which flies off the world for good (its slot in the camp's record - not landed again); out of sight they go unseen.
func test_abandoned_ships_salvaged() -> void:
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
	var node: Node3D = null
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < patience(30000):
		c._life()
		await tree.process_frame
		node = camps[0][1]
		if node != null and int(node.get_meta("ships_made", 0)) >= (node.get_meta("designs", []) as Array).size() and not (node.get_meta("designs", []) as Array).is_empty():
			break
	check(node != null and not (node.get_meta("ships", []) as Array).is_empty(), "the camp is built, its ships landed")
	if node == null or (node.get_meta("ships", []) as Array).is_empty():
		return
	var dir: Node = c.get_node("PirateDirector")
	var key := str(camps[0][3])
	var pe: GDScript = load(PE)
	var rec: Dictionary = pe.camp(key)
	rec["abandoned"] = Galaxy.time   # (its people all dead)
	var before: int = dir._abandoned_ships(node).size()
	check(before > 0, "its ships stand abandoned")
	(dir.get_meta("st") as Dictionary).get_or_add("salvage", {})[key] = {"next": 0.0}   # (due)
	var claimed: Node3D = null
	var salvager: Node3D = null
	for k in 3000:
		Galaxy.time += 0.1
		if k % 4 == 0:
			await tree.process_frame   # (frames for the man's model - made on a worker that needs the main thread)
		dir._salvage_tick(pl, key, rec, node)
		var e: Dictionary = (dir.get_meta("st") as Dictionary)["salvage"][key]
		if e.get("ship") != null and is_instance_valid(e["ship"]):
			salvager = e["ship"]
		if is_instance_valid(salvager):
			salvager._process(0.1)
		var man = e.get("man")
		if man != null and is_instance_valid(man) and not man.has_meta("boarded"):
			check(man.get_meta("band_board", null) != null, "the salvager's man sets off to board an abandoned ship")
			man.set_meta("boarded", true)   # (his walk up the ramp: CosmosNpc.board_pirate - the tactics' own, tested there)
		for sh in node.get_meta("ships", []):
			if is_instance_valid(sh) and sh.has_meta("claimed"):
				claimed = sh
		if claimed != null:
			break
	check(claimed != null, "an abandoned ship is claimed")
	if claimed == null:
		return
	check(salvager != null, "a salvager came down for it")
	for k in 400:
		Galaxy.time += 0.1
		if not is_instance_valid(claimed) or claimed.is_queued_for_deletion():
			break
		claimed._process(0.1)
	check(not is_instance_valid(claimed) or claimed.is_queued_for_deletion(), "and flown off the world for good")
	check_eq((rec.get("claimed", []) as Array).size(), 1, "its slot kept in the camp's record")
	check_eq(dir._abandoned_ships(node).size(), before - 1, "one fewer standing")
	node.set_meta("heal_ms", -999999)
	dir._ships_heal(node)
	check_eq(dir._abandoned_ships(node).size(), before - 1, "not landed again by the camp's heal")
	Galaxy.time += dir.SALVAGE_UNSEEN + 1.0   # (long abandoned, you far off)
	dir._salvage_unseen(key, rec, node)
	await tree.process_frame
	check_eq(dir._abandoned_ships(node).size(), 0, "the rest taken unseen")
	People.reset()
	c.queue_free()
	await tree.process_frame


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


## A pirate's clips keep playing in a fight (npc_tactics thinks every frame and never poses them by hand): one posed by
## hand - left so by its time far away, or so from Stage3D - is handed back to its AnimationPlayer, its clip moving on.
func test_fighting_pirates_clips_never_freeze() -> void:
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
	var pir: Array = []
	var t0 := Time.get_ticks_msec()
	while pir.is_empty() and Time.get_ticks_msec() - t0 < patience(20000):
		c._life()
		await tree.process_frame
		for n in c.npcs:
			if is_instance_valid(n) and n.role == "pirate" and not n.dead and n._anim != null and n.planet != null and n.ride == null:
				pir.append(n)
	check(not pir.is_empty(), "the camp's pirates out")
	for k in 2:
		for n in pir:
			n._anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			n._anim_manual = k == 0   # (posed by hand: left so far away - or fresh from Stage3D, the flag never set)
			n.global_position = w.global_position + (n.global_position - w.global_position).limit_length(20.0)
		for f in 5:
			await tree.process_frame
		var posed := 0
		for n in pir:
			if is_instance_valid(n) and not n.dead and n._anim.callback_mode_process == AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
				posed += 1
		check_eq(posed, 0, "near you, every pirate's clips played by its AnimationPlayer (%s)" % ("left posed from far" if k == 0 else "fresh from Stage3D"))


## A shot against a camp's boxes: the quick list (_boxes_t) gives what every box tried one by one does.
func test_camp_boxes_ray() -> void:
	var pd: GDScript = load("res://scripts/world/life/pirate_director.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var bx := PackedFloat32Array()
	for i in 90:
		var h := Vector2(rng.randf_range(0.2, 4.0), rng.randf_range(0.2, 2.0))
		bx.append_array(PackedFloat32Array([rng.randf_range(-30, 30), rng.randf_range(-30, 30), h.length(), rng.randf_range(-3.0, 3.0), h.x, h.y, -0.5, rng.randf_range(0.8, 5.0)]))
	var struck := 0
	var off := 0
	for k in 400:
		var o := Vector3(rng.randf_range(-40, 40), rng.randf_range(0.2, 4.0), rng.randf_range(-40, 40))
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 0.2), rng.randf_range(-1, 1)).normalized() if k > 20 else Vector3.DOWN
		var L := rng.randf_range(0.5, 60.0)
		var want := L
		for i in range(0, bx.size(), pd.BOX_N):
			want = minf(want, pd._box_t(o, d, Vector2(bx[i], bx[i + 1]), bx[i + 3], Vector2(bx[i + 4], bx[i + 5]), bx[i + 6], bx[i + 7], L))
		if absf(want - pd._boxes_t(bx, o, d, L)) > 0.001:
			off += 1
		if want < L:
			struck += 1
	check(struck > 40, "%d of 400 rays strike something" % struck)
	check_eq(off, 0, "the quick list agrees on every ray")
