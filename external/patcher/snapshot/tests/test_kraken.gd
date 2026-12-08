extends TestCase
## The giant squid and the wrecks it leaves (sea_kraken.gd, sea_wrecks.gd, KrakenLook, WreckLook): it rises under a
## ship sailing deep water, wraps her and drags her down - she's gone from the timetable till her replacement sails a
## game day later, her wreck on the floor with its loot, its chests and its sharks; shot enough it lets go and flees;
## what's taken from a wreck stays taken; its sharks come at a diver and bite; every sea world has its old wrecks.

const KRAKEN := "res://scripts/world/life/sea_kraken.gd"
const WRECKS := "res://scripts/world/life/sea_wrecks.gd"

var _old_data: Node = null
var _old_extra := {}
var _old_system := ""
var _sh: PlanetShape = null


func setup() -> void:
	_old_data = CosmosGame.data
	_old_extra = CosmosGame.extra
	CosmosGame.extra = {}
	_old_system = Galaxy.current_system
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)


func teardown() -> void:
	CosmosGame.data = _old_data
	CosmosGame.extra = _old_extra
	Galaxy.current_system = _old_system


func _script(src: String) -> GDScript:
	var g := GDScript.new()
	g.source_code = src
	g.reload()
	return g


func _amnissos() -> PlanetShape:
	if _sh:
		return _sh
	for r in Cosmos.planet_records(Galaxy.HOME):
		if str(r.get("name", "")) == "Amnissos":
			_sh = PlanetShape.of(r, false)
			return _sh
	return null


## A stand-in sea world, its Cosmos and Sea, a ship sailing deep water: [pl, cosmos, sea, kraken, ship].
func _scene() -> Array:
	var sh := _amnissos()
	var pl: Node3D = _script("extends Node3D\nvar shape\nvar radius := 3000.0\nvar rec := {\"id\": \"amnissos_test\", \"seed\": 5}\n").new()
	pl.shape = sh
	pl.radius = sh.radius
	tree.root.add_child(pl)
	var c: Node = _script("extends Node\nvar walker = null\nvar star = null\nvar hud = null\nvar world: Node3D = null\nvar planets: Array = []\nvar f: Node3D = null\nfunc focus() -> Node3D:\n\treturn f\n").new()
	tree.root.add_child(c)
	c.world = Node3D.new()
	c.add_child(c.world)
	c.planets = [pl]
	var sea: Node = _script("extends Node\nvar cosmos\nvar ships := {}\nfunc world(_pl) -> Dictionary:\n\treturn {\"ready\": true, \"ships\": ships}\n").new()
	sea.cosmos = c
	c.add_child(sea)
	var k: Node = load(KRAKEN).new()
	k.name = "Kraken"
	sea.add_child(k)
	# (a merchantman out at sea: over the deepest water found)
	var best := Vector3.UP
	var deep := -INF
	var r := RandomNumberGenerator.new()
	r.seed = 11
	for i in 400:
		var d := Vector3(r.randfn(), r.randfn(), r.randfn()).normalized()
		var dp := sh.water_level(d) - sh.height(d)
		if dp > deep:
			deep = dp
			best = d
	var ship: Node3D = _script("extends Node3D\nvar planet\nvar ln := {\"id\": \"r0_merchant\", \"kind\": \"merchant\", \"empire\": \"minoa\", \"name\": \"Thetis\"}\n" +
		"var st := {\"moored\": false, \"leg\": 3}\nvar deck := {\"len\": 26.0, \"beam\": 7.6, \"draft\": 1.9}\nvar posed: Transform3D\nfunc pose(_t, _d) -> void:\n\ttransform = posed\n").new()
	ship.planet = pl
	pl.add_child(ship)
	ship.posed = Transform3D(Basis.looking_at(best.cross(Vector3.UP).normalized(), best), best * (sh.radius + sh.water_level(best)))
	ship.transform = ship.posed
	sea.ships["r0_merchant"] = ship
	c.f = ship
	return [pl, c, sea, k, ship, deep]


func _free(sc: Array) -> void:
	(sc[1] as Node).free()
	(sc[0] as Node).free()


## Runs it `secs` of its own time (its phases at `pace`) in steps of 0.1 s.
func _run(k: Node, secs: float) -> void:
	for i in int(secs / 0.1):
		k._process(0.1)
		if k.att.is_empty():
			return


func test_attack_sinks_and_the_ship_is_replaced() -> void:
	load(KRAKEN).look_now()
	var sc := _scene()
	var k: Node = sc[3]
	var ship: Node3D = sc[4]
	check(float(sc[5]) >= k.DEEP, "the test's ship over deep water (%.0f m)" % float(sc[5]))
	check(k.candidate(ship, ship.global_position), "a ship sailing deep water near you: it can rise under her")
	k.pace = 4.0
	k.start(ship, 1)
	check(not k.att.is_empty() and k.att["phase"] == "tremor" and ship.has_meta("kraken"), "it rises: first the sea trembles, the ship held")
	_run(k, 4.0)
	check(k.att.get("phase") in ["rise", "wrap"] and k.att["node"] != null, "then it's up beside her (%s)" % k.att.get("phase"))
	var arms: Array = k.att["arms"]
	check(arms.size() == 10, "eight arms and two tentacles (%d)" % arms.size())
	_run(k, 4.0)
	check(k.att.get("phase") in ["wrap", "sinking"], "its arms round her (%s)" % k.att.get("phase"))
	var up: Vector3 = ship.posed.basis.y
	check(ship.transform.basis.y.angle_to(up) > 0.1, "she heels over to it (%.2f rad)" % ship.transform.basis.y.angle_to(up))
	_run(k, 30.0)
	check(k.att.is_empty(), "it's over")
	var key: String = load(KRAKEN).key_of(sc[0])
	var S: Dictionary = CosmosGame.extra.get("sea_sunk", {})
	check(S.has(key + "|r0_merchant"), "she's on the sunk list (saved: CosmosGame.extra)")
	check(load(KRAKEN).sunk(key, "r0_merchant", Galaxy.time + 10.0), "missing from the timetable now")
	check(not load(KRAKEN).sunk(key, "r0_merchant", Galaxy.time + load(KRAKEN).REPLACE_S + 5.0), "her replacement sails a game day later")
	var W: Array = CosmosGame.extra.get("sea_wrecks", [])
	check(W.size() == 1 and str(W[0]["kind"]) == "merchant" and str(W[0]["world"]) == key, "her wreck on the bottom, saved (%d)" % W.size())
	var wk: Node = k.wrecks()
	check(wk.of_world(key).size() == 1, "the world's wrecks: hers")
	check(load(WRECKS).known(str(W[0]["id"])), "known at once: on the compass")
	_free(sc)


func test_shot_it_lets_go() -> void:
	load(KRAKEN).look_now()
	var sc := _scene()
	var k: Node = sc[3]
	var ship: Node3D = sc[4]
	k.pace = 4.0
	k.start(ship, 1)
	_run(k, 4.0)
	var foes := tree.get_nodes_in_group("bolt_foe").filter(func(x): return k.att["foes"].has(x))
	check(foes.size() == 3, "what you can hit: its head and its arms (group bolt_foe: your bolts, your blade)")
	for i in 6:
		(foes[0] as Object).call("hurt", 200.0, Vector3.ZERO)
	check(k.att.get("phase") == "flee", "shot enough, it lets go (%s)" % k.att.get("phase"))
	_run(k, 10.0)
	check(k.att.is_empty() and not ship.has_meta("kraken"), "it's gone, she's free")
	var key: String = load(KRAKEN).key_of(sc[0])
	check(not load(KRAKEN).sunk(key, "r0_merchant", Galaxy.time), "and she sails on")
	check(ship.transform.basis.y.angle_to(ship.posed.basis.y) < 0.02, "upright again")
	_free(sc)


func test_wreck_loot_chests_and_sharks() -> void:
	var sc := _scene()
	var k: Node = sc[3]
	var pl: Node3D = sc[0]
	var d: Node = load("res://scripts/sim/player_data.gd").new()
	tree.root.add_child(d)
	CosmosGame.data = d
	var wk: Node = k.wrecks()
	wk.cosmos = sc[1]
	var ship: Node3D = sc[4]
	var n := pl.to_local(ship.global_position).normalized()
	var fw := -ship.transform.basis.z
	wk.add({"world": load(KRAKEN).key_of(pl), "d": [n.x, n.y, n.z], "fwd": [fw.x, fw.y, fw.z], "kind": "merchant", "empire": "minoa", "name": "Thetis",
		"t": Galaxy.time, "rich": true, "seed": 42})
	var rec: Dictionary = (CosmosGame.extra["sea_wrecks"] as Array)[0]
	var id := str(rec["id"])
	wk._start(rec, pl)
	var e: Dictionary = wk.live[id]
	Jobs.wait(int(e["job"]))
	e["job"] = -1
	wk._build(e)
	check(e["node"] != null, "the wreck built")
	var floor_at: Vector3 = (e["frame"] as Transform3D).origin
	check(absf(floor_at.length() - (pl.radius + pl.shape.height(floor_at.normalized()))) < 0.01, "on the sea floor")
	check((e["pieces"] as Array).size() >= 20, "its loot strewn round it (%d)" % (e["pieces"] as Array).size())
	check((e["chests"] as Array).size() == 3, "a rich one's three treasure chests")
	check((e["sharks"] as Array).size() == 4 and (e["sharks"] as Array).any(func(s): return s.sp == "karcharias"), "sharks patrol it - a great white over a rich one")
	# A diver at a piece: take it.
	var w: Node3D = _script("extends Node3D\nvar planet\nvar diving := true\nvar swimming := false\nvar downed := false\nvar hp := 100.0\nvar hits := 0\nfunc hurt(dmg, _f = null) -> void:\n\thp -= dmg\n\thits += 1\n").new()
	w.planet = pl
	pl.add_child(w)
	sc[1].walker = w
	var i0 := 0
	var p0: Dictionary = e["pieces"][i0]
	w.position = p0["at"] + (p0["at"] as Vector3).normalized() * 0.8
	var pr: Array = wk.prompt()
	check(pr.size() == 2 and str(pr[0]).begins_with("Take"), "by a piece: take it (%s)" % [pr])
	var before: int = d.credits
	var items_before: int = d.items.size()
	wk.use(str(pr[1]))
	check(d.credits > before or d.items.size() > items_before, "it's yours")
	check(bool(e["pieces"][int(str(pr[1]).get_slice(":", str(pr[1]).get_slice_count(":") - 1))]["taken"]), "gone from the floor")
	var T: Dictionary = CosmosGame.extra.get("sea_wreck_taken", {})
	check(T.has(id) and not (T[id]["p"] as Array).is_empty(), "what's taken is saved")
	# A chest: opened.
	var c0: Node3D = e["chests"][0]["node"]
	w.position = c0.position + c0.position.normalized() * 0.6
	pr = wk.prompt()
	check(pr.size() == 2 and str(pr[0]) == "Open the chest", "by a chest: open it (%s)" % [pr])
	before = d.credits
	wk.use(str(pr[1]))
	check(d.credits >= before + 900, "its treasure (%d dr)" % (d.credits - before))
	check(bool(e["chests"][0]["open"]), "the chest open")
	# Built again (you went and came back): taken stays taken, the opened chest open.
	var taken_i := int(str(pr[1]).get_slice(":", str(pr[1]).get_slice_count(":") - 1))
	wk._drop(id)
	wk._start(rec, pl)
	e = wk.live[id]
	Jobs.wait(int(e["job"]))
	e["job"] = -1
	wk._build(e)
	check(bool(e["chests"][taken_i]["open"]), "the chest still open when it's built again")
	check((e["pieces"] as Array).filter(func(p): return p != null and p["taken"]).size() == 1, "the piece still gone")
	# Its sharks come at the diver and bite.
	w.position = floor_at + floor_at.normalized() * 3.0
	for i in 300:
		for s in e["sharks"]:
			if is_instance_valid(s):
				wk._shark_step(s, 0.1)
	check(int(w.hits) > 0 and float(w.hp) < 100.0, "the sharks bite a diver near the wreck (%d bites)" % int(w.hits))
	var sk: Node = e["sharks"][0]
	sk.hurt(5000.0, Vector3.ZERO)
	check(sk.dead, "a shark killed")
	wk._drop(id)
	w.free()
	d.free()
	_free(sc)


func test_old_wrecks_on_every_sea_world() -> void:
	var sc := _scene()
	var pl: Node3D = sc[0]
	var old: Array = load(WRECKS).old_now(pl)
	check(old.size() == load(WRECKS).OLD, "%d old wrecks on the sea world (%d)" % [load(WRECKS).OLD, old.size()])
	for rec: Dictionary in old:
		var dd := Vector3(rec["d"][0], rec["d"][1], rec["d"][2])
		var depth: float = pl.shape.water_level(dd) - pl.shape.height(dd)
		check(depth >= 9.0 and depth <= 45.0, "under water you can dive to (%.0f m)" % depth)
	check(load(WRECKS).old_now(pl) == old, "the same ones each time (its seed)")
	_free(sc)


func test_looks() -> void:
	var KL: GDScript = load("res://scripts/world/looks/kraken_look.gd")
	var d: Dictionary = KL.build(7)
	check(int(d["made"]["tris"]) > 3000 and (d["roots"] as Array).size() == 10, "the giant squid: its body and ten limbs")
	var WL: GDScript = load("res://scripts/world/looks/wreck_look.gd")
	var w: Dictionary = WL.build(3, {"kind": "ferry", "empire": "athens", "rich": false})
	check(int(w["made"]["tris"]) > 1000, "a wreck: the broken hull (%d triangles)" % int(w["made"]["tris"]))
	for k in WL.KINDS:
		check((w["loot"][k][Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > 0, "loot: %s" % k)
	var hv: PackedVector3Array = w["hull"][Mesh.ARRAY_VERTEX]
	var lo := INF
	for v in hv:
		lo = minf(lo, v.y)
	check(lo < 0.0 and lo > -6.0, "its halves dug into the sand (lowest %.2f m)" % lo)
