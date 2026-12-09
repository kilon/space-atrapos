extends TestCase
## A city's temple (town_temple.gd - TownPlaces.CIVIC.TEMPLE): every city of every empire has one, on its own ground
## (no street, square, park or civic building on it), its god's statue in it (temple_statue_look.gd) at least 6 m tall
## over its base, its great doorway clear (nothing in the opening, nothing where its leaf swings), its priests at their
## posts - reached on foot from the street through the door, nothing in their way; a village has none.

const EMPIRES := ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades"]
const TEMPLE := preload("res://scripts/world/life/town_temple.gd")
const STATUE := preload("res://scripts/world/looks/temple_statue_look.gd")


func test_every_city_has_its_temple() -> void:
	for emp in EMPIRES:
		check((TownPlaces.plan("village", emp, 5).get("temple", []) as Array).is_empty(), "%s: no temple in a village" % emp)
		for seed in [1, 5, 9]:
			var P := TownPlaces.plan("city", emp, seed)
			var tag := "%s city %d" % [emp, seed]
			var ts: Array = P.get("temple", [])
			check_eq(ts.size(), 1, "%s: its temple" % tag)
			if ts.is_empty():
				continue
			var e: Dictionary = ts[0]
			var r: Rect2 = e["r"]
			var H: float = CosmosTown.layout("city")["half"]
			check(Rect2(-H, -H, H * 2.0, H * 2.0).encloses(r), "%s: in the town" % tag)
			for pl: Dictionary in (P["squares"] as Array) + (P["parks"] as Array) + (P["civic"] as Array):
				check(not (pl["r"] as Rect2).intersects(r), "%s: its %s off the temple's ground" % [tag, pl.get("role", "place")])
			for st: Dictionary in TownStreets.pieces("city", emp):
				check(not (st["r"] as Rect2).intersects(r.grow(-0.05)), "%s: no street through the temple (%s)" % [tag, st["r"]])
			check((P["taken"] as Array).has(r), "%s: no houses on its ground" % tag)
			check_eq((e["posts"] as Array).filter(func(p): return str(p[0]) == "priest").size(), 3, "%s: its priests' posts" % tag)
			check(not (e["haunts"] as Array).is_empty(), "%s: the town's people come before the god" % tag)
			check(TEMPLE.sign_name(emp).begins_with("Temple of "), "%s: its signpost's name" % tag)


## Each god's statue: at least 6 m over its base, standing on it (nothing below its foot), within the hall's height.
func test_statues_tall() -> void:
	for emp in EMPIRES:
		var d: Dictionary = STATUE.build(3, {"empire": emp})
		var m: ArrayMesh = d["mesh"]
		var bb := m.get_aabb()
		var tall := bb.end.y - STATUE.PLINTH
		check(tall >= 6.0, "%s: the god %.2f m tall over the base" % [emp, tall])
		check(bb.end.y < TEMPLE.COL_H - 0.3, "%s: under the hall's ceiling (%.2f m)" % [emp, bb.end.y])
		check(bb.position.y > -0.01, "%s: nothing under the base's foot" % emp)
		check(maxf(absf(bb.position.x), absf(bb.end.x)) < 3.0 and maxf(absf(bb.position.z), absf(bb.end.z)) < 2.8, "%s: on its base (%s)" % [emp, bb])
		check(int(d["tris"]) < 30000, "%s: the statue's triangles (%d)" % [emp, int(d["tris"])])


## Built: the statue in the hall, the doorway clear, its leaf's swing clear, the priests reached through the door.
func test_built_walked_into() -> void:
	for emp in EMPIRES:
		var m := CosmosTown._make("city", 5, emp)
		var ts: Array = (m["places"] as Dictionary).get("temple", [])
		check_eq(ts.size(), 1, "%s: built with its temple" % emp)
		if ts.is_empty():
			continue
		var e: Dictionary = ts[0]
		var t := CosmosTown.new()
		t._solids = m["solids"]
		t._grid = m["grid"]
		t.wet = m["wet"]
		var door: Vector3 = e["door"]
		check((m["doors"] as Array).any(func(d): return (d[0] as Vector3).distance_to(door) < 0.01 and absf(float(d[2]) - TEMPLE.DOOR_K) < 0.01), "%s: its great door hung" % emp)
		# (the opening and the leaf's swing: no solid in them)
		var dw := BuildKit.DOOR_W * 0.5 * TEMPLE.DOOR_K - 0.25
		var dh := BuildKit.DOOR_H * TEMPLE.DOOR_K
		var cv0: float = e["cv0"]
		var zones := [[TEMPLE.at(e, -dw, cv0 - 0.5, TEMPLE.FY + 0.1), TEMPLE.at(e, dw, cv0 + TEMPLE.WALL + 0.5, TEMPLE.FY + dh - 0.1), "its doorway"],
			[TEMPLE.at(e, -dw, cv0 + TEMPLE.WALL * 0.5, TEMPLE.FY + 0.1), TEMPLE.at(e, dw, cv0 + TEMPLE.WALL + 3.3, TEMPLE.FY + dh - 0.2), "where its leaf swings"]]
		for z: Array in zones:
			var a: Vector3 = z[0]
			var c: Vector3 = z[1]
			var zb := AABB(a.min(c), (a.max(c) - a.min(c)))
			var hits := (m["solids"] as Array).filter(func(s): return s is AABB and (s as AABB).intersects(zb))
			check(hits.is_empty(), "%s: nothing in %s (%s)" % [emp, z[2], hits.slice(0, 3)])
		# (the god on its base: solid, its top far over the floor)
		var sp := TEMPLE.at(e, 0.0, float(e["vs"]), TEMPLE.FY + 6.0)
		check(t.push(sp, 0.3).length() > 0.01, "%s: the statue solid" % emp)
		var seen := _walk(t, 85.0, emp)
		for p: Array in e["posts"]:
			var at: Vector3 = p[1]
			var y := t.floor_top(at + Vector3(0, 0.3, 0))
			check(absf(y - TEMPLE.FY) < 0.05, "%s: a priest on the temple's floor (%.2f)" % [emp, y])
			check(t.push(Vector3(at.x, y, at.z), 0.38).length() < 0.02, "%s: nothing in a priest's way where he stands (%s)" % [emp, at])
			check(_near(seen, at, 85.0), "%s: a priest reached on foot through the door (%s)" % [emp, at])
		t.free()


## The temple's own triangles (its share of the city's budget - test_town_places.test_budgets).
func test_triangles() -> void:
	for emp in EMPIRES:
		var e: Dictionary = TownPlaces.plan("city", emp, 5)["temple"][0]
		var b := CosmosTown.Builder.new()
		b.emp = emp
		b.taper = float((CosmosTown.LOOKS[emp] as Array)[12])
		TEMPLE.build(b, e, "city", emp)
		check_lt(float(b.idx.size() / 3), 45000.0, "%s: the temple's triangles (%d)" % [emp, b.idx.size() / 3])


const STEP := 0.75


## The ground walked from the town's first gate (a grid of STEP m, each cell's floor height).
func _walk(t: CosmosTown, H: float, emp: String) -> Dictionary:
	var n := int(H * 2.0 / STEP)
	var seen := {}
	var g: Dictionary = TownStreets.gates("city", emp)[0]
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

