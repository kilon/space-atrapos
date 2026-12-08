extends TestCase
## The flight HUD's minimap (scripts/world/player/flight_minimap.gd): made under the 2D HUD by the
## cosmos HUD, shown in flight in the toolbar's place (the toolbar hidden, its keys still the ship's),
## hidden on foot with the toolbar back; what's known placed on it, the fog kept.


func _minimap(c: Node) -> Control:
	return c.hud2d.get_node_or_null("FlightMinimap") as Control


func test_minimap_in_flight_toolbar_on_foot() -> void:
	var old_system := Galaxy.current_system
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)
	Cosmos.arrive_from = ""
	Galaxy.current_system = "atrapos"
	var was_charted := Galaxy.charted.has("atrapos")
	var c: Cosmos = load(Cosmos.SCENE).instantiate()
	tree.root.add_child(c)
	var t0 := Time.get_ticks_msec()
	while not c.build_settled() and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
	c.dry_run = true
	var bar: Control = c.hud2d.toolbar
	t0 = Time.get_ticks_msec()
	while (_minimap(c) == null or not _minimap(c).visible) and Time.get_ticks_msec() - t0 < patience(3000):
		await tree.process_frame
	var mm := _minimap(c)
	check(mm != null, "the minimap made under the 2D HUD")
	if mm == null:
		c.queue_free()
		return
	check(mm.visible and not bar.visible, "in flight: the minimap shown, the toolbar away")
	check(bar.get_meta("flight_keys", false), "the toolbar's keys still the ship's in flight")
	check(mm.get_script().get_global_name() == "", "no class_name: it hot-reloads")
	# The fog: uncharted, only what's known - charted, every world and station.
	Galaxy.charted.erase("atrapos")
	mm.call("_gather")
	var fogged: int = mm.contacts().filter(func(k): return k[1] in ["planet", "moon", "gas"]).size()
	Galaxy.charted["atrapos"] = true
	mm.call("_gather")
	var all: Array = mm.contacts()
	var worlds: int = all.filter(func(k): return k[1] in ["planet", "moon", "gas"]).size()
	check(worlds == c.planets.size(), "charted: every world on it (%d of %d)" % [worlds, c.planets.size()])
	check(fogged <= worlds, "uncharted: no more than the known (%d)" % fogged)
	check(all.any(func(k): return k[1] == "star"), "the star marked")
	check(all.filter(func(k): return k[1] == "station").size() == c.stations.size(), "the stations on it")
	# At the system's range every world sits on the disc, inside the minimap's box.
	mm.cycle(LEVELS_SYSTEM)
	mm.shown_range = mm.call("_range_of", mm.level)
	var box := Rect2(Vector2.ZERO, mm.size).grow(4.0)
	var on: Array = mm.contacts().filter(func(k): return k[1] in ["planet", "gas"])
	check(not on.is_empty() and on.all(func(k): return k[3] and box.has_point(k[2])), "the system's scale: the worlds on the disc")
	check(not mm.get("_orbits").is_empty(), "the system's scale: the orbits worked out")
	mm.queue_redraw()
	await tree.process_frame
	# Heights: in your ship's own frame - above your wings a stem up, below one down, eased so small ones read.
	var sb: Basis = c.ship.global_basis.orthonormalized()
	var sp: Vector3 = c.ship.global_position
	mm.shown_range = 5000.0
	var up_pr: Array = mm.project(sp - sb.z * 1000.0 + sb.y * 300.0)
	var dn_pr: Array = mm.project(sp - sb.z * 1000.0 - sb.y * 300.0)
	check((up_pr[1] as Vector2).y < (up_pr[0] as Vector2).y and (dn_pr[1] as Vector2).y > (dn_pr[0] as Vector2).y, "above you a stem up, below a stem down")
	check(absf(float(mm.stem(300.0))) > 20.0 and absf(float(mm.stem(1.0e7))) <= mm.HMAX + 0.01, "a 300 m height reads (%.0f px), none past the most" % mm.stem(300.0))
	check((up_pr[0] as Vector2).y < mm.call("_centre").y, "ahead of your nose: up the disc")
	# Enemies: always on it - one beyond the range shown sits at the rim, and Auto widens to hold it.
	var foe: Node3D = null
	for x in c.npc_ships:
		if is_instance_valid(x) and not x.dead:
			foe = x
			break
	if foe:
		var was_hostile: bool = foe.hostile
		foe.hostile = true
		foe.global_position = sp - sb.z * 12000.0
		mm.mode = 0
		mm.call("_gather")
		mm.level = 0
		var seen: Array = mm.get("_contacts").filter(func(k): return k[0] == foe)
		check(not seen.is_empty() and bool(seen[0][5]), "an enemy in sensor range: kept at the rim when out of range")
		mm.mode = -1
		mm.call("_gather")
		check(mm.level >= 1, "Auto: the range widened to hold the enemy (level %d)" % mm.level)
		foe.hostile = was_hostile
	# On foot: the minimap away, the toolbar back.
	var gi := -1
	for i in c.planets.size():
		if c.planets[i].shape.kind != "gas":
			gi = i
			break
	c.warp_to(gi, 40.0, 0.0, 0.0, c.land_up(gi))
	c.land()
	for k in 200:
		c.ship._process(1.0 / 30.0)
	c.disembark()
	t0 = Time.get_ticks_msec()
	while (mm.visible or not bar.visible) and Time.get_ticks_msec() - t0 < patience(3000):
		await tree.process_frame
	check(not mm.visible and bar.visible, "on foot: the minimap hidden, the toolbar back")
	check(not bar.get_meta("flight_keys", true), "on foot: the bar's keys its own again")
	if not was_charted:
		Galaxy.charted.erase("atrapos")
	c.queue_free()
	await tree.process_frame
	Galaxy.current_system = old_system


## cycle() steps from Auto: 1 a level ... this many: the system.
const LEVELS_SYSTEM := 4
