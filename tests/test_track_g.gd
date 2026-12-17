extends TestCase
## Animation control, track G: the previews (an effect's camera, stand-ins that move, the control's one "Value" field, the
## drop-down), ships standing still posed again by a saved clip, the plants of the planet you're on, thrust flicker as a curve,
## the farm's olive / grain / vine rigs, glow-worms and Arachne's web as clips.

const MC := preload("res://scripts/world/life/more_clips.gd")
const CR := preload("res://scripts/world/life/control_rig.gd")
const CC := preload("res://scripts/world/life/creature_clips.gd")
const PM := preload("res://scripts/world/life/preview_motion.gd")
const FX := preload("res://scripts/world/life/fx_clips.gd")
const FR := preload("res://scripts/world/life/farm_rig.gd")
const PC := preload("res://scripts/world/life/plant_clips.gd")
const PR := preload("res://scripts/world/life/plant_rig.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const SCENE := "res://scenes/editor/anim_editor.tscn"

var _mod := ""
var _ids: Array = []


class FakePlanet extends Node:
	var flora: Array = []
	var _flora_lods: Array = []
	var _flora_meshes: Array = []



## (The game builds plain meshes; Morpheas, ECurve cages - ec_edited.gd: on, as Morpheas does when it opens.)
func setup() -> void:
	load("res://scripts/world/ecurve/ec_edited.gd").call("set_all", true)

func teardown() -> void:
	EditTarget.mod_id = ""
	for id in _ids:
		CC.refresh(id)
		Stage3D.forget_clips(id)
	MC._val.clear()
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
	CC.refresh(id)


func _held(id: String, name: String, control: String, v: float) -> Animation:
	var a: Animation = MC.clips(id)[name]
	var t := a.find_track(NodePath(MC.RIG_PATH + ":" + control), Animation.TYPE_POSITION_3D)
	check(t >= 0, "%s has control %s" % [id, control])
	for k in a.track_get_key_count(t):
		a.track_set_key_value(t, k, Vector3(v, 0, 0))
	return a


func _editor() -> Control:
	var ed: Control = load(SCENE).instantiate()
	tree.root.add_child(ed)
	await tree.process_frame
	return ed


# --- 1. the previews ---------------------------------------------------------------------------------------------------------

func test_fx_camera_fits_the_effect() -> void:
	var big: Dictionary = FX.view("explosion")
	var small: Dictionary = FX.view("dust_jet")
	check(float(big["dist"]) > 25.0, "the explosion's camera stands well back (%.0f m)" % float(big["dist"]))
	check(float(big["dist"]) > float(small["dist"]) * 1.5, "bigger than a dust puff's")
	check(float(FX.extent("explosion")) >= 10.0, "its extent is the blast's (%.1f m)" % float(FX.extent("explosion")))
	check_eq(FX.info("fx_explosion")["view"]["dist"], big["dist"], "the model's view is it")


func test_stand_ins_move() -> void:
	var t: Node3D = CR.scene("ambient_town").instantiate()
	tree.root.add_child(t)
	check(t.get_node_or_null("Model/Flame/Outer") != null and t.get_node_or_null("Model/Vehicle") != null, "the lamp's flame and the farm's hover vehicle")
	check(t.get_node("Model/Vehicle").get_child_count() > 0, "the vehicle has its hull")
	var v := {"flame_flicker": 1.0, "flame_sway": 1.0, "flame_pace": 1.0, "vehicle_bob": 1.0, "vehicle_pace": 1.0}
	CR.animate(t, "ambient_town", v, 0.3)
	var r0: Vector3 = (t.get_node("Model/Flame") as Node3D).rotation
	var y0: float = (t.get_node("Model/Vehicle") as Node3D).position.y
	CR.animate(t, "ambient_town", v, 0.4)
	check((t.get_node("Model/Flame") as Node3D).rotation != r0 and not is_equal_approx((t.get_node("Model/Vehicle") as Node3D).position.y, y0), "flame and vehicle moved with time")
	v["flame_sway"] = 0.0
	v["flame_flicker"] = 0.0
	CR.animate(t, "ambient_town", v, 0.4)
	check((t.get_node("Model/Flame") as Node3D).rotation.is_zero_approx() and is_equal_approx((t.get_node("Model/Flame") as Node3D).scale.y, 1.0), "no sway, no flicker: still")
	t.queue_free()
	var n: Node3D = CR.scene("ambient_nature").instantiate()
	tree.root.add_child(n)
	var vn := {"wave_amp": 2.0, "wave_pace": 1.0, "cloud_pace": 1.0, "flora_amp": 1.0, "flora_pace": 1.0}
	CR.animate(n, "ambient_nature", vn, 0.5)
	var sea := (n.get_node("Model/Sea") as MeshInstance3D).material_override as ShaderMaterial
	var t0 := float(sea.get_shader_parameter("t"))
	var cx: float = (n.get_node("Model/Cloud") as Node3D).position.x
	var fr: Vector3 = (n.get_node("Model/Fronds/Frond0") as Node3D).rotation
	CR.animate(n, "ambient_nature", vn, 0.5)
	check(float(sea.get_shader_parameter("t")) > t0 and float(sea.get_shader_parameter("amp")) == 2.0, "the sea's clock runs, the wave height is the control's")
	check(not is_equal_approx((n.get_node("Model/Cloud") as Node3D).position.x, cx) and (n.get_node("Model/Fronds/Frond0") as Node3D).rotation != fr, "cloud drifts, fronds sway")
	n.queue_free()
	var r: Node3D = CR.scene("fx_rain").instantiate()
	tree.root.add_child(r)
	CR.animate(r, "fx_rain", {"amount": 0.5, "size": 2.0, "speed": 2.0, "slant": 0.5, "opacity": 0.5}, 0.1)
	var gp := r.get_node("Model/Fall") as GPUParticles3D
	check(gp != null and is_equal_approx(gp.speed_scale, 2.0) and is_equal_approx(gp.amount_ratio, 0.5), "rain falls at the control's speed and amount")
	r.queue_free()
	var rd: Node3D = CR.scene("radar_turn").instantiate()
	tree.root.add_child(rd)
	CR.animate(rd, "radar_turn", {"turn": 2.0}, 0.5)
	check_lt(absf((rd.get_node("Model/Dish") as Node3D).rotation.y - 0.9), 0.001, "the dish turns at 0.9 rad/s x the control")
	rd.queue_free()
	for id in ["ambient_town", "ambient_nature", "fx_rain", "fx_snow", "fish_school", "radar_turn", "glowworms", "arachne_web", "fx_thrust"]:
		check(CR.live(id), id + " animates in the editor")
	check(not CR.live("fx_explosion") and not CR.live("ship_minoa_s0"), "the others don't")


func test_sea_and_worms_and_web_stand_ins() -> void:
	var f: Node3D = CR.scene("fish_school").instantiate()
	tree.root.add_child(f)
	for n in ["School", "Ray", "Eel", "Jelly"]:
		check(f.get_node_or_null("Model/" + n) != null, "the sea's " + n + " (the game's meshes and shader)")
	CR.animate(f, "fish_school", {"wiggle": 2.0, "pace": 1.0}, 0.1)
	check_lt(absf(float(Engine.get_meta("mc_more_school_amp", 1.0)) - 2.0), 0.001, "the school's wiggle reaches the game's shader global")
	MC._put("more_school_amp", 1.0)
	f.queue_free()
	var w: Node3D = CR.scene("glowworms").instantiate()
	tree.root.add_child(w)
	for n in ["Worms", "Threads", "Beads"]:
		check(w.get_node_or_null("Model/" + n) is MultiMeshInstance3D, n)
	CR.animate(w, "glowworms", {"pulse": 0.0, "pulse_pace": 1.0, "dangle": 2.0, "dangle_pace": 1.0}, 0.2)
	var m := (w.get_node("Model/Threads") as GeometryInstance3D).material_override as ShaderMaterial
	check(m != null and is_equal_approx(float(m.get_shader_parameter("sway_amp")), 2.0) and is_equal_approx(float(m.get_shader_parameter("pulse_amp")), 0.0), "the glow-worm preview's own uniforms")
	w.queue_free()
	var a: Node3D = CR.scene("arachne_web").instantiate()
	tree.root.add_child(a)
	check(a.get_node_or_null("Model/WebHolder/Web") != null and a.get_node_or_null("Model/WebHolder/Web/Spider") != null, "the web and her (the game's meshes)")
	CR.animate(a, "arachne_web", {"sway": 1.0, "tremble": 1.0, "pace": 1.0}, 1.6)   # (1.6 s in: she's running)
	var wm: Vector4 = (a.get_node("Model/WebHolder/Web") as MeshInstance3D).get_instance_shader_parameter("web_move")
	check(wm.x == 1.0 and wm.y > 0.0, "the web sways and trembles while she runs")
	a.queue_free()


func test_editor_value_field_and_dropdown() -> void:
	var ed: Control = await _editor()
	ed.char_id = ""
	ed._show_model("fx_thrust")
	check_eq(ed.char_id, "fx_thrust", "shown")
	check_eq(ed._chars.get_item_text(ed._chars.selected), "fx_thrust", "the drop-down shows its id")
	var ui: Dictionary = ed.get_meta("pose_ui")
	ed.select_bone("brightness")
	check((ui["val"] as Control).visible and (ui["val_lbl"] as Label).text.contains("Brightness"), "one Value field, labelled with the control")
	check(not (ui["rot_lbl"] as Control).visible and not (ui["pos_lbl"] as Control).visible and not ed._rot[0].get_parent().visible, "no rotation or position fields")
	(ui["val"] as SpinBox).value = 1.75
	check_lt(absf(ed._sk.get_bone_pose_position(ed.bone).x - 1.75), 0.001, "typing the value poses the control")
	check_eq(bool(ed.get_meta("live_kind", false)), true, "a moving stand-in is animated each frame")
	ed._show_model("player")
	check_eq(ed._chars.get_item_text(ed._chars.selected), "player", "and back")
	check(not (ui["val"] as Control).visible and (ui["rot_lbl"] as Control).visible, "a character gets its rotation and position again")
	ed.free()


# --- 2. small gaps ------------------------------------------------------------------------------------------------------------

func test_ships_standing_still_pose_again() -> void:
	var holder := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = BoxMesh.new()
	holder.add_child(body)
	tree.root.add_child(holder)
	var e := {"full": body.mesh, "core": body.mesh, "parts": [], "lay": {}, "box": AABB(), "cid": "ship_minoa_s0"}
	ShipRig.attach(holder, body, e)
	check(holder.is_in_group("ship_rigs"), "a placed ship is in the group")
	var CCL: GDScript = load("res://scripts/world/life/control_clips.gd")
	CCL.refresh_ships(tree)
	var rig: Dictionary = holder.get_meta("rig")
	var st0: int = CC.stamp("ship_minoa_s0")
	check_eq(int(rig["stamp_seen"]), st0, "its clip's stamp noted")
	rig["gear"] = 1.0   # (standing on its legs)
	CC._stamp["ship_minoa_s0"] = st0 + 1   # (a clip saved: the stamp counts the reload)
	CCL.refresh_ships(tree)
	check_eq(int(rig["stamp_seen"]), st0 + 1, "the changed clip posed it again, once")
	check(bool((holder.get_meta("rig") as Dictionary)["on"]), "its legs are out where it stands")
	CC._stamp["ship_minoa_s0"] = st0
	holder.queue_free()


func test_a_saved_plant_clip_reaches_existing_meshes() -> void:
	_save("plant_olive", "wind", PR.wind_clip(PR.build("olive")["bones"], float(PR.build("olive")["stiff"]), float(PR.build("olive")["sway"])))
	var planet := FakePlanet.new()
	var am := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 1, 0)])
	arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0.25), Vector2(1, 0.5), Vector2(0, 1.0)])
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	planet.flora = [{"design": "olive"}]   # (built before the rows: no "clip_row")
	planet._flora_lods = [[[am, 10.0, 0.0]]]
	planet._flora_meshes = [null]
	PC._retrofit(planet, 1000000)
	var uv: PackedVector2Array = am.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var row := float(PC.row_of("olive"))
	check(row > 0.0 and is_equal_approx(uv[0].y, 0.25 + row * PC.K) and is_equal_approx(uv[2].y, 1.0 + row * PC.K), "the existing mesh carries the species' row now")
	PC._retrofit(planet, 2000000)
	uv = am.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	check(is_equal_approx(uv[0].y, 0.25 + row * PC.K), "and only once")
	planet.free()


func test_thrust_flicker_is_a_curve_and_the_school_takes_more() -> void:
	var a := _held("fx_thrust", "throttle", "flicker", 0.0)
	var t := a.find_track(NodePath(MC.RIG_PATH + ":flicker"), Animation.TYPE_POSITION_3D)
	a.track_set_key_value(t, 0, Vector3(0.0, 0, 0))
	a.track_set_key_value(t, 1, Vector3(1.0, 0, 0))   # (nothing at 0, one by the end: 2.4 s)
	_save("fx_thrust", "throttle", a)
	MC.tick(0.016)
	var lo := float(Engine.get_meta("mc_more_thrust_flick_lo", -1.0))
	var cr := float(Engine.get_meta("mc_more_thrust_flick_cruise", -1.0))
	check(cr > lo + 0.3, "flicker at cruise (%.2f) over flicker at half throttle (%.2f): a curve" % [cr, lo])
	var src := FileAccess.get_file_as_string("res://shaders/world/engine.gdshader")
	check(src.contains("flick_at(level)") and src.contains("more_thrust_flick_boost"), "the engine shader reads the curve by the ship's throttle")
	var ul := FileAccess.get_file_as_string("res://shaders/world/underwater_life.gdshader")
	check(ul.contains("0.26 * more_school_amp") and ul.contains("0.045 * more_school_amp") and ul.contains("0.14 * more_school_amp"), "rays, eels and jellies take the school's wiggle")


# --- 3. rigs for what had none -------------------------------------------------------------------------------------------------

func test_farm_rigs() -> void:
	check(Stage3D.rig_ids().has("farm_olive") and Stage3D.rig_ids().has("farm_grain") and Stage3D.rig_ids().has("farm_vine"), "in the registry")
	for k in FR.KINDS:
		var id: String = "farm_" + k
		var d: Dictionary = FR.build(k)
		check(not d.is_empty() and int(d["objects"]) >= 2 and (d["bones"] as Array).size() >= 3, "%s: %d objects by part, %d bones" % [id, int(d.get("objects", 0)), (d.get("bones", []) as Array).size()])
		for o: Dictionary in ECM.objects(d["ecm"]):
			check((o["f"] as PackedInt32Array).size() % 4 == 0 and (o["f"] as PackedInt32Array).size() > 0, "%s / %s: quad faces only" % [id, o["name"]])
			check(str(o.get("bone", "")) != "" or o.has("bones"), "%s / %s is on a bone" % [id, o["name"]])
		check(Stage3D.has_model(id) and Stage3D.is_rig(id), id + " is a model of the editor")
		var m: Node3D = Stage3D._scene(id).instantiate()
		check(m.find_child("Skeleton3D", true, false) != null and (m.find_child("AnimationPlayer", true, false) as AnimationPlayer).has_animation("wind"), id + ": skeleton and its wind clip")
		m.free()
		check(FR.motion(k) == [1.0, 1.0], id + ": no saved clip, the default wind")
	var slow: Animation = FR.default_clip("olive")
	slow.length *= 2.0
	_save("farm_olive", "wind", slow)
	var mo: Array = FR.motion("olive")
	check_lt(absf(float(mo[1]) - 0.5), 0.01, "a clip twice as long plays at half the pace")
	FR.tick(0.5)
	check_lt(absf(float(Engine.get_meta("fr_farm_t_olive", 0.0)) + 0.25), 0.01, "its pace reaches the shader's clock shift")
	var sh := FileAccess.get_file_as_string("res://shaders/world/farm.gdshader")
	check(sh.contains("farm_sway_olive") and sh.contains("instance uniform int farm_sway"), "farm.gdshader sways the marked instances")
	var fs := FileAccess.get_file_as_string("res://scripts/world/life/farm_site.gd")
	check(fs.contains('"farm_sway", 1') and fs.contains('"farm_sway", 2') and fs.contains('"farm_sway", 3'), "the farm marks its olive trees, grain and vines")
	var d2: Dictionary = MorpheasAdapters.all().filter(func(e): return e["id"] == "farm_plants")[0]
	var made: Dictionary = d2["build"].call(null, {"params": {"kind": "grain"}})
	check(made.has("model") and not made.has("error"), "a Morpheas entry shows the parts")


func test_glowworms_and_arachne_clips() -> void:
	for id in ["glowworms", "arachne_web"]:
		check(Stage3D.rig_ids().has(id) and CR.is_control(id), id + " in the registry")
		var cl: Animation = MC.clips(id)["loop"]
		for c: Dictionary in CR.controls(id):
			check(is_equal_approx(CR.value(cl, c["name"], 1.0, 0.0), 1.0), "%s / %s: the default is the default motion (1)" % [id, c["name"]])
	check_eq(MC.web(), Vector3.ONE, "no saved clip: her web moves as it does")
	_save("arachne_web", "loop", _held("arachne_web", "loop", "tremble", 0.0))
	MC.tick(0.016)
	check_eq(MC.web().y, 0.0, "a clip that stills the tremble")
	_save("glowworms", "loop", _held("glowworms", "loop", "dangle", 0.0))
	MC.tick(0.016)
	check_lt(absf(float(Engine.get_meta("mc_more_gw_sway", 1.0))), 0.001, "the dangle global follows the clip")
	var sh := FileAccess.get_file_as_string("res://shaders/world/glowworm.gdshader")
	check(sh.contains("more_gw_pulse") and sh.contains("INSTANCE_CUSTOM"), "the glow-worm shader pulses and dangles")
	var ar := FileAccess.get_file_as_string("res://shaders/world/arachne.gdshader")
	check(ar.contains("web_move") and FileAccess.get_file_as_string("res://scripts/world/space/cosmos_arachne.gd").contains("_web_motion(time)"), "Arachne's web sways and trembles")
	# the cavern's own meshes carry INSTANCE_CUSTOM
	var GW: GDScript = load("res://scripts/world/looks/glowworm_look.gd")
	var one := PackedFloat32Array([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0])
	var node: Node3D = GW.build({"worms": one, "threads": one, "beads": one, "worms_c": PackedFloat32Array([0, 0.5, 2, 0]), "threads_c": PackedFloat32Array([0, 0.5, 2, 0]),
		"beads_c": PackedFloat32Array([0.4, 0.5, 2, 0]), "lights": [], "aabb": AABB(Vector3.ZERO, Vector3.ONE)})
	var thr := node.get_node("Threads") as MultiMeshInstance3D
	check(thr.multimesh.use_custom_data and thr.multimesh.instance_count == 1 and thr.material_override is ShaderMaterial, "the cavern's threads carry their depth, phase and length")
	node.free()
