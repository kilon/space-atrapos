extends "res://tests/test_case.gd"
## The high ground's crags (PlanetShape.crag, 2026-12-22): cliffs, gullies and tors on the mountains - never on the ground
## the towns, harbours and rivers stand on, never over a cave's or a dungeon's mouth, only ever rock added on a world with a
## sea; and the ground's materials (tools/make_ground_textures.py) in the terrain shader.


func _dirs(n: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	return range(n).map(func(_i): return Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized())


func test_crags_on_the_high_ground_alone() -> void:
	var s := PlanetShape.of({"id": "t", "type": "ocean", "template": "terran", "variant": 0, "size": 760, "seed": 11, "system": Galaxy.HOME}, false)
	var most := 0.0
	var top := 0.0
	for d: Vector3 in _dirs(4000):
		var h := s.raw_height(d)
		var c := s.crag(d, h)
		most = maxf(most, c)
		top = maxf(top, h + c)
		if c < 0.0 or (h < s.amp * 0.34 and c != 0.0):
			check(false, "a crag of %.1f m on ground %.1f m high (amp %.0f)" % [c, h, s.amp])
			return
	check(most > 5.0, "crags on its mountains (up to %.1f m)" % most)
	check(top < s.top(), "its top holds them (%.0f of %.0f m)" % [top, s.top()])


func test_none_over_the_caves() -> void:
	var s := PlanetShape.of({"id": "t", "type": "moon", "template": "barren", "variant": 0, "size": 400, "seed": 5, "system": Galaxy.HOME})
	check(not s.crag_sites().is_empty(), "caves and dungeons to keep clear of (%d)" % s.crag_sites().size())
	for c in s.crag_sites():
		var d: Vector3 = c[0]
		check(s.crag(d, s.amp) == 0.0, "no crag over a mouth")
		var a := s.height(d)
		check(absf(a - s._plain(d)) < 0.001, "its ground as it was made for")


func test_the_ground_has_its_materials() -> void:
	PlanetLook.ground_layers()
	var t := PlanetLook.TERRAIN.get_default_texture_parameter("ground_tex") as TextureLayered
	check(t != null and t.get_layers() == 8, "eight layers of ground in the terrain shader")
	check(t != null and t.has_mipmaps(), "with mipmaps (no shimmer far off)")
