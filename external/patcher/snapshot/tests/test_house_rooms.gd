extends TestCase
## The towns' houses inside (scripts/world/life/house_rooms.gd): every house cut into a hall and rooms - a living room, a
## kitchen, a study, bedrooms (two at least), bathrooms (two at least) - every room's doorway reached, its furniture clear of
## the doorways; its people's posts (beds, the hearth, the table, the couch, the desk, the basin) each with a way in from
## the front door; a city's houses built with them (CosmosTown._make's "homes").

const HouseRooms := preload("res://scripts/world/life/house_rooms.gd")


func _kinds(hp: Dictionary) -> Array:
	var out: Array = []
	for fl: Dictionary in hp["floors"]:
		for rm: Dictionary in fl["rooms"]:
			out.append(str(rm["kind"]))
	return out


func test_every_house_has_its_rooms() -> void:
	var rng := RandomNumberGenerator.new()
	for size in [Vector2i(3, 4), Vector2i(4, 3), Vector2i(3, 6), Vector2i(5, 5), Vector2i(7, 6)]:   # (houses 3 x 4 cells at the least)
		for door in 4:
			rng.seed = hash([size, door])
			var dlen: int = size.y if door < 2 else size.x
			var dcell: int = 1 if door in [0, 2] else dlen / 2
			var hp := HouseRooms.plan(size.x, size.y, 2, door, dcell, rng)
			var k := _kinds(hp)
			var tag := "%dx%d door %d" % [size.x, size.y, door]
			check(k.count("bed") >= 2, "%s: bedrooms (%s)" % [tag, str(k)])
			check(k.count("bath") >= 2, "%s: bathrooms (%s)" % [tag, str(k)])
			check(k.has("kitchen") and k.has("living"), "%s: a kitchen and a living room (%s)" % [tag, str(k)])
			for fl: Dictionary in hp["floors"]:
				for rm: Dictionary in fl["rooms"]:
					check(not (rm["door"] as Array).is_empty(), "%s: the %s has a doorway" % [tag, rm["kind"]])


func test_posts_and_their_ways() -> void:
	var m := CosmosTown._make("city", 5, "minoa")
	var homes: Array = m.get("homes", [])
	check(homes.size() > 8, "a city's houses with rooms (%d)" % homes.size())
	var beds := 0
	var kinds := {}
	for hd: Dictionary in homes:
		for p: Array in hd["posts"]:
			kinds[str(p[0])] = true
			if str(p[0]) == "bed":
				beds += 1
			var way: Array = p[4]
			check(way.size() >= 3, "a post's way in from the front door (%d points)" % way.size())
			check((way[-1] as Vector3).distance_to(p[1]) < 0.01, "a way ends at its post")
	check(beds >= homes.size() * 2, "beds enough for households (%d for %d houses)" % [beds, homes.size()])
	for k in ["bed", "cook", "eat", "rest", "work", "wash"]:
		check(kinds.has(k), "some house has a %s post" % k)


## A town's solids (CosmosTown._make's) to look things up in: floors, walls.
func _solids(m: Dictionary) -> CosmosSolids:
	var s := CosmosSolids.new()
	s._solids = m["solids"]
	s._grid = m["grid"]
	s.ground = 0.0
	return s


## Every empire's houses: each way their people walk (and you, the same rooms - the front door, the hall, the spiral
## staircase, the doorways) stands on a floor all along it at its own height - never over the open stairwell (2026-12-10:
## the way off the staircase's head went over the well; the head's tread stopped short of the landing, a gap to drop
## down through) - and the stairwell's corners, round the treads, are filled to the next floor: no pocket to drop into
## off a tread's outer edge and be held there under the treads (the playtest's walker was).
func test_houses_walkable_every_empire() -> void:
	for emp in ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades"]:
		var m := CosmosTown._make("city", 5, emp)
		var s := _solids(m)
		var homes: Array = m.get("homes", [])
		check(homes.size() > 4, "%s: houses with rooms (%d)" % [emp, homes.size()])
		var off := 0
		var first := ""
		var wells := 0
		var open := 0
		for hd: Dictionary in homes:
			var base: float = (hd["mid"] as Vector3).y
			var up := false
			for p: Array in hd["posts"]:
				var way: Array = p[4]
				for i in way.size() - 3:   # (up to the last point before its furniture: its stand and post are the furniture's own)
					var a: Vector3 = way[i]
					var b: Vector3 = way[i + 1]
					up = up or b.y > base + 1.0
					var n := maxi(1, ceili(a.distance_to(b) / 0.2))
					for k in n + 1:
						var q := a.lerp(b, float(k) / n)
						var f := s.floor_top(q + Vector3(0, 0.05, 0))
						if absf(f - q.y) > 0.36:
							off += 1
							if first == "":
								first = "%s at %s (floor %.2f)" % [p[0], q, f]
			if up:   # (two storeys: its stairwell in the corner cell - the treads round a column in its middle)
				var c := (hd["rect"] as Rect2).position + Vector2(2.0, 2.0)
				for sx: float in [-1.55, 1.55]:
					for sz: float in [-1.55, 1.55]:
						wells += 1
						var top := s.floor_top(Vector3(c.x + sx, base + BuildKit.WALL_H - 0.3, c.y + sz))
						if top < base + BuildKit.WALL_H - 0.05:
							open += 1
		check(off == 0, "%s: the houses' ways stand on their floors all along (%d points off; first: %s)" % [emp, off, first])
		check(wells > 0 and open == 0, "%s: the stairwells' corners filled to the next floor (%d of %d open)" % [emp, open, wells])
		s.free()


## A body pushed by one block into a thin wall goes back out the side it came from - never out of the wall's far face
## (2026-12-10: jetting up a house's stairwell and down again, the treads' push carried the walker into the outer wall
## and the wall's own push, out its nearest face, put it outside the house).
func test_push_never_through_a_wall() -> void:
	var s := CosmosSolids.new()
	var tread := CosmosSolids.Prism.new(PackedVector2Array([Vector2(0.5, -1), Vector2(2, -1), Vector2(2, 1), Vector2(0.5, 1)]), 0.6, 0.72)
	s._solids = [tread, AABB(Vector3(0, 0, -3), Vector3(0.3, 3, 6))]   # (the tread first: its push, then the wall's)
	s._grid = CosmosSolids.grid_of(s._solids)
	var p := Vector3(0.8, 0.0, 0.0)   # (under the tread's edge, clear of the wall)
	var q := p + s.push(p, 0.45)
	check(q.x >= 0.3 + 0.45 - 0.01, "pushed back to the wall's own side (x %.2f)" % q.x)
	s.free()
