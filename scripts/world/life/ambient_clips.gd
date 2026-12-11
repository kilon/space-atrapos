extends RefCounted
## Town, props and nature motion on control tracks (2026-12-11, animation-control track D). Two models in the Animation
## editor (control_rig.gd's provider hands them here): "ambient_town" (lamp flames, farm hover vehicles) and "ambient_nature"
## (sea waves, clouds, underwater plants). Each holds one clip, "loop" (8 s, loops), of NAMED CONTROLS keyed like ship / pad
## controls (a bone's position x - control_rig.gd). 1.0 is today's look, so the generated default clip (all 1) IS the game's
## own motion and a kind with no saved clip costs nothing. A control is either
##   - an AMPLITUDE (multiplies how far something moves: flame_flicker, flame_sway, vehicle_bob, wave_amp, flora_amp), or
##   - a PACE (how fast time runs for it: flame_pace, vehicle_pace, wave_pace, cloud_pace, flora_pace) - integrated, so
##     a changing pace never jumps the motion: the shader clock is game_time + a shift that grows by (pace - 1) x dt.
## The game: `tick(delta)` once a frame (CosmosWeatherFx._sway) samples each kind with a saved clip ONCE (art/<id>_3d/clips/
## loop.tres, polled through CreatureClips like the creatures' and ships') and sets global shader floats amb_* (the
## shaders: building - lamp flames, water - waves, clouds, underwater_flora - their clocks and amplitudes; defaults in
## project.godot and `ensure`) and the values the farm site reads (`bob`). No saved clip: nothing is set.
## Not on tracks (nothing of the kind moves in the game): banners, flags, windmills, ring rocks' spin, glow-worms' pulse.
## No class_name: load by path. Static state only.

const CLIPS := "res://scripts/world/life/creature_clips.gd"
const LOOP_LEN := 8.0
const MAX_V := 4.0
const RIG_PATH := "Rig/Skeleton3D"
const FPS := 30.0

## kind id -> {label, controls: [[name, label, is_pace]]}
const KINDS := {
	"ambient_town": {"label": "Town and props motion", "controls": [
		["flame_flicker", "Lamp flames: flicker", false], ["flame_sway", "Lamp flames: sway", false], ["flame_pace", "Lamp flames: pace", true],
		["vehicle_bob", "Hover vehicles: bob", false], ["vehicle_pace", "Hover vehicles: bob pace", true]]},
	"ambient_nature": {"label": "Nature motion", "controls": [
		["wave_amp", "Sea waves: height", false], ["wave_pace", "Sea waves: pace", true], ["cloud_pace", "Clouds: drift pace", true],
		["flora_amp", "Underwater plants: sway", false], ["flora_pace", "Underwater plants: pace", true]]},
}
## control -> the global shader float its value goes to ("" - read by code); pace controls set the shift float.
const GLOBALS := {
	"flame_flicker": "amb_flame_flick", "flame_sway": "amb_flame_sway", "flame_pace": "amb_flame_t",
	"wave_amp": "amb_wave_amp", "wave_pace": "amb_wave_t", "cloud_pace": "amb_cloud_t",
	"flora_amp": "amb_flora_amp", "flora_pace": "amb_flora_t",
}
const DEFAULTS := {   # (what project.godot / ensure make them: today's look)
	"amb_flame_t": 0.0, "amb_flame_flick": 1.0, "amb_flame_sway": 1.0, "amb_wave_t": 0.0, "amb_wave_amp": 1.0,
	"amb_cloud_t": 0.0, "amb_flora_t": 0.0, "amb_flora_amp": 1.0,
}

static var _clock := 0.0
static var _shift := {}     # pace control -> accumulated seconds ((pace - 1) integrated)
static var _val := {}       # control -> the last sampled value (amplitudes read by code)
static var _active := {}    # kind -> true while a saved clip drives it


# --- the game ----------------------------------------------------------------------------------------------------------

## Makes the global shader floats when the running game has none yet (a game started before they existed).
static func ensure() -> void:
	if Engine.has_meta("amb_globals"):
		return
	Engine.set_meta("amb_globals", true)
	for g: String in DEFAULTS:
		if not ProjectSettings.has_setting("shader_globals/" + g):
			RenderingServer.global_shader_parameter_add(g, RenderingServer.GLOBAL_VAR_TYPE_FLOAT, float(DEFAULTS[g]))


## Once a frame: every kind with a saved "loop" clip sampled once and put to the shaders / the values code reads.
static func tick(delta: float) -> void:
	_clock = fmod(_clock + delta, 3600.0)
	var clips := load(CLIPS) as GDScript
	for kind: String in KINDS:
		var a: Animation = (clips.call("saved", kind) as Dictionary).get("loop")
		if a == null:
			if _active.get(kind, false):   # (the clip was removed: today's look again)
				_active[kind] = false
				_reset(kind)
			continue
		ensure()
		_active[kind] = true
		var t := fposmod(_clock, maxf(a.length, 0.1)) if a.loop_mode != Animation.LOOP_NONE else minf(_clock, a.length)
		for c: Array in KINDS[kind]["controls"]:
			var v := clampf(sample(a, c[0], t), 0.0, MAX_V)
			_val[c[0]] = v
			if c[2]:
				_shift[c[0]] = fmod(float(_shift.get(c[0], 0.0)) + (v - 1.0) * delta, 3600.0)
			if GLOBALS.has(c[0]):
				RenderingServer.global_shader_parameter_set(GLOBALS[c[0]], float(_shift[c[0]]) if c[2] else v)


static func _reset(kind: String) -> void:
	for c: Array in KINDS[kind]["controls"]:
		_val.erase(c[0])
		_shift.erase(c[0])
		if GLOBALS.has(c[0]):
			RenderingServer.global_shader_parameter_set(GLOBALS[c[0]], float(DEFAULTS[GLOBALS[c[0]]]))


## A hover vehicle's bob offset (m): `base` is the game's own sin phase argument (time x 1.6 + its phase); 0.03 m high.
static func bob(base: float) -> float:
	return sin(base + float(_shift.get("vehicle_pace", 0.0)) * 1.6) * 0.03 * float(_val.get("vehicle_bob", 1.0))


## The value of control `c` of `anim` at `t` (1 = today's look where the clip has no such track).
static func sample(anim: Animation, c: String, t: float) -> float:
	var tr := anim.find_track(NodePath(RIG_PATH + ":" + c), Animation.TYPE_POSITION_3D)
	if tr < 0 or anim.track_get_key_count(tr) == 0:
		return 1.0
	return (anim.position_track_interpolate(tr, clampf(t, 0.0, maxf(anim.length, 0.0))) as Vector3).x


# --- the editor's models (control_rig.gd delegates) ----------------------------------------------------------------------

static func ids() -> Array:
	return KINDS.keys()


static func controls(id: String) -> Array:
	var out: Array = []
	for c: Array in KINDS[id]["controls"]:
		out.append({"name": c[0], "label": c[1]})
	return out


static func clips(id: String) -> Dictionary:
	var a := Animation.new()
	a.length = LOOP_LEN
	a.loop_mode = Animation.LOOP_LINEAR
	for c: Array in KINDS[id]["controls"]:
		var t := a.add_track(Animation.TYPE_POSITION_3D)
		a.track_set_path(t, NodePath(RIG_PATH + ":" + c[0]))
		a.track_set_interpolation_type(t, Animation.INTERPOLATION_LINEAR)
		a.track_insert_key(t, 0.0, Vector3(1, 0, 0))
		a.track_insert_key(t, LOOP_LEN, Vector3(1, 0, 0))
	return {"loop": a}


static func info(id: String) -> Dictionary:
	return {"fps": FPS, "clips": {"loop": {"n": int(LOOP_LEN * FPS), "loop": true}}, "materials": {}, "stand_m": 2.0,
		"view": {"dist": 11.0, "target": Vector3(0, 1.4, 0)}}


static func _mat(c: Color, emit := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.6
	if emit:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 2.0
	return m


static func _mesh(parent: Node3D, name: String, mesh: Mesh, at: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	parent.add_child(mi)
	return mi


## The stand-in: one gauge column per control (its height = the value; bone beside it), and the thing itself - a lamp's
## flame, a hover vehicle, a plank of sea, a cloud, a plant - posed from the values (`pose_model`).
static func scene(id: String) -> PackedScene:
	var root := Node3D.new()
	root.name = id
	var rig := Node3D.new()
	rig.name = "Rig"
	root.add_child(rig)
	var sk := Skeleton3D.new()
	sk.name = "Skeleton3D"
	rig.add_child(sk)
	var md := Node3D.new()
	md.name = "Model"
	root.add_child(md)
	var cs: Array = KINDS[id]["controls"]
	var box := BoxMesh.new()
	box.size = Vector3(0.4, 1.0, 0.4)
	for i in cs.size():
		var z := (i - (cs.size() - 1) * 0.5) * 1.1
		sk.add_bone(cs[i][0])
		sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, Vector3(1.0, 3.2, z)))
		sk.set_bone_pose_position(i, Vector3(1.0, 3.2, z))
		_mesh(md, "G_" + str(cs[i][0]), box, Vector3(-3.0, 0.5, z), _mat(Color(0.95, 0.7, 0.25) if cs[i][2] else Color(0.35, 0.7, 0.95)))
	if id == "ambient_town":
		_mesh(md, "Post", CylinderMesh.new(), Vector3(1.2, 1.0, 0), _mat(Color(0.3, 0.27, 0.25)))
		(md.get_node("Post") as MeshInstance3D).scale = Vector3(0.12, 2.0, 0.12)
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.25
		cone.height = 0.7
		_mesh(md, "Flame", cone, Vector3(1.2, 2.35, 0), _mat(Color(1.0, 0.55, 0.18), true))
		var hull := BoxMesh.new()
		hull.size = Vector3(1.8, 0.4, 0.9)
		_mesh(md, "Vehicle", hull, Vector3(1.2, 0.5, 2.0), _mat(Color(0.55, 0.62, 0.7)))
	else:
		var slab := BoxMesh.new()
		slab.size = Vector3(3.0, 0.2, 1.6)
		_mesh(md, "Sea", slab, Vector3(1.2, 0.4, -2.0), _mat(Color(0.15, 0.45, 0.65)))
		_mesh(md, "Cloud", SphereMesh.new(), Vector3(1.2, 3.0, 0.0), _mat(Color(0.95, 0.95, 1.0)))
		var frond := CylinderMesh.new()
		frond.top_radius = 0.02
		frond.bottom_radius = 0.08
		frond.height = 1.4
		_mesh(md, "Frond", frond, Vector3(1.2, 0.7, 2.0), _mat(Color(0.2, 0.55, 0.3)))
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	var lib := AnimationLibrary.new()
	lib.add_animation("loop", clips(id)["loop"])
	ap.add_animation_library("", lib)
	for n in root.find_children("*", "", true, false):
		n.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	root.free()
	return ps


## Poses `model` from its control bones' values `v` ({control: value}): the gauges, and the stand-ins' own look.
static func pose_model(model: Node3D, id: String, v: Dictionary) -> void:
	var md: Node3D = model.get_node_or_null("Model")
	if md == null:
		return
	for c: Array in KINDS[id]["controls"]:
		var g: Node3D = md.get_node_or_null("G_" + str(c[0]))
		if g:
			var h := maxf(float(v.get(c[0], 1.0)), 0.02)
			g.scale.y = h
			g.position.y = h * 0.5
	var fl: Node3D = md.get_node_or_null("Flame")
	if fl:
		fl.scale = Vector3(1, maxf(float(v.get("flame_flicker", 1.0)), 0.05), 1)
		fl.rotation.z = (float(v.get("flame_sway", 1.0)) - 1.0) * 0.4
	var ve: Node3D = md.get_node_or_null("Vehicle")
	if ve:
		ve.position.y = 0.5 + (float(v.get("vehicle_bob", 1.0)) - 1.0) * 0.4
	var se: Node3D = md.get_node_or_null("Sea")
	if se:
		se.rotation.z = (float(v.get("wave_amp", 1.0)) - 1.0) * 0.2
	var cl: Node3D = md.get_node_or_null("Cloud")
	if cl:
		cl.position.x = 1.2 + (float(v.get("cloud_pace", 1.0)) - 1.0) * 1.0
	var fr: Node3D = md.get_node_or_null("Frond")
	if fr:
		fr.rotation.z = (float(v.get("flora_amp", 1.0)) - 1.0) * 0.4
