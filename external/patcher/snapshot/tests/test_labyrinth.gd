extends TestCase
## The Labyrinth (Amnissos, the starting world): a maze (CosmosDungeon.maze_layout) in a mountain behind a great cave
## mouth (PlanetShape._make_labyrinth), on the planet map once found, its dead deadly, the Minotaur at its heart - who
## yields when nearly beaten, and pays (Cosmos.minotaur_yields).


func test_a_maze_of_dead_ends() -> void:
	var L := CosmosDungeon.layout(4242, true)
	var n: int = L["n"]
	var depth: Dictionary = L["depth"]
	var parent: Dictionary = L["parent"]
	var places := n * n - 8   # (the hall's block: the eight places round it rock)
	check_eq(depth.size(), places, "every stretch of it reachable")
	check_eq(parent.size(), places - 1, "each by one way only (a tree: no loops)")
	var links := {}
	for c in parent:
		links[c] = int(links.get(c, 0)) + 1
		links[parent[c]] = int(links.get(parent[c], 0)) + 1
	var ends := 0
	for c in depth:
		if int(links.get(c, 0)) == 1 and c != L["start_c"] and c != L["hall"]:
			ends += 1
	check(ends >= 8, "dead ends all through it (%d)" % ends)
	check_eq(int(links.get(L["hall"], 0)), 1, "one way into the hall at its heart")
	check_eq(L["deepest"], L["hall"], "its heart the deepest place")
	check(int(depth[L["hall"]]) >= n, "a long way in (%d stretches)" % int(depth[L["hall"]]))
	var r: Rect2 = L["rects"][L["hall"]]
	check(r.size.x >= 50.0, "the hall an arena (%.1f m)" % r.size.x)
	for c in L["rects"]:   # (nothing of the maze in it)
		if c != L["hall"]:
			check(not (L["rects"][c] as Rect2).grow(2.0).intersects(r), "%s clear of the hall" % c)
	var bx := CosmosDungeon.boxes_of(4242, true)
	check_eq(bx.size(), places + parent.size() + 1, "carved: its stretches, the ways between, one doorway")
	check((bx[0] as AABB).size.y >= CosmosDungeon.MAZE_H, "its ceiling high (%.1f m)" % (bx[0] as AABB).size.y)
	check(CosmosDungeon.MAZE_CELL - CosmosDungeon.MAZE_WAY >= 12.0, "long passages between its meeting places")
	check(CosmosDungeon.MAZE_GAP >= 5.0, "wide passages (%.1f m)" % CosmosDungeon.MAZE_GAP)
	var loot: Array = L["loot"]
	check(loot.size() >= 4, "treasure rooms (%d)" % loot.size())
	check(loot.all(func(c): return int(links.get(c, 0)) == 1), "each at a dead end")
	check(loot.all(func(c): return (L["rects"][c] as Rect2).size.x >= CosmosDungeon.MAZE_ROOM - 0.1), "each a room, wide")


func test_torches_on_its_walls() -> void:
	for st in ["labyrinth", "dungeon"]:
		var out := DungeonLook.make(st, 4242, {"doorway_width": CosmosDungeon.MAZE_GAP, "corridor_width": CosmosDungeon.MAZE_GAP} if st == "labyrinth" else {})
		var lights: Array = out["lights"]
		var solids: Array = out["solids"]
		var floating := 0
		for l: Vector3 in lights:
			var on := false
			for b: AABB in solids:
				if b.grow(0.7).has_point(l) and b.size.y > 2.0:
					on = true
					break
			if not on:
				floating += 1
		check(lights.size() > 0 and floating == 0, "%s: every torch on a wall (%d of %d not)" % [st, floating, lights.size()])
		if st == "labyrinth":
			check(lights.size() >= CosmosDungeon.MAZE * CosmosDungeon.MAZE - 8, "the Labyrinth lit all through (%d torches)" % lights.size())
			var th: Dictionary = out["throne"]
			check(not th.is_empty(), "the Minotaur's throne in its hall")
			if not th.is_empty():
				var hr: Rect2 = CosmosDungeon.layout(4242, true)["rects"][CosmosDungeon.layout(4242, true)["hall"]]
				check(hr.has_point(Vector2(th["at"].x, th["at"].z)), "on its floor")
				check(float(th["seat_h"]) > 2.0, "its seat up on its dais (%.1f m)" % float(th["seat_h"]))
			check_eq((out["chests"] as Array).size(), (CosmosDungeon.layout(4242, true)["loot"] as Array).size(), "a chest in each treasure room")


func test_the_labyrinth_and_its_master() -> void:
	Galaxy.current_system = Galaxy.HOME
	var c: Cosmos = load(Cosmos.SCENE).instantiate()
	tree.root.add_child(c)
	var t0 := Time.get_ticks_msec()
	while not c.build_settled() and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
	c.dry_run = true
	var pl: CosmosPlanet = null
	for p: CosmosPlanet in c.planets:
		if str(p.rec.get("name", "")) == "Amnissos":
			pl = p
	check(pl != null, "Amnissos")
	if pl == null:
		c.queue_free()
		return
	t0 = Time.get_ticks_msec()
	while not pl.caves_ready and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
	var site := {}
	for e in c.dungeons_of(pl):
		if e[0].get("labyrinth", false):
			site = e[0]
	check(not site.is_empty(), "the Labyrinth on the starting world")
	if site.is_empty():
		c.queue_free()
		return
	CosmosGame.extra.erase("labyrinth_found")
	CosmosGame.extra.erase("minotaur_beaten")
	var dg: Dictionary = site["dungeon"]
	var sh := pl.shape
	var xf: Transform3D = dg["frame"]
	var L := CosmosDungeon.layout(int(site["seed"]), true)
	var hr: Rect2 = L["rects"][L["hall"]]
	var mid := xf * Vector3(hr.get_center().x, 2.0, hr.get_center().y)
	var over := sh.height(mid.normalized()) - (mid.length() - pl.radius)
	check(over > CosmosDungeon.H, "in the mountain: %.0f m of rock over its heart (no seeing its plan from above)" % over)
	var mouth: Vector3 = dg["mouth"]
	var way: Vector3 = dg["way"]
	check(sh.density(mouth + way * 6.0 + mouth.normalized() * 4.0) > 0.0, "a great cave mouth at the mountain's foot")
	var foot_h := mouth.length() - pl.radius
	var cliff := sh.height((mouth + way * 22.0).normalized()) - foot_h
	check(cliff > 60.0, "a cliff over it (%.0f m)" % cliff)
	var arch := 0.0
	for k in 60:   # (its mouth up the cliff: air in the face from the floor up)
		if sh.density(mouth + way * 8.0 + mouth.normalized() * (1.5 + k * 2.0)) > 0.0:
			arch = 1.5 + k * 2.0
		else:
			break
	for x: float in [-22.0, -14.0, -6.0]:   # (the meadow before it whole: the dome's air stops at the cliff's foot - no floor dug under the grass)
		var g := (mouth + way * x).normalized()
		var under := g * (pl.radius + sh.height(g) - 0.5)
		check(sh.density(under) <= 0.0, "rock under the meadow %.0f m before its mouth" % -x)
	var cut: Vector4 = sh.lab_cave.get("cut", Vector4.ZERO)
	check(cut != Vector4.ZERO, "its mouth's clip plane (the air's, the shader's, the voxels' - PlanetShape.lab_clip)")
	var film := 0
	for i in 21:   # (no film of air under the meadow's edge before its clip: too thin to mesh - holes seen through)
		for j in 9:
			var g := (mouth + way * (-2.0 + i * 0.25) + way.cross(mouth.normalized()) * (-8.0 + j * 2.0)).normalized()
			for dd: float in [0.1, 0.3, 0.6]:
				var p := g * (pl.radius + sh.height(g) - dd)
				if p.dot(Vector3(cut.x, cut.y, cut.z)) < cut.w and sh.cav.air(p) > 0.0:
					film += 1
	check_eq(film, 0, "no air under the meadow's edge before its clip")
	check(arch > cliff * 0.45, "its mouth from the floor more than half way up the cliff (%.0f m of %.0f)" % [arch, cliff])   # (its dome LAB_LOW of what the mountain holds)
	check(absf(((dg["door_at"] as Vector3).length() - pl.radius) - foot_h) < 3.0, "the maze's floor the cavern's - the foot's level")
	var caverns := sh.caves.filter(func(cv): return cv.get("labyrinth", false))
	check_eq(caverns.size(), 1, "its great cavern")
	if not caverns.is_empty():
		var g: Array = caverns[0].get("giants", [0, 0])
		check(int(g[0]) >= 10 and int(g[1]) >= 20, "stalagmites (%d) and stalactites (%d), giant" % [g[0], g[1]])
		check(int(g[2]) >= 3 if g.size() > 2 else false, "great stalactites down almost to its floor (%s)" % [g])
		var H: Dictionary = caverns[0]["hall"]
		var full := float(H["top"]) - float(H["hf"]) - PlanetShape.LAB_COVER - PlanetShape.LAB_MID - 4.0
		check(not sh.lab_cave.is_empty() and absf(float(sh.lab_cave["rv"]) - full * PlanetShape.LAB_LOW) < 0.5 and float(sh.lab_cave["rv"]) > 30.0,
			"its dome high, LAB_LOW of what the mountain holds (%.0f m)" % float(sh.lab_cave.get("rv", 0.0)))
		var LR: GDScript = load("res://scripts/world/space/labyrinth_regrow.gd")
		check(not LR._stale(sh), "made the way it's made now: not grown again")
		var GW: GDScript = load("res://scripts/world/looks/glowworm_look.gd")
		var P: Dictionary = GW.plan(sh.cav, H, pl.radius, int(caverns[0]["seed"]))
		check(int(P["n"]) > 250, "glow-worms on its roof (%d)" % int(P["n"]))
		var thr: PackedFloat32Array = P["threads"]
		var half := float(H["hf"]) + (float(H["mid"]) + float(H["rv"])) * 0.5
		var low := INF
		for i in range(0, thr.size(), 12):   # (a thread's lowest point: its middle less half its length - its y axis)
			var o := Vector3(thr[i + 3], thr[i + 7], thr[i + 11])
			var ax := Vector3(thr[i + 1], thr[i + 5], thr[i + 9])
			low = minf(low, (o - ax * 0.5).length() - pl.radius)
		check(low > half - 1.0, "their threads down to half its height at most (lowest %.1f m, half %.1f m)" % [low, half])
		check((P["lights"] as Array).size() >= 3, "their light on its roof")
	check(c.dungeons_of(pl).all(func(e): return not (e[0].get("cave", {}) as Dictionary).get("labyrinth", false)), "not a cave of the dead of its own")
	check(not c.labyrinth_found(pl), "not on the maps till found")
	c._dungeon_mouths(pl, mouth)
	check(c.labyrinth_found(pl), "found when you come to its mouth")
	var key := c._chest_key(pl, site)
	for k in patience(400):
		c._dungeon_life(pl, mouth)
		if c._dungeon_live.has(key) and c._dungeon_live[key]["woke"]:
			break
		await tree.process_frame
	var d: CosmosDungeon = c._dungeon_live[key]["node"] if c._dungeon_live.has(key) else null
	check(d != null and d.built and d.maze, "built in the mountain as you come near")
	if d == null:
		c.queue_free()
		return
	var foes := c.npcs.filter(func(x): return is_instance_valid(x) and x.get("dungeon") == d)
	check(foes.any(func(x): return x.role == "skeleton"), "skeletons in its passages")
	check(foes.size() >= 10 and foes.size() <= Cosmos.LABYRINTH_FOES + 1 + CosmosDungeon.MAZE_ROOMS * 4, "peopled (%d)" % foes.size())
	var lw := d.walk()
	check(lw != null and lw.chests.size() >= 4, "its treasure rooms' chests")
	var dl := d.to_local(pl.to_global(dg["door_at"]))
	check(dl.distance_to(d.exit_at) < 1.0, "its doorway where its passage in meets it (%.1f m off)" % dl.distance_to(d.exit_at))
	if lw:
		var L2 := CosmosDungeon.layout(int(site["seed"]), true)
		var r0: Rect2 = L2["rects"][L2["start_c"]]
		for k in 12:   # (walked in from its doorway: the thread laid behind, the places charted)
			lw.follow(Vector3(r0.position.x + 0.5 + k * 1.0, 0.5, r0.get_center().y), 0.4)
		check(lw.thread.size() >= 10, "Ariadne's thread behind you (%d points)" % lw.thread.size())
		check(lw.seen.has(L2["start_c"]), "where you've been charted")
		check(not (CosmosGame.extra.get("labyrinth_seen", {}) as Dictionary).is_empty(), "the chart kept in the save")
		check(lw.seen.size() < CosmosDungeon.MAZE * CosmosDungeon.MAZE, "the rest still unknown")
	check(foes.all(func(x): return x.dmg_k > 2.0), "deadly: its dead hit hard")
	var mm := foes.filter(func(x): return x.role == "minotaur")
	check_eq(mm.size(), 1, "the Minotaur")
	if mm.is_empty():
		c.queue_free()
		return
	var m: CosmosNpc = mm[0]
	var hl := d.to_local(m.global_position)
	check(hr.grow(0.5).has_point(Vector2(hl.x, hl.z)), "in the hall at its heart")
	_the_minotaur_fights(d, m, hr)
	var cr0: int = CosmosGame.data.credits
	m.hurt(m.max_hp * 0.5, Vector3.ZERO)
	check(not m.yielded and not m.dead, "half beaten: he fights on")
	m.hurt(m.max_hp, Vector3.ZERO)
	check(m.yielded and not m.dead, "nearly beaten: he yields - not slain")
	check(CosmosGame.data.credits >= cr0 + Cosmos.MINOTAUR_DRACHMAS, "and pays: %d drachmas" % (CosmosGame.data.credits - cr0))
	check(c.minotaur_beaten(pl), "kept in the save")
	var hp := m.hp
	m.hurt(500.0, Vector3.ZERO)
	check_eq(m.hp, hp, "no more fighting once he's yielded")
	CosmosGame.extra.erase("minotaur_beaten")
	CosmosGame.extra.erase("labyrinth_found")
	CosmosGame.extra.erase("labyrinth_seen")
	c.queue_free()
	await tree.process_frame


## The Minotaur's own fight (MinotaurFight), stepped by hand against a stand-in for you (its health counted): on his
## throne he waits till you're in his hall, then rises; at range he leaps at you - up in an arc, down near where you
## stood, the slam hurting you, kept in the maze's solids; close, his labrys's blow lands on its hit frame.
func _the_minotaur_fights(d: CosmosDungeon, m: CosmosNpc, hall: Rect2) -> void:
	var mf: GDScript = load("res://scripts/world/life/minotaur_fight.gd")
	var you := Node3D.new()
	you.set_script(_stand_in())
	d.get_parent().add_child(you)
	m.set_process(false)   # (stepped here, not by his own frame)
	var dt := 1.0 / 30.0
	var on_throne := m.has_meta("throne")
	var far := Vector3(hall.get_center().x, 0.0, hall.get_center().y)
	var ml := d.to_local(m.global_position)
	if Vector2(far.x - ml.x, far.z - ml.z).length() < 12.0:   # (he stands in the middle: you a way off it)
		far += Vector3(0.0, 0.0, 14.0 if far.z + 14.0 < hall.end.y else -14.0)
	far.y = d.floor_top(far + Vector3(0, 0.6, 0))
	var step := func() -> void:
		var tl := d.to_local(m.global_position)
		var to := d.to_local(you.global_position) - tl
		to.y = 0.0
		mf.step(m, dt, you, to, to.length())
	if on_throne:
		you.global_position = d.to_global(d.exit_at)   # (still in the passages: he waits)
		step.call()
		check(m.has_meta("throne"), "on his throne while you're out of his hall")
		you.global_position = d.to_global(far)
		step.call()
		check(not m.has_meta("throne") and str(m.get_meta("mino", {}).get("do", "")) == "rise", "you in his hall: he rises")
		for k in int(mf.RISE_N) + 4:
			step.call()
		check(not m.has_meta("mino"), "up, and fighting")
	you.global_position = d.to_global(far)
	var start := d.to_local(m.global_position)
	var gap := Vector2(far.x - start.x, far.z - start.z).length()
	check(gap >= mf.LEAP_MIN and gap <= mf.LEAP_MAX, "you at a leap's range (%.1f m)" % gap)
	var hp0: float = you.hp
	check(mf._leap(m, you), "he leaps at you")
	var top := 0.0
	var solid := 0.0
	for k in 150:
		step.call()
		var l := d.to_local(m.global_position)
		top = maxf(top, l.y - start.y)
		solid = maxf(solid, d.push(l + Vector3(0, 0.3, 0), 0.3).length())
		if not m.has_meta("mino"):
			break
	var at := d.to_local(m.global_position)
	var off := Vector2(at.x - far.x, at.z - far.z).length()
	check(not m.has_meta("mino"), "the leap done")
	check(top > 1.5, "up through the air (%.1f m over where he left)" % top)
	check(off < mf.LEAP_SHORT + 1.5, "down near where you stood (%.1f m off)" % off)
	check(solid < 0.05, "kept out of the maze's solids (%.2f m in at most)" % solid)
	check(you.hp < hp0 - 20.0, "the slam hurts (%.0f)" % (hp0 - you.hp))
	# (close: a blow, landing on its hit frame)
	var f := m.global_basis * Vector3(0, 0, -2.0)
	you.global_position = m.global_position + f
	m._fire = 0.0
	var hp1: float = you.hp
	step.call()
	var blow := str(m.get_meta("mino", {}).get("clip", ""))
	check(mf.BLOWS.has(blow), "close: he swings his labrys (%s)" % blow)
	var hit_at := -1
	for k in 60:
		step.call()
		you.global_position = m.global_position + m.global_basis * Vector3(0, 0, -2.0)
		if hit_at < 0 and you.hp < hp1:
			hit_at = k + 1
		if not m.has_meta("mino"):
			break
	check(hit_at > 0 and absi(hit_at - int(mf.BLOWS.get(blow, [0, 0])[1])) <= 1, "the blow lands on its hit frame (%d)" % hit_at)
	m.set_process(true)
	you.queue_free()


static func _stand_in() -> GDScript:
	var s := GDScript.new()
	s.source_code = "extends Node3D\nvar hp := 1000.0\nvar downed := false\nfunc hurt(dmg: float, _from: Variant = null) -> void:\n\thp -= dmg\nfunc up() -> Vector3:\n\treturn global_basis.y\n"
	s.reload()
	return s
