extends TestCase
## The loot as things (loot_items_look.gd): every shape builds as valid ECurve objects of quads, meshes, and is the size
## of a thing you'd pick up; every item the dead can drop has a shape and two colours - no pouch.

const L := preload("res://scripts/world/looks/loot_items_look.gd")
const ECB := preload("res://scripts/world/ecurve/ec_build.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")


func test_every_shape_builds() -> void:
	for sh: String in L.SHAPES:
		var r: Dictionary = ECB.run(L, 1, {"shape": sh}, {})
		check(not r.has("error"), "%s builds (%s)" % [sh, r.get("error", "")])
		if r.has("error"):
			continue
		var objs := 0
		for Ly: Dictionary in ECM.flatten(r["model"]):
			for o: Dictionary in Ly["objects"]:
				objs += 1
				var e: String = ECO.validate(o)
				check(e == "", "%s: %s valid (%s)" % [sh, str(o.get("id", "?")), e])
		check(objs >= 1, "%s: its objects (%d)" % [sh, objs])
		var m: ArrayMesh = r["body"]
		check(m != null and m.get_surface_count() >= 1, "%s: meshed" % sh)
		if m:
			var s := m.get_aabb().size
			print("  %-9s %2d objects  %s" % [sh, objs, str(s.snappedf(0.01))])
			check(s.x > 0.04 and s.x < 0.6 and s.z > 0.04 and s.z < 0.6 and s.y > 0.005 and s.y < 0.4, "%s: the size of a thing picked up (%s)" % [sh, str(s)])
			check(m.get_aabb().position.y > -0.03, "%s: lying on the ground, not under it (%.3f)" % [sh, m.get_aabb().position.y])


func test_every_drop_has_a_shape_and_colours() -> void:
	var ids: Array = ["credits", "game_meat", "raw_hide", "beast_bone", "cyber_matter", "xeno_spores", "titan_bones", "void_crystals",
		"rifle_charges", "scrap_electronics", "targeting_scopes", "capacitors", "iron_ore", "copper_ore", "titanium_ore", "tin_ore",
		"relic_shards", "linear_tablets", "amber", "chimera_embers", "bronze_shields", "papyrus", "star_maps", "incense", "statuettes",
		"wine", "olive_oil", "figs", "honey", "frag:rubble", "scrap"]
	ids.append_array(TradeGoods.GOODS.keys())
	var seen := {}
	for id in ids:
		var sh := L.shape_of(str(id))
		check(L.SHAPES.has(sh), "%s -> a shape (%s)" % [id, sh])
		seen[sh] = true
		var c: Array = L.colours_of(str(id))
		check(c.size() == 2 and c[0] is Color and c[1] is Color, "%s: two colours" % id)
	check(seen.size() >= 25, "the loot in many shapes (%d)" % seen.size())
	check_eq(L.shape_of("credits"), "coins", "drachmas are coins")
	check_eq(L.shape_of("game_meat"), "meat", "meat is meat")
