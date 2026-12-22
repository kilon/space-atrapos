extends TestCase
## Ammo (scripts/sim/ammo.gd): each gun its own ammo and magazine; your shots empty the magazine and it reloads from
## the reserve; NPC fighters carry rounds for their gun, run dry, and leave what's left as loot. The ammo panel
## (ammo_panel.gd) shows it bottom right.

const AMMO := "res://scripts/sim/ammo.gd"


class FakeWalker:
	extends Node3D


class FakeNpc:
	extends Node3D
	var weapon := "rifle"


func _data() -> Node:
	var d: Node = load("res://scripts/sim/player_data.gd").new()
	d.loadout["weapon"] = "gear:laser_rifle:0"
	return d


func test_every_gun_its_own_ammo() -> void:
	var A: GDScript = load(AMMO)
	A.register()
	var seen := {}
	for kind in A.OF:
		var sp: Array = A.OF[kind]
		check(Items.exists(str(sp[0])), "%s's ammo %s is an item" % [kind, sp[0]])
		check(not seen.has(sp[0]), "%s's ammo is its own" % kind)
		seen[sp[0]] = true
		check(int(sp[1]) > 0 and float(sp[2]) > 0.0, "%s has a magazine and a reload" % kind)
	check(A.spec("rifle") == A.OF[A.DEFAULT_KIND], "a plain rifle takes the default gun's ammo")
	check(A.spec("labrys").is_empty(), "a blade takes none")


func test_your_magazine_empties_and_reloads() -> void:
	var A: GDScript = load(AMMO)
	var d := _data()
	var wid: String = A.gun_of(d)
	check(wid == "gear:laser_rifle:0", "the worn laser rifle is a gun")
	var w := FakeWalker.new()
	var sp: Array = A.spec(wid)
	var mag := int(sp[1])
	check(A.loaded(d, wid) == mag, "the first look: a full magazine")
	var res0: int = A.reserve(d, str(sp[0]))
	check(res0 == mag * (A.START_MAGS - 1), "the rest of the starting magazines in reserve (%d)" % res0)
	var fired := 0
	for i in mag:
		fired += 1 if A.shoot(d, w) else 0
	check(fired == mag, "a magazine's shots fire (%d)" % fired)
	check(A.loaded(d, wid) == 0, "the magazine empty")
	check(A.reloading(w), "an empty magazine reloads by itself")
	check(not A.shoot(d, w), "nothing fires while reloading")
	w.set_meta("reload", [wid, 0.0])   # (the reload's time up)
	A.tick(d, w)
	check(A.loaded(d, wid) == mag, "reloaded: a full magazine")
	check(A.reserve(d, str(sp[0])) == res0 - mag, "out of the reserve")
	d.carried.erase(str(sp[0]))
	d.items[str(sp[0])] = 50   # (rounds in the ship's hold: never drawn on)
	for i in mag:
		A.shoot(d, w)
	w.set_meta("reload", [wid, 0.0])
	A.tick(d, w)
	check(not A.shoot(d, w), "none in the inventory: dry (the hold's don't count)")
	check(int(d.items[str(sp[0])]) == 50, "the hold's rounds untouched")
	w.free()
	d.free()


func test_npcs_carry_fire_and_drop_rounds() -> void:
	var A: GDScript = load(AMMO)
	var n := FakeNpc.new()
	check(A.npc_shoot(n), "a fighter fires")
	var mag := int(n.get_meta("mag_size"))
	check(int(n.get_meta("mag")) == mag - 1, "a round out of its magazine")
	check(int(n.get_meta("ammo")) >= mag * A.NPC_MAGS[0], "spare magazines carried")
	var left := int(n.get_meta("mag")) + int(n.get_meta("ammo"))
	var loot: Dictionary = A.npc_loot(n)
	check(int(loot.get(str(n.get_meta("ammo_id")), 0)) == left, "what's left is loot: %s" % str(loot))
	check(not A.npc_shoot(n), "dry: no shot")
	check(A.npc_dry(n), "known dry")
	var bow := FakeNpc.new()
	bow.weapon = "bow"
	check(A.npc_shoot(bow), "a bow takes no ammo")
	n.free()
	bow.free()


class FakeCosmos:
	extends Node
	var walker: Node3D = null


func test_ammo_panel_shows_the_worn_gun() -> void:
	var old: Node = CosmosGame.data
	CosmosGame.data = _data()
	var hud := Control.new()
	var c := FakeCosmos.new()
	c.walker = FakeWalker.new()
	hud.add_child(c)
	hud.add_child(c.walker)
	tree.root.add_child(hud)
	load("res://scripts/world/player/ammo_panel.gd").ensure(hud, c)
	var p := hud.get_node_or_null("AmmoPanel") as Control
	check(p != null, "the panel made")
	p._process(0.016)
	check(p.visible, "shown with a gun worn")
	var st: Array = p.get_meta("shown", [])
	check(st.size() == 5 and int(st[1]) == 30, "magazine of the laser rifle shown: %s" % str(st))
	check(p.has_node("Pic"), "the gun's side picture viewport made")
	CosmosGame.data.loadout["weapon"] = ""
	p._process(0.016)
	check(not p.visible, "hidden with no gun")
	hud.queue_free()
	CosmosGame.data.free()
	CosmosGame.data = old


## A gun a body leaves comes with its ammunition - several magazines of its own kind; armour and blades none.
func test_a_dropped_gun_comes_with_its_ammo() -> void:
	var A: GDScript = load("res://scripts/sim/ammo.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for kind: String in A.OF:
		var out := {"gear:%s:common" % kind: 1}
		if Gear.kind_of(out.keys()[0]) != kind:
			out = {Gear.PREFIX + kind: 1}
		var id: String = out.keys()[0]
		check(Gear.kind_of(id) == kind, "%s: a gun's id (%s)" % [kind, id])
		A.with_guns(out, rng)
		var sp: Array = A.OF[kind]
		check(int(out.get(sp[0], 0)) >= int(sp[1]) * int(A.DROP_MAGS[0]), "%s: %d %s with it" % [kind, int(out.get(sp[0], 0)), sp[0]])
	var none := {"wine": 2}
	A.with_guns(none, rng)
	check(none.size() == 1, "nothing for a body with no gun")
