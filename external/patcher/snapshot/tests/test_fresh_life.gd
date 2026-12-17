extends TestCase
## The rivers' and lakes' life (scripts/world/life/fresh_life.gd, looks: freshwater_look.gd): by a lake and by a
## river of Amnissos the look over the ground finds water to swim in, reeds at the shallows, pondweed on the beds,
## stones, lilies on the lake - each under or on the water where it should be - and the same spots again when looked
## over from a little further on; the meshes are made.

const FRESH := "res://scripts/world/life/fresh_life.gd"
var _old_system := ""


func setup() -> void:
	_old_system = Galaxy.current_system
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)
	Cosmos.arrive_from = ""


func teardown() -> void:
	Galaxy.current_system = _old_system
	Cosmos.arrive_from = ""


func _shape() -> PlanetShape:
	for r in Cosmos.planet_records(Galaxy.HOME):
		if str(r.get("name", "")) == "Amnissos":
			var sh := PlanetShape.of(r, false)
			var towns := CosmosTown.sites(sh, r, Galaxy.owner_of(str(r.get("system", Galaxy.HOME))))
			sh.set_flats(CosmosTown.flats_of(towns, sh.radius))
			sh.water = PlanetWater.make(sh)
			return sh
	return null


func _scan(sh: PlanetShape, me: Vector3) -> Dictionary:
	var holder := {}
	(load(FRESH) as GDScript)._scan(holder, sh, sh.radius, me)
	return holder.get("r", {})


func _count(r: Dictionary, k: String) -> int:
	var b: PackedFloat32Array = r["bufs"].get(k, PackedFloat32Array())
	return b.size() / (16 if k == "rock" else 12)


func test_life_in_a_lake_and_a_river() -> void:
	var sh := _shape()
	check(sh != null and sh.water != null, "Amnissos and its water")
	if sh == null or sh.water == null:
		return
	var w: PlanetWater = sh.water
	# (a lake's deep middle: the cell furthest in from its shore)
	var best := -1
	for i in w._lc_p.size():
		if w._lc_l[i] >= 0 and (best < 0 or w._lc_b[i] > w._lc_b[best]):
			best = i
	check(best >= 0, "a lake")
	var by_lake: Vector3 = w._lc_p[best]
	var lake := _scan(sh, by_lake)
	var tally := {}
	for k in ["reeds", "lily", "lily_flower", "weed", "rock", "crayfish", "frog"]:
		tally[k] = _count(lake, k)
	print("  by the lake: %s, %d spots to swim" % [tally, lake["spots"].size()])
	check(lake["spots"].size() > 20, "deep water to swim in (%d spots)" % lake["spots"].size())
	check(tally["weed"] > 10 and tally["rock"] > 5, "pondweed and stones on the bed")
	check(tally["lily"] + tally["lily_flower"] > 5 and tally["lily_flower"] > 0, "water lilies, some in flower")
	# (the weed under the water, the lilies on it)
	var b: PackedFloat32Array = lake["bufs"]["weed"]
	var under := 0
	for i in b.size() / 12:
		var p := Vector3(b[i * 12 + 3], b[i * 12 + 7], b[i * 12 + 11])
		var d := p.normalized()
		if p.length() < sh.radius + sh.water_level(d) - 0.1:
			under += 1
	check(under >= (b.size() / 12) * 0.95, "the pondweed under the water (%d of %d)" % [under, b.size() / 12])
	var lb: PackedFloat32Array = lake["bufs"]["lily"]
	if lb.size() >= 12:
		var p := Vector3(lb[3], lb[7], lb[11])
		check(absf(p.length() - (sh.radius + sh.water_level(p.normalized()))) < 0.1, "a lily on the water's surface")
	# (a little further on: the same plants where they were)
	var again := _scan(sh, by_lake + by_lake.normalized().cross(Vector3.UP).normalized() * 12.0)
	var a: PackedFloat32Array = lake["bufs"]["reeds"] if _count(lake, "reeds") > 0 else lake["bufs"]["weed"]
	var b2: PackedFloat32Array = again["bufs"]["reeds"] if _count(lake, "reeds") > 0 else again["bufs"]["weed"]
	var first := Vector3(a[3], a[7], a[11])
	var same := false
	for i in b2.size() / 12:
		if Vector3(b2[i * 12 + 3], b2[i * 12 + 7], b2[i * 12 + 11]).distance_to(first) < 0.01:
			same = true
	check(same, "looked over again from 12 m on: the same plant in the same place")
	# (a river: trout water, reeds at its edges)
	var mid := w.pts.size() / 2
	var river := _scan(sh, w.pts[mid])
	var rs: Array = river["spots"].filter(func(s): return bool(s[2]))
	print("  by the river: %d reeds, %d stones, %d spots (river %d)" % [_count(river, "reeds"), _count(river, "rock"), river["spots"].size(), rs.size()])
	check(_count(river, "rock") > 3, "stones in the river")
	check(_count(river, "reeds") + _count(river, "weed") > 3, "reeds and weed by the river")


func test_the_meshes() -> void:
	var m: Dictionary = (load("res://scripts/world/looks/freshwater_look.gd") as GDScript).build(7)
	for k in ["reeds", "lily", "lily_flower", "weed", "frog", "crayfish", "rock", "trout", "perch", "carp", "eel"]:
		var mesh: Mesh = m.get(k)
		check(mesh != null and mesh.get_surface_count() == 1 and mesh.get_aabb().size.length() > 0.02, "%s made (%s)" % [k, str(mesh.get_aabb().size) if mesh else "none"])
	var reeds: Mesh = m["reeds"]
	check(reeds.get_aabb().size.y > 1.0 and reeds.get_aabb().size.y < 2.4, "reeds a metre and more tall")
