class_name MorpheasAnim
extends RefCounted
## Morpheas's preview in motion: the asset's own animation played live under the
## preview (its bar: Play / Pause, the speed, the time, Rewind, and the motion's own
## inputs and actions). What moves it - the build says (its result's "anim"), or the
## preview finds it:
##   "rig"      - an animal on its own skeleton (CosmosMammoth, CosmosFox): the edited
##                script's Rig, its step(delta, v, size, idle, alarm) each frame - its
##                speed, its size, standing about, upset; the act it does standing about
##                (its own: graze, fan, pounce...) and its calls (the mammoth's trumpet);
##   "creature" - the generic kit (CosmosCreature.animate): its parts' pivots turned by its
##                gait - no skeleton - and the rigged or flying ones it builds too;
##   "shader"   - motion in the shader (the dragonfly's wings, the aeromanta's waves): their
##                uniforms (phase, flap, wave, bend) driven as the game drives them;
##   "clips"    - a character's clips (its AnimationPlayer, advanced by hand);
##   "clock"    - any shader with a `clock` uniform (monster.gdshader's sway): set to the
##                preview's time, so it pauses and slows - TIME itself can't be.
## The time, the play state and the inputs outlive a rebuild of the same asset: an edit
## of Rig.step comes back moving, where it was (the new rig warmed up to it on the build's
## worker - MorpheasAdapters._beast). A runtime error in the copy's code while it plays
## (MorpheasDebug.copy_errors) pauses it.

signal changed   # (the bar: what it shows changed)

var playing := true
var speed := 1.0
var t := 0.0
var kind := ""
## The motion's inputs: [key, default, lo, hi] | [key, bool] | [key, default, [options]].
var defs: Array = []
var inputs := {}
## Its actions: [[method, label]] (the rig's, called on it).
var actions: Array = []
## Bones edited in the code: the source has a BONES const (CosmosMammoth's, CosmosFox's).
var bones_editable := false
var owner_id := ""
var error := false
var _live := false           # (bound to what's shown: not between a build's clear and its showing)

var _a := {}                 # the build's "anim"
var _root: Node3D
var _mats: Array = []        # [ShaderMaterial, {uniform: true}]
var _ap: AnimationPlayer
var _clip := ""
var _forced := ""            # (a rig's act held)

var _bar: HFlowContainer
var _play: Button
var _speed: SpinBox
var _time: Label
var _inputs: Array = []      # the inputs' controls in the bar (made again for each asset)


## The motion of what was just shown under `root`: the build's `a` ({} - the preview looks for
## a clock), `id` the asset's (the same as before: the time and inputs kept).
func bind(a: Dictionary, root: Node3D, id: String) -> void:
	var same := id == owner_id
	owner_id = id
	_a = a
	_root = root
	_live = true
	_mats.clear()
	_ap = null
	_clip = ""
	error = false
	kind = str(a.get("kind", ""))
	defs = (a.get("inputs", []) as Array).duplicate(true)
	actions = (a.get("actions", []) as Array).duplicate(true)
	bones_editable = bool(a.get("bones_const", false))
	for g in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		var ms: Array = [gi.material_override]
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh:
			for i in (gi as MeshInstance3D).mesh.get_surface_count():
				ms.append((gi as MeshInstance3D).get_surface_override_material(i))
		for m in ms:
			if m is ShaderMaterial and (m as ShaderMaterial).shader and not _mats.any(func(e): return e[0] == m):
				var u := {}
				for d in (m as ShaderMaterial).shader.get_shader_uniform_list():
					u[str(d["name"])] = true
				_mats.append([m, u])
	if kind == "" and _mats.any(func(e): return e[1].has("clock")):
		kind = "clock"
	if kind == "clips":
		var aps := root.find_children("*", "AnimationPlayer", true, false)
		_ap = aps[0] if not aps.is_empty() else null
		if _ap:
			_ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
			var cid := str(a.get("model_id", ""))
			if cid != "":
				Stage3D.use_clips(_ap, cid)
				Stage3D.loop_clips(_ap, cid)
			var names: Array = Array(_ap.get_animation_list()).filter(func(n): return str(n) != "RESET")
			var first := str(a.get("first", ""))   # (the clip it opens on: a weapon's "rest" - else idle, else the first)
			if not names.has(first):
				first = "idle" if names.has("idle") else (str(names[0]) if not names.is_empty() else "")
			defs = [["clip", first, names]]
	if not same:
		t = 0.0
		playing = true
		inputs = {}
	for d in defs:
		if not inputs.has(d[0]) or (d.size() >= 3 and d[2] is Array and not inputs[d[0]] in d[2]):
			inputs[d[0]] = d[1]
	_forced = ""
	_apply_act()
	_pose(0.0)
	_fill_bar()


## What it moved is going (a new build's coming): nothing stepped till bind() - the time, the
## inputs and the play state kept.
func unbind() -> void:
	_live = false
	_a = {}
	_mats.clear()
	_ap = null


## The time and inputs a build starts from (its rig warmed up to them): {} for another asset.
func ctx_for(id: String) -> Dictionary:
	if id != owner_id:
		return {}
	return {"t": t, "inputs": inputs.duplicate(true), "playing": playing}


func has_motion() -> bool:
	return kind != ""


## One frame of the preview: on by `dt` (scaled) if playing.
func advance(dt: float) -> void:
	if kind == "" or not _live or _root == null or not is_instance_valid(_root):
		return
	if not playing:
		return
	var d := dt * speed
	t += d
	var e := MorpheasDebug.copy_errors
	_pose(d)
	if MorpheasDebug.copy_errors > e:
		playing = false   # (the copy's code failed playing - the Output says where: paused, not repeated each frame)
		error = true
		_sync_bar()
	if _time:
		_time.text = _time_text()


func set_playing(on: bool) -> void:
	playing = on
	error = false
	_sync_bar()


func toggle() -> void:
	set_playing(not playing)


## Back to the start (a clip's first frame; a rig goes on from where it is).
func rewind() -> void:
	t = 0.0
	if _ap and _clip != "":
		_ap.seek(0.0, true)
	_pose(0.0)
	if _time:
		_time.text = _time_text()


func set_input(k: String, v: Variant) -> void:
	inputs[k] = v
	if k == "act":
		_apply_act()
	if k == "clip":
		_pose(0.0)


## An input set from a script (the doc shots, the frame-rate tour, LiveLink): its control shows it too.
func put(k: String, v: Variant) -> void:
	set_input(k, v)
	_fill_bar()


## Calls the rig's action `m` (the mammoth's call_out).
func act(m: String) -> void:
	var rig: Object = _a.get("rig")
	if rig and rig.has_method(m):
		rig.call(m)


func _pose(d: float) -> void:
	if not _live:
		return
	match kind:
		"rig":
			var rig: Object = _a.get("rig")
			if rig == null:
				return
			if _forced != "" and str(rig.get("act")) != _forced:
				_apply_act()
			rig.call("step", d, float(inputs.get("speed", 0.0)), maxf(float(inputs.get("size", 1.0)), 0.01), bool(inputs.get("idle", true)), bool(inputs.get("alarm", false)))
			var lift: Node3D = _a.get("lift")
			if lift and is_instance_valid(lift) and rig.has_method("leap_height"):
				lift.position.y = float(rig.call("leap_height"))
		"creature":
			var cr: Node = _a.get("node")
			if cr and is_instance_valid(cr) and cr.has_method("animate"):
				cr.call("animate", d, float(inputs.get("speed", 0.0)), bool(inputs.get("idle", true)), bool(inputs.get("alarm", false)))
		"shader":
			_shader_step(d)
		"clips":
			if _ap == null or not is_instance_valid(_ap):
				return
			var want := str(inputs.get("clip", ""))
			if want != _clip and _ap.has_animation(want):
				_clip = want
				_ap.play(want)
				var ln := _ap.get_animation(want).length
				_ap.seek(fmod(t, ln) if ln > 0.0 else 0.0, true)
				return
			if _clip == "":
				return
			var a := _ap.get_animation(_clip)
			if a.loop_mode == Animation.LOOP_NONE and _ap.current_animation_position + d >= a.length:
				_ap.play(_clip)
				_ap.seek(0.0, true)   # (a one-off clip played again from its start)
				return
			_ap.advance(d)
		"clock":
			for e in _mats:
				if e[1].has("clock"):
					(e[0] as ShaderMaterial).set_shader_parameter("clock", t)


## The dragonfly's and the aeromanta's shaders driven as CosmosCreature drives them.
func _shader_step(d: float) -> void:
	var sp := str(_a.get("species", ""))
	for e in _mats:
		var m: ShaderMaterial = e[0]
		var u: Dictionary = e[1]
		if sp == "dragonfly":
			if u.has("flap"):   # (the wings)
				m.set_shader_parameter("phase", fmod(float(_param(m, "phase")) + d * float(inputs.get("beat", 13.0)) * TAU, TAU * 64.0))
				m.set_shader_parameter("flap", float(inputs.get("flap", 1.0)))
			if u.has("flex"):   # (the body: the abdomen flexing)
				var b := float(inputs.get("bend", 0.25))
				m.set_shader_parameter("flex", sin(t * 0.9) * b)
				m.set_shader_parameter("sway", sin(t * 0.7 + 1.0) * b * 0.8)
		elif sp == "aeromanta" and u.has("wave"):
			var w := float(inputs.get("wave", 0.75))
			m.set_shader_parameter("phase", fmod(float(_param(m, "phase")) + d * lerpf(1.0, 2.0, clampf(w, 0.0, 1.0)), TAU * 64.0))
			m.set_shader_parameter("wave", w)
			m.set_shader_parameter("bend", float(inputs.get("bend", 0.0)))


static func _param(m: ShaderMaterial, k: String) -> float:
	var v: Variant = m.get_shader_parameter(k)
	return float(v) if v != null else 0.0


## A rig's act held (the "act" input), or let go to its own choosing ("(any)").
func _apply_act() -> void:
	var rig: Object = _a.get("rig")
	var want := str(inputs.get("act", "(any)"))
	if rig == null or kind != "rig" or not "act" in rig:
		return
	if want == "(any)":
		if _forced != "":
			rig.set("act_t", 0.0)   # (chooses again)
		_forced = ""
		return
	_forced = want
	rig.set("act", want)
	rig.set("act_t", 1.0e9)
	if want == "pounce" and "pounce" in rig and float(rig.get("pounce")) < 0.0:
		rig.set("pounce", 0.0)
	if want == "dust" and "dust_t" in rig:
		rig.set("dust_t", 0.0)


func _time_text() -> String:
	if kind == "clips" and _ap and _clip != "" and _ap.has_animation(_clip):
		return "%.2f / %.2f s" % [_ap.current_animation_position, _ap.get_animation(_clip).length]
	return "%.2f s" % t


# --- The bar under the preview ------------------------------------------------------------

func build_bar() -> Control:
	_bar = HFlowContainer.new()   # (one row; the inputs wrap under it only when the preview is narrow)
	_bar.name = "AnimBar"
	_bar.add_theme_constant_override("h_separation", 4)
	_bar.add_theme_constant_override("v_separation", 4)
	_play = _icon("Play / pause", "play", "Space", "Plays the asset's motion in the preview, or pauses it (the time kept\nacross edits of the code: it comes back moving where it was).", toggle)
	_play.name = "Play"
	_bar.add_child(_play)
	_bar.add_child(_icon("Rewind", "back", "", "Back to the motion's start (a clip's first frame).", rewind))
	_speed = SpinBox.new()
	_speed.name = "Rate"
	_speed.min_value = 0.0
	_speed.max_value = 4.0
	_speed.step = 0.05
	_speed.value = speed
	_speed.suffix = "×"
	_speed.custom_minimum_size.x = 80
	EditorIcons.compact_field(_speed)
	_speed.tooltip_text = EditorIcons.tip("Rate", "", "How fast the motion plays: 1× as in the game, 0.25× a quarter.")
	_speed.value_changed.connect(func(v): speed = v)
	_bar.add_child(_speed)
	_time = UI.label("", 14, UI.TEXT_DIM)
	_time.name = "Time"
	_time.custom_minimum_size.x = 64
	_time.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bar.add_child(_time)
	_bar.visible = false
	return _bar


func _btn(title: String, icon: String, keys: String, help: String, cb: Callable, label := "") -> Button:
	var b := UI.button("", cb, 14)
	b.focus_mode = Control.FOCUS_NONE
	EditorIcons.dress(b, icon, EditorIcons.tip(title, keys, help), label)
	b.custom_minimum_size = Vector2(0, 28)
	return EditorIcons.compact(b, 5)


func _icon(title: String, icon: String, keys: String, help: String, cb: Callable) -> Button:
	return EditorIcons.small(UI.button("", cb, 14), icon, EditorIcons.tip(title, keys, help))


func _sync_bar() -> void:
	if _play == null:
		return
	EditorIcons.small(_play, "pause" if playing else "play", _play.tooltip_text)
	if _time:
		_time.text = _time_text()
	changed.emit()


func _fill_bar() -> void:
	if _bar == null:
		return
	_bar.visible = kind != ""
	for c in _inputs:
		if is_instance_valid(c):
			_bar.remove_child(c)
			c.queue_free()
	_inputs.clear()
	for d in defs:
		_inputs.append(_input_control(d))
	for a in actions:
		var m := str(a[0])
		_inputs.append(_btn(str(a[1]), "anim", "", "The animal's %s, now." % str(a[1]).to_lower(), func(): act(m), str(a[1])))
	for c in _inputs:
		_bar.add_child(c)
	_sync_bar()


func _input_control(d: Array) -> Control:
	var k := str(d[0])
	var row := HBoxContainer.new()
	row.name = "In_" + k
	row.add_theme_constant_override("separation", 2)
	var lb := UI.label(k.capitalize(), 14, UI.TEXT_DIM)
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(lb)
	var v: Variant = inputs.get(k, d[1])
	var tip := EditorIcons.tip(k.capitalize(), "", str(_a.get("tips", {}).get(k, "The motion's input \"%s\"." % k)))
	if d.size() >= 3 and d[2] is Array:
		var o := OptionButton.new()
		o.focus_mode = Control.FOCUS_NONE
		o.add_theme_font_size_override("font_size", 14)
		o.custom_minimum_size = Vector2(88, 28)
		o.fit_to_longest_item = false
		EditorIcons.compact(o, 5)
		for x in d[2]:
			o.add_item(str(x))
			o.set_item_metadata(o.item_count - 1, x)
			if x == v:
				o.select(o.item_count - 1)
		o.item_selected.connect(func(i): set_input(k, o.get_item_metadata(i)))
		o.tooltip_text = tip
		row.add_child(o)
	elif v is bool:
		var cb := CheckBox.new()
		cb.button_pressed = v
		cb.focus_mode = Control.FOCUS_NONE
		cb.tooltip_text = tip
		cb.toggled.connect(func(on): set_input(k, on))
		row.add_child(cb)
	else:
		var sb := SpinBox.new()
		sb.min_value = float(d[2]) if d.size() >= 4 else -100.0
		sb.max_value = float(d[3]) if d.size() >= 4 else 100.0
		sb.step = 0.01
		sb.value = float(v)
		sb.custom_minimum_size.x = 74
		EditorIcons.compact_field(sb)
		sb.tooltip_text = tip
		sb.value_changed.connect(func(x): set_input(k, x))
		row.add_child(sb)
	return row
