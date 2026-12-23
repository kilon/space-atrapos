extends TestCase
## The ground in C++ (native/src/ground.cpp) is the scripts' to the last bit: towns, caves and saves stand on it. Each kind
## of world - its big shapes, crags, towns, canals, lakes and rivers, the Labyrinth's cliff - and its patches' meshes.

const NATIVE := preload("res://scripts/core/native.gd")


## `sh` as the scripts work it out: the same world without its native side.
func _plain_twin(rec: Dictionary, flats: Array, water: PlanetWater, bluff: PackedFloat64Array) -> PlanetShape:
	var s := PlanetShape.of(rec, false)
	s._nat = null
	s.set_flats(flats)
	if water != null:   # (its own: the same lists, no native side)
		var w := PlanetWater.new()
		for p in water.get_property_list():
			if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and p["name"] != "_nat":
				w.set(p["name"], water.get(p["name"]))
		s.water = w
	s.bluff = bluff
	s.crags_clear()
	return s


func _dirs(sh: PlanetShape, n: int) -> PackedVector3Array:
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var out := PackedVector3Array()
	for i in n:
		out.append(Vector3(r.randfn(), r.randfn(), r.randfn()).normalized())
	for f in sh.flats:   # (in and round its towns)
		for i in 400:
			out.append(((f[0] as Vector3) + Vector3(r.randfn(), r.randfn(), r.randfn()) * 0.03).normalized())
	if sh.water != null:   # (in and by its rivers and lakes)
		for i in range(0, sh.water.pts.size(), 7):
			out.append((sh.water.pts[i] + Vector3(r.randfn(), r.randfn(), r.randfn()) * 12.0).normalized())
		for i in range(0, sh.water._lc_p.size(), 5):
			out.append((sh.water._lc_p[i] + Vector3(r.randfn(), r.randfn(), r.randfn()) * 9.0).normalized())
	return out


func _same(sh: PlanetShape, tw: PlanetShape, label: String, n := 6000) -> void:
	check(sh._nat != null and tw._nat == null, "%s: one native, one not" % label)
	if sh._nat == null:
		return
	var D := _dirs(sh, n)
	if sh.bluff.size() > 0:
		var r := RandomNumberGenerator.new()
		for i in 3000:
			D.append((Vector3(sh.bluff[0], sh.bluff[1], sh.bluff[2]) + Vector3(r.randfn(), r.randfn(), r.randfn()) * 0.06).normalized())
	var bad := {}
	var worst := 0.0
	for d in D:
		for pair in [["raw", sh.raw_height(d), tw.raw_height(d)], ["height", sh.height(d), tw.height(d)], ["no cliff", sh.height(d, false), tw.height(d, false)],
				["plain", sh._plain(d), tw._plain(d)], ["dry", sh.height_dry(d), tw.height_dry(d)], ["crag", sh.crag(d, 40.0), tw.crag(d, 40.0)],
				["wet", sh.water.wet(d) if sh.water != null else 0.0, tw.water.wet(d) if tw.water != null else 0.0]]:
			if pair[1] != pair[2]:
				bad[pair[0]] = int(bad.get(pair[0], 0)) + 1
				worst = maxf(worst, absf(pair[1] - pair[2]))
	check(bad.is_empty(), "%s: the same to the last bit at %d places (not: %s, by up to %s m)" % [label, D.size(), bad, worst])


func test_the_same_ground_on_every_kind_of_world() -> void:
	if not NATIVE.up():
		check(not OS.has_feature("linux"), "the library loads")
		return
	for ty in ["ocean", "ice", "volcanic", "moon", "desert"]:
		for seed in [11, 4242]:
			var rec := {"type": ty, "template": "barren", "variant": seed % 5, "size": 80.0 + seed % 40, "seed": seed}
			_same(PlanetShape.of(rec, false), _plain_twin(rec, [], null, PackedFloat64Array()), "%s %d" % [ty, seed], 2500)


func test_the_same_with_towns_rivers_lakes_and_a_cliff() -> void:
	if not NATIVE.up():
		return
	var done := 0
	for r in Cosmos.planet_records(Galaxy.HOME):
		if not str(r.get("type", "")) in ["ocean", "moon"] or done > 2:
			continue
		var sh := PlanetShape.of(r, false)
		var towns := CosmosTown.sites(sh, r, Galaxy.owner_of(str(r.get("system", Galaxy.HOME))))
		if towns.is_empty():
			continue
		done += 1
		var fl := CosmosTown.flats_of(towns, sh.radius)
		sh.set_flats(fl)
		if sh.sea == 1:
			sh.water = PlanetWater.make(sh)
			fl = fl + SeaPorts.flats_of(SeaPorts.dry(sh, SeaPorts.of(sh, r, towns)), sh.radius)
			sh.set_flats(fl)
		var n: Vector3 = Vector3(0.3, 0.8, -0.4).normalized()   # (a cliff like the Labyrinth's)
		var way := n.cross(Vector3.RIGHT).normalized()
		var side := n.cross(way)
		var B := PackedFloat64Array([n.x, n.y, n.z, way.x, way.y, way.z, side.x, side.y, side.z, 20.0, 90.0, cos(600.0 / sh.radius), 1.3])
		sh.bluff = B
		_same(sh, _plain_twin(r, fl, sh.water, B), str(r.get("name", "?")))
		if sh.water != null:   # (its rivers forded after: told of it)
			sh.water.ford([{"pts": sh.water.pts.slice(40, 60)}])
			_same(sh, _plain_twin(r, fl, sh.water, B), "%s, forded" % r.get("name", "?"), 500)
	check(done > 0, "a world with towns tried")


func test_the_same_patches() -> void:
	if not NATIVE.up():
		return
	for r in Cosmos.planet_records(Galaxy.HOME):
		if str(r.get("type", "")) != "ocean":
			continue
		var sh := PlanetShape.of(r, false)
		sh.water = PlanetWater.make(sh)
		var tw := _plain_twin(r, [], sh.water, PackedFloat64Array())
		var pl := CosmosPlanet.new()
		pl.radius = sh.radius
		pl.max_level = 9
		for q in [[2, -1.0, -1.0, 2.0, 0, []], [0, 0.25, -0.5, 0.25, 3, [0.0, -0.5, 0.5]], [5, 0.125, 0.0625, 0.0625, 7, [0.125, 0.0, 0.125]]]:
			var got: Array = []
			for s: PlanetShape in [sh, tw]:
				pl.shape = s
				var par: Array = []
				if not (q[5] as Array).is_empty():
					var pp := CosmosPlanet.Patch.new()
					pp.level = q[4] - 1
					pl._build(pp, q[0], q[5][0], q[5][1], q[5][2], Vector3.ZERO)
					par = [pp.hs, q[5][0], q[5][1], q[5][2]]
				var p := CosmosPlanet.Patch.new()
				p.level = q[4]
				var c := PlanetShape.face_dir(PlanetShape.face_axes(q[0])[0], PlanetShape.face_axes(q[0])[1], PlanetShape.face_axes(q[0])[2], q[1] + q[3] * 0.5, q[2] + q[3] * 0.5)
				p.digs = PackedFloat64Array([c.x, c.y, c.z, 6.0, s.height(c), 0.0])
				pl._build(p, q[0], q[1], q[2], q[3], c * sh.radius, par)
				got.append([p.hs, p.steep, p.rad_new] + p.arrays)
			for i in got[0].size():
				check(got[0][i] == got[1][i], "a patch at level %d: its part %d the same" % [q[4], i])
		pl.free()
		return
