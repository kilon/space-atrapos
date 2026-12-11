extends TestCase
## Engines, weather, doors, radar and sea life on control tracks (scripts/world/life/more_clips.gd, animation-control track F):
## the registry, default clips = today's values, a saved clip changing what the game reads, reload on a changed file, the
## editor's models posed.

const MC := preload("res://scripts/world/life/more_clips.gd")
const CR := preload("res://scripts/world/life/control_rig.gd")
const CLIPS := preload("res://scripts/world/life/creature_clips.gd")

var _mod := ""


func teardown() -> void:
	EditTarget.mod_id = ""
	for id in MC.KINDS:
		CLIPS.refresh(id)
	MC._val.clear()
	if _mod != "":
		Mods.remove(_mod)
		_mod = ""


func _save(id: String, name: String, a: Animation) -> void:
	if _mod == "":
		_mod = Mods.create("t")
	EditTarget.mod_id = _mod
	var dir := Mods.files_dir(_mod) + "art/%s_3d/clips/" % id
	DirAccess.make_dir_recursive_absolute(dir)
	check_eq(ResourceSaver.save(a, dir + name + ".tres"), OK, "saved")
	CLIPS.refresh(id)


## The default clip `name` of `id` with `control` held at `v`.
func _clip(id: String, name: String, control: String, v: float) -> Animation:
	var a: Animation = MC.clips(id)[name]
	var t := a.find_track(NodePath(MC.RIG_PATH + ":" + control), Animation.TYPE_POSITION_3D)
	check(t >= 0, "%s has control %s" % [id, control])
	for k in a.track_get_key_count(t):
		a.track_set_key_value(t, k, Vector3(v, 0, 0))
	return a


func test_registry_and_defaults() -> void:
	for id in ["fx_thrust", "fx_thrust_boots", "fx_rain", "fx_snow", "radar_turn", "fish_school", "door_hangar", "door_cabin", "door_airlock"]:
		check(Stage3D.rig_ids().has(id) and CR.is_control(id), id + " is in the registry")
		check(not CR.controls(id).is_empty(), id + " has controls")
	check(CR.controls("fx_rain").size() == 5 and CR.controls("fx_thrust").size() == 4, "control counts")
	check(not CR.is_control("fx_nothing"), "fx_ ids not ours still go to the effects")
	check(Vector3(1, 1, 1) == MC.thrust("fx_thrust", 0.7) and MC.turn() == 1.0 and MC.school_pace() == 1.0, "no saved clip: thrust, radar, school = today's")
	check_eq(MC.door_rate("door_hangar", true, 0.3125), 0.3125, "no saved clip: the game's own door speed")
	check_eq(MC.door_shape("door_cabin", 0.4, true, 0.123), 0.123, "no saved clip: the game's own ease")
	var cab: Animation = MC.clips("door_cabin")["open"]
	check_lt(absf(MC.sample(cab, "door", cab.length * 0.5, -1.0) - 0.5), 0.02, "the default cabin door opens by the game's own smoothstep (half way = half)")
	var hang: Animation = MC.clips("door_hangar")["close"]
	check_lt(absf(MC.sample(hang, "door", hang.length * 0.25, -1.0) - 0.75), 0.001, "the default hangar door closes linearly")
	check_lt(absf(MC.sample(MC.clips("fx_thrust")["throttle"], "glow_size", 1.3, 0.0) - 1.0), 0.0001, "default glow size 1")
	check(CLIPS.clip("creature_drakaina", "slither") != null, "serpents: the drakaina rig has its slither clip")
	for g: String in MC.GLOBALS:
		check(ProjectSettings.has_setting("shader_globals/" + g), g + " is in project.godot")
	for f in ["engine", "underwater_life"]:
		check(FileAccess.get_file_as_string("res://shaders/world/%s.gdshader" % f).contains("more_"), f + " shader reads the globals")


func test_saved_clips_drive_the_game() -> void:
	_save("fx_thrust", "throttle", _clip("fx_thrust", "throttle", "glow_size", 2.0))
	check_lt(absf(MC.thrust("fx_thrust", 0.5).x - 2.0), 0.0001, "glow size doubled")
	check_eq(MC.thrust("fx_thrust", 0.5).y, 1.0, "brightness untouched")
	_save("fx_thrust_boots", "throttle", _clip("fx_thrust_boots", "throttle", "length", 3.0))
	check_lt(absf(MC.thrust("fx_thrust_boots", 1.0).z - 3.0), 0.0001, "boots' flame 3 x longer")
	_save("radar_turn", "loop", _clip("radar_turn", "loop", "turn", 2.5))
	MC.tick(0.1)
	check_lt(absf(MC.turn() - 2.5), 0.0001, "the radar turns 2.5 x")
	_save("fish_school", "loop", _clip("fish_school", "loop", "pace", 3.0))
	MC.tick(0.5)
	MC.tick(0.5)
	check_lt(absf(MC._shift - 2.0), 0.01, "pace 3 for 1 s: the swimming clock shifted two seconds")
	_save("fx_thrust", "throttle", _clip("fx_thrust", "throttle", "flicker", 0.6))
	MC.tick(0.1)
	check_lt(absf(MC.thrust("fx_thrust", 1.0).x - 1.0), 0.0001, "(the clip was replaced: glow size back to 1)")
	check_lt(absf(float(Engine.get_meta("mc_more_thrust_flick", 0.0)) - 0.6), 0.001, "flicker sampled at full throttle")


func test_doors() -> void:
	var a: Animation = MC.clips("door_hangar")["open"]
	a.length = 2.0
	var t := a.find_track(NodePath(MC.RIG_PATH + ":door"), Animation.TYPE_POSITION_3D)
	a.track_remove_key(t, 1)
	a.track_insert_key(t, 1.0, Vector3(1, 0, 0))
	a.track_insert_key(t, 2.0, Vector3(1, 0, 0))
	_save("door_hangar", "open", a)
	check_lt(absf(MC.door_rate("door_hangar", true, 0.3125) - 0.5), 0.0001, "a 2 s clip: the door takes 2 s")
	check_lt(absf(MC.door_shape("door_hangar", 0.5, true, 0.5) - 1.0), 0.001, "half way along the clip it is already open (the curve is the shape)")
	check_eq(MC.door_rate("door_hangar", false, 0.3125), 0.3125, "no saved close clip: the game's own")


func test_weather_clips() -> void:
	var gp := WeatherLook.make_particles("rain")
	var pm := gp.process_material as ParticleProcessMaterial
	var v0 := pm.initial_velocity_min
	gp.amount_ratio = 0.5
	MC.precip(gp, "rain")
	check_eq(gp.amount_ratio, 0.5, "no saved clip: nothing changed")
	var a: Animation = MC.clips("fx_rain")["loop"]
	for c: String in ["amount", "size", "speed", "opacity"]:
		var tr := a.find_track(NodePath(MC.RIG_PATH + ":" + c), Animation.TYPE_POSITION_3D)
		for k in a.track_get_key_count(tr):
			a.track_set_key_value(tr, k, Vector3({"amount": 0.5, "size": 2.0, "speed": 1.5, "opacity": 0.5}[c], 0, 0))
	_save("fx_rain", "loop", a)
	MC.tick(0.1)
	MC.precip(gp, "rain")
	check_lt(absf(gp.amount_ratio - 0.25), 0.001, "half the drops")
	check_lt(absf(pm.scale_min - 2.0), 0.001, "drops twice as big")
	check_lt(absf(pm.initial_velocity_min - v0 * 1.5), 0.001, "falling faster")
	check_lt(absf(gp.transparency - 0.5), 0.001, "half opaque")
	MC._val.clear()   # (the clip gone: today's look again)
	MC.precip(gp, "rain")
	check_lt(absf(pm.initial_velocity_min - v0), 0.001, "restored")
	check_eq(gp.transparency, 0.0, "opaque again")
	gp.free()


func test_file_change_read_again() -> void:
	_save("radar_turn", "loop", _clip("radar_turn", "loop", "turn", 3.0))
	MC.tick(0.1)
	check_lt(absf(MC.turn() - 3.0), 0.0001, "3 x")
	_save("radar_turn", "loop", _clip("radar_turn", "loop", "turn", 0.5))
	MC.tick(0.1)
	check_lt(absf(MC.turn() - 0.5), 0.0001, "the changed clip is read again")


func test_editor_poses_them() -> void:
	var m: Node3D = CR.scene("fx_thrust").instantiate()
	tree.root.add_child(m)
	var sk: Skeleton3D = m.find_child("Skeleton3D", true, false)
	check(sk != null and sk.find_bone("brightness") >= 0 and sk.find_bone("flicker") >= 0, "a control bone per control")
	CR.pose_model(m, "fx_thrust", {"glow_size": 2.0, "length": 3.0})
	check_lt(absf((m.get_node("Model/Glow") as Node3D).scale.x - 2.0), 0.001, "the glow grew")
	check_lt(absf((m.get_node("Model/Plume") as Node3D).scale.y - 3.0), 0.001, "the plume lengthened")
	m.queue_free()
	var d: Node3D = CR.scene("door_cabin").instantiate()
	tree.root.add_child(d)
	CR.pose_model(d, "door_cabin", {"door": 1.0})
	check((d.get_node("Model/LeafL") as Node3D).position.x < (d.get_node("Model/LeafR") as Node3D).position.x - 1.5, "the leaves slid apart")
	d.queue_free()
	for id in ["fx_rain", "fx_snow", "radar_turn", "fish_school", "door_hangar", "door_airlock", "fx_thrust_boots"]:
		var n: Node3D = CR.scene(id).instantiate()
		tree.root.add_child(n)
		CR.pose_model(n, id)
		check(n.get_node_or_null("Model") != null, id + " stand-in built and posed")
		n.queue_free()
