class_name CosmosMammoth
extends RefCounted
## The mushroom mammoth (CosmosFauna "mykelephas", kind "model": "mammoth") - a
## towering, calm grazer with a fungus growing from its back; its own model and
## motion, not the generic heavy kit: one shared skinned mesh (one surface, one
## draw call, a lower LOD for far off) - its model, art/models/fauna/mammoth.glb
## (ECurve solids skinned to BONES - on 2026-12-01 made it; edited in
## Morpheas's modelling), read on a worker - over a 31-bone rig each mammoth
## builds for itself (Rig):
##  - a massive body (a high domed shoulder, the back sloping to the rump, a
##    heavy hanging belly), thick pillar legs on broad round feet with toenails,
##    a big head with a domed skull, small deep-set eyes in wrinkled lids, large
##    fan ears, a long trunk (six bones) ending in a finger, curved tusks out,
##    down and up, a short tail with a tuft of coarse hair;
##  - the fungus: a stout stalk rising from the spine with a ring on it, a
##    broad domed cap with a wavy rolled rim, gills under it, warts over it (c2),
##    and small mushrooms sprouting from the shoulders and back;
##  - the skin (mammoth.gdshader): thick, cracked into plates, folded at the
##    joints and ringed along the trunk (bumped in the shader from the rest
##    position - CUSTOM0), mottled, sparse coarse hair, mud and dust low on the
##    legs, a little light through the ears; the cap moist, warted, gilled.
##    COLOR: r - 0..0.2 fungus (amount), 0.4 a toenail, 0.6 a tusk, 0.8 an eye;
##    g - a fold's strength on skin, the fungus's part (0 stalk, 0.5 gills, 1 the
##    cap), along a tusk, an eye's depth; b - thin / pink (ears, the trunk's tip,
##    the lip); a - hair.
## Rig.step() moves it: the walk a lateral-sequence four-beat gait (each hind
## foot, then the fore on its side), an amble when it hurries (no moment off the
## ground), the feet planted (each leg reaches its foot by IK; the body rises
## over the stance legs and sinks between them, swaying from side to side), the
## head nodding, the ears fanning slowly, the trunk swinging with the stride and
## the cap jiggling on its stalk; standing, it grazes (the trunk feeling over
## the ground, curling a mouthful up to its mouth, the jaw chewing), fans its
## ears, rests a hind leg, throws dust over its back, looks round, swishes its
## tail; hurt, it trumpets. Unit space (y up from the ground, forward -z);
## CosmosCreature scales it by the species' size.

const SHADER := preload("res://shaders/world/mammoth.gdshader")

## The bones: [name, parent, rest position (unit space, global)].
const BONES := [
	["pelvis", -1, Vector3(0, 1.2, 0.5)],
	["chest", 0, Vector3(0, 1.25, -0.35)],
	["neck", 1, Vector3(0, 1.36, -0.66)],
	["head", 2, Vector3(0, 1.46, -0.92)],
	["jaw", 3, Vector3(0, 1.22, -1.0)],
	["ear_l", 3, Vector3(-0.22, 1.5, -0.86)],
	["ear_l2", 5, Vector3(-0.33, 1.42, -0.64)],
	["ear_r", 3, Vector3(0.22, 1.5, -0.86)],
	["ear_r2", 7, Vector3(0.33, 1.42, -0.64)],
	["trunk0", 3, Vector3(0, 1.3, -1.19)],
	["trunk1", 9, Vector3(0, 1.1, -1.27)],
	["trunk2", 10, Vector3(0, 0.9, -1.3)],
	["trunk3", 11, Vector3(0, 0.7, -1.31)],
	["trunk4", 12, Vector3(0, 0.51, -1.3)],
	["trunk5", 13, Vector3(0, 0.34, -1.28)],
	["tail0", 0, Vector3(0, 1.2, 1.02)],
	["tail1", 15, Vector3(0, 0.95, 1.08)],
	["cap", 0, Vector3(0, 1.42, 0.08)],
	["cap_top", 17, Vector3(0, 1.84, 0.08)],
	["fl_up", 1, Vector3(-0.29, 1.18, -0.45)],
	["fl_low", 19, Vector3(-0.3, 0.7, -0.4)],
	["fl_foot", 20, Vector3(-0.3, 0.19, -0.46)],
	["fr_up", 1, Vector3(0.29, 1.18, -0.45)],
	["fr_low", 22, Vector3(0.3, 0.7, -0.4)],
	["fr_foot", 23, Vector3(0.3, 0.19, -0.46)],
	["hl_up", 0, Vector3(-0.28, 1.12, 0.6)],
	["hl_low", 25, Vector3(-0.29, 0.62, 0.52)],
	["hl_foot", 26, Vector3(-0.29, 0.19, 0.64)],
	["hr_up", 0, Vector3(0.28, 1.12, 0.6)],
	["hr_low", 28, Vector3(0.29, 0.62, 0.52)],
	["hr_foot", 29, Vector3(0.29, 0.19, 0.64)],
]
enum { PELVIS, CHEST, NECK, HEAD, JAW, EAR_L, EAR_L2, EAR_R, EAR_R2,
	TRUNK0, TRUNK1, TRUNK2, TRUNK3, TRUNK4, TRUNK5, TAIL0, TAIL1, CAP, CAP_TOP,
	FL_UP, FL_LOW, FL_FOOT, FR_UP, FR_LOW, FR_FOOT, HL_UP, HL_LOW, HL_FOOT, HR_UP, HR_LOW, HR_FOOT }
## Where the ankles stand (unit space height) - the soles flat on the ground under them.
const ANKLE_Y := 0.19
## Its bulk for the camera and shots (unit space): the body, the head - [centre, radii].
const BULK := [[Vector3(0, 1.12, 0.1), Vector3(0.5, 0.48, 0.98)], [Vector3(0, 1.45, -0.98), Vector3(0.3, 0.32, 0.32)]]

const MODEL := "res://art/models/fauna/mammoth.glb"
const FMT := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT

static var _mesh: ArrayMesh
static var _skin: Skin
## What the last mesh made has (the tests read it): {tris, verts, lods, lod_tris}.
static var made := {}


## Its model read on a worker now (FaunaModels: art/models/fauna/mammoth.glb - edited in Morpheas's modelling).
static func start() -> void:
	if _mesh == null:
		FaunaModels.start(MODEL, "lods")


static func is_ready() -> bool:
	return _mesh != null or FaunaModels.is_ready(MODEL, "lods")


## The shared mesh (waits for its model if it's still being read), with a simpler one for far off (LodKit: the
## seams and the weights kept - made on the worker with it).
static func mesh() -> ArrayMesh:
	if _mesh == null:
		var got: Array = FaunaModels.arrays(MODEL, "lods")
		var arr: Array = got[0]
		var lods: Dictionary = got[1]
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], lods, FMT)
		m.set_meta("arrays", arr)
		m.custom_aabb = AABB(Vector3(-1.6, -0.3, -2.4), Vector3(3.2, 2.9, 3.9))   # (the trunk raised, the ears spread)
		var tris := (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		made = {"tris": tris, "verts": (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), "lods": lods.size(), "lod_tris": LodKit.coarsest(lods, tris)}
		_mesh = m
	return _mesh


## (A save in Morpheas) Its model read again for the next mammoth made.
static func forget() -> void:
	_mesh = null
	FaunaModels.forget(MODEL)


## The skin binding the mesh to a rig (shared).
static func skin() -> Skin:
	if _skin == null:
		_skin = Skin.new()
		for i in BONES.size():
			_skin.add_bind(i, Transform3D(Basis(), -(BONES[i][2] as Vector3)))
	return _skin


static func material(c1: Color, c2: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("c1", c1)
	m.set_shader_parameter("c2", c2)
	m.set_shader_parameter("noise_tex", Cosmos.noise_ready())
	return m


## A mammoth's skeleton (its bones at rest).
static func skeleton() -> Skeleton3D:
	var sk := Skeleton3D.new()
	for i in BONES.size():
		var b: Array = BONES[i]
		sk.add_bone(b[0])
		var p: int = b[1]
		var at: Vector3 = b[2]
		if p >= 0:
			sk.set_bone_parent(i, p)
			at -= BONES[p][2] as Vector3
		sk.set_bone_rest(i, Transform3D(Basis(), at))
	sk.reset_bone_poses()
	return sk


static func rig(sk: Skeleton3D, seed: int) -> Rig:
	return Rig.new(sk, seed)


## A point `at` (local to the creature, metres) against its bulk: how far along
## the ray o + dir * s (s up to `limit`) it enters the body or the head, or INF.
## `size`: metres a unit.
static func ray_hit(o: Vector3, dir: Vector3, limit: float, size: float) -> float:
	var best := INF
	for e: Array in BULK:
		var c: Vector3 = (e[0] as Vector3) * size
		var r: Vector3 = (e[1] as Vector3) * size
		var lo := (o - c) / r
		var ld := dir / r
		var a := ld.dot(ld)
		var bq := lo.dot(ld)
		var cq := lo.dot(lo) - 1.0
		var disc := bq * bq - a * cq
		if disc < 0.0:
			continue
		var s := (-bq - sqrt(disc)) / a
		if cq < 0.0:
			s = 0.0   # (starting inside)
		if s >= 0.0 and s < limit:
			best = minf(best, s)
	return best


## One mammoth's rig and its motion.
class Rig:
	var sk: Skeleton3D
	var phase := 0.0
	var t := 0.0
	var gait := Vector3(1, 0, 0)   # (walk, amble)
	var moving := 0.0
	var stride := 0.6
	var rng := RandomNumberGenerator.new()
	var act := "stand"             # (standing about: stand, graze, look, fan, rest, dust)
	var act_t := 0.0
	var look := 0.0
	var look_to := 0.0
	var graze := 0.0
	var graze_t := 0.0
	var fan := 0.1
	var ear_ph := 0.0
	var rest_w := 0.0
	var rest_side := 1.0
	var dust := 0.0
	var dust_t := 0.0
	var trumpet := -1.0            # (its call's time, -1 when not calling)
	var alarm_w := 0.0
	var tail_t := 0.0
	var tail_flick := 0.0
	var cap_a := Vector2.ZERO
	var cap_v := Vector2.ZERO
	var jig := 0.0
	var jig_v := 0.0
	var lift_h := 0.0
	var lift_f := 0.0
	var last_lift := 0.0
	var feet := {}                 # (each foot's ankle now, unit space - the tests read them)
	var _owed := 0.0               # (time not yet posed: a giant's slow motion posed at most 60 times a second)
	const POSE_DT := 1.0 / 60.0

	func _init(s: Skeleton3D, seed: int) -> void:
		sk = s
		rng.seed = seed
		act_t = rng.randf_range(1.0, 4.0)
		phase = rng.randf()
		graze_t = rng.randf() * 5.0
		ear_ph = rng.randf() * TAU

	## (it never leaps)
	func leap_speed() -> float:
		return -1.0

	func leap_height() -> float:
		return 0.0

	## Its call when hurt: the trunk up, the ears spread, the head raised.
	func call_out() -> void:
		trumpet = 0.0

	## One frame: `v` its speed (m/s), `size` its scale (m a unit), `idle` standing about, `alarm` upset (fleeing, charging).
	func step(delta: float, v: float, size: float, idle: bool, alarm: bool) -> void:
		_owed += delta
		if _owed < POSE_DT and not feet.is_empty():
			return
		delta = minf(_owed, 0.2)
		_owed = 0.0
		t += delta
		var vu := v / maxf(size, 0.05)
		var k := 1.0 - exp(-delta * 3.0)
		var amb := smoothstep(0.4, 0.55, vu)
		gait = gait.lerp(Vector3(1.0 - amb, amb, 0.0), k)
		moving = lerpf(moving, clampf(vu / 0.08, 0.0, 1.0), 1.0 - exp(-delta * 2.0))
		stride = lerpf(stride, clampf(0.4 + vu * 1.0, 0.45, 1.2), k)
		phase = fmod(phase + delta * vu / stride, 1.0)
		# Standing about: its acts.
		if idle and vu < 0.04:
			act_t -= delta
			if act_t <= 0.0:
				var r := rng.randf()
				act = "graze" if r < 0.45 else ("look" if r < 0.58 else ("fan" if r < 0.73 else ("rest" if r < 0.86 else ("dust" if r < 0.95 else "stand"))))
				act_t = rng.randf_range(7.0, 14.0) if act == "graze" else rng.randf_range(3.5, 7.0)
				look_to = rng.randf_range(-0.7, 0.7)
				rest_side = -1.0 if rng.randf() < 0.5 else 1.0
				if act == "dust":
					dust_t = 0.0
					act_t = 3.2
		elif not idle:
			act = "walk"
		if act == "look" and rng.randf() < delta * 0.5:
			look_to = rng.randf_range(-0.7, 0.7)
		alarm_w = lerpf(alarm_w, 1.0 if alarm else 0.0, k)
		var slow_walk := (1.0 - smoothstep(0.1, 0.2, vu)) * smoothstep(0.02, 0.06, vu)   # (ambling along, feeling the ground)
		graze = lerpf(graze, (1.0 if act == "graze" else slow_walk * 0.6) * (1.0 - alarm_w), 1.0 - exp(-delta * 1.5))
		graze_t += delta
		look = lerpf(look, look_to if act == "look" else 0.0, 1.0 - exp(-delta * 1.5))
		rest_w = lerpf(rest_w, 1.0 if act == "rest" else 0.0, 1.0 - exp(-delta * 1.8))
		dust_t += delta
		dust = lerpf(dust, 1.0 if act == "dust" and dust_t < 2.4 else 0.0, 1.0 - exp(-delta * (2.0 if act == "dust" and dust_t < 2.4 else 6.0)))
		if trumpet >= 0.0:
			trumpet += delta
			if trumpet > 3.0:
				trumpet = -1.0
		# The ears: fanning slowly (more when it's fanning itself), spread when upset.
		var fan_to := 1.0 if act == "fan" else (0.35 if idle else 0.2)
		fan = lerpf(fan, fan_to, 1.0 - exp(-delta * 1.0))
		ear_ph += delta * TAU * (0.55 if act == "fan" else 0.3)
		# The tail: swishing, now and then a flick.
		tail_t -= delta
		if tail_t <= 0.0:
			tail_t = rng.randf_range(2.0, 6.0)
			tail_flick = rng.randf_range(-1.0, 1.0)
		tail_flick = lerpf(tail_flick, 0.0, 1.0 - exp(-delta * 2.5))
		_pose(delta)

	func _q(x: float, y := 0.0, z := 0.0) -> Quaternion:
		return Quaternion.from_euler(Vector3(x, y, z))

	func _rot(b: int, x: float, y := 0.0, z := 0.0) -> void:
		sk.set_bone_pose_rotation(b, _q(x, y, z))

	## A leg's foot at its cycle point `p`: [ankle offset (y lift, z), the foot's pitch, in stance].
	func _foot(p: float, front: bool) -> Array:
		var duty := lerpf(0.68, 0.52, gait.y)
		var half := stride * duty * 0.5 * moving
		if p < duty:
			return [Vector2(0.0, lerpf(-half, half, p / duty)), 0.0, true]
		var q := (p - duty) / (1.0 - duty)
		var lift := sin(PI * q) * lerpf(0.09, 0.13, gait.y) * moving
		var z := lerpf(half, -half, q * q * (3.0 - 2.0 * q))
		var pitch: float
		if front:   # (the wrist folding back: the sole turned to the rear, then flat again to land)
			pitch = -sin(PI * minf(q * 1.5, 1.0)) * 0.9 * moving
		else:
			pitch = (-sin(PI * minf(q * 1.8, 1.0)) * 0.45 + smoothstep(0.6, 0.9, q) * (1.0 - smoothstep(0.9, 1.0, q)) * 0.15) * moving
		return [Vector2(lift, z), pitch, false]

	## Two-bone IK: the leg from bone `up` reaching its ankle to `target` (skeleton
	## space), the knee or elbow bent toward `pole`, the foot turned to `pitch`.
	func _ik(up: int, parent_g: Transform3D, target: Vector3, pole: Vector3, pitch: float) -> void:
		var a_rest: Vector3 = BONES[up][2]
		var b_rest: Vector3 = BONES[up + 1][2]
		var c_rest: Vector3 = BONES[up + 2][2]
		var par_rest: Vector3 = BONES[BONES[up][1]][2]
		var a := parent_g * (a_rest - par_rest)
		var l1 := (b_rest - a_rest).length()
		var l2 := (c_rest - b_rest).length()
		var to := target - a
		var d := clampf(to.length(), absf(l1 - l2) + 0.001, (l1 + l2) * 0.9995)
		var u := to.normalized()
		var w := (pole - u * pole.dot(u)).normalized()
		var ca := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
		var b := a + (u * ca + w * sqrt(1.0 - ca * ca)) * l1
		var c := a + u * d
		var r1 := Quaternion((b_rest - a_rest).normalized(), (b - a).normalized())
		var r2 := Quaternion((c_rest - b_rest).normalized(), (c - b).normalized())
		var pq := parent_g.basis.get_rotation_quaternion()
		sk.set_bone_pose_rotation(up, pq.inverse() * r1)
		sk.set_bone_pose_rotation(up + 1, r1.inverse() * r2)
		sk.set_bone_pose_rotation(up + 2, r2.inverse() * _q(pitch))
		feet[up] = c

	## How high a hip can stand over a foot `dz` before or behind it (unit space; 0 at rest).
	func _reach(up: int, dz: float, lift: float) -> float:
		var a: Vector3 = BONES[up][2]
		var l := (((BONES[up + 1][2] as Vector3) - a).length() + ((BONES[up + 2][2] as Vector3) - (BONES[up + 1][2] as Vector3)).length()) * 0.985
		var rest_h := a.y - ANKLE_Y
		var dzr := dz + ((BONES[up + 2][2] as Vector3).z - a.z)
		return sqrt(maxf(l * l - dzr * dzr, 0.0)) - rest_h + lift

	func _pose(delta: float) -> void:
		var cyc := phase * TAU
		var lat := lerpf(0.25, 0.2, gait.y)   # (each fore foot this far behind its hind in the cycle)
		var offs := [[FL_UP, 1.0 - lat, true], [FR_UP, 0.5 - lat, true], [HL_UP, 0.0, false], [HR_UP, 0.5, false]]
		var fl := {}
		var hmin := 0.05
		var fmin := 0.05
		for l in offs:
			var up: int = l[0]
			var f: Array = _foot(fmod(phase + float(l[1]) + 1.0, 1.0), l[2])
			if up == (HL_UP if rest_side < 0.0 else HR_UP):   # (a hind leg rested: the foot drawn back onto its toe)
				f[0] = (f[0] as Vector2) + Vector2(0.05, 0.12) * rest_w
				f[1] = float(f[1]) - 0.45 * rest_w
			fl[up] = f
			var off: Vector2 = f[0]
			if f[2] or off.x < 0.02:
				var r := _reach(up, off.y, off.x)
				if l[2]:
					fmin = minf(fmin, r)
				else:
					hmin = minf(hmin, r)
		# The body: riding over its stance legs (rising and sinking), swaying side to side.
		var bob_h := minf(hmin, 0.0)
		var bob_f := minf(fmin, 0.0)
		var kk := 1.0 - exp(-delta * 10.0)
		# (eased - but never higher than its stance legs reach: down at once)
		lift_h = minf(lerpf(lift_h, bob_h - rest_w * 0.02 - graze * 0.015, kk), bob_h)
		lift_f = minf(lerpf(lift_f, bob_f - graze * 0.04, kk), bob_f)
		var breathe := sin(t * 1.1) * 0.004
		var roll := sin(cyc + 0.4) * 0.03 * moving + rest_w * rest_side * 0.025
		var shift := sin(cyc + 0.4) * 0.025 * moving + rest_w * rest_side * -0.02
		var yaw := sin(cyc) * 0.025 * moving
		var span := 0.95   # (pelvis to the shoulders)
		var pitch := asin(clampf((lift_f - lift_h) / span, -0.5, 0.5))
		var ppos: Vector3 = (BONES[PELVIS][2] as Vector3) + Vector3(shift, lift_h + breathe * 0.5, 0)
		var prot := _q(pitch, yaw, roll)
		sk.set_bone_pose_position(PELVIS, ppos)
		sk.set_bone_pose_rotation(PELVIS, prot)
		var crot := _q(breathe - pitch * 0.1, -yaw * 1.4, -roll * 0.5)
		sk.set_bone_pose_rotation(CHEST, crot)
		var pg := Transform3D(Basis(prot), ppos)
		var cg := pg * Transform3D(Basis(crot), (BONES[CHEST][2] as Vector3) - (BONES[PELVIS][2] as Vector3))
		# The legs: each foot planted, the knee or elbow bent its way.
		for l in offs:
			var up: int = l[0]
			var f: Array = fl[up]
			var off: Vector2 = f[0]
			var rest: Vector3 = BONES[up + 2][2]
			var target := Vector3(rest.x, ANKLE_Y + off.x, rest.z + off.y)
			_ik(up, cg if l[2] else pg, target, Vector3(0, 0, 1) if l[2] else Vector3(0, 0, -1), f[1])
		# Neck and head: nodding with the fore feet, lowered to graze, raised when upset.
		var tr := 0.0
		if trumpet >= 0.0:
			tr = smoothstep(0.0, 0.4, trumpet) * (1.0 - smoothstep(2.2, 3.0, trumpet))
		var nod := sin(cyc * 2.0 - 0.8) * 0.035 * moving
		var neck_x := nod - graze * 0.24 + alarm_w * 0.1 + tr * 0.22 + dust * 0.08 - pitch * 0.7
		_rot(NECK, neck_x, look * 0.35 + sin(cyc) * 0.03 * moving, -roll * 0.4)
		_rot(HEAD, -graze * 0.08 + tr * 0.12, look * 0.25)
		# Chewing after each mouthful.
		var gc := fmod(graze_t / 5.0, 1.0)
		var chew := graze * (smoothstep(0.72, 0.78, gc) + (1.0 - smoothstep(0.12, 0.2, gc))) * clampf(1.0 - (smoothstep(0.2, 0.25, gc) - smoothstep(0.7, 0.72, gc)), 0.0, 1.0)
		_rot(JAW, maxf(sin(t * 7.0), 0.0) * 0.12 * chew + tr * -0.2)
		# The ears: a slow fan (a wave rolling out to the edge), spread wide when upset.
		var spread := maxf(alarm_w, tr)
		var fanning := fan * (0.5 - 0.5 * cos(ear_ph)) * (1.0 - spread)
		var flap := sin(cyc * 2.0) * 0.05 * moving
		for s in [-1.0, 1.0]:
			var e1 := EAR_L if s < 0 else EAR_R
			var o := 0.06 + fanning * 0.85 + spread * 1.0 + flap
			var o2 := fanning * 0.35 + sin(ear_ph - 1.3) * 0.12 * fan * (1.0 - spread) + spread * 0.2
			_rot(e1, -spread * 0.15, s * o, s * spread * -0.1)
			_rot(e1 + 1, 0.0, s * o2, 0.0)
		# The trunk: swinging with its stride; grazing, feeling over the ground and
		# curling a mouthful up to its mouth; thrown up over its back for dust; raised to call.
		var reach_w := graze * smoothstep(0.0, 0.12, gc) * (1.0 - smoothstep(0.5, 0.6, gc))
		var mouth_w := graze * smoothstep(0.55, 0.65, gc) * (1.0 - smoothstep(0.78, 0.92, gc))
		var sweep_s := sin(graze_t * 1.1) * 0.6
		var reach_x := [0.06, 0.08, 0.12, 0.22, 0.42, 0.7]
		var mouth_x := [-0.12, -0.4, -0.62, -0.7, -0.6, -0.45]
		var dust_x := [0.45, 0.62, 0.72, 0.72, 0.62, 0.5]
		var call_x := [0.4, 0.5, 0.5, 0.4, 0.3, 0.2]
		var up_x := [0.12, 0.15, 0.15, 0.12, 0.1, 0.08]
		for i in 6:
			var x := sin(cyc * 2.0 - 0.6 - i * 0.5) * 0.05 * moving + sin(t * 0.5 - i * 0.4) * 0.03
			x += reach_x[i] * reach_w + mouth_x[i] * mouth_w + dust_x[i] * dust + call_x[i] * tr + up_x[i] * alarm_w * (1.0 - tr)
			x -= neck_x * (0.35 if i == 0 else 0.0)   # (hanging, not swung by the head)
			var z := sin(cyc - 0.5 - i * 0.45) * 0.07 * moving + sin(t * 0.37 - i * 0.5) * 0.04 * (1.0 - moving)
			z += sweep_s * 0.06 * reach_w * (1.0 if i > 2 else 0.4)
			var curl := sin(t * 1.7 + i) * 0.04 * reach_w
			_rot(TRUNK0 + i, x + curl, z * 0.3, z)
		# The tail: swishing at the flies, swinging with the stride; up when upset.
		var sw := sin(t * 1.4) * 0.22 * (1.0 - moving * 0.5) + sin(cyc) * 0.12 * moving + tail_flick * 0.5
		_rot(TAIL0, -alarm_w * 0.9 - pitch * 0.5, 0.0, sw)
		_rot(TAIL1, -alarm_w * 0.3, 0.0, sin(t * 1.4 - 0.8) * 0.18 + tail_flick * 0.4)
		# The cap: on its stalk, lagging the body's sway and bounce - a heavy, soft jiggle.
		var dl := (lift_h - last_lift) / maxf(delta, 1e-4)
		last_lift = lift_h
		var cap_to := Vector2(-pitch * 0.8 - clampf(dl, -1.0, 1.0) * 0.06, -roll * 1.6)
		var dt := minf(delta, 0.05)
		for _n in ceili(delta / maxf(dt, 1e-4)):
			cap_v += ((cap_to - cap_a) * 45.0 - cap_v * 4.0) * dt
			cap_a += cap_v * dt
			jig_v += ((-clampf(dl, -1.0, 1.0) * 0.08 - jig) * 70.0 - jig_v * 5.0) * dt
			jig += jig_v * dt
		cap_a = cap_a.clamp(Vector2(-0.25, -0.25), Vector2(0.25, 0.25))
		jig = clampf(jig, -0.06, 0.06)
		_rot(CAP, cap_a.x * 0.6, 0.0, cap_a.y * 0.6)
		_rot(CAP_TOP, cap_a.x * 0.4 + sin(t * 0.7) * 0.01, 0.0, cap_a.y * 0.4)
		sk.set_bone_pose_scale(CAP_TOP, Vector3(1.0 + jig * 0.5, 1.0 - jig, 1.0 + jig * 0.5))
