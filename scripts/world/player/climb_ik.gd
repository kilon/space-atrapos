extends SkeletonModifier3D
## The climber's hands and feet on the surface (the walker's skeleton's last modifier, "ClimbIK" - made when missing by
## CosmosWalker._climb_ik): while it climbs (ClimbCrawl), each hand's knuckles and each foot's toes are found on the
## surface under them (ClimbProbe - a ray along the surface's normal), the clip's lift off it kept (the hand that's
## reaching stays as far off as the clip has it from the one that's gripping), and the arm or leg bent to put them
## there (two bones: upper + fore, thigh + shin - the elbow and the knee kept on the side the clip bends them). A hand
## past a wall's top is laid on its top. A gripping hand's palm lies flat on the surface, its fingers the way the head
## leads (a little outward) - so its hold stays put while the arm turns over it; one reaching keeps some of the clip's own turn. Eased in and out. The walker's in meta "walker". Loaded by path (live code).

const PROBE := "res://scripts/world/player/climb_probe.gd"
const PALM := 0.035       # m: the knuckles off the surface (the hand's thickness)
const SOLE := 0.03        # m: the toes off it
const MAX_SHIFT := 0.45   # m: no further than this from where the clip has a hand or foot
const LIMBS := [["upper.L", "fore.L", "hand.L", "fingers.L", true], ["upper.R", "fore.R", "hand.R", "fingers.R", true],
		["thigh.L", "shin.L", "foot.L", "", false], ["thigh.R", "shin.R", "foot.R", "", false]]


func _process_modification_with_delta(delta: float) -> void:
	_pose(delta)


func _process_modification() -> void:
	_pose(1.0 / 60.0)


func _pose(delta: float) -> void:
	var sk := get_skeleton()
	var w = get_meta("walker", null)
	if sk == null or w == null or not is_instance_valid(w):
		return
	var on: bool = bool(w.get("climbing")) and bool(w.has_meta("crawl_n"))
	var k := move_toward(float(get_meta("k", 0.0)), 1.0 if on else 0.0, delta * 6.0)
	set_meta("k", k)
	if k <= 0.001:
		return
	var n: Vector3 = w.get_meta("crawl_n", Vector3.ZERO)
	var c = w.get("cosmos")
	var pl = w.get("planet")
	if n == Vector3.ZERO or c == null or pl == null:
		return
	var gx := sk.global_transform
	var inv := gx.affine_inverse()
	var P: GDScript = load(PROBE)
	var ups: Vector3 = w.up()
	# Each limb's contact point (world, as the clip has it) and where it meets the surface.
	var info := []
	for L: Array in LIMBS:
		var a := sk.find_bone(L[0])
		var b := sk.find_bone(L[1])
		var e := sk.find_bone(L[2])
		if a < 0 or b < 0 or e < 0:
			info.append(null)
			continue
		var ge := sk.get_bone_global_pose(e)
		var tip: Vector3
		if L[4]:
			var f := sk.find_bone(L[3])
			var lf := clampf((float(get_meta("lift_" + str(L[2]).right(1), 0.0)) - 0.015) / 0.08, 0.0, 1.0)
			ge.basis = Basis(ge.basis.get_rotation_quaternion().slerp((inv.basis.orthonormalized() * _flat_palm(n, w.get_meta("crawl_up", ups), str(L[2]).ends_with(".L"))).get_rotation_quaternion(), k * (1.0 - 0.5 * lf * lf * (3.0 - 2.0 * lf))))
			tip = gx * (ge * sk.get_bone_pose_position(f) if f >= 0 else ge.origin)
		else:
			tip = gx * (ge * Vector3(0, 0.22, 0))   # (the toes: down the foot bone, its length - bones.gd FOOT)
		var end := gx * ge.origin
		var hit := Vector3.INF
		var t: float = P.call("ray", c, pl, tip + n * 0.45, -n, 1.1)
		if t != INF:
			hit = tip + n * 0.45 - n * t + n * (PALM if L[4] else SOLE)
		elif L[4]:   # (a hand past the top: on the top)
			var o := tip - n * 0.4 + ups * 0.55
			var td: float = P.call("ray", c, pl, o, -ups, 1.2)
			if td != INF:
				hit = o - ups * td + ups * PALM
		info.append({"a": a, "b": b, "e": e, "tip": tip, "end": end, "hit": hit, "name": str(L[2]), "turn": ge.basis, "hand": L[4]})
	var dbg := []
	for it in info:
		dbg.append(null if it == null or it["hit"] == Vector3.INF else snappedf(((it["tip"] as Vector3) - (it["hit"] as Vector3)).dot(n), 0.01))
	set_meta("gaps", dbg)   # (each limb's tip over the surface as the clip has it - the live checks)
	# The pairs: the one nearer the surface grips; the other keeps the clip's lift over it.
	for pair in [[0, 1], [2, 3]]:
		var i0 = info[pair[0]]
		var i1 = info[pair[1]]
		if i0 == null or i1 == null:
			continue
		var d0: float = (i0["tip"] as Vector3).dot(n)
		var d1: float = (i1["tip"] as Vector3).dot(n)
		var lo := minf(d0, d1)
		for it: Dictionary in [i0, i1]:
			var lift := maxf((it["tip"] as Vector3).dot(n) - lo, 0.0)
			if it["hand"]:
				set_meta("lift_" + str(it["name"]).right(1), lift)
			if it["hit"] == Vector3.INF:
				continue
			var want: Vector3 = (it["hit"] as Vector3) + n * lift
			var sh: Vector3 = (want - (it["tip"] as Vector3)).limit_length(MAX_SHIFT) * k
			_two_bone(sk, int(it["a"]), int(it["b"]), int(it["e"]), inv * ((it["end"] as Vector3) + sh))
			if it["hand"]:
				sk.set_bone_global_pose(int(it["e"]), Transform3D(it["turn"], sk.get_bone_global_pose(int(it["e"])).origin))


## A hand (its bone's space: Y to the fingers, the palm facing X - the right's: -X) flat on a surface of normal `n`, its
## fingers along `head`, turned a little out to its own side.
static func _flat_palm(n: Vector3, head: Vector3, left: bool) -> Basis:
	var y := (head - n * head.dot(n))
	if y.length() < 0.05:
		y = n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.UP)
	y = y.normalized().rotated(n, deg_to_rad(14.0 if left else -14.0))
	var x := -n if left else n
	return Basis(x, y, x.cross(y))


## Bends a two-bone chain (root `a`, middle `b`, end `e`) so the end's at `target` (skeleton space), the middle joint
## kept on its side of the line (as the clip bends it).
static func _two_bone(sk: Skeleton3D, a: int, b: int, e: int, target: Vector3) -> void:
	var ga := sk.get_bone_global_pose(a)
	var gb := sk.get_bone_global_pose(b)
	var ge := sk.get_bone_global_pose(e)
	var A := ga.origin
	var B := gb.origin
	var C := ge.origin
	var la := A.distance_to(B)
	var lb := B.distance_to(C)
	if la < 1e-4 or lb < 1e-4:
		return
	var at := target - A
	var d := clampf(at.length(), absf(la - lb) + 1e-3, la + lb - 1e-3)
	var dir := at.normalized() if at.length() > 1e-5 else (C - A).normalized()
	var pole := (B - A) - dir * (B - A).dot(dir)
	if pole.length() < 1e-4:
		pole = (C - A).cross(dir)
		if pole.length() < 1e-4:
			return
	pole = pole.normalized()
	var x := (la * la - lb * lb + d * d) / (2.0 * d)
	var h := sqrt(maxf(la * la - x * x, 0.0))
	var B2 := A + dir * x + pole * h
	var C2 := A + dir * d
	var q1 := Quaternion((B - A).normalized(), (B2 - A).normalized())
	ga.basis = Basis(q1) * ga.basis
	sk.set_bone_global_pose(a, ga)
	gb = sk.get_bone_global_pose(b)
	var cnow := B2 + Basis(q1) * (C - B)   # (the end as it is now - carried round with the root)
	var q2 := Quaternion((cnow - B2).normalized(), (C2 - B2).normalized())
	gb.basis = Basis(q2) * gb.basis
	gb.origin = B2
	sk.set_bone_global_pose(b, gb)
