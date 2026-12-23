extends TestCase
## The computer's ships in flight (cosmos_npc_ship.gd, ship_nav.gd): level before they come to a station, round worlds
## and the star with room to spare, slowly turned.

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


## A trader of `emp` at `at`, bound for `to`, turned any way round.
func _trader(c: Cosmos, emp: String, at: Vector3, to: Node3D) -> CosmosNpcShip:
	for x in c.npc_ships:
		x.queue_free()
	c.npc_ships.clear()
	var t := CosmosNpcShip.new()
	t.setup("trader", c, 7, emp)
	c.world.add_child(t)
	c.npc_ships.append(t)
	t.dest = to
	t.global_position = at
	return t


func test_upside_down_ship_comes_level_before_its_pad() -> void:
	var c := await _cosmos()
	c.dry_run = true
	var st := c.station_near()
	var t := _trader(c, str(st.record.get("empire", "")), st.to_global(Vector3(0, 900, st.reach + 9000.0)), st)
	t.look_at(st.global_position, -st.global_basis.y)   # (on its back)
	var sat := false
	var tilt_near := -1.0
	var fastest := 0.0
	var was := t.global_basis.get_rotation_quaternion()
	for k in 15000:
		t._process(DT)
		var q := t.global_basis.get_rotation_quaternion()
		fastest = maxf(fastest, was.angle_to(q) / DT)
		was = q
		if t._pad_phase in [2, 5] and tilt_near < 0.0:
			tilt_near = rad_to_deg(t.global_basis.y.angle_to(st.global_basis.y))
		if t._pad_phase == 3:
			sat = true
			break
	check(sat, "it set down on a pad")
	check(tilt_near >= 0.0 and tilt_near < 20.0, "upright before it's over its pad or in at the mouth (%.0f degrees off)" % tilt_near)
	check(fastest < 0.85, "never spun round fast (%.2f rad/s at most)" % fastest)
	c.queue_free()
	await _frames(2)


func test_ships_keep_off_worlds_and_the_star() -> void:
	var c := await _cosmos()
	c.dry_run = true
	var nav := load("res://scripts/world/space/ship_nav.gd") as GDScript
	for b: Array in nav.bodies(c):
		var o: Vector3 = (b[0] as Node3D).global_position
		var r := float(b[1])
		var end := Node3D.new()   # (straight through the middle: to the far side of it)
		c.world.add_child(end)
		end.set_meta("jump_to", "x")
		var d := Vector3(0.3, 0.12, 1).normalized()
		var off := r * 3.0 + 12000.0
		end.global_position = o - d * off
		var t := _trader(c, "minoa", o + d * off, end)
		t.look_at(o, Vector3.UP)
		t.velocity = d * -4000.0
		var least := INF
		var there := false
		for k in 20000:
			t._process(DT)
			least = minf(least, t.global_position.distance_to(o))
			if t.global_position.distance_to(end.global_position) < 700.0:
				there = true
				break
		var room: float = r * (1.7 if b[2] else 1.0) + (0.0 if b[2] else minf(1000.0, r * 0.2))
		check(least > room, "round %s: %.0f m from its middle, its radius %.0f" % [(b[0] as Node3D).name, least, r])
		check(there, "...and on to where it was going")
		check(nav.clear_of(c, o + Vector3(10, 0, 0)).distance_to(o) > r, "none put inside it")
		t.queue_free()
		c.npc_ships.clear()
		end.queue_free()
	c.queue_free()
	await _frames(2)
