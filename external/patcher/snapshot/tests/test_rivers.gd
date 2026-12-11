extends TestCase
## Minoa's canals and the rivers (TownCanal, PlanetWater, SeaPorts, river_traffic.gd, river_boats.gd): a city's canals
## wide enough for two river boats, its crossings vaults they pass under; on a world with rivers its ring's outlet dug
## out to a river (the cut); the rivers wider downstream, the big ones forking - a delta to the sea, an island's second
## channel - water all the way; a harbour by a river's mouth; the barges' ways from a city to another and to the
## harbour on the water all the way, timetabled (the same at the same time); a barge ridden - off onto its berth's
## steps and back, sat on a thwart, carried along its way on its deck.

const RT_PATH := "res://scripts/world/sea/river_traffic.gd"

var _old_system := ""
static var _made := {}   # (Amnissos's ground and water: made once for the file's tests)


func setup() -> void:
	_old_system = Galaxy.current_system
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)
	Cosmos.arrive_from = ""


func teardown() -> void:
	Galaxy.current_system = _old_system
	Cosmos.arrive_from = ""


## Amnissos as CosmosPlanet makes it: its towns levelled, its water, its harbours (with any by a river's mouth).
func _amnissos() -> Dictionary:
	if not _made.is_empty():
		return _made
	for r in Cosmos.planet_records(Galaxy.HOME):
		if str(r.get("name", "")) == "Amnissos":
			var sh := PlanetShape.of(r, false)
			var towns := CosmosTown.sites(sh, r, Galaxy.owner_of(str(r.get("system", Galaxy.HOME))))
			sh.set_flats(CosmosTown.flats_of(towns, sh.radius))
			sh.water = PlanetWater.make(sh)
			var ports := SeaPorts.dry(sh, SeaPorts.of(sh, r, towns))
			sh.set_flats(CosmosTown.flats_of(towns, sh.radius) + SeaPorts.flats_of(ports, sh.radius))
			_made = {"rec": r, "shape": sh, "towns": towns, "ports": ports}
	return _made


func test_minoan_canals_wide_enough_for_two_boats() -> void:
	for seed in [1, 4, 9]:
		var cs := TownCanal.plan("city", "minoa", seed)
		check(not cs.is_empty(), "a Minoan city has canals (seed %d)" % seed)
		for cn: Dictionary in cs:
			check(float(cn["hw"]) * 2.0 >= 6.8 - 0.01, "seed %d: a canal 6.8 m of water across at least (%.1f m)" % [seed, float(cn["hw"]) * 2.0])
			var barge: Dictionary = SeaShipLook.KINDS["barge"]
			check(float(cn["hw"]) * 2.0 > float(barge["beam"]) * 2.0 + 0.5, "seed %d: two barges (%.1f m across) pass in it" % [seed, float(barge["beam"])])
		var P := TownPlaces.plan("city", "minoa", seed)
		check(not (P["vaults"] as Array).is_empty(), "seed %d: its crossings vaulted" % seed)
		# (under a vault's deck: the barge's height over the water, its stem's the highest)
		var clear := TownCanal.QUAY - TownCanal.DECK - TownPlaces.WATER_Y
		check(clear > 1.5, "a vault's soffit %.2f m over the water (a barge's stem 1.5)" % clear)
	var v := TownCanal.plan("village", "minoa", 3)
	check(v.all(func(cn): return float(cn["hw"]) < 1.5), "a village's channels stay narrow")


func test_a_city_on_a_river_world_opens_onto_a_river() -> void:
	var A := _amnissos()
	var sh: PlanetShape = A["shape"]
	var towns: Array = A["towns"]
	var w := sh.water
	var cities := 0
	var cut_n := 0
	var into_river := 0
	for ti in towns.size():
		var t: Dictionary = towns[ti]
		if str(t["kind"]) != "city" or str(t.get("empire", "")) != "minoa":
			continue
		cities += 1
		var plan := TownCanal.plan("city", "minoa", int(t["seed"]), true)
		check(plan.any(func(cn): return bool(cn.get("outlet", false))), "%s: its canals' outlet (on a world with rivers)" % t["name"])
		var cut := -1
		for ri in w.rivers.size():
			if str(w.rivers[ri]["kind"]) == "cut" and int(w.rivers[ri]["town"]) == ti:
				cut = ri
		if cut < 0:
			continue
		cut_n += 1
		var rv: Dictionary = w.rivers[cut]
		# (its first point at the outlet's end, its water level with the canals')
		var xf := CosmosTown.frame(t, sh.radius)
		var end := xf * Vector3(-TownCanal.OUT_END, TownPlaces.WATER_Y, TownCanal.out_z("city", "minoa"))
		var f := int(rv["first"])
		check_lt(w.pts[f].normalized().angle_to(end.normalized()) * sh.radius, 12.0, "%s: its cut starts at the outlet's end" % t["name"])
		check_lt(absf(w.lvl[f] + sh.radius - end.length()), 0.6, "%s: the cut's water level with the canals'" % t["name"])
		var dry := 0
		for i in range(f, f + int(rv["count"]), 3):
			var d := w.pts[i] / sh.radius
			if sh.height(d) > w.lvl[i] - 0.3:
				dry += 1
		check_lt(float(dry), maxf(2.0, int(rv["count"]) / 3 * 0.1), "%s: its cut's bed under its water (%d dry of %d)" % [t["name"], dry, int(rv["count"]) / 3])
		if str(rv["into"]) == "river":
			into_river += 1
	check(cities >= 2, "Amnissos has Minoan cities (%d)" % cities)
	check_eq(cut_n, cities, "every one's outlet dug out to the water")
	check(into_river >= 1, "a cut dug over to a river (%d)" % into_river)
	# On a world with no rivers the canals stay a ring (no outlet).
	check(not TownCanal.plan("city", "minoa", 4).any(func(cn): return bool(cn.get("outlet", false))), "no outlet where there are no rivers")


func test_rivers_widen_downstream() -> void:
	var w: PlanetWater = _amnissos()["shape"].water
	var long := 0
	var wider := 0
	var never_narrower := 0
	var all_n := 0
	for rv: Dictionary in w.rivers:
		if str(rv["kind"]) != "river":
			continue
		var f := int(rv["first"])
		var last := f + int(rv["count"]) - 1
		if float(rv["length"]) > 400.0:
			long += 1
			if w.hw[last] > w.hw[f] * 1.2:
				wider += 1
		var ok := true
		for i in range(f + 1, last + 1):
			if w.hw[i] < w.hw[i - 1] - 0.01:
				ok = false
		if ok:
			never_narrower += 1
		all_n += 1
	check(long >= 3, "long rivers (%d)" % long)
	check_eq(wider, long, "each over 400 m a fifth again as wide at its mouth as at its spring")
	check_eq(never_narrower, all_n, "no river narrowing on its way down")


func test_rivers_fork_with_water_all_the_way() -> void:
	var sh: PlanetShape = _amnissos()["shape"]
	var w := sh.water
	var forks := 0
	var deltas := 0
	for ri in w.rivers.size():
		var rv: Dictionary = w.rivers[ri]
		var kind := str(rv["kind"])
		if kind != "delta" and kind != "braid":
			continue
		forks += 1
		if kind == "delta":
			deltas += 1
			check_eq(str(rv["into"]), "sea", "a delta's branch runs into the sea")
		else:
			check(int(rv["join"]) >= 0, "an island's channel rejoins its river")
		var f := int(rv["first"])
		var n := int(rv["count"])
		var fr := int(rv["from"])
		check(fr >= 0 and w.pts[f].distance_to(w.pts[fr]) < 1.0, "a %s leaves its river at one of its points" % kind)
		check_lt(absf(w.lvl[f] - w.lvl[fr]), 0.01, "...at its water's level")
		var wet := 0
		var bed := 0
		for i in range(f, f + n):
			var d := w.pts[i] / sh.radius
			if w.level(d) > -INF or sh.height(d) < 0.0:
				wet += 1
			if sh.height(d) < w.lvl[i] - 0.2:
				bed += 1
		check_eq(wet, n, "a %s: water all the way along it" % kind)
		check(bed >= n * 0.9, "a %s: its bed under its water (%d of %d)" % [kind, bed, n])
	check(forks >= 2, "the big rivers fork (%d)" % forks)
	check(deltas >= 1, "a delta at a mouth (%d)" % deltas)


func test_a_harbour_by_a_river_mouth() -> void:
	var A := _amnissos()
	var sh: PlanetShape = A["shape"]
	var w := sh.water
	var found := 0
	for p: Dictionary in A["ports"]:
		if int(p.get("river", -1)) < 0:
			continue
		found += 1
		var m: Vector3 = w.pts[int(p["river"])].normalized()
		check_lt((p["dir"] as Vector3).angle_to(m) * sh.radius, 450.0, "%s: by its river's mouth" % p["name"])
		check(str(p["name"]).contains("river"), "%s: named for it" % p["name"])
	check(found >= 1, "a river harbour by a mouth (%d)" % found)


func test_barges_sail_city_to_city_and_to_the_harbour_on_the_water() -> void:
	var A := _amnissos()
	var sh: PlanetShape = A["shape"]
	var RT: GDScript = load(RT_PATH)
	var lines: Array = RT.lines(sh, A["towns"], A["ports"])
	var towns := 0
	var harbour := 0
	for ln: Dictionary in lines:
		if ln["b"][0] == "town":
			towns += 1
		else:
			harbour += 1
		for leg in 2:
			var tr: PackedVector3Array = ln["tracks"][leg]
			var dry := 0
			for i in tr.size():
				if sh.height(tr[i].normalized()) > tr[i].length() - sh.radius + 0.25:
					dry += 1
			check(dry <= tr.size() / 50, "%s: on the water all the way (%d of %d points over the ground)" % [ln["id"], tr.size() - dry, tr.size()])
			var big := 0.0
			for i in range(1, tr.size()):
				big = maxf(big, tr[i].distance_to(tr[i - 1]))
			check_lt(big, 40.0, "%s: no jumps along its way" % ln["id"])
		# (the timetable: moored at its berth, then under way - the same place at the same time)
		var s0: Dictionary = RT.state(ln, -float(ln["phase"]) + 1.0)
		check(bool(s0["moored"]), "%s: moored at the start of its round" % ln["id"])
		var s1: Dictionary = RT.state(ln, -float(ln["phase"]) + float(ln["stay"]) + 60.0)
		check(not bool(s1["moored"]) and float(s1["speed"]) > 0.5, "%s: under way after its stay" % ln["id"])
		check_eq(RT.state(ln, 1234.5)["pos"], RT.state(ln, 1234.5)["pos"], "the same at the same time")
	check(towns >= 1, "barges between two cities (%d)" % towns)
	check(harbour >= 1, "barges down to a harbour (%d)" % harbour)
	check(lines.size() <= 24, "a few a connection (%d)" % lines.size())


func _frames(n: int) -> void:
	for i in n:
		await tree.process_frame


func _cosmos() -> Cosmos:
	Galaxy.current_system = Galaxy.HOME
	var c: Cosmos = load(Cosmos.SCENE).instantiate()
	tree.root.add_child(c)
	var t0 := Time.get_ticks_msec()
	while not c.build_settled() and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
	return c


func _amnissos_in(c: Cosmos) -> CosmosPlanet:
	for p: CosmosPlanet in c.planets:
		if str(p.rec.get("name", "")) == "Amnissos":
			return p
	return null


## You ride a barge: at its city's berth step off it onto the steps and back aboard, sit on a thwart; the clock goes
## on and it carries you out on its way - on its deck, over the water - to the end of its way.
func test_ride_a_barge_from_its_berth() -> void:
	var A := _amnissos()
	var RT: GDScript = load(RT_PATH)
	var lines: Array = RT.lines(A["shape"], A["towns"], A["ports"])
	var ln: Dictionary = {}
	for l: Dictionary in lines:
		if l["a"][0] == "town" and ln.is_empty():
			ln = l
	check(not ln.is_empty(), "a barge from a city")
	if ln.is_empty():
		return
	var stay := float(ln["stay"])
	var cyc := float(ln["cycle"])
	var t_at := cyc * 40.0 - float(ln["phase"])   # (its round's start: moored at its city's berth)
	Galaxy.time = t_at + stay * 0.25
	var c := await _cosmos()
	var pl := _amnissos_in(c)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < patience(60000) and not pl.water_ready:
		await tree.process_frame
	var berth: Vector3 = RT.state(ln, Galaxy.time)["pos"]
	c.call("_set_down_on_world", "Amnissos", [berth.x, berth.y + 3.0, berth.z])
	var rv: Node = null
	var b: Node3D = null
	while Time.get_ticks_msec() - t0 < patience(150000):
		await tree.process_frame
		rv = c.get_node_or_null("Sea/Rivers")
		if rv and rv._w.has(pl) and (rv._w[pl]["boats"] as Dictionary).has(str(ln["id"])):
			b = rv._w[pl]["boats"][str(ln["id"])]
			break
	check(b != null, "its barge there by its berth")
	if b == null:
		c.queue_free()
		await _frames(3)
		return
	while Time.get_ticks_msec() - t0 < patience(150000) and CosmosPlanet.tasks > 0:
		await tree.process_frame
	await _frames(120)   # (the town's built round you)
	var tw0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - tw0 < patience(60000) and (c._towns.get(pl, []) as Array).any(func(x): return x != null and not x.built):   # (the cage towns take longer on their worker)
		await tree.process_frame
	await _frames(30)
	check(b.moored(), "moored at its berth")
	var w := c.walker
	var dy := float(b.deck["y"])
	# Off its side onto the steps (one side: the steps; the other: the water - you stay aboard).
	var off := 0
	for sd: float in [-1.0, 1.0]:
		w.planet = pl
		w.set_deck(b)
		w.global_position = b.to_global(Vector3(sd * (SeaShipLook.deck_half(b.deck, 0.0) - 0.3), dy, 0.0))
		w.set_deck(b)
		w.velocity = b.global_basis.x * sd * 1.2
		rv._walker(0.016)
		if w.deck == null:
			off += 1
			var lp := pl.to_local(w.global_position)
			check(lp.length() - pl.radius > (berth.length() - pl.radius) + 0.1, "off onto a step above the water")
			# ...and back aboard over it.
			w.global_position = b.to_global(Vector3(sd * (SeaShipLook.deck_half(b.deck, 0.0) - 0.4), dy + 0.1, 0.0))
			rv._walker(0.016)
			check(w.deck == b, "back aboard from the step")
	check_eq(off, 1, "the steps its berth lies beside: stepped off onto them on one side only")
	# A seat, and away.
	w.set_deck(b)
	w.global_position = b.to_global(b.on_deck(Vector3.ZERO))
	w.set_deck(b)
	var seats: Array = b.deck["seats"]
	check(not seats.is_empty(), "seats on its thwarts")
	rv.use("river:sit:0")
	check(not w.seat.is_empty(), "sat on a thwart")
	check(rv.dest_of(b) != "", "where it's bound: %s" % rv.dest_of(b))
	for k: float in [stay + 40.0, stay + float(ln["trip"][0]) * 0.5, stay + float(ln["trip"][0]) - 4.0]:
		Galaxy.time = t_at + k
		await _frames(6)
		check(is_instance_valid(b) and w.deck == b, "%.0f s on: still aboard" % k)
		if not is_instance_valid(b) or w.deck != b:
			break
		check(not b.moored(), "%.0f s on: under way" % k)
		var want: Vector3 = RT.state(ln, Galaxy.time)["pos"]
		var dv: Vector3 = pl.to_local(b.global_position) - want
		var upw := want.normalized()
		check_lt((dv - upw * dv.dot(upw)).length(), 0.5, "%.0f s on: the barge where its timetable has it" % k)
		check_lt(absf(dv.dot(upw)), 2.0, "%.0f s on: over its water (a hover barge: lifted to the highest water under its hull)" % k)
		check_lt(w.global_position.distance_to(b.to_global(seats[0][0])), 0.8, "%.0f s on: you on its thwart, carried along" % k)
		check(pl.to_local(w.global_position).length() > want.length() + dy - 0.15, "%.0f s on: on its deck, over the water (%.2f m over its way, pitch %.2f)" % [k, pl.to_local(w.global_position).length() - want.length() - dy, b.global_basis.z.dot((b.global_position - pl.global_position).normalized())])
	var tr: PackedVector3Array = ln["tracks"][0]
	check_lt(pl.to_local(b.global_position).distance_to(tr[tr.size() - 1]), 40.0, "carried to the end of its way")
	check(CosmosGame.extra.has("river") and str(CosmosGame.extra["river"].get("line", "")) == str(ln["id"]), "where you are aboard kept for a save")
	c.queue_free()
	await _frames(3)


## Every cut's water lies in the land, not over it: the ground at its banks (either side, past its edge) never under
## its water (a sheet hung over the land, its edge open, is what's ruled out) - the town's own level ground apart.
func test_cuts_lie_in_the_land_not_over_it() -> void:
	var A := _amnissos()
	var sh: PlanetShape = A["shape"]
	var w := sh.water
	var report: Array = []
	var floating := 0
	var looked := 0
	for ri in w.rivers.size():
		var rv: Dictionary = w.rivers[ri]
		if str(rv["kind"]) != "cut":
			continue
		var f := int(rv["first"])
		var worst := 0.0
		var wi := -1
		var bad := 0
		var last := f + int(rv["count"]) - (4 if str(rv["into"]) == "river" else 0)   # (its end in the river it joins: that one's bed)
		for i in range(f, last):
			var p := w.pts[i]
			var fw := (w.pts[mini(i + 1, f + int(rv["count"]) - 1)] - w.pts[maxi(i - 1, f)]).normalized()
			var side := fw.cross(p.normalized()).normalized()
			var bank := INF
			for sd in [-1.0, 1.0]:
				var q: Vector3 = (p + side * sd * (w.hw[i] + 2.5)).normalized()
				bank = minf(bank, sh.height(q))
			looked += 1
			var over := w.lvl[i] - bank
			if over > 0.25:
				bad += 1
				if over > worst:
					worst = over
					wi = i - f
		floating += bad
		report.append("cut %d (%s, %d pts): %d over its banks, worst %.2f m at %d (lvl %.1f)" % [ri, rv["into"], int(rv["count"]), bad, worst, wi, w.lvl[f + maxi(wi, 0)]])
	print("\n".join(report))
	check(looked > 0, "cuts looked at")
	check_eq(floating, 0, "no cut's water over the land at its banks: %s" % [report])
