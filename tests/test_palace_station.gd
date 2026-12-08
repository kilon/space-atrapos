extends TestCase
## The Minoans' palace stations (scripts/world/looks/minoan_palace_station_look.gd, built by CosmosStation._palace):
## a palace and a castle kilometres long, one huge mouth in its front, its hall's floor of landing pads - small, medium
## and large - in bays with their ports (CosmosHangar, open-hall) beside them. Its pads' ways in are clear for the
## ships that fit them, your ship and the traders come in through the mouth and go out by the exit lane, the services
## are a walk from the pad, the loaders serve ships on its pads, and the traffic fills its hall.

const LOOK := "res://scripts/world/looks/minoan_palace_station_look.gd"
const DT := 1.0 / 30.0

var _old_system := ""


func setup() -> void:
	_old_system = Galaxy.current_system
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)
	Cosmos.arrive_from = ""


func teardown() -> void:
	Galaxy.current_system = _old_system


func _cosmos(sid := "atrapos") -> Cosmos:
	Galaxy.current_system = sid
	var c: Cosmos = load(Cosmos.SCENE).instantiate()
	tree.root.add_child(c)
	var t0 := Time.get_ticks_msec()
	while not c.build_settled() and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
	return c


func _frames(n: int) -> void:
	for i in n:
		await tree.process_frame


func _palace(c: Cosmos) -> CosmosStation:
	for st: CosmosStation in c.stations:
		if st.has_meta("palace"):
			return st
	return null


## Pads by size: [small, medium, large].
static func _counts(pads: Array) -> Array:
	var n := [0, 0, 0]
	for p: Dictionary in pads:
		var s := float(p["size"])
		n[0 if s < 100.0 else (1 if s < 200.0 else 2)] += 1
	return n


## The first point along `pts` (station space) where a ship of `r` touches the station's solids, or null.
static func _blocked(st: CosmosStation, pts: Array, r: float) -> Variant:
	for k in pts.size() - 1:
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[k + 1]
		var n := maxi(1, ceili(a.distance_to(b) / 5.0))
		for i in n + 1:
			var p := a.lerp(b, float(i) / n)
			if st.push_out(st.to_global(p), r) != Vector3.ZERO:
				return p
	return null


func test_the_look_builds() -> void:
	var L := load(LOOK) as GDScript
	check(L != null and L.can_instantiate(), "the look compiles")
	var P: Variant = L.call("plan", 7, {})
	check_eq(_counts(P.pads), [24, 16, 8], "24 small, 16 medium, 8 large pads")
	var ids := {}
	for p: Dictionary in P.pads:
		ids[int(p["id"])] = true
		for k in ["gate", "inside", "gate_out", "clear", "lift"]:
			check(p.has(k), "pad %d has its %s" % [int(p["id"]), k])
	check_eq(ids.size(), P.pads.size(), "each pad its own number")
	check(P.columns.size() > 300, "colonnades (%d columns)" % P.columns.size())
	var mw := float(L.get("MOUTH_W"))
	var front := float(L.get("OX")) * 2.0
	check(mw / front > 0.55 and mw / front < 0.8, "the mouth two thirds of the front (%.0f of %.0f m)" % [mw, front])
	check(float(P.reach) > 2000.0, "kilometres across (%.0f m reach)" % float(P.reach))
	var d: Dictionary = L.call("build", 7, {})
	check((d["mesh"] as ArrayMesh).get_surface_count() > 0, "Morpheas's one mesh made")
	var again: Variant = L.call("plan", 7, {})
	check_eq(again.pads.size(), P.pads.size(), "the same seed, the same plan")


func test_in_the_game() -> void:
	var c := await _cosmos()
	c.dry_run = true
	var st := _palace(c)
	if not check(st != null, "the home system's Minoan stations are palaces"):
		c.queue_free()
		return
	check_eq(_counts(st.pads), [24, 16, 8], "its hall's pads by size")
	check(st.platforms.size() >= 12, "its bays (%d), each a port" % st.platforms.size())
	check(not st.palace_stale(), "built by the look's own version")
	check(st.get_node_or_null("PalaceKit") != null, "its columns and lamps as instances")
	var L := load(LOOK) as GDScript
	var fl := float(L.get("FLOOR"))
	check(st.push_out(st.to_global(Vector3(0, fl - 30.0, 0)), 5.0) != Vector3.ZERO, "its floor's slab solid")
	check(st.push_out(st.to_global(Vector3(float(L.get("HW")) + 40.0, 0, 0)), 5.0) != Vector3.ZERO, "its walls solid")
	check_eq(st.push_out(st.to_global(Vector3(0, fl + 200.0, -float(L.get("HD")) - 40.0)), 20.0), Vector3.ZERO, "its mouth open")
	# Flown at its side wall from outside: held off it.
	var hw := float(L.get("OX"))
	c.ship.global_transform = Transform3D(Basis.looking_at(-st.global_basis.x, st.global_basis.y), st.to_global(Vector3(hw + 500.0, 0, 0)))
	c.ship.velocity = Vector3.ZERO
	c.ship.drive = {"throttle": 1.0}
	for k in 600:
		c.ship._process(DT)
	check(st.to_local(c.ship.global_position).x > hw - 5.0, "its walls hold a ship off (%.0f m)" % st.to_local(c.ship.global_position).x)
	c.ship.drive = {}
	# The smallest pad that fits.
	var p := st.free_pad(12.0)
	check(float(p.get("size", 0.0)) < 100.0, "a fighter: a small pad")
	p = st.free_pad(60.0)
	check(float(p.get("size", 0.0)) > 100.0 and float(p.get("size", 0.0)) < 200.0, "a freighter: a medium pad")
	p = st.free_pad(150.0)
	check(float(p.get("size", 0.0)) > 200.0, "a hauler: a large pad")
	c.queue_free()
	await _frames(2)


func test_the_lanes_are_clear() -> void:
	var c := await _cosmos()
	var st := _palace(c)
	if not check(st != null, "a palace"):
		c.queue_free()
		return
	var L := load(LOOK) as GDScript
	var far := Vector3(0, float(L.get("FLOOR")) + float(L.get("IN_ALT")), -float(L.get("OZ")) - 3000.0)
	var bad := []
	for p: Dictionary in st.pads:
		var r := float(p["size"]) / (1.7 * 1.15) * 0.6   # (the biggest ship it's given; the station keeps them off at 0.6 its reach)
		var at: Vector3 = p["at"]
		var up := at + Vector3(0, float(p["clear"]), 0)
		var into: Variant = _blocked(st, [far, p["gate"], p["inside"], at + Vector3(0, r + 2.0, 0)], r)
		var out: Variant = _blocked(st, [at + Vector3(0, r + 2.0, 0), up, p["gate_out"], far + Vector3(0, 160.0, 0)], r)
		if into != null or out != null:
			bad.append("pad %d (%.0f m): %s / %s" % [int(p["id"]), float(p["size"]), into, out])
	check(bad.is_empty(), "every pad's way in and out clear for its ships (%s)" % [bad.slice(0, 4)])
	c.queue_free()
	await _frames(2)


func test_your_ship_docks_through_the_mouth() -> void:
	var c := await _cosmos()
	c.dry_run = true
	var st := _palace(c)
	if not check(st != null, "a palace"):
		c.queue_free()
		return
	var L := load(LOOK) as GDScript
	c.ship.global_transform = Transform3D(st.global_basis, st.to_global(Vector3(300.0, 0, -float(L.get("OZ")) - 1500.0)))
	c.ship.velocity = Vector3.ZERO
	check(c.station_near() == st, "in front of its mouth")
	check(c.request_dock(true), "a pad granted")
	var pad := c.dock_pad
	var hd := float(L.get("HD"))
	var through := false
	var hit := false
	for k in 3000:
		c._docking(DT)
		c.ship._process(DT)
		var l := st.to_local(c.ship.global_position)
		if absf(l.z + hd) < 40.0 and absf(l.x) < float(L.get("MW")) and l.y < float(L.get("MTOP")):
			through = true
		if c._dock.is_empty() or int(c._dock.get("phase", 0)) == 0:
			if st.push_out(c.ship.global_position, 4.0) != Vector3.ZERO:
				hit = true
		if c.docked and c._dock.is_empty():
			break
	check(through, "in through the mouth")
	check(not hit, "never through its hull")
	check(c.docked and c.hangar != null, "down on its pad, in the port")
	var lp := st.to_local(c.ship.global_position)
	check(lp.distance_to(pad["at"] as Vector3) < 20.0, "on the pad's top (%.1f m off)" % lp.distance_to(pad["at"] as Vector3))
	c.undock()
	for k in 900:
		c._docking(DT)
		c.ship._process(DT)
		if not c.docked and c._dock.is_empty():
			break
	check(not c.docked and c.ship.state == "fly", "undocked, flying")
	check(c.dock_pad.is_empty() and pad.get("owner") == null, "the pad free again")
	c.queue_free()
	await _frames(2)


func test_a_trader_docks_and_leaves() -> void:
	var c := await _cosmos()
	c.dry_run = true
	var st := _palace(c)
	if not check(st != null, "a palace"):
		c.queue_free()
		return
	for x in c.npc_ships:
		x.queue_free()
	c.npc_ships.clear()
	var t := CosmosNpcShip.new()
	t.setup("trader", c, 7, "minoa")
	c.world.add_child(t)
	c.npc_ships.append(t)
	t.dest = st
	t.global_position = st.to_global(Vector3(0, 600, 4000))   # (behind it: round it first)
	var sat := false
	var hit := false
	for k in 12000:
		t._process(DT)
		if t._pad_phase in [1, 5] and st.push_out(t.global_position, t.reach * 0.3) != Vector3.ZERO:
			hit = true
		if t._pad_phase == 3:
			sat = true
			break
	check(sat, "a trader flew round, in through the mouth and set down on a pad")
	check(not hit, "never through the station")
	if sat:
		check(st.to_local(t.global_position).distance_to(t.pad["at"] as Vector3) < t.reach, "on its pad")
		check(CosmosStation.ship_down(t), "down: the port's loaders may serve it")
		var p := t.pad
		t._pad_t = t._pad_stay
		var out := false
		for k in 6000:
			t._process(DT)
			if t.pad.is_empty():
				out = true
				break
		check(out, "then off its pad, out by the exit lane")
		check(p.get("owner") == null, "its pad free")
		check(st.to_local(t.global_position).z < -float((load(LOOK) as GDScript).get("HD")), "out of the hall")
	c.queue_free()
	await _frames(2)


func test_walk_from_the_pad_to_the_services() -> void:
	var c := await _cosmos()
	c.dry_run = true
	var st := _palace(c)
	if not check(st != null, "a palace"):
		c.queue_free()
		return
	var L := load(LOOK) as GDScript
	c.ship.global_transform = Transform3D(st.global_basis, st.to_global(Vector3(0, 0, -float(L.get("OZ")) - 1500.0)))
	c.ship.velocity = Vector3.ZERO
	check(c.request_dock(true), "a pad")
	for k in 3000:
		c._docking(DT)
		c.ship._process(DT)
		if c.docked and c._dock.is_empty():
			break
	if not check(c.docked and c.hangar != null, "docked"):
		c.queue_free()
		return
	for k in patience(300):
		await tree.process_frame
		if c.hangar.built:
			break
	check(c.hangar.terminals.size() >= 5, "the services' terminals in its rooms (%d)" % c.hangar.terminals.size())
	c.disembark()
	var w := c.walker
	check(w != null and w.deck == c.hangar, "down the ramp onto the hall's floor")
	var tm: Array = c.hangar.terminals.filter(func(x): return x[0] == "Market")
	if not check(not tm.is_empty() and w != null, "a market"):
		c.queue_free()
		return
	var goal := c.hangar.to_global(tm[0][2])
	var best := INF
	var there := false
	var way: Array = c.hangar.call("_way", c.hangar.to_local(w.global_position), tm[0][2])   # (the port's people's way: round the counters, in by the doors)
	for k in int(120.0 / DT):
		var hl := c.hangar.to_local(w.global_position)
		while way.size() > 1 and Vector2(hl.x - (way[0] as Vector3).x, hl.z - (way[0] as Vector3).z).length() < 1.0:
			way.pop_front()
		var to := c.hangar.to_global(Vector3((way[0] as Vector3).x, hl.y, (way[0] as Vector3).z)) - w.global_position
		to -= w.up() * to.dot(w.up())
		best = minf(best, to.length())
		var t := c.hangar.terminal_near(hl)
		if not t.is_empty() and str(t[0]) == "Market":
			there = true
			break
		if k % 30 == 0:   # (asked again now and then: from where it's got to)
			way = c.hangar.call("_way", hl, tm[0][2])
		w.heading = to.normalized()
		w.drive = {"move": Vector2(0, 1), "run": to.length() > 6.0}
		w._process(DT)
	w.drive = {}
	check(there, "walked from the pad to the market (%.1f m short; at %s, it at %s)" % [best, c.hangar.to_local(w.global_position), tm[0][2]])
	c.queue_free()
	await _frames(2)


## Walked toward `goal` (world) for up to `secs` s (the hangar's deck handed over as it goes): the nearest it got, flat.
func _walk_to(c: Cosmos, goal_l: Vector3, st: CosmosStation, secs: float) -> float:
	var w := c.walker
	var best := INF
	for k in int(secs / DT):
		var to := st.to_global(goal_l) - w.global_position
		to -= w.up() * to.dot(w.up())
		best = minf(best, to.length())
		if to.length() < 1.0:
			break
		w.heading = to.normalized()
		w.drive = {"move": Vector2(0, 1), "run": true}
		w._process(DT)
		if c.hangar and is_instance_valid(c.hangar):
			c.hangar._process(DT)   # (its hand-over: to the port of the bay it's walked into)
		if w.deck != null and not is_instance_valid(w.deck):
			break
	w.drive = {}
	return best


func test_walk_anywhere_in_the_hall() -> void:
	var c := await _cosmos()
	c.dry_run = true
	var st := _palace(c)
	if not check(st != null, "a palace"):
		c.queue_free()
		return
	var L := load(LOOK) as GDScript
	c.ship.global_transform = Transform3D(st.global_basis, st.to_global(Vector3(0, 0, -float(L.get("OZ")) - 1500.0)))
	c.ship.velocity = Vector3.ZERO
	check(c.request_dock(true), "a pad")
	for k in 3000:
		c._docking(DT)
		c.ship._process(DT)
		if c.docked and c._dock.is_empty():
			break
	for k in patience(300):
		await tree.process_frame
		if c.hangar and c.hangar.built:
			break
	c.disembark()
	var w := c.walker
	if not check(w != null and w.deck == c.hangar, "on the hall's floor"):
		c.queue_free()
		return
	var fl := float(L.get("FLOOR")) + 0.1
	var p0 := c.hangar.platform
	# Across the hall: out of its port's pad area, past the others, to the far side's line.
	var x0 := float(st.to_local(w.global_position).x)
	var d := 0.0
	for g: Vector3 in [Vector3(x0, fl, -800.0), Vector3(-x0 * 0.9, fl, -800.0), Vector3(-x0 * 0.9, fl, 200.0)]:   # (round the spine's front)
		d = _walk_to(c, g, st, 200.0)
	check(d < 3.0, "walked across the hall (%.1f m short, at %s)" % [d, st.to_local(w.global_position)])
	check(c.hangar.platform != p0 and w.deck == c.hangar, "the deck handed to the port of the bay you're in (%d -> %d)" % [p0, c.hangar.platform])
	check(absf(st.to_local(w.global_position).y - fl) < 0.3, "on the floor")
	# Up a stair to a gallery.
	var sts: Array = L.call("stairs")
	var sx: Array = sts[0]
	var cx := (float(sx[0]) + float(sx[2])) * 0.5
	var low_z := float(sx[1]) if float(sx[4]) < float(sx[5]) else float(sx[3])
	var high_z := float(sx[3]) if float(sx[4]) < float(sx[5]) else float(sx[1])
	var here := st.to_local(w.global_position)
	for g: Vector3 in [Vector3(here.x, fl, -800.0), Vector3(cx, fl, -800.0)]:
		_walk_to(c, g, st, 200.0)
	d = _walk_to(c, Vector3(cx, fl, low_z - 4.0 * signf(high_z - low_z)), st, 200.0)
	check(d < 3.0, "to the foot of a stair (%.1f m short)" % d)
	d = _walk_to(c, Vector3(cx, fl, high_z + 8.0 * signf(high_z - low_z)), st, 60.0)
	var top := maxf(float(sx[4]), float(sx[5]))
	check(absf(st.to_local(w.global_position).y - top) < 0.5, "up the stair onto the gallery (%.1f, its deck %.1f)" % [st.to_local(w.global_position).y, top])
	# Along the gallery: never off its edge.
	var y0 := st.to_local(w.global_position).y
	_walk_to(c, st.to_local(w.global_position) + Vector3(0, 0, 300.0 * signf(high_z - low_z)), st, 30.0)
	check(absf(st.to_local(w.global_position).y - y0) < 0.5, "along the gallery, held on it (%.1f)" % st.to_local(w.global_position).y)
	c.queue_free()
	await _frames(2)


func test_a_loader_serves_a_ship_on_a_hall_pad() -> void:
	var c := await _cosmos()
	c.dry_run = true
	var st := _palace(c)
	if not check(st != null, "a palace"):
		c.queue_free()
		return
	for x in c.npc_ships:
		x.queue_free()
	c.npc_ships.clear()
	var s: CosmosNpcShip = null
	for attempt in 12:
		var r := Galaxy.spawn_trader(str(st.record["id"]))
		r["system"] = c.system_id
		r["state"] = "docked"
		r["station"] = str(st.record["id"])
		r["live"] = false
		r["wait"] = 200.0
		for k in patience(300):
			c._sync_traders()
			if c._flown.has(r["id"]):
				break
			await tree.process_frame
		s = c._flown.get(r["id"])
		if s and not s.cargo_door().is_empty() and s.dest == st:
			break
		s = null
	if not check(s != null, "a trader with a cargo hatch on a hall pad"):
		c.queue_free()
		return
	check(CosmosStation.ship_down(s), "down on its pad (no lift)")
	c._open_port(st, s.pad)
	for k in patience(300):
		await tree.process_frame
		if c.hangar.built:
			break
	c.hangar.call("_npc_loaders")
	var ld := c.hangar.get_node_or_null("Loader_pad%d" % int(s.pad.get("id", 0))) as Node3D
	check(ld != null, "a hover loader for its pad")
	if ld:
		var fl := c.hangar.to_local(ld.global_position).y
		check(absf(fl) < 3.0, "on the hall's floor (%.2f m)" % fl)
	c.queue_free()
	await _frames(2)


func test_traffic_fills_the_halls() -> void:
	check(Galaxy.TRADER_TARGET >= 2000, "the galaxy's traders (%d)" % Galaxy.TRADER_TARGET)
	var pal := ""
	for sid in Galaxy.stations:
		if Galaxy.pads_at(sid) == Galaxy.PALACE_PADS:
			pal = sid
			break
	check(pal != "", "palaces' pads counted (%d)" % Galaxy.PALACE_PADS)
	while Galaxy.traders.size() < Galaxy.TRADER_TARGET:
		Galaxy._spawn_trader()
	var t0 := Galaxy.time
	for k in 1200:
		Galaxy.time += 1.0
		for q in 4:
			Galaxy._advance_traders(0.25)
	Galaxy.time = t0
	var docked := {}
	for r: Dictionary in Galaxy.traders.values():
		if str(r.get("state", "")) == "docked":
			docked[str(r["station"])] = int(docked.get(str(r["station"]), 0)) + 1
	var at := []
	for sid in Galaxy.stations:
		if Galaxy.pads_at(sid) == Galaxy.PALACE_PADS:
			at.append(int(docked.get(sid, 0)))
	at.sort()
	var mean := float(at.reduce(func(a: int, b: int) -> int: return a + b, 0)) / maxf(at.size(), 1.0)
	check(mean > 12.0, "a palace's hall busy: %.1f ships docked on average (%d palaces, the most %d)" % [mean, at.size(), at.back() if not at.is_empty() else 0])
	check(not at.is_empty() and int(at.back()) <= Galaxy.PALACE_PADS + 8, "never far past its pads (%d)" % (at.back() if not at.is_empty() else 0))
