extends TestCase
## The Labyrinth (Amnissos, the starting world): a maze (CosmosDungeon.maze_layout) in a mountain behind a great cave
## mouth (PlanetShape._make_labyrinth), on the planet map once found, its dead deadly, the Minotaur at its heart - who
## yields when nearly beaten, and pays (Cosmos.minotaur_yields).


func test_a_maze_of_dead_ends() -> void:
	var L := CosmosDungeon.layout(4242, true)
	var n: int = L["n"]
	var depth: Dictionary = L["depth"]
	var parent: Dictionary = L["parent"]
	check_eq(depth.size(), n * n, "every stretch of it reachable")
	check_eq(parent.size(), n * n - 1, "each by one way only (a tree: no loops)")
	var links := {}
	for c in parent:
		links[c] = int(links.get(c, 0)) + 1
		links[parent[c]] = int(links.get(parent[c], 0)) + 1
	var ends := 0
	for c in depth:
		if int(links.get(c, 0)) == 1 and c != L["start_c"] and c != L["hall"]:
			ends += 1
	check(ends >= 12, "dead ends all through it (%d)" % ends)
	check_eq(int(links.get(L["hall"], 0)), 1, "one way into the hall at its heart")
	check_eq(L["deepest"], L["hall"], "its heart the deepest place")
	check(int(depth[L["hall"]]) >= n, "a long way in (%d stretches)" % int(depth[L["hall"]]))
	var r: Rect2 = L["rects"][L["hall"]]
	check(r.size.x > CosmosDungeon.MAZE_WAY * 2.0, "the hall wide (%.1f m)" % r.size.x)
	var bx := CosmosDungeon.boxes_of(4242, true)
	check_eq(bx.size(), n * n + parent.size() + 1, "carved: its stretches, the ways between, one doorway")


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
	check(sh.density(mouth + (dg["way"] as Vector3) * 6.0 + mouth.normalized() * 4.0) > 0.0, "a great cave mouth in the slope")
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
	check(foes.size() >= 10 and foes.size() <= Cosmos.LABYRINTH_FOES + 1, "peopled (%d)" % foes.size())
	check(foes.all(func(x): return x.dmg_k > 2.0), "deadly: its dead hit hard")
	var mm := foes.filter(func(x): return x.role == "minotaur")
	check_eq(mm.size(), 1, "the Minotaur")
	if mm.is_empty():
		c.queue_free()
		return
	var m: CosmosNpc = mm[0]
	var hl := d.to_local(m.global_position)
	check(hr.grow(0.5).has_point(Vector2(hl.x, hl.z)), "in the hall at its heart")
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
	c.queue_free()
	await tree.process_frame
