extends SkeletonModifier3D
## A character's equipment at work (EquipRig adds it, "Equip", the last of its skeleton's modifiers - after the
## automaton's ArmsLayer): its weapon - on the "gun" bone - put where it should be each frame:
##   in the right hand (as the "fire" clip holds a rifle: `grip`) while a blow is struck (STRIKES - the jab, cross,
##     hook...: a labrys swung, a spear thrust) or the fighting stance held;
##   slung across the back (`back`, chest space) when nothing holds it - walking, sitting, running unarmed-like -
##     unless it's a pistol (`slung` false: left at the hip, where the clips put a holstered gun);
##   as the clip has it otherwise (the gun clips - gun_idle, gun_walk, fire...: held as a rifle is).
## Each move eased (EASE a second). And the energy shield's field (`field`): its charge and a hit's flare
## (equip_field.gdshader's instance uniforms) from its wearer - the walker's shield / max_shield, a person's
## metas "es" / "es_max" (and "es_flash": the hit's time, ms). Loaded by path (no class name: live code).

const STRIKES := ["jab", "cross", "hook", "uppercut", "elbow", "knee", "front", "palm", "side", "round", "spin", "guard", "block"]
const EASE := 12.0

var owner_node: Node = null       # the wearer (its shield's charge)
var field: MeshInstance3D = null
var anim: AnimationPlayer = null
var arms: Node = null             # (the automaton's ArmsLayer, if any)
var weapon := ""                  # its Gear kind ("" none)
var melee := false
var slung := false                # (put on the back when not held)
var gun_clips := {}
var grip := Transform3D()         # (the gun bone in the right hand's space)
var back := Transform3D()         # (the gun bone in the chest's space, slung)
var muzzle := Vector3.ZERO        # (a gun's muzzle, the gun bone's space)
var hand_k := 0.0
var back_k := 0.0
var _field_t := 0.0


func _process_modification_with_delta(delta: float) -> void:
	_pose(delta)


func _process_modification() -> void:
	_pose(1.0 / 60.0)


## Where the weapon is wanted now: "hand", "back" or "clip".
func mode() -> String:
	if weapon == "":
		return "clip"
	var in_arms: bool = arms != null and is_instance_valid(arms) and float(arms.get("weight")) > 0.02
	var c: String = str(arms.call("clip")) if in_arms else (str(anim.assigned_animation) if anim and is_instance_valid(anim) else "")
	if c in STRIKES:
		return "hand"
	if slung and not in_arms and not gun_clips.has(c):
		return "back"
	return "clip"


func _pose(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if weapon != "":
		var m := mode()
		hand_k = move_toward(hand_k, 1.0 if m == "hand" else 0.0, delta * EASE)
		back_k = move_toward(back_k, 1.0 if m == "back" else 0.0, delta * EASE)
		var gb := sk.find_bone("gun")
		if hand_k <= 0.001 and back_k <= 0.001 and gb >= 0:
			var g0 := sk.get_bone_global_pose(gb)
			var s0 := g0.basis.get_scale()
			if s0.x > 1.02:   # (a gun clip made for a bigger gun of its own - the pirate's: this one at its own size)
				sk.set_bone_global_pose(gb, Transform3D(g0.basis.orthonormalized(), g0.origin))
		if hand_k > 0.001 or back_k > 0.001:
			var hb := sk.find_bone("hand.R")
			var cb := sk.find_bone("chest")
			if gb >= 0 and hb >= 0 and cb >= 0:
				var g := sk.get_bone_global_pose(gb)
				var sc := g.basis.get_scale()
				g = Transform3D(g.basis.orthonormalized(), g.origin)
				if hand_k > 0.001:
					var h := sk.get_bone_global_pose(hb)
					var held := Transform3D(h.basis.orthonormalized(), h.origin) * grip
					if weapon.ends_with("spear"):
						held.basis = _thrust(sk, h)
					g = g.interpolate_with(held, smoothstep(0.0, 1.0, hand_k))
				if back_k > 0.001:
					var c := sk.get_bone_global_pose(cb)
					g = g.interpolate_with(Transform3D(c.basis.orthonormalized(), c.origin) * back, smoothstep(0.0, 1.0, back_k))
				if melee or back_k > 0.5 or sc.x > 1.0:
					sc = Vector3.ONE   # (held or slung: full size - only a gun put away shrinks)
				if arms != null and is_instance_valid(arms) and bool(arms.get_meta("fp_hide", false)):
					sc = Vector3.ONE * 0.001   # (through your own eyes: the camera's copy is the one seen - FPGun)
				sk.set_bone_global_pose(gb, Transform3D(g.basis.scaled(sc), g.origin))
	if field != null and is_instance_valid(field):
		_field_t -= delta
		if _field_t <= 0.0:
			_field_t = 0.05
			_show_field()


## A spear in a blow points at what's struck: ahead, leaning a little with the forearm (`h` the hand) - a fist's own turn
## would carry it off sideways or behind.
static func _thrust(sk: Skeleton3D, h: Transform3D) -> Basis:
	var fb := sk.find_bone("fore.R")
	var y := Vector3(0, 0, 1)   # (the characters face their skeleton's +Z)
	if fb >= 0:
		y = (y + (h.origin - sk.get_bone_global_pose(fb).origin).normalized() * 0.35).normalized()
	var x := y.cross(Vector3.UP).normalized()
	return Basis(x, y, x.cross(y))


## The field's charge and flare, from its wearer.
func _show_field() -> void:
	var w := owner_node
	var ch := 1.0
	var flash_ms := -100000
	if w != null and is_instance_valid(w):
		if w.get("max_shield") != null and w.get("shield") != null:
			ch = float(w.get("shield")) / maxf(1.0, float(w.get("max_shield")))
		elif w.has_meta("es_max"):
			ch = charge_of(w) / maxf(1.0, float(w.get_meta("es_max")))
		flash_ms = int(w.get_meta("es_flash", -100000))
	var f := exp(-float(Time.get_ticks_msec() - flash_ms) / 180.0)
	field.set_instance_shader_parameter("charge", clampf(ch, 0.0, 1.0))
	field.set_instance_shader_parameter("flash", clampf(f, 0.0, 1.0))


## A person's shield charge now (its metas: "es" at its last hit "es_t" (ms), recharging "es_regen" a second
## from 3 s after it).
static func charge_of(w: Node) -> float:
	var cap := float(w.get_meta("es_max", 0.0))
	var since := float(Time.get_ticks_msec() - int(w.get_meta("es_t", -100000))) / 1000.0
	return minf(cap, float(w.get_meta("es", cap)) + maxf(0.0, since - 3.0) * float(w.get_meta("es_regen", 0.0)))


## A hit of `dmg` on a person `w` wearing armour (its metas: "armour_soak", the shield's): the shield first, then
## the armour's share off the rest. The damage left for its health.
static func absorb(w: Node, dmg: float) -> float:
	if dmg <= 0.0:
		return dmg
	if float(w.get_meta("es_max", 0.0)) > 0.0:
		var es := charge_of(w)
		var took := minf(es, dmg)
		w.set_meta("es", es - took)
		w.set_meta("es_t", Time.get_ticks_msec())
		w.set_meta("es_flash", Time.get_ticks_msec())
		dmg -= took
	return dmg * (1.0 - clampf(float(w.get_meta("armour_soak", 0.0)), 0.0, 0.9))
