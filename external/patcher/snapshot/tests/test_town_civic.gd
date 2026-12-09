extends TestCase
## The towns' civic buildings (town_civic.gd - TownPlaces.CIVIC): every town of every empire has its government - a
## city its palace (town_palace.gd: the king on his throne, the assembly's politicians, bathers in its pools), a village
## its mayor's hall (the mayor at his post in it) -, its guardhouse (its guards at it, prisoners in its jail's cells) and
## its market hall (traders at its stalls); each on its own lots, clear of the rest; walked into through its door - the
## king and the mayor reached on foot from the street, the prisoners not (behind their cells' bars, nothing in their way
## inside them).

const EMPIRES := ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades"]
const CIVIC := preload("res://scripts/world/life/town_civic.gd")
const PALACE := preload("res://scripts/world/life/town_palace.gd")


func test_every_town_has_its_civic_buildings() -> void:
	for emp in EMPIRES:
		for kind in ["city", "village"]:
			for seed in [1, 5, 9, 13]:
				var P := TownPlaces.plan(kind, emp, seed)
				var tag := "%s %s %d" % [emp, kind, seed]
				var by := {}
				for e: Dictionary in P["civic"]:
					by[e["role"]] = e
				var gov := "palace" if kind == "city" else "hall"   # (a city's government its palace: no mayor's hall)
				check(not by.has("palace" if kind != "city" else "hall"), "%s: no %s" % [tag, "palace" if kind != "city" else "mayor's hall"])
				for role in [gov, "guard", "market"]:
					check(by.has(role), "%s: its %s" % [tag, role])
				if by.size() < 3:
					continue
				var who := func(e: Dictionary, w: String) -> int:
					return (e["posts"] as Array).filter(func(p): return str(p[0]) == w).size()
				if kind == "city":
					check_eq(who.call(by["palace"], "king"), 1, "%s: the king on his throne" % tag)
					check(who.call(by["palace"], "royal_guard") >= 2, "%s: royal guards" % tag)
					check(who.call(by["palace"], "courtier") >= 1, "%s: courtiers" % tag)
					check(who.call(by["palace"], "politician") >= 6, "%s: politicians in the assembly" % tag)
					check_eq(who.call(by["palace"], "speaker"), 1, "%s: a speaker at the rostrum" % tag)
					check(who.call(by["palace"], "bather") + who.call(by["palace"], "bather_seated") >= 2, "%s: bathers" % tag)
				else:
					check_eq(who.call(by["hall"], "mayor"), 1, "%s: a mayor in the hall" % tag)
				check_eq(who.call(by["guard"], "captain"), 1, "%s: the guard's captain at his desk" % tag)
				check(who.call(by["guard"], "guard") >= 2, "%s: guards at the guardhouse" % tag)
				check(who.call(by["guard"], "prisoner") >= (2 if kind == "city" else 1), "%s: prisoners in its jail" % tag)
				check(who.call(by["market"], "trader") >= 1, "%s: traders at the market's stalls" % tag)
				check(CIVIC.stalls(by["market"]).size() >= 2, "%s: stalls in the market hall" % tag)
				# (on lots of their own: none on the palace, the shrine, the squares, the parks, each other)
				var H: float = CosmosTown.layout(kind)["half"]
				var others: Array = TownStreets.keep_out(kind)
				for sq: Dictionary in (P["squares"] as Array) + (P["parks"] as Array):
					others.append_array(sq["parts"])
				for e: Dictionary in P["civic"]:
					if str(e["role"]) == "palace":
						continue   # (the palace: the city's middle - TownStreets.keep_out's own)
					var r: Rect2 = e["r"]
					check(not others.any(func(o: Rect2): return o.intersects(r)), "%s: its %s on its own ground" % [tag, e["role"]])
					check(Rect2(-H, -H, H * 2.0, H * 2.0).encloses(r), "%s: its %s in the town" % [tag, e["role"]])
					others.append(r)
					var foot := Rect2(e["mn"], (e["mx"] as Vector2) - (e["mn"] as Vector2))
					check(r.grow(1.0).encloses(foot), "%s: its %s's walls on its lot" % [tag, e["role"]])


## Built: its doors walked through - the mayor reached from the street, the guards' posts and the traders' too;
## the prisoners in their cells: free to stand there, not reached (the bars, their doors locked).
func test_walked_into_and_locked() -> void:
	for emp in ["minoa", "athens", "cyclades"]:
		for kind in ["city", "village"]:
			var m := CosmosTown._make(kind, 5, emp)
			check_eq(int(m.get("civic_v", 0)), CIVIC.VERSION, "%s %s: built with its civic buildings" % [emp, kind])
			var t := CosmosTown.new()
			t._solids = m["solids"]
			t._grid = m["grid"]
			t.wet = m["wet"]
			var H: float = CosmosTown.layout(kind)["half"]
			var seen := _walk(t, H, kind, emp)
			for e: Dictionary in m["places"]["civic"]:
				for p: Array in e["posts"]:
					var at: Vector3 = p[1]
					var y := t.floor_top(Vector3(at.x, at.y + 0.3, at.z))
					var tag := "%s %s: the %s's %s" % [emp, kind, e["role"], p[0]]
					if str(e["role"]) == "palace":
						check(absf(y - at.y) < 0.05, "%s - on what he stands or sits on (%.2f, its floor %.2f)" % [tag, at.y, y])
					if not str(p[0]) in CIVIC.SEATED:   # (sat: in a seat - not pushed)
						check(t.push(Vector3(at.x, y, at.z), 0.38).length() < 0.02, "%s - nothing in his way where he stands (%s)" % [tag, at])
					var outside := (str(p[0]) == "guard" and (at - (e["o"] as Vector3)).dot(e["in"]) < 0.0) or (str(p[0]) == "royal_guard" and at.x > -18.0)   # (at a door, out in the street - the palace's in its colonnade)
					if str(p[0]) == "prisoner":
						check(not _near(seen, at, H), "%s - locked in his cell" % tag)
					elif not outside:
						check(_near(seen, at, H), "%s - reached on foot through the door" % tag)
					if str(p[0]) in ["mayor", "prisoner", "captain", "king", "politician", "speaker", "bather"]:
						check(t.indoors(Vector3(at.x, y, at.z)), "%s - under a roof" % tag)
			t.free()


## Every empire's palace: the throne room (the king's throne on its dais, its door onto the colonnade), the assembly
## (its tiers, a seat under each politician - none solid where they sit, solid along the rest of the bench), the baths
## (a pool sunk in each floor: waded - its bottom under the water, steps out of it; its door up steps from the court);
## its doorways' leaves (the town's doors) in them; nothing solid in a doorway.
func test_palace_every_empire() -> void:
	for emp in EMPIRES:
		var m := CosmosTown._make("city", 3, emp)
		var t := CosmosTown.new()
		t._solids = m["solids"]
		t._grid = m["grid"]
		t.wet = m["wet"]
		var pal: Dictionary = {}
		for e: Dictionary in m["places"]["civic"]:
			if str(e["role"]) == "palace":
				pal = e
		check(not pal.is_empty(), "%s: the palace's people planned" % emp)
		if pal.is_empty():
			t.free()
			continue
		var doors: Array = m["doors"]
		var door_at := func(p: Vector3) -> bool:
			return doors.any(func(d): return Vector2((d[0] as Vector3).x - p.x, (d[0] as Vector3).z - p.z).length() < 0.3 and absf((d[0] as Vector3).y - p.y) < 0.1)
		check(door_at.call(Vector3(-18.15, 0.15, 0.0)), "%s: the throne room's door onto the colonnade" % emp)
		check(door_at.call(Vector3(18.15, 0.15, 0.0)), "%s: the assembly's door onto the court" % emp)
		for i in PALACE.BATHS.size():
			var bm := PALACE.bath_mid(i)
			check(door_at.call(Vector3(bm.x, bm.y, bm.z + 6.0)), "%s: bath %d's door" % [emp, i])
			var P := PALACE.pool(i)
			var pc := P.get_center()
			check_eq(snappedf(t.floor_top(Vector3(pc.x, 0.5, pc.y)), 0.01), PALACE.FL, "%s: bath %d - its pool's bottom under the water" % [emp, i])
			check(PALACE.WATER_Y > PALACE.FL + 0.5 and PALACE.WATER_Y < bm.y, "%s: its water waist deep, under its floor" % emp)
			check_eq(snappedf(t.floor_top(Vector3(P.position.x - 1.0, bm.y + 0.1, pc.y)), 0.01), snappedf(bm.y, 0.01), "%s: bath %d - its floor round the pool" % [emp, i])
			var sx := P.end.x - 0.3 if i == 0 else P.position.x + 0.3   # (its steps: out of the water to the floor)
			check(t.floor_top(Vector3(sx, 0.9, pc.y)) > 0.6, "%s: bath %d - steps out of its pool" % [emp, i])
		for d: Array in doors:   # (nothing solid in a doorway: its opening clear)
			var p: Vector3 = (d[0] as Vector3) + Vector3(0, 0.05, 0)
			if Vector2(p.x, p.z).length() < 40.0:
				check(t.push(p, 0.25).length() < 0.02, "%s: the palace's doorway at %s clear" % [emp, p])
		var kings := 0
		var seated := 0
		for p: Array in pal["posts"]:
			var at: Vector3 = p[1]
			if str(p[0]) == "king":
				kings += 1
				check(absf(t.floor_top(at + Vector3(0, 0.3, 0)) - PALACE.DAIS_Y) < 0.02, "%s: the king's feet on his dais" % emp)
				check(t.indoors(at), "%s: the throne room roofed" % emp)
			if str(p[0]) == "politician":
				seated += 1
				check(absf(t.floor_top(at + Vector3(0, 0.3, 0)) - at.y) < 0.02, "%s: a politician's seat - no solid in it (%s)" % [emp, at])
				var along := Vector3(0, 0, 0.6) if absf((p[2] as Vector3).x) > 0.5 else Vector3(0.6, 0, 0)   # (along his bench)
				check(t.floor_top(at + Vector3(0, 0.3, 0) + along) > at.y + 0.4, "%s: the bench beside him solid (%s)" % [emp, at])
		check_eq(kings, 1, "%s: one king" % emp)
		check(seated >= 6, "%s: the assembly's benches taken (%d)" % [emp, seated])
		t.free()


const STEP := 0.75


## The ground walked from the town's middle street (a grid of STEP m, each cell's floor height).
func _walk(t: CosmosTown, H: float, kind: String, emp: String) -> Dictionary:
	var n := int(H * 2.0 / STEP)
	var seen := {}
	var g: Dictionary = TownStreets.gates(kind, emp)[0]
	var p0: Vector3 = (g["at"] as Vector3) - (g["out"] as Vector3) * 3.0
	var start := Vector2i(int((p0.x + H) / STEP), int((p0.z + H) / STEP))
	seen[start] = 0.075
	var todo: Array = [start]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		var h: float = seen[c]
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q := c + d
			if q.x < 0 or q.y < 0 or q.x >= n or q.y >= n or seen.has(q):
				continue
			var p := Vector3(q.x * STEP - H + STEP * 0.5, h, q.y * STEP - H + STEP * 0.5)
			var f := t.floor_top(p)
			if f < -0.2 or f > h + 0.45:
				continue
			if t.push(Vector3(p.x, f, p.z), 0.3).length() > 0.05:
				continue
			seen[q] = f
			todo.append(q)
	return seen


func _near(seen: Dictionary, p: Vector3, H: float) -> bool:
	var c := Vector2i(int((p.x + H) / STEP), int((p.z + H) / STEP))
	for i in range(-1, 2):
		for j in range(-1, 2):
			if seen.has(c + Vector2i(i, j)):
				return true
	return false
