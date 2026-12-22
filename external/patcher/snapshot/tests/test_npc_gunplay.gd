extends "res://tests/test_npc_tactics.gd"
## How a fighter shoots and moves under fire (npc_gunplay.gd), and the townsfolk running indoors from shots (town_scare.gd).

const GP := preload("res://scripts/world/life/npc_gunplay.gd")
const SCARE := preload("res://scripts/world/life/town_scare.gd")


class FakeTown:
	extends Node3D
	var doors: Array = [[Vector3(10, 0, 0), Vector3(-1, 0, 0), Vector2(1, 2)], [Vector3(-12, 0, 0), Vector3(1, 0, 0), Vector2(1, 2)]]


func test_aim_settles_and_reacts() -> void:
	var foe := Node3D.new()
	tree.root.add_child(foe)
	_nodes.append(foe)
	var st := {}
	GP.settle(st, foe, true, false, 0.05)
	check(not GP.ready(st), "a foe just seen isn't shot at that instant")
	for i in 60:
		GP.settle(st, foe, true, false, 0.05)
	check(GP.ready(st) and float(st["aim"]) > 0.95, "held on it, the aim settles (%.2f)" % st["aim"])
	check(GP.spread(0.0, 20.0, 0.0) > GP.spread(1.0, 20.0, 0.0) * 3.0, "first shots go wide")
	check(GP.spread(1.0, 20.0, 6.0) > GP.spread(1.0, 20.0, 0.0) * 1.5, "a runner's harder to hit")
	GP.hurt(st)
	check(float(st["aim"]) < 0.5, "hit: its aim's thrown off")
	check(GP.lead(Vector3.ZERO, Vector3(8, 0, 0), 88.0, 880.0, 1.0).is_equal_approx(Vector3(0.8, 0, 0)), "it leads a runner")


func test_bursts() -> void:
	var st := {}
	var gaps: Array = []
	for i in 60:
		gaps.append(GP.pause(st, 1.0))
	var rests: int = gaps.filter(func(g: float) -> bool: return g > 1.0).size()
	check(rests >= 60 / GP.BURST[1] and rests <= 60 / GP.BURST[0] + 1, "bursts of %s, a breath between (%d in 60)" % [GP.BURST, rests])
	check(GP.pause({}, 3.0) > 1.5, "a marksman's gun: single shots")


func test_never_through_a_friend() -> void:
	var c := _world()
	var a := _npc(c, Vector3(0, 0, 0), "pirate", "g1")
	var b := _npc(c, Vector3(5, 0, 0), "pirate", "g1")
	check(GP.friend_in_line(a, [a, b], Vector3(0, 1.35, 0), Vector3(12, 1.1, 0)), "one of its own in the way")
	check(not GP.friend_in_line(a, [a, b], Vector3(0, 1.35, 0), Vector3(12, 1.1, 8)), "...and not")
	check(not GP.friend_in_line(a, [a, b], Vector3(0, 1.35, 0), Vector3(3, 1.1, 0)), "one behind the foe isn't")


func test_pinned_never_for_good() -> void:
	var st := {"aim": 1.0}
	check(GP.pin(st, true, 0.1) > 0.5, "shot at: down")
	var up := false
	for i in 80:
		up = up or GP.pin(st, true, 0.1) <= 0.0
	check(up, "kept under fire it still comes up in the end")


func test_moves_up_one_at_a_time() -> void:
	var gs := {}
	var s1 := {"peeks": GP.PEEKS}
	var s2 := {"peeks": GP.PEEKS}
	check(not GP.moves_up({"peeks": 0}, gs, 1.0, 25.0, 3), "not before it's fired from its cover")
	check(not GP.moves_up({"peeks": GP.PEEKS}, gs, 0.3, 25.0, 3), "not when hurt")
	check(GP.moves_up(s1, gs, 1.0, 25.0, 3), "on to a nearer cover")
	check(not GP.moves_up(s2, gs, 1.0, 25.0, 3), "one of them at a time")


func test_one_flanks_a_foe_that_stays() -> void:
	var c := _world()
	var foe := Vector3.ZERO
	var g: Array = []
	for z in [-4.0, 0.0, 4.0]:
		g.append(_npc(c, Vector3(22, 0, z), "pirate", "g2"))
	var gs := {}
	var sts := [{}, {}, {}]
	for i in 3:
		check(GP.flank(g[i], sts[i], gs, g, foe, Vector3.UP, 1.0) == Vector3.INF, "not at once")
	gs["foe_since"] = GP._t() - GP.FLANK_AFTER - 1.0
	var ways: Array = []
	for i in 3:
		var w := GP.flank(g[i], sts[i], gs, g, foe, Vector3.UP, 1.0)
		if w != Vector3.INF:
			ways.append(w)
	check_eq(ways.size(), 1, "one of them goes round")
	if ways.size() == 1:
		check(absf((ways[0] as Vector3).angle_to(Vector3(1, 0, 0)) - PI * 0.5) < 0.3, "...to its side (%s)" % str(ways[0]))
	gs["foe_since"] = 0.0
	check(GP.flank(g[0], {}, {"foe_at": foe, "foe_since": 0.0}, g.slice(0, 2), foe, Vector3.UP, 1.0) == Vector3.INF, "two alone don't split")


func test_townsfolk_run_indoors() -> void:
	var c := _world()
	var pl := Node3D.new()
	tree.root.add_child(pl)
	_nodes.append(pl)
	var town := FakeTown.new()
	pl.add_child(town)
	var n := _npc(c, Vector3.ZERO, "citizen")
	n.weapon = ""
	check(SCARE.step(n, town, Vector3.ZERO, c).is_empty(), "quiet: their own day")
	c.set_meta("gunfire", [pl.get_instance_id(), Vector3(-14, 1, 0), Time.get_ticks_msec()])
	check(not SCARE.step(n, town, Vector3.ZERO, c).is_empty(), "a shot: startled")
	var s: Dictionary = n.get_meta("scare")
	check((s["goal"] as Vector3).x > 10.0, "to the doorway away from the shooting (%s)" % str(s["goal"]))
	s["start"] = 0.0
	var it := SCARE.step(n, town, Vector3.ZERO, c)
	check((it["move"] as Vector3).x > 0.9 and float(it["speed"]) > 3.0, "running")
	it = SCARE.step(n, town, s["goal"], c)
	check(it["clip"] == "crouch" and (it["move"] as Vector3) == Vector3.ZERO, "inside: down")
	c.remove_meta("gunfire")
	s["until"] = 0.0
	check(SCARE.step(n, town, s["goal"], c).is_empty() and not n.has_meta("scare"), "quiet again: back to their day")
	var g := _npc(c, Vector3.ZERO, "guard")
	c.set_meta("gunfire", [pl.get_instance_id(), Vector3(-14, 1, 0), Time.get_ticks_msec()])
	check(SCARE.step(g, town, Vector3.ZERO, c).is_empty(), "a guard doesn't run")
