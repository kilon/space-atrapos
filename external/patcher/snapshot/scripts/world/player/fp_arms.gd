extends SkeletonModifier3D
## The arms seen through your eyes (the camera's "FPView" - a copy of the automaton where your body is, turned with
## your look): its skeleton takes up the walker's pose as drawn (FPCopy's "poses", meta "src"), everything but the arms
## folded away to a point between the shoulders (scaled to nothing - torso, legs and head with it), then each hand
## reached (two-bone IK from the shoulder) onto the weapon's copy as it grips the body's own weapon: meta "grip" - the
## copy's frame in this skeleton's space (FPGun sets it each frame). Loaded by path (live code).

const KEEP := ["upper.L", "upper.R", "pauldron.L", "pauldron.R"]
const FOLD := ["pelvis", "spine", "chest", "head"]
const ARMS := [["upper.L", "fore.L", "hand.L"], ["upper.R", "fore.R", "hand.R"]]
const REACH := 0.55   # m: a hand further than this from its grip in the clip (not holding it) stays as posed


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
	var gun: Transform3D = poses[gb]
	gun.basis = gun.basis.orthonormalized()
	var inv := gun.affine_inverse()
	for arm: Array in ARMS:
		var a := sk.find_bone(arm[0])
		var f := sk.find_bone(arm[1])
		var h := sk.find_bone(arm[2])
		if a < 0 or f < 0 or h < 0:
			continue
		var hp: Transform3D = poses[h]
		if hp.origin.distance_to(gun.origin) > REACH:
			continue   # (this hand isn't on the weapon in the clip)
		var want := grip * (inv * hp)   # (the hand as it holds the body's weapon - on the copy instead)
		load("res://scripts/world/player/climb_ik.gd")._two_bone(sk, a, f, h, want.origin)
		var now := sk.get_bone_global_pose(h)
		sk.set_bone_global_pose(h, Transform3D(want.basis.orthonormalized().scaled(now.basis.get_scale()), now.origin))
