extends TestCase
## Effects on a timeline (scripts/world/life/fx_clips.gd): the registry, default clips = today's effect, a saved clip changing
## what a built effect uses (baked props, live brightness / flash), reload on a changed file, the editor's model posed.

const FC := preload("res://scripts/world/life/fx_clips.gd")
const CR := preload("res://scripts/world/life/control_rig.gd")
const CLIPS := preload("res://scripts/world/life/creature_clips.gd")

var _mod := ""


func teardown() -> void:
	EditTarget.mod_id = ""
	for n in Fx.names():
		CLIPS.refresh("fx_" + n)
	if _mod != "":
		Mods.remove(_mod)
		_mod = ""


func _save(effect: String, a: Animation) -> void:
	if _mod == "":
		_mod = Mods.create("t")
	EditTarget.mod_id = _mod
	var dir := Mods.files_dir(_mod) + "art/fx_%s_3d/clips/" % effect
	DirAccess.make_dir_recursive_absolute(dir)
	check_eq(ResourceSaver.save(a, dir + FC.clip_name(effect) + ".tres"), OK, "saved")
	CLIPS.refresh("fx_" + effect)


func _clip(effect: String, control: String, v: float) -> Animation:
	var a: Animation = FC.clips("fx_" + effect)[FC.clip_name(effect)]
	var t := a.find_track(NodePath(FC.RIG_PATH + ":" + control), Animation.TYPE_POSITION_3D)
	check(t >= 0, "%s has control %s" % [effect, control])
	for k in a.track_get_key_count(t):
		a.track_set_key_value(t, k, Vector3(v, 0, 0))
	return a


func test_registry_and_default() -> void:
	for n in Fx.names():
		check(Stage3D.rig_ids().has("fx_" + n) and CR.is_control("fx_" + n), "fx_%s is a rig" % n)
		var a: Animation = FC.clips("fx_" + n)[FC.clip_name(n)]
		for c: Dictionary in CR.controls("fx_" + n):
			check_lt(absf(FC.value(a, c["name"], a.length * 0.5) - 1.0), 0.0001, "%s default %s = 1" % [n, c["name"]])
	check_eq(FC.clip_name("mining_sparks"), "loop", "a continuous effect loops")
	check_eq(FC.clip_name("explosion"), "play", "a one-shot plays")
	var names: Array = []
	for c: Dictionary in CR.controls("fx_explosion"):
		names.append(c["name"])
	check(names.has("flash") and names.has("smoke_amount") and names.has("spark_speed"), "explosion controls %s" % str(names))
	var base := {"size": 2.0}
	check(is_same(FC.props("explosion", base, 0.0), base), "no saved clip: the props are returned untouched")
	check_eq(FC.live_k("explosion", "flash", 0.3), 1.0, "no saved clip: live controls are 1")


func test_saved_clip_changes_the_effect() -> void:
	var f := Fx.new()
	f.effect = "explosion"
	f.rebuild()
	var amt0: int = (f._emitters[2] as CPUParticles3D).amount   # smoke
	check(not f.get_meta("fxc", false), "no clip: no live work")
	_save("explosion", _clip("explosion", "smoke_amount", 2.0))
	check(FC.has_saved("explosion"), "the saved clip is found")
	f.rebuild()
	check_eq((f._emitters[2] as CPUParticles3D).amount, amt0 * 2, "smoke emitter has twice the particles")
	check(f.get_meta("fxc", false), "live work on")
	check_eq((f._emitters[1] as CPUParticles3D).amount, Fx.def("explosion")["emitters"][1].get("amount", 16), "the fireball is untouched")
	_save("explosion", _clip("explosion", "flash", 0.0))
	check_lt(FC.live_k("explosion", "flash", 0.2), 0.0001, "flash live control read")
	f.free()


func test_reload_on_file_change() -> void:
	_save("dust_land", _clip("dust_land", "size", 3.0))
	check_lt(absf(FC.live_k("dust_land", "size", 0.1) - 1.0), 5.0, "reads")
	var st0: int = CLIPS.stamp("fx_dust_land")
	_save("dust_land", _clip("dust_land", "size", 0.5))
	check(CLIPS.stamp("fx_dust_land") > st0, "stamp moved on a new save")
	var m := FC.props("dust_land", {}, 0.0)
	check_lt(absf(float(m["size"]) - 0.5), 0.001, "new value used")
	FC.tick(2.0)   # (notes the clip)
	FC.tick(2.0)


func test_model_posed_with_real_effect() -> void:
	var ps := FC.scene("fx_explosion")
	var model := ps.instantiate() as Node3D
	tree.root.add_child(model)
	FC.pose_model(model, "fx_explosion", {"smoke_amount": 2.0, "amount": 1.0})
	var fx := model.get_node_or_null("Model/Fx") as Fx
	check(fx != null and fx.playing, "the real effect plays in the model")
	check_eq(fx.props.get("smoke_amount"), 2.0, "poses its props from the controls")
	var g := model.get_node("Model/G_smoke_amount") as Node3D
	check_lt(absf(g.scale.y - 2.0), 0.001, "gauge")
	model.free()
