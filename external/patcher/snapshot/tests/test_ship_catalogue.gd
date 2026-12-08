extends TestCase
## One catalogue of ships for everyone (2026-12-08): no "player" design - the Atrapos is a Minoan design like any
## other (MinoanShip's hull, the old starter's numbers, the cheapest Minoan ship); an empire's dearer designs need your
## standing with it (Shipyard.required_standing / can_fly); an older save's "player" ship loads as the Atrapos.


func _data() -> Node:
	return load("res://scripts/sim/player_data.gd").new()


func _with_rep(e: String, v: float, f: Callable) -> void:
	var was: float = float(Galaxy.reputation.get(e, 0.0))
	Galaxy.reputation[e] = v
	f.call()
	Galaxy.reputation[e] = was


func test_the_atrapos_is_a_minoan_design() -> void:
	var id := Shipyard.STARTER
	check_eq(id, "traced_minoa_atrapos", "the Atrapos's id")
	check(id in ShipDesigns.ids(), "in the catalogue")
	check_eq(ShipDesigns.owner_of(id), "minoa", "the Minoans'")
	check_eq(str(EnemyTypes.get_type(id)["name"]), "Atrapos", "its name")
	check(bool(ShipDesigns.hull_of(id)["minoan"]), "built as MinoanShip's hull")
	var st := Shipyard.stats(id)
	check(st["hull"] == 100.0 and st["shields"] == 100.0 and st["speed"] == 420.0 and st["cargo"] == 16, "the old starter's numbers (%s)" % st)
	check_eq([st["hardpoints"], st["internal"], st["utility"]], [3, 3, 2], "its slots")
	check_eq(Hardpoints.layout(id), [1, 0, 0], "its hardpoints: one S, two XS")
	check(absi(int(st["price"]) - 13800) <= 400, "about 13,800 dr (%d)" % st["price"])
	for other in ShipDesigns.ids():
		if other != id and ShipDesigns.owner_of(other) == "minoa":
			check(int(Shipyard.stats(other)["price"]) > int(st["price"]), "the cheapest Minoan ship (%s)" % other)
	check(id in Shipyard.for_sale("minoa"), "sold at Minoan yards")
	check(not "player" in Shipyard.for_sale("minoa"), "no \"player\" design")
	check_eq(Shipyard.class_fuel(id), Shipyard.STARTER_FUEL, "its tank")
	check_eq(Shipyard.class_jump(id), Shipyard.STARTER_JUMP, "its hyperdrive's reach")
	var hit := false
	for i in 200:
		if ShipDesigns.pick("minoa", ["fighter"]) == id:
			hit = true
			break
	check(hit, "Minoan pilots fly it too")


func test_no_player_design_left() -> void:
	check(not Hardpoints.LAYOUT.has("player"), "no \"player\" hardpoints")
	check_eq(_data().ship_class, Shipyard.STARTER, "a new PlayerData flies the Atrapos")
	check_eq(Shipyard.design_id(""), Shipyard.STARTER, "no ship yet: the Atrapos's numbers")


func test_old_save_player_ship() -> void:
	var pd := _data()
	var save: Dictionary = pd.get_save_data()
	save["ship_class"] = "player"
	save.erase("ship_value")
	pd.load_save_data(save)
	check_eq(pd.ship_class, Shipyard.STARTER, "an older save's \"player\" loads as the Atrapos")
	check_eq(int(pd.ship_value), pd.START_SHIP_VALUE, "at the trade-in value it was given at")
	save["ship_class"] = ""
	pd.load_save_data(save)
	check_eq(pd.ship_class, "", "no ship stays no ship")
	save["ship_class"] = "traced_athens_dromeus"
	pd.load_save_data(save)
	check_eq(pd.ship_class, "traced_athens_dromeus", "a design stays itself")
	check_eq(str(SaveGame.summarize({"player": {"ship_class": "player"}})["ship"]), "Atrapos", "the slot list names it")
	pd.free()


func test_required_standing_by_grade() -> void:
	check_eq(Shipyard.required_standing(Shipyard.STARTER), [], "the Atrapos: nothing")
	check_eq(Shipyard.required_standing("traced_ember"), [], "the independents': nothing")
	check_eq(Shipyard.required_standing("cap_athens_cruiser"), ["athens", "Allied", 70.0], "a capital: Allied")
	var seen := {}
	for id in ShipDesigns.ids():
		var need := Shipyard.required_standing(id)
		var o := ShipDesigns.owner_of(id)
		if o == "independent":
			check(need.is_empty(), "%s: independent, nothing" % id)
			continue
		if EnemyTypes.get_type(id).get("capital", false):
			continue
		var g := Shipyard.grade(id)
		var want := "" if g < 0.3 else ("Cordial" if g < 0.6 else ("Friendly" if g < 0.85 else "Allied"))
		check_eq(need[1] if not need.is_empty() else "", want, "%s (grade %.2f)" % [id, g])
		if not need.is_empty():
			check_eq(need[0], o, "%s: its own empire's standing" % id)
		seen[want] = true
	check(seen.size() == 4, "every tier is used (%s)" % [seen.keys()])


func test_can_fly_follows_reputation() -> void:
	var id := "cap_athens_cruiser"
	_with_rep("athens", 0.0, func():
		check(not Shipyard.can_fly(id), "Neutral: no Athenian cruiser")
		check_eq(Shipyard.standing_text(id), "Allied with the Athenian League", "what it needs, in words"))
	_with_rep("athens", 70.0, func(): check(Shipyard.can_fly(id), "Allied: yours to buy"))
	check(Shipyard.can_fly("traced_ember"), "the independents' always")
	check(Shipyard.can_fly(Shipyard.STARTER), "the Atrapos always")


func test_foreign_designs_with_friends() -> void:
	_with_rep("athens", 0.0, func():
		check(Shipyard.abroad("sparta").filter(func(i): return ShipDesigns.owner_of(i) == "athens").is_empty(), "Neutral: no Athenian ships at Sparta"))
	_with_rep("athens", 45.0, func():
		var a := Shipyard.abroad("sparta").filter(func(i): return ShipDesigns.owner_of(i) == "athens")
		check(not a.is_empty(), "Friendly: Athenian ships at Sparta's yards (%d)" % a.size())
		check(a.all(func(i): return Shipyard.can_fly(i)), "only those your standing reaches")
		check(not "cap_athens_cruiser" in a, "not their capitals (Allied)"))
	check(Shipyard.abroad("sparta").all(func(i): return ShipDesigns.owner_of(i) != "pirates"), "never the Sea Peoples' abroad")
