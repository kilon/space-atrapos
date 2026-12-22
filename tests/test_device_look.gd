extends TestCase
## The devices (device_look.gd): every shape builds as valid ECurve objects and meshes, a thing's size, in a light
## budget; every ship weapon, system and module, tool, mod, core and spell has its model - no icon left to a square.

const L := preload("res://scripts/world/looks/device_look.gd")
const ECB := preload("res://scripts/world/ecurve/ec_build.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const LANES := 4


func _lane(k: int) -> void:
	for i in range(k, L.SHAPES.size(), LANES):
		var sh: String = L.SHAPES[i]
		var r: Dictionary = ECB.run(L, 1, {"shape": sh}, {})
		check(not r.has("error"), "%s builds (%s)" % [sh, r.get("error", "")])
		if r.has("error"):
			continue
		for ly: Dictionary in ECM.flatten(r["model"]):
			for o: Dictionary in ly["objects"]:
				var e: String = ECO.validate(o)
				check(e == "", "%s: %s valid (%s)" % [sh, str(o.get("id", "?")), e])
		var m: ArrayMesh = r["body"]
		check(m != null and m.get_surface_count() >= 1, "%s: meshed" % sh)
		if m == null:
			continue
		var s := m.get_aabb().size
		var n := 0
		for u in m.get_surface_count():
			n += m.surface_get_array_len(u)
		print("  %-11s %6d vertices  %s" % [sh, n, str(s.snappedf(0.01))])
		check(maxf(s.x, maxf(s.y, s.z)) > 0.1 and maxf(s.x, maxf(s.y, s.z)) < 0.5, "%s: a thing's size (%s)" % [sh, str(s)])


func test_shapes_a() -> void:
	_lane(0)


func test_shapes_b() -> void:
	_lane(1)


func test_shapes_c() -> void:
	_lane(2)


func test_shapes_d() -> void:
	_lane(3)


func test_everything_has_a_picture() -> void:
	var ir: GDScript = load("res://scripts/ui/item_render.gd")
	var ids: Array = Items.BASE_ITEMS.keys() + Items.EQUIPMENT.keys() + TradeGoods.GOODS.keys() + ["credits"]
	for k in Gear.FOOT.keys() + Shipyard.MODULES.keys():
		ids.append("gear:%s:0" % k)
	for k in Skills.SKILLS:
		ids.append(Skills.item_of(k))
	for id in ids:
		check(ir.key_of(str(id)) != "", "%s has a model its icon is taken of" % id)
	for id in L.OF:
		check(L.SHAPES.has(L.OF[id][0]), "%s: a shape there is (%s)" % [id, L.OF[id][0]])
