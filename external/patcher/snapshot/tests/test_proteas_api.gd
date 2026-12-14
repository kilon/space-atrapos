extends TestCase
## Proteas's Delphi-style game API (scripts/proteas/api/): every class answers its documented members, properties read and
## set (Player.Credits, Fuel), a planet made from its recipe answers its ground, the galaxy's systems and empires.

const A := "res://scripts/proteas/api/api.gd"


func test_every_class_documents_its_members() -> void:
	var rows: Array = load(A).members()
	check(rows.size() > 80, "the reference lists the members (%d)" % rows.size())
	for cls in ["player", "ship", "ships", "planet", "planets", "mission", "missions", "npc", "npcs", "galaxy", "system"]:
		var o: Object = load(A).make(cls)
		check(str(o).begins_with("T"), "%s prints as a T-class (%s)" % [cls, str(o)])
		var help: Array = (load(load(A).DIR + cls + ".gd") as GDScript).get_script_constant_map()["HELP"]
		for h in help:
			# each documented name (the first word, before "(" or " /") is a property or a method of the class
			for part in str(h[0]).split(" / "):
				var n := part.get_slice("(", 0).strip_edges()
				check(n in o or o.has_method(n), "%s.%s exists" % [cls, n])
	check(str(load(A).help()).contains("TPlanet:"), "help() groups by class")


func test_player_properties_read_and_set() -> void:
	var old: Node = CosmosGame.data
	var pd: Node = load("res://scripts/sim/player_data.gd").new()
	tree.root.add_child(pd)
	CosmosGame.data = pd
	var p: Object = load(A).make("player")
	p.Credits = 500
	check_eq(p.Credits, 500, "Credits set")
	p.Credits += 25
	check_eq(int(pd.credits), 525, "Credits += 25 reaches the player's data")
	p.Fuel = 0.5
	check(absf(p.Fuel - 0.5) < 0.01, "Fuel set to half (%s)" % p.Fuel)
	p.Fuel = 1.0
	check(absf(p.Fuel - 1.0) < 0.01, "Fuel full")
	var id: String = Items.ITEMS.keys()[0]
	var had: int = p.Count(id)
	var got: int = p.Give(id, 2)
	check_eq(p.Count(id), had + got, "Give adds to the hold")
	check(str(p).begins_with("TPlayer(525"), "prints its state (%s)" % str(p))
	CosmosGame.data = old
	pd.queue_free()


func test_planet_from_its_recipe() -> void:
	var pl: Object = load(A).make("planets").Make("terran", 0, 42)
	check(pl.Radius > 100.0, "a radius (%s)" % pl.Radius)
	check_eq(pl.Template, "terran", "its template")
	var h: float = pl.HeightAt(Vector3.UP)
	check_eq(pl.HeightAt(Vector3.UP), h, "the same ground every time (deterministic)")
	check(pl.SurfaceAt(Vector3.UP).distance_to(Vector3.UP * (pl.Radius + h)) < 0.001, "SurfaceAt: on the ground")
	check(absf(pl.Altitude(Vector3.UP * (pl.Radius + h + 10.0)) - 10.0) < 0.01, "Altitude: 10 m over it")
	var prof: PackedFloat32Array = pl.Profile(12)
	check_eq(prof.size(), 12, "a profile of 12 heights")
	check(float(pl.Highest(200)[1]) >= h, "the highest sample is at least as high as one point")
	var other: Object = load(A).make("planets").Make("terran", 0, 43)
	check(other.HeightAt(Vector3.UP) != h or other.HeightAt(Vector3.RIGHT) != pl.HeightAt(Vector3.RIGHT), "another seed: another ground")


func test_galaxy() -> void:
	Galaxy.new_game(false, true)
	var g: Object = load(A).make("galaxy")
	check(g.Systems.size() > 3, "the systems (%d)" % g.Systems.size())
	var s: Object = g.Systems[0]
	check(s.Name != "" and s.Owner != "", "a system's name and owner (%s)" % str(s))
	check(g.Find(s.Name) != null and g.Find(s.Name).Id == s.Id, "Find by name")
	check(not s.Neighbours.is_empty(), "its lanes lead somewhere")
	check("minoa" in g.Empires and g.EmpireName("minoa") != "", "the empires")


func test_from_the_console_and_code_insight() -> void:
	var R: GDScript = load("res://scripts/proteas/pt_run.gd")
	var a: Dictionary = await R.eval("Game.Planets.Make(\"terran\", 0, 7).Radius")
	check(a["ok"] and float(a["value"]) > 100.0, "the REPL reaches Game.Planets (%s)" % str(a))
	var b: Dictionary = await R.eval("Game.Universe")
	check(b["ok"] and str(b["value"]).begins_with("TGalaxy"), "Game.Universe (%s)" % str(b))
	check(str(load("res://scripts/proteas/pt_game.gd").help()).contains("Game.Player"), "Game.help() lists the objects")
	check(str(load("res://scripts/proteas/pt_game.gd").api()).contains("TShip:"), "Game.api() lists their members")
	var PC: GDScript = load("res://scripts/editor/proteas/pe_code.gd")
	check_eq(PC.api_class("Game.Player"), "player", "Game.Player is a TPlayer")
	check_eq(PC.api_class("Game.Player.Ship"), "ship", "Game.Player.Ship is a TShip")
	check_eq(PC.api_class("Game.Nope"), "", "not an object: none")
	var names: Array = PC.api_members("player").map(func(m): return m[0])
	check("Credits" in names and "Give" in names, "TPlayer's members offered (%s)" % str(names))
