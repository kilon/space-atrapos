extends TestCase
## Shots on a planet fly as real bullets (CosmosBolt.ballistic / _fly): the gun's muzzle speed, the air's drag, the
## world's gravity, damage from the energy left, carried their range. (No world loaded: the flight stepped by hand.)


func _bolt(muzzle: float, drag: float, reach: float, planet: Node3D = null) -> CosmosBolt:
	var b := CosmosBolt.new()
	b.damage = 20.0
	b.ballistic(Vector3(1, 0, 0), muzzle, drag, reach)
	b.get_meta("ball")["pl"] = planet if planet != null else false
	return b


## Flies `b` from `at` till it's carried `dist` m (or is spent): [where, time taken, spent?].
func _fly_to(b: CosmosBolt, at: Vector3, dist: float, dt := 1.0 / 120.0) -> Array:
	var t := 0.0
	var start := at
	while start.distance_to(at) < dist and t < 10.0:
		var nx: Vector3 = b._fly(at, dt)
		t += dt
		if nx == Vector3.INF:
			return [at, t, true]
		at = nx
	return [at, t, false]


func test_rifle_and_pistol_speeds() -> void:
	var rifle: Dictionary = Gear.FOOT["laser_rifle"]
	var pistol: Dictionary = Gear.FOOT["bolt_pistol"]
	check(float(rifle["muzzle"]) >= 700.0 and float(rifle["muzzle"]) <= 1000.0, "a rifle's muzzle speed is a real rifle's (%.0f m/s)" % float(rifle["muzzle"]))
	check(float(pistol["muzzle"]) >= 250.0 and float(pistol["muzzle"]) <= 450.0, "a pistol's is a real pistol's (%.0f m/s)" % float(pistol["muzzle"]))
	check(float(Gear.FOOT["rail_rifle"]["muzzle"]) > float(rifle["muzzle"]), "the railgun's slug the fastest")
	for id in Gear.FOOT:
		var e: Dictionary = Gear.FOOT[id]
		if e.get("slot", "") == "weapon" and not bool(e.get("melee", false)):
			check(float(e.get("muzzle", 0.0)) > 0.0 and float(e.get("drag", 0.0)) > 0.0, "%s: muzzle speed and drag" % id)
	check(Gear.weapon_stats("x").has("muzzle"), "the walker's weapon stats carry them")


func test_drag_slows_it_as_a_bullet() -> void:
	var b := _bolt(900.0, 0.0011, 2000.0)
	var r := _fly_to(b, Vector3.ZERO, 500.0)
	var want := 900.0 * exp(-0.0011 * 500.0)   # (quadratic drag: v(x) = v0 e^(-k x))
	var v := b.velocity.length()
	check(absf(v - want) / want < 0.05, "after 500 m it's slowed to %.0f m/s (a bullet's %.0f)" % [v, want])
	check(float(r[1]) > 500.0 / 900.0, "and took longer than at its muzzle speed (%.2f s)" % float(r[1]))
	check(b.damage < 20.0 and absf(b.damage - 20.0 * pow(v / 900.0, 2.0)) < 0.5, "hitting with the energy it has left (%.1f of 20)" % b.damage)
	b.free()


func test_gravity_drops_it() -> void:
	var pl := Node3D.new()
	tree.root.add_child(pl)
	pl.global_position = Vector3(0, -3000.0, 0)   # (a world below: its pull straight down)
	var b := _bolt(900.0, 0.0011, 2000.0, pl)
	var r := _fly_to(b, Vector3.ZERO, 300.0)
	var at: Vector3 = r[0]
	var t: float = r[1]
	var want := 0.5 * CosmosWalker.GRAVITY * t * t
	check(at.y < -0.1 and absf(-at.y - want) / want < 0.15, "at 300 m it has dropped %.2f m (gravity's %.2f)" % [-at.y, want])
	b.free()
	pl.free()


func test_it_carries_its_range_then_is_gone() -> void:
	var b := _bolt(370.0, 0.0022, 400.0)
	var r := _fly_to(b, Vector3.ZERO, 5000.0)
	check(bool(r[2]), "spent")
	check(absf((r[0] as Vector3).length() - 400.0) < 10.0, "after its range (%.0f m)" % (r[0] as Vector3).length())
	b.free()
	var arrow := _bolt(95.0, 0.0012, 5000.0)
	var ra := _fly_to(arrow, Vector3.ZERO, 50.0)
	check(not bool(ra[2]), "an arrow, slow from the start, still flies")
	arrow.free()


func test_spell_flies_straight() -> void:
	var b := _bolt(900.0, 0.0011, 2000.0)
	b.spell()
	check(not b.has_meta("ball") and is_equal_approx(b.velocity.length(), CosmosBolt.SPEED), "a demon's fire: straight, at its own slow speed")
	b.free()
