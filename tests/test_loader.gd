extends TestCase
## A station port's hover loaders (scripts/world/station/hover_loader.gd, their look loader_look.gd), its warehouse
## (warehouse.gd, warehouse_look.gd) and the containers they carry (container_look.gd): docked, what comes into the
## hold is carried out of the warehouse - its doors sliding open and shut - to your ship (its cargo arm, or through its
## hatch while it has none) a container at a time; what goes out comes back the same way into the rack; they park
## inside, never idle in the open; they wait for you in their way and never drive into the ship.

const LOADER := "res://scripts/world/station/hover_loader.gd"
const OLD := "res://scripts/world/station/hangar_loader.gd"
const LOOK := "res://scripts/world/looks/loader_look.gd"
const BOX := "res://scripts/world/looks/container_look.gd"
const WLOOK := "res://scripts/world/looks/warehouse_look.gd"
const ARM := "res://scripts/world/station/cargo_arm.gd"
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


func test_the_looks() -> void:
	var d: Dictionary = (load(LOOK) as GDScript).call("build", 0, {})
	for k in ["body", "clamp", "plumes"]:
		check(d[k] is ArrayMesh and (d[k] as ArrayMesh).get_surface_count() > 0, "the loader's %s" % k)
	check(float(d["hover"]) >= 0.3 and float(d["deck_h"]) > float(d["hover"]), "it hovers (%.1f m), its deck over it" % float(d["hover"]))
	check(float(d["lift_max"]) >= 6.0, "its thrusters lift its deck to the rack's top level (%.1f m)" % float(d["lift_max"]))
	var BL := load(BOX) as GDScript
	var size: Vector3 = BL.get("SIZE")
	var c: Dictionary = BL.call("build", 0, {})
	check(c["mesh"] is ArrayMesh and (c["mesh"] as ArrayMesh).get_surface_count() > 0, "the container's mesh")
	var bb := (c["mesh"] as ArrayMesh).get_aabb()
	check(bb.size.x <= ShipKit.HATCH_W - 0.2 and bb.size.y <= ShipKit.HATCH_H - 0.15, "a container fits end-on through a cargo hatch (%s in %.1f x %.1f)" % [str(bb.size), ShipKit.HATCH_W, ShipKit.HATCH_H])
	check(absf(bb.position.y) < 0.01 and absf(bb.get_center().x) < 0.05 and absf(bb.get_center().z) < 0.1, "its origin its bottom centre")
	check(size.z > size.x and int(BL.get("UNITS")) > 10 * int(BL.get("BOX_UNITS")), "longer than wide, many boxes' worth")
	var w: Dictionary = (load(WLOOK) as GDScript).call("build", 0, {})
	for k in ["shell", "door", "rack"]:
		check(w[k] is ArrayMesh and (w[k] as ArrayMesh).get_surface_count() > 0, "the warehouse's %s" % k)
	var WL := load(WLOOK) as GDScript
	check(float(WL.get("DOOR_W")) >= 10.0 and float(WL.get("DOOR_H")) >= 7.0, "its massive doors")
	var HL := load(OLD) as GDScript
	check(HL.call("split", 48) == [2, 0] and HL.call("split", 50) == [2, 1] and HL.call("split", 60) == [3, 0] and HL.call("split", 6) == [0, 3],
		"a load split: containers, the rest in boxes (%s %s %s %s)" % [HL.call("split", 48), HL.call("split", 50), HL.call("split", 60), HL.call("split", 6)])


## The ship's cargo arm (cargo_arm.gd - if it has one) stepped by hand with the loaders (simulated time).
## Your ship's belly's height at `z` (its hull's sections - MinoanShip.HULL: under it is not in it).
static func _belly(z: float) -> float:
	var hl: Array = MinoanShip.HULL
	for k in hl.size() - 1:
		if z >= float(hl[k][0]) and z <= float(hl[k + 1][0]):
			return lerpf(float(hl[k][3]), float(hl[k + 1][3]), (z - float(hl[k][0])) / (float(hl[k + 1][0]) - float(hl[k][0])))
	return 0.0


func _arm_step(s: Node) -> void:
	var a := s.get_node_or_null("CargoArm") if s else null
	if a and a.has_method("step"):
		a.process_mode = Node.PROCESS_MODE_DISABLED
		a.call("step", DT)


## Docked at `c`'s first station: the port built, your crew made and stepped by hand.
func _docked(c: Cosmos) -> bool:
	c.dry_run = true
	check(c.request_dock(true), "a pad granted")
	for k in 900:
		c._docking(DT)
		c.ship._process(DT)
		if c.docked and c._dock.is_empty():
			break
	if not check(c.docked and c.hangar != null, "docked: in the port"):
		return false
	for k in patience(300):
		await tree.process_frame
		if c.hangar.built:
			break
	return true


func test_containers_carried_to_your_ship() -> void:
	var c := await _cosmos()
	if not await _docked(c):
		c.queue_free()
		return
	c._port_loader()
	var ld := c.hangar.get_node_or_null("Loader") as Node3D
	if not check(ld != null and ld.get_script() == load(LOADER), "the port's hover loader made"):
		c.queue_free()
		return
	await tree.process_frame   # (its crew made beside it)
	var cr: Array = ld.call("crew")
	check(cr.size() == 3, "a crew of three (%d)" % cr.size())
	for h in cr:
		h.process_mode = Node.PROCESS_MODE_DISABLED   # (stepped by hand: simulated time)
	var wh := c.hangar.get_node_or_null("Warehouse") as Node3D
	if not check(wh != null, "the port's warehouse built"):
		c.queue_free()
		return
	wh.process_mode = Node.PROCESS_MODE_DISABLED
	check(c.hangar.get_node_or_null("LoaderBay") == null, "no painted bay in the open")
	check(cr.all(func(h): return bool(wh.call("contains", h.position, 1.0))), "they park inside it")
	var racked := func() -> int: return (wh.get("rack") as Array).filter(func(v): return int(v) == 1 or int(v) == 2).size()
	var r0: int = racked.call()
	# The doors: shut, a wall to your feet; open, a way in.
	var leaf_z: float = ((load(WLOOK) as GDScript).call("leaf_at", 1.0, 0.0) as Vector3).z
	var at_door: Vector3 = wh.call("to_port", Vector3(0.0, 0, leaf_z))
	check(c.hangar.confine(at_door, 0.3).distance_to(at_door) > 0.2, "its shut doors stop you")
	wh.set("door_k", 1.0)
	wh.call("_place_doors")
	check(c.hangar.confine(at_door, 0.3).distance_to(at_door) < 0.05, "through its open doors you walk in")
	var aisle: Vector3 = wh.call("door_in", 0.0)
	check(c.hangar.confine(aisle, 0.3).distance_to(aisle) < 0.05, "its aisle walkable")
	var wall: Vector3 = wh.call("to_port", Vector3(-15.0, 0, -float((load(WLOOK) as GDScript).get("DEEP")) * 0.5 + float((load(WLOOK) as GDScript).get("WALL")) * 0.5))   # (in its front wall)
	check(c.hangar.confine(wall, 0.3).distance_to(wall) > 0.2, "its walls stop you")
	wh.set("door_k", 0.0)
	wh.call("_place_doors")
	ld.call("_watch")
	var api: bool = c.ship.has_method("cargo_door")
	var cd: Dictionary = c.ship.call("cargo_door") if api else {"at": Vector3(7.6, -1.4, -7.0)}
	var side := absf((cd["at"] as Vector3).x)
	var arm_on := ResourceLoader.exists(ARM)
	# A purchase: three containers' worth - a trip each.
	var per: int = (load(BOX) as GDScript).get("UNITS")
	CosmosGame.data.add_item(str(Galaxy.COMMODITIES[0]), per * 3)
	ld.call("_watch")
	var given := 0
	for h in cr:
		given += (h.get("_queue") as Array).size()
		check((h.get("_queue") as Array).size() == 1, "%s: a trip of its own" % h.name)
	check(given == 3, "a trip a container (%d)" % given)
	var handed := 0
	var inside_hull := false
	var two_at_ship := false
	var opened := false
	var top := 0.0
	var loose := false
	var last := {}
	for k in int(300.0 / DT):
		var at_ship := 0
		for h in cr:
			h.call("step", DT)
			var ph := str(h.get("_phase"))
			if ph != str(last.get(h, "")) and str(last.get(h, "")) == "hand":
				handed += 1
			last[h] = ph
			if ph in ["in_to_pick", "hand"]:
				at_ship += 1
			top = maxf(top, float(h.get("_speed")))
			for corner in [Vector3(-0.8, 0.8, -2.1), Vector3(0.8, 0.8, -2.1), Vector3(-1.0, 0.8, 2.6), Vector3(1.0, 0.8, 2.6), Vector3.ZERO]:
				var l: Vector3 = c.ship.to_local(h.to_global(corner))
				var hg := CosmosHullGrid.of(c.ship)   # (its solid as shaped, when it's in: under its belly is not in it)
				if (hg.hits(l, -0.05) if hg != null else (absf(l.x) < side - 0.2 and l.z > -28.0 and l.z < 22.4 and l.y > _belly(l.z))):
					inside_hull = true
			var lo := h.get_node_or_null("Holder/Load") as Node3D
			if lo and lo.visible and not bool(h.get("_carry")) and ph != "hand":
				loose = true   # (a container shown on a deck that holds none)
		if at_ship > 1:
			two_at_ship = true
		wh.call("_process", DT)
		_arm_step(c.ship)
		if float(wh.get("door_k")) > 0.97:
			opened = true
		c.ship._process(DT)
		if cr.all(func(h): return not h.call("busy")):
			break
	check(handed == 3, "three containers across to the ship (%d)%s" % [handed, "" if arm_on else " (through its hatch: no cargo arm yet)"])
	check(not inside_hull, "never into the ship's hull")
	check(not two_at_ship, "one at the ship at a time")
	check(not loose, "no container shown where none is")
	check(top > 12.0, "fast in the open (%.1f m/s at the most)" % top)
	check(opened, "the warehouse's doors slid open for them")
	check(r0 - int(racked.call()) == 3, "three containers taken from its rack (%d)" % (r0 - int(racked.call())))
	for k in int(120.0 / DT):
		for h in cr:
			h.call("step", DT)
		wh.call("_process", DT)
		_arm_step(c.ship)
		c.ship._process(DT)
	var parked := true
	for h in cr:
		if (h.position - (wh.call("park_at", int(h.get("_park"))) as Vector3)).length() > 0.3:
			parked = false
	check(parked, "each back in its parking place inside")
	check(float(wh.get("door_k")) < 0.02, "the doors shut again behind them")
	if api and not arm_on:
		check(float(c.ship.call("cargo_open_k")) < 0.02, "the cargo hatch shut after the last trip")
	# Sold: out the same way - into the rack - and you in its way, it waits.
	var r1: int = racked.call()
	CosmosGame.data.remove_item(str(Galaxy.COMMODITIES[0]), per)
	ld.call("_watch")
	var who: Node3D = null
	for h in cr:
		if not (h.get("_queue") as Array).is_empty():
			who = h
	check(who != null and str((who.get("_queue") as Array).front()) == "out", "a sale: a trip out")
	c.disembark()
	var w := c.walker
	var waited := false
	for k in int(200.0 / DT):
		if who and str(who.get("_phase")) == "to_door" and w != null and not waited and float(who.get("_speed")) > 2.0:
			var hd: Dictionary = who.get("_hand")
			var d: Vector3 = hd["stand"]
			if who.position.distance_to(d) > 12.0 and not bool(wh.call("contains", who.position, -8.0)) and who.call("_round_ship", who.position, d) == Vector3.INF:
				var dir := (d - who.position).normalized()
				w.global_position = c.hangar.to_global(who.position + dir * 3.0)
				var p0 := who.position
				var w0 := float(who.get("waits"))
				for j in 60:
					who.call("step", DT)
				waited = float(who.get("waits")) > w0 and who.position.distance_to(p0) < 3.0
				w.global_position = c.hangar.to_global(who.position - dir * 40.0)
		for h in cr:
			h.call("step", DT)
		wh.call("_process", DT)
		_arm_step(c.ship)
		c.ship._process(DT)
		if cr.all(func(h): return not h.call("busy")):
			break
	check(waited, "it waits for you in its way")
	check(cr.all(func(h): return not h.call("busy")), "the container out and into the rack")
	check(int(racked.call()) - r1 == 1, "one container more in the rack")
	c.queue_free()
	await tree.process_frame


## The warehouse's place in every port of a station (each platform's: they differ in size): against a wall, inside
## the hall, clear of the lifts, the ramps' ways ashore and the hall's furniture.
func test_a_warehouse_fits_every_port() -> void:
	var c := await _cosmos()
	var WL := load(WLOOK) as GDScript
	var L: float = WL.get("LEN")
	var D: float = WL.get("DEEP")
	var n := 0
	for st: CosmosStation in c.stations:
		if st.platforms.is_empty() or n >= 8:
			continue
		for i in st.platforms.size():
			var hg := CosmosHangar.new()
			hg.setup(st, i)
			c.add_child(hg)
			for k in patience(300):
				await tree.process_frame
				if hg.built:
					break
			var site: Array = (load("res://scripts/world/station/warehouse.gd") as GDScript).call("site_of", hg)
			var ctr: Vector3 = site[0]
			var into: Vector3 = site[2]
			var hx := (D if absf(into.x) > 0.5 else L) * 0.5
			var hz := (L if absf(into.x) > 0.5 else D) * 0.5
			var tag := "%s port %d" % [str(st.record.get("id", "")), i]
			check(ctr.x - hx >= hg.xi - 0.01 and ctr.x + hx <= hg.xa + 0.01 and ctr.z - hz >= -hg.W - 0.01 and ctr.z + hz <= hg.W + 0.01, "%s: inside its hall" % tag)
			var clear := true
			for h in st.platforms[i]["holes"]:
				var half := float(h[1]) * 0.5
				if absf(ctr.x) < half + hx and absf(float(h[0]) - ctr.z) < half + hz:
					clear = false
			check(clear, "%s: clear of its lifts" % tag)
			var wh: Node3D = (load("res://scripts/world/station/warehouse.gd") as GDScript).call("of", hg)
			var spot: Vector3 = wh.call("door_out", 0.0)
			check(hg.confine(spot, 0.3).distance_to(spot) < 1.0, "%s: its doorway opens onto the floor" % tag)
			hg.queue_free()
			n += 1
	check(n > 0, "ports tried (%d)" % n)
	c.queue_free()
	await tree.process_frame


## An old loader (before the hover loaders - a running game's) and its painted bay: it hands over to a hover loader and
## goes; the bay goes for the warehouse.
func test_an_old_loader_replaces_itself() -> void:
	var c := await _cosmos()
	if not await _docked(c):
		c.queue_free()
		return
	var bay := Node3D.new()
	bay.name = "LoaderBay"
	c.hangar.add_child(bay)
	c.hangar.set_meta("loader_bay", {})
	var old: Node3D = (load(OLD) as GDScript).new()
	old.name = "Loader"
	old.set("cosmos", c)
	c.hangar.add_child(old)
	for k in 4:
		await tree.process_frame
	var ld := c.hangar.get_node_or_null("Loader")
	check(ld != null and ld.get_script() == load(LOADER), "a hover loader in its place")
	check(not is_instance_valid(old) or old.is_queued_for_deletion(), "the old one gone")
	check(c.hangar.get_node_or_null("Warehouse") != null and not c.hangar.has_meta("loader_bay"), "the warehouse in the bay's place")
	check(not is_instance_valid(bay) or bay.is_queued_for_deletion(), "the old bay cleared away")
	c.queue_free()
	await tree.process_frame


## An NPC trader down its pad's lift in the port: its pad's crew (CosmosHangar._npc_loaders) carries its manifest
## (Galaxy.plan_load) - its goods off, its next load on - a container a trip; the ship stays down till they're done.
func test_an_npc_trader_is_served_before_it_lifts_off() -> void:
	var c := await _cosmos()
	c.dry_run = true
	for x in c.npc_ships:
		x.queue_free()
	c.npc_ships.clear()
	var st: CosmosStation = c.stations[0]
	var s: CosmosNpcShip = null
	var r: Dictionary = {}
	for attempt in 12:   # (a trader whose hull has a cargo hatch)
		r = Galaxy.spawn_trader(str(st.record["id"]))
		r["system"] = c.system_id
		r["state"] = "docked"
		r["station"] = str(st.record["id"])
		r["live"] = false
		r["wait"] = 40.0
		for k in patience(300):
			c._sync_traders()
			if c._flown.has(r["id"]):
				break
			await tree.process_frame
		s = c._flown.get(r["id"])
		if s and not s.cargo_door().is_empty() and s.hull_kind != "shuttle":   # (not an explorer's courier hull: its hold too small for four)
			break
		s = null
	if not check(s != null, "a trader with a cargo hatch down a lift"):
		c.queue_free()
		return
	var per: int = (load(BOX) as GDScript).get("UNITS")
	var good := str(Galaxy.COMMODITIES[0])
	r["planned"] = {"dest": str(st.record["id"]), "item": str(Galaxy.COMMODITIES[0])}   # (its manifest: two containers' worth off, two on - and a few boxes')
	r["unload"] = {good: per * 2}
	r["load"] = {good: per * 2 + 4}
	for k in 400:   # (all the way down)
		s._process(DT)
		if s._down > Cosmos.LIFT_DEPTH * 0.95:
			break
	c._open_port(st, s.pad)
	for k in patience(300):
		await tree.process_frame
		if c.hangar.built:
			break
	c.hangar.call("_npc_loaders")
	var ld := c.hangar.get_node_or_null("Loader_pad%d" % int(s.pad.get("id", 0))) as Node3D
	if not check(ld != null and ld.get_script() == load(LOADER), "a hover loader for its pad"):
		c.queue_free()
		return
	await tree.process_frame
	var crew: Array = ld.call("crew")
	for h in crew:
		h.process_mode = Node.PROCESS_MODE_DISABLED
	var wh := c.hangar.get_node_or_null("Warehouse") as Node3D
	if wh:
		wh.process_mode = Node.PROCESS_MODE_DISABLED
	var inn := s.make_interior()   # (its hold's slots: its insides built on a worker - the game's frames; here waited for)
	var t0 := Time.get_ticks_msec()
	while inn and not inn.built and Time.get_ticks_msec() - t0 < patience(15000):
		await tree.process_frame
	check(s.has_meta("hold_slots") and (s.get_meta("hold_slots") as Array).size() >= 4, "its hold's slots told (%d)" % (s.get_meta("hold_slots", []) as Array).size())
	s.set_meta("hold_count", 2)   # (two containers in its hold to unload)
	s._pad_t = s._pad_stay - Cosmos.LIFT_TIME - Cosmos.HATCH_TIME - 10.0   # (its time nearly up)
	var trips := 0
	var outs := 0
	var stayed := true
	var deck_off := 0.0
	var handed_on := 0
	for k in int(900.0 / DT):   # (four trips one after another through one hatch - ~580 s since the hatches' double doors and stair)
		ld.call("_serve_npc", DT)
		for h in crew:
			if h != ld:
				h.call("step", DT)
		if wh:
			wh.call("_process", DT)
		_arm_step(s)
		s._process(DT)
		var arm := s.get_node_or_null("CargoArm")
		var dv: Variant = arm.call("delivered") if arm and arm.has_method("delivered") else null
		if dv is Node3D and is_instance_valid(dv) and not (dv as Node3D).has_meta("t_seen"):   # (set down on a loader's deck: its bottom on the deck's top)
			(dv as Node3D).set_meta("t_seen", true)
			for h in crew:
				if str(h.get("_phase")) == "hand":
					var top: float = (h.global_transform * Vector3(0, float(h.get("_h")) + float((h.get("_look") as Dictionary)["deck_h"]), 0)).y
					var off := (dv as Node3D).global_position.y - top
					deck_off = off if absf(off) > absf(deck_off) or off < 0.0 else deck_off
					handed_on += 1
		for h in crew:
			var ph := str(h.get("_phase"))
			if ph != str(h.get_meta("t_last", "")) and str(h.get_meta("t_last", "")) == "hand":
				trips += 1
				if str(h.get("_trip")) == "out":
					outs += 1
			h.set_meta("t_last", ph)
		var any: bool = crew.any(func(h): return h.call("busy"))
		if any and s._pad_phase != 3:
			stayed = false
		if not any and trips > 0:
			break
	check(s.has_meta("cargo_plan") and not (s.get_meta("cargo_plan") as Dictionary).is_empty(), "its manifest read")
	check(trips == 4 and outs == 2, "its two containers off and its two on (%d trips, %d out)" % [trips, outs])
	check(stayed, "it stayed down its lift while the loaders worked")
	check(handed_on >= 1 and deck_off >= -0.001 and deck_off < 0.03, "the arm set them down on a loader's deck's top (%d, %.3f off it at the most)" % [handed_on, deck_off])
	for k in int(60.0 / DT):
		s._process(DT)
		if s._pad_phase != 3:
			break
	check(s._pad_phase != 3, "then off up its lift")
	c.queue_free()
