extends TestCase
## The towns' places (TownPlaces): every town of every empire has its square, every city its park, Minoa's cities
## their canals - with a bridge over each, every doorway still reached on foot (over the bridges, round by the
## crossings; never through the water); the same for the same seed; nothing on the palace's, the shrine's, the
## storehouse's ground; the town's triangles and meshes within their budget; the ground dug out under the canals
## (PlanetShape), the people's way over them (CosmosTown.route), their haunts.

const EMPIRES := ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades"]


func test_every_town_has_its_places() -> void:
	for emp in EMPIRES:
		for kind in ["city", "village"]:
			for seed in [1, 5, 9]:
				var P := TownPlaces.plan(kind, emp, seed)
				var tag := "%s %s %d" % [emp, kind, seed]
				check(not (P["squares"] as Array).is_empty(), "%s: a square" % tag)
				if kind == "city":
					check((P["squares"] as Array).any(func(s): return s["role"] == "main"), "%s: its main square" % tag)
					check(not (P["parks"] as Array).is_empty(), "%s: a park" % tag)
				for sq: Dictionary in P["squares"]:
					var C: Dictionary = sq["courts"][0]
					check(str(C["what"]) != "", "%s: something in the middle of its %s square" % [tag, sq["role"]])
					check(not (sq["haunts"] as Array).is_empty(), "%s: places to stand and sit in its %s square" % [tag, sq["role"]])
					check((sq["sides"] as Array).has(true), "%s: its %s square opens onto a street" % [tag, sq["role"]])
				for pk: Dictionary in P["parks"]:
					for G: Dictionary in pk["gardens"]:
						check(not (G["gates"] as Array).is_empty(), "%s: a way into its park" % tag)
						check(not (G["paths"] as Array).is_empty() and not (G["benches"] as Array).is_empty(), "%s: paths and benches in its park" % tag)
				check(((P["haunts"] as Array).filter(func(h): return int(h[2]) == 1)).size() > 0, "%s: benches its people sit on" % tag)
				check_eq((P["canals"] as Array).size() > 0, emp == "minoa", "%s: canals only in Minoa's towns" % tag)


func test_nothing_on_the_keep_outs() -> void:
	for emp in EMPIRES:
		for kind in ["city", "village"]:
			var P := TownPlaces.plan(kind, emp, 3)
			var H: float = CosmosTown.layout(kind)["half"]
			var keep := TownStreets.keep_out(kind)
			var bad := 0
			var places: Array = (P["taken"] as Array).filter(func(r: Rect2): return not (P.get("temple", []) as Array).any(func(e): return e["r"] == r))   # (a city's temple: its own keep-out - test_town_temple)
			for c: Dictionary in P["canals"]:
				places.append(c["outer"])
			for r: Rect2 in places:
				if keep.any(func(k: Rect2): return k.intersects(r)):
					bad += 1
				if not Rect2(-H, -H, H * 2.0, H * 2.0).encloses(r):
					bad += 1
			check_eq(bad, 0, "%s %s: no square, park or canal on the palace's, shrine's, storehouse's ground, none past the town's edge" % [emp, kind])
			# (the canals down streets: in a street's paving, never across a lot)
			for c: Dictionary in P["canals"]:
				var on := TownStreets.pieces(kind, emp).any(func(st): return (st["r"] as Rect2).grow(0.05).encloses(c["outer"]))
				check(on, "%s %s: a canal down a street" % [emp, kind])


func test_the_same_for_the_same_seed() -> void:
	for kind in ["city", "village"]:
		var a := CosmosTown._make(kind, 11, "minoa")
		TownPlaces._cache.clear()
		var b := CosmosTown._make(kind, 11, "minoa")
		check_eq(str(a["places"]["taken"]), str(b["places"]["taken"]), "%s: its places on the same lots" % kind)
		check_eq((a["solids"] as Array).size(), (b["solids"] as Array).size(), "%s: the same solids" % kind)
		check_eq(_tris(a), _tris(b), "%s: the same mesh" % kind)
		var c := CosmosTown._make(kind, 12, "minoa")
		check(str(c["places"]["taken"]) != str(a["places"]["taken"]) or _tris(c) != _tris(a), "%s: another seed, another town" % kind)


## The houses not given over are as they were: a house laid out on a lot a place took is thrown away whole (its dice
## thrown the same), so every other lot's house is the one it was before.
func test_the_rest_of_the_town_as_it_was() -> void:
	var with := CosmosTown._make("city", 4, "athens")
	var b := CosmosTown.Builder.new()
	b.rng.seed = 4
	b.emp = "athens"
	b.taper = float((CosmosTown.LOOKS["athens"] as Array)[12])
	b.palace(Vector3.ZERO)
	var lay := CosmosTown.layout("city")
	b.shrine(lay["shrine"])
	b.storehouse(lay["store"])
	b.logistics(lay["logistics"])
	for o: Array in CosmosSandbox.OFFICES:   # (the ore buyer's and the local pilot's houses - as CosmosTown._make)
		b.taken.append(Rect2(o[1], (o[2] as Vector2) - (o[1] as Vector2)).grow(1.0))
		b.block(o[1], o[2], 1, 0.0, 1, false, false, "office_%s" % o[0], float(o[3]))
	b.streets("city")
	b.blocks("city")   # (no places planned: every lot a house or a garden, as before)
	var taken: Array = with["places"]["taken"]
	var kept := 0
	var same := 0
	for d: Array in b.doors:
		var p: Vector3 = d[0]
		if taken.any(func(t: Rect2): return t.grow(0.5).has_point(Vector2(p.x, p.z))):
			continue
		kept += 1
		if (with["doors"] as Array).any(func(e: Array): return (e[0] as Vector3).distance_to(p) < 0.01):
			same += 1
	check(kept > 25, "doors outside the places (%d)" % kept)   # (big houses since 2026-12-09: fewer of them)
	check_eq(same, kept, "every other house's door where it was")


func test_budgets() -> void:
	for emp in EMPIRES:
		for kind in ["city", "village"]:
			var m := CosmosTown._make(kind, 7, emp)
			var t := _tris(m)
			check_lt(float(t), 800000.0 if kind == "city" else 200000.0,   # (2026-12-11: spline cages - round things rings of the fewest points drawn at level 1, 2 to 4 times the triangles of the plain 12-sided lathes; LodKit decimates the game's meshes)
				 "%s %s: triangles (%d)" % [emp, kind, t])
			check_lt(float((m["meshes"] as Array).size()), 21.0 if kind == "city" else 9.0, "%s %s: meshes (%d)" % [emp, kind, (m["meshes"] as Array).size()])


## Minoa's cities: canals, a bridge over each; every doorway reached on foot without going through the water - as
## many as when the water's paved over (none cut off by the canals).
func test_minoan_canals_and_every_block_reached() -> void:
	for sr: Array in [[2, false], [6, true], [6, false]]:   # (6 with rivers too: its outlet out west)
		var seed: int = sr[0]
		var m := CosmosTown._make("city", seed, "minoa", [false], false, false, sr[1])
		var P: Dictionary = m["places"]
		check((P["canals"] as Array).size() >= 4, "seed %d: canals (%d)" % [seed, (P["canals"] as Array).size()])
		for c: Dictionary in P["canals"]:
			check((c["bridges"] as Array).size() >= 1, "seed %d: a bridge over each canal" % seed)
			check(not (c["steps"] as Array).is_empty(), "seed %d: steps down to its water" % seed)
		var t := CosmosTown.new()
		t._solids = m["solids"]
		t._grid = m["grid"]
		t.wet = m["wet"]
		var dry := _walk(t, false)
		var paved := _walk(t, true)
		var doors := 0
		var reached := 0
		var reached_paved := 0
		for d: Array in m["doors"]:
			var o: Vector3 = (d[0] as Vector3) + (d[1] as Vector3) * 1.1
			doors += 1
			if _near(dry, o):
				reached += 1
			if _near(paved, o):
				reached_paved += 1
		check(doors > 25, "seed %d: doorways (%d)" % [seed, doors])   # (big houses: fewer doors)
		check_eq(reached, reached_paved, "seed %d: every doorway reached over the bridges as if the canals were paved over (%d of %d)" % [seed, reached, doors])
		check(reached > doors * 0.8, "seed %d: most doorways reached at all (%d of %d)" % [seed, reached, doors])
		# Both quays of every canal, and the top of its bridge.
		for c: Dictionary in P["canals"]:
			var mid := (maxf(float(c["a0"]), -float(CosmosTown.layout("city")["half"])) + float(c["a1"])) * 0.5   # (an outlet's: its part in the town)
			var off: float = float(c["hw"]) + TownCanal.WALL + 0.9
			for sd: float in [-1.0, 1.0]:
				check(_near(dry, TownCanal.at(c, mid + 2.0, float(c["c"]) + sd * off)), "seed %d: a canal's quay reached" % seed)
			var top: Vector3 = TownCanal.at(c, float(c["bridges"][0]), float(c["c"]))
			check(_near(dry, top), "seed %d: over its bridge" % seed)
			check(t.floor_top(Vector3(top.x, 1.0, top.z)) > 0.5, "seed %d: its bridge's deck stood on, over the water" % seed)
			for q: Vector3 in TownCanal.approaches(c):
				check(t.push(Vector3(q.x, 0.075, q.z), 0.35).length() < 0.01, "seed %d: nothing in the way onto a bridge at %s" % [seed, q])
		# Its water: stepped into, the bed under it; the steps out.
		var c0: Dictionary = P["canals"][0]
		var w: Rect2 = c0["water"]
		var mid0 := Vector3(w.get_center().x, 0.075, w.get_center().y)
		var bed := t.floor_top(mid0)
		check(t.is_wet(mid0) and bed < TownPlaces.WATER_Y and bed > TownPlaces.BED_Y - 0.1, "seed %d: off the quay into the water, its bed under it (%.2f)" % [seed, bed])
		var st: Array = c0["steps"][0]
		var low := TownCanal.at(c0, float(st[0]) + float(st[2]) * (TownCanal.FLIGHT - 0.5), float(c0["c"]) + float(st[1]) * (float(c0["hw"]) - 0.4))
		var y := t.floor_top(Vector3(low.x, TownPlaces.BED_Y, low.z))
		var climbed := y
		for k in TownCanal.FLIGHT:
			var p := TownCanal.at(c0, float(st[0]) + float(st[2]) * (TownCanal.FLIGHT - 0.5 - k), float(c0["c"]) + float(st[1]) * (float(c0["hw"]) - 0.4))
			climbed = t.floor_top(Vector3(p.x, climbed, p.z))
		# (off its top step, sideways over the wall's coping onto the quay)
		for off: float in [TownCanal.WALL * 0.5, TownCanal.WALL + 0.6]:
			var p := TownCanal.at(c0, float(st[0]) + float(st[2]) * 0.5, float(c0["c"]) + float(st[1]) * (float(c0["hw"]) + off))
			climbed = t.floor_top(Vector3(p.x, climbed, p.z))
		check(climbed > -0.1, "seed %d: up its steps out of the water (%.2f)" % [seed, climbed])
		t.free()


## The people's way over a canal: the ends of a bridge (or a crossing), on either side of the water.
func test_the_way_over() -> void:
	var m := CosmosTown._make("city", 2, "minoa")
	var P: Dictionary = m["places"]
	var c: Dictionary = P["canals"][0]
	var mid := (float(c["a0"]) + float(c["a1"])) * 0.5
	var a: Vector3 = TownCanal.at(c, mid, float(c["c"]) - float(c["hw"]) - 2.0)
	var b: Vector3 = TownCanal.at(c, mid + 3.0, float(c["c"]) + float(c["hw"]) + 2.0)
	var way := TownPlaces.route(m["wet"], m["ways"], a, b)
	check_eq(way.size(), 2, "across the water: a way over it")
	if way.size() == 2:
		var w: Rect2 = c["water"]
		check(not w.has_point(Vector2((way[0] as Vector3).x, (way[0] as Vector3).z)) and not w.has_point(Vector2((way[1] as Vector3).x, (way[1] as Vector3).z)), "its ends on the quays")
		check((way[0] as Vector3).distance_to(a) < (way[1] as Vector3).distance_to(a), "the near end first")
	check(TownPlaces.route(m["wet"], m["ways"], a, a + Vector3(0.5, 0, 0.5)).is_empty(), "along the quay: straight there")


## The planet's ground dug out under a Minoan town's canals (PlanetShape's flats), not under the others'.
func test_ground_dug_under_the_canals() -> void:
	var site := {"dir": Vector3(0, 1, 0), "t1": Vector3(1, 0, 0), "yaw": 0.3, "h": 40.0, "r": 120.0, "kind": "city", "seed": 2, "empire": "minoa"}
	var g: Variant = TownPlaces.ground(site, 3000.0)
	check(g is Dictionary and (g["dug"] as PackedFloat32Array).size() >= 16, "a Minoan city's canals dug")
	var other := site.duplicate()
	other["empire"] = "athens"
	check(TownPlaces.ground(other, 3000.0) == null, "an Athenian city's ground not")
	var shape := PlanetShape.new()
	shape.radius = 3000.0
	shape.set_flats(CosmosTown.flats_of([site], 3000.0))
	var xf := CosmosTown.frame(site, 3000.0)
	var P := TownPlaces.plan("city", "minoa", 2)
	var w: Rect2 = P["canals"][0]["water"]
	var under := xf * Vector3(w.get_center().x, 0, w.get_center().y)
	var quay := xf * Vector3(0, 0, 0)
	var hu := shape.height(under.normalized()) + shape.radius - under.length()
	var hq := shape.height(quay.normalized()) + shape.radius - quay.length()
	check(hu < TownPlaces.BED_Y - 0.5, "under the water: dug below its bed (%.2f)" % hu)
	check(absf(hq) < 0.3, "the rest of the town: level (%.2f)" % hq)


func _tris(m: Dictionary) -> int:
	var n := 0
	for mesh: ArrayMesh in m["meshes"]:
		for s in mesh.get_surface_count():
			n += (mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return n


const CELL := 0.75


## The ground walked from a street at the town's edge (a grid of CELL m: each cell reached and its floor's height) -
## `paved`: the canals' water as if paved over at the quays' height.
func _walk(t: CosmosTown, paved: bool) -> Dictionary:
	var H := 85.0
	var n := int(H * 2.0 / CELL)
	var seen := {}
	var start := Vector2i(int((0.0 + H) / CELL), int((H - 3.0 + H) / CELL))   # (the avenue's gate to the south: x 0, z +82)
	seen[start] = 0.075
	var todo: Array = [start]
	var wet: Array = t.wet
	if paved:
		t.wet = []
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		var h: float = seen[c]
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q := c + d
			if q.x < 0 or q.y < 0 or q.x >= n or q.y >= n or seen.has(q):
				continue
			var p := Vector3(q.x * CELL - H + CELL * 0.5, h, q.y * CELL - H + CELL * 0.5)
			var f := t.floor_top(p)
			if paved and wet.any(func(w: Rect2): return w.has_point(Vector2(p.x, p.z))):
				f = maxf(f, 0.075)
			if f < -0.2:
				continue   # (into the water: not walked)
			if t.push(Vector3(p.x, f, p.z), 0.3).length() > 0.05:
				continue   # (a wall)
			seen[q] = f
			todo.append(q)
	t.wet = wet
	return seen


func _near(seen: Dictionary, p: Vector3) -> bool:
	var H := 85.0
	var c := Vector2i(int((p.x + H) / CELL), int((p.z + H) / CELL))
	for i in range(-1, 2):
		for j in range(-1, 2):
			if seen.has(c + Vector2i(i, j)):
				return true
	return false
