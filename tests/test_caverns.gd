extends TestCase
## The caves' systems (PlanetCaves): grown the same from a world's seed, every part joined to its way in, great
## caverns tens of metres across, rock round all of it (no hole to the void), dripstone hung from roofs and stood on
## floors, the cells' budgets, a floor to walk all along the main way.

const RECS := [
	{"type": "ocean", "template": "ocean", "variant": 3, "size": 600.0, "seed": 4242, "system": "atrapos"},
	{"type": "ice", "template": "glacier", "variant": 1, "size": 420.0, "seed": 977, "system": "atrapos"},
	{"type": "volcanic", "template": "inferno", "variant": 2, "size": 500.0, "seed": 31337, "system": "atrapos"},
]

static var _shapes := {}


static func _shape(i: int) -> PlanetShape:
	if not _shapes.has(i):
		_shapes[i] = PlanetShape.of(RECS[i])
	return _shapes[i]


func test_systems_deterministic() -> void:
	var a := PlanetShape.of(RECS[0])
	var b := PlanetShape.of(RECS[0])
	check(a.cav != null and a.cav.count() > 100, "a sea world's caves grown (%d shapes)" % (a.cav.count() if a.cav else 0))
	check(a.cav.stats == b.cav.stats, "the same seed, the same systems (%s / %s)" % [a.cav.stats, b.cav.stats])
	var same := a.caves.size() == b.caves.size()
	for i in mini(a.caves.size(), b.caves.size()):
		same = same and (a.caves[i]["mouth"] as Vector3).is_equal_approx(b.caves[i]["mouth"]) and (a.caves[i]["nodes"] as Array).size() == (b.caves[i]["nodes"] as Array).size()
		for k in mini((a.caves[i]["rooms"] as Array).size(), (b.caves[i]["rooms"] as Array).size()):
			same = same and (a.caves[i]["rooms"][k]["c"] as Vector3).is_equal_approx(b.caves[i]["rooms"][k]["c"])
	check(same, "every mouth, passage and chamber where it was")
	check(a.cav.air(a.caves[0]["nodes"][1]) == b.cav.air(b.caves[0]["nodes"][1]), "the same air at the same point")


func test_every_part_joined_to_its_entrance() -> void:
	for i in RECS.size():
		var sh := _shape(i)
		for cave: Dictionary in sh.caves:
			var n := (cave["nodes"] as Array).size()
			var adj := {}
			for e: Array in cave["edges"]:
				adj[e[0]] = adj.get(e[0], []) + [e[1]]
				adj[e[1]] = adj.get(e[1], []) + [e[0]]
			var seen := {0: true}
			var todo := [0]
			while not todo.is_empty():
				var k: int = todo.pop_back()
				for j in adj.get(k, []):
					if not seen.has(j):
						seen[j] = true
						todo.append(j)
			check(seen.size() == n, "%s %s: all %d of its nodes reached from its way in (%d)" % [RECS[i]["type"], cave["kind"], n, seen.size()])
			# (and open all along: air on each passage's middle line, or just over it)
			var pts := 0
			var open := 0
			for e: Array in cave["edges"]:
				for q: Vector3 in e[2]:
					var p := sh.cav.unwarped(q)
					pts += 1
					for up in [0.0, 0.6, 1.2]:
						if sh.density(p + p.normalized() * up) > 0.0:
							open += 1
							break
			check(open >= pts * 0.97, "%s %s: its passages open along their lines (%d of %d points)" % [RECS[i]["type"], cave["kind"], open, pts])


func test_great_caverns() -> void:
	var widest := 0.0
	var tallest := 0.0
	for i in RECS.size():
		var sh := _shape(i)
		for cave: Dictionary in sh.caves:
			if cave["under"]:
				continue
			var greats: Array = (cave["rooms"] as Array).filter(func(r): return r["cls"] == "great")
			check(not greats.is_empty(), "%s %s: a great cavern in it" % [RECS[i]["type"], cave["kind"]])
			for r: Dictionary in greats:
				widest = maxf(widest, float(r["rh"]) * 2.0)
				tallest = maxf(tallest, float(r["rv"]) * (1.0 + PlanetCaves.BLOB_FLOOR))
				var c: Vector3 = sh.cav.unwarped((r["c"] as Vector3) + (r["up"] as Vector3) * 3.0)
				check(sh.density(c) > 0.0, "its middle air")
	check(widest >= 60.0 and widest <= 110.0, "great caverns 60-100 m across (the widest %.0f m)" % widest)
	check(tallest >= 20.0, "and tens of metres high (%.0f m)" % tallest)


func test_rock_all_round() -> void:
	for i in RECS.size():
		var sh := _shape(i)
		var holes := 0
		var n := 0
		for cave: Dictionary in sh.caves:
			for r: Dictionary in cave["rooms"]:
				# (over it, under the ground's face: rock - the cave's own carves, its mouth, its skylight, aside)
				var u := (r["c"] as Vector3).normalized()
				var g := sh.height(u)
				for k in 6:
					var p := u * (sh.radius + g - 0.8 - float(k) * 0.7)
					if r.get("skylight") != null or not sh.digs_near(p, 1.0, false).is_empty():
						break
					n += 1
					if sh.density(p) > 0.0:
						holes += 1
						break
			# (and round the system, outside its shapes: solid)
			var b: Array = cave["bound"]
			var rng := RandomNumberGenerator.new()
			rng.seed = 5
			for k in 200:
				var p: Vector3 = (b[0] as Vector3) + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * float(b[1])
				var u := p.normalized()
				if p.length() - sh.radius > sh.height(u) - 3.0 or sh.carved_near(p):
					continue
				n += 1
				if sh.density(p) > 0.0:
					holes += 1
		check(holes == 0, "%s: rock round its caves - no air outside them, none through their roofs (%d of %d points)" % [RECS[i]["type"], holes, n])


func test_dripstone_and_budgets() -> void:
	var sh := _shape(0)
	var cave: Dictionary = sh.caves[0]
	var cells := sh.cav.cells_of(0)
	var fine := 0
	var coarse := 0
	for i in range(3, cells.size(), 4):
		if cells[i] == 1:
			fine += 1
		else:
			coarse += 1
	check(fine <= 320 and coarse <= 360, "a system's cells within budget (%d fine, %d coarse)" % [fine, coarse])
	var hung := 0
	var stood := 0
	var bad := 0
	var tris := 0
	var most := 0
	var ms := 0
	var got_n := 0
	for i in range(0, mini(cells.size(), 4 * 400), 4 * 25):   # (every 25th cell)
		var o := Vector3(cells[i], cells[i + 1], cells[i + 2]) * PlanetCaves.CELL
		var t0 := Time.get_ticks_msec()
		var got: Dictionary = CosmosVoxels.cell_mesh(sh, o, sh.digs_near(o + Vector3.ONE * 8.0, 15.0), cells[i + 3], 0, str(cave["kind"]))
		ms += Time.get_ticks_msec() - t0
		got_n += 1
		if not (got["rock"] as Array).is_empty():
			var t: int = (got["rock"][Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			tris += t
			most = maxi(most, t)
		var buf: PackedFloat32Array = got["drips"]["cone"]
		for k in range(0, buf.size(), 12):
			var at := o + Vector3(buf[k + 3], buf[k + 7], buf[k + 11])
			var ax := Vector3(buf[k + 1], buf[k + 5], buf[k + 9])
			var down := ax.dot(at.normalized()) < 0.0
			# (its foot at the rock: rock a little behind it; its tip out in the air)
			var foot_ok := sh.cav.air(at - ax.normalized() * 0.6) < 0.25
			var tip_ok := sh.cav.air(at + ax * 0.9) > -0.15
			if down:
				hung += 1
			else:
				stood += 1
			if not (foot_ok and tip_ok):
				bad += 1
	check(hung > 50 and stood > 5, "stalactites hung (%d) and stalagmites stood (%d)" % [hung, stood])
	check(bad <= (hung + stood) / 20, "each from the rock out into the air, none floating (%d of %d off)" % [bad, hung + stood])
	check(most < 12000, "a cell's triangles within budget (at most %d; %d over %d cells)" % [most, tris, got_n])
	print("    (cells meshed in %.0f ms each on average)" % (float(ms) / maxi(got_n, 1)))


func test_floor_along_the_main_way() -> void:
	var sh := _shape(0)
	for cave: Dictionary in sh.caves:
		if cave["under"]:
			continue
		var trunk: Array = cave["trunk"]
		var on := {}
		for k in trunk:
			on[k] = true
		var pts := 0
		var ok := 0
		for e: Array in cave["edges"]:
			if not (on.has(e[0]) and on.has(e[1])):
				continue
			for q: Vector3 in e[2]:
				var p := sh.cav.unwarped(q)
				var f := sh.floor_below(p + p.normalized() * 0.5)
				pts += 1
				var drop := p.length() - sh.radius - f
				if drop > -1.2 and drop < 4.0 and sh.density(p.normalized() * (sh.radius + f + 1.0)) > 0.0:
					ok += 1
		check(pts > 20 and ok >= pts * 0.95, "%s: a floor under you all along its main way (%d of %d)" % [cave["kind"], ok, pts])
