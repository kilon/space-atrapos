extends TestCase
## A planet's animals as populations (scripts/world/life/eco.gd): the hunters eat the plant eaters, both settle to
## steady numbers over two days of game time - none run away, none die out for good; one killed is one fewer; the
## animals you meet come from the numbers; the dinosaurs are the earth-like worlds' and come as a pair.

const ECO := "res://scripts/world/life/eco.gd"
const SETS := [["dragonfly", "triceratops", "owl", "aeromanta", "fox", "snake", "drakaina", "trex"],
	["goat", "deer", "hare", "wolf", "boar"], ["icestag", "icehare", "frostwolf", "frostbeast", "scuttler"]]


func _kinds(ids: Array) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var out: Array = []
	for id: String in ids:
		out.append(CosmosFauna.species(id, rng))
	return out


func test_populations_settle() -> void:
	var E: GDScript = load(ECO)
	for ids: Array in SETS:
		var kinds := _kinds(ids)
		var st := {"t": 0.0, "n": {}, "gone": {}}
		for k: Dictionary in kinds:
			st["n"][E.kid(k)] = E.room(k, kinds) * 0.6 if E.hunter(k) else E.cap_of(k) * 0.7
		var lows := {}
		var trace := ""
		for hr in 48:
			for m in 60:
				E.step(st, kinds, 60.0)
			if hr % 8 == 7:
				trace += "\n h%02d " % (hr + 1)
				for k: Dictionary in kinds:
					trace += "%s %.1f  " % [E.kid(k), float(st["n"][E.kid(k)])]
			if hr >= 24:   # (the second day: settled)
				for k: Dictionary in kinds:
					var v := float(st["n"][E.kid(k)])
					lows[E.kid(k)] = minf(float(lows.get(E.kid(k), INF)), v)
		print(trace)
		for k: Dictionary in kinds:
			var v := float(st["n"][E.kid(k)])
			check(v <= E.cap_of(k) + 0.01 and (not E.hunter(k) or v <= E.room(k, kinds) + 0.01), "%s within what its world holds (%.1f / %.1f)" % [E.kid(k), v, E.cap_of(k)])
			if not E.hunter(k):
				check(float(lows[E.kid(k)]) >= E.cap_of(k) * 0.15, "%s never hunted near out (%.1f low, holds %.1f)" % [E.kid(k), lows[E.kid(k)], E.cap_of(k)])
			else:
				check(v >= 1.0, "%s still about after two days (%.1f)" % [E.kid(k), v])


func test_hunters_eat_plant_eaters() -> void:
	var E: GDScript = load(ECO)
	var k := _kinds(["goat", "wolf", "trex", "triceratops", "owl", "snake"])
	check(E.eats(k[1], k[0]), "a wolf eats a goat")
	check(not E.eats(k[0], k[1]), "a goat eats nothing")
	check(E.eats(k[2], k[3]), "a tyrannosaur eats a triceratops")
	check(not E.eats(k[1], k[3]), "a wolf can't take a triceratops")
	check(not E.eats(k[2], k[1]), "no hunter eats another")
	check(not E.eats(k[5], k[4]), "a snake can't catch an owl")
	# (with no hunters the plant eaters fill their world; with them, fewer)
	var alone := {"t": 0.0, "n": {"goat": 10.0}, "gone": {}}
	var hunted := {"t": 0.0, "n": {"goat": 10.0, "wolf": 4.0}, "gone": {}}
	for i in 24 * 60:
		E.step(alone, [k[0]], 60.0)
		E.step(hunted, [k[0], k[1]], 60.0)
	check(float(alone["n"]["goat"]) > E.cap_of(k[0]) * 0.9, "goats alone fill the land (%.1f)" % alone["n"]["goat"])
	check(float(hunted["n"]["goat"]) < float(alone["n"]["goat"]) * 0.9, "wolves thin them (%.1f)" % hunted["n"]["goat"])


func test_kills_count_and_the_gone_come_back() -> void:
	var E: GDScript = load(ECO)
	var kinds := _kinds(["goat", "wolf"])
	var pl := Node3D.new()
	pl.name = "EcoTestWorld"
	pl.set_meta("rec", {})
	var before: Dictionary = CosmosGame.extra.duplicate()
	var n: Dictionary = E.numbers(pl, kinds, 100.0)
	var g := float(n["goat"])
	E.died(pl, kinds[0])
	check(is_equal_approx(float(E.numbers(pl, kinds, 100.0)["goat"]), g - 1.0), "a goat killed: one fewer")
	n["wolf"] = 0.0
	n["goat"] = 0.0
	E.numbers(pl, kinds, 100.0 + E.RETURN_S + E.STEP * 2.0)
	check(float(n["goat"]) >= 1.0 and float(n["wolf"]) >= 1.0, "gone from the world, a few wander back in")
	# (met only while there are some: none left, none met)
	var rng := RandomNumberGenerator.new()
	n["goat"] = 2.0
	n["wolf"] = 0.0
	var k: Dictionary = E.pick(pl, kinds, {"goat": 2}, rng)
	check(k.is_empty(), "both goats already about, no wolves: nobody new to meet")
	check(E.left(pl, kinds, kinds[0], {"goat": 1}) == 1, "one goat more can be about")
	pl.free()
	CosmosGame.extra = before


func test_dinosaurs_on_earth_like_worlds_as_a_pair() -> void:
	var shape := PlanetShape.new()
	var with_rex := 0
	for seed in 60:
		var ids := CosmosFauna.design(shape, seed + 1, "ocean").map(func(k): return str(k.get("id", "")))
		if ids.has("trex"):
			with_rex += 1
			check(ids.has("triceratops"), "a tyrannosaur's world has its triceratops (seed %d)" % (seed + 1))
		for t: String in ["ice", "volcanic"]:
			var o := CosmosFauna.design(shape, seed + 1, t).map(func(k): return str(k.get("id", "")))
			check(not o.has("trex") and not o.has("triceratops"), "no dinosaurs on a %s world" % t)
	check(with_rex > 5, "earth-like worlds have tyrannosaurs (%d of 60)" % with_rex)


func test_pairs_breed_eggs_hatch_young_grow() -> void:
	var E: GDScript = load(ECO)
	var B: GDScript = load("res://scripts/world/life/brood.gd")
	var k := _kinds(["goat", "snake", "trex", "hare", "triceratops", "owl", "pangolin", "toad"])
	check(not B.lays_eggs(k[0]) and not B.lays_eggs(k[3]) and not B.lays_eggs(k[6]), "goats, hares and pangolins bear live young")
	check(B.lays_eggs(k[1]) and B.lays_eggs(k[2]) and B.lays_eggs(k[4]) and B.lays_eggs(k[5]) and B.lays_eggs(k[7]), "snakes, dinosaurs, owls and toads lay eggs")
	check(B.litter(k[3]) > B.litter(k[0]) and B.litter(k[2]) == 1, "the small have many young, a tyrannosaur one (%d, %d, %d)" % [B.litter(k[3]), B.litter(k[0]), B.litter(k[2])])
	check(B.grow_s(k[2]) > B.grow_s(k[3]) * 3.0, "a tyrannosaur takes far longer to grow up than a hare")
	check(B.size_at(0.0) < 0.3 and is_equal_approx(B.size_at(1.0), 1.0) and B.size_at(0.5) > B.size_at(0.2), "newborns tiny, growing to full size")
	check(B.strength_at(0.0) < 0.2 and B.strength_at(0.5) < B.strength_at(0.9), "the younger, the weaker")
	# (one alone: no young; a pair: young)
	var one := {"t": 0.0, "n": {"goat": 1.0}, "gone": {}, "y": {}, "e": {}}
	var two := {"t": 0.0, "n": {"goat": 4.0}, "gone": {}, "y": {}, "e": {}}
	for i in 60:
		E.step(one, [k[0]], 60.0)
		E.step(two, [k[0]], 60.0)
	check(is_equal_approx(float(one["n"]["goat"]), 1.0), "a goat alone has no young (%.2f)" % one["n"]["goat"])
	check(float(two["n"]["goat"]) > 4.5 and float(two["y"]["goat"]) > 0.3, "pairs have kids (%.2f, %.2f young)" % [two["n"]["goat"], two["y"]["goat"]])
	# (egg-layers: eggs first, then the young out of them, then grown)
	var sn := {"t": 0.0, "n": {"snake": 4.0, "hare": 200.0}, "gone": {}, "y": {}, "e": {}}
	var saw_eggs := false
	for i in 120:
		E.step(sn, [k[3], k[1]], 60.0)
		saw_eggs = saw_eggs or float(sn["e"].get("snake", 0.0)) > 0.05
	check(saw_eggs, "snakes lay eggs")
	check(float(sn["n"]["snake"]) > 4.0, "and they hatch into young snakes (%.2f)" % sn["n"]["snake"])
	var y0 := {"t": 0.0, "n": {"hare": 10.0}, "gone": {}, "y": {"hare": 10.0}, "e": {}}
	for i in 60:
		E.step(y0, [k[3]], 60.0)
	check(float(y0["y"]["hare"]) < 5.0, "the young grow up (%.1f of 10 still young after an hour)" % y0["y"]["hare"])


## Who's about you (herds.gd): many grazers in herds, a few hunters, one great one at most; every green world with its
## plain grazers; a save from when worlds held fewer filled up.
func test_plenty_about_you_few_of_them_hunters() -> void:
	var H: GDScript = load("res://scripts/world/life/herds.gd")
	var E: GDScript = load(ECO)
	var k := _kinds(["goat", "sheep", "deer", "hare", "wolf", "trex", "triceratops", "owl"])
	var rng := RandomNumberGenerator.new()
	var about := {}
	var pl := Node3D.new()
	pl.name = "HerdTestWorld"
	pl.set_meta("rec", {})
	var before: Dictionary = CosmosGame.extra.duplicate()
	var alive := 0
	for i in 200:
		var x: Dictionary = E.pick(pl, H.welcome(k, about, 48, E), about, rng) if alive < 48 else {}
		if x.is_empty():
			break
		var n: int = mini(H.together(x, rng), 52 - alive)
		about[E.kid(x)] = int(about.get(E.kid(x), 0)) + n
		alive += n
	check(alive >= 48, "a green world's country full (%s)" % [about])
	check(int(about.get("trex", 0)) <= 1 and int(about.get("trex", 0)) + int(about.get("wolf", 0)) <= 9, "few of them hunters")
	check(int(about.get("goat", 0)) + int(about.get("sheep", 0)) + int(about.get("deer", 0)) + int(about.get("hare", 0)) >= 15, "herds of grazers")
	var plain := ["goat", "sheep", "deer", "donkey", "hare", "tortoise", "pangolin"]
	for seed in 20:
		var ids := CosmosFauna.design(PlanetShape.new(), seed + 1, "ocean").map(func(q): return str(q.get("id", "")))
		check(ids.filter(func(q): return plain.has(q)).size() >= 5, "seed %d has its grazers (%s)" % [seed + 1, ids])
	pl.free()
	CosmosGame.extra = before
