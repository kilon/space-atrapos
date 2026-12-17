extends TestCase
## Fighters' care (npc_medic.gd): a personal shield and medkits on every armed fighter, a medkit used when badly hurt
## (100 at once, then 25 a second for 4 s), the medic's beam on the worst-hurt ally (25 a second), what's left as loot.

const MD := "res://scripts/world/life/npc_medic.gd"


func _cosmos() -> Node:
	var g := GDScript.new()
	g.source_code = "extends Node3D\nvar npcs: Array = []\n"
	g.reload()
	var c := Node3D.new()
	c.set_script(g)
	tree.root.add_child(c)
	return c


func _fighter(c: Node, at: Vector3) -> CosmosNpc:
	var n := CosmosNpc.new()
	n.role = "pirate"
	n.weapon = "rifle"
	n.max_hp = 200.0
	n.hp = 200.0
	n.cosmos = c
	c.add_child(n)
	n.global_position = at
	c.npcs.append(n)
	return n


func test_shield_medkits_and_the_beam() -> void:
	var M: GDScript = load(MD)
	var c := _cosmos()
	var a := _fighter(c, Vector3.ZERO)
	M.ensure(a)
	check(float(a.get_meta("es_max", 0.0)) >= M.SHIELD, "a personal shield")
	check(int(a.get_meta("medkits", 0)) >= 1, "a medkit or two")
	check(Items.exists("field_medkit"), "the medkit is an item")
	a.hurt(20.0, Vector3(5, 0, 0))
	check(is_equal_approx(a.hp, 200.0), "the shield took the first hit (hp %.1f)" % a.hp)
	a.hp = 50.0
	check(M.medkit_due(a, a.hp, a.max_hp), "badly hurt: a medkit due")
	var k0 := int(a.get_meta("medkits"))
	M.use_medkit(a, {})
	check(is_equal_approx(a.hp, 150.0), "100 at once (%.1f)" % a.hp)
	check_eq(int(a.get_meta("medkits")), k0 - 1, "one used")
	await tree.create_timer(1.0).timeout
	check(a.hp > 165.0 and a.hp < 185.0, "then about 25 a second (%.1f after 1 s)" % a.hp)
	var medic := _fighter(c, Vector3(6, 0, 0))
	medic.set_meta("medic", true)
	var b := _fighter(c, Vector3(10, 0, 0))
	b.hp = 60.0
	check(M.patient(medic) == b, "the medic picks the worst hurt")
	var h0 := b.hp
	for i in 10:
		M.beam(medic, b, 0.1, Vector3.UP)
	check(absf(b.hp - h0 - 25.0) < 0.5, "the beam: 25 a second (%.1f)" % (b.hp - h0))
	check(medic.get_node_or_null("HealBeam") != null and (medic.get_node("HealBeam") as Node3D).visible, "the green beam drawn")
	M.beam_off(medic)
	check(not (medic.get_node("HealBeam") as Node3D).visible, "and put away")
	var loot := CosmosLoot.contents_for(a, RandomNumberGenerator.new())
	check(int(loot.get("field_medkit", 0)) == k0 - 1 or k0 - 1 == 0, "the medkits left are loot (%s)" % str(loot))
	c.queue_free()
