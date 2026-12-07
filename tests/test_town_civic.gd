extends TestCase
## The towns' civic buildings (town_civic.gd - TownPlaces.CIVIC): every town of every empire has its mayor's hall
## (the mayor at his post in it), its guardhouse (its guards at it, prisoners in its jail's cells) and its market hall
## (traders at its stalls); each on its own lots, clear of the rest; walked into through its door - the mayor reached
## on foot from the street, the prisoners not (behind their cells' bars, nothing in their way inside them).

const EMPIRES := ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades"]
const CIVIC := preload("res://scripts/world/life/town_civic.gd")


func test_every_town_has_its_civic_buildings() -> void:
	for emp in EMPIRES:
		for kind in ["city", "village"]:
			for seed in [1, 5, 9, 13]:
				var P := TownPlaces.plan(kind, emp, seed)
				var tag := "%s %s %d" % [emp, kind, seed]
				var by := {}
				for e: Dictionary in P["civic"]:
					by[e["role"]] = e
				for role in ["hall", "guard", "market"]:
					check(by.has(role), "%s: its %s" % [tag, role])
				if by.size() < 3:
					continue
				var who := func(e: Dictionary, w: String) -> int:
					return (e["posts"] as Array).filter(func(p): return str(p[0]) == w).size()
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
					var y := t.floor_top(Vector3(at.x, 0.3, at.z))
					var tag := "%s %s: the %s's %s" % [emp, kind, e["role"], p[0]]
					check(t.push(Vector3(at.x, y, at.z), 0.38).length() < 0.02, "%s - nothing in his way where he stands (%s)" % [tag, at])
					var outside := str(p[0]) == "guard" and (at - (e["o"] as Vector3)).dot(e["in"]) < 0.0
					if str(p[0]) == "prisoner":
						check(not _near(seen, at, H), "%s - locked in his cell" % tag)
					elif not outside:
						check(_near(seen, at, H), "%s - reached on foot through the door" % tag)
					if str(p[0]) in ["mayor", "prisoner", "captain"]:
						check(t.indoors(Vector3(at.x, y, at.z)), "%s - under a roof" % tag)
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
