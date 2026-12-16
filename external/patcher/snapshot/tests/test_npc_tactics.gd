extends TestCase
## How the enemies fight (npc_tactics.gd): a wounded pirate retreats, a fighter picks cover the foe's line is blocked at, a
## band takes slots round its target, an ambushing band holds fire till the target's close, a medic heals out of combat
## and not in it, and pirates fight townsfolk and not animals.

const TACT := preload("res://scripts/world/life/npc_tactics.gd")


class FakeCosmos:
	extends Node
	var walker: Node3D = null
	var npcs: Array = []
	var creatures: Array = []
	var citizens: Array = []
	var world: Node = null


var _nodes: Array = []


func teardown() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.queue_free()
	_nodes.clear()


## A wall across x = 0 (z within +-1): a line from one side to the other through it is blocked.
func _wall(a: Vector3, b: Vector3) -> bool:
	if (a.x < 0.0) == (b.x < 0.0):
		return false
	var t := a.x / (a.x - b.x)
	return absf(lerpf(a.z, b.z, t)) < 1.0


func _world() -> FakeCosmos:
	var c := FakeCosmos.new()
	tree.root.add_child(c)
	_nodes.append(c)
	return c


func _npc(c: FakeCosmos, at: Vector3, role := "pirate", band := "") -> CosmosNpc:
	var n := CosmosNpc.new()
	n.role = role
	n.cosmos = c
	if band != "":
		n.set_meta("band", band)
		n.set_meta("band_mode", "roam")
	tree.root.add_child(n)
	n.global_position = at
	c.npcs.append(n)
	_nodes.append(n)
	return n


func _tick(n: CosmosNpc, foes: Array, secs := 0.5) -> Dictionary:
	var it := {}
	var t := 0.0
	while t < secs:
		it = TACT.act(n, 0.1, foes)
		t += 0.1
	return it


func test_retreat_hysteresis() -> void:
	check(TACT.retreating_now(20.0, 80.0, false), "25% hp: breaks off")
	check(not TACT.retreating_now(40.0, 80.0, false), "50% hp: fights on")
	check(TACT.retreating_now(40.0, 80.0, true), "50% hp and already retreating: still back")
	check(not TACT.retreating_now(60.0, 80.0, true), "75% hp: returns")


func test_wounded_pirate_falls_back() -> void:
	var c := _world()
	var foe := _npc(c, Vector3(0, 0, 20), "guard")
	var n := _npc(c, Vector3(0, 0, 0))
	n.hp = 15.0
	var it := _tick(n, [foe])
	check(it["mode"] == "retreat", "a wounded pirate retreats (%s)" % it["mode"])
	var goal: Vector3 = TACT.st_of(n)["goal"]
	check(goal.distance_to(foe.global_position) > n.global_position.distance_to(foe.global_position), "its goal is away from the foe")
	check(not it["fire"], "it doesn't stand and shoot")


func test_cover_blocks_the_line_and_has_a_peek() -> void:
	var up := Vector3.UP
	var foe := Vector3(-15, 0, 0)
	var cands := [Vector3(-8, 0, 0), Vector3(8, 0, 0), Vector3(8, 0, 2), Vector3(8, 0, 30)]
	var cv := TACT.pick_cover(cands, Vector3(8, 0, 6), foe, up, Callable(self, "_wall"))
	check(not cv.is_empty(), "cover found")
	var pos: Vector3 = cv["pos"]
	check(_wall(foe + up * 1.4, pos + up * 1.3), "the foe's line to the cover is blocked")
	check(not _wall(foe + up * 1.4, (cv["peek"] as Vector3) + up * 1.3), "its peek point has a line to the foe")
	check(pos.x > 0.0 and absf(pos.z) < 1.0, "it's behind the wall (%s)" % str(pos))


func test_fighter_goes_to_cover_and_peeks() -> void:
	var c := _world()
	var foe := _npc(c, Vector3(-15, 0, 0), "guard")
	var n := _npc(c, Vector3(8, 0, 12))
	n.set_meta("tac_blocked", Callable(self, "_wall"))
	n.set_meta("tac_cands", [Vector3(8, 0, 0), Vector3(8, 0, 20)])
	var it := _tick(n, [foe])
	check(it["mode"] == "cover", "ranged fighter takes cover (%s)" % it["mode"])
	check(not it["fire"], "it doesn't fire on its way")
	n.global_position = TACT.st_of(n)["cover"]
	var fired := false
	for i in 80:
		var r := TACT.act(n, 0.1, [foe])
		fired = fired or r["fire"]
		var sn := TACT.st_of(n)
		n.global_position = sn["peek"] if sn.get("peek_out", false) else sn["cover"]   # (as its walking would)
	check(fired, "it steps out to fire from cover")
	# flanked: the foe moves round the wall - the line's open, it looks for another
	foe.global_position = Vector3(10, 0, 30)
	n.set_meta("tac_cands", [Vector3(8, 0, 0), Vector3(30, 0, 0)])
	TACT.st_of(n)["think"] = 0.0
	TACT.act(n, 0.1, [foe])
	check(TACT.st_of(n).get("cover") != Vector3(8, 0, 0) or TACT.st_of(n)["mode"] != "cover", "flanked: it leaves that cover")


func test_band_surrounds_at_spread_angles() -> void:
	var c := _world()
	var tgt := Vector3(0, 0, 0)
	var angs: Array = []
	for i in 4:
		var p := TACT.slot_point(tgt, Vector3.UP, i, 4, 10.0, Vector3(1, 0, 0))
		angs.append(atan2(p.z, p.x))
	angs.sort()
	for i in 4:
		var gap: float = (angs[(i + 1) % 4] - angs[i]) if i < 3 else (angs[0] + TAU - angs[3])
		check(gap > deg_to_rad(80.0), "slots %d apart by %.0f deg" % [i, rad_to_deg(gap)])
	# a band of melee pirates: each its own slot
	var foe := _npc(c, Vector3(0, 0, 0), "guard")
	var goals: Array = []
	for i in 3:
		var n := _npc(c, Vector3(14, 0, i * 2.0), "pirate", "b1")
		n.set_meta("band_mode", "hunt")
		n.weapon = "axe"
		var it := _tick(n, [foe])
		check(it["mode"] == "melee", "melee closes in (%s)" % it["mode"])
		goals.append(TACT.st_of(n)["goal"])
	check(goals[0].distance_to(goals[1]) > 5.0 and goals[1].distance_to(goals[2]) > 5.0 and goals[0].distance_to(goals[2]) > 5.0, "three different slots")


func test_ambush_holds_fire_until_close() -> void:
	var c := _world()
	var foe := _npc(c, Vector3(0, 0, 0), "guard")
	var a := _npc(c, Vector3(30, 0, 0), "pirate", "b2")
	var b := _npc(c, Vector3(30, 0, 5), "pirate", "b2")
	var it := _tick(a, [foe])
	check(it["mode"] == "ambush", "a band that sees its target first lies in ambush (%s)" % it["mode"])
	check(not it["fire"], "and holds its fire")
	_tick(b, [foe])
	foe.global_position = Vector3(25, 0, 0)   # (still far: 5 m off the near one... within 16 of 'a'? no: a is at 30)
	foe.global_position = Vector3(20, 0, 0)
	for n in [a, b]:
		TACT.st_of(n)["think"] = 0.0
	it = TACT.act(a, 0.1, [foe])
	check(it["mode"] != "ambush", "the target comes close: the ambush is sprung (%s)" % it["mode"])
	check(TACT.ambush_fire_ok(10.0, false) and not TACT.ambush_fire_ok(30.0, false) and TACT.ambush_fire_ok(30.0, true), "fire rule: close or alerted")


func test_medic_heals_out_of_combat_only() -> void:
	var c := _world()
	var a := _npc(c, Vector3(0, 0, 0), "pirate", "b3")
	var b := _npc(c, Vector3(5, 0, 0), "pirate", "b3")
	var med: CosmosNpc = a if a.get_instance_id() < b.get_instance_id() else b
	var hurt: CosmosNpc = b if med == a else a
	hurt.hp = 30.0
	hurt.set_meta("band_mode", "camp")
	med.set_meta("band_mode", "camp")
	var it := _tick(med, [])
	check(it["mode"] == "heal", "the medic goes to the wounded ally (%s)" % it["mode"])
	med.global_position = hurt.global_position + Vector3(1.5, 0, 0)
	var hp0 := hurt.hp
	for i in 20:
		TACT.act(med, 0.1, [])
	check(hurt.hp > hp0 + 5.0, "it heals them (%.1f -> %.1f)" % [hp0, hurt.hp])
	check(hurt.get_node_or_null("HealFx") != null and hurt.get_node("HealFx").visible, "with a glow over them")
	# a foe in sight: no healing
	var foe := _npc(c, Vector3(25, 0, 0), "guard")
	var hp1 := hurt.hp
	TACT.st_of(med)["think"] = 0.0
	TACT.act(med, 0.1, [foe])
	var m2 := str(TACT.st_of(med)["mode"])
	check(m2 != "heal", "never while an enemy is in sight (%s)" % m2)
	check(is_equal_approx(hurt.hp, hp1), "and no health given")


func test_pirates_fight_npcs_not_animals() -> void:
	var c := _world()
	var p := _npc(c, Vector3(0, 0, 0))
	var other := _npc(c, Vector3(0, 0, 5), "pirate", "x")
	var townie := _npc(c, Vector3(10, 0, 0), "citizen")
	var skel := _npc(c, Vector3(12, 0, 0), "skeleton")
	var beast := Node3D.new()
	tree.root.add_child(beast)
	_nodes.append(beast)
	c.creatures.append(beast)
	var foes := TACT.foes_for(p)
	check(townie in foes, "a townsperson is a target")
	check(not (other in foes) and not (skel in foes) and not (p in foes), "not pirates or the dead")
	check(not (beast in foes), "animals ignored")
	var it := _tick(p, foes)
	check(TACT.st_of(p)["target"] == townie, "it targets the townsperson")
	check(it["mode"] != "idle", "and fights (%s)" % it["mode"])


func test_tree_trunk_is_cover_and_blocks_the_line() -> void:
	var up := Vector3.UP
	var trunks := [[Vector3(0, 0, 0), 0.5, 8.0], [Vector3(40, 0, 40), 0.6, 9.0]]   # (the planet's rocks list: boulders and trunks alike)
	check(TACT.hits_rocks(Vector3(-10, 1.3, 0), Vector3(10, 1.3, 0), trunks, Vector3.UP), "a trunk blocks the line")
	check(not TACT.hits_rocks(Vector3(-10, 1.3, 3), Vector3(10, 1.3, 3), trunks, Vector3.UP), "and not a line that passes beside it")
	var foe := Vector3(-15, 0, 0)
	var cands := TACT.rock_cover(trunks, Vector3(8, 0, 4), foe, up)
	check(cands.size() == 1 and (cands[0] as Vector3).x > 0.0, "cover is picked behind the trunk (%s)" % str(cands))
	var bl := func(a: Vector3, b: Vector3) -> bool: return TACT.hits_rocks(a, b, trunks, Vector3.UP)
	var cv := TACT.pick_cover(cands, Vector3(8, 0, 4), foe, up, bl)
	check(not cv.is_empty(), "the trunk's cover has a peek beside it")


func test_dungeon_foes_use_tactics() -> void:
	var c := _world()
	var foe := _npc(c, Vector3(0, 0, 0), "guard")
	var packs: Array = []
	var sks: Array = []
	for i in 3:
		sks.append(_npc(c, Vector3(14, 0, i * 2.0), "skeleton"))
	for s in sks:
		var it := {}
		for k in 6:
			it = TACT.foe_intent(s, 0.1, foe, 14.0)
		check(it.get("mode", "") == "melee", "a skeleton pack closes in (%s)" % str(it.get("mode", "")))
		packs.append(TACT.st_of(s)["goal"])
	check(packs[0].distance_to(packs[1]) > 5.0 and packs[1].distance_to(packs[2]) > 5.0, "from spread slots")
	var dm := _npc(c, Vector3(15, 0, 0), "demon")
	dm.set_meta("tac_blocked", Callable(self, "_wall"))
	dm.set_meta("tac_cands", [Vector3(8, 0, 0)])
	foe.global_position = Vector3(-6, 0, 0)
	var it2 := {}
	for k in 6:
		it2 = TACT.foe_intent(dm, 0.1, foe, 21.0)
	check(it2.get("mode", "") == "cover", "a demon takes cover behind a pillar (%s)" % str(it2.get("mode", "")))
	var sk := _npc(c, Vector3(10, 0, 0), "skeleton")
	sk.hp = 10.0
	var it3 := {}
	for k in 6:
		it3 = TACT.foe_intent(sk, 0.1, foe, 16.0)
	check(it3.get("mode", "") == "retreat", "a skeleton at low health falls back (%s)" % str(it3.get("mode", "")))
	var lord := _npc(c, Vector3(10, 5, 0), "demon")
	lord.scale_k = 2.0
	check(TACT.foe_intent(lord, 0.1, foe, 16.0).is_empty(), "a lord keeps his own fight")


func _landed_ship() -> CosmosNpcShip:
	var sh := CosmosNpcShip.new()
	tree.root.add_child(sh)
	_nodes.append(sh)
	sh.setup("trader", null, 5, "athens", "trader", "")
	sh.set_process(false)
	sh._make_gear()
	sh._gear_k = 1.0
	sh._ramp_k = 1.0
	sh._gear_show()
	return sh


func _insides(sh: CosmosNpcShip) -> CosmosNpcInterior:
	var inn := sh.make_interior()
	var t0 := Time.get_ticks_msec()
	while inn != null and not inn.built and Time.get_ticks_msec() - t0 < patience(10000):
		await tree.process_frame
	return inn


func test_pirate_boards_up_the_ramp_before_boarded() -> void:
	var sh := _landed_ship()
	var inn := await _insides(sh)
	if not check(inn != null and inn.ok, "the ship has insides"):
		return
	var c := _world()
	c.world = c
	var n := _npc(c, sh.to_global(inn.foot + Vector3(0, 0, 6.0)))
	n.set_meta("band_mode", "roam")
	n.set_meta("band_board", sh)
	n.board_pirate(sh)
	var mid := inn.foot.lerp(Vector3(0, inn.sill, inn.z_aft), 0.5)
	var passed := false
	var boarded_at_pass := false
	for i in 900:
		n._to_ride(0.05)
		if n.get_parent() == inn:
			if Vector2(n._dl.x - mid.x, n._dl.z - mid.z).length() < 1.2 or n._dl.z < mid.z:
				passed = true
		if n.has_meta("boarded"):
			boarded_at_pass = passed
			break
	check(n.has_meta("boarded") and n.get_meta("boarded"), "it ends aboard (boarded set)")
	check(boarded_at_pass, "it passed the ramp's middle first")
	check(n.get_parent() == inn, "inside the ship, a child of its insides")


func test_pirate_disembarks_down_the_ramp() -> void:
	var sh := _landed_ship()
	var inn := await _insides(sh)
	if not check(inn != null and inn.ok, "the ship has insides"):
		return
	var c := _world()
	c.world = c
	var n := _npc(c, Vector3(500, 0, 0))
	n.disembark(sh)
	var door := sh.to_global(Vector3(0, inn.sill, inn.z_aft - 2.2))
	check(n.global_position.distance_to(door) < 0.5, "it starts inside, at the door")
	for i in 900:
		n._walk_ramp(0.05)
		if n.has_meta("disembarked"):
			break
	check(n.has_meta("disembarked"), "it gets down")
	check(n._off == 0 and n.off_ship == null, "and is the planet's again")
	check(not n.has_meta("disembarking"), "no longer on the ramp")
	var ends := n._ramp_ends(sh)
	check(n.global_position.distance_to(sh.to_global(ends[3])) < 0.5, "at the ramp's foot (a step past)")


func _sees_none(_a: Vector3, _b: Vector3) -> bool:
	return true


func _sees_all(_a: Vector3, _b: Vector3) -> bool:
	return false


## A formation: the nearest cover is beside an ally's - the one further round the foe is taken instead (and without the
## ally, the nearest).
var _covers: Array = []


func _at_covers(_a: Vector3, b: Vector3) -> bool:
	for c: Vector3 in _covers:
		if b.distance_to(c + Vector3.UP * 1.3) < 0.3:
			return true
	return false


func test_cover_spreads_round_the_foe() -> void:
	var up := Vector3.UP
	var foe := Vector3(-15, 0, 0)
	_covers = [Vector3(8, 0, 0), Vector3(0, 0, 12)]
	var alone := TACT.pick_cover(_covers, Vector3(6, 0, 4), foe, up, Callable(self, "_at_covers"))
	check(not alone.is_empty() and alone["pos"] == Vector3(8, 0, 0), "alone: the nearest (%s)" % str(alone.get("pos")))
	var cv := TACT.pick_cover(_covers, Vector3(6, 0, 4), foe, up, Callable(self, "_at_covers"), 18.0, 0.0, [Vector3(8, 0, 0.6)])
	check(not cv.is_empty() and cv["pos"] == Vector3(0, 0, 12), "an ally there: the one round the foe (%s)" % str(cv.get("pos")))


## A foe gone behind cover isn't forgotten: the band presses in on where it was last seen, on two sides, by bounds - one
## moving while the other holds.
func test_lost_foe_is_pressed_from_angles() -> void:
	var c := _world()
	var foe := _npc(c, Vector3(-15, 0, 0), "guard")
	var a := _npc(c, Vector3(10, 0, 4), "pirate", "b9")
	var b := _npc(c, Vector3(10, 0, -4), "pirate", "b9")
	for n in [a, b]:
		n.set_meta("band_mode", "camp")
		n.set_meta("tac_blocked", Callable(self, "_sees_all"))
		n.set_meta("tac_cands", [])
		_tick(n, [foe])
	check(TACT.st_of(a).get("target") == foe, "seen: the foe's its target")
	for n in [a, b]:   # (the foe gone behind cover - long past RECALL)
		n.set_meta("tac_blocked", Callable(self, "_sees_none"))
		TACT.st_of(n)["seen_t"] = TACT.now() - 10.0
		TACT.st_of(n)["think"] = 0.0
		TACT.act(n, 0.1, [foe])
	var sa := TACT.st_of(a)
	var sb := TACT.st_of(b)
	check(sa["mode"] == "press" and sb["mode"] == "press", "not forgotten - pressed in on (%s, %s)" % [sa["mode"], sb["mode"]])
	check(bool(sa["press_move"]) != bool(sb["press_move"]), "one moves while the other covers it")
	var mover: CosmosNpc = a if sa["press_move"] else b
	var g: Vector3 = TACT.st_of(mover)["goal"]
	check(g.distance_to(Vector3(-15, 0, 0)) < mover.global_position.distance_to(Vector3(-15, 0, 0)) - 3.0, "the mover closes in (%s)" % str(g))
	var line := (Vector3(10, 0, 0) - Vector3(-15, 0, 0)).normalized()
	var off := ((g - Vector3(-15, 0, 0)).normalized()).angle_to(line)
	check(off > deg_to_rad(25.0), "...at an angle off the straight line (%.0f deg)" % rad_to_deg(off))
	var it := TACT.act(mover, 0.1, [foe])
	check(it["mode"] == "press" and not it["fire"] and (it["move"] as Vector3).length() > 0.1, "it moves carefully, not firing blind")


func test_grenade_at_a_hidden_foe() -> void:
	var c := _world()
	var foe := _npc(c, Vector3(-12, 0, 0), "guard")
	var a := _npc(c, Vector3(6, 0, 4), "pirate", "b8")
	var b := _npc(c, Vector3(6, 0, -4), "pirate", "b8")
	for n in [a, b]:
		n.set_meta("band_mode", "camp")
		n.set_meta("tac_blocked", Callable(self, "_sees_all"))
		n.set_meta("tac_cands", [])
		_tick(n, [foe])
	var sa := TACT.st_of(a)
	sa["mode"] = "cover"
	check(not TACT._nade_wanted(a, sa, 1000.0, c, Vector3.UP), "seen now: shot at, not bombed")
	var gs := TACT.group_state(c, TACT.gid_of(a))
	sa["seen_t"] = TACT.now() - 10.0
	gs["lk_t"] = TACT.now() - 5.0
	check(TACT._nade_wanted(a, sa, 1000.0, c, Vector3.UP), "hidden behind cover a while: a grenade at where it was last seen")
	b.global_position = Vector3(-10, 0, 1)
	check(not TACT._nade_wanted(a, sa, 1000.0, c, Vector3.UP), "...never onto one of its own")
	b.global_position = Vector3(6, 0, -4)
	TACT._nade_start(a, sa, c)
	check(sa.has("nade") and int(a.get_meta("nades")) == TACT.NADES - 1, "thrown: one fewer")
	var sb := TACT.st_of(b)
	sb["mode"] = "cover"
	sb["seen_t"] = TACT.now() - 10.0
	check(not TACT._nade_wanted(b, sb, 1000.0, c, Vector3.UP), "one thrower a group at a time")
	gs["nade_t"] = 0.0
	b.set_meta("nades", 0)
	check(not TACT._nade_wanted(b, sb, 1000.0, c, Vector3.UP), "none left: none thrown")


func test_kept_points_move_with_the_world() -> void:
	var pl := Node3D.new()
	tree.root.add_child(pl)
	_nodes.append(pl)
	var st := {"goal": Vector3(10, 0, 0), "cover": Vector3(0, 0, 5), "lk": Vector3.INF, "nade": {"at": Vector3(1, 0, 0)}}
	TACT.rebase(st, TACT.POS_KEYS, pl)   # (the first: just remembers the frame)
	check(st["goal"] == Vector3(10, 0, 0), "first sight: nothing moved")
	pl.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(100, 0, 0))   # (the world on in its orbit, turned)
	TACT.rebase(st, TACT.POS_KEYS, pl)
	var want: Vector3 = pl.global_transform * Vector3(10, 0, 0)
	check((st["goal"] as Vector3).distance_to(want) < 0.001, "the goal carried with the ground (%s)" % st["goal"])
	check((st["cover"] as Vector3).distance_to(pl.global_transform * Vector3(0, 0, 5)) < 0.001, "...the cover too")
	check((st["nade"]["at"] as Vector3).distance_to(pl.global_transform * Vector3(1, 0, 0)) < 0.001, "...and where a grenade goes")
	check(st["lk"] == Vector3.INF, "none kept: left alone")
