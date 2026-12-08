extends TestCase
## The ships' holds (ShipInteriorLook.hold_plan, TraderInteriorLook._cargo_hold - its places: test_freighter_holds): most of
## a hold the container area by the cargo hatch - each container's bay, the way in from the hatch kept clear for the ship's arm - and a much
## smaller area of racks for the boxes aft, by the way in from the rest of the ship (the boxes carried by hand); your
## cargo shown in them (CosmosShipInterior.stack_cargo: containers in the bays, the rest in boxes on the racks).

const EMPIRES := ["athens", "sparta", "minoa", "mycenae", "ionia", "cyclades", "pirates"]


static func _overlap(a: Array, b: Array, m := 0.0) -> bool:
	return float(a[0]) < float(b[2]) - m and float(a[2]) > float(b[0]) + m and float(a[1]) < float(b[3]) - m and float(a[3]) > float(b[1]) + m


static func _bay_rect(p: Vector3) -> Array:
	var c := ShipInteriorLook.CONTAINER
	return [p.x - c.z * 0.5, p.z - c.x * 0.5, p.x + c.z * 0.5, p.z + c.x * 0.5]


## Units into containers and boxes: a container 24 units, a box 2 (the rest rounded up).
func test_cargo_split_into_containers_and_boxes() -> void:
	check_eq(ShipInteriorLook.split(0), [0, 0], "nothing: nothing")
	check_eq(ShipInteriorLook.split(24), [1, 0], "24 units: a container")
	check_eq(ShipInteriorLook.split(25), [1, 1], "25: a container and a box")
	check_eq(ShipInteriorLook.split(53), [2, 3], "53: two containers, three boxes")


## Your hold: the containers' bays most of it, by the cargo hatch; the way in from it a container wide and long, clear;
## the boxes' racks aft, a small part of it; nothing in the stair's, the lift's or the terminal's way; its hand at the racks.
func test_your_hold_mostly_containers() -> void:
	var p := ShipInteriorLook.hold_plan()
	var c := ShipInteriorLook.CONTAINER
	var r: Array = ShipInteriorLook.ROOMS[3]
	var bays: Array = p["bays"]
	check(bays.size() >= 5, "containers' bays in the hold (%d)" % bays.size())
	var box_area := 0.0
	for rk: Array in p["racks"]:
		box_area += (float(rk[2]) - float(rk[0])) * (float(rk[3]) - float(rk[1]))
	var area: Array = p["area"]
	var c_area := (float(area[1]) - float(area[0])) * float(r[1]) * 2.0
	check(not (p["racks"] as Array).is_empty() and c_area > box_area * 4.0, "the containers' area the biggest (%.0f m2), the boxes' small (%.1f m2)" % [c_area, box_area])
	var lane: Array = p["lane"]
	check(float(lane[3]) - float(lane[1]) >= c.x and float(lane[2]) - float(lane[0]) >= c.z, "the way in from the hatch a container wide and long (%s)" % str(lane))
	check(absf(float(lane[2]) - float(r[1])) < 0.01 and absf((float(lane[1]) + float(lane[3])) * 0.5 - MinoanShip.CARGO) < 0.01, "... at the hatch")
	var drop: Vector3 = p["drop"]
	check(_overlap(_bay_rect(drop), lane, -0.01) and drop.x + c.z * 0.5 <= float(r[1]) and drop.x - c.z * 0.5 >= float(lane[0]), "the arm's drop spot in it, just in from the hatch (%s)" % str(drop))
	var blocks := ShipInteriorLook.hold_blocks(bays.size(), p)
	for b: Array in blocks:
		check(not _overlap(b, lane), "nothing standing in the hatch's way (%s)" % str(b))
	for i in bays.size():
		var a := _bay_rect(bays[i])
		check(a[0] >= -float(r[1]) and a[2] <= float(r[1]) and a[1] >= float(r[2]) and a[3] <= float(r[3]), "bay %d inside the hold" % i)
		for j in range(i + 1, bays.size()):
			check(not _overlap(a, _bay_rect(bays[j])), "bays %d and %d apart" % [i, j])
		var st := ShipInteriorLook.STAIR
		var lf := ShipInteriorLook.LIFT
		check(not _overlap(a, [st[0], st[2], st[1], st[3]]) and not _overlap(a, [lf[0], lf[2], lf[1], lf[3]]), "bay %d clear of the stair and the lift" % i)
	check((bays[0] as Vector3).distance_to(drop) < (bays[-1] as Vector3).distance_to(drop), "filled from the hatch outward")
	for rk: Array in p["racks"]:
		check(float(rk[1]) >= float(area[1]), "the boxes' racks aft of the containers (%s)" % str(rk))
	check((p["shelves"] as Array).size() >= 12, "room on them for the boxes (%d)" % (p["shelves"] as Array).size())
	for q: Array in ShipInteriorLook.CREW_POSTS:
		var at: Vector3 = q[1]
		if at.y < 0.0:
			for b: Array in blocks:
				check(not _overlap([at.x - 0.2, at.z - 0.2, at.x + 0.2, at.z + 0.2], b), "%s's station clear of the hold's things" % q[0])
	var term: Vector3 = ShipInteriorLook.TERMINALS[1][2]
	for b: Array in blocks:
		check(not _overlap([term.x - 1.0, term.z - 0.6, term.x + 0.5, term.z + 0.6], b), "the Inventory's terminal reached")


## Your cargo in your hold: a container a bay (from the hatch), the rest boxes on the racks; the walker walks round them.
func test_your_cargo_stacked_in_the_hold() -> void:
	var inn := CosmosShipInterior.new()
	tree.root.add_child(inn)
	inn.build(Color.WHITE)
	inn.stack_cargo(24 * 3 + 7)
	var mm: Array = inn._crates.map(func(x): return (x as MultiMeshInstance3D).multimesh.instance_count)
	check_eq(load("res://scripts/world/looks/container_look.gd").drawn(inn, "HoldContainers"), 3, "three containers (HoldContainers0..2, a paint each)")
	check_eq(mm[0] + mm[1], 4, "and four boxes (7 units)")
	var p := ShipInteriorLook.hold_plan()
	var b0: Vector3 = p["bays"][0]
	var hb: Array = inn.get_meta("hold_blocks", [])
	check(hb.any(func(b): return absf((float(b[0]) + float(b[2])) * 0.5 - b0.x) < 0.01 and absf((float(b[1]) + float(b[3])) * 0.5 - b0.z) < 0.01), "the first in the bay nearest the hatch")
	var q := inn.confine(Vector3(b0.x, CosmosShipInterior.FLOOR, b0.z), 0.4)
	check(_overlap([q.x, q.z, q.x, q.z], _bay_rect(b0), -0.3) == false, "walked round, not through (%s)" % str(q))
	inn.stack_cargo(0)
	mm = inn._crates.map(func(x): return (x as MultiMeshInstance3D).multimesh.instance_count)
	check(mm == [0, 0, 0] and load("res://scripts/world/looks/container_look.gd").drawn(inn, "HoldContainers") == 0, "an empty hold: none (%s)" % str(mm))
	var e := inn.confine(Vector3(b0.x, CosmosShipInterior.FLOOR, b0.z), 0.4)
	check(e.distance_to(Vector3(b0.x, CosmosShipInterior.FLOOR, b0.z)) < 0.01, "an empty bay walked into")
	inn.queue_free()
	await tree.process_frame


## Every trader's hold: containers' places by the cargo hatch (TraderInteriorLook._slots - the most of it) wherever it's
## wide and high enough for the arm to carry them in, the hatch's way in and the aisle clear; the boxes' racks aft; a
## hold too low or narrow (or no hatch): boxes only, along it all. (The places' rules: test_freighter_holds.)
func test_every_trader_hold() -> void:
	var with := 0
	var only_boxes: Array = []
	for emp: String in EMPIRES:
		for kind: String in ["shuttle", "trader", "freighter", "hauler"]:
			var dz := EmpireHulls.design(emp, true, 0, CosmosHull.size_of(kind, emp) * 11.0)
			var door: Dictionary = dz["lay"]["door"]
			var out := TraderInteriorLook.make([dz["shell"], Transform3D.IDENTITY, dz["box"], float(door["sill"]), float(door["z"]), float(door["hw"]), float(door["h"]), dz["lay"].get("hatch", {}), dz["lay"].get("ports", [])])
			var tag := "%s %s" % [emp, kind]
			if not check(not out.is_empty(), "%s: rooms" % tag):
				continue
			var holds: Array = (out.get("holds", []) as Array).filter(func(h): return str(h["room"]) == "Cargo hold")
			if holds.is_empty():
				only_boxes.append(tag + " (no hold)")
				continue
			var h: Dictionary = holds[0]
			check(not (h["racks"] as Array).is_empty(), "%s: the boxes' racks" % tag)
			if (h["slots"] as Array).is_empty():
				only_boxes.append(tag)
				continue
			with += 1
			var c := ShipInteriorLook.CONTAINER
			var lane: Array = h["lane"]
			var a: Dictionary = h["aisle"]
			var aisle := [float(a["x0"]), float(a["z0"]), float(a["x1"]), float(a["z1"])]
			check(float(lane[3]) - float(lane[1]) >= c.x, "%s: the hatch's way in a container wide" % tag)
			for b: Array in out["blocks"]:
				check(not _overlap(b, lane) and not _overlap(b, aisle), "%s: nothing in the hatch's way or the aisle (%s)" % [tag, str(b)])
			var c_area := (h["bays"] as Array).size() * c.x * c.z
			var b_area := 0.0
			for rk: Array in h["racks"]:
				b_area += (float(rk[2]) - float(rk[0])) * (float(rk[3]) - float(rk[1]))
			check(c_area > b_area * 2.0, "%s: the containers' area the biggest (%.0f / %.1f m2)" % [tag, c_area, b_area])
			check(int(h["count"]) > 0 and int(h["count"]) < (h["slots"] as Array).size(), "%s: containers standing in some of the places" % tag)
			for bp: Vector3 in h["bays"]:
				for rk: Array in h["racks"]:
					check(float(rk[1]) > bp.z, "%s: the racks aft of the containers" % tag)
	check(with >= 10, "most big traders' holds take containers (%d; boxes only: %s)" % [with, str(only_boxes)])
	print("  (holds of boxes only: %s)" % str(only_boxes))
	EmpireHulls.finish()
	await tree.process_frame


# --- Boxes by hand (box_carriers.gd) ------------------------------------------------------------------

const CARRIERS := "res://scripts/world/station/box_carriers.gd"
const DT := 1.0 / 30.0


func _cosmos() -> Cosmos:
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)
	Cosmos.arrive_from = ""
	Galaxy.current_system = "atrapos"
	var c: Cosmos = load(Cosmos.SCENE).instantiate()
	tree.root.add_child(c)
	var t0 := Time.get_ticks_msec()
	while not c.build_settled() and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
	return c


## Docked at the first station, the port built, its people in; nothing running by itself (stepped by hand).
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
	for k in patience(600):
		await tree.process_frame
		if c.hangar.built and c.hangar._spawned >= c.hangar._staff.size():
			break
	return c.hangar.built


## A box bought, carried by a dock hand: out of the warehouse in its arms, across the deck, up your ship's ramp and in
## past its door, out of sight - back down empty-handed; sold, the other way. Never a box shown where none is held,
## never one out of sight but inside the warehouse or the ship; the hold's remainder past the containers in boxes.
func test_a_box_carried_by_hand_up_your_ramp() -> void:
	var c := await _cosmos()
	if not await _docked(c):
		c.queue_free()
		return
	var h := c.hangar
	h.process_mode = Node.PROCESS_MODE_DISABLED
	c.ship.process_mode = Node.PROCESS_MODE_DISABLED
	h._boxes_by_hand()
	var bc := h.get_node_or_null("BoxCarriers")
	if not check(bc != null and bc.get_script() == load(CARRIERS), "the port's hands' boxes (BoxCarriers)"):
		c.queue_free()
		return
	bc.process_mode = Node.PROCESS_MODE_DISABLED
	bc.set_meta("cosmos", c)
	if not h.people.any(func(q): return str(q["role"]) == "carrier"):
		h._person("carrier", "hall", 90)
	c.ship.set_legs(true)
	for k in 300:
		c.ship.interior._process(DT)
	check(not BC().ramp_of(h, c.ship).is_empty(), "your ramp down, walkable from the deck")
	# The hold's change: 24 * 2 + 6 units - two containers (the loaders') and three boxes (the hands').
	bc.call("_watch_yours", h)
	CosmosGame.data.add_item(str(Galaxy.COMMODITIES[0]), 24 * 2 + 6)
	bc.call("_watch_yours", h)
	check_eq(int(bc.call("pending")), 3, "three boxes to carry aboard")
	var seen := {}
	var bad := ""
	var top := -INF
	var wh := h.get_node_or_null("Warehouse") as Node3D
	for k in int(900.0 / DT):
		h._process(DT)
		bc._process(DT)
		if wh:
			wh._process(DT)
		c.ship.interior._process(DT)
		for p: Dictionary in h.people:
			if not p.has("bh"):
				continue
			var bh: Dictionary = p["bh"]
			var ph := str(bh["phase"])
			seen[ph] = true
			var n: Node3D = p["node"]
			var bx := n.get_node_or_null("Box") as MeshInstance3D
			var held := bool(bh.get("laden", false))
			if bx and bx.visible and not held:
				bad = "a box shown in empty hands (%s)" % ph
			if bx and held and not p.get("hidden", false) and not bx.visible:
				bad = "a box held but not shown (%s)" % ph
			if p.get("hidden", false) and not ph in ["in_store", "in_ship"]:
				bad = "out of sight in the open (%s)" % ph
			if ph == "in_ship" and c.ship.interior.to_local(h.to_global(n.position)).z > CosmosShipInterior.RAMP[1] - 1.0:
				bad = "out of sight but not past the door"
			if ph == "up":
				top = maxf(top, n.position.y)
		if int(bc.call("pending")) == 0 and h.people.all(func(q): return not q.has("bh") or str(q["bh"]["phase"]) == "idle"):
			break
	check(bad == "", bad)
	for ph in ["to_store", "in_store", "leave", "to_foot", "up", "in_ship", "down"]:
		check(seen.has(ph), "a hand's trip: %s" % ph)
	var rp: Dictionary = BC().ramp_of(h, c.ship)
	check(top > float(rp["foot"].y) + 0.5, "up the ramp's slope (%.2f m over the deck)" % top)
	check_eq(int(bc.call("pending")), 0, "all three carried aboard")
	# Sold: two boxes' worth - out the way they came.
	CosmosGame.data.remove_item(str(Galaxy.COMMODITIES[0]), 4)
	bc.call("_watch_yours", h)
	check_eq(int(bc.call("pending")), 2, "two boxes to carry ashore")
	c.queue_free()
	await tree.process_frame


func BC() -> GDScript:
	return load(CARRIERS)


## No cargo standing in the open hall: the port's stacks of crates are gone (its cargo's in the warehouse).
func test_no_crates_left_in_the_open_hall() -> void:
	var port := HangarLook.plan("athens", 80.0, 175.0)
	port.make([[0.0, CosmosStation.PAD_SMALL]], 7)
	var old := HangarLook.plan("athens", 80.0, 175.0, {"hall_crate_stacks": 1})
	old.make([[0.0, CosmosStation.PAD_SMALL]], 7)
	var spots: Array = port._spots.get("hall", [])
	check(spots.size() >= (old._spots.get("hall", []) as Array).size() and not spots.is_empty(), "the dock hands' places in the hall (%d)" % spots.size())
	var in_hall := func(pt: HangarLook.Port) -> int:
		return pt._blocks.filter(func(b): return (float(b[0]) + float(b[2])) * 0.5 < pt.xa).size()
	check(int(in_hall.call(old)) - int(in_hall.call(port)) >= 20, "no crates stacked about the hall (%d things in it, %d with the old stacks)" % [in_hall.call(port), in_hall.call(old)])


## A trader down its lift: its visit's manifest (Galaxy.plan_load) - the boxes of what it unloads carried down its
## ramp to the warehouse, of what it loads carried up into it - and it stays down while a hand's on its ramp or aboard.
func test_a_trader_s_boxes_by_its_manifest() -> void:
	var c := await _cosmos()
	c.dry_run = true
	for x in c.npc_ships:
		x.queue_free()
	c.npc_ships.clear()
	var st: CosmosStation = c.stations[0]
	var r := Galaxy.spawn_trader(str(st.record["id"]))
	r["system"] = c.system_id
	r["state"] = "docked"
	r["station"] = str(st.record["id"])
	r["live"] = false
	r["wait"] = 600.0
	var s: CosmosNpcShip = null
	for k in patience(300):
		c._sync_traders()
		s = c._flown.get(r["id"])
		if s:
			break
		await tree.process_frame
	if not check(s != null and not s.ramp_info().is_empty(), "a trader with a ramp, down its lift"):
		c.queue_free()
		return
	var good := str(Galaxy.COMMODITIES[0])
	r["planned"] = {"dest": str(st.record["id"]), "item": good}
	r["unload"] = {good: 6}            # (three boxes off)
	r["load"] = {good: 24 * 2 + 4}     # (two containers - the loaders' - and two boxes on)
	for k in 600:
		s._process(DT)
		if s._down > Cosmos.LIFT_DEPTH * 0.95 and s._ramp_k >= 1.0:
			break
	c._open_port(st, s.pad)
	var h := c.hangar
	for k in patience(600):
		await tree.process_frame
		if h.built and h._spawned >= h._staff.size():
			break
	h.process_mode = Node.PROCESS_MODE_DISABLED
	s.process_mode = Node.PROCESS_MODE_DISABLED
	s._pad_t = Cosmos.LIFT_TIME + Cosmos.HATCH_TIME + 1.0
	s._pad_stay = 3000.0   # (time enough - till a hand's aboard: then its time's made nearly up)
	var bc: Node = load(CARRIERS).call("of", h)
	bc.process_mode = Node.PROCESS_MODE_DISABLED
	bc.set_meta("cosmos", c)
	if not h.people.any(func(q): return str(q["role"]) == "carrier"):
		h._person("carrier", "hall", 90)
	bc.call("_watch_traders", h)
	check_eq(int(bc.call("pending")), 5, "its manifest's boxes: three off, two on")
	var outs := 0
	var ins := 0
	var held := true
	var left := false
	var wh := h.get_node_or_null("Warehouse") as Node3D
	for k in int(1500.0 / DT):
		h._process(DT)
		bc._process(DT)
		if wh:
			wh._process(DT)
		var aboard := false
		for p: Dictionary in h.people:
			if not p.has("bh"):
				continue
			var bh: Dictionary = p["bh"]
			var ph := str(bh["phase"])
			if ph in ["up", "in_ship", "down"]:
				aboard = true
			var last := str(p.get("t_last", ""))
			if last == "in_ship" and ph == "down":
				if bool(bh["laden"]):
					outs += 1
				else:
					ins += 1
			p["t_last"] = ph
		if aboard and s._pad_stay > 2000.0:
			s._pad_stay = s._pad_t + Cosmos.LIFT_TIME + Cosmos.HATCH_TIME + 2.8   # (its time up while a hand's aboard)
		s._process(DT)
		if aboard and (s._pad_phase != 3 or s._ramp_k < 0.99):
			held = false
		if s._pad_phase != 3:
			left = true
			break
		if int(bc.call("pending")) == 0 and h.people.all(func(q): return not q.has("bh") or str(q["bh"]["phase"]) == "idle"):
			break
	check(outs >= 1, "boxes carried down its ramp (%d)" % outs)
	check(held, "it stayed down, its ramp down, while a hand was on it or aboard")
	check(outs + ins >= 1 and (left or outs + ins == 5), "its boxes carried, or its time up (%d off, %d on)" % [outs, ins])
	c.queue_free()
	await tree.process_frame
