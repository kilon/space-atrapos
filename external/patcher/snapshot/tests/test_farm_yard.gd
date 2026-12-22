extends TestCase
## The farms' orchards and yards (farm_plants.gd groves, farm_yard.gd): four kinds of tree, each its levels lighter further off; straight
## rows; a yard's things whole, light, walked round, its door and steps left clear.

const FL := preload("res://scripts/world/looks/farmland_look.gd")
const FP := preload("res://scripts/world/looks/farm_plants.gd")


func test_orchard_trees() -> void:
	for kind: String in FP.DESIGN:
		var g: Array = FP.groves(kind)
		check_eq(g.size(), FP.TREES, "%s: its trees" % kind)
		for t: Dictionary in g:
			var top := 0.0
			for q: Vector3 in t["near"][Mesh.ARRAY_VERTEX]:
				top = maxf(top, q.y)
			check(top > 2.2 and top < 6.5, "%s: an orchard's height (%.1f m)" % [kind, top])
			var tris: Array = (t["lods"] as Array).map(func(l): return (l[0][Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3)
			check(tris[0] < 12000 and tris[-1] < 400, "%s: light: %s" % [kind, tris])
			for i in tris.size() - 1:
				check(tris[i + 1] < tris[i], "%s: each level lighter: %s" % [kind, tris])
	for dname: String in FP.DESIGN.values():
		check(not CosmosFlora.GREEK_TREES.has(dname), "%s: never wild" % dname)
	var seen := {}
	for s in 60:
		seen[FL.orchard({"seed": s * 7, "k": 0})] = true
	check_eq(seen.size(), 4, "every kind of orchard comes up")


func test_yards() -> void:
	for market: bool in [false, true]:
		for seed in 3:
			var b: Dictionary = FL.market("athens", seed, 0.6) if market else FL.farmhouse("minoa", seed, 0.6)
			var y: Dictionary = FL.flat_yard(b, seed, market)
			var a: Array = y["arrays"]
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			check((a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 < 34000, "a yard's triangles: %d" % ((a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3))
			var bad := 0
			for i in v.size():
				if not v[i].is_finite() or absf((a[Mesh.ARRAY_NORMAL][i] as Vector3).length() - 1.0) > 0.02:
					bad += 1
			check_eq(bad, 0, "every corner in its place, its normal whole")
			check_eq((y["trees"] as Array).size(), 1, "a tree to sit under")
			# (the way in: out of the door, over the terrace, down its steps)
			var dz: float = FL.door_z(b)
			var way := AABB(Vector3(6.2, 0.1, dz - 0.7), Vector3(3.6, 1.7, 1.4))
			for s: AABB in y["solids"]:
				check(not s.intersects(way), "the way to the door clear (%s)" % s)
				check(not s.intersects(AABB(Vector3(10.0, -1.0, -1.4), Vector3(3.0, 2.8, 2.8))), "the steps clear (%s)" % s)
