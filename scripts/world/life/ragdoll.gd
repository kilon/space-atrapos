extends Node
## Ragdolls: a character that dies (an NPC, you) falls as a body - Jolt rigid bodies and joints (Godot's physics), one
## capsule a major bone, cone-twist joints between them - and lies where it fell. No class_name: loaded by path.
##
## Why not Godot's PhysicalBoneSimulator3D: its bodies live in the World3D's space, in global terms - and here the ground is
## the planet's own (PlanetShape, no physics body) and the planets move through global space (the floating origin, the
## orbit: ~50 m/s). So the bodies go into the planet's private Jolt space (Collide - planet-local, never moving) instead:
## they fall on a small HeightMapShape3D of the true ground made under the corpse (layer 4), against the rocks, trunks and
## camp parts already there (layer 1), pulled toward the planet's centre (a constant force each - gravity is "down" only
## locally on a round world); the space is stepped only while some ragdoll is falling. Each frame the bodies' transforms
## pose the skeleton (bones between them follow their parents); once still, the bodies are freed and the pose kept.
##
## start(who, skel, planet, push) -> the Ragdoll node (a child of `who`, "Ragdoll"), or null where it can't fall (no
## skeleton, no planet ground). stop(who): the bodies freed, the animation given back (you, revived).
## Layers in the Collide space: 1 the world's (Collide's own bodies - push / floor_top ask only layer 1), 2 ragdolls'
## bones (they collide with 1 and 4, not one another), 4 the ground patches.

const COLLIDE := "res://scripts/world/collide/collide.gd"
const G := 11.0               # m/s^2 (the walker's GRAVITY)
const PATCH := 13             # the ground patch: PATCH x PATCH heights, 1 m apart (a 12 m square)
const SETTLE_SPEED := 0.18    # m/s: slower than this (and turning slower than SETTLE_SPIN) ...
const SETTLE_SPIN := 0.5
const SETTLE_T := 0.6         # s ... this long: still - the bodies freed
const MAX_T := 9.0            # s: freed by then whatever
const MIN_T := 1.0            # s: never still before this

## The bones that get a body: [the bone its capsule runs to ("" - `len` along its own axis), radius m, mass kg, the bone
## it hangs from, swing limit rad, twist limit rad, length when "" m]. Missing bones are skipped (a skin without them).
const PARTS := {
	"pelvis": ["spine", 0.13, 12.0, "", 0.0, 0.0, 0.0],
	"spine": ["chest", 0.12, 9.0, "pelvis", 0.35, 0.25, 0.0],
	"chest": ["head", 0.15, 13.0, "spine", 0.35, 0.3, 0.0],
	"head": ["", 0.11, 5.0, "chest", 0.6, 0.6, 0.24],
	"upper.L": ["fore.L", 0.055, 3.0, "chest", 1.3, 0.6, 0.0],
	"upper.R": ["fore.R", 0.055, 3.0, "chest", 1.3, 0.6, 0.0],
	"fore.L": ["hand.L", 0.05, 2.0, "upper.L", 1.2, 0.3, 0.0],
	"fore.R": ["hand.R", 0.05, 2.0, "upper.R", 1.2, 0.3, 0.0],
	"thigh.L": ["shin.L", 0.08, 8.0, "pelvis", 1.0, 0.3, 0.0],
	"thigh.R": ["shin.R", 0.08, 8.0, "pelvis", 1.0, 0.3, 0.0],
	"shin.L": ["foot.L", 0.06, 4.0, "thigh.L", 1.2, 0.2, 0.0],
	"shin.R": ["foot.R", 0.06, 4.0, "thigh.R", 1.2, 0.2, 0.0],
}


## A ragdoll for `who` (its model's `skel`) on planet `pl`, set moving at `push` (m/s, global terms) on top of how it moved.
static func start(who: Node, skel: Skeleton3D, pl: Node3D, push := Vector3.ZERO) -> Node:
	if who == null or skel == null or pl == null or not is_instance_valid(pl) or pl.get("shape") == null:
		return null
	stop(who)
	var col: Node = load(COLLIDE).of(pl)
	if col == null:
		return null
	var r: Node = load("res://scripts/world/life/ragdoll.gd").new()
	r.name = "Ragdoll"
	who.add_child(r)
	if not r.call("_build", skel, pl, col, push):
		r.free()
		return null
	return r


## `who` (an NPC, the walker) killed by a blow of `dmg` from `from` (global; null: none): it falls as a ragdoll, knocked
## away from the blow - where it can (on a planet's open ground: not aboard, in a dungeon or a cave, in the water).
static func fall(who: Node3D, pl: Node3D, from: Variant, dmg: float) -> Node:
	if who == null or pl == null or not is_instance_valid(pl):
		return null
	if who.get("deck") != null or who.get("dungeon") != null or who.get("in_cave") == true or who.get("ride") != null \
			or who.get("swimming") == true or who.get("diving") == true:
		return null
	var skel := who.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		return null
	var up := (who.global_position - pl.global_position).normalized()
	var away := Vector3.ZERO
	var src: Variant = (from as Node3D).global_position if from is Node3D and is_instance_valid(from) else from
	if src is Vector3:
		away = who.global_position - (src as Vector3)
		away -= up * away.dot(up)
		away = away.normalized() if away.length() > 0.01 else Vector3.ZERO
	var k := clampf(dmg / 15.0, 0.3, 3.0)
	return start(who, skel, pl, away * (1.2 + k * 1.3) + up * (0.6 + k * 0.4))


## The ragdoll of `who` let go (its bodies freed, its animation and modifiers back): it stands up again as the game says.
static func stop(who: Node) -> void:
	var r := who.get_node_or_null("Ragdoll") if who else null
	if r:
		r.call("_give_back")
		who.remove_child(r)
		r.queue_free()


## Whether `who` lies as a ragdoll (falling or still).
static func lying(who: Node) -> bool:
	return who != null and who.get_node_or_null("Ragdoll") != null


func _build(skel: Skeleton3D, pl: Node3D, col: Node, push: Vector3) -> bool:
	var sp: RID = col.call("_space")
	var pinv := pl.global_transform.affine_inverse()
	var ts := skel.global_transform
	var parts := {}   # bone -> {i, body, off, shape}
	var made := []    # (RIDs to free)
	var vel: Vector3 = pl.global_basis.inverse() * push
	var up := Vector3.ZERO
	for bn: String in PARTS:
		var i := skel.find_bone(bn)
		if i < 0:
			continue
		var p: Array = PARTS[bn]
		var bw := pinv * ts * skel.get_bone_global_pose(i)   # (planet-local)
		bw.basis = bw.basis.orthonormalized()
		var a := bw.origin
		var b := a + bw.basis.y * float(p[6])
		if str(p[0]) != "":
			var j := skel.find_bone(str(p[0]))
			if j < 0:
				continue
			b = (pinv * ts * skel.get_bone_global_pose(j)).origin
		var ln := a.distance_to(b)
		if ln < 0.02:
			continue
		var y := (b - a) / ln
		var x := bw.basis.x - y * bw.basis.x.dot(y)
		if x.length() < 0.01:
			x = y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT)
		x = x.normalized()
		var body_xf := Transform3D(Basis(x, y, x.cross(y)).orthonormalized(), (a + b) * 0.5)
		var cap := CapsuleShape3D.new()
		cap.radius = float(p[1])
		cap.height = maxf(ln, cap.radius * 2.0 + 0.01)
		var rb := PhysicsServer3D.body_create()
		PhysicsServer3D.body_set_mode(rb, PhysicsServer3D.BODY_MODE_RIGID)
		PhysicsServer3D.body_add_shape(rb, cap.get_rid())
		PhysicsServer3D.body_set_collision_layer(rb, 2)
		PhysicsServer3D.body_set_collision_mask(rb, 1 | 4)
		PhysicsServer3D.body_set_param(rb, PhysicsServer3D.BODY_PARAM_MASS, float(p[2]))
		PhysicsServer3D.body_set_param(rb, PhysicsServer3D.BODY_PARAM_GRAVITY_SCALE, 0.0)
		PhysicsServer3D.body_set_param(rb, PhysicsServer3D.BODY_PARAM_FRICTION, 0.9)
		PhysicsServer3D.body_set_param(rb, PhysicsServer3D.BODY_PARAM_BOUNCE, 0.05)
		PhysicsServer3D.body_set_param(rb, PhysicsServer3D.BODY_PARAM_LINEAR_DAMP, 0.1)
		PhysicsServer3D.body_set_param(rb, PhysicsServer3D.BODY_PARAM_ANGULAR_DAMP, 1.5)
		PhysicsServer3D.body_set_enable_continuous_collision_detection(rb, true)
		PhysicsServer3D.body_set_state(rb, PhysicsServer3D.BODY_STATE_TRANSFORM, body_xf)
		PhysicsServer3D.body_set_space(rb, sp)
		made.append(rb)
		parts[bn] = {"i": i, "body": rb, "off": body_xf.affine_inverse() * bw, "shape": cap, "xf": body_xf, "m": float(p[2])}
		if bn == "pelvis":
			up = a.normalized()
	if not parts.has("pelvis") or parts.size() < 6:
		for rid in made:
			PhysicsServer3D.free_rid(rid)
		return false
	var gun := _gun_body(skel, pinv * ts, sp)   # (the weapon: out of the hands, a body of its own - falls and lies apart)
	if not gun.is_empty():
		made.append(gun["body"])
		parts["gun"] = gun
	# down toward the planet's centre (here), and the push
	for bn: String in parts:
		var e: Dictionary = parts[bn]
		PhysicsServer3D.body_set_constant_force(e["body"], -up * G * float(e["m"]))
		PhysicsServer3D.body_set_state(e["body"], PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, vel)
	# the joints: at each part's own bone head, its twist axis (X) along the part
	var joints := []
	for bn: String in parts:
		if not PARTS.has(bn):
			continue   # (the gun: loose)
		var par := str(PARTS[bn][3])
		if par == "" or not parts.has(par):
			continue
		var e: Dictionary = parts[bn]
		var pe: Dictionary = parts[par]
		var bw: Transform3D = (e["xf"] as Transform3D) * (e["off"] as Transform3D)
		var ax: Vector3 = (e["xf"] as Transform3D).basis.y
		var jy := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
		var jxf := Transform3D(Basis(ax, jy, ax.cross(jy)).orthonormalized(), bw.origin)
		var j := PhysicsServer3D.joint_create()
		PhysicsServer3D.joint_make_cone_twist(j, pe["body"], (pe["xf"] as Transform3D).affine_inverse() * jxf, e["body"], (e["xf"] as Transform3D).affine_inverse() * jxf)
		PhysicsServer3D.cone_twist_joint_set_param(j, PhysicsServer3D.CONE_TWIST_JOINT_SWING_SPAN, float(PARTS[bn][4]))
		PhysicsServer3D.cone_twist_joint_set_param(j, PhysicsServer3D.CONE_TWIST_JOINT_TWIST_SPAN, float(PARTS[bn][5]))
		PhysicsServer3D.joint_disable_collisions_between_bodies(j, true)
		joints.append(j)
	# the ground under it: a patch of the planet's true ground (the sea's face where it's under water)
	var ground := _ground_patch(pl, (parts["pelvis"]["xf"] as Transform3D).origin, sp)
	set_meta("rd", {"parts": parts, "joints": joints, "ground": ground, "skel": skel, "pl": pl, "col": col, "t": 0.0, "still": 0.0})
	_hold_animation(skel, true)
	col.set_meta("ragdolls", int(col.get_meta("ragdolls", 0)) + 1)
	PhysicsServer3D.space_set_active(sp, true)
	return true


## The weapon's body: the skeleton's "gun" bone (the gear's weapon is skinned to it - EquipRig; the clips and EquipNode
## put it in the hands, slung or holstered) as a box along its barrel - from the bone to its muzzle (EquipNode.muzzle) -
## loose (no joint): it drops out of the hands and lies where it falls, the bone posed after it. {} without a gun bone.
const GUN_MASS := 3.5
static func _gun_body(skel: Skeleton3D, to_pl: Transform3D, sp: RID) -> Dictionary:
	var gi := skel.find_bone("gun")
	if gi < 0:
		return {}
	var muzzle := Vector3.ZERO
	for ch in skel.get_children():
		if ch is SkeletonModifier3D and ch.get("muzzle") is Vector3 and str(ch.get("weapon")) != "":
			muzzle = ch.get("muzzle")
	var gw := to_pl * skel.get_bone_global_pose(gi)
	var sc := gw.basis.get_scale()
	gw.basis = gw.basis.orthonormalized()
	muzzle *= sc
	if muzzle.length() < 0.15:
		muzzle = Vector3(0, 0.7, 0)   # (no gear gun: the model's own, along its bone)
	var ln := muzzle.length() * 1.3   # (the stock behind the grip as well)
	var a := muzzle.normalized()
	var x := a.cross(Vector3.FORWARD if absf(a.z) < 0.9 else Vector3.RIGHT).normalized()
	var local := Transform3D(Basis(x, a, x.cross(a)).orthonormalized(), a * (ln * 0.38))
	var body_xf := gw * local
	var box := BoxShape3D.new()
	box.size = Vector3(0.07, ln, 0.16)
	var rb := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(rb, PhysicsServer3D.BODY_MODE_RIGID)
	PhysicsServer3D.body_add_shape(rb, box.get_rid())
	PhysicsServer3D.body_set_collision_layer(rb, 2)
	PhysicsServer3D.body_set_collision_mask(rb, 1 | 4)
	PhysicsServer3D.body_set_param(rb, PhysicsServer3D.BODY_PARAM_MASS, GUN_MASS)
	PhysicsServer3D.body_set_param(rb, PhysicsServer3D.BODY_PARAM_GRAVITY_SCALE, 0.0)
	PhysicsServer3D.body_set_param(rb, PhysicsServer3D.BODY_PARAM_FRICTION, 0.8)
	PhysicsServer3D.body_set_param(rb, PhysicsServer3D.BODY_PARAM_BOUNCE, 0.15)
	PhysicsServer3D.body_set_param(rb, PhysicsServer3D.BODY_PARAM_ANGULAR_DAMP, 0.8)
	PhysicsServer3D.body_set_enable_continuous_collision_detection(rb, true)
	PhysicsServer3D.body_set_state(rb, PhysicsServer3D.BODY_STATE_TRANSFORM, body_xf)
	PhysicsServer3D.body_set_space(rb, sp)
	return {"i": gi, "body": rb, "off": body_xf.affine_inverse() * gw, "shape": box, "xf": body_xf, "m": GUN_MASS}


## A static HeightMapShape3D of the ground round `c` (planet-local), in its tangent frame, on layer 4.
static func _ground_patch(pl: Node3D, c: Vector3, sp: RID) -> Array:
	var shape = pl.get("shape")
	var rad := float(pl.get("radius"))
	var up := c.normalized()
	var e1 := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var e2 := e1.cross(up).normalized()
	var base := up * (rad + maxf(shape.height(up), 0.0))
	var h := PackedFloat32Array()
	h.resize(PATCH * PATCH)
	var half := (PATCH - 1) * 0.5
	for zi in PATCH:
		for xi in PATCH:
			var p := base + e1 * (xi - half) + e2 * (zi - half)
			var d := p.normalized()
			h[zi * PATCH + xi] = (d * (rad + maxf(shape.height(d), 0.0)) - base).dot(up)
	var hm := HeightMapShape3D.new()
	hm.map_width = PATCH
	hm.map_depth = PATCH
	hm.map_data = h
	var gb := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(gb, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_add_shape(gb, hm.get_rid())
	PhysicsServer3D.body_set_collision_layer(gb, 4)
	PhysicsServer3D.body_set_collision_mask(gb, 0)
	PhysicsServer3D.body_set_param(gb, PhysicsServer3D.BODY_PARAM_FRICTION, 0.9)
	PhysicsServer3D.body_set_state(gb, PhysicsServer3D.BODY_STATE_TRANSFORM, Transform3D(Basis(e1, up, e2), base))
	PhysicsServer3D.body_set_space(gb, sp)
	return [gb, hm]


## The animation and the skeleton's modifiers (the gun arms' IK...) off while it lies - back after.
func _hold_animation(skel: Skeleton3D, hold: bool) -> void:
	var who := get_parent()
	var ap: AnimationPlayer = null
	var n: Node = skel
	while n != null and ap == null and n != who.get_parent():
		for ch in n.get_children():
			if ch is AnimationMixer:
				ap = ch as AnimationPlayer
				break
		n = n.get_parent()
	if hold:
		var off := []
		if ap and ap.active:
			ap.active = false
			off.append(ap)
		for ch in skel.get_children():
			if ch is SkeletonModifier3D and (ch as SkeletonModifier3D).active:
				(ch as SkeletonModifier3D).active = false
				off.append(ch)
		set_meta("held", off)
	else:
		for o in get_meta("held", []):
			if is_instance_valid(o):
				o.set("active", true)
		remove_meta("held")


func _process(delta: float) -> void:
	if not has_meta("rd"):
		return
	var rd: Dictionary = get_meta("rd")
	var skel: Skeleton3D = rd["skel"]
	var pl: Node3D = rd["pl"]
	if not is_instance_valid(skel) or not is_instance_valid(pl):
		_free_bodies()
		return
	if (rd["parts"] as Dictionary).is_empty():
		return   # (still: the pose kept)
	rd["t"] = float(rd["t"]) + delta
	var fast := false
	var known := {}   # bone -> skeleton-space Transform3D (the bodies')
	var sinv := skel.global_transform.affine_inverse()
	var pxf := pl.global_transform
	for bn: String in rd["parts"]:
		var e: Dictionary = rd["parts"][bn]
		var bxf: Transform3D = PhysicsServer3D.body_get_state(e["body"], PhysicsServer3D.BODY_STATE_TRANSFORM)
		if bn == "gun":   # (thrown off the ground patch - a hard blow: it lies on the true ground there, never falls through)
			var gd := bxf.origin.normalized()
			var gr := float(pl.get("radius")) + maxf(pl.get("shape").height(gd), 0.0) + 0.04
			if bxf.origin.length() < gr - 0.05:
				bxf.origin = gd * gr
				PhysicsServer3D.body_set_state(e["body"], PhysicsServer3D.BODY_STATE_TRANSFORM, bxf)
				PhysicsServer3D.body_set_state(e["body"], PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, Vector3.ZERO)
				PhysicsServer3D.body_set_state(e["body"], PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3.ZERO)
				PhysicsServer3D.body_set_constant_force(e["body"], Vector3.ZERO)
		e["xf"] = bxf
		var lv: Vector3 = PhysicsServer3D.body_get_state(e["body"], PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY)
		var av: Vector3 = PhysicsServer3D.body_get_state(e["body"], PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY)
		if lv.length() > SETTLE_SPEED or av.length() > SETTLE_SPIN:
			fast = true
		var g := sinv * pxf * bxf * (e["off"] as Transform3D)
		g.basis = g.basis.orthonormalized()
		known[int(e["i"])] = g
	_pose(skel, known)
	rd["still"] = 0.0 if fast else float(rd["still"]) + delta
	if float(rd["t"]) > MAX_T or (float(rd["t"]) > MIN_T and float(rd["still"]) > SETTLE_T):
		_free_bodies()


## The skeleton posed: the bodies' bones where they are, every other bone after its parent (its own local pose kept).
static func _pose(skel: Skeleton3D, known: Dictionary) -> void:
	var glob := {}
	for i in skel.get_bone_count():
		var par := skel.get_bone_parent(i)
		var pg: Transform3D = glob[par] if par >= 0 and glob.has(par) else (skel.get_bone_global_pose(par) if par >= 0 else Transform3D())
		if known.has(i):
			var g: Transform3D = known[i]
			var loc := pg.affine_inverse() * g
			skel.set_bone_pose_position(i, loc.origin)
			skel.set_bone_pose_rotation(i, loc.basis.get_rotation_quaternion())
			glob[i] = g
		else:
			glob[i] = pg * skel.get_bone_pose(i)


## Still (or gone): the bodies, joints and ground freed - the pose stays; the space stops stepping when none falls.
func _free_bodies() -> void:
	if not has_meta("rd"):
		return
	var rd: Dictionary = get_meta("rd")
	if (rd["parts"] as Dictionary).is_empty() and rd["ground"] == null:
		return
	for j in rd["joints"]:
		PhysicsServer3D.free_rid(j)
	for bn in rd["parts"]:
		PhysicsServer3D.free_rid(rd["parts"][bn]["body"])
	if rd["ground"] is Array:
		PhysicsServer3D.free_rid(rd["ground"][0])
	rd["joints"] = []
	rd["parts"] = {}
	rd["ground"] = null
	var col: Node = rd["col"]
	if is_instance_valid(col):
		var n := maxi(0, int(col.get_meta("ragdolls", 1)) - 1)
		col.set_meta("ragdolls", n)
		var sp: Variant = col.get("space")
		if n == 0 and sp is RID and (sp as RID).is_valid():
			PhysicsServer3D.space_set_active(sp, false)


func _give_back() -> void:
	_free_bodies()
	if has_meta("rd"):
		var skel: Skeleton3D = get_meta("rd")["skel"]
		if is_instance_valid(skel):
			skel.reset_bone_poses()
			_hold_animation(skel, false)


func _exit_tree() -> void:
	_free_bodies()


## Whether it's still falling (its bodies alive).
func falling() -> bool:
	return has_meta("rd") and not (get_meta("rd")["parts"] as Dictionary).is_empty()
