extends TestCase
## On foot aboard a ship, the camera behind you (CosmosCam._follow_walker, Cosmos.aboard_cam): walked from the
## bridge down the stair, along the decks' corridors, through the boarding bay and down the ramp to the ground - and
## back up again - in your own ship and in a trader. The camera kept inside the rooms (never in a wall, through a
## floor or up in the hull), never jumping, and the ramp walked down onto the ground.

const JUMP := 0.6     # m: the most the camera may move in a frame beyond what you moved
const WALL := 0.08    # m: how far into a wall, a floor or a ceiling counts as through it
const TURN := 0.05    # rad a frame the walker turns towards its next point

var _old_system := ""
var _frame := 0


func setup() -> void:
	_old_system = Galaxy.current_system
	if Galaxy.systems.is_empty():
		Galaxy._new_game_begin(true, false)
	Cosmos.arrive_from = ""


func teardown() -> void:
	Galaxy.current_system = _old_system
	Cosmos.arrive_from = ""


func _cosmos() -> Cosmos:
	Galaxy.current_system = "atrapos"
	var c: Cosmos = load(Cosmos.SCENE).instantiate()
	tree.root.add_child(c)
	var t0 := Time.get_ticks_msec()
	while not c.build_settled() and Time.get_ticks_msec() - t0 < patience(30000):
		await tree.process_frame
	return c


func _landed(c: Cosmos) -> void:
	var i := 0
	for j in c.planets.size():
		if (c.planets[j] as CosmosPlanet).shape.sea == 1:
			i = j
			break
	c.warp_to(i, 40.0, 0.0, 0.0, c.land_up(i))
	c.land()
	for k in 200:
		c.ship._process(1.0 / 30.0)


## The stairs of a ship's insides (the walker's form) and its decks' floors.
static func _stairs(d: Node3D) -> Array:
	if d is CosmosNpcInterior:
		var out: Array = []
		for k in range(1, (d as CosmosNpcInterior).deck_count()):
			out.append((d as CosmosNpcInterior).stair_to(k))
		return out
	return [d.stair_w()]


static func _floors(d: Node3D) -> Array:
	if d is CosmosNpcInterior:
		var out: Array = []
		for k in (d as CosmosNpcInterior).deck_count():
			out.append((d as CosmosNpcInterior).deck_y(k))
		return out
	return [CosmosShipInterior.FLOOR, CosmosShipInterior.UP]


static func _hinge(d: Node3D) -> float:
	return (d as CosmosNpcInterior).z_aft if d is CosmosNpcInterior else float(CosmosShipInterior.RAMP[1])


## Ship-space `p` in the open space of its rooms (a deck's room, a stairwell over its treads, the lift's shaft),
## `m` clear of their walls, floors and ceilings? (The test's own reading of the rooms, from their walkers' queries.)
static func _in_rooms(d: Node3D, p: Vector3, m: float) -> bool:
	for st: Array in _stairs(d):
		if not st.is_empty() and ShipInteriorLook.over_stair(st, p) and p.y > ShipInteriorLook.stair_y(st, p.z) and p.y < float(d.ceiling_y(Vector3(p.x, float(st[5]) + 0.7, p.z))) - m:
			return true
	var lf: Array = d.lift_w()
	if not lf.is_empty() and ShipInteriorLook.in_shaft(lf, p) and p.y > float(d.lift_y()) and p.y < float(d.ceiling_y(p)) - m:
		return true
	for y: float in _floors(d):
		if p.y < y + m:
			continue
		var q := Vector3(p.x, y + 0.7, p.z)
		var c: Vector3 = d.confine(q, m)
		if Vector2(c.x - q.x, c.z - q.z).length() < 0.02 and p.y < float(d.ceiling_y(q)) - m:
			return true
	return false


## Walks the walker through ship-space `route` (points on its decks, [x, z]) - each frame the camera checked: in the
## rooms while it's aboard, out of the hull's solid once it's out past the door; no jump. Returns the worst found.
func _walk(c: Cosmos, d: Node3D, route: Array, what: String) -> Dictionary:
	var w := c.walker
	var worst := {"out": 0, "frames": 0, "jump": 0.0, "where": "", "stuck": ""}
	var prev_cam := Vector3.INF
	var prev_w := Vector3.INF
	var ship: Node3D = (d as CosmosNpcInterior).ship if d is CosmosNpcInterior else c.ship
	var g: CosmosHullGrid = ship.get_meta("hull_grid") if ship.has_meta("hull_grid") else null
	for i in route.size():
		var to: Vector2 = route[i]
		var t0 := Time.get_ticks_msec()
		var n := 0
		var best := INF
		while true:
			var l := d.to_local(w.global_position)
			var flat := Vector2(to.x - l.x, to.y - l.z)
			if flat.length() < 0.3:
				break
			if Time.get_ticks_msec() - t0 > patience(20000) or n > 2400:
				worst["stuck"] = "%s: stuck short of point %d %s at %s" % [what, i, str(to), str(l)]
				w.drive = {}
				return worst
			if n > 0 and n % 120 == 0:
				if flat.length() > float(best) - 0.1 and i < route.size() - 1:
					break   # (no nearer in 120 frames - a corner of the way cut: on to the next)
				best = flat.length()
			var hd: Vector3 = d.global_basis * Vector3(flat.x, 0.0, flat.y).normalized()
			hd = (hd - w.up() * hd.dot(w.up())).normalized()
			var ang := w.heading.signed_angle_to(hd, w.up())
			w.heading = w.heading.rotated(w.up(), clampf(ang, -TURN, TURN)).normalized()   # (turned as a mouse turns it - not at once)
			w.drive = {"move": Vector2(0.0, 1.0)}
			_frame += 1
			c.cam._pitch = 0.3 + 0.3 * sin(_frame * 0.03)   # (the view tipped up and down as you go)
			await tree.process_frame
			n += 1
			var cl := d.to_local(c.cam.global_position)
			var wl := d.to_local(w.global_position)
			if prev_cam != Vector3.INF:
				# (drawn in along the line to your head - a wall, a door's lintel coming between - is no jump; a move
				# sideways or out is: the old offset from your head, made the new one's length, against the new)
				var v0 := prev_cam - (prev_w + Vector3(0, 1.55, 0))
				var v1 := cl - (wl + Vector3(0, 1.55, 0))
				var j := (v1 - v0 * (v1.length() / maxf(v0.length(), 0.001))).length() + maxf(v1.length() - v0.length(), 0.0)
				if j > float(worst["jump"]):
					worst["jump"] = j
					worst["jump_at"] = "%s %s -> %s (you at %s)" % [what, str(prev_cam), str(cl), str(wl)]
			prev_cam = cl
			prev_w = wl
			if w.deck != d:
				continue   # (off the ship: the ground's camera)
			worst["frames"] = int(worst["frames"]) + 1
			if (cl - (wl + Vector3(0, 1.55, 0))).length() < 1.2:
				worst["close"] = int(worst.get("close", 0)) + 1   # (drawn in close over your head)
			var ok := true
			if cl.z > _hinge(d):
				ok = g == null or not g.hits(ship.to_local(c.cam.global_position), 0.0, ship.door_box())   # (out past the door: out of the hull)
			else:
				ok = _in_rooms(d, cl, -WALL)
			if not ok:
				worst["out"] = int(worst["out"]) + 1
				if str(worst["where"]) == "":
					worst["where"] = "%s: camera at %s, you at %s" % [what, str(cl), str(wl)]
	w.drive = {}
	return worst


func _report(r: Dictionary, what: String) -> void:
	print("  %s: %d of %d frames aboard with the camera out of the rooms (first: %s), %d drawn in close; worst jump %.2f m (%s) %s" % [what, r["out"], r["frames"], r["where"], r.get("close", 0), r["jump"], r.get("jump_at", ""), r["stuck"]])
	check(str(r["stuck"]) == "", str(r["stuck"]))
	check(int(r["frames"]) > 100, "%s: walked aboard (%d frames)" % [what, r["frames"]])
	check(int(r["out"]) == 0, "%s: the camera in the rooms all the way (%d frames out; first %s)" % [what, r["out"], r["where"]])
	check(float(r["jump"]) < JUMP, "%s: the camera never jumps (%.2f m: %s)" % [what, r["jump"], r.get("jump_at", "")])


func test_own_ship_stairs_corridors_and_ramp() -> void:
	var c := await _cosmos()
	c.dry_run = true
	_landed(c)
	c.get_out()
	var inside := c.ship.interior
	var t0 := Time.get_ticks_msec()
	while not inside.built and Time.get_ticks_msec() - t0 < patience(20000):
		await tree.process_frame
	inside.set_ramp(true)
	inside.door_t = 1.0
	inside.ramp_t = 1.0
	inside._process(0.0)
	CosmosHullGrid.now(c.ship)
	await tree.process_frame
	var st: Array = CosmosShipInterior.stair_w()
	var xs := (float(st[0]) + float(st[1])) * 0.5
	var foot: float = inside.foot_z()
	# The bridge aft through the quarters, down the stair, along the hold and the engine room, through the bay, down the ramp.
	var down := [Vector2(0, -14), Vector2(0, float(st[2]) - 0.2), Vector2(xs, float(st[2]) - 0.3), Vector2(xs, float(st[3]) + 0.8),
		Vector2(0, 10.0), Vector2(0, 17.0), Vector2(0, 19.5), Vector2(0, 22.0), Vector2(0, foot + 2.5)]
	var r := await _walk(c, inside, down, "your ship, down")
	_report(r, "your ship, bridge to ramp")
	var w := c.walker
	check(w.deck == null and w.planet != null, "down the ramp: off it, onto the ground")
	if w.deck == null and w.planet:
		check(absf(w.height_above_ground()) < 0.3 and w.on_ground, "on the ground at the ramp's foot (%.2f m over it)" % w.height_above_ground())
	# And back: up the ramp, through the bay, up the stair to the bridge.
	var up := [Vector2(0, foot - 1.0), Vector2(0, 20.0), Vector2(0, 17.0), Vector2(xs, float(st[3]) + 1.0), Vector2(xs, float(st[2]) - 0.3),
		Vector2(0, float(st[2]) - 0.2), Vector2(0, -2.0), Vector2(0, -15.0)]
	r = await _walk(c, inside, up, "your ship, up")
	_report(r, "your ship, ramp to bridge")
	check(w.deck == inside and inside.deck_at(inside.to_local(w.global_position)) == 1, "back aboard, on the upper deck")
	c.queue_free()
	await tree.process_frame
	await tree.process_frame


func test_trader_stairs_corridors_and_ramp() -> void:
	var c := await _cosmos()
	c.dry_run = true
	_landed(c)
	c.disembark()
	var w := c.walker
	var x := CosmosNpcShip.new()
	x.setup("trader", c, 5, "sparta", "trader")
	c.world.add_child(x)
	x.set_process(false)
	x._make_gear()
	x._gear_k = 1.0
	x._ramp_k = 1.0
	x._gear_show()
	x.traffic = RefCounted.new()   # (a town's pad's ship: walked off its ramp onto the ground)
	c.npc_ships.append(x)
	# (stood on the ground 40 m off your ship, upright)
	var pl := w.planet
	var u := pl.to_local(w.global_position).normalized()
	var side := (w.global_basis.x - pl.dir_world(u) * w.global_basis.x.dot(pl.dir_world(u))).normalized()
	var at := pl.to_local(w.global_position + side * 40.0)
	var au := at.normalized()
	var ground := pl.to_global(au * (pl.radius + pl.ground_at(au * pl.radius)))
	var up_w := pl.dir_world(au)
	x.global_transform = Transform3D(Basis.looking_at(-side.cross(up_w).normalized(), up_w), ground + up_w * x.rest_height())
	var inn := x.make_interior()
	var t0 := Time.get_ticks_msec()
	while not inn.built and Time.get_ticks_msec() - t0 < patience(20000):
		await tree.process_frame
	if not check(inn.ok and inn.deck_count() >= 2, "the trader's rooms in, two decks or more"):
		c.queue_free()
		return
	CosmosHullGrid.now(x)
	w.global_position = inn.to_global(Vector3(0, inn.sill, inn.z_aft - 1.0))
	w.set_deck(inn)
	c.cam.walker = w
	await tree.process_frame
	var st := inn.stair_w()
	var xs := (float(st[0]) + float(st[1])) * 0.5
	var y1 := inn.deck_y(1)
	var fore := Vector3(0, y1, float(st[2]) - 2.0)   # (up the stair and on forward along the upper deck)
	var route: Array = []
	for q: Vector3 in CosmosNpc.deck_path(inn, Vector3(0, inn.sill, inn.z_aft - 1.0), inn.confine(fore, 0.5)):
		route.append(Vector2(q.x, q.z))
	var r := await _walk(c, inn, route, "trader, up")
	_report(r, "trader, bay to bridge")
	check(inn.level_of(inn.to_local(w.global_position)) >= 1, "up on its upper deck")
	route = []
	for q: Vector3 in CosmosNpc.deck_path(inn, inn.to_local(w.global_position), Vector3(0, inn.sill, inn.z_aft - 0.8)):
		route.append(Vector2(q.x, q.z))
	route.append(Vector2(0, inn.foot.z + 2.0))
	r = await _walk(c, inn, route, "trader, down")
	_report(r, "trader, bridge to ramp")
	check(w.deck == null and w.planet != null, "down its ramp: off it, onto the ground")
	for k in 60:   # (its ramp's foot on the ground where the ship stands - a step down off it where the ground falls away)
		await tree.process_frame
	if w.deck == null and w.planet:
		check(absf(w.height_above_ground()) < 0.3, "on the ground at its ramp's foot (%.2f m over it)" % w.height_above_ground())
	c.queue_free()
	await tree.process_frame
	await tree.process_frame
