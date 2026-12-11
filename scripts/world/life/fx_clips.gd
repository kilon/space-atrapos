extends RefCounted
## Effects on a timeline (2026-12-11, animation-control track E). Every effect of data/effects.json (explosion, dust_land,
## dust_jet, bolt_hit, bolt_hit_ground, mining_sparks, water_spray) is a control model in the Animation editor, id
## "fx_<effect>" (control_rig.gd's provider hands them here), with one clip: "play" (a one-shot: its life) or "loop" (an effect
## whose emitters all keep emitting: 4 s, loops). Controls are multipliers keyed like ship / pad controls (a bone's position x),
## 1.0 = today's effect - so the generated default clip IS the game's own effect and an effect with no saved clip costs nothing.
##   BAKED when an emitter starts (sampled at the emitter's delay, so later emitters of an explosion follow later keys; put into
##   the Fx's PROPS, `props()`): amount, size, speed, opacity, + by family present: smoke_amount, smoke_size, spark_amount,
##   spark_speed, glow_amount, glow_size.
##   LIVE (a few emitters a frame, only effects with a saved clip): brightness (the emitters' colour), flash (the light's energy).
## The game: Fx.rebuild calls `props`, Fx._process `live_k`; `tick(delta)` (CosmosWeatherFx, once a frame, paced to 1 s) notices a
## saved / changed clip (CreatureClips.saved polls the files) and rebuilds that effect's live Fx nodes. Nothing per particle.
## Not covered (not data effects): the engines' thrust glow and the weather's rain / snow particles (code-made).
## No class_name: load by path. Static state only.

const CLIPS := "res://scripts/world/life/creature_clips.gd"
const RIG_PATH := "Rig/Skeleton3D"
const FPS := 30.0
const LOOP_LEN := 4.0
const MAX_V := 4.0
const PREFIX := "fx_"
## [control, label, PROPS key or "" (live), family needed ("" any, "light")]
const CONTROLS := [
	["amount", "How many particles", "amount", ""], ["size", "Particle size", "size", ""], ["speed", "Fly-out speed", "speed", ""],
	["opacity", "Opacity", "opacity", ""], ["brightness", "Brightness (live)", "", ""],
	["smoke_amount", "Smoke: how many", "smoke_amount", "smoke"], ["smoke_size", "Smoke: size", "smoke_size", "smoke"],
	["spark_amount", "Sparks: how many", "spark_amount", "spark"], ["spark_speed", "Sparks: speed", "spark_speed", "spark"],
	["glow_amount", "Glows: how many", "glow_amount", "glow"], ["glow_size", "Glows: size", "glow_size", "glow"],
	["flash", "Flash of light (live)", "", "light"],
]

static var _noted := {}       # effect -> the stamp last seen (tick)
static var _next := 0.0
static var _clock := 0.0
static var _defaults := {}
static var _scale := {}


static func _cl() -> GDScript:
	return load(CLIPS)


static func ids() -> Array:
	var out: Array = []
	for n in Fx.names():
		out.append(PREFIX + str(n))
	return out


static func effect_of(id: String) -> String:
	return id.substr(PREFIX.length())


## The families of emitters `effect` has, plus "light" when it flashes.
static func _families(effect: String) -> Dictionary:
	var out := {}
	var d := Fx.def(effect)
	for e in d.get("emitters", []):
		if e is Dictionary:
			out[Fx.family(e)] = true
	var l = d.get("light")
	if l is Dictionary and float(l.get("energy", 0.0)) > 0.0:
		out["light"] = true
	return out


static func _list(effect: String) -> Array:
	var fam := _families(effect)
	var out: Array = []
	for c: Array in CONTROLS:
		if c[3] == "" or fam.has(c[3]):
			out.append(c)
	return out


static func is_loop(effect: String) -> bool:
	for e in Fx.def(effect).get("emitters", []):
		if e is Dictionary and bool(Fx.val(e, "one_shot")):
			return false
	return true


## The clip's name and length for `effect`.
static func clip_name(effect: String) -> String:
	return "loop" if is_loop(effect) else "play"


static func _length(effect: String) -> float:
	if is_loop(effect):
		return LOOP_LEN
	var t := float(Fx.def(effect).get("duration", 1.0))
	for e in Fx.def(effect).get("emitters", []):
		if e is Dictionary:
			t = maxf(t, float(Fx.val(e, "delay")) + float(Fx.val(e, "lifetime")))
	return clampf(t, 0.5, 6.0)


# --- the game -----------------------------------------------------------------------------------------------------------

static func saved_clip(effect: String) -> Animation:
	var s: Dictionary = _cl().call("saved", PREFIX + effect)
	return s.get(clip_name(effect))


static func has_saved(effect: String) -> bool:
	return saved_clip(effect) != null


static func value(a: Animation, c: String, t: float) -> float:
	var tr := a.find_track(NodePath(RIG_PATH + ":" + c), Animation.TYPE_POSITION_3D)
	if tr < 0 or a.track_get_key_count(tr) == 0:
		return 1.0
	return clampf((a.position_track_interpolate(tr, clampf(t, 0.0, maxf(a.length, 0.0))) as Vector3).x, 0.0, MAX_V)


## `base` (an Fx's moved PROPS) with the saved clip's baked controls at time `t` (an emitter's delay) multiplied in. No saved
## clip: `base` itself.
static func props(effect: String, base: Dictionary, t: float) -> Dictionary:
	var a := saved_clip(effect)
	if a == null:
		return base
	var m := base.duplicate()
	for c: Array in _list(effect):
		if c[2] != "":
			m[c[2]] = Fx.prop(base, c[2]) * value(a, c[0], t)
	return m


## A live control's value `t` seconds into the effect (1 with no saved clip); a loop wraps.
static func live_k(effect: String, control: String, t: float) -> float:
	var a := saved_clip(effect)
	if a == null:
		return 1.0
	return value(a, control, fposmod(t, a.length) if a.loop_mode != Animation.LOOP_NONE else t)


## Once a frame (paced to ~1 s): a saved clip that appeared, changed or went is noticed and the effect's live Fx nodes rebuilt.
static func tick(delta: float) -> void:
	_clock += delta
	if _clock < _next:
		return
	_next = _clock + 1.0
	for n in Fx.names():
		var id := PREFIX + str(n)
		var st := int(_cl().call("stamp", id)) * 2 + (1 if has_saved(str(n)) else 0)
		if _noted.has(n) and _noted[n] != st:
			Fx._refresh(str(n))
		_noted[n] = st


# --- the editor's models (control_rig.gd delegates) ------------------------------------------------------------------------

static func controls(id: String) -> Array:
	var out: Array = []
	for c: Array in _list(effect_of(id)):
		out.append({"name": c[0], "label": c[1]})
	return out


static func clips(id: String) -> Dictionary:
	var effect := effect_of(id)
	var n := clip_name(effect)
	var len := _length(effect)
	var a := Animation.new()
	a.length = len
	a.loop_mode = Animation.LOOP_LINEAR if n == "loop" else Animation.LOOP_NONE
	for c: Array in _list(effect):
		var t := a.add_track(Animation.TYPE_POSITION_3D)
		a.track_set_path(t, NodePath(RIG_PATH + ":" + c[0]))
		a.track_set_interpolation_type(t, Animation.INTERPOLATION_LINEAR)
		a.track_insert_key(t, 0.0, Vector3(1, 0, 0))
		a.track_insert_key(t, len, Vector3(1, 0, 0))
	return {n: a}


## The effect's real size (m, a radius): the widest of its emitters' particles (scale x its curve's peak, halved) and how far they
## fly (velocity x lifetime, halved - damping eats the rest), at the editor's playing scale (1: made for its own size).
static func extent(effect: String) -> float:
	var r := 0.5
	for e in Fx.def(effect).get("emitters", []):
		if not e is Dictionary:
			continue
		var sc: Array = Fx.val(e, "scale") if Fx.val(e, "scale") is Array else [1.0, 1.0]
		var peak := 1.0
		for k in e.get("scale_curve", []):
			peak = maxf(peak, float(k[1]))
		var size := float(Fx.val(e, "size")) if Fx.val(e, "size") != null else 0.0
		var vel: Array = Fx.val(e, "velocity") if Fx.val(e, "velocity") is Array else [0.0, 0.0]
		var fly := float(vel[1]) * float(Fx.val(e, "lifetime")) * 0.5 + size
		r = maxf(r, maxf(float(sc[1]) * peak * 0.5, fly + float(sc[1]) * 0.5))
	return r


## The editor's camera: back far enough to see the whole effect (its radius x 2.6, at least 9 m), aimed at its middle.
static func view(effect: String) -> Dictionary:
	var r := extent(effect)
	return {"dist": clampf(r * 2.6, 9.0, 160.0), "target": Vector3(0, 1.0 + minf(r * 0.3, 6.0), 0)}


static func info(id: String) -> Dictionary:
	var effect := effect_of(id)
	var n := clip_name(effect)
	return {"fps": FPS, "clips": {n: {"n": int(_length(effect) * FPS), "loop": n == "loop"}}, "materials": {}, "stand_m": 2.0,
		"view": view(effect)}


static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.6
	return m


## The stand-in: a gauge column a control (height = value, bone beside it); the real effect is added at the first pose.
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
	var cs := _list(effect_of(id))
	var box := BoxMesh.new()
	box.size = Vector3(0.3, 1.0, 0.3)
	for i in cs.size():
		var z := (i - (cs.size() - 1) * 0.5) * 0.7
		sk.add_bone(cs[i][0])
		sk.set_bone_rest(i, Transform3D(Basis.IDENTITY, Vector3(1.0, 3.2, z)))
		sk.set_bone_pose_position(i, Vector3(1.0, 3.2, z))
		var mi := MeshInstance3D.new()
		mi.name = "G_" + str(cs[i][0])
		mi.mesh = box
		mi.material_override = _mat(Color(0.95, 0.7, 0.25) if cs[i][2] == "" else Color(0.35, 0.7, 0.95))
		mi.position = Vector3(-3.5, 0.5, z)
		md.add_child(mi)
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	var lib := AnimationLibrary.new()
	var cl := clips(id)
	for n in cl:
		lib.add_animation(n, cl[n])
	ap.add_animation_library("", lib)
	for n in root.find_children("*", "", true, false):
		n.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	root.free()
	return ps


## Poses `model` from the control values `v`: the gauges, and the REAL effect (an Fx node "Fx" under Model, made when missing)
## rebuilt with the values as its PROPS when they changed and played again whenever it has finished.
static func pose_model(model: Node3D, id: String, v: Dictionary) -> void:
	var md: Node3D = model.get_node_or_null("Model")
	if md == null:
		return
	var effect := effect_of(id)
	var m := {}
	for c: Array in _list(effect):
		var g: Node3D = md.get_node_or_null("G_" + str(c[0]))
		var x := clampf(float(v.get(c[0], 1.0)), 0.0, MAX_V)
		if g:
			g.scale.y = maxf(x, 0.02)
			g.position.y = maxf(x, 0.02) * 0.5
		if c[2] != "":
			if absf(x - 1.0) > 0.001:
				m[c[2]] = x
		elif c[0] == "brightness":
			if absf(x - 1.0) > 0.001:
				m["brightness"] = x
		elif absf(x - 1.0) > 0.001:   # flash: the light's energy x x
			m["flash"] = (x - 1.0) * float((Fx.def(effect).get("light", {}) as Dictionary).get("energy", 0.0))
	var fx: Fx = md.get_node_or_null("Fx")
	if fx == null or fx.effect != effect:
		if fx:
			fx.queue_free()
		fx = Fx.new()
		fx.name = "Fx"
		fx.effect = effect
		fx.keep = true
		fx.set_meta("preview", true)   # (the editor poses it from the keys: the saved clip not applied on top)
		fx.position = Vector3(0, 1.0, 0)
		md.add_child(fx)
		fx.set_meta("sig", "")
	var sig := str(m)
	if str(fx.get_meta("sig", "")) != sig:
		fx.set_meta("sig", sig)
		fx.props = m
		fx.rebuild()
		fx.play()
	elif not fx.playing:
		fx.play()
