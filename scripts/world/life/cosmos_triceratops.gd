extends RefCounted
## The triceratops (CosmosFauna "triceratops", kind "model": "triceratops") - the forest worlds' calm giant: the look's
## model (scripts/world/looks/triceratops_look.gd - 8 m long, real size, a metre a unit) as ONE skinned mesh shared by
## them all (made on a worker; DinoKit: every cage point bound to its bones, the scales laid out in the rest shape), on a
## 22-bone skeleton each animal poses with its own Rig:
##  - hips (the root) > spine > chest > neck > head > jaw; four tail bones; each leg its upper, lower and foot (the toes
##    and their nails ride the foot). The frill, the horns and the eyes are the head's; the lower jaw hinges under it.
##  - Rig.step() moves it: a lateral-sequence walk (each hind foot, then the fore on its side), a trot when it hurries
##    (diagonal pairs); the feet planted (each leg reaches its foot by IK - no sliding), the body riding over its stance
##    legs, swaying, the head nodding, the tail swinging behind the stride. Standing: it browses (the head down to the
##    low plants, the jaw working), looks round, shakes its head, scrapes the ground with a forefoot, shifts its weight;
##    the tail swishes. Upset: the head down, the horns levelled. Hurt: it bellows (call_out). Its blow (attack): the
##    head dipped, then the horns thrown up.
## Model space: metres, y up from the ground, forward -Z, its right +X - the look's own.
## The same calls as the fox's and the mammoth's kits (CosmosCreature drives them alike): start / is_ready / mesh /
## skin / skeleton / material / rig / ray_hit. No class_name (loaded by path - live code).

const KIT := preload("res://scripts/world/life/dino_kit.gd")
const LOOK := "res://scripts/world/looks/triceratops_look.gd"
const Z0 := 4.0   # (the look's: s = z + Z0, metres back from the horn tips)

## The bones: [name, parent, rest place]. The legs stand as the look sculpts them - in mid-stride.
const BONES := [
	["hips", -1, Vector3(0, 2.55, 1.05)],
	["spine", 0, Vector3(0, 2.45, 0.15)],
	["chest", 1, Vector3(0, 2.45, -0.80)],
	["neck", 2, Vector3(0, 2.55, -1.55)],
	["head", 3, Vector3(0, 2.62, -2.02)],
	["jaw", 4, Vector3(0, 2.26, -2.12)],
	["tail1", 0, Vector3(0, 2.30, 1.85)],
	["tail2", 6, Vector3(0, 1.90, 2.45)],
	["tail3", 7, Vector3(0, 1.35, 3.00)],
	["tail4", 8, Vector3(0, 0.97, 3.50)],
	["fl_up", 2, Vector3(-0.62, 2.60, -0.88)],
	["fl_low", 10, Vector3(-0.75, 1.25, -0.58)],
	["fl_foot", 11, Vector3(-0.74, 0.50, -0.61)],
	["fr_up", 2, Vector3(0.62, 2.60, -0.98)],
	["fr_low", 13, Vector3(0.75, 1.25, -1.58)],
	["fr_foot", 14, Vector3(0.74, 0.50, -1.75)],
	["hl_up", 0, Vector3(-0.64, 2.75, 1.14)],
	["hl_low", 16, Vector3(-0.78, 1.50, 1.08)],
	["hl_foot", 17, Vector3(-0.76, 0.60, 1.59)],
	["hr_up", 0, Vector3(0.64, 2.75, 0.95)],
	["hr_low", 19, Vector3(0.78, 1.50, 0.58)],
	["hr_foot", 20, Vector3(0.76, 0.60, 0.55)],
]
enum { HIPS, SPINE, CHEST, NECK, HEAD, JAW, TAIL1, TAIL2, TAIL3, TAIL4,
	FL_UP, FL_LOW, FL_FOOT, FR_UP, FR_LOW, FR_FOOT, HL_UP, HL_LOW, HL_FOOT, HR_UP, HR_LOW, HR_FOOT }
## The body's bones along it: [bone, from s] - each to the next one's `from`.
const SPANS := [[HEAD, 0.0], [NECK, 1.95], [CHEST, 2.45], [SPINE, 3.20], [HIPS, 4.15], [TAIL1, 5.85], [TAIL2, 6.45],
	[TAIL3, 7.00], [TAIL4, 7.50]]
const LEGS := {"part:leg_fl": [FL_UP, CHEST], "part:leg_fr": [FR_UP, CHEST], "part:leg_hl": [HL_UP, HIPS], "part:leg_hr": [HR_UP, HIPS],
	"part:leg_bl": [HL_UP, HIPS], "part:leg_br": [HR_UP, HIPS]}
## Its bulk for the camera and shots (model metres): the body, the head and frill - [centre, radii].
const BULK := [[Vector3(0, 2.3, 0.3), Vector3(1.25, 1.35, 2.3)], [Vector3(0, 2.95, -2.5), Vector3(1.4, 1.25, 1.4)]]
const REACH := 3.3        # (m: how near a blow or a shot finds it - its horns reach 4 m ahead of its middle)
const CAM_REACH := 5.0    # (m: the camera looks for its bulk this near)
const LEG_R := 0.42       # (m: a leg's thickness - you walk round them)
const LEVEL := 1          # (the mesh's subdivision: 8 triangles a cage quad)
## Its moves for the editors (Morpheas's buttons, the Animation editor's clips): [the rig's method, its name, seconds].
const MOVES := [["call_out", "Bellow", 2.6], ["attack", "Gore", 0.8]]

static var _mesh: ArrayMesh
static var _skin: Skin
static var _task := -1
static var _res := {}
static var _seen := 0      # (the look file's time the mesh was made from)
static var _check := 0     # (ticks: when the look file is next looked at)
static var _due := 0       # (ticks: a changed look built again then - after the game reloaded its script)
## What the last build made (the tests read it).
static var made := {}


static func start() -> void:
	if _mesh != null or _task >= 0:
		return
	_seen = FileAccess.get_modified_time(LOOK)
	_res = {}
	# (the look's script loaded here, on the main thread: a worker loading one while the main thread waits for it
	# never comes back)
	_task = WorkerThreadPool.add_task(_work.bind(_res, load(LOOK)), false, "triceratops mesh")


static func _work(res: Dictionary, look: Script) -> void:
	res.merge(KIT.build(look, BONES, bones_of, LEVEL))


static func is_ready() -> bool:
	return _mesh != null or (_task >= 0 and WorkerThreadPool.is_task_completed(_task))


static func mesh() -> ArrayMesh:
	if _mesh == null:
		start()
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_mesh = _res["mesh"]
		_mesh.custom_aabb = AABB(Vector3(-2.3, -0.6, -5.2), Vector3(4.6, 6.2, 10.6))   # (the head raised, the tail swung)
		made = {"tris": _res["tris"], "verts": _res["verts"], "objects": _res["objects"], "build_ms": _res["ms"], "surfaces": _mesh.get_surface_count()}
		_res = {}
	return _mesh


## (Live code) The mesh as the look makes it now, for an animal already standing: null while a changed look is being
## made again (the look file's time looked at once a second; built a moment after it changes - the game reloads the
## script first).
static func current() -> ArrayMesh:
	var now := Time.get_ticks_msec()
	if _mesh != null and now >= _check:
		_check = now + 1000
		if FileAccess.get_modified_time(LOOK) != _seen and _due == 0:
			_due = now + 1500
	if _due != 0 and now >= _due:
		_due = 0
		_mesh = null
		start()
	if _mesh == null and _task >= 0 and not WorkerThreadPool.is_task_completed(_task):
		return null
	return mesh()


static func skin() -> Skin:
	if _skin == null:
		_skin = KIT.skin(BONES)
	return _skin


static func skeleton() -> Skeleton3D:
	return KIT.skeleton(BONES)


## (c1 / c2: the species' colours - unused: its skin is the look's own materials, creature.trike_*.)
static func material(_c1 := Color.WHITE, _c2 := Color.WHITE, _vals := {}) -> ShaderMaterial:
	return KIT.material()


static func rig(sk: Skeleton3D, seed: int) -> Rig:
	return Rig.new(sk, seed)


static func ray_hit(o: Vector3, dir: Vector3, limit: float, size: float) -> float:
	return KIT.ray_hit(BULK, o, dir, limit, size)


## A cage point's bones: [bone, weight, ...]. The body along its spine; the head's parts the head's (the lower jaw its
## own); a leg down its three bones, its top inside the body the body's too; toes and nails the foot's.
static func bones_of(layer: String, obj: String, p: Vector3) -> Array:
	if layer == "part:head":
		return [JAW if obj.begins_with("jaw") else HEAD, 1.0]
	if LEGS.has(layer):
		var up: int = LEGS[layer][0]
		if obj.contains("_toe") or obj.contains("_nail"):
			return [up + 2, 1.0]
		var top: float = (BONES[up][2] as Vector3).y
		var mid: float = (BONES[up + 1][2] as Vector3).y
		var low: float = (BONES[up + 2][2] as Vector3).y
		var w := KIT.chain(-p.y, [[up, -99.0], [up + 1, -mid], [up + 2, -low + 0.08]], 0.3)
		var inside := smoothstep(top - 0.05, top + 0.45, p.y) * 0.7
		return KIT.mix(w, [LEGS[layer][1], 1.0], inside) if inside > 0.0 else w
	return KIT.chain(p.z + Z0, SPANS)


class Rig:
	const KIT := preload("res://scripts/world/life/dino_kit.gd")
	const POSE_DT := 1.0 / 60.0
	const ACTS := ["stand", "browse", "look", "shake", "paw", "rest"]
	var sk: Skeleton3D
	var giant := true              # (CosmosCreature: a towering beast - the camera, the walker and shots mind its bulk)
	var leg_r := 0.42
	var phase := 0.0
	var t := 0.0
	var gait := Vector3(1, 0, 0)   # (walk, trot)
	var moving := 0.0
	var stride := 1.8
	var rng := RandomNumberGenerator.new()
	var act := "stand"
	var act_t := 0.0
	var look := 0.0
	var look_to := 0.0
	var graze := 0.0
	var graze_t := 0.0
	var rest_w := 0.0
	var rest_side := 1.0
	var paw := 0.0
	var shake := 0.0
	var trumpet := -1.0            # (its bellow's time, -1 when not calling)
	var gore := -1.0               # (its blow's time, -1 when not striking)
	var alarm_w := 0.0
	var tail_t := 0.0
	var tail_flick := 0.0
	var lift_h := 0.0
	var lift_f := 0.0
	var feet := {}                 # (each foot's ankle now, model space)
	var _owed := 0.0

	func _init(s: Skeleton3D, seed: int) -> void:
		sk = s
		rng.seed = seed
		act_t = rng.randf_range(1.0, 4.0)
		phase = rng.randf()
		graze_t = rng.randf() * 5.0

	func leap_speed() -> float:
		return -1.0

	func leap_height() -> float:
		return 0.0

	## Its bellow when hurt: the head thrown up, the jaw wide.
	func call_out() -> void:
		trumpet = 0.0

	## Its blow: the head dipped, the horns thrown up.
	func attack() -> void:
		gore = 0.0

	## One frame: `v` its speed (m/s), `size` metres a unit, `idle` standing about, `alarm` upset (fleeing, charging).
	func step(delta: float, v: float, size: float, idle: bool, alarm: bool) -> void:
		_owed += delta
		if _owed < POSE_DT and not feet.is_empty():
			return
		delta = minf(_owed, 0.2)
		_owed = 0.0
		t += delta
		var vm := v / maxf(size, 0.05)
		var k := 1.0 - exp(-delta * 3.0)
		var trot := smoothstep(3.0, 4.6, vm)
		gait = gait.lerp(Vector3(1.0 - trot, trot, 0.0), k)
		moving = lerpf(moving, clampf(vm / 0.5, 0.0, 1.0), 1.0 - exp(-delta * 2.5))
		stride = lerpf(stride, clampf(1.3 + vm * 0.33, 1.4, 3.3), k)
		phase = fmod(phase + delta * vm / stride, 1.0)
		if idle and vm < 0.15:
			act_t -= delta
			if act_t <= 0.0:
				var r := rng.randf()
				act = "browse" if r < 0.42 else ("look" if r < 0.6 else ("shake" if r < 0.7 else ("paw" if r < 0.8 else ("rest" if r < 0.92 else "stand"))))
				act_t = rng.randf_range(7.0, 13.0) if act == "browse" else (rng.randf_range(1.6, 2.4) if act == "shake" else rng.randf_range(3.5, 7.0))
				look_to = rng.randf_range(-0.8, 0.8)
				rest_side = -1.0 if rng.randf() < 0.5 else 1.0
		elif not idle:
			act = "walk"
		if act == "look" and rng.randf() < delta * 0.5:
			look_to = rng.randf_range(-0.8, 0.8)
		alarm_w = lerpf(alarm_w, 1.0 if alarm else 0.0, k)
		graze = lerpf(graze, (1.0 if act == "browse" else 0.0) * (1.0 - alarm_w), 1.0 - exp(-delta * 1.3))
		graze_t += delta
		look = lerpf(look, look_to if act == "look" else 0.0, 1.0 - exp(-delta * 1.5))
		rest_w = lerpf(rest_w, 1.0 if act == "rest" else 0.0, 1.0 - exp(-delta * 1.8))
		paw = lerpf(paw, 1.0 if act == "paw" else 0.0, 1.0 - exp(-delta * 3.0))
		shake = lerpf(shake, 1.0 if act == "shake" else 0.0, 1.0 - exp(-delta * 5.0))
		if trumpet >= 0.0:
			trumpet += delta
			if trumpet > 2.6:
				trumpet = -1.0
		if gore >= 0.0:
			gore += delta
			if gore > 0.8:
				gore = -1.0
		tail_t -= delta
		if tail_t <= 0.0:
			tail_t = rng.randf_range(2.0, 6.0)
			tail_flick = rng.randf_range(-1.0, 1.0)
		tail_flick = lerpf(tail_flick, 0.0, 1.0 - exp(-delta * 2.5))
		_pose(delta)

	func _q(x: float, y := 0.0, z := 0.0) -> Quaternion:
		return Quaternion.from_euler(Vector3(x, y, z))

	## A leg's foot at its cycle point `p`: [ankle offset (lift, z), the foot's pitch, in stance].
	func _foot(p: float, front: bool) -> Array:
		var duty := lerpf(0.66, 0.46, gait.y)
		var half := stride * duty * 0.5 * moving
		if p < duty:
			return [Vector2(0.0, lerpf(-half, half, p / duty)), 0.0, true]
		var q := (p - duty) / (1.0 - duty)
		var lift := sin(PI * q) * lerpf(0.2, 0.36, gait.y) * moving
		var z := lerpf(half, -half, q * q * (3.0 - 2.0 * q))
		var pitch: float
		if front:   # (the wrist folding: the sole turned to the rear, flat again to land)
			pitch = -sin(PI * minf(q * 1.5, 1.0)) * 0.75 * moving
		else:
			pitch = (-sin(PI * minf(q * 1.8, 1.0)) * 0.5 + smoothstep(0.6, 0.9, q) * (1.0 - smoothstep(0.9, 1.0, q)) * 0.15) * moving
		return [Vector2(lift, z), pitch, false]

	func _pose(delta: float) -> void:
		var B: Array = BONES
		var cyc := phase * TAU
		var lat := lerpf(0.25, 0.5, gait.y)   # (each fore foot this far behind its hind in the cycle: a walk; a half - a trot's pairs)
		var still := 1.0 - moving
		# [upper bone, its place in the cycle, a fore leg, where it stands at rest (z past its shoulder / hip)]
		var legs := [[FL_UP, 1.0 - lat, true, 0.10 * still - 0.05], [FR_UP, 0.5 - lat, true, -0.16 * still - 0.05],
			[HL_UP, 0.0, false, 0.20 * still + 0.05], [HR_UP, 0.5, false, -0.12 * still + 0.05]]
		var fl := {}
		var hmin := -0.05   # (never quite straight-legged: a little crouch)
		var fmin := -0.05
		for l: Array in legs:
			var up: int = l[0]
			var f: Array = _foot(fmod(phase + float(l[1]) + 1.0, 1.0), l[2])
			if up == (HL_UP if rest_side < 0.0 else HR_UP):   # (a hind leg rested: drawn back onto its toes)
				f[0] = (f[0] as Vector2) + Vector2(0.10, 0.30) * rest_w
				f[1] = float(f[1]) - 0.5 * rest_w
			if up == FR_UP and paw > 0.01:   # (scraping the ground: reached forward off it, set down, dragged back)
				var c := fmod(t * 0.9, 1.0)
				var fwd := smoothstep(0.0, 0.3, c) * (1.0 - smoothstep(0.4, 0.95, c))
				f[0] = (f[0] as Vector2) + Vector2(sin(PI * clampf(c / 0.38, 0.0, 1.0)) * 0.3, -0.55 * fwd + 0.1) * paw
				f[1] = float(f[1]) - sin(PI * clampf(c / 0.38, 0.0, 1.0)) * 0.5 * paw
			fl[up] = f
			var off: Vector2 = f[0]
			if f[2] or off.x < 0.04:
				var r := KIT.reach(B, up, off.y, off.x, (B[up][2] as Vector3).z + float(l[3]))
				if l[2]:
					fmin = minf(fmin, r)
				else:
					hmin = minf(hmin, r)
		# The body: riding over its stance legs, swaying; its front down to browse.
		var tr := 0.0
		if trumpet >= 0.0:
			tr = smoothstep(0.0, 0.35, trumpet) * (1.0 - smoothstep(1.8, 2.6, trumpet))
		var dip := 0.0    # (its blow: down, then up hard)
		var toss := 0.0
		if gore >= 0.0:
			dip = smoothstep(0.0, 0.16, gore) * (1.0 - smoothstep(0.18, 0.3, gore))
			toss = smoothstep(0.2, 0.32, gore) * (1.0 - smoothstep(0.42, 0.8, gore))
		var kk := 1.0 - exp(-delta * 10.0)
		lift_h = minf(lerpf(lift_h, hmin - rest_w * 0.03, kk), hmin)
		var front_to := fmin - graze * 0.22 - alarm_w * 0.08 - dip * 0.15
		lift_f = minf(lerpf(lift_f, front_to, kk), fmin)
		var breathe := sin(t * 1.0) * 0.006
		var roll := sin(cyc + 0.4) * 0.035 * moving + rest_w * rest_side * 0.03
		var shift := sin(cyc + 0.4) * 0.05 * moving + rest_w * rest_side * -0.05
		var yaw := sin(cyc) * 0.035 * moving
		var span := 2.0   # (hips to shoulders)
		var pitch := asin(clampf((lift_f - lift_h) / span, -0.5, 0.5))
		var ppos: Vector3 = (B[HIPS][2] as Vector3) + Vector3(shift, lift_h + breathe * 0.5, 0)
		var prot := _q(pitch, yaw, roll)
		sk.set_bone_pose_position(HIPS, ppos)
		sk.set_bone_pose_rotation(HIPS, prot)
		var srot := _q(breathe, -yaw * 0.7, -roll * 0.25)
		var crot := _q(-pitch * 0.1, -yaw * 0.7, -roll * 0.25)
		sk.set_bone_pose_rotation(SPINE, srot)
		sk.set_bone_pose_rotation(CHEST, crot)
		var pg := Transform3D(Basis(prot), ppos)
		var cg := KIT.under(KIT.under(pg, B, SPINE, srot), B, CHEST, crot)
		for l: Array in legs:
			var up: int = l[0]
			var f: Array = fl[up]
			var off: Vector2 = f[0]
			var rest: Vector3 = B[up + 2][2]
			var side := signf(rest.x)
			var target := Vector3(rest.x, rest.y + off.x, (B[up][2] as Vector3).z + float(l[3]) + off.y)
			feet[up] = KIT.ik(sk, B, up, cg if l[2] else pg, target, Vector3(side * 0.2, 0, 1) if l[2] else Vector3(side * 0.1, 0, -1), _q(f[1]))
		# Neck and head: nodding with the fore feet; down to browse; lowered, the horns levelled, when upset; up to bellow.
		var nod := sin(cyc * 2.0 - 0.8) * 0.03 * moving
		var low := alarm_w * (1.0 - tr)
		var neck_x := nod - graze * 0.40 - low * 0.16 + tr * 0.26 - pitch * 0.7 - dip * 0.3 + toss * 0.34
		var head_x := -graze * 0.28 - low * 0.14 + tr * 0.18 - dip * 0.2 + toss * 0.3 + sin(graze_t * 2.1) * 0.03 * graze
		var sh := sin(t * 13.0) * 0.1 * shake
		sk.set_bone_pose_rotation(NECK, _q(neck_x, look * 0.32 + sin(cyc) * 0.03 * moving + sh * 0.5 + sin(graze_t * 0.5) * 0.12 * graze, -roll * 0.4 + sh))
		sk.set_bone_pose_rotation(HEAD, _q(head_x, look * 0.24 + sh * 0.6, sh * 0.8))
		# The jaw: working while it browses, wide to bellow, parted when it runs.
		var gc := fmod(graze_t / 4.0, 1.0)
		var chew := graze * smoothstep(0.3, 0.4, gc)
		sk.set_bone_pose_rotation(JAW, _q(-(maxf(sin(t * 6.5), 0.0) * 0.1 * chew + tr * 0.42 + gait.y * moving * 0.05 + toss * 0.15)))
		# The tail: swinging behind the stride, swishing when it stands; carried higher when upset or running.
		for i in 4:
			var sw := sin(t * 1.2 - i * 0.7) * 0.09 * (1.0 - moving * 0.6) + sin(cyc - 0.6 - i * 0.6) * 0.07 * moving + tail_flick * 0.12 * (i + 1) * 0.5
			var up_x := -(alarm_w * 0.1 + gait.y * 0.05) - (pitch * 0.5 if i == 0 else 0.0) + sin(cyc * 2.0 - i * 0.8) * 0.02 * moving
			sk.set_bone_pose_rotation(TAIL1 + i, _q(up_x, sw, 0.0))
