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
