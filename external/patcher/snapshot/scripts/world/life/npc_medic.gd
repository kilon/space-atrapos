extends RefCounted
## The fighters' own care (the user, 2026-12-17):
## - a personal shield on every armed fighter (pirates, guards, posses): it takes hits before health, flares blue when it
##   does, and charges back a few seconds after the last hit (EquipNode's "es" metas - the same as an armour's field);
## - field medkits (the item "field_medkit"): a fighter carries one or two and uses one when badly hurt - 100 health at
##   once, then 25 a second for 4 s; those not used are on the body as loot, the same for you (ToolbarUse);
## - medics (meta "medic"): their healing gun's green beam on one hurt ally at a time, 25 health a second, from up to
##   BEAM_REACH m - a medic shoots you only when nobody near needs mending. Several a band (every fourth of a camp).
## No class_name: loaded by path (live code). Called by CosmosNpc (hurt), npc_tactics (_think / act) and the director.

const SHIELD := 30.0          # a fighter's personal shield (on top of any its armour gives)
const SHIELD_REGEN := 10.0    # a second, from 3 s after the last hit (EquipNode.charge_of)
const MEDKIT_HEAL := 100.0    # health at once...
const MEDKIT_HOT := 25.0      # ...then this a second...
const MEDKIT_SECS := 4.0      # ...for this long
const MEDKIT_BELOW := 0.4     # (a fighter under this share of its health uses one)
const BEAM_RATE := 25.0       # health a second
const BEAM_REACH := 22.0      # m
const BEAM_HOLD := 12.0       # m: a medic closes in to about this far
const MEND_BELOW := 0.95      # (an ally under this share of its health is worth the beam)
const FIGHTERS := ["pirate", "raider", "guard", "posse"]
const BEAM_COL := Color(0.25, 1.0, 0.45)


## Its shield and medkits, the first time it's hurt or thinks (a fighter armed before this was: given them now).
static func ensure(n: Node) -> void:
	if not Items.ITEMS.has("field_medkit") and Items.BASE_ITEMS.has("field_medkit"):   # (a game running since before the item was: added live)
		Items.ITEMS["field_medkit"] = Items.BASE_ITEMS["field_medkit"]
	if n.has_meta("care") or str(n.get("weapon")) == "" or not str(n.get("role")) in FIGHTERS:
		return
	n.set_meta("care", true)
	if not n.has_meta("es_max"):
		n.set_meta("es_max", SHIELD)
		n.set_meta("es", SHIELD)
		n.set_meta("es_regen", SHIELD_REGEN)
	elif not n.has_meta("es_regen"):
		n.set_meta("es_regen", SHIELD_REGEN)
	if not n.has_meta("armour_soak"):
		n.set_meta("armour_soak", 0.0)
	if not n.has_meta("medkits"):
		n.set_meta("medkits", 1 + (hash(n.get_instance_id()) % 2))


## Health back over time: `rate` a second for `secs` (a Tween on the body - nothing kept per frame).
static func mend_over(n: Node, rate: float, secs: float) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree():
		return
	var last := [0.0]
	var tw := n.create_tween()
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(n) or n.get("dead") or n.get("downed"):
			return
		var mx: float = float(n.call("max_hp")) if n.has_method("max_hp") else float(n.get("max_hp"))
		n.set("hp", minf(mx, float(n.get("hp")) + rate * (t - last[0])))
		last[0] = t, 0.0, secs, secs)


## A fighter badly hurt with a medkit left: it uses one (true).
static func medkit_due(n: Node3D, hp: float, mx: float) -> bool:
	return int(n.get_meta("medkits", 0)) > 0 and hp < mx * MEDKIT_BELOW and hp > 0.0 and not n.get("dead")


static func use_medkit(n: Node3D, st: Dictionary) -> void:
	n.set_meta("medkits", int(n.get_meta("medkits", 0)) - 1)
	n.set("hp", minf(float(n.get("max_hp")), float(n.get("hp")) + MEDKIT_HEAL))
	mend_over(n, MEDKIT_HOT, MEDKIT_SECS)
	st["hp_prev"] = float(n.get("hp"))   # (healed, not hurt)
	st["busy_t"] = 0.6
	if n.has_method("_play"):
		n.call("_play", "heal" if n.get("_anim") != null and (n.get("_anim") as AnimationPlayer).has_animation("heal") else "gun_idle", true)
	_glow(n)


## The hurt ally a medic mends: the worst off of its side within BEAM_REACH * 1.5 (null: none).
static func patient(n: Node3D) -> Node3D:
	var c: Node = n.get("cosmos")
	if c == null:
		return null
	var side := _side(n)
	var best: Node3D = null
	var bf := MEND_BELOW
	var me := n.global_position
	for x in (c.get("npcs") as Array):
		if x == n or not is_instance_valid(x) or x.get("dead") or _side(x) != side or x.get("planet") != n.get("planet"):
			continue
		if (x as Node3D).global_position.distance_squared_to(me) > BEAM_REACH * BEAM_REACH * 2.25:
			continue
		var f := float(x.get("hp")) / maxf(float(x.get("max_hp")), 1.0)
		if f < bf:
			bf = f
			best = x
	return best


static func _side(x: Node) -> String:
	var r := str(x.get("role"))
	return "pirates" if r in ["pirate", "raider"] else r


## One frame of the beam: the ally mended BEAM_RATE a second, the green beam drawn from the medic's gun to its chest.
static func beam(n: Node3D, ally: Node3D, delta: float, up: Vector3) -> void:
	var mx := float(ally.get("max_hp"))
	ally.set("hp", minf(mx, float(ally.get("hp")) + BEAM_RATE * delta))
	var ast: Dictionary = ally.get_meta("tac") if ally.has_meta("tac") else {}
	if not ast.is_empty():
		ast["hp_prev"] = float(ally.get("hp"))   # (mended, not hurt)
	ally.set_meta("healed_t", Time.get_ticks_msec() / 1000.0)
	var a: Vector3 = n.global_position + up * 1.3 + (n.global_basis.z * 0.55)
	var b: Vector3 = ally.global_position + up * 1.1
	var bm := n.get_node_or_null("HealBeam") as MeshInstance3D
	if bm == null:
		bm = MeshInstance3D.new()
		bm.name = "HealBeam"
		var cm := CylinderMesh.new()
		cm.top_radius = 0.035
		cm.bottom_radius = 0.035
		cm.height = 1.0
		cm.radial_segments = 6
		cm.rings = 1
		bm.mesh = cm
		bm.material_override = _beam_mat()
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bm.top_level = true
		n.add_child(bm)
	var d := b - a
	var L := d.length()
	if L < 0.1:
		bm.visible = false
		return
	var y := d / L
	var x := y.cross(up).normalized() if absf(y.dot(up)) < 0.98 else y.cross(Vector3.RIGHT).normalized()
	var z := x.cross(y)
	var w := 1.0 + 0.25 * sin(Time.get_ticks_msec() * 0.02)
	bm.global_transform = Transform3D(Basis(x * w, y * L, z * w), (a + b) * 0.5)
	bm.visible = true
	_glow(ally)


static func beam_off(n: Node) -> void:
	var bm := n.get_node_or_null("HealBeam") as Node3D
	if bm and bm.visible:
		bm.visible = false


static func _beam_mat() -> Material:
	if Engine.has_meta("heal_beam_mat"):
		return Engine.get_meta("heal_beam_mat")
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(BEAM_COL, 0.85)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	Engine.set_meta("heal_beam_mat", m)
	return m


## The mended one's green glow (npc_tactics' HealFx: shown a moment, faded by its own timer).
static func _glow(x: Node) -> void:
	var T: GDScript = load("res://scripts/world/life/npc_tactics.gd")
	if T.has_method("heal_glow"):
		T.heal_glow(x)


## A hit its shield took: a blue flare over it (a sphere about its body, faded in a third of a second; `broke`: brighter).
static func shield_fx(n: Node3D, broke: bool) -> void:
	if n.find_child("EquipField", true, false) != null:
		return   # (its armour's own field shows it)
	var fx := n.get_node_or_null("ShieldFx") as MeshInstance3D
	if fx == null:
		fx = MeshInstance3D.new()
		fx.name = "ShieldFx"
		var sm := SphereMesh.new()
		sm.radius = 0.75
		sm.height = 2.1
		sm.radial_segments = 16
		sm.rings = 8
		fx.mesh = sm
		fx.material_override = _shield_mat()
		fx.position = Vector3(0, 1.0, 0)
		fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(fx)
	fx.visible = true
	var k0 := 1.6 if broke else 1.0
	fx.set_instance_shader_parameter("k", k0)
	var tw := fx.create_tween()
	tw.tween_method(func(k: float) -> void:
		if is_instance_valid(fx):
			fx.set_instance_shader_parameter("k", k), k0, 0.0, 0.35)
	tw.tween_callback(func() -> void:
		if is_instance_valid(fx):
			fx.visible = false)


static func _shield_mat() -> Material:
	if Engine.has_meta("npc_shield_mat"):
		return Engine.get_meta("npc_shield_mat")
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/world/npc_shield.gdshader")
	Engine.set_meta("npc_shield_mat", m)
	return m
