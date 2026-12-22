extends SkeletonModifier3D
## The arms seen through your eyes (the camera's "FPView" - a copy of the automaton where your body is, turned with
## your look): its skeleton takes up the walker's pose as drawn (FPCopy's "poses", meta "src"), everything but the arms
## folded away to a point between the shoulders (scaled to nothing - torso, legs and head with it), then each hand that
## holds the weapon laid on its copy (hand_grip.gd: the palm on the grip, the fingers closed on it) and its arm set
## behind it - the copy rides further out than the body's arms reach, so the arm comes from out of view to it. Metas
## FPGun sets each frame: "grip" the copy's frame in this skeleton's space, "eye" the camera's axes in it, "what" the
## weapon's hold set, "swing" how far a blow has the arm (0 the forearm set, 1 along the
## body's own; the upper arm always back out of view: it's cut off at the shoulder). Loaded by path (live code).

const KEEP := ["upper.L", "upper.R"]
const FOLD := ["pelvis", "spine", "chest", "head"]
const ARMS := [["upper.L", "fore.L", "hand.L"], ["upper.R", "fore.R", "hand.R"]]
const GRIP := "res://scripts/world/player/hand_grip.gd"
## The arm behind a hand on the weapon (the camera's axes: right, up, back): the way from the wrist to the elbow, from
## the elbow to the shoulder - both off the view's lower corners.
const SET := {"R": [Vector3(0.16, -0.50, 0.85), Vector3(0.40, -0.40, 0.82)], "L": [Vector3(-0.42, -0.72, 0.55), Vector3(-0.35, -0.2, 0.92)]}


func _process_modification_with_delta(_delta: float) -> void:
	_pose()


func _process_modification() -> void:
	_pose()


func _pose() -> void:
	var sk := get_skeleton()
	var src = get_meta("src", null)
	if sk == null or src == null or not is_instance_valid(src):
		return
	var poses: Array = (src as Node).get_meta("poses", [])
	var n := sk.get_bone_count()
	if poses.size() != n:
		return
	for i in n:   # (parents come before their children in the bone list)
		sk.set_bone_global_pose(i, poses[i])
	var keep := {}
	for nm: String in KEEP:
		var b := sk.find_bone(nm)
		if b >= 0:
			keep[b] = poses[b]
	if keep.is_empty():
		return
	var mid := Vector3.ZERO
	for b: int in keep:
		mid += (keep[b] as Transform3D).origin
	mid /= keep.size()
	for nm: String in FOLD:
		var b := sk.find_bone(nm)
		if b >= 0:
			var g: Transform3D = poses[b]
			sk.set_bone_global_pose(b, Transform3D(g.basis.orthonormalized().scaled(Vector3.ONE * 0.001), mid))
	for b: int in keep:
		sk.set_bone_global_pose(b, keep[b])
	var gb := sk.find_bone("gun")
	if gb < 0 or not has_meta("grip"):
		return
	var grip: Transform3D = get_meta("grip")
	var eye: Basis = get_meta("eye", Basis.IDENTITY)
	var what := str(get_meta("what", "rifle"))
	var swing := float(get_meta("swing", 0.0))
	var G: GDScript = load(GRIP)
	var holds: Dictionary = G.HOLDS[what]
	for arm: Array in ARMS:
		var side := str(arm[0]).right(1)
		var a := sk.find_bone(arm[0])
		var f := sk.find_bone(arm[1])
		var h := sk.find_bone(arm[2])
		if a < 0 or f < 0 or h < 0:
			continue
		if not holds.has(side):   # (the free hand: the body's in a blow, else down out of view)
			if swing < 0.02:
				sk.set_bone_global_pose(a, Transform3D((poses[a] as Transform3D).basis.orthonormalized().scaled(Vector3.ONE * 0.001), mid))
			continue
		var upper := (poses[f] as Transform3D).origin.distance_to((poses[a] as Transform3D).origin)
		var fore := (poses[h] as Transform3D).origin.distance_to((poses[f] as Transform3D).origin)
		var back: Vector3 = (eye * (SET[side][0] as Vector3)).normalized()
		var body: Vector3 = ((poses[f] as Transform3D).origin - (poses[h] as Transform3D).origin).normalized()
		back = back.lerp(body, swing).normalized()
		var want: Transform3D = G.hand_on(what, side, grip, -back)
		var elbow := want.origin + back * fore
		var top := elbow + (eye * (SET[side][1] as Vector3)).normalized() * upper
		# The arm put there: each bone turned the shortest way from its pose.
		var ga: Transform3D = poses[a]
		var q1 := Quaternion(((poses[f] as Transform3D).origin - ga.origin).normalized(), (elbow - top).normalized())
		sk.set_bone_global_pose(a, Transform3D(Basis(q1) * ga.basis, top))
		var gf := sk.get_bone_global_pose(f)
		var wrist := sk.get_bone_global_pose(h).origin
		var q2 := Quaternion((wrist - gf.origin).normalized(), (want.origin - gf.origin).normalized())
		sk.set_bone_global_pose(f, Transform3D(Basis(q2) * gf.basis, gf.origin))
		sk.set_bone_global_pose(h, want)
		G.close(sk, side, what)
