extends TestCase
## A station port's cargo loader (scripts/world/station/hangar_loader.gd, its look loader_look.gd): docked, what
## comes into the hold is carried to your ship's cargo door - the hatch opened, the forks up to its sill, the crate
## in, the hatch shut after the last trip; what goes out comes back the same way; it waits for you in its way and
## never drives into the ship.

const LOADER := "res://scripts/world/station/hangar_loader.gd"
const LOOK := "res://scripts/world/looks/loader_look.gd"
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


func test_its_look() -> void:
	var d: Dictionary = (load(LOOK) as GDScript).call("build", 0, {})
	for k in ["body", "mast", "forks"]:
		check(d[k] is ArrayMesh and (d[k] as ArrayMesh).get_surface_count() > 0, "its %s" % k)
	check(float(d["lift_max"]) >= 3.6, "its forks reach a ship's cargo door's sill (%.1f m)" % float(d["lift_max"]))
	var LL := load(LOOK) as GDScript
	check(float(LL.call("stage_y", 0.2)) == 0.0 and float(LL.call("stage_y", float(d["lift_max"]))) > 1.5, "the inner stage slides up only for the high lifts")


func test_a_purchase_is_carried_to_the_cargo_door() -> void:
	var c := await _cosmos()
	c.dry_run = true
	check(c.request_dock(true), "a pad granted")
	for k in 900:
		c._docking(DT)
		c.ship._process(DT)
		if c.docked and c._dock.is_empty():
			break
	check(c.docked and c.hangar != null, "docked: in the port")
	if c.hangar == null:
		c.queue_free()
		return
	for k in patience(300):
		await tree.process_frame
		if c.hangar.built:
			break
	c._port_loader()
	var ld := c.hangar.get_node_or_null("Loader") as Node3D
	if not check(ld != null, "the port's loader made"):
		c.queue_free()
		return
	ld.process_mode = Node.PROCESS_MODE_DISABLED   # (stepped by hand: simulated time)
	ld.call("_watch")
	var api: bool = c.ship.has_method("cargo_door")
	var cd: Dictionary = c.ship.call("cargo_door") if api else {"at": Vector3(7.6, -1.4, -7.0)}
	var side := absf((cd["at"] as Vector3).x)
	# A purchase: 9 units - three trips.
	CosmosGame.data.add_item(str(Galaxy.COMMODITIES[0]), 9)
	ld.call("_watch")
	check(ld.call("busy") and int((ld.get("_queue") as Array).size()) + (1 if str(ld.get("_trip")) != "" else 0) == 3, "a trip for every few units (%d)" % (ld.get("_queue") as Array).size())
	var opened := false
	var slid := 0
	var last_phase := ""
	var inside_hull := false
	var raised := false
	for k in int(240.0 / DT):
		ld.call("step", DT)
		c.ship._process(DT)   # (its hatch swinging)
		var ph := str(ld.get("_phase"))
		if ph != last_phase and last_phase == "slide":
			slid += 1
		last_phase = ph
		if api and float(c.ship.call("cargo_open_k")) > 0.98:
			opened = true
		if ph == "slide" and absf(float(ld.get("_h")) - float((ld.get("_door") as Dictionary)["sill"])) < 0.05:
			raised = true
		for corner in [Vector3(-0.8, 0.5, -1.4), Vector3(0.8, 0.5, -1.4), Vector3(-0.8, 0.5, 1.9), Vector3(0.8, 0.5, 1.9), Vector3.ZERO]:
			var l: Vector3 = c.ship.to_local(ld.to_global(corner))
			if absf(l.x) < side - 0.2 and l.z > -28.0 and l.z < 22.4:
				inside_hull = true
		if not ld.call("busy"):
			break
	check(slid == 3, "three crates across into the hold (%d)" % slid)
	check(raised, "its forks up to the door's sill for each")
	check(not inside_hull, "never into the ship's hull")
	check(not ld.call("busy") and (ld.position - Vector3((ld.get("_door") as Dictionary)["home"])).length() < 0.2, "back at its stack, done")
	if api:
		check(opened, "the cargo door opened for it")
		for k in 120:
			c.ship._process(DT)
		check(float(c.ship.call("cargo_open_k")) < 0.02, "the cargo door shut after the last trip")
	else:
		check(false, "the ship's cargo door (cargo_door / set_cargo_open / cargo_open_k) - not in yet")
	# Sold: out the same way - and you in its way, it waits.
	CosmosGame.data.remove_item(str(Galaxy.COMMODITIES[0]), 4)
	ld.call("_watch")
	check(str((ld.get("_queue") as Array).front()) == "out", "a sale: a trip out")
	c.disembark()
	var w := c.walker
	var waited := false
	for k in int(120.0 / DT):
		if str(ld.get("_phase")) == "out_to_door" and w != null and not waited:
			var d: Vector3 = (ld.get("_door") as Dictionary)["stand"]
			var mid := ld.position.lerp(d, 0.5)
			if ld.position.distance_to(d) > 6.0:
				w.global_position = c.hangar.to_global(ld.position + (d - ld.position).normalized() * 2.0)
				var p0 := ld.position
				var w0 := float(ld.get("waits"))
				for j in 30:
					ld.call("step", DT)
				waited = float(ld.get("waits")) > w0 and ld.position.distance_to(p0) < 0.5
				w.global_position = c.hangar.to_global(mid + Vector3(30, 0, 0))
		ld.call("step", DT)
		c.ship._process(DT)
		if not ld.call("busy"):
			break
	check(waited, "it waits for you in its way")
	check(not ld.call("busy"), "the crate out and back to its stack")
	c.queue_free()
	await tree.process_frame
