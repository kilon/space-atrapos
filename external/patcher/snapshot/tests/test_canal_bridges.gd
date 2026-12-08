extends TestCase
## Walking over a Minoan city's canal bridges (TownCanal._bridge: a deck rising in ramps from the quays, level over
## the water - its Prism the floor; its parapets solid): you, walking (and running) across every bridge of the city,
## from quay to quay - at its middle and near each parapet, square across and at a slant into the parapets, jumping
## as you go - never drop through its deck.


## The ways across: [off the middle (m), slant (m along the canal end to end), jumping].
const WAYS := [[0.0, 0.0, false], [-0.9, 0.0, false], [0.9, 0.0, false], [0.0, 2.4, false], [0.0, -2.4, false],
	[0.0, 0.0, true], [-0.8, 1.6, true], [0.8, -1.6, true], [-0.8, 1.6, false], [0.8, -1.6, false]]


func _frames(n: int) -> void:
	for i in n:
		await tree.process_frame


func _cosmos(sid := "") -> Cosmos:
	Galaxy.current_system = Galaxy.HOME if sid == "" else sid
	var c: Cosmos = load(Cosmos.SCENE).instantiate()
	tree.root.add_child(c)
	var t0 := Time.get_ticks_msec()
	while not c.build_settled() and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
	return c


func test_walk_over_every_bridge() -> void:
	await _walk_bridges("")


## An ice world's city (its canals frozen): the same.
func test_walk_over_every_bridge_on_ice() -> void:
	await _walk_bridges("klotho")


func _walk_bridges(sid: String) -> void:
	var c := await _cosmos(sid)
	var pl: CosmosPlanet = null
	var site: Dictionary = {}
	for p: CosmosPlanet in c.planets:
		for s: Dictionary in p.towns:
			if str(s.get("empire", "")) == "minoa" and str(s.get("kind", "")) == "city":
				pl = p
				site = s
				break
		if pl:
			break
	check(pl != null, "a Minoan city in the home system")
	if pl == null:
		c.queue_free()
		await _frames(3)
		return
	var fr: Transform3D = CosmosTown.frame(site, pl.radius)
	c.call("_set_down_on_world", str(pl.rec.get("name", "")), [ (fr * Vector3(0, 2, 0)).x, (fr * Vector3(0, 2, 0)).y, (fr * Vector3(0, 2, 0)).z ])
	var w: CosmosWalker = c.walker
	var t0 := Time.get_ticks_msec()
	var town: CosmosTown = null
	while Time.get_ticks_msec() - t0 < patience(120000):
		await tree.process_frame
		town = c.town_at(pl, w.global_position) if w else null
		if town and town.built and CosmosPlanet.tasks == 0:
			break
	check(town != null and town.built, "the city built round you")
	if town == null or not town.built:
		c.queue_free()
		await _frames(3)
		return
	var cns: Array = TownCanal.plan("city", "minoa", int(site["seed"]), pl.shape.water != null)
	var falls: Array = []
	var crossings := 0
	for ci in cns.size():
		var cn: Dictionary = cns[ci]
		var S := float(cn["hw"]) + TownCanal.WALL + TownCanal._ramp(cn)
		for m: float in cn["bridges"]:
			for way: Array in WAYS:
				var u: float = way[0]
				var slant: float = way[1]   # (across at a slant: this many m along the canal from one end to the other)
				var hop: bool = way[2]
				for run: bool in [false, true]:
					for sd: float in [-1.0, 1.0]:
						var a: Vector3 = TownCanal.at(cn, m + u - slant * 0.5, float(cn["c"]) - sd * (S + 1.2))
						var b: Vector3 = TownCanal.at(cn, m + u + slant * 0.5, float(cn["c"]) + sd * (S + 1.2))
						var start := pl.to_local(town.to_global(Vector3(a.x, 0.3, a.z)))
						w.velocity = Vector3.ZERO
						w.global_position = pl.to_global(start.normalized() * (pl.radius + w.floor_at(start) + 0.05))
						var ga := town.to_global(Vector3(a.x, 0.0, a.z))
						var gb := town.to_global(Vector3(b.x, 0.0, b.z))
						var up := (w.global_position - pl.global_position).normalized()
						var f := (gb - ga)
						f = (f - up * f.dot(up)).normalized()
						w.heading = f
						w.facing = f
						w.global_basis = Basis.looking_at(f, up)
						if w.cosmos and w.cosmos.cam:
							w.cosmos.cam.global_basis = w.global_basis
						w.drive = {"move": Vector2(0, 1), "run": run}
						crossings += 1
						var lowest := INF
						for i in 240:
							if hop:   # (jumping as it goes: one every half second)
								w.drive["jump"] = i % 15 == 0
							w._process(1.0 / 30.0)
							var tl := town.to_local(w.global_position)
							var k := (tl - TownCanal.at(cn, m + u, float(cn["c"]))).dot((TownCanal.at(cn, 0.0, 1.0) - TownCanal.at(cn, 0.0, 0.0)).normalized())
							var along := (tl - TownCanal.at(cn, m, float(cn["c"]))).dot((TownCanal.at(cn, 1.0, 0.0) - TownCanal.at(cn, 0.0, 0.0)).normalized())
							if hop and absf(along) > 1.3:
								break   # (over its side - a jump clears the parapets: into the canal under it, not through its deck)
							if absf(k) < S - 0.2 and absf(along) < (1.0 if hop else 1.3):   # (walking: its whole width; jumping: between its parapets - a jump (1.6 m up) clears their 0.62 m, over the side)   # (on the deck between its parapets (2.6 m wide, 0.24 each): a slant may take you off its side - a ramp has none)
								var deck_at: float = town.floor_top(Vector3(tl.x, 3.0, tl.z))
								if tl.y < deck_at - 0.5:
									falls.append("canal %d bridge %.0f u %.1f slant %.1f%s %s %s: k %.2f along %.2f at %.2f, deck %.2f" % [ci, m, u, slant, " hop" if hop else "", "run" if run else "walk", "+" if sd > 0 else "-", k, along, tl.y, deck_at])
									break
							if (town.to_global(Vector3(tl.x, 0, tl.z)) - gb).length() < 0.6:
								break
						w.drive = {}
	check(crossings > 20, "crossings walked (%d)" % crossings)
	check(falls.is_empty(), "never through a bridge's deck: %d falls %s" % [falls.size(), falls.slice(0, 8)])
	c.queue_free()
	await _frames(3)
