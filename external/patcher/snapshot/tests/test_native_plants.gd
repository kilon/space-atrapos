extends TestCase
## The plants set out in C++ (native/src/plants.cpp) are the scripts' to the last bit: each plant's place, size and turn,
## the ones handed down a patch, their drawing buffers, trunks to bump into, and the near field gathered from them.

const NATIVE := preload("res://scripts/core/native.gd")
const GROUND := preload("res://tests/test_native_ground.gd")


## [the world, the same by its scripts, its plants, its record] - its towns, lakes and rivers on it.
func _world(rec: Dictionary) -> Array:
	var sh := PlanetShape.of(rec, false)
	var towns := CosmosTown.sites(sh, rec, Galaxy.owner_of(str(rec.get("system", Galaxy.HOME))))
	var fl := CosmosTown.flats_of(towns, sh.radius) if not towns.is_empty() else []
	sh.set_flats(fl)
	if sh.sea == 1:
		sh.water = PlanetWater.make(sh)
	var g := GROUND.new()
	return [sh, g._plain_twin(rec, fl, sh.water, PackedFloat64Array()), CosmosFlora.design(sh, int(rec.get("seed", 1)), str(rec["type"]))]


func _spots(sh: PlanetShape) -> Array:   # ([face, a, b]: in and by its towns, its water, and anywhere)
	var dirs: Array = []
	for f in sh.flats.slice(0, 3):
		dirs.append(f[0])
	if sh.water != null:
		for i in range(0, sh.water.pts.size(), maxi(sh.water.pts.size() / 4, 1)):
			dirs.append(sh.water.pts[i].normalized())
		for i in range(0, sh.water._lc_p.size(), maxi(sh.water._lc_p.size() / 3, 1)):
			dirs.append(sh.water._lc_p[i].normalized())
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in 5:
		dirs.append(Vector3(r.randfn(), r.randfn(), r.randfn()).normalized())
	var out: Array = []
	for d: Vector3 in dirs:
		for f in 6:
			var ax := PlanetShape.face_axes(f)
			var w := d.dot(ax[0])
			if w >= absf(d.dot(ax[1])) and w >= absf(d.dot(ax[2])):
				out.append([f, atan(d.dot(ax[1]) / w) / (PI * 0.25), atan(d.dot(ax[2]) / w) / (PI * 0.25), d])
				break
	return out


func test_the_same_plants_to_the_last_bit() -> void:
	if not NATIVE.up():
		check(not OS.has_feature("linux"), "the library loads")
		return
	var planet: Node = load("res://scripts/world/space/cosmos_planet.gd").new()
	var recs: Array = []
	for r in Cosmos.planet_records(Galaxy.HOME):
		if str(r.get("type", "")) == "ocean" and recs.is_empty():
			recs.append(r)
	for ty in ["ice", "volcanic", "moon", "desert"]:
		recs.append({"type": ty, "template": "barren", "variant": 2, "size": 90.0, "seed": 4242})
	var plants := 0
	var drawn := 0
	var near := 0
	var cleared := 0
	var us := [0, 0]
	for rec: Dictionary in recs:
		var w := _world(rec)
		var sh: PlanetShape = w[0]
		var tw: PlanetShape = w[1]
		var fl: Array = w[2]
		check(FloraLods.native(sh) != null and FloraLods.native(tw) == null, "%s: one native, one not" % rec["type"])
		var R := sh.radius
		for sp in _spots(sh):
			var ax := PlanetShape.face_axes(sp[0])
			var snaps := [[], []]
			for lv: int in [5, 8, 10]:
				var span := 2.0 / (1 << lv)
				var a0 := floorf((float(sp[1]) + 1.0) / span) * span - 1.0
				var b0 := floorf((float(sp[2]) + 1.0) / span) * span - 1.0
				var size: float = R * span * 0.9
				var hi := INF if lv == 5 else FloraLods.LEVEL_REACH * size
				var lo := 0.0 if lv == 10 else FloraLods.LEVEL_REACH * size * 0.5
				var P := 24
				var hs := PackedFloat32Array()
				for j in P + 3:
					for i in P + 3:
						hs.append(sh.height(PlanetShape.face_dir(ax[0], ax[1], ax[2], a0 + (i - 1) * span / P, b0 + (j - 1) * span / P)))
				var exact: bool = lv == 10
				var digs := PackedFloat64Array()
				if exact:   # (a carve in the middle of it)
					var c: Vector3 = sp[3]
					digs = PackedFloat64Array([c.x, c.y, c.z, 14.0, sh.height(c), 0.0])
				var bare := [[sp[3], cos(200.0 / R), PackedVector3Array([sp[3]]), PackedFloat32Array([cos(5.0 / R)])]]
				var got: Array = []
				for q in 2:
					var s: PlanetShape = [sh, tw][q]
					var t0 := Time.get_ticks_usec()
					var mine := FloraLods.own(fl, s, R, 11 + lv, ax[0], ax[1], ax[2], a0, b0, span, lo, hi, hs, P, exact)
					var half := FloraLods.inherit(mine, a0, b0, span * 0.5, mine, q == 1)
					var solids: Array = []
					var cen: Vector3 = (sp[3] as Vector3) * R
					var res := FloraLods.build(fl, s, R, mine, a0, b0, span, cen, hs, P, exact, digs, solids, bare)
					us[q] += Time.get_ticks_usec() - t0
					got.append([mine, half, res, solids])
					snaps[q].append([cen, res])
				for q in 4:
					check(var_to_bytes(got[0][q]) == var_to_bytes(got[1][q]), "%s level %d: the same %s" % [rec["type"], lv, ["plants", "handed down", "buffers", "trunks"][q]])
				var here := 0
				for k in got[0][0]:
					here += (got[0][0][k] as PackedFloat32Array).size() / FloraLods.REC
				var shown := 0
				for k in got[0][2]:
					if k is int:
						shown += int(got[0][2][k][1])
				plants += here
				drawn += shown
				cleared += here - shown
			# The near field gathered round there.
			planet._nf_groups = []
			for k in fl.size():
				var tier := k % 2
				planet._nf_groups.append([planet._nf_groups.size(), k, null, 0.0, 9.0 + k, false, 0.0, INF, tier])
				planet._nf_groups.append([planet._nf_groups.size(), k, null, 4.0, INF, true, 5.0, 90.0, 0])
			var cam: Vector3 = (sp[3] as Vector3) * (R + sh.height(sp[3]) + 1.7)
			var f: Array = []
			for q in 2:
				planet.shape = [sh, tw][q]
				var t0 := Time.get_ticks_usec()
				planet._nf_build(snaps[q], cam, [6.0, 30.0], [true, true], 1.3)
				us[q] += Time.get_ticks_usec() - t0
				f.append(planet._nf_res)
			check(var_to_bytes(f[0]) == var_to_bytes(f[1]), "%s: the same near field (%d, %d groups)" % [rec["type"], f[0].size(), f[1].size()])
			near += f[0].size()
	planet.shape = null
	planet.free()
	check(plants > 2000 and drawn > 1000 and near > 50 and cleared > 0, "plenty compared: %d plants, %d drawn, %d on cleared ground, %d near groups" % [plants, drawn, cleared, near])
	print("plants: %d, native %.1f ms, scripts %.1f ms" % [plants, us[0] / 1000.0, us[1] / 1000.0])
