extends TestCase
## The clips the game plays for its creatures (scripts/world/life/creature_clips.gd): the service gives the saved clip
## (art/<id>_3d/clips/<clip>.tres - here in a mod) else the generated default; a creature poses its pivots / skeleton from
## a saved clip (an edit changes the pose); a changed file is read again; a shader's creature takes the clip's sweep and pace.

const CC := preload("res://scripts/world/life/creature_clips.gd")

var _mod := ""
var _ids: Array = []



## (The game builds plain meshes; the clips are baked from Morpheas's rig of the cages - ec_edited.gd: on.)
func setup() -> void:
	load("res://scripts/world/ecurve/ec_edited.gd").call("set_all", true)

func teardown() -> void:
	EditTarget.mod_id = ""
	for id in _ids:
		CC.refresh(id)
		Stage3D.forget_clips(id)
	if _mod != "":
		Mods.remove(_mod)
		_mod = ""


func _use_mod() -> void:
	if _mod == "":
		_mod = Mods.create("t")
	EditTarget.mod_id = _mod


func _save(id: String, name: String, a: Animation) -> void:
	_use_mod()
	if not _ids.has(id):
		_ids.append(id)
	var dir := Mods.files_dir(_mod) + "art/%s_3d/clips/" % id
	DirAccess.make_dir_recursive_absolute(dir)
	check_eq(ResourceSaver.save(a, dir + name + ".tres"), OK, "%s/%s saved" % [id, name])
	CC.refresh(id)


## A walk clip of `id` whose bone `i` is held at the turn `q` (a world-frame turn: the clip's key made from it).
func _held(id: String, name: String, i: int, q: Quaternion) -> Animation:
	var d := CC.info(id)
	var a: Animation = (CC.clip(id, name) as Animation).duplicate()
	var bones: Array = d["bones"]
	var nm := str(bones[i]["name"])
	var t := a.find_track(NodePath("Rig/Skeleton3D:" + nm), Animation.TYPE_ROTATION_3D)
	if t < 0:
		t = a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(t, NodePath("Rig/Skeleton3D:" + nm))
	var rbs: Array = d["rb"]
	var p := int(bones[i]["parent"])
	var key := ((rbs[p] as Basis).inverse() * Basis(q) * (rbs[i] as Basis)).get_rotation_quaternion()
	while a.track_get_key_count(t) > 0:
		a.track_remove_key(t, 0)
	a.rotation_track_insert_key(t, 0.0, key)
	a.rotation_track_insert_key(t, a.length * 0.5, key)
	return a


func _bone(id: String, role: String, side: float, idx: int, k: int) -> int:
	var bones: Array = CC.info(id)["bones"]
	for i in bones.size():
		var b: Dictionary = bones[i]
		if str(b["role"]) == role and int(b["k"]) == k and int(b["idx"]) == idx and float(b["side"]) == side:
			return i
	return -1


func _creature(sp: String) -> CosmosCreature:
	var k := CosmosFauna.species(sp, RandomNumberGenerator.new())
	var cr := CosmosCreature.new()
	cr.setup(k, null, 5)
	tree.root.add_child(cr)
	return cr


func test_default_then_saved() -> void:
	var id := "creature_goat"
	_use_mod()
	CC.refresh(id)
	check(not CC.has_saved(id), "no saved clip: the game's own motion")
	var d: Animation = CC.clip(id, "walk")
	check(d != null and d.length > 0.1, "the generated default walk")
	var i := _bone(id, "leg", -1.0, 0, 0)
	check(i >= 0, "the goat's first left leg has a bone")
	_save(id, "walk", _held(id, "walk", i, Quaternion(Vector3.RIGHT, 0.9)))
	check(CC.has_saved(id), "a saved clip is found")
	var s: Animation = CC.clip(id, "walk")
	check(not is_same(s, d), "clip(): the saved one, not the default")
	check(CC.clip(id, "idle") != null, "a clip not saved: the default")
	var q := CC.turn(id, i, s, s.find_track(NodePath("Rig/Skeleton3D:" + str(CC.info(id)["bones"][i]["name"])), Animation.TYPE_ROTATION_3D), 0.1)
	check(absf(q.get_angle() - 0.9) < 0.01, "the turn read back from the key is what was keyed (%.3f)" % q.get_angle())


func test_creature_pivots_follow_the_clip() -> void:
	var id := "creature_goat"
	_use_mod()
	CC.refresh(id)
	var cr := _creature("goat")
	var i := _bone(id, "leg", -1.0, 0, 0)
	for f in 40:
		cr.animate(0.05, 1.0, false, false)
	var base := (cr._legs[0][0] as Node3D).rotation.x
	check(absf(base) < 0.9, "no clip: the game's swing stays small (%.3f)" % base)
	_save(id, "walk", _held(id, "walk", i, Quaternion(Vector3.RIGHT, 1.0)))
	for f in 40:
		cr.animate(0.05, 1.0, false, false)
	check(absf((cr._legs[0][0] as Node3D).rotation.x - 1.0) < 0.02, "the saved walk holds the left fore leg at 1.0 rad (%.3f)" % (cr._legs[0][0] as Node3D).rotation.x)
	check(absf((cr._legs[1][0] as Node3D).rotation.x) < 0.9, "the other legs keep their own keys")
	# the file changed: another pose, read again
	_save(id, "walk", _held(id, "walk", i, Quaternion(Vector3.RIGHT, -0.4)))
	for f in 40:
		cr.animate(0.05, 1.0, false, false)
	check(absf((cr._legs[0][0] as Node3D).rotation.x + 0.4) < 0.02, "the changed clip plays at once (%.3f)" % (cr._legs[0][0] as Node3D).rotation.x)
	# standing: the idle clip
	cr.free()


func test_reload_when_the_file_changes() -> void:
	var id := "creature_goat"
	_use_mod()
	CC.refresh(id)
	var i := _bone(id, "leg", -1.0, 0, 0)
	_save(id, "walk", _held(id, "walk", i, Quaternion(Vector3.RIGHT, 0.5)))
	var st := CC.stamp(id)
	var a: Animation = _held(id, "walk", i, Quaternion(Vector3.RIGHT, 0.5))
	a.rotation_track_insert_key(a.find_track(NodePath("Rig/Skeleton3D:" + str(CC.info(id)["bones"][i]["name"])), Animation.TYPE_ROTATION_3D), 0.9, Quaternion.IDENTITY)
	# written straight into the mod's folder (no refresh call): the poll notices it
	var path := Mods.files_dir(_mod) + "art/%s_3d/clips/walk.tres" % id
	check_eq(ResourceSaver.save(a, path), OK, "rewritten")
	CC._next.clear()
	check(CC.stamp(id) > st, "a changed file is noticed (stamp %d -> %d)" % [st, CC.stamp(id)])
	var got: Animation = CC.clip(id, "walk")
	check_eq(got.track_get_key_count(got.find_track(NodePath("Rig/Skeleton3D:" + str(CC.info(id)["bones"][i]["name"])), Animation.TYPE_ROTATION_3D)), 3, "and its keys are the new ones")


func test_fox_skeleton_follows_the_clip() -> void:
	var id := "creature_fox"
	_use_mod()
	CC.refresh(id)
	var cr := _creature("fox")
	var sk: Skeleton3D = cr._rig.sk
	var w: Animation = (CC.clip(id, "walk") as Animation).duplicate()
	var run: Animation = (CC.clip(id, "run") as Animation).duplicate()
	var bone := ""
	var q := Quaternion(Vector3.UP, 0.7)
	for a: Animation in [w, run]:
		for t in a.get_track_count():
			if a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				if a == w:
					bone = str(a.track_get_path(t)).get_slice(":", 1)
				for k in a.track_get_key_count(t):
					a.track_set_key_value(t, k, q)
				break
	_save(id, "walk", w)
	_save(id, "run", run)
	for f in 30:
		cr.animate(0.03, 1.0, false, false)
	var bi := sk.find_bone(bone)
	check(bi >= 0, "the clip's bone %s is in the fox's skeleton" % bone)
	check(sk.get_bone_pose_rotation(bi).is_equal_approx(q), "the fox's skeleton is posed from the saved clip")
	cr.free()


func test_shader_creatures_take_sweep_and_pace() -> void:
	var id := "creature_dragonfly"
	_use_mod()
	CC.refresh(id)
	var m0 := CC.motion(id, "fly")
	check(is_equal_approx(float(m0["amp"]), 1.0) and is_equal_approx(float(m0["speed"]), 1.0), "no saved clip: the defaults")
	var a: Animation = (CC.clip(id, "fly") as Animation).duplicate()
	for t in a.get_track_count():
		if a.track_get_type(t) == Animation.TYPE_ROTATION_3D and a.track_get_key_count(t) > 1:
			var q0: Quaternion = a.track_get_key_value(t, 0)
			for k in a.track_get_key_count(t):
				a.track_set_key_value(t, k, q0.slerp(a.track_get_key_value(t, k), 0.5))
	a.length *= 2.0
	_save(id, "fly", a)
	var m := CC.motion(id, "fly")
	check(float(m["amp"]) < 0.8, "a smaller sweep (%.2f)" % float(m["amp"]))
	check(absf(float(m["speed"]) - 0.5) < 0.05, "half the pace (%.2f)" % float(m["speed"]))
	var cr := _creature("dragonfly")
	cr._fly_motion(0.016, Vector3.ZERO, Vector3.UP) if cr._wmat else null
	cr.free()
