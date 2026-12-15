extends TestCase
## The weapon through your own eyes (fp_gun.gd): while the camera's copy shows, the body's own (its "gun" bone) is
## shrunk away - one weapon in view, never two; out of first person it's back.

const FP := "res://scripts/world/player/fp_gun.gd"


class FakeArms extends RefCounted:
	var aim_k := 0.0


class FakeWalker extends Node3D:
	var arms = FakeArms.new()
	var swimming := false
	var diving := false
	func loadout() -> Dictionary:
		return {"weapon": "gear:laser_rifle:0"}


func test_one_gun_in_first_person() -> void:
	var w := FakeWalker.new()
	var sk := Skeleton3D.new()
	sk.name = "Skeleton3D"
	sk.add_bone("root")
	sk.add_bone("gun")
	w.add_child(sk)
	var cam := Camera3D.new()
	var fp = load(FP)
	var b := sk.find_bone("gun")
	w.set_meta("gun_k", 1.0)
	fp.step(cam, w, 0.0, 0.016)
	var held := cam.get_node_or_null("FPGun") as Node3D
	check(held != null and held.visible, "the copy shown with the weapon drawn")
	check(sk.get_bone_pose_scale(b).x < 0.01, "the body's own shrunk away while the copy shows (%s)" % sk.get_bone_pose_scale(b))
	fp.step(cam, w, -1.0, 0.016)
	check(not held.visible and is_equal_approx(sk.get_bone_pose_scale(b).x, 1.0), "looking down: the body's own back, the copy gone")
	fp.step(cam, w, 0.0, 0.016)
	w.set_meta("gun_k", 0.0)
	fp.step(cam, w, 0.0, 0.016)
	check(is_equal_approx(sk.get_bone_pose_scale(b).x, 1.0), "put away: the body's own back")
	cam.free()
	w.free()
