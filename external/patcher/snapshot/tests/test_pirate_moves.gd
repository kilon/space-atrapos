extends TestCase
## The riflemen's moves (moves.gd's gun clips, npc_tactics.gd's gait): a run, an aimed advance, a backpedal, side-steps
## that never cross the feet, the butt-stroke and the kick, a flinch and a fall that keep the rifle - each gait's stride
## matching the pace the game moves it at (no sliding feet), and the gait chosen by the way it moves against the way it
## faces.

const BUILD := "res://scripts/world/models/android/build.gd"
const RIG := "res://scripts/world/models/android/rig.gd"
const MOVES := "res://scripts/world/models/android/moves.gd"
const TACT := "res://scripts/world/life/npc_tactics.gd"

var _clips := {}


func _pirate() -> Dictionary:
	if _clips.is_empty():
		var skin: Object = load(BUILD).load_skin("pirate")
		var r = load(RIG).for_skin(skin)
		_clips = load(MOVES).new(r).clips("pirate")
	return _clips


func test_the_pirates_moves_are_all_there() -> void:
	var c := _pirate()
	for k in ["idle", "run", "gun_run", "gun_aim", "gun_advance", "gun_back", "gun_strafe_l", "gun_strafe_r", "gun_butt", "gun_kick",
			"gun_hit", "gun_ko", "gun_walk", "gun_idle", "fire"]:
		check(c.has(k), "the pirate has %s" % k)
	for k in ["gun_run", "gun_advance", "gun_back", "gun_strafe_l", "gun_strafe_r", "gun_aim"]:
		check(bool(c.get(k, {}).get("loop", false)) and bool(c.get(k, {}).get("gun", false)), "%s loops, the rifle in hand" % k)
	check(int((c["gun_butt"]["marks"] as Dictionary).get("hit", -1)) == 8 and int((c["gun_kick"]["marks"] as Dictionary).get("hit", -1)) == 6,
			"the strikes land on their frames")


## The ground speed a cycle gives: how fast the foot on the ground slides back under the body (m/s) - along `axis`
## (1 forward, 0 to its left), the foot's "w" target.
func _stance_speed(poses: Array, axis: int) -> float:
	var sum := 0.0
	var cnt := 0
	for i in poses.size():
		var a: Dictionary = poses[i]
		var b: Dictionary = poses[(i + 1) % poses.size()]
		for f in ["footL", "footR"]:
			var pa: Vector3 = a[f][1]
			var pb: Vector3 = b[f][1]
			if a[f][0] == "w" and pa.z < 0.004 and pb.z < 0.004:
				var d: float = (pb[axis] - pa[axis]) * 30.0
				if absf(d) > 0.05:
					sum += absf(d)
					cnt += 1
	return sum / maxf(cnt, 1)


func test_each_gait_s_stride_matches_its_pace() -> void:
	var c := _pirate()
	var gait: Dictionary = load(TACT).GAIT
	for k in [["gun_walk", 1], ["gun_advance", 1], ["gun_back", 1], ["gun_run", 1], ["run", 1], ["gun_strafe_l", 0], ["gun_strafe_r", 0]]:
		var v := _stance_speed(c[k[0]]["poses"], k[1])
		check(absf(v - float(gait[k[0]])) < float(gait[k[0]]) * 0.15, "%s: the planted foot moves %.2f m/s - its pace %.2f" % [k[0], v, gait[k[0]]])


func test_side_steps_never_cross_the_feet() -> void:
	var c := _pirate()
	for k in ["gun_strafe_l", "gun_strafe_r"]:
		var worst := INF
		var widest := 0.0
		for p: Dictionary in c[k]["poses"]:
			var gap: float = (p["footL"][1] as Vector3).x - (p["footR"][1] as Vector3).x
			worst = minf(worst, gap)
			widest = maxf(widest, gap)
		check(worst > 0.15 and widest < 0.75, "%s: the left foot always left of the right (%.2f .. %.2f m apart)" % [k, worst, widest])
	var l0: Vector3 = c["gun_strafe_l"]["poses"][0]["footL"][1]
	var l1: Vector3 = c["gun_strafe_l"]["poses"][3]["footL"][1]
	check(l1.x > l0.x and l1.z > 0.0, "to the left: the left foot leads, lifted, out to the left")


func test_shot_down_the_rifle_falls_to_the_ground() -> void:
	var c := _pirate()
	var ps: Array = c["gun_ko"]["poses"]
	var g0: Array = ps[0]["gun"]
	var g1: Array = ps[-1]["gun"]
	check(g0 != null and g0[4] == "both", "in both hands at first")
	check(g1 != null and g1[0] == "w" and g1[4] == "none" and (g1[1] as Vector3).z < 0.1, "at the end: let go, on the ground (%s)" % str(g1))
	var h: Array = c["gun_hit"]["poses"]
	check(h.all(func(p): return p["gun"] != null and p["gun"][4] == "both"), "hit: the rifle kept in both hands")


class FakeNpc extends Node3D:
	var role := "pirate"
	var weapon := ""
	var _anim: AnimationPlayer


func test_the_gait_follows_the_way_it_moves() -> void:
	var T = load(TACT)
	var n := FakeNpc.new()
	n._anim = AnimationPlayer.new()
	var lib := AnimationLibrary.new()
	for k in ["gun_walk", "gun_aim", "gun_idle", "gun_run", "gun_advance", "gun_back", "gun_strafe_l", "gun_strafe_r", "walk", "run"]:
		lib.add_animation(k, Animation.new())
	n._anim.add_animation_library("", lib)
	n.add_child(n._anim)
	var up := Vector3.UP
	var f := Vector3(0, 0, -1)   # (facing ahead)
	var left := up.cross(f)
	# (calm - nothing noticed: only a walk, however fast it's asked to go - 0116)
	var jt: float = T.jitter(n)   # (each its own pace: speeds and rates scaled by it - 0116)
	var calm: Array = T.gait(n, "gun_walk", f, 4.4, f, up, false)
	check(calm[0] == "gun_walk" and float(calm[1]) <= T.CALM_V * jt + 0.001, "calm: walks, never runs (%s)" % str(calm))
	n.set_meta("tac", {"aw": "alert"})   # (alert from here on: its full gaits)
	var g: Array = T.gait(n, "gun_walk", f, 1.4, f, up, true)
	check(g[0] == "gun_advance" and absf(float(g[2]) - 1.4 * jt / 1.39) < 0.02, "aiming, going ahead: the advance at its pace (%s)" % str(g))
	g = T.gait(n, "gun_walk", f, 3.0, f, up, true)
	check(g[0] == "gun_advance" and float(g[1]) <= T.ADVANCE_MAX * jt + 0.001, "aiming, hurrying ahead: still on the sights, held to a steady pace (%s)" % str(g))
	g = T.gait(n, "gun_walk", left, 2.2, f, up, true)
	check(g[0] == "gun_strafe_l" and float(g[1]) <= T.SIDE_MAX * jt + 0.001, "aiming, going to its left: the side-step left, slowed (%s)" % str(g))
	g = T.gait(n, "gun_walk", -left, 2.2, f, up, true)
	check(g[0] == "gun_strafe_r", "to its right: the side-step right (%s)" % str(g))
	g = T.gait(n, "gun_walk", -f, 2.2, f, up, true)
	check(g[0] == "gun_back" and float(g[1]) <= T.BACK_MAX * jt + 0.001, "backing off: the backpedal, slowed (%s)" % str(g))
	g = T.gait(n, "gun_walk", f, 4.4, f, up, false)
	check(g[0] == "gun_run" and absf(float(g[2]) - 4.4 * jt / 2.99) < 0.02, "running: the combat run at its pace (%s)" % str(g))
	g = T.gait(n, "walk", f, 1.2, f, up, false)
	check(g[0] == "gun_walk", "walking about: the rifle carried (%s)" % str(g))
	g = T.gait(n, "guard", Vector3.ZERO, 0.0, f, up, false)
	check(g[0] == "gun_idle", "standing about: easy with the rifle - not the boxer's guard (%s)" % str(g))
	g = T.gait(n, "gun_walk", Vector3.ZERO, 0.0, f, up, true)
	check(g[0] == "gun_aim", "standing, aiming: on the sights (%s)" % str(g))
	n.free()
