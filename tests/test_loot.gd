extends TestCase
## Loot (CosmosLoot): every enemy, person and animal that dies drops loot by
## its body - what's in it by what it was - and walking up to it you take it
## into your inventory (what fits), the event log noting it; it never goes - kept in the save, laid again where it lay.


class FakeCosmos:
	extends Node
	var walker: Node3D = null
	var hud = null
	var creatures: Array = []
	var npcs: Array = []
	var planet: Node3D = null
	func life_planet():
		return planet


class FakeWalker:
	extends Node3D
	var deck = null


func _rng(seed := 7) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	return r


func _data() -> Node:
	if CosmosGame.data == null or not is_instance_valid(CosmosGame.data):
		CosmosGame.data = load("res://scripts/sim/player_data.gd").new()
	return CosmosGame.data


func test_new_items_in_the_catalogue() -> void:
	for id in ["game_meat", "raw_hide", "beast_bone"]:
		check(Items.exists(id), "%s is an item" % id)
		check(Items.is_cargo(id), "%s is cargo (sold at markets)" % id)
		check(int(Items.info(id).get("value", 0)) > 0, "%s is worth something" % id)
		check(Items.display_name(id) != id, "%s has a name" % id)


func test_animals_leave_meat_hides_bones() -> void:
	var rng := _rng()
	var c := CosmosCreature.new()
	c.kind = CosmosFauna.species("boar", rng)
	var got := CosmosLoot.contents_for(c, rng)
	check(int(got.get("game_meat", 0)) >= 1, "a boar: meat (%s)" % str(got))
	check(int(got.get("raw_hide", 0)) >= 1, "a boar: its hide")
	check(int(got.get("beast_bone", 0)) >= 1, "a boar: bones")
	check(not got.has("cyber_matter"), "a boar's no alien")
	check_eq(CosmosLoot.title_of(c), "wild boar", "named for the prompt")
	c.free()
	# An alien beast (a world's own design, not one of the 2D game's): cybernetic matter; a monster: titan bones.
	var alien := CosmosCreature.new()
	alien.kind = {"name": "Kamirodon", "temper": "predator", "legs": 6, "size": 1.6, "scale": 3.0, "monster": true}
	var ag := CosmosLoot.contents_for(alien, rng)
	check(int(ag.get("cyber_matter", 0)) >= 1, "an alien: cybernetic matter (%s)" % str(ag))
	check(int(ag.get("titan_bones", 0)) == 1, "a monster: titan bones")
	alien.free()


func test_people_leave_their_kind_of_loot() -> void:
	var rng := _rng(3)
	var pirate := CosmosNpc.new()   # (a camp's pirate: its role "pirate")
	var pg := CosmosLoot.contents_for(pirate, rng)
	check(int(pg.get("credits", 0)) >= 20, "a pirate: drachmas (%s)" % str(pg))
	check(int(pg.get("rifle_charges", 0)) >= 1, "a pirate: rifle charges")
	check_eq(CosmosLoot.title_of(pirate), "pirate", "named")
	pirate.free()
	# Someone of People: their own purse - a pirate all of it, once (taken off the body), anyone else a part of it.
	var pe: GDScript = load("res://scripts/sim/pirate_empire.gd")
	var ids: Array = pe.folk("camp:loot:1", "atrapos", "T")
	var pp: Dictionary = People.person(ids[0])
	pp["money"] = 345
	var named := CosmosNpc.new()
	named.set_meta("person", str(ids[0]))
	var ng := CosmosLoot.contents_for(named, rng)
	check_eq(int(ng.get("credits", 0)), 345, "a named pirate: his own purse (%s)" % str(ng))
	check_eq(int(pp["money"]), 0, "taken off him: not dropped twice")
	named.free()
	var folk := CosmosNpc.new()
	folk.role = "guard"
	folk.set_meta("person", str(ids[1]))
	People.person(ids[1])["money"] = 1000
	var fg := CosmosLoot.contents_for(folk, rng)
	check(int(fg.get("credits", 0)) >= 100 and int(fg.get("credits", 0)) <= 300, "someone else: a part of their savings (%s)" % str(fg))
	folk.free()
	People.reset()
	var sk := CosmosNpc.new()
	sk._as_foe(5, "skeleton", false)
	var sg := CosmosLoot.contents_for(sk, rng)
	check(int(sg.get("credits", 0)) >= 30, "a skeleton: old coins (%s)" % str(sg))
	sk.free()
	var lord := CosmosNpc.new()
	lord._as_foe(5, "demon", true)
	var lg := CosmosLoot.contents_for(lord, rng)
	check(int(lg.get("credits", 0)) >= 600 and int(lg.get("void_crystals", 0)) >= 1, "the demon lord: a hoard (%s)" % str(lg))
	check_eq(CosmosLoot.title_of(lord), "demon lord", "named")
	lord.free()
	var trader := CosmosTraveller.new()
	trader.role = "trader"
	trader.goods = {"wine": 4, "figs": 2}
	var tg := CosmosLoot.contents_for(trader, rng)
	check(int(tg.get("wine", 0)) == 4 and int(tg.get("figs", 0)) == 2, "a trader: its wares (%s)" % str(tg))
	trader.free()
	# Never empty, and only what the catalogue knows.
	for role in ["guard", "courier", "pilgrim", "raider", "vendor", "kilon"]:
		var n := CosmosNpc.new()
		n.role = role
		var g := CosmosLoot.contents_for(n, rng)
		check(not g.is_empty(), "%s: something" % role)
		for id in g:
			check(id == "credits" or Items.exists(id), "%s: %s is an item" % [role, id])
		n.free()


## Armed bodies, each gun there is, killed before a shot and after some: the gun itself (when it leaves it) never without
## several magazines of its own rounds, and the rounds it carried there either way.
func test_an_armed_body_leaves_its_guns_ammo() -> void:
	var A: GDScript = load("res://scripts/sim/ammo.gd")
	var rng := _rng(11)
	for role in ["pirate", "guard"]:
		for kind: String in A.OF:
			var sp: Array = A.OF[kind]
			var guns := 0
			for i in 40:
				var n := CosmosNpc.new()
				n.role = role
				n.weapon = "rifle"
				n.set_meta("kit", {"weapon": Gear.item_id(kind, i % 3), "armour": [], "quality": i % 3})
				if i % 2 == 1:
					A.npc_shoot(n)
				var g := CosmosLoot.contents_for(n, rng)
				var rounds := int(g.get(sp[0], 0))
				check(rounds >= int(sp[1]) * int(A.NPC_MAGS[0]), "%s, %s%s: its rounds (%s)" % [role, kind, ", after a shot" if i % 2 == 1 else ", before a shot", str(g)])
				if g.keys().any(func(id): return Gear.is_gear(str(id)) and Gear.kind_of(str(id)) == kind):
					guns += 1
					check(rounds >= int(sp[1]) * int(A.DROP_MAGS[0]), "%s: the %s with its ammo (%s)" % [role, kind, str(g)])
				n.free()
			check(guns > 0, "%s: a %s left now and then" % [role, kind])
	var plain := CosmosNpc.new()
	plain.role = "vendor"
	plain.weapon = ""
	check(A.npc_loot(plain).is_empty(), "someone unarmed: no rounds")
	plain.free()


func test_a_body_drops_its_things_once_and_you_take_them() -> void:
	var fc := FakeCosmos.new()
	tree.root.add_child(fc)
	var holder := Node3D.new()
	fc.add_child(holder)
	var w := FakeWalker.new()
	fc.add_child(w)
	fc.walker = w
	var loot := CosmosLoot.of(fc)
	check(loot != null and loot == CosmosLoot.of(fc), "one loot node a Cosmos")
	var data := _data()
	var cr0: int = data.credits
	var e := loot.drop(holder, Vector3(10, 0, 0), Vector3.UP, "pirate", {"credits": 40, "rifle_charges": 2})
	check(loot.drops.size() == 1 and is_instance_valid(e["node"]), "the loot on the ground")
	var things: Array = (e["node"] as Node).get_children().filter(func(x): return x is MeshInstance3D)
	check_eq(things.size(), 2, "each kind of thing as itself (coins, a cell)")
	check(things.all(func(x): return str(x.get_meta("loot_shape", "")) in ["coins", "cell"]), "their shapes: %s" % str(things.map(func(x): return x.get_meta("loot_shape", ""))))
	check(not (e["node"] as Node).find_children("*", "Sprite3D", true, false).size(), "no picture over it")
	w.global_position = Vector3(30, 0, 0)
	check(CosmosLoot.prompt(fc).is_empty(), "no prompt from afar")
	w.global_position = Vector3(11, 0, 0)
	var p := CosmosLoot.prompt(fc)
	check(p.size() == 2 and str(p[0]) == "Loot the pirate" and str(p[1]) == "loot", "the prompt within reach (%s)" % str(p))
	var n0: int = data.count("rifle_charges")
	loot.take()
	check_eq(data.credits - cr0, 40, "the drachmas yours")
	check_eq(data.count("rifle_charges") - n0, 2, "the rifle charges yours")
	await tree.process_frame
	check(loot.drops.is_empty(), "gone once taken")
	# A bundle (your own gear where you fell): yours as you come to it - no click.
	w.global_position = Vector3(30, 0, 0)
	loot.drop(holder, Vector3(10, 0, 0), Vector3.UP, "your dropped gear", {"credits": 7, "rifle_charges": 1})
	loot._process(0.01)
	check_eq(loot.drops.size(), 1, "it lies there while you're away")
	w.global_position = Vector3(12, 0, 0)
	loot._process(0.01)
	check_eq(loot.drops.size(), 0, "yours as you come near it")
	await tree.process_frame
	# Bodies found by themselves (a dead creature in the list): dropped once only.
	var c := CosmosCreature.new()
	c.kind = CosmosFauna.species("goat", _rng())
	c.dead = true
	fc.creatures.append(c)
	holder.add_child(c)
	loot._scan = 0.0
	loot._process(0.01)
	loot._scan = 0.0
	loot._process(0.01)
	check_eq(loot.drops.size(), 0, "a body with no world under it: none (no planet)")
	# It never goes (the user's call: loot stays on the ground forever).
	loot.drop(holder, Vector3.ZERO, Vector3.UP, "goat", {"game_meat": 1}, 1.0)
	for k in 40:
		loot._process(60.0)
	check_eq(loot.drops.size(), 1, "still there after forty minutes")
	fc.queue_free()
	await tree.process_frame


## Loot on a world is kept in the save and laid down again where it lay when you come back; what you take is gone from
## it.
func test_loot_kept_on_its_world_for_good() -> void:
	var saved_extra := CosmosGame.extra
	CosmosGame.extra = {}
	var fc := FakeCosmos.new()
	tree.root.add_child(fc)
	var pl := CosmosPlanet.new()
	pl.rec = {"id": "test_world"}
	fc.add_child(pl)
	pl.position = Vector3(100, 0, 0)
	var loot := CosmosLoot.of(fc)
	loot.drop(pl, Vector3(103, 1, 2), Vector3.UP, "pirate", {"credits": 30, "wine": 2}, 1.0, 1.0, pl)
	loot.scatter(pl, Vector3(95, 0, 0), Vector3.UP, "goat", {"game_meat": 1, "raw_hide": 1}, pl)
	check_eq(CosmosLoot.records("test_world").size(), 3, "every drop on the world in the save")
	var snap: Dictionary = JSON.parse_string(JSON.stringify(CosmosGame.extra))   # (as a save writes and reads it)
	# the world let go (you left), then loaded again - the save's loot laid down where it lay
	pl.free()
	loot._process(0.01)
	check(loot.drops.is_empty(), "gone with its world")
	CosmosGame.extra = snap
	var pl2 := CosmosPlanet.new()
	pl2.rec = {"id": "test_world"}
	fc.add_child(pl2)
	pl2.position = Vector3(-50, 0, 0)   # (the world elsewhere now: the loot where it lay on it)
	fc.planet = pl2
	loot._scan = 0.0
	loot._process(0.01)
	check_eq(loot.drops.size(), 3, "laid again on its return")
	var found := false
	for e in loot.drops:
		if (e["contents"] as Dictionary).has("wine"):
			found = (e["node"] as Node3D).global_position.distance_to(Vector3(-47, 1, 2)) < 0.01
	check(found, "where it lay on the world")
	loot._scan = 0.0
	loot._process(0.01)
	check_eq(loot.drops.size(), 3, "laid once, not again")
	_data()
	var e0: Dictionary = loot.drops.filter(func(x): return (x["contents"] as Dictionary).has("wine"))[0]
	loot.give(e0, true)
	check_eq(CosmosLoot.records("test_world").size(), 2, "what you took gone from the save")
	fc.queue_free()
	CosmosGame.extra = saved_extra
	await tree.process_frame


## Each thing's model (CosmosLoot.item_mesh: made on a worker, shared) faces out and is small; an item's material its own.
func test_the_things_meshes_face_out() -> void:
	var L: GDScript = load(CosmosLoot.ITEMS_LOOK)
	CosmosLoot.warm_items()
	for sh: String in L.get("SHAPES"):
		var m: Mesh = null
		var t0 := Time.get_ticks_msec()
		while m == null and Time.get_ticks_msec() - t0 < patience(20000):
			m = CosmosLoot.item_mesh(sh)
			if m == null:
				await tree.process_frame
		check(m != null, "%s: made" % sh)
		if m == null:
			continue
		check(m == CosmosLoot.item_mesh(sh), "%s: one mesh, shared" % sh)
		var bad := 0
		var tris := 0
		var verts := 0
		for si in m.get_surface_count():
			var arr := m.surface_get_arrays(si)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var nm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			verts += v.size()
			for k in range(0, idx.size(), 3):   # (each triangle wound as its vertices' normals face: clockwise front faces)
				var p0 := v[idx[k]]
				var nrm := (v[idx[k + 1]] - p0).cross(v[idx[k + 2]] - p0)
				tris += 1
				if nrm.length() > 1e-12 and nrm.dot(nm[idx[k]] + nm[idx[k + 1]] + nm[idx[k + 2]]) > 0.0:
					bad += 1
		check(bad * 20 < tris, "%s: its triangles wound to face out: %d of %d off" % [sh, bad, tris])
		check(verts < 12000, "%s: small (%d vertices)" % [sh, verts])
	check(CosmosLoot.item_material("wine") == CosmosLoot.item_material("wine"), "an item's material shared")
	check(CosmosLoot.item_material("wine") != CosmosLoot.item_material("honey"), "each item its own colours")

