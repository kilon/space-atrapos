extends TestCase
## Fishing (cosmos_fishing.gd, Fish - scripts/sim/fish.gd, FishLook): the species are real Greek ones with valid
## data and a look each; every kind of water has something that bites; sharks only from deep water, squid best at
## night under a lamp; a cast lands on water, never on land; a bite and the fight put the catch in the inventory and
## the log; the line breaks if held too taut; the log is saved and an older save loads without it.

const FISHING := "res://scripts/world/life/cosmos_fishing.gd"
const FISH := "res://scripts/sim/fish.gd"
const LOOK := "res://scripts/world/looks/fish_look.gd"

var _old_data: Node = null
var _old_system := ""


func setup() -> void:
	_old_data = CosmosGame.data
	_old_system = Galaxy.current_system
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)


func teardown() -> void:
	CosmosGame.data = _old_data
	Galaxy.current_system = _old_system


func _data() -> Node:
	var d: Node = load("res://scripts/sim/player_data.gd").new()
	tree.root.add_child(d)
	return d


func _script(src: String) -> GDScript:
	var g := GDScript.new()
	g.source_code = src
	g.reload()
	return g


## A stand-in world: a node with a shape and a radius at the origin, and a Cosmos with no towns.
func _world(sh: PlanetShape) -> Array:
	var pl: Node3D = _script("extends Node3D\nvar shape\nvar radius := 3000.0\n").new()
	pl.shape = sh
	pl.radius = sh.radius
	tree.root.add_child(pl)
	var c: Node = _script("extends Node\nvar _towns := {}\nvar walker = null\nvar star = null\nvar hud = null\n").new()
	tree.root.add_child(c)
	var f: Node = load(FISHING).of(c)
	return [pl, c, f]


func _amnissos() -> PlanetShape:
	for r in Cosmos.planet_records(Galaxy.HOME):
		if str(r.get("name", "")) == "Amnissos":
			var sh := PlanetShape.of(r, false)   # (its ground and water - without its towns: not what's tested)
			sh.water = PlanetWater.make(sh)
			return sh
	return null


func test_species_data() -> void:
	var F: GDScript = load(FISH)
	var L: GDScript = load(LOOK)
	var S: Dictionary = F.SPECIES
	check(S.size() >= 40, "a variety: %d species" % S.size())
	var kinds := {}
	for sp in S:
		var s: Dictionary = S[sp]
		kinds[s["kind"]] = int(kinds.get(s["kind"], 0)) + 1
		var ok := str(s["name"]) != "" and str(s["en"]) != "" and str(s["sci"]).contains(" ") and str(s["desc"]).length() > 40
		ok = ok and int(s["rarity"]) >= 1 and int(s["rarity"]) <= 5 and float(s["price"]) > 0.0
		ok = ok and float(s["len"][0]) > 0.0 and float(s["len"][1]) > float(s["len"][0]) and float(s["kg"][0]) > 0.0 and float(s["kg"][1]) > float(s["kg"][0])
		ok = ok and not (s["waters"] as Array).is_empty() and (s["waters"] as Array).all(func(w): return F.WATERS.has(w))
		ok = ok and not (s["climate"] as Array).is_empty() and (s["climate"] as Array).all(func(c): return c in ["cold", "temperate", "warm"])
		ok = ok and str(s["time"]) in ["any", "day", "night", "dusk"] and str(s["spot"]) in ["any", "bottom", "rock", "open", "deep"]
		check(ok, "%s: its data whole and sound" % sp)
		check(L.LOOKS.has(sp), "%s: a look" % sp)
		check(F.value_of(sp) >= 3, "%s: worth something (%d dr)" % [sp, F.value_of(sp)])
	check(int(kinds.get("shark", 0)) >= 8 and int(kinds.get("eel", 0)) >= 4 and int(kinds.get("cephalopod", 0)) >= 5 and int(kinds.get("crustacean", 0)) >= 5,
		"sharks, eels and morays, octopuses and squid, crabs and lobsters (%s)" % kinds)
	for need in ["karcharias", "smerna", "mougri", "chtapodi", "kalamari", "thrapsalo", "sepia", "kavouras", "galazios_kavouras", "tonnos", "xifias", "pestrofa"]:
		check(S.has(need), "%s is among them" % need)
	var white: Dictionary = S["karcharias"]
	check(int(white["rarity"]) == 5 and float(white["kg"][1]) == S.values().map(func(s): return float(s["kg"][1])).max(), "the great white: the rarest grade, the heaviest of all")
	# Their models: one surface each, at their size.
	for sp in ["tsipoura", "karcharias", "smerna", "chtapodi", "kalamari", "kavouras", "astakos", "glossa", "rina"]:
		var d: Dictionary = L.build(3, {"species": sp, "length": 0.5})
		var vs: PackedVector3Array = d["arrays"][Mesh.ARRAY_VERTEX]
		var box := AABB(vs[0], Vector3.ZERO)
		for v in vs:
			box = box.expand(v)
		check(int(d["made"]["tris"]) > 300 and box.get_longest_axis_size() > 0.35 and box.get_longest_axis_size() < 1.6, "%s: its model (%d triangles, %.2f m)" % [sp, int(d["made"]["tris"]), box.get_longest_axis_size()])
	# Items: a catch and the rod.
	check(Items.exists("fish:tsipoura") and Items.display_name("fish:tsipoura") == "Tsipoura" and str(Items.info("fish:tsipoura")["kind"]) == "cargo", "a catch is an item (sold as cargo)")
	check(Items.exists(F.ROD) and Items.display_name(F.ROD) == "Fishing Rod", "the rod is an item")


func test_each_water_has_fish() -> void:
	var F: GDScript = load(FISH)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for kind in F.WATERS:
		for cl in ["cold", "temperate", "warm"]:
			var w := {"kind": kind, "depth": 3.0, "shore": 4.0, "climate": cl, "night": false, "dusk": false}
			var got := {}
			for i in 60:
				var sp: String = F.pick(w, rng)
				if sp != "":
					got[sp] = true
			check(not got.is_empty(), "%s in a %s climate: something bites (%s)" % [kind, cl, ", ".join(got.keys())])
	var shallow := {"kind": "sea", "depth": 3.0, "shore": 5.0, "climate": "temperate"}
	var deep := {"kind": "sea", "depth": 14.0, "shore": 20.0, "climate": "temperate"}
	check(F.weight_in("karcharias", shallow) == 0.0 and F.weight_in("karcharias", deep) > 0.0, "the great white only from deep water")
	check(F.weight_in("karcharias", deep) < F.weight_in("galeos", deep), "and rarer than a smooth-hound")
	check(F.weight_in("pestrofa", shallow) == 0.0 and F.weight_in("pestrofa", {"kind": "river", "depth": 1.0, "climate": "cold"}) > 0.0, "a trout in a cold river, not the sea")
	var night := {"kind": "sea", "depth": 5.0, "shore": 4.0, "climate": "warm", "night": true, "lamp": true}
	var day := {"kind": "sea", "depth": 5.0, "shore": 4.0, "climate": "warm", "night": false}
	check(F.weight_in("kalamari", night) > 4.0 * F.weight_in("kalamari", day), "squid at night under a lamp")
	check(F.weight_in("smerna", {"kind": "sea", "depth": 4.0, "shore": 4.0, "climate": "warm"}) > F.weight_in("smerna", {"kind": "sea", "depth": 4.0, "shore": 30.0, "climate": "warm"}), "morays by the rocky shore")
	# Sizes within their ranges, the fight harder for the big ones.
	for i in 40:
		var sz: Array = F.roll_size("karcharias", rng)
		check(float(sz[0]) >= 3.0 and float(sz[0]) <= 5.5 and float(sz[1]) >= 400.0 and float(sz[1]) <= 1500.0, "a great white's size %s" % [sz])
	var small: Dictionary = F.fight_of("gavros", 0.02)
	var big: Dictionary = F.fight_of("karcharias", 900.0)
	check(float(big["time"]) > 3.0 * float(small["time"]) and float(big["zone"]) < float(small["zone"]) and float(big["snap"]) < float(small["snap"]), "a great white fights longer, its band narrower, the line breaks sooner")


func test_cast_lands_on_water_not_land() -> void:
	var sh := _amnissos()
	if not check(sh != null and sh.sea == 1, "a sea world (Amnissos)"):
		return
	var W := _world(sh)
	var pl: Node3D = W[0]
	var f: Node = W[2]
	# (a shore: along a line from the sea till the land)
	var R := sh.radius
	var sea_d := Vector3.ZERO
	var land_d := Vector3.ZERO
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for tries in 400:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		if sh.height(d) > -3.0:
			continue
		var way := d.cross(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))).normalized()
		var prev := d
		for k in 400:
			var q := (d * R + way * k * 2.0).normalized()
			var h := sh.height(q)
			if h > 1.0 and sh.water_level(q) < h - 0.5:
				land_d = q
				sea_d = (d * R + way * (k * 2.0 - 12.0)).normalized()
				break
			prev = q
		if land_d != Vector3.ZERO and sh.height(sea_d) < -1.0:
			break
		land_d = Vector3.ZERO
	if not check(land_d != Vector3.ZERO, "a shore found"):
		return
	var inland: Vector3 = (land_d * R + (land_d * R - sea_d * R).normalized() * 12.0).normalized()
	# water_at: in the sea - water; in the ground - land; over it - nothing.
	var ws: Dictionary = f.water_at(pl, sea_d * (R - 0.4))
	check(str(ws.get("hit", "")) == "water" and str(ws["kind"]) == "sea" and absf(float(ws["level"])) < 0.01 and float(ws["depth"]) > 0.5, "under the sea's surface: the sea (%s)" % [ws])
	check(str(f.water_at(pl, land_d * (R + sh.height(land_d) - 0.3)).get("hit", "")) == "land", "in the ground: land")
	check(f.water_at(pl, sea_d * (R + 5.0)).is_empty(), "over the water: open air")
	# A cast from the shore: aimed out to sea it lands on the water; aimed inland it doesn't.
	var stand := pl.to_global(land_d * (R + sh.height(land_d)))
	var eye := stand + land_d * 1.7
	var to_sea := (pl.to_global(sea_d * R) - eye).normalized()
	var a: Dictionary = f.aim_ray(pl, eye, to_sea, stand)
	check(not a.is_empty() and str(a["water"]["kind"]) == "sea", "aimed at the sea: it lands on the water")
	if not a.is_empty():
		var at: Vector3 = a["at"]
		check(absf(at.length() - R) < 0.05, "on its surface (%.2f m off)" % (at.length() - R))
	var to_land := (pl.to_global(inland * (R + sh.height(inland))) - eye).normalized()
	check(f.aim_ray(pl, eye, to_land, stand).is_empty(), "aimed inland: no cast")
	var c: Node = W[1]
	pl.queue_free()
	c.queue_free()


func test_bite_and_catch() -> void:
	var F: GDScript = load(FISH)
	var pd := _data()
	CosmosGame.data = pd
	var c: Node = _script("extends Node\nvar _towns := {}\nvar walker = null\nvar star = null\nvar hud = null\n").new()
	tree.root.add_child(c)
	var f: Node = load(FISHING).of(c)
	check(c.get_node_or_null("Fishing") == f and load(FISHING).of(c) == f, "the fishing: the world's child Fishing, made when missing")
	check(f.prompt().is_empty(), "no walker, no rod: nothing to cast")
	# A bite: struck, it's hooked; the fight - the tension kept in its band - lands it.
	f.water = {"kind": "sea", "depth": 4.0, "shore": 5.0, "climate": "temperate", "night": false, "dusk": false}
	f.state = "bite"
	f.species = "sargos"
	f.strike()
	check_eq(f.state, "fight", "struck in the bite: hooked")
	var steps := 0
	while f.state == "fight" and steps < 4000:
		f._fight_step(0.05, f.tension < f.BAND_MID)
		steps += 1
	check_eq(f.state, "reveal", "the fight won: the catch shown (%d steps)" % steps)
	check_eq(pd.count("fish:sargos"), 1, "the catch in the inventory")
	var rec: Dictionary = F.record_of(pd)
	check(rec["log"].has("sargos") and int(rec["log"]["sargos"]["n"]) == 1 and float(rec["log"]["sargos"]["kg"]) > 0.0 and int(rec["xp"]) > 0, "and in the log (%s)" % [rec])
	var cat: Dictionary = F.encyclopedia(tree)
	check((cat["entries"] as Array).any(func(e): return str(e["title"]) == "Sargos"), "the encyclopedia's fishing log lists it")
	f.use("fish:keep")
	check_eq(f.state, "", "kept: the window gone")
	# Held too taut on a great white: the line breaks, nothing caught.
	f.state = "bite"
	f.species = "karcharias"
	f.strike()
	steps = 0
	while f.state == "fight" and steps < 4000:
		f._fight_step(0.05, true)
		steps += 1
	check(f.state == "" and pd.count("fish:karcharias") == 0, "the line held taut on a great white: it breaks")
	# A market trader: a rod for sale, the catch bought.
	pd.credits = 500
	var said: Array = []
	var ch: Array = F.trader_choices(c, func(w): said.append(w))
	check(ch.size() == 2, "the trader: a rod and the catch (%d choices)" % ch.size())
	for x in ch:
		(x[1] as Callable).call()
	check(pd.count(F.ROD) == 1 and pd.count("fish:sargos") == 0 and pd.credits == 500 - F.ROD_PRICE + F.value_of("sargos"), "bought the rod, sold the catch")
	c.free()
	pd.free()


func test_save_and_load() -> void:
	var F: GDScript = load(FISH)
	var pd := _data()
	F.note_catch(pd, "tonnos", 2.1, 180.0)
	F.note_catch(pd, "tonnos", 1.4, 60.0)
	pd.add_item("fish:tonnos", 2)
	var d: Dictionary = JSON.parse_string(JSON.stringify(pd.get_save_data()))
	var pd2 := _data()
	pd2.load_save_data(d)
	var rec: Dictionary = F.record_of(pd2)
	check(int(rec["log"]["tonnos"]["n"]) == 2 and is_equal_approx(float(rec["log"]["tonnos"]["kg"]), 180.0) and int(rec["xp"]) == int(F.record_of(pd)["xp"]), "the log saved and loaded (%s)" % [rec])
	check_eq(pd2.count("fish:tonnos"), 2, "the catch too")
	d.erase("fishing")
	var pd3 := _data()
	pd3.load_save_data(d)
	check(F.record_of(pd3)["log"].is_empty() and int(F.record_of(pd3)["xp"]) == 0, "an older save: nothing caught yet")
	pd.free()
	pd2.free()
	pd3.free()
