extends TestCase
## The world's searches and faces in C++ (native/src/ways.cpp, town.cpp, ground.cpp's readers) are the scripts' to the last
## bit: rivers, sea routes, roads, towns' sites and buildings, hulls' grids, the plants' pictures.

const NATIVE := preload("res://scripts/core/native.gd")
const RT := preload("res://scripts/world/sea/river_traffic.gd")
const Builder := CosmosTown.Builder


func _worlds() -> Array:
	return [{"type": "ocean", "size": 240.0, "seed": 7171, "id": "a"}, {"type": "ice", "size": 300.0, "seed": 91, "id": "b"}]


## The same world without its native side.
func _plain(rec: Dictionary, water: PlanetWater) -> PlanetShape:
	var s := PlanetShape.of(rec, false)
	s._nat = null
	if water != null:
		var w := PlanetWater.new()
		for p in water.get_property_list():
			if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and p["name"] != "_nat":
				w.set(p["name"], water.get(p["name"]))
		s.water = w
	return s


func test_rivers() -> void:
	if NATIVE.make(&"AtrWays") == null:
		return
	var some := 0
	var sea_ways := 0
	for rec in _worlds():
		var sh := PlanetShape.of(rec, false)
		PlanetWater.native_make = false
		var a := PlanetWater.make(sh)
		PlanetWater.native_make = true
		var b := PlanetWater.make(sh)
		for k in ["pts", "rid", "hw", "lvl", "dep", "spd", "_reach", "_lc_p", "_lc_l", "_lc_b", "_hash", "_lc_hash", "lakes", "rivers"]:
			check(a.get(k) == b.get(k), "%s: the same %s" % [rec["id"], k])
		check(a._hash.keys() == b._hash.keys(), "%s: its cells in the same order" % rec["id"])
		some += b.pts.size()
		if b._nat == null:
			continue
		var c := _plain(rec, b).water
		if c == null:
			continue
		sh.water = b
		sh._native_water()
		var pl := _plain(rec, b)
		for li in b.lakes.size():
			var x := WatersLook._lake(b, li, [false], {}, sh)
			var y := WatersLook._lake(c, li, [false], {}, pl)
			check(x == y, "%s: lake %d's water the same" % [rec["id"], li])
		if b.rivers.size() > 0:
			var from := Vector3.ZERO
			for rv: Dictionary in b.rivers:
				if rv["into"] == "sea":
					var end := b.pts[int(rv["first"]) + int(rv["count"]) - 1].normalized()
					if from != Vector3.ZERO:
						var to := from.slerp(end, minf(1.0, 1500.0 / maxf(from.angle_to(end) * sh.radius, 1.0)))
						for ends in [[from, to], [end, (end + Vector3(0.02, 0.01, -0.02)).normalized()]]:
							var x: Array = RT._sea_way(sh, ends[0], ends[1])
							check(x == RT._sea_way(pl, ends[0], ends[1]), "%s: the same way over the sea" % rec["id"])
							sea_ways += int(x.size() > 0)
					from = end
		var r := RandomNumberGenerator.new()
		r.seed = 5
		var D := PackedVector3Array()
		for i in 1500:
			D.append(Vector3(r.randfn(), r.randfn(), r.randfn()).normalized())
		for i in range(0, b.pts.size(), 3):
			D.append((b.pts[i] + Vector3(r.randfn(), r.randfn(), r.randfn()) * 10.0).normalized())
		for i in range(0, b._lc_p.size(), 3):
			D.append((b._lc_p[i] + Vector3(r.randfn(), r.randfn(), r.randfn()) * 9.0).normalized())
		var bad := {}
		for d in D:
			for m in [["_lake_field", b._lake_field(d), c._lake_field(d)], ["level", b.level(d), c.level(d)], ["level 2", b.level(d, 2.0), c.level(d, 2.0)],
					["river_at", b.river_at(d), c.river_at(d)], ["covered", b.covered(d), c.covered(d)], ["crossing", b.crossing(d), c.crossing(d)], ["near", b.near_water(d), c.near_water(d)]]:
				if m[1] != m[2]:
					bad[m[0]] = int(bad.get(m[0], 0)) + 1
		check(bad.is_empty(), "%s: read the same at %d places (not: %s)" % [rec["id"], D.size(), bad])
	check(some > 0, "rivers to compare")
	check(sea_ways > 0, "ways over the sea to compare")


func test_levels() -> void:
	if NATIVE.make(&"AtrWays") == null:
		return
	var a := CosmosTown.Builder.new()
	a.emp = "minoa"
	for i in 6:
		a.column(Vector3(i * 1.7, 0, 0), 4.0 + i * 0.1, 0.3)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = a.verts
	arr[Mesh.ARRAY_NORMAL] = a.norms
	arr[Mesh.ARRAY_INDEX] = a.idx
	var got: Array = []
	for nat in [false, true]:
		var t := LodKit._Targeted.new(arr, false, nat)
		got.append([t.wv] + t.levels(a.idx.size() / 3, 24).map(func(l: Array) -> PackedInt32Array: return t.indices(l[1])))
	check(got[0] == got[1] and got[0].size() > 2, "the same levels of detail (%d)" % got[0].size())


func test_sites_roads_sea() -> void:
	if NATIVE.make(&"AtrWays") == null:
		return
	var roads := 0
	var routes := 0
	for rec in _worlds():
		var sh := PlanetShape.of(rec, false)
		if sh.sea == 1:
			sh.water = PlanetWater.make(sh)
			sh._native_water()
		var tw := _plain(rec, sh.water)
		check(sh._nat != null and tw._nat == null, "one native, one not")
		var A := CosmosTown.sites(sh, rec, "minoa")
		var B := CosmosTown.sites(tw, rec, "minoa")
		check(A == B, "%s: the same %d towns" % [rec["id"], A.size()])
		var fields := CosmosRoads.fields_of(sh, A)
		for i in mini(A.size() - 1, 2):
			var a: Vector3 = A[i]["dir"]
			var b: Vector3 = A[i + 1]["dir"]
			b = a.slerp(b, minf(1.0, 1800.0 / (a.angle_to(b) * sh.radius)))
			for wet in [0.0, 1600.0]:
				check(CosmosTown.water_between(sh, a, b, wet) == CosmosTown.water_between(tw, a, b, wet), "the same water between")
				var p := CosmosRoads.path(sh, a, b, wet, fields)
				var q := CosmosRoads.path(tw, a, b, wet, fields)
				check(p == q, "%s: the same road (%d, %d points)" % [rec["id"], p.size(), q.size()])
				roads += int(p.size() > 0)
		# The sea: from open water to open water.
		var sea := SeaRoutes._native(sh)
		var cost := {}
		var r := RandomNumberGenerator.new()
		r.seed = 3
		var cells: Array = []
		var c0 := Vector3.ZERO
		for t in 3000:
			var d := Vector3(r.randfn(), r.randfn(), r.randfn()).normalized() if cells.is_empty() else (c0 + Vector3(r.randfn(), r.randfn(), r.randfn()) * 0.15).normalized()
			var n: Variant = SeaRoutes._near_water(tw, cost, d)
			var m: PackedInt32Array = sea.near(d)
			check((n == null and m.is_empty()) or (n != null and m.size() == 3 and n == Vector3i(m[0], m[1], m[2])), "the same cell of water")
			if n != null and not cells.has(n):
				c0 = d if cells.is_empty() else c0
				cells.append(n)
				if cells.size() == 5:
					break
		if cells.size() < 5:
			continue
		var want := {cells[1]: 1, cells[2]: 2, cells[3]: 3, cells[4]: 4}
		var x := SeaRoutes._spread(tw, cost, cells[0], want, [false])
		var y := SeaRoutes._spread_native(sea, cells[0], want, [false])
		check(x == y and x.keys() == y.keys(), "%s: the same ways by sea (%d)" % [rec["id"], x.size()])
		routes += x.size()
	check(roads > 0, "roads to compare")
	check(routes > 0, "sea routes to compare")


func test_hull_grid() -> void:
	if NATIVE.make(&"AtrWays") == null:
		return
	var m := TorusMesh.new()
	m.inner_radius = 4.0
	m.outer_radius = 9.0
	var bm := BoxMesh.new()
	bm.size = Vector3(5, 7, 22)
	var tris := [[m.get_faces(), Transform3D(Basis(Vector3(1, 2, 3).normalized(), 0.7), Vector3(3, 1, -2))], [bm.get_faces(), Transform3D.IDENTITY]]
	CosmosHullGrid.native = false
	var a := CosmosHullGrid.make(tris, [])
	CosmosHullGrid.native = true
	var b := CosmosHullGrid.make(tris, [])
	a.erase("ms")
	b.erase("ms")
	check(a == b and int(a["solid"]) > 100, "the same grid (%d cells solid)" % int(a["solid"]))


func _build(nat: bool, emp: String, hot: bool) -> Array:
	var b := Builder.new()
	if not nat:
		b.nat = null
	b.emp = emp
	b.hot = hot
	b.rng.seed = 11
	b.block(Vector2(-6, -8), Vector2(7, 9), 2, 0.0, 3)
	b.block(Vector2(7.5, -8), Vector2(16, 5), 3, 0.0, 1, true, true)
	for i in 3:
		b.column(Vector3(i * 2.0, 0, 14), 4.0, 0.3, i == 1)
	b.box(Vector3(1, 2, 3), Vector3(-1, -2, 5), CosmosTown.LAWN, true, 5)
	b.lathe(Vector3(3, 9, 1), [Vector2(1, 0), Vector2(0.4, 0.1), Vector2(0.9, 2)], 9, CosmosTown.JAR)
	var v0 := b.verts.size() / 2
	b._repaint(v0, 3.3, 5, true)
	var solids := b.solids.map(func(o: Variant) -> Variant:   # (a stair's: an object - what it holds)
		if not o is Object:
			return o
		return (o as Object).get_property_list().filter(func(q: Dictionary) -> bool: return q["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE).map(func(q: Dictionary) -> Variant: return (o as Object).get(q["name"])))
	return [b.verts, b.norms, b.cols, b.idx, solids, b.rng.state]


func test_town_builder() -> void:
	if NATIVE.make(&"AtrTown") == null:
		return
	for e in [["minoa", false], ["athens", false], ["ionia", false], ["cyclades", true]]:
		var a := _build(false, e[0], e[1])
		var b := _build(true, e[0], e[1])
		var odd := ""
		for k in maxi(a[4].size(), b[4].size()):
			var x: Variant = a[4][k] if k < a[4].size() else null
			var y: Variant = b[4][k] if k < b[4].size() else null
			if odd == "" and x != y:
				odd = " - solid %d of %d / %d: %s, %s" % [k, a[4].size(), b[4].size(), x, y]
		for k in a.size():
			check(a[k] == b[k], "%s: the same %s" % [e[0], ["points", "normals", "colours", "indices", "solids" + odd, "dice"][k]])
		check((a[0] as PackedVector3Array).size() > 1000, "faces to compare")


func test_pictures() -> void:
	if NATIVE.make(&"AtrPictures") == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var n := 900
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var cu := PackedFloat32Array()
	var ix := PackedInt32Array()
	for t in n:
		var at := Vector3(rng.randf_range(-3, 3), rng.randf_range(0, 8), rng.randf_range(-3, 3))
		var kind := [0.0, 1.0, 3.2][t % 3] as float
		for k in 3:
			ix.append(v.size())
			v.append(at + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * (0.6 if t % 2 else 0.05))
			nr.append(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized())
			c.append(Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
			uv.append(Vector2(rng.randf(), rng.randf()))
			uv2.append(Vector2(kind, -rng.randf()))
			for q in 4:
				cu.append(rng.randf())
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nr
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_CUSTOM0] = cu
	arr[Mesh.ARRAY_INDEX] = ix
	var got: Array = []
	for nat in [false, true]:
		FloraLods.fast_pics = nat
		var sp := {"far": arr}
		got.append(FloraLods._stand_row(sp, 2, [false]) + [sp["imp"]])
	FloraLods.fast_pics = true
	check(got[0][0] == got[1][0], "the same colours")
	check(got[0][1] == got[1][1], "the same normals")
	check(got[0][2] == got[1][2], "the same size")
	check((got[0][0] as PackedByteArray).count(255) > 500, "something drawn")
