extends TestCase
## The pirate camps' gates: a palisade with side gates as well as the main one, and the way in or out of a camp always
## through one (pirate_director.route / _route_2d) - never into the stakes. Also each person's own rhythm (npc_tactics.jitter).

const PD := "res://scripts/world/life/pirate_director.gd"
const TACT := "res://scripts/world/life/npc_tactics.gd"


func test_layout_has_side_gates() -> void:
	var lay: Dictionary = load("res://scripts/sim/pirate_empire.gd").layout(1234, 12, [14.0, 10.0])
	check(lay.has("gates") and (lay["gates"] as Array).size() >= 2, "gates besides the main one: %d" % (lay.get("gates", []) as Array).size())
	check(lay.has("ring") and float(lay["ring"]) > 20.0, "the wall's radius kept")
	var cen := Vector2(lay["centre"].x, lay["centre"].z)
	for g: Vector3 in lay["gates"]:   # (a gap in the posts at each gate)
		var gp := Vector2(g.x, g.z)
		var near := 99.0
		for p: Vector3 in lay["posts"]:
			near = minf(near, Vector2(p.x, p.z).distance_to(gp))
		check(near > 2.0, "no post in the gate at %s (nearest %.1f m)" % [gp - cen, near])


## Walks p toward q a step at a time on the routed way: it must get there, crossing the wall only at a gate.
func _walk(p: Vector2, q: Vector2, R: float, gang: Array) -> Array:
	var D: GDScript = load(PD)
	var bad := 0
	for i in 4000:
		var t: Vector2 = D._route_2d(p, q, R, gang)
		var d := t - p
		if d.length() < 0.05 and t.is_equal_approx(q):
			break
		var np := p + d.normalized() * minf(0.25, d.length())
		if (p.length() < R) != (np.length() < R):   # (through the wall's line: a gate's there?)
			var ok := false
			for a in gang:
				if absf(angle_difference(np.angle(), float(a))) * R < 2.6:   # (GATE_HALF 2.4 m either side; the gap's wider)
					ok = true
			if not ok:
				bad += 1
		p = np
	return [p, bad]


func test_ways_go_through_gates() -> void:
	var R := 40.0
	var gang := [0.0, PI * 0.5, PI, -PI * 0.5]
	var cases := [[Vector2(10, 5), Vector2(-20, 70)], [Vector2(-30, -10), Vector2(60, 30)], [Vector2(70, 5), Vector2(-5, 3)],
		[Vector2(55, 30), Vector2(-60, -25)], [Vector2(0, 0), Vector2(0.5, -90)]]
	for cs in cases:
		var r := _walk(cs[0], cs[1], R, gang)
		check((r[0] as Vector2).distance_to(cs[1]) < 1.0, "%s -> %s: got there (%s)" % [cs[0], cs[1], r[0]])
		check_eq(int(r[1]), 0, "%s -> %s: never through the stakes" % [cs[0], cs[1]])


func test_rhythm_per_person() -> void:
	var T: GDScript = load(TACT)
	var seen := {}
	for i in 12:
		var o := Node.new()
		var j := float(T.jitter(o))
		check(j >= 0.92 and j <= 1.08, "within 0.92..1.08: %.3f" % j)
		check_eq(T.jitter(o), j, "the same for the same person")
		seen[snappedf(j, 0.01)] = true
		o.free()
	check(seen.size() > 3, "not all alike: %d values" % seen.size())
