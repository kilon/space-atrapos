extends "res://tests/test_case.gd"
## The title's flight (scripts/ui/title_flight.gd): its solid letters whole, its cities different and off the way.

func test_letters_are_solid() -> void:
	var T: GDScript = load("res://scripts/ui/title_flight.gd")
	var f := NeonTheme.title_font()
	for ch in "ATRPOS":
		var L: Dictionary = T.letter(f, ch.unicode_at(0))
		check(not L.is_empty(), "%s: made" % ch)
		if L.is_empty():
			continue
		var a: Array = (L["mesh"] as ArrayMesh).surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		# (closed: its faces' turned volumes add up to a letter's - none missing, none inside out)
		var vol := 0.0
		for i in range(0, v.size(), 3):
			vol -= v[i].dot(v[i + 1].cross(v[i + 2])) / 6.0
		var bb := (L["mesh"] as ArrayMesh).get_aabb()
		check(vol > bb.get_volume() * 0.25 and vol < bb.get_volume() * 0.9, "%s: a closed solid (%.3f of its box)" % [ch, vol / bb.get_volume()])


func test_cities_stand_off_the_way() -> void:
	var T: GDScript = load("res://scripts/ui/title_flight.gd")
	var sizes := {}
	for i in [3, 4, 9, 40]:
		var a: Array = T.city(i)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		sizes[v.size()] = true
		var near := INF
		for p in v:
			near = minf(near, absf(p.x - T.way(i * float(T.CITY_EVERY) - p.z)))
		check(near > 14.0, "city %d: clear of the way (%.1f m)" % [i, near])
		check(v.size() == (a[Mesh.ARRAY_COLOR] as PackedColorArray).size() and v.size() < 60000, "city %d: light (%d corners)" % [i, v.size()])
	check(sizes.size() > 1, "no two alike")
	check(absf(T.way(0.0) - T.way(float(T.PERIOD) * float(T.CELL))) < 0.01, "the way comes round on itself")
