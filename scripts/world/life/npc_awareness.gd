extends RefCounted
## What an enemy knows of you (the user's, 2026-12-17): NEUTRAL, ALERT or ATTACK - no class_name: loaded by path.
##   NEUTRAL  its own business (a camp's pacing, a band's march).
##   ALERT    it heard something - your shot (HEAR_SHOT m), a bullet striking near it (HEAR_HIT m), your footsteps (STEPS:
##            running carries furthest, crouching hardly, prone not at all) - or lost sight of you, or a comrade near it is
##            fighting: it goes to where the sound came from and searches round it (SEARCH_R m, a new spot every few
##            seconds, looking about), for ALERT_HOLD s after the last thing it noticed, then back to NEUTRAL.
##   ATTACK   it sees you (npc_tactics' own sight: a clear line, your stance): the fight as before. Out of sight: ALERT,
##            at where you were last seen.
## Each change of state shown on the person for FLASH s - an overlay glow on its outline (material_overlay: yellow for
## alert, red for attack, a soft white back to neutral) pulsing slowly and fading out, then taken off: nothing drawn
## while it holds a state. One shared material a colour; the pulse is the shader's (TIME), the fade one instance
## parameter driven by a Tween (Godot's own) - no per-frame code of ours.
## Its state lives in npc_tactics' "tac" Dictionary ("aw", "aw_t", "aw_spot"); called from npc_tactics._think (paced).

const NEUTRAL := "neutral"
const ALERT := "alert"
const ATTACK := "attack"
const ALERT_HOLD := 120.0      # s alert after the last thing it noticed
const HEAR_SHOT := 150.0       # m: a gunshot is heard this far
const HEAR_HIT := 18.0         # m: a bullet striking this near (a far shot's crack and thud)
const HEARD_FRESH := 1.2       # s: a sound this recent is heard (thinking is paced)
const STEPS := {"run": 16.0, "walk": 8.0, "crouch": 2.5, "prone": 0.0}   # m: your footsteps heard this far
const RUN_SPEED := 4.5         # m/s: faster than this you're running
const STILL := 0.6             # m/s: slower than this you make no sound
const SHARE_R := 35.0          # m: a comrade fighting this near puts it on alert
const SEARCH_R := 9.0          # m round the spot it searches
const SEARCH_STEP := 5.0       # s at a spot before the next
const FLASH := 3.0             # s the overlay shows
const COLORS := {NEUTRAL: Color(0.85, 0.92, 1.0), ALERT: Color(1.0, 0.82, 0.1), ATTACK: Color(1.0, 0.12, 0.08)}
const SHADER := "res://shaders/world/aware_overlay.gdshader"

static var _mats := {}


## The state now (NEUTRAL when never set).
static func state(st: Dictionary) -> String:
	return str(st.get("aw", NEUTRAL))


## (npc_tactics._think, every THINK s) What it noticed since: sees `tgt` now (`seen`), heard you, or a comrade fighting -
## its state moved on and shown. `foe_you`: you're one of its foes (a town's guard you haven't crossed isn't wary of you).
static func think(n: Node3D, st: Dictionary, tgt: Node3D, seen: bool, gs: Dictionary, t: float, c: Node, foe_you: bool) -> void:
	var was := state(st)
	if tgt != null and seen:
		st["aw_t"] = t
		_to_state(n, st, ATTACK)
		return
	if tgt != null:   # (fighting what it can't see this moment - shot from cover, the tactics' memory: pressing, recall)
		if was == NEUTRAL:
			st["aw_spot"] = tgt.global_position
			st["aw_t"] = t
			_to_state(n, st, ALERT)
		return
	if was == ATTACK:   # (lost sight of you: wary, where you were last seen)
		st["aw_spot"] = gs.get("lk", n.global_position)
		st["aw_t"] = t
		st.erase("search_goal")
		_to_state(n, st, ALERT)
		return
	var heard := _heard(n, c, foe_you) if c != null else Vector3.INF
	if heard == Vector3.INF and t - float(gs.get("lk_t", -99.0)) < 2.0 and gs.has("lk") and (gs["lk"] as Vector3).distance_to(n.global_position) < SHARE_R:
		heard = gs["lk"]   # (a comrade near it is fighting: on its guard too)
	if heard != Vector3.INF:
		st["aw_spot"] = heard
		st["aw_t"] = t
		if was != ALERT:
			st.erase("search_goal")
		_to_state(n, st, ALERT)
		return
	if was == ALERT and t - float(st.get("aw_t", t)) > ALERT_HOLD:
		st.erase("aw_spot")
		st.erase("search_goal")
		_to_state(n, st, NEUTRAL)


## Where it heard you from (world), else Vector3.INF: your shot, a bullet striking near, your footsteps.
static func _heard(n: Node3D, c: Node, foe_you: bool) -> Vector3:
	if not foe_you:
		return Vector3.INF
	var me := n.global_position
	var ms := Time.get_ticks_msec()
	var w = c.get("walker")
	var pl = n.get("planet")
	if pl is Node3D and is_instance_valid(pl):
		var gf = c.get_meta("gunfire") if c.has_meta("gunfire") else null   # ([planet id, planet-local muzzle, msec]: CosmosBolt.fire)
		if gf is Array and int(gf[0]) == pl.get_instance_id() and ms - int(gf[2]) < HEARD_FRESH * 1000.0:
			var at: Vector3 = (pl as Node3D).to_global(gf[1])
			if at.distance_to(me) < HEAR_SHOT:
				return at
		var hit = c.get_meta("bolt_struck") if c.has_meta("bolt_struck") else null   # ([planet id, planet-local point, msec]: CosmosBolt._impact)
		if hit is Array and int(hit[0]) == pl.get_instance_id() and ms - int(hit[2]) < HEARD_FRESH * 1000.0:
			var hp: Vector3 = (pl as Node3D).to_global(hit[1])
			if hp.distance_to(me) < HEAR_HIT:
				return hp
	if w != null and is_instance_valid(w) and w.get("deck") == null and w.get("planet") == pl:
		var sp: float = (w.get("velocity") as Vector3).length()
		if sp > STILL:
			var stance := str(w.get_meta("stance", "stand"))
			var r: float = STEPS.get(stance, 0.0) if stance != "stand" else (STEPS["run"] if sp > RUN_SPEED else STEPS["walk"])
			if (w as Node3D).global_position.distance_to(me) < r:
				return (w as Node3D).global_position
	return Vector3.INF


static func _to_state(n: Node3D, st: Dictionary, to: String) -> void:
	if state(st) == to:
		return
	st["aw"] = to
	flash(n, to)


## Where it searches next (world), the tactics' "search" mode: round the spot it heard, a new place every SEARCH_STEP s.
static func search_goal(n: Node3D, st: Dictionary, up: Vector3, t: float) -> Vector3:
	var spot: Vector3 = st.get("aw_spot", n.global_position)
	if not st.has("search_goal") or t > float(st.get("search_next", 0.0)):
		var side := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized().rotated(up, randf() * TAU)
		st["search_goal"] = spot + side * (randf() * SEARCH_R if st.has("search_goal") else 0.0)   # (first to the spot itself)
		st["search_next"] = t + SEARCH_STEP * randf_range(0.8, 1.4)
	return st["search_goal"]


## The change of state shown: the overlay on every mesh of its body, pulsing, fading out over FLASH s, then taken off.
static func flash(n: Node3D, to: String) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree():
		return
	var mat := _mat(to)
	var meshes: Array = []
	for m in n.find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).visible:
			meshes.append(m)
	if meshes.is_empty():
		return
	if n.has_meta("aw_tween"):
		var old = n.get_meta("aw_tween")
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
	for m: MeshInstance3D in meshes:
		m.material_overlay = mat
		m.set_instance_shader_parameter("aw_k", 1.0)
	var tw := n.create_tween()
	tw.tween_method(func(k: float) -> void:
		for m in meshes:
			if is_instance_valid(m):
				(m as MeshInstance3D).set_instance_shader_parameter("aw_k", k), 1.0, 0.0, FLASH).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func() -> void:
		for m in meshes:
			if is_instance_valid(m) and (m as MeshInstance3D).material_overlay == mat:
				(m as MeshInstance3D).material_overlay = null)
	n.set_meta("aw_tween", tw)


static func _mat(to: String) -> ShaderMaterial:
	if not _mats.has(to):
		var m := ShaderMaterial.new()
		m.shader = load(SHADER)
		m.set_shader_parameter("tint", COLORS[to])
		_mats[to] = m
	return _mats[to]
