extends TestCase
## A price on your head (scripts/world/life/bounty.gd): whose side an NPC is on, a bounty posted and its search, the
## pirates pulled off their camps keeping what they were doing, and all of it lifted when you die.

const BOUNTY := "res://scripts/world/life/bounty.gd"

var _nodes: Array = []


func after_each() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()


func _cosmos() -> Node:
	var gs := GDScript.new()   # (a stand-in: what the bounty reads of the Cosmos)
	gs.source_code = "extends Node\nvar walker = null\nvar hud = null\nvar npcs: Array = []\nvar _towns := {}\n"
	gs.reload()
	var c := Node.new()
	c.set_script(gs)
	_nodes.append(c)
	return c


func test_sides() -> void:
	var B = load(BOUNTY)
	var p := CosmosNpc.new()
	_nodes.append(p)
	p.role = "pirate"
	check(B.side_of(p) == "pirates", "a pirate: the Sea Peoples")
	p.role = "posse"
	p.set_meta("posse", "sparta")
	check(B.side_of(p) == "sparta", "a posse: its empire")
	p.role = "vendor"
	check(B.side_of(p) == "", "a vendor with no town: no side")
	check(B.side_of(null) == "", "nobody: no side")


func test_post_and_lift() -> void:
	var B = load(BOUNTY)
	var c := _cosmos()
	var b: Node = B.of(c)
	check(b != null and B.of(c) == b, "one bounty node a game")
	var pl := Node3D.new()
	_nodes.append(pl)
	check(not B.wanted(c, "pirates"), "nobody wants you at first")
	b.post("pirates", pl, Vector3(0, 100, 0))
	check(B.wanted(c, "pirates") and not B.wanted(c, "athens"), "posted: the pirates want you, Athens doesn't")
	var h := CosmosNpc.new()
	_nodes.append(h)
	h.role = "pirate"
	h.set_meta("band_mode", "camp")
	h.set_meta("bounty_prev", {"band_mode": "camp"})
	h.set_meta("band_mode", "hunt")
	h.set_meta("band", "bounty:pirates:0")
	b._st()["hunters"] = [h]
	b.lift("dead")
	check(not B.wanted(c, "pirates"), "lifted")
	check(str(h.get_meta("band_mode", "")) == "camp" and not h.has_meta("band") and not h.has_meta("bounty_prev"),
		"the hunter back to what it was doing (%s)" % str(h.get_meta("band_mode", "")))
