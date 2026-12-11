extends TestCase
## Control tracks (scripts/world/life/control_rig.gd, control_clips.gd): ships and station pads moved by named controls
## (legs, wings, ramp; lift, shutters) keyed in the Animation editor, saved as clips, played by the game (ShipRig.pose, the
## docking's lift) - the default clip is the game's own move, a saved one changes it, a changed file is read again.

const CR := preload("res://scripts/world/life/control_rig.gd")
const CC := preload("res://scripts/world/life/control_clips.gd")
const CLIPS := preload("res://scripts/world/life/creature_clips.gd")
const SHIP := "ship_athens_s0"
const PAD := "station_athens"

var _mod := ""
var _ids: Array = []


func teardown() -> void:
	EditTarget.mod_id = ""
	for id in _ids:
		CLIPS.refresh(id)
		Stage3D.forget_clips(id)
	if _mod != "":
		Mods.remove(_mod)
		_mod = ""


func _save(id: String, name: String, a: Animation) -> void:
	if _mod == "":
		_mod = Mods.create("t")
	EditTarget.mod_id = _mod
	if not _ids.has(id):
		_ids.append(id)
	var dir := Mods.files_dir(_mod) + "art/%s_3d/clips/" % id
	DirAccess.make_dir_recursive_absolute(dir)
	check_eq(ResourceSaver.save(a, dir + name + ".tres"), OK, "%s/%s saved" % [id, name])
	CLIPS.refresh(id)


func test_registry_and_defaults() -> void:
	check(Stage3D.rig_ids().has(SHIP) and Stage3D.rig_ids().has(PAD) and Stage3D.rig_ids().has("ship_yours"), "ships and pads are rigged models of the registry")
	check(Stage3D.is_rig(SHIP) and Stage3D.rig_of(PAD) == load("res://scripts/world/life/control_rig.gd"), "their provider is control_rig")
	var names: Array = []
	for c: Dictionary in CR.controls(SHIP):
		names.append(c["name"])
	check(names.has("legs") and names.has("ramp"), "a ship has legs and a ramp control (%s)" % str(names))
	var land: Animation = CC.clip(SHIP, "land")
	check(land != null and CC.clip(SHIP, "take_off") != null, "land and take_off are generated")
	check_lt(absf(CR.value(land, "legs", land.length * 0.5) - 0.5), 0.001, "land: legs half out at half its length (the game's linear move)")
	check_lt(absf(CC.progress(SHIP, "legs", 0.3, false) - 0.3), 0.001, "no saved clip: a control's value is the move's own progress")
	check_lt(absf(CC.progress(SHIP, "legs", 0.3, true) - 0.3), 0.001, "take_off sampled backwards: the same progress")
	var dock: Animation = CC.clip(PAD, "dock")
	check_lt(absf(CR.value(dock, "lift", CR.LIFT_TIME * 0.5) - 0.5), 0.001, "dock: the lift half down halfway (smoothstep)")
	check_eq(CR.value(dock, "shutters", 1.0), 0.0, "dock: shutters open at first")
	check_eq(CR.value(dock, "shutters", CR.LIFT_TIME), 1.0, "dock: shut at the end")


func test_model_posed_by_controls() -> void:
	var m: Node3D = CR.scene(SHIP).instantiate()
	tree.root.add_child(m)
	var sk: Skeleton3D = m.find_child("Skeleton3D", true, false)
	check(sk != null and sk.find_bone("legs") >= 0, "the scene has a control bone for the legs")
	var leg: Node3D = null
	for n in m.get_node("Model").get_children():
		if str(n.name).contains("_Leg"):
			leg = n
			break
	check(leg != null, "a leg part is in the model")
	CR.pose_model(m, SHIP, {"legs": 0.0})
	var at0: Transform3D = leg.transform
	CR.pose_model(m, SHIP, {"legs": 1.0})
	check(not leg.transform.is_equal_approx(at0), "legs out: the leg part moved")
	sk.set_bone_pose_position(sk.find_bone("legs"), Vector3(0.0, 0, 0))
	CR.pose_model(m, SHIP)
	check(leg.transform.is_equal_approx(at0), "posed from the bones' values: legs 0 = stowed")
	m.queue_free()
	var p: Node3D = CR.scene(PAD).instantiate()
	tree.root.add_child(p)
	CR.pose_model(p, PAD, {"lift": 1.0, "shutters": 1.0})
	check_lt(absf(p.get_node("Model/Deck").position.y + 1.0 + CR.LIFT_DEPTH), 0.01, "the pad's deck down its shaft")
	p.queue_free()


func test_game_reads_a_saved_clip() -> void:
	var a: Animation = (CC.clip(SHIP, "land") as Animation).duplicate()
	var t := a.find_track(NodePath("Rig/Skeleton3D:legs"), Animation.TYPE_POSITION_3D)
	while a.track_get_key_count(t) > 0:
		a.track_remove_key(t, 0)
	a.position_track_insert_key(t, 0.0, Vector3(0, 0, 0))
	a.position_track_insert_key(t, a.length * 0.5, Vector3(1, 0, 0))   # (legs out by half the move)
	a.position_track_insert_key(t, a.length, Vector3(1, 0, 0))
	_save(SHIP, "land", a)
	check(CC.has_saved(SHIP), "the saved clip is noticed")
	check_lt(absf(CC.progress(SHIP, "legs", 0.5, false) - 1.0), 0.001, "legs full out at half the move")
	check_lt(absf(CC.progress(SHIP, "ramp", 0.5, false) - 0.5), 0.001, "the ramp (not edited) as before")
	# ShipRig poses the parts from it
	var holder := Node3D.new()
	tree.root.add_child(holder)
	var body := MeshInstance3D.new()
	var e := CR.hull(SHIP)
	holder.add_child(body)
	ShipRig.attach(holder, body, e)
	check_eq(str(holder.get_meta("rig")["cid"]), SHIP, "a placed ship knows its clips' id")
	ShipRig.pose(holder, 0.5, 0.0)
	var rig: Dictionary = holder.get_meta("rig")
	check(rig.has("vals") and absf(float(rig["vals"]["legs"]) - 1.0) < 0.001, "ShipRig.pose took the saved clip's legs (%s)" % str(rig.get("vals")))
	var legs_half := _leg_frame(rig)
	ShipRig.pose(holder, 1.0, 0.0)
	check(_leg_frame(holder.get_meta("rig")).is_equal_approx(legs_half), "so half the move already is the fully out pose")
	holder.queue_free()
	# a reload: the file changes, the next ask reads it
	a.position_track_insert_key(t, a.length * 0.5, Vector3(0, 0, 0))
	_save(SHIP, "land", a)
	check_lt(absf(CC.progress(SHIP, "legs", 0.5, false)), 0.001, "an edited file is played at once")


func _leg_frame(rig: Dictionary) -> Transform3D:
	var parts: Array = rig["parts"]
	var v: Dictionary = rig.get("vals", {})
	var fr := ShipKit.frames(parts, CR.ship_state(float(v.get("legs", rig["gear"])), float(v.get("wings", 0.0)), float(v.get("ramp", 0.0)), 0.0))
	for i in parts.size():
		if str(parts[i]["name"]).begins_with("Leg"):
			return fr[i]
	return Transform3D.IDENTITY


func test_saved_pad_clip() -> void:
	var a: Animation = (CC.clip(PAD, "dock") as Animation).duplicate()
	a.length = 4.0
	_save(PAD, "dock", a)
	check_eq(CC.length(PAD, "dock", CR.LIFT_TIME), 4.0, "the docking runs as long as the saved clip")
	check_eq(CC.length(PAD, "undock", 99.0), CR.HATCH_TIME * 0.9 + CR.LIFT_TIME, "an unsaved clip: the default's length")


func test_editor_lists_and_keys_controls() -> void:
	var ed: Control = load("res://scenes/editor/anim_editor.tscn").instantiate()
	tree.root.add_child(ed)
	await tree.process_frame
	check(ed.characters().has(SHIP) and ed.characters().has(PAD), "the editor lists ships and stations")
	ed.char_id = ""
	ed._show_model(SHIP)
	check(ed._is_ctl() and ed._sk != null and ed._sk.find_bone("legs") >= 0, "a ship shows its control bones")
	ed.select_clip("land")
	check_eq(ed.frames(), 61, "land: 2 s at 30 fps (the last frame included)")
	ed.set_frame(30)
	var b: int = ed._sk.find_bone("legs")
	ed.pose_bone(b, null, Vector3(0.25, 0, 0))
	ed.key_bone(b)
	check(ed.key_value(b, 30, Animation.TYPE_POSITION_3D) == Vector3(0.25, 0, 0), "a control keyed by its typed value")
	check(ed.key_value(b, 30, Animation.TYPE_ROTATION_3D) == null, "no rotation track on a control")
	ed.set_frame(60 - 1)
	check(ed.rows()[b].has(30), "the dope sheet row has the key")
	ed.queue_free()
