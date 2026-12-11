extends TestCase
## Town, props and nature motion on control tracks (scripts/world/life/ambient_clips.gd): the registry, the default clip
## (all controls 1 = today's look), a saved clip changing what the game sets, reload on a changed file, the model posed.

const AC := preload("res://scripts/world/life/ambient_clips.gd")
const CR := preload("res://scripts/world/life/control_rig.gd")
const CLIPS := preload("res://scripts/world/life/creature_clips.gd")
const TOWN := "ambient_town"
const NAT := "ambient_nature"

var _mod := ""


func teardown() -> void:
	EditTarget.mod_id = ""
	for id in [TOWN, NAT]:
		CLIPS.refresh(id)
	AC._active.clear()
	AC._val.clear()
	AC._shift.clear()
	if _mod != "":
		Mods.remove(_mod)
		_mod = ""


func _save(id: String, a: Animation) -> void:
	if _mod == "":
		_mod = Mods.create("t")
	EditTarget.mod_id = _mod
	var dir := Mods.files_dir(_mod) + "art/%s_3d/clips/" % id
	DirAccess.make_dir_recursive_absolute(dir)
	check_eq(ResourceSaver.save(a, dir + "loop.tres"), OK, "saved")
	CLIPS.refresh(id)


func _clip(control: String, v: float) -> Animation:
	var a: Animation = AC.clips(TOWN)["loop"]
	var t := a.find_track(NodePath(AC.RIG_PATH + ":" + control), Animation.TYPE_POSITION_3D)
	for k in a.track_get_key_count(t):
		a.track_set_key_value(t, k, Vector3(v, 0, 0))
	return a


func test_registry_and_default() -> void:
	check(Stage3D.rig_ids().has(TOWN) and Stage3D.rig_ids().has(NAT), "both models are in the rig registry")
	check(Stage3D.is_rig(TOWN) and CR.is_control(NAT), "provider: control_rig")
	var names: Array = []
	for c: Dictionary in CR.controls(NAT):
		names.append(c["name"])
	check(names.has("wave_amp") and names.has("cloud_pace") and names.has("flora_amp"), "nature controls %s" % str(names))
	var a: Animation = CR.clips(TOWN)["loop"]
	check(a.loop_mode == Animation.LOOP_LINEAR, "the loop clip loops")
	for c: Dictionary in CR.controls(TOWN):
		check_lt(absf(AC.sample(a, c["name"], 3.3) - 1.0), 0.0001, "default %s = 1 (today's look)" % c["name"])
	check_lt(absf(AC.bob(0.5) - sin(0.5) * 0.03), 0.0001, "no saved clip: the vehicles' bob is the game's own")
	check_eq(AC.DEFAULTS.size(), 8, "eight globals")
	for g: String in AC.DEFAULTS:
		check(ProjectSettings.has_setting("shader_globals/" + g), g + " is in project.godot")


func test_saved_clip_drives_the_game() -> void:
	_save(TOWN, _clip("vehicle_bob", 2.0))
	AC.tick(0.1)
	check_lt(absf(AC.bob(0.5) - sin(0.5) * 0.06), 0.0001, "bob doubled by the saved clip")
	var a := _clip("flame_flicker", 0.0)
	_save(TOWN, a)
	AC.tick(0.1)
	check_eq(float(AC._val.get("flame_flicker", 1.0)), 0.0, "flicker 0 sampled (set on the shader global amb_flame_flick)")
	var p := _clip("flame_pace", 2.0)
	_save(TOWN, p)
	AC.tick(0.5)
	AC.tick(0.5)
	check_lt(absf(float(AC._shift.get("flame_pace", 0.0)) - 1.0), 0.01, "pace 2 for 1 s: the clock shifted a second")
	AC._val.clear()
	check_lt(absf(AC.bob(0.5) - sin(0.5) * 0.03), 0.0001, "values cleared: back to the game's own")


func test_file_change_read_again() -> void:
	_save(TOWN, _clip("vehicle_bob", 3.0))
	AC.tick(0.1)
	check_lt(absf(AC.bob(0.5) - sin(0.5) * 0.09), 0.0001, "3 x")
	_save(TOWN, _clip("vehicle_bob", 0.5))
	AC.tick(0.1)
	check_lt(absf(AC.bob(0.5) - sin(0.5) * 0.015), 0.0001, "the changed clip is read again")


func test_editor_poses_it() -> void:
	var m: Node3D = CR.scene(TOWN).instantiate()
	tree.root.add_child(m)
	var sk: Skeleton3D = m.find_child("Skeleton3D", true, false)
	check(sk != null and sk.find_bone("flame_flicker") >= 0, "a control bone per control")
	check_lt(absf(sk.get_bone_pose_position(sk.find_bone("flame_flicker")).x - 1.0), 0.0001, "rest = 1")
	CR.pose_model(m, TOWN, {"flame_flicker": 2.0, "vehicle_bob": 3.0})
	check_lt(absf((m.get_node("Model/Flame") as Node3D).scale.y - 2.0), 0.001, "the flame stretched")
	check((m.get_node("Model/Vehicle") as Node3D).position.y > 0.5, "the vehicle lifted")
	m.queue_free()
	var n: Node3D = CR.scene(NAT).instantiate()
	tree.root.add_child(n)
	CR.pose_model(n, NAT)
	check(n.get_node_or_null("Model/Sea") != null and n.get_node_or_null("Model/Frond") != null, "nature stand-ins")
	n.queue_free()
