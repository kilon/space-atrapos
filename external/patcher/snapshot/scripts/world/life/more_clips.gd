extends RefCounted
## Engines, weather, doors, radar and sea life on control tracks (2026-12-11, animation-control track F). Control models of the
## Animation editor (control_rig.gd's provider hands them here), each control keyed like ship / pad controls (a bone's position
## x - control_rig.gd). The generated default clip IS today's look, so a kind with no saved clip costs nothing in the game.
##   fx_thrust       Engine glow of the ships (yours and every NPC's): clip "throttle" - its TIME is the throttle (0 .. 2.4 s =
##                   0 .. 2.4: 1 full, 1.6 boosting, 2.2 cruise): glow_size, brightness, length (plume), flicker (sampled at
##                   full throttle: a global the engine shader reads, all ships).
##   fx_thrust_boots the walker's jet boots: clip "throttle" (0.6 weak burn, 1 full): glow_size, brightness, length.
##   fx_rain / fx_snow  clip "loop" (8 s, loops): amount, size, speed (fall), slant (wind, sideways), opacity.
##   radar_turn      clip "loop": turn (the ships' radar dishes' pace; 1 = 0.9 rad/s).
##   fish_school     clip "loop": wiggle (the schools' body wave), pace (all the sea's swimmers' tempo, integrated).
##   glowworms       The Labyrinth cavern's glow-worms (track G): clip "loop": pulse (the glow's breathing), pulse_pace, dangle (the
##                   threads and their drops swinging from the roof), dangle_pace - glowworm.gdshader's globals more_gw_*.
##   arachne_web     Arachne's web (track G): clip "loop": sway (the silk drifting), tremble (the ripple that runs out from her
##                   when she runs), pace - arachne.gdshader's instance uniforms, set by CosmosArachne from `web()`.
##   door_hangar     the warehouse / hangar doors; door_cabin the cabins' sliding doors; door_airlock the boarding bay's inner
##                   door - clips "open" (door 0 -> 1) and "close" (1 -> 0), their LENGTH the door's time: the game's door
##                   timers run at 1 / length and sample the saved clip at the progress (no eased default on top: the clip is
##                   the shape).
## Serpents (drakaina) and the other creatures already have their rig ids (creature_rig.gd: "creature_drakaina", clip "slither");
## the game reads their saved clip's sweep and pace (CosmosCreature._slither -> CreatureClips.motion).
## The game: `tick(delta)` (CosmosWeatherFx, once a frame) samples each "loop" kind with a saved clip ONCE and sets the global
## shader floats more_* (engine, underwater_life shaders; defaults in project.godot and `ensure`); the others are asked where
## they are used (`thrust`, `precip`, `turn`, `door_shape`, `door_rate`) and answer the default at once with no saved clip.
## Not on tracks (nothing of the kind moves in the game): the fishing reveal's fish (it only turns), station radars (none).
## No class_name: load by path. Static state only.

const CLIPS := "res://scripts/world/life/creature_clips.gd"
const AMB := "res://scripts/world/life/ambient_clips.gd"
const RIG_PATH := "Rig/Skeleton3D"
const FPS := 30.0
const LOOP_LEN := 8.0
const THROTTLE_LEN := 2.4
const MAX_V := 4.0

## id -> {label, clips: [names], len: {clip: seconds}, shape: "linear" | "smooth" (the doors' default), controls: [[name, label, default]]}
const KINDS := {
	"fx_thrust": {"label": "Engine glow (ships)", "clips": ["throttle"], "controls": [
		["glow_size", "Glow size", 1.0], ["brightness", "Brightness", 1.0], ["length", "Plume length", 1.0], ["flicker", "Flicker (full throttle)", 0.0]]},
	"fx_thrust_boots": {"label": "Jet boots", "clips": ["throttle"], "controls": [
		["glow_size", "Flame width", 1.0], ["brightness", "Brightness", 1.0], ["length", "Flame length", 1.0]]},
	"fx_rain": {"label": "Rain", "clips": ["loop"], "controls": [
		["amount", "Amount", 1.0], ["size", "Drop size", 1.0], ["speed", "Fall speed", 1.0], ["slant", "Wind slant", 0.0], ["opacity", "Opacity", 1.0]]},
	"fx_snow": {"label": "Snow", "clips": ["loop"], "controls": [
		["amount", "Amount", 1.0], ["size", "Flake size", 1.0], ["speed", "Fall speed", 1.0], ["slant", "Wind slant", 0.0], ["opacity", "Opacity", 1.0]]},
	"glowworms": {"label": "Glow-worms (Labyrinth cavern)", "clips": ["loop"], "controls": [
		["pulse", "Glow pulse", 1.0], ["pulse_pace", "Pulse pace", 1.0], ["dangle", "Thread dangle", 1.0], ["dangle_pace", "Dangle pace", 1.0]]},
	"arachne_web": {"label": "Arachne's web", "clips": ["loop"], "controls": [
		["sway", "Web sway", 1.0], ["tremble", "Tremble when she runs", 1.0], ["pace", "Pace", 1.0]]},
	"radar_turn": {"label": "Radar dish", "clips": ["loop"], "controls": [["turn", "Turning pace", 1.0]]},
	"fish_school": {"label": "Fish schools", "clips": ["loop"], "controls": [["wiggle", "Body wiggle", 1.0], ["pace", "Swimming pace", 1.0]]},
	"door_hangar": {"label": "Hangar doors", "clips": ["open", "close"], "len": 3.2, "shape": "linear", "controls": [["door", "Door open", 0.0]]},
	"door_cabin": {"label": "Cabin doors", "clips": ["open", "close"], "len": 0.34, "shape": "smooth", "controls": [["door", "Door open", 0.0]]},
	"door_airlock": {"label": "Airlock inner door", "clips": ["open", "close"], "len": 0.65, "shape": "smooth", "controls": [["door", "Door open", 0.0]]},
}
const GLOBALS := {"more_school_amp": 1.0, "more_school_t": 0.0, "more_thrust_flick": 0.0}
## Track G's (a running game made its first set already: the guard key of its own).
const GLOBALS_G := {"more_thrust_flick_lo": 0.0, "more_thrust_flick_boost": 0.0, "more_thrust_flick_cruise": 0.0,
	"more_gw_pulse": 1.0, "more_gw_pulse_t": 0.0, "more_gw_sway": 1.0, "more_gw_sway_t": 0.0}
const VIEWS := {"glowworms": {"dist": 10.0, "target": Vector3(0.6, 2.7, 0)}, "arachne_web": {"dist": 8.0, "target": Vector3(0.6, 2.2, 0)},
	"fish_school": {"dist": 11.0, "target": Vector3(0.6, 1.8, 0)}, "fx_rain": {"dist": 9.0, "target": Vector3(0.6, 1.8, 0)}, "fx_snow": {"dist": 9.0, "target": Vector3(0.6, 1.8, 0)}}
const LOOPS := ["fx_rain", "fx_snow", "radar_turn", "fish_school", "glowworms", "arachne_web"]

static var _clock := 0.0
static var _val := {}        # id -> {control: value} while a saved "loop" clip drives it
static var _shift := 0.0     # the school pace's integrated seconds
static var _flick := 0.0
static var _ships_in := 0.0
static var _gshift := {}     # "glowworms" pulse_pace / dangle_pace -> integrated seconds


# --- the game ----------------------------------------------------------------------------------------------------------

static func _cl() -> GDScript:
	return load(CLIPS)


## Makes the global shader floats when the running game has none yet (a game started before they existed).
static func ensure() -> void:
	if not Engine.has_meta("more_globals"):
		Engine.set_meta("more_globals", true)
		for g: String in GLOBALS:
			if not ProjectSettings.has_setting("shader_globals/" + g):
				RenderingServer.global_shader_parameter_add(g, RenderingServer.GLOBAL_VAR_TYPE_FLOAT, float(GLOBALS[g]))
	if not Engine.has_meta("more_globals_g"):
		Engine.set_meta("more_globals_g", true)
		for g: String in GLOBALS_G:
			if not ProjectSettings.has_setting("shader_globals/" + g):
				RenderingServer.global_shader_parameter_add(g, RenderingServer.GLOBAL_VAR_TYPE_FLOAT, float(GLOBALS_G[g]))


static func sample(a: Animation, c: String, t: float, dflt: float) -> float:
	if a == null:
		return dflt
	var tr := a.find_track(NodePath(RIG_PATH + ":" + c), Animation.TYPE_POSITION_3D)
	if tr < 0 or a.track_get_key_count(tr) == 0:
		return dflt
	return (a.position_track_interpolate(tr, clampf(t, 0.0, maxf(a.length, 0.0))) as Vector3).x


static func _saved(id: String, clip: String) -> Animation:
	return (_cl().call("saved", id) as Dictionary).get(clip)


## Once a frame: each "loop" kind with a saved clip sampled once (what the game reads), the shaders' globals set.
static func tick(delta: float) -> void:
	ensure()
	(load("res://scripts/world/life/farm_rig.gd") as GDScript).call("tick", delta)   # (the farm's olive trees / grain / vines: a saved wind clip's amp and pace into farm.gdshader's globals)
	_ships_in -= delta
	if _ships_in <= 0.0:   # (once a second: the ships standing still pose again when their clip was saved - ControlClips.refresh_ships)
		_ships_in = 1.0
		(load("res://scripts/world/life/control_clips.gd") as GDScript).call("refresh_ships", Engine.get_main_loop() as SceneTree)
	_clock = fmod(_clock + delta, 3600.0)
	for id: String in LOOPS:
		var a := _saved(id, "loop")
		if a == null:
			_val.erase(id)
			continue
		var t := fposmod(_clock, maxf(a.length, 0.1)) if a.loop_mode != Animation.LOOP_NONE else minf(_clock, a.length)
		var d := {}
		for c: Array in KINDS[id]["controls"]:
			d[c[0]] = clampf(sample(a, c[0], t, c[2]), -MAX_V, MAX_V)
		_val[id] = d
	var school: Dictionary = _val.get("fish_school", {})
	var want_t := _shift
	if school.is_empty():
		want_t = 0.0
		_shift = 0.0
	else:
		_shift = fmod(_shift + (float(school["pace"]) - 1.0) * delta, 3600.0)
		want_t = _shift
	_put("more_school_t", want_t)
	_put("more_school_amp", float(school.get("wiggle", 1.0)))
	var th := _saved("fx_thrust", "throttle")
	_put("more_thrust_flick", maxf(sample(th, "flicker", 1.0, 0.0), 0.0) if th != null else 0.0)
	for e: Array in [["more_thrust_flick_lo", 0.5], ["more_thrust_flick_boost", 1.6], ["more_thrust_flick_cruise", 2.2]]:   # (the flicker's curve over the throttle)
		_put(e[0], maxf(sample(th, "flicker", e[1], 0.0), 0.0) if th != null else 0.0)
	var gw: Dictionary = _val.get("glowworms", {})
	for c: String in ["pulse_pace", "dangle_pace"]:
		_gshift[c] = fmod(float(_gshift.get(c, 0.0)) + (float(gw[c]) - 1.0) * delta, 3600.0) if not gw.is_empty() else 0.0
	_put("more_gw_pulse", float(gw.get("pulse", 1.0)))
	_put("more_gw_pulse_t", float(_gshift.get("pulse_pace", 0.0)))
	_put("more_gw_sway", float(gw.get("dangle", 1.0)))
	_put("more_gw_sway_t", float(_gshift.get("dangle_pace", 0.0)))


static func _put(g: String, v: float) -> void:
	if not is_equal_approx(float(Engine.get_meta("mc_" + g, GLOBALS.get(g, GLOBALS_G.get(g, 0.0)))), v):
		Engine.set_meta("mc_" + g, v)
		RenderingServer.global_shader_parameter_set(g, v)


## A ship's engines at throttle `k` (the fx_thrust / fx_thrust_boots clip "throttle" at k): Vector3(glow size, brightness,
## plume length) multipliers - ONE with no saved clip.
static func thrust(id: String, k: float) -> Vector3:
	var a := _saved(id, "throttle")
	if a == null:
		return Vector3.ONE
	return Vector3(maxf(sample(a, "glow_size", k, 1.0), 0.0), maxf(sample(a, "brightness", k, 1.0), 0.0), maxf(sample(a, "length", k, 1.0), 0.0))


## Arachne's web now: Vector3(sway, tremble, pace) multipliers - ONE with no saved clip (the default motion).
static func web() -> Vector3:
	var v: Dictionary = _val.get("arachne_web", {})
	if v.is_empty():
		return Vector3.ONE
	return Vector3(maxf(float(v["sway"]), 0.0), maxf(float(v["tremble"]), 0.0), maxf(float(v["pace"]), 0.05))


## Rain / snow particles `gp` of `kind` shaped by the saved clip (called after CosmosWeatherFx._follow each frame it falls).
static func precip(gp: GPUParticles3D, kind: String) -> void:
	var v: Dictionary = _val.get("fx_" + kind, {})
	var pm := gp.process_material as ParticleProcessMaterial
	if pm == null:
		return
	if v.is_empty():
		if gp.has_meta("mc_base"):   # (the clip removed: today's look again)
			var b0: Array = gp.get_meta("mc_base")
			pm.scale_min = b0[0]
			pm.scale_max = b0[1]
			pm.initial_velocity_min = b0[2]
			pm.initial_velocity_max = b0[3]
			gp.transparency = 0.0
			gp.remove_meta("mc_base")
		return
	if not gp.has_meta("mc_base"):
		gp.set_meta("mc_base", [pm.scale_min, pm.scale_max, pm.initial_velocity_min, pm.initial_velocity_max])
	var b: Array = gp.get_meta("mc_base")
	var sz := maxf(float(v["size"]), 0.05)
	var sp := maxf(float(v["speed"]), 0.05)
	pm.scale_min = float(b[0]) * sz
	pm.scale_max = float(b[1]) * sz
	pm.initial_velocity_min = float(b[2]) * sp
	pm.initial_velocity_max = float(b[3]) * sp
	pm.gravity *= sp
	gp.amount_ratio = clampf(gp.amount_ratio * maxf(float(v["amount"]), 0.0), 0.0, 1.0)
	if absf(float(v["slant"])) > 0.001:
		pm.direction = (pm.direction + Vector3(float(v["slant"]), 0.0, 0.0)).normalized()
	gp.transparency = 1.0 - clampf(float(v["opacity"]), 0.0, 1.0)


## The ships' radar dishes' turning pace (1 = today's).
static func turn() -> float:
	var v: Dictionary = _val.get("radar_turn", {})
	return float(v.get("turn", 1.0)) if not v.is_empty() else 1.0


## The sea swimmers' tempo multiplier now (1 = today's; the shader's own clock shift is the integrated part).
static func school_pace() -> float:
	var v: Dictionary = _val.get("fish_school", {})
	return float(v.get("pace", 1.0)) if not v.is_empty() else 1.0


## Door `id` (opening when `up`) at progress `k` (0 shut .. 1 open, moved linearly at `door_rate`): the saved clip's value
## (the clip "open" at k x its length, "close" at (1 - k) x its length), else `dflt` (the game's own easing).
static func door_shape(id: String, k: float, up: bool, dflt: float) -> float:
	var a := _saved(id, "open" if up else "close")
	if a == null:
		return dflt
	return clampf(sample(a, "door", (k if up else 1.0 - k) * a.length, k), 0.0, 1.0)


## How fast door `id`'s progress moves (1 / s): the saved clip's length, else `dflt`.
static func door_rate(id: String, up: bool, dflt: float) -> float:
	var a := _saved(id, "open" if up else "close")
	return 1.0 / maxf(a.length, 0.05) if a != null else dflt


# --- the editor's models (control_rig.gd delegates) ----------------------------------------------------------------------

static func ids() -> Array:
	return KINDS.keys()


static func controls(id: String) -> Array:
	var out: Array = []
	for c: Array in KINDS[id]["controls"]:
		out.append({"name": c[0], "label": c[1]})
	return out


static func _keys(a: Animation, c: String, pairs: Array) -> void:
	var t := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(t, NodePath(RIG_PATH + ":" + c))
	a.track_set_interpolation_type(t, Animation.INTERPOLATION_LINEAR)
	for p: Array in pairs:
		a.track_insert_key(t, float(p[0]), Vector3(float(p[1]), 0, 0))


static func clips(id: String) -> Dictionary:
	var kind: Dictionary = KINDS[id]
	var out := {}
	for name: String in kind["clips"]:
		var a := Animation.new()
		match name:
			"throttle":
				a.length = THROTTLE_LEN
			"loop":
				a.length = LOOP_LEN
				a.loop_mode = Animation.LOOP_LINEAR
			_:
				a.length = float(kind["len"])
		for c: Array in kind["controls"]:
			if name == "open" or name == "close":
				var up := name == "open"
				var pairs: Array = []
				var n := 10 if kind["shape"] == "smooth" else 1
				for i in n + 1:
					var p := float(i) / n
					var e := smoothstep(0.0, 1.0, p) if kind["shape"] == "smooth" else p
					pairs.append([p * a.length, e if up else 1.0 - e])
				_keys(a, c[0], pairs)
			else:
				_keys(a, c[0], [[0.0, c[2]], [a.length, c[2]]])
		out[name] = a
	return out


static func info(id: String) -> Dictionary:
	var cl := {}
	var a := clips(id)
	for n: String in a:
		cl[n] = {"n": int(round((a[n] as Animation).length * FPS)), "loop": (a[n] as Animation).loop_mode != Animation.LOOP_NONE}
	return {"fps": FPS, "clips": cl, "materials": {}, "stand_m": 2.0, "view": VIEWS.get(id, {"dist": 11.0, "target": Vector3(0, 1.4, 0)})}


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


## The stand-in: one gauge column per control (its height = the value; a bone beside it) and the thing itself, posed from the
## values (`pose_model`): a glow and its plume, a streak of rain, two door leaves, a dish, a fish.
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
		sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, Vector3(float(cs[i][2]), 3.2, z)))
		sk.set_bone_pose_position(i, Vector3(float(cs[i][2]), 3.2, z))
		_mesh(md, "G_" + str(cs[i][0]), box, Vector3(-3.0, 0.5, z), _mat(Color(0.35, 0.7, 0.95)))
	if id.begins_with("fx_thrust"):
		_mesh(md, "Glow", SphereMesh.new(), Vector3(1.2, 1.2, 0), _mat(Color(0.45, 0.75, 1.0), true))
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.5
		cone.height = 2.0
		var pl := _mesh(md, "Plume", cone, Vector3(3.0, 1.2, 0), _mat(Color(0.45, 0.75, 1.0), true))
		pl.rotation.z = -PI * 0.5
	elif id == "fx_rain" or id == "fx_snow" or id == "fish_school" or id == "glowworms" or id == "arachne_web":
		(load("res://scripts/world/life/preview_motion.gd") as GDScript).call("stand_in", md, id)   # (moving stand-ins: preview_motion.gd)
	elif id.begins_with("door_"):
		var leaf := BoxMesh.new()
		leaf.size = Vector3(1.0, 2.2, 0.15)
		_mesh(md, "LeafL", leaf, Vector3(0.7, 1.1, 0), _mat(Color(0.6, 0.65, 0.7)))
		_mesh(md, "LeafR", leaf, Vector3(1.7, 1.1, 0), _mat(Color(0.6, 0.65, 0.7)))
	elif id == "radar_turn":
		_mesh(md, "Post", CylinderMesh.new(), Vector3(1.4, 0.5, 0), _mat(Color(0.5, 0.5, 0.55)))
		(md.get_node("Post") as MeshInstance3D).scale = Vector3(0.1, 1.0, 0.1)
		var dish := BoxMesh.new()
		dish.size = Vector3(1.6, 0.1, 0.6)
		_mesh(md, "Dish", dish, Vector3(1.4, 1.2, 0), _mat(Color(0.85, 0.85, 0.9)))
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	var lib := AnimationLibrary.new()
	var cl := clips(id)
	for n: String in cl:
		lib.add_animation(n, cl[n])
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
			var h := maxf(absf(float(v.get(c[0], c[2]))), 0.02)
			g.scale.y = h
			g.position.y = h * 0.5
	var gl: Node3D = md.get_node_or_null("Glow")
	if gl:
		gl.scale = Vector3.ONE * maxf(float(v.get("glow_size", 1.0)), 0.05)
		var m := (gl as MeshInstance3D).material_override as StandardMaterial3D
		if m:
			m.emission_energy_multiplier = 2.0 * float(v.get("brightness", 1.0))
	var pl: Node3D = md.get_node_or_null("Plume")
	if pl:
		pl.scale = Vector3(maxf(float(v.get("glow_size", 1.0)), 0.05), maxf(float(v.get("length", 1.0)), 0.05), maxf(float(v.get("glow_size", 1.0)), 0.05))
		pl.position.x = 2.2 + float(v.get("length", 1.0))
		var pm := (pl as MeshInstance3D).material_override as StandardMaterial3D
		if pm:
			pm.emission_energy_multiplier = 2.0 * float(v.get("brightness", 1.0))
	var ll: Node3D = md.get_node_or_null("LeafL")
	var lr: Node3D = md.get_node_or_null("LeafR")
	if ll and lr:
		var k := clampf(float(v.get("door", 0.0)), 0.0, 1.0)
		ll.position.x = 1.2 - 0.5 - k * 0.9
		lr.position.x = 1.2 + 0.5 + k * 0.9
